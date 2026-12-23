pragma Singleton
import QtQuick
import Quickshell
import "../theme"

// Apps GTK (Thunar, calculadora, editor…) con el mismo modo que el shell: tema adw-gtk3 claro u oscuro,
// íconos WhiteSur, fuente Inter y cursor Bibata. Las apps Qt igual: qt6ct con estilo Fusion y una paleta
// propia (Zafiro clara u oscura y el acento elegido) que se escribe aquí.
// Se aplica al arrancar y cada vez que cambian el modo, el acento o los botones de ventana; las apps Qt
// ya abiertas toman los colores nuevos al volver a abrirse.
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
# GTK 3: sin «prefer-dark» (lo lee solo al abrir la app y, con el tema claro, carga su variante oscura:
# una app abierta no volvía al claro); el nombre del tema ya dice el modo y GTK lo sigue en vivo
for v in 3.0 4.0; do
    d="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$v"; mkdir -p "$d"
    pd=$dark; [ "$v" = 3.0 ] && pd=0
    printf '[Settings]\\ngtk-theme-name=%s\\ngtk-icon-theme-name=%s\\ngtk-font-name=Inter 10\\ngtk-cursor-theme-name=Bibata-Modern-Classic\\ngtk-cursor-theme-size=24\\ngtk-application-prefer-dark-theme=%s\\ngtk-decoration-layout=%s\\n' "$gtk" "$ico" "$pd" "$lay" > "$d/settings.ini"
done
# cristal ahumado en las apps GTK 3 (Thunar…): fondo translúcido para que se vea el blur de Hyprland.
# Con los colores del tema (adw-gtk3) y no fijos: GTK lee este archivo una sola vez, al abrir la app, y al
# cambiar de modo con la app abierta un color fijo dejaba el fondo del modo anterior (texto ilegible).
cat > "\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/gtk.css" <<'FIN'
/* AnuraOS: cristal ahumado; sigue el modo claro u oscuro del tema sin reabrir la app */
window.background { background-color: alpha(@window_bg_color, 0.84); }
.view, iconview, treeview.view, scrolledwindow, viewport, notebook > stack, statusbar, .thunar .standard-view { background-color: transparent; }
.sidebar, placessidebar list, placessidebar { background-color: alpha(@window_fg_color, 0.035); }
FIN
# Kitty cambia de paleta sola, también con ventanas abiertas, si encuentra estos archivos. Solo con la configuración
# de AnuraOS (primera línea) y sin pisar un tema elegido por el usuario.
k="\${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
if head -1 "$k/kitty.conf" 2>/dev/null | grep -q '^# AnuraOS'; then
    for t in dark light; do
        o=/usr/share/anura-glass/kitty/$t-theme.auto.conf
        [ -e "$o" ] && [ ! -e "$k/$t-theme.auto.conf" ] && ln -sfn "$o" "$k/$t-theme.auto.conf"
    done
fi
# apps Qt: estilo Fusion con la paleta Zafiro y el acento (qt6ct, paleta propia). Kvantum sin formas
# propias pintaba las ventanas en gris y no respetaba los colores; Fusion usa cada color tal cual.
acc="$3"
if [ "$dark" = 1 ]; then
    wt='#ffe6eaf2'; bt='#ff222938'; li='#ff2a3142'; ml='#ff1c2230'; dk='#ff0b0e14'; md='#ff222938'; tx='#ffe6eaf2'; br='#ffffffff'
    btx='#ffe6eaf2'; bs='#ff0f131b'; wn='#ff171c26'; sh='#ff000000'; ab='#ff1c2230'; ttb='#ff222938'; ttt='#ffe6eaf2'; ph='#ff6b7385'; dis='#ff6b7385'
else
    wt='#ff11151e'; bt='#ffffffff'; li='#ffffffff'; ml='#ffeaf0f8'; dk='#ffc9d3e3'; md='#ffdfe6f0'; tx='#ff11151e'; br='#ffffffff'
    btx='#ff11151e'; bs='#ffffffff'; wn='#fff3f6fb'; sh='#ff9aa6ba'; ab='#ffeaf0f8'; ttb='#ffffffff'; ttt='#ff11151e'; ph='#ff8a93a6'; dis='#ff8a93a6'
fi
a="#ff$acc"
q="\${XDG_CONFIG_HOME:-$HOME/.config}/qt6ct"; mkdir -p "$q/colors"
# orden de QPalette: WindowText Button Light Midlight Dark Mid Text BrightText ButtonText Base Window Shadow
# Highlight HighlightedText Link LinkVisited AlternateBase NoRole ToolTipBase ToolTipText PlaceholderText Accent
fila() { printf '%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, #ffffffff, %s, %s, %s, %s, %s, %s, %s, %s' "$1" "$bt" "$li" "$ml" "$dk" "$md" "$2" "$br" "$3" "$bs" "$wn" "$sh" "$4" "$a" "$a" "$ab" "$wn" "$ttb" "$ttt" "$ph" "$a"; }
{
    echo '[ColorScheme]'
    echo "active_colors=$(fila "$wt" "$tx" "$btx" "$a")"
    echo "inactive_colors=$(fila "$wt" "$tx" "$btx" "$a")"
    echo "disabled_colors=$(fila "$dis" "$dis" "$dis" "$ml")"
} > "$q/colors/Anura.conf"
cat > "$q/qt6ct.conf" <<FIN
[Appearance]
color_scheme_path=$q/colors/Anura.conf
custom_palette=true
icon_theme=$ico
standard_dialogs=default
style=Fusion

[Fonts]
fixed="JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
general="Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
FIN
`, "gtk", dark ? "1" : "0", Prefs.windowButtons === "derecha" ? "appmenu:minimize,maximize,close" : "close,minimize,maximize:",
   Theme.accentPurple.toString().slice(1, 7)])   // sin «#»: la paleta Qt lo quiere en #AARRGGBB
    }
    property bool _dark: Theme.isDark
    on_DarkChanged: apply()
    property color _acc: Theme.accentPurple
    on_AccChanged: applyLater.restart()
    // el acento cambia a la vez que el fondo o al arrastrar entre colores: se escribe una sola vez
    Timer { id: applyLater; interval: 400; onTriggered: root.apply() }
    property string _lay: Prefs.windowButtons
    on_LayChanged: apply()
    Component.onCompleted: apply()
}
