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
dark="$1"; lay="$2"; cur="$4"; txt="$5"; sol="$6"; anim="$7"
if [ "$dark" = 1 ]; then gtk=adw-gtk3-dark; esq=prefer-dark; ico=WhiteSur-dark; else gtk=adw-gtk3; esq=prefer-light; ico=WhiteSur-light; fi
anim_b=true; [ "$anim" = 0 ] && anim_b=false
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
    gsettings set org.gnome.desktop.interface enable-animations "$anim_b"
    # botones a la izquierda, como la barra de las demás ventanas (antes ":" los dejaba sin cerrar)
    gsettings set org.gnome.desktop.wm.preferences button-layout "$lay"
fi
# GTK 3: sin «prefer-dark» (lo lee solo al abrir la app y, con el tema claro, carga su variante oscura:
# una app abierta no volvía al claro); el nombre del tema ya dice el modo y GTK lo sigue en vivo
for v in 3.0 4.0; do
    d="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$v"; mkdir -p "$d"
    pd=$dark; [ "$v" = 3.0 ] && pd=0
    printf '[Settings]\\ngtk-theme-name=%s\\ngtk-icon-theme-name=%s\\ngtk-font-name=Inter 10\\ngtk-cursor-theme-name=Bibata-Modern-Classic\\ngtk-cursor-theme-size=%s\\ngtk-application-prefer-dark-theme=%s\\ngtk-decoration-layout=%s\\ngtk-enable-animations=%s\\n' "$gtk" "$ico" "$cur" "$pd" "$lay" "$anim_b" > "$d/settings.ini"
    # GTK 3: íconos en los menús (clic derecho de Archivos); GTK 4 no conoce la clave
    if [ "$v" = 3.0 ]; then echo "gtk-menu-images=1" >> "$d/settings.ini"; fi
done
# cristal ahumado en las apps GTK 3 (Thunar…): vidrio unificado, chrome 44px y radios 14/16/10
g3="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/gtk.css"
if [ ! -s "$g3" ] || head -1 "$g3" | grep -q 'AnuraOS'; then
g3_alpha=0.72; g3_edge="rgba(255,255,255,0.72)"; g3_border="rgba(17,21,30,0.10)"; g3_win="#f4f8fe"
if [ "$dark" = 1 ]; then g3_alpha=0.62; g3_edge="rgba(255,255,255,0.12)"; g3_border="rgba(255,255,255,0.10)"; g3_win="#121823"; fi
if [ "$sol" = 1 ]; then g3_alpha=1.0; fi
cat > "$g3" <<FIN
/* AnuraOS: vidrio unificado, chrome 44px y radios 14/16/10 */
window.background { background-color: alpha(mix(@window_bg_color, $g3_win, 0.45), $g3_alpha); border-radius: 14px; }
headerbar { min-height: 44px; padding: 0 12px; background-color: alpha(mix(@window_bg_color, $g3_win, 0.45), $g3_alpha); background-image: none; border: none; box-shadow: inset 0 1px 0 $g3_edge; }
headerbar .title { font-family: "Inter"; font-size: 13px; font-weight: 600; }
headerbar button.titlebutton { min-width: 28px; min-height: 28px; border-radius: 999px; margin: 0 2px; background-color: alpha(@window_fg_color, 0.08); border: none; }
headerbar button.titlebutton:hover { background-color: alpha(@window_fg_color, 0.14); }
headerbar button.titlebutton.close:hover { background-color: alpha(#ef4444, 0.22); color: #ef4444; }
.view, iconview, treeview.view, scrolledwindow, viewport, notebook > stack, statusbar, .thunar .standard-view { background-color: transparent; }
.sidebar, placessidebar list, placessidebar { background-color: alpha(@window_fg_color, 0.04); }
dialog .dialog-vbox { padding: 8px; }
dialog .dialog-action-area button, messagedialog .dialog-action-area button { min-height: 40px; padding: 0 16px; border-radius: 10px; }
dialog .dialog-action-area button.default:not(:disabled), messagedialog .dialog-action-area button.default:not(:disabled) { background-color: @accent_bg_color; background-image: none; color: white; }
dialog entry { min-height: 40px; border-radius: 10px; }
filechooser, filechooser box, filechooser stack, filechooser actionbar, dialog headerbar, window.dialog headerbar { background-color: transparent; background-image: none; box-shadow: none; }
filechooser paned, filechooser scrolledwindow, filechooser viewport, filechooser placessidebar, filechooser placessidebar list, filechooser treeview.view:not(:selected) { background-color: transparent; background-image: none; }
filechooser placessidebar row { border-radius: 10px; margin: 2px 6px; min-height: 36px; }
filechooser placessidebar row:selected { background-color: alpha(@accent_bg_color, 0.24); color: @window_fg_color; }
.thunar toolbar { background-color: transparent; border: none; box-shadow: none; padding: 6px 8px; }
.thunar toolbar button { min-height: 36px; min-width: 36px; padding: 0 8px; border-radius: 10px; border: none; box-shadow: none; }
.thunar toolbar separator, .thunar toolbar .linked { background: none; border: none; box-shadow: none; }
.thunar toolbar menubutton button, .thunar toolbar button.toggle, .thunar toolbar button.popup { background-color: alpha(@window_fg_color, 0.08); }
.thunar .path-bar button, .thunar .path-bar-button { padding: 0 12px; margin: 0 2px; border-radius: 999px; background-color: transparent; }
.thunar .path-bar button:hover, .thunar .path-bar-button:hover { background-color: alpha(@window_fg_color, 0.10); }
.thunar .path-bar button:checked, .thunar .path-bar-button:checked { background-color: alpha(@accent_bg_color, 0.24); font-weight: 600; }
.thunar toolbar entry { min-height: 36px; border-radius: 10px; padding: 0 12px; }
.thunar .shortcuts-pane treeview { -GtkTreeView-vertical-separator: 10; padding-left: 4px; }
.thunar .sidebar { border: none; }
.thunar paned > separator { background: none; border: none; }
.thunar scrolledwindow, .thunar frame, .thunar frame > border, .thunar notebook, .thunar notebook > stack { border: none; box-shadow: none; }
.thunar .sidebar .view:hover { background-color: alpha(@window_fg_color, 0.08); border-radius: 10px; }
.thunar .view:selected, .thunar .view:selected:focus { background-color: alpha(@accent_bg_color, 0.28); color: @window_fg_color; border-radius: 10px; }
.thunar .rubberband, .thunar .view.rubberband { background-color: alpha(@accent_bg_color, 0.18); border: 1px solid @accent_bg_color; border-radius: 10px; }
.thunar treeview.view header button { background-color: transparent; border: none; font-weight: 600; }
.thunar statusbar { border: none; padding: 4px 12px; font-size: 12px; color: alpha(@window_fg_color, 0.68); }
menu, .menu, .context-menu { border-radius: 16px; padding: 6px; background-color: alpha(mix(@window_bg_color, $g3_win, 0.45), $g3_alpha); border: 1px solid $g3_border; box-shadow: inset 0 1px 0 $g3_edge; }
menu menuitem { min-height: 32px; border-radius: 10px; padding: 4px 10px; }
FIN
printf '@define-color accent_bg_color #%s;\\n' "$3" >> "$g3"
fi
# apps GTK 4: vidrio unificado, chrome 44px y radios 14/16/10
g4="\${XDG_CONFIG_HOME:-$HOME/.config}/gtk-4.0/gtk.css"
if [ ! -e "$g4" ] || head -1 "$g4" | grep -q 'AnuraOS'; then
g4_a=0.72; g4_edge="rgba(255,255,255,0.72)"; g4_b="rgba(17,21,30,0.10)"; g4_bg="244,248,254"; g4_fg="#11151e"; g4_acc="#2563eb"
if [ "$dark" = 1 ]; then g4_a=0.62; g4_edge="rgba(255,255,255,0.12)"; g4_b="rgba(255,255,255,0.10)"; g4_bg="18,24,35"; g4_fg="#f3f6fc"; g4_acc="#$3"; fi
if [ "$sol" = 1 ]; then g4_a=1.0; fi
cat > "$g4" <<FIN
/* AnuraOS: vidrio unificado, chrome 44px y radios 14/16/10 */
:root {
    --accent-bg-color: $g4_acc; --accent-fg-color: #ffffff;
    --window-bg-color: rgba($g4_bg, $g4_a); --window-fg-color: $g4_fg;
    --view-bg-color: rgba($g4_bg, 0.35); --view-fg-color: $g4_fg;
    --headerbar-bg-color: rgba($g4_bg, $g4_a); --headerbar-fg-color: $g4_fg; --headerbar-backdrop-color: rgba($g4_bg, $g4_a);
    --sidebar-bg-color: rgba($g4_bg, 0.40); --sidebar-backdrop-color: rgba($g4_bg, 0.40); --secondary-sidebar-bg-color: rgba($g4_bg, 0.40);
    --dialog-bg-color: rgba($g4_bg, $g4_a); --popover-bg-color: rgba($g4_bg, $g4_a); --card-bg-color: rgba(255,255,255,0.08);
}
window.background { background-color: var(--window-bg-color); border-radius: 14px; }
headerbar { min-height: 44px; box-shadow: inset 0 1px 0 $g4_edge; }
headerbar .title { font-family: "Inter"; font-size: 13px; font-weight: 600; }
windowcontrols button { min-width: 28px; min-height: 28px; border-radius: 999px; }
popover.background > contents { border-radius: 16px; border: 1px solid $g4_b; box-shadow: inset 0 1px 0 $g4_edge; }
button, entry, dropdown > button { border-radius: 10px; min-height: 36px; }
.card { border-radius: 16px; }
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
kv_dir="\${XDG_CONFIG_HOME:-$HOME/.config}/Kvantum/Anura"; mkdir -p "$kv_dir"
kv_tr=true; kv_ro=26; kv_rm=22
if [ "$dark" != 1 ]; then kv_ro=20; kv_rm=16; fi
if [ "$sol" = 1 ]; then kv_tr=false; kv_ro=0; kv_rm=0; fi
cat > "$kv_dir/Anura.kvconfig" <<FIN
[%General]
author=AnuraOS
comment=Tonal Translúcido · Zafiro
translucent_windows=$kv_tr
blurring=$kv_tr
popup_blurring=$kv_tr
composite=true
reduce_window_opacity=$kv_ro
reduce_menu_opacity=$kv_rm

[GeneralColors]
window.color=\${wn#ff}
base.color=\${bs#ff}
alt.base.color=\${ab#ff}
button.color=\${bt#ff}
light.color=\${li#ff}
mid.light.color=\${ml#ff}
dark.color=\${dk#ff}
mid.color=\${md#ff}
highlight.color=#$acc
inactive.highlight.color=\${ab#ff}
text.color=\${tx#ff}
window.text.color=\${wt#ff}
button.text.color=\${btx#ff}
disabled.text.color=\${dis#ff}
tooltip.text.color=\${ttt#ff}
highlight.text.color=#FFFFFF
link.color=#$acc
link.visited.color=#$acc
progress.indicator.text.color=#FFFFFF
FIN
qt_style=Fusion
if [ -e /usr/lib/qt6/plugins/styles/libkvantum.so ] && [ "$sol" != 1 ]; then qt_style=kvantum; fi
cat > "$q/qt6ct.conf" <<FIN
[Appearance]
color_scheme_path=$q/colors/Anura.conf
custom_palette=true
icon_theme=$ico
standard_dialogs=default
style=$qt_style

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
   Theme.accentPurple.toString().slice(1, 7), String(Prefs.cursorSize), String(Prefs.appText), Prefs.solid ? "1" : "0", Prefs.calm ? "0" : "1"]    // sin «#»: la paleta Qt lo quiere en #AARRGGBB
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
    readonly property string _see: Prefs.cursorSize + " " + Prefs.appText + " " + Prefs.solid + " " + Prefs.calm
    on_SeeChanged: apply()
    Component.onCompleted: apply()
}
