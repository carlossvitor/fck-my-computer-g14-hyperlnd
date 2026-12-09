pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Rectangle {
    id: media
    required property var player
    property bool active: false
    property bool expandedView: false
    signal expanded()
    readonly property real duration: player?.lengthSupported ? Math.max(0, player.length) : 0
    readonly property real position: player?.positionSupported ? Math.max(0, player.position) : 0

    color: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.06))
    radius: 15

    function time(seconds: real): string {
        const s = Math.floor(seconds);
        return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2);
    }

    Timer {
        repeat: true
        interval: 500
        running: media.active && media.player?.isPlaying === true
        onTriggered: media.player.positionChanged()
    }

    GridLayout {
        anchors.fill: parent
        anchors.margins: media.expandedView ? 16 : 10
        columns: media.expandedView ? 3 : 1
        columnSpacing: 14
        rowSpacing: 8

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: media.expandedView ? 245 : 195
            Layout.preferredHeight: 175

            Rectangle {
                id: disc
                anchors.centerIn: parent
                width: Math.max(0, Math.min(parent.width - 6, parent.height - 6, media.expandedView ? 256 : 168))
                height: width
                radius: width / 2
                color: Theme.bg
                border.width: 1
                border.color: Theme.faint

                Repeater {
                    model: 4
                    delegate: Rectangle {
                        id: groove
                        required property int index
                        anchors.centerIn: parent
                        width: disc.width * (0.93 - index * 0.085)
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.faint
                    }
                }

                Canvas {
                    id: cover
                    anchors.centerIn: parent
                    width: disc.width * 0.74
                    height: width
                    readonly property string artwork: media.active ? String(media.player?.trackArtUrl ?? "") : ""
                    property string loadedArtwork: ""

                    onArtworkChanged: {
                        if (loadedArtwork)
                            unloadImage(loadedArtwork);
                        loadedArtwork = artwork;
                        if (loadedArtwork)
                            loadImage(loadedArtwork);
                        requestPaint();
                    }
                    onImageLoaded: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (width < 1 || !loadedArtwork || !isImageLoaded(loadedArtwork))
                            return;
                        ctx.save();
                        ctx.beginPath();
                        ctx.arc(width / 2, height / 2, width / 2, 0, 2 * Math.PI);
                        ctx.clip();
                        ctx.drawImage(loadedArtwork, 0, 0, width, height);
                        ctx.restore();
                    }
                    FrameAnimation {
                        running: media.expandedView && media.active && media.player?.isPlaying === true
                        onTriggered: cover.rotation = (cover.rotation + frameTime * 30) % 360
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 8
                    height: 8
                    radius: width / 2
                    color: Theme.bg
                    border.color: Theme.fg
                }

                TapHandler {
                    enabled: !media.expandedView
                    onTapped: media.expanded()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: media.expandedView
            Layout.preferredWidth: 210
            spacing: 6

            Item { Layout.fillHeight: media.expandedView }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: media.expandedView ? Text.AlignLeft : Text.AlignHCenter
                elide: Text.ElideRight
                color: Theme.fg
                text: media.player?.trackTitle || "Sem mídia em reprodução"
                font.family: Theme.serif
                font.pixelSize: media.expandedView ? 25 : 18
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                horizontalAlignment: media.expandedView ? Text.AlignLeft : Text.AlignHCenter
                elide: Text.ElideRight
                color: Theme.dim
                text: [media.player?.trackAlbum, media.player?.trackArtist].filter(value => value).join(" · ")
                font.family: Theme.mono
                font.pixelSize: 12
            }
            Controls.Slider {
                Layout.fillWidth: true
                visible: media.expandedView && media.duration > 0
                enabled: media.player?.canSeek === true
                from: 0
                to: media.duration
                value: Math.min(media.duration, media.position)
                onMoved: {
                    if (media.player?.canSeek)
                        media.player.position = value;
                }
                background: Rectangle {
                    x: parent.leftPadding
                    y: parent.height / 2 - height / 2
                    width: parent.availableWidth
                    height: 3
                    radius: 2
                    color: Theme.faint
                    Rectangle {
                        width: parent.width * parent.parent.visualPosition
                        height: parent.height
                        radius: parent.radius
                        color: Theme.fg
                    }
                }
                handle: Rectangle {
                    x: parent.leftPadding + (parent.availableWidth - width) * parent.visualPosition
                    y: (parent.height - height) / 2
                    width: 9
                    height: width
                    radius: width / 2
                    color: Theme.fg
                }
            }
            Text {
                Layout.fillWidth: true
                visible: media.duration > 0
                horizontalAlignment: media.expandedView ? Text.AlignLeft : Text.AlignHCenter
                text: media.time(media.position) + " / " + media.time(media.duration)
                color: Theme.dim
                font.family: Theme.mono
                font.pixelSize: 11
            }
            RowLayout {
                Layout.alignment: media.expandedView ? Qt.AlignLeft : Qt.AlignHCenter
                Repeater {
                    model: [
                        { mark: "⏮", name: "Anterior", available: media.player?.canGoPrevious, action: () => media.player.previous() },
                        { mark: media.player?.isPlaying ? "Ⅱ" : "▶", name: media.player?.isPlaying ? "Pausar" : "Reproduzir", available: media.player?.canTogglePlaying, action: () => media.player.togglePlaying() },
                        { mark: "⏭", name: "Próxima", available: media.player?.canGoNext, action: () => media.player.next() }
                    ]
                    delegate: Controls.AbstractButton {
                        id: button
                        required property var modelData
                        text: modelData.name
                        enabled: modelData.available === true
                        Layout.preferredWidth: 35
                        Layout.preferredHeight: 34
                        onClicked: modelData.action()
                        background: Rectangle {
                            color: (button.hovered ? Theme.faint : Theme.bg) ?? "transparent"
                            radius: 9
                        }
                        contentItem: Text {
                            text: button.modelData.mark
                            color: (button.enabled ? Theme.fg : Theme.dim) ?? "transparent"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.pixelSize: 15
                        }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 252
            visible: media.expandedView
            Item { Layout.fillHeight: true }
            ListView {
                id: verseList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: verseHeight * 5
                Layout.maximumHeight: verseHeight * 5
                visible: count > 0
                clip: true
                interactive: false
                keyNavigationEnabled: false
                model: Lyrics.lines

                readonly property int verseHeight: 46
                readonly property real centerTop: Math.max(0, (height - verseHeight) / 2)
                property bool ready: false

                header: Item { height: verseList.centerTop }
                footer: Item { height: verseList.centerTop }
                highlight: Item {}
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: centerTop
                preferredHighlightEnd: centerTop + verseHeight
                highlightMoveVelocity: -1

                function follow(animate: bool): void {
                    if (!ready || count === 0)
                        return;
                    const next = Math.min(count - 1, Math.max(0, Lyrics.at));
                    const adjacent = Math.abs(currentIndex - next) === 1;
                    highlightMoveDuration = animate && adjacent && media.active ? 240 : 0;
                    currentIndex = next;
                    if (highlightMoveDuration === 0)
                        positionViewAtIndex(next, ListView.Center);
                }

                Component.onCompleted: {
                    ready = true;
                    follow(false);
                }
                onModelChanged: Qt.callLater(follow, false)
                Connections {
                    target: Lyrics
                    function onAtChanged() { verseList.follow(true); }
                }

                delegate: Item {
                    id: lyric
                    required property var modelData
                    required property int index
                    readonly property bool highlighted: index === Lyrics.at
                    width: verseList.width
                    height: verseList.verseHeight
                    opacity: highlighted ? 1 : (Math.abs(index - verseList.currentIndex) <= 1 ? 0.85 : 0.55)
                    Behavior on opacity {
                        NumberAnimation { duration: 175; easing.type: Easing.OutCubic }
                    }
                    Text {
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - 10)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: lyric.modelData?.text ?? ""
                        color: lyric.highlighted ? Theme.fg : Theme.dim
                        font.family: Theme.serif
                        font.pixelSize: lyric.highlighted ? 19 : 15
                        Behavior on color {
                            ColorAnimation { duration: 175; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: Lyrics.lines.length === 0
                text: "Letra indisponível"
                horizontalAlignment: Text.AlignHCenter
                color: Theme.dim
                font.family: Theme.mono
                font.pixelSize: 12
            }
            Item { Layout.fillHeight: true }
        }
    }
}
