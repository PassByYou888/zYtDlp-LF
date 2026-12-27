program zYtDlp_Info;
{ _1520_zYtDlp_Info - LCL GUI metadata inspector for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpInfo.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Info';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpInfo, frmYtDlpInfo);
  Application.Run;
end.