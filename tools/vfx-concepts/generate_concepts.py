"""Render four VFX art-direction mockups for Boom Squad.

These are 2D concept boards (not in-engine screenshots) showing looks that can
be built in Roblox with ParticleEmitters, Beams, MeshParts, PointLights,
ScreenGui flashes, camera punch and screen shake.
"""

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont


W, H = 1600, 900
OUT_DIR = r"C:\Users\PIG_W\source\repos\BoomSquad\docs\vfx-concepts"
FONT_BOLD = r"C:\Windows\Fonts\tahomabd.ttf"
FONT_REG = r"C:\Windows\Fonts\tahoma.ttf"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REG, size)


def rgba_new() -> Image.Image:
    return Image.new("RGBA", (W, H), (0, 0, 0, 0))


def glow_new() -> Image.Image:
    return Image.new("RGB", (W, H), (0, 0, 0))


def vgrad(w: int, h: int, stops) -> Image.Image:
    ys = np.linspace(0.0, 1.0, h)
    ts = [s[0] for s in stops]
    cols = np.array([s[1] for s in stops], dtype=np.float32)
    out = np.empty((h, 3), dtype=np.float32)
    for c in range(3):
        out[:, c] = np.interp(ys, ts, cols[:, c])
    arr = np.repeat(out[:, None, :], w, axis=1)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def canvas_with_sea(sky_colors, sea_colors, horizon: int = 640) -> Image.Image:
    base = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    base.paste(vgrad(W, horizon, sky_colors), (0, 0))
    base.paste(vgrad(W, H - horizon, sea_colors), (0, horizon))
    return base


def box(cx: float, cy: float, rx: float, ry: float):
    return (cx - rx, cy - ry, cx + rx, cy + ry)


def star_points(cx, cy, outer, inner, n=16, rot=0.0, aspect=1.0):
    pts = []
    for i in range(n * 2):
        r = outer if i % 2 == 0 else inner
        a = rot + math.pi * i / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r * aspect))
    return pts


def sparkle_points(cx, cy, r, thin=0.16, rot=0.0):
    pts = []
    for i in range(8):
        a = rot + i * math.pi / 4
        rr = r if i % 2 == 0 else r * thin
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def bezier(p0, p1, p2, p3, n=110):
    pts = []
    for i in range(n):
        t = i / (n - 1)
        u = 1 - t
        x = u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def polyline(draw, pts, fill, width, round_at=(0, -1)):
    width = max(1, int(round(width)))
    draw.line(pts, fill=fill, width=width, joint="curve")
    for idx in round_at:
        x, y = pts[idx]
        r = width / 2.0
        draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def tapered(draw, pts, max_width, fill, min_width=1.0, profile_power=0.75, capped=True):
    n = len(pts)
    for i in range(n - 1):
        t = (i + 0.5) / (n - 1)
        w = min_width + (max_width - min_width) * (math.sin(math.pi * t) ** profile_power)
        draw.line([pts[i], pts[i + 1]], fill=fill, width=max(1, int(round(w))))
    if capped:
        for idx in (0, n - 1):
            x, y = pts[idx]
            r = min_width / 2.0
            draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def screen(base: Image.Image, layer: Image.Image) -> Image.Image:
    b = np.asarray(base.convert("RGB"), dtype=np.float32) / 255.0
    a = np.asarray(layer.convert("RGB"), dtype=np.float32) / 255.0
    out = 1.0 - (1.0 - b) * (1.0 - a)
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).convert("RGBA")


def vignette(img: Image.Image, strength=0.55, color=(0, 0, 0)) -> Image.Image:
    arr = np.asarray(img.convert("RGB"), dtype=np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    r = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    mask = np.clip((r - 0.62) / 0.72, 0.0, 1.0) ** 1.6 * strength
    c = np.array(color, dtype=np.float32)[None, None, :]
    arr = arr * (1 - mask[..., None]) + c * mask[..., None]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert("RGBA")


def grain(img: Image.Image, sigma=4.0, seed=7) -> Image.Image:
    rng = np.random.default_rng(seed)
    arr = np.asarray(img.convert("RGB"), dtype=np.float32)
    noise = rng.normal(0, sigma, (H, W, 1)).astype(np.float32)
    arr = np.clip(arr + noise, 0, 255)
    return Image.fromarray(arr.astype(np.uint8)).convert("RGBA")


def draw_pine(d, x, base, h, fill, outline=None, width=0):
    trunk_w = max(4, h * 0.07)
    d.rectangle((x - trunk_w, base - h * 0.2, x + trunk_w, base), fill=outline or fill)
    if outline:
        for k in range(3):
            cy = base - h * (0.22 + k * 0.2)
            hw = h * (0.28 - k * 0.055)
            pts = [(x, cy - h * 0.32), (x - hw, cy), (x + hw, cy)]
            d.polygon(pts, fill=fill, outline=outline)
            d.line([pts[0], pts[1], pts[2], pts[0]], fill=outline, width=width, joint="curve")
    else:
        for k in range(3):
            cy = base - h * (0.22 + k * 0.2)
            hw = h * (0.28 - k * 0.055)
            d.polygon([(x, cy - h * 0.32), (x - hw, cy), (x + hw, cy)], fill=fill)


def overlay_ui(img, code, title, thai, accent, page, palette):
    ov = rgba_new()
    d = ImageDraw.Draw(ov)
    d.rounded_rectangle((38, 32, 920, 214), radius=24, fill=(5, 9, 16, 205), outline=(255, 255, 255, 36), width=2)
    d.rounded_rectangle((62, 54, 72, 192), radius=5, fill=tuple(accent) + (255,))
    d.text((96, 49), f"BOOM SQUAD  /  VFX STYLE {code}", font=font(17, True), fill=tuple(accent) + (255,))
    d.text((94, 72), title, font=font(52, True), fill=(255, 255, 255, 255))
    d.text((96, 154), thai, font=font(24), fill=(228, 234, 242, 255))
    px, py = 800, 64
    for col in palette:
        d.ellipse((px - 10, py - 10, px + 10, py + 10), fill=tuple(col) + (255,), outline=(255, 255, 255, 90))
        px += 26
    note = "MOCKUP · Roblox: Particles + Beams + Lights + MeshParts"
    nf = font(18)
    tw = d.textlength(note, font=nf)
    x, y = W - 40 - tw, H - 52
    d.rounded_rectangle((x - 16, y - 8, x + tw + 16, y + 30), radius=12, fill=(5, 9, 16, 175))
    d.text((x, y), note, font=nf, fill=(228, 234, 242, 235))
    d.text((44, H - 50), f"{page} / 4", font=font(20, True), fill=(255, 255, 255, 205))
    img.alpha_composite(ov)
    return img


def add_comic_text(img, text, cx, cy, size, fill, stroke, angle, stroke_width=8):
    layer = Image.new("RGBA", (620, 260), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    f = font(size, True)
    d.text((310, 130), text, font=f, fill=fill, stroke_width=stroke_width, stroke_fill=stroke, anchor="mm")
    layer = layer.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)
    img.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))


# ---------------------------------------------------------------------------
# A — TOON POP
# ---------------------------------------------------------------------------
def style_toon():
    img = canvas_with_sea(
        [(0.0, (24, 140, 238)), (0.55, (82, 198, 250)), (1.0, (178, 240, 255))],
        [(0.0, (72, 190, 222)), (1.0, (25, 122, 190))],
    )
    d = ImageDraw.Draw(img)

    def cloud(cx, cy, s):
        for dx, dy, rx, ry in ((-1.1, 0.15, 0.8, 0.48), (-0.35, -0.25, 1.0, 0.72), (0.55, -0.05, 0.86, 0.52), (1.25, 0.18, 0.62, 0.4)):
            d.ellipse(box(cx + dx * s * 100, cy + dy * s * 100 + 10, rx * s * 100, ry * s * 100), fill=(186, 230, 252))
        for dx, dy, rx, ry in ((-1.1, 0.15, 0.8, 0.48), (-0.35, -0.25, 1.0, 0.72), (0.55, -0.05, 0.86, 0.52), (1.25, 0.18, 0.62, 0.4)):
            d.ellipse(box(cx + dx * s * 100, cy + dy * s * 100, rx * s * 100, ry * s * 100), fill=(252, 254, 255))

    cloud(1360, 330, 1.05)
    cloud(300, 305, 0.72)
    cloud(980, 230, 0.62)
    cloud(1540, 150, 0.6)

    # sea sparkles / waves
    for i in range(26):
        x = 80 + (i * 173) % 1480
        y = 672 + (i * 67) % 205
        d.arc((x, y, x + 96, y + 24), 200, 340, fill=(215, 252, 255, 210), width=4)

    # distant hills
    d.polygon([(0, 640), (240, 598), (430, 622), (650, 592), (900, 618), (1160, 588), (1400, 612), (1600, 590), (1600, 660), (0, 660)], fill=(32, 128, 174, 255))

    # floating island: rock underside first, then grass cap
    rock = [(28, 690), (150, 660), (330, 640), (520, 656), (700, 632), (900, 650), (1080, 624), (1280, 644), (1460, 626), (1574, 686), (1560, 790), (1370, 774), (1170, 808), (900, 790), (640, 822), (380, 788), (190, 802), (76, 764)]
    d.polygon(rock, fill=(158, 112, 70, 255), outline=(16, 36, 64, 255))
    d.line(rock + [rock[0]], fill=(16, 36, 64, 255), width=7, joint="curve")
    for poly in (
        [(150, 690), (360, 672), (520, 700), (360, 770), (190, 760)],
        [(520, 656), (760, 664), (900, 712), (720, 774), (560, 748)],
        [(900, 710), (1110, 664), (1320, 690), (1200, 750), (1020, 744)],
        [(1320, 690), (1520, 688), (1548, 752), (1400, 768)],
    ):
        d.polygon(poly, fill=(128, 88, 56, 255))
    grass = [(28, 690), (150, 660), (330, 640), (520, 656), (700, 632), (900, 650), (1080, 624), (1280, 644), (1460, 626), (1574, 686), (1520, 704), (1420, 694), (1300, 716), (1120, 696), (960, 716), (780, 700), (600, 722), (430, 702), (260, 722), (130, 704)]
    d.polygon(grass, fill=(88, 206, 94, 255))
    d.line(grass + [grass[0]], fill=(16, 36, 64, 255), width=7, joint="curve")

    for x, base, h in ((160, 678, 118), (250, 668, 148), (470, 676, 132), (1088, 664, 150), (1180, 660, 120), (1440, 666, 126)):
        draw_pine(d, x, base, h, (36, 148, 88, 255), outline=(16, 36, 64, 255), width=4)

    # Bold cartoon wind ribbons
    wind_curves = [
        ([(48, 368), (260, 262), (520, 420), (1080, 300)], 15),
        ([(36, 486), (250, 366), (520, 505), (1040, 420)], 13),
        ([(280, 294), (500, 320), (760, 372), (1140, 300)], 11),
    ]
    for pts, w in wind_curves:
        curve = bezier(*pts)
        polyline(d, curve, (16, 36, 64, 255), w + 9)
        polyline(d, curve, (250, 252, 255, 255), w)
        # little curl at the leading end
        x, y = curve[0]
        d.ellipse((x - 22, y - 20, x + 22, y + 20), outline=(16, 36, 64, 255), width=w + 9)
        d.ellipse((x - 22, y - 20, x + 22, y + 20), outline=(250, 252, 255, 255), width=w)

    cx, cy = 700, 512
    # shockwave ring with dark outline
    ring_box = box(cx, cy, 332, 216)
    d.ellipse(ring_box, outline=(16, 36, 64, 255), width=20)
    d.ellipse(ring_box, outline=(255, 232, 96, 255), width=10)

    # puffy comic smoke ring
    smoke = [(-190, 15, 98), (-128, -118, 102), (92, -144, 108), (205, -36, 108), (180, 96, 118), (28, 128, 122), (-126, 106, 112)]
    colors = [(222, 234, 244), (243, 248, 252), (206, 220, 234), (236, 243, 250), (210, 224, 238), (232, 240, 248), (218, 230, 240)]
    for (dx, dy, r), col in zip(smoke, colors):
        d.ellipse(box(cx + dx, cy + dy, r, r), fill=col + (255,), outline=(16, 36, 64, 255), width=8)

    # fireball: three hard-edged star layers
    d.polygon(star_points(cx, cy, 252, 148, 18, 0.12), fill=(255, 118, 34, 255), outline=(16, 36, 64, 255))
    d.line(star_points(cx, cy, 252, 148, 18, 0.12) + [star_points(cx, cy, 252, 148, 18, 0.12)[0]], fill=(16, 36, 64, 255), width=10, joint="curve")
    d.polygon(star_points(cx, cy, 188, 108, 16, 0.4), fill=(255, 196, 46, 255))
    d.polygon(star_points(cx, cy, 122, 72, 14, 0.1), fill=(255, 244, 140, 255))
    d.ellipse(box(cx, cy, 56, 56), fill=(255, 255, 255, 255))
    d.ellipse(box(cx - 15, cy - 16, 22, 22), fill=(255, 250, 220, 255))

    # flying comic sparks
    rng = random.Random(11)
    for i in range(14):
        a = i * math.tau / 14 + 0.18
        r0, r1 = 262 + (i % 3) * 15, 322 + (i % 4) * 18
        p0 = (cx + math.cos(a) * r0, cy + math.sin(a) * r0 * 0.72)
        p1 = (cx + math.cos(a) * r1, cy + math.sin(a) * r1 * 0.72)
        d.line([p0, p1], fill=(16, 36, 64, 255), width=13)
        d.line([p0, p1], fill=(255, 226, 88, 255), width=6)
        d.ellipse(box(p1[0], p1[1], 9, 9), fill=(255, 250, 190, 255), outline=(16, 36, 64, 255), width=3)

    # debris chunks
    for i in range(10):
        a = rng.uniform(0.1, math.pi - 0.1) * (1 if i % 2 else -1) + (math.pi if i % 2 else 0)
        r = rng.uniform(255, 390)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r * 0.78
        s = rng.uniform(12, 23)
        ang = rng.uniform(0, 3.14)
        pts = [(x + math.cos(ang + k * math.pi / 2) * s, y + math.sin(ang + k * math.pi / 2) * s) for k in range(4)]
        d.polygon(pts, fill=rng.choice([(180, 124, 74), (92, 196, 96), (255, 214, 88), (236, 240, 248)]), outline=(16, 36, 64, 255))

    add_comic_text(img, "ตูม!", 450, 338, 76, (255, 246, 150, 255), (16, 36, 64, 255), 10)

    # UFO — bright toy-like saucer with tractor beam
    beam = [(1215, 252), (1345, 252), (1500, 648), (1060, 648)]
    ov = rgba_new()
    bd = ImageDraw.Draw(ov)
    bd.polygon(beam, fill=(202, 255, 172, 70))
    bd.polygon([(1248, 258), (1312, 258), (1380, 648), (1175, 648)], fill=(244, 255, 222, 62))
    for k in range(5):
        y = 330 + k * 62
        bd.line([(1185, y), (1410, y)], fill=(244, 255, 222, 72), width=3)
    img.alpha_composite(ov)

    d = ImageDraw.Draw(img)
    # little glow under saucer
    d.ellipse(box(1278, 256, 86, 26), fill=(255, 238, 128, 120))
    # legs / lower hull
    d.ellipse(box(1280, 242, 148, 48), fill=(36, 158, 168, 255), outline=(16, 36, 64, 255), width=8)
    # dome
    d.ellipse(box(1280, 190, 68, 64), fill=(190, 248, 255, 255), outline=(16, 36, 64, 255), width=8)
    d.ellipse(box(1262, 168, 22, 16), fill=(255, 255, 255, 235))
    # main saucer
    d.ellipse(box(1280, 218, 188, 42), fill=(72, 224, 214, 255), outline=(16, 36, 64, 255), width=8)
    d.arc(box(1280, 218, 188, 42), 18, 162, fill=(255, 255, 255, 150), width=6)
    for i, col in enumerate([(255, 232, 86), (255, 112, 184), (255, 232, 86), (255, 112, 184)]):
        x = 1186 + i * 62
        d.ellipse(box(x, 238, 14, 14), fill=col + (255,), outline=(16, 36, 64, 255), width=4)
    d.line([(1280, 138), (1280, 112)], fill=(16, 36, 64, 255), width=6)
    d.ellipse(box(1280, 104, 11, 11), fill=(255, 112, 184, 255), outline=(16, 36, 64, 255), width=4)

    overlay_ui(img, "A", "TOON POP", "การ์ตูนสดใส · ขอบหนา · สีจัดเต็ม", (255, 184, 62), 1, [(255, 118, 34), (255, 226, 88), (72, 224, 214), (255, 112, 184), (130, 214, 255)])
    return img


# ---------------------------------------------------------------------------
# B — CINEMATIC STYLIZED
# ---------------------------------------------------------------------------
def style_cinematic():
    img = canvas_with_sea(
        [(0.0, (4, 11, 24)), (0.3, (12, 34, 60)), (0.58, (46, 58, 82)), (0.8, (150, 86, 76)), (1.0, (248, 150, 82))],
        [(0.0, (70, 58, 54)), (0.22, (22, 46, 58)), (1.0, (4, 16, 28))],
    )

    # sunset glow at the horizon
    gl = glow_new()
    g = ImageDraw.Draw(gl)
    g.ellipse(box(740, 640, 420, 130), fill=(120, 60, 24))
    g.ellipse(box(740, 640, 240, 70), fill=(230, 130, 56))
    gl = gl.filter(ImageFilter.GaussianBlur(70))
    img = screen(img, gl)

    # soft layered clouds
    cl = rgba_new()
    cd = ImageDraw.Draw(cl)
    for cx, cy, rx, ry, col in (
        (260, 250, 290, 78, (28, 38, 54, 150)),
        (620, 190, 340, 70, (25, 34, 50, 135)),
        (1350, 270, 260, 76, (34, 40, 58, 150)),
        (960, 430, 300, 48, (96, 70, 74, 80)),
        (1410, 510, 240, 42, (160, 92, 78, 80)),
        (160, 470, 240, 48, (58, 62, 84, 90)),
    ):
        cd.ellipse(box(cx, cy, rx, ry), fill=col)
        cd.ellipse(box(cx + rx * 0.3, cy - ry * 0.35, rx * 0.45, ry * 0.7), fill=col)
    img.alpha_composite(cl.filter(ImageFilter.GaussianBlur(26)))

    # warm reflections on the water
    refl = glow_new()
    rd = ImageDraw.Draw(refl)
    for i in range(26):
        y = 648 + i * 9
        w = 180 + i * 9 + (i % 3) * 30
        rd.line([(720 - w * 0.5, y), (720 + w * 0.5, y)], fill=(80 + i * 2, 44, 18), width=2 + (i % 2))
    img = screen(img, refl.filter(ImageFilter.GaussianBlur(7)))

    # island silhouette
    d = ImageDraw.Draw(img)
    island = [(28, 692), (160, 662), (330, 642), (520, 658), (700, 634), (900, 652), (1080, 626), (1280, 646), (1460, 628), (1574, 688), (1558, 790), (1370, 774), (1170, 808), (900, 790), (640, 822), (380, 788), (190, 802), (76, 764)]
    d.polygon(island, fill=(8, 19, 28, 255))
    grass = [(28, 692), (160, 662), (330, 642), (520, 658), (700, 634), (900, 652), (1080, 626), (1280, 646), (1460, 628), (1574, 688), (1520, 700), (1410, 686), (1300, 708), (1120, 688), (960, 710), (780, 692), (600, 714), (430, 694), (260, 714), (130, 696)]
    d.polygon(grass, fill=(16, 38, 34, 255))
    for x, base, h in ((160, 678, 118), (250, 668, 148), (470, 676, 132), (1088, 664, 150), (1180, 660, 120), (1440, 666, 126)):
        draw_pine(d, x, base, h, (7, 22, 26, 255))

    # thin luminous wind ribbons + drifting dust
    wind_glow = glow_new()
    wg = ImageDraw.Draw(wind_glow)
    curves = [
        ([(40, 372), (260, 262), (520, 420), (1120, 300)], 3),
        ([(30, 488), (260, 366), (520, 505), (1000, 420)], 2),
        ([(270, 300), (500, 320), (760, 372), (1160, 302)], 2),
    ]
    for pts, w in curves:
        curve = bezier(*pts)
        tapered(wg, curve, w + 2, (26, 70, 98), min_width=1)
    img = screen(img, wind_glow.filter(ImageFilter.GaussianBlur(5)))
    wind_layer = rgba_new()
    wd = ImageDraw.Draw(wind_layer)
    rng = random.Random(21)
    for pts, w in curves:
        curve = bezier(*pts)
        tapered(wd, curve, w + 1, (168, 214, 230, 72), min_width=1)
        for _ in range(7):
            idx = rng.randrange(8, len(curve) - 8)
            x, y = curve[idx]
            r = rng.uniform(1.5, 3.2)
            wd.ellipse(box(x + rng.uniform(-12, 12), y + rng.uniform(-16, 16), r, r), fill=(220, 236, 240, 90))
    img.alpha_composite(wind_layer.filter(ImageFilter.GaussianBlur(1.2)))

    cx, cy = 716, 512
    # big soft halo
    halo = glow_new()
    hd = ImageDraw.Draw(halo)
    hd.ellipse(box(cx, cy, 330, 300), fill=(86, 38, 12))
    hd.ellipse(box(cx, cy, 200, 185), fill=(190, 92, 26))
    img = screen(img, halo.filter(ImageFilter.GaussianBlur(95)))

    # god rays
    rays = glow_new()
    rdraw = ImageDraw.Draw(rays)
    for i in range(20):
        a = i * math.tau / 20 + 0.13
        half = 0.035 + (i % 3) * 0.015
        p1 = (cx + math.cos(a - half) * 560, cy + math.sin(a - half) * 390)
        p2 = (cx + math.cos(a + half) * 560, cy + math.sin(a + half) * 390)
        rdraw.polygon([(cx, cy), p1, p2], fill=(60, 32, 16))
    img = screen(img, rays.filter(ImageFilter.GaussianBlur(24)))

    # billowing smoke (two layers for depth)
    smoke = rgba_new()
    sd = ImageDraw.Draw(smoke)
    puffs = [
        (-260, 40, 120, (38, 36, 40, 175)), (-170, -115, 132, (48, 44, 46, 180)),
        (-30, -185, 130, (45, 43, 48, 175)), (122, -150, 142, (52, 46, 46, 175)),
        (238, -48, 132, (42, 38, 42, 170)), (222, 100, 150, (54, 48, 46, 180)),
        (55, 155, 150, (46, 42, 42, 165)), (-128, 130, 142, (56, 48, 44, 175)),
        (-300, -45, 90, (76, 58, 52, 95)), (290, 20, 96, (86, 62, 50, 90)),
        (-10, 10, 155, (118, 70, 48, 120)),
    ]
    for dx, dy, r, col in puffs:
        sd.ellipse(box(cx + dx, cy + dy, r, r * 0.9), fill=col)
    img.alpha_composite(smoke.filter(ImageFilter.GaussianBlur(22)))

    detail = rgba_new()
    dd = ImageDraw.Draw(detail)
    rng = random.Random(8)
    for _ in range(26):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(120, 250)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.8
        rr = rng.uniform(24, 54)
        c = (26, 24, 28, rng.randint(60, 105)) if y < cy else (40, 36, 36, rng.randint(55, 95))
        dd.ellipse(box(x, y, rr, rr * 0.85), fill=c)
    img.alpha_composite(detail.filter(ImageFilter.GaussianBlur(8)))

    # shockwave rings
    sw = glow_new()
    sd2 = ImageDraw.Draw(sw)
    sd2.ellipse(box(cx, cy, 365, 238), outline=(115, 166, 198), width=4)
    sd2.ellipse(box(cx, cy, 282, 184), outline=(115, 110, 90), width=2)
    img = screen(img, sw.filter(ImageFilter.GaussianBlur(6)))

    # fireball layers
    fire_outer = glow_new()
    fo = ImageDraw.Draw(fire_outer)
    fo.ellipse(box(cx - 8, cy + 12, 156, 142), fill=(116, 26, 8))
    for i in range(9):
        a = i * math.tau / 9 + 0.2
        fo.ellipse(box(cx + math.cos(a) * 100, cy + math.sin(a) * 82, 62, 70), fill=(140, 38, 10))
    img = screen(img, fire_outer.filter(ImageFilter.GaussianBlur(30)))

    fire_inner = glow_new()
    fi = ImageDraw.Draw(fire_inner)
    fi.ellipse(box(cx - 4, cy + 6, 112, 100), fill=(226, 82, 18))
    for i in range(7):
        a = i * math.tau / 7 + 0.5
        fi.ellipse(box(cx + math.cos(a) * 62, cy + math.sin(a) * 55, 38, 44), fill=(250, 102, 22))
    fi.ellipse(box(cx - 4, cy + 2, 64, 58), fill=(255, 164, 48))
    fi.ellipse(box(cx - 2, cy, 30, 28), fill=(255, 242, 205))
    img = screen(img, fire_inner.filter(ImageFilter.GaussianBlur(13)))

    # hot core + horizontal lens streak
    core = glow_new()
    cr = ImageDraw.Draw(core)
    cr.ellipse(box(cx, cy, 24, 22), fill=(255, 246, 226))
    cr.ellipse(box(cx, cy, 250, 14), fill=(90, 54, 26))
    img = screen(img, core.filter(ImageFilter.GaussianBlur(6)))

    # sparks & embers
    sparks = glow_new()
    sp = ImageDraw.Draw(sparks)
    rng = random.Random(33)
    for i in range(110):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(130, 430)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.72 + rng.uniform(-15, 35)
        rr = rng.uniform(1.2, 4.4)
        col = rng.choice([(255, 214, 120), (255, 150, 50), (255, 96, 30), (255, 236, 180)])
        if i % 3 == 0:
            ln = rng.uniform(8, 30)
            sp.line([(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln)], fill=col, width=max(1, int(rr)))
        else:
            sp.ellipse(box(x, y, rr, rr), fill=col)
    img = screen(img, sparks.filter(ImageFilter.GaussianBlur(2.2)))

    # debris silhouettes with warm rims
    deb = rgba_new()
    de = ImageDraw.Draw(deb)
    for i in range(12):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(250, 420)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.72 + 10
        s = rng.uniform(9, 22)
        ang = rng.uniform(0, 3.14)
        pts = [(x + math.cos(ang + k * 2.2) * s * (0.8 + 0.2 * k), y + math.sin(ang + k * 2.2) * s) for k in range(4)]
        de.polygon(pts, fill=(24, 22, 24, 255), outline=(158, 82, 36, 200))
    img.alpha_composite(deb)

    # ground dust skirt
    dust = rgba_new()
    du = ImageDraw.Draw(dust)
    for dx, dy, rx, ry in ((-260, 130, 130, 40), (-140, 146, 150, 48), (0, 150, 170, 52), (140, 144, 150, 46), (270, 128, 130, 40)):
        du.ellipse(box(cx + dx, cy + dy, rx, ry), fill=(124, 104, 86, 92))
    img.alpha_composite(dust.filter(ImageFilter.GaussianBlur(24)))

    # UFO — dark metal + cyan underglow
    beam_glow = glow_new()
    bg = ImageDraw.Draw(beam_glow)
    bg.polygon([(1210, 246), (1338, 246), (1470, 646), (1090, 646)], fill=(16, 62, 82))
    beam_glow = beam_glow.filter(ImageFilter.GaussianBlur(24))
    img = screen(img, beam_glow)

    beam = rgba_new()
    bm = ImageDraw.Draw(beam)
    bm.polygon([(1214, 250), (1334, 250), (1458, 644), (1104, 644)], fill=(126, 226, 244, 26))
    for i in range(6):
        x = 1218 + i * 22
        bm.line([(x, 256), (x - 40, 642)], fill=(170, 238, 250, 34), width=2)
    img.alpha_composite(beam.filter(ImageFilter.GaussianBlur(1.2)))

    # saucer glow + body
    d = ImageDraw.Draw(img)
    ug = glow_new()
    ud = ImageDraw.Draw(ug)
    ud.ellipse(box(1280, 228, 190, 38), fill=(28, 84, 104))
    img = screen(img, ug.filter(ImageFilter.GaussianBlur(20)))
    d = ImageDraw.Draw(img)
    d.ellipse(box(1280, 250, 142, 34), fill=(8, 14, 20, 255), outline=(48, 70, 84, 255), width=2)
    d.ellipse(box(1280, 222, 186, 38), fill=(15, 24, 34, 255), outline=(92, 124, 142, 255), width=2)
    d.arc(box(1280, 222, 186, 38), 190, 345, fill=(130, 168, 184, 220), width=3)
    d.ellipse(box(1280, 190, 68, 58), fill=(16, 62, 82, 255), outline=(126, 230, 244, 190), width=2)
    d.arc(box(1280, 190, 68, 58), 200, 320, fill=(200, 248, 255, 150), width=3)
    for i, col in enumerate([(90, 222, 240), (255, 170, 80), (90, 222, 240), (255, 170, 80)]):
        x = 1192 + i * 60
        d.ellipse(box(x, 238, 7, 7), fill=col + (255,))
    for i in range(6):
        x = 1210 + i * 28
        d.line([(x, 252), (x + (i - 2.5) * 7, 258)], fill=(52, 84, 100, 255), width=2)

    img = vignette(img, 0.55, (2, 4, 8))
    img = grain(img, 2.4, 9)
    overlay_ui(img, "B", "CINEMATIC STYLIZED", "ซีนีม่ามีมิติ · แสงเรือง · ควันนุ่มลึก (แนะนำ)", (255, 172, 92), 2, [(255, 132, 42), (255, 214, 128), (122, 206, 236), (92, 112, 140), (46, 34, 40)])
    return img


# ---------------------------------------------------------------------------
# C — ANIME ENERGY
# ---------------------------------------------------------------------------
def style_anime():
    img = canvas_with_sea(
        [(0.0, (9, 5, 36)), (0.45, (34, 12, 84)), (0.8, (112, 28, 112)), (1.0, (226, 80, 126))],
        [(0.0, (80, 30, 108)), (0.3, (42, 22, 88)), (1.0, (12, 8, 48))],
    )
    cx, cy = 716, 512

    # radial speed-line backdrop
    sl = rgba_new()
    sd = ImageDraw.Draw(sl)
    rng = random.Random(5)
    for i in range(110):
        a = rng.uniform(0, math.tau)
        r0 = rng.uniform(430, 620)
        r1 = 1500
        x0, y0 = cx + math.cos(a) * r0, cy + math.sin(a) * r0 * 0.75
        x1, y1 = cx + math.cos(a) * r1, cy + math.sin(a) * r1 * 0.75
        sd.line([(x0, y0), (x1, y1)], fill=(210, 196, 255, rng.randint(12, 34)), width=rng.choice([2, 3, 4, 6]))
    img.alpha_composite(sl)

    # horizon glow + sea glints
    hg = glow_new()
    hd = ImageDraw.Draw(hg)
    hd.ellipse(box(720, 648, 520, 90), fill=(120, 30, 120))
    hd.ellipse(box(720, 646, 250, 36), fill=(255, 90, 140))
    img = screen(img, hg.filter(ImageFilter.GaussianBlur(45)))

    d = ImageDraw.Draw(img)
    # silhouette island
    island = [(28, 692), (160, 662), (330, 642), (520, 658), (700, 634), (900, 652), (1080, 626), (1280, 646), (1460, 628), (1574, 688), (1558, 790), (1370, 774), (1170, 808), (900, 790), (640, 822), (380, 788), (190, 802), (76, 764)]
    d.polygon(island, fill=(18, 10, 52, 255))
    grass = [(28, 692), (160, 662), (330, 642), (520, 658), (700, 634), (900, 652), (1080, 626), (1280, 646), (1460, 628), (1574, 688), (1520, 700), (1410, 686), (1300, 708), (1120, 688), (960, 710), (780, 692), (600, 714), (430, 694), (260, 714), (130, 696)]
    d.polygon(grass, fill=(34, 20, 86, 255))
    d.line(grass, fill=(122, 228, 255, 200), width=3, joint="curve")
    for x, base, h in ((160, 678, 118), (250, 668, 148), (470, 676, 132), (1088, 664, 150), (1180, 660, 120), (1440, 666, 126)):
        draw_pine(d, x, base, h, (16, 10, 50, 255))
    # glowing sea streaks
    for i in range(22):
        x = 80 + (i * 197) % 1440
        y = 670 + (i * 61) % 210
        d.line([(x, y), (x + 70 + (i % 4) * 16, y)], fill=(128, 110, 230, 60), width=2)

    # crisp speed-line wind
    wind_glow = glow_new()
    wgd = ImageDraw.Draw(wind_glow)
    curves = [
        ([(40, 372), (260, 252), (520, 420), (1120, 298)], 5),
        ([(30, 488), (260, 356), (520, 505), (1000, 420)], 4),
        ([(270, 300), (500, 318), (760, 372), (1160, 300)], 3),
    ]
    for pts, w in curves:
        tapered(wgd, bezier(*pts), w + 3, (32, 130, 180), min_width=1)
    img = screen(img, wind_glow.filter(ImageFilter.GaussianBlur(6)))
    wl = rgba_new()
    wd = ImageDraw.Draw(wl)
    for pts, w in curves:
        curve = bezier(*pts)
        tapered(wd, curve, w + 5, (246, 252, 255, 225), min_width=1.5, profile_power=0.6)
        tapered(wd, [(x, y - 15) for x, y in curve[18:-18]], 2, (126, 238, 255, 150), min_width=1)
    img.alpha_composite(wl)
    # little sparkle accents on the wind
    d = ImageDraw.Draw(img)
    for x, y, r in ((308, 286, 15), (486, 322, 10), (980, 348, 16), (1090, 296, 9), (156, 470, 11)):
        d.polygon(sparkle_points(x, y, r, 0.16, 0.2), fill=(255, 252, 210, 255), outline=(28, 14, 64, 255))

    # layered energy burst
    # outer pink aura
    aura = glow_new()
    ad = ImageDraw.Draw(aura)
    ad.ellipse(box(cx, cy, 380, 290), fill=(200, 24, 130))
    img = screen(img, aura.filter(ImageFilter.GaussianBlur(85)))

    # outer shockwave ring (crisp, two passes)
    d = ImageDraw.Draw(img)
    d.ellipse(box(cx, cy, 360, 236), outline=(16, 8, 44, 255), width=12)
    d.ellipse(box(cx, cy, 360, 236), outline=(120, 244, 255, 255), width=5)
    d.ellipse(box(cx, cy, 298, 194), outline=(255, 255, 255, 170), width=2)

    # jagged outer star layers
    outer = star_points(cx, cy, 318, 150, 22, 0.06, 0.86)
    d.polygon(outer, fill=(255, 46, 144, 255))
    d.line(outer + [outer[0]], fill=(24, 10, 52, 255), width=8, joint="curve")
    mid = star_points(cx, cy, 246, 124, 20, 0.25, 0.86)
    d.polygon(mid, fill=(255, 150, 28, 255))
    d.line(mid + [mid[0]], fill=(255, 236, 160, 255), width=3, joint="curve")
    inner = star_points(cx, cy, 172, 96, 18, 0.42, 0.86)
    d.polygon(inner, fill=(255, 242, 106, 255))
    core = star_points(cx, cy, 100, 62, 16, 0.3, 0.86)
    d.polygon(core, fill=(255, 255, 255, 255))
    d.ellipse(box(cx, cy, 34, 34), fill=(138, 244, 255, 255))

    # anime lightning arcs
    ll = rgba_new()
    ld = ImageDraw.Draw(ll)
    for i in range(7):
        a = i * math.tau / 7 + 0.35
        pts = [(cx, cy)]
        for k in range(1, 6):
            r = 70 + k * 55 + rng.uniform(-10, 10)
            aa = a + rng.uniform(-0.11, 0.11)
            pts.append((cx + math.cos(aa) * r, cy + math.sin(aa) * r * 0.86))
        ld.line(pts, fill=(164, 246, 255, 235), width=4, joint="curve")
        ld.line(pts, fill=(255, 255, 255, 230), width=2, joint="curve")
    img.alpha_composite(ll)

    # star sparkles + shards
    d = ImageDraw.Draw(img)
    for x, y, r, col in (
        (420, 380, 34, (255, 244, 150)), (980, 320, 30, (150, 242, 255)), (1050, 560, 38, (255, 120, 194)),
        (360, 610, 28, (150, 242, 255)), (870, 700, 24, (255, 244, 150)), (600, 250, 22, (255, 120, 194)),
        (1120, 690, 20, (255, 244, 150)), (300, 520, 20, (255, 120, 194)),
    ):
        pts = sparkle_points(x, y, r, 0.14, 0.25)
        d.polygon(pts, fill=col + (255,), outline=(24, 10, 52, 255))
        d.line(pts + [pts[0]], fill=(24, 10, 52, 255), width=2, joint="curve")
    for i in range(14):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(250, 430)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r * 0.8
        s = rng.uniform(10, 22)
        pts = [(x, y - s), (x + s * 0.6, y + s * 0.4), (x - s * 0.7, y + s * 0.5)]
        d.polygon(pts, fill=(38, 16, 82, 255), outline=(130, 240, 255, 255))

    # UFO — bright energy saucer
    bgl = glow_new()
    bgd = ImageDraw.Draw(bgl)
    bgd.polygon([(1212, 250), (1340, 250), (1480, 650), (1080, 650)], fill=(15, 108, 140))
    bgd.ellipse(box(1280, 190, 74, 74), fill=(150, 40, 150))
    img = screen(img, bgl.filter(ImageFilter.GaussianBlur(26)))
    beam = rgba_new()
    bm = ImageDraw.Draw(beam)
    bm.polygon([(1212, 250), (1340, 250), (1468, 646), (1090, 646)], fill=(122, 238, 255, 42))
    bm.polygon([(1250, 255), (1310, 255), (1370, 646), (1170, 646)], fill=(255, 255, 255, 40))
    for i in range(5):
        bm.line([(1200 + i * 30, 262), (1110 + i * 55, 644)], fill=(190, 248, 255, 105), width=2)
        bm.line([(1290 + i * 15, 262), (1270 + i * 45, 644)], fill=(255, 160, 228, 75), width=2)
    img.alpha_composite(beam)
    d = ImageDraw.Draw(img)
    # saucer body: magenta hull, cyan rim, white outline
    d.ellipse(box(1280, 252, 146, 32), fill=(44, 18, 86, 255), outline=(28, 10, 60, 255), width=4)
    d.ellipse(box(1280, 224, 182, 36), fill=(255, 84, 182, 255), outline=(24, 10, 52, 255), width=7)
    d.arc(box(1280, 224, 182, 36), 190, 350, fill=(255, 220, 246, 255), width=4)
    d.ellipse(box(1280, 192, 64, 58), fill=(124, 244, 255, 255), outline=(24, 10, 52, 255), width=6)
    d.arc(box(1280, 192, 64, 58), 208, 315, fill=(255, 255, 255, 230), width=5)
    for i, col in enumerate([(255, 244, 150), (124, 244, 255), (255, 244, 150), (124, 244, 255)]):
        x = 1192 + i * 60
        d.ellipse(box(x, 240, 10, 10), fill=col + (255,), outline=(24, 10, 52, 255), width=3)
    d.polygon(sparkle_points(1280, 232, 275, 0.03, 0.3), fill=(210, 250, 255, 120))

    img = vignette(img, 0.40, (8, 4, 28))
    overlay_ui(img, "C", "ANIME ENERGY", "อนิเมะ · พลังงานคม · เส้นความเร็ว", (112, 240, 255), 3, [(255, 46, 144), (255, 150, 28), (255, 242, 106), (124, 244, 255), (62, 28, 128)])
    return img


# ---------------------------------------------------------------------------
# D — TACTICAL REALISM
# ---------------------------------------------------------------------------
def style_tactical():
    img = canvas_with_sea(
        [(0.0, (22, 32, 38)), (0.4, (60, 72, 76)), (0.72, (122, 114, 102)), (1.0, (178, 150, 116))],
        [(0.0, (64, 64, 58)), (0.24, (36, 48, 48)), (1.0, (9, 18, 20))],
    )
    # heavy overcast clouds
    cl = rgba_new()
    cd = ImageDraw.Draw(cl)
    rng = random.Random(17)
    for _ in range(30):
        x = rng.uniform(-100, W + 100)
        y = rng.uniform(40, 520)
        rx = rng.uniform(160, 360)
        ry = rng.uniform(36, 88)
        g = rng.randint(26, 68)
        alpha = rng.randint(70, 135)
        cd.ellipse(box(x, y, rx, ry), fill=(g + 6, g + 12, g + 14, alpha))
    img.alpha_composite(cl.filter(ImageFilter.GaussianBlur(30)))

    # hazy horizon
    hz = rgba_new()
    hd = ImageDraw.Draw(hz)
    hd.rectangle((0, 560, W, 700), fill=(146, 132, 112, 80))
    img.alpha_composite(hz.filter(ImageFilter.GaussianBlur(35)))
    img = grain(img, 1.8, 2)

    # island: faceted rocky diorama
    d = ImageDraw.Draw(img)
    island = [(28, 692), (160, 662), (330, 642), (520, 658), (700, 634), (900, 652), (1080, 626), (1280, 646), (1460, 628), (1574, 688), (1558, 790), (1370, 774), (1170, 808), (900, 790), (640, 822), (380, 788), (190, 802), (76, 764)]
    d.polygon(island, fill=(42, 42, 36, 255))
    for poly, col in (
        ([(28, 692), (160, 662), (330, 642), (300, 710), (100, 742)], (58, 54, 44)),
        ([(330, 642), (520, 658), (480, 742), (300, 710)], (48, 48, 40)),
        ([(520, 658), (700, 634), (730, 720), (560, 760), (480, 742)], (66, 58, 46)),
        ([(700, 634), (900, 652), (920, 738), (730, 720)], (54, 50, 42)),
        ([(900, 652), (1080, 626), (1080, 738), (920, 738)], (64, 56, 46)),
        ([(1080, 626), (1280, 646), (1310, 736), (1080, 738)], (46, 46, 40)),
        ([(1280, 646), (1460, 628), (1510, 736), (1310, 736)], (62, 56, 46)),
        ([(1460, 628), (1574, 688), (1558, 790), (1510, 736)], (40, 42, 38)),
        ([(300, 760), (700, 740), (900, 760), (1200, 744), (1500, 760), (1370, 774), (1170, 808), (900, 790), (640, 822), (380, 788)], (26, 28, 26)),
    ):
        d.polygon(poly, fill=col + (255,))
    grass = [(28, 692), (160, 662), (330, 642), (520, 658), (700, 634), (900, 652), (1080, 626), (1280, 646), (1460, 628), (1574, 688), (1520, 702), (1410, 688), (1300, 710), (1120, 690), (960, 712), (780, 694), (600, 716), (430, 696), (260, 716), (130, 698)]
    d.polygon(grass, fill=(58, 66, 42, 255))
    for x, base, h in ((160, 678, 118), (250, 668, 148), (470, 676, 132), (1088, 664, 150), (1180, 660, 120), (1440, 666, 126)):
        draw_pine(d, x, base, h, (26, 34, 24, 255))

    # subtle wind: dust streaks + ash
    wind = rgba_new()
    wd = ImageDraw.Draw(wind)
    curves = [
        ([(40, 372), (260, 262), (520, 420), (1120, 300)], 3),
        ([(30, 488), (260, 366), (520, 505), (1000, 420)], 2),
        ([(270, 300), (500, 320), (760, 372), (1160, 302)], 2),
    ]
    for pts, w in curves:
        curve = bezier(*pts)
        tapered(wd, curve, w + 3, (214, 204, 178, 42), min_width=1)
        tapered(wd, curve, w, (236, 226, 198, 54), min_width=1)
    for i in range(34):
        a = rng.uniform(0, math.tau)
        x = rng.uniform(40, 1160)
        y = rng.uniform(300, 520)
        r = rng.uniform(1.4, 3.2)
        wd.ellipse(box(x, y, r, r), fill=(206, 194, 168, rng.randint(35, 70)))
    img.alpha_composite(wind.filter(ImageFilter.GaussianBlur(1.8)))

    cx, cy = 716, 512
    # warm halo
    halo = glow_new()
    hd2 = ImageDraw.Draw(halo)
    hd2.ellipse(box(cx, cy, 250, 230), fill=(70, 34, 12))
    hd2.ellipse(box(cx, cy, 140, 132), fill=(160, 82, 28))
    img = screen(img, halo.filter(ImageFilter.GaussianBlur(80)))

    # rising smoke column — big dark body first
    smoke = rgba_new()
    sd = ImageDraw.Draw(smoke)
    puffs = [
        (-210, 70, 130, (34, 34, 32, 155)), (-110, -40, 140, (46, 44, 40, 160)),
        (-155, -190, 145, (52, 48, 42, 155)), (-90, -330, 120, (40, 38, 34, 140)),
        (20, -150, 160, (58, 52, 44, 150)), (75, -300, 125, (48, 44, 38, 135)),
        (185, -90, 140, (40, 38, 34, 150)), (215, 80, 142, (36, 34, 32, 150)),
        (60, 130, 165, (52, 46, 40, 145)), (-70, 170, 150, (40, 38, 34, 150)),
        (0, 20, 160, (112, 70, 42, 110)), (-40, -60, 130, (128, 76, 40, 80)),
    ]
    for dx, dy, r, col in puffs:
        sd.ellipse(box(cx + dx, cy + dy, r, r * 0.92), fill=col)
    img.alpha_composite(smoke.filter(ImageFilter.GaussianBlur(26)))

    # smoke detail & warm under-lighting
    detail = rgba_new()
    dd = ImageDraw.Draw(detail)
    for _ in range(40):
        dx = rng.gauss(-20, 160)
        dy = rng.gauss(-160, 170)
        rr = rng.uniform(22, 58)
        if dy < -60:
            col = (28, 28, 26, rng.randint(35, 80))
        else:
            col = (120, 76, 44, rng.randint(30, 68))
        dd.ellipse(box(cx + dx, cy + dy, rr, rr * 0.85), fill=col)
    img.alpha_composite(detail.filter(ImageFilter.GaussianBlur(10)))

    # faint shock ring
    sw = glow_new()
    swd = ImageDraw.Draw(sw)
    swd.ellipse(box(cx, cy, 335, 214), outline=(120, 108, 88), width=3)
    img = screen(img, sw.filter(ImageFilter.GaussianBlur(7)))

    # fireball & flash
    fire = glow_new()
    fd = ImageDraw.Draw(fire)
    fd.ellipse(box(cx - 6, cy + 10, 118, 104), fill=(150, 60, 18))
    for i in range(8):
        a = i * math.tau / 8 + 0.3
        fd.ellipse(box(cx + math.cos(a) * 66, cy + math.sin(a) * 58, 44, 48), fill=(204, 92, 24))
    fd.ellipse(box(cx - 3, cy + 6, 62, 56), fill=(255, 150, 42))
    fd.ellipse(box(cx - 2, cy + 4, 26, 24), fill=(255, 226, 160))
    img = screen(img, fire.filter(ImageFilter.GaussianBlur(16)))

    core = glow_new()
    cr = ImageDraw.Draw(core)
    cr.ellipse(box(cx, cy + 2, 16, 14), fill=(255, 246, 220))
    cr.ellipse(box(cx, cy + 2, 160, 8), fill=(80, 46, 20))
    img = screen(img, core.filter(ImageFilter.GaussianBlur(5)))

    # embers, ash and debris
    sparks = glow_new()
    sp = ImageDraw.Draw(sparks)
    for i in range(85):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(90, 360)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.72 + rng.uniform(-20, 30)
        rr = rng.uniform(1.0, 3.2)
        col = rng.choice([(255, 186, 96), (255, 132, 42), (224, 98, 30), (255, 222, 156)])
        if i % 4 == 0:
            ln = rng.uniform(6, 22)
            sp.line([(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln)], fill=col, width=max(1, int(rr)))
        else:
            sp.ellipse(box(x, y, rr, rr), fill=col)
    img = screen(img, sparks.filter(ImageFilter.GaussianBlur(2.0)))

    deb = rgba_new()
    de = ImageDraw.Draw(deb)
    for i in range(16):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(180, 420)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.72 + 15
        s = rng.uniform(9, 22)
        ang = rng.uniform(0, 3.14)
        pts = [(x + math.cos(ang + k * 2.1) * s * (0.8 + 0.2 * k), y + math.sin(ang + k * 2.1) * s) for k in range(4)]
        de.polygon(pts, fill=(26, 24, 22, 255), outline=(156, 88, 40, 145))
    img.alpha_composite(deb)

    # ground dust blast
    dust = rgba_new()
    du = ImageDraw.Draw(dust)
    for dx, dy, rx, ry, a in ((-260, 130, 130, 38, 80), (-140, 146, 150, 46, 95), (0, 150, 175, 52, 95), (140, 144, 150, 44, 90), (270, 128, 135, 38, 75)):
        du.ellipse(box(cx + dx, cy + dy, rx, ry), fill=(120, 104, 82, a))
    img.alpha_composite(dust.filter(ImageFilter.GaussianBlur(24)))

    # smoky trail rising
    trail = rgba_new()
    td = ImageDraw.Draw(trail)
    for i in range(12):
        t = i / 11
        td.ellipse(box(cx - 40 - t * 180, cy - 170 - t * 190, 70 - t * 30, 62 - t * 26), fill=(36, 34, 32, int(65 * (1 - t * 0.5))))
    img.alpha_composite(trail.filter(ImageFilter.GaussianBlur(16)))

    # UFO — gunmetal craft, thin red scanning beam
    bg = glow_new()
    bgd = ImageDraw.Draw(bg)
    bgd.polygon([(1226, 252), (1332, 252), (1428, 644), (1128, 644)], fill=(70, 22, 14))
    bgd.ellipse(box(1280, 190, 56, 56), fill=(100, 22, 18))
    img = screen(img, bg.filter(ImageFilter.GaussianBlur(22)))
    beam = rgba_new()
    bm = ImageDraw.Draw(beam)
    bm.polygon([(1228, 254), (1330, 254), (1422, 640), (1134, 640)], fill=(255, 120, 80, 20))
    for i in range(5):
        bm.line([(1238 + i * 16, 258), (1170 + i * 44, 640)], fill=(255, 146, 100, 32), width=2)
    img.alpha_composite(beam.filter(ImageFilter.GaussianBlur(1.5)))
    d = ImageDraw.Draw(img)
    d.ellipse(box(1280, 252, 138, 30), fill=(10, 14, 16, 255), outline=(70, 80, 86, 255), width=2)
    d.ellipse(box(1280, 224, 178, 36), fill=(34, 42, 46, 255), outline=(92, 104, 110, 255), width=2)
    d.arc(box(1280, 224, 178, 36), 190, 345, fill=(150, 162, 166, 220), width=3)
    d.ellipse(box(1280, 192, 62, 56), fill=(20, 30, 34, 255), outline=(104, 128, 136, 220), width=2)
    d.arc(box(1280, 192, 62, 56), 210, 318, fill=(172, 214, 228, 160), width=3)
    for i, col in enumerate([(255, 130, 90), (220, 70, 54), (255, 130, 90), (220, 70, 54)]):
        x = 1192 + i * 60
        d.ellipse(box(x, 240, 6, 6), fill=col + (255,))
    for i in range(8):
        x = 1198 + i * 21
        d.line([(x, 252), (x + (i - 3.5) * 6, 258)], fill=(74, 86, 92, 255), width=2)

    img = vignette(img, 0.68, (2, 4, 5))
    img = grain(img, 4.0, 13)
    overlay_ui(img, "D", "TACTICAL REALISM", "สมจริงโทนทหาร · ควันหนา · ฝุ่น/เถ้า", (206, 178, 122), 4, [(38, 42, 42), (98, 102, 94), (196, 150, 96), (245, 170, 86), (224, 228, 224)])
    return img


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    styles = [
        ("concept_A_toon_pop.png", style_toon),
        ("concept_B_cinematic_stylized.png", style_cinematic),
        ("concept_C_anime_energy.png", style_anime),
        ("concept_D_tactical_realism.png", style_tactical),
    ]
    for name, fn in styles:
        img = fn().convert("RGB")
        path = os.path.join(OUT_DIR, name)
        img.save(path, quality=95)
        print("saved", path, os.path.getsize(path))


if __name__ == "__main__":
    main()
