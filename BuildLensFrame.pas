unit BuildLensFrame;

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.IniFiles, System.Types,
  System.Generics.Collections, System.Generics.Defaults, System.Math,
  System.StrUtils, System.Masks,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.Themes,
  ToolsAPI,
  BuildLensParser, BuildLensHints, BuildLensCapture, BuildLensTheme;

type
  { Self-drawn versions under the standard names (BuildLensTheme):
    the form (.dfm) names TButton etc., and when loading, the reader takes
    the class the field is declared with in the frame - i.e. these. This
    keeps the form editable in the IDE designer with standard
    components. }
  TButton      = class(TLensButton);
  TCheckBox    = class(TLensCheckBox);
  TComboBox    = class(TLensComboBox);
  TEdit        = class(TLensEdit);
  TLabel       = class(TLensLabel);
  TMemo        = class(TLensMemo);
  TListView    = class(TLensListView);
  TPageControl = class(TLensPageControl);
  TTabSheet    = class(TLensTabSheet);

  TCodeRow = record
    Code:  string;
    Kind:  TMessageKind;
    Count: Integer;
    Desc:  string;
  end;

  { One bar of the overview. }
  TChartItem = record
    Text:  string;
    Value: Integer;
    Color: TColor;
  end;
  TChartItems = TArray<TChartItem>;

  TMessageKinds = set of TMessageKind;

  { Window theme: System = light or dark like the IDE theme. }
  TLensTheme = (ltSystem, ltLight, ltDark);

  { Filter of the "Code" tab. All parts apply together (AND); empty parts
    do not filter. Code and file: exact (case-insensitive) or as a mask
    with * and ?; text: fuzzy search over code, file name, line and
    message (FuzzyTextMatches). }
  TMsgFilter = record
    Kinds:    TMessageKinds;
    Code:     string;
    FileName: string;
    Text:     string;
    class function All: TMsgFilter; static;
    function IsAll: Boolean;
    function SameAs(const B: TMsgFilter): Boolean;
    function Matches(const AMsg: TBuildMessage): Boolean;
  end;

  { Clickable row of the overview. }
  TOvTarget = (otKind, otCode, otFile, otErrorFile, otSymbol);
  TOvHit = record
    R:      TRect;
    Target: TOvTarget;
    Key:    string;
    Kind:   TMessageKind;   { otKind only }
    Value:  Integer;        { 0 = not clickable }
  end;

  TBuildLensFrame = class(TFrame)
    pnlTop:         TPanel;
    btnOpen:        TButton;
    btnClear:       TButton;
    btnFromIDE:     TButton;
    lblInfo:        TLabel;
    lblErrorSummary: TLabel;
    pgcMain:        TPageControl;
    tsStatistik:    TTabSheet;
    memoStats:      TMemo;
    tsFehlercodes:  TTabSheet;
    lvCodes:        TListView;
    tsCode:         TTabSheet;
    pnlCodeFilter:  TPanel;
    lblCodeFilter:  TLabel;
    cmbCode:        TComboBox;
    btnFilter:      TButton;
    lblCodeCount:   TLabel;
    pnlHint:        TPanel;
    lblHintTitle:   TLabel;
    memoHint:       TMemo;
    lvCodeResult:   TListView;
    pnlRawLine:     TPanel;
    memoRawLine:    TMemo;
    pnlStatus:      TPanel;
    lblStatus:      TLabel;
    tsRohlog:       TTabSheet;
    memoLog:        TMemo;
    dlgOpen:        TOpenDialog;
    mnuRecent:      TPopupMenu;
    btnRecent:      TButton;
    tsUebersicht:   TTabSheet;
    pbOverview:     TPaintBox;
    lblFileFilter:  TLabel;
    cmbFile:        TComboBox;
    lblTextFilter:  TLabel;
    edtText:        TEdit;
    chkFehler:      TCheckBox;
    chkWarnung:     TCheckBox;
    chkHinweis:     TCheckBox;
    btnUndoFilter:  TButton;
    btnResetFilter: TButton;
    mnuResult:      TPopupMenu;
    miOnlyFile:     TMenuItem;
    miOnlyCode:     TMenuItem;
    miOnlyKind:     TMenuItem;
    miResultSep:    TMenuItem;
    miOpenInEditor: TMenuItem;
    btnTheme:       TButton;
    procedure btnThemeClick(Sender: TObject);
    procedure pbOverviewPaint(Sender: TObject);
    procedure pbOverviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pbOverviewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pbOverviewMouseLeave(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnRecentClick(Sender: TObject);
    procedure lvCodesColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvCodesDblClick(Sender: TObject);
    procedure btnFilterClick(Sender: TObject);
    procedure cmbFilterSelect(Sender: TObject);
    procedure FilterKeyPress(Sender: TObject; var Key: Char);
    procedure chkKindClick(Sender: TObject);
    procedure btnUndoFilterClick(Sender: TObject);
    procedure btnResetFilterClick(Sender: TObject);
    procedure mnuResultPopup(Sender: TObject);
    procedure miRestrictClick(Sender: TObject);
    procedure miOpenInEditorClick(Sender: TObject);
    procedure lvCodeResultColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvCodeResultDblClick(Sender: TObject);
    procedure lvCodeResultSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure btnFromIDEClick(Sender: TObject);
  private
    FStats:       TBuildStats;
    FCodeRows:    TArray<TCodeRow>;
    FSortCol:     Integer;
    FSortAsc:     Boolean;
    FCodeSortCol: Integer;
    FCodeSortAsc: Boolean;
    FCodeMsgs:    TArray<TBuildMessage>;
    FRecentFiles: TStringList;
    { filter of the "Code" tab and its history (undo) }
    FFilter:      TMsgFilter;
    FFilterUndo:  TList<TMsgFilter>;
    FUpdatingUI:  Boolean;
    { overview (tab 1): filled when the statistics are rebuilt }
    FOvHasData:   Boolean;
    FOvTotals:    array[TMessageKind] of Integer;
    FOvCodes:     TArray<TCountPair>;
    FOvFiles:     TArray<TCountPair>;
    FOvErrFiles:  TArray<TCountPair>;
    FOvSymbols:   TArray<TCountPair>;
    FOvHits:      TArray<TOvHit>;   { filled while painting }
    FOvHover:     Integer;          { index into FOvHits, -1 = none }
    FOvBuffer:    TBitmap;          { paint buffer against flicker }
    { theme (System/Light/Dark), stored in settings.ini }
    FTheme:       TLensTheme;
    FPal:         TLensPalette;     { colours of the active theme }
    FTabBar:      TLensTabBar;      { own tab bar above pgcMain }
    FLines:       TArray<TPanel>;   { separator lines (1 point) }
    FThemeNotifier:      TObject;   { IDE reports theme changes (System) }
    FThemeNotifierRef:   IInterface;   { keeps the notifier alive }
    FThemeNotifierIndex: Integer;
    FHintCollapsed: Boolean;        { fix suggestion collapsed (settings.ini) }
    FHintCode:    string;           { code the suggestion belongs to }
    FDebugTimer:  TTimer;           { testing only (debug.cmd) }
    FDebugBase:   array[0..2] of TColor;   { testing only: base colours for "System" }
    FDebugBaseSet: Boolean;
    procedure LoadSettings;
    procedure SaveSettings;
    procedure UpdateThemeButton;
    procedure BuildChrome;
    procedure LayoutHintPanel;
    procedure UpdateHintTitle;
    procedure HintTitleClick(Sender: TObject);
    procedure CodeTabResize(Sender: TObject);
    function  AddLine(AParent: TWinControl; AAlign: TAlign): TPanel;
    function  ResolvePalette: TLensPalette;
    procedure ApplyTheme;
    procedure ApplyThemeTo(AParent: TWinControl);
    procedure IDEThemeChanged;
    procedure RegisterThemeNotifier;
    procedure UnregisterThemeNotifier;
    procedure TabSheetShow(Sender: TObject);
    procedure SetInfo(const AText: string);
    function  BadgeColor(const AText: string; out AColor: TColor): Boolean;
    procedure DebugTimer(Sender: TObject);
    procedure RunDebugCommand(const ALine: string);
    procedure RefreshOverview;
    procedure PaintOverview(ACanvas: TCanvas; const ARect: TRect);
    function  OverviewHitAt(X, Y: Integer): Integer;
    procedure InvalidateOverviewRow(AIndex: Integer);
    procedure ShowCodeTabFiltered(const AFilter: TMsgFilter);
    procedure NavigateFromOverview(AIndex: Integer; ACombine: Boolean);
    procedure ApplyFilter(const AFilter: TMsgFilter; ARecord: Boolean = True);
    procedure ResetFilterState;
    procedure FilterToUI;
    function  UIToFilter: TMsgFilter;
    procedure RunFilter;
    procedure UpdateHintPanel;
    function  SelectedResult(out AMsg: TBuildMessage): Boolean;
    procedure OpenMessageInEditor(const AMsg: TBuildMessage);
    procedure ShowCapturedLog(AActivate: Boolean);
    procedure CaptureFinished(Sender: TObject);
    procedure ShowError(const AWhat: string; E: Exception);
    procedure LoadRecentFiles;
    procedure SaveRecentFiles;
    procedure AddRecentFile(const AFileName: string);
    procedure BuildRecentMenu;
    procedure RecentMenuClick(Sender: TObject);
    procedure ShowStats;
    procedure BuildCodeRows;
    procedure ApplySortAndFill;
    procedure PopulateFilterCombos;
    procedure ApplyCodeSort;
    function  FindFileInProjectGroup(const AFileName: string): string;
    procedure OpenAndNavigate(const AFullPath: string; ALine: Integer);
  protected
    procedure SetParent(AParent: TWinControl); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure LoadFromFile(const AFileName: string; AddToRecent: Boolean = True);
    procedure Clear;
  end;

implementation

uses
  System.IOUtils;

{$R *.dfm}

const
  KindLabel: array[TMessageKind] of string = ('Error', 'Warning', 'Hint');
  KindPlural: array[TMessageKind] of string = ('Errors', 'Warnings', 'Hints');
  ALL_KINDS: TMessageKinds = [Low(TMessageKind)..High(TMessageKind)];
  FILTER_ALL      = '(all)';
  MAX_FILTER_UNDO = 50;

{ --------------------------------------------------------------------------- }
{  TMsgFilter                                                                  }
{ --------------------------------------------------------------------------- }

function PatternMatches(const AValue, APattern: string): Boolean;
{ An empty pattern always matches; with * or ? as a mask, otherwise exact
  (both case-insensitive). }
begin
  if APattern = '' then
    Exit(True);
  if (Pos('*', APattern) > 0) or (Pos('?', APattern) > 0) then
    try
      Result := MatchesMask(AValue, APattern);
    except
      Result := False;   { invalid mask (e.g. unclosed [) }
    end
  else
    Result := SameText(AValue, APattern);
end;

class function TMsgFilter.All: TMsgFilter;
begin
  Result := Default(TMsgFilter);
  Result.Kinds := ALL_KINDS;
end;

function TMsgFilter.IsAll: Boolean;
begin
  Result := (Kinds = ALL_KINDS) and (Code = '') and (FileName = '') and (Text = '');
end;

function TMsgFilter.SameAs(const B: TMsgFilter): Boolean;
begin
  Result := (Kinds = B.Kinds) and SameText(Code, B.Code)
    and SameText(FileName, B.FileName) and (Text = B.Text);
end;

{ ---- Fuzzy text search ("Text" field in the Code tab) ---- }

function IsWordChar(C: Char): Boolean;
begin
  Result := CharInSet(C, ['0'..'9', 'a'..'z', 'A'..'Z', '_']) or (Ord(C) >= $C0);
end;

function SplitWords(const S: string): TArray<string>;
{ Words = runs of letters, digits, _ (dots, brackets, quotes separate:
  'uMainForm.pas' -> umainform, pas). }
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 0;
  for I := 1 to Length(S) + 1 do
    if (I <= Length(S)) and IsWordChar(S[I]) then
    begin
      if Start = 0 then
        Start := I;
    end
    else if Start > 0 then
    begin
      Result := Result + [Copy(S, Start, I - Start)];
      Start := 0;
    end;
end;

function CompactSubsequence(const AToken, AWord: string): Boolean;
{ Do the characters of AToken occur in order in AWord, and close enough
  together (span at most twice the token length)? 'umf' in 'umainform',
  'invprt' in 'uinvoiceprinter' - but not three letters scattered far
  apart in a long word. }
var
  S, I, J, Span: Integer;
begin
  Result := False;
  if (AToken = '') or (Length(AToken) > Length(AWord)) then Exit;
  for S := 1 to Length(AWord) - Length(AToken) + 1 do
  begin
    if AWord[S] <> AToken[1] then Continue;
    J := 2;
    I := S + 1;
    while (J <= Length(AToken)) and (I <= Length(AWord)) do
    begin
      if AWord[I] = AToken[J] then
        Inc(J);
      Inc(I);
    end;
    if J > Length(AToken) then
    begin
      Span := I - S;
      if Span <= 2 * Length(AToken) then
        Exit(True);
    end
    else
      Exit;   { from here on it cannot match for later starts either }
  end;
end;

function EditDistance(const A, B: string; ALimit: Integer): Integer;
{ Typo distance (Levenshtein; two swapped adjacent characters count as
  one error). Stops as soon as it is certainly above ALimit. }
var
  PrevPrev, Prev, Cur: TArray<Integer>;
  I, J, RowMin: Integer;
begin
  if Abs(Length(A) - Length(B)) > ALimit then
    Exit(ALimit + 1);
  SetLength(PrevPrev, Length(B) + 1);
  SetLength(Prev, Length(B) + 1);
  SetLength(Cur, Length(B) + 1);
  for J := 0 to Length(B) do
    Prev[J] := J;
  for I := 1 to Length(A) do
  begin
    Cur[0] := I;
    RowMin := Cur[0];
    for J := 1 to Length(B) do
    begin
      Cur[J] := Min(Min(Prev[J] + 1, Cur[J - 1] + 1),
        Prev[J - 1] + Ord(A[I] <> B[J]));
      if (I > 1) and (J > 1) and (A[I] = B[J - 1]) and (A[I - 1] = B[J]) then
        Cur[J] := Min(Cur[J], PrevPrev[J - 2] + 1);   { transposition }
      RowMin := Min(RowMin, Cur[J]);
    end;
    if RowMin > ALimit then
      Exit(ALimit + 1);
    PrevPrev := Copy(Prev);
    Prev := Copy(Cur);
  end;
  Result := Prev[Length(B)];
end;

function TokenMatches(const AToken, AHay: string; const AWords: TArray<string>): Boolean;
{ A search word matches: as a substring anywhere; otherwise fuzzily in a
  word - as a compact character sequence (abbreviation) or, from 4
  characters on, with one typo (whole word or word prefix). }
var
  W: string;
begin
  if Pos(AToken, AHay) > 0 then
    Exit(True);
  if Length(AToken) < 2 then
    Exit(False);
  for W in AWords do
  begin
    if CompactSubsequence(AToken, W) then
      Exit(True);
    if Length(AToken) >= 4 then
    begin
      if EditDistance(AToken, W, 1) <= 1 then
        Exit(True);
      if (Length(W) > Length(AToken))
         and (EditDistance(AToken, Copy(W, 1, Length(AToken)), 1) <= 1) then
        Exit(True);
    end;
  end;
  Result := False;
end;

function FuzzyTextMatches(const AQuery: string; const AMsg: TBuildMessage): Boolean;
{ Search over code, file name, line and message. Several words
  (separated by spaces) must all match. Case-insensitive. }
var
  Hay:    string;
  Words:  TArray<string>;
  Token:  string;
begin
  Hay := AMsg.Code + ' ' + AMsg.FileName + ' ';
  if AMsg.Line > 0 then
    Hay := Hay + IntToStr(AMsg.Line) + ' ';
  Hay := AnsiLowerCase(Hay + AMsg.Text);
  Words := nil;   { only when needed - the substring usually matches already }
  for Token in AnsiLowerCase(AQuery).Split([' ', #9], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Pos(Token, Hay) > 0 then
      Continue;
    if Words = nil then
      Words := SplitWords(Hay);
    if not TokenMatches(Token, Hay, Words) then
      Exit(False);
  end;
  Result := True;
end;

function TMsgFilter.Matches(const AMsg: TBuildMessage): Boolean;
begin
  Result := (AMsg.Kind in Kinds)
    and PatternMatches(AMsg.Code, Code)
    and PatternMatches(AMsg.FileName, FileName)
    and ((Text = '') or FuzzyTextMatches(Text, AMsg));
end;

function CtrlDown: Boolean;
begin
  Result := GetKeyState(VK_CONTROL) < 0;
end;

function DebugFile(const AName: string): string;
{ Switch files for testing in %TEMP%\DelphiBuildBridge. }
begin
  Result := TPath.Combine(TPath.GetTempPath, 'DelphiBuildBridge\' + AName);
end;

{ --------------------------------------------------------------------------- }

constructor TBuildLensFrame.Create(AOwner: TComponent);
begin
  inherited;
  FStats       := TBuildStats.Create;
  FSortCol     := 2;
  FSortAsc     := False;
  FCodeSortCol := -1;   { log order }
  FCodeSortAsc := True;
  FOvHover     := -1;
  FFilter      := TMsgFilter.All;
  FFilterUndo  := TList<TMsgFilter>.Create;
  FilterToUI;
  { Against flicker: the PaintBox fills its area itself (no background
    erase on Invalidate), and the tab paints double-buffered (only the
    PaintBox lies on it). }
  pbOverview.ControlStyle := pbOverview.ControlStyle + [csOpaque];
  tsUebersicht.DoubleBuffered := True;
  { Theming: create own tab bar and separator lines, then load and apply
    the last chosen setting }
  FThemeNotifierIndex := -1;
  FTheme := ltSystem;
  try
    BuildChrome;
    LoadSettings;
  except
    on E: Exception do
      CaptureLog('theme setup ' + E.ClassName + ': ' + E.Message);
  end;
  UpdateThemeButton;
  try
    ApplyTheme;
    RegisterThemeNotifier;
  except
    on E: Exception do
      CaptureLog('ApplyTheme ' + E.ClassName + ': ' + E.Message);
  end;
  FRecentFiles := TStringList.Create;
  try
    LoadRecentFiles;
    BuildRecentMenu;
  except
    on E: Exception do
      ShowError('Loading recent files', E);
  end;
  { Show the log read after every IDE build automatically }
  SetCaptureListener(CaptureFinished);
  { Testing only: with debug.showwin the window accepts commands from
    debug.cmd (theme, tab, load log - see README, Diagnostics) }
  try
    if FileExists(DebugFile('debug.showwin')) then
    begin
      FDebugTimer := TTimer.Create(Self);
      FDebugTimer.Interval := 300;
      FDebugTimer.OnTimer  := DebugTimer;
    end;
  except
    on E: Exception do
      CaptureLog('debug timer ' + E.Message);
  end;
end;

destructor TBuildLensFrame.Destroy;
begin
  CaptureLog('frame destroy');
  { the timer must not fire any more during teardown }
  FreeAndNil(FDebugTimer);
  ClearCaptureListener(Self);
  try
    UnregisterThemeNotifier;
  except
    on E: Exception do
      CaptureLog('UnregisterThemeNotifier ' + E.Message);
  end;
  try
    SaveRecentFiles;
  except
    on E: Exception do
      CaptureLog('SaveRecentFiles ' + E.Message);
  end;
  FRecentFiles.Free;
  FFilterUndo.Free;
  FOvBuffer.Free;
  FStats.Free;
  inherited;
end;

{ --------------------------------------------------------------------------- }
{  Recent Files                                                                }
{ --------------------------------------------------------------------------- }

const
  MAX_RECENT   = 10;
  RECENT_SECTION = 'RecentFiles';

function RecentIniPath: string;
var
  Base, OldIni: string;
begin
  Base   := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA'));
  Result := Base + 'BuildLens\recent.ini';
  { One-time migration from the former name 'BuildLogStats'.
    Errors here do not matter - the list then simply starts empty. }
  if not FileExists(Result) then
  try
    OldIni := Base + 'BuildLogStats\recent.ini';
    if FileExists(OldIni) and ForceDirectories(ExtractFileDir(Result)) then
      Winapi.Windows.CopyFile(PChar(OldIni), PChar(Result), True);
  except
    { deliberately silent: convenience only }
  end;
end;

procedure TBuildLensFrame.LoadRecentFiles;
var
  Ini: TIniFile;
  I:   Integer;
  FN:  string;
begin
  FRecentFiles.Clear;
  if not FileExists(RecentIniPath) then Exit;
  Ini := TIniFile.Create(RecentIniPath);
  try
    for I := 0 to MAX_RECENT - 1 do
    begin
      FN := Ini.ReadString(RECENT_SECTION, 'File' + IntToStr(I), '');
      if (FN <> '') and FileExists(FN) then
        FRecentFiles.Add(FN);
    end;
  finally
    Ini.Free;
  end;
end;

procedure TBuildLensFrame.SaveRecentFiles;
var
  Ini: TIniFile;
  Dir: string;
  I:   Integer;
begin
  Dir := ExtractFilePath(RecentIniPath);
  if not DirectoryExists(Dir) then
    ForceDirectories(Dir);
  Ini := TIniFile.Create(RecentIniPath);
  try
    Ini.EraseSection(RECENT_SECTION);
    for I := 0 to FRecentFiles.Count - 1 do
      Ini.WriteString(RECENT_SECTION, 'File' + IntToStr(I), FRecentFiles[I]);
  finally
    Ini.Free;
  end;
end;

procedure TBuildLensFrame.AddRecentFile(const AFileName: string);
var
  Idx: Integer;
begin
  Idx := FRecentFiles.IndexOf(AFileName);
  if Idx >= 0 then
    FRecentFiles.Delete(Idx);
  FRecentFiles.Insert(0, AFileName);
  while FRecentFiles.Count > MAX_RECENT do
    FRecentFiles.Delete(FRecentFiles.Count - 1);
  SaveRecentFiles;
  BuildRecentMenu;
end;

procedure TBuildLensFrame.BuildRecentMenu;
var
  I:    Integer;
  Item: TMenuItem;
begin
  mnuRecent.Items.Clear;
  if FRecentFiles.Count = 0 then
  begin
    Item         := TMenuItem.Create(mnuRecent);
    Item.Caption := '(none)';
    Item.Enabled := False;
    mnuRecent.Items.Add(Item);
    Exit;
  end;
  for I := 0 to FRecentFiles.Count - 1 do
  begin
    Item        := TMenuItem.Create(mnuRecent);
    Item.Caption := Format('&%d  %s', [I + 1, FRecentFiles[I]]);
    Item.Tag    := I;
    Item.OnClick := RecentMenuClick;
    mnuRecent.Items.Add(Item);
  end;
end;

procedure TBuildLensFrame.RecentMenuClick(Sender: TObject);
var
  Idx: Integer;
begin
  try
    Idx := (Sender as TMenuItem).Tag;
    if (Idx >= 0) and (Idx < FRecentFiles.Count) then
      LoadFromFile(FRecentFiles[Idx]);
  except
    on E: Exception do
      ShowError('RecentMenuClick', E);
  end;
end;

procedure TBuildLensFrame.btnRecentClick(Sender: TObject);
var
  Pt: TPoint;
begin
  try
    BuildRecentMenu;
    Pt := btnRecent.ClientToScreen(Point(0, btnRecent.Height));
    mnuRecent.Popup(Pt.X, Pt.Y);
  except
    on E: Exception do
      ShowError('btnRecentClick', E);
  end;
end;

{ --------------------------------------------------------------------------- }

procedure TBuildLensFrame.btnOpenClick(Sender: TObject);
begin
  try
    if dlgOpen.Execute then
      LoadFromFile(dlgOpen.FileName);
  except
    on E: Exception do
      ShowError('btnOpenClick', E);
  end;
end;

procedure TBuildLensFrame.btnClearClick(Sender: TObject);
begin
  try
    Clear;
  except
    on E: Exception do
      ShowError('btnClearClick', E);
  end;
end;

procedure TBuildLensFrame.ShowError(const AWhat: string; E: Exception);
begin
  CaptureLog(AWhat + ' ' + E.ClassName + ': ' + E.Message);
  try
    lblStatus.Caption := AWhat + ': ' + E.Message;
  except
    { the display must never propagate an exception itself }
  end;
end;

procedure TBuildLensFrame.CaptureFinished(Sender: TObject);
begin
  { From the helper window of BuildLensCapture after every build read }
  try
    ShowCapturedLog(False);
  except
    on E: Exception do
      ShowError('Showing build log', E);
  end;
end;

procedure TBuildLensFrame.btnFromIDEClick(Sender: TObject);
begin
  { Read the "Build" tab ("Erzeugen" in the German IDE) of the message
    window now (fallback: newest log file of the project group) }
  try
    if GBuildCapture = nil then
    begin
      lblStatus.Caption := 'Build capture not active (ToolsAPI not available).';
      Exit;
    end;
    Screen.Cursor := crHourGlass;
    try
      GBuildCapture.ReadNow(False);
    finally
      Screen.Cursor := crDefault;
    end;
    ShowCapturedLog(True);
  except
    on E: Exception do
      ShowError('From IDE messages', E);
  end;
end;

procedure TBuildLensFrame.ShowCapturedLog(AActivate: Boolean);
begin
  if GBuildCapture = nil then Exit;

  if GBuildCapture.Source = csNone then
  begin
    { Nothing read: keep the old display, just report the reason.
      (If the tab was read but without messages, the empty result is
      shown - Source = csMessageView, Lines empty.) }
    if GBuildCapture.Status <> '' then
      lblStatus.Caption := GBuildCapture.Status
    else
      lblStatus.Caption := 'No build log found. Run a build first.';
    Exit;
  end;

  Screen.Cursor := crHourGlass;
  try
    memoLog.Lines.BeginUpdate;
    try
      memoLog.Lines.Assign(GBuildCapture.Lines);
    finally
      memoLog.Lines.EndUpdate;
    end;

    FStats.Clear;
    FStats.ParseLines(GBuildCapture.Lines);
    ShowStats;
    RefreshOverview;
    BuildCodeRows;
    ApplySortAndFill;
    PopulateFilterCombos;
    ResetFilterState;

    SetInfo(GBuildCapture.SourceName);
    lblErrorSummary.Caption := Format('%d errors  |  %d warnings  |  %d hints',
      [FStats.TotalErrors, FStats.TotalWarnings, FStats.TotalHints]);
    { status: '' or the hint why only the fallback applied }
    lblStatus.Caption := GBuildCapture.Status;
    if AActivate then
      pgcMain.ActivePage := tsUebersicht;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TBuildLensFrame.LoadFromFile(const AFileName: string; AddToRecent: Boolean);
begin
  Screen.Cursor := crHourGlass;
  try
    memoLog.Lines.BeginUpdate;
    try
      { Like the parser (TBuildStats.ParseFile): prefer UTF-8, on decoding
        errors the auto-detected encoding (BOM/ANSI). }
      try
        memoLog.Lines.LoadFromFile(AFileName, TEncoding.UTF8);
      except
        memoLog.Lines.LoadFromFile(AFileName);
      end;
    finally
      memoLog.Lines.EndUpdate;
    end;

    FStats.ParseFile(AFileName);
    if AddToRecent then
      AddRecentFile(AFileName);
    ShowStats;
    RefreshOverview;
    BuildCodeRows;
    ApplySortAndFill;
    PopulateFilterCombos;
    ResetFilterState;   { otherwise filter and matches of the previous log would remain }

    SetInfo(ExtractFileName(AFileName));
    lblErrorSummary.Caption := Format('%d errors  |  %d warnings  |  %d hints',
      [FStats.TotalErrors, FStats.TotalWarnings, FStats.TotalHints]);

    pgcMain.ActivePage := tsUebersicht;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TBuildLensFrame.ShowStats;
begin
  memoStats.Lines.BeginUpdate;
  try
    memoStats.Text := FStats.FormatReport;
  finally
    memoStats.Lines.EndUpdate;
  end;
  memoStats.SelStart := 0;
end;

{ --------------------------------------------------------------------------- }
{  Theme: System (like the IDE), Light, Dark                                   }
{ --------------------------------------------------------------------------- }

type
  { access to protected properties (Color, Font, ParentBackground) }
  TControlAccess    = class(TControl);
  TWinControlAccess = class(TWinControl);

  { Tells the frame that the IDE has changed its theme ("System"). }
  TLensThemeNotifier = class(TNotifierObject, IOTANotifier, INTAIDEThemingServicesNotifier)
  private
    FFrame: TBuildLensFrame;
  public
    constructor Create(AFrame: TBuildLensFrame);
    procedure ChangingTheme;
    procedure ChangedTheme;
  end;

const
  THEME_NAMES: array[TLensTheme] of string = ('System', 'Light', 'Dark');
  { former values in settings.ini and debug.cmd (before the UI became
    English) - still understood when reading }
  THEME_NAMES_OLD: array[TLensTheme] of string = ('System', 'Hell', 'Dunkel');
  SETTINGS_SECTION = 'Appearance';
  SETTINGS_THEME   = 'Theme';
  SETTINGS_HINT    = 'HintCollapsed';   { 0/1: fix suggestion collapsed }
  { former section/key - taken over when reading, removed when saving }
  SETTINGS_SECTION_OLD = 'Darstellung';
  SETTINGS_THEME_OLD   = 'Design';

constructor TLensThemeNotifier.Create(AFrame: TBuildLensFrame);
begin
  inherited Create;
  FFrame := AFrame;
end;

procedure TLensThemeNotifier.ChangingTheme;
begin
end;

procedure TLensThemeNotifier.ChangedTheme;
begin
  if Assigned(FFrame) then
    FFrame.IDEThemeChanged;
end;

function ThemeFromName(const AName: string; var ATheme: TLensTheme): Boolean;
{ System/Light/Dark, also the former values Hell/Dunkel; unknown:
  ATheme stays, Result False. }
var
  T: TLensTheme;
begin
  for T := Low(TLensTheme) to High(TLensTheme) do
    if SameText(AName, THEME_NAMES[T]) or SameText(AName, THEME_NAMES_OLD[T]) then
    begin
      ATheme := T;
      Exit(True);
    end;
  Result := False;
end;

function SettingsIniPath: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA')) +
    'BuildLens\settings.ini';
end;

procedure TBuildLensFrame.LoadSettings;
var
  Ini: TIniFile;
  S:   string;
begin
  if not FileExists(SettingsIniPath) then Exit;
  Ini := TIniFile.Create(SettingsIniPath);
  try
    if Ini.SectionExists(SETTINGS_SECTION) then
    begin
      S := Ini.ReadString(SETTINGS_SECTION, SETTINGS_THEME, THEME_NAMES[ltSystem]);
      FHintCollapsed := Ini.ReadBool(SETTINGS_SECTION, SETTINGS_HINT, False);
    end
    else
    begin
      S := Ini.ReadString(SETTINGS_SECTION_OLD, SETTINGS_THEME_OLD, THEME_NAMES[ltSystem]);
      FHintCollapsed := Ini.ReadBool(SETTINGS_SECTION_OLD, SETTINGS_HINT, False);
    end;
  finally
    Ini.Free;
  end;
  ThemeFromName(S, FTheme);
end;

procedure TBuildLensFrame.SaveSettings;
var
  Ini: TIniFile;
begin
  ForceDirectories(ExtractFileDir(SettingsIniPath));
  Ini := TIniFile.Create(SettingsIniPath);
  try
    Ini.WriteString(SETTINGS_SECTION, SETTINGS_THEME, THEME_NAMES[FTheme]);
    Ini.WriteBool(SETTINGS_SECTION, SETTINGS_HINT, FHintCollapsed);
    if Ini.SectionExists(SETTINGS_SECTION_OLD) then
      Ini.EraseSection(SETTINGS_SECTION_OLD);
  finally
    Ini.Free;
  end;
end;

function TBuildLensFrame.AddLine(AParent: TWinControl; AAlign: TAlign): TPanel;
{ Separator line (1 point) at the top or bottom edge of AParent. }
begin
  Result := TPanel.Create(Self);
  Result.BevelOuter := bvNone;
  Result.ParentBackground := False;
  Result.Height := 1;
  Result.Parent := AParent;
  if AAlign = alBottom then
    Result.Top := AParent.Height   { below everything else }
  else
    Result.Top := -1;
  Result.Align := AAlign;
  FLines := FLines + [Result];
end;

procedure TBuildLensFrame.BuildChrome;
{ What is not in the form: the own tab bar (the tabs of the page control
  itself become invisible), separator lines, badges of the lists. }
var
  I: Integer;
begin
  FTabBar := TLensTabBar.Create(Self);
  FTabBar.Parent := Self;
  FTabBar.Top    := pnlTop.Top + pnlTop.Height;   { below the button bar }
  FTabBar.Align  := alTop;
  FTabBar.Pages  := pgcMain;
  pgcMain.TabStop := False;
  for I := 0 to pgcMain.PageCount - 1 do
  begin
    pgcMain.Pages[I].TabVisible := False;
    pgcMain.Pages[I].OnShow     := TabSheetShow;
  end;
  pgcMain.ActivePage := tsUebersicht;

  { the main action of each bar in the accent colour }
  btnFromIDE.Primary := True;
  btnFilter.Primary  := True;

  lvCodeResult.BadgeColumn  := 0;   { category }
  lvCodeResult.OnBadgeColor := BadgeColor;
  lvCodes.BadgeColumn       := 1;   { type }
  lvCodes.OnBadgeColor      := BadgeColor;

  { the name of the log shown is on the right of the tab bar (in the
    button bar it was clipped in narrow windows) }
  lblInfo.Visible := False;

  { fix suggestion: the header collapses and expands it }
  lblHintTitle.Cursor  := crHandPoint;
  lblHintTitle.OnClick := HintTitleClick;
  pnlHint.OnClick      := HintTitleClick;
  tsCode.OnResize      := CodeTabResize;

  AddLine(pnlCodeFilter, alBottom);
  AddLine(pnlRawLine, alTop);
  AddLine(pnlStatus, alTop);
end;

procedure TBuildLensFrame.SetInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if FTabBar <> nil then
    FTabBar.InfoText := AText;
end;

procedure TBuildLensFrame.TabSheetShow(Sender: TObject);
begin
  { Page changed (click, filter from the overview, Ctrl+Tab): the
    tab bar shows the active tab }
  try
    if FTabBar <> nil then
      FTabBar.Invalidate;
  except
    on E: Exception do
      CaptureLog('TabSheetShow ' + E.Message);
  end;
end;

function TBuildLensFrame.BadgeColor(const AText: string; out AColor: TColor): Boolean;
{ Badge colour in the lists: error / warning / hint. }
const
  ROLES: array[TMessageKind] of TBarRole = (brError, brWarning, brHint);
var
  K: TMessageKind;
begin
  for K := Low(TMessageKind) to High(TMessageKind) do
    if AText = KindLabel[K] then
    begin
      AColor := FPal.Role[ROLES[K]];
      Exit(True);
    end;
  AColor := clNone;
  Result := False;
end;

function TBuildLensFrame.ResolvePalette: TLensPalette;
{ Light/Dark: fixed palettes. System: derived from the base colours of the
  IDE theme - the IDE keeps its style in IOTAIDEThemingServices; the VCL's
  StyleServices returns the default Windows style inside the plugin
  (measured: white with a dark IDE theme). }
var
  Style:   TCustomStyleServices;
  Theming: IOTAIDEThemingServices;
begin
  case FTheme of
    ltLight: Exit(LightPalette);
    ltDark:  Exit(DarkPalette);
  end;
  if FDebugBaseSet then   { testing only: debug.cmd sysbase=... }
    Exit(MakePalette(FDebugBase[0], FDebugBase[1], FDebugBase[2]));
  Style := nil;
  if Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming)
     and Theming.IDEThemingEnabled then
    Style := Theming.StyleServices;
  if not Assigned(Style) then
    Style := StyleServices;
  Result := MakePalette(Style.GetSystemColor(clWindow),
    Style.GetSystemColor(clBtnFace), Style.GetSystemColor(clWindowText));
end;

procedure TBuildLensFrame.ApplyThemeTo(AParent: TWinControl);
{ Colours all controls under AParent according to their role. Each one is
  taken out of the IDE style hooks (StyleElements empty,
  csOverrideStylePaint) - painting uses the palette only. }
var
  I:    Integer;
  C:    TControl;
  Back, Fore: TColor;
begin
  for I := 0 to AParent.ControlCount - 1 do
  begin
    C := AParent.Controls[I];
    C.StyleElements := [];
    C.ControlStyle  := C.ControlStyle + [csOverrideStylePaint];

    Back := FPal.Panel;
    Fore := FPal.PanelText;
    if (C = pnlHint) or (C = memoHint) or (C = lblHintTitle) then
    begin
      Back := FPal.Info;
      Fore := FPal.InfoText;
    end
    else if (C = pnlRawLine) or (C = memoRawLine) then
    begin
      Back := FPal.Card;
      Fore := FPal.WindowText;
    end
    else if (C is TCustomEdit) or (C is TCustomComboBox) or (C is TCustomListView) then
    begin
      Back := FPal.Window;
      Fore := FPal.WindowText;
    end
    else if C = lblStatus then
      Fore := FPal.ErrorText
    else if (C is TCustomLabel) and (C <> lblInfo) then
      Fore := FPal.Muted;

    TControlAccess(C).ParentColor := False;
    if C is TWinControl then
      TWinControlAccess(C).ParentBackground := False;
    TControlAccess(C).Color := Back;
    { Font colour only where the VCL or Windows draws the text (the
      self-drawn ones use the palette), and only once in the window: an
      own font colour clears ParentFont, and a control with its own font
      would be scaled a second time to the DPI of the IDE window when
      inserted (the default font is already in screen DPI). }
    if (Parent <> nil) and ((C is TCustomLabel) or (C is TCustomEdit)
       or (C is TCustomComboBox)) then
      TControlAccess(C).Font.Color := Fore;
    if C is TLabel then
      TLabel(C).Transparent := False;   { surface in the bar colour }
    ApplyLensPalette(C, @FPal);
    if C is TWinControl then
      ApplyThemeTo(TWinControl(C));
  end;
end;

procedure TBuildLensFrame.ApplyTheme;
{ Determine the palette of the chosen theme and apply it to everything. }
var
  Line: TPanel;
begin
  FPal := ResolvePalette;
  CaptureLog(Format('theme %s dark=%s window=%.6x panel=%.6x text=%.6x',
    [THEME_NAMES[FTheme], BoolToStr(FPal.Dark, True), ColorToRGB(FPal.Window),
     ColorToRGB(FPal.Panel), ColorToRGB(FPal.WindowText)]));
  StyleElements := [];
  ControlStyle  := ControlStyle + [csOverrideStylePaint];
  ParentBackground := False;
  ParentColor   := False;
  Color         := FPal.Panel;
  ApplyThemeTo(Self);
  for Line in FLines do
    Line.Color := FPal.Border;
  Invalidate;
  pbOverview.Invalidate;
end;

procedure TBuildLensFrame.SetParent(AParent: TWinControl);
begin
  inherited;
  { Arrived in the IDE window (also after docking and undocking): DPI and
    font are correct now - apply the theme with font colours. }
  if (AParent <> nil) and not (csDestroying in ComponentState) then
  try
    ApplyTheme;
  except
    on E: Exception do
      CaptureLog('SetParent ApplyTheme ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildLensFrame.IDEThemeChanged;
begin
  { From the IDE notifier: never let an exception through }
  try
    if FTheme = ltSystem then
      ApplyTheme;
  except
    on E: Exception do
      CaptureLog('IDEThemeChanged ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildLensFrame.RegisterThemeNotifier;
var
  Theming:  IOTAIDEThemingServices;
  Notifier: TLensThemeNotifier;
begin
  if FThemeNotifierIndex >= 0 then Exit;
  if not Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) then Exit;
  Notifier := TLensThemeNotifier.Create(Self);
  { own reference: the object lives until the frame releases it - even
    if the IDE frees its notifiers earlier on shutdown }
  FThemeNotifierRef := Notifier;
  FThemeNotifier := Notifier;
  FThemeNotifierIndex := Theming.AddNotifier(Notifier);
  if FThemeNotifierIndex < 0 then
  begin
    Notifier.FFrame := nil;
    FThemeNotifier := nil;
    FThemeNotifierRef := nil;
  end;
end;

procedure TBuildLensFrame.UnregisterThemeNotifier;
var
  Theming: IOTAIDEThemingServices;
  Index:   Integer;
begin
  { clear the back reference first: after that an IDE notification can no
    longer reach the frame }
  if FThemeNotifier <> nil then
    TLensThemeNotifier(FThemeNotifier).FFrame := nil;
  FThemeNotifier := nil;
  Index := FThemeNotifierIndex;
  FThemeNotifierIndex := -1;
  try
    if (Index >= 0) and Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) then
      Theming.RemoveNotifier(Index);
  finally
    FThemeNotifierRef := nil;
  end;
end;

procedure TBuildLensFrame.UpdateThemeButton;
{ The button shows the current theme. }
begin
  btnTheme.Caption := 'Theme: ' + THEME_NAMES[FTheme];
end;

procedure TBuildLensFrame.btnThemeClick(Sender: TObject);
{ Every click advances: System -> Dark -> Light -> System. }
begin
  try
    case FTheme of
      ltSystem: FTheme := ltDark;
      ltDark:   FTheme := ltLight;
    else
      FTheme := ltSystem;
    end;
    UpdateThemeButton;
    ApplyTheme;
    SaveSettings;   { the last choice applies at the next start }
  except
    on E: Exception do
      ShowError('Theme', E);
  end;
end;

{ --------------------------------------------------------------------------- }
{  Testing only: commands from %TEMP%\DelphiBuildBridge\debug.cmd              }
{ --------------------------------------------------------------------------- }

procedure TBuildLensFrame.RunDebugCommand(const ALine: string);
{ One line "name=value": theme=System|Light|Dark (also Hell/Dunkel),
  click=<button> (e.g. btnTheme: like a click, saves), tab=0..4, load=<file>,
  code=<message code> (Code tab, filtered), select=<row of the
  match list>, hot=/cold=<component> (mouse over/away),
  drop=<combo box> (drop down), hint=0|1 (fix suggestion expanded or
  collapsed), sysbase=<window>,<bar>,<text>
  as RRGGBB (set base colours for "System"; empty = the IDE's again). }
var
  Key, Value: string;
  P, N: Integer;
  T:    TLensTheme;
  F:    TMsgFilter;
  Comp: TComponent;
  Parts: TArray<string>;

  function HexColor(const AHex: string): TColor;
  var
    V: Integer;
  begin
    V := StrToInt('$' + Trim(AHex));
    Result := TColor(RGB((V shr 16) and $FF, (V shr 8) and $FF, V and $FF));
  end;

begin
  P := Pos('=', ALine);
  if P = 0 then Exit;
  Key   := LowerCase(Trim(Copy(ALine, 1, P - 1)));
  Value := Trim(Copy(ALine, P + 1, MaxInt));
  CaptureLog('debug.cmd ' + ALine);
  if Key = 'theme' then
  begin
    T := FTheme;
    if ThemeFromName(Value, T) then
    begin
      FTheme := T;
      UpdateThemeButton;
      ApplyTheme;   { without saving }
    end;
  end
  else if Key = 'click' then
  begin
    Comp := FindComponent(Value);
    if Comp is TButton then
      TButton(Comp).Click;
  end
  else if Key = 'tab' then
    pgcMain.ActivePageIndex := StrToIntDef(Value, 0)
  else if Key = 'load' then
    LoadFromFile(Value, False)
  else if Key = 'code' then
  begin
    F := TMsgFilter.All;
    F.Code := Value;
    ShowCodeTabFiltered(F);
  end
  else if Key = 'select' then
  begin
    N := StrToIntDef(Value, -1);
    if (N >= 0) and (N < lvCodeResult.Items.Count) then
      lvCodeResult.ItemIndex := N;
  end
  else if (Key = 'hot') or (Key = 'cold') then
  begin
    Comp := FindComponent(Value);
    if Comp is TControl then
      if Key = 'hot' then
        TControl(Comp).Perform(CM_MOUSEENTER, 0, 0)
      else
        TControl(Comp).Perform(CM_MOUSELEAVE, 0, 0);
  end
  else if Key = 'hint' then
  begin
    FHintCollapsed := Value = '1';   { without saving }
    UpdateHintTitle;
    LayoutHintPanel;
  end
  else if Key = 'drop' then
  begin
    Comp := FindComponent(Value);
    if Comp is TCustomComboBox then
      TCustomComboBox(Comp).DroppedDown := True;
  end
  else if Key = 'sysbase' then
  begin
    Parts := Value.Split([',']);
    FDebugBaseSet := Length(Parts) = 3;
    if FDebugBaseSet then
      for N := 0 to 2 do
        FDebugBase[N] := HexColor(Parts[N]);
    ApplyTheme;
  end;
end;

procedure TBuildLensFrame.DebugTimer(Sender: TObject);
var
  FileName: string;
  Lines:    TStringList;
  S:        string;
begin
  try
    FileName := DebugFile('debug.cmd');
    if not FileExists(FileName) then Exit;
    Lines := TStringList.Create;
    try
      Lines.LoadFromFile(FileName, TEncoding.UTF8);
      System.SysUtils.DeleteFile(FileName);
      for S in Lines do
        RunDebugCommand(Trim(S));
    finally
      Lines.Free;
    end;
  except
    on E: Exception do
      CaptureLog('debug.cmd ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ --------------------------------------------------------------------------- }
{  Overview: five bar charts, self-drawn                                       }
{ --------------------------------------------------------------------------- }

const
  OVERVIEW_TOP = 10;

function RoleOfCode(const ACode: string): TBarRole;
begin
  if ACode = '' then
    Result := brNeutral
  else
    case UpCase(ACode[1]) of
      'E', 'F': Result := brError;
      'W':      Result := brWarning;
      'H':      Result := brHint;
    else
      Result := brNeutral;
    end;
end;

procedure DrawTextIn(ACanvas: TCanvas; const AText: string; ARect: TRect;
  AFlags: Cardinal);
begin
  if (ARect.Width <= 0) or (ARect.Height <= 0) then Exit;
  ACanvas.Brush.Style := bsClear;
  Winapi.Windows.DrawText(ACanvas.Handle, PChar(AText), Length(AText), ARect,
    AFlags or DT_NOPREFIX or DT_SINGLELINE);
end;

function DrawBarChart(ACanvas: TCanvas; ACell: TRect; const ATitle: string;
  const AItems: TChartItems; const APal: TLensPalette; AHover, APPI: Integer): TArray<TRect>;
{ Horizontal bar chart as a card in ACell: title, for each entry a
  label on the left (shortened), bar on a track, number on the right.
  Scales with the cell. Returns the row of each entry shown (for
  clicks). If the height is not enough for all entries at font height,
  only the first ones are shown and the right side of the title says how
  many ("5 of 10"). AHover:
  highlighted row (-1 = none). }
var
  TextH, TitleH, RowH, BarH: Integer;
  LabelW, ValueW, BarMaxW: Integer;
  MaxV, I, Y, BarW, Count, Fit, BarTop, NoteW: Integer;
  R, Row, Inner: TRect;
  Note:  string;
  DC:    HDC;

  function S(AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, APPI, 96);
  end;

begin
  Result := nil;
  if (ACell.Width < S(70)) or (ACell.Height < S(40)) then Exit;
  DC := ACanvas.Handle;
  FillBox(DC, ACell, APal.Card, APal.Border);
  Inner := Rect(ACell.Left + S(14), ACell.Top + S(8), ACell.Right - S(14),
    ACell.Bottom - S(8));
  TextH := ACanvas.TextHeight('Ag');
  TitleH := TextH + S(10);

  { rows never lower than the font (+2) - rather show fewer }
  Count := Length(AItems);
  Fit := Max(0, (Inner.Height - TitleH) div (TextH + 2));
  Note := '';
  if Fit < Count then
  begin
    Count := Fit;
    Note := Format('%d of %d', [Count, Length(AItems)]);
  end;

  R := Rect(Inner.Left, Inner.Top, Inner.Right, Inner.Top + TitleH - S(4));
  if Note <> '' then
  begin
    { right side of the title: how many entries are visible }
    ACanvas.Font.Color := APal.Muted;
    NoteW := ACanvas.TextWidth(Note);
    DrawTextIn(ACanvas, Note, Rect(R.Right - NoteW, R.Top, R.Right, R.Bottom),
      DT_RIGHT or DT_VCENTER);
    R.Right := R.Right - NoteW - S(8);
  end;
  ACanvas.Font.Style := [fsBold];
  ACanvas.Font.Color := APal.WindowText;
  DrawTextIn(ACanvas, ATitle, R, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS);
  ACanvas.Font.Style := [];

  if Length(AItems) = 0 then
  begin
    ACanvas.Font.Color := APal.Muted;
    R := Rect(Inner.Left, Inner.Top + TitleH, Inner.Right, Inner.Bottom);
    DrawTextIn(ACanvas, 'no entries', R, DT_CENTER or DT_VCENTER);
    Exit;
  end;

  if Count = 0 then Exit;   { not even one row fits }
  RowH := Min((Inner.Height - TitleH) div Count, Round(TextH * 1.9));
  BarH := Max(3, Min(Round(RowH * 0.5), S(10)));

  { Longest bar = largest value overall (the first, sorted
    descending) - even if not all entries are shown }
  MaxV := 1;
  LabelW := 0;
  for I := 0 to High(AItems) do
    MaxV := Max(MaxV, AItems[I].Value);
  for I := 0 to Count - 1 do
    LabelW := Max(LabelW, ACanvas.TextWidth(AItems[I].Text));
  LabelW := Min(LabelW + S(12), Round(Inner.Width * 0.42));
  ValueW := ACanvas.TextWidth(IntToStr(MaxV)) + S(10);
  BarMaxW := Inner.Width - LabelW - ValueW;

  SetLength(Result, Count);
  Y := Inner.Top + TitleH;
  for I := 0 to Count - 1 do
  begin
    { the row extends a little into the card margin on both sides (highlight) }
    Row := Rect(Inner.Left - S(6), Y, Inner.Right + S(6), Y + RowH);
    Result[I] := Row;
    ACanvas.Font.Color := APal.WindowText;
    if I = AHover then
    begin
      FillBox(DC, Row, APal.RowSel);
      ACanvas.Font.Style := [fsUnderline];
      ACanvas.Font.Color := APal.AccentInk;
    end;
    R := Rect(Inner.Left, Y, Inner.Left + LabelW - S(8), Y + RowH);
    DrawTextIn(ACanvas, AItems[I].Text, R, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS);
    ACanvas.Font.Style := [];

    if BarMaxW > S(8) then
    begin
      BarTop := Y + (RowH - BarH) div 2;
      { track over the full width, the bar on top of it }
      FillBox(DC, Rect(Inner.Left + LabelW, BarTop, Inner.Left + LabelW + BarMaxW,
        BarTop + BarH), BlendColor(APal.Card, APal.WindowText, 0.07));
      BarW := MulDiv(BarMaxW, AItems[I].Value, MaxV);
      if (AItems[I].Value > 0) and (BarW < S(3)) then
        BarW := S(3);
      if BarW > 0 then
        FillBox(DC, Rect(Inner.Left + LabelW, BarTop, Inner.Left + LabelW + BarW,
          BarTop + BarH), AItems[I].Color);
    end;

    R := Rect(Inner.Right - ValueW, Y, Inner.Right, Y + RowH);
    ACanvas.Font.Color := APal.WindowText;
    DrawTextIn(ACanvas, IntToStr(AItems[I].Value), R, DT_RIGHT or DT_VCENTER);
    Inc(Y, RowH);
  end;
end;

function PairsToItems(const APairs: TArray<TCountPair>; AByCode: Boolean;
  ARole: TBarRole; const APal: TLensPalette): TChartItems;
var
  I: Integer;
begin
  SetLength(Result, Length(APairs));
  for I := 0 to High(APairs) do
  begin
    Result[I].Text  := APairs[I].Key;
    Result[I].Value := APairs[I].Value;
    if AByCode then
      Result[I].Color := APal.Role[RoleOfCode(APairs[I].Key)]
    else
      Result[I].Color := APal.Role[ARole];
  end;
end;

procedure TBuildLensFrame.RefreshOverview;
{ After every rebuild of the statistics (build, open log, clear). }
begin
  FOvHasData := True;
  FOvTotals[mkFehler]  := FStats.TotalErrors;
  FOvTotals[mkWarnung] := FStats.TotalWarnings;
  FOvTotals[mkHinweis] := FStats.TotalHints;
  FOvCodes   := FStats.TopCounts(ckCode, OVERVIEW_TOP);
  FOvFiles   := FStats.TopCounts(ckFile, OVERVIEW_TOP);
  FOvErrFiles := FStats.TopCounts(ckErrorFile, OVERVIEW_TOP);
  FOvSymbols := FStats.TopCounts(ckDeprecated, OVERVIEW_TOP);
  FOvHover   := -1;
  pbOverview.Invalidate;
end;

procedure TBuildLensFrame.PaintOverview(ACanvas: TCanvas; const ARect: TRect);
var
  Kinds:      TChartItems;
  W, H, Gap:  Integer;
  Area:       TRect;

  function Cell(AX1, AY1, AX2, AY2: Double): TRect;
  { Cell as a fraction (0..1) of the area, with spacing Gap. }
  begin
    Result := Rect(
      Area.Left + Round(W * AX1) + Gap, Area.Top + Round(H * AY1) + Gap,
      Area.Left + Round(W * AX2) - Gap, Area.Top + Round(H * AY2) - Gap);
  end;

  procedure Chart(const ACell: TRect; const ATitle: string;
    const AItems: TChartItems; ATarget: TOvTarget);
  { Draws a chart and remembers its rows as click targets. }
  var
    Rows:  TArray<TRect>;
    Base:  Integer;
    Hover: Integer;
    I:     Integer;
    Hit:   TOvHit;
  begin
    Base  := Length(FOvHits);
    Hover := FOvHover - Base;
    if (Hover < 0) or (Hover > High(AItems)) then
      Hover := -1;
    Rows := DrawBarChart(ACanvas, ACell, ATitle, AItems, FPal, Hover, CurrentPPI);
    for I := 0 to High(Rows) do
    begin
      Hit := Default(TOvHit);
      Hit.R      := Rows[I];
      Hit.Target := ATarget;
      Hit.Key    := AItems[I].Text;
      Hit.Value  := AItems[I].Value;
      if ATarget = otKind then
        Hit.Kind := TMessageKind(I);   { order as in TMessageKind }
      FOvHits := FOvHits + [Hit];
    end;
  end;

begin
  FOvHits := nil;
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Color := FPal.WindowText;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := FPal.Window;
  ACanvas.FillRect(ARect);

  if not FOvHasData then
  begin
    ACanvas.Font.Color := FPal.Muted;
    DrawTextIn(ACanvas, 'No data yet - the overview appears here after a ' +
      'build (or use "From IDE messages" / "Open log").', ARect,
      DT_CENTER or DT_VCENTER or DT_END_ELLIPSIS);
    Exit;
  end;

  SetLength(Kinds, 3);
  Kinds[0].Text := KindPlural[mkFehler];
  Kinds[0].Value := FOvTotals[mkFehler];
  Kinds[0].Color := FPal.Role[brError];
  Kinds[1].Text := KindPlural[mkWarnung];
  Kinds[1].Value := FOvTotals[mkWarnung];
  Kinds[1].Color := FPal.Role[brWarning];
  Kinds[2].Text := KindPlural[mkHinweis];
  Kinds[2].Value := FOvTotals[mkHinweis];
  Kinds[2].Color := FPal.Role[brHint];

  { Five charts. Wide (e.g. docked at the bottom): three thirds on top,
    two halves below. Otherwise: two columns in two rows, below them the
    deprecated symbols across the full width. }
  Gap  := MulDiv(5, CurrentPPI, 96);
  Area := ARect;
  Area.Inflate(-Gap, -Gap);   { outer margin same as between the cards }
  W := Area.Width;
  H := Area.Height;
  if W >= H * 1.6 then
  begin
    Chart(Cell(0, 0, 1/3, 0.5), 'Messages by kind', Kinds, otKind);
    Chart(Cell(1/3, 0, 2/3, 0.5), Format('Top %d message codes', [OVERVIEW_TOP]),
      PairsToItems(FOvCodes, True, brNeutral, FPal), otCode);
    Chart(Cell(2/3, 0, 1, 0.5), Format('Top %d deprecated symbols (W1000/W1006)', [OVERVIEW_TOP]),
      PairsToItems(FOvSymbols, False, brWarning, FPal), otSymbol);
    Chart(Cell(0, 0.5, 0.5, 1), Format('Top %d files (messages)', [OVERVIEW_TOP]),
      PairsToItems(FOvFiles, False, brNeutral, FPal), otFile);
    Chart(Cell(0.5, 0.5, 1, 1), Format('Top %d files with errors', [OVERVIEW_TOP]),
      PairsToItems(FOvErrFiles, False, brError, FPal), otErrorFile);
  end
  else
  begin
    Chart(Cell(0, 0, 0.5, 1/3), 'Messages by kind', Kinds, otKind);
    Chart(Cell(0.5, 0, 1, 1/3), Format('Top %d message codes', [OVERVIEW_TOP]),
      PairsToItems(FOvCodes, True, brNeutral, FPal), otCode);
    Chart(Cell(0, 1/3, 0.5, 2/3), Format('Top %d files (messages)', [OVERVIEW_TOP]),
      PairsToItems(FOvFiles, False, brNeutral, FPal), otFile);
    Chart(Cell(0.5, 1/3, 1, 2/3), Format('Top %d files with errors', [OVERVIEW_TOP]),
      PairsToItems(FOvErrFiles, False, brError, FPal), otErrorFile);
    Chart(Cell(0, 2/3, 1, 1), Format('Top %d deprecated symbols (W1000/W1006)', [OVERVIEW_TOP]),
      PairsToItems(FOvSymbols, False, brWarning, FPal), otSymbol);
  end;
end;

procedure TBuildLensFrame.pbOverviewPaint(Sender: TObject);
{ First into the buffer, then to the screen in one go - otherwise the
  empty area is briefly visible when repainting (flicker). }
var
  W, H: Integer;
begin
  { Paint handler: never let an exception into the IDE. Only log here -
    setting a status line would trigger another repaint. }
  try
    W := pbOverview.Width;
    H := pbOverview.Height;
    if (W <= 0) or (H <= 0) then Exit;
    if FOvBuffer = nil then
      FOvBuffer := TBitmap.Create;
    if (FOvBuffer.Width <> W) or (FOvBuffer.Height <> H) then
      FOvBuffer.SetSize(W, H);
    PaintOverview(FOvBuffer.Canvas, Rect(0, 0, W, H));
    pbOverview.Canvas.Draw(0, 0, FOvBuffer);
  except
    on E: Exception do
      CaptureLog('overview paint ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildLensFrame.InvalidateOverviewRow(AIndex: Integer);
{ Repaint only the row (hover), without erasing the background. }
var
  R: TRect;
begin
  if (AIndex < 0) or (AIndex > High(FOvHits)) then Exit;
  if (pbOverview.Parent = nil) or not pbOverview.Parent.HandleAllocated then Exit;
  R := FOvHits[AIndex].R;
  R.Offset(pbOverview.Left, pbOverview.Top);
  InvalidateRect(pbOverview.Parent.Handle, @R, False);
end;

function TBuildLensFrame.OverviewHitAt(X, Y: Integer): Integer;
{ Index of the clickable row under (X, Y), otherwise -1. Rows with 0
  messages are not clickable. }
var
  I: Integer;
begin
  Result := -1;
  if not FOvHasData then Exit;
  for I := 0 to High(FOvHits) do
    if (FOvHits[I].Value > 0) and PtInRect(FOvHits[I].R, Point(X, Y)) then
      Exit(I);
end;

procedure TBuildLensFrame.pbOverviewMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
var
  I:   Integer;
  Cur: TCursor;
begin
  try
    I := OverviewHitAt(X, Y);
    if I >= 0 then
      Cur := crHandPoint
    else
      Cur := crDefault;
    if pbOverview.Cursor <> Cur then
      pbOverview.Cursor := Cur;
    if I <> FOvHover then
    begin
      { only the old and the new row, not the whole area }
      InvalidateOverviewRow(FOvHover);
      FOvHover := I;
      InvalidateOverviewRow(FOvHover);
    end;
  except
    on E: Exception do
      CaptureLog('overview move ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildLensFrame.pbOverviewMouseLeave(Sender: TObject);
begin
  try
    if FOvHover >= 0 then
    begin
      InvalidateOverviewRow(FOvHover);
      FOvHover := -1;
    end;
  except
    on E: Exception do
      CaptureLog('overview leave ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildLensFrame.pbOverviewMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  try
    if Button <> mbLeft then Exit;
    I := OverviewHitAt(X, Y);
    if I >= 0 then
      NavigateFromOverview(I, ssCtrl in Shift);
  except
    on E: Exception do
      ShowError('Overview', E);
  end;
end;

procedure TBuildLensFrame.NavigateFromOverview(AIndex: Integer; ACombine: Boolean);
{ Click: filter by it alone in the "Code" tab. Ctrl+click: add to the
  current filter - for the kind as another kind (OR), otherwise as
  another condition (AND). }
var
  Hit: TOvHit;
  F:   TMsgFilter;
begin
  Hit := FOvHits[AIndex];
  if ACombine then
    F := FFilter
  else
    F := TMsgFilter.All;
  case Hit.Target of
    otKind:
      if ACombine and (F.Kinds <> ALL_KINDS) then
        Include(F.Kinds, Hit.Kind)
      else
        F.Kinds := [Hit.Kind];
    otCode:
      F.Code := Hit.Key;
    otFile:
      F.FileName := Hit.Key;
    otErrorFile:
      begin
        F.FileName := Hit.Key;
        { Ctrl: as another condition (AND) to the existing kind }
        if ACombine then
          F.Kinds := F.Kinds * [mkFehler]
        else
          F.Kinds := [mkFehler];
      end;
    otSymbol:
      begin
        { W1000/W1006 name the symbol in quotes }
        F.Text := '''' + Hit.Key + '''';
        if not ACombine then
          F.Kinds := [mkWarnung];
      end;
  end;
  FOvHover := -1;
  ShowCodeTabFiltered(F);
end;

procedure TBuildLensFrame.ShowCodeTabFiltered(const AFilter: TMsgFilter);
{ Set the filter and switch to the "Code" tab - with redrawing suspended
  so that list, fix suggestion and tab change appear in one go instead of
  one after another (flicker). Only with a visible page control:
  WM_SETREDRAW TRUE sets WS_VISIBLE. }
var
  Locked: Boolean;
begin
  Locked := pgcMain.HandleAllocated and IsWindowVisible(pgcMain.Handle);
  if Locked then
    SendMessage(pgcMain.Handle, WM_SETREDRAW, WPARAM(False), 0);
  try
    ApplyFilter(AFilter);
    pgcMain.ActivePage := tsCode;
  finally
    if Locked then
    begin
      SendMessage(pgcMain.Handle, WM_SETREDRAW, WPARAM(True), 0);
      RedrawWindow(pgcMain.Handle, nil, 0,
        RDW_ERASE or RDW_FRAME or RDW_INVALIDATE or RDW_ALLCHILDREN);
    end;
  end;
  { Otherwise the tab change gives the focus to the first field (Code) and
    Windows selects its text. The match list makes more sense - but only
    if the focus is already in this window (never take the focus away
    from the IDE). }
  try
    if HandleAllocated and IsChild(Handle, GetFocus) and lvCodeResult.CanFocus then
      lvCodeResult.SetFocus;
  except
    on E: Exception do
      CaptureLog('ShowCodeTabFiltered focus ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ --------------------------------------------------------------------------- }

procedure TBuildLensFrame.BuildCodeRows;
var
  CodeMap: TDictionary<string, Integer>;   { Code -> Index in FCodeRows }
  I:       Integer;
  Msg:     TBuildMessage;
  Idx:     Integer;
  Row:     TCodeRow;
begin
  CodeMap := TDictionary<string, Integer>.Create;
  SetLength(FCodeRows, 0);
  try
    for I := 0 to FStats.Messages.Count - 1 do
    begin
      Msg := FStats.Messages[I];
      if CodeMap.TryGetValue(Msg.Code, Idx) then
      begin
        Inc(FCodeRows[Idx].Count);
      end
      else
      begin
        Row.Code  := Msg.Code;
        Row.Kind  := Msg.Kind;
        Row.Count := 1;
        Row.Desc  := Msg.Text;
        Idx := Length(FCodeRows);
        SetLength(FCodeRows, Idx + 1);
        FCodeRows[Idx] := Row;
        CodeMap.Add(Msg.Code, Idx);
      end;
    end;
  finally
    CodeMap.Free;
  end;
end;

procedure TBuildLensFrame.ApplySortAndFill;
var
  SortCol: Integer;
  SortAsc: Boolean;
  LI:  TListItem;
  I:   Integer;
  Row: TCodeRow;
begin
  SortCol := FSortCol;
  SortAsc := FSortAsc;

  TArray.Sort<TCodeRow>(FCodeRows,
    TComparer<TCodeRow>.Construct(
      function(const A, B: TCodeRow): Integer
      begin
        case SortCol of
          0: Result := CompareText(A.Code, B.Code);
          1: Result := CompareText(KindLabel[A.Kind], KindLabel[B.Kind]);
          2: Result := A.Count - B.Count;
        else Result := CompareText(A.Desc, B.Desc);
        end;
        if not SortAsc then Result := -Result;
      end));

  lvCodes.SetSortMark(FSortCol, FSortAsc);
  lvCodes.Items.BeginUpdate;
  try
    lvCodes.Items.Clear;
    for I := 0 to High(FCodeRows) do
    begin
      Row := FCodeRows[I];
      LI  := lvCodes.Items.Add;
      LI.Caption    := Row.Code;
      LI.SubItems.Add(KindLabel[Row.Kind]);
      LI.SubItems.Add(IntToStr(Row.Count));
      LI.SubItems.Add(Row.Desc);
    end;
  finally
    lvCodes.Items.EndUpdate;
  end;
end;

procedure TBuildLensFrame.lvCodesColumnClick(Sender: TObject; Column: TListColumn);
begin
  try
    if FSortCol = Column.Index then
      FSortAsc := not FSortAsc
    else
    begin
      FSortCol := Column.Index;
      FSortAsc := Column.Index <> 2;  { count: descending by default }
    end;
    ApplySortAndFill;
  except
    on E: Exception do
      ShowError('lvCodesColumnClick', E);
  end;
end;

{ --------------------------------------------------------------------------- }

procedure FillCombo(ACombo: TComboBox; AValues: TStringList);
{ '(all)' followed by the values (sorted, without duplicates). }
var
  S: string;
begin
  ACombo.Items.BeginUpdate;
  try
    ACombo.Items.Clear;
    ACombo.Items.Add(FILTER_ALL);
    for S in AValues do
      ACombo.Items.Add(S);
  finally
    ACombo.Items.EndUpdate;
  end;
end;

procedure SetComboValue(ACombo: TComboBox; const AValue: string);
var
  V: string;
  I: Integer;
begin
  V := AValue;
  if V = '' then
    V := FILTER_ALL;
  I := ACombo.Items.IndexOf(V);
  if I >= 0 then
    ACombo.ItemIndex := I
  else
    ACombo.Text := V;   { mask or value without matches }
end;

function ComboValue(ACombo: TComboBox): string;
begin
  Result := Trim(ACombo.Text);
  if SameText(Result, FILTER_ALL) then
    Result := '';
end;

procedure TBuildLensFrame.PopulateFilterCombos;
var
  Codes, Files: TStringList;
  Msg:          TBuildMessage;
begin
  Codes := TStringList.Create;
  Files := TStringList.Create;
  try
    Codes.Sorted := True;
    Codes.Duplicates := dupIgnore;
    Files.Sorted := True;
    Files.Duplicates := dupIgnore;
    for Msg in FStats.Messages do
    begin
      if Msg.Code <> '' then
        Codes.Add(Msg.Code);
      if Msg.FileName <> '' then
        Files.Add(Msg.FileName);
    end;
    FillCombo(cmbCode, Codes);
    FillCombo(cmbFile, Files);
  finally
    Codes.Free;
    Files.Free;
  end;
end;

procedure TBuildLensFrame.ResetFilterState;
{ New log: show all messages, clear the history. }
begin
  FFilterUndo.Clear;
  ApplyFilter(TMsgFilter.All, False);
end;

procedure TBuildLensFrame.ApplyFilter(const AFilter: TMsgFilter; ARecord: Boolean);
{ ARecord: remember the previous filter for "Undo". }
begin
  if ARecord and not AFilter.SameAs(FFilter) then
  begin
    FFilterUndo.Add(FFilter);
    while FFilterUndo.Count > MAX_FILTER_UNDO do
      FFilterUndo.Delete(0);
  end;
  FFilter := AFilter;
  FilterToUI;
  RunFilter;
end;

procedure TBuildLensFrame.FilterToUI;
begin
  FUpdatingUI := True;
  try
    SetComboValue(cmbCode, FFilter.Code);
    SetComboValue(cmbFile, FFilter.FileName);
    edtText.Text       := FFilter.Text;
    chkFehler.Checked  := mkFehler  in FFilter.Kinds;
    chkWarnung.Checked := mkWarnung in FFilter.Kinds;
    chkHinweis.Checked := mkHinweis in FFilter.Kinds;
    btnUndoFilter.Enabled  := FFilterUndo.Count > 0;
    btnResetFilter.Enabled := not FFilter.IsAll;
  finally
    FUpdatingUI := False;
  end;
end;

function TBuildLensFrame.UIToFilter: TMsgFilter;
begin
  Result := Default(TMsgFilter);
  Result.Code     := ComboValue(cmbCode);
  Result.FileName := ComboValue(cmbFile);
  Result.Text     := Trim(edtText.Text);
  if chkFehler.Checked then
    Include(Result.Kinds, mkFehler);
  if chkWarnung.Checked then
    Include(Result.Kinds, mkWarnung);
  if chkHinweis.Checked then
    Include(Result.Kinds, mkHinweis);
end;

procedure TBuildLensFrame.RunFilter;
var
  Hits: TList<TBuildMessage>;
  Msg:  TBuildMessage;
begin
  Hits := TList<TBuildMessage>.Create;
  try
    for Msg in FStats.Messages do
      if FFilter.Matches(Msg) then
        Hits.Add(Msg);
    FCodeMsgs := Hits.ToArray;
  finally
    Hits.Free;
  end;
  ApplyCodeSort;   { the chosen sort order persists across filter changes }
  memoRawLine.Clear;
  if FStats.Messages.Count = 0 then
    lblCodeCount.Caption := ''
  else if FFilter.IsAll then
    lblCodeCount.Caption := Format('%d messages', [Length(FCodeMsgs)])
  else
    lblCodeCount.Caption := Format('%d of %d messages',
      [Length(FCodeMsgs), FStats.Messages.Count]);
  UpdateHintPanel;
end;

function MemoLineHeight(AMemo: TMemo): Integer;
var
  DC:  HDC;
  Old: HGDIOBJ;
  TM:  TTextMetric;
begin
  DC := GetDC(0);
  try
    Old := SelectObject(DC, AMemo.Font.Handle);
    GetTextMetrics(DC, TM);
    SelectObject(DC, Old);
  finally
    ReleaseDC(0, DC);
  end;
  Result := TM.tmHeight + TM.tmExternalLeading;
end;

procedure TBuildLensFrame.UpdateHintTitle;
{ Header of the fix suggestion: arrow (shows the state) and code. }
begin
  if FHintCollapsed then
    lblHintTitle.Caption := #$25B8' Fix suggestion for ' + FHintCode
  else
    lblHintTitle.Caption := #$25BE' Fix suggestion for ' + FHintCode;
end;

procedure TBuildLensFrame.LayoutHintPanel;
{ Height of the fix suggestion: collapsed only the header, otherwise as
  many lines as the text has - at most a third of the space shared by
  suggestion and match list (2 to 6 lines; beyond that the text
  scrolls). }
var
  HeaderH, LineH, Lines, MaxLines, Avail: Integer;
begin
  if not pnlHint.Visible then Exit;
  HeaderH := 2 * lblHintTitle.Top + lblHintTitle.Height;
  if FHintCollapsed then
  begin
    memoHint.Visible := False;
    pnlHint.Height := HeaderH;
    Exit;
  end;
  if memoHint.Margins.Top <> HeaderH then
    memoHint.Margins.Top := HeaderH;
  memoHint.Visible := True;
  LineH := Max(1, MemoLineHeight(memoHint));
  Avail := tsCode.ClientHeight - pnlCodeFilter.Height - pnlRawLine.Height;
  MaxLines := EnsureRange((MulDiv(Avail, 34, 100) - HeaderH) div LineH, 2, 6);
  { Scroll bar only if the text does not fit completely (an empty bar is
    distracting). With a bar the text wraps narrower: only toggle when
    the line count in the current state crosses the limit - that does
    not oscillate. }
  Lines := memoHint.Lines.Count;
  if (Lines > MaxLines) and (memoHint.ScrollBars = ssNone) then
    memoHint.ScrollBars := ssVertical
  else if (Lines <= MaxLines) and (memoHint.ScrollBars <> ssNone) then
    memoHint.ScrollBars := ssNone;
  pnlHint.Height := HeaderH + EnsureRange(Lines, 1, MaxLines) * LineH
    + memoHint.Margins.Bottom + 2;
end;

procedure TBuildLensFrame.HintTitleClick(Sender: TObject);
begin
  try
    FHintCollapsed := not FHintCollapsed;
    UpdateHintTitle;
    LayoutHintPanel;
    SaveSettings;   { also applies at the next start }
  except
    on E: Exception do
      ShowError('Fix suggestion', E);
  end;
end;

procedure TBuildLensFrame.CodeTabResize(Sender: TObject);
begin
  try
    LayoutHintPanel;
  except
    on E: Exception do
      CaptureLog('CodeTabResize ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TBuildLensFrame.UpdateHintPanel;
{ Fix suggestion if all matches have the same code. }
var
  Code: string;
  Hint: string;
  I:    Integer;
begin
  Code := '';
  for I := 0 to High(FCodeMsgs) do
    if I = 0 then
      Code := FCodeMsgs[I].Code
    else if not SameText(Code, FCodeMsgs[I].Code) then
    begin
      Code := '';
      Break;
    end;
  Hint := '';
  if Code <> '' then
    Hint := GetHintForCode(Code);
  FHintCode := Code;
  memoHint.Text := Hint;
  UpdateHintTitle;
  if Hint <> '' then
    { alTop: when shown again, place it below the filter rows }
    pnlHint.Top := pnlCodeFilter.Top + pnlCodeFilter.Height;
  pnlHint.Visible      := Hint <> '';
  lblHintTitle.Visible := Hint <> '';
  LayoutHintPanel;
end;

procedure TBuildLensFrame.ApplyCodeSort;
{ Columns: 0 category, 1 code, 2 file, 3 line, 4 message. Ties:
  by file, then line. FCodeSortCol = -1: log order. }
var
  SortCol: Integer;
  SortAsc: Boolean;
  LI:      TListItem;
  I:       Integer;
  Msg:     TBuildMessage;
begin
  SortCol := FCodeSortCol;
  SortAsc := FCodeSortAsc;

  if SortCol >= 0 then
    TArray.Sort<TBuildMessage>(FCodeMsgs,
      TComparer<TBuildMessage>.Construct(
        function(const A, B: TBuildMessage): Integer
        begin
          case SortCol of
            0: Result := CompareText(KindLabel[A.Kind], KindLabel[B.Kind]);
            1: Result := CompareText(A.Code, B.Code);
            2: Result := CompareText(A.FileName, B.FileName);
            3: Result := A.Line - B.Line;
          else Result := CompareText(A.Text, B.Text);
          end;
          if Result = 0 then
            Result := CompareText(A.FileName, B.FileName);
          if Result = 0 then
            Result := A.Line - B.Line;
          if not SortAsc then Result := -Result;
        end));

  lvCodeResult.SetSortMark(FCodeSortCol, FCodeSortAsc);
  lvCodeResult.Items.BeginUpdate;
  try
    lvCodeResult.Items.Clear;
    for I := 0 to High(FCodeMsgs) do
    begin
      Msg := FCodeMsgs[I];
      LI  := lvCodeResult.Items.Add;
      LI.Caption := KindLabel[Msg.Kind];
      LI.SubItems.Add(Msg.Code);
      LI.SubItems.Add(Msg.FileName);
      LI.SubItems.Add(IntToStr(Msg.Line));
      LI.SubItems.Add(Msg.Text);
    end;
  finally
    lvCodeResult.Items.EndUpdate;
  end;
end;

procedure TBuildLensFrame.lvCodeResultColumnClick(Sender: TObject; Column: TListColumn);
begin
  try
    if FCodeSortCol = Column.Index then
      FCodeSortAsc := not FCodeSortAsc
    else
    begin
      FCodeSortCol := Column.Index;
      FCodeSortAsc := True;
    end;
    ApplyCodeSort;
  except
    on E: Exception do
      ShowError('lvCodeResultColumnClick', E);
  end;
end;

procedure TBuildLensFrame.btnFilterClick(Sender: TObject);
begin
  try
    ApplyFilter(UIToFilter);
  except
    on E: Exception do
      ShowError('btnFilterClick', E);
  end;
end;

procedure TBuildLensFrame.cmbFilterSelect(Sender: TObject);
begin
  { A selection from the list (code or file) filters immediately; typed
    text only with Enter or "Filter". }
  if FUpdatingUI then Exit;
  try
    ApplyFilter(UIToFilter);
  except
    on E: Exception do
      ShowError('cmbFilterSelect', E);
  end;
end;

procedure TBuildLensFrame.FilterKeyPress(Sender: TObject; var Key: Char);
begin
  if Key <> #13 then Exit;
  Key := #0;
  try
    ApplyFilter(UIToFilter);
  except
    on E: Exception do
      ShowError('FilterKeyPress', E);
  end;
end;

procedure TBuildLensFrame.chkKindClick(Sender: TObject);
begin
  if FUpdatingUI then Exit;
  try
    ApplyFilter(UIToFilter);
  except
    on E: Exception do
      ShowError('chkKindClick', E);
  end;
end;

procedure TBuildLensFrame.btnUndoFilterClick(Sender: TObject);
var
  F: TMsgFilter;
begin
  try
    if FFilterUndo.Count = 0 then Exit;
    F := FFilterUndo.Last;
    FFilterUndo.Delete(FFilterUndo.Count - 1);
    ApplyFilter(F, False);
  except
    on E: Exception do
      ShowError('btnUndoFilterClick', E);
  end;
end;

procedure TBuildLensFrame.btnResetFilterClick(Sender: TObject);
begin
  try
    ApplyFilter(TMsgFilter.All);
  except
    on E: Exception do
      ShowError('btnResetFilterClick', E);
  end;
end;

procedure TBuildLensFrame.lvCodesDblClick(Sender: TObject);
{ "Error codes" tab: double click filters by the code in the "Code" tab
  (Ctrl: add to the current filter). }
var
  F: TMsgFilter;
begin
  try
    if lvCodes.Selected = nil then Exit;
    if CtrlDown then
      F := FFilter
    else
      F := TMsgFilter.All;
    F.Code := lvCodes.Selected.Caption;
    ShowCodeTabFiltered(F);
  except
    on E: Exception do
      ShowError('lvCodesDblClick', E);
  end;
end;

function TBuildLensFrame.SelectedResult(out AMsg: TBuildMessage): Boolean;
var
  Item: TListItem;
begin
  Item := lvCodeResult.Selected;
  Result := Assigned(Item) and (Item.Index >= 0) and (Item.Index < Length(FCodeMsgs));
  if Result then
    AMsg := FCodeMsgs[Item.Index]
  else
    AMsg := Default(TBuildMessage);
end;

procedure TBuildLensFrame.mnuResultPopup(Sender: TObject);
var
  Msg: TBuildMessage;
  Has: Boolean;
begin
  try
    Has := SelectedResult(Msg);
    miOnlyFile.Enabled     := Has and (Msg.FileName <> '');
    miOnlyCode.Enabled     := Has and (Msg.Code <> '');
    miOnlyKind.Enabled     := Has;
    miOpenInEditor.Enabled := Has and (Msg.FileName <> '');
    if Has then
    begin
      miOnlyFile.Caption := 'Only file ' + StringReplace(Msg.FileName, '&', '&&', [rfReplaceAll]);
      miOnlyCode.Caption := 'Only code ' + Msg.Code;
      miOnlyKind.Caption := 'Only ' + LowerCase(KindPlural[Msg.Kind]);
    end;
  except
    on E: Exception do
      ShowError('mnuResultPopup', E);
  end;
end;

procedure TBuildLensFrame.miRestrictClick(Sender: TObject);
{ Context menu of the match list: narrow the current filter by file
  (Tag 1), code (Tag 2) or kind (Tag 3) of the selected message. }
var
  Msg: TBuildMessage;
  F:   TMsgFilter;
begin
  try
    if not SelectedResult(Msg) then Exit;
    F := FFilter;
    case (Sender as TComponent).Tag of
      1: F.FileName := Msg.FileName;
      2: F.Code     := Msg.Code;
      3: F.Kinds    := [Msg.Kind];
    end;
    ApplyFilter(F);
  except
    on E: Exception do
      ShowError('miRestrictClick', E);
  end;
end;

procedure TBuildLensFrame.miOpenInEditorClick(Sender: TObject);
var
  Msg: TBuildMessage;
begin
  try
    if SelectedResult(Msg) then
      OpenMessageInEditor(Msg);
  except
    on E: Exception do
      ShowError('miOpenInEditorClick', E);
  end;
end;

{ --------------------------------------------------------------------------- }
{  IDE navigation                                                              }
{ --------------------------------------------------------------------------- }

function TBuildLensFrame.FindFileInProjectGroup(const AFileName: string): string;
var
  ModSvc:    IOTAModuleServices;
  ProjGroup: IOTAProjectGroup;
  Project:   IOTAProject;
  ModInfo:   IOTAModuleInfo;
  I, J:      Integer;
begin
  Result := '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, ModSvc) then Exit;

  ProjGroup := nil;
  for I := 0 to ModSvc.ModuleCount - 1 do
    if Supports(ModSvc.Modules[I], IOTAProjectGroup, ProjGroup) then Break;
  if ProjGroup = nil then Exit;

  for I := 0 to ProjGroup.ProjectCount - 1 do
  begin
    Project := ProjGroup.Projects[I];
    for J := 0 to Project.GetModuleCount - 1 do
    begin
      ModInfo := Project.GetModule(J);
      if SameText(ExtractFileName(ModInfo.FileName), AFileName) then
      begin
        Result := ModInfo.FileName;
        Exit;
      end;
    end;
  end;
end;

procedure TBuildLensFrame.OpenAndNavigate(const AFullPath: string; ALine: Integer);
var
  ActionSvc: IOTAActionServices;
  ModSvc:    IOTAModuleServices;
  Module:    IOTAModule;
  SrcEdit:   IOTASourceEditor;
  View:      IOTAEditView;
  Pos:       TOTAEditPos;
  I:         Integer;
begin
  if not Supports(BorlandIDEServices, IOTAActionServices, ActionSvc) then Exit;
  ActionSvc.OpenFile(AFullPath);

  if not Supports(BorlandIDEServices, IOTAModuleServices, ModSvc) then Exit;
  Module := ModSvc.FindModule(AFullPath);
  if Module = nil then Exit;

  for I := 0 to Module.GetModuleFileCount - 1 do
    if Supports(Module.GetModuleFileEditor(I), IOTASourceEditor, SrcEdit) then
    begin
      if SrcEdit.GetEditViewCount > 0 then
      begin
        View     := SrcEdit.GetEditView(0);
        Pos.Line    := ALine;
        Pos.Col     := 1;
        View.CursorPos := Pos;
        View.MoveViewToCursor;
        SrcEdit.Show;
      end;
      Break;
    end;
end;

procedure TBuildLensFrame.lvCodeResultSelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  try
    if Selected and Assigned(Item) and (Item.Index < Length(FCodeMsgs)) then
      memoRawLine.Text := FCodeMsgs[Item.Index].RawLine
    else if not Selected then
      memoRawLine.Clear;
  except
    on E: Exception do
      ShowError('lvCodeResultSelectItem', E);
  end;
end;

procedure TBuildLensFrame.OpenMessageInEditor(const AMsg: TBuildMessage);
var
  Line:     Integer;
  FullPath: string;
begin
  if AMsg.FileName = '' then
  begin
    lblStatus.Caption := 'The message names no file.';
    Exit;
  end;
  Line := AMsg.Line;
  if Line < 1 then Line := 1;   { message without position }

  FullPath := FindFileInProjectGroup(AMsg.FileName);
  if FullPath = '' then
  begin
    lblStatus.Caption := Format('"%s" was not found in the project group.',
      [AMsg.FileName]);
    Exit;
  end;

  lblStatus.Caption := '';
  OpenAndNavigate(FullPath, Line);
end;

procedure TBuildLensFrame.lvCodeResultDblClick(Sender: TObject);
var
  Msg: TBuildMessage;
begin
  try
    if SelectedResult(Msg) then
      OpenMessageInEditor(Msg);
  except
    on E: Exception do
      ShowError('lvCodeResultDblClick', E);
  end;
end;

procedure TBuildLensFrame.Clear;
begin
  memoLog.Clear;
  memoStats.Clear;
  lvCodes.Items.Clear;
  SetLength(FCodeRows, 0);
  FStats.Clear;
  { Reset the filter; with empty statistics this also clears the match list,
    counters and fix suggestion. }
  cmbCode.Items.Clear;
  cmbFile.Items.Clear;
  ResetFilterState;
  SetInfo('');
  lblStatus.Caption  := '';
  memoRawLine.Clear;
  RefreshOverview;
  FOvHasData := False;   { empty state: hint text instead of zero bars }
  pbOverview.Invalidate;
end;

end.
