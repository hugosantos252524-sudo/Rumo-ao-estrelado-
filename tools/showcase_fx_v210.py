#!/usr/bin/env python3
"""v21.0: sprites em pixel art da vitrine do herói (tela de criação).

- cone: cone de treino laranja com faixa branca, 9x12 px -> 3x
- alvo: argola de treino (alvo do passe), 14x14 px -> 3x
- poeira: nuvenzinha de poeira da arrancada, 10x7 px -> 3x

Tudo desenhado pixel a pixel aqui (sem arte de terceiros) e ampliado sem suavização.
Saída: assets/fx/showcase/*.png

Uso: python3 tools/showcase_fx_v210.py
"""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "fx", "showcase")

K = (26, 10, 16, 255)
OR = (255, 128, 32, 255)
OR_L = (255, 176, 92, 255)
OR_D = (196, 82, 14, 255)
WH = (255, 255, 255, 255)
GR = (200, 204, 214, 255)
GOLD = (245, 197, 66, 255)
GOLD_L = (255, 236, 160, 255)
GOLD_D = (196, 140, 30, 255)
DUST = (222, 206, 170, 230)
DUST_D = (176, 160, 128, 200)


def paint(rows, pal):
    h, w = len(rows), len(rows[0])
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y, r in enumerate(rows):
        for x, v in enumerate(r):
            if v in pal:
                px[x, y] = pal[v]
    return im


def cone():
    rows = [
        "....K....",
        "...KoK...",
        "...KoOK..",
        "..KwwwK..",
        "..KoOOK..",
        "..KoOOdK.",
        ".KwwwwwK.",
        ".KoOOOdK.",
        ".KoOOOdK.",
        "KKKKKKKKK",
        "KdddddddK",
        "KKKKKKKKK",
    ]
    return paint(rows, {"K": K, "o": OR_L, "O": OR, "d": OR_D, "w": WH})


def target():
    rows = [
        ".....KKKK.....",
        "...KKggggKK...",
        "..KgGGGGGGgK..",
        ".KgGKKKKKKGdK.",
        ".KgGK....KGdK.",
        "KgGK......KGdK",
        "KgGK......KGdK",
        "KgGK......KGdK",
        "KgGK......KGdK",
        ".KgGK....KGdK.",
        ".KgGKKKKKKGdK.",
        "..KGGGGGGddK..",
        "...KKddddKK...",
        ".....KKKK.....",
    ]
    return paint(rows, {"K": K, "g": GOLD_L, "G": GOLD, "d": GOLD_D})


def dust():
    rows = [
        "...DD.....",
        ".DDDDD.D..",
        "DDdDDDDDD.",
        "DdDDdDDdDD",
        ".DddDDddD.",
        "..ddddd...",
        "....d.....",
    ]
    return paint(rows, {"D": DUST, "d": DUST_D})


def save(im, name, k):
    im = im.resize((im.width * k, im.height * k), Image.NEAREST)
    path = os.path.join(OUT, name + ".png")
    im.save(path, optimize=True)
    print(path, im.size)


def main():
    os.makedirs(OUT, exist_ok=True)
    save(cone(), "cone", 3)
    save(target(), "alvo", 3)
    save(dust(), "poeira", 3)


if __name__ == "__main__":
    main()
