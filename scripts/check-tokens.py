#!/usr/bin/env python3
"""Valida los tokens de diseño de AnuraOS: contraste WCAG AA (>= 4.5:1) y consistencia de radios/motion."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS_PATH = ROOT / "assets" / "tokens" / "tokens.json"


def hex_to_rgb(h: str):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def rel_luma(rgb):
    def chan(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (chan(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(fg_hex: str, bg_hex: str) -> float:
    l1 = rel_luma(hex_to_rgb(fg_hex))
    l2 = rel_luma(hex_to_rgb(bg_hex))
    hi, lo = max(l1, l2), min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)


def blend(fg_hex: str, bg_hex: str, alpha: float) -> str:
    f = hex_to_rgb(fg_hex)
    b = hex_to_rgb(bg_hex)
    out = [round((f[i] * alpha + b[i] * (1 - alpha)) * 255) for i in range(3)]
    return "#{:02X}{:02X}{:02X}".format(*out)


def main():
    data = json.loads(TOKENS_PATH.read_text(encoding="utf-8"))
    errors = []

    for mode in ("dark", "light"):
        t = data["themes"][mode]
        glass_over_bg = blend(t["surfaceGlassHex"], t["bg"], t["glassAlpha"])
        # También probar sobre un fondo intermedio opuesto moderado (peor caso razonable)
        checks = [
            (f"{mode}: text sobre bg", t["text"], t["bg"], 4.5),
            (f"{mode}: text sobre bgElev", t["text"], t["bgElev"], 4.5),
            (f"{mode}: text sobre surfaceGlass", t["text"], glass_over_bg, 4.5),
            (f"{mode}: textMuted sobre bg", t["textMuted"], t["bg"], 4.5),
            (f"{mode}: textMuted sobre bgElev", t["textMuted"], t["bgElev"], 4.5),
            (f"{mode}: textMuted sobre surfaceGlass", t["textMuted"], glass_over_bg, 4.5),
            (f"{mode}: okText sobre surfaceGlass", t["okText"], glass_over_bg, 4.5),
            (f"{mode}: warnText sobre surfaceGlass", t["warnText"], glass_over_bg, 4.5),
            (f"{mode}: dangerText sobre surfaceGlass", t["dangerText"], glass_over_bg, 4.5),
            (f"{mode}: blanco sobre accentSolid", "#FFFFFF", t["accentSolid"], 4.5),
            (f"{mode}: blanco sobre dangerFill", "#FFFFFF", t["dangerFill"], 4.5),
        ]
        for label, fg, bg, min_ratio in checks:
            r = contrast(fg, bg)
            status = "OK " if r >= min_ratio else "ERR"
            print(f"[{status}] {label:42s} {fg} / {bg} = {r:.2f}:1 (min {min_ratio})")
            if r < min_ratio:
                errors.append(f"{label}: {r:.2f}:1 < {min_ratio}:1")

    # Validar escala de radios
    r = data["radiusPx"]
    expected = {"window": 14, "card": 16, "panel": 16, "control": 10, "pill": 999}
    if r != expected:
        errors.append(f"radiusPx mismatch: {r} != {expected}")
    else:
        print(f"[OK ] radiusPx consistente: {r}")

    # Validar targets >= 40px
    if data["chrome"]["hitSize"] < 40:
        errors.append(f"hitSize < 40px: {data['chrome']['hitSize']}")
    else:
        print(f"[OK ] hitSize accesible: {data['chrome']['hitSize']}px")

    # Validar duraciones
    m = data["motion"]
    if not (m["fastMs"] == 160 and m["flyoutMs"] == 180 and m["mediumMs"] == 220 and m["slowMs"] == 320):
        errors.append(f"motion durations unexpected: {m}")
    else:
        print(f"[OK ] motion consistente: {m}")

    if errors:
        print("\nERRORES:")
        for e in errors:
            print("  -", e)
        return 1
    print("\nTodos los tokens cumplen AA y las reglas de diseño.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
