object FrameAbout: TFrameAbout
  Left = 0
  Top = 0
  Width = 776
  Height = 552
  Color = clBtnFace
  ParentColor = False
  object grpAbout: TGroupBox
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 12
    Top = 12
    Width = 470
    Height = 220
    Hint = #29256#26412#19982#25216#26415#35828#26126
    Caption = #20851#20110
    TabOrder = 3
    object lblAboutName: TLabel
      Left = 16
      Top = 24
      Width = 438
      Height = 26
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 14662926
      Font.Height = -18
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblAboutLine1: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 56
      Width = 438
      Height = 34
      AutoSize = False
      Caption = #28857#23545#28857#20256#36755#25991#20214'/'#25991#20214#22841#65306'AES-256-GCM '#21152#23494#12289#26029#28857#32493#20256#12289'SHA-256 '#26657#39564
      WordWrap = True
    end
    object lblAboutLine2: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 96
      Width = 438
      Height = 34
      AutoSize = False
      Caption = #21327#35758' LANTCP v1.0 over TCP'#65288'Indy'#65289#65307#20849#20139#20250#35805#25903#25345#22810#30446#24405'/'#37325#21629#21517'/'#36882#24402#21024#38500#65307#35774#32622#39029#26641#29366#20998#25903' + Frame'
      WordWrap = True
    end
    object lblAboutAuthor: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 138
      Width = 438
      Height = 20
      AutoSize = False
      Caption = #20316#32773#65306#23547#26376
    end
    object lblAboutSource: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 162
      Width = 438
      Height = 20
      AutoSize = False
      Caption = #28304#30721#22320#22336#65306'github.com/delphixt/LANFileTransferPro'
    end
    object btnHelpDoc2: TW11Button
      Left = 16
      Top = 188
      Width = 130
      Height = 26
      Hint = #25171#24320#24110#21161#25991#26723
      Caption = #25171#24320#24110#21161#25991#26723
      TabOrder = 0
      OnClick = btnHelpDocClick
    end
  end
end
