import QtQuick

// The Folio Quickshell instance draws the real bar. An Item creates no layer.
Item {
    property string omarchyPath: ""
    property var barConfig: ({})
    property var barWidgetRegistry: null
    property var pluginRegistry: null
    property var shell: null
    property var manifest: null
}
