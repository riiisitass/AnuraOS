//@ pragma UseQApplication
//@ pragma IconTheme WhiteSur-dark
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "theme"
import "components"

import "modules/bar"
import "modules/dock"
import "modules/background"
import "modules/launcher"
import "modules/popovers"
import "modules/ribbit"
import "modules/osd"
import "modules/clipboard"
import "modules/control"
import "modules/keys"
import "modules/switcher"
import "modules/desktop"
import "modules/wallpaper"
import "modules/capture"
import "modules/polkit"
import "modules/setup"
import "modules/apps"
import "services"

// RanitaxOS v2 · shell Liquid Glass
// Ejecutar:  qs -p ~/RanitaxOS-v2/shell/shell.qml
// Demo de RibbitOrb y tema:  RANITAX_DEMO=1 qs -p ~/RanitaxOS-v2/shell/shell.qml
ShellRoot {
    id: shellRoot

    property bool showDemo: Quickshell.env("RANITAX_DEMO") === "1"

    // Overlay abierto (uno a la vez). La fuente de verdad es services/Overlays.qml,
    // para que barra, dock y overlays lo lean y lo cambien sin pasar por aquí.
    readonly property string activeOverlay: Overlays.active

    // qs -p ~/RanitaxOS-v2/shell/shell.qml ipc call theme toggle | dark | light
    IpcHandler {
        target: "theme"
        function toggle(): void { Theme.isDark = !Theme.isDark }
        function dark(): void { Theme.isDark = true }
        function light(): void { Theme.isDark = false }
    }

    // Fondo de pantalla en cada monitor (capa Background)
    Variants {
        model: Quickshell.screens
        Background {
            required property var modelData
            screen: modelData
        }
    }

    // Dock flotante en cada monitor
    Variants {
        model: Quickshell.screens
        Dock {
            required property var modelData
            screen: modelData
            onRibbitRequested: Overlays.toggle("ribbit-capsule")
            onLauncherRequested: Overlays.toggle("launcher")
        }
    }

    // Barra superior en cada monitor
    Variants {
        model: Quickshell.screens
        TopBar {
            required property var modelData
            screen: modelData
            onLauncherRequested: Overlays.toggle("launcher")
            onPopoverRequested: name => Overlays.toggle({ audio: "volume", battery: "control", notifications: "control", power: "session", calendar: "dashboard" }[name] ?? name)
        }
    }

    // ── Overlays (uno a la vez: services/Overlays.qml) ──
    Launcher {}
    VolumePopover {}
    MusicPopover {}
    NetworkPopover {}
    ControlCenter {}
    IslandDashboard { id: dashboard }
    SessionMenu {}
    DesktopMenu {}
    WidgetPicker {}
    WallpaperPicker {}
    Capture {}
    PolkitDialog {}
    Setup { id: setup }
    Personalizar { id: personalizar }
    Store { id: store }
    Anr { id: anr }
    Connections {
        target: Overlays
        function onAppRequested(name, page) { if (name === "store") store.show(); else personalizar.show(page) }
    }

    // Escritorio: papelera y widgets en la pantalla principal
    DeskGrid { screenRef: Quickshell.screens[0] }
    TrashIcon { screenRef: Quickshell.screens[0] }
    DesktopIcons { screenRef: Quickshell.screens[0] }
    // tema de las apps GTK al día con el modo claro u oscuro
    readonly property var gtkSync: GtkSync
    Variants {
        model: Desk.widgets.map(w => w.id)
        DeskWidget {
            required property string modelData
            wid: modelData
            screenRef: Quickshell.screens[0]
        }
    }
    KeysSheet {}
    Switcher { id: switcher }
    RibbitCapsule {}
    RibbitPanel {}
    RibbitWelcome {}
    ClipboardPopover {}
    Osd { id: osd }
    Toast {}
    ResizeChip {}

    // qs -p ~/RanitaxOS-v2/shell/shell.qml ipc call overlay toggle launcher
    IpcHandler {
        target: "overlay"
        function toggle(name: string): void { Overlays.toggle(name) }
        function open(name: string): void { Overlays.open(name) }
        function close(): void { Overlays.close() }
    }
    IpcHandler {
        target: "ribbit"
        function ask(text: string): void { Ribbit.send(text); Overlays.open("ribbit-panel") }
        function welcome(): void { Overlays.open("ribbit-welcome") }
    }

    // Panel de prueba de RibbitOrb y del cambio oscuro/claro
    LazyLoader {
        active: shellRoot.showDemo
        PanelWindow {
            id: win
            anchors { top: true; right: true }
            margins { top: Theme.barMargin * 2 + Theme.barHeight; right: Theme.barMargin }
            implicitWidth: 360
            implicitHeight: card.implicitHeight
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "ranitax-demo"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Rectangle {
                id: card
                anchors.fill: parent
                implicitHeight: col.implicitHeight + 48
                radius: Theme.radiusLg
                color: Theme.glassBase
                border.width: 1
                border.color: Theme.borderSpecular
                Behavior on color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }

                ColumnLayout {
                    id: col
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: "Ribbit AI"
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            font { family: Theme.fontUi; pixelSize: Theme.titleSize; weight: Font.DemiBold }
                            color: Theme.textPrimary
                        }
                        // Alternar oscuro / claro
                        Rectangle {
                            Layout.preferredWidth: 96; Layout.preferredHeight: 36
                            radius: Theme.radiusFull
                            color: Theme.glassElevated
                            border.width: 1; border.color: Theme.borderSpecular
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: Theme.isDark ? "Oscuro" : "Claro"
                                font { family: Theme.fontUi; pixelSize: Theme.bodySize; weight: Font.Medium }
                                color: Theme.textPrimary
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.isDark = !Theme.isDark }
                        }
                    }

                    // Orbe principal + tamaños de referencia
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 24
                        RibbitOrb { id: orb; size: 112; interactive: true }
                        ColumnLayout {
                            spacing: 8
                            RibbitOrb { size: Theme.orbIsland;  state: orb.state }
                            RibbitOrb { size: Theme.orbCapsule; state: orb.state }
                            RibbitOrb { size: Theme.orbPanel;   state: orb.state }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: "Estado: " + orb.state
                        font { family: Theme.fontMono; pixelSize: Theme.monoSize }
                        color: Theme.textSecondary
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        rowSpacing: 8; columnSpacing: 8

                        Repeater {
                            model: [
                                { id: "quieto",      label: "Quieto",      tint: Theme.accentPurple },
                                { id: "escuchando",  label: "Escuchando",  tint: Theme.accentCyan },
                                { id: "pensando",    label: "Pensando",    tint: Theme.accentPurple },
                                { id: "feliz",       label: "Feliz",       tint: Theme.success },
                                { id: "alerta",      label: "Alerta",      tint: Theme.error },
                                { id: "minimalista", label: "Minimalista", tint: Theme.accentCyan }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: orb.state === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: Theme.radiusMd
                                color: active ? Qt.alpha(modelData.tint, 0.28) : Theme.glassElevated
                                border.width: 1
                                border.color: active ? modelData.tint : Theme.borderSpecular
                                scale: tap.pressed ? 0.96 : 1.0
                                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

                                Text {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    text: modelData.label
                                    font { family: Theme.fontUi; pixelSize: Theme.bodySize; weight: Font.Medium }
                                    color: Theme.textPrimary
                                }
                                MouseArea { id: tap; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: orb.state = modelData.id }
                            }
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "osd"
        function brightness(): void { osd.showBrightness() }
        function volume(): void { osd.show("volume", SystemStatus.volume, SystemStatus.muted) }
    }
    IpcHandler {
        target: "toast"
        function send(summary: string, body: string): void { Notifs.toast(summary, body, "") }
    }
    // Alt + Tab: abre el selector o pasa a la siguiente ventana
    IpcHandler {
        target: "switcher"
        function next(): void { switcher.next(1) }
        function prev(): void { switcher.next(-1) }
    }
    // Impr Pant: captura inteligente
    IpcHandler {
        target: "capture"
        function start(): void { Overlays.capture() }
    }
    IpcHandler {
        target: "setup"
        function start(step: int): void { setup.step = step; Overlays.open("setup") }
    }
    IpcHandler {
        target: "app"
        function personalizar(page: string): void { Overlays.app("personalizar", page) }
        function store(): void { Overlays.app("store") }
    }
    IpcHandler {
        target: "anr"
        function warn(name: string, pid: int): void { anr.show(name, pid) }
    }
    IpcHandler {
        target: "dashboard"
        function tab(n: int): void { Overlays.open("dashboard"); dashboard.tab = n }
    }
    IpcHandler {
        target: "dnd"
        function toggle(): void { Notifs.doNotDisturb = !Notifs.doNotDisturb }
    }
}
