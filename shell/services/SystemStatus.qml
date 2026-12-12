pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// Estado del sistema para la barra: red, Bluetooth, volumen y batería.
// Todo sale de los servicios nativos de Quickshell (NetworkManager, BlueZ,
// PipeWire, UPower): sin procesos ni timers.
Singleton {
    id: root

    // ── Red ─────────────────────────────────────────────────
    readonly property var _devices: Networking.devices.values
    readonly property var _wifiDev: _devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wired: _devices.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var wifi: _wifiDev?.networks.values.find(n => n.connected) ?? null
    readonly property real wifiStrength: {
        const s = wifi?.signalStrength ?? 0
        return s > 1 ? s / 100 : s
    }
    readonly property bool online: wired || wifi !== null
    // "wired" | "wifi" | "wifi-off" | "offline"
    readonly property string netKind: wired ? "wired" : !wifiEnabled ? "wifi-off" : wifi ? "wifi" : "offline"
    readonly property bool hasWifi: _wifiDev !== null
    function setWifi(on) { Networking.wifiEnabled = on }
    readonly property string netLabel: wired ? "Cable" : wifi ? wifi.name : wifiEnabled ? "Sin conexión" : "Wi-Fi apagado"

    // ── Bluetooth ───────────────────────────────────────────
    readonly property var _adapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: _adapter !== null
    readonly property bool btEnabled: _adapter?.enabled ?? false
    readonly property int btConnected: btEnabled ? Bluetooth.devices.values.filter(d => d.connected).length : 0

    // ── Audio ───────────────────────────────────────────────
    readonly property var _sink: Pipewire.defaultAudioSink
    readonly property real volume: _sink?.audio?.volume ?? 0
    readonly property bool muted: _sink?.audio?.muted ?? true
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    // Salidas de audio reales (sin flujos de apps)
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var defaultSink: _sink
    function sinkName(n) { return n ? (n.description || n.nickname || n.name) : "" }
    function setVolume(v) {
        if (!_sink?.audio) return
        _sink.audio.muted = false
        _sink.audio.volume = Math.max(0, Math.min(1, v))
    }
    function toggleMute() { if (_sink?.audio) _sink.audio.muted = !_sink.audio.muted }
    function setSink(n) { Pipewire.preferredDefaultAudioSink = n }

    // ── Batería (la VM no tiene: hasBattery = false) ───────
    readonly property var _bat: UPower.displayDevice
    readonly property bool hasBattery: (_bat?.isLaptopBattery ?? false) && (_bat?.isPresent ?? true)
    readonly property real battery: _bat?.percentage ?? 0            // 0..1
    readonly property bool charging: _bat?.state === UPowerDeviceState.Charging
                                     || _bat?.state === UPowerDeviceState.FullyCharged

    // ── Notificaciones (placeholder hasta el módulo de notificaciones) ──
    property int unread: 0
}
