pragma Singleton
import QtQuick

// Folio is the only face in this snapshot. The Hyprland session keeps its
// borders and gaps in its own config, so view changes need no Sway reload.
QtObject {
    function wear(face: string): void {
        Desktop.refresh();
    }
}
