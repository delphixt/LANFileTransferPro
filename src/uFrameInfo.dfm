object FrameInfo: TFrameInfo
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpInfo: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 740
    Height = 401
    Hint = 
      #26412#26426#20449#24687#13#10#21151#33021#65306#35745#31639#26426#21517#12289#25805#20316#31995#32479#12289#24403#21069#29992#25143#12289#22788#29702#22120#12289#29289#29702#20869#23384#12289#26412#26426' IP'#12289'MAC '#22320#22336#12289#23376#32593#25513#30721#12289#40664#35748#32593#20851#12289#30417#21548#31471#21475#12289#32593#39029#22320 +
      #22336#65307#20840#37096#21482#35835#65292#21487#21333#20987#36873#20013#21518' Ctrl+C '#22797#21046
    Caption = #26412#26426#20449#24687#65288#21482#35835#21487#22797#21046#65307#24748#20572#26597#30475#35814#24773#19982#24403#21069#20540#65289
    TabOrder = 7
    object lblHostNameCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 24
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #35745#31639#26426#21517#13#10#21151#33021#65306#26412#26426#22312#32593#32476#20013#30340#26631#35782#21517#31216#65292#25509#25910#31471#21487#29992#23427#23450#20301#26412#26426
      Caption = #35745#31639#26426#21517#65306
    end
    object lblOSCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 54
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #25805#20316#31995#32479#13#10#21151#33021#65306#26412#26426' Windows '#29256#26412#12289#20869#37096#29256#26412#21495#19982#31995#32479#26550#26500
      Caption = #25805#20316#31995#32479#65306
    end
    object lblUserCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 84
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #24403#21069#29992#25143#13#10#21151#33021#65306#24403#21069#30331#24405' Windows '#30340#36134#25143#21517#31216
      Caption = #24403#21069#29992#25143#65306
    end
    object lblCPUCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 114
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #22788#29702#22120#13#10#21151#33021#65306'CPU '#22411#21495#19982#26680#24515#25968#37327#65307#21516#22411#21495#22810#26680#24050#21512#24182#65292#23637#24320#19979#25289#26597#30475#20840#37096
      Caption = #22788#29702#22120#65306
    end
    object lblMemCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 144
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #29289#29702#20869#23384#13#10#21151#33021#65306#26412#26426#24050#23433#35013#20869#23384#65288'RAM'#65289#24635#23481#37327
      Caption = #29289#29702#20869#23384#65306
    end
    object lblIPCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 174
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #26412#26426' IP'#13#10#21151#33021#65306#25152#26377#27963#21160#32593#21345#30340' IPv4 '#22320#22336#65307#22810#32593#21345#23637#24320#19979#25289#26597#30475#20840#37096
      Caption = #26412#26426' IP'#65306
      OnDblClick = lblIPCapDblClick
    end
    object lblMACCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 204
      Width = 88
      Height = 17
      AutoSize = False
      Hint = 'MAC '#22320#22336#13#10#21151#33021#65306#21508#32593#21345#30340#29289#29702#30828#20214#22320#22336#65307#22810#32593#21345#23637#24320#19979#25289#26597#30475#20840#37096
      Caption = 'MAC '#22320#22336#65306
    end
    object lblMaskCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 234
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #23376#32593#25513#30721#13#10#21151#33021#65306#21508#32593#21345' IPv4 '#22320#22336#23545#24212#30340#23376#32593#25513#30721
      Caption = #23376#32593#25513#30721#65306
    end
    object lblGatewayCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 264
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #40664#35748#32593#20851#13#10#21151#33021#65306#21508#32593#21345#37197#32622#30340#40664#35748#32593#20851#22320#22336
      Caption = #40664#35748#32593#20851#65306
    end
    object lblListenCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 294
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #30417#21548#31471#21475#13#10#21151#33021#65306#25509#25910#26381#21153' TCP '#31471#21475#19982#32593#39029#26725#25509' HTTP '#31471#21475
      Caption = #30417#21548#31471#21475#65306
    end
    object lblWebUrlCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 12
      Top = 324
      Width = 88
      Height = 17
      AutoSize = False
      Hint = #32593#39029#22320#22336#13#10#21151#33021#65306#27983#35272#22120#25171#24320#27492#22320#22336#21487#35775#38382#32593#39029#31471#65288#38656#21551#29992#32593#39029#26725#25509#65289
      Caption = #32593#39029#22320#22336#65306
    end
    object edtHostName: TW11TextBox
      Left = 116
      Top = 21
      Width = 610
      Height = 25
      Hint = #35745#31639#26426#21517#13#10#21151#33021#65306#26412#26426#22312#32593#32476#20013#30340#26631#35782#21517#31216#65292#25509#25910#31471#21487#29992#23427#23450#20301#26412#26426
      ReadOnly = True
      TabOrder = 0
    end
    object edtOS: TW11TextBox
      Left = 116
      Top = 51
      Width = 610
      Height = 25
      Hint = #25805#20316#31995#32479#13#10#21151#33021#65306#26412#26426' Windows '#29256#26412#12289#20869#37096#29256#26412#21495#19982#31995#32479#26550#26500
      ReadOnly = True
      TabOrder = 1
    end
    object edtUser: TW11TextBox
      Left = 116
      Top = 81
      Width = 610
      Height = 25
      Hint = #24403#21069#29992#25143#13#10#21151#33021#65306#24403#21069#30331#24405' Windows '#30340#36134#25143#21517#31216
      ReadOnly = True
      TabOrder = 2
    end
    object cbxCPU: TW11ComboBox
      Left = 116
      Top = 111
      Width = 610
      Height = 25
      Hint = #22788#29702#22120#13#10#21151#33021#65306'CPU '#22411#21495#19982#26680#24515#25968#37327#65307#21516#22411#21495#22810#26680#24050#21512#24182#65292#23637#24320#19979#25289#26597#30475#20840#37096
      PopupMenu = pmInfoCopy
      OnMouseDown = edtInfoMouseDown
      DropDownCount = 12
      TabOrder = 3
      OnKeyDown = cbxInfoKeyDown
    end
    object edtMem: TW11TextBox
      Left = 116
      Top = 141
      Width = 610
      Height = 25
      Hint = #29289#29702#20869#23384#13#10#21151#33021#65306#26412#26426#24050#23433#35013#20869#23384#65288'RAM'#65289#24635#23481#37327
      ReadOnly = True
      TabOrder = 4
    end
    object cbxIP: TW11ComboBox
      Left = 116
      Top = 171
      Width = 610
      Height = 25
      Hint = #26412#26426' IP'#13#10#21151#33021#65306#25152#26377#27963#21160#32593#21345#30340' IPv4 '#22320#22336#65307#22810#32593#21345#23637#24320#19979#25289#26597#30475#20840#37096
      PopupMenu = pmInfoCopy
      OnMouseDown = edtInfoMouseDown
      DropDownCount = 12
      TabOrder = 5
      OnKeyDown = cbxInfoKeyDown
    end
    object cbxMAC: TW11ComboBox
      Left = 116
      Top = 201
      Width = 610
      Height = 25
      Hint = 'MAC '#22320#22336#13#10#21151#33021#65306#21508#32593#21345#30340#29289#29702#30828#20214#22320#22336#65307#22810#32593#21345#23637#24320#19979#25289#26597#30475#20840#37096
      PopupMenu = pmInfoCopy
      OnMouseDown = edtInfoMouseDown
      DropDownCount = 12
      TabOrder = 6
      OnKeyDown = cbxInfoKeyDown
    end
    object cbxMask: TW11ComboBox
      Left = 116
      Top = 231
      Width = 610
      Height = 25
      Hint = #23376#32593#25513#30721#13#10#21151#33021#65306#21508#32593#21345' IPv4 '#22320#22336#23545#24212#30340#23376#32593#25513#30721
      PopupMenu = pmInfoCopy
      OnMouseDown = edtInfoMouseDown
      DropDownCount = 12
      TabOrder = 7
      OnKeyDown = cbxInfoKeyDown
    end
    object cbxGateway: TW11ComboBox
      Left = 116
      Top = 261
      Width = 610
      Height = 25
      Hint = #40664#35748#32593#20851#13#10#21151#33021#65306#21508#32593#21345#37197#32622#30340#40664#35748#32593#20851#22320#22336
      PopupMenu = pmInfoCopy
      OnMouseDown = edtInfoMouseDown
      DropDownCount = 12
      TabOrder = 8
      OnKeyDown = cbxInfoKeyDown
    end
    object edtListen: TW11TextBox
      Left = 116
      Top = 291
      Width = 610
      Height = 25
      Hint = #30417#21548#31471#21475#13#10#21151#33021#65306#25509#25910#26381#21153' TCP '#31471#21475#19982#32593#39029#26725#25509' HTTP '#31471#21475
      ReadOnly = True
      TabOrder = 9
    end
    object edtWebUrl: TW11TextBox
      Left = 116
      Top = 321
      Width = 610
      Height = 25
      Hint = #32593#39029#22320#22336#13#10#21151#33021#65306#27983#35272#22120#25171#24320#27492#22320#22336#21487#35775#38382#32593#39029#31471#65288#38656#21551#29992#32593#39029#26725#25509#65289
      ReadOnly = True
      TabOrder = 10
      OnMouseDown = edtInfoMouseDown
    end
    object btnCopyAllInfo: TW11Button
      Left = 546
      Top = 360
      Width = 180
      Height = 26
      Hint = #22797#21046#20840#37096#26412#26426#20449#24687#13#10#21151#33021#65306#19968#38190#22797#21046#20840#37096' 11 '#39033#21040#21098#36148#26495#65292#21253#21547#25152#26377#32593#21345#19982' CPU '#30340#27599#19968#39033#20540
      Caption = #22797#21046#20840#37096#26412#26426#20449#24687
      TabOrder = 11
      OnClick = btnCopyAllInfoClick
    end
  end
  object pmInfoCopy: TPopupMenu
    Left = 960
    Top = 72
    object miCopyInfoItem: TMenuItem
      Caption = #22797#21046#24403#21069#39033
      OnClick = miCopyInfoItemClick
    end
    object miCopyInfoAll: TMenuItem
      Caption = #22797#21046#20840#37096#39033
      OnClick = miCopyInfoAllClick
    end
  end
  object pmInfoUrl: TPopupMenu
    Left = 640
    Top = 8
    object miInfoCopyUrl: TMenuItem
      Caption = #22797#21046#32593#39029#22320#22336
      OnClick = miInfoCopyUrlClick
    end
    object miInfoOpenUrl: TMenuItem
      Caption = #22312#27983#35272#22120#20013#25171#24320
      OnClick = miInfoOpenUrlClick
    end
    object miInfoSep1: TMenuItem
      Caption = '-'
    end
    object miInfoDirs: TMenuItem
      Caption = #24120#29992#30446#24405
      object miInfoDirDesktop: TMenuItem
        Tag = 1
        Caption = #26700#38754
        OnClick = miInfoCommonDirClick
      end
      object miInfoDirDocs: TMenuItem
        Tag = 2
        Caption = #25105#30340#25991#26723
        OnClick = miInfoCommonDirClick
      end
      object miInfoDirDownloads: TMenuItem
        Tag = 3
        Caption = #19979#36733
        OnClick = miInfoCommonDirClick
      end
      object miInfoDirApp: TMenuItem
        Tag = 4
        Caption = #31243#24207#30446#24405
        OnClick = miInfoCommonDirClick
      end
      object miInfoDirSave: TMenuItem
        Tag = 5
        Caption = #25509#25910#20445#23384#30446#24405
        OnClick = miInfoCommonDirClick
      end
      object miInfoDirLog: TMenuItem
        Tag = 6
        Caption = #26085#24535#30446#24405
        OnClick = miInfoCommonDirClick
      end
      object miInfoDirShare: TMenuItem
        Tag = 7
        Caption = #20849#20139#30446#24405
        OnClick = miInfoCommonDirClick
      end
    end
  end
end
