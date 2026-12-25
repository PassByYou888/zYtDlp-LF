# Build the zYtDlp-LF Pascal demos (Windows PowerShell)
# Usage:
#   $env:Z_CORE_DIR = "<directory holding Z.Core.pas and other Z core units>"
#   powershell -File demos\pascal\build_demo.ps1
# Optional: -Lazbuild "<path to lazbuild.exe>", or set LAZBUILD / DCC64_RSVARS.
# Z core units are copied into demos\pascal\Temp\zcore at build time and are not committed.
param(
    [string]$Lazbuild = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent (Split-Path -Parent $root)

if (-not $Lazbuild) {
    if ($env:LAZBUILD) { $Lazbuild = $env:LAZBUILD }
    else {
        $candidate = Get-ChildItem -Path (Join-Path $env:ProgramFiles 'lazarus') -Filter 'lazbuild.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($candidate) { $Lazbuild = $candidate.FullName }
        else { $cmd = Get-Command lazbuild.exe -ErrorAction SilentlyContinue; if ($cmd) { $Lazbuild = $cmd.Source } }
    }
}
if (-not $Lazbuild) { throw 'lazbuild.exe not found; pass -Lazbuild or set LAZBUILD.' }

if (-not (Test-Path "$root\Temp\zcore\Z.Core.pas")) {
    $src = $env:Z_CORE_DIR
    if (-not $src -or -not (Test-Path $src)) { throw 'Set Z_CORE_DIR to the folder containing Z.Core.pas before building.' }
    Write-Host "Sync Z core units from $src to $root\Temp\zcore ..."
    New-Item -ItemType Directory -Force -Path "$root\Temp\zcore" | Out-Null
    Copy-Item (Join-Path $src '*.pas'), (Join-Path $src '*.inc') "$root\Temp\zcore" -Force
    if (Test-Path "$src\Z.MD5_64.obj") { Copy-Item "$src\Z.MD5_*.obj" "$root\Temp\zcore\" -Force }
}
Copy-Item "$repo\clients\pascal\YtDlp.*.pas" "$root\Common\" -Force
Copy-Item "$repo\clients\pascal\lf\*.pas" "$root\Common\" -Force

if (Test-Path "$repo\deploy") {
    New-Item -ItemType Directory -Force -Path "$root\Binary" | Out-Null
    Get-ChildItem "$repo\deploy\*.dll" | ForEach-Object {
        if (-not (Test-Path "$root\Binary\$($_.Name)")) { Copy-Item $_.FullName "$root\Binary\" }
    }
}

$projects = @(
    '_1519_zYtDlp_CLI\_1519_zYtDlp_CLI.lpi',
    '_1520_zYtDlp_Info\_1520_zYtDlp_Info.lpi',
    '_1521_zYtDlp_Formats\_1521_zYtDlp_Formats.lpi',
    '_1522_zYtDlp_Playlist\_1522_zYtDlp_Playlist.lpi',
    '_1523_zYtDlp_Downloader\_1523_zYtDlp_Downloader.lpi',
    '_1524_zYtDlp_Audio\_1524_zYtDlp_Audio.lpi',
    '_1525_zYtDlp_Thumbnail\_1525_zYtDlp_Thumbnail.lpi',
    '_1526_zYtDlp_Subtitle\_1526_zYtDlp_Subtitle.lpi',
    '_1585_zYtDlp_ArchiveManifest\_1585_zYtDlp_ArchiveManifest.lpi',
    '_1586_zYtDlp_DanmakuDigest\_1586_zYtDlp_DanmakuDigest.lpi',
    '_1587_zYtDlp_QualityPlanner\_1587_zYtDlp_QualityPlanner.lpi',
    '_1588_zYtDlp_AudioPlanner\_1588_zYtDlp_AudioPlanner.lpi'
)
Push-Location $root
try {
    foreach ($p in $projects) {
        & $Lazbuild $p | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "lazbuild failed: $p" }
    }
    $rsvars = $env:DCC64_RSVARS
    if (-not $rsvars) {
        $studioRoot = Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio'
        if (Test-Path $studioRoot) {
            $found = Get-ChildItem $studioRoot -Recurse -Filter 'rsvars.bat' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($found) { $rsvars = $found.FullName }
        }
    }
    if ($rsvars -and (Test-Path $rsvars) -and (Test-Path "$root\_1527_zYtDlp_DelphiCompat\zYtDlp_Compat.dpr")) {
        $dpr = Join-Path $root '_1527_zYtDlp_DelphiCompat'
        New-Item -ItemType Directory -Force -Path "$root\Temp\dcu\_1527_zYtDlp_DelphiCompat" | Out-Null
        $cmd = 'call "' + $rsvars + '" >nul && cd /d "' + $dpr + '" && dcc64 -B -Q -U"..\Common;..\Temp\zcore" -I"..\Common;..\Temp\zcore" -NSSystem -E"..\Binary" -NU"..\Temp\dcu\_1527_zYtDlp_DelphiCompat" zYtDlp_Compat.dpr'
        cmd /c $cmd
        if ($LASTEXITCODE -ne 0) { throw 'dcc64 failed: 1527 Delphi compatibility demo' }
    }
    Write-Host 'BUILD OK: 1519-1526 Lazarus/FPC' -NoNewline
    if ($rsvars -and (Test-Path $rsvars)) { Write-Host ', 1527 Delphi' } else { Write-Host ' (Delphi toolchain not found, 1527 skipped)' }
} finally {
    Pop-Location
}