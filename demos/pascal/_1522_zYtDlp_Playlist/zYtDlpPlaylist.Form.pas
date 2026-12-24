unit zYtDlpPlaylist.Form;
{ zYtDlpPlaylist.Form - playlist / batch entries explorer for zYtDlp-LF.
  Layout lives in zYtDlpPlaylist.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json,
  YtDlp.Types, YtDlp.Json, YtDlp.Protocol, YtDlp.Facade, YtDlpDemo.Kit;

type
  TfrmYtDlpPlaylist = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl1: TLabel;
    edtUrl1: TEdit;
    lblUrl2: TLabel;
    edtUrl2: TEdit;
    lblUrl3: TLabel;
    edtUrl3: TEdit;
    chkFlat: TCheckBox;
    btnRun: TButton;
    lblStatus: TLabel;
    memLog: TMemo;
    tmrAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnRunClick(Sender: TObject);
    procedure tmrAutoTimer(Sender: TObject);
  private
    FFacade: TYtDlpFacade;
    FAuto, FRunning, FLastOk: Boolean;
    FBase, FJsonPath, FLogPath, FShotPath: string;
    FLog: TStringList;
    FLastSummary: string;
    procedure AppendLog(const S: string);
    procedure SetStatus(const S: string);
    procedure LogEntries(const JsonText: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmYtDlpPlaylist: TfrmYtDlpPlaylist;

implementation

{$R *.lfm}

procedure TfrmYtDlpPlaylist.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmYtDlpPlaylist.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmYtDlpPlaylist.LogEntries(const JsonText: string);
var
  root: TZ_JsonObject;
  arr: TZ_JsonArray;
  obj: TZ_JsonObject;
  i: Integer;
  dur: Double;
begin
  if Trim(JsonText) = '' then Exit;
  root := YTDLPParseText(TPascalString('{"a":' + JsonText + '}'));
  try
    if root = nil then Exit;
    arr := YTDLPArr(root, 'a');
    if arr = nil then Exit;
    for i := 0 to arr.Count - 1 do
    begin
      obj := arr.O[i];
      if obj = nil then Continue;
      dur := YTDLPGetF(obj, 'duration', 0);
      AppendLog(Format('%2d. %s  [%.1fs]  <%s>', [i + 1, YTDLPGetS(obj, 'title').Text, dur, YTDLPGetS(obj, 'extractor').Text]));
      AppendLog('    ' + YTDLPGetS(obj, 'url').Text);
    end;
  finally
    if root <> nil then DisposeObject(root);
  end;
end;

procedure TfrmYtDlpPlaylist.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl1.Text := CmdValue('url1', 'https://www.w3schools.com/html/mov_bbb.mp4');
  edtUrl2.Text := CmdValue('url2', 'https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4');
  edtUrl3.Text := CmdValue('url3', 'https://www.bilibili.com/video/BV1GJ411x7h7');
  chkFlat.Checked := CmdValue('flat', '0') = '1';
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TYtDlpFacade.Create(FBase, YTDLP_DEFAULT_ENDPOINT, True);
  AppendLog('zYtDlp-LF Playlist 已启动；端点 ipc:ytdlp；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备展开批次…'); end
  else SetStatus('就绪：填写 URL 后展开');
end;

procedure TfrmYtDlpPlaylist.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmYtDlpPlaylist.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmYtDlpPlaylist.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmYtDlpPlaylist.RunWork: Boolean;
var
  extra: string;
  info: TYtDlpServiceInfo;
  r: TYtDlpPlaylistResult;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    FLastOk := False; FLastSummary := '';
    extra := '{"urls":["' + Trim(edtUrl1.Text) + '","' + Trim(edtUrl2.Text) + '","' + Trim(edtUrl3.Text) + '"],"max_items":30';
    if chkFlat.Checked then extra := extra + ',"flat_playlist":true' else extra := extra + ',"flat_playlist":false';
    extra := extra + '}';
    AppendLog('--- 展开批次：urls=3 flat=' + BoolToStr(chkFlat.Checked, True));
    SetStatus('连接 zYtDlp-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    SetStatus('读取条目列表…');
    r := FFacade.Playlist(TPascalString(extra));
    ok := r.Ok and (r.EntriesCount > 0) and (r.OkSources > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      AppendLog('entries：' + r.Summary);
      AppendLog('条目原始 JSON（每个条目一行）：');
      AppendLog(StringReplace(r.EntriesJson.Text, '},', '},' + #10, [rfReplaceAll]));
    end
    else AppendLog('失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('条目就绪：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmYtDlpPlaylist.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.