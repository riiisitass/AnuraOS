import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../theme"
import "../services"

// Ventana de app del shell (Personalizar, Store): vidrio con barra de título
// centrada, botones sobrios − □ × (respetando Prefs.windowButtons),
// lateral opcional y contenido.
FloatingWindow {
    id: win

    property string heading: ""
    property int sidebarWidth: 300
    default property alias content: body.data
    property alias sidebar: side.data

    // tamaño del diseño (1680×880 en 1080p) sin pasar bajo la barra ni el dock
    readonly property var scr: Quickshell.screens[0]
    implicitWidth: Math.min(1680, (scr?.width ?? 1920) - 240)
    implicitHeight: Math.min(880, (scr?.height ?? 1080) - (Theme.barMargin + Theme.barHeight) - (Theme.barMargin + Theme.dockHeight) - Theme.space6 * 2)
    visible: false
    color: "transparent"
    title: heading

    // si ya estaba abierta (por ejemplo detrás de Personalizar), abrirla otra vez la trae al frente
    function open() {
        if (visible && heading !== "") {
            // enfocar una ventana flotante no la sube: además se trae arriba de la pila
            Hyprland.dispatch("hl.dsp.focus({ window = 'title:^(" + heading + ")$' })")
            Hyprland.dispatch("hl.dsp.window.bring_to_top()")
        }
        visible = true
    }

    // Al cambiar la escala con la ventana abierta, Hyprland mantenía su tamaño anterior y a 125 % o 150 %
    // se salía de la pantalla (y el dock la tapaba): se pide el tamaño nuevo y se vuelve a centrar.
    onImplicitWidthChanged: refit.restart()
    onImplicitHeightChanged: refit.restart()
    Timer {
        id: refit; interval: 300
        onTriggered: {
            if (!win.visible || win.heading === "") return
            const sel = "title:^(" + win.heading + ")$"
            Hyprland.dispatch("hl.dsp.window.resize({ x = " + Math.round(win.implicitWidth) + ", y = " + Math.round(win.implicitHeight) + ", relative = false, window = '" + sel + "' })")
            Hyprland.dispatch("hl.dsp.window.center({ window = '" + sel + "' })")
        }
    }

    GlassPanel {
        anchors.fill: parent
        elevated: true
        radius: Theme.radiusXl
        // dos planos tonales: la base es el cristal translúcido del lateral; el contenido lleva encima
        // un plano más denso (contentPlane). El salto de tono los divide: sin línea entre ambos.
        // Sin blur de ventana, vidrio casi opaco para que se lea.
        tint: Prefs.blurWindows ? Theme.windowSidebar : Qt.alpha(Theme.glassBase, 0.96)
        borderColor: Theme.glassOuterBorder

        // plano de contenido: a la derecha del lateral, de arriba abajo (incluye la barra de título)
        Rectangle {
            id: contentPlane
            x: sideBg.visible ? sideBg.width : 0
            width: parent.width - x
            height: parent.height
            topLeftRadius: sideBg.visible ? 0 : Theme.radiusXl
            bottomLeftRadius: sideBg.visible ? 0 : Theme.radiusXl
            topRightRadius: Theme.radiusXl
            bottomRightRadius: Theme.radiusXl
            color: Prefs.blurWindows ? Theme.windowContent : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        }

        // barra de título
        Item {
            id: titleBar
            width: parent.width; height: 56
            Txt { anchors.centerIn: parent; width: implicitWidth; text: win.heading; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
            Row {
                id: winBtns
                readonly property bool onRight: Prefs.windowButtons === "derecha"
                anchors {
                    right: onRight ? parent.right : undefined
                    left: onRight ? undefined : parent.left
                    rightMargin: Theme.space4
                    leftMargin: Theme.space4
                    verticalCenter: parent.verticalCenter
                }
                spacing: Theme.space2
                Repeater {
                    model: winBtns.onRight
                        ? [
                            { i: "window-minimize-symbolic", act: "min", danger: false },
                            { i: "window-maximize-symbolic", act: "max", danger: false },
                            { i: "window-close-symbolic",    act: "close", danger: true }
                        ]
                        : [
                            { i: "window-close-symbolic",    act: "close", danger: true },
                            { i: "window-maximize-symbolic", act: "max", danger: false },
                            { i: "window-minimize-symbolic", act: "min", danger: false }
                        ]
                    Rectangle {
                        required property var modelData
                        width: 28; height: 28; radius: 14
                        // − □ × circulares sin borde: plano tonal; cerrar se tiñe de rojo al pasar
                        color: modelData.danger && btnMa.containsMouse
                            ? Qt.alpha(Theme.error, 0.18)
                            : (btnMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh)
                        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        Icon {
                            anchors.centerIn: parent
                            themeName: parent.modelData.i
                            size: 13
                            color: parent.modelData.danger && btnMa.containsMouse ? Theme.error : Theme.textPrimary
                        }
                        MouseArea {
                            id: btnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (parent.modelData.act === "max") Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = 'maximized' })")
                                else win.visible = false
                            }
                        }
                    }
                }
            }
        }

        // lateral
        Rectangle {
            id: sideBg
            visible: side.children.length > 0
            y: titleBar.height
            width: win.sidebarWidth; height: parent.height - y
            color: "transparent"
            Item { id: side; anchors.fill: parent; anchors.margins: Theme.space4 }
        }
        Item {
            id: body
            x: sideBg.visible ? sideBg.width : 0
            y: titleBar.height
            width: parent.width - x; height: parent.height - y
        }
    }
}
