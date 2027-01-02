object FrameUi: TFrameUi
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpDonePrompt: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 460
    Height = 52
    Caption = #23436#25104#20219#21153#25552#31034
    TabOrder = 9
    object rbPromptToast: TRadioButton
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 14
      Top = 22
      Width = 210
      Height = 22
      Hint = 'Toast '#36731#25552#31034#65288#28857#20987#25110#25353' Esc '#20851#38381#65289#65306#38750#24120#39547#65292#24517#39045#28857#20987#25110#25353' Esc '#25165#20851#38381#12290
      Caption = 'Toast '#36731#25552#31034
      Checked = True
      TabOrder = 0
    end
    object rbPromptDialog: TRadioButton
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 232
      Top = 22
      Width = 215
      Height = 22
      Hint = #24377#31383#25552#31034#65288'MessageBox'#65289#65306#38656#25163#21160#28857#20987#30830#23450#20851#38381#12290
      Caption = #24377#31383#25552#31034
      TabOrder = 1
    end
  end
  object chkTaskbarProgress: TCheckBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 16
    Top = 78
    Width = 490
    Height = 22
    Hint = #24320#21551#21518' Windows '#20219#21153#26639#22270#26631#19978#26174#31034#21457#36865'/'#25509#25910#24635#36827#24230#65307#20851#38381#21017#19981#26174#31034#12290
    Checked = True
    Caption = #22312#20219#21153#26639#22270#26631#26174#31034#20256#36755#36827#24230
    TabOrder = 8
  end
end
