pragma Singleton
import QtQuick
import Quickshell

// Ruta de un archivo → URL file:// válida. Sin codificar, un «#», «?» o «%» en el nombre corta la ruta
// y la foto (o el video) no carga.
Singleton {
    function url(p) { return "file://" + String(p).split("/").map(encodeURIComponent).join("/") }
}
