import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// OSD (Figma Frame 22): píldora vertical al borde derecho para volumen y brillo.
// Barra con el gradiente firma, porcentaje arriba e ícono abajo; se oculta sola
// tras 1,8 s. No recibe clics ni teclado (mask vacía).
// La ventana solo existe mientras hace falta (shell.qml); qué se muestra y cuándo lo decide services/OsdState.qml.
//   Volumen: reacciona solo a los cambios de PipeWire.
//   Brillo:  qs -p … ipc call osd brightness   (lo llaman los atajos tras brightnessctl)
PanelWindow {
    id: osd

    readonly property string kind: OsdState.kind
    readonly property real value: OsdState.value
    readonly property bool muted: OsdState.muted
    // falso un instante al crearse: así también entra animada la primera vez
    property bool showing: false
    Component.onCompleted: Qt.callLater(() => osd.showing = Qt.binding(() => OsdState.pill))

    WlrLayershell.namespace: "anura-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.right: true
    margins.right: Theme.barMargin
    implicitWidth: 56 + Theme.space6
    implicitHeight: 220
    color: "transparent"
    visible: showing || pill.opacity > 0.01
    mask: Region {}

    GlassPanel {
        // cristal ahumado como el resto del escritorio
        tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
        borderColor: Theme.panelBorder
        veil: Prefs.blurIslands
        id: pill
        elevated: true
        radius: Theme.radiusFull
        width: 52
        height: 200
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        opacity: osd.showing ? 1 : 0
        property real dx: osd.showing ? 0 : 8
        scale: osd.showing ? 1 : 0.98
        anchors.rightMargin: -dx
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on dx { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        Txt {
            id: pct
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.space3
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: osd.kind === "mic" ? (osd.muted ? "No" : "Sí") : osd.muted ? "—" : Math.round(osd.value * 100) + "%"
            font.pixelSize: Theme.labelSize + 1
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }

        // Pista vertical
        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            y: pct.y + pct.height + Theme.space2
            width: 6
            height: icon.y - y - Theme.space3
            radius: 3
            color: Theme.surfaceHigh

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(width, parent.height * (osd.muted ? 0 : osd.value))
                radius: 3
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
                Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            }
        }

        Icon {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - Theme.space3
            size: 18
            name: osd.kind !== "volume" ? ""
                : osd.muted || osd.value === 0 ? "volume-off" : osd.value < 0.5 ? "volume-low" : "volume"
            themeName: osd.kind === "mic" ? (osd.muted ? "microphone-disabled-symbolic" : "audio-input-microphone-symbolic") : osd.kind === "brightness" ? "display-brightness-symbolic" : (themeNames[name] ?? "")
        }
    }
}
