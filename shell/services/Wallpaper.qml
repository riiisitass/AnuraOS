pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Fondo de pantalla: lista de imágenes (assets del shell + ~/Imágenes/Fondos),
// el elegido, y el acento (fijo o tomado del fondo). Se guarda en
// ~/.local/state/anura/wallpaper.json.
Singleton {
    id: root

    property var list: []                   // [{ path, name }]
    property string current: ""             // ruta absoluta
    property bool accentFromWallpaper: false
    property color accent: Theme.accents[0]

    readonly property string assetsDir: Quickshell.shellDir + "/../assets/wallpapers"
    readonly property string fallback: assetsDir + "/" + (Theme.isDark ? "lago-noche.jpg" : "lago-dia.jpg")
    readonly property string source: Quickshell.env("ANURA_WALLPAPER") || current || fallback

    // acento sugerido por fondo (por nombre); el resto usa el morado
    readonly property var tones: ({ "lago-noche": "#3B82F6", "lago-dia": "#2563EB", "ondas-noche": "#3B82F6", "ondas-dia": "#2563EB", "horizonte-noche": "#3B82F6", "horizonte-dia": "#60A5FA" })
    function baseName(p) { return p.replace(/^.*\//, "").replace(/\.[^.]+$/, "") }
    // «horizonte-dia» → «Horizonte día» (los nombres de archivo van sin tildes)
    function prettyName(p) { const b = baseName(p).replace(/[-_]+/g, " ").replace(/\bdia\b/g, "día"); return b.charAt(0).toUpperCase() + b.slice(1) }

    // hyprlock lee este enlace como fondo (hypr/hyprlock.conf)
    function link() {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p ~/.local/state/anura && ln -sf "$1" ~/.local/state/anura/fondo', "sh", source])
    }
    onSourceChanged: { link(); if (_loaded) measureTint() }
    // logo del bloqueo para hyprlock (no sabe del tema): de noche con sombra suave, de día sin halo
    function linkLockLogo() {
        const f = Qt.resolvedUrl("../assets/anura-bloqueo-" + (Theme.isDark ? "noche" : "dia") + ".png").toString().replace(/^file:\/\//, "")
        Quickshell.execDetached(["sh", "-c", 'mkdir -p ~/.local/state/anura && ln -sf "$1" ~/.local/state/anura/logo-bloqueo.png', "sh", f])
    }
    Connections { target: Theme; function onIsDarkChanged() { root.linkLockLogo() } }
    // fondos en pareja día/noche: al cambiar entre modo claro y oscuro, el fondo pasa a su pareja
    readonly property var pairs: ({ "lago-noche": "lago-dia", "lago-dia": "lago-noche", "ondas-noche": "ondas-dia", "ondas-dia": "ondas-noche", "horizonte-noche": "horizonte-dia", "horizonte-dia": "horizonte-noche" })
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
        // elegir una imagen deja el fondo animado (su cuadro fijo, VideoWall.poster, no cuenta)
        if (p !== VideoWall.poster && VideoWall.video !== "") VideoWall.stop()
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
        + "r=float(sys.argv[2]) if len(sys.argv)>2 else w/h\n"
        + "cw,ch=(min(w,int(h*r)),min(h,int(w/r)))\n"
        + "g=im.crop(((w-cw)//2,(h-ch)//2,(w-cw)//2+cw,(h-ch)//2+ch)).resize((32,18),Image.BOX)\n"
        + "G=','.join('%.2f'%L(g.getpixel((x,y))) for y in range(18) for x in range(32))\n"
        + "print('#%02x%02x%02x %.4f %.4f %s'%(a[0],a[1],a[2],L(a),L(z),G))\n"
    function measureTint() {
        avg.running = false
        const s = Quickshell.screens[0]
        avg.command = ["python3", "-c", root.lumaScript, source, String(s ? s.width / s.height : 16 / 9)]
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
                root.lumaGrid = f.length > 3 ? f[3].split(",").map(parseFloat) : []
            }
        }
    }
    // luminancia del fondo en una grilla de 32×18 (recortado como en pantalla): cada etiqueta del
    // escritorio elige tinta o blanco según lo que tiene justo debajo (un bosque oscuro en un fondo claro)
    property var lumaGrid: []
    function lightAt(x, y, w, h) {
        const g = lumaGrid, s = Quickshell.screens[0]
        if (g.length !== 576 || !s) return Theme.wallIsLight
        const cx = v => Math.max(0, Math.min(31, Math.floor(v / s.width * 32)))
        const cy = v => Math.max(0, Math.min(17, Math.floor(v / s.height * 18)))
        let sum = 0, n = 0
        for (let r = cy(y); r <= cy(y + h); r++)
            for (let c = cx(x); c <= cx(x + w); c++) { sum += g[r * 32 + c]; n++ }
        return sum / n > 0.56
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

    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/wallpaper.json"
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
