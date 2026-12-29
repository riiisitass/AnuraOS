pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "."

// Quién está usando el micrófono, la cámara o compartiendo la pantalla, a partir de los nodos de
// PipeWire (sin procesos ni temporizadores: se actualiza cuando un nodo aparece o desaparece).
// - micrófono: una app que graba audio (Stream/Input/Audio); no cuenta escuchar lo que suena
//   (stream.capture.sink, p. ej. un visualizador).
// - cámara: una app que recibe video por PipeWire (Stream/Input/Video). Las que abren
//   /dev/video directamente no pasan por aquí.
// - pantalla: el portal de Hyprland compartiendo (nodo de video de xdg-desktop-portal-hyprland).
Singleton {
    id: root

    // candidatos: flujos de entrada y fuentes de video (pocos); el tracker carga sus propiedades
    readonly property var _cand: Pipewire.nodes.values.filter(n => !n.isSink && (n.isStream || !n.audio))
    PwObjectTracker { objects: root._cand }

    function _cls(n) { return (n.properties || {})["media.class"] || "" }
    function _app(n) {
        const p = n.properties || {}
        // el oído de Ribbit graba con pw-record
        if (Voice.listening && /^pw-(record|cat)$/.test(p["application.name"] || p["application.process.binary"] || n.name || "")) return "Ribbit"
        return p["application.name"] || p["application.process.binary"] || n.description || n.name || "Una app"
    }
    function _names(list) { return [...new Set(list.map(_app))] }

    // el medidor del panel de Sonido escucha el micrófono para mostrar su nivel: solo se descuenta con ese panel a la vista
    function _meter(n) { return Overlays.active === "volume" && (n.properties || {})["application.name"] === "Quickshell Peak Detect" }
    // el filtro «Micrófono sin ruido» también graba: salía como una app llamada «echo-cancel…». Cuenta la app que lo usa a él
    function _filter(n) { return /^(echo-cancel|anura-mic)/i.test(n.name || "") || /^echo-cancel/.test((n.properties || {})["node.group"] || "") }
    readonly property var micNodes: _cand.filter(n => !_filter(n) && _cls(n) === "Stream/Input/Audio" && (n.properties || {})["stream.capture.sink"] + "" !== "true" && !_meter(n))
    readonly property var camNodes: _cand.filter(n => _cls(n) === "Stream/Input/Video")
    readonly property var screenNodes: _cand.filter(n => _cls(n) === "Video/Source" && /xdph|hyprland/i.test((n.name || "") + " " + ((n.properties || {})["node.name"] || "")))

    readonly property string micApps: _names(micNodes).join(", ")
    readonly property string camApps: _names(camNodes).join(", ")
    readonly property bool mic: micNodes.length > 0
    readonly property bool camera: camNodes.length > 0
    readonly property bool screen: screenNodes.length > 0
    readonly property bool any: mic || camera || screen

    // «Discord usa el micrófono · Firefox, la cámara»
    readonly property string summary: {
        const parts = []
        if (mic) parts.push(_names(micNodes).join(", ") + " usa el micrófono")
        if (camera) parts.push(_names(camNodes).join(", ") + " usa la cámara")
        if (screen) parts.push("Pantalla compartida en curso")
        return parts.join(" · ")
    }
}
