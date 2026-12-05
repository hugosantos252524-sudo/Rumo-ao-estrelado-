"""Recorta os sprites enviados (folhas de personagens, ícones de vida e efeitos) em assets do jogo.
Uso: python3 tools/extract_life_sprites.py <pasta_das_folhas>
As folhas originais têm nomes escritos nos cards; os recortes saem SEM os nomes (o jogo escreve os
nomes com a própria fonte), com transparência e tamanho padronizado.
"""
import os, sys
from PIL import Image

SRC = sys.argv[1] if len(sys.argv) > 1 else "."
G = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GIRLS = os.path.join(G, "assets", "girls")
LIFE = os.path.join(G, "assets", "life")
os.makedirs(GIRLS, exist_ok=True)
os.makedirs(LIFE, exist_ok=True)

def save(im, path, size=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if size:
        im = im.resize(size, Image.LANCZOS)
    path = path[:-4] + ".webp"   # WebP com transparência: bem menor no APK
    im.save(path, "WEBP", quality=90, method=6)

# ---------- namoradas: folha com 3 colunas x 4 cards (retrato + 4 expressões) ----------
gf = Image.open(os.path.join(SRC, "1bffac2f-image.png")).convert("RGBA")
COLS = [19, 611, 1202]
ORDER = [["vitoria", "bianca", "isabela", "renata"], ["clara", "larissa", "alice", "carol"], ["julia", "mariana", "fernanda", "sophia"]]
EXPR = ["normal", "feliz", "apaixonada", "brava"]
FACE_X = [205, 295, 385, 473]
for ci, cx in enumerate(COLS):
    for ri, gid in enumerate(ORDER[ci]):
        top = 2 + ri * 221
        # busto grande (acima da faixa do nome, sem o balão de coração)
        bust = gf.crop((cx + 2, top + 0, cx + 178, top + 172))
        save(bust, os.path.join(GIRLS, gid, "busto.png"))
        for ei, ex in enumerate(EXPR):
            fx = cx + FACE_X[ei]
            face = gf.crop((fx + 5, top + 96, fx + 77, top + 207))
            save(face, os.path.join(GIRLS, gid, ex + ".png"), (152, 222))

# ---------- folha de ícones de vida ----------
ic = Image.open(os.path.join(SRC, "9e46af8f-image.png")).convert("RGBA")
def tile(x0, y0, x1, y1, label_from, pad=4):
    return ic.crop((x0 + pad, y0 + pad, x1 - pad, label_from))

# retratos de card (linha 1) — melhor enquadramento de rosto
r1x = [10, 137, 269, 395, 522, 652, 778, 909, 1034, 1162, 1288, 1419]
r1w = [124, 125, 120, 122, 123, 121, 124, 120, 121, 121, 124, 115]
names = ["vitoria", "clara", "julia", "bianca", "larissa", "mariana", "isabela", "alice", "fernanda", "renata", "carol", "sophia"]
for x, w, n in zip(r1x, r1w, names):
    save(tile(x, 8, x + w, 195, 150), os.path.join(GIRLS, n, "card.png"), (232, 260))
# Vitória: 6 expressões dedicadas (linha 2)
r2 = [(10, 142), (149, 274), (283, 413), (416, 545), (553, 674), (682, 810)]
for (x0, x1), ex in zip(r2, ["normal", "feliz", "apaixonada", "ciumenta", "triste", "brava"]):
    save(tile(x0, 213, x1, 361, 322), os.path.join(GIRLS, "vitoria", ex + ".png"), (152, 222))
# etapas do relacionamento
for (x0, x1), n in zip([(832, 947), (953, 1063), (1070, 1180), (1186, 1296), (1302, 1413), (1420, 1530)],
                       ["conhecidos", "amizade", "interesse", "namoro", "noivado", "casamento"]):
    save(tile(x0, 220, x1, 337, 298, 3), os.path.join(LIFE, "etapa_" + n + ".png"), (128, 112))
# filhos (o 4º da folha está rotulado "FILHA (JOVEM)", mas é um rapaz: é o filho jovem)
kids = [(9, 118), (124, 227), (233, 336), (341, 447), (453, 560), (560, 668), (668, 775), (781, 885)]
for (x0, x1), n in zip(kids, ["filho_0", "filho_1", "filho_2", "filho_3", "filha_0", "filha_1", "filha_2", "filha_3"]):
    save(tile(x0, 375, x1, 526, 476), os.path.join(LIFE, n + ".png"), (160, 160))
# imóveis
houses = [(894, 1015), (1021, 1142), (1148, 1269), (1274, 1402), (1402, 1530)]
for (x0, x1), n in zip(houses, ["casa_1", "casa_2", "casa_3", "casa_4", "casa_5"]):
    save(tile(x0, 375, x1, 526, 476), os.path.join(LIFE, n + ".png"), (176, 160))
# veículos
veh = [(9, 176), (182, 353), (359, 526), (532, 702), (708, 877), (886, 1043), (1050, 1207), (1214, 1371), (1377, 1531)]
for (x0, x1), n in zip(veh, ["carro_eco", "carro_suv", "carro_esp", "carro_super", "carro_fam", "moto_urb", "moto_esp", "moto_prem", "moto_tour"]):
    save(tile(x0, 535, x1, 661, 616), os.path.join(LIFE, n + ".png"), (224, 152))
# investimentos e estilo de vida
inv = [(10, 154), (160, 294), (303, 427), (434, 558), (565, 695), (703, 837), (846, 981)]
for (x0, x1), n in zip(inv, ["inv_poupanca", "inv_fundos", "inv_acoes", "inv_imoveis", "inv_negocios", "inv_carteira", "inv_reserva"]):
    save(tile(x0, 672, x1, 783, 742), os.path.join(LIFE, n + ".png"), (128, 112))
sty = [(1012, 1136), (1141, 1265), (1273, 1397), (1406, 1531)]
for (x0, x1), n in zip(sty, ["estilo_1", "estilo_2", "estilo_3", "estilo_4"]):
    save(tile(x0, 672, x1, 782, 742), os.path.join(LIFE, n + ".png"), (128, 112))
# ícones gerais (2 linhas)
row6 = [(11, 130), (138, 245), (253, 355), (363, 465), (473, 568), (576, 676), (684, 784), (792, 896), (904, 1006), (1013, 1114), (1122, 1217), (1224, 1321), (1329, 1431), (1439, 1532)]
n6 = ["calendario", "viagem", "cinema", "jantar", "praia", "aniversario", "presente", "hospital", "treino", "partida", "imprensa", "contrato", "transferencia", "lesao"]
for (x0, x1), n in zip(row6, n6):
    save(tile(x0, 798, x1, 896, 860, 3), os.path.join(LIFE, "ic_" + n + ".png"), (112, 100))
row7 = [(14, 125), (134, 233), (242, 345), (353, 452), (459, 559), (566, 667), (674, 773), (780, 880), (887, 989), (996, 1096), (1104, 1208), (1215, 1314), (1321, 1417), (1424, 1525)]
n7 = ["proposta", "salario", "lucro", "prejuizo", "manutencao", "reforma", "mudanca", "nascimento", "escola", "campeonato", "conquista", "comunicado", "notificacao", "noticia"]
for (x0, x1), n in zip(row7, n7):
    save(tile(x0, 907, x1, 1011, 970, 3), os.path.join(LIFE, "ic_" + n + ".png"), (112, 100))
print("ok")

# ---------- faixas de efeito da partida ----------
import numpy as np
from scipy import ndimage
FX = os.path.join(G, "assets", "fx", "faixas")
os.makedirs(FX, exist_ok=True)
fx1 = Image.open(os.path.join(SRC, "3f2678d5-image.png")).convert("RGBA")
B1 = {"gol": (18, 640, 318, 730), "assistencia": (322, 640, 612, 730), "defesaca": (618, 640, 898, 730), "grande_defesa": (901, 640, 1210, 730),
      "finalizacao": (1213, 640, 1526, 730), "interceptacao": (18, 733, 306, 815), "desarme": (310, 733, 570, 815), "substituicao": (574, 733, 836, 815),
      "lesao": (838, 733, 1061, 815), "var": (1065, 733, 1238, 815), "tempo_extra": (1243, 733, 1524, 815), "inicio": (14, 826, 280, 900),
      "intervalo": (283, 826, 521, 900), "retorno": (524, 826, 740, 900), "fim": (743, 826, 1000, 900), "t1": (1163, 826, 1277, 900),
      "t2": (1280, 826, 1394, 900), "acrescimos": (1398, 826, 1513, 891)}
for n, b in B1.items():
    save(fx1.crop(b), os.path.join(FX, n + ".png"))

# folha 2: fundo preto desenhado (sem transparência) -> recorta pelo fundo ligado às bordas
fx2 = Image.open(os.path.join(SRC, "9c613722-image.png")).convert("RGB")
def cut_black(box):
    im = np.array(fx2.crop(box)).astype(np.int32)
    dark = im.max(axis=2) < 34
    lab, k = ndimage.label(dark)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    # halo suave: brilho perto da borda vira semitransparente (sem franja preta dura)
    lum = im.max(axis=2)
    near = ndimage.binary_dilation(bg, iterations=6) & ~bg
    soft = np.clip(lum * 2.2, 0, 255).astype(np.uint8)
    alpha = np.where(near & (lum < 120), np.minimum(alpha, soft), alpha)
    out = np.dstack([im.astype(np.uint8), alpha])
    return Image.fromarray(out, "RGBA")
B2 = {"drible": (792, 490, 975, 556), "falta": (978, 490, 1135, 556), "cartao_amarelo": (1141, 486, 1322, 560),
      "cartao_vermelho": (1322, 486, 1520, 560), "penalti": (558, 573, 744, 634), "escanteio": (958, 573, 1137, 634),
      "impedimento": (756, 573, 955, 634), "defesa": (433, 490, 595, 556)}
for n, b in B2.items():
    save(cut_black(b), os.path.join(FX, n + ".png"))
print("faixas ok")
