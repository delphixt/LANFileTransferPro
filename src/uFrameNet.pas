unit uFrameNet;

{ 网络与传输设置框架：承载网络端口与传输参数控件
  V0.9：设置页改为「左侧树状分支 + 右侧 Frame 框架」结构，
  本 Frame 作为对应设置分支的页面容器（内容控件由主窗体在运行时装入）。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs;

type
  TFrameNet = class(TFrame)
  private
  public
  end;

implementation

{$R *.dfm}

end.
