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
    property var times: ({})                 // id → cuándo llegó (para «hace 5 min»)
    function ago(n) {
        const t = times[n.id]; if (!t) return ""
        const m = Math.floor((Date.now() - t) / 60000)
        return m < 1 ? "ahora" : m < 60 ? "hace " + m + " min" : "hace " + Math.floor(m / 60) + " h"
    }
    function buttons(n) {
        return (n.actions || []).filter(a => a.identifier !== "default" && a.text).slice(0, 3)
            .map(a => ({ t: a.text, a: () => a.invoke() }))
    }
    function defaultAction(n) {
        const d = (n.actions || []).find(a => a.identifier === "default")
        return d ? () => d.invoke() : null
    }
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
            root.times[n.id] = Date.now()
            if (!root.doNotDisturb)
                root.toastRequested({ summary: n.summary, body: n.body, icon: n.appIcon || n.image || "", appName: n.appName,
                                      // los botones de la notificación (p. ej. «Responder», «Abrir») también en el aviso
                                      actions: root.buttons(n), tap: root.defaultAction(n) })
        }
    }
}
