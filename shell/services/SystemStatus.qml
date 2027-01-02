pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Io
import Quickshell.Hyprland

// Estado del sistema para la barra: red, Bluetooth, volumen y batería.
// Todo sale de los servicios nativos de Quickshell (NetworkManager, BlueZ,
// PipeWire, UPower): sin procesos ni timers.
Singleton {
    id: root

    // ── Red ─────────────────────────────────────────────────
    // una sola pasada por las tarjetas de red: cable enchufado y red inalámbrica en uso
    readonly property var _enlace: {
        let cable = false, red = null
        for (const tarjeta of Networking.devices.values) {
            if (tarjeta.type === DeviceType.Wired) cable = cable || tarjeta.connected
            else if (tarjeta.type === DeviceType.Wifi && !red)
                for (const n of tarjeta.networks.values) if (n.connected) { red = n; break }
        }
        return { cable: cable, red: red }
    }
    readonly property var _tarjetaWifi: Networking.devices.values.find(t => t.type === DeviceType.Wifi) ?? null
    readonly property bool wired: _enlace.cable
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var wifi: _enlace.red
    // la señal llega en 0..1 o en 0..100 según la versión: siempre se deja en 0..1
    readonly property real wifiStrength: wifi ? Math.min(1, (wifi.signalStrength || 0) / (wifi.signalStrength > 1 ? 100 : 1)) : 0
    readonly property bool online: _enlace.cable || _enlace.red !== null
    // conectado al router pero sin salida a internet (lo comprueba NetworkManager). «Portal»: falta iniciar sesión en la red
    readonly property bool noInternet: online && (Networking.connectivity === NetworkConnectivity.None || Networking.connectivity === NetworkConnectivity.Limited)
    // algo falló por la red: que NetworkManager lo compruebe ya, sin esperar su turno. Si el Wi-Fi quedó mudo, lo
    // reconecta (pkgs/anura-settings: dispatcher.d/90-anura-wifi)
    function recheckNet() { if (Networking.canCheckConnectivity) Networking.checkConnectivity() }
    // Cambiaron la contraseña del router: NetworkManager prueba la guardada, falla y se queda desconectado sin decir
    // nada. Aquí se avisa una vez y el panel de Red abre el campo de esa red.
    property string badKey: ""         // red cuya contraseña guardada ya no sirve
    property string askKey: ""         // red a la que el panel de Red le pide la contraseña al abrirse
    property string joining: ""        // intento hecho a mano: ya lo cuenta quien lo lanzó
    function typeKey(ssid) { askKey = ssid; Overlays.netTab = 0; Overlays.open("network") }
    function knows(ssid) { return _tarjetaWifi?.networks.values.some(n => n.name === ssid && n.known) ?? false }
    Instantiator {
        model: root._tarjetaWifi?.networks ?? null
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectedChanged() { if (modelData.connected && root.badKey === modelData.name) root.badKey = "" }
            function onConnectionFailed(reason) {
                const n = modelData.name
                if (reason !== ConnectionFailReason.NoSecrets || root.joining === n || root.badKey === n) return
                root.badKey = n
                if (Overlays.active === "network") return      // ya se ve en la lista
                Notifs.toast("Contraseña de Wi-Fi no válida", n + " ya no acepta la contraseña guardada", "network-wireless-offline-symbolic",
                             { actions: [{ t: "Escribir contraseña", a: () => root.typeKey(n) }], tap: () => root.typeKey(n) })
            }
        }
    }
    // "wired" | "wifi" | "wifi-off" | "offline"
    readonly property string netKind: wired ? "wired" : !wifiEnabled ? "wifi-off" : wifi ? "wifi" : "offline"
    readonly property bool hasWifi: _tarjetaWifi !== null
    // encender también sale del modo avión, espera a que vuelva la tarjeta, busca redes y reconecta la guardada
    readonly property bool wifiWaking: wifiOn.running      // «Encendiendo…» en los paneles
    readonly property bool wifiRestarting: wifiOn.running && wifiOn.mode === "reiniciar"
    readonly property string wifiWakingText: wifiRestarting ? "Reiniciando el Wi-Fi…" : "Activando el Wi-Fi…"
    // una línea de «nmcli -t» en sus campos («\\:» es un dos puntos del nombre). A mano: el motor de Qt no
    // separa con (?<!…) y la línea entera quedaba en un solo campo, así que nunca aparecía ninguna red
    function nmFields(line) {
        const out = [""]
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length) out[out.length - 1] += line[++i]
            else if (line[i] === ":") out.push("")
            else out[out.length - 1] += line[i]
        }
        return out
    }
    signal wifiReady()                                     // terminó: los paneles vuelven a pedir la lista
    function setWifi(on) {
        if (!on) { wifiOn.running = false; Networking.wifiEnabled = false; return }      // si aún se estaba encendiendo, lo volvía a encender
        airplane = false
        wifiOn.running = true
    }
    // tarjeta trabada (no ve ninguna red): recarga su controlador y reconecta
    function restartWifi() { if (wifiOn.running) return; airplane = false; wifiOn.mode = "reiniciar"; wifiOn.running = true }
    Process {
        id: wifiOn
        property string mode: "encender"
        command: ["anura-wifi", mode]
        onExited: code => {
            if (mode === "reiniciar" && code !== 0 && code !== 15) Notifs.toast("No se pudo reiniciar el Wi-Fi", "Reinicia el equipo si las redes no aparecen", "network-wireless-offline-symbolic")
            mode = "encender"; root.wifiReady()
        }
    }
    readonly property string netLabel: wired ? "Cable" : wifi ? wifi.name : wifiEnabled ? "Sin conexión" : "Wi-Fi apagado"
    // red medida: datos móviles o el celular compartiendo internet (NetworkManager lo marca solo con los
    // teléfonos Android y iPhone, o a mano en la conexión). La Tienda pregunta antes de descargar.
    property bool metered: false
    onNetLabelChanged: meteredLater.restart()
    function checkMetered() { meteredProc.running = true }   // también al abrir la Tienda (el ajuste cambia sin reconectar)
    Timer { id: meteredLater; interval: 1500; onTriggered: meteredProc.running = true }
    Process {
        id: meteredProc
        running: true
        command: ["busctl", "get-property", "org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager",
                  "org.freedesktop.NetworkManager", "Metered"]
        // u 1 = sí, u 3 = probablemente sí (0 desconocido, 2 no, 4 probablemente no)
        stdout: StdioCollector { onStreamFinished: root.metered = /^u [13]\b/.test(text.trim()) }
    }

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
    // sin parlantes, PipeWire pone una salida de mentira («auto_null»): no cuenta
    readonly property var defaultSink: _sink && _sink.name !== "auto_null" ? _sink : null
    function sinkName(n) { return n ? (n.description || n.nickname || n.name) : "" }
    function setVolume(v) {
        if (!_sink?.audio) return
        _sink.audio.muted = false
        _sink.audio.volume = Math.max(0, Math.min(1, v))
    }
    function toggleMute() { if (_sink?.audio) _sink.audio.muted = !_sink.audio.muted }
    function setSink(n) { Pipewire.preferredDefaultAudioSink = n }

    // ── Micrófono ─────────────────────────────────────────
    readonly property var _source: Pipewire.defaultAudioSource
    readonly property bool hasMic: !!_source?.audio
    readonly property bool micMuted: _source?.audio?.muted ?? true
    PwObjectTracker { objects: [Pipewire.defaultAudioSource] }
    function toggleMic() { if (_source?.audio) _source.audio.muted = !_source.audio.muted }

    // ── Mantener activo: la pantalla no se apaga ni se bloquea sola ──
    // Pide a logind que no cuente la inactividad (hypridle lo respeta). Antes se congelaba hypridle, y como él
    // atiende los pedidos de bloqueo, Super+L y el bloqueo al suspender dejaban de funcionar.
    property bool caffeine: false
    function setCaffeine(on) {
        caffeine = on
        Notifs.toast(on ? "Mantener activo: activado" : "Mantener activo: desactivado",
                     on ? "La pantalla no se apagará ni se bloqueará automáticamente" : "La pantalla volverá a apagarse automáticamente", "")
    }
    // termina junto con el shell aunque este se caiga
    Process {
        running: root.caffeine
        command: ["sh", "-c", "exec systemd-inhibit --what=idle --mode=block --who=AnuraOS --why='Mantener activo' tail --pid=$PPID -f /dev/null"]
    }

    // ── Batería (la VM no tiene: hasBattery = false) ───────
    readonly property var _bat: UPower.displayDevice
    readonly property bool hasBattery: (_bat?.isLaptopBattery ?? false) && (_bat?.isPresent ?? true)
    readonly property real battery: _bat?.percentage ?? 0            // 0..1
    // PendingCharge: enchufado con la carga limitada (al 60 u 80 %); parecía que se estaba gastando
    readonly property bool charging: _bat?.state === UPowerDeviceState.Charging || _bat?.state === UPowerDeviceState.PendingCharge
                                     || _bat?.state === UPowerDeviceState.FullyCharged
    // «2 h 10 min restantes» o «carga completa en 40 min» (vacío si UPower aún no lo sabe)
    readonly property string batteryTime: {
        const full = _bat?.state === UPowerDeviceState.FullyCharged
        if (full) return "Carga completa"
        const t = charging ? (_bat?.timeToFull ?? 0) : (_bat?.timeToEmpty ?? 0)
        if (t <= 0) return ""
        const h = Math.floor(t / 3600), m = Math.round((t % 3600) / 60)
        const d = (h ? h + " h " : "") + m + " min"
        return charging ? "Llena en " + d : d + " restantes"
    }

    // todas las baterías a la vista: el equipo, lo conectado (Bluetooth o receptor USB) y el celular
    // [{ n, v: 0..1, icon, charging }]
    readonly property var batteries: {
        const out = [], seen = []
        const add = (n, v, icon, c) => { const k = n.toLowerCase(); if (v > 0 && !seen.includes(k)) { seen.push(k); out.push({ n: n, v: Math.min(1, v), icon: icon, charging: !!c }) } }
        if (hasBattery) add("Equipo", battery, "computer-laptop-symbolic", charging)
        for (const d of btEnabled ? Bluetooth.devices.values : [])
            if (d.connected && d.batteryAvailable) add(d.name || "Bluetooth", d.battery, /head|audio|ear/i.test(d.icon) ? "audio-headphones-symbolic" : /gam|joy/i.test(d.icon) ? "input-gaming-symbolic" : /key/i.test(d.icon) ? "input-keyboard-symbolic" : /mouse/i.test(d.icon) ? "input-mouse-symbolic" : "bluetooth-active-symbolic")
        for (const d of UPower.devices.values)
            if (!d.isLaptopBattery && d !== _bat && d.model && d.percentage > 0 && d.type !== UPowerDeviceType.LinePower)
                add(d.model, d.percentage, d.type === UPowerDeviceType.Keyboard ? "input-keyboard-symbolic" : d.type === UPowerDeviceType.GamingInput ? "input-gaming-symbolic" : d.type === UPowerDeviceType.Mouse ? "input-mouse-symbolic" : "audio-headphones-symbolic", d.state === UPowerDeviceState.Charging)
        for (const p of phones) add(p.nombre, p.bateria / 100, "phone-symbolic", p.cargando)
        return out
    }

    // ── Bluetooth: encender/apagar ──
    function setBluetooth(on) { if (_adapter) _adapter.enabled = on }
    // apaga y enciende la radio: basta para la mayoría de las trabas, y no pide contraseña (rfkill es de la sesión)
    property bool btRestarting: false
    function restartBluetooth() {
        if (btRestarting) return
        btRestarting = true
        Notifs.run(["sh", "-c", "rfkill block bluetooth && sleep 2 && rfkill unblock bluetooth && sleep 2"], null,
            ["No se pudo reiniciar el Bluetooth", "Reinicia el equipo si el problema continúa", "bluetooth-disabled-symbolic"],
            ok => { btRestarting = false; setBluetooth(true)
                    if (ok) Notifs.toast("Bluetooth reiniciado", "Los dispositivos se conectarán automáticamente o desde el panel", "bluetooth-active-symbolic") })
    }

    // ── Modo avión: corta todas las radios (Wi-Fi, Bluetooth, celular) con rfkill; al salir vuelven ──
    // /dev/rfkill es del usuario de la sesión (uaccess): no pide contraseña. Bluetooth queda sin radio
    // y deja de buscar dispositivos; CUPS ya viene apagado de fábrica.
    property bool airplane: false
    function setAirplane(on) {
        airplane = on
        if (!on) {
            wifiOn.running = true
            Notifs.toast("Modo avión desactivado", "Activando Wi-Fi y Bluetooth", "airplane-mode-symbolic")
            return
        }
        wifiOn.running = false
        Notifs.run(["anura-wifi", "avion", "on"], ["Modo avión activado", "Wi-Fi y Bluetooth desactivados", "airplane-mode-symbolic"],
                   ["No se pudo activar el modo avión", "Wi-Fi y Bluetooth siguen activados", "dialog-warning-symbolic"], () => rfState.running = true)
    }
    // El estado sale siempre de rfkill y se vuelve a leer con cada cambio («rfkill event» duerme hasta que pasa algo).
    // Antes se leía una vez al arrancar: si la tarjeta Wi-Fi aparecía después, «Modo avión» quedaba encendido.
    Process {
        id: rfState
        running: true
        // solo las radios (phy*, hci*): los interruptores del fabricante no se bloquean (anura-wifi). Hace falta un
        // Wi-Fi apagado: el Bluetooth apagado por su cuenta no es modo avión
        // LC_ALL=C: en español rfkill dice «desbloqueado» y el modo avión salía siempre encendido
        command: ["sh", "-c", "LC_ALL=C rfkill -rn -o DEVICE,SOFT 2>/dev/null | awk '$1 ~ /^(phy|hci)/ { if ($1 ~ /^phy/) w++; if ($2 == \"unblocked\") u++ } END { print (w && !u) ? \"si\" : \"no\" }'"]
        stdout: StdioCollector { onStreamFinished: root.airplane = text.trim() === "si" }
    }
    Process {
        running: true
        id: rfWatch
        command: ["rfkill", "event"]
        onExited: rfAgain.restart()
        stdout: SplitParser { onRead: rfLater.restart() }
    }
    Timer { id: rfAgain; interval: 10000; onTriggered: rfWatch.running = true }      // si se cae, se retoma
    Timer { id: rfLater; interval: 250; onTriggered: rfState.running = true }

    // ── Micrófono sin ruido: filtro de PipeWire (WebRTC) que quita ventiladores, teclado y eco ──
    // Crea «Micrófono sin ruido» y lo deja como micrófono por defecto; apagado, vuelve el micrófono real.
    // El filtro es un servicio aparte (anura-sin-ruido.service). Antes iba dentro de PipeWire y había que reiniciarlo:
    // se cortaba todo lo que sonaba y el navegador no volvía a sonar hasta cerrarlo y abrirlo.
    property bool noiseSuppress: false
    function setNoiseSuppress(on) {
        noiseSuppress = on
        // el aviso sale cuando el micrófono limpio aparece de verdad; si no aparece, se vuelve al de siempre
        Notifs.run(["sh", "-c", 'u=anura-sin-ruido.service; [ "$1" = 1 ] || exec systemctl --user disable --now "$u"; '
            + 'systemctl --user enable --now "$u" || exit 1; '
            // con el filtro, su micrófono pasa a ser el de por defecto (WirePlumber recuerda el anterior para cuando se quita)
            + 'for i in $(seq 40); do pactl set-default-source anura-mic-limpio 2>/dev/null && exit 0; sleep 0.25; done; '
            + 'systemctl --user disable --now "$u"; exit 1', "sin-ruido", on ? "1" : "0"],
            on ? ["Micrófono sin ruido", "Reduce el ruido y el eco en llamadas y grabaciones", "audio-input-microphone-symbolic"]
               : ["Micrófono normal", "Se desactivó el filtro de ruido", "audio-input-microphone-symbolic"],
            ["No se pudo cambiar el micrófono", "No se pudo iniciar el filtro de ruido. Se restauró el micrófono anterior", "dialog-warning-symbolic"],
            ok => { if (!ok) root.noiseSuppress = !on })
    }
    Process {
        running: true
        // quien lo tenía puesto con la forma anterior pasa a la nueva desde el próximo inicio de sesión
        command: ["sh", "-c", 'f="${XDG_CONFIG_HOME:-$HOME/.config}/pipewire/pipewire.conf.d/60-anura-sin-ruido.conf"; '
            + 'if [ -f "$f" ]; then systemctl --user enable anura-sin-ruido.service && rm -f "$f"; fi; exec systemctl --user is-enabled -q anura-sin-ruido.service']
        onExited: code => root.noiseSuppress = code === 0
    }

    // ── Brillo (brightnessctl; sin backlight queda hasBacklight = false) ──
    property bool hasBacklight: false
    property real brightness: 0                                     // 0..1
    function setBrightness(v) {
        v = Math.max(0.02, Math.min(1, v)); brightness = v
        Quickshell.execDetached(["brightnessctl", "-q", "set", Math.round(v * 100) + "%"])
    }
    // brillo propio enchufado y con batería: al desenchufar baja (o vuelve al que dejaste la última vez
    // con batería) y al enchufar sube al que tenías con cargador. El cambio es gradual, sin saltos.
    readonly property bool onBattery: hasBattery && UPower.onBattery
    property real _brightAC: -1
    property real _brightBat: -1
    onOnBatteryChanged: {
        _applyHz()
        if (gameMode) {      // se desenchufa jugando: vuelven el reposo profundo y el perfil de antes; al enchufar, Rendimiento otra vez
            _latency(!onBattery)
            _askPerf = !onBattery
            if (onBattery && _beforeGame) { setPowerProfile(_beforeGame); _keep("game", "") }
            readSlow()
        }
        if (!hasBacklight || !hasBattery) return
        if (onBattery) { _brightAC = brightness; _fadeBrightness(_brightBat >= 0 ? _brightBat : Math.min(brightness, Math.max(0.3, brightness * 0.7))) }
        else { _brightBat = brightness; if (_brightAC >= 0) _fadeBrightness(_brightAC) }
    }
    // Pantalla interna de alta frecuencia (portátiles de 120/144/165 Hz): 60 Hz con batería y la más
    // alta con cargador, siempre en la resolución nativa. Con 60 Hz de fábrica no se toca nada.
    // Una regla propia de la pantalla interna manda sobre la general de Prefs.apply().
    // Perfiles de monitores (anura-monitores): al conectar o desconectar una pantalla se aplica la
    // disposición guardada para esa combinación; al recargar Hyprland (nwg-displays lo hace al guardar)
    // se recuerda la disposición que quedó. Se espera un poco: los eventos llegan en ráfaga.
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "monitoraddedv2" || ev.name === "monitorremoved") { monSave.stop(); monApply.restart() }
            else if (ev.name === "configreloaded") monSave.restart()
        }
    }
    Timer { id: monApply; interval: 1500; running: true; onTriggered: if (monApplyProc.running) monApply.restart(); else monApplyProc.running = true }      // también al iniciar
    // el perfil guarda los Hz de cuando se hizo: con batería hay que volver a bajarlos
    Process { id: monApplyProc; command: ["anura-monitores", "aplicar"]; onExited: root._applyHz() }
    Timer { id: monSave; interval: 1500; onTriggered: Quickshell.execDetached(["anura-monitores", "guardar"]) }
    function _applyHz() { if (hasBattery) { Hyprland.refreshMonitors(); hzLater.restart() } }
    function hzMode(modes, battery) {
        const ms = (modes || []).map(s => String(s).match(/^(\d+x\d+)@([\d.]+)Hz$/)).filter(x => x)
        if (!ms.length) return ""
        // la resolución elegida en Personalizar › Pantalla; si no, la primera, que es la nativa (EDID)
        const want = Prefs.panelMode.split("@"), res = ms.some(x => x[1] === want[0]) ? want[0] : ms[0][1]
        const rates = ms.filter(x => x[1] === res).map(x => parseFloat(x[2]))
        const max = Math.max(...rates)
        if (max < 75) return ""
        const pick = res === want[0] ? rates.find(x => Math.abs(x - parseFloat(want[1])) < 0.6) : undefined
        const r = battery ? rates.reduce((a, b) => Math.abs(b - 60) < Math.abs(a - 60) ? b : a) : (pick ?? max)
        return res + "@" + r.toFixed(2)
    }
    FileView { id: monConf; path: Quickshell.env("HOME") + "/.config/hypr/monitors.conf"; blockLoading: true; printErrors: false }
    Timer {
        id: hzLater; interval: 400
        onTriggered: {
            if (!root.hasBattery) return
            monConf.reload()
            for (const m of Hyprland.monitors.values) {
                const o = m.lastIpcObject
                if (!o || !/^eDP/.test(o.name || "")) continue
                const mode = root.hzMode(o.availableModes, root.onBattery)
                // con una disposición guardada («Ordenar monitores») la escala es la de ese monitor: antes, al enchufar
                // el cargador, volvía a la general
                const scale = /^monitor=/m.test(monConf.text() || "") ? (o.scale || 1) : Prefs.validScale(Prefs.scale)
                if (mode === "" || (Math.abs(parseFloat(mode.split("@")[1]) - (o.refreshRate || 0)) < 0.5
                                    && mode.split("@")[0] === o.width + "x" + o.height
                                    && Math.abs((o.scale || 1) - scale) < 0.01)) continue
                const src = Hyprland.monitors.values.find(x => String(x.id) === String(o.mirrorOf) && x.id !== o.id)      // girada o en espejo: sigue así
                Quickshell.execDetached(["hyprctl", "dispatch", "function() hl.monitor({ output = '" + o.name + "', mode = '" + mode
                    + "', position = '" + (o.x || 0) + "x" + (o.y || 0) + "', scale = " + scale
                    + (o.transform ? ", transform = " + o.transform : "") + (src ? ", mirror = '" + src.name + "'" : "") + " }) end"])
            }
        }
    }
    function _fadeBrightness(to) {
        to = Math.max(0.05, Math.min(1, to))
        brightness = to
        Quickshell.execDetached(["sh", "-c", 'from=$(brightnessctl -m | cut -d, -f4 | tr -d %); to=$1; for i in 1 2 3 4 5 6 7 8; do brightnessctl -q set $(( from + (to - from) * i / 8 ))%; sleep 0.05; done', "brillo", String(Math.round(to * 100))])
    }
    Process {
        running: true
        command: ["sh", "-c", "ls /sys/class/backlight 2>/dev/null | grep -q . && brightnessctl -m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                if (f.length >= 4) { root.hasBacklight = true; root.brightness = parseInt(f[3]) / 100 }
            }
        }
    }

    // ── Luz nocturna (hyprsunset) y Modo juego (sin animaciones ni blur) ──
    property bool nightLight: false
    function setNightLight(on) {
        nightLight = on
        Quickshell.execDetached(["sh", "-c", on ? "pgrep -x hyprsunset >/dev/null || exec hyprsunset -t " + Prefs.nightTemp : "pkill -x hyprsunset"])
    }
    // la calidez se ve mientras se arrastra
    property int _temp: Prefs.nightTemp
    on_TempChanged: if (nightLight) tempSend.restart()
    Timer { id: tempSend; interval: 90; onTriggered: Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(Prefs.nightTemp)]) }
    // ── Grabación de pantalla ──
    // Comprime la gráfica (gpu-screen-recorder): el juego no pierde cuadros. Si la gráfica no puede, sigue
    // wf-recorder, que comprime con el procesador. Con el sonido del equipo, sin el micrófono.
    // Vive aquí y no en el centro de control: ese panel se libera al cerrarse y perdía el estado
    // (la grabación seguía y no había cómo detenerla).
    property bool recording: rec.running || rec.again
    property double recStart: 0
    property string recFile: ""
    property string _recOn: ""        // la pantalla donde estás: con dos, sin decirle cuál, wf-recorder lo pregunta y no graba
    property bool _recCpu: false      // la gráfica no pudo: comprime el procesador
    property bool _recStop: false     // la detuvo la persona
    function toggleRecord() {
        if (recording) { _recStop = true; rec.again = false; if (rec.running) rec.signal(2); return }     // SIGINT: cierra bien el video
        recStart = Date.now(); _recOn = Hyprland.focusedMonitor?.name ?? ""; _recCpu = false; _recStop = false
        rec.running = true
    }
    Process {
        id: rec
        property bool again: false
        command: ["sh", "-c", 'd=$(xdg-user-dir VIDEOS 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Vídeos"; d="$d/Grabaciones"; mkdir -p "$d"; f="$d/Grabación $(date "+%Y-%m-%d a las %H.%M.%S").mp4"; '
            + 'if [ "$2" != cpu ]; then command -v gpu-screen-recorder >/dev/null || exit 8; echo "$f"; '
            + 'exec gpu-screen-recorder -w "${1:-screen}" -f 60 -a default_output -c mp4 -k auto -q very_high -cursor yes -o "$f" >/dev/null 2>&1; fi; '
            + 'command -v wf-recorder >/dev/null || { echo falta; exit 9; }; echo "$f"; s=$(pactl get-default-sink 2>/dev/null); '
            + 'exec wf-recorder ${1:+-o "$1"} ${s:+--audio="$s.monitor"} -f "$f" >/dev/null 2>&1', "grabar", root._recOn, root._recCpu ? "cpu" : ""]
        stdout: SplitParser { onRead: l => { if (l !== "falta") root.recFile = l } }
        onExited: code => {
            // la gráfica no pudo empezar: se graba con el procesador, sin que haya que volver a pedirlo
            if (code !== 0 && !root._recCpu && !root._recStop && Date.now() - root.recStart < 8000) {
                if (root.recFile) Quickshell.execDetached(["rm", "-f", root.recFile])
                root.recFile = ""; root._recCpu = true; again = true
                Qt.callLater(() => { if (rec.again) { rec.again = false; root.recStart = Date.now(); rec.running = true } })
                return
            }
            if (code === 9) { Notifs.toast("Falta wf-recorder", "Se requiere para grabar la pantalla", "dialog-warning-symbolic"); return }
            const f = root.recFile
            if (!f) return
            root.recFile = ""
            // 0 = detenida a propósito; otro código, el grabador se cayó o no pudo empezar
            if (code !== 0) { Notifs.toast("La grabación se detuvo", "No se pudo grabar la pantalla. Comprueba el espacio en disco e inténtalo de nuevo", "dialog-warning-symbolic"); return }
            const secs = Math.round((Date.now() - root.recStart) / 1000)
            Notifs.toast("Grabación guardada", "Vídeos › Grabaciones · " + Math.floor(secs / 60) + ":" + String(secs % 60).padStart(2, "0"), "media-record-symbolic",
                { tap: () => Quickshell.execDetached(["xdg-open", f]),
                  actions: [{ t: "Ver", a: () => Quickshell.execDetached(["xdg-open", f]) },
                            { t: "Mostrar en su carpeta", a: () => Paths.reveal(f) }] })
        }
    }

    // ── Repetición instantánea: gpu-screen-recorder guarda en la RAM los últimos 30 s de pantalla y
    // sonido (codifica la gráfica, casi sin costo) y Alt+F10 los escribe en Vídeos › Clips ──
    property bool replayActive: replay.running
    property double _replayStart: 0
    property string _replayErr: ""
    readonly property string _clipsDir: 'd=$(xdg-user-dir VIDEOS 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Vídeos"; d="$d/Clips"; mkdir -p "$d"'
    function _replaySync() {
        if (Prefs.replay && !replay.running) { _replayErr = ""; _replayStart = Date.now(); replay.running = true }
        else if (!Prefs.replay && replay.running) replay.signal(2)    // SIGINT: se detiene sin guardar
    }
    Connections { target: Prefs; function onReplayChanged() { root._replaySync() } }

    // ── Tu celular (KDE Connect) ── nada corre si no está activado; la batería se consulta solo al abrir
    // el Centro de Control (refreshPhones), sin timers de fondo
    property var phones: []                       // [{id, nombre, bateria, cargando}]
    function _phoneSync() { Quickshell.execDetached(["anura-celular", Prefs.phone ? "encender" : "apagar"]); if (!Prefs.phone) phones = [] }
    function refreshPhones() { if (Prefs.phone && !phoneProc.running) phoneProc.running = true }
    Connections { target: Prefs; function onPhoneChanged() { root._phoneSync() } }
    Process {
        id: phoneProc
        command: ["anura-celular", "estado"]
        stdout: StdioCollector { onStreamFinished: { try { root.phones = JSON.parse(text) } catch (e) { root.phones = [] } } }
    }
    Timer { id: replayRetry; interval: 5000; onTriggered: root._replaySync() }
    Process {
        id: replay
        command: ["sh", "-c", root._clipsDir + '; command -v gpu-screen-recorder >/dev/null || { echo "falta gpu-screen-recorder" >&2; exit 9; }; '
            + 'exec gpu-screen-recorder -w screen -f 60 -a default_output -c mp4 -k auto -q very_high -r 30 -replay-storage ram -fallback-cpu-encoding yes -cursor yes -o "$d"']
        stderr: SplitParser { onRead: l => { if (/error|falta/i.test(l)) root._replayErr = l.replace(/^gsr error:\s*/, "") } }
        onExited: code => {
            if (!Prefs.replay) return
            // se cayó enseguida: la gráfica o el sistema no lo permiten; se apaga y se dice por qué
            if (Date.now() - root._replayStart < 8000) {
                Prefs.set("replay", false)
                const why = code === 9 ? "Se requiere gpu-screen-recorder. Instálalo desde la Tienda"
                          : /llvmpipe|opengl/i.test(root._replayErr) ? "Requiere una gráfica con controlador. No está disponible en máquinas virtuales"
                          : (root._replayErr || "La gráfica no permite grabar en segundo plano")
                Notifs.toast("Repetición no disponible", why, "dialog-warning-symbolic")
            } else replayRetry.restart()    // se cayó después de un rato: se vuelve a encender
        }
    }
    function saveReplay() {
        if (!replay.running) {
            Notifs.toast("Repetición desactivada", "Actívala para guardar los últimos 30 s con Alt+F10", "media-record-symbolic",
                { actions: [{ t: "Activar", a: () => Prefs.set("replay", true) }] })
            return
        }
        if (replaySave.running) return
        replaySave.command = ["sh", "-c", root._clipsDir + '; m=$(mktemp); kill -USR1 "$1" || exit 1; '
            // espera el archivo nuevo y a que deje de crecer
            + 'for i in $(seq 40); do sleep 0.25; f=$(find "$d" -maxdepth 1 -name "*.mp4" -newer "$m" | head -1); '
            + '[ -n "$f" ] && { a=-1; while b=$(stat -c %s "$f"); [ "$a" != "$b" ]; do a=$b; sleep 0.3; done; rm -f "$m"; echo "$f"; exit 0; }; done; rm -f "$m"; exit 1',
            "clip", String(replay.processId)]
        replaySave.running = true
    }
    Process {
        id: replaySave
        property string file: ""
        stdout: SplitParser { onRead: l => replaySave.file = l }
        onExited: code => {
            const f = replaySave.file
            replaySave.file = ""
            if (code !== 0 || !f) { Notifs.toast("No se pudo guardar el clip", "Inténtalo de nuevo en unos segundos", "dialog-warning-symbolic"); return }
            Notifs.toast("Clip guardado", "Vídeos › Clips · últimos 30 s", "media-record-symbolic",
                { tap: () => Overlays.app("clips", f),
                  actions: [{ t: "Ver y recortar", a: () => Overlays.app("clips", f) },
                            { t: "Mostrar en su carpeta", a: () => Paths.reveal(f) }] })
        }
    }

    property bool gameMode: false
    // una ventana a pantalla completa tapa la barra y el dock: lo que se mueve ahí se detiene
    readonly property bool covered: Hyprland.focusedWorkspace?.hasFullscreen ?? false
    // si el shell se reinició con Modo Juego puesto, Hyprland quedaba sin animaciones, con el mouse
    // sin aceleración y PipeWire en baja latencia: se devuelve todo (desenfoque, sombras y mouse, en Prefs.apply)
    Component.onCompleted: {
        if (Prefs.phone) _phoneSync()
        hzLater.restart()   // arrancar con batería también baja a 60 Hz
        _replaySync()
        _resumeSync()
        readSlow()
        Quickshell.execDetached(["hyprctl", "dispatch", "function() hl.config({ misc = { focus_on_activate = true } }) end"])
        Quickshell.execDetached(["pw-metadata", "-n", "settings", "0", "clock.force-quantum", "0"])
        _latency(false)
        _playing(false)
        Quickshell.execDetached(["systemctl", "--no-ask-password", "stop", "anura-x3d.service"])
    }
    // Modo Juego con cargador (o equipo de escritorio): el procesador no baja a reposo profundo
    // (anura-latencia.service mantiene /dev/cpu_dma_latency en 0; polkit deja arrancarlo sin contraseña)
    function _latency(on) {
        Quickshell.execDetached(["systemctl", "--no-ask-password", on ? "start" : "stop", "anura-latencia.service"])
    }
    // reanuda las sincronizaciones que pausó el Modo Juego (también si el shell se cayó a mitad de un juego)
    function _resumeSync() {
        Quickshell.execDetached(["sh", "-c", 'f="$XDG_RUNTIME_DIR/anura-sync-pausadas"; [ -f "$f" ] || exit 0; while read -r u; do case "$u" in proc:*) pkill -CONT -x "${u#proc:}";; *) systemctl --user start "$u";; esac; done < "$f"; rm -f "$f"'])
    }
    function gameConfig() {
        if (gameMode) Quickshell.execDetached(["hyprctl", "dispatch", "function() hl.config({ animations = { enabled = false }, "
            + "decoration = { blur = { enabled = false }, shadow = { enabled = false } }, input = { accel_profile = 'flat' }, misc = { focus_on_activate = false } }) " + Prefs.touchpadLua + " end"])
    }
    // Modo Juego: todo lo que se pueda soltar mientras se juega, y de vuelta como estaba al salir
    // diagnóstico para pedir ayuda: sin tu usuario, el nombre del equipo, direcciones IP ni MAC
    function copyDiagnostics() {
        Notifs.run(["sh", "-c", '{ grep -m1 PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d \'"\'; echo "Kernel $(uname -r)"; echo; '
            + 'ribbit doctor --tsv 2>/dev/null | awk -F"\\t" \'{ e = $1 == "ok" ? "[ok]  " : $1 == "warn" && $3 ~ /^no aplica/ ? "[n/a] " : $1 == "warn" ? "[aviso]" : "[error]"; print e " " $2 ": " $3 }\'; } '
            + '| sed -E -e "s/\\b$(id -un)\\b/usuario/g" -e "s/\\b$(cat /etc/hostname 2>/dev/null || echo zzzz)\\b/equipo/g" '
            + '-e "s/([0-9]{1,3}\\.){3}[0-9]{1,3}/x.x.x.x/g" -e "s/([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}/xx:xx:xx:xx:xx:xx/g" | { t=$(cat); [ -n "$t" ] && printf "%s\\n" "$t" | wl-copy; }'],
            ["Diagnóstico copiado", "No incluye tu usuario, el nombre del equipo ni direcciones · pégalo al solicitar ayuda", "edit-copy-symbolic"],
            ["No se pudo copiar el diagnóstico", "Inténtalo de nuevo"])
    }
    // la descarga de actualizaciones en segundo plano (anura-descargas) espera mientras exista: subía el ping
    function _playing(on) { Quickshell.execDetached(["sh", "-c", '[ "$1" = si ] && : > "$XDG_RUNTIME_DIR/anura-jugando" || rm -f "$XDG_RUNTIME_DIR/anura-jugando"', "sh", on ? "si" : "no"]) }
    function setGameMode(on) {
        if (on === gameMode) return
        if (on) Notifs.cue("complete")     // antes de entrar: en Modo Juego no suena nada del sistema
        gameMode = on
        _playing(on)
        if (on) {
            // sin animaciones, desenfoque ni sombras; ninguna app de fondo pasa al frente sola; mouse 1:1 (sin aceleración) para apuntar en shooters
            gameConfig()
            // Ribbit suelta su modelo: varios GB de RAM o VRAM para el juego
            Ribbit.unload()
            // sincronizaciones pesadas en pausa (solo las que estaban corriendo; se anotan para reanudarlas)
            Quickshell.execDetached(["sh", "-c", 'f="$XDG_RUNTIME_DIR/anura-sync-pausadas"; : > "$f"; for u in syncthing.service rclone.service nextcloud.service insync.service; do systemctl --user is-active -q "$u" && systemctl --user stop "$u" && echo "$u" >> "$f"; done; for p in nextcloud megasync dropbox; do pkill -STOP -x "$p" && echo "proc:$p" >> "$f"; done; true'])
            // procesador en perfil Rendimiento (EPP «performance»): sube de frecuencia sin titubear.
            // Solo enchufado: con batería se respeta el perfil elegido
            _askPerf = !onBattery; readSlow()
            // audio de baja latencia: PipeWire trabaja en bloques de 256 muestras (≈5,3 ms a 48 kHz). Con 128, cada app que
            // suena despertaba al procesador 375 veces por segundo y con música se perdían cuadros
            Quickshell.execDetached(["pw-metadata", "-n", "settings", "0", "clock.force-quantum", "256"])
            if (!onBattery) _latency(true)
            // Ryzen X3D de dos CCD: los juegos van al CCD con la caché 3D (el servicio no hace nada en otros)
            Quickshell.execDetached(["systemctl", "--no-ask-password", "start", "anura-x3d.service"])
            if (Prefs.gameOtherHz) otherHz.go("jugar")
            // los avisos emergentes callan mientras dure (Notifs mira gameMode; los urgentes sí pasan)
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "function() hl.config({ misc = { focus_on_activate = true } }) end"])
            Prefs.apply()        // desenfoque, sombras y mouse según las preferencias (Modo Ligero incluido)
            Quickshell.execDetached(["pw-metadata", "-n", "settings", "0", "clock.force-quantum", "0"])   // PipeWire decide otra vez
            _askPerf = false
            if (_beforeGame) { setPowerProfile(_beforeGame); _keep("game", "") }
            _latency(false)
            Quickshell.execDetached(["systemctl", "--no-ask-password", "stop", "anura-x3d.service"])
            _resumeSync()
            otherHz.go("soltar")
        }
    }
    // los monitores donde no está el juego, a 60 Hz mientras dura; de a uno y en orden, para que no se crucen.
    // «soltar» al arrancar arregla el caso de un shell que se cayó en plena partida
    Process {
        id: otherHz
        property string next: ""
        function go(what) { next = what; if (!running) launch() }
        function launch() {
            if (!next) return
            command = next === "soltar" ? ["sh", "-c", '[ ! -e "$XDG_RUNTIME_DIR/anura-monitores-jugando" ] || exec anura-monitores soltar'] : ["anura-monitores", next]
            next = ""; running = true
        }
        onExited: Qt.callLater(launch)
        Component.onCompleted: go("soltar")
    }
    // solo «idle»: con «sleep» también se negaba el Suspender del menú, sin decir nada
    // mientras se juega, la pantalla no se apaga ni el equipo se suspende aunque solo se use el mando
    Process {
        running: root.gameMode
        // termina junto con el shell aunque este se caiga: si no, el equipo no volvía a suspenderse
        command: ["sh", "-c", "exec systemd-inhibit --what=idle --who=AnuraOS --why='Modo Juego' tail --pid=$PPID -f /dev/null"]
    }
    // una descarga, copia o conversión larga no se corta porque el equipo se suspenda solo
    property bool converting: false     // las escriben Convert y FromWindows: leerlos desde aquí los cargaba al arrancar
    property bool importing: false
    Process {
        running: !root.gameMode && (StoreTask.active || root.converting || root.importing || root.recording)
        command: ["sh", "-c", "exec systemd-inhibit --what=idle --who=AnuraOS --why='Tarea en curso' tail --pid=$PPID -f /dev/null"]
    }
    Process {
        running: true
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: code => root.nightLight = code === 0
    }

    // ── Tiempo encendido, CPU y RAM (para el dashboard) ──
    property int uptimeMin: 0
    // memoria en kB tal como la da el kernel; lo demás sale de aquí
    property real _memKb: 0
    property real _libreKb: 0
    readonly property real ramTotalGb: _memKb / 1048576
    readonly property real ramUsedGb: Math.max(0, _memKb - _libreKb) / 1048576
    readonly property real ram: _memKb > 0 ? Math.max(0, _memKb - _libreKb) / _memKb : 0
    property real cpu: 0          // fracción ocupada del procesador
    property var _cpuPrev: null
    // solo se mide CPU/RAM mientras alguien lo muestra
    property bool summary: false     // Personalizar › Resumen a la vista
    readonly property bool sampling: summary || Overlays.active === "dashboard" || Overlays.active === "gamepanel" || Desk.has("perf") || Prefs.barPerf
    onSamplingChanged: if (sampling) { upFile.reload(); statFile.reload(); memFile.reload(); if (!extra.running) extra.running = true }
    Timer {
        interval: 60000; repeat: true; triggeredOnStart: true
        running: true
        onTriggered: upFile.reload()
    }
    Timer {
        interval: Overlays.active === "dashboard" || Overlays.active === "gamepanel" || Desk.has("perf") ? 2000 : 4000     // solo la barra a la vista: basta con la mitad
        repeat: true; triggeredOnStart: true
        running: root.sampling
        onTriggered: { root._tick++; statFile.reload(); memFile.reload(); if (!extra.running) extra.running = true }
    }
    FileView {
        id: upFile; path: "/proc/uptime"
        onLoaded: root.uptimeMin = Math.floor(parseFloat(text()) / 60)
    }
    FileView {
        id: statFile; path: "/proc/stat"
        onLoaded: {
            // campos de «cpu»: user nice system idle iowait irq softirq steal
            const [us, ni, sy, re, es, irq, sirq, robo] = text().slice(3, text().indexOf("\n")).trim().split(" ").filter(Boolean).map(Number)
            const ocupado = us + ni + sy + irq + sirq + (robo || 0), libre = re + es
            const antes = root._cpuPrev
            root._cpuPrev = { ocupado: ocupado, libre: libre }
            if (!antes) return
            const hecho = ocupado - antes.ocupado, tiempo = hecho + libre - antes.libre
            if (tiempo <= 0) return
            root.cpu = Math.max(0, Math.min(1, hecho / tiempo))
            const h = root.cpuHistory.length >= 40 ? root.cpuHistory.slice(1) : root.cpuHistory.slice()
            h.push(root.cpu); root.cpuHistory = h
        }
    }
    FileView {
        id: memFile; path: "/proc/meminfo"
        onLoaded: {
            const t = text(), valor = clave => Number((new RegExp("^" + clave + ":\\s*(\\d+)", "m").exec(t) || [0, 0])[1])
            const totalKb = valor("MemTotal"), usadoKb = totalKb - valor("MemAvailable")
            if (totalKb <= 0) return
            root._libreKb = totalKb - usadoKb
            root._memKb = totalKb
            const h = root.ramHistory.length >= 40 ? root.ramHistory.slice(1) : root.ramHistory.slice()
            h.push(root.ram); root.ramHistory = h
        }
    }
    // ── Frame 10B: temperaturas, GPU, disco, historial y perfil de energía ──
    property var cpuHistory: []
    property var gpuHistory: []
    property var ramHistory: []
    // presión del sistema (PSI, % del tiempo en que algo esperó por CPU, memoria o disco en los últimos 10 s):
    // dice si el equipo «no da abasto» mejor que el porcentaje de uso
    property real psiCpu: 0
    property real psiMem: 0
    property real psiIo: 0
    property int cpuTemp: 0
    property real gpu: 0
    property int gpuTemp: 0
    property bool hasGpu: false
    property real diskUsedGb: 0
    property real diskTotalGb: 0
    property string powerProfile: ""          // power-saver | balanced | performance ("" sin powerprofilesctl)
    // aviso de calor: si la CPU o la GPU pasan de 92 °C durante más de 30 s seguidos (aunque nadie muestre la temperatura); se repite como mucho cada 10 minutos
    property double _hotSince: 0
    property double _hotWarned: 0
    function checkHot(t) {
        if (t < 92) { root._hotSince = 0; return }
        if (!root._hotSince) root._hotSince = Date.now()
        if (Date.now() - root._hotSince >= 40000 && Date.now() - root._hotWarned > 600000) {
            root._hotWarned = Date.now()
            Notifs.toast("Temperatura del equipo elevada", t + " °C durante más de 30 s. Comprueba que las rejillas de ventilación estén despejadas y limpias", "temperature-symbolic", { urgent: true })
        }
    }
    Process {
        id: heat
        command: ["sh", "-c", "t=0; for z in /sys/class/hwmon/hwmon*; do read -r n 2>/dev/null < $z/name || continue; case $n in coretemp|k10temp|zenpower|cpu_thermal|amdgpu|nouveau) v=0; read -r v 2>/dev/null < $z/temp1_input; [ \"$v\" -gt \"$t\" ] && t=$v;; esac; done; echo $((t / 1000))"]
        stdout: StdioCollector {
            onStreamFinished: root.checkHot(parseInt(text) || 0)
        }
    }
    Timer { interval: 15000; repeat: true; running: !root.sampling; onTriggered: heat.running = true }
    // Cada 2 s mientras haya algo que lo muestre: solo lecturas con «read» (sin procesos) y nvidia-smi solo si la NVIDIA ya está despierta
    // (preguntarle la despierta y anula el ahorro RTD3 del portátil).
    // nvidia-smi cada 2 s solo con la gráfica a la vista o jugando; si no, cada 30 s: preguntarle seguido no la deja dormir
    property int _tick: 0
    readonly property bool _askGpu: Overlays.active === "dashboard" || Overlays.active === "gamepanel" || Desk.has("perf") || gameMode || _tick % 15 === 0
    Process {
        id: extra
        command: ["sh", "-c", `
t=0; for z in /sys/class/hwmon/hwmon*; do read -r n 2>/dev/null < $z/name || continue; case $n in coretemp|k10temp|zenpower|cpu_thermal) read -r t 2>/dev/null < $z/temp1_input; break;; esac; done
[ "$t" = 0 ] && { read -r t 2>/dev/null < /sys/class/thermal/thermal_zone0/temp || t=0; }
g=""; gt=0
for c in /sys/class/drm/card*/device; do [ -r $c/gpu_busy_percent ] || continue; read -r x < $c/gpu_busy_percent; [ -z "$g" ] || [ "$x" -gt "$g" ] || continue; g=$x; for h in $c/hwmon/hwmon*/temp1_input; do read -r gt 2>/dev/null < $h; break; done; done
# con dos gráficas manda la NVIDIA mientras esté despierta: jugando se mostraba el uso de la integrada
if [ -d /proc/driver/nvidia ]; then
  nv=""; for v in /sys/bus/pci/devices/*; do read -r x 2>/dev/null < $v/vendor; [ "$x" = 0x10de ] || continue; read -r x < $v/class; case $x in 0x03*) read -r nv 2>/dev/null < $v/power/runtime_status || nv=active; break;; esac; done
  if [ "$nv" = suspended ]; then g=\${g:-0}
  elif [ -n "$nv" ] && [ "$1" = 0 ]; then g=-
  elif [ -n "$nv" ]; then set -- $(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null | tr -d ,); g=$1; gt=$(( \${2:-0} * 1000 )); fi
fi
ps=""; for r in cpu memory io; do v=0; read -r l 2>/dev/null < /proc/pressure/$r && { v=\${l#*avg10=}; v=\${v%% *}; }; ps="$ps $v"; done
echo "$t|$g|$gt|$ps"`, "extra", root._askGpu ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("|")
                root.cpuTemp = Math.round((parseInt(f[0]) || 0) / 1000)
                root.hasGpu = f[1] !== ""
                if (f[1] !== "-") {      // «-»: no se le preguntó a la NVIDIA, vale lo último
                    root.gpu = (parseInt(f[1]) || 0) / 100
                    root.gpuTemp = Math.round((parseInt(f[2]) || 0) / 1000)
                }
                root.gpuHistory = root.gpuHistory.concat([root.gpu]).slice(-40)
                const ps = (f[3] || "").trim().split(" ").map(Number)
                root.psiCpu = ps[0] || 0; root.psiMem = ps[1] || 0; root.psiIo = ps[2] || 0
                root.checkHot(Math.max(root.cpuTemp, root.gpuTemp))
            }
        }
    }
    // disco y perfil de energía cambian poco y necesitan lanzar programas: cada 30 s y al abrir un panel que los muestra
    function readSlow() { if (!slow.running) slow.running = true }
    Timer { interval: 30000; repeat: true; triggeredOnStart: true; running: root.sampling; onTriggered: root.readSlow() }
    Connections {
        target: Overlays
        function onActiveChanged() { if (Overlays.active === "dashboard" || Overlays.active === "control") root.readSlow() }
    }
    Process {
        id: slow
        command: ["sh", "-c", 'df -B1 --output=used,size / | tail -1; p=$(busctl --system get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile 2>/dev/null); echo "$p"; powerprofilesctl list 2>/dev/null | sed -n "s/^[* ] *\\([a-z-]*\\):$/\\1/p" | tr "\\n" " "']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n"), d = l[0].trim().split(/\s+/).map(Number)
                root.diskUsedGb = (d[0] || 0) / 1e9; root.diskTotalGb = (d[1] || 0) / 1e9
                root.powerProfile = (l[1] || "").replace(/^s |"/g, "").trim()   // busctl: «s "balanced"»
                root.powerProfiles = (l[2] || "").trim().split(/\s+/).filter(x => x)
                root._profileRead()
            }
        }
    }
    // ── Perfil de energía automático ──
    // Batería bajo 15 % y sin cargador: pasa sola a Ahorro; al enchufar vuelve al perfil de antes. En Modo Juego
    // con cargador, Rendimiento. El de antes se anota en disco: el sistema recuerda el perfil al apagar, y si el
    // equipo se apagaba con poca batería quedaba en ahorro para siempre. Siempre se decide con el perfil recién
    // leído (readSlow): el conocido puede ser viejo, o ninguno si nada lo muestra.
    property string _beforeSaver: ""
    property string _beforeGame: ""
    property bool _askPerf: false
    property bool _askSaver: false
    FileView { id: kept; path: Quickshell.env("HOME") + "/.local/state/anura/perfil-anterior.json"; blockLoading: true; printErrors: false }
    function _keep(k, v) {
        if (k === "game") _beforeGame = v; else _beforeSaver = v
        kept.setText(JSON.stringify({ saver: _beforeSaver, game: _beforeGame }))
    }
    property bool _keptRead: false
    // (manda el cargador, no el estado «cargando»: ese puede tardar o no llegar nunca y el ahorro se quedaba puesto)
    readonly property bool _lowBat: hasBattery && battery > 0 && battery <= 0.15 && UPower.onBattery
    on_LowBatChanged: { _askSaver = _lowBat; readSlow() }
    Connections { target: UPower; function onOnBatteryChanged() { root.readSlow() } }
    function _profileRead() {
        if (!powerProfile) return
        if (!_keptRead) {
            _keptRead = true
            try { const j = JSON.parse(kept.text()); _beforeSaver = j.saver || ""; _beforeGame = j.game || "" } catch (e) { /* sin perfil guardado no hay nada que devolver */ }
        }
        if (_beforeGame && !gameMode) {            // el escritorio se cayó en pleno juego
            const g = _beforeGame
            _keep("game", "")
            if (powerProfile === "performance") setPowerProfile(g)
        }
        if (_askPerf && gameMode) {
            _askPerf = false
            if (powerProfile !== "performance") { _keep("game", powerProfile); setPowerProfile("performance") }
        }
        if (_askSaver && _lowBat) {
            _askSaver = false
            if (powerProfile !== "power-saver") {
                _keep("saver", powerProfile); setPowerProfile("power-saver")
                Avisos.chip("Ahorro de energía activado", "battery-caution-symbolic", true)     // el aviso de batería baja ya salió al 20 %
            }
        } else if (_beforeSaver && !UPower.onBattery) {
            const b = _beforeSaver
            _keep("saver", "")
            if (powerProfile === "power-saver") setPowerProfile(b)      // si elegiste otro a mano, se respeta
        }
    }
    // los que admite este equipo: sin un controlador del fabricante ni del procesador (equipos de
    // escritorio, Intel viejos, máquinas virtuales) solo hay Equilibrado y Ahorro, y Rendimiento fallaba callado
    property var powerProfiles: []
    function canProfile(p) { return !powerProfiles.length || powerProfiles.includes(p) }
    function setPowerProfile(p) {
        if (!canProfile(p)) {
            if (!gameMode) Notifs.toast("Rendimiento no está disponible", "Este equipo solo admite los perfiles Equilibrado y Ahorro de energía", "power-profile-balanced-symbolic")
            readSlow()
            return
        }
        powerProfile = p
        _profileWant = p
        if (!profileProc.running) profileProc.go()
    }
    // de a uno, para que dos cambios seguidos no se crucen; al final se lee el que quedó, por si el equipo no admite el pedido
    property string _profileWant: ""
    Process {
        id: profileProc
        function go() { command = ["powerprofilesctl", "set", root._profileWant]; root._profileWant = ""; running = true }
        onExited: if (root._profileWant) Qt.callLater(go); else root.readSlow()
    }

    function uptimeText() {
        const h = Math.floor(uptimeMin / 60), m = uptimeMin % 60
        return h > 0 ? h + "h " + m + "m" : m + "m"
    }
}
