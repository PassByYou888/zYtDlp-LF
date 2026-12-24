program zYtDlp_Downloader;
{ _1523_zYtDlp_Downloader - LCL GUI video download workbench for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpDownloader.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Downloader';
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpDownloader, frmYtDlpDownloader);
  Application.Run;
end.