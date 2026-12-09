pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

// The session lock the compositor provides: if the shell dies, it stays locked.
Scope {
    LockAuth {
        id: checker
        config: "swaylock"
    }
    IpcHandler {
        target: "suspendLock"
        function isSecure(): bool {
            return folioLock.secure
        }
    }
    WlSessionLock {
        id: folioLock
        locked: ShellState.locked
        WlSessionLockSurface {
            id: surface
            color: Theme.bg
            LockFace {
                anchors.fill: parent
                screen: surface.screen
                auth: checker
            }
        }
    }
}
