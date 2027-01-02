object FrameSecurity: TFrameSecurity
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpSecurity: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 740
    Height = 160
    Hint = #23433#20840#35774#32622#12290
    Caption = #23433#20840#35774#32622
    TabOrder = 2
    object lblPasswordDefault: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 56
      Width = 96
      Height = 17
      Hint = #40664#35748#21152#23494#23494#30721#12290
      Caption = #20256#36755#23494#30721#65288#21152#23494#65289
    end
    object btnSetShowPwd: TW11Button
      Left = 685
      Top = 51
      Width = 48
      Height = 25
      Hint = #28857#20987#26174#31034'/'#38544#34255#23494#30721#12290
      Caption = #26174#31034
      TabOrder = 2
      OnClick = btnSetShowPwdClick
    end
    object chkCryptoDefault: TCheckBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 28
      Width = 240
      Height = 22
      Hint = #40664#35748#21551#29992#21152#23494#20256#36755#12290
      Caption = #40664#35748#21551#29992#21152#23494#20256#36755
      TabOrder = 0
      OnClick = chkCryptoDefaultClick
    end
    object edtPasswordDefault: TEdit
      Left = 132
      Top = 52
      Width = 545
      Height = 25
      Hint = #40664#35748#21152#23494#23494#30721#65307#20004#31471#38656#19968#33268#12290
      TabOrder = 1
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
    object lblPasswordUsage: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 86
      Width = 708
      Height = 62
      AutoSize = False
      Caption = #29992#36884#65306#24120#35268#21457#36865#47#25509#25910#30340#36830#25509#21475#20196#35748#35777#65307#21551#29992#23494#23494#26102#20316#20026' AES-256-GCM '#23494#38051#28351#30001#21306#21046#24230#65307#32593#39029#26725#25509#19979#36733#47#19978#20256#35774#32622#20063#38656#27492#21475#20196#12290#20004#31471#24517#39045#19968#33268#65307#36828#31471#20849#20139#21478#29992#20849#20139#35775#38382#21475#20196#12290
      WordWrap = True
    end
  end
end
