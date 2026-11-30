# Download Plus Jakarta Sans into flutter_app/assets/fonts/ (Windows / PowerShell)
# Usage:  pwsh scripts/fetch-fonts.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$fontDir = Join-Path $root "..\flutter_app\assets\fonts"
New-Item -ItemType Directory -Force -Path $fontDir | Out-Null

$base = "https://github.com/itfoundry/Plus-Jakarta-Sans/raw/main/fonts/ttf"
$weights = @(
    "PlusJakartaSans-Regular.ttf",
    "PlusJakartaSans-Medium.ttf",
    "PlusJakartaSans-SemiBold.ttf",
    "PlusJakartaSans-Bold.ttf",
    "PlusJakartaSans-ExtraBold.ttf"
)

Write-Host "Downloading Plus Jakarta Sans into $fontDir"
foreach ($f in $weights) {
    $out = Join-Path $fontDir $f
    if (Test-Path $out) {
        Write-Host "  OK $f (already present)"
        continue
    }
    Write-Host "  -> $f"
    Invoke-WebRequest -Uri "$base/$f" -OutFile $out
}

Get-ChildItem $fontDir
