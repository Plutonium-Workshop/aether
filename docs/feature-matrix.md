# Windows vs Linux Validation Matrix

**Status key:** **Planned** — no implementation yet. **Windows static** — checkable without Linux. **Windows preview** — may be viewed in the isolated QtQuick preview harness. **Linux required** — actual behavior needs Arch/Hyprland (VM or bare metal). **Arch + Hyprland** — final proof requires real hardware.

Implementation source now exists for every planned feature. Windows-side checks that have actually run: pure JS tests (palette/contrast, config, layout, format/search, PAM reducer), static architecture/asset/link/label/import tests, PowerShell structure checks, JSON parsing, and `bash -n` syntax checks for shell scripts. Not run: `qmllint`, `qmlformat`, QtQuick preview, and **any** Arch/Hyprland runtime test. Status below is updated accordingly; "Implemented; not Linux-tested" means source exists and Linux proof is still required.

## 1. Development and validation

| Activity | Develop on Windows? | Validate on Windows? | Linux required for real proof? | Current status | Notes |
| --- | --- | --- | --- | --- | --- |
| Edit docs, config schema, QML, JS | Yes | Reading/static checks only | No | Implemented; not Linux-tested | Source lives in normal Windows paths. |
| Git version control | Yes | `git status`, `git diff --check` | No | Windows checks passed | `.gitattributes` present; repository is still uncommitted. |
| JSON syntax/schema | Yes | Yes | No | Windows checks passed (parse + group parity) | PowerShell `ConvertFrom-Json`; full JSON-Schema validation is not implemented. |
| Contrast/token math | Yes | Yes | No | Windows checks passed | Pure JS tests in `tests/windows/`. |
| QML syntax/format | Yes | `qmlformat` | No | Source present; not run | Needs local Qt tooling; none is installed on this Windows host. |
| QML lint, Qt-only files | Yes | `qmllint` | No | Source present; not run | Needs local Qt tooling; none is installed on this Windows host. |
| QML lint, full shell | Yes | **No** | Yes | Source present; not run | Needs Quickshell modules and `.qmlls.ini` on Arch. |
| Isolated visual preview | Yes | QtQuick `qml` runtime | No (not product proof) | Source present; not run | `tools/preview/` only; `preview.ps1` needs local Qt 6 `qml.exe`. |
| Shell startup/load | Editing only | **No** | Yes | Implemented; not Linux-tested | Quickshell does not run on Windows. |
| Hyprland layer/window behavior | Editing only | **No** | Arch + Hyprland | Implemented; not Linux-tested | Layer shell, keyboard focus, workspace data. |
| Multi-monitor/HiDPI | Editing only | **No** | Arch + Hyprland | Implemented; not Linux-tested | Mix of real outputs/scales; VM partial. |
| Performance/resource use | Editing only | **No** | Arch + Hyprland | Implemented; not Linux-tested | Real compositor and GPU. |
| Accessibility on Linux stack | Editing only | Partial static review | Arch + Hyprland | Implemented; not Linux-tested | Screen reader/focus behavior needs Linux. |

## 2. Feature matrix

| Feature | Windows-side work | Windows validation | Linux proof required | Current status | Main limitation |
| --- | --- | --- | --- | --- | --- |
| Design tokens / themes | Full | JSON, contrast tests | Font loading, scaling | Implemented; not Linux-tested | QtQuick preview fixture exists in `tools/preview/` but was not run on this host. |
| QML primitives | Full | Static review only (no Qt tooling) | Quickshell load, input, accessibility | Implemented; not Linux-tested | `qmllint`, `qmlformat` and visual preview were not run here. |
| Configuration persistence | Full | JSON parse + group parity | File write/rename, restart persistence | Implemented; not Linux-tested | Full JSON-Schema validation is not implemented; atomic rename and XDG paths need Linux test. |
| Wallpaper background layer | Layout/math | Source review | Hyprland layer, scaling, multi-output, GPU use | Implemented; not Linux-tested | Quickshell layer-shell behavior can only be tested on Linux; preview fixture not run. |
| Wallpaper picker + dynamic accent | Palette/filter logic, UI | Token/contrast tests | File discovery, thumbnails, ColorQuantizer, live apply | Implemented; not Linux-tested | `ColorQuantizer` only runs in Quickshell. |
| Lock screen visuals | Full layout | Layout math tests, static review | Real lock surface, fonts, scaling, wallpaper | Implemented; not Linux-tested | Preview fixture not run; must not be called a lock screen until PAM/WlSessionLock tested. |
| Lock authentication (PAM) | UI states and pure state logic | **No** | Arch VM then bare metal | Implemented; not Linux-tested | Real PAM prompts, `error`→`completed(Error)` ordering, `MaxTries`, `pam_faillock`, missing config. |
| Lock fail-closed behavior | Code review | **No** | Arch VM then bare metal | Implemented; not Linux-tested | Requires killing locker while locked; disposable environment. |
| Lock IPC helper | State logic and path checks | **No** | Arch VM then bare metal | Implemented; not Linux-tested | Root-level `IpcHandler`, `--any-display`, exact `true` check, visible failure; Phase 3 pre-work gate. |
| Lock idle/suspend triggers | Config only | **No** | Arch + Hyprland | Implemented; not Linux-tested | `hypridle`, `loginctl`, suspend/resume hardware. |
| Lock optional indicator | Battery-line UI | Static review | Real UPower battery/charging state, hidden when absent | Implemented; not Linux-tested | Battery only in v1; no network/Bluetooth/weather on the locker (scope decision in README). |
| Top bar | Full layout | Static review | Hyprland data, per-screen placement, real status | Implemented; not Linux-tested | Preview fixture not run; no fake status will be shipped. |
| Application launcher | Search UI/logic | Pure search scoring tests | Real `DesktopEntries`, launching, focus, IME | Implemented; not Linux-tested | Real installed `.desktop` entries only. |
| Control center | Layout/state UI | Static review | Real PipeWire/NM/Bluetooth/UPower state, errors | Implemented; not Linux-tested | Each backend must be tested separately. |
| Notifications | Layout/grouping logic | Static review | Owning D-Bus name, real apps, actions, DND | Implemented; not Linux-tested | Only one notification daemon can own the bus name. |
| Media panel | Layout/controls UI | Static review | MPRIS players, artwork, capability flags, multiple players | Implemented; not Linux-tested | Player compliance varies. |
| Workspace overview | Layout/keyboard logic | Static review | Hyprland workspace data, switching, focus, multi-monitor | Implemented; not Linux-tested | Live viewports deferred. |
| Calendar and clock | Full | Pure date-format tests | Local timezone, locale, midnight rollover, DST | Implemented; not Linux-tested | System clock/DST behavior needs Linux. |
| Clipboard history | Layout/search UI | Parsing tests | `wl-clipboard`/`cliphist` watchers, sensitive hint, restore, clear | Implemented; not Linux-tested | Restores to clipboard and closes; automatic paste is out of v1 scope (recorded in README). Quickshell has no history API. |
| Power menu | UI/confirm flow | Static review | Real `systemctl`/UWSM/loginctl actions, Polkit, suspend | Implemented; not Linux-tested | Never simulate; untested power actions stay off. |
| Settings | Full UI/schema | JSON parse + group parity, token tests | Live apply, persistence, unavailable states | Implemented; not Linux-tested | System-dependent controls need backends. |
| OSD | Layout/queue logic | Static review | Volume/brightness/mic/output events, dedupe, timing | Implemented; not Linux-tested | Brightness/OSD keys need Linux. |
| Brightness | Slider binding UI | Static review | `brightnessctl` permissions/device, no polling | Implemented; not Linux-tested | External DDC not in v1. |
| Night light | Toggle/slider UI | Static review | `hyprsunset`, CTM support, state readback | Implemented; not Linux-tested | Unavailable if package/compositor feature missing. |
| Audio | Control UI | Static review | PipeWire/WirePlumber devices, volume, mute, hotplug | Implemented; not Linux-tested | Native Quickshell PipeWire module. |
| Network | Control UI | Static review | NetworkManager Wi-Fi scan/connect, secrets, errors, restart | Implemented; not Linux-tested | Native Quickshell networking module. |
| Bluetooth | Control UI | Static review | BlueZ adapter present/absent/off, pairing, devices | Implemented; not Linux-tested | Native Quickshell Bluetooth module. |
| Power/battery | Control UI | Static review | UPower, power-profiles-daemon, critical battery, suspend | Implemented; not Linux-tested | Hide when hardware/service absent. |
| Installation | One-command GitHub entry, package/service setup, backups, PAM prompt | `bash -n`/`sh -n` syntax checks and static checks only | Arch VM install/rollback, existing-config backup, package transaction, service enablement, PAM | Implemented; not Linux-tested | Never run Linux installer on Windows. The installer has never been executed on Arch. |
| Session launcher (`aether`) | Command plus static review | `sh -n` syntax and static checks only | TTY UWSM Hyprland start, service start inside Hyprland, refusal paths | Implemented; not Linux-tested | `uwsm start -e -D Hyprland hyprland.desktop` and Hyprland session startup are untested on Arch. |
| Weather | Deferred | — | — | Not in v1 | Needs an approved provider; no placeholder. |

## 3. What a Windows preview must never be used to claim

A green preview or lint result does **not** mean:

- Quickshell can load the component.
- The top bar reserves the right layer-space or stays above/below windows correctly.
- The lock screen locks anything.
- PAM prompts, failures, or lockout work.
- Notifications, media, network, Bluetooth, or audio reflect real devices.
- The overlay receives keyboard focus or gives it back on Hyprland.
- A pointer target is usable on a real touchpad or at 200% scaling.
- Animations are smooth or idle resource use is acceptable.

## 4. Evidence required before "done"

| Claim | Minimum evidence |
| --- | --- |
| Static formatting/tokens | Windows static checks pass; contrast report regenerated. |
| Pure visual primitive | Windows preview viewed + Qt-only lint; later Quickshell load on Arch. |
| Lock screen complete | Arch VM lock checklist plus bare-metal Arch + Hyprland PAM/fail-closed/multi-monitor checks. |
| System control complete | Real device/service test on Arch, including missing-service and restart tests. |
| Installer complete | Fresh Arch VM install, existing-config backup test, recovery test, then bare-metal test. |
| Release complete | Full Phase 9 QA checklist on Arch + Hyprland; known limits documented. |

Record results with the labels from [development.md](development.md#6-reporting-status-and-evidence). Update this matrix's status column only with what was actually observed.
