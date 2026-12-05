"""Generates the launcher icon (glowing eyes in a dark forest) at all densities."""
import sys, os, math
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}

def draw(n):
    S = 512
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # rounded dark background with vertical gradient
    bg = Image.new("RGBA", (S, S))
    bd = ImageDraw.Draw(bg)
    for y in range(S):
        t = y / S
        bd.line([(0, y), (S, y)], fill=(int(10 + 18 * t), int(16 + 10 * t), int(22 + 8 * t), 255))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=110, fill=255)
    im.paste(bg, (0, 0), mask)
    d = ImageDraw.Draw(im)
    # moon
    d.ellipse([330, 60, 430, 160], fill=(200, 210, 190, 255))
    # pine silhouettes
    for x, h in [(40, 300), (120, 360), (400, 330), (470, 280), (260, 220)]:
        d.polygon([(x, S - h - 60), (x - 70, S), (x + 70, S)], fill=(5, 8, 10, 255))
    # creature head silhouette
    d.ellipse([150, 210, 362, 470], fill=(2, 2, 4, 255))
    d.polygon([(170, 260), (120, 130), (215, 230)], fill=(2, 2, 4, 255))
    d.polygon([(342, 260), (392, 130), (297, 230)], fill=(2, 2, 4, 255))
    # glowing eyes
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for cx in (215, 297):
        gd.ellipse([cx - 40, 285, cx + 40, 345], fill=(255, 190, 60, 160))
    glow = glow.filter(ImageFilter.GaussianBlur(18))
    im = Image.alpha_composite(im, glow)
    d = ImageDraw.Draw(im)
    for cx in (215, 297):
        d.polygon([(cx - 30, 315), (cx, 297), (cx + 30, 315), (cx, 327)], fill=(255, 235, 150, 255))
    im = Image.composite(im, Image.new("RGBA", (S, S), (0, 0, 0, 0)), mask)
    return im.resize((n, n), Image.LANCZOS)

for dens, n in SIZES.items():
    p = os.path.join(out, f"drawable-{dens}")
    os.makedirs(p, exist_ok=True)
    draw(n).save(os.path.join(p, "ic_launcher.png"))
os.makedirs(os.path.join(out, "drawable"), exist_ok=True)
draw(512).save(os.path.join(out, "drawable", "ic_launcher.png"))
