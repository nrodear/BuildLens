unit BuildLensCapture;

{
  Reads the build log after every build in the IDE - the way reDelphix does
  (template: StaticCodeAnalyserIDE\uIDECompilerMessages.pas, stage 2).

  APPROACH: The ToolsAPI can only write messages, not read them; the IDE's
  MSBuild builds write no log file. So the "Build" tab ("Erzeugen" in the
  German IDE) of the message window is read.

  1ST CHOICE - WITHOUT CLIPBOARD (RTTI, measured D12): one tree per tab,
     TBetterHintWindowVirtualDrawTree "MessageTreeViewN"; its base class
     TZombieTestableVirtualDrawTree has the public function
     ZombieGetText(Node, Column) - the same line as "Copy". GetFirst/
     GetNext/GetNodeLevel/ZombieGetText are called via RTTI. The tree of
     the Build tab: IOTAMessageServices.GetGroup('Build'/'Erzeugen'/...)
     yields the name, the tab bar (TTabSet "MessageGroups") its index N,
     the tree is called MessageTreeViewN (if the text does not match, the
     other trees are checked). No tab switching, no focus change, no
     clipboard - so it works immediately even during F9/debugging.

  2ND CHOICE - CLIPBOARD (only if RTTI is missing, e.g. after an IDE update):
    1. ShowMessageView(build group) - bring the Build tab to the front;
    2. in the context menu of the TMessageViewForm click the items
       EditSelectAll and EditCopyItem (by component name only -
       language independent);
    3. text from the clipboard - only what the IDE really wrote
       (nested: clipboard emptied beforehand; without bracket:
       GetClipboardSequenceNumber before/after);
    4. restore the view: clear the tree selection (ClearSelection via
       RTTI), show the previously active tab again, restore the dock
       page, hide a previously invisible view again, give focus back -
       immediately and once more via a posted message.
     After a build (not on the button) only if the IDE is the foreground
     window and no debug process is running (otherwise deferred until that
     holds - timer) and if the clipboard does not belong to another program
     with its own formats/large data (otherwise file fallback).
  The text fills Lines; then the VS Code bridge is written and the
  listener (the tool window, SetCaptureListener) is notified.

  CLIPBOARD (2nd choice only): before copying, ALL formats are saved and
  restored afterwards (HGLOBAL formats as bytes, CF_ENHMETAFILE as a copy;
  pure GDI/private handles cannot be copied). So that the copy does not end
  up in the clipboard history (Win+V), the reader keeps the clipboard open
  ITSELF (Vcl.Clipbrd.Clipboard.Open) while the IDE copies: the IDE writes
  through the same TClipboard object (vcl runtime package), its Open/Close
  only nests, and only our Close makes the change visible - by then with
  the restored content and the markers
  'ExcludeClipboardContentFromMonitorProcessing',
  'CanIncludeInClipboardHistory'=0 and 'CanUploadToCloudClipboard'=0.
  If the IDE copies bypassing TClipboard, a second attempt without the
  bracket ('plain') follows, in which the copy MAY end up in the history.

  TIMING: IOTACompileNotifier. Nothing is read in the notifier -
  ProjectGroupCompileFinished (or ProjectCompileFinished without a group)
  only posts a message to a private helper window; reading happens when
  the IDE reaches its message loop again. Clean and background compile
  (crOTABackground) read nothing (the bridge reports them anyway).

  IF SOMETHING IS MISSING (an IDE update renames tabs/menu items): report
  visibly, never silently - status (status line in the tool window),
  OutputDebugString (prefix 'BuildLens') and once per IDE session a title
  line in the message window's own group 'BuildLens'.

  FALLBACK: if reading fails, the newest *.log/*.all file in the
  directories of the project group is loaded - only one written after the
  start of the last build (otherwise an old log with unrelated errors would
  show up). If the tab was read but contains no compiler output, the
  result is empty and there is no fallback.

  DIAGNOSTICS: if %TEMP%\DelphiBuildBridge\debug.on exists, every
  CaptureLog line also goes to debug.log, and before every read the
  structure of the message window including the RTTI of the trees is
  logged there. debug.nortti disables the 1st choice (clipboard test).

  VS CODE BRIDGE (%TEMP%\DelphiBuildBridge): build.log (Lines) and last
  build.status - its existence means "done" to the VS Code task.

  TEARDOWN (UnregisterBuildCapture): remove notifier, destroy helper window
  (so posted messages expire), free reader. The finalization is only the
  safety net.

  Every entry point from the IDE (notifier, WndProc) catches all
  exceptions - an escaped exception takes bds.exe down with it.
}

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes,
  Vcl.Controls, Vcl.Forms,
  ToolsAPI;

type
  TCaptureSource = (csNone, csMessageView, csLogFile);

  TBuildCapture = class
  strict private
    FWnd:         HWND;
    FLines:       TStringList;
    FProjectDirs: TStringList;
    FFoundFile:   string;
    FSource:      TCaptureSource;
    FSourceName:  string;
    FStatus:      string;
    FGroupName:   string;
    FResult:      TOTACompileResult;
    FGroupActive: Boolean;
    FSkipRead:    Boolean;   { Clean }
    FReported:    Boolean;   { title line already shown in the message window }
    FPreferPlain: Boolean;   { nested copying has never produced text }
    FFocusWnd:    HWND;      { focus before reading (WM_RESTORE_FOCUS) }
    FBuildStart:  TDateTime; { start of the last build, 0 = none seen }
    FDeferred:    Boolean;   { reading after the build waits for the IDE (timer) }
    FReadHow:     string;    { 'RTTI' / 'clipboard' - for the log }

    procedure WndProc(var AMsg: TMessage);
    procedure ReadAfterBuild;
    procedure NoteBuildStart;
    procedure StartDeferral;
    procedure StopDeferral;
    procedure DeferralTick;
    function  ReadByRtti(out AText: string): string;
    function  Capture(out AText: string; out AFailure: string): Boolean;
    function  CopyShownTab(AForm: TCustomForm; out AText: string;
      out AFailure: string; out ATree: TWinControl): Boolean;
    procedure RestoreFocusLate;
    procedure ReportFailure(const AReason: string);
    procedure CollectProjectDirs;
    function  FindNewestLogFile(AMinAge: TDateTime): string;
    procedure WriteBridgeResult(AResult: TOTACompileResult; AWithLog: Boolean);
    procedure NotifyListener;
  public
    constructor Create;
    destructor Destroy; override;

    { from the notifier }
    procedure GroupStarted(AMode: TOTACompileMode);
    procedure ProjectStarted(AMode: TOTACompileMode);
    procedure Finished(AResult: TOTACompileResult; AGroup: Boolean);

    { Reads the Build tab now (also via the button in the tool window); if
      that fails, falls back to the newest log file. True = a result is
      available (Source <> csNone; Lines can be empty if the tab was read
      but had no compiler output). AAfterBuild: additionally report a
      failure once per session in the message window, use the clipboard
      only under conditions (see header). IDE main thread only. }
    function ReadNow(AAfterBuild: Boolean = False): Boolean;
    { Fallback only: load the newest *.log/*.all of the project group that
      is not older than AMinAge (0 = any). }
    function ScanForLogFile(AMinAge: TDateTime = 0): Boolean;

    property Lines:      TStringList    read FLines;
    property FoundFile:  string         read FFoundFile;   { fallback file }
    property Source:     TCaptureSource read FSource;
    property SourceName: string         read FSourceName;  { for display }
    property Status:     string         read FStatus;      { '' = ok, otherwise hint/error }
  end;

var
  GBuildCapture: TBuildCapture = nil;

{ Register/teardown (idempotent). }
procedure RegisterBuildCapture;
procedure UnregisterBuildCapture;

{ A listener (the tool window) is called after every build that was read.
  ClearCaptureListener only clears if AOwner is the registered one. }
procedure SetCaptureListener(const AEvent: TNotifyEvent);
procedure ClearCaptureListener(AOwner: TObject);

{ Debug output with prefix 'BuildLens ' (OutputDebugString). }
procedure CaptureLog(const AText: string);

implementation

uses
  System.IOUtils, System.TypInfo, System.Rtti, System.StrUtils,
  Vcl.Menus, Vcl.Clipbrd,
  BuildLensParser;

const
  WM_READ_MESSAGES  = WM_USER + 1;  { private helper window - value is arbitrary }
  WM_RESTORE_FOCUS  = WM_USER + 2;
  DEFER_TIMER_ID    = 1;            { deferred reading after the build }
  DEFER_INTERVAL_MS = 1000;
  MESSAGE_VIEW_FORM = 'TMessageViewForm';
  MESSAGE_TREE_PART = 'MessageTreeView';
  OWN_GROUP         = 'BuildLens';
  { Measured D12+D13 (reDelphix stage 0); add more names only after measuring. }
  SELECT_ALL_NAMES : array[0..1] of string = ('EditSelectAll', 'MVSelectAll');
  COPY_NAMES       : array[0..1] of string = ('EditCopyItem', 'MVCopyItem');
  { Group name of the Build tab: API name, plus captions per
    IDE language. }
  BUILD_GROUP_NAMES : array[0..3] of string = ('Build', 'Erzeugen',
    'Construire', 'Compilar');

type
  TClipMode = (cmNested, cmPlain);

  TSavedClipFormat = record
    Format: UINT;
    Data:   TBytes;        { HGLOBAL formats }
    Emf:    HENHMETAFILE;  { CF_ENHMETAFILE (own copy), otherwise 0 }
  end;

  { A dock page above the message window (property ActivePage). }
  TPageSnap = record
    Host: TControl;
    Page: TObject;
  end;

  { The view before reading. Only valid within Capture - object
    references do not survive a message round trip; only FocusWnd goes
    outside (a window handle, checked with IsWindow). }
  TViewSnapshot = record
    FormExisted: Boolean;
    WasVisible:  Boolean;
    TabHolder:   TWinControl;  { tab bar ('Tabs' + 'TabIndex'), nil = none }
    TabIndex:    Integer;
    TabCaption:  string;       { caption of the active tab }
    Pages:       TArray<TPageSnap>;
    FocusWnd:    HWND;
  end;

  { The notifier only forwards; state lives in the reader. }
  TCompileWatch = class(TInterfacedObject, IOTACompileNotifier)
  public
    procedure ProjectCompileStarted(const Project: IOTAProject; Mode: TOTACompileMode);
    procedure ProjectCompileFinished(const Project: IOTAProject; Result: TOTACompileResult);
    procedure ProjectGroupCompileStarted(Mode: TOTACompileMode);
    procedure ProjectGroupCompileFinished(Result: TOTACompileResult);
  end;

var
  GWatch:      IOTACompileNotifier = nil;  { keeps the notifier alive }
  GWatchIndex: Integer = -1;
  GListener:   TNotifyEvent = nil;

{ ---- Debug output, listener ---- }

function BridgeDir: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'DelphiBuildBridge');
end;

procedure CaptureLog(const AText: string);
{ Additionally in %TEMP%\DelphiBuildBridge\debug.log as long as a file
  debug.on exists there (troubleshooting without a debug viewer). }
var
  Dir: string;
begin
  OutputDebugString(PChar('BuildLens ' + AText));
  try
    Dir := BridgeDir;
    if FileExists(TPath.Combine(Dir, 'debug.on')) then
      TFile.AppendAllText(TPath.Combine(Dir, 'debug.log'),
        FormatDateTime('hh:nn:ss.zzz ', Now) + AText + sLineBreak, TEncoding.UTF8);
  except
    { logging must never get in the way }
  end;
end;

procedure SetCaptureListener(const AEvent: TNotifyEvent);
begin
  GListener := AEvent;
end;

procedure ClearCaptureListener(AOwner: TObject);
begin
  if Assigned(GListener) and (TMethod(GListener).Data = Pointer(AOwner)) then
    GListener := nil;
end;

{ ---- Clipboard (call only while the clipboard is open) ---- }

function IsHandleFormat(AFormat: UINT): Boolean;
{ Formats whose data is not an HGLOBAL with bytes. }
begin
  Result := (AFormat = CF_BITMAP) or (AFormat = CF_PALETTE)
    or (AFormat = CF_METAFILEPICT) or (AFormat = CF_OWNERDISPLAY)
    or (AFormat = CF_DSPBITMAP) or (AFormat = CF_DSPMETAFILEPICT)
    or (AFormat = CF_DSPENHMETAFILE)
    or ((AFormat >= CF_GDIOBJFIRST) and (AFormat <= CF_GDIOBJLAST))
    or ((AFormat >= CF_PRIVATEFIRST) and (AFormat <= CF_PRIVATELAST));
end;

function SaveClipboardFormats: TArray<TSavedClipFormat>;
var
  Format: UINT;
  H:      THandle;
  P:      Pointer;
  Size:   NativeInt;
  Item:   TSavedClipFormat;
begin
  Result := nil;
  Format := EnumClipboardFormats(0);
  while Format <> 0 do
  begin
    Item := Default(TSavedClipFormat);
    Item.Format := Format;
    if Format = CF_ENHMETAFILE then
    begin
      H := GetClipboardData(Format);
      if H <> 0 then
        Item.Emf := CopyEnhMetaFile(H, nil);
      if Item.Emf <> 0 then
        Result := Result + [Item];
    end
    else if not IsHandleFormat(Format) then
    begin
      H := GetClipboardData(Format);
      P := nil;
      if H <> 0 then
        P := GlobalLock(H);
      if Assigned(P) then
      begin
        try
          Size := NativeInt(GlobalSize(H));
          SetLength(Item.Data, Size);
          if Size > 0 then
            Move(P^, Item.Data[0], Size);
        finally
          GlobalUnlock(H);
        end;
        Result := Result + [Item];
      end;
    end;
    { Windows synthesizes handle formats (CF_BITMAP, ...) from CF_DIB or
      CF_ENHMETAFILE itself. }
    Format := EnumClipboardFormats(Format);
  end;
end;

procedure FreeSavedFormats(var ASaved: TArray<TSavedClipFormat>);
var
  I: Integer;
begin
  for I := 0 to High(ASaved) do
    if ASaved[I].Emf <> 0 then
    begin
      DeleteEnhMetaFile(ASaved[I].Emf);
      ASaved[I].Emf := 0;
    end;
  ASaved := nil;
end;

procedure PutGlobal(AFormat: UINT; const AData: TBytes);
var
  H:    HGLOBAL;
  P:    Pointer;
  Size: NativeInt;
begin
  Size := Length(AData);
  if Size = 0 then
    Size := 1;
  H := GlobalAlloc(GMEM_MOVEABLE or GMEM_ZEROINIT, NativeUInt(Size));
  if H = 0 then Exit;
  P := GlobalLock(H);
  if Assigned(P) and (Length(AData) > 0) then
    Move(AData[0], P^, Length(AData));
  GlobalUnlock(H);
  { On success the block belongs to the clipboard, otherwise to us. }
  if SetClipboardData(AFormat, H) = 0 then
    GlobalFree(H);
end;

procedure PutHistoryMarkers;
{ History (Win+V), cloud clipboard and clipboard monitors should not pick
  up the restored content again. }
var
  Zero: TBytes;
begin
  Zero := TBytes.Create(0, 0, 0, 0);
  PutGlobal(RegisterClipboardFormat('ExcludeClipboardContentFromMonitorProcessing'), Zero);
  PutGlobal(RegisterClipboardFormat('CanIncludeInClipboardHistory'), Zero);
  PutGlobal(RegisterClipboardFormat('CanUploadToCloudClipboard'), Zero);
end;

procedure RestoreClipboardFormats(var ASaved: TArray<TSavedClipFormat>);
var
  I: Integer;
begin
  EmptyClipboard;
  for I := 0 to High(ASaved) do
    if ASaved[I].Emf <> 0 then
    begin
      { On success the copy belongs to the clipboard. }
      if SetClipboardData(CF_ENHMETAFILE, ASaved[I].Emf) <> 0 then
        ASaved[I].Emf := 0;
    end
    else
      PutGlobal(ASaved[I].Format, ASaved[I].Data);
  if Length(ASaved) > 0 then
    PutHistoryMarkers;
  FreeSavedFormats(ASaved);
end;

function ReadClipboardUnicode: string;
var
  H:   THandle;
  P:   PChar;
  Max: NativeInt;
  Len: NativeInt;
begin
  Result := '';
  H := GetClipboardData(CF_UNICODETEXT);
  if H = 0 then Exit;
  P := GlobalLock(H);
  if not Assigned(P) then Exit;
  try
    Max := NativeInt(GlobalSize(H)) div SizeOf(Char);
    Len := 0;
    while (Len < Max) and (P[Len] <> #0) do
      Inc(Len);
    SetString(Result, P, Len);
  finally
    GlobalUnlock(H);
  end;
end;

{ ---- Message window ---- }

function FindBuildGroup(out AGroup: IOTAMessageGroup): Boolean;
{ The group of the Build tab, without switching anything. }
var
  Services: IOTAMessageServices;
  Name:     string;
  All:      string;
  I:        Integer;
begin
  AGroup := nil;
  if not Supports(BorlandIDEServices, IOTAMessageServices, Services) then
    Exit(False);
  for Name in BUILD_GROUP_NAMES do
  begin
    AGroup := Services.GetGroup(Name);
    if Assigned(AGroup) then
      Exit(True);
  end;
  All := '';
  for I := 0 to Services.MessageGroupCount - 1 do
    if Assigned(Services.MessageGroup[I]) then
      All := All + ' "' + Services.MessageGroup[I].Name + '"';
  CaptureLog('build tab not found; groups:' + All);
  Result := False;
end;

function ShowBuildGroup(out AName: string): Boolean;
var
  Services: IOTAMessageServices;
  Group:    IOTAMessageGroup;
begin
  AName := '';
  if not FindBuildGroup(Group)
     or not Supports(BorlandIDEServices, IOTAMessageServices, Services) then
    Exit(False);
  Services.ShowMessageView(Group);
  AName := Group.Name;
  Result := True;
end;

function FindFormByClass(const AClassName: string): TCustomForm;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Screen.CustomFormCount - 1 do
    if SameText(Screen.CustomForms[I].ClassName, AClassName) then
      Exit(Screen.CustomForms[I]);
end;

function FindItemByName(AItem: TMenuItem; const ANames: array of string;
  ADepth: Integer): TMenuItem;
var
  I:    Integer;
  Name: string;
begin
  Result := nil;
  if (AItem = nil) or (ADepth > 4) then Exit;
  for I := 0 to AItem.Count - 1 do
  begin
    for Name in ANames do
      if SameText(AItem[I].Name, Name) then
        Exit(AItem[I]);
    Result := FindItemByName(AItem[I], ANames, ADepth + 1);
    if Assigned(Result) then Exit;
  end;
end;

function FindRttiMethod(AType: TRttiType; const AName: string;
  AParamCount: Integer): TRttiMethod;
var
  M: TRttiMethod;
begin
  Result := nil;
  for M in AType.GetMethods(AName) do
    if Length(M.GetParameters) = AParamCount then
      Exit(M);
end;

function IsNilNode(const AValue: TValue): Boolean;
begin
  Result := AValue.IsEmpty
    or ((AValue.Kind = tkPointer) and (PPointer(AValue.GetReferenceToRawData)^ = nil));
end;

function TreeNodesText(ATree: TWinControl; out AText: string;
  AMaxNodes: Integer): string;
{ Text of all nodes of the tree WITHOUT the clipboard and without changing
  the view. The IDE's tree is a TVirtualDrawTree (no ContentToText); but
  the IDE class TZombieTestableVirtualDrawTree has the public function
  ZombieGetText(Node, Column) - the same line that "Copy" yields. The
  traversal uses GetFirst/GetNext (all nodes, including collapsed
  children; children indented), everything via RTTI because the units are
  internal. AMaxNodes <= 0 = all. '' = read, otherwise the reason. }
const
  NODE_LIMIT = 200000;
var
  Ctx:    TRttiContext;
  T:      TRttiType;
  MFirst, MNext, MText, MLevel: TRttiMethod;
  ColArg: TValue;
  Node:   TValue;
  Line:   string;
  Level:  Integer;
  Count:  Integer;
  Limit:  Integer;
  SB:     TStringBuilder;
begin
  AText := '';
  if not Assigned(ATree) then Exit('no tree');
  T := Ctx.GetType(ATree.ClassType);
  if not Assigned(T) then Exit('no RTTI for ' + ATree.ClassName);
  MFirst := FindRttiMethod(T, 'GetFirst', 0);
  MNext  := FindRttiMethod(T, 'GetNext', 1);
  MText  := FindRttiMethod(T, 'ZombieGetText', 2);
  MLevel := FindRttiMethod(T, 'GetNodeLevel', 1);
  if not Assigned(MFirst) or not Assigned(MNext) or not Assigned(MText) then
    Exit('no GetFirst/GetNext/ZombieGetText in RTTI of ' + ATree.ClassName);
  if not Assigned(MText.ReturnType)
     or not (MText.ReturnType.TypeKind in [tkUString, tkWString, tkLString, tkString])
     or not Assigned(MText.GetParameters[1].ParamType) then
    Exit('ZombieGetText has an unexpected signature');
  { NoColumn (-1): the tree has no header columns. }
  ColArg := TValue.FromOrdinal(MText.GetParameters[1].ParamType.Handle, -1);
  Limit := AMaxNodes;
  if (Limit <= 0) or (Limit > NODE_LIMIT) then
    Limit := NODE_LIMIT;
  SB := TStringBuilder.Create;
  try
    Count := 0;
    Node := MFirst.Invoke(ATree, []);
    while not IsNilNode(Node) and (Count < Limit) do
    begin
      Line := MText.Invoke(ATree, [Node, ColArg]).AsString;
      Level := 0;
      if Assigned(MLevel) then
        Level := MLevel.Invoke(ATree, [Node]).AsOrdinal;
      if Level > 0 then
        Line := StringOfChar(' ', 2 * Level) + Line;
      SB.Append(Line).Append(sLineBreak);
      Inc(Count);
      Node := MNext.Invoke(ATree, [Node]);
    end;
    AText := SB.ToString;
  finally
    SB.Free;
  end;
  Result := '';
end;

procedure DumpMessageView(AForm: TCustomForm);
{ Only with debug.on: structure of the message window and the RTTI of the trees. }
var
  Ctx:      TRttiContext;
  Services: IOTAMessageServices;
  I:        Integer;

  procedure DumpTree(ATree: TWinControl);
  var
    T: TRttiType;
    M: TRttiMethod;
    C: TClass;
    S: string;
    P: TRttiParameter;
    Txt: string;
  begin
    S := '';
    C := ATree.ClassType;
    while Assigned(C) do
    begin
      S := S + ' < ' + C.ClassName;
      C := C.ClassParent;
    end;
    CaptureLog('  chain' + S);
    T := Ctx.GetType(ATree.ClassType);
    if not Assigned(T) then Exit;
    for M in T.GetMethods do
      if ContainsText(M.Name, 'Text') or ContainsText(M.Name, 'Content')
         or SameText(M.Name, 'GetFirst') or SameText(M.Name, 'GetNext')
         or SameText(M.Name, 'ClearSelection') then
      begin
        S := '';
        for P in M.GetParameters do
          if Assigned(P.ParamType) then
            S := S + P.Name + ':' + P.ParamType.Name + '; '
          else
            S := S + P.Name + ':?; ';
        CaptureLog('  method ' + M.Parent.Name + '.' + M.Name + '(' + S + ')');
      end;
    for M in T.GetMethods do
      if SameText(M.Name, 'ZombieGetText') or SameText(M.Name, 'GetNodeLevel')
         or SameText(M.Name, 'GetFirst') then
        CaptureLog('  ret ' + M.Name + ' = ' +
          IfThen(Assigned(M.ReturnType), M.ReturnType.Name + '/' +
          GetEnumName(TypeInfo(TTypeKind), Ord(M.ReturnType.TypeKind)), 'nil'));
    try
      S := TreeNodesText(ATree, Txt, 15);
      CaptureLog('  nodes: ' + IfThen(S = '', 'ok', S) + ' len=' +
        IntToStr(Length(Txt)) + ' head=' + StringReplace(Copy(Txt, 1, 600),
        sLineBreak, ' | ', [rfReplaceAll]));
    except
      on E: Exception do
        CaptureLog('  nodes ' + E.ClassName + ': ' + E.Message);
    end;
  end;

  procedure Walk(AParent: TWinControl; ADepth: Integer);
  var
    I: Integer;
    Child: TControl;
  begin
    if ADepth > 12 then Exit;
    for I := 0 to AParent.ControlCount - 1 do
    begin
      Child := AParent.Controls[I];
      CaptureLog(Format('%s%s "%s" vis=%d showing=%d', [StringOfChar(' ', ADepth * 2),
        Child.ClassName, Child.Name, Ord(Child.Visible),
        Ord((Child is TWinControl) and TWinControl(Child).Showing)]));
      if (Child is TWinControl) and ContainsText(Child.Name, 'MessageTreeView') then
        DumpTree(TWinControl(Child));
      if Assigned(GetPropInfo(Child, 'Tabs')) and Assigned(GetPropInfo(Child, 'TabIndex'))
         and (GetObjectProp(Child, 'Tabs') is TStrings) then
        CaptureLog('  tabs=' + StringReplace(TStrings(GetObjectProp(Child, 'Tabs')).Text,
          sLineBreak, ' | ', [rfReplaceAll]) + ' index=' +
          IntToStr(GetOrdProp(Child, 'TabIndex')));
      if Child is TWinControl then
        Walk(TWinControl(Child), ADepth + 1);
    end;
  end;

begin
  if not FileExists(TPath.Combine(BridgeDir, 'debug.on')) then Exit;
  if not Assigned(AForm) then
  begin
    CaptureLog('dump: no form');
    Exit;
  end;
  try
    CaptureLog('dump ' + AForm.ClassName + ' visible=' + BoolToStr(AForm.Visible, True));
    if Supports(BorlandIDEServices, IOTAMessageServices, Services) then
      for I := 0 to Services.MessageGroupCount - 1 do
        if Assigned(Services.MessageGroup[I]) then
          CaptureLog(Format('  group %d "%s"', [I, Services.MessageGroup[I].Name]));
    Walk(AForm, 1);
  except
    on E: Exception do
      CaptureLog('dump ' + E.ClassName + ': ' + E.Message);
  end;
end;

function PopupMenuOf(AControl: TControl): TPopupMenu;
var
  Obj: TObject;
begin
  Result := nil;
  if GetPropInfo(AControl, 'PopupMenu') = nil then Exit;
  Obj := GetObjectProp(AControl, 'PopupMenu');
  if Obj is TPopupMenu then
    Result := TPopupMenu(Obj);
end;

procedure SafeFocus(AControl: TWinControl);
begin
  if Assigned(AControl) and AControl.CanFocus then
    try
      AControl.SetFocus;
    except
      on E: Exception do
        CaptureLog('focus ' + E.Message);
    end;
end;

{ ---- Restore view ---- }

function HasProp(AObj: TObject; const AName: string; AKind: TTypeKind): Boolean;
var
  Info: PPropInfo;
begin
  Info := GetPropInfo(AObj, AName);
  Result := Assigned(Info) and (Info^.PropType^.Kind = AKind);
end;

function FindTabHolder(AParent: TWinControl; ADepth: Integer): TWinControl;
{ The tab bar of the message window: a control with the published
  properties Tabs (TStrings) and TabIndex - TTabSet and TTabControl both
  have them; which one the IDE uses is internal. }
var
  I:     Integer;
  Child: TControl;
begin
  Result := nil;
  if (AParent = nil) or (ADepth > 8) then Exit;
  for I := 0 to AParent.ControlCount - 1 do
  begin
    Child := AParent.Controls[I];
    if not (Child is TWinControl) then Continue;
    if HasProp(Child, 'Tabs', tkClass) and HasProp(Child, 'TabIndex', tkInteger)
       and (GetObjectProp(Child, 'Tabs') is TStrings) then
      Exit(TWinControl(Child));
    Result := FindTabHolder(TWinControl(Child), ADepth + 1);
    if Assigned(Result) then Exit;
  end;
end;

function TakeViewSnapshot(AForm: TCustomForm): TViewSnapshot;
var
  Tabs: TStrings;
  P:    TWinControl;
  Page: TPageSnap;
begin
  Result := Default(TViewSnapshot);
  Result.TabIndex := -1;
  Result.FocusWnd := GetFocus;
  if not Assigned(AForm) then Exit;
  try
    Result.FormExisted := True;
    Result.WasVisible  := AForm.Visible;
    Result.TabHolder   := FindTabHolder(AForm, 0);
    if Assigned(Result.TabHolder) then
    begin
      Result.TabIndex := GetOrdProp(Result.TabHolder, 'TabIndex');
      Tabs := TStrings(GetObjectProp(Result.TabHolder, 'Tabs'));
      if (Result.TabIndex >= 0) and (Result.TabIndex < Tabs.Count) then
        Result.TabCaption := Tabs[Result.TabIndex];
    end;
    { Docked: the page of a dock tab above it (ActivePage). }
    P := AForm.Parent;
    while Assigned(P) do
    begin
      if HasProp(P, 'ActivePage', tkClass) then
      begin
        Page.Host := P;
        Page.Page := GetObjectProp(P, 'ActivePage');
        Result.Pages := Result.Pages + [Page];
      end;
      P := P.Parent;
    end;
  except
    on E: Exception do
      CaptureLog('view snapshot ' + E.Message);
  end;
end;

function ClearTreeSelection(ATree: TWinControl): string;
{ '' = selection cleared, otherwise the reason. The IDE's tree is a
  VirtualTree; its unit is internal, hence via RTTI and only the overload
  without parameters. }
var
  Ctx: TRttiContext;
  T:   TRttiType;
  M:   TRttiMethod;
begin
  if not Assigned(ATree) then Exit('no tree');
  T := Ctx.GetType(ATree.ClassType);
  if Assigned(T) then
    for M in T.GetMethods('ClearSelection') do
      if Length(M.GetParameters) = 0 then
      begin
        M.Invoke(ATree, []);
        Exit('');
      end;
  Result := 'no ClearSelection in RTTI of ' + ATree.ClassName;
end;

procedure CollectTrees(AParent: TWinControl; var AList: TArray<TWinControl>;
  ADepth: Integer);
{ All message trees (one per tab). Showing is useless for selection -
  measured D12: with the window visible, ALL trees report Showing. }
var
  I:     Integer;
  Child: TControl;
begin
  if (AParent = nil) or (ADepth > 12) then Exit;
  for I := 0 to AParent.ControlCount - 1 do
  begin
    Child := AParent.Controls[I];
    if not (Child is TWinControl) then Continue;
    if ContainsText(Child.Name, MESSAGE_TREE_PART) then
      AList := AList + [TWinControl(Child)]
    else
      CollectTrees(TWinControl(Child), AList, ADepth + 1);
  end;
end;

function FindBuildTree(AForm: TCustomForm; const AGroupName: string): TWinControl;
{ The tree of tab AGroupName: Objects[] of the tab bar if it carries it,
  otherwise MessageTreeView<tab index> (measured D12: tab "Build"/
  "Erzeugen" = index 0 = MessageTreeView0), with only one tree that one. }
var
  Holder: TWinControl;
  Tabs:   TStrings;
  Idx:    Integer;
  Trees:  TArray<TWinControl>;
  Tree:   TWinControl;
begin
  Result := nil;
  Trees := nil;
  CollectTrees(AForm, Trees, 0);
  if Length(Trees) = 0 then Exit;
  Idx := -1;
  Holder := FindTabHolder(AForm, 0);
  if Assigned(Holder) then
  begin
    Tabs := TStrings(GetObjectProp(Holder, 'Tabs'));
    Idx := Tabs.IndexOf(AGroupName);
    if (Idx >= 0) and (Tabs.Objects[Idx] is TWinControl)
       and ContainsText(TWinControl(Tabs.Objects[Idx]).Name, MESSAGE_TREE_PART) then
      Exit(TWinControl(Tabs.Objects[Idx]));
  end;
  if Idx >= 0 then
    for Tree in Trees do
      if SameText(Tree.Name, MESSAGE_TREE_PART + IntToStr(Idx)) then
        Exit(Tree);
  if Length(Trees) = 1 then
    Result := Trees[0];
end;

function TextLooksLike(const AText: string; AIdeOnly: Boolean): Boolean;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Text := AText;
    if AIdeOnly then
      Result := LooksLikeIdeBuildTab(SL)
    else
      Result := LooksLikeCompilerOutput(SL);
  finally
    SL.Free;
  end;
end;

function IdeBusyElsewhere(out AReason: string): Boolean;
{ May reading via the clipboard (switching tabs, focus) run now? Not if
  the IDE is not the foreground window or a debug process is running
  (F9: the program is just starting). }
var
  Wnd: HWND;
  Pid: DWORD;
  Dbg: IOTADebuggerServices;
begin
  AReason := '';
  Wnd := GetForegroundWindow;
  Pid := 0;
  if Wnd <> 0 then
    GetWindowThreadProcessId(Wnd, Pid);
  if Pid <> GetCurrentProcessId then
    AReason := 'IDE not in the foreground'
  else if Supports(BorlandIDEServices, IOTADebuggerServices, Dbg)
          and (Dbg.ProcessCount > 0) then
    AReason := 'debug session running';
  Result := AReason <> '';
end;

function IsPlainClipFormat(AFormat: UINT): Boolean;
begin
  Result := (AFormat = CF_TEXT) or (AFormat = CF_UNICODETEXT)
    or (AFormat = CF_OEMTEXT) or (AFormat = CF_LOCALE)
    or (AFormat = RegisterClipboardFormat('ExcludeClipboardContentFromMonitorProcessing'))
    or (AFormat = RegisterClipboardFormat('CanIncludeInClipboardHistory'))
    or (AFormat = RegisterClipboardFormat('CanUploadToCloudClipboard'));
end;

function ClipboardSafeForAutoRead(out AReason: string): Boolean;
{ After a build (not on the button): only touch the clipboard if it
  belongs to the IDE or holds only plain, small text. Otherwise saving/
  restoring would lose an Excel copy range, OLE data, Explorer cut etc.,
  and delay-rendered Office formats slow things down. }
const
  MAX_FOREIGN_TEXT = 1024 * 1024;
var
  Owner:  HWND;
  Pid:    DWORD;
  Format: UINT;
  H:      THandle;
begin
  AReason := '';
  { If it belongs to the IDE itself, it may be used; without an owner or
    with a foreign owner the formats decide. }
  Owner := GetClipboardOwner;
  if Owner <> 0 then
  begin
    Pid := 0;
    GetWindowThreadProcessId(Owner, Pid);
    if Pid = GetCurrentProcessId then Exit(True);
  end;
  if not OpenClipboard(0) then
  begin
    AReason := 'clipboard in use';
    Exit(False);
  end;
  try
    Format := EnumClipboardFormats(0);
    while Format <> 0 do
    begin
      if not IsPlainClipFormat(Format) then
      begin
        AReason := 'clipboard of another program holds more than text';
        Exit(False);
      end;
      Format := EnumClipboardFormats(Format);
    end;
    if IsClipboardFormatAvailable(CF_UNICODETEXT) then
    begin
      H := GetClipboardData(CF_UNICODETEXT);
      if (H <> 0) and (GlobalSize(H) > MAX_FOREIGN_TEXT) then
      begin
        AReason := 'large text of another program in the clipboard';
        Exit(False);
      end;
    end;
  finally
    CloseClipboard;
  end;
  Result := True;
end;

function RestoreView(const ASnap: TViewSnapshot; AForm: TCustomForm;
  ATree: TWinControl; const ABuildGroup: string): string;
{ Step 4 without the focus (Capture returns that). Returns what worked -
  for the debug output. Every part is guarded individually. }
var
  Parts:    TArray<string>;
  Services: IOTAMessageServices;
  Group:    IOTAMessageGroup;
  Page:     TPageSnap;
  Why:      string;

  procedure Note(const AText: string);
  begin
    Parts := Parts + [AText];
  end;

begin
  Parts := nil;
  try
    Why := ClearTreeSelection(ATree);
    if Why = '' then
      Note('deselected')
    else
      Note(Why);
  except
    on E: Exception do
      Note('deselect ' + E.ClassName + ': ' + E.Message);
  end;
  try
    if ASnap.TabCaption = '' then
      Note('tab unknown')
    else if SameText(ASnap.TabCaption, ABuildGroup) then
      Note('tab was build')
    else
    begin
      Group := nil;
      if Supports(BorlandIDEServices, IOTAMessageServices, Services) then
        Group := Services.GetGroup(ASnap.TabCaption);
      if Assigned(Group) then
      begin
        Services.ShowMessageView(Group);
        Note('tab "' + ASnap.TabCaption + '" by group');
      end
      else if Assigned(ASnap.TabHolder) then
      begin
        SetOrdProp(ASnap.TabHolder, 'TabIndex', ASnap.TabIndex);
        Note('tab "' + ASnap.TabCaption + '" by index');
      end;
    end;
  except
    on E: Exception do
      Note('tab ' + E.ClassName + ': ' + E.Message);
  end;
  for Page in ASnap.Pages do
    try
      if Assigned(Page.Page)
         and (GetObjectProp(Page.Host, 'ActivePage') <> Page.Page) then
      begin
        SetObjectProp(Page.Host, 'ActivePage', Page.Page);
        Note('dock page restored');
      end;
    except
      on E: Exception do
        Note('dock page ' + E.ClassName + ': ' + E.Message);
    end;
  try
    if Assigned(AForm) and AForm.Visible
       and (not ASnap.FormExisted or not ASnap.WasVisible) then
    begin
      AForm.Hide;
      Note('hidden again');
    end;
  except
    on E: Exception do
      Note('hide ' + E.ClassName + ': ' + E.Message);
  end;
  Result := string.Join(' ', Parts);
end;

{ ---- TCompileWatch ---- }

procedure TCompileWatch.ProjectCompileStarted(const Project: IOTAProject;
  Mode: TOTACompileMode);
begin
  try
    if Assigned(GBuildCapture) then
      GBuildCapture.ProjectStarted(Mode);
  except
    on E: Exception do
      CaptureLog('ProjectCompileStarted ' + E.Message);
  end;
end;

procedure TCompileWatch.ProjectCompileFinished(const Project: IOTAProject;
  Result: TOTACompileResult);
begin
  try
    if Assigned(GBuildCapture) then
      GBuildCapture.Finished(Result, False);
  except
    on E: Exception do
      CaptureLog('ProjectCompileFinished ' + E.Message);
  end;
end;

procedure TCompileWatch.ProjectGroupCompileStarted(Mode: TOTACompileMode);
begin
  try
    if Assigned(GBuildCapture) then
      GBuildCapture.GroupStarted(Mode);
  except
    on E: Exception do
      CaptureLog('ProjectGroupCompileStarted ' + E.Message);
  end;
end;

procedure TCompileWatch.ProjectGroupCompileFinished(Result: TOTACompileResult);
begin
  try
    if Assigned(GBuildCapture) then
      GBuildCapture.Finished(Result, True);
  except
    on E: Exception do
      CaptureLog('ProjectGroupCompileFinished ' + E.Message);
  end;
end;

{ ---- TBuildCapture ---- }

constructor TBuildCapture.Create;
begin
  inherited;
  FLines       := TStringList.Create;
  FProjectDirs := TStringList.Create;
  FProjectDirs.CaseSensitive := False;
  FProjectDirs.Duplicates    := dupIgnore;
  FProjectDirs.Sorted        := True;
  FWnd := AllocateHWnd(WndProc);
end;

destructor TBuildCapture.Destroy;
begin
  { Window first: posted, not yet processed messages expire. }
  if FWnd <> 0 then
  begin
    StopDeferral;
    DeallocateHWnd(FWnd);
  end;
  FWnd := 0;
  FProjectDirs.Free;
  FLines.Free;
  inherited;
end;

procedure TBuildCapture.NoteBuildStart;
begin
  FBuildStart := Now;
  { A still pending read belongs to the old build - the new one reads itself. }
  StopDeferral;
end;

procedure TBuildCapture.StartDeferral;
begin
  if FDeferred or (FWnd = 0) then Exit;
  FDeferred := SetTimer(FWnd, DEFER_TIMER_ID, DEFER_INTERVAL_MS, nil) <> 0;
end;

procedure TBuildCapture.StopDeferral;
begin
  if not FDeferred then Exit;
  FDeferred := False;
  if FWnd <> 0 then
    KillTimer(FWnd, DEFER_TIMER_ID);
end;

procedure TBuildCapture.DeferralTick;
var
  Reason: string;
begin
  if not FDeferred or IdeBusyElsewhere(Reason) then Exit;
  StopDeferral;
  CaptureLog('deferred read now');
  ReadAfterBuild;
end;

procedure TBuildCapture.GroupStarted(AMode: TOTACompileMode);
begin
  FGroupActive := True;
  FSkipRead    := AMode = cmOTAClean;
  NoteBuildStart;
end;

procedure TBuildCapture.ProjectStarted(AMode: TOTACompileMode);
begin
  { Single project (Shift+F9 without a group build): remember it here. }
  if not FGroupActive then
  begin
    FSkipRead := AMode = cmOTAClean;
    NoteBuildStart;
  end;
end;

procedure TBuildCapture.Finished(AResult: TOTACompileResult; AGroup: Boolean);
{ Without a group the project end reads, with a group only the group's
  end - otherwise there would be one read after every project of a group. }
begin
  if AGroup then
    FGroupActive := False
  else if FGroupActive then
    Exit;
  FResult := AResult;
  if FSkipRead or (AResult = crOTABackground) then
  begin
    { Read nothing, but the VS Code task waits for build.status. }
    CaptureLog(IfThen(FSkipRead, 'skip clean', 'skip background compile'));
    WriteBridgeResult(AResult, False);
    Exit;
  end;
  if FWnd <> 0 then
    PostMessage(FWnd, WM_READ_MESSAGES, 0, 0);
end;

procedure TBuildCapture.WndProc(var AMsg: TMessage);
begin
  if AMsg.Msg = WM_READ_MESSAGES then
  begin
    try
      ReadAfterBuild;
    except
      on E: Exception do
        CaptureLog('read ' + E.ClassName + ': ' + E.Message);
    end;
    AMsg.Result := 0;
  end
  else if AMsg.Msg = WM_RESTORE_FOCUS then
  begin
    try
      RestoreFocusLate;
    except
      on E: Exception do
        CaptureLog('late focus ' + E.Message);
    end;
    AMsg.Result := 0;
  end
  else if (AMsg.Msg = WM_TIMER) and (AMsg.WParam = DEFER_TIMER_ID) then
  begin
    try
      DeferralTick;
    except
      on E: Exception do
        CaptureLog('deferred read ' + E.ClassName + ': ' + E.Message);
    end;
    AMsg.Result := 0;
  end
  else
    AMsg.Result := DefWindowProc(FWnd, AMsg.Msg, AMsg.WParam, AMsg.LParam);
end;

procedure TBuildCapture.ReadAfterBuild;
{ Every step guarded individually: bridge and listener run even if
  reading fails - just not while it is deferred (then DeferralTick calls
  again later). }
begin
  try
    ReadNow(True);
  except
    on E: Exception do
    begin
      FStatus := 'Build log not read: ' + E.ClassName + ': ' + E.Message;
      CaptureLog(FStatus);
    end;
  end;
  if FDeferred then Exit;
  WriteBridgeResult(FResult, True);
  NotifyListener;
end;

procedure TBuildCapture.NotifyListener;
begin
  if not Assigned(GListener) then Exit;
  try
    GListener(Self);
  except
    on E: Exception do
      CaptureLog('listener ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildCapture.RestoreFocusLate;
{ Second attempt: if a window of this thread had the focus before reading
  and another one has it now, it gets it back. Not a window that has since
  been destroyed or hidden. }
var
  Wnd:  HWND;
  Ctrl: TWinControl;
begin
  Wnd := FFocusWnd;
  FFocusWnd := 0;
  if (Wnd = 0) or not IsWindow(Wnd) or not IsWindowVisible(Wnd) then Exit;
  if GetFocus = Wnd then Exit;
  Ctrl := FindControl(Wnd);
  if Assigned(Ctrl) then
    SafeFocus(Ctrl)
  else
    Winapi.Windows.SetFocus(Wnd);
end;

procedure TBuildCapture.ReportFailure(const AReason: string);
{ Once per IDE session a title line in the message window's own group -
  visible even when the tool window is closed. }
var
  Services: IOTAMessageServices;
  Group:    IOTAMessageGroup;
begin
  if FReported then Exit;
  FReported := True;
  try
    if not Supports(BorlandIDEServices, IOTAMessageServices, Services) then
      Exit;
    Group := Services.GetGroup(OWN_GROUP);
    if not Assigned(Group) then
      Group := Services.AddMessageGroup(OWN_GROUP);
    Services.AddTitleMessage('BuildLens could not read the build log from ' +
      'the Messages window: ' + AReason + '. Falling back to *.log files; ' +
      'this notice appears once per IDE session.', Group);
  except
    on E: Exception do
      CaptureLog('notice ' + E.Message);
  end;
end;

function TBuildCapture.ReadByRtti(out AText: string): string;
{ 1st choice (see header): read the tree of the Build tab via RTTI -
  without switching tabs, focus or clipboard. '' = read (AText can be
  empty: tab without content), otherwise the reason for the fallback. }
var
  Group: IOTAMessageGroup;
  Form:  TCustomForm;
  Tree:  TWinControl;
  Other: TWinControl;
  Trees: TArray<TWinControl>;
  Text:  string;
  Why:   string;
begin
  AText := '';
  if not FindBuildGroup(Group) then
    Exit('tab "Erzeugen"/"Build" not found');
  FGroupName := Group.Name;
  Form := FindFormByClass(MESSAGE_VIEW_FORM);
  if not Assigned(Form) then
    Exit('Messages window (' + MESSAGE_VIEW_FORM + ') not found');
  Tree := FindBuildTree(Form, FGroupName);
  if Assigned(Tree) then
  begin
    Why := TreeNodesText(Tree, AText, 0);
    if Why <> '' then
      Exit(Why);
    if TextLooksLike(AText, False) then
    begin
      CaptureLog('rtti read ' + Tree.Name);
      Exit('');
    end;
  end;
  { Tab -> tree mapping uncertain (tab closed/reordered): check the
    other trees, but only take one with IDE build output (project frame
    or [dccNN ...] line). }
  Trees := nil;
  CollectTrees(Form, Trees, 0);
  for Other in Trees do
    if (Other <> Tree) and (TreeNodesText(Other, Text, 0) = '')
       and TextLooksLike(Text, True) then
    begin
      CaptureLog('rtti read ' + Other.Name + ' (by content)');
      AText := Text;
      Exit('');
    end;
  if Assigned(Tree) then
  begin
    { Read - the tab just has no compiler output. }
    CaptureLog('rtti read ' + Tree.Name + ' (no compiler output)');
    Exit('');
  end;
  Result := 'tree of tab "' + FGroupName + '" not found';
end;

function TBuildCapture.Capture(out AText: string; out AFailure: string): Boolean;
{ Steps 1-4 from the header. False with AFailure <> '' = failure (report
  visibly); False with AFailure = '' = temporary (clipboard busy). }
var
  Snap:      TViewSnapshot;
  Form:      TCustomForm;
  Tree:      TWinControl;
  PrevFocus: TWinControl;
begin
  Result := False;
  AText := '';
  AFailure := '';
  FGroupName := '';
  { The state BEFORE switching; the view may never have been
    created (Form nil). }
  Snap := TakeViewSnapshot(FindFormByClass(MESSAGE_VIEW_FORM));
  PrevFocus := Screen.ActiveControl;
  if not ShowBuildGroup(FGroupName) then
  begin
    AFailure := 'tab "Erzeugen"/"Build" not found';
    Exit;
  end;
  Form := nil;
  Tree := nil;
  try
    Form := FindFormByClass(MESSAGE_VIEW_FORM);
    if not Assigned(Form) then
    begin
      AFailure := 'Messages window (' + MESSAGE_VIEW_FORM + ') not found';
      Exit;
    end;
    Result := CopyShownTab(Form, AText, AFailure, Tree);
  finally
    CaptureLog('view: ' + RestoreView(Snap, Form, Tree, FGroupName));
    SafeFocus(PrevFocus);
    { The IDE may move the focus even later after ShowMessageView:
      a second time when it reaches its message loop. }
    FFocusWnd := Snap.FocusWnd;
    if (FFocusWnd <> 0) and (FWnd <> 0) then
      PostMessage(FWnd, WM_RESTORE_FOCUS, 0, 0);
  end;
end;

function TBuildCapture.CopyShownTab(AForm: TCustomForm; out AText: string;
  out AFailure: string; out ATree: TWinControl): Boolean;
{ Steps 2-3 on the Build tab already shown. ATree: the tree that step 4
  deselects (nil if none was found). }
var
  Menu:      TPopupMenu;
  SelectAll: TMenuItem;
  CopyItem:  TMenuItem;
  Saved:     TArray<TSavedClipFormat>;
  Mode:      TClipMode;
  Seq:       DWORD;
begin
  Result := False;
  AText := '';
  AFailure := '';
  ATree := nil;
  Menu := PopupMenuOf(AForm);
  if Assigned(Menu) and Assigned(Menu.OnPopup) then
    Menu.OnPopup(Menu);  { the IDE enables/disables the items in OnPopup }
  SelectAll := nil;
  CopyItem := nil;
  if Assigned(Menu) then
  begin
    SelectAll := FindItemByName(Menu.Items, SELECT_ALL_NAMES, 0);
    CopyItem  := FindItemByName(Menu.Items, COPY_NAMES, 0);
  end;
  if not Assigned(SelectAll) or not Assigned(CopyItem) then
  begin
    AFailure := '"Select All" or "Copy" missing in the context menu of the Messages window';
    Exit;
  end;

  ATree := FindBuildTree(AForm, FGroupName);
  { Both items act on the focused tree; Capture gives the focus
    back. }
  SafeFocus(ATree);
  for Mode := Low(TClipMode) to High(TClipMode) do
  begin
    if (Mode = cmNested) and FPreferPlain then
      Continue;
    try
      Clipboard.Open;
    except
      on E: Exception do
      begin
        CaptureLog('clipboard busy: ' + E.Message);
        Exit;  { temporary, no title line }
      end;
    end;
    Saved := nil;
    try
      Saved := SaveClipboardFormats;
      if Mode = cmPlain then
      begin
        { Without bracket: the IDE opens the clipboard itself. Only the
          clipboard sequence number tells whether it really wrote -
          otherwise the old content would count as the build log. }
        Seq := GetClipboardSequenceNumber;
        Clipboard.Close;
        try
          SelectAll.Click;
          CopyItem.Click;
        finally
          Clipboard.Open;
        end;
        if GetClipboardSequenceNumber <> Seq then
          AText := ReadClipboardUnicode
        else
          CaptureLog('plain copy: clipboard unchanged');
      end
      else
      begin
        { Nested: empty first - whatever text is there afterwards was
          written by the IDE. }
        EmptyClipboard;
        try
          SelectAll.Click;
          CopyItem.Click;
        except
          { If the IDE copies bypassing TClipboard, its opening of the
            already open clipboard may fail - then the path without bracket. }
          on E: Exception do
            CaptureLog('nested copy raised ' + E.ClassName + ': ' + E.Message);
        end;
        AText := ReadClipboardUnicode;
      end;
      RestoreClipboardFormats(Saved);
    finally
      FreeSavedFormats(Saved);
      Clipboard.Close;
    end;
    if AText <> '' then
    begin
      if Mode = cmPlain then
        FPreferPlain := True;
      Exit(True);
    end;
  end;
  AFailure := 'nothing copied';
end;

function TBuildCapture.ReadNow(AAfterBuild: Boolean): Boolean;
const
  FILE_TOLERANCE = 2 / SecsPerDay;  { timestamp resolution of the files }
  NO_START_AGE   = 10 / MinsPerDay; { build end without a seen start }
var
  Text:    string;
  Failure: string;
  Why:     string;
  Reason:  string;
  Done:    Boolean;
  MinAge:  TDateTime;
begin
  FLines.Clear;
  FFoundFile  := '';
  FSource     := csNone;
  FSourceName := '';
  FStatus     := '';
  FReadHow    := '';
  FGroupName  := '';
  Done := False;

  DumpMessageView(FindFormByClass(MESSAGE_VIEW_FORM));

  { 1st choice: RTTI - no clipboard, no focus, so also during F9 }
  try
    if FileExists(TPath.Combine(BridgeDir, 'debug.nortti')) then
      Why := 'RTTI disabled (debug.nortti)'   { only for testing the 2nd choice }
    else
      Why := ReadByRtti(Text);
  except
    on E: Exception do
      Why := 'RTTI ' + E.ClassName + ': ' + E.Message;
  end;
  if Why = '' then
  begin
    Done := True;
    FReadHow := 'RTTI';
  end
  else
  begin
    CaptureLog('rtti read failed: ' + Why);
    { 2nd choice: clipboard. After the build only if the IDE is in front
      and nothing is being debugged (otherwise later) and the clipboard
      allows it. }
    if AAfterBuild and IdeBusyElsewhere(Reason) then
    begin
      StartDeferral;
      if FDeferred then
      begin
        FStatus := 'Reading postponed: ' + Reason;
        CaptureLog(FStatus);
        Exit(False);
      end;
    end;
    if AAfterBuild and not ClipboardSafeForAutoRead(Reason) then
      FStatus := 'Messages window not read: ' + Reason
    else if Capture(Text, Failure) then
    begin
      Done := True;
      FReadHow := 'clipboard';
    end
    else if Failure <> '' then
    begin
      FStatus := 'Messages window not readable: ' + Failure;
      if AAfterBuild then
        ReportFailure(Failure);
    end
    else
      FStatus := 'Clipboard in use - Messages window not read';
  end;

  if Done then
  begin
    if StartsStr(#$FEFF, Text) then
      Delete(Text, 1, 1);
    FLines.Text := Text;
    FSource     := csMessageView;
    FSourceName := 'IDE messages (' + FGroupName + ') ' +
      FormatDateTime('hh:nn:ss', Now);
    if not LooksLikeCompilerOutput(FLines) then
    begin
      { Read, just without compiler output: show an empty result, NO
        file fallback (an old log file would bring unrelated messages). }
      FLines.Clear;
      FStatus := Format('Tab "%s" contains no compiler output', [FGroupName]);
    end;
    CaptureLog(Format('read %d lines from tab "%s" via %s',
      [FLines.Count, FGroupName, FReadHow]));
    Exit(True);
  end;

  { Fallback: newest log file of the project group - only one written after
    the start of the last build. }
  try
    if FBuildStart > 0 then
      MinAge := FBuildStart - FILE_TOLERANCE
    else if AAfterBuild then
      MinAge := Now - NO_START_AGE
    else
      MinAge := 0;
    if ScanForLogFile(MinAge) then
      FStatus := FStatus + ' - fallback: ' + ExtractFileName(FFoundFile)
    else if MinAge > 0 then
      FStatus := FStatus + ' - no log file since the build started';
  except
    on E: Exception do
    begin
      FLines.Clear;
      FSource := csNone;
      FStatus := FStatus + ' - fallback failed: ' + E.Message;
    end;
  end;
  CaptureLog('read failed: ' + FStatus);
  Result := FSource <> csNone;
end;

{ ---- Fallback: find log file ---- }

procedure TBuildCapture.CollectProjectDirs;
{ Project group directory, the one above it and the directories of every
  project of the group. }
var
  ModSvc:    IOTAModuleServices;
  ProjGroup: IOTAProjectGroup;
  Project:   IOTAProject;
  J:         Integer;
begin
  FProjectDirs.Clear;
  if not Supports(BorlandIDEServices, IOTAModuleServices, ModSvc) then Exit;
  ProjGroup := ModSvc.MainProjectGroup;
  if ProjGroup = nil then Exit;
  if ProjGroup.FileName <> '' then
  begin
    FProjectDirs.Add(IncludeTrailingPathDelimiter(ExtractFilePath(ProjGroup.FileName)));
    FProjectDirs.Add(IncludeTrailingPathDelimiter(
      ExtractFilePath(ExcludeTrailingPathDelimiter(ExtractFilePath(ProjGroup.FileName)))));
  end;
  for J := 0 to ProjGroup.ProjectCount - 1 do
  begin
    Project := ProjGroup.Projects[J];
    if Assigned(Project) and (Project.FileName <> '') then
      FProjectDirs.Add(IncludeTrailingPathDelimiter(ExtractFilePath(Project.FileName)));
  end;
end;

function TBuildCapture.FindNewestLogFile(AMinAge: TDateTime): string;
var
  SR:   TSearchRec;
  Age:  TDateTime;
  Best: TDateTime;
  Dir:  string;
  Ext:  string;
  I:    Integer;
begin
  Result := '';
  { Only files from AMinAge on (0 = any): older ones belong to earlier builds. }
  Best   := AMinAge;
  for I := 0 to FProjectDirs.Count - 1 do
  begin
    Dir := FProjectDirs[I];
    if (Dir = '') or not DirectoryExists(Dir) then Continue;
    for Ext in ['.log', '.all'] do
      if FindFirst(Dir + '*' + Ext, faAnyFile, SR) = 0 then
      try
        repeat
          if FileAge(Dir + SR.Name, Age) and (Age > Best) then
          begin
            Best   := Age;
            Result := Dir + SR.Name;
          end;
        until FindNext(SR) <> 0;
      finally
        System.SysUtils.FindClose(SR);
      end;
  end;
end;

function TBuildCapture.ScanForLogFile(AMinAge: TDateTime): Boolean;
var
  Found: string;
begin
  FLines.Clear;
  FFoundFile := '';
  CollectProjectDirs;
  Found := FindNewestLogFile(AMinAge);
  if Found <> '' then
  begin
    { Try UTF-8, on decoding error auto-detect the encoding (never hard UTF-8) }
    try
      FLines.LoadFromFile(Found, TEncoding.UTF8);
    except
      FLines.LoadFromFile(Found);
    end;
    FFoundFile  := Found;
    FSource     := csLogFile;
    FSourceName := ExtractFileName(Found);
  end;
  Result := FLines.Count > 0;
end;

{ --------------------------------------------------------------------------- }
{  VS Code bridge: store result + log in %TEMP%\DelphiBuildBridge              }
{                                                                              }
{  The VS Code task deletes build.status/build.log, triggers the build via    }
{  a keystroke and waits for build.status to reappear.                        }
{  build.status is written LAST -> its existence means "done".                }
{ --------------------------------------------------------------------------- }

procedure TBuildCapture.WriteBridgeResult(AResult: TOTACompileResult;
  AWithLog: Boolean);
var
  Dir:    string;
  Status: string;
begin
  try
    Dir := TPath.Combine(TPath.GetTempPath, 'DelphiBuildBridge');
    if not TDirectory.Exists(Dir) then
      TDirectory.CreateDirectory(Dir);

    { 1) Write the log first (clean/background: empty) }
    if AWithLog then
      FLines.SaveToFile(TPath.Combine(Dir, 'build.log'), TEncoding.UTF8)
    else
      TFile.WriteAllText(TPath.Combine(Dir, 'build.log'), '', TEncoding.UTF8);

    { 2) Status last -> its existence signals "build done" to the task }
    case AResult of
      crOTASucceeded:  Status := 'SUCCEEDED';
      crOTAFailed:     Status := 'FAILED';
      crOTABackground: Status := 'BACKGROUND';
    else
      Status := 'UNKNOWN';
    end;
    TFile.WriteAllText(
      TPath.Combine(Dir, 'build.status'),
      Status + sLineBreak + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + sLineBreak,
      TEncoding.UTF8);
  except
    on E: Exception do
      CaptureLog('bridge ' + E.Message);   { the bridge never disturbs the build }
  end;
end;

{ ---- Registration ---- }

procedure RegisterBuildCapture;
var
  Services: IOTACompileServices;
  Watch:    IOTACompileNotifier;
begin
  if Assigned(GBuildCapture) then Exit;
  if not Supports(BorlandIDEServices, IOTACompileServices, Services) then
  begin
    CaptureLog('no IOTACompileServices - capture not registered');
    Exit;
  end;
  GBuildCapture := TBuildCapture.Create;
  Watch := TCompileWatch.Create;
  GWatchIndex := Services.AddNotifier(Watch);
  GWatch := Watch;
end;

procedure UnregisterBuildCapture;
{ Order: first unregister the notifier (the IDE releases its reference),
  then release ours, then the reader including its window. }
var
  Services: IOTACompileServices;
begin
  if GWatchIndex >= 0 then
  begin
    try
      if Supports(BorlandIDEServices, IOTACompileServices, Services) then
        Services.RemoveNotifier(GWatchIndex);
    except
      on E: Exception do
        CaptureLog('RemoveNotifier ' + E.Message);
    end;
    GWatchIndex := -1;
  end;
  GWatch := nil;
  GListener := nil;
  FreeAndNil(GBuildCapture);
end;

initialization

finalization
  { Safety net in case the teardown via BuildLensIDEWin never ran. }
  UnregisterBuildCapture;

end.
