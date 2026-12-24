# Aether Lock Screen Specification

**Status:** Specification and source implementation (`shell/lock.qml`, `shell/lockscreen/LockService.qml`, `shell/lockscreen/LockSurface.qml`, helper, PAM template, units, Hyprland triggers). Windows static/PAM-reducer checks pass. **Not Linux-tested: PAM, `WlSessionLock`, IPC, and fail-closed behavior still require Arch VM and bare-metal verification.**  
**Signature surface:** The lock screen is designed before the rest of Aether. It sets the tone for the entire shell.

## 1. Intent

The lock screen should feel calm, private, and immediate. It uses the wallpaper as the whole background, a large quiet clock, a small date, and one inline authentication line. There is no enclosing card, no dashboard, no notification previews, and no glass panel layered over the whole image.

Material Design 3 supplies hierarchy and spacing. Caelestia supplies atmosphere and fluid feedback. Aether makes the result much quieter than either: a full-bleed scene, one type anchor, and a few deliberate details.

What makes it recognizable as Aether:

- Warm off-white Inter clock on charcoal scrim, with **dot-matrix seconds** in Doto.
- A small three-dot rule and a single-line auth field, not a central login box.
- Restrained accent (Frost by default) and one subtle red-only-on-failure state.
- A left-weighted "reading column" over dark gradient veils, keeping the rest of the wallpaper open.
- A tiny AETHER wordmark and optional meta line; no other chrome.

## 2. Security model

### 2.1 Protocol and process

- The lock is implemented with **`Quickshell.Wayland.WlSessionLock`**, which uses `ext-session-lock-v1`.
- The lock UI runs in a **separate resident Quickshell process** with entry `lock.qml` from the installed `aether` config root:
  `qs --no-duplicate -p ~/.config/quickshell/aether/lock.qml`.
- A layer-shell window with exclusive keyboard focus is **not** a lock screen. It must never be used as a fallback.
- Every screen receives a `WlSessionLockSurface`. The compositor reports `secure = true` only after all outputs are covered. Authentication input stays disabled until `secure` is true. All surfaces render the full lock layout from one shared lock state; no output is assumed to own keyboard focus.
- The locker disables QML file watching (`QS_DISABLE_FILE_WATCHER=1` and `Quickshell.watchFiles = false`). Editing QML while locked must not reload or rebuild the lock surface.
- The locker imports only its clock, wallpaper, theme/read-only config, `WlSessionLock`, `PamContext`, and an optional read-only UPower adapter for battery. It does not import the launcher, networking, Bluetooth, media, notifications, or clipboard code. Network and Bluetooth indicators are not offered on the lock screen in v1.

### 2.2 The only unlock path

```text
lock requested
  → locked = true
  → wait for secure
  → PAM prompt(s) answered by user
  → completed(PamResult.Success)
  → success latch = true
  → locked = false (immediately; no animation delay)
  → best-effort loginctl unlock-session to clear lock hint
```

Rules:

1. Only `PamResult.Success` from the current PAM conversation sets the success latch.
2. Only the success latch can set `WlSessionLock.locked = false`.
3. No IPC function unlocks, quits, reloads, changes the PAM user, or supplies a credential. The locker's IPC exposes only `request(): bool`.
4. No timer, compositor event, display removal, or process signal unlocks. Output changes never reset, bypass, or weaken authentication; the shared state stays locked and any remaining or new lock surface mirrors it.
5. If the locker exits or is destroyed while locked, **do not** unlock in `Component.onDestruction`. Quickshell and conformant compositors keep the session covered and locked by design. This is fail-closed behavior.
6. The locker never writes user config, logs authentication responses, or sends field contents over IPC/D-Bus.
7. A second lock request while locked is idempotent and does not restart PAM or clear an in-progress prompt.

### 2.3 PAM

- Use `PamContext` from `Quickshell.Services.Pam` with `config: "aether-lock"` and `user` unset, which resolves the current user. Account switching is out of scope.
- Installer creates `/etc/pam.d/aether-lock` only after showing the change and backing up any existing file. The baseline file contains only:

```text
#%PAM-1.0
# Aether lock screen: inherit Arch's system authentication policy.
auth include system-auth
```

`system-auth` is the Arch PAM base-stack entry that carries password verification and configured lockout policy. Including `login` instead would also pull in `pam_nologin` and `pam_shells`, which do not belong in a session unlock. Quickshell's `PamContext` supports only the `auth` type.

- Optional fingerprint support (off by default) uses `fprintd` and a policy such as:

```text
#%PAM-1.0
auth sufficient pam_fprintd.so
auth include system-auth
```

Fingerprint is enabled only after testing the prompt sequence on Arch. If fingerprint fails or is cancelled, the password path must still work. If that cannot be verified, ship password-only.
- Never store plaintext passwords anywhere. Never log responses or PAM error internals that could contain sensitive data.
- Qt/QML strings and text fields do not guarantee memory zeroization. Do not claim locked-memory or forensic hardening. Clear the field on submit, failure, cancel, and success; collect only what the current PAM prompt needs.
- PAM controls lockout and retry policy. The UI does not add a fake local lockout counter. It may prevent double-submitting while a request is active.

### 2.4 PAM conversation handling

Verified Quickshell 0.3.2 behavior: `PamContext.error(PamError)` is always followed by `completed(PamResult.Error)`. `PamResult` has four values: `Success`, `Failed`, `MaxTries`, and `Error`. `pamMessage()` carries no arguments; read `message`, `messageIsError`, `responseRequired`, and `responseVisible` afterward. `respond()` is valid only when `responseRequired` is true. `start()` returns a boolean.

Rules:

- One PAM context and one shared conversation exist for the whole locker, regardless of how many lock surfaces are visible.
- Every conversation gets a monotonic generation token. LockService destroys or disconnects the old context and ignores callbacks from an old generation. A late `completed` from an aborted prompt must never affect another attempt.
- `error(PamError)` is terminal for its generation: mark the generation dead immediately, enter `Unavailable`, and ignore the paired `completed(PamResult.Error)`. The paired completion never becomes "incorrect password".
- On `completed(PamResult.Failed)`, keep the failure feedback visible, clear the draft, and immediately start a fresh PAM conversation so the next prompt is ready. Typing clears the error and enters normal input. If the new `start()` returns false, enter `Unavailable`.
- On `completed(PamResult.MaxTries)`, enter `LockedOut` and do not auto-restart. Only the explicit "Try again" control starts a new conversation.
- If PAM supplied an error message for the failed attempt, show that message instead of the generic wrong-password line. Arch's `system-auth` includes `pam_faillock` by default; its lockout notice must remain visible and must not be replaced or hidden. A lockout reported as `Failed` plus a PAM message stays in the error presentation with PAM's text; only `MaxTries` uses the distinct `LockedOut` state.
- PAM controls retry policy and lockout duration. Aether adds no local attempt counter, countdown, or unlock timer.

| Event | Required action |
| --- | --- |
| `start()` returns false | State `Unavailable`; input disabled; stay locked. |
| `pamMessage()` with `responseRequired = false` | Show `message` as helper/status text; mark it as error only when `messageIsError` is true. Keep the last error message for the result handler. |
| `pamMessage()` with `responseRequired = true` | Show the prompt (drop a trailing colon, if present). `responseVisible` chooses `Normal` echo for non-secret prompts and `Password` echo otherwise. Enable the draft on the focused surface. If state was `Authenticating`, return to `WaitingForInput`. If state is `Failed`, keep the old error visible until typing. |
| User submits non-empty input while a prompt is active (`WaitingForInput`, or `Failed` after the fresh prompt is ready) | Copy the draft into a local value, clear the draft on every surface, call `respond(value)`, clear the local reference, state `Authenticating`. Disable editing and submit until the next prompt or result. |
| Empty submit | Do nothing. Show "Enter your password." for password prompts; never call `respond("")` for an empty password prompt. |
| `completed(PamResult.Success)` for the current generation | Set the success latch, release the lock immediately, ignore later callbacks. |
| `completed(PamResult.Failed)` for the current generation | State `Failed`; show the last PAM error message, or "Incorrect password. Try again." when none exists; clear the draft; start a fresh conversation. Stay locked. |
| `completed(PamResult.MaxTries)` for the current generation | State `LockedOut`; show the PAM message if present, otherwise "Too many attempts. Authentication is locked by PAM policy."; disable input; no auto-restart. Stay locked. |
| `completed(PamResult.Error)` for the current generation with no prior `error()` | State `Unavailable`; disable input; stay locked. |
| `error(PamError)` | Mark current generation dead; state `Unavailable`; show "Authentication is unavailable. Check the PAM configuration."; disable input. Log only the enum category, never input. |
| Escape while `Authenticating` | Call `abort()`; invalidate the generation; clear draft and local response; start a fresh PAM conversation and return to waiting for its prompt. Stay locked. |
| Escape while waiting or failed | Clear the draft. Stay locked. Do not unlock or restart PAM. |
| "Try again" in `Unavailable` or `LockedOut` | Invalidate the current generation, clear feedback and draft, start a fresh conversation, and return to waiting for input once a prompt arrives. Stay locked. |
| Output removed or added | Keep the shared state, draft, and active conversation. Remaining surfaces continue; a new surface mirrors them. If focus was lost, the compositor or a click returns it. No PAM restart is triggered by a display change. |

### 2.5 Lock-request IPC contract

- `lock.qml` registers one root-level `IpcHandler` with `target: "lock"` and `function request(): bool`. It is a sibling of `WlSessionLock`, not a child of `WlSessionLockSurface` or a lazily created singleton. `request()` sets `locked = true` if needed and returns `true` when the lock is active or the request is accepted. Repeating it while locked returns `true` without restarting PAM or clearing the draft.
- The helper calls it with the canonical absolute path of `lock.qml`:

**ARCH LINUX TERMINAL**

```bash
qs ipc --any-display -p "$HOME/.config/quickshell/aether/lock.qml" call lock request
```

- `--any-display` is required because keybinds, `hypridle`, or systemd-launched helpers can lack or mismatch `WAYLAND_DISPLAY`; Quickshell filters instances by config path and display connection. This targets the configured locker path, not a display name. Aether v1 therefore supports one graphical session per user; supporting concurrent same-user sessions needs explicit display routing.
- Quickshell IPC can exit 0 while printing an error. The helper accepts only exit code 0 with stdout exactly `true` (ignoring a trailing newline). Anything else is a failure: print a concise error to stderr, exit nonzero, and make a best-effort `notify-send` warning that the screen was not locked. It never evaluates IPC output and never contains credentials.
- **Phase 3 pre-work gate:** before any lock UI is built, a minimal `lock.qml` must prove on Quickshell 0.3.2 and Hyprland 0.57.2 that the root-level handler registers and answers while the locker is idle and while it is locked, including when `WAYLAND_DISPLAY` is unset. Quickshell issue #887 reports `IpcHandler` failing when nested inside a `WlSessionLock` context; nesting is forbidden. If the spike fails, stop Phase 3 and revise the request transport before proceeding.

## 3. Layout

### 3.1 Desktop wireframe (wide / regular)

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│  ● AETHER                                           (full-bleed wallpaper)   │
│                                                                              │
│                                                                              │
│                                                                              │
│    21:47 ⁰⁴                       ← clock (Inter Light) + dot seconds (Doto) │
│    Tuesday, 23 December           ← date                                      │
│    ●○○                            ← three-dot rule (small identity detail)   │
│                                                                              │
│    ┌────────────────────────────────────────┐                                │
│    │ Enter password                      →  │  ← inline auth line, 380 px   │
│    └────────────────────────────────────────┘                                │
│    Locked                                                                    │
│                                                                              │
│                                                                              │
│  ● 96% battery · Charging            ← optional, off by default              │
└──────────────────────────────────────────────────────────────────────────────┘
```

The reading column is left-aligned and floats in open wallpaper. Nothing spans the full interface except the wallpaper and readability veils. The right side stays mostly empty; this is intentional negative space.

### 3.2 Reading column anchor

| Item | Position |
| --- | --- |
| Outer margin | 64 px wide, 40 px regular, 24 px compact. |
| Wordmark | Left margin, top margin (36 px from top at wide/regular; 24 px compact). |
| Clock/date/auth group | Left margin. Group top = `round(0.30 × screen height)` for regular/wide; `round(0.18 × screen height)` for compact. |
| Auth field width | 380 px regular/wide; compact `min(420, width − 2 × margin)`. |
| Everything in the column | Left edges align. Auth field left edge matches clock. Date and status align with clock. |
| Optional info line | Left margin, 36 px from bottom (wide/regular); 24 px compact. Only if enabled. |

At 1920×1080, the clock block starts at y ≈ 324. With a 157 px clock, 12 px gap, 20 px date, 10 px gap, 8 px dot rule, 28 px gap, and a 44 px auth field, the field starts around y ≈ 552. The group stays above the vertical center, leaving the lower wallpaper visible.

### 3.3 Clock

- Time is local system time from `SystemClock`, precision seconds while the lock screen is active.
- **24-hour (default):** `HH:MM` in Inter Light 300, tabular numerals, tracking `-0.035em`, color lock primary, line height 0.94. Seconds use two digits in Doto SemiBold at `round(clockSize × 0.22)`, aligned to the minutes' baseline, separated by 16 px, colored `accent.primary` (Frost by default).
- **12-hour:** `h:MM` without a leading zero. A small `AM`/`PM` label in JetBrains Mono Medium sits above the seconds block, vertically aligned with the top of the clock. Seconds remain separate.
- Size uses the responsive formula in [design-system.md](design-system.md#33-lock-clock-sizing), multiplied by `lock.clockScale` (0.85–1.15).
- **No digit roll, flip, scale bounce, or per-digit animation.** Seconds simply update. The clock is stable for a calm surface and to avoid unnecessary redraws.
- If the user selects a different UI font in Typography, the clock uses it only if it provides proportional lining numerals; otherwise Inter remains the clock face. Never use Doto for the minutes.
- The clock must remain readable at 800×600 and 360 px logical width.

### 3.4 Date and dot rule

- Date is below the clock with 12 px gap. Default pattern: `dddd, d MMMM` → "Tuesday, 23 December" in the current locale. Use Qt/JS local date formatting; respect the configured pattern. Do not force uppercase.
- Style: Inter Medium 500, 15 px / 1.35, color lock secondary.
- Three-dot rule below the date, 10 px gap: three 4 px dots with 5 px gaps. First dot is `accent.primary`; the next two are white at 28% opacity. It is decorative only, hidden from accessibility, and never animates. This is the only repeated dot motif on the lock screen. Do not add a dot grid, barcode, or scanline texture.

### 3.5 Authentication line

- Placed 28 px below the dot rule. It is a single 44 px field, radius 10 px, width 380 px, fill `rgba(8, 9, 11, 0.58)`, 1 px hairline `rgba(255, 255, 255, 0.18)`.
- The field is not a card and has no heading above it. Placeholder is "Enter password" (or the active safe PAM prompt). Text is Inter Regular 15 px in lock primary. Password echo uses bullets; OTP/visible prompts use Normal echo.
- Submit control: 36×36 px icon button inside the right end of the field (3 px inset), arrow icon 18 px. Disabled when empty or authenticating. Enabled state uses `accent.primary` icon and hover wash; it is not a filled accent button, so it does not compete with the clock.
- Focus ring: 2 px `accent.primary` outside the field with a 2 px dark gap, or `focus` color. The ring is visible on whichever surface currently holds keyboard focus; clicking a field on another output moves focus there through the compositor. Aether never assumes that a particular output owns keyboard focus. Every surface shows the field and mirrors the shared draft and state.
- **Status line** below the field, 8 px gap, 18 px high:
  - Default: "Locked" in 12 px lock secondary.
  - Error: icon + the PAM error message when one is supplied (for example a `pam_faillock` lockout notice), otherwise "Incorrect password. Try again." in `lock.error` (`#FFB4B4`, verified light red for the dark veils).
  - PAM info: the safe PAM message in secondary.
  - Unavailable: "Authentication is unavailable. Check the PAM configuration."
  - Authenticating: "Checking…" in secondary, with three 3 px dots next to the submit button or in the status line. The dots animate opacity in a 900 ms loop only while PAM is active. Reduced motion replaces them with static "Checking…".
  - The status line is an accessible live region (`Accessible.announce` equivalent or Qt accessible role/name update). Errors include the icon so state is not color-only.
- **No "show password" toggle** by default: a shoulder-surfing aid has no place on a lock screen. PAM `responseVisible` controls visibility for prompts that are not secrets.
- **No password manager autofill, clipboard paste, or drag-and-drop.** Disable paste and context menu in the password field. (PAM one-time codes may be typed manually.) A person using a very long passphrase can still type it; the field max length is 1024 characters.
- Pointer users can click the field and button on any output. Keyboard users need no mouse: when the compositor gives a lock surface keyboard focus, its field becomes active once `secure` is true; typing there edits the shared draft, Enter submits, Escape cancels authentication.

### 3.6 Readability veils

The wallpaper must not reduce readability. Two non-interactive layers sit above the wallpaper and below content on every output:

1. **Base scrim (vertical):** `bg.canvas` at alpha **0.30** at the top, **0.26** near the middle, **0.56** at the bottom. Its minimum across the screen is 0.26.
2. **Reading veil (left plateau, then fade):** `bg.canvas` at alpha **0.62** from the left edge across a **protected plateau**, then linearly to **0** at the right edge. The plateau must contain every essential element of that surface. Measure the laid-out reading column after typography and clock scaling, then set:

   `plateau = margin + max(measured essential column width, 388 px when the auth field is present) + 24 px`

   Essential width includes the clock row with seconds and AM/PM, date, dot rule, auth field with its focus ring, status line, optional info line, and wordmark. If `plateau ≥ 0.80 × width`, skip the fade and use uniform **0.62** across the full width. This always applies to compact/portrait screens and to narrow regular screens. No essential element, focus ring, or status text ever sits in the fade.

Worst-case check inside the plateau: over a pure white wallpaper where the base scrim is weakest (0.26), combined dark alpha is `1 − (1 − 0.26)(1 − 0.62) ≈ 0.719`, producing about `#4D4E50`. Computed contrast against lock text:

- Lock primary `#F5F2EC`: **7.45:1**.
- Lock secondary `#D2D5DA`: **5.66:1**.
- Lock error `#FFB4B4`: **4.93:1**.
- Accent seconds `#A8CEFF` and the focus ring: **5.13:1**; the focus ring exceeds the 3:1 non-text minimum.
- Auth field text on the field fill (about `#252628` over the same worst case): primary **13.55:1**, secondary **10.29:1**, error **8.97:1**.

At the top of the screen the base scrim alpha is 0.30, and at the bottom 0.56, so contrast there is higher than the plateau worst case. The reading veil uses this same geometry on every output. These values are calculated, not visually tested in the running shell. Phase 3 must check actual captures over white, black, and busy wallpapers at multiple brightness settings, at 600 px regular width, 800×600, 1920×1080, and 3840×2160 logical. Essential lock text uses lock primary/secondary tokens and never `text.muted`. Optional info sits inside the protected plateau at the lower left.

Optional user dim (`lock.dim`, 0–0.30) adds a uniform dark layer above the base scrim and below the reading veil. It may only increase contrast.

### 3.7 Wordmark and optional info

- Wordmark: a small custom Aether mark (three dot/prism strokes on the icon grid, 12 px) followed by `AETHER` in JetBrains Mono Medium 11 px, tracking 0.18em, lock secondary. Top-left, quiet. Hidden from accessibility.
- Optional info line at the bottom-left: single line, JetBrains Mono Medium 11 px, lock secondary, with a 5 px accent dot and text. The only optional item in v1 is `battery`, off by default:
  - `battery`: "96% battery" or "Charging · 96%" from UPower. Hidden if no battery exists.
  - Network, Bluetooth, and weather are **not shown in v1**. The locker has no networking or Bluetooth imports, and weather has no approved provider. Do not display placeholder data.
- Optional info must not show notification contents, media titles, usernames, or clipboard data.

## 4. States

| State | Meaning and input | Visual | Exit |
| --- | --- | --- | --- |
| `Starting` | Lock set, `secure` not yet true; input disabled | Lock layout painted; status "Locked" | `secure` → start first PAM conversation → `WaitingForInput`; `start()` false → `Unavailable` |
| `WaitingForInput` | PAM prompt active; draft editable on the focused surface; submit enabled only when non-empty | Field prompt; default status "Locked" | Submit → `Authenticating`; PAM result → respective state; Escape clears draft |
| `Authenticating` | Response sent; input disabled; draft cleared; three-dot activity while waiting | Status "Checking…" or safe PAM info | `responseRequired` → `WaitingForInput`; Escape aborts and starts a fresh conversation; PAM result → below |
| `Failed` | Failed attempt; error visible; a fresh PAM conversation is starting; field enabled once its prompt is ready | Error icon + PAM error message or "Incorrect password. Try again."; field border error; one 2 px shake over 160 ms | Typing clears error → `WaitingForInput`; submit with prompt active → `Authenticating`; `start()` false → `Unavailable` |
| `LockedOut` | `PamResult.MaxTries`; input disabled; no auto-restart | Error icon + PAM message or "Too many attempts. Authentication is locked by PAM policy."; "Try again" control | "Try again" → fresh conversation → `WaitingForInput`; stays locked |
| `Unavailable` | PAM start failure or `error()`; input disabled; no auto-restart | Error icon + "Authentication is unavailable. Check the PAM configuration."; "Try again" control | "Try again" → fresh conversation → `WaitingForInput`; stays locked |
| `Success` | Success latch set for the current generation; input removed | No exit animation delay | Immediately set `locked = false`; reset state on next lock |
| `Unlocking` | Protocol unlock issued | Surface remains fully painted until compositor removes it | Compositor reveals session |

A failed authentication reported by PAM as `Failed` with a lockout message stays in `Failed` and displays PAM's message; no local lockout duration is invented. State colors are never the only signal: failure and lockout include an error icon and text; authenticating includes text; unavailable includes an icon and text.

## 5. Transitions

- **Entering lock:** cover every output first. Once a surface exists, paint the wallpaper, veils, and complete lock content in its final readable layout. A 180 ms scrim/content opacity fade from 0.86 to 1 may run after coverage, but text is already present and auth input becomes usable as soon as `secure` is true. Do not slide content in from offscreen; do not delay painting for an animation.
- **PAM feedback:** state changes are immediate. Error text appears immediately; the one-time 160 ms 2 px shake is optional. With reduced motion, no shake and no looping dots.
- **Optional info:** fade in 180 ms when enabled and secure; it is secondary and never delays input.
- **Unlock success:** **no exit animation delay.** On `PamResult.Success`, release the protocol lock immediately. The compositor's own surface removal is the transition. This follows the rule "never delay authentication for animation."
- **Lock re-entry:** if a lock is requested while already locked, do nothing except keep the existing surface and state.

## 6. Responsive layout and multiple monitors

### 6.1 Breakpoints

| Width | Margin | Top of clock group | Clock size | Notes |
| --- | --- | --- | --- | --- |
| ≥ 1200 logical px (wide) | 64 px | 30% height | regular formula, max 176 | Full left reading column; right side open. |
| 600–1199 (regular) | 40 px | 30% height | regular formula | Auth field 380 px; the protected plateau covers the full reading column. |
| < 600 (compact) | 24 px | 18% height | compact formula, max 112 | Field width = `min(420, width − 2 × margin)`. Reading veil is uniform 0.62. Optional info bottom-left. |

Landscape 800×600 is supported: regular margin 40, clock `min(76, 87) = 76 px`, group ends around y ≈ 400, optional info at the bottom. Portrait screens use the compact width rule when width < 600; at 1080×1920 the regular rule applies with a comfortable left column. No text may clip at `typography.scale = 1.25` and `clockScale = 1.15`; the clock shrinks first if its measured width would cross 58% of screen width.

### 6.2 Multiple screens and keyboard focus

- Every connected output receives a `WlSessionLockSurface` and renders the complete lock composition from the shared LockService: wordmark, clock/date, dot rule, auth field, status line, and the optional battery line. Layout is computed per surface from that output's logical width and height. There is no primary/secondary output split and no output is chosen in advance.
- All surfaces mirror one draft, one prompt, one PAM conversation, and one state machine. A password prompt shows bullets on every surface; a non-secret prompt (`responseVisible = true`) shows its input on every surface. No clear password is ever shown.
- Keyboard focus belongs to the compositor. Aether does not assume which output receives keys. Whichever lock surface holds keyboard focus accepts input through its field and updates the shared draft; every surface mirrors it. Clicking a field on any output gives that surface focus through normal compositor input. If no lock surface currently has keyboard focus, the UI stays fully visible and input works as soon as the compositor focuses a surface or the user clicks a field. The focus ring appears only on the focused surface.
- **Output removed while locked:** remaining surfaces keep the shared state, draft, and active PAM conversation. Do not abort PAM or reset input just because an output disappeared. If the output holding keyboard focus is removed, the compositor moves focus or the user clicks a field on a remaining output.
- **Output added while locked:** the new output must receive a covered lock surface before it can show desktop content, and its surface mirrors the current state. Verify this with Hyprland output hotplug; if Quickshell 0.3.2/Hyprland fails to cover a new output promptly, that is a release blocker for the lock screen.
- **Resolution or scale change while locked:** recompute the reading-column plateau and layout for the affected surface; keep the shared draft and PAM conversation unless the user aborts. Every essential element must stay inside that surface's protected plateau.
- Aether v1 assumes one active graphical session per user. Two concurrent sessions for the same Unix user would run two lockers at the same config path; the lock-request helper is not designed to choose between them.

## 7. Wallpaper behavior

- The lock wallpaper is either **theme wallpaper** (same as the desktop) or a **lock-only custom image**, chosen in Settings. Paths are stored in config; files are local.
- Supported formats: PNG, JPEG, and WebP (`qt6-imageformats` provides WebP). Other Qt-readable formats may work but are not promised. Animated files are shown as a static frame.
- Fit modes: **Fill** (default; center crop, preserves aspect ratio), **Fit** (letterbox with `bg.canvas`), **Center** (actual size or scaled down, `bg.canvas` around). Stretch is not offered. Per-output crop is center-based; the reading column never depends on a specific safe area in the image.
- Scaling: use `Image.sourceSize` tied to the output's logical size, `asynchronous: true` for the main desktop, and a synchronous-enough opaque base on the lock surface. The surface's `color` is `bg.base`; never a transparent lock window.
- Missing or unreadable file: fall back to the procedural Aether gradient (`bg.base` → `surface.low`). Log the path once; do not block unlock or show notification content on the lock screen.
- Optional extra dim (`0–0.30`) as described above. No blur on lock, no glass, no animated wallpaper in v1.
- Changing wallpaper on the unlocked desktop does not mutate a locked screen. The locker reads the wallpaper selection when it enters lock.

## 8. Configuration keys (planned)

Under the central config file, the lock-specific group is expected to contain:

```json
{
  "lock": {
    "use24Hour": true,
    "showSeconds": true,
    "dateFormat": "dddd, d MMMM",
    "clockScale": 1.0,
    "wallpaperSource": "theme",
    "wallpaper": "",
    "dim": 0.0,
    "optionalInfo": {
      "battery": false
    }
  }
}
```

Typography and theme tokens come from their global groups. `lock.optionalInfo.weather` and network/Bluetooth indicator keys are not part of v1. Invalid values fall back to defaults with a visible warning in Settings, not on the lock surface.

## 9. Accessibility

- Keyboard alone is sufficient: type to fill, Enter to submit, Escape to cancel authentication or clear the field. Every lock surface shows the field and mirrors the shared draft. Focus belongs to the compositor: the field on whichever lock surface has keyboard focus accepts typing as soon as `secure` is true. No particular output must be chosen, and if focus is not yet on a lock surface a single click returns it.
- Accessible names: field "Password", submit "Unlock", status line live region, "Try again" control in `LockedOut` and `Unavailable`. The wordmark and dot rule are decorative and hidden from assistive technology.
- Focus indicator meets 3:1 against its surroundings. Error text and icon meet 4.5:1 on their actual veil; lock primary/secondary use the readability veil described above.
- Non-color cues: error icon + text, authenticating text, "Checking…" static under reduced motion.
- 200% system/Qt scale: lock uses logical pixels; at narrow logical widths the compact layout applies. At 1.25 type scale and 1.15 clock scale, no essential content clips; clock shrinks before overflow.
- No timing limit on typing, no auto-submit while typing, no forced retry delay beyond PAM policy. Backoff controlled by PAM is not masked by UI logic.
- The auth field has no text selection or context menu; status text is not selectable on the lock screen. Screen readers still read the status.

## 10. Test checklist for Phase 3 and Phase 9

**Static / Windows:** QML syntax and format checks; token contrast checks; inspect no logging of field text; unit-test pure layout math at breakpoints and scales, including the invariant that the plateau ends after every essential element and its focus ring; check no IPC unlock function exists and the IPC handler is root-level in source.

**Arch VM (3D acceleration; disposable snapshot):**

- [ ] IPC gate: root-level `lock` handler answers while idle and while locked; `request(): bool` returns `true`; invoke the helper from a Hyprland bind, a `hypridle`-like environment, and an environment with `WAYLAND_DISPLAY` unset; duplicate request is idempotent and does not reset input.
- [ ] IPC failure: helper with no locker exits nonzero, prints a concise error, and shows the warning when `notify-send` is available. IPC error text on stdout with exit 0 is not treated as success.
- [ ] Lock immediately after login, and after a 10-minute idle in a test session.
- [ ] Wrong password: clear error text, draft cleared on all surfaces, still locked, fresh prompt ready, PAM not spammed.
- [ ] `pam_faillock` lockout after configured failures: PAM lockout message stays visible and is not replaced by "Incorrect password"; correct password is denied during lockout; no unlock.
- [ ] `PamResult.MaxTries` path, if reproducible with a test account: `LockedOut` state, input disabled, no auto-restart, only explicit "Try again" retries; account recoverable after PAM's lockout period.
- [ ] PAM error path: `PamError` followed by `completed(PamResult.Error)` shows `Unavailable` and is not overwritten by a wrong-password message.
- [ ] Correct password: unlock is immediate; no leftover surface.
- [ ] Empty submit does nothing; Escape while authenticating aborts, starts a fresh conversation, and late callbacks from the aborted prompt do not complete the next attempt.
- [ ] Password-only and optional fingerprint (if enabled); fingerprint cancel falls back to password; multi-step prompts echo per `responseVisible`.
- [ ] Missing `/etc/pam.d/aether-lock` → clear unavailable state, no unlock.
- [ ] Kill the locker process while locked (as a test): session remains covered and locked; document recovery.
- [ ] Kill the main shell while locked: lock and PAM still work; shell restarts or is restarted after unlock.
- [ ] Edit a QML file while locked: no lock surface reload.
- [ ] Two monitors with different scales: every output covered and shows the full layout; typing works after clicking each output; draft and PAM state mirror; focus ring follows keyboard focus.
- [ ] Lock with outputs created and focused in different orders: same behavior, no assumed primary.
- [ ] Disconnect the output holding keyboard focus (and separately another output) while locked: no desktop exposure; remaining surfaces keep state; no PAM restart; input works on a remaining output.
- [ ] Connect a new output while locked: it is covered before showing desktop content and mirrors current state.
- [ ] Suspend with lock-before-sleep; resume shows lock, not desktop. VT switch away and back while locked: returns to lock, no desktop exposure, input works.
- [ ] White, black, busy, and low-contrast wallpapers at 600 px regular width, 800×600, 1920×1080, and scaled logical sizes: all essential text, status, and focus ring lie inside the 0.62 plateau at type scale 1.25 and clock scale 1.15; the fade has no essential text; computed minimums hold.
- [ ] Wallpaper missing or corrupt: fallback gradient; auth works.
- [ ] 12/24-hour, seconds off, date formats, clock scale 0.85/1.0/1.15, type scale 1.25.
- [ ] Optional battery line shows real UPower data and hides when no battery exists; no network, Bluetooth, or weather placeholder appears.
- [ ] Reduced motion: no shake, no looping dots, no delayed input.
- [ ] Screen reader name/state announcements for field, status, and retry control on a real Linux accessibility stack.
- [ ] No credential text in `journalctl --user`, Quickshell logs, or config.

**Bare metal Arch + Hyprland:**

- [ ] Repeat the IPC, PAM (including real `pam_faillock`), fail-closed, output hotplug, focus-on-each-output, suspend/resume, and VT-switch tests on real hardware.
- [ ] Fractional scaling and mixed-DPI monitors, including 200% scale.
- [ ] Real keyboard layouts, and optionally a fingerprint reader.
- [ ] Power-loss/session-recovery behavior with a spare TTY.

No test above is marked passed until it is run. The current status is **implemented, not Linux-tested**: the lock process, PAM state machine, and IPC helper exist in the repository, pass Windows-side pure-logic and static checks, and have not run on Arch Linux + Hyprland.

## Sources checked (23 December 2026)

- Quickshell 0.3.2: `WlSessionLock`, `WlSessionLockSurface`, `PamContext` (signal ordering, properties, `PamResult`, `PamError`), PAM configuration notes, `IpcHandler` (explicit types, bool output), `Quickshell.Wayland.WlrKeyboardFocus` warning, changelog.
- Quickshell issues: [#452](https://github.com/quickshell-mirror/quickshell/issues/452) and [#742](https://github.com/quickshell-mirror/quickshell/issues/742) (display filtering and `--any-display`); [#887](https://github.com/quickshell-mirror/quickshell/issues/887) (`IpcHandler` nested in `WlSessionLock`, open at check date).
- Wayland `ext-session-lock-v1` protocol description: <https://wayland.app/protocols/ext-session-lock-v1>.
- Arch Linux PAM base stack (`pambase`, `system-auth`, `pam_faillock`): <https://wiki.archlinux.org/title/PAM>.
- Quickshell PAM config guidance (auth-only, `pam_unix.so`, `pam_fprintd.so` examples).
