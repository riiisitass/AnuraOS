pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Apps GTK (Thunar, calculadora, editor…) con el mismo modo que el shell: tema adw-gtk3 claro u oscuro,
// íconos WhiteSur, fuente Inter y cursor Bibata. Las apps Qt igual: qt6ct con estilo Fusion y una paleta
// propia (Zafiro clara u oscura y el acento elegido) que se escribe aquí.
// Se aplica al arrancar y cada vez que cambian el modo, el acento o los botones de ventana; las apps Qt
// ya abiertas toman los colores nuevos al volver a abrirse.
Singleton {
    id: root
    // de a uno: con dos cambios seguidos de modo, los dos procesos corrían a la vez y podía quedar el viejo
    property bool _again: false
    Process { id: sync; onExited: if (root._again) { root._again = false; Qt.callLater(root.apply) } }
    function apply() {
        if (sync.running) { _again = true; return }
        const dark = Theme.isDark
        sync.command = ["sh", "-c", `
dark="$1"; lay="$2"; cur="$4"; txt="$5"; sol="$6"
if [ "$dark" = 1 ]; then gtk=adw-gtk3-dark; esq=prefer-dark; ico=WhiteSur-dark; else gtk=adw-gtk3; esq=prefer-light; ico=WhiteSur-light; fi
# Sin blur (Modo Ligero, Modo Juego, estilo sólido) las ventanas de estas apps van sólidas: si no, se leía la de atrás.
# GTK relee el tema con la app abierta, pero no su gtk.css: por eso es un tema que hereda el de siempre y tapa el fondo.
if [ "$sol" = 1 ] && [ -e "/usr/share/themes/$gtk/gtk-3.0/gtk.css" ]; then
    t="\${XDG_DATA_HOME:-$HOME/.local/share}/themes/anura-solido-\${gtk#adw-}"
    mkdir -p "$t/gtk-3.0"
    printf '@import url("file:///usr/share/themes/%s/gtk-3.0/gtk.css");\\nwindow.background { background-image: image(mix(@window_bg_color, #2f62c4, 0.09)); }\\n' "$gtk" > "$t/gtk-3.0/gtk.css"
    gtk="\${t##*/}"
fi
if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface color-scheme "$esq"
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk"
    gsettings set org.gnome.desktop.interface icon-theme "$ico"
    gsettings set org.gnome.desktop.interface font-name "Inter 10"
    gsettings set org.gnome.desktop.interface cursor-theme "Bibata-Modern-Classic"
    gsettings set org.gnome.desktop.interface cursor-size "$cur"
    gsettings set org.gnome.desktop.interface text-scaling-factor "$txt"
    # botones a la izquierda, como la barra de las demás ventanas (antes ":" los dejaba sin cerrar)
    gsettings set org.gnome.desktop.wm.preferences button-layout "$lay"
fi
# GTK 3: sin «prefer-dark» (lo lee solo al abrir la app y, con el tema claro, carga su variante oscura:
# una app abierta no volvía al claro); el nombre del tema ya dice el modo y GTK lo sigue en vivo
for v in 3.0 4.0; do
    d="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$v"; mkdir -p "$d"
    pd=$dark; [ "$v" = 3.0 ] && pd=0
    printf '[Settings]\\ngtk-theme-name=%s\\ngtk-icon-theme-name=%s\\ngtk-font-name=Inter 10\\ngtk-cursor-theme-name=Bibata-Modern-Classic\\ngtk-cursor-theme-size=%s\\ngtk-application-prefer-dark-theme=%s\\ngtk-decoration-layout=%s\\n' "$gtk" "$ico" "$cur" "$pd" "$lay" > "$d/settings.ini"
done
# cristal ahumado en las apps GTK 3 (Thunar…): fondo translúcido para que se vea el blur de Hyprland.
# Con los colores del tema (adw-gtk3) y no fijos: GTK lee este archivo una sola vez, al abrir la app, y al
# cambiar de modo con la app abierta un color fijo dejaba el fondo del modo anterior (texto ilegible).
g3="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/gtk.css"
# como en GTK 4: si la persona ya tiene un gtk.css propio, no se toca
if [ ! -s "$g3" ] || head -1 "$g3" | grep -q 'AnuraOS'; then
cat > "$g3" <<'FIN'
/* AnuraOS: cristal ahumado; sigue el modo claro u oscuro del tema sin reabrir la app */
window.background { background-color: alpha(mix(@window_bg_color, #2f62c4, 0.09), 0.86); }
.view, iconview, treeview.view, scrolledwindow, viewport, notebook > stack, statusbar, .thunar .standard-view { background-color: transparent; }
.sidebar, placessidebar list, placessidebar { background-color: alpha(@window_fg_color, 0.035); }
/* preguntas (renombrar, crear carpeta, borrar): con aire y el botón principal en el color de acento */
dialog .dialog-vbox { padding: 6px; }
dialog .dialog-action-area button, messagedialog .dialog-action-area button { min-height: 28px; padding: 2px 16px; border-radius: 10px; }
dialog .dialog-action-area button.default:not(:disabled), messagedialog .dialog-action-area button.default:not(:disabled) { background-color: @accent_bg_color; background-image: none; color: white; }
dialog entry { min-height: 32px; border-radius: 10px; }
/* abrir y guardar archivo */
filechooser, filechooser box, filechooser stack, filechooser actionbar, dialog headerbar, window.dialog headerbar { background-color: transparent; background-image: none; box-shadow: none; }
filechooser paned, filechooser scrolledwindow, filechooser viewport, filechooser placessidebar, filechooser placessidebar list, filechooser treeview.view:not(:selected) { background-color: transparent; background-image: none; }
filechooser placessidebar row { border-radius: 10px; margin: 1px 6px; }
filechooser placessidebar row:selected { background-color: alpha(@accent_bg_color, 0.24); color: @window_fg_color; }
/* Archivos: barra aireada, ruta en pastillas, filas y selección redondeadas */
.thunar toolbar { background-color: transparent; border: none; box-shadow: none; padding: 6px 8px; }
.thunar toolbar button { min-height: 32px; min-width: 32px; padding: 0 6px; border-radius: 16px; border: none; box-shadow: none; }
.thunar toolbar separator, .thunar toolbar .linked { background: none; border: none; box-shadow: none; }
.thunar toolbar menubutton button, .thunar toolbar button.toggle, .thunar toolbar button.popup { background-color: alpha(@window_fg_color, 0.07); }
.thunar .path-bar button, .thunar .path-bar-button { padding: 0 12px; margin: 0 2px; border-radius: 16px; background-color: transparent; }
.thunar .path-bar button:hover, .thunar .path-bar-button:hover { background-color: alpha(@window_fg_color, 0.08); }
.thunar .path-bar button:checked, .thunar .path-bar-button:checked { background-color: alpha(@accent_bg_color, 0.24); font-weight: 600; }
.thunar toolbar entry { min-height: 32px; border-radius: 16px; padding: 0 12px; }
.thunar .shortcuts-pane treeview { -GtkTreeView-vertical-separator: 10; padding-left: 4px; }
.thunar .sidebar { border: none; }
.thunar paned > separator { background: none; border: none; }
.thunar scrolledwindow, .thunar frame, .thunar frame > border, .thunar notebook, .thunar notebook > stack { border: none; box-shadow: none; }
.thunar .sidebar .view:hover { background-color: alpha(@window_fg_color, 0.06); border-radius: 10px; }
.thunar .view:selected, .thunar .view:selected:focus { background-color: alpha(@accent_bg_color, 0.30); color: @window_fg_color; border-radius: 10px; }
.thunar .rubberband, .thunar .view.rubberband { background-color: alpha(@accent_bg_color, 0.18); border: 1px solid @accent_bg_color; border-radius: 8px; }
.thunar treeview.view header button { background-color: transparent; border: none; font-weight: 600; }
.thunar statusbar { border: none; padding: 2px 12px; font-size: 0.92em; color: alpha(@window_fg_color, 0.68); }
menu, .menu, .context-menu { border-radius: 14px; padding: 6px; background-color: mix(@window_bg_color, #2f62c4, 0.09); border: 1px solid alpha(@window_fg_color, 0.10); }
menu menuitem { min-height: 24px; border-radius: 8px; padding: 4px 10px; }
FIN
# el acento elegido en Personalizar también en las apps GTK 3 (las abiertas lo toman al volver a abrirse)
printf '@define-color accent_bg_color #%s;\\n' "$3" >> "$g3"
fi
# apps GTK 4 (editor, calculadora, abrir archivo…): los azules de AnuraOS en vez del gris de fábrica, y el acento.
# Si la persona ya tiene un gtk.css propio, no se toca.
g4="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-4.0/gtk.css"
if [ ! -e "$g4" ] || head -1 "$g4" | grep -q 'AnuraOS'; then
cat > "$g4" <<FIN
/* AnuraOS: colores del escritorio; se escribe solo al cambiar el modo o el acento */
:root {
    --accent-bg-color: #$3; --accent-fg-color: #ffffff;
    --window-bg-color: #f3f6fb; --window-fg-color: #11151e; --view-bg-color: #ffffff; --view-fg-color: #11151e;
    --headerbar-bg-color: #f3f6fb; --headerbar-fg-color: #11151e; --headerbar-backdrop-color: #f3f6fb;
    --sidebar-bg-color: #eaf0f8; --sidebar-backdrop-color: #eaf0f8; --secondary-sidebar-bg-color: #eaf0f8;
    --dialog-bg-color: #f3f6fb; --popover-bg-color: #ffffff; --card-bg-color: #ffffff;
}
@media (prefers-color-scheme: dark) {
    :root {
        --window-bg-color: #171c26; --window-fg-color: #e6eaf2; --view-bg-color: #11161f; --view-fg-color: #e6eaf2;
        --headerbar-bg-color: #171c26; --headerbar-fg-color: #e6eaf2; --headerbar-backdrop-color: #171c26;
        --sidebar-bg-color: #1c2230; --sidebar-backdrop-color: #1c2230; --secondary-sidebar-bg-color: #1c2230;
        --dialog-bg-color: #1c2230; --popover-bg-color: #222938; --card-bg-color: rgb(255 255 255 / 6%);
    }
}
FIN
fi
# Kitty cambia de paleta sola, también con ventanas abiertas, si encuentra estos archivos. Solo con la configuración
# de AnuraOS (primera línea) y sin pisar un tema elegido por el usuario.
k="\${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
if head -1 "$k/kitty.conf" 2>/dev/null | grep -q '^# AnuraOS'; then
    for t in dark light; do
        o=/usr/share/anura-glass/kitty/$t-theme.auto.conf
        [ -e "$o" ] && [ ! -e "$k/$t-theme.auto.conf" ] && ln -sfn "$o" "$k/$t-theme.auto.conf"
    done
    # la terminal también: relee su configuración con las ventanas abiertas
    grep -q '^globinclude anura-solido' "$k/kitty.conf" || printf '\\n# sin blur, fondo sólido (lo escribe AnuraOS)\\nglobinclude anura-solido*.conf\\n' >> "$k/kitty.conf"
    s="$k/anura-solido.conf"; antes=0; [ -e "$s" ] && antes=1
    if [ "$sol" != "$antes" ]; then
        if [ "$sol" = 1 ]; then echo 'background_opacity 1' > "$s"; else rm -f "$s"; fi
        pkill -USR1 -x kitty
    fi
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
# apps de KDE (KDE Connect, Kdenlive, Krita…): no miran qt6ct sino los colores de kdeglobals; sin ellos salían
# siempre en claro. Se cambian solo los grupos de color, el resto del archivo queda como esté.
python3 - "\${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" "$dark" "$acc" "$ico" "$wn" "$bs" "$bt" "$ab" "$tx" "$ph" <<'PY'
import os, re, sys
f, dark, acc, ico, wn, bs, bt, ab, tx, ph = sys.argv[1:]
rgb = lambda h: ",".join(str(int(h[-6:][i:i+2], 16)) for i in (0, 2, 4))
A = rgb(acc)
def colores(fondo, alt, texto=tx):
    return {"BackgroundNormal": rgb(fondo), "BackgroundAlternate": rgb(alt), "ForegroundNormal": rgb(texto), "ForegroundInactive": rgb(ph),
            "ForegroundActive": A, "ForegroundLink": A, "ForegroundVisited": A, "ForegroundNegative": "239,68,68", "ForegroundNeutral": "245,158,11",
            "ForegroundPositive": "16,185,129", "DecorationFocus": A, "DecorationHover": A}
nuevo = {"Colors:Window": colores(wn, ab), "Colors:View": colores(bs, wn), "Colors:Button": colores(bt, ab), "Colors:Tooltip": colores(bt, ab),
         "Colors:Header": colores(wn, ab), "Colors:Complementary": colores(wn, ab), "Colors:Selection": colores(acc, acc, "ffffff"),
         "General": {"ColorScheme": "Anura" + ("Oscuro" if dark == "1" else "Claro"), "AccentColor": A}, "Icons": {"Theme": ico}}
viejo = open(f, encoding="utf-8").read() if os.path.exists(f) else ""
grupos, g = [["", []]], None
for l in viejo.splitlines():
    m = re.match(r"\\[(.+)\\]$", l.strip())
    if m: grupos.append([m[1], []])
    elif l.strip(): grupos[-1][1].append(l)
for n, v in nuevo.items():
    g = next((x for x in grupos if x[0] == n), None)
    if not g: g = [n, []]; grupos.append(g)
    g[1] = [l for l in g[1] if l.split("=")[0] not in v] + [k + "=" + c for k, c in v.items()]
texto = "\\n\\n".join(("[" + n + "]\\n" if n else "") + "\\n".join(ls) for n, ls in grupos if n or ls) + "\\n"
if texto != viejo:
    open(f + ".nuevo", "w", encoding="utf-8").write(texto); os.replace(f + ".nuevo", f)
PY
# las apps de KDE abiertas cambian al momento
gdbus emit --session --object-path /KGlobalSettings --signal org.kde.KGlobalSettings.notifyChange 0 0 2>/dev/null
`, "gtk", dark ? "1" : "0", Prefs.windowButtons === "derecha" ? "appmenu:minimize,maximize,close" : "close,minimize,maximize:",
   Theme.accentPurple.toString().slice(1, 7), String(Prefs.cursorSize), String(Prefs.appText), Prefs.solid ? "1" : "0"]    // sin «#»: la paleta Qt lo quiere en #AARRGGBB
        sync.running = true
    }
    property bool _dark: Theme.isDark
    on_DarkChanged: apply()
    property color _acc: Theme.accentPurple
    on_AccChanged: applyLater.restart()
    // el acento cambia a la vez que el fondo o al arrastrar entre colores: se escribe una sola vez
    Timer { id: applyLater; interval: 400; onTriggered: root.apply() }
    property string _lay: Prefs.windowButtons
    on_LayChanged: apply()
    readonly property string _see: Prefs.cursorSize + " " + Prefs.appText + " " + Prefs.solid
    on_SeeChanged: apply()
    Component.onCompleted: apply()
}
