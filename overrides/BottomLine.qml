pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "platform"
import "RailLogic.js" as RailLogic

Surface {
    id: line
    layer: "line"
    readonly property real u: Theme.unit(screen)
    readonly property var notes: Notices.live.values
    readonly property var note: notes.length > 0 ? notes[notes.length - 1] : null
    property bool earlier: false
    property bool calendar: false
    Connections {
        target: ShellState
        function onMissedWanted(onScreen) {
            if (onScreen === line.screen)
                line.earlier = true;
        }
    }
    onNoteChanged: {
        if (note)
            arrive.restart();
    }
    property date month: new Date()
    anchors {
        left: true
        right: true
        bottom: true
    }
    implicitHeight: 60 * u
    color: "transparent"
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
    Timer {
        readonly property int wait: !line.note || Notices.critical(line.note) ? 0 : (line.note.expireTimeout < 0 ? 8000 : line.note.expireTimeout)
        interval: Math.max(1, wait)
        running: wait > 0 && !noteHover.hovered
        onTriggered: {
            if (line.screen !== Quickshell.screens[0])
                return;
            if (!line.note.transient)
                Notices.missed++;
            line.note.expire();
        }
    }

    component Plate: Rectangle {
        required property Item around
        visible: around.visible
        property bool compact: false
        readonly property real horizontalPadding: (compact ? 9 : 14) * line.u
        readonly property real verticalPadding: (compact ? 6 : 10) * line.u
        x: around.x - horizontalPadding
        y: around.y - verticalPadding
        width: around.width + 2 * horizontalPadding
        height: around.height + 2 * verticalPadding
        radius: compact ? 4 * line.u : 0
        color: compact ? Qt.alpha(Theme.bg, 0.88) : Theme.desktopBg
    }
    Plate {
        around: where
        compact: ShellState.view === "wallpaper"
    }
    Plate {
        around: arrived
    }
    Plate {
        around: standing
        compact: ShellState.view === "wallpaper"
    }
    Row {
        id: where
        x: 36 * line.u
        anchors.verticalCenter: parent.verticalCenter
        spacing: 38 * line.u
        Small {
            useFolioLabelSize: true
            screen: line.screen
            lit: false
            visible: text.length > 0
            text: Theme.who.latitude ? Theme.who.latitude + "   " + Theme.who.longitude : ""
        }
        Small {
            useFolioLabelSize: true
            screen: line.screen
            lit: false
            visible: text.length > 0
            text: Theme.who.place || ""
        }
        Small {
            useFolioLabelSize: true
            screen: line.screen
            lit: false
            link: true
            text: Qt.locale("C").toString(clock.date, "ddd d MMM")
            onPressed: time.pressed(null)
        }
        Small {
            useFolioLabelSize: true
            id: time
            screen: line.screen
            link: true
            text: Qt.formatDateTime(clock.date, "HH:mm:ss")
            onPressed: {
                line.month = new Date();
                line.calendar = !line.calendar;
            }
        }
    }

    Row {
        id: arrived
        visible: line.note !== null
        transform: Translate {
            id: writing
        }
        ParallelAnimation {
            id: arrive
            NumberAnimation {
                target: arrived
                property: "opacity"
                from: 0
                to: 1
                duration: 260
            }
            NumberAnimation {
                target: writing
                property: "x"
                from: 40 * line.u
                to: 0
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
        anchors {
            right: parent.right
            rightMargin: 36 * line.u
            verticalCenter: parent.verticalCenter
        }
        spacing: 22 * line.u
        HoverHandler {
            id: noteHover
        }
        Small {
            useFolioLabelSize: true
            screen: line.screen
            color: Theme.signal
            text: "↳"
        }
        Small {
            useFolioLabelSize: true
            screen: line.screen
            width: Math.min(implicitWidth, line.width * 0.5)
            elide: Text.ElideRight
            text: line.note ? (line.note.appName || "notice") + ": " + line.note.summary + (line.note.body ? " — " + line.note.body.replace(/\s+/g, " ") : "") : ""
        }
        Repeater {
            model: line.note ? line.note.actions : []
            Small {
                useFolioLabelSize: true
                required property var modelData
                screen: line.screen
                link: true
                text: modelData.text
                onPressed: {
                    modelData.invoke();
                    if (line.note && !line.note.resident)
                        line.note.dismiss();
                }
            }
        }
        Small {
            useFolioLabelSize: true
            screen: line.screen
            link: true
            lit: false
            text: line.notes.length > 1 ? "later (+" + (line.notes.length - 1) + ")" : "later"
            onPressed: line.note.dismiss()
        }
    }
    Row {
        id: standing
        visible: line.note === null
        opacity: visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 260
            }
        }
        anchors {
            right: parent.right
            rightMargin: 36 * line.u
            verticalCenter: parent.verticalCenter
        }
        spacing: 38 * line.u
        Small {
            useFolioLabelSize: true
            screen: line.screen
            visible: Notices.history.length > 0
            link: true
            lit: Notices.missed > 0
            text: Notices.missed > 0 ? Notices.missed + " missed" : "earlier"
            onPressed: line.earlier = !line.earlier
        }
        Row {
            spacing: 12 * line.u
            Small {
                useFolioLabelSize: true
                screen: line.screen
                link: true
                lit: Notices.quiet
                text: "quiet"
                onPressed: Notices.quiet = !Notices.quiet
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 40 * line.u
                height: 20 * line.u
                radius: height / 2
                color: "transparent"
                border {
                    width: 1
                    color: Theme.fg
                }
                Rectangle {
                    x: Notices.quiet ? parent.width - width - 4 * line.u : 4 * line.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12 * line.u
                    height: width
                    radius: width / 2
                    color: Notices.quiet ? Theme.signal : Theme.fg
                    Behavior on x {
                        NumberAnimation {
                            duration: 140
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8 * line.u
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notices.quiet = !Notices.quiet
                }
            }
        }
    }

    Sheet {
        id: almanac
        readonly property int firstDay: Qt.locale().firstDayOfWeek % 7
        readonly property real cell: 3 * Theme.folioLabelSize(line.screen)
        anchor.window: line
        anchor.rect.x: Math.round(36 * line.u)
        anchor.rect.y: Math.round(-implicitHeight - 6 * line.u)
        visible: line.calendar
        pad: 22 * line.u
        onVisibleChanged: {
            if (!visible)
                line.calendar = false;
        }
        Column {
            spacing: 12 * line.u
            Row {
                spacing: 24 * line.u
                Small {
                    useFolioLabelSize: true
                    screen: line.screen
                    link: true
                    width: almanac.cell * 5
                    text: Qt.locale("en_GB").toString(line.month, "MMMM yyyy")
                    onPressed: line.month = new Date()
                }
                Small {
                    useFolioLabelSize: true
                    screen: line.screen
                    link: true
                    text: "←"
                    onPressed: line.month = new Date(line.month.getFullYear(), line.month.getMonth() - 1, 1)
                }
                Small {
                    useFolioLabelSize: true
                    screen: line.screen
                    link: true
                    text: "→"
                    onPressed: line.month = new Date(line.month.getFullYear(), line.month.getMonth() + 1, 1)
                }
            }
            Row {
                Repeater {
                    model: 8
                    Small {
                        useFolioLabelSize: true
                        required property int index
                        screen: line.screen
                        lit: false
                        width: almanac.cell
                        horizontalAlignment: Text.AlignRight
                        text: index === 0 ? "wk" : Qt.locale("C").dayName((almanac.firstDay + index - 1) % 7, Locale.ShortFormat).slice(0, 2)
                    }
                }
            }
            Column {
                spacing: 6 * line.u
                Repeater {
                    model: RailLogic.monthWeeks(line.month.getFullYear(), line.month.getMonth(), almanac.firstDay, clock.date)
                    Row {
                        id: week
                        required property var modelData
                        Small {
                            useFolioLabelSize: true
                            screen: line.screen
                            lit: false
                            opacity: 0.6
                            width: almanac.cell
                            horizontalAlignment: Text.AlignRight
                            text: week.modelData.week
                        }
                        Repeater {
                            model: week.modelData.days
                            Item {
                                id: day
                                required property var modelData
                                width: almanac.cell
                                height: number.height
                                Rectangle {
                                    visible: day.modelData.today
                                    anchors.right: parent.right
                                    anchors.rightMargin: -5 * line.u
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: number.implicitWidth + 10 * line.u
                                    height: parent.height + 6 * line.u
                                    color: Theme.fg
                                }
                                Small {
                                    useFolioLabelSize: true
                                    id: number
                                    screen: line.screen
                                    width: parent.width
                                    horizontalAlignment: Text.AlignRight
                                    color: day.modelData.today ? Theme.bg : (day.modelData.inMonth ? Theme.fg : Theme.faint)
                                    text: day.modelData.day
                                }
                            }
                        }
                    }
                }
            }
            Small {
                useFolioLabelSize: true
                screen: line.screen
                lit: false
                text: Qt.locale("en_GB").toString(clock.date, "dddd d MMMM") + " · week " + RailLogic.isoWeek(clock.date)
            }
        }
    }

    Sheet {
        anchor.window: line
        anchor.rect.x: Math.round(line.width - implicitWidth - 36 * line.u)
        anchor.rect.y: Math.round(-implicitHeight - 6 * line.u)
        visible: line.earlier
        pad: 22 * line.u
        onVisibleChanged: {
            if (visible)
                Notices.missed = 0;
            else
                line.earlier = false;
        }
        Column {
            width: 820 * line.u
            spacing: 12 * line.u
            Repeater {
                model: Notices.history.slice(0, 10)
                Row {
                    id: past
                    required property var modelData
                    required property int index
                    spacing: 18 * line.u
                    Small {
                        useFolioLabelSize: true
                        screen: line.screen
                        lit: false
                        width: 110 * line.u
                        text: Qt.formatDateTime(new Date(past.modelData.time), "HH:mm")
                    }
                    Small {
                        useFolioLabelSize: true
                        screen: line.screen
                        color: past.modelData.critical ? Theme.signal : Theme.fg
                        width: 640 * line.u
                        elide: Text.ElideRight
                        text: past.modelData.app + ": " + past.modelData.summary + (past.modelData.body ? " — " + past.modelData.body.replace(/\s+/g, " ") : "")
                    }
                    Small {
                        useFolioLabelSize: true
                        screen: line.screen
                        link: true
                        lit: false
                        text: "×"
                        onPressed: Notices.forget(past.index)
                    }
                }
            }
            Small {
                useFolioLabelSize: true
                screen: line.screen
                link: true
                lit: false
                text: "forget all"
                onPressed: {
                    Notices.clear();
                    line.earlier = false;
                }
            }
        }
    }
}
