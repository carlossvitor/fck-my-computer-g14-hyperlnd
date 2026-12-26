pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "platform"

QtObject {
    id: root
    property var colors: ({})
    property var appearance: ({})
    property var who: ({})
    readonly property color bg: colors.bg || "#0d0d0e"
    readonly property color fg: colors.fg || "#e6e1d5"
    readonly property color dim: colors.dim || "#8b877d"
    readonly property color faint: colors.surface_alt || "#343330"
    readonly property color signal: colors.red || "#ff4a2b"
    readonly property color accent: colors.accent || fg
    readonly property color artInk: colors.art_ink || accent
    readonly property color surface: colors.surface || bg
    readonly property color desktopBg: colors.desktop_bg || bg
    readonly property string wallpaper: appearance.wallpaper_uri || ""
    readonly property var themes: appearance.themes || []
    readonly property string mono: "Departure Mono"
    readonly property string serif: "Newsreader"
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
    // How often things on the page move on, in milliseconds, and how far that is
    // in seconds.
    readonly property int tick: 80
    readonly property real step: tick / 1000
    function unit(screen): real {
        return screen ? Math.min(1, screen.height / 1440) : 1;
    }
    function small(screen): int {
        return !screen || screen.height >= 1300 ? 22 : 11;
    }
    function folioLabelScale(screen): real {
        if (screen?.name !== "eDP-1")
            return 1;
        const scale = Hyprland.monitors.values.find(monitor => monitor.name === screen.name)?.scale ?? 2;
        return scale > 0 ? 2 / scale : 1;
    }
    function folioLabelSize(screen): int {
        const factor = folioLabelScale(screen);
        const large = !screen || screen.height / factor >= 1300;
        return Math.round((large ? 22 : 11) * factor);
    }
    property FileView palette: FileView {
        path: root.configHome + "/quickshell/folio/colors.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.colors = JSON.parse(text());
            } catch (error) {
                console.warn("Folio palette:", error);
            }
        }
    }
    property FileView appearanceFile: FileView {
        path: root.configHome + "/folio/appearance.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.appearance = JSON.parse(text());
            } catch (error) {
                console.warn("Folio appearance:", error);
            }
        }
    }
    property FileView whoFile: FileView {
        path: root.configHome + "/quickshell/folio/who.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.who = JSON.parse(text());
            } catch (error) {
                console.warn("Folio who:", error);
            }
        }
    }
}

