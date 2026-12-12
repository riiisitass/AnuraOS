import QtQuick
import "../theme"

// Íconos de línea propios (SVG en el código): no dependen de ninguna fuente ni
// paquete de íconos. El color se inyecta en el SVG, así siguen a Theme.isDark.
//
//   Icon { name: "wifi"; size: Theme.iconSize }
Item {
    id: root

    property string name: "wifi"
    property int size: Theme.iconSize
    property color color: Theme.textPrimary
    property real strokeWidth: 1.8

    implicitWidth: size
    implicitHeight: size

    // Trazos en una grilla de 24×24 (stroke, sin relleno)
    readonly property var paths: ({
        "wifi":       "M2.5 8.8a14 14 0 0 1 19 0M5.6 12.2a9.5 9.5 0 0 1 12.8 0M8.8 15.5a5 5 0 0 1 6.4 0M12 19.2h.01",
        "wifi-off":   "M2.5 8.8a14 14 0 0 1 19 0M5.6 12.2a9.5 9.5 0 0 1 12.8 0M8.8 15.5a5 5 0 0 1 6.4 0M12 19.2h.01M3 3l18 18",
        "offline":    "M5.6 12.2a9.5 9.5 0 0 1 12.8 0M8.8 15.5a5 5 0 0 1 6.4 0M12 19.2h.01",
        "wired":      "M9 3h6v5H9zM12 8v5M5 13h14M5 13v3M19 13v3M3 16h4v5H3zM17 16h4v5h-4z",
        "bluetooth":  "M7 7l10 10-5 5V2l5 5L7 17",
        "bluetooth-off": "M7 7l10 10-5 5V2l5 5-2 2M3 3l18 18",
        "volume":     "M4 9h4l5-4v14l-5-4H4zM16.5 8.5a5 5 0 0 1 0 7M19.2 5.8a9 9 0 0 1 0 12.4",
        "volume-low": "M4 9h4l5-4v14l-5-4H4zM16.5 8.5a5 5 0 0 1 0 7",
        "volume-off": "M4 9h4l5-4v14l-5-4H4zM17 9.5l5 5M22 9.5l-5 5",
        "bell":       "M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 20.5a2.2 2.2 0 0 0 4 0",
        "power":      "M12 3v8M6.3 6.6a8 8 0 1 0 11.4 0",
        "bolt":       "M13 2L5 13h6l-1 9 8-11h-6z"
    })

    function _svg() {
        // Qt SVG (perfil Tiny) no entiende rgba(): color en hex + stroke-opacity
        const hex = v => ("0" + Math.round(v * 255).toString(16)).slice(-2)
        const c = "#" + hex(color.r) + hex(color.g) + hex(color.b)
        return "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" + c
             + "' stroke-opacity='" + color.a.toFixed(3)
             + "' stroke-width='" + strokeWidth + "' stroke-linecap='round' stroke-linejoin='round'>"
             + "<path d='" + (paths[name] || "") + "'/></svg>"
    }

    Image {
        anchors.fill: parent
        source: "data:image/svg+xml;utf8," + encodeURIComponent(root._svg())
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        smooth: true
        cache: true
    }
}
