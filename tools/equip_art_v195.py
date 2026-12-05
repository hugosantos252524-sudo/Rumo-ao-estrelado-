#!/usr/bin/env python3
"""v19.5: transforma as artes de equipamento em ícones 192x192 (assets/items/<ID>.webp).

Fontes:
  * chuteiras e caneleiras: folhas enviadas pelo dono do jogo (HUGO GAME STUDIO). As artes com marca
    registrada real (logotipo "swoosh" e as "três listras") ficam DE FORA: não aparecem nas tabelas.
  * luvas de goleiro: "Basic Soccer Pack" de looneybits (OpenGameArt, CC0 1.0).

As folhas já vêm com transparência; o script isola cada peça (maior componente da célula), corta,
reduz com alfa pré-multiplicado (sem franja colorida) e centraliza no quadro de 192 px.

Uso:
  python3 tools/equip_art_v195.py <chuteiras.png> <caneleiras_a.png> <caneleiras_b.png> \
      <luvas_sprite_map.png> assets/items [previa.png]
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

# (linha, coluna), 1 = primeira. Folha de chuteiras: 5 colunas x 4 linhas (chuteira + sola em cada célula).
CLEATS = {
    "EQ-CHU-001": (4, 4), "EQ-CHU-002": (1, 2), "EQ-CHU-003": (3, 2), "EQ-CHU-004": (3, 1),
    "EQ-CHU-005": (2, 3), "EQ-CHU-006": (3, 3), "EQ-CHU-007": (2, 5), "EQ-CHU-008": (2, 1),
    "EQ-CHU-009": (1, 4), "EQ-CHU-010": (4, 3), "EQ-CHU-011": (4, 1), "EQ-CHU-012": (4, 5),
    "EQ-CHU-014": (3, 4),
}  # EQ-CHU-013 (Sombra Negra) mantém a arte que já tinha
CLEATS_SKIPPED = [(1, 1), (1, 3), (1, 5), (2, 2), (2, 4), (3, 5), (4, 2)]  # marcas registradas
# Folhas de caneleiras: 5 colunas x 2 linhas.
SHIN_A = {
    "EQ-CAN-001": (2, 4), "EQ-CAN-002": (2, 1), "EQ-CAN-004": (2, 2), "EQ-CAN-005": (1, 5),
    "EQ-CAN-010": (2, 5), "EQ-CAN-015": (1, 1), "EQ-CAN-016": (1, 2), "EQ-CAN-017": (2, 3),
}
SHIN_A_SKIPPED = [(1, 3), (1, 4)]  # "swoosh" e três listras
SHIN_B = {
    "EQ-CAN-003": (1, 3), "EQ-CAN-006": (2, 5), "EQ-CAN-007": (1, 1), "EQ-CAN-008": (1, 2),
    "EQ-CAN-009": (1, 4), "EQ-CAN-011": (1, 5), "EQ-CAN-012": (2, 3), "EQ-CAN-013": (2, 4),
    "EQ-CAN-014": (2, 1), "EQ-CAN-018": (2, 2),
}
# Luvas (pares) no sprite_map do Basic Soccer Pack (1751x1979): caixa x0, y0, x1, y1.
GLOVES = {
    "EQ-LUV-001": (80, 840, 460, 1090),     # cinza e preta
    "EQ-LUV-002": (920, 840, 1300, 1090),   # verde e preta
    "EQ-LUV-003": (500, 1100, 900, 1440),   # preta e amarela
    "EQ-LUV-004": (80, 600, 460, 820),      # branca e azul
    "EQ-LUV-005": (500, 600, 880, 820),     # vermelha e azul
    "EQ-LUV-006": (920, 600, 1300, 820),    # preta com faixas
}

SIZE = 192


def load(p):
    a = np.array(Image.open(p).convert("RGBA"))
    # alfa das folhas vai até ~252: normaliza para opaco de verdade
    al = a[..., 3].astype(np.float32)
    top = max(float(np.percentile(al[al > 0], 99)), 1.0)
    a[..., 3] = np.clip(al * 255.0 / top, 0, 255).astype(np.uint8)
    return a


def isolate(cell, pick):
    """Mantém só a peça escolhida por `pick(labels, n)` (com a borda suave em volta)."""
    solid = cell[..., 3] > 100
    lab, n = ndimage.label(solid)
    if n == 0:
        return None
    keep = pick(lab, n)
    if not np.any(keep):
        return None
    keep = ndimage.binary_fill_holes(keep)
    soft = ndimage.binary_dilation(keep, iterations=5)
    out = cell.copy()
    out[..., 3] = np.where(soft, out[..., 3], 0)
    return out


def largest(min_cx=None, max_cx=None):
    def f(lab, n):
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        cms = ndimage.center_of_mass(np.ones_like(lab), lab, range(1, n + 1))
        best, bs = 0, 0
        for i in range(n):
            cx = cms[i][1] / lab.shape[1]
            if min_cx is not None and cx < min_cx: continue
            if max_cx is not None and cx > max_cx: continue
            if sizes[i] > bs:
                best, bs = i + 1, sizes[i]
        return lab == best if best else np.zeros_like(lab, bool)
    return f


def big_parts(min_area):
    def f(lab, n):
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        return np.isin(lab, [i + 1 for i in range(n) if sizes[i] >= min_area])
    return f


def fit(rgba, max_w, max_h):
    ys, xs = np.where(rgba[..., 3] > 6)
    crop = Image.fromarray(rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")
    k = min(max_w / crop.width, max_h / crop.height)
    # redução com alfa pré-multiplicado: a cor do fundo escondido não vaza para a borda
    small = crop.convert("RGBa").resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.alpha_composite(small, ((SIZE - small.width) // 2, (SIZE - small.height) // 2))
    return out


def cells(a, cols, rows):
    h, w = a.shape[:2]
    cw, ch = w / cols, h / rows
    def get(r, c):
        return a[int((r - 1) * ch):int(r * ch), int((c - 1) * cw):int(c * cw)]
    return get


def main():
    cleats, shin_a, shin_b, gloves, outdir = sys.argv[1:6]
    prev = sys.argv[6] if len(sys.argv) > 6 else ""
    made = {}
    g = cells(load(cleats), 5, 4)
    for iid, (r, c) in CLEATS.items():
        # a chuteira é a peça grande do lado esquerdo da célula (a sola fica à direita). O brilho da
        # chuteira de ouro liga as duas peças: corta na coluna mais vazia entre elas.
        cell = g(r, c).copy()
        w = cell.shape[1]
        cnt = (cell[..., 3] > 100).sum(0)
        lo, hi = int(w * 0.66), int(w * 0.86)
        cut = lo + int(np.argmin(cnt[lo:hi]))
        cell[:, cut:, 3] = 0
        piece = isolate(cell, largest(max_cx=0.62))
        made[iid] = fit(piece, 184, 150)
    for sheet, table in ((shin_a, SHIN_A), (shin_b, SHIN_B)):
        g = cells(load(sheet), 5, 2)
        for iid, (r, c) in table.items():
            piece = isolate(g(r, c), largest())
            made[iid] = fit(piece, 150, 184)
    ga = load(gloves)
    for iid, (x0, y0, x1, y1) in GLOVES.items():
        piece = isolate(ga[y0:y1, x0:x1], big_parts(1500))
        made[iid] = fit(piece, 184, 160)
    for iid, im in made.items():
        im.save("%s/%s.webp" % (outdir, iid), "WEBP", quality=92, method=6)
    print(len(made), "ícones gerados")
    if prev:
        ids = sorted(made)
        cols = 8
        sheet = Image.new("RGBA", (cols * SIZE, ((len(ids) + cols - 1) // cols) * SIZE), (34, 36, 44, 255))
        for i, iid in enumerate(ids):
            sheet.alpha_composite(made[iid], ((i % cols) * SIZE, (i // cols) * SIZE))
        sheet.convert("RGB").save(prev)


if __name__ == "__main__":
    main()
