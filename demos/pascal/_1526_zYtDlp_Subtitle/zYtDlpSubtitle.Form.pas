unit zYtDlpSubtitle.Form;
{ zYtDlpSubtitle.Form - subtitle / danmaku extractor for zYtDlp-LF.
  Layout lives in zYtDlpSubtitle.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  YtDlp.Types, YtDlp.Facade, YtDlpDemo.Kit;

type
  TfrmYtDlpSubtitle = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    btnRun: TButton;
    chkDirect: TCheckBox;
    lblLang: TLabel;
    edtLang: TEdit;
    chkAuto: TCheckBox;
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
  frmYtDlpSubtitle: TfrmYtDlpSubtitle;

implementation

{$R *.lfm}

procedure TfrmYtDlpSubtitle.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmYtDlpSubtitle.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmYtDlpSubtitle.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.bilibili.com/video/BV1kWUSzSETq');
  chkDirect.Checked := CmdValue('direct', '0') = '1';
  edtLang.Text := CmdValue('lang', 'all');
  chkAuto.Checked := CmdValue('auto_sub', '1') <> '0';
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TYtDlpFacade.Create(FBase, YTDLP_DEFAULT_ENDPOINT, True);
  AppendLog('zYtDlp-LF Subtitle 已启动；端点 ipc:ytdlp；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备提取字幕…'); end
  else SetStatus('就绪：输入地址后提取');
end;

procedure TfrmYtDlpSubtitle.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmYtDlpSubtitle.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmYtDlpSubtitle.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmYtDlpSubtitle.RunWork: Boolean;
var
  url, extra, lang: string;
  info: TYtDlpServiceInfo;
  r: TYtDlpSubtitlesResult;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text);
    lang := Trim(edtLang.Text);
    if lang = '' then lang := 'all';
    FLastOk := False; FLastSummary := '';
    FFirstPath := ''; FFirstSha := ''; FFirstSize := 0;
    if chkDirect.Checked then
      extra := '{"subtitle_url":"' + url + '","langs":"und","format":"vtt/best"}'
    else
    begin
      extra := '{"url":"' + url + '","langs":"' + lang + '","format":"vtt/best"';
      if chkAuto.Checked then extra := extra + ',"auto":true' else extra := extra + ',"auto":false';
      extra := extra + '}';
    end;
    AppendLog('--- 提取字幕：' + url + '  模式=' + BoolToStr(not chkDirect.Checked, '视频轨道', '字幕直链'));
    SetStatus('连接 zYtDlp-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    AppendLog('参数：' + extra);
    SetStatus('读取字幕轨道…（最长 3 分钟）');
    if chkDirect.Checked then r := FFacade.SubtitlesUrl(url, TPascalString(extra))
    else r := FFacade.Subtitles(TPascalString(extra));
    ok := r.Ok and (r.ItemsCount > 0) and (r.FirstSize > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      FFirstPath := r.FirstPath; FFirstSha := r.FirstSha256; FFirstSize := r.FirstSize;
      AppendLog('job=' + r.JobId + '  标题=' + r.Title);
      AppendLog('可用语言：' + r.AvailableLangs + '    自动语言：' + r.AutomaticLangs);
      AppendLog('轨道数=' + IntToStr(r.ItemsCount) + '  已下载=' + IntToStr(r.DownloadedCount));
      AppendLog('文件：' + r.FirstName + '  ' + IntToStr(r.FirstSize) + ' 字节  语言=' + r.FirstLang + '  扩展名=' + r.FirstExt);
      AppendLog('SHA-256：' + r.FirstSha256);
      AppendLog('路径：' + r.FirstPath);
      AppendLog('--- 文本预览（前 1800 字符）---');
      AppendLog(Copy(r.FirstTextHead.Text, 1, 1800));
    end
    else AppendLog('失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('字幕就绪：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmYtDlpSubtitle.SaveEvidence;
var detail, json, pathEsc: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  pathEsc := StringReplace(FFirstPath, '\', '\\', [rfReplaceAll]);
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"mode":' + JsonQuote(BoolToStr(not chkDirect.Checked, 'video', 'direct')) +
    ',"summary":' + JsonQuote(FLastSummary) + ',"file":' + JsonQuote(pathEsc) +
    ',"sha256":' + JsonQuote(FFirstSha) + ',"size":' + IntToStr(FFirstSize) +
    ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.