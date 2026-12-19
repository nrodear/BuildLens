object BuildLensFrame: TBuildLensFrame
  Left = 0
  Top = 0
  Width = 800
  Height = 520
  TabOrder = 0
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 800
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblTheme: TLabel
      Left = 512
      Top = 14
      Width = 39
      Height = 15
      Caption = 'Design:'
    end
    object lblInfo: TLabel
      Left = 646
      Top = 14
      Width = 3
      Height = 15
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object btnFromIDE: TButton
      Left = 8
      Top = 9
      Width = 140
      Height = 26
      Caption = 'Aus IDE-Meldungen'
      TabOrder = 0
      OnClick = btnFromIDEClick
    end
    object btnOpen: TButton
      Left = 156
      Top = 9
      Width = 110
      Height = 26
      Caption = 'Log '#246'ffnen...'
      TabOrder = 1
      OnClick = btnOpenClick
    end
    object btnRecent: TButton
      Left = 274
      Top = 9
      Width = 140
      Height = 26
      Caption = 'Zuletzt ge'#246'ffnet '#9660
      TabOrder = 2
      OnClick = btnRecentClick
    end
    object btnClear: TButton
      Left = 422
      Top = 9
      Width = 80
      Height = 26
      Caption = 'Leeren'
      TabOrder = 3
      OnClick = btnClearClick
    end
    object cmbTheme: TComboBox
      Left = 556
      Top = 10
      Width = 80
      Height = 23
      Hint = 'Design des Fensters (System = wie die IDE)'
      Style = csDropDownList
      ParentShowHint = False
      ShowHint = True
      TabOrder = 4
      OnSelect = cmbThemeSelect
      Items.Strings = (
        'System'
        'Hell'
        'Dunkel')
    end
  end
  object pgcMain: TPageControl
    Left = 0
    Top = 44
    Width = 800
    Height = 450
    ActivePage = tsUebersicht
    Align = alClient
    TabOrder = 1
    object tsUebersicht: TTabSheet
      Caption = #220'bersicht'
      object pbOverview: TPaintBox
        Left = 0
        Top = 0
        Width = 792
        Height = 435
        Hint =
          'Klick: im Reiter Code danach filtern  |  Strg+Klick: zum aktuell' +
          'en Filter hinzuf'#252'gen'
        Align = alClient
        ParentShowHint = False
        ShowHint = True
        OnMouseLeave = pbOverviewMouseLeave
        OnMouseMove = pbOverviewMouseMove
        OnMouseUp = pbOverviewMouseUp
        OnPaint = pbOverviewPaint
      end
    end
    object tsCode: TTabSheet
      Caption = 'Code'
      object pnlCodeFilter: TPanel
        Left = 0
        Top = 0
        Width = 792
        Height = 72
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblCodeFilter: TLabel
          Left = 8
          Top = 13
          Width = 31
          Height = 15
          Caption = 'Code:'
        end
        object lblCodeCount: TLabel
          Left = 512
          Top = 45
          Width = 3
          Height = 15
        end
        object lblFileFilter: TLabel
          Left = 146
          Top = 13
          Width = 30
          Height = 15
          Caption = 'Datei:'
        end
        object lblTextFilter: TLabel
          Left = 364
          Top = 13
          Width = 24
          Height = 15
          Caption = 'Text:'
        end
        object cmbCode: TComboBox
          Left = 44
          Top = 9
          Width = 92
          Height = 23
          Hint = 'Code, auch als Maske (z. B. W10*)'
          ParentShowHint = False
          ShowHint = True
          TabOrder = 0
          OnKeyPress = FilterKeyPress
          OnSelect = cmbFilterSelect
        end
        object cmbFile: TComboBox
          Left = 182
          Top = 9
          Width = 172
          Height = 23
          Hint = 'Dateiname, auch als Maske (z. B. u*.pas)'
          ParentShowHint = False
          ShowHint = True
          TabOrder = 1
          OnKeyPress = FilterKeyPress
          OnSelect = cmbFilterSelect
        end
        object edtText: TEdit
          Left = 394
          Top = 9
          Width = 180
          Height = 23
          Hint =
            'Sucht in Code, Datei, Zeile und Meldung - unscharf (z. B. umf f' +
            #252'r uMainForm, ein Tippfehler erlaubt); mehrere W'#246'rter: alle' +
            ' m'#252'ssen treffen. Enter filtert.'
          ParentShowHint = False
          ShowHint = True
          TabOrder = 2
          TextHint = 'Suche: Code, Datei, Zeile, Meldung ...'
          OnKeyPress = FilterKeyPress
        end
        object chkFehler: TCheckBox
          Left = 8
          Top = 42
          Width = 60
          Height = 20
          Caption = 'Fehler'
          Checked = True
          State = cbChecked
          TabOrder = 3
          OnClick = chkKindClick
        end
        object chkWarnung: TCheckBox
          Left = 70
          Top = 42
          Width = 88
          Height = 20
          Caption = 'Warnungen'
          Checked = True
          State = cbChecked
          TabOrder = 4
          OnClick = chkKindClick
        end
        object chkHinweis: TCheckBox
          Left = 160
          Top = 42
          Width = 76
          Height = 20
          Caption = 'Hinweise'
          Checked = True
          State = cbChecked
          TabOrder = 5
          OnClick = chkKindClick
        end
        object btnFilter: TButton
          Left = 238
          Top = 40
          Width = 66
          Height = 24
          Caption = 'Filtern'
          TabOrder = 6
          OnClick = btnFilterClick
        end
        object btnUndoFilter: TButton
          Left = 310
          Top = 40
          Width = 84
          Height = 24
          Caption = 'R'#252'ckg'#228'ngig'
          Enabled = False
          TabOrder = 7
          OnClick = btnUndoFilterClick
        end
        object btnResetFilter: TButton
          Left = 400
          Top = 40
          Width = 102
          Height = 24
          Caption = 'Filter aufheben'
          Enabled = False
          TabOrder = 8
          OnClick = btnResetFilterClick
        end
      end
      object pnlHint: TPanel
        Left = 0
        Top = 72
        Width = 792
        Height = 118
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 3
        object lblHintTitle: TLabel
          Left = 10
          Top = 5
          Width = 118
          Height = 15
          Caption = 'Behebungsvorschlag:'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object memoHint: TMemo
          Left = 0
          Top = 24
          Width = 792
          Height = 90
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 24
          Margins.Right = 0
          Margins.Bottom = 4
          Align = alClient
          BorderStyle = bsNone
          Color = clInfoBk
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          ReadOnly = True
          TabOrder = 0
        end
      end
      object pnlRawLine: TPanel
        Left = 0
        Top = 368
        Width = 792
        Height = 44
        Align = alBottom
        BevelOuter = bvNone
        Color = clInfoBk
        TabOrder = 2
        ExplicitTop = 395
        object memoRawLine: TMemo
          Left = 0
          Top = 0
          Width = 792
          Height = 44
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 2
          Align = alClient
          BorderStyle = bsNone
          Color = clInfoBk
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Consolas'
          Font.Style = []
          ParentFont = False
          ReadOnly = True
          TabOrder = 0
        end
      end
      object lvCodeResult: TListView
        Left = 0
        Top = 172
        Width = 792
        Height = 196
        Align = alClient
        BorderStyle = bsNone
        HideSelection = False
        Columns = <
          item
            Caption = 'Kategorie'
            Width = 96
          end
          item
            Caption = 'Code'
            Width = 72
          end
          item
            Caption = 'Dateiname'
            Width = 200
          end
          item
            Alignment = taRightJustify
            Caption = 'Zeile'
            Width = 60
          end
          item
            Caption = 'Meldung'
            Width = 560
          end>
        ReadOnly = True
        RowSelect = True
        PopupMenu = mnuResult
        TabOrder = 1
        ViewStyle = vsReport
        OnColumnClick = lvCodeResultColumnClick
        OnDblClick = lvCodeResultDblClick
        OnSelectItem = lvCodeResultSelectItem
        ExplicitHeight = 252
      end
    end
    object tsStatistik: TTabSheet
      Caption = 'Statistik'
      ImageIndex = 1
      object memoStats: TMemo
        Left = 0
        Top = 0
        Width = 792
        Height = 435
        AlignWithMargins = True
        Margins.Left = 10
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Align = alClient
        BorderStyle = bsNone
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 0
        WordWrap = False
      end
    end
    object tsFehlercodes: TTabSheet
      Caption = 'Fehlercodes'
      ImageIndex = 2
      object lvCodes: TListView
        Left = 0
        Top = 0
        Width = 792
        Height = 408
        Align = alClient
        BorderStyle = bsNone
        HideSelection = False
        Columns = <
          item
            Caption = 'Code'
            Width = 78
          end
          item
            Caption = 'Typ'
            Width = 96
          end
          item
            Alignment = taRightJustify
            Caption = 'Anzahl'
            Width = 72
          end
          item
            Caption = 'Beschreibung'
            Width = 620
          end>
        ReadOnly = True
        RowSelect = True
        TabOrder = 0
        Hint = 'Doppelklick: im Reiter Code nach diesem Code filtern'
        ParentShowHint = False
        ShowHint = True
        ViewStyle = vsReport
        OnColumnClick = lvCodesColumnClick
        OnDblClick = lvCodesDblClick
      end
    end
    object tsRohlog: TTabSheet
      Caption = 'Rohlog'
      ImageIndex = 3
      object memoLog: TMemo
        Left = 0
        Top = 0
        Width = 792
        Height = 435
        AlignWithMargins = True
        Margins.Left = 10
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Align = alClient
        BorderStyle = bsNone
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
      end
    end
  end
  object pnlStatus: TPanel
    Left = 0
    Top = 494
    Width = 800
    Height = 26
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    DesignSize = (
      800
      22)
    object lblStatus: TLabel
      Left = 10
      Top = 6
      Width = 3
      Height = 15
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clRed
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    object lblErrorSummary: TLabel
      Left = 520
      Top = 6
      Width = 3
      Height = 15
      Anchors = [akTop, akRight]
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
  end
  object dlgOpen: TOpenDialog
    Filter = 
      'Log-Dateien (*.log;*.all;*.txt)|*.log;*.all;*.txt|Alle Dateien (' +
      '*.*)|*.*'
    Left = 728
    Top = 4
  end
  object mnuRecent: TPopupMenu
    Left = 756
    Top = 4
  end
  object mnuResult: TPopupMenu
    OnPopup = mnuResultPopup
    Left = 700
    Top = 4
    object miOnlyFile: TMenuItem
      Tag = 1
      Caption = 'Nur diese Datei'
      OnClick = miRestrictClick
    end
    object miOnlyCode: TMenuItem
      Tag = 2
      Caption = 'Nur dieser Code'
      OnClick = miRestrictClick
    end
    object miOnlyKind: TMenuItem
      Tag = 3
      Caption = 'Nur diese Art'
      OnClick = miRestrictClick
    end
    object miResultSep: TMenuItem
      Caption = '-'
    end
    object miOpenInEditor: TMenuItem
      Caption = 'Im Editor '#246'ffnen'
      OnClick = miOpenInEditorClick
    end
  end
end
