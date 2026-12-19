# BuildLens

**Version 0.0.1**

Ein **Delphi-IDE-Plugin** (RAD Studio 12 / Delphi 12) das nach jedem Build in
der IDE automatisch das Build-Log aus dem Meldungsfenster liest und in einem **dockbaren Werkzeugfenster**
als übersichtliche Statistik aufbereitet: Fehler, Warnungen, Hinweise, häufigste
Meldungs-Codes, veraltete Symbole und die Dateien mit den meisten Meldungen.

Zusätzlich schreibt das Plugin nach jedem Build eine **Brücke nach VS Code**
(`%TEMP%\DelphiBuildBridge`), sodass ein VS-Code-Task einen IDE-Build auslösen
und auf das Ergebnis warten kann.

---

## Funktionsweise

Das Plugin ist ein Design-Time-Package (`requires designide`) und klinkt sich
über die **ToolsAPI** in die IDE ein:

1. **Menüeintrag** – fügt unter *Ansicht / View* den Punkt **„BuildLens"** ein,
   der das dockbare Toolfenster öffnet.
2. **Build-Log lesen** (wie reDelphix) – die ToolsAPI kann Meldungen nur
   schreiben, nicht lesen; deshalb:
   - `IOTACompileNotifier` – nach `ProjectGroupCompileFinished` (bzw.
     `ProjectCompileFinished` ohne Gruppe) wird nur eine Nachricht an ein eigenes
     Hilfsfenster gepostet; gelesen wird, sobald die IDE wieder in ihrer
     Nachrichtenschleife ist. *Clean* und Hintergrund-Compile werden nicht gelesen.
   - **1. Wahl – ohne Zwischenablage (RTTI):** der Baum des Reiters
     **Erzeugen/Build** (`MessageTreeViewN`, ein `TVirtualDrawTree`) wird über
     RTTI gelesen – `GetFirst`/`GetNext` und die öffentliche IDE-Funktion
     `ZombieGetText(Node, Column)` liefern dieselben Zeilen wie *Kopieren*.
     Kein Umschalten, kein Fokuswechsel, keine Ablage – darum auch während F9.
   - **2. Wahl – Zwischenablage** (nur wenn die RTTI fehlt, z. B. nach einem
     IDE-Update): Reiter nach vorn, im Lokalmenü *Alles markieren* + *Kopieren*
     (Komponentennamen `EditSelectAll`/`EditCopyItem`, sprachunabhängig);
     angenommen wird nur Text, den die IDE dabei wirklich geschrieben hat.
     Danach werden Zwischenablage (alle Formate, mit Markern gegen den
     Win+V-Verlauf), aktiver Reiter, Markierung, Andock-Seite und Fokus
     wiederhergestellt. Nach einem Build läuft das nur, wenn die IDE im
     Vordergrund ist und nichts debuggt (sonst später) und die Ablage keinem
     anderen Programm mit eigenen Formaten/großen Daten gehört; der Knopf
     *From IDE messages* darf die Ablage immer benutzen.
   - Fehlt etwas (z. B. nach einem IDE-Update umbenannt), meldet das Plugin es
     **sichtbar**: Statuszeile im Toolfenster, `OutputDebugString` (Präfix
     `BuildLens`) und einmal je IDE-Sitzung eine Zeile in der Gruppe
     *BuildLens* des Meldungsfensters.
   - **Rückfall**: scheitert das Lesen, wird die jüngste
     `*.log`/`*.all`-Datei aus den Verzeichnissen der Projektgruppe geladen –
     nur eine, die nach dem Start des letzten Builds geschrieben wurde. Wurde
     der Reiter gelesen, enthält aber keine Compiler-Ausgabe, gibt es ein
     leeres Ergebnis statt eines alten Logs.
   - Diagnose: liegt `%TEMP%\DelphiBuildBridge\debug.on`, protokolliert das
     Plugin nach `debug.log` daneben (`debug.nortti` erzwingt zum Testen die
     2. Wahl); mehr unter [Diagnose](#diagnose).
3. **Auswertung** – parst die `dcc32/dcc64`-Ausgabe (deutsche und englische IDE,
   msbuild-Logs) und erzeugt den Statistik-Report.
4. **Anzeige** – ist das Toolfenster offen, zeigt es nach jedem Build
   automatisch Log und Statistik, inkl. Behebungsvorschlägen zu einzelnen
   Meldungs-Codes.

---

## Quelldateien

| Unit | Aufgabe |
|---|---|
| `BuildLens.dpk` | Package-Definition (Ausgabe: `BuildLens.bpl`) |
| `BuildLensReg.pas` | Registrierung: Menüeintrag *Ansicht › BuildLens* |
| `BuildLensIDEWin.pas` | `INTACustomDockableForm` – dockbares IDE-Toolfenster |
| `BuildLensCapture.pas` | Build-Log aus dem Meldungsfenster lesen (Notifier, Hilfsfenster, RTTI, Zwischenablage als Rückfall) + VS-Code-Bridge |
| `BuildLensParser.pas` | Parser der Compiler-Ausgabe + Statistik-Report |
| `BuildLensHints.pas` | Behebungsvorschläge zu Compiler-Codes (W…/H…/E…) |
| `BuildLensFrame.pas/.dfm` | UI (Toolbar, Tabs, Listen), Wahl des Designs |
| `BuildLensTheme.pas` | Farbpalette je Design und die selbst gezeichneten Steuerelemente (Knöpfe, Häkchen, Auswahl- und Textfelder, Listen mit Spaltenköpfen, Reiterleiste, Beschriftungen) |

---

## Voraussetzungen

- RAD Studio 12 / Delphi 12 (ToolsAPI; nutzt u. a. `INTAServices270`)
- Windows
- Laufende IDE zum Bauen — siehe [Build-Hinweis](#build-hinweis)

---

## Installation

1. `BuildLens.dproj` in der RAD-Studio-IDE öffnen.
2. Im Projekt-Manager **Rechtsklick** auf `BuildLens.bpl` → **Installieren**.
3. Die IDE lädt das Package und fügt unter **Ansicht** den Eintrag
   **BuildLens** hinzu.

Deinstallieren: **Tools › Optionen › IDE › Packages**, `BuildLens IDE plugin`
auswählen und entfernen.

**Umstieg vom alten Namen:** Das Plugin hieß bis Version 0.0.1 *BuildLogStats*.
Vor dem Installieren von `BuildLens.bpl` das alte Package `BuildLogStats.bpl`
deinstallieren (sonst laufen beide Leser parallel). Die Liste *Recent*
wird beim ersten Start aus `%APPDATA%\BuildLogStats\recent.ini` übernommen.

---

## Bedienung

Fenster öffnen über **Ansicht › BuildLens** (dockbar, frei platzierbar).
Die Oberfläche des Fensters ist englisch (Knöpfe, Reiter, Diagramme, Report,
Behebungsvorschläge, Statuszeile); gelesen werden Logs der deutschen und der
englischen IDE.

**Toolbar**

| Button (von links) | Funktion |
|---|---|
| From IDE messages | den Reiter *Erzeugen/Build* des Meldungsfensters jetzt lesen (Rückfall: jüngste Log-Datei) |
| Open log... | Log-Datei manuell auswählen |
| Recent ▼ | Popup mit den zuletzt geöffneten Dateien |
| Clear | Ansicht zurücksetzen |
| Theme: … | zeigt das aktuelle Design; jeder Klick schaltet weiter: **System** (Standard, wie das IDE-Design) → **Dark** → **Light** → **System**. Die letzte Wahl steht in `%APPDATA%\BuildLens\settings.ini` (`[Darstellung] Design=…`). Jedes Design färbt das ganze Fenster – siehe [Design](#design) |

Gebaut wird wie gewohnt in der IDE (Projekt › Erzeugen/Compilieren, Umschalt+F9 …);
das Fenster aktualisiert sich danach selbst. Die Statuszeile (rot, links) nennt,
warum ggf. nur der Rückfall griff; rechts stehen die Zählungen. Der Name des
geladenen Logs steht rechts in der Reiterleiste.

**Tabs**

| Tab | Inhalt |
|---|---|
| Overview | fünf Balkendiagramme (skalieren mit dem Fenster; breit angedockt 3 + 2 nebeneinander, sonst 2 + 2 + 1): *Messages by kind* (Errors rot, Warnings gelb, Hints grün), *Top 10 message codes*, *Top 10 files (messages)* (alle Meldungen), *Top 10 files with errors*, *Top 10 deprecated symbols (W1000/W1006)*; Farben je für helles und dunkles Design. Reicht die Höhe nicht, zeigt ein Diagramm nur die ersten Einträge (rechts im Titel dann z. B. „6 of 10“). Jede Zeile ist anklickbar (siehe [Filtern](#filtern)) |
| Code | Meldungen mit kombinierbarem Filter (Art, Code, Datei, Text); zeigt Trefferliste, Rohzeile und – wenn alle Treffer denselben Code haben – den Behebungsvorschlag. Ein Klick auf dessen Kopfzeile (▾/▸ *Fix suggestion for …*) klappt ihn ein oder aus; ausgeklappt nimmt er höchstens ein Drittel des Platzes, den er sich mit der Trefferliste teilt (2 bis 6 Zeilen, längerer Text rollt) |
| Statistics | Aufbereiteter Report (Projekt, Konfiguration, Bauzeit, Zählungen, Top-Listen) |
| Error codes | Liste aller Codes mit Typ, Anzahl und Beschreibung (Spalten *Code*, *Type*, *Count*, *Description*); Doppelklick filtert im Reiter *Code* nach dem Code |
| Raw log | unverändertes Log |

Nach einem Build oder *Open log* zeigt das Fenster die Übersicht (*Overview*); der Filter
steht dann auf „alle Meldungen“.

### Filtern

| Wo | Aktion | Wirkung |
|---|---|---|
| Overview | Klick auf Errors / Warnings / Hints | Reiter *Code*, nur diese Art |
| Overview | Klick auf einen Meldungscode | Reiter *Code*, nur dieser Code |
| Overview | Klick auf eine Datei | Reiter *Code*, nur Meldungen dieser Datei |
| Overview | Klick auf eine Datei unter *Top 10 files with errors* | Reiter *Code*, nur die Fehler dieser Datei |
| Overview | Klick auf ein veraltetes Symbol | Reiter *Code*, Warnungen, die das Symbol nennen |
| Overview | **Strg**+Klick | zum aktuellen Filter hinzu: Art als weitere Art (ODER), sonst als weitere Bedingung (UND) |
| Error codes | Doppelklick (Strg: hinzu) | wie Klick auf einen Meldungscode |
| Code, Trefferliste | Rechtsklick › *Only file …* / *Only code …* / *Only …* (Art, z. B. *Only warnings*) | den aktuellen Filter weiter einengen |
| Code, Trefferliste | Doppelklick oder Rechtsklick › *Open in editor* | Datei öffnen, zur Zeile springen |

Im Reiter *Code* selbst: **Code** und **File** (Auswahl filtert sofort,
Getipptes mit Enter oder *Filter*; „(all)“ = kein Filter; Masken mit `*` und `?`, z. B. `W10*`,
`u*.pas`), **Text** (unscharfe Suche, siehe unten), Häkchen **Errors / Warnings /
Hints**. Alle Teile gelten zusammen.

**Text** sucht über die Spalten Code, Dateiname, Zeile und Meldung, ohne
Groß-/Kleinschreibung. Mehrere Wörter (durch Leerzeichen getrennt) müssen alle
treffen, z. B. `printer 353`. Ein Wort trifft

- als Teiltext irgendwo (`W10`, `353`, `veraltet`),
- als Kürzel, dessen Zeichen in einem Wort dicht hintereinander stehen
  (`umf` → `uMainForm`, `invprt` → `uInvoicePrinter`),
- ab 4 Zeichen auch mit einem Tippfehler (ein Zeichen falsch, zu viel, zu
  wenig oder zwei vertauscht), im ganzen Wort oder am Wortanfang
  (`veraltte` → `veraltet`, `Rollbak` → `Rollback`).

**Undo** stellt den vorigen
Filter wieder her (bis zu 50 Schritte), **Clear filter** zeigt wieder alle
Meldungen. Die Sortierung der Trefferliste (Klick auf die Spaltenköpfe) bleibt
beim Filterwechsel erhalten.

Die zuletzt geöffneten Dateien werden in
`%APPDATA%\BuildLens\recent.ini` gespeichert, das gewählte Design und der
Zustand des Behebungsvorschlags in `%APPDATA%\BuildLens\settings.ini`
(`[Darstellung]`: `Design=System|Dark|Light`, `HintCollapsed=0|1`; die
früheren Werte `Hell`/`Dunkel` werden weiter verstanden). Ohne Datei startet
das Fenster mit *System*.

### Design

BuildLens zeichnet seine Oberfläche selbst, damit alle Teile zusammenpassen:
Knöpfe (flach, mit Hervorhebung unter der Maus; die Hauptaktion in der
Akzentfarbe), Reiterleiste (aktiver Reiter mit Akzentstrich), Häkchen, Auswahl-
und Textfelder, Listen (Spaltenköpfe mit Sortierpfeil, abwechselnd getönte
Zeilen, Art der Meldung als farbige Marke), Leisten, Statuszeile und die Karten
der Übersicht. Der Stil der IDE wird für diese Teile abgeschaltet.

Die Form folgt der IDE: alles ist eckig – rechte Winkel, Rahmen von einem
Punkt, flache Flächen, keine abgerundeten Ecken. Die Farben sind blass
(Pastell): Akzent, Balken, Marken, Markierung und der Behebungsvorschlag sind
nur getönt; lesbar bleibt es über die Schrift (dunkel auf hellem, hell auf
dunklem Grund).

| Design (Knopf *Theme*) | Farben |
|---|---|
| System | aus dem IDE-Design abgeleitet (Fenster-, Flächen- und Schriftfarbe der IDE); folgt einem Wechsel des IDE-Designs sofort |
| Dark | feste dunkle Palette, unabhängig von der IDE |
| Light | feste helle Palette, unabhängig von der IDE |

Text hat in jedem Design mindestens den Kontrast 4,5 : 1 zum Untergrund. Die
Balken der Übersicht sind bewusst blasser; ihre Zahl steht in Textfarbe
daneben.

Nicht von BuildLens gezeichnet (Farben von Windows bzw. der IDE): die Menüs
(*Recent*, Rechtsklick in der Trefferliste), der Dateidialog,
Hinweisfähnchen, Titel und Rahmen des Toolfensters, die Markierung in der
aufgeklappten Auswahlliste und markierter Text in Eingabefeldern (Systemfarbe;
ohne Fokus ist dort nichts markiert). Die Rollbalken
bleiben die von Windows; sie werden nur zwischen hell und dunkel umgeschaltet
(dunkel ab Windows 10 1809).

---

## Unterstützte Log-Formate

```
[dcc64 Warnung] datei.pas(42): W1000 Symbol '...' ist veraltet
[dcc64 Hinweis] datei.pas(42): H2443 Inline-Funktion ...
[dcc64 Fehler]  datei.pas(42): E2003 Undeklarierter Bezeichner
[dcc32 Schwerwiegender Fehler] F1026 Datei nicht gefunden: '...'
[dcc32 Warning] datei.pas(42): W1035 Return value of function ...   (englische IDE)
D:\p\datei.pas(42,3): warning W1000: Text [D:\p\x.dproj]            (msbuild)
Erzeugen von rhd.dproj (Debug, Win64)    / Building ... / Compilieren von ... / Compiling ...
Verstrichene Zeit: 00:00:00.7            / Elapsed time: ...
Vergangene Zeit 00:00:17.43              (msbuild)
Fehlgeschlagen / Failed
605 Warnung(en) / 605 Warning(s)
0 Fehler / 0 Error(s)
```

Die Art (Fehler/Warnung/Hinweis) kommt aus dem Buchstaben der Nummer (E/F, W, H),
nicht aus dem Wort davor. Eine Projektgruppe liefert mehrere Projekte; deren
Zeiten werden addiert.

---

## VS-Code-Bridge

Nach jedem Build schreibt das Plugin in `%TEMP%\DelphiBuildBridge`:

| Datei | Inhalt |
|---|---|
| `build.log` | der gelesene Text des Build-Reiters (bzw. die Rückfall-Datei; bei Clean/Hintergrund-Compile leer) |
| `build.status` | `SUCCEEDED` / `FAILED` / `BACKGROUND` + Zeitstempel |

`build.status` wird **zuletzt** geschrieben — sein Erscheinen signalisiert dem
VS-Code-Task „Build fertig". Die Bridge ist bewusst fehlertolerant und stört den
Build niemals.

---

## Diagnose

Schalter sind Dateien in `%TEMP%\DelphiBuildBridge` (der Inhalt ist egal).
`debug.on` und `debug.nortti` wirken sofort, `debug.showwin` wird beim Öffnen
des Fensters gelesen.

| Datei | Wirkung |
|---|---|
| `debug.on` | Protokoll nach `debug.log` im selben Verzeichnis (u. a. jede Anwendung eines Designs mit den Grundfarben) |
| `debug.nortti` | erzwingt beim Lesen des Meldungsfensters die 2. Wahl |
| `debug.showwin` | Fernsteuerung für Tests der Oberfläche: das Fenster liest alle 300 ms `debug.cmd` und löscht die Datei nach dem Ausführen |

`debug.cmd` enthält je Zeile einen Befehl `name=wert`:

| Befehl | Wirkung |
|---|---|
| `theme=System\|Dark\|Light` | Design umschalten, ohne es zu speichern (auch die früheren Namen `Hell`/`Dunkel`) |
| `click=<Name>` | Knopf anklicken wie mit der Maus (z. B. `btnTheme`: nächstes Design, wird gespeichert) |
| `tab=0..4` | Reiter wählen (0 = *Overview*, 1 = *Code*, 2 = *Statistics*, 3 = *Error codes*, 4 = *Raw log*) |
| `load=<Datei>` | Log-Datei laden |
| `code=<Code>` | Reiter *Code*, nach dem Code gefiltert (leer: alle) |
| `select=<n>` | Zeile n der Trefferliste markieren |
| `hot=<Name>` / `cold=<Name>` | Maus über die Komponente / wieder weg (z. B. `btnFilter`) |
| `drop=<Name>` | Auswahlfeld aufklappen (z. B. `cmbCode`) |
| `hint=0\|1` | Behebungsvorschlag aus- bzw. einklappen, ohne es zu speichern |
| `sysbase=<Fenster>,<Fläche>,<Schrift>` | Grundfarben für *System* als `RRGGBB` vorgeben, um ein anderes IDE-Design nachzustellen; leer: wieder die der IDE |

Ohne `debug.showwin` läuft kein Zeitgeber, und `debug.cmd` wird nicht gelesen.

---

## Build-Hinweis

Je nach Delphi-Edition (Starter/Community) sind die Kommandozeilen-Compiler
`dcc32`/`msbuild` lizenzgesperrt. Das Package lässt sich dann **nur über die
laufende IDE** bauen und installieren (Rechtsklick › Installieren). Aus demselben
Grund startet das Plugin selbst keinen Build (der frühere MSBuild-Knopf ist
entfallen) – es liest nur, was die IDE beim Bauen ins Meldungsfenster schreibt.

---

## Projektstruktur

```
BuildLens/
├─ BuildLens.dpk        Package
├─ BuildLens.dproj      Projektdatei
├─ BuildLens.res        Versionsressource
├─ BuildLens*.pas / .dfm     Quellen
├─ .gitignore / .gitattributes
└─ README.md
```
