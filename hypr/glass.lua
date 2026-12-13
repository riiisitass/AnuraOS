-- RanitaxOS v2 · Liquid Glass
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
        -- Hyprland usa un solo blur global; size 8 × 3 pasadas ≈ 24–32 px visibles.
        blur = {
            enabled = true,
            size = 8,
            passes = 3,
            vibrancy = 0.4,
            noise = 0.01,
            contrast = 1.0,
            brightness = 1.0,
            new_optimizations = true,
            xray = false,
        },
    },
})

for _, ns in ipairs({ "ranitax-bar", "ranitax-dock", "ranitax-overlay", "ranitax-widgets", "ranitax-demo", "ranitax-launch" }) do
    hl.layer_rule({ name = "glass-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0 })
end

-- Los overlays, la papelera, los íconos y los widgets animan su entrada en QML (resorte + opacidad):
-- sin la animación de capa de Hyprland encima, que la duplicaba y la hacía ver a tirones.
for _, ns in ipairs({ "ranitax-overlay", "ranitax-desktop", "ranitax-widgets", "ranitax-launch" }) do
    hl.layer_rule({ name = "sin-anim-" .. ns, match = { namespace = "^" .. ns .. "$" }, no_anim = true })
end
