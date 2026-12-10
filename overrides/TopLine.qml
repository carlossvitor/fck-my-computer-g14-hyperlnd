pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "RailLogic.js" as RailLogic
import "Logic.js" as Logic
import "platform"
import "g14"

Surface {
    id: line
    layer: "line"
    readonly property real u: Theme.unit(screen)
    readonly property string here: Desktop.showing[screen.name] ?? ""
    readonly property var desks: RailLogic.workspaceNames(Desktop.workspaces, screen.name, Desktop.occupied)
    readonly property var player: Media.player
    property string tip: ""
    property real tipX: 0
    // Where a camera housing cuts into the top of the screen, if it does. Nothing
    // is put under it: the line keeps to the corners and leaves the middle empty.
    readonly property bool notched: notchRight > notchLeft
    // The room right of the housing, or the whole line where there is none.
    readonly property real room: (notched ? width - notchRight : width) - 2 * 36 * u
    function say(word, text: string): void {
        tip = word.hovered ? text : "";
        if (word.hovered)
            tipX = word.mapToItem(null, word.width / 2, 0).x;
    }
    anchors {
        left: true
        right: true
        top: true
    }
    implicitHeight: 60 * u
    color: "transparent"
    onDesksChanged: Desktop.noteWaiting(Desktop.workspaces.filter(w => w.urgent).map(w => w.name))


    Row {
        id: deskRow
        // Abas de workspace à esquerda.
        x: 36 * line.u
        anchors.verticalCenter: parent.verticalCenter
        spacing: 38 * line.u
        Repeater {
            id: deskItems
            model: line.desks
            Item {
                id: desk
                required property string modelData
                readonly property bool current: modelData === line.here
                readonly property var entry: Desktop.workspaces.find(w => w.name === modelData)
                width: label.width
                height: label.height
                Row {
                    id: label
                    spacing: 6 * line.u
                    Text {
                        text: desk.modelData
                        color: name.color
                        font {
                            family: Theme.mono
                            pixelSize: Math.round(11 * Theme.folioLabelScale(line.screen))
                        }
                    }
                    Small {
                        useFolioLabelSize: true
                        id: name
                        screen: line.screen
                        lit: desk.current || !!desk.entry?.urgent
                        text: Logic.deskName(Desktop.windows, desk.modelData)
                    }
                    Rectangle {
                        visible: !!desk.entry?.urgent
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8 * line.u
                        height: width
                        radius: width / 2
                        color: Theme.signal
                        SequentialAnimation on opacity {
                            running: !!desk.entry?.urgent
                            loops: Animation.Infinite
                            NumberAnimation {
                                to: 0.25
                                duration: 900
                                easing.type: Easing.InOutSine
                            }
                            NumberAnimation {
                                to: 1
                                duration: 900
                                easing.type: Easing.InOutSine
                            }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -10 * line.u
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desktop.goTo(desk.modelData)
                }
            }
        }
    }

    Rectangle {
        readonly property Item under: {
            line.desks;
            return deskItems.count > 0 ? deskItems.itemAt(line.desks.indexOf(line.here)) : null;
        }
        visible: under !== null
        x: deskRow.x + (under ? under.x : 0)
        y: deskRow.y + deskRow.height + 3 * line.u
        width: under ? under.width : 0
        height: 1
        color: Theme.fg
        Behavior on x {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
    }

    Row {
        id: status
        anchors {
            right: parent.right
            rightMargin: 36 * line.u
            verticalCenter: parent.verticalCenter
        }
        spacing: 26 * line.u
        Row {
            visible: line.player !== null
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10 * line.u
            Small {
                useFolioLabelSize: true
                id: playWord
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                lit: false
                text: line.player?.isPlaying ? "playing" : "paused"
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 10 * line.u
                height: width
                radius: width / 2
                color: line.player?.isPlaying ? Theme.fg : "transparent"
                border {
                    width: 1
                    color: Theme.fg
                }
            }
            Small {
                useFolioLabelSize: true
                anchors.baseline: playWord.baseline
                screen: line.screen
                link: true
                // Gives way first when the line is short of room.
                width: Math.max(0, Math.min(implicitWidth, 300 * line.u, line.room - rest.width - status.spacing - playWord.width - 40 * line.u))
                elide: Text.ElideRight
                text: line.player?.trackTitle || line.player?.identity || ""
                onPressed: event => {
                    if (event.button === Qt.RightButton)
                        line.player.next();
                    else if (event.button === Qt.MiddleButton)
                        line.player.previous();
                    else
                        line.player.togglePlaying();
                }
            }
        }
        // Everything but the song, which is the part that can shrink.
        Row {
            id: rest
            anchors.verticalCenter: parent.verticalCenter
            spacing: status.spacing
            Tray {
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                onTipped: (text, x) => {
                    line.tip = text;
                    line.tipX = x;
                }
            }
            Small {
                useFolioLabelSize: true
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                lit: !Sound.muted
                text: Sound.available ? (Sound.muted ? "muted" : "vol " + Math.round(Sound.volume * 100)) : "vol —"
                onPressed: event => {
                    if (event.button === Qt.RightButton)
                        Sound.openMixer();
                    else if (Sound.available)
                        Sound.setMuted(!Sound.muted);
                }
                property real turned: 0
                onWheeled: event => {
                    if (!Sound.available)
                        return;
                    turned += event.angleDelta.y;
                    const notches = turned > 0 ? Math.floor(turned / 120) : Math.ceil(turned / 120);
                    if (notches === 0)
                        return;
                    turned -= notches * 120;
                    Sound.setVolume(Math.max(0, Math.min(Sound.loudest, Math.round(Sound.volume * 100 + notches * 2) / 100)));
                }
            }
            Small {
                useFolioLabelSize: true
                id: netWord
                visible: true
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                lit: !!(networkMenu.joined || networkMenu.wired)
                color: networkMenu.visible ? Theme.signal : lit ? Theme.fg : Theme.dim
                text: "WI-FI"
                onHoveredChanged: line.say(netWord, networkMenu.status)
                onPressed: line.togglePanel(networkMenu)
            }
            Small {
                useFolioLabelSize: true
                id: vpnWord
                visible: Machine.vpn !== null
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                text: "vpn"
                onHoveredChanged: line.say(vpnWord, Machine.vpn?.detail ?? "")
                onPressed: Machine.open("vpn")
            }
            Small {
                useFolioLabelSize: true
                id: bluetoothWord
                visible: Machine.bluetooth !== null
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                text: "bt " + (Machine.bluetooth?.count ?? "")
                onHoveredChanged: line.say(bluetoothWord, Machine.bluetooth?.detail ?? "")
                onPressed: Machine.open("bluetooth")
            }
            Small {
                useFolioLabelSize: true
                id: batteryWord
                visible: Machine.battery !== null
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                // Dim while plugged in, lit while it is the battery being spent.
                lit: Machine.battery?.spending ?? false
                color: batteryProfileMenu.visible ? Theme.signal : Machine.battery?.low ? Theme.signal : (lit ? Theme.fg : Theme.dim)
                text: Machine.battery ? "bat " + Machine.battery.percent + (Machine.battery.charging ? "+" : "") : ""
                onHoveredChanged: line.say(batteryWord, Machine.battery ? Machine.battery.percent + " · " + Machine.battery.detail : "")
                onPressed: {
                    if (batteryProfileMenu.visible)
                        line.togglePanel(displayMenu);
                    else
                        line.togglePanel(batteryProfileMenu);
                }
            }
        }
    }

    PopupWindow {
        anchor.window: line
        anchor.rect.x: Math.round(Math.max(8, Math.min(line.width - implicitWidth - 8, line.tipX - implicitWidth / 2)))
        anchor.rect.y: line.height
        implicitWidth: Math.ceil(tipLabel.implicitWidth + 28 * line.u)
        implicitHeight: Math.ceil(tipLabel.implicitHeight + 18 * line.u)
        visible: line.tip.length > 0 && ShellState.menuItem === null && !batteryProfileMenu.visible && !networkMenu.visible && !displayMenu.visible
        color: Theme.bg
        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border {
                width: 1
                color: Theme.faint
            }
        }
        Small {
            useFolioLabelSize: true
            id: tipLabel
            anchors.centerIn: parent
            screen: line.screen
            text: line.tip
        }
    }

    function togglePanel(panel): void {
        const show = !panel.visible;
        networkMenu.visible = false;
        batteryProfileMenu.visible = false;
        displayMenu.visible = false;
        panel.visible = show;
    }

    function switchPanel(panel): void {
        networkMenu.visible = false;
        batteryProfileMenu.visible = false;
        displayMenu.visible = false;
        panel.visible = true;
    }

    G14WifiPanel {
        id: networkMenu
        bar: line
        indicator: netWord
    }
    G14BatteryPanel {
        id: batteryProfileMenu
        bar: line
        indicator: batteryWord
        onSwitchToDisplay: line.switchPanel(displayMenu)
    }
    G14DisplayPanel {
        id: displayMenu
        bar: line
        indicator: batteryWord
        onSwitchToBattery: line.switchPanel(batteryProfileMenu)
    }
}
