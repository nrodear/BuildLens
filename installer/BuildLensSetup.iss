; =============================================================================
; BuildLensSetup.iss - Inno Setup 6.x installer for the BuildLens IDE plugin
; Adapted from the StaticCodeAnalyser installer (reduced to one design-time
; BPL for Delphi 12 = BDS 23.0, 32-bit IDE).
;
; Ground rules:
;   * Per user: HKCU + %LOCALAPPDATA%\Programs\BuildLens - NEVER elevate
;     (an elevated setup would write HKCU into the administrator's hive).
;   * Registration under "Known Packages": value name = full BPL path,
;     value data = description (NEVER empty - an empty description keeps the
;     package from loading).
;   * Only one registration of BuildLens.bpl may exist: two registrations of
;     the same package make the IDE fail at startup. Setup therefore removes
;     every other BuildLens.bpl entry (e.g. "Install" from source in the IDE)
;     and the former BuildLogStats.bpl.
;   * Uninstall removes the registry values BEFORE the files and only touches
;     its own registration.
;   * The setup opens no network connections; the community buttons only
;     open the default browser when clicked.
; =============================================================================

; --- Version -----------------------------------------------------------------
; Must match README.md and the VerInfo of BuildLens.dproj.
; Override with ISCC /DBLVersion=x.y.z
#ifndef BLVersion
  #define BLVersion "0.1.0"
#endif
#define BLAppName       "BuildLens"
#define BLAppLongName   "BuildLens (Delphi 12 IDE plugin)"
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
; Output folder of the IDE build (Release, Win32). Override with
; ISCC /DBLBplSourceDir=...
#ifndef BLBplSourceDir
  #define BLBplSourceDir "C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl"
#endif
; Repository root relative to this script.
#ifndef BLRepoRoot
  #define BLRepoRoot "..\"
#endif

; --- Registry ------------------------------------------------------------------
#define BDS23Key        "Software\Embarcadero\BDS\23.0"
#define KnownPackages23 BDS23Key + "\Known Packages"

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
; The setup runs as a 32-bit process; the BPL is for the 32-bit IDE.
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
en.NoDelphi12=Delphi 12 (BDS 23.0) was not found on this system. BuildLens supports Delphi 12 (32-bit IDE) only. Setup will close without installing anything.
de.NoDelphi12=Delphi 12 (BDS 23.0) wurde auf diesem System nicht gefunden. BuildLens unterstuetzt nur Delphi 12 (32-bit-IDE). Das Setup wird beendet, es wird nichts installiert.
en.OtherRegRemoved=The following other registrations of BuildLens were found and removed (two registrations of the same package would make the IDE fail at startup):%n%n%1%nThe BPL files themselves were not deleted.
de.OtherRegRemoved=Folgende andere Registrierungen von BuildLens wurden gefunden und entfernt (zwei Registrierungen desselben Packages liessen die IDE beim Start scheitern):%n%n%1%nDie BPL-Dateien selbst wurden nicht geloescht.
en.DonateBtn=PayPal Donate
de.DonateBtn=PayPal-Spende
en.StarBtn=Star on GitHub
de.StarBtn=Stern auf GitHub
en.ReadyHead=Supported Delphi version: Delphi 12 Athens (32-bit IDE, BDS 23.0).
de.ReadyHead=Unterstuetzte Delphi-Version: Delphi 12 Athens (32-bit-IDE, BDS 23.0).
en.ReadyReg=Setup registers BuildLens in the IDE (Known Packages, current user). Any other registration of BuildLens.bpl (e.g. "Install" from source in the IDE) and the former BuildLogStats.bpl will be removed.
de.ReadyReg=Das Setup registriert BuildLens in der IDE (Known Packages, aktueller Benutzer). Andere Registrierungen von BuildLens.bpl (z.B. "Install" aus den Quellen in der IDE) und das fruehere BuildLogStats.bpl werden entfernt.

[Messages]
en.WelcomeLabel2=This will install [name/ver] on your computer (current user only, no administrator rights).%n%nPlease close all running Delphi IDEs before continuing.
de.WelcomeLabel2=[name/ver] wird auf Ihrem Computer installiert (nur fuer den aktuellen Benutzer, ohne Administratorrechte).%n%nBitte schliessen Sie vor dem Fortfahren alle laufenden Delphi-IDEs.

[Files]
Source: "{#BLBplSourceDir}\{#BLBplName}"; DestDir: "{app}\bpl"; Flags: ignoreversion
Source: "{#BLRepoRoot}README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BLRepoRoot}LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[UninstallDelete]
Type: dirifempty; Name: "{app}\bpl"

[Registry]
; Value name = full BPL path, value data = description (NEVER empty).
; uninsdeletevalue: Inno uninstalls in reverse order, so the value is gone
; BEFORE the files; CurUninstallStepChanged removes it once more.
Root: HKCU; Subkey: "{#KnownPackages23}"; ValueType: string; \
  ValueName: "{app}\bpl\{#BLBplName}"; ValueData: "{#BLDescription}"; \
  Flags: uninsdeletevalue

[Code]
// ---------------------------------------------------------------------------
// IDE process check, coexistence check (other BuildLens / BuildLogStats
// registrations), Disabled Packages cleanup, uninstall order.
// No network access.
// ---------------------------------------------------------------------------

const
  BDS23_KEY            = '{#BDS23Key}';
  KNOWN_PACKAGES_23    = '{#BDS23Key}\Known Packages';
  DISABLED_PACKAGES_23 = '{#BDS23Key}\Disabled Packages';
  BPL_NAME             = '{#BLBplName}';
  OLD_BPL_NAME         = '{#BLOldBplName}';

// Is a Delphi IDE running? Detected via the IDE main window class
// (TAppBuilder) - no process APIs/WMI, stays lowest-privilege.
function IsDelphiIdeRunning: Boolean;
begin
  Result := FindWindowByClassName('TAppBuilder') <> 0;
end;

// Is Delphi 12 (BDS 23.0) installed? RootDir from HKCU (exists once the IDE
// was started for this user), otherwise HKLM (32-bit view = WOW6432Node,
// matching the 32-bit IDE). bin\bds.exe must really exist - a leftover
// registry key after uninstalling Delphi does not count.
function IsDelphi12Installed: Boolean;
var
  RootDir: string;
begin
  Result := False;
  if not RegQueryStringValue(HKEY_CURRENT_USER, BDS23_KEY, 'RootDir', RootDir) then
    if not RegQueryStringValue(HKEY_LOCAL_MACHINE, BDS23_KEY, 'RootDir', RootDir) then
      Exit;
  Result := FileExists(AddBackslash(RootDir) + 'bin\bds.exe');
end;

// Full path of the installed BPL = value name of our own registration.
function OwnBplPath: string;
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
  if not IsDelphi12Installed then
  begin
    ReportError(CustomMessage('NoDelphi12'), WizardSilent);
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

// Silent counterpart of PrepareToInstall: False ends setup without a dialog.
function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpReady) and WizardSilent and IsDelphiIdeRunning then
  begin
    ReportError(CustomMessage('IdeRunning'), True);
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

// "Ready to Install" page: supported version and registration note before
// the standard information (destination folder).
function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo,
  MemoTypeInfo, MemoComponentsInfo, MemoGroupInfo,
  MemoTasksInfo: String): String;
begin
  Result := CustomMessage('ReadyHead') + NewLine + NewLine
          + CustomMessage('ReadyReg') + NewLine;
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

procedure CurStepChanged(CurStep: TSetupStep);
var
  OwnPath: string;
  Removed: TStringList;
begin
  if CurStep <> ssPostInstall then
    Exit;

  // Files and our own Known Packages value have been written by now.
  OwnPath := OwnBplPath;

  // Coexistence check: other BuildLens.bpl / BuildLogStats.bpl entries.
  // Not silent - it is the user's own registration that disappears.
  Removed := TStringList.Create;
  try
    RemoveConflictingEntries(KNOWN_PACKAGES_23, OwnPath, Removed);
    if Removed.Count > 0 then
      ReportInfo(FmtMessage(CustomMessage('OtherRegRemoved'), [Removed.Text]));
  finally
    Removed.Free;
  end;

  // Disabled Packages cleanup: if the package was disabled earlier (e.g. via
  // "Can't load package -> No"), the entry would silently block the fresh
  // installation. Stale entries of the conflicting packages go too.
  RegDeleteValue(HKEY_CURRENT_USER, DISABLED_PACKAGES_23, OwnPath);
  RemoveConflictingEntries(DISABLED_PACKAGES_23, OwnPath, nil);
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
var
  OwnPath: string;
begin
  // usUninstall fires BEFORE the files are deleted: registry first. Only our
  // own registration is removed (uninsdeletevalue does the same; this also
  // covers the Disabled Packages entry).
  if CurUninstallStep = usUninstall then
  begin
    OwnPath := OwnBplPath;
    RegDeleteValue(HKEY_CURRENT_USER, KNOWN_PACKAGES_23, OwnPath);
    RegDeleteValue(HKEY_CURRENT_USER, DISABLED_PACKAGES_23, OwnPath);
  end;
end;
