-- AnuraOS v2 · Ventanas: botones, flotantes y minimizar
-- Antes las ventanas (kitty, Thunar…) no tenían cerrar, minimizar ni maximizar y se abrían en
-- mosaico ocupando la pantalla. Ahora:
--  · barra con los tres botones de colores (plugin hyprbars, paquete anura-hyprbars). Solo se carga
--    si se compiló para este Hyprland; si no, las ventanas siguen funcionando sin barra.
--  · las ventanas se abren flotantes y centradas, con su tamaño (como en Windows o macOS);
--    Super+T las vuelve mosaico.
--  · minimizar las manda a un escritorio oculto; el dock las trae de vuelta.

-- con una pausa tras cada clic (scripts/desktop/anura-boton): un doble clic en «−» agrandaba la ventana de atrás
local ACT_CLOSE = "anura-boton cerrar"
local ACT_MIN = "anura-boton min"
local ACT_MAX = "anura-boton max"

-- flotantes y centradas; las de diálogo, además, encima de su ventana
-- Las ventanas de XWayland sin título (menús y emergentes de Steam y de juegos de Proton) quedan fuera:
-- centradas aparecían lejos de donde se hizo clic y parecía que Steam no recibía los clics.
hl.window_rule({ name = "flotantes", match = { class = ".*", xwayland = false }, float = true, center = true })
hl.window_rule({ name = "flotantes-x11", match = { class = ".*", xwayland = true, title = ".+" }, float = true, center = true })
-- nunca más grandes que el espacio libre entre la barra y el dock: antes el navegador se abría
-- tan alto que su barra con los botones quedaba escondida detrás de la barra superior
-- (menos las ventanas del shell: calculan su propio alto y con el tope se encogían a 800 al cambiar de tema;
-- y los juegos de Proton en ventana: achicada, la imagen salía deformada o con franjas).
-- Es solo para nacer: medio segundo después anura-ventana vigilar lo suelta, si no nadie podía estirarla más.
hl.window_rule({ name = "tope", match = { float = true, class = "negative:^(org.quickshell|steam_app_.*|gamescope|.*\\.exe|sober|org.vinegarhq.Sober)$" }, max_size = "monitor_w*0.92 monitor_h*0.74" })
hl.window_rule({ name = "dialogos-modales", match = { modal = true }, float = true, center = true })

-- tamaños cómodos para apps chicas o que se abren gigantes sin pedir tamaño
hl.window_rule({ name = "calculadora", match = { class = "^(org.gnome.Calculator)$" }, size = "380 600" })
hl.window_rule({ name = "volumen", match = { class = "^(org.pulseaudio.pavucontrol)$" }, size = "760 520" })
hl.window_rule({ name = "redes", match = { class = "^(nm-connection-editor)$" }, size = "640 460" })
-- Satty pide su tamaño después de abrirse y quedaba centrada sin contar la barra de título (− □ × bajo la barra)
hl.window_rule({ name = "editor-capturas", match = { class = "^(com.gabm.satty)$" }, size = "monitor_w*0.84 monitor_h*0.7", center = true })
hl.window_rule({ name = "pantallas", match = { class = "^(nwg-displays)$" }, size = "1000 640" })
-- diálogos de abrir y guardar archivos: medianos y sobre su ventana (la palabra entera: «OpenTTD» no es un diálogo)
hl.window_rule({ name = "dialogos-archivos", match = { title = "^(Abrir|Guardar|Open|Save|Seleccionar|Elegir)(…|\\.\\.\\.| .*)?$" }, float = true, center = true, size = "900 600" })
-- video flotante (Imagen en imagen): siempre visible, abajo a la derecha, en todos los escritorios
hl.window_rule({ name = "pip", match = { title = "^(Picture-in-Picture|Imagen en imagen)$" }, float = true, pin = true, size = "480 270", move = "100%-500 100%-380" })
-- la app que pide pasar al frente (un enlace abre el navegador) pasa al frente
hl.config({ misc = { focus_on_activate = true } })

-- Se pide en CADA recarga: hl.plugin.load es declarativo (Hyprland descarga el plugin que no se pidió).
-- En la primera pasada hl.plugin.hyprbars aún no existe: Hyprland lo carga y recarga sola.
do
    local hv = hl.version() or ""
    local f = io.open("/usr/share/anura/hyprbars-hyprland")
    local v = f and f:read("l")
    if f then f:close() end
    -- Hyprland también rechaza el plugin si cambió una de estas bibliotecas (X.Y), aunque su versión sea la misma: Arch
    -- lo recompila así y, al actualizar, las ventanas se quedaban sin botones.
    local function libs(leer)
        local t = {}
        for _, n in ipairs({ "aquamarine", "hyprutils", "hyprgraphics", "hyprcursor", "hyprlang" }) do t[#t + 1] = leer(n) or "?" end
        return table.concat(t, "-")
    end
    local function texto(ruta)
        local h = io.open(ruta)
        local s = h and h:read("a") or ""
        if h then h:close() end
        return s
    end
    local hechas = texto("/usr/share/anura/hyprbars-build")
    local paquete = libs(function(n) return hechas:match("%f[%w]" .. n .. " (%d+%.%d+)") end)
    local puestas = libs(function(n) return texto("/usr/lib/pkgconfig/" .. n .. ".pc"):match("Version: *(%d+%.%d+)") end)
    local enUso = os.getenv("ANURA_HYPR_LIBS") or puestas     -- las de esta sesión: tras actualizar, las puestas ya son otras
    local so
    if v and v == hv and (paquete == enUso or puestas:find("?", 1, true)) then
        so = "/usr/lib/hyprland-plugins/hyprbars.so"
    elseif hv ~= "" then
        -- Arch subió Hyprland antes que anura-hyprbars: el plugin del paquete no carga en esta versión.
        -- Se usa el que anura-hyprbars-local compiló en el equipo para esta versión; si no hay, se pide
        -- (en segundo plano; al terminar recarga Hyprland y entra por aquí con el plugin ya listo).
        local huella = (hv .. "_" .. enUso):gsub(".", function(c) return string.format("%02x", c:byte()) end)
        local base = (os.getenv("XDG_DATA_HOME") or ((os.getenv("HOME") or "") .. "/.local/share")) .. "/anura/hyprbars/"
        local g = io.open(base .. huella .. "/hyprbars.so")
        if g then g:close(); so = base .. huella .. "/hyprbars.so"
        -- recién actualizado y sin volver a entrar: lo que ya está cargado sigue; compilar ahora serviría para la próxima sesión
        elseif enUso ~= puestas then so = hl.plugin.hyprbars and "/usr/lib/hyprland-plugins/hyprbars.so" or nil
        else pcall(hl.exec_cmd, "anura-hyprbars-local " .. huella) end
    end
    if so then pcall(hl.plugin.load, so) end
    if hl.plugin.hyprbars then
        hl.config({ plugin = { hyprbars = {
            enabled = true, bar_height = 38,
            -- plano tonal translúcido del shell (Theme.surfaceLowest) con desenfoque; de día lo
            -- cambia Prefs.qml en vivo (rgba(eaeff7dc) y tinta #11151E)
            bar_color = "rgba(111318cc)", bar_blur = true,
            ["col.text"] = "rgb(f2f4f8)",
            bar_text_font = "Inter", bar_text_size = 11, bar_text_weight = "semibold", bar_text_align = "center",
            bar_padding = 12, bar_button_padding = 6, bar_part_of_window = true, bar_precedence_over_border = true,
            bar_buttons_alignment = "right", icon_on_hover = false,
            -- ventana sin foco: el mismo gris neutro de los botones (se lee en barra oscura y clara)
            inactive_button_color = "rgba(8a93a62e)",
            on_double_click = ACT_MAX,
        } } })
        -- botones circulares sin borde, se agregan de derecha a izquierda: «−  □  ×». hyprbars no deja
        -- cambiarlos después, así que llevan un gris neutro que se lee sobre la barra oscura y la clara
        hl.plugin.hyprbars.add_button({ bg_color = "rgba(ef444428)", fg_color = "rgb(ef4444)", size = 22, icon = "×", action = ACT_CLOSE })
        hl.plugin.hyprbars.add_button({ bg_color = "rgba(8a93a62e)", fg_color = "rgb(7c8496)", size = 22, icon = "□", action = ACT_MAX })
        hl.plugin.hyprbars.add_button({ bg_color = "rgba(8a93a62e)", fg_color = "rgb(7c8496)", size = 22, icon = "−", action = ACT_MIN })
        -- apps que ya dibujan su barra (libadwaita/Flatpak, navegadores, Steam, Electron): sin barra doble
        hl.window_rule({ name = "barra-propia", match = { class = "^([A-Za-z0-9_-]+\\.[A-Za-z0-9_.-]+|firefox|floorp|zen|vivaldi-stable|chromium|[Gg]oogle-chrome|brave-browser|[Ss]team|steamwebhelper|[Cc]ode|discord|vesktop|[Ss]potify|obsidian|[Ee]lectron|gnome-disks|missioncenter|sober_services)$" }, ["hyprbars:no_bar"] = true })
        hl.window_rule({ name = "barra-propia-no", match = { class = "^(org\\.pulseaudio\\.pavucontrol|org\\.kde\\..*|org\\.xfce\\..*|com\\.obsproject\\.Studio|org\\.videolan\\.VLC|org\\.qbittorrent\\.qBittorrent|com\\.gabm\\.satty|org\\.vinegarhq\\.Sober|sober|io\\.mpv\\.Mpv|org\\.DolphinEmu\\..*|net\\.pcsx2\\.PCSX2|net\\.rpcs3\\.RPCS3|org\\.ppsspp\\.PPSSPP|org\\.libretro\\.RetroArch|info\\.cemu\\.Cemu|io\\.github\\.ryubing\\.Ryujinx|org\\.prismlauncher\\.PrismLauncher|org\\.telegram\\.desktop)$" }, ["hyprbars:no_bar"] = false })
        -- preguntas cortas de Archivos (renombrar, crear, borrar, reemplazar): ya traen «Cancelar». Con la barra, el
        -- título salía cortado y tres botones sobraban. GTK no las declara modales: se reconocen por el título
        hl.window_rule({ name = "archivos-preguntas", match = { class = "^([Tt]hunar)$", title = "^(Renombrar «.+»|Crear (una carpeta nueva|un .+)|Atención|Confirmar .+|Rename .+|Create .+|Attention|Confirm .+)$" }, ["hyprbars:no_bar"] = true })
        -- las ventanas del propio shell (Personalizar, Store) y el instalador traen su barra
        hl.window_rule({ name = "barra-shell", match = { class = "^(org.quickshell|calamares|io.calamares.calamares)$" }, ["hyprbars:no_bar"] = true })
    end
end

-- el «minimizar» de las apps con barra propia (y el de la barra de tareas) también minimiza
pcall(hl.on, "window.minimize", function(w, minimizar)
    if not w or minimizar == false or minimizar == 0 then return end
    hl.dispatch(hl.dsp.window.move({ workspace = "special:minimizadas", follow = false, window = w }))
end)

-- maximizada = toda la pantalla libre: sin esquinas redondeadas, sin borde ni margen, no una ventana chica flotando
hl.window_rule({ name = "maximizada", match = { fullscreen_state_internal = 1 }, rounding = 0, border_size = 0 })
