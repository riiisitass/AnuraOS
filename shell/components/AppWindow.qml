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
            // minimizada: vuelve al escritorio actual
            const h = Hyprland.toplevels.values.find(t => t.title === heading && t.workspace && t.workspace.name.indexOf("special:minimizadas") === 0)
            if (h && Hyprland.focusedWorkspace)
                Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + Hyprland.focusedWorkspace.id + "', follow = false, window = 'address:0x" + h.address + "' })")
            Overlays.front("title:^(" + heading + ")$", heading)
        }
        visible = true
    }

    // Al cambiar la escala con la ventana abierta, Hyprland mantenía su tamaño anterior y a 125 % o 150 %
    // se salía de la pantalla (y el dock la tapaba): se pide el tamaño nuevo y se vuelve a centrar.
    onImplicitWidthChanged: fit()
    onImplicitHeightChanged: fit()
    function fit() { refit.left = 4; refit.restart() }
    Timer {
        id: refit; interval: 300
        property int left: 0
        onTriggered: {
            if (!win.visible || win.heading === "") return
            const sel = "title:^(" + win.heading + ")$"
            Hyprland.dispatch("hl.dsp.window.resize({ x = " + Math.round(win.implicitWidth) + ", y = " + Math.round(win.implicitHeight) + ", relative = false, window = '" + sel + "' })")
            Hyprland.dispatch("hl.dsp.window.center({ window = '" + sel + "' })")
            // recién abierta, Hyprland la agranda pero rechaza centrarla («No floating window found») y quedaba con
            // medio cuerpo fuera de la pantalla: se mira dónde quedó y se vuelve a pedir
            Hyprland.refreshToplevels()
            refitCheck.restart()
        }
    }

    Timer {
        id: refitCheck; interval: 500
        onTriggered: {
            const h = Hyprland.toplevels.values.find(t => t.title === win.heading), o = h && h.lastIpcObject
            if (!win.visible || !o || !o.at || refit.left-- <= 0) return
            const sx = win.screen ? win.screen.x : 0, sw = win.screen ? win.screen.width : win.scr.width
            if (Math.abs(o.at[0] - sx + o.size[0] / 2 - sw / 2) > 4) refit.restart()
        }
    }

    // Hyprland recuerda el tamaño de la última vez: tras usar otra pantalla (portátil y monitor) la ventana volvía
    // con el de la anterior, a veces con el contenido más ancho que ella. El que eligió la persona se respeta.
    onVisibleChanged: if (visible) { Hyprland.refreshToplevels(); sizeCheck.restart() }
    Timer {
        id: sizeCheck; interval: 700
        onTriggered: {
            if (!win.visible || win.heading === "") return
            const design = Math.round(win.implicitWidth) + "x" + Math.round(win.implicitHeight), last = Overlays.winSizes[win.heading]
            const h = Hyprland.toplevels.values.find(t => t.title === win.heading), size = h && h.lastIpcObject ? h.lastIpcObject.size : null
            Overlays.winSizes[win.heading] = design
            if ((last && last !== design) || (size && Math.abs(size[0] - win.width) > 2)) win.fit()
        }
    }

    // al cerrar un panel del shell (lanzador, menú) Hyprland a veces daba por enfocada la ventana sin devolverle el
    // teclado: el mouse andaba y no se podía escribir hasta reabrirla. Un clic sin foco lo pide de nuevo.
    Item {
        id: focusFix
        anchors.fill: parent
        TapHandler {
            acceptedButtons: Qt.LeftButton; gesturePolicy: TapHandler.DragThreshold
            onPressedChanged: if (pressed && !focusFix.Window.active) Hyprland.dispatch("hl.dsp.focus({ window = 'title:^(" + win.heading + ")$' })")
        }
    }
    // al avanzar con Tab, la página baja (o sube) hasta lo que tiene el foco
    Connections {
        target: focusFix.Window.window
        function onActiveFocusItemChanged() {
            const f = focusFix.Window.activeFocusItem
            if (f && f.keyArea === true) reveal(f, f.parent)
        }
        // v: el contenedor desplazable más cercano que envuelve a f
        function reveal(f, v) {
            if (!v) return
            if (v.contentY === undefined) { reveal(f, v.parent); return }
            const y = f.mapToItem(v.contentItem, 0, 0).y, room = Theme.space6
            if (y - room < v.contentY) v.contentY = Math.max(0, y - room)
            else if (y + f.height + room > v.contentY + v.height) v.contentY = Math.min(Math.max(0, v.contentHeight - v.height), y + f.height + room - v.height)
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

        // «Más contraste»: el marco va encima, porque el contenido tapaba el del vidrio
        Rectangle { visible: Theme.highContrast; z: 1; anchors.fill: parent; radius: Theme.radiusXl; color: "transparent"; border.width: 1; border.color: Theme.glassOuterBorder }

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
                            onClicked: go()
                            function go() {
                                if (parent.modelData.act === "max") Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = 'maximized', window = 'title:^(" + win.heading + ")$' })")     // esta ventana, no la que tenga el foco
                                // minimizar la esconde como a cualquier otra: sigue en el dock y vuelve con un clic
                                else if (parent.modelData.act === "min") Hyprland.dispatch("hl.dsp.window.move({ workspace = 'special:minimizadas', follow = false, window = 'title:^(" + win.heading + ")$' })")
                                else win.visible = false
                            }
                        }
                        KeyArea { name: ({ min: "Minimizar", max: "Maximizar", close: "Cerrar" })[parent.modelData.act]; onActivated: btnMa.go() }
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
