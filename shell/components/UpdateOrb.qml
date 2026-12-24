import QtQuick
import "../theme"
import "../services"

// El estado de las actualizaciones, animado: ondas y una lupa que recorre el disco al buscar; estallido de puntos y
// contador al encontrar; flecha que cae y aro que se llena al descargar; engranaje al instalar; visto al terminar.
// Solo mueve posición, escala, giro y opacidad, y nada queda andando si no se ve (o en Modo Juego).
Item {
    id: orb
    property string state_: "idle"
    property real progress: 0
    property int count: 0
    property int size: 84
    property bool shown: true            // la ventana que lo contiene está a la vista
    readonly property bool live: visible && shown && !SystemStatus.gameMode
    readonly property bool working: state_ === "downloading" || state_ === "installing"
    readonly property bool happy: state_ === "none" || state_ === "done"
    readonly property color tint: happy ? Theme.success : state_ === "error" ? Theme.warning : Theme.accentSolid
    width: size + 56; height: size + 56

    onState_Changed: {
        if (state_ === "found" || happy) { burst.restart(); pop.restart() }
        else if (state_ === "error") shake.restart()
    }

    // ── buscando: ondas de radar ──
    Repeater {
        model: 2
        Rectangle {
            id: wave
            required property int index
            property real k: 0
            anchors.centerIn: parent
            width: orb.size; height: orb.size; radius: orb.size / 2
            color: "transparent"; border.width: 2; border.color: orb.tint
            visible: orb.state_ === "searching"
            scale: 1 + 0.62 * k; opacity: 0.55 * (1 - k)
            SequentialAnimation on k {
                running: orb.live && orb.state_ === "searching"; loops: Animation.Infinite
                PauseAnimation { duration: wave.index * 800 }
                NumberAnimation { from: 0; to: 1; duration: 1600; easing.type: Easing.OutCubic }
                PauseAnimation { duration: (1 - wave.index) * 800 }
            }
        }
    }
    // ── encontró / terminó: los puntos salen del disco ──
    property real b: 1
    NumberAnimation { id: burst; target: orb; property: "b"; from: 0; to: 1; duration: 720; easing.type: Easing.OutCubic }
    Repeater {
        model: 10
        Rectangle {
            required property int index
            readonly property real a: index * Math.PI / 5
            readonly property real d: orb.size * (0.34 + 0.44 * orb.b)
            visible: orb.b < 1
            width: index % 2 ? 5 : 8; height: width; radius: width / 2
            x: orb.width / 2 + Math.cos(a) * d - width / 2; y: orb.height / 2 + Math.sin(a) * d - height / 2
            color: orb.tint; opacity: 1 - orb.b
        }
    }

    Item {
        id: disc
        anchors.centerIn: parent
        width: orb.size; height: orb.size
        SequentialAnimation {
            id: pop
            NumberAnimation { target: disc; property: "scale"; from: 0.82; to: 1.08; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: disc; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack }
        }
        SequentialAnimation {
            id: shake
            loops: 2
            NumberAnimation { target: disc; property: "anchors.horizontalCenterOffset"; to: 5; duration: 60 }
            NumberAnimation { target: disc; property: "anchors.horizontalCenterOffset"; to: -5; duration: 90 }
            NumberAnimation { target: disc; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: orb.working ? 9 : 0
            radius: width / 2; color: orb.tint
            Behavior on color { ColorAnimation { duration: Motion.ambient } }
            Behavior on anchors.margins { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        }
        RingMeter { anchors.fill: parent; size: orb.size; line: 4; tint: orb.tint; value: orb.progress; visible: orb.working }

        // la lupa da vueltas mientras busca; quieta en reposo
        Item {
            anchors.fill: parent
            visible: orb.state_ === "searching" || orb.state_ === "idle"
            property real t: 0
            NumberAnimation on t { running: orb.live && orb.state_ === "searching"; loops: Animation.Infinite; from: 0; to: Math.PI * 2; duration: 1700 }
            Icon {
                readonly property real r: orb.state_ === "searching" ? orb.size * 0.1 : 0
                x: (parent.width - width) / 2 + Math.cos(parent.t) * r; y: (parent.height - height) / 2 + Math.sin(parent.t) * r
                name: "search"; size: orb.size * 0.36; color: "white"
            }
        }
        // cuántas hay: sube contando
        Txt {
            anchors.centerIn: parent; width: implicitWidth
            visible: orb.state_ === "found"
            property real n: orb.state_ === "found" ? orb.count : 0
            Behavior on n { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            text: Math.round(n)
            color: "white"; font.pixelSize: orb.size * (orb.count > 99 ? 0.3 : 0.38); font.weight: Font.Bold; font.features: { "tnum": 1 }
        }
        // la flecha cae dentro del disco
        Item {
            anchors.centerIn: parent; width: orb.size * 0.5; height: orb.size * 0.5; clip: true
            visible: orb.state_ === "downloading"
            property real t: 0.5
            NumberAnimation on t { running: orb.live && orb.state_ === "downloading"; loops: Animation.Infinite; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutQuad }
            Icon { x: (parent.width - width) / 2; y: -height + parent.t * (parent.height + height); themeName: "go-down-symbolic"; size: orb.size * 0.3; color: "white" }
        }
        Icon {
            anchors.centerIn: parent; visible: orb.state_ === "installing"
            themeName: "emblem-system-symbolic"; size: orb.size * 0.36; color: "white"
            NumberAnimation on rotation { running: orb.live && orb.state_ === "installing"; loops: Animation.Infinite; from: 0; to: 360; duration: 2600 }
        }
        Icon { anchors.centerIn: parent; visible: orb.happy || orb.state_ === "error"
               themeName: orb.happy ? "object-select-symbolic" : "network-offline-symbolic"; size: orb.size * 0.36; color: "white" }
    }
}
