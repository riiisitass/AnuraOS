import QtQuick
import QtQuick.Effects
import Quickshell
import "../theme"
import "../services"

// Ícono del shell. Primero busca en el tema WhiteSur (shell.qml fija
// `//@ pragma IconTheme WhiteSur-dark`); si el tema no lo tiene, dibuja un
// trazo propio (SVG en el código) con el color del Theme.
//
//   Icon { name: "wifi" }                 // nombre del shell → WhiteSur simbólico
//   Icon { themeName: "steam"; size: 40 } // cualquier ícono del tema, a color
Item {
    id: root

    property string name: ""
    property string themeName: themeNames[name] ?? ""
    property int size: Theme.iconSize
    property color color: Theme.textPrimary
    // teñir un ícono del tema con `color` (los simbólicos de WhiteSur vienen en blanco); efecto estático, sin animar
    property bool tinted: false
    property real strokeWidth: 1.8

    implicitWidth: size
    implicitHeight: size

    // Nombres del shell → íconos simbólicos de WhiteSur
    readonly property var themeNames: ({
        "wifi":          "network-wireless-signal-excellent-symbolic",
        "wifi-off":      "network-wireless-offline-symbolic",
        "offline":       "network-offline-symbolic",
        "wired":         "network-wired-symbolic",
        "bluetooth":     "bluetooth-active-symbolic",
        "bluetooth-off": "bluetooth-disabled-symbolic",
        "volume":        "audio-volume-high-symbolic",
        "volume-low":    "audio-volume-low-symbolic",
        "volume-off":    "audio-volume-muted-symbolic",
        "bell":          "notification-symbolic",
        "power":         "system-shutdown-symbolic",
        "search":        "system-search-symbolic",
        "lock":          "system-lock-screen-symbolic",
        "suspend":       "system-suspend-symbolic",
        "reboot":        "system-reboot-symbolic",
        "copy":          "edit-copy-symbolic",
        "terminal":      "utilities-terminal-symbolic",
        "close":         "window-close-symbolic",
        "clear":         "edit-clear-all-symbolic",
        "refresh":       "view-refresh-symbolic",
        "settings":      "preferences-system-symbolic",
        "send":          "go-up-symbolic",
        "pin":           "view-pin-symbolic",
        "expand":        "sidebar-show-right-symbolic",
        "speaker":       "audio-speakers-symbolic",
        "headphones":    "audio-headphones-symbolic",
        "wifi-device":   "network-wireless-symbolic"
    })

    // Carpeta de cada simbólico (igual en WhiteSur-dark y WhiteSur-light; comprobado en la VM).
    // Con ruta real se puede elegir la variante según Theme.isDark: dark trae glifos
    // claros (#f2f2f2) y light, oscuros (#363636).
    readonly property var symbolicDirs: ({
        "network-wireless-signal-excellent-symbolic": "status/22",
        "network-wireless-offline-symbolic": "status/22",
        "network-offline-symbolic":          "status/22",
        "network-wired-symbolic":            "devices/symbolic",
        "bluetooth-active-symbolic":         "status/22",
        "bluetooth-disabled-symbolic":       "status/24",
        "audio-volume-high-symbolic":        "status/22",
        "audio-volume-low-symbolic":         "status/22",
        "audio-volume-muted-symbolic":       "status/16",
        "notification-symbolic":             "status/16",
        "system-shutdown-symbolic":          "actions/16",
        "system-search-symbolic":            "actions/symbolic",
        "system-lock-screen-symbolic":       "actions/16",
        "system-suspend-symbolic":           "actions/22",
        "system-reboot-symbolic":            "actions/16",
        "edit-copy-symbolic":                "actions/16",
        "utilities-terminal-symbolic":       "apps/22",
        "window-close-symbolic":             "actions/symbolic",
        "edit-clear-all-symbolic":           "actions/symbolic",
        "view-refresh-symbolic":             "actions/22",
        "preferences-system-symbolic":       "apps/22",
        "go-up-symbolic":                    "actions/24",
        "mail-send-symbolic":                "actions/symbolic",
        "view-pin-symbolic":                 "actions/symbolic",
        "sidebar-show-right-symbolic":       "actions/symbolic",
        "audio-speakers-symbolic":           "devices/symbolic",
        "audio-headphones-symbolic":         "devices/symbolic",
        "network-wireless-symbolic":         "devices/symbolic"
    })
    function _symbolicDir(n) {
        if (symbolicDirs[n]) return symbolicDirs[n]
        if (n.startsWith("battery-level-")) return "status/symbolic"
        return ""
    }

    // Simbólico conocido → archivo de la variante; resto (apps a color) → tema del sistema.
    // La variante sale del brillo del color pedido, no del modo: glifo claro → WhiteSur-dark
    // (trazos blancos), glifo oscuro → WhiteSur-light. Así un ícono blanco sobre un botón
    // de acento sigue blanco en modo claro.
    // El rojo de las opciones que borran contaba como «oscuro» y salía gris sobre el menú oscuro: ese se tiñe siempre.
    readonly property bool _danger: Qt.colorEqual(color, Theme.error)
    readonly property bool _lightGlyph: _danger || (0.299 * color.r + 0.587 * color.g + 0.114 * color.b) > 0.5
    readonly property string _variant: _lightGlyph ? "WhiteSur-dark" : "WhiteSur-light"
    readonly property string _themePath: {
        if (!themeName) return ""
        const ov = IconIndex.override(themeName)
        if (ov) return ov
        const d = _symbolicDir(themeName)
        if (d) return "file:///usr/share/icons/" + _variant + "/" + d + "/" + themeName + ".svg"
        const p = Quickshell.iconPath(themeName, true)
        // simbólico: archivo de la variante que contrasta, desde el índice de WhiteSur
        if (themeName.endsWith("-symbolic") && !_variantFailed) { const f = IconIndex.path(themeName, _lightGlyph); if (f) return f }
        // app sin ícono en el tema (paquetes buscados en la Tienda): ícono genérico, nunca un hueco vacío
        return p || (themeName.endsWith("-symbolic") ? "" : IconIndex.app(themeName) || Quickshell.iconPath("application-x-executable", true))
    }
    // la otra variante no siempre tiene el archivo en la misma carpeta: si falla, la del sistema
    property int _try: 0
    readonly property bool _variantFailed: _try >= 1
    onThemeNameChanged: _try = 0
    on_VariantChanged: _try = 0

    // Respaldo: trazos propios en una grilla de 24×24 (stroke, sin relleno)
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
        "bolt":       "M13 2L5 13h6l-1 9 8-11h-6z",
        "search":     "M10.5 4a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM15.5 15.5L20.5 20.5"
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
        source: root._themePath !== "" ? root._themePath
              : root.paths[root.name] ? "data:image/svg+xml;utf8," + encodeURIComponent(root._svg())
              : ""
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        onStatusChanged: if (status === Image.Error && root._try < 1) root._try++
        // Los simbólicos de WhiteSur vienen en un solo color: el estado apagado se marca con opacidad
        opacity: root._themePath !== "" ? root.color.a : 1
        layer.enabled: (root.tinted || root._danger) && root._themePath !== ""
        layer.effect: MultiEffect { colorization: 1.0; colorizationColor: root.color; brightness: 0.35 }
    }
}
