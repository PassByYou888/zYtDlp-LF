program zYtDlp_QualityPlanner;
{ ============================================================================
  _1587_zYtDlp_QualityPlanner - LCL GUI demo for the zYtDlp-LF service (ipc:ytdlp).

  Layout lives in zYtDlpQualityPlanner.Form.lfm and is paired with zYtDlpQualityPlanner.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpQualityPlanner.Form;

begin
  Application.Scaled := False;
  Application.Title := '_1587_zYtDlp_QualityPlanner';
  Application.Initialize;
  Application.CreateForm(TfrmzYtDlpQualityPlanner, frmzYtDlpQualityPlanner);
  Application.Run;
end.
