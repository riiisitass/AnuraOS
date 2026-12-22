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
            pop.userConf = t.trim() !== "" && t.indexOf("# AnuraOS") !== 0 && t.indexOf("# AnuraOS") !== 0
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
    onOpenChanged: if (open) mh.reload()

    // ── apps que suenan ──
    readonly property var apps: Pipewire.nodes.values.filter(n => n.audio && n.isStream && (n.properties["media.class"] || "") === "Stream/Output/Audio")
    // se siguen todos los nodos: las propiedades de uno sin enlazar no se conocen todavía
    PwObjectTracker { objects: pop.open ? Pipewire.nodes.values : [] }
    function label(n) { const p = n.properties || {}; return p["application.name"] || n.description || n.name }

    // interruptores
    Repeater {
        model: [
            { t: "Modo Juego", s: "Sin efectos ni avisos, mouse 1:1 y Ribbit fuera de la memoria", on: () => SystemStatus.gameMode, set: v => SystemStatus.setGameMode(v) },
            { t: "FPS en pantalla", s: "MangoHud · vale para los juegos que abras después de volver a entrar", on: () => Prefs.mangohud,
              set: v => { Prefs.set("mangohud", v); Quickshell.execDetached(["sh", "-c", 'd="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"; mkdir -p "$d"; if [ "$1" = 1 ]; then printf "MANGOHUD=1\\n" > "$d/90-anura-mangohud.conf"; else rm -f "$d/90-anura-mangohud.conf"; fi', "mangohud", v ? "1" : "0"]) } }
        ]
        Rectangle {
            required property var modelData
            width: pop.cardWidth - Theme.space4 * 2; height: 56
            radius: Theme.radiusMd; color: Theme.surfaceHigh; border.width: 1; border.color: Theme.borderSpecular
            Column {
                anchors { left: parent.left; leftMargin: Theme.space3; right: sw.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                spacing: 2
                Txt { width: parent.width; text: modelData.t; font.weight: Font.Medium; elide: Text.ElideRight }
                Txt { width: parent.width; text: modelData.s; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
            }
            Switch {
                id: sw
                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                checked: modelData.on()
                onToggled: on => modelData.set(on)
            }
        }
    }

    // límite de FPS
    Txt { width: parent.width; text: "Límite de cuadros (con MangoHud)"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
    Row {
        spacing: Theme.space2
        Repeater {
            model: [[60, "60"], [120, "120"], [144, "144"], [0, "Sin límite"]]
            Rectangle {
                required property var modelData
                readonly property bool on: pop.fpsLimit === modelData[0]
                height: 36; width: lt.implicitWidth + Theme.space4 * 2; radius: Theme.radiusSm
                color: on ? Theme.tonalContainer : Theme.hoverTint
                border.width: 1; border.color: "transparent"
                Txt { id: lt; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[1]; verticalAlignment: Text.AlignVCenter }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: pop.setLimit(parent.modelData[0]) }
            }
        }
    }

    // volumen por app: bajar el juego y subir a los amigos sin salir de la partida
    Txt { width: parent.width; text: pop.apps.length ? "Volumen de cada app" : "Ninguna app está sonando"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
    Repeater {
        model: pop.apps.slice(0, 4)
        Item {
            required property var modelData
            width: pop.cardWidth - Theme.space4 * 2; height: 40
            Txt { id: an; width: 120; anchors.verticalCenter: parent.verticalCenter; text: pop.label(modelData); elide: Text.ElideRight }
            QSlider {
                anchors { left: an.right; leftMargin: Theme.space3; right: parent.right; verticalCenter: parent.verticalCenter }
                implicitHeight: 20
                value: modelData.audio.muted ? 0 : modelData.audio.volume
                onMoved: v => { modelData.audio.muted = false; modelData.audio.volume = v }
            }
        }
    }

    // salida de emergencia
    GlassButton {
        width: pop.cardWidth - Theme.space4 * 2
        danger: true
        themeIcon: "process-stop-symbolic"
        text: "Cerrar el juego del frente (Ctrl+Alt+Retroceso)"
        onClicked: { Overlays.close(); Quickshell.execDetached(["anura-matar-juego"]) }
    }
}
