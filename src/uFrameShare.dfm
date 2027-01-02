object FrameShare: TFrameShare
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpShareSession: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 758
    Height = 372
    Caption = #20849#20139#20250#35805#65288#25509#25910#31471#36830#25509#26412#31471#21518#25353#19979#21015#26435#38480#27983#35272#19982#20256#36755#65289
    TabOrder = 0
    object lblSharePort: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 58
      Width = 60
      Height = 17
      Caption = #30417#21548#31471#21475#65306
    end
    object lblShareRoot: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 98
      Width = 120
      Height = 17
      Caption = #20849#20139#30446#24405#65288#21487#22810#20010#65289#65306
    end
    object lblSharePass: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 188
      Width = 84
      Height = 17
      Caption = #20849#20139#35775#38382#21475#20196#65306
    end
    object chkShareEnabled: TCheckBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 24
      Width = 700
      Height = 22
      Hint = #24320#21551'/'#20851#38381#20849#20139#20250#35805#26381#21153#65288#25509#25910#31471#20027#21160#36830#25509#26412#31471#20849#20139#31471#21475#65292#21475#20196#35748#35777' + '#22810#30446#24405#30333#21517#21333#65289
      Caption = #21551#29992#20849#20139#20250#35805#26381#21153
      TabOrder = 0
    end
    object edtSharePort: TW11TextBox
      Left = 130
      Top = 54
      Width = 90
      Height = 25
      Hint = #20849#20139#20250#35805' TCP '#30417#21548#31471#21475#65292#40664#35748' 7879'#65307#19981#33021#19982#25509#25910#31471#21475#25110#32593#39029#31471#21475#30456#21516
      TabOrder = 1
      Text = '7879'
    end
    object lstShareRoots: TListBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 130
      Top = 92
      Width = 520
      Height = 76
      Hint = #21487#28155#21152#22810#20010#20849#20139#30446#24405#65307#27599#20010#30446#24405#22312#36828#31471#20849#20139#39029#26174#31034#20026#20854#25991#20214#22841#21517#65288#37325#21517#33258#21160#36861#21152#24207#21495#65289
      ItemHeight = 17
      TabOrder = 2
    end
    object btnAddShareRoot: TW11Button
      Left = 660
      Top = 92
      Width = 84
      Height = 26
      Hint = #28155#21152#19968#20010#20801#35768#20849#20139#30340#30446#24405#21040#21015#34920
      Caption = #28155#21152#30446#24405'...'
      TabOrder = 3
      OnClick = btnAddShareRootClick
    end
    object btnRemoveShareRoot: TW11Button
      Left = 660
      Top = 124
      Width = 84
      Height = 26
      Hint = #20174#20849#20139#30446#24405#21015#34920#20013#31227#38500#24403#21069#36873#20013#30340#30446#24405
      Caption = #31227#38500#25152#36873
      TabOrder = 4
      OnClick = btnRemoveShareRootClick
    end
    object edtSharePass: TEdit
      Left = 130
      Top = 184
      Width = 300
      Height = 25
      Hint = #25509#25910#31471#36830#25509#20849#20139#26102#38656#36755#20837#27492#21475#20196#65307#37319#29992' SHA-256 '#25361#25112#24212#31572#65292#21475#20196#19981#20197#26126#25991#20256#36755
      TabOrder = 5
      BorderStyle = bsSingle
      Color = clWindow
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      PasswordChar = '*'
    end
    object btnShowSharePass: TW11Button
      Left = 438
      Top = 184
      Width = 60
      Height = 25
      Caption = '#26174#31034'
      TabOrder = 7
      OnClick = btnShowSharePassClick
    end
    object grpSharePerms: TGroupBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 220
      Width = 726
      Height = 140
      Caption = #35775#38382#26435#38480#65288#21246#36873#20801#35768#36828#31471#25191#34892#30340#25805#20316#65307#40664#35748#20165#21482#35835#27983#35272#19982#19979#36733#65289
      TabOrder = 6
      object chkSharePermDownload: TCheckBox
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 16
        Top = 24
        Width = 340
        Height = 22
        Enabled = False
        Caption = #27983#35272#30446#24405#19982#19979#36733#25991#20214#65288#22522#30784#21482#35835#26435#38480#65292#22266#23450#24320#21551#65289
        Checked = True
        State = cbChecked
        TabOrder = 0
      end
      object chkSharePermUpload: TCheckBox
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 16
        Top = 54
        Width = 220
        Height = 22
        Hint = #20801#35768#25509#25910#31471#19978#20256#26032#25991#20214#65288#35206#30422#24050#26377#25991#20214#38656#39069#22806#25480#26435#65289
        Caption = #20801#35768#19978#20256#26032#25991#20214
        TabOrder = 1
        OnClick = chkSharePermUploadClick
      end
      object chkSharePermOverwrite: TCheckBox
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 16
        Top = 84
        Width = 340
        Height = 22
        Hint = #20801#35768#25509#25910#31471#35206#30422#24050#23384#22312#30340#25991#20214#65307#24517#39035#21516#26102#20801#35768#19978#20256#26032#25991#20214
        Caption = #20801#35768#35206#30422#24050#26377#25991#20214#65288#38656#21516#26102#20801#35768#19978#20256#65289
        TabOrder = 2
      end
      object chkSharePermMkdir: TCheckBox
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 380
        Top = 24
        Width = 260
        Height = 22
        Hint = #20801#35768#25509#25910#31471#22312#20849#20139#30446#24405#20869#26032#24314#25991#20214#22841
        Caption = #20801#35768#26032#24314#25991#20214#22841
        TabOrder = 3
      end
      object chkSharePermRename: TCheckBox
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 380
        Top = 54
        Width = 260
        Height = 22
        Hint = #20801#35768#25509#25910#31471#22312#20849#20139#30446#24405#20869#37325#21629#21517#25991#20214#25110#25991#20214#22841
        Caption = #20801#35768#37325#21629#21517#25991#20214'/'#30446#24405
        TabOrder = 4
      end
      object chkSharePermDelete: TCheckBox
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 380
        Top = 84
        Width = 300
        Height = 22
        Hint = #20801#35768#25509#25910#31471#21024#38500#25991#20214#25110#30446#24405#65288#30446#24405#38750#31354#26102#36830#21516#20869#23481#36882#24402#21024#38500#65292#20849#20139#26681#19981#21487#21024#38500#65289
        Caption = #20801#35768#21024#38500#25991#20214'/'#30446#24405#65288#21547#38750#31354#30446#24405#65289
        TabOrder = 5
      end
    end
  end
  object lblShareHint: TLabel
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 18
    Top = 392
    Width = 740
    Height = 52
    AutoSize = False
    Caption = 
      #35828#26126#65306#20849#20139#20250#35805#37319#29992' SHA-256 '#25361#25112#24212#31572#35748#35777' + AES-256-GCM '#20998#22359#21152#23494' + SHA-256 '#25972#25991#20214#32456#39564#65307#21487#21516#26102#20849 +
      #20139#22810#20010#30446#24405#65292#25152#26377#25805#20316#20005#26684#38480#21046#22312#21508#30333#21517#21333#30446#24405#20869#65292#26410#21246#36873#30340#26435#38480#20250#34987#26381#21153#31471#30452#25509#25298#32477#65288'READ_ONLY'#65289#12290#25903#25345#37325#21629#21517#19982#36882#24402#21024#38500#38750#31354#30446#24405 +
      #65307#20849#20139#26681#30446#24405#19981#21487#21024#38500#25110#37325#21629#21517#12290
    WordWrap = True
  end
  object lblShareStatus: TLabel
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 18
    Top = 452
    Width = 740
    Height = 24
    AutoSize = False
    Caption = #24403#21069#29366#24577#65306#26410#21551#29992#20849#20139#20250#35805#12290
  end
end
