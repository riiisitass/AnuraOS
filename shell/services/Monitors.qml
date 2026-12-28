pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Las pantallas conectadas, con sus resoluciones y Hz (Personalizar › Pantalla). Un cambio se prueba 15 segundos:
// si nadie lo confirma (la imagen no se ve), vuelve solo. Al confirmarlo lo recuerda anura-monitores.
Singleton {
    id: root
    property var list: []
    property int secs: 0
    property var _before: []
    property string prevText: ""

    function refresh() { if (!read.running) read.running = true }
    Process {
        id: read
        command: ["hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector { onStreamFinished: { try { root.list = JSON.parse(text).filter(m => !m.disabled) } catch (e) { console.warn("monitores:", text.slice(0, 200)) } } }
    }
    // dos lecturas: un equipo lento puede tardar en cambiar de modo y la primera traería el anterior
    Timer { id: later; interval: 900; onTriggered: { root.refresh(); settle.restart() } }
    Timer { id: settle; interval: 2500; onTriggered: root.refresh() }
    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (!/^monitor(added|removed)/.test(ev.name)) return; if (root.list.length) later.restart(); offer.restart() }
    }

    // Un monitor externo arranca con los Hz que él mismo pide, muchas veces 60 aunque llegue a 144 o más. Se ofrece una vez
    // por monitor; al aceptarlo rigen los 15 segundos de prueba. La pantalla de un portátil la lleva SystemStatus
    Timer { id: offer; interval: 45000; running: true; onTriggered: root.list.length ? root.offerRate() : offerRead.running = true }
    Process {
        id: offerRead
        command: ["sh", "-c", "[ ! -d /run/archiso ] && hyprctl -j monitors all"]
        stdout: StdioCollector { onStreamFinished: { try { root.list = JSON.parse(text).filter(m => !m.disabled); root.offerRate() } catch (e) { /* sesión en vivo */ } } }
    }
    function offerRate() {
        if (SystemStatus.gameMode || SystemStatus.covered || secs > 0) { offer.restart(); return }
        const m = list.find(x => !(SystemStatus.hasBattery && /^eDP/.test(x.name)) && Prefs.hzOffered.indexOf(x.description || x.name) < 0 && (rates(x)[0] || 0) - x.refreshRate >= 10)
        if (!m) return
        const hz = rates(m)[0], name = m.name
        Prefs.set("hzOffered", Prefs.hzOffered.concat([m.description || m.name]).slice(-20))
        Notifs.toast("Tu monitor admite " + Math.round(hz) + " Hz", title(m) + " · ahora usa " + Math.round(m.refreshRate) + " Hz. Con más, el movimiento es más fluido", "video-display-symbolic",
            { stay: true, actions: [{ t: "Usar " + Math.round(hz) + " Hz", a: () => { const n = root.list.find(x => x.name === name); if (n) root.setMode(name, n.width, n.height, hz) } }] })
    }

    // nombre que se entiende: la del portátil, o marca y modelo
    function title(m) {
        if (/^(eDP|LVDS|DSI)/.test(m.name)) return "Pantalla integrada"
        const n = ((m.make || "").split(" ")[0] + " " + (m.model || "")).trim()
        return n || "Pantalla"
    }
    // tamaño que ocupa en el escritorio: con su escala y su giro
    function box(m) {
        const w = m.width / m.scale, h = m.height / m.scale
        return m.transform % 2 ? { x: m.x, y: m.y, w: h, h: w } : { x: m.x, y: m.y, w: w, h: h }
    }
    function modes(m) {
        return (m.availableModes || []).map(s => /^(\d+)x(\d+)@([\d.]+)Hz$/.exec(s)).filter(r => r).map(r => ({ w: +r[1], h: +r[2], hz: +r[3] }))
    }
    // resoluciones de mayor a menor; primero las que tienen la forma de la pantalla. La primera que informa el monitor es la suya
    function sizes(m) {
        const all = modes(m), best = all[0], seen = {}, out = []
        if (!best) return out
        const max = all.reduce((a, b) => b.w * b.h > a.w * a.h ? b : a), form = m.width / m.height
        for (const o of all) {
            const k = o.w + "x" + o.h
            if (seen[k] || o.h < 600) continue
            seen[k] = true
            out.push({ w: o.w, h: o.h, best: o.w === best.w && o.h === best.h, now: o.w === m.width && o.h === m.height, fits: Math.abs(o.w / o.h - form) < 0.02 || o.w === max.w && o.h === max.h })
        }
        return out.sort((a, b) => b.w * b.h - a.w * a.h)
    }
    // Hz de la resolución de ahora, sin repetir los que se leen igual (59,94 y 60)
    function rates(m) {
        const out = []
        modes(m).filter(o => o.w === m.width && o.h === m.height).sort((a, b) => b.hz - a.hz)
                .forEach(o => { if (!out.some(x => Math.round(x) === Math.round(o.hz))) out.push(o.hz) })
        return out
    }
    function _q(s) { return String(s).replace(/\\/g, "\\\\").replace(/'/g, "\\'") }
    function _lua(m) {
        const src = list.find(x => String(x.id) === String(m.mirrorOf) && x.id !== m.id)      // en espejo: sigue así
        return "hl.monitor({ output = '" + _q(m.name) + "', mode = '" + m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2) + "', position = '" + m.x + "x" + m.y
             + "', scale = " + m.scale + ", transform = " + m.transform + (src ? ", mirror = '" + _q(src.name) + "'" : "") + " })"
    }
    function _send(ms) { Quickshell.execDetached(["hyprctl", "dispatch", "function() " + ms.map(_lua).join(" ") + " end"]); list = ms; later.restart() }

    function setMode(name, w, h, hz) {
        const m = list.find(x => x.name === name)
        if (!m || m.width === w && m.height === h && Math.abs(m.refreshRate - hz) < 0.01) return
        if (secs === 0) { _before = list; prevText = m.width + " × " + m.height + " a " + Math.round(m.refreshRate) + " Hz" }
        const was = box(m), next = Object.assign({}, m, { width: w, height: h, refreshRate: hz }), now = box(next)
        // las que están a la derecha o debajo se corren, para que no queden encimadas ni con un hueco
        const ms = list.map(o => o.name === name ? next
            : Object.assign({}, o, { x: o.x >= was.x + was.w - 1 ? Math.round(o.x + now.w - was.w) : o.x, y: o.y >= was.y + was.h - 1 ? Math.round(o.y + now.h - was.h) : o.y }))
        secs = 15
        _send(ms)
    }
    function setSize(name, w, h) {
        const m = list.find(x => x.name === name)
        if (!m) return
        const hz = modes(m).filter(o => o.w === w && o.h === h).map(o => o.hz)
        // los mismos Hz si existen; si no, los más altos
        if (hz.length) setMode(name, w, h, hz.find(x => Math.abs(x - m.refreshRate) < 0.6) ?? Math.max(...hz))
    }
    function keep() {
        // la pantalla integrada la vuelve a poner SystemStatus al iniciar y con el cargador: tiene que saber qué se eligió
        const p = list.find(m => /^eDP/.test(m.name))
        if (p && SystemStatus.hasBattery) {
            const old = Prefs.panelMode.split("@")[1]
            Prefs.set("panelMode", p.width + "x" + p.height + "@" + (SystemStatus.onBattery ? (old || "0") : p.refreshRate.toFixed(2)))
        }
        secs = 0; later.restart(); Quickshell.execDetached(["anura-monitores", "guardar"]) }
    function undo() { secs = 0; _send(_before) }
    Timer { interval: 1000; repeat: true; running: root.secs > 0; onTriggered: { if (root.secs === 1) root.undo(); else root.secs-- } }
}
