"""Gera a arte dos cards do jogador (bronze, prata, ouro, elite) — v13.

Card no jogo: 340x482 (PlayerCard). A arte sai em 600x850 (mesma proporção), desenhada
em 2x e reduzida (bordas suaves). Camadas:
  - formato de escudo com entalhe no topo e ponta embaixo;
  - metal escovado em gradiente diagonal + faixa de brilho + textura fina;
  - brilho radial atrás do retrato e raios sutis;
  - moldura dupla (linha clara por dentro, contorno escuro);
  - painel para os atributos (claro nos cards metálicos, escuro no elite) — leitura fácil;
  - divisórias da coluna da esquerda (OVR / posição / escudo / bandeira) e faixa da categoria.
Uso: python3 tools_gen_cards.py
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

G = os.path.dirname(os.path.abspath(__file__))
CW, CH = 340.0, 482.0           # coordenadas do card no jogo
OUT_W, OUT_H = 600, 850
SS = 2                          # supersampling
W, H = OUT_W * SS, OUT_H * SS
K = W / CW                      # card -> pixels

TIERS = {
    # nome: (claro, escuro, acento claro, contorno, painel(rgba), linha do painel, brilho, padrão)
    "bronze": ("#f3c99c", "#9a5a2e", "#ffe2c2", "#4a2610", (255, 236, 214, 92), (255, 226, 194, 170), 0.20, (255, 230, 200, 26)),
    "prata": ("#f7f9fc", "#97a1b1", "#ffffff", "#3c4452", (255, 255, 255, 96), (255, 255, 255, 190), 0.24, (255, 255, 255, 30)),
    "ouro": ("#fff3b0", "#c58f22", "#fffbe0", "#5a3d06", (255, 250, 220, 100), (255, 247, 205, 200), 0.26, (255, 248, 210, 32)),
    "elite": ("#5a0c18", "#0a0204", "#f5c542", "#000000", (0, 0, 0, 105), (245, 197, 66, 170), 0.16, (255, 60, 80, 26)),
}


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def P(x, y):
    return (x * K, y * K)


def bez(p0, p1, p2, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        out.append((x, y))
    return out


def shape(inset=0.0):
    """Contorno do card (coordenadas do card), encolhido 'inset' unidades para dentro."""
    i = inset
    pts = []
    # topo: canto chanfrado, entalhe central suave
    pts += [(30 + i, 0 + i), (128, 0 + i)]
    pts += bez((128, 0 + i), (150, 14 + i), (170, 14 + i), 10)[1:]
    pts += bez((170, 14 + i), (190, 14 + i), (212, 0 + i), 10)[1:]
    pts += [(310 - i, 0 + i), (340 - i, 30 + i)]
    # lado direito e ponta embaixo
    pts += [(340 - i, 392 - i * 0.3)]
    pts += bez((340 - i, 392 - i * 0.3), (336 - i, 446 - i * 0.6), (170, 482 - i * 1.2), 28)[1:]
    pts += bez((170, 482 - i * 1.2), (4 + i, 446 - i * 0.6), (0 + i, 392 - i * 0.3), 28)[1:]
    pts += [(0 + i, 30 + i)]
    return [P(x, y) for x, y in pts]


def mask_of(poly):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def gen(name):
    light, dark, accent, edge, panel, panel_line, sheen_a, pattern = TIERS[name]
    L = np.array(hexc(light)[:3], dtype=np.float32)
    D = np.array(hexc(dark)[:3], dtype=np.float32)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # gradiente diagonal (claro em cima à esquerda)
    t = np.clip((xx / W) * 0.35 + (yy / H) * 0.85, 0, 1)[..., None]
    base = L * (1 - t) + D * t
    # metal escovado: variação fina por linha, levemente borrada na horizontal
    rng = np.random.default_rng({"bronze": 1, "prata": 2, "ouro": 3, "elite": 4}[name])
    rows = rng.normal(0, 1, (H, 1)).astype(np.float32)
    rows = np.convolve(rows[:, 0], np.ones(3) / 3, mode="same")[:, None]
    grain = rng.normal(0, 1, (H, W)).astype(np.float32) * 0.35
    brushed = (rows * 5.0 + grain * 2.0)[..., None]
    base = base + brushed * (0.6 if name != "elite" else 0.35)
    # brilho radial atrás do retrato (lado direito, alto)
    cx, cy = 216 * K, 138 * K
    r = np.sqrt((xx - cx) ** 2 + ((yy - cy) * 1.05) ** 2) / (150 * K)
    glow = np.clip(1 - r, 0, 1) ** 1.6
    gcol = np.array([255, 255, 255], np.float32) if name != "elite" else np.array([255, 70, 90], np.float32)
    base = base * (1 - glow[..., None] * 0.45) + gcol * glow[..., None] * 0.45
    # faixa de brilho diagonal
    d = (xx * 0.55 - yy * 0.84) / W
    band = np.exp(-((d + 0.18) ** 2) / 0.0035) + 0.5 * np.exp(-((d + 0.02) ** 2) / 0.0008)
    base = base + 255 * sheen_a * band[..., None]
    base = np.clip(base, 0, 255).astype(np.uint8)
    img = Image.fromarray(base, "RGB").convert("RGBA")

    # padrão geométrico sutil (losangos finos) só na parte de cima, sumindo para baixo
    pat = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pat)
    step = 26 * K
    for k in range(-30, 40):
        x0 = k * step
        pd.line([(x0, 0), (x0 + H * 0.62, H)], fill=pattern, width=int(1.2 * SS))
        pd.line([(x0 + H * 0.62, 0), (x0, H)], fill=pattern, width=int(1.2 * SS))
    fade = Image.linear_gradient("L").resize((W, H))  # 0 em cima -> 255 embaixo
    fade = fade.point(lambda v: max(0, 255 - int(v * 1.9)))
    pat.putalpha(Image.fromarray((np.array(pat.split()[3], np.float32) * np.array(fade, np.float32) / 255).astype(np.uint8)))
    img = Image.alpha_composite(img, pat)

    # raios sutis saindo de trás do retrato
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    ox, oy = 216 * K, 128 * K
    for a in range(0, 360, 15):
        a0 = math.radians(a)
        a1 = math.radians(a + 5)
        R = 260 * K
        rd.polygon([(ox, oy), (ox + math.cos(a0) * R, oy + math.sin(a0) * R), (ox + math.cos(a1) * R, oy + math.sin(a1) * R)],
                   fill=(255, 255, 255, 14) if name != "elite" else (255, 80, 100, 16))
    rays = rays.filter(ImageFilter.GaussianBlur(3 * SS))
    img = Image.alpha_composite(img, rays)

    deco = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(deco)
    # painel dos atributos (nome em cima, 3 linhas de atributos)
    d2.rounded_rectangle([P(24, 300), P(316, 430)], radius=int(16 * K), fill=panel, outline=panel_line, width=int(1.6 * K))
    # faixa da categoria (embaixo, na ponta)
    rib = [P(118, 436), P(222, 436), P(232, 447), P(222, 458), P(118, 458), P(108, 447)]
    d2.polygon(rib, fill=hexc(accent, 120) if name != "elite" else (245, 197, 66, 70), outline=hexc(accent, 220))
    # divisórias da coluna da esquerda
    for y in (106, 146, 208):
        d2.line([P(42, y), P(104, y)], fill=hexc(accent, 170) if name != "elite" else (245, 197, 66, 150), width=int(1.4 * K))
    # cantinhos decorativos ao lado do entalhe
    for sx in (1, -1):
        cx0 = 170 + sx * 52
        d2.line([P(cx0 - 14, 7), P(cx0 + 14, 7)], fill=hexc(accent, 200), width=int(1.6 * K))
    # sombra suave sob o painel (profundidade) e composição com transparência de verdade
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([P(24, 303), P(316, 433)], radius=int(16 * K), fill=(0, 0, 0, 60))
    sh = sh.filter(ImageFilter.GaussianBlur(5 * SS))
    img = Image.alpha_composite(img, sh)
    img = Image.alpha_composite(img, deco)

    # recorte no formato do card
    m = mask_of(shape(0))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(img, (0, 0), m)
    # moldura: contorno escuro na borda + linha clara por dentro + brilho interno no elite
    fr = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fr)
    fd.line(shape(0) + [shape(0)[0]], fill=hexc(edge, 200), width=int(3.2 * K), joint="curve")
    fd.line(shape(7) + [shape(7)[0]], fill=hexc(accent, 235), width=int(2.2 * K), joint="curve")
    fd.line(shape(11) + [shape(11)[0]], fill=hexc(edge, 70), width=int(1.0 * K), joint="curve")
    if name == "elite":
        glow_l = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow_l).line(shape(5) + [shape(5)[0]], fill=(255, 40, 70, 160), width=int(6 * K), joint="curve")
        glow_l = glow_l.filter(ImageFilter.GaussianBlur(6 * SS))
        fr = Image.alpha_composite(glow_l, fr)
    fr_masked = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fr_masked.paste(fr, (0, 0), m)
    out = Image.alpha_composite(out, fr_masked)
    out = out.resize((OUT_W, OUT_H), Image.LANCZOS)
    p = os.path.join(G, "assets", "cards", f"{name}.png")
    out.save(p, optimize=True)
    return p


if __name__ == "__main__":
    for n in TIERS:
        print(gen(n))
