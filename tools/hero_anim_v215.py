"""v21.5: recorta as 15 folhas de animação do herói enviadas pelo usuário (HUGO GAME STUDIO) e monta
o SEGUNDO atlas do HeroAnim (heroi_anim2.png + máscara de materiais), sem mexer no primeiro.

Cada folha tem 8 quadros lado a lado (2172 x 724). Algumas vieram com fundo transparente e outras
com fundo preto e legendas embaixo. A ferramenta:
  - tira o fundo preto por preenchimento a partir das bordas (o preto do uniforme fica, porque
    tem contorno);
  - corta as legendas e os números (caixas vermelhas embaixo de cada quadro);
  - tira a grama embaixo dos pés (o jogo desenha o próprio gramado);
  - separa os 8 quadros pela coluna e usa a MESMA linha do chão para a folha toda, então o
    salto, o mergulho e a bicicleta continuam no ar como foram desenhados;
  - deixa de fora o quadro final com gol e goleiro (o jogo tem a própria cena do gol);
  - reduz pela metade e gera a máscara (uniforme, pele, cabelo) com o mesmo classificador da
    v19.5. O adversário de branco e azul dos duelos fica com as cores dele (máscara neutra).

Uso: python3 tools/hero_anim_v215.py <pasta_das_folhas> <saida_dir> <hero_anim.json> [--debug d.png]
"""
import sys, os, json
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hero_anim_v195 import classify, hsv, KEEP  # noqa: E402

SCALE = 0.5
# ponto do contato com a bola no quadro "hit", como fração do retângulo do quadro (x, y), medido
# à mão nas folhas (no quadro do contato o clarão cobre a bola e a detecção automática erra)
CONTACT = {
    "cabeceio_alto": (0.78, 0.04), "cabeceio_hd": (0.93, 0.14), "interceptar": (0.74, 0.92),
    "carrinho_hd": (0.82, 0.9), "peixinho": (0.95, 0.2), "bicicleta": (0.62, 0.02),
    "voleio": (0.97, 0.42), "colocado": (0.84, 0.86), "elastico": (0.42, 0.9),
    "pedalada": (0.3, 0.9), "proteger": (0.5, 0.92),
}
# folha: (nome da animação, quadros usados, fps, loop, quadro do contato com a bola ou -1, duelo)
SHEETS = {
    "01": ("cabeceio_alto", list(range(8)), 11, False, 5, False),
    "02": ("cabeceio_hd", list(range(8)), 11, False, 4, False),
    "03": ("interceptar", [0, 2, 3, 4, 5, 6, 7], 11, False, 2, True),
    "04": ("carrinho_hd", list(range(8)), 11, False, 4, True),
    "05": ("peixinho", list(range(7)), 11, False, 4, False),
    "06": ("bicicleta", list(range(7)), 10, False, 4, False),
    "07": ("voleio", list(range(7)), 11, False, 4, False),
    "08": ("colocado", list(range(7)), 11, False, 4, False),
    "09": ("elastico", list(range(8)), 10, False, 3, True),
    "10": ("pedalada", list(range(8)), 10, False, 5, True),
    "11": ("proteger", list(range(8)), 9, False, 5, True),
    "12": ("correr_costas", list(range(8)), 12, True, -1, False),
    "13": ("correr_frente", list(range(8)), 12, True, -1, False),
    "14": ("arrancada", list(range(8)), 11, False, -1, False),
    "15": ("pose", [0], 1, True, -1, False),
}


def alpha_of(im):
    """Alfa do quadro: o próprio, ou fundo preto/branco tirado por preenchimento a partir da borda."""
    a = np.array(im.convert('RGBA')).astype(np.int32)
    if im.mode == 'RGBA' and (a[..., 3] < 10).mean() > 0.2:
        al = a[..., 3].astype(np.float32)
        al[al < 40] = 0
        return a.astype(np.uint8), al
    rgb = a[..., :3]
    corner = rgb[2, 2]
    if corner.mean() > 200:   # fundo branco (a pose)
        bgc = (rgb.min(-1) > 236) & (rgb.max(-1) - rgb.min(-1) < 14)
    else:
        bgc = rgb.max(-1) < 16
    seed = np.zeros(bgc.shape, bool)
    seed[0, :] = seed[-1, :] = seed[:, 0] = seed[:, -1] = True
    lab, n = ndimage.label(bgc)
    ids = np.unique(lab[seed & bgc])
    bg = np.isin(lab, ids[ids > 0])
    # bolsões grandes de fundo presos entre braço e corpo também saem
    # (só o preto puro do fundo: o preto do uniforme fica entre 11 e 60; a pose de fundo branco
    # tem calção preto puro e não passa por aqui)
    pure = rgb.max(-1) <= 6
    pl, pn = ndimage.label(pure)
    if pn and corner.mean() <= 200:
        big = ndimage.sum(pure, pl, range(1, pn + 1))
        holes = np.zeros(pn + 1, bool)
        holes[1:] = big > 2500
        bg |= holes[pl]
    al = np.where(bg, 0.0, 255.0).astype(np.float32)
    # borda suave de 1 px
    edge = ndimage.binary_dilation(bg, iterations=1) & ~bg
    al[edge] = 150
    return a.astype(np.uint8), al


def strip(a, al):
    """Tira legendas, números, grama e o quadro do gol; devolve o alfa limpo e a linha do chão."""
    H, W = al.shape
    rgb = a[..., :3] / 255.0
    h, s, v = hsv(rgb)
    solid = al > 100
    # caixas de legenda: componentes largos e baixos na metade de baixo, com borda vermelha
    lab, n = ndimage.label(solid, structure=np.ones((3, 3)))
    cut = H
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if sl is None: continue
        y0, y1 = sl[0].start, sl[0].stop
        x0, x1 = sl[1].start, sl[1].stop
        hh, ww = y1 - y0, x1 - x0
        if y0 > H * 0.6 and hh < 150 and ww > 50:
            reg = (lab[sl] == i)
            redf = ((((h[sl] < 12) | (h[sl] > 340)) & (s[sl] > 0.6) & (v[sl] > 0.45)) & reg).mean() / max(reg.mean(), 1e-6)
            if redf > 0.08: cut = min(cut, y0)
    al = al.copy()
    al[max(0, cut - 6):] = 0
    # grama (verde e oliva) embaixo dos pés: só manchas verdes grandes, ou qualquer verde na faixa
    # do chão. O preto do uniforme tem tom esverdeado de ruído e não pode sumir.
    green = (h > 50) & (h < 160) & (s > 0.3) & (v > 0.16) & (al > 0)
    gl, gn = ndimage.label(ndimage.binary_closing(green, iterations=2))
    if gn:
        gsz = ndimage.sum(green, gl, range(1, gn + 1))
        bigg = np.zeros(gn + 1, bool)
        bigg[1:] = gsz > 120
        al[bigg[gl] & green] = 0
    rows = np.where((al > 100).any(1))[0]
    if len(rows):
        band = np.zeros(al.shape, bool)
        band[max(0, cut - 70):cut] = True
        al[band & (h > 45) & (h < 165) & (s > 0.18) & (v > 0.1)] = 0
    # restos pequenos soltos
    solid = al > 100
    lab, n = ndimage.label(solid, structure=np.ones((3, 3)))
    if n:
        sz = ndimage.sum(solid, lab, range(1, n + 1))
        keep = np.zeros(n + 1, bool)
        keep[1:] = sz >= 30
        al[~keep[lab] & solid] = 0
    return al, cut


def frame_cells(al, ncell=8, hard=False, split=False):
    """Agrupa os componentes por coluna (centro x) e devolve as máscaras de cada quadro. Nos duelos
    (herói encostado no marcador) corta pela coluna, que é como a folha foi desenhada."""
    H, W = al.shape
    solid = al > 100
    if hard:
        cw = W / float(ncell)
        out = []
        for k in range(ncell):
            x0, x1 = int(k * cw), int((k + 1) * cw)
            c = np.zeros_like(solid)
            c[:, x0:x1] = solid[:, x0:x1]
            # lascas do quadro vizinho cortadas na borda da coluna saem
            lb, nb = ndimage.label(c, structure=np.ones((3, 3)))
            if nb:
                szs = ndimage.sum(c, lb, range(1, nb + 1))
                big = float(szs.max())
                for i, sl in enumerate(ndimage.find_objects(lb), 1):
                    if sl is None: continue
                    w = sl[1].stop - sl[1].start
                    edge = sl[1].start <= x0 + 1 or sl[1].stop >= x1 - 1
                    # na borda, só fica o que tem tamanho de corpo (o marcador cortado pela folha)
                    if edge and (w < 45 or szs[i - 1] < big * 0.18):
                        c[sl][lb[sl] == i] = False
            out.append(c)
        return out
    # sem dilatar: nas acrobacias (bicicleta) dois quadros vizinhos quase se encostam
    lab, n = ndimage.label(solid, structure=np.ones((3, 3)))
    cw = W / float(ncell)
    cells = [np.zeros_like(solid) for _ in range(ncell)]
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if sl is None: continue
        reg = (lab[sl] == i) & solid[sl]
        area = int(reg.sum())
        if area < 30: continue
        # bloco largo demais (dois quadros encostados): corta no vale perto de cada divisa
        xa, xb = sl[1].start, sl[1].stop
        cuts = [xa]
        if split and xb - xa > cw * 1.3:
            prof = reg.sum(0)
            for kb in range(1, ncell):
                bx = int(kb * cw)
                if xa + 30 < bx < xb - 30:
                    lo, hi = max(xa + 10, bx - 90), min(xb - 10, bx + 90)
                    cuts.append(lo + int(np.argmin(prof[lo - xa:hi - xa])))
        cuts.append(xb)
        for j in range(len(cuts) - 1):
            part = np.zeros_like(reg)
            part[:, cuts[j] - xa:cuts[j + 1] - xa] = reg[:, cuts[j] - xa:cuts[j + 1] - xa]
            if part.sum() < 30: continue
            ys, xs = np.where(part)
            cx = xs.mean() + xa
            k = min(ncell - 1, int(cx // cw))
            cells[k][sl] |= part
    return cells


def opponent_mask(px, A):
    """Pixels do adversário (camisa branca e calção azul) nos duelos: Voronoi entre sementes."""
    rgb = px[..., :3] / 255.0
    h, s, v = hsv(rgb)
    blue = A & (h > 195) & (h < 255) & (s > 0.35) & (v > 0.2)
    white = A & (s < 0.16) & (v > 0.78)
    wl, wn = ndimage.label(white)
    if wn:
        sz = ndimage.sum(white, wl, range(1, wn + 1))
        big = np.zeros(wn + 1, bool)
        big[1:] = sz > 250
        white = big[wl]
    opp = blue | white
    red = A & ((h < 12) | (h > 338)) & (s > 0.6) & (v > 0.25)
    if not opp.any(): return np.zeros(A.shape, bool)
    d_opp = ndimage.distance_transform_edt(~opp)
    d_me = ndimage.distance_transform_edt(~red) if red.any() else np.full(A.shape, 1e9)
    return A & (d_opp < d_me * 0.9)


def clean_mask(m, sub):
    """Máscara mais limpa para a arte pintada das folhas novas: reflexos vermelhos dentro do
    cabelo viram cabelo e pontos soltos de uniforme (ruído da pintura) somem."""
    from hero_anim_v195 import KIT1, KIT2, HAIR, SKIN
    A = sub[..., 3] > 100
    hair = m == HAIR
    if hair.any():
        hl, hn = ndimage.label(ndimage.binary_closing(hair, iterations=2))
        sz = ndimage.sum(hair, hl, range(1, hn + 1))
        big = np.zeros(hn + 1, bool)
        big[1:] = sz >= max(40, sz.max() * 0.25)
        zone = ndimage.binary_fill_holes(ndimage.binary_dilation(big[hl], iterations=6))
        m[zone & (m == KIT1) & A] = HAIR
    for cls in (KIT1, KIT2):
        c = m == cls
        dens = ndimage.uniform_filter(c.astype(np.float32), 5)
        lone = c & (dens < 0.3)
        m[lone] = 0
        # buracos pequenos dentro do uniforme também viram uniforme
        fill = (~c) & (dens > 0.7) & A & (m == 0)
        m[fill] = cls
    return m


def build(src_dir, outd, dbg=None):
    os.makedirs(outd, exist_ok=True)
    crops = {}
    anims = {}
    for sid, (name, idx, fps, loop, hit, duel) in SHEETS.items():
        im = Image.open(os.path.join(src_dir, sid + '.png'))
        a, al = alpha_of(im)
        if sid == "15":
            al2 = al
            cells = [al2 > 100]
        else:
            al2, cut = strip(a, al)
            if sid in ("05", "06", "07", "08"):
                # o 8o quadro dessas folhas é a bola no gol, com goleiro: o jogo tem a cena própria
                Hh, Ww = al2.shape
                cut_x = int(Ww * 7 / 8.0) - 4
                # a trave começa antes da última coluna: acha a coluna vertical clara (poste)
                rgbf = a[..., :3] / 255.0
                hh_, ss_, vv_ = hsv(rgbf)
                light = (al2 > 100) & (ss_ < 0.2) & (vv_ > 0.55)
                band = light[int(Hh * 0.12):int(Hh * 0.62)]
                for xx in range(int(Ww * 0.72), cut_x):
                    if band[:, max(0, xx - 1):xx + 2].any(1).sum() > 110:
                        cut_x = xx - 3
                        break
                al2[:, cut_x:] = 0
            cells = frame_cells(al2, hard=duel, split=(sid == "06"))
        # linha do chão da folha: a base mais comum dos quadros em pé (mediana das bases)
        bottoms = []
        for c in cells:
            ys = np.where(c.any(1))[0]
            if len(ys): bottoms.append(ys.max())
        ground = float(np.percentile(bottoms, 75)) if bottoms else float(al.shape[0])
        W = al.shape[1]
        cw = W / float(len(cells))
        keys = []
        for i in idx:
            c = cells[i]
            if not c.any(): continue
            own = ndimage.binary_dilation(c, iterations=2)
            ys, xs = np.where(own)
            y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
            sub = a[y0:y1, x0:x1].copy()
            sub[..., 3] = np.where(own[y0:y1, x0:x1], al2[y0:y1, x0:x1], 0).astype(np.uint8)
            cx = (i + 0.5) * cw if sid != "15" else (x0 + x1) / 2.0
            anc = ((cx - x0) * SCALE, (ground - y0) * SCALE)
            img = Image.fromarray(sub).resize((max(1, round(sub.shape[1] * SCALE)), max(1, round(sub.shape[0] * SCALE))), Image.LANCZOS)
            sub2 = np.array(img)
            # alfa limpo depois da redução (sem halo escuro de baixa opacidade)
            sa = sub2[..., 3].astype(np.float32)
            sa[sa < 50] = 0
            sub2[..., 3] = sa.astype(np.uint8)
            k = "h%s_%d" % (sid, i)
            crops[k] = (sub2, anc, duel)
            keys.append(k)
        anims[name] = {"frames": keys, "fps": fps, "loop": loop, "h0": crops[keys[0]][1][1]}
        if hit >= 0:
            anims[name]["hit"] = hit
            anims[name]["contact"] = list(CONTACT.get(name, (0.8, 0.9)))
        if duel: anims[name]["duel"] = True
    # empacota
    Wd = 2048
    x = y = rowh = 0
    place = {}
    for k in sorted(crops, key=lambda q: -crops[q][0].shape[0]):
        hh, ww = crops[k][0].shape[:2]
        if x + ww > Wd: x = 0; y += rowh + 2; rowh = 0
        place[k] = (x, y, ww, hh); x += ww + 2; rowh = max(rowh, hh)
    Hd = y + rowh
    atlas = np.zeros((Hd, Wd, 4), np.uint8)
    mask = np.zeros((Hd, Wd, 3), np.uint8)
    for k, (sub, anc, duel) in crops.items():
        x, y, ww, hh = place[k]
        atlas[y:y + hh, x:x + ww] = sub
        m = clean_mask(classify(sub), sub)
        if duel:
            m[opponent_mask(sub, sub[..., 3] > 100)] = KEEP
        mask[y:y + hh, x:x + ww, 0] = m
    Image.fromarray(atlas).save(os.path.join(outd, 'heroi_anim2.png'), optimize=True)
    Image.fromarray(mask).save(os.path.join(outd, 'heroi_anim2_mask.png'), optimize=True)
    frames = {}
    for k, (sub, anc, duel) in crops.items():
        x, y, ww, hh = place[k]
        frames[k] = [x, y, ww, hh, round(anc[0], 1), round(anc[1], 1), 1]
    balls = {}
    for k, (sub, anc, duel) in crops.items():
        b = find_ball(sub)
        if b is not None:
            balls[k] = [round(b[0] - anc[0], 1), round(b[1] - anc[1], 1)]
    if dbg:
        from PIL import ImageDraw
        sheet = Image.new('RGBA', (Wd, Hd), (40, 120, 50, 255))
        sheet.alpha_composite(Image.fromarray(atlas))
        dr = ImageDraw.Draw(sheet)
        for k, (bx, by) in balls.items():
            x, y, ww, hh = place[k]
            ax, ay = crops[k][1]
            cx, cy = x + ax + bx, y + ay + by
            dr.ellipse((cx - 14, cy - 14, cx + 14, cy + 14), outline=(255, 255, 0, 255), width=3)
        sheet.save(dbg)
    return frames, anims, atlas, mask, balls


def find_ball(sub):
    """Centro da bola (branca com gomos pretos, redonda) no quadro, ou None."""
    A = sub[..., 3] > 120
    rgb = sub[..., :3] / 255.0
    h, s, v = hsv(rgb)
    white = A & (s < 0.22) & (v > 0.7)
    dark = A & (v < 0.3)
    cand = ndimage.binary_closing(white | dark, iterations=1) & A
    lab, n = ndimage.label(ndimage.binary_closing(white, iterations=3))
    best = None
    bs = 0.0
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if sl is None: continue
        hh = sl[0].stop - sl[0].start
        ww = sl[1].stop - sl[1].start
        if hh < 9 or ww < 9 or hh > 46 or ww > 46: continue
        if not 0.7 < ww / float(hh) < 1.43: continue
        box = cand[sl]
        fill = box.mean()
        dk = (dark[sl] & ndimage.binary_erosion(np.ones_like(box), iterations=2)).mean()
        wh = white[sl].mean()
        if fill < 0.55 or dk < 0.06 or wh < 0.3: continue
        # a bola tem fundo em volta; as letras do calção ficam cercadas de uniforme
        y0, y1 = max(0, sl[0].start - 5), min(A.shape[0], sl[0].stop + 5)
        x0, x1 = max(0, sl[1].start - 5), min(A.shape[1], sl[1].stop + 5)
        ring = np.ones((y1 - y0, x1 - x0), bool)
        ring[sl[0].start - y0 + 2:sl[0].stop - y0 - 2, sl[1].start - x0 + 2:sl[1].stop - x0 - 2] = False
        if (~A[y0:y1, x0:x1])[ring].mean() < 0.25: continue
        score = fill + dk
        if score > bs:
            bs = score
            best = ((sl[1].start + sl[1].stop) / 2.0, (sl[0].start + sl[0].stop) / 2.0)
    return best


if __name__ == '__main__':
    src, outd, metap = sys.argv[1], sys.argv[2], sys.argv[3]
    dbg = sys.argv[sys.argv.index('--debug') + 1] if '--debug' in sys.argv else None
    frames, anims, atlas, mask, balls = build(src, outd, dbg)
    meta = json.load(open(metap, encoding='utf-8'))
    # tira o que a versão anterior desta ferramenta tenha posto e põe de novo
    meta["frames"] = {k: v for k, v in meta["frames"].items() if not k.startswith("h")}
    meta["anims"] = {k: v for k, v in meta["anims"].items() if not v.get("hd")}
    meta["frames"].update(frames)
    meta["balls"] = {k: v for k, v in meta.get("balls", {}).items() if not k.startswith("h")}
    # altura de referência: o andar do primeiro atlas; "k" deixa as poses novas do mesmo tamanho
    walk = sorted(meta["frames"][f][5] for f in meta["anims"]["andar"]["frames"])
    walk_h = walk[len(walk) // 2]
    # cada folha foi desenhada num tamanho: "k" iguala a altura do 1o quadro (em pé ou correndo)
    # à do andar do primeiro atlas
    for n, a in anims.items():
        a["hd"] = True
        a["k"] = round(walk_h * 1.04 / float(a.pop("h0")), 3)
        meta["anims"][n] = a
    # tons de referência do atlas novo (mediana por classe), para o shader manter o sombreado
    a8 = atlas.astype(np.float32) / 255
    mk = mask[..., 0]
    ref2 = {}
    from hero_anim_v195 import KIT1, KIT2, SKIN, HAIR
    for name, kk in (("kit1", KIT1), ("kit2", KIT2), ("skin", SKIN), ("hair", HAIR)):
        px = a8[mk == kk][:, :3]
        ref2[name] = '#%02x%02x%02x' % tuple(int(round(x * 255)) for x in np.median(px, 0))
    meta["ref_hd"] = ref2
    meta["size_hd"] = [int(atlas.shape[1]), int(atlas.shape[0])]
    meta["fonte_hd"] = "15 folhas de animação enviadas pelo usuário (HUGO GAME STUDIO), v21.5"
    json.dump(meta, open(metap, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(len(frames), 'quadros novos', meta["size_hd"], ref2, {n: (len(a["frames"]), a["k"]) for n, a in anims.items()})
