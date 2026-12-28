import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"
import "../../services/WinWords.js" as WinWords

// Menú Inicio / Lanzador (Figma Frame 8): buscador, píldoras de categoría,
// grilla de 6 columnas con las apps reales y pie con usuario, Ajustes y Apagar.
// Flechas mueven la selección, Enter abre, Tab cambia de categoría,
// «? texto» + Enter pregunta a Ribbit AI, «timer 10m pasta» pone un temporizador, Esc cierra.
// Las ventanas ya abiertas que coinciden salen primero: Enter va a ellas en vez de abrir otra.
OverlayWindow {
    id: win
    name: "launcher"
    scrim: true

    readonly property var categories: [
        { label: "Todas",    match: [] },
        { label: "Frecuentes", match: [], frequent: true },
        { label: "Grupos", match: [], groups: true },
        { label: "Juegos",   match: ["Game"] },
        { label: "Internet", match: ["Network", "WebBrowser", "Email", "Chat"] },
        { label: "Sistema",  match: ["System", "Settings", "Utility", "TerminalEmulator", "FileManager"] }
    ]
    property int category: 0

    // utilidades técnicas que vienen con otros paquetes y llenan la grilla (siguen instaladas),
    // el instalador repetido (queda «Instalar AnuraOS») y las que ocultó el usuario
    readonly property var clutter: ["lftp", "lstopo", "qv4l2", "qvidcap", "stoken-gui", "stoken-gui-small",
        "thunar-bulk-rename", "thunar-settings", "thunar-volman-settings", "xfce4-about", "qt6ct",
        "kvantummanager", "calamares", "vim", "avahi-discover", "bssh", "bvnc", "electron", "cmake-gui",
        "vkcube", "vkcubepp",
        "mpv", "cups"]   // demos de prueba de vulkan-tools (la ISO trae vulkaninfo para diagnosticar)
    readonly property var allApps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && !clutter.includes(e.id) && !Prefs.hiddenApps.includes(e.id))
        .slice().sort((a, b) => AppNames.label(a).localeCompare(AppNames.label(b), "es"))

    // «ca» encuentra «Calculadora», no «aplicación»: en descripciones y palabras clave cuenta el inicio de la palabra
    function wordHit(s, q) { const t = norm(s); return t.startsWith(q) || t.includes(" " + q) }
    // al buscar, los resultados van en lista (nombre, qué es y dónde está); sin texto, en grilla
    readonly property bool listView: query !== ""
    function kindOf(e) {
        const id = String(e.id || "")
        return !e.action ? "App" : id.startsWith("ventana:") ? "Ventana abierta" : id.startsWith("archivo:") ? (e.icon === "folder" ? "Carpeta" : "Archivo")
             : id.startsWith("tienda") ? "Tienda" : id === "web" || id === "url" ? "Web" : /^Personalizar/.test(e.where || "") ? "Ajuste" : id.startsWith("accion:") ? "Acción" : ""
    }
    // segunda línea: para qué sirve la app, o dónde está la función
    function detailOf(e) {
        if (!e.action) return [AppNames.own(e) ? e.name : "", e.comment || e.genericName].filter(x => x).join(" · ")
        if (String(e.id).startsWith("archivo:")) return e.id.slice(8).replace(/\/[^/]*$/, "").replace(Quickshell.env("HOME"), "Carpeta personal").replace(/\//g, " › ")
        return e.where || ""
    }
    function norm(s) { return (s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "") }

    readonly property string query: search.text.trim()
    readonly property bool askMode: Prefs.askWithQuestion && search.text.startsWith("?")
    // calculadora: «=2*(3+4)» o una cuenta sola («12/5»); Enter copia el resultado
    // conversión de unidades: «10 km a millas», «100 f en c», «2 gb a mb», «90 min a h»
    readonly property var units: ({
        mm: ["L", 0.001], cm: ["L", 0.01], m: ["L", 1], metro: ["L", 1], metros: ["L", 1], km: ["L", 1000],
        in: ["L", 0.0254], pulgada: ["L", 0.0254], pulgadas: ["L", 0.0254], ft: ["L", 0.3048], pie: ["L", 0.3048], pies: ["L", 0.3048],
        yd: ["L", 0.9144], mi: ["L", 1609.344], milla: ["L", 1609.344], millas: ["L", 1609.344],
        mg: ["M", 0.001], g: ["M", 1], gramos: ["M", 1], kg: ["M", 1000], kilos: ["M", 1000], t: ["M", 1e6], toneladas: ["M", 1e6],
        lb: ["M", 453.59237], libra: ["M", 453.59237], libras: ["M", 453.59237], oz: ["M", 28.349523], onzas: ["M", 28.349523],
        ml: ["V", 0.001], l: ["V", 1], litro: ["V", 1], litros: ["V", 1], gal: ["V", 3.785411784], galones: ["V", 3.785411784],
        b: ["D", 1], bytes: ["D", 1], kb: ["D", 1024], mb: ["D", 1048576], gb: ["D", 1073741824], tb: ["D", 1099511627776],
        s: ["T", 1], seg: ["T", 1], segundos: ["T", 1], min: ["T", 60], minutos: ["T", 60], h: ["T", 3600], horas: ["T", 3600],
        dia: ["T", 86400], dias: ["T", 86400], semana: ["T", 604800], semanas: ["T", 604800],
        kmh: ["S", 1 / 3.6], "km/h": ["S", 1 / 3.6], mph: ["S", 0.44704], "m/s": ["S", 1],
        c: ["C", 0], "°c": ["C", 0], celsius: ["C", 0], f: ["C", 1], "°f": ["C", 1], fahrenheit: ["C", 1], k: ["C", 2], kelvin: ["C", 2]
    })
    // «1.500» son mil quinientos y «1,5» uno y medio, igual que en las cuentas
    function num(t) { return parseFloat(t.replace(/^(-?[1-9]\d{0,2})((?:\.\d{3})+)(?=,|$)/, (m, a, b) => a + b.replace(/\./g, "")).replace(",", ".")) }
    function fmt(v) {
        // un resultado muy chico se leía «0»
        if (v !== 0 && Math.abs(v) < 0.001) return String(+v.toPrecision(4)).replace(".", ",")
        return (Math.round(v * 1e4) / 1e4).toLocaleString(Qt.locale("es_CL"), "f", 4).replace(/,?0+$/, "")
    }
    readonly property string conversion: {
        const m = norm(query).match(/^(-?[\d.,]+)\s*([a-z°\/]+)\s+(?:a|en|to|->)\s+([a-z°\/]+)$/)
        if (!m) return ""
        const a = units[m[2]], b = units[m[3]], n = num(m[1])
        if (!a || !b || a[0] !== b[0] || isNaN(n)) return ""
        let v
        if (a[0] === "C") {
            const c = a[1] === 0 ? n : a[1] === 1 ? (n - 32) * 5 / 9 : n - 273.15
            v = b[1] === 0 ? c : b[1] === 1 ? c * 9 / 5 + 32 : c + 273.15
        } else v = n * a[1] / b[1]
        const pretty = { c: "°C", celsius: "°C", "°c": "°C", f: "°F", fahrenheit: "°F", "°f": "°F", k: "K", kelvin: "K", kmh: "km/h" }
        return fmt(v) + " " + (pretty[m[3]] || m[3])
    }
    // porcentajes: «15% de 89900», «20 % of 50»
    readonly property string percent: {
        const m = norm(query).match(/^(-?[\d.,]+)\s*%\s*(?:de|of|del)\s*(-?[\d.,]+)$/)
        if (!m) return ""
        const p = num(m[1]), n = num(m[2])
        return isNaN(p) || isNaN(n) ? "" : fmt(p * n / 100)
    }
    readonly property string calc: {
        if (conversion) return conversion
        if (percent) return percent
        // «1.500 + 300»: el punto separa miles, igual que en el resultado
        let t = query.replace(/^=\s*/, "").replace(/(^|[^\d.,])([1-9]\d{0,2}(?:\.\d{3})+)(?![\d.])/g, (m, a, n) => a + n.replace(/\./g, "")).replace(/,/g, ".").replace(/[x×]/gi, "*").replace(/÷/g, "/").replace(/\^/g, "**")
        if (!t || !/^[\d\s.+\-*/%()]+$/.test(t) || !/\d/.test(t) || (!query.startsWith("=") && !/[+\-*/%^]/.test(t.slice(1)))) return ""
        try {
            const v = Function('"use strict"; return (' + t + ')')()
            if (typeof v !== "number" || !isFinite(v)) return ""
            return (Math.round(v * 1e10) / 1e10).toLocaleString(Qt.locale("es_CL"), "f", -128).replace(/(,\d*?)0+$/, "$1").replace(/,$/, "")
        } catch (e) { return "" }
    }
    function uses(e) { return Prefs.launches[e.id] || 0 }
    // ── Acciones del sistema: se buscan igual que las apps («apagar», «wifi», «fondo»…) ──
    function sh(c) { return () => Quickshell.execDetached(["sh", "-c", c]) }
    function offIn(min, label) {
        Notifs.run(["shutdown", "-h", "+" + min], ["El equipo se apaga en " + label, "Para cancelar, usa «Cancelar el apagado» en el menú Inicio", "system-shutdown-symbolic"],
                   ["No se pudo programar el apagado", "", "dialog-warning-symbolic"])
    }
    readonly property var actions: [
        { name: "Apagar", icon: "system-shutdown-symbolic", k: "apagar shutdown power", run: () => Overlays.open("session") },
        { name: "Reiniciar", icon: "system-reboot-symbolic", k: "reiniciar reboot restart", run: () => Overlays.open("session") },
        { name: "Suspender", icon: "media-playback-pause-symbolic", k: "suspender dormir sleep", run: () => StoreTask.suspend() },
        { name: "Bloquear pantalla", icon: "system-lock-screen-symbolic", k: "bloquear lock", run: sh("exec anura-bloquear") },
        { name: "Cerrar sesión", icon: "system-log-out-symbolic", k: "cerrar sesion salir logout", run: () => Overlays.open("session") },
        { name: "Wi-Fi y red", where: "Panel de red", icon: "network-wireless-symbolic", k: "wifi red internet conexion ethernet", run: () => Overlays.open("network") },
        { name: "Sonido", where: "Panel de sonido", icon: "audio-volume-high-symbolic", k: "sonido volumen audio parlante salida", run: () => Overlays.open("volume") },
        { name: "Fondo de pantalla", where: "Selector de fondos", icon: "preferences-desktop-wallpaper-symbolic", k: "fondo pantalla wallpaper", run: () => Overlays.open("wallpapers") },
        { name: "Bóveda", where: "Carpeta cifrada", icon: "folder-locked-symbolic", k: "boveda privado cifrado secreto vault contraseña carpeta", run: () => Overlays.open("boveda") },
        { name: "Conectar el celular", icon: "phone-symbolic", k: "celular telefono movil android iphone qr enviar fotos archivos texto musica volumen control remoto wifi", run: () => Overlays.open("companion") },
        { name: "Clips", icon: "media-record-symbolic", k: "clips repeticion grabaciones videos recortar cortar discord gameplay", run: () => Overlays.app("clips") },
        { name: "Personalizar", icon: "preferences-system-symbolic", k: "ajustes configuracion preferencias personalizar settings panel control", run: () => Overlays.app("personalizar", "resumen") },
        { name: "Atajos de teclado", where: "Hoja de atajos", icon: "input-keyboard-symbolic", k: "atajos teclado shortcuts", run: () => Overlays.open("keys") },
        { name: "Portapapeles", where: "Portapapeles", icon: "edit-paste-symbolic", k: "portapapeles copiado clipboard", run: () => Overlays.open("clipboard") },
        { name: "Captura de pantalla", where: "Captura", icon: "camera-photo-symbolic", k: "captura pantallazo screenshot recortes recorte snipping tool imprimir pantalla", run: () => Overlays.capture() },
        { name: "Captura en 5 segundos", icon: "camera-photo-symbolic", k: "captura pantallazo temporizador espera retraso", run: () => Quickshell.execDetached(["anura-screenshot", "espera", "5"]) },
        { name: "Grabar pantalla", where: "Captura", icon: "media-record-symbolic", k: "grabar video pantalla record", run: () => SystemStatus.toggleRecord() },
        { name: Theme.isDark ? "Cambiar a modo claro" : "Cambiar a modo oscuro", icon: Theme.isDark ? "weather-clear-symbolic" : "weather-clear-night-symbolic", k: "modo claro oscuro tema apariencia dark light", run: () => ThemeFade.toggle() },
        { name: "No molestar por 1 hora", icon: "notifications-disabled-symbolic", k: "no molestar hora silencio", run: () => Notifs.dndFor(60) },
        { name: "No molestar", where: "Centro de control", icon: "notifications-disabled-symbolic", k: "no molestar notificaciones silencio", run: () => Notifs.doNotDisturb = !Notifs.doNotDisturb },
        { name: "Traducir lo copiado", where: "Ribbit", icon: "preferences-desktop-locale-symbolic", k: "traducir traduccion traductor idioma ingles espanol translate",
          run: () => Quickshell.execDetached(["sh", "-c", 't=$(wl-paste -n -t text 2>/dev/null || wl-paste -n 2>/dev/null); qs -p "$1" ipc call ribbit translate "$t"', "tr", Quickshell.shellDir + "/shell.qml"]) },
        { name: "Vaciar papelera", where: "Papelera", icon: "user-trash-full-symbolic", k: "vaciar papelera basura trash", run: () => Notifs.emptyTrash() },
        { name: "Mouse y teclado", where: "Personalizar › Mouse y teclado", icon: "input-mouse-symbolic", k: "mouse raton puntero touchpad teclado velocidad repeticion distribucion", run: () => Overlays.app("personalizar", "raton") },
        { name: "Pantalla y escala", where: "Personalizar › Pantalla", icon: "video-display-symbolic", k: "pantalla escala tamano monitor brillo resolucion", run: () => Overlays.app("personalizar", "pantalla") },
        { name: "Notificaciones", where: "Personalizar › Notificaciones", icon: "preferences-system-notifications-symbolic", k: "notificaciones avisos silenciar app", run: () => Overlays.app("personalizar", "notificaciones") },
        { name: "Widgets del escritorio", where: "Personalizar › Widgets", icon: "view-grid-symbolic", k: "widgets reloj clima notas tareas pomodoro", run: () => Overlays.app("personalizar", "widgets") },
        { name: "Luz nocturna", where: "Centro de control", icon: "night-light-symbolic", k: "luz nocturna calida noche", run: () => SystemStatus.setNightLight(!SystemStatus.nightLight) },
        { name: "Siguiente fondo", icon: "media-skip-forward-symbolic", k: "siguiente otro fondo cambiar", run: () => Wallpaper.next() },
        { name: "Modo oscuro", where: "Personalizar › Fondo y colores", icon: "preferences-system-symbolic", k: "oscuro claro tema", run: () => Overlays.app("personalizar", "fondo") },
        { name: "Colores del fondo", where: "Personalizar › Fondo y colores", icon: "preferences-system-symbolic", k: "acento color fondo", run: () => Overlays.app("personalizar", "fondo") },
        { name: "Modo Ligero", where: "Personalizar › Estilos", icon: "preferences-system-symbolic", k: "ligero rendimiento blur sombras rapido", run: () => Overlays.app("personalizar", "estilos") },
        { name: "Blur de ventanas, islas y dock", where: "Personalizar › Estilos", icon: "preferences-system-symbolic", k: "desenfoque blur vidrio transparencia", run: () => Overlays.app("personalizar", "estilos") },
        { name: "Atenuar ventanas inactivas", where: "Personalizar › Ventanas", icon: "preferences-system-symbolic", k: "atenuar oscurecer inactivas", run: () => Overlays.app("personalizar", "ventanas") },
        { name: "Botones de ventana a la derecha", where: "Personalizar › Ventanas", icon: "preferences-system-symbolic", k: "botones cerrar minimizar derecha izquierda", run: () => Overlays.app("personalizar", "ventanas") },
        { name: "Ventanas en mosaico", where: "Personalizar › Ventanas", icon: "preferences-system-symbolic", k: "mosaico tiling acomodar cuadricula", run: () => Overlays.app("personalizar", "ventanas") },
        { name: "Esquinas redondeadas y separación", where: "Personalizar › Ventanas", icon: "preferences-system-symbolic", k: "redondeo esquinas bordes espacio", run: () => Overlays.app("personalizar", "ventanas") },
        { name: "Bloqueo automático y suspensión", where: "Personalizar › Bloqueo", icon: "preferences-system-symbolic", k: "bloqueo suspender apagar pantalla minutos inactividad", run: () => Overlays.app("personalizar", "bloqueo") },
        { name: "Hora en la barra", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "isla reloj ocultar barra", run: () => Overlays.app("personalizar", "barra") },
        { name: "Abrir el menú Inicio con la esquina", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "esquina activa hot corner", run: () => Overlays.app("personalizar", "barra") },
        { name: "Ocultar el dock", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "dock ocultar auto esconder", run: () => Overlays.app("personalizar", "barra") },
        { name: "Segundos en el reloj", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "segundos reloj", run: () => Overlays.app("personalizar", "barra") },
        { name: "Reloj de 12 horas", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "12 horas am pm reloj", run: () => Overlays.app("personalizar", "barra") },
        { name: "Aros de rendimiento", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "cpu temperatura aros rendimiento", run: () => Overlays.app("personalizar", "barra") },
        { name: "Porcentaje de batería", where: "Personalizar › Barra de tareas", icon: "preferences-system-symbolic", k: "bateria porcentaje", run: () => Overlays.app("personalizar", "barra") },
        { name: "Abrir el menú con la tecla Super", where: "Personalizar › Menú Inicio", icon: "preferences-system-symbolic", k: "super tecla menu inicio", run: () => Overlays.app("personalizar", "inicio") },
        { name: "Papelera en el escritorio", where: "Personalizar › Escritorio", icon: "preferences-system-symbolic", k: "papelera escritorio iconos", run: () => Overlays.app("personalizar", "escritorio") },
        { name: "Archivos en el escritorio", where: "Personalizar › Escritorio", icon: "preferences-system-symbolic", k: "archivos escritorio iconos", run: () => Overlays.app("personalizar", "escritorio") },
        { name: "Vaciar la papelera automáticamente", where: "Personalizar › Escritorio", icon: "preferences-system-symbolic", k: "papelera vaciar automatica", run: () => Overlays.app("personalizar", "escritorio") },
        { name: "Silencio nocturno", where: "Personalizar › Notificaciones", icon: "preferences-system-symbolic", k: "silencio noche notificaciones", run: () => Overlays.app("personalizar", "notificaciones") },
        { name: "Modo juego", where: "Personalizar › Modos", icon: "preferences-system-symbolic", k: "juego gaming rendimiento mangohud", run: () => Overlays.app("personalizar", "modos") },
        { name: "Modo avión", where: "Centro de control", icon: "airplane-mode-symbolic", k: "avion vuelo radios apagar wifi bluetooth airplane", run: () => SystemStatus.setAirplane(!SystemStatus.airplane) },
        { name: "Micrófono sin ruido", where: "Panel de sonido", icon: "audio-input-microphone-symbolic", k: "ruido microfono filtro eco llamadas discord noise", run: () => SystemStatus.setNoiseSuppress(!SystemStatus.noiseSuppress) },
        { name: "Escalado FSR y Proton en Wayland", where: "Personalizar › Modos", icon: "preferences-system-symbolic", k: "fsr escalado proton wine wayland juegos windows", run: () => Overlays.app("personalizar", "modos") },
        { name: "Rendimiento extremo", where: "Personalizar › Modos", icon: "preferences-system-symbolic", k: "mitigaciones spectre meltdown rendimiento extremo cpu", run: () => Overlays.app("personalizar", "modos") },
        { name: "Compatibilidad de juegos", where: "Personalizar › Juegos", icon: "applications-games-symbolic", k: "funciona juego compatible compatibilidad antitrampas anticheat protondb linux valorant fortnite roblox", run: () => Overlays.app("personalizar", "juegos") },
        { name: "Ajustes de juegos", where: "Personalizar › Juegos", icon: "applications-games-symbolic", k: "juegos steam proton protondb mangohud gamescope fps hdr fsr shaders no abre antitrampas anticheat", run: () => Overlays.app("personalizar", "juegos") },
        { name: "Resumen de partida", where: "Personalizar › Juegos", icon: "input-gaming-symbolic", k: "resumen partida fps tirones temperatura rendimiento juego ultimas", run: () => Overlays.app("personalizar", "juegos") },
        { name: "Servidor DNS", where: "Personalizar › Internet", icon: "preferences-system-symbolic", k: "dns cloudflare google quad9 adguard anuncios bloquear internet lento", run: () => Overlays.app("personalizar", "red") },
        { name: "Límite de carga de la batería", where: "Personalizar › Internet y batería", icon: "preferences-system-symbolic", k: "bateria carga limite 80 cuidar", run: () => Overlays.app("personalizar", "red") },
        { name: "Sonidos del sistema", where: "Personalizar › Sonidos", icon: "preferences-system-symbolic", k: "sonidos efectos silencio", run: () => Overlays.app("personalizar", "sonidos") },
        { name: "Velocidad del puntero", where: "Personalizar › Mouse y teclado", icon: "preferences-system-symbolic", k: "puntero mouse velocidad sensibilidad", run: () => Overlays.app("personalizar", "raton") },
        { name: "Desplazamiento natural", where: "Personalizar › Mouse y teclado", icon: "preferences-system-symbolic", k: "desplazamiento natural scroll rueda", run: () => Overlays.app("personalizar", "raton") },
        { name: "Tocar para hacer clic", where: "Personalizar › Mouse y teclado", icon: "preferences-system-symbolic", k: "touchpad tocar clic", run: () => Overlays.app("personalizar", "raton") },
        { name: "Distribución del teclado", where: "Personalizar › Mouse y teclado", icon: "preferences-system-symbolic", k: "teclado idioma distribucion layout", run: () => Overlays.app("personalizar", "raton") },
        { name: "Accesibilidad", where: "Personalizar › Accesibilidad", icon: "preferences-desktop-accessibility-symbolic", k: "lupa contraste letra grande ver mejor movimiento animaciones puntero", run: () => Overlays.app("personalizar", "acceso") },
        { name: "Tamaño de todo", where: "Personalizar › Pantalla", icon: "preferences-system-symbolic", k: "escala tamano zoom grande texto", run: () => Overlays.app("personalizar", "pantalla") },
        { name: "Luz nocturna automática", where: "Personalizar › Pantalla", icon: "preferences-system-symbolic", k: "luz nocturna automatica horario", run: () => Overlays.app("personalizar", "pantalla") },
        { name: "Cambiar atajos de teclado", where: "Personalizar › Atajos", icon: "preferences-system-symbolic", k: "atajos cambiar crear nuevo teclado shortcut", run: () => Overlays.app("personalizar", "atajos") },
        { name: "Nombre y perfil", where: "Personalizar › Perfil", icon: "preferences-system-symbolic", k: "nombre perfil usuario saludo", run: () => Overlays.app("personalizar", "perfil") },
        { name: "Información del sistema", where: "Personalizar › Acerca de", icon: "preferences-system-symbolic", k: "version sistema hardware acerca", run: () => Overlays.app("personalizar", "acerca") },
        { name: Desk.zen ? "Salir del Modo Zen" : "Modo Zen", where: "Super + Mayús + Z", icon: "view-fullscreen-symbolic", k: "zen concentracion foco sin distracciones ocultar barra dock", run: () => { Desk.zen = !Desk.zen } },
        { name: "Modo Consola", where: "Personalizar › Juegos", icon: "input-gaming-symbolic", k: "modo consola big picture steam tele tv sofa mando control bateria", run: () => Overlays.app("personalizar", "juegos") },
        { name: "Reiniciar el audio", where: "PipeWire", icon: "audio-volume-high-symbolic", k: "reiniciar audio sonido pipewire no suena arreglar", run: () => Notifs.run(["systemctl", "--user", "restart", "pipewire", "pipewire-pulse", "wireplumber"], ["Audio reiniciado", "", "audio-volume-high-symbolic"], ["No se pudo reiniciar el audio", "Cierra sesión y vuelve a entrar", "dialog-warning-symbolic"]) },
        { name: "Reiniciar el Wi-Fi", where: "NetworkManager", icon: "network-wireless-symbolic", k: "reiniciar wifi red internet arreglar conexion", run: () => SystemStatus.restartWifi() },
        { name: "Reiniciar el Bluetooth", where: "Bluetooth", icon: "bluetooth-active-symbolic", k: "reiniciar bluetooth audifonos mando arreglar conexion", run: () => SystemStatus.restartBluetooth() },
        { name: "Cerrar la ventana que no responde", where: "Ctrl + Alt + Retroceso", icon: "window-close-symbolic", k: "matar cerrar ventana congelada colgada no responde forzar kill", run: sh("anura-matar-juego") },
        { name: "Temporizador de 10 minutos", icon: "alarm-symbolic", k: "timer temporizador alarma cuenta regresiva cocina", run: () => Timers.add(600000, "") },
        { name: "Apagar en 30 minutos", icon: "system-shutdown-symbolic", k: "apagar programar temporizador 30 minutos dormir pelicula", run: () => offIn(30, "30 minutos") },
        { name: "Apagar en 1 hora", icon: "system-shutdown-symbolic", k: "apagar programar temporizador hora 60 dormir pelicula", run: () => offIn(60, "1 hora") },
        { name: "Cancelar el apagado", icon: "system-shutdown-symbolic", k: "cancelar apagado programado temporizador", run: () => Notifs.run(["sh", "-c", "[ -e /run/systemd/shutdown/scheduled ] && shutdown -c"], ["Apagado cancelado", "", "system-shutdown-symbolic"], ["No hay un apagado programado", "", "system-shutdown-symbolic"]) },
        { name: "Impresoras", where: "Ajustes de impresión", icon: "printer-symbolic", k: "impresora imprimir escaner cups printer", run: sh("system-config-printer") },
        { name: "Administrador de tareas", where: "Mission Center", icon: "utilities-system-monitor-symbolic", k: "tareas procesos memoria cpu monitor taskmgr task manager", run: sh("missioncenter") },
        { name: "Quitar programas", where: "Anura Store › Instaladas", icon: "user-trash-symbolic", k: "agregar quitar programas desinstalar eliminar aplicaciones caracteristicas uninstall", run: () => Overlays.app("store", "instaladas") },
        { name: "Buscar actualizaciones", where: "Anura Store › Actualizaciones", icon: "software-update-available-symbolic", k: "actualizar actualizaciones sistema windows update", run: () => Overlays.app("store", "actualizaciones") },
        { name: "Puntos de restauración", where: "Personalizar › Salud del sistema", icon: "document-revert-symbolic", k: "restaurar sistema punto restauracion volver atras anterior instantanea deshacer", run: () => Overlays.app("personalizar", "salud") },
        { name: "Salud del sistema", where: "Personalizar › Salud del sistema", icon: "dialog-information-symbolic", k: "solucionar problemas diagnostico reparar administrador dispositivos drivers controladores", run: () => Overlays.app("personalizar", "salud") }
    ].concat(activities.map(x => ({ name: "Actividad: " + x.nombre, where: x.apps.map(p => p.nombre).join(", "), icon: "view-app-grid-symbolic", k: "actividad abrir " + x.nombre + " " + norm(x.nombre),
        run: () => Notifs.run(["anura-actividad", "abrir", x.nombre], null, ["No se pudo abrir «" + x.nombre + "»", "Inténtalo de nuevo", "dialog-warning-symbolic"]) })))
     .map(a => Object.assign(a, { action: true, id: "accion:" + a.name }))
    // las Actividades de Personalizar › Escritorio: se leen al buscar, como mucho cada 30 s
    property var activities: []
    property double activitiesAt: 0
    Process {
        id: actList
        command: ["anura-actividad", "lista"]
        stdout: StdioCollector { onStreamFinished: { try { win.activities = JSON.parse(text).filter(x => x.apps.length > 0) } catch (e) { win.activities = [] } } }
    }

    // ── Archivos de la carpeta personal (find, al dejar de escribir) ──
    property var fileHits: []
    Timer { id: fileSearch; interval: 260; onTriggered: {
        win.findFiles()
        if (win.query.length > 2 && Date.now() - win.activitiesAt > 30000) { win.activitiesAt = Date.now(); actList.running = true }
    } }
    // de a una búsqueda: si se siguió escribiendo mientras corría, al terminar se repite con lo último
    function findFiles() {
        if (query.length < 3 || calc || askMode) { fileHits = []; return }
        if (finder.running) return
        finder.asked = query; finder.running = true
    }
    // «cancion» encuentra «canción», y los corchetes o asteriscos de un nombre se buscan tal cual
    function globOf(t) { return norm(t).replace(/[\[\]*?\\]/g, "\\$&").replace(/[aeioun]/g, c => ({ a: "[aáàäâã]", e: "[eéèëê]", i: "[iíìïî]", o: "[oóòöôõ]", u: "[uúùüû]", n: "[nñ]" })[c]) }
    onQueryChanged: fileSearch.restart()
    Process {
        id: finder
        property string asked: ""
        onExited: if (asked !== win.query) win.findFiles()
        command: ["sh", "-c", 'timeout 2 find "$HOME" -maxdepth 4 \\( -path "$HOME/.*" -prune \\) -o -iname "*$1*" -printf "%y\\t%p\\n" 2>/dev/null | head -n 6', "buscar", globOf(finder.asked)]
        stdout: StdioCollector {
            onStreamFinished: if (finder.asked === win.query) win.fileHits = text.split("\n").filter(x => x.indexOf("\t") > 0).map(l => {
                const dir = l[0] === "d", f = l.slice(l.indexOf("\t") + 1)
                const ext = (f.split(".").pop() || "").toLowerCase()
                const icon = dir ? "folder" : ["png", "jpg", "jpeg", "webp", "gif", "svg"].includes(ext) ? "image-x-generic"
                           : ["mp4", "mkv", "webm", "avi", "mov"].includes(ext) ? "video-x-generic"
                           : ["mp3", "ogg", "flac", "wav", "m4a"].includes(ext) ? "audio-x-generic"
                           : ext === "pdf" ? "application-pdf" : ["zip", "tar", "gz", "7z", "rar"].includes(ext) ? "package-x-generic"
                           : "text-x-generic"
                return { name: f.split("/").pop(), icon: icon, action: true, id: "archivo:" + f,
                         run: () => Quickshell.execDetached(["xdg-open", f]),
                         // Ctrl+Enter: abrir la carpeta que lo contiene, con el archivo marcado
                         reveal: () => Paths.reveal(f) }
            })
        }
    }

    // ── Ventanas abiertas ──
    function goTo(h) {
        const a = "address:0x" + h.address, ws = Hyprland.focusedWorkspace
        if (ws && h.workspace && h.workspace.name.indexOf("special:minimizadas") === 0)
            Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + ws.id + "', follow = false, window = '" + a + "' })")
        Overlays.front(a, h.address)
    }
    // { top, rest }: las terminales y Archivos van tras las apps si solo coincide el nombre de la app
    // (al escribir «terminal» casi siempre se quiere una nueva)
    function openWindows(q) {
        const top = [], rest = []
        if (q.length < 2) return { top: top, rest: rest }
        for (const h of Hyprland.toplevels.values) {
            if (!h.wayland || !h.workspace) continue
            const id = h.wayland.appId || "", e = DesktopEntries.heuristicLookup(id)
            const byTitle = norm(h.title).includes(q), byApp = norm(e ? AppNames.label(e) + " " + e.name : id).includes(q)
            if (!byTitle && !byApp) continue
            const many = byApp && !!e && (e.categories || []).some(c => c === "TerminalEmulator" || c === "FileManager")
            ;(many ? rest : top).push({ name: h.title || (e ? AppNames.label(e) : id), icon: e ? e.icon : "application-x-executable", action: true, id: "ventana:" + h.address,
                where: h.workspace.name.indexOf("special:") === 0 ? "el dock, minimizada" : "Escritorio " + h.workspace.name + " · Ir a la ventana", run: () => win.goTo(h) })
        }
        return { top: top.slice(0, 4), rest: rest.slice(0, 4) }
    }
    // ── Temporizadores ── «timer 10m pasta», «15m horno»; «timer» solo muestra los que están en marcha
    readonly property var timerHits: {
        const t = Timers.parse(query), out = []
        if (t) out.push({ name: "Temporizador de " + Timers.human(t.ms) + (t.label ? ": " + t.label : ""), icon: "alarm-symbolic", action: true, id: "timer",
                          run: () => { Timers.add(t.ms, t.label); Notifs.toast("Temporizador iniciado", (t.label ? t.label + " · " : "") + Timers.human(t.ms) + ", visible en la barra superior", "alarm-symbolic") } })
        if (/^(timer|temporizador)/.test(norm(query)))
            for (const x of Timers.list) out.push({ name: "Cancelar " + (x.label || "el temporizador de " + Timers.human(x.total)), icon: "window-close-symbolic", action: true, id: "timer:" + x.id, run: () => Timers.cancel(x.id) })
        return out
    }
    // catálogo curado de la Tienda: si lo buscado no está instalado, se ofrece instalarlo
    property var storeApps: []
    FileView {
        path: "/usr/lib/ribbit/tienda-curada.tsv"
        onLoaded: win.storeApps = text().split("\n").map(l => l.split("\t")).filter(p => (p[0] === "repo" || p[0] === "flatpak") && p[4])
                                        .map(p => ({ name: p[4], icon: Quickshell.iconPath(p[6], true) ? p[6] : "system-software-install-symbolic" }))
    }
    readonly property var results: {
        if (askMode || calc) return []
        if (query) {
            const q = norm(query)
            const apps = appResults
            // cada palabra cuenta por separado («panel de control», «agregar o quitar programas»)
            const qw = q.split(/\s+/).filter(w => w && !["de", "del", "la", "el", "los", "las", "o", "y", "un", "una", "en"].includes(w))
            const acts = actions.filter(a => {
                if (a.name === "Temporizador de 10 minutos" && timerHits.length) return false      // ya sale el del tiempo escrito
                if (norm(a.name).includes(q)) return true
                const kw = norm(a.k + " " + a.name).split(" ")
                return qw.length > 0 && qw.every(w => kw.some(x => x.startsWith(w)))
            })
            // nombres de Windows: «paint», «word», «mi pc»…
            const winIds = WinWords.ids(q), winStore = WinWords.store(q)
            const same = !winIds.length ? [] : allApps.filter(e => !apps.includes(e) && winIds.some(i => e.id.toLowerCase().includes(i))).slice(0, 3)
            // si no hay nada, al menos buscar en la web
            const web = q.length >= 2 ? [{ name: "Buscar «" + query + "» en la web", icon: "web-browser-symbolic", action: true, id: "web",
                                          run: () => Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(query)]) }] : []
            // atajos escritos: una dirección web, una carpeta (~/… o /…) o «> comando» para la terminal
            const raw = query.trim()
            const direct = []
            if (/^(https?:\/\/)?[\w-]+(\.[\w-]+)+(\/\S*)?$/i.test(raw) && !/\s/.test(raw))
                direct.push({ name: "Abrir " + raw, icon: "web-browser-symbolic", action: true, id: "url",
                              run: () => Quickshell.execDetached(["xdg-open", /^https?:/i.test(raw) ? raw : "https://" + raw]) })
            if (/^[~\/]/.test(raw))
                direct.push({ name: "Abrir la carpeta " + raw, icon: "folder-open-symbolic", action: true, id: "ruta",
                              run: () => Quickshell.execDetached(["sh", "-c", 'p="$1"; case "$p" in "~"*) p="$HOME${p#?}";; esac; [ -e "$p" ] && exec xdg-open "$p"; notify-send -a AnuraOS "No existe" "$1"', "ruta", raw]) })
            if (/^>\s*\S/.test(raw))
                return [{ name: "Ejecutar en la terminal: " + raw.replace(/^>\s*/, ""), icon: "utilities-terminal-symbolic", action: true, id: "cmd",
                          run: () => Quickshell.execDetached(["anura-tarea", "--titulo", "Comando", "--comando", "--", "sh", "-c", raw.replace(/^>\s*/, "")]) }]
            const w = openWindows(q)
            // una app que no está instalada: primero la Tienda y después la web
            const shop = q.length < 3 ? [] : storeApps.filter(a => (!apps.length && norm(a.name).startsWith(q)) || (!same.length && winStore.includes(a.name))).slice(0, 3)
                .map(a => ({ name: "Instalar " + a.name, where: "Anura Store", icon: a.icon, action: true, id: "tienda:" + a.name, run: () => Overlays.app("store", a.name) }))
            if (q.length >= 2 && !shop.length && !apps.length && !same.length && !direct.length && !timerHits.length)
                web.unshift({ name: "Buscar «" + query + "» en Anura Store", icon: "system-software-install-symbolic", action: true, id: "tienda",
                              run: () => Overlays.app("store", query.trim()) })
            // lo que coincide por nombre va antes que lo que solo lo menciona en su descripción
            const byName = e => norm(e.name).includes(q) || norm(AppNames.label(e)).includes(q), starts = a => wordHit(a.name, q)
            // «Impresoras» y «Administrador de tareas» son a la vez app y acción: sale una sola vez
            const twin = a => apps.concat(same).some(e => AppNames.label(e) === a.name)
            return timerHits.concat(direct, w.top, same, apps.filter(byName), w.rest, acts.filter(a => starts(a) && !twin(a)), apps.filter(e => !byName(e)), shop,
                                     fileHits.filter(starts), acts.filter(a => !starts(a) && !twin(a)), fileHits.filter(f => !starts(f)), web)
        }
        return appResults
    }
    // cuántas apps tiene cada categoría (se muestra en su píldora)
    // con texto escrito, cuenta solo las que coinciden con la búsqueda
    function catCount(c) {
        const q = norm(query)
        const hit = e => !q || norm(e.name).includes(q) || norm(AppNames.label(e)).includes(q) || wordHit(e.genericName, q) || wordHit(e.comment, q)
                         || (e.keywords || []).some(k => wordHit(k, q))
        const pool = (askMode || calc) ? allApps : allApps.filter(hit)
        if (c.frequent) return Math.min(24, pool.filter(e => uses(e) > 0).length)      // la lista muestra 24
        if (c.groups) return q ? pool.length : groups.length   // buscando, «Grupos» muestra la lista de resultados
        if (!c.match || !c.match.length) return pool.length
        return pool.filter(e => (e.categories || []).some(x => c.match.includes(x))).length
    }
    // vista «Grupos»: las apps en cajas por tipo, como un menú Inicio ordenado
    readonly property bool groupView: !!categories[category].groups && !query
    readonly property var groupDefs: [
        ["Internet", ["Network", "WebBrowser", "Email", "Chat"]],
        ["Juegos", ["Game"]],
        ["Multimedia", ["AudioVideo", "Audio", "Video", "Graphics", "Photography"]],
        ["Oficina", ["Office", "TextEditor", "Viewer"]],
        ["Desarrollo", ["Development"]],
        ["Sistema", ["System", "Settings", "TerminalEmulator", "FileManager", "Monitor"]]
    ]
    readonly property var groups: {
        const left = allApps.slice(), out = []
        for (const g of groupDefs) {
            const apps = left.filter(e => (e.categories || []).some(c => g[1].includes(c)))
            for (const a of apps) left.splice(left.indexOf(a), 1)
            if (apps.length) out.push({ t: g[0], apps: apps })
        }
        if (left.length) out.push({ t: "Otras", apps: left })
        return out
    }
    readonly property var appResults: {
        if (askMode || calc) return []
        if (groupView) return []
        if (categories[category].frequent && !query)
            return allApps.filter(e => uses(e) > 0).sort((a, b) => uses(b) - uses(a)).slice(0, 24)
        const cat = categories[category].match
        const q = norm(query)
        const scored = []
        for (const e of allApps) {
            if (cat.length && !(e.categories || []).some(c => cat.includes(c))) continue
            if (!q) { scored.push({ e: e, s: 0 }); continue }
            const n = norm(AppNames.label(e)), o = norm(e.name)      // el nombre original también vale
            const s = n.startsWith(q) || o.startsWith(q) ? 0 : n.includes(q) || o.includes(q) ? 1
                    : (wordHit(e.genericName, q) || wordHit(e.comment, q)
                       || (e.keywords || []).some(k => wordHit(k, q))) ? 2 : -1
            if (s >= 0) scored.push({ e: e, s: s })
        }
        // a igual coincidencia, primero las que más usas
        if (!q) return scored.map(x => x.e)          // ya vienen por nombre
        // el sort de QML no es estable: el desempate por nombre evita que el orden salga revuelto
        return scored.sort((a, b) => (a.s - b.s) || (uses(b.e) - uses(a.e)) || AppNames.label(a.e).localeCompare(AppNames.label(b.e), "es")).map(x => x.e)
    }

    readonly property string userName: Prefs.shownName

    onOpenChanged: if (open) { search.text = Overlays.typed; Overlays.typed = ""; category = 0; grid.currentIndex = 0; grid.positionViewAtBeginning(); search.forceActiveFocus() }
    onResultsChanged: { grid.currentIndex = 0; grid.positionViewAtBeginning() }

    function launch(e, src) {
        if (!e) return
        if (e.action) { Overlays.close(); e.run(); return }
        Prefs.countLaunch(e.id)
        AppProc.launch(e)
        Overlays.close()
    }
    // juegos que no son de Steam (los de Steam se abren por URL: la superposición iría sobre Steam, no el juego)
    function isGame(e) { return !!e && !e.action && (e.categories || []).includes("Game") && (e.command || [])[0] !== "steam" }
    // con MangoHud (FPS y temperaturas encima) o dentro de gamescope (escalado FSR y pantalla completa propia)
    function launchWith(e, wrap) {
        if (!e || !(e.command || []).length) return
        Prefs.countLaunch(e.id)
        Quickshell.execDetached(["sh", "-c", 'cd "$1" 2>/dev/null; shift; exec "$@"', "juego", e.workingDirectory || Quickshell.env("HOME")].concat(wrap, e.command))
        Overlays.close()
    }
    // sin terminal: el avance se ve en el ícono de la Tienda y avisa al terminar (services/StoreTask.qml)
    function uninstall(e) { if (e) { Overlays.close(); StoreTask.uninstall(e.id, e.name) } }
    function askRibbit() {
        Ribbit.draft = search.text.replace(/^\?\s*/, "")
        Overlays.open("ribbit-capsule")
    }
    function submit() {
        if (calc) {
            Quickshell.execDetached(["wl-copy", "--", calc.replace(/ .*$/, "").replace(/\./g, "").replace(",", ".")])
            Notifs.toast("Resultado copiado", query.replace(/^=\s*/, "") + " = " + calc, "accessories-calculator-symbolic")
            Overlays.close()
        } else askMode ? askRibbit() : launch(results[grid.currentIndex])
    }
    function openSettings() {
        Overlays.app("personalizar", "resumen")
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        // cristal ahumado como el resto del escritorio; algo más denso para la lista de apps
        tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
        borderColor: Theme.panelBorder
        veil: Prefs.blurIslands
        radius: Theme.radiusXl
        width: 860
        height: Math.min(660, win.height - win.topZone - win.bottomZone - Theme.space6 * 2)
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        // al cerrar solo se apaga la capa (OverlayWindow): dos fundidos a la vez se veían como un corte
        Behavior on opacity { NumberAnimation { duration: win.shown ? Motion.fast : 480; easing.type: win.shown ? Motion.fastEasing : Easing.InQuad } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
        // como la búsqueda de iOS 26: el panel sube desde el dock con un resorte
        property real rise: win.shown ? 0 : 48
        Behavior on rise { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
        transform: Translate { y: card.rise }

        readonly property int pad: Theme.space6

        // ── Buscador ──
        Rectangle {
            id: searchBox
            x: card.pad; y: card.pad
            width: card.width - card.pad * 2
            height: 46
            radius: Theme.radiusMd
            color: Theme.surfaceHigh
            border.width: 1
            border.color: search.activeFocus ? Qt.alpha(Theme.accentPurple, 0.55) : Theme.innerBorder
            IslandButton {
                id: clearX
                visible: search.text !== ""
                anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                width: 28; height: 28; padding: 7; label: "Borrar la búsqueda"
                onClicked: { search.text = ""; search.forceActiveFocus() }
                Icon { name: "close"; size: 14; color: Theme.textSecondary }
            }
            Icon { id: lupa; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 18; color: Theme.textSecondary }
            TextInput {
                id: search
                anchors { left: lupa.right; leftMargin: Theme.space3; right: parent.right; rightMargin: clearX.visible ? 44 : Theme.space4; verticalCenter: parent.verticalCenter }
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: Theme.bodySize + 2
                clip: true
                Accessible.name: "Buscar apps y ajustes"
                Accessible.description: AppNames.label(win.results[grid.currentIndex])
                Txt {
                    anchors.fill: parent
                    visible: search.text === ""
                    text: "Buscar apps, ajustes, calcular (=) o ? Ribbit…"
                    color: Theme.textSecondary
                    font.pixelSize: Theme.bodySize + 2
                }
                Keys.onReturnPressed: event => {
                    const r = win.results[grid.currentIndex]
                    if ((event.modifiers & Qt.ControlModifier) && r && r.reveal) { r.reveal(); Overlays.close() }
                    else win.submit()
                }
                Keys.onEnterPressed: win.submit()
                // en Grupos no hay una app elegida: ↓ pasa a los íconos y ahí se sigue con las flechas o Tab
                Keys.onDownPressed: win.groupView ? groupFlow.nextItemInFocusChain(true).forceActiveFocus() : grid.moveCurrentIndexDown()
                Keys.onUpPressed: grid.moveCurrentIndexUp()
                Keys.onRightPressed: event => { if (!win.listView && cursorPosition === text.length) grid.moveCurrentIndexRight(); else event.accepted = false }
                Keys.onLeftPressed: event => { if (!win.listView && cursorPosition === text.length && grid.currentIndex > 0) grid.moveCurrentIndexLeft(); else event.accepted = false }
                Keys.onTabPressed: win.category = (win.category + 1) % win.categories.length
                Keys.onBacktabPressed: win.category = (win.category + win.categories.length - 1) % win.categories.length
                // Esc con texto lo borra; vacío, cierra
                Keys.onEscapePressed: event => { if (text !== "") text = ""; else event.accepted = false }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_PageDown) { grid.currentIndex = Math.min(grid.count - 1, grid.currentIndex + (win.listView ? grid.rows : grid.rows * 6)); event.accepted = true }
                    else if (event.key === Qt.Key_PageUp) { grid.currentIndex = Math.max(0, grid.currentIndex - (win.listView ? grid.rows : grid.rows * 6)); event.accepted = true }
                    else if (event.key === Qt.Key_Home && event.modifiers & Qt.ControlModifier) { grid.currentIndex = 0; event.accepted = true }
                    else if (event.key === Qt.Key_End && event.modifiers & Qt.ControlModifier) { grid.currentIndex = grid.count - 1; event.accepted = true }
                }
            }
        }

        // ── Categorías ──
        // píldora morada única que se desliza hasta la categoría elegida
        Rectangle {
            readonly property Item target: pillRep.count > win.category ? pillRep.itemAt(win.category) : null
            visible: !!target
            x: pills.x + (target ? target.x : 0)
            y: pills.y
            width: target ? target.width : 0
            height: 32; radius: 16
            color: Theme.tonalContainer
            // indicador elástico: se pasa un poco y vuelve, como una gota que se acomoda
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: 0.5; epsilon: 0.1 } }
            Behavior on width { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: 0.55; epsilon: 0.1 } }
        }
        Row {
            id: pills
            x: card.pad
            anchors.top: searchBox.bottom
            anchors.topMargin: Theme.space4
            spacing: Theme.space2
            Repeater {
                id: pillRep
                model: win.categories
                Rectangle {
                    id: pill
                    required property var modelData
                    required property int index
                    readonly property bool active: win.category === index
                    readonly property int count: win.catCount(modelData)
                    width: lbl.implicitWidth + Theme.space4 * 2 + (count > 0 ? cnt.width + Theme.space2 : 0)
                    height: 32
                    radius: 16
                    color: active ? "transparent" : pillHover.hovered ? Theme.pressTint : Theme.hoverTint
                    border.width: active ? 0 : 1
                    border.color: Theme.innerBorder
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Txt {
                        id: cnt
                        visible: pill.count > 0
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right; anchors.rightMargin: Theme.space3
                        width: implicitWidth
                        text: pill.count
                        font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
                        color: pill.active ? Qt.alpha(Theme.inkOnTonal, 0.7) : Theme.textSecondary
                    }
                    Txt {
                        id: lbl
                        anchors.verticalCenter: parent.verticalCenter
                        x: Theme.space4
                        width: implicitWidth
                        text: pill.modelData.label
                        font.weight: Font.Medium
                        color: pill.active ? Theme.inkOnTonal : Theme.textPrimary
                    }
                    HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { win.category = pill.index; search.forceActiveFocus() } }
                    // Tab en el buscador ya recorre las categorías: aquí solo el nombre
                    Accessible.role: Accessible.PageTab; Accessible.name: pill.modelData.label
                    Accessible.checkable: true; Accessible.checked: pill.active
                    Accessible.onPressAction: win.category = pill.index
                }
            }
        }

        // ── Sin coincidencias: mensaje centrado bajo la tarjeta de búsqueda web ──
        Column {
            readonly property bool none: win.query.length >= 2 && win.results.length > 0 && win.results.every(r => r.id === "web" || r.id === "tienda")
            visible: none
            anchors.horizontalCenter: grid.horizontalCenter
            y: grid.y + grid.cellHeight * win.results.length + Theme.space6
            width: Math.min(grid.width, 420)
            spacing: Theme.space2
            Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "edit-find-symbolic"; size: 32; opacity: 0.6 }
            Txt {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: "No hay apps que coincidan con «" + win.query + "»"
                font.pixelSize: Theme.bodySize + 2; font.weight: Font.DemiBold
            }
            Txt {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                text: "Prueba con otra palabra. Usa = para calcular, > para ejecutar un comando o ? para consultar a Ribbit."
                color: Theme.textSecondary
            }
        }
        // ── Grupos: cajas de vidrio con las apps de cada tipo ──
        Flickable {
            id: groupsView
            visible: win.groupView
            x: card.pad
            anchors.top: pills.bottom; anchors.topMargin: Theme.space4
            anchors.bottom: footerSep.top; anchors.bottomMargin: Theme.space3
            width: card.width - card.pad * 2
            contentHeight: groupFlow.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Flow {
                id: groupFlow
                width: parent.width
                spacing: Theme.space3
                Repeater {
                    model: win.groupView ? win.groups : []
                    Rectangle {
                        id: box
                        required property var modelData
                        required property int index
                        property string hov: ""
                        // al entrar a Grupos las cajas se abren una tras otra (crecen desde 94 % y aparecen)
                        opacity: 0; scale: 0.94
                        SequentialAnimation {
                            running: true
                            PauseAnimation { duration: Math.min(box.index, 8) * 35 }
                            ParallelAnimation {
                                NumberAnimation { target: box; property: "opacity"; to: 1; duration: Motion.release; easing.type: Easing.OutCubic }
                                NumberAnimation { target: box; property: "scale"; to: 1; duration: Motion.ambient; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                            }
                        }
                        // cajas de un tercio, o de dos tercios si el grupo es grande
                        width: modelData.apps.length > 8 ? (groupFlow.width - Theme.space3) * 2 / 3 : (groupFlow.width - Theme.space3 * 2) / 3
                        height: boxCol.height + Theme.space3 * 2
                        radius: Theme.radiusMd
                        color: Theme.cardFill
                        border.width: 1; border.color: Theme.innerBorder
                        Column {
                            id: boxCol
                            x: Theme.space3; y: Theme.space3
                            width: box.width - Theme.space3 * 2
                            spacing: Theme.space2
                            Txt { width: parent.width; text: box.hov || (box.modelData.t + "  ·  " + box.modelData.apps.length); color: box.hov ? Theme.textPrimary : Theme.textSecondary; font.weight: Font.DemiBold; elide: Text.ElideRight }
                            Flow {
                                width: parent.width; spacing: Theme.space1
                                Repeater {
                                    model: box.modelData.apps
                                    Rectangle {
                                        id: gi
                                        required property var modelData
                                        width: 52; height: 52; radius: Theme.radiusSm
                                        color: giHover.hovered ? Theme.pressTint : "transparent"
                                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                                        Icon {
                                            id: giIcon
                                            anchors.centerIn: parent
                                            themeName: gi.modelData.icon || "application-x-executable"
                                            size: 40
                                            scale: giTap.pressed ? 0.9 : giHover.hovered ? 1.08 : 1
                                            Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                                        }
                                        HoverHandler { id: giHover; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { id: giTap; onTapped: win.launch(gi.modelData, giIcon) }
                                        KeyArea {
                                            id: giKey
                                            name: AppNames.label(gi.modelData)
                                            onActivated: win.launch(gi.modelData, giIcon)
                                            Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus()
                                            Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus()
                                            Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                                            Keys.onUpPressed: search.forceActiveFocus()
                                            onActiveFocusChanged: box.hov = activeFocus ? AppNames.label(gi.modelData) : ""
                                        }
                                        // al pasar el puntero, el título de la caja muestra el nombre de la app
                                        Connections { target: giHover; function onHoveredChanged() { box.hov = giHover.hovered ? AppNames.label(gi.modelData) : "" } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        // ── Grilla ──
        GridView {
            visible: !win.groupView
            id: grid
            x: card.pad
            anchors.top: pills.bottom
            anchors.topMargin: Theme.space4
            anchors.bottom: footerSep.top
            anchors.bottomMargin: Theme.space3
            width: card.width - card.pad * 2
            // el alto se reparte entre filas enteras: ninguna queda cortada abajo
            readonly property int rows: Math.max(1, win.listView ? Math.floor(height / 56) : Math.round(height / 136))
            cellWidth: win.listView ? width : Math.floor(width / 6)
            cellHeight: Math.floor(height / rows)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.results
            reuseItems: true
            // una sola píldora de selección que se desliza de un ícono al siguiente con las flechas
            highlightFollowsCurrentItem: false
            highlight: Rectangle {
                visible: grid.count > 0
                x: grid.currentItem ? grid.currentItem.x + Theme.space1 : 0
                y: grid.currentItem ? grid.currentItem.y + Theme.space1 : 0
                width: grid.cellWidth - Theme.space2; height: grid.cellHeight - Theme.space2
                radius: Theme.radiusMd
                color: Theme.isDark ? Theme.pressTint : Theme.tonalContainer
                border.width: 1; border.color: Theme.innerBorder
                Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.1 } }
                Behavior on y { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.1 } }
            }

            delegate: Item {
                id: cell
                required property var modelData
                // se desvanece al acercarse al borde de la grilla (sin cortes secos arriba ni abajo)
                readonly property real _top: y - grid.contentY
                readonly property real _fade: win.listView ? 20 : 48
                // entrada en cascada al abrir: cada ícono aparece y sube un poco después del anterior
                property real enter: 1
                Connections {
                    target: win
                    function onShownChanged() { if (win.shown) { cell.enter = 0; cascade.restart() } }
                }
                SequentialAnimation {
                    id: cascade
                    PauseAnimation { duration: Motion.shake + Math.min(cell.index, 17) * 18 }
                    NumberAnimation { target: cell; property: "enter"; to: 1; duration: Motion.ambient; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                }
                transform: Translate { y: (1 - cell.enter) * 18 }
                opacity: Math.min(cell.enter, Math.max(0, Math.min(1, (grid.height - _top - height * 0.35) / _fade, (_top + height * 0.65) / _fade)))
                required property int index
                readonly property bool sel: GridView.isCurrentItem
                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.space1
                    radius: Theme.radiusMd
                    // Frame 8: la celda activa es vidrio claro con borde especular
                    color: !cell.sel && cellHover.hovered ? Theme.hoverTint : "transparent"
                    border.width: !cell.sel && cellHover.hovered ? 1 : 0
                    border.color: Theme.innerBorder
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
                Icon {
                    id: appIcon
                    x: win.listView ? Theme.space4 + (36 - width) / 2 : (parent.width - width) / 2
                    // al pasar el mouse el ícono se eleva 3 px con resorte
                    property real lift: cellHover.hovered && !cellTap.pressed ? -3 : 0
                    Behavior on lift { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.05 } }
                    y: win.listView ? (cell.height - height) / 2 : 24 + lift
                    // los símbolos de una sola línea llenan más que un ícono de app: un poco más chicos
                    size: !win.listView ? (grid.cellHeight < 128 ? 44 : 52) : /-symbolic$/.test(cell.modelData.icon || "") ? 24 : 36
                    themeName: cell.modelData.icon || "application-x-executable"
                    property real s: cellTap.pressed ? 0.92 : cellHover.hovered ? 1.06 : 1
                    scale: s
                    Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
                }
                Txt {
                    visible: !win.listView
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: appIcon.bottom
                    anchors.topMargin: Theme.space3
                    width: parent.width - Theme.space3 * 2
                    horizontalAlignment: Text.AlignHCenter
                    text: AppNames.label(cell.modelData)
                    font.weight: Font.Medium
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                // fila de resultado: nombre, detalle y qué es
                Column {
                    visible: win.listView
                    anchors { left: parent.left; leftMargin: Theme.space4 + 36 + Theme.space4; right: kindT.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    Txt { width: parent.width; text: AppNames.label(cell.modelData); font.weight: Font.Medium; elide: Text.ElideRight }
                    Txt { width: parent.width; visible: text !== ""; text: win.listView ? win.detailOf(cell.modelData) : ""
                          color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                }
                Txt {
                    id: kindT
                    visible: win.listView
                    anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    width: implicitWidth
                    text: win.listView ? win.kindOf(cell.modelData) : ""
                    color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                }
                HoverHandler { id: cellHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: cellTap; onTapped: win.launch(cell.modelData, appIcon) }
                Accessible.role: Accessible.Button; Accessible.name: AppNames.label(cell.modelData)
                Accessible.selectable: true; Accessible.selected: cell.sel
                Accessible.onPressAction: win.launch(cell.modelData, appIcon)
                // clic derecho: abrir, fijar en el dock o desinstalar
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: ev => {
                        if (cell.modelData.action) return
                        const p = cell.mapToItem(card, ev.position.x, ev.position.y)
                        appMenu.entry = cell.modelData
                        appMenu.x = Math.min(p.x, card.width - appMenu.width - Theme.space3)
                        appMenu.y = Math.min(p.y, card.height - appMenu.height - Theme.space3)
                        appMenu.visible = true
                    }
                }
            }
        }

        ScrollThumb { flick: grid; anchors { right: parent.right; rightMargin: 8 } }
        ScrollThumb { flick: groupsView; anchors { right: parent.right; rightMargin: 8 } }

        // Sin resultados / modo Ribbit
        Column {
            anchors.centerIn: grid
            width: grid.width
            spacing: Theme.space3
            visible: win.results.length === 0 && !win.groupView
            // resultado de la calculadora, con la cuenta escrita encima
            Txt {
                visible: win.calc !== ""
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: win.query.replace(/^=\s*/, "").replace(/\s*[*x×]\s*(?=[\d(])/gi, " × ").replace(/\s*\/\s*(?=[\d(])/g, " ÷ ").replace(/(\d|\))\s*([+-])\s*/g, "$1 $2 ").trim()
                color: Theme.textSecondary
                font.pixelSize: 18; font.features: { "tnum": 1 }
                elide: Text.ElideLeft
            }
            Txt {
                visible: win.calc !== ""
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: "= " + win.calc
                font.pixelSize: 44; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                elide: Text.ElideRight
            }
            RibbitOrb { visible: win.calc === ""; anchors.horizontalCenter: parent.horizontalCenter; size: 64; state: win.askMode ? "escuchando" : "quieto" }
            Txt {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: win.calc ? "Presiona Enter para copiar el resultado"
                    : win.askMode ? "Presiona Enter para preguntar a Ribbit AI"
                    : win.categories[win.category].frequent && !win.query ? "Las apps que más uses aparecerán aquí"
                    : "Sin resultados para «" + win.query + "»"
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Txt {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                visible: !win.askMode && !win.calc && win.query !== ""
                text: "Escribe ? al inicio para consultar a Ribbit AI o busca la app en Anura Store"
                color: Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }
        }

        // menú de una app (clic derecho)
        Rectangle {
            id: appMenu
            property var entry: null
            property bool sure: false        // «Desinstalar…» pide un segundo toque
            onVisibleChanged: sure = false
            visible: false
            z: 50
            width: 250
            height: amc.implicitHeight + Theme.space2 * 2
            radius: Theme.radiusLg
            color: Theme.menuSmoke
            border.width: 1; border.color: Theme.borderSpecular
            Connections { target: win; function onOpenChanged() { appMenu.visible = false } }
            Column {
                id: amc
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                Repeater {
                    model: [
                        { t: "Abrir", i: "media-playback-start-symbolic", a: () => win.launch(appMenu.entry) },
                        { t: "Abrir con FPS (MangoHud)", i: "utilities-system-monitor-symbolic", a: () => win.launchWith(appMenu.entry, ["env", "MANGOHUD_CONFIG=read_cfg,no_display=0", "mangohud"]), game: true },
                        { t: "Abrir en gamescope", i: "input-gaming-symbolic", a: () => win.launchWith(appMenu.entry, ["gamescope", "-f", "-F", "fsr", "--", "anura-dgpu-run"]), game: true },
                        { t: appMenu.entry && Pins.has(appMenu.entry.id) ? "Quitar del dock" : "Fijar en el dock", i: "view-pin-symbolic", a: () => Pins.toggle(appMenu.entry.id) },
                        { t: "Ocultar del menú Inicio", i: "view-conceal-symbolic", a: () => { const e = appMenu.entry; Prefs.set("hiddenApps", Prefs.hiddenApps.concat([e.id])); Notifs.toast("Oculta del menú Inicio", e.name + " · puedes volver a mostrarla en Personalizar › Menú Inicio", "view-conceal-symbolic") } },
                        { t: "Desinstalar…", i: "user-trash-symbolic", a: () => win.uninstall(appMenu.entry), danger: true, ask: "¿Desinstalar? Confirmar" }
                    ].filter(m => !m.game || win.isGame(appMenu.entry))
                    Rectangle {
                        required property var modelData
                        width: amc.width; height: 38; radius: Theme.radiusMd
                        color: amh.hovered ? Theme.hoverTint : "transparent"
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Row {
                            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 16; color: modelData.danger ? Theme.error : Theme.textPrimary }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 190; text: modelData.ask && appMenu.sure ? modelData.ask : modelData.t; elide: Text.ElideRight; color: modelData.danger ? Theme.error : Theme.textPrimary }
                        }
                        HoverHandler { id: amh; cursorShape: Qt.PointingHandCursor }
                        // MouseArea y no TapHandler: el clic tiene que quedarse en el menú (con TapHandler
                        // lo tomaba el ícono de debajo y se abría esa app en vez de la opción elegida)
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (modelData.ask && !appMenu.sure) { appMenu.sure = true; return } appMenu.visible = false; modelData.a() } }
                    }
                }
            }
        }

        // ── Pie ──
        Rectangle {
            id: footerSep
            x: card.pad
            width: card.width - card.pad * 2
            height: 1
            anchors.bottom: footer.top
            anchors.bottomMargin: Theme.space4
            color: Theme.dividerColor
        }
        Item {
            id: footer
            x: card.pad
            width: card.width - card.pad * 2
            height: 40
            anchors.bottom: parent.bottom
            anchors.bottomMargin: card.pad

            UserFace { id: avatar; anchors.verticalCenter: parent.verticalCenter }
            Column {
                anchors { left: avatar.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                width: 200
                Txt { width: parent.width; text: win.userName; font.weight: Font.DemiBold }
                Txt { width: parent.width; text: win.allApps.length + (win.allApps.length === 1 ? " app instalada" : " apps instaladas"); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
            }

            // teclas que de verdad maneja el buscador
            Row {
                anchors.centerIn: parent; spacing: Theme.space3
                Repeater {
                    // cambian según lo que Enter va a hacer
                    model: [{ k: "Enter", t: win.calc ? "copiar" : win.askMode ? "preguntar" : "abrir" }]
                        .concat(win.results[grid.currentIndex]?.reveal ? [{ k: "Ctrl + Enter", t: "ver en su carpeta" }] : [{ k: "Tab", t: "categoría" }],
                                [{ k: "Esc", t: search.text ? "borrar" : "cerrar" }])
                    Row {
                        required property var modelData
                        spacing: Theme.space1
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: kt.implicitWidth + 12; height: 20; radius: 5
                            color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                            Txt { id: kt; anchors.centerIn: parent; text: modelData.k; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold } }
                        Txt { anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                    }
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                GlassButton { icon: "settings"; text: "Ajustes"; onClicked: win.openSettings() }
                GlassButton { icon: "power"; text: "Apagar"; onClicked: Overlays.open("session") }
            }
        }
    }
}
