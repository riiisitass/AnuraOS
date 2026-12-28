import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Menú de sesión (Figma Frame 11): velo sobre todo el escritorio, tarjeta
// circular con el usuario al centro y las cuatro acciones en cruz sobre un
// anillo punteado. Atajos: L bloquear, C cerrar sesión, R reiniciar,
// A apagar, Esc cancelar.
OverlayWindow {
    id: win
    name: "session"
    fullScreen: true
    working: toWindows.running      // liberar el menú cortaba el pedido de contraseña a los 8 s

    readonly property string userName: Prefs.shownName
    // Cabe entre la barra y el dock: en pantallas bajas primero se achica el anillo y, si no alcanza, el conjunto.
    // Desde el centro ocupa ring + 32 hacia arriba («Bloquear») y ring + 90 hacia abajo (fila inferior).
    readonly property real safeTop: Theme.barMargin + Theme.barHeight + Theme.space2
    readonly property real safeBottom: height - Theme.barMargin - Theme.dockHeight - Theme.space2
    readonly property real ring: Math.max(240, Math.min(300, (safeBottom - safeTop - 122) / 2))
    readonly property real fit: height > 0 ? Math.min(1, (safeBottom - safeTop) / (ring * 2 + 122)) : 1
    // acción bajo el puntero: el centro explica qué va a pasar
    property string hint: ""
    readonly property var about: ({ lock: "Bloquea la sesión y mantiene las apps abiertas", logout: "Cierra las apps y vuelve a la pantalla de inicio de sesión",
                                    reboot: "Cierra todas las apps y reinicia el equipo", poweroff: "Cierra todas las apps y apaga el equipo" })
    readonly property string note: armed ? "Presiona " + verbs[armed][1] + " otra vez para " + verbs[armed][0].charAt(0).toLowerCase() + verbs[armed][0].slice(1)
                                         : hint !== "" ? hint : sel ? about[sel] : ""
    // ¿hay un Windows en el menú del firmware? (equipos con arranque dual)
    property bool hasWindows: false
    Process {
        running: true
        command: ["sh", "-c", "efibootmgr 2>/dev/null | grep -q 'Windows Boot Manager'"]
        onExited: code => win.hasWindows = code === 0
    }
    readonly property point c: Qt.point(width / 2, Math.min(height / 2 - 40, safeBottom - (ring + 90) * fit))

    // BootNext: Windows arranca una sola vez y el siguiente encendido vuelve a AnuraOS. Avisa al instante
    // y, si el firmware no lo acepta, dice por qué en vez de dejar todo igual sin explicación.
    Process {
        id: toWindows
        command: ["pkexec", "/usr/lib/anura/reiniciar-en-windows"]
        stderr: StdioCollector { id: winErr }
        onExited: code => { if (code !== 0) Notifs.toast("No se pudo reiniciar en Windows",
            winErr.text.trim().split("\n").pop() || "Selecciona «Windows Boot Manager» en el menú de arranque del equipo", "dialog-warning-symbolic") }
    }
    // apps con ventana: se perdería lo que no esté guardado
    readonly property var apps: Array.from(new Set(ToplevelManager.toplevels.values.map(t => t.appId || t.title)))
    readonly property string appsText: apps.length === 1 ? "1 app abierta" : apps.length + " apps abiertas"
    readonly property var verbs: ({ logout: ["Cerrar sesión", "C"], reboot: ["Reiniciar", "R"], poweroff: ["Apagar", "A"], windows: ["Reiniciar en Windows", "W"] })
    // con apps abiertas, una letra suelta no apaga: hay que repetirla (el clic y Enter sí van directo)
    property string armed: ""
    Timer { id: disarm; interval: 4000; onTriggered: win.armed = "" }
    // acción elegida con las flechas: cada una apunta al botón de ese lado del anillo
    property string sel: ""
    onOpenChanged: if (open) { armed = ""; sel = "" }
    function press(a) {
        if (verbs[a] && apps.length && armed !== a) { sel = ""; armed = a; disarm.restart(); return }
        run(a)
    }
    function run(a) {
        Overlays.close()
        if (a === "windows" && StoreTask.active && !StoreTask.cancelable) {
            Notifs.toast("Instalación en curso", "Espera a que finalice para reiniciar en Windows", "dialog-warning-symbolic")
            return
        }
        // con pacman a medias, apagar puede dejar el sistema sin arrancar: se avisa y se puede insistir
        const safe = verb => 'if { [ -e /var/lib/pacman/db.lck ] && pgrep -x pacman >/dev/null; } || pgrep -x calamares >/dev/null; then r=$(notify-send -a AnuraOS -u critical -i dialog-warning-symbolic -A si="' + verb + ' de todos modos" '
            + '"Instalación en curso" "Interrumpirla puede dañar el sistema. Espera a que finalice"); [ "$r" = si ] || exit 0; fi; '
        if (a === "windows") {
            Notifs.toast("Reiniciando en Windows", "Cierra las apps e inicia Windows una vez", "system-reboot-symbolic")
            toWindows.running = true
            return
        }
        const cmd = {
            lock:     "exec anura-bloquear",
            logout:   safe("Cerrar sesión") + 'anura-boveda cerrar --forzar; '
                // Hyprland se cierra solo y SDDM vuelve a mostrar el inicio de sesión. Terminar la sesión a la fuerza
                // mataba también a sddm-helper («Process crashed») y quedaba la pantalla en negro
                + "hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1; sleep 6; pkill -TERM -u \"$(id -u)\" -x Hyprland",
            reboot:   safe("Reiniciar") + "exec systemctl reboot",
            poweroff: safe("Apagar") + "exec systemctl poweroff",
            suspend:  "exec systemctl suspend",
            tasks:    "exec missioncenter",
        }[a]
        Quickshell.execDetached(["sh", "-c", "sleep 0.2; " + cmd])
    }

    onKeyPressed: event => {
        const k = { [Qt.Key_L]: "lock", [Qt.Key_C]: "logout", [Qt.Key_R]: "reboot", [Qt.Key_A]: "poweroff", [Qt.Key_S]: "suspend", [Qt.Key_W]: "windows", [Qt.Key_T]: "tasks" }[event.key]
        if (k && (k !== "windows" || win.hasWindows)) { if (!event.isAutoRepeat) win.press(k); event.accepted = true; return }
        const side = { [Qt.Key_Up]: "lock", [Qt.Key_Left]: "logout", [Qt.Key_Right]: "reboot", [Qt.Key_Down]: "poweroff" }[event.key]
        if (side) { win.armed = ""; win.sel = side; event.accepted = true }
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && win.sel) { win.run(win.sel); event.accepted = true }
    }

    // Velo: penumbra de noche; de día, azul profundo: con niebla blanca las tarjetas blancas se perdían
    Rectangle {
        anchors.fill: parent
        color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(18 / 255, 38 / 255, 78 / 255, 0.42)
        opacity: stage.opacity
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.9
        // los cuatro botones salen desde detrás de la foto hasta el anillo
        property real out: win.shown || Prefs.calm ? 1 : 0.35
        Behavior on out { enabled: !Prefs.calm; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
        transform: Scale { origin.x: win.c.x; origin.y: win.c.y; xScale: stage.s * win.fit; yScale: stage.s * win.fit }

        // Anillo punteado
        Repeater {
            model: 72
            Rectangle {
                required property int index
                readonly property real a: index / 72 * Math.PI * 2
                // sin puntos bajo los cuatro botones (arriba, abajo, izquierda, derecha)
                visible: Math.abs(Math.cos(a)) * win.ring > 122 && Math.abs(Math.sin(a)) * win.ring > 44
                width: 3; height: 3; radius: 1.5
                color: Theme.isDark ? Qt.alpha(Theme.textSecondary, 0.35) : Qt.alpha("white", 0.6)
                x: win.c.x + Math.cos(a) * win.ring - 1.5
                y: win.c.y + Math.sin(a) * win.ring - 1.5
            }
        }

        // Centro: usuario
        GlassPanel {
            elevated: true
            blockInput: true
            width: 280; height: 280; radius: 140
            tint: Theme.isDark ? Theme.glassElevated : Qt.rgba(1, 1, 1, 0.9)
            x: win.c.x - 140; y: win.c.y - 140
            Column {
                anchors.centerIn: parent
                spacing: Theme.space2
                UserFace { anchors.horizontalCenter: parent.horizontalCenter; size: 108 }
                Item { width: 1; height: Theme.space1 }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, 200); text: win.userName; font.pixelSize: Theme.titleSize + 2; font.weight: Font.DemiBold }
                // en dos líneas si hace falta: en una sola se salía del círculo
                Txt { anchors.horizontalCenter: parent.horizontalCenter; width: 208; height: 36; horizontalAlignment: Text.AlignHCenter
                      wrapMode: Text.WordWrap; maximumLineCount: 2; font.pixelSize: Theme.labelSize + 1; font.weight: win.armed ? Font.DemiBold : Font.Normal
                      text: win.note !== "" ? win.note : win.apps.length ? win.appsText : "No hay apps abiertas"
                      color: win.armed && Theme.isDark ? Theme.warning : win.note !== "" ? Theme.textPrimary : Theme.textSecondary }
            }
        }

        // Píldora de sesión
        Rectangle {
            x: win.c.x - width / 2; y: win.c.y + 170
            width: sesRow.implicitWidth + Theme.space4 * 2
            height: 36; radius: 18
            color: Theme.isDark ? Theme.glassElevated : Qt.rgba(1, 1, 1, 0.86)
            border.width: 1; border.color: Theme.borderSpecular
            Row {
                id: sesRow
                anchors.centerIn: parent
                spacing: Theme.space2
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "preferences-system-time-symbolic"; size: 14 }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Encendido hace " + SystemStatus.uptimeText(); font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
            }
        }

        // Acciones en cruz
        Repeater {
            model: [
                { a: "lock",     t: "Bloquear",      k: "L", i: "system-lock-screen-symbolic", dx: 0,  dy: -1 },
                { a: "logout",   t: "Cerrar sesión", k: "C", i: "system-log-out-symbolic",     dx: -1, dy: 0 },
                { a: "reboot",   t: "Reiniciar",     k: "R", i: "system-reboot-symbolic",      dx: 1,  dy: 0 },
                { a: "poweroff", t: "Apagar",        k: "A", i: "system-shutdown-symbolic",    dx: 0,  dy: 1 }
            ]
            GlassPanel {
                id: act
                required property var modelData
                readonly property bool danger: modelData.a === "poweroff"
                elevated: true
                blockInput: true
                width: 220; height: 64; radius: 32
                borderColor: "transparent"
                // de día, tarjetas casi blancas sobre el velo azul; la de apagar, con un toque de rojo
                readonly property color tone: modelData.a === "poweroff" ? Theme.error : modelData.a === "reboot" ? Theme.warning : Theme.accentSolid
                tint: Theme.isDark ? (danger && ah.hovered ? Qt.alpha(Theme.error, 0.28) : danger ? Qt.alpha(Theme.error, 0.14) : ah.hovered ? Theme.pressTint : Theme.glassElevated)
                                   : ah.hovered ? Qt.tint("white", Qt.alpha(tone, 0.12)) : Qt.rgba(1, 1, 1, 0.93)
                readonly property bool lit: win.armed === modelData.a || win.armed === "" && win.sel === modelData.a
                x: win.c.x + modelData.dx * win.ring * stage.out - width / 2
                y: win.c.y + modelData.dy * win.ring * stage.out - height / 2
                property real p: at.pressed ? 0.95 : ah.hovered || lit ? 1.04 : 1
                // elegida con las flechas o esperando la segunda pulsación
                Rectangle { anchors { fill: parent; margins: -4 } radius: height / 2; color: "transparent"; visible: act.lit
                            border.width: 2; border.color: win.armed ? Theme.warning : Theme.accentSolid }
                scale: p
                Behavior on p { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

                // Apagar en rojo y Reiniciar en ámbar: se reconocen antes de leer
                Rectangle {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: 20
                    color: Theme.isDark ? Qt.alpha(act.tone, 0.22) : act.tone
                    Icon { anchors.centerIn: parent; themeName: act.modelData.i; size: 20; color: "white" }
                }
                Txt { x: 64; anchors.verticalCenter: parent.verticalCenter; width: 100; text: act.modelData.t; font.weight: Font.DemiBold }
                Rectangle {
                    anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    width: 28; height: 28; radius: Theme.radiusXs
                    color: Theme.pressTint
                    border.width: 1; border.color: Theme.borderSpecular
                    Txt { anchors.centerIn: parent; width: implicitWidth; text: act.modelData.k; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                }
                HoverHandler { id: ah; cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: win.hint = hovered ? win.about[act.modelData.a] : "" }
                TapHandler { id: at; onTapped: win.run(act.modelData.a) }
            }
        }

        // Fila inferior: Cancelar, Suspender y, con arranque dual, Reiniciar en Windows.
        // Menos visibles que las cuatro acciones del anillo.
        Row {
            x: win.c.x - width / 2; y: win.c.y + win.ring + 52
            spacing: Theme.space2
            Repeater {
                model: [
                    { a: "cancel",  t: "Cancelar",            k: "Esc", i: "" },
                    { a: "suspend", t: "Suspender",           k: "S",   i: "weather-clear-night-symbolic" },
                    // lo que busca quien viene de Windows al apretar Ctrl+Alt+Supr
                    { a: "tasks",   t: "Administrador de tareas", k: "T", i: "utilities-system-monitor-symbolic" },
                    { a: "windows", t: "Reiniciar en Windows", k: "W",  i: "system-reboot-symbolic" }
                ].filter(b => b.a !== "windows" || win.hasWindows)
                Rectangle {
                    id: pill
                    required property var modelData
                    width: pRow.implicitWidth + Theme.space4 * 2
                    height: 38; radius: 19
                    color: Theme.isDark ? (ph.hovered ? Theme.pressTint : Theme.glassElevated) : Qt.rgba(1, 1, 1, ph.hovered ? 1 : 0.86)
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    border.width: 1; border.color: Theme.borderSpecular
                    property real p: pt.pressed ? 0.95 : 1
                    scale: p
                    Behavior on p { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
                    Row {
                        id: pRow
                        anchors.centerIn: parent
                        spacing: Theme.space2
                        Icon { visible: pill.modelData.i !== ""; anchors.verticalCenter: parent.verticalCenter; themeName: pill.modelData.i; size: 14 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: pill.modelData.t; font.weight: Font.Medium }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(22, kt.implicitWidth + 10); height: 22; radius: 6
                            color: Theme.pressTint
                            Txt { id: kt; anchors.centerIn: parent; width: implicitWidth; text: pill.modelData.k; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold }
                        }
                    }
                    HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (pill.modelData.a === "windows") win.hint = hovered ? "Inicia Windows una vez. El próximo inicio vuelve a AnuraOS" : "" }
                    TapHandler { id: pt; onTapped: pill.modelData.a === "cancel" ? Overlays.close() : win.run(pill.modelData.a) }
                }
            }
        }
    }
}
