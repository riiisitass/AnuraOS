pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../theme"

// Preferencias de Personalizar: se guardan en ~/.local/state/anura/prefs.json
// y se aplican al momento (Theme, reglas de blur de Hyprland, animaciones).
Singleton {
    id: root

    property string glass: "liquid"          // densidad: sutil | liquid (Equilibrado) | solido («intenso» = sutil, de antes)
    property bool blurWindows: true
    property bool blurIslands: true
    property bool blurDock: true                 // cristal ahumado en el dock, como la barra y los widgets
    property string eqPreset: "plano"        // ecualizador (Personalizar › Sonidos); las 10 ganancias en dB
    property var eqGains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property bool lightMode: false            // Modo Ligero: sin blur ni sombras
    property bool autoHideWidgets: false      // los widgets se apartan mientras hay ventanas en el escritorio
    property string widgetLayout: "clean"     // clean | izquierda | derecha | dashboard
    property string sound: "original"
    property string displayName: ""
    property string userPhoto: ""                // foto del perfil, ya recortada (services/Profile.qml)
    // el nombre que se muestra en todas partes: el de Personalizar › Perfil, o el usuario con mayúscula
    readonly property string shownName: {
        if (displayName) return displayName
        const u = Quickshell.env("USER") || "liveuser"
        return u.charAt(0).toUpperCase() + u.slice(1)
    }
    property int rounding: 14
    property int gaps: 12
    property string profile: "trabajo"
    property bool dimInactive: true
    property string windowButtons: "derecha"     // derecha (como Windows, por defecto) | izquierda (como macOS)
    property bool tiling: false                   // ventanas nuevas en mosaico en vez de flotantes
    property var mutedApps: []                    // apps cuyas notificaciones no saltan como aviso
    property var knownApps: []                    // apps que han avisado alguna vez (para poder silenciarlas)
    property string toastPlace: "derecha"         // dónde salta el aviso: derecha | centro | abajo
    property string toastTime: "normal"           // cuánto se queda: corto | normal | largo
    property bool updateNotices: true             // avisar cuando hay actualizaciones
    property double updateNoticeAt: 0             // cuándo salió el último aviso (ms)
    property bool quietNights: false              // sin avisos entre estas horas
    property int quietFrom: 22
    property int quietTo: 7
    property bool phone: false                    // «Tu celular» (KDE Connect): apagado hasta que lo actives
    property real soundVolume: 1                 // volumen propio de los avisos (0–1)
    property var mutedSounds: []                 // sonidos apagados uno por uno: aviso, captura, conectado…
    property bool systemSounds: true              // toques breves: captura, USB, papelera, Modo Juego
    property bool autoDark: false                 // modo oscuro de 19:00 a 7:00, claro de día
    property int nightTemp: 4000              // luz nocturna: menos es más cálida (2500 a 5500 K)
    property bool autoNightLight: false
    property bool sunSchedule: false              // los dos anteriores, con el amanecer y el atardecer reales (Sun.qml)
    property string weatherCity: ""               // ciudad del clima («Concepción, Chile»); vacía = por la conexión
    property string sunTimes: ""                  // «2026-12-23 6:34 20:55»: último amanecer y atardecer conocidos
    property int wallRotate: 0
    // distribución del teclado: de fábrica, la que se eligió al instalar (la misma del inicio de sesión)
    readonly property string sysLayout: { const m = /"XkbLayout"\s+"([\w,]+)"/.exec(kbFile.text() || ""); return m ? m[1] : "latam" }
    readonly property string sysVariant: { const m = /"XkbVariant"\s+"([\w,-]+)"/.exec(kbFile.text() || ""); return m ? m[1] : "" }
    property string kbLayout: sysLayout
    FileView { id: kbFile; path: "/etc/X11/xorg.conf.d/00-keyboard.conf"; blockLoading: true; printErrors: false }
    property real mouseSpeed: 0                   // -1 (lento) … 1 (rápido)
    property bool mouseFlat: false                // mouse 1:1 (sin aceleración) siempre, no solo en Modo Juego
    property bool naturalScroll: false            // rueda del mouse «natural» (al revés de Windows)
    property bool highContrast: false             // Accesibilidad: textos y bordes más marcados, paneles más opacos
    property bool lessMotion: false               // Accesibilidad: sin animaciones, pero con blur
    readonly property bool calm: lightMode || lessMotion
    property real appText: 1                      // letra de las apps: 1 | 1.15 | 1.3
    property real wheelSpeed: 1                   // rueda del mouse: 0,5 (lenta) … 3 (rápida)
    property bool leftHanded: false               // clic izquierdo y derecho cambiados
    property int cursorSize: 24                   // tamaño del puntero: 24 | 36 | 48
    property bool touchPause: true                // el touchpad no se mueve mientras se escribe
    property bool touchNatural: true              // touchpad: el contenido sigue a los dedos, como Windows de fábrica
    property bool tapClick: true                  // tocar el touchpad para hacer clic
    property int repeatRate: 25                   // letras por segundo al mantener una tecla
    property int repeatDelay: 600                 // espera antes de repetir (ms)
    property bool trashAutoClean: false           // vaciar de la papelera lo que lleva más de 30 días
    property bool dockAutoHide: false             // el dock se esconde siempre y aparece abajo
    property string dockSize: "normal"            // chico | normal | grande
    property bool hotCorner: false                // esquina superior izquierda abre el lanzador
    property real scale: 1                        // tamaño de todo en pantalla (1, 1.25, 1.5, 2)                    // minutos entre fondos automáticos (0 = no cambia)           // luz nocturna de 20:00 a 7:00
    property int lockMinutes: 10
    // Fusión Anura: onda «Gota de Cristal» al desbloquear (y al iniciar la sesión)
    property bool unlockAnim: true
    // agua en movimiento en el bloqueo: auto (solo fondos de lago) | si | no
    property string lockWater: "auto"
    // reloj de la pantalla de bloqueo (cortina del shell y hyprlock): tipografía y peso
    property string lockClock: "inter"
    readonly property var lockClocks: ({
        inter:      { n: "Clásico",    f: "Inter",      w: Font.Bold,      hl: "Inter Bold",        s: 160, hs: 120 },
        fina:       { n: "Fino",       f: "Inter",      w: Font.Light,     hl: "Inter Light",       s: 172, hs: 128 },
        serif:      { n: "Editorial",  f: "Noto Serif", w: Font.Medium,    hl: "Noto Serif Medium", s: 150, hs: 112 },
        redonda:    { n: "Redondo",    f: "Nunito",     w: Font.ExtraBold, hl: "Nunito ExtraBold",  s: 160, hs: 120 },
        geometrica: { n: "Geométrico", f: "Comfortaa",  w: Font.Bold,      hl: "Comfortaa Bold",    s: 140, hs: 104 }
    })
    property int lockWeight: 0                    // grosor de la hora: 0 = el del estilo; 100 (fino) a 900 (grueso)
    property real lockBright: 1                   // opacidad de la hora
    property bool lockGlass: false                // hora de cristal (translúcida) en vez de sólida
    property bool lockTall: false                 // dígitos altos
    property string lockTone: ""                  // color de la hora ("" = blanco de noche, tinta de día)
    property bool lockShortDate: false
    property string lockNotifs: "privado"         // avisos en el bloqueo: todo | privado (sin el mensaje) | no
    property bool lockAlbum: true                 // fondo con los colores del álbum al ampliar la carátula
    property bool depthAlways: false              // el personaje pasa por delante aunque tape la hora
    property real lockX: 0.5                      // lugar de la hora en el bloqueo (centro, de 0 a 1) y su tamaño
    property real lockY: 0.09
    property real lockScale: 1
    property bool clockDepth: true                // efecto profundidad: la hora detrás del personaje del fondo
    property bool lockClassic: false              // bloquear con hyprlock
    readonly property var lockClockStyle: lockClocks[lockClock] ?? lockClocks.inter
    property int screenOffMinutes: 11             // 0 = nunca
    property int suspendMinutes: 30               // 0 = nunca
    property bool showActiveApp: true
    property bool showTrash: true
    property bool dockTrash: false            // papelera al final del dock
    readonly property bool deskTrash: showTrash && !dockTrash     // una sola: en el dock o en el escritorio
    property bool snapGrid: true
    property bool showDesktopFiles: true      // archivos de ~/Escritorio como íconos
    property bool clockSeconds: false         // reloj de la isla con segundos
    property bool clock12h: false             // 3:05 p. m. en vez de 15:05
    property bool batteryPercent: true        // porcentaje junto al ícono de batería
    property bool barPerf: true               // aros de CPU y temperatura en la isla derecha
    property bool autoGameMode: true          // Modo Juego solo al abrir un juego
    property bool gameFreeze: true            // Modo Juego: congela las apps de fondo que no suenan ni trabajan
    property bool gameFocus: true             // Modo Juego: lo de fondo a los núcleos que el juego no prefiere
    property bool gameOtherHz: false          // Modo Juego: los monitores sin el juego bajan a 60 Hz (anura-monitores jugar)
    property bool doNotDisturb: false
    property double dndUntil: 0               // hasta cuándo (0 = sin límite)
    property string panelMode: ""             // resolución y Hz elegidos para la pantalla integrada («1920x1080@60.00»); vacío: los mejores
    property var hzOffered: []                // monitores a los que ya se les ofreció su frecuencia más alta
    // mosaicos del Centro de control, en orden (los conoce modules/control/QuickGrid.qml)
    property var ccTiles: ["oscuro", "nomolestar", "juego", "nocturna", "ahorro", "activo"]
    property bool cmdAutoClose: false         // terminal de «Ejecutar»: se cierra sola 3 s después de terminar bien
    property bool gameSummary: false          // al cerrar un juego: FPS, tirones y temperaturas (los anota MangoHud)
    property bool mangohud: false             // FPS y rendimiento sobre los juegos (MangoHud)
    property bool replay: false               // repetición instantánea: los últimos 30 s, Alt+F10 los guarda
    property bool gameFsr: false              // WINE_FULLSCREEN_FSR: escalado FSR en juegos de Windows
    property bool protonWayland: false        // PROTON_ENABLE_WAYLAND (experimental)
    property int chargeLimit: 100             // límite de carga de la batería (ribbit battery)
    property var launches: ({})               // veces que se abrió cada app (lanzador: Frecuentes)
    property int emojiTone: 0                 // tono de piel de los emojis: 0 amarillo, 1 a 5 de claro a oscuro
    property var iconOrder: []                // orden de los íconos del escritorio elegido al arrastrar
    property var iconPos: ({})                // casilla donde el usuario dejó cada ícono: { nombre: [columna, fila] }
    property var keyOverrides: ({})          // atajos de fábrica cambiados (Personalizar › Atajos)
    property var customKeys: []              // atajos nuevos del usuario
    property var hiddenApps: []               // apps que el usuario ocultó del lanzador
    property string superAlt: ""              // otra tecla que también hace de Super: caps (Bloq Mayús) | menu
    property bool superLauncher: true         // soltar Super abre el lanzador
    property bool ribbitDance: true           // baila cuando suena música
    property bool ribbitHistory: true         // guarda las conversaciones (services/Chats.qml)
    property bool askWithQuestion: true       // «?» en el lanzador pregunta a Ribbit

    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/prefs.json"
    readonly property var keys: ["eqPreset", "eqGains", "dndUntil", "panelMode", "hzOffered", "updateNotices", "updateNoticeAt", "knownApps", "toastPlace", "toastTime", "ribbitDance", "ribbitHistory", "cmdAutoClose", "depthAlways", "lockX", "lockY", "lockScale", "ccTiles", "glass", "blurWindows", "blurIslands", "blurDock", "lightMode", "autoHideWidgets", "widgetLayout", "sound", "displayName", "userPhoto", "rounding", "gaps", "profile", "dimInactive", "gameFreeze", "gameFocus", "gameOtherHz", "lockMinutes", "lockClock", "lockWeight", "lockBright", "lockGlass", "lockTall", "lockTone", "lockShortDate", "lockNotifs", "lockAlbum", "lockClassic", "clockDepth", "unlockAnim", "lockWater", "systemSounds", "soundVolume", "mutedSounds", "showActiveApp", "showTrash", "dockTrash", "snapGrid", "showDesktopFiles", "clockSeconds", "clock12h", "batteryPercent", "barPerf", "autoGameMode", "mangohud", "gameSummary", "replay", "gameFsr", "protonWayland", "chargeLimit", "doNotDisturb", "launches", "hiddenApps", "emojiTone", "iconOrder", "iconPos", "superLauncher", "askWithQuestion", "windowButtons", "tiling", "mutedApps", "quietNights", "quietFrom", "quietTo", "phone", "autoDark", "autoNightLight", "nightTemp", "sunSchedule", "sunTimes", "weatherCity", "wallRotate", "kbLayout", "superAlt", "mouseSpeed", "mouseFlat", "naturalScroll", "highContrast", "lessMotion", "appText", "wheelSpeed", "leftHanded", "cursorSize", "touchPause", "touchNatural", "tapClick", "repeatRate", "repeatDelay", "scale", "hotCorner", "dockAutoHide", "dockSize", "trashAutoClean", "screenOffMinutes", "suspendMinutes", "keyOverrides", "customKeys"]
    // solo estas cambian Hyprland: las demás no mandan un hyprctl cada vez
    readonly property var visualKeys: ["glass", "blurWindows", "blurIslands", "blurDock", "lightMode", "rounding", "gaps", "dimInactive", "windowButtons", "tiling", "kbLayout", "superAlt", "mouseSpeed", "mouseFlat", "naturalScroll", "lessMotion", "wheelSpeed", "leftHanded", "cursorSize", "touchPause", "touchNatural", "tapClick", "repeatRate", "repeatDelay", "scale"]
    property bool _loaded: false
    property int _cursor: 24

    // cambio de tamaño a prueba: si no se confirma en 15 s, vuelve al anterior (la ventana crece con él)
    property real scalePrev: 1
    property int scaleSecs: 0
    // al cambiar la escala la ventana se vuelve a abrir bajo el puntero y pueden llegar clics fantasma
    // al botón que quedó debajo: se ignoran un momento, y el tamaño recién deshecho no se vuelve a probar al tiro
    property real _scaleAt: 0
    property real _undone: 0
    property real _undoneAt: 0
    onScaleChanged: _scaleAt = Date.now()
    function tryScale(v) {
        if (v === scale || Date.now() - _scaleAt < 1500) return
        if (v === _undone && Date.now() - _undoneAt < 20000) return
        scalePrev = scale; scaleSecs = 15; set("scale", v)
    }
    function undoScale() { _undone = scale; _undoneAt = Date.now(); scaleSecs = 0; set("scale", scalePrev) }
    Timer {
        interval: 1000; repeat: true; running: root.scaleSecs > 0
        onTriggered: { if (root.scaleSecs === 1) root.undoScale(); else root.scaleSecs-- }
    }
    function set(k, v) { root[k] = v; if (visualKeys.includes(k)) apply(); if (/Minutes$/.test(k)) writeIdle(); if (k === "lockClock") writeLockClock()
        // con un perfil de monitores, la escala de cada monitor manda sobre la general: se cambia también ahí
        if (k === "scale") Quickshell.execDetached(["anura-monitores", "escala", String(validScale(v))])
        save() }
    // hyprlock lee la tipografía del reloj de este archivo (variables que usa hypr/hyprlock.conf)
    function writeLockClock() {
        const st = lockClockStyle
        clockFile.setText("# Lo escribe AnuraOS (Personalizar › Bloqueo)\n$relojFuente = " + st.hl + "\n$relojTamano = " + st.hs + "\n")
    }
    FileView { id: clockFile; path: Quickshell.env("HOME") + "/.config/hypr/hyprlock-reloj.conf"; blockLoading: false; printErrors: false }
    // hypridle: bloqueo, pantalla apagada y suspensión según Personalizar › Bloqueo
    function writeIdle() {
        const L = (t, on, res) => "listener {\n    timeout = " + t * 60 + "\n    on-timeout = " + on + (res ? "\n    on-resume = " + res : "") + "\n}\n"
        let c = "# Lo escribe AnuraOS (Personalizar › Bloqueo)\ngeneral {\n    lock_cmd = anura-bloquear\n    before_sleep_cmd = loginctl lock-session\n"
              + "    after_sleep_cmd = hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'\n}\n"
        if (lockMinutes > 0) c += L(lockMinutes, "loginctl lock-session")
        if (screenOffMinutes > 0) c += L(screenOffMinutes, "hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'", "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'")
        // anura-suspender espera si hay una instalación, una descarga o música
        if (suspendMinutes > 0) c += L(suspendMinutes, "anura-suspender", "anura-suspender cancelar")
        // portátiles con batería: la luz del teclado se apaga tras 30 s sin tocar nada y vuelve al escribir
        c += "listener {\n    timeout = 30\n"
           + "    on-timeout = grep -qs 0 /sys/class/power_supply/A*/online && brightnessctl -sd '*::kbd_backlight' set 0 >/dev/null && touch \"$XDG_RUNTIME_DIR/anura-kbd\"\n"
           + "    on-resume = [ -f \"$XDG_RUNTIME_DIR/anura-kbd\" ] && rm -f \"$XDG_RUNTIME_DIR/anura-kbd\" && brightnessctl -rd '*::kbd_backlight' >/dev/null\n}\n"
        idleFile.setText(c)
        // se reinicia para leerlo
        Quickshell.execDetached(["sh", "-c", 'sleep 0.3; pkill -x hypridle; sleep 0.5; pkill -KILL -x hypridle; exec setsid hypridle >/dev/null 2>&1'])
    }
    FileView {
        id: idleFile; path: Quickshell.env("HOME") + "/.config/hypr/hypridle.conf"; blockLoading: false; printErrors: false
        // el archivo de fábrica bloqueaba y suspendía a otros minutos que los que se ven en Personalizar, y los de antes
        // suspendían a mitad de una descarga: se escribe otra vez con lo elegido. Uno hecho a mano no se toca
        onLoaded: { root._idleOld = /AnuraOS/.test(text().split("\n")[0]) && /systemctl suspend/.test(text()); root._idleFix() }
    }
    property bool _idleOld: false
    function _idleFix() { if (_loaded && _idleOld) { _idleOld = false; writeIdle() } }      // con las preferencias ya leídas
    function countLaunch(id) {
        if (!id) return
        const o = Object.assign({}, launches); o[id] = (o[id] || 0) + 1
        set("launches", o)
    }
    // se escribe medio segundo después del último cambio: arrastrar un deslizador o un ícono ya no lanza
    // un proceso por cada paso
    function save() { if (_loaded) saveTimer.restart() }
    Timer { id: saveTimer; interval: 500; onTriggered: root._write() }
    Component.onDestruction: if (saveTimer.running) _write()      // un cambio hecho justo antes de recargar se perdía
    function _write() {
        const o = {}
        keys.forEach(k => o[k] = root[k])
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1.tmp" && mv -f "$1.tmp" "$1"', "sh", path, JSON.stringify(o)])
    }
    // Hyprland solo acepta escalas que dejen un tamaño lógico entero: se busca la más cercana
    // a la pedida (si no, muestra un aviso rojo y vuelve a 1)
    function validScale(want) {
        if (!Quickshell.screens.length || want === 1) return 1
        const sizes = Array.from(Quickshell.screens).map(s => [Math.round(s.width * s.devicePixelRatio), Math.round(s.height * s.devicePixelRatio)])
        const whole = v => Math.abs(v - Math.round(v)) < 0.001
        // la misma escala va a todos los monitores: primero una que sirva en todos; si no hay, la del principal
        for (const set of [sizes, sizes.slice(0, 1)])
            for (let k = 0; k <= (set === sizes && sizes.length > 1 ? 18 : 60); k++)      // para todos, a 0,15 como mucho de lo pedido
                for (const c of [want - k / 120, want + k / 120])
                    if (c >= 1 && set.every(s => whole(s[0] / c) && whole(s[1] / c))) return +c.toFixed(6)
        return 1
    }
    readonly property string touchpadLua: "for _, d in ipairs(hl.get_devices()) do if d.name and d.name:lower():find('touchpad', 1, true) then hl.device({ name = d.name, accel_profile = 'adaptive' }) end end"
    function apply() {
        // en Modo Juego siguen apagados aunque se cambie un ajuste a mitad del juego
        const on = b => (b && !lightMode && !SystemStatus.gameMode) ? "true" : "false"
        const rule = (ns, b) => 'hl.layer_rule({ name = "glass-' + ns + '", match = { namespace = "^' + ns + '$" }, blur = ' + on(b) + ', ignore_alpha = 0 })'
        const lua = "function() "
            + "hl.config({ decoration = { rounding = " + rounding + ", blur = { enabled = " + on(true) + " }, shadow = { enabled = " + on(true) + " } }, general = { gaps_out = " + gaps + " } }) "
            + "hl.config({ animations = { enabled = " + (!calm && !SystemStatus.gameMode) + " } }) "
            + "hl.config({ decoration = { dim_inactive = " + (dimInactive ? "true" : "false") + " } }) "
            + "hl.window_rule({ name = 'anura-noblur', match = { class = '.*' }, no_blur = " + (blurWindows && !lightMode ? "false" : "true") + " }) "
            + rule("anura-bar", blurIslands) + " " + rule("anura-dock", blurDock) + " "
            + rule("anura-overlay", true) + " " + rule("anura-widgets", true) + " "
            // botones de la barra de ventana a la izquierda o a la derecha (con cerrar en la punta)
            + "if hl.plugin.hyprbars then hl.config({ plugin = { hyprbars = { bar_buttons_alignment = '" + (windowButtons === "derecha" ? "right" : "left") + "', "
            // barra de las ventanas y sombra al tono del modo: de día un plano niebla con tinta y sombra suave
            + toneLua() + " end "
            // mosaico: las ventanas nuevas se acomodan en cuadrícula (las de diálogo siguen flotando)
            + "hl.monitor({ output = '', mode = 'preferred', position = 'auto', scale = " + validScale(scale) + " }) "
            + "hl.config({ input = { kb_layout = '" + kbLayout + "', kb_variant = '" + (kbLayout === sysLayout ? sysVariant : "") + "', kb_options = '" + ({ caps: "caps:super", menu: "altwin:menu_win" }[superAlt] ?? "") + "', sensitivity = " + mouseSpeed.toFixed(2) + ", natural_scroll = " + naturalScroll + ", scroll_factor = " + wheelSpeed.toFixed(2) + ", left_handed = " + leftHanded
            + ", accel_profile = '" + (mouseFlat || SystemStatus.gameMode ? "flat" : "adaptive") + "'"
            + ", repeat_rate = " + repeatRate + ", repeat_delay = " + repeatDelay
            + ", touchpad = { natural_scroll = " + touchNatural + ", tap_to_click = " + tapClick + ", disable_while_typing = " + touchPause + " } } }) "
            // el 1:1 es para el mouse: el touchpad sin aceleración se siente lentísimo
            + (mouseFlat || SystemStatus.gameMode ? touchpadLua + " " : "")
            + "hl.window_rule({ name = 'flotantes', match = { class = '.*', xwayland = false }, float = " + (tiling ? "false" : "true") + ", center = " + (tiling ? "false" : "true") + " }) "
            + "hl.window_rule({ name = 'flotantes-x11', match = { class = '.*', xwayland = true, title = '.+' }, float = " + (tiling ? "false" : "true") + ", center = " + (tiling ? "false" : "true") + " })"
            + " end"
        Quickshell.execDetached(["hyprctl", "dispatch", lua])
        // el puntero solo se toca si cambió: Hyprland arranca con 24
        if (cursorSize !== _cursor) {
            _cursor = cursorSize
            Quickshell.execDetached(["hyprctl", "setcursor", "Bibata-Modern-Classic", String(cursorSize)])   // las apps GTK, en GtkSync
        }
        SystemStatus._applyHz()   // la pantalla interna tiene regla propia (Hz según cargador): toma la escala nueva
    }

    // barra de las ventanas (hyprbars) y sombra al tono del modo: de día un plano niebla con tinta
    // #11151E y una sombra suave para que las ventanas blancas floten limpias sobre el fondo claro
    // sin blur nada debe transparentarse: el shell, las barras de ventana, la terminal y Archivos (GtkSync) pasan a sólidos
    readonly property bool solid: glass === "solido" || highContrast || lightMode || SystemStatus.gameMode
    onSolidChanged: retone()
    function retone() { if (_loaded) Quickshell.execDetached(["hyprctl", "dispatch", "function() if hl.plugin.hyprbars then hl.config({ plugin = { hyprbars = { " + toneLua() + " end end"]) }
    function toneLua() {
        return "bar_color = '" + (Theme.isDark ? (solid ? "rgba(121823ff)" : "rgba(1218239e)") : solid ? "rgba(f4f8feff)" : "rgba(f4f8feb8)") + "', ['col.text'] = '" + (Theme.isDark ? "rgb(f3f6fc)" : "rgb(11151e)") + "' } } }) "
            + "hl.config({ decoration = { shadow = { color = '" + (Theme.isDark ? "rgba(00000061)" : "rgba(11151e24)") + "' } } }) "
            + "hl.window_rule({ name = 'anura-titulo', match = { class = '.*' }, ['hyprbars:title_color'] = '" + (Theme.isDark ? "rgb(f3f6fc)" : "rgb(11151e)") + "' })"
    }
    Connections {
        target: Theme
        function onIsDarkChanged() { root.retone() }
    }
    // Hyprland relee su configuración al guardar los monitores o al editar un .lua, y ahí volvía todo a fábrica
    // (teclado, mouse, desenfoque, tono de las barras) hasta la próxima sesión: se aplica otra vez lo elegido
    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (ev.name === "configreloaded" && root._loaded) reapply.restart() }
    }
    // Sutil: más transparencia; Equilibrado: la de diseño; Sólido: opaco del todo (0 % transparencia).
    // Sin blur (Modo Ligero y Modo Juego) también opaco: si no, el texto de atrás se lee a través de menús y ventanas
    Binding { target: Theme; property: "highContrast"; value: root.highContrast }
    Binding { target: Theme; property: "flat"; value: root.solid }
    Binding { target: Motion; property: "reduced"; value: root.calm || SystemStatus.gameMode }
    Binding {
        target: Theme; property: "glassOpacity"
        value: root.solid ? 0.3 : root.glass === "sutil" || root.glass === "intenso" ? -0.12 : 0
    }
    Timer { id: reapply; interval: 400; onTriggered: { root.apply(); SystemStatus.gameConfig() } }
    Connections {
        target: Shortcuts
        function onSaved() { root.keyOverrides = Shortcuts.overrides; root.customKeys = Shortcuts.custom; root.save() }
    }
    FileView {
        path: root.path
        printErrors: false
        onLoaded: {
            let o = {}
            try { o = JSON.parse(text()); root.keys.forEach(k => { if (o[k] !== undefined) root[k] = o[k] }) }
            // dañado: se parte de las de fábrica, pero el archivo se conserva al lado para poder rescatarlo
            catch (e) { if (text().trim() !== "") Quickshell.execDetached(["cp", "-f", root.path, root.path + ".danado"]) }
            if (o.lightMode === undefined) ramProbe.running = true
            if (o.lessMotion === undefined) animProbe.running = true
            root._loaded = true
            root._idleFix()
            root.apply()
            root.writeLockClock()     // también en equipos que se actualizaron sin el archivo
            Shortcuts.load(root.keyOverrides, root.customKeys)
        }
        // sin preferencias guardadas (sesión en vivo, primer arranque) también se aplican las de fábrica:
        // si no, un Modo Juego interrumpido dejaba el desenfoque y las sombras apagados
        onLoadFailed: { root._loaded = true; root._idleFix(); root.apply(); ramProbe.running = true; animProbe.running = true }
    }
    Process {
        id: animProbe
        command: ["sh", "-c", "command -v gsettings >/dev/null && gsettings get org.gnome.desktop.interface enable-animations || echo true"]
        stdout: StdioCollector {
            onStreamFinished: { if (this.text.trim() === "false") root.lessMotion = true }
        }
    }
    // Primer arranque en un equipo con 4 GB de RAM o menos: Modo Ligero de entrada (sin desenfoque ni
    // sombras), con un aviso para quitarlo. Solo mira la RAM: el desenfoque se mantiene en máquinas
    // virtuales y sin GPU. Una vez guardado lightMode (sí o no) no se vuelve a decidir.
    Process {
        id: ramProbe
        command: ["awk", "/^MemTotal:/ { print $2 }", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const kb = parseInt(text) || 0
                if (kb <= 0) return
                const poca = kb <= 4.3 * 1024 * 1024
                root.set("lightMode", poca)
                if (poca) root._lightGb = Math.round(kb / 1048576)
            }
        }
    }
    // el aviso espera a que se cierre la bienvenida del primer arranque (la tapa entera): mientras
    // espera se mira cada 3 s si ya existe setup.json, y se deja de mirar al mostrarlo
    property int _lightGb: 0
    Timer { id: lightWait; interval: 3000; repeat: true; running: root._lightGb > 0; triggeredOnStart: true
            onTriggered: if (!setupDone.running) setupDone.running = true }
    Process {
        id: setupDone
        command: ["sh", "-c", 'test -f "${XDG_STATE_HOME:-$HOME/.local/state}/anura/setup.json"']
        onExited: code => {
            if (code !== 0 || root._lightGb <= 0) return
            Notifs.toast("Modo Ligero activado", "Este equipo tiene " + root._lightGb + " GB de RAM. Se desactivaron el blur y las sombras para mejorar el rendimiento",
                         "power-profile-power-saver-symbolic", { actions: [{ t: "Desactivar", a: () => root.set("lightMode", false) }] })
            root._lightGb = 0
        }
    }
}
