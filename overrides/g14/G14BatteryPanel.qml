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
                model: Machine.history
                delegate: Item {
                    required property real modelData
                    width: Math.max(1, (parent.width - 46) / 24)
                    height: 34
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(2, Math.round(parent.height * modelData))
                        color: panel.panelAccent
                    }
                }
            }
        },
        G14Panel.Reading { text: "Amostras da sessão · 1 min"; font.pixelSize: 10 },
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
