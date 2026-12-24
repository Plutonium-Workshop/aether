#requires -Version 5.1
<#
Aether Windows-only static token preview.
Stages tools/preview/Preview.qml with bundled assets into a temporary folder and
opens it with a local QtQuick 'qml' runtime (Qt 6).

This is a DESIGN FIXTURE preview only. It is not the product shell, has no
Quickshell services, cannot lock anything, and is never installed. Core QML
imports Quickshell, so the real shell cannot run on Windows.
#>
[CmdletBinding()]
param(
    [string]$QmlExe = ""
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path

if (-not $QmlExe) {
    $cmd = Get-Command qml -ErrorAction SilentlyContinue
    if ($cmd) { $QmlExe = $cmd.Source }
}
if (-not $QmlExe -or -not (Test-Path -LiteralPath $QmlExe)) {
    Write-Host "No QtQuick 'qml' runtime found." -ForegroundColor Yellow
    Write-Host "Install Qt 6 (qml.exe) or pass -QmlExe 'C:\Qt\6.x.x\msvc2022_64\bin\qml.exe'."
    Write-Host "The preview is optional; run scripts\windows\validate.ps1 for static checks."
    exit 1
}

$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("aether-preview-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    Copy-Item -LiteralPath (Join-Path $RepoRoot "tools\preview\Preview.qml") -Destination (Join-Path $stage "Preview.qml")
    New-Item -ItemType Directory -Path (Join-Path $stage "assets") | Out-Null
    Copy-Item -LiteralPath (Join-Path $RepoRoot "assets\fonts") -Destination (Join-Path $stage "assets\fonts") -Recurse
    Copy-Item -LiteralPath (Join-Path $RepoRoot "assets\wallpaper") -Destination (Join-Path $stage "assets\wallpaper") -Recurse
    Write-Host "Staged static preview at $stage" -ForegroundColor Cyan
    Write-Host "This window is a token/layout fixture preview, not the running Aether shell." -ForegroundColor Yellow
    & $QmlExe (Join-Path $stage "Preview.qml")
    exit $LASTEXITCODE
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
}
