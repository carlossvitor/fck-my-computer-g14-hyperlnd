pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

ColumnLayout {
    id: panel
    required property bool active
    required property color card
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool enabledRadio: adapter?.enabled ?? false
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property bool canScan: active && enabledRadio && !blocked
    readonly property var devices: adapter?.devices.values ?? []
    readonly property var ordered: Array.from(devices)
        .sort((left, right) => Number(right.connected) - Number(left.connected)
            || Number(right.paired) - Number(left.paired)
            || Number(Boolean(right.deviceName)) - Number(Boolean(left.deviceName))
            || label(left).localeCompare(label(right)))
    property var scanAdapter: null
    property bool requestedScan: false
    property int scanAttempts: 0
    property var pairingDevice: null
    property string pendingRemoval: ""
    property string pairingMessage: ""
    spacing: 6
    Component.onCompleted: {
        console.info("FOLIO_CENTRAL_BT_BOTAO_UNICO_READY");
        syncScan();
    }

    onActiveChanged: {
        if (!active)
            pendingRemoval = "";
    }

    onCanScanChanged: syncScan()
    onAdapterChanged: syncScan()

    function syncScan(): void {
        const target = canScan ? adapter : null;
        if (target === scanAdapter)
            return;
        scanDelay.stop();
        if (requestedScan && scanAdapter?.enabled)
            scanAdapter.discovering = false;
        requestedScan = false;
        scanAttempts = 0;
        scanAdapter = target;
        if (target && !target.discovering)
            scanDelay.restart();
    }

    Timer {
        id: scanDelay
        interval: panel.scanAttempts === 0 ? 450 : 1500
        onTriggered: {
            const target = panel.scanAdapter;
            if (!panel.canScan || !target || target.discovering)
                return;
            if (panel.scanAttempts >= 2) {
                panel.scanAttempts = 3;
                return;
            }
            panel.scanAttempts += 1;
            panel.requestedScan = true;
            target.discovering = true;
            if (!target.discovering)
                restart();
        }
    }

    Connections {
        target: panel.scanAdapter
        function onDiscoveringChanged() {
            if (panel.scanAdapter?.discovering)
                scanDelay.stop();
            else if (panel.canScan) {
                panel.scanAttempts = 0;
                scanDelay.restart();
            }
        }
    }

    Connections {
        target: panel.pairingDevice
        ignoreUnknownSignals: true
        function onPairedChanged() {
            const device = panel.pairingDevice;
            if (device?.paired) {
                timeout.stop();
                finishDelay.stop();
                device.trusted = true;
                panel.pairingMessage = "Pareado";
                panel.pairingDevice = null;
            }
        }
        function onPairingChanged() {
            if (panel.pairingDevice && !panel.pairingDevice.pairing && !panel.pairingDevice.paired)
                finishDelay.restart();
        }
    }

    function closePairing(message): void {
        timeout.stop();
        finishDelay.stop();
        pairingMessage = message;
        pairingDevice = null;
    }

    Timer {
        id: timeout
        interval: 65000
        onTriggered: panel.closePairing("Pareamento sem resposta.")
    }
    Timer {
        id: finishDelay
        interval: 950
        onTriggered: if (panel.pairingDevice && !panel.pairingDevice.pairing && !panel.pairingDevice.paired)
            panel.closePairing("Pareamento encerrado.")
    }

    function state(device): string {
        const status = device.pairing ? "Pareando…"
            : device.state === BluetoothDeviceState.Connecting ? "Conectando…"
            : device.state === BluetoothDeviceState.Disconnecting ? "Desconectando…"
            : device.connected ? "Conectado" : device.paired ? "Pareado" : "Disponível";
        return status + (device.batteryAvailable ? " · " + Math.round(device.battery * 100) + "%" : "");
    }

    function label(device): string {
        return device.name || device.deviceName || device.address || "Dispositivo sem nome";
    }

    function activate(device): void {
        pendingRemoval = "";
        pairingMessage = "";
        if (device.pairing) {
            device.cancelPair();
            closePairing("Pareamento cancelado.");
        } else if (device.connected) {
            device.disconnect();
        } else if (device.paired) {
            device.connect();
        } else {
            pairingMessage = "Confirme o código se o sistema pedir.";
            pairingDevice = device;
            timeout.restart();
            device.pair();
        }
    }

    component Action: Basic.Button {
        id: button
        implicitHeight: 29
        padding: 6
        background: Rectangle {
            radius: 8
            color: button.hovered ? Theme.faint : panel.card
        }
        contentItem: Text {
            text: button.text
            textFormat: Text.PlainText
            color: button.enabled ? Theme.fg : Theme.dim
            font.family: Theme.mono
            font.pixelSize: 11
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: !panel.adapter ? "Adaptador Bluetooth indisponível"
                : panel.blocked ? "Bluetooth bloqueado pelo sistema"
                : !panel.enabledRadio ? "Aguardando o Bluetooth. Se demorar, feche e reabra a lista."
                : panel.adapter.discovering ? "Buscando… Ative o modo de pareamento no aparelho"
                : panel.scanAttempts === 3 ? "O sistema não iniciou a busca"
                : "Iniciando busca…"
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Theme.dim
            font.family: Theme.mono
            font.pixelSize: 11
        }
        Action {
            visible: panel.canScan && !panel.adapter?.discovering && panel.scanAttempts === 3
            text: "Buscar"
            onClicked: {
                panel.scanAttempts = 0;
                scanDelay.restart();
            }
        }
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(190, list.count * 48 - (list.count ? 4 : 0))
        visible: panel.enabledRadio && count > 0
        spacing: 4
        clip: true
        model: panel.active && panel.enabledRadio ? panel.ordered : []
        boundsBehavior: Flickable.StopAtBounds
        Basic.ScrollBar.vertical: Basic.ScrollBar {}
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property var device: modelData
            readonly property bool busy: device.state === BluetoothDeviceState.Connecting
                || device.state === BluetoothDeviceState.Disconnecting
            readonly property bool confirming: panel.pendingRemoval === device.address
            width: list.width - 5
            height: 44
            radius: 8
            color: panel.card
            RowLayout {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 4
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: panel.label(row.device)
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: panel.state(row.device)
                        textFormat: Text.PlainText
                        color: Theme.dim
                        font.family: Theme.mono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
                Action {
                    visible: !row.confirming
                    enabled: !row.busy && (!panel.pairingDevice || panel.pairingDevice === row.device)
                    text: row.device.pairing ? "Cancelar" : row.device.connected ? "Desconectar" : row.device.paired ? "Conectar" : "Parear"
                    onClicked: panel.activate(row.device)
                }
                Action {
                    visible: row.device.paired
                    enabled: !row.busy
                    text: row.confirming ? "Esquecer?" : "×"
                    Accessible.name: row.confirming ? "Confirmar esquecimento" : "Esquecer dispositivo"
                    onClicked: {
                        if (row.confirming) {
                            row.device.forget();
                            panel.pendingRemoval = "";
                        } else {
                            panel.pendingRemoval = row.device.address;
                        }
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: panel.pairingMessage !== "" && panel.enabledRadio
        text: panel.pairingMessage
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: Theme.dim
        font.family: Theme.mono
        font.pixelSize: 11
    }
}
