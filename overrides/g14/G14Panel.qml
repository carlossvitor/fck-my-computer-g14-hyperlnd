import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import ".."

PopupWindow {
    id: panel
    required property var bar
    required property Item indicator
    required property string title
    property string subtitle: ""
    property string glyph: ""
    property string readout: ""
    property string switchLabel: ""
    signal switchRequested()
    property alias heroAction: heroActions.data
    property alias body: bodyColumn.data
    readonly property int inset: 14
    // The Folio palette also supplies the terminal colors shown by fastfetch.
    readonly property color panelSurface: Theme.colors.surface || Theme.faint
    readonly property color panelSurfaceAlt: Theme.faint
    readonly property color panelForeground: Theme.fg
    readonly property color panelAccent: Theme.fg
    readonly property color panelBorder: Theme.faint

    function scrollToTop(): void {
        viewport.contentY = 0;
    }

    anchor.window: panel.bar ?? null
    anchor.rect.x: Math.round(Math.max(8, Math.min((panel.bar?.width ?? 0) - implicitWidth - 8,
        (panel.indicator?.mapToItem(null, panel.indicator.width / 2, 0).x ?? 0) - implicitWidth / 2)))
    anchor.rect.y: (panel.bar?.height ?? 0) + 5
    implicitWidth: Math.min(410, Math.max(160, (panel.bar?.width ?? 426) - 16))
    implicitHeight: Math.min(contents.implicitHeight + 2 * inset, Math.max(180, (panel.bar?.screen?.height ?? 800) - (panel.bar?.height ?? 0) - 24))
    color: "transparent"
    grabFocus: true
    visible: false
    onVisibleChanged: {
        if (visible) {
            scrollToTop();
            contents.forceActiveFocus();
        }
    }

    // Shared controls are instantiated by the panel files, so they use the default QML component behavior.
    component Reading: Text {
        width: parent?.width ?? 0
        color: Theme.fg
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 12
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }

    component Section: Reading {
        topPadding: 7
        bottomPadding: 3
        color: Theme.dim
        font.pixelSize: 11
        font.bold: true
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.7
    }

    component Divider: Rectangle {
        width: parent?.width ?? 0
        height: 1
        color: Theme.faint
    }

    component Metric: Item {
        id: metric
        property string label: ""
        property string value: "—"
        implicitWidth: 120
        implicitHeight: 22
        Reading {
            width: parent.width
            color: Theme.dim
            font.pixelSize: 11
            text: metric.label
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
        Reading {
            width: Math.max(0, parent.width - 65)
            x: parent.width - width
            horizontalAlignment: Text.AlignRight
            font.pixelSize: 11
            text: metric.value
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
    }

    component Action: Controls.Button {
        id: button
        property bool pill: false
        property bool accent: false
        width: pill ? implicitWidth : (parent?.width ?? 0)
        implicitWidth: Math.max(30, contentItem.implicitWidth + leftPadding + rightPadding)
        height: pill ? 25 : 32
        leftPadding: 8
        rightPadding: 8
        hoverEnabled: true
        background: Rectangle {
            radius: button.pill ? 4 : 2
            color: button.checked || button.accent ? Theme.fg
                : button.hovered || button.activeFocus ? Theme.faint
                : button.pill ? (Theme.colors.surface || Theme.faint) : "transparent"
            border.width: button.activeFocus ? 1 : 0
            border.color: Theme.fg
        }
        contentItem: Text {
            text: button.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: button.pill ? Text.AlignHCenter : Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
            color: button.checked || button.accent ? Theme.bg : button.enabled ? Theme.fg : Theme.dim
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 12
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.fg
        border.width: 2
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.margins: panel.inset
        clip: true
        contentHeight: contents.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        Column {
            id: contents
            width: viewport.width
            spacing: 8
            Keys.onEscapePressed: panel.visible = false
            Keys.onPressed: event => {
                if (event.modifiers !== Qt.NoModifier || (event.key !== Qt.Key_J && event.key !== Qt.Key_K))
                    return;
                const focused = contents.Window.window?.activeFocusItem ?? contents;
                focused.nextItemInFocusChain(event.key === Qt.Key_J)?.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }

            Item {
                width: contents.width
                height: 42

                Reading {
                    id: heroIcon
                    width: panel.glyph ? 36 : 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.fg
                    font.pixelSize: 24
                    text: panel.glyph
                }

                Column {
                    anchors.left: heroIcon.right
                    anchors.right: heroActions.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Reading {
                        text: panel.title
                        color: Theme.fg
                        font.pixelSize: 14
                        font.bold: true
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                    }

                    Reading {
                        text: panel.subtitle.toUpperCase()
                        color: Theme.dim
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        visible: text.length > 0
                    }
                }

                Row {
                    id: heroActions
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Reading {
                        width: implicitWidth
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.fg
                        font.pixelSize: 28
                        text: panel.readout
                        visible: text.length > 0
                    }
                }
            }

            Column {
                id: bodyColumn
                width: contents.width
                spacing: 7
                Controls.Button {
                    visible: panel.switchLabel.length > 0
                    text: panel.switchLabel
                    width: parent.width
                    height: 32
                    onClicked: panel.switchRequested()
                    contentItem: Text {
                        text: parent.text
                        color: Theme.fg
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: Theme.colors.surface || Theme.faint
                        border.color: Theme.fg
                        border.width: 1
                    }
                }
            }
        }
    }
}
