pragma Singleton
import QtQuick
import Quickshell

// Ruta de un archivo → URL file:// válida. Sin codificar, un «#», «?» o «%» en el nombre corta la ruta
// y la foto (o el video) no carga.
Singleton {
    // ícono del tema según el tipo de archivo
    readonly property var icons: ({
        "image-x-generic": "png jpg jpeg jfif webp avif gif svg bmp", "audio-x-generic": "mp3 ogg oga flac wav m4a opus",
        "video-x-generic": "mp4 mkv webm avi mov m4v", "package-x-generic": "zip tar gz xz zst 7z rar", "application-pdf": "pdf",
        "application-vnd.openxmlformats-officedocument.wordprocessingml.document": "doc docx odt rtf",
        "application-vnd.openxmlformats-officedocument.spreadsheetml.sheet": "xls xlsx ods csv",
        "application-vnd.openxmlformats-officedocument.presentationml.presentation": "ppt pptx odp",
        "application-epub+zip": "epub", "application-x-iso": "iso", "text-x-script": "sh py js", "application-x-executable": "desktop appimage exe"
    })
    function icon(p, dir) {
        if (dir) return "folder"
        const n = String(p).split("/").pop(), e = n.includes(".") ? n.split(".").pop().toLowerCase() : ""
        for (const k in icons) if (e && icons[k].split(" ").indexOf(e) >= 0) return k
        return "text-x-generic"
    }
    function weight(b) {
        return b >= 1e9 ? (b / 1e9).toFixed(1).replace(".", ",") + " GB" : b >= 1e7 ? Math.round(b / 1e6) + " MB"
             : b >= 1e6 ? (b / 1e6).toFixed(1).replace(".", ",") + " MB" : Math.max(1, Math.round(b / 1000)) + " KB"
    }
    // abre su carpeta con el archivo ya marcado; si Archivos no contesta, al menos la carpeta
    function reveal(p) {
        Quickshell.execDetached(["sh", "-c", 'dbus-send --session --print-reply --dest=org.freedesktop.FileManager1 /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems array:string:"$1" string:"" >/dev/null 2>&1 || thunar "$(dirname -- "$2")"',
                                 "mostrar", url(p).replace(/,/g, "%2C"), String(p)])      // la coma separa rutas en dbus-send
    }
    function url(p) { return "file://" + String(p).split("/").map(encodeURIComponent).join("/") }
}
