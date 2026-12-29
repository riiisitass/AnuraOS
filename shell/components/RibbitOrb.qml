import QtQuick
import "../theme"
import "../services"

// Ribbit, vivo: el mismo personaje de assets/ribbit/ribbit.blend, armado en capas (cuerpo, ojos, boca, manos, halo).
//
// Uso:  RibbitOrb { state: "pensando"; size: Theme.orbCapsule; interactive: true }
//
// Desde fuera solo se dice el estado; él pasa de uno a otro con un parpadeo y un rebote, como el modelo 3D:
//   quieto · escuchando · pensando · feliz · confundido · enojado · enamorado · baila
//   orgulloso · puchero · minimalista (sin cara)
//
// Las piezas salen de scripts/video/ribbit_capas.py. Rive no sirvió: sus archivos solo se hacen en su editor y no hay
// un reproductor para Quickshell. Un video por estado pesaría más y no podría mirar al mouse ni seguir la música.
//
// Costo: un solo reloj por Ribbit y solo mientras se ve. Con `still` queda quieto y despierta un instante para
// parpadear o cambiar de cara. En Modo Ligero, en Modo Juego y
// en equipos que no alcanzan a dibujarlo fluido se comporta siempre así.
Item {
    id: root

    property int  size: 48
    property bool interactive: false
    property bool glow: true             // halo del color del ánimo (apagado en el dock)
    property bool still: false           // sin moverse en reposo (dock y widget, siempre a la vista)
    property bool reactive: true         // asiente con cada tecla de Ribbit
    property bool talking: false         // mueve la boca (cuando lee en voz alta)
    property real gazeX: 0               // hacia dónde mira en reposo, de -1 a 1
    property real gazeY: 0

    state: "quieto"
    states: [
        State { name: "quieto" }, State { name: "escuchando" }, State { name: "pensando" }, State { name: "feliz" },
        State { name: "confundido" }, State { name: "enojado" }, State { name: "enamorado" }, State { name: "baila" },
        State { name: "orgulloso" }, State { name: "puchero" },
        State { name: "minimalista" }
    ]

    implicitWidth: size
    implicitHeight: size

    readonly property string _dir: "../assets/ribbit/avatar/"
    readonly property bool _calm: still || Ribbit.weak || Prefs.calm || SystemStatus.gameMode
    readonly property bool _live: visible && opacity > 0
    readonly property bool _dance: _live && state === "baila"
    // qué cuerpo y qué ojos usa cada estado
    readonly property string _face: ({ confundido: "quieto", puchero: "quieto", baila: "feliz", orgulloso: "feliz" })[state] || state
    readonly property bool _faceless: state === "minimalista"
    readonly property real _r: size * 0.345          // radio del orbe

    // ── Postura: el reloj la escribe y las capas la siguen ──
    property real _t: 0
    property real _q: 0                  // aplastado (-) o estirado (+)
    property real _qv: 0
    property real _dx: 0
    property real _dy: 0
    property real _rot: 0
    property real _lx: 0                 // mirada
    property real _ly: 0
    property real _lidL: 0               // párpados: 1 = cerrado
    property real _lidR: 0
    property real _mouth: 0
    property real _hands: 0              // 0 guardadas, 1 a la vista
    property real _hop: 0                // altura del salto, y su velocidad
    property real _hv: 0
    property real _jolt: 0               // sacudida del enojo
    property string _eyes: "quieto"      // los ojos cambian con el párpado cerrado
    property real _swap: 9               // segundos desde el último cambio de estado
    property real _blink: 9              // segundos desde el último parpadeo
    property real _nextBlink: 2.5
    property real _nextLook: 1.5
    property real _wx: 0                 // a dónde quiere mirar
    property real _wy: 0
    property real _wake: 0               // en reposo: cuánto le queda despierto

    readonly property bool _moves: _live && !_faceless && (!_calm || _wake > 0 || (_dance || talking) && !Ribbit.weak) || _live && _faceless && _wake > 0

    Component.onCompleted: { _eyes = _face; front.face = _face }
    onStateChanged: {
        if (!_live) return
        _swap = 0; _wake = 1.6
        if (state === "feliz" || state === "enamorado") { _qv -= 5.5; _hv = state === "feliz" ? 2.1 : 1.3 }
        else if (state === "enojado") { _jolt = 1; _qv += 2.5 }
        else _qv -= 2.2
    }
    // el cuerpo cambia aquí y no en onStateChanged: ahí _face todavía guarda la cara anterior
    on_FaceChanged: { bodies.show(_face, _live); if (!_live) _eyes = _face }
    on_LiveChanged: if (_live) { _eyes = _face; _wake = 1 }
    onTalkingChanged: _wake = 0.6
    on_DanceChanged: { Beat.dancers += _dance ? 1 : -1; if (!_dance) _wake = 1.6 }
    Component.onDestruction: if (_dance) Beat.dancers--

    Connections {
        target: root.reactive ? Ribbit : null
        function onNudge() { if (root._live) { root._qv -= 0.9; root._wake = Math.max(root._wake, 0.5) } }
    }
    // quieto y a la vista: parpadea de vez en cuando, y el resto del tiempo no gasta nada
    Timer {
        interval: 5200; repeat: true
        running: root._live && root._calm && !root._moves && !root._faceless && !SystemStatus.gameMode
        onTriggered: { interval = 3800 + Math.random() * 4200; root._blink = 0; root._wake = 0.32 }
    }

    property real _slow: 0               // segundos seguidos por debajo de 22 cuadros
    FrameAnimation {
        running: root._moves
        onTriggered: {
            root._step(Math.min(frameTime, 0.05))
            root._slow = frameTime > 0.045 ? root._slow + Math.min(frameTime, 0.2) : Math.max(0, root._slow - frameTime)
            if (root._slow > 1.5) { root._slow = 0; Ribbit.tired() }
        }
    }

    function _step(dt) {
        const s = state, calm = _calm && !_dance
        _t += dt; _swap += dt; _blink += dt
        if (_wake > 0) _wake = Math.max(0, _wake - dt)
        const ease = k => 1 - Math.exp(-k * dt)

        // resorte del cuerpo y salto
        _qv += (-190 * _q - 15 * _qv) * dt; _q += _qv * dt
        if (_hop > 0 || _hv > 0) {
            _hv -= 11 * dt; _hop += _hv * dt
            if (_hop <= 0) { _hop = 0; _qv -= Math.min(4, -_hv * 1.6); _hv = _hv < -1.1 ? -_hv * 0.38 : 0 }
        }
        _jolt *= Math.exp(-3.4 * dt)

        // postura propia de cada estado
        const w = Math.sin
        let rot = 0, dx = 0, dy = calm ? 0 : 0.03 * w(_t * 2.15), lx = gazeX, ly = gazeY, squint = [0, 0], hands = 0
        if (s === "escuchando") { rot = calm ? 4 : 4 + 2 * w(_t * 1.6); ly += 0.12 }
        else if (s === "pensando") { rot = calm ? 0 : 7 * w(_t * 1.5); lx = 0.25 * w(_t * 0.9); ly = 0.35 }
        else if (s === "confundido") { rot = -11 + (calm ? 0 : 2.5 * w(_t * 1.8)); lx = -0.12; ly = 0.18; squint = [0, 0.5] }
        else if (s === "enojado") { dx = _jolt * 0.16 * w(_t * 46); ly = -0.1 }
        else if (s === "orgulloso") { dy += 0.07; rot = calm ? -4 : -4 + 2 * w(_t * 1.3); ly = 0.2 }
        else if (s === "puchero") { dy -= 0.06; dx = calm ? 0 : 0.015 * w(_t * 13); rot = 5; lx = -0.15; ly = -0.55; squint = [0.32, 0.32] }
        else if (s === "enamorado") { rot = calm ? 0 : 5 * w(_t * 2.4); dx = calm ? 0 : 0.05 * w(_t * 2.4); hands = size >= 40 ? 1 : 0 }
        else if (s === "baila") {
            // un aplastón por golpe y el cuerpo de un lado al otro cada dos; las manos se turnan arriba
            const p = Beat.phase(), f = p - Math.floor(p), side = w(Math.PI * p)
            dy = 0.17 * Math.sin(Math.PI * f) * Math.sin(Math.PI * f); dx = 0.17 * side; rot = 13 * side
            _q += ((f < 0.2 ? -0.2 * (1 - f / 0.2) : 0.09 * Math.sin(Math.PI * f)) - _q) * ease(26); _qv *= 0.6
            hands = size >= 40 ? 1 : 0
        }
        if (_dragX !== 0 || _dragY !== 0) { lx = _dragX; ly = _dragY }
        else if (!calm && (s === "quieto" || s === "feliz")) {
            // mirada viva: saltos cortos y pausas, como miran los ojos de verdad
            _nextLook -= dt
            if (_nextLook <= 0) {
                const away = Math.random() < 0.55
                _wx = away ? (Math.random() * 2 - 1) * 0.5 : 0; _wy = away ? (Math.random() * 2 - 1) * 0.3 : 0
                _nextLook = 0.9 + Math.random() * 2.6
            }
            lx += _wx; ly += _wy
        }
        const k = ease(s === "baila" ? 30 : 9)
        _rot += (rot - _rot) * k; _dx += (dx - _dx) * (s === "enojado" ? 1 : k); _dy += (dy - _dy) * k
        _lx += (lx - _lx) * ease(16); _ly += (ly - _ly) * ease(16)
        _hands += (hands - _hands) * ease(9)

        // párpados: cambio de cara, parpadeo solo y entrecerrar
        const shut = _swap < 0.09 ? _swap / 0.09 : _swap < 0.24 ? 1 - (_swap - 0.09) / 0.15 : 0
        if (_swap >= 0.08 && _eyes !== _face) _eyes = _face
        if (!calm && _blink > _nextBlink) { _blink = 0; _nextBlink = Math.random() < 0.18 ? 0.3 : 2.2 + Math.random() * 3.6 }
        const b = _face === "feliz" || _face === "enamorado" ? 0 : _blink < 0.07 ? _blink / 0.07 : _blink < 0.2 ? 1 - (_blink - 0.07) / 0.13 : 0
        const lid = Math.max(shut, b)
        _lidL = Math.max(lid, squint[0]); _lidR = Math.max(lid, squint[1])

        const m = s === "puchero" ? 0.22 : talking ? 0.35 + 0.65 * Math.abs(w(_t * 9.7) * w(_t * 5.3 + 1)) : 0
        _mouth += (m - _mouth) * ease(24)
    }

    // ── Halo ──
    Image {
        visible: root.glow && root.size >= 28 && !root._faceless
        anchors.centerIn: rig
        width: root._r * 3.5; height: width
        source: root._dir + (root.state === "enojado" ? "halo-rojo.webp" : "halo-violeta.webp")
        sourceSize: Qt.size(Math.min(256, width * 2), Math.min(256, width * 2))
        smooth: true; asynchronous: true
        opacity: root.state === "quieto" ? 0.8 : 1
        scale: root._moves && root.state === "pensando" ? 1.02 + 0.05 * Math.sin(root._t * 4.2) : 1
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
    }

    // ── Cuerpo y cara ──
    Item {
        id: rig
        width: root.size; height: root.size
        x: root._dx * root._r
        y: -(root._dy + root._hop) * root._r
        property real hover: 1
        Behavior on hover { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
        scale: hover
        rotation: root._rot
        transform: Scale {
            origin.x: root.size / 2; origin.y: root.size / 2 + root._r
            xScale: 1 - 0.55 * root._q; yScale: 1 + 0.8 * root._q
        }

        // el cuerpo con su líquido en movimiento; al cambiar de ánimo uno se funde sobre el otro
        component Body: Item {
            id: body
            property string face: ""
            anchors.centerIn: parent
            width: root._r * 2.06; height: width
            Image {
                anchors.fill: parent
                visible: face !== "" && !(flow.item && flow.item.playing)
                source: body.face === "" ? "" : body.face === "minimalista" ? "../assets/ribbit/minimalista.png" : root._dir + "cuerpo-" + body.face + ".webp"
                scale: body.face === "minimalista" ? 1.33 : 1     // ese PNG trae aire y halo propios
                sourceSize: Qt.size(root.size * 2, root.size * 2)
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true; asynchronous: true
            }
            Loader {
                id: flow
                anchors.fill: parent
                active: root._moves && !root._calm && body.opacity > 0 && body.face !== "" && body.face !== "minimalista"
                sourceComponent: AnimatedSprite {
                    readonly property int px: root.size > 64 ? 256 : 96
                    readonly property bool playing: running && frameWidth > 0
                    source: root._dir + "hoja-" + body.face + "-" + px + ".webp"
                    frameWidth: px; frameHeight: px; frameCount: 24; frameRate: 6
                    interpolate: true; smooth: true
                }
            }
        }
        Item {
            id: bodies
            anchors.fill: parent
            property bool first: true
            function show(face, soft) {
                const cur = first ? front : back, next = first ? back : front
                if (cur.face === face) return
                fade.enabled = soft; fade2.enabled = soft
                next.face = face; first = !first
            }
            Body { id: front; opacity: bodies.first ? 1 : 0; Behavior on opacity { id: fade; NumberAnimation { duration: Motion.ambient } } }
            Body { id: back; opacity: bodies.first ? 0 : 1; Behavior on opacity { id: fade2; NumberAnimation { duration: Motion.ambient } } }
        }

        // cada ojo va suelto: parpadea, guiña y se desliza sobre la esfera al mirar
        component Eye: Image {
            id: eye
            property var at: [0, 0]                 // centro, en radios del orbe
            property real lid: 0
            visible: !root._faceless
            width: root._r * 0.8; height: width
            x: root.size / 2 + (at[0] + root._lx * 0.3) * root._r - width / 2
            y: root.size / 2 - (at[1] + root._ly * 0.26) * root._r - height / 2
            sourceSize: Qt.size(Math.min(144, Math.ceil(width * 2)), Math.min(144, Math.ceil(width * 2)))
            smooth: true; mipmap: true
            transform: Scale { origin.x: eye.width / 2; origin.y: eye.height / 2; xScale: 1 + 0.12 * eye.lid; yScale: Math.max(0.1, 1 - 0.9 * eye.lid) }
        }
        readonly property var spots: ({ quieto: [[-0.362, 0], [0.362, 0]], escuchando: [[-0.368, 0.062], [0.368, 0.062]], pensando: [[-0.352, -0.075], [0.366, 0.112]],
                                        feliz: [[-0.41, 0.06], [0.41, 0.06]], enojado: [[-0.403, 0.008], [0.403, 0.008]], enamorado: [[-0.385, 0.02], [0.385, 0.02]] })
        readonly property string eyes: spots[root._eyes] ? root._eyes : "quieto"
        Eye { source: root._dir + "ojo-" + rig.eyes + "-l.webp"; at: rig.spots[rig.eyes][0]; lid: root._lidL }
        Eye { source: root._dir + "ojo-" + rig.eyes + "-r.webp"; at: rig.spots[rig.eyes][1]; lid: root._lidR }
        Image {
            id: mouth
            visible: root._mouth > 0.05 && !root._faceless
            source: visible ? root._dir + "boca.webp" : ""
            width: root._r * 0.4; height: width; smooth: true; mipmap: true
            x: root.size / 2 + root._lx * 0.3 * root._r - width / 2
            y: root.size / 2 + (0.3 - root._ly * 0.26) * root._r - height / 2
            transform: Scale { origin.x: mouth.width / 2; origin.y: mouth.height / 2; xScale: 1.25 - 0.3 * root._mouth; yScale: 0.4 + 1.3 * root._mouth }
        }
    }

    // ── Manos: juntas y tímidas al enamorarse, arriba por turnos al bailar ──
    component Hand: Image {
        property int side: -1
        visible: root._hands > 0.04
        source: visible ? root._dir + "mano-violeta.webp" : ""
        width: root._r * 0.86; height: width; smooth: true; mipmap: true
        mirror: side > 0
        scale: root._hands
        readonly property real beat: visible && root._dance ? Math.sin(Math.PI * root._beatNow) * side : 0
        readonly property real px: root.state === "enamorado" ? side * (0.3 + 0.045 * Math.sin(root._t * 7)) : side * (1.2 + 0.08 * beat)
        readonly property real py: root.state === "enamorado" ? -0.78 + 0.03 * Math.sin(root._t * 7 + side) : -0.15 + 0.55 * beat
        x: root.size / 2 + (px * root._hands + root._dx) * root._r - width / 2
        y: root.size / 2 - (py * root._hands + root._dy + root._hop) * root._r - height / 2
        rotation: root.state === "enamorado" ? -side * 32 : side * (8 + 24 * beat)
    }
    readonly property real _beatNow: _dance && _t >= 0 ? Beat.phase() : 0
    Hand { side: -1 }
    Hand { side: 1 }

    // ── Detalles: corazones que suben, signo de pregunta ──
    Repeater {
        model: root._live && root.state === "enamorado" && root.size >= 40 && !root._calm ? 3 : 0
        Image {
            required property int index
            readonly property real p: (root._t * 0.45 + index / 3) % 1
            source: root._dir + "ojo-enamorado-l.webp"
            width: root._r * (0.5 + 0.12 * index); height: width; smooth: true; mipmap: true
            x: root.size / 2 + root._r * ([-0.95, 0.9, 0.35][index] + 0.12 * Math.sin(root._t * 2 + index * 2)) - width / 2
            y: root.size / 2 - root._r * (0.35 + 1.1 * p) - height / 2
            opacity: Math.sin(Math.PI * p) * 0.9
        }
    }
    Text {
        visible: root.state === "confundido" && root.size >= 32
        text: "?"
        color: Theme.textPrimary; font.family: Theme.fontUi; font.weight: Font.Bold; font.pixelSize: Math.max(11, root._r * 0.75)
        x: root.size / 2 + root._r * 0.92
        y: root.size / 2 - root._r * (1.45 + 0.05 * Math.sin(root._t * 3)) 
        rotation: 12
    }

    // con el botón apretado el mouse sigue llegando desde fuera del orbe: sin tope, los ojos se salían de la cara
    function _look(v) { return Math.max(-0.75, Math.min(0.75, v)) }
    property real _dragX: 0              // el mouse encima: lo sigue con la mirada
    property real _dragY: 0
    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onContainsMouseChanged: { rig.hover = containsMouse ? 1.08 : 1.0; if (!containsMouse) { root._dragX = 0; root._dragY = 0 } }
        onPositionChanged: m => { root._dragX = root._look((m.x / width - 0.5) * 1.8); root._dragY = root._look((0.5 - m.y / height) * 1.8); root._wake = Math.max(root._wake, 0.4) }
        onPressed: rig.hover = 0.92
        onCanceled: { rig.hover = 1.0; root._dragX = 0; root._dragY = 0 }
        onReleased: { rig.hover = containsMouse ? 1.08 : 1.0; if (!containsMouse) { root._dragX = 0; root._dragY = 0 } root._hv = 1.7; root._qv -= 3; root._wake = 1.2; Ribbit.poke() }
    }
}
