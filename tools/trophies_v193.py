"""v19.3: refaz os troféus de assets/trophies/ (384x480) com as artes ilustradas da biblioteca,
todos centralizados, do mesmo tamanho visual, apoiados na base com sombra suave.
Antes: liga/copa nacional/continental/mundo/garçom eram desenhos chapados e
artilheiro/craque/revelação ficavam pequenos no rodapé (craque cortado na borda)."""
from PIL import Image, ImageFilter, ImageEnhance, ImageDraw, ImageOps
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 384, 480

def load(p):
    return Image.open(os.path.join(ROOT, p)).convert("RGBA")

def crop_art(im, keep=0.74):
    """Artes de prêmio com faixa de texto embaixo: fica só a parte de cima (o troféu)."""
    w, h = im.size
    im = im.crop((0, 0, w, int(h * keep)))
    return im.crop(im.getbbox())

def silver(im):
    """Versão prateada (mantém o brilho, tira a cor, puxa levemente para o azul)."""
    r, g, b, a = im.split()
    gray = ImageOps.grayscale(im.convert("RGB"))
    gray = ImageEnhance.Contrast(gray).enhance(1.15)
    gray = ImageEnhance.Brightness(gray).enhance(1.12)
    rgb = Image.merge("RGB", (gray.point(lambda v: int(v * 0.94)), gray.point(lambda v: int(v * 0.97)), gray))
    out = rgb.convert("RGBA")
    out.putalpha(a)
    return out

def compose(src, max_w=330, max_h=410, bottom=462):
    al0 = src.split()[3].point(lambda v: 0 if v < 24 else 255)
    src = src.crop(al0.getbbox())
    k = min(max_w / src.width, max_h / src.height)
    src = src.resize((max(1, int(src.width * k)), max(1, int(src.height * k))), Image.LANCZOS)
    # nitidez só nas cores; alfa quase zero (sujeira do recorte) vira transparente
    r, g, b, al = src.split()
    rgb = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(radius=1.6, percent=60, threshold=2))
    al = al.point(lambda v: 0 if v < 24 else v)
    src = rgb.convert("RGBA")
    src.putalpha(al)
    can = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # sombra no chão
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    sw = int(src.width * 0.8)
    d.ellipse((W // 2 - sw // 2, bottom - 12, W // 2 + sw // 2, bottom + 14), fill=(0, 0, 0, 120))
    sh = sh.filter(ImageFilter.GaussianBlur(9))
    can.alpha_composite(sh)
    # brilho dourado atrás (halo bem suave)
    x = (W - src.width) // 2
    y = bottom - src.height
    full_a = Image.new("L", (W, H), 0)
    full_a.paste(src.split()[3], (x, y))
    glow = Image.new("RGBA", (W, H), (255, 214, 120, 0))
    glow.putalpha(full_a.filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.35)))
    can.alpha_composite(glow)
    can.alpha_composite(src, (x, y))
    return can

JOBS = {
    "liga": lambda: load("assets/lib/itens/taca_ouro.webp"),
    "copa_nacional": lambda: load("assets/lib/itens/taca_prata.webp"),
    "copa_do_mundo": lambda: load("assets/lib/itens/taca_alta.webp"),
    "copa_continental": lambda: silver(load("assets/lib/itens/taca_alta.webp")),
    "craque": lambda: load("assets/lib/itens/bola_ouro.webp"),
    "artilheiro": lambda: load("assets/lib/itens/chuteira_ouro_trofeu.webp"),
    "garcom": lambda: load("assets/lib/itens/medalha_bola.webp"),
    "revelacao": lambda: crop_art(load("assets/art/awards/melhor_jovem.webp")),
}

if __name__ == "__main__":
    for name, fn in JOBS.items():
        im = compose(fn())
        im.save(os.path.join(ROOT, "assets/trophies/%s.png" % name))
        print(name, im.getbbox())
