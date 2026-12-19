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
     *Aus IDE-Meldungen* darf die Ablage immer benutzen.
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
     2. Wahl).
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
| `BuildLensFrame.pas/.dfm` | UI (Toolbar, Tabs, Listen) |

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

Deinstallieren: **Tools › Optionen › IDE › Packages**, `BuildLens IDE-Plugin`
auswählen und entfernen.

**Umstieg vom alten Namen:** Das Plugin hieß bis Version 0.0.1 *BuildLogStats*.
Vor dem Installieren von `BuildLens.bpl` das alte Package `BuildLogStats.bpl`
deinstallieren (sonst laufen beide Leser parallel). Die Liste „Zuletzt geöffnet"
wird beim ersten Start aus `%APPDATA%\BuildLogStats\recent.ini` übernommen.

---

## Bedienung

Fenster öffnen über **Ansicht › BuildLens** (dockbar, frei platzierbar).

**Toolbar**

| Button (von links) | Funktion |
|---|---|
| Aus IDE-Meldungen | den Reiter *Erzeugen/Build* des Meldungsfensters jetzt lesen (Rückfall: jüngste Log-Datei) |
| Log öffnen… | Log-Datei manuell auswählen |
| Zuletzt geöffnet ▼ | Popup mit den zuletzt geöffneten Dateien |
| Leeren | Ansicht zurücksetzen |

Gebaut wird wie gewohnt in der IDE (Projekt › Erzeugen/Compilieren, Umschalt+F9 …);
das Fenster aktualisiert sich danach selbst. Die Statuszeile (rot, links) nennt,
warum ggf. nur der Rückfall griff; rechts stehen die Zählungen.

**Tabs**

| Tab | Inhalt |
|---|---|
| Übersicht | vier Balkendiagramme (2×2, skalieren mit dem Fenster): Meldungen nach Art (Fehler rot, Warnungen gelb, Hinweise grün), Top 10 Meldungscodes, Top 10 Dateien, Top 10 veraltete Symbole (W1000/W1006); Farben je für helles und dunkles IDE-Design. Jede Zeile ist anklickbar (siehe [Filtern](#filtern)) |
| Code | Meldungen mit kombinierbarem Filter (Art, Code, Datei, Text); zeigt Trefferliste, Rohzeile und – wenn alle Treffer denselben Code haben – den Behebungsvorschlag |
| Statistik | Aufbereiteter Report (Projekt, Konfiguration, Bauzeit, Zählungen, Top-Listen) |
| Fehlercodes | Liste aller Codes mit Typ, Anzahl und Beschreibung; Doppelklick filtert im Reiter *Code* nach dem Code |
| Rohlog | unverändertes Log |

Nach einem Build oder *Log öffnen* zeigt das Fenster die Übersicht; der Filter
steht dann auf „alle Meldungen“.

### Filtern

| Wo | Aktion | Wirkung |
|---|---|---|
| Übersicht | Klick auf Fehler / Warnungen / Hinweise | Reiter *Code*, nur diese Art |
| Übersicht | Klick auf einen Meldungscode | Reiter *Code*, nur dieser Code |
| Übersicht | Klick auf eine Datei | Reiter *Code*, nur Meldungen dieser Datei |
| Übersicht | Klick auf ein veraltetes Symbol | Reiter *Code*, Warnungen, die das Symbol nennen |
| Übersicht | **Strg**+Klick | zum aktuellen Filter hinzu: Art als weitere Art (ODER), sonst als weitere Bedingung (UND) |
| Fehlercodes | Doppelklick (Strg: hinzu) | wie Klick auf einen Meldungscode |
| Code, Trefferliste | Rechtsklick › *Nur Datei …* / *Nur Code …* / *Nur …* (Art) | den aktuellen Filter weiter einengen |
| Code, Trefferliste | Doppelklick oder Rechtsklick › *Im Editor öffnen* | Datei öffnen, zur Zeile springen |

Im Reiter *Code* selbst: **Code** und **Datei** (Auswahl filtert sofort,
Getipptes mit Enter oder *Filtern*; Masken mit `*` und `?`, z. B. `W10*`,
`u*.pas`), **Text** (Meldungstext enthält …), Häkchen **Fehler / Warnungen /
Hinweise**. Alle Teile gelten zusammen. **Rückgängig** stellt den vorigen
Filter wieder her (bis zu 50 Schritte), **Filter aufheben** zeigt wieder alle
Meldungen. Die Sortierung der Trefferliste (Klick auf die Spaltenköpfe) bleibt
beim Filterwechsel erhalten.

Die zuletzt geöffneten Dateien werden in
`%APPDATA%\BuildLens\recent.ini` gespeichert.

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
