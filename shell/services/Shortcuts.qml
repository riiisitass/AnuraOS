pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Atajos de teclado editables (Personalizar › Atajos).
// Lee los atajos de fábrica de ~/.config/hypr/keybinds.lua, les pone un nombre en español y guarda los cambios
// del usuario en ~/.config/hypr/atajos.lua (hyprland.lua lo carga después de keybinds.lua al iniciar).
// Al cambiar algo, se aplica al momento con hyprctl eval: se deshace lo aplicado antes y se aplica lo nuevo.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/hypr/"

    // [{ combo: "SUPER + E", comboExpr, action (Lua), opts (Lua o ""), label }]
    property var defaults: []
    property string preamble: ""        // las líneas «local …» de keybinds.lua (mod, qs, overlay…)
    // cambios del usuario: { "SUPER + E": "SUPER + K" } (cadena vacía = desactivado)
    property var overrides: ({})
    // atajos nuevos: [{ combo: "SUPER + K", cmd: "firefox" }]
    property var custom: []
    property var _applied: null         // lo último aplicado: { overrides, custom }

    // nombres legibles según lo que hace cada atajo
    readonly property var names: [
        [/overlay superKey/, "Abrir el menú Inicio (soltar Super)"], [/overlay\("launcher"\)/, "Abrir el menú Inicio"],
        [/exec_cmd\(terminal\)/, "Abrir la terminal"], [/exec_cmd\(files\)/, "Abrir Archivos"],
        [/lock-session|anura-bloquear/, "Bloquear la pantalla"], [/overlay\("session"\)/, "Menú de sesión"],
        [/ribbit-capsule/, "Preguntar a Ribbit"], [/ribbit-panel/, "Abrir la conversación con Ribbit"], [/ribbit voice/, "Hablarle a Ribbit"],
        [/overlay\("keys"\)/, "Ver los atajos"], [/overlay\("dashboard"\)/, "Panel de inicio"],
        [/overlay\("wallpapers"\)/, "Fondos de pantalla"], [/missioncenter/, "Administrador de tareas"],
        [/app personalizar/, "Abrir Personalizar"], [/window\.close/, "Cerrar la ventana"],
        [/anura-tecla perfil/, "Cambiar entre ahorro y rendimiento"], [/fullscreen\(\)/, "Pantalla completa"], [/float\(/, "Ventana flotante o acoplada"],
        [/switcher next/, "Cambiar de ventana"], [/switcher prev/, "Cambiar de ventana (orden inverso)"],
        [/ventana izquierda/, "Ventana a la izquierda"], [/ventana derecha/, "Ventana a la derecha"],
        [/ventana centrar/, "Centrar la ventana"], [/ventana escritorio/, "Mostrar el escritorio"],
        [/ventana arriba/, "Ventana arriba"], [/ventana abajo/, "Ventana abajo"],
        [/mode = "maximized"/, "Maximizar o restaurar"], [/special:minimizadas/, "Minimizar la ventana"],
        [/toggle_special/, "Ver las minimizadas"], [/focus\(\{ workspace = "r-1"/, "Escritorio anterior"],
        [/focus\(\{ workspace = "r\+1"/, "Escritorio siguiente"], [/move\(\{ workspace = "r-1"/, "Llevar la ventana al escritorio anterior"],
        [/move\(\{ workspace = "r\+1"/, "Llevar la ventana al escritorio siguiente"], [/capture start/, "Captura con recorte"],
        [/screenshot completa/, "Captura de toda la pantalla"], [/screenshot ventana/, "Captura de la ventana"],
        [/overlay\("clipboard"\)/, "Portapapeles"], [/overlay\("emoji"\)/, "Panel de emojis"], [/gamemode toggle/, "Modo Juego"], [/desk clean/, "Escritorio limpio (oculta los widgets)"], [/desk zen/, "Modo Zen"], [/overlay\("gamepanel"\)/, "Panel del Modo Juego"], [/matar-juego/, "Cerrar un juego congelado"], [/overlay\("control"\)/, "Notificaciones y ajustes rápidos"],
        [/duckduckgo/, "Abrir el navegador"], [/lupa mas/, "Lupa: acercar"], [/lupa menos/, "Lupa: alejar"],
        [/lupa normal/, "Lupa: tamaño normal"], [/RaiseVolume|5%\+"\)/, "Subir el volumen"], [/set-volume @DEFAULT_AUDIO_SINK@ 5%-/, "Bajar el volumen"],
        [/SINK@ toggle/, "Silenciar"], [/SOURCE@ toggle/, "Silenciar el micrófono"], [/brightnessctl set 5%\+/, "Subir el brillo"],
        [/brightnessctl set 5%-/, "Bajar el brillo"], [/gnome-calculator/, "Calculadora"], [/play-pause/, "Reproducir o pausar"], [/playerctl next/, "Siguiente canción"],
        [/playerctl previous/, "Canción anterior"], [/toggle acople/, "Acomodar la ventana en una zona"], [/overlay\("overview"\)/, "Ver todas las ventanas"],
        [/replay save/, "Guardar los últimos 30 segundos"], [/luz mas/, "Subir la luz del teclado"], [/luz menos/, "Bajar la luz del teclado"], [/luz cambiar/, "Activar o desactivar la luz del teclado"]
    ]
    function labelOf(action, comment) {
        for (const n of names) if (n[0].test(action)) return n[1]
        if (comment) return comment.charAt(0).toUpperCase() + comment.slice(1)
        const m = action.match(/exec_cmd\("([^"]+)"\)/)
        return m ? "Ejecutar «" + m[1] + "»" : action
    }

    // "mod .. \" + E\"" → "SUPER + E"
    function evalCombo(expr) {
        let out = ""
        for (const t of expr.split("..").map(x => x.trim())) {
            if (t === "mod") out += "SUPER"
            else if (/^".*"$/.test(t)) out += t.slice(1, -1)
            else return ""
        }
        return out
    }
    function norm(c) { return c.split("+").map(x => x.trim()).filter(x => x).map(x => x.length === 1 ? x.toUpperCase() : x).join(" + ") }

    FileView {
        id: src
        path: root.dir + "keybinds.lua"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const pre = [], list = []
            for (const line of text().split("\n")) {
                if (/^local /.test(line)) { pre.push(line); continue }
                const m = line.match(/^hl\.bind\((.+?),\s*(hl\.dsp\..*?\)|overlay\("[^"]+"\))(\s*,\s*\{[^}]*\})?\)\s*(?:--\s*(.*))?$/)
                if (!m) continue
                const combo = root.evalCombo(m[1])
                if (!combo || /mouse:/.test(combo)) continue
                list.push({ combo: root.norm(combo), comboExpr: m[1], action: m[2], opts: (m[3] || "").replace(/^\s*,\s*/, ""), label: root.labelOf(m[2], m[4]) })
            }
            root.preamble = pre.join("\n")
            root.defaults = list
            if (root._applied === null) root._applied = { overrides: root.overrides, custom: root.custom }
        }
    }

    // lo guardado (Prefs: keyOverrides, customKeys)
    function load(o, c) {
        overrides = o || {}; custom = c || []
        _applied = { overrides: overrides, custom: custom }   // atajos.lua ya los aplicó al iniciar Hyprland
    }

    function comboOf(d) { return d.combo in overrides ? overrides[d.combo] : d.combo }
    // teclas para mostrar un atajo de fábrica (["Super", "E"]) con lo que el usuario cambió; null si lo desactivó
    readonly property var keyNames: ({ "Super": "SUPER", "Ctrl": "CTRL", "Alt": "ALT", "Mayús": "SHIFT", "Esc": "Escape", "Impr Pant": "Print", "Espacio": "Space", "Enter": "Return",
                                       "/": "slash", ".": "period", "↑": "up", "↓": "down", "←": "left", "→": "right",
                                       ",": "comma", "+": "plus", "-": "minus", "=": "equal", "Ñ": "ntilde", "Supr": "Delete", "Retroceso": "BackSpace", "Inicio": "Home", "Fin": "End",
                                       "Re Pág": "Prior", "Av Pág": "Next", "Insert": "Insert", "+ numérico": "KP_Add", "- numérico": "KP_Subtract",
                                       "Subir volumen": "XF86AudioRaiseVolume", "Bajar volumen": "XF86AudioLowerVolume", "Silencio": "XF86AudioMute", "Micrófono": "XF86AudioMicMute",
                                       "Subir brillo": "XF86MonBrightnessUp", "Bajar brillo": "XF86MonBrightnessDown", "Subir luz del teclado": "XF86KbdBrightnessUp", "Bajar luz del teclado": "XF86KbdBrightnessDown",
                                       "Luz del teclado": "XF86KbdLightOnOff", "Tecla del fabricante": "XF86Launch4", "Reproducir": "XF86AudioPlay", "Calculadora": "XF86Calculator", "Siguiente": "XF86AudioNext", "Anterior": "XF86AudioPrev" })
    // nombre de una tecla para mostrarla, y al revés: «Enter» ↔ «Return»
    function keyLabel(k) { return Object.keys(keyNames).find(n => keyNames[n].toLowerCase() === k.toLowerCase()) ?? k }
    function keyRaw(t) { const n = Object.keys(keyNames).find(x => x.toLowerCase() === t.toLowerCase()); return n ? keyNames[n] : t }
    // «SUPER + Return» → ["Super", "Enter"]; soltar Super se escribe «SUPER + SUPER_L» y es una sola tecla
    function pretty(combo) { return combo.split("+").map(k => k.trim()).filter(k => k && k !== "SUPER_L").map(keyLabel) }
    // una app elegida por su nombre se guarda como «gtk-launch id»: se muestra su nombre, no el comando
    function appCmd(entry) { return "gtk-launch " + entry.id }
    function cmdName(cmd) { const e = cmd.indexOf("gtk-launch ") === 0 ? DesktopEntries.byId(cmd.slice(11)) : null; return e ? e.name : cmd }
    function appsLike(text) {
        const n = s => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(), q = n(text.trim())
        if (q.length < 2) return []
        return DesktopEntries.applications.values.filter(e => !e.noDisplay && n(e.name).includes(q)).sort((a, b) => n(a.name).indexOf(q) - n(b.name).indexOf(q)).slice(0, 4)
    }
    // en qué grupo de la página va cada atajo
    readonly property var groups: ["Abrir", "Ventanas", "Escritorios", "Captura, sonido y pantalla"]
    function groupOf(d) {
        const t = d.action + " " + d.combo
        return /workspace = |ventana escritorio/.test(t) && !/special:minimizadas/.test(t) ? groups[2]
             : /XF86(?!Calc|Launch)|screenshot|capture|clip|lupa|gamemode|gamepanel|night|luz/i.test(t) && !/clipboard/.test(t) ? groups[3]
             : /window|ventana|switcher|toggle_special|float|acople|snap|minimizadas/i.test(t) ? groups[1] : groups[0]
    }
    function shown(keys) {
        const orig = keys.map(k => keyNames[k] ?? k).join(" + ")
        if (!(orig in overrides)) return keys
        if (!overrides[orig]) return null
        return overrides[orig].split(" + ").map(keyLabel)
    }
    // quién usa ya esta combinación (para avisar antes de pisar otro atajo)
    function usedBy(combo, exceptCombo) {
        // «ALT + SUPER + X» y «SUPER + ALT + x» son la misma, se marquen en el orden que se marquen
        const same = x => x.split("+").map(p => p.trim().toLowerCase()).filter(p => p).sort().join("+"), c = same(combo)
        for (const d of defaults) if (d.combo !== exceptCombo && same(comboOf(d)) === c) return d.label
        for (const k of custom) if (k.combo !== exceptCombo && same(k.combo) === c) return "«" + cmdName(k.cmd) + "»"
        return ""
    }

    // qué hace cada tecla junto con estos modificadores (["SUPER", "SHIFT"]) → { "E": "Abrir Archivos" }
    function usedWith(mods) {
        const all = ["SUPER", "CTRL", "ALT", "SHIFT"], want = all.filter(m => mods.includes(m)).join(), out = {}
        const add = (combo, what) => {
            const p = combo.split("+").map(x => x.trim()).filter(x => x), k = p.filter(x => !all.includes(x.toUpperCase()))
            if (k.length === 1 && all.filter(m => p.some(x => x.toUpperCase() === m)).join() === want) out[k[0].length === 1 ? k[0].toUpperCase() : keyLabel(k[0])] = what
        }
        for (const d of defaults) add(comboOf(d), d.label)
        for (const k of custom) add(k.combo, "Abrir «" + cmdName(k.cmd) + "»")
        return out
    }
    function cmdIcon(cmd) { const e = cmd.indexOf("gtk-launch ") === 0 ? DesktopEntries.byId(cmd.slice(11)) : null; return e && e.icon || "utilities-terminal-symbolic" }
    readonly property int changedCount: Object.keys(overrides).length
    function restoreAll() { const before = overrides; overrides = {}; commit(); return before }
    function putBack(o) { overrides = o; commit() }
    function setOverride(orig, combo) { const o = Object.assign({}, overrides); o[orig] = combo === "" ? "" : norm(combo); overrides = o; commit() }
    function restore(orig) { const o = Object.assign({}, overrides); delete o[orig]; overrides = o; commit() }
    function addCustom(combo, cmd) { custom = custom.concat([{ combo: norm(combo), cmd: cmd }]); commit() }
    function removeCustom(i) { const c = custom.slice(); c.splice(i, 1); custom = c; commit() }

    function q(s) { return '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"' }
    function luaFor(state) {
        // primero se sueltan todas y después se ponen: de a una, al pasar una combinación de un atajo a otro
        // se borraba el que recién la había tomado
        const L = [], free = []
        for (const orig in state.overrides) {
            const d = defaults.find(x => x.combo === orig); if (!d) continue
            free.push("pcall(hl.unbind, " + q(orig) + ")")
            if (state.overrides[orig]) L.push("hl.bind(" + q(state.overrides[orig]) + ", " + d.action + (d.opts ? ", " + d.opts : "") + ")")
        }
        for (const k of state.custom) L.push("hl.bind(" + q(k.combo) + ", hl.dsp.exec_cmd(" + q(k.cmd) + "))")
        return free.concat(L)
    }
    function undoFor(state) {
        const L = [], free = []
        for (const k of state.custom) free.push("pcall(hl.unbind, " + q(k.combo) + ")")
        for (const orig in state.overrides) {
            const d = defaults.find(x => x.combo === orig); if (!d) continue
            if (state.overrides[orig]) free.push("pcall(hl.unbind, " + q(state.overrides[orig]) + ")")
            L.push("hl.bind(" + q(orig) + ", " + d.action + (d.opts ? ", " + d.opts : "") + ")")
        }
        return free.concat(L)
    }
    function commit() {
        const now = { overrides: overrides, custom: custom }
        const body = luaFor(now)
        // archivo para los próximos inicios
        out.setText("-- AnuraOS · atajos cambiados en Personalizar › Atajos (se genera solo; no editar a mano)\n"
                    + preamble + "\n" + body.join("\n") + "\n")
        // y ahora mismo: deshacer lo anterior y aplicar lo nuevo
        const chunk = preamble + "\n" + (_applied ? undoFor(_applied).join("\n") : "") + "\n" + body.join("\n")
        Quickshell.execDetached(["hyprctl", "eval", chunk])
        _applied = now
        saved()
    }
    signal saved()

    FileView { id: out; path: root.dir + "atajos.lua"; atomicWrites: true; printErrors: false }
}
