pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io

G14Panel {
    id: panel
    signal switchToBattery()
    title: output ? (output.name.startsWith("eDP") ? "Built-in display" : output.name) : "Display"
    subtitle: {
        if (readFailed)
            return "Could not query Hyprland";
        if (!readable)
            return "Detecting displays…";
        if (!output)
            return "No displays detected";
        return output.active ? output.mode.replace("@", " · ") + " Hz" : "Display inactive";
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
    readonly property bool logicalModeActive: !!output?.logicalMode && selectedMode === output.logicalMode
    readonly property var resolutions: [...new Set(modes.map(mode => mode.split("@")[0]))]
    readonly property var refreshRates: modes.filter(mode => mode.split("@")[0] === selectedMode.split("@")[0])
    readonly property var activeOutputs: outputs.filter(item => item.active)
    readonly property var referenceOutputs: activeOutputs.filter(item => item.name !== output?.name)
    property string referenceName: ""
    readonly property var referenceOutput: referenceOutputs.find(item => item.name === referenceName) ?? referenceOutputs[0]
    readonly property bool canBrightness: !!output?.name.startsWith("eDP") && brightness !== null

    function nextOutput(offset): void {
        const index = outputs.findIndex(item => item.name === output?.name);
        outputName = outputs[(index + offset + outputs.length) % outputs.length].name;
    }
    readonly property bool canPreview: readable && !pending && !preview.running
    readonly property bool editing: canPreview && !!output?.active

    function logicalWidth(item): real {
        return (item.transform % 2 ? item.height : item.width) / item.scale;
    }

    function logicalHeight(item): real {
        return (item.transform % 2 ? item.width : item.height) / item.scale;
    }

    function moveOutput(item, x, y): void {
        x = Math.round(x);
        y = Math.round(y);
        if (!canPreview || !item.active || (x === item.x && y === item.y))
            return;
        outputName = item.name;
        message = "";
        preview.exec(["python3", helper, "test", item.name, item.mode, String(item.scale),
                      String(item.transform), String(x), String(y)]);
    }

    function placeOutput(direction): void {
        const reference = referenceOutput;
        if (!editing || !reference)
            return;
        let x = reference.x;
        let y = reference.y;
        switch (direction) {
        case "left": x -= logicalWidth(output); break;
        case "right": x += logicalWidth(reference); break;
        case "above": y -= logicalHeight(output); break;
        case "below": y += logicalHeight(reference); break;
        }
        moveOutput(output, x, y);
    }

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
        const mode = sameRefresh ?? candidates[0];
        if (mode === output.logicalMode) {
            beginPreview(mode, 1);
            return;
        }
        const dimensions = resolution.split("x").map(Number);
        const scale = dimensions.every(dimension => dimension % output.scale === 0) ? output.scale : 1;
        beginPreview(mode, scale);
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
                panel.message = "Could not start the display preview.";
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
                panel.message = "Could not apply the setting.";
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
            Accessible.name: "Previous display"
            onClicked: panel.nextOutput(-1)
        },
        G14Panel.Action {
            anchors.verticalCenter: parent.verticalCenter
            visible: panel.outputs.length > 1
            enabled: !panel.pending && !preview.running
            pill: true
            text: "›"
            Accessible.name: "Next display"
            onClicked: panel.nextOutput(1)
        }
    ]

    body: [
        G14Panel.Divider { visible: panel.pending !== null },
        G14Panel.Reading {
            visible: panel.pending !== null
            text: panel.pending ? "Keep changes on " + panel.pending.name + "? Reverting in " + panel.pending.seconds + " s." : ""
        },
        Row {
            visible: panel.pending !== null
            spacing: 5
            G14Panel.Action {
                pill: true
                accent: true
                enabled: !change.running
                text: "Keep changes"
                onClicked: panel.respond("keep")
            }
            G14Panel.Action {
                pill: true
                enabled: !change.running
                text: "Revert (Esc)"
                onClicked: panel.respond("revert")
            }
        },
        G14Panel.Section { visible: panel.canBrightness; text: "Brightness" },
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
        G14Panel.Section { visible: panel.output?.active ?? false; text: "Scale" },
        Flow {
            width: parent.width
            visible: panel.output?.active ?? false
            spacing: 5
            Repeater {
                model: {
                    if (!panel.selectedMode)
                        return [];
                    if (panel.logicalModeActive)
                        return [1];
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
        G14Panel.Section { visible: panel.resolutions.length > 0; text: "Resolution" },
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
                    text: modelData.replace("x", "×") + (panel.output?.logicalMode?.startsWith(modelData + "@") ? " stretched" : "")
                    onClicked: panel.chooseResolution(modelData)
                }
            }
        },
        G14Panel.Section { visible: panel.refreshRates.length > 0; text: "Refresh rate" },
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
                    text: Number(modelData.split("@")[1]).toLocaleString(Qt.locale("en_GB"), "f", 2).replace(/[,\.]00$/, "") + " Hz"
                    onClicked: {
                        if (!checked)
                            panel.beginPreview(modelData, panel.output.scale);
                    }
                }
            }
        },
        G14Panel.Divider { visible: panel.output?.active ?? false },
        G14Panel.Section { visible: panel.output?.active ?? false; text: "Arrangement" },
        Item {
            id: map
            visible: panel.activeOutputs.length > 0
            width: parent.width
            height: 82
            readonly property real leftEdge: Math.min(0, ...panel.activeOutputs.map(item => item.x))
            readonly property real topEdge: Math.min(0, ...panel.activeOutputs.map(item => item.y))
            readonly property real rightEdge: Math.max(1, ...panel.activeOutputs.map(item => item.x + panel.logicalWidth(item)))
            readonly property real bottomEdge: Math.max(1, ...panel.activeOutputs.map(item => item.y + panel.logicalHeight(item)))
            readonly property real ratio: Math.min((width - 16) / (rightEdge - leftEdge), (height - 10) / (bottomEdge - topEdge))
            Repeater {
                model: panel.activeOutputs
                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    x: (modelData.x - map.leftEdge) * map.ratio + 8 + (drag.active ? drag.activeTranslation.x : 0)
                    y: (modelData.y - map.topEdge) * map.ratio + 5 + (drag.active ? drag.activeTranslation.y : 0)
                    width: Math.max(24, panel.logicalWidth(modelData) * map.ratio - 2)
                    height: Math.max(18, panel.logicalHeight(modelData) * map.ratio - 2)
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
                        enabled: panel.canPreview && panel.activeOutputs.length > 1
                        grabPermissions: PointerHandler.CanTakeOverFromItems
                        onGrabChanged: (transition, point) => {
                            if (transition !== PointerDevice.UngrabExclusive)
                                return;
                            panel.moveOutput(tile.modelData,
                                tile.modelData.x + activeTranslation.x / map.ratio,
                                tile.modelData.y + activeTranslation.y / map.ratio);
                        }
                    }
                }
            }
        },
        G14Panel.Reading {
            visible: panel.activeOutputs.length > 1
            text: "Drag a display or select it to position it relative to " + (panel.referenceOutput?.name ?? "") + "."
            font.pixelSize: 10
        },
        Flow {
            visible: panel.referenceOutputs.length > 1
            width: parent.width
            spacing: 5
            Repeater {
                model: panel.referenceOutputs
                delegate: G14Panel.Action {
                    required property var modelData
                    pill: true
                    text: modelData.name
                    checked: panel.referenceOutput?.name === modelData.name
                    enabled: panel.editing
                    onClicked: panel.referenceName = modelData.name
                }
            }
        },
        Flow {
            visible: panel.activeOutputs.length > 1
            width: parent.width
            spacing: 5
            Repeater {
                model: [
                    { label: "Left", direction: "left" },
                    { label: "Right", direction: "right" },
                    { label: "Above", direction: "above" },
                    { label: "Below", direction: "below" }
                ]
                delegate: G14Panel.Action {
                    required property var modelData
                    pill: true
                    text: modelData.label
                    enabled: panel.editing
                    onClicked: panel.placeOutput(modelData.direction)
                }
            }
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
                    enabled: panel.editing && !panel.logicalModeActive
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
