pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import "platform"

Surface {
    id: central
    screen: Quickshell.screens.find(output => output.name.startsWith("eDP")) ?? Quickshell.screens[0] ?? null
    anchors { bottom: true; right: true }
    implicitWidth: 400
    implicitHeight: Math.min(590, (screen?.height ?? 620) * 0.78)
    exclusionMode: ExclusionMode.Ignore
    layer: "above"
    visible: screen !== null && !ShellState.locked
    color: "transparent"

    property bool opened: false
    property bool bluetoothOpen: false
    property bool audioOpen: false
    property bool noticesOpen: false
    property bool settingsOpen: false
    property bool stayAwake: false
    property bool oled: false
    property bool recording: false
    property string recordError: ""
    readonly property var input: Pipewire.defaultAudioSource
    readonly property var mic: input?.audio ?? null
    readonly property color paper: oled ? "#000000" : Theme.bg
    readonly property color card: Qt.tint(paper, Qt.alpha(Theme.fg, 0.065))

    Component.onCompleted: {
        console.info("FOLIO_CENTRAL_READY");
        console.info("FOLIO_CENTRAL_AUDIO_READY");
    }
    onVisibleChanged: if (!visible) dismiss()
    Connections {
        target: ShellState
        function onAskingChanged() { if (ShellState.asking) central.dismiss(); }
        function onKeysChanged() { if (ShellState.keys) central.dismiss(); }
    }
    PwObjectTracker {
        objects: central.input ? [central.input] : []
    }
    IdleInhibitor {
        window: central
        enabled: central.stayAwake && central.visible
    }

    function dismiss(): void {
        enterDelay.stop();
        leaveDelay.stop();
        opened = false;
        bluetoothOpen = false;
        audioOpen = false;
        noticesOpen = false;
        settingsOpen = false;
    }

    function toggleBluetoothPanel(): void {
        bluetoothOpen = !bluetoothOpen;
        if (bluetoothOpen)
            audioOpen = false;
        if (bluetoothOpen && bluetooth.adapter && !bluetooth.blocked && !bluetooth.enabledRadio)
            bluetooth.adapter.enabled = true;
    }

    function toggleAudioPanel(): void {
        audioOpen = !audioOpen;
        if (audioOpen)
            bluetoothOpen = false;
    }

    function toggleRecording(): void {
        recordError = "";
        if (capture.running) {
            capture.signal(2);
            return;
        }
        capture.command = [
            "python3", Theme.configHome + "/quickshell/folio/folio_gravar_tela.py", screen.name
        ];
        capture.running = true;
        dismiss();
    }

    Process {
        id: capture
        onStarted: recordingDelay.restart()
        onExited: function(code, status) {
            recordingDelay.stop();
            if (central.recording && (code === 0 || status === 1)) {
                Quickshell.execDetached(["notify-send", "Folio · screen recording", "Recording finished. Check the Gravações folder in your videos directory."]);
            } else if (code !== 0) {
                central.recordError = "Could not record. Check whether wf-recorder is installed.";
                Quickshell.execDetached(["notify-send", "Folio · screen recording", central.recordError]);
            }
            central.recording = false;
        }
    }
    Timer {
        id: recordingDelay
        interval: 450
        onTriggered: {
            if (!capture.running)
                return;
            central.recording = true;
            Quickshell.execDetached(["notify-send", "Folio · screen recording", "Recording your screen. Open Quick Settings to stop."]);
        }
    }

    mask: Region {
        Region { item: trigger }
        Region { item: drawer; intersection: Intersection.Combine }
    }

    Item {
        id: trigger
        width: 98
        height: 5
        x: central.width - width
        y: central.height - height
        HoverHandler {
            onHoveredChanged: {
                if (hovered && !central.opened && !ShellState.asking && !ShellState.keys)
                    enterDelay.restart();
                else if (!hovered)
                    enterDelay.stop();
            }
        }
    }
    Timer {
        id: enterDelay
        interval: 140
        onTriggered: {
            central.opened = true;
            focusTimer.checkDay();
            leaveDelay.restart();
        }
    }
    Timer {
        id: leaveDelay
        interval: 450
        onTriggered: if (!inside.hovered) central.dismiss()
    }

    component Card: Rectangle {
        radius: 12
        color: central.card
    }

    component Caption: Text {
        color: Theme.dim
        textFormat: Text.PlainText
        font.family: Theme.mono
        font.pixelSize: 10
        elide: Text.ElideRight
    }

    component Heading: Caption {
        color: Theme.fg
        font.pixelSize: 14
    }

    component Action: Basic.Button {
        id: action
        property bool active: false
        property bool alert: false
        implicitHeight: 30
        padding: 6
        background: Rectangle {
            radius: 9
            color: action.alert ? Theme.signal
                : action.active ? Theme.fg : (action.hovered ? Theme.faint : central.paper)
        }
        contentItem: Text {
            text: action.text
            color: !action.enabled ? Theme.dim : (action.active || action.alert) ? central.paper : Theme.fg
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: Theme.mono
            font.pixelSize: 11
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }

    component Tile: Action {
        id: tile
        Layout.fillWidth: true
        Layout.preferredWidth: 52
        Layout.preferredHeight: 40
        property string glyph: ""
        contentItem: Item {
            Canvas {
                anchors.centerIn: parent
                width: 19
                height: 19
                readonly property color ink: !tile.enabled ? Theme.dim : (tile.active || tile.alert) ? central.paper : Theme.fg
                readonly property string kind: tile.glyph
                onInkChanged: requestPaint()
                onKindChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = ink;
                    ctx.lineWidth = 1.35;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.beginPath();
                    switch (kind) {
                    case "speaker":
                        ctx.moveTo(2, 7);
                        ctx.lineTo(5, 7);
                        ctx.lineTo(9.5, 3);
                        ctx.lineTo(9.5, 16);
                        ctx.lineTo(5, 12);
                        ctx.lineTo(2, 12);
                        ctx.closePath();
                        ctx.moveTo(12, 6);
                        ctx.quadraticCurveTo(16, 9.5, 12, 13);
                        ctx.moveTo(14.5, 3.5);
                        ctx.quadraticCurveTo(20, 9.5, 14.5, 15.5);
                        break;
                    case "bluetooth":
                        ctx.moveTo(5, 5);
                        ctx.lineTo(14, 13);
                        ctx.lineTo(9.5, 17);
                        ctx.lineTo(9.5, 2);
                        ctx.lineTo(14, 6);
                        ctx.lineTo(5, 14);
                        break;
                    case "mic":
                    case "muted":
                        ctx.moveTo(7, 4.5);
                        ctx.arcTo(7, 2, 9.5, 2, 2.5);
                        ctx.arcTo(12, 2, 12, 5, 2.5);
                        ctx.lineTo(12, 8);
                        ctx.arcTo(12, 11, 9.5, 11, 2.5);
                        ctx.arcTo(7, 11, 7, 8, 2.5);
                        ctx.closePath();
                        ctx.moveTo(5, 8);
                        ctx.quadraticCurveTo(5, 14, 9.5, 14);
                        ctx.quadraticCurveTo(14, 14, 14, 8);
                        ctx.moveTo(9.5, 14);
                        ctx.lineTo(9.5, 17);
                        if (kind === "muted") {
                            ctx.moveTo(3, 3);
                            ctx.lineTo(16, 16);
                        }
                        break;
                    case "quiet":
                        ctx.arc(9.5, 9.5, 6.6, 0, Math.PI * 2);
                        ctx.moveTo(6, 9.5);
                        ctx.lineTo(13, 9.5);
                        break;
                    case "record":
                        ctx.arc(9.5, 9.5, 6.5, 0, Math.PI * 2);
                        ctx.moveTo(12, 9.5);
                        ctx.arc(9.5, 9.5, 2.5, 0, Math.PI * 2);
                        break;
                    case "stop":
                        ctx.rect(4, 4, 11, 11);
                        break;
                    case "cup":
                        ctx.moveTo(3, 5);
                        ctx.lineTo(12.5, 5);
                        ctx.lineTo(12.5, 9.5);
                        ctx.quadraticCurveTo(12.5, 13, 7.8, 13);
                        ctx.quadraticCurveTo(3, 13, 3, 9.5);
                        ctx.closePath();
                        ctx.moveTo(13, 6);
                        ctx.quadraticCurveTo(18, 6, 16.5, 9);
                        ctx.quadraticCurveTo(15, 11, 12.5, 10);
                        ctx.moveTo(2, 16);
                        ctx.lineTo(15, 16);
                        break;
                    case "settings":
                        for (let i = 0; i <= 30; i++) {
                            const phase = i % 5;
                            const angle = i * 2 * Math.PI / 30;
                            const r = phase === 1 || phase === 2 ? 7.4 : 5.8;
                            const x = 9.5 + r * Math.cos(angle);
                            const y = 9.5 + r * Math.sin(angle);
                            if (i === 0) ctx.moveTo(x, y);
                            else ctx.lineTo(x, y);
                        }
                        ctx.closePath();
                        ctx.moveTo(12, 9.5);
                        ctx.arc(9.5, 9.5, 2.5, 0, Math.PI * 2);
                        break;
                    }
                    ctx.stroke();
                }
            }
        }
    }

    Rectangle {
        id: drawer
        width: central.width - 7
        height: Math.min(central.height, contents.implicitHeight + 24)
        x: central.opened ? central.width - width : central.width
        y: central.height - height
        visible: x < central.width
        radius: 18
        bottomRightRadius: 0
        topRightRadius: 0
        color: central.paper
        border.color: Theme.faint
        Behavior on x { NumberAnimation { duration: 225; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: inside
            onHoveredChanged: hovered ? leaveDelay.stop() : leaveDelay.restart()
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 12
            contentWidth: width
            contentHeight: contents.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Basic.ScrollBar.vertical: Basic.ScrollBar {}

            ColumnLayout {
                id: contents
                width: parent.width
                spacing: 8

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: notices.implicitHeight + 16
                    ColumnLayout {
                        id: notices
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                        spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                Layout.fillWidth: true
                                Heading { text: "Notifications" }
                                Caption {
                                    Layout.fillWidth: true
                                    text: Notices.history.length === 0 ? "You're all caught up"
                                        : Notices.history.length + (Notices.history.length === 1 ? " notification" : " notifications")
                                }
                            }
                            Action {
                                enabled: Notices.history.length > 0
                                text: central.noticesOpen ? "Hide" : "Show"
                                onClicked: central.noticesOpen = !central.noticesOpen
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: central.noticesOpen && Notices.history.length > 0
                            Repeater {
                                model: central.noticesOpen ? Notices.history.slice(0, 6) : []
                                delegate: RowLayout {
                                    id: note
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Caption {
                                            Layout.fillWidth: true
                                            text: note.modelData.app || ""
                                        }
                                        Caption {
                                            Layout.fillWidth: true
                                            color: note.modelData.critical ? Theme.signal : Theme.fg
                                            text: note.modelData.summary || ""
                                        }
                                        Caption {
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: note.modelData.body || ""
                                            maximumLineCount: 2
                                            wrapMode: Text.Wrap
                                        }
                                    }
                                    Action {
                                        text: "×"
                                        Accessible.name: "Dismiss notification"
                                        onClicked: Notices.forget(note.index)
                                    }
                                }
                            }
                            Action {
                                Layout.alignment: Qt.AlignRight
                                text: "Clear history"
                                onClicked: Notices.clear()
                            }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: controls.implicitHeight + 16
                    ColumnLayout {
                        id: controls
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                        spacing: 6
                        Heading { text: "Quick Settings" }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Tile {
                                text: "Bluetooth"
                                glyph: "bluetooth"
                                Accessible.name: text
                                Accessible.description: "Open Bluetooth devices. Right-click to turn Bluetooth off."
                                active: central.bluetoothOpen || bluetooth.enabledRadio
                                onClicked: central.toggleBluetoothPanel()
                                TapHandler {
                                    acceptedButtons: Qt.RightButton
                                    enabled: bluetooth.enabledRadio && !bluetooth.blocked
                                    onTapped: {
                                        central.bluetoothOpen = false;
                                        bluetooth.adapter.enabled = false;
                                    }
                                }
                            }
                            Tile {
                                text: "Audio outputs"
                                glyph: "speaker"
                                Accessible.name: text
                                active: central.audioOpen
                                onClicked: central.toggleAudioPanel()
                            }
                            Tile {
                                text: central.mic?.muted ? "Unmute microphone" : "Mute microphone"
                                glyph: central.mic?.muted ? "muted" : "mic"
                                Accessible.name: text
                                enabled: central.mic !== null
                                active: enabled && !central.mic.muted
                                onClicked: central.mic.muted = !central.mic.muted
                            }
                            Tile {
                                text: "Do Not Disturb"
                                glyph: "quiet"
                                Accessible.name: text
                                active: Notices.quiet
                                onClicked: Notices.quiet = !Notices.quiet
                            }
                            Tile {
                                text: capture.running ? "Stop recording" : "Record screen"
                                glyph: capture.running ? "stop" : "record"
                                Accessible.name: text
                                alert: central.recording
                                onClicked: central.toggleRecording()
                            }
                            Tile {
                                text: "Keep awake"
                                glyph: "cup"
                                Accessible.name: text
                                active: central.stayAwake
                                onClicked: central.stayAwake = !central.stayAwake
                            }
                            Tile {
                                text: "Settings"
                                glyph: "settings"
                                Accessible.name: text
                                active: central.settingsOpen
                                onClicked: central.settingsOpen = !central.settingsOpen
                            }
                        }
                        Caption {
                            Layout.fillWidth: true
                            text: central.recordError || (central.recording ? "● Recording screen" : central.stayAwake ? "Idle timeout paused" : "")
                            visible: text !== ""
                        }
                        Item {
                            Layout.fillWidth: true
                            property real extent: central.bluetoothOpen ? bluetooth.implicitHeight + 4 : 0
                            Layout.preferredHeight: extent
                            visible: extent > 0
                            clip: true
                            Behavior on extent {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }
                            FolioQuickBluetooth {
                                id: bluetooth
                                width: parent.width
                                y: 4
                                active: central.opened && central.bluetoothOpen
                                card: central.paper
                            }
                        }
                        Item {
                            Layout.fillWidth: true
                            property real extent: central.audioOpen ? audioOutputs.implicitHeight + 4 : 0
                            Layout.preferredHeight: extent
                            visible: extent > 0
                            clip: true
                            Behavior on extent {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }

                            ColumnLayout {
                                id: audioOutputs
                                width: parent.width
                                y: 4
                                spacing: 5
                                readonly property var sinks: Pipewire.nodes.values.filter(node => node.isSink && !node.isStream && node.audio)

                                Heading { text: "Audio outputs" }
                                Caption {
                                    Layout.fillWidth: true
                                    visible: !Pipewire.ready || audioOutputs.sinks.length === 0
                                    text: Pipewire.ready ? "No audio outputs available" : "Waiting for PipeWire…"
                                }
                                ListView {
                                    id: sinkList
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.min(162, count * 33 - (count ? 3 : 0))
                                    visible: count > 0
                                    model: audioOutputs.sinks
                                    spacing: 3
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    Basic.ScrollBar.vertical: Basic.ScrollBar {}
                                    delegate: Action {
                                        id: sinkButton
                                        required property PwNode modelData
                                        readonly property string label: modelData.description || modelData.nickname || modelData.name
                                        width: sinkList.width - (sinkList.contentHeight > sinkList.height ? 9 : 0)
                                        height: 30
                                        enabled: Pipewire.ready
                                        active: Pipewire.defaultAudioSink === modelData
                                        text: active ? "✓ " + label : label
                                        Accessible.name: label
                                        Accessible.description: active ? "Default output" : "Set as default output"
                                        onClicked: Pipewire.preferredDefaultAudioSink = modelData
                                    }
                                }
                            }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: appearance.implicitHeight + 16
                    visible: central.settingsOpen
                    ColumnLayout {
                        id: appearance
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                        Heading { text: "Quick Settings appearance" }
                        RowLayout {
                            Layout.fillWidth: true
                            Action { text: "Folio"; active: !central.oled; Layout.fillWidth: true; onClicked: central.oled = false }
                            Action { text: "OLED"; active: central.oled; Layout.fillWidth: true; onClicked: central.oled = true }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: focusTimer.implicitHeight + 18
                    FolioQuickFocus {
                        id: focusTimer
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                        paper: central.paper
                        card: central.paper
                    }
                }
            }
        }
    }
}
