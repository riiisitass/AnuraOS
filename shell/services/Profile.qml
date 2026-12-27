pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// La foto de quien usa el equipo (Personalizar › Perfil). Se guarda recortada en cuadrado en
// ~/.local/share/anura/perfil/, con nombre nuevo cada vez: así todos la vuelven a cargar. Sin foto: el símbolo de AnuraOS.
Singleton {
    id: root
    readonly property string photo: Prefs.userPhoto
    readonly property string script: "import sys,os,glob,time\n"
        + "from PIL import Image,ImageOps\n"
        + "im=ImageOps.exif_transpose(Image.open(sys.argv[1])).convert('RGB')\n"
        + "im=ImageOps.fit(im,(512,512),Image.LANCZOS,centering=(0.5,0.4))\n"
        + "d=os.path.join(os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share'),'anura/perfil'); os.makedirs(d,exist_ok=True)\n"
        + "o=os.path.join(d,'foto-%d.jpg'%time.time()); im.save(o,quality=92)\n"
        + "[os.remove(x) for x in glob.glob(d+'/foto-*.jpg') if x!=o]\n"
        + "print(o)\n"
    function choose() { if (!chooser.running) chooser.running = true }
    function use(p) { if (saver.running) return; saver.command = ["python3", "-c", script, p]; saver.running = true }
    function clear() {
        const old = photo
        Prefs.set("userPhoto", ""); share("")
        // el archivo sigue en su sitio hasta que se elige otra foto: se puede volver atrás
        if (old) Notifs.toast("Foto quitada", "", "edit-delete-symbolic", { actions: [{ t: "Deshacer", a: () => { if (!photo) { Prefs.set("userPhoto", old); share(old) } } }] })
    }
    // el inicio de sesión no puede leer la carpeta personal: la foto se le entrega por el servicio de cuentas del
    // sistema, que guarda su propia copia y deja a cada persona cambiar solo la suya. Vacía la quita
    function share(p) {
        Quickshell.execDetached(["sh", "-c", 'exec busctl call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" org.freedesktop.Accounts.User SetIconFile s "$1"', "sh", p])
    }
    Process {
        id: chooser
        command: ["sh", "-c", 'd=$(xdg-user-dir PICTURES 2>/dev/null); [ -d "$d" ] || d=$HOME; exec zenity --file-selection --title="Elegir tu foto" --filename="$d/" --file-filter="Imágenes | *.jpg *.jpeg *.png *.webp *.avif *.bmp *.jfif *.JPG *.JPEG *.PNG *.WEBP"']
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) root.use(p) } }
    }
    Process {
        id: saver
        stdout: StdioCollector { id: out }
        onExited: code => {
            const p = out.text.trim()
            if (code === 0 && p) { Prefs.set("userPhoto", p); root.share(p) }
            else Notifs.toast("No se pudo usar la foto", "El archivo está dañado o su formato no es compatible", "dialog-warning-symbolic")
        }
    }
}
