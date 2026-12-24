unit zYtDlpAudio.Form;
{ zYtDlpAudio.Form - audio extraction workbench for zYtDlp-LF.
  Layout lives in zYtDlpAudio.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  YtDlp.Types, YtDlp.Blob, YtDlp.Facade, YtDlpDemo.Kit;

type
  TfrmYtDlpAudio = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    btnRun: TButton;
    lblFormat: TLabel;
    cboFormat: TComboBox;
    lblQuality: TLabel;
    edtQuality: TEdit;
    lblName: TLabel;
    edtName: TEdit;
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
    FLastSummary, FFirstPath, FFirstSha: string;
    FFirstSize: Int64;
    procedure AppendLog(const S: string);
    procedure SetStatus(const S: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmYtDlpAudio: TfrmYtDlpAudio;

implementation

{$R *.lfm}

procedure TfrmYtDlpAudio.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmYtDlpAudio.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmYtDlpAudio.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.w3schools.com/html/mov_bbb.mp4');
  cboFormat.ItemIndex := StrToIntDef(CmdValue('afmt', '0'), 0);
  if (cboFormat.ItemIndex < 0) or (cboFormat.ItemIndex >= cboFormat.Items.Count) then cboFormat.ItemIndex := 0;
  edtQuality.Text := CmdValue('quality', '128');
  edtName.Text := CmdValue('name', 'yt_audio');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TYtDlpFacade.Create(FBase, YTDLP_DEFAULT_ENDPOINT, True);
  AppendLog('zYtDlp-LF Audio 已启动；端点 ipc:ytdlp；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备提取音频…'); end
  else SetStatus('就绪：选择格式后提取');
end;

procedure TfrmYtDlpAudio.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmYtDlpAudio.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmYtDlpAudio.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmYtDlpAudio.RunWork: Boolean;
var
  url, extra: string;
  info: TYtDlpServiceInfo;
  r: TYtDlpDownloadResult;
  view: TYtDlpBlobView;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text);
    FLastOk := False; FLastSummary := '';
    FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
    extra := '{"audio_format":"' + cboFormat.Text + '","audio_quality":"' + Trim(edtQuality.Text) + '"';
    if Trim(edtName.Text) <> '' then extra := extra + ',"output_name":"' + Trim(edtName.Text) + '"';
    extra := extra + '}';
    AppendLog('--- 提取音频：' + url + '  格式=' + cboFormat.Text + ' 音质=' + Trim(edtQuality.Text));
    SetStatus('连接 zYtDlp-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    AppendLog('参数：' + extra);
    SetStatus('提取并转码中，请稍候（最长 5 分钟）…');
    r := FFacade.AudioUrl(url, TPascalString(extra));
    ok := r.Ok and (r.FilesCount > 0) and (r.FileRef.Size > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      FFirstPath := r.FileRef.Path; FFirstSha := r.FileRef.Sha256; FFirstSize := r.FileRef.Size;
      AppendLog('保存成功：job=' + r.JobId);
      AppendLog('标题：' + r.Title);
      AppendLog('模式：' + r.Mode + '  音频格式：' + r.AudioFormat + '  请求格式：' + r.RequestedFormat);
      AppendLog('文件：' + r.FileRef.Name + '  ' + IntToStr(r.FileRef.Size) + ' 字节');
      AppendLog('SHA-256：' + r.FileRef.Sha256);
      AppendLog('路径：' + r.FileRef.Path);
      view := TYtDlpBlobView.Create;
      try
        if view.Open(r.FileRef.Path.Text) then
          AppendLog(Format('零拷贝 mmap 预览：mapped=%s size=%d（媒体文件，仅展示头部十六进制字节）', [BoolToStr(view.IsMapped, True), view.Size]));
      finally
        view.Free;
      end;
    end
    else AppendLog('失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('音频就绪：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmYtDlpAudio.SaveEvidence;
var detail, json, pathEsc: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  pathEsc := StringReplace(FFirstPath, '\', '\\', [rfReplaceAll]);
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"format":' + JsonQuote(cboFormat.Text) +
    ',"summary":' + JsonQuote(FLastSummary) + ',"file":' + JsonQuote(pathEsc) +
    ',"sha256":' + JsonQuote(FFirstSha) + ',"size":' + IntToStr(FFirstSize) +
    ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.