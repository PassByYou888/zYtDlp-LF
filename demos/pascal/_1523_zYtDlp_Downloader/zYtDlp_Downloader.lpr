program zYtDlp_Downloader;
{ _1523_zYtDlp_Downloader - LCL GUI video download workbench for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpDownloader.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Downloader';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpDownloader, frmYtDlpDownloader);
  Application.Run;
end.