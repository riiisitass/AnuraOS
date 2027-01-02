import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Toast (Figma Frame 22): aviso flotante arriba a la derecha, DEBAJO de la barra
// (barHeight + barMargin + 12), nunca sobre la isla derecha. Barra de tiempo en
// gradiente; clic abre el centro de notificaciones. Solo la tarjeta recibe clics.
// La ventana existe solo mientras hay un aviso; la fila y los tiempos quedan aquí.
Scope {
    id: win

    property var current: null          // { summary, body, icon, appName }
    property bool showing: false
    property bool hovered: false        // el mouse está encima
    // con botones dura más, para alcanzar a usarlos
    readonly property int life: (current && (current.actions || []).length ? 9000 : 5000) * (Prefs.toastTime === "corto" ? 0.6 : Prefs.toastTime === "largo" ? 2.4 : 1)
    readonly property string place: Prefs.toastPlace

    Connections {
        target: Notifs
        function onToastRequested(t) {
            if (Notifs.doNotDisturb && !t.urgent) return
            // Con el centro abierto las notificaciones ya se ven ahí. Las del propio escritorio no se guardan en la lista:
            // las que importan esperan a que se cierre
            if (Overlays.active === "control") { if (win.keeps(t)) win.push(t); return }
            if (!win.showing && !nextLater.running) { win.present(t); return }
            // el mismo aviso otra vez (un porcentaje, un mensaje repetido): se pone al día en su lugar
            const same = x => x && x.summary === t.summary && x.appName === t.appName && (!t.stay || x.body === t.body)
            if (same(win.current) && win.showing) { win.present(t); return }
            const i = win.queue.findIndex(same)
            if (i >= 0) win.queue = win.queue.map((x, k) => k === i ? t : x); else win.push(t)
            win.hurry()
        }
    }
    // en fila: el que espera no borra al que se está leyendo. Si hay otro esperando, uno sin botones cede a los 2 s;
    // uno con botones se queda su tiempo completo
    property var queue: []
    function keeps(t) { return !!t.own && (t.stay || t.urgent || (t.actions || []).length > 0 || /warning|error/.test(t.icon)) }
    // hasta 8 en espera; si sobran se va el más antiguo que no pida quedarse
    function push(t) {
        const l = queue.concat([t])
        if (l.length > 8) l.splice(Math.max(0, l.findIndex(x => !x.stay)), 1)
        queue = l
    }
    property double shownAt: 0
    // los que se quedan (recordatorios) no tienen cuenta regresiva
    function present(t) { current = t; showing = true; shownAt = Date.now(); if (t.stay) life.stop(); else life.restart(); hurry() }
    function hurry() {
        if (!queue.length || !showing || (current.stay ? !queue.some(x => !x.stay) : (current.actions || []).length > 0)) { giveWay.stop(); return }
        giveWay.interval = Math.max(1, 2000 - (Date.now() - shownAt)); giveWay.restart()
    }
    Timer { id: giveWay; onTriggered: if (win.hovered) { interval = 500; restart() } else {
        // el que se queda da paso a los demás y vuelve después
        if (win.current.stay) win.queue = win.queue.concat([win.current])
        win.showing = false
    } }
    // al abrir el centro las notificaciones ya se ven ahí; un recordatorio o un temporizador vuelve al cerrarlo
    Connections {
        target: Overlays
        function onActiveChanged() {
            if (Overlays.active !== "control") { if (!win.showing && win.queue.length) nextLater.restart(); return }
            if (win.showing && win.current && win.current.stay) { if (win.current.own) win.push(win.current); win.showing = false }
        }
    }
    onShowingChanged: if (!showing) { giveWay.stop(); if (queue.length) nextLater.restart() }
    Timer {
        id: nextLater; interval: Motion.fast + 60
        onTriggered: {
            if (Overlays.active === "control") { win.queue = win.queue.filter(x => win.keeps(x)); return }
            if (Notifs.doNotDisturb) win.queue = win.queue.filter(x => x.urgent)
            if (!win.queue.length) return
            const k = Math.max(0, win.queue.findIndex(x => !x.stay)), t = win.queue[k]
            win.queue = win.queue.filter((x, j) => j !== k); win.present(t)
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
        paused: running && win.hovered
        onFinished: win.showing = false
    }

    LazyWindow {
        wanted: win.showing
        PanelWindow {
            id: view
            property bool on: false      // falso al crearse: entra animado
            Component.onCompleted: Qt.callLater(() => view.on = Qt.binding(() => win.showing))
            WlrLayershell.namespace: "anura-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            // sin borde lateral, la pantalla lo centra
            anchors { top: win.place !== "abajo"; bottom: win.place === "abajo"; right: win.place !== "centro" }
            margins.top: Theme.barMargin + Theme.barHeight + Theme.space3
            margins.bottom: Theme.barMargin + Theme.dockHeight
            // con Ribbit abierto se corre a su lado: tapaba el nombre y los botones de su panel
            margins.right: win.place === "centro" ? 0 : Theme.barMargin + (Ribbit.panelOpen && win.place !== "abajo" ? 380 + Theme.space3 : 0)
            implicitWidth: card.width
            implicitHeight: card.height + Theme.space6
            color: "transparent"
            visible: on || card.opacity > 0.01
            mask: Region { item: card }

            // los que esperan asoman por debajo, como un montón de tarjetas. Solo se dibuja lo que asoma: el aviso es
            // translúcido y se veían a través de él
            Repeater {
                model: 2
                Item {
                    id: under
                    required property int index
                    readonly property bool wanted: win.queue.length > index && swipe.dx === 0
                    x: 26 + 14 * index; width: card.width - x * 2
                    y: card.y + card.height + 8 * index; height: 8; clip: true
                    opacity: wanted ? card.opacity * (index ? 0.55 : 0.9) : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    Rectangle {
                        width: parent.width; height: 40; radius: 14
                        y: under.wanted ? -33 : -40
                        Behavior on y { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        color: Theme.surfaceHighest; border.width: 1; border.color: Theme.smokeBorder
                    }
                }
            }
            GlassPanel {
                // más claro y firme que el resto del cristal: suele caer sobre una ventana y se confundía con ella
                tint: Qt.alpha(Qt.tint(Qt.alpha(Theme.glassBase, 1), Theme.surfaceHigh), Prefs.solid ? 1 : 0.95)
                borderColor: Qt.alpha(Theme.textPrimary, 0.16)
                veil: Prefs.blurIslands
                id: card
                elevated: true
                radius: Theme.radiusLg
                width: 372
                readonly property int pad: Theme.space4
                readonly property int textEnd: Math.max(40, body.implicitHeight) + pad * 2     // hasta aquí, sin botones ni vista previa
                height: textEnd + extras.height
                opacity: (view.on ? 1 : 0) * (1 - Math.min(1, swipe.dx / width))
                property real dy: view.on ? 0 : win.place === "abajo" ? 8 : -8
                scale: view.on ? 1 : 0.98
                y: dy
                x: swipe.dx
                Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
                Behavior on dy { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
                Behavior on scale { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

                NotifBadge {
                    id: badge
                    x: card.pad; y: card.pad
                    icon: win.current ? win.current.icon || Notifs.iconOf({ appName: win.current.appName }) : ""
                    photo: win.current ? win.current.photo || "" : ""
                }

                Column {
                    id: body
                    anchors { left: badge.right; leftMargin: Theme.space3; right: parent.right; rightMargin: card.pad; top: parent.top; topMargin: card.pad + (sub.visible ? 0 : 12) }
                    spacing: Theme.space1
                    Row {
                        width: parent.width
                        spacing: Theme.space3
                        Txt {
                            width: parent.width - when.width - parent.spacing
                            text: win.current ? win.current.summary : ""
                            font.weight: Font.DemiBold
                        }
                        Txt { id: when; opacity: win.hovered ? 0 : 1; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 110)
                              // de quién es: en los del propio sistema sobra
                              text: (win.current && win.current.appName && !["notify-send", "AnuraOS"].includes(win.current.appName) ? win.current.appName + " · " : "") + (win.queue.length ? "+" + win.queue.length : "ahora"); font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
                    }
                    Txt {
                        id: sub
                        width: parent.width
                        visible: text !== ""
                        text: win.current ? win.current.body : ""
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        lineHeight: 1.2
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.pixelSize: Theme.bodySize - 1
                    }
                }

                // cerrar: ocupa el lugar del nombre de la app, así nada se corre
                Rectangle {
                    id: shut
                    anchors { right: parent.right; top: parent.top; margins: Theme.space3 }
                    width: 26; height: 26; radius: 13; visible: win.hovered
                    color: shutH.hovered ? Qt.alpha(Theme.textPrimary, 0.2) : Qt.alpha(Theme.textPrimary, 0.1)
                    Icon { anchors.centerIn: parent; themeName: "window-close-symbolic"; size: 12; tinted: true; color: Theme.textPrimary }
                    HoverHandler { id: shutH; cursorShape: Qt.PointingHandCursor }
                }
                // Barra de tiempo restante
                Rectangle {
                    id: bar
                    visible: !(win.current && win.current.stay)
                    anchors { left: parent.left; leftMargin: Theme.space4; bottom: parent.bottom; bottomMargin: 2 }
                    height: 2; radius: 1
                    width: (card.width - Theme.space4 * 2) * life.remaining
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accentPurple }
                        GradientStop { position: 1.0; color: Theme.accentPurple }
                    }
                }

                // vista previa (capturas) y botones de acción
                Column {
                    id: extras
                    readonly property bool has: !!win.current && (!!win.current.image || (win.current.actions || []).length > 0)
                    x: card.pad; width: card.width - card.pad * 2
                    y: card.textEnd - Theme.space1
                    height: has ? implicitHeight + Theme.space3 : 0       // aire hasta la barra de tiempo
                    visible: has
                    spacing: Theme.space2
                    Rectangle {
                        visible: !!win.current && !!win.current.image && prev.status === Image.Ready
                        width: parent.width; height: Math.min(170, width * prev.implicitHeight / Math.max(1, prev.implicitWidth))
                        radius: Theme.radiusMd; color: Theme.sunken(0.3); clip: true
                        Image {
                            id: prev
                            anchors.fill: parent
                            source: win.current && win.current.image ? Paths.url(win.current.image) : ""
                            sourceSize.width: 640
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true; cache: false
                        }
                    }
                    Row {
                        id: actionsRow
                        x: badge.width + Theme.space3        // alineados con el texto
                        spacing: Theme.space2
                        visible: !!win.current && (win.current.actions || []).length > 0
                        Repeater {
                            model: win.current ? win.current.actions || [] : []
                            GlassButton {
                                required property var modelData
                                height: 30; radius: 15; horizontalPadding: Theme.space3 + 2
                                text: modelData.t
                                onClicked: { win.showing = false; modelData.a() }
                            }
                        }
                    }
                }

                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: win.hovered = hovered; Component.onDestruction: win.hovered = false }
                // arrastrar hacia la derecha lo descarta; si se suelta antes de la mitad, vuelve con resorte
                DragHandler {
                    id: swipe
                    property real dx: 0
                    target: null
                    xAxis.enabled: true; yAxis.enabled: false
                    onTranslationChanged: if (active) dx = Math.max(0, translation.x)
                    onActiveChanged: if (!active) {
                        if (dx > card.width * 0.3) { fling.to = card.width; fling.start() }
                        else back.start()
                    }
                    NumberAnimation on dx { id: back; running: false; to: 0; duration: Motion.fast; easing.type: Easing.OutBack }
                    NumberAnimation on dx {
                        id: fling; running: false; duration: Motion.fast; easing.type: Easing.OutCubic
                        onFinished: { win.showing = false; swipe.dx = 0 }
                    }
                }
                TapHandler {
                    // un clic en «Editar», «Abrir»… también llegaba aquí y abría además el Centro de control
                    onTapped: (point) => {
                        if (shut.contains(shut.mapFromItem(card, point.position))) { win.showing = false; return }
                        const p = actionsRow.mapFromItem(card, point.position)
                        if (actionsRow.visible && actionsRow.contains(p)) return
                        win.showing = false; if (win.current && win.current.tap) win.current.tap(); else Overlays.open("control") }
                }
            }
        }
    }
}
