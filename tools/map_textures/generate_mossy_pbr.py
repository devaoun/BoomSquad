"""Generate the Style 4 Mossy PBR source textures for Boom Squad.

Run with the bundled Python (numpy + Pillow):
    python tools/map_textures/generate_mossy_pbr.py

Outputs 1024x1024 tileable Color / Normal / Roughness maps into
assets/map_textures/. These are source textures; upload them to Roblox and
put the resulting IDs in ReplicatedStorage/MossySurfaceStyle.luau.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "map_textures"
OUT.mkdir(parents=True, exist_ok=True)
N = 1024


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def spectral(rng, beta=1.7, fmin=1.0, fmax=24.0, aspect=1.0):
    white = rng.standard_normal((N, N)).astype(np.float32)
    F = np.fft.fft2(white)
    fy = np.fft.fftfreq(N)[:, None] * N
    fx = np.fft.fftfreq(N)[None, :] * N
    freq = np.sqrt((fx * aspect) ** 2 + fy ** 2)
    amp = np.zeros_like(freq)
    band = (freq >= fmin) & (freq <= fmax)
    amp[band] = 1.0 / np.maximum(freq[band], 1.0) ** beta
    img = np.real(np.fft.ifft2(F * amp)).astype(np.float32)
    img = (img - img.mean()) / (img.std() + 1e-6)
    return 0.5 + 0.5 * np.tanh(img * 0.85)


def mix(a, b, mask):
    if mask.ndim == 2:
        mask = mask[..., None]
    return a * (1.0 - mask) + b * mask


def height_to_normal(height, strength):
    h = height.astype(np.float32)
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / length, ny / length, nz / length], axis=-1)
    return np.clip(n * 0.5 + 0.5, 0, 1)


def save_rgb(arr, name):
    img = Image.fromarray(np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB")
    img.save(OUT / name, optimize=True)


def speck_layer(rng, count, radius=1.8, softness=1.0):
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = rng.integers(0, N, 2)
        r = rng.uniform(radius * 0.45, radius * 1.5)
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.ellipse((x + ox - r, y + oy - r, x + ox + r, y + oy + r), fill=int(rng.uniform(110, 220)))
    arr = np.asarray(img, dtype=np.float32) / 255.0
    if softness > 0:
        arr = np.asarray(
            Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(softness)),
            dtype=np.float32,
        ) / 255.0
    return arr


def make_turf():
    rng = np.random.default_rng(11)
    broad = spectral(rng, 1.8, 1, 10)
    clumps = spectral(rng, 1.2, 8, 52)
    fine = spectral(rng, 0.55, 38, 240, aspect=0.55)
    micro = spectral(rng, 0.15, 100, 420)
    speck = speck_layer(rng, 900, 1.7, 0.9)

    height = 0.35 * broad + 0.32 * clumps + 0.23 * fine + 0.10 * micro
    moss_mask = smoothstep(0.48, 0.72, broad * 0.55 + clumps * 0.45)
    dry_mask = smoothstep(0.62, 0.84, broad * 0.3 + spectral(rng, 1.4, 2, 20) * 0.7)
    soil_mask = smoothstep(0.68, 0.90, micro * 0.4 + clumps * 0.6)

    dark = hex_rgb("#355A32")
    mid = hex_rgb("#4E7E40")
    light = hex_rgb("#7BA256")
    dry = hex_rgb("#7A6F45")
    dirt = hex_rgb("#4D3B29")
    flower = hex_rgb("#D8DCA8")

    c = mix(dark, mid, smoothstep(0.32, 0.66, clumps))
    c = mix(c, light, moss_mask * 0.68)
    c = mix(c, dry, dry_mask * 0.22)
    c = mix(c, dirt, soil_mask * 0.48)
    c = mix(c, flower, np.clip(speck * 0.52, 0, 0.52))
    c *= (0.88 + 0.20 * clumps[..., None])
    c = np.clip(c, 0, 1)

    rough = 0.78 + 0.17 * (1.0 - moss_mask) - 0.09 * dry_mask + 0.035 * (micro - 0.5)
    rough = np.clip(rough, 0.62, 0.97)

    save_rgb(c, "mossy_turf_color.png")
    save_rgb(height_to_normal(height, 2.2), "mossy_turf_normal.png")
    save_rgb(np.repeat(rough[..., None], 3, axis=-1), "mossy_turf_roughness.png")


def make_soil():
    rng = np.random.default_rng(22)
    lumps = spectral(rng, 1.7, 1, 14)
    crumbs = spectral(rng, 1.0, 14, 85)
    cracks = spectral(rng, 0.6, 45, 220, aspect=1.6)
    ridge = 1.0 - np.abs(2.0 * spectral(rng, 1.3, 5, 65) - 1.0)
    grit = spectral(rng, 0.2, 120, 450)
    pebbles = speck_layer(rng, 420, 3.2, 1.0)
    moss_flecks = smoothstep(0.74, 0.93, spectral(rng, 1.3, 6, 34)) * smoothstep(0.45, 0.75, lumps)

    height = 0.30 * lumps + 0.24 * crumbs + 0.22 * (ridge ** 1.5) + 0.18 * (1.0 - cracks) + 0.06 * grit
    base = hex_rgb("#3B2B20")
    mid = hex_rgb("#60442F")
    warm = hex_rgb("#805B3B")
    crack_col = hex_rgb("#251C16")
    pebble_col = hex_rgb("#8A8275")
    moss = hex_rgb("#526B3D")
    moss_hi = hex_rgb("#728B4B")

    c = mix(base, mid, smoothstep(0.28, 0.70, lumps))
    c = mix(c, warm, smoothstep(0.52, 0.86, crumbs) * 0.55)
    c = mix(c, crack_col, smoothstep(0.55, 0.91, 1.0 - ridge) * 0.5)
    c = mix(c, pebble_col, np.clip(pebbles * 0.55, 0, 0.55))
    c = mix(c, moss, moss_flecks * 0.65)
    c = mix(c, moss_hi, smoothstep(0.6, 0.9, moss_flecks * crumbs) * 0.35)
    c *= (0.86 + 0.23 * crumbs[..., None])
    c = np.clip(c, 0, 1)

    rough = 0.80 + 0.14 * crumbs - 0.08 * moss_flecks - 0.10 * pebbles + 0.04 * (grit - 0.5)
    rough = np.clip(rough, 0.58, 0.97)

    save_rgb(c, "mossy_soil_color.png")
    save_rgb(height_to_normal(height, 3.1), "mossy_soil_normal.png")
    save_rgb(np.repeat(rough[..., None], 3, axis=-1), "mossy_soil_roughness.png")


def make_rock():
    rng = np.random.default_rng(33)
    chunks = spectral(rng, 1.7, 1, 12)
    facets = 1.0 - np.abs(2.0 * spectral(rng, 1.25, 4, 48) - 1.0)
    cracks = np.abs(spectral(rng, 1.25, 8, 72, aspect=1.15) * 2.0 - 1.0)
    pores = spectral(rng, 0.6, 60, 260)
    moss_mask = smoothstep(0.66, 0.90, spectral(rng, 1.5, 2, 30)) * smoothstep(0.36, 0.7, chunks)
    moss_dot = speck_layer(rng, 520, 2.8, 1.2) * moss_mask

    height = 0.36 * chunks + 0.30 * (facets ** 1.4) + 0.18 * np.exp(-cracks * 10.0) + 0.10 * pores + 0.06 * moss_dot
    stone_dark = hex_rgb("#46534F")
    stone_mid = hex_rgb("#68766E")
    stone_light = hex_rgb("#8B988B")
    crack_col = hex_rgb("#26332F")
    moss = hex_rgb("#4F6C3B")
    moss_hi = hex_rgb("#7D9757")

    c = mix(stone_dark, stone_mid, smoothstep(0.3, 0.7, chunks))
    c = mix(c, stone_light, smoothstep(0.45, 0.85, facets) * 0.65)
    c = mix(c, crack_col, smoothstep(0.015, 0.12, cracks) * 0.65)
    c = mix(c, moss, moss_mask * 0.68)
    c = mix(c, moss_hi, np.clip(moss_dot * 0.7, 0, 0.7))
    c *= (0.88 + 0.18 * pores[..., None])
    c = np.clip(c, 0, 1)

    rough = 0.80 - 0.22 * moss_mask + 0.12 * (1.0 - facets) + 0.04 * (pores - 0.5)
    rough = np.clip(rough, 0.60, 0.95)

    save_rgb(c, "mossy_rock_color.png")
    save_rgb(height_to_normal(height, 3.6), "mossy_rock_normal.png")
    save_rgb(np.repeat(rough[..., None], 3, axis=-1), "mossy_rock_roughness.png")


def make_sheet():
    names = ["mossy_turf_color.png", "mossy_soil_color.png", "mossy_rock_color.png"]
    tile = 512
    sheet = Image.new("RGB", (tile * 3, tile + 54), (18, 25, 35))
    d = ImageDraw.Draw(sheet)
    labels = ["MOSSY TURF", "MOSSY SOIL", "MOSSY ROCK"]
    for i, (name, label) in enumerate(zip(names, labels)):
        im = Image.open(OUT / name).convert("RGB").resize((tile, tile), Image.Resampling.LANCZOS)
        sheet.paste(im, (i * tile, 0))
        d.text((i * tile + 18, tile + 15), label, fill=(240, 246, 250))
    sheet.save(OUT / "mossy_pbr_texture_sheet.jpg", quality=92, optimize=True)


if __name__ == "__main__":
    make_turf()
    make_soil()
    make_rock()
    make_sheet()
    print("generated textures in", OUT)
