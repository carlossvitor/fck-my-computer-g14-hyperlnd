pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Networking
import Quickshell.Io

G14Panel {
    id: panel
    title: joined?.name || (wired ? "Ethernet" : "Wi-Fi")
    subtitle: status
    glyph: wired && !joined ? "󰈀" : joined ? "󰤨" : "󰤮"
    readonly property string helper: Quickshell.shellDir + "/g14/g14-network.py"
    readonly property var wired: Networking.devices.values.find(device => device.type === DeviceType.Wired && device.connected) ?? null
    readonly property string iface: (joined ? wifi?.name : wired?.name) ?? ""
    property var info: ({})
    property real sampledAt: 0
    property real download: 0
    property real upload: 0
    property bool showDns: false
    property var forgetNetwork: null

    function readStats(): void {
        if (visible && iface && !networkStats.running)
            networkStats.exec(["python3", helper, "stats", iface]);
    }

    function speed(value): string {
        return value >= 1048576 ? (value / 1048576).toFixed(1) + " MiB/s" : (value / 1024).toFixed(1) + " KiB/s";
    }

    onIfaceChanged: {
        info = ({});
        sampledAt = 0;
        readStats();
    }

    Process {
        id: networkStats
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const stats = JSON.parse(text);
                    const now = Date.now();
                    const seconds = panel.sampledAt ? (now - panel.sampledAt) / 1000 : 0;
                    panel.download = seconds > 0 ? Math.max(0, stats.rx - panel.info.rx) / seconds : 0;
                    panel.upload = seconds > 0 ? Math.max(0, stats.tx - panel.info.tx) / seconds : 0;
                    panel.info = stats;
                    panel.sampledAt = now;
                } catch (error) {
                    panel.info = ({});
                    panel.sampledAt = 0;
                }
            }
        }
    }

    Process {
        id: dnsAction
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    panel.message = text.trim();
            }
        }
        onExited: code => {
            if (code !== 0 && !panel.message)
                panel.message = "O NetworkManager recusou a alteração de DNS.";
            panel.readStats();
        }
    }

    Timer {
        interval: 1500
        running: panel.visible && !!panel.iface
        repeat: true
        triggeredOnStart: true
        onTriggered: panel.readStats()
    }
    readonly property bool available: Networking.backend === NetworkBackendType.NetworkManager
    readonly property var wifi: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property var networks: wifi?.networks.values ?? []
    readonly property var joined: networks.find(network => network.connected) ?? null
    readonly property bool canScan: available && wifi !== null && Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property string status: {
        if (!available)
            return "NetworkManager indisponível";
        if (wired && !joined)
            return "Cabo conectado";
        if (!Networking.wifiHardwareEnabled)
            return "Wi-Fi bloqueado";
        if (!Networking.wifiEnabled)
            return "Wi-Fi desligado";
        if (!wifi)
            return "Adaptador Wi-Fi indisponível";
        return joined ? joined.name + " · " + Math.round(joined.signalStrength * 100) + "%" : "Wi-Fi sem conexão";
    }
    property var requestedNetwork: null
    property bool enteringPassword: false
    property string message: ""

    function clearRequest(): void {
        timeout.stop();
        requestedNetwork = null;
        enteringPassword = false;
        message = "";
        password.clear();
    }

    function usesPassword(network): bool {
        return network?.security === WifiSecurityType.WpaPsk
            || network?.security === WifiSecurityType.Wpa2Psk
            || network?.security === WifiSecurityType.Sae;
    }

    function askPassword(): void {
        enteringPassword = true;
        password.forceActiveFocus();
    }

    function connectNetwork(network): void {
        clearRequest();
        requestedNetwork = network;
        if (network.known || network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe) {
            message = "Conectando…";
            timeout.restart();
            network.connect();
        } else if (usesPassword(network)) {
            askPassword();
        } else {
            message = "Configure esta rede no editor do NetworkManager.";
            requestedNetwork = null;
        }
    }

    function submitPassword(): void {
        if (!requestedNetwork || !password.text.length)
            return;
        const secret = password.text;
        password.clear();
        enteringPassword = false;
        message = "Conectando…";
        timeout.restart();
        requestedNetwork.connectWithPsk(secret);
    }

    onVisibleChanged: {
        if (!visible) {
            clearRequest();
            showDns = false;
            forgetNetwork = null;
            sampledAt = 0;
        }
    }
    onCanScanChanged: {
        if (!canScan)
            clearRequest();
    }

    Binding {
        target: panel.wifi
        property: "scannerEnabled"
        when: panel.wifi !== null
        value: panel.visible && panel.canScan
    }

    Connections {
        target: panel.requestedNetwork
        function onConnectedChanged() {
            if (panel.requestedNetwork?.connected)
                panel.clearRequest();
        }
        function onConnectionFailed(reason) {
            timeout.stop();
            if (reason === ConnectionFailReason.NoSecrets && panel.usesPassword(panel.requestedNetwork)) {
                panel.message = "A senha é necessária ou foi recusada.";
                panel.askPassword();
            } else {
                panel.clearRequest();
                panel.message = "Não foi possível conectar ao Wi-Fi.";
            }
        }
    }

    Timer {
        id: timeout
        interval: 45000
        onTriggered: {
            panel.clearRequest();
            panel.message = "Tempo limite de conexão atingido.";
        }
    }

    heroAction: [
        G14Panel.Action {
            anchors.verticalCenter: parent.verticalCenter
            pill: true
            visible: panel.available && panel.wifi !== null
            enabled: Networking.wifiHardwareEnabled
            checked: Networking.wifiEnabled
            text: Networking.wifiEnabled ? "󰤨" : "󰤮"
            Accessible.name: Networking.wifiEnabled ? "Desligar Wi-Fi" : "Ligar Wi-Fi"
            Controls.ToolTip.visible: hovered
            Controls.ToolTip.text: Accessible.name
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        }
    ]

    body: [
        Grid {
            visible: !!panel.iface
            width: parent.width
            columns: 2
            columnSpacing: 14
            G14Panel.Metric {
                width: (parent.width - 14) / 2
                label: "Recebendo"
                value: panel.sampledAt ? panel.speed(panel.download) : "—"
            }
            G14Panel.Metric {
                width: (parent.width - 14) / 2
                label: "Enviando"
                value: panel.sampledAt ? panel.speed(panel.upload) : "—"
            }
            G14Panel.Metric {
                width: (parent.width - 14) / 2
                label: "Endereço IP"
                value: panel.info.ip || "—"
            }
            G14Panel.Metric {
                width: (parent.width - 14) / 2
                label: "Gateway"
                value: panel.info.gateway || "—"
            }
        },
        G14Panel.Divider { visible: !!panel.iface },
        Row {
            visible: !!panel.iface
            spacing: 6
            G14Panel.Action {
                pill: true
                text: "DNS  " + (panel.info.provider ?? "—")
                checked: panel.showDns
                onClicked: panel.showDns = !panel.showDns
            }
            G14Panel.Action {
                pill: true
                visible: panel.joined !== null
                text: "Desconectar"
                onClicked: panel.joined?.disconnect()
            }
        },
        Flow {
            visible: panel.showDns && !!panel.iface
            width: parent.width
            spacing: 5
            Repeater {
                model: ["DHCP", "Cloudflare", "Quad9", "Google"]
                delegate: G14Panel.Action {
                    required property string modelData
                    pill: true
                    checked: panel.info.provider === modelData
                    enabled: !dnsAction.running && !!panel.info.provider
                    text: modelData
                    onClicked: {
                        if (!checked)
                            dnsAction.exec(["python3", panel.helper, "dns", panel.iface, modelData]);
                    }
                }
            }
        },
        G14Panel.Divider {},
        G14Panel.Section { text: "Redes próximas" },
        G14Panel.Reading {
            visible: !panel.canScan
            text: panel.wifi ? "Varredura de Wi-Fi indisponível" : "Adaptador Wi-Fi indisponível"
        },
        ListView {
            width: parent.width
            height: Math.min(count, 6) * 32
            visible: panel.canScan && !panel.enteringPassword && count > 0
            clip: true
            model: panel.networks.filter(network => network.name && !network.connected)
                .sort((left, right) => right.signalStrength - left.signalStrength)
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: G14Panel.Action {
                required property var modelData
                width: Math.max(0, (ListView.view?.width ?? 0) - 12)
                enabled: !timeout.running
                text: (modelData.security === WifiSecurityType.Open ? "󰤨  " : "󰌾  ") + modelData.name + "   " + Math.round(modelData.signalStrength * 100) + "%"
                onClicked: panel.connectNetwork(modelData)
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    enabled: parent.modelData.known
                    onTapped: panel.forgetNetwork = parent.modelData
                }
            }
        },
        Row {
            visible: panel.forgetNetwork !== null
            spacing: 5
            G14Panel.Action {
                pill: true
                text: "Esquecer " + (panel.forgetNetwork?.name ?? "")
                onClicked: {
                    panel.forgetNetwork?.forget();
                    panel.forgetNetwork = null;
                }
            }
            G14Panel.Action {
                pill: true
                text: "Cancelar"
                onClicked: panel.forgetNetwork = null
            }
        },
        G14Panel.Reading {
            visible: panel.message.length > 0
            color: panel.enteringPassword ? panel.panelAccent : panel.panelForeground
            text: panel.message
        },
        Controls.TextField {
            id: password
            width: parent.width
            visible: panel.enteringPassword
            echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
            color: panel.panelForeground
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 12
            background: Rectangle { color: panel.panelSurface; border.color: panel.panelBorder }
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            placeholderText: "Senha de " + (panel.requestedNetwork?.name ?? "Wi-Fi")
            onAccepted: panel.submitPassword()
        },
        Row {
            visible: panel.enteringPassword
            spacing: 5
            G14Panel.Action {
                id: reveal
                pill: true
                checkable: true
                text: checked ? "Ocultar" : "Mostrar"
                onVisibleChanged: {
                    if (!visible)
                        checked = false;
                }
            }
            G14Panel.Action {
                pill: true
                accent: true
                enabled: password.text.length > 0
                text: "Conectar"
                onClicked: panel.submitPassword()
            }
            G14Panel.Action {
                pill: true
                text: "Cancelar"
                onClicked: panel.clearRequest()
            }
        },
        G14Panel.Action {
            visible: !panel.enteringPassword
            text: "Configurações de rede"
            onClicked: {
                panel.visible = false;
                Quickshell.execDetached(["kitty", "nmtui"]);
            }
        }
    ]
}
