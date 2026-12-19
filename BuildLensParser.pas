unit BuildLensParser;

{
  Parst Delphi-Compiler-Ausgaben (dcc32/dcc64/...) und liefert eine
  formatierte Statistik.

  Hauptquelle ist der Text des Reiters "Erzeugen"/"Build" im IDE-
  Meldungsfenster (BuildLensCapture), Rueckfall sind Log-Dateien (MSBuild,
  gespeicherte IDE-Ausgabe). Format-Vorlage: uCompilerMessageParse im
  StaticCodeAnalyser-Repo.

  Meldungszeilen (Nummer immer [EFWH] + vier Ziffern; die ART kommt aus dem
  Buchstaben der Nummer, nicht aus dem Wort davor - damit gehen deutsche
  und englische IDE gleich):
    IDE      [dcc32 Warnung] datei.pas(42): W1000 Symbol '...' ist veraltet
    IDE      [dcc32 Hint] datei.pas(42): H2443 Inline function ...
    IDE      [dcc32 Schwerwiegender Fehler] F1026 Datei nicht gefunden ...
             (ohne Position)
    msbuild  D:\p\datei.pas(42,3): warning W1000: Text [D:\p\x.dproj]
    dcc-CLI  Sub\datei.pas(42) Warning: W1000 Text
  Fuehrende Leerzeichen/Tabs werden ignoriert; eingerueckte Folgezeilen
  ("  datei.pas(12): Verwandte Deklaration ...") zaehlen nicht.

  Kommen IDE-Zeilen ([dccNN ...]) vor, zaehlen nur diese; sonst die
  msbuild-/CLI-Zeilen, doppelte (msbuild wiederholt sie in der
  Zusammenfassung) einmal.

  Rahmen- und Summenzeilen (DE/EN):
    Erzeugen von X.dproj (Debug, Win64)   / Building X.dproj (...)
    Compilieren von X.dproj (Debug, Win64) / Compiling X.dproj (...)
    Erfolg / Success, Fehlgeschlagen / Misslungen / Failed (D12 deutsch:
    "Misslungen")
    Verstrichene Zeit: 00:00:00.7 / Elapsed time: 00:00:00.7
    Vergangene Zeit 00:00:17.43   / Time Elapsed 00:00:17.43   (msbuild)
    605 Warnung(en) / 605 Warning(s), 0 Fehler / 0 Error(s)    (msbuild)
  Eine Projektgruppe liefert je Projekt einen Rahmen: Projekte,
  Konfigurationen und Plattformen werden gesammelt, Zeiten addiert.
}

interface

uses
  System.SysUtils, System.Classes,
  System.Generics.Collections, System.Generics.Defaults,
  System.RegularExpressions, System.StrUtils, System.Math;

type
  TMessageKind = (mkFehler, mkWarnung, mkHinweis);

  TBuildMessage = record
    Kind:     TMessageKind;
    FileName: string;
    Line:     Integer;
    Code:     string;
    Text:     string;
    RawLine:  string;
  end;

  TLinePatterns = record
    IdePos, IdeNoPos, MsBuild, CliPos: TRegEx;
    Proj, Time, Failed, Succeeded, WarnSum, ErrSum: TRegEx;
  end;

  { Wonach TBuildStats.TopCounts zaehlt. }
  TCountKey = (ckCode, ckFile, ckErrorFile, ckDeprecated);
  TCountPair = TPair<string, Integer>;

  TBuildStats = class
  private
    FMessages:      TList<TBuildMessage>;
    FOtherMessages: TList<TBuildMessage>;   { msbuild-/CLI-Form, nur Rueckfall }
    FOtherKeys:     TDictionary<string, Boolean>;
    FRx:            TLinePatterns;
    FProjectName:   string;
    FConfig:        string;
    FPlatform:      string;
    FBuildSeconds:  Double;
    FTimeCount:     Integer;
    FSuccess:       Boolean;
    FTotalErrors:   Integer;
    FTotalWarnings: Integer;
    FTotalHints:    Integer;
    FSawErrSum:     Boolean;   { msbuild-Summenzeile "N Fehler" gesehen }
    FSawWarnSum:    Boolean;   { msbuild-Summenzeile "N Warnung(en)" gesehen }

    procedure ParseLine(const ALine: string);
    function  GetBuildTime: string;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Clear;
    procedure ParseFile(const AFileName: string);
    procedure ParseLines(ALines: TStrings);

    function FormatReport: string;
    { Die ATop haeufigsten Codes / Dateien (alle Meldungen bzw. nur Fehler) /
      veralteten Symbole, absteigend
      nach Anzahl (bei Gleichstand alphabetisch). Meldungen ohne Datei bzw.
      ohne Symbol zaehlen dort nicht. }
    function TopCounts(AKey: TCountKey; ATop: Integer): TArray<TCountPair>;

    property ProjectName:   string  read FProjectName;
    property Config:        string  read FConfig;
    property Platform:      string  read FPlatform;
    property BuildTime:     string  read GetBuildTime;
    property Success:       Boolean read FSuccess;
    property TotalErrors:   Integer read FTotalErrors;
    property TotalWarnings: Integer read FTotalWarnings;
    property TotalHints:    Integer read FTotalHints;
    property Messages:      TList<TBuildMessage> read FMessages;
  end;

{ True, wenn ALines nach Compiler-Ausgabe aussieht: Projektkopf wie
  "Erzeugen von X.dproj (...)", eine Meldungszeile oder eine Rahmenzeile
  (Erfolg/Success, Fehlgeschlagen/Misslungen/Failed, Verstrichene Zeit/
  Elapsed time). Plausibilitaetspruefung fuer den Leser des
  Meldungsfensters. }
function LooksLikeCompilerOutput(ALines: TStrings): Boolean;
{ Strenger: nur Projektkopf oder IDE-Meldungszeile ([dccNN ...]) - damit
  der Leser einen Baum allein am Inhalt als Build-Reiter erkennen darf. }
function LooksLikeIdeBuildTab(ALines: TStrings): Boolean;
{ Name des veralteten Symbols/der veralteten Unit aus W1000/W1006 (erster
  Text in '...'), sonst ''. }
function DeprecatedSymbol(const AMsg: TBuildMessage): string;

implementation

const
  RX_NR   = '([EFWH]\d{4})';
  RX_POS  = '\((\d+)(?:,(\d+))?\)';
  RX_TEXT = ':?(?:\s+(.*))?$';
  RX_TOOL = '^\[([^\s\]]+)\s+([^\]]+)\]\s*';

function MakePatterns: TLinePatterns;
begin
  { Gruppen: IdePos 1 Tool, 2 Wort, 3 Datei, 4 Zeile, 5 Spalte, 6 Nr, 7 Text }
  Result.IdePos   := TRegEx.Create(RX_TOOL + '(.+?)' + RX_POS + ':\s*' + RX_NR + RX_TEXT);
  { IdeNoPos 1 Tool, 2 Wort, 3 Nr, 4 Text }
  Result.IdeNoPos := TRegEx.Create(RX_TOOL + RX_NR + RX_TEXT);
  { MsBuild 1 Datei, 2 Zeile, 3 Spalte, 4 Wort, 5 Nr, 6 Text }
  Result.MsBuild  := TRegEx.Create('^(.+?)' + RX_POS + '\s*:\s*([^:]*?)\s*' + RX_NR +
    '\s*:\s*(.*)$');
  { CliPos 1 Datei, 2 Zeile, 3 Spalte, 4 Wort, 5 Nr, 6 Text }
  Result.CliPos   := TRegEx.Create('^(.+?)' + RX_POS + '\s+([^:()]+?)\s*:\s*' + RX_NR + RX_TEXT);

  Result.Proj    := TRegEx.Create(
    '^(?:Erzeugen von|Compilieren von|Building|Compiling)\s+(.+?\.\w*proj)\s+\(([^,]+),\s*([^)]+)\)',
    [roIgnoreCase]);
  Result.Time    := TRegEx.Create(
    '^(?:Verstrichene Zeit|Vergangene Zeit|Elapsed time|Time Elapsed)\s*:?\s*(\d+):(\d+):(\d+(?:[.,]\d+)?)',
    [roIgnoreCase]);
  Result.Failed  := TRegEx.Create('^(?:Fehlgeschlagen|Misslungen|Failed)$', [roIgnoreCase]);
  Result.Succeeded := TRegEx.Create('^(?:Erfolg|Erfolgreich|Success|Succeeded)$', [roIgnoreCase]);
  Result.WarnSum := TRegEx.Create('^(\d+)\s+(?:Warnung\(en\)|Warning\(s\))', [roIgnoreCase]);
  Result.ErrSum  := TRegEx.Create('^(\d+)\s+(?:Fehler|Error\(s\))\s*$', [roIgnoreCase]);
end;

function GroupText(const M: TMatch; AIndex: Integer): string;
begin
  { Nicht teilnehmende Gruppen am Ende zaehlt Delphi nicht mit - ohne die
    Count-Pruefung wirft Groups[i] "Index ausserhalb des Bereichs". }
  if (AIndex > 0) and (AIndex < M.Groups.Count) and M.Groups[AIndex].Success then
    Result := M.Groups[AIndex].Value
  else
    Result := '';
end;

function KindOfCode(const ACode: string): TMessageKind;
begin
  if (ACode <> '') and CharInSet(ACode[1], ['W', 'w']) then
    Result := mkWarnung
  else if (ACode <> '') and CharInSet(ACode[1], ['H', 'h']) then
    Result := mkHinweis
  else
    Result := mkFehler;   { E und F }
end;

function StripProjectSuffix(const AText: string): string;
var
  P: Integer;
begin
  { msbuild haengt ' [D:\p\x.dproj]' an }
  Result := AText;
  if not EndsText('proj]', Result) then Exit;
  P := LastDelimiter('[', Result);
  if (P > 1) and (Result[P - 1] = ' ') then
    Result := TrimRight(Copy(Result, 1, P - 1));
end;

function MakeMessage(const M: TMatch; AFileG, ALineG, ACodeG, ATextG: Integer;
  const ARaw: string): TBuildMessage;
begin
  Result.Code     := GroupText(M, ACodeG);
  Result.Kind     := KindOfCode(Result.Code);
  Result.FileName := ExtractFileName(Trim(GroupText(M, AFileG)));
  Result.Line     := StrToIntDef(GroupText(M, ALineG), 0);
  Result.Text     := Trim(GroupText(M, ATextG));
  Result.RawLine  := ARaw;
end;

procedure AddDistinct(var AList: string; const AValue: string);
var
  Item: string;
begin
  if AValue = '' then Exit;
  for Item in AList.Split([', ']) do
    if SameText(Item, AValue) then Exit;
  if AList = '' then
    AList := AValue
  else
    AList := AList + ', ' + AValue;
end;

function LooksLikeCompilerOutput(ALines: TStrings): Boolean;
var
  Rx: TLinePatterns;
  I:  Integer;
  T:  string;
begin
  Result := False;
  if ALines = nil then Exit;
  Rx := MakePatterns;
  for I := 0 to ALines.Count - 1 do
  begin
    T := Trim(ALines[I]);
    if T = '' then Continue;
    if Rx.Proj.IsMatch(T) or Rx.IdePos.IsMatch(T) or Rx.IdeNoPos.IsMatch(T)
       or Rx.MsBuild.IsMatch(T) or Rx.Failed.IsMatch(T)
       or Rx.Succeeded.IsMatch(T) or Rx.Time.IsMatch(T) then
      Exit(True);
  end;
end;

function LooksLikeIdeBuildTab(ALines: TStrings): Boolean;
var
  Rx: TLinePatterns;
  I:  Integer;
  T:  string;
begin
  Result := False;
  if ALines = nil then Exit;
  Rx := MakePatterns;
  for I := 0 to ALines.Count - 1 do
  begin
    T := Trim(ALines[I]);
    if T = '' then Continue;
    if Rx.Proj.IsMatch(T) or Rx.IdePos.IsMatch(T) or Rx.IdeNoPos.IsMatch(T) then
      Exit(True);
  end;
end;

function DeprecatedSymbol(const AMsg: TBuildMessage): string;
var
  P1, P2: Integer;
begin
  Result := '';
  if not (SameText(AMsg.Code, 'W1000') or SameText(AMsg.Code, 'W1006')) then
    Exit;
  P1 := Pos('''', AMsg.Text);
  if P1 = 0 then Exit;
  Inc(P1);
  P2 := Pos('''', AMsg.Text, P1);
  if P2 > P1 then
    Result := Copy(AMsg.Text, P1, P2 - P1);
end;

{ --------------------------------------------------------------------------- }

constructor TBuildStats.Create;
begin
  inherited;
  FMessages      := TList<TBuildMessage>.Create;
  FOtherMessages := TList<TBuildMessage>.Create;
  FOtherKeys     := TDictionary<string, Boolean>.Create;
  FRx            := MakePatterns;
  FSuccess       := True;
end;

destructor TBuildStats.Destroy;
begin
  FOtherKeys.Free;
  FOtherMessages.Free;
  FMessages.Free;
  inherited;
end;

procedure TBuildStats.Clear;
begin
  FMessages.Clear;
  FOtherMessages.Clear;
  FOtherKeys.Clear;
  FProjectName   := '';
  FConfig        := '';
  FPlatform      := '';
  FBuildSeconds  := 0;
  FTimeCount     := 0;
  FSuccess       := True;
  FTotalErrors   := 0;
  FTotalWarnings := 0;
  FTotalHints    := 0;
  FSawErrSum     := False;
  FSawWarnSum    := False;
end;

function TBuildStats.GetBuildTime: string;
begin
  if FTimeCount = 0 then
    Result := ''
  else
    Result := FormatFloat('0.00', FBuildSeconds, TFormatSettings.Invariant) + ' s';
end;

{ --------------------------------------------------------------------------- }

procedure TBuildStats.ParseLine(const ALine: string);
var
  T:    string;
  M:    TMatch;
  Msg:  TBuildMessage;
  Key:  string;
  Secs: Double;
  IsMsBuild: Boolean;
begin
  T := Trim(ALine);
  if T = '' then Exit;

  { IDE-Form: [dcc32 Warnung] ... }
  if T[1] = '[' then
  begin
    M := FRx.IdePos.Match(T);
    if M.Success then
    begin
      FMessages.Add(MakeMessage(M, 3, 4, 6, 7, T));
      Exit;
    end;
    M := FRx.IdeNoPos.Match(T);
    if M.Success then
    begin
      FMessages.Add(MakeMessage(M, 0, 0, 3, 4, T));
      Exit;
    end;
    Exit;   { andere Klammer-Zeilen (z. B. Bruecken-Echo) nie zaehlen }
  end;

  { msbuild-/CLI-Form: nur Rueckfall (siehe ParseLines), Dubletten einmal.
    Eingerueckte Folgezeilen ("  x.pas(12): Verwandte Deklaration ...")
    tragen keine Nummer und passen auf keine Form. }
  M := FRx.MsBuild.Match(T);
  IsMsBuild := M.Success;
  if not IsMsBuild then
    M := FRx.CliPos.Match(T);
  if M.Success then
  begin
    Msg := MakeMessage(M, 1, 2, 5, 6, T);
    if IsMsBuild then
      Msg.Text := StripProjectSuffix(Msg.Text);
    { Schluessel aus dem DATEINAMEN (nicht dem Rohpfad) ohne Spalte: msbuild
      schreibt absolut mit (42,3), die dcc-CLI relativ mit (42) - dieselbe
      Meldung soll nur einmal zaehlen. }
    Key := LowerCase(Msg.FileName) + #1 + IntToStr(Msg.Line) + #1 +
      UpperCase(Msg.Code) + #1 + Msg.Text;
    if not FOtherKeys.ContainsKey(Key) then
    begin
      FOtherKeys.Add(Key, True);
      FOtherMessages.Add(Msg);
    end;
    Exit;
  end;

  M := FRx.Proj.Match(T);
  if M.Success then
  begin
    AddDistinct(FProjectName, ExtractFileName(Trim(M.Groups[1].Value)));
    AddDistinct(FConfig,      Trim(M.Groups[2].Value));
    AddDistinct(FPlatform,    Trim(M.Groups[3].Value));
    Exit;
  end;

  M := FRx.Time.Match(T);
  if M.Success then
  begin
    Secs := StrToFloatDef(StringReplace(M.Groups[3].Value, ',', '.', []), 0,
      TFormatSettings.Invariant);
    FBuildSeconds := FBuildSeconds + StrToIntDef(M.Groups[1].Value, 0) * 3600
      + StrToIntDef(M.Groups[2].Value, 0) * 60 + Secs;
    Inc(FTimeCount);
    Exit;
  end;

  if FRx.Failed.IsMatch(T) then
  begin
    FSuccess := False;
    Exit;
  end;

  M := FRx.WarnSum.Match(T);
  if M.Success then
  begin
    FTotalWarnings := StrToIntDef(M.Groups[1].Value, FTotalWarnings);
    FSawWarnSum := True;
    Exit;
  end;

  M := FRx.ErrSum.Match(T);
  if M.Success then
  begin
    FTotalErrors := StrToIntDef(M.Groups[1].Value, FTotalErrors);
    FSawErrSum := True;
    if FTotalErrors > 0 then FSuccess := False;
  end;
end;

{ --------------------------------------------------------------------------- }

procedure TBuildStats.ParseFile(const AFileName: string);
var
  Lines: TStringList;
begin
  Clear;
  Lines := TStringList.Create;
  try
    { UTF-8 bevorzugen (IDE-/MSBuild-Logs), bei Dekodierfehlern auf das
      automatisch erkannte Encoding (BOM/ANSI) zurueckfallen. }
    try
      Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    except
      Lines.LoadFromFile(AFileName);
    end;
    ParseLines(Lines);
  finally
    Lines.Free;
  end;
end;

procedure TBuildStats.ParseLines(ALines: TStrings);
var
  I:         Integer;
  Msg:       TBuildMessage;
  CountedW:  Integer;
  CountedE:  Integer;
begin
  for I := 0 to ALines.Count - 1 do
    ParseLine(ALines[I]);

  { IDE-Zeilen haben Vorrang; nur ohne sie zaehlen msbuild-/CLI-Zeilen
    (ein msbuild-Log kann beide Formen derselben Meldung enthalten). }
  if FMessages.Count = 0 then
    FMessages.AddRange(FOtherMessages);
  FOtherMessages.Clear;
  FOtherKeys.Clear;

  { Hinweise immer selbst zaehlen (kein eigener Footer-Eintrag) }
  FTotalHints := 0;
  CountedW := 0;
  CountedE := 0;
  for I := 0 to FMessages.Count - 1 do
  begin
    Msg := FMessages[I];
    case Msg.Kind of
      mkHinweis: Inc(FTotalHints);
      mkWarnung: Inc(CountedW);
      mkFehler:
        begin
          Inc(CountedE);
          FSuccess := False;
        end;
    end;
  end;

  { Warnungen: der msbuild-Footer zaehlt Warnungen + Hinweise zusammen
    (Warnungen = Summe - Hinweise). Ist das negativ oder fehlt die Zeile,
    selbst zaehlen - das betrifft NUR die Warnungen. Der Text des IDE-
    Meldungsfensters hat nie einen Footer. }
  if FSawWarnSum and (FTotalWarnings - FTotalHints >= 0) then
    FTotalWarnings := FTotalWarnings - FTotalHints
  else
    FTotalWarnings := CountedW;

  { Fehler: sobald eine Summenzeile gesehen wurde, nie unter ihr - Fehler
    ohne Position (F1026, MSBxxxx) stehen nur dort -, und nie unter der Zahl
    der gelesenen Fehlerzeilen. }
  if FSawErrSum then
    FTotalErrors := Max(FTotalErrors, CountedE)
  else
    FTotalErrors := CountedE;
  if FTotalErrors > 0 then
    FSuccess := False;
end;

{ --------------------------------------------------------------------------- }

function ComparePairsDesc(const A, B: TCountPair): Integer;
begin
  Result := B.Value - A.Value;
  if Result = 0 then
    Result := CompareText(A.Key, B.Key);
end;

function TBuildStats.TopCounts(AKey: TCountKey; ATop: Integer): TArray<TCountPair>;
var
  Dict:  TDictionary<string, Integer>;
  Msg:   TBuildMessage;
  Key:   string;
  N:     Integer;
  Pairs: TArray<TCountPair>;
begin
  Result := nil;
  Dict := TDictionary<string, Integer>.Create;
  try
    for Msg in FMessages do
    begin
      case AKey of
        ckCode:       Key := Msg.Code;
        ckFile:       Key := Msg.FileName;
        ckErrorFile:  if Msg.Kind = mkFehler then Key := Msg.FileName else Key := '';
      else
        Key := DeprecatedSymbol(Msg);
      end;
      if Key = '' then Continue;
      if Dict.TryGetValue(Key, N) then
        Dict[Key] := N + 1
      else
        Dict.Add(Key, 1);
    end;
    Pairs := Dict.ToArray;
  finally
    Dict.Free;
  end;
  TArray.Sort<TCountPair>(Pairs, TComparer<TCountPair>.Construct(ComparePairsDesc));
  if (ATop > 0) and (Length(Pairs) > ATop) then
    SetLength(Pairs, ATop);
  Result := Pairs;
end;

function TBuildStats.FormatReport: string;
const
  LINE  = '---------------------------------------------';
  TOP_N = 10;

  function PadRight(const S: string; W: Integer): string;
  begin
    Result := S + StringOfChar(' ', Max(0, W - Length(S)));
  end;

  procedure SortedPairs(Dict: TDictionary<string, Integer>;
    out Pairs: TArray<TCountPair>);
  begin
    Pairs := Dict.ToArray;
    TArray.Sort<TCountPair>(Pairs,
      TComparer<TCountPair>.Construct(ComparePairsDesc));
  end;

  procedure AppendTop(SL: TStringList; Dict: TDictionary<string, Integer>;
    DescDict: TDictionary<string, string>; FileW: Integer);
  var
    Pairs: TArray<TCountPair>;
    I:     Integer;
    Desc:  string;
  begin
    SortedPairs(Dict, Pairs);
    for I := 0 to Min(TOP_N - 1, High(Pairs)) do
    begin
      Desc := '';
      if Assigned(DescDict) then
      begin
        if not DescDict.TryGetValue(Pairs[I].Key, Desc) then Desc := '';
        if Length(Desc) > 38 then Desc := Copy(Desc, 1, 38) + '...';
      end;
      if FileW > 0 then
        SL.Add(Format('  %-40s %4dx', [PadRight(Pairs[I].Key, 40), Pairs[I].Value]))
      else
        SL.Add(Format('  %s  %4dx   %s', [PadRight(Pairs[I].Key, 6), Pairs[I].Value, Desc]));
    end;
  end;

var
  SL:        TStringList;
  CodeCount: TDictionary<string, Integer>;
  CodeDesc:  TDictionary<string, string>;
  FileWarn:  TDictionary<string, Integer>;
  FileHint:  TDictionary<string, Integer>;
  SymCount:  TDictionary<string, Integer>;
  I:         Integer;
  Msg:       TBuildMessage;
  Sym:       string;
begin
  SL        := TStringList.Create;
  CodeCount := TDictionary<string, Integer>.Create;
  CodeDesc  := TDictionary<string, string>.Create;
  FileWarn  := TDictionary<string, Integer>.Create;
  FileHint  := TDictionary<string, Integer>.Create;
  SymCount  := TDictionary<string, Integer>.Create;
  try
    for I := 0 to FMessages.Count - 1 do
    begin
      Msg := FMessages[I];

      { Code-Zaehler }
      if CodeCount.ContainsKey(Msg.Code) then
        CodeCount[Msg.Code] := CodeCount[Msg.Code] + 1
      else
      begin
        CodeCount.Add(Msg.Code, 1);
        CodeDesc.Add(Msg.Code, Msg.Text);
      end;

      { Datei-Zaehler }
      if Msg.Kind = mkWarnung then
      begin
        if FileWarn.ContainsKey(Msg.FileName) then
          FileWarn[Msg.FileName] := FileWarn[Msg.FileName] + 1
        else
          FileWarn.Add(Msg.FileName, 1);
      end
      else if Msg.Kind = mkHinweis then
      begin
        if FileHint.ContainsKey(Msg.FileName) then
          FileHint[Msg.FileName] := FileHint[Msg.FileName] + 1
        else
          FileHint.Add(Msg.FileName, 1);
      end;

      { Veraltete Symbole/Units aus W1000/W1006 }
      Sym := DeprecatedSymbol(Msg);
      if Sym <> '' then
      begin
        if SymCount.ContainsKey(Sym) then
          SymCount[Sym] := SymCount[Sym] + 1
        else
          SymCount.Add(Sym, 1);
      end;
    end;

    { --- Kopfzeile --- }
    SL.Add('BUILD LOG STATISTIK');
    SL.Add('===========================================');
    SL.Add('');
    SL.Add('Projekt:        ' + IfThen(FProjectName <> '', FProjectName, '(unbekannt)'));
    SL.Add('Konfiguration:  ' + IfThen(FConfig    <> '', FConfig,    '-'));
    SL.Add('Plattform:      ' + IfThen(FPlatform  <> '', FPlatform,  '-'));

    SL.Add('Bauzeit:        ' + IfThen(BuildTime <> '', BuildTime, '-'));
    SL.Add('Ergebnis:       ' + IfThen(FSuccess, 'ERFOLG', 'FEHLER'));

    { --- Meldungszahlen --- }
    SL.Add('');
    SL.Add('MELDUNGEN');
    SL.Add(LINE);
    SL.Add(Format('  Fehler:      %d', [FTotalErrors]));
    SL.Add(Format('  Warnungen:   %d', [FTotalWarnings]));
    SL.Add(Format('  Hinweise:    %d', [FTotalHints]));
    SL.Add(Format('  Gesamt:      %d', [FTotalErrors + FTotalWarnings + FTotalHints]));

    { --- Top Codes --- }
    SL.Add('');
    SL.Add('HAEUFIGSTE CODES');
    SL.Add(LINE);
    AppendTop(SL, CodeCount, CodeDesc, 0);

    { --- Veraltete Symbole --- }
    if SymCount.Count > 0 then
    begin
      SL.Add('');
      SL.Add('VERALTETE SYMBOLE (W1000/W1006)');
      SL.Add(LINE);
      AppendTop(SL, SymCount, nil, 0);
    end;

    { --- Top Dateien Warnungen --- }
    if FileWarn.Count > 0 then
    begin
      SL.Add('');
      SL.Add('DATEIEN MIT MEISTEN WARNUNGEN');
      SL.Add(LINE);
      AppendTop(SL, FileWarn, nil, 1);
    end;

    { --- Top Dateien Hinweise --- }
    if FileHint.Count > 0 then
    begin
      SL.Add('');
      SL.Add('DATEIEN MIT MEISTEN HINWEISEN');
      SL.Add(LINE);
      AppendTop(SL, FileHint, nil, 1);
    end;

    SL.Add('');
    SL.Add('===========================================');

    Result := SL.Text;
  finally
    SL.Free;
    CodeCount.Free;
    CodeDesc.Free;
    FileWarn.Free;
    FileHint.Free;
    SymCount.Free;
  end;
end;

end.
