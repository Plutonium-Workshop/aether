// Static architecture, asset and documentation checks (no Qt/Linux runtime needed).
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const read = (rel) => fs.readFileSync(path.join(ROOT, rel), "utf8");
const exists = (rel) => fs.existsSync(path.join(ROOT, rel));

function walk(dir, ext) {
    const out = [];
    const full = path.join(ROOT, dir);
    if (!fs.existsSync(full)) return out;
    for (const entry of fs.readdirSync(full, { withFileTypes: true })) {
        const rel = path.join(dir, entry.name);
        if (entry.isDirectory()) out.push(...walk(rel, ext));
        else if (!ext || entry.name.endsWith(ext)) out.push(rel.split(path.sep).join("/"));
    }
    return out;
}

function importsOf(text) {
    return text.split(/\r?\n/).filter((l) => /^\s*import\s+/.test(l)).map((l) => l.trim());
}

function relativeDirectoryImports(text) {
    return importsOf(text)
        .map((line) => /^import\s+"([^"]+)"(?:\s+as\s+\w+)?$/.exec(line))
        .filter(Boolean)
        .map((m) => m[1])
        .filter((target) => !/\.(js|qml)$/.test(target));
}

test("required runtime, config, Hyprland and packaging files exist", () => {
    const required = [
        "shell/shell.qml", "shell/lock.qml", "shell/lockscreen/LockService.qml", "shell/lockscreen/LockSurface.qml",
        "shell/core/Config.qml", "shell/core/Theme.qml", "shell/core/UiState.qml",
        "config/defaults/config.json", "config/schema/config.schema.json",
        "themes/default/theme.json", "themes/presets/signal.json",
        "assets/wallpaper/aether-default.png",
        "assets/fonts/inter/Inter-Regular.ttf", "assets/fonts/inter/Inter-Medium.ttf",
        "assets/fonts/inter/Inter-SemiBold.ttf", "assets/fonts/inter/Inter-Bold.ttf",
        "assets/fonts/jetbrains-mono/JetBrainsMono-Regular.ttf",
        "assets/fonts/jetbrains-mono/JetBrainsMono-Medium.ttf", "assets/fonts/doto/Doto.ttf",
        "assets/licenses/Inter-LICENSE.txt", "assets/licenses/JetBrainsMono-OFL.txt",
        "assets/licenses/Doto-OFL.txt", "assets/licenses/Lucide-LICENSE.txt",
        "assets/icons/aether/mark.svg", "assets/icons/LICENSES.md",
        "hyprland/hyprland.lua", "hyprland/modules/appearance.lua", "hyprland/modules/binds.lua",
        "hyprland/modules/rules.lua", "hyprland/modules/startup.lua",
        "hyprland/hypridle.conf", "hyprland/hyprsunset.conf",
        "systemd/user/aether-shell.service", "systemd/user/aether-lock.service",
        "install.sh", "scripts/linux/install.sh", "scripts/linux/uninstall.sh", "scripts/linux/dev-stage.sh",
        "scripts/linux/aether", "scripts/linux/aether-lock-request", "scripts/linux/aether-lock.pam",
        "scripts/windows/validate.ps1", "scripts/windows/check-structure.ps1", "scripts/windows/preview.ps1",
        "tools/preview/Preview.qml"
    ];
    for (const rel of required) assert.ok(exists(rel), `missing ${rel}`);
});

test("all feature panels loaded by OverlayHost exist", () => {
    const host = read("shell/features/overlay/OverlayHost.qml");
    const paths = [...host.matchAll(/return "(\.\.\/[^"]+\.qml)"/g)].map((m) => m[1]);
    assert.equal(paths.length, 10);
    for (const rel of paths) {
        const resolved = path.posix.normalize(path.posix.join("shell/features/overlay", rel));
        assert.ok(exists(resolved), `OverlayHost points at missing ${resolved}`);
    }
});

test("QML files do not use the invalid dynamic `imports:` property", () => {
    const files = walk("shell", ".qml");
    assert.ok(files.length > 20);
    for (const rel of files) {
        assert.ok(!/^\s*imports\s*:/m.test(read(rel)), `${rel} has an invalid imports: property`);
    }
});

test("QML imports use relative directories inside the shell root", () => {
    const files = walk("shell", ".qml");
    for (const rel of files) {
        const text = read(rel);
        assert.ok(!/^\s*import\s+qs\./m.test(text), `${rel} must not use qs.* imports (singletons misresolve under Qt 6.12)`);
        for (const imp of importsOf(text)) {
            const m = /^import\s+"([^"]+)"(?:\s+as\s+\w+)?$/.exec(imp);
            if (!m || /\.(js|qml)$/.test(m[1])) continue;
            const resolved = path.posix.normalize(path.posix.join(path.posix.dirname(rel), m[1]));
            assert.ok(resolved === "shell" || resolved.startsWith("shell/"), `${rel} directory import leaves the shell root: ${imp}`);
            const abs = path.join(ROOT, resolved);
            assert.ok(fs.existsSync(abs) && fs.statSync(abs).isDirectory(), `${rel} directory import does not resolve: ${imp}`);
        }
    }
});

test("lockscreen import closure has no main-shell or network backends", () => {
    const files = ["shell/lock.qml", ...walk("shell/lockscreen", ".qml")];
    const forbiddenImports = [
        /^import\s+qs\./,
        /^import\s+Quickshell\.Networking/, /^import\s+Quickshell\.Bluetooth/,
        /^import\s+Quickshell\.Services\.(Mpris|Notifications|Pipewire)/,
        /^import\s+Quickshell\.Hyprland/
    ];
    const allowedDirs = new Set(["core", "lockscreen", "../core", "../ui"]);
    for (const rel of files) {
        const text = read(rel);
        for (const dir of relativeDirectoryImports(text)) {
            assert.ok(allowedDirs.has(dir), `${rel} has forbidden directory import: ${dir}`);
        }
        for (const imp of importsOf(text)) {
            for (const bad of forbiddenImports) assert.ok(!bad.test(imp), `${rel} has forbidden import: ${imp}`);
            assert.ok(!/features\//.test(imp), `${rel} must not import features: ${imp}`);
        }
        assert.ok(!/console\.log\s*\(/.test(text), `${rel} must not log credentials or content with console.log`);
        assert.ok(!/Component\.onDestruction/.test(text), `${rel} must not unlock or clean up on destruction`);
        assert.ok(!/function\s+(unlock|quit|reload|setUser)\b/i.test(text), `${rel} exposes a forbidden lock function`);
        assert.ok(!/IpcHandler/.test(text) || rel === "shell/lock.qml", `${rel} must not register an IpcHandler`);
    }
    const lockQml = read("shell/lock.qml");
    assert.equal((lockQml.match(/IpcHandler\s*\{/g) || []).length, 1);
    assert.match(lockQml, /target:\s*"lock"/);
    assert.match(lockQml, /function\s+request\(\):\s*bool/);
    assert.match(lockQml, /WlSessionLock\s*\{/);
    assert.match(lockQml, /WlSessionLockSurface\s*\{/);
    assert.ok(!/Services\.Pam/.test(lockQml), "PAM belongs in LockService, not lock.qml");
    const lockText = files.map(read).join("\n");
    assert.equal((lockText.match(/locked\s*=\s*false/g) || []).length, 1, "only the success latch may release the lock");
    assert.match(read("shell/lockscreen/LockService.qml"), /PamResult\.Success/);
});

test("config writes are disabled by default and the locker never calls them", () => {
    const config = read("shell/core/Config.qml");
    assert.match(config, /property\s+bool\s+writeEnabled:\s*false/);
    assert.match(config, /function\s+enableWrites\s*\(\s*\)/);
    assert.ok((config.match(/!root\.writeEnabled/g) || []).length >= 3, "Config must refuse writes when disabled");
    const start = config.indexOf("function _bootstrap()");
    const end = config.indexOf("function enableWrites()");
    assert.ok(start >= 0 && end > start, "Config bootstrap and enableWrites functions must exist");
    const bootstrap = config.slice(start, end);
    assert.ok(!/root\._write\s*\(/.test(bootstrap), "Config._bootstrap must not write the user file");
    assert.match(bootstrap, /_firstRun\s*=\s*true/);
    const writes = config.slice(end, config.indexOf("function _write()"));
    assert.match(writes, /root\._write\s*\(\s*\)/, "enableWrites must write the first-run defaults");
    for (const rel of ["shell/lock.qml", ...walk("shell/lockscreen", ".qml")]) {
        assert.ok(!/Config\.(update|enableWrites|resetSection|_write)\s*\(/.test(read(rel)), `${rel} must not write config`);
    }
    assert.match(read("shell/shell.qml"), /Config\.enableWrites\s*\(\s*\)/);
});

test("saved Wi-Fi tries stored credentials first and UWSM probe uses the desktop unit", () => {
    const panel = read("shell/features/control-center/ControlCenterPanel.qml");
    assert.match(panel, /!network\.known/);
    assert.match(panel, /handleConnectionFailure/);
    const failure = panel.slice(panel.indexOf("function handleConnectionFailure"), panel.indexOf("function cancelPsk"));
    assert.ok(!/lastFailureNeedsSecrets/.test(failure), "any failed saved-PSK attempt must offer the password prompt");
    assert.match(failure, /promptPsk/);
    const conns = panel.slice(panel.indexOf("Connections {"), panel.indexOf("Keys.onPressed"));
    assert.ok(!/onActiveNameChanged/.test(panel), "activeName changes must not reset connection state");
    assert.ok(!/onActiveNameChanged/.test(conns));
    const adapters = panel.slice(panel.indexOf("// Invisible adapters"), panel.indexOf("id: panel"));
    assert.ok(!/NetworkService\.wifiDevices/.test(adapters), "connectionFailed must be bound to networks, not WifiDevice");
    assert.match(adapters, /NetworkService\.wifiNetworks/);
    const net = read("shell/services/NetworkService.qml");
    assert.match(net, /property\s+bool\s+lastFailureNeedsSecrets:\s*false/);
    assert.match(net, /_attemptUsedPsk/);
    assert.ok(!/selectedNetwork/.test(net), "unused selectedNetwork property must stay removed");
    const power = read("shell/services/PowerService.qml");
    assert.match(power, /wayland-wm@hyprland\.desktop\.service/);
    assert.ok(!/wayland-wm@hyprland\.service/.test(power), "UWSM probe must not use the short compositor unit name");
});

test("layer boundaries: ui imports only core; services import only core; features import no backend services directly", () => {
    for (const rel of walk("shell/ui", ".qml")) {
        const text = read(rel);
        assert.deepEqual(relativeDirectoryImports(text), ["../core"], `${rel} may only import ../core`);
        assert.ok(!/^import\s+Quickshell/m.test(text), `${rel} imports Quickshell`);
    }
    for (const rel of walk("shell/services", ".qml")) {
        assert.deepEqual(relativeDirectoryImports(read(rel)), ["../core"], `${rel} may only import ../core`);
    }
    const allowedDirs = new Set(["../../core", "../../ui", "../../services"]);
    const forbiddenFeatureImports = [
        /^import\s+Quickshell\.Services\./, /^import\s+Quickshell\.Networking/,
        /^import\s+Quickshell\.Bluetooth/, /^import\s+Quickshell\.Hyprland/
    ];
    for (const rel of walk("shell/features", ".qml")) {
        const text = read(rel);
        for (const dir of relativeDirectoryImports(text)) {
            assert.ok(allowedDirs.has(dir), `${rel} imports disallowed directory: ${dir}`);
        }
        for (const imp of importsOf(text)) {
            for (const bad of forbiddenFeatureImports) assert.ok(!bad.test(imp), `${rel} imports backend directly: ${imp}`);
            assert.ok(!/^import\s+qs\./.test(imp), `${rel} uses qs.* import: ${imp}`);
        }
    }
});

test("every literal icon: value resolves to a bundled Lucide icon", () => {
    const files = [...walk("shell", ".qml"), ...walk("shell", ".js")];
    const missing = [];
    for (const rel of files) {
        const text = read(rel);
        const re = /\bicon:\s*"([a-z0-9-]+)"/g;
        let m;
        while ((m = re.exec(text))) {
            const name = m[1];
            if (!exists(`assets/icons/lucide/${name}.svg`)) missing.push(`${rel}: icon: "${name}"`);
        }
    }
    assert.deepEqual(missing, []);
    // Lock screen uses the custom Aether mark explicitly.
    assert.ok(exists("assets/icons/aether/mark.svg"));
    for (const name of ["arrow-right", "triangle-alert", "search", "chevron-left", "chevron-right", "x", "star"]) {
        assert.ok(exists(`assets/icons/lucide/${name}.svg`), `missing lock/UI icon ${name}`);
    }
});

test("main shell registers all overlay IPC targets and required global shortcuts", () => {
    const shell = read("shell/shell.qml");
    const targets = [...shell.matchAll(/target:\s*"([^"]+)"/g)].map((m) => m[1]);
    for (const t of ["launcher", "controlCenter", "notifications", "media", "calendar", "clipboard", "power", "overview", "wallpaper", "settings"]) {
        assert.ok(targets.includes(t), `shell.qml missing IPC target ${t}`);
    }
    assert.equal(targets.length, 10);
    for (const name of ["launcher", "overview", "clipboard", "brightnessRaise", "brightnessLower"]) {
        assert.match(shell, new RegExp(`name:\\s*"${name}"`), `shell.qml missing GlobalShortcut ${name}`);
    }
    assert.match(shell, /appid:\s*"aether"/);
    assert.ok(!/target:\s*"lock"[\s\S]*?function\s+unlock/i.test(shell), "main shell must never expose unlock");
});

test("Hyprland config is Lua only and contains no hyprland.conf", () => {
    const all = walk(".", null).filter((p) => !p.startsWith(".git/") && !p.includes("node_modules"));
    assert.ok(!all.some((p) => path.posix.basename(p) === "hyprland.conf"), "hyprland.conf must not exist");
    const main = read("hyprland/hyprland.lua");
    for (const mod of ["appearance", "binds", "rules", "startup"]) {
        assert.match(main, new RegExp(`require\\("aether\\.${mod}"\\)`));
    }
    const binds = read("hyprland/modules/binds.lua");
    assert.match(binds, /hl\.dsp\.global\("aether:launcher"\)/);
    assert.match(binds, /hl\.dsp\.global\("aether:overview"\)/);
    assert.match(binds, /hl\.dsp\.global\("aether:clipboard"\)/);
    assert.match(binds, /aether-lock-request/);
    const idle = read("hyprland/hypridle.conf");
    assert.match(idle, /lock_cmd\s*=\s*\$\{HOME\}\/\.local\/bin\/aether-lock-request/);
    assert.match(idle, /loginctl lock-session/);
    assert.ok(!/^\s*unlock_cmd\s*=\s*\S/m.test(idle), "hypridle must not unlock the session");
    const appearance = read("hyprland/modules/appearance.lua");
    assert.match(appearance, /disable_hyprland_logo\s*=\s*true/);
    assert.match(appearance, /disable_splash_rendering\s*=\s*true/);
});

test("root install.sh downloads the repository and hands off to the Arch installer", () => {
    const top = read("install.sh");
    assert.match(top, /https:\/\/github\.com\/Plutonium-Workshop\/aether\/archive\/refs\/heads\/main\.tar\.gz/);
    assert.match(top, /exec bash "\$script_dir\/scripts\/linux\/install\.sh" "\$@"/);
    assert.match(top, /download "\$REPO_ARCHIVE_URL" \| tar -xz -C "\$tmp_dir"/);
    assert.match(top, /bash "\$src_dir\/scripts\/linux\/install\.sh" "\$@"/);
    assert.match(top, /curl -fsSL/);
    assert.match(top, /wget -qO-/);
});

test("Arch installer installs packages, services, and the aether command", () => {
    const installer = read("scripts/linux/install.sh");
    const requiredPackages = [
        "hyprland", "quickshell", "qt6-svg", "qt6-imageformats",
        "pipewire", "pipewire-pulse", "pipewire-audio", "wireplumber",
        "networkmanager", "bluez", "bluez-utils", "upower", "pam", "polkit", "mesa",
        "brightnessctl", "hypridle", "hyprsunset", "uwsm",
        "xdg-desktop-portal", "xdg-desktop-portal-hyprland", "xdg-desktop-portal-gtk",
        "hyprpolkitagent", "wl-clipboard", "cliphist", "xdg-utils", "libnotify"
    ];
    const packagesStart = installer.indexOf("PACKAGES=(");
    const packagesEnd = installer.indexOf(")", packagesStart);
    assert.ok(packagesStart >= 0 && packagesEnd > packagesStart, "installer must define PACKAGES");
    const packageBlock = installer.slice(packagesStart, packagesEnd);
    for (const name of requiredPackages) {
        assert.match(packageBlock, new RegExp(`(^|\\s)${name}(\\s|$)`, "m"), `installer missing package ${name}`);
    }
    assert.match(installer, /PACKAGES\+=\(power-profiles-daemon\)/);
    assert.match(installer, /PACMAN_ARGS=\(-S --needed\)/);
    assert.match(installer, /sudo pacman "\$\{PACMAN_ARGS\[@\]\}"/);
    assert.match(installer, /sudo systemctl enable --now "\$unit"/);
    assert.match(installer, /NetworkManager\.service/);
    assert.match(installer, /bluetooth\.service/);
    assert.match(installer, /upower\.service/);
    assert.match(installer, /pipewire\.service pipewire-pulse\.service wireplumber\.service/);
    assert.match(installer, /--yes\|-y\) ASSUME_YES=1/);
    assert.match(installer, /\*" arch "\*\)/);
    assert.match(installer, /Do not run the Aether installer as root/);
    assert.match(installer, /No interactive terminal is attached\. Re-run with --yes/);
    assert.match(installer, /read -r -p "Install \$PAM_TARGET\? \[y\/N\] "/);
    assert.match(installer, /LAUNCHER_PATH="\/usr\/local\/bin\/aether"/);
    assert.match(installer, /sudo install -Dm755 "\$REPO_ROOT\/scripts\/linux\/aether" "\$LAUNCHER_PATH"/);
    assert.match(installer, /CONFIG_HOME="\$HOME\/\.config"/);
    assert.match(installer, /COPY_TARGET="\$CONFIG_HOME\/quickshell\/aether"/);
    assert.match(installer, /USER_CONFIG_DIR="\$\{XDG_CONFIG_HOME:-\$CONFIG_HOME\}\/aether"/);
    assert.match(installer, /fail "Required commands are missing/);
});

test("aether command starts the session or services and guards refusal paths", () => {
    const launcher = read("scripts/linux/aether");
    assert.match(launcher, /HYPRLAND_INSTANCE_SIGNATURE/);
    assert.match(launcher, /systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP/);
    assert.match(launcher, /systemctl --user start aether-lock\.service/);
    assert.match(launcher, /systemctl --user start aether-shell\.service/);
    assert.match(launcher, /is-active --quiet aether-shell\.service/);
    assert.match(launcher, /journalctl --user -u aether-shell\.service/);
    assert.match(launcher, /\/usr\/share\/wayland-sessions\/hyprland\.desktop/);
    assert.match(launcher, /exec uwsm start -e -D Hyprland hyprland\.desktop/);
    assert.match(launcher, /uwsm check is-active/);
    assert.match(launcher, /SSH_CONNECTION/);
    assert.match(launcher, /Do not run Aether as root/);
});

test("Hyprland startup guards and imports the Wayland environment before starting Aether units", () => {
    const startup = read("hyprland/modules/startup.lua");
    const unitLine = startup.split(/\r?\n/)
        .filter((line) => line.trim().startsWith("hl.exec_cmd("))
        .find((line) => line.includes("aether-shell.service"));
    assert.ok(unitLine, "startup.lua must start the Aether units with hl.exec_cmd");
    assert.match(unitLine, /show-environment/);
    assert.match(unitLine, /grep -q .*\^WAYLAND_DISPLAY=/);
    const importAt = unitLine.indexOf("import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP");
    const startAt = unitLine.indexOf("start aether-lock.service aether-shell.service");
    assert.ok(importAt > 0, "startup.lua must import the Wayland environment when it is missing");
    assert.ok(startAt > importAt, "startup.lua must import the environment before starting Aether units");
    assert.match(startup, /systemctl --user start hyprpolkitagent\.service/);
    assert.match(startup, /systemctl --user show-environment/);
});

test("uninstall removes the aether command and keeps packages and services", () => {
    const uninstall = read("scripts/linux/uninstall.sh");
    assert.match(uninstall, /LAUNCHER_PATH="\/usr\/local\/bin\/aether"/);
    assert.match(uninstall, /CONFIG_HOME="\$HOME\/\.config"/);
    assert.match(uninstall, /sudo rm -f "\$LAUNCHER_PATH"/);
    assert.match(uninstall, /Installed Arch packages and enabled system services were not removed/);
});

test("helper enforces exact true contract and never eval's IPC output", () => {
    const helper = read("scripts/linux/aether-lock-request");
    assert.match(helper, /--any-display/);
    assert.match(helper, /call lock request/);
    assert.match(helper, /\[ "\$output" = "true" \]/);
    assert.ok(!/\beval\b/.test(helper), "helper must never eval IPC output");
    assert.match(helper, /notify-send/);
    assert.match(helper, /fail 5/);
    assert.match(helper, /fail 6/);
});

test("README visual assets exist and are self-contained SVGs", () => {
    const readme = read("README.md");
    const assets = [
        ".github/assets/hero.svg",
        ".github/assets/details.svg",
        ".github/assets/palette.svg",
        ".github/assets/mark.svg"
    ];
    for (const asset of assets) {
        assert.ok(exists(asset), `README asset missing: ${asset}`);
        assert.ok(readme.includes(asset), `README does not reference ${asset}`);
        const svg = read(asset);
        assert.match(svg, /^<svg xmlns="http:\/\/www\.w3\.org\/2000\/svg"[^>]*viewBox="0 0 \d+ \d+"/);
        assert.ok(!/<script\b/i.test(svg), `${asset} must not contain scripts`);
        assert.ok(!/https?:\/\/(?!www\.w3\.org\/2000\/svg)/.test(svg), `${asset} must not load external URLs`);
        assert.ok(!/href="(?!#)/.test(svg), `${asset} must not reference other files`);
        assert.ok(!/xlink:href\s*=/.test(svg), `${asset} must not use xlink:href`);
        assert.ok(!/url\(\s*['"]?\/\//.test(svg), `${asset} must not load remote resources`);
        assert.ok(svg.endsWith("\n"), `${asset} must end with a newline`);
    }

    const palette = read(".github/assets/palette.svg");
    const theme = JSON.parse(read("themes/default/theme.json"));
    const frostMatch = /FROST\s*=\s*\{\s*primary:\s*"(#[0-9A-Fa-f]{6})"/.exec(read("shell/core/lib/Palette.js"));
    assert.ok(frostMatch, "Frost accent not found in Palette.js");
    const expectedHexes = [
        ...Object.values(theme.surfaces),
        theme.text.primary,
        theme.text.secondary,
        theme.text.muted,
        theme.status.signal,
        frostMatch[1]
    ];
    for (const hex of expectedHexes) {
        assert.ok(palette.toLowerCase().includes(hex.toLowerCase()), `palette.svg missing theme color ${hex}`);
    }
});

test("documents: local Markdown links resolve", () => {
    const docs = ["README.md", ...walk("docs", ".md")];
    const broken = [];
    for (const rel of docs) {
        const text = read(rel);
        const dir = path.posix.dirname(rel);
        const re = /\]\(([^)]+)\)/g;
        let m;
        while ((m = re.exec(text))) {
            let target = m[1].trim();
            if (target.startsWith("#") || /^(https?:|mailto:)/.test(target)) continue;
            target = target.split("#")[0];
            if (!target) continue;
            const resolved = path.posix.normalize(path.posix.join(dir, decodeURIComponent(target)));
            if (!exists(resolved)) broken.push(`${rel} -> ${target}`);
        }
    }
    assert.deepEqual(broken, []);
});

test("documents: command code fences carry the required platform label", () => {
    const docs = ["README.md", ...walk("docs", ".md")];
    const problems = [];
    for (const rel of docs) {
        const lines = read(rel).split(/\r?\n/);
        let previousNonEmpty = "";
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            const fence = /^```\s*([A-Za-z0-9_+-]*)\s*$/.exec(line);
            if (fence) {
                const lang = fence[1].toLowerCase();
                const label = lang === "bash" || lang === "sh" || lang === "shell"
                    ? "ARCH LINUX TERMINAL"
                    : ((lang === "powershell" || lang === "pwsh")
                        ? "WINDOWS POWERSHELL"
                        : (lang === "cmd" || lang === "bat" ? "WINDOWS COMMAND PROMPT" : ""));
                if (label) {
                    // Walk back over a divider/blank to find the label line.
                    let j = i - 1;
                    if (j >= 0 && /^\s*$/.test(lines[j])) continue; // closing fence or blank after content is not an opener
                    while (j >= 0 && /^\s*$/.test(lines[j])) j--;
                    if (j >= 0 && !lines[j].toUpperCase().includes(label)) {
                        problems.push(`${rel}:${i + 1} (${lang}) missing label ${label}; preceding: ${j >= 0 ? lines[j].trim().slice(0, 60) : ""}`);
                    }
                }
                // Skip to closing fence.
                i++;
                while (i < lines.length && !/^```\s*$/.test(lines[i])) i++;
                previousNonEmpty = "";
            } else if (line.trim().length > 0) {
                previousNonEmpty = line;
            }
        }
    }
    assert.deepEqual(problems, []);
});
