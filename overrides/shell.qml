import QtQuick
import Quickshell
import Quickshell.Wayland
import "platform"

ShellRoot {
    Surface {
        id: awakeSurface
        screen: Quickshell.screens[0] ?? null
        anchors { top: true; left: true }
        implicitWidth: 1
        implicitHeight: 1
        color: "transparent"
        mask: Region {}
        exclusionMode: ExclusionMode.Ignore
        layer: "overlay"
        visible: screen !== null && ShellState.stayAwake
        IdleInhibitor {
            window: awakeSurface
            enabled: awakeSurface.visible
        }
    }
    // The shell can have several faces over the same workings, one up at a time.
    // Folio is the only one so far; another gets a loader of its own beside this.
    LazyLoader {
        active: ShellState.face === "folio"
        Scope {
            Variants {
                model: Quickshell.screens
                Page {
                    required property var modelData
                    screen: modelData
                }
            }
            Variants {
                model: Quickshell.screens
                TopLine {
                    required property var modelData
                    screen: modelData
                }
            }
            Variants {
                model: Quickshell.screens
                BottomLine {
                    required property var modelData
                    screen: modelData
                }
            }
            Variants {
                model: Quickshell.screens
                Ring {
                    required property var modelData
                    screen: modelData
                }
            }
            Ask {}
            KeySheet {}
            FolioQuickCenter {}
            FolioSideSliders {}
            FolioObsidian {}
            FolioDashboard {}
        }
    }
    // What the rest of the desktop wears follows the face.
    Connections {
        target: ShellState
        function onFaceChanged() {
            Dress.wear(ShellState.face);
        }
    }
    FolioPowerMenu {}
    TouchpadOsd {}
    FolioAppearance {}
    TrayMenu {}
    Lock {}
    Hotkeys {}
    Grants {}
}
