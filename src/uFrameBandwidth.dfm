object FrameBandwidth: TFrameBandwidth
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpBandwidth: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 470
    Height = 138
    Hint = #24102#23485#38480#21046#35774#32622#12290
    Caption = #24102#23485#38480#21046#65288'0 '#25110#30041#31354' = '#19981#38480#36895#65289
    TabOrder = 6
    object lblSendLimit: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 142
      Top = 30
      Width = 111
      Height = 17
      Hint = #21457#36865#38480#36895#65288'KB/s'#65289#12290
      Caption = #21457#36865#19978#38480#65288'KB/s'#65289#65306
    end
    object lblRecvLimit: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 142
      Top = 60
      Width = 111
      Height = 17
      Hint = #25509#25910#38480#36895#65288'KB/s'#65289#12290
      Caption = #25509#25910#19978#38480#65288'KB/s'#65289#65306
    end
    object lblBandwidthHint: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 92
      Width = 440
      Height = 34
      Hint = #38480#36895#35828#26126#65306#21482#24433#21709#26412#26426#65292#19981#24433#21709#23545#31471#12290
      AutoSize = False
      Caption = #21457#36865#31471#19982#25509#25910#31471#21508#33258#29420#31435#38480#36895#65307#22635' 0 '#34920#31034#19981#38480#36895#12290#38480#36895#20250#25289#38271#20256#36755#26102#38388#65292#20294#21487#36991#20813#21344#28385#25972#26465#38142#36335#24433#21709' FTP '#31561#20854#20182#36719#20214#12290
      WordWrap = True
    end
    object chkLimitSend: TCheckBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 28
      Width = 118
      Height = 22
      Hint = #38480#21046#21457#36865#36895#29575#12290
      Caption = #38480#21046#21457#36865#36895#24230
      TabOrder = 0
      OnClick = chkLimitClick
    end
    object edtSendLimit: TW11TextBox
      Left = 268
      Top = 26
      Width = 70
      Height = 25
      Hint = #21457#36865#38480#36895#20540#65292#21333#20301' KB/s'#65307'0 '#34920#31034#19981#38480#12290
      TabOrder = 1
      Text = '0'
    end
    object chkLimitRecv: TCheckBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 58
      Width = 118
      Height = 22
      Hint = #38480#21046#25509#25910#36895#29575#12290
      Caption = #38480#21046#25509#25910#36895#24230
      TabOrder = 2
      OnClick = chkLimitClick
    end
    object edtRecvLimit: TW11TextBox
      Left = 268
      Top = 56
      Width = 70
      Height = 25
      Hint = #25509#25910#38480#36895#20540#65292#21333#20301' KB/s'#65307'0 '#34920#31034#19981#38480#12290
      TabOrder = 3
      Text = '0'
    end
  end
end
