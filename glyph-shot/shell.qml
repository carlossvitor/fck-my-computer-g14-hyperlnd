import Quickshell
import Quickshell.Hyprland
import "shot"

// Only Glyph's screenshot tool runs beside Folio; its bar and launcher do not.
ShellRoot {
    Shot { id: shot }
    GlobalShortcut {
        appid: "glyph-shot"
        name: "shot"
        description: "Glyph screenshot"
        onPressed: shot.open()
    }
}
