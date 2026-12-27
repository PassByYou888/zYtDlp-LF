program zYtDlp_Audio;
{ _1524_zYtDlp_Audio - LCL GUI audio extraction workbench for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpAudio.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Audio';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpAudio, frmYtDlpAudio);
  Application.Run;
end.