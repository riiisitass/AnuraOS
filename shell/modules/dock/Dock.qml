import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Dock flotante de AnuraOS: píldora tonal translúcida centrada abajo.
// Íconos con elevación elástica al pasar el mouse, pulsación, tooltip de vidrio
// y punto de «app abierta» (ToplevelManager de Quickshell, protocolo wlr-foreign-toplevel).
// Solo la píldora y el tooltip reciben clics (mask). Blur: namespace "anura-dock".
PanelWindow {
    id: dock

    signal ribbitRequested()
    signal launcherRequested()

    // id, etiqueta, ícono de WhiteSur, comando y patrón de appId (para el punto de abierta)
    property var fixedApps: [
        { id: "start",    label: "Inicio",        theme: "",                          cmd: [],                match: "" },
        { id: "ribbit",   label: "Ribbit AI",     theme: "",                          cmd: [],                match: "" },
        { id: "browser",  label: "Navegador",     theme: "librewolf",                 cmd: ["librewolf"],     match: "librewolf|firefox|chromium|brave" },
        { id: "files",    label: "Archivos",      theme: "anura-archivos",             cmd: ["thunar"],        match: "thunar|nautilus|dolphin" },
        { id: "terminal", label: "Terminal",      theme: "anura-terminal",          cmd: ["kitty"],         match: "kitty" },
        { id: "games",    label: "Juegos",        theme: "steam",                     cmd: ["steam"],         match: "^steam$" },
        { id: "store",    label: "Anura Store", theme: "anura-tienda",            cmd: [],              match: "", title: "Anura Store", app: "store" }
    ]

    // En la sesión live (Figma Frame 18) el dock suma «Instalar AnuraOS»
    readonly property bool live: Quickshell.env("USER") === "liveuser" || Quickshell.env("ANURA_LIVE") === "1"
    readonly property var liveApps: live ? [{ id: "installer", label: "Instalar AnuraOS", theme: "anura-instalar", cmd: ["sh", "-c", "pkexec calamares || sudo -E calamares"], match: "calamares" }] : []

    // el nombre tal cual dentro de una expresión: con «notepad++.exe» abierta la expresión no era válida y el dock se vaciaba
    function esc(t) { return t.replace(/[.+*?()|[\]\\^${}]/g, "\\$&") }
    // clases con que puede venir su ventana: el id completo y, en los de Flatpak, su última parte («org.vinegarhq.Sober»
    // abre ventanas «sober» y «sober_services»)
    function classesOf(id) {
        const low = id.replace(/\.desktop$/, "").toLowerCase(), last = low.split(".").pop()
        return last !== low && last.length > 3 ? [esc(low), esc(last) + "(_.*)?"] : [esc(low)]
    }
    function entryApp(e, id) {
        return { id: id, label: AppNames.label(e), theme: e.icon || "application-x-executable", entry: e,
                 match: "^(" + classesOf(id).concat(classesOf(e.id)).join("|") + ")$" }
    }
    // Fijas + las que el usuario fijó desde el lanzador (Pins)
    // Inicio y Ribbit no se mueven; el resto va en el orden que el usuario dejó arrastrando
    readonly property var pinnedApps: fixedApps.slice(0, 2).concat(Pins.arrange(fixedApps.slice(2).concat(liveApps).concat(Pins.ids.map(id => {
        const e = DesktopEntries.applications.values.find(x => x.id === id)
        return e ? entryApp(e, id) : null
    }).filter(x => x !== null))))
    // + las apps abiertas que no están fijas (como en macOS); al cerrarlas se van
    readonly property var runningApps: {
        const seen = {}, out = []
        for (const t of ToplevelManager.toplevels.values) {
            const id = (t.appId || "")
            const low = id.toLowerCase()
            if (!id || seen[low] || low === "org.quickshell" || low.startsWith("anura-")) continue
            if (pinnedApps.some(a => a.match && new RegExp(a.match).test(low))) continue
            seen[low] = true
            const game = low.match(/^steam_app_(\d+)$/)
            const e = game ? null : lookup(id)      // la búsqueda por parecido lo tomaba por Steam
            // otra ventana de una app que ya está (Sober: «sober» y «sober_services»): un solo ícono para las dos
            const same = e ? out.find(a => a.entry === e) : null
            if (same) { same.match = same.match + "|^" + esc(low) + "$"; continue }
            // los juegos de Steam (steam_app_570) traen su ícono como steam_icon_570; antes salían dentro del de Steam, y «Cerrar» los cerraba
            out.push(e ? Object.assign(entryApp(e, id), { running: true })
                       : { id: id, label: t.title || id, theme: game ? "steam_icon_" + game[1] : id, running: true, match: "^" + esc(low) + "$" })
        }
        const store = Pins.hidden.indexOf("store") >= 0 ? fixedApps.filter(a => a.id === "store") : []
        for (const a of shellApps.concat(store)) if (windowsOf(a).length) out.push(a)
        return out
    }
    // ventanas del propio shell: todas comparten la clase org.quickshell y se distinguen por el título
    readonly property var shellApps: [
        { id: "anura-personalizar", label: "Personalizar", theme: "anura-personalizar", match: "", title: "Personalizar", app: "personalizar", running: true },
        { id: "anura-clips", label: "Clips", theme: "anura-clips", match: "", title: "Clips", app: "clips", running: true }]
    // la clase de la ventana no siempre es el nombre del .desktop («sober» → org.vinegarhq.Sober)
    function lookup(id) {
        const low = id.toLowerCase(), all = DesktopEntries.applications.values
        return DesktopEntries.heuristicLookup(id) ?? all.find(x => x.id.toLowerCase() === low)
            ?? all.find(x => x.id.toLowerCase().split(".").pop() === low.split(".").pop())
            // ventana auxiliar con apellido: «sober_services» → org.vinegarhq.Sober
            ?? all.find(x => { const n = x.id.toLowerCase().split(".").pop(); return n.length > 3 && low.startsWith(n + "_") }) ?? null
    }
    // papelera opcional al final (como en macOS): clic la abre, se llena de ícono cuando tiene algo
    readonly property var trashApp: Prefs.dockTrash ? [{ id: "trash", label: "Papelera", theme: Desk.trashFull ? "user-trash-full" : "user-trash", match: "" }] : []
    readonly property var apps: pinnedApps.concat(runningApps).concat(trashApp)

    // ventanas abiertas de una app
    function windowsOf(app) {
        if (app.title) return ToplevelManager.toplevels.values.filter(t => t.appId === "org.quickshell" && t.title === app.title)
        if (!app.match) return []
        const re = new RegExp(app.match)
        return ToplevelManager.toplevels.values.filter(t => re.test((t.appId || "").toLowerCase()))
    }
    // ── Ordenar arrastrando: mientras se arrastra solo se corren los íconos (rehacer la lista cortaría el arrastre);
    // al soltar se guarda el orden ──
    property int dragFrom: -1
    property int dragTo: -1
    property real dragX: 0
    readonly property int lastPinned: pinnedApps.length - 1
    function canDrag(app, i) { return i >= 2 && app.id !== "trash" && (i <= lastPinned || !!app.entry) }
    function dragMove(px) {
        dragX = px
        const step = Theme.dockTile + Theme.space2
        dragTo = Math.max(2, Math.min(Math.max(lastPinned, dragFrom), dragFrom + Math.round(px / step)))
    }
    function dragEnd() {
        const from = dragFrom, to = dragTo, app = apps[from]
        dragFrom = -1; dragTo = -1; dragX = 0
        if (!app || from === to) return
        const ids = pinnedApps.slice(2).map(a => a.id)
        if (from > lastPinned) { if (to > lastPinned) return; ids.splice(to - 2, 0, app.id) }     // abierta sin fijar: queda fijada ahí
        else { ids.splice(from - 2, 1); ids.splice(to - 2, 0, app.id) }
        Pins.order = ids
        if (from > lastPinned) Pins.pin(app.id); else Pins.save()
    }
    function isOpen(app) { return windowsOf(app).length > 0 }

    // Si ya está abierta, trae su ventana al frente (y si ya está al frente, pasa a la siguiente);
    // si no, la abre. Para otra ventana: clic del medio o «Nueva ventana».
    function activate(app, src) {
        if (app.id === "ribbit") { dock.ribbitRequested(); return }
        if (app.id === "start") { dock.launcherRequested(); return }
        // con el lanzador abierto el dock queda encima de su velo: abrir una app desde aquí lo cierra
        if (Overlays.active === "launcher") Overlays.close()
        if (app.id === "trash") { Quickshell.execDetached(["thunar", "trash:///"]); return }
        const w = windowsOf(app)
        if (w.length) {
            // el segundo clic de un doble clic deshacía el primero: la ventana volvía y se escondía otra vez
            const now = Date.now()
            if (app.id === _lastApp && now - _lastAt < 450) return
            _lastApp = app.id; _lastAt = now
            // minimizadas primero: clic en el ícono las trae de vuelta al escritorio actual
            const hidden = w.filter(minimized)
            if (hidden.length) { hidden.forEach(restore); return }   // restore() ya le da el foco
            const i = w.findIndex(t => t.activated)
            // una sola ventana y ya está al frente: el clic la minimiza (como en Windows y macOS)
            if (w.length === 1 && i === 0) { minimize(w[0]); return }
            w[(i + 1) % w.length].activate()
            return
        }
        launch(app, src)
    }
    property string _lastApp: ""
    property real _lastAt: 0
    function hyprOf(t) { return Hyprland.toplevels.values.find(h => h.wayland === t) ?? null }
    function minimized(t) { const h = hyprOf(t); return !!(h && h.workspace && h.workspace.name.indexOf("special:minimizadas") === 0) }
    function restore(t) {
        const h = hyprOf(t), ws = Hyprland.focusedWorkspace
        if (!h || !ws) return
        Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + ws.id + "', follow = false, window = 'address:0x" + h.address + "' })")
        // activate() del toplevel llegaba antes de que la ventana volviera y quedaba sin foco: se pide a Hyprland
        Overlays.front("address:0x" + h.address, h.address)
    }
    function minimize(t) {
        const h = hyprOf(t)
        if (h) Hyprland.dispatch("hl.dsp.window.move({ workspace = 'special:minimizadas', follow = false, window = 'address:0x" + h.address + "' })")
    }
    function focusWin(t) { if (minimized(t)) restore(t); else t.activate() }
    onAppsChanged: hoverIndex = -1          // los íconos se rehacen: el que estaba bajo el puntero ya no existe
    property int hoverIndex: -1             // ícono bajo el puntero: sus vecinos crecen un poco
    property string launching: ""          // id que rebota hasta que abre su ventana
    Timer { id: launchEnd; interval: 4000; onTriggered: dock.launching = "" }
    property bool steamOk: false
    // Quickshell lee las apps instaladas recién cuando alguien las pide: sin esto, el primer aviso de una app salía sin su
    // ícono y el menú del navegador sin «Ventana privada»
    readonly property int appsKnown: DesktopEntries.applications.values.length
    // atajos propios de cada app en su menú: carpetas de Archivos, ventana privada del navegador, biblioteca de Steam…
    function shortcuts(app) {
        if (app.id === "files") return [["Descargas", "DOWNLOAD", "folder-download-symbolic"], ["Documentos", "DOCUMENTS", "folder-documents-symbolic"], ["Imágenes", "PICTURES", "folder-pictures-symbolic"]]
            .map((d, i) => ({ t: d[0], i: d[2], sep: i === 0, a: () => Quickshell.execDetached(["sh", "-c", 'exec thunar "$(xdg-user-dir "$1")"', "sh", d[1]]) }))
        const e = app.entry ?? ((app.cmd || []).length ? DesktopEntries.heuristicLookup(app.cmd[0]) : null)
        const known = { "new-private-window": ["Ventana privada", "view-private-symbolic"], "Library": ["Biblioteca", "applications-games-symbolic"], "Friends": ["Amigos", "system-users-symbolic"] }
        // con Steam cerrado, sus atajos lo abrirían sin pasar por los avisos de siempre
        return Array.from(e?.actions ?? []).filter(x => known[x.id] && (app.id !== "games" || app.running || windowsOf(app).length))
            .map((x, i) => ({ t: known[x.id][0], i: known[x.id][1], sep: i === 0, a: () => x.execute() }))
    }
    // una ventana sin lanzador conocido (un .exe suelto, un juego) no se puede volver a abrir desde el dock
    function canLaunch(app) { return !!app.entry || !!app.app || (app.cmd || []).length > 0 }
    function launch(app, src) {
        // mientras la app todavía está abriendo, más clics no abren otra copia
        // (antes, varios clics seguidos abrían una ventana por clic y trababan el equipo)
        if (launching === app.id || !canLaunch(app)) return
        if (app.app) { Overlays.app(app.app); return }
        launching = app.id; launchEnd.restart()
        if (app.entry) { AppProc.launch(app.entry); return }
        // si el programa ya no está, se avisa: antes el clic no hacía nada
        if (app.id === "installer") { Quickshell.execDetached(app.cmd); return }
        // en la sesión de prueba todo vive en RAM: Steam baja más de 4 GB al abrirse y llena el sistema
        if (app.id === "games" && live && !steamOk) {
            launching = ""
            Notifs.toast("Steam requiere espacio adicional", "En la sesión de prueba, Steam descarga más de 4 GB en la memoria y puede agotarla. Instala AnuraOS para jugar.",
                         "dialog-warning-symbolic", { actions: [{ t: "Abrir igual", a: () => { dock.steamOk = true; dock.launch(app, src) } }] })
            return
        }
        Quickshell.execDetached(["sh", "-c", 'command -v "$1" >/dev/null && exec "$@" || notify-send -a AnuraOS -i dialog-warning "La app ya no está instalada" "Haz clic derecho en $0 para quitarla del dock"', app.label].concat(app.cmd))
    }

    // ── Capa ────────────────────────────────────────────────
    WlrLayershell.namespace: "anura-dock"
    // con el lanzador abierto el dock sube a la capa de los overlays y queda sobre su velo
    // desenfocado (nítido y a mano); el resto del tiempo va en la capa normal
    WlrLayershell.layer: Overlays.active === "launcher" ? WlrLayer.Overlay : WlrLayer.Top
    anchors.bottom: true
    color: "transparent"
    // Ancho de la píldora + aire para el ícono escalado; alto + espacio para el tooltip
    // con aire a los lados para que la etiqueta del primer y el último ícono no se corte
    implicitWidth: pill.width + 160
    // El espacio de la lista de ventanas se reserva según la app con más ventanas abiertas, no al pasar el puntero:
    // si la capa crecía bajo un puntero quieto, el compositor seguía mandando el clic a la posición anterior y caía
    // en la lista en vez del ícono (el clic derecho no abría el menú).
    readonly property int maxWins: apps.reduce((m, a) => Math.max(m, windowsOf(a).length), 0)
    readonly property real listRoom: maxWins ? 28 + maxWins * 38 + Theme.space2 * 2 : 0
    implicitHeight: Theme.barMargin + Theme.dockHeight + Math.max(64, listRoom ? Math.max(listRoom, tip.list ? tip.targetH : 0) + Theme.space3 + Theme.dockHoverLift + Theme.space2 : 0)
    // con una ventana maximizada el dock se esconde y la ventana llega hasta abajo;
    // vuelve al llevar el puntero al borde inferior
    readonly property bool maxed: (Hyprland.focusedWorkspace?.hasFullscreen ?? false) || Desk.zen
    property bool peek: false
    // «Ocultar el dock siempre» (Personalizar › Barra de tareas): también sin ventana maximizada
    readonly property bool tucked: (maxed || Prefs.dockAutoHide) && !peek && !menu.visible
    Timer { id: unpeek; interval: 700; onTriggered: dock.peek = false }
    // escondido, el borde de abajo pide una pausa breve antes de subir el dock: pasar por ahí (controles de
    // Steam o de un juego en pantalla completa) ya no lo pone encima y le quita el clic a la ventana
    HoverHandler {
        onHoveredChanged: if (hovered) { unpeek.stop(); if (dock.tucked) peekDelay.restart(); else dock.peek = true } else { peekDelay.stop(); unpeek.restart() }
    }
    Timer { id: peekDelay; interval: 280; onTriggered: dock.peek = true }
    exclusiveZone: maxed || Prefs.dockAutoHide ? 0 : Theme.barMargin + Theme.dockHeight
    mask: Region {
        Region { item: dock.tucked ? edge : pillHit }
        Region { item: tip.visible ? tip : null }
        Region { item: tip.visible && tip.list ? tipBridge : null }
    }

    // ── Menú de una app (clic derecho) ──────────────────────
    PopupWindow {
        id: menu
        property var app: null
        property int wins: 0
        property bool running: false     // el proceso sigue vivo (aunque no tenga ventanas, como Steam en segundo plano)
        function openFor(s) {
            app = s.modelData; wins = s.wins
            running = wins > 0
            const asked = app
            items = build()
            AppProc.check(app, r => { if (menu.app === asked && r && !menu.running) { menu.running = true; menu.items = menu.build() } })
            tip.owner = null
            cx = s.mapToItem(dock.contentItem, s.width / 2, 0).x
            visible = true
        }
        property real cx: 0
        anchor.window: dock
        // el alto depende de las opciones: se ancla por enlace para quedar siempre sobre el dock
        anchor.rect.x: Math.round(cx - implicitWidth / 2)
        anchor.rect.y: Math.round(pill.y - implicitHeight - Theme.space2)
        grabFocus: true
        color: "transparent"
        implicitWidth: 260
        implicitHeight: mcol.implicitHeight + Theme.space2 * 2
        // las ventanas abiertas de la app, por título, para ir directo a una
        function build() { return !app ? [] : dock.windowsOf(app).map(t => (
            { t: (t.title || app.label) + (dock.minimized(t) ? "  (minimizada)" : ""), i: t.activated ? "object-select-symbolic" : "window-symbolic",
              a: () => dock.focusWin(t) })).concat([
            { t: menu.wins ? "Nueva ventana" : "Abrir", i: "window-new-symbolic", show: dock.canLaunch(menu.app) && !(menu.wins && menu.app.id === "installer"), a: () => dock.launch(menu.app) },
            ...dock.shortcuts(menu.app),
            { t: menu.wins > 1 ? "Cerrar " + menu.wins + " ventanas" : "Cerrar", i: "window-close-symbolic", show: menu.wins > 0, sep: true,
              a: () => dock.windowsOf(menu.app).forEach(t => t.close()) },
            { t: "Salir de " + menu.app.label, i: "application-exit-symbolic", show: menu.running && (AppProc.binOf(menu.app) !== "" || dock.windowsOf(menu.app).length > 0),
              danger: true, a: () => AppProc.quit(menu.app, dock.windowsOf(menu.app).map(t => t.appId)) },
            { t: "Minimizar todas", i: "window-minimize-symbolic", show: menu.wins > 0,
              a: () => dock.windowsOf(menu.app).forEach(dock.minimize) },
            { t: Pins.has(menu.app.id) ? "Quitar del dock" : "Fijar en el dock", i: "view-pin-symbolic", show: !!menu.app.entry, sep: menu.wins === 0,
              a: () => Pins.toggle(menu.app.id) },
            // las de fábrica también se pueden quitar; vuelven con «Restaurar» en Personalizar › Barra y dock
            { t: "Quitar del dock", i: "view-pin-symbolic", show: !menu.app.entry && !menu.app.running && dock.fixedApps.some(f => f.id === menu.app.id), sep: menu.wins === 0,
              a: () => { const id = menu.app.id, n = menu.app.label; Pins.hide(id)
                         Notifs.toast(n + " ya no está en el dock", "Sigue disponible en el menú Inicio", "view-pin-symbolic", { actions: [{ t: "Deshacer", a: () => { Pins.hidden = Pins.hidden.filter(x => x !== id); Pins.save() } }] }) } },
            { t: "Acceso directo del escritorio", i: "user-desktop-symbolic", show: !!menu.app.entry,
              a: () => Quickshell.execDetached(["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; for b in "$HOME/.local/share" "$HOME/.local/share/flatpak/exports/share" /var/lib/flatpak/exports/share /usr/share; do f="$b/applications/$1.desktop"; [ -f "$f" ] && { cp "$f" "$d/" && chmod +x "$d/$1.desktop"; break; }; done', "acceso", menu.app.entry.id]) }
        ]).filter(x => x.show !== false) }
        // La lista queda fija mientras el menú está abierto. Como enlace se rehacía al apretar el botón (la ventana
        // de la app perdía el foco), se borraba la opción apretada y el clic se cancelaba: «Salir de…» no hacía nada.
        property var items: []
        GlassPanel {
            focus: true; Keys.onEscapePressed: menu.visible = false
            anchors.fill: parent; elevated: true; radius: Theme.radiusPanel
            tint: Prefs.solid ? Theme.menuSmoke : Theme.menuGlass
            borderColor: Theme.menuBorder
            Column {
                id: mcol
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                // cabecera: ícono de la app, nombre y cuántas ventanas tiene abiertas
                Item {
                    width: parent.width; height: 48
                    Icon { id: mIc; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 28
                           visible: !!menu.app && menu.app.theme !== ""; themeName: menu.app ? menu.app.theme : "" }
                    Column {
                        anchors { left: mIc.visible ? mIc.right : parent.left; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        Txt { width: parent.width; text: menu.app ? menu.app.label : ""; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                              text: menu.wins === 0 ? "No hay ventanas abiertas" : menu.wins === 1 ? "1 ventana abierta" : menu.wins + " ventanas abiertas" }
                    }
                }
                Rectangle { width: parent.width - Theme.space4; x: Theme.space2; height: 1; color: Theme.separator }
                Item { width: 1; height: Theme.space1 }
                Repeater {
                    model: menu.items
                    Rectangle {
                        required property var modelData
                        width: mcol.width; height: 36; radius: Theme.radiusMd
                        color: mh.hovered ? Theme.hoverTint : "transparent"
                        Rectangle { visible: !!modelData.sep; x: Theme.space2; y: -1; width: parent.width - Theme.space4; height: 1; color: Theme.separator }
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Row {
                            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 16; color: modelData.danger ? Theme.error : Theme.textPrimary; tinted: !!modelData.danger }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 200; text: modelData.t; elide: Text.ElideRight; color: modelData.danger ? Theme.error : Theme.textPrimary }
                        }
                        HoverHandler { id: mh; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { menu.visible = false; modelData.a() } }
                    }
                }
            }
        }
    }

    // franja invisible al borde de abajo para hacer aparecer el dock escondido
    Item { id: edge; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 3 }

    // Zona de clics de la píldora. La máscara solo se entera de x, y, ancho y alto: con el desplazamiento
    // de Fusión Anura en un «transform» se quedaba con la posición escondida y el dock no recibía clics.
    Item {
        id: pillHit
        width: pill.width * pill.scale; height: pill.height * pill.scale
        x: pill.x + (pill.width - width) / 2; y: pill.y + pill.height - height
    }
    property real tuckY: dock.tucked ? Theme.dockHeight + Theme.space4 + Theme.barMargin : 0
    Behavior on tuckY { NumberAnimation { duration: Motion.ambient; easing.type: Motion.fastEasing } }

    // ── Píldora ─────────────────────────────────────────────
    GlassPanel {
        id: pill
        elevated: true
        // con blur, cristal ahumado; sin blur, el tinte más denso de siempre para que se lea
        tint: Prefs.blurDock ? Theme.glassSmoke : Theme.glassElevated
        borderColor: Prefs.blurDock ? Theme.smokeBorder : Theme.borderSpecular
        radius: Theme.radiusFull
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        // Fusión Anura: tras el bloqueo sube justo detrás de la onda (sin Behavior: la sigue cuadro a cuadro)
        anchors.bottomMargin: Theme.barMargin - dock.tuckY - (1 - Fusion.chrome) * (Theme.dockHeight + Theme.barMargin + Theme.space4)
        height: Theme.dockHeight
        width: row.implicitWidth + Theme.space3 * 2
        // tamaño del dock: chico, normal o grande (crece desde abajo)
        scale: ({ chico: 0.85, grande: 1.15 })[Prefs.dockSize] ?? 1
        transformOrigin: Item.Bottom

        // brillo en el canto superior del dock, justo sobre el ícono apuntado
        Rectangle {
            readonly property Item target: dock.hoverIndex >= 0 && appRep.count > dock.hoverIndex ? appRep.itemAt(dock.hoverIndex) : null
            property real cx: target ? row.x + target.x + target.width / 2 : width / 2
            Behavior on cx { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }
            x: cx - width / 2; y: 0
            width: 96; height: 1
            opacity: target ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(Theme.textPrimary, 0.8) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Theme.space2

            Repeater {
                id: appRep
                model: dock.apps

                Item {
                    id: slot
                    required property var modelData
                    required property int index
                    readonly property bool hovered: hh.hovered
                    onHoveredChanged: if (hovered) dock.hoverIndex = index; else if (dock.hoverIndex === index) dock.hoverIndex = -1
                    // aumento escalonado: el vecino inmediato crece algo, como una lupa
                    readonly property bool neighbor: dock.hoverIndex >= 0 && Math.abs(dock.hoverIndex - index) === 1
                    readonly property int wins: dock.windowsOf(modelData).length
                    readonly property bool open: wins > 0
                    readonly property bool focused: dock.windowsOf(modelData).some(t => t.activated)
                    onOpenChanged: if (open && dock.launching === modelData.id) dock.launching = ""
                    // Papelera: soltar archivos (de Archivos o del escritorio) los manda a la papelera;
                    // mientras se arrastra encima, el ícono crece y al soltar «traga» con un rebote
                    property bool dropHover: false
                    readonly property bool isTrash: slot.modelData.id === "trash"
                    // Los íconos del escritorio se arrastran dentro de su propia capa (no son un
                    // arrastre de Wayland): el dock publica dónde está su Papelera para que el
                    // escritorio la reconozca como destino, y recibe el aviso al soltar
                    Binding {
                        target: Desk; property: "dockTrash"
                        when: slot.isTrash && dock.screen === Quickshell.screens[0] && !dock.tucked
                        restoreMode: Binding.RestoreValue
                        // la píldora va centrada abajo de la pantalla (a barMargin del borde) y la fila
                        // centrada en ella: se calcula de ese diseño (mapear por la capa no da el alto real)
                        value: {
                            const _ = [slot.x, row.x, pill.width]
                            const x = slot.mapToItem(pill, 0, 0).x
                            return Qt.rect(Math.round((dock.screen.width - pill.width) / 2 + x),
                                           dock.screen.height - Theme.barMargin - Math.round((pill.height + Theme.dockTile) / 2),
                                           Theme.dockTile, Theme.dockTile)
                        }
                    }
                    Connections { target: Desk; enabled: slot.isTrash; function onDockTrashDropped() { gulp.restart() } }
                    DropArea {
                        anchors.fill: parent
                        enabled: slot.modelData.id === "trash"
                        keys: ["text/uri-list"]
                        onEntered: d => { slot.dropHover = d.hasUrls; d.accept(Qt.MoveAction) }
                        onExited: slot.dropHover = false
                        onDropped: d => {
                            slot.dropHover = false
                            const u = (d.urls || []).map(x => String(x)).filter(x => x.startsWith("file://"))
                            if (!u.length) return
                            d.accept(Qt.MoveAction)
                            gulp.restart()
                            Notifs.run(["gio", "trash", "--"].concat(u),
                                       [u.length === 1 ? "Movido a la papelera" : u.length + " elementos movidos a la papelera", "Puedes restaurarlo desde la Papelera", "user-trash-full-symbolic"],
                                       ["No se pudo mover a la papelera", "El archivo puede estar en uso o en una unidad sin papelera"])
                        }
                    }
                    // un archivo sobre Ribbit: se lo muestras y abre su panel para leerlo
                    DropArea {
                        anchors.fill: parent
                        enabled: slot.modelData.id === "ribbit"
                        keys: ["text/uri-list"]
                        onEntered: d => { slot.dropHover = d.hasUrls; Doc.offered = d.hasUrls; d.accept(Qt.CopyAction) }
                        onExited: { slot.dropHover = false; Doc.offered = false }
                        onDropped: d => { slot.dropHover = false; Doc.offered = false; d.accept(Qt.CopyAction); Doc.drop(d.urls, "") }
                    }
                    // separador entre Inicio/Ribbit y las apps, y otro que aparta solo la papelera: las apps abiertas
                    // sin fijar siguen a las fijas (tras un separador parecían estar en la zona de la papelera)
                    readonly property bool sepAfter: (index === 1 && dock.apps.length > 2)
                        || (index === dock.apps.length - 2 && dock.trashApp.length > 0)

                    width: Theme.dockTile + (sepAfter ? Theme.space4 + 2 : 0)
                    height: Theme.dockTile
                    readonly property bool dragged: dock.dragFrom === index
                    z: dragged ? 10 : 0
                    // los demás se corren un lugar para abrir el hueco
                    property real makeRoom: dock.dragFrom < 0 || dragged ? 0
                        : (index > dock.dragFrom && index <= dock.dragTo ? -1 : index < dock.dragFrom && index >= dock.dragTo ? 1 : 0) * (Theme.dockTile + Theme.space2)
                    Behavior on makeRoom { enabled: dock.dragFrom >= 0; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                    transform: Translate { x: slot.dragged ? dock.dragX : slot.makeRoom }

                    // mini píldora vertical, centrada en el hueco: marca el grupo sin pesar como un ícono
                    Rectangle {
                        visible: slot.sepAfter
                        width: 4; height: Math.round(Theme.dockTile * 0.42); radius: 2
                        x: Theme.dockTile + Math.round((Theme.space4 + 2 - width) / 2)
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.textSecondary
                        opacity: Theme.isDark ? 0.38 : 0.30
                    }

                    // Ícono animado: se eleva y crece con resorte
                    Item {
                        id: tile
                        width: Theme.dockTile
                        height: parent.height
                        transformOrigin: Item.Bottom

                        property real lift: dock.dragFrom >= 0 ? (slot.dragged ? -Theme.dockHoverLift : 0) : slot.hovered ? -Theme.dockHoverLift : slot.neighbor ? -Theme.dockHoverLift / 2 : 0
                        // lupa continua con resorte; al clic se comprime (0.88) y suelta con rebote elástico
                        property real grow: tap.pressed || gulp.running ? 0.88 : slot.dropHover || (slot.isTrash && Desk.dockTrashHot) ? 1.28 : dock.dragFrom >= 0 ? (slot.dragged ? 1.08 : 1) : slot.hovered ? Theme.dockHoverScale : slot.neighbor ? 1 + (Theme.dockHoverScale - 1) * 0.4 : 1.0
                        y: lift + bounce
                        scale: grow
                        // rebote mientras la app abre
                        property real bounce: 0
                        SequentialAnimation on bounce {
                            running: dock.launching === slot.modelData.id
                            loops: Animation.Infinite
                            alwaysRunToEnd: true
                            NumberAnimation { to: -14; duration: Motion.release; easing.type: Easing.OutQuad }
                            NumberAnimation { to: 0; duration: Motion.ambient; easing.type: Easing.OutBounce }
                            PauseAnimation { duration: Motion.press }
                        }
                        // al soltar: se comprime un instante y vuelve con el resorte de grow
                        Timer { id: gulp; interval: 140 }
                        Behavior on lift { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.1 } }
                        Behavior on grow { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: tap.pressed ? Motion.snappyDamping : 0.42; epsilon: Motion.qtEpsilon } }

                        // Inicio: insignia con el gradiente firma y canto especular alineado con los squircles
                        Rectangle {
                            anchors.fill: parent
                            radius: 11
                            visible: slot.modelData.id === "start"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.32)
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.accentPurple }
                                GradientStop { position: 1.0; color: Theme.accentPurple }
                            }
                        }
                        // símbolo de AnuraOS en blanco sobre el degradado de Inicio, versión «sm», sin sombra
                        AnuraLogo {
                            id: startLogo
                            visible: slot.modelData.id === "start"
                            anchors.centerIn: parent
                            size: 24
                            onAccent: true
                            // micro-pulso al abrir el lanzador
                            property real pop: 1
                            scale: pop
                            SequentialAnimation {
                                id: startPop
                                NumberAnimation { target: startLogo; property: "pop"; to: 1.2; duration: Motion.press; easing.type: Easing.OutQuad }
                                NumberAnimation { target: startLogo; property: "pop"; to: 1; duration: Motion.ambient; easing.type: Easing.OutBack }
                            }
                            Connections {
                                target: Overlays
                                enabled: startLogo.visible
                                function onActiveChanged() { if (Overlays.active === "launcher") startPop.restart() }
                            }
                        }
                        // brillo especular al pasar el mouse: luz cenital sobre el squircle del ícono
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 11
                            z: 2
                            opacity: slot.hovered ? 1 : 0
                            visible: opacity > 0 && slot.modelData.id !== "ribbit"
                            Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.26) }
                                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.04) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                            }
                        }
                        // Ícono de app de WhiteSur, a todo el tamaño de la celda
                        // Ribbit AI: el orbe en modo cristal
                        RibbitOrb {
                            visible: slot.modelData.id === "ribbit"
                            anchors.centerIn: parent
                            // el PNG del orbe trae aire alrededor y «minimalista» escala a 0.88:
                            // se compensa para que pese igual que los íconos vecinos
                            size: Theme.dockTile * 1.25
                            glow: false; reactive: false
                            // quieto como los demás íconos; solo abre los ojos si le arrastras un archivo encima
                            still: true
                            state: Doc.offered && !Ribbit.panelOpen ? "escuchando" : "minimalista"
                        }
                        // notificaciones sin leer de esta app (como el globito rojo de macOS)
                        Rectangle {
                            readonly property int n: {
                                const a = slot.modelData, lab = (a.label || "").toLowerCase(), id = (a.id || "").toLowerCase().replace(/\.desktop$/, "")
                                if (!lab || a.id === "ribbit" || a.id === "start") return 0
                                return Notifs.list.filter(x => { const k = (x.appName || "").toLowerCase(); return k && k !== "anuraos" && (k === lab || k === id || id.endsWith("." + k)) }).length
                            }
                            visible: n > 0
                            z: 3
                            x: parent.width - width + 4; y: -4
                            width: Math.max(18, bc.implicitWidth + 8); height: 18; radius: 9
                            color: Theme.error
                            border.width: 2; border.color: Theme.glassBase
                            Txt { id: bc; anchors.centerIn: parent; width: implicitWidth; text: parent.n > 9 ? "9+" : parent.n; color: "white"; font.pixelSize: Theme.labelSize - 1; font.weight: Font.Bold }
                        }
                        // respuesta sin leer (llegó con el panel cerrado)
                        Rectangle {
                            visible: slot.modelData.id === "ribbit" && Ribbit.unread
                            x: parent.width - width - 2; y: 2
                            width: 10; height: 10; radius: 5
                            color: Theme.accentCyan
                            border.width: 2; border.color: Theme.glassBase
                        }
                        Icon {
                            visible: slot.modelData.id !== "ribbit" && slot.modelData.id !== "start"
                            anchors.centerIn: parent
                            themeName: slot.modelData.theme
                            size: Theme.dockTile
                        }
                    }

                    // avance de lo que la Tienda está instalando, aunque su ventana esté cerrada
                    Rectangle {
                        visible: slot.modelData.id === "store" && StoreTask.active
                        x: 6; y: tile.height - 9; z: 4; width: Theme.dockTile - 12; height: 5; radius: 2.5
                        color: Qt.rgba(0, 0, 0, 0.45)
                        Rectangle { width: Math.max(height, parent.width * StoreTask.progress); height: parent.height; radius: 2.5; color: "white"
                                    Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } } }
                    }

                    // Puntos de app abierta: uno por ventana (hasta 3); la app al frente, alargado
                    Row {
                        x: (Theme.dockTile - width) / 2
                        anchors.top: parent.bottom
                        anchors.topMargin: 1
                        spacing: 3
                        opacity: slot.open ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        Repeater {
                            model: Math.max(1, Math.min(3, slot.wins))
                            Rectangle {
                                width: slot.focused && slot.wins === 1 ? 14 : 5
                                height: 5; radius: 2.5
                                // claro sobre el vidrio (antes celeste, se perdía en fondos azules)
                                color: slot.focused ? Theme.textPrimary : Qt.alpha(Theme.textPrimary, 0.55)
                                // la píldora de la ventana enfocada se estira con resorte elástico
                                Behavior on width { SpringAnimation { spring: 6; damping: 0.32; epsilon: 0.05 } }
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                            }
                        }
                    }

                    HoverHandler {
                        id: hh
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (dock.dragFrom >= 0) tip.owner = null
                                          else if (hovered) tip.show(slot)
                                          else if (tip.owner === slot) tip.leave()
                    }
                    DragHandler {
                        id: reorder
                        target: null
                        enabled: dock.canDrag(slot.modelData, slot.index)
                        yAxis.enabled: false
                        onActiveChanged: {
                            if (active) { tip.owner = null; dock.dragFrom = slot.index; dock.dragTo = slot.index; dock.dragX = 0 }
                            else if (dock.dragFrom === slot.index) dock.dragEnd()
                        }
                        onCentroidChanged: if (active) dock.dragMove((centroid.scenePosition.x - centroid.scenePressPosition.x) / pill.scale)
                    }
                    TapHandler {
                        id: tap
                        onTapped: dock.activate(slot.modelData, slot)
                    }
                    KeyArea {
                        name: slot.modelData.label
                        radius: 11
                        onActivated: dock.activate(slot.modelData, slot)
                    }
                    // rueda sobre el ícono: pasa por sus ventanas abiertas
                    StepWheel {
                        onStep: dir => {
                            const w = dock.windowsOf(slot.modelData)
                            if (!w.length) return
                            const i = w.findIndex(t => t.activated)
                            dock.focusWin(w[(i + (dir < 0 ? 1 : w.length - 1)) % w.length])
                        }
                    }
                    // clic del medio: otra ventana; clic derecho: menú
                    TapHandler {
                        acceptedButtons: Qt.MiddleButton
                        onTapped: if (!["start", "ribbit", "trash"].includes(slot.modelData.id)) dock.launch(slot.modelData)
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: if (!["start", "ribbit", "trash"].includes(slot.modelData.id)) menu.openFor(slot)
                    }
                }
            }
        }
    }

    // ── Tooltip ─────────────────────────────────────────────
    GlassPanel {
        id: tip
        property Item owner: null
        property string text: ""
        property string keys: ""
        // atajos reales de hypr/keybinds.lua para las apps fijas que tienen uno
        readonly property var shortcuts: ({ start: ["Super", "Espacio"], ribbit: ["Super", "A"], files: ["Super", "E"], terminal: ["Super", "Enter"] })
        // con ventanas abiertas el tooltip se vuelve una lista: ir directo a una o cerrarla
        readonly property var wins: owner ? dock.windowsOf(owner.modelData) : []
        readonly property bool list: wins.length > 0 && owner && owner.modelData.id !== "trash"
        function show(s) { hideDelay.stop(); owner = s; text = s.modelData.label; keys = (Shortcuts.shown(shortcuts[s.modelData.id] ?? []) ?? []).join("+") }
        // al salir del ícono hay un instante para llegar a la lista sin que se cierre
        function leave() { hideDelay.restart() }
        Timer { id: hideDelay; interval: 350; onTriggered: if (!tipHover.hovered) tip.owner = null }
        HoverHandler { id: tipHover; onHoveredChanged: if (hovered) hideDelay.stop(); else tip.leave() }
        // puente invisible entre el ícono y la lista: cruzar el hueco no la cierra
        Item {
            id: tipBridge
            anchors { top: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: 72; height: Theme.space3 + Theme.dockHoverLift + Theme.space2
            HoverHandler { onHoveredChanged: if (hovered) hideDelay.stop(); else tip.leave() }
        }

        elevated: true
        shadow: tip.list
        tint: tip.list ? Theme.menuSmoke : Theme.glassElevated
        radius: tip.list ? Theme.radiusLg : Theme.radiusFull
        readonly property real targetH: tip.list ? tipList.implicitHeight + Theme.space2 * 2 : 28
        height: targetH
        width: tip.list ? Math.min(340, Math.max(240, tipRow.implicitWidth + Theme.space4 * 2)) : tipRow.implicitWidth + Theme.space3 * 2
        Behavior on height { enabled: tip.opacity > 0; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
        Behavior on width { enabled: tip.opacity > 0; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
        visible: opacity > 0
        opacity: owner ? 1 : 0
        scale: owner ? 1 : 0.98
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        // Centrado sobre el ícono, por encima de su elevación
        x: owner ? Math.round(owner.mapToItem(dock.contentItem, owner.width / 2, 0).x - width / 2) : x
        y: pill.y - height - Theme.space3 - Theme.dockHoverLift + (owner ? 0 : 6)
        Behavior on x { enabled: tip.opacity > 0; NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        Column {
            id: tipList
            x: tip.list ? Theme.space2 : 0
            y: tip.list ? Theme.space2 : 0
            width: tip.width - x * 2
            // la lista se descubre con el recuadro: antes las filas asomaban fuera mientras crecía
            height: tip.height - y * 2; clip: tip.list
            spacing: 2
            // cabecera (o el tooltip simple, sin ventanas)
            Item {
                width: parent.width; height: 28
                Row {
                    id: tipRow
                    x: tip.list ? Theme.space2 : (parent.width - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.space2
                    Txt {
                        id: tipText
                        anchors.verticalCenter: parent.verticalCenter
                        text: tip.text + (tip.list && tip.wins.length > 1 ? " · " + tip.wins.length + " ventanas" : "")
                        width: implicitWidth
                        font.pixelSize: Theme.labelSize + 1
                        font.weight: tip.list ? Font.DemiBold : Font.Medium
                    }
                    Txt { visible: tip.keys !== ""; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth
                          text: tip.keys; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
            }
            Repeater {
                model: tip.list ? tip.wins : []
                Rectangle {
                    id: wrow
                    required property var modelData
                    required property int index
                    width: tipList.width; height: 34; radius: Theme.radiusMd
                    color: wh.hovered ? Theme.hoverTint : modelData.activated ? Qt.alpha(Theme.accentPurple, 0.14) : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    // entra deslizándose un poco, en cascada
                    opacity: 0
                    property real dy: 6
                    transform: Translate { y: wrow.dy }
                    Component.onCompleted: rowIn.start()
                    ParallelAnimation {
                        id: rowIn
                        NumberAnimation { target: wrow; property: "opacity"; to: 1; duration: Motion.fast + wrow.index * 30; easing.type: Motion.fastEasing }
                        NumberAnimation { target: wrow; property: "dy"; to: 0; duration: Motion.fast + wrow.index * 30; easing.type: Motion.fastEasing }
                    }
                    Icon { id: wIc; x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; size: 14
                           themeName: dock.minimized(wrow.modelData) ? "window-minimize-symbolic" : wrow.modelData.activated ? "object-select-symbolic" : "window-symbolic"
                           color: Theme.textSecondary }
                    Txt {
                        anchors { left: wIc.right; leftMargin: Theme.space2; right: wx.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                        text: wrow.modelData.title || tip.text
                        elide: Text.ElideRight
                        font.pixelSize: Theme.labelSize + 1
                        color: dock.minimized(wrow.modelData) ? Theme.textSecondary : Theme.textPrimary
                    }
                    HoverHandler { id: wh; cursorShape: Qt.PointingHandCursor }
                    // primero la ventana y después se cierra la lista: al cerrarla esta fila deja de existir
                    // y el resto del manejador ya no encuentra «dock»
                    TapHandler { onTapped: { dock.focusWin(wrow.modelData); tip.owner = null } }
                    // × para cerrar esa ventana (aparece al pasar por la fila)
                    Rectangle {
                        id: wx
                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                        width: 26; height: 26; radius: 13
                        opacity: wh.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        color: xh.hovered ? Qt.alpha(Theme.error, 0.85) : Theme.hoverTint
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Icon { anchors.centerIn: parent; themeName: "window-close-symbolic"; size: 12; color: xh.hovered ? "white" : Theme.textPrimary }
                        HoverHandler { id: xh }
                        TapHandler { onTapped: wrow.modelData.close() }
                        KeyArea { name: "Cerrar ventana " + (wrow.modelData.title || tip.text); radius: 13; onActivated: wrow.modelData.close() }
                    }
                }
            }
        }
    }
}
