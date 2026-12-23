"""Enseignes des boutiques (noms inventés, polices libres) : 4 x 8 cases de 512 x 128 -> tex/enseignes.png. Rouge = lettres."""
from PIL import Image, ImageDraw, ImageFont
F = ["/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "fonts/Cinzel.ttf", "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf", "/usr/share/fonts/truetype/crosextra/Carlito-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSerif-Italic.ttf"]
N = ["Boulangerie Morel", "CAFÉ DU QUAI", "Pharmacie", "Librairie Aubin", "HORLOGERIE", "Fleurs & Co", "Tabac Presse", "Le Petit Four", "CINÉMA ATLAS", "Quincaillerie", "Salon Mireille", "BANQUE CONCORDE", "Optique Vidal", "Pressing", "Bar des Forges", "ÉPICERIE", "Bijoux Lenoir", "La Table Ronde", "GALERIE NORD", "Papeterie", "Vélos Rivage", "Tailleur", "Disques 33", "Hôtel Beauséjour", "CLINIQUE", "Maison Perrin", "Thé & Encens", "Garage Sorel", "Fromagerie", "Photo Studio", "RESTAURANT", "Coiffeur"]
im = Image.new("L", (2048, 1024)); d = ImageDraw.Draw(im)
for i, n in enumerate(N):
    f = F[i % 5]; s = 96
    while True:
        t = ImageFont.truetype(f, s); b = d.textbbox((0, 0), n, font=t)
        if b[2] - b[0] < 470 and b[3] - b[1] < 92: break
        s -= 2
    x, y = i % 4 * 512, i // 4 * 128; d.text((x + 256 - (b[0] + b[2]) / 2, y + 64 - (b[1] + b[3]) / 2), n, 255, font=t)
im.save("tex/enseignes.png")
