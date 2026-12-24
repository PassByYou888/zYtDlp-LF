unit YtDlp.Json;
{ ============================================================================
  YtDlp.Json - the only place in the zYtDlp-LF Pascal bridge that touches JSON
  internals (non-mutating lookups, fresh-root parsing, UTF-8 bytes on wire).
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  YtDlp.Types;

function YtDlpParseBytes(const buff: TBytes): TZ_JsonObject;
function YtDlpParseText(const s: TPascalString): TZ_JsonObject;
function YtDlpJsonBytes(root: TZ_JsonObject): TBytes;

function YtDlpGetS(root: TZ_JsonObject; const Name: string): TPascalString; overload;
function YtDlpGetS(root: TZ_JsonObject; const Name: string; const Def: TPascalString): TPascalString; overload;
function YtDlpGetF(root: TZ_JsonObject; const Name: string; Def: Double = 0): Double;
function YtDlpGetI(root: TZ_JsonObject; const Name: string; Def: Integer = 0): Integer;
function YtDlpGetI64(root: TZ_JsonObject; const Name: string; Def: Int64 = 0): Int64;
function YtDlpGetB(root: TZ_JsonObject; const Name: string; Def: Boolean = False): Boolean;

function YtDlpObj(root: TZ_JsonObject; const Name: string): TZ_JsonObject;
function YtDlpArr(root: TZ_JsonObject; const Name: string): TZ_JsonArray;
function YtDlpJsonArrayText(arr: TZ_JsonArray): TPascalString;

function YtDlpNewObject: TZ_JsonObject;
procedure YtDlpSetS(root: TZ_JsonObject; const Name: string; const Value: TPascalString); overload;
procedure YtDlpSetS(root: TZ_JsonObject; const Name: string; const Value: string); overload;
procedure YtDlpSetI(root: TZ_JsonObject; const Name: string; Value: Integer);
procedure YtDlpSetB(root: TZ_JsonObject; const Name: string; Value: Boolean);
procedure YtDlpSetF(root: TZ_JsonObject; const Name: string; Value: Double);

implementation

function YtDlpParseBytes(const buff: TBytes): TZ_JsonObject;
begin
  Result := nil;
  if Length(buff) = 0 then
    Exit;
  Result := TZ_JsonObject.Create;
  try
    Result.Parae(buff);
    if Result.Count < 0 then
      FreeAndNil(Result);
  except
    FreeAndNil(Result);
  end;
end;

function YtDlpParseText(const s: TPascalString): TZ_JsonObject;
begin
  Result := YtDlpParseBytes(s.Bytes);
end;

function YtDlpJsonBytes(root: TZ_JsonObject): TBytes;
var
  js: TZ_JsonString;
begin
  Result := nil;
  if root = nil then
    Exit;
  js := root.ToJSONString(False);
  Result := js.Bytes;
end;

function YtDlpGetS(root: TZ_JsonObject; const Name: string): TPascalString;
begin
  Result := YtDlpGetS(root, Name, '');
end;

function YtDlpGetS(root: TZ_JsonObject; const Name: string; const Def: TPascalString): TPascalString;
begin
  if (root <> nil) and root.Exists(Name) then
    Result := root.S[Name]
  else
    Result := Def;
end;

function YtDlpGetF(root: TZ_JsonObject; const Name: string; Def: Double): Double;
begin
  if (root <> nil) and root.Exists(Name) then
    Result := root.F[Name]
  else
    Result := Def;
end;

function YtDlpGetI(root: TZ_JsonObject; const Name: string; Def: Integer): Integer;
begin
  if (root <> nil) and root.Exists(Name) then
    Result := root.I[Name]
  else
    Result := Def;
end;

function YtDlpGetI64(root: TZ_JsonObject; const Name: string; Def: Int64): Int64;
begin
  if (root <> nil) and root.Exists(Name) then
    Result := root.L[Name]
  else
    Result := Def;
end;

function YtDlpGetB(root: TZ_JsonObject; const Name: string; Def: Boolean): Boolean;
begin
  if (root <> nil) and root.Exists(Name) then
    Result := root.B[Name]
  else
    Result := Def;
end;

function YtDlpObj(root: TZ_JsonObject; const Name: string): TZ_JsonObject;
begin
  Result := nil;
  if (root = nil) or (not root.Exists(Name)) then
    Exit;
  try
    Result := root.O[Name];
  except
    Result := nil;
  end;
end;

function YtDlpArr(root: TZ_JsonObject; const Name: string): TZ_JsonArray;
begin
  Result := nil;
  if (root = nil) or (not root.Exists(Name)) then
    Exit;
  try
    Result := root.A[Name];
  except
    Result := nil;
  end;
end;

function YtDlpJsonArrayText(arr: TZ_JsonArray): TPascalString;
var
  i: Integer;
  item: TZ_JsonObject;
  s: string;
begin
  Result := '';
  if arr = nil then
    Exit;
  s := '[';
  for i := 0 to arr.Count - 1 do
    begin
      item := arr.O[i];
      if i > 0 then
        s := s + ',';
      if item <> nil then
        s := s + item.ToJSONString(False).Text
      else
        s := s + 'null';
    end;
  s := s + ']';
  Result := TPascalString(s);
end;

function YtDlpNewObject: TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
end;

procedure YtDlpSetS(root: TZ_JsonObject; const Name: string; const Value: TPascalString);
begin
  if root <> nil then
    root.S[Name] := Value.Text;
end;

procedure YtDlpSetS(root: TZ_JsonObject; const Name: string; const Value: string);
begin
  if root <> nil then
    root.S[Name] := Value;
end;

procedure YtDlpSetI(root: TZ_JsonObject; const Name: string; Value: Integer);
begin
  if root <> nil then
    root.I[Name] := Value;
end;

procedure YtDlpSetB(root: TZ_JsonObject; const Name: string; Value: Boolean);
begin
  if root <> nil then
    root.B[Name] := Value;
end;

procedure YtDlpSetF(root: TZ_JsonObject; const Name: string; Value: Double);
begin
  if root <> nil then
    root.F[Name] := Value;
end;

end.

