pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic
import Quickshell
import Quickshell.Io
import "platform"

Surface {
    id: panel
    screen: Quickshell.screens.find(output => output.name.startsWith("eDP")) ?? Quickshell.screens[0] ?? null
    anchors.right: true
    implicitWidth: 106
    implicitHeight: 225
    exclusionMode: ExclusionMode.Ignore
    layer: "above"
    visible: screen !== null && !ShellState.locked
    color: "transparent"

    property bool opened: false
    property string backlight: ""
    property int brightness: 0
    property int pendingBrightness: -1
    property bool brightnessError: false

    Component.onCompleted: console.info("FOLIO_VOLUME_BRILHO_READY")
    onVisibleChanged: if (!visible) dismiss()

    Connections {
        target: ShellState
        function onAskingChanged() { if (ShellState.asking) panel.dismiss(); }
        function onKeysChanged() { if (ShellState.keys) panel.dismiss(); }
    }

    function dismiss(): void {
        openDelay.stop();
        closeDelay.stop();
        opened = false;
    }

    function readBrightness(output): void {
        if (brightnessWriter.running || pendingBrightness >= 0)
            return;
        const lights = output.trim().split(/\r?\n/).map(line => line.split(",")).filter(fields =>
            fields[1] === "backlight" && /^[a-zA-Z0-9_.:-]+$/.test(fields[0]) && /^\d+%$/.test(fields[3] ?? ""));
        const amdLights = lights.filter(fields => fields[0].startsWith("amdgpu_bl"));
        const light = lights.find(fields => fields[0] === "amdgpu_bl1")
            ?? (amdLights.length === 1 ? amdLights[0] : null)
            ?? (lights.length === 1 && !lights[0][0].startsWith("nvidia") ? lights[0] : null);
        backlight = light?.[0] ?? "";
        if (light)
            brightness = Math.min(100, Number.parseInt(light[3]));
    }

    function setBrightness(value): void {
        if (!backlight)
            return;
        pendingBrightness = Math.max(1, Math.min(100, Math.round(value)));
        brightness = pendingBrightness;
        if (!brightnessWriter.running && !writeDelay.running)
            writeDelay.start();
    }

    function flushBrightness(): void {
        if (!backlight || brightnessWriter.running || pendingBrightness < 0)
            return;
        const amount = pendingBrightness;
        pendingBrightness = -1;
        brightnessWriter.command = ["brightnessctl", "-q", "-d", backlight, "set", amount + "%"];
        brightnessWriter.running = true;
    }

    function maybeClose(): void {
        if (!hover.hovered && !volume.pressed && !light.pressed)
            closeDelay.restart();
    }

    mask: Region {
        Region { item: trigger }
        Region { item: drawer; intersection: Intersection.Combine }
    }

    Item {
        id: trigger
        width: 5
        height: 146
        x: panel.width - width
        y: (panel.height - height) / 2
        HoverHandler {
            onHoveredChanged: {
                if (hovered && !panel.opened && !ShellState.asking && !ShellState.keys)
                    openDelay.restart();
                else if (!hovered)
                    openDelay.stop();
            }
        }
    }

    Timer {
        id: openDelay
        interval: 150
        onTriggered: {
            panel.opened = true;
            closeDelay.restart();
        }
    }
    Timer {
        id: closeDelay
        interval: 340
        onTriggered: if (!hover.hovered && !volume.pressed && !light.pressed) panel.dismiss()
    }
    Timer {
        running: panel.opened
        triggeredOnStart: true
        repeat: true
        interval: 800
        onTriggered: if (!brightnessWriter.running && panel.pendingBrightness < 0 && !light.pressed)
            brightnessReader.running = true
    }
    Timer {
        id: writeDelay
        interval: 65
        onTriggered: panel.flushBrightness()
    }

    Process {
        id: brightnessReader
        command: ["brightnessctl", "-m", "-c", "backlight", "-l"]
        stdout: StdioCollector {
            onStreamFinished: panel.readBrightness(text)
        }
        onExited: function(code, status) {
            if (code !== 0 && !brightnessWriter.running)
                panel.backlight = "";
        }
    }
    Process {
        id: brightnessWriter
        onExited: function(code, status) {
            panel.brightnessError = code !== 0;
            if (panel.pendingBrightness >= 0)
                writeDelay.restart();
            else if (panel.opened)
                brightnessReader.running = true;
        }
    }

    component ControlRail: Basic.Slider {
        id: rail
        required property string symbol
        required property string label
        property string stateText: ""
        orientation: Qt.Vertical
        to: 100
        stepSize: 1
        live: true
        padding: 0
        width: 32
        height: 168
        Accessible.name: label
        Accessible.description: stateText

        background: Rectangle {
            id: track
            anchors.fill: parent
            color: Theme.faint
            radius: width / 2

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: rail.enabled ? Math.max(29, track.height * rail.position) : 0
                radius: width / 2
                color: Theme.fg
            }

            Canvas {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 7 }
                width: 15
                height: 15
                readonly property color ink: rail.enabled ? Theme.bg : Theme.dim
                readonly property string icon: rail.symbol
                onInkChanged: requestPaint()
                onIconChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = ink;
                    ctx.lineWidth = 1.2;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.beginPath();
                    if (icon === "sun") {
                        ctx.arc(7.5, 7.5, 2.7, 0, Math.PI * 2);
                        for (let i = 0; i < 8; i++) {
                            const angle = i * Math.PI / 4;
                            ctx.moveTo(7.5 + 4.6 * Math.cos(angle), 7.5 + 4.6 * Math.sin(angle));
                            ctx.lineTo(7.5 + 6.4 * Math.cos(angle), 7.5 + 6.4 * Math.sin(angle));
                        }
                    } else {
                        ctx.moveTo(1.5, 5.8);
                        ctx.lineTo(4.2, 5.8);
                        ctx.lineTo(7.3, 3.3);
                        ctx.lineTo(7.3, 11.7);
                        ctx.lineTo(4.2, 9.2);
                        ctx.lineTo(1.5, 9.2);
                        ctx.closePath();
                        if (icon === "muted") {
                            ctx.moveTo(9.7, 5.7);
                            ctx.lineTo(13.1, 9.2);
                            ctx.moveTo(9.7, 9.2);
                            ctx.lineTo(13.1, 5.7);
                        } else {
                            ctx.moveTo(9.5, 5.5);
                            ctx.quadraticCurveTo(11.4, 7.5, 9.5, 9.5);
                            ctx.moveTo(11.1, 3.7);
                            ctx.quadraticCurveTo(14.4, 7.5, 11.1, 11.3);
                        }
                    }
                    ctx.stroke();
                }
            }
        }

        handle: Item {
            width: rail.width
            height: 29
            y: rail.topPadding + (rail.availableHeight - height) * (1 - rail.position)
        }
    }

    Rectangle {
        id: drawer
        width: 91
        height: 194
        x: panel.opened ? panel.width - width : panel.width
        y: (panel.height - height) / 2
        visible: x < panel.width
        radius: 17
        topRightRadius: 0
        bottomRightRadius: 0
        color: Theme.bg
        border.color: Theme.faint
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        HoverHandler {
            id: hover
            onHoveredChanged: hovered ? closeDelay.stop() : panel.maybeClose()
        }

        Row {
            anchors.centerIn: parent
            spacing: 7

            ControlRail {
                id: volume
                label: "Volume"
                symbol: Sound.muted ? "muted" : "volume"
                stateText: !Sound.available ? "Saída de áudio indisponível" : Sound.muted ? "Silenciado" : Math.round(Sound.volume * 100) + "%"
                enabled: Sound.available
                value: Sound.muted ? 0 : Math.max(0, Math.min(100, Sound.volume * 100))
                onMoved: {
                    Sound.setVolume(value / 100);
                    if (value > 0 && Sound.muted)
                        Sound.setMuted(false);
                }
                onPressedChanged: if (!pressed) panel.maybeClose()
            }

            ControlRail {
                id: light
                label: "Brilho da tela"
                symbol: "sun"
                stateText: panel.brightnessError ? "Falha ao alterar o brilho" : enabled ? panel.brightness + "%" : "Controle de brilho indisponível"
                enabled: panel.backlight !== ""
                from: 1
                value: Math.max(1, panel.brightness)
                onMoved: panel.setBrightness(value)
                onPressedChanged: if (!pressed) panel.maybeClose()
            }
        }
    }
}
