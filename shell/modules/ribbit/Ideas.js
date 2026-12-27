.pragma library
// Ideas para empezar. Sin el motor de IA solo se ofrecen las que Ribbit resuelve por su cuenta.
function list(online) {
    const own = [
        { t: "¿Cuánto espacio libre tengo?", i: "drive-harddisk-symbolic" },
        { t: "Cambia el fondo de pantalla", i: "preferences-desktop-wallpaper-symbolic" },
        { t: "Recuérdame en 10 minutos estirar", i: "alarm-symbolic" }
    ]
    return online ? [{ t: "Resume lo que hay en mi pantalla", i: "video-display-symbolic" }].concat(own)
                  : own.concat([{ t: "Pon un temporizador de 5 minutos", i: "document-open-recent-symbolic" }])
}
function hello(h) { return h < 6 ? "Buenas noches" : h < 12 ? "Buenos días" : h < 20 ? "Buenas tardes" : "Buenas noches" }
