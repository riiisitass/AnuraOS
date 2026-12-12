pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "."

// Servidor de notificaciones del escritorio (org.freedesktop.Notifications).
// Guarda las recibidas para el centro de notificaciones.
Singleton {
    id: root

    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length

    // Toasts: el de una notificación nueva o uno interno del shell (Notifs.toast(...))
    signal toastRequested(var t)     // { summary, body, icon, appName }
    property bool doNotDisturb: Prefs.doNotDisturb
    onDoNotDisturbChanged: if (Prefs.doNotDisturb !== doNotDisturb) Prefs.set("doNotDisturb", doNotDisturb)   // se recuerda al reiniciar
    // extra (opcional): { image: ruta de una vista previa, actions: [{ t, a }], tap: función al hacer clic }
    function toast(summary, body, icon, extra) {
        const x = extra || {}
        toastRequested({ summary: summary, body: body || "", icon: icon || "", appName: "RanitaxOS",
                         image: x.image || "", actions: x.actions || [], tap: x.tap || null })
    }

    function dismiss(n) { n.dismiss() }
    function clearAll() {
        const all = list.slice()
        for (const n of all) n.dismiss()
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            n.tracked = true
            if (!root.doNotDisturb)
                root.toastRequested({ summary: n.summary, body: n.body, icon: n.appIcon || n.image || "", appName: n.appName })
        }
    }
}
