# Aether Roadmap

**Status:** Owner approved the full plan. Implementation source for Phases 2–8 is written and passes Windows logic/static/syntax checks. **Phases 3, 5, 7, 8 and 9 exit gates are still open until tested on Arch Linux + Hyprland.** The lock screen must not be treated as proven safe before Phase 3 checks pass.

Each phase ends with a review of evidence. A component is not complete because files exist. It is complete when the required checks pass and its status label reflects the environment actually tested. Status labels are defined in [development.md](development.md#6-reporting-status-and-evidence).

## Phase 1 — Project foundation

**Objective:** Define the product, architecture, design, dependencies, and workflow before implementation.

**Deliverables (this package):**

- Complete technical architecture with process, service, config, security, and failure model.
- Windows development setup and validation guide.
- Proposed directory structure and install mapping.
- Verified dependency list, split into Windows tools and Arch runtime packages.
- Complete design-system specification with measured contrast tokens.
- Detailed lock-screen layout and security specification.
- Phased roadmap and Windows-versus-Linux validation matrix.

**Exit gate:** Project-owner approval of this plan. No code from Phase 2 starts before that approval.

## Phase 2 — Design system

**Objective:** Make the visual system real and reusable before building screens.

**Work:**

- Create `shell/core/` token singletons for color, typography, spacing, shape, and motion; pure JS palette and contrast helpers.
- Create `config/defaults/config.json`, `config/schema/config.schema.json`, the `Config` loader/merger/atomic writer, and configuration documentation draft.
- Add font and icon assets with licenses; create token mapping.
- Create `shell/ui/` primitives: Surface, Icon, IconButton, TextField, Slider, Toggle, ListRow, SectionHeader, SegmentedControl, StatusDot, ProgressLine, EmptyState.
- Set up `.gitignore`, `.gitattributes`, `.editorconfig`, and `.vscode/settings.json`.
- Add Windows-only `tools/preview/` harness and fixtures for presentational primitives; include a visible preview banner.
- Add `qmllint`/`qmlformat` validation helpers and a token contrast check.
- Set up a Linux staging script that copies runtime files to a staging config root without touching an existing personal config.
- Create `docs/configuration.md` and keep the design system doc in sync.

**Checks:** Windows QML syntax/format; token contrast math; JSON schema validation; pure JS tests if used; Qt-only preview load on Windows. Linux: Quickshell loads the token/primitive set in a minimal test root and generates `.qmlls.ini`; run Linux `qmllint`.

**Exit gate:** Design tokens are the only style source; primitives pass checks and preview; no feature or system integration is mixed into `ui/`.

## Phase 3 — Lock screen

**Objective:** Build and prove the signature security surface before the rest of the desktop.

**Work:**

- **IPC pre-work gate:** build a minimal `lock.qml` with a root-level `IpcHandler` for target `lock` and `request(): bool`; prove the helper pattern (`--any-display`, canonical path, exact `true` check) works while idle and locked, including with `WAYLAND_DISPLAY` unset. Stop and revise if it fails.
- Implement `lock.qml` and `shell/lockscreen/` presentation: wallpaper, protected readability plateau plus fade, clock/seconds, date, dot rule, full auth field on every output, states, optional battery line.
- Implement `LockService`: shared draft and state across all lock surfaces, generation-safe PAM conversations, `error()`/`completed(Error)` and `MaxTries`/lockout handling, `WlSessionLock` state machine, focus on any output, fail-closed behavior, no unlock IPC.
- Add read-only lock config handling and palette cache consumption.
- Add `scripts/linux/aether-lock-request`, systemd user units, and the PAM policy template with installer steps.
- Add session triggers in `hyprland/modules` and `hypridle.conf`: lock key, idle, pre-sleep.
- Document PAM install, backup, and recovery.
- Run the Phase 3 test checklist in [lockscreen.md](lockscreen.md) on a disposable Arch VM, then on bare metal Arch + Hyprland.

**Checks:** Windows static/contrast/layout math; Arch VM lock tests; bare-metal PAM, `pam_faillock`, IPC, focus-per-output, fail-closed, hotplug, and suspend/resume tests.

**Exit gate:** IPC gate and helper failure path pass; only `PamResult.Success` unlocks; `error` followed by `completed(Error)` and PAM lockout handling are correct; crash-while-locked fails closed; every output is covered and accepts input; no credential logging; real Arch + Hyprland lock/unlock passes. If the lock cannot be proven safe, do not proceed to Phase 4.

## Phase 4 — Core desktop

**Objective:** Establish the daily-use shell surfaces with the shared design system.

**Work:**

- Background wallpaper layer (in-shell, with fallback gradient).
- Per-screen top bar: workspace cluster, clock/date island, status cluster; hover/click popovers.
- Application launcher with installed `DesktopEntries`, live keyboard search, favorites/recents state, empty/error states, configurable shortcut.
- Control center shell with grouped rows and unavailable states; wire real integrations as they become available in Phase 5, never with fake data.
- Notification server, toast queue, notification rail, DND state, grouping, clear-all.
- Global shortcuts, IPC handlers, lazy overlay lifecycle, layer-shell keyboard focus.

**Checks:** Windows static/preview for pure visuals; Linux VM for QML load and window placement; Arch for Hyprland workspaces, layer behavior, keyboard navigation, and notifications from real apps.

**Exit gate:** Bar, launcher, control center, and notification surfaces run on Arch + Hyprland without fake state; unavailable states behave correctly; shortcuts and focus handling work; no polling loops.

## Phase 5 — System integrations

**Objective:** Make system controls real and resilient.

**Work:**

- Audio: default output/input, per-device volume, mute, device changes, error states via PipeWire.
- Network: Wi-Fi scanning/connection/security prompts, wired status, errors, NetworkManager restart recovery.
- Bluetooth: adapter state, scanning, pair/connect/trust/remove, adapter absent/off states.
- Media: MPRIS player list, active-player selection, metadata/artwork fallback, supported controls only, seek when allowed.
- Workspaces: Hyprland 0.57 workspace state, switching, occupied indicators, overview data.
- Power: battery/UPower, power profiles when PPD exists, power menu (lock, logout, suspend, restart, shutdown) with confirmations and real OS actions.
- Brightness: internal backlight via `brightnessctl`; key handling; no polling.
- Night light: optional `hyprsunset`; unavailable state otherwise.
- OSD: volume, brightness, microphone mute, output change, battery warnings; deduplicated and auto-dismissed.

**Checks:** Linux VM for UI/error paths where possible; real Arch + hardware for audio, Wi-Fi, Bluetooth, suspend, multi-player MPRIS, power actions. Service-restart tests (NetworkManager, WirePlumber, player close, Bluetooth off).

**Exit gate:** Each control reflects real state; missing services degrade as specified; no credential leaks; performance rules respected.

## Phase 6 — Additional utilities

**Objective:** Complete the rest of the desktop surface.

**Work:**

- Wallpaper picker: local gallery, previews, fit modes, current indicator, crossfade, optional dynamic accent from ColorQuantizer, contrast guard, cache.
- Calendar: local date/time, month navigation, today highlight, keyboard navigation; no external account.
- Clipboard: `cliphist` + `wl-clipboard` integration, search, restore to clipboard and close, delete/clear, pause/disable, limits, clear-on-logout, sensitive-state handling, image badge, no content logging. Automatic paste injection is not in v1 unless the owner approves the scope change listed in the README.
- Settings: centralized categories (Appearance, Typography, Animations, Desktop, Lock screen, System), live apply, reset, validation feedback, persistence.
- Power menu polish and confirmations (if not finished in Phase 5).
- Complete `docs/configuration.md` with keys, defaults, migration, and file locations.

**Checks:** Windows token/config/preview checks; Arch VM for settings/persistence and wallpaper; Arch hardware for clipboard watchers and sensitive hint; restart tests for persistence.

**Exit gate:** All settings persist across restarts; clipboard obeys limits/disable/clear; wallpaper and palette update consistently; calendar uses local time; no fake features or weather placeholder.

## Phase 7 — Integration

**Objective:** Make separate components behave as one environment.

**Work:**

- Wire documentation, wallpaper, calendar, clipboard, OSD, settings, and power into the bar/control center/keyboard flows.
- Verify theme changes update every surface and the next lock; verify config persistence and last-known-good fallback.
- Check shared tokens across all features; remove any local styling drift.
- Check layouts at 800×600, 1366×768, 1920×1080, 2560×1440, ultrawide, portrait, 100–200% scaling, larger type.
- Check multi-monitor hotplug, output removal, and mixed DPI.
- Accessibility pass: keyboard paths, focus order, names, contrast, reduced motion, non-color cues.
- Performance pass: idle CPU/GPU/memory, overlay open/close cycles, animation smoothness, no leaking delegates/processes/timers.
- Failure drills: kill/restart each optional service; confirm the shell remains usable.

**Checks:** Windows static; Arch VM; bare-metal Arch + Hyprland for mixed DPI/multi-monitor, accessibility, performance, suspend.

**Exit gate:** No critical token or behavior inconsistency; all features resilient to missing optional services; performance and accessibility checks recorded.

## Phase 8 — Arch Linux deployment

**Objective:** Provide a reliable, reversible installation.

**Work:**

- Root `install.sh` GitHub entry point, `scripts/linux/install.sh`, and the installed `/usr/local/bin/aether` command:
  1. Check Arch Linux and required base conditions.
  2. Check required packages and versions; detect missing packages.
  3. Explain the package transaction and file changes; ask for confirmation.
  4. Back up existing Quickshell, Hyprland, hypridle, PAM policy, and user units as applicable.
  5. Install runtime config root, assets, helpers, and units.
  6. Apply or merge Hyprland Lua includes and hypridle settings without silently replacing existing configuration; never write `hyprland.conf`.
  7. Install `/etc/pam.d/aether-lock` only with explicit root confirmation and backup.
  8. Enable required services only after explaining why.
  9. Run preflight checks and print clear next steps and troubleshooting.
- `scripts/linux/uninstall.sh` with restore/backup guidance.
- Recovery path for a failed lock screen; documented and tested in a VM.
- Finalize `docs/installation.md` and `docs/troubleshooting.md`.
- Session integration through UWSM; document standalone-Hyprland fallback if UWSM is declined.

**Checks:** Fresh Arch VM install from a clone; install over an existing test config; missing dependency path; declined confirmation path; backup restore; uninstall; lock recovery. Then install on bare metal.

**Exit gate:** Installation is repeatable, asks before system changes, never silently overwrites, and has a tested recovery path. Installation scripts are never run on Windows.

## Phase 9 — Final quality assurance

**Objective:** Prove the release on the target platform.

**Work:**

- Run [qa-checklist.md](qa-checklist.md): startup, shutdown, locking, authentication, unlocking, theme change, wallpaper change, display scaling, multi-monitor, keyboard, mouse, audio, network, Bluetooth, notifications, media, workspace switching, configuration persistence, missing dependencies, service failures, recovery, performance, accessibility, and security.
- Fix bugs found; retest affected paths.
- Measure idle and active resource use and verify no polling regressions.
- Security review: PAM, lock fail-closed, logging, clipboard privacy, IPC surface, installer backups, file permissions.
- Complete docs and a release compatibility table (Arch snapshot, Hyprland, Quickshell, Qt).
- Record final status per feature with the correct evidence label.

**Exit gate:** All critical checks pass on Arch Linux + Hyprland bare metal; known limitations are documented honestly. Only then is Aether called a working desktop environment.

## Phase dependencies at a glance

```text
1 Planning
   └─ approval
       └─ 2 Design system
           └─ 3 Lock screen (must pass security gate)
               └─ 4 Core desktop
                   └─ 5 System integrations
                       └─ 6 Utilities
                           └─ 7 Integration
                               └─ 8 Arch deployment
                                   └─ 9 Final QA
```

Some groundwork overlaps in practice (for example, a wallpaper service is needed by both Phases 3 and 6), but a phase is not closed before its exit gate passes. Security work in Phase 3 is never deferred to Phase 9.

## Main risks and mitigations

| Risk | Mitigation |
| --- | --- |
| Lock screen strands a test machine | Separate locker, fail-closed design, disposable VM first, spare TTY, documented session recovery, no auto-unlock on crash. |
| Quickshell 0.3.x API changes | Minimum-version checks, verify APIs against current docs before each phase, keep service adapters isolated. |
| Hyprland config format changes | Lua only; hypridle/hyprsunset remain hyprlang; keep compositor coupling in `hyprland/` and workspace/power services. |
| Windows/Linux drift | Keep `ui/`/`core/` Qt-only where possible, explicit validation matrix, never treat preview as runtime proof. |
| Visual drift across features | Central tokens and lint rules; design QA gate in [design-system.md](design-system.md#12-design-qa-gate). |
| Sensitive clipboard/notification data | Limits, clear-on-logout, pause/clear, sensitive hint, no logging, lock screen never shows notification previews. |
| Scope creep | Weather, live previews, DDC/CI, paste injection, Polkit UI are explicitly deferred until after v1. |
