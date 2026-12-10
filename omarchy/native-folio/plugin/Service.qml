pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Runs in omarchy-shell. It does not start a second Quickshell instance.
Item {
    id: root
    property string omarchyPath: ""
    property var shell: null
    property var manifest: null
    property var pluginRegistry: null
    property var barWidgetRegistry: null
    readonly property var views: ["words", "orbit", "dial", "numeral", "plate"]
    property string view: "words"

    function show(name: string): void {
        if (views.indexOf(name) < 0)
            return;
        view = name;
        viewFile.setText(name);
    }
    function next(): void {
        show(views[(views.indexOf(view) + 1) % views.length]);
    }
    function previous(): void {
        show(views[(views.indexOf(view) + views.length - 1) % views.length]);
    }

    FileView {
        id: viewFile
        path: Quickshell.statePath("folio-native-view")
        printErrors: false
        onLoaded: {
            const saved = text().trim();
            if (root.views.indexOf(saved) >= 0)
                root.view = saved;
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: DesktopView {
            required property var modelData
            targetScreen: modelData
            mode: root.view
            onSelected: name => root.show(name)
        }
    }

    IpcHandler {
        target: "carlos.folio-views"
        function next(): void { root.next(); }
        function previous(): void { root.previous(); }
        function show(name: string): void { root.show(name); }
    }
}
