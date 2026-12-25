unit YtDlpBackfill.Work;
{ Second-wave practical demos for zYtDlp-LF (1585-1588). }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Math, StrUtils, Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json,
  YtDlp.Types, YtDlp.Json, YtDlp.Facade;

function RunYtDlpScenario(const ScenarioId, Input1, Input2, OutDir: string;
  Facade: TYtDlpFacade; Log: TStrings; out Summary: string): Boolean;

implementation

function Csvq(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(S, '"', '""', [rfReplaceAll]), #13#10, ' ', [rfReplaceAll]) + '"';
end;

procedure WriteUtf8Text(const Path, Content: string);
var fs: TFileStream; b: TBytes;
begin
  fs := TFileStream.Create(Path, fmCreate);
  try
    b := TEncoding.UTF8.GetBytes(Content);
    if Length(b) > 0 then fs.WriteBuffer(b[0], Length(b));
  finally fs.Free; end;
end;

function ReadUtf8Text(const Path: string): string;
var fs: TFileStream; b: TBytes;
begin
  Result := '';
  if not FileExists(Path) then Exit;
  fs := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(b, fs.Size);
    if Length(b) > 0 then fs.ReadBuffer(b[0], Length(b));
  finally fs.Free; end;
  Result := TEncoding.UTF8.GetString(b);
end;

function OutFile(const OutDir, Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(OutDir) + Name;
end;

function TrimOne(const S: string): string;
begin
  Result := Trim(StringReplace(StringReplace(S, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  while Pos('  ', Result) > 0 do Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
end;

function ParseArrayText(const ArrText: string): TZ_JsonObject;
begin
  Result := YtDlpParseText(TPascalString('{"a":' + ArrText + '}'));
end;

function FmtDuration(Sec: Double): string;
var total, h, m, s: Integer;
begin
  total := Round(Sec);
  h := total div 3600; m := (total mod 3600) div 60; s := total mod 60;
  if h > 0 then Result := Format('%d:%02d:%02d', [h, m, s])
  else Result := Format('%02d:%02d', [m, s]);
end;

function FmtMB(N: Int64): string;
begin
  if N <= 0 then Result := '未知大小'
  else Result := FormatFloat('0.0', N / 1048576.0) + ' MB';
end;

function JS(obj: TZ_JsonObject; const Name, Def: string): string;
begin
  Result := Def;
  if (obj <> nil) and obj.Exists(Name) then
    try Result := obj.S[Name]; except Result := Def; end;
end;

function JF(obj: TZ_JsonObject; const Name: string; Def: Double): Double;
begin
  Result := Def;
  if (obj <> nil) and obj.Exists(Name) then
    try Result := obj.F[Name]; except Result := Def; end;
end;

function JI(obj: TZ_JsonObject; const Name: string; Def: Integer): Integer;
begin
  Result := Def;
  if (obj <> nil) and obj.Exists(Name) then
    try Result := obj.I[Name]; except Result := Def; end;
end;

function JL(obj: TZ_JsonObject; const Name: string; Def: Int64): Int64;
begin
  Result := Def;
  if (obj <> nil) and obj.Exists(Name) then
    try Result := obj.L[Name]; except Result := Def; end;
end;

function JB(obj: TZ_JsonObject; const Name: string; Def: Boolean): Boolean;
begin
  Result := Def;
  if (obj <> nil) and obj.Exists(Name) then
    try Result := obj.B[Name]; except Result := Def; end;
end;

function RunManifest(const Url: string; Facade: TYtDlpFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  lr: TYtDlpLookupResult; root: TZ_JsonObject; arr: TZ_JsonArray; it: TZ_JsonObject;
  title, uploader, res, upDate, webpage, txt, csv: string;
  dur: Double; views, likes, fmts: Int64;
begin
  Log.Add('--- 媒体归档清单：' + Url);
  lr := Facade.LookupUrl(Url);
  Log.Add('lookup：' + lr.Summary);
  Result := lr.Ok and (lr.OkCount > 0);
  if not Result then begin Summary := lr.Summary; Exit; end;
  root := ParseArrayText(lr.ItemsJson.Text);
  try
    arr := root.A['a']; it := nil;
    if (arr <> nil) and (arr.Count > 0) then it := arr.O[0];
    if it = nil then begin Result := False; Summary := '空元数据'; Exit; end;
    title := TrimOne(JS(it, 'title', ''));
    uploader := TrimOne(JS(it, 'uploader', ''));
    upDate := TrimOne(JS(it, 'upload_date', ''));
    res := TrimOne(JS(it, 'resolution', ''));
    webpage := TrimOne(JS(it, 'webpage_url', Url));
    dur := JF(it, 'duration', 0);
    views := JL(it, 'view_count', 0);
    likes := JL(it, 'like_count', 0);
    fmts := JL(it, 'formats_count', 0);
    txt := '媒体归档清单'#13#10'============'#13#10 +
      '标题：' + title + #13#10 +
      '上传者：' + uploader + #13#10 +
      '发布日期：' + upDate + #13#10 +
      '时长：' + FmtDuration(dur) + Format(' (%.1f 秒)', [dur]) + #13#10 +
      '清晰度：' + res + #13#10 +
      '播放：' + IntToStr(views) + '  点赞：' + IntToStr(likes) + #13#10 +
      '可用格式：' + IntToStr(fmts) + ' 个'#13#10 +
      '来源：' + webpage + #13#10;
    WriteUtf8Text(OutFile(OutDir, 'archive_manifest.txt'), txt);
    csv := 'title,uploader,upload_date,duration_s,duration_hms,resolution,view_count,like_count,formats,url'#13#10 +
      Csvq(title) + ',' + Csvq(uploader) + ',' + Csvq(upDate) + ',' + FormatFloat('0.0', dur) + ',' +
      Csvq(FmtDuration(dur)) + ',' + Csvq(res) + ',' + IntToStr(views) + ',' + IntToStr(likes) + ',' +
      IntToStr(fmts) + ',' + Csvq(webpage) + #13#10;
    WriteUtf8Text(OutFile(OutDir, 'archive_manifest.csv'), csv);
    Log.Add('标题：' + title);
    Log.Add('上传者：' + uploader + ' | 发布：' + upDate + ' | 时长：' + FmtDuration(dur));
    Log.Add('清晰度：' + res + ' | 播放：' + IntToStr(views) + ' | 点赞：' + IntToStr(likes));
    Log.Add('格式数：' + IntToStr(fmts) + ' | 来源：' + webpage);
    Log.Add('已导出 archive_manifest.txt / archive_manifest.csv');
    Summary := Format('《%s》%s，时长 %s，格式 %d 个', [Copy(title, 1, 24), uploader, FmtDuration(dur), fmts]);
  finally
    if root <> nil then DisposeObject(root);
  end;
end;

function RunDanmaku(const Url: string; Facade: TYtDlpFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  sr: TYtDlpSubtitlesResult;
  raw, digest, text, line, csv: string;
  p, q, cnt, shown, sec: Integer;
  path, title, id, csvPath, digestPath: string;
begin
  Log.Add('--- 弹幕摘要：' + Url);
  sr := Facade.SubtitlesUrl(Url);
  Log.Add('subtitles：' + sr.Summary);
  Result := sr.Ok and (sr.DownloadedCount > 0) and (sr.FirstPath.Text <> '');
  if not Result then begin Summary := '未取得可下载字幕/弹幕'; Exit; end;
  path := sr.FirstPath.Text;
  title := TrimOne(sr.Title); id := TrimOne(sr.Id);
  raw := ReadUtf8Text(path);
  Log.Add('文件：' + ExtractFileName(path) + ' (' + IntToStr(Length(raw)) + ' 字符)');
  Log.Add('可用语言：' + TrimOne(sr.AvailableLangs));
  digest := '# 弹幕摘要'#13#10 + '标题：' + title + #13#10 + 'ID：' + id + #13#10 +
    '源文件：' + ExtractFileName(path) + #13#10#13#10;
  cnt := 0; shown := 0; p := 1;
  while True do
    begin
      p := PosEx('<d p="', raw, p);
      if p = 0 then Break;
      q := PosEx('</d>', raw, p + 5);
      if q = 0 then Break;
      line := Copy(raw, p + 5, q - (p + 5));
      // line starts with timestamp;text
      sec := 0;
      if Pos(',', line) > 0 then
        sec := Trunc(StrToFloatDef(Copy(line, 1, Pos(',', line) - 1), 0));
      text := '';
      if Pos('">', line) > 0 then
        text := Copy(line, Pos('">', line) + 2, MaxInt);
      text := TrimOne(text);
      Inc(cnt);
      if (text <> '') and (shown < 20) then
        begin
          Inc(shown);
          digest := digest + Format('%02d. [%s] %s', [shown, FmtDuration(sec), text]) + #13#10;
        end;
      p := q + 4;
    end;
  digestPath := OutFile(OutDir, 'danmaku_digest.txt');
  WriteUtf8Text(digestPath, digest);
  csvPath := OutFile(OutDir, 'danmaku_stats.csv');
  csv := 'title,id,danmaku_count,sampled,source_file,bytes'#13#10 + Csvq(title) + ',' + Csvq(id) + ',' +
    IntToStr(cnt) + ',' + IntToStr(shown) + ',' + Csvq(ExtractFileName(path)) + ',' + IntToStr(Length(raw)) + #13#10;
  WriteUtf8Text(csvPath, csv);
  Log.Add(Format('解析到弹幕 %d 条，抽样 %d 条', [cnt, shown]));
  // show a short preview of sampled lines
  p := 1; shown := 0;
  while (p <= Length(digest)) and (shown < 10) do
    begin
      q := PosEx(#13#10, digest, p);
      if q = 0 then q := Length(digest) + 1;
      line := Copy(digest, p, q - p);
      if Copy(line, 1, 2) <> '# ' then
        begin
          Log.Add(line); Inc(shown);
        end;
      p := q + 2;
    end;
  Log.Add('已导出 danmaku_digest.txt / danmaku_stats.csv');
  Result := cnt > 0;
  Summary := Format('弹幕 %d 条，抽样 %d 条，导出 danmaku_digest.txt', [cnt, shown]);
end;

type
  TFmtInfo = record
    Id, Ext, Resolution, Acodec: string;
    Height, Fps, Abr, Tbr: Double;
    Size: Int64;
    HasVideo, HasAudio, AudioOnly: Boolean;
  end;

function ParseFormats(const JsonText: string; out Infos: TStringList): Boolean;
var
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  i: Integer; line: string;
begin
  Infos := TStringList.Create;
  root := ParseArrayText(JsonText);
  try
    arr := root.A['a'];
    if arr = nil then begin Result := False; Exit; end;
    for i := 0 to arr.Count - 1 do
      begin
        obj := arr.O[i];
        if obj = nil then Continue;
        line := JS(obj, 'format_id', '') + '|' +
          JS(obj, 'ext', '') + '|' +
          JS(obj, 'resolution', '') + '|' +
          FormatFloat('0.0', JF(obj, 'height', 0)) + '|' +
          FormatFloat('0.0', JF(obj, 'fps', 0)) + '|' +
          FormatFloat('0.0', JF(obj, 'tbr', 0)) + '|' +
          FormatFloat('0.0', JF(obj, 'abr', 0)) + '|' +
          IntToStr(JL(obj, 'filesize', 0)) + '|' +
          IntToStr(JL(obj, 'filesize_approx', 0)) + '|' +
          BoolToStr(JB(obj, 'has_video', False), True) + '|' +
          BoolToStr(JB(obj, 'has_audio', False), True) + '|' +
          BoolToStr(JB(obj, 'audio_only', False), True) + '|' +
          JS(obj, 'vcodec', '') + '|' + JS(obj, 'acodec', '');
        Infos.Add(line);
      end;
    Result := Infos.Count > 0;
  finally
    if root <> nil then DisposeObject(root);
  end;
end;

procedure DecodeFmt(const Line: string; out F: TFmtInfo);
var parts: TStringList;
begin
  parts := TStringList.Create;
  try
    parts.Delimiter := '|'; parts.StrictDelimiter := True; parts.DelimitedText := Line;
    while parts.Count < 14 do parts.Add('');
    F.Id := parts[0]; F.Ext := parts[1]; F.Resolution := parts[2];
    F.Height := StrToFloatDef(parts[3], 0); F.Fps := StrToFloatDef(parts[4], 0);
    F.Tbr := StrToFloatDef(parts[5], 0); F.Abr := StrToFloatDef(parts[6], 0);
    F.Size := StrToInt64Def(parts[7], 0);
    if F.Size <= 0 then F.Size := StrToInt64Def(parts[8], 0);
    F.HasVideo := parts[9] = 'True'; F.HasAudio := parts[10] = 'True';
    F.AudioOnly := parts[11] = 'True'; F.Acodec := parts[13];
  finally parts.Free; end;
end;

function RunQualityPlan(const Url, Extra: string; Facade: TYtDlpFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  fr: TYtDlpFormatsResult; infos: TStringList; f: TFmtInfo;
  maxH, i, bestV, bestA: Integer; csv, plan, rec: string; totalSize: Int64;
  bestVh, bestAbr: Double;
begin
  maxH := StrToIntDef(Trim(Extra), 1080);
  if maxH < 144 then maxH := 1080;
  Log.Add(Format('--- 清晰度选择方案（≤%dp）：%s', [maxH, Url]));
  fr := Facade.FormatsUrl(Url);
  Log.Add('formats：' + fr.Summary);
  Result := fr.Ok and (fr.FormatsCount > 0);
  if not Result then begin Summary := fr.Summary; Exit; end;
  if not ParseFormats(fr.FormatsJson.Text, infos) then
    begin infos.Free; Result := False; Summary := '格式 JSON 为空'; Exit; end;
  try
    bestV := -1; bestA := -1; bestVh := -1; bestAbr := -1;
    csv := 'format_id,ext,resolution,height,fps,tbr,abr,approx_bytes,has_video,has_audio,audio_only,selected'#13#10;
    for i := 0 to infos.Count - 1 do
      begin
        DecodeFmt(infos[i], f);
        if f.HasVideo and (not f.AudioOnly) and (f.Height > 0) and (f.Height <= maxH) then
          if (f.Height > bestVh) or ((f.Height = bestVh) and (f.Tbr > bestAbr)) then
            begin bestV := i; bestVh := f.Height; bestAbr := f.Tbr; end;
      end;
    // best audio track
    bestAbr := -1;
    for i := 0 to infos.Count - 1 do
      begin
        DecodeFmt(infos[i], f);
        if f.AudioOnly and (f.Abr > bestAbr) then begin bestA := i; bestAbr := f.Abr; end;
      end;
    totalSize := 0; plan := '';
    if bestV >= 0 then
      begin
        DecodeFmt(infos[bestV], f);
        totalSize := totalSize + f.Size;
        plan := f.Id;
        Log.Add(Format('视频候选：%s | %s | %s | %.0ffps | %.0fk | %s', [f.Id, f.Ext, f.Resolution, f.Fps, f.Tbr, FmtMB(f.Size)]));
      end;
    if bestA >= 0 then
      begin
        DecodeFmt(infos[bestA], f);
        totalSize := totalSize + f.Size;
        if plan <> '' then plan := plan + '+' + f.Id else plan := f.Id;
        Log.Add(Format('音频候选：%s | %s | %.0fkbps | %s', [f.Id, f.Ext, f.Abr, FmtMB(f.Size)]));
      end;
    if plan = '' then plan := TrimOne(fr.RecommendedFormat);
    for i := 0 to infos.Count - 1 do
      begin
        DecodeFmt(infos[i], f);
        csv := csv + f.Id + ',' + f.Ext + ',' + Csvq(f.Resolution) + ',' + FormatFloat('0', f.Height) + ',' +
          FormatFloat('0', f.Fps) + ',' + FormatFloat('0.0', f.Tbr) + ',' + FormatFloat('0.0', f.Abr) + ',' +
          IntToStr(f.Size) + ',' + BoolToStr(f.HasVideo, True) + ',' + BoolToStr(f.HasAudio, True) + ',' +
          BoolToStr(f.AudioOnly, True) + ',' + BoolToStr((i = bestV) or (i = bestA), True) + #13#10;
      end;
    WriteUtf8Text(OutFile(OutDir, 'quality_plan.csv'), csv);
    rec := '推荐下载方案'#13#10 + '============'#13#10 + '标题：' + TrimOne(fr.Title) + #13#10 +
      '高度上限：' + IntToStr(maxH) + 'p'#13#10 + '计划格式：' + plan + #13#10 +
      '预计总体积：' + FmtMB(totalSize) + #13#10 + '服务推荐：' + TrimOne(fr.RecommendedFormat) + #13#10 +
      '默认格式：' + TrimOne(fr.DefaultFormat) + #13#10;
    WriteUtf8Text(OutFile(OutDir, 'quality_plan.txt'), rec);
    Log.Add('最终方案：' + plan + ' ，预计 ' + FmtMB(totalSize));
    Log.Add('服务推荐：' + TrimOne(fr.RecommendedFormat) + ' | 默认：' + TrimOne(fr.DefaultFormat));
    Log.Add('已导出 quality_plan.csv / quality_plan.txt');
    Result := plan <> '';
    Summary := Format('推荐 %s，≤%dp，预计 %s，共 %d 个格式', [plan, maxH, FmtMB(totalSize), fr.FormatsCount]);
  finally
    infos.Free;
  end;
end;

function RunAudioPlan(const Url: string; Facade: TYtDlpFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  fr: TYtDlpFormatsResult; infos: TStringList; f: TFmtInfo;
  i, bestA, shown: Integer; bestAbr: Double; csv, txt: string;
begin
  Log.Add('--- 音轨提取方案：' + Url);
  fr := Facade.FormatsUrl(Url);
  Log.Add('formats：' + fr.Summary);
  Result := fr.Ok and (fr.FormatsCount > 0);
  if not Result then begin Summary := fr.Summary; Exit; end;
  if not ParseFormats(fr.FormatsJson.Text, infos) then
    begin infos.Free; Result := False; Summary := '格式 JSON 为空'; Exit; end;
  try
    bestA := -1; bestAbr := -1;
    for i := 0 to infos.Count - 1 do
      begin
        DecodeFmt(infos[i], f);
        if f.AudioOnly and (f.Abr > bestAbr) then begin bestA := i; bestAbr := f.Abr; end;
      end;
    csv := 'format_id,ext,acodec,abr_kbps,tbr_kbps,approx_bytes,recommended'#13#10;
    txt := '音轨提取方案'#13#10 + '============'#13#10 + '标题：' + TrimOne(fr.Title) + #13#10;
    shown := 0;
    for i := 0 to infos.Count - 1 do
      begin
        DecodeFmt(infos[i], f);
        if not f.AudioOnly then Continue;
        Inc(shown);
        csv := csv + f.Id + ',' + f.Ext + ',' + Csvq(f.Acodec) + ',' + FormatFloat('0.0', f.Abr) + ',' +
          FormatFloat('0.0', f.Tbr) + ',' + IntToStr(f.Size) + ',' + BoolToStr(i = bestA, True) + #13#10;
        if shown <= 8 then
          Log.Add(Format('%02d. %s | %s | %s | %.0f kbps | %s%s', [shown, f.Id, f.Ext, Copy(f.Acodec, 1, 16), f.Abr, FmtMB(f.Size),
            BoolToStr(i = bestA, '  ← 推荐', '')]));
      end;
    if bestA >= 0 then
      begin
        DecodeFmt(infos[bestA], f);
        txt := txt + '推荐音轨：' + f.Id + ' (' + f.Ext + ', ' + FormatFloat('0.0', f.Abr) + ' kbps, ' + FmtMB(f.Size) + ')'#13#10;
        Summary := Format('最佳音轨 %s %s %.0fkbps 约 %s，共 %d 条', [f.Id, f.Ext, f.Abr, FmtMB(f.Size), shown]);
      end
    else Summary := '未发现纯音频格式';
    WriteUtf8Text(OutFile(OutDir, 'audio_plan.csv'), csv);
    WriteUtf8Text(OutFile(OutDir, 'audio_plan.txt'), txt);
    Log.Add('已导出 audio_plan.csv / audio_plan.txt');
    Result := bestA >= 0;
  finally
    infos.Free;
  end;
end;

function RunYtDlpScenario(const ScenarioId, Input1, Input2, OutDir: string;
  Facade: TYtDlpFacade; Log: TStrings; out Summary: string): Boolean;
var id: string;
begin
  Result := False; Summary := '';
  id := LowerCase(Trim(ScenarioId));
  if id = 'manifest' then Result := RunManifest(Trim(Input1), Facade, Log, OutDir, Summary)
  else if id = 'danmaku' then Result := RunDanmaku(Trim(Input1), Facade, Log, OutDir, Summary)
  else if id = 'qualityplan' then Result := RunQualityPlan(Trim(Input1), Trim(Input2), Facade, Log, OutDir, Summary)
  else if id = 'audioplan' then Result := RunAudioPlan(Trim(Input1), Facade, Log, OutDir, Summary)
  else begin Summary := 'UNKNOWN_SCENARIO: ' + id; Log.Add(Summary); end;
end;

end.