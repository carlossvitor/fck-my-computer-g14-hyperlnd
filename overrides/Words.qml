pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "Logic.js" as Logic
import "platform"

DotView {
    id: words
    here: Desktop.showing[screen?.name] ?? ""
    property bool active: true
    readonly property bool softwareRendering: wind.GraphicsInfo.api === GraphicsInfo.Software
    readonly property var waiting: Object.keys(Desktop.waitingSince).map(desk => ({
                name: Logic.deskName(Desktop.windows, desk).replace(/ \+\d+$/, ""),
                desk: desk,
                since: Desktop.waitingSince[desk]
            }))
    readonly property var player: Media.playing?.trackTitle ? Media.playing : null
    readonly property string headline: Logic.headline(clock.date, Theme.who.city || "")
    readonly property var facts: Logic.facts(clock.date, Desktop.windows, here, waiting, {
        playing: player ? {
            title: player.trackTitle,
            artist: player.trackArtist
        } : null,
        missed: Notices.missed
    })
    function follow(link: string): void {
        if (!interactive) return;
        if (link.startsWith("desk:"))
            Desktop.goTo(link.slice(5));
        else if (link === "pause")
            player?.togglePlaying();
        else if (link === "missed")
            ShellState.showMissed(screen);
    }
    readonly property bool sung: Lyrics.lines.length > 0 && Media.player !== null
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    readonly property date pictured: Quickshell.env("FOLIO_NOW") ? new Date(Quickshell.env("FOLIO_NOW")) : clock.date
    Picture {
        id: wind
        anchors.fill: parent
        now: words.pictured
        ink: words.inkColor
        paper: words.paperColor
        reach: breezePointer.containsMouse ? 1 : 0
        pointerX: breezePointer.mouseX / Math.max(1, width) * size.width
        pointerY: (breezePointer.mouseY - y) / Math.max(1, height) * size.height
        opacity: words.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }
    }
    MouseArea {
        id: breezePointer
        anchors.fill: parent
        enabled: words.active && words.interactive
        hoverEnabled: true
        onPositionChanged: wind.disturb()
        onClicked: ShellState.ask("anything")
    }
    Column {
        visible: opacity > 0
        opacity: words.active && !words.sung ? 1 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: words.height * (0.15 + (1 - opacity) * 0.012)
        Behavior on opacity {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }
        width: Math.min(1140 * words.u, words.width * 0.7)
        spacing: 0
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: words.headline
            color: words.labelForeground
            lineHeight: 1.12
            font {
                family: Theme.serif
                pixelSize: 52 * words.u
            }
        }
        Item {
            width: 1
            height: 44 * words.u
        }
        Rectangle {
            visible: words.facts.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56 * words.u
            height: 1
            color: words.labelDim
        }
        Item {
            width: 1
            height: 36 * words.u
        }
        Repeater {
            model: words.facts
            Item {
                id: fact
                required property var modelData
                readonly property real gutter: parent.width / 2 - 170 * words.u
                width: parent.width
                height: said.height + 10 * words.u
                Small {
                    useFolioLabelSize: true
                    anchors.right: parent.left
                    anchors.rightMargin: -fact.gutter + 14 * words.u
                    anchors.baseline: said.baseline
                    screen: words.screen
                    lit: false
                    color: words.labelDim
                    text: fact.modelData.label
                }
                Text {
                    id: said
                    x: fact.gutter + 14 * words.u
                    width: parent.width - x
                    wrapMode: Text.Wrap
                    textFormat: Text.StyledText
                    text: fact.modelData.text
                    color: words.labelForeground
                    linkColor: words.labelForeground
                    font {
                        family: Theme.serif
                        pixelSize: 34 * words.u
                    }
                    onLinkActivated: link => words.follow(link)
                    HoverHandler {
                        enabled: words.interactive
                        cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
            }
        }
    }
    Item {
        id: song
        visible: opacity > 0
        opacity: words.active && words.sung ? 1 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: words.height * 0.11
        width: Math.min(1500 * words.u, words.width * 0.8)
        height: words.height * 0.36
        Behavior on opacity {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }
        Small {
            useFolioLabelSize: true
            id: credit
            anchors.horizontalCenter: parent.horizontalCenter
            screen: words.screen
            lit: false
            color: words.labelDim
            text: Lyrics.title + " · " + Lyrics.artist
        }
        ListView {
            id: verses
            anchors {
                top: credit.bottom
                topMargin: 18 * words.u
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }
            clip: true
            interactive: false
            model: Lyrics.lines
            currentIndex: Math.max(0, Lyrics.at)
            preferredHighlightBegin: height * 0.32
            preferredHighlightEnd: height * 0.32
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: 450
            delegate: Text {
                id: verse
                required property var modelData
                required property int index
                readonly property bool now: index === Lyrics.at
                readonly property int away: Math.abs(index - Math.max(0, Lyrics.at))
                width: verses.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: modelData.text || "·"
                color: now ? words.labelForeground : words.labelDim
                opacity: now ? 1 : Math.max(0.12, 0.62 - 0.17 * (away - 1))
                bottomPadding: 12 * words.u
                font {
                    family: Theme.serif
                    pixelSize: 44 * words.u
                    italic: !now
                }
                scale: now ? 1.18 : 1
                transformOrigin: Item.Center
                Behavior on color {
                    ColorAnimation {
                        duration: 300
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: 300
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutCubic
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: words.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (Media.player?.canSeek)
                            Media.player.position = verse.modelData.at;
                    }
                }
            }
        }
    }
}
