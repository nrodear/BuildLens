# BuildLens

**Version 0.2.0**

A **Delphi IDE plugin** (Delphi 12 and Delphi 13, 32-bit and 64-bit IDE) that, after every build in
the IDE, automatically reads the build log from the message window and presents
it in a **dockable tool window** as clear statistics: errors, warnings, hints,
the most frequent message codes, deprecated symbols and the files with the most
messages.

In addition, after every build the plugin writes a **bridge to VS Code**
(`%TEMP%\DelphiBuildBridge`), so that a VS Code task can trigger an IDE build
and wait for the result.

![BuildLens overview: messages by kind, top message codes, deprecated symbols and files](docs/overview.png)

More screenshots: [Screenshots](#screenshots)

---

## How it works

The plugin is a design-time package (`requires designide`) and hooks into the
IDE via the **ToolsAPI**:

1. **Menu item** – adds the item **"BuildLens"** under *View* (*Ansicht* in the
   German IDE), which opens the dockable tool window.
2. **Reading the build log** (like reDelphix) – the ToolsAPI can only write
   messages, not read them; therefore:
   - `IOTACompileNotifier` – after `ProjectGroupCompileFinished` (or
     `ProjectCompileFinished` without a group) only a message is posted to a
     private helper window; reading happens as soon as the IDE is back in its
     message loop. *Clean* and background compiles are not read.
   - **1st choice – without the clipboard (RTTI):** the tree of the
     **Build** tab (*Erzeugen* in the German IDE; `MessageTreeViewN`, a
     `TVirtualDrawTree`) is read via RTTI – `GetFirst`/`GetNext` and the public
     IDE function `ZombieGetText(Node, Column)` return the same lines as
     *Copy*. No tab switching, no focus change, no clipboard – so it works
     even during F9.
   - **2nd choice – clipboard** (only if the RTTI is missing, e.g. after an
     IDE update): bring the tab to the front, *Select all* + *Copy* in its
     context menu (component names `EditSelectAll`/`EditCopyItem`, language
     independent); only text the IDE really wrote is accepted. Afterwards the
     clipboard (all formats, with markers against the Win+V history), active
     tab, selection, dock page and focus are restored. After a build this only
     runs if the IDE is in the foreground and nothing is being debugged
     (otherwise later) and the clipboard does not belong to another program
     with its own formats/large data; the *From IDE messages* button may
     always use the clipboard.
   - If something is missing (e.g. renamed after an IDE update), the plugin
     reports it **visibly**: status line in the tool window,
     `OutputDebugString` (prefix `BuildLens`) and once per IDE session a line
     in the *BuildLens* group of the message window.
   - **Fallback**: if reading fails, the newest `*.log`/`*.all` file from the
     directories of the project group is loaded – only one written after the
     start of the last build. If the tab was read but contains no compiler
     output, the result is empty instead of an old log.
   - Diagnostics: if `%TEMP%\DelphiBuildBridge\debug.on` exists, the plugin
     logs to `debug.log` next to it (`debug.nortti` forces the 2nd choice for
     testing); more under [Diagnostics](#diagnostics).
3. **Evaluation** – parses the `dcc32/dcc64` output (German and English IDE,
   msbuild logs) and creates the statistics report.
4. **Display** – if the tool window is open, it automatically shows log and
   statistics after every build, including fix suggestions for individual
   message codes.

---

## Source files

| Unit | Purpose |
|---|---|
| `BuildLens.dpk` | Package definition (output: `BuildLens.bpl`) |
| `BuildLensReg.pas` | Registration: menu item *View › BuildLens* |
| `BuildLensIDEWin.pas` | `INTACustomDockableForm` – dockable IDE tool window |
| `BuildLensCapture.pas` | Reads the build log from the message window (notifier, helper window, RTTI, clipboard as fallback) + VS Code bridge |
| `BuildLensParser.pas` | Parser for the compiler output + statistics report |
| `BuildLensHints.pas` | Fix suggestions for compiler codes (W…/H…/E…) |
| `BuildLensFrame.pas/.dfm` | UI (toolbar, tabs, lists), theme selection |
| `BuildLensTheme.pas` | Colour palette per theme and the self-drawn controls (buttons, check boxes, combo boxes and edits, lists with column headers, tab bar, labels) |

---

## Requirements

- One of the supported IDEs (ToolsAPI; uses e.g. `INTAServices270`):

  | IDE                          | BDS  | IDE executable    | Package          |
  |------------------------------|------|-------------------|------------------|
  | Delphi 12 Athens, 32-bit IDE | 23.0 | `bin\bds.exe`     | Win32 BPL        |
  | Delphi 13 Florence, 32-bit IDE | 37.0 | `bin\bds.exe`   | Win32 BPL        |
  | Delphi 13 Florence, 64-bit IDE | 37.0 | `bin64\bds.exe` | Win64 BPL        |

  Delphi 12 has no 64-bit IDE. Delphi 11 and older are not supported.
- Windows
- A running IDE for building — see [Build note](#build-note)

---

## Installation

### Setup (recommended)

1. Close all running Delphi IDEs (`bds.exe`).
2. Download `BuildLensSetup-0.2.0.exe` from the
   [GitHub releases](https://github.com/nrodear/BuildLens/releases) and run it.
   The setup installs for the current user only and needs no administrator
   rights. Wizard languages: English and German.
3. Choose the IDEs: the setup offers only the IDEs it finds on this computer
   (Delphi 12 32-bit, Delphi 13 32-bit, Delphi 13 64-bit) and preselects all
   of them.
4. Start Delphi. The item **BuildLens** appears under **View**.

What the setup does, per selected IDE:

| IDE               | Installed file (below `%LOCALAPPDATA%\Programs\BuildLens`) | Registration (`HKCU\Software\Embarcadero\BDS\...`) |
|-------------------|-------------------------------|---------------------------------|
| Delphi 12, 32-bit | `bpl\d12\BuildLens.bpl`       | `23.0\Known Packages`           |
| Delphi 13, 32-bit | `bpl\d13\BuildLens.bpl`       | `37.0\Known Packages`           |
| Delphi 13, 64-bit | `bpl\d13x64\BuildLens.bpl`    | `37.0\Known Packages x64`       |

- copies `README.md` and `LICENSE` to the installation folder,
- removes a `Disabled Packages` entry for the installed package, if present,
- removes any other registration of `BuildLens.bpl` in that IDE (for example
  one created by *Install* from source in the IDE) and of the old
  `BuildLogStats.bpl` - two registrations of the same package would break the
  IDE start,
- moves a 0.1.0 installation (`bpl\BuildLens.bpl`) to `bpl\d12`,
- removes IDEs that are not selected (any more) from an earlier installation.

Uninstall: **Settings › Apps › Installed apps › BuildLens** (or run
`unins000.exe` in the installation folder). This removes only the
registrations made by the setup.

A portable archive `BuildLens-0.2.0.zip` is also attached to each release. It
contains `d12\`, `d13\` and `d13x64\` (one `BuildLens.bpl` each), `README.md`
and `LICENSE`; register the BPL of your IDE manually via
**Component › Install Packages… › Add…** (in the 64-bit IDE, use the BPL from
`d13x64\`).

### Install from source

1. Open `BuildLens.dproj` in the RAD Studio IDE.
2. Select the platform that matches the IDE: **Win32** for the 32-bit IDE of
   Delphi 12 or 13, **Win64** for the 64-bit IDE of Delphi 13. (Building Win64
   in Delphi 12 stops with a clear message because Delphi 12 has no 64-bit
   design-time support.)
3. In the Project Manager, **right-click** `BuildLens.bpl` → **Install**.
4. The IDE loads the package and adds the item **BuildLens** under **View**.

Uninstall: **Tools › Options › IDE › Packages**, select `BuildLens IDE plugin`
and remove it.

Do not combine both ways: uninstall the source build before running the setup,
or let the setup replace its registration.

**Migrating from the old name:** up to version 0.0.1 the plugin was called
*BuildLogStats*. Before installing `BuildLens.bpl`, uninstall the old package
`BuildLogStats.bpl` (otherwise both readers run in parallel; the setup does
this automatically). The *Recent* list is taken over from
`%APPDATA%\BuildLogStats\recent.ini` on the first start.

---

## Usage

Open the window via **View › BuildLens** (dockable, freely placeable).
The window's UI is English (buttons, tabs, charts, report, fix suggestions,
status line); logs from both the German and the English IDE are read.

**Toolbar**

| Button (from left) | Function |
|---|---|
| From IDE messages | read the *Build* tab (*Erzeugen* in the German IDE) of the message window now (fallback: newest log file) |
| Open log... | choose a log file manually |
| Recent ▼ | popup with the recently opened files |
| Clear | reset the view |
| Theme: … | shows the current theme; every click advances: **System** (default, like the IDE theme) → **Dark** → **Light** → **System**. The last choice is stored in `%APPDATA%\BuildLens\settings.ini` (`[Appearance] Theme=…`). Every theme colours the whole window – see [Theming](#theming) |

You build as usual in the IDE (Project › Build/Compile, Shift+F9 …); the window
then updates itself. The status line (red, left) says why only the fallback
applied, if it did; the counts are on the right. The name of the loaded log is
shown on the right of the tab bar.

**Tabs**

| Tab | Content |
|---|---|
| Overview | five bar charts (scale with the window; docked wide 3 + 2 side by side, otherwise 2 + 2 + 1): *Messages by kind* (Errors red, Warnings yellow, Hints green), *Top 10 message codes*, *Top 10 files (messages)* (all messages), *Top 10 files with errors*, *Top 10 deprecated symbols (W1000/W1006)*; colours for both light and dark themes. If the height is not sufficient, a chart shows only the first entries (the right side of the title then says e.g. "6 of 10"). Every row is clickable (see [Filtering](#filtering)) |
| Code | messages with a combinable filter (kind, code, file, text); shows the match list, the raw line and – if all matches have the same code – the fix suggestion. Clicking its header (▾/▸ *Fix suggestion for …*) collapses or expands it; expanded, it takes at most a third of the space it shares with the match list (2 to 6 lines, longer text scrolls) |
| Statistics | formatted report (project, configuration, build time, counts, top lists) |
| Error codes | list of all codes with type, count and description (columns *Code*, *Type*, *Count*, *Description*); double-click filters by the code in the *Code* tab |
| Raw log | the unmodified log |

After a build or *Open log* the window shows the *Overview*; the filter is then
set to "all messages".

### Screenshots

| | |
|---|---|
| **Overview** – clickable bar charts<br>![Overview tab](docs/overview.png) | **Code** – combinable filters and fuzzy text search<br>![Code tab](docs/code.png) |
| **Statistics** – formatted report<br>![Statistics tab](docs/statistics.png) | **Error codes** – all codes with count and description<br>![Error codes tab](docs/error-codes.png) |
| **Raw log** – the unmodified build log<br>![Raw log tab](docs/raw-log.png) | |

The messages in the screenshots come from a German IDE; BuildLens shows them as
the compiler wrote them.

### Filtering

| Where | Action | Effect |
|---|---|---|
| Overview | click on Errors / Warnings / Hints | *Code* tab, only this kind |
| Overview | click on a message code | *Code* tab, only this code |
| Overview | click on a file | *Code* tab, only messages of this file |
| Overview | click on a file under *Top 10 files with errors* | *Code* tab, only the errors of this file |
| Overview | click on a deprecated symbol | *Code* tab, warnings that name the symbol |
| Overview | **Ctrl**+click | add to the current filter: a kind as another kind (OR), otherwise as another condition (AND) |
| Error codes | double-click (Ctrl: add) | like clicking a message code |
| Code, match list | right-click › *Only file …* / *Only code …* / *Only …* (kind, e.g. *Only warnings*) | narrow the current filter further |
| Code, match list | double-click or right-click › *Open in editor* | open the file, jump to the line |

In the *Code* tab itself: **Code** and **File** (a selection filters
immediately, typed text with Enter or *Filter*; "(all)" = no filter; masks with
`*` and `?`, e.g. `W10*`, `u*.pas`), **Text** (fuzzy search, see below), check
boxes **Errors / Warnings / Hints**. All parts apply together.

**Text** searches the columns code, file name, line and message,
case-insensitively. Several words (separated by spaces) must all match, e.g.
`printer 353`. A word matches

- as a substring anywhere (`W10`, `353`, `deprecated`),
- as an abbreviation whose characters appear close together in order within a
  word (`umf` → `uMainForm`, `invprt` → `uInvoicePrinter`),
- from 4 characters on also with one typo (one character wrong, extra,
  missing, or two adjacent characters swapped), in the whole word or at the
  start of a word (`depreacted` → `deprecated`, `Rollbak` → `Rollback`).

The compiler messages themselves are searched as the IDE wrote them – in German
for the German IDE (e.g. `veraltet` instead of `deprecated`).

**Undo** restores the previous filter (up to 50 steps), **Clear filter** shows
all messages again. The sort order of the match list (click on the column
headers) is kept when the filter changes.

The recently opened files are stored in `%APPDATA%\BuildLens\recent.ini`, the
chosen theme and the state of the fix suggestion in
`%APPDATA%\BuildLens\settings.ini`:

```ini
[Appearance]
Theme=System
HintCollapsed=0
```

`Theme` is `System`, `Dark` or `Light`; `HintCollapsed` is `0` or `1`. Without
the file the window starts with *System*. Migration: settings written by older
versions (section `[Darstellung]` with `Design=System|Hell|Dunkel`) are still
read once; the old section is removed the next time the settings are saved.

### Theming

BuildLens draws its UI itself so that all parts match: buttons (flat, with
highlight under the mouse; the main action in the accent colour), tab bar
(active tab with an accent underline), check boxes, combo boxes and edits,
lists (column headers with sort arrow, alternately tinted rows, message kind as
a coloured badge), bars, status line and the cards of the overview. The IDE
style is switched off for these parts.

The shapes follow the IDE: everything is square – right angles, one-point
borders, flat surfaces, no rounded corners. The colours are pale (pastel):
accent, bars, badges, selection and the fix suggestion are only tinted;
legibility comes from the text (dark on light, light on dark backgrounds).

| Theme (*Theme* button) | Colours |
|---|---|
| System | derived from the IDE theme (window, surface and text colour of the IDE); follows a change of the IDE theme immediately |
| Dark | fixed dark palette, independent of the IDE |
| Light | fixed light palette, independent of the IDE |

In every theme text has a contrast of at least 4.5 : 1 to its background. The
bars of the overview are deliberately paler; their number is shown next to them
in the text colour.

Not drawn by BuildLens (colours from Windows or the IDE): the menus (*Recent*,
right-click in the match list), the file dialog, tooltips, title and frame of
the tool window, the selection in the dropped-down combo list and selected text
in edits (system colour; without focus nothing is selected there). The scroll
bars remain the Windows ones; they are only switched between light and dark
(dark from Windows 10 1809 on).

---

## Supported log formats

Examples as written by the German IDE, the English IDE and msbuild:

```
[dcc64 Warnung] unit1.pas(42): W1000 Symbol '...' ist veraltet
[dcc64 Hinweis] unit1.pas(42): H2443 Inline-Funktion ...
[dcc64 Fehler]  unit1.pas(42): E2003 Undeklarierter Bezeichner
[dcc32 Schwerwiegender Fehler] F1026 Datei nicht gefunden: '...'
[dcc32 Warning] unit1.pas(42): W1035 Return value of function ...   (English IDE)
D:\p\unit1.pas(42,3): warning W1000: Text [D:\p\x.dproj]            (msbuild)
Erzeugen von rhd.dproj (Debug, Win64)    / Building ... / Compilieren von ... / Compiling ...
Verstrichene Zeit: 00:00:00.7            / Elapsed time: ...
Vergangene Zeit 00:00:17.43              (msbuild)
Fehlgeschlagen / Failed
605 Warnung(en) / 605 Warning(s)
0 Fehler / 0 Error(s)
```

The kind (error/warning/hint) comes from the letter of the number (E/F, W, H),
not from the word before it. A project group yields several projects; their
times are added up.

---

## VS Code bridge

After every build the plugin writes to `%TEMP%\DelphiBuildBridge`:

| File | Content |
|---|---|
| `build.log` | the text read from the Build tab (or the fallback file; empty for Clean/background compile) |
| `build.status` | `SUCCEEDED` / `FAILED` / `BACKGROUND` + timestamp |

`build.status` is written **last** — its appearance signals "build done" to the
VS Code task. The bridge is deliberately fault-tolerant and never disturbs the
build.

---

## Diagnostics

Switches are files in `%TEMP%\DelphiBuildBridge` (their content does not
matter). `debug.on` and `debug.nortti` take effect immediately, `debug.showwin`
is read when the window opens.

| File | Effect |
|---|---|
| `debug.on` | log to `debug.log` in the same directory (among other things every application of a theme with its base colours) |
| `debug.nortti` | forces the 2nd choice when reading the message window |
| `debug.showwin` | remote control for UI tests: the window reads `debug.cmd` every 300 ms and deletes the file after executing it |

`debug.cmd` contains one command `name=value` per line:

| Command | Effect |
|---|---|
| `theme=System\|Dark\|Light` | switch the theme without saving it (the former names `Hell`/`Dunkel` are also accepted) |
| `click=<name>` | click a button as with the mouse (e.g. `btnTheme`: next theme, which is saved) |
| `tab=0..4` | select a tab (0 = *Overview*, 1 = *Code*, 2 = *Statistics*, 3 = *Error codes*, 4 = *Raw log*) |
| `load=<file>` | load a log file |
| `code=<code>` | *Code* tab, filtered by the code (empty: all) |
| `select=<n>` | select row n of the match list |
| `hot=<name>` / `cold=<name>` | mouse over the component / away again (e.g. `btnFilter`) |
| `drop=<name>` | drop down a combo box (e.g. `cmbCode`) |
| `hint=0\|1` | expand or collapse the fix suggestion without saving it |
| `sysbase=<window>,<surface>,<text>` | set the base colours for *System* as `RRGGBB` to emulate another IDE theme; empty: the IDE's again |

Without `debug.showwin` no timer runs and `debug.cmd` is not read.

---

## Build note

Depending on the Delphi edition (Starter/Community), the command-line compilers
`dcc32`/`msbuild` are license-locked. The package can then **only be built and
installed via the running IDE** (right-click › Install). For the same reason the
plugin itself never starts a build (the former MSBuild button has been removed)
– it only reads what the IDE writes to the message window while building.

The same `BuildLens.dproj` builds all three packages with 0 errors, 0 warnings
and 0 hints: Delphi 12 Win32 (output `Studio\23.0\Bpl`), Delphi 13 Win32
(`Studio\37.0\Bpl`) and Delphi 13 Win64 (`Studio\37.0\Bpl\Win64`; built in the
32-bit IDE of Delphi 13 with the platform switched to Win64).

---

## Project structure

```
BuildLens/
├─ BuildLens.dpk        Package
├─ BuildLens.dproj      Project file
├─ BuildLens.res        Version resource
├─ BuildLens*.pas / .dfm     Sources
├─ docs/                     Screenshots used in this README
├─ installer/
│  ├─ BuildLensSetup.iss     Inno Setup script
│  └─ README_Installer.md    How to build the setup
├─ .gitignore / .gitattributes
├─ LICENSE              MIT License
└─ README.md
```

---

## License

BuildLens is released under the [MIT License](LICENSE).
Copyright (c) 2026 Nicolas Gerlach.
