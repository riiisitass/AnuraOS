import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Ranitax Store (Figma Frame 13): buscador, filtros Todos/Flatpak/Repo,
// destacados, grilla de apps con su origen y estado. Busca de verdad en
// pacman y Flathub; instalar abre Kitty con el comando (pide contraseña ahí).
// Abrir: qs … ipc call app store
AppWindow {
    id: win
    heading: "Ranitax Store"
    sidebarWidth: 300

    property string cat: "inicio"
    property string source: "todos"          // todos | flatpak | repo
    property string query: ""
    property var installed: ({})             // id/pkg → true
    property int total: 0
    property var results: []                 // búsqueda real
    property var updates: []

    function show() { open(); refresh() }
    function refresh() { inst.running = true; count.running = true }

    readonly property var catalog: [
        { n: "Discord", d: "Chat de voz y texto", src: "flatpak", id: "com.discordapp.Discord", c: "internet", icon: "discord", featured: true },
        { n: "Flatseal", d: "Permisos de Flatpak", src: "flatpak", id: "com.github.tchx84.Flatseal", c: "sistema", icon: "com.github.tchx84.Flatseal", featured: true },
        { n: "Spotify", d: "Música en streaming", src: "flatpak", id: "com.spotify.Client", c: "multimedia", icon: "spotify", featured: true },
        { n: "Heroic", d: "Lanzador Epic / GOG", src: "flatpak", id: "com.heroicgameslauncher.hgl", c: "juegos", icon: "com.heroicgameslauncher.hgl" },
        { n: "Lutris", d: "Juegos y launchers", src: "repo", id: "lutris", c: "juegos", icon: "lutris" },
        { n: "Steam", d: "Plataforma de juegos", src: "repo", id: "steam", c: "juegos", icon: "steam" },
        { n: "Bottles", d: "Apps de Windows", src: "flatpak", id: "com.usebottles.bottles", c: "juegos", icon: "com.usebottles.bottles" },
        { n: "GIMP", d: "Editor de imágenes", src: "flatpak", id: "org.gimp.GIMP", c: "multimedia", icon: "gimp" },
        { n: "LibreOffice", d: "Suite de ofimática", src: "repo", id: "libreoffice-fresh", c: "trabajo", icon: "libreoffice-main" },
        { n: "OBS Studio", d: "Grabación y streaming", src: "flatpak", id: "com.obsproject.Studio", c: "multimedia", icon: "com.obsproject.Studio" },
        { n: "VS Code", d: "Editor de código", src: "repo", id: "code", c: "trabajo", icon: "code" },
        { n: "Rhythmbox", d: "Reproductor de música", src: "repo", id: "rhythmbox", c: "multimedia", icon: "rhythmbox" },
        { n: "Firefox", d: "Navegador web", src: "repo", id: "firefox", c: "internet", icon: "firefox" },
        { n: "Thunderbird", d: "Correo electrónico", src: "repo", id: "thunderbird", c: "internet", icon: "thunderbird" },
        { n: "VLC", d: "Reproductor de video", src: "repo", id: "vlc", c: "multimedia", icon: "vlc" },
        { n: "Obsidian", d: "Notas en Markdown", src: "flatpak", id: "md.obsidian.Obsidian", c: "trabajo", icon: "md.obsidian.Obsidian" },
        { n: "GNOME Disks", d: "Discos y particiones", src: "repo", id: "gnome-disk-utility", c: "sistema", icon: "org.gnome.DiskUtility" },
        { n: "Mission Center", d: "Monitor del sistema", src: "flatpak", id: "io.missioncenter.MissionCenter", c: "sistema", icon: "io.missioncenter.MissionCenter" }
    ]

    readonly property var shown: {
        if (cat === "actualizaciones") return updates
        let l = query.trim().length > 1 ? results : catalog.filter(a => !a.featured || cat !== "inicio")
        if (cat === "instaladas") l = catalog.filter(a => installed[a.id])
        else if (cat !== "inicio" && query.trim().length <= 1) l = l.filter(a => a.c === cat)
        if (source !== "todos") l = l.filter(a => a.src === source)
        return l
    }

    function install(a) {
        const cmd = a.src === "flatpak" ? "flatpak install -y flathub " + a.id : "sudo pacman -S --needed " + a.id
        Quickshell.execDetached(["kitty", "--title", "Ranitax Store · " + a.n, "sh", "-c", cmd + '; echo; echo "Listo. Puedes cerrar esta ventana."; read _'])
        recheck.restart()
    }
    function launch(a) {
        const e = DesktopEntries.heuristicLookup(a.icon) ?? DesktopEntries.heuristicLookup(a.id) ?? DesktopEntries.heuristicLookup(a.n)
        if (e) e.execute(); else Quickshell.execDetached(["sh", "-c", a.src === "flatpak" ? "flatpak run " + a.id : a.id])
    }
    Timer { id: recheck; interval: 15000; repeat: true; triggeredOnStart: false; property int n: 0; onTriggered: { win.refresh(); if (++n > 20) { stop(); n = 0 } } }

    Process {
        id: inst
        command: ["sh", "-c", "pacman -Qq 2>/dev/null; flatpak list --app --columns=application 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { const o = {}; text.split("\n").forEach(l => { if (l) o[l.trim()] = true }); win.installed = o } }
    }
    Process {
        id: count
        command: ["sh", "-c", "a=$(pacman -Slq 2>/dev/null | wc -l); b=$(flatpak remote-ls --app flathub 2>/dev/null | wc -l); echo $((a+b))"]
        stdout: StdioCollector { onStreamFinished: win.total = parseInt(text.trim()) || 0 }
    }
    Process {
        id: search
        property string q: ""
        command: ["sh", "-c", 'pacman -Ss "$1" 2>/dev/null | paste - - | head -30 | sed "s/^[^/]*\\/\\([^ ]*\\) [^\\t]*\\t */R\\t\\1\\t/"; flatpak search --columns=name,application,description "$1" 2>/dev/null | head -30 | sed "s/^/F\\t/"', "sh", q]
        stdout: StdioCollector {
            onStreamFinished: {
                win.results = text.split("\n").filter(l => l.length).map(l => {
                    const p = l.split("\t")
                    return p[0] === "F" ? { n: p[1], id: p[2], d: p[3] ?? "", src: "flatpak", icon: p[2], c: "" }
                                        : { n: p[1], id: p[1], d: (p[2] ?? "").trim(), src: "repo", icon: p[1], c: "" }
                }).filter(a => a.id)
            }
        }
    }
    Timer { id: debounce; interval: 350; onTriggered: if (win.query.trim().length > 1) { search.q = win.query.trim(); search.running = true } }
    onQueryChanged: debounce.restart()
    Process {
        id: upd
        command: ["sh", "-c", "checkupdates 2>/dev/null | awk '{print \"R\\t\"$1\"\\t\"$2\" → \"$4}'; flatpak remote-ls --updates --columns=name,application,version 2>/dev/null | sed 's/^/F\\t/'"]
        stdout: StdioCollector {
            onStreamFinished: win.updates = text.split("\n").filter(l => l).map(l => {
                const p = l.split("\t")
                return p[0] === "F" ? { n: p[1], id: p[2], d: p[3] ?? "", src: "flatpak", icon: p[2], update: true } : { n: p[1], id: p[1], d: p[2], src: "repo", icon: p[1], update: true }
            })
        }
    }
    onCatChanged: if (cat === "actualizaciones") upd.running = true

    sidebar: Item {
        anchors.fill: parent
        Column {
            width: parent.width
            spacing: 2
            Repeater {
                model: [["inicio", "Inicio"], ["juegos", "Juegos"], ["internet", "Internet"], ["multimedia", "Multimedia"], ["trabajo", "Trabajo"], ["sistema", "Sistema"], ["instaladas", "Instaladas"], ["actualizaciones", "Actualizaciones"]]
                Rectangle {
                    required property var modelData
                    readonly property bool on: win.cat === modelData[0]
                    width: parent.width; height: 40; radius: Theme.radiusXs + 2
                    color: on ? "transparent" : sm.containsMouse ? Theme.hoverTint : "transparent"
                    gradient: on ? sg : null
                    Gradient { id: sg; orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.accentPurple } GradientStop { position: 1; color: Qt.lighter(Theme.accentPurple, 1.25) } }
                    Txt { anchors.verticalCenter: parent.verticalCenter; x: Theme.space3; width: parent.width - x * 2; text: modelData[1]; color: parent.on ? "white" : Theme.textPrimary; font.weight: parent.on ? Font.DemiBold : Font.Normal }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.cat = modelData[0]; win.query = ""; q.text = "" } }
                }
            }
        }
        GlassButton {
            anchors.bottom: parent.bottom
            width: parent.width; height: 48; radius: Theme.radiusMd
            text: count.running ? "Actualizando…" : "Actualizar catálogo"
            onClicked: Quickshell.execDetached(["kitty", "--title", "Ranitax Store · catálogo", "sh", "-c", 'sudo pacman -Sy; flatpak update --appstream; echo; echo "Listo."; read _'])
        }
    }

    component Chip: Rectangle {
        property string label
        property bool green
        width: cl.implicitWidth + Theme.space4; height: 22; radius: 6
        color: green ? Theme.success : Theme.hoverTint
        border.width: green ? 0 : 1; border.color: Theme.borderSpecular
        Txt { id: cl; anchors.centerIn: parent; width: implicitWidth; text: parent.label; font.pixelSize: Theme.labelSize - 1; color: parent.green ? "white" : Theme.textPrimary }
    }
    component AppIcon: Rectangle {
        property var app
        width: 52; height: 52; radius: 14
        color: Theme.pressTint
        Icon { id: ai; anchors.centerIn: parent; themeName: parent.app.icon; size: 40 }
    }

    Item {
        anchors.fill: parent
        anchors.margins: Theme.space6 + Theme.space2

        // buscador y filtros
        Row {
            id: top
            width: parent.width
            spacing: Theme.space3
            Rectangle {
                width: parent.width - filters.width - countL.width - Theme.space3 * 2; height: 48; radius: Theme.radiusMd
                color: Theme.hoverTint; border.width: 1; border.color: q.activeFocus ? Theme.accentPurple : Theme.borderSpecular
                Icon { id: si; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.textSecondary }
                TextInput {
                    id: q
                    anchors { left: si.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 1
                    onTextChanged: win.query = text
                    Txt { anchors.fill: parent; visible: q.text === ""; text: "Buscar aplicaciones"; color: Theme.textSecondary; verticalAlignment: Text.AlignVCenter }
                }
            }
            Row {
                id: filters
                spacing: Theme.space2
                Repeater {
                    model: [["todos", "Todos"], ["flatpak", "Flatpak"], ["repo", "Repo"]]
                    Rectangle {
                        required property var modelData
                        readonly property bool on: win.source === modelData[0]
                        width: fl.implicitWidth + 44; height: 48; radius: 24
                        color: on ? Theme.accentPurple : Theme.hoverTint
                        border.width: on ? 0 : 1; border.color: Theme.borderSpecular
                        Txt { id: fl; anchors.centerIn: parent; width: implicitWidth; text: modelData[1]; color: parent.on ? "white" : Theme.textPrimary; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.source = modelData[0] }
                    }
                }
            }
            Txt { id: countL; anchors.verticalCenter: parent.verticalCenter; width: 150; horizontalAlignment: Text.AlignRight; text: win.total > 0 ? win.total.toLocaleString(Qt.locale("es_CL"), "f", 0) + " aplicaciones" : ""; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        }

        // destacados
        Rectangle {
            id: hero
            visible: win.cat === "inicio" && win.query.trim().length <= 1
            y: top.height + Theme.space6
            width: parent.width; height: visible ? 148 : 0
            radius: Theme.radiusLg
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Theme.accentPurple, 0.35) }
                GradientStop { position: 1; color: Qt.alpha(Theme.accentPurple, 0.75) }
            }
            border.width: 1; border.color: Theme.borderSpecular
            Column {
                x: Theme.space6; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Txt { width: implicitWidth; text: "Destacados"; font.pixelSize: Theme.titleSize; font.weight: Font.Bold }
                Txt { width: implicitWidth; text: "Lo mejor para tu RanitaxOS"; color: Theme.textSecondary }
            }
            Row {
                anchors { right: parent.right; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
                spacing: Theme.space4
                Repeater {
                    model: win.catalog.filter(a => a.featured)
                    Rectangle {
                        required property var modelData
                        width: 210; height: 92; radius: Theme.radiusMd
                        color: Theme.hoverTint; border.width: 1; border.color: Theme.borderSpecular
                        AppIcon { app: modelData; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48 }
                        Column {
                            x: 72; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80
                            Txt { width: parent.width; text: modelData.n; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
                            Txt { width: parent.width; text: win.installed[modelData.id] ? "Instalada" : "Obtener"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.installed[modelData.id] ? win.launch(modelData) : win.install(modelData) }
                    }
                }
            }
        }

        // grilla
        GridView {
            id: grid
            y: hero.y + hero.height + Theme.space6
            width: parent.width; height: parent.height - y
            cellWidth: width / 3; cellHeight: 152
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.shown
            delegate: Item {
                required property var modelData
                width: grid.cellWidth; height: grid.cellHeight
                readonly property bool isIn: !!win.installed[modelData.id] && !modelData.update
                Rectangle {
                    anchors.fill: parent; anchors.rightMargin: Theme.space6; anchors.bottomMargin: Theme.space6
                    radius: Theme.radiusLg
                    color: Theme.hoverTint; border.width: 1; border.color: Theme.borderSpecular
                    AppIcon { id: ic; app: modelData; x: Theme.space4; y: Theme.space4 }
                    Column {
                        anchors { left: ic.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; top: ic.top }
                        Txt { width: parent.width; text: modelData.n; font.weight: Font.Bold; font.pixelSize: Theme.bodySize + 3; elide: Text.ElideRight }
                        Txt { width: parent.width; text: modelData.d; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                    }
                    Row {
                        anchors { left: ic.right; leftMargin: Theme.space3; bottom: parent.bottom; bottomMargin: Theme.space4 }
                        spacing: Theme.space2
                        Chip { visible: !parent.parent.parent.isIn; label: modelData.src === "flatpak" ? "Flatpak" : "Repo" }
                        Chip { visible: parent.parent.parent.isIn; green: true; label: "Instalada"; width: 120 }
                    }
                    GlassButton {
                        anchors { right: parent.right; rightMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space3 }
                        width: 110; height: 36; radius: Theme.radiusXs + 2
                        text: modelData.update ? "Actualizar" : parent.parent.isIn ? "Abrir" : "Instalar"
                        onClicked: parent.parent.isIn ? win.launch(modelData) : win.install(modelData)
                    }
                }
            }
        }
        Txt {
            visible: grid.count === 0
            anchors.centerIn: grid
            width: implicitWidth
            text: win.cat === "actualizaciones" ? (upd.running ? "Buscando actualizaciones…" : "Todo está al día") : search.running ? "Buscando…" : "No hay apps para mostrar"
            color: Theme.textSecondary
        }
    }
}
