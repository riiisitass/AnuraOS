-- AnuraOS v2 · Liquid Glass
-- QML solo pinta el tinte del vidrio (Theme.glassBase). El desenfoque real del
-- fondo lo hace Hyprland sobre las capas de Quickshell que nombran estos namespaces
-- (WlrLayershell.namespace en cada PanelWindow).
--
-- ignore_alpha = 0 equivale al viejo `layerrule = ignorezero`: no desenfoca los
-- píxeles 100 % transparentes, así el blur sigue el contorno redondeado del panel
-- y no forma un rectángulo alrededor de la ventana de capa.

hl.config({
    decoration = {
        -- Materiales N1–N3 de Figma: blur 24–40 px · saturación 140–160 %.
        -- Hyprland usa un solo blur global; size 11 × 3 pasadas: esmerilado cremoso con saturación (vibrancy).
        blur = {
            enabled = true,
            size = 11,
            passes = 3,
            vibrancy = 0.65,
            vibrancy_darkness = 0.12,
            noise = 0.015,
            contrast = 1.06,
            brightness = 1.02,
            new_optimizations = true,
            xray = false,
        },
    },
})

for _, ns in ipairs({ "ranitax-bar", "ranitax-dock", "ranitax-overlay", "ranitax-widgets", "ranitax-demo" }) do
    hl.layer_rule({ name = "glass-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0 })
end

-- Los overlays, la papelera, los íconos y los widgets animan su entrada en QML (resorte + opacidad):
-- sin la animación de capa de Hyprland encima, que la duplicaba y la hacía ver a tirones.
for _, ns in ipairs({ "ranitax-overlay", "ranitax-desktop", "ranitax-widgets" }) do
    hl.layer_rule({ name = "sin-anim-" .. ns, match = { namespace = "^" .. ns .. "$" }, no_anim = true })
end
