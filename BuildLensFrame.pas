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
  { Selbst gezeichnete Fassungen unter den Standardnamen (BuildLensTheme):
    das Formular (.dfm) nennt TButton usw., und beim Laden nimmt der Leser
    die Klasse, mit der das Feld im Frame deklariert ist - also diese. So
    bleibt das Formular im Designer der IDE mit Standardkomponenten
    bearbeitbar. }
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

  { Ein Balken der Uebersicht. }
  TChartItem = record
    Text:  string;
    Value: Integer;
    Color: TColor;
  end;
  TChartItems = TArray<TChartItem>;

  TMessageKinds = set of TMessageKind;

  { Design des Fensters: System = hell oder dunkel wie das IDE-Design. }
  TLensTheme = (ltSystem, ltLight, ltDark);

  { Filter des Reiters "Code". Alle Teile gelten zusammen (UND); leere
    Teile filtern nicht. Code und Datei: genau (ohne Gross-/Klein-
    schreibung) oder als Maske mit * und ?; Text: unscharfe Suche ueber
    Code, Dateiname, Zeile und Meldung (FuzzyTextMatches). }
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

  { Anklickbare Zeile der Uebersicht. }
  TOvTarget = (otKind, otCode, otFile, otErrorFile, otSymbol);
  TOvHit = record
    R:      TRect;
    Target: TOvTarget;
    Key:    string;
    Kind:   TMessageKind;   { nur otKind }
    Value:  Integer;        { 0 = nicht anklickbar }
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
    { Filter des Reiters "Code" und sein Verlauf (Rueckgaengig) }
    FFilter:      TMsgFilter;
    FFilterUndo:  TList<TMsgFilter>;
    FUpdatingUI:  Boolean;
    { Uebersicht (Reiter 1): beim Neuaufbau der Statistik gefuellt }
    FOvHasData:   Boolean;
    FOvTotals:    array[TMessageKind] of Integer;
    FOvCodes:     TArray<TCountPair>;
    FOvFiles:     TArray<TCountPair>;
    FOvErrFiles:  TArray<TCountPair>;
    FOvSymbols:   TArray<TCountPair>;
    FOvHits:      TArray<TOvHit>;   { beim Zeichnen gefuellt }
    FOvHover:     Integer;          { Index in FOvHits, -1 = keiner }
    FOvBuffer:    TBitmap;          { Zeichenpuffer gegen Flackern }
    { Design (System/Hell/Dunkel), gespeichert in settings.ini }
    FTheme:       TLensTheme;
    FPal:         TLensPalette;     { Farben des aktiven Designs }
    FTabBar:      TLensTabBar;      { eigene Reiterleiste ueber pgcMain }
    FLines:       TArray<TPanel>;   { Trennlinien (1 Punkt) }
    FThemeNotifier:      TObject;   { IDE meldet Designwechsel (System) }
    FThemeNotifierRef:   IInterface;   { haelt den Notifier am Leben }
    FThemeNotifierIndex: Integer;
    FHintCollapsed: Boolean;        { Behebungsvorschlag eingeklappt (settings.ini) }
    FHintCode:    string;           { Code, zu dem der Vorschlag gehoert }
    FDebugTimer:  TTimer;           { nur zum Testen (debug.cmd) }
    FDebugBase:   array[0..2] of TColor;   { nur zum Testen: Grundfarben fuer "System" }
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
{ Leeres Muster passt immer; mit * oder ? als Maske, sonst genau (beides
  ohne Gross-/Kleinschreibung). }
begin
  if APattern = '' then
    Exit(True);
  if (Pos('*', APattern) > 0) or (Pos('?', APattern) > 0) then
    try
      Result := MatchesMask(AValue, APattern);
    except
      Result := False;   { ungueltige Maske (z. B. offene [) }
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

{ ---- Unscharfe Textsuche (Feld "Text" im Reiter Code) ---- }

function IsWordChar(C: Char): Boolean;
begin
  Result := CharInSet(C, ['0'..'9', 'a'..'z', 'A'..'Z', '_']) or (Ord(C) >= $C0);
end;

function SplitWords(const S: string): TArray<string>;
{ Woerter = Folgen aus Buchstaben, Ziffern, _ (Punkte, Klammern,
  Hochkommas trennen: 'uMainForm.pas' -> umainform, pas). }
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
{ Kommen die Zeichen von AToken der Reihe nach in AWord vor, und zwar
  dicht genug (Spanne hoechstens doppelte Tokenlaenge)? 'umf' in
  'umainform', 'invprt' in 'uinvoiceprinter' - aber nicht drei Buchstaben,
  die weit verstreut in einem langen Wort stehen. }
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
      Exit;   { ab hier passt es auch fuer spaetere Starts nicht mehr }
  end;
end;

function EditDistance(const A, B: string; ALimit: Integer): Integer;
{ Tippfehler-Abstand (Levenshtein; zwei vertauschte Nachbarzeichen zaehlen
  als ein Fehler). Bricht ab, sobald er sicher ueber ALimit liegt. }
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
        Cur[J] := Min(Cur[J], PrevPrev[J - 2] + 1);   { Dreher }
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
{ Ein Suchwort trifft: als Teiltext irgendwo; sonst unscharf in einem
  Wort - als dichte Zeichenfolge (Kuerzel) oder ab 4 Zeichen mit einem
  Tippfehler (ganzes Wort oder Wortanfang). }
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
{ Suche ueber Code, Dateiname, Zeile und Meldung. Mehrere Woerter
  (durch Leerzeichen getrennt) muessen alle treffen. Gross-/Klein-
  schreibung egal. }
var
  Hay:    string;
  Words:  TArray<string>;
  Token:  string;
begin
  Hay := AMsg.Code + ' ' + AMsg.FileName + ' ';
  if AMsg.Line > 0 then
    Hay := Hay + IntToStr(AMsg.Line) + ' ';
  Hay := AnsiLowerCase(Hay + AMsg.Text);
  Words := nil;   { erst bei Bedarf - der Teiltext trifft meist schon }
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
{ Schalterdateien zum Testen in %TEMP%\DelphiBuildBridge. }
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
  FCodeSortCol := -1;   { Reihenfolge des Logs }
  FCodeSortAsc := True;
  FOvHover     := -1;
  FFilter      := TMsgFilter.All;
  FFilterUndo  := TList<TMsgFilter>.Create;
  FilterToUI;
  { Gegen Flackern: die PaintBox fuellt ihre Flaeche selbst (kein Loeschen
    des Hintergrunds beim Invalidate), und der Reiter zeichnet doppelt
    gepuffert (nur die PaintBox liegt darauf). }
  pbOverview.ControlStyle := pbOverview.ControlStyle + [csOpaque];
  tsUebersicht.DoubleBuffered := True;
  { Design: eigene Reiterleiste und Trennlinien anlegen, dann die zuletzt
    gewaehlte Einstellung laden und anwenden }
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
  { Nach jedem IDE-Build das gelesene Log automatisch anzeigen }
  SetCaptureListener(CaptureFinished);
  { Nur zum Testen: mit debug.showwin nimmt das Fenster Befehle aus
    debug.cmd an (Design, Reiter, Log laden - siehe README, Diagnose) }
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
  { der Zeitgeber darf waehrend des Abbaus nicht mehr feuern }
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
  { Einmalige Uebernahme aus dem frueheren Namen 'BuildLogStats'.
    Fehler hier sind egal - dann startet die Liste eben leer. }
  if not FileExists(Result) then
  try
    OldIni := Base + 'BuildLogStats\recent.ini';
    if FileExists(OldIni) and ForceDirectories(ExtractFileDir(Result)) then
      Winapi.Windows.CopyFile(PChar(OldIni), PChar(Result), True);
  except
    { bewusst still: nur Komfort }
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
    { Anzeige darf nie selbst durchschlagen }
  end;
end;

procedure TBuildLensFrame.CaptureFinished(Sender: TObject);
begin
  { Aus dem Hilfsfenster von BuildLensCapture nach jedem gelesenen Build }
  try
    ShowCapturedLog(False);
  except
    on E: Exception do
      ShowError('Showing build log', E);
  end;
end;

procedure TBuildLensFrame.btnFromIDEClick(Sender: TObject);
begin
  { Reiter "Erzeugen"/"Build" des Meldungsfensters jetzt lesen
    (Rueckfall: juengste Log-Datei der Projektgruppe) }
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
    { Nichts gelesen: alte Anzeige stehen lassen, nur den Grund melden.
      (Wurde der Reiter gelesen, aber ohne Meldungen, wird das leere
      Ergebnis gezeigt - Source = csMessageView, Lines leer.) }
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
    { Status: '' oder der Hinweis, warum nur der Rueckfall griff }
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
      { Wie der Parser (TBuildStats.ParseFile): UTF-8 bevorzugen, bei
        Dekodierfehlern das automatisch erkannte Encoding (BOM/ANSI). }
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
    ResetFilterState;   { sonst blieben Filter und Treffer des vorigen Logs }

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
{  Design: System (wie die IDE), Hell, Dunkel                                  }
{ --------------------------------------------------------------------------- }

type
  { Zugriff auf geschuetzte Eigenschaften (Color, Font, ParentBackground) }
  TControlAccess    = class(TControl);
  TWinControlAccess = class(TWinControl);

  { Meldet dem Frame, dass die IDE ihr Design gewechselt hat ("System"). }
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
  { fruehere Werte in settings.ini und debug.cmd (bis die Oberflaeche
    englisch wurde) - werden beim Lesen weiter verstanden }
  THEME_NAMES_OLD: array[TLensTheme] of string = ('System', 'Hell', 'Dunkel');
  SETTINGS_SECTION = 'Darstellung';
  SETTINGS_THEME   = 'Design';
  SETTINGS_HINT    = 'HintCollapsed';   { 0/1: Behebungsvorschlag eingeklappt }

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
{ System/Light/Dark, auch die frueheren Werte Hell/Dunkel; unbekannt:
  ATheme bleibt, Result False. }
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
    S := Ini.ReadString(SETTINGS_SECTION, SETTINGS_THEME, THEME_NAMES[ltSystem]);
    FHintCollapsed := Ini.ReadBool(SETTINGS_SECTION, SETTINGS_HINT, False);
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
  finally
    Ini.Free;
  end;
end;

function TBuildLensFrame.AddLine(AParent: TWinControl; AAlign: TAlign): TPanel;
{ Trennlinie (1 Punkt) am oberen oder unteren Rand von AParent. }
begin
  Result := TPanel.Create(Self);
  Result.BevelOuter := bvNone;
  Result.ParentBackground := False;
  Result.Height := 1;
  Result.Parent := AParent;
  if AAlign = alBottom then
    Result.Top := AParent.Height   { unter alles andere }
  else
    Result.Top := -1;
  Result.Align := AAlign;
  FLines := FLines + [Result];
end;

procedure TBuildLensFrame.BuildChrome;
{ Was nicht im Formular steht: die eigene Reiterleiste (die Reiter des
  Reiterfelds selbst werden unsichtbar), Trennlinien, Marken der Listen. }
var
  I: Integer;
begin
  FTabBar := TLensTabBar.Create(Self);
  FTabBar.Parent := Self;
  FTabBar.Top    := pnlTop.Top + pnlTop.Height;   { unter die Knopfleiste }
  FTabBar.Align  := alTop;
  FTabBar.Pages  := pgcMain;
  pgcMain.TabStop := False;
  for I := 0 to pgcMain.PageCount - 1 do
  begin
    pgcMain.Pages[I].TabVisible := False;
    pgcMain.Pages[I].OnShow     := TabSheetShow;
  end;
  pgcMain.ActivePage := tsUebersicht;

  { die Hauptaktion je Leiste in der Akzentfarbe }
  btnFromIDE.Primary := True;
  btnFilter.Primary  := True;

  lvCodeResult.BadgeColumn  := 0;   { Kategorie }
  lvCodeResult.OnBadgeColor := BadgeColor;
  lvCodes.BadgeColumn       := 1;   { Typ }
  lvCodes.OnBadgeColor      := BadgeColor;

  { der Name des gezeigten Logs steht rechts in der Reiterleiste (in der
    Knopfleiste war er in schmalen Fenstern abgeschnitten) }
  lblInfo.Visible := False;

  { Behebungsvorschlag: die Kopfzeile klappt ihn ein und aus }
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
  { Seite gewechselt (Klick, Filter aus der Uebersicht, Strg+Tab): die
    Reiterleiste zeigt den aktiven Reiter }
  try
    if FTabBar <> nil then
      FTabBar.Invalidate;
  except
    on E: Exception do
      CaptureLog('TabSheetShow ' + E.Message);
  end;
end;

function TBuildLensFrame.BadgeColor(const AText: string; out AColor: TColor): Boolean;
{ Farbe der Marke in den Listen: Fehler / Warnung / Hinweis. }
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
{ Hell/Dunkel: feste Paletten. System: aus den Grundfarben des
  IDE-Designs abgeleitet - die IDE haelt ihren Stil in
  IOTAIDEThemingServices; StyleServices der VCL liefert im Plugin den
  Standardstil von Windows (gemessen: weiss bei dunklem IDE-Design). }
var
  Style:   TCustomStyleServices;
  Theming: IOTAIDEThemingServices;
begin
  case FTheme of
    ltLight: Exit(LightPalette);
    ltDark:  Exit(DarkPalette);
  end;
  if FDebugBaseSet then   { nur zum Testen: debug.cmd sysbase=... }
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
{ Faerbt alle Steuerelemente unter AParent nach ihrer Rolle. Jedes wird
  aus den Stil-Haken der IDE genommen (StyleElements leer,
  csOverrideStylePaint) - gezeichnet wird nur noch mit der Palette. }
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
    { Schriftfarbe nur, wo die VCL bzw. Windows den Text zeichnet (die
      selbst gezeichneten nehmen die Palette), und erst im Fenster: eine
      eigene Schriftfarbe loest ParentFont, und ein Steuerelement mit
      eigener Schrift wuerde beim Einsetzen ins IDE-Fenster ein zweites
      Mal auf dessen DPI skaliert (die Standardschrift ist schon in
      Bildschirm-DPI). }
    if (Parent <> nil) and ((C is TCustomLabel) or (C is TCustomEdit)
       or (C is TCustomComboBox)) then
      TControlAccess(C).Font.Color := Fore;
    if C is TLabel then
      TLabel(C).Transparent := False;   { Flaeche in der Farbe der Leiste }
    ApplyLensPalette(C, @FPal);
    if C is TWinControl then
      ApplyThemeTo(TWinControl(C));
  end;
end;

procedure TBuildLensFrame.ApplyTheme;
{ Palette des gewaehlten Designs bestimmen und auf alles anwenden. }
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
  { Im IDE-Fenster angekommen (auch nach An- und Abdocken): jetzt stimmen
    DPI und Schrift - Design mit Schriftfarben anwenden. }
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
  { Aus dem Notifier der IDE: nie eine Ausnahme durchlassen }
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
  { eigene Referenz: das Objekt lebt, bis der Frame es loslaesst - auch
    wenn die IDE ihre Notifier beim Beenden schon vorher freigibt }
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
  { erst den Rueckverweis loeschen: danach kann eine Meldung der IDE den
    Frame nicht mehr erreichen }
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
{ Der Knopf zeigt das aktuelle Design. }
begin
  btnTheme.Caption := 'Theme: ' + THEME_NAMES[FTheme];
end;

procedure TBuildLensFrame.btnThemeClick(Sender: TObject);
{ Jeder Klick schaltet weiter: System -> Dark -> Light -> System. }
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
    SaveSettings;   { die letzte Wahl gilt beim naechsten Start }
  except
    on E: Exception do
      ShowError('Theme', E);
  end;
end;

{ --------------------------------------------------------------------------- }
{  Nur zum Testen: Befehle aus %TEMP%\DelphiBuildBridge\debug.cmd              }
{ --------------------------------------------------------------------------- }

procedure TBuildLensFrame.RunDebugCommand(const ALine: string);
{ Eine Zeile "name=wert": theme=System|Light|Dark (auch Hell/Dunkel),
  click=<Knopf> (z. B. btnTheme: wie ein Klick, speichert), tab=0..4, load=<Datei>,
  code=<Meldungscode> (Reiter Code, gefiltert), select=<Zeile der
  Trefferliste>, hot=/cold=<Komponente> (Maus darueber/weg),
  drop=<Auswahlfeld> (aufklappen), hint=0|1 (Behebungsvorschlag aus- bzw.
  eingeklappt), sysbase=<Fenster>,<Leiste>,<Schrift>
  als RRGGBB (Grundfarben fuer "System" vorgeben; leer = wieder die der
  IDE). }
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
      ApplyTheme;   { ohne Speichern }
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
    FHintCollapsed := Value = '1';   { ohne Speichern }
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
{  Uebersicht: fuenf Balkendiagramme, selbst gezeichnet                        }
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
{ Horizontales Balkendiagramm als Karte in ACell: Titel, je Eintrag
  Beschriftung links (gekuerzt), Balken auf einer Spur, Zahl rechts.
  Skaliert mit der Zelle. Liefert je gezeigtem Eintrag die Zeile (fuer
  Klicks). Reicht die Hoehe nicht fuer alle Eintraege in Schrifthoehe,
  werden nur die ersten gezeigt und rechts im Titel steht, wie viele
  ("5 von 10"). AHover:
  hervorgehobene Zeile (-1 = keine). }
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

  { Zeilen nie niedriger als die Schrift (+2) - lieber weniger zeigen }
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
    { rechts im Titel, wie viele Eintraege zu sehen sind }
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

  if Count = 0 then Exit;   { nicht einmal eine Zeile passt }
  RowH := Min((Inner.Height - TitleH) div Count, Round(TextH * 1.9));
  BarH := Max(3, Min(Round(RowH * 0.5), S(10)));

  { Laengster Balken = groesster Wert ueberhaupt (der erste, absteigend
    sortiert) - auch wenn nicht alle Eintraege gezeigt werden }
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
    { die Zeile reicht beidseits etwas in den Kartenrand (Hervorhebung) }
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
      { Spur ueber die volle Breite, darauf der Balken }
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
{ Nach jedem Neuaufbau der Statistik (Build, Log oeffnen, Leeren). }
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
  { Zelle als Anteil (0..1) der Flaeche, mit Abstand Gap. }
  begin
    Result := Rect(
      Area.Left + Round(W * AX1) + Gap, Area.Top + Round(H * AY1) + Gap,
      Area.Left + Round(W * AX2) - Gap, Area.Top + Round(H * AY2) - Gap);
  end;

  procedure Chart(const ACell: TRect; const ATitle: string;
    const AItems: TChartItems; ATarget: TOvTarget);
  { Zeichnet ein Diagramm und merkt sich seine Zeilen als Klickziele. }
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
        Hit.Kind := TMessageKind(I);   { Reihenfolge wie TMessageKind }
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

  { Fuenf Diagramme. Breit (z. B. unten angedockt): oben drei Drittel,
    unten zwei Haelften. Sonst: zwei Spalten in zwei Zeilen, darunter die
    veralteten Symbole ueber die ganze Breite. }
  Gap  := MulDiv(5, CurrentPPI, 96);
  Area := ARect;
  Area.Inflate(-Gap, -Gap);   { aussen derselbe Abstand wie zwischen den Karten }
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
{ Erst in den Puffer, dann in einem Stueck auf den Bildschirm - sonst
  sieht man beim Neuzeichnen kurz die leere Flaeche (Flackern). }
var
  W, H: Integer;
begin
  { Paint-Handler: nie eine Ausnahme in die IDE durchlassen. Hier nur
    protokollieren - eine Statuszeile zu setzen loeste neues Zeichnen aus. }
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
{ Nur die Zeile neu zeichnen (Hover), ohne den Hintergrund zu loeschen. }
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
{ Index der anklickbaren Zeile unter (X, Y), sonst -1. Zeilen mit 0
  Meldungen sind nicht anklickbar. }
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
      { nur die alte und die neue Zeile, nicht die ganze Flaeche }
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
{ Klick: im Reiter "Code" nur danach filtern. Strg+Klick: zum aktuellen
  Filter hinzunehmen - bei der Art als weitere Art (ODER), sonst als
  weitere Bedingung (UND). }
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
        { Strg: als weitere Bedingung (UND) zur bisherigen Art }
        if ACombine then
          F.Kinds := F.Kinds * [mkFehler]
        else
          F.Kinds := [mkFehler];
      end;
    otSymbol:
      begin
        { W1000/W1006 nennen das Symbol in Hochkommas }
        F.Text := '''' + Hit.Key + '''';
        if not ACombine then
          F.Kinds := [mkWarnung];
      end;
  end;
  FOvHover := -1;
  ShowCodeTabFiltered(F);
end;

procedure TBuildLensFrame.ShowCodeTabFiltered(const AFilter: TMsgFilter);
{ Filter setzen und zum Reiter "Code" wechseln - mit angehaltenem
  Neuzeichnen, damit Liste, Behebungsvorschlag und Reiterwechsel in einem
  Zug erscheinen statt nacheinander (Flackern). Nur bei sichtbarem
  Reiterfeld: WM_SETREDRAW TRUE setzt WS_VISIBLE. }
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
  { Der Reiterwechsel gibt den Fokus sonst dem ersten Feld (Code) und
    Windows markiert dessen Text. Sinnvoller ist die Trefferliste - aber
    nur, wenn der Fokus schon in diesem Fenster liegt (nie der IDE den
    Fokus nehmen). }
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
      FSortAsc := Column.Index <> 2;  { Anzahl: Standard absteigend }
    end;
    ApplySortAndFill;
  except
    on E: Exception do
      ShowError('lvCodesColumnClick', E);
  end;
end;

{ --------------------------------------------------------------------------- }

procedure FillCombo(ACombo: TComboBox; AValues: TStringList);
{ '(all)' und danach die Werte (sortiert, ohne Dubletten). }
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
    ACombo.Text := V;   { Maske oder Wert ohne Treffer }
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
{ Neues Log: alle Meldungen zeigen, Verlauf leeren. }
begin
  FFilterUndo.Clear;
  ApplyFilter(TMsgFilter.All, False);
end;

procedure TBuildLensFrame.ApplyFilter(const AFilter: TMsgFilter; ARecord: Boolean);
{ ARecord: den bisherigen Filter fuer "Rueckgaengig" merken. }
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
  ApplyCodeSort;   { die gewaehlte Sortierung bleibt ueber Filterwechsel }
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
{ Kopfzeile des Behebungsvorschlags: Pfeil (zeigt den Zustand) und Code. }
begin
  if FHintCollapsed then
    lblHintTitle.Caption := #$25B8' Fix suggestion for ' + FHintCode
  else
    lblHintTitle.Caption := #$25BE' Fix suggestion for ' + FHintCode;
end;

procedure TBuildLensFrame.LayoutHintPanel;
{ Hoehe des Behebungsvorschlags: eingeklappt nur die Kopfzeile, sonst so
  viele Zeilen, wie der Text hat - hoechstens ein Drittel des Platzes,
  den sich Vorschlag und Trefferliste teilen (2 bis 6 Zeilen; darueber
  rollt der Text). }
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
  { Rollbalken nur, wenn der Text nicht ganz passt (ein leerer Balken
    stoert). Mit Balken umbricht der Text enger: nur umschalten, wenn die
    Zeilenzahl im jetzigen Zustand die Grenze kreuzt - das pendelt nicht. }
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
    SaveSettings;   { gilt auch beim naechsten Start }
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
{ Behebungsvorschlag, wenn alle Treffer denselben Code haben. }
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
    { alTop: beim Wiedereinblenden unter den Filterzeilen einordnen }
    pnlHint.Top := pnlCodeFilter.Top + pnlCodeFilter.Height;
  pnlHint.Visible      := Hint <> '';
  lblHintTitle.Visible := Hint <> '';
  LayoutHintPanel;
end;

procedure TBuildLensFrame.ApplyCodeSort;
{ Spalten: 0 Kategorie, 1 Code, 2 Datei, 3 Zeile, 4 Meldung. Gleichstand:
  nach Datei, dann Zeile. FCodeSortCol = -1: Reihenfolge des Logs. }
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
  { Auswahl aus der Liste (Code oder Datei) filtert sofort; Getipptes
    erst mit Enter oder "Filtern". }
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
{ Reiter "Fehlercodes": Doppelklick filtert im Reiter "Code" nach dem
  Code (Strg: zum aktuellen Filter hinzu). }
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
{ Kontextmenue der Trefferliste: den aktuellen Filter um Datei (Tag 1),
  Code (Tag 2) oder Art (Tag 3) der gewaehlten Meldung einengen. }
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
{  IDE-Navigation                                                              }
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
  if Line < 1 then Line := 1;   { Meldung ohne Position }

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
  { Filter zuruecksetzen; mit leerer Statistik leert das auch Trefferliste,
    Zaehler und Behebungsvorschlag. }
  cmbCode.Items.Clear;
  cmbFile.Items.Clear;
  ResetFilterState;
  SetInfo('');
  lblStatus.Caption  := '';
  memoRawLine.Clear;
  RefreshOverview;
  FOvHasData := False;   { leerer Zustand: Hinweistext statt Nullbalken }
  pbOverview.Invalidate;
end;

end.
