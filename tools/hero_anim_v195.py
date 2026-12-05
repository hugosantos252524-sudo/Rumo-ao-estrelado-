"""v19.5: recorta a folha de sprites do herói enviada pelo usuário (camisa 10), limpa o fundo,
separa os quadros e monta o atlas de animação + a máscara de materiais (uniforme/pele/cabelo).
Uso: python3 tools/hero_anim_v195.py <folha.png> <saida_dir> [--debug dbg.png]"""
import sys, json
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROW_LIMITS = [160, 300, 420, 535, 650, 780]   # faixas da folha (linhas de animação)

def clean(im):
    a = np.array(im.convert('RGBA')).astype(np.float32)
    A = a[..., 3]
    # linhas separadoras cinza-claras atravessando a folha: apaga só os pixels acinzentados
    rgb = a[..., :3] / 255.0
    mx = rgb.max(-1); mn = rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    grey = (A > 60) & (sat < 0.22) & (mx > 0.45)
    frac = grey.mean(1)
    for y in np.where(frac > 0.25)[0]:
        for yy in range(max(0, y - 3), min(a.shape[0], y + 4)):
            A[yy][grey[yy]] = 0
    # o fundo veio com "sujeira" de alfa baixo (halo branco/vermelho/amarelo): corta e suaviza
    na = np.clip((A - 110.0) / 100.0, 0, 1)
    solid = na > 0.5
    lab, n = ndimage.label(solid, structure=np.ones((3, 3)))
    sizes = ndimage.sum(solid, lab, range(1, n + 1))
    keep = np.zeros(n + 1, bool)
    keep[1:] = sizes >= 40
    # linhas separadoras (largas e finas) saem
    objs = ndimage.find_objects(lab)
    for i, sl in enumerate(objs, 1):
        if sl is None: continue
        h = sl[0].stop - sl[0].start; w = sl[1].stop - sl[1].start
        if w > 150 and h < 16: keep[i] = False
    m = keep[lab]
    m = ndimage.binary_dilation(m, iterations=1)
    na = na * m
    a[..., 3] = na * 255
    return a.astype(np.uint8), lab, keep

def frames(a, keep_lab):
    lab, keep = keep_lab
    solid = (a[..., 3] > 127)
    lab2, n = ndimage.label(solid, structure=np.ones((3, 3)))
    objs = ndimage.find_objects(lab2)
    comps = []
    for i, sl in enumerate(objs, 1):
        area = int((lab2[sl] == i).sum())
        comps.append(dict(i=i, y0=sl[0].start, y1=sl[0].stop, x0=sl[1].start, x1=sl[1].stop, area=area))
    bodies = [c for c in comps if c['area'] >= 1200]
    small = [c for c in comps if c['area'] < 1200 and c['area'] >= 25]
    for c in small:
        cy = (c['y0'] + c['y1']) / 2; cx = (c['x0'] + c['x1']) / 2
        best = None; bd = 1e9
        for b in bodies:
            if not (b['y0'] - 40 <= cy <= b['y1'] + 10): continue
            dx = max(b['x0'] - cx, 0, cx - b['x1'])
            if dx < bd: bd = dx; best = b
        if best is not None and bd < 70:
            best.setdefault('extra', []).append(c)
    out = []
    for b in bodies:
        ids = [b['i']] + [c['i'] for c in b.get('extra', [])]
        x0 = min([b['x0']] + [c['x0'] for c in b.get('extra', [])]); x1 = max([b['x1']] + [c['x1'] for c in b.get('extra', [])])
        y0 = min([b['y0']] + [c['y0'] for c in b.get('extra', [])]); y1 = max([b['y1']] + [c['y1'] for c in b.get('extra', [])])
        out.append(dict(ids=ids, box=(x0, y0, x1, y1), body=(b['x0'], b['y0'], b['x1'], b['y1']), lab=lab2))
    # ordena por linha e depois por x
    def row(f):
        cy = (f['body'][1] + f['body'][3]) / 2
        for k, lim in enumerate(ROW_LIMITS):
            if cy < lim: return k
        return len(ROW_LIMITS)
    for f in out: f['row'] = row(f)
    out.sort(key=lambda f: (f['row'], f['body'][0]))
    return out, lab2


def hsv(rgb):
    mx = rgb.max(-1); mn = rgb.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    m = d > 1e-6
    hr = (mx == r) & m; hg = (mx == g) & m & ~hr; hb = m & ~hr & ~hg
    h[hr] = ((g - b)[hr] / d[hr]) % 6
    h[hg] = (b - r)[hg] / d[hg] + 2
    h[hb] = (r - g)[hb] / d[hb] + 4
    h = h * 60.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h, s, mx

# classes da máscara (canal R, filtro "nearest" no jogo)
KEEP, KIT1, KIT2, SKIN, HAIR = 0, 64, 128, 192, 255
# v19.6: número/escudo dourado da camisa (o jogo esconde quando o jogador não é o camisa 10)
NUM = 24

def classify(px):
    """px: HxWx4 uint8 -> máscara HxW uint8"""
    rgb = px[..., :3] / 255.0
    A = px[..., 3] > 100
    h, s, v = hsv(rgb)
    m = np.zeros(A.shape, np.uint8)
    edge = A & ~ndimage.binary_erosion(A, iterations=2)
    red = A & ((h < 11) | (h > 338)) & (s > 0.68) & (v > 0.2)
    yellow = A & (h >= 38) & (h < 70) & (s > 0.45) & (v > 0.45)
    skin = A & (h >= 10) & (h < 42) & (s > 0.22) & (s < 0.78) & (v >= 0.5)
    hair = A & (h >= 6) & (h < 45) & (s > 0.3) & (v >= 0.1) & (v < 0.5) & ~red
    dark = A & (v < 0.24) & ~hair
    # limpeza espacial: cabelo isolado vira pele (sombras do rosto/braço)
    dens = ndimage.uniform_filter(hair.astype(np.float32), 7)
    lonely = hair & (dens < 0.38)
    hair = hair & ~lonely
    skin = skin | (lonely & (v > 0.3))
    # reflexos avermelhados no meio do cabelo continuam sendo cabelo
    hd = ndimage.uniform_filter(hair.astype(np.float32), 9)
    blob = ndimage.binary_fill_holes(ndimage.binary_closing(hair, iterations=2))
    redhair = red & ((hd > 0.33) | blob) & (v < 0.62)
    hair = hair | redhair
    red = red & ~redhair
    dark = dark & ~(blob & (hd > 0.3))
    hair = hair | (blob & A & (v < 0.24) & (hd > 0.3))
    # só o "bloco" principal do cabelo (cabeça) é cabelo; manchas soltas no corpo voltam ao uniforme
    hl, hn = ndimage.label(ndimage.binary_closing(hair, iterations=1), structure=np.ones((3, 3)))
    if hn > 0:
        sz = ndimage.sum(np.ones_like(hl), hl, range(1, hn + 1))
        big = np.zeros(hn + 1, bool); big[1:] = sz >= max(60, sz.max() * 0.3)
        stray = hair & ~big[hl]
        hair = hair & big[hl]
        red = red | (stray & (v >= 0.18))
        dark = dark | (stray & (v < 0.18))
    # traços do rosto (olhos, sobrancelhas, boca) e gomos da bola não são uniforme
    skd = ndimage.uniform_filter(skin.astype(np.float32), 7)
    white = A & (s < 0.18) & (v > 0.62)
    wd = ndimage.uniform_filter(white.astype(np.float32), 7)
    dark = dark & ~(skd > 0.3) & ~(wd > 0.3)
    m[dark] = KIT2
    m[red] = KIT1
    m[hair] = HAIR
    m[skin] = SKIN
    m[yellow] = KEEP
    outline = edge & (v < 0.16)
    m[outline] = KEEP
    other = (m == KIT1) | (m == SKIN) | (m == HAIR)
    inner = (m == KIT2) & (v < 0.07) & ndimage.binary_dilation(other, iterations=1)
    m[inner] = KEEP
    # número e escudo dourados da camisa: amarelo encostado no uniforme (+ o contorno escuro deles)
    kit = (m == KIT1) | (m == KIT2)
    near_kit = ndimage.binary_dilation(kit, iterations=8)
    # núcleo dourado bem saturado (número e escudo); cresce 1 px para a borda laranja do desenho.
    # O brilho alaranjado do uniforme vermelho não tem núcleo dourado e fica de fora.
    core = A & (h >= 33) & (h < 62) & (s > 0.8) & (v > 0.6) & near_kit
    rim = A & (h >= 20) & (h < 62) & (s > 0.75) & (v > 0.4)
    gold = core | (ndimage.binary_dilation(core, iterations=1) & rim)
    gl, gn = ndimage.label(ndimage.binary_dilation(gold, iterations=1))
    if gn > 0:
        # cada mancha precisa estar cercada de uniforme (não é bola, luva nem reflexo da pele)
        ring_ok = np.zeros(gn + 1, bool)
        for i in range(1, gn + 1):
            blob = gl == i
            ring = ndimage.binary_dilation(blob, iterations=3) & ~blob & A
            body = ((m == SKIN) | (m == HAIR)) & ~rim
            if ring.sum() > 0 and kit[ring].mean() > 0.25 and body[ring].mean() < 0.3: ring_ok[i] = True
        gold = gold & ring_ok[gl]
        # + o contorno escuro e a borda alaranjada do desenho (até 2 px), senão sobra um "10" fantasma
        halo = ndimage.binary_dilation(gold, iterations=2) & A & (m != SKIN) & (m != HAIR)
        num = gold | (halo & ((v < 0.45) | ((h >= 12) & (h < 62) & (s > 0.55))))
        m[num] = NUM
    m[~A] = KEEP
    # sombras que não entraram em classe nenhuma (vermelho-escuro/marrom) herdam a classe vizinha
    gap = A & (m == KEEP) & ~outline & ~yellow & (v < 0.5) & (s > 0.25) & ((h < 45) | (h > 330))
    if gap.any() and (m != KEEP).any():
        _, (iy, ix) = ndimage.distance_transform_edt(m == KEEP, return_indices=True)
        m[gap] = m[iy[gap], ix[gap]]
    return m

ANIMS = {
    # nome: (linha, índices na linha, fps, loop)
    "frente": (0, [0], 1, True), "costas": (0, [4], 1, True),
    "andar": (1, [0, 1, 2, 3, 4, 5], 9, True),
    "correr": (1, [6, 7, 8, 9, 10, 11, 12], 13, True),
    "conduzir": (2, list(range(11)), 13, True),
    "chutar": (3, list(range(11)), 14, False),
    "passe": (4, list(range(11)), 14, False),
    "comemorar": (5, [0, 1, 2, 3], 8, False),
    "joelhada": (5, [0, 4, 5], 7, False),
    "bracos": (5, [6, 7, 8, 9, 10], 5, True),
    "carrinho": (6, [0, 1, 2, 3, 4], 11, False),
    "carrinho2": (6, [0, 1], 8, False),          # sem a bola do quadro 2 (a cena desenha a bola)
    "cabeceio": (6, [5, 6, 7, 8, 9, 10, 11], 11, False),
    "lesao": (6, [12, 13, 14, 15], 5, False),
}

def build(src, outd, dbg=None):
    import os
    os.makedirs(outd, exist_ok=True)
    im = Image.open(src)
    a, lab, keep = clean(im)
    fr, lab2 = frames(a, (lab, keep))
    rows = {}
    for f in fr: rows.setdefault(f['row'], []).append(f)
    need = sorted({(r, i) for (r, idx, _, _) in ANIMS.values() for i in idx})
    PAD = 3
    crops = {}
    for (r, i) in need:
        f = rows[r][i]
        x0, y0, x1, y1 = f['box']
        x0 -= PAD; y0 -= PAD; x1 += PAD; y1 += PAD
        sub = a[y0:y1, x0:x1].copy()
        own = np.isin(lab2[y0:y1, x0:x1], f['ids'])
        own = ndimage.binary_dilation(own, iterations=2)
        sub[..., 3] = np.where(own, sub[..., 3], 0)
        bx0, by0, bx1, by1 = f['body']
        # âncora estável: x = centro da cabeça (topo 28% do corpo), y = linha do chão da faixa
        body_m = (lab2[by0:by1, bx0:bx1] == f['ids'][0])
        top = body_m[: max(4, int((by1 - by0) * 0.28))]
        hx = bx0 + float(np.where(top)[1].mean()) if top.any() else (bx0 + bx1) / 2
        base = max(g['body'][3] for g in rows[r])
        if r == 0: base = by1
        anchor = (hx - x0, base - y0)
        crops[(r, i)] = (sub, anchor)
    # empacota em linhas (atlas)
    W = 1024; x = y = 0; rowh = 0; place = {}
    for k, (sub, anc) in crops.items():
        h, w = sub.shape[:2]
        if x + w > W: x = 0; y += rowh + 2; rowh = 0
        place[k] = (x, y, w, h); x += w + 2; rowh = max(rowh, h)
    H = y + rowh
    atlas = np.zeros((H, W, 4), np.uint8); mask = np.zeros((H, W, 3), np.uint8)
    for k, (sub, anc) in crops.items():
        x, y, w, h = place[k]
        atlas[y:y + h, x:x + w] = sub
        m = classify(sub)
        mask[y:y + h, x:x + w, 0] = m
    # pixels transparentes: cor da vizinhança (evita borda escura ao filtrar)
    Image.fromarray(atlas).save(os.path.join(outd, 'heroi_anim.png'), optimize=True)
    Image.fromarray(mask).save(os.path.join(outd, 'heroi_anim_mask.png'), optimize=True)
    meta = {"size": [W, H], "frames": {}, "anims": {}}
    for k, (sub, anc) in crops.items():
        x, y, w, h = place[k]
        meta["frames"]["%d_%d" % k] = [x, y, w, h, round(anc[0], 1), round(anc[1], 1)]
    meta["balls"] = {}
    for k, (sub, anc) in crops.items():
        wh = (sub[..., 3] > 128) & (sub[..., :3].min(-1) > 200)
        lb, nb = ndimage.label(ndimage.binary_closing(wh, iterations=2))
        for j in range(1, nb + 1):
            ys, xs = np.where(lb == j)
            w_ = xs.max() - xs.min() + 1; h_ = ys.max() - ys.min() + 1
            if len(ys) > 60 and 0.6 < w_ / h_ < 1.6 and xs.mean() > anc[0] + 6 and ys.mean() > anc[1] - 45:
                meta["balls"]["%d_%d" % k] = [round(float(xs.mean() - anc[0]), 1), round(float(ys.mean() - anc[1]), 1)]
    # a linha 0 (de frente / de costas) foi desenhada maior na folha: "k" iguala a altura à do andar
    walk_h = sorted(meta["frames"]["%d_%d" % (ANIMS["andar"][0], i)][5] for i in ANIMS["andar"][1])
    walk_h = walk_h[len(walk_h) // 2]
    for n, (r, idx, fps, loop) in ANIMS.items():
        meta["anims"][n] = {"frames": ["%d_%d" % (r, i) for i in idx], "fps": fps, "loop": loop}
        if r == 0:
            meta["anims"][n]["k"] = round(walk_h / meta["frames"]["%d_%d" % (r, idx[0])][5], 3)
    return meta, atlas, mask

def hero_colors(body_png):
    px = np.array(Image.open(body_png).convert('RGBA'))
    A = px[..., 3] > 200
    ys, xs = np.where(A)
    y0, y1 = ys.min(), ys.max()
    rgb = px[..., :3] / 255.0
    h, s, v = hsv(rgb)
    skin = A & (h >= 8) & (h < 45) & (s > 0.2) & (s < 0.8) & (v > 0.3)
    sk = rgb[skin]
    lum = sk.mean(1)
    sk = sk[(lum > np.percentile(lum, 50)) & (lum < np.percentile(lum, 90))]
    top = np.zeros_like(A); top[y0:y0 + int((y1 - y0) * 0.075)] = True
    hairm = A & top & (v > 0.06)
    hr = rgb[hairm]
    l2 = hr.mean(1)
    hr = hr[(l2 > np.percentile(l2, 40)) & (l2 < np.percentile(l2, 85))]
    to = lambda c: '#%02x%02x%02x' % tuple(int(round(x * 255)) for x in c)
    return to(np.median(sk, 0)), to(np.median(hr, 0))

if __name__ == '__main__':
    import os
    src, outd = sys.argv[1], sys.argv[2]
    meta, atlas, mask = build(src, outd)
    # tons médios por herói, conferidos à mão contra corpo.webp (a amostragem automática pegava o
    # reflexo do topo do cabelo). "" = mantém a cor original da folha (Rafa é o próprio modelo).
    heroes = {
        "M01": {"skin": "", "hair": ""},
        "M02": {"skin": "", "hair": "#d8a845"},
        "M03": {"skin": "", "hair": "#9c4526"},
        "M04": {"skin": "", "hair": "#40271b"},
        "M05": {"skin": "#8a4f33", "hair": "#211915"},
    }
    meta["heroes"] = heroes
    # tons de referência da folha por classe (mediana), para o shader manter o sombreado
    a8 = np.array(Image.open(os.path.join(outd, 'heroi_anim.png'))).astype(np.float32) / 255
    mk = np.array(Image.open(os.path.join(outd, 'heroi_anim_mask.png')))[..., 0]
    ref = {}
    for name, k in (("kit1", KIT1), ("kit2", KIT2), ("skin", SKIN), ("hair", HAIR)):
        px = a8[mk == k][:, :3]
        ref[name] = '#%02x%02x%02x' % tuple(int(round(x * 255)) for x in np.median(px, 0))
    meta["ref"] = ref
    meta["fonte"] = "Folha de sprites enviada pelo usuário (HUGO GAME STUDIO), v19.5"
    json.dump(meta, open(sys.argv[3], 'w'), ensure_ascii=False, indent=1)
    print(len(meta['frames']), 'quadros no atlas', meta['size'], heroes)
