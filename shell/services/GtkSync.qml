pragma Singleton
import QtQuick
import Quickshell
import "../theme"

// Apps GTK (Thunar, calculadora, editor…) con el mismo modo que el shell: tema adw-gtk3 claro u oscuro,
// íconos WhiteSur, fuente Inter y cursor Bibata. Se aplica al arrancar y cada vez que cambia Theme.isDark.
Singleton {
    id: root
    function apply() {
        const dark = Theme.isDark
        Quickshell.execDetached(["sh", "-c", `
dark="$1"; lay="$2"
if [ "$dark" = 1 ]; then gtk=adw-gtk3-dark; esq=prefer-dark; ico=WhiteSur-dark; else gtk=adw-gtk3; esq=prefer-light; ico=WhiteSur-light; fi
if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface color-scheme "$esq"
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk"
    gsettings set org.gnome.desktop.interface icon-theme "$ico"
    gsettings set org.gnome.desktop.interface font-name "Inter 10"
    gsettings set org.gnome.desktop.interface cursor-theme "Bibata-Modern-Classic"
    gsettings set org.gnome.desktop.interface cursor-size 24
    # botones a la izquierda, como la barra de las demás ventanas (antes ":" los dejaba sin cerrar)
    gsettings set org.gnome.desktop.wm.preferences button-layout "$lay"
fi
for v in 3.0 4.0; do
    d="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$v"; mkdir -p "$d"
    printf '[Settings]\\ngtk-theme-name=%s\\ngtk-icon-theme-name=%s\\ngtk-font-name=Inter 10\\ngtk-cursor-theme-name=Bibata-Modern-Classic\\ngtk-cursor-theme-size=24\\ngtk-application-prefer-dark-theme=%s\\ngtk-decoration-layout=%s\\n' "$gtk" "$ico" "$dark" "$lay" > "$d/settings.ini"
done
# cristal ahumado en las apps GTK 3 (Thunar…): fondo translúcido para que se vea el blur de Hyprland
if [ "$dark" = 1 ]; then bg='rgba(26,28,36,0.82)'; side='rgba(255,255,255,0.035)'; else bg='rgba(246,247,250,0.86)'; side='rgba(0,0,0,0.035)'; fi
cat > "\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/gtk.css" <<FIN
/* RanitaxOS: cristal ahumado (lo escribe el shell al cambiar de modo) */
window.background { background-color: $bg; }
.view, iconview, treeview.view, scrolledwindow, viewport, notebook > stack, statusbar, .thunar .standard-view { background-color: transparent; }
.sidebar, placessidebar list, placessidebar { background-color: $side; }
FIN
`, "gtk", dark ? "1" : "0", Prefs.windowButtons === "derecha" ? "appmenu:minimize,maximize,close" : "close,minimize,maximize:"])
    }
    property bool _dark: Theme.isDark
    on_DarkChanged: apply()
    property string _lay: Prefs.windowButtons
    on_LayChanged: apply()
    Component.onCompleted: apply()
}
