# BuildLens installer - build instructions

The setup is an [Inno Setup 6](https://jrsoftware.org/isinfo.php) script:
`installer\BuildLensSetup.iss`. It installs one design-time package,
`BuildLens.bpl`, for **Delphi 12 (BDS 23.0, 32-bit IDE)**, per user and without
administrator rights.

## 1. Build the BPL in the IDE

The command-line compilers (`dcc32`/`msbuild`) are license-locked in the
Starter/Community editions, so the package is built in the IDE:

1. Open `BuildLens.dproj` in RAD Studio 12.
2. Select the configuration **Release**, platform **Win32**.
3. Project Manager: right-click `BuildLens.bpl` → **Build** (or **Compile**).
   Target: 0 errors, 0 warnings, 0 hints.
4. Output: `C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl\BuildLens.bpl`.
   Check the file version (Explorer → Properties → Details); it must match the
   release version.

### Before a release - version checklist

The version is kept in these places; all must match:

- `README.md` (header line **Version x.y.z**)
- `BuildLens.dproj`: `VerInfo_Keys` (`FileVersion`, `ProductVersion`) and
  `VerInfo_MajorVer` / `VerInfo_MinorVer` / `VerInfo_Release`, in every
  `Base_Win*` property group. After editing the `.dproj` on disk, close and
  reopen the project in the IDE, otherwise the IDE keeps (and later writes
  back) its old copy.
- `installer\BuildLensSetup.iss`: `#define BLVersion`

## 2. Compile the setup

```bat
cd installer
"C:\Program Files (x86)\Inno Setup 6\ISCC.exe" BuildLensSetup.iss
```

Result: `installer\Output\BuildLensSetup-<version>.exe`
(`installer\Output\` is ignored by git).

Overridable defines (`/D`):

| Define           | Default                                                   |
|------------------|-----------------------------------------------------------|
| `BLVersion`      | `0.1.0`                                                   |
| `BLBplSourceDir` | `C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl`   |
| `BLRepoRoot`     | `..\` (README.md and LICENSE are taken from there)         |
| `BLDonateUrl`    | `https://paypal.me/nrodear` (empty = no donate button)    |

Example: `ISCC.exe /DBLVersion=0.1.1 BuildLensSetup.iss`

### Portable archive

Each release also carries `BuildLens-<version>-Win32.zip` with
`BuildLens.bpl`, `README.md` and `LICENSE`, e.g.:

```powershell
Compress-Archive -Force -DestinationPath installer\Output\BuildLens-0.1.0-Win32.zip `
  -Path C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl\BuildLens.bpl, README.md, LICENSE
```

## 3. What the setup does

- **Checks**: Delphi 12 must be installed (`RootDir` of BDS 23.0 in HKCU or
  HKLM, and `bin\bds.exe` must exist). No Delphi IDE may be running (window
  class `TAppBuilder`) - checked at start, again right before installing, and
  at the start of the uninstaller.
- **Files**: `BuildLens.bpl` → `{app}\bpl`, plus `README.md` and `LICENSE`
  → `{app}`. Default `{app}` = `%LOCALAPPDATA%\Programs\BuildLens`.
- **Registration**: `HKCU\Software\Embarcadero\BDS\23.0\Known Packages`,
  value name = full BPL path, value data = `BuildLens IDE plugin`
  (never empty - an empty description keeps the package from loading).
- **Coexistence**: every other `Known Packages` entry whose file name is
  `BuildLens.bpl` (any path, e.g. the IDE's own *Install* from source into
  `...\Studio\23.0\Bpl`) and every `BuildLogStats.bpl` entry is removed. Two
  registrations of the same package would make the IDE fail at startup. The
  user gets a short message listing the removed entries; each removal is also
  written to the setup log. The BPL files themselves are not deleted.
- **Disabled Packages**: removes the entry for the installed BPL (left behind
  when the package was once disabled via "Can't load package → No") and stale
  entries of the conflicting packages.
- **Uninstall**: removes only its own `Known Packages` / `Disabled Packages`
  value (registry before files), then the files.
- **Wizard**: English and German (language dialog is always shown), MIT
  license page, community buttons *PayPal Donate* and *Star on GitHub* (they
  only open the default browser; the setup itself opens no network
  connection).

## 4. Test checklist

Run with all Delphi IDEs closed:

1. Fresh install → start Delphi 12 → **View › BuildLens** is present,
   **Component › Install Packages** lists `BuildLens IDE plugin` from
   `%LOCALAPPDATA%\Programs\BuildLens\bpl`.
2. Install while a source build is registered (`...\Studio\23.0\Bpl\BuildLens.bpl`)
   → message lists the removed entry, IDE starts without a duplicate-package error.
3. Start setup while the IDE is running → setup refuses with the
   "IDE running" message.
4. Uninstall → `Known Packages` entry gone, `{app}` removed, IDE starts cleanly.
5. Silent run: `BuildLensSetup-0.1.0.exe /VERYSILENT /LOG=setup.log` → no
   dialogs, log contains the removed registrations.
