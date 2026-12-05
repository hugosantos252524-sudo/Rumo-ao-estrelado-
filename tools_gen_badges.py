"""Gera as medalhas das conquistas (bronze/prata/ouro conforme a dificuldade, ícone por tipo)."""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import json, math, os

G = '/home/user/RumoAoEstrelatoGodot'
SS = 4
S = 192 * SS
FONT = G + '/assets/fonts/Teko.ttf'


def font(size):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([700])
    except Exception:
        pass
    return f


TIER = {'bronze': ((205, 127, 70), (110, 60, 28)), 'prata': ((225, 230, 238), (120, 126, 140)), 'ouro': ((250, 205, 90), (160, 105, 20))}
INK = (40, 22, 10, 255)
WHITE = (255, 250, 240, 255)


def medal_base(tier):
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c1, c2 = TIER[tier]
    # louros (folhas) atrás
    for side in (-1, 1):
        for k in range(7):
            a = math.radians(200 - k * 22) if side < 0 else math.radians(-20 + k * 22)
            cx = S / 2 + math.cos(a) * S * 0.43
            cy = S * 0.55 + math.sin(a) * S * 0.38
            d.ellipse((cx - S * 0.05, cy - S * 0.025, cx + S * 0.05, cy + S * 0.025), fill=(60, 140, 60, 255) if tier != 'ouro' else (200, 160, 40, 255))
    # disco com gradiente radial
    for r in range(int(S * 0.4), 0, -SS * 2):
        t = r / (S * 0.4)
        col = tuple(int(c1[i] * (1 - t * 0.45) + c2[i] * t * 0.45) for i in range(3)) + (255,)
        d.ellipse((S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r), fill=col)
    d.ellipse((S * 0.1, S * 0.1, S * 0.9, S * 0.9), outline=c2 + (255,), width=SS * 6)
    d.ellipse((S * 0.17, S * 0.17, S * 0.83, S * 0.83), outline=(255, 255, 255, 90), width=SS * 3)
    hl = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(hl).pieslice((S * 0.18, S * 0.14, S * 0.6, S * 0.5), 200, 280, fill=(255, 255, 255, 60))
    img = Image.alpha_composite(img, hl)
    d = ImageDraw.Draw(img)
    return img, d


def star(d, cx, cy, r, fill):
    pts = [(cx + (r if k % 2 == 0 else r * 0.42) * math.cos(-math.pi / 2 + k * math.pi / 5), cy + (r if k % 2 == 0 else r * 0.42) * math.sin(-math.pi / 2 + k * math.pi / 5)) for k in range(10)]
    d.polygon(pts, fill=fill)


def ball(d, cx, cy, r):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=WHITE, outline=INK, width=SS * 3)
    def pent(x, y, rr, rot=0):
        return [(x + rr * math.cos(rot - math.pi / 2 + k * 2 * math.pi / 5), y + rr * math.sin(rot - math.pi / 2 + k * 2 * math.pi / 5)) for k in range(5)]
    d.polygon(pent(cx, cy, r * 0.3), fill=INK)
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        d.line((cx + r * 0.3 * math.cos(a), cy + r * 0.3 * math.sin(a), cx + r * 0.95 * math.cos(a), cy + r * 0.95 * math.sin(a)), fill=INK, width=SS * 3)


def cup(d, cx, cy, r, fill=INK):
    d.pieslice((cx - r * 0.7, cy - r * 1.3, cx + r * 0.7, cy + r * 0.3), 0, 180, fill=fill)
    d.rectangle((cx - r * 0.12, cy + r * 0.25, cx + r * 0.12, cy + r * 0.65), fill=fill)
    d.rectangle((cx - r * 0.45, cy + r * 0.62, cx + r * 0.45, cy + r * 0.8), fill=fill)
    for s in (-1, 1):
        d.arc((cx + s * r * 0.55 - r * 0.3, cy - r * 0.55, cx + s * r * 0.55 + r * 0.3, cy + r * 0.05), 0, 360, fill=fill, width=SS * 5)


def text(d, cx, cy, t, size, fill=INK):
    f = font(size)
    w = d.textlength(t, font=f)
    d.text((cx - w / 2, cy - size * 0.55), t, font=f, fill=fill)


def icon(d, kind, gte):
    cx, cy, r = S / 2, S / 2, S * 0.2
    if kind == 'g':
        ball(d, cx, cy - (r * 0.25 if gte > 1 else 0), r)
        if gte > 1: text(d, cx, cy + r * 1.05, str(gte), int(S * 0.2))
    elif kind == 'as':
        ball(d, cx + r * 0.35, cy + r * 0.2, r * 0.7)
        d.line((cx - r * 1.1, cy + r * 0.2, cx - r * 0.1, cy + r * 0.2), fill=INK, width=SS * 7)
        d.polygon([(cx - r * 0.25, cy - r * 0.15), (cx + 0.05 * r, cy + r * 0.2), (cx - r * 0.25, cy + r * 0.55)], fill=INK)
    elif kind == 'hat':
        for i in range(3): ball(d, cx + (i - 1) * r * 0.75, cy, r * 0.42)
    elif kind in ('nt_call', 'nt_g'):
        d.rectangle((cx - r * 0.8, cy - r * 0.6, cx + r * 0.8, cy + r * 0.6), fill=(16, 154, 60, 255), outline=INK, width=SS * 3)
        d.polygon([(cx, cy - r * 0.48), (cx + r * 0.62, cy), (cx, cy + r * 0.48), (cx - r * 0.62, cy)], fill=(247, 212, 23, 255))
        d.ellipse((cx - r * 0.26, cy - r * 0.26, cx + r * 0.26, cy + r * 0.26), fill=(20, 60, 160, 255))
        if kind == 'nt_g': ball(d, cx + r * 0.8, cy + r * 0.7, r * 0.38)
    elif kind in ('titles', 'cups', 'league_titles'):
        cup(d, cx, cy, r * 1.05)
    elif kind in ('wc', 'intl_titles'):
        cup(d, cx, cy + r * 0.15, r * 0.9)
        d.ellipse((cx - r * 0.42, cy - r * 0.95, cx + r * 0.42, cy - r * 0.1), fill=(40, 110, 200, 255), outline=INK, width=SS * 3)
    elif kind == 'lvl':
        star(d, cx, cy, r * 1.2, INK)
        text(d, cx, cy + r * 0.12, str(gte), int(S * 0.17), fill=WHITE)
    elif kind == 'rep':
        for i in range(3): star(d, cx + (i - 1) * r * 0.75, cy + (0 if i == 1 else r * 0.2), r * 0.45, INK)
        text(d, cx, cy + r * 1.0, str(gte), int(S * 0.16))
    elif kind == 'ovr':
        text(d, cx, cy - r * 0.05, str(gte), int(S * 0.34))
        text(d, cx, cy + r * 1.05, 'OVR', int(S * 0.12))
    elif kind == 'money':
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 220, 90, 255), outline=INK, width=SS * 4)
        text(d, cx, cy + r * 0.05, '€', int(S * 0.3))
    elif kind == 'fol':
        for s, sz in ((-1, 0.55), (1, 0.55), (0, 0.75)):
            hx = cx + s * r * 0.7
            d.ellipse((hx - r * 0.25 * sz / 0.55, cy - r * 0.9 * sz / 0.75, hx + r * 0.25 * sz / 0.55, cy - r * 0.4 * sz / 0.75), fill=INK)
            d.pieslice((hx - r * 0.45 * sz / 0.55, cy - r * 0.3, hx + r * 0.45 * sz / 0.55, cy + r * 0.7), 180, 360, fill=INK)
        text(d, cx, cy + r * 1.05, '10k', int(S * 0.14))
    elif kind == 'gm':
        d.polygon([(cx - r, cy - r * 0.6), (cx - r * 0.45, cy - r * 0.95), (cx + r * 0.45, cy - r * 0.95), (cx + r, cy - r * 0.6), (cx + r * 0.75, cy - r * 0.2), (cx + r * 0.55, cy - r * 0.3), (cx + r * 0.55, cy + r * 0.95), (cx - r * 0.55, cy + r * 0.95), (cx - r * 0.55, cy - r * 0.3), (cx - r * 0.75, cy - r * 0.2)], fill=(196, 24, 44, 255), outline=INK)
        text(d, cx, cy + r * 0.12, str(gte), int(S * 0.2), fill=WHITE)
    elif kind == 'starts':
        d.rectangle((cx - r, cy - r * 0.7, cx + r, cy + r * 0.7), fill=(40, 130, 60, 255), outline=WHITE, width=SS * 3)
        d.line((cx, cy - r * 0.7, cx, cy + r * 0.7), fill=WHITE, width=SS * 3)
        d.ellipse((cx - r * 0.25, cy - r * 0.25, cx + r * 0.25, cy + r * 0.25), outline=WHITE, width=SS * 3)
        text(d, cx, cy + r * 1.1, str(gte), int(S * 0.14))
    elif kind in ('transfers', 'intl'):
        d.line((cx - r, cy - r * 0.3, cx + r * 0.6, cy - r * 0.3), fill=INK, width=SS * 7)
        d.polygon([(cx + r * 0.5, cy - r * 0.65), (cx + r, cy - r * 0.3), (cx + r * 0.5, cy + r * 0.05)], fill=INK)
        d.line((cx + r, cy + r * 0.4, cx - r * 0.6, cy + r * 0.4), fill=(196, 24, 44, 255), width=SS * 7)
        d.polygon([(cx - r * 0.5, cy + r * 0.05), (cx - r, cy + r * 0.4), (cx - r * 0.5, cy + r * 0.75)], fill=(196, 24, 44, 255))
        if kind == 'intl': d.ellipse((cx - r * 0.3, cy - r * 1.15, cx + r * 0.3, cy - r * 0.55), fill=(40, 110, 200, 255), outline=INK, width=SS * 2)
    elif kind == 'idol':
        d.polygon([(cx - r, cy + r * 0.5), (cx - r, cy - r * 0.4), (cx - r * 0.5, cy), (cx, cy - r * 0.8), (cx + r * 0.5, cy), (cx + r, cy - r * 0.4), (cx + r, cy + r * 0.5)], fill=INK)
    elif kind == 'mins':
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=WHITE, outline=INK, width=SS * 5)
        d.line((cx, cy, cx, cy - r * 0.7), fill=INK, width=SS * 5)
        d.line((cx, cy, cx + r * 0.5, cy + r * 0.2), fill=INK, width=SS * 5)
    elif kind == 'motm':
        star(d, cx, cy, r * 1.25, INK)
    else:
        star(d, cx, cy, r, INK)


def tier_for(stat, gte):
    hard = {'wc', 'intl_titles', 'idol', 'ovr', 'fol', 'money'}
    mid = {'hat', 'titles', 'cups', 'league_titles', 'nt_g', 'intl', 'rep', 'lvl'}
    if stat in hard or (stat == 'g' and gte >= 50) or (stat == 'gm' and gte >= 50): return 'ouro'
    if stat in mid or (stat == 'g' and gte >= 10) or (stat == 'gm' and gte >= 10) or (stat == 'starts' and gte >= 5) or stat == 'mins': return 'prata'
    return 'bronze'


achs = json.load(open(G + '/data/players/achievements.json'))
os.makedirs(G + '/assets/badges', exist_ok=True)
for a in achs:
    tr = tier_for(a['stat'], a['gte'])
    img, d = medal_base(tr)
    icon(d, a['stat'], a['gte'])
    a['tier'] = tr
    a['badge'] = 'res://assets/badges/%s.png' % a['id']
    o = img.split()[3].filter(ImageFilter.MaxFilter(9))
    out = Image.new('RGBA', img.size, (0, 0, 0, 0))
    out.paste(Image.new('RGBA', img.size, (10, 6, 8, 200)), (0, 0), o)
    out = Image.alpha_composite(out, img).resize((192, 192), Image.LANCZOS)
    out.save(G + '/assets/badges/%s.png' % a['id'])
json.dump(achs, open(G + '/data/players/achievements.json', 'w'), ensure_ascii=False, indent=1)
print(len(achs), 'medalhas')
