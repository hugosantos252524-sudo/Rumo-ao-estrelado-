"""Medalhas das conquistas de treino (v16.3): reaproveita o aro das medalhas existentes
(bronze/prata/ouro), limpa o miolo e desenha o símbolo novo."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
B = 'assets/badges/'
TEKO = 'assets/fonts/Teko.ttf'

def blank(src):
    im = Image.open(B + src).convert('RGBA')
    w, h = im.size
    cx, cy, r = w / 2, h / 2, 64
    # cor média do miolo perto do aro interno (metade de baixo, sem o reflexo)
    px = []
    for y in range(int(cy + 50), int(cy + 60)):
        for x in range(int(cx - 30), int(cx + 30)):
            px.append(im.getpixel((x, y)))
    c = tuple(sum(p[i] for p in px) // len(px) for i in range(4))
    d = ImageDraw.Draw(im)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c)
    # reflexo suave no alto (como nas originais)
    gl = Image.new('RGBA', im.size, (0, 0, 0, 0))
    ImageDraw.Draw(gl).ellipse((cx - r + 8, cy - r + 4, cx + r - 30, cy - 6), fill=(255, 255, 255, 38))
    im.alpha_composite(gl.filter(ImageFilter.GaussianBlur(6)))
    return im

def icon(im, path, size, dy=0, tint=None):
    ic = Image.open(path).convert('RGBA')
    ic.thumbnail((size, size))
    if tint:
        a = ic.split()[3]
        ic = Image.new('RGBA', ic.size, tint)
        ic.putalpha(a)
    x = (im.width - ic.width) // 2
    y = (im.height - ic.height) // 2 + dy
    im.alpha_composite(ic, (x, y))

def text(im, t, size, dy, col):
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(TEKO, size)
    bb = d.textbbox((0, 0), t, font=f)
    x = (im.width - (bb[2] - bb[0])) / 2 - bb[0]
    y = (im.height - (bb[3] - bb[1])) / 2 - bb[1] + dy
    d.text((x, y), t, font=f, fill=col)

ink = (43, 22, 10, 255)
a = blank('melhor_em_campo.png'); text(a, '3/3', 84, -10, ink); text(a, 'PERFEITO', 26, 38, ink)
a.save(B + 'treino_perfeito.png')
b = blank('10_jogos.png'); text(b, '10', 92, -10, (200, 22, 40, 255)); text(b, 'PERFEITOS', 26, 38, (60, 60, 70, 255))
b.save(B + 'rato_de_ct.png')
c = blank('overall_80.png'); text(c, '5', 92, -10, ink); text(c, 'SEGUIDOS', 26, 38, ink)
c.save(B + 'sequencia_de_ouro.png')
print('ok')
