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
    readonly property string source: Quickshell.env("ANURA_WALLPAPER") || (current !== broken && current) || fallback
    // el archivo elegido ya no está (borrado, USB desconectado): se ve el de fábrica en vez de un escritorio negro
    property string broken: ""

    // acento sugerido por fondo (por nombre); el resto usa el morado
    readonly property var tones: ({ "lago-noche": "#3B82F6", "lago-dia": "#2563EB", "ondas-noche": "#3B82F6", "ondas-dia": "#2563EB", "horizonte-noche": "#3B82F6", "horizonte-dia": "#60A5FA" })
    function baseName(p) { return p.replace(/^.*\//, "").replace(/\.[^.]+$/, "") }
    // «horizonte-dia» → «Horizonte día» (los nombres de archivo van sin tildes)
    function prettyName(p) { const b = baseName(p).replace(/-?[0-9a-f]{12}$/, "").replace(/[-_]+/g, " ").replace(/\bdia\b/g, "día"); return b ? b.charAt(0).toUpperCase() + b.slice(1) : "Tu foto" }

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
    // Una foto elegida por el usuario (Archivos, «Elegir imagen…», escritorio) se copia a
    // ~/.local/share/anura/fondos: así sigue aunque se borre de Descargas o se saque el USB. Las que Qt no puede
    // mostrar tal cual (girada por el celular, enorme, otro formato que el de su extensión) se convierten.
    // Las de la carpeta Fondos se usan donde están. Quedan las 40 últimas y aparecen en la lista de fondos. Si no se puede leer, se avisa.
    readonly property string pickScript: "import sys,os,re,hashlib,shutil,glob\n"
        + "from PIL import Image,ImageOps\n"
        + "Image.MAX_IMAGE_PIXELS=None\n"
        + "p=os.path.abspath(sys.argv[1]); im=Image.open(p); w,h=im.size\n"
        + "ok=im.format in ('JPEG','PNG','WEBP') and im.getexif().get(274,1)==1 and w*h<4e7\n"
        + "d=os.path.join(os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share'),'anura/fondos'); os.makedirs(d,exist_ok=True)\n"
        + "if ok and not set('#?%')&set(p) and (os.path.dirname(p)==d or os.path.basename(os.path.dirname(p)) in ('Fondos','Wallpapers','wallpapers')): im.load(); print(p); sys.exit()\n"
        + "o=os.path.join(d,re.sub(r'[^\\w-]+','-',os.path.splitext(os.path.basename(p))[0])[:40].strip('-')+'-'+hashlib.md5((p+str(os.path.getmtime(p))).encode()).hexdigest()[:12]+'.'+({'JPEG':'jpg','PNG':'png','WEBP':'webp'}[im.format] if ok else 'jpg'))\n"
        + "if ok: im.load(); shutil.copyfile(p,o)\n"
        + "else: im=ImageOps.exif_transpose(im).convert('RGB'); im.thumbnail((5120,5120)); im.save(o,quality=93)\n"
        + "os.utime(o)\n"
        + "for x in sorted(glob.glob(d+'/*'),key=os.path.getmtime)[:-40]:\n if x!=sys.argv[2]: os.remove(x)\n"
        + "print(o)\n"
    function pick(p) { pickProc.running = false; pickProc.command = ["python3", "-c", pickScript, p, source]; pickProc.running = true }
    Process {
        id: pickProc
        stdout: StdioCollector { id: pickOut }
        // 15: se cortó porque se eligió otra foto
        onExited: code => {
            const p = pickOut.text.trim()
            if (code === 0 && p) { root.set(p); root.rescan(); Notifs.toast("Fondo cambiado", root.prettyName(pickProc.command[3]), "preferences-desktop-wallpaper-symbolic") }
            else if (code !== 0 && code !== 15) Notifs.toast("No se pudo usar la foto", "El archivo está dañado o su formato no es compatible", "dialog-warning-symbolic")
        }
    }
    // diálogo del sistema para elegir una foto o un video
    function choose(video) {
        if (chooser.running) return
        chooser.video = !!video; chooser.running = true
    }
    Process {
        id: chooser
        property bool video: false
        command: ["sh", "-c", 'd=$(xdg-user-dir "$1" 2>/dev/null); [ -d "$d" ] || d=$HOME; exec zenity --file-selection --title="$2" --filename="$d/" --file-filter="$3"', "elegir"]
            .concat(video ? ["VIDEOS", "Elegir video", "Videos | *.mp4 *.webm *.mkv *.mov *.MP4 *.MOV"]
                          : ["PICTURES", "Elegir imagen", "Imágenes | *.jpg *.jpeg *.png *.webp *.avif *.bmp *.jfif *.JPG *.JPEG *.PNG *.WEBP"])
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) { if (chooser.video) VideoWall.use(p); else root.pick(p) } } }
    }
    // keepMode: la presentación automática no toca el modo; elegir a mano un fondo «-dia» o «-noche» sí
    function set(p, keepMode) {
        // elegir una imagen deja el fondo animado (su propio cuadro fijo no cuenta)
        if (!VideoWall.isPoster(p) && VideoWall.video !== "") VideoWall.stop()
        broken = ""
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
        // 1: Python no pudo abrir la imagen
        onExited: code => { if (code === 1 && root.current !== "" && command[3] === root.current) root.broken = root.current }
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
    // 1 si debajo todo es claro, -1 si es oscuro, 0 si hay de los dos y ninguna tinta se lee en todo el nombre
    function toneAt(x, y, w, h) {
        const g = lumaGrid, s = Quickshell.screens[0]
        if (g.length !== 576 || !s) return Theme.wallIsLight ? 1 : -1
        const cx = v => Math.max(0, Math.min(31, Math.floor(v / s.width * 32)))
        const cy = v => Math.max(0, Math.min(17, Math.floor(v / s.height * 18)))
        let lo = 1, hi = 0
        for (let r = cy(y); r <= cy(y + h); r++)
            for (let c = cx(x); c <= cx(x + w); c++) { const v = g[r * 32 + c]; lo = Math.min(lo, v); hi = Math.max(hi, v) }
        return lo > 0.52 ? 1 : hi < 0.6 ? -1 : 0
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

    function rescan() { if (scan.running) scan.again = true; else scan.running = true }
    // copias de las fotos que elegiste (pickScript); se pueden sacar de la lista, la foto original no se toca
    readonly property string ownDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/anura/fondos"
    function forget(p) {
        if (!p.startsWith(ownDir + "/")) return
        if (p === source) set(fallback, true)
        list = list.filter(w => w.path !== p)
        rm.queue.push(p)
        rm.next()
    }
    Process {
        id: rm
        property var queue: []           // borrar dos seguidas perdía la segunda
        function next() { if (running || !queue.length) return; command = ["rm", "-f", "--"].concat(queue); queue = []; running = true }
        onExited: { root.rescan(); next() }
    }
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
        property bool again: false
        onExited: if (again) { again = false; running = true }
        // primero las tuyas (la más nueva adelante), después las de AnuraOS
        command: ["sh", "-c", 'for d in "$2" "$HOME/Imágenes/Fondos" "$HOME/Pictures/Wallpapers" "$1"; do ls -1t "$d" 2>/dev/null | grep -iE "\\.(jpe?g|png|webp)$" | sed "s|^|$d/|"; done', "sh", root.assetsDir, root.ownDir]
        stdout: StdioCollector {
            property string last: "-"
            // solo si cambió algo: rehacer la lista vuelve a cargar todas las miniaturas
            onStreamFinished: { if (text === last) return; last = text; root.list = text.split("\n").filter(l => l).map(p => ({ path: p, name: root.prettyName(p), own: p.startsWith(root.ownDir + "/") })) }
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
            } catch (e) { /* dañado: fondo y color de fábrica */ }
            root.measureTint()
            root._loaded = true
        }
        onLoadFailed: { root._loaded = true; root.measureTint() }
    }
}
