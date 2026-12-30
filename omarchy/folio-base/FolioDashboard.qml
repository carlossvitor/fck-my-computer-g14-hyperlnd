pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "platform"

Surface {
    id: panel
    screen: Quickshell.screens.find(output => output.name.startsWith("eDP")) ?? Quickshell.screens[0] ?? null
    anchors { top: true; left: true; right: true }
    implicitHeight: Math.ceil(cardHeight)
    exclusionMode: ExclusionMode.Ignore
    layer: "above"
    color: "transparent"
    visible: screen !== null && !ShellState.locked

    property bool opened: false
    property int tab: 0
    readonly property real panelWidth: Math.max(0, Math.min(970, width - 24))
    readonly property real cardHeight: tab === 1 ? 385 : 465
    readonly property var player: Media.player

    function close(): void {
        showDelay.stop();
        hideDelay.stop();
        opened = false;
    }

    Component.onCompleted: console.info("FOLIO_PREVIA_PAINEL_READY")

    onVisibleChanged: if (!visible) close()
    Connections {
        target: ShellState
        function onAskingChanged() { if (ShellState.asking) panel.close(); }
        function onKeysChanged() { if (ShellState.keys) panel.close(); }
    }

    Binding {
        target: Lyrics
        property: "dashboardWanted"
        value: panel.visible && panel.opened && panel.tab === 1
    }

    // Only the edge strip and the visible panel receive input.
    mask: Region {
        regions: [
            Region { item: trigger },
            Region { item: card; intersection: Intersection.Combine }
        ]
    }

    Item {
        id: trigger
        width: Math.min(210, panel.panelWidth)
        height: 5
        anchors.horizontalCenter: parent.horizontalCenter
        HoverHandler {
            onHoveredChanged: {
                if (hovered && !panel.opened && !ShellState.asking && !ShellState.keys)
                    showDelay.restart();
                else if (!hovered)
                    showDelay.stop();
            }
        }
    }

    Timer {
        id: showDelay
        interval: 160
        onTriggered: {
            panel.tab = 0;
            panel.opened = true;
            hideDelay.restart();
        }
    }

    Timer {
        id: hideDelay
        interval: 380
        onTriggered: if (!inside.hovered) panel.close()
    }

    Item {
        id: card
        width: panel.panelWidth
        height: panel.cardHeight
        visible: y > -height
        anchors.horizontalCenter: parent.horizontalCenter
        y: panel.opened ? 0 : -height
        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: inside
            onHoveredChanged: hovered ? hideDelay.stop() : hideDelay.restart()
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            radius: 20
            border.color: Theme.faint
        }

        Canvas {
            id: dots
            anchors.fill: parent
            opacity: 0.35
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Theme.fg;
                for (let x = 16; x < width - 12; x += 8) {
                    ctx.fillRect(x, 7, 1, 1);
                    ctx.fillRect(x, height - 8, 1, 1);
                }
            }
            Connections {
                target: Theme
                function onFgChanged() { dots.requestPaint(); }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: ["Overview", "Media", "Performance", "Weather"]
                    delegate: Item {
                        id: tabButton
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        Text {
                            anchors.centerIn: parent
                            color: panel.tab === tabButton.index ? Theme.fg : Theme.dim
                            text: tabButton.modelData
                            font.family: Theme.mono
                            font.pixelSize: 14
                        }
                        Rectangle {
                            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                            width: 75
                            height: 2
                            radius: 1
                            color: Theme.fg
                            visible: panel.tab === tabButton.index
                        }
                        TapHandler { onTapped: panel.tab = tabButton.index }
                    }
                }
            }

            RowLayout {
                visible: panel.tab === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 9

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 200
                    spacing: 9

                    FolioDashboardReadings {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        store: readings
                        mode: "weatherCard"
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 15
                        color: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.06))
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: clock.date.toLocaleDateString(Qt.locale("en_GB"), "dddd")
                                color: Theme.dim
                                font.family: Theme.mono
                                font.pixelSize: 13
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: clock.date.toLocaleTimeString(Qt.locale("en_GB"), "HH:mm")
                                color: Theme.fg
                                font.family: Theme.serif
                                font.pixelSize: Math.min(66, parent.width * 0.30)
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: clock.date.toLocaleDateString(Qt.locale("en_GB"), "d MMM yyyy")
                                color: Theme.dim
                                font.family: Theme.mono
                                font.pixelSize: 12
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 310
                    spacing: 9

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 82
                        radius: 15
                        color: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.06))
                        Column {
                            anchors { left: parent.left; right: parent.right; margins: 15; verticalCenter: parent.verticalCenter }
                            spacing: 5
                            Text { text: Quickshell.env("USER") || "User"; color: Theme.fg; font.family: Theme.mono; font.pixelSize: 15 }
                            Text { text: "Arch Linux · " + (Quickshell.env("XDG_CURRENT_DESKTOP") || "Sway"); color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12 }
                            Text {
                                readonly property var elapsed: readings.metrics.uptime
                                visible: elapsed !== undefined
                                text: elapsed === undefined ? "" : Math.floor(elapsed / 3600) + " h " + Math.floor(elapsed / 60) % 60 + " min uptime"
                                color: Theme.dim
                                font.family: Theme.mono
                                font.pixelSize: 11
                            }
                        }
                    }

                    Rectangle {
                        id: calendar
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 15
                        color: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.06))
                        readonly property int year: clock.date.getFullYear()
                        readonly property int month: clock.date.getMonth()
                        readonly property int start: new Date(year, month, 1).getDay()

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 11
                            spacing: 3
                            Text {
                                Layout.fillWidth: true
                                text: clock.date.toLocaleDateString(Qt.locale("en_GB"), "MMMM yyyy")
                                color: Theme.fg
                                font.family: Theme.mono
                                font.pixelSize: 14
                            }
                            GridLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                columns: 7
                                rowSpacing: 1
                                columnSpacing: 1
                                uniformCellWidths: true
                                uniformCellHeights: true
                                Repeater {
                                    model: 49
                                    delegate: Item {
                                        id: cell
                                        required property int index
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        readonly property date date: new Date(calendar.year, calendar.month, index - 6 - calendar.start)
                                        readonly property bool today: index >= 7 && date.getMonth() === calendar.month && date.getDate() === clock.date.getDate()
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: Math.min(cell.width, cell.height, 22)
                                            height: width
                                            radius: width / 2
                                            color: Theme.fg
                                            visible: cell.today
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            text: cell.index < 7 ? Qt.locale("en_GB").dayName((cell.index + 6) % 7 + 1, Locale.ShortFormat).slice(0, 3) : cell.date.getDate()
                                            color: cell.today ? Theme.bg : cell.index < 7 || cell.date.getMonth() !== calendar.month ? Theme.dim : Theme.fg
                                            font.family: Theme.mono
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                FolioDashboardReadings {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 206
                    store: readings
                    mode: "overview"
                }

                FolioDashboardMedia {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 225
                    player: panel.player
                    active: panel.opened && panel.tab === 0
                    onExpanded: panel.tab = 1
                }
            }

            FolioDashboardMedia {
                visible: panel.tab === 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                player: panel.player
                active: panel.opened && panel.tab === 1
                expandedView: true
            }
            FolioDashboardReadings {
                visible: panel.tab === 2
                Layout.fillWidth: true
                Layout.fillHeight: true
                store: readings
                mode: "metrics"
            }

            FolioDashboardReadings {
                visible: panel.tab === 3
                Layout.fillWidth: true
                Layout.fillHeight: true
                store: readings
                mode: "forecast"
            }

        }
    }

    FolioDashboardData {
        id: readings
        polling: panel.visible && panel.opened
        showingWeather: panel.tab === 0 || panel.tab === 3
        showingMetrics: panel.tab === 0 || panel.tab === 2
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: panel.opened
    }
}
