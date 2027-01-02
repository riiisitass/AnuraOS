pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Ecualizador de 10 bandas (Personalizar › Sonidos). El filtro es un servicio aparte (anura-ecualizador.service,
// /usr/share/anura/ecualizador.conf): un «filtro inteligente» que se pone delante de la salida elegida y la sigue.
// Encenderlo o apagarlo no reinicia PipeWire; las ganancias se cambian en vivo (pw-cli … Props), sin cortes.
Singleton {
    id: root
    readonly property var freqs: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    readonly property real range: 12          // ±12 dB
    // presets con nombres que se entienden; «Personalizado» aparece solo al mover una banda a mano
    readonly property var presets: [
        { id: "plano",   t: "Plano",        g: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { id: "graves",  t: "Más graves",   g: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0] },
        { id: "voces",   t: "Voces claras", g: [-3, -2, -1, 0, 2, 4, 4, 3, 1, 0] },
        { id: "agudos",  t: "Más agudos",   g: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6] },
        { id: "musica",  t: "Música",       g: [4, 3, 1, 0, -1, 0, 1, 2, 3, 3] },
        { id: "cine",    t: "Películas",    g: [5, 4, 2, 0, 0, 2, 3, 2, 1, 0] },
        { id: "juegos",  t: "Juegos",       g: [3, 2, 0, -1, 0, 2, 3, 4, 3, 1] },
        { id: "noche",   t: "De noche",     g: [-4, -3, -1, 0, 1, 2, 2, 1, -1, -2] }
    ]

    property bool on: false
    property bool busy: false

    function setOn(v) {
        on = v; busy = true
        Notifs.run(["sh", "-c", 'u=anura-ecualizador.service; [ "$1" = 1 ] || exec systemctl --user disable --now "$u"; '
            + 'systemctl --user enable --now "$u"', "ecualizador", v ? "1" : "0"],
            null,
            ["No se pudo cambiar el ecualizador", "El filtro de sonido no respondió", "dialog-warning-symbolic"],
            ok => { root.busy = false; if (!ok) root.on = !v; else if (v) push.restart() })
    }
    function usePreset(id) {
        const p = presets.find(x => x.id === id); if (!p) return
        Prefs.set("eqPreset", id); Prefs.set("eqGains", p.g.slice()); push.restart()
    }
    function setGain(i, db) {
        const g = Prefs.eqGains.slice(); g[i] = Math.round(Math.max(-range, Math.min(range, db)) * 2) / 2
        if (g[i] === Prefs.eqGains[i]) return
        Prefs.set("eqGains", g); if (Prefs.eqPreset !== "personalizado") Prefs.set("eqPreset", "personalizado"); push.restart()
    }

    // ganancias al filtro: espera a que exista (al encender o al iniciar sesión tarda un momento)
    Timer { id: push; interval: 60; onTriggered: { if (!root.on) return; send.running = false; send.running = true } }
    Process {
        id: send
        command: ["sh", "-c", 'for i in $(seq 40); do id=$(pw-dump Node 2>/dev/null | jq -r \'.[] | select(.info.props["node.name"] == "anura-eq") | .id\' | head -1); '
            + '[ -n "$id" ] && exec pw-cli s "$id" Props "{ params = [ $1 ] }" >/dev/null; sleep 0.25; done; exit 1',
            "sh", Prefs.eqGains.map((g, i) => '"b' + (i + 1) + ':Gain" ' + Number(g).toFixed(1)).join(" ")]
    }
    // al iniciar sesión: ¿está encendido? Si lo está, se le mandan las ganancias guardadas
    Process {
        running: true
        command: ["systemctl", "--user", "is-enabled", "-q", "anura-ecualizador.service"]
        onExited: code => { root.on = code === 0; if (root.on) push.restart() }
    }
}
