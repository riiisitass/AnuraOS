import QtQuick
import "../theme"
import "../services"

// Orbe de Ribbit AI.
//
// Uso:  RibbitOrb { state: "pensando"; size: Theme.orbCapsule; interactive: true }
//
// `state` es la propiedad nativa de Item: se declaran los 6 estados en `states`
// (vacíos, sin PropertyChanges) para que Qt los acepte y emita stateChanged.
//
// ── Nota técnica: el fondo negro de los PNG ────────────────────────────────
// Los originales de Figma son RGB sobre negro y se mezclan en modo «Screen».
// QML no tiene modos de mezcla en Image, y un ShaderEffect por orbe cuesta
// en llvmpipe. Lo recomendable es quitar el negro una sola vez en el PNG,
// convirtiendo la luminancia en alfa (equivalente exacto a Screen sobre
// cualquier fondo):
//
//   magick in.png -resize 512x512 \( +clone -separate -evaluate-sequence max \) \
//          -alpha off -compose CopyOpacity -composite \
//          -channel RGB -fx "a>0 ? u/a : 0" +channel out.png
//
// Los PNG de assets/ribbit/ ya vienen procesados así (RGBA 512×512).
// Si algún día se usan los originales, la alternativa en caliente es un
// ShaderEffect con: gl_FragColor = vec4(c.rgb, max(c.r, max(c.g, c.b))) * qt_Opacity;
// ───────────────────────────────────────────────────────────────────────────
Item {
    id: root

    property int  size: 48
    property bool interactive: false
    property bool glow: true             // halo del color del ánimo (apagado en el dock)
    property bool still: false           // sin respirar en reposo (el widget del escritorio, siempre a la vista)
    property bool reactive: true         // asiente con cada tecla de Ribbit

    state: "quieto"
    states: [
        State { name: "quieto" },
        State { name: "escuchando" },
        State { name: "pensando" },
        State { name: "feliz" },
        State { name: "alerta" },
        State { name: "minimalista" }
    ]

    implicitWidth: size
    implicitHeight: size

    readonly property var _sources: ({
        quieto:      "../assets/ribbit/Quieto.png",
        escuchando:  "../assets/ribbit/Escuchando.png",
        pensando:    "../assets/ribbit/Pensando.png",
        feliz:       "../assets/ribbit/Feliz.png",
        alerta:      "../assets/ribbit/Errorenojado.png",
        minimalista: "../assets/ribbit/minimalista.png"
    })
    function _src(s) { return Qt.resolvedUrl(_sources[s] || _sources.quieto) }

    // solo se anima si se ve: en el dock y paneles cerrados no gasta CPU
    readonly property bool _live: visible && opacity > 0
    readonly property bool _breathing: _live && !still && (state === "quieto" || state === "escuchando")
    readonly property bool _thinking:  _live && state === "pensando"
    readonly property color _mood: state === "alerta" ? Theme.error
                                 : state === "feliz" ? Theme.success
                                 : state === "escuchando" ? Theme.accentCyan : Theme.accentPurple

    // reacciones de una vez: salto al alegrarse, sacudida al fallar
    onStateChanged: {
        _swap()
        if (state === "feliz" && _live) hop.restart()
        else if (state === "alerta" && _live) shake.restart()
    }
    Connections {
        target: root.reactive ? Ribbit : null
        function onNudge() { if (root._live) nod.restart() }
    }

    // ── Crossfade con doble Image ───────────────────────────
    // La capa oculta carga la nueva imagen y solo entra cuando está lista,
    // así no hay parpadeo aunque el decode tarde.
    property bool _frontActive: true
    function _swap() {
        const next = _frontActive ? back : front
        next.source = _src(state)
        if (next.status === Image.Ready) _frontActive = !_frontActive
    }
    Component.onCompleted: front.source = _src(state)

    // Halo: tres círculos con poca opacidad imitan un brillo difuso (sin efectos caros)
    Item {
        id: halo
        visible: root.glow && root.size >= 28
        anchors.centerIn: parent
        width: root.size; height: root.size
        property real level: root.state === "pensando" ? 0.55 : root.state === "minimalista" ? 0 : root.state === "quieto" ? 0.22 : 0.45
        opacity: level
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        Repeater {
            model: [1.0, 0.82, 0.64]
            Rectangle {
                required property var modelData
                anchors.centerIn: parent
                width: root.size * modelData; height: width; radius: width / 2
                color: Qt.alpha(root._mood, 0.16 + (1 - modelData) * 0.35)
                Behavior on color { ColorAnimation { duration: Motion.ambient } }
            }
        }
        // late mientras piensa
        SequentialAnimation on scale {
            running: root._thinking && halo.visible
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { from: 0.9; to: 1.12; duration: Motion.pulse; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.12; to: 0.9; duration: Motion.pulse; easing.type: Easing.InOutSine }
        }
    }

    // Capa 1: normalización (minimalista 0.88) + respuesta al hover
    Item {
        id: tune
        anchors.centerIn: parent
        width: root.size
        height: root.size

        property real hover: 1.0
        property real tilt: 0               // se inclina hacia el mouse
        scale: (root.state === "minimalista" ? 0.88 : 1.0) * hover
        rotation: tilt
        Behavior on tilt { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        transform: Translate { id: jolt }   // salto y sacudida

        Behavior on hover {
            SpringAnimation {
                mass: Motion.springMass
                spring: Motion.qtSpring
                damping: Motion.qtDamping
                epsilon: Motion.qtEpsilon
            }
        }

        // Capa 2: respiración y rotación
        Item {
            id: life
            anchors.fill: parent

            SequentialAnimation on scale {
                running: root._breathing
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { from: 1.0;  to: 1.04; duration: Motion.ambient * 6; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1.04; to: 1.0;  duration: Motion.ambient * 6; easing.type: Easing.InOutSine }
            }

            // Pensando: se balancea de lado a lado (antes giraba entero, y la rana quedaba de cabeza)
            SequentialAnimation on rotation {
                running: root._thinking
                loops: Animation.Infinite
                NumberAnimation { to: 8;  duration: Motion.enter; easing.type: Easing.InOutSine }
                NumberAnimation { to: -8; duration: Motion.enter * 2; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0;  duration: Motion.enter; easing.type: Easing.InOutSine }
            }
            Connections {
                target: root
                function on_ThinkingChanged() { if (!root._thinking) settle.start() }
            }
            NumberAnimation {
                id: settle
                target: life; property: "rotation"
                to: 0
                duration: Motion.ambient; easing.type: Motion.ambientEasing
            }

            Image {
                id: front
                anchors.fill: parent
                sourceSize: Qt.size(root.size * 2, root.size * 2)
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
                asynchronous: true
                opacity: root._frontActive ? 1 : 0
                onStatusChanged: if (status === Image.Ready && !root._frontActive && source == root._src(root.state)) root._frontActive = true
                Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            }
            Image {
                id: back
                anchors.fill: parent
                sourceSize: front.sourceSize
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
                asynchronous: true
                opacity: root._frontActive ? 0 : 1
                onStatusChanged: if (status === Image.Ready && root._frontActive && source == root._src(root.state)) root._frontActive = false
                Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            }
        }
    }

    // asentir (cada tecla), saltar (feliz) y sacudirse (alerta)
    SequentialAnimation {
        id: nod
        NumberAnimation { target: jolt; property: "y"; to: root.size * 0.05; duration: Motion.nudge; easing.type: Easing.OutQuad }
        NumberAnimation { target: jolt; property: "y"; to: 0; duration: Motion.fast; easing.type: Easing.OutBack }
    }
    SequentialAnimation {
        id: hop
        NumberAnimation { target: jolt; property: "y"; to: -root.size * 0.22; duration: Motion.fast; easing.type: Easing.OutQuad }
        NumberAnimation { target: jolt; property: "y"; to: 0; duration: Motion.settle; easing.type: Easing.OutBounce }
    }
    SequentialAnimation {
        id: shake
        loops: 2
        NumberAnimation { target: jolt; property: "x"; to: -root.size * 0.07; duration: Motion.shake }
        NumberAnimation { target: jolt; property: "x"; to: root.size * 0.07; duration: Motion.press }
        NumberAnimation { target: jolt; property: "x"; to: 0; duration: Motion.shake }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onContainsMouseChanged: { tune.hover = containsMouse ? 1.08 : 1.0; if (!containsMouse) tune.tilt = 0 }
        onPositionChanged: m => tune.tilt = (m.x / width - 0.5) * 14
        onPressed: tune.hover = 0.92
        onReleased: { tune.hover = containsMouse ? 1.08 : 1.0; hop.restart(); Ribbit.poke() }
    }
}
