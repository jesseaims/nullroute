# Imports the project, validates data and runs the full GUT suite headless.
# Fails on any test failure and on any engine/script error or warning in the output.
# Usage: $env:GODOT = "C:\path\to\Godot_v4.x.y-stable_win64_console.exe"; tools/run_tests.ps1
$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
if (-not $env:GODOT) {
    $Version = (Get-Content (Join-Path $Root ".godot-version") -Raw).Trim()
    Write-Error "GODOT is not set. Point it to the Godot $Version console executable."
    exit 2
}

$LogDir = Join-Path $Root "build/test-logs"
# Isolated save directory: tests and tools never touch the real save.
$env:NULLROUTE_SAVE_DIR = Join-Path $Root "build/test-saves"
if (Test-Path $env:NULLROUTE_SAVE_DIR) { Remove-Item -Recurse -Force $env:NULLROUTE_SAVE_DIR }
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$script:Status = 0

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "install_gut.ps1")
if ($LASTEXITCODE -ne 0) { exit 1 }

function Invoke-GodotStep([string]$Name, [string[]]$Arguments) {
    Write-Host "=== $Name ==="
    $Log = Join-Path $LogDir "$Name.log"
    $ErrorActionPreference = "Continue"
    & $env:GODOT @Arguments 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $Log
    $Code = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    if ($Code -ne 0) {
        Write-Host "$Name exited with code $Code" -ForegroundColor Red
        $script:Status = 1
    }
    $Bad = Select-String -Path $Log -Pattern "^(SCRIPT ERROR|ERROR|WARNING|USER ERROR|USER WARNING|SCRIPT WARNING):"
    if ($Bad) {
        $Bad | ForEach-Object { Write-Host $_.Line -ForegroundColor Red }
        Write-Host "Errors or warnings found in $Name" -ForegroundColor Red
        $script:Status = 1
    }
}

# On a fresh checkout the translations registered in project.godot do not exist until the CSV
# is imported, so the first import logs "Cannot open file" errors: run it once unchecked.
if (-not (Test-Path (Join-Path $Root "i18n/strings.en.translation"))) {
    Write-Host "=== import (bootstrap) ==="
    $ErrorActionPreference = "Continue"
    & $env:GODOT --headless --path $Root --import *> (Join-Path $LogDir "import_bootstrap.log")
    $ErrorActionPreference = "Stop"
}
Invoke-GodotStep "import" @("--headless", "--path", $Root, "--import")
Invoke-GodotStep "validate_data" @("--headless", "--path", $Root, "-s", "res://tools/validate_data.gd")
Invoke-GodotStep "tests" @("--headless", "--path", $Root, "-s", "res://addons/gut/gut_cmdln.gd", "-gconfig=res://.gutconfig.json")
# Pacing targets (data/balance.json -> pacing) must hold for both player models.
Invoke-GodotStep "balance_active" @("--headless", "--path", $Root, "-s", "res://tools/balance_sim.gd", "--", "--strategy=active", "--hours=3", "--prestige", "--assert")
Invoke-GodotStep "balance_idle" @("--headless", "--path", $Root, "-s", "res://tools/balance_sim.gd", "--", "--strategy=idle_checker", "--hours=80", "--assert")
Invoke-GodotStep "balance_campaign" @("--headless", "--path", $Root, "-s", "res://tools/balance_sim.gd", "--", "--strategy=active", "--hours=5", "--campaign", "--assert")

if ($script:Status -eq 0) { Write-Host "All checks passed." -ForegroundColor Green }
exit $script:Status
