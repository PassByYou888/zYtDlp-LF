program zYtDlp_Formats;
{ _1521_zYtDlp_Formats - LCL GUI format explorer for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpFormats.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Formats';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpFormats, frmYtDlpFormats);
  Application.Run;
end.