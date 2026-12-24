"""Peaux des passants : python3 outils/ville/gens.py <dossier kit/human> <projet>. Planche 4x4 de 512, rvb = habit x occlusion, a = part teintable (étoffe)."""
import sys
from PIL import Image, ImageChops
D, P = sys.argv[1], sys.argv[2]
CORPS = "paysanne fille bourgeois bourgeoise domestique grandmere jeune fermier paysan garde heritier forgeron".split()
im = Image.new("RGBA", (2048, 2048), (90, 80, 70, 0))
for i, n in enumerate(CORPS):
	a = Image.open(f"{D}/{n}_a.webp").convert("RGB").resize((512, 512), 1); o = Image.open(f"{D}/{n}_o.webp"); print(n, o.mode, o.size, o.getextrema()); o = o.convert("RGBA").resize((512, 512), 1); r, _, _, m = o.split()
	a = ImageChops.multiply(a, Image.merge("RGB", [r.point(lambda v: int(90 + v * .647))] * 3)); a.putalpha(m); im.paste(a, (i % 4 * 512, i // 4 * 512))
# Soldat : le garde en kaki, un coin réservé au bois et à l'acier (fusil, casque)
import colorsys
g = im.crop((512, 1024, 1024, 1536)).copy(); px = g.load(); q = im.crop((512, 1024, 1024, 1536)).load()
for y in range(512):
	for x in range(512):
		r, v, b, a = px[x, y]; h, s_, l = colorsys.rgb_to_hsv(r / 255, v / 255, b / 255)
		if .5 < h < .75 and s_ > .3: l = l * 1.15 + .05; px[x, y] = (int(l * 176), int(l * 166), int(l * 112), a)
		elif s_ < .28 and l > .3: px[x, y] = (int(l * 190), int(l * 178), int(l * 128), a)
for x in range(488, 512):
	for y in range(488, 512): px[x, y] = (62, 42, 26, 0) if x < 500 else (74, 76, 58, 0)
im.paste(g, (0, 1536)); im.save(P + "/matieres_ville/gens.webp", quality=90, exact=True)
