-- AnuraOS v2 · atajos
-- Las acciones del shell van por IPC de Quickshell (un solo proceso qs):
--   qs -p ~/.config/anura/shell/shell.qml ipc call <destino> <función> [args]

local mod = ANURA.mod
local terminal = "kitty"
local files = "thunar"
local qs = "qs -p ~/.config/anura/shell/shell.qml ipc call "
local function overlay(name) return hl.dsp.exec_cmd(qs .. "overlay toggle " .. name) end

-- Sistema
-- soltar Super: el shell decide (se puede apagar en Personalizar › Menú Inicio)
hl.bind(mod .. " + SUPER_L", hl.dsp.exec_cmd(qs .. "overlay superKey"), { release = true })
-- la Super derecha, o la tecla Menú si se eligió como Super (en una línea aparte para no salir repetida en Atajos)
for _, k in ipairs({ "SUPER_R" }) do hl.bind(mod .. " + " .. k, hl.dsp.exec_cmd(qs .. "overlay superKey"), { release = true }) end
hl.bind(mod .. " + Space", overlay("launcher"))
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(files))
hl.bind(mod .. " + L", hl.dsp.exec_cmd("anura-bloquear"))
-- cerrar sesión pasa por el menú de sesión (antes salía de golpe y se perdía lo abierto)
hl.bind(mod .. " + SHIFT + M", overlay("session"))
hl.bind(mod .. " + X", overlay("session"))
hl.bind(mod .. " + A", overlay("ribbit-capsule"))
hl.bind(mod .. " + SHIFT + A", overlay("ribbit-panel"))
hl.bind(mod .. " + CTRL + A", hl.dsp.exec_cmd(qs .. "ribbit voice"))   -- hablarle; otra vez, termina
hl.bind(mod .. " + F1", overlay("keys"))
hl.bind(mod .. " + slash", overlay("keys"))
hl.bind(mod .. " + Escape", overlay("session"))
hl.bind(mod .. " + M", overlay("dashboard"))
hl.bind(mod .. " + W", overlay("wallpapers"))
-- atajos de siempre en otros sistemas
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd(terminal))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("missioncenter"))   -- administrador de tareas
hl.bind("CTRL + ALT + Delete", overlay("session"))
-- Modo Juego al vuelo y salida de emergencia de un juego congelado
hl.bind(mod .. " + G", hl.dsp.exec_cmd(qs .. "gamemode toggle"))
hl.bind(mod .. " + SHIFT + G", overlay("gamepanel"))
hl.bind("CTRL + ALT + BackSpace", hl.dsp.exec_cmd("anura-matar-juego"))
hl.bind(mod .. " + I", hl.dsp.exec_cmd(qs .. "app personalizar \"\""))

-- Ventanas
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind("ALT + F4", hl.dsp.window.close())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + T", hl.dsp.window.float({ action = "toggle" }))
-- Siempre encima (video, calculadora, chat): la deja flotante y la fija sobre las demás y en
-- todos los escritorios; otra vez la suelta. Un aviso breve dice en qué quedó.
hl.bind(mod .. " + SHIFT + Z", hl.dsp.exec_cmd(qs .. "desk zen"))   -- Modo Zen
-- anura_pin es global: el menú de la ventana en la barra también la llama (hyprctl eval)
function anura_pin()
    local w = hl.get_active_window()
    if not w then return end
    local was = w.pinned          -- se lee antes: el objeto se actualiza al fijarla
    if was then
        hl.dispatch(hl.dsp.window.pin({ action = "disable" }))
    else
        if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "enable" })) end
        hl.dispatch(hl.dsp.window.pin({ action = "enable" }))
    end
    local msg = was and "'Ya no está siempre encima' ''" or "'Siempre encima' 'Super + P otra vez para soltarla'"
    hl.dispatch(hl.dsp.exec_cmd(qs .. "toast send " .. msg))
end
hl.bind(mod .. " + P", anura_pin)
hl.bind("ALT + Tab", hl.dsp.exec_cmd(qs .. "switcher next"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd(qs .. "switcher prev"))
-- Alt + Tab muy rápido: Alt se soltaba antes de que el selector tuviera el teclado, así que quedaba abierto
-- esperando. Hyprland sí lo ve siempre. Solo avisa si hubo un Alt + Tab; Alt sigue llegando a la app.
do
    local eligiendo = false
    for _, k in ipairs({ "ALT + Tab", "ALT + SHIFT + Tab" }) do
        hl.bind(k, function() eligiendo = true end, { non_consuming = true })
    end
    for _, k in ipairs({ "ALT + Alt_L", "ALT + SHIFT + Alt_L" }) do
        hl.bind(k, function()
            if not eligiendo then return end
            eligiendo = false
            hl.exec_cmd(qs .. "switcher release")
        end, { release = true, non_consuming = true, transparent = true })
    end
end
-- como en Windows: Super+← / Super+→ acoplan la ventana a media pantalla (otra vez: vuelve a su tamaño)
hl.bind(mod .. " + left", hl.dsp.exec_cmd("anura-ventana izquierda"))
hl.bind(mod .. " + right", hl.dsp.exec_cmd("anura-ventana derecha"))
hl.bind(mod .. " + C", hl.dsp.exec_cmd("anura-ventana centrar"))
-- Super+D: mostrar el escritorio (y otra vez, volver a las ventanas)
hl.bind(mod .. " + D", hl.dsp.exec_cmd("anura-ventana escritorio"))
hl.bind(mod .. " + SHIFT + D", hl.dsp.exec_cmd(qs .. "desk clean"))
-- mover el foco entre ventanas con Super+Alt+flechas
for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + ALT + " .. d, hl.dsp.focus({ direction = d }))
end
-- como en Windows: Super+↑ maximiza (o restaura), Super+↓ minimiza
hl.bind(mod .. " + up", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(mod .. " + down", hl.dsp.window.move({ workspace = "special:minimizadas", follow = false }))
-- Super+H: todas las minimizadas a la vista (y de vuelta)
hl.bind(mod .. " + H", hl.dsp.workspace.toggle_special("minimizadas"))
-- como en Windows: Super+Ctrl+←/→ cambia de escritorio; con Mayús se lleva la ventana
hl.bind(mod .. " + CTRL + left", hl.dsp.focus({ workspace = "r-1" }))
hl.bind(mod .. " + CTRL + right", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(mod .. " + CTRL + SHIFT + left", hl.dsp.window.move({ workspace = "r-1" }))
hl.bind(mod .. " + CTRL + SHIFT + right", hl.dsp.window.move({ workspace = "r+1" }))
-- Super+Mayús+↑/↓: mitad de arriba o de abajo (si ya estaba a un lado, queda en esa esquina)
hl.bind(mod .. " + SHIFT + up", hl.dsp.exec_cmd("anura-ventana arriba"))
hl.bind(mod .. " + SHIFT + down", hl.dsp.exec_cmd("anura-ventana abajo"))
for i = 1, 9 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Capturas
hl.bind("Print", hl.dsp.exec_cmd(qs .. "capture start"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("anura-screenshot completa"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(qs .. "capture start"))       -- como en Windows: recorte
hl.bind("ALT + Print", hl.dsp.exec_cmd("anura-screenshot ventana"))
hl.bind("ALT + F10", hl.dsp.exec_cmd(qs .. "replay save"))      -- repetición instantánea: los últimos 30 s
hl.bind(mod .. " + V", overlay("clipboard"))
hl.bind(mod .. " + period", overlay("emoji"))                    -- panel de emojis
-- más atajos de todos los días
hl.bind(mod .. " + N", overlay("control"))                       -- notificaciones y ajustes rápidos
hl.bind(mod .. " + B", hl.dsp.exec_cmd("xdg-open https://duckduckgo.com"))   -- navegador
hl.bind(mod .. " + Tab", overlay("overview"))                    -- vista de todas las ventanas
-- como en Windows: zonas de acople. La ventana se anota antes: con el selector abierto ya no es la activa
hl.bind(mod .. " + Z", hl.dsp.exec_cmd("anura-ventana area > \"$XDG_RUNTIME_DIR/anura-acople.json\"; " .. qs .. "overlay toggle acople"))
hl.bind(mod .. " + equal", hl.dsp.exec_cmd("anura-lupa mas"))   -- lupa
hl.bind(mod .. " + plus", hl.dsp.exec_cmd("anura-lupa mas"))
hl.bind(mod .. " + minus", hl.dsp.exec_cmd("anura-lupa menos"))
hl.bind(mod .. " + KP_Add", hl.dsp.exec_cmd("anura-lupa mas"))
hl.bind(mod .. " + KP_Subtract", hl.dsp.exec_cmd("anura-lupa menos"))
hl.bind(mod .. " + 0", hl.dsp.exec_cmd("anura-lupa normal"))

-- Multimedia
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
-- bajar se detiene en 2 %: en muchos paneles 0 % apaga la pantalla y no se ve cómo volver
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+ && " .. qs .. "osd brightness"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("{ [ $(brightnessctl -m | cut -d, -f4 | tr -d %) -gt 6 ] && brightnessctl set 5%- || brightnessctl set 2%; } && " .. qs .. "osd brightness"), { locked = true, repeating = true })
-- teclas de portátil: luz del teclado, perfil de ventiladores (Fn+F5 en ASUS) y touchpad. En los equipos que no las
-- tienen, o donde el propio teclado se encarga, estos atajos no llegan nunca
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("anura-tecla luz mas"),     { locked = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("anura-tecla luz menos"),   { locked = true })
hl.bind("XF86KbdLightOnOff",     hl.dsp.exec_cmd("anura-tecla luz cambiar"), { locked = true })
hl.bind("XF86Launch4",           hl.dsp.exec_cmd("anura-tecla perfil"),      { locked = true })
do
    local puesto = true
    local function touchpad(on)
        puesto = on
        for _, d in ipairs(hl.get_devices()) do
            if d.name and d.name:lower():find("touchpad", 1, true) then hl.device({ name = d.name, enabled = on }) end
        end
        hl.exec_cmd(qs .. "osd chip '" .. (on and "Touchpad activado" or "Touchpad desactivado") .. "' "
            .. (on and "input-touchpad-symbolic true" or "touchpad-disabled-symbolic false"))
    end
    hl.bind("XF86TouchpadToggle", function() touchpad(not puesto) end)
    hl.bind("XF86TouchpadOn",     function() touchpad(true) end)
    hl.bind("XF86TouchpadOff",    function() touchpad(false) end)
end
-- Bloq Mayús: aviso en pantalla; la tecla sigue funcionando (no se consume). Con Mayúsculas
-- activas la tecla llega con el modificador CAPS, por eso hay dos atajos. La pausa deja que
-- el teclado cambie de estado antes de leerlo.
for _, k in ipairs({ "Caps_Lock", "CAPS + Caps_Lock" }) do
    hl.bind(k, hl.dsp.exec_cmd("sleep 0.15; " .. qs .. "osd caps"), { non_consuming = true })
end
-- Dos toques de Ctrl (entre 0,06 y 0,4 s): un anillo se cierra sobre el puntero para encontrarlo.
-- Son atajos «al soltar»: Hyprland no los dispara si entre medio se pulsó otra tecla (Ctrl + C no cuenta).
-- Todo pasa dentro de Hyprland; solo el segundo toque lanza el aviso al shell.
do
    local armado, reciente = false, false
    local function ctrl()
        -- un solo toque casaba con los dos atajos («Control_L» y «CTRL + Control_L») en el mismo
        -- instante: contaba como doble y el anillo salía con cada Ctrl. Lo que llega en menos de
        -- 60 ms es el mismo toque.
        if reciente then return end
        reciente = true
        hl.timer(function() reciente = false end, { timeout = 60, type = "oneshot" })
        if armado then
            armado = false
            local p = hl.get_cursor_pos()
            if p then hl.exec_cmd(qs .. "osd locate " .. math.floor(p.x) .. " " .. math.floor(p.y)) end
            return
        end
        armado = true
        hl.timer(function() armado = false end, { timeout = 400, type = "oneshot" })
    end
    for _, k in ipairs({ "Control_L", "CTRL + Control_L", "Control_R", "CTRL + Control_R" }) do
        hl.bind(k, ctrl, { release = true, non_consuming = true })
    end
end
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
-- los audífonos Bluetooth mandan «pausa» y «parar» por separado
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioStop",  hl.dsp.exec_cmd("playerctl pause"),      { locked = true })   -- con la música en pausa la hacía sonar
hl.bind("XF86Calculator", hl.dsp.exec_cmd("gnome-calculator"))
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
