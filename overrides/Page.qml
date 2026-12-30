pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "platform"

Surface {
    id: page
    layer: "page"
    readonly property real u: Theme.unit(screen)
    readonly property string here: Desktop.showing[screen.name] ?? ""
    readonly property bool bare: !Desktop.windows.some(w => w.workspace === page.here)
    readonly property string view: words.softwareRendering ? "words" : ShellState.view
    readonly property bool worded: bare && view === "words"
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.desktopBg
    Image {
        anchors.fill: parent
        visible: page.view === "wallpaper"
        source: visible ? Theme.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }
    Words {
        id: words
        anchors.fill: parent
        screen: page.screen
        here: page.here
        active: page.worded
    }
    Item {
        id: views
        anchors.fill: parent
        opacity: page.bare && page.view !== "words" ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }
        Loader {
            anchors.fill: parent
            active: views.visible && page.view === "orbit"
            sourceComponent: Orbit {
                screen: page.screen
                here: page.here
                live: page.bare
            }
        }
        Loader {
            anchors.fill: parent
            active: views.visible && page.view === "dial"
            sourceComponent: Dial {
                screen: page.screen
                here: page.here
                live: page.bare
            }
        }
        Loader {
            anchors.fill: parent
            active: views.visible && page.view === "numeral"
            sourceComponent: Numeral {
                screen: page.screen
                here: page.here
                live: page.bare
            }
        }
        Loader {
            anchors.fill: parent
            active: views.visible && page.view === "plate"
            sourceComponent: Plate {
                screen: page.screen
                here: page.here
                live: page.bare
            }
        }
    }
    Rectangle {
        visible: turner.visible
        opacity: turner.opacity
        anchors.centerIn: turner
        width: turner.width + 36 * page.u
        height: turner.height + 18 * page.u
        color: Theme.desktopBg
    }
    Row {
        id: turner
        visible: opacity > 0
        opacity: page.bare && page.view !== "wallpaper" && !words.softwareRendering ? 1 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: page.height - 104 * page.u
        spacing: 26 * page.u
        Behavior on opacity {
            NumberAnimation { duration: 320 }
        }
        Repeater {
            model: ShellState.dynamicViews
            Small {
                useFolioLabelSize: true
                required property string modelData
                screen: page.screen
                link: true
                lit: modelData === page.view
                text: modelData
                onPressed: ShellState.show(modelData)
            }
        }
    }
}
