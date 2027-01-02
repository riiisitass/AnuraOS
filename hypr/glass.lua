-- AnuraOS v2 · Tonal Translúcido
-- QML solo pinta el tinte del vidrio (Theme.glassBase). El desenfoque real del
-- fondo lo hace Hyprland sobre las capas de Quickshell que nombran estos namespaces
-- (WlrLayershell.namespace en cada PanelWindow).
--
-- ignore_alpha = 0 equivale al viejo `layerrule = ignorezero`: no desenfoca los
-- píxeles 100 % transparentes, así el blur sigue el contorno redondeado del panel
-- y no forma un rectángulo alrededor de la ventana de capa.

hl.config({
    decoration = {
        -- Equivalente perceptual a backdrop-filter: blur(24px) saturate(140%)
        blur = {
            enabled = true,
            size = 12,
            passes = 3,
            vibrancy = 0.40,
            vibrancy_darkness = 0.06,
            noise = 0.008,
            contrast = 1.03,
            brightness = 1.00,
            new_optimizations = true,
            xray = false,
            popups = true,
            popups_ignorealpha = 0.05,
        },
    },
})

for _, ns in ipairs({ "anura-bar", "anura-dock", "anura-overlay", "anura-widgets", "anura-demo" }) do
    hl.layer_rule({ name = "glass-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0 })
end

-- Los overlays, la papelera, los íconos y los widgets animan su entrada en QML (resorte + opacidad):
-- sin la animación de capa de Hyprland encima, que la duplicaba y la hacía ver a tirones.
-- anura-tema: la foto del fundido de modo oscuro ↔ claro tiene que aparecer de golpe, justo encima
for _, ns in ipairs({ "anura-overlay", "anura-overlay-fijo", "anura-desktop", "anura-widgets", "anura-tema" }) do
    hl.layer_rule({ name = "sin-anim-" .. ns, match = { namespace = "^" .. ns .. "$" }, no_anim = true })
end
