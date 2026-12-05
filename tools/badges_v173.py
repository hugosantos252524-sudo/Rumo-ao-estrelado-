"""Medalhas v17.3 (pênaltis, treino e longevidade). Mesma técnica de badges_v163.py."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import sys, os
B = 'assets/badges/'
SRC = sys.argv[1] if len(sys.argv) > 1 else B   # pasta com as medalhas-base de 192 px (originais, antes da 17.0)
TEKO = 'assets/fonts/Teko.ttf'
def blank(src):
    im = Image.open(SRC + src).convert('RGBA'); w, h = im.size; cx, cy, r = w / 2, h / 2, 64
    px = [im.getpixel((x, y)) for y in range(int(cy + 50), int(cy + 60)) for x in range(int(cx - 30), int(cx + 30))]
    c = tuple(sum(p[i] for p in px) // len(px) for i in range(4))
    ImageDraw.Draw(im).ellipse((cx - r, cy - r, cx + r, cy + r), fill=c)
    gl = Image.new('RGBA', im.size, (0, 0, 0, 0))
    ImageDraw.Draw(gl).ellipse((cx - r + 8, cy - r + 4, cx + r - 30, cy - 6), fill=(255, 255, 255, 38))
    im.alpha_composite(gl.filter(ImageFilter.GaussianBlur(6))); return im
def text(im, t, size, dy, col):
    d = ImageDraw.Draw(im); f = ImageFont.truetype(TEKO, size); bb = d.textbbox((0, 0), t, font=f)
    d.text(((im.width - (bb[2] - bb[0])) / 2 - bb[0], (im.height - (bb[3] - bb[1])) / 2 - bb[1] + dy), t, font=f, fill=col)
ink = (43, 22, 10, 255); red = (200, 22, 40, 255); grey = (60, 60, 70, 255)
def mk(name, src, big, small, bsz, col):
    a = blank(src); text(a, big, bsz, -10, col); text(a, small, 24, 38, ink if col == ink else grey); a.resize((288, 288), Image.LANCZOS).save(B + name)
mk('penaltis_1.png', 'melhor_em_campo.png', '1', 'PÊNALTI', 92, ink)
mk('penaltis_3.png', '10_jogos.png', '3', 'PÊNALTIS', 92, red)
mk('penaltis_8.png', 'overall_80.png', '8', 'PÊNALTIS', 92, ink)
mk('treino_30.png', '10_jogos.png', '30', 'TREINOS', 80, red)
mk('veterano_5.png', 'melhor_em_campo.png', '5', 'TEMPORADAS', 92, ink)
mk('veterano_10.png', 'overall_80.png', '10', 'TEMPORADAS', 80, ink)
print('ok')
