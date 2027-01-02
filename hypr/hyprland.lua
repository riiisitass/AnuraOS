-- AnuraOS v2 · Hyprland base (Hyprland >= 0.55 se configura solo en Lua; hyprland.conf ya no se acepta)
-- Comprobar:  Hyprland --verify-config --config ~/.config/hypr/hyprland.lua
-- Referencia de la API: /usr/share/hypr/stubs/hl.meta.lua

local dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/"
local function load(name) dofile(dir .. name) end

-- Paleta Tonal Translúcido (shell/theme/Theme.qml)
ANURA = {
    purple = "rgb(3b82f6)",
    cyan   = "rgb(60a5fa)",
    border = "rgba(ffffff24)", -- borderSpecular oscuro (0.14)
    shadow = "rgba(00000061)", -- sombra estándar de ventana (oscuro)
    mod    = "SUPER",
}

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- Disposición de los monitores (nwg-displays o los perfiles de AnuraOS, scripts/desktop/anura-monitores):
-- monitors.conf usa el formato clásico «monitor=SALIDA,MODO,POSICIÓN,ESCALA[,transform,N][,mirror,SALIDA]», que la
-- configuración en Lua ya no lee sola. Los que no aparecen siguen con la regla de arriba.
do
    local f = io.open(dir .. "monitors.conf")
    if f then
        for line in f:lines() do
            local v = line:match("^%s*monitor%s*=%s*(.+)$")
            if v then
                local p = {}
                for x in (v .. ","):gmatch("([^,]*),") do p[#p + 1] = x:match("^%s*(.-)%s*$") end
                if p[2] == "disable" then
                    pcall(hl.monitor, { output = p[1], disabled = true })
                elseif p[2] and p[3] then
                    local spec = { output = p[1], mode = p[2], position = p[3], scale = tonumber(p[4]) or 1 }
                    for i = 5, #p - 1 do
                        if p[i] == "transform" then spec.transform = tonumber(p[i + 1]) end
                        if p[i] == "mirror" then spec.mirror = p[i + 1] end
                    end
                    pcall(hl.monitor, spec)
                end
            end
        end
        f:close()
    end
end

hl.on("hyprland.start", function()
    hl.exec_cmd("anura-gota")     -- lo primero: el símbolo del arranque sigue en pantalla mientras carga el escritorio
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE XDG_DATA_DIRS")
    -- Polkit: el agente es el shell (modules/polkit), no hace falta hyprpolkitagent
    -- mismo cursor (Bibata) en Hyprland, en las apps GTK/Qt y en XWayland: antes las flechas de
    -- redimensionar salían del tema por defecto, más chicas y de otro estilo
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Classic 24")
    hl.exec_cmd("hypridle")
    -- el shell se vuelve a abrir solo si se cae (scripts/desktop/anura-shell)
    hl.exec_cmd("anura-shell")
    -- si uno se cae, vuelve: sin él se perdía el historial del portapapeles o las ventanas dejaban de acomodarse hasta reiniciar
    local function siempre(orden) hl.exec_cmd("while hyprctl version >/dev/null 2>&1; do " .. orden .. "; sleep 3; done") end
    siempre("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("anura-apps-pendientes")     -- apps elegidas al instalar que quedaron para después
    siempre("anura-ventana vigilar")
    siempre("wl-paste --type image --watch cliphist store")
end)

-- caché de shaders grande y sin limpieza automática: los juegos no vuelven a compilar shaders
-- (tirones al cambiar de mapa) por pasarse del límite chico de fábrica (1 GB en Mesa)
hl.env("MESA_SHADER_CACHE_MAX_SIZE", "12G")
hl.env("__GL_SHADER_DISK_CACHE_SIZE", "12000000000")
hl.env("__GL_SHADER_DISK_CACHE_SKIP_CLEANUP", "1")
-- con NVIDIA: Proton expone NVAPI a los juegos de Windows, así funcionan DLSS y NVIDIA Reflex
-- (sin esto los juegos creen que la tarjeta es AMD y esconden esas opciones)
local nv = io.open("/proc/driver/nvidia/version", "r")
if nv then
    nv:close()
    hl.env("PROTON_ENABLE_NVAPI", "1")
    hl.env("DXVK_ENABLE_NVAPI", "1")
    hl.env("PROTON_ENABLE_NGX_UPDATER", "1")
end
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
if os.getenv("ANURA_APPS_GL_SOFTWARE") == "1" then hl.env("LIBGL_ALWAYS_SOFTWARE", "1") end

-- distribución elegida al instalar (la misma del inicio de sesión); Personalizar › Mouse y teclado la cambia después
local teclado, variante = "latam", ""
local kbConf = io.open("/etc/X11/xorg.conf.d/00-keyboard.conf")
if kbConf then
    local txt = kbConf:read("*a"); kbConf:close()
    local l = txt:match('"XkbLayout"%s+"([%w_,]+)"')
    if l then teclado, variante = l, txt:match('"XkbVariant"%s+"([%w_,-]*)"') or "" end
end

hl.config({
    input = {
        kb_layout = teclado,
        kb_variant = variante,          -- p. ej. «internacional» del inglés: sin ella no salían las tildes
        -- el teclado se queda en la ventana donde hiciste clic (como Windows y macOS); antes bastaba
        -- pasar el puntero por encima de otra para que lo escrito se fuera ahí
        follow_mouse = 2,
        touchpad = { natural_scroll = true, tap_to_click = true },
    },
    general = {
        gaps_in = 4,
        gaps_out = 12,
        -- sin borde: la sombra nativa y el salto de tono separan la ventana del fondo
        border_size = 0,
        col = {
            active_border = "rgba(ffffff38)",
            inactive_border = ANURA.border,
        },
        layout = "dwindle",
        -- agrandar desde el borde: zona de agarre más ancha que el borde de 1 px y
        -- flechas de redimensionar al pasar por encima (también en las esquinas)
        resize_on_border = true,
        extend_border_grab_area = 16,
        hover_icon_on_border = true,
    },
    decoration = {
        rounding = 14, -- Theme.radiusWindow: 14px en todas las ventanas
        -- la ventana activa resalta apenas: las demás, un velo muy suave (sin transparentarlas)
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        dim_inactive = true,
        dim_strength = 0.08,
        shadow = { enabled = true, range = 28, render_power = 3, offset = "0 10", color = ANURA.shadow },
    },
    dwindle = { preserve_split = true },
    -- juego a pantalla completa: la imagen va directo al monitor sin pasar por el compositor (menos latencia)
    render = { direct_scanout = 2 },
    -- el cursor no se esconde al pulsar teclas (como en Windows): jugando con el teclado desaparecía sobre el juego
    cursor = { no_warps = true, hide_on_key_press = false },
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        -- si el shell se cae con la pantalla bloqueada, hyprlock puede tomar el bloqueo (scripts/desktop/anura-shell)
        allow_session_lock_restore = true,
        -- «Ribbit, apaga la pantalla»: sin esto no volvía a encenderse con el mouse ni con el teclado
        mouse_move_enables_dpms = true,
        key_press_enables_dpms = true,
        -- mismo tono que GRUB, Plymouth y el inicio de sesión mientras el escritorio dibuja el fondo
        background_color = "rgb(0b0b10)",
        force_default_wallpaper = 0,
        -- ventanas que no se ven (otro escritorio, minimizadas) se dibujan a 15 fps: menos CPU
        render_unfocused_fps = 15,
        -- frecuencia variable (FreeSync/G-Sync) solo con algo a pantalla completa: sin parpadeos en el escritorio
        vrr = 2,
        -- arrastrar y redimensionar a mano sigue al mouse sin retraso
        animate_mouse_windowdragging = false,
        animate_manual_resizes = false,
    },
})

-- Ventanas del shell (Personalizar, Anura Store): flotantes, centradas, tamaño del diseño
-- solo la ventana principal: con la clase sola, el diálogo «¿Instalar ahora?» también se agrandaba a 1360×820
-- y su contenido quedaba en la esquina de una ventana vacía
hl.window_rule({ name = "instalador", match = { class = "^(calamares|io.calamares.calamares)$", title = "^(Instalador de AnuraOS)$" }, float = true, center = true, size = "1360 820" })
-- terminales de tareas (instalar, quitar, actualizar): flotantes, centradas y delante de la Tienda
hl.window_rule({ name = "tareas", match = { class = "^(anura-tarea)$" }, float = true, center = true, size = "980 600" })
hl.window_rule({ name = "ventanas-anura", match = { class = "^(org.quickshell)$", title = "^(Personalizar|Anura Store|Clips)$" }, float = true, center = true })

load("animations.lua")
load("ventanas.lua")
load("glass.lua")
load("keybinds.lua")
-- atajos cambiados o agregados en Personalizar › Atajos (lo genera el shell)
pcall(dofile, dir .. "atajos.lua")

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
-- tres dedos hacia arriba: todas las ventanas a la vista (otra vez, o hacia abajo, las cierra)
hl.gesture({ fingers = 3, direction = "up", action = function() hl.exec_cmd("qs -p ~/.config/anura/shell/shell.qml ipc call overlay toggle overview") end })
hl.gesture({ fingers = 3, direction = "down", action = function() hl.exec_cmd("qs -p ~/.config/anura/shell/shell.qml ipc call overlay shut overview") end })

-- Juegos: «tearing» permitido para que el cuadro llegue apenas está listo (menos retraso de entrada).
-- Solo en juegos a pantalla completa; el resto del escritorio sigue sin cortes. Roblox (Sober) no va aquí: con «tearing»
-- Hyprland dibuja el cursor con la gráfica, y en un juego que muestra el cursor se arrastra cuando está cargada.
hl.config({ general = { allow_tearing = true } })
hl.window_rule({ name = "juegos-inmediato", match = { class = "^(steam_app_.*|gamescope|.*\\.exe)$" }, immediate = true })

-- Ajustes personales: si existe, se carga al final y manda sobre todo lo anterior.
pcall(dofile, dir .. "user.lua")

