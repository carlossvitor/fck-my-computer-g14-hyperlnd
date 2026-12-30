pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic
import Quickshell
import Quickshell.Io
import "platform"

Surface {
    id: sheet
    layer: "overlay"
    keyboard: ShellState.keys
    screen: ShellState.focusedScreen
    readonly property real u: Theme.unit(screen)
    property var bindings: []
    property string loadError: ""
    readonly property var modifiers: [
        [64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"],
        [128, "Mod5"], [32, "Mod3"], [16, "Mod2"], [2, "Caps"]
    ]
    readonly property var contextualHelp: [
        {
            name: "asking",
            rows: [["↵", "Do it"], ["↑ ↓", "Choose another answer"], ["tab", "What you copied, and back"], ["1 – 9", "Go to that desk, before anything is typed"], ["=", "Arithmetic; Enter copies the answer"], ["esc", "Never mind"]]
        },
        {
            name: "the top line",
            rows: [["click a desk", "Go there"], ["click the song", "Pause or play"], ["right, middle click", "Next track, last track"], ["click the tray", "The application; right click for its menu"], ["scroll the volume", "Louder, quieter; click to mute"]]
        },
        {
            name: "the bottom line",
            rows: [["click the time", "A calendar"], ["click missed", "What went by"], ["click quiet", "Hold notifications back"]]
        },
        {
            name: "orbit",
            rows: [["click a body", "Go to that desk"], ["drag one onto another", "Its windows move in with the other's"]]
        },
        {
            name: "dial",
            rows: [["outer ring", "The hours, and the daylight"], ["middle ring", "Which desk, when. Hover to read, click to go"], ["inner ring", "The track. Click to move through it"], ["scroll", "Earlier days"]]
        },
        {
            name: "numeral",
            rows: [["pointer", "It comes apart, and forms again"]]
        },
        {
            name: "plate",
            rows: [["drag a point", "Move where the rings come from"], ["click", "Another plate"]]
        },
        {
            name: "words",
            rows: [["click a line", "Go to that line of the song"]]
        }
    ]
    readonly property var entries: {
        const rows = bindings.slice();
        for (const part of contextualHelp) {
            for (const row of part.rows)
                rows.push({ keys: row[0], action: row[1], group: part.name });
        }
        return rows;
    }
    readonly property var visibleEntries: entries.filter(entry =>
        (entry.keys + " " + entry.action + " " + entry.group).toLowerCase().includes(query.text.trim().toLowerCase()))

    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.alpha(Theme.bg, 0.96)
    visible: ShellState.keys

    onVisibleChanged: {
        if (!visible) return;
        query.clear();
        list.positionViewAtBeginning();
        query.forceActiveFocus();
        reader.running = true;
    }

    Process {
        id: reader
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            id: output
        }
        onExited: (code, status) => {
            try {
                if (code !== 0) throw new Error("hyprctl");
                sheet.bindings = JSON.parse(output.text).filter(bind => !bind.mouse).map(bind => {
                    const keys = sheet.modifiers.filter(mod => bind.modmask & mod[0]).map(mod => mod[1]);
                    keys.push(bind.key || ("Keycode " + bind.keycode));
                    return {
                        keys: keys.join(" + "),
                        action: bind.description || [bind.dispatcher, bind.arg].filter(Boolean).join(" "),
                        group: bind.submap || "Hyprland"
                    };
                });
                sheet.loadError = "";
            } catch (error) {
                sheet.loadError = "Could not read Hyprland shortcuts.";
            }
        }
    }

    Column {
        width: Math.min(parent.width - 64 * sheet.u, 980 * sheet.u)
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.08
        spacing: 12 * sheet.u

        Text {
            text: "Keyboard Shortcuts"
            color: Theme.fg
            font.family: Theme.serif
            font.pixelSize: 36 * sheet.u
        }
        Basic.TextField {
            id: query
            width: parent.width
            placeholderText: "Search by key or action"
            color: Theme.fg
            placeholderTextColor: Theme.dim
            font.family: Theme.mono
            font.pixelSize: 16 * sheet.u
            background: Rectangle { color: Theme.bg; border.color: Theme.dim }
            Keys.onEscapePressed: ShellState.keys = false
        }
        Text {
            visible: sheet.loadError.length > 0 || sheet.visibleEntries.length === 0
            text: sheet.loadError || "No shortcuts found."
            color: Theme.dim
            font.family: Theme.mono
        }
        ListView {
            id: list
            width: parent.width
            height: sheet.height * 0.68
            model: sheet.visibleEntries
            clip: true
            spacing: 4 * sheet.u
            Basic.ScrollBar.vertical: Basic.ScrollBar {}
            delegate: Item {
                id: row
                required property var modelData
                width: list.width - 14 * sheet.u
                height: 28 * sheet.u
                Text {
                    id: chord
                    width: row.width * 0.39
                    anchors.verticalCenter: parent.verticalCenter
                    text: (row.modelData.group === "Hyprland" ? "" : row.modelData.group + "  ·  ") + row.modelData.keys
                    color: Theme.fg
                    font.family: Theme.mono
                    font.pixelSize: 14 * sheet.u
                    elide: Text.ElideRight
                }
                Text {
                    anchors { left: chord.right; right: parent.right; verticalCenter: parent.verticalCenter }
                    text: row.modelData.action
                    color: Theme.dim
                    font.family: Theme.serif
                    font.pixelSize: 17 * sheet.u
                    elide: Text.ElideRight
                }
            }
        }
    }
}
