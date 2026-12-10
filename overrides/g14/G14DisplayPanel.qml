pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io

G14Panel {
    id: panel
    signal switchToBattery()
    title: output ? (output.name.startsWith("eDP") ? "Tela integrada" : output.name) : "Tela"
    subtitle: {
        if (readFailed)
            return "Não foi possível consultar o Hyprland";
        if (!readable)
            return "Lendo telas…";
        if (!output)
            return "Nenhuma tela detectada";
        return output.active ? output.mode.replace("@", " · ") + " Hz" : "Tela inativa";
    }
    glyph: output?.name.startsWith("eDP") ? "󰌢" : "󰍹"
    switchLabel: "←  BATERIA"
    onSwitchRequested: switchToBattery()
    readonly property string helper: Quickshell.shellDir + "/g14/g14-display.py"
    property var outputs: []
    property var pending: null
    property var brightness: null
    property string outputName: ""
    property string message: ""
    property bool readable: false
    property bool readFailed: false
    readonly property var output: outputs.find(item => item.name === outputName) ?? outputs[0] ?? null
    readonly property var modes: {
        if (!output?.active)
            return [];
        const reported = output.modes;
        const current = output.mode;
        const parts = current.split("@");
        const found = reported.find(mode => {
            const candidate = mode.split("@");
            return candidate[0] === parts[0] && Math.abs(Number(candidate[1]) - Number(parts[1])) < 0.02;
        });
        return found ? reported : [current].concat(reported);
    }
    readonly property string selectedMode: output?.mode ?? ""
    readonly property var resolutions: [...new Set(modes.map(mode => mode.split("@")[0]))]
    readonly property var refreshRates: modes.filter(mode => mode.split("@")[0] === selectedMode.split("@")[0])
    readonly property var activeOutputs: outputs.filter(item => item.active)
    readonly property bool canBrightness: !!output?.name.startsWith("eDP") && brightness !== null

    function nextOutput(offset): void {
        const index = outputs.indexOf(output);
        outputName = outputs[(index + offset + outputs.length) % outputs.length].name;
    }
    readonly property bool editing: readable && output?.active && !pending && !preview.running

    function refresh(): void {
        if (!readState.running)
            readState.exec(["python3", helper, "snapshot"]);
    }

    function beginPreview(mode, scale, geometry = []): void {
        if (!editing)
            return;
        message = "";
        preview.exec(["python3", helper, "test", output.name, mode, String(scale)].concat(geometry.map(String)));
    }

    function respond(action): void {
        if (pending && !change.running)
            change.exec(["python3", helper, action, pending.token]);
    }

    function matchesCurrentMode(mode): bool {
        const parts = mode.split("@");
        const current = selectedMode.split("@");
        return parts[0] === current[0] && Math.abs(Number(parts[1]) - Number(current[1])) < 0.02;
    }

    function chooseResolution(resolution): void {
        if (resolution === selectedMode.split("@")[0])
            return;
        const candidates = modes.filter(mode => mode.startsWith(resolution + "@"));
        const sameRefresh = candidates.find(mode => mode.split("@")[1] === selectedMode.split("@")[1]);
        const dimensions = resolution.split("x").map(Number);
        const scale = dimensions.every(dimension => dimension % output.scale === 0) ? output.scale : 1;
        beginPreview(sameRefresh ?? candidates[0], scale);
    }

    onPendingChanged: {
        if (pending && !lastPreviewToken)
            scrollToTop();
        lastPreviewToken = pending?.token ?? "";
    }
    property string lastPreviewToken: ""

    onVisibleChanged: {
        if (visible) {
            outputName = bar.screen?.name ?? "";
            refresh();
        } else if (pending) {
            respond("revert");
        }
    }

    Timer {
        running: panel.visible
        repeat: true
        interval: 750
        onTriggered: panel.refresh()
    }

    Timer {
        id: brightnessDelay
        interval: 150
        onTriggered: {
            if (change.running) {
                restart();
            } else if (panel.visible && !panel.pending) {
                change.exec(["python3", panel.helper, "brightness", String(Math.round(brightnessSlider.value))]);
            }
        }
    }

    Process {
        id: readState
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (JSON.stringify(panel.outputs) !== JSON.stringify(data.outputs))
                        panel.outputs = data.outputs;
                    panel.pending = data.preview;
                    panel.brightness = data.brightness;
                    if (data.error)
                        panel.message = data.error;
                    panel.readable = true;
                    panel.readFailed = false;
                } catch (error) {
                    panel.readable = false;
                    panel.readFailed = true;
                }
            }
        }
        onExited: code => {
            if (code !== 0) {
                panel.readable = false;
                panel.readFailed = true;
            }
        }
    }

    Process {
        id: preview
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    panel.message = text.trim();
            }
        }
        onExited: code => {
            if (code !== 0 && !panel.message)
                panel.message = "Não foi possível iniciar a prévia de tela.";
            panel.refresh();
        }
    }

    Process {
        id: change
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    panel.message = text.trim();
            }
        }
        onExited: code => {
            if (code !== 0 && !panel.message)
                panel.message = "Não foi possível aplicar o ajuste.";
            panel.refresh();
        }
    }

    heroAction: [
        G14Panel.Action {
            anchors.verticalCenter: parent.verticalCenter
            visible: panel.outputs.length > 1
            enabled: !panel.pending && !preview.running
            pill: true
            text: "‹"
            Accessible.name: "Tela anterior"
            onClicked: panel.nextOutput(-1)
        },
        G14Panel.Action {
            anchors.verticalCenter: parent.verticalCenter
            visible: panel.outputs.length > 1
            enabled: !panel.pending && !preview.running
            pill: true
            text: "›"
            Accessible.name: "Próxima tela"
            onClicked: panel.nextOutput(1)
        }
    ]

    body: [
        G14Panel.Divider { visible: panel.pending !== null },
        G14Panel.Reading {
            visible: panel.pending !== null
            text: panel.pending ? "Manter ajuste em " + panel.pending.name + "? Reversão em " + panel.pending.seconds + " s." : ""
        },
        Row {
            visible: panel.pending !== null
            spacing: 5
            G14Panel.Action {
                pill: true
                accent: true
                enabled: !change.running
                text: "Manter ajuste"
                onClicked: panel.respond("keep")
            }
            G14Panel.Action {
                pill: true
                enabled: !change.running
                text: "Reverter"
                onClicked: panel.respond("revert")
            }
        },
        G14Panel.Section { visible: panel.canBrightness; text: "Brilho" },
        Row {
            width: parent.width
            spacing: 8
            visible: panel.canBrightness
            Controls.Slider {
                id: brightnessSlider
                width: parent.width - 54
                enabled: !panel.pending && !change.running
                from: 5
                to: 100
                stepSize: 1
                value: panel.brightness ?? 5
                onMoved: brightnessDelay.restart()
                onPressedChanged: {
                    if (!pressed && Math.round(value) !== panel.brightness)
                        brightnessDelay.restart();
                }
                background: Rectangle {
                    x: brightnessSlider.leftPadding
                    y: brightnessSlider.height / 2 - 2
                    width: brightnessSlider.availableWidth
                    height: 4
                    radius: 2
                    color: panel.panelBorder
                    Rectangle {
                        height: parent.height
                        width: parent.width * brightnessSlider.visualPosition
                        radius: 2
                        color: panel.panelAccent
                    }
                }
                handle: Rectangle {
                    x: brightnessSlider.leftPadding + brightnessSlider.visualPosition * (brightnessSlider.availableWidth - width)
                    y: (brightnessSlider.height - height) / 2
                    implicitWidth: 12
                    implicitHeight: 12
                    radius: 6
                    color: panel.panelForeground
                }
            }
            G14Panel.Reading {
                width: 46
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                text: (brightnessSlider.pressed ? Math.round(brightnessSlider.value) : (panel.brightness ?? 0)) + "%"
            }
        },
        G14Panel.Divider { visible: panel.output?.active ?? false },
        G14Panel.Section { visible: panel.output?.active ?? false; text: "Escala" },
        Flow {
            width: parent.width
            visible: panel.output?.active ?? false
            spacing: 5
            Repeater {
                model: {
                    if (!panel.selectedMode)
                        return [];
                    const dimensions = panel.selectedMode.split("@")[0].split("x").map(Number);
                    const active = panel.output.scale;
                    const options = [1, 1.25, 1.5, 1.75, 2, 2.5, 3].filter(
                        scale => dimensions.every(dimension => dimension % scale === 0));
                    if (!options.includes(active))
                        options.push(active);
                    return options.sort((a, b) => a - b);
                }
                delegate: G14Panel.Action {
                    required property real modelData
                    pill: true
                    checked: panel.output?.scale === modelData
                    enabled: panel.editing
                    text: Math.round(modelData * 100) + "%"
                    onClicked: {
                        if (!checked)
                            panel.beginPreview(panel.selectedMode, modelData);
                    }
                }
            }
        },
        G14Panel.Section { visible: panel.resolutions.length > 0; text: "Resolução" },
        Flow {
            width: parent.width
            spacing: 5
            Repeater {
                model: panel.resolutions
                delegate: G14Panel.Action {
                    required property string modelData
                    pill: true
                    checked: panel.selectedMode.startsWith(modelData + "@")
                    enabled: panel.editing
                    text: modelData.replace("x", "×")
                    onClicked: panel.chooseResolution(modelData)
                }
            }
        },
        G14Panel.Section { visible: panel.refreshRates.length > 0; text: "Taxa de atualização" },
        Flow {
            width: parent.width
            spacing: 5
            Repeater {
                model: panel.refreshRates
                delegate: G14Panel.Action {
                    required property string modelData
                    pill: true
                    checked: panel.matchesCurrentMode(modelData)
                    enabled: panel.editing
                    text: Number(modelData.split("@")[1]).toLocaleString(Qt.locale(), "f", 2).replace(/[,\.]00$/, "") + " Hz"
                    onClicked: {
                        if (!checked)
                            panel.beginPreview(modelData, panel.output.scale);
                    }
                }
            }
        },
        G14Panel.Divider { visible: panel.output?.active ?? false },
        G14Panel.Section { visible: panel.output?.active ?? false; text: "Disposição" },
        Item {
            id: map
            visible: panel.activeOutputs.length > 0
            width: parent.width
            height: 82
            readonly property real leftEdge: Math.min(0, ...panel.activeOutputs.map(item => item.x))
            readonly property real topEdge: Math.min(0, ...panel.activeOutputs.map(item => item.y))
            readonly property real rightEdge: Math.max(1, ...panel.activeOutputs.map(item => item.x + item.width / item.scale))
            readonly property real bottomEdge: Math.max(1, ...panel.activeOutputs.map(item => item.y + item.height / item.scale))
            readonly property real ratio: Math.min((width - 16) / (rightEdge - leftEdge), (height - 10) / (bottomEdge - topEdge))
            Repeater {
                model: panel.activeOutputs
                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    x: (modelData.x - map.leftEdge) * map.ratio + 8 + (drag.active ? drag.translation.x : 0)
                    y: (modelData.y - map.topEdge) * map.ratio + 5 + (drag.active ? drag.translation.y : 0)
                    width: Math.max(24, modelData.width / modelData.scale * map.ratio - 2)
                    height: Math.max(18, modelData.height / modelData.scale * map.ratio - 2)
                    color: panel.panelSurface
                    border.color: panel.output?.name === modelData.name ? panel.panelAccent : panel.panelBorder
                    G14Panel.Reading {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.name
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                        font.pixelSize: 10
                    }
                    TapHandler { onTapped: panel.outputName = tile.modelData.name }
                    DragHandler {
                        id: drag
                        target: null
                        enabled: panel.editing && panel.activeOutputs.length > 1 && panel.output?.name === tile.modelData.name
                        onActiveChanged: {
                            if (!active && Math.abs(translation.x) + Math.abs(translation.y) > 4) {
                                const x = tile.modelData.x + Math.round(translation.x / map.ratio);
                                const y = tile.modelData.y + Math.round(translation.y / map.ratio);
                                panel.beginPreview(panel.selectedMode, panel.output.scale, [panel.output.transform, x, y]);
                            }
                        }
                    }
                }
            }
        },
        G14Panel.Reading {
            visible: panel.activeOutputs.length > 1
            text: "Selecione uma tela e arraste para reposicionar."
            font.pixelSize: 10
        },
        Flow {
            visible: panel.output?.active ?? false
            width: parent.width
            spacing: 5
            Repeater {
                model: ["0°", "90°", "180°", "270°"]
                delegate: G14Panel.Action {
                    required property int index
                    required property string modelData
                    pill: true
                    checked: panel.output?.transform === index
                    enabled: panel.editing
                    text: modelData
                    onClicked: {
                        if (!checked)
                            panel.beginPreview(panel.selectedMode, panel.output.scale, [index]);
                    }
                }
            }
        },
        G14Panel.Reading { visible: panel.message.length > 0; color: panel.panelAccent; text: panel.message }
    ]
}
