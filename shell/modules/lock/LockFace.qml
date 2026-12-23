import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Símbolo, hora y fecha del bloqueo. Los comparten la cortina, el bloqueo y la vista previa
// (mismo lugar en los tres: el paso de uno a otro no salta). `k` lo achica para la miniatura.
Item {
    id: root
    property real k: 1
    readonly property var st: Prefs.lockClockStyle
    readonly property color auto: Theme.isDark ? "white" : "#11151E"
    readonly property color ink: Prefs.lockTone === "" ? auto : Prefs.lockTone
    readonly property bool crystal: Prefs.lockGlass
    Image {
        x: 116 * root.k; y: root.height / 2 - (Prefs.lockTall ? 404 : 352) * root.k
        width: 64 * root.k; height: width
        source: Qt.resolvedUrl("../../assets/anura-bloqueo-" + (Theme.isDark ? "noche" : "dia") + ".png")
        sourceSize: Qt.size(128, 128); smooth: true
    }
    Txt {
        id: hour
        x: 120 * root.k; y: root.height / 2 - 200 * root.k - height / 2
        width: implicitWidth
        text: Qt.formatTime(Clock.now, "HH:mm")
        font.family: root.st.f; font.pixelSize: Math.round(root.st.s * root.k)
        font.weight: Prefs.lockWeight > 0 ? Prefs.lockWeight : root.st.w
        font.features: { "tnum": 1 }
        // «Cristal»: relleno translúcido con un canto fino; «Sólido»: el color pleno
        color: root.crystal ? Qt.alpha(root.ink, 0.42) : root.ink
        style: root.crystal ? Text.Outline : Text.Normal
        styleColor: Qt.alpha(root.ink, 0.35)
        opacity: Prefs.lockBright
        // dígitos altos: se estiran hacia arriba desde su base, sin tocar la fecha
        transform: Scale { origin.y: hour.height * 0.8; yScale: Prefs.lockTall ? 1.32 : 1 }
    }
    Txt {
        id: day
        // blanco o tinta según lo que hay justo detrás (bosque oscuro en un fondo claro, cielo…)
        readonly property bool overLight: !Theme.isDark && Wallpaper.lightAt(124, (root.height / 2 - 90 * root.k) / root.k - 15, 340, 30)
        x: 124 * root.k; y: root.height / 2 - 90 * root.k - height / 2
        width: implicitWidth
        text: Prefs.lockShortDate ? Clock.date : Clock.longDate
        font.pixelSize: Math.round(29 * root.k)
        font.weight: Theme.isDark ? Font.Normal : Font.DemiBold
        color: Theme.isDark ? Theme.textSecondary : overLight ? "#11151E" : "white"
        style: Theme.isDark ? Text.Normal : Text.Raised
        styleColor: overLight ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0, 0, 0, 0.45)
    }
}
