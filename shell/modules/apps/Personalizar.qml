import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../services/RibbitActions.js" as RibbitActions
import "../../components"
import "../../services"
import "../../services/SoundShapes.js" as Shapes
import "../lock"
import "../popovers" as Pop

// Personalizar (Figma Frames 12 y 27): ventana con lateral de secciones.
// Estilos y Cristal, Fondo y colores, Acerca de y Presets siguen el diseño;
// el resto usa las mismas piezas (filas con interruptor, tarjetas de opción).
// Abrir: qs … ipc call app personalizar [sección]
AppWindow {
    id: win
    heading: "Personalizar"

    property string page: "estilos"
    // ancho de las páginas de una columna: todo el que haya, hasta donde una fila se lee de un vistazo
    function column(w) { return Math.min(w, 880) }
    // una página que no existe dejaba la ventana en blanco
    function show(p) { if (p) page = groups.some(g => g.p.includes(p)) ? p : "resumen"; open() }

    // ── Modos: variables de juegos, protecciones del procesador, DNS y batería ──
    // variables de los juegos en ~/.config/environment.d (las lee la sesión al entrar), como MangoHud
    function gameEnv(file, line) {
        Quickshell.execDetached(["sh", "-c", 'd="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"; mkdir -p "$d"; if [ -n "$2" ]; then printf "%s\\n" "$2" > "$d/$1"; else rm -f "$d/$1"; fi', "juegos", file, line])
    }
    // con uno de estos en marcha, cerrar la ventana no la libera: al liberarla se cortaba y nunca avisaba cómo terminó
    readonly property bool working: mitigRun.running || dnsRun.running || autoRun.running || batRun.running || gpuRun.running || actRun.running
                                    || saveProc.running || fixProc.running || respProc.running
    property bool mitigOff: false
    property string gpuMode: "none"   // hybrid | integrated | none (sin dos gráficas no se muestra)
    property bool gpuArmed: false
    property bool mitigArmed: false          // el primer toque solo avisa; el segundo apaga las protecciones
    property string dns: "auto"
    // un equipo de escritorio no tiene touchpad: sus ajustes no salen. Se mira al abrir la página, por si se conecta uno
    property bool touchpad: true
    Process { running: win.visible && win.page === "raton"; command: ["grep", "-qiE", "touchpad|trackpad|bcm5974|gxtp|synaptics", "/proc/bus/input/devices"]; onExited: code => win.touchpad = code === 0 }
    property bool sysReady: false            // hasta leerlos, los dos de arriba son un supuesto: no se pueden tocar
    Timer { id: mitigDisarm; interval: 6000; onTriggered: win.mitigArmed = false }
    Process {
        running: win.visible && (win.page === "modos" || win.page === "red" || win.page === "bloqueo")
        command: ["sh", "-c", "ribbit mitigaciones 2>/dev/null; ribbit dns 2>/dev/null; ribbit autologin 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.trim().split("\n")
            if (!mitigRun.running) win.mitigOff = l[0] === "off"     // con un cambio en marcha manda lo pedido
            if (!dnsRun.running) win.dns = l[1] || "auto"
            if (!autoRun.running) win.autoLogin = l[2] === "on"
            win.sysReady = true
        } }
    }
    Process {
        id: mitigRun
        property bool before: false
        onExited: code => code === 0
            ? Notifs.toast("Rendimiento extremo", win.mitigOff ? "El cambio se aplicará al reiniciar" : "Las protecciones se activarán al reiniciar", "system-reboot-symbolic")
            : (win.mitigOff = before, Notifs.toast("Rendimiento extremo", code === 126 ? "No se guardaron los cambios. Se requiere tu contraseña." : "No se pudo aplicar el cambio", "dialog-warning-symbolic"))
    }
    property bool autoLogin: false
    Process {
        id: autoRun
        property bool before: false
        onExited: code => { if (code !== 0) { win.autoLogin = before; Notifs.toast("Inicio de sesión automático", code === 126 ? "No se guardaron los cambios. Se requiere tu contraseña." : "No se pudo realizar el cambio", "dialog-warning-symbolic") } }
    }
    Process {
        id: dnsRun
        onExited: code => { if (code !== 0) { Notifs.toast("DNS", code === 126 ? "No se guardaron los cambios. Se requiere tu contraseña." : "No se pudo realizar el cambio", "dialog-warning-symbolic"); win.dns = before } }
        property string before: "auto"
    }
    Process {
        id: batRun
        property int before: 100     // si no se aplica, el botón vuelve a lo que había
        onExited: code => {
            if (code === 0) Notifs.toast("Batería", "Límite de carga: " + Prefs.chargeLimit + " %", "battery-good-charging-symbolic")
            else { Prefs.set("chargeLimit", before); Notifs.toast("Batería", code === 126 ? "No se guardaron los cambios. Se requiere tu contraseña." : "Este equipo no admite límite de carga", "dialog-warning-symbolic") }
        }
    }

    // ícono de cada sección en el menú lateral (simbólicos de WhiteSur)
    readonly property var sectionIcons: ({
        resumen: "user-home-symbolic", perfil: "avatar-default-symbolic", estilos: "preferences-desktop-appearance-symbolic",
        fondo: "preferences-desktop-wallpaper-symbolic", ventanas: "focus-windows-symbolic", bloqueo: "system-lock-screen-symbolic",
        barra: "panel-top-symbolic", inicio: "view-app-grid-symbolic", escritorio: "user-desktop-symbolic", widgets: "view-grid-symbolic",
        notificaciones: "preferences-system-notifications-symbolic", modos: "weather-clear-night-symbolic", sonidos: "audio-volume-high-symbolic",
        raton: "input-mouse-symbolic", atajos: "input-keyboard-symbolic", pantalla: "video-display-symbolic", juegos: "applications-games-symbolic", windows: "computer-symbolic", salud: "security-high-symbolic", arranque: "system-reboot-symbolic", acerca: "help-about-symbolic", presets: "emblem-favorite-symbolic"
    })
    // Menú lateral corto: lo que va junto comparte entrada y se elige con pestañas arriba de la página
    readonly property var groups: [
        { t: "Resumen", i: "resumen", p: ["resumen", "perfil"] },
        { t: "Apariencia", i: "fondo", p: ["fondo", "estilos", "ventanas", "presets"] },
        { t: "Barra e inicio", i: "barra", p: ["barra", "inicio", "ribbit"] },
        { t: "Escritorio", i: "escritorio", p: ["escritorio", "widgets"] },
        { t: "Bloqueo", i: "bloqueo", p: ["bloqueo"] },
        { t: "Notificaciones y sonido", i: "notificaciones", p: ["notificaciones", "sonidos"] },
        { t: "Pantalla", i: "pantalla", p: ["pantalla", "acceso"] },
        { t: "Mouse y teclado", i: "raton", p: ["raton", "atajos"] },
        { t: "Modos y juegos", i: "juegos", p: ["modos", "juegos"] },
        { t: "Desde Windows", i: "windows", p: ["windows"] },
        { t: "Sistema", i: "salud", p: ["salud", "red", "arranque", "acerca"] }
    ]
    readonly property var group: groups.find(g => g.p.includes(page)) ?? groups[0]
    readonly property var sections: [
        { id: "resumen", t: "Resumen" }, { id: "perfil", t: "Perfil" },
        { id: "fondo", t: "Fondo y colores" }, { id: "estilos", t: "Estilos" }, { id: "ventanas", t: "Ventanas" }, { id: "presets", t: "Presets" },
        { id: "barra", t: "Barra de tareas" }, { id: "inicio", t: "Menú Inicio" }, { id: "ribbit", t: "Ribbit" },
        { id: "escritorio", t: "Escritorio" }, { id: "widgets", t: "Widgets" }, { id: "bloqueo", t: "Bloqueo" },
        { id: "notificaciones", t: "Notificaciones" }, { id: "sonidos", t: "Sonidos" }, { id: "pantalla", t: "Pantalla" }, { id: "acceso", t: "Accesibilidad" },
        { id: "raton", t: "Mouse y teclado" }, { id: "atajos", t: "Atajos" }, { id: "modos", t: "Modos" }, { id: "juegos", t: "Juegos" },
        { id: "windows", t: "Desde Windows" }, { id: "salud", t: "Salud" }, { id: "red", t: SystemStatus.hasBattery ? "Internet y batería" : "Internet" }, { id: "arranque", t: "Arranque" }, { id: "acerca", t: "Acerca de" }
    ]

    // cambio de sección: la página vuelve arriba y entra suave (opacidad + 10 px; barato en llvmpipe)
    onPageChanged: {
        pageFlick.contentY = 0; pageIn.restart()
        // el control que tenía el foco se fue con la página: vuelve a la ventana, para que ↑ ↓ sigan andando
        if (focusInPage()) pageFlick.forceActiveFocus()
    }
    function focusInPage() {
        let f = pageFlick.Window.activeFocusItem
        while (f && f !== pages) f = f.parent
        return !!f
    }
    function stepFocus(down) {
        if (!focusInPage()) stepPage(down ? 1 : -1)
        else pageFlick.Window.activeFocusItem.nextItemInFocusChain(down)?.forceActiveFocus()
    }
    ParallelAnimation {
        id: pageIn
        NumberAnimation { target: pages; property: "opacity"; from: 0; to: 1; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
        NumberAnimation { target: pageShift; property: "y"; from: 6; to: 0; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
    }
    // ── Buscador: cada ajuste con las palabras con que se lo suele buscar; al elegirlo se abre su
    // página y se baja hasta él ──
    property string query: ""
    Connections { target: win; function onVisibleChanged() { if (!win.visible) win.query = "" } }
    readonly property var index: [
        ["Color de acento", "fondo", "color acento azul tema"], ["Modo oscuro", "fondo", "oscuro claro noche dia tema"], ["Fondo de pantalla", "fondo", "wallpaper imagen foto video animado"],
        ["Animación al desbloquear", "fondo", "onda fusion bloqueo"], ["Efecto agua en el bloqueo", "fondo", "brisa agua lago"],
        ["Transparencia", "estilos", "cristal vidrio sutil solido translucido"], ["Blur", "estilos", "desenfoque difuminado borroso cristal vidrio"], ["Modo Ligero", "estilos", "rendimiento lento ram gpu blur"], ["Distribución de widgets", "estilos", "widgets"],
        ["Nombre que se muestra en AnuraOS", "perfil", "usuario nombre foto avatar mostrar"], ["Uso principal del equipo", "perfil", "perfil de uso trabajo juegos estudio"],
        ["Redondeo de esquinas", "ventanas", "bordes redondas"], ["Botones de cerrar y minimizar", "ventanas", "derecha izquierda cerrar minimizar maximizar mac"], ["Ventanas sueltas o en mosaico", "ventanas", "tiling cuadricula"], ["Cerrar la terminal al terminar", "ventanas", "terminal comandos"],
        ["Reloj", "bloqueo", "hora letra tipografia fuente bloqueo"], ["Efecto profundidad", "bloqueo", "hora detras personaje anime fondo recorte"], ["Iniciar sesión automáticamente", "bloqueo", "contraseña autologin entrar sin clave encender"], ["Bloquear tras inactividad", "bloqueo", "suspender apagar pantalla tiempo contraseña"], ["Notificaciones en el bloqueo", "bloqueo", "avisos privacidad mensajes"],
        ["Hora en la barra", "barra", "reloj isla dinamica"], ["Abrir el menú Inicio con la esquina", "barra", "esquina activa hot corner lanzador"], ["Ocultar el dock siempre", "barra", "dock esconder"], ["Segundos en el reloj", "barra", "hora"], ["Reloj de 12 horas", "barra", "am pm hora 24"], ["Tamaño del dock", "barra", "grande chico iconos"], ["Porcentaje de batería", "barra", "bateria"], ["Aros de rendimiento", "barra", "cpu temperatura"],
        ["Abrir con la tecla Super", "inicio", "lanzador windows menu"], ["Preguntar a Ribbit con «?»", "inicio", "ia asistente"], ["Ribbit", "ribbit", "ia asistente microfono voz conversaciones historial baile musica dictado"],
        ["Ubicación de la papelera", "escritorio", "basura papelera en el escritorio dock ocultar"], ["Vaciar la papelera automáticamente", "escritorio", "borrar basura"], ["Actividades", "escritorio", "abrir apps juntas"],
        ["Widgets", "widgets", "reloj clima musica calendario notas bateria juegos foto"], ["Ciudad del clima", "widgets", "tiempo pronostico ubicacion lugar"], ["Conjuntos de widgets", "widgets", "mesas perfil guardar"], ["Diseño", "widgets", "tamaño letra fondo opacidad"],
        ["No molestar", "notificaciones", "silencio avisos"], ["Silencio nocturno", "notificaciones", "avisos"], ["Actualizaciones disponibles", "notificaciones", "avisar aviso actualizacion actualizar"], ["Posición de las notificaciones", "notificaciones", "posicion lugar esquina centro notificaciones", "Posición en pantalla"], ["Duración de las notificaciones", "notificaciones", "tiempo segundos notificaciones", "Duración en pantalla"], ["Tu celular", "notificaciones", "telefono android iphone kde connect"],
        ["Modos", "modos", "modo juego rendimiento ahorro bateria"], ["Juegos de Windows", "modos", "proton fsr mangohud fps steam"], ["Servidor DNS", "red", "internet anuncios adguard quad9 cloudflare privacidad lento paginas"], ["Límite de carga de la batería", "red", "bateria carga limite 80 cuidar pila"], ["Probar el teclado", "raton", "tecla no funciona falla teclas", "Escribe aquí para probar el teclado"], ["Probar el mouse", "raton", "boton no funciona clic falla rueda", "Prueba del mouse"],
        ["Sonidos", "sonidos", "audio volumen aviso temporizador captura usb papelera"], ["Velocidad del puntero", "raton", "mouse raton cursor sensibilidad"], ["Lupa", "acceso", "zoom agrandar acercar ver mejor accesibilidad"], ["Más contraste", "acceso", "ver mejor leer accesibilidad bordes texto", "Contraste"], ["Menos movimiento", "acceso", "animaciones quitar mareo accesibilidad"], ["Letra de las apps", "acceso", "texto grande fuente tamaño leer accesibilidad"], ["Tamaño del puntero", "raton", "cursor flecha grande chico ver mejor accesibilidad mouse raton"], ["Velocidad de la rueda", "raton", "scroll desplazamiento mouse raton"], ["Mouse para zurdos", "raton", "zurdo izquierda botones invertir clic mano", "Botón principal"], ["Pausar al escribir", "raton", "touchpad palma puntero salta solo"], ["Idioma del teclado", "raton", "distribucion ñ español latino ingles teclas"], ["Segunda tecla Windows", "raton", "super otra windows mala rota no funciona bloq mayus menu cambiar tecla"], ["Sin aceleración del mouse", "raton", "1:1 aceleracion precision puntero gamer raw input"], ["Controles", "juegos", "control joystick gamepad xbox dualsense playstation bateria"], ["Modo Consola", "juegos", "big picture steam tele tv sofa mando"], ["Desplazamiento natural", "raton", "touchpad rueda desplazamiento scroll dedos"], ["Invertir la rueda del mouse", "raton", "scroll desplazamiento natural"], ["Repetición de teclas", "raton", "teclado"],
        ["Atajos de teclado", "atajos", "teclas combinaciones"], ["Según el sol", "modos", "amanecer atardecer automatico oscuro luz nocturna horario"], ["Nuevo atajo", "atajos", "teclas"], ["Pantalla", "pantalla", "escala tamaño brillo resolucion"], ["Luz nocturna", "pantalla", "calida noche"], ["Varios monitores", "pantalla", "monitores hz resolucion segunda pantalla"],
        ["Juegos", "juegos", "steam proton gamescope"], ["Compatibilidad de juegos", "juegos", "compatible compatibilidad antitrampas protondb valorant fortnite roblox"], ["Salud del sistema", "salud", "errores diagnostico"], ["Reparar", "salud", "limpiar espacio arranque restaurar"], ["Transferir AnuraOS a otro equipo", "salud", "respaldo exportar backup"],
        ["Desde Windows", "windows", "traer importar copiar archivos carpetas documentos fotos favoritos marcadores chrome edge migrar"],
        ["Menú de arranque", "arranque", "grub inicio encender fondo color espera segundos windows"], ["Terminal de texto", "arranque", "tty consola colores letra fuente"],
        ["Acerca de", "acerca", "version cpu ram gráfica"], ["Presets", "presets", "comunidad compartir"]
    ]
    function plain(t) { return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    readonly property var found: {
        const q = plain(query.trim())
        if (!q) return []
        const words = q.split(/\s+/), score = e => { const t = plain(e[0]); return t.startsWith(q) ? 0 : t.includes(q) ? 1 : 2 }
        return index.filter(e => { const all = plain(e[0] + " " + e[2] + " " + (sections.find(s => s.id === e[1])?.t ?? "")); return words.every(w => all.includes(w)) })
                    .sort((a, b) => score(a) - score(b)).slice(0, 12)
    }
    function jump(e) {
        page = e[1]; query = ""
        jumpTo.title = e[3] ?? e[0]; jumpTo.restart()      // e[3]: cómo se llama en la página, si es distinto
    }
    // espera a que la página nueva tome su alto y baja hasta el ajuste
    Timer {
        id: jumpTo
        property string title: ""
        interval: 120
        onTriggered: {
            const find = it => {
                if (!it.visible) return null
                if (it.title === title || it.text === title) return it
                for (const c of it.children) { const r = find(c); if (r) return r }
                return null
            }
            const it = find(pages)
            if (it) pageFlick.contentY = Math.max(0, Math.min(pageFlick.contentHeight - pageFlick.height, it.mapToItem(pageFlick.contentItem, 0, 0).y - 40))
        }
    }
    // ↑ ↓ en la ventana: sección anterior o siguiente
    function stepPage(d) {
        const ids = sections.filter(x => x.id).map(x => x.id)
        const i = ids.indexOf(page)
        page = ids[Math.max(0, Math.min(ids.length - 1, i + d))]
    }

    sidebar: [Rectangle {
        id: finder
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: Theme.hitSize; radius: Theme.radiusControl; color: Theme.surfaceHigh
        border.width: findIn.activeFocus ? 2 : 1; border.color: findIn.activeFocus ? Theme.accent : Theme.border
        Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: "system-search-symbolic"; size: 14; color: Theme.textSecondary }
        TextInput {
            id: findIn
            anchors { left: parent.left; leftMargin: Theme.space3 + 14 + Theme.space2; right: findX.left; verticalCenter: parent.verticalCenter }
            clip: true; maximumLength: 40; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
            onTextEdited: win.query = text
            onAccepted: if (win.found.length) win.jump(win.found[0])
            Keys.onEscapePressed: e => { if (win.query !== "") win.query = ""; else e.accepted = false }
            Connections { target: win; function onQueryChanged() { if (findIn.text !== win.query) findIn.text = win.query } }
            activeFocusOnTab: true; Accessible.name: "Buscar un ajuste"
            Txt { anchors.fill: parent; visible: findIn.text === ""; text: "Buscar"; color: Theme.textSecondary }
        }
        Item { id: findX; anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } width: 28; height: 28; visible: win.query !== ""
               Icon { anchors.centerIn: parent; name: "close"; size: 11 }
               MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: win.query = "" }
               KeyArea { name: "Borrar la búsqueda"; radius: 14; onActivated: win.query = "" } }
    }, Flickable {
        id: sideFlick
        // cuando el menú no cabe, se reserva una franja abajo para «Más opciones»:
        // el botón nunca tapa una sección
        readonly property bool overflows: win.query === "" && sideCol.height + 40 > parent.height - 42
        anchors { fill: parent; topMargin: Theme.hitSize + Theme.space2; bottomMargin: overflows ? 34 : 0 }
        contentHeight: win.query !== "" ? findCol.height + 40 : sideCol.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
      Item {
        width: parent.width
        height: sideCol.height + 40
      // resaltado único que se desliza hasta la sección elegida
      Rectangle {
        id: navSlider
        property Item target: null
        // la sección elegida siempre queda a la vista, por encima del botón «Más opciones»
        onTargetChanged: if (target) Qt.callLater(() => {
            const bottom = target.y + target.height + 48
            if (bottom > sideFlick.contentY + sideFlick.height)
                sideFlick.contentY = Math.min(sideFlick.contentHeight - sideFlick.height, bottom - sideFlick.height)
        })
        width: parent.width; height: Theme.hitSize
        y: target ? target.y : 0
        visible: target !== null && win.query === ""
        radius: Theme.radiusControl
        color: Theme.tonalContainer
        property bool settled: false
        Behavior on y { enabled: navSlider.settled && !Motion.reduced; NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Timer { id: navSettle; interval: 220; onTriggered: navSlider.settled = true }
        Connections {
            target: win
            function onVisibleChanged() { navSlider.settled = false; if (win.visible) navSettle.restart() }
        }
      }
      Column {
        id: findCol
        visible: win.query !== ""
        width: parent.width; spacing: 2
        Repeater {
            model: win.found
            Rectangle {
                id: fr
                required property var modelData
                required property int index
                width: parent.width; height: 46; radius: Theme.radiusMd
                color: frM.containsMouse || index === 0 ? Theme.hoverTint : "transparent"
                Column {
                    x: Theme.space3; width: parent.width - x * 2; anchors.verticalCenter: parent.verticalCenter
                    Txt { width: parent.width; text: fr.modelData[0]; elide: Text.ElideRight }
                    Txt { width: parent.width; text: win.sections.find(s => s.id === fr.modelData[1])?.t ?? ""; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                }
                MouseArea { id: frM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.jump(fr.modelData) }
                KeyArea { gap: 0; name: fr.modelData[0]; onActivated: win.jump(fr.modelData) }
            }
        }
        Txt { visible: win.found.length === 0; width: parent.width; topPadding: Theme.space3; horizontalAlignment: Text.AlignHCenter; text: "Sin resultados"; color: Theme.textSecondary }
      }
      Column {
        id: sideCol
        visible: win.query === ""
        width: parent.width
        spacing: 2
        Repeater {
            model: win.groups
            Item {
                required property var modelData
                width: parent.width; height: Theme.hitSize
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusControl
                    readonly property bool on: win.group.t === modelData.t
                    color: on ? "transparent" : ma.containsMouse ? Theme.hoverTint : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                    onOnChanged: if (on) navSlider.target = parent
                    Component.onCompleted: if (on) navSlider.target = parent
                    Icon { id: navIcon; anchors.verticalCenter: parent.verticalCenter; x: Theme.space3; size: 16; themeName: win.sectionIcons[modelData.i] ?? ""
                           color: parent.on ? Theme.inkOnTonal : Theme.textSecondary }
                    Txt { anchors.verticalCenter: parent.verticalCenter; x: navIcon.x + 16 + Theme.space2 + 2; width: parent.width - x - Theme.space3; elide: Text.ElideRight; text: modelData.t ?? ""; color: parent.on ? Theme.inkOnTonal : Theme.textPrimary; font.weight: parent.on ? Font.DemiBold : Font.Normal }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!parent.on) win.page = modelData.p[0] }
                    KeyArea { gap: 0; name: modelData.t; role: Accessible.PageTab; checked: parent.on; radius: height / 2; onActivated: if (!parent.on) win.page = modelData.p[0] }
                }
            }
        }
      }
      }
    },
    // aviso de que el menú sigue más abajo: botón con flecha que baja hasta el final
    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
        width: moreRow.implicitWidth + 20; height: 26; radius: 13
        color: Theme.menuSmoke; border.width: 1; border.color: Theme.innerBorder
        opacity: sideFlick.overflows && sideFlick.contentY < sideFlick.contentHeight - sideFlick.height - 20 ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        Row { id: moreRow; anchors.centerIn: parent; spacing: 4
            Txt { anchors.verticalCenter: parent.verticalCenter; text: "Más opciones"; font.pixelSize: Theme.labelSize }
            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "go-down-symbolic"; size: 12 } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: sideFlick.contentY = sideFlick.contentHeight - sideFlick.height }
    }]

    // ── piezas ──
    component SectionTitle: Column {
        property string title
        property string sub
        spacing: 4
        width: parent.width
        Txt { width: parent.width; text: parent.title; font.pixelSize: 30; font.weight: Font.Bold }
        Txt { width: Math.min(parent.width, 880); text: parent.sub; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 3 }
    }
    component Label: Txt { width: parent.width; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold; topPadding: Theme.space2 }
    component ToggleRow: Rectangle {
        id: tr
        property string title
        property string sub
        property bool checked
        property string icon: ""          // ícono opcional a la izquierda, en una pastilla que toma el acento al encender
        signal toggled(bool on)
        width: parent.width; height: sub ? Math.max(56, trText.height + 22) : 48      // la explicación se lee entera
        radius: Theme.radiusMd
        color: Theme.cardFill
        Rectangle {
            id: trIcon
            visible: tr.icon !== ""
            anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            width: visible ? 32 : 0; height: 32; radius: 10
            color: tr.checked ? Theme.tonalContainer : Theme.hoverTint
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Icon { anchors.centerIn: parent; themeName: tr.icon; size: 16 }
        }
        Column {
            id: trText
            anchors { left: trIcon.right; leftMargin: tr.icon !== "" ? Theme.space3 : Theme.space4 - Theme.space3; right: sw.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: tr.title; font.weight: Font.DemiBold }
            Txt { visible: tr.sub !== ""; width: parent.width; text: tr.sub; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 3 }
        }
        Switch { id: sw; label: tr.title; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } checked: tr.checked; onToggled: on => tr.toggled(on) }
    }
    // una opción que se elige viéndola: la muestra arriba y su nombre debajo
    component PickTile: Rectangle {
        id: pt
        property bool on
        property string title
        property string sub: ""
        readonly property bool hovered: ptA.containsMouse
        default property alias content: ptBox.data
        signal picked()
        height: 112; radius: Theme.radiusMd
        color: on ? Theme.tonalContainer : ptA.containsMouse ? Qt.tint(Theme.cardFill, Qt.alpha(Theme.textPrimary, 0.08)) : Theme.cardFill
        border.width: 1; border.color: on ? Qt.alpha(Theme.accentPurple, 0.55) : Theme.innerBorder
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Item { id: ptBox; anchors { left: parent.left; right: parent.right; top: parent.top; bottom: ptT.top } }
        Column {
            id: ptT
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
            spacing: 2
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: pt.title; font.weight: pt.on ? Font.DemiBold : Font.Medium }
            Txt { visible: pt.sub !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; text: pt.sub; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        }
        MouseArea { id: ptA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pt.picked() }
        KeyArea { name: pt.title; role: Accessible.RadioButton; checked: pt.on; onActivated: pt.picked() }
    }
    component PointerSizes: Row {
        id: ps
        width: parent.width; spacing: Theme.space3
        Repeater {
            model: [[24, "Normal"], [36, "Grande"], [48, "Muy grande"]]
            PickTile {
                required property var modelData
                width: (ps.width - ps.spacing * 2) / 3
                title: modelData[1]; on: Prefs.cursorSize === modelData[0]; onPicked: Prefs.set("cursorSize", modelData[0])
                PointerArt { anchors { centerIn: parent; verticalCenterOffset: 4 } size: modelData[0] }
            }
        }
    }
    // un modo entero: qué hace y si está puesto, en una tarjeta que se toca
    component ModeCard: Rectangle {
        id: mc
        property string icon
        property string title
        property string sub
        property bool on
        signal toggled(bool on)
        height: 148; radius: Theme.radiusMd
        color: on ? Theme.tonalContainer : Theme.cardFill
        border.width: 1; border.color: on ? Qt.alpha(Theme.accentPurple, 0.55) : Theme.innerBorder
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Rectangle {
            x: Theme.space4; y: Theme.space4; width: 40; height: 40; radius: 13
            color: mc.on ? Theme.accentSolid : Qt.alpha(Theme.textPrimary, 0.08)
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Icon { anchors.centerIn: parent; themeName: mc.icon; size: 20; tinted: true; color: mc.on ? "white" : Theme.textPrimary }
        }
        Switch { anchors { right: parent.right; rightMargin: Theme.space4; top: parent.top; topMargin: Theme.space4 + 8 } label: mc.title; checked: mc.on; onToggled: on => mc.toggled(on) }
        Column {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space4 }
            spacing: 2
            Txt { width: parent.width; text: mc.title; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 1; elide: Text.ElideRight }
            Txt { width: parent.width; text: mc.sub; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
        }
    }
    component SliderRow: Rectangle {
        id: sr
        property string title
        property real value
        property real from: 0
        property real to: 1
        property string suffix: ""
        property string shown: ""          // texto propio para el valor (si no, el número)
        property string minLabel: ""       // rótulos opcionales en los extremos de la barra
        property string maxLabel: ""
        signal moved(real v)
        width: parent.width; height: 48
        radius: Theme.radiusMd
        color: Theme.cardFill
        // todo en una línea: nombre, barra y valor (los rótulos de los extremos van junto a la barra)
        Txt { id: srT; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.36; text: sr.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
        Txt { id: srV; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } width: sr.minLabel !== "" && sr.shown === "" ? 0 : 92
              visible: width > 0; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: sr.shown !== "" ? sr.shown : Math.round(sr.value) + sr.suffix; color: Theme.textSecondary; font.features: { "tnum": 1 } }
        Txt { id: srMin; anchors { left: srT.right; verticalCenter: parent.verticalCenter } width: visible ? 46 : 0; visible: sr.minLabel !== ""; text: sr.minLabel; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        Txt { id: srMax; anchors { right: srV.left; verticalCenter: parent.verticalCenter } width: visible ? 50 : 0; visible: sr.maxLabel !== ""; horizontalAlignment: Text.AlignRight; text: sr.maxLabel; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        QSlider { label: sr.title; anchors { left: srMin.right; right: srMax.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                  value: (sr.value - sr.from) / (sr.to - sr.from); onMoved: v => sr.moved(sr.from + v * (sr.to - sr.from)) }
    }
    component Option: Rectangle {
        id: op
        property bool on
        property string title
        property string sub
        default property alias art: pv.data
        signal picked()
        radius: Theme.radiusMd
        color: Theme.surfaceHigh
        border.width: on ? 2 : 1
        border.color: on ? Theme.accentPurple : Theme.innerBorder
        ClippingRectangle { id: pv; x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4; height: parent.height - 72; radius: Theme.radiusXs + 2; color: Theme.sunken(0.22) }
        Txt { x: Theme.space3; y: parent.height - 58; width: parent.width - x * 2; text: op.title; font.weight: Font.DemiBold }
        Txt { x: Theme.space3; y: parent.height - 40; width: parent.width - x * 2; text: op.sub; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
        Rectangle {
            visible: op.on; x: parent.width - 26; y: 8; width: 18; height: 18; radius: 9; color: Theme.accentPurple
            Icon { anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 10; color: "white" }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: op.picked() }
        KeyArea { gap: 0; name: op.title; role: Accessible.RadioButton; checked: op.on; onActivated: op.picked() }
    }
    component Bar: Rectangle { radius: 4; color: Qt.alpha(Theme.glassBase, 0.6); border.width: 1; border.color: Qt.alpha("white", 0.35) }

    Rectangle {
        id: tabPill
        readonly property Item target: { win.page; tabs.width; for (const c of tabs.children) if (c.on === true) return c; return null }
        visible: tabs.visible && target !== null
        x: tabs.x + (target?.x ?? 0); y: tabs.y; z: 1
        width: target?.width ?? 0; height: 32; radius: 16; color: Theme.tonalContainer
        // solo viaja entre pestañas del mismo grupo; al cambiar de grupo aparece en su lugar
        property bool settled: false
        Connections { target: win; function onGroupChanged() { tabPill.settled = false; tabSettle.restart() } }
        Timer { id: tabSettle; interval: Motion.release; running: true; onTriggered: tabPill.settled = true }
        Behavior on x { enabled: tabPill.settled && !Prefs.calm; SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.25 } }
        Behavior on width { enabled: tabPill.settled && !Prefs.calm; SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.25 } }
    }
    Row {
        id: tabs
        z: 2
        x: Theme.space6 + Theme.space2; y: Theme.space3
        visible: win.group.p.length > 1
        spacing: Theme.space2
        Repeater {
            model: win.group.p
            Rectangle {
                id: tab
                required property string modelData
                readonly property bool on: win.page === modelData
                width: tabT.implicitWidth + Theme.space4 * 2; height: 32; radius: 16
                color: on ? "transparent" : tabM.containsMouse ? Theme.pressTint : Theme.hoverTint
                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                Txt { id: tabT; anchors.centerIn: parent; width: implicitWidth; text: win.sections.find(s => s.id === tab.modelData)?.t ?? ""
                      color: tab.on ? Theme.inkOnTonal : Theme.textPrimary; font.weight: tab.on ? Font.DemiBold : Font.Normal }
                MouseArea { id: tabM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.page = tab.modelData }
                KeyArea { name: tabT.text; role: Accessible.PageTab; checked: tab.on; onActivated: win.page = tab.modelData }
            }
        }
    }

    // dónde vas en la página: aparece solo si hay más de lo que cabe, y se puede arrastrar
    ScrollThumb { flick: pageFlick; anchors { right: parent.right; rightMargin: Theme.space2 } }
    Flickable {
        id: pageFlick
        anchors.fill: parent
        anchors.margins: Theme.space6 + Theme.space2
        anchors.topMargin: tabs.visible ? tabs.y + tabs.height + Theme.space4 : Theme.space6 + Theme.space2
        contentHeight: pages.height
        focus: true
        // con el foco en un control, ↑ ↓ van al control de al lado; si no, a la sección anterior o siguiente
        Keys.onUpPressed: win.stepFocus(false)
        Keys.onDownPressed: win.stepFocus(true)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Item {
            id: pages
            width: parent.width
            height: Math.max(childrenRect.height, 10)
            opacity: 1
            transform: Translate { id: pageShift; y: 0 }

            // ════ Estilos y Cristal (Frame 12) ════
            Item {
                visible: win.page === "estilos"
                width: parent.width; height: visible ? estL.height : 0
                Column {
                    id: estL
                    width: parent.width * 0.52 - Theme.space6
                    spacing: Theme.space3
                    SectionTitle { title: "Estilos"; sub: "Transparencia, blur y distribución de los widgets." }
                    Item { width: 1; height: Theme.space4 }
                    Label { id: perfilLbl; text: "Transparencia" }
                    Row {
                        spacing: Theme.space3
                        readonly property real cw: (estL.width - spacing * 2) / 3
                        Repeater {
                            model: [["sutil", "Sutil", "Muestra más el fondo", 0.5], ["liquid", "Equilibrado", "Recomendada", 0.75], ["solido", "Sólido", "Opaco, sin transparencia", 1.0]]
                            Option {
                                required property var modelData
                                width: parent.cw; height: 164
                                on: Prefs.glass === modelData[0] || (modelData[0] === "sutil" && Prefs.glass === "intenso"); title: modelData[1]; sub: modelData[2]
                                onPicked: Prefs.set("glass", modelData[0])
                                // vista previa real: el fondo actual detrás de un panel con la translucidez del perfil
                                Image {
                                    anchors.fill: parent
                                    source: Paths.url(Wallpaper.source)
                                    sourceSize.width: 320
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                                Rectangle {
                                    anchors { fill: parent; margins: 12; topMargin: 16 }
                                    radius: Theme.radiusXs + 4
                                    color: Qt.alpha(Theme.glassBase, modelData[3])
                                    border.width: 1; border.color: Theme.innerBorder
                                    // brillo de arriba y dos líneas de «contenido»
                                    Rectangle {
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
                                        height: parent.height * 0.5; radius: parent.radius
                                        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha("white", 0.16 - modelData[3] * 0.1) } GradientStop { position: 1; color: "transparent" } }
                                    }
                                    Rectangle { x: 10; y: 10; width: parent.width * 0.5; height: 7; radius: 3.5; color: Qt.alpha(Theme.textPrimary, 0.7) }
                                    Rectangle { x: 10; y: 23; width: parent.width * 0.32; height: 6; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.35) }
                                }
                            }
                        }
                    }
                    Label { text: "Blur" }
                    Column {
                        width: parent.width; spacing: 2
                        ToggleRow { title: "Ventanas"; sub: "Blur tras ventanas y diálogos"; checked: Prefs.blurWindows; onToggled: on => Prefs.set("blurWindows", on) }
                        ToggleRow { title: "Islas"; sub: "Blur tras las islas superiores"; checked: Prefs.blurIslands; onToggled: on => Prefs.set("blurIslands", on) }
                        ToggleRow { title: "Dock"; sub: "Blur tras el dock inferior"; checked: Prefs.blurDock; onToggled: on => Prefs.set("blurDock", on) }
                    }
                    Label { text: "Opciones generales" }
                    ToggleRow { title: "Modo Ligero"; sub: "Desactiva el blur, las sombras y las animaciones para mejorar el rendimiento"; checked: Prefs.lightMode; onToggled: on => Prefs.set("lightMode", on) }
                    Column {
                        width: parent.width; spacing: Theme.space3
                        ToggleRow { title: "Ocultar widgets automáticamente"; sub: "Los widgets se ocultan mientras haya ventanas abiertas"; checked: Prefs.autoHideWidgets; onToggled: on => Prefs.set("autoHideWidgets", on) }
                        Rectangle {
                            width: parent.width; height: 48; radius: Theme.radiusMd
                            color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                            Txt { x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; text: "Excepciones de opacidad"; font.weight: Font.DemiBold }
                            Txt { anchors.right: parent.right; anchors.rightMargin: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "›"; color: Theme.textSecondary; font.pixelSize: 18 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.page = "ventanas" }
                        }
                    }
                }
                Column {
                    // a la altura de «Perfil de cristal»: títulos y primera fila de tarjetas alineados
                    x: parent.width * 0.52 + Theme.space6; y: perfilLbl.y
                    width: parent.width * 0.48 - Theme.space6
                    spacing: Theme.space3
                    Label { text: "Distribución de widgets" }
                    Grid {
                        columns: 2; spacing: Theme.space3
                        readonly property real cw: (parent.width - spacing) / 2
                        Repeater {
                            model: [["clean", "Despejado", "Pocos widgets y más espacio libre"], ["izquierda", "Izquierda", "Widgets en columna a la izquierda"], ["derecha", "Derecha", "Widgets en columna a la derecha"], ["dashboard", "Al centro", "Widgets agrupados en el centro"]]
                            Option {
                                id: lo
                                required property var modelData
                                width: parent.cw; height: 164     // como las de «Perfil de cristal»
                                on: Prefs.widgetLayout === modelData[0]; title: modelData[1]; sub: modelData[2]
                                onPicked: { Prefs.set("widgetLayout", modelData[0]); Desk.arrange(modelData[0]) }
                                // miniatura del escritorio: el fondo real con los widgets como vidrio
                                Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 320; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                Bar { visible: lo.modelData[0] === "clean"; anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 40; height: 10 }
                                Column {
                                    visible: lo.modelData[0] === "izquierda" || lo.modelData[0] === "derecha"
                                    x: lo.modelData[0] === "izquierda" ? 12 : parent.width - 52; y: 10; spacing: 6
                                    Repeater { model: 3; Bar { width: 40; height: 14 } }
                                }
                                Grid {
                                    visible: lo.modelData[0] === "dashboard"
                                    anchors.centerIn: parent; columns: 2; spacing: 4
                                    Repeater { model: 4; Bar { width: (lo.width - 40) / 2; height: 24 } }
                                }
                            }
                        }
                    }
                }
            }

            // ════ Fondo y colores ════
            Column {
                visible: win.page === "fondo"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Fondo y colores"; sub: "Personaliza el fondo, el color de acento y el modo." }
                Label { text: "Fondo de pantalla" }
                // qué mostrar, dónde se guardan y volver a buscar
                Flow {
                    id: wpTabs
                    width: parent.width
                    spacing: Theme.space2
                    property string kind: "todos"
                    Connections { target: win; function onPageChanged() { if (win.page === "fondo") VideoWall.rescan() } }
                    Component.onCompleted: if (win.page === "fondo") VideoWall.rescan()
                    // fotos nuevas en la carpeta: aparecen solas mientras se mira esta página
                    Timer { interval: 3000; repeat: true; triggeredOnStart: true; running: win.visible && win.page === "fondo"; onTriggered: Wallpaper.rescan() }
                    Repeater {
                        model: [["todos", "Todos"], ["imagenes", "Imágenes"], ["animados", "Videos"]]
                        GlassButton { required property var modelData; text: modelData[1]; accent: wpTabs.kind === modelData[0]; onClicked: wpTabs.kind = modelData[0] }
                    }
                    Item { width: Theme.space3; height: 1 }
                    GlassButton { themeIcon: "folder-pictures-symbolic"; text: "Elegir imagen…"; onClicked: Wallpaper.choose(false) }
                    GlassButton { themeIcon: "folder-open-symbolic"; text: "Abrir carpeta"
                        onClicked: Quickshell.execDetached(["sh", "-c", 'd="$HOME/Imágenes/Fondos"; [ "$1" = animados ] && { v=$(xdg-user-dir VIDEOS 2>/dev/null); [ -d "$v" ] && [ "$v" != "$HOME" ] && d="$v/Fondos"; }; mkdir -p "$d"; exec thunar "$d"', "abrir", wpTabs.kind]) }
                    // las imágenes nuevas aparecen solas; los videos hay que buscarlos
                    GlassButton { visible: wpTabs.kind === "animados"; themeIcon: "view-refresh-symbolic"; text: VideoWall.scanning ? "Buscando…" : "Actualizar"; onClicked: { Wallpaper.rescan(); VideoWall.rescan() } }
                }
                Txt {
                    visible: wpTabs.kind === "animados" && VideoWall.list.length === 0 && !VideoWall.scanning
                    width: parent.width; wrapMode: Text.WordWrap; color: Theme.textSecondary
                    text: "No hay videos. Guarda un archivo .mp4 o .webm en la carpeta y selecciona «Actualizar»."
                }
                Flow {
                    width: parent.width; spacing: Theme.space3
                    Repeater {
                        model: (wpTabs.kind === "animados" ? [] : Wallpaper.list).concat(wpTabs.kind === "imagenes" ? [] : VideoWall.list)
                        ClippingRectangle {
                            id: wpTile
                            required property var modelData
                            readonly property bool video: modelData.thumb !== undefined
                            readonly property bool on: video ? VideoWall.video === modelData.path : VideoWall.video === "" && Wallpaper.source === modelData.path
                            width: (parent.width - Theme.space3 * 3) / 4; height: width * 0.58; radius: Theme.radiusMd
                            color: "transparent"; border.width: on ? 3 : 1; border.color: on ? Theme.accentPurple : Theme.innerBorder
                            Image { anchors.fill: parent; anchors.margins: wpTile.border.width; source: Paths.url(wpTile.video ? modelData.thumb : modelData.path); sourceSize.width: 400; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                    // acercamiento suave al pasar el puntero
                                    scale: wpMa.containsMouse ? 1.06 : 1
                                    Behavior on scale { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } } }
                            // el fondo en uso lleva una ficha «En uso»
                            Rectangle {
                                visible: wpTile.on
                                anchors { right: parent.right; top: parent.top; margins: Theme.space2 }
                                width: euRow.implicitWidth + 14; height: 22; radius: 11; color: Theme.accentPurple
                                Row { id: euRow; anchors.centerIn: parent; spacing: 4
                                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "object-select-symbolic"; size: 12 }
                                    Txt { anchors.verticalCenter: parent.verticalCenter; text: "En uso"; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold } }
                            }
                            Rectangle {
                                anchors { left: parent.left; bottom: parent.bottom; margins: Theme.space2 }
                                width: wn.width + Theme.space3; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, 0.5)
                                Txt { id: wn; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.parent.width - Theme.space2 * 2 - Theme.space3); elide: Text.ElideRight; text: modelData.name; color: "white"; font.pixelSize: Theme.labelSize }
                            }
                            Rectangle {
                                visible: wpTile.video
                                anchors { left: parent.left; top: parent.top; margins: Theme.space2 }
                                width: 26; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, 0.5)
                                Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 11; color: "white" }
                            }
                            MouseArea { id: wpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: go(); function go() { wpTile.video ? VideoWall.use(modelData.path) : Wallpaper.set(modelData.path) } }
                            KeyArea { gap: 0; name: "Fondo " + modelData.name; onActivated: wpMa.go() }
                            // tus fotos se pueden sacar de la lista (el archivo original no se toca)
                            Rectangle {
                                visible: wpTile.modelData.own === true && (wpMa.containsMouse || wpDel.containsMouse)
                                anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space2 }
                                width: 26; height: 26; radius: 13; color: wpDel.containsMouse ? Theme.errorFill : Qt.rgba(0, 0, 0, 0.55)
                                Icon { anchors.centerIn: parent; name: "close"; size: 10; color: "white"; tinted: true }
                                MouseArea { id: wpDel; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.forget(modelData.path) }
                            }
                        }
                    }
                }
                Row {
                    spacing: Theme.space2
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: 150; text: "Frecuencia"; color: Theme.textSecondary; elide: Text.ElideRight }
                    Repeater {
                        model: [[0, "Nunca"], [15, "Cada 15 min"], [30, "30 min"], [60, "1 hora"], [1440, "1 día"]]
                        GlassButton { required property var modelData; text: modelData[1]; accent: Prefs.wallRotate === modelData[0]; onClicked: Prefs.set("wallRotate", modelData[0]) }
                    }
                    GlassButton { themeIcon: "media-skip-forward-symbolic"; text: "Siguiente"; onClicked: Wallpaper.next() }
                }
                // fondo animado (services/VideoWall.qml): se elige en Archivos con clic derecho en el video
                Row {
                    spacing: Theme.space2
                    GlassButton { themeIcon: "folder-pictures-symbolic"; text: "Ver todos los fondos"; onClicked: { win.visible = false; Overlays.open("wallpapers") } }
                    GlassButton {
                        themeIcon: "video-x-generic-symbolic"; text: "Elegir video…"
                        onClicked: Wallpaper.choose(true)
                    }
                    GlassButton { visible: VideoWall.video !== ""; themeIcon: "edit-delete-symbolic"; text: "Quitar el video"; onClicked: VideoWall.stop() }
                }
                Txt {
                    width: parent.width; wrapMode: Text.WordWrap; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                    text: VideoWall.status !== "" ? VideoWall.status
                        : VideoWall.video !== "" ? "Fondo animado: " + VideoWall.video.replace(/^.*\//, "") + (VideoWall.shouldPause ? " · en pausa" : "")
                        : "En Archivos, haz clic derecho en un video .mp4 o .webm y selecciona «Usar como fondo animado». Se reproduce sin sonido y se pausa al jugar o al usar una app a pantalla completa."
                }
                Item { width: 1; height: Theme.space2 }
                Label { text: "Color de acento" }
                Row {
                    spacing: Theme.space3
                    Repeater {
                        model: Theme.accents
                        Rectangle {
                            id: sw
                            required property string modelData
                            required property int index
                            readonly property bool sel: !Wallpaper.accentFromWallpaper && Qt.colorEqual(Theme.accentPurple, modelData)
                            width: 40; height: 40; radius: 20; color: modelData
                            border.width: sel ? 3 : 0; border.color: Theme.textPrimary
                            scale: swMa.containsMouse && !sel ? 1.12 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutBack } }
                            // marca de elegido dentro del círculo
                            Icon { anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 18; visible: sw.sel }
                            MouseArea { id: swMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.setAccent(sw.modelData) }
                            KeyArea { name: "Color de acento " + (["zafiro", "cian", "esmeralda", "ámbar", "rojo", "pizarra"][sw.index] ?? ""); role: Accessible.RadioButton; checked: sw.sel; onActivated: Wallpaper.setAccent(sw.modelData) }
                        }
                    }
                    // nombre del acento actual (o «del fondo»)
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter; width: 160; elide: Text.ElideRight
                        color: Theme.textSecondary
                        readonly property var names: ["Azul zafiro", "Cian", "Verde", "Ámbar", "Rojo", "Gris"]   // en el orden de Theme.accents
                        text: {
                            if (Wallpaper.accentFromWallpaper) return "Según el fondo"
                            const i = Theme.accents.findIndex(c => Qt.colorEqual(c, Theme.accentPurple))
                            return i >= 0 && i < names.length ? names[i] : ""
                        }
                    }
                }
                ToggleRow { title: "Colores del fondo"; sub: "El color de acento se adapta al fondo de pantalla"; checked: Wallpaper.accentFromWallpaper; onToggled: on => Wallpaper.setAccentFromWallpaper(on) }
                ToggleRow { title: "Modo oscuro"; sub: "Reduce la fatiga visual"; checked: Theme.isDark; onToggled: on => ThemeFade.set(on) }
                // Fusión Anura: la onda «Gota de Cristal» y el agua del bloqueo
                Label { text: "Animación del fondo" }
                ToggleRow { title: "Animación al desbloquear"; sub: "Muestra una onda al desbloquear y al iniciar sesión"; checked: Prefs.unlockAnim; onToggled: on => Prefs.set("unlockAnim", on) }
                ToggleRow {
                    title: "Efecto agua en el bloqueo"
                    sub: Fusion.lowPower ? "La animación requiere aceleración gráfica, que no está disponible en este equipo"
                       : "Agrega movimiento de agua a la parte inferior del fondo mientras el equipo está bloqueado"
                    checked: Fusion.water
                    onToggled: on => Prefs.set("lockWater", on ? "si" : "no")
                }
            }

            // ════ Resumen ════
            Column {
                visible: win.page === "resumen"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space4
                SectionTitle { title: "Resumen"; sub: "Estado general de tu escritorio." }
                ClippingRectangle {
                    width: parent.width; height: Math.min(260, width * 0.36); radius: Theme.radiusLg; color: "transparent"
                    Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 1200; fillMode: Image.PreserveAspectCrop }
                    // barra y dock a la misma escala que los widgets (miniW.k)
                    Rectangle { x: miniW.ox + 8 * miniW.k; y: 8 * miniW.k; width: 150 * miniW.k; height: 42 * miniW.k; radius: height / 2; color: Theme.glassBase }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 8 * miniW.k; width: 160 * miniW.k; height: 42 * miniW.k; radius: height / 2; color: Theme.glassBase }
                    Rectangle { x: miniW.ox + (miniW.sw - 8) * miniW.k - width; y: 8 * miniW.k; width: 230 * miniW.k; height: 42 * miniW.k; radius: height / 2; color: Theme.glassBase }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: (miniW.sh - 12 - 60) * miniW.k; width: 450 * miniW.k; height: 60 * miniW.k; radius: height / 2; color: Theme.glassBase }
                    // los widgets de verdad, a escala de la pantalla
                    Repeater {
                        id: miniW
                        readonly property real sw: Quickshell.screens[0]?.width ?? 1920
                        readonly property real sh: Quickshell.screens[0]?.height ?? 1080
                        readonly property real k: Math.min(parent.width / sw, parent.height / sh)
                        readonly property real ox: (parent.width - sw * k) / 2
                        model: Desk.widgets
                        Rectangle {
                            required property var modelData
                            readonly property var sz: Desk.sizeOf(modelData.id)
                            x: miniW.ox + modelData.x * miniW.k; y: modelData.y * miniW.k
                            width: (sz?.w ?? sz?.width ?? 300) * miniW.k; height: (sz?.h ?? sz?.height ?? 150) * miniW.k
                            radius: 6
                            color: Qt.alpha(Theme.glassBase, 0.55)
                            border.width: 1; border.color: Qt.alpha("white", 0.3)
                            Icon { anchors.centerIn: parent; size: Math.min(20, parent.height * 0.6); themeName: Desk.catalog.find(c => c.id === modelData.id)?.icon ?? ""; opacity: 0.9 }
                        }
                    }
                }
                Grid {
                    columns: width < 860 ? 2 : 4; spacing: Theme.space3; width: parent.width      // en cuatro, el nombre del fondo salía cortado
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    Repeater {
                        model: [["Fondo", Wallpaper.prettyName(Wallpaper.source), "fondo"], ["Transparencia", Prefs.glass === "solido" ? "Sólido" : (Prefs.glass === "sutil" || Prefs.glass === "intenso") ? "Sutil" : "Equilibrado", "estilos"],
                                ["Modo", Theme.isDark ? "Oscuro" : "Claro", "fondo"], ["Widgets", Desk.widgets.length === 0 ? "No hay widgets en el escritorio" : Desk.widgets.length === 1 ? "1 en el escritorio" : Desk.widgets.length + " en el escritorio", "widgets"]]
                        Rectangle {
                            required property var modelData
                            width: parent.cw; height: 64; radius: Theme.radiusMd
                            color: cardMa.containsMouse ? Theme.pressTint : Theme.hoverTint; border.width: 1
                            border.color: "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            // ícono de cada dato y una flecha que aparece al pasar el puntero (lleva a su página)
                            Rectangle {
                                id: statIcon
                                x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                                width: 36; height: 36; radius: 10
                                color: cardMa.containsMouse ? Theme.accentPurple : Theme.hoverTint
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                Icon { anchors.centerIn: parent; size: 18
                                       themeName: ({ "Fondo": "preferences-desktop-wallpaper-symbolic", "Transparencia": "applications-graphics-symbolic", "Modo": Theme.isDark ? "weather-clear-night-symbolic" : "weather-clear-symbolic", "Widgets": "view-grid-symbolic" })[modelData[0]] }
                            }
                            Icon {
                                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                themeName: "go-next-symbolic"; size: 14
                                opacity: cardMa.containsMouse ? 0.8 : 0
                                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter; x: statIcon.x + statIcon.width + Theme.space3; width: parent.width - x - 30
                                Txt { width: parent.width; text: modelData[0]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                                Txt { width: parent.width; text: modelData[1]; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
                            }
                            MouseArea { id: cardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.page = modelData[2] }
                            KeyArea { gap: 0; name: modelData[0] + ": " + modelData[1]; onActivated: win.page = modelData[2] }
                        }
                    }
                }
                // cómo está el equipo, en vivo; cada tarjeta lleva a donde se arregla
                Label { text: "Tu equipo" }
                Binding { target: SystemStatus; property: "summary"; value: win.visible && win.page === "resumen" }
                Grid {
                    id: eq
                    columns: width < 860 ? 2 : 4; spacing: Theme.space3; width: parent.width
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    readonly property bool news: Updates.list.length > 0 || !SystemStatus.hasBattery
                    Repeater {
                        model: ["mem", "disk", "net", "last"]      // fijo: si fuera con los datos, las tarjetas se reharían a cada medida
                        Rectangle {
                            id: ec
                            required property string modelData
                            readonly property string kind: modelData === "last" ? (eq.news ? "upd" : "bat") : modelData
                            // cuánto va lleno (-1: sin barra)
                            readonly property real v: kind === "mem" ? SystemStatus.ram : kind === "disk" ? (SystemStatus.diskTotalGb > 0 ? SystemStatus.diskUsedGb / SystemStatus.diskTotalGb : 0) : kind === "bat" ? SystemStatus.battery : -1
                            readonly property bool bad: kind === "bat" ? v <= 0.15 && !SystemStatus.charging : v >= 0.9
                            readonly property string name: ({ mem: "Memoria", disk: "Disco", net: "Internet", bat: "Batería", upd: "Actualizaciones" })[kind]
                            readonly property string big: kind === "mem" || kind === "disk" || kind === "bat" ? Math.round(v * 100) + " %"
                                : kind === "net" ? (SystemStatus.noInternet ? "Sin internet" : SystemStatus.netLabel)
                                : Updates.list.length ? (Updates.list.length === 1 ? "1 pendiente" : Updates.list.length + " pendientes") : Updates.checked && !Updates.failed ? "Al día" : "Buscar"
                            readonly property string small: kind === "mem" ? (SystemStatus.ramTotalGb - SystemStatus.ramUsedGb).toFixed(1) + " GB libres"
                                : kind === "disk" ? Math.round(SystemStatus.diskTotalGb - SystemStatus.diskUsedGb) + " GB libres"
                                : kind === "bat" ? (SystemStatus.batteryTime || (SystemStatus.charging ? "Cargando" : "Con batería"))
                                : kind === "net" ? (SystemStatus.noInternet ? "Selecciona para diagnosticar la conexión" : SystemStatus.online ? "Conectado" : "Selecciona para conectarte")
                                : Updates.list.length ? "Selecciona para actualizar" : "Sistema y apps"
                            function go() { win.page = kind === "mem" ? "salud" : kind === "net" || kind === "bat" ? "red" : "acerca" }
                            width: eq.cw; height: 112; radius: Theme.radiusMd
                            color: ecA.containsMouse ? Theme.pressTint : Theme.hoverTint
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            Row {
                                x: Theme.space3; y: Theme.space3; spacing: Theme.space2
                                Icon { anchors.verticalCenter: parent.verticalCenter; size: 16
                                       themeName: ({ mem: "media-flash-symbolic", disk: "drive-harddisk-symbolic", net: SystemStatus.wired ? "network-wired-symbolic" : "network-wireless-symbolic", bat: "battery-good-symbolic", upd: "software-update-available-symbolic" })[ec.kind] }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: ec.name; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                            }
                            Txt { x: Theme.space3; y: 38; width: parent.width - Theme.space3 * 2; text: ec.big; font.pixelSize: Theme.titleSize; font.weight: Font.DemiBold; elide: Text.ElideRight }
                            Txt { x: Theme.space3; y: 68; width: parent.width - Theme.space3 * 2; text: ec.small; color: ec.bad ? Theme.errorInk : Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                            Rectangle {
                                visible: ec.v >= 0
                                x: Theme.space3; y: 94; width: parent.width - Theme.space3 * 2; height: 6; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.1)
                                Rectangle { width: Math.max(6, parent.width * Math.min(1, ec.v)); height: 6; radius: 3; color: ec.bad ? Theme.error : ec.kind === "bat" && SystemStatus.charging ? Theme.success : Theme.accentPurple
                                            Behavior on width { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } } }
                            }
                            MouseArea { id: ecA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ec.go() }
                            KeyArea { gap: 0; name: ec.name + ": " + ec.big + ", " + ec.small; onActivated: ec.go() }
                        }
                    }
                }
                // accesos rápidos
                Label { text: "Accesos rápidos" }
                Flow {
                    width: parent.width; spacing: Theme.space3
                    GlassButton { height: 40; themeIcon: "preferences-desktop-wallpaper-symbolic"; text: "Cambiar fondo"; onClicked: { win.visible = false; Overlays.open("wallpapers") } }
                    GlassButton { height: 40; themeIcon: Theme.isDark ? "weather-clear-symbolic" : "weather-clear-night-symbolic"; text: Theme.isDark ? "Cambiar a modo claro" : "Cambiar a modo oscuro"; onClicked: ThemeFade.toggle() }
                    GlassButton { height: 40; themeIcon: "view-app-grid-symbolic"; text: "Agregar widgets"; onClicked: { win.visible = false; Overlays.open("widgets") } }
                    GlassButton { height: 40; themeIcon: "input-keyboard-symbolic"; text: "Atajos de teclado"; onClicked: { win.visible = false; Overlays.open("keys") } }
                }
            }

            // ════ Perfil ════
            Column {
                id: pf
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "perfil"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Perfil"; sub: "Tu nombre, tu foto y el uso principal del equipo." }
                Rectangle {
                    width: pf.wide ? parent.width : pf.cw; height: 168; radius: Theme.radiusLg; color: Theme.cardFill
                    border.width: 1; border.color: faceDrop.containsDrag ? Theme.accentPurple : Theme.innerBorder
                    // la foto se toca para cambiarla, o se suelta una imagen encima
                    Item {
                        id: faceBox
                        x: Theme.space6; anchors.verticalCenter: parent.verticalCenter
                        width: 120; height: 120
                        UserFace { size: 120 }
                        Rectangle {
                            anchors.fill: parent; radius: width / 2; color: Qt.rgba(0, 0, 0, 0.5)
                            opacity: faceA.containsMouse || faceDrop.containsDrag ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                            Column {
                                anchors.centerIn: parent; spacing: 2
                                Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "camera-photo-symbolic"; size: 24; tinted: true; color: "white" }
                                Txt { width: implicitWidth; anchors.horizontalCenter: parent.horizontalCenter; text: faceDrop.containsDrag ? "Suéltala" : "Cambiar"; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                            }
                        }
                        MouseArea { id: faceA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Profile.choose() }
                        KeyArea { name: "Cambiar la foto"; radius: 60; onActivated: Profile.choose() }
                    }
                    Column {
                        anchors { left: faceBox.right; leftMargin: Theme.space6; right: parent.right; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space2
                        Txt { width: parent.width; text: "Nombre que se muestra en AnuraOS"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                        Rectangle {
                            width: Math.min(parent.width, 460); height: 46; radius: Theme.radiusMd; color: Qt.alpha(Theme.textPrimary, 0.06)
                            border.width: 1; border.color: nameIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                            TextInput {
                                id: nameIn
                                // lo que se ve en las muestras mientras se escribe
                                readonly property string user: Quickshell.env("USER") || "liveuser"
                                readonly property string live: text.trim() || user.charAt(0).toUpperCase() + user.slice(1)
                                anchors.fill: parent; anchors.leftMargin: Theme.space4; anchors.rightMargin: Theme.space4 + 24
                                verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 40
                                text: Prefs.displayName; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold
                                Accessible.role: Accessible.EditableText; Accessible.name: "Tu nombre"
                                onEditingFinished: Prefs.set("displayName", text.trim())
                                onTextEdited: nameSave.restart()
                                // se guarda solo: cerrar la ventana sin pulsar Enter perdía el nombre. Con un espacio al final se espera (viene otra palabra)
                                Timer { id: nameSave; interval: 700; onTriggered: if (nameIn.text === nameIn.text.trim()) Prefs.set("displayName", nameIn.text) }
                                Txt {
                                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                                    visible: nameIn.text === ""
                                    text: nameIn.live; color: Theme.textSecondary; opacity: 0.7; font.pixelSize: Theme.bodySize + 3
                                }
                            }
                            Icon { anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } themeName: "document-edit-symbolic"; size: 16; opacity: 0.6 }
                        }
                        Row {
                            spacing: Theme.space2
                            GlassButton { themeIcon: "folder-pictures-symbolic"; text: Profile.photo ? "Cambiar foto…" : "Elegir foto…"; onClicked: Profile.choose() }
                            GlassButton { visible: Profile.photo !== ""; text: "Quitar foto"; onClicked: Profile.clear() }
                            Txt { width: implicitWidth; anchors.verticalCenter: parent.verticalCenter; leftPadding: Theme.space2; text: "Usuario: " + nameIn.user; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                        }
                    }
                    DropArea {
                        id: faceDrop
                        anchors.fill: parent; keys: ["text/uri-list"]
                        onEntered: d => d.accept(Qt.CopyAction)
                        onDropped: d => { d.accept(Qt.CopyAction); const u = d.hasUrls && d.urls.length ? String(d.urls[0]) : ""; if (u.startsWith("file://")) Profile.use(decodeURIComponent(u.slice(7))) }
                    }
                }
                Grid {
                    width: parent.width; columns: pf.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: pf.cw; spacing: Theme.space3
                        Label { text: "Vista previa"; topPadding: 0 }
                        Row {
                            id: seen
                            width: parent.width; spacing: Theme.space3
                            readonly property real w: (width - spacing * 2) / 3
                            // cada muestra usa la foto y el nombre de ahora, también mientras se escribe
                            component SeenCard: Column {
                                property string title
                                default property alias content: seenBox.data
                                width: seen.w; spacing: Theme.space2
                                ClippingRectangle {
                                    id: seenBox
                                    width: parent.width; height: 148; radius: Theme.radiusMd; color: Theme.cardFill
                                    border.width: 1; border.color: Theme.innerBorder
                                }
                                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.title; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                            }
                            SeenCard {
                                id: seenLock
                                title: "Pantalla de bloqueo"
                                Image { width: seen.w; height: 148; source: Wallpaper.current ? Paths.url(Wallpaper.current) : ""; sourceSize.width: 640; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                Rectangle { width: seen.w; height: 148; color: Qt.rgba(0, 0, 0, 0.28) }
                                Column {
                                    x: (seen.w - width) / 2; y: 18; width: seen.w - 32; spacing: 6
                                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Clock.hm(Clock.now, false, true); color: "white"; font.pixelSize: 24; font.weight: Font.DemiBold }
                                    UserFace { anchors.horizontalCenter: parent.horizontalCenter; size: 40; onPhoto: true }
                                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: nameIn.live; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                                }
                            }
                            SeenCard {
                                title: "Menú Inicio"
                                Grid {
                                    x: (seen.w - width) / 2; y: 18; columns: 5; spacing: 12
                                    Repeater { model: 10; Rectangle { width: 26; height: 26; radius: 8; color: Qt.alpha(Theme.textPrimary, 0.08) } }
                                }
                                Rectangle { y: 96; width: seen.w; height: 1; color: Theme.dividerColor }
                                Row {
                                    x: Theme.space3; y: 106; spacing: Theme.space2
                                    UserFace { size: 30 }
                                    Txt { width: Math.min(implicitWidth, seen.w - 80); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: nameIn.live; font.weight: Font.Medium }
                                }
                            }
                            SeenCard {
                                title: "Panel de inicio"
                                Column {
                                    x: Theme.space4; y: 20; width: seen.w - Theme.space4 * 2; spacing: Theme.space3
                                    Txt { width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.bodySize + 3; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 11; font.weight: Font.DemiBold
                                          readonly property int h: new Date().getHours()
                                          text: (h < 5 ? "Buenas noches" : h < 12 ? "Buenos días" : h < 20 ? "Buenas tardes" : "Buenas noches") + ", " + nameIn.live }
                                    Row {
                                        spacing: Theme.space2
                                        Rectangle { width: (seen.w - Theme.space4 * 2 - Theme.space2) * 0.55; height: 70; radius: Theme.radiusSm; color: Qt.alpha(Theme.textPrimary, 0.08) }
                                        Column {
                                            spacing: Theme.space2
                                            Repeater { model: 2; Rectangle { width: (seen.w - Theme.space4 * 2 - Theme.space2) * 0.45; height: (70 - Theme.space2) / 2; radius: Theme.radiusSm; color: Qt.alpha(Theme.textPrimary, 0.08) } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Column {
                        width: pf.cw; spacing: Theme.space3
                        Label { text: "Uso principal del equipo"; topPadding: 0 }
                        Row {
                            id: uses
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [["trabajo", "Trabajo y estudio"], ["gaming", "Gaming"], ["completo", "Completo"]]
                                PickTile {
                                    id: use
                                    required property var modelData
                                    width: (uses.width - uses.spacing * 2) / 3; height: pf.wide ? 170 : 142
                                    title: modelData[1]; sub: Pins.profileText[modelData[0]] ?? ""
                                    on: Prefs.profile === modelData[0]
                                    onPicked: { const old = Prefs.profile; if (old === modelData[0]) return; Prefs.set("profile", modelData[0]); Pins.applyProfile(modelData[0], old) }
                                    // las apps que suma a la barra de abajo
                                    Row {
                                        anchors.centerIn: parent; spacing: Theme.space2
                                        Repeater {
                                            model: (Pins.byProfile[use.modelData[0]] ?? []).length ? Pins.byProfile[use.modelData[0]] : ["librewolf", "anura-archivos", "anura-tienda"]
                                            Icon { required property string modelData; themeName: modelData; size: 32 }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ════ Ventanas ════
            Column {
                visible: win.page === "ventanas"
                width: win.column(parent.width); height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Ventanas"; sub: "Esquinas, separación, blur y botones de las ventanas." }
                // miniatura en vivo: dos ventanas con el redondeo, la separación, los botones y la atenuación elegidos
                ClippingRectangle {
                    id: winPrev
                    width: parent.width; height: 200
                    radius: Theme.radiusLg; color: "transparent"
                    Image { width: winPrev.width; height: winPrev.height; source: Paths.url(Wallpaper.source); sourceSize.width: 1000; fillMode: Image.PreserveAspectCrop }
                    readonly property real g: Prefs.gaps * 0.5 + 2
                    readonly property real r: Prefs.rounding * 0.75
                    component MiniWin: Rectangle {
                        property bool active
                        radius: winPrev.r
                        color: Prefs.blurWindows ? Qt.alpha(Theme.glassBase, 0.9) : Qt.alpha(Theme.glassBase, 1)
                        border.width: 1; border.color: active ? Qt.alpha(Theme.accentPurple, 0.8) : Theme.innerBorder
                        opacity: !active && Prefs.dimInactive ? 0.72 : 1
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        Behavior on radius { NumberAnimation { duration: Motion.fast } }
                        // los mismos − □ × sobrios de las ventanas reales (nunca puntos de colores)
                        Txt {
                            y: 3
                            x: Prefs.windowButtons === "izquierda" ? 8 : parent.width - width - 8
                            Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                            text: Prefs.windowButtons === "izquierda" ? "×  □  −" : "−  □  ×"
                            font.pixelSize: 9; color: Theme.textSecondary
                        }
                        Column { x: 10; y: 22; spacing: 5
                            Rectangle { width: parent.parent.width * 0.55; height: 5; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.18) }
                            Rectangle { width: parent.parent.width * 0.35; height: 5; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.12) } }
                    }
                    // sueltas se tapan; en mosaico se reparten el lugar
                    MiniWin {
                        active: false
                        x: Prefs.tiling ? winPrev.g * 2 + (winPrev.width - winPrev.g * 3) * 0.58 : winPrev.width * 0.44; y: Prefs.tiling ? winPrev.g : 58
                        width: Prefs.tiling ? (winPrev.width - winPrev.g * 3) * 0.42 : winPrev.width * 0.42; height: Prefs.tiling ? winPrev.height - winPrev.g * 2 : 120
                        Behavior on x { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                    }
                    MiniWin {
                        active: true
                        x: Prefs.tiling ? winPrev.g : winPrev.width * 0.12; y: Prefs.tiling ? winPrev.g : 24
                        width: Prefs.tiling ? (winPrev.width - winPrev.g * 3) * 0.58 : winPrev.width * 0.46; height: Prefs.tiling ? winPrev.height - winPrev.g * 2 : 130
                        Behavior on x { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                    }
                }
                Row {
                    id: winPick
                    width: parent.width; spacing: Theme.space4
                    component Mini: Rectangle { radius: 5; color: Qt.alpha(Theme.textPrimary, 0.12); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.35) }
                    Column {
                        width: (winPick.width - winPick.spacing) / 2; spacing: Theme.space2
                        Label { text: "Ventanas sueltas o en mosaico" }
                        Row {
                            id: wpA
                            width: parent.width; spacing: Theme.space3
                            PickTile { width: (wpA.width - wpA.spacing) / 2; height: 128; title: "Sueltas"; sub: "Posición libre"; on: !Prefs.tiling; onPicked: Prefs.set("tiling", false)
                                Item { anchors.centerIn: parent; width: 76; height: 44
                                    Mini { x: 28; y: 14; width: 48; height: 30 }
                                    Mini { width: 50; height: 32; color: Qt.tint(Qt.alpha(Theme.glassBase, 1), Qt.alpha(Theme.accentPurple, 0.45)) } } }
                            PickTile { width: (wpA.width - wpA.spacing) / 2; height: 128; title: "En mosaico"; sub: "Se distribuyen automáticamente"; on: Prefs.tiling; onPicked: Prefs.set("tiling", true)
                                Item { anchors.centerIn: parent; width: 76; height: 44
                                    Mini { width: 42; height: 44; color: Qt.alpha(Theme.accentPurple, 0.45) }
                                    Mini { x: 46; width: 30; height: 20 }
                                    Mini { x: 46; y: 24; width: 30; height: 20 } } }
                        }
                    }
                    Column {
                        width: (winPick.width - winPick.spacing) / 2; spacing: Theme.space2
                        Label { text: "Botones de cerrar y minimizar" }
                        Row {
                            id: wpB
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [["izquierda", "A la izquierda", "×  □  −"], ["derecha", "A la derecha", "−  □  ×"]]
                                PickTile {
                                    id: bt
                                    required property var modelData
                                    width: (wpB.width - wpB.spacing) / 2; height: 128
                                    title: modelData[1]; sub: modelData[0] === "derecha" ? "Como en Windows" : "Como en Mac"
                                    on: Prefs.windowButtons === modelData[0]; onPicked: Prefs.set("windowButtons", modelData[0])
                                    Mini { anchors.centerIn: parent; width: 84; height: 44
                                        Rectangle { y: 16; width: parent.width; height: 1; color: Qt.alpha(Theme.textPrimary, 0.25) }
                                        Txt { x: bt.modelData[0] === "derecha" ? parent.width - width - 6 : 6; y: 1; width: implicitWidth; text: bt.modelData[2]; font.pixelSize: 10; font.weight: Font.Bold } }
                                }
                            }
                        }
                    }
                }
                Txt { width: parent.width; text: "Presiona Super + T para alternar una ventana entre suelta y mosaico."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap }
                SliderRow { title: "Redondeo de esquinas"; value: Prefs.rounding; from: 0; to: 28; suffix: " px"; onMoved: v => Prefs.set("rounding", Math.round(v)) }
                SliderRow { title: "Separación de los bordes"; value: Prefs.gaps; from: 0; to: 32; suffix: " px"; onMoved: v => Prefs.set("gaps", Math.round(v)) }
                ToggleRow { title: "Blur detrás de las ventanas"; sub: "Difumina el fondo a través de las ventanas"; checked: Prefs.blurWindows; onToggled: on => Prefs.set("blurWindows", on) }
                ToggleRow { title: "Atenuar ventanas inactivas"; sub: "Destaca la ventana activa sobre las demás"; checked: Prefs.dimInactive; onToggled: on => Prefs.set("dimInactive", on) }
                ToggleRow { title: "Cerrar la terminal al terminar"; sub: "Se aplica a los comandos del menú Inicio y de Ribbit. Si ocurre un error, la terminal permanece abierta"; checked: Prefs.cmdAutoClose; onToggled: on => Prefs.set("cmdAutoClose", on) }
            }

            // ════ Bloqueo ════
            Column {
                id: lk
                visible: win.page === "bloqueo"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space4
                readonly property bool wide: width >= 1000
                readonly property var plain: ({ lockClock: "inter", lockTone: "", lockGlass: false, lockScale: 1, lockWeight: 0, lockBright: 1, lockTall: false, lockShortDate: false, lockX: 0.5, lockY: 0.09 })
                readonly property bool touched: Object.keys(plain).some(k => Prefs[k] !== plain[k])
                function restore() {
                    const was = {}
                    for (const k in plain) { was[k] = Prefs[k]; Prefs.set(k, plain[k]) }
                    Notifs.toast("Diseño original", "Se restableció el reloj del bloqueo", "system-lock-screen-symbolic", { actions: [{ t: "Deshacer", a: () => { for (const k in was) Prefs.set(k, was[k]) } }] })
                }
                SectionTitle { title: "Bloqueo"; sub: "Muestra tu fondo, la hora, la música, las notificaciones y la batería." }
                // la muestra al lado de los ajustes de la hora: se ve cada cambio sin subir ni bajar
                Grid {
                    id: lkTop
                    width: parent.width; columns: lk.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: lk.wide ? lkTop.width * 0.54 : win.column(lkTop.width); spacing: Theme.space3
                        ClippingRectangle {
                            id: lkPrev
                            property bool woke: true
                            readonly property real s: height / 700       // un poco más grande que lo real: a escala no se leía
                            width: parent.width; height: width * 0.5625; radius: Theme.radiusLg; color: "transparent"
                            Image { width: lkPrev.width; height: lkPrev.height; source: Paths.url(Wallpaper.source); sourceSize.width: 1200; fillMode: Image.PreserveAspectCrop }
                            LockFace { id: lkFace; width: lkPrev.width; height: lkPrev.height; k: height / 940; edit: true; awake: lkPrev.woke }
                            Rectangle {
                                visible: Prefs.lockNotifs !== "no" && !Prefs.lockClassic
                                anchors { right: parent.right; top: parent.top; margins: 12 } width: 172; height: 38; radius: 12; color: Theme.menuSmoke
                                Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; themeName: "notifications-symbolic"; size: 14 }
                                Column { x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40
                                    Txt { width: parent.width; text: Prefs.lockNotifs === "todo" ? "Camila" : "Mensajes"; font.pixelSize: 10; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Txt { width: parent.width; text: Prefs.lockNotifs === "todo" ? "¿Nos vemos a las 8?" : "Contenido oculto"; font.pixelSize: 9; color: Theme.textSecondary; elide: Text.ElideRight } }
                            }
                            // tu foto, tu nombre y la contraseña, como al mover el mouse
                            Column {
                                id: lkWho
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 * lkPrev.s }
                                spacing: 8 * lkPrev.s
                                opacity: lkPrev.woke ? 1 : 0
                                transform: Translate { y: lkPrev.woke ? 0 : 14; Behavior on y { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } } }
                                Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
                                UserFace { anchors.horizontalCenter: parent.horizontalCenter; size: Math.round(88 * lkPrev.s); onPhoto: true; opacity: lkPrev.height - 40 * lkPrev.s - lkWho.height > lkFace.bottomEdge ? 1 : 0 }
                                Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Prefs.shownName; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 200; height: 26; radius: 13; color: Theme.menuSmoke; border.width: 1; border.color: Theme.innerBorder
                                    Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; themeName: "system-lock-screen-symbolic"; size: 12 }
                                    Txt { x: 28; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 36; text: "Contraseña"; font.pixelSize: 11; color: Theme.textSecondary; elide: Text.ElideRight }
                                }
                            }
                        }
                        SegTabs { width: parent.width; model: ["En reposo", "Al mover el mouse"]; current: lkPrev.woke ? 1 : 0; onPicked: i => lkPrev.woke = i === 1 }
                        Txt { width: parent.width; text: "Arrastra la hora para cambiar su posición. Haz doble clic para restablecerla."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap }
                        Flow {
                            width: parent.width; spacing: Theme.space2
                            GlassButton { themeIcon: "view-reveal-symbolic"; text: "Vista previa"; onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellDir + "/shell.qml", "ipc", "call", "lock", "preview"]) }
                            GlassButton { themeIcon: "system-lock-screen-symbolic"; text: "Bloquear ahora"; onClicked: Quickshell.execDetached(["anura-bloquear"]) }
                            GlassButton { themeIcon: "edit-undo-symbolic"; text: "Diseño original"; enabled: lk.touched; opacity: enabled ? 1 : 0.4; onClicked: lk.restore() }
                        }
                    }
                    Column {
                        id: lkSet
                        width: lk.wide ? lkTop.width * 0.46 - lkTop.spacing : win.column(lkTop.width); spacing: Theme.space3
                        // tipografía del reloj: cada opción se muestra escrita en su letra
                        Label { text: "Reloj"; topPadding: 0 }
                        Row {
                            id: ckRow
                            width: parent.width; spacing: Theme.space2
                            Repeater {
                                model: ["inter", "fina", "serif", "redonda", "geometrica"]
                                PickTile {
                                    id: ckTile
                                    required property string modelData
                                    readonly property var st: Prefs.lockClocks[modelData]
                                    width: (ckRow.width - ckRow.spacing * 4) / 5; height: 80
                                    title: st.n; on: Prefs.lockClock === modelData
                                    onPicked: { Prefs.set("lockWeight", 0); Prefs.set("lockClock", modelData) }
                                    Txt { anchors { centerIn: parent; verticalCenterOffset: 4 } width: implicitWidth; text: "09:41"
                                          font.family: ckTile.st.f; font.weight: ckTile.st.w; font.pixelSize: Math.min(28, ckTile.width * 0.27) }
                                }
                            }
                        }
                        Row {
                            spacing: Theme.space2
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 70; text: "Color"; color: Theme.textSecondary }
                            Repeater {
                                model: ["", "#BFDBFE", "#A5F3FC", "#A7F3D0", "#FDE68A", "#FECACA"]
                                Rectangle {
                                    id: toneDot
                                    required property string modelData
                                    required property int index
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28; height: 28; radius: 14
                                    color: modelData || "white"
                                    border.width: Prefs.lockTone === modelData ? 3 : 1; border.color: Prefs.lockTone === modelData ? Theme.accentPurple : Theme.innerBorder
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.set("lockTone", toneDot.modelData) }
                                    KeyArea { name: "Color del reloj " + (["blanco", "zafiro", "cian", "verde", "ámbar", "coral"][toneDot.index] ?? ""); role: Accessible.RadioButton; checked: Prefs.lockTone === toneDot.modelData; onActivated: Prefs.set("lockTone", toneDot.modelData) }
                                }
                            }
                        }
                        Row {
                            spacing: Theme.space2
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 70; text: "Acabado"; color: Theme.textSecondary }
                            GlassButton { text: "Sólido"; accent: !Prefs.lockGlass; onClicked: Prefs.set("lockGlass", false) }
                            GlassButton { text: "Cristal"; accent: Prefs.lockGlass; onClicked: Prefs.set("lockGlass", true) }
                        }
                        SliderRow { title: "Tamaño"; value: Math.round(Prefs.lockScale * 100); from: 50; to: 160; suffix: " %"; onMoved: v => Prefs.set("lockScale", Math.round(v / 5) / 20) }
                        SliderRow { title: "Grosor"; minLabel: "Fino"; maxLabel: "Grueso"; value: Prefs.lockWeight || Prefs.lockClockStyle.w; from: 100; to: 900; onMoved: v => Prefs.set("lockWeight", Math.round(v / 100) * 100) }
                        SliderRow { title: "Brillo"; value: Math.round(Prefs.lockBright * 100); from: 30; to: 100; suffix: " %"; onMoved: v => Prefs.set("lockBright", Math.round(v) / 100) }
                    }
                }
                Grid {
                    id: lkMore
                    width: parent.width; columns: lk.wide ? 2 : 1; spacing: Theme.space3
                    readonly property real cw: columns === 2 ? (width - spacing) / 2 : win.column(width)
                    ToggleRow { width: lkMore.cw; title: "Dígitos altos"; sub: "La hora se estira hacia arriba"; checked: Prefs.lockTall; onToggled: on => Prefs.set("lockTall", on) }
                    ToggleRow { width: lkMore.cw; title: "Fecha corta"; sub: "«" + Clock.date + "» en vez de «" + Clock.longDate + "»"; checked: Prefs.lockShortDate; onToggled: on => Prefs.set("lockShortDate", on) }
                    ToggleRow { width: lkMore.cw; title: "Efecto profundidad"; sub: Depth.status; checked: Prefs.clockDepth; onToggled: on => Prefs.set("clockDepth", on) }
                    ToggleRow { width: lkMore.cw; visible: Prefs.clockDepth; title: "Priorizar al personaje"; sub: "El personaje se muestra siempre delante del reloj, aunque cubra los números"; checked: Prefs.depthAlways; onToggled: on => Prefs.set("depthAlways", on) }
                    ToggleRow { width: lkMore.cw; title: "Fondo de álbum al ampliar la carátula"; sub: "Aplica los colores de la carátula a toda la pantalla"; checked: Prefs.lockAlbum; onToggled: on => Prefs.set("lockAlbum", on) }
                    ToggleRow { width: lkMore.cw; title: "Bloqueo clásico"; sub: "Versión simple, sin música, letras de canciones ni notificaciones"; checked: Prefs.lockClassic; onToggled: on => Prefs.set("lockClassic", on) }
                }
                Row {
                    visible: Prefs.clockDepth
                    spacing: Theme.space3
                    GlassButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Depth.downloading ? "Cancelar · " + Depth.progress + " %" : Depth.hasBig ? "Quitar el recorte mejorado" : "Mejorar recorte (168 MB)"
                        onClicked: Depth.downloading ? Depth.cancel() : Depth.hasBig ? Depth.removeBig() : Depth.improve()
                    }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                          text: Depth.hasBig ? "Mayor detalle en personajes de anime" : "Opcional. Mejora el detalle en personajes de anime" }
                }
                Label { text: "Notificaciones en el bloqueo" }
                Row {
                    id: ntPick
                    width: win.column(parent.width); spacing: Theme.space3
                    Repeater {
                        model: [["todo", "Mostrar el contenido", "Visible sin desbloquear"], ["privado", "Solo la app", "Oculta el contenido del mensaje"], ["no", "Ocultar", "No aparece nada"]]
                        PickTile {
                            id: nk
                            required property var modelData
                            width: (ntPick.width - ntPick.spacing * 2) / 3; height: 124
                            title: modelData[1]; sub: modelData[2]
                            on: Prefs.lockNotifs === modelData[0]; onPicked: Prefs.set("lockNotifs", modelData[0])
                            Rectangle {
                                anchors { centerIn: parent; verticalCenterOffset: 4 }
                                width: Math.min(172, parent.width - 24); height: 38; radius: 12
                                color: nk.modelData[0] === "no" ? "transparent" : Qt.alpha(Theme.textPrimary, 0.1); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.2)
                                Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; themeName: nk.modelData[0] === "no" ? "notifications-disabled-symbolic" : "notifications-symbolic"; size: 14; opacity: nk.modelData[0] === "no" ? 0.5 : 1 }
                                Column {
                                    visible: nk.modelData[0] !== "no"
                                    x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; spacing: 4
                                    Txt { width: parent.width; text: nk.modelData[0] === "todo" ? "Camila" : "Mensajes"; font.pixelSize: 10; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Txt { visible: nk.modelData[0] === "todo"; width: parent.width; text: "¿Nos vemos a las 8?"; font.pixelSize: 9; elide: Text.ElideRight }
                                    Rectangle { visible: nk.modelData[0] === "privado"; width: parent.width * 0.75; height: 6; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.25) }
                                }
                            }
                        }
                    }
                }
                Label { text: "Al encender el equipo" }
                ToggleRow {
                    width: win.column(parent.width)
                    enabled: win.sysReady && !autoRun.running
                    title: "Iniciar sesión automáticamente"
                    sub: "Entra al escritorio sin escribir tu contraseña. Cualquiera que encienda el equipo podrá usarlo. Las apps que guardan claves, como los navegadores, pueden pedirte la contraseña una vez"
                    checked: win.autoLogin
                    onToggled: on => { autoRun.before = win.autoLogin; win.autoLogin = on; autoRun.command = ["pkexec", "/usr/bin/ribbit", "autologin", on ? "on" : "off"]; autoRun.running = true }
                }
                Label { text: "Por inactividad" }
                // qué pasa y en qué orden, según lo elegido abajo
                Rectangle {
                    id: idle
                    width: win.column(parent.width); height: 96; radius: Theme.radiusMd; color: Theme.cardFill
                    readonly property var mins: ({ lock: Prefs.lockMinutes, off: Prefs.screenOffMinutes, sleep: Prefs.suspendMinutes })
                    readonly property real cell: (width - Theme.space4 * 2) / 4
                    function say(m) { return m === 0 ? "Nunca" : m < 60 ? "A los " + m + " min" : m === 60 ? "En 1 hora" : "En " + m / 60 + " horas" }
                    function rank(k) {
                        const all = ["lock", "off", "sleep"], v = x => mins[x] || 100000
                        return 1 + all.filter(o => v(o) < v(k) || (v(o) === v(k) && all.indexOf(o) < all.indexOf(k))).length
                    }
                    Rectangle { x: Theme.space4 + idle.cell / 2; y: 35; width: idle.cell * 3; height: 2; color: Qt.alpha(Theme.textPrimary, 0.15) }
                    Repeater {
                        model: [["now", "Sin actividad", "input-mouse-symbolic"], ["lock", "Se bloquea", "system-lock-screen-symbolic"], ["off", "La pantalla se apaga", "video-display-symbolic"], ["sleep", "Se suspende", "weather-clear-night-symbolic"]]
                        Item {
                            id: stp
                            required property var modelData
                            readonly property bool never: modelData[0] !== "now" && idle.mins[modelData[0]] === 0
                            x: Theme.space4 + idle.cell * (modelData[0] === "now" ? 0 : idle.rank(modelData[0])); width: idle.cell; height: idle.height
                            Behavior on x { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 36; height: 36; radius: 18
                                color: stp.never || stp.modelData[0] === "now" ? Qt.tint(Qt.alpha(Theme.glassBase, 1), Qt.alpha(Theme.textPrimary, 0.12)) : Theme.accentSolid
                                Icon { anchors.centerIn: parent; themeName: stp.modelData[2]; size: 16; tinted: true; color: stp.never || stp.modelData[0] === "now" ? Theme.textSecondary : "white" }
                            }
                            Txt { y: 58; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: stp.modelData[1]; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold; color: stp.never ? Theme.textSecondary : Theme.textPrimary }
                            Txt { y: 74; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: stp.modelData[0] === "now" ? "Ahora" : idle.say(idle.mins[stp.modelData[0]]); font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
                        }
                    }
                }
                SliderRow { width: win.column(parent.width); title: "Bloquear tras inactividad"; value: Prefs.lockMinutes; from: 1; to: 60; suffix: " min"; onMoved: v => Prefs.set("lockMinutes", Math.round(v)) }
                Row {
                    spacing: Theme.space2
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: 170; text: "Apagar la pantalla tras"; color: Theme.textSecondary; elide: Text.ElideRight }
                    Repeater {
                        model: [[5, "5 min"], [11, "11 min"], [20, "20 min"], [60, "1 hora"], [0, "Nunca"]]
                        GlassButton { required property var modelData; text: modelData[1]; accent: Prefs.screenOffMinutes === modelData[0]; onClicked: Prefs.set("screenOffMinutes", modelData[0]) }
                    }
                }
                Row {
                    spacing: Theme.space2
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: 170; text: "Suspender tras"; color: Theme.textSecondary; elide: Text.ElideRight }
                    Repeater {
                        model: [[15, "15 min"], [30, "30 min"], [60, "1 hora"], [120, "2 horas"], [0, "Nunca"]]
                        GlassButton { required property var modelData; text: modelData[1]; accent: Prefs.suspendMinutes === modelData[0]; onClicked: Prefs.set("suspendMinutes", modelData[0]) }
                    }
                }
            }

            // ════ Barra de tareas ════
            Column {
                id: bp
                visible: win.page === "barra"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space4
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - spacing) / 2 : win.column(width)
                SectionTitle { title: "Barra de tareas"; sub: "Configura la barra superior y el dock." }
                // en vivo sobre tu fondo: sigue cada ajuste de abajo
                ClippingRectangle {
                    id: barPrev
                    width: bp.wide ? parent.width : bp.cw; height: 210
                    radius: Theme.radiusLg; color: "transparent"
                    Image { width: barPrev.width; height: barPrev.height; source: Paths.url(Wallpaper.source); sourceSize.width: 1400; fillMode: Image.PreserveAspectCrop }
                    readonly property string clockText: {
                        const d = Clock.now
                        let h = d.getHours(); const m = ("0" + d.getMinutes()).slice(-2)
                        let suf = ""
                        if (Prefs.clock12h) { suf = h < 12 ? " a. m." : " p. m."; h = h % 12 || 12 }
                        else h = ("0" + h).slice(-2)
                        return h + ":" + m + (Prefs.clockSeconds ? ":" + ("0" + d.getSeconds()).slice(-2) : "") + suf
                    }
                    component Pill: Rectangle { y: 12; height: 28; radius: 14; color: Theme.menuSmoke; border.width: 1; border.color: Theme.innerBorder }
                    Pill {
                        x: 12; width: lRow.implicitWidth + 24
                        Behavior on width { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast } }
                        Row { id: lRow; anchors.centerIn: parent; spacing: 6
                            AnuraLogo { width: 12; height: 12; anchors.verticalCenter: parent.verticalCenter }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "AnuraOS"; font.pixelSize: 11; font.weight: Font.DemiBold }
                            Txt { anchors.verticalCenter: parent.verticalCenter; visible: Prefs.showActiveApp; width: implicitWidth; text: "Personalizar"; font.pixelSize: 11; color: Theme.textSecondary }
                        }
                    }
                    Pill {
                        visible: !(Desk.hideIslandClock && Desk.has("clock"))
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: cTxt.implicitWidth + 28
                        Txt { id: cTxt; anchors.centerIn: parent; width: implicitWidth; text: barPrev.clockText; font.pixelSize: 11; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    }
                    Pill {
                        anchors { right: parent.right; rightMargin: 12 } width: rRow.implicitWidth + 24
                        Behavior on width { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast } }
                        Row { id: rRow; anchors.centerIn: parent; spacing: 9
                            Rectangle { visible: Prefs.barPerf; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: "transparent"; border.width: 2; border.color: Theme.success }
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "network-wireless-symbolic"; size: 12 }
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "audio-volume-high-symbolic"; size: 12 }
                            Row { anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "battery-good-symbolic"; size: 12 }
                                Txt { anchors.verticalCenter: parent.verticalCenter; visible: Prefs.batteryPercent; width: implicitWidth; text: "80%"; font.pixelSize: 10; font.weight: Font.DemiBold } }
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "system-shutdown-symbolic"; size: 12 }
                        }
                    }
                    // el dock cambia de tamaño y, si se oculta, queda solo su borde asomado
                    Rectangle {
                        id: dkPrev
                        readonly property real s: ({ chico: 0.85, grande: 1.15 })[Prefs.dockSize] ?? 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: dkRow.implicitWidth + 20 * s; height: 46 * s; radius: height / 2.4
                        y: Prefs.dockAutoHide ? barPrev.height - 6 : barPrev.height - height - 10
                        Behavior on y { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                        Behavior on height { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast } }
                        color: Prefs.blurDock ? Theme.menuSmoke : Qt.alpha(Theme.glassBase, 1); border.width: 1; border.color: Theme.innerBorder
                        Row { id: dkRow; anchors.centerIn: parent; spacing: 8 * dkPrev.s
                            Repeater { model: ["librewolf", "anura-archivos", "anura-terminal", "steam", "anura-tienda"]
                                Icon { required property string modelData; anchors.verticalCenter: parent.verticalCenter; themeName: modelData; size: Math.round(30 * dkPrev.s) } }
                            Icon { visible: Prefs.dockTrash; anchors.verticalCenter: parent.verticalCenter; themeName: "user-trash"; size: Math.round(30 * dkPrev.s) } }
                    }
                }
                Grid {
                    width: parent.width; columns: bp.wide ? 2 : 1; spacing: bp.spacing
                    Column {
                        width: bp.cw; spacing: Theme.space3
                        Label { text: "Arriba" }
                        ToggleRow { title: "Hora en la barra"; sub: "Se muestra en el centro. Puedes ocultarla si usas el widget de reloj"; checked: !Desk.hideIslandClock; onToggled: on => Desk.setHideIslandClock(!on) }
                        Row {
                            id: fmtRow
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [[false, "15:05", "24 horas"], [true, "3:05 p. m.", "12 horas"]]
                                PickTile {
                                    id: fm
                                    required property var modelData
                                    width: (fmtRow.width - fmtRow.spacing) / 2; height: 84
                                    title: "Reloj de " + modelData[2]; on: Prefs.clock12h === modelData[0]; onPicked: Prefs.set("clock12h", modelData[0])
                                    Txt { anchors { centerIn: parent; verticalCenterOffset: 4 } width: implicitWidth; text: fm.modelData[1]; font.pixelSize: 24; font.weight: Font.DemiBold }
                                }
                            }
                        }
                        ToggleRow { title: "Segundos en el reloj"; sub: "Muestra 15:05:42 en lugar de 15:05"; checked: Prefs.clockSeconds; onToggled: on => Prefs.set("clockSeconds", on) }
                        ToggleRow { title: "Nombre de la app activa"; sub: "Se muestra en la esquina superior izquierda, junto a AnuraOS"; checked: Prefs.showActiveApp; onToggled: on => Prefs.set("showActiveApp", on) }
                        ToggleRow { title: "Aros de rendimiento"; sub: "Muestra el uso de CPU y la temperatura en la isla derecha"; checked: Prefs.barPerf; onToggled: on => Prefs.set("barPerf", on) }
                        ToggleRow { title: "Porcentaje de batería"; sub: "Se muestra junto al ícono de la batería"; checked: Prefs.batteryPercent; onToggled: on => Prefs.set("batteryPercent", on) }
                        ToggleRow { title: "Abrir el menú Inicio con la esquina"; sub: "Lleva el puntero a la esquina superior izquierda para abrirlo"; checked: Prefs.hotCorner; onToggled: on => Prefs.set("hotCorner", on) }
                    }
                    Column {
                        width: bp.cw; spacing: Theme.space3
                        Label { text: "Tamaño del dock" }
                        Row {
                            id: szRow
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [["chico", "Chico", 0.75], ["normal", "Normal", 1], ["grande", "Grande", 1.3]]
                                PickTile {
                                    id: sz
                                    required property var modelData
                                    width: (szRow.width - szRow.spacing * 2) / 3; height: 96
                                    title: modelData[1]; on: Prefs.dockSize === modelData[0]; onPicked: Prefs.set("dockSize", modelData[0])
                                    Rectangle {
                                        anchors { centerIn: parent; verticalCenterOffset: 4 }
                                        width: 84 * sz.modelData[2]; height: 24 * sz.modelData[2]; radius: height / 2.4; color: Qt.alpha(Theme.textPrimary, 0.1); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.25)
                                        Row { anchors.centerIn: parent; spacing: 4 * sz.modelData[2]
                                            Repeater { model: 4; Rectangle { required property int index; width: 14 * sz.modelData[2]; height: width; radius: width / 3.5; color: index === 0 ? Theme.accentPurple : Qt.alpha(Theme.textPrimary, 0.3) } } }
                                    }
                                }
                            }
                        }
                        ToggleRow { title: "Ocultar el dock siempre"; sub: "Mostrar al acercar el puntero al borde inferior"; checked: Prefs.dockAutoHide; onToggled: on => Prefs.set("dockAutoHide", on) }
                        ToggleRow { title: "Blur del dock"; sub: "Difumina el fondo detrás del dock"; checked: Prefs.blurDock; onToggled: on => Prefs.set("blurDock", on) }
                        ToggleRow { title: "Papelera en el dock"; sub: "Se muestra al final del dock en lugar del escritorio"; checked: Prefs.dockTrash; onToggled: on => Prefs.set("dockTrash", on) }
                        // quitó o movió apps: volver al orden de fábrica
                        GlassButton { themeIcon: "edit-undo-symbolic"; text: "Restablecer el orden y las apps del dock"; enabled: Pins.custom; opacity: enabled ? 1 : 0.4; onClicked: Pins.reset() }
                    }
                }
            }

            // ════ Ribbit ════
            Column {
                id: rb
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "ribbit"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Ribbit"; sub: "Asistente de AnuraOS. Tus conversaciones, tu voz y tus archivos permanecen en este equipo." }
                // él mismo, con cosas para pedirle: abren su panel y ya van escritas
                Rectangle {
                    width: rb.wide ? parent.width : rb.cw; height: Math.max(128, helloCol.implicitHeight + Theme.space4 * 2)
                    radius: Theme.radiusMd; color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                    RibbitOrb {
                        id: helloOrb
                        anchors { left: parent.left; leftMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        size: 88; interactive: true; state: Ribbit.orbState; still: !win.visible || win.page !== "ribbit"
                    }
                    Column {
                        id: helloCol
                        anchors { left: helloOrb.right; leftMargin: Theme.space4; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space2
                        Txt { width: parent.width; text: "¿En qué te ayudo?"; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
                        Txt { width: parent.width; text: "Ábrelo con Super + A o desde el dock. Selecciona una sugerencia para probarla."; color: Theme.textSecondary; elide: Text.ElideRight }
                        Flow {
                            width: parent.width; spacing: Theme.space2
                            GlassButton { height: 32; accent: true; text: "Hablar con Ribbit"; onClicked: Overlays.open("ribbit-panel") }
                            GlassButton { height: 32; themeIcon: "view-reveal-symbolic"; text: "Ver la presentación"; onClicked: Overlays.open("ribbit-welcome") }
                        }
                    }
                }
                Grid {
                    width: parent.width; columns: rb.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: rb.cw; spacing: Theme.space3
                        Label { text: "Funciones disponibles"; topPadding: 0 }
                        // las mismas frases de un toque de su panel, por temas
                        Repeater {
                            model: RibbitActions.groups
                            Rectangle {
                                id: ask
                                required property var modelData
                                width: rb.cw; height: askCol.implicitHeight + Theme.space3 * 2
                                radius: Theme.radiusMd; color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                                Column {
                                    id: askCol
                                    x: Theme.space4; y: Theme.space3; width: parent.width - Theme.space4 * 2; spacing: Theme.space2
                                    Txt { width: parent.width; text: ask.modelData.n; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Flow {
                                        width: parent.width; spacing: Theme.space2
                                        Repeater {
                                            model: ask.modelData.l.filter(p => SystemStatus.hasBattery || !/batería/.test(p[0]))
                                            GlassButton { required property var modelData; height: 32; themeIcon: modelData[1]; text: modelData[0]; onClicked: { Overlays.open("ribbit-panel"); Ribbit.send(modelData[0]) } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Column {
                        width: rb.cw; spacing: Theme.space3
                        Label { text: "Personalidad"; topPadding: 0 }
                        ToggleRow { title: "Bailar con la música"; sub: "Sigue el ritmo de la música. Se desactiva en Modo Juego y Modo Ligero"; checked: Prefs.ribbitDance; onToggled: on => Prefs.set("ribbitDance", on) }
                        ToggleRow { title: "Guardar las conversaciones"; sub: "Conserva las últimas 30 conversaciones en su panel"; checked: Prefs.ribbitHistory; onToggled: on => Prefs.set("ribbitHistory", on) }
                        Row {
                            visible: Chats.list.length > 0
                            spacing: Theme.space2
                            GlassButton {
                                id: ribbitWipe
                                property bool sure: false
                                text: sure ? "Selecciona de nuevo para borrarlas" : Chats.list.length === 1 ? "Borrar la conversación guardada" : "Borrar las " + Chats.list.length + " conversaciones"
                                onClicked: if (sure) { sure = false; Chats.wipe() } else { sure = true; ribbitUnsure.restart() }
                                Timer { id: ribbitUnsure; interval: 4000; onTriggered: ribbitWipe.sure = false }
                            }
                        }
                        Label { text: "Micrófono" }
                        Txt {
                            width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary
                            text: Voice.canHear ? "Selecciona el micrófono en el panel o presiona Super+Ctrl+A. El audio se procesa en este equipo y no se guarda."
                                                : "El reconocimiento de voz requiere un modelo que funciona sin conexión. Se descarga una sola vez."
                        }
                        Row {
                            spacing: Theme.space2
                            Repeater {
                                model: [["base", "Rápido · 60 MB"], ["precisa", "Mayor precisión · 190 MB"]]
                                GlassButton {
                                    required property var modelData
                                    text: Voice.preparing ? "Instalando…" : modelData[1]; accent: Voice.canHear && Voice.model === modelData[0]
                                    enabled: !Voice.preparing
                                    onClicked: if (Voice.model !== modelData[0] || !Voice.canHear) Voice.prepare(modelData[0])
                                }
                            }
                        }
                    }
                }
            }

            // ════ Menú Inicio ════
            Column {
                id: mi
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "inicio"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Menú Inicio"; sub: "Se abre con el logotipo de AnuraOS o con la tecla Super (Windows)." }
                Grid {
                    width: parent.width; columns: mi.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: mi.cw; spacing: Theme.space3
                        Label { text: "Búsquedas disponibles"; topPadding: 0 }
                        Txt { width: parent.width; text: "También permite estas búsquedas. Selecciona un ejemplo para probarlo."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
                        Repeater {
                            model: [["accessories-calculator-symbolic", "15% de 89900", "Operaciones y porcentajes"], ["view-refresh-symbolic", "10 millas a km", "Conversión de medidas, peso y temperatura"],
                                    ["alarm-symbolic", "temporizador 10 min", "Notificación al finalizar el tiempo"], ["folder-symbolic", "~/Descargas", "Acceso a carpetas"],
                                    ["system-software-install-symbolic", "photoshop", "Alternativas a programas de Windows"], ["system-shutdown-symbolic", "apagar", "Acciones del sistema, como apagar, Wi-Fi o sonido"]]
                            Rectangle {
                                id: ex
                                required property var modelData
                                function go() { Overlays.typed = modelData[1]; win.visible = false; Overlays.open("launcher") }
                                width: mi.cw; height: 60; radius: Theme.radiusMd
                                color: exA.containsMouse ? Theme.hoverTint : Theme.cardFill; border.width: 1; border.color: exA.containsMouse ? Theme.accentPurple : Theme.innerBorder
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: ex.modelData[0]; size: 20 }
                                Column {
                                    x: 48; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 88; spacing: 1
                                    Txt { width: parent.width; text: ex.modelData[1]; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Txt { width: parent.width; text: ex.modelData[2]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                                }
                                Icon { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } themeName: "go-next-symbolic"; size: 14; opacity: exA.containsMouse ? 1 : 0.4 }
                                MouseArea { id: exA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ex.go() }
                                KeyArea { radius: ex.radius; name: "Probar " + ex.modelData[1]; onActivated: ex.go() }
                            }
                        }
                    }
                    Column {
                        width: mi.cw; spacing: Theme.space3
                        Label { text: "Formas de abrirlo"; topPadding: 0 }
                        // antes estos dos interruptores no hacían nada
                        ToggleRow { title: "Abrir con la tecla Super"; sub: "Si se desactiva, el menú se abre con Super + Espacio"; checked: Prefs.superLauncher; onToggled: on => Prefs.set("superLauncher", on) }
                        ToggleRow { title: "Preguntar a Ribbit con «?»"; sub: "Escribe ? seguido de tu pregunta en el buscador"; checked: Prefs.askWithQuestion; onToggled: on => Prefs.set("askWithQuestion", on) }
                        // atajos del lanzador dibujados como teclas
                        Rectangle {
                            width: parent.width; height: kcol.implicitHeight + Theme.space4 * 2
                            radius: Theme.radiusMd; color: Theme.surfaceHigh
                            border.width: 1; border.color: Theme.innerBorder
                            component Key: Rectangle {
                                property string label
                                width: Math.max(28, kt.implicitWidth + 16); height: 26; radius: 7
                                color: Theme.isDark ? Theme.menuSmoke : Theme.inkA(0.05); border.width: 1; border.color: Theme.innerBorder
                                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 } height: 3; radius: 6; color: Theme.pressTint }
                                Txt { id: kt; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; text: parent.label; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                            }
                            Column {
                                id: kcol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2
                                spacing: Theme.space3
                                Txt { text: "Atajos"; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                                Repeater {
                                    model: [[["Super"], "Abrir o cerrar el menú"], [["Super", "Espacio"], "Disponible aunque la tecla Super esté desactivada"], [["?"], "Al comienzo de la búsqueda, consulta a Ribbit"], [["Esc"], "Cerrar el menú"]]
                                    Row {
                                        required property var modelData
                                        spacing: Theme.space2
                                        Row { width: 150; spacing: 4
                                            Repeater { model: modelData[0]
                                                Row { required property string modelData; required property int index; spacing: 4
                                                    Txt { visible: index > 0; anchors.verticalCenter: parent.verticalCenter; text: "+"; color: Theme.textSecondary }
                                                    Key { label: modelData } } } }
                                        Txt { anchors.verticalCenter: parent.verticalCenter; width: kcol.width - 160; text: modelData[1]; color: Theme.textSecondary; elide: Text.ElideRight }
                                    }
                                }
                            }
                        }
                        Row {
                            spacing: Theme.space2
                            GlassButton { icon: "search"; text: "Abrir el menú Inicio"; onClicked: { win.visible = false; Overlays.open("launcher") } }
                            GlassButton {
                                themeIcon: "edit-clear-all-symbolic"; text: "Borrar Frecuentes"
                                visible: Object.keys(Prefs.launches).length > 0
                                onClicked: { Prefs.set("launches", {}); Notifs.toast("Frecuentes borradas", "El menú Inicio volverá a registrar las apps que más usas", "edit-clear-all-symbolic") }
                            }
                        }
                        // apps ocultas desde el lanzador (clic derecho › Ocultar)
                        Txt { visible: Prefs.hiddenApps.length > 0; width: parent.width; text: "Apps ocultas"; font.weight: Font.DemiBold; topPadding: Theme.space2 }
                        Repeater {
                            model: Prefs.hiddenApps
                            Rectangle {
                                required property string modelData
                                readonly property var entry: DesktopEntries.byId(modelData)
                                width: parent.width; height: 44; radius: Theme.radiusMd
                                color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                                Icon { id: hi; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: parent.entry ? parent.entry.icon : "application-x-executable"; size: 24 }
                                Txt { anchors { left: hi.right; leftMargin: Theme.space3; right: showBtn.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                      text: parent.entry ? parent.entry.name : parent.modelData; elide: Text.ElideRight }
                                GlassButton { id: showBtn; anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                                              height: 32
                                              text: "Mostrar"; onClicked: Prefs.set("hiddenApps", Prefs.hiddenApps.filter(x => x !== parent.modelData)) }
                            }
                        }
                    }
                }
            }

            // ════ Escritorio ════
            Column {
                id: ds
                visible: win.page === "escritorio"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                SectionTitle { title: "Escritorio"; sub: "Papelera, archivos, widgets y Actividades." }
                Grid {
                    width: parent.width; columns: ds.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: ds.cw; spacing: Theme.space3
                        Label { text: "Ubicación de la papelera"; topPadding: 0 }
                        Row {
                            id: trRow
                            width: parent.width; spacing: Theme.space3
                            readonly property string at: Prefs.dockTrash ? "dock" : Prefs.showTrash ? "desk" : "no"
                            Repeater {
                                model: [["desk", "En el escritorio"], ["dock", "En el dock"], ["no", "Oculta"]]
                                PickTile {
                                    id: tp
                                    required property var modelData
                                    width: (trRow.width - trRow.spacing * 2) / 3; height: 116
                                    title: modelData[1]; on: trRow.at === modelData[0]
                                    onPicked: { Prefs.set("dockTrash", modelData[0] === "dock"); if (modelData[0] !== "dock") Prefs.set("showTrash", modelData[0] === "desk") }
                                    Rectangle {
                                        anchors { centerIn: parent; verticalCenterOffset: 4 }
                                        width: 104; height: 60; radius: 8; color: Qt.alpha(Theme.textPrimary, 0.08); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.25)
                                        Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 } width: tp.modelData[0] === "dock" ? 58 : 46; height: 14; radius: 6; color: Qt.alpha(Theme.textPrimary, 0.18) }
                                        Icon { visible: tp.modelData[0] !== "no"; themeName: "user-trash-symbolic"; size: tp.modelData[0] === "dock" ? 10 : 16
                                               x: tp.modelData[0] === "dock" ? 66 : 8; y: tp.modelData[0] === "dock" ? 44 : 8 }
                                    }
                                }
                            }
                        }
                        // estado de la papelera: cuántos elementos y cuánto pesa, con acceso directo
                        Rectangle {
                            id: trashCard
                            width: parent.width; height: 64
                            radius: Theme.radiusMd; color: Theme.surfaceHigh
                            border.width: 1; border.color: Theme.innerBorder
                            property int items: 0
                            property string size: ""
                            function refresh() { trashProc.running = false; trashProc.running = true }
                            Component.onCompleted: refresh()
                            Connections { target: win; function onPageChanged() { if (win.page === "escritorio") trashCard.refresh() } }
                            Process {
                                id: trashProc
                                command: ["sh", "-c", 't="${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files"; n=$(ls -A "$t" 2>/dev/null | wc -l); s=$(du -sk "$t" 2>/dev/null | cut -f1); echo "$n $s"']
                                stdout: StdioCollector { onStreamFinished: { const p = text.trim().split(" "); trashCard.items = parseInt(p[0]) || 0; const kb = parseInt(p[1]) || 0
                                    trashCard.size = kb < 1024 ? kb + " KB" : kb < 1048576 ? (kb / 1024).toFixed(1).replace(".", ",") + " MB" : (kb / 1048576).toFixed(1).replace(".", ",") + " GB" } }
                            }
                            Rectangle {
                                anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                width: 40; height: 40; radius: 12
                                color: trashCard.items > 0 ? Qt.alpha(Theme.warning, 0.18) : Theme.hoverTint
                                Icon { anchors.centerIn: parent; size: 22; themeName: trashCard.items > 0 ? "user-trash-full-symbolic" : "user-trash-symbolic" }
                            }
                            Column {
                                anchors { left: parent.left; leftMargin: 64; right: trashBtns.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                Txt { width: parent.width; elide: Text.ElideRight; font.weight: Font.DemiBold
                                      text: trashCard.items === 0 ? "La papelera está vacía" : trashCard.items === 1 ? "1 elemento en la papelera" : trashCard.items + " elementos en la papelera" }
                                Txt { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                      text: trashCard.items === 0 ? "No hay elementos para restaurar ni eliminar" : "Ocupan " + trashCard.size }
                            }
                            Row {
                                id: trashBtns
                                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                spacing: Theme.space2
                                GlassButton { themeIcon: "folder-open-symbolic"; text: "Abrir"; onClicked: Quickshell.execDetached(["xdg-open", "trash:///"]) }
                                GlassButton {
                                    id: emptyBtn
                                    property bool sure: false          // borra de forma definitiva: pide un segundo clic
                                    visible: trashCard.items > 0; themeIcon: "edit-clear-all-symbolic"; text: sure ? "¿Seguro?" : "Vaciar"
                                    onClicked: if (!sure) { sure = true; unsure.restart() } else { sure = false; Notifs.emptyTrash(); trashLater.restart() }
                                    Timer { id: unsure; interval: 4000; onTriggered: emptyBtn.sure = false }
                                    Timer { id: trashLater; interval: 1500; onTriggered: trashCard.refresh() }
                                }
                            }
                        }
                        ToggleRow { title: "Vaciar la papelera automáticamente"; sub: "Elimina los archivos que lleven más de 30 días en la papelera"; checked: Prefs.trashAutoClean; onToggled: on => { Prefs.set("trashAutoClean", on); if (on) Avisos.cleanTrash() } }
                    }
                    Column {
                        width: ds.cw; spacing: Theme.space3
                        Label { text: "Archivos y widgets"; topPadding: 0 }
                        ToggleRow { title: "Archivos en el escritorio"; sub: "Muestra el contenido de la carpeta Escritorio"; checked: Prefs.showDesktopFiles; onToggled: on => Prefs.set("showDesktopFiles", on) }
                        ToggleRow { title: "Alinear los widgets"; sub: "Al soltar un widget, se alinea con los demás"; checked: Prefs.snapGrid; onToggled: on => Prefs.set("snapGrid", on) }
                        Flow {
                            width: parent.width; spacing: Theme.space2
                            GlassButton { themeIcon: "folder-open-symbolic"; text: "Abrir la carpeta Escritorio"; enabled: Desk.filesDir !== ""; onClicked: Quickshell.execDetached(["xdg-open", Desk.filesDir]) }
                            GlassButton { themeIcon: "view-grid-symbolic"; text: "Elegir widgets"; onClicked: win.page = "widgets" }
                        }
                    }
                }

                // Actividades: un conjunto de apps que se abren juntas en un escritorio libre (anura-actividad)
                Item { width: 1; height: Theme.space2 }
                Label { text: "Actividades" }
                Txt { width: parent.width; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                      text: "Abre un conjunto de apps en un escritorio vacío. En «Widgets» eliges cuáles se muestran con cada actividad." }
                Column {
                    id: acts
                    width: ds.wide ? parent.width : ds.cw; spacing: Theme.space3
                    property var list: []
                    property string confirmDel: ""
                    Timer { interval: 4000; running: acts.confirmDel !== ""; onTriggered: acts.confirmDel = "" }
                    function reload() { actList.running = true }
                    Component.onCompleted: reload()
                    Connections { target: win; function onPageChanged() { if (win.page === "escritorio") acts.reload() } }
                    Process {
                        id: actList
                        command: ["anura-actividad", "lista"]
                        stdout: StdioCollector { onStreamFinished: { try { acts.list = JSON.parse(text) } catch (e) { acts.list = [] } } }
                    }
                    Process {
                        id: actRun
                        property var queue: []       // un toque mientras corre la anterior espera su turno
                        function go(cmd) { queue.push(cmd); next() }
                        function next() { if (running || !queue.length) return; command = queue.shift(); running = true }
                        stderr: StdioCollector { onStreamFinished: if (text.trim()) Notifs.toast("Actividades", text.trim(), "dialog-warning-symbolic") }
                        onExited: code => { if (code === 0) acts.reload(); next() }
                    }
                    Grid {
                        id: actGrid
                        width: parent.width; columns: ds.wide ? 2 : 1; spacing: Theme.space3
                        readonly property real cw: (width - spacing * (columns - 1)) / columns
                        Repeater {
                            model: acts.list
                            Rectangle {
                                id: actRow
                                required property var modelData
                                width: actGrid.cw; height: 116; radius: Theme.radiusMd
                                color: actH.hovered ? Theme.hoverTint : Theme.cardFill
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                HoverHandler { id: actH }
                                // íconos de sus apps, y debajo del nombre cuáles son
                                Row {
                                    id: actIcons
                                    x: Theme.space3; y: Theme.space3; spacing: -8
                                    Repeater {
                                        model: actRow.modelData.apps.slice(0, 3)
                                        Rectangle {
                                            required property var modelData
                                            width: 32; height: 32; radius: 16; color: Theme.surfaceHighest
                                            border.width: 2; border.color: Theme.windowContent
                                            Icon { anchors.centerIn: parent; themeName: modelData.icono; size: 20 }
                                        }
                                    }
                                }
                                Column {
                                    x: actIcons.x + actIcons.width + Theme.space3; y: Theme.space3; width: parent.width - x - Theme.space3; spacing: 2
                                    Txt { width: parent.width; text: actRow.modelData.nombre; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                                          text: { const n = actRow.modelData.apps.map(a => a.nombre)
                                                  return n.length === 0 ? "Las apps de esta actividad no están instaladas" : n.length === 1 ? n[0] : n.slice(0, -1).join(", ") + " y " + n[n.length - 1] } }
                                }
                                Row {
                                    id: actBtns
                                    anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                                    spacing: Theme.space2
                                    // mesa de widgets que se pone al abrirla: un clic pasa a la siguiente
                                    GlassButton {
                                        themeIcon: "view-grid-symbolic"
                                        text: "Widgets: " + (actRow.modelData.perfil || "los de ahora")
                                        onClicked: {
                                            const l = [""].concat(Desk.profileNames), i = l.indexOf(actRow.modelData.perfil || "")
                                            actRun.go(["anura-actividad", "perfil", actRow.modelData.nombre, l[(i + 1) % l.length]])
                                        }
                                    }
                                    GlassButton { text: acts.confirmDel === actRow.modelData.nombre ? "¿Borrar?" : ""; themeIcon: "user-trash-symbolic"; label: "Borrar " + actRow.modelData.nombre; danger: acts.confirmDel === actRow.modelData.nombre
                                        onClicked: { if (acts.confirmDel !== actRow.modelData.nombre) { acts.confirmDel = actRow.modelData.nombre; return }
                                                     acts.confirmDel = ""; actRun.go(["anura-actividad", "borrar", actRow.modelData.nombre]) } }
                                    GlassButton { text: "Abrir"; primary: true; enabled: actRow.modelData.apps.length > 0
                                        onClicked: { Notifs.run(["anura-actividad", "abrir", actRow.modelData.nombre], null, ["No se pudo abrir «" + actRow.modelData.nombre + "»", "Inténtalo de nuevo", "dialog-warning-symbolic"]); Overlays.close() } }
                                }
                            }
                        }
                    }
                    Txt { visible: acts.list.length === 0; width: parent.width; text: "No hay actividades. Abre las apps que usas juntas y guárdalas aquí."; color: Theme.textSecondary; wrapMode: Text.WordWrap }
                    Row {
                        width: parent.width; spacing: Theme.space2
                        Rectangle {
                            width: parent.width - saveAct.width - Theme.space2; height: 40; radius: Theme.radiusMd; color: Theme.surfaceHigh
                            border.width: 1; border.color: actName.activeFocus ? Theme.accentPurple : Theme.innerBorder
                            TextInput {
                                id: actName
                                anchors.fill: parent; anchors.leftMargin: Theme.space3; anchors.rightMargin: Theme.space3
                                verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 30
                                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                                onAccepted: if (saveAct.enabled) saveAct.clicked()
                                Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: actName.text === "" && !actName.activeFocus
                                      text: "Nombre de la actividad con las apps abiertas"; color: Theme.textSecondary; opacity: 0.7 }
                            }
                        }
                        GlassButton {
                            id: saveAct
                            text: "Guardar"
                            themeIcon: "document-save-symbolic"
                            enabled: actName.text.trim() !== ""
                            // las apps abiertas en este escritorio (Personalizar no cuenta: no es una app con .desktop)
                            onClicked: { actRun.go(["anura-actividad", "guardar", actName.text.trim()]); actName.text = "" }
                        }
                    }
                }
            }

            // ════ Widgets ════
            Column {
                id: wpage
                visible: win.page === "widgets"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                property string hot: ""          // el que está bajo el puntero, para encontrarlo en el mapa
                SectionTitle { title: "Widgets"; sub: "Selecciona un widget para agregarlo o quitarlo del escritorio." }
                // tu escritorio en pequeño, con lo que se puede hacer con todos a la vez
                Rectangle {
                    width: parent.width; height: wmap.height + Theme.space3 * 2; radius: Theme.radiusMd; color: Theme.cardFill
                    DeskMap { id: wmap; x: Theme.space3; y: Theme.space3; width: Math.min(340, parent.width * 0.42); hot: wpage.hot }
                    Column {
                        anchors { left: wmap.right; leftMargin: Theme.space4; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space3
                        Column {
                            width: parent.width; spacing: 2
                            Txt { width: parent.width; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold
                                  text: Desk.widgets.length === 0 ? "No hay widgets" : Desk.widgets.length === 1 ? "1 widget en tu escritorio" : Desk.widgets.length + " widgets en tu escritorio" }
                            Txt { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                  text: "En el escritorio, arrástralos para moverlos, usa las esquinas para cambiar su tamaño o suelta uno sobre otro para apilarlos." }
                        }
                        Flow {
                            width: parent.width; spacing: Theme.space2
                            GlassButton { text: Desk.clean ? "Mostrar" : "Ocultar temporalmente"; themeIcon: Desk.clean ? "view-reveal-symbolic" : "view-conceal-symbolic"; enabled: Desk.widgets.length > 0; opacity: enabled ? 1 : 0.5; onClicked: Desk.clean = !Desk.clean }
                            GlassButton { text: "Ordenar"; themeIcon: "view-grid-symbolic"; enabled: Desk.widgets.length > 1; opacity: enabled ? 1 : 0.5; onClicked: Desk.tidy() }
                            GlassButton { text: "Quitar todos"; themeIcon: "list-remove-symbolic"; enabled: Desk.widgets.length > 0; opacity: enabled ? 1 : 0.5; onClicked: Desk.clearAll() }
                        }
                    }
                }
                Grid {
                    id: wgrid
                    columns: Math.max(3, Math.min(6, Math.floor((width + spacing) / 190))); spacing: Theme.space3; width: parent.width
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    Repeater {
                        model: Desk.catalog
                        WidgetTile {
                            required property var modelData
                            info: modelData; width: wgrid.cw
                            onHoveredChanged: if (hovered) wpage.hot = info.id; else if (wpage.hot === info.id) wpage.hot = ""
                            onPicked: if (on) Desk.takeOff(info.id); else Desk.toggle(info.id)
                        }
                    }
                }

                // ── Clima: ciudad elegida a mano (vacía = la de la conexión, que a veces apunta a otra) ──
                Item { width: 1; height: Theme.space3 }
                SectionTitle { title: "Ciudad del clima"; sub: "Se usa en el widget, el panel del reloj, la pantalla de bloqueo y el modo «Según el sol»." }
                Row {
                    width: parent.width; spacing: Theme.space2
                    Rectangle {
                        width: parent.width - saveCity.width - autoCity.width - Theme.space2 * 2; height: 40; radius: Theme.radiusMd; color: Theme.surfaceHigh
                        border.width: 1; border.color: cityIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                        TextInput {
                            id: cityIn
                            anchors.fill: parent; anchors.leftMargin: Theme.space3; anchors.rightMargin: Theme.space3
                            verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 60
                            color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                            text: Prefs.weatherCity
                            onAccepted: if (saveCity.enabled) saveCity.clicked()
                            Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: cityIn.text === "" && !cityIn.activeFocus
                                  text: "Ciudad y país (por ejemplo, Concepción, Chile)"; color: Theme.textSecondary; opacity: 0.7; elide: Text.ElideRight }
                        }
                    }
                    GlassButton {
                        id: saveCity
                        text: Weather.searching ? "Buscando…" : "Usar"; primary: true; opacity: enabled ? 1 : 0.5
                        enabled: !Weather.searching && cityIn.text.trim() !== "" && cityIn.text.trim() !== Prefs.weatherCity
                        onClicked: Weather.choose(cityIn.text.trim())
                    }
                    GlassButton { id: autoCity; text: "Automática"; opacity: enabled ? 1 : 0.5; enabled: Prefs.weatherCity !== "" && !Weather.searching; onClicked: { cityIn.text = ""; Weather.choose("") } }
                }
                Txt {
                    width: parent.width; font.pixelSize: Theme.labelSize; color: Weather.problem !== "" ? Theme.error : Theme.textSecondary
                    text: Weather.problem !== "" ? Weather.problem
                        : Weather.temp === "" ? "No hay datos del clima" : (Prefs.weatherCity === "" ? "Ubicación automática: " : "Encontrada: ") + Weather.where + " · " + Weather.temp
                    Component.onCompleted: Weather.refresh()
                }

                // ── Mesas: el conjunto completo guardado con un nombre ──
                Item { width: 1; height: Theme.space3 }
                SectionTitle { title: "Conjuntos de widgets"; sub: "Cambia todos los widgets a la vez o guarda la distribución actual." }
                Grid {
                    id: tables
                    columns: Math.max(3, Math.min(6, Math.floor((width + spacing) / 190))); spacing: Theme.space3; width: parent.width
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    Repeater {
                        model: Desk.profileNames
                        Rectangle {
                            id: tb
                            required property string modelData
                            readonly property bool own: Desk.profiles.some(p => p.name === modelData)
                            readonly property var data_: Desk.profile(modelData)
                            readonly property int count: data_ ? (data_.widgets ?? data_.ids ?? []).length : 0
                            width: tables.cw; height: tbMap.height + 58; radius: Theme.radiusMd
                            color: tbh.hovered || tbKey.activeFocus ? Theme.pressTint : Theme.hoverTint
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            border.width: 1; border.color: Theme.borderSpecular
                            scale: tbTap.pressed ? 0.97 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.press; easing.type: Easing.OutQuad } }
                            HoverHandler { id: tbh; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: tbTap; onTapped: Desk.useProfile(tb.modelData) }
                            KeyArea { id: tbKey; name: "Usar el conjunto " + tb.modelData; onActivated: Desk.useProfile(tb.modelData) }
                            DeskMap { id: tbMap; x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space2 * 2; profile: tb.data_ }
                            Column {
                                anchors { left: parent.left; leftMargin: Theme.space3; right: tbDel.visible ? tbDel.left : parent.right; rightMargin: Theme.space2; bottom: parent.bottom; bottomMargin: Theme.space2 }
                                Txt { width: parent.width; text: tb.modelData; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                                      text: tb.modelData === "Anterior" ? "Distribución anterior" : tb.count === 1 ? "1 widget" : tb.count + " widgets" }
                            }
                            GlassButton { id: tbDel; visible: tb.own; width: 30; height: 30; horizontalPadding: 0; themeIcon: "user-trash-symbolic"; label: "Borrar el conjunto " + tb.modelData
                                          anchors { right: parent.right; rightMargin: Theme.space2; bottom: parent.bottom; bottomMargin: Theme.space2 + 2 }
                                          onClicked: Desk.dropProfile(tb.modelData) }
                        }
                    }
                }
                Row {
                    width: parent.width; spacing: Theme.space2
                    Rectangle {
                        width: parent.width - saveTb.width - Theme.space2; height: 40; radius: Theme.radiusMd; color: Theme.surfaceHigh
                        border.width: 1; border.color: tbName.activeFocus ? Theme.accentPurple : Theme.innerBorder
                        TextInput {
                            id: tbName
                            anchors.fill: parent; anchors.leftMargin: Theme.space3; anchors.rightMargin: Theme.space3
                            verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 24
                            color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                            onAccepted: saveTb.clicked()
                            Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: tbName.text === ""; text: "Nombre del conjunto"; color: Theme.textSecondary; opacity: 0.7 }
                        }
                    }
                    GlassButton { id: saveTb; text: "Guardar la distribución actual"; themeIcon: "document-save-symbolic"; enabled: tbName.text.trim() !== "" && Desk.widgets.length > 0
                                  onClicked: { if (!enabled) return; Desk.saveProfile(tbName.text); tbName.text = "" } }
                }

                // ── Diseño: cómo se ve cada widget (estilo, letra y fondo), con vista previa ──
                Item { width: 1; height: Theme.space3 }
                SectionTitle { title: "Diseño"; sub: "Elige el estilo, la fuente y el fondo. Los cambios se aplican de inmediato." }
                // a qué widget se aplica
                Flow {
                    width: parent.width; spacing: Theme.space2
                    Repeater {
                        model: Desk.catalog.filter(c => Desk.has(c.id))
                        Rectangle {
                            required property var modelData
                            readonly property bool on: Desk.designTarget === modelData.id
                            width: tr.implicitWidth + Theme.space4 * 2; height: 36; radius: 18
                            color: on ? Theme.tonalContainer : th2.hovered ? Theme.hoverTint : "transparent"
                            border.width: on ? 0 : 1; border.color: Theme.innerBorder
                            Row { id: tr; anchors.centerIn: parent; spacing: Theme.space2
                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: parent.parent.modelData.icon; size: 16; color: parent.parent.on ? Theme.inkOnTonal : Theme.textPrimary }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: parent.parent.modelData.name; color: parent.parent.on ? Theme.inkOnTonal : Theme.textPrimary } }
                            HoverHandler { id: th2; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: Desk.designTarget = parent.modelData.id }
                        }
                    }
                }
                // vista previa sobre el fondo de pantalla
                Rectangle {
                    id: dprev
                    readonly property string tid: Desk.has(Desk.designTarget) ? Desk.designTarget : (Desk.widgets.length ? Desk.widgets[0].id : "clock")
                    readonly property string bg: Desk.bgOf(tid)
                    readonly property string ff: Desk.fontFamily(Desk.opt(tid, "font", "sistema"))
                    readonly property string st: Desk.opt("clock", "style", "normal")
                    width: parent.width; height: 260; radius: Theme.radiusLg; clip: true
                    color: Theme.surfaceHigh
                    Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 900; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 340
                        height: dprev.tid === "clock" ? ({ apilado: 250, analogico: 250, texto: 210 })[dprev.st] ?? 170 : 150
                        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        radius: Theme.radiusLg
                        color: Desk.cardTint(dprev.tid)
                        border.width: dprev.bg === "ninguno" ? 0 : 1; border.color: Theme.smokeBorder
                        ClockFace {
                            visible: dprev.tid === "clock"
                            live: false
                            // «Grande» no cabe a su tamaño en la vista previa: se muestra a escala
                            x: Theme.space6; y: Theme.space6; width: (parent.width - Theme.space6 * 2) / scale
                            scale: dprev.st === "grande" ? 0.6 : 1; transformOrigin: Item.TopLeft
                            st: dprev.st; fontFamily: dprev.ff
                            h12: Desk.opt("clock", "h12", Prefs.clock12h)
                            showDate: Desk.opt("clock", "date", true)
                            showBar: Desk.opt("clock", "bar", true)
                            tone: Desk.opt("clock", "tone", ""); edge: Desk.opt("clock", "edge", ""); glass: Desk.opt("clock", "mat", "solido") === "cristal"
                            showWeather: Desk.opt("clock", "weather", !Desk.has("weather"))
                        }
                        // otros widgets: una muestra de su título y texto con la letra elegida
                        Column {
                            visible: dprev.tid !== "clock"
                            x: Theme.space6; y: Theme.space6; width: parent.width - Theme.space6 * 2; spacing: Theme.space2
                            Txt { width: parent.width; font.family: dprev.ff; text: (Desk.info(dprev.tid) || {}).name || ""; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
                            Txt { width: parent.width; font.family: dprev.ff; text: "Vista previa del texto del widget"; color: Theme.textSecondary }
                            Txt { width: parent.width; font.family: dprev.ff; text: "0123456789"; font.pixelSize: 28; font.weight: Font.DemiBold }
                        }
                    }
                }
                // diseño del reloj
                Txt { visible: dprev.tid === "clock"; width: parent.width; text: "Diseño del reloj"; font.weight: Font.DemiBold }
                Flow {
                    visible: dprev.tid === "clock"
                    width: parent.width; spacing: Theme.space2
                    Repeater {
                        model: Desk.clockStyles
                        Column {
                            id: stTile
                            required property var modelData
                            readonly property bool on: dprev.st === modelData[0]
                            width: 68; spacing: Theme.space1
                            Rectangle {
                                width: 68; height: 64; radius: Theme.radiusMd
                                color: stTile.on ? Theme.tonalContainer : sth.hovered ? Theme.hoverTint : Theme.cardFill
                                border.width: stTile.on ? 0 : 1; border.color: Theme.innerBorder
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                Txt {
                                    visible: !stTile.modelData[4]
                                    anchors.centerIn: parent; width: parent.width - Theme.space2
                                    horizontalAlignment: Text.AlignHCenter
                                    textFormat: Text.StyledText; maximumLineCount: 2; lineHeight: 0.85
                                    text: stTile.modelData[2]
                                    font.family: dprev.ff
                                    font.pixelSize: stTile.modelData[2].indexOf("<br>") >= 0 ? 15 : 18
                                    font.weight: stTile.modelData[3] || Font.DemiBold
                                    color: stTile.on ? Theme.inkOnTonal : Theme.textPrimary
                                }
                                Icon { visible: !!stTile.modelData[4]; anchors.centerIn: parent; size: 26; themeName: stTile.modelData[4] || ""; color: stTile.on ? Theme.inkOnTonal : Theme.textPrimary }
                                HoverHandler { id: sth; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: Desk.setOpt("clock", "style", stTile.modelData[0]) }
                            }
                            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: stTile.modelData[1]; font.pixelSize: Theme.labelSize + 1; color: stTile.on ? Theme.textPrimary : Theme.textSecondary }
                        }
                    }
                }
                // letra
                Txt { width: parent.width; text: "Letra"; font.weight: Font.DemiBold }
                Flow {
                    width: parent.width; spacing: Theme.space3
                    Repeater {
                        model: Desk.fontChoices
                        Column {
                            id: fTile
                            required property var modelData
                            readonly property bool on: Desk.opt(dprev.tid, "font", "sistema") === modelData[0]
                            width: 80; spacing: Theme.space1
                            Rectangle {
                                width: 80; height: 64; radius: Theme.radiusMd
                                color: fTile.on ? Theme.tonalContainer : fth.hovered ? Theme.hoverTint : Theme.cardFill
                                border.width: fTile.on ? 0 : 1; border.color: Theme.innerBorder
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                Txt { anchors.centerIn: parent; width: implicitWidth; text: "12"; font.family: fTile.modelData[2]; font.pixelSize: 30; font.weight: Font.DemiBold
                                      color: fTile.on ? Theme.inkOnTonal : Theme.textPrimary }
                                HoverHandler { id: fth; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: Desk.setOpt(dprev.tid, "font", fTile.modelData[0]) }
                            }
                            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: fTile.modelData[1]; font.pixelSize: Theme.labelSize + 1; color: fTile.on ? Theme.textPrimary : Theme.textSecondary }
                        }
                    }
                }
                // fondo
                Txt { width: parent.width; text: "Fondo"; font.weight: Font.DemiBold }
                Flow {
                    width: parent.width; spacing: Theme.space3
                    Repeater {
                        model: Desk.bgChoices
                        Column {
                            id: bTile
                            required property var modelData
                            readonly property bool on: dprev.bg === modelData[0]
                            width: 96; spacing: Theme.space1
                            Rectangle {
                                width: 96; height: 64; radius: Theme.radiusMd; clip: true
                                color: "transparent"
                                border.width: bTile.on ? 2 : 1; border.color: bTile.on ? Theme.accentPurple : Theme.innerBorder
                                Image { anchors.fill: parent; anchors.margins: parent.border.width; source: Paths.url(Wallpaper.source); sourceSize.width: 200; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                // una mini tarjeta con ese fondo
                                Rectangle {
                                    anchors.centerIn: parent; width: 60; height: 36; radius: 8
                                    color: Desk.cardTint(dprev.tid, bTile.modelData[0])
                                    border.width: bTile.modelData[0] === "ninguno" ? 0 : 1; border.color: Theme.smokeBorder
                                    Txt { anchors.centerIn: parent; width: implicitWidth; text: "12:00"; font.weight: Font.DemiBold; color: "white" }
                                }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: { Desk.setOpt(dprev.tid, "alpha", -1); Desk.setOpt(dprev.tid, "bg", bTile.modelData[0]) } }
                            }
                            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: bTile.modelData[1]; font.pixelSize: Theme.labelSize + 1; color: bTile.on ? Theme.textPrimary : Theme.textSecondary }
                        }
                    }
                }
            }

            // ════ Notificaciones ════
            Column {
                id: nt
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "notificaciones"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Notificaciones"; sub: "Se muestran unos segundos y se guardan en el Centro de Control." }
                Grid {
                    width: parent.width; columns: nt.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: nt.cw; spacing: Theme.space3
                        Label { text: "Horario de las notificaciones"; topPadding: 0 }
                        Rectangle {
                            width: parent.width; height: dndCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd
                            color: Notifs.doNotDisturb ? Theme.tonalContainer : Theme.cardFill
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            Column {
                                id: dndCol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: Theme.space3
                                Item {
                                    width: parent.width; height: 40
                                    Rectangle {
                                        width: 40; height: 40; radius: 13; color: Notifs.doNotDisturb ? Theme.accentSolid : Qt.alpha(Theme.textPrimary, 0.08)
                                        Icon { anchors.centerIn: parent; themeName: Notifs.doNotDisturb ? "notifications-disabled-symbolic" : "preferences-system-notifications-symbolic"; size: 20; tinted: true; color: Notifs.doNotDisturb ? "white" : Theme.textPrimary }
                                    }
                                    Column {
                                        x: 40 + Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 60
                                        Txt { width: parent.width; text: "No molestar"; font.weight: Font.DemiBold }
                                        Txt { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                              text: !Notifs.doNotDisturb ? "Las notificaciones se guardan sin mostrarse" : Notifs.dndUntil > 0 ? "Hasta " + Clock.theHour(new Date(Notifs.dndUntil)) + ". Las notificaciones se guardan" : "Hasta que lo desactives. Las notificaciones se guardan" }
                                    }
                                    Switch { anchors { right: parent.right; verticalCenter: parent.verticalCenter } label: "No molestar"; checked: Notifs.doNotDisturb; onToggled: on => { Notifs.dndUntil = 0; Notifs.doNotDisturb = on } }
                                }
                                Row {
                                    spacing: Theme.space2
                                    Repeater {
                                        model: [[30, "30 min"], [60, "1 hora"], [120, "2 horas"], [0, "Hasta mañana"]]
                                        GlassButton { required property var modelData; height: 32; text: modelData[1]; label: "No molestar: " + modelData[1]; onClicked: if (modelData[0]) Notifs.dndFor(modelData[0]); else Notifs.dndTomorrow() }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            width: parent.width; height: quietCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd; color: Theme.cardFill
                            Column {
                                id: quietCol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: Theme.space4
                                Item {
                                    width: parent.width; height: 40
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60
                                        Txt { width: parent.width; text: "Silencio nocturno"; font.weight: Font.DemiBold }
                                        Txt { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                              text: Prefs.quietNights ? "De " + quiet.hh(quiet.a) + " a " + quiet.hh(quiet.b) + ", todos los días. Arrastra los extremos para ajustar el horario" : "Todos los días en el horario que elijas" }
                                    }
                                    Switch { anchors { right: parent.right; verticalCenter: parent.verticalCenter } label: "Silencio nocturno"; checked: Prefs.quietNights; onToggled: on => Prefs.set("quietNights", on) }
                                }
                                QuietBand { id: quiet; visible: Prefs.quietNights; width: parent.width; from: Prefs.quietFrom; to: Prefs.quietTo; onPicked: (a, b) => { Prefs.set("quietFrom", a); Prefs.set("quietTo", b) } }
                            }
                        }

                        Label { text: "Posición en pantalla" }
                        Row {
                            id: placeRow
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [["derecha", "Arriba a la derecha"], ["centro", "Arriba al centro"], ["abajo", "Abajo a la derecha"]]
                                PickTile {
                                    id: placeTile
                                    required property var modelData
                                    width: (placeRow.width - placeRow.spacing * 2) / 3; height: 132
                                    title: modelData[1]; on: Prefs.toastPlace === modelData[0]
                                    onPicked: { Prefs.set("toastPlace", modelData[0]); Notifs.toast("Se mostrarán aquí", "Vista previa de las notificaciones", "preferences-system-notifications-symbolic") }
                                    // la pantalla en chico: barra, dock y el aviso en su lugar
                                    Rectangle {
                                        id: mini
                                        anchors { centerIn: parent; verticalCenterOffset: 5 }
                                        width: 124; height: 70; radius: 8; color: Qt.alpha(Theme.textPrimary, 0.1); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.22)
                                        Rectangle { x: 5; y: 5; width: parent.width - 10; height: 5; radius: 2.5; color: Qt.alpha(Theme.textPrimary, 0.25) }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 12; width: 44; height: 7; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.25) }
                                        Rectangle {
                                            width: 42; height: 15; radius: 4; color: Theme.accentSolid
                                            x: placeTile.modelData[0] === "centro" ? (mini.width - width) / 2 : mini.width - width - 5
                                            y: placeTile.modelData[0] === "abajo" ? mini.height - height - 15 : 14
                                            Rectangle { x: 4; y: 4; width: 7; height: 7; radius: 2; color: "white" }
                                            Rectangle { x: 14; y: 5; width: 22; height: 2; radius: 1; color: "white" }
                                            Rectangle { x: 14; y: 9; width: 15; height: 2; radius: 1; color: "white"; opacity: 0.6 }
                                        }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 60; radius: Theme.radiusMd; color: Theme.cardFill
                            readonly property var opts: ["corto", "normal", "largo"]
                            Column {
                                x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - durTabs.width - Theme.space4 * 3
                                Txt { width: parent.width; text: "Duración en pantalla"; font.weight: Font.DemiBold }
                                Txt { width: parent.width; elide: Text.ElideRight; text: "Permanecen visibles con el puntero encima"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                            }
                            SegTabs { id: durTabs; width: 290; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                      model: ["3 segundos", "5 segundos", "12 segundos"]; current: Math.max(0, parent.opts.indexOf(Prefs.toastTime)); onPicked: i => Prefs.set("toastTime", parent.opts[i]) }
                        }
                        Rectangle {
                            width: parent.width; height: 60; radius: Theme.radiusMd; color: Theme.cardFill
                            Column {
                                x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44 - Theme.space4 * 3
                                Txt { width: parent.width; text: "Actualizaciones disponibles"; font.weight: Font.DemiBold }
                                Txt { width: parent.width; elide: Text.ElideRight; text: "Avisa una vez al día como máximo, nunca durante un juego"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                            }
                            Switch { anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } label: "Avisar de actualizaciones"; checked: Prefs.updateNotices; onToggled: on => Prefs.set("updateNotices", on) }
                        }
                    }
                    Column {
                        width: nt.cw; spacing: Theme.space3
                        Label { text: "Notificaciones por app"; topPadding: 0 }
                        Txt { visible: appMute.apps.length === 0; width: parent.width; text: "Las apps que envíen notificaciones aparecerán aquí"; color: Theme.textSecondary }
                        Grid {
                            id: appMute
                            readonly property var apps: Prefs.knownApps.concat(Prefs.mutedApps.filter(a => !Prefs.knownApps.includes(a)))
                            visible: apps.length > 0
                            width: parent.width; columns: width > 560 ? 2 : 1; spacing: Theme.space2
                            Repeater {
                                model: appMute.apps
                                Rectangle {
                                    id: am
                                    required property string modelData
                                    readonly property bool muted: Prefs.mutedApps.includes(modelData)
                                    width: (appMute.width - appMute.spacing * (appMute.columns - 1)) / appMute.columns; height: 56; radius: Theme.radiusMd; color: Theme.cardFill
                                    readonly property string icon: Notifs.iconOf({ appName: modelData })
                                    Icon { visible: am.icon !== ""; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 30; opacity: am.muted ? 0.4 : 1; themeName: am.icon }
                                    // sin ícono conocido, su inicial
                                    Rectangle {
                                        visible: am.icon === ""; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; radius: 9; color: Theme.accentSolid; opacity: am.muted ? 0.4 : 1
                                        Txt { anchors.centerIn: parent; width: implicitWidth; text: am.modelData.charAt(0).toUpperCase(); color: "white"; font.weight: Font.Bold }
                                    }
                                    Column {
                                        x: Theme.space3 * 2 + 30; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 44 - Theme.space4 - Theme.space2
                                        Txt { width: parent.width; elide: Text.ElideRight; text: am.modelData; font.weight: Font.DemiBold }
                                        Txt { width: parent.width; elide: Text.ElideRight; text: am.muted ? "Silenciada. Las notificaciones solo se guardan" : "Muestra notificaciones"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                                    }
                                    Switch { anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } label: "Notificaciones de " + am.modelData; checked: !am.muted; onToggled: Notifs.toggleMute(am.modelData) }
                                }
                            }
                        }
                        // las dos acciones lado a lado; borrar dice cuántas hay y se apaga si no queda ninguna
                        Row {
                            spacing: Theme.space2
                            GlassButton { themeIcon: "edit-clear-all-symbolic"; enabled: Notifs.count > 0; opacity: enabled ? 1 : 0.45
                                text: Notifs.count === 1 ? "Eliminar la notificación" : Notifs.count > 0 ? "Borrar las " + Notifs.count + " notificaciones" : "No hay notificaciones guardadas"; onClicked: { Notifs.clearAll(); Notifs.toast("Notificaciones eliminadas", "El Centro de Control no tiene notificaciones", "edit-clear-all-symbolic") } }
                            GlassButton { themeIcon: "preferences-system-notifications-symbolic"; text: "Probar notificación"; onClicked: Notifs.toast("Ejemplo de notificación", "Haz clic para abrirlo o arrástralo para quitarlo", "preferences-system-notifications-symbolic") }
                        }

                        // Tu celular: KDE Connect no viene en la ISO; se instala (unos 26 MB) y arranca solo si lo activas
                        Label { text: "Tu celular" }
                        Item {
                            id: phoneSet
                            width: parent.width; height: phoneTog.height
                            property bool installed: false
                            readonly property bool installing: StoreTask.busyId === "kdeconnect" || StoreTask.isQueued("kdeconnect")
                            function check() { phoneCheck.running = true }
                            Component.onCompleted: check()
                            Connections { target: StoreTask; function onFinished() { phoneSet.check() } }
                            Process { id: phoneCheck; command: ["anura-celular", "instalado"]; onExited: code => phoneSet.installed = code === 0 }
                            ToggleRow {
                                id: phoneTog
                                width: parent.width
                                icon: "phone-symbolic"
                                title: "Notificaciones del celular"
                                sub: StoreTask.busyId === "kdeconnect" ? "Instalando KDE Connect · " + Math.round(StoreTask.progress * 100) + " %"
                                   : phoneSet.installing ? "En espera en la Tienda"
                                   : Prefs.phone ? "Recibe sus notificaciones, consulta la batería y envía archivos. Instala KDE Connect en el celular y emparéjalo"
                                   : phoneSet.installed ? "Desactivado. No usa memoria ni red" : "Notificaciones y batería del celular. Al activarlo se instala KDE Connect (unos 26 MB)"
                                checked: Prefs.phone
                                onToggled: on => {
                                    if (!on) { Prefs.set("phone", false); return }
                                    if (phoneSet.installed) { Prefs.set("phone", true); return }
                                    StoreTask.installPhone()
                                }
                            }
                        }
                        ToggleRow {
                            icon: "phone-symbolic"
                            title: "Transferir archivos con un código QR"; sub: "Envía fotos, archivos y texto, y controla la música desde el celular sin instalar nada"
                            checked: Companion.connected
                            onToggled: on => { if (on) Overlays.open("companion"); else Companion.stop() }
                        }
                        Row {
                            visible: Prefs.phone && phoneSet.installed
                            spacing: Theme.space2
                            GlassButton { themeIcon: "phone-symbolic"; text: "Emparejar un celular"; onClicked: { Quickshell.execDetached(["kdeconnect-app"]); Overlays.close() } }
                        }
                    }
                }
            }

            // ════ Modos ════
            Column {
                visible: win.page === "modos"
                width: win.column(parent.width); height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Modos"; sub: "Ajustes rápidos para jugar, descansar la vista y mejorar el rendimiento." }
                Row {
                    id: modeRow
                    width: parent.width; spacing: Theme.space3
                    readonly property real cw: (width - spacing * 2) / 3
                    ModeCard { width: modeRow.cw; icon: "input-gaming-symbolic"; title: "Modo Juego"; sub: "Prioriza el juego y desactiva animaciones, blur y notificaciones"; on: SystemStatus.gameMode; onToggled: on => SystemStatus.setGameMode(on) }
                    ModeCard { width: modeRow.cw; icon: "power-profile-power-saver-symbolic"; title: "Modo Ligero"; sub: "Ventanas sólidas y sin animaciones para mejorar el rendimiento"; on: Prefs.lightMode; onToggled: on => Prefs.set("lightMode", on) }
                    ModeCard { width: modeRow.cw; icon: "night-light-symbolic"; title: "Luz nocturna"; sub: "Reduce la luz azul. La calidez se ajusta en Pantalla"; on: SystemStatus.nightLight; onToggled: on => SystemStatus.setNightLight(on) }
                }
                Label { text: "Al jugar" }
                ToggleRow { icon: "media-playlist-shuffle-symbolic"; title: "Modo Juego automático"; sub: "Se activa al abrir un juego y se desactiva al cerrarlo"; checked: Prefs.autoGameMode; onToggled: on => Prefs.set("autoGameMode", on) }
                ToggleRow {
                    icon: "media-playback-pause-symbolic"
                    title: "Pausar apps en segundo plano"; sub: "En Modo Juego, pausa las apps que no usas. Las llamadas, la música y las descargas continúan"
                    checked: Prefs.gameFreeze
                    onToggled: on => Prefs.set("gameFreeze", on)
                }
                ToggleRow {
                    visible: GameWatch.coresUseful
                    icon: "utilities-system-monitor-symbolic"
                    title: "Núcleos de alto rendimiento para el juego"; sub: "En Modo Juego, asigna las demás apps a los núcleos de menor rendimiento"
                    checked: Prefs.gameFocus
                    onToggled: on => Prefs.set("gameFocus", on)
                }
                ToggleRow {
                    visible: Quickshell.screens.length > 1 || Prefs.gameOtherHz
                    icon: "video-display-symbolic"
                    title: "Otros monitores a 60 Hz al jugar"; sub: "Reduce la carga de la gráfica. Los monitores parpadean al activar y desactivar"
                    checked: Prefs.gameOtherHz
                    onToggled: on => Prefs.set("gameOtherHz", on)
                }
                ToggleRow {
                    icon: "utilities-system-monitor-symbolic"
                    title: "Mostrar FPS en los juegos"; sub: "Muestra los FPS y la temperatura durante el juego. Se aplica al volver a iniciar sesión"
                    checked: Prefs.mangohud
                    onToggled: on => {
                        Prefs.set("mangohud", on)
                        Quickshell.execDetached(["sh", "-c", 'd="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"; mkdir -p "$d"; if [ "$1" = 1 ]; then printf "MANGOHUD=1\\n" > "$d/90-anura-mangohud.conf"; else rm -f "$d/90-anura-mangohud.conf"; fi', "mangohud", on ? "1" : "0"])
                        Notifs.toast("Mostrar FPS en los juegos", on ? "Se aplicará al volver a iniciar sesión" : "Se desactivará al volver a iniciar sesión", "input-gaming-symbolic")
                    }
                }
                ToggleRow {
                    icon: "media-record-symbolic"
                    title: "Repetición instantánea"; sub: "Presiona Alt + F10 para guardar en Clips los últimos 30 segundos de juego"
                    checked: Prefs.replay
                    onToggled: on => Prefs.set("replay", on)
                }
                Label { text: "De noche" }
                ToggleRow { icon: "alarm-symbolic"; title: "Luz nocturna automática"; sub: Sun.times ? "Se activa al anochecer y se desactiva al amanecer" : "Se activa a las " + Clock.text24("20:00") + " y se desactiva a las " + Clock.text24("7:00"); checked: Prefs.autoNightLight; onToggled: on => Prefs.set("autoNightLight", on) }
                ToggleRow { icon: "weather-clear-night-symbolic"; title: "Modo oscuro automático"; sub: Sun.times ? "Oscuro al anochecer y claro al amanecer" : "Oscuro a las " + Clock.text24("19:00") + " y claro a las " + Clock.text24("7:00"); checked: Prefs.autoDark; onToggled: on => Prefs.set("autoDark", on) }
                ToggleRow { icon: "weather-clear-symbolic"; visible: Prefs.autoDark || Prefs.autoNightLight; title: "Según el sol"; sub: Sun.label ? "Hoy " + Sun.label : "Usa el horario de amanecer y atardecer de tu ubicación aproximada"; checked: Prefs.sunSchedule; onToggled: on => Prefs.set("sunSchedule", on) }

                // ── Juegos de Windows (Proton y Wine): variables que leen al abrirse ──
                Label { text: "Juegos de Windows" }
                ToggleRow {
                    icon: "zoom-in-symbolic"
                    title: "Escalado de imagen (FSR)"; sub: "Mejora la nitidez al usar una resolución menor en el juego. Se aplica al volver a iniciar sesión"
                    checked: Prefs.gameFsr
                    onToggled: on => { Prefs.set("gameFsr", on); win.gameEnv("90-anura-fsr.conf", on ? "WINE_FULLSCREEN_FSR=1" : "") }
                }
                ToggleRow {
                    icon: "video-display-symbolic"
                    title: "Reducir la latencia (experimental)"; sub: "Reduce la latencia y habilita HDR con Proton en Wayland. Algunos juegos no son compatibles. Se aplica al volver a iniciar sesión"
                    checked: Prefs.protonWayland
                    onToggled: on => { Prefs.set("protonWayland", on); win.gameEnv("90-anura-proton-wayland.conf", on ? "PROTON_ENABLE_WAYLAND=1" : "") }
                }
                // perfil sin mitigaciones del procesador: más FPS en CPU antiguas a cambio de seguridad (pide reiniciar)
                ToggleRow {
                    icon: "dialog-warning-symbolic"
                    title: "Rendimiento extremo"; sub: win.mitigOff ? "Protecciones del procesador desactivadas. Actívalas si no estás jugando" : "Desactiva protecciones del procesador. Mejora el rendimiento entre 2 y 10 % en equipos antiguos y reduce la seguridad"
                    checked: win.mitigOff
                    enabled: win.sysReady && !mitigRun.running
                    onToggled: on => {
                        if (on && !win.mitigArmed) { win.mitigArmed = true; mitigDisarm.restart()
                            Notifs.toast("¿Seguro?", "Sin estas protecciones, un sitio web o programa malicioso podría acceder a datos de otras apps. Selecciona de nuevo el interruptor para confirmar", "dialog-warning-symbolic"); return }
                        win.mitigArmed = false
                        mitigRun.before = win.mitigOff; win.mitigOff = on
                        mitigRun.command = ["pkexec", "/usr/bin/ribbit", "mitigaciones", on ? "off" : "on"]; mitigRun.running = true
                    }
                }

                // ── Dos gráficas (integrada + NVIDIA): «ribbit gpu» con botones ──
                Process {
                    id: gpuRead
                    running: win.page === "modos"
                    command: ["ribbit", "gpu", "--tsv"]
                    stdout: StdioCollector { onStreamFinished: win.gpuMode = text.trim() || "none" }
                }
                Process {
                    id: gpuRun
                    property string to: ""
                    command: ["pkexec", "/usr/bin/ribbit", "gpu", to]
                    onExited: code => {
                        if (code === 0) { win.gpuMode = to; Notifs.toast(to === "hybrid" ? "Gráfica híbrida" : "Solo la integrada", "Cierra sesión para aplicar el cambio", "video-display-symbolic") }
                        else if (code !== 126) Notifs.toast("No se pudo cambiar la gráfica", "Reinicia el equipo e inténtalo de nuevo", "dialog-warning-symbolic")   // 126: cancelaste la contraseña
                    }
                }
                Label { visible: gpuRow.visible; text: "Gráfica" }
                Row {
                    id: gpuRow
                    visible: win.gpuMode === "hybrid" || win.gpuMode === "integrated"
                    spacing: Theme.space2
                    Repeater {
                        model: [["hybrid", "Híbrida"], ["integrated", "Solo la integrada"]]
                        GlassButton {
                            required property var modelData
                            text: modelData[0] === "integrated" && win.gpuArmed ? "Selecciona de nuevo para confirmar" : modelData[1]
                            accent: win.gpuMode === modelData[0]
                            enabled: !gpuRun.running; opacity: enabled ? 1 : 0.5
                            onClicked: {
                                if (win.gpuMode === modelData[0]) return
                                if (modelData[0] === "integrated" && !win.gpuArmed) { win.gpuArmed = true; gpuDisarm.restart(); return }
                                win.gpuArmed = false; gpuRun.to = modelData[0]; gpuRun.running = true
                            }
                        }
                    }
                    Timer { id: gpuDisarm; interval: 6000; onTriggered: win.gpuArmed = false }
                }
                Txt { visible: gpuRow.visible; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3
                      text: "Híbrida: el escritorio usa la gráfica integrada y los juegos usan la NVIDIA. Solo la integrada: mejora la duración de la batería, pero reduce el rendimiento en juegos y puede desactivar la salida HDMI. Se aplica al cerrar sesión." }
            }

            // ════ Internet y batería ════
            Column {
                id: nw
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "red"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: SystemStatus.hasBattery ? "Internet y batería" : "Internet"; sub: SystemStatus.hasBattery ? "Estado de la conexión, servidor DNS y límite de carga de la batería." : "Estado de la conexión y servidor DNS." }
                Grid {
                    width: parent.width; columns: nw.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: nw.cw; spacing: Theme.space3
                        Label { text: "Estado de la conexión"; topPadding: 0 }
                        // el mismo camino del panel de redes: dice en qué tramo está el problema
                        Rectangle {
                            width: parent.width; height: conCol.implicitHeight + Theme.space4 * 2
                            radius: Theme.radiusMd; color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                            Column {
                                id: conCol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: Theme.space3
                                Pop.NetPath {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.min(parent.width - Theme.space4 * 2, 460); live: win.visible && win.page === "red"
                                    router: SystemStatus.wired || !SystemStatus.wifi ? "Router" : SystemStatus.wifi.name
                                    linked: SystemStatus.online; outside: SystemStatus.online && !SystemStatus.noInternet
                                }
                                Item {
                                    width: parent.width; height: 40
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter; width: parent.width - netOpen.width - Theme.space3
                                        Txt { width: parent.width; elide: Text.ElideRight; font.weight: Font.DemiBold; color: SystemStatus.noInternet ? Theme.errorInk : Theme.textPrimary
                                              text: !SystemStatus.online ? "Sin conexión" : SystemStatus.noInternet ? "El router no tiene conexión a internet" : "Conexión correcta" }
                                        Txt { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                              text: !SystemStatus.online ? "Conecta un cable de red o elige una red Wi-Fi" : SystemStatus.noInternet ? "Reinicia el router o contacta a tu proveedor" : SystemStatus.wired ? "Conectado por cable" : "Conectado por Wi-Fi" }
                                    }
                                    GlassButton { id: netOpen; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Ver las redes"; onClicked: { Overlays.netTab = 0; Overlays.open("network") } }
                                }
                            }
                        }
                        Label { visible: SystemStatus.hasBattery; text: "Límite de carga de la batería" }
                        Row {
                            id: batRow
                            visible: SystemStatus.hasBattery
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [[60, "Recomendado si el equipo suele estar enchufado"], [80, "Prolonga la vida útil de la batería"], [100, "Mayor autonomía sin cargador"]]
                                PickTile {
                                    required property var modelData
                                    width: (batRow.width - batRow.spacing * 2) / 3; height: 116
                                    title: modelData[0] + " %"; sub: modelData[1]; on: Prefs.chargeLimit === modelData[0]
                                    onPicked: if (Prefs.chargeLimit !== modelData[0] && !batRun.running) { batRun.before = Prefs.chargeLimit; Prefs.set("chargeLimit", modelData[0]); batRun.command = ["pkexec", "/usr/bin/ribbit", "battery", String(modelData[0])]; batRun.running = true }
                                    // pila con la carga dibujada
                                    Rectangle {
                                        anchors { centerIn: parent; verticalCenterOffset: 4 } width: 52; height: 24; radius: 7; color: "transparent"; border.width: 2; border.color: Qt.alpha(Theme.textPrimary, 0.55)
                                        Rectangle { x: 4; y: 4; width: 44 * parent.parent.parent.modelData[0] / 100; height: 16; radius: 4; color: Theme.success }
                                        Rectangle { x: 53; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 10; radius: 1.5; color: Qt.alpha(Theme.textPrimary, 0.55) }
                                    }
                                }
                            }
                        }
                    }
                    Column {
                        width: nw.cw; spacing: Theme.space3
                        Label { text: "Servidor DNS"; topPadding: 0 }
                        Txt { width: parent.width; text: "Traduce los nombres de los sitios web. Cambiarlo puede mejorar la velocidad de carga de las páginas."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                        Flow {      // no Grid: la última ficha, ancha, empujaba fuera la segunda columna
                            id: dnsGrid
                            readonly property int columns: nw.wide ? 2 : 3
                            width: parent.width; spacing: Theme.space3
                            enabled: win.sysReady && !dnsRun.running; opacity: enabled ? 1 : 0.6
                            Repeater {
                                // systemd-resolved, con caché y DNS sobre TLS
                                model: [["auto", "Automático", "Configurado por tu router. Recomendado para la mayoría", "network-wired-symbolic"], ["cloudflare", "Cloudflare", "Rápido y privado. Tu proveedor no ve tus búsquedas de sitios", "network-transmit-receive-symbolic"],
                                        ["google", "Google", "Rápido y estable", "system-search-symbolic"], ["quad9", "Quad9", "Privado, con bloqueo de sitios peligrosos", "security-high-symbolic"],
                                        ["adguard", "Sin anuncios", "AdGuard. Bloquea anuncios y rastreadores en todas las apps", "action-unavailable-symbolic"]]
                                PickTile {
                                    required property var modelData
                                    required property int index
                                    width: nw.wide && index === 4 ? dnsGrid.width : Math.floor((dnsGrid.width - dnsGrid.spacing * (dnsGrid.columns - 1)) / dnsGrid.columns); height: 116
                                    title: modelData[1]; sub: modelData[2]; on: win.sysReady && win.dns === modelData[0]
                                    onPicked: if (win.dns !== modelData[0] && !dnsRun.running) { dnsRun.before = win.dns; win.dns = modelData[0]; dnsRun.command = ["pkexec", "/usr/bin/ribbit", "dns", modelData[0]]; dnsRun.running = true }
                                    Icon { anchors.centerIn: parent; themeName: parent.parent.modelData[3]; size: 22; tinted: true; color: Theme.textPrimary }
                                }
                            }
                        }
                    }
                }
            }

            // ════ Pantalla ════
            Column {
                id: pn
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "pantalla"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Pantalla"; sub: "Monitores, escala y luz nocturna." }
                Grid {
                    width: parent.width; columns: pn.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: pn.cw; spacing: Theme.space3
                        Rectangle {
                            id: scr
                            width: parent.width; height: scrCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd; color: Theme.cardFill
                            property string pick: ""
                            readonly property var mon: Monitors.list.find(m => m.name === pick) ?? Monitors.list.find(m => m.focused) ?? Monitors.list[0] ?? null
                            property bool more: false
                            readonly property var sizes: mon ? Monitors.sizes(mon) : []
                            readonly property var shown: more ? sizes : sizes.filter(o => o.now || o.best || o.fits).slice(0, 7)
                            Component.onCompleted: if (win.page === "pantalla") Monitors.refresh()
                            Connections { target: win; function onPageChanged() { if (win.page === "pantalla") Monitors.refresh() } }
                            Column {
                                id: scrCol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: Theme.space3
                                MonitorMap { width: parent.width; current: scr.mon?.name ?? ""; onPicked: name => { scr.pick = name; scr.more = false } }
                                Txt { width: parent.width; text: "Resolución"; font.weight: Font.DemiBold }
                                Flow {
                                    width: parent.width; spacing: Theme.space2
                                    Repeater {
                                        model: scr.shown
                                        GlassButton {
                                            required property var modelData
                                            text: modelData.w + " × " + modelData.h + (modelData.best ? " · recomendada" : ""); accent: modelData.now
                                            onClicked: Monitors.setSize(scr.mon.name, modelData.w, modelData.h)
                                        }
                                    }
                                    GlassButton { visible: scr.more || scr.shown.length < scr.sizes.length; text: scr.more ? "Ver menos" : "Ver todas"; onClicked: scr.more = !scr.more }
                                }
                                Txt { visible: hzFlow.visible; width: parent.width; text: "Fluidez"; font.weight: Font.DemiBold }
                                Flow {
                                    id: hzFlow
                                    readonly property var rates: scr.mon ? Monitors.rates(scr.mon) : []
                                    visible: rates.length > 1
                                    width: parent.width; spacing: Theme.space2
                                    Repeater {
                                        model: hzFlow.rates
                                        GlassButton {
                                            required property real modelData
                                            text: Math.round(modelData) + " Hz"; accent: Math.round(scr.mon?.refreshRate ?? 0) === Math.round(modelData)
                                            onClicked: Monitors.setMode(scr.mon.name, scr.mon.width, scr.mon.height, modelData)
                                        }
                                    }
                                }
                                Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2
                                      text: hzFlow.visible ? "Más Hz ofrecen más fluidez. Si no confirmas el cambio en 15 segundos, se restaura el anterior." : "Si no confirmas el cambio en 15 segundos, se restaura el ajuste anterior." }
                            }
                        }
                        // varios monitores: nwg-displays para ordenarlos; AnuraOS recuerda la disposición de cada combinación
                        Label { text: "Varios monitores" }
                        Rectangle {
                            id: monCard
                            width: parent.width; height: monCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd; color: Theme.cardFill
                            property var profiles: []
                            function reload() { monList.running = true }
                            Component.onCompleted: reload()
                            Connections { target: win; function onPageChanged() { if (win.page === "pantalla") monCard.reload() } }
                            Process {
                                id: monList
                                command: ["anura-monitores", "lista"]
                                stdout: StdioCollector { onStreamFinished: { try { monCard.profiles = JSON.parse(text) } catch (e) { console.warn("monitores:", text); monCard.profiles = [] } } }
                            }
                            Column {
                                id: monCol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: Theme.space3
                                Item {
                                    width: parent.width; height: Math.max(40, monTxt.implicitHeight)
                                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "video-display-symbolic"; size: 20 }
                                    Column {
                                        id: monTxt
                                        x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 32 - ordenar.width - Theme.space3
                                        Txt { width: parent.width; text: "Organizar los monitores"; font.weight: Font.DemiBold }
                                        Txt { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                              text: "Define la posición de cada monitor o duplica la imagen. AnuraOS recuerda la configuración de cada conexión." }
                                    }
                                    GlassButton { id: ordenar; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "Ajustar"; themeIcon: "preferences-desktop-display-symbolic"
                                        onClicked: { Quickshell.execDetached(["nwg-displays"]); Overlays.close() } }
                                }
                                Repeater {
                                    model: monCard.profiles.length > 1 || Monitors.list.length > 1 ? monCard.profiles : []     // con una sola no dice nada
                                    Rectangle {
                                        id: monRow
                                        required property var modelData
                                        width: monCol.width; height: 40; radius: Theme.radiusSm; color: Theme.surfaceHigh
                                        Txt { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 130
                                              text: monRow.modelData.monitores.map(n => /^(eDP|LVDS|DSI)/.test(n) ? "Pantalla integrada" : /^[A-Za-z-]+-\d+$/.test(n) ? "Pantalla" : n).join(" + ") || "Pantalla"; elide: Text.ElideRight; font.pixelSize: Theme.labelSize + 1 }
                                        Txt { visible: monRow.modelData.actual; anchors.right: delMon.left; anchors.rightMargin: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                                              width: implicitWidth; text: "En uso"; color: Theme.accentPurple; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                                        Txt {
                                            id: delMon
                                            anchors.right: parent.right; anchors.rightMargin: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                                            visible: !monRow.modelData.actual; width: visible ? implicitWidth : 0; text: "Olvidar"; color: dmH.hovered ? Theme.error : Theme.textSecondary; font.pixelSize: Theme.labelSize
                                            HoverHandler { id: dmH; cursorShape: Qt.PointingHandCursor }
                                            TapHandler { onTapped: { Quickshell.execDetached(["anura-monitores", "borrar", monRow.modelData.clave]); monCard.profiles = monCard.profiles.filter(p => p.clave !== monRow.modelData.clave) } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Column {
                        width: pn.cw; spacing: Theme.space3
                        Label { text: "Tamaño de todo"; topPadding: 0 }
                        Row {
                            id: sizeRow
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [[1, "Normal"], [1.25, "Grande"], [1.5, "Muy grande"], [2, "Enorme"]]
                                PickTile {
                                    required property var modelData
                                    width: (sizeRow.width - sizeRow.spacing * 3) / 4
                                    title: modelData[1] + " · " + modelData[0] * 100 + " %"; on: Prefs.scale === modelData[0]; onPicked: Prefs.tryScale(modelData[0])
                                    Txt { anchors { centerIn: parent; verticalCenterOffset: 4 } width: implicitWidth; text: "Aa"; font.pixelSize: 20 * parent.parent.modelData[0]; font.weight: Font.DemiBold }
                                }
                            }
                        }
                        Txt { width: parent.width; text: "Ajusta el tamaño de los textos, las ventanas y la barra. Grande y Muy grande se recomiendan en pantallas pequeñas o 4K."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        Label { text: SystemStatus.hasBacklight ? "Brillo y luz nocturna" : "Luz nocturna" }
                        SliderRow { visible: SystemStatus.hasBacklight; title: "Brillo"; value: SystemStatus.brightness * 100; from: 5; to: 100; suffix: " %"; onMoved: v => SystemStatus.setBrightness(v / 100) }
                        // la mitad derecha, con la calidez elegida
                        ClippingRectangle {
                            id: nl
                            readonly property real warm: (5500 - Prefs.nightTemp) / 3000
                            width: parent.width; height: 120; radius: Theme.radiusMd; color: "transparent"
                            Image { width: nl.width; height: nl.height; source: Paths.url(Wallpaper.source); sourceSize.width: 900; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Rectangle { x: nl.width / 2; width: nl.width / 2; height: nl.height; color: Qt.rgba(1, 0.5, 0.1, 0.1 + 0.26 * nl.warm); Behavior on color { ColorAnimation { duration: Motion.fast } } }
                            Rectangle { x: nl.width / 2 - 1; width: 2; height: nl.height; color: Qt.rgba(1, 1, 1, 0.8) }
                            Repeater {
                                model: ["Normal", "Luz nocturna"]
                                Rectangle {
                                    required property string modelData
                                    required property int index
                                    x: index * nl.width / 2 + 10; y: nl.height - height - 10; width: nlT.implicitWidth + 20; height: 24; radius: 12; color: Qt.rgba(0, 0, 0, 0.55)
                                    Txt { id: nlT; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                                }
                            }
                        }
                        ToggleRow { title: "Luz nocturna"; sub: "Reduce la luz azul para descansar la vista"; checked: SystemStatus.nightLight; onToggled: on => SystemStatus.setNightLight(on) }
                        SliderRow { visible: SystemStatus.nightLight || Prefs.autoNightLight; title: "Calidez"; minLabel: "Suave"; maxLabel: "Fuerte"
                                    value: 5500 - Prefs.nightTemp; from: 0; to: 3000; onMoved: v => Prefs.set("nightTemp", 5500 - Math.round(v / 100) * 100) }
                        ToggleRow { title: "Luz nocturna automática"; sub: Sun.times ? "Se activa al anochecer y se desactiva al amanecer" : "Se activa a las " + Clock.text24("20:00") + " y se desactiva a las " + Clock.text24("7:00"); checked: Prefs.autoNightLight; onToggled: on => Prefs.set("autoNightLight", on) }
                        ToggleRow { visible: Prefs.autoDark || Prefs.autoNightLight; title: "Según el sol"; sub: Sun.label ? "Hoy " + Sun.label : "Usa el horario de amanecer y atardecer de tu ubicación aproximada"; checked: Prefs.sunSchedule; onToggled: on => Prefs.set("sunSchedule", on) }

                    }
                }
            }

            // ════ Accesibilidad ════
            Column {
                id: ac
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "acceso"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Accesibilidad"; sub: "Opciones para mejorar la visibilidad. Los cambios se aplican de inmediato." }
                Grid {
                    width: parent.width; columns: ac.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: ac.cw; spacing: Theme.space3
                        Label { text: "Lupa"; topPadding: 0 }
                        Rectangle {
                            id: lens
                            width: parent.width; height: 76; radius: Theme.radiusMd; color: Theme.cardFill
                            border.width: 1; border.color: Theme.innerBorder
                            property real zoom: 1
                            function go(how) { if (lensRun.running) { lensRun.then = how; return }; lensRun.then = null; lensRun.command = ["sh", "-c", (how ? "anura-lupa " + how + "; " : "") + "LC_ALL=C hyprctl getoption cursor:zoom_factor | awk '/float/ {print $2}'"]; lensRun.running = true }
                            Component.onCompleted: go("")
                            Connections { target: win; function onPageChanged() { if (win.page === "acceso") lens.go("") } }
                            Process { id: lensRun; property var then: null; onExited: if (then !== null) lens.go(then); stdout: StdioCollector { onStreamFinished: lens.zoom = parseFloat(text) || 1 } }
                            Column {
                                anchors { left: parent.left; leftMargin: Theme.space4; right: lensRow.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                spacing: 2
                                Txt { width: parent.width; text: "Ampliar la pantalla"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Txt { width: parent.width; text: "Sigue al puntero. También puedes usar Super con las teclas + y −. Super + 0 restablece el tamaño"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                            }
                            Row {
                                id: lensRow
                                anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                                spacing: Theme.space2
                                GlassButton { text: "−"; label: "Alejar"; enabled: lens.zoom > 1.01; opacity: enabled ? 1 : 0.45; onClicked: lens.go("menos") }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: 62; horizontalAlignment: Text.AlignHCenter; text: Math.round(lens.zoom * 100) + " %"; font.weight: Font.DemiBold }
                                GlassButton { text: "+"; label: "Acercar"; enabled: lens.zoom < 5.9; opacity: enabled ? 1 : 0.45; onClicked: lens.go("mas") }
                                GlassButton { text: "Normal"; enabled: lens.zoom > 1.01; opacity: enabled ? 1 : 0.45; onClicked: lens.go("normal") }
                            }
                        }
                        Label { text: "Letra de las apps" }
                        Row {
                            id: txtRow
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [[1, "Normal"], [1.15, "Grande"], [1.3, "Muy grande"]]
                                PickTile {
                                    required property var modelData
                                    width: (txtRow.width - txtRow.spacing * 2) / 3
                                    title: modelData[1]; on: Math.abs(Prefs.appText - modelData[0]) < 0.01; onPicked: Prefs.set("appText", modelData[0])
                                    Txt { anchors { centerIn: parent; verticalCenterOffset: 4 } width: implicitWidth; text: "Carta.docx"; font.pixelSize: 15 * parent.parent.modelData[0] }
                                }
                            }
                        }
                        Txt { width: parent.width; wrapMode: Text.WordWrap; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                              text: "Se aplica en Archivos, el editor de texto y otras apps. Para ampliar también la barra y los menús, usa «Tamaño de todo» en Pantalla." }
                        Label { text: "Tamaño del puntero" }
                        PointerSizes {}
                    }
                    Column {
                        width: ac.cw; spacing: Theme.space3
                        Label { text: "Contraste"; topPadding: 0 }
                        Row {
                            id: conRow
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [[false, "Normal"], [true, "Más contraste"]]
                                PickTile {
                                    id: con
                                    required property var modelData
                                    width: (conRow.width - conRow.spacing) / 2; height: 132
                                    title: modelData[1]; sub: modelData[0] ? "Textos y bordes más definidos, sin transparencias" : ""; on: Prefs.highContrast === modelData[0]; onPicked: Prefs.set("highContrast", modelData[0])
                                    Rectangle {
                                        readonly property bool hi: con.modelData[0]
                                        readonly property color ink: Theme.isDark ? "white" : "#11151E"
                                        anchors { centerIn: parent; verticalCenterOffset: 5 } width: 190; height: 46; radius: 10
                                        color: Theme.isDark ? (hi ? "#0B0E14" : "#262D3B") : hi ? "white" : "#E6ECF5"; border.width: hi ? 1.5 : 0; border.color: Qt.alpha(ink, 0.6)
                                        Column { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24
                                            Txt { width: parent.width; text: "Mensaje nuevo"; color: parent.parent.ink; font.weight: parent.parent.hi ? Font.Bold : Font.Medium; font.pixelSize: Theme.labelSize + 1 }
                                            Txt { width: parent.width; text: "Nos vemos a las 5"; color: Qt.alpha(parent.parent.ink, parent.parent.hi ? 0.9 : 0.6); font.pixelSize: Theme.labelSize } }
                                    }
                                }
                            }
                        }
                        Label { text: "Movimiento" }
                        ToggleRow { title: "Menos movimiento"; sub: "Desactiva las animaciones de ventanas y menús y conserva el blur"; checked: Prefs.lessMotion; onToggled: on => Prefs.set("lessMotion", on) }
                    }
                }
            }

            // ════ Mouse y teclado ════
            Column {
                visible: win.page === "raton"
                width: win.column(parent.width); height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Mouse y teclado"; sub: "Puntero, rueda, touchpad e idioma del teclado." }
                Label { text: "Mouse" }
                Rectangle {
                    width: parent.width; height: 182; radius: Theme.radiusMd; color: Theme.cardFill
                    border.width: 1; border.color: Theme.innerBorder
                    MouseTry { id: tryMouse; x: Theme.space6; anchors.verticalCenter: parent.verticalCenter; lefty: Prefs.leftHanded }
                    Column {
                        anchors { left: tryMouse.right; leftMargin: Theme.space6; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space3
                        Column {
                            width: parent.width; spacing: 2
                            Txt { width: parent.width; text: tryMouse.last || "Prueba del mouse"; font.weight: Font.DemiBold; font.pixelSize: Theme.titleSize; elide: Text.ElideRight }
                            Txt { width: parent.width; text: "Presiona un botón o gira la rueda para comprobar su funcionamiento."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                        }
                        Row {
                            spacing: Theme.space2
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth + Theme.space2; text: "Botón principal"; color: Theme.textSecondary }
                            GlassButton { text: "Izquierdo"; accent: !Prefs.leftHanded; onClicked: Prefs.set("leftHanded", false) }
                            GlassButton { text: "Derecho, para zurdos"; accent: Prefs.leftHanded; onClicked: Prefs.set("leftHanded", true) }
                        }
                    }
                }
                SliderRow { title: "Velocidad del puntero"; minLabel: "Lenta"; maxLabel: "Rápida"; value: Prefs.mouseSpeed; from: -1; to: 1
                            shown: Prefs.mouseSpeed === 0 ? "Normal" : (Prefs.mouseSpeed > 0 ? "+" : "") + Math.round(Prefs.mouseSpeed * 100) + " %"; onMoved: v => Prefs.set("mouseSpeed", Math.round(v * 10) / 10) }
                SliderRow { title: "Velocidad de la rueda"; minLabel: "Lenta"; maxLabel: "Rápida"; value: Prefs.wheelSpeed; from: 0.5; to: 3
                            shown: Prefs.wheelSpeed === 1 ? "Normal" : "× " + Prefs.wheelSpeed.toFixed(2).replace(".", ",").replace(/,?0+$/, ""); onMoved: v => Prefs.set("wheelSpeed", Math.round(v * 4) / 4) }
                ToggleRow { title: "Sin aceleración del mouse"; sub: "El puntero sigue con exactitud el movimiento de la mano. Se activa en Modo Juego"; checked: Prefs.mouseFlat; onToggled: on => Prefs.set("mouseFlat", on) }
                ToggleRow { title: "Invertir la rueda del mouse"; sub: "Cambia el sentido en que se desplaza el contenido"; checked: Prefs.naturalScroll; onToggled: on => Prefs.set("naturalScroll", on) }
                Label { text: "Tamaño del puntero" }
                PointerSizes {}
                Label { text: "Touchpad" }
                Txt { visible: !win.touchpad; width: parent.width; text: "Este equipo no tiene touchpad. Al conectar uno, sus opciones aparecerán aquí."; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                ToggleRow { visible: win.touchpad; title: "Desplazamiento natural"; sub: "El contenido se desplaza en la dirección de los dedos"; checked: Prefs.touchNatural; onToggled: on => Prefs.set("touchNatural", on) }
                ToggleRow { visible: win.touchpad; title: "Tocar para hacer clic"; sub: "Un toque en el touchpad equivale a un clic"; checked: Prefs.tapClick; onToggled: on => Prefs.set("tapClick", on) }
                ToggleRow { visible: win.touchpad; title: "Pausar al escribir"; sub: "Evita movimientos accidentales del puntero al escribir"; checked: Prefs.touchPause; onToggled: on => Prefs.set("touchPause", on) }
                Label { text: "Teclado" }
                Row {
                    spacing: Theme.space2
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: 150; text: "Idioma del teclado"; color: Theme.textSecondary; elide: Text.ElideRight }
                    Repeater {
                        readonly property var base: [["latam", "Latinoamericano"], ["es", "Español (España)"], ["us", "Inglés (EE. UU.)"]]
                        // la elegida al instalar, si es otra (portugués, francés…)
                        model: base.some(b => b[0] === Prefs.sysLayout) ? base : base.concat([[Prefs.sysLayout, "Predeterminado del sistema (" + Prefs.sysLayout.toUpperCase() + ")"]])
                        GlassButton { required property var modelData; text: modelData[1]; accent: Prefs.kbLayout === modelData[0]; onClicked: Prefs.set("kbLayout", modelData[0]) }
                    }
                }
                Rectangle {
                    width: parent.width; height: kbCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd; color: Theme.cardFill
                    border.width: 1; border.color: tryIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                    MouseArea { anchors.fill: parent; onClicked: tryIn.forceActiveFocus() }
                    Column {
                        id: kbCol
                        x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: Theme.space3
                        KeyboardMap { id: kbMap; visible: known; width: Math.min(parent.width, 780); anchors.horizontalCenter: parent.horizontalCenter; height: visible ? u * 0.86 * 5 : 0; layout: Prefs.kbLayout; superAlt: Prefs.superAlt }
                        Rectangle {
                            width: parent.width; height: 40; radius: Theme.radiusSm; color: Qt.alpha(Theme.textPrimary, 0.06)
                            TextInput {
                                id: tryIn
                                anchors { left: parent.left; right: parent.right; margins: Theme.space3; verticalCenter: parent.verticalCenter }
                                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize; clip: true; maximumLength: 200
                                Accessible.role: Accessible.EditableText; Accessible.name: "Probar el teclado"
                                Keys.onPressed: e => { if (!e.isAutoRepeat) kbMap.press(e.nativeScanCode); e.accepted = false }
                                Keys.onReleased: e => { if (!e.isAutoRepeat) kbMap.release(e.nativeScanCode); e.accepted = false }
                                onActiveFocusChanged: if (!activeFocus) kbMap.down = {}
                                Txt { anchors.fill: parent; visible: tryIn.text === ""; text: "Escribe aquí para probar el teclado"; color: Theme.textSecondary; elide: Text.ElideRight }
                            }
                        }
                    }
                }
                Row {
                    spacing: Theme.space2
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: 150; text: "Segunda tecla Windows"; color: Theme.textSecondary; elide: Text.ElideRight }
                    Repeater {
                        model: [["", "Ninguna"], ["caps", "Bloq Mayús"], ["menu", "Menú"]]
                        GlassButton { required property var modelData; text: modelData[1]; accent: Prefs.superAlt === modelData[0]; onClicked: Prefs.set("superAlt", modelData[0]) }
                    }
                }
                Txt { visible: Prefs.superAlt !== ""; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap
                      text: Prefs.superAlt === "caps" ? "Bloq Mayús ahora funciona como la tecla Windows. Para escribir en mayúsculas, mantén presionada la tecla Mayús." : "La tecla Menú ahora funciona como la tecla Windows." }
                SliderRow { title: "Repetición de teclas"; minLabel: "Lenta"; maxLabel: "Rápida"; value: Prefs.repeatRate; from: 10; to: 50; shown: Math.round(Prefs.repeatRate) + " por seg."; onMoved: v => Prefs.set("repeatRate", Math.round(v)) }
                SliderRow { title: "Retraso de repetición"; minLabel: "Corto"; maxLabel: "Largo"; value: Prefs.repeatDelay; from: 200; to: 1000; shown: (Prefs.repeatDelay / 1000).toFixed(2).replace(".", ",") + " s"; onMoved: v => Prefs.set("repeatDelay", Math.round(v / 50) * 50) }
            }

            // ════ Atajos de teclado ════
            Column {
                id: keysPage
                property var peek: []        // teclas del atajo de la lista que está bajo el puntero: se encienden en el dibujo
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "atajos"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                SectionTitle { title: "Atajos de teclado"; sub: "Modifica los atajos de AnuraOS o crea atajos para apps y comandos." }

                // editor de una combinación: teclas modificadoras + una tecla
                component ComboEdit: Row {
                    id: ce
                    property var mods: []
                    property alias key: keyIn.text
                    readonly property string combo: mods.concat(key.trim() ? [key.trim().length === 1 && !/[^a-z]/i.test(key.trim()) ? key.trim().toUpperCase() : Shortcuts.keyRaw(key.trim())] : []).join(" + ")
                    function setFrom(c) { const p = c.split("+").map(x => x.trim()); mods = p.filter(x => ["SUPER", "CTRL", "ALT", "SHIFT"].includes(x)); keyIn.text = p.filter(x => !["SUPER", "CTRL", "ALT", "SHIFT", "SUPER_L"].includes(x)).map(Shortcuts.keyLabel).join("") }
                    spacing: Theme.space2
                    Repeater {
                        model: [["SUPER", "Super"], ["CTRL", "Ctrl"], ["ALT", "Alt"], ["SHIFT", "Mayús"]]
                        Rectangle {
                            required property var modelData
                            readonly property bool on: ce.mods.includes(modelData[0])
                            height: 36; radius: Theme.radiusSm; width: mT.implicitWidth + Theme.space4 * 2
                            color: on ? Theme.tonalContainer : Theme.isDark ? Theme.hoverTint : Theme.inkA(0.06)
                            border.width: 1; border.color: "transparent"
                            Txt { id: mT; anchors.centerIn: parent; width: implicitWidth; text: modelData[1]; verticalAlignment: Text.AlignVCenter }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: ce.mods = parent.on ? ce.mods.filter(x => x !== parent.modelData[0]) : ce.mods.concat([parent.modelData[0]]) }
                        }
                    }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "+"; color: Theme.textSecondary }
                    Rectangle {
                        width: Math.max(128, keyIn.contentWidth + Theme.space4 * 2); height: 36; radius: Theme.radiusSm; color: Theme.isDark ? Theme.surfaceHigh : Theme.inkA(0.06)
                        border.width: 1; border.color: keyIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                        TextInput {
                            id: keyIn
                            anchors.fill: parent; anchors.leftMargin: Theme.space3; anchors.rightMargin: Theme.space3
                            verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter
                            color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 1
                            // se elige pulsándola, no escribiendo su nombre
                            activeFocusOnTab: true; Accessible.name: "Tecla del atajo"
                            readonly property var special: ({ [Qt.Key_Return]: "Enter", [Qt.Key_Enter]: "Enter", [Qt.Key_Space]: "Espacio", [Qt.Key_Escape]: "Esc", [Qt.Key_Delete]: "Supr", [Qt.Key_Home]: "Inicio", [Qt.Key_End]: "Fin",
                                [Qt.Key_PageUp]: "Re Pág", [Qt.Key_PageDown]: "Av Pág", [Qt.Key_Insert]: "Insert", [Qt.Key_Up]: "↑", [Qt.Key_Down]: "↓", [Qt.Key_Left]: "←", [Qt.Key_Right]: "→", [Qt.Key_Print]: "Impr Pant" })
                            Keys.onPressed: e => {
                                if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) return
                                e.accepted = true
                                if (e.key === Qt.Key_Backspace) text = ""
                                else if (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F12) text = "F" + (e.key - Qt.Key_F1 + 1)
                                else if (special[e.key]) text = special[e.key]
                                else if (/^\S$/.test(e.text)) text = e.text.toUpperCase()
                            }
                            Txt { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; visible: keyIn.text === "" && !keyIn.activeFocus; text: "Tecla…"; color: Theme.textSecondary; opacity: 0.7 }
                        }
                    }
                }

                Grid {
                    id: keysGrid
                    width: parent.width; columns: keysPage.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        id: keysSide
                        width: keysPage.cw; spacing: Theme.space3
                        // al lado de la lista, el teclado acompaña al bajar (si cabe entero)
                        transform: Translate {
                            y: keysPage.wide && keysSide.height <= pageFlick.height ? Math.max(0, Math.min(pageFlick.contentY - keysPage.y - keysGrid.y, keysGrid.height - keysSide.height)) : 0
                        }
                        // ── nuevo atajo ──
                        Label { text: "Nuevo atajo"; topPadding: 0; height: 36; verticalAlignment: Text.AlignVCenter }
                        Rectangle {
                            width: parent.width; height: newCol.implicitHeight + Theme.space4 * 2
                            radius: Theme.radiusMd; color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                            Column {
                                id: newCol
                                x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2
                                spacing: Theme.space3
                                ComboEdit { id: newCombo; mods: ["SUPER"] }
                                // el teclado: se toca la tecla, y un punto marca las que ya hacen algo con esos modificadores
                                KeyboardMap {
                                    id: pickMap
                                    readonly property var modNames: ({ "Super": "SUPER", "Ctrl": "CTRL", "Alt": "ALT", "Mayús": "SHIFT" })
                                    width: Math.min(parent.width, 660); anchors.horizontalCenter: parent.horizontalCenter
                                    pickable: true; superName: "Super"; layout: known0 ? Prefs.kbLayout : "us"
                                    readonly property bool known0: rowsOf[Prefs.kbLayout] !== undefined
                                    busy: Shortcuts.usedWith(newCombo.mods)
                                    down: codesOf(keysPage.peek.length ? keysPage.peek : newCombo.mods.map(m => Shortcuts.keyLabel(m)).concat([newCombo.key]))
                                    onPicked: name => { const m = modNames[name]; if (!m) newCombo.key = name; else newCombo.mods = newCombo.mods.includes(m) ? newCombo.mods.filter(x => x !== m) : newCombo.mods.concat([m]) }
                                }
                                Txt {
                                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; font.pixelSize: Theme.labelSize; color: Theme.textSecondary
                                    text: pickMap.hovered && pickMap.busy[pickMap.hovered] ? newCombo.mods.map(m => Shortcuts.keyLabel(m)).concat([pickMap.hovered]).join(" + ") + ": " + pickMap.busy[pickMap.hovered]
                                                                                            : "Selecciona las teclas en el teclado. Las marcadas con un punto ya tienen un atajo"
                                }
                                Rectangle {
                                    width: parent.width; height: 40; radius: Theme.radiusSm; color: Qt.alpha(Theme.glassBase, 0.4)
                                    border.width: 1; border.color: cmdIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                                    TextInput {
                                        id: cmdIn
                                        anchors.fill: parent; anchors.leftMargin: Theme.space3; anchors.rightMargin: Theme.space3
                                        verticalAlignment: TextInput.AlignVCenter; clip: true
                                        color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 1
                                        Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; visible: cmdIn.text === "" && !cmdIn.activeFocus
                                              text: "Nombre de la app o comando"; color: Theme.textSecondary; opacity: 0.7 }
                                    }
                                }
                                // apps que coinciden con lo escrito: tocar una la elige
                                Flow {
                                    id: appPick
                                    property var chosen: null
                                    readonly property var found: chosen && chosen.name === cmdIn.text ? [] : Shortcuts.appsLike(cmdIn.text)
                                    visible: found.length > 0; width: parent.width; spacing: Theme.space2
                                    Repeater {
                                        model: appPick.found
                                        Rectangle {
                                            id: ap
                                            required property var modelData
                                            width: apRow.implicitWidth + Theme.space3 * 2; height: 36; radius: 18
                                            color: apH.hovered ? Theme.tonalContainer : Theme.isDark ? Theme.hoverTint : Theme.inkA(0.06)
                                            Row { id: apRow; anchors.centerIn: parent; spacing: Theme.space2
                                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: ap.modelData.icon; size: 20 }
                                                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: ap.modelData.name } }
                                            function take() { appPick.chosen = modelData; cmdIn.text = modelData.name }
                                            HoverHandler { id: apH; cursorShape: Qt.PointingHandCursor }
                                            TapHandler { onTapped: ap.take() }
                                            KeyArea { name: ap.modelData.name; radius: 18; onActivated: ap.take() }
                                        }
                                    }
                                }
                                Row {
                                    width: parent.width; spacing: Theme.space3
                                    readonly property string clash: newCombo.key.trim() ? Shortcuts.usedBy(newCombo.combo, "") : ""
                                    Txt {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - addBtn.width - Theme.space3
                                        text: parent.clash ? "Combinación en uso por " + parent.clash : newCombo.key.trim() ? "Combinación: " + Shortcuts.pretty(newCombo.combo).join(" + ") : "Elige una combinación y la app que abrirá"
                                        color: parent.clash ? Theme.warning : Theme.textSecondary; elide: Text.ElideRight
                                    }
                                    GlassButton {
                                        id: addBtn
                                        accent: true; text: "Agregar"
                                        enabled: newCombo.key.trim() !== "" && cmdIn.text.trim() !== "" && !parent.clash
                                        opacity: enabled ? 1 : 0.5
                                        onClicked: { Shortcuts.addCustom(newCombo.combo, appPick.chosen && appPick.chosen.name === cmdIn.text ? Shortcuts.appCmd(appPick.chosen) : cmdIn.text.trim()); appPick.chosen = null; cmdIn.text = ""; newCombo.key = "" }
                                    }
                                }
                            }
                        }
                        // ── los míos ──
                        Label { visible: Shortcuts.custom.length > 0; text: "Tus atajos" }
                        Repeater {
                            model: Shortcuts.custom
                            Rectangle {
                                required property var modelData
                                required property int index
                                width: keysPage.cw; height: 46; radius: Theme.radiusMd; color: Theme.surfaceHigh
                                border.width: 1; border.color: Theme.innerBorder
                                Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: Shortcuts.cmdIcon(modelData.cmd); size: 26 }
                                Txt { x: Theme.space3 * 2 + 26; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.45; text: "Abrir «" + Shortcuts.cmdName(modelData.cmd) + "»"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Row { anchors.right: delMine.left; anchors.rightMargin: Theme.space4; anchors.verticalCenter: parent.verticalCenter; spacing: 4; Repeater { model: Shortcuts.pretty(modelData.combo); Key { required property string modelData; label: modelData } } }
                                GlassButton { id: delMine; anchors.right: parent.right; anchors.rightMargin: Theme.space2; anchors.verticalCenter: parent.verticalCenter; text: "Quitar"; onClicked: Shortcuts.removeCustom(index) }
                            }
                        }
                    }
                    Column {
                        width: keysPage.cw; spacing: Theme.space3
                        // ── los de fábrica ──
                        Item {
                            width: parent.width; height: 36
                            Label { anchors.verticalCenter: parent.verticalCenter; topPadding: 0; width: parent.width - keyFind.width - (keyReset.visible ? keyReset.width + Theme.space2 : 0); elide: Text.ElideRight; text: "Atajos de AnuraOS" }
                            Rectangle {
                                id: keyFind
                                property alias text: keyFindIn.text
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                width: 200; height: 34; radius: 17; color: Theme.surfaceHigh
                                border.width: 1; border.color: keyFindIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                                Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: "system-search-symbolic"; size: 14; color: Theme.textSecondary }
                                TextInput {
                                    id: keyFindIn
                                    onTextChanged: if (text.trim() !== "") keyTabs.current = 0      // se busca en todos, no solo en la pestaña elegida
                                    anchors { left: parent.left; leftMargin: Theme.space3 + 14 + Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                    clip: true; maximumLength: 40; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                                    Keys.onEscapePressed: e => { if (text !== "") text = ""; else e.accepted = false }
                                    activeFocusOnTab: true; Accessible.name: "Buscar un atajo"
                                    Txt { anchors.fill: parent; visible: keyFindIn.text === ""; text: "Buscar un atajo"; color: Theme.textSecondary }
                                }
                            }
                            GlassButton {
                                visible: Shortcuts.changedCount > 0
                                id: keyReset; anchors { right: keyFind.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                                text: "Restaurar " + Shortcuts.changedCount; label: "Restablecer los atajos"
                                onClicked: { const before = Shortcuts.restoreAll(); Notifs.toast("Atajos restablecidos", "Se aplicaron los predeterminados", "input-keyboard-symbolic", { actions: [{ t: "Deshacer", a: () => Shortcuts.putBack(before) }] }) }
                            }
                            // sin tildes ni mayúsculas, por lo que hace o por sus teclas
                            function plain(s) { return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase() }
                            id: keyList
                            function hits(g) { const q = plain(keyFind.text.trim()); return Shortcuts.defaults.filter(d => Shortcuts.groupOf(d) === g && (!q || plain(d.label).includes(q) || plain(Shortcuts.pretty(Shortcuts.comboOf(d)).join(" + ")).includes(q))) }
                        }
                        Item {
                            width: parent.width; height: 36
                            SegTabs { id: keyTabs; width: Math.min(parent.width, 660); model: ["Todos", "Abrir", "Ventanas", "Escritorios", "Captura y sonido"]; onPicked: i => current = i }
                        }
                        Txt { visible: !Shortcuts.groups.some((g, i) => (keyTabs.current === 0 || keyTabs.current === i + 1) && keyList.hits(g).length > 0); width: parent.width; text: "No hay atajos que coincidan con «" + keyFind.text + "»"; color: Theme.textSecondary }
                        Repeater {
                          model: Shortcuts.groups
                          Column {
                            id: keyGroup
                            required property string modelData
                            required property int index
                            readonly property var items: keyList.hits(modelData)
                            visible: items.length > 0 && (keyTabs.current === 0 || keyTabs.current === index + 1)
                            width: keysPage.cw; spacing: Theme.space2
                            Txt { width: parent.width; topPadding: Theme.space2; text: keyGroup.modelData; color: Theme.textSecondary; font.weight: Font.DemiBold }
                            // un grupo es una sola tarjeta con sus filas, no una pila de tarjetas sueltas
                            Rectangle {
                            width: parent.width; height: krCol.height; radius: Theme.radiusMd; color: Theme.cardFill
                            Column {
                            id: krCol
                            width: parent.width
                            Repeater {
                            model: keyGroup.items
                            Item {
                                id: kr
                                required property var modelData
                                required property int index
                                property bool editing: false
                                                    // dos atajos seguidos para lo mismo
                                                    readonly property bool again: index > 0 && keyGroup.items[index - 1]?.label === modelData.label
                                readonly property string cur: Shortcuts.comboOf(modelData)
                                readonly property bool changed: modelData.combo in Shortcuts.overrides
                                width: keysPage.cw; height: editing ? 46 + editRow.height + Theme.space3 : 46
                                Rectangle { visible: kr.index > 0; x: Theme.space4; width: parent.width - Theme.space4 * 2; height: 1; color: Theme.dividerColor }
                                Rectangle { visible: krH.hovered && !kr.editing; anchors { fill: parent; margins: 3 } radius: Theme.radiusSm; color: Qt.alpha(Theme.textPrimary, 0.05) }
                                HoverHandler { id: krH; onHoveredChanged: { const p = Shortcuts.pretty(kr.cur || ""); if (hovered) keysPage.peek = p; else if (String(keysPage.peek) === String(p)) keysPage.peek = [] } }
                                // cambiado por ti
                                Rectangle { visible: kr.changed; x: 6; y: 20; width: 6; height: 6; radius: 3; color: Theme.accentSolid }
                                Txt { x: Theme.space4; y: 23 - height / 2; width: krSide.x - x - Theme.space3; text: kr.again ? "También con" : modelData.label; color: kr.again ? Theme.textSecondary : Theme.textPrimary; elide: Text.ElideRight }
                                Row {
                                    id: krSide
                                    anchors.right: parent.right; anchors.rightMargin: Theme.space2; y: 5; height: 36
                                    spacing: Theme.space3
                                    Txt { visible: kr.cur === ""; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Desactivado"; color: Theme.textSecondary }
                                    Row {
                                        visible: kr.cur !== ""; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                        Repeater { model: Shortcuts.pretty(kr.cur); Key { required property string modelData; label: modelData } }
                                    }
                                    GlassButton { visible: kr.changed && !kr.editing; text: "Restaurar"; onClicked: Shortcuts.restore(kr.modelData.combo) }
                                    GlassButton { visible: !kr.editing; text: "Cambiar"; onClicked: { editC.setFrom(kr.cur || kr.modelData.combo); kr.editing = true } }
                                }
                                Column {
                                    id: editRow
                                    visible: kr.editing
                                    x: Theme.space4; y: 46
                                    width: parent.width - Theme.space4 * 2
                                    spacing: Theme.space2
                                    ComboEdit { id: editC }
                                    Row {
                                        spacing: Theme.space2
                                        readonly property string clash: editC.key.trim() ? Shortcuts.usedBy(editC.combo, kr.modelData.combo) : ""
                                        GlassButton { accent: true; text: "Guardar"; enabled: editC.key.trim() !== "" && !parent.clash; opacity: enabled ? 1 : 0.5
                                                      onClicked: { Shortcuts.setOverride(kr.modelData.combo, editC.combo); kr.editing = false } }
                                        GlassButton { text: "Desactivar"; onClicked: { Shortcuts.setOverride(kr.modelData.combo, ""); kr.editing = false } }
                                        GlassButton { text: "Cancelar"; onClicked: kr.editing = false }
                                        Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; visible: parent.clash !== ""; text: "En uso por " + parent.clash; color: Theme.warning }
                                    }
                                }
                            }
                            }
                            }
                            }
                          }
                        }
                    }
                }
            }

            // ════ Sonidos ════
            Column {
                id: snd
                visible: win.page === "sonidos"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                readonly property bool off: Prefs.sound === "ninguno"
                // lo que está sonando: el dibujo se llena a la par
                property string nowTheme: ""
                property string nowEvent: ""
                property real at: 0
                function sample(theme, event) {
                    nowTheme = theme; nowEvent = event
                    run.stop(); run.duration = Shapes.shapes[theme][event].ms; run.start()
                    Notifs.play(event, theme)
                }
                NumberAnimation { id: run; target: snd; property: "at"; from: 0; to: 1; onFinished: { snd.nowTheme = ""; snd.nowEvent = "" } }

                // dibujo del sonido
                component Wave: Row {
                    id: wv
                    property string theme
                    property string event: "aviso"
                    property color ink: Theme.accentPurple
                    property bool chosen: false
                    readonly property bool live: snd.nowTheme === theme && snd.nowEvent === event
                    readonly property var bars: Shapes.shapes[theme]?.[event]?.v ?? []
                    height: 22; spacing: 2
                    Repeater {
                        model: wv.bars.length
                        Rectangle {
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0.8, (wv.width - wv.spacing * (wv.bars.length - 1)) / wv.bars.length); radius: width / 2
                            height: Math.max(2, wv.height * wv.bars[index] / 100)
                            color: wv.live && index / wv.bars.length <= snd.at || wv.chosen && !wv.live ? wv.ink : Theme.textSecondary
                            opacity: wv.live && index / wv.bars.length <= snd.at ? 1 : wv.chosen ? 0.75 : 0.5
                        }
                    }
                }

                SectionTitle { title: "Sonidos"; sub: "Los temas cambian todos los sonidos del escritorio. Selecciona uno para escucharlo." }
                // un solo interruptor: antes «Sonidos del sistema» encendido convivía con «Sin sonidos» apagado
                ToggleRow { property string last: "original"      // al volver a encender, el que estaba
                            title: "Sonidos del escritorio"; sub: checked ? "Activados" : "Todos los sonidos desactivados"; checked: !snd.off
                            onToggled: on => { if (!on) last = Prefs.sound; Prefs.set("sound", on ? last : "ninguno"); if (on) snd.sample(last, "aviso") } }
                SliderRow {
                    title: "Volumen de las notificaciones"; from: 10; to: 100; value: Prefs.soundVolume * 100; suffix: " %"
                    enabled: !snd.off; opacity: enabled ? 1 : 0.45
                    onMoved: v => { Prefs.set("soundVolume", Math.round(v) / 100); tryIt.restart() }
                    Timer { id: tryIt; interval: 350; onTriggered: snd.sample(Prefs.sound, "aviso") }      // al soltar, se oye cómo quedó
                }
                Grid {
                    id: packs
                    columns: width > 760 ? 4 : 2; spacing: Theme.space3; width: parent.width
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    // en silencio los paquetes se atenúan: siguen eligibles, pero se nota que están en pausa
                    opacity: snd.off ? 0.45 : 1
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    Repeater {
                        model: [["original", "Original", "Campanas de cristal suaves"], ["cristal", "Cristal", "Campanas brillantes"],
                                ["zen", "Zen", "Kalimba y madera"], ["espacial", "Espacial", "Sintetizadores con eco"],
                                ["minimo", "Mínimo", "Toques cortos y sutiles"], ["burbujas", "Burbujas", "Burbujas de agua"],
                                ["piano", "Piano", "Notas de piano suaves"], ["synthwave", "Synthwave", "Estilo ochentero"]]
                        Rectangle {
                            id: pack
                            required property var modelData
                            readonly property bool on: Prefs.sound === modelData[0]
                            function pick() { Prefs.set("sound", modelData[0]); snd.sample(modelData[0], "aviso") }
                            width: packs.cw; height: 104; radius: Theme.radiusMd
                            color: packM.pressed ? Theme.pressTint : packM.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            border.width: on ? 2 : 1; border.color: on ? Theme.accentPurple : Theme.innerBorder
                            Column {
                                x: Theme.space3; y: Theme.space3; width: parent.width - x * 2
                                Txt { width: parent.width - 24; text: pack.modelData[1]; font.weight: Font.DemiBold }
                                Txt { width: parent.width; text: pack.modelData[2]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                            }
                            Rectangle {
                                visible: scale > 0.02; scale: pack.on ? 1 : 0
                                Behavior on scale { enabled: !Prefs.calm; SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.005 } }
                                anchors { right: parent.right; top: parent.top; margins: Theme.space3 }
                                width: 18; height: 18; radius: 9; color: Theme.accentSolid
                                Icon { anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 11; tinted: true; color: "white" }
                            }
                            Wave { theme: pack.modelData[0]; chosen: pack.on; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 } height: 30 }
                            MouseArea { id: packM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pack.pick() }
                            KeyArea { gap: 0; name: "Sonido " + pack.modelData[1]; role: Accessible.RadioButton; checked: pack.on; onActivated: pack.pick() }
                        }
                    }
                }

                Txt { width: parent.width; topPadding: Theme.space2; text: "Qué suena"; font.pixelSize: Theme.bodySize + 2; font.weight: Font.DemiBold }
                Grid {
                    id: evs
                    columns: width > 760 ? 2 : 1; spacing: Theme.space2; width: parent.width
                    enabled: !snd.off; opacity: enabled ? 1 : 0.45
                    readonly property var actions: ["captura", "conectado", "papelera", "listo"]
                    // «También en acciones» apagaba las cuatro juntas: al encender una, las otras siguen calladas
                    function put(e, on) {
                        let l = Prefs.mutedSounds.filter(x => x !== e)
                        if (!on) l = l.concat([e])
                        else if (!Prefs.systemSounds && actions.includes(e)) { l = l.filter(x => !actions.includes(x)).concat(actions.filter(x => x !== e)); Prefs.set("systemSounds", true) }
                        Prefs.set("mutedSounds", l)
                        if (on) snd.sample(Prefs.sound, e)
                    }
                    Repeater {
                        model: [["aviso", "Notificaciones", "Notificaciones de las apps"], ["tiempo", "Temporizador", "Fin del temporizador"],
                                ["captura", "Captura de pantalla", "Al guardar o copiar una captura"], ["conectado", "USB conectado", "Al conectar una unidad"],
                                ["papelera", "Papelera", "Al vaciarla"], ["listo", "Modo Juego", "Al activarlo"]]
                        Rectangle {
                            id: ev
                            required property var modelData
                            readonly property bool on: Notifs.soundOn(modelData[0]) && (Prefs.mutedSounds, Prefs.systemSounds, true)
                            readonly property string pack: snd.off ? "original" : Prefs.sound
                            width: (evs.width - evs.spacing * (evs.columns - 1)) / evs.columns; height: 60; radius: Theme.radiusMd; color: Theme.cardFill
                            GlassButton {
                                id: evPlay
                                x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                                width: 34; height: 34; horizontalPadding: 0; themeIcon: "media-playback-start-symbolic"; label: "Escuchar: " + ev.modelData[1]
                                onClicked: snd.sample(ev.pack, ev.modelData[0])
                            }
                            Column {
                                anchors { left: evPlay.right; leftMargin: Theme.space3; right: evWave.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                                Txt { width: parent.width; text: ev.modelData[1]; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Txt { width: parent.width; text: ev.modelData[2]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                            }
                            Wave { id: evWave; theme: ev.pack; event: ev.modelData[0]; width: ev.width < 420 ? 56 : 108; spacing: ev.width < 420 ? 0.5 : 2; opacity: ev.on ? 1 : 0.4
                                   anchors { right: evSw.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } }
                            Switch { id: evSw; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                                     label: ev.modelData[1]; checked: ev.on; onToggled: on => evs.put(ev.modelData[0], on) }
                        }
                    }
                }

                // ecualizador de 10 bandas: un filtro aparte que sigue a la salida elegida (Equalizer.qml)
                SectionTitle { title: "Ecualizador"; sub: "Ajusta graves, voces y agudos de todo lo que suena. Se aplica a la salida que estés usando: parlantes, audífonos o Bluetooth." }
                ToggleRow { title: "Ecualizador"; icon: "multimedia-equalizer-symbolic"; sub: Equalizer.on ? (Equalizer.presets.find(p => p.id === Prefs.eqPreset) || { t: "Personalizado" }).t : "Desactivado"
                            checked: Equalizer.on; onToggled: on => Equalizer.setOn(on) }
                Flow {
                    width: parent.width; spacing: Theme.space2
                    opacity: Equalizer.on ? 1 : 0.5
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    Repeater {
                        model: Equalizer.presets
                        Rectangle {
                            id: eqChip
                            required property var modelData
                            readonly property bool on: Prefs.eqPreset === modelData.id
                            width: eqChipT.implicitWidth + Theme.space4 * 2; height: 36; radius: height / 2
                            color: on ? Theme.accent : eqChipM.containsMouse ? Theme.hoverTint : Theme.cardFill
                            border.width: on ? 0 : 1; border.color: Theme.border
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            Txt { id: eqChipT; anchors.centerIn: parent; text: eqChip.modelData.t; font.weight: Font.DemiBold
                                  color: eqChip.on ? "white" : Theme.textPrimary }
                            MouseArea { id: eqChipM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { Equalizer.usePreset(eqChip.modelData.id); if (!Equalizer.on) Equalizer.setOn(true) } }
                            KeyArea { name: "Ecualizador: " + eqChip.modelData.t; radius: eqChip.radius; onActivated: eqChipM.clicked(null) }
                        }
                    }
                }
                // las 10 bandas: arrastrar hacia arriba sube, doble clic vuelve a 0; la curva une los puntos
                Rectangle {
                    id: eqCard
                    width: parent.width; height: 236; radius: Theme.radiusMd
                    color: Theme.cardFill
                    opacity: Equalizer.on ? 1 : 0.5
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    readonly property real top_: 34
                    readonly property real track: height - top_ - 40
                    readonly property real colW: (width - Theme.space4 * 2) / 10
                    function yOf(db) { return top_ + track * (1 - (db + Equalizer.range) / (Equalizer.range * 2)) }
                    // línea de 0 dB
                    Rectangle { x: Theme.space4; width: parent.width - Theme.space4 * 2; height: 1; y: eqCard.yOf(0); color: Theme.border }
                    Txt { x: 6; y: eqCard.yOf(0) - height / 2; text: "0"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                    Txt { x: 6; y: eqCard.top_ - height / 2; text: "+12"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                    Txt { x: 6; y: eqCard.top_ + eqCard.track - height / 2; text: "−12"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                    Canvas {
                        id: eqCurve
                        anchors.fill: parent
                        readonly property var g: Prefs.eqGains
                        onGChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            const pts = g.map((v, i) => [Theme.space4 + eqCard.colW * (i + 0.5), eqCard.yOf(v)])
                            c.beginPath(); c.moveTo(pts[0][0], pts[0][1])
                            for (let i = 1; i < pts.length; i++) {
                                const mx = (pts[i - 1][0] + pts[i][0]) / 2
                                c.bezierCurveTo(mx, pts[i - 1][1], mx, pts[i][1], pts[i][0], pts[i][1])
                            }
                            c.lineWidth = 2; c.strokeStyle = Theme.accent; c.stroke()
                            c.lineTo(pts[pts.length - 1][0], eqCard.yOf(0)); c.lineTo(pts[0][0], eqCard.yOf(0)); c.closePath()
                            c.fillStyle = Qt.alpha(Theme.accent, 0.12); c.fill()
                        }
                    }
                    Repeater {
                        model: 10
                        Item {
                            id: band
                            required property int index
                            readonly property real db: Prefs.eqGains[index] ?? 0
                            x: Theme.space4 + eqCard.colW * index; width: eqCard.colW; height: eqCard.height
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 8; text: (band.db > 0 ? "+" : "") + band.db.toFixed(band.db % 1 ? 1 : 0)
                                  color: band.db !== 0 ? Theme.textPrimary : Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 } }
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: eqCard.top_; width: 4; height: eqCard.track; radius: 2; color: Qt.alpha(Theme.textPrimary, 0.09) }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: bandM.pressed || bandM.containsMouse ? 18 : 14; height: width; radius: width / 2
                                y: eqCard.yOf(band.db) - height / 2
                                color: Theme.accent; border.width: 2; border.color: "white"
                                Behavior on width { NumberAnimation { duration: Motion.fast } }
                                Behavior on y { enabled: !bandM.pressed && !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                            }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: eqCard.height - 28; text: Equalizer.freqs[band.index]
                                  color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                            MouseArea {
                                id: bandM
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.SizeVerCursor
                                function at(y) { Equalizer.setGain(band.index, (1 - (y - eqCard.top_) / eqCard.track) * Equalizer.range * 2 - Equalizer.range) }
                                onPressed: m => { if (!Equalizer.on) Equalizer.setOn(true); at(m.y) }
                                onPositionChanged: m => { if (pressed) at(m.y) }
                                onDoubleClicked: Equalizer.setGain(band.index, 0)
                            }
                            KeyArea { name: "Banda de " + Equalizer.freqs[band.index] + " hercios"; radius: 8
                                      onActivated: Equalizer.setGain(band.index, band.db >= Equalizer.range ? 0 : band.db + 1) }
                        }
                    }
                }
            }

            // ════ Juegos: ajustes por juego (anura-juego) y «¿El juego no abre?» ════
            Column {
                id: juegos
                visible: win.page === "juegos"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                property var games: []           // [{ id, nombre, tamano, portada, cuando }]
                property var others: []          // de Heroic y Lutris: [{ nombre, portada, abrir, tienda }]
                property bool loaded: false
                property string open: ""         // appid desplegado
                property var cfg: ({})           // ajustes del juego desplegado
                property bool cfgReady: false    // ya se leyeron: antes, un clic guardaba solo ese ajuste y borraba los demás
                property bool hybrid: false      // portátil con gráfica dedicada: sin elegir nada, el juego la usa
                property var diag: null          // diagnóstico del juego desplegado
                property bool prefixArmed: false
                property var steam: null         // { usado, instalados: [appid], listos: [appid], abierto, flatpak }
                property string steamArmed: ""   // con Steam abierto se pide un segundo toque: hay que cerrarlo
                function linked(id) { return !!steam && steam.listos.indexOf(id) >= 0 }
                function pending(id) { return !!steam && steam.usado && steam.instalados.indexOf(id) >= 0 && !linked(id) }
                readonly property bool onlyFlatpak: !!steam && !steam.usado && steam.flatpak
                function link(id) {
                    if (steamProc.running) return
                    if (steam && steam.abierto && steamArmed !== id) { steamArmed = id; steamDisarm.restart(); return }
                    steamArmed = ""
                    steamProc.command = ["anura-juegos", "steam-activar", id]; steamProc.running = true
                }
                Timer { id: prefixDisarm; interval: 6000; onTriggered: juegos.prefixArmed = false }
                function size(b) { return b >= 1e9 ? (b / 1e9).toFixed(1).replace(".", ",") + " GB" : Math.max(1, Math.round(b / 1e6)) + " MB" }
                function toggle(id) {
                    prefixArmed = false
                    if (open === id) { open = ""; return }
                    open = id; cfg = ({}); cfgReady = false; diag = null
                    // se corta la lectura del juego anterior: si llegaba tarde, sus ajustes se guardaban en este
                    cfgProc.running = false; diagProc.running = false
                    cfgProc.command = ["anura-juegos", "ajustes", id]; cfgProc.running = true
                    diagProc.command = ["anura-juegos", "diagnostico", id]; diagProc.running = true
                }
                function set(k, v) {
                    if (!cfgReady) return
                    const c = Object.assign({}, cfg); c[k] = v; cfg = c
                    saveProc.todo = saveProc.todo.filter(t => t[0] !== open).concat([[open, JSON.stringify(c)]])
                    saveProc.next()
                }
                // de a uno y en orden: con dos clics seguidos, el primero podía terminar después y dejar lo viejo
                Process {
                    id: saveProc
                    property var todo: []
                    function next() {
                        if (running || !todo.length) return
                        command = ["anura-juegos", "ajustes"].concat(todo[0]); todo = todo.slice(1); running = true
                    }
                    onExited: code => {
                        if (code !== 0) Notifs.toast("No se pudo guardar el ajuste del juego", "Comprueba el espacio en disco y vuelve a intentarlo", "dialog-warning-symbolic")
                        Qt.callLater(next)
                    }
                }
                Process { running: win.page === "juegos"; command: ["anura-dgpu-run", "--hay"]; onExited: code => juegos.hybrid = code === 0 }
                Connections {
                    target: win
                    function onPageChanged() { if (win.page === "juegos") steamState.running = true; if (win.page === "juegos") { listProc.running = true; otherProc.running = true } }
                }
                Process {
                    id: listProc
                    command: ["anura-juegos", "lista"]
                    stdout: StdioCollector { onStreamFinished: { try { juegos.games = JSON.parse(text) } catch (e) { juegos.games = [] } juegos.loaded = true } }
                }
                Process {
                    id: otherProc
                    command: ["anura-juegos", "otros"]
                    stdout: StdioCollector { onStreamFinished: { try { juegos.others = JSON.parse(text) } catch (e) { juegos.others = [] } } }
                }
                Process { id: cfgProc; stdout: StdioCollector { onStreamFinished: {
                    try { juegos.cfg = JSON.parse(text); juegos.cfgReady = true }
                    catch (e) { if (text !== "") Notifs.toast("No se pudieron leer los ajustes del juego", "Cierra el juego en la lista y vuelve a abrirlo", "dialog-warning-symbolic") }
                } } }
                // cortada al abrir otro juego (15) llega vacía: no es una respuesta, y se leía «sin reportes» y «sin antitrampas»
                Process { id: diagProc; stdout: StdioCollector { onStreamFinished: { try { juegos.diag = JSON.parse(text) } catch (e) { if (text !== "") juegos.diag = ({}) } } }
                          onExited: code => { if (code !== 0 && code !== 15) juegos.diag = ({}) } }
                Process {
                    id: fixProc
                    property string what: ""
                    onExited: code => {
                        if (code !== 0) Notifs.toast(what === "shaders" ? "No se pudieron eliminar los shaders" : "No se pudo restablecer el prefijo", "Cierra el juego y Steam, y vuelve a intentarlo", "dialog-warning-symbolic")
                        else if (what === "shaders") Notifs.toast("Shaders eliminados", "Steam los generará de nuevo al abrir el juego", "edit-clear-all-symbolic")
                        else Notifs.toast("Prefijo de Proton restablecido", "Steam creará uno nuevo al abrir el juego. El anterior se conservó como respaldo.", "edit-undo-symbolic")
                        diagProc.running = true
                    }
                }
                // ── Tu biblioteca: los de Steam, Heroic y Lutris juntos ──
                property var sel: null           // juego abierto
                property string find: ""
                property int order: 0            // 0 recientes, 1 nombre, 2 tamaño (Heroic y Lutris no lo dicen)
                property bool full: false
                readonly property int total: games.length + others.length
                readonly property var shelf: {
                    const plain = t => t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
                    const l = games.map(x => ({ key: "s" + x.id, id: x.id, nombre: x.nombre, portada: x.portada || "", cuando: x.cuando || 0, tamano: x.tamano, tienda: "Steam", abrir: "steam://rungameid/" + x.id }))
                        .concat(others.map(x => ({ key: x.abrir, id: "", nombre: x.nombre, portada: x.portada || "", cuando: x.cuando || 0, tamano: 0, tienda: x.tienda, abrir: x.abrir })))
                        .filter(x => plain(x.nombre).includes(plain(find.trim())))
                    const byName = (a, b) => a.nombre.localeCompare(b.nombre)
                    return l.sort(order === 1 ? byName : order === 2 ? (a, b) => b.tamano - a.tamano || byName(a, b) : (a, b) => b.cuando - a.cuando || byName(a, b))
                }
                function pick(g) {
                    const same = sel && sel.key === g.key
                    open = ""; prefixArmed = false
                    sel = same ? null : g
                    if (sel && g.id) toggle(g.id)
                    if (sel) pageFlick.contentY = 0      // el panel se abre arriba de las portadas
                }
                property double _played: 0
                function play(g) {
                    if (Date.now() - _played < 3000) return      // abrir tarda: los clics repetidos lo lanzaban dos veces
                    _played = Date.now()
                    Notifs.toast("Abriendo " + g.nombre, "", "applications-games-symbolic")
                    Quickshell.execDetached(["xdg-open", g.abrir])
                }
                function ago(t) {
                    if (!t) return "Sin jugar"
                    const d = Math.floor((new Date().setHours(0, 0, 0, 0) - new Date(t * 1000).setHours(0, 0, 0, 0)) / 86400000)
                    return d <= 0 ? "Jugado hoy" : d === 1 ? "Jugado ayer" : d < 30 ? "Hace " + d + " días" : d < 60 ? "Hace un mes" : d < 365 ? "Hace " + Math.floor(d / 30) + " meses" : "Hace más de un año"
                }
                component Cover: ClippingRectangle {
                    id: cvr
                    property string art
                    property string title
                    property bool zoom: false
                    radius: Theme.radiusSm; color: Theme.tonalContainer
                    Image { id: cvImg; anchors.fill: parent; source: cvr.art ? Paths.url(cvr.art) : ""; sourceSize.width: 320; fillMode: Image.PreserveAspectCrop; asynchronous: true
                            scale: cvr.zoom && !Prefs.calm ? 1.05 : 1; Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } } }
                    // sin portada: su nombre, no un hueco igual para todos
                    Column { visible: cvImg.status !== Image.Ready; anchors.centerIn: parent; width: parent.width - Theme.space3 * 2; spacing: Theme.space2
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "applications-games-symbolic"; size: 26; tinted: true; color: Theme.inkOnTonal }
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: cvr.title; color: Theme.inkOnTonal; font.weight: Font.DemiBold; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight } }
                }

                SectionTitle { title: "Juegos"; sub: "Biblioteca de Steam, Heroic y Lutris. Selecciona un juego para ver sus opciones y su compatibilidad." }
                Item { width: 1; height: Theme.space2 }

                Txt { visible: !juegos.loaded; width: parent.width; color: Theme.textSecondary; text: "Buscando juegos…" }
                // sin juegos: por dónde empezar
                Rectangle {
                    visible: juegos.loaded && juegos.total === 0
                    width: parent.width; height: noneCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd; color: Theme.cardFill
                    Rectangle { id: noneIc; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: 56; height: 56; radius: 16; color: Theme.tonalContainer
                                Icon { anchors.centerIn: parent; themeName: "applications-games-symbolic"; size: 28; tinted: true; color: Theme.inkOnTonal } }
                    Column {
                        id: noneCol
                        anchors { left: noneIc.right; leftMargin: Theme.space4; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space3
                        Column { width: parent.width; spacing: 2
                            Txt { width: parent.width; text: "No hay juegos instalados"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
                            Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2
                                  text: "Los juegos aparecerán aquí al instalarlos. Heroic incluye los de Epic, GOG y Amazon." } }
                        Flow { width: parent.width; spacing: Theme.space2
                            GlassButton { accent: true; themeIcon: "steam"; text: "Abrir Steam"; onClicked: Quickshell.execDetached(["steam"]) }
                            GlassButton { text: "Heroic en la Tienda"; onClicked: Overlays.app("store", "Heroic") }
                            GlassButton { text: "Lutris en la Tienda"; onClicked: Overlays.app("store", "Lutris") } }
                    }
                }
                // Los ajustes llegan al juego por sus opciones de lanzamiento: se ponen solas, sin copiar nada en Steam
                Process {
                    id: steamState
                    command: ["anura-juegos", "steam-estado"]
                    stdout: StdioCollector { onStreamFinished: { try { juegos.steam = JSON.parse(text) } catch (e) { juegos.steam = null } } }
                }
                Timer { id: steamDisarm; interval: 6000; onTriggered: juegos.steamArmed = "" }
                Process {
                    id: steamProc
                    stderr: StdioCollector { id: steamErr }
                    onExited: code => {
                        const e = steamErr.text.trim().split("\n").pop()
                        if (code === 0) Notifs.toast("Listo", "Los cambios se aplicarán la próxima vez que abras el juego", "emblem-ok-symbolic")
                        else Notifs.toast("No se pudo activar en Steam", ({ "jugando": "Cierra el juego en ejecución y vuelve a intentarlo", "no-cierra": "Steam sigue abierto. Ciérralo desde su menú y vuelve a intentarlo",
                                                                           "sin-steam": "Abre Steam e inicia sesión para continuar", "no-valida": "No se pudo guardar la configuración de Steam" })[e] ?? "No se realizaron cambios en Steam", "dialog-warning-symbolic")
                        steamState.running = true
                    }
                }
                Rectangle {
                    visible: juegos.games.length > 0 && !!juegos.steam
                    width: parent.width; height: howCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd
                    color: Theme.cardFill; border.width: 1; border.color: missing > 0 ? Theme.accentPurple : Theme.innerBorder
                    readonly property int missing: juegos.steam && juegos.steam.usado ? juegos.games.filter(g => juegos.pending(g.id)).length : 0
                    Column {
                        id: howCol
                        anchors { left: parent.left; leftMargin: Theme.space4; right: allBtn.visible ? allBtn.left : parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Txt { width: parent.width; font.weight: Font.DemiBold
                              text: juegos.onlyFlatpak ? "Steam está instalado como Flatpak" : !juegos.steam || !juegos.steam.usado ? "Steam requiere una configuración inicial" : parent.parent.missing === 0 ? "Todos los juegos usan estos ajustes"
                                  : parent.parent.missing === 1 ? "1 juego todavía no usa estos ajustes" : parent.parent.missing + " juegos todavía no usan estos ajustes" }
                        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3
                              text: juegos.onlyFlatpak ? "Esta versión está aislada del sistema y no admite estos ajustes. Instala la versión nativa de Steam desde Anura Store."
                                  : !juegos.steam || !juegos.steam.usado ? "Inicia sesión en Steam para activar estos ajustes."
                                  : parent.parent.missing === 0 ? "Los cambios se aplican la próxima vez que abras el juego." : "Se activan en Steam. Si está abierto, se reiniciará." }
                    }
                    GlassButton {
                        id: allBtn
                        visible: parent.missing > 0
                        anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        accent: true
                        text: steamProc.running ? "Activando…" : juegos.steamArmed === "todos" ? "Cerrar Steam y activar" : "Activar en todos"
                        onClicked: juegos.link("todos")
                    }
                }

                // el juego elegido
                Rectangle {
                    id: gp
                    visible: juegos.sel !== null
                    readonly property var g: juegos.sel ?? ({ nombre: "", portada: "", tienda: "", id: "", cuando: 0, tamano: 0 })
                    width: parent.width; height: Math.max(gpCover.height, det.implicitHeight) + Theme.space4 * 2; radius: Theme.radiusMd
                    color: Theme.cardFill; border.width: 1; border.color: Qt.alpha(Theme.accentPurple, 0.45)
                    Cover { id: gpCover; x: Theme.space4; y: Theme.space4; width: 150; height: 225; art: gp.g.portada; title: gp.g.nombre }
                    Column {
                        id: det
                        anchors { left: gpCover.right; leftMargin: Theme.space4; right: parent.right; rightMargin: Theme.space4 }
                        y: Theme.space4; spacing: Theme.space2
                        Item {
                            width: parent.width; height: 44
                            Column {
                                anchors { left: parent.left; right: gpBtns.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                Txt { width: parent.width; text: gp.g.nombre; font.pixelSize: Theme.titleSize; font.weight: Font.Bold; elide: Text.ElideRight }
                                Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight
                                      text: gp.g.tienda + " · " + juegos.ago(gp.g.cuando) + (gp.g.tamano > 0 ? " · " + juegos.size(gp.g.tamano) : "") }
                            }
                            Row {
                                id: gpBtns
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: Theme.space2
                                GlassButton { accent: true; themeIcon: "media-playback-start-symbolic"; text: "Jugar"; label: "Jugar a " + gp.g.nombre; onClicked: juegos.play(gp.g) }
                                GlassButton { width: height; horizontalPadding: 0; themeIcon: "window-close-symbolic"; label: "Cerrar los ajustes del juego"; onClicked: juegos.pick(gp.g) }
                            }
                        }
                        Txt { visible: gp.g.id === ""; width: parent.width; color: Theme.textSecondary; wrapMode: Text.WordWrap
                              text: "Configura este juego en " + gp.g.tienda + ", en las opciones del juego. En equipos con dos gráficas ya usa la dedicada." }
                        Column {
                            visible: gp.g.id !== ""
                            width: parent.width; spacing: Theme.space2
                            enabled: juegos.cfgReady
                            Rectangle {
                                visible: juegos.pending(juegos.open)
                                width: parent.width; height: 48; radius: Theme.radiusXs + 4; color: Qt.alpha(Theme.warning, 0.12)
                                Txt { anchors { left: parent.left; leftMargin: Theme.space3; right: oneBtn.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                      text: "Este juego no usa estos ajustes"; elide: Text.ElideRight }
                                GlassButton {
                                    id: oneBtn
                                    anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                                    accent: true
                                    text: steamProc.running ? "Activando…" : juegos.steamArmed === juegos.open ? "Cerrar Steam y activar" : "Activar en Steam"
                                    onClicked: juegos.link(juegos.open)
                                }
                            }
                            Grid {
                                id: opts
                                columns: width > 640 ? 2 : 1; spacing: Theme.space2; width: parent.width
                                readonly property real cw: (width - spacing * (columns - 1)) / columns
                            ToggleRow { width: opts.cw; icon: "video-display-symbolic"; title: "Gráfica dedicada"; sub: "En portátiles con dos gráficas, usa la de mayor rendimiento"; checked: juegos.cfg.gpu ?? juegos.hybrid; onToggled: on => juegos.set("gpu", on) }
                            ToggleRow { width: opts.cw; icon: "utilities-system-monitor-symbolic"; title: "FPS en pantalla"; sub: "Cuadros por segundo, temperaturas y uso de la gráfica"; checked: !!juegos.cfg.mangohud; onToggled: on => juegos.set("mangohud", on) }
                            ToggleRow { width: opts.cw; icon: "preferences-desktop-display-symbolic"; title: "Menor latencia (Wayland)"; sub: "Reduce el retraso de los controles. Desactívalo si el juego presenta problemas"; checked: !!juegos.cfg.wayland; onToggled: on => juegos.set("wayland", on) }
                            ToggleRow { width: opts.cw; icon: "zoom-in-symbolic"; title: "Más FPS (FSR)"; sub: "Reduce la resolución interna y escala la imagen. Requiere pantalla completa"; checked: !!juegos.cfg.fsr; onToggled: on => juegos.set("fsr", on) }
                            }
                            Txt { width: parent.width; font.weight: Font.DemiBold; topPadding: Theme.space2; text: "Imagen y límite de FPS" }
                            Flow {
                                width: parent.width; spacing: Theme.space2
                                Repeater {
                                    model: [["", "Predeterminado del juego"], ["fsr", "1080p agrandado (FSR)"], ["hdr", "HDR"], ["60", "60 FPS"], ["120", "120 FPS"], ["144", "144 FPS"]]
                                    GlassButton {
                                        required property var modelData
                                        text: modelData[1]; accent: (juegos.cfg.gamescope || "") === modelData[0]
                                        onClicked: juegos.set("gamescope", modelData[0])
                                    }
                                }
                            }
                            // ¿El juego no abre?
                            Txt { width: parent.width; font.weight: Font.DemiBold; topPadding: Theme.space3; text: "Solución de problemas" }
                            Txt { visible: !juegos.diag; width: parent.width; color: Theme.textSecondary; text: "Consultando ProtonDB y la compatibilidad del antitrampas…" }
                            Repeater {
                                model: !juegos.diag ? [] : [
                                    { i: "starred-symbolic",
                                      c: ({ platinum: "#9CD6FF", gold: "#F5C14B", silver: "#C9CED6", bronze: "#D08B5B", borked: Theme.error })[juegos.diag.protondb] ?? Theme.textSecondary,
                                      t: juegos.diag.protondb ? "ProtonDB: " + ({ platinum: "Platino · funciona sin problemas", gold: "Oro · funciona con ajustes menores", silver: "Plata · funciona con problemas menores", bronze: "Bronce · se inicia, pero presenta problemas", borked: "No funciona" })[juegos.diag.protondb] + " (" + juegos.diag.protondb_total + " reportes)"
                                         : juegos.diag.sin_red ? "ProtonDB: sin conexión" : "ProtonDB: sin informes" },
                                    { i: "security-high-symbolic",
                                      c: ({ Supported: Theme.success, Running: Theme.success, Planned: Theme.warning, Broken: Theme.error, Denied: Theme.error })[juegos.diag.antitrampas] ?? Theme.textSecondary,
                                      t: juegos.diag.antitrampas ? "Antitrampas (" + juegos.diag.antitrampas_nombres.join(", ") + "): " + ({ Supported: "compatible con Linux", Running: "funciona sin soporte oficial", Planned: "soporte planeado", Broken: "roto en Linux", Denied: "bloqueado por el desarrollador, no es compatible" })[juegos.diag.antitrampas]
                                         : "No se detectó antitrampas" },
                                    { i: "drive-harddisk-symbolic", c: Theme.textSecondary,
                                      t: juegos.diag.shaders ? "Caché de shaders: " + juegos.size(juegos.diag.shaders) : "Sin caché de shaders" }
                                ]
                                Row {
                                    required property var modelData
                                    spacing: Theme.space2
                                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 14; color: modelData.c; tinted: true }
                                    Txt { anchors.verticalCenter: parent.verticalCenter; width: det.width - 24; text: modelData.t; wrapMode: Text.WordWrap; font.pixelSize: Theme.labelSize + 1 }
                                }
                            }
                            Row {
                                spacing: Theme.space2; topPadding: Theme.space1
                                GlassButton {
                                    themeIcon: "edit-clear-all-symbolic"; text: "Borrar shaders"
                                    visible: !!juegos.diag && juegos.diag.shaders > 0
                                    onClicked: { if (fixProc.running) return; fixProc.what = "shaders"; fixProc.command = ["anura-juegos", "limpiar-shaders", juegos.open]; fixProc.running = true }
                                }
                                // el prefijo guarda configuraciones y a veces partidas: no se borra, se aparta como respaldo
                                GlassButton {
                                    themeIcon: "edit-undo-symbolic"; danger: juegos.prefixArmed
                                    text: juegos.prefixArmed ? "Selecciona de nuevo para restablecerlo" : "Restablecer"
                                    visible: !!juegos.diag && juegos.diag.prefijo
                                    onClicked: {
                                        if (!juegos.prefixArmed) { juegos.prefixArmed = true; prefixDisarm.restart(); return }
                                        juegos.prefixArmed = false
                                        if (fixProc.running) return; fixProc.what = "prefijo"; fixProc.command = ["anura-juegos", "reiniciar-prefijo", juegos.open]; fixProc.running = true
                                    }
                                }
                            }
                            Txt { visible: !!juegos.diag && juegos.diag.prefijo; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap
                                  text: "Restablecer crea una carpeta de Proton nueva al abrir el juego y conserva la anterior como respaldo. Las partidas en la nube se sincronizan automáticamente." }
                        }
                    }
                }

                // las portadas
                Item {
                    visible: juegos.total > 0
                    width: parent.width; height: 40
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width - gTools.width - Theme.space3; elide: Text.ElideRight; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold
                          text: juegos.total === 1 ? "1 juego instalado" : juegos.total + " juegos instalados" }
                    Row {
                        id: gTools
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: Theme.space2
                        Rectangle {
                            visible: juegos.total > 6
                            width: 180; height: 36; radius: Theme.radiusXs + 2; color: Theme.surfaceHigh
                            border.width: 1; border.color: gFind.activeFocus ? Theme.accentPurple : Theme.borderSpecular
                            TextInput {
                                id: gFind
                                anchors { fill: parent; leftMargin: Theme.space3; rightMargin: Theme.space3 }
                                verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 40
                                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                                Accessible.role: Accessible.EditableText; Accessible.name: "Buscar en tu biblioteca"
                                onTextChanged: juegos.find = text
                                Keys.onEscapePressed: ev => { if (text !== "") text = ""; else ev.accepted = false }
                                Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: gFind.text === ""; text: "Buscar"; color: Theme.textSecondary }
                            }
                        }
                        SegTabs { visible: juegos.total > 1; width: 270; model: ["Recientes", "Nombre", "Tamaño"]; current: juegos.order; onPicked: i => juegos.order = i }
                    }
                }
                Grid {
                    id: covers
                    visible: juegos.total > 0
                    columns: Math.max(4, Math.floor((width + spacing) / 158)); spacing: Theme.space3; width: parent.width
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    readonly property int fit: columns * 2      // dos filas; el resto, con «Ver todos»
                    Repeater {
                        model: juegos.full || juegos.find !== "" ? juegos.shelf : juegos.shelf.slice(0, covers.fit)
                        Item {
                            id: cv
                            required property var modelData
                            readonly property bool on: juegos.sel !== null && juegos.sel.key === modelData.key
                            width: covers.cw; height: cvArt.height + 44
                            scale: cvTap.pressed ? 0.97 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.press; easing.type: Easing.OutQuad } }
                            Cover { id: cvArt; width: parent.width; height: width * 1.5; art: cv.modelData.portada; title: cv.modelData.nombre; zoom: cvH.hovered }
                            Rectangle { anchors.fill: cvArt; radius: Theme.radiusSm; color: "transparent"; border.width: cv.on ? 3 : 1; border.color: cv.on ? Theme.accentPurple : Theme.innerBorder }
                            HoverHandler { id: cvH; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: cvTap; onTapped: juegos.pick(cv.modelData) }
                            KeyArea { id: cvK; name: "Ajustes de " + cv.modelData.nombre; onActivated: juegos.pick(cv.modelData) }
                            // aún no usa los ajustes de aquí
                            Rectangle { visible: cv.modelData.id !== "" && juegos.pending(cv.modelData.id); anchors { left: cvArt.left; top: cvArt.top; margins: Theme.space2 } width: 10; height: 10; radius: 5; color: Theme.warning; border.width: 1; border.color: "white" }
                            Rectangle {
                                anchors { right: cvArt.right; bottom: cvArt.bottom; margins: Theme.space2 }
                                visible: opacity > 0; opacity: cvH.hovered || cvK.activeFocus ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                                width: 40; height: 40; radius: 20; color: cvP.containsMouse ? Theme.accentSolid : "white"
                                Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 17; tinted: true; color: cvP.containsMouse ? "white" : Theme.ink }
                                MouseArea { id: cvP; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: juegos.play(cv.modelData)
                                            Accessible.role: Accessible.Button; Accessible.name: "Jugar a " + cv.modelData.nombre }
                            }
                            Txt { y: cvArt.height + 6; width: parent.width; text: cv.modelData.nombre; font.weight: Font.Medium; elide: Text.ElideRight }
                            Txt { y: cvArt.height + 24; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                                  text: juegos.order === 2 && cv.modelData.tamano > 0 ? juegos.size(cv.modelData.tamano) : juegos.ago(cv.modelData.cuando) }
                        }
                    }
                }
                Txt { visible: juegos.total > 0 && juegos.shelf.length === 0; width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; text: "No se encontraron juegos" }
                GlassButton { visible: juegos.find === "" && juegos.total > covers.fit; anchors.horizontalCenter: parent.horizontalCenter
                              text: juegos.full ? "Ver menos" : "Ver los " + juegos.total; onClicked: juegos.full = !juegos.full }
                Item { visible: juegos.total > 0; width: 1; height: Theme.space2 }

                // ── ¿Funciona mi juego? Sirve antes de instalarlo o comprarlo ──
                Rectangle {
                    id: works
                    property var found: null         // { juegos: [{ nombre, id, nivel, titulo, detalle, tienda }], sin_red }
                    property bool hasWindows: false
                    readonly property bool blocked: !!found && found.juegos.some(g => g.nivel === "no")
                    function look() {
                        const t = worksIn.text.trim()
                        if (t.length < 2) return
                        found = null; worksProc.next = t
                        Ribbit.gameAsk = ""
                        if (worksProc.running) worksProc.running = false      // otra búsqueda a medias: se corta y al salir empieza esta
                        else worksProc.go()
                    }
                    // «¿puedo jugar…?» preguntado a Ribbit: llega aquí ya escrito
                    readonly property string asked: win.page === "juegos" ? Ribbit.gameAsk : ""
                    onAskedChanged: if (asked) Qt.callLater(() => { if (asked) { worksIn.text = asked; look() } })
                    width: parent.width; height: worksCol.implicitHeight + Theme.space4 * 2; radius: Theme.radiusMd
                    color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                    Process {
                        id: worksProc
                        property string next: ""
                        function go() { command = ["anura-juegos", "funciona", next]; next = ""; running = true }
                        stdout: StdioCollector { id: worksOut }
                        onExited: {
                            if (next !== "") { Qt.callLater(go); return }
                            try { works.found = JSON.parse(worksOut.text) } catch (e) { works.found = { juegos: [], sin_red: true } }
                        }
                    }
                    Process { running: win.page === "juegos"; command: ["sh", "-c", "efibootmgr 2>/dev/null | grep -q 'Windows Boot Manager'"]; onExited: code => works.hasWindows = code === 0 }
                    Column {
                        id: worksCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.space4 }
                        spacing: Theme.space3
                        Column {
                            width: parent.width; spacing: 2
                            Txt { width: parent.width; text: "Compatibilidad de juegos"; font.weight: Font.DemiBold }
                            Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2
                                  text: "Comprueba la compatibilidad de un juego antes de comprarlo o instalarlo. Usa datos de Steam y de otros jugadores en Linux." }
                        }
                        Row {
                            width: parent.width; spacing: Theme.space2
                            Rectangle {
                                width: parent.width - worksBtn.width - Theme.space2; height: 40; radius: Theme.radiusMd; color: Theme.surfaceHigh
                                border.width: 1; border.color: worksIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                                TextInput {
                                    id: worksIn
                                    anchors.fill: parent; anchors.leftMargin: Theme.space3; anchors.rightMargin: Theme.space3
                                    verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 60
                                    color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                                    Accessible.role: Accessible.EditableText; Accessible.name: "Nombre del juego"
                                    onAccepted: works.look()
                                    Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: worksIn.text === ""
                                          text: "Nombre del juego (por ejemplo, Elden Ring)"; color: Theme.textSecondary; opacity: 0.7; elide: Text.ElideRight }
                                }
                            }
                            GlassButton { id: worksBtn; anchors.verticalCenter: parent.verticalCenter; primary: true; text: worksProc.running ? "Buscando…" : "Buscar"; onClicked: works.look() }
                        }
                        Txt { visible: !!works.found && !works.found.juegos.length; width: parent.width; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 2
                              text: works.found && works.found.sin_red ? "No se pudo realizar la consulta. Comprueba tu conexión e inténtalo de nuevo." : "No se encontraron juegos con ese nombre. Escribe el nombre completo." }
                        Repeater {
                            model: works.found ? works.found.juegos : []
                            Rectangle {
                                id: wRow
                                required property var modelData
                                readonly property color tone: ({ si: Theme.success, quizas: Theme.warning, no: Theme.error })[modelData.nivel] ?? Theme.textSecondary
                                width: worksCol.width; height: Math.max(56, wText.implicitHeight + Theme.space3 * 2); radius: Theme.radiusXs + 4; color: Qt.alpha(tone, 0.10)
                                Icon { id: wIc; anchors { left: parent.left; leftMargin: Theme.space3; top: parent.top; topMargin: Theme.space3 + 1 } size: 16; tinted: true; color: wRow.tone
                                       themeName: ({ si: "emblem-ok-symbolic", quizas: "dialog-warning-symbolic", no: "window-close-symbolic" })[wRow.modelData.nivel] ?? "dialog-question-symbolic" }
                                Column {
                                    id: wText
                                    anchors { left: wIc.right; leftMargin: Theme.space3; right: wBtn.visible ? wBtn.left : parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                    spacing: 2
                                    Txt { width: parent.width; text: wRow.modelData.nombre + " · " + wRow.modelData.titulo; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Txt { width: parent.width; text: wRow.modelData.detalle; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3 }
                                }
                                GlassButton {
                                    id: wBtn
                                    visible: wRow.modelData.tienda !== "" || wRow.modelData.id !== ""
                                    anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                    text: wRow.modelData.tienda !== "" ? "Ver " + wRow.modelData.tienda : "Ver en Steam"
                                    label: text + ": " + wRow.modelData.nombre
                                    onClicked: wRow.modelData.tienda !== "" ? Overlays.app("store", wRow.modelData.tienda)
                                                                            : Quickshell.execDetached(["xdg-open", "https://store.steampowered.com/app/" + wRow.modelData.id])
                                }
                            }
                        }
                        Txt { visible: works.blocked; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3
                              text: works.hasWindows ? "Los juegos no compatibles se pueden ejecutar en Windows. En el menú de sesión (Ctrl + Alt + Supr), selecciona Reiniciar en Windows. Al apagarlo, el equipo vuelve a AnuraOS."
                                                     : "Los juegos no compatibles requieren Windows instalado junto a AnuraOS." }
                        Txt { visible: !!works.found && works.found.sin_red && works.found.juegos.length > 0; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap
                              text: "Una de las fuentes no respondió. Es posible que falten resultados." }
                    }
                }

                Row {
                    width: parent.width; spacing: Theme.space3
                    readonly property real tall: Math.max(padsCol.implicitHeight, consCol.implicitHeight) + Theme.space4 * 2
                    // ── Mandos conectados y su batería ──
                    Rectangle {
                        id: pads
                        property var list: []            // [{ n, via, bat, on }]
                        width: (parent.width - parent.spacing) / 2; height: parent.tall; radius: Theme.radiusMd
                        color: Theme.cardFill
                        // solo se mira con esta página a la vista
                        Timer { running: win.visible && win.page === "juegos"; interval: 4000; repeat: true; triggeredOnStart: true; onTriggered: padsProc.running = true }
                        Process {
                            id: padsProc
                            command: ["anura-mandos"]
                            stdout: StdioCollector { onStreamFinished: {
                                const l = text.split("\n").filter(x => x).map(x => { const f = x.split("\t"); return { n: f[0], via: f[1], bat: f[2] === "" ? -1 : parseInt(f[2]), on: f[3] === "1" } })
                                if (JSON.stringify(l) !== JSON.stringify(pads.list)) pads.list = l
                            } }
                        }
                        Column {
                            id: padsCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.space4 }
                            spacing: Theme.space3
                            Txt { width: parent.width; text: "Controles"; font.weight: Font.DemiBold }
                            Txt { visible: pads.list.length === 0; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap
                                  text: "No hay controles conectados. Conecta uno por USB o emparéjalo en Bluetooth." }
                            Repeater {
                                model: pads.list
                                Item {
                                    id: pad
                                    required property var modelData
                                    readonly property bool low: modelData.bat >= 0 && modelData.bat <= 20 && !modelData.on
                                    width: padsCol.width; height: 36
                                    Icon { id: padIc; anchors.verticalCenter: parent.verticalCenter; themeName: "input-gaming-symbolic"; size: 20 }
                                    Column {
                                        anchors { left: padIc.right; leftMargin: Theme.space3; right: padBat.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                        Txt { width: parent.width; text: pad.modelData.n; font.weight: Font.Medium; elide: Text.ElideRight }
                                        Txt { width: parent.width; text: ({ usb: "Por USB", bluetooth: "Por Bluetooth" })[pad.modelData.via] ?? "Conectado"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                                    }
                                    Txt { id: padBat; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: implicitWidth; font.features: { "tnum": 1 }
                                          text: pad.modelData.bat < 0 ? "Nivel de batería no disponible" : pad.modelData.bat + " %" + (pad.modelData.on ? " · cargando" : pad.low ? " · batería baja" : "")
                                          color: pad.low ? Theme.error : Theme.textSecondary; font.weight: pad.low ? Font.DemiBold : Font.Normal }
                                }
                            }
                        }
                    }
                    // ── Modo Consola: es otra sesión, se elige al entrar ──
                    Rectangle {
                        width: (parent.width - parent.spacing) / 2; height: parent.tall; radius: Theme.radiusMd
                        color: Theme.cardFill
                        Column {
                            id: consCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.space4 }
                            spacing: Theme.space3
                            Column { width: parent.width; spacing: 2
                                Txt { width: parent.width; text: "Modo Consola"; font.weight: Font.DemiBold }
                                Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 4
                                      text: "Abre Steam a pantalla completa para jugar con control. Cierra sesión, selecciona «AnuraOS» en la esquina inferior izquierda y elige «Modo Consola». También puedes usar Big Picture sin cerrar sesión." } }
                            Flow {
                                width: parent.width; spacing: Theme.space2
                                GlassButton { text: "Abrir Big Picture"; onCard: true; onClicked: Quickshell.execDetached(["xdg-open", "steam://open/bigpicture"]) }
                                GlassButton { text: "Cerrar sesión…"; onCard: true; onClicked: Overlays.open("session") }
                            }
                        }
                    }
                }

                // partidas guardadas: Ludusavi sabe dónde guarda cada juego (también los que no tienen nube)
                Rectangle {
                    width: parent.width; height: 64; radius: Theme.radiusMd
                    color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                    Rectangle {
                        id: pgIc
                        x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 32; radius: 10; color: Theme.hoverTint
                        Icon { anchors.centerIn: parent; themeName: "document-save-symbolic"; size: 16 }
                    }
                    Column {
                        anchors { left: pgIc.right; leftMargin: Theme.space3; right: pgBtns.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        Txt { width: parent.width; font.weight: Font.DemiBold; text: "Partidas guardadas" }
                        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                              text: "Crea una copia de todas tus partidas en Respaldos › Partidas" }
                    }
                    Row {
                        id: pgBtns
                        anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space2
                        GlassButton { text: "Restaurar"; onClicked: salud.inTerminal("ribbit partidas restaurar") }
                        GlassButton { text: "Respaldar"; accent: true; onClicked: salud.inTerminal("ribbit partidas respaldar && xdg-open \"$HOME/Respaldos/Partidas\"") }
                    }
                }

                // ── Resumen de partida ──
                ToggleRow {
                    icon: "utilities-system-monitor-symbolic"
                    title: "Resumen al cerrar un juego"; sub: "Muestra los FPS, los tirones y las temperaturas al terminar de jugar"
                    checked: Prefs.gameSummary
                    onToggled: on => GameWatch.setSummary(on)
                }
                Rectangle {
                    id: lastGames
                    property var rows: []
                    property bool all: false
                    visible: rows.length > 0
                    width: parent.width; height: lgCol.implicitHeight + Theme.space3 * 2
                    radius: Theme.radiusMd; color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                    Process { id: lgProc; running: win.visible; command: ["anura-partida", "ultimas"]
                              stdout: StdioCollector { onStreamFinished: { try { lastGames.rows = JSON.parse(text) } catch (e) { lastGames.rows = [] } } } }
                    Connections { target: GameWatch; function onSummaryReady() { lgProc.running = true } }
                    Column {
                        id: lgCol
                        x: Theme.space4; y: Theme.space3; width: parent.width - Theme.space4 * 2; spacing: Theme.space2
                        Txt { width: parent.width; font.weight: Font.DemiBold; text: "Últimas partidas" }
                        Repeater {
                            model: lastGames.all ? lastGames.rows : lastGames.rows.slice(0, 4)
                            Item {
                                required property var modelData
                                width: lgCol.width; height: 38
                                Txt { id: lgDate; anchors.right: parent.right; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                                      text: new Date(modelData.cuando * 1000).toLocaleDateString(Qt.locale("es_ES"), "d MMM") + " · " + GameWatch.played(modelData.minutos) }
                                Txt { width: parent.width - lgDate.width - Theme.space3; elide: Text.ElideRight; font.weight: Font.Medium; text: modelData.nombre }
                                Txt { y: 20; width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; text: GameWatch.details(modelData) }
                            }
                        }
                        GlassButton { visible: lastGames.rows.length > 4; text: lastGames.all ? "Ver menos" : "Ver todas"; onClicked: lastGames.all = !lastGames.all }
                    }
                }
            }

            // ════ Salud del sistema: «ribbit doctor» a la vista y las reparaciones de siempre ════
            Column {
                id: salud
                readonly property bool wide: width >= 1000
                readonly property real cw: wide ? (width - Theme.space4) / 2 : win.column(width)
                visible: win.page === "salud"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space3
                property var checks: []          // [{ s: ok|warn|err, n: nombre, d: detalle }]
                property string when: ""
                readonly property int nWarn: checks.filter(c => c.s === "warn").length
                readonly property int nErr: checks.filter(c => c.s === "err").length
                // primero lo que hay que arreglar, después los avisos, al final lo que está bien
                readonly property var sorted: checks.slice().sort((a, b) => ({ err: 0, warn: 1, ok: 2, na: 3 })[a.s] - ({ err: 0, warn: 1, ok: 2, na: 3 })[b.s])
                property bool showOk: false
                readonly property int nFine: checks.filter(c => c.s === "ok" || c.s === "na").length
                function check() { if (!docProc.running) docProc.running = true }
                property var points: []          // [{ id, when, name }], el más nuevo primero
                property bool pointsRead: false
                property bool pointsFailed: false
                property bool allPoints: false
                property string pointArmed: ""
                // «2026-12-26 18:40» → «Hoy a las 18:40»
                function human(t) {
                    if (!t) return "Iniciaste desde este punto. Restáuralo para conservarlo"
                    const d = new Date(t.replace(" ", "T")), h = Clock.hm(d), day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime()
                    const n = Math.round((day(new Date()) - day(d)) / 86400000)
                    return (n === 0 ? "Hoy" : n === 1 ? "Ayer" : d.toLocaleDateString(Qt.locale("es_ES"), "d 'de' MMMM")) + " a las " + h
                }
                // snap-pac guarda la orden de pacman tal cual
                function pointName(t) {
                    if (/^ribbit update/.test(t)) return "Antes de una actualización completa"
                    if (/^rollback backup/i.test(t)) return "Antes de una restauración"
                    const p = t.replace(/^\S*\/?pacman\s+/, "").split(/\s+/), all = p.filter(x => x && x[0] !== "-" && x[0] !== "/"), pk = all.slice(0, 2).join(", ") + (all.length > 2 ? " y otros" : "")
                    if (!/pacman/.test(t)) return t || "Punto sin nombre"
                    const sys = p.some(x => /^-S\w*u/.test(x) || x === "--sysupgrade")
                    return sys ? "Antes de una actualización del sistema" : p.some(x => /^-R/.test(x)) ? "Antes de quitar " + (pk || "un programa") : "Antes de instalar " + (pk || "un programa")
                }
                Connections {
                    target: win
                    function onPageChanged() { if (win.page === "salud") { snapProc.running = true; if (salud.checks.length === 0) salud.check() } }
                }
                Process {
                    id: docProc
                    command: ["ribbit", "doctor", "--tsv"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            salud.checks = text.split("\n").filter(l => l.indexOf("\t") > 0).map(l => {
                                const f = l.split("\t"), d = f[2] || ""
                                // «no aplica» no es un aviso: el equipo no tiene esa pieza (NVIDIA, ASUS…)
                                // (tampoco el chip TPM: AnuraOS no lo usa)
                                const s = f[0] === "warn" && (/^no aplica/i.test(d) || /^TPM/.test(f[1])) ? "na" : f[0], p = RibbitActions.plain(f[1], d, s === "warn" || s === "err" || /^TPM/.test(f[1]) && s === "na")
                                return { s: s, n: p.n, d: p.d.charAt(0).toUpperCase() + p.d.slice(1), raw: f[1], rawD: d }
                            // sin las piezas que el equipo no tiene, y las que se llaman igual, una sola vez
                            }).filter((c, i, l) => c.s !== "na" && (c.s !== "ok" || l.findIndex(o => o.s !== "na" && o.n === c.n) === i))
                            salud.when = Clock.hm(new Date())
                        }
                    }
                }
                function inTerminal(cmd) {
                    Quickshell.execDetached(["anura-tarea", "--titulo", "Ribbit", "--", "sh", "-c", cmd])
                }

                SectionTitle { title: "Salud del sistema"; sub: "Comprueba el estado del equipo y soluciona problemas comunes." }
                Item { width: 1; height: Theme.space2 }

                // resumen: un círculo con el estado y la cuenta de avisos
                Rectangle {
                    width: salud.wide ? parent.width : salud.cw; height: 96; radius: Theme.radiusMd
                    color: Theme.glassElevated; border.width: 1; border.color: Theme.innerBorder
                    readonly property color tone: salud.nErr ? Theme.error : salud.nWarn ? Theme.warning : Theme.success
                    Rectangle {
                        id: badge
                        x: Theme.space4 + 4; anchors.verticalCenter: parent.verticalCenter
                        width: 56; height: 56; radius: 28
                        color: Qt.alpha(parent.tone, 0.18)
                        Behavior on color { ColorAnimation { duration: Motion.ambient } }
                        Icon {
                            anchors.centerIn: parent; size: 26; color: parent.parent.tone
                            themeName: docProc.running ? "view-refresh-symbolic" : salud.nErr || salud.nWarn ? "dialog-warning-symbolic" : "object-select-symbolic"
                            // girando solo mientras revisa
                            RotationAnimation on rotation { running: docProc.running && win.visible; from: 0; to: 360; duration: Motion.spin; loops: Animation.Infinite }
                            Binding on rotation { when: !docProc.running; value: 0 }
                        }
                    }
                    Column {
                        anchors { left: badge.right; leftMargin: Theme.space4; right: hBtns.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Txt {
                            width: parent.width; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold
                            text: docProc.running && !salud.checks.length ? "Comprobando el equipo…"
                                : salud.nErr ? (salud.nErr === 1 ? "Se encontró 1 problema" : "Se encontraron " + salud.nErr + " problemas")
                                : salud.nWarn ? (salud.nWarn === 1 ? "Sin problemas · 1 aviso" : "Sin problemas · " + salud.nWarn + " avisos")
                                : "Todo en orden"
                        }
                        Txt {
                            width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                            text: docProc.running ? "Espera unos segundos" : salud.checks.length + " comprobaciones · última revisión a las " + salud.when
                        }
                    }
                    Row {
                        id: hBtns
                        anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space2
                        GlassButton { themeIcon: "edit-copy-symbolic"; text: "Copiar diagnóstico"; onClicked: SystemStatus.copyDiagnostics() }
                        GlassButton { primary: true; themeIcon: "view-refresh-symbolic"; text: docProc.running ? "Comprobando…" : "Comprobar de nuevo"; onClicked: salud.check() }
                    }
                }

                Grid {
                    width: parent.width; columns: salud.wide ? 2 : 1; spacing: Theme.space4
                    Column {
                        width: salud.cw; spacing: Theme.space3
                        // cada comprobación: punto de color, nombre y detalle; lo que está bien, en dos columnas
                        Flow {
                            width: parent.width
                            spacing: 6
                            opacity: docProc.running ? 0.55 : 1
                            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                            Repeater {
                                // lo que está bien queda plegado: así «Reparar» se ve sin bajar
                                model: salud.showOk ? salud.sorted : salud.sorted.filter(c => c.s === "err" || c.s === "warn")
                                Rectangle {
                                    id: chk
                                    required property var modelData
                                    required property int index
                                    readonly property color tone: modelData.s === "err" ? Theme.error : modelData.s === "warn" ? Theme.warning
                                                                : modelData.s === "na" ? Qt.alpha(Theme.textSecondary, 0.5) : Theme.success
                                    width: modelData.s === "err" || modelData.s === "warn" || parent.width < 640 ? parent.width : (parent.width - 6) / 2; height: 52; radius: Theme.radiusXs + 4
                                    color: modelData.s === "ok" || modelData.s === "na" ? Theme.cardFill : Qt.alpha(tone, 0.10)
                                    // entrada en cascada al llegar los resultados
                                    opacity: 0
                                    Component.onCompleted: appear.start()
                                    NumberAnimation on opacity { id: appear; running: false; to: 1; duration: Motion.fast + Math.min(chk.index, 12) * 25; easing.type: Motion.fastEasing }
                                    Rectangle { x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: chk.tone }
                                    Column {
                                        x: Theme.space4 + 10 + Theme.space3
                                        width: parent.width - x - Theme.space4 - (whatIs.visible ? whatIs.width + Theme.space3 : 0)
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        Txt { width: parent.width; text: chk.modelData.n; font.weight: Font.Medium }
                                        Txt { width: parent.width; text: chk.modelData.d; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                                    }
                                    GlassButton {
                                        id: whatIs
                                        visible: chk.modelData.s === "err" || chk.modelData.s === "warn"
                                        anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                        height: 32; text: "¿Qué significa?"; label: "Consultar a Ribbit sobre " + chk.modelData.n
                                        onClicked: Ribbit.explainCheck(chk.modelData.raw, chk.modelData.rawD)
                                    }
                                }
                            }
                        }

                        // desplegar / plegar lo que está bien
                        Rectangle {
                            visible: salud.nFine > 0
                            width: parent.width; height: 40; radius: Theme.radiusXs + 4
                            color: okArea.containsMouse ? Theme.hoverTint : "transparent"
                            Row {
                                anchors.centerIn: parent
                                spacing: Theme.space2
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: Theme.success }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; color: Theme.textSecondary
                                      text: salud.showOk ? "Ocultar comprobaciones correctas" : (salud.nFine === 1 ? "Ver 1 comprobación correcta" : "Ver las " + salud.nFine + " comprobaciones que están bien") }
                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "pan-down-symbolic"; size: 14
                                       rotation: salud.showOk ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } } }
                            }
                            MouseArea { id: okArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: salud.showOk = !salud.showOk }
                            KeyArea { gap: 0; name: salud.showOk ? "Ocultar comprobaciones correctas" : "Ver comprobaciones correctas"; onActivated: salud.showOk = !salud.showOk }
                        }

                        Label { text: "Reparar" }
                        Row {
                            id: fixes
                            width: parent.width; spacing: Theme.space3
                            Repeater {
                                model: [
                                    { i: "user-trash-full-symbolic", t: "Liberar espacio", d: "Elimina descargas del sistema, programas sin uso, registros y puntos de restauración antiguos", b: "Limpiar", id: "tarea:limpiar", a: () => StoreTask.cleanup() },
                                    { i: "system-reboot-symbolic", t: "Reparar el arranque", d: "Úsalo si el equipo inicia Windows en lugar de AnuraOS", b: "Reparar", id: "tarea:arranque", a: () => StoreTask.repairBoot() },
                                    { i: "video-display-symbolic", t: "Reparar controladores", d: "Reinstala los controladores de la gráfica si falla la pantalla", b: "Reparar", id: "tarea:drivers", a: () => StoreTask.repairDrivers() }
                                ]
                                Rectangle {
                                    id: fix
                                    required property var modelData
                                    readonly property bool busy: StoreTask.busyId === modelData.id
                                    width: (fixes.width - fixes.spacing * 2) / 3; height: 186; radius: Theme.radiusMd
                                    color: Theme.cardFill
                                    Rectangle {
                                        id: fixIc
                                        x: Theme.space4; y: Theme.space4
                                        width: 36; height: 36; radius: 12; color: Theme.tonalContainer
                                        Icon { anchors.centerIn: parent; themeName: fix.modelData.i; size: 20 }
                                    }
                                    Txt { anchors { left: fixIc.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: fixIc.verticalCenter }
                                          text: fix.modelData.t; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Txt { x: Theme.space4; y: 62; width: parent.width - Theme.space4 * 2; text: fix.modelData.d; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight }
                                    GlassButton {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                                        text: fix.busy ? Math.round(StoreTask.progress * 100) + " %" : StoreTask.isQueued(fix.modelData.id) ? "En cola" : fix.modelData.b
                                        label: fix.modelData.t
                                        onClicked: if (!fix.busy) fix.modelData.a()
                                    }
                                }
                            }
                        }
                        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2
                              text: "Se requiere tu contraseña. Recibirás una notificación al finalizar." }
                    }
                    Column {
                        width: salud.cw; spacing: Theme.space3
                        // ── Puntos de restauración: las instantáneas de Btrfs, sin terminal ──
                        Process {
                            id: snapProc
                            command: ["ribbit", "snapshots", "--tsv"]
                            stdout: StdioCollector { onStreamFinished: salud.points = text.split("\n").filter(l => l.indexOf("\t") > 0).map(l => l.split("\t"))
                                .filter(f => f[2] !== "post" && !/^writable copy/i.test(f[3] || "")).map(f => ({ id: f[0], when: salud.human(f[1]), name: salud.pointName(f[3] || "") })).reverse() }
                            // el servicio de snapper se apaga solo y a veces no contesta a la primera: se reintenta, y si no
                            // se pudo leer se dice, en vez de mostrar que no hay puntos
                            property int tries: 0
                            onExited: code => {
                                salud.pointsFailed = code !== 0
                                if (code !== 0 && ++tries < 4) { pointsAgain.restart(); return }
                                tries = 0; salud.pointsRead = true
                            }
                        }
                        Timer { id: pointsAgain; interval: 1500; onTriggered: snapProc.running = true }
                        Process {
                            id: newPoint
                            command: ["ribbit", "snapshots", "crear"]
                            onExited: code => {
                                if (code === 0) Notifs.toast("Punto creado", "Podrás restaurar el sistema a este momento", "emblem-ok-symbolic")
                                else Notifs.toast("No se pudo crear el punto de restauración", "Comprueba el espacio disponible en el disco", "dialog-warning-symbolic")
                                snapProc.running = true
                            }
                        }
                        Timer { id: pointDisarm; interval: 6000; onTriggered: salud.pointArmed = "" }
                        Connections { target: StoreTask; function onFinished() { if (win.page === "salud") snapProc.running = true } }
                        Item {
                            width: parent.width; height: 36
                            Label { topPadding: 0; anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: "Puntos de restauración" }
                            GlassButton {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                themeIcon: "list-add-symbolic"; text: newPoint.running ? "Creando…" : "Crear punto ahora"
                                onClicked: if (!newPoint.running) newPoint.running = true
                            }
                        }
                        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3
                              text: "Se crean automáticamente antes de instalar o actualizar. Al restaurar un punto cambian los programas y la configuración del sistema. Tus documentos, fotos y juegos no se modifican." }
                        Rectangle {
                            visible: StoreTask.rebootPending
                            width: parent.width; height: 56; radius: Theme.radiusXs + 4; color: Qt.alpha(Theme.success, 0.14)
                            Txt { anchors { left: parent.left; leftMargin: Theme.space4; right: rbBtn.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                  text: "El cambio se aplicará al reiniciar"; font.weight: Font.Medium }
                            GlassButton { id: rbBtn; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                          accent: true; text: "Reiniciar ahora"; onClicked: Quickshell.execDetached(["sh", "-c", 'if pgrep -x pacman >/dev/null; then exec notify-send -a AnuraOS -u critical -i dialog-warning-symbolic "Hay una instalación en curso" "Espera a que termine para reiniciar"; fi; exec systemctl reboot']) }
                        }
                        Rectangle {
                            visible: salud.pointsRead && !salud.points.length
                            width: parent.width; height: 72; radius: Theme.radiusMd; color: Theme.cardFill
                            Rectangle {
                                id: noPt
                                x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                                width: 40; height: 40; radius: 20; color: Qt.alpha(salud.pointsFailed ? Theme.warning : Theme.accentPurple, 0.18)
                                Icon { anchors.centerIn: parent; themeName: salud.pointsFailed ? "dialog-warning-symbolic" : "document-open-recent-symbolic"; size: 20 }
                            }
                            Column {
                                anchors { left: noPt.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                                Txt { width: parent.width; font.weight: Font.Medium; text: salud.pointsFailed ? "No se pudieron leer los puntos de restauración" : "No hay puntos de restauración" }
                                Txt { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                                      text: salud.pointsFailed ? "Vuelve a abrir esta página para intentarlo de nuevo" : "Se crea uno automáticamente al instalar o actualizar. También puedes crearlo ahora" }
                            }
                        }
                        Repeater {
                            model: salud.allPoints ? salud.points : salud.points.slice(0, 4)
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool armed: salud.pointArmed === modelData.id
                                readonly property int shownCount: salud.allPoints ? salud.points.length : Math.min(4, salud.points.length)
                                // línea de tiempo: el más nuevo arriba
                                Rectangle { visible: parent.index < parent.shownCount - 1; x: -20; y: parent.height / 2; width: 2; height: parent.height + Theme.space3; color: Qt.alpha(Theme.textPrimary, 0.16) }
                                Rectangle { x: -25; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: parent.armed ? Theme.warning : parent.index ? Theme.textSecondary : Theme.accentSolid }
                                x: 32
                                width: salud.width - 32; height: 56; radius: Theme.radiusXs + 4
                                color: armed ? Qt.alpha(Theme.warning, 0.12) : Theme.cardFill
                                Column {
                                    anchors { left: parent.left; leftMargin: Theme.space4; right: ptBtn.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                                    spacing: 1
                                    Txt { width: parent.width; text: modelData.name; font.weight: Font.Medium; elide: Text.ElideRight }
                                    Txt { width: parent.width; text: parent.parent.armed ? "El sistema se restaurará al reiniciar" : modelData.when; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                                }
                                GlassButton {
                                    id: ptBtn
                                    anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                    danger: parent.armed
                                    text: StoreTask.busyId === "tarea:punto" ? "Restaurando…" : parent.armed ? "Confirmar" : "Restaurar"
                                    label: "Restaurar: " + modelData.name + ", " + modelData.when
                                    onClicked: {
                                        if (StoreTask.busyId === "tarea:punto") return
                                        if (!parent.armed) { salud.pointArmed = modelData.id; pointDisarm.restart(); return }
                                        salud.pointArmed = ""; StoreTask.restorePoint(modelData.id)
                                    }
                                }
                            }
                        }
                        GlassButton {
                            visible: salud.points.length > 4
                            text: salud.allPoints ? "Ver menos" : "Ver los " + salud.points.length + " puntos"
                            onClicked: salud.allPoints = !salud.allPoints
                        }

                        // respaldo del entorno: ajustes, dock, fondo y lista de apps en un archivo
                        Process {
                            id: respProc
                            property string out: ""
                            command: ["sh", "-c", 'f="$HOME/anura-respaldo-$(date +%F).tar.gz"; ribbit respaldo exportar "$f" >/dev/null 2>&1 && echo "$f"']
                            stdout: StdioCollector { onStreamFinished: respProc.out = text.trim() }
                            onExited: code => {
                                if (code === 0 && respProc.out)
                                    Notifs.toast("Respaldo listo", respProc.out.split("/").pop() + " · en el otro equipo, ejecuta ribbit respaldo restaurar", "document-save-symbolic",
                                                 { actions: [{ t: "Mostrar en su carpeta", a: () => Quickshell.execDetached(["xdg-open", Quickshell.env("HOME")]) }] })
                                else Notifs.toast("No se pudo crear el respaldo", "Ejecuta en una terminal ribbit respaldo exportar", "dialog-error-symbolic")
                            }
                        }
                        Label { text: "Transferir AnuraOS a otro equipo" }
                        Rectangle {
                            width: parent.width; height: 64; radius: Theme.radiusXs + 4
                            color: Theme.cardFill
                            Rectangle {
                                id: bIc
                                x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                                width: 36; height: 36; radius: 10; color: Theme.hoverTint
                                Icon { anchors.centerIn: parent; themeName: "document-save-symbolic"; size: 18 }
                            }
                            Column {
                                anchors { left: bIc.right; leftMargin: Theme.space3; right: bBtn.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                                spacing: 1
                                Txt { width: parent.width; text: "Exportar la configuración"; font.weight: Font.Medium }
                                Txt { width: parent.width; text: "Ajustes, dock, fondo y lista de apps. No incluye contraseñas ni documentos"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                            }
                            GlassButton {
                                id: bBtn
                                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                text: respProc.running ? "Exportando…" : "Exportar"
                                onClicked: if (!respProc.running) respProc.running = true
                            }
                        }
                    }
                }
            }

            // ════ Desde Windows: carpetas y favoritos (la copia sigue aunque se cierre: vive en FromWindows) ════
            Loader {
                visible: win.page === "windows"
                active: win.visible && win.page === "windows"
                width: parent.width; height: visible && item ? item.implicitHeight : 0
                sourceComponent: WindowsPage {}
            }

            // ════ Arranque: menú de GRUB y terminal de texto ════
            Loader {
                visible: win.page === "arranque"
                active: win.visible && win.page === "arranque"
                width: parent.width; height: visible && item ? item.implicitHeight : 0
                sourceComponent: BootPage {}
            }

            // ════ Acerca de (Frame 12) ════
            Item {
                visible: win.page === "acerca"
                width: parent.width; height: visible ? about.height : 0
                SectionTitle { width: parent.width - copyInfo.width - Theme.space4; title: "Acerca de"; sub: "Información del sistema y actualizaciones." }
                // la ficha del equipo en texto, para pedir ayuda o comparar
                GlassButton {
                    id: copyInfo
                    anchors.right: parent.right; y: 6
                    themeIcon: "edit-copy-symbolic"; text: "Copiar las especificaciones"
                    onClicked: {
                        Quickshell.execDetached(["wl-copy", ["AnuraOS " + sysinfo.version, "Procesador: " + sysinfo.cpu, "Gráfica: " + sysinfo.gpu, "Memoria: " + sysinfo.ram,
                            "Disco: " + sysinfo.disk, "Kernel: " + sysinfo.kernel, "Escritorio: " + sysinfo.hypr].join("\n")])
                        Notifs.toast("Ficha copiada", "Procesador, gráfica, memoria, disco y versiones", "edit-copy-symbolic")
                    }
                }
                // lado a lado si hay ancho; si no, una debajo de la otra
                Grid {
                    id: about
                    readonly property bool wide: width >= 1000
                    width: parent.width
                    topPadding: 88; bottomPadding: Theme.space4
                    columns: wide ? 2 : 1; spacing: Theme.space4
                    horizontalItemAlignment: Grid.AlignHCenter
                    // el chip del centro es el logo de esta página: animado solo mientras busca o actualiza
                    UpdateSystem {
                        id: upd
                        shown: win.visible && win.page === "acerca"
                    }
                    Rectangle {
                        width: about.wide ? about.width - upd.width - about.spacing : about.width
                        height: about.wide ? Math.max(upd.height, info.height + Theme.space3 * 2) : info.height + Theme.space3 * 2
                        radius: Theme.radiusLg; color: Theme.cardFill
                        Column {
                            id: info
                            y: Theme.space3; x: Theme.space4; width: parent.width - Theme.space4 * 2
                            Item {
                                width: parent.width; height: 64
                                AnuraLogo { id: aboutLogo; anchors.verticalCenter: parent.verticalCenter; size: 40 }
                                Column {
                                    anchors { left: aboutLogo.right; leftMargin: Theme.space3; right: siteBtn.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                    Txt { width: parent.width; text: "AnuraOS"; font.pixelSize: Theme.titleSize; font.weight: Font.Bold }
                                    Txt { width: parent.width; elide: Text.ElideRight; text: sysinfo.version; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                                }
                                GlassButton { id: siteBtn; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Sitio web"; onClicked: Qt.openUrlExternally("https://web.anuraos.workers.dev") }
                            }
                            Repeater {
                                model: [["cpu-symbolic", "Procesador", sysinfo.cpu], ["video-display-symbolic", "Gráfica", sysinfo.gpu], ["media-flash-symbolic", "Memoria", sysinfo.ram], ["drive-harddisk-symbolic", "Disco", sysinfo.disk],
                                        ["user-desktop-symbolic", "Escritorio y kernel", sysinfo.hypr + " · " + sysinfo.kernel]]
                                Item {
                                    id: fact
                                    required property var modelData
                                    required property int index
                                    readonly property bool disk: index === 3 && sysinfo.diskUsed > 0
                                    width: parent.width; height: 58
                                    Rectangle { width: parent.width; height: 1; color: Theme.dividerColor }
                                    Icon { id: factIc; x: 10; anchors.verticalCenter: parent.verticalCenter; themeName: fact.modelData[0]; size: 20; opacity: 0.8 }
                                    Column {
                                        anchors { left: factIc.right; leftMargin: Theme.space3 + 10; right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 1
                                        Txt { width: parent.width; text: fact.modelData[1]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                                        Txt { width: parent.width; elide: Text.ElideRight; text: fact.modelData[2]; font.weight: Font.DemiBold }
                                    }
                                    // cuánto del disco está ocupado
                                    Rectangle {
                                        visible: fact.disk
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        width: Math.min(150, parent.width * 0.28); height: 8; radius: 4; color: Qt.alpha(Theme.textPrimary, 0.12)
                                        Rectangle { width: Math.max(8, parent.width * sysinfo.diskUsed); height: 8; radius: 4; color: sysinfo.diskUsed > 0.9 ? Theme.error : sysinfo.diskUsed > 0.8 ? Theme.warning : Theme.accentSolid }
                                    }
                                }
                            }
                        }
                    }
                }
                QtObject {
                    id: sysinfo
                    property string version: "…"   // la del paquete anura-settings: sube con cada «ribbit update»
                    property string kernel: "Linux"
                    property string hypr: "Hyprland"
                    property string cpu: "…"
                    property string gpu: "…"
                    property string ram: "…"
                    property string disk: "…"
                    property real diskUsed: 0
                }
                Process {
                    running: win.visible && win.page === "acerca"
                    command: ["sh", "-c", "uname -r; hyprctl version -j 2>/dev/null | sed -n 's/.*\"tag\": *\"v\\{0,1\\}\\([^\"]*\\)\".*/\\1/p' | head -1; "
                        + "echo; sed -n 's/^model name[^:]*: *//p' /proc/cpuinfo | head -1; nproc; "
                        + "lspci 2>/dev/null | sed -n 's/.*\\(VGA\\|3D\\|Display\\)[^:]*: *//p' | sed 's/ (rev .*//; s/Corporation //; s/Advanced Micro Devices, Inc. \\[AMD\\/ATI\\]/AMD/' | paste -sd'|'; "
                        + "awk '/MemTotal/{print $2}' /proc/meminfo; df -B1 --output=size,avail / | tail -1; pacman -Q anura-settings 2>/dev/null | cut -d' ' -f2"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const l = text.split("\n")
                            sysinfo.version = (l[8] || "").trim().replace("-", " · revisión ") || "Desconocida"
                            sysinfo.kernel = "Linux " + (l[0] || "").replace(/-/, " · ")
                            sysinfo.hypr = "Hyprland " + (l[1] || "")
                            const cpu = (l[3] || "").replace(/\((R|TM)\)/g, "").replace(/ CPU| Processor|\s+\d+-Core| with Radeon.*| w\/ Radeon.*/g, "").replace(/\s+/g, " ").trim()
                            sysinfo.cpu = cpu ? cpu + " · " + (l[4] || "?") + " hilos" : "Desconocido"
                            // con dos gráficas (portátil híbrido) se muestran las dos
                            sysinfo.gpu = (l[5] || "").split("|").map(g => g.replace(/\s*\[(.*)\]\s*/, " $1 ").replace(/\s+/g, " ").trim()).filter(g => g).join(" + ") || "Desconocida"
                            const kb = parseInt(l[6]) || 0
                            sysinfo.ram = kb ? Math.round(kb / 1048576) + " GB" : "?"
                            const d = (l[7] || "").trim().split(/\s+/).map(Number)
                            sysinfo.diskUsed = d.length === 2 && d[0] ? 1 - d[1] / d[0] : 0
                            sysinfo.disk = d.length === 2 && d[0] ? Math.round(d[1] / 1e9) + " GB libres de " + Math.round(d[0] / 1e9) + " GB" : "?"
                        }
                    }
                }
            }

            // ════ Presets de la comunidad (Frame 27) ════
            Column {
                visible: win.page === "presets"
                width: parent.width; height: visible ? implicitHeight : 0
                spacing: Theme.space6
                Item {
                    width: parent.width; height: preTitle.height
                    SectionTitle { id: preTitle; width: parent.width - 340; title: "Presets"; sub: "Aplica un fondo, color, modo y transparencia en un clic. «Probar» muestra una vista previa hasta cerrar Personalizar." }
                    GlassButton { anchors { right: preSave.left; rightMargin: Theme.space2 } height: 44; radius: Theme.radiusMd; themeIcon: "document-open-symbolic"; text: "Abrir"; onClicked: win.importPreset() }
                    Rectangle {
                        id: preSave
                        anchors.right: parent.right
                        width: sp.implicitWidth + 64; height: 44; radius: Theme.radiusMd
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.accentPurple } GradientStop { position: 1; color: Theme.accentPurple } }
                        Row {
                            anchors.centerIn: parent; spacing: Theme.space2
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "document-save-symbolic"; size: 14; color: "white" }
                            Txt { id: sp; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Guardar preset actual"; color: "white"; font.weight: Font.DemiBold }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.exportPreset() }
                        KeyArea { gap: 0; name: sp.text; onActivated: win.exportPreset() }
                    }
                }
                Grid {
                    width: parent.width
                    columns: width < 860 ? 2 : 4; spacing: columns === 2 ? Theme.space4 : Theme.space6
                    readonly property real cw: (width - spacing * (columns - 1)) / columns
                    Repeater {
                        model: win.presets
                        ClippingRectangle {
                            id: pre
                            required property var modelData
                            readonly property int art: parent.columns === 2 ? 132 : 180
                            readonly property bool match: win.presetMatches(modelData)
                            readonly property bool used: match && !win._before
                            width: parent.cw; height: preText.y + preText.height + Theme.space4 + 40 + Theme.space4; radius: Theme.radiusLg
                            color: Theme.glassElevated; border.width: match ? 2 : 1; border.color: match ? Theme.accentPurple : Theme.innerBorder
                            Image { width: parent.width; height: pre.art; source: "file://" + Wallpaper.assetsDir + "/" + modelData.wall; sourceSize.width: 600; fillMode: Image.PreserveAspectCrop
                                Rectangle { anchors.fill: parent; color: modelData.tint; opacity: modelData.tint === "transparent" ? 0 : 0.45 } }
                            Column {
                                id: preText
                                x: Theme.space4; y: pre.art + Theme.space4; width: parent.width - Theme.space4 * 2; spacing: 4
                                Txt { width: parent.width; text: modelData.name; font.pixelSize: Theme.bodySize + 4; font.weight: Font.Bold }
                                Txt { width: parent.width; text: modelData.desc; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                                Item { width: 1; height: Theme.space3 }
                                // qué trae el preset, en fichas: acento, modo y cristal
                                Flow {
                                    width: parent.width; spacing: 6
                                    component Chip: Rectangle {
                                        property string label
                                        property string icon
                                        property color dot: "transparent"
                                        height: 24; radius: 12; width: chRow.implicitWidth + 16
                                        color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                                        Row { id: chRow; anchors.centerIn: parent; spacing: 5
                                            Rectangle { visible: parent.parent.dot.a > 0; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: parent.parent.dot; border.width: 1; border.color: Theme.innerBorder }
                                            Icon { visible: parent.parent.icon !== ""; anchors.verticalCenter: parent.verticalCenter; themeName: parent.parent.icon; size: 12 }
                                            Txt { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.label; font.pixelSize: Theme.labelSize - 1 } }
                                    }
                                    Chip { label: "Acento"; dot: modelData.accent }
                                    Chip { label: modelData.dark ? "Oscuro" : "Claro"; icon: modelData.dark ? "weather-clear-night-symbolic" : "weather-clear-symbolic" }
                                    Chip { label: modelData.glass === "solido" ? "Sólido" : (modelData.glass === "intenso" || modelData.glass === "sutil") ? "Sutil" : "Equilibrado"; icon: "applications-graphics-symbolic" }
                                }
                            }
                            Row {
                                anchors { bottom: parent.bottom; bottomMargin: Theme.space4; horizontalCenter: parent.horizontalCenter }
                                spacing: Theme.space2
                                GlassButton { width: (pre.width - Theme.space4 * 2 - Theme.space2) / 2; height: 40; radius: Theme.radiusXs + 2; text: pre.match && win._before ? "Probando" : "Probar"; enabled: !pre.match; opacity: enabled ? 1 : 0.5; onClicked: win.applyPreset(modelData, false) }
                                GlassButton { width: (pre.width - Theme.space4 * 2 - Theme.space2) / 2; height: 40; radius: Theme.radiusXs + 2; accent: true; themeIcon: pre.used ? "object-select-symbolic" : ""; text: pre.used ? "En uso" : "Usar"; onClicked: if (!pre.used) win.applyPreset(modelData, true) }
                            }
                        }
                    }
                }
            }
        }
    }

    readonly property var presets: [
        { id: "anura-lago", name: "Anura Lago", by: "@anura", desc: "Lago nocturno en tonos azules", wall: "lago-noche.jpg", tint: "transparent", accent: "#3B82F6", dark: true, glass: "liquid" },
        { id: "lago-dia", name: "Lago Día", by: "@anura", desc: "Lago de día, claro y luminoso", wall: "lago-dia.jpg", tint: "transparent", accent: "#2563EB", dark: false, glass: "liquid" },
        { id: "anura-ondas", name: "Anura Ondas", by: "@anura", desc: "Ondas suaves sobre fondo oscuro", wall: "ondas-noche.jpg", tint: "transparent", accent: "#3B82F6", dark: true, glass: "intenso" },
        { id: "horizonte-dia", name: "Horizonte Día", by: "@anura", desc: "Montañas con niebla", wall: "horizonte-dia.jpg", tint: "transparent", accent: "#60A5FA", dark: false, glass: "sutil" }
    ]
    property var _before: null
    function presetMatches(p) { return Wallpaper.source === Wallpaper.assetsDir + "/" + p.wall && Qt.colorEqual(Wallpaper.accent, p.accent) && Theme.isDark === p.dark && Prefs.glass === p.glass }
    function applyPreset(p, keep) {
        if (!keep && !_before) _before = { video: VideoWall.video, wall: Wallpaper.current, accent: String(Wallpaper.accent) /* copia: el color solo quedaba enlazado y volvía el del preset */, auto: Wallpaper.accentFromWallpaper, dark: Theme.isDark, glass: Prefs.glass }
        Wallpaper.set(Wallpaper.assetsDir + "/" + p.wall)
        Wallpaper.setAccent(p.accent)
        Theme.isDark = p.dark
        Prefs.set("glass", p.glass)
        if (keep) { _before = null; Notifs.toast("Preset en uso", p.name + " ya es tu tema", "object-select-symbolic") }
        else Notifs.toast("Probando " + p.name, "Selecciona «Usar» para conservar los cambios al cerrar Personalizar", "view-reveal-symbolic")
    }
    onVisibleChanged: if (!visible && _before) {
        Wallpaper.set(_before.wall); Wallpaper.setAccent(_before.accent)
        if (_before.auto) Wallpaper.setAccentFromWallpaper(true)      // probar uno apagaba «Colores del fondo»
        Theme.isDark = _before.dark; Prefs.set("glass", _before.glass)
        if (_before.video) VideoWall.use(_before.video)      // probar un estilo quitaba el fondo animado para siempre
        _before = null
    }
    // un preset guardado con «Guardar preset actual»: antes se podía guardar pero no volver a usarlo
    function importPreset() { if (!openPreset.running) openPreset.running = true }
    Process {
        id: openPreset
        command: ["sh", "-c", 'd=$(xdg-user-dir DOCUMENTS 2>/dev/null); [ -d "$d" ] || d=$HOME; f=$(zenity --file-selection --title="Abrir un preset" --filename="$d/" --file-filter="Presets de AnuraOS | *.json") || exit 0; [ "$(stat -c %s -- "$f")" -lt 65536 ] && cat -- "$f" || echo no']
        stdout: StdioCollector { onStreamFinished: {
            if (!text.trim()) return
            let o = null
            try { o = JSON.parse(text) } catch (e) {}
            if (!o || !/^#[0-9a-f]{6,8}$/i.test(o.accent) || typeof o.dark !== "boolean" || typeof o.wallpaper !== "string") {
                Notifs.toast("No se pudo abrir el preset", "El archivo no es un preset de AnuraOS", "dialog-warning-symbolic"); return
            }
            win._before = null
            wallProbe.preset = o; wallProbe.running = true
        } }
    }
    Process {
        id: wallProbe
        property var preset: ({})
        command: ["test", "-f", preset.wallpaper || ""]
        onExited: code => {
            const p = preset
            if (code === 0) Wallpaper.set(p.wallpaper)
            Wallpaper.setAccent(p.accent); Theme.isDark = p.dark
            if (["sutil", "liquid", "intenso", "solido"].includes(p.glass)) Prefs.set("glass", p.glass)
            Notifs.toast("Preset en uso", code === 0 ? "" : "Su fondo no está en este equipo. Se aplicaron los colores y la transparencia", "object-select-symbolic")
        }
    }
    function exportPreset() {
        const o = { name: "Mi preset", wallpaper: Wallpaper.source, accent: Theme.accentPurple.toString(), dark: Theme.isDark, glass: Prefs.glass }
        const file = "mi-preset-anura-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".json"      // con el mismo nombre pisaba el anterior
        Notifs.run(["sh", "-c", 'd=$(xdg-user-dir DOCUMENTS 2>/dev/null); [ -d "$d" ] || d="$HOME/Documentos"; mkdir -p "$d" && printf %s "$1" > "$d/$2"', "sh", JSON.stringify(o), file],
                   ["Preset exportado", "Guardado en Documentos › " + file, "document-save-symbolic"], ["No se pudo exportar el preset", "Comprueba el espacio y los permisos de la carpeta Documentos"])
    }
}
