program zYtDlp_Formats;
{ _1521_zYtDlp_Formats - LCL GUI format explorer for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpFormats.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Formats';
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpFormats, frmYtDlpFormats);
  Application.Run;
end.