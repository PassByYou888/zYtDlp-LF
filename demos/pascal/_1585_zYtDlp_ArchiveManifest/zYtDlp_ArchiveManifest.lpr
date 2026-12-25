program zYtDlp_ArchiveManifest;
{ ============================================================================
  _1585_zYtDlp_ArchiveManifest - LCL GUI demo for the zYtDlp-LF service (ipc:ytdlp).

  Layout lives in zYtDlpArchiveManifest.Form.lfm and is paired with zYtDlpArchiveManifest.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpArchiveManifest.Form;

begin
  Application.Scaled := False;
  Application.Title := '_1585_zYtDlp_ArchiveManifest';
  Application.Initialize;
  Application.CreateForm(TfrmzYtDlpArchiveManifest, frmzYtDlpArchiveManifest);
  Application.Run;
end.
