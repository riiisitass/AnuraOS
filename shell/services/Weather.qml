pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clima actual (wttr.in, ubicación por red). Se pide como mucho cada 30 min
// y solo cuando alguien lo muestra (refresh()). Sin red: temp vacía.
Singleton {
    id: root
    property string temp: ""
    property string desc: ""
    property string place: ""
    property string range: ""
    property string icon: "weather-overcast-symbolic"
    property real fetched: 0

    function refresh() {
        if (Date.now() - fetched < 30 * 60 * 1000 && temp !== "") return
        if (!proc.running) proc.running = true
    }
    Timer { interval: 30 * 60 * 1000; repeat: true; running: root.temp !== ""; onTriggered: { root.fetched = 0; root.refresh() } }

    Process {
        id: proc
        command: ["curl", "-sf", "--max-time", "6", "https://wttr.in/?format=j1&lang=es"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const c = j.current_condition[0], d = j.weather[0], a = j.nearest_area?.[0]
                    root.temp = c.temp_C + "°"
                    root.desc = (c.lang_es && c.lang_es[0].value) || c.weatherDesc[0].value
                    root.place = a ? a.areaName[0].value : ""
                    root.range = "Máx " + d.maxtempC + "° · Mín " + d.mintempC + "°"
                    const code = parseInt(c.weatherCode)
                    root.icon = code === 113 ? "weather-clear-symbolic"
                              : code === 116 ? "weather-few-clouds-symbolic"
                              : (code >= 200 && code < 300) || code >= 386 ? "weather-storm-symbolic"
                              : [176, 263, 266, 293, 296, 299, 302, 305, 308, 353, 356, 359].includes(code) ? "weather-showers-symbolic"
                              : (code >= 320 && code < 380) || code === 179 ? "weather-snow-symbolic"
                              : "weather-overcast-symbolic"
                    root.fetched = Date.now()
                } catch (e) { root.temp = "" }
            }
        }
    }
}
