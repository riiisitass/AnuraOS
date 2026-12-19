pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Fondo de pantalla: lista de imágenes (assets del shell + ~/Imágenes/Fondos),
// el elegido, y el acento (fijo o tomado del fondo). Se guarda en
// ~/.local/state/ranitax-v2/wallpaper.json.
Singleton {
    id: root

    property var list: []                   // [{ path, name }]
    property string current: ""             // ruta absoluta
    property bool accentFromWallpaper: false
    property color accent: Theme.accents[0]

    readonly property string assetsDir: Quickshell.shellDir + "/../assets/wallpapers"
    readonly property string fallback: assetsDir + "/" + (Theme.isDark ? "ondas-noche.jpg" : "ondas-dia.jpg")
    readonly property string source: Quickshell.env("RANITAX_WALLPAPER") || current || fallback

    // acento sugerido por fondo (por nombre); el resto usa el morado
    readonly property var tones: ({ "ondas-noche": "#8B5CF6", "ondas-dia": "#3B82F6", "horizonte-noche": "#3B82F6", "horizonte-dia": "#9CA3AF" })
    function baseName(p) { return p.replace(/^.*\//, "").replace(/\.[^.]+$/, "") }
    // «horizonte-dia» → «Horizonte día» (los nombres de archivo van sin tildes)
    function prettyName(p) { const b = baseName(p).replace(/[-_]+/g, " ").replace(/\bdia\b/g, "día"); return b.charAt(0).toUpperCase() + b.slice(1) }

    // hyprlock lee este enlace como fondo (hypr/hyprlock.conf)
    function link() {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p ~/.local/state/ranitax-v2 && ln -sf "$1" ~/.local/state/ranitax-v2/fondo', "sh", source])
    }
    onSourceChanged: { link(); if (_loaded) measureTint() }
    // logo del bloqueo para hyprlock (no sabe del tema): de noche con sombra suave, de día sin halo
    function linkLockLogo() {
        const f = Qt.resolvedUrl("../assets/anura-bloqueo-" + (Theme.isDark ? "noche" : "dia") + ".png").toString().replace(/^file:\/\//, "")
        Quickshell.execDetached(["sh", "-c", 'mkdir -p ~/.local/state/ranitax-v2 && ln -sf "$1" ~/.local/state/ranitax-v2/logo-bloqueo.png', "sh", f])
    }
    Connections { target: Theme; function onIsDarkChanged() { root.linkLockLogo() } }
    // fondos en pareja día/noche: al cambiar entre modo claro y oscuro, el fondo pasa a su pareja
    readonly property var pairs: ({ "ondas-noche": "ondas-dia", "ondas-dia": "ondas-noche", "horizonte-noche": "horizonte-dia", "horizonte-dia": "horizonte-noche" })
    Connections {
        target: Theme
        function onIsDarkChanged() {
            if (!root.current) return
            const b = root.baseName(root.current), mate = root.pairs[b]
            if (!mate) return
            const isNight = b.endsWith("-noche")
            if (Theme.isDark !== isNight) root.set(root.current.replace(/[^/]*$/, mate + ".jpg"), true)
        }
    }
    // keepMode: la presentación automática no toca el modo; elegir a mano un fondo «-dia» o «-noche» sí
    function set(p, keepMode) {
        current = p
        if (!keepMode) syncMode(p)
        if (accentFromWallpaper) applyAccent()
        measureTint()
        save()
    }
    // fondo de día → modo claro; fondo de noche → modo oscuro (nunca más texto blanco sobre fondo blanco)
    function syncMode(p) {
        const b = baseName(p)
        if (/-d[ií]a$/.test(b) && Theme.isDark) Theme.isDark = false
        else if (/-noche$/.test(b) && !Theme.isDark) Theme.isDark = true
    }
    // color medio del fondo (Theme.wallTint) y luminancia perceptual: global y de la zona de arriba a la
    // izquierda (35 % del ancho, 60 % del alto), donde viven la Papelera y los íconos (Theme.wallIsLight)
    readonly property string lumaScript: "import sys\n"
        + "from PIL import Image\n"
        + "im=Image.open(sys.argv[1]).convert('RGB')\n"
        + "w,h=im.size\n"
        + "L=lambda c:(0.2126*c[0]+0.7152*c[1]+0.0722*c[2])/255\n"
        + "a=im.resize((1,1),Image.BOX).getpixel((0,0))\n"
        + "z=im.crop((0,0,max(1,int(w*0.35)),max(1,int(h*0.6)))).resize((1,1),Image.BOX).getpixel((0,0))\n"
        + "print('#%02x%02x%02x %.4f %.4f'%(a[0],a[1],a[2],L(a),L(z)))\n"
    function measureTint() {
        avg.running = false
        avg.command = ["python3", "-c", root.lumaScript, source]
        avg.running = true
    }
    Process {
        id: avg
        stdout: StdioCollector {
            onStreamFinished: {
                const f = this.text.trim().split(/\s+/)
                if (f.length < 3 || !/^#[0-9a-f]{6}$/i.test(f[0])) return
                Theme.wallTint = f[0]
                const g = parseFloat(f[1]), z = parseFloat(f[2])
                if (!isNaN(g)) Theme.wallLuma = g
                if (!isNaN(z)) Theme.wallZoneLuma = z
            }
        }
    }
    function setAccent(c) { accentFromWallpaper = false; accent = c; Theme.accentPurple = c; save() }
    function setAccentFromWallpaper(on) { accentFromWallpaper = on; applyAccent(); save() }
    function applyAccent() {
        if (!accentFromWallpaper) { Theme.accentPurple = accent; return }
        // primero el tono conocido (instantáneo); luego el color real de la imagen, para cualquier fondo
        Theme.accentPurple = tones[baseName(source)] || Theme.accents[0]
        tone.running = false
        tone.command = ["python3", "-c", root.toneScript, source, Theme.accents.join(",")]
        tone.running = true
    }
    // color dominante con saturación (ignora grises), llevado al acento aprobado más cercano en tono
    readonly property string toneScript: "import sys,colorsys\n"
        + "from PIL import Image\n"
        + "im=Image.open(sys.argv[1]).convert('RGB').resize((64,64))\n"
        + "acc=sys.argv[2].split(',')\n"
        + "hx=lambda h:tuple(int(h[i:i+2],16)/255 for i in (1,3,5))\n"
        + "w=[0.0]*36\n"
        + "px=im.tobytes()\n"
        + "for i in range(0,len(px),3):\n"
        + "  h,l,s=colorsys.rgb_to_hls(px[i]/255,px[i+1]/255,px[i+2]/255)\n"
        + "  if s>0.18 and 0.12<l<0.88: w[int(h*36)%36]+=s\n"
        + "if max(w)<20: print('#9CA3AF'); sys.exit()\n"
        + "hue=(w.index(max(w))+0.5)/36\n"
        + "def d(c):\n"
        + "  h,l,s=colorsys.rgb_to_hls(*hx(c))\n"
        + "  if s<0.15: return 9\n"
        + "  x=abs(h-hue); return min(x,1-x)\n"
        + "print(min(acc,key=d))\n"
    Process {
        id: tone
        stdout: StdioCollector {
            onStreamFinished: {
                const c = this.text.trim()
                if (root.accentFromWallpaper && /^#[0-9A-Fa-f]{6}$/.test(c)) Theme.accentPurple = c
            }
        }
    }

    function rescan() { scan.running = true }
    // presentación: pasa al siguiente fondo de la lista cada Prefs.wallRotate minutos
    function next() {
        if (list.length < 2) return
        const i = list.findIndex(w => w.path === source)
        set(list[(i + 1) % list.length].path, true)
    }
    Timer {
        interval: Math.max(1, Prefs.wallRotate) * 60000
        running: Prefs.wallRotate > 0
        repeat: true
        onTriggered: root.next()
    }
    Component.onCompleted: { rescan(); linkLockLogo() }
    Process {
        id: scan
        command: ["sh", "-c", 'for d in "$1" "$HOME/Imágenes/Fondos" "$HOME/Pictures/Wallpapers"; do ls -1 "$d" 2>/dev/null | grep -iE "\\.(jpe?g|png|webp)$" | sed "s|^|$d/|"; done', "sh", root.assetsDir]
        stdout: StdioCollector {
            onStreamFinished: root.list = text.split("\n").filter(l => l).map(p => ({ path: p, name: root.prettyName(p) }))
        }
    }

    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/ranitax-v2/wallpaper.json"
    property bool _loaded: false
    function save() {
        if (!_loaded) return
        file.setText(JSON.stringify({ current: current, accent: accent.toString(), accentFromWallpaper: accentFromWallpaper, dark: Theme.isDark }))
    }
    Connections { target: Theme; function onIsDarkChanged() { root.save() } }
    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.current = j.current || ""
                root.accent = j.accent || Theme.accents[0]
                root.accentFromWallpaper = !!j.accentFromWallpaper
                if (j.dark !== undefined) Theme.isDark = j.dark
                root.applyAccent()
            } catch (e) {}
            root.measureTint()
            root._loaded = true
        }
        onLoadFailed: { root._loaded = true; root.measureTint() }
    }
}
