pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Networking
import QtQuick.Controls as Controls
import Quickshell.Services.UPower
import "RailLogic.js" as RailLogic
import "Logic.js" as Logic
import "platform"

Surface {
    id: line
    layer: "line"
    readonly property real u: Theme.unit(screen)
    readonly property string here: Desktop.showing[screen.name] ?? ""
    readonly property var desks: RailLogic.workspaceNames(Desktop.workspaces, screen.name, Desktop.occupied)
    readonly property var player: Media.player
    property string tip: ""
    property real tipX: 0
    // Where a camera housing cuts into the top of the screen, if it does. Nothing
    // is put under it: the line keeps to the corners and leaves the middle empty.
    readonly property bool notched: notchRight > notchLeft
    // The room right of the housing, or the whole line where there is none.
    readonly property real room: (notched ? width - notchRight : width) - 2 * 36 * u
    function say(word, text: string): void {
        tip = word.hovered ? text : "";
        if (word.hovered)
            tipX = word.mapToItem(null, word.width / 2, 0).x;
    }
    anchors {
        left: true
        right: true
        top: true
    }
    implicitHeight: 60 * u
    color: "transparent"
    onDesksChanged: Desktop.noteWaiting(Desktop.workspaces.filter(w => w.urgent).map(w => w.name))


    Row {
        id: deskRow
        // Abas de workspace à esquerda.
        x: 36 * line.u
        anchors.verticalCenter: parent.verticalCenter
        spacing: 38 * line.u
        Repeater {
            id: deskItems
            model: line.desks
            Item {
                id: desk
                required property string modelData
                readonly property bool current: modelData === line.here
                readonly property var entry: Desktop.workspaces.find(w => w.name === modelData)
                width: label.width
                height: label.height
                Row {
                    id: label
                    spacing: 6 * line.u
                    Text {
                        text: desk.modelData
                        color: name.color
                        font {
                            family: Theme.mono
                            pixelSize: Math.round(11 * Theme.folioLabelScale(line.screen))
                        }
                    }
                    Small {
                        useFolioLabelSize: true
                        id: name
                        screen: line.screen
                        lit: desk.current || !!desk.entry?.urgent
                        text: Logic.deskName(Desktop.windows, desk.modelData)
                    }
                    Rectangle {
                        visible: !!desk.entry?.urgent
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8 * line.u
                        height: width
                        radius: width / 2
                        color: Theme.signal
                        SequentialAnimation on opacity {
                            running: !!desk.entry?.urgent
                            loops: Animation.Infinite
                            NumberAnimation {
                                to: 0.25
                                duration: 900
                                easing.type: Easing.InOutSine
                            }
                            NumberAnimation {
                                to: 1
                                duration: 900
                                easing.type: Easing.InOutSine
                            }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -10 * line.u
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desktop.goTo(desk.modelData)
                }
            }
        }
    }

    Rectangle {
        readonly property Item under: {
            line.desks;
            return deskItems.count > 0 ? deskItems.itemAt(line.desks.indexOf(line.here)) : null;
        }
        visible: under !== null
        x: deskRow.x + (under ? under.x : 0)
        y: deskRow.y + deskRow.height + 3 * line.u
        width: under ? under.width : 0
        height: 1
        color: Theme.fg
        Behavior on x {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
    }

    Row {
        id: status
        anchors {
            right: parent.right
            rightMargin: 36 * line.u
            verticalCenter: parent.verticalCenter
        }
        spacing: 26 * line.u
        Row {
            visible: line.player !== null
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10 * line.u
            Small {
                useFolioLabelSize: true
                id: playWord
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                lit: false
                text: line.player?.isPlaying ? "playing" : "paused"
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 10 * line.u
                height: width
                radius: width / 2
                color: line.player?.isPlaying ? Theme.fg : "transparent"
                border {
                    width: 1
                    color: Theme.fg
                }
            }
            Small {
                useFolioLabelSize: true
                anchors.baseline: playWord.baseline
                screen: line.screen
                link: true
                // Gives way first when the line is short of room.
                width: Math.max(0, Math.min(implicitWidth, 300 * line.u, line.room - rest.width - status.spacing - playWord.width - 40 * line.u))
                elide: Text.ElideRight
                text: line.player?.trackTitle || line.player?.identity || ""
                onPressed: event => {
                    if (event.button === Qt.RightButton)
                        line.player.next();
                    else if (event.button === Qt.MiddleButton)
                        line.player.previous();
                    else
                        line.player.togglePlaying();
                }
            }
        }
        // Everything but the song, which is the part that can shrink.
        Row {
            id: rest
            anchors.verticalCenter: parent.verticalCenter
            spacing: status.spacing
            Tray {
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                onTipped: (text, x) => {
                    line.tip = text;
                    line.tipX = x;
                }
            }
            Small {
                useFolioLabelSize: true
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                lit: !Sound.muted
                text: Sound.available ? (Sound.muted ? "muted" : "vol " + Math.round(Sound.volume * 100)) : "vol —"
                onPressed: event => {
                    if (event.button === Qt.RightButton)
                        Sound.openMixer();
                    else if (Sound.available)
                        Sound.setMuted(!Sound.muted);
                }
                property real turned: 0
                onWheeled: event => {
                    if (!Sound.available)
                        return;
                    turned += event.angleDelta.y;
                    const notches = turned > 0 ? Math.floor(turned / 120) : Math.ceil(turned / 120);
                    if (notches === 0)
                        return;
                    turned -= notches * 120;
                    Sound.setVolume(Math.max(0, Math.min(Sound.loudest, Math.round(Sound.volume * 100 + notches * 2) / 100)));
                }
            }
            Small {
                useFolioLabelSize: true
                id: netWord
                visible: true
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                lit: networkMenu.joined !== null
                color: lit ? Theme.fg : Theme.dim
                text: "WI-FI"
                onHoveredChanged: line.say(netWord, networkMenu.status)
                onPressed: (folioWifiPanel.visible = !folioWifiPanel.visible) /* folio-wifi: UXVpY2tzaGVsbC5leGVjRGV0YWNoZWQoWyIvdXNyL2Jpbi9weXRob24zIiwgIi9ob21lL2Nhcmxvcy8ubG9jYWwvYmluL25tLXdheWxhbmQtYWx0ZXJuYXIucHkiLCAiLS10b2dnbGUiLCAiL3Vzci9iaW4vbm0td2F5bGFuZCJdKQ== */
            }
            Small {
                useFolioLabelSize: true
                id: vpnWord
                visible: Machine.vpn !== null
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                text: "vpn"
                onHoveredChanged: line.say(vpnWord, Machine.vpn?.detail ?? "")
                onPressed: Machine.open("vpn")
            }
            Small {
                useFolioLabelSize: true
                id: bluetoothWord
                visible: Machine.bluetooth !== null
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                text: "bt " + (Machine.bluetooth?.count ?? "")
                onHoveredChanged: line.say(bluetoothWord, Machine.bluetooth?.detail ?? "")
                onPressed: Machine.open("bluetooth")
            }
            Small {
                useFolioLabelSize: true
                id: batteryWord
                visible: Machine.battery !== null
                anchors.verticalCenter: parent.verticalCenter
                screen: line.screen
                link: true
                // Dim while plugged in, lit while it is the battery being spent.
                lit: Machine.battery?.spending ?? false
                color: Machine.battery?.low ? Theme.signal : (lit ? Theme.fg : Theme.dim)
                text: Machine.battery ? "bat " + Machine.battery.percent + (Machine.battery.charging ? "+" : "") : ""
                onHoveredChanged: line.say(batteryWord, Machine.battery ? "Battery " + Machine.battery.percent + " · " + Machine.battery.detail : "")
                onPressed: batteryProfileMenu.visible = !batteryProfileMenu.visible
            }
        }
    }

    PopupWindow {
        id: networkMenu
        readonly property real scaleUnit: Math.max(0.8, line.u)
        readonly property var devices: Networking.devices.values
        readonly property var wifi: devices.find(device => device.type === DeviceType.Wifi) ?? null
        readonly property var networks: wifi?.networks.values ?? []
        readonly property var joined: networks.find(network => network.connected) ?? null
        readonly property var nearby: networks.filter(network => network.name && !network.connected)
            .sort((first, second) => second.signalStrength - first.signalStrength)
        readonly property bool wired: devices.some(device => device.type === DeviceType.Wired && device.connected)
        readonly property bool connected: joined !== null || wired
        readonly property bool canScan: wifi !== null && Networking.wifiEnabled && Networking.wifiHardwareEnabled
        property var requestedNetwork: null
        property bool enteringPassword: false
        property string connectionMessage: ""
        readonly property string status: {
            if (joined)
                return joined.name || "Wi-Fi conectado";
            if (wired)
                return "Cabo conectado";
            if (!wifi)
                return "Sem conexão";
            if (!Networking.wifiHardwareEnabled)
                return "Wi-Fi bloqueado";
            return Networking.wifiEnabled ? "Wi-Fi sem conexão" : "Wi-Fi desligado";
        }

        anchor.item: netWord
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.bottom: -Math.round((line.height - netWord.height) / 2) - 3
        implicitWidth: Math.round(284 * scaleUnit)
        implicitHeight: Math.ceil(networkContents.implicitHeight + 20 * scaleUnit)
        grabFocus: true
        visible: false
        color: Theme.bg
        onVisibleChanged: {
            if (visible)
                networkContents.forceActiveFocus();
            else
                clearRequest();
        }

        function clearRequest(): void {
            requestedNetwork = null;
            enteringPassword = false;
            connectionMessage = "";
            passwordInput.clear();
        }

        function usesPassword(network): bool {
            return network.security === WifiSecurityType.WpaPsk
                || network.security === WifiSecurityType.Wpa2Psk
                || network.security === WifiSecurityType.Sae;
        }

        function requestConnection(network): void {
            clearRequest();
            requestedNetwork = network;
            if (network.known || network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe) {
                connectionMessage = "Conectando…";
                network.connect();
            } else if (usesPassword(network)) {
                enteringPassword = true;
                passwordInput.forceActiveFocus();
            } else {
                connectionMessage = "Use Conexões de rede para configurar esta rede.";
            }
        }

        function submitPassword(): void {
            if (!requestedNetwork || !passwordInput.text.length)
                return;
            const secret = passwordInput.text;
            passwordInput.clear();
            enteringPassword = false;
            connectionMessage = "Conectando…";
            requestedNetwork.connectWithPsk(secret);
        }

        Binding {
            target: networkMenu.wifi
            property: "scannerEnabled"
            value: true
            when: networkMenu.visible && networkMenu.canScan
        }

        Connections {
            target: networkMenu.requestedNetwork
            function onConnectedChanged() {
                if (networkMenu.requestedNetwork?.connected)
                    networkMenu.clearRequest();
            }
            function onConnectionFailed(reason) {
                if (reason === ConnectionFailReason.NoSecrets && networkMenu.usesPassword(networkMenu.requestedNetwork)) {
                    networkMenu.connectionMessage = "Confira a senha e tente de novo.";
                    networkMenu.enteringPassword = true;
                    passwordInput.forceActiveFocus();
                } else {
                    networkMenu.connectionMessage = "Não foi possível conectar.";
                }
            }
        }

        component NetworkAction: Controls.Button {
            id: action
            property string trailing: ""
            width: networkContents.width
            height: Math.round(40 * networkMenu.scaleUnit)
            leftPadding: 8
            rightPadding: 8
            hoverEnabled: true
            background: Rectangle {
                color: action.enabled && (action.hovered || action.activeFocus) ? Theme.faint : "transparent"
            }
            contentItem: Item {
                Text {
                    anchors.left: parent.left
                    anchors.right: signalLevel.left
                    anchors.rightMargin: action.trailing.length ? 8 : 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: action.text
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: action.enabled ? Theme.fg : Theme.dim
                    font.family: Theme.serif
                    font.pixelSize: Math.round(22 * networkMenu.scaleUnit)
                }

                Text {
                    id: signalLevel
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: action.trailing
                    color: Theme.dim
                    font.family: Theme.mono
                    font.pixelSize: Math.round(13 * networkMenu.scaleUnit)
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border.width: 1
            border.color: Theme.faint
        }

        Column {
            id: networkContents
            x: Math.round(10 * networkMenu.scaleUnit)
            y: x
            width: parent.width - 2 * x
            spacing: Math.round(4 * networkMenu.scaleUnit)
            Keys.onEscapePressed: networkMenu.visible = false

            Item {
                width: parent.width
                height: Math.round(38 * networkMenu.scaleUnit)

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Rede"
                    color: Theme.fg
                    font.family: Theme.serif
                    font.pixelSize: Math.round(25 * networkMenu.scaleUnit)
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: networkMenu.joined !== null
                    text: networkMenu.joined ? Math.round(networkMenu.joined.signalStrength * 100) + "%" : ""
                    color: Theme.dim
                    font.family: Theme.mono
                    font.pixelSize: Math.round(15 * networkMenu.scaleUnit)
                }
            }

            Text {
                x: 8
                width: parent.width - 16
                elide: Text.ElideRight
                text: networkMenu.status
                textFormat: Text.PlainText
                color: Theme.dim
                font.family: Theme.mono
                font.pixelSize: Math.round(15 * networkMenu.scaleUnit)
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.faint
            }

            NetworkAction {
                visible: networkMenu.wifi !== null
                enabled: Networking.wifiHardwareEnabled
                text: Networking.wifiEnabled ? "Desligar Wi-Fi" : "Ligar Wi-Fi"
                onClicked: {
                    networkMenu.clearRequest();
                    Networking.wifiEnabled = !Networking.wifiEnabled;
                }
            }

            ListView {
                id: nearbyList
                width: parent.width
                height: Math.min(count, 4) * Math.round(40 * networkMenu.scaleUnit)
                visible: networkMenu.canScan && !networkMenu.enteringPassword && count > 0
                clip: true
                model: networkMenu.nearby
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                delegate: NetworkAction {
                    required property var modelData
                    rightPadding: 14
                    text: modelData.name
                    trailing: Math.round(modelData.signalStrength * 100) + "%"
                    enabled: !networkMenu.requestedNetwork?.stateChanging
                    onClicked: networkMenu.requestConnection(modelData)
                }
            }

            Text {
                x: 8
                width: parent.width - 16
                visible: networkMenu.canScan && !networkMenu.enteringPassword && nearbyList.count === 0
                text: "Buscando redes próximas…"
                color: Theme.dim
                font.family: Theme.serif
                font.pixelSize: Math.round(18 * networkMenu.scaleUnit)
            }

            Text {
                x: 8
                width: parent.width - 16
                visible: networkMenu.connectionMessage.length > 0
                text: networkMenu.connectionMessage
                wrapMode: Text.WordWrap
                color: Theme.dim
                font.family: Theme.serif
                font.pixelSize: Math.round(19 * networkMenu.scaleUnit)
            }

            Controls.TextField {
                id: passwordInput
                width: parent.width
                visible: networkMenu.enteringPassword
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                placeholderText: "Senha de " + (networkMenu.requestedNetwork?.name ?? "Wi-Fi")
                color: Theme.fg
                placeholderTextColor: Theme.dim
                font.family: Theme.mono
                font.pixelSize: Math.round(15 * networkMenu.scaleUnit)
                background: Rectangle {
                    color: Theme.bg
                    border.width: 1
                    border.color: passwordInput.activeFocus ? Theme.dim : Theme.faint
                }
                onAccepted: networkMenu.submitPassword()
            }

            NetworkAction {
                visible: networkMenu.enteringPassword
                enabled: passwordInput.text.length > 0
                text: "Conectar"
                onClicked: networkMenu.submitPassword()
            }

            NetworkAction {
                visible: networkMenu.enteringPassword
                text: "Voltar às redes"
                onClicked: networkMenu.clearRequest()
            }

            NetworkAction {
                text: "Conexões de rede"
                onClicked: {
                    networkMenu.visible = false;
                    Quickshell.execDetached(["/bin/sh", "-c", "if command -v nm-connection-editor >/dev/null; then exec nm-connection-editor; else exec kitty nmtui; fi"]);
                }
            }
        }
    }

    PopupWindow {
        id: batteryProfileMenu
        readonly property real scaleUnit: Math.max(0.8, line.u)
        readonly property var profiles: PowerProfiles.hasPerformanceProfile
            ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
            : [PowerProfile.PowerSaver, PowerProfile.Balanced]
        function label(profile): string {
            switch (profile) {
            case PowerProfile.PowerSaver: return "Power saving";
            case PowerProfile.Balanced: return "Balanced";
            case PowerProfile.Performance: return "Performance";
            default: return "";
            }
        }

        anchor.window: line
        anchor.rect.x: Math.round(Math.max(8, Math.min(line.width - implicitWidth - 8,
            batteryWord.mapToItem(null, batteryWord.width, 0).x - implicitWidth)))
        anchor.rect.y: line.height
        implicitWidth: Math.round(284 * scaleUnit)
        implicitHeight: Math.ceil(contents.implicitHeight + 20 * scaleUnit)
        grabFocus: true
        visible: false
        color: Theme.bg
        onVisibleChanged: {
            if (visible)
                contents.forceActiveFocus();
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border.width: 1
            border.color: Theme.faint
        }

        Column {
            id: contents
            x: Math.round(10 * batteryProfileMenu.scaleUnit)
            y: x
            width: parent.width - 2 * x
            spacing: Math.round(4 * batteryProfileMenu.scaleUnit)
            Keys.onEscapePressed: batteryProfileMenu.visible = false

            Item {
                width: parent.width
                height: Math.round(38 * batteryProfileMenu.scaleUnit)

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Power mode"
                    color: Theme.fg
                    font.family: Theme.serif
                    font.pixelSize: Math.round(25 * batteryProfileMenu.scaleUnit)
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Machine.battery?.percent ?? ""
                    color: Theme.dim
                    font.family: Theme.mono
                    font.pixelSize: Math.round(15 * batteryProfileMenu.scaleUnit)
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.faint
            }

            Repeater {
                model: batteryProfileMenu.profiles

                Controls.Button {
                    id: profileButton
                    required property int modelData
                    readonly property bool selected: PowerProfiles.profile === modelData
                    width: contents.width
                    height: Math.round(40 * batteryProfileMenu.scaleUnit)
                    leftPadding: 30
                    rightPadding: 8
                    hoverEnabled: true
                    text: batteryProfileMenu.label(modelData)
                    onClicked: {
                        if (!selected)
                            PowerProfiles.profile = modelData;
                    }

                    background: Rectangle {
                        color: profileButton.hovered || profileButton.activeFocus || profileButton.selected
                            ? Theme.faint : "transparent"

                        Rectangle {
                            width: 8
                            height: width
                            radius: width / 2
                            x: 11
                            anchors.verticalCenter: parent.verticalCenter
                            color: profileButton.selected ? Theme.fg : "transparent"
                            border.width: 1
                            border.color: profileButton.selected ? Theme.fg : Theme.dim
                        }
                    }

                    contentItem: Text {
                        text: profileButton.text
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.fg
                        font.family: Theme.serif
                        font.pixelSize: Math.round(22 * batteryProfileMenu.scaleUnit)
                    }
                }
            }
        }
    }

    PopupWindow {
        anchor.window: line
        anchor.rect.x: Math.round(Math.max(8, Math.min(line.width - implicitWidth - 8, line.tipX - implicitWidth / 2)))
        anchor.rect.y: line.height
        implicitWidth: Math.ceil(name.implicitWidth + 28 * line.u)
        implicitHeight: Math.ceil(name.implicitHeight + 18 * line.u)
        visible: line.tip.length > 0 && ShellState.menuItem === null && !batteryProfileMenu.visible && !networkMenu.visible
        color: Theme.bg
        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border {
                width: 1
                color: Theme.faint
            }
        }
        Small {
            useFolioLabelSize: true
            id: name
            anchors.centerIn: parent
            screen: line.screen
            text: line.tip
        }
    }

    FolioWifiPanel {
        id: folioWifiPanel
        anchor.item: netWord
        anchor.margins.bottom: -Math.round((line.height - netWord.height) / 2) - 3
    }
}
