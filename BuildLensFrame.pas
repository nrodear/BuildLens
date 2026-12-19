unit BuildLensFrame;

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.IniFiles, System.Types,
  System.Generics.Collections, System.Generics.Defaults, System.Math,
  System.StrUtils, System.Masks,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.Themes,
  ToolsAPI,
  BuildLensParser, BuildLensHints, BuildLensCapture;

type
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

  { Rolle einer Balkenfarbe; die Farbe selbst haengt vom IDE-Design ab. }
  TBarRole = (brError, brWarning, brHint, brNeutral);

  TMessageKinds = set of TMessageKind;

  { Filter des Reiters "Code". Alle Teile gelten zusammen (UND); leere
    Teile filtern nicht. Code und Datei: genau (ohne Gross-/Klein-
    schreibung) oder als Maske mit * und ?; Text: "enthaelt". }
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
  TOvTarget = (otKind, otCode, otFile, otSymbol);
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
    FOvSymbols:   TArray<TCountPair>;
    FOvHits:      TArray<TOvHit>;   { beim Zeichnen gefuellt }
    FOvHover:     Integer;          { Index in FOvHits, -1 = keiner }
    procedure RefreshOverview;
    procedure PaintOverview(ACanvas: TCanvas; const ARect: TRect);
    function  OverviewHitAt(X, Y: Integer): Integer;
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
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure LoadFromFile(const AFileName: string; AddToRecent: Boolean = True);
    procedure Clear;
  end;

implementation

{$R *.dfm}

const
  KindLabel: array[TMessageKind] of string = ('Fehler', 'Warnung', 'Hinweis');
  KindPlural: array[TMessageKind] of string = ('Fehler', 'Warnungen', 'Hinweise');
  ALL_KINDS: TMessageKinds = [Low(TMessageKind)..High(TMessageKind)];
  FILTER_ALL      = '(alle)';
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

function TMsgFilter.Matches(const AMsg: TBuildMessage): Boolean;
begin
  Result := (AMsg.Kind in Kinds)
    and PatternMatches(AMsg.Code, Code)
    and PatternMatches(AMsg.FileName, FileName)
    and ((Text = '') or ContainsText(AMsg.Text, Text));
end;

function CtrlDown: Boolean;
begin
  Result := GetKeyState(VK_CONTROL) < 0;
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
  FRecentFiles := TStringList.Create;
  try
    LoadRecentFiles;
    BuildRecentMenu;
  except
    on E: Exception do
      ShowError('Zuletzt-Liste laden', E);
  end;
  { Nach jedem IDE-Build das gelesene Log automatisch anzeigen }
  SetCaptureListener(CaptureFinished);
end;

destructor TBuildLensFrame.Destroy;
begin
  ClearCaptureListener(Self);
  try
    SaveRecentFiles;
  except
    on E: Exception do
      CaptureLog('SaveRecentFiles ' + E.Message);
  end;
  FRecentFiles.Free;
  FFilterUndo.Free;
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
    Item.Caption := '(keine)';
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
      ShowError('Build-Log anzeigen', E);
  end;
end;

procedure TBuildLensFrame.btnFromIDEClick(Sender: TObject);
begin
  { Reiter "Erzeugen"/"Build" des Meldungsfensters jetzt lesen
    (Rueckfall: juengste Log-Datei der Projektgruppe) }
  try
    if GBuildCapture = nil then
    begin
      lblStatus.Caption := 'Build-Mitschnitt nicht aktiv (ToolsAPI nicht verfuegbar).';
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
      ShowError('Aus IDE-Meldungen', E);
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
      lblStatus.Caption := 'Kein Build-Log gefunden. Bitte zuerst einen Build starten.';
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

    lblInfo.Caption := GBuildCapture.SourceName;
    lblErrorSummary.Caption := Format('%d Fehler  |  %d Warnungen  |  %d Hinweise',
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

    lblInfo.Caption := Format('%s', [ExtractFileName(AFileName)]);
    lblErrorSummary.Caption := Format('%d Fehler  |  %d Warnungen  |  %d Hinweise',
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
{  Uebersicht: vier Balkendiagramme (2x2), selbst gezeichnet                   }
{ --------------------------------------------------------------------------- }

const
  OVERVIEW_TOP = 10;

function ChannelLum(AValue: Byte): Double;
var
  C: Double;
begin
  C := AValue / 255;
  if C <= 0.03928 then
    Result := C / 12.92
  else
    Result := Power((C + 0.055) / 1.055, 2.4);
end;

function RelLuminance(AColor: TColor): Double;
var
  C: TColorRef;
begin
  C := ColorToRGB(AColor);
  Result := 0.2126 * ChannelLum(GetRValue(C)) + 0.7152 * ChannelLum(GetGValue(C))
    + 0.0722 * ChannelLum(GetBValue(C));
end;

function ContrastRatio(A, B: TColor): Double;
var
  LA, LB: Double;
begin
  LA := RelLuminance(A);
  LB := RelLuminance(B);
  Result := (Max(LA, LB) + 0.05) / (Min(LA, LB) + 0.05);
end;

function BlendColor(A, B: TColor; AWeightB: Double): TColor;
{ Mischung A -> B; AWeightB = 0 ergibt A, 1 ergibt B. }
var
  CA, CB: TColorRef;
begin
  CA := ColorToRGB(A);
  CB := ColorToRGB(B);
  Result := TColor(RGB(
    Round(GetRValue(CA) + (GetRValue(CB) - GetRValue(CA)) * AWeightB),
    Round(GetGValue(CA) + (GetGValue(CB) - GetGValue(CA)) * AWeightB),
    Round(GetBValue(CA) + (GetBValue(CB) - GetBValue(CA)) * AWeightB)));
end;

function BarColor(ARole: TBarRole; ABack, AFore: TColor): TColor;
{ Fehler rot, Warnungen gelb, Hinweise gruen, sonst neutral blau - je eine
  Fassung fuer helles und dunkles IDE-Design (nach der Helligkeit von
  clWindow des aktiven Stils). Hell: Gold/Dunkelgruen statt reinem
  Gelb/Gruen, damit die Balken auf Weiss sichtbar bleiben (Kontrast >= 3:1;
  die Zahlen stehen in Textfarbe neben dem Balken). Reicht der Kontrast
  zum Hintergrund nicht (eigene Stile), wird der Balken schrittweise zur
  Textfarbe hin gemischt. Werte als BGR ($00BBGGRR). }
const
  { rot #C62828, gold #B8860B, gruen #2E7D32, blau #466EAA }
  LIGHT: array[TBarRole] of TColor = ($002828C6, $000B86B8, $00327D2E, $00AA6E46);
  { rot #FF6B6B, gelb #FFD54F, gruen #81C784, blau #78A0DC }
  DARK:  array[TBarRole] of TColor = ($006B6BFF, $004FD5FF, $0084C781, $00DCA078);
var
  Step: Integer;
begin
  if RelLuminance(ABack) < 0.3 then
    Result := DARK[ARole]
  else
    Result := LIGHT[ARole];
  Step := 0;
  while (ContrastRatio(Result, ABack) < 3.0) and (Step < 5) do
  begin
    Result := BlendColor(Result, AFore, 0.25);
    Inc(Step);
  end;
end;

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
  const AItems: TChartItems; ABack, AFore: TColor; AHover: Integer): TArray<TRect>;
{ Horizontales Balkendiagramm in ACell: Titel, je Eintrag Beschriftung
  links (gekuerzt), Balken, Zahl am Balkenende. Skaliert mit der Zelle.
  Liefert je Eintrag die Zeile (fuer Klicks) - alle oder keine, wenn zu
  wenig Platz ist. AHover: hervorgehobene Zeile (-1 = keine). }
var
  TextH, TitleH, RowH, BarH: Integer;
  LabelW, ValueW, BarMaxW: Integer;
  MaxV, I, Y, BarW, W: Integer;
  R, Bar, Row: TRect;
  Dim: TColor;
begin
  Result := nil;
  if (ACell.Width < 40) or (ACell.Height < 30) then Exit;
  Dim := BlendColor(AFore, ABack, 0.45);
  TextH := ACanvas.TextHeight('Ag');
  TitleH := TextH + 8;

  ACanvas.Font.Style := [fsBold];
  ACanvas.Font.Color := AFore;
  R := Rect(ACell.Left, ACell.Top, ACell.Right, ACell.Top + TitleH);
  DrawTextIn(ACanvas, ATitle, R, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS);
  ACanvas.Font.Style := [];
  ACanvas.Pen.Color := Dim;
  ACanvas.MoveTo(ACell.Left, ACell.Top + TitleH - 2);
  ACanvas.LineTo(ACell.Right, ACell.Top + TitleH - 2);

  if Length(AItems) = 0 then
  begin
    ACanvas.Font.Color := Dim;
    R := Rect(ACell.Left, ACell.Top + TitleH, ACell.Right, ACell.Bottom);
    DrawTextIn(ACanvas, 'keine Eintr'#$00E4'ge', R, DT_CENTER or DT_VCENTER);
    Exit;
  end;

  RowH := Min((ACell.Height - TitleH - 4) div Length(AItems), Round(TextH * 1.9));
  if RowH < Max(6, TextH div 2) then Exit;   { zu klein - lieber nichts }
  BarH := Max(3, Round(RowH * 0.68));

  MaxV := 1;
  LabelW := 0;
  for I := 0 to High(AItems) do
  begin
    MaxV := Max(MaxV, AItems[I].Value);
    LabelW := Max(LabelW, ACanvas.TextWidth(AItems[I].Text));
  end;
  LabelW := Min(LabelW + 10, Round(ACell.Width * 0.42));
  ValueW := ACanvas.TextWidth(IntToStr(MaxV)) + 10;
  BarMaxW := ACell.Width - LabelW - ValueW;

  SetLength(Result, Length(AItems));
  Y := ACell.Top + TitleH + 2;
  for I := 0 to High(AItems) do
  begin
    Row := Rect(ACell.Left, Y, ACell.Right, Y + RowH);
    Result[I] := Row;
    if I = AHover then
    begin
      ACanvas.Brush.Style := bsSolid;
      ACanvas.Brush.Color := BlendColor(ABack, AFore, 0.12);
      ACanvas.FillRect(Row);
      ACanvas.Font.Style := [fsUnderline];
    end;
    ACanvas.Font.Color := AFore;
    R := Rect(ACell.Left, Y, ACell.Left + LabelW - 6, Y + RowH);
    DrawTextIn(ACanvas, AItems[I].Text, R, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS);
    ACanvas.Font.Style := [];

    BarW := 0;
    if BarMaxW > 0 then
    begin
      BarW := MulDiv(BarMaxW, AItems[I].Value, MaxV);
      if (AItems[I].Value > 0) and (BarW < 2) then
        BarW := 2;
      Bar := Rect(ACell.Left + LabelW, Y + (RowH - BarH) div 2,
        ACell.Left + LabelW + BarW, Y + (RowH - BarH) div 2 + BarH);
      if BarW > 0 then
      begin
        ACanvas.Brush.Style := bsSolid;
        ACanvas.Brush.Color := AItems[I].Color;
        ACanvas.FillRect(Bar);
      end;
    end;

    W := ACell.Left + LabelW + BarW + 4;
    R := Rect(W, Y, Min(ACell.Right, W + ValueW), Y + RowH);
    ACanvas.Font.Color := AFore;
    DrawTextIn(ACanvas, IntToStr(AItems[I].Value), R, DT_LEFT or DT_VCENTER);
    Inc(Y, RowH);
  end;
end;

function PairsToItems(const APairs: TArray<TCountPair>; AByCode: Boolean;
  ARole: TBarRole; ABack, AFore: TColor): TChartItems;
var
  I: Integer;
begin
  SetLength(Result, Length(APairs));
  for I := 0 to High(APairs) do
  begin
    Result[I].Text  := APairs[I].Key;
    Result[I].Value := APairs[I].Value;
    if AByCode then
      Result[I].Color := BarColor(RoleOfCode(APairs[I].Key), ABack, AFore)
    else
      Result[I].Color := BarColor(ARole, ABack, AFore);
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
  FOvSymbols := FStats.TopCounts(ckDeprecated, OVERVIEW_TOP);
  pbOverview.Invalidate;
end;

procedure TBuildLensFrame.PaintOverview(ACanvas: TCanvas; const ARect: TRect);
const
  GAP = 8;
var
  Back, Fore: TColor;
  Style:      TCustomStyleServices;
  Theming:    IOTAIDEThemingServices;
  Kinds:      TChartItems;
  MidX, MidY: Integer;
  R:          TRect;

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
    Rows := DrawBarChart(ACanvas, ACell, ATitle, AItems, Back, Fore, Hover);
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
  { Farben des IDE-Designs (hell/dunkel): die IDE haelt ihren Stil in
    IOTAIDEThemingServices - StyleServices der VCL liefert im Plugin den
    Standardstil (gemessen: weiss bei dunklem IDE-Design). }
  Style := nil;
  if Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming)
     and Theming.IDEThemingEnabled then
    Style := Theming.StyleServices;
  if not Assigned(Style) then
    Style := StyleServices;
  Back := Style.GetSystemColor(clWindow);
  Fore := Style.GetSystemColor(clWindowText);
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Color := Fore;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := Back;
  ACanvas.FillRect(ARect);

  if not FOvHasData then
  begin
    ACanvas.Font.Color := BlendColor(Fore, Back, 0.35);
    DrawTextIn(ACanvas, 'Noch keine Daten - nach einem Build erscheint die ' +
      #$00DC'bersicht hier (oder "Aus IDE-Meldungen" / "Log '#$00F6'ffnen").', ARect,
      DT_CENTER or DT_VCENTER or DT_END_ELLIPSIS);
    Exit;
  end;

  SetLength(Kinds, 3);
  Kinds[0].Text := 'Fehler';
  Kinds[0].Value := FOvTotals[mkFehler];
  Kinds[0].Color := BarColor(brError, Back, Fore);
  Kinds[1].Text := 'Warnungen';
  Kinds[1].Value := FOvTotals[mkWarnung];
  Kinds[1].Color := BarColor(brWarning, Back, Fore);
  Kinds[2].Text := 'Hinweise';
  Kinds[2].Value := FOvTotals[mkHinweis];
  Kinds[2].Color := BarColor(brHint, Back, Fore);

  MidX := (ARect.Left + ARect.Right) div 2;
  MidY := (ARect.Top + ARect.Bottom) div 2;

  R := Rect(ARect.Left + GAP, ARect.Top + GAP, MidX - GAP, MidY - GAP);
  Chart(R, 'Meldungen nach Art', Kinds, otKind);

  R := Rect(MidX + GAP, ARect.Top + GAP, ARect.Right - GAP, MidY - GAP);
  Chart(R, Format('Top %d Meldungscodes', [OVERVIEW_TOP]),
    PairsToItems(FOvCodes, True, brNeutral, Back, Fore), otCode);

  R := Rect(ARect.Left + GAP, MidY + GAP, MidX - GAP, ARect.Bottom - GAP);
  Chart(R, Format('Top %d Dateien (Meldungen)', [OVERVIEW_TOP]),
    PairsToItems(FOvFiles, False, brNeutral, Back, Fore), otFile);

  R := Rect(MidX + GAP, MidY + GAP, ARect.Right - GAP, ARect.Bottom - GAP);
  Chart(R, Format('Top %d veraltete Symbole (W1000/W1006)', [OVERVIEW_TOP]),
    PairsToItems(FOvSymbols, False, brWarning, Back, Fore), otSymbol);
end;

procedure TBuildLensFrame.pbOverviewPaint(Sender: TObject);
begin
  { Paint-Handler: nie eine Ausnahme in die IDE durchlassen. Hier nur
    protokollieren - eine Statuszeile zu setzen loeste neues Zeichnen aus. }
  try
    PaintOverview(pbOverview.Canvas, pbOverview.ClientRect);
  except
    on E: Exception do
      CaptureLog('overview paint ' + E.ClassName + ': ' + E.Message);
  end;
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
  I: Integer;
begin
  try
    I := OverviewHitAt(X, Y);
    if I >= 0 then
      pbOverview.Cursor := crHandPoint
    else
      pbOverview.Cursor := crDefault;
    if I <> FOvHover then
    begin
      FOvHover := I;
      pbOverview.Invalidate;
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
      FOvHover := -1;
      pbOverview.Invalidate;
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
      ShowError('Uebersicht', E);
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
    otSymbol:
      begin
        { W1000/W1006 nennen das Symbol in Hochkommas }
        F.Text := '''' + Hit.Key + '''';
        if not ACombine then
          F.Kinds := [mkWarnung];
      end;
  end;
  FOvHover := -1;
  ApplyFilter(F);
  pgcMain.ActivePage := tsCode;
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
{ '(alle)' und danach die Werte (sortiert, ohne Dubletten). }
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
    lblCodeCount.Caption := Format('%d Meldungen', [Length(FCodeMsgs)])
  else
    lblCodeCount.Caption := Format('%d von %d Meldungen',
      [Length(FCodeMsgs), FStats.Messages.Count]);
  UpdateHintPanel;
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
  memoHint.Text := Hint;
  lblHintTitle.Caption := 'Behebungsvorschlag zu ' + Code + ':';
  if Hint <> '' then
    { alTop: beim Wiedereinblenden unter den Filterzeilen einordnen }
    pnlHint.Top := pnlCodeFilter.Top + pnlCodeFilter.Height;
  pnlHint.Visible      := Hint <> '';
  lblHintTitle.Visible := Hint <> '';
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
    ApplyFilter(F);
    pgcMain.ActivePage := tsCode;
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
      miOnlyFile.Caption := 'Nur Datei ' + StringReplace(Msg.FileName, '&', '&&', [rfReplaceAll]);
      miOnlyCode.Caption := 'Nur Code ' + Msg.Code;
      miOnlyKind.Caption := 'Nur ' + KindPlural[Msg.Kind];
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
    lblStatus.Caption := 'Die Meldung nennt keine Datei.';
    Exit;
  end;
  Line := AMsg.Line;
  if Line < 1 then Line := 1;   { Meldung ohne Position }

  FullPath := FindFileInProjectGroup(AMsg.FileName);
  if FullPath = '' then
  begin
    lblStatus.Caption := Format('"%s" wurde in der Projektgruppe nicht gefunden.',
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
  lblInfo.Caption    := '';
  lblStatus.Caption  := '';
  memoRawLine.Clear;
  RefreshOverview;
  FOvHasData := False;   { leerer Zustand: Hinweistext statt Nullbalken }
  pbOverview.Invalidate;
end;

end.
