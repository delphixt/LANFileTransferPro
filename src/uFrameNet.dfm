object FrameNet: TFrameNet
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpNet: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 470
    Height = 90
    Hint = #32593#32476#31471#21475#35774#32622#12290
    Caption = #32593#32476#31471#21475
    TabOrder = 0
    object lblTcpPort: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 32
      Width = 84
      Height = 17
      Hint = 'TCP '#25509#25910#31471#21475#65307#20462#25913#21518#38656#37325#21551#25509#25910#26381#21153#12290
      Caption = #25509#25910#26381#21153#31471#21475#65306
    end
    object lblWebPort: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 250
      Top = 32
      Width = 72
      Height = 17
      Hint = #32593#39029#31471' HTTP '#31471#21475#65307#40664#35748' 8090'#12290
      Caption = #32593#39029#31471#31471#21475#65306
    end
    object edtTcpPort: TW11TextBox
      Left = 132
      Top = 28
      Width = 70
      Height = 25
      Hint = 'TCP '#25509#25910#31471#21475#21495#12290
      TabOrder = 0
      Text = '7878'
    end
    object edtWebPort: TW11TextBox
      Left = 342
      Top = 28
      Width = 70
      Height = 25
      Hint = #32593#39029#31471' HTTP '#31471#21475#21495#12290
      TabOrder = 1
      Text = '8090'
    end
  end
  object grpTransfer: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 112
    Width = 470
    Height = 90
    Hint = #20256#36755#21442#25968#35774#32622#12290
    Caption = #20256#36755#21442#25968
    TabOrder = 1
    object lblChunkSize: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 32
      Width = 100
      Height = 17
      Hint = #25968#25454#20998#22359#22823#23567#65288#23383#33410#65289#12290
      Caption = #20998#22359#22823#23567#65288'KB'#65289#65306
    end
    object lblRetryCount: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 250
      Top = 32
      Width = 60
      Height = 17
      Hint = #22833#36133#33258#21160#37325#35797#27425#25968#12290
      Caption = #33258#21160#37325#35797#65306
    end
    object lblChunkHint: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 56
      Width = 385
      Height = 17
      Hint = #20998#22359#19982#37325#35797#35828#26126#12290
      Caption = #27599#22359' 1024 KB'#65307#22359#36234#22823#21534#21520#36234#39640#12289#20869#23384#19982#37325#20256#20195#20215#36234#22823#65288'64KB-32MB'#65289
    end
    object edtChunkSize: TW11TextBox
      Left = 132
      Top = 28
      Width = 70
      Height = 25
      Hint = #27599#20010' DATA '#24103#30340#20998#22359#23383#33410#25968#65307#36234#22823#21534#21520#36234#39640#20294#20869#23384#21344#29992#22686#21152#12290
      TabOrder = 0
      Text = '1024'
    end
    object edtRetryCount: TW11TextBox
      Left = 342
      Top = 28
      Width = 70
      Height = 25
      Hint = #22833#36133#21518#33258#21160#37325#35797#27425#25968#65307#37197#21512#26029#28857#32493#20256#12290
      TabOrder = 1
      Text = '2'
    end
  end
end
