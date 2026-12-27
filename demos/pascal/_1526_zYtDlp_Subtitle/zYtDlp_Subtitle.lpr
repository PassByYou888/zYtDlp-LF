program zYtDlp_Subtitle;
{ _1526_zYtDlp_Subtitle - LCL GUI subtitle / danmaku extractor for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpSubtitle.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Subtitle';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpSubtitle, frmYtDlpSubtitle);
  Application.Run;
end.