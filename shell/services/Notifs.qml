pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Servidor de notificaciones del escritorio (org.freedesktop.Notifications).
// Guarda las recibidas para el centro de notificaciones.
Singleton {
    id: root

    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length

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
        onNotification: n => { n.tracked = true }
    }
}
