import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../../services"

// Fecha y hora del bloqueo, arriba al centro, en la zona despejada del cielo. Las comparten la
// cortina, el bloqueo y la vista previa (mismo lugar en los tres: el paso de uno a otro no salta).
// Siempre en claro con sombra suave: sobre un cielo de día se lee mejor que en tinta oscura.
Item {
    id: root
    property bool live: true                 // la cortina existe siempre: solo carga el recorte cuando baja
    property var fondo: null                 // FusionSurface de atrás: el recorte sigue su zoom y su paralaje
    readonly property bool moves: !!fondo && fondo.ok
    readonly property real look: moves ? fondo.look * (1 - fondo.unlock) : 0
    property real k: Math.max(0.7, Math.min(1.5, height / 1080))
    readonly property var st: Prefs.lockClockStyle
    readonly property color ink: Prefs.lockTone || "white"
    readonly property real bottomEdge: box.y + hour.y + hour.height * (Prefs.lockTall ? 1.1 : 0.85)
    Item {
        id: box
        y: root.height * 0.09
        width: root.width; height: hour.y + hour.height * 1.35
        // la sombra se calcula solo cuando cambia el texto
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#0A1830"; shadowOpacity: 0.45; shadowBlur: 0.9; blurMax: 32; shadowVerticalOffset: 2 }
        Txt {
            id: day
            anchors.horizontalCenter: parent.horizontalCenter
            width: implicitWidth
            text: Prefs.lockShortDate ? Clock.date : Clock.longDate
            font.pixelSize: Math.round(26 * root.k); font.weight: Font.DemiBold
            color: Qt.rgba(1, 1, 1, 0.92)
        }
        Txt {
            id: hour
            anchors.horizontalCenter: parent.horizontalCenter
            y: day.height - Math.round(6 * root.k)
            width: implicitWidth
            text: Qt.formatTime(Clock.now, "HH:mm")
            font.family: root.st.f; font.pixelSize: Math.round(root.st.s * root.k)
            font.weight: Prefs.lockWeight > 0 ? Prefs.lockWeight : root.st.w
            // «Cristal»: deja pasar el fondo y conserva un canto claro; «Sólido»: el color pleno
            color: Prefs.lockGlass ? Qt.alpha(root.ink, 0.58) : root.ink
            style: Prefs.lockGlass ? Text.Outline : Text.Normal
            styleColor: Qt.alpha(root.ink, 0.3)
            opacity: Prefs.lockBright
            // dígitos altos: se estiran hacia abajo, sin tocar la fecha
            transform: Scale { origin.y: hour.height * 0.2; yScale: Prefs.lockTall ? 1.32 : 1 }
        }
    }
    // efecto profundidad: el personaje del fondo por delante de la hora. Mismas cuentas que
    // shaders/fusion_anura.frag: 7 % de acercamiento y 0,8 % de paralaje, o se vería corrido
    DepthCut {
        live: root.live && root.visible
        width: root.width; height: root.height
        zoom: 1 + 0.07 * root.look
        fitZoom: root.moves ? 1.07 : 1
        x: root.moves && !Fusion.lowPower ? -root.fondo.mouse.x * 0.008 * root.look * zoom * width : 0
        y: root.moves && !Fusion.lowPower ? -root.fondo.mouse.y * 0.008 * root.look * zoom * height : 0
        clock: Qt.rect(hour.x, box.y + hour.y + hour.height * 0.2, hour.width, hour.height * 0.6 * (Prefs.lockTall ? 1.32 : 1))
    }
}
