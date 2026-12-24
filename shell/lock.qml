import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.core
import qs.lockscreen

// Dedicated resident locker entry. Run with:
//   qs --no-duplicate -p ~/.config/quickshell/aether/lock.qml
// Imports only core tokens/config, lockscreen UI, lock state and PAM/Wayland.
// The root-level IpcHandler must stay a sibling of WlSessionLock.
ShellRoot {
    id: root

    WlSessionLock {
        id: sessionLock
        locked: LockService.locked
        onSecureChanged: LockService.setSecure(sessionLock.secure)

        WlSessionLockSurface {
            id: lockSurface
            color: Theme.bgCanvas

            LockSurface {
                anchors.fill: parent
                screenInfo: lockSurface.screen
            }
        }
    }

    IpcHandler {
        target: "lock"

        function request(): bool {
            return LockService.requestLock();
        }
    }

    Component.onCompleted: {
        Quickshell.watchFiles = false;
    }
}
