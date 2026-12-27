import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Bloqueo al estilo iOS 26: una cortina con el fondo de pantalla y la hora baja desde
// arriba con el borde inferior curvo; al terminar de cubrir la pantalla bloquea LockScreen.qml
// (que muestra lo mismo, así el paso no se nota) o hyprlock si se eligió el bloqueo clásico. Al desbloquear, la cortina sube y
// descubre el escritorio. Se pide con: qs … ipc call lock now
// (hypridle, el menú de sesión y Personalizar usan eso; si el shell no corre, hyprlock directo).
// Fusión Anura (Personalizar › Fondo › «Animación al desbloquear»): en vez de subir, la cortina se
// abre con la onda «Gota de Cristal» desde el centro (components/FusionSurface.qml) y la barra y el
// dock entran justo detrás. En el live la cortina es el bloqueo y además toma el aspecto «Brisa de
// Lago» (zoom, desenfoque y agua; el fondo no sigue al cursor); bajo hyprlock queda plana como él, así el paso no salta.
PanelWindow {
    id: win
    WlrLayershell.namespace: "anura-lock"
    WlrLayershell.layer: WlrLayer.Overlay
    // toma el teclado desde que empieza a bajar: lo que se escribe ya no llega a las ventanas. En el live,
    // donde la cortina es el bloqueo, lo conserva para que una tecla la suba
    WlrLayershell.keyboardFocus: down.running || secure.active || (live || preview) && active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: active
    // mientras baja o sube no deja pasar clics al escritorio
    mask: Region { item: curtain }

    property bool active: false
    // con la pantalla bloqueada el fondo animado se pausa
    onActiveChanged: VideoWall.locked = active
    // sesión en vivo: la cuenta no tiene contraseña y hyprlock no deja entrar con el campo vacío,
    // así que la cortina baja igual pero se levanta con un clic o una tecla
    property bool live: false
    property bool preview: false
    property bool waiting: false      // cortina abajo, esperando el clic o la tecla (solo en vivo)
    Process {
        running: true
        command: ["sh", "-c", "test -d /run/archiso && echo live"]
        stdout: StdioCollector { onStreamFinished: win.live = text.trim() === "live" }
    }
    // al tomar el teclado puede llegar una tecla que se venía apretando: no cuenta lo que pase en el primer medio segundo
    onWaitingChanged: if (waiting) settle.restart()
    Timer { id: settle; interval: 600 }
    function unlockLive() { if (waiting && !settle.running) release() }
    // avance lineal de la onda (0→1 en 1250 ms): de él salen el anillo, el pulso, la barra y el dock
    property real lin: 0
    readonly property bool fusing: surf.ok
    function release() {
        waiting = false
        if (Prefs.unlockAnim && surf.ok) { wave.start(); return }
        Fusion.chrome = 1
        up.start()
    }
    readonly property real sh: screen ? screen.height : 1080

    IpcHandler {
        target: "lock"
        function now(): void {
            // con la vista previa abierta la cortina ya está abajo: hay que bloquear de verdad. Antes se quedaba
            // así, parecía bloqueado y se entraba con un clic
            const shown = win.preview && win.waiting
            // en plena animación de desbloqueo (o con la vista previa a medio bajar): se corta y se bloquea desde cero
            if (wave.running) wave.finish()
            else if (up.running) { up.stop(); win.active = false; Fusion.chrome = 1 }
            win.preview = false
            if (shown) { if (!win.live) { win.waiting = false; win.engage() } }
            else win.lock()
        }
        function preview(): void { if (win.active) return; win.preview = true; win.lock() }
    }
    function lock() {
        if (active || locker.running || secure.active) return
        active = true
        lin = 0
        face.awake = false
        surf.look = 0
        if (!preview) Quickshell.execDetached(["anura-boveda", "cerrar", "--forzar"])
        curtain.y = -sh
        curtain.edge = 64
        down.start()
    }

    function engage() { if (Prefs.lockClassic) locker.running = true; else secure.engage() }

    LockScreen {
        id: secure
        // tapada por el bloqueo, la cortina toma ya el mismo aspecto (zoom, desenfoque y velo): al abrirse
        // la onda «Gota de Cristal» parte de la misma imagen, sin salto
        onCovered: { face.awake = true; if (surf.ok) surf.look = 1 }      // tapada, la hora ya toma la postura de quien entra
        onOpened: { if (surf.ok) surf.look = 1; win.release() }
        onUnavailable: locker.running = true
    }
    Process {
        id: locker
        // su salida va a /dev/null: si el shell se reinicia con la pantalla bloqueada, hyprlock moría al escribir
        // en una tubería cortada justo al desbloquear, y Hyprland dejaba su pantalla de error
        // con la pantalla bloqueada nadie te escucha: el micrófono se silencia y vuelve como estaba al entrar
        command: ["sh", "-c", "pidof hyprlock >/dev/null && exit 0; m=0; wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q MUTED || { wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 1 && m=1; }; hyprlock >/dev/null 2>&1 </dev/null; [ $m = 1 ] && wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0; true"]
        onExited: win.release()
    }

    Item {
        id: curtain
        width: win.screen ? win.screen.width : 1920; height: win.sh
        y: -win.sh
        property real edge: 64      // curva del borde inferior mientras se mueve
        clip: true
        Rectangle {
            anchors.fill: parent
            // con la onda el interior se vuelve transparente: aquí no puede haber color debajo
            color: win.fusing ? "transparent" : Theme.glassBase
            bottomLeftRadius: curtain.edge; bottomRightRadius: curtain.edge
            clip: true
            // el fondo solo se carga mientras la cortina está a la vista (fuera de eso no ocupa memoria)
            FusionSurface {
                id: surf
                anchors.fill: parent
                source: win.active ? Wallpaper.source : ""
                look: 0
                // la onda nace en la foto de quien entra
                origin: Qt.point(0.5, 1 - 208 / Math.max(400, height))
                // de noche atenúa un 10 % igual que hyprlock; de día deja el fondo limpio
                dim: Theme.isDark ? 0.1 : 0
                unlock: Fusion.outCubic(win.lin)
                pulse: Math.sin(Math.PI * win.lin)
                breathing: win.waiting
                // el interior del anillo se abre solo durante la onda (y entra en 100 ms, sin agujero de golpe)
                reveal: wave.running ? Math.min(1, win.lin * 8) : 0
            }
            // sin el shader (o si falla): la imagen plana y la atenuación de siempre
            Image {
                anchors.fill: parent
                visible: !surf.ok
                source: win.active && !surf.ok && Wallpaper.source ? Paths.url(Wallpaper.source) : ""
                sourceSize.width: 1920
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
            }
            Rectangle { anchors.fill: parent; visible: !surf.ok; color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.1) : "transparent" }
            // reloj, fecha y símbolo: se desvanecen al empezar la onda
            Item {
                id: face
                property bool awake: false
                anchors.fill: parent
                opacity: 1 - Math.min(1, win.lin / 0.3)
                LockFace { anchors.fill: parent; visible: !win.waiting; awake: face.awake; live: win.active; fondo: surf }
            }
            // clic fuera de la música o la hora: abrir. Va debajo del bloqueo, que se queda con sus propios clics
            MouseArea { anchors.fill: parent; enabled: win.waiting; cursorShape: Qt.PointingHandCursor; onClicked: win.unlockLive() }
            // vista previa y sesión en vivo: el bloqueo completo, sin contraseña
            Loader {
                anchors.fill: parent
                active: win.waiting
                sourceComponent: LockView { preview: true; noPass: !win.preview; behind: surf }
            }
            // en cápsula de vidrio: suelta, sobre el agua de «Horizonte día» casi no se leía
            Rectangle {
                visible: win.waiting
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.preview ? 24 : parent.height - 60 - height
                width: hint.implicitWidth + Theme.space6 * 2
                height: hint.implicitHeight + Theme.space3 * 2
                radius: height / 2
                color: Theme.glassElevated
                border.width: 1; border.color: Theme.borderSpecular
                Txt {
                    id: hint
                    anchors.centerIn: parent
                    width: implicitWidth
                    text: win.preview ? "Vista previa · arrastra la hora para moverla · haz clic en el fondo para volver" : "Haz clic o presiona una tecla para iniciar sesión"
                    color: Theme.textPrimary
                    font.pixelSize: Theme.bodySize + 2
                }
            }
            Item { anchors.fill: parent; focus: win.waiting; Keys.onReleased: e => { if (!e.isAutoRepeat) win.unlockLive() } }
            // brillo de vidrio en el canto curvo
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2; color: Qt.rgba(1, 1, 1, 0.5)
                opacity: curtain.edge > 4 ? 1 : 0
            }
        }
    }

    // baja: rápido al principio, se asienta suave; la curva se aplana al llegar
    ParallelAnimation {
        id: down
        NumberAnimation { target: curtain; property: "y"; to: 0; duration: Motion.enter; easing.type: Easing.OutCubic }
        NumberAnimation { target: curtain; property: "edge"; to: 0; duration: Motion.enter; easing.type: Easing.InQuad }
        onFinished: {
            // tapados por la cortina: la barra y el dock esperan fuera de la pantalla para entrar tras la onda
            if (Prefs.unlockAnim && surf.ok) Fusion.chrome = 0
            if (win.live || win.preview) { win.waiting = true; if (surf.ok) lookIn.start() }
            else win.engage()
        }
    }
    // en el live la cortina es el bloqueo: toma el aspecto «Brisa de Lago» (zoom, desenfoque y velo)
    NumberAnimation { id: lookIn; target: surf; property: "look"; from: 0; to: 1; duration: Motion.pulse; easing.type: Easing.OutCubic }
    // «Gota de Cristal»: el anillo abre la cortina desde el centro; la barra y el dock entran entre el 30 y el 96 %
    // Avanza con los cuadros que de verdad salen a la pantalla (tope de 200 ms por cuadro): justo al abrir, el
    // primero puede tardar, y con un reloj normal la onda se perdía entera en un equipo lento
    QtObject {
        id: wave
        property bool running: false
        property real last: 0
        function start() { lookIn.stop(); last = 0; running = true; guard.restart(); win.lin = 0.001 }
        function step() {
            const now = Date.now(), dt = last ? Math.min(200, now - last) : 16
            last = now
            win.lin = Math.min(1, win.lin + dt / Motion.fusionWave)
            if (win.lin >= 1) finish()
        }
        function finish() { running = false; guard.stop(); Fusion.chrome = 1; win.active = false; win.lin = 0 }
    }
    Connections { target: surf.Window.window; enabled: wave.running; function onFrameSwapped() { if (wave.running) wave.step() } }
    // si la pantalla deja de pedir cuadros (se apagó, se desconectó), la cortina no se queda puesta
    Timer { id: guard; interval: 5000; onTriggered: wave.finish() }
    onLinChanged: if (wave.running) Fusion.chrome = Fusion.outCubic((lin - 0.30) / 0.66)
    // sube y descubre el escritorio
    SequentialAnimation {
        id: up
        PauseAnimation { duration: Motion.nudge }
        ParallelAnimation {
            NumberAnimation { target: curtain; property: "y"; to: -win.sh; duration: Motion.enter; easing.type: Easing.InOutCubic }
            NumberAnimation { target: curtain; property: "edge"; to: 64; duration: Motion.release; easing.type: Easing.OutQuad }
        }
        onFinished: win.active = false
    }
}
