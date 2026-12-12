-- RanitaxOS v2 · animaciones (mismas curvas que shell/theme/Motion.qml)
-- En hyprlang esto era:  bezier = ranitax, 0.16, 1, 0.3, 1
-- speed se mide en décimas de segundo: 4 = 400 ms (Motion.hyprDuration)

hl.config({ animations = { enabled = true } })

hl.curve("ranitax", { type = "bezier", points = { {0.16, 1}, {0.3, 1} } })
hl.curve("ambient", { type = "bezier", points = { {0.45, 0}, {0.55, 1} } }) -- ≈ InOutQuad (320 ms)
hl.curve("micro",   { type = "bezier", points = { {0.22, 1}, {0.36, 1} } }) -- ≈ OutCubic (150 ms)

hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4,   bezier = "ranitax", style = "popin 90%" })
-- cerrar es más corto que abrir: la ventana se va sin hacer esperar
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.4, bezier = "micro",   style = "popin 92%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 4,   bezier = "ranitax" })
hl.animation({ leaf = "border",           enabled = true, speed = 3.2, bezier = "ambient" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3.2, bezier = "ambient" })
hl.animation({ leaf = "fadeSwitch",       enabled = false })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.2, bezier = "ranitax", style = "fade" })
-- deslizar con un poco de fundido: menos píxeles nuevos por cuadro, se ve más suave en la VM
hl.animation({ leaf = "workspaces",       enabled = true, speed = 3.6, bezier = "ranitax", style = "slidefade 18%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.2, bezier = "ambient", style = "fade" })
