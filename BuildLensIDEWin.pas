unit BuildLensIDEWin;

{
  INTACustomDockableForm-Implementierung.
  Kapselt das TBuildLensFrame in ein dockbares IDE-Toolfenster.
}

interface

uses
  System.SysUtils, System.Classes,
  System.IniFiles,
  Vcl.Controls, Vcl.Forms, Vcl.ActnList, Vcl.ImgList,
  Vcl.Menus, Vcl.ComCtrls,
  DesignIntf,
  ToolsAPI,
  BuildLensFrame, BuildLensCapture;

type
  TBuildLensDockHelper = class(TInterfacedObject, INTACustomDockableForm)
  private
    FFrame: TBuildLensFrame;
  public
    { INTACustomDockableForm }
    function  GetCaption: string;
    function  GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function  GetIdentifier: string;
    function  GetMenuActionList: TCustomActionList;
    function  GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    function  GetToolBarActionList: TCustomActionList;
    function  GetToolBarImageList: TCustomImageList;
    procedure CustomizeToolBar(ToolBar: TToolBar);
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string;
      IsProject: Boolean);
    function  GetEditState: TEditState;
    function  EditAction(Action: TEditAction): Boolean;

    property Frame: TBuildLensFrame read FFrame;
  end;

var
  GDockHelper:    INTACustomDockableForm = nil;
  GDockHelperObj: TBuildLensDockHelper    = nil;

procedure ShowBuildLensWindow;
procedure RegisterBuildLensWindow;
procedure UnregisterBuildLensWindow;

implementation

{ --------------------------------------------------------------------------- }

procedure RegisterBuildLensWindow;
var
  NTASvc270: INTAServices270;
begin
  if not Supports(BorlandIDEServices, INTAServices270, NTASvc270) then Exit;
  if GDockHelper = nil then
  begin
    GDockHelperObj := TBuildLensDockHelper.Create;
    GDockHelper    := GDockHelperObj;
  end;
  NTASvc270.RegisterDockableForm(GDockHelper);

  { Build-Log nach jedem IDE-Build lesen (Notifier + Hilfsfenster) }
  RegisterBuildCapture;
end;

procedure UnregisterBuildLensWindow;
var
  NTASvc270: INTAServices270;
begin
  { Notifier ab, Hilfsfenster weg, Leser frei - auch ohne Dock-Helfer }
  UnregisterBuildCapture;

  if GDockHelper = nil then Exit;
  if Supports(BorlandIDEServices, INTAServices270, NTASvc270) then
    NTASvc270.UnregisterDockableForm(GDockHelper);
  GDockHelper    := nil;
  GDockHelperObj := nil;
end;

procedure ShowBuildLensWindow;
var
  NTASvc270: INTAServices270;
  DockForm:  TCustomForm;
begin
  if not Supports(BorlandIDEServices, INTAServices270, NTASvc270) then Exit;

  if GDockHelper = nil then
  begin
    GDockHelperObj := TBuildLensDockHelper.Create;
    GDockHelper    := GDockHelperObj;
    NTASvc270.RegisterDockableForm(GDockHelper);
  end;

  DockForm := NTASvc270.CreateDockableForm(GDockHelper);
  if Assigned(DockForm) then
    DockForm.Show;
end;

{ --------------------------------------------------------------------------- }
{  TBuildLensDockHelper                                                         }
{ --------------------------------------------------------------------------- }

function TBuildLensDockHelper.GetCaption: string;
begin
  Result := 'BuildLens';
end;

function TBuildLensDockHelper.GetFrameClass: TCustomFrameClass;
begin
  Result := TBuildLensFrame;
end;

procedure TBuildLensDockHelper.FrameCreated(AFrame: TCustomFrame);
begin
  FFrame := AFrame as TBuildLensFrame;
  { Der Frame folgt der Fenstergroesse (sonst bleibt er 800 px breit und
    wird rechts abgeschnitten - die Uebersicht skaliert mit ihm). }
  try
    AFrame.Align := alClient;
  except
    on E: Exception do
      CaptureLog('frame align ' + E.Message);
  end;
end;

function TBuildLensDockHelper.GetIdentifier: string;
begin
  Result := 'BuildLens.IDEFenster';
end;

function TBuildLensDockHelper.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBuildLensDockHelper.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBuildLensDockHelper.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TBuildLensDockHelper.GetToolBarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBuildLensDockHelper.GetToolBarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBuildLensDockHelper.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

const
  CSection = 'BuildLens.IDEFenster';

procedure TBuildLensDockHelper.LoadWindowState(Desktop: TCustomIniFile;
  const Section: string);
var
  F: TCustomForm;
begin
  if FFrame = nil then Exit;
  F := GetParentForm(FFrame);
  if F = nil then Exit;
  F.Left   := Desktop.ReadInteger(Section, CSection + '.Left',   F.Left);
  F.Top    := Desktop.ReadInteger(Section, CSection + '.Top',    F.Top);
  F.Width  := Desktop.ReadInteger(Section, CSection + '.Width',  F.Width);
  F.Height := Desktop.ReadInteger(Section, CSection + '.Height', F.Height);
end;

procedure TBuildLensDockHelper.SaveWindowState(Desktop: TCustomIniFile;
  const Section: string; IsProject: Boolean);
var
  F: TCustomForm;
begin
  if FFrame = nil then Exit;
  F := GetParentForm(FFrame);
  if F = nil then Exit;
  Desktop.WriteInteger(Section, CSection + '.Left',   F.Left);
  Desktop.WriteInteger(Section, CSection + '.Top',    F.Top);
  Desktop.WriteInteger(Section, CSection + '.Width',  F.Width);
  Desktop.WriteInteger(Section, CSection + '.Height', F.Height);
end;

function TBuildLensDockHelper.GetEditState: TEditState;
begin
  Result := [];
end;

function TBuildLensDockHelper.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

end.
