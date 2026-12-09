# Downloads the pinned GUT release into addons/gut (git-ignored) and verifies its checksum.
# Usage: powershell -ExecutionPolicy Bypass -File tools/install_gut.ps1
$ErrorActionPreference = "Stop"

$GutVersion = "9.7.1"
$GutSha256 = "6da99c4e9228d9bec3fb4bd1730a487770a989f0f511dac82a2897a964613385"
$Url = "https://github.com/bitwes/Gut/archive/refs/tags/v$GutVersion.tar.gz"

$Root = Split-Path -Parent $PSScriptRoot
$Marker = Join-Path $Root "addons/gut/.nullroute-gut-version"
if ((Test-Path $Marker) -and ((Get-Content $Marker -Raw).Trim() -eq $GutVersion)) {
    Write-Host "GUT $GutVersion already installed."
    exit 0
}

$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("gut-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $Tmp | Out-Null
try {
    $Archive = Join-Path $Tmp "gut.tar.gz"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $Url -OutFile $Archive -UseBasicParsing
    $Actual = (Get-FileHash -Algorithm SHA256 $Archive).Hash.ToLower()
    if ($Actual -ne $GutSha256) {
        throw "Checksum mismatch for GUT ${GutVersion}: $Actual"
    }
    tar -xzf $Archive -C $Tmp
    if ($LASTEXITCODE -ne 0) { throw "tar failed" }
    $Dest = Join-Path $Root "addons/gut"
    if (Test-Path $Dest) { Remove-Item -Recurse -Force $Dest }
    New-Item -ItemType Directory -Force -Path (Join-Path $Root "addons") | Out-Null
    Copy-Item -Recurse (Join-Path $Tmp "Gut-$GutVersion/addons/gut") $Dest
    Set-Content -Path $Marker -Value $GutVersion -Encoding ascii
    Write-Host "Installed GUT $GutVersion."
}
finally {
    Remove-Item -Recurse -Force $Tmp
}
