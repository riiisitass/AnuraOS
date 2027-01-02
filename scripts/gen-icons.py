#!/usr/bin/env python3
"""Genera un sistema unificado de iconos squircle redondeados (256x256, 4x SS)
para AnuraOS y apps de terceros que desentonan (Heroic, Lutris, ROG, Sober,
reproductores, utilidades del sistema).

Usa la máscara alfa real de iso/anura-glass/icons/anura-archivos.png y la
paleta de assets/tokens/tokens.json. Guarda un PNG canónico por app en
iso/anura-glass/icons/ y copia la familia completa (incluidos los 4 iconos
insignia existentes) a shell/assets/icons/.
"""
from __future__ import annotations

import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
TOKENS_FILE = ROOT / "assets" / "tokens" / "tokens.json"
OUT_ISO = ROOT / "iso" / "anura-glass" / "icons"
OUT_SHELL = ROOT / "shell" / "assets" / "icons"
SIZE = 256
SS = 4
W = SIZE * SS


def make_squircle_mask(size: int) -> Image.Image:
    ref = OUT_ISO / "anura-archivos.png"
    if ref.exists():
        m = Image.open(ref).convert("RGBA").split()[3]
        return m.resize((size, size), Image.Resampling.LANCZOS)
    pad = int(round(size * 8 / 256))
    half = (size - 2 * pad) / 2.0
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    cx = cy = (size - 1) / 2.0
    d = ((np.abs((xx - cx) / half) ** 4.5) + (np.abs((yy - cy) / half) ** 4.5)) ** (1.0 / 4.5)
    return Image.fromarray((np.clip((1.0 - d) * half * 1.2 + 0.5, 0.0, 1.0) * 255).astype(np.uint8), mode="L")


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def make_bg(c_top: str, c_bot: str, c_glow: str, mask_ss: Image.Image) -> Image.Image:
    t = np.array(hex_rgb(c_top), dtype=np.float32)
    b = np.array(hex_rgb(c_bot), dtype=np.float32)
    g = np.array(hex_rgb(c_glow), dtype=np.float32)
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32) / float(W - 1)
    mix = np.clip(0.58 * yy + 0.42 * xx, 0.0, 1.0)[..., None]
    rgb = t * (1.0 - mix) + b * mix
    # Luz cenital suave arriba-izquierda (consistente con anura-archivos/tienda)
    dist = np.sqrt(((xx - 0.28) / 0.72) ** 2 + ((yy - 0.16) / 0.62) ** 2)
    glow = np.clip(1.0 - dist, 0.0, 1.0) ** 2.1
    rgb = rgb * (1.0 - glow[..., None] * 0.34) + g * (glow[..., None] * 0.34)
    # Viñeta inferior discreta
    vign = np.clip((yy - 0.60) / 0.40, 0.0, 1.0) ** 1.6
    rgb *= 1.0 - vign[..., None] * 0.18
    rng = np.random.default_rng(2027)
    rgb = np.clip(rgb + rng.uniform(-0.35, 0.35, rgb.shape), 0, 255).astype(np.uint8)
    base = Image.fromarray(np.dstack([rgb, np.array(mask_ss, dtype=np.uint8)]), mode="RGBA")
    # Canto interior especular 1px (4px en SS)
    inner = mask_ss.filter(ImageFilter.MinFilter(9))
    edge = np.clip(np.array(mask_ss, dtype=np.int16) - np.array(inner, dtype=np.int16), 0, 255).astype(np.float32)
    top_w = np.clip(1.18 - yy * 0.92, 0.18, 1.0)
    rim_a = np.clip(edge * top_w * 0.42, 0, 255).astype(np.uint8)
    rim = Image.fromarray(np.dstack([np.full((W, W, 3), 255, dtype=np.uint8), rim_a]), mode="RGBA")
    return Image.alpha_composite(base, rim)


def compose_glyph(bg: Image.Image, glyph: Image.Image, mask_ss: Image.Image) -> Image.Image:
    sh_a = glyph.split()[3].point(lambda v: int(v * 0.28))
    sh = Image.new("RGBA", (W, W), (6, 12, 24, 0))
    sh.putalpha(sh_a)
    sh = sh.filter(ImageFilter.GaussianBlur(22))
    off = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    off.paste(sh, (0, 14))
    out = Image.alpha_composite(bg, Image.alpha_composite(off, glyph))
    out.putalpha(mask_ss)
    return out.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


# Grilla óptica uniforme: área activa 240..784 (544px @ 1024px), trazo estándar ~44px.
F1 = (244, 249, 255, 242)   # relleno principal claro esmerilado
F2 = (224, 238, 255, 178)   # plano secundario
F3 = (204, 226, 255, 112)   # plano base translúcido
CUT = (15, 28, 52, 210)     # recorte/contraste interior
STROKE = 44


def g_sliders(d: ImageDraw.ImageDraw):
    for y, p in ((316, 0.36), (512, 0.68), (708, 0.48)):
        d.rounded_rectangle([244, y - 22, 780, y + 22], radius=22, fill=F3)
        kx = int(288 + (736 - 288) * p)
        d.rounded_rectangle([244, y - 22, kx, y + 22], radius=22, fill=F2)
        d.ellipse([kx - 54, y - 54, kx + 54, y + 54], fill=F1)


def g_clips(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([232, 272, 792, 752], radius=92, fill=F3, outline=F1, width=22)
    d.rounded_rectangle([278, 318, 746, 706], radius=58, fill=F2)
    d.polygon([(452, 412), (642, 512), (452, 612)], fill=F1)


def g_notes(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([272, 218, 752, 806], radius=76, fill=F1)
    for y, x2, a in ((352, 660, 115), (452, 612, 88), (548, 660, 88), (644, 540, 72)):
        d.rounded_rectangle([356, y, x2, y + 36], radius=18, fill=(14, 62, 56, a))


def g_heroic(d: ImageDraw.ImageDraw):
    d.polygon([(512, 206), (768, 298), (740, 574), (512, 818), (284, 574), (256, 298)], fill=F2)
    d.polygon([(512, 256), (718, 332), (696, 558), (512, 760), (328, 558), (306, 332)], fill=F1)
    d.polygon([(512, 344), (570, 398), (538, 590), (512, 662), (486, 590), (454, 398)], fill=CUT)


def g_lutris(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([232, 322, 792, 702], radius=156, fill=F2)
    d.rounded_rectangle([268, 358, 756, 666], radius=124, fill=F1)
    c = (72, 42, 12, 205)
    d.rounded_rectangle([364, 448, 408, 576], radius=14, fill=c)
    d.rounded_rectangle([322, 490, 450, 534], radius=14, fill=c)
    for bx, by in ((612, 466), (664, 512), (612, 558), (560, 512)):
        d.ellipse([bx - 21, by - 21, bx + 21, by + 21], fill=c)


def g_rog(d: ImageDraw.ImageDraw):
    d.arc([252, 252, 772, 772], start=135, end=405, fill=F3, width=52)
    d.arc([252, 252, 772, 772], start=135, end=330, fill=F1, width=52)
    ang = math.radians(-30)
    d.line([(512, 512), (512 + int(math.cos(ang) * 182), 512 + int(math.sin(ang) * 182))], fill=F1, width=36)
    d.ellipse([462, 462, 562, 562], fill=F1)
    d.rounded_rectangle([398, 678, 626, 722], radius=22, fill=F2)


def g_sober(d: ImageDraw.ImageDraw):
    # Cuadrado redondeado inclinado con corte central limpio (grilla squircle Sober/Roblox)
    tile = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    td = ImageDraw.Draw(tile, "RGBA")
    td.rounded_rectangle([292, 292, 732, 732], radius=76, fill=F1)
    td.rounded_rectangle([442, 442, 582, 582], radius=28, fill=(0, 0, 0, 0))
    rot = tile.rotate(14, resample=Image.Resampling.BICUBIC)
    d._image.alpha_composite(rot)


def g_play_circle(d: ImageDraw.ImageDraw):
    d.ellipse([238, 238, 786, 786], fill=F2)
    d.ellipse([282, 282, 742, 742], fill=F1)
    d.polygon([(452, 390), (662, 512), (452, 634)], fill=(38, 52, 122, 210))


def g_vlc(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([264, 686, 760, 766], radius=34, fill=F2)
    d.polygon([(468, 238), (556, 238), (690, 700), (334, 700)], fill=F1)
    c = (194, 78, 16, 210)
    d.polygon([(430, 366), (594, 366), (620, 454), (404, 454)], fill=c)
    d.polygon([(384, 528), (640, 528), (668, 620), (356, 620)], fill=c)


def g_music(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([404, 246, 706, 326], radius=28, fill=F1)
    d.rounded_rectangle([404, 266, 454, 660], radius=25, fill=F1)
    d.rounded_rectangle([656, 246, 706, 614], radius=25, fill=F1)
    d.ellipse([296, 574, 458, 720], fill=F1)
    d.ellipse([548, 530, 710, 676], fill=F1)


def g_spotify(d: ImageDraw.ImageDraw):
    d.ellipse([240, 240, 784, 784], fill=F3)
    d.arc([286, 338, 740, 768], start=210, end=330, fill=F1, width=48)
    d.arc([326, 434, 700, 796], start=212, end=328, fill=F1, width=42)
    d.arc([364, 524, 662, 816], start=214, end=326, fill=F1, width=36)


def g_obs(d: ImageDraw.ImageDraw):
    d.ellipse([242, 242, 782, 782], fill=F3, outline=F1, width=28)
    for k in range(3):
        a = math.radians(-90 + k * 120)
        cx, cy = 512 + int(math.cos(a) * 116), 512 + int(math.sin(a) * 116)
        d.ellipse([cx - 102, cy - 102, cx + 102, cy + 102], fill=F2)
    d.ellipse([442, 442, 582, 582], fill=F1)


def g_bottles(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([430, 228, 594, 294], radius=24, fill=F1)
    d.rounded_rectangle([450, 288, 574, 378], radius=16, fill=F2)
    d.rounded_rectangle([322, 368, 702, 796], radius=104, fill=F2, outline=F1, width=20)
    d.rounded_rectangle([360, 522, 664, 758], radius=70, fill=F1)


def g_prism(d: ImageDraw.ImageDraw):
    d.polygon([(512, 226), (788, 738), (236, 738)], fill=F2)
    d.polygon([(512, 226), (788, 738), (512, 738)], fill=F1)
    d.polygon([(512, 372), (668, 676), (356, 676)], fill=F3)


def g_proton(d: ImageDraw.ImageDraw):
    for ang in (-35, 35, 90):
        orb = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        od = ImageDraw.Draw(orb, "RGBA")
        od.ellipse([236, 396, 788, 628], outline=F2, width=32)
        d._image.alpha_composite(orb.rotate(ang, resample=Image.Resampling.BICUBIC))
    d.ellipse([454, 454, 570, 570], fill=F1)


def g_btrfs(d: ImageDraw.ImageDraw):
    d.arc([260, 260, 764, 764], start=-48, end=228, fill=F1, width=50)
    d.polygon([(630, 234), (762, 306), (662, 412)], fill=F1)
    d.line([(512, 378), (512, 524), (618, 590)], fill=F1, width=42)


def g_display(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([216, 260, 808, 650], radius=64, fill=F2, outline=F1, width=22)
    d.rounded_rectangle([272, 316, 752, 594], radius=32, fill=F3)
    d.rounded_rectangle([476, 650, 548, 736], radius=16, fill=F1)
    d.rounded_rectangle([362, 724, 662, 768], radius=22, fill=F1)


def g_satty(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([258, 258, 308, 714], radius=25, fill=F1)
    d.rounded_rectangle([258, 664, 714, 714], radius=25, fill=F1)
    d.rounded_rectangle([310, 310, 766, 360], radius=25, fill=F2)
    d.rounded_rectangle([716, 310, 766, 766], radius=25, fill=F2)
    d.line([(372, 652), (692, 332)], fill=F1, width=46)


def g_localsend(d: ImageDraw.ImageDraw):
    for r, w, a in ((284, 34, 140), (196, 34, 192), (108, 34, 240)):
        d.ellipse([512 - r, 512 - r, 512 + r, 512 + r], outline=(244, 249, 255, a), width=w)
    d.ellipse([468, 468, 556, 556], fill=F1)


def g_monitor(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([232, 260, 792, 764], radius=80, fill=F3, outline=F1, width=20)
    for x1, y1, x2, y2 in ((316, 558, 378, 694), (420, 462, 482, 694), (524, 512, 586, 694), (628, 368, 690, 694)):
        d.rounded_rectangle([x1, y1, x2, y2], radius=22, fill=F1)


def g_audio(d: ImageDraw.ImageDraw):
    d.polygon([(276, 446), (392, 446), (518, 320), (518, 704), (392, 578), (276, 578)], fill=F1)
    d.arc([436, 384, 642, 640], start=-55, end=55, fill=F1, width=38)
    d.arc([458, 308, 746, 716], start=-55, end=55, fill=F2, width=36)


def g_network(d: ImageDraw.ImageDraw):
    d.arc([232, 330, 792, 890], start=218, end=322, fill=F2, width=STROKE)
    d.arc([316, 414, 708, 806], start=218, end=322, fill=F1, width=STROKE)
    d.arc([398, 496, 626, 724], start=218, end=322, fill=F1, width=STROKE)
    d.ellipse([462, 666, 562, 766], fill=F1)


def g_disks(d: ImageDraw.ImageDraw):
    d.pieslice([252, 252, 772, 772], start=0, end=360, fill=F3)
    d.pieslice([252, 252, 772, 772], start=-90, end=140, fill=F1)
    d.pieslice([268, 236, 788, 756], start=148, end=258, fill=F2)
    d.ellipse([410, 410, 614, 614], fill=(18, 78, 120, 210))


def g_archive(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([248, 248, 776, 776], radius=94, fill=F2, outline=F1, width=20)
    for y in range(296, 552, 62):
        dx = 0 if (y // 62) % 2 == 0 else 42
        d.rounded_rectangle([466 + dx, y, 518 + dx, y + 38], radius=10, fill=F1)
    d.rounded_rectangle([456, 560, 568, 672], radius=24, fill=F1)
    d.rounded_rectangle([488, 614, 536, 646], radius=10, fill=(30, 62, 108, 200))


def g_flatseal(d: ImageDraw.ImageDraw):
    d.polygon([(512, 224), (754, 314), (728, 568), (512, 798), (296, 568), (270, 314)], fill=F2)
    d.rounded_rectangle([418, 488, 606, 636], radius=28, fill=F1)
    d.arc([448, 396, 576, 536], start=180, end=360, fill=F1, width=36)


def g_printer(d: ImageDraw.ImageDraw):
    d.rounded_rectangle([344, 244, 680, 408], radius=28, fill=F2)
    d.rounded_rectangle([240, 392, 784, 646], radius=58, fill=F1)
    d.rounded_rectangle([344, 562, 680, 772], radius=28, fill=F2, outline=F1, width=16)


def main():
    tok = json.loads(TOKENS_FILE.read_text(encoding="utf-8"))
    acc = tok["accents"]  # azul, cian, esmeralda, ambar, rojo, pizarra
    blue, cyan, emerald, amber, red, slate = acc

    specs = [
        ("anura-personalizar", blue, "#1E40AF", "#93C5FD", g_sliders),
        ("anura-clips", "#2563EB", "#0E4A6F", "#67E8F9", g_clips),
        ("anura-notas", emerald, "#047857", "#6EE7B7", g_notes),
        ("anura-heroic", "#0EA5E9", "#1E3A8A", "#7DD3FC", g_heroic),
        ("anura-lutris", amber, "#B45309", "#FDE68A", g_lutris),
        ("anura-rog", red, "#991B1B", "#FCA5A5", g_rog),
        ("anura-sober", slate, "#1E293B", "#E2E8F0", g_sober),
        ("anura-video", "#6366F1", "#312E81", "#A5B4FC", g_play_circle),
        ("anura-vlc", "#F97316", "#C2410C", "#FDBA74", g_vlc),
        ("anura-music", emerald, "#065F46", "#6EE7B7", g_music),
        ("anura-spotify", "#10B981", "#047857", "#A7F3D0", g_spotify),
        ("anura-obs", "#334155", "#0F172A", "#93C5FD", g_obs),
        ("anura-bottles", blue, "#0F766E", "#7DD3FC", g_bottles),
        ("anura-prism", "#8B5CF6", "#3730A3", "#DDD6FE", g_prism),
        ("anura-proton", cyan, "#1D4ED8", "#A5F3FC", g_proton),
        ("anura-btrfs", "#14B8A6", "#115E59", "#5EEAD4", g_btrfs),
        ("anura-displays", "#38BDF8", "#1D4ED8", "#BAE6FD", g_display),
        ("anura-satty", "#EC4899", "#9D174D", "#F9A8D4", g_satty),
        ("anura-localsend", cyan, "#0E7490", "#67E8F9", g_localsend),
        ("anura-monitor", "#475569", "#1E293B", "#93C5FD", g_monitor),
        ("anura-audio", "#8B5CF6", "#4C1D95", "#C4B5FD", g_audio),
        ("anura-network", "#2563EB", "#0E7490", "#60A5FA", g_network),
        ("anura-disks", "#0284C7", "#0F766E", "#7DD3FC", g_disks),
        ("anura-archive", slate, "#334155", "#CBD5E1", g_archive),
        ("anura-flatseal", "#475569", "#1E3A8A", "#93C5FD", g_flatseal),
        ("anura-printer", "#64748B", "#1E293B", "#CBD5E1", g_printer),
    ]

    OUT_ISO.mkdir(parents=True, exist_ok=True)
    OUT_SHELL.mkdir(parents=True, exist_ok=True)
    mask_ss = make_squircle_mask(W)

    for existing in ("anura-archivos.png", "anura-tienda.png", "anura-terminal.png", "anura-instalar.png"):
        src = OUT_ISO / existing
        if src.exists():
            shutil.copy2(src, OUT_SHELL / existing)

    for name, c_top, c_bot, c_glow, fn in specs:
        bg = make_bg(c_top, c_bot, c_glow, mask_ss)
        glyph = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        fn(ImageDraw.Draw(glyph, "RGBA"))
        final = compose_glyph(bg, glyph, mask_ss)
        final.save(OUT_ISO / f"{name}.png", format="PNG", optimize=True)
        final.save(OUT_SHELL / f"{name}.png", format="PNG", optimize=True)

    print(f"OK {len(specs)} iconos unificados + 4 insignia -> iso/anura-glass/icons/ y shell/assets/icons/")


if __name__ == "__main__":
    main()
