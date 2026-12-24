pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Cambio de modo oscuro ↔ claro con fundido: antes de cambiar se toma una foto de la pantalla (grim),
// se muestra encima de todo (ThemeFadeLayer en shell.qml), el tema cambia por debajo y la foto se
// desvanece. Así el fondo, el shell y las apps pasan juntos, sin el parpadeo de cada pieza por su lado.
// Todos los interruptores de modo usan ThemeFade.set(); si la foto falla, el cambio es directo.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    function shotOf(output) { return "file://" + dir + "/anura-tema-" + output + ".png?" + stamp }
    property bool showing: false        // la foto está encima
    readonly property bool busy: showing || grab.running
    property real fade: 1               // opacidad de la foto
    property int stamp: 0               // cambia la URL para que Image no use la caché
    property bool _target: true

    function set(dark) {
        // el cambio anterior todavía no se aplicó: solo cambia a dónde va. Comparar con Theme.isDark aquí perdía el
        // segundo de dos toques seguidos
        if (_pending) { _target = dark; return }
        if (dark === Theme.isDark) return
        if (showing || SystemStatus.gameMode) { Theme.isDark = dark; return }
        _target = dark
        grab.running = true
    }
    readonly property bool _pending: grab.running || swap.running
    function toggle() { set(!(_pending ? _target : Theme.isDark)) }
    function cleanup() {
        Quickshell.execDetached(["sh", "-c", 'rm -f -- "$1"/anura-tema-*.png', "limpiar", root.dir])
        gc()
    }

    Process {
        id: grab
        // una foto por monitor (cada capa muestra la suya a su escala); -l 0: PNG sin compresión, lo más rápido
        command: ["sh", "-c", 'd=$1; shift; for o in "$@"; do grim -l 0 -o "$o" "$d/anura-tema-$o.png" || exit 1; done', "sh", root.dir]
            .concat(Quickshell.screens.map(s => s.name))
        onExited: code => {
            if (code !== 0) { Theme.isDark = root._target; root.cleanup(); return }
            root.stamp++
            root.fade = 1
            root.showing = true
            swap.restart()
        }
    }
    // un instante para que la foto esté en pantalla antes de cambiar lo que tapa
    Timer { id: swap; interval: 60; onTriggered: { Theme.isDark = root._target; out.restart() } }
    SequentialAnimation {
        id: out
        PauseAnimation { duration: 40 }
        NumberAnimation { target: root; property: "fade"; to: 0; duration: Motion.settle; easing.type: Easing.InOutQuad }
        // la imagen se suelta (source "" y sin caché, en shell.qml) y las fotos se borran: viven en
        // XDG_RUNTIME_DIR, que es RAM (~8 MB por monitor 1080p en PNG sin comprimir)
        ScriptAction { script: { root.showing = false; Qt.callLater(root.cleanup) } }
    }
}
