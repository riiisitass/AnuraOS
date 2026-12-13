import QtQuick
import Quickshell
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

    readonly property string userName: {
        // el nombre elegido en Personalizar › Perfil, o el usuario con mayúscula
        if (Prefs.displayName) return Prefs.displayName
        const u = Quickshell.env("USER") || "liveuser"
        return u.charAt(0).toUpperCase() + u.slice(1)
    }
    readonly property real ring: 300
    // acción bajo el puntero: el centro explica qué va a pasar
    property string hint: ""
    readonly property point c: Qt.point(width / 2, height / 2 - 40)

    function run(a) {
        Overlays.close()
        const cmd = {
            lock:     "pidof hyprlock || qs -p ~/.config/ranitax/shell/shell.qml ipc call lock now || exec hyprlock",
            logout:   'exec loginctl terminate-session "$XDG_SESSION_ID"',
            reboot:   "exec systemctl reboot",
            poweroff: "exec systemctl poweroff",
            suspend:  "exec systemctl suspend"
        }[a]
        Quickshell.execDetached(["sh", "-c", "sleep 0.2; " + cmd])
    }

    onKeyPressed: event => {
        const k = { [Qt.Key_L]: "lock", [Qt.Key_C]: "logout", [Qt.Key_R]: "reboot", [Qt.Key_A]: "poweroff", [Qt.Key_S]: "suspend" }[event.key]
        if (k) { win.run(k); event.accepted = true }
    }

    // Velo oscuro
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.9
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
        transform: Scale { origin.x: win.c.x; origin.y: win.c.y; xScale: stage.s; yScale: stage.s }

        // Anillo punteado
        Repeater {
            model: 72
            Rectangle {
                required property int index
                readonly property real a: index / 72 * Math.PI * 2
                // sin puntos bajo los cuatro botones (arriba, abajo, izquierda, derecha)
                visible: Math.abs(Math.sin(a * 2)) > 0.36
                width: 3; height: 3; radius: 1.5
                color: Theme.borderSpecular
                x: win.c.x + Math.cos(a) * win.ring - 1.5
                y: win.c.y + Math.sin(a) * win.ring - 1.5
            }
        }

        // Centro: usuario
        GlassPanel {
            elevated: true
            blockInput: true
            width: 280; height: 280; radius: 140
            x: win.c.x - 140; y: win.c.y - 140
            Column {
                anchors.centerIn: parent
                spacing: Theme.space2
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 108; height: 108; radius: 54
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accentPurple }
                        GradientStop { position: 1.0; color: Qt.lighter(Theme.accentPurple, 1.25) }
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 70; height: 70
                        source: Qt.resolvedUrl("../../assets/rana-blanca.png")
                        sourceSize: Qt.size(140, 140)
                        smooth: true
                    }
                }
                Item { width: 1; height: Theme.space1 }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: win.userName; font.pixelSize: Theme.titleSize + 2; font.weight: Font.DemiBold }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: win.hint !== "" ? win.hint : "RanitaxOS · Arch Linux"; color: win.hint !== "" ? Theme.textPrimary : Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            }
        }

        // Píldora de sesión
        Rectangle {
            x: win.c.x - width / 2; y: win.c.y + 170
            width: sesRow.implicitWidth + Theme.space4 * 2
            height: 36; radius: 18
            color: Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Row {
                id: sesRow
                anchors.centerIn: parent
                spacing: Theme.space2
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "preferences-system-time-symbolic"; size: 14 }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Sesión activa · " + SystemStatus.uptimeText() + " encendido"; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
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
                borderColor: danger ? Qt.alpha(Theme.error, 0.7) : Theme.borderSpecular
                tint: danger && ah.hovered ? Qt.alpha(Theme.error, 0.28) : danger ? Qt.alpha(Theme.error, 0.14)
                      : ah.hovered ? Theme.pressTint : Theme.glassElevated
                x: win.c.x + modelData.dx * win.ring - width / 2
                y: win.c.y + modelData.dy * win.ring - height / 2
                property real p: at.pressed ? 0.95 : ah.hovered ? 1.04 : 1
                scale: p
                Behavior on p { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

                // Apagar en rojo y Reiniciar en ámbar: se reconocen antes de leer
                Icon { x: 30; anchors.verticalCenter: parent.verticalCenter; themeName: act.modelData.i; size: 20
                       color: act.modelData.a === "poweroff" ? Theme.error : act.modelData.a === "reboot" ? Theme.warning : Theme.textPrimary
                       tinted: act.modelData.a === "poweroff" || act.modelData.a === "reboot" }
                Txt { x: 64; anchors.verticalCenter: parent.verticalCenter; width: 100; text: act.modelData.t; font.weight: Font.DemiBold }
                Rectangle {
                    anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    width: 28; height: 28; radius: Theme.radiusXs
                    color: Theme.pressTint
                    border.width: 1; border.color: Theme.borderSpecular
                    Txt { anchors.centerIn: parent; width: implicitWidth; text: act.modelData.k; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                }
                HoverHandler { id: ah; cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: win.hint = hovered ? ({ lock: "Tus apps siguen abiertas detrás de la contraseña",
                        logout: "Se cierran tus apps y vuelves a la pantalla de inicio",
                        reboot: "Se cierra todo y el equipo vuelve a encender",
                        poweroff: "Se cierra todo y el equipo se apaga" })[act.modelData.a] : "" }
                TapHandler { id: at; onTapped: win.run(act.modelData.a) }
            }
        }

        // Suspender (tecla S): al lado de Cancelar, menos visible que las cuatro principales
        Rectangle {
            x: win.c.x - (cRow.implicitWidth + sRow.implicitWidth + Theme.space4 * 4 + Theme.space2) / 2 + cRow.implicitWidth + Theme.space4 * 2 + Theme.space2; y: win.c.y + win.ring + 52
            width: sRow.implicitWidth + Theme.space4 * 2
            height: 38; radius: 19
            color: sh.hovered ? Theme.pressTint : Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Row {
                id: sRow
                anchors.centerIn: parent
                spacing: Theme.space2
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "weather-clear-night-symbolic"; size: 14 }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Suspender"; font.weight: Font.Medium }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 6
                    color: Theme.pressTint
                    Txt { anchors.centerIn: parent; width: implicitWidth; text: "S"; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold }
                }
            }
            HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: win.run("suspend") }
        }
        // Cancelar
        Rectangle {
            x: win.c.x - (cRow.implicitWidth + sRow.implicitWidth + Theme.space4 * 4 + Theme.space2) / 2; y: win.c.y + win.ring + 52
            width: cRow.implicitWidth + Theme.space4 * 2
            height: 38; radius: 19
            color: ch.hovered ? Theme.pressTint : Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Row {
                id: cRow
                anchors.centerIn: parent
                spacing: Theme.space2
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Cancelar"; font.weight: Font.Medium }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 22; radius: 6
                    color: Theme.pressTint
                    Txt { anchors.centerIn: parent; width: implicitWidth; text: "Esc"; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold }
                }
            }
            HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Overlays.close() }
        }
    }
}
