#requires -Version 5.1
<#
Aether static structure and ownership-boundary check for Windows.
Checks files, JSON group parity, QML layer imports, lock-closure restrictions,
Lua-only Hyprland config, IPC target names and LF line endings in runtime files.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $RepoRoot
$script:Errors = New-Object System.Collections.Generic.List[string]

function Add-Error([string]$message) {
    $script:Errors.Add($message) | Out-Null
}

function Get-Text([string]$relative) {
    return [System.IO.File]::ReadAllText((Join-Path $RepoRoot $relative))
}

function Get-ImportLines([string]$relative) {
    $text = Get-Text $relative
    $lines = $text -split "`r?`n"
    return @($lines | Where-Object { $_ -match '^\s*import\s+' })
}

Write-Host "== Aether structure check ==" -ForegroundColor Cyan

# 1. Required files
$required = @(
    "shell\shell.qml", "shell\lock.qml", "shell\lockscreen\LockService.qml", "shell\lockscreen\LockSurface.qml",
    "shell\core\Config.qml", "shell\core\Theme.qml", "shell\core\UiState.qml", "shell\core\lib\PamMachine.js",
    "config\defaults\config.json", "config\schema\config.schema.json",
    "themes\default\theme.json", "themes\presets\signal.json",
    "assets\wallpaper\aether-default.png", "assets\icons\aether\mark.svg",
    "assets\fonts\inter\Inter-Regular.ttf", "assets\fonts\inter\Inter-Medium.ttf",
    "assets\fonts\inter\Inter-SemiBold.ttf", "assets\fonts\inter\Inter-Bold.ttf",
    "assets\fonts\jetbrains-mono\JetBrainsMono-Regular.ttf", "assets\fonts\jetbrains-mono\JetBrainsMono-Medium.ttf",
    "assets\fonts\doto\Doto.ttf",
    "assets\licenses\Inter-LICENSE.txt", "assets\licenses\JetBrainsMono-OFL.txt",
    "assets\licenses\Doto-OFL.txt", "assets\licenses\Lucide-LICENSE.txt",
    "hyprland\hyprland.lua", "hyprland\modules\appearance.lua", "hyprland\modules\binds.lua",
    "hyprland\modules\rules.lua", "hyprland\modules\startup.lua",
    "hyprland\hypridle.conf", "hyprland\hyprsunset.conf",
    "systemd\user\aether-shell.service", "systemd\user\aether-lock.service",
    "install.sh", "scripts\linux\install.sh", "scripts\linux\uninstall.sh", "scripts\linux\dev-stage.sh",
    "scripts\linux\aether", "scripts\linux\aether-lock-request", "scripts\linux\aether-lock.pam",
    "scripts\windows\validate.ps1", "scripts\windows\check-structure.ps1", "scripts\windows\preview.ps1",
    "tools\preview\Preview.qml",
    "README.md", ".github\assets\hero.svg", ".github\assets\details.svg",
    ".github\assets\palette.svg", ".github\assets\mark.svg",
    "docs\architecture.md", "docs\design-system.md", "docs\lockscreen.md",
    "docs\dependencies.md", "docs\development.md", "docs\project-structure.md", "docs\roadmap.md",
    "docs\feature-matrix.md", "docs\qa-checklist.md", "docs\installation.md",
    "docs\configuration.md", "docs\troubleshooting.md"
)
foreach ($rel in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot $rel))) { Add-Error ("Missing required file: " + $rel) }
}

# 2. Defaults vs schema top-level groups
try {
    $defaults = Get-Content -LiteralPath (Join-Path $RepoRoot "config\defaults\config.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    $schema = Get-Content -LiteralPath (Join-Path $RepoRoot "config\schema\config.schema.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($group in $schema.properties.PSObject.Properties.Name) {
        if (-not ($defaults.PSObject.Properties.Name -contains $group)) { Add-Error ("Defaults missing schema group: " + $group) }
    }
    foreach ($group in $defaults.PSObject.Properties.Name) {
        if ($group -ne "schemaVersion" -and -not ($schema.properties.PSObject.Properties.Name -contains $group)) {
            Add-Error ("Defaults group not in schema: " + $group)
        }
    }
} catch {
    Add-Error ("Config/schema check failed: " + $_.Exception.Message)
}

# 3. QML files
$qmlFiles = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot "shell") -Recurse -Filter "*.qml" | ForEach-Object { $_.FullName })
foreach ($file in $qmlFiles) {
    $rel = $file.Substring($RepoRoot.Length + 1).Replace('\', '/')
    $text = [System.IO.File]::ReadAllText($file)
    if ($text -match '(?m)^\s*imports\s*:') { Add-Error ($rel + " contains an invalid imports: property") }
    if ($text -match '(?m)^\s*import\s+[^\r\n]*\.\./\.\./\.\.') { Add-Error ($rel + " has an import that escapes the config root") }
}

# 4. Lock closure boundaries
$lockFiles = @("shell\lock.qml") + @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot "shell\lockscreen") -Filter "*.qml" | ForEach-Object { "shell\lockscreen\" + $_.Name })
foreach ($rel in $lockFiles) {
    $text = Get-Text $rel
    if ($text -match 'Config\.(update|enableWrites|resetSection|_write)\s*\(') { Add-Error ($rel + " calls a config write function") }
    foreach ($imp in (Get-ImportLines $rel)) {
        if ($imp -match '^import\s+qs\.services') { Add-Error ($rel + " imports main-shell services: " + $imp.Trim()) }
        if ($imp -cmatch '^import\s+Qs\.') { Add-Error ($rel + " has an invalid import: " + $imp.Trim()) }
        if ($imp -match '^import\s+Quickshell\.(Networking|Bluetooth|Hyprland)') { Add-Error ($rel + " imports forbidden backend: " + $imp.Trim()) }
        if ($imp -match '^import\s+Quickshell\.Services\.(Mpris|Notifications|Pipewire)') { Add-Error ($rel + " imports forbidden backend: " + $imp.Trim()) }
        if ($imp -match 'features') { Add-Error ($rel + " imports main-shell features: " + $imp.Trim()) }
    }
    if ($text -match 'console\.log\s*\(') { Add-Error ($rel + " uses console.log in the lock process") }
    if ($text -match 'Component\.onDestruction') { Add-Error ($rel + " uses Component.onDestruction (must not clean up/unlock on destruction)") }
    if ($text -match '(?i)function\s+(unlock|quit|reload|setUser)\b') { Add-Error ($rel + " defines a forbidden lock function") }
    if ($rel -ne "shell\lock.qml" -and $text -match 'IpcHandler') { Add-Error ($rel + " must not register an IpcHandler") }
    if ($rel -ne "shell\lockscreen\LockService.qml" -and $text -match 'Services\.Pam') { Add-Error ($rel + " imports PAM outside LockService") }
}
$lockQml = Get-Text "shell\lock.qml"
if (([regex]::Matches($lockQml, "IpcHandler\s*\{")).Count -ne 1) { Add-Error "shell/lock.qml must have exactly one IpcHandler" }
if ($lockQml -notmatch 'target:\s*"lock"') { Add-Error "shell/lock.qml IpcHandler target is not lock" }
if ($lockQml -notmatch 'function\s+request\(\):\s*bool') { Add-Error "shell/lock.qml request() must be explicitly typed bool" }
if ($lockQml -notmatch 'WlSessionLock\s*\{') { Add-Error "shell/lock.qml does not use WlSessionLock" }
$allLockText = ($lockFiles | ForEach-Object { Get-Text $_ }) -join "`n"
$falseLocks = ([regex]::Matches($allLockText, 'locked\s*=\s*false')).Count
if ($falseLocks -ne 1) { Add-Error ("Expected exactly one locked = false assignment in the lock closure, found " + $falseLocks) }
if ($allLockText -notmatch 'PamResult\.Success') { Add-Error "LockService does not reference PamResult.Success" }

# Config writes are opt-in; only the main shell enables them.
$configQml = Get-Text "shell\core\Config.qml"
if ($configQml -notmatch 'property\s+bool\s+writeEnabled:\s*false') { Add-Error "Config writeEnabled must default to false" }
if ($configQml -notmatch 'function\s+enableWrites\s*\(') { Add-Error "Config is missing enableWrites()" }
if ($configQml -notmatch 'if\s*\(!root\.writeEnabled\)') { Add-Error "Config does not refuse writes when disabled" }
if ((Get-Text "shell\shell.qml") -notmatch 'Config\.enableWrites\s*\(\s*\)') { Add-Error "shell.qml does not call Config.enableWrites()" }

# 5. Layer boundaries
foreach ($file in (Get-ChildItem -LiteralPath (Join-Path $RepoRoot "shell\ui") -Filter "*.qml")) {
    $rel = "shell\ui\" + $file.Name
    foreach ($imp in (Get-ImportLines $rel)) {
        if ($imp -match '^import\s+qs\.services') { Add-Error ($rel + " imports services") }
        if ($imp -match '^import\s+Quickshell') { Add-Error ($rel + " imports Quickshell: " + $imp.Trim()) }
    }
}
foreach ($file in (Get-ChildItem -LiteralPath (Join-Path $RepoRoot "shell\services") -Filter "*.qml")) {
    $rel = "shell\services\" + $file.Name
    foreach ($imp in (Get-ImportLines $rel)) {
        if ($imp -match '^import\s+qs\.(ui|features)') { Add-Error ($rel + " imports UI/features: " + $imp.Trim()) }
    }
}
foreach ($file in (Get-ChildItem -LiteralPath (Join-Path $RepoRoot "shell\features") -Recurse -Filter "*.qml")) {
    $rel = $file.FullName.Substring($RepoRoot.Length + 1).Replace('\', '/')
    foreach ($imp in (Get-ImportLines $rel)) {
        if ($imp -match '^import\s+Quickshell\.(Services|Networking|Bluetooth|Hyprland)') { Add-Error ($rel + " imports backend directly: " + $imp.Trim()) }
        if ($imp -match '^import\s+qs\.features') { Add-Error ($rel + " imports another feature: " + $imp.Trim()) }
    }
}

# 6. Main shell IPC and shortcuts
$shellQml = Get-Text "shell\shell.qml"
foreach ($targetName in @("launcher", "controlCenter", "notifications", "media", "calendar", "clipboard", "power", "overview", "wallpaper", "settings")) {
    if ($shellQml -notmatch ('target:\s*"' + [regex]::Escape($targetName) + '"')) {
        Add-Error ("shell/shell.qml missing IPC target: " + $targetName)
    }
}
$targetCount = ([regex]::Matches($shellQml, 'target:\s*"')).Count
if ($targetCount -ne 10) { Add-Error ("Expected 10 main-shell IPC targets, found " + $targetCount) }
foreach ($shortcut in @("launcher", "overview", "clipboard", "brightnessRaise", "brightnessLower")) {
    if ($shellQml -notmatch ('name:\s*"' + [regex]::Escape($shortcut) + '"')) {
        Add-Error ("shell/shell.qml missing GlobalShortcut: " + $shortcut)
    }
}

# 7. Hyprland Lua only
$allRepoFiles = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -File | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.FullName -notmatch '\\node_modules\\' })
foreach ($file in $allRepoFiles) {
    if ($file.Name -eq "hyprland.conf") { Add-Error ("hyprland.conf must not exist: " + $file.FullName) }
}
if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot "hyprland\hyprland.lua"))) { Add-Error "hyprland/hyprland.lua missing" }

# 8. Documentation set
foreach ($doc in @("installation.md", "configuration.md", "troubleshooting.md")) {
    if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot ("docs\" + $doc)))) { Add-Error ("Missing docs/" + $doc) }
}

# 9. LF line endings in source/runtime text files
$lfPatterns = @("install.sh", "shell\*.qml", "shell\*\*.qml", "shell\*\*\*.qml", "hyprland\*.lua", "hyprland\modules\*.lua",
    "systemd\user\*.service", "scripts\linux\*", "docs\*.md", "tests\windows\*.mjs", "config\defaults\*.json",
    "config\schema\*.json", "README.md", ".github\assets\*.svg")
$seen = @{}
foreach ($pattern in $lfPatterns) {
    foreach ($file in (Get-ChildItem -Path (Join-Path $RepoRoot $pattern) -File -ErrorAction SilentlyContinue)) {
        if ($seen.ContainsKey($file.FullName)) { continue }
        $seen[$file.FullName] = $true
        $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
        for ($i = 0; $i -lt $bytes.Length - 1; $i++) {
            if ($bytes[$i] -eq 13 -and $bytes[$i + 1] -eq 10) {
                Add-Error ("CRLF line ending in " + $file.FullName.Substring($RepoRoot.Length + 1))
                break
            }
        }
    }
}

if ($script:Errors.Count -gt 0) {
    Write-Host ("FAIL: " + $script:Errors.Count + " structure problem(s):") -ForegroundColor Red
    foreach ($err in $script:Errors) { Write-Host (" - " + $err) -ForegroundColor Red }
    exit 1
}

Write-Host "PASS: structure, ownership boundaries, IPC targets, Lua-only Hyprland config, line endings." -ForegroundColor Green
exit 0
