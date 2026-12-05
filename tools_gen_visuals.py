"""Gera visuais novos: escudos (clubes estrangeiros, seleções), troféus/prêmios e fundos dos cards."""
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
import math, os, json, re

G = '/home/user/RumoAoEstrelatoGodot'
FONT = G + '/assets/fonts/Teko.ttf'
SS = 4  # supersampling


def font(size, wght=700):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([wght])
    except Exception:
        pass
    return f


def slug(n):
    t = n.lower()
    for a, b in [('á', 'a'), ('â', 'a'), ('ã', 'a'), ('é', 'e'), ('ê', 'e'), ('í', 'i'), ('ó', 'o'), ('ô', 'o'), ('õ', 'o'), ('ú', 'u'), ('ü', 'u'), ('ç', 'c')]:
        t = t.replace(a, b)
    return re.sub(r'[^a-z0-9]+', '_', t).strip('_')


def hexc(h, a=255):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def lin_grad(size, c1, c2, vertical=True):
    w, h = size
    g = Image.new('RGBA', size)
    px = g.load()
    for i in range(h if vertical else w):
        t = i / max(1, (h if vertical else w) - 1)
        c = tuple(int(c1[k] + (c2[k] - c1[k]) * t) for k in range(4))
        if vertical:
            for x in range(w):
                px[x, i] = c
        else:
            for y in range(h):
                px[i, y] = c
    return g


def shield_poly(w, h, kind):
    if kind == 'classic':
        return [(0.08 * w, 0.06 * h), (0.92 * w, 0.06 * h), (0.92 * w, 0.52 * h), (0.5 * w, 0.96 * h), (0.08 * w, 0.52 * h)]
    if kind == 'heater':
        pts = [(0.1 * w, 0.08 * h), (0.9 * w, 0.08 * h)]
        for i in range(21):
            a = math.pi * i / 20
            pts.append((0.5 * w + 0.4 * w * math.cos(a), 0.45 * h + 0.5 * h * math.sin(a) * 0.98))
        return pts
    # 'crown' top with notches
    return [(0.08 * w, 0.14 * h), (0.3 * w, 0.06 * h), (0.5 * w, 0.14 * h), (0.7 * w, 0.06 * h), (0.92 * w, 0.14 * h),
            (0.92 * w, 0.55 * h), (0.5 * w, 0.96 * h), (0.08 * w, 0.55 * h)]


def crest(name, c1, c2, initials, pattern='vertical', kind='classic', star=0, round_badge=False, rim='#f5c542', c3=None):
    S = 256 * SS
    W = H = S
    base = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    mask = Image.new('L', (W, H), 0)
    md = ImageDraw.Draw(mask)
    if round_badge:
        md.ellipse((0.08 * W, 0.08 * H, 0.92 * W, 0.92 * H), fill=255)
    else:
        md.polygon(shield_poly(W, H, kind), fill=255)
    fill = Image.new('RGBA', (W, H), hexc(c1))
    fd = ImageDraw.Draw(fill)
    C2 = hexc(c2)
    if pattern == 'vertical':
        for i in range(0, 9, 2):
            fd.rectangle((W * i / 9, 0, W * (i + 1) / 9, H), fill=C2)
    elif pattern == 'horizontal':
        fd.rectangle((0, H * 0.42, W, H * 0.62), fill=C2)
    elif pattern == 'diagonal':
        fd.polygon([(0, H * 0.75), (W * 0.75, 0), (W, 0), (W, H * 0.25), (W * 0.25, H), (0, H)], fill=C2)
    elif pattern == 'half':
        fd.rectangle((W / 2, 0, W, H), fill=C2)
    elif pattern == 'chevron':
        fd.polygon([(0, H * 0.35), (W / 2, H * 0.65), (W, H * 0.35), (W, H * 0.55), (W / 2, H * 0.85), (0, H * 0.55)], fill=C2)
    elif pattern == 'tricolor_v':
        fd.rectangle((W / 3, 0, 2 * W / 3, H), fill=C2)
        fd.rectangle((2 * W / 3, 0, W, H), fill=hexc(c3 or c1))
    elif pattern == 'tricolor_h':
        fd.rectangle((0, H / 3, W, 2 * H / 3), fill=C2)
        fd.rectangle((0, 2 * H / 3, W, H), fill=hexc(c3 or c1))
    elif pattern == 'cross':
        fd.rectangle((W * 0.42, 0, W * 0.58, H), fill=C2)
        fd.rectangle((0, H * 0.4, W, H * 0.56), fill=C2)
    elif pattern == 'circle':
        fd.ellipse((W * 0.3, H * 0.3, W * 0.7, H * 0.7), fill=C2)
    # sombreamento metálico suave (luz em cima, sombra embaixo)
    shade = lin_grad((W, H), (255, 255, 255, 60), (0, 0, 0, 90))
    fill = Image.alpha_composite(fill, shade)
    body = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    body.paste(fill, (0, 0), mask)
    # aro
    rim_mask = mask.filter(ImageFilter.MaxFilter(1 + 2 * (5 * SS // 2)))
    rimimg = Image.new('RGBA', (W, H), hexc(rim))
    edge = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    edge.paste(rimimg, (0, 0), rim_mask)
    outline_mask = rim_mask.filter(ImageFilter.MaxFilter(1 + 2 * (3 * SS // 2)))
    dark = Image.new('RGBA', (W, H), (12, 6, 8, 255))
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    out.paste(dark, (0, 0), outline_mask)
    out = Image.alpha_composite(out, edge)
    out = Image.alpha_composite(out, body)
    d = ImageDraw.Draw(out)
    # faixa para as iniciais
    by = H * (0.5 if not round_badge else 0.47)
    band_mask = Image.new('L', (W, H), 0)
    ImageDraw.Draw(band_mask).rectangle((0, by - H * 0.12, W, by + H * 0.12), fill=255)
    band_mask = ImageChops.multiply(band_mask, mask)
    band = Image.new('RGBA', (W, H), (10, 6, 8, 215))
    out.paste(band, (0, 0), band_mask)
    f = font(int(H * (0.25 if len(initials) <= 3 else 0.2)))
    tw = d.textlength(initials, font=f)
    for dx, dy in [(-3, 3), (3, 3)]:
        d.text((W / 2 - tw / 2 + dx * SS / 2, by - H * 0.165 + dy * SS / 2), initials, font=f, fill=(0, 0, 0, 160))
    rc = hexc(rim)
    txt_col = rc if sum(rc[:3]) > 200 else (255, 255, 255, 255)
    d.text((W / 2 - tw / 2, by - H * 0.165), initials, font=f, fill=txt_col)
    for i in range(star):
        cx = W / 2 + (i - (star - 1) / 2) * W * 0.12
        cy = H * (0.2 if not round_badge else 0.22)
        r = W * 0.045
        pts = [(cx + (r if k % 2 == 0 else r * 0.45) * math.cos(-math.pi / 2 + k * math.pi / 5), cy + (r if k % 2 == 0 else r * 0.45) * math.sin(-math.pi / 2 + k * math.pi / 5)) for k in range(10)]
        d.polygon(pts, fill=hexc('#f5c542'), outline=(40, 20, 0, 255))
    img = out.resize((256, 256), Image.LANCZOS)
    p = f'{G}/assets/teams/crests/{slug(name)}.png'
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p)
    return 'res://assets/teams/crests/' + slug(name) + '.png'


CLUBS = {
    'Real Castela': ('#f2f2f2', '#d4af37', 'RC', 'horizontal', 'crown', 3, False, '#d4af37'),
    'Porto Atlântico': ('#1f4fb5', '#ffffff', 'PA', 'vertical', 'classic', 2, False, '#ffffff'),
    'Milano Rosso': ('#b01226', '#111111', 'MR', 'vertical', 'heater', 3, False, '#f5c542'),
    'Londres City': ('#6cb4ee', '#0d2a5c', 'LC', 'circle', 'heater', 1, False, '#ffffff'),
    'Bávaro München': ('#d0102b', '#ffffff', 'BM', 'diagonal', 'classic', 4, True, '#ffffff'),
    'Paris Lumière': ('#0b1f4f', '#d0102b', 'PL', 'chevron', 'heater', 1, False, '#f5c542'),
    'Amsterdã Ajax': ('#ffffff', '#c8102e', 'AA', 'horizontal', 'classic', 2, True, '#c8102e'),
    'Lisboa Imperial': ('#0f7a3d', '#ffffff', 'LI', 'half', 'crown', 2, False, '#f5c542'),
    'Atlético Continental': ('#c8102e', '#ffffff', 'AC', 'vertical', 'classic', 0, False, '#ffffff'),
    'Panteras': ('#5b2a8c', '#111111', 'PAN', 'chevron', 'heater', 0, False, '#f5c542'),
    'Bravos': ('#e06a1f', '#ffffff', 'BRV', 'diagonal', 'crown', 0, False, '#111111'),
}
NATS = {
    'Brasil': ('#f7d417', '#109a3c', 'BRA', 'circle', 5, '#109a3c', None),
    'Argentina': ('#75aadb', '#ffffff', 'ARG', 'tricolor_h', 3, '#f5c542', '#75aadb'),
    'Uruguai': ('#5aa9e6', '#ffffff', 'URU', 'horizontal', 2, '#f5c542', None),
    'Colômbia': ('#fcd116', '#003893', 'COL', 'tricolor_h', 0, '#ce1126', '#ce1126'),
    'Inglaterra': ('#ffffff', '#c8102e', 'ING', 'cross', 1, '#0d2a5c', None),
    'Espanha': ('#c60b1e', '#ffc400', 'ESP', 'tricolor_h', 1, '#ffc400', '#c60b1e'),
    'Portugal': ('#046a38', '#da291c', 'POR', 'half', 0, '#f5c542', None),
    'França': ('#0055a4', '#ffffff', 'FRA', 'tricolor_v', 2, '#f5c542', '#ef4135'),
    'Alemanha': ('#111111', '#dd0000', 'ALE', 'tricolor_h', 4, '#ffce00', '#ffce00'),
    'Itália': ('#008c45', '#f4f5f0', 'ITA', 'tricolor_v', 4, '#0b3d91', '#cd212a'),
    'Holanda': ('#f36c21', '#ffffff', 'HOL', 'horizontal', 0, '#21468b', None),
    'Bélgica': ('#111111', '#fdda24', 'BEL', 'tricolor_v', 0, '#ef3340', '#ef3340'),
    'Escócia': ('#0065bd', '#ffffff', 'ESC', 'diagonal', 0, '#ffffff', None),
    'Turquia': ('#e30a17', '#ffffff', 'TUR', 'circle', 0, '#ffffff', None),
    'Arábia Saudita': ('#006c35', '#ffffff', 'ARS', 'horizontal', 0, '#ffffff', None),
    'Estados Unidos': ('#0a3161', '#b31942', 'EUA', 'horizontal', 3, '#ffffff', None),
    'México': ('#006847', '#ffffff', 'MEX', 'tricolor_v', 0, '#ce1126', '#ce1126'),
    'Japão': ('#ffffff', '#bc002d', 'JAP', 'circle', 0, '#0d2a5c', None),
    'Coreia do Sul': ('#ffffff', '#cd2e3a', 'COR', 'circle', 0, '#0047a0', None),
}

teams = json.load(open(G + '/data/teams/teams.json'))
for f in teams['foreign']:
    a = CLUBS[f['n']]
    f['crest'] = crest(f['n'], a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7])
teams['filler_crest'] = crest('Atlético Continental', *CLUBS['Atlético Continental'][:3], CLUBS['Atlético Continental'][3], CLUBS['Atlético Continental'][4], 0, False, '#ffffff')
for t in teams['league']:
    if t['n'] in ('Panteras', 'Bravos'):
        a = CLUBS[t['n']]
        t['crest'] = crest(t['n'], a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7])
teams['national_crests'] = {}
for n, a in NATS.items():
    teams['national_crests'][n] = crest('sel_' + n, a[0], a[1], a[2], a[3], 'classic', a[4], True, a[5], a[6])
json.dump(teams, open(G + '/data/teams/teams.json', 'w'), ensure_ascii=False, indent=1)


# ---------- troféus e prêmios ----------
def metal(size, base):
    """Faixas verticais claras/escuras = brilho metálico."""
    w, h = size
    g = Image.new('RGBA', size)
    px = g.load()
    stops = [(0.0, 0.55), (0.18, 1.25), (0.32, 0.85), (0.55, 1.1), (0.75, 0.6), (1.0, 0.45)]
    for x in range(w):
        t = x / (w - 1)
        for i in range(len(stops) - 1):
            if stops[i][0] <= t <= stops[i + 1][0]:
                u = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
                k = stops[i][1] + (stops[i + 1][1] - stops[i][1]) * u
                break
        c = tuple(min(255, int(base[j] * k)) for j in range(3)) + (255,)
        for y in range(h):
            px[x, y] = c
    return g


def paint(img, mask, base):
    m = metal(img.size, base)
    lay = Image.new('RGBA', img.size, (0, 0, 0, 0))
    lay.paste(m, (0, 0), mask)
    return Image.alpha_composite(img, lay)


def finish(img, name):
    a = img.split()[3]
    out = Image.new('RGBA', img.size, (0, 0, 0, 0))
    o = a.filter(ImageFilter.MaxFilter(13))
    dark = Image.new('RGBA', img.size, (10, 6, 8, 220))
    out.paste(dark, (0, 0), o)
    out = Image.alpha_composite(out, img)
    glow = a.filter(ImageFilter.GaussianBlur(40))
    g = Image.new('RGBA', img.size, (255, 210, 90, 0))
    g.putalpha(glow.point(lambda v: int(v * 0.35)))
    fin = Image.alpha_composite(g, out)
    W, H = img.size
    fin = fin.resize((W // SS, H // SS), Image.LANCZOS)
    p = f'{G}/assets/trophies/{name}.png'
    os.makedirs(os.path.dirname(p), exist_ok=True)
    fin.save(p)


GOLD = (230, 180, 60)
SILVER = (205, 210, 220)
W, H = 256 * SS, 320 * SS


def base_block(img, d, top, col=(40, 22, 14)):
    m = Image.new('L', img.size, 0)
    ImageDraw.Draw(m).polygon([(W * 0.28, top), (W * 0.72, top), (W * 0.8, H * 0.96), (W * 0.2, H * 0.96)], fill=255)
    lay = Image.new('RGBA', img.size, col + (255,))
    shade = lin_grad(img.size, (90, 50, 30, 255), (25, 12, 8, 255), vertical=False)
    lay = Image.alpha_composite(lay, shade)
    img.paste(lay, (0, 0), m)
    ImageDraw.Draw(img).rectangle((W * 0.34, top + H * 0.04, W * 0.66, top + H * 0.075), fill=GOLD + (255,))


def cup(name, col, ears='round', tall=1.0, globe=False):
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base_block(img, d, H * 0.8)
    m = Image.new('L', img.size, 0)
    md = ImageDraw.Draw(m)
    if globe:
        md.polygon([(W * 0.42, H * 0.8), (W * 0.58, H * 0.8), (W * 0.62, H * 0.5), (W * 0.38, H * 0.5)], fill=255)
        md.ellipse((W * 0.27, H * 0.08, W * 0.73, H * 0.54), fill=255)
    else:
        top = H * (0.12 + (1 - tall) * 0.12)
        md.rectangle((W * 0.44, H * 0.6, W * 0.56, H * 0.8), fill=255)
        md.ellipse((W * 0.36, H * 0.72, W * 0.64, H * 0.8), fill=255)
        md.pieslice((W * 0.24, top - H * 0.32, W * 0.76, H * 0.64), 0, 180, fill=255)
        md.rectangle((W * 0.24, top, W * 0.76, top + H * 0.02), fill=255)
        if ears == 'round':
            for sx in (1, -1):
                cx = W * 0.5 + sx * W * 0.3
                md.ellipse((cx - W * 0.11, top + H * 0.02, cx + W * 0.11, top + H * 0.24), outline=255, width=int(W * 0.035))
        elif ears == 'big':
            for sx in (1, -1):
                cx = W * 0.5 + sx * W * 0.33
                md.ellipse((cx - W * 0.14, top - H * 0.02, cx + W * 0.14, top + H * 0.34), outline=255, width=int(W * 0.045))
    img = paint(img, m, col)
    d = ImageDraw.Draw(img)
    if globe:
        for i in range(-2, 3):
            d.arc((W * 0.27, H * 0.08 + i * H * 0.07, W * 0.73, H * 0.54 - i * H * 0.07), 180, 360, fill=(120, 80, 20, 200), width=SS * 3)
        d.ellipse((W * 0.35, H * 0.14, W * 0.47, H * 0.24), fill=(255, 250, 220, 140))
    else:
        top = H * (0.12 + (1 - tall) * 0.12)
        d.ellipse((W * 0.3, top + H * 0.06, W * 0.38, top + H * 0.2), fill=(255, 255, 255, 110))
    finish(img, name)


def boot(name):
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base_block(img, d, H * 0.78)
    m = Image.new('L', img.size, 0)
    md = ImageDraw.Draw(m)
    md.polygon([(W * 0.3, H * 0.18), (W * 0.52, H * 0.16), (W * 0.56, H * 0.48), (W * 0.86, H * 0.6), (W * 0.88, H * 0.74), (W * 0.18, H * 0.74), (W * 0.2, H * 0.5)], fill=255)
    img = paint(img, m, GOLD)
    d = ImageDraw.Draw(img)
    for i in range(4):
        d.line((W * (0.35 + i * 0.05), H * (0.36 + i * 0.03), W * (0.48 + i * 0.05), H * (0.33 + i * 0.03)), fill=(255, 255, 255, 200), width=SS * 4)
    for i in range(5):
        d.ellipse((W * (0.25 + i * 0.12) - SS * 8, H * 0.75, W * (0.25 + i * 0.12) + SS * 8, H * 0.78), fill=(90, 60, 20, 255))
    finish(img, name)


def ball(name):
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base_block(img, d, H * 0.78)
    m = Image.new('L', img.size, 0)
    ImageDraw.Draw(m).ellipse((W * 0.18, H * 0.1, W * 0.82, H * 0.74), fill=255)
    img = paint(img, m, GOLD)
    d = ImageDraw.Draw(img)
    cx, cy, r = W * 0.5, H * 0.42, W * 0.32
    def pent(x, y, rr, rot=0):
        return [(x + rr * math.cos(rot - math.pi / 2 + k * 2 * math.pi / 5), y + rr * math.sin(rot - math.pi / 2 + k * 2 * math.pi / 5)) for k in range(5)]
    d.polygon(pent(cx, cy, r * 0.28), fill=(120, 80, 15, 255))
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        x, y = cx + r * 0.72 * math.cos(a), cy + r * 0.72 * math.sin(a)
        d.polygon(pent(x, y, r * 0.2, a + math.pi), fill=(120, 80, 15, 255))
        d.line((cx + r * 0.28 * math.cos(a), cy + r * 0.28 * math.sin(a), x, y), fill=(120, 80, 15, 255), width=SS * 4)
    d.ellipse((W * 0.3, H * 0.17, W * 0.42, H * 0.27), fill=(255, 250, 220, 150))
    finish(img, name)


def medal(name, col, star=True):
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(W * 0.36, 0), (W * 0.48, 0), (W * 0.56, H * 0.36), (W * 0.44, H * 0.36)], fill=(196, 24, 44, 255))
    d.polygon([(W * 0.64, 0), (W * 0.52, 0), (W * 0.44, H * 0.36), (W * 0.56, H * 0.36)], fill=(140, 14, 30, 255))
    m = Image.new('L', img.size, 0)
    ImageDraw.Draw(m).ellipse((W * 0.18, H * 0.3, W * 0.82, H * 0.94), fill=255)
    img = paint(img, m, col)
    d = ImageDraw.Draw(img)
    d.ellipse((W * 0.26, H * 0.38, W * 0.74, H * 0.86), outline=(110, 75, 15, 255), width=SS * 5)
    if star:
        cx, cy, r = W * 0.5, H * 0.62, W * 0.17
        pts = [(cx + (r if k % 2 == 0 else r * 0.42) * math.cos(-math.pi / 2 + k * math.pi / 5), cy + (r if k % 2 == 0 else r * 0.42) * math.sin(-math.pi / 2 + k * math.pi / 5)) for k in range(10)]
        d.polygon(pts, fill=(255, 245, 210, 255), outline=(110, 75, 15, 255))
    else:
        f = font(int(H * 0.26))
        t = 'A'
        d.text((W * 0.5 - d.textlength(t, font=f) / 2, H * 0.46), t, font=f, fill=(255, 245, 210, 255))
    finish(img, name)


cup('liga', GOLD, 'round', 1.0)
cup('copa_nacional', SILVER, 'round', 0.8)
cup('copa_continental', SILVER, 'big', 1.0)
cup('copa_do_mundo', GOLD, globe=True)
boot('artilheiro')
ball('craque')
medal('revelacao', GOLD, True)
medal('garcom', SILVER, False)


# ---------- fundos dos cards (bronze, prata, ouro, elite) ----------
def card_bg(name, c_top, c_bot, accent, pattern_col):
    CW, CH = 480 * SS // 2, 680 * SS // 2
    m = Image.new('L', (CW, CH), 0)
    md = ImageDraw.Draw(m)
    cut = CW * 0.12
    md.polygon([(cut, 0), (CW - cut, 0), (CW, cut), (CW, CH - cut * 1.6), (CW / 2, CH), (0, CH - cut * 1.6), (0, cut)], fill=255)
    g = lin_grad((CW, CH), c_top, c_bot)
    d = ImageDraw.Draw(g)
    for i in range(-CH, CW, int(CW * 0.06)):
        d.line((i, 0, i + CH, CH), fill=pattern_col, width=SS * 2)
    d.ellipse((CW * 0.15, CH * 0.05, CW * 0.85, CH * 0.55), fill=(255, 255, 255, 26))
    img = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    img.paste(g, (0, 0), m)
    rim = m.filter(ImageFilter.MaxFilter(1 + 2 * SS * 3))
    rl = Image.new('RGBA', (CW, CH), accent)
    out = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    out.paste(rl, (0, 0), rim)
    inner = m.filter(ImageFilter.MinFilter(1 + 2 * SS * 4))
    border = ImageChops.subtract(m, inner)
    out = Image.alpha_composite(out, img)
    bl = Image.new('RGBA', (CW, CH), accent[:3] + (180,))
    out.paste(bl, (0, 0), border)
    out = out.resize((480, 680), Image.LANCZOS)
    p = f'{G}/assets/cards/{name}.png'
    os.makedirs(os.path.dirname(p), exist_ok=True)
    out.save(p)


card_bg('bronze', (176, 112, 66, 255), (92, 52, 28, 255), (230, 170, 120, 255), (255, 220, 180, 22))
card_bg('prata', (210, 214, 222, 255), (110, 116, 128, 255), (245, 248, 255, 255), (255, 255, 255, 30))
card_bg('ouro', (240, 200, 90, 255), (150, 100, 20, 255), (255, 240, 170, 255), (255, 255, 220, 30))
card_bg('elite', (190, 20, 40, 255), (16, 6, 10, 255), (255, 80, 100, 255), (255, 120, 140, 28))
print('ok')
