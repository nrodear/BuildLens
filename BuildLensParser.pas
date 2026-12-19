unit BuildLensParser;

{
  Parses Delphi compiler output (dcc32/dcc64/...) and returns formatted
  statistics.

  The main source is the text of the "Build" tab ("Erzeugen" in the German
  IDE) of the IDE message window (BuildLensCapture); the fallback is log
  files (MSBuild, saved IDE output). Format template: uCompilerMessageParse
  in the StaticCodeAnalyser repo.

  Message lines (number is always [EFWH] + four digits; the KIND comes from
  the letter of the number, not from the word before it - so German and
  English IDEs work the same):
    IDE      [dcc32 Warnung] unit1.pas(42): W1000 Symbol '...' ist veraltet
    IDE      [dcc32 Hint] unit1.pas(42): H2443 Inline function ...
    IDE      [dcc32 Schwerwiegender Fehler] F1026 Datei nicht gefunden ...
             (no position)
    msbuild  D:\p\unit1.pas(42,3): warning W1000: Text [D:\p\x.dproj]
    dcc-CLI  Sub\unit1.pas(42) Warning: W1000 Text
  Leading spaces/tabs are ignored; indented continuation lines
  ("  unit1.pas(12): Verwandte Deklaration ...") are not counted.

  If IDE lines ([dccNN ...]) are present, only those count; otherwise the
  msbuild/CLI lines, duplicates (msbuild repeats them in the summary)
  once.

  Frame and summary lines (German/English IDE):
    Erzeugen von X.dproj (Debug, Win64)   / Building X.dproj (...)
    Compilieren von X.dproj (Debug, Win64) / Compiling X.dproj (...)
    Erfolg / Success, Fehlgeschlagen / Misslungen / Failed (D12 German:
    "Misslungen")
    Verstrichene Zeit: 00:00:00.7 / Elapsed time: 00:00:00.7
    Vergangene Zeit 00:00:17.43   / Time Elapsed 00:00:17.43   (msbuild)
    605 Warnung(en) / 605 Warning(s), 0 Fehler / 0 Error(s)    (msbuild)
  A project group yields one frame per project: projects, configurations
  and platforms are collected, times are added up.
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

  { What TBuildStats.TopCounts counts by. }
  TCountKey = (ckCode, ckFile, ckErrorFile, ckDeprecated);
  TCountPair = TPair<string, Integer>;

  TBuildStats = class
  private
    FMessages:      TList<TBuildMessage>;
    FOtherMessages: TList<TBuildMessage>;   { msbuild/CLI form, fallback only }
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
    FSawErrSum:     Boolean;   { msbuild summary line "N errors" seen }
    FSawWarnSum:    Boolean;   { msbuild summary line "N warnings" seen }

    procedure ParseLine(const ALine: string);
    function  GetBuildTime: string;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Clear;
    procedure ParseFile(const AFileName: string);
    procedure ParseLines(ALines: TStrings);

    function FormatReport: string;
    { The ATop most frequent codes / files (all messages or errors only) /
      deprecated symbols, sorted descending
      by count (ties alphabetically). Messages without a file or
      without a symbol are not counted there. }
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

{ True if ALines looks like compiler output: a project header like
  "Building X.dproj (...)", a message line or a frame line
  (Success/Erfolg, Failed/Fehlgeschlagen/Misslungen, Elapsed time/
  Verstrichene Zeit). Plausibility check for the message window
  reader. }
function LooksLikeCompilerOutput(ALines: TStrings): Boolean;
{ Stricter: only a project header or an IDE message line ([dccNN ...]) - so
  the reader may recognise a tree as the Build tab by its content alone. }
function LooksLikeIdeBuildTab(ALines: TStrings): Boolean;
{ Name of the deprecated symbol/unit from W1000/W1006 (first text in
  '...'), otherwise ''. }
function DeprecatedSymbol(const AMsg: TBuildMessage): string;

implementation

const
  RX_NR   = '([EFWH]\d{4})';
  RX_POS  = '\((\d+)(?:,(\d+))?\)';
  RX_TEXT = ':?(?:\s+(.*))?$';
  RX_TOOL = '^\[([^\s\]]+)\s+([^\]]+)\]\s*';

function MakePatterns: TLinePatterns;
begin
  { Groups: IdePos 1 tool, 2 word, 3 file, 4 line, 5 column, 6 no., 7 text }
  Result.IdePos   := TRegEx.Create(RX_TOOL + '(.+?)' + RX_POS + ':\s*' + RX_NR + RX_TEXT);
  { IdeNoPos 1 tool, 2 word, 3 no., 4 text }
  Result.IdeNoPos := TRegEx.Create(RX_TOOL + RX_NR + RX_TEXT);
  { MsBuild 1 file, 2 line, 3 column, 4 word, 5 no., 6 text }
  Result.MsBuild  := TRegEx.Create('^(.+?)' + RX_POS + '\s*:\s*([^:]*?)\s*' + RX_NR +
    '\s*:\s*(.*)$');
  { CliPos 1 file, 2 line, 3 column, 4 word, 5 no., 6 text }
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
  { Delphi does not count non-participating groups at the end - without the
    Count check, Groups[i] raises "index out of bounds". }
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
    Result := mkFehler;   { E and F }
end;

function StripProjectSuffix(const AText: string): string;
var
  P: Integer;
begin
  { msbuild appends ' [D:\p\x.dproj]' }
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

  { IDE form: [dcc32 Warning] ... }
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
    Exit;   { never count other bracket lines (e.g. bridge echo) }
  end;

  { msbuild/CLI form: fallback only (see ParseLines), duplicates once.
    Indented continuation lines ("  x.pas(12): Related declaration ...")
    carry no number and match no form. }
  M := FRx.MsBuild.Match(T);
  IsMsBuild := M.Success;
  if not IsMsBuild then
    M := FRx.CliPos.Match(T);
  if M.Success then
  begin
    Msg := MakeMessage(M, 1, 2, 5, 6, T);
    if IsMsBuild then
      Msg.Text := StripProjectSuffix(Msg.Text);
    { Key from the FILE NAME (not the raw path) without column: msbuild
      writes absolute paths with (42,3), the dcc CLI relative ones with
      (42) - the same message should only count once. }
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
    { Prefer UTF-8 (IDE/MSBuild logs); on decoding errors fall back to the
      auto-detected encoding (BOM/ANSI). }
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

  { IDE lines take precedence; msbuild/CLI lines only count without them
    (an msbuild log can contain both forms of the same message). }
  if FMessages.Count = 0 then
    FMessages.AddRange(FOtherMessages);
  FOtherMessages.Clear;
  FOtherKeys.Clear;

  { Always count hints ourselves (no footer entry of their own) }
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

  { Warnings: the msbuild footer counts warnings + hints together
    (warnings = total - hints). If that is negative or the line is
    missing, count ourselves - this affects ONLY the warnings. The text of
    the IDE message window never has a footer. }
  if FSawWarnSum and (FTotalWarnings - FTotalHints >= 0) then
    FTotalWarnings := FTotalWarnings - FTotalHints
  else
    FTotalWarnings := CountedW;

  { Errors: once a summary line has been seen, never below it - errors
    without a position (F1026, MSBxxxx) appear only there - and never below
    the number of error lines read. }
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

      { code counters }
      if CodeCount.ContainsKey(Msg.Code) then
        CodeCount[Msg.Code] := CodeCount[Msg.Code] + 1
      else
      begin
        CodeCount.Add(Msg.Code, 1);
        CodeDesc.Add(Msg.Code, Msg.Text);
      end;

      { File counters }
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

      { Deprecated symbols/units from W1000/W1006 }
      Sym := DeprecatedSymbol(Msg);
      if Sym <> '' then
      begin
        if SymCount.ContainsKey(Sym) then
          SymCount[Sym] := SymCount[Sym] + 1
        else
          SymCount.Add(Sym, 1);
      end;
    end;

    { --- Header --- }
    SL.Add('BUILD LOG STATISTICS');
    SL.Add('===========================================');
    SL.Add('');
    SL.Add('Project:        ' + IfThen(FProjectName <> '', FProjectName, '(unknown)'));
    SL.Add('Configuration:  ' + IfThen(FConfig    <> '', FConfig,    '-'));
    SL.Add('Platform:       ' + IfThen(FPlatform  <> '', FPlatform,  '-'));

    SL.Add('Build time:     ' + IfThen(BuildTime <> '', BuildTime, '-'));
    SL.Add('Result:         ' + IfThen(FSuccess, 'SUCCESS', 'FAILED'));

    { --- Message counts --- }
    SL.Add('');
    SL.Add('MESSAGES');
    SL.Add(LINE);
    SL.Add(Format('  Errors:      %d', [FTotalErrors]));
    SL.Add(Format('  Warnings:    %d', [FTotalWarnings]));
    SL.Add(Format('  Hints:       %d', [FTotalHints]));
    SL.Add(Format('  Total:       %d', [FTotalErrors + FTotalWarnings + FTotalHints]));

    { --- Top Codes --- }
    SL.Add('');
    SL.Add('MOST FREQUENT CODES');
    SL.Add(LINE);
    AppendTop(SL, CodeCount, CodeDesc, 0);

    { --- Deprecated symbols --- }
    if SymCount.Count > 0 then
    begin
      SL.Add('');
      SL.Add('DEPRECATED SYMBOLS (W1000/W1006)');
      SL.Add(LINE);
      AppendTop(SL, SymCount, nil, 0);
    end;

    { --- Top files warnings --- }
    if FileWarn.Count > 0 then
    begin
      SL.Add('');
      SL.Add('FILES WITH MOST WARNINGS');
      SL.Add(LINE);
      AppendTop(SL, FileWarn, nil, 1);
    end;

    { --- Top files hints --- }
    if FileHint.Count > 0 then
    begin
      SL.Add('');
      SL.Add('FILES WITH MOST HINTS');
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
