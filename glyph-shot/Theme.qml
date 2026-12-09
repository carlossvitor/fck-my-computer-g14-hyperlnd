pragma Singleton
import QtQuick
import Quickshell

// Glyph's default dark palette, kept local to its standalone screenshot tool.
Singleton {
    readonly property color bg: "#000000"
    readonly property color s1: "#0e0e0e"
    readonly property color s2: "#1a1a1a"
    readonly property color s3: "#2a2a2a"
    readonly property color mute: "#4a4a4a"
    readonly property color grey: "#8c8c8c"
    readonly property color fg: "#f2f2f2"
    readonly property color ink: bg
    readonly property color accent: "#d71921"
    readonly property color nothingRed: "#d71921"
    readonly property color glow: Qt.rgba(1, 1, 1, 0.6)
    readonly property string dot: "Doto"
    readonly property string ui: "Space Grotesk"
    readonly property string mono: "Space Mono"
    readonly property real s: {
        const sc = Quickshell.screens[0];
        return sc ? Math.min(sc.width / 1920, sc.height / 1080) : 1;
    }
    readonly property int t: 350
    readonly property var glide: [0.25, 1, 0.5, 1, 1, 1]
    function fade(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    function corner(px) { return px; }
    function hex(c) { return c.toString().slice(1, 7).toUpperCase(); }
}
