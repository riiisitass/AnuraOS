pragma Singleton
import QtQuick
import Quickshell

// Nombres que se entienden a la primera para apps que traen uno técnico o en inglés («File Roller» → «Archivos
// comprimidos»). El nombre original sigue sirviendo para buscarlas y se ve debajo en los resultados.
Singleton {
    readonly property var names: ({
        "btrfs-assistant": "Restaurar (avanzado)",
        "io.github.celluloid_player.celluloid": "Reproductor de video",
        "io.missioncenter.missioncenter": "Administrador de tareas",
        "mpv": "Reproductor de video simple",
        "nm-connection-editor": "Redes (avanzado)",
        "nvtop": "Uso de la gráfica",
        "org.gnome.baobab": "Espacio en disco",
        "org.gnome.fileroller": "Archivos comprimidos",
        "org.pulseaudio.pavucontrol": "Volumen (avanzado)",
        "satty": "Editar captura",
        "com.gabm.satty": "Editar captura",
        "system-config-printer": "Impresoras"
    })
    function own(e) { return !e || e.action === true ? "" : names[String(e.id || "").toLowerCase().replace(/\.desktop$/, "")] || "" }
    function label(e) { return own(e) || e?.name || "" }
}
