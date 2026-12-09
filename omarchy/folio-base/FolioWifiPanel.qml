pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

PopupWindow {
    id: panel
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    implicitWidth: 366
    implicitHeight: 350
    color: "transparent"
    grabFocus: true
    visible: false

    property string requestedName: ""
    property bool requestedNeedsPassword: false
    property bool enteringPassword: false
    property bool connecting: false
    property string connectionMessage: ""
    property int sortRevision: 0
    readonly property bool available: Networking.backend === NetworkBackendType.NetworkManager
    readonly property var wifiDevice: Networking.devices.values.find(device => device?.type === DeviceType.Wifi) ?? null
    readonly property var currentRequestedNetwork: {
        if (!requestedName || !wifiDevice)
            return null;
        return wifiDevice.networks.values.find(network => network?.name === requestedName) ?? null;
    }
    readonly property bool hasWifi: wifiDevice !== null
    readonly property bool radio: Networking.wifiEnabled
    readonly property bool hardware: Networking.wifiHardwareEnabled
    readonly property bool canScan: available && hasWifi && radio && hardware

    Component.onCompleted: {
        console.info("FOLIO_WIFI_PAINEL_READY");
        console.info("FOLIO_WIFI_COMPACT_ORDER_V16_READY");
    }

    onVisibleChanged: {
        if (visible) {
            contents.forceActiveFocus();
            sortRevision++;
        }
    }

    Binding {
        target: panel.wifiDevice
        property: "scannerEnabled"
        value: (panel.visible || panel.enteringPassword) && panel.canScan
    }

    Connections {
        target: panel.currentRequestedNetwork
        ignoreUnknownSignals: true
        function onConnectedChanged() {
            console.info("FOLIO_WIFI_CONEXAO_ALTERADA", panel.currentRequestedNetwork?.connected ?? false);
            if (panel.currentRequestedNetwork?.connected)
                panel.clearRequest();
        }
        function onConnectionFailed(reason) {
            console.warn("FOLIO_WIFI_CONEXAO_FALHOU", ConnectionFailReason.toString(reason));
            if (!panel.requestedName)
                return;
            const name = panel.requestedName;
            if (reason === ConnectionFailReason.NoSecrets && panel.requestedNeedsPassword) {
                panel.askPassword("Informe a senha de " + name + ".");
                return;
            }
            panel.clearRequest();
            if (reason === ConnectionFailReason.WifiNetworkLost)
                panel.connectionMessage = "A rede saiu do alcance. Tente de novo.";
            else if (reason === ConnectionFailReason.WifiAuthTimeout)
                panel.connectionMessage = "A rede demorou para autenticar. Tente de novo.";
            else
                panel.connectionMessage = "Não foi possível conectar a " + name + ".";
        }
    }

    Timer {
        id: connectionTimeout
        interval: 50000
        onTriggered: {
            if (panel.connecting && panel.requestedName) {
                const name = panel.requestedName;
                panel.clearRequest();
                panel.connectionMessage = "A conexão com " + name + " demorou demais.";
            }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: panel.visible && panel.canScan
        onTriggered: panel.sortRevision++
    }

    function compareNetworks(left, right): int {
        if (!!left.connected !== !!right.connected)
            return left.connected ? -1 : 1;
        const leftSignal = Math.round(left.signalStrength * 100);
        const rightSignal = Math.round(right.signalStrength * 100);
        if (leftSignal !== rightSignal)
            return rightSignal - leftSignal;
        return String(left.name).localeCompare(String(right.name));
    }

    ScriptModel {
        id: orderedNetworks
        comparisonMode: ObjectComparison.Identity
        values: {
            panel.sortRevision;
            const networks = panel.wifiDevice?.networks.values ?? [];
            return networks.filter(network => !!network)
                .sort((left, right) => panel.compareNetworks(left, right));
        }
    }

    function openPortal(): void {
        visible = false;
        Quickshell.execDetached(["xdg-open", "http://neverssl.com/"]);
    }

    function clearRequest(): void {
        connectionTimeout.stop();
        requestedName = "";
        requestedNeedsPassword = false;
        enteringPassword = false;
        connecting = false;
        connectionMessage = "";
        password.clear();
    }

    function finishIfConnected(network): void {
        if (connecting && requestedName && network?.connected
                && network.name === requestedName)
            clearRequest();
    }

    function securityLabel(network): string {
        if (!network)
            return "";
        switch (network.security) {
        case WifiSecurityType.Open: return "Aberta";
        case WifiSecurityType.Owe: return "Sem senha";
        case WifiSecurityType.WpaPsk:
        case WifiSecurityType.Wpa2Psk:
        case WifiSecurityType.Sae: return "Senha";
        case WifiSecurityType.WpaEap:
        case WifiSecurityType.Wpa2Eap: return "Login institucional";
        default: return "Protegida";
        }
    }

    function needsPassword(network): bool {
        return !!network && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk,
                WifiSecurityType.Sae].includes(network.security);
    }

    function focusPassword(): void {
        passwordFocusRetry.restart();
    }

    Timer {
        id: passwordFocusRetry
        interval: 100
        repeat: true
        property int attempts: 0
        onTriggered: {
            if (!panel.visible || !panel.enteringPassword || password.activeFocus || attempts >= 10) {
                stop();
                attempts = 0;
                return;
            }
            attempts++;
            password.forceActiveFocus(Qt.OtherFocusReason);
        }
    }

    function askPassword(message: string): void {
        connectionTimeout.stop();
        connecting = false;
        connectionMessage = message;
        visible = false;
        enteringPassword = true;
        focusPassword();
    }

    function connectNetwork(secret: string): void {
        if (!requestedName || connecting)
            return;
        const target = currentRequestedNetwork;
        if (!target) {
            const name = requestedName;
            clearRequest();
            connectionMessage = "A rede " + name + " saiu do alcance.";
            return;
        }
        enteringPassword = false;
        visible = true;
        connecting = true;
        connectionMessage = "";
        contents.forceActiveFocus();
        connectionTimeout.start();
        if (secret)
            target.connectWithPsk(secret);
        else
            target.connect();
    }

    function requestConnection(network): void {
        if (!network)
            return;
        clearRequest();
        requestedName = network.name;
        requestedNeedsPassword = needsPassword(network);
        if (!network.known && needsPassword(network))
            askPassword("");
        else if (!network.known && network.security !== WifiSecurityType.Open
                 && network.security !== WifiSecurityType.Owe) {
            clearRequest();
            connectionMessage = "Configure " + network.name + " em Conexões de rede.";
        }
        else
            connectNetwork("");
    }

    function submitPassword(): void {
        if (!password.text.length)
            return;
        const secret = password.text;
        password.clear();
        connectNetwork(secret);
    }

    component Caption: Text {
        color: Theme.dim
        font.family: Theme.mono
        font.pixelSize: 11
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Action: Basic.Button {
        id: button
        implicitHeight: 29
        padding: 6
        background: Rectangle {
            radius: 8
            color: button.hovered ? Theme.faint : Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.065))
        }
        contentItem: Caption {
            text: button.text
            color: button.enabled ? Theme.fg : Theme.dim
            font.underline: button.highlighted
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }

    component NetworkRow: Rectangle {
        id: row
        required property var network
        readonly property bool current: network?.connected ?? false
        readonly property bool showPortalLink: current && Networking.connectivity !== NetworkConnectivity.Full
        readonly property bool inProgress: !!network && panel.connecting
            && panel.requestedName === network.name
        onCurrentChanged: {
            console.info("FOLIO_WIFI_LINHA_CONECTADA", current,
                         "pedido_corresponde", panel.requestedName !== ""
                         && network?.name === panel.requestedName);
            panel.finishIfConnected(network);
            panel.sortRevision++;
        }
        Component.onCompleted: {
            panel.finishIfConnected(network);
            panel.sortRevision++;
        }
        Connections {
            target: row.network
            ignoreUnknownSignals: true
            function onSignalStrengthChanged() { panel.sortRevision++; }
        }
        height: 46
        opacity: network ? 1 : 0
        enabled: !!network
        radius: 8
        color: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.065))
        border.color: inProgress ? Theme.dim : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 6
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2
                Caption {
                    Layout.fillWidth: true
                    text: row.network?.name || "Wi-Fi"
                    color: Theme.fg
                    font.pixelSize: 12
                }
                Caption {
                    Layout.fillWidth: true
                    color: row.inProgress ? Theme.fg : Theme.dim
                    text: {
                        if (row.inProgress)
                            return "Conectando…";
                        if (!row.current)
                            return panel.securityLabel(row.network);
                        if (Networking.connectivity === NetworkConnectivity.Unknown)
                            return "Conectada · verificando internet…";
                        if (Networking.connectivity === NetworkConnectivity.Portal)
                            return "Conectada · login necessário";
                        if (Networking.connectivity === NetworkConnectivity.Limited)
                            return "Conectada · internet limitada";
                        return "Conectada";
                    }
                }
            }
            Caption {
                visible: !!row.network && !row.inProgress && !row.showPortalLink
                text: row.network ? Math.round(row.network.signalStrength * 100) + "%" : ""
            }
            Action {
                visible: row.showPortalLink && !row.inProgress
                highlighted: true
                text: Networking.connectivity === NetworkConnectivity.Portal ? "Abrir login ↗" : "Tentar login ↗"
                onClicked: panel.openPortal()
            }
            Action {
                visible: !row.inProgress
                text: row.current ? "Desconectar" : "Conectar"
                enabled: !!row.network && !panel.connecting && !panel.enteringPassword
                onClicked: {
                    if (!row.network)
                        return;
                    if (row.current)
                        row.network.disconnect();
                    else
                        panel.requestConnection(row.network);
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Theme.bg
        border.color: Theme.faint

        ColumnLayout {
            id: contents
            anchors.fill: parent
            anchors.margins: 12
            spacing: 7
            focus: true
            Keys.onEscapePressed: panel.visible = false

            RowLayout {
                Layout.fillWidth: true
                Caption {
                    Layout.fillWidth: true
                    color: Theme.fg
                    font.pixelSize: 15
                    text: "Wi-Fi"
                }
                Basic.Switch {
                    id: wifiSwitch
                    enabled: panel.available && panel.hasWifi && panel.hardware && !panel.connecting
                    checked: panel.radio
                    Accessible.name: "Wi-Fi"
                    onToggled: {
                        Networking.wifiEnabled = checked;
                        checked = Qt.binding(() => panel.radio);
                    }
                    indicator: Rectangle {
                        x: wifiSwitch.leftPadding
                        y: (wifiSwitch.height - height) / 2
                        implicitWidth: 43
                        implicitHeight: 22
                        radius: height / 2
                        border.color: Theme.faint
                        color: wifiSwitch.checked ? Theme.fg : Theme.bg
                        opacity: wifiSwitch.enabled ? 1 : 0.5
                        Rectangle {
                            height: 14
                            width: height
                            radius: height / 2
                            y: 4
                            x: wifiSwitch.checked ? parent.width - width - 4 : 4
                            color: wifiSwitch.checked ? Theme.bg : Theme.dim
                            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            Caption {
                Layout.fillWidth: true
                visible: !panel.canScan || nearbyList.count === 0
                text: !panel.available ? "NetworkManager indisponível"
                    : !panel.hasWifi ? "Adaptador Wi-Fi indisponível"
                    : !panel.hardware ? "Wi-Fi bloqueado pelo sistema"
                    : !panel.radio ? "Wi-Fi desligado" : "Buscando redes próximas…"
            }

            RowLayout {
                Layout.fillWidth: true
                visible: panel.connecting || panel.connectionMessage !== ""
                Layout.preferredHeight: 32
                spacing: 8

                Item {
                    visible: panel.connecting
                    Layout.preferredWidth: 23
                    Layout.preferredHeight: 23
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.color: Theme.faint
                        border.width: 2
                    }
                    Item {
                        id: spinner
                        anchors.fill: parent
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 6
                            height: width
                            radius: width / 2
                            color: Theme.fg
                        }
                        NumberAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 750
                            loops: Animation.Infinite
                            running: panel.visible && panel.connecting
                        }
                    }
                }
                Caption {
                    Layout.fillWidth: true
                    color: Theme.fg
                    font.pixelSize: 12
                    text: panel.connecting ? "Conectando a " + (panel.requestedName || "Wi-Fi") + "…"
                        : panel.connectionMessage
                    wrapMode: Text.Wrap
                }
            }

            ListView {
                id: nearbyList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 120
                Layout.preferredHeight: 196
                visible: panel.canScan && count > 0
                clip: true
                spacing: 4
                model: orderedNetworks
                boundsBehavior: Flickable.StopAtBounds
                Basic.ScrollBar.vertical: Basic.ScrollBar {}
                delegate: NetworkRow {
                    required property var modelData
                    network: modelData
                    width: nearbyList.width - (nearbyList.contentHeight > nearbyList.height ? 9 : 0)
                }
            }

            Action {
                Layout.alignment: Qt.AlignRight
                visible: panel.hasWifi && !panel.enteringPassword
                text: "Conexões de rede"
                onClicked: {
                    panel.visible = false;
                    Quickshell.execDetached(["/bin/sh", "-c",
                        "if command -v nm-connection-editor >/dev/null; then exec nm-connection-editor; else exec kitty nmtui; fi"]);
                }
            }
        }
    }

    PanelWindow {
        id: passwordDialog
        visible: panel.enteringPassword
        anchors.top: true
        anchors.right: true
        margins.top: 54
        margins.right: 16
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        implicitWidth: 366
        implicitHeight: 106
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Theme.bg
            border.color: Theme.faint

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                Caption {
                    Layout.fillWidth: true
                    color: Theme.fg
                    font.pixelSize: 13
                    text: "Senha de " + (panel.requestedName || "Wi-Fi")
                }
                RowLayout {
                    Layout.fillWidth: true
                    Basic.TextField {
                        id: password
                        Layout.fillWidth: true
                        focus: panel.enteringPassword
                        activeFocusOnTab: true
                        echoMode: TextInput.Password
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                        placeholderText: "Digite a senha"
                        placeholderTextColor: Theme.dim
                        color: Theme.fg
                        selectionColor: Theme.faint
                        font.family: Theme.mono
                        font.pixelSize: 11
                        background: Rectangle {
                            radius: 8
                            color: Theme.bg
                            border.color: password.activeFocus ? Theme.dim : Theme.faint
                        }
                        onPressed: password.forceActiveFocus(Qt.MouseFocusReason)
                        onAccepted: panel.submitPassword()
                    }
                    Action {
                        text: "Conectar"
                        enabled: password.text.length > 0
                        onClicked: panel.submitPassword()
                    }
                }
                Action {
                    Layout.alignment: Qt.AlignRight
                    text: "Cancelar"
                    onClicked: {
                        panel.clearRequest();
                        panel.visible = true;
                    }
                }
            }
        }
    }
}
