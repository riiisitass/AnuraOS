import QtQuick
import "../theme"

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

    readonly property bool _breathing: state === "quieto" || state === "escuchando"
    readonly property bool _spinning:  state === "pensando"

    // ── Crossfade con doble Image ───────────────────────────
    // La capa oculta carga la nueva imagen y solo entra cuando está lista,
    // así no hay parpadeo aunque el decode tarde.
    property bool _frontActive: true
    onStateChanged: {
        const next = _frontActive ? back : front
        next.source = _src(state)
        if (next.status === Image.Ready) _frontActive = !_frontActive
    }

    // Capa 1: normalización (minimalista 0.88) + respuesta al hover
    Item {
        id: tune
        anchors.centerIn: parent
        width: root.size
        height: root.size

        property real hover: 1.0
        scale: (root.state === "minimalista" ? 0.88 : 1.0) * hover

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

            RotationAnimation on rotation {
                running: root._spinning
                loops: Animation.Infinite
                from: 0; to: 360
                duration: 6000
            }
            // Al salir de «pensando», vuelve a 0 con suavidad
            Connections {
                target: root
                function on_SpinningChanged() { if (!root._spinning) settle.start() }
            }
            NumberAnimation {
                id: settle
                target: life; property: "rotation"
                to: life.rotation > 180 ? 360 : 0
                duration: Motion.ambient; easing.type: Motion.ambientEasing
                onFinished: life.rotation = 0
            }

            Image {
                id: front
                anchors.fill: parent
                source: root._src("quieto")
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

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onContainsMouseChanged: tune.hover = containsMouse ? 1.08 : 1.0
        onPressed: tune.hover = 0.94
        onReleased: tune.hover = containsMouse ? 1.08 : 1.0
    }
}
