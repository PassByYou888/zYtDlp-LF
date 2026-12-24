unit zYtDlpDownloader.Form;
{ zYtDlpDownloader.Form - video download workbench for zYtDlp-LF.
  Layout lives in zYtDlpDownloader.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  YtDlp.Types, YtDlp.Blob, YtDlp.Facade, YtDlpDemo.Kit;

type
  TfrmYtDlpDownloader = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    btnRun: TButton;
    lblFormat: TLabel;
    cboFormat: TComboBox;
    lblName: TLabel;
    edtName: TEdit;
    chkThumb: TCheckBox;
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
  frmYtDlpDownloader: TfrmYtDlpDownloader;

implementation

{$R *.lfm}

procedure TfrmYtDlpDownloader.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmYtDlpDownloader.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmYtDlpDownloader.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.w3schools.com/html/mov_bbb.mp4');
  cboFormat.ItemIndex := StrToIntDef(CmdValue('format', '0'), 0);
  if (cboFormat.ItemIndex < 0) or (cboFormat.ItemIndex >= cboFormat.Items.Count) then cboFormat.ItemIndex := 0;
  edtName.Text := CmdValue('name', 'yt_demo');
  chkThumb.Checked := CmdValue('thumb', '0') = '1';
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TYtDlpFacade.Create(FBase, YTDLP_DEFAULT_ENDPOINT, True);
  AppendLog('zYtDlp-LF Downloader 已启动；端点 ipc:ytdlp；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备下载…'); end
  else SetStatus('就绪：选择格式策略后下载');
end;

procedure TfrmYtDlpDownloader.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmYtDlpDownloader.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmYtDlpDownloader.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmYtDlpDownloader.RunWork: Boolean;
var
  url, extra, nm: string;
  info: TYtDlpServiceInfo;
  r: TYtDlpDownloadResult;
  view: TYtDlpBlobView;
  bytes: TBytes;
  hex: string;
  i: Integer;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text);
    FLastOk := False; FLastSummary := '';
    FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
    case cboFormat.ItemIndex of
      1: extra := '{"format":"bestvideo[height<=720][ext=mp4]+bestaudio[ext=m4a]/best[height<=720][ext=mp4]/best","merge_output_format":"mp4"';
      2: extra := '{"format":"bestvideo[height<=1080][ext=mp4]+bestaudio[ext=m4a]/best[height<=1080][ext=mp4]/best","merge_output_format":"mp4"';
      3: extra := '{"format":"best[ext=mp4]/best"';
    else extra := '{"format":"best"';
    end;
    if Trim(edtName.Text) <> '' then extra := extra + ',"output_name":"' + Trim(edtName.Text) + '"';
    if chkThumb.Checked then extra := extra + ',"write_thumbnail":true';
    extra := extra + '}';
    AppendLog('--- 下载视频：' + url + '  策略=' + cboFormat.Text);
    SetStatus('连接 zYtDlp-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    AppendLog('参数：' + extra);
    SetStatus('下载并合并中，请稍候（最长 5 分钟）…');
    r := FFacade.DownloadUrl(url, TPascalString(extra));
    ok := r.Ok and (r.FilesCount > 0) and (r.FileRef.Size > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      FFirstPath := r.FileRef.Path; FFirstSha := r.FileRef.Sha256; FFirstSize := r.FileRef.Size;
      AppendLog('保存成功：job=' + r.JobId);
      AppendLog('标题：' + r.Title);
      AppendLog('文件：' + r.FileRef.Name + '  ' + IntToStr(r.FileRef.Size) + ' 字节');
      AppendLog('SHA-256：' + r.FileRef.Sha256);
      AppendLog('路径：' + r.FileRef.Path);
      view := TYtDlpBlobView.Create;
      try
        if view.Open(r.FileRef.Path.Text) then
        begin
          AppendLog(Format('零拷贝 mmap 预览：mapped=%s size=%d', [BoolToStr(view.IsMapped, True), view.Size]));
          AppendLog('--- 头部 32 字节（十六进制，MP4 魔数 ftyp）---');
          bytes := view.Bytes;
          hex := '';
          for i := 0 to High(bytes) do
          begin
            if i >= 32 then Break;
            hex := hex + IntToHex(bytes[i], 2) + ' ';
          end;
          AppendLog(hex);
        end
        else AppendLog('mmap 打开失败：' + r.FileRef.Path.Text);
      finally
        view.Free;
      end;
    end
    else AppendLog('失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('下载完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmYtDlpDownloader.SaveEvidence;
var detail, json, pathEsc: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  pathEsc := StringReplace(FFirstPath, '\', '\\', [rfReplaceAll]);
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"file":' + JsonQuote(pathEsc) + ',"sha256":' + JsonQuote(FFirstSha) +
    ',"size":' + IntToStr(FFirstSize) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.