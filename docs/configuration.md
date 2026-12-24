# Aether Configuration

**Status:** Implemented in source and checked by Windows static tests. Not yet tested on Arch Linux.  
**Owner:** `shell/core/Config.qml` reads and writes the single user configuration file. QML features never own preferences.

## 1. Files and locations

| File | Location | Owner | Notes |
| --- | --- | --- | --- |
| Bundled defaults | `~/.config/quickshell/aether/config/defaults/config.json` (in repo: `config/defaults/config.json`) | Aether runtime copy | Source of truth for defaults. Read-only for the user. |
| Schema | `~/.config/quickshell/aether/config/schema/config.schema.json` | Aether runtime copy | Reference schema for validation and editors. |
| User configuration | `${XDG_CONFIG_HOME:-~/.config}/aether/config.json` | Config service | Created from defaults by the installer if absent. Never overwritten by upgrades. |
| Previous good copy | `${XDG_CONFIG_HOME:-~/.config}/aether/config.json.bak` | Config service | Written before each successful save. |
| Launcher recents | `${XDG_STATE_HOME:-~/.local/state}/aether/launcher.json` | `LauncherService` | Separate from config. Written atomically. |
| Palette cache | `${XDG_CACHE_HOME:-~/.cache}/aether/palette.json` | `WallpaperService` | Keyed by wallpaper path, size and modification time. Read by the locker. |

## 2. Load, validation, and save rules

1. Defaults load from the bundled `config/defaults/config.json`. If the file is missing or invalid, built-in fallback defaults are used and a warning is logged once.
2. The user file is read at startup. A missing file uses defaults; the main shell creates it from defaults when it starts (the locker never creates or writes the file). Invalid JSON is not silently overwritten:
   - The previous good `config.json.bak` is loaded if it parses.
   - If no backup is usable, built-in defaults are used.
   - `Config.loadWarning` records the problem; Settings shows it in a notice banner.
3. Validation merges the user file over defaults, repairs invalid types or out-of-range values, and preserves unknown keys.
4. A file with a newer `schemaVersion` is treated as read-only. Writes are refused and Settings explains why.
5. Every save writes the complete validated JSON atomically through `sh`:
   - Copy the current file to `config.json.bak`.
   - Write `config.json.tmp`.
   - Rename the temporary file over `config.json`.
   - Failures set `Config.saveError`, shown in Settings; the old file stays intact.
   - File permissions are restricted with `umask 077`.
6. Settings applies changes live through `Config.update(path, value)` and `Config.resetSection(section)`. Each call validates, emits `changed()`, then saves. Writes are disabled by default in `Config`; only the main shell (`shell/shell.qml`) calls `Config.enableWrites()`. When writes are disabled, `update()`, `resetSection()`, and `_write()` refuse with `false`.
7. The locker calls `Config.reloadReadOnly()` when a lock starts. It never enables writes and never writes user config. Lock-screen changes therefore apply at the next lock, not to an already active lock screen.

### 2.1 Legacy and broken files

- Do not delete a broken user file to "fix" it. Settings shows the load warning and whether the backup was used.
- Backup recovery is manual by design: inspect, fix, and save through Settings or replace the file with the `.bak` copy.
- Unknown keys are kept when Aether saves. An older shell does not erase settings it does not understand.

## 3. Configuration reference

Defaults match `config/defaults/config.json`. All numeric ranges match `config/schema/config.schema.json`.

### 3.1 Top level

| Key | Type | Default | Notes |
| --- | --- | --- | --- |
| `schemaVersion` | integer | `1` | Future migrations run in order before validation. |

### 3.2 `appearance`

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `theme` | string | `"midnight"` | Built-in Midnight theme. |
| `accentMode` | `"frost"` \| `"signal"` \| `"dynamic"` | `"frost"` | Frost is the default pale blue accent. Signal is the fixed red preset. Dynamic derives an accent from the current wallpaper. |
| `wallpaper` | string | `"assets/wallpaper/aether-default.png"` | Bundled relative path, absolute path, or `file://` URL. Relative paths resolve inside the Quickshell config root. |
| `wallpaperFit` | `"fill"` \| `"fit"` \| `"center"` | `"fill"` | Background scaling mode. |
| `surfaceOpacity` | number `0.85`–`1.0` | `1.0` | Panel fill opacity. Text-bearing fills never render below 88% opacity. Settings slider starts at 0.88. |
| `reducedMotion` | boolean | `false` | Removes translation, scale, loops and non-essential animation. State feedback stays immediate. |

Dynamic accent notes:

- `WallpaperService` quantizes the wallpaper once with `ColorQuantizer` (`rescaleSize: 64`, `depth: 3`) and caches the result with a path + size + modification-time key.
- Only `accentPrimary`, `accentOn`, `accentContainer`, `accentOnContainer`, `accentSecondary` and the focus color change with the accent. Status colors and dark surfaces stay fixed.
- Monochrome results, error-red colors and colors that fail contrast guards fall back to Frost. `WallpaperService.cacheStatus` and the Wallpaper panel show the reason.
- The lock screen reads the cached palette for its lock wallpaper. A cold cache falls back to Frost rather than quantizing a large image while locking.

### 3.3 `typography`

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `uiFamily` | string | `"Inter"` | Interface family. Bundled and loaded at runtime. |
| `monoFamily` | string | `"JetBrains Mono"` | Metadata, labels and code-like text. Bundled. |
| `displayFamily` | string | `"Doto"` | Dot-matrix numerals only (lock/bar seconds, workspace numbers, timer numerals). Bundled. |
| `scale` | number `0.85`–`1.25` | `1.0` | Scales text sizes and line heights, including the lock screen. Spacing and layout do not scale. |

Changing a family to an unbundled name uses that installed system font if present. The lock clock uses the configured UI family; Inter remains the default.

### 3.4 `animations`

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `enabled` | boolean | `true` | When off, `Motion.reduced` is true and motion durations become zero. |

### 3.5 `desktop`

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `barModules` | array of `"workspaces"`, `"clock"`, `"status"` (unique) | all three | Visible top-bar islands. |
| `showSeconds` | boolean | `false` | Adds Doto seconds to the bar clock. When off, the bar clock runs at minute precision. |
| `launcherRecentCount` | integer `0`–`20` | `8` | Recently launched apps kept for launcher ranking. |
| `launcherFavorites` | array of desktop entry IDs | `[]` | Pinned apps shown first and marked with a star. Edited with the launcher star button or Settings. |

### 3.6 `lock`

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `use24Hour` | boolean | `true` | 24-hour lock clock (`HH:MM`) or 12-hour clock with `AM`/`PM`. |
| `showSeconds` | boolean | `true` | Dot-matrix seconds in the accent color. |
| `dateFormat` | string (1–60 characters) | `"dddd, d MMMM"` | Qt date pattern for the local date line. |
| `clockScale` | number `0.85`–`1.15` | `1.0` | Extra scale on top of the responsive clock formula. The clock still shrinks to fit the output. |
| `wallpaperSource` | `"theme"` \| `"custom"` | `"theme"` | Use the desktop wallpaper or a separate lock image. |
| `wallpaper` | string | `""` | Custom lock image path or `file://` URL when `wallpaperSource` is `"custom"`. Empty or unreadable falls back to an opaque gradient. |
| `dim` | number `0.0`–`0.3` | `0.0` | Uniform dark layer above the base scrim and below the reading veil. It can only increase contrast. |
| `optionalInfo.battery` | boolean | `false` | Shows the read-only battery line when a UPower battery exists. Hidden when no battery exists. |

No network, Bluetooth, notification, media or weather content appears on the lock screen in v1.

### 3.7 `system`

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `notificationPreviews` | boolean | `true` | When off, toasts and the notification rail show only the application name and a preview-hidden line. Action labels are hidden too. |
| `doNotDisturb` | boolean | `false` | Keeps notifications in the rail and suppresses toasts. Turning it on clears current toasts. |
| `clipboardEnabled` | boolean | `true` | Runs the cliphist capture watchers when `cliphist` and `wl-clipboard` are available. |
| `clipboardLimit` | integer `5`–`500` | `50` | Entries kept; older entries are trimmed after a refresh. |
| `clipboardClearOnLogout` | boolean | `true` | Runs `cliphist wipe` before logout, restart and shut down. Suspend and lock keep history. |
| `nightLightTemperature` | integer `2500`–`6500` | `4000` | Kelvin value sent to `hyprsunset` when night light is on. 2500 K is warmest. |

## 4. Editing without Settings

Settings is the supported editor: it validates input, shows save errors and writes atomically. If you edit `config.json` by hand, keep valid JSON and stay inside the schema ranges. A running shell keeps the values loaded at startup until the shell is restarted; the next lock re-reads the lock sections read-only. Malformed files trigger the backup/defaults behavior described above.

## 5. Privacy

- Wi-Fi passphrases are passed directly to NetworkManager and are never written to config or logs.
- PAM responses stay in memory; the lock screen never writes them anywhere.
- Clipboard history and notifications live outside the config file; clipboard history stays in cliphist's own store and notifications stay in memory.
- No telemetry, analytics or automatic network requests exist in v1.
