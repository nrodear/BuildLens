unit BuildLogCapture;

{
  Liest nach jedem Build in der IDE das Build-Log - so wie reDelphix
  (Vorlage: StaticCodeAnalyserIDE\uIDECompilerMessages.pas, Stufe 2).

  WEG: Die ToolsAPI kann Meldungen nur schreiben, nicht lesen; MSBuild-Builds
  der IDE schreiben keine Log-Datei. Also wird der Reiter "Erzeugen"/"Build"
  des Meldungsfensters gelesen.

  1. WAHL - OHNE ZWISCHENABLAGE (RTTI, gemessen D12): je Reiter ein Baum
     TBetterHintWindowVirtualDrawTree "MessageTreeViewN"; seine Basisklasse
     TZombieTestableVirtualDrawTree hat die oeffentliche Funktion
     ZombieGetText(Node, Column) - dieselbe Zeile wie "Kopieren". Ueber RTTI
     werden GetFirst/GetNext/GetNodeLevel/ZombieGetText gerufen. Der Baum des
     Build-Reiters: IOTAMessageServices.GetGroup('Build'/'Erzeugen'/...)
     liefert den Namen, die Reiterleiste (TTabSet "MessageGroups") dessen
     Index N, der Baum heisst MessageTreeViewN (passt der Text nicht, werden
     die anderen Baeume geprueft). Kein Umschalten, kein Fokuswechsel, keine
     Ablage - darum auch waehrend F9/Debuggen sofort.

  2. WAHL - ZWISCHENABLAGE (nur wenn RTTI fehlt, z. B. nach IDE-Update):
    1. ShowMessageView(Build-Gruppe) - den Build-Reiter nach vorn holen;
    2. im Lokalmenue des TMessageViewForm die Eintraege EditSelectAll und
       EditCopyItem klicken (nur ueber den Komponentennamen -
       sprachunabhaengig);
    3. Text aus der Zwischenablage - nur, was die IDE dabei wirklich
       geschrieben hat (geschachtelt: Ablage vorher geleert; ohne Klammer:
       GetClipboardSequenceNumber vorher/nachher);
    4. Ansicht zuruecksetzen: Markierung des Baums aufheben (ClearSelection
       ueber RTTI), vorher aktiven Reiter wieder zeigen, Andock-Seite
       zuruecksetzen, vorher unsichtbare Ansicht wieder verbergen, Fokus
       zurueckgeben - sofort und noch einmal ueber eine gepostete Nachricht.
     Nach einem Build (nicht beim Knopf) nur, wenn die IDE Vordergrund-
     fenster ist und kein Debug-Prozess laeuft (sonst verschoben, bis das
     gilt - Timer) und wenn die Ablage keinem anderen Programm mit eigenen
     Formaten/grossen Daten gehoert (sonst Datei-Rueckfall).
  Der Text fuellt Lines; danach werden die VS-Code-Bruecke geschrieben und
  der Abnehmer (das Toolfenster, SetCaptureListener) benachrichtigt.

  ZWISCHENABLAGE (nur 2. Wahl): vor dem Kopieren werden ALLE Formate gesichert und danach
  zurueckgespielt (HGLOBAL-Formate als Bytes, CF_ENHMETAFILE als Kopie;
  reine GDI-/Privat-Handles lassen sich nicht kopieren). Damit die Kopie
  nicht im Zwischenablage-Verlauf (Win+V) landet, haelt der Leser die Ablage
  SELBST offen (Vcl.Clipbrd.Clipboard.Open), waehrend die IDE kopiert: die
  IDE schreibt ueber dasselbe TClipboard-Objekt (vcl-Laufzeitpaket), ihr
  Open/Close schachtelt nur, und erst unser Close macht die Aenderung
  sichtbar - dann schon mit dem zurueckgespielten Inhalt und den Markern
  'ExcludeClipboardContentFromMonitorProcessing',
  'CanIncludeInClipboardHistory'=0 und 'CanUploadToCloudClipboard'=0.
  Kopiert die IDE an TClipboard vorbei, folgt ein zweiter Versuch ohne
  Klammer ('plain'), bei dem die Kopie im Verlauf landen KANN.

  ZEITPUNKT: IOTACompileNotifier. Im Notifier wird nichts gelesen -
  ProjectGroupCompileFinished (bzw. ProjectCompileFinished ohne Gruppe)
  postet nur eine Nachricht an ein eigenes Hilfsfenster; gelesen wird, wenn
  die IDE ihre Nachrichtenschleife wieder erreicht. Clean und Hintergrund-
  Compile (crOTABackground) lesen nichts (die Bruecke meldet sie trotzdem).

  FEHLT ETWAS (IDE-Update benennt Reiter/Menueeintraege um): sichtbar
  melden, nie still - Status (Statuszeile im Toolfenster), OutputDebugString
  (Praefix 'BuildLogStats') und einmal je IDE-Sitzung eine Titelzeile in
  der eigenen Gruppe 'Build Log Stats' des Meldungsfensters.

  RUECKFALL: scheitert das Lesen, wird die juengste *.log-/*.all-Datei in
  den Verzeichnissen der Projektgruppe geladen - nur eine, die nach dem
  Start des letzten Builds geschrieben wurde (sonst kaeme ein altes Log mit
  fremden Fehlern). Wurde der Reiter gelesen, enthaelt aber keine
  Compiler-Ausgabe, gibt es ein leeres Ergebnis und keinen Rueckfall.

  DIAGNOSE: liegt %TEMP%\DelphiBuildBridge\debug.on, geht jede CaptureLog-
  Zeile zusaetzlich nach debug.log, und vor jedem Lesen wird der Aufbau des
  Meldungsfensters samt RTTI der Baeume dort protokolliert. debug.nortti
  schaltet die 1. Wahl ab (Test der Zwischenablage).

  VS-CODE-BRUECKE (%TEMP%\DelphiBuildBridge): build.log (Lines) und zuletzt
  build.status - dessen Existenz heisst fuer den VS-Code-Task "fertig".

  ABBAU (UnregisterBuildCapture): Notifier ab, Hilfsfenster weg (damit
  verfallen gepostete Nachrichten), Leser frei. Die finalization ist nur
  das Netz.

  Jeder Einstieg aus der IDE (Notifier, WndProc) faengt alle Ausnahmen -
  eine entwischte Ausnahme reisst bds.exe mit.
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
    FReported:    Boolean;   { Titelzeile im Meldungsfenster schon gezeigt }
    FPreferPlain: Boolean;   { geschachteltes Kopieren hat nie Text geliefert }
    FFocusWnd:    HWND;      { Fokus vor dem Lesen (WM_RESTORE_FOCUS) }
    FBuildStart:  TDateTime; { Start des letzten Builds, 0 = keiner gesehen }
    FDeferred:    Boolean;   { Lesen nach dem Build wartet auf die IDE (Timer) }
    FReadHow:     string;    { 'RTTI' / 'Zwischenablage' - fuer Status/Log }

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

    { aus dem Notifier }
    procedure GroupStarted(AMode: TOTACompileMode);
    procedure ProjectStarted(AMode: TOTACompileMode);
    procedure Finished(AResult: TOTACompileResult; AGroup: Boolean);

    { Liest den Build-Reiter jetzt (auch per Knopf im Toolfenster); scheitert
      das, Rueckfall auf die juengste Log-Datei. True = ein Ergebnis liegt
      vor (Source <> csNone; Lines kann leer sein, wenn der Reiter gelesen
      wurde, aber keine Compiler-Ausgabe hatte). AAfterBuild: Ausfall
      zusaetzlich einmal je Sitzung im Meldungsfenster melden, Zwischen-
      ablage nur unter Bedingungen (siehe Kopf). Nur im IDE-Hauptthread. }
    function ReadNow(AAfterBuild: Boolean = False): Boolean;
    { Nur der Rueckfall: juengste *.log/*.all der Projektgruppe laden, die
      nicht aelter als AMinAge ist (0 = jede). }
    function ScanForLogFile(AMinAge: TDateTime = 0): Boolean;

    property Lines:      TStringList    read FLines;
    property FoundFile:  string         read FFoundFile;   { Rueckfall-Datei }
    property Source:     TCaptureSource read FSource;
    property SourceName: string         read FSourceName;  { fuer die Anzeige }
    property Status:     string         read FStatus;      { '' = ok, sonst Hinweis/Fehler }
  end;

var
  GBuildCapture: TBuildCapture = nil;

{ Anmelden/Abbauen (idempotent). }
procedure RegisterBuildCapture;
procedure UnregisterBuildCapture;

{ Ein Abnehmer (das Toolfenster) wird nach jedem gelesenen Build gerufen.
  ClearCaptureListener loescht nur, wenn AOwner der eingetragene ist. }
procedure SetCaptureListener(const AEvent: TNotifyEvent);
procedure ClearCaptureListener(AOwner: TObject);

{ Debug-Ausgabe mit Praefix 'BuildLogStats ' (OutputDebugString). }
procedure CaptureLog(const AText: string);

implementation

uses
  System.IOUtils, System.TypInfo, System.Rtti, System.StrUtils,
  Vcl.Menus, Vcl.Clipbrd,
  BuildLogParser;

const
  WM_READ_MESSAGES  = WM_USER + 1;  { eigenes Hilfsfenster - Wert frei }
  WM_RESTORE_FOCUS  = WM_USER + 2;
  DEFER_TIMER_ID    = 1;            { verschobenes Lesen nach dem Build }
  DEFER_INTERVAL_MS = 1000;
  MESSAGE_VIEW_FORM = 'TMessageViewForm';
  MESSAGE_TREE_PART = 'MessageTreeView';
  OWN_GROUP         = 'Build Log Stats';
  { Gemessen D12+D13 (reDelphix Stufe 0); weitere Namen nur nach Messung. }
  SELECT_ALL_NAMES : array[0..1] of string = ('EditSelectAll', 'MVSelectAll');
  COPY_NAMES       : array[0..1] of string = ('EditCopyItem', 'MVCopyItem');
  { Gruppenname des Build-Reiters: API-Name, dazu Beschriftungen je
    IDE-Sprache. }
  BUILD_GROUP_NAMES : array[0..3] of string = ('Build', 'Erzeugen',
    'Construire', 'Compilar');

type
  TClipMode = (cmNested, cmPlain);

  TSavedClipFormat = record
    Format: UINT;
    Data:   TBytes;        { HGLOBAL-Formate }
    Emf:    HENHMETAFILE;  { CF_ENHMETAFILE (eigene Kopie), sonst 0 }
  end;

  { Eine Andock-Seite ueber dem Meldungsfenster (Eigenschaft ActivePage). }
  TPageSnap = record
    Host: TControl;
    Page: TObject;
  end;

  { Die Ansicht vor dem Lesen. Gilt nur innerhalb von Capture -
    Objektverweise ueberleben keinen Nachrichtenumlauf; nach aussen geht
    nur FocusWnd (ein Fenster-Handle, IsWindow prueft es). }
  TViewSnapshot = record
    FormExisted: Boolean;
    WasVisible:  Boolean;
    TabHolder:   TWinControl;  { Reiterleiste ('Tabs' + 'TabIndex'), nil = keine }
    TabIndex:    Integer;
    TabCaption:  string;       { Beschriftung des aktiven Reiters }
    Pages:       TArray<TPageSnap>;
    FocusWnd:    HWND;
  end;

  { Der Notifier haelt nur die Weiterleitung; Zustand liegt im Leser. }
  TCompileWatch = class(TInterfacedObject, IOTACompileNotifier)
  public
    procedure ProjectCompileStarted(const Project: IOTAProject; Mode: TOTACompileMode);
    procedure ProjectCompileFinished(const Project: IOTAProject; Result: TOTACompileResult);
    procedure ProjectGroupCompileStarted(Mode: TOTACompileMode);
    procedure ProjectGroupCompileFinished(Result: TOTACompileResult);
  end;

var
  GWatch:      IOTACompileNotifier = nil;  { haelt den Notifier am Leben }
  GWatchIndex: Integer = -1;
  GListener:   TNotifyEvent = nil;

{ ---- Debug-Ausgabe, Abnehmer ---- }

function BridgeDir: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'DelphiBuildBridge');
end;

procedure CaptureLog(const AText: string);
{ Zusaetzlich in %TEMP%\DelphiBuildBridge\debug.log, solange dort eine
  Datei debug.on liegt (Fehlersuche ohne Debug-Viewer). }
var
  Dir: string;
begin
  OutputDebugString(PChar('BuildLogStats ' + AText));
  try
    Dir := BridgeDir;
    if FileExists(TPath.Combine(Dir, 'debug.on')) then
      TFile.AppendAllText(TPath.Combine(Dir, 'debug.log'),
        FormatDateTime('hh:nn:ss.zzz ', Now) + AText + sLineBreak, TEncoding.UTF8);
  except
    { Protokoll darf nie stoeren }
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

{ ---- Zwischenablage (nur bei offener Ablage aufrufen) ---- }

function IsHandleFormat(AFormat: UINT): Boolean;
{ Formate, deren Daten kein HGLOBAL mit Bytes sind. }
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
    { Handle-Formate (CF_BITMAP, ...) bildet Windows aus CF_DIB bzw.
      CF_ENHMETAFILE selbst nach. }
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
  { Bei Erfolg gehoert der Block der Ablage, sonst uns. }
  if SetClipboardData(AFormat, H) = 0 then
    GlobalFree(H);
end;

procedure PutHistoryMarkers;
{ Verlauf (Win+V), Cloud-Ablage und Ablage-Beobachter sollen den
  zurueckgespielten Inhalt nicht noch einmal aufnehmen. }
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
      { Bei Erfolg gehoert die Kopie der Ablage. }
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

{ ---- Meldungsfenster ---- }

function FindBuildGroup(out AGroup: IOTAMessageGroup): Boolean;
{ Die Gruppe des Build-Reiters, ohne etwas umzuschalten. }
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
{ Text aller Knoten des Baums OHNE Zwischenablage und ohne die Ansicht zu
  aendern. Der Baum der IDE ist ein TVirtualDrawTree (kein ContentToText);
  die IDE-Klasse TZombieTestableVirtualDrawTree hat aber die oeffentliche
  Funktion ZombieGetText(Node, Column) - dieselbe Zeile, die "Kopieren"
  liefert. Durchlaufen wird mit GetFirst/GetNext (alle Knoten, auch
  eingeklappte Kinder; Kinder eingerueckt), alles ueber RTTI, weil die Units
  intern sind. AMaxNodes <= 0 = alle. '' = gelesen, sonst der Grund. }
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
  { NoColumn (-1): der Baum hat keine Kopfspalten. }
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
{ Nur bei debug.on: Aufbau des Meldungsfensters und die RTTI der Baeume. }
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

{ ---- Ansicht zuruecksetzen ---- }

function HasProp(AObj: TObject; const AName: string; AKind: TTypeKind): Boolean;
var
  Info: PPropInfo;
begin
  Info := GetPropInfo(AObj, AName);
  Result := Assigned(Info) and (Info^.PropType^.Kind = AKind);
end;

function FindTabHolder(AParent: TWinControl; ADepth: Integer): TWinControl;
{ Die Reiterleiste des Meldungsfensters: ein Steuerelement mit den
  veroeffentlichten Eigenschaften Tabs (TStrings) und TabIndex - TTabSet
  und TTabControl haben beide; welches die IDE nimmt, ist intern. }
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
    { Angedockt: die Seite eines Andock-Reiters darueber (ActivePage). }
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
{ '' = Markierung aufgehoben, sonst der Grund. Der Baum der IDE ist ein
  VirtualTree; seine Unit ist intern, darum ueber RTTI und nur die Form
  ohne Parameter. }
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
{ Alle Meldungsbaeume (einer je Reiter). Showing taugt nicht zur Auswahl -
  gemessen D12: bei sichtbarem Fenster melden ALLE Baeume Showing. }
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
{ Der Baum des Reiters AGroupName: Objects[] der Reiterleiste, wenn sie ihn
  traegt, sonst MessageTreeView<Reiterindex> (gemessen D12: Reiter
  "Erzeugen" = Index 0 = MessageTreeView0), bei nur einem Baum dieser. }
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
{ Darf das Lesen ueber die Zwischenablage (Reiter umschalten, Fokus) jetzt
  laufen? Nicht, wenn die IDE nicht Vordergrundfenster ist oder ein
  Debug-Prozess laeuft (F9: das Programm startet gerade). }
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
    AReason := 'IDE nicht im Vordergrund'
  else if Supports(BorlandIDEServices, IOTADebuggerServices, Dbg)
          and (Dbg.ProcessCount > 0) then
    AReason := 'Debug-Sitzung laeuft';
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
{ Nach einem Build (nicht beim Knopf): die Ablage nur anfassen, wenn sie
  der IDE gehoert oder nur schlichten, kleinen Text haelt. Sonst gingen
  beim Sichern/Zurueckspielen Excel-Kopierbereich, OLE-Daten, Explorer-
  Ausschneiden usw. verloren, und verzoegert gerenderte Office-Formate
  bremsen. }
const
  MAX_FOREIGN_TEXT = 1024 * 1024;
var
  Owner:  HWND;
  Pid:    DWORD;
  Format: UINT;
  H:      THandle;
begin
  AReason := '';
  { Gehoert sie der IDE selbst, darf sie benutzt werden; ohne Besitzer oder
    mit fremdem Besitzer entscheiden die Formate. }
  Owner := GetClipboardOwner;
  if Owner <> 0 then
  begin
    Pid := 0;
    GetWindowThreadProcessId(Owner, Pid);
    if Pid = GetCurrentProcessId then Exit(True);
  end;
  if not OpenClipboard(0) then
  begin
    AReason := 'Zwischenablage belegt';
    Exit(False);
  end;
  try
    Format := EnumClipboardFormats(0);
    while Format <> 0 do
    begin
      if not IsPlainClipFormat(Format) then
      begin
        AReason := 'Zwischenablage eines anderen Programms enthaelt mehr als Text';
        Exit(False);
      end;
      Format := EnumClipboardFormats(Format);
    end;
    if IsClipboardFormatAvailable(CF_UNICODETEXT) then
    begin
      H := GetClipboardData(CF_UNICODETEXT);
      if (H <> 0) and (GlobalSize(H) > MAX_FOREIGN_TEXT) then
      begin
        AReason := 'grosser Text eines anderen Programms in der Zwischenablage';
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
{ Schritt 4 ohne den Fokus (den gibt Capture zurueck). Liefert, was griff -
  fuer die Debug-Ausgabe. Jeder Teil einzeln abgesichert. }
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
  { Fenster zuerst: gepostete, noch nicht gelesene Nachrichten verfallen. }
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
  { Ein noch wartendes Lesen gilt dem alten Build - der neue liest selbst. }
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
  { Einzelprojekt (Umschalt+F9 ohne Gruppen-Build): hier selbst merken. }
  if not FGroupActive then
  begin
    FSkipRead := AMode = cmOTAClean;
    NoteBuildStart;
  end;
end;

procedure TBuildCapture.Finished(AResult: TOTACompileResult; AGroup: Boolean);
{ Ohne Gruppe liest das Projekt-Ende, mit Gruppe erst ihr Ende - sonst
  wuerde nach jedem Projekt einer Gruppe einmal gelesen. }
begin
  if AGroup then
    FGroupActive := False
  else if FGroupActive then
    Exit;
  FResult := AResult;
  if FSkipRead or (AResult = crOTABackground) then
  begin
    { Nichts lesen, aber der VS-Code-Task wartet auf build.status. }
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
{ Jeder Schritt einzeln abgesichert: Bruecke und Abnehmer laufen auch,
  wenn das Lesen scheitert - nur nicht, solange es verschoben ist (dann
  ruft DeferralTick spaeter noch einmal). }
begin
  try
    ReadNow(True);
  except
    on E: Exception do
    begin
      FStatus := 'Build-Log nicht gelesen: ' + E.ClassName + ': ' + E.Message;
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
{ Zweiter Versuch: hatte vor dem Lesen ein Fenster dieses Threads den
  Fokus und hat ihn jetzt ein anderes, bekommt er ihn zurueck. Ein
  inzwischen zerstoertes oder verborgenes Fenster nicht. }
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
{ Einmal je IDE-Sitzung eine Titelzeile in der eigenen Gruppe des
  Meldungsfensters - sichtbar auch bei geschlossenem Toolfenster. }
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
    Services.AddTitleMessage('Build Log Stats konnte das Build-Log nicht aus ' +
      'dem Meldungsfenster lesen: ' + AReason + '. Rueckfall auf *.log-Dateien; ' +
      'dieser Hinweis erscheint einmal je IDE-Sitzung.', Group);
  except
    on E: Exception do
      CaptureLog('notice ' + E.Message);
  end;
end;

function TBuildCapture.ReadByRtti(out AText: string): string;
{ 1. Wahl (siehe Kopf): Baum des Build-Reiters ueber RTTI lesen - ohne
  Umschalten, Fokus oder Zwischenablage. '' = gelesen (AText kann leer
  sein: Reiter ohne Inhalt), sonst der Grund fuer den Rueckfall. }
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
    Exit('Reiter "Erzeugen"/"Build" nicht gefunden');
  FGroupName := Group.Name;
  Form := FindFormByClass(MESSAGE_VIEW_FORM);
  if not Assigned(Form) then
    Exit('Meldungsfenster (' + MESSAGE_VIEW_FORM + ') nicht gefunden');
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
  { Zuordnung Reiter -> Baum unsicher (Reiter geschlossen/neu geordnet):
    die anderen Baeume pruefen, aber nur einen mit IDE-Build-Ausgabe
    nehmen (Projektrahmen oder [dccNN ...]-Zeile). }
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
    { Gelesen - der Reiter hat nur keine Compiler-Ausgabe. }
    CaptureLog('rtti read ' + Tree.Name + ' (no compiler output)');
    Exit('');
  end;
  Result := 'Baum des Reiters "' + FGroupName + '" nicht gefunden';
end;

function TBuildCapture.Capture(out AText: string; out AFailure: string): Boolean;
{ Schritte 1-4 aus dem Kopf. False mit AFailure <> '' = Ausfall (sichtbar
  melden); False mit AFailure = '' = voruebergehend (Ablage belegt). }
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
  { Der Zustand VOR dem Umschalten; die Ansicht kann noch nie erzeugt
    worden sein (Form nil). }
  Snap := TakeViewSnapshot(FindFormByClass(MESSAGE_VIEW_FORM));
  PrevFocus := Screen.ActiveControl;
  if not ShowBuildGroup(FGroupName) then
  begin
    AFailure := 'Reiter "Erzeugen"/"Build" nicht gefunden';
    Exit;
  end;
  Form := nil;
  Tree := nil;
  try
    Form := FindFormByClass(MESSAGE_VIEW_FORM);
    if not Assigned(Form) then
    begin
      AFailure := 'Meldungsfenster (' + MESSAGE_VIEW_FORM + ') nicht gefunden';
      Exit;
    end;
    Result := CopyShownTab(Form, AText, AFailure, Tree);
  finally
    CaptureLog('view: ' + RestoreView(Snap, Form, Tree, FGroupName));
    SafeFocus(PrevFocus);
    { Die IDE kann den Fokus nach ShowMessageView noch spaeter
      verschieben: ein zweites Mal, wenn sie ihre Nachrichtenschleife
      erreicht. }
    FFocusWnd := Snap.FocusWnd;
    if (FFocusWnd <> 0) and (FWnd <> 0) then
      PostMessage(FWnd, WM_RESTORE_FOCUS, 0, 0);
  end;
end;

function TBuildCapture.CopyShownTab(AForm: TCustomForm; out AText: string;
  out AFailure: string; out ATree: TWinControl): Boolean;
{ Schritte 2-3 auf dem schon gezeigten Build-Reiter. ATree: der Baum, den
  Schritt 4 entmarkiert (nil, wenn keiner gefunden wurde). }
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
    Menu.OnPopup(Menu);  { die IDE schaltet die Eintraege in OnPopup }
  SelectAll := nil;
  CopyItem := nil;
  if Assigned(Menu) then
  begin
    SelectAll := FindItemByName(Menu.Items, SELECT_ALL_NAMES, 0);
    CopyItem  := FindItemByName(Menu.Items, COPY_NAMES, 0);
  end;
  if not Assigned(SelectAll) or not Assigned(CopyItem) then
  begin
    AFailure := '"Alles markieren" oder "Kopieren" fehlt im Lokalmenue des Meldungsfensters';
    Exit;
  end;

  ATree := FindBuildTree(AForm, FGroupName);
  { Beide Eintraege wirken auf den fokussierten Baum; den Fokus gibt
    Capture zurueck. }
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
        Exit;  { voruebergehend, keine Titelzeile }
      end;
    end;
    Saved := nil;
    try
      Saved := SaveClipboardFormats;
      if Mode = cmPlain then
      begin
        { Ohne Klammer: die IDE oeffnet die Ablage selbst. Ob sie wirklich
          geschrieben hat, sagt nur die Folgenummer der Ablage - sonst
          gaelte der alte Inhalt als Build-Log. }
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
        { Geschachtelt: erst leeren - was danach an Text da ist, hat die
          IDE geschrieben. }
        EmptyClipboard;
        try
          SelectAll.Click;
          CopyItem.Click;
        except
          { Kopiert die IDE an TClipboard vorbei, kann ihr Oeffnen der
            offenen Ablage scheitern - dann der Weg ohne Klammer. }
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
  AFailure := 'nichts kopiert';
end;

function TBuildCapture.ReadNow(AAfterBuild: Boolean): Boolean;
const
  FILE_TOLERANCE = 2 / SecsPerDay;  { Zeitstempel-Aufloesung der Dateien }
  NO_START_AGE   = 10 / MinsPerDay; { Build-Ende ohne gesehenen Start }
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

  { 1. Wahl: RTTI - ohne Ablage, ohne Fokus, darum auch waehrend F9 }
  try
    if FileExists(TPath.Combine(BridgeDir, 'debug.nortti')) then
      Why := 'RTTI abgeschaltet (debug.nortti)'   { nur zum Testen der 2. Wahl }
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
    { 2. Wahl: Zwischenablage. Nach dem Build nur, wenn die IDE vorn ist
      und nichts debuggt (sonst spaeter) und die Ablage es vertraegt. }
    if AAfterBuild and IdeBusyElsewhere(Reason) then
    begin
      StartDeferral;
      if FDeferred then
      begin
        FStatus := 'Lesen verschoben: ' + Reason;
        CaptureLog(FStatus);
        Exit(False);
      end;
    end;
    if AAfterBuild and not ClipboardSafeForAutoRead(Reason) then
      FStatus := 'Meldungsfenster nicht gelesen: ' + Reason
    else if Capture(Text, Failure) then
    begin
      Done := True;
      FReadHow := 'Zwischenablage';
    end
    else if Failure <> '' then
    begin
      FStatus := 'Meldungsfenster nicht lesbar: ' + Failure;
      if AAfterBuild then
        ReportFailure(Failure);
    end
    else
      FStatus := 'Zwischenablage belegt - Meldungsfenster nicht gelesen';
  end;

  if Done then
  begin
    if StartsStr(#$FEFF, Text) then
      Delete(Text, 1, 1);
    FLines.Text := Text;
    FSource     := csMessageView;
    FSourceName := 'IDE-Meldungen (' + FGroupName + ') ' +
      FormatDateTime('hh:nn:ss', Now);
    if not LooksLikeCompilerOutput(FLines) then
    begin
      { Gelesen, nur ohne Compiler-Ausgabe: leeres Ergebnis zeigen, KEIN
        Datei-Rueckfall (eine alte Log-Datei braechte fremde Meldungen). }
      FLines.Clear;
      FStatus := Format('Reiter "%s" enthaelt keine Compiler-Ausgabe', [FGroupName]);
    end;
    CaptureLog(Format('read %d lines from tab "%s" via %s',
      [FLines.Count, FGroupName, FReadHow]));
    Exit(True);
  end;

  { Rueckfall: juengste Log-Datei der Projektgruppe - nur eine, die nach dem
    Start des letzten Builds geschrieben wurde. }
  try
    if FBuildStart > 0 then
      MinAge := FBuildStart - FILE_TOLERANCE
    else if AAfterBuild then
      MinAge := Now - NO_START_AGE
    else
      MinAge := 0;
    if ScanForLogFile(MinAge) then
      FStatus := FStatus + ' - Rueckfall: ' + ExtractFileName(FFoundFile)
    else if MinAge > 0 then
      FStatus := FStatus + ' - keine Log-Datei seit dem Build-Start';
  except
    on E: Exception do
    begin
      FLines.Clear;
      FSource := csNone;
      FStatus := FStatus + ' - Rueckfall gescheitert: ' + E.Message;
    end;
  end;
  CaptureLog('read failed: ' + FStatus);
  Result := FSource <> csNone;
end;

{ ---- Rueckfall: Log-Datei suchen ---- }

procedure TBuildCapture.CollectProjectDirs;
{ Projektgruppenverzeichnis, das darueber und die Verzeichnisse jedes
  Projekts der Gruppe. }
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
  { Nur Dateien ab AMinAge (0 = jede): aeltere gehoeren zu frueheren Builds. }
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
    { UTF-8 versuchen, bei Dekodierfehler Auto-Encoding (nie hart UTF-8) }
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
{  VS-Code-Bruecke: Ergebnis + Log in %TEMP%\DelphiBuildBridge ablegen         }
{                                                                              }
{  Der VS-Code-Task loescht build.status/build.log, triggert den Build per     }
{  Tastendruck und wartet auf das Wiederauftauchen von build.status.           }
{  build.status wird ZULETZT geschrieben -> dessen Existenz heisst "fertig".   }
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

    { 1) Log zuerst schreiben (Clean/Hintergrund: leer) }
    if AWithLog then
      FLines.SaveToFile(TPath.Combine(Dir, 'build.log'), TEncoding.UTF8)
    else
      TFile.WriteAllText(TPath.Combine(Dir, 'build.log'), '', TEncoding.UTF8);

    { 2) Status zuletzt -> Existenz signalisiert dem Task "Build fertig" }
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
      CaptureLog('bridge ' + E.Message);   { die Bruecke stoert den Build nie }
  end;
end;

{ ---- Anmeldung ---- }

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
{ Reihenfolge: erst den Notifier abmelden (die IDE gibt ihre Referenz
  frei), dann unsere loesen, dann Leser samt Fenster. }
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
  { Netz fuer den Fall, dass der Abbau ueber BuildLogIDEWin nie lief. }
  UnregisterBuildCapture;

end.
