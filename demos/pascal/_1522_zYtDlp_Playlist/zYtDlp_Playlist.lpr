program zYtDlp_Playlist;
{ _1522_zYtDlp_Playlist - LCL GUI playlist / batch explorer for zYtDlp-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zYtDlpPlaylist.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zYtDlp-LF Playlist';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmYtDlpPlaylist, frmYtDlpPlaylist);
  Application.Run;
end.