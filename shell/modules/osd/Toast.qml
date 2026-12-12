import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Toast (Figma Frame 22): aviso flotante arriba a la derecha, DEBAJO de la barra
// (barHeight + barMargin + 12), nunca sobre la isla derecha. Barra de tiempo en
// gradiente; clic abre el centro de notificaciones. Solo la tarjeta recibe clics.
PanelWindow {
    id: win

    property var current: null          // { summary, body, icon, appName }
    property bool showing: false
    readonly property int life: 5000

    WlrLayershell.namespace: "ranitax-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: Theme.barMargin + Theme.barHeight + Theme.space3
    margins.right: Theme.barMargin
    implicitWidth: 340
    implicitHeight: card.height + Theme.space6
    color: "transparent"
    visible: showing || card.opacity > 0.01
    mask: Region { item: card }

    Connections {
        target: Notifs
        function onToastRequested(t) {
            // Con el centro de notificaciones abierto no hace falta el toast
            if (Overlays.active === "control" || Notifs.doNotDisturb) return
            win.current = t
            win.showing = true
            life.restart()
        }
    }

    function isPath(s) { return s && (s.startsWith("/") || s.startsWith("file:") || s.startsWith("image:")) }

    GlassPanel {
        id: card
        elevated: true
        radius: Theme.radiusLg
        width: 340
        height: Math.max(68, body.implicitHeight + Theme.space3 * 2 + 4)
        opacity: win.showing ? 1 : 0
        property real dy: win.showing ? 0 : -10
        y: dy
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on dy { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }

        Rectangle {
            id: badge
            x: Theme.space3; y: Theme.space3
            width: 40; height: 40; radius: 11
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.accentPurple }
                GradientStop { position: 1.0; color: Theme.accentCyan }
            }
            Image {
                anchors.centerIn: parent
                visible: win.current && win.isPath(win.current.icon)
                width: 28; height: 28
                source: visible ? (win.current.icon.startsWith("/") ? "file://" + win.current.icon : win.current.icon) : ""
                sourceSize: Qt.size(56, 56)
                fillMode: Image.PreserveAspectFit
            }
            Icon {
                anchors.centerIn: parent
                visible: !(win.current && win.isPath(win.current.icon))
                themeName: win.current && win.current.icon ? win.current.icon : "preferences-system-notifications-symbolic"
                size: 22
            }
        }

        Column {
            id: body
            anchors { left: badge.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; top: parent.top; topMargin: Theme.space3 }
            spacing: 2
            Row {
                width: parent.width
                Txt {
                    width: parent.width - when.width
                    text: win.current ? win.current.summary : ""
                    font.weight: Font.DemiBold
                }
                Txt { id: when; width: implicitWidth; text: "ahora"; font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
            }
            Txt {
                width: parent.width
                visible: text !== ""
                text: win.current ? win.current.body : ""
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                textFormat: Text.PlainText
                color: Theme.textSecondary
                font.pixelSize: Theme.bodySize - 1
            }
        }

        // Barra de tiempo restante
        Rectangle {
            id: bar
            anchors { left: parent.left; leftMargin: Theme.space4; bottom: parent.bottom; bottomMargin: 2 }
            height: 2; radius: 1
            width: (card.width - Theme.space4 * 2) * life.remaining
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.accentPurple }
                GradientStop { position: 1.0; color: Theme.accentCyan }
            }
        }

        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
            onTapped: { win.showing = false; Overlays.open("control") }
        }
    }

    // Cuenta regresiva (se pausa con el mouse encima)
    NumberAnimation {
        id: life
        target: life
        property real remaining: 1
        property: "remaining"
        from: 1; to: 0
        duration: win.life
        paused: running && hover.hovered
        onFinished: win.showing = false
    }
}
