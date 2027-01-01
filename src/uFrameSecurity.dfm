object FrameSecurity: TFrameSecurity
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpSecurity: TGroupBox
    Left = 12
    Top = 12
    Width = 470
    Height = 90
    Hint = #23433#20840#35774#32622#12290
    Caption = #23433#20840#35774#32622
    TabOrder = 2
    object lblPasswordDefault: TLabel
      Left = 16
      Top = 56
      Width = 96
      Height = 17
      Hint = #40664#35748#21152#23494#23494#30721#12290
      Caption = #20256#36755#23494#30721#65288#21152#23494#65289
    end
    object btnSetShowPwd: TW11Button
      Left = 418
      Top = 51
      Width = 23
      Height = 22
      Hint = #28857#20987#26174#31034'/'#38544#34255#23494#30721#12290
      Caption = 'V'
      TabOrder = 2
      OnClick = btnSetShowPwdClick
    end
    object chkCryptoDefault: TW11CheckBox
      Left = 16
      Top = 28
      Width = 220
      Height = 17
      Hint = #40664#35748#21551#29992#21152#23494#20256#36755#12290
      Caption = #40664#35748#21551#29992#21152#23494#20256#36755
      TabOrder = 0
      OnClick = chkCryptoDefaultClick
    end
    object edtPasswordDefault: TEdit
      Left = 132
      Top = 52
      Width = 280
      Height = 25
      Hint = #40664#35748#21152#23494#23494#30721#65307#20004#31471#38656#19968#33268#12290
      PasswordChar = '*'
      TabOrder = 1
    end
  end
end
