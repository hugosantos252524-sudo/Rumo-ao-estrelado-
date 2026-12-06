#!/usr/bin/env python3
"""v20.8: sprites em pixel art das cenas da vida pessoal (convite, compromisso, discussão, pazes).

Desenhados à mão em grade (um caractere = um pixel) e ampliados 8x sem suavização,
no mesmo estilo dos sprites do jogo. Saída: assets/fx/life/*.png

Uso: python3 tools/life_fx_v208.py
"""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "fx", "life")
K = 8  # ampliação

PAL = {
    ".": None,
    "K": (26, 10, 16, 255),     # contorno
    "R": (224, 40, 60, 255),    # vermelho do jogo
    "r": (255, 107, 122, 255),  # vermelho claro
    "D": (150, 18, 36, 255),    # vermelho escuro (sombra)
    "W": (255, 255, 255, 255),
    "G": (245, 197, 66, 255),   # dourado
    "g": (255, 230, 150, 255),
    "O": (196, 140, 30, 255),
    "B": (126, 200, 255, 255),  # água
    "b": (60, 130, 210, 255),
    "C": (138, 148, 168, 255),  # nuvem
    "c": (90, 100, 120, 255),
    "d": (58, 64, 82, 255),
    "P": (236, 226, 210, 255),  # papel
    "p": (200, 186, 166, 255),
    "S": (30, 34, 48, 255),     # celular
    "s": (70, 78, 100, 255),
    "L": (120, 220, 255, 255),  # tela acesa
    "l": (190, 240, 255, 255),
}

HEART = [
    "................",
    "..KKKK....KKKK..",
    ".KrrRRK..KRRRRK.",
    "KrWWRRRKKRRRRRDK",
    "KrWRRRRRRRRRRRDK",
    "KRRRRRRRRRRRRRDK",
    "KRRRRRRRRRRRRRDK",
    ".KRRRRRRRRRRRDK.",
    "..KRRRRRRRRRDK..",
    "...KRRRRRRRDK...",
    "....KRRRRRDK....",
    ".....KRRRDK.....",
    "......KRDK......",
    ".......KK.......",
    "................",
    "................",
]

# rachadura do coração partido: coluna da fenda em cada linha (zigue-zague)
CRACK = [8, 8, 8, 7, 8, 9, 8, 7, 8, 9, 8, 7, 8, 8, 8, 8]

DROP = [
    "................",
    ".......K........",
    "......KBK.......",
    "......KBK.......",
    ".....KBBBK......",
    ".....KlBBK......",
    "....KBlBBbK.....",
    "....KBBBBbK.....",
    "....KBBBbbK.....",
    ".....KBbbK......",
    "......KKK.......",
    "................",
    "................",
    "................",
    "................",
    "................",
]

CLOUD = [
    "........................",
    ".........KKKK...........",
    "........KCCCCK..........",
    "....KKKKCCWCCCK.KKK.....",
    "...KCCCCCCCCCCCKCCCK....",
    "..KCCWCCCCCCCCCCCCCCK...",
    ".KCCCCCCCCCCCCCCCCCCCKK.",
    "KCCCCCCCCCCCCCCCCCCCCCCK",
    "KcCCCCCCCCCCCCCCCCCCCCcK",
    "KccCCCCCCCCCCCCCCCCCCccK",
    ".KcccccCCCCCCCCCCcccccK.",
    "..KdddcccccccccccccddK..",
    "...KKKddddddddddddKKK...",
    "......KKKKKKKKKKKK......",
]

BOLT = [
    "....KKKK",
    "...KgGGK",
    "...KGGK.",
    "..KgGK..",
    "..KGGKKK",
    ".KgGGGGK",
    ".KKKGGK.",
    "...KGK..",
    "..KGK...",
    "..KGK...",
    ".KGK....",
    ".KK.....",
]

ENVELOPE = [
    "KKKKKKKKKKKKKKKK",
    "KPPPPPPPPPPPPPPK",
    "KpPPPPPPPPPPPPpK",
    "KPpPPPPPPPPPPpPK",
    "KPPpPPPPPPPPpPPK",
    "KPPPpPPPPPPpPPPK",
    "KPPPPpPKKPpPPPPK",
    "KPPPPPKRRKPPPPPK",
    "KPPPPKRrRRKPPPPK",
    "KPPPKpKRRKpKPPPK",
    "KPPKpPPKKPPpKPPK",
    "KPKpPPPPPPPPpKPK",
    "KKpPPPPPPPPPPpKK",
    "KppppppppppppppK",
    "KKKKKKKKKKKKKKKK",
]

PHONE = [
    "..KKKKKKKK..",
    ".KSSSSSSSSK.",
    ".KSsKKKKsSK.",
    ".KSLLLLLLSK.",
    ".KSLlLLLLSK.",
    ".KSLRRLLLSK.",
    ".KSLRrLLLSK.",
    ".KSLLLLLLSK.",
    ".KSLGGGGLSK.",
    ".KSLLLLLLSK.",
    ".KSLGGGLLSK.",
    ".KSLLLLLLSK.",
    ".KSLLLLLLSK.",
    ".KSSSSSSSSK.",
    ".KSSSKKSSSK.",
    ".KSSSSSSSSK.",
    "..KKKKKKKK..",
]


def render(rows, name, pad_to=None):
    w = max(len(r) for r in rows)
    h = len(rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row.ljust(w, ".")):
            col = PAL.get(ch)
            if col is None and ch != ".":
                raise SystemExit("cor desconhecida %r em %s" % (ch, name))
            if col:
                im.putpixel((x, y), col)
    im = im.resize((w * K, h * K), Image.NEAREST)
    path = os.path.join(OUT, name + ".png")
    im.save(path, optimize=True)
    print(path, im.size)


def split_heart():
    """Duas metades do coração (mesmo quadro, para encaixar de volta na animação das pazes)."""
    left, right = [], []
    for y, row in enumerate(HEART):
        cx = CRACK[y]
        l = "".join(ch if x < cx else "." for x, ch in enumerate(row))
        r = "".join(ch if x > cx else "." for x, ch in enumerate(row))
        # contorno na borda da fenda (só onde havia coração)
        if row[cx] != ".":
            if cx - 1 >= 0 and l[cx - 1] != ".":
                l = l[:cx - 1] + "K" + l[cx:]
            if cx + 1 < len(row) and r[cx + 1] != ".":
                r = r[:cx + 1] + "K" + r[cx + 2:]
        left.append(l)
        right.append(r)
    return left, right


def main():
    os.makedirs(OUT, exist_ok=True)
    assert all(len(r) == 16 for r in HEART)
    render(HEART, "coracao")
    hl, hr = split_heart()
    render(hl, "coracao_esq")
    render(hr, "coracao_dir")
    render(DROP, "gota")
    render(CLOUD, "nuvem")
    render(BOLT, "raio")
    render(ENVELOPE, "convite")
    render(PHONE, "celular")


if __name__ == "__main__":
    main()
