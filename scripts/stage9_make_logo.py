"""Regenerates the WILD FRAME logo SVGs (run from the repo root)."""
import math
GOLD = "#D9C59C"
def blades(cx, cy, h, n=6, rot=-15):
    v = [(cx + h * math.cos(math.radians(rot + i * 60)), cy + h * math.sin(math.radians(rot + i * 60))) for i in range(n)]
    out = []
    for i in range(n):
        ax, ay = v[i - 1]; bx, by = v[i]
        ex, ey = bx + (bx - ax) * 6, by + (by - ay) * 6
        out.append(f"M{ax:.1f} {ay:.1f} L{ex:.1f} {ey:.1f}")
    return " ".join(out)

def body_path():
    return ("M40 168 L40 64 Q40 56 48 56 L48 47 Q48 44 51 44 L69 44 Q72 44 72 47 L72 56 L86 56 L96 38 Q98 35 102 35 "
            "L138 35 Q142 35 144 38 L154 56 L192 56 Q200 56 200 64 L200 168 Q200 196 176 214 L120 252 L64 214 Q40 196 40 168 Z")
def outer_path():
    return ("M40 88 Q26 90 26 102 L26 176 Q26 210 58 230 L120 270 L182 230 Q214 210 214 176 L214 102 Q214 90 200 88")
def brackets():
    s = 14; pts = [(56, 74, 1, 1), (184, 74, -1, 1), (56, 166, 1, -1), (184, 166, -1, -1)]
    return " ".join(f"M{x} {y + dy * s} L{x} {y} L{x + dx * s} {y}" for x, y, dx, dy in pts)
def mountains():
    return ("M50 200 L86 176 L96 186 L120 156 L142 180 L156 168 L190 200 "
            "M120 156 L116 170 L127 181 L113 193 L119 205 "
            "M156 168 L154 184 L162 194")
def ground():
    return "M58 208 Q96 192 138 200 Q164 206 182 204"

def svg(variant):
    sw = 3.6 if variant != "compact" else 6.0
    parts = []
    if variant == "plaque":
        parts.append(f'<path d="{body_path()}" fill="#14211B" fill-opacity="0.82" stroke="none"/>')
    parts.append(f'<path d="{body_path()}"/>')
    if variant != "compact":
        parts.append(f'<path d="{outer_path()}"/>')
        parts.append(f'<path d="{brackets()}"/>')
    # aperture: outer ring with a gap at the bottom for the summit, inner ring + blades
    cx, cy = 120, 112
    r1 = 50 if variant != "compact" else 48
    gap = 16
    a0 = math.radians(90 + gap); a1 = math.radians(90 - gap)
    x0, y0 = cx + r1 * math.cos(a0), cy + r1 * math.sin(a0)
    x1, y1 = cx + r1 * math.cos(a1), cy + r1 * math.sin(a1)
    parts.append(f'<path d="M{x0:.1f} {y0:.1f} A{r1} {r1} 0 1 1 {x1:.1f} {y1:.1f}"/>')
    r2 = 39 if variant != "compact" else 34
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="{r2}"/>')
    parts.append(f'<clipPath id="ap"><circle cx="{cx}" cy="{cy}" r="{r2}"/></clipPath>')
    parts.append(f'<path clip-path="url(#ap)" d="{blades(cx, cy, r2 * 0.36 if variant != "compact" else r2 * 0.36)}"/>')
    if variant == "compact":
        parts.append('<path d="M50 200 L90 178 L120 163 L148 186 L160 176 L190 200"/>')
    else:
        parts.append(f'<path d="{mountains()}"/>')
        parts.append(f'<path d="{ground()}"/>')
    body = "\n  ".join(parts)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 280" width="240" height="280">\n'
            f'<g fill="none" stroke="{GOLD}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round">\n  {body}\n</g>\n</svg>\n')

for v in ["line", "plaque", "compact"]:
    s = svg(v)
    open(f"ui/frontend/art/logo/wild_frame_logo_{v}.svg", "w").write(s)


print("ok")
