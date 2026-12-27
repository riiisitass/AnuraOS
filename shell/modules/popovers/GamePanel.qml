import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../../theme"
import "../../components"
import "../../services"

// Panel rápido del Modo Juego (Super + Mayús + G), sobre la partida:
// interruptor del Modo Juego, FPS en pantalla (MangoHud) con límite de cuadros,
// volumen de cada app que suena (juego, Discord…) y salida de emergencia del juego.
PopoverCard {
    id: pop
    name: "gamepanel"
    title: "Modo Juego"
    cardWidth: 400
    centered: true

    // ── límite de FPS: MangoHud relee su archivo al cambiarlo, así vale sin reiniciar el juego ──
    // Solo se toca un MangoHud.conf de AnuraOS (primera línea «# AnuraOS…», como el que trae el sistema) o
    // ninguno; en ese archivo se cambia solo la línea fps_limit. El MangoHud.conf propio del usuario no se toca.
    readonly property string mhConf: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/MangoHud/MangoHud.conf"
    property int fpsLimit: 0          // 0 = sin límite
    property bool userConf: false     // hay un MangoHud.conf propio del usuario
    FileView {
        id: mh
        path: pop.mhConf
        printErrors: false
        onLoaded: {
            const t = text()
            pop.userConf = t.trim() !== "" && t.indexOf("# AnuraOS") !== 0
            const m = t.match(/^fps_limit=(\d+)/m)
            pop.fpsLimit = m ? parseInt(m[1]) : 0
        }
        onLoadFailed: { pop.userConf = false; pop.fpsLimit = 0 }
    }
    function setLimit(n) {
        if (userConf) { Notifs.toast("Límite de FPS", "Tienes tu propio MangoHud.conf: agrega fps_limit=" + n + " ahí", "input-gaming-symbolic"); return }
        fpsLimit = n
        Quickshell.execDetached(["sh", "-c",
            'f="$1"; mkdir -p "$(dirname "$f")"; [ -s "$f" ] || printf "# AnuraOS: MangoHud\\n" > "$f"; sed -i "/^fps_limit=/d" "$f"; [ "$2" -gt 0 ] && printf "fps_limit=%s\\n" "$2" >> "$f"; true',
            "mh", mhConf, String(n)])
    }
    onOpenChanged: if (open) look()
    Component.onCompleted: if (open) look()
    function look() { mh.reload(); sure = false; front = ({}); frontProc.running = true }

    // ── el juego que quedó debajo del panel ── con el panel abierto Hyprland no tiene ventana activa: se
    // toma la última que tuvo el foco
    property var front: ({})
    property bool sure: false         // ya se pidió cerrar una vez: el segundo clic lo hace
    Timer { interval: 4000; running: pop.sure; onTriggered: pop.sure = false }
    Process {
        id: frontProc
        command: ["sh", "-c", "hyprctl clients -j | jq -c 'map(select(.mapped and .focusHistoryID == 0)) | .[0] // {} | {a: .address, t: .title, c: .class}'"]
        stdout: StdioCollector { onStreamFinished: { try { pop.front = JSON.parse(text) } catch (e) { pop.front = ({}) } } }
    }

    // ── apps que suenan ──
    readonly property var apps: Pipewire.nodes.values.filter(n => n.audio && n.isStream && (n.properties["media.class"] || "") === "Stream/Output/Audio")
    // se siguen todos los nodos: las propiedades de uno sin enlazar no se conocen todavía
    PwObjectTracker { objects: pop.open ? Pipewire.nodes.values : [] }
    function iconOf(n) {
        const p = n.properties || {}, b = (p["application.process.binary"] || "").toLowerCase()
        return p["application.icon-name"] || DesktopEntries.heuristicLookup(b)?.icon || b || "applications-multimedia"
    }
    function label(n) { const p = n.properties || {}; return p["application.name"] || n.description || n.name }

    // interruptores
    Repeater {
        model: [
            { t: "Modo Juego", s: "Quita efectos y avisos, y Ribbit deja libre su memoria", on: () => SystemStatus.gameMode, set: v => SystemStatus.setGameMode(v) },
            { t: "FPS en pantalla", s: "Cierra sesión y vuelve a entrar para verlos en tus juegos", on: () => Prefs.mangohud,
              set: v => { Prefs.set("mangohud", v); Quickshell.execDetached(["sh", "-c", 'd="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"; mkdir -p "$d"; if [ "$1" = 1 ]; then printf "MANGOHUD=1\\n" > "$d/90-anura-mangohud.conf"; else rm -f "$d/90-anura-mangohud.conf"; fi', "mangohud", v ? "1" : "0"]) } }
        ]
        Rectangle {
            required property var modelData
            width: pop.cardWidth - Theme.space4 * 2; height: Math.max(56, words.implicitHeight + Theme.space3 * 2)
            radius: Theme.radiusMd; color: Theme.surfaceHigh; border.width: 1; border.color: Theme.borderSpecular
            Column {
                id: words
                anchors { left: parent.left; leftMargin: Theme.space3; right: sw.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                spacing: 2
                Txt { width: parent.width; text: modelData.t; font.weight: Font.Medium; elide: Text.ElideRight }
                Txt { width: parent.width; text: modelData.s; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
            }
            Switch {
                id: sw; label: modelData.t
                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                checked: modelData.on()
                onToggled: on => modelData.set(on)
            }
        }
    }

    // límite de FPS
    Txt { width: parent.width; text: "Máximo de FPS"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
    SegTabs {
        readonly property var steps: [60, 120, 144, 0]
        width: parent.width
        model: ["60", "120", "144", "Sin límite"]
        current: steps.indexOf(pop.fpsLimit)
        onPicked: i => pop.setLimit(steps[i])
    }

    // volumen por app: bajar el juego y subir a los amigos sin salir de la partida
    Txt { visible: pop.apps.length > 0; width: parent.width; text: "Volumen de cada app"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
    Repeater {
        model: pop.apps.slice(0, 4)
        Item {
            required property var modelData
            width: pop.cardWidth - Theme.space4 * 2; height: 40
            Icon { id: ai; anchors.verticalCenter: parent.verticalCenter; size: 24; themeName: pop.iconOf(modelData) }
            Txt { id: an; width: 96; anchors { left: ai.right; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter } text: pop.label(modelData); elide: Text.ElideRight }
            Txt { id: av; width: 40; anchors { right: parent.right; verticalCenter: parent.verticalCenter } horizontalAlignment: Text.AlignRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
                  text: modelData.audio.muted ? "0 %" : Math.round(modelData.audio.volume * 100) + " %" }
            QSlider {
                anchors { left: an.right; leftMargin: Theme.space2; right: av.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                implicitHeight: 20
                value: modelData.audio.muted ? 0 : modelData.audio.volume
                onMoved: v => { modelData.audio.muted = false; modelData.audio.volume = v }
            }
        }
    }

    // salida de emergencia: dice qué va a cerrar y pide confirmarlo, porque se pierde lo no guardado
    GlassButton {
        visible: !!pop.front.a
        width: pop.cardWidth - Theme.space4 * 2
        danger: true
        themeIcon: "process-stop-symbolic"
        // el nombre de la app; los juegos no suelen tener uno y se usa el título de su ventana
        readonly property string what: { const t = DesktopEntries.heuristicLookup(pop.front.c || "")?.name || pop.front.t || pop.front.c || "la ventana"; return t.length > 28 ? t.slice(0, 27) + "…" : t }
        text: pop.sure ? "Se pierde lo no guardado. ¿Cerrar?" : "Forzar el cierre de «" + what + "»"
        onClicked: {
            if (!pop.sure) { pop.sure = true; return }
            Overlays.close(); Quickshell.execDetached(["anura-matar-juego", pop.front.a])
        }
    }
    Txt { visible: !!pop.front.a; width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
          text: "Si el juego no deja abrir este panel: Ctrl + Alt + Retroceso" }
}
