# Aether Design System

**Status:** Specification plus implemented token singletons (`shell/core/`), QML primitives (`shell/ui/`), theme mirrors (`themes/`), and bundled fonts/icons. Windows static checks pass; no Qt/QML tooling or runtime check was possible on the Windows machine.  
**Scope:** Every Aether surface uses this system. No feature defines its own palette, type scale, spacing, radius, icon weight, or animation curve.

## 1. Identity

**Aether is a quiet night instrument for your desktop.** It should feel precise and atmospheric, not decorated. The wallpaper supplies the mood; the interface supplies calm structure with a few recognizable details.

Five influences, each with a narrow job:

| Influence | What Aether takes | What Aether rejects |
| --- | --- | --- |
| Caelestia | Fluid, purposeful transitions; atmosphere between shell, wallpaper, and media; polished feedback. | Its specific layout and visual identity. |
| Material Design 3 | Tonal color roles, surface hierarchy, type scale, spacing discipline, clear states, accessibility. | The look of an Android app stretched onto a desktop. |
| Nothing OS | Monochrome restraint, dot-matrix details in a few deliberate places, signal red used sparingly. | Copying its widgets, glyphs, or making red the permanent accent. |
| macOS | Useful conveniences: strong control center, compact media control, workspace overview, polished launcher. | Dock, menu-bar clone, window chrome, or its visual language. |
| Serashell | Modular, independent widgets and consistent utility organization. | Its complete interface or component layouts. |

**Excluded:** Noctalia is not a reference. Windows is not a design reference: no Start menu, taskbar, system tray clone, Action Center layout, or Windows Settings layout.

### 1.1 Signature elements

These five details make Aether recognizable. They must stay restrained:

1. **The full-bleed lock screen.** No giant card. A large light clock, dot-matrix seconds, and one inline auth line over a darkened wallpaper.
2. **Instrument islands.** The top bar is not a solid strip. It is three small floating clusters (workspaces, clock, status) on an otherwise empty 44 px canvas.
3. **Dot-matrix seconds.** Doto is used for the seconds in the lock clock and small numeric accents, not for body copy or every label.
4. **Warm text on cool charcoal.** Surfaces are cool charcoal; primary text is a warm off-white. This pairing is more recognizable than a bright accent color.
5. **Signal red is an event, not a theme.** Red marks destructive actions, recording, or an optional accent preset. The default accent is Frost blue.

## 2. Color

### 2.1 Rules

- Dark-first. No pure black `#000000` backgrounds.
- Use closely related charcoal tones to build depth. Do not use heavy shadows as the main separation.
- Fixed semantic colors (error, warning, success) never change with the wallpaper.
- Dynamic wallpaper color changes **accent roles only**, with contrast checks. Surfaces stay neutral charcoal, so Aether still looks like Aether.
- Aether never recolors GTK, Qt, browser, or unrelated application interfaces.
- Red is limited to the signal role, destructive actions, or the optional Signal accent preset.

### 2.2 Fixed color tokens

These are the default **Midnight** theme. Measured contrast uses WCAG relative luminance and was calculated on 23 December 2026.

| Token | Hex | Use |
| --- | --- | --- |
| `bg.canvas` | `#08090B` | Deepest background, full-screen scrims, letterbox areas. |
| `surface.low` | `#101318` | Background layer fallback, recessed areas. |
| `surface.base` | `#15191F` | Primary panel and bar-island surface. |
| `surface.high` | `#1C2129` | Elevated panels, inputs, hovered rows. |
| `surface.highest` | `#252B35` | Menus, pressed controls, highest tonal step. |
| `text.primary` | `#F2EFE9` | Main text and clock. |
| `text.secondary` | `#C2C6CC` | Dates, descriptions, secondary labels. |
| `text.muted` | `#8E959F` | Non-essential metadata at 12 px or larger. Not for lock-screen essentials. |
| `text.disabled` | `#606771` | Disabled labels and icons only. |
| `accent.primary` | `#A8CEFF` | Default **Frost** accent: active states, focus ring base, key figures. |
| `accent.on` | `#0B1B2B` | Text/icon on `accent.primary`. |
| `accent.container` | `#23364D` | Selected rows, contained accent surfaces. |
| `accent.onContainer` | `#D6E7FF` | Text/icon on `accent.container`. |
| `accent.secondary` | `#B9C8D9` | Quiet links and secondary emphasis; never a second primary action color. |
| `error` | `#FF7A7A` | Error text, destructive confirmation. |
| `error.container` | `#4A1F24` | Error banner/field background. |
| `error.onContainer` | `#FFDADA` | Text on error container. |
| `warning` | `#F2C36B` | Warnings, "unavailable" notices where appropriate. |
| `success` | `#7FD6A4` | Connected/saved confirmation. |
| `signal.red` | `#FF5C5C` | Recording, destructive emphasis, optional Signal accent. |
| `border.subtle` | `#262C35` | Decorative separators and panel hairlines. Not sufficient alone to identify a control. |
| `border.strong` | `#6B7686` | Control boundaries and slider tracks that must be visible (3.83:1 on `surface.base`). |
| `focus` | `#B8D8FF` | 2 px focus outline. |
| `scrim` | `rgba(4, 5, 7, 0.64)` | Modal backdrop. |
| `overlay.hover` | `rgba(255, 255, 255, 0.08)` | Hover wash on opaque surfaces. |
| `overlay.pressed` | `rgba(255, 255, 255, 0.14)` | Pressed wash. |
| `overlay.selected` | `rgba(168, 206, 255, 0.12)` | Selected wash where an accent container is too heavy. |

**Measured contrast (default palette):**

| Pair | Ratio | Result |
| --- | --- | --- |
| `text.primary` on `surface.base` | 15.37:1 | AAA |
| `text.primary` on `surface.high` | 14.09:1 | AAA |
| `text.secondary` on `surface.base` | 10.28:1 | AAA |
| `text.muted` on `surface.base` | 5.84:1 | AA |
| `text.muted` on `surface.high` | 5.35:1 | AA |
| `text.muted` on `surface.highest` | 4.71:1 | AA |
| `text.disabled` on `surface.base` | 3.09:1 | Disabled text only |
| `accent.primary` on `surface.base` | 10.87:1 | AAA |
| `accent.on` on `accent.primary` | 10.73:1 | AAA |
| `accent.onContainer` on `accent.container` | 9.81:1 | AAA |
| `error` on `surface.base` | 6.98:1 | AA |
| `warning` on `surface.base` | 10.74:1 | AAA |
| `success` on `surface.base` | 10.13:1 | AAA |
| `signal.red` on `surface.base` | 5.83:1 | AA |
| `focus` on `surface.base` | 12.01:1 | Exceeds 3:1 |
| `border.strong` on `surface.base` | 3.83:1 | Exceeds 3:1 |
| `border.subtle` on `surface.base` | 1.25:1 | Decorative only |

`text.disabled` is intentionally below AA. It must never be used for available content. `text.muted` passes AA on all three surfaces, but it is still reserved for secondary metadata at 12 px or larger.

### 2.3 Tonal roles

Use these roles in components instead of raw hex values:

- **Canvas:** windowless background fallback, scrim.
- **Surface low / base / high / highest:** depth steps in that order.
- **On-surface:** primary, secondary, muted, disabled.
- **Accent:** primary, on-accent, container, on-container, secondary.
- **Status:** error, warning, success, signal.
- **Outline:** subtle, strong, focus.

A component receives roles (`surface`, `onSurface`, `accent`, `outline`) and never picks a depth by itself when its parent already defines one. A row inside `surface.high` uses `surface.highest` for its pressed state, not `surface.base`.

### 2.4 Translucency and depth

Depth comes from tonal steps first, a 1 px hairline second, and a shadow third.

| Layer | Fill | Blur | Notes |
| --- | --- | --- | --- |
| Background wallpaper | Full bleed | None | Opaque; fallback gradient if missing. |
| Top-bar islands | `surface.base` at 88% | None required | Must stay readable over white or busy wallpapers. |
| Control center, launcher, settings, clipboard | `surface.high` at 96% | Optional compositor blur only if available | 20 px radius; hairline border; shadow `0 16px 40px rgba(0,0,0,0.36)`. |
| Calendar, media, notifications, power | `surface.high` at 96% | Same optional rule | 16 px radius. |
| OSD | `surface.high` at 96% | None | 16 px radius. |
| Lock screen | No panel; wallpaper + scrim/veil | None | Readability is guaranteed by the veil in [lockscreen.md](lockscreen.md). |

Do not lower a text-bearing surface below 88% opacity. Do not blur the wallpaper behind large text areas. If compositor blur is unavailable, the 96% fill is the final appearance, not a broken state. Hyprland layer rules may enable blur for the `aether:` namespace, but the design must pass readability without it.

### 2.5 Dynamic wallpaper color

Dynamic color is a **derived accent**, not a full recolor.

1. On wallpaper change, run `ColorQuantizer` at `rescaleSize: 64`, `depth: 3` to get eight prevalent colors.
2. Convert candidates to OKLCH in pure JavaScript. Reject near-black, near-white, and near-gray colors (very low chroma).
3. Score the remaining candidates by chroma and mid-lightness; prefer the most chromatic color that is not already an error hue.
4. Clamp the accent to a restrained chroma band (about `0.08–0.13`), dark-theme lightness `0.78–0.84`, and preserve hue. This keeps colors elegant instead of neon.
5. Derive `accent.primary`, `accent.container`, `accent.on`, and `accent.onContainer` by fixed lightness relationships.
6. Run the contrast guard: accent on `surface.base` ≥ 4.5:1; `accent.on` on accent ≥ 4.5:1; focus vs surface ≥ 3:1. Adjust lightness within the band; if it still fails, use Frost.
7. If no candidate passes, keep the current static accent. Cache the resulting palette with the wallpaper key.

Allowed accent modes: **Frost** (default), **Signal** (optional red preset), **Dynamic** (from wallpaper). Semantic error/warning/success colors never change. Surface colors never change.

## 3. Typography

### 3.1 Families

| Role | Family | License | Use |
| --- | --- | --- | --- |
| Interface | **Inter** | SIL OFL 1.1 | Clock, headings, body, labels. Bundle static Light 300, Regular 400, Medium 500, SemiBold 600. |
| Technical | **JetBrains Mono** | SIL OFL 1.1 | System metadata, technical values, key hints, small uppercase labels. Bundle Regular 400 and Medium 500. |
| Dot-matrix accent | **Doto** | SIL OFL 1.1 | Lock-screen seconds and rare numeric accents. Bundle a SemiBold static instance. |

Fonts are bundled under `assets/fonts/` with their OFL texts. They load through QML `FontLoader` from the config root, so no system-wide font install step is required. Use generic `sans-serif` / `monospace` only as a last-resort fallback. A user may select another installed family in Settings; layouts must still hold because sizes and line heights are fixed tokens.

Doto is deliberately limited: lock seconds, workspace numerals in the overview, and a small system readout when explicitly enabled. Never set paragraphs, buttons, or navigation in Doto. Emoji are never used as interface icons.

### 3.2 Type scale

Sizes are logical pixels at scale 1.0. Qt handles display scaling; the user's `typography.scale` multiplies all sizes and line heights together. Line heights are unitless multipliers.

| Token | Size / line height | Weight | Tracking | Use |
| --- | --- | --- | --- | --- |
| `display.xl` | 148 / 0.94 | 300 | -0.035em | Lock clock only (responsive formula below). |
| `display.l` | 64 / 1.0 | 300 | -0.03em | Large empty-state figures, overview numerals. |
| `heading.l` | 28 / 1.2 | 500 | -0.02em | Settings page title, major overlay heading. |
| `heading.m` | 20 / 1.25 | 500 | -0.01em | Section heading, lock date when enlarged. |
| `title` | 16 / 1.35 | 500 | 0 | Component title, notification title, panel header. |
| `body` | 14 / 1.45 | 400 | 0 | Default body, settings copy, notification body. |
| `body.l` | 15 / 1.45 | 400 | 0 | Primary explanatory text, auth field. |
| `label` | 13 / 1.35 | 500 | 0 | Buttons, tabs, row labels, date. |
| `caption` | 12 / 1.35 | 400 | 0 | Helper text, timestamps, secondary descriptions. |
| `meta` | 11 / 1.45 | 500 | 0.06em | JetBrains Mono, short uppercase system labels. |
| `meta.dot` | 32 / 1.0 | 600 | 0 | Doto, lock seconds. |

Rules:

- `body.l` uses Inter Regular 400; labels use Medium 500; selected labels add weight 600, not color alone.
- Never use Light 300 below 28 px. Never use Semibold 600 for long text.
- Use tabular numerals (`tnum`) for clocks, timers, progress, percentages, and numeric columns.
- No letter spacing on Greek/CJK/Arabic-script text where tracking would harm shaping; tracking is an optional Latin/uppercase treatment.
- Uppercase is reserved for short JetBrains Mono meta labels. Do not uppercase dates, notification content, or sentences.

### 3.3 Lock clock sizing

Clock size is responsive, not a hard-coded 148 px on every display.

**Regular and wide screens (width ≥ 600):**

```text
clockSize = clamp(64, min(width * 0.095, height * 0.145), 176) * clockScale
```

At 1920×1080 with `clockScale = 1`: `min(182.4, 156.6) = 156.6` px. At 1280×720: `min(121.6, 104.4) = 104.4` px. At 3840×2160 with logical scale 1: clamped to 176 px. At logical scale 2 (a 4K display set to 200%), the logical size is 1920×1080, so the clock remains about 157 px on screen.

**Compact screens (width < 600):**

```text
clockSize = clamp(56, min(width * 0.21, height * 0.14), 112) * clockScale
```

`clockScale` is user-configurable from 0.85 to 1.15. `display.xl` is a reference value, not a fixed instruction.

## 4. Spacing and layout

Base unit: **4 px**. All padding, gaps, and control heights use this scale.

| Token | px | Typical use |
| --- | --- | --- |
| `space.0` | 0 | — |
| `space.1` | 4 | Icon-to-label in tight chips, dot gaps. |
| `space.2` | 8 | Inner icon cluster padding, compact row gap. |
| `space.3` | 12 | Row horizontal padding, control cluster gap. |
| `space.4` | 16 | Standard inner padding, gap between related controls. |
| `space.5` | 20 | Panel padding, overlay inner margin. |
| `space.6` | 24 | Section gap, compact screen margin. |
| `space.8` | 32 | Between major sections. |
| `space.10` | 40 | Regular screen margin. |
| `space.12` | 48 | Wide margin minimum, large section separation. |
| `space.16` | 64 | Wide screen outer margin. |
| `space.20` | 80 | Lock cluster internal separation at most. |
| `space.24` | 96 | Rare maximum spacing. |

**Layout margins:** 24 px compact, 40 px regular, 64 px wide. Overlays keep 16 px from screen edges and at least 8 px from the bar.

**Standard dimensions:**

| Element | Height / size |
| --- | --- |
| Top bar canvas | 44 px; 6 px top margin; 16 px side margin. |
| Bar island | 36 px high; radius 10; horizontal padding 10–12. |
| Standard icon button | 36×36 hit target; 20 px icon. |
| Compact icon button in widget headers | 32×32 minimum hit target; 18 px icon. |
| Text field / search | 40 px high, radius 8, 12 px horizontal padding; search field in launcher 52 px. |
| List row | 48 px minimum; 12 px horizontal padding; 10 px gap. |
| Toggle | 40×24 track, 18 px knob, 36 px high hit area. |
| Slider | 4 px track, 14 px thumb, 36 px high hit area. |
| Panel padding | 20 px; compact 16 px. |
| Section gap | 24 px; 16 px between heading and content. |
| Notification toast | 360 px wide, 16 px radius, 16 px padding. |
| Control center | 392 px wide. |
| Launcher | 640 px wide, max height 62% of screen. |
| Calendar | 336 px wide. |
| Clipboard | 620 px wide. |
| Settings | 960×680 logical px, max 92vw × 88vh. |

## 5. Shape

| Token | Radius | Use |
| --- | --- | --- |
| `radius.xs` | 4 px | Badges, tiny tags, focus dashes. |
| `radius.sm` | 8 px | Inputs, row highlights, menu items, icon-button hover fill. |
| `radius.md` | 12 px | Small panels, grouped sub-sections, toast media. |
| `radius.lg` | 16 px | Calendar, media, notifications, OSD, power panel. |
| `radius.xl` | 20 px | Control center, launcher, settings, clipboard, overview tiles. |
| `radius.full` | 999 px | Status dots, toggle knob, avatars only. |

Avoid large pill containers. A pill button is not a default. Lock surfaces are square-cornered (no radius) and full bleed. Card-like containers are used only for the workspace tiles in the overview and wallpaper thumbnails; a whole interface is never wrapped in one card.

## 6. Icons

- **Base set:** Lucide line icons (ISC license), 24×24 viewBox, 1.75 px stroke, round caps and joins. Keep the license notice in `assets/icons/LICENSES.md`.
- **Custom Aether icons:** only where identity or a concept needs it: the Aether mark, workspace dot glyph, dot-matrix lock indicator, wallpaper/media fallback tile. Draw them on the same 24 px grid with the same stroke weight.
- **Rendering:** single-color glyphs tinted by the icon wrapper. Never bake brand colors into SVG fills. No mixing filled and outlined icon families unless a state explicitly needs a filled counterpart.
- **Sizes:** 16 px inside meta labels, 20 px default, 24 px for primary navigation/large controls. Icons stay inside a 36 px minimum hit target.
- **States:** default `text.secondary`; hover `text.primary` with hover wash; active `accent.primary` plus a 2 px marker or label weight; selected `accent.primary`/`accent.onContainer`; disabled `text.disabled`. Never rely on tint alone.
- **No emoji.** No Unicode symbols as substitutes when a consistent icon exists. Keyboard hints may use text labels (`Enter`, `Esc`, `Ctrl K`) in monospace rather than glyphs.

## 7. Motion

Motion confirms a cause and shows where a surface came from. It is never ambient decoration.

| Token | Duration | Easing | Use |
| --- | --- | --- | --- |
| `motion.instant` | 0 ms | — | Reduced motion; focus changes. |
| `motion.hover` | 90 ms | OutCubic | Hover wash, icon tint. |
| `motion.press` | 60 ms | OutCubic | Pressed wash. |
| `motion.quick` | 120 ms | OutCubic | Toggle, small state change, button release. |
| `motion.standard` | 180 ms | OutCubic | Popover enter, selected indicator, list insertion. |
| `motion.emphasized` | 240 ms | OutQuint | Control center, launcher, settings, overview. |
| `motion.exit` | 140 ms | InCubic | Closing overlays. |
| `motion.lock.enter` | 180 ms | OutCubic | Scrim/content fade on lock entry. |
| `motion.control` | 100 ms | OutCubic | Slider fill and direct manipulation feedback. |

**Patterns:**

- **Popovers enter:** opacity 0 → 1, scale 0.985 → 1, translate from 6 px toward its anchor. Combined duration 180 ms. Exit: opacity to 0 and 4 px toward the anchor over 140 ms.
- **Large panels (control center, launcher, settings):** opacity + 2% scale + 8 px vertical offset, 240 ms. No slide across the screen.
- **Workspace indicator:** the active marker width and position change over 180 ms; digits do not animate individually.
- **Notifications:** slide in 12 px from the right edge with opacity, 180 ms; exit 140 ms. At most three toasts animate at once.
- **List changes:** new rows fade in; do not animate layout height of every row.
- **Lock screen:** never delay coverage or unlock for motion. See [lockscreen.md](lockscreen.md).

**Reduced motion:** When `theme.reducedMotion` is true, or the compositor/system reports a reduced-motion preference, set all transform, scale, and position durations to 0 ms; replace enter/exit motion with an immediate state change or, at most, a 60 ms opacity change. Stop all looping indicators (replace with a static "Checking…" label). Never remove essential status feedback.

**Forbidden:** bounce, elastic overshoot, spinning decorative icons, parallax, pulsing glow, animated blur radius, per-digit clock rolls, infinite background motion. Animations must not block input or delay PAM.

## 8. Interaction states

| State | Visual treatment |
| --- | --- |
| Default | Surface role from parent; text roles from hierarchy. |
| Hover | 8% white wash or tonal step up; cursor pointer only for actions. |
| Pressed | 14% white wash and a 1 px inward translation maximum; no color-only change. |
| Focus | 2 px `focus` ring, 2 px offset, radius follows the control; never removed. If the control is accent-filled, ring uses `focus` with a 2 px `surface.base` gap. |
| Selected | `accent.container` fill or `overlay.selected`, 2 px accent bar/dot, semibold label or check icon. Never color alone. |
| Disabled | `text.disabled`, no hover/press wash, cursor default, `accessible.description` says why when the reason is known. |
| Unavailable | Disabled row plus a short reason ("NetworkManager is not running") or hidden if the hardware does not apply. |
| Error | `error` text + icon + message; error container for blocks. Input border changes and the message is announced, not color alone. |

Focus order follows visual order. Escape closes the topmost overlay. Enter activates the default action. Overlays trap focus while open and return focus to their opener on close.

## 9. Component expression

Brief rules so each surface feels like one product:

- **Lock screen:** no glass cards; full-bleed wallpaper + left-anchored reading veil; type does the work. Clock dominates; auth is a single 44 px line.
- **Top bar:** three 36 px instrument islands, not a continuous bar. Workspaces are dots with an active numbered marker; center is time/date; right has only real, available status icons.
- **Control center:** one 392 px panel with grouped rows and dividers. Toggles and sliders are compact; no grid of large cards. Unavailable rows state the reason.
- **Launcher:** centered search field over a single result column. 28 px icons, 48 px rows, title + muted category. No large app cards. Empty state is a quiet line, not an illustration.
- **Notifications:** stacked toasts at top-right; one notification rail with grouped app sections. Group headers show app icon, name, count, and a chevron.
- **Media:** 64 px artwork, title/artist, progress line, transport row. No oversized album hero. Fallback artwork is a Doto `A` tile on `surface.highest`.
- **Workspace overview:** real workspace tiles in a calm grid, numbered in Doto; active tile has an accent border plus "Current" text. Not Task View.
- **OSD:** one 300×56 bar at bottom center with label, icon, value, and 4 px progress line. Replaces identical OSDs; does not stack.
- **Clipboard:** one-column list with search, text previews, and an "Image" badge for binary entries. No image contents written to disk for previews.
- **Settings:** left category rail, right content pane; at compact widths, a horizontal category strip. Live changes, visible reset per section, no modal "Apply" requirement for live-safe settings.

## 10. Content and tone

- Short, direct, sentence case. "NetworkManager is not running", not "Oops! Something went wrong."
- Label actions by result: "Unlock", "Clear history", "Shut down", not "OK".
- No exclamation marks for errors. No jokes in security or destructive dialogs.
- Confirmations name the consequence: "Log out of Aether?" with "Cancel" and "Log out".
- Do not use "Aether" as every heading. The wordmark appears on the lock screen and About; panels are titled by their function.

## 11. Accessibility checklist

- [ ] Text contrast meets 4.5:1 on its actual surface (3:1 for large display text).
- [ ] Control boundaries, focus rings, and selection markers meet 3:1.
- [ ] Every pointer action is reachable by keyboard and has a visible focus state.
- [ ] Screen-reader names exist for icon-only controls, toggles, sliders, tabs, and states.
- [ ] Toggle/selection/error states include a non-color cue.
- [ ] Reduced motion removes non-essential motion and all looping indicators.
- [ ] Pointer targets are at least 36×36 logical px; slider hit areas are 36 px high.
- [ ] 200% text/scale increase does not clip critical controls; overlays scroll instead of cutting content.
- [ ] IME composition is not interrupted by live filtering or forced uppercase.
- [ ] No critical lock-screen text sits on `text.muted` or directly on an unmodified wallpaper.

## 12. Design QA gate

Before a feature is accepted:

1. It uses semantic tokens only; a search finds no raw hex colors or magic durations outside `core/`.
2. It uses the shared icon wrapper and Lucide/Aether icon set; no emoji.
3. Hover, pressed, focus, selected, disabled, and unavailable states are implemented where applicable.
4. Motion tokens and reduced motion are wired.
5. Lightness/contrast checks pass for every text/background pairing.
6. It is checked against the signature-element rules: dot-matrix and red are present only where this document allows them.
7. It does not resemble a Windows taskbar, Start menu, Action Center, or Settings layout, and does not reuse Noctalia's visual language.
