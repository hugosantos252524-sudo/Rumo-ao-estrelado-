#!/usr/bin/env python3
"""v20.9: sprites em pixel art da abertura e do carregamento.

- emblema_estudio: escudo da HUGO GAME STUDIO (coroa, "HG", bola), 34x40 px -> 8x
- gol_lado: gol visto de lado (trave, travessão e rede), 26x30 px -> 4x
- bola_px: bola 12x12 px -> 4x
- faisca: brilho de 4 pontas 9x9 px -> 4x

Tudo desenhado pixel a pixel aqui (sem arte de terceiros) e ampliado sem suavização.
Saída: assets/fx/intro/*.png

Uso: python3 tools/intro_fx_v209.py
"""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "fx", "intro")

K_OUT = (26, 10, 16, 255)
RED = (224, 40, 60, 255)
RED_L = (255, 107, 122, 255)
RED_D = (150, 18, 36, 255)
RED_DD = (96, 10, 24, 255)
GOLD = (245, 197, 66, 255)
GOLD_L = (255, 236, 160, 255)
GOLD_D = (196, 140, 30, 255)
WHITE = (255, 255, 255, 255)
GREY = (190, 196, 210, 255)
GREY_D = (120, 126, 140, 255)
NET = (235, 240, 250, 170)
NET_D = (200, 206, 220, 120)

# fonte 5x7 só com as letras usadas
FONT = {
    "H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "G": [".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXX."],
}


def shield_rows(w, h):
    """Contorno do escudo: para cada linha, (x0, x1) preenchidos."""
    rows = []
    for y in range(h):
        if y < h * 0.55:
            inset = 0
        else:
            t = (y - h * 0.55) / (h * 0.45)
            inset = int(round((t ** 1.35) * (w / 2 - 1)))
        rows.append((inset, w - 1 - inset))
    return rows


def emblem():
    W, H = 34, 40
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    top = 7          # espaço da coroa
    sw, sh = 28, 31  # escudo
    ox = (W - sw) // 2
    rows = shield_rows(sw, sh)
    # preenchimento: faixas vermelhas com brilho à esquerda e sombra à direita
    for y, (a, b) in enumerate(rows):
        for x in range(a, b + 1):
            gx, gy = ox + x, top + y
            edge = x == a or x == b or y == 0 or y == sh - 1
            if edge:
                px[gx, gy] = K_OUT
                continue
            inner_edge = x == a + 1 or x == b - 1 or y == 1
            if inner_edge:
                px[gx, gy] = GOLD if x != b - 1 else GOLD_D
                continue
            # listras verticais (camisa do clube)
            stripe = ((x - 2) // 4) % 2 == 0
            c = RED if stripe else RED_D
            if x < a + 5 and y < sh * 0.6:
                c = RED_L if stripe else RED
            if x > b - 4:
                c = RED_D if stripe else RED_DD
            px[gx, gy] = c
    # letras HG no centro (com contorno escuro)
    lx, ly = ox + 3, top + 8
    for i, ch in enumerate("HG"):
        for r, line in enumerate(FONT[ch]):
            for c, v in enumerate(line):
                if v == "X":
                    x, y = lx + i * 7 + c + 4, ly + r
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1)):
                        if px[x + dx, y + dy][3] and px[x + dx, y + dy] not in (GOLD_L, WHITE):
                            px[x + dx, y + dy] = K_OUT
    for i, ch in enumerate("HG"):
        for r, line in enumerate(FONT[ch]):
            for c, v in enumerate(line):
                if v == "X":
                    x, y = lx + i * 7 + c + 4, ly + r
                    px[x, y] = GOLD_L if r < 3 else GOLD
    # bola embaixo das letras
    bc = (W // 2, top + 22)
    ball = ["..KKK..", ".KWWWK.", "KWKKKWK", "KWKKKWK", "KWWKWWK", ".KWWWK.", "..KKK.."]
    for r, line in enumerate(ball):
        for c, v in enumerate(line):
            if v != ".":
                px[bc[0] - 3 + c, bc[1] - 2 + r] = K_OUT if v == "K" else (WHITE if r < 4 else GREY)
    # coroa
    crown = [
        "...X.....X.....X...",
        "..XGX...XGX...XGX..",
        "..XGGX.XGGGX.XGGX..",
        "..XGGGXGGgGGXGGGX..",
        "..XGgGGGGGGGGGgGX..",
        "..XGGGGGGGGGGGGGX..",
        "..XXXXXXXXXXXXXXX..",
    ]
    cx0 = (W - len(crown[0])) // 2
    for r, line in enumerate(crown):
        for c, v in enumerate(line):
            if v == "X":
                px[cx0 + c, r + 1] = K_OUT
            elif v == "G":
                px[cx0 + c, r + 1] = GOLD
            elif v == "g":
                px[cx0 + c, r + 1] = RED_L
    return im


def goal_side():
    """Gol de perfil: trave da frente (à esquerda), travessão, rede em perspectiva até o fundo."""
    W, H = 26, 30
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    # rede (losangos)
    for y in range(3, H - 1):
        for x in range(3, W - 2):
            back = 3 + int((x - 3) * 0.35)  # o fundo desce um pouco (perspectiva)
            if y < back:
                continue
            if (x + y) % 5 == 0 or (x - y) % 5 == 0:
                px[x, y] = NET if x < W - 6 else NET_D
    # travessão e trave
    for x in range(0, W - 3):
        px[x, 1] = WHITE
        px[x, 2] = GREY
    for y in range(1, H):
        px[1, y] = WHITE
        px[2, y] = GREY
        px[0, y] = GREY_D
    # suporte do fundo
    for i in range(W - 4):
        x = 3 + i
        y = 2 + int(i * 0.35)
        if y < H:
            px[x, min(y, H - 1)] = GREY
    for y in range(int(2 + (W - 5) * 0.35), H):
        px[W - 3, y] = GREY_D
    return im


def ball_px():
    rows = [
        "....KKKK....",
        "..KKWWWWKK..",
        ".KWWWKKWWWK.",
        ".KWWKKKKWWK.",
        "KWWWKKKKWWWK",
        "KKWWWKKWWWKK",
        "KKKWWWWWWKKK",
        "KWKWWWWWWKWK",
        ".KWWWKKWWWK.",
        ".KWWKKKKWWK.",
        "..KKWWWWKK..",
        "....KKKK....",
    ]
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    for y, r in enumerate(rows):
        for x, v in enumerate(r):
            if v == "K":
                px[x, y] = K_OUT
            elif v == "W":
                px[x, y] = WHITE if (y < 7 and x < 8) else GREY
    return im


def sparkle():
    rows = [
        "....W....",
        "....W....",
        "...WgW...",
        "..WgWgW..",
        "WWgWWWgWW",
        "..WgWgW..",
        "...WgW...",
        "....W....",
        "....W....",
    ]
    im = Image.new("RGBA", (9, 9), (0, 0, 0, 0))
    px = im.load()
    for y, r in enumerate(rows):
        for x, v in enumerate(r):
            if v == "W":
                px[x, y] = WHITE
            elif v == "g":
                px[x, y] = GOLD_L
    return im


def save(im, name, k):
    im = im.resize((im.width * k, im.height * k), Image.NEAREST)
    path = os.path.join(OUT, name + ".png")
    im.save(path, optimize=True)
    print(path, im.size)


def main():
    os.makedirs(OUT, exist_ok=True)
    save(emblem(), "emblema_estudio", 8)
    save(goal_side(), "gol_lado", 4)
    save(ball_px(), "bola_px", 4)
    save(sparkle(), "faisca", 4)


if __name__ == "__main__":
    main()
