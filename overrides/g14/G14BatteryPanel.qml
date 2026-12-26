pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../platform"

G14Panel {
    id: panel
    signal switchToDisplay()
    title: "Bateria"
    subtitle: Machine.battery?.detail ?? "Bateria indisponível"
    glyph: Machine.battery?.charging ? "󰂄" : "󰁹"
    readout: Machine.battery?.percent ?? "—"
    switchLabel: "TELA  →"
    onSwitchRequested: switchToDisplay()
    property string message: ""
    property var history: []
    property string hourDetail: ""

    function loadHistory(output: string): void {
        const now = new Date();
        now.setMinutes(0, 0, 0);
        const start = now.getTime() / 1000 - 23 * 3600;
        const hours = Array.from({length: 24}, (_, index) => ({
            time: (start + index * 3600) * 1000, level: null, gained: 0, used: 0, charging: false
        }));
        const samples = JSON.parse(output).data[0].slice().sort((a, b) => a[0] - b[0]);
        let previous = null;
        for (const sample of samples) {
            const [timestamp, level, state] = sample;
            if (!state || level < 0 || level > 100) {
                previous = null;
                continue;
            }
            const hour = hours[Math.floor((timestamp - start) / 3600)];
            if (hour) {
                hour.level = level;
                hour.charging = hour.charging || state === 1;
                if (previous && timestamp - previous[0] <= 900) {
                    hour.gained += Math.max(0, level - previous[1]);
                    hour.used += Math.max(0, previous[1] - level);
                }
            }
            previous = sample;
        }
        history = hours;
    }

    Process {
        id: historyQuery
        command: ["busctl", "--json=short", "call", "org.freedesktop.UPower",
                  "/org/freedesktop/UPower/devices/battery_BAT1", "org.freedesktop.UPower.Device",
                  "GetHistory", "suu", "charge", "86400", "2880"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { panel.loadHistory(text); }
                catch (error) { panel.history = []; }
            }
        }
    }
    Timer {
        interval: 60000
        running: panel.visible
        repeat: true
        onTriggered: historyQuery.running = true
    }
    readonly property int limit: Number(chargeLimit.text().trim())
    readonly property bool canLimit: limit >= 20 && limit <= 100
    readonly property double timeLeft: Machine.battery?.spending ? Machine.cell.timeToEmpty : Machine.cell.timeToFull

    function duration(seconds): string {
        if (!seconds || seconds < 0)
            return "—";
        const minutes = Math.ceil(seconds / 60);
        return minutes < 60 ? minutes + " min" : Math.floor(minutes / 60) + " h " + minutes % 60 + " min";
    }

    onVisibleChanged: {
        if (visible) {
            Machine.refreshProfile();
            chargeLimit.reload();
            historyQuery.running = true;
        } else {
            message = "";
        }
    }

    FileView {
        id: chargeLimit
        path: "/sys/class/power_supply/BAT1/charge_control_end_threshold"
        watchChanges: true
        printErrors: false
    }

    Process {
        id: setBattery
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    panel.message = text.trim();
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && !panel.message)
                panel.message = "O asusd recusou o ajuste.";
            Machine.refreshProfile();
            chargeLimit.reload();
        }
    }

    body: [
        Rectangle {
            width: parent.width
            height: 5
            color: panel.panelSurfaceAlt
            radius: 2
            Rectangle {
                width: parent.width * (Machine.battery ? Machine.cell.percentage : 0)
                height: parent.height
                radius: 2
                color: panel.panelAccent
            }
        },
        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 16
            G14Panel.Metric {
                width: (parent.width - 16) / 2
                label: "Capacidade"
                value: Machine.cell.energyCapacity > 0 ? Machine.cell.energyCapacity.toFixed(1) + " Wh" : "—"
            }
            G14Panel.Metric {
                width: (parent.width - 16) / 2
                label: "Saúde"
                value: Machine.cell.healthSupported ? Math.round(Machine.cell.healthPercentage * 100) + "%" : "—"
            }
            G14Panel.Metric {
                width: (parent.width - 16) / 2
                label: Machine.battery?.spending ? "Restante" : "Até carga"
                value: panel.duration(panel.timeLeft)
            }
            G14Panel.Metric {
                width: (parent.width - 16) / 2
                label: "Potência"
                value: Machine.cell.changeRate > 0 ? Machine.cell.changeRate.toFixed(1) + " W" : "—"
            }
        },
        G14Panel.Divider {},
        G14Panel.Section { text: "Histórico de carga" },
        Row {
            width: parent.width
            height: 38
            spacing: 2
            Repeater {
                model: panel.history
                delegate: Item {
                    id: hour
                    required property var modelData
                    width: Math.max(1, (parent.width - 46) / 24)
                    height: 38
                    Rectangle {
                        y: 34 - height
                        width: parent.width
                        height: hour.modelData.level === null ? 1 : Math.max(2, Math.round(33 * hour.modelData.level / 100))
                        color: hour.modelData.level === null ? panel.panelSurfaceAlt : panel.panelAccent
                    }
                    Rectangle {
                        y: 36
                        width: parent.width
                        height: 2
                        visible: hour.modelData.charging
                        color: panel.panelAccent
                    }
                    HoverHandler {
                        onHoveredChanged: {
                            const data = hour.modelData;
                            const start = Qt.formatTime(new Date(data.time), "HH:mm");
                            const end = Qt.formatTime(new Date(data.time + 3600000), "HH:mm");
                            panel.hourDetail = !hovered ? "" : start + " - " + end
                                + (data.level === null ? " · Sem amostras"
                                    : " · " + Math.round(data.level) + "% · +" + data.gained.toFixed(1)
                                        + " / −" + data.used.toFixed(1) + " p.p.");
                        }
                    }
                }
            }
        },
        G14Panel.Reading {
            text: panel.hourDetail || (panel.history.some(hour => hour.level !== null)
                ? "Últimas 24 h · traço inferior indica carga"
                : "Sem histórico de carga disponível")
            font.pixelSize: 10
        },
        G14Panel.Divider { visible: panel.canLimit },
        G14Panel.Section { visible: panel.canLimit; text: "Limite de carga" },
        Row {
            visible: panel.canLimit
            spacing: 5
            Repeater {
                model: [60, 80, 100]
                delegate: G14Panel.Action {
                    required property int modelData
                    pill: true
                    text: modelData + "%"
                    checked: panel.limit === modelData
                    enabled: !setBattery.running
                    onClicked: {
                        if (!checked)
                            setBattery.exec(["asusctl", "battery", "limit", String(modelData)]);
                    }
                }
            }
            G14Panel.Action {
                visible: panel.limit < 100
                pill: true
                text: "Carga única"
                enabled: !setBattery.running
                onClicked: setBattery.exec(["asusctl", "battery", "oneshot"])
            }
        },
        G14Panel.Divider {},
        G14Panel.Section { text: "Perfil de energia" },
        Flow {
            width: parent.width
            spacing: 5
            Repeater {
                model: Machine.profiles
                delegate: G14Panel.Action {
                    required property string modelData
                    pill: true
                    checked: Machine.activeProfile === modelData
                    enabled: !setBattery.running
                    text: Machine.profileLabel(modelData)
                    onClicked: {
                        if (!checked)
                            setBattery.exec(["asusctl", "profile", "set", modelData]);
                    }
                }
            }
        },
        G14Panel.Reading { visible: panel.message.length > 0; color: panel.panelAccent; text: panel.message }
    ]
}
