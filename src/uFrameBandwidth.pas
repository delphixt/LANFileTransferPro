unit uFrameBandwidth;

{ 带宽限制设置框架
  V0.9：设置页改为「左侧树状分支 + 右侧 Frame 框架」结构，
  本 Frame 作为对应设置分支的页面容器（内容控件由主窗体在运行时装入）。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs;

type
  TFrameBandwidth = class(TFrame)
  private
  public
  end;

implementation

{$R *.dfm}

end.
