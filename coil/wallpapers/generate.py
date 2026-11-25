#!/usr/bin/env python3
"""Coil wallpaper generator — original black & white manga / Gentoo art.

Everything here is drawn procedurally with cairo (no external images), then
put through a monochrome "print" pass (grain + dithering) so the set shares
the look of a scanned manga page.

    python3 generate.py [OUT_DIR] [--w 2560 --h 1440] [--seed N] [--only NAME]
"""
import argparse, math, os, random
import cairo
from PIL import Image, ImageFilter, ImageOps, ImageChops

W, H = 2560, 1440
INK, PAPER = 0.02, 0.93          # near-black, off-white
GREY = (0.80, 0.80, 0.80)        # dither "light" tone, like the gentoo wall


# ── helpers ──────────────────────────────────────────────────────────────────
def surface():
    s = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    c = cairo.Context(s)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    return s, c

def fill_bg(c, v):
    c.set_source_rgb(v, v, v); c.paint()

def grey(c, v, a=1.0):
    c.set_source_rgba(v, v, v, a)

def to_pil(s):
    s.flush()
    img = Image.frombuffer("RGBA", (W, H), bytes(s.get_data()), "raw", "BGRA", 0, 1)
    return img.convert("L")

def ink_stroke(c, pts, w0, w1, v=PAPER, jitter=0.0):
    """Tapered brush stroke through points (width w0 -> w1)."""
    n = len(pts)
    for i in range(n - 1):
        t = i / max(1, n - 2)
        c.set_line_width(max(0.4, w0 + (w1 - w0) * t))
        grey(c, v)
        x0, y0 = pts[i]; x1, y1 = pts[i + 1]
        c.move_to(x0 + random.uniform(-jitter, jitter), y0 + random.uniform(-jitter, jitter))
        c.line_to(x1, y1)
        c.stroke()

def bezier_pts(p0, p1, p2, p3, n=60):
    out = []
    for i in range(n + 1):
        t = i / n; u = 1 - t
        out.append((u**3*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t**3*p3[0],
                    u**3*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t**3*p3[1]))
    return out

def halftone(c, x0, y0, x1, y1, tone, step=10, v=PAPER, angle=math.radians(45)):
    """Screentone dots; tone(x, y) -> 0..1 dot coverage."""
    c.save(); grey(c, v)
    ca, sa = math.cos(angle), math.sin(angle)
    span = int(max(x1 - x0, y1 - y0) * 1.5)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    for i in range(-span // step, span // step):
        for j in range(-span // step, span // step):
            u, w = i * step, j * step
            x = cx + u * ca - w * sa; y = cy + u * sa + w * ca
            if x < x0 or x > x1 or y < y0 or y > y1: continue
            r = tone(x, y)
            if r > 0.02:
                c.arc(x, y, r * step * 0.62, 0, 2 * math.pi); c.fill()
    c.restore()

def hatch(c, x0, y0, x1, y1, angle, gap, v=PAPER, width=1.2, mask=None, wobble=1.5):
    """Scratchy parallel hatching, optionally only where mask(x,y) is True."""
    c.save(); grey(c, v); c.set_line_width(width)
    dx, dy = math.cos(angle), math.sin(angle)
    nx, ny = -dy, dx
    diag = math.hypot(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    k = -diag / 2
    while k < diag / 2:
        px, py = cx + nx * k, cy + ny * k
        seg = []
        t = -diag / 2
        while t < diag / 2:
            x, y = px + dx * t, py + dy * t
            inside = x0 <= x <= x1 and y0 <= y <= y1 and (mask is None or mask(x, y))
            if inside: seg.append((x + random.uniform(-wobble, wobble), y + random.uniform(-wobble, wobble)))
            elif seg:
                if len(seg) > 2:
                    c.move_to(*seg[0]); [c.line_to(*p) for p in seg[1:]]; c.stroke()
                seg = []
            t += 14
        if len(seg) > 2:
            c.move_to(*seg[0]); [c.line_to(*p) for p in seg[1:]]; c.stroke()
        k += gap * random.uniform(0.8, 1.25)
    c.restore()

def splatter(c, x, y, n, spread, rmax, v=PAPER):
    grey(c, v)
    for _ in range(n):
        a = random.uniform(0, 2 * math.pi); d = abs(random.gauss(0, spread))
        r = max(0.6, rmax * math.exp(-d / spread) * random.uniform(0.2, 1))
        c.arc(x + math.cos(a) * d, y + math.sin(a) * d, r, 0, 2 * math.pi); c.fill()

def text(c, s, x, y, size, v=PAPER, weight=cairo.FONT_WEIGHT_BOLD, family="JetBrains Mono", spacing=0, a=1.0):
    c.save()
    c.select_font_face(family, cairo.FONT_SLANT_NORMAL, weight)
    c.set_font_size(size); grey(c, v, a)
    cx = x
    for ch in s:
        c.move_to(cx, y); c.show_text(ch)
        cx += c.text_extents(ch).x_advance + spacing
    c.restore()

def gentoo_path(c, cx, cy, s, rot=-0.08):
    """Original approximation of the Gentoo 'g' mark (unit-ish coords)."""
    c.save(); c.translate(cx, cy); c.rotate(rot); c.scale(s, s)
    c.move_to(-0.62, -0.18)
    c.curve_to(-0.62, -0.58, -0.18, -0.74, 0.22, -0.64)
    c.curve_to(0.62, -0.54, 0.86, -0.26, 0.78, 0.02)
    c.curve_to(0.70, 0.32, 0.26, 0.56, -0.56, 0.74)
    c.curve_to(-0.34, 0.50, -0.06, 0.34, 0.04, 0.22)
    c.curve_to(-0.26, 0.26, -0.62, 0.12, -0.62, -0.18)
    c.close_path()
    c.restore()

def gentoo_hole(c, cx, cy, s, rot=-0.08):
    c.save(); c.translate(cx, cy); c.rotate(rot); c.scale(s, s)
    c.translate(0.20, -0.26); c.rotate(-0.35); c.scale(0.18, 0.12)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()


# ── print pass: grain + dither, like a scanned manga page ───────────────────
def print_pass(img, dither=0.55, grain=10, light=205, blur=0.6):
    """Blend the clean render with a 1-bit dithered copy for that printed grain."""
    if blur: img = img.filter(ImageFilter.GaussianBlur(blur))
    if grain:
        # gaussian noise centred on 128 -> add (noise - 128) so blacks stay black-ish
        noise = Image.effect_noise((W, H), grain).convert("L")
        img = ImageChops.add(img, noise, scale=1.0, offset=-128)
    d = img.convert("1", dither=Image.Dither.FLOYDSTEINBERG).convert("L")
    d = d.point(lambda p: light if p > 0 else 8)
    clean = img.point(lambda p: int(8 + p * (light - 8) / 255))
    return Image.blend(clean, d, dither)


# ── wallpapers ───────────────────────────────────────────────────────────────
def w_gentoo_stipple():
    """Big extruded Gentoo mark, stippled, with screentone moons."""
    s, c = surface(); fill_bg(c, INK)
    cx, cy, sc = W * 0.36, H * 0.50, H * 0.42
    # extrusion: stacked outlines
    for i in range(26, 0, -1):
        gentoo_path(c, cx + i * 2.2, cy + i * 2.6, sc)
        grey(c, 0.10 + 0.02 * (i % 2)); c.fill_preserve()
        grey(c, 0.55, 0.35); c.set_line_width(1.4); c.stroke()
    # face
    gentoo_path(c, cx, cy, sc); grey(c, 0.12); c.fill()
    gentoo_path(c, cx, cy, sc); c.clip()
    halftone(c, cx - sc, cy - sc, cx + sc, cy + sc,
             lambda x, y: 0.25 + 0.55 * max(0, 1 - math.hypot(x - (cx - sc * .3), y - (cy - sc * .3)) / (sc * 1.4)),
             step=7, v=0.78)
    c.reset_clip()
    gentoo_path(c, cx, cy, sc); grey(c, PAPER); c.set_line_width(5); c.stroke()
    gentoo_hole(c, cx, cy, sc); grey(c, INK); c.fill_preserve(); grey(c, PAPER); c.set_line_width(4); c.stroke()
    gentoo_hole(c, cx + 6, cy + 4, sc * 0.92); grey(c, 0.6); c.set_line_width(2); c.stroke()
    # moons
    for (mx, my, mr) in [(W * .72, H * .26, 120), (W * .80, H * .44, 58), (W * .67, H * .52, 34)]:
        c.arc(mx, my, mr, 0, 2 * math.pi); grey(c, INK); c.fill()
        halftone(c, mx - mr, my - mr, mx + mr, my + mr,
                 lambda x, y, mx=mx, my=my, mr=mr: 0.9 if math.hypot(x - mx, y - my) < mr else 0,
                 step=6, v=0.85)
    text(c, "larry the cow was here", W * .70, H * .88, 26, v=0.35, weight=cairo.FONT_WEIGHT_NORMAL)
    return print_pass(to_pil(s), dither=0.7)

def w_one_eye():
    """A single manga eye staring out of hatched darkness, cracked skin."""
    s, c = surface(); fill_bg(c, INK)
    ex, ey = W * 0.58, H * 0.47
    # face plane hatching around the eye
    hatch(c, 0, 0, W, H, math.radians(-28), 13, v=0.32, width=1.3,
          mask=lambda x, y: math.hypot((x - ex) / 1.6, y - ey) < 720)
    hatch(c, 0, 0, W, H, math.radians(62), 19, v=0.22, width=1.1,
          mask=lambda x, y: math.hypot((x - ex) / 1.6, y - ey) < 520)
    # eye white (almond)
    def almond(c):
        c.move_to(ex - 470, ey + 20)
        c.curve_to(ex - 250, ey - 230, ex + 260, ey - 250, ex + 480, ey - 30)
        c.curve_to(ex + 260, ey + 170, ex - 230, ey + 180, ex - 470, ey + 20)
    almond(c); grey(c, PAPER); c.fill()
    # iris + pupil
    c.save(); almond(c); c.clip()
    c.arc(ex + 10, ey - 25, 165, 0, 2 * math.pi); grey(c, INK); c.fill()
    for k in range(90):  # iris striations
        a = 2 * math.pi * k / 90
        r0, r1 = 55, 160 + random.uniform(-8, 8)
        c.move_to(ex + 10 + math.cos(a) * r0, ey - 25 + math.sin(a) * r0)
        c.line_to(ex + 10 + math.cos(a) * r1, ey - 25 + math.sin(a) * r1)
        grey(c, 0.5, 0.6); c.set_line_width(1.6); c.stroke()
    c.arc(ex + 10, ey - 25, 58, 0, 2 * math.pi); grey(c, INK); c.fill()
    c.arc(ex + 10, ey - 25, 165, 0, 2 * math.pi); grey(c, PAPER); c.set_line_width(3); c.stroke()
    c.arc(ex + 60, ey - 80, 30, 0, 2 * math.pi); grey(c, PAPER); c.fill()       # catchlight
    c.arc(ex - 30, ey + 25, 11, 0, 2 * math.pi); grey(c, PAPER); c.fill()
    # upper-lid shadow
    for i in range(30):
        c.move_to(ex - 470, ey + 20 - i * 3)
        c.curve_to(ex - 250, ey - 230 + i * 4, ex + 260, ey - 250 + i * 4, ex + 480, ey - 30 - i * 2)
        grey(c, INK, 0.08); c.set_line_width(6); c.stroke()
    c.restore()
    # heavy lash line + lashes
    almond(c); grey(c, INK); c.set_line_width(16); c.stroke()
    for i in range(14):
        t = i / 13
        bx = ex - 430 + t * 880; by = ey - 120 - math.sin(t * math.pi) * 95
        ink_stroke(c, bezier_pts((bx, by), (bx + 30, by - 50), (bx + 70, by - 80), (bx + 110 + t * 40, by - 95 - t * 40), 12),
                   9, 1, v=0.8)
    # lower lid line + under-eye bags
    for k, off in enumerate((48, 82)):
        ink_stroke(c, bezier_pts((ex - 360, ey + 60 + off), (ex - 120, ey + 150 + off), (ex + 180, ey + 140 + off), (ex + 380, ey + 50 + off), 30),
                   4 - k, 0.5, v=0.6 - k * 0.2)
    # crack running out of the eye
    x, y = ex + 470, ey - 20
    grey(c, PAPER)
    for i in range(16):
        nx_, ny_ = x + random.uniform(30, 75), y + random.uniform(-45, 55)
        c.set_line_width(max(1, 7 - i * 0.4)); c.move_to(x, y); c.line_to(nx_, ny_); c.stroke()
        if random.random() < 0.4:
            c.set_line_width(1.5); c.move_to(nx_, ny_); c.line_to(nx_ + random.uniform(10, 60), ny_ + random.uniform(-60, 60)); c.stroke()
        x, y = nx_, ny_
    # tear of ink
    ink_stroke(c, bezier_pts((ex - 120, ey + 120), (ex - 125, ey + 260), (ex - 105, ey + 380), (ex - 110, ey + 560), 40), 3, 14, v=INK)
    c.arc(ex - 110, ey + 575, 16, 0, 2 * math.pi); grey(c, INK); c.fill()
    splatter(c, ex - 110, ey + 640, 60, 60, 10, v=0.85)
    return print_pass(to_pil(s), dither=0.45)

def w_tendrils():
    """Segmented ink tendrils curling up from the bottom corner."""
    s, c = surface(); fill_bg(c, INK)
    random.seed(7)
    base = (W * 0.86, H * 1.05)
    specs = [((W * .55, H * .50), (W * .30, H * .20), (W * .42, H * .08)),
             ((W * .65, H * .30), (W * .60, H * .02), (W * .70, H * .12)),
             ((W * .95, H * .40), (W * .75, H * .10), (W * .88, H * .18)),
             ((W * .70, H * .70), (W * .40, H * .78), (W * .30, H * .55))]
    for k, (p1, p2, p3) in enumerate(specs):
        pts = bezier_pts(base, p1, p2, p3, 46)
        for i, (x, y) in enumerate(pts):
            t = i / (len(pts) - 1)
            r = 62 * (1 - t) + 9
            if i + 1 < len(pts):
                ang = math.atan2(pts[i + 1][1] - y, pts[i + 1][0] - x)
            # segment
            c.save(); c.translate(x, y); c.rotate(ang)
            c.scale(1.0, 1.0)
            c.arc(0, 0, r, 0, 2 * math.pi); grey(c, 0.08 + 0.05 * (i % 2)); c.fill_preserve()
            grey(c, PAPER); c.set_line_width(2.4); c.stroke()
            c.arc(-r * 0.15, -r * 0.25, r * 0.55, math.pi * 1.1, math.pi * 1.8); grey(c, 0.7); c.set_line_width(1.6); c.stroke()
            # spikes
            if i % 3 == 0 and t < 0.9:
                for sgn in (-1, 1):
                    c.move_to(0, sgn * r * 0.7)
                    c.line_to(r * 0.6, sgn * (r * 1.7 + 10)); c.line_to(r * 0.3, sgn * r * 0.6)
                    grey(c, PAPER); c.fill()
            c.restore()
    # speed lines from the base
    for i in range(220):
        a = random.uniform(math.pi * 1.0, math.pi * 1.5)
        r0 = random.uniform(300, 600); r1 = r0 + random.uniform(300, 1300)
        c.move_to(base[0] + math.cos(a) * r0, base[1] + math.sin(a) * r0)
        c.line_to(base[0] + math.cos(a) * r1, base[1] + math.sin(a) * r1)
        grey(c, 0.45, 0.25); c.set_line_width(random.uniform(0.6, 2.2)); c.stroke()
    splatter(c, W * .5, H * .4, 400, 500, 5, v=0.7)
    text(c, "HUNGER", W * 0.06, H * 0.88, 150, v=PAPER, spacing=26)
    text(c, "emerge --oneshot sys-apps/ghoul", W * 0.065, H * 0.93, 26, v=0.45, weight=cairo.FONT_WEIGHT_NORMAL)
    return print_pass(to_pil(s), dither=0.5)

def w_cracked_mask():
    """Cracked porcelain half-mask, one hollow eye, chains of ink."""
    s, c = surface(); fill_bg(c, INK)
    mx, my = W * 0.5, H * 0.52
    def mask_path():
        c.move_to(mx, my - 470)
        c.curve_to(mx + 300, my - 470, mx + 380, my - 150, mx + 350, my + 80)
        c.curve_to(mx + 320, my + 330, mx + 160, my + 470, mx, my + 500)
        c.curve_to(mx - 160, my + 470, mx - 320, my + 330, mx - 350, my + 80)
        c.curve_to(mx - 380, my - 150, mx - 300, my - 470, mx, my - 470)
    # glow
    for i in range(40, 0, -1):
        c.save(); c.translate(mx, my); c.scale(1 + i * 0.012, 1 + i * 0.012); c.translate(-mx, -my)
        mask_path(); grey(c, PAPER, 0.006); c.fill(); c.restore()
    mask_path(); grey(c, 0.85); c.fill()
    c.save(); mask_path(); c.clip()
    # shading: hatching on the right side only
    hatch(c, mx, my - 500, mx + 400, my + 520, math.radians(70), 9, v=INK, width=1.4)
    hatch(c, mx + 150, my - 500, mx + 400, my + 520, math.radians(-20), 12, v=INK, width=1.2)
    # left half broken away: dark, revealing halftone "skin"
    c.move_to(mx - 400, my - 520); c.line_to(mx - 60, my - 520)
    for k in range(14):
        c.line_to(mx - 60 + random.uniform(-70, 70), my - 520 + (k + 1) * 75)
    c.line_to(mx - 400, my + 560); c.close_path(); grey(c, 0.06); c.fill()
    halftone(c, mx - 400, my - 520, mx - 40, my + 560,
             lambda x, y: 0.15 + 0.35 * (1 - abs(y - my) / 600), step=9, v=0.5)
    c.restore()
    # eyes: right hollow, left one glowing
    for side, glow in ((1, False), (-1, True)):
        ex, ey = mx + side * 150, my - 90
        c.save(); c.translate(ex, ey); c.scale(1, 0.55)
        c.arc(0, 0, 95, 0, 2 * math.pi); c.restore()
        grey(c, INK); c.fill()
        if glow:
            for i in range(25, 0, -1):
                c.arc(ex, ey, 10 + i * 3, 0, 2 * math.pi); grey(c, PAPER, 0.035); c.fill()
            c.arc(ex, ey, 18, 0, 2 * math.pi); grey(c, 1.0); c.fill()
            c.arc(ex, ey, 7, 0, 2 * math.pi); grey(c, INK); c.fill()
    # stitched mouth
    ink_stroke(c, bezier_pts((mx - 140, my + 250), (mx - 50, my + 280), (mx + 60, my + 280), (mx + 150, my + 245), 30), 7, 7, v=INK)
    for k in range(9):
        x = mx - 120 + k * 32
        c.move_to(x, my + 225); c.line_to(x + 6, my + 300); grey(c, INK); c.set_line_width(4); c.stroke()
    # cracks
    grey(c, INK)
    for _ in range(6):
        x, y = mx + random.uniform(-50, 250), my + random.uniform(-400, 400)
        for i in range(9):
            nx_, ny_ = x + random.uniform(-60, 60), y + random.uniform(-70, 70)
            c.set_line_width(max(1, 4 - i * 0.4)); c.move_to(x, y); c.line_to(nx_, ny_); c.stroke(); x, y = nx_, ny_
    mask_path(); grey(c, PAPER); c.set_line_width(4); c.stroke()
    # drips + floating shards
    for k in range(7):
        x = mx - 300 + k * 95 + random.uniform(-20, 20)
        ink_stroke(c, [(x, my + 420 + k * 6), (x + 2, my + 520 + random.uniform(0, 200))], 10, 3, v=0.85)
    for _ in range(22):
        sx, sy = mx - random.uniform(380, 900), my + random.uniform(-500, 500)
        sz = random.uniform(10, 46)
        c.move_to(sx, sy); c.line_to(sx + sz, sy + sz * .3); c.line_to(sx + sz * .4, sy + sz); c.close_path()
        grey(c, 0.85); c.fill()
    text(c, "gentoo // stage3", W * 0.04, H * 0.06, 28, v=0.4, weight=cairo.FONT_WEIGHT_NORMAL)
    return print_pass(to_pil(s), dither=0.5)

def w_wires_moon():
    """Classic anime dusk: utility poles, power lines, huge screentone moon, lone figure."""
    s, c = surface()
    sky = cairo.LinearGradient(0, 0, 0, H)
    sky.add_color_stop_rgb(0, .03, .03, .03); sky.add_color_stop_rgb(0.75, .30, .30, .30); sky.add_color_stop_rgb(1, .40, .40, .40)
    c.set_source(sky); c.paint()
    mx, my, mr = W * 0.66, H * 0.40, 430
    c.arc(mx, my, mr, 0, 2 * math.pi); grey(c, 0.12); c.fill()
    halftone(c, mx - mr, my - mr, mx + mr, my + mr,
             lambda x, y: (0.95 - 0.5 * math.hypot(x - mx + 120, y - my + 120) / mr) if math.hypot(x - mx, y - my) < mr else 0,
             step=11, v=PAPER)
    # crater blots
    for _ in range(9):
        cx_, cy_ = mx + random.uniform(-260, 260), my + random.uniform(-260, 260)
        if math.hypot(cx_ - mx, cy_ - my) < mr - 90:
            c.arc(cx_, cy_, random.uniform(25, 70), 0, 2 * math.pi); grey(c, 0.12, 0.6); c.fill()
    # rooftops silhouette
    grey(c, 0.0)
    x = 0; c.move_to(0, H)
    while x < W:
        h = random.uniform(H * 0.12, H * 0.30); w = random.uniform(120, 300)
        c.line_to(x, H - h); c.line_to(x + w, H - h); x += w
    c.line_to(W, H); c.close_path(); c.fill()
    # poles
    poles = [(W * 0.18, H * 0.16), (W * 0.47, H * 0.08), (W * 0.93, H * 0.12)]
    for (px, top) in poles:
        c.rectangle(px - 9, top, 18, H - top); grey(c, 0.0); c.fill()
        for k, yy in enumerate((top + 40, top + 95)):
            c.rectangle(px - 90 + k * 15, yy, 180 - k * 30, 11); c.fill()
        c.rectangle(px + 9, top + 140, 26, 40); c.fill()  # transformer
    # sagging wires (light, so they read against the moon)
    for k in range(5):
        for a, b in zip(poles, poles[1:]):
            y0 = a[1] + 40 + k * 12; y1 = b[1] + 40 + k * 12
            sag = 120 + k * 15
            pts = bezier_pts((a[0], y0), (a[0] + (b[0] - a[0]) * .33, y0 + sag), (a[0] + (b[0] - a[0]) * .66, y1 + sag), (b[0], y1), 80)
            c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]
            grey(c, 0.55, 0.9); c.set_line_width(2.2); c.stroke()
    # lone figure on a roof edge, coat blowing
    fx, fy = W * 0.62, H - H * 0.30 + 2
    grey(c, 0.0)
    c.rectangle(fx - 260, fy, 520, H - fy); c.fill()
    c.move_to(fx - 16, fy); c.line_to(fx - 10, fy - 120); c.line_to(fx + 10, fy - 120); c.line_to(fx + 16, fy); c.fill()
    c.move_to(fx - 26, fy - 120); c.curve_to(fx - 30, fy - 200, fx + 30, fy - 200, fx + 26, fy - 120)
    c.line_to(fx + 90, fy - 70); c.line_to(fx + 40, fy - 95); c.line_to(fx + 110, fy - 40); c.line_to(fx + 20, fy - 80)
    c.close_path(); c.fill()
    c.arc(fx, fy - 215, 26, 0, 2 * math.pi); c.fill()
    # hair strands in the wind
    for i in range(7):
        ink_stroke(c, bezier_pts((fx + 10, fy - 230 + i * 5), (fx + 40, fy - 240 + i * 4), (fx + 60, fy - 225 + i * 6), (fx + 85 + i * 6, fy - 230 + i * 7), 10), 4, 0.5, v=0.0)
    # crows
    for _ in range(9):
        bx, by = random.uniform(W * .45, W * .9), random.uniform(H * .08, H * .45)
        sz = random.uniform(8, 20)
        c.move_to(bx - sz, by - sz * .3); c.curve_to(bx - sz * .5, by - sz * .6, bx - sz * .2, by - sz * .2, bx, by)
        c.curve_to(bx + sz * .2, by - sz * .2, bx + sz * .5, by - sz * .6, bx + sz, by - sz * .3)
        grey(c, 0.0); c.set_line_width(3); c.stroke()
    return print_pass(to_pil(s), dither=0.6)

def w_speedlines():
    """Light manga panel: radial speed lines bursting from a Gentoo mark."""
    s, c = surface(); fill_bg(c, PAPER)
    cx, cy = W * 0.5, H * 0.5
    for i in range(900):
        a = random.uniform(0, 2 * math.pi)
        r0 = random.uniform(260, 520); r1 = 2000
        w = random.uniform(0.8, 7)
        c.move_to(cx + math.cos(a) * r0, cy + math.sin(a) * r0)
        c.line_to(cx + math.cos(a - w / 3000) * r1, cy + math.sin(a - w / 3000) * r1)
        c.line_to(cx + math.cos(a + w / 3000) * r1, cy + math.sin(a + w / 3000) * r1)
        c.close_path(); grey(c, INK); c.fill()
    # burst flash
    c.arc(cx, cy, 300, 0, 2 * math.pi); grey(c, PAPER); c.fill()
    gentoo_path(c, cx + 10, cy + 12, 230); grey(c, INK); c.fill()
    gentoo_path(c, cx, cy, 230); grey(c, PAPER); c.fill_preserve(); grey(c, INK); c.set_line_width(8); c.stroke()
    gentoo_path(c, cx, cy, 230); c.clip()
    hatch(c, cx - 250, cy - 250, cx + 250, cy + 250, math.radians(35), 10, v=INK, width=1.6)
    c.reset_clip()
    gentoo_hole(c, cx, cy, 230); grey(c, PAPER); c.fill_preserve(); grey(c, INK); c.set_line_width(7); c.stroke()
    # sfx lettering
    c.save(); c.translate(W * 0.10, H * 0.30); c.rotate(-0.18)
    text(c, "COMPILE", 0, 0, 170, v=INK, spacing=10)
    c.restore()
    c.save(); c.translate(W * 0.66, H * 0.86); c.rotate(0.10)
    text(c, "-j$(nproc)", 0, 0, 90, v=INK)
    c.restore()
    return print_pass(to_pil(s), dither=0.35, light=225)

def w_rain():
    """Night rain, a streetlight cone and a figure with an umbrella."""
    s, c = surface(); fill_bg(c, INK)
    lx, ly = W * 0.30, H * 0.12
    # light cone
    c.move_to(lx - 30, ly + 30); c.line_to(lx - 520, H); c.line_to(lx + 520, H); c.line_to(lx + 30, ly + 30); c.close_path()
    g = cairo.LinearGradient(lx, ly, lx, H); g.add_color_stop_rgba(0, .9, .9, .9, .55); g.add_color_stop_rgba(1, .9, .9, .9, .05)
    c.set_source(g); c.fill()
    # lamp post
    c.rectangle(lx - 260, ly + 10, 14, H); grey(c, 0.0); c.fill()
    c.move_to(lx - 253, ly + 14); c.curve_to(lx - 250, ly - 60, lx - 40, ly - 60, lx, ly + 10); grey(c, 0.0); c.set_line_width(14); c.stroke()
    c.rectangle(lx - 40, ly + 5, 80, 26); c.fill()
    c.arc(lx, ly + 34, 18, 0, math.pi); grey(c, 1.0); c.fill()
    # figure + umbrella in the cone
    fx, fy = W * 0.30, H * 0.84
    grey(c, 0.0)
    c.move_to(fx - 28, fy); c.line_to(fx - 40, fy - 230); c.line_to(fx + 40, fy - 230); c.line_to(fx + 28, fy); c.fill()
    c.arc(fx, fy - 262, 30, 0, 2 * math.pi); c.fill()
    c.move_to(fx - 230, fy - 300); c.curve_to(fx - 200, fy - 470, fx + 200, fy - 470, fx + 230, fy - 300)
    for k in range(4):
        x0 = fx + 230 - k * 115
        c.curve_to(x0 - 20, fy - 330, x0 - 95, fy - 330, x0 - 115, fy - 300)
    c.close_path(); c.fill()
    c.move_to(fx, fy - 300); c.line_to(fx, fy - 140); c.set_line_width(5); c.stroke()
    # puddle reflection
    c.save(); c.translate(0, 2 * fy); c.scale(1, -1)
    c.move_to(fx - 28, fy); c.line_to(fx - 40, fy - 230); c.line_to(fx + 40, fy - 230); c.line_to(fx + 28, fy)
    c.restore(); grey(c, 0.25, 0.5); c.fill()
    # rain
    for i in range(2600):
        x, y = random.uniform(-200, W), random.uniform(-100, H)
        l = random.uniform(20, 70)
        in_light = abs(x - lx) < (y - ly) * 0.55 + 30 and y > ly
        grey(c, 0.95 if in_light else 0.35, random.uniform(0.3, 0.9))
        c.set_line_width(random.uniform(0.6, 1.8))
        c.move_to(x, y); c.line_to(x + l * 0.25, y + l); c.stroke()
    # splashes
    for _ in range(300):
        x = random.uniform(lx - 500, lx + 500); y = H - random.uniform(0, 60)
        c.arc(x, y, random.uniform(2, 8), math.pi, 2 * math.pi); grey(c, 0.8, 0.6); c.set_line_width(1.2); c.stroke()
    text(c, "it compiles in the rain", W * 0.62, H * 0.50, 54, v=0.75, weight=cairo.FONT_WEIGHT_NORMAL)
    text(c, "and nobody watches.", W * 0.62, H * 0.56, 54, v=0.45, weight=cairo.FONT_WEIGHT_NORMAL)
    return print_pass(to_pil(s), dither=0.55)

def w_terminal_glitch():
    """Gentoo typography: emerge output smeared into a glitch."""
    s, c = surface(); fill_bg(c, INK)
    lines = [">>> Emerging (1 of 1) sys-kernel/gentoo-sources", ">>> Compiling source in /var/tmp/portage",
             " * Applying patches ...                          [ ok ]", ">>> Installing (1 of 1) into live filesystem",
             " * Caching service dependencies ...              [ ok ]", "openrc: runlevel default reached",
             " * Starting coil ...                              [ ok ]"]
    for k in range(60):
        y = 60 + k * 23
        text(c, random.choice(lines), 60 + random.choice([0, 0, 0, 40, -30]), y, 18, v=random.uniform(0.18, 0.4), weight=cairo.FONT_WEIGHT_NORMAL)
    # huge word, sliced and offset
    word = "GENTOO"
    c.select_font_face("JetBrains Mono", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(420)
    ext = c.text_extents(word)
    bx, by = (W - ext.width) / 2 - ext.x_bearing, H * 0.62
    slices = 14
    for i in range(slices):
        y0 = by - ext.height + i * ext.height / slices - 10
        c.save(); c.rectangle(0, y0, W, ext.height / slices + 1); c.clip()
        off = random.choice([0, 0, 0, random.uniform(-90, 90)])
        c.move_to(bx + off, by); grey(c, PAPER); c.show_text(word)
        c.restore()
    # scanlines
    for y in range(0, H, 4):
        c.rectangle(0, y, W, 1.4); grey(c, 0.0, 0.35); c.fill()
    gentoo_path(c, W * 0.86, H * 0.20, 120); grey(c, PAPER); c.set_line_width(3); c.stroke()
    gentoo_hole(c, W * 0.86, H * 0.20, 120); c.stroke()
    text(c, "~amd64", W * 0.82, H * 0.32, 32, v=0.6)
    return print_pass(to_pil(s), dither=0.4)


ALL = {
    "gentoo-stipple": w_gentoo_stipple,
    "one-eye": w_one_eye,
    "tendrils": w_tendrils,
    "cracked-mask": w_cracked_mask,
    "wires-moon": w_wires_moon,
    "speedlines": w_speedlines,
    "rain": w_rain,
    "terminal-glitch": w_terminal_glitch,
}

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out", nargs="?", default=os.path.expanduser("~/Pictures/Wallpapers"))
    ap.add_argument("--w", type=int, default=2560)
    ap.add_argument("--h", type=int, default=1440)
    ap.add_argument("--seed", type=int, default=1312)
    ap.add_argument("--only", default=None)
    a = ap.parse_args()
    W, H = a.w, a.h
    os.makedirs(a.out, exist_ok=True)
    for name, fn in ALL.items():
        if a.only and a.only != name: continue
        random.seed(f"{a.seed}-{name}")
        img = fn()
        path = os.path.join(a.out, f"coil-{name}.png")
        img.save(path, optimize=True)
        print("wrote", path)
