import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
import qs.ui
import "features/background"
import "features/bar"
import "features/overlay"
import "features/osd"
import "features/notifications"

// Main shell composition root. Run with: qs -c aether
// The locker is a separate process: qs --no-duplicate -p .../lock.qml
ShellRoot {
    id: root

    // Only the main shell may write user config. The locker keeps writes off.
    Component.onCompleted: Config.enableWrites()

    Background {}
    Bar {}
    OverlayHost {}
    OsdWindow {}
    ToastHost {}

    // ---- IPC targets (used by Hyprland binds and helper scripts) -----------
    IpcHandler {
        target: "launcher"
        function open(): bool { UiState.open("launcher"); return true; }
        function toggle(): bool { UiState.toggle("launcher"); return true; }
        function close(): bool {
            if (UiState.active === "launcher") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "controlCenter"
        function open(): bool { UiState.open("controlCenter"); return true; }
        function toggle(): bool { UiState.toggle("controlCenter"); return true; }
        function close(): bool {
            if (UiState.active === "controlCenter") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "notifications"
        function open(): bool { UiState.open("notifications"); return true; }
        function toggle(): bool { UiState.toggle("notifications"); return true; }
        function close(): bool {
            if (UiState.active === "notifications") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "media"
        function open(): bool { UiState.open("media"); return true; }
        function toggle(): bool { UiState.toggle("media"); return true; }
        function close(): bool {
            if (UiState.active === "media") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "calendar"
        function open(): bool { UiState.open("calendar"); return true; }
        function toggle(): bool { UiState.toggle("calendar"); return true; }
        function close(): bool {
            if (UiState.active === "calendar") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "clipboard"
        function open(): bool { UiState.open("clipboard"); return true; }
        function toggle(): bool { UiState.toggle("clipboard"); return true; }
        function close(): bool {
            if (UiState.active === "clipboard") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "power"
        function open(): bool { UiState.open("power"); return true; }
        function toggle(): bool { UiState.toggle("power"); return true; }
        function close(): bool {
            if (UiState.active === "power") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "overview"
        function open(): bool { UiState.open("overview"); return true; }
        function toggle(): bool { UiState.toggle("overview"); return true; }
        function close(): bool {
            if (UiState.active === "overview") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "wallpaper"
        function open(): bool { UiState.open("wallpaper"); return true; }
        function toggle(): bool { UiState.toggle("wallpaper"); return true; }
        function close(): bool {
            if (UiState.active === "wallpaper") { UiState.close(); return true; }
            return false;
        }
    }

    IpcHandler {
        target: "settings"
        function open(): bool { UiState.open("settings"); return true; }
        function toggle(): bool { UiState.toggle("settings"); return true; }
        function close(): bool {
            if (UiState.active === "settings") { UiState.close(); return true; }
            return false;
        }
    }

    // ---- Global shortcuts (activated by Hyprland Lua binds) ----------------
    GlobalShortcut {
        appid: "aether"
        name: "launcher"
        onPressed: UiState.toggle("launcher")
    }

    GlobalShortcut {
        appid: "aether"
        name: "overview"
        onPressed: UiState.toggle("overview")
    }

    GlobalShortcut {
        appid: "aether"
        name: "clipboard"
        onPressed: UiState.toggle("clipboard")
    }

    GlobalShortcut {
        appid: "aether"
        name: "controlCenter"
        onPressed: UiState.toggle("controlCenter")
    }

    GlobalShortcut {
        appid: "aether"
        name: "notifications"
        onPressed: UiState.toggle("notifications")
    }

    GlobalShortcut {
        appid: "aether"
        name: "media"
        onPressed: UiState.toggle("media")
    }

    GlobalShortcut {
        appid: "aether"
        name: "calendar"
        onPressed: UiState.toggle("calendar")
    }

    GlobalShortcut {
        appid: "aether"
        name: "power"
        onPressed: UiState.toggle("power")
    }

    GlobalShortcut {
        appid: "aether"
        name: "settings"
        onPressed: UiState.toggle("settings")
    }

    GlobalShortcut {
        appid: "aether"
        name: "brightnessRaise"
        onPressed: BrightnessService.step(5)
    }

    GlobalShortcut {
        appid: "aether"
        name: "brightnessLower"
        onPressed: BrightnessService.step(-5)
    }
}
