unit zYtDlpThumbnail.Form;
{ zYtDlpThumbnail.Form - thumbnail grabber + preview for zYtDlp-LF.
  Layout lives in zYtDlpThumbnail.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  YtDlp.Types, YtDlp.Facade, YtDlpDemo.Kit;

type
  TfrmYtDlpThumbnail = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    lblMax: TLabel;
    cboMax: TComboBox;
    btnRun: TButton;
    lblStatus: TLabel;
    pnlImage: TPanel;
    imgPreview: TImage;
    memLog: TMemo;
    tmrAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnRunClick(Sender: TObject);
    procedure tmrAutoTimer(Sender: TObject);
  private
    FFacade: TYtDlpFacade;
    FAuto, FRunning, FLastOk, FImageLoaded: Boolean;
    FBase, FJsonPath, FLogPath, FShotPath: string;
    FLog: TStringList;
    FLastSummary, FFirstPath, FFirstSha, FImgSize: string;
    FFirstSize: Int64;
    procedure AppendLog(const S: string);
    procedure SetStatus(const S: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmYtDlpThumbnail: TfrmYtDlpThumbnail;

implementation

{$R *.lfm}

procedure TfrmYtDlpThumbnail.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmYtDlpThumbnail.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmYtDlpThumbnail.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FImageLoaded := False;
  FLastSummary := ''; FFirstPath := ''; FFirstSha := ''; FImgSize := ''; FFirstSize := 0;
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.bilibili.com/video/BV1GJ411x7h7');
  cboMax.ItemIndex := StrToIntDef(CmdValue('max', '0'), 0);
  if (cboMax.ItemIndex < 0) or (cboMax.ItemIndex >= cboMax.Items.Count) then cboMax.ItemIndex := 0;
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TYtDlpFacade.Create(FBase, YTDLP_DEFAULT_ENDPOINT, True);
  AppendLog('zYtDlp-LF Thumbnail 已启动；端点 ipc:ytdlp；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备抓取缩略图…'); end
  else SetStatus('就绪：输入视频地址后抓取');
end;

procedure TfrmYtDlpThumbnail.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmYtDlpThumbnail.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  // Let LCL paint the loaded bitmap before the screenshot.
  Application.ProcessMessages; Sleep(700); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmYtDlpThumbnail.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmYtDlpThumbnail.RunWork: Boolean;
var
  url, extra: string;
  info: TYtDlpServiceInfo;
  r: TYtDlpThumbnailResult;
  ok: Boolean;
  maxN: Integer;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text);
    FLastOk := False; FLastSummary := ''; FImageLoaded := False; FImgSize := '';
    FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
    maxN := 1;
    case cboMax.ItemIndex of
      1: maxN := 3;
      2: maxN := 5;
    end;
    extra := '{"max_thumbnails":' + IntToStr(maxN) + '}';
    AppendLog('--- 抓取缩略图：' + url + '  max=' + IntToStr(maxN));
    SetStatus('连接 zYtDlp-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    SetStatus('下载缩略图…');
    r := FFacade.ThumbnailUrl(url, TPascalString(extra));
    ok := r.Ok and (r.FirstSize > 0) and (Trim(r.FirstPath.Text) <> '');
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      FFirstPath := r.FirstPath; FFirstSha := r.FirstSha256; FFirstSize := r.FirstSize;
      AppendLog('job=' + r.JobId + '  标题=' + r.Title);
      AppendLog('缩略图总数=' + IntToStr(r.ThumbnailsTotal) + '  已下载=' + IntToStr(r.DownloadedCount));
      AppendLog('文件：' + r.FirstName + '  ' + IntToStr(r.FirstSize) + ' 字节  扩展名=' + r.FirstExt);
      AppendLog('SHA-256：' + r.FirstSha256);
      AppendLog('路径：' + r.FirstPath);
      try
        imgPreview.Picture.LoadFromFile(r.FirstPath.Text);
        FImageLoaded := imgPreview.Picture.Width > 0;
        FImgSize := IntToStr(imgPreview.Picture.Width) + 'x' + IntToStr(imgPreview.Picture.Height);
        AppendLog('界面预览：加载成功 ' + FImgSize + ' 像素');
      except on e: Exception do AppendLog('预览失败：' + e.Message); end;
    end
    else AppendLog('失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok and FImageLoaded;
    if FLastOk then begin SetStatus('封面就绪：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := FLastOk;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmYtDlpThumbnail.SaveEvidence;
var detail, json, pathEsc: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  pathEsc := StringReplace(FFirstPath, '\', '\\', [rfReplaceAll]);
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"image_loaded":' + BoolToStr(FImageLoaded, True) +
    ',"image_size":' + JsonQuote(FImgSize) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"file":' + JsonQuote(pathEsc) + ',"sha256":' + JsonQuote(FFirstSha) +
    ',"size":' + IntToStr(FFirstSize) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.