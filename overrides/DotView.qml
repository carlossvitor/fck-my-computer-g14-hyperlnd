import QtQuick

// Something drawn in dots. The page is 640 dots across and as many down as
// its shape gives, so a view fills whatever screen it is on.
Item {
    required property var screen
    property string here: ""
    property bool live: true
    property bool interactive: true
    property var themeColors: ({})
    readonly property color inkColor: themeColors.art_ink || themeColors.accent || Theme.artInk
    readonly property color paperColor: themeColors.desktop_bg || themeColors.bg || Theme.desktopBg
    readonly property color signalColor: themeColors.red || Theme.signal
    readonly property color labelBackground: themeColors.bg || Theme.bg
    readonly property color labelForeground: themeColors.fg || Theme.fg
    readonly property color labelDim: themeColors.dim || Theme.dim
    readonly property real u: Theme.unit(screen)
    readonly property int cols: 640
    readonly property int rows: Math.max(1, Math.round(cols * height / Math.max(1, width)))
    readonly property real dot: width / cols
    readonly property size dots: Qt.size(cols, rows)
}
