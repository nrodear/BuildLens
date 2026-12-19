; =============================================================================
; BuildLensSetup.iss - Inno Setup 6.x installer for the BuildLens IDE plugin
; Adapted from the StaticCodeAnalyser installer. One design-time BPL per
; IDE rail:
;
;   Component  IDE                          BDS   Folder          Registry key
;   d12        Delphi 12, 32-bit IDE        23.0  {app}\bpl\d12    Known Packages
;   d13        Delphi 13, 32-bit IDE        37.0  {app}\bpl\d13    Known Packages
;   d13x64     Delphi 13, 64-bit IDE        37.0  {app}\bpl\d13x64 Known Packages x64
;
; Delphi 12 has no 64-bit IDE (no 23.0\bin64\bds.exe, no designide for Win64),
; so there is no d12x64 rail. The 32-bit IDE (bin\bds.exe) loads only Win32
; BPLs from "Known Packages", the 64-bit IDE (bin64\bds.exe) only Win64 BPLs
; from "Known Packages x64".
;
; Ground rules:
;   * Per user: HKCU + %LOCALAPPDATA%\Programs\BuildLens - NEVER elevate
;     (an elevated setup would write HKCU into the administrator's hive).
;   * Registration: value name = full BPL path, value data = description
;     (NEVER empty - an empty description keeps the package from loading).
;   * Only one registration of BuildLens.bpl may exist per rail: two
;     registrations of the same package make the IDE fail at startup. Setup
;     therefore removes every other BuildLens.bpl entry of a selected rail
;     (e.g. "Install" from source in the IDE) and the former BuildLogStats.bpl.
;   * BuildLens.bpl requires only rtl, vcl and designide, which the IDE
;     already has loaded - no PATH override is needed (unlike SCA).
;   * A rail that is not selected is removed completely (registration, file,
;     folder): Inno would otherwise leave it from an earlier run in place.
;   * Uninstall removes the registry values BEFORE the files and only touches
;     its own registrations.
;   * The setup opens no network connections; the community buttons only
;     open the default browser when clicked.
; =============================================================================

; --- Version -----------------------------------------------------------------
; Must match README.md and the VerInfo of BuildLens.dproj.
; Override with ISCC /DBLVersion=x.y.z
#ifndef BLVersion
  #define BLVersion "0.2.0"
#endif
#define BLAppName       "BuildLens"
#define BLAppLongName   "BuildLens (Delphi IDE plugin)"
#define BLPublisher     "Nicolas Gerlach"
#define BLDescription   "BuildLens IDE plugin"

; --- Community buttons (bottom left of the wizard) ---------------------------
; Empty BLDonateUrl = no donate button.
#ifndef BLDonateUrl
  #define BLDonateUrl "https://paypal.me/nrodear"
#endif
#define BLGitHubUrl     "https://github.com/nrodear/BuildLens"

; --- Files ---------------------------------------------------------------------
#define BLBplName       "BuildLens.bpl"
#define BLOldBplName    "BuildLogStats.bpl"
; Output folders of the IDE builds (Release). Override with
; ISCC /DBLBplSourceDirD12=... /DBLBplSourceDirD13=... /DBLBplSourceDirD13X64=...
#ifndef BLBplSourceDirD12
  #define BLBplSourceDirD12 "C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl"
#endif
#ifndef BLBplSourceDirD13
  #define BLBplSourceDirD13 "C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl"
#endif
#ifndef BLBplSourceDirD13X64
  #define BLBplSourceDirD13X64 "C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\Win64"
#endif
; Repository root relative to this script.
#ifndef BLRepoRoot
  #define BLRepoRoot "..\"
#endif

; --- Registry ------------------------------------------------------------------
#define BDS23Key           "Software\Embarcadero\BDS\23.0"
#define BDS37Key           "Software\Embarcadero\BDS\37.0"
#define KnownPackages23    BDS23Key + "\Known Packages"
#define KnownPackages37    BDS37Key + "\Known Packages"
#define KnownPackages37x64 BDS37Key + "\Known Packages x64"

[Setup]
AppId={{3F6A8D21-5B7C-4E9A-9C3D-B1E2F4A60C57}
AppName={#BLAppName}
AppVersion={#BLVersion}
AppVerName={#BLAppName} {#BLVersion}
; Without VersionInfoVersion the FileVersion of the setup exe stays empty.
VersionInfoVersion={#BLVersion}
AppPublisher={#BLPublisher}
AppPublisherURL={#BLGitHubUrl}
AppSupportURL={#BLGitHubUrl}/issues
AppUpdatesURL={#BLGitHubUrl}/releases
DefaultDirName={localappdata}\Programs\BuildLens
DisableProgramGroupPage=yes
; NEVER elevate (HKCU is the target):
PrivilegesRequired=lowest
OutputDir=Output
OutputBaseFilename=BuildLensSetup-{#BLVersion}
Compression=lzma2
SolidCompression=yes
; The setup runs as a 32-bit process on purpose: HKLM lookups then see the
; WOW6432Node view where the (32-bit) RAD Studio installer writes RootDir.
; HKCU is not redirected, so the "Known Packages x64" key is reached as well.
ArchitecturesAllowed=x86compatible x64compatible
UninstallDisplayName={#BLAppLongName}
UninstallDisplayIcon={uninstallexe}
; No restart needed; the IDE check is done in [Code]:
CloseApplications=no
; Always offer the language choice (English UI on German Windows and vice
; versa is common among Delphi developers):
ShowLanguageDialog=yes
LicenseFile={#BLRepoRoot}LICENSE
WizardStyle=modern

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"

[CustomMessages]
en.IdeRunning=A Delphi IDE (bds.exe) appears to be running. Please close all Delphi instances and start again.
de.IdeRunning=Eine Delphi-IDE (bds.exe) scheint zu laufen. Bitte alle Delphi-Instanzen schliessen und erneut starten.
en.NoDelphi=No supported Delphi version was found on this system. BuildLens supports Delphi 12 (32-bit IDE) and Delphi 13 (32-bit and 64-bit IDE). Setup will close without installing anything.
de.NoDelphi=Auf diesem System wurde keine unterstuetzte Delphi-Version gefunden. BuildLens unterstuetzt Delphi 12 (32-bit-IDE) und Delphi 13 (32-bit- und 64-bit-IDE). Das Setup wird beendet, es wird nichts installiert.
en.OtherRegRemoved=The following other registrations of BuildLens were found and removed (two registrations of the same package would make the IDE fail at startup):%n%n%1%nThe BPL files themselves were not deleted.
de.OtherRegRemoved=Folgende andere Registrierungen von BuildLens wurden gefunden und entfernt (zwei Registrierungen desselben Packages liessen die IDE beim Start scheitern):%n%n%1%nDie BPL-Dateien selbst wurden nicht geloescht.
en.DonateBtn=PayPal Donate
de.DonateBtn=PayPal-Spende
en.StarBtn=Star on GitHub
de.StarBtn=Stern auf GitHub
en.TypeFull=All Delphi versions found
de.TypeFull=Alle gefundenen Delphi-Versionen
en.TypeCustom=Custom
de.TypeCustom=Benutzerdefiniert
en.CompD12=Delphi 12 Athens (32-bit IDE)
de.CompD12=Delphi 12 Athens (32-bit-IDE)
en.CompD13=Delphi 13 Florence (32-bit IDE)
de.CompD13=Delphi 13 Florence (32-bit-IDE)
en.CompD13X64=Delphi 13 Florence (64-bit IDE)
de.CompD13X64=Delphi 13 Florence (64-bit-IDE)
en.NoComponent=Please select at least one Delphi version - otherwise no plugin is installed.
de.NoComponent=Bitte mindestens eine Delphi-Version auswaehlen - sonst wird kein Plugin installiert.
en.ReadyHead=Supported Delphi versions:
de.ReadyHead=Unterstuetzte Delphi-Versionen:
en.ReadyYes1=  Delphi 12 Athens (32-bit IDE, BDS 23.0)
de.ReadyYes1=  Delphi 12 Athens (32-bit-IDE, BDS 23.0)
en.ReadyYes2=  Delphi 13 Florence (32-bit IDE, BDS 37.0)
de.ReadyYes2=  Delphi 13 Florence (32-bit-IDE, BDS 37.0)
en.ReadyYes3=  Delphi 13 Florence (64-bit IDE, BDS 37.0)
de.ReadyYes3=  Delphi 13 Florence (64-bit-IDE, BDS 37.0)
en.ReadyNo1=Delphi 12 has no 64-bit IDE; Delphi 11 and older are not supported.
de.ReadyNo1=Delphi 12 hat keine 64-bit-IDE; Delphi 11 und aelter werden nicht unterstuetzt.
en.ReadyReg=Setup registers BuildLens in each selected IDE (Known Packages / Known Packages x64, current user). Any other registration of BuildLens.bpl in these IDEs (e.g. "Install" from source in the IDE) and the former BuildLogStats.bpl will be removed. Delphi versions that are not selected are removed from an earlier installation.
de.ReadyReg=Das Setup registriert BuildLens in jeder gewaehlten IDE (Known Packages / Known Packages x64, aktueller Benutzer). Andere Registrierungen von BuildLens.bpl in diesen IDEs (z.B. "Install" aus den Quellen in der IDE) und das fruehere BuildLogStats.bpl werden entfernt. Nicht gewaehlte Delphi-Versionen werden aus einer frueheren Installation entfernt.

[Messages]
en.WelcomeLabel2=This will install [name/ver] on your computer (current user only, no administrator rights).%n%nPlease close all running Delphi IDEs before continuing.
de.WelcomeLabel2=[name/ver] wird auf Ihrem Computer installiert (nur fuer den aktuellen Benutzer, ohne Administratorrechte).%n%nBitte schliessen Sie vor dem Fortfahren alle laufenden Delphi-IDEs.

[Types]
Name: "full";   Description: "{cm:TypeFull}"
Name: "custom"; Description: "{cm:TypeCustom}"; Flags: iscustom

[Components]
; Check: decides whether the entry APPEARS at all - an IDE that is not
; installed is not offered. Types: full -> every IDE found is preselected.
; disablenouninstallwarning: Inno's "will not be uninstalled" warning would
; be wrong here, CurStepChanged removes a deselected rail completely.
Name: "d12";    Description: "{cm:CompD12}";    Types: full custom; \
  Flags: disablenouninstallwarning; Check: IsDelphi12Installed
Name: "d13";    Description: "{cm:CompD13}";    Types: full custom; \
  Flags: disablenouninstallwarning; Check: IsDelphi13Installed
Name: "d13x64"; Description: "{cm:CompD13X64}"; Types: full custom; \
  Flags: disablenouninstallwarning; Check: IsDelphi13X64Installed

[Files]
Source: "{#BLBplSourceDirD12}\{#BLBplName}";    DestDir: "{app}\bpl\d12"; \
  Flags: ignoreversion; Components: d12
Source: "{#BLBplSourceDirD13}\{#BLBplName}";    DestDir: "{app}\bpl\d13"; \
  Flags: ignoreversion; Components: d13
Source: "{#BLBplSourceDirD13X64}\{#BLBplName}"; DestDir: "{app}\bpl\d13x64"; \
  Flags: ignoreversion; Components: d13x64
Source: "{#BLRepoRoot}README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BLRepoRoot}LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[UninstallDelete]
Type: dirifempty; Name: "{app}\bpl\d12"
Type: dirifempty; Name: "{app}\bpl\d13"
Type: dirifempty; Name: "{app}\bpl\d13x64"
Type: dirifempty; Name: "{app}\bpl"

[Registry]
; Value name = full BPL path, value data = description (NEVER empty).
; uninsdeletevalue: Inno uninstalls in reverse order, so the value is gone
; BEFORE the files; CurUninstallStepChanged removes it once more.
Root: HKCU; Subkey: "{#KnownPackages23}"; ValueType: string; \
  ValueName: "{app}\bpl\d12\{#BLBplName}"; ValueData: "{#BLDescription}"; \
  Flags: uninsdeletevalue; Components: d12
Root: HKCU; Subkey: "{#KnownPackages37}"; ValueType: string; \
  ValueName: "{app}\bpl\d13\{#BLBplName}"; ValueData: "{#BLDescription}"; \
  Flags: uninsdeletevalue; Components: d13
Root: HKCU; Subkey: "{#KnownPackages37x64}"; ValueType: string; \
  ValueName: "{app}\bpl\d13x64\{#BLBplName}"; ValueData: "{#BLDescription}"; \
  Flags: uninsdeletevalue; Components: d13x64

[Code]
// ---------------------------------------------------------------------------
// IDE detection per rail, IDE process check, coexistence check (other
// BuildLens / BuildLogStats registrations), Disabled Packages cleanup,
// migration of the 0.1.0 layout, removal of deselected rails, uninstall
// order. No network access.
// ---------------------------------------------------------------------------

const
  BDS23_KEY             = '{#BDS23Key}';
  BDS37_KEY             = '{#BDS37Key}';
  KNOWN_PACKAGES_23     = '{#BDS23Key}\Known Packages';
  DISABLED_PACKAGES_23  = '{#BDS23Key}\Disabled Packages';
  KNOWN_PACKAGES_37     = '{#BDS37Key}\Known Packages';
  DISABLED_PACKAGES_37  = '{#BDS37Key}\Disabled Packages';
  KNOWN_PACKAGES_37X64  = '{#BDS37Key}\Known Packages x64';
  DISABLED_PKGS_37X64   = '{#BDS37Key}\Disabled Packages x64';
  BPL_NAME              = '{#BLBplName}';
  OLD_BPL_NAME          = '{#BLOldBplName}';

// Is a Delphi IDE running? Detected via the IDE main window class
// (TAppBuilder) - no process APIs/WMI, stays lowest-privilege. The 32-bit
// and the 64-bit IDE of Delphi 12 and 13 all use this class; the check does
// not tell them apart, which is fine because setup touches several rails.
function IsDelphiIdeRunning: Boolean;
begin
  Result := FindWindowByClassName('TAppBuilder') <> 0;
end;

// Root folder of a BDS version, or '' if it is not installed. RootDir from
// HKCU (exists once the IDE was started for this user), otherwise HKLM
// (32-bit view = WOW6432Node, where the RAD Studio installer writes it).
function BdsRootDir(const AKey: string): string;
begin
  if not RegQueryStringValue(HKEY_CURRENT_USER, AKey, 'RootDir', Result) then
    if not RegQueryStringValue(HKEY_LOCAL_MACHINE, AKey, 'RootDir', Result) then
      Result := '';
end;

// The IDE executable must really exist - a leftover registry key after
// uninstalling Delphi does not count.
function IdeExeExists(const AKey, AExe: string): Boolean;
var
  RootDir: string;
begin
  RootDir := BdsRootDir(AKey);
  Result := (RootDir <> '') and FileExists(AddBackslash(RootDir) + AExe);
end;

// Delphi 12 (BDS 23.0), 32-bit IDE.
function IsDelphi12Installed: Boolean;
begin
  Result := IdeExeExists(BDS23_KEY, 'bin\bds.exe');
end;

// Delphi 13 (BDS 37.0), 32-bit IDE.
function IsDelphi13Installed: Boolean;
begin
  Result := IdeExeExists(BDS37_KEY, 'bin\bds.exe');
end;

// Delphi 13 (BDS 37.0), 64-bit IDE. It is a separate file (bin64\bds.exe)
// and may be missing - then no Win64 BPL may be registered.
function IsDelphi13X64Installed: Boolean;
begin
  Result := IdeExeExists(BDS37_KEY, 'bin64\bds.exe');
end;

function IsAnySupportedIdeInstalled: Boolean;
begin
  Result := IsDelphi12Installed or IsDelphi13Installed or IsDelphi13X64Installed;
end;

// Folder of a rail ('d12', 'd13', 'd13x64').
function RailDir(const ARail: string): string;
begin
  Result := ExpandConstant('{app}\bpl\') + ARail;
end;

// Full path of the installed BPL of a rail = value name of our registration.
function RailBplPath(const ARail: string): string;
begin
  Result := AddBackslash(RailDir(ARail)) + BPL_NAME;
end;

// BPL path of the 0.1.0 layout (Delphi 12 only, no rail subfolder).
function LegacyBplPath: string;
begin
  Result := ExpandConstant('{app}\bpl\') + BPL_NAME;
end;

// A dialog would block a silent run; there the log is enough.
procedure ReportError(const AText: string; const ASilent: Boolean);
begin
  Log(AText);
  if not ASilent then
    MsgBox(AText, mbError, MB_OK);
end;

procedure ReportInfo(const AText: string);
begin
  Log(AText);
  if not WizardSilent then
    MsgBox(AText, mbInformation, MB_OK);
end;

function InitializeSetup: Boolean;
begin
  Result := True;
  // First "is a supported IDE there?", then "is it running?" - the
  // not-installed message is the more precise one.
  if not IsAnySupportedIdeInstalled then
  begin
    ReportError(CustomMessage('NoDelphi'), WizardSilent);
    Result := False;
    Exit;
  end;
  if IsDelphiIdeRunning then
  begin
    ReportError(CustomMessage('IdeRunning'), WizardSilent);
    Result := False;
  end;
end;

// Second check right before writing: an IDE started during the wizard holds
// the BPL. The text stops setup on the "Preparing" page.
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if IsDelphiIdeRunning then
    Result := CustomMessage('IdeRunning');
end;

// Silent counterpart of PrepareToInstall (False ends setup without a
// dialog), and no "Next" on the components page without any selection.
function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpReady) and WizardSilent and IsDelphiIdeRunning then
  begin
    ReportError(CustomMessage('IdeRunning'), True);
    Result := False;
    Exit;
  end;
  if CurPageID <> wpSelectComponents then
    Exit;
  if not (WizardIsComponentSelected('d12')
       or WizardIsComponentSelected('d13')
       or WizardIsComponentSelected('d13x64')) then
  begin
    ReportError(CustomMessage('NoComponent'), WizardSilent);
    Result := False;
  end;
end;

// ---------------------------------------------------------------------------
// Community buttons (bottom left). Clicking opens the default browser in the
// user's context; the setup itself opens no connection.
// ---------------------------------------------------------------------------

procedure OpenCommunityUrl(const Url: string);
var
  ErrCode: Integer;
begin
  ShellExecAsOriginalUser('open', Url, '', '', SW_SHOWNORMAL, ewNoWait, ErrCode);
end;

procedure StarButtonClick(Sender: TObject);
begin
  OpenCommunityUrl('{#BLGitHubUrl}');
end;

#if BLDonateUrl != ""
procedure DonateButtonClick(Sender: TObject);
begin
  OpenCommunityUrl('{#BLDonateUrl}');
end;
#endif

// "Ready to Install" page: supported versions and registration note before
// the standard information (selected components, destination folder).
function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo,
  MemoTypeInfo, MemoComponentsInfo, MemoGroupInfo,
  MemoTasksInfo: String): String;
begin
  Result := CustomMessage('ReadyHead') + NewLine
          + CustomMessage('ReadyYes1') + NewLine
          + CustomMessage('ReadyYes2') + NewLine
          + CustomMessage('ReadyYes3') + NewLine
          + CustomMessage('ReadyNo1') + NewLine + NewLine
          + CustomMessage('ReadyReg') + NewLine;
  if MemoComponentsInfo <> '' then
    Result := Result + NewLine + MemoComponentsInfo + NewLine;
  if MemoDirInfo <> '' then
    Result := Result + NewLine + MemoDirInfo + NewLine;
end;

procedure InitializeWizard;
var
  Btn: TNewButton;
  NextLeft: Integer;
begin
  // Inno default is no word wrap + horizontal scroll bar; the notes are
  // long sentences.
  WizardForm.ReadyMemo.WordWrap   := True;
  WizardForm.ReadyMemo.ScrollBars := ssVertical;

  NextLeft := ScaleX(12);

#if BLDonateUrl != ""
  Btn := TNewButton.Create(WizardForm);
  Btn.Parent  := WizardForm;
  Btn.Left    := NextLeft;
  Btn.Top     := WizardForm.CancelButton.Top;
  Btn.Width   := ScaleX(100);
  Btn.Height  := WizardForm.CancelButton.Height;
  Btn.Caption := CustomMessage('DonateBtn');
  Btn.OnClick := @DonateButtonClick;
  NextLeft := Btn.Left + Btn.Width + ScaleX(8);
#endif

  Btn := TNewButton.Create(WizardForm);
  Btn.Parent  := WizardForm;
  Btn.Left    := NextLeft;
  Btn.Top     := WizardForm.CancelButton.Top;
  Btn.Width   := ScaleX(110);
  Btn.Height  := WizardForm.CancelButton.Height;
  Btn.Caption := CustomMessage('StarBtn');
  Btn.OnClick := @StarButtonClick;
end;

// True for registrations that must not coexist with ours: any BuildLens.bpl
// with a different path, and the former BuildLogStats.bpl. The file name
// counts, not the path - value names may also be written as %Macro%\...bpl.
function IsConflictingEntry(const AValueName, AOwnPath: string): Boolean;
var
  FileName: string;
begin
  FileName := ExtractFileName(AValueName);
  Result := ((CompareText(FileName, BPL_NAME) = 0)
             and (CompareText(AValueName, AOwnPath) <> 0))
         or (CompareText(FileName, OLD_BPL_NAME) = 0);
end;

// Removes conflicting values from one key; collects the removed names.
procedure RemoveConflictingEntries(const AKey, AOwnPath: string; Removed: TStringList);
var
  Names: TArrayOfString;
  I: Integer;
begin
  if not RegGetValueNames(HKEY_CURRENT_USER, AKey, Names) then
    Exit;
  for I := 0 to GetArrayLength(Names) - 1 do
    if IsConflictingEntry(Names[I], AOwnPath) then
    begin
      if RegDeleteValue(HKEY_CURRENT_USER, AKey, Names[I]) then
        Log('Removed conflicting registration: ' + AKey + ' -> ' + Names[I])
      else
        Log('Could not remove conflicting registration: ' + AKey + ' -> ' + Names[I]);
      if (Removed <> nil) and (Removed.IndexOf(Names[I]) < 0) then
        Removed.Add(Names[I]);
    end;
end;

procedure RemoveRegistration(const APath, AKnownKey, ADisabledKey: string);
begin
  RegDeleteValue(HKEY_CURRENT_USER, AKnownKey, APath);
  RegDeleteValue(HKEY_CURRENT_USER, ADisabledKey, APath);
end;

procedure DeleteOwnFile(const APath: string);
begin
  if FileExists(APath) then
    if DeleteFile(APath) then
      Log('Deleted: ' + APath)
    else
      Log('Could not delete: ' + APath);
end;

// Migration of the 0.1.0 layout: {app}\bpl\BuildLens.bpl, registered for
// Delphi 12. It is our own file, so it goes without a message - registry
// first, then the file.
procedure MigrateLegacyLayout;
begin
  if RegValueExists(HKEY_CURRENT_USER, KNOWN_PACKAGES_23, LegacyBplPath)
     or RegValueExists(HKEY_CURRENT_USER, DISABLED_PACKAGES_23, LegacyBplPath) then
    Log('Migrating 0.1.0 registration: ' + LegacyBplPath);
  RemoveRegistration(LegacyBplPath, KNOWN_PACKAGES_23, DISABLED_PACKAGES_23);
  DeleteOwnFile(LegacyBplPath);
end;

// Finish a selected rail; Inno has written the file and the registry value
// by now. Coexistence check only for selected rails - a registry branch
// setup does not serve is left alone.
procedure SetUpRail(const ARail, AKnownKey, ADisabledKey: string; Removed: TStringList);
var
  OwnPath: string;
begin
  OwnPath := RailBplPath(ARail);
  RemoveConflictingEntries(AKnownKey, OwnPath, Removed);
  // Disabled Packages cleanup: if the package was disabled earlier (e.g. via
  // "Can't load package -> No"), the entry would silently block the fresh
  // installation. Stale entries of the conflicting packages go too.
  RegDeleteValue(HKEY_CURRENT_USER, ADisabledKey, OwnPath);
  RemoveConflictingEntries(ADisabledKey, OwnPath, nil);
end;

// Remove a deselected rail completely. Inno does not install a deselected
// component, but it does not remove it from an earlier run either - the
// IDE would keep loading the plugin. Registry first, then file and folder.
procedure RemoveRail(const ARail, AKnownKey, ADisabledKey: string);
begin
  RemoveRegistration(RailBplPath(ARail), AKnownKey, ADisabledKey);
  DeleteOwnFile(RailBplPath(ARail));
  RemoveDir(RailDir(ARail));   // only works when empty - as intended
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Removed: TStringList;
begin
  if CurStep <> ssPostInstall then
    Exit;

  // Before the coexistence check, so the old value is not reported as a
  // foreign registration.
  MigrateLegacyLayout;

  // Not silent - it is the user's own registration that disappears.
  Removed := TStringList.Create;
  try
    if WizardIsComponentSelected('d12') then
      SetUpRail('d12', KNOWN_PACKAGES_23, DISABLED_PACKAGES_23, Removed)
    else
      RemoveRail('d12', KNOWN_PACKAGES_23, DISABLED_PACKAGES_23);

    if WizardIsComponentSelected('d13') then
      SetUpRail('d13', KNOWN_PACKAGES_37, DISABLED_PACKAGES_37, Removed)
    else
      RemoveRail('d13', KNOWN_PACKAGES_37, DISABLED_PACKAGES_37);

    if WizardIsComponentSelected('d13x64') then
      SetUpRail('d13x64', KNOWN_PACKAGES_37X64, DISABLED_PKGS_37X64, Removed)
    else
      RemoveRail('d13x64', KNOWN_PACKAGES_37X64, DISABLED_PKGS_37X64);

    if Removed.Count > 0 then
      ReportInfo(FmtMessage(CustomMessage('OtherRegRemoved'), [Removed.Text]));
  finally
    Removed.Free;
  end;
end;

function InitializeUninstall: Boolean;
begin
  Result := True;
  if IsDelphiIdeRunning then
  begin
    ReportError(CustomMessage('IdeRunning'), UninstallSilent);
    Result := False;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  // usUninstall fires BEFORE the files are deleted: registry first. Only our
  // own registrations are removed, for all rails regardless of the selection
  // (deleting what does not exist has no effect). uninsdeletevalue does the
  // same; this also covers the Disabled Packages entries and the 0.1.0 path.
  if CurUninstallStep = usUninstall then
  begin
    RemoveRegistration(RailBplPath('d12'), KNOWN_PACKAGES_23, DISABLED_PACKAGES_23);
    RemoveRegistration(RailBplPath('d13'), KNOWN_PACKAGES_37, DISABLED_PACKAGES_37);
    RemoveRegistration(RailBplPath('d13x64'), KNOWN_PACKAGES_37X64, DISABLED_PKGS_37X64);
    RemoveRegistration(LegacyBplPath, KNOWN_PACKAGES_23, DISABLED_PACKAGES_23);
  end;
end;
