pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

FocusScope {
    id: drawer

    property bool opened: false
    property color paper: "#141414"
    property color foreground: "#eeeeee"
    readonly property color card: Qt.tint(paper, Qt.alpha(foreground, 0.055))
    readonly property bool revealed: progress > 0
    property real progress: opened ? 1 : 0
    property int selection: -1
    property int confirmation: -1
    property bool escapeHeld: false
    readonly property var actions: [
        { id: "lock", label: "Lock" },
        { id: "exit", label: "Log out" },
        { id: "suspend", label: "Suspend" },
        { id: "reboot", label: "Restart" },
        { id: "poweroff", label: "Shut down" }
    ]
    signal dismissed()
    signal cancelled()
    signal activated(string action)

    onOpenedChanged: {
        confirmation = -1;
        selection = -1;
        escapeHeld = false;
        if (opened)
            forceActiveFocus();
    }

    Behavior on progress {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    function choose(index: int): void {
        if (!opened || index < 0 || index >= actions.length)
            return;
        if (index !== 0 && index !== 2 && confirmation !== index) {
            selection = index;
            confirmation = index;
            return;
        }
        activated(actions[index].id);
    }

    function moveSelection(step: int): void {
        confirmation = -1;
        selection = selection < 0 ? (step > 0 ? 0 : actions.length - 1)
            : (selection + step + actions.length) % actions.length;
    }

    Keys.onEscapePressed: event => {
        if (opened && !event.isAutoRepeat)
            escapeHeld = true;
    }
    Keys.onReleased: event => {
        if (event.key !== Qt.Key_Escape || !escapeHeld)
            return;
        event.accepted = true;
        if (!event.isAutoRepeat) {
            escapeHeld = false;
            cancelled();
        }
    }
    Keys.onUpPressed: moveSelection(-1)
    Keys.onDownPressed: moveSelection(1)
    Keys.onReturnPressed: event => {
        if (!event.isAutoRepeat)
            choose(selection);
    }
    Keys.onEnterPressed: event => {
        if (!event.isAutoRepeat)
            choose(selection);
    }

    MouseArea {
        anchors.fill: parent
        onClicked: drawer.dismissed()
    }

    Item {
        id: rail
        width: 114
        height: Math.min(440, drawer.height - 36)
        x: drawer.width - width * drawer.progress
        y: (drawer.height - height) / 2

        Shape {
            anchors.fill: parent
            anchors.topMargin: -18
            anchors.bottomMargin: -18
            antialiasing: true

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: drawer.paper
                startX: rail.width
                startY: 0
                PathQuad { x: rail.width - 20; y: 18; controlX: rail.width; controlY: 18 }
                PathLine { x: 24; y: 18 }
                PathQuad { x: 0; y: 42; controlX: 0; controlY: 18 }
                PathLine { x: 0; y: rail.height - 6 }
                PathQuad { x: 24; y: rail.height + 18; controlX: 0; controlY: rail.height + 18 }
                PathLine { x: rail.width - 20; y: rail.height + 18 }
                PathQuad { x: rail.width; y: rail.height + 36; controlX: rail.width; controlY: rail.height + 18 }
                PathLine { x: rail.width; y: 0 }
            }
        }

        MouseArea { anchors.fill: parent }

        Column {
            id: buttons
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -4
            spacing: 12

            Repeater {
                model: drawer.actions
                delegate: Rectangle {
                    id: tile
                    required property int index
                    required property var modelData
                    readonly property bool highlighted: mouse.containsMouse || drawer.selection === index
                    readonly property color ink: highlighted ? drawer.paper : drawer.foreground

                    width: Math.max(26, Math.min(72, Math.floor((rail.height - 80) / 5)))
                    height: width
                    radius: highlighted ? width / 2 : 20
                    color: highlighted ? drawer.foreground : drawer.card
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    Accessible.onPressAction: drawer.choose(index)

                    Behavior on color { ColorAnimation { duration: 130 } }
                    Behavior on radius { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Canvas {
                        id: icon
                        anchors.centerIn: parent
                        width: 26
                        height: 26
                        onAvailableChanged: if (available) requestPaint()

                        Connections {
                            target: tile
                            function onInkChanged() { icon.requestPaint(); }
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.lineWidth = 2;
                            ctx.lineJoin = "round";
                            ctx.lineCap = "round";
                            ctx.strokeStyle = tile.ink;
                            const action = tile.modelData.id;

                            if (action === "lock") {
                                ctx.roundedRect(6, 11, 14, 11, 2, 2);
                                ctx.moveTo(9, 11);
                                ctx.lineTo(9, 7);
                                ctx.arc(13, 7, 4, Math.PI, 0);
                                ctx.lineTo(17, 11);
                                ctx.moveTo(13, 15);
                                ctx.lineTo(13, 18);
                            } else if (action === "exit") {
                                ctx.moveTo(12, 4);
                                ctx.lineTo(5, 4);
                                ctx.lineTo(5, 22);
                                ctx.lineTo(12, 22);
                                ctx.moveTo(10, 13);
                                ctx.lineTo(22, 13);
                                ctx.moveTo(17, 8);
                                ctx.lineTo(22, 13);
                                ctx.lineTo(17, 18);
                            } else if (action === "suspend") {
                                ctx.arc(13, 13, 9, -Math.PI * 0.36, Math.PI * 1.36);
                                ctx.moveTo(13, 8);
                                ctx.lineTo(13, 17);
                                ctx.moveTo(9, 13);
                                ctx.lineTo(13, 17);
                                ctx.lineTo(17, 13);
                            } else if (action === "reboot") {
                                ctx.arc(13, 14, 8, -Math.PI * 0.64, Math.PI * 1.18);
                                ctx.moveTo(8, 2);
                                ctx.lineTo(8, 8);
                                ctx.lineTo(14, 8);
                            } else {
                                ctx.arc(13, 13, 9, -Math.PI * 0.24, Math.PI * 1.24);
                                ctx.moveTo(13, 3);
                                ctx.lineTo(13, 13);
                            }
                            ctx.stroke();
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            if (drawer.confirmation !== tile.index)
                                drawer.confirmation = -1;
                            drawer.selection = tile.index;
                        }
                        onClicked: drawer.choose(tile.index)
                    }

                    Rectangle {
                        visible: drawer.confirmation === tile.index
                        anchors.right: parent.left
                        anchors.rightMargin: 22
                        anchors.verticalCenter: parent.verticalCenter
                        width: confirmText.implicitWidth + 28
                        height: 38
                        radius: 15
                        color: drawer.card
                        Text {
                            id: confirmText
                            anchors.centerIn: parent
                            color: drawer.foreground
                            font.pixelSize: 13
                            text: "Confirm: " + tile.modelData.label.toLowerCase()
                        }
                    }
                }
            }
        }
    }
}
