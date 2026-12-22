pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Fusión Anura: estado compartido de la onda del desbloqueo y del inicio de sesión
// (components/FusionSurface.qml dibuja; modules/lock/LockCurtain.qml y FusionIntro.qml la animan).
Singleton {
    id: root

    // barra y dock: 0 = escondidos tras el bloqueo, 1 = en su lugar. Durante la onda entran
    // justo detrás del anillo (TopBar y Dock se desplazan con esto; quieto en 1 no cuesta nada)
    // Arranca en 0: al iniciar la sesión la intro decide en unos milisegundos; si no hay intro, shell.qml
    // la pone en 1 (y un seguro la pone en 1 a los 4 s pase lo que pase). Así la barra y el dock no
    // asoman un instante antes de la intro.
    property real chrome: 0
    Timer { interval: 4000; running: true; onTriggered: if (!root.introRunning) root.chrome = 1 }
    property bool introRunning: false

    // llvmpipe o máquina virtual: la onda sigue, pero sin desenfoque de 9 muestras, agua ni paralaje
    property bool lowPower: true
    Process {
        running: true
        command: ["sh", "-c", "systemd-detect-virt -q && { echo bajo; exit; }; command -v glxinfo >/dev/null || { echo alto; exit; }; glxinfo -B 2>/dev/null | grep -qiE 'llvmpipe|softpipe' && echo bajo || echo alto"]
        stdout: StdioCollector { onStreamFinished: root.lowPower = this.text.trim() !== "alto" }
    }

    // agua en el bloqueo: automática en los fondos de lago, o siempre / nunca según Personalizar › Fondo
    readonly property bool lakeWallpaper: /^lago-/.test(Wallpaper.baseName(Wallpaper.source))
    readonly property bool water: Prefs.lockWater === "si" || (Prefs.lockWater === "auto" && lakeWallpaper)

    // color del destello: el dominante del fondo (lo mide Wallpaper.qml)
    readonly property vector3d tint: Qt.vector3d(Theme.wallTint.r, Theme.wallTint.g, Theme.wallTint.b)

    // OutCubic, para las curvas que se arman a mano desde un avance lineal
    function outCubic(t) { const u = 1 - Math.max(0, Math.min(1, t)); return 1 - u * u * u }
}
