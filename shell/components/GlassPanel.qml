import QtQuick
import "../theme"

// Superficie base Tonal Translúcido: barra, dock, popovers.
//
//   GlassPanel { elevated: true; radius: Theme.radiusLg; Txt { … } }
//
// El tinte lo pinta QML; el desenfoque del fondo lo hace Hyprland (hypr/glass.lua)
// para los namespaces anura-*. Sin sombra QML (ver abajo) ni MultiEffect ni Shapes.
Item {
    id: root

    property bool  elevated: false
    property real  radius: Theme.radiusLg
    property color tint: elevated ? Theme.glassElevated : Theme.glassBase
    property color borderColor: Theme.glassOuterBorder
    // Sin sombra externa: con el blur de Hyprland (ignore_alpha = 0) cualquier capa
    // semitransparente alrededor del vidrio se desenfoca y deja aros escalonados.
    // Se conserva la propiedad para no romper a quien la asigne.
    property bool  shadow: false
    // Tonal Translúcido: sin bisel, filo especular ni velo (se conservan las propiedades para
    // no romper a quien las asigne)
    property bool  highlight: false
    property bool  veil: false
    property real  padding: 0

    default property alias content: body.data

    implicitWidth: body.childrenRect.width + padding * 2
    implicitHeight: body.childrenRect.height + padding * 2

    // ── Vidrio ──
    // Un plano tonal semitransparente: el blur de Hyprland hace el esmerilado. Borde solo si el color
    // lo pide (de día, un halo casi imperceptible para no perderse contra el blanco del fondo).
    Rectangle {
        id: glass
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        border.width: root.borderColor.a > 0 ? 1 : 0
        border.color: root.borderColor
        antialiasing: true
        // el color no se anima: al cambiar de modo el texto pasa al instante, y un cristal que llega tarde lo deja
        // ilegible mientras tanto (el fundido entre modos lo hace ThemeFade, con todo junto)
        Behavior on border.color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
    }

    // Absorbe los clics en zonas vacías de la tarjeta (los overlays cierran con clic fuera)
    property bool blockInput: false
    MouseArea {
        anchors.fill: parent
        enabled: root.blockInput
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
