pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "platform"

QtObject {
    id: root
    property bool asking: false
    property string about: "anything"
    property var screen: null
    property bool locked: false
    property bool keys: false
    property bool stayAwake: false
    property var menuItem: null
    property var menuScreen: null
    property real menuX: 0
    function openMenu(item, onScreen, x: real): void {
        asking = false;
        menuScreen = onScreen;
        menuX = x;
        menuItem = item;
    }
    readonly property var dynamicViews: ["orbit", "dial", "numeral", "plate", "words"]
    readonly property var views: dynamicViews.concat(Theme.wallpaper ? ["wallpaper"] : [])
    readonly property string view: views.includes(Theme.appearance.view) ? Theme.appearance.view : "orbit"
    readonly property string dynamicView: view !== "wallpaper" ? view : (dynamicViews.includes(Theme.appearance.dynamic_view) ? Theme.appearance.dynamic_view : "orbit")
    function show(name: string): void {
        if (name === "dynamic") name = dynamicView;
        let at = views.indexOf(view);
        if (name === "next")
            at = (at + 1) % views.length;
        else if (name === "prev")
            at = (at + views.length - 1) % views.length;
        else if (views.includes(name))
            at = views.indexOf(name);
        else
            return;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/folio-theme", "background", views[at]]);
    }
    // Which face the shell wears. A face is a whole look over the same workings:
    // to add one, name it here and load it in shell.qml.
    readonly property var faces: ["folio"]
    property string face: "folio"
    function wear(name: string): void {
        const next = name === "next" ? faces[(faces.indexOf(face) + 1) % faces.length] : name;
        if (!faces.includes(next) || next === face)
            return;
        face = next;
        faceFile.setText(face);
    }
    property FileView faceFile: FileView {
        path: Quickshell.statePath("face")
        printErrors: false
        atomicWrites: true
        onLoaded: {
            const kept = text().trim();
            if (root.faces.includes(kept))
                root.face = kept;
        }
    }
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Desktop.focusedOutput) || Quickshell.screens[0]
    function ask(what: string): void {
        if (asking && about === what) {
            asking = false;
            return;
        }
        about = what;
        keys = false;
        menuItem = null;
        if (asking)
            return;
        screen = focusedScreen;
        asking = true;
    }
    function close(): void {
        asking = false;
    }
    signal missedWanted(var onScreen)
    function showMissed(onScreen): void {
        missedWanted(onScreen);
    }
    property IpcHandler ipc: IpcHandler {
        target: "shell"
        function launcher(): void {
            root.ask("anything");
        }
        function clipboard(): void {
            root.ask("clipboard");
        }
        function lock(): void {
            root.asking = false;
            root.menuItem = null;
            root.locked = true;
        }
        function unlock(): void {
            root.locked = false;
        }
        function close(): void {
            root.close();
        }
        function view(name: string): void {
            root.show(name);
        }
        function face(name: string): void {
            root.wear(name);
        }
        function keys(): void {
            root.asking = false;
            root.menuItem = null;
            root.keys = !root.keys;
        }
    }
}
