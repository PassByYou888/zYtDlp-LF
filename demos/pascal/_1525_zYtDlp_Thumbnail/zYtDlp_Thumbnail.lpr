program zYtDlp_Thumbnail;
{ _1525_zYtDlp_Thumbnail - LCL GUI thumbnail grabber + preview for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpThumbnail.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Thumbnail';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpThumbnail, frmYtDlpThumbnail);
  Application.Run;
end.