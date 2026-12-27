program zYtDlp_DanmakuDigest;
{ ============================================================================
  _1586_zYtDlp_DanmakuDigest - LCL GUI demo for the zYtDlp-LF service (ipc:ytdlp).

  Layout lives in zYtDlpDanmakuDigest.Form.lfm and is paired with zYtDlpDanmakuDigest.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpDanmakuDigest.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := '_1586_zYtDlp_DanmakuDigest';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmzYtDlpDanmakuDigest, frmzYtDlpDanmakuDigest);
  Application.Run;
end.
