-- AnuraOS v2.1 · animaciones unificadas (misma voz que shell/theme/Motion.qml)
-- speed se mide en décimas de segundo: 2.2 = 220 ms, 1.8 = 180 ms, 1.6 = 160 ms

hl.config({ animations = { enabled = true } })

hl.curve("anura", { type = "bezier", points = { {0.2, 0.8}, {0.2, 1.0} } })

hl.animation({ leaf = "windowsIn",        enabled = true, speed = 2.2, bezier = "anura", style = "popin 98%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.2, bezier = "anura", style = "popin 98%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 2.2, bezier = "anura" })
hl.animation({ leaf = "border",           enabled = true, speed = 1.6, bezier = "anura" })
hl.animation({ leaf = "fade",             enabled = true, speed = 2.2, bezier = "anura" })
hl.animation({ leaf = "fadeSwitch",       enabled = false })
hl.animation({ leaf = "layers",           enabled = true, speed = 1.8, bezier = "anura", style = "popin 98%" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 2.2, bezier = "anura", style = "slidefade 10%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.2, bezier = "anura", style = "fade" })
