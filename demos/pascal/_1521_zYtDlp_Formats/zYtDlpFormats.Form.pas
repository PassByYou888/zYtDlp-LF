unit zYtDlpFormats.Form;
{ zYtDlpFormats.Form - format explorer for zYtDlp-LF.
  Layout lives in zYtDlpFormats.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json,
  YtDlp.Types, YtDlp.Json, YtDlp.Protocol, YtDlp.Facade, YtDlpDemo.Kit;

type
  TfrmYtDlpFormats = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    lblFilter: TLabel;
    cboFilter: TComboBox;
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
    procedure LogFormats(const JsonText: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmYtDlpFormats: TfrmYtDlpFormats;

implementation

{$R *.lfm}

procedure TfrmYtDlpFormats.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmYtDlpFormats.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmYtDlpFormats.LogFormats(const JsonText: string);
var
  root: TZ_JsonObject;
  arr: TZ_JsonArray;
  obj: TZ_JsonObject;
  i: Integer;
  size: Int64;
  line: string;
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
      size := YTDLPGetI64(obj, 'filesize', 0);
      if size <= 0 then size := YTDLPGetI64(obj, 'filesize_approx', 0);
      line := Format('%-8s %-5s %-11s %-7s v=%-10s a=%-10s %8d B', [
        YTDLPGetS(obj, 'format_id').Text,
        YTDLPGetS(obj, 'ext').Text,
        YTDLPGetS(obj, 'resolution').Text,
        YTDLPGetS(obj, 'format_note').Text,
        Copy(YTDLPGetS(obj, 'vcodec').Text, 1, 10),
        Copy(YTDLPGetS(obj, 'acodec').Text, 1, 10),
        size]);
      AppendLog(line);
    end;
  finally
    if root <> nil then DisposeObject(root);
  end;
end;

procedure TfrmYtDlpFormats.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.bilibili.com/video/BV1GJ411x7h7');
  cboFilter.ItemIndex := StrToIntDef(CmdValue('filter', '0'), 0);
  if (cboFilter.ItemIndex < 0) or (cboFilter.ItemIndex >= cboFilter.Items.Count) then cboFilter.ItemIndex := 0;
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TYtDlpFacade.Create(FBase, YTDLP_DEFAULT_ENDPOINT, True);
  AppendLog('zYtDlp-LF Formats 已启动；端点 ipc:ytdlp；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备扫描格式…'); end
  else SetStatus('就绪：选择筛选条件后扫描');
end;

procedure TfrmYtDlpFormats.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmYtDlpFormats.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmYtDlpFormats.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmYtDlpFormats.RunWork: Boolean;
var
  url, extra: string;
  info: TYtDlpServiceInfo;
  r: TYtDlpFormatsResult;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text);
    FLastOk := False; FLastSummary := '';
    case cboFilter.ItemIndex of
      1: extra := '{"video_only":true,"limit":200}';
      2: extra := '{"audio_only":true,"limit":200}';
      3: extra := '{"combined":true,"limit":200}';
      4: extra := '{"max_height":720,"limit":200}';
    else extra := '{"limit":200}';
    end;
    AppendLog('--- 扫描格式：' + url + '  筛选=' + cboFilter.Text);
    SetStatus('连接 zYtDlp-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    SetStatus('枚举格式列表…');
    r := FFacade.FormatsUrl(url, TPascalString(extra));
    ok := r.Ok and (r.FormatsTotal > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      AppendLog('标题：' + r.Title);
      AppendLog('推荐组合：' + r.RecommendedFormat + '    默认：' + r.DefaultFormat);
      AppendLog('格式原始 JSON（每个条目一行）：');
      AppendLog(StringReplace(r.FormatsJson.Text, '},', '},' + #10, [rfReplaceAll]));
      AppendLog('formats：' + r.Summary);
    end
    else AppendLog('失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('格式就绪：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmYtDlpFormats.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"filter":' + JsonQuote(cboFilter.Text) +
    ',"summary":' + JsonQuote(FLastSummary) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.