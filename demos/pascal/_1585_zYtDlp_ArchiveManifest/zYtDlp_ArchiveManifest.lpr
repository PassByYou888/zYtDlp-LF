program zYtDlp_ArchiveManifest;
{ ============================================================================
  _1585_zYtDlp_ArchiveManifest - LCL GUI demo for the zYtDlp-LF service (ipc:ytdlp).

  Layout lives in zYtDlpArchiveManifest.Form.lfm and is paired with zYtDlpArchiveManifest.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpArchiveManifest.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := '_1585_zYtDlp_ArchiveManifest';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmzYtDlpArchiveManifest, frmzYtDlpArchiveManifest);
  Application.Run;
end.
