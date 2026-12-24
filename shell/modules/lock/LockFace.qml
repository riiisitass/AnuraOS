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
    property var fondo: null                 // FusionSurface de atrás: el recorte sigue su zoom
    readonly property bool moves: !!fondo && fondo.ok
    readonly property real look: moves ? fondo.look * (1 - fondo.unlock) : 0
    property real k: Math.max(0.7, Math.min(1.5, height / 1080))
    readonly property var st: Prefs.lockClockStyle
    readonly property color ink: Prefs.lockTone || "white"
    // lugar y tamaño elegidos arrastrando la hora (Personalizar › Bloqueo o la vista previa)
    property bool edit: false
    property real dragX: -1
    property real dragY: -1
    readonly property real kk: k * Prefs.lockScale
    readonly property real cx: Math.max(hour.width / 2 + 16, Math.min(width - hour.width / 2 - 16, width * (dragX >= 0 ? dragX : Prefs.lockX)))
    readonly property real cy: Math.max(height * 0.02, Math.min(height * 0.8 - box.height * 0.8, height * (dragY >= 0 ? dragY : Prefs.lockY)))
    readonly property real bottomEdge: box.y + hour.y + hour.height * (Prefs.lockTall ? 1.1 : 0.85)
    Item {
        id: box
        x: Math.round(root.cx - root.width / 2); y: Math.round(root.cy)
        width: root.width; height: hour.y + hour.height * 1.35
        // la sombra se calcula solo cuando cambia el texto
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Theme.photoShadow; shadowOpacity: 0.45; shadowBlur: 0.9; blurMax: 32; shadowVerticalOffset: 2 }
        Txt {
            id: day
            anchors.horizontalCenter: parent.horizontalCenter
            width: implicitWidth
            text: Prefs.lockShortDate ? Clock.date : Clock.longDate
            font.pixelSize: Math.round(26 * root.kk); font.weight: Font.DemiBold
            color: Qt.rgba(1, 1, 1, 0.92)
        }
        GlassText {
            id: hour
            anchors.horizontalCenter: parent.horizontalCenter
            y: day.height - Math.round(6 * root.kk)
            width: implicitWidth; height: implicitHeight
            text: Qt.formatTime(Clock.now, "HH:mm")
            font.family: root.st.f; font.pixelSize: Math.round(root.st.s * root.kk)
            font.weight: Prefs.lockWeight > 0 ? Prefs.lockWeight : root.st.w
            // «Cristal»: deja pasar el fondo, con el canto iluminado; «Sólido»: el color pleno
            ink: root.ink
            glass: Prefs.lockGlass; shadow: Prefs.lockGlass
            opacity: Prefs.lockBright
            // dígitos altos: se estiran hacia abajo, sin tocar la fecha
            transform: Scale { origin.y: hour.height * 0.2; yScale: Prefs.lockTall ? 1.32 : 1 }
        }
    }
    // efecto profundidad: el personaje del fondo por delante de la hora. Mismas cuentas que
    // shaders/fusion_anura.frag: 7 % de acercamiento, o se vería corrido
    DepthCut {
        live: root.live && root.visible
        width: root.width; height: root.height
        zoom: 1 + 0.07 * root.look
        fitZoom: root.moves ? 1.07 : 1
        clock: Qt.rect(box.x + hour.x, box.y + hour.y + hour.height * 0.2, hour.width, hour.height * 0.6 * (Prefs.lockTall ? 1.32 : 1))
    }
    // arrastrar la hora la cambia de lugar; doble clic la devuelve al suyo. Va encima del recorte
    MouseArea {
        enabled: root.edit; visible: enabled
        x: box.x + hour.x; y: box.y; width: hour.width; height: root.bottomEdge - box.y
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        hoverEnabled: true; preventStealing: true
        property point from
        property point at
        onPressed: m => { from = mapToItem(root, m.x, m.y); at = Qt.point(root.cx, root.cy) }
        onPositionChanged: m => {
            if (!pressed) return
            const p = mapToItem(root, m.x, m.y)
            const nx = (at.x + p.x - from.x) / root.width
            root.dragX = Math.abs(nx - 0.5) < 0.015 ? 0.5 : Math.max(0, nx)      // se pega al centro
            root.dragY = Math.max(0, (at.y + p.y - from.y) / root.height)
        }
        function drop() {
            if (root.dragX < 0) return
            const nx = root.cx / root.width, ny = root.cy / root.height
            Prefs.set("lockX", Math.round(nx * 1000) / 1000); Prefs.set("lockY", Math.round(ny * 1000) / 1000)
            root.dragX = -1; root.dragY = -1
        }
        onReleased: drop()
        onCanceled: drop()
        onDoubleClicked: { Prefs.set("lockX", 0.5); Prefs.set("lockY", 0.09) }
        Rectangle { anchors { fill: parent; margins: -10 } radius: 20; color: "transparent"; border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.55); visible: parent.containsMouse || parent.pressed }
    }
}
