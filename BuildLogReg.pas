unit BuildLogReg;

{
  Delphi-Package-Registrierung.

  Fuegt unter "Ansicht" (View) den Menuepunkt "Build Log" ein.
  Ein Klick darauf oeffnet das dockbare IDE-Toolfenster.
}

interface

procedure Register;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils,
  Vcl.Menus,
  ToolsAPI,
  BuildLogIDEWin, BuildLogCapture;

{ --------------------------------------------------------------------------- }

type
  TBuildLogMenuAction = class
    procedure OnMenuClick(Sender: TObject);
  end;

procedure TBuildLogMenuAction.OnMenuClick(Sender: TObject);
begin
  { Klick-Handler: eine Ausnahme darf nie in die IDE durchschlagen. }
  try
    ShowBuildLogWindow;
  except
    on E: Exception do
      CaptureLog('menu ' + E.ClassName + ': ' + E.Message);
  end;
end;

var
  GMenuAction: TBuildLogMenuAction = nil;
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
  RegisterBuildLogWindow;

  if not Supports(BorlandIDEServices, INTAServices, NTASvc) then Exit;

  MainMenu := NTASvc.MainMenu;
  ViewMenu := nil;

  { "Ansicht"- bzw. "View"-Menue suchen (unabhaengig von Sprachversion) }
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
    GMenuAction := TBuildLogMenuAction.Create;

  Item         := TMenuItem.Create(nil);
  Item.Caption := '&Build Log Stats';
  Item.Name    := 'miBuildLog';
  Item.OnClick := GMenuAction.OnMenuClick;
  ViewMenu.Add(Item);
  GMenuItem := Item;

  { Nur zum Testen: liegt %TEMP%\DelphiBuildBridge\debug.showwin, geht das
    Fenster nach dem Laden des Packages von selbst auf. }
  if FileExists(TPath.Combine(TPath.GetTempPath, 'DelphiBuildBridge\debug.showwin')) then
    TThread.ForceQueue(nil,
      procedure
      begin
        try
          ShowBuildLogWindow;
        except
          on E: Exception do
            CaptureLog('debug.showwin ' + E.ClassName + ': ' + E.Message);
        end;
      end);
end;

initialization
finalization
  UnregisterBuildLogWindow;

  if Assigned(GMenuItem) then
  begin
    try
      if Assigned(GMenuItem.Parent) then
        GMenuItem.Parent.Remove(GMenuItem);
    except
      { IDE kann beim Shutdown bereits teilweise freigegeben sein }
    end;
    FreeAndNil(GMenuItem);
  end;

  FreeAndNil(GMenuAction);

end.
