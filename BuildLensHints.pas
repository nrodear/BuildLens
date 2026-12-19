unit BuildLensHints;

{
  Fix-Vorschlaege fuer bekannte Delphi-Compiler-Codes (dcc32/dcc64), auf
  Englisch wie die ganze Oberflaeche. Wird im BuildLens-Fenster angezeigt,
  wenn ein Code gefiltert wird.
}

interface

function GetHintForCode(const ACode: string): string;

implementation

uses
  System.SysUtils, System.Generics.Collections;

var
  GHints: TDictionary<string, string>;

procedure InitHints;
begin
  GHints := TDictionary<string, string>.Create;

  { ------------------------------------------------------------------ }
  {  Warnungen                                                           }
  { ------------------------------------------------------------------ }

  GHints.Add('W1000',
    'Symbol is deprecated - replace it with the recommended alternative:' + sLineBreak +
    '  StartTransaction  ->  Connection.BeginTrans' + sLineBreak +
    '  Commit            ->  Connection.CommitTrans' + sLineBreak +
    '  Rollback          ->  Connection.RollbackTrans' + sLineBreak +
    '  Suspend/Resume    ->  synchronization objects (TEvent, TCriticalSection)' + sLineBreak +
    '  StrPas/StrPCopy   ->  corresponding SysUtils functions' + sLineBreak +
    '  FileAge(string)   ->  FileAge(string, TDateTime)');

  GHints.Add('W1010',
    'Method hides a virtual method of the base type.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Intended: add "reintroduce":' + sLineBreak +
    '       procedure ToString: string; reintroduce;' + sLineBreak +
    '  2. Not intended: rename the method.' + sLineBreak +
    '  3. To override the base class method: use "override".');

  GHints.Add('W1035',
    'Return value of the function is not defined on all paths.' + sLineBreak +
    'Solution: initialize Result at the start:' + sLineBreak +
    '  Result := Default(ReturnType);  // generic' + sLineBreak +
    '  Result := nil;   // for objects/pointers' + sLineBreak +
    '  Result := False; // for Boolean' + sLineBreak +
    '  Result := 0;     // for Integer');

  GHints.Add('W1036',
    'Variable might be used without initialization.' + sLineBreak +
    'Solution: initialize the variable before its first use:' + sLineBreak +
    '  MyVar := Default(TVarType);' + sLineBreak +
    '  MyVar := 0;  // for Integer/Float' + sLineBreak +
    '  MyVar := '''';  // for String');

  GHints.Add('W1037',
    'Constant object is passed as a var parameter.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Change the parameter from "var" to "const" (if possible).' + sLineBreak +
    '  2. Use a local variable as an intermediate buffer.' + sLineBreak +
    '  3. Explicit conversion via a variable:' + sLineBreak +
    '       var Tmp: TType := Constant;  DoSomething(Tmp);');

  GHints.Add('W1044',
    'Suspicious typecast of string to PAnsiChar.' + sLineBreak +
    'Solution: convert explicitly via AnsiString:' + sLineBreak +
    '  PAnsiChar(AnsiString(MyString))' + sLineBreak +
    'Or replace the API with a Unicode-capable variant.');

  GHints.Add('W1050',
    'WideChar (Char) cannot be used directly in set expressions.' + sLineBreak +
    'Solution: use CharInSet from System.SysUtils:' + sLineBreak +
    '  Before: if C in [''a''..''z'', ''A''..''Z''] then' + sLineBreak +
    '  After:  if CharInSet(C, [''a''..''z'', ''A''..''Z'']) then' + sLineBreak +
    'Make sure System.SysUtils is in the uses clause.');

  GHints.Add('W1055',
    'PUBLISHED caused RTTI ($M+) to be added to the type.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Derive the class from TPersistent (already carries RTTI).' + sLineBreak +
    '  2. Set {$M+} explicitly before the class definition.' + sLineBreak +
    '  3. If RTTI is not needed: change published to public.');

  GHints.Add('W1057',
    'Implicit conversion from AnsiChar to string.' + sLineBreak +
    'Solution: convert explicitly:' + sLineBreak +
    '  string(MyAnsiChar)   // AnsiChar -> string' + sLineBreak +
    '  Char(MyAnsiChar)     // AnsiChar -> WideChar' + sLineBreak +
    'Or move the code to Unicode strings.');

  GHints.Add('W1058',
    'Implicit string conversion with potential data loss (string -> AnsiString).' + sLineBreak +
    'Solution: convert explicitly:' + sLineBreak +
    '  AnsiString(MyString)          // direct conversion' + sLineBreak +
    '  UTF8Encode(MyString)          // for a UTF-8 context' + sLineBreak +
    'Check whether the API really requires AnsiString or a Unicode variant is available.');

  { ------------------------------------------------------------------ }
  {  Hinweise                                                            }
  { ------------------------------------------------------------------ }

  GHints.Add('H2077',
    'A value assigned is never used (dead assignment).' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Remove the assignment if it has no effect.' + sLineBreak +
    '  2. Check whether an exit condition is missing.' + sLineBreak +
    '  3. Check whether Result is initialized incorrectly (function).');

  GHints.Add('H2164',
    'Variable is declared but never used.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Remove the variable.' + sLineBreak +
    '  2. Suppress it with {$HINTS OFF} ... {$HINTS ON} around the spot (not recommended).' + sLineBreak +
    '  3. Check whether the variable is accidentally never set.');

  GHints.Add('H2219',
    'Private symbol (method/field) is declared but never used.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Remove the symbol.' + sLineBreak +
    '  2. Check whether it is mistakenly never called.' + sLineBreak +
    '  3. Raise the visibility to public if intended.');

  GHints.Add('H2365',
    'Compiler directive is not standard.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Check the spelling of the directive (upper/lower case).' + sLineBreak +
    '  2. Make sure the directive is supported in this Delphi version.');

  GHints.Add('H2443',
    'Inline function could not be expanded because a unit is missing from the uses clause.' + sLineBreak +
    'Common cases and solutions:' + sLineBreak +
    '  MessageDlg / MessageDlgPos  ->  add System.UITypes to the uses list' + sLineBreak +
    '  TDataSet.IsEmpty            ->  add Data.DB' + sLineBreak +
    '  TDataSet.Active             ->  add Data.DB' + sLineBreak +
    'Add the missing unit to the uses clause of the .pas file.');

  GHints.Add('H2161',
    'Duplicate resource found; one is discarded.' + sLineBreak +
    'Solution: check whether several .res files contain the same resource (e.g. VERSIONINFO).' + sLineBreak +
    'Common cause: midas.res is linked twice. Remove the explicit' + sLineBreak +
    'link to midas.res or exclude the conflicting library.');

  { ------------------------------------------------------------------ }
  {  Fehler                                                              }
  { ------------------------------------------------------------------ }

  GHints.Add('E2003',
    'Undeclared identifier - the name used is not visible.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Add the missing unit to the uses clause.' + sLineBreak +
    '  2. Check the identifier name for typos.' + sLineBreak +
    '  3. Check the visibility (private/protected/public).' + sLineBreak +
    '  4. Resolve a circular unit dependency (split interface/implementation uses).');

  GHints.Add('E2010',
    'Incompatible types - target and source type do not match.' + sLineBreak +
    'Solutions:' + sLineBreak +
    '  1. Use an explicit typecast: TargetType(Value)' + sLineBreak +
    '  2. Check whether a pointer must be dereferenced.' + sLineBreak +
    '  3. Use an overloaded operator or a conversion function.');

  GHints.Add('E2555',
    'Local function/procedure cannot be captured in an anonymous method.' + sLineBreak +
    'Solution: write the logic inline in the anonymous method.' + sLineBreak +
    'Local variables (Integer, string, etc.) can be captured - local' + sLineBreak +
    'routines cannot. Alternatively move it to a class method.');
end;

{ --------------------------------------------------------------------------- }

function GetHintForCode(const ACode: string): string;
begin
  if not GHints.TryGetValue(UpperCase(ACode), Result) then
    Result := '';
end;

initialization
  InitHints;

finalization
  GHints.Free;

end.
