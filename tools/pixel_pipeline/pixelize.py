#!/usr/bin/env python3
"""Converte os quadros renderizados (render.gd) em pixel art e monta a folha de sprites.

Passos: recorte comum a todos os quadros (mesma escala e mesmo chão), redução para a altura
alvo, paleta limitada tirada das artes do próprio jogo, alfa sem meio-termo e contorno de 1 px.
Saída: <out>/sheet.png, <out>/sheet.json (quadros no formato de data/players/hero_anim.json:
[x, y, w, h, âncora_x, âncora_y]) e <out>/frames/*.png. Uso:
  python3 pixelize.py --src pasta_render --out pasta --height 126 --colors 32 \
      --palette-from ../../assets/players/anim/heroi_anim.png
"""
import argparse, json, glob, os, re, hashlib
from PIL import Image, ImageFilter

def palette_from(path, n, extra):
    """Paleta das artes do jogo (median cut) + cores fixas de uniforme (branco, cinzas, quase preto)."""
    im = Image.open(path).convert("RGBA")
    px = [p[:3] for p in im.get_flattened_data() if p[3] > 200] if hasattr(im, "get_flattened_data") else [p[:3] for p in im.getdata() if p[3] > 200]
    sample = Image.new("RGB", (len(px), 1)); sample.putdata(px)
    base = sample.quantize(colors=max(2, n - len(extra)), method=Image.Quantize.MEDIANCUT).getpalette()[: 3 * max(2, n - len(extra))]
    for hx in extra:
        hx = hx.lstrip("#"); base += [int(hx[i:i + 2], 16) for i in (0, 2, 4)]
    pal = Image.new("P", (1, 1)); pal.putpalette(base + [0] * (768 - len(base)))
    return pal

def outline(img, color=(20, 16, 24, 255)):
    a = img.getchannel("A").point(lambda v: 255 if v > 0 else 0)
    grown = a.filter(ImageFilter.MaxFilter(3))
    edge = Image.new("RGBA", img.size, color)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(edge, (0, 0), grown)
    out.alpha_composite(img)
    return out

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--height", type=int, default=126)
    ap.add_argument("--colors", type=int, default=32)
    ap.add_argument("--palette-from", default="")
    ap.add_argument("--no-outline", action="store_true")
    ap.add_argument("--extra", default="#ffffff,#e6e6e6,#bdbdbd,#8c8c8c,#141414,#c81e24,#a01418,#e8443a",
                    help="cores fixas somadas à paleta (uniforme), separadas por vírgula")
    a = ap.parse_args()
    files = sorted(glob.glob(os.path.join(a.src, "*_a*_f*.png")))
    if not files: raise SystemExit("nenhum quadro em " + a.src)
    frames = [Image.open(f).convert("RGBA") for f in files]
    # recorte comum: mesma escala para todos os quadros (o boneco não "pula" de tamanho)
    box = None
    for im in frames:
        b = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
        if b: box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    scale = (a.height - 2) / float(box[3] - box[1])
    extra = [x for x in a.extra.split(",") if x.strip()]
    pal = palette_from(a.palette_from, a.colors, extra) if a.palette_from else None
    os.makedirs(os.path.join(a.out, "frames"), exist_ok=True)
    cells = []
    for f, im in zip(files, frames):
        c = im.crop(box)
        w = max(1, round(c.width * scale)); h = max(1, round(c.height * scale))
        small = c.resize((w, h), Image.Resampling.BOX)
        alpha = small.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
        rgb = small.convert("RGB")
        if pal is not None:
            rgb = rgb.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
        else:
            rgb = rgb.quantize(colors=a.colors, dither=Image.Dither.NONE).convert("RGB")
        px = rgb.convert("RGBA"); px.putalpha(alpha)
        cell = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0)); cell.paste(px, (1, 1))
        if not a.no_outline: cell = outline(cell)
        name = os.path.splitext(os.path.basename(f))[0]
        cell.save(os.path.join(a.out, "frames", name + ".png"))
        cells.append((name, cell))
    # folha: uma linha por ângulo, quadros em ordem
    rows = {}
    for name, cell in cells:
        m = re.match(r"(.+)_a(\d+)_f(\d+)", name)
        rows.setdefault(m.group(1) + "_a" + m.group(2), []).append((int(m.group(3)), name, cell))
    cw = max(c.width for _, c in cells); ch = max(c.height for _, c in cells)
    ncol = max(len(v) for v in rows.values())
    sheet = Image.new("RGBA", (ncol * cw, len(rows) * ch), (0, 0, 0, 0))
    meta = {"size": [sheet.width, sheet.height], "cell": [cw, ch], "frames": {}, "anims": {}}
    for r, (key, items) in enumerate(sorted(rows.items())):
        items.sort()
        names = []
        for col, (fi, name, cell) in enumerate(items):
            x = col * cw + (cw - cell.width) // 2; y = r * ch + (ch - cell.height)
            sheet.alpha_composite(cell, (x, y))
            meta["frames"][name] = [x, y, cell.width, cell.height, round(cell.width / 2.0, 1), cell.height - 1]
            names.append(name)
        meta["anims"][key] = names
    sheet.save(os.path.join(a.out, "sheet.png"))
    src_meta = os.path.join(a.src, "render.json")
    meta["render"] = json.load(open(src_meta)) if os.path.exists(src_meta) else {}
    meta["pixelize"] = {"height": a.height, "colors": a.colors, "palette_from": a.palette_from, "extra": extra, "outline": not a.no_outline,
                        "src_sha1": hashlib.sha1(b"".join(open(f, "rb").read() for f in files)).hexdigest()}
    json.dump(meta, open(os.path.join(a.out, "sheet.json"), "w"), indent=1, ensure_ascii=False)
    print("folha %dx%d, %d quadros, %d linhas -> %s" % (sheet.width, sheet.height, len(cells), len(rows), a.out))

if __name__ == "__main__":
    main()
