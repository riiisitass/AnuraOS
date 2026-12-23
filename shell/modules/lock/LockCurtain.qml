import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Bloqueo al estilo iOS 26: una cortina con el fondo de pantalla y la hora baja desde
// arriba con el borde inferior curvo; al terminar de cubrir la pantalla abre hyprlock
// (que muestra lo mismo, así el paso no se nota). Al desbloquear, la cortina sube y
// descubre el escritorio. Se pide con: qs … ipc call lock now
// (hypridle, el menú de sesión y Personalizar usan eso; si el shell no corre, hyprlock directo).
// Fusión Anura (Personalizar › Fondo › «Animación al desbloquear»): en vez de subir, la cortina se
// abre con la onda «Gota de Cristal» desde el centro (components/FusionSurface.qml) y la barra y el
// dock entran justo detrás. En el live la cortina es el bloqueo y además toma el aspecto «Brisa de
// Lago» (zoom, desenfoque, agua y paralaje); bajo hyprlock queda plana como él, así el paso no salta.
PanelWindow {
    id: win
    WlrLayershell.namespace: "anura-lock"
    WlrLayershell.layer: WlrLayer.Overlay
    // en el live la propia cortina es el bloqueo (sin hyprlock): toma el teclado para que una tecla la suba
    WlrLayershell.keyboardFocus: live && active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
        function now(): void { win.lock() }
    }
    function lock() {
        if (active || locker.running) return
        active = true
        lin = 0
        surf.look = 0
        Quickshell.execDetached(["sh", "-c", 'mountpoint -q "$HOME/Bóveda" && fusermount3 -u "$HOME/Bóveda"'])
        curtain.y = -sh
        curtain.edge = 64
        down.start()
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
                source: win.active && !surf.ok && Wallpaper.source ? "file://" + Wallpaper.source : ""
                sourceSize.width: 1920
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
            }
            Rectangle { anchors.fill: parent; visible: !surf.ok; color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.1) : "transparent" }
            // micro-paralaje: el fondo sigue apenas al cursor mientras se mira el bloqueo (fuera de llvmpipe)
            HoverHandler {
                enabled: win.waiting && !Fusion.lowPower
                onPointChanged: surf.mouse = Qt.point(point.position.x / curtain.width * 2 - 1, point.position.y / curtain.height * 2 - 1)
            }
            // reloj, fecha y símbolo: se desvanecen al empezar la onda
            Item {
                id: face
                anchors.fill: parent
                opacity: 1 - Math.min(1, win.lin / 0.3)
                // símbolo de AnuraOS sobre la hora, en el mismo lugar y con la misma imagen que hyprlock
                // (de noche con sombra suave, de día sin halo)
                Image {
                    x: 116; y: curtain.height / 2 - 320 - 32
                    width: 64; height: 64
                    source: Qt.resolvedUrl("../../assets/anura-bloqueo-" + (Theme.isDark ? "noche" : "dia") + ".png")
                    sourceSize: Qt.size(128, 128)
                    smooth: true
                }
                // la hora en el mismo lugar que hyprlock
                Txt {
                    x: 120; y: curtain.height / 2 - 200 - height / 2
                    width: implicitWidth
                    text: Qt.formatTime(Clock.now, "HH:mm")
                    font.family: Prefs.lockClockStyle.f
                    font.pixelSize: Prefs.lockClockStyle.s; font.weight: Prefs.lockClockStyle.w
                    font.features: { "tnum": 1 }
                    color: Theme.isDark ? "white" : "#11151E"
                }
                Txt {
                    x: 124; y: curtain.height / 2 - 90 - height / 2
                    width: implicitWidth
                    text: Clock.longDate
                    font.pixelSize: 29
                    color: Theme.textSecondary
                }
            }
            // en cápsula de vidrio: suelta, sobre el agua de «Horizonte día» casi no se leía
            Rectangle {
                visible: win.waiting
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 120 - Theme.space2
                width: hint.implicitWidth + Theme.space6 * 2
                height: hint.implicitHeight + Theme.space3 * 2
                radius: height / 2
                color: Theme.glassElevated
                border.width: 1; border.color: Theme.borderSpecular
                Txt {
                    id: hint
                    anchors.centerIn: parent
                    width: implicitWidth
                    text: "Sesión en vivo · haz clic o pulsa una tecla para volver"
                    color: Theme.textPrimary
                    font.pixelSize: Theme.bodySize + 2
                }
            }
            MouseArea { anchors.fill: parent; enabled: win.waiting; cursorShape: Qt.PointingHandCursor; onClicked: win.unlockLive() }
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
        NumberAnimation { target: curtain; property: "y"; to: 0; duration: 480; easing.type: Easing.OutCubic }
        NumberAnimation { target: curtain; property: "edge"; to: 0; duration: 480; easing.type: Easing.InQuad }
        onFinished: {
            // tapados por la cortina: la barra y el dock esperan fuera de la pantalla para entrar tras la onda
            if (Prefs.unlockAnim && surf.ok) Fusion.chrome = 0
            if (win.live) { win.waiting = true; if (surf.ok) lookIn.start() }
            else locker.running = true
        }
    }
    // en el live la cortina es el bloqueo: toma el aspecto «Brisa de Lago» (zoom, desenfoque y velo)
    NumberAnimation { id: lookIn; target: surf; property: "look"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
    // «Gota de Cristal»: el anillo abre la cortina desde el centro; la barra y el dock entran entre el 30 y el 96 %
    NumberAnimation {
        id: wave
        target: win; property: "lin"; from: 0; to: 1; duration: 1250; easing.type: Easing.Linear
        onStarted: lookIn.stop()
        onFinished: { Fusion.chrome = 1; win.active = false; win.lin = 0 }
    }
    onLinChanged: if (wave.running) Fusion.chrome = Fusion.outCubic((lin - 0.30) / 0.66)
    // sube y descubre el escritorio
    SequentialAnimation {
        id: up
        PauseAnimation { duration: 80 }
        ParallelAnimation {
            NumberAnimation { target: curtain; property: "y"; to: -win.sh; duration: 520; easing.type: Easing.InOutCubic }
            NumberAnimation { target: curtain; property: "edge"; to: 64; duration: 260; easing.type: Easing.OutQuad }
        }
        onFinished: win.active = false
    }
}
