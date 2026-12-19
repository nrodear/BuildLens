# BuildLens installer - build instructions

The setup is an [Inno Setup 6](https://jrsoftware.org/isinfo.php) script:
`installer\BuildLensSetup.iss`. It installs the design-time package
`BuildLens.bpl` per user and without administrator rights, for each selected
IDE ("rail"):

| Component | IDE                             | BDS  | IDE executable  | Folder (`{app}\...`) | Registry (`HKCU\Software\Embarcadero\BDS\...`) |
|-----------|---------------------------------|------|-----------------|----------------------|-----------------------------|
| `d12`     | Delphi 12 Athens, 32-bit IDE    | 23.0 | `bin\bds.exe`   | `bpl\d12`            | `23.0\Known Packages`       |
| `d13`     | Delphi 13 Florence, 32-bit IDE  | 37.0 | `bin\bds.exe`   | `bpl\d13`            | `37.0\Known Packages`       |
| `d13x64`  | Delphi 13 Florence, 64-bit IDE  | 37.0 | `bin64\bds.exe` | `bpl\d13x64`         | `37.0\Known Packages x64`   |

Not supported: Delphi 12 64-bit IDE (does not exist - Delphi 12 has no
`bin64\bds.exe` and no `designide` for Win64), Delphi 11 and older.

## 1. Build the BPLs in the IDE

The command-line compilers (`dcc32`/`msbuild`) are license-locked in the
Starter/Community editions, so the packages are built in the IDE. All three
come from the same `BuildLens.dproj` (platforms Win32 and Win64):

| Rail     | IDE used to build      | Config / platform | Output                                                          |
|----------|------------------------|-------------------|-----------------------------------------------------------------|
| `d12`    | Delphi 12              | Release / Win32   | `C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl\BuildLens.bpl`       |
| `d13`    | Delphi 13 (32-bit IDE) | Release / Win32   | `C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\BuildLens.bpl`       |
| `d13x64` | Delphi 13 (32-bit IDE) | Release / Win64   | `C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\Win64\BuildLens.bpl` |

1. Open `BuildLens.dproj`, select the configuration **Release** and the
   platform.
2. Project Manager: right-click `BuildLens.bpl` -> **Build**.
   Target: 0 errors, 0 warnings, 0 hints.
3. Check the file version of each BPL (Explorer -> Properties -> Details); it
   must match the release version.

Building Win64 in Delphi 12 stops on purpose with
`F1054 Win64 needs Delphi 13 or later` (a `{$MESSAGE FATAL}` guard in
`BuildLens.dpk`); without it the compiler would only report that the package
`designide` was not found.

Delphi 13 saves the `.dproj` with `ProjectVersion` 20.3; Delphi 12 opens and
builds it unchanged.

### Before a release - version checklist

The version is kept in these places; all must match:

- `README.md` (header line **Version x.y.z**)
- `BuildLens.dproj`: `VerInfo_Keys` (`FileVersion`, `ProductVersion`) and
  `VerInfo_MajorVer` / `VerInfo_MinorVer` / `VerInfo_Release`, in every
  `Base_Win*` property group (Win32, Win64, Win64x). After editing the
  `.dproj` on disk, close and reopen the project in the IDE, otherwise the IDE
  keeps (and later writes back) its old copy.
- `installer\BuildLensSetup.iss`: `#define BLVersion`

## 2. Compile the setup

```bat
cd installer
"C:\Program Files (x86)\Inno Setup 6\ISCC.exe" BuildLensSetup.iss
```

Result: `installer\Output\BuildLensSetup-<version>.exe`
(`installer\Output\` is ignored by git).

Overridable defines (`/D`):

| Define                 | Default                                                        |
|------------------------|----------------------------------------------------------------|
| `BLVersion`            | `0.2.0`                                                        |
| `BLBplSourceDirD12`    | `C:\Users\Public\Documents\Embarcadero\Studio\23.0\Bpl`        |
| `BLBplSourceDirD13`    | `C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl`        |
| `BLBplSourceDirD13X64` | `C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\Win64`  |
| `BLRepoRoot`           | `..\` (README.md and LICENSE are taken from there)             |
| `BLDonateUrl`          | `https://paypal.me/nrodear` (empty = no donate button)         |

Example: `ISCC.exe /DBLVersion=0.2.1 BuildLensSetup.iss`

### Portable archive

Each release also carries `BuildLens-<version>.zip` with one folder per rail
(`d12\`, `d13\`, `d13x64\`, each with `BuildLens.bpl`) plus `README.md` and
`LICENSE`. Windows PowerShell's `Compress-Archive` writes backslashes into
the entry names, which some unzip tools do not treat as folders, so the
archive is written with .NET directly (run in the repository root):

```powershell
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$v   = '0.2.0'
$pub = 'C:\Users\Public\Documents\Embarcadero\Studio'
$zip = "$PWD\installer\Output\BuildLens-$v.zip"
Remove-Item $zip -ErrorAction SilentlyContinue
$a = [IO.Compression.ZipFile]::Open($zip, 'Create')
$entries = [ordered]@{
  'd12/BuildLens.bpl'    = "$pub\23.0\Bpl\BuildLens.bpl"
  'd13/BuildLens.bpl'    = "$pub\37.0\Bpl\BuildLens.bpl"
  'd13x64/BuildLens.bpl' = "$pub\37.0\Bpl\Win64\BuildLens.bpl"
  'README.md'            = "$PWD\README.md"
  'LICENSE'              = "$PWD\LICENSE"
}
foreach ($e in $entries.Keys) {
  [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($a, $entries[$e], $e, 'Optimal')
}
$a.Dispose()
```

## 3. What the setup does

- **Checks**: at least one supported IDE must be installed (`RootDir` of the
  BDS version in HKCU or HKLM, and the IDE executable must exist:
  `bin\bds.exe` for the 32-bit IDEs, `bin64\bds.exe` for the Delphi 13 64-bit
  IDE). No Delphi IDE may be running (window class `TAppBuilder`, used by the
  32-bit and the 64-bit IDE) - checked at start, again right before
  installing, and at the start of the uninstaller.
- **Components**: one per rail (see the table above). Only the IDEs found on
  the computer are offered, all of them preselected. Setup does not continue
  without at least one selection.
- **Files**: `BuildLens.bpl` of each selected rail -> `{app}\bpl\<rail>`, plus
  `README.md` and `LICENSE` -> `{app}`. Default `{app}` =
  `%LOCALAPPDATA%\Programs\BuildLens`.
- **Registration**: value name = full BPL path, value data =
  `BuildLens IDE plugin` (never empty - an empty description keeps the package
  from loading), in the key of the rail (`Known Packages` for the 32-bit IDEs,
  `Known Packages x64` for the 64-bit IDE).
- **Coexistence** (selected rails only): every other entry in the rail's key
  whose file name is `BuildLens.bpl` (any path, e.g. the IDE's own *Install*
  from source into `...\Studio\<ver>\Bpl`) and every `BuildLogStats.bpl`
  entry is removed. Two registrations of the same package would make the IDE
  fail at startup. The user gets a short message listing the removed entries;
  each removal is also written to the setup log. The BPL files themselves are
  not deleted. Keys of rails that are not selected are left alone.
- **Disabled Packages** (`Disabled Packages` / `Disabled Packages x64`):
  removes the entry for the installed BPL (left behind when the package was
  once disabled via "Can't load package -> No") and stale entries of the
  conflicting packages.
- **Migration from 0.1.0**: the old layout `{app}\bpl\BuildLens.bpl`
  (Delphi 12 only) is removed - its `Known Packages` / `Disabled Packages`
  value first, then the file. The `d12` rail replaces it.
- **Deselected rails**: a rail that is not selected is removed if an earlier
  run installed it (registration, file, folder).
- **Uninstall**: removes only its own `Known Packages` / `Disabled Packages`
  values of all rails and of the 0.1.0 path (registry before files), then the
  files.
- **Wizard**: English and German (language dialog is always shown), MIT
  license page, community buttons *PayPal Donate* and *Star on GitHub* (they
  only open the default browser; the setup itself opens no network
  connection).

## 4. Test checklist

Run with all Delphi IDEs closed:

1. Fresh install with all components -> each rail's key holds exactly one
   `BuildLens.bpl` value pointing to `{app}\bpl\<rail>`; start each IDE
   (Delphi 12, Delphi 13 32-bit, Delphi 13 64-bit) -> **View › BuildLens** is
   present and the BPL is loaded from the installed path; no entry was moved
   to `Disabled Packages`.
2. Install over 0.1.0 -> `{app}\bpl\BuildLens.bpl` and its registration are
   gone, `{app}\bpl\d12\BuildLens.bpl` is registered.
3. Install while a source build is registered (`...\Studio\<ver>\Bpl\BuildLens.bpl`)
   -> message lists the removed entry, IDE starts without a duplicate-package
   error.
4. Run setup again and deselect a rail -> its registration, file and folder
   are removed.
5. Start setup while an IDE (32-bit or 64-bit) is running -> setup refuses
   with the "IDE running" message.
6. Uninstall -> all `BuildLens.bpl` entries of the setup gone, `{app}`
   removed, IDEs start cleanly.
7. Silent run:
   `BuildLensSetup-0.2.0.exe /VERYSILENT /SUPPRESSMSGBOXES /COMPONENTS="d12,d13,d13x64" /LOG=setup.log`
   -> no dialogs, log contains the removed registrations.
