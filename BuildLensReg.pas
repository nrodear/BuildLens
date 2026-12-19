unit BuildLensReg;

{
  Delphi package registration.

  Adds the menu item "BuildLens" under "View" ("Ansicht" in the German IDE).
  Clicking it opens the dockable IDE tool window.
}

interface

procedure Register;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils,
  Vcl.Menus,
  ToolsAPI,
  BuildLensIDEWin, BuildLensCapture;

{ --------------------------------------------------------------------------- }

type
  TBuildLensMenuAction = class
    procedure OnMenuClick(Sender: TObject);
  end;

procedure TBuildLensMenuAction.OnMenuClick(Sender: TObject);
begin
  { Click handler: an exception must never propagate into the IDE. }
  try
    ShowBuildLensWindow;
  except
    on E: Exception do
      CaptureLog('menu ' + E.ClassName + ': ' + E.Message);
  end;
end;

var
  GMenuAction: TBuildLensMenuAction = nil;
  GMenuItem:   TMenuItem = nil;

{ --------------------------------------------------------------------------- }

procedure Register;
var
  NTASvc:   INTAServices;
  MainMenu: TMainMenu;
  ViewMenu: TMenuItem;
  Item:     TMenuItem;
  I:        Integer;
  Caption:  string;
begin
  RegisterBuildLensWindow;

  if not Supports(BorlandIDEServices, INTAServices, NTASvc) then Exit;

  MainMenu := NTASvc.MainMenu;
  ViewMenu := nil;

  { Find the "View" / "Ansicht" menu (independent of the IDE language) }
  for I := 0 to MainMenu.Items.Count - 1 do
  begin
    Caption := StringReplace(MainMenu.Items[I].Caption, '&', '', [rfReplaceAll]);
    if SameText(Caption, 'View') or SameText(Caption, 'Ansicht') then
    begin
      ViewMenu := MainMenu.Items[I];
      Break;
    end;
  end;

  if ViewMenu = nil then Exit;

  if GMenuAction = nil then
    GMenuAction := TBuildLensMenuAction.Create;

  Item         := TMenuItem.Create(nil);
  Item.Caption := '&BuildLens';
  Item.Name    := 'miBuildLens';
  Item.OnClick := GMenuAction.OnMenuClick;
  ViewMenu.Add(Item);
  GMenuItem := Item;

  { Testing only: if %TEMP%\DelphiBuildBridge\debug.showwin exists, the
    window opens by itself after the package has loaded. }
  if FileExists(TPath.Combine(TPath.GetTempPath, 'DelphiBuildBridge\debug.showwin')) then
    TThread.ForceQueue(nil,
      procedure
      begin
        try
          ShowBuildLensWindow;
        except
          on E: Exception do
            CaptureLog('debug.showwin ' + E.ClassName + ': ' + E.Message);
        end;
      end);
end;

initialization
finalization
  UnregisterBuildLensWindow;

  if Assigned(GMenuItem) then
  begin
    try
      if Assigned(GMenuItem.Parent) then
        GMenuItem.Parent.Remove(GMenuItem);
    except
      { The IDE may already be partially freed during shutdown }
    end;
    FreeAndNil(GMenuItem);
  end;

  FreeAndNil(GMenuAction);

end.
