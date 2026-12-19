unit BuildLensTheme;

{
  Design von BuildLens.

  - TLensPalette: alle Farben eines Designs, abgeleitet aus drei
    Grundfarben (Fenster, Leiste, Schrift) - fest fuer Hell/Dunkel oder aus
    dem IDE-Design fuer "System".
  - Zeichenhilfen: Rundungen und Linien mit GDI+ (geglaettet), Text mit GDI.
  - Selbst gezeichnete Fassungen der Standard-Steuerelemente.
    BuildLensFrame leitet davon gleichnamige Klassen ab
    (TButton = class(TLensButton) usw.), damit das Formular (.dfm) die
    Standardnamen behaelt und im Designer der IDE oeffnet.

  Warum selbst zeichnen: die IDE faerbt die Steuerelemente eines Plugins
  ueber ihre Stil-Haken (Vcl.Controls.CustomStyleHandleMessage) nur zum
  Teil und nur in ihrem eigenen Design. csOverrideStylePaint nimmt ein
  Steuerelement aus diesen Haken heraus; danach zeichnet Windows - oder,
  wie hier, das Steuerelement selbst.

  Alle Einstiege aus der Nachrichtenschleife (Zeichnen, Maus) fangen ihre
  Ausnahmen - eine entwischte Ausnahme risse die IDE mit.
}

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, Winapi.UxTheme,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls;

const
  { privat: TLensListView stellt seine Zeilenhoehe nach }
  LM_FIXROWS = WM_APP + $1B7;

type
  { Rolle einer Meldungsfarbe (Balken, Marken). }
  TBarRole = (brError, brWarning, brHint, brNeutral);

  { Alle Farben eines Designs. }
  TLensPalette = record
    Dark:       Boolean;
    Window:     TColor;   { Listen, Textfelder, Uebersicht }
    WindowText: TColor;
    Panel:      TColor;   { Leisten, Statuszeile }
    PanelText:  TColor;
    Card:       TColor;   { Karten der Uebersicht, Spaltenkoepfe }
    Border:     TColor;   { Trennlinien, Rahmen }
    Muted:      TColor;   { Nebentext (>= 4.5:1 auf Window, Panel und Card) }
    Accent:     TColor;   { Akzent als Flaeche }
    AccentHot:  TColor;
    AccentDown: TColor;
    AccentText: TColor;   { Schrift auf der Akzentflaeche }
    AccentInk:  TColor;   { Akzent als Schrift auf Panel und Window (>= 4.5:1) }
    AccentLine: TColor;   { Akzent als Linie: Fokusrahmen, Reiterstrich, Auswahl }
    Face:       TColor;   { Knopfflaeche }
    Hover:      TColor;
    Pressed:    TColor;
    RowAlt:     TColor;   { jede zweite Listenzeile }
    RowHot:     TColor;   { Zeile unter der Maus }
    RowSel:     TColor;   { markierte Zeile }
    Info:       TColor;   { Behebungsvorschlag, Rohzeile }
    InfoText:   TColor;
    ErrorText:  TColor;   { Statuszeile }
    Role:       array[TBarRole] of TColor;
  end;
  PLensPalette = ^TLensPalette;

  { Farbe der Marke zu einem Zellentext (z. B. 'Fehler'); False = keine. }
  TLensBadgeEvent = function(const AText: string; out AColor: TColor): Boolean of object;

  { Flacher Knopf. Primary: gefuellt in der Akzentfarbe. }
  TLensButton = class(Vcl.StdCtrls.TButton)
  private
    FPalette: PLensPalette;
    FHot:     Boolean;
    FPrimary: Boolean;
    procedure SetPrimary(AValue: Boolean);
    procedure DrawButton(ACanvas: TCanvas; const ARect: TRect; AState: UINT);
    procedure CNDrawItem(var Message: TWMDrawItem); message CN_DRAWITEM;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMLButtonDblClk(var Message: TWMLButtonDblClk); message WM_LBUTTONDBLCLK;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure SetButtonStyle(ADefault: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Primary: Boolean read FPrimary write SetPrimary;
  end;

  { Haekchen mit eigenem Kaestchen. }
  TLensCheckBox = class(Vcl.StdCtrls.TCheckBox)
  private
    FPalette: PLensPalette;
    FHot:     Boolean;
    procedure DrawCheck(ACanvas: TCanvas; const ARect: TRect; AState: UINT);
    procedure CNDrawItem(var Message: TWMDrawItem); message CN_DRAWITEM;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMLButtonDblClk(var Message: TWMLButtonDblClk); message WM_LBUTTONDBLCLK;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { Auswahlfeld: Rahmen, Flaeche und Pfeil selbst gezeichnet. }
  TLensComboBox = class(Vcl.StdCtrls.TComboBox)
  private
    FPalette: PLensPalette;
    FHot:     Boolean;
    procedure PaintCombo(ADC: HDC);
    procedure ApplyNative;
    procedure ClearEditSel;
    procedure WMPaint(var Message: TWMPaint); message WM_PAINT;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateWnd; override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { Textfeld mit eigenem Rahmen (Akzent bei Fokus). }
  TLensEdit = class(Vcl.StdCtrls.TEdit)
  private
    FPalette: PLensPalette;
    FHot:     Boolean;
    procedure RedrawFrame;
    procedure WMNCPaint(var Message: TWMNCPaint); message WM_NCPAINT;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMEnter(var Message: TCMEnter); message CM_ENTER;
    procedure CMExit(var Message: TCMExit); message CM_EXIT;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { Beschriftung: Text immer in Font.Color. Die VCL zeichnet ihn sonst ueber
    den Stil der IDE in dessen Schriftfarbe (weiss im dunklen IDE-Design,
    auch auf hellem Grund). }
  TLensLabel = class(Vcl.StdCtrls.TLabel)
  protected
    procedure DoDrawText(var Rect: TRect; Flags: Longint); override;
  end;

  { Mehrzeiliges Textfeld; Rollbalken passend zum Design. }
  TLensMemo = class(Vcl.StdCtrls.TMemo)
  private
    FPalette: PLensPalette;
    procedure ApplyNative;
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { Liste (Bericht): Zeilen und Spaltenkoepfe selbst gezeichnet -
    abwechselnde Zeilenfarben, Markierung in der Akzentfarbe, Marke fuer
    die Meldungsart, Sortierpfeil im Kopf. }
  TLensListView = class(Vcl.ComCtrls.TListView)
  private
    FPalette:       PLensPalette;
    FRowImages:     TImageList;   { nur fuer die Zeilenhoehe }
    FHotItem:       Integer;
    FSortColumn:    Integer;
    FSortAscending: Boolean;
    FBadgeColumn:   Integer;
    FOnBadgeColor:  TLensBadgeEvent;
    FRowFixPosted:  Boolean;      { Nachricht zum Nachstellen der Zeilenhoehe unterwegs }
    FRowFixStep:    Integer;      { 0 nichts, 1 neu gemessen, 2 Fenster neu erzeugt }
    function  RowHeight: Integer;
    procedure UpdateRowHeight;
    procedure ApplyNative;
    procedure SetHotItem(AIndex: Integer);
    function  HeaderCustomDraw(ACD: PNMCustomDraw): LRESULT;
    procedure DrawHeaderItem(ADC: HDC; const ARect: TRect; AIndex: Integer; AState: UINT);
    procedure CNMeasureItem(var Message: TWMMeasureItem); message CN_MEASUREITEM;
    procedure LMFixRows(var Message: TMessage); message LM_FIXROWS;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMMouseMove(var Message: TWMMouseMove); message WM_MOUSEMOVE;
  protected
    procedure CreateWnd; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    procedure DrawItem(Item: TListItem; Rect: TRect; State: TOwnerDrawState); override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    { Sortierpfeil im Spaltenkopf; ASortColumn = -1: keiner. }
    procedure SetSortMark(ASortColumn: Integer; AAscending: Boolean);
    property BadgeColumn: Integer read FBadgeColumn write FBadgeColumn;
    property OnBadgeColor: TLensBadgeEvent read FOnBadgeColor write FOnBadgeColor;
  end;

  { Reiterfeld ohne eigene Reiterleiste (die zeichnet TLensTabBar) und
    ohne Rahmen: die Seiten fuellen die ganze Flaeche. }
  TLensPageControl = class(Vcl.ComCtrls.TPageControl)
  private
    FPalette: PLensPalette;
    procedure TCMAdjustRect(var Message: TMessage); message TCM_ADJUSTRECT;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMPaint(var Message: TWMPaint); message WM_PAINT;
    procedure CMDialogKey(var Message: TCMDialogKey); message CM_DIALOGKEY;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TLensTabSheet = class(Vcl.ComCtrls.TTabSheet)
  private
    FPalette: PLensPalette;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { Reiterleiste zu einem Reiterfeld: flach, aktiver Reiter mit
    Unterstrich in der Akzentfarbe. }
  TLensTabBar = class(TCustomControl)
  private
    FPalette: PLensPalette;
    FPages:   TPageControl;
    FHot:     Integer;
    FRects:   TArray<TRect>;
    FInfoText: string;
    procedure SetInfoText(const AValue: string);
    function  TabAt(X, Y: Integer): Integer;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Pages: TPageControl read FPages write FPages;
    { Nebentext rechts in der Leiste (z. B. Name des gezeigten Logs). }
    property InfoText: string read FInfoText write SetInfoText;
  end;

{ Farben }
function RelLuminance(AColor: TColor): Double;
function ContrastRatio(A, B: TColor): Double;
function BlendColor(A, B: TColor; AWeightB: Double): TColor;
function EnsureContrast(AColor, ABack, AToward: TColor; AMin: Double): TColor;

{ Paletten }
function MakePalette(AWindow, APanel, AText: TColor): TLensPalette;
function LightPalette: TLensPalette;
function DarkPalette: TLensPalette;

{ Gibt einem Steuerelement die Palette (nur die Klassen dieser Unit) und
  laesst es sich neu zeichnen. Nach jedem Designwechsel fuer alle
  Steuerelemente aufrufen; APalette muss so lange leben wie sie. }
procedure ApplyLensPalette(AControl: TControl; APalette: PLensPalette);

{ Zeichenhilfen }
procedure FillSolid(ADC: HDC; const ARect: TRect; AColor: TColor);
procedure FillBox(ADC: HDC; const ARect: TRect; AFill: TColor;
  ABorder: TColor = clNone);
procedure StrokeLines(ADC: HDC; const APoints: array of TPointF; AColor: TColor;
  AWidth: Single);
procedure LensText(ACanvas: TCanvas; const AText: string; ARect: TRect;
  AFlags: Cardinal);

implementation

uses
  Winapi.GDIPAPI, Winapi.GDIPOBJ,
  BuildLensCapture;

const
  BS_TYPE_MASK = $0000000F;
  ODS_NOFOCUSRECT = $0200;   { fehlt in Winapi.Windows }
  DARK_SCROLL_THEME = 'DarkMode_Explorer';

var
  GDefaultPalette: TLensPalette;

procedure LogError(const AWhere: string; E: Exception);
begin
  CaptureLog('theme ' + AWhere + ' ' + E.ClassName + ': ' + E.Message);
end;

function Scaled(AControl: TControl; AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, AControl.CurrentPPI, 96);
end;

{ --------------------------------------------------------------------------- }
{  Farben                                                                      }
{ --------------------------------------------------------------------------- }

function ChannelLum(AValue: Byte): Double;
var
  C: Double;
begin
  C := AValue / 255;
  if C <= 0.03928 then
    Result := C / 12.92
  else
    Result := Power((C + 0.055) / 1.055, 2.4);
end;

function RelLuminance(AColor: TColor): Double;
var
  C: TColorRef;
begin
  C := ColorToRGB(AColor);
  Result := 0.2126 * ChannelLum(GetRValue(C)) + 0.7152 * ChannelLum(GetGValue(C))
    + 0.0722 * ChannelLum(GetBValue(C));
end;

function ContrastRatio(A, B: TColor): Double;
var
  LA, LB: Double;
begin
  LA := RelLuminance(A);
  LB := RelLuminance(B);
  Result := (Max(LA, LB) + 0.05) / (Min(LA, LB) + 0.05);
end;

function BlendColor(A, B: TColor; AWeightB: Double): TColor;
{ Mischung A -> B; AWeightB = 0 ergibt A, 1 ergibt B. }
var
  CA, CB: TColorRef;
begin
  CA := ColorToRGB(A);
  CB := ColorToRGB(B);
  Result := TColor(RGB(
    Round(GetRValue(CA) + (GetRValue(CB) - GetRValue(CA)) * AWeightB),
    Round(GetGValue(CA) + (GetGValue(CB) - GetGValue(CA)) * AWeightB),
    Round(GetBValue(CA) + (GetBValue(CB) - GetBValue(CA)) * AWeightB)));
end;

function EnsureContrast(AColor, ABack, AToward: TColor; AMin: Double): TColor;
{ Mischt AColor schrittweise zu AToward, bis der Kontrast zu ABack reicht. }
var
  Step: Integer;
begin
  Result := AColor;
  Step := 0;
  while (ContrastRatio(Result, ABack) < AMin) and (Step < 10) do
  begin
    Result := BlendColor(Result, AToward, 0.2);
    Inc(Step);
  end;
end;

{ --------------------------------------------------------------------------- }
{  Paletten                                                                    }
{ --------------------------------------------------------------------------- }

function MakePalette(AWindow, APanel, AText: TColor): TLensPalette;
{ Leitet alle Farben aus Fenster-, Leisten- und Schriftfarbe ab. Hell oder
  dunkel entscheidet die Helligkeit der Fensterfarbe. Alle Farbtoene sind
  blass (Pastell); lesbar bleibt es ueber die Schrift: dunkle Schrift auf
  hellen, helle auf dunklen Flaechen. Werte als BGR ($00BBGGRR). }
const
  { Balken und Marken, hell: rot #E39A9A, sand #E3C27E, gruen #9CCB98 }
  ROLE_LIGHT: array[brError..brHint] of TColor = ($009A9AE3, $007EC2E3, $0098CB9C);
  { dunkel: rot #D49C9C, sand #D6C08C, gruen #9DC59B }
  ROLE_DARK:  array[brError..brHint] of TColor = ($009C9CD4, $008CC0D6, $009BC59D);
  ACCENT_LIGHT     = TColor($00E8C3A9);   { #A9C3E8 Flaeche }
  ACCENT_INK_LIGHT = TColor($00946C4F);   { #4F6C94 Schrift }
  ACCENT_DARK      = TColor($007A5844);   { #44587A Flaeche }
  ACCENT_INK_DARK  = TColor($00E0C0A9);   { #A9C0E0 Schrift }
  NEUTRAL_DARK     = TColor($00CCA88F);   { #8FA8CC neutrale Balken }
var
  Strong: TColor;
  R:      TBarRole;
begin
  Result := Default(TLensPalette);
  Result.Window := TColor(ColorToRGB(AWindow));
  Result.Panel  := TColor(ColorToRGB(APanel));
  Result.Dark   := RelLuminance(Result.Window) < 0.3;
  if Result.Dark then
    Strong := clWhite
  else
    Strong := clBlack;

  Result.WindowText := EnsureContrast(TColor(ColorToRGB(AText)), Result.Window, Strong, 7);
  { Leiste muss sich vom Fenster abheben }
  if ContrastRatio(Result.Panel, Result.Window) < 1.04 then
    Result.Panel := BlendColor(Result.Window, Result.WindowText, 0.06);
  Result.PanelText := EnsureContrast(Result.WindowText, Result.Panel, Strong, 7);

  if Result.Dark then
  begin
    Result.Card       := BlendColor(Result.Window, Result.WindowText, 0.05);
    Result.Border     := BlendColor(Result.Panel, Result.WindowText, 0.17);
    Result.Accent     := ACCENT_DARK;
    Result.AccentInk  := ACCENT_INK_DARK;
    Result.AccentHot  := BlendColor(Result.Accent, clWhite, 0.07);
    Result.AccentDown := BlendColor(Result.Accent, clBlack, 0.14);
    Result.Face       := BlendColor(Result.Panel, Result.WindowText, 0.08);
    Result.Hover      := BlendColor(Result.Panel, Result.WindowText, 0.16);
    Result.Pressed    := BlendColor(Result.Panel, Result.WindowText, 0.24);
    Result.RowAlt     := BlendColor(Result.Window, Result.WindowText, 0.04);
    Result.RowHot     := BlendColor(Result.Window, Result.Accent, 0.28);
    Result.RowSel     := BlendColor(Result.Window, Result.Accent, 0.60);
    for R := brError to brHint do
      Result.Role[R] := ROLE_DARK[R];
    Result.Role[brNeutral] := NEUTRAL_DARK;
    Result.Info       := BlendColor(Result.Window, Result.Role[brWarning], 0.13);
  end
  else
  begin
    Result.Card       := BlendColor(Result.Window, Result.Panel, 0.55);
    Result.Border     := BlendColor(Result.Panel, Result.WindowText, 0.15);
    Result.Accent     := ACCENT_LIGHT;
    Result.AccentInk  := ACCENT_INK_LIGHT;
    Result.AccentHot  := BlendColor(Result.Accent, clBlack, 0.07);
    Result.AccentDown := BlendColor(Result.Accent, clBlack, 0.15);
    Result.Face       := BlendColor(Result.Panel, clWhite, 0.75);
    Result.Hover      := BlendColor(Result.Panel, Result.WindowText, 0.08);
    Result.Pressed    := BlendColor(Result.Panel, Result.WindowText, 0.15);
    Result.RowAlt     := BlendColor(Result.Window, Result.WindowText, 0.035);
    Result.RowHot     := BlendColor(Result.Window, Result.Accent, 0.22);
    Result.RowSel     := BlendColor(Result.Window, Result.Accent, 0.50);
    for R := brError to brHint do
      Result.Role[R] := ROLE_LIGHT[R];
    Result.Role[brNeutral] := Result.Accent;
    Result.Info       := BlendColor(Result.Window, Result.Role[brWarning], 0.22);
  end;

  { Schrift auf der Akzentflaeche: die Textfarbe (dunkel auf hellem,
    hell auf dunklem Pastell), auf jeder der drei Stufen lesbar }
  Result.AccentText := EnsureContrast(Result.WindowText, Result.Accent, Strong, 4.5);
  Result.AccentText := EnsureContrast(Result.AccentText, Result.AccentHot, Strong, 4.5);
  Result.AccentText := EnsureContrast(Result.AccentText, Result.AccentDown, Strong, 4.5);
  { Akzent als Schrift: auf der helleren bzw. dunkleren der beiden Flaechen
    pruefen (die kontrastaermere zaehlt) }
  Result.AccentInk := EnsureContrast(
    EnsureContrast(Result.AccentInk, Result.Panel, Strong, 4.5), Result.Window, Strong, 4.5);
  { Linien liegen zwischen Flaeche und Schrift }
  Result.AccentLine := BlendColor(Result.Accent, Result.AccentInk, 0.5);
  Result.Muted := BlendColor(Result.WindowText, Result.Window, 0.36);
  Result.Muted := EnsureContrast(Result.Muted, Result.Window, Strong, 4.6);
  Result.Muted := EnsureContrast(Result.Muted, Result.Panel, Strong, 4.6);
  Result.Muted := EnsureContrast(Result.Muted, Result.Card, Strong, 4.6);
  Result.InfoText := EnsureContrast(Result.WindowText, Result.Info, Strong, 7);

  { Balken: blass, aber auf der Karte noch zu sehen (die Zahl steht in
    Textfarbe daneben, die Art nennt die Beschriftung) }
  for R := Low(TBarRole) to High(TBarRole) do
    Result.Role[R] := EnsureContrast(Result.Role[R], Result.Card, Result.WindowText, 1.5);
  Result.ErrorText := EnsureContrast(Result.Role[brError], Result.Panel, Strong, 4.5);
end;

function LightPalette: TLensPalette;
begin
  { Fenster #FFFFFF, Leiste #F3F5F9, Schrift #1B2330 }
  Result := MakePalette(TColor($00FFFFFF), TColor($00F9F5F3), TColor($0030231B));
end;

function DarkPalette: TLensPalette;
begin
  { Fenster #1E222A, Leiste #272C36, Schrift #DDE2EA }
  Result := MakePalette(TColor($002A221E), TColor($00362C27), TColor($00EAE2DD));
end;

{ --------------------------------------------------------------------------- }
{  Zeichenhilfen                                                               }
{ --------------------------------------------------------------------------- }

function GpColor(AColor: TColor): ARGB;
var
  C: TColorRef;
begin
  C := ColorToRGB(AColor);
  Result := MakeColor(255, GetRValue(C), GetGValue(C), GetBValue(C));
end;

procedure FillSolid(ADC: HDC; const ARect: TRect; AColor: TColor);
var
  Brush: HBRUSH;
begin
  if (ARect.Right <= ARect.Left) or (ARect.Bottom <= ARect.Top) then Exit;
  Brush := CreateSolidBrush(ColorToRGB(AColor));
  try
    Winapi.Windows.FillRect(ADC, ARect, Brush);
  finally
    DeleteObject(Brush);
  end;
end;

procedure FillBox(ADC: HDC; const ARect: TRect; AFill: TColor; ABorder: TColor);
{ Rechteck mit rechten Winkeln, wie die Bedienelemente der IDE. Der Rand
  (1 Punkt) liegt auf der aeusseren Pixelreihe von ARect. AFill/ABorder =
  clNone: weglassen. }
var
  Brush: HBRUSH;
begin
  if (ARect.Right <= ARect.Left) or (ARect.Bottom <= ARect.Top) then Exit;
  if AFill <> clNone then
    FillSolid(ADC, ARect, AFill);
  if ABorder <> clNone then
  begin
    Brush := CreateSolidBrush(ColorToRGB(ABorder));
    try
      FrameRect(ADC, ARect, Brush);
    finally
      DeleteObject(Brush);
    end;
  end;
end;

procedure StrokeLines(ADC: HDC; const APoints: array of TPointF; AColor: TColor;
  AWidth: Single);
{ Linienzug mit kantigen Enden und Ecken, geglaettet (Haken, Pfeile). }
var
  G:   TGPGraphics;
  Pen: TGPPen;
  Pts: array of TGPPointF;
  I:   Integer;
begin
  if Length(APoints) < 2 then Exit;
  SetLength(Pts, Length(APoints));
  for I := 0 to High(APoints) do
  begin
    Pts[I].X := APoints[I].X;
    Pts[I].Y := APoints[I].Y;
  end;
  G := TGPGraphics.Create(ADC);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    G.SetPixelOffsetMode(PixelOffsetModeHalf);
    Pen := TGPPen.Create(GpColor(AColor), AWidth);
    try
      Pen.SetStartCap(LineCapSquare);
      Pen.SetEndCap(LineCapSquare);
      Pen.SetLineJoin(LineJoinMiter);
      G.DrawLines(Pen, PGPPointF(@Pts[0]), Length(Pts));
    finally
      Pen.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure LensText(ACanvas: TCanvas; const AText: string; ARect: TRect;
  AFlags: Cardinal);
begin
  if (ARect.Right <= ARect.Left) or (ARect.Bottom <= ARect.Top) then Exit;
  ACanvas.Brush.Style := bsClear;
  Winapi.Windows.DrawText(ACanvas.Handle, PChar(AText), Length(AText), ARect,
    AFlags or DT_SINGLELINE);
end;

procedure DrawChevron(ADC: HDC; ACenterX, ACenterY, ASize: Single; ADown: Boolean;
  AColor: TColor; AWidth: Single);
{ Pfeilspitze nach unten (ADown) oder oben; ASize = halbe Breite. }
var
  D: Single;
begin
  D := ASize / 2;
  if not ADown then
    D := -D;
  StrokeLines(ADC, [PointF(ACenterX - ASize, ACenterY - D),
    PointF(ACenterX, ACenterY + D), PointF(ACenterX + ASize, ACenterY - D)],
    AColor, AWidth);
end;

procedure SetScrollTheme(AWnd: HWND; ADark: Boolean);
{ Rollbalken (und sonstige Systemteile) des Fensters hell oder dunkel -
  dunkel ab Windows 10 1809; aeltere Systeme ignorieren den Namen. }
begin
  if AWnd = 0 then Exit;
  if ADark then
    SetWindowTheme(AWnd, DARK_SCROLL_THEME, nil)
  else
    SetWindowTheme(AWnd, nil, nil);
  { auch das Eck zwischen zwei Rollbalken neu zeichnen - es behielte sonst
    die Farbe des vorigen Designs }
  RedrawWindow(AWnd, nil, 0, RDW_FRAME or RDW_INVALIDATE);
end;

procedure ApplyLensPalette(AControl: TControl; APalette: PLensPalette);
begin
  if APalette = nil then
    APalette := @GDefaultPalette;
  if AControl is TLensButton then
    TLensButton(AControl).FPalette := APalette
  else if AControl is TLensCheckBox then
    TLensCheckBox(AControl).FPalette := APalette
  else if AControl is TLensComboBox then
  begin
    TLensComboBox(AControl).FPalette := APalette;
    TLensComboBox(AControl).ApplyNative;
  end
  else if AControl is TLensEdit then
  begin
    TLensEdit(AControl).FPalette := APalette;
    TLensEdit(AControl).RedrawFrame;
  end
  else if AControl is TLensMemo then
  begin
    TLensMemo(AControl).FPalette := APalette;
    TLensMemo(AControl).ApplyNative;
  end
  else if AControl is TLensListView then
  begin
    TLensListView(AControl).FPalette := APalette;
    TLensListView(AControl).ApplyNative;
  end
  else if AControl is TLensPageControl then
    TLensPageControl(AControl).FPalette := APalette
  else if AControl is TLensTabSheet then
    TLensTabSheet(AControl).FPalette := APalette
  else if AControl is TLensTabBar then
    TLensTabBar(AControl).FPalette := APalette
  else
    Exit;
  AControl.Invalidate;
end;

{ --------------------------------------------------------------------------- }
{  TLensButton                                                                 }
{ --------------------------------------------------------------------------- }

constructor TLensButton.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensButton.CreateParams(var Params: TCreateParams);
begin
  inherited;
  { Besitzergezeichnet: Windows zeichnet dann nichts mehr selbst, alles
    kommt als WM_DRAWITEM (hier CN_DRAWITEM). }
  Params.Style := (Params.Style and not BS_TYPE_MASK) or BS_OWNERDRAW;
end;

procedure TLensButton.SetButtonStyle(ADefault: Boolean);
begin
  { Nicht erben: die VCL setzte sonst BS_PUSHBUTTON/BS_DEFPUSHBUTTON und
    damit BS_OWNERDRAW zurueck. }
  if HandleAllocated then
    Invalidate;
end;

procedure TLensButton.SetPrimary(AValue: Boolean);
begin
  if FPrimary = AValue then Exit;
  FPrimary := AValue;
  Invalidate;
end;

procedure TLensButton.DrawButton(ACanvas: TCanvas; const ARect: TRect; AState: UINT);
var
  P:    PLensPalette;
  Down, Disabled, Focus: Boolean;
  Fill, Line, Fore: TColor;
begin
  P := FPalette;
  Down     := (AState and ODS_SELECTED) <> 0;
  Disabled := ((AState and ODS_DISABLED) <> 0) or not Enabled;
  Focus    := (AState and ODS_FOCUS) <> 0;

  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := P.Panel;
  ACanvas.FillRect(ARect);

  if Disabled then
  begin
    Fill := P.Panel;
    Line := BlendColor(P.Panel, P.Border, 0.7);
    Fore := BlendColor(P.Muted, P.Panel, 0.4);
  end
  else if FPrimary then
  begin
    if Down then
      Fill := P.AccentDown
    else if FHot then
      Fill := P.AccentHot
    else
      Fill := P.Accent;
    if Focus then
      Line := P.AccentInk
    else
      Line := P.AccentLine;
    Fore := P.AccentText;
  end
  else
  begin
    if Down then
      Fill := P.Pressed
    else if FHot then
      Fill := P.Hover
    else
      Fill := P.Face;
    if Focus or FHot then
      Line := P.AccentLine
    else
      Line := P.Border;
    Fore := P.PanelText;
  end;

  FillBox(ACanvas.Handle, ARect, Fill, Line);
  ACanvas.Font := Font;
  ACanvas.Font.Color := Fore;
  LensText(ACanvas, Caption, ARect, DT_CENTER or DT_VCENTER);
end;

procedure TLensButton.CNDrawItem(var Message: TWMDrawItem);
var
  DIS: PDrawItemStruct;
  Bmp: TBitmap;
  R:   TRect;
begin
  Message.Result := 1;
  try
    DIS := Message.DrawItemStruct;
    R := DIS.rcItem;
    if (R.Width <= 0) or (R.Height <= 0) then Exit;
    Bmp := TBitmap.Create;
    try
      Bmp.SetSize(R.Width, R.Height);
      DrawButton(Bmp.Canvas, Rect(0, 0, R.Width, R.Height), DIS.itemState);
      BitBlt(DIS.hDC, R.Left, R.Top, R.Width, R.Height, Bmp.Canvas.Handle, 0, 0, SRCCOPY);
    finally
      Bmp.Free;
    end;
  except
    on E: Exception do
      LogError('button draw', E);
  end;
end;

procedure TLensButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHot := True;
  if HandleAllocated then
    InvalidateRect(WindowHandle, nil, False);
end;

procedure TLensButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHot := False;
  if HandleAllocated then
    InvalidateRect(WindowHandle, nil, False);
end;

procedure TLensButton.CMTextChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TLensButton.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;   { die Flaeche wird ganz in CN_DRAWITEM gezeichnet }
end;

procedure TLensButton.WMLButtonDblClk(var Message: TWMLButtonDblClk);
begin
  { Besitzergezeichnete Knoepfe melden den zweiten Klick eines
    Doppelklicks nicht als Klick - als einfachen Druck behandeln. }
  Perform(WM_LBUTTONDOWN, TMessage(Message).WParam, TMessage(Message).LParam);
end;

{ --------------------------------------------------------------------------- }
{  TLensCheckBox                                                               }
{ --------------------------------------------------------------------------- }

constructor TLensCheckBox.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensCheckBox.CreateParams(var Params: TCreateParams);
begin
  inherited;
  { Besitzergezeichnet; den Zustand fuehrt die VCL selbst (State), das
    Umschalten kommt weiter ueber BN_CLICKED. }
  Params.Style := (Params.Style and not BS_TYPE_MASK) or BS_OWNERDRAW;
end;

procedure TLensCheckBox.WndProc(var Message: TMessage);
begin
  inherited;
  { Zustandswechsel (Checked := ...) zeichnet ein besitzergezeichneter
    Knopf nicht von selbst neu }
  if (Message.Msg = BM_SETCHECK) and HandleAllocated then
    Invalidate;
end;

procedure TLensCheckBox.DrawCheck(ACanvas: TCanvas; const ARect: TRect; AState: UINT);
var
  P:    PLensPalette;
  Disabled, Focus: Boolean;
  Size, Gap: Integer;
  Box, RT: TRect;
  Fill, Line, Fore, Mark: TColor;
  S:    Single;
begin
  P := FPalette;
  Disabled := ((AState and ODS_DISABLED) <> 0) or not Enabled;
  Focus    := ((AState and ODS_FOCUS) <> 0) and ((AState and ODS_NOFOCUSRECT) = 0);

  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := P.Panel;
  ACanvas.FillRect(ARect);

  Size := Scaled(Self, 15);
  Gap  := Scaled(Self, 6);
  Box.Left   := ARect.Left + 1;
  Box.Top    := ARect.Top + (ARect.Height - Size) div 2;
  Box.Right  := Box.Left + Size;
  Box.Bottom := Box.Top + Size;

  Fore := P.PanelText;
  Mark := P.AccentText;
  if State <> cbUnchecked then
  begin
    Fill := P.Accent;
    Line := P.AccentLine;
    if FHot then
      Fill := P.AccentHot;
  end
  else
  begin
    Fill := P.Window;
    Line := BlendColor(P.Border, P.PanelText, 0.35);
    if FHot or Focus then
      Line := P.AccentLine;
  end;
  if Disabled then
  begin
    Fore := BlendColor(P.Muted, P.Panel, 0.4);
    Line := P.Border;
    if State <> cbUnchecked then
      Fill := BlendColor(P.Panel, P.Muted, 0.5)
    else
      Fill := P.Panel;
    Mark := P.Panel;
  end;

  FillBox(ACanvas.Handle, Box, Fill, Line);
  S := Size / 15;
  if State = cbChecked then
    StrokeLines(ACanvas.Handle, [
      PointF(Box.Left + 3.6 * S, Box.Top + 7.8 * S),
      PointF(Box.Left + 6.4 * S, Box.Top + 10.6 * S),
      PointF(Box.Left + 11.4 * S, Box.Top + 4.8 * S)], Mark, 1.7 * S)
  else if State = cbGrayed then
    StrokeLines(ACanvas.Handle, [
      PointF(Box.Left + 4 * S, Box.Top + 7.5 * S),
      PointF(Box.Left + 11 * S, Box.Top + 7.5 * S)], Mark, 1.7 * S);

  ACanvas.Font := Font;
  ACanvas.Font.Color := Fore;
  RT := Rect(Box.Right + Gap, ARect.Top, ARect.Right, ARect.Bottom);
  LensText(ACanvas, Caption, RT, DT_LEFT or DT_VCENTER);
  if Focus then
  begin
    RT.Right := Min(ARect.Right, RT.Left + ACanvas.TextWidth(Caption) + 2);
    RT.Left  := RT.Left - 2;
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := P.AccentLine;
    ACanvas.FillRect(Rect(RT.Left + 2, ARect.Bottom - 2, RT.Right - 2, ARect.Bottom - 1));
  end;
end;

procedure TLensCheckBox.CNDrawItem(var Message: TWMDrawItem);
var
  DIS: PDrawItemStruct;
  Bmp: TBitmap;
  R:   TRect;
begin
  Message.Result := 1;
  try
    DIS := Message.DrawItemStruct;
    R := DIS.rcItem;
    if (R.Width <= 0) or (R.Height <= 0) then Exit;
    Bmp := TBitmap.Create;
    try
      Bmp.SetSize(R.Width, R.Height);
      DrawCheck(Bmp.Canvas, Rect(0, 0, R.Width, R.Height), DIS.itemState);
      BitBlt(DIS.hDC, R.Left, R.Top, R.Width, R.Height, Bmp.Canvas.Handle, 0, 0, SRCCOPY);
    finally
      Bmp.Free;
    end;
  except
    on E: Exception do
      LogError('checkbox draw', E);
  end;
end;

procedure TLensCheckBox.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHot := True;
  if HandleAllocated then
    InvalidateRect(WindowHandle, nil, False);
end;

procedure TLensCheckBox.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHot := False;
  if HandleAllocated then
    InvalidateRect(WindowHandle, nil, False);
end;

procedure TLensCheckBox.CMTextChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TLensCheckBox.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TLensCheckBox.WMLButtonDblClk(var Message: TWMLButtonDblClk);
begin
  Perform(WM_LBUTTONDOWN, TMessage(Message).WParam, TMessage(Message).LParam);
end;

{ --------------------------------------------------------------------------- }
{  TLensComboBox                                                               }
{ --------------------------------------------------------------------------- }

constructor TLensComboBox.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensComboBox.CreateWnd;
begin
  inherited;
  try
    ApplyNative;
  except
    on E: Exception do
      LogError('combo create', E);
  end;
end;

procedure TLensComboBox.ApplyNative;
{ Rollbalken der aufgeklappten Liste passend zum Design. }
var
  Info: TComboBoxInfo;
begin
  if not HandleAllocated then Exit;
  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(Info);
  if GetComboBoxInfo(WindowHandle, Info) then
    SetScrollTheme(Info.hwndList, FPalette.Dark);
  ClearEditSel;
end;

procedure TLensComboBox.ClearEditSel;
{ Ohne Fokus soll im Textfeld nichts markiert sein. }
begin
  if HandleAllocated and (Style = csDropDown) and not Focused then
    SendMessage(WindowHandle, CB_SETEDITSEL, 0, MakeLParam(0, 0));
end;

procedure TLensComboBox.PaintCombo(ADC: HDC);
var
  P:      PLensPalette;
  Info:   TComboBoxInfo;
  R, RT, RB, RE: TRect;
  Bmp:    TBitmap;
  C:      TCanvas;
  HasEdit, Active: Boolean;
  Line, Fore: TColor;
  S:      string;
begin
  P := FPalette;
  Winapi.Windows.GetClientRect(WindowHandle, R);
  if (R.Width <= 0) or (R.Height <= 0) then Exit;

  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(Info);
  if GetComboBoxInfo(WindowHandle, Info) then
  begin
    RT := Info.rcItem;
    RB := Info.rcButton;
  end
  else
  begin
    RB := Rect(R.Right - GetSystemMetrics(SM_CXVSCROLL), R.Top, R.Right, R.Bottom);
    RT := Rect(R.Left + 4, R.Top + 3, RB.Left, R.Bottom - 3);
    Info.hwndItem := 0;
  end;
  { nur csDropDown/csSimple haben ein Textfeld als eigenes Fenster (bei
    der reinen Auswahlliste nennt Windows hier das Auswahlfeld selbst) }
  HasEdit := (Info.hwndItem <> 0) and (Info.hwndItem <> WindowHandle)
    and (Style in [csDropDown, csSimple]);
  Active  := Focused or DroppedDown;

  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(R.Width, R.Height);
    C := Bmp.Canvas;
    C.Brush.Style := bsSolid;
    C.Brush.Color := P.Panel;
    C.FillRect(R);

    Fore := P.WindowText;
    if not Enabled then
    begin
      Line := P.Border;
      Fore := P.Muted;
    end
    else if Active then
      Line := P.AccentLine
    else if FHot then
      Line := BlendColor(P.Border, P.PanelText, 0.45)
    else
      Line := BlendColor(P.Border, P.PanelText, 0.12);
    FillBox(C.Handle, R, P.Window, Line);

    if not HasEdit then
    begin
      { Auswahlliste ohne Textfeld: den gewaehlten Eintrag selbst zeigen }
      if ItemIndex >= 0 then
        S := Items[ItemIndex]
      else
        S := '';
      C.Font := Font;
      C.Font.Color := Fore;
      RT.Left := RT.Left + Scaled(Self, 3);
      LensText(C, S, RT, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    end;

    if Enabled and (FHot or Active) then
      Fore := P.WindowText
    else
      Fore := P.Muted;
    DrawChevron(C.Handle, (RB.Left + RB.Right) / 2, (RB.Top + RB.Bottom) / 2,
      Scaled(Self, 4), True, Fore, Scaled(Self, 3) / 2);

    if HasEdit then
    begin
      { das Textfeld ist ein eigenes Fenster und zeichnet sich selbst }
      GetWindowRect(Info.hwndItem, RE);
      MapWindowPoints(0, WindowHandle, RE, 2);
      ExcludeClipRect(ADC, RE.Left, RE.Top, RE.Right, RE.Bottom);
    end;
    BitBlt(ADC, 0, 0, R.Width, R.Height, C.Handle, 0, 0, SRCCOPY);
  finally
    Bmp.Free;
  end;
end;

procedure TLensComboBox.WMPaint(var Message: TWMPaint);
var
  PS: TPaintStruct;
  DC: HDC;
begin
  try
    if Message.DC <> 0 then
      PaintCombo(Message.DC)
    else
    begin
      DC := BeginPaint(WindowHandle, PS);
      try
        PaintCombo(DC);
      finally
        EndPaint(WindowHandle, PS);
      end;
    end;
  except
    on E: Exception do
      LogError('combo paint', E);
  end;
  Message.Result := 0;
end;

procedure TLensComboBox.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TLensComboBox.WndProc(var Message: TMessage);
begin
  inherited;
  try
    { Ein Wert, der per Programm gesetzt wird, steht im Textfeld sonst
      ganz markiert (Systemblau), auch ohne Fokus - ebenso nach einem
      Schriftwechsel (Design): Markierung aufheben }
    case Message.Msg of
      CB_SETCURSEL, CB_SELECTSTRING, WM_SETTEXT, WM_SETFONT, WM_KILLFOCUS, CM_EXIT:
        ClearEditSel;
    end;
    { Was Windows dabei selbst gezeichnet haben koennte, gleich ersetzen }
    case Message.Msg of
      WM_SETFOCUS, WM_KILLFOCUS, WM_ENABLE, CB_SETCURSEL, CB_SHOWDROPDOWN,
      CM_ENTER, CM_EXIT, CN_COMMAND:
        if HandleAllocated then
          InvalidateRect(WindowHandle, nil, False);
    end;
  except
    on E: Exception do
      LogError('combo wndproc', E);
  end;
end;

procedure TLensComboBox.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHot := True;
  if HandleAllocated then
    InvalidateRect(WindowHandle, nil, False);
end;

procedure TLensComboBox.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHot := False;
  if HandleAllocated then
    InvalidateRect(WindowHandle, nil, False);
end;

{ --------------------------------------------------------------------------- }
{  TLensEdit                                                                   }
{ --------------------------------------------------------------------------- }

constructor TLensEdit.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensEdit.RedrawFrame;
begin
  if HandleAllocated then
    RedrawWindow(WindowHandle, nil, 0, RDW_FRAME or RDW_INVALIDATE);
end;

procedure TLensEdit.WMNCPaint(var Message: TWMNCPaint);
{ Den Rahmen (Nicht-Client-Bereich) ganz selbst zeichnen: aussen eine
  Linie, innen in der Farbe des Feldes. }
var
  DC:     HDC;
  RW, RC: TRect;
  P:      PLensPalette;
  Edge:   Integer;
  Line:   TColor;
  Brush:  HBRUSH;
begin
  Message.Result := 0;
  try
    P := FPalette;
    GetWindowRect(WindowHandle, RW);
    Winapi.Windows.GetClientRect(WindowHandle, RC);
    Edge := (RW.Width - RC.Width) div 2;
    if Edge <= 0 then Exit;
    OffsetRect(RW, -RW.Left, -RW.Top);
    if not Enabled then
      Line := P.Border
    else if Focused then
      Line := P.AccentLine
    else if FHot then
      Line := BlendColor(P.Border, P.PanelText, 0.45)
    else
      Line := BlendColor(P.Border, P.PanelText, 0.12);
    DC := GetWindowDC(WindowHandle);
    try
      Brush := CreateSolidBrush(ColorToRGB(Line));
      try
        FrameRect(DC, RW, Brush);
      finally
        DeleteObject(Brush);
      end;
      Brush := CreateSolidBrush(ColorToRGB(Color));
      try
        while Edge > 1 do
        begin
          InflateRect(RW, -1, -1);
          FrameRect(DC, RW, Brush);
          Dec(Edge);
        end;
      finally
        DeleteObject(Brush);
      end;
    finally
      ReleaseDC(WindowHandle, DC);
    end;
  except
    on E: Exception do
      LogError('edit frame', E);
  end;
end;

procedure TLensEdit.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHot := True;
  RedrawFrame;
end;

procedure TLensEdit.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHot := False;
  RedrawFrame;
end;

procedure TLensEdit.CMEnter(var Message: TCMEnter);
begin
  inherited;
  RedrawFrame;
end;

procedure TLensEdit.CMExit(var Message: TCMExit);
begin
  inherited;
  RedrawFrame;
end;

{ --------------------------------------------------------------------------- }
{  TLensLabel                                                                  }
{ --------------------------------------------------------------------------- }

procedure TLensLabel.DoDrawText(var Rect: TRect; Flags: Longint);
{ Wie TCustomLabel.DoDrawText, aber immer mit GDI und Font.Color (auch
  zum Messen, DT_CALCRECT). }
var
  S: string;
begin
  try
    S := GetLabelText;
    if (Flags and DT_CALCRECT <> 0) and
       ((S = '') or (ShowAccelChar and (S = '&'))) then
      S := S + ' ';
    if not ShowAccelChar then
      Flags := Flags or DT_NOPREFIX;
    Flags := DrawTextBiDiModeFlags(Flags);
    Canvas.Font := Font;
    SetBkMode(Canvas.Handle, Winapi.Windows.TRANSPARENT);
    Winapi.Windows.DrawText(Canvas.Handle, PChar(S), Length(S), Rect, Flags);
  except
    on E: Exception do
      LogError('label draw', E);
  end;
end;

{ --------------------------------------------------------------------------- }
{  TLensMemo                                                                   }
{ --------------------------------------------------------------------------- }

constructor TLensMemo.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensMemo.CreateWnd;
begin
  inherited;
  try
    ApplyNative;
  except
    on E: Exception do
      LogError('memo create', E);
  end;
end;

procedure TLensMemo.ApplyNative;
begin
  if HandleAllocated then
    SetScrollTheme(WindowHandle, FPalette.Dark);
end;

{ --------------------------------------------------------------------------- }
{  TLensListView                                                               }
{ --------------------------------------------------------------------------- }

constructor TLensListView.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
  FHotItem     := -1;
  FSortColumn  := -1;
  FBadgeColumn := -1;
  OwnerDraw := True;
  { Eine leere Bildliste bestimmt die Zeilenhoehe (gezeichnet wird sie nie) }
  FRowImages := TImageList.Create(Self);
  FRowImages.Width  := 1;
  FRowImages.Height := 22;
  SmallImages := FRowImages;
end;

function TLensListView.RowHeight: Integer;
begin
  Result := Scaled(Self, 22);
end;

procedure TLensListView.UpdateRowHeight;
begin
  if (FRowImages <> nil) and (FRowImages.Height <> RowHeight) then
    FRowImages.Height := RowHeight;
end;

procedure TLensListView.CreateWnd;
begin
  inherited;
  try
    FRowFixPosted := False;   { das alte Fenster ist weg, seine Nachricht auch }
    UpdateRowHeight;
    ListView_SetExtendedListViewStyleEx(WindowHandle, LVS_EX_DOUBLEBUFFER,
      LVS_EX_DOUBLEBUFFER);
    ApplyNative;
  except
    on E: Exception do
      LogError('list create', E);
  end;
end;

procedure TLensListView.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  try
    UpdateRowHeight;
  except
    on E: Exception do
      LogError('list scale', E);
  end;
end;

procedure TLensListView.ApplyNative;
var
  Header: HWND;
begin
  if not HandleAllocated then Exit;
  SetScrollTheme(WindowHandle, FPalette.Dark);
  Header := ListView_GetHeader(WindowHandle);
  if Header <> 0 then
    InvalidateRect(Header, nil, True);
end;

procedure TLensListView.SetSortMark(ASortColumn: Integer; AAscending: Boolean);
var
  Header: HWND;
begin
  if (FSortColumn = ASortColumn) and (FSortAscending = AAscending) then Exit;
  FSortColumn    := ASortColumn;
  FSortAscending := AAscending;
  if not HandleAllocated then Exit;
  Header := ListView_GetHeader(WindowHandle);
  if Header <> 0 then
    InvalidateRect(Header, nil, False);
end;

procedure TLensListView.CNMeasureItem(var Message: TWMMeasureItem);
begin
  Message.MeasureItemStruct.itemHeight := RowHeight;
  Message.Result := 1;
end;

procedure TLensListView.LMFixRows(var Message: TMessage);
{ Die Zeilen sind hoeher als verlangt: Windows hat die Hoehe selbst
  umgerechnet (Fenster vor dem Einsetzen in die IDE erzeugt, Schrift und
  DPI aendern sich danach). Erst neu messen lassen; hilft das nicht, das
  Fenster einmal neu erzeugen - dann stimmt die Hoehe von Anfang an. }
var
  RC: TRect;
  WP: TWindowPos;
begin
  try
    FRowFixPosted := False;
    if not HandleAllocated then Exit;
    Inc(FRowFixStep);
    UpdateRowHeight;
    if FRowFixStep = 1 then
    begin
      { bekannter Weg, eine Liste mit LVS_OWNERDRAWFIXED neu messen zu
        lassen: ihr eine Groessenaenderung melden (ohne die VCL) }
      GetWindowRect(WindowHandle, RC);
      FillChar(WP, SizeOf(WP), 0);
      WP.hwnd  := WindowHandle;
      WP.cx    := RC.Width;
      WP.cy    := RC.Height;
      WP.flags := SWP_NOACTIVATE or SWP_NOMOVE or SWP_NOOWNERZORDER or SWP_NOZORDER;
      CallWindowProc(DefWndProc, WindowHandle, WM_WINDOWPOSCHANGED, 0, LPARAM(@WP));
      InvalidateRect(WindowHandle, nil, True);
    end
    else if FRowFixStep = 2 then
      RecreateWnd;
  except
    on E: Exception do
      LogError('list rows', E);
  end;
end;

procedure TLensListView.SetHotItem(AIndex: Integer);
var
  Old: Integer;
begin
  if AIndex = FHotItem then Exit;
  Old := FHotItem;
  FHotItem := AIndex;
  if not HandleAllocated then Exit;
  if Old >= 0 then
    ListView_RedrawItems(WindowHandle, Old, Old);
  if AIndex >= 0 then
    ListView_RedrawItems(WindowHandle, AIndex, AIndex);
end;

procedure TLensListView.WMMouseMove(var Message: TWMMouseMove);
var
  Info: TLVHitTestInfo;
begin
  inherited;
  try
    FillChar(Info, SizeOf(Info), 0);
    Info.pt := Point(Message.XPos, Message.YPos);
    SetHotItem(ListView_SubItemHitTest(WindowHandle, @Info));
  except
    on E: Exception do
      LogError('list move', E);
  end;
end;

procedure TLensListView.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  try
    SetHotItem(-1);
  except
    on E: Exception do
      LogError('list leave', E);
  end;
end;

procedure TLensListView.DrawItem(Item: TListItem; Rect: TRect; State: TOwnerDrawState);
{ Eine Zeile (Berichtsansicht): Hintergrund, je Spalte der Text; in der
  Markenspalte eine farbige Marke hinter dem Text. }
var
  P:     PLensPalette;
  Back, Fore, Mark, MarkBack: TColor;
  I, X, W, Pad, TW, MarkH: Integer;
  Cell, MarkR: TRect;
  S:     string;
  Flags: Cardinal;
  Sel:   Boolean;
begin
  try
    P := FPalette;
    { falsche Zeilenhoehe: einmal je Fenster nachstellen (nicht mitten im
      Zeichnen - per Nachricht) }
    if not FRowFixPosted and (FRowFixStep < 2) and HandleAllocated
       and (Abs(Rect.Height - RowHeight) > 3) then
    begin
      FRowFixPosted := True;
      PostMessage(WindowHandle, LM_FIXROWS, 0, 0);
    end;
    Sel := (odSelected in State) or Item.Selected;
    if Sel then
      Back := P.RowSel
    else if Item.Index = FHotItem then
      Back := P.RowHot
    else if Odd(Item.Index) then
      Back := P.RowAlt
    else
      Back := P.Window;
    Fore := P.WindowText;

    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := Back;
    Canvas.FillRect(Rect);
    if Sel then
    begin
      Canvas.Brush.Color := P.AccentLine;
      Canvas.FillRect(System.Types.Rect(Rect.Left, Rect.Top,
        Rect.Left + Scaled(Self, 3), Rect.Bottom));
    end;

    Canvas.Font := Font;
    Pad := Scaled(Self, 8);
    X := Rect.Left;
    for I := 0 to Columns.Count - 1 do
    begin
      W := ListView_GetColumnWidth(WindowHandle, I);
      Cell := System.Types.Rect(X + Pad, Rect.Top, X + W - Pad, Rect.Bottom);
      Inc(X, W);
      if Cell.Right <= Cell.Left then Continue;
      if I = 0 then
        S := Item.Caption
      else if I - 1 < Item.SubItems.Count then
        S := Item.SubItems[I - 1]
      else
        S := '';
      if S = '' then Continue;

      if (I = FBadgeColumn) and Assigned(FOnBadgeColor) and FOnBadgeColor(S, Mark) then
      begin
        { Marke: blass getoentes Rechteck mit Rand in der Meldungsfarbe,
          Schrift in der Textfarbe der Zeile }
        TW := Canvas.TextWidth(S);
        MarkH := Canvas.TextHeight('Ag') + Scaled(Self, 2);
        MarkR.Left   := Cell.Left - Scaled(Self, 2);
        MarkR.Right  := Min(Cell.Right, MarkR.Left + TW + Scaled(Self, 16));
        MarkR.Top    := Rect.Top + (Rect.Height - MarkH) div 2;
        MarkR.Bottom := MarkR.Top + MarkH;
        if P.Dark then
        begin
          MarkBack := BlendColor(Back, Mark, 0.28);
          FillBox(Canvas.Handle, MarkR, MarkBack, BlendColor(Back, Mark, 0.6));
        end
        else
        begin
          MarkBack := BlendColor(Back, Mark, 0.4);
          FillBox(Canvas.Handle, MarkR, MarkBack, BlendColor(Back, Mark, 0.9));
        end;
        Canvas.Font.Color := EnsureContrast(Fore, MarkBack, Fore, 4.5);
        LensText(Canvas, S, MarkR, DT_CENTER or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
        Continue;
      end;

      case Columns[I].Alignment of
        taRightJustify: Flags := DT_RIGHT;
        taCenter:       Flags := DT_CENTER;
      else
        Flags := DT_LEFT;
      end;
      Canvas.Font.Color := Fore;
      LensText(Canvas, S, Cell, Flags or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    end;
  except
    on E: Exception do
      LogError('list draw', E);
  end;
end;

procedure TLensListView.DrawHeaderItem(ADC: HDC; const ARect: TRect; AIndex: Integer;
  AState: UINT);
var
  P:      PLensPalette;
  C:      TCanvas;
  Back, Fore: TColor;
  RT:     TRect;
  S:      string;
  Flags:  Cardinal;
  Sorted: Boolean;
  Save:   Integer;
begin
  P := FPalette;
  Back := P.Card;
  if (AState and CDIS_SELECTED) <> 0 then
    Back := BlendColor(P.Card, P.WindowText, 0.12)
  else if (AState and CDIS_HOT) <> 0 then
    Back := BlendColor(P.Card, P.WindowText, 0.06);
  Sorted := AIndex = FSortColumn;
  if Sorted then
    Fore := P.WindowText
  else
    Fore := P.Muted;

  Save := SaveDC(ADC);
  C := TCanvas.Create;
  try
    C.Handle := ADC;
    FillSolid(ADC, ARect, Back);
    FillSolid(ADC, Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom), P.Border);
    FillSolid(ADC, Rect(ARect.Right - 1, ARect.Top + Scaled(Self, 5), ARect.Right,
      ARect.Bottom - Scaled(Self, 5)), P.Border);

    S := '';
    Flags := DT_LEFT;
    if (AIndex >= 0) and (AIndex < Columns.Count) then
    begin
      S := Columns[AIndex].Caption;
      case Columns[AIndex].Alignment of
        taRightJustify: Flags := DT_RIGHT;
        taCenter:       Flags := DT_CENTER;
      end;
    end;
    RT := Rect(ARect.Left + Scaled(Self, 8), ARect.Top, ARect.Right - Scaled(Self, 8),
      ARect.Bottom - 1);
    if Sorted then
    begin
      { Sortierpfeil: bei rechtsbuendigen Spalten links, sonst rechts }
      if Flags = DT_RIGHT then
      begin
        DrawChevron(ADC, RT.Left + Scaled(Self, 4), (RT.Top + RT.Bottom) / 2,
          Scaled(Self, 3), not FSortAscending, P.AccentInk, Scaled(Self, 3) / 2);
        Inc(RT.Left, Scaled(Self, 12));
      end
      else
      begin
        DrawChevron(ADC, RT.Right - Scaled(Self, 4), (RT.Top + RT.Bottom) / 2,
          Scaled(Self, 3), not FSortAscending, P.AccentInk, Scaled(Self, 3) / 2);
        Dec(RT.Right, Scaled(Self, 12));
      end;
    end;
    C.Font := Font;
    C.Font.Color := Fore;
    LensText(C, S, RT, Flags or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  finally
    C.Handle := 0;
    C.Free;
    RestoreDC(ADC, Save);
  end;
end;

function TLensListView.HeaderCustomDraw(ACD: PNMCustomDraw): LRESULT;
var
  Header: HWND;
  RC, RI: TRect;
  Count:  Integer;
begin
  Result := CDRF_DODEFAULT;
  try
    case ACD.dwDrawStage of
      CDDS_PREPAINT:
        Result := CDRF_NOTIFYITEMDRAW or CDRF_NOTIFYPOSTPAINT;
      CDDS_ITEMPREPAINT:
        begin
          DrawHeaderItem(ACD.hdc, ACD.rc, Integer(ACD.dwItemSpec), ACD.uItemState);
          Result := CDRF_SKIPDEFAULT;
        end;
      CDDS_POSTPAINT:
        begin
          { Rest rechts der letzten Spalte }
          Header := ACD.hdr.hwndFrom;
          Winapi.Windows.GetClientRect(Header, RC);
          Count := Header_GetItemCount(Header);
          if (Count > 0)
             and (SendMessage(Header, HDM_GETITEMRECT,
               Header_OrderToIndex(Header, Count - 1), LPARAM(@RI)) <> 0) then
            RC.Left := RI.Right;
          if RC.Left < RC.Right then
          begin
            FillSolid(ACD.hdc, RC, FPalette.Card);
            FillSolid(ACD.hdc, Rect(RC.Left, RC.Bottom - 1, RC.Right, RC.Bottom),
              FPalette.Border);
          end;
        end;
    end;
  except
    on E: Exception do
      LogError('list header', E);
  end;
end;

procedure TLensListView.WndProc(var Message: TMessage);
var
  Hdr: PNMHdr;
begin
  { Spaltenkopf: seine Zeichenanfragen (NM_CUSTOMDRAW) kommen an die Liste }
  if (Message.Msg = WM_NOTIFY) and HandleAllocated then
  begin
    Hdr := PNMHdr(Message.LParam);
    if (Hdr <> nil) and (Hdr.code = NM_CUSTOMDRAW)
       and (Hdr.hwndFrom = ListView_GetHeader(WindowHandle)) then
    begin
      Message.Result := HeaderCustomDraw(PNMCustomDraw(Message.LParam));
      Exit;
    end;
  end;
  inherited;
end;

{ --------------------------------------------------------------------------- }
{  TLensPageControl / TLensTabSheet                                            }
{ --------------------------------------------------------------------------- }

constructor TLensPageControl.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensPageControl.TCMAdjustRect(var Message: TMessage);
begin
  if Message.WParam = 0 then
  begin
    { Fensterflaeche -> Seitenflaeche: die ganze Flaeche, ohne Rahmen. Die
      VCL zieht danach oben 2 Punkte ab (GetDisplayRect) - hier vorhalten. }
    if (Message.LParam <> 0) and (TabPosition = tpTop) then
      Dec(PRect(Message.LParam).Top, 2);
    Message.Result := 0;
  end
  else
    inherited;
end;

procedure TLensPageControl.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TLensPageControl.WMPaint(var Message: TWMPaint);
var
  PS: TPaintStruct;
  DC: HDC;
  R:  TRect;
begin
  try
    if Message.DC <> 0 then
    begin
      Winapi.Windows.GetClientRect(WindowHandle, R);
      FillSolid(Message.DC, R, FPalette.Window);
    end
    else
    begin
      DC := BeginPaint(WindowHandle, PS);
      try
        FillSolid(DC, PS.rcPaint, FPalette.Window);
      finally
        EndPaint(WindowHandle, PS);
      end;
    end;
  except
    on E: Exception do
      LogError('pages paint', E);
  end;
  Message.Result := 0;
end;

procedure TLensPageControl.CMDialogKey(var Message: TCMDialogKey);
var
  Next: Integer;
begin
  { Strg+Tab / Strg+Umschalt+Tab: die Reiter sind unsichtbar, darum selbst
    weiterschalten }
  if (Message.CharCode = VK_TAB) and (GetKeyState(VK_CONTROL) < 0) and (PageCount > 0)
     and (Focused or Winapi.Windows.IsChild(WindowHandle, Winapi.Windows.GetFocus)) then
  begin
    try
      if GetKeyState(VK_SHIFT) < 0 then
        Next := (ActivePageIndex + PageCount - 1) mod PageCount
      else
        Next := (ActivePageIndex + 1) mod PageCount;
      ActivePageIndex := Next;
    except
      on E: Exception do
        LogError('pages key', E);
    end;
    Message.Result := 1;
  end
  else
    inherited;
end;

constructor TLensTabSheet.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOverrideStylePaint];
  StyleElements := [];
end;

procedure TLensTabSheet.WMEraseBkgnd(var Message: TWMEraseBkgnd);
var
  R: TRect;
begin
  try
    Winapi.Windows.GetClientRect(WindowHandle, R);
    FillSolid(Message.DC, R, FPalette.Window);
  except
    on E: Exception do
      LogError('sheet erase', E);
  end;
  Message.Result := 1;
end;

{ --------------------------------------------------------------------------- }
{  TLensTabBar                                                                 }
{ --------------------------------------------------------------------------- }

constructor TLensTabBar.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := @GDefaultPalette;
  ControlStyle := ControlStyle + [csOpaque, csOverrideStylePaint] - [csAcceptsControls];
  StyleElements := [];
  FHot := -1;
  Height := 34;
  TabStop := False;
end;

procedure TLensTabBar.SetInfoText(const AValue: string);
begin
  if FInfoText = AValue then Exit;
  FInfoText := AValue;
  Invalidate;
end;

function TLensTabBar.TabAt(X, Y: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FRects) do
    if PtInRect(FRects[I], Point(X, Y)) then
      Exit(I);
end;

procedure TLensTabBar.Paint;
var
  Bmp:  TBitmap;
  C:    TCanvas;
  P:    PLensPalette;
  I, X, W, H, Pad, TW, Active: Integer;
  R, RT: TRect;
  S:    string;
begin
  try
    W := ClientWidth;
    H := ClientHeight;
    if (W <= 0) or (H <= 0) then Exit;
    P := FPalette;
    Bmp := TBitmap.Create;
    try
      Bmp.SetSize(W, H);
      C := Bmp.Canvas;
      C.Brush.Style := bsSolid;
      C.Brush.Color := P.Panel;
      C.FillRect(Rect(0, 0, W, H));
      C.Brush.Color := P.Border;
      C.FillRect(Rect(0, H - 1, W, H));

      FRects := nil;
      X := Scaled(Self, 6);
      if FPages <> nil then
      begin
        Active := FPages.ActivePageIndex;
        Pad := Scaled(Self, 14);
        SetLength(FRects, FPages.PageCount);
        for I := 0 to FPages.PageCount - 1 do
        begin
          S := FPages.Pages[I].Caption;
          { Breite immer in Fettschrift messen - sonst springen die Reiter
            beim Wechsel }
          C.Font := Font;
          C.Font.Style := [fsBold];
          TW := C.TextWidth(S);
          R := Rect(X, 0, X + TW + 2 * Pad, H - 1);
          FRects[I] := R;
          Inc(X, R.Width);

          if (I = FHot) and (I <> Active) then
            FillBox(C.Handle, R, P.Hover);
          if I = Active then
          begin
            C.Font.Color := P.AccentInk;
            FillBox(C.Handle, Rect(R.Left, H - Scaled(Self, 3), R.Right, H), P.AccentLine);
          end
          else
          begin
            C.Font.Style := [];
            if I = FHot then
              C.Font.Color := P.PanelText
            else
              C.Font.Color := P.Muted;
          end;
          RT := R;
          LensText(C, S, RT, DT_CENTER or DT_VCENTER or DT_NOPREFIX);
        end;
      end;
      { Nebentext rechtsbuendig im freien Rest }
      RT := Rect(X + Scaled(Self, 16), 0, W - Scaled(Self, 12), H - 1);
      if (FInfoText <> '') and (RT.Width > Scaled(Self, 40)) then
      begin
        C.Font := Font;
        C.Font.Color := P.Muted;
        LensText(C, FInfoText, RT, DT_RIGHT or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
      end;
      Canvas.Draw(0, 0, Bmp);
    finally
      Bmp.Free;
    end;
  except
    on E: Exception do
      LogError('tabbar paint', E);
  end;
end;

procedure TLensTabBar.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  inherited;
  try
    I := TabAt(X, Y);
    if I <> FHot then
    begin
      FHot := I;
      Invalidate;
    end;
  except
    on E: Exception do
      LogError('tabbar move', E);
  end;
end;

procedure TLensTabBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  inherited;
  try
    if (Button <> mbLeft) or (FPages = nil) then Exit;
    I := TabAt(X, Y);
    if (I >= 0) and (I < FPages.PageCount) then
    begin
      FPages.ActivePageIndex := I;
      Invalidate;
    end;
  except
    on E: Exception do
      LogError('tabbar click', E);
  end;
end;

procedure TLensTabBar.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if FHot <> -1 then
  begin
    FHot := -1;
    Invalidate;
  end;
end;

procedure TLensTabBar.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

initialization
  GDefaultPalette := LightPalette;

end.
