pragma Singleton
import QtQuick
import Quickshell

// Animación de apertura al estilo iOS 26: quien lanza una app (dock, lanzador)
// avisa desde dónde (rectángulo del ícono en pantalla) y con qué ícono;
// modules/launch/LaunchGhost.qml dibuja la tarjeta que crece desde ahí.
Singleton {
    signal started(real x, real y, real w, real h, string icon)
    function from(x, y, w, h, icon) { started(x, y, w, h, icon || "application-x-executable") }
}
