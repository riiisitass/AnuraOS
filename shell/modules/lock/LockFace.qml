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
    // Dos posturas: en reposo la hora es enorme y, en los fondos de lago, asoma detrás de las montañas; al despertar
    // sube y se achica a su lugar de siempre. Si se la movió o cambió de tamaño a mano, se queda donde la dejaron.
    property bool awake: true
    readonly property bool custom: Prefs.lockX !== 0.5 || Prefs.lockY !== 0.09 || Prefs.lockScale !== 1 || dragX >= 0
    // 0 a 1: cuánto tapa el fondo otra cosa (los colores del álbum). Lo que sale de la foto se va con ella
    property real veil: 0
    readonly property bool still: custom || Prefs.lockClassic || (Depth.ready && !Depth.hasCrest)     // sin postura de reposo
    readonly property real grow: still ? 1 : (Depth.hasCrest ? 2 : 1.4) / (Prefs.lockTall ? 1.32 : 1)
    property real p: awake || still ? 1 : 0
    Behavior on p { enabled: !Prefs.calm; NumberAnimation { duration: Motion.setupIntro / 2; easing.type: Easing.OutQuint } }
    function mix(a, b) { return a + (b - a) * p }
    // altura de las cumbres en esta pantalla: el fondo la llena recortándose y el bloqueo lo acerca un 7 %
    readonly property real ridgeY: 0.5 + (Depth.ridge - 0.5) * Math.max(1, width * 9 / 16 / Math.max(1, height)) * (1 + 0.07 * look)
    readonly property real tall: Prefs.lockTall ? 1.32 : 1
    TextMetrics { id: tm; font: hour.font; text: "08" }
    FontMetrics { id: fm; font: hour.font }
    readonly property real base: hour.height * 0.2 + (fm.ascent - hour.height * 0.2) * tall      // línea de base, ya estirada
    readonly property real capTop: hour.height * 0.2 + (fm.ascent + tm.tightBoundingRect.y - hour.height * 0.2) * tall
    readonly property real hw: hour.width / grow          // medidas de la hora despierta
    readonly property real hh: hour.height / grow
    readonly property real cx: Math.max(hw / 2 + 16, Math.min(width - hw / 2 - 16, width * (dragX >= 0 ? dragX : Prefs.lockX)))
    readonly property real cy: Math.max(height * 0.02, Math.min(height * 0.8 - (day.height + hh * 1.35) * 0.8, height * (dragY >= 0 ? dragY : Prefs.lockY)))
    readonly property real upY: cy + day.height - Math.round(6 * kk)
    readonly property real restY: (Depth.hasCrest ? ridgeY + 0.012 : 0.47) * height - base
    readonly property real bottomEdge: upY + hh * (Prefs.lockTall ? 1.1 : 0.85)      // despierta: lo que respetan la foto y la música
    readonly property real s: mix(1, 1 / grow)
    component Shade: MultiEffect { shadowEnabled: true; shadowColor: Theme.photoShadow; shadowOpacity: 0.45; shadowBlur: 0.9; blurMax: 32; shadowVerticalOffset: 2 }

    GlassText {
        id: hour
        x: Math.round(root.cx - width / 2)
        y: root.mix(root.restY, root.upY)
        width: implicitWidth; height: implicitHeight
        text: Clock.hm(Clock.now, false, true)
        font.family: root.st.f; font.pixelSize: Math.round(root.st.s * root.kk * root.grow)
        font.weight: Prefs.lockWeight > 0 ? Prefs.lockWeight : root.st.w
        font.letterSpacing: root.still ? 0 : -font.pixelSize * 0.025
        // «Cristal»: deja pasar el fondo, con el canto iluminado; «Sólido»: el color pleno
        ink: root.ink
        glass: Prefs.lockGlass; shadow: Prefs.lockGlass
        opacity: Prefs.lockBright
        layer.enabled: !Prefs.lockGlass
        layer.smooth: true
        layer.effect: Shade {}
        // dígitos altos: se estiran hacia abajo, sin tocar la fecha
        transform: [Scale { origin.y: hour.height * 0.2; yScale: root.tall }, Scale { origin.x: hour.width / 2; xScale: root.s; yScale: root.s }]
    }
    // las montañas, delante de la hora: la misma foto, calzada con el fondo
    Image {
        width: root.width; height: root.height
        visible: root.live && root.visible && Depth.hasCrest && !root.custom && !Prefs.lockClassic
        source: visible ? Depth.crest : ""
        opacity: 1 - root.veil
        sourceSize.width: Math.min(2560, Math.ceil(root.width * Screen.devicePixelRatio * 1.07))
        fillMode: Image.PreserveAspectCrop; asynchronous: false; mipmap: true
        scale: 1 + 0.07 * root.look
        x: root.moves && !Fusion.lowPower ? -root.fondo.mouse.x * 0.008 * root.look * width : 0
        y: root.moves && !Fusion.lowPower ? -root.fondo.mouse.y * 0.008 * root.look * height : 0
    }
    Column {
        id: head
        x: Math.round(root.cx - width / 2)
        y: root.mix(root.restY + root.capTop - 34 * root.k - height, root.cy)
        width: Math.max(day.width, info.width)
        spacing: Math.round(6 * root.k)
        layer.enabled: true
        layer.effect: Shade {}
        Txt {
            id: day
            anchors.horizontalCenter: parent.horizontalCenter
            width: implicitWidth
            text: { const d = Prefs.lockShortDate ? Clock.date : Clock.longDate; return d.charAt(0).toUpperCase() + d.slice(1) }
            font.pixelSize: Math.round(26 * root.kk); font.weight: Font.DemiBold
            color: Qt.rgba(1, 1, 1, 0.92)
        }
        // lo que conviene saber de un vistazo: el tiempo, lo próximo que pediste recordar y la batería
        Row {
            id: info
            readonly property color tone: Qt.rgba(1, 1, 1, 0.86)
            readonly property int px: Math.max(14, Math.round(19 * root.k))
            readonly property var next: Clock.now && Ribbit.reminders.filter(r => r.at > Date.now() && r.at < Date.now() + 86400000).sort((a, b) => a.at - b.at)[0]
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.round(18 * root.k)
            opacity: root.still ? 0 : 1 - Math.min(1, root.p * 2); visible: opacity > 0
            component Bit: Row {
                id: bit
                property string icon: ""
                property string text: ""
                spacing: Math.round(6 * root.k)
                Icon { visible: bit.icon !== ""; anchors.verticalCenter: parent.verticalCenter; themeName: bit.icon; size: info.px; color: info.tone }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 360 * root.k); elide: Text.ElideRight; text: bit.text; color: info.tone; font.pixelSize: info.px; font.weight: Font.Medium; font.features: { "tnum": 1 } }
            }
            Bit { visible: Weather.temp !== ""; icon: Weather.icon; text: Weather.temp }
            // con los mensajes ocultos, el recordatorio tampoco dice de qué es
            Bit { visible: !!info.next; icon: "alarm-symbolic"; text: info.next ? (Prefs.lockNotifs === "todo" ? info.next.text : "Recordatorio") + ", " + Ribbit.whenLabel(info.next.at) : "" }
            Row {
                visible: SystemStatus.hasBattery; spacing: Math.round(6 * root.k)
                BatteryGlyph { anchors.verticalCenter: parent.verticalCenter; size: Math.round(info.px * 0.8); level: SystemStatus.battery; charging: SystemStatus.charging; color: info.tone }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Math.round(SystemStatus.battery * 100) + " %"; color: info.tone; font.pixelSize: info.px; font.weight: Font.Medium; font.features: { "tnum": 1 } }
            }
        }
    }
    // efecto profundidad: el personaje del fondo por delante de la hora. Mismas cuentas que
    // shaders/fusion_anura.frag: 7 % de acercamiento, o se vería corrido
    Item { anchors.fill: parent; opacity: 1 - root.veil
    DepthCut {
        live: root.live && root.visible && !Depth.hasCrest
        width: root.width; height: root.height
        zoom: 1 + 0.07 * root.look
        fitZoom: root.moves ? 1.07 : 1
        clock: Qt.rect(root.cx - root.hw / 2, root.upY + root.hh * 0.2, root.hw, root.hh * 0.6 * root.tall)
    }
    }
    // arrastrar la hora la cambia de lugar; doble clic la devuelve al suyo. Va encima del recorte
    MouseArea {
        enabled: root.edit; visible: enabled
        x: root.cx - root.hw / 2; y: root.cy; width: root.hw; height: root.bottomEdge - root.cy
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
