# Aether Project Structure

**Status:** Implemented. The tree below exists with real files plus a few additions: `install.sh` (GitHub entry point), `scripts/linux/aether` (the installed `aether` command), `shell/features/overlay/` and `shell/features/osd/`, `shell/ui/TextButton.qml`, settings-local `SettingToggleRow.qml`/`SettingSliderRow.qml`, `shell/lockscreen/`, `tests/windows/static.test.mjs`, `scripts/windows/`, and `tools/preview/Preview.qml`. Linux runtime is not yet tested.

## 1. Repository tree

```text
aether/
├── README.md
├── install.sh                       # GitHub one-command installer entry point
├── LICENSE                          # GPL-3.0 (existing)
├── .gitignore
├── .gitattributes                   # LF for scripts/QML/JS/docs
├── .editorconfig
├── .github/
│   └── assets/                      # README artwork (hero, details, palette, mark); not installed
├── docs/
│   ├── architecture.md
│   ├── design-system.md
│   ├── lockscreen.md
│   ├── dependencies.md
│   ├── development.md
│   ├── project-structure.md
│   ├── roadmap.md
│   ├── feature-matrix.md
│   ├── installation.md
│   ├── configuration.md
│   └── troubleshooting.md
├── shell/                           # → ~/.config/quickshell/aether/
│   ├── shell.qml                    # main entry
│   ├── lock.qml                     # dedicated locker entry
│   ├── core/                        # tokens, config, pure logic singletons/JS
│   │   ├── Theme.qml
│   │   ├── Typography.qml
│   │   ├── Spacing.qml
│   │   ├── Shape.qml
│   │   ├── Motion.qml
│   │   ├── Config.qml
│   │   ├── Format.qml
│   │   └── lib/                     # pure JS: palette, contrast, search, layout math
│   ├── ui/                          # reusable presentational primitives
│   │   ├── Surface.qml
│   │   ├── Icon.qml
│   │   ├── IconButton.qml
│   │   ├── TextField.qml
│   │   ├── Slider.qml
│   │   ├── Toggle.qml
│   │   └── ...
│   ├── services/                    # system adapters (Linux/Quickshell imports)
│   │   ├── WorkspaceService.qml
│   │   ├── AudioService.qml
│   │   ├── NetworkService.qml
│   │   ├── BluetoothService.qml
│   │   ├── MediaService.qml
│   │   ├── NotificationService.qml
│   │   ├── PowerService.qml
│   │   ├── LauncherService.qml
│   │   ├── BrightnessService.qml
│   │   ├── ClipboardService.qml
│   │   └── WallpaperService.qml
│   ├── features/
│   │   ├── bar/
│   │   ├── control-center/
│   │   ├── launcher/
│   │   ├── notifications/
│   │   ├── media/
│   │   ├── workspace-overview/
│   │   ├── wallpaper/
│   │   ├── calendar/
│   │   ├── osd/
│   │   ├── clipboard/
│   │   ├── power/
│   │   └── settings/
│   └── lockscreen/                  # lock-only UI; imported only by lock.qml
├── assets/                          # → copied into runtime config root
│   ├── fonts/                       # Inter, JetBrains Mono, Doto + OFL texts
│   ├── icons/                       # Lucide-derived SVGs + Aether custom icons + licenses
│   ├── wallpapers/                  # default Aether wallpaper(s), licensed
│   └── images/                      # any other static visual assets
├── themes/                          # → copied into runtime config root
│   ├── default/                     # Midnight theme tokens
│   └── presets/                     # optional Signal accent, other approved presets
├── config/                          # → copied into runtime config root
│   ├── defaults/config.json
│   └── schema/config.schema.json
├── hyprland/
│   ├── hyprland.lua                 # Lua only (Hyprland 0.57+)
│   ├── modules/                     # binds.lua, rules.lua, startup.lua, appearance.lua
│   ├── hypridle.conf                # still hyprlang
│   └── hyprsunset.conf              # optional
├── systemd/user/
│   ├── aether-shell.service
│   └── aether-lock.service
├── scripts/
│   ├── linux/                       # Arch installer, aether command, uninstall, dev-stage, helpers
│   └── windows/                     # validate.ps1, check-structure.ps1, preview.ps1
├── tools/
│   └── preview/                     # Windows-only QtQuick preview harness
└── tests/
    └── windows/                     # static checks and pure-logic tests
```

This follows the requested structure, with one deliberate change: `shell/` is split into **`core/`, `ui/`, `services/`, `features/`, `lockscreen/`** instead of separate `modules/` and `widgets/` folders. The reason is the one-way dependency rule: presentation primitives (`ui/`) must not import system adapters (`services/`). A separate generic `modules/` folder tends to become a second home for mixed UI and logic. Feature-specific widgets live inside their feature.

## 2. Runtime install mapping

The installer copies runtime pieces into one Quickshell config root:

```text
~/.config/quickshell/aether/
├── shell.qml
├── lock.qml
├── core/
├── ui/
├── services/
├── features/
├── lockscreen/
├── assets/
├── themes/
└── config/
    ├── defaults/
    └── schema/
```

Why copy `assets/`, `themes/`, and `config/` into the config root? Quickshell restricts runtime access to files inside the active config directory. Root-relative imports and assets inside the config root work in both running processes. QML resolves runtime files through helpers such as `Quickshell.shellPath("assets/fonts/...")`; it never uses `../` to escape to the repository.

Both entries sit at the config root:

- Main shell: `qs -c aether` → `shell.qml`.
- Locker: `qs --no-duplicate -p ~/.config/quickshell/aether/lock.qml`.

The repository-root `install.sh` is the GitHub entry point: it runs `scripts/linux/install.sh` from a checkout, or downloads the main branch archive first when started from the raw GitHub URL. The Arch installer adds package installation, service enablement, backups, PAM, systemd units, Hyprland configuration, the lock helper, and `/usr/local/bin/aether` around the same runtime copy. A separate staging script (`scripts/linux/dev-stage.sh`) copies only the runtime set into a staging config root for Linux development without replacing an existing config.

User files never live in the installed config root: see the data-path table in [3. Source and install layout](architecture.md#3-source-and-install-layout) of the architecture document.

## 3. Ownership rules inside `shell/`

| Layer / folder | May import | Must not import | Responsibility |
| --- | --- | --- | --- |
| `core/` | QtQuick/QtQml primitives, pure JS | Services, feature UI, Wayland windows | Tokens, config I/O and validation, formatting, pure algorithms. |
| `ui/` | QtQuick, `core/` tokens | `Quickshell.Services.*`, `Quickshell.Networking`, `Quickshell.Bluetooth`, `Quickshell.Hyprland`, feature code | Reusable visual controls. Data in via properties, actions out via signals. |
| `services/` | Quickshell modules, `core/`, `Quickshell.Io`, helper scripts | Feature UI and layout | State adapters, backend actions, availability/errors. |
| `features/*` | `ui/`, `core/`, `services/` | Raw backend modules (prefer going through a service), other features | Screens, overlays, local view state, keyboard handling. |
| `lockscreen/` | `ui/` subset, `core/`, `LockService`, and a read-only UPower adapter used only for the optional battery line | Bar/launcher/network/media/notification/Bluetooth services; network or Bluetooth indicators | Lock UI and shared lock state only. It must stay small and auditable. |
| `shell.qml` | `core/`, `services/`, features, `Quickshell` | Backend logic inline | Composition root: one service set, per-screen windows, lazy overlays, global shortcuts. |
| `lock.qml` | `core/`, `lockscreen/`, PAM/Wayland modules, `Quickshell.Io` for the root-level `lock` handler | Main shell features and services; networking or Bluetooth | Minimal resident locker entry. Full lock layout on every output from one shared state. |

A service is created once at the root. Per-screen delegates bind to it. A feature never constructs its own `Process`, timer, or backend service inside a screen loop.

User theme overrides live only at `${XDG_CONFIG_HOME:-~/.config}/aether/themes/` and are read as data; the shipped `themes/` directory inside the config root holds built-in read-only tokens. Custom themes are not placed in the installed config root.

## 4. Naming and QML conventions

- QML component files: `PascalCase.qml`; one public type per file.
- Singletons: `pragma Singleton`; root component type follows Quickshell 0.3.2 conventions; register explicitly where required.
- JavaScript modules: camelCase filenames, pure functions, no side effects at import time.
- IDs and properties: camelCase. Signals describe what happened in past tense (`valueMoved`, `authenticationFailed`).
- Imports: relative directory imports inside the config root (`import "core"` from the root, `import "../core"` one level down, `import "../../services"` two levels down). Do not use Quickshell `qs.*` root-relative imports: Quickshell 0.3.2 misresolves their singletons under Qt 6.12. Never use deprecated `root:` imports or leave the config root.
- Assets: lowercase kebab-case (`lock-battery.svg`). Icon names match the icon token map.
- User-facing strings are plain text in components for v1. No translation framework is introduced until needed; avoid concatenated sentence fragments that would block future localization.
- C++ is not planned. If a future feature truly needs C++, add a documented ADR first; do not introduce a build step now.

## 5. Files and generated content

- `.qmlls.ini` is generated by Quickshell inside the installed config root. It is machine-specific and gitignored. Never commit it.
- `tools/preview/` is excluded from install copies.
- `tests/`, `docs/`, `.freebuff/`, `.git/`, and tools are never installed to the runtime config root.
- Wallpapers from users stay outside the repo. Bundled wallpapers are only those with clear redistribution rights (project-created or licensed with a notice).
- Fonts ship with their original OFL license files. Icons ship with their license notice.
- No generated duplicate copies of shared code inside `shell/`; one source tree, one install mapping.

## 6. What is deliberately absent

- No empty placeholder folders.
- No placeholder QML, fake service, mock PAM prompt, or dummy wallpaper.
- No committed `.vscode/` settings; local editor configuration stays untracked.
- No weather, system tray, live workspace previews, DDC/CI brightness, or clipboard paste injection in v1.
- No extra license, contributor guide, or CI workflow beyond the requested scope.

See [roadmap.md](roadmap.md) for the remaining Arch validation work.
