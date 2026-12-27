program zYtDlp_AudioPlanner;
{ ============================================================================
  _1588_zYtDlp_AudioPlanner - LCL GUI demo for the zYtDlp-LF service (ipc:ytdlp).

  Layout lives in zYtDlpAudioPlanner.Form.lfm and is paired with zYtDlpAudioPlanner.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpAudioPlanner.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := '_1588_zYtDlp_AudioPlanner';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmzYtDlpAudioPlanner, frmzYtDlpAudioPlanner);
  Application.Run;
end.
