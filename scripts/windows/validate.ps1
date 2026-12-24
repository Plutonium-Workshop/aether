#requires -Version 5.1
<#
Aether Windows validation entry point.
Runs JSON parse checks, pure-logic and static Node tests, and the structure check.
Does NOT run Linux commands and does NOT claim runtime behavior on Arch/Hyprland.
#>
[CmdletBinding()]
param(
    [switch]$SkipNodeTests
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $RepoRoot

function Fail([string]$message) {
    Write-Host ("FAIL: " + $message) -ForegroundColor Red
    exit 1
}

Write-Host "== Aether Windows validation ==" -ForegroundColor Cyan

$jsonFiles = @(
    "config\defaults\config.json",
    "config\schema\config.schema.json",
    "themes\default\theme.json",
    "themes\presets\signal.json"
)
foreach ($json in $jsonFiles) {
    $full = Join-Path $RepoRoot $json
    if (-not (Test-Path -LiteralPath $full)) { Fail ("Missing JSON file: " + $json) }
    try {
        $raw = Get-Content -LiteralPath $full -Raw -Encoding UTF8
        $raw | ConvertFrom-Json | Out-Null
    } catch {
        Fail ("Invalid JSON in " + $json + ": " + $_.Exception.Message)
    }
    Write-Host ("PASS: JSON parses: " + $json) -ForegroundColor Green
}

$svgFiles = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot ".github\assets") -Filter "*.svg" -File -ErrorAction SilentlyContinue)
if ($svgFiles.Count -eq 0) { Fail "No SVG files matched .github\assets\*.svg" }
foreach ($svg in $svgFiles) {
    try {
        $raw = Get-Content -LiteralPath $svg.FullName -Raw -Encoding UTF8
        [void][xml]$raw
    } catch {
        Fail ("Invalid SVG in .github\assets\" + $svg.Name + ": " + $_.Exception.Message)
    }
    Write-Host ("PASS: SVG parses: .github\assets\" + $svg.Name) -ForegroundColor Green
}

if (-not $SkipNodeTests) {
    $node = Get-Command node -ErrorAction SilentlyContinue
    if (-not $node) { Fail "Node.js is required for the Windows logic/static tests. Install Node 20+ or pass -SkipNodeTests." }
    $testFiles = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot "tests\windows") -Filter "*.test.mjs" | Sort-Object Name | ForEach-Object { $_.FullName })
    if ($testFiles.Count -eq 0) { Fail "No test files matched tests\windows\*.test.mjs" }
    & node --test @testFiles
    if ($LASTEXITCODE -ne 0) { Fail ("Node tests failed with exit code " + $LASTEXITCODE) }
    Write-Host ("PASS: Node tests (" + $testFiles.Count + " files)") -ForegroundColor Green
}

$structure = Join-Path $PSScriptRoot "check-structure.ps1"
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $structure
if ($LASTEXITCODE -ne 0) { Fail ("check-structure.ps1 failed with exit code " + $LASTEXITCODE) }

Write-Host ""
Write-Host "All Windows validation checks passed." -ForegroundColor Green
Write-Host "Reminder: Quickshell, PAM, Hyprland, systemd, PipeWire, NetworkManager, BlueZ and UPower behavior is NOT tested here."
exit 0
