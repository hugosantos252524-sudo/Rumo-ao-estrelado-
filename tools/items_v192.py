#!/usr/bin/env python3
"""Catálogo de equipamentos (v19.2) + arte original dos itens (PIL).
Gera data/items/equipment.json e assets/items/<ID>.webp. IDs permanentes: nunca renumerar
(itens novos entram no fim de cada categoria). Marcas são fictícias do universo do jogo.
"""
import json, math, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_IMG = os.path.join(ROOT, "assets", "items")
LIB = os.path.join(ROOT, "assets", "lib", "itens")
os.makedirs(OUT_IMG, exist_ok=True)

RAR = {"comum": 0, "incomum": 1, "raro": 2, "epico": 3, "lendario": 4}
SLOTS = {"chuteiras": "boots", "caneleiras": "shin", "meias": "socks", "luvas": "gloves", "treino": "training",
         "acessorios": "acc", "cosmeticos": "visual"}

# id, nome, descrição, raridade, preço, atributos, requisitos, marca, cores, extra
# atributos de equipamento: vel ace fin pas con dri for res def ref agi pro
I = []
def it(cat, n, d, rar, price, st, c1, c2, brand="", req=None, train=0.0, excl="", img=None, art=None):
    I.append(dict(cat=cat, n=n, d=d, rar=rar, price=price, st=st, pal=[c1, c2], brand=brand, req=req or {}, train=train, excl=excl, img=img, art=art))

# ---------- chuteiras ----------
it("chuteiras", "Chuteira de Base", "A chuteira que veio com você da base. Confortável, sem truques.", "comum", 0, {}, "#2b2b2b", "#c41e3a", "Lobos", art="boot")
it("chuteiras", "Brisa Society", "Leve e barata. Ajuda no arranque curto.", "comum", 70, {"ace": 1, "agi": 1}, "#f2f2f2", "#1f4fb5", "Brisa", art="boot")
it("chuteiras", "Atlas Couro Clássico", "Couro macio: a bola gruda no pé.", "comum", 90, {"con": 2}, "#3a2416", "#e8c547", "Atlas", art="boot")
it("chuteiras", "Fúria Speed", "Placa rígida e travas em lâmina para quem vive de velocidade.", "incomum", 320, {"vel": 2, "ace": 2, "con": -1}, "#ff5f1f", "#111111", "Fúria", art="boot")
it("chuteiras", "Vértice Precision", "Cabedal com textura para chutes colocados.", "incomum", 360, {"fin": 2, "pas": 1, "con": 1}, "#1f7a3d", "#ffffff", "Vértice", art="boot")
it("chuteiras", "Trovão Control", "Gola em meia e cabedal fino: domínio de bola fino.", "incomum", 340, {"con": 2, "dri": 2}, "#5c2d91", "#e8c547", "Trovão", art="boot")
it("chuteiras", "Fúria Speed Elite", "A versão de elite da Speed: 165 gramas de pura aceleração.", "raro", 1100, {"vel": 3, "ace": 3, "agi": 1, "for": -1}, "#ff2d55", "#ffd23f", "Fúria", req={"lvl": 6}, art="boot")
it("chuteiras", "Vértice Sniper", "Zona de chute reforçada. Feita para artilheiros.", "raro", 1250, {"fin": 4, "con": 2}, "#0b2a5b", "#6cb4ee", "Vértice", req={"lvl": 6}, art="boot")
it("chuteiras", "Atlas Tanque", "Robusta e protegida para quem disputa cada bola.", "raro", 950, {"for": 2, "def": 2, "pro": 2, "ace": -1}, "#37474f", "#ffca28", "Atlas", req={"lvl": 5}, art="boot")
it("chuteiras", "Trovão Maestro", "Para quem pensa o jogo: passe e controle de primeira.", "epico", 3200, {"pas": 4, "con": 3, "dri": 2}, "#7a1020", "#e8c547", "Trovão", req={"lvl": 12, "rep": 30}, art="boot")
it("chuteiras", "Fúria Relâmpago", "Edição limitada. Rápida demais para muitos marcadores.", "epico", 3600, {"vel": 4, "ace": 4, "dri": 2, "con": -1}, "#111111", "#00e5ff", "Fúria", req={"lvl": 14, "rep": 35}, art="boot")
it("chuteiras", "Chuteira de Ouro Lendária", "Banhada a ouro, feita sob medida. Especialista no gol: não ajuda na marcação.", "lendario", 12000, {"fin": 5, "con": 4, "dri": 3, "def": -2}, "#d4af37", "#111111", "Lobos", req={"lvl": 22, "rep": 60}, img="chuteira_ouro")
it("chuteiras", "Sombra Negra", "Lendária e levíssima: travas adaptáveis a qualquer gramado, mas protege pouco nas divididas.", "lendario", 11000, {"vel": 3, "ace": 3, "agi": 3, "con": 3, "fin": 1, "for": -2, "pro": -1}, "#151515", "#c41e3a", "Lobos", req={"lvl": 20, "rep": 55}, img="chuteira_preta")
it("chuteiras", "Alfa Contrato Pro", "Exclusiva do patrocínio Chuteiras Alfa. Não está à venda.", "epico", 4000, {"vel": 2, "ace": 2, "fin": 2, "con": 2}, "#ffffff", "#c41e3a", "Alfa", excl="Chuteiras Alfa", art="boot")

# ---------- caneleiras ----------
it("caneleiras", "Caneleira Escolar", "Plástico simples. Melhor que nada.", "comum", 60, {"pro": 1}, "#e0e0e0", "#1565c0", "Brisa", art="shin")
it("caneleiras", "Atlas Guard", "Espuma dupla para as divididas.", "comum", 110, {"pro": 2}, "#263238", "#c41e3a", "Atlas", art="shin")
it("caneleiras", "Vértice Leve", "Carbono fino: protege sem pesar.", "incomum", 380, {"pro": 2, "agi": 1}, "#1f4fb5", "#ffffff", "Vértice", art="shin")
it("caneleiras", "Atlas Muralha", "Para zagueiros: aguenta qualquer chegada.", "raro", 1000, {"pro": 4, "def": 2, "vel": -1}, "#4e342e", "#ffcc80", "Atlas", req={"lvl": 5}, art="shin")
it("caneleiras", "Trovão Carbono Pro", "Molde 3D da sua canela. Proteção de seleção.", "epico", 2900, {"pro": 4, "def": 2, "for": 1}, "#111111", "#e8c547", "Trovão", req={"lvl": 12}, art="shin")
it("caneleiras", "Escudo do Lobo", "Lendária. Dizem que nenhum jogador se lesionou usando uma.", "lendario", 9000, {"pro": 6, "def": 3, "agi": -1}, "#7a1020", "#d4af37", "Lobos", req={"lvl": 20, "rep": 50}, art="shin")

# ---------- meias ----------
it("meias", "Meião Básico", "Algodão grosso. Cumpre o serviço.", "comum", 50, {"res": 1}, "#ffffff", "#c41e3a", "Brisa", art="sock")
it("meias", "Meia Antiderrapante", "Sola emborrachada: o pé não escorrega na chuteira.", "comum", 90, {"agi": 1, "ace": 1}, "#111111", "#ffffff", "Atlas", art="sock")
it("meias", "Compressão Vértice", "Compressão graduada: menos cansaço no fim do jogo.", "incomum", 300, {"res": 3}, "#1f7a3d", "#e8c547", "Vértice", art="sock")
it("meias", "Fúria Grip Pro", "Aderência total para mudanças de direção.", "raro", 900, {"agi": 2, "ace": 2, "dri": 1}, "#ff5f1f", "#111111", "Fúria", req={"lvl": 6}, art="sock")
it("meias", "Maratona Elite", "Para quem corre o campo todo os 90 minutos.", "epico", 2600, {"res": 5, "vel": 1}, "#0b2a5b", "#ffffff", "Trovão", req={"lvl": 12}, art="sock")

# ---------- luvas (goleiro) ----------
it("luvas", "Luva de Goleiro Treino", "Látex básico para goleiros. Jogador de linha não recebe bônus.", "comum", 80, {"ref": 2, "con": 1}, "#ff5f1f", "#111111", "Brisa", req={"pos": ["Goleiro"]}, art="glove")
it("luvas", "Atlas Grip Goleiro", "Palma de látex alemão para goleiros.", "raro", 1000, {"ref": 4, "con": 2}, "#c6ff00", "#111111", "Atlas", req={"pos": ["Goleiro"], "lvl": 6}, art="glove")
it("luvas", "Paredão Lendário", "Para goleiros lendários: grossas e pesadas. Jogador de linha não recebe bônus.", "lendario", 9500, {"ref": 6, "con": 3, "pro": 2, "agi": -1}, "#d4af37", "#111111", "Lobos", req={"pos": ["Goleiro"], "lvl": 20}, art="glove")

# ---------- treino (bônus no treino + pequeno atributo) ----------
it("treino", "Kit de Cones", "Cones para treinar condução. +5% de chance de evoluir no treino.", "comum", 70, {"dri": 1}, "#ff6d00", "#ffffff", "Brisa", train=0.05, img="cone_laranja")
it("treino", "Escada de Agilidade", "Coordenação e pés rápidos. +6% no treino.", "incomum", 280, {"agi": 2}, "#ffd23f", "#111111", "Atlas", train=0.06, img="escada")
it("treino", "Halteres Ajustáveis", "Força para as divididas. +6% no treino.", "incomum", 320, {"for": 2}, "#455a64", "#c41e3a", "Atlas", train=0.06, img="halter")
it("treino", "Colete GPS", "Mede cada metro corrido. +10% de chance de evoluir no treino.", "raro", 1300, {"res": 1, "vel": 1}, "#c6ff00", "#111111", "Vértice", req={"lvl": 6}, train=0.10, art="vest")
it("treino", "Faixa Elástica Pro", "Resistência progressiva para arranques. +8% no treino.", "raro", 900, {"ace": 2}, "#c41e3a", "#111111", "Fúria", req={"lvl": 5}, train=0.08, art="band")
it("treino", "Centro de Treino Portátil", "Sensores, cronômetro e plano de treino. +15% no treino.", "epico", 3400, {"res": 1, "agi": 1}, "#111111", "#00e5ff", "Trovão", req={"lvl": 12}, train=0.15, img="cronometro")

# ---------- acessórios (2 slots) ----------
it("acessorios", "Faixa de Cabelo", "Tira o suor dos olhos na hora do chute.", "comum", 40, {"fin": 1}, "#ffffff", "#c41e3a", "Brisa", art="headband")
it("acessorios", "Munhequeira", "Conforto e estilo nos punhos.", "comum", 45, {"con": 1}, "#c41e3a", "#ffffff", "Brisa", art="wrist")
it("acessorios", "Protetor Bucal", "Mais confiança nas disputas pelo alto.", "incomum", 260, {"pro": 2, "for": 1}, "#00b0ff", "#ffffff", "Atlas", art="mouth")
it("acessorios", "Luvas Térmicas de Linha", "Para jogos no frio. Feitas para jogador de linha.", "incomum", 240, {"con": 1, "pas": 1}, "#111111", "#c41e3a", "Atlas", art="fieldglove")
it("acessorios", "Fones de Concentração", "Sua playlist antes do jogo: foco total.", "raro", 900, {"fin": 1, "pas": 1, "con": 1}, "#111111", "#d4af37", "Vértice", req={"lvl": 5}, art="phones")
it("acessorios", "Relógio Esportivo", "Controla ritmo e recuperação.", "raro", 1100, {"res": 2, "ace": 1}, "#263238", "#00e5ff", "Trovão", req={"lvl": 6}, art="watch")
it("acessorios", "Braçadeira de Capitão", "Liderança no braço. Exige ser capitão ou ter reputação alta.", "epico", 3000, {"def": 2, "pas": 2, "for": 1}, "#d4af37", "#111111", "Lobos", req={"lvl": 10, "rep": 40}, art="armband")
it("acessorios", "Garrafa Volt", "Exclusiva do patrocínio Energético Volt.", "raro", 1200, {"res": 3}, "#ffd23f", "#111111", "Volt", excl="Energético Volt", img="garrafa")
it("acessorios", "Tornozeleira Pro", "Firmeza no tornozelo para dribles curtos.", "incomum", 280, {"agi": 1, "pro": 1, "dri": 1}, "#111111", "#ffffff", "Atlas", art="wrist")

# ---------- cosméticos (sem bônus) ----------
it("cosmeticos", "Camisa Retrô do Lobos", "Réplica da camisa dos anos 80. Só estilo, sem bônus.", "incomum", 150, {}, "#c41e3a", "#111111", "Lobos", art="shirt")
it("cosmeticos", "Agasalho Preto e Ouro", "Para chegar ao estádio com classe.", "raro", 600, {}, "#111111", "#d4af37", "Lobos", art="jacket")
it("cosmeticos", "Camisa Branca Clássica", "Elegância simples.", "comum", 80, {}, "#f5f5f5", "#c41e3a", "Brisa", art="shirt")
it("cosmeticos", "Agasalho Banco Delta", "Exclusivo do patrocínio Banco Delta.", "raro", 800, {}, "#0b2a5b", "#ffffff", "Delta", excl="Banco Delta", art="jacket")
it("cosmeticos", "Jaqueta Lendária do Ídolo", "Bordada à mão. Só quem tem fama pode vestir.", "lendario", 8000, {}, "#7a1020", "#d4af37", "Lobos", req={"rep": 70}, art="jacket")

PREFIX = {"chuteiras": "CHU", "caneleiras": "CAN", "meias": "MEI", "luvas": "LUV", "treino": "TRE", "acessorios": "ACE", "cosmeticos": "COS"}

# ---------- arte ----------
S = 512

def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (c[3],)

def canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))

def finish(img):
    # sombra suave + contorno escuro: leitura boa em fundo escuro
    a = img.split()[3]
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sh.putalpha(a.point(lambda v: int(v * 0.55)))
    sh = sh.filter(ImageFilter.GaussianBlur(10))
    base = canvas()
    base.alpha_composite(sh, (6, 14))
    edge = a.filter(ImageFilter.MaxFilter(9))
    ol = Image.new("RGBA", img.size, (12, 8, 10, 255))
    ol.putalpha(edge)
    base.alpha_composite(ol)
    base.alpha_composite(img)
    return base.resize((192, 192), Image.LANCZOS)

def gloss(img, box):
    g = canvas()
    d = ImageDraw.Draw(g)
    x0, y0, x1, y1 = box
    d.ellipse((x0, y0, x1, y0 + (y1 - y0) * 0.55), fill=(255, 255, 255, 46))
    m = img.split()[3]
    g.putalpha(Image.fromarray(__import__("numpy").minimum(__import__("numpy").array(g.split()[3]), __import__("numpy").array(m))))
    img.alpha_composite(g)

def boot(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    up = [(70, 300), (95, 215), (160, 175), (235, 168), (265, 120), (335, 108), (370, 140), (395, 230), (450, 268), (468, 312), (440, 340), (95, 345)]
    d.polygon(up, fill=c1)
    d.polygon([(95, 215), (160, 175), (235, 168), (265, 120), (300, 116), (290, 200), (200, 240), (110, 260)], fill=shade(c1, 1.12))
    d.polygon([(60, 335), (470, 312), (478, 350), (70, 372)], fill=shade(c2, 0.8))
    for x in (110, 170, 230, 330, 390, 440):
        d.polygon([(x - 12, 360 - (x - 70) * 0.05), (x + 12, 360 - (x - 70) * 0.05), (x + 6, 395 - (x - 70) * 0.05), (x - 6, 395 - (x - 70) * 0.05)], fill=(235, 235, 235, 255))
    d.polygon([(150, 300), (300, 195), (345, 205), (205, 312)], fill=c2)   # faixa genérica
    for i in range(5):
        y = 150 + i * 22; x = 268 + i * 18
        d.line((x - 30, y + 30, x + 18, y + 6), fill=(245, 245, 245, 255), width=9)
    d.ellipse((330, 112, 372, 150), fill=shade(c1, 0.7))
    gloss(im, (80, 110, 470, 330))
    return im

def shin(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.rounded_rectangle((150, 60, 362, 450), radius=95, fill=c1)
    d.rounded_rectangle((175, 85, 337, 425), radius=80, fill=shade(c1, 1.15))
    d.polygon([(256, 110), (300, 250), (256, 400), (212, 250)], fill=c2)
    for y in (130, 380):
        d.rectangle((150, y, 362, y + 18), fill=shade(c1, 0.7))
    gloss(im, (150, 60, 362, 450))
    return im

def sock(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.polygon([(185, 40), (325, 40), (325, 330), (395, 390), (400, 445), (330, 470), (210, 420), (185, 360)], fill=c1)
    d.rectangle((185, 40, 325, 95), fill=c2)
    d.rectangle((185, 120, 325, 140), fill=c2)
    d.polygon([(330, 410), (400, 420), (400, 445), (330, 470)], fill=shade(c1, 0.75))
    d.polygon([(185, 330), (215, 330), (225, 420), (185, 380)], fill=shade(c1, 0.8))
    gloss(im, (185, 40, 325, 460))
    return im

def glove(c1, c2, field=False):
    im = canvas(); d = ImageDraw.Draw(im)
    for i, (x, h) in enumerate([(150, 150), (205, 185), (262, 195), (318, 175)]):
        d.rounded_rectangle((x, 250 - h, x + 52, 300), radius=26, fill=c1)
    d.rounded_rectangle((140, 230, 380, 420), radius=60, fill=c1)
    d.rounded_rectangle((340, 230, 420, 330), radius=36, fill=c1)
    d.rectangle((150, 400, 370, 470), fill=c2)
    if not field:
        d.rounded_rectangle((170, 260, 350, 390), radius=40, fill=shade(c2, 1.0) if c2[0] + c2[1] + c2[2] > 300 else (40, 40, 40, 255))
    d.line((160, 435, 360, 435), fill=shade(c2, 0.6), width=8)
    gloss(im, (140, 60, 420, 470))
    return im

def vest(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.polygon([(150, 70), (210, 70), (256, 140), (302, 70), (362, 70), (400, 150), (380, 450), (132, 450), (112, 150)], fill=c1)
    d.ellipse((226, 160, 286, 220), fill=c2)
    d.rectangle((132, 300, 380, 330), fill=shade(c1, 0.75))
    gloss(im, (112, 70, 400, 450))
    return im

def band(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.ellipse((90, 120, 422, 400), outline=c1, width=48)
    d.rounded_rectangle((60, 220, 130, 300), radius=18, fill=c2)
    d.rounded_rectangle((382, 220, 452, 300), radius=18, fill=c2)
    return im

def headband(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.ellipse((70, 150, 442, 380), outline=c1, width=58)
    d.arc((70, 150, 442, 380), 200, 340, fill=c2, width=18)
    return im

def wrist(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.ellipse((120, 120, 392, 392), fill=c1)
    d.ellipse((190, 190, 322, 322), fill=(0, 0, 0, 0))
    d.arc((120, 120, 392, 392), 200, 330, fill=c2, width=26)
    gloss(im, (120, 120, 392, 392))
    return im

def mouth(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.chord((100, 140, 412, 420), 180, 360, fill=c1)
    d.chord((150, 200, 362, 380), 180, 360, fill=(0, 0, 0, 0))
    d.rectangle((100, 270, 412, 300), fill=shade(c1, 0.8))
    d.rounded_rectangle((235, 290, 277, 400), radius=16, fill=c2)
    return im

def phones(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.arc((110, 70, 402, 380), 180, 360, fill=c1, width=40)
    for x in (95, 337):
        d.rounded_rectangle((x, 230, x + 80, 380), radius=36, fill=c1)
        d.rounded_rectangle((x + 14, 250, x + 66, 360), radius=24, fill=c2)
    return im

def watch(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.rounded_rectangle((200, 40, 312, 472), radius=40, fill=shade(c1, 0.8))
    d.ellipse((140, 140, 372, 372), fill=c1)
    d.ellipse((168, 168, 344, 344), fill=(18, 22, 26, 255))
    d.line((256, 256, 256, 196), fill=c2, width=10)
    d.line((256, 256, 300, 270), fill=c2, width=10)
    d.arc((168, 168, 344, 344), 280, 40, fill=c2, width=10)
    gloss(im, (140, 140, 372, 372))
    return im

def armband(c1, c2):
    im = canvas(); d = ImageDraw.Draw(im)
    d.rounded_rectangle((70, 170, 442, 342), radius=40, fill=c1)
    d.ellipse((196, 196, 316, 316), outline=c2, width=22)
    d.rectangle((280, 230, 330, 282), fill=c1)
    gloss(im, (70, 170, 442, 342))
    return im

def shirt(c1, c2, jacket=False):
    im = canvas(); d = ImageDraw.Draw(im)
    body = [(150, 70), (210, 60), (256, 95), (302, 60), (362, 70), (450, 150), (400, 220), (370, 195), (370, 460), (142, 460), (142, 195), (112, 220), (62, 150)]
    d.polygon(body, fill=c1)
    if jacket:
        d.line((256, 95, 256, 460), fill=c2, width=10)
        d.polygon([(210, 60), (256, 95), (302, 60), (290, 50), (222, 50)], fill=c2)
        d.rectangle((142, 430, 370, 460), fill=c2)
        for y in (200, 260):
            d.line((150, y, 230, y), fill=shade(c1, 1.3), width=6)
    else:
        d.arc((212, 40, 300, 120), 0, 180, fill=c2, width=14)
        d.rectangle((142, 250, 370, 290), fill=c2)
        d.polygon([(62, 150), (112, 220), (128, 205), (80, 135)], fill=c2)
        d.polygon([(450, 150), (400, 220), (384, 205), (432, 135)], fill=c2)
    gloss(im, (62, 60, 450, 460))
    return im

ART = {"boot": boot, "shin": shin, "sock": sock, "glove": glove, "fieldglove": lambda a, b: glove(a, b, True), "vest": vest,
       "band": band, "headband": headband, "wrist": wrist, "mouth": mouth, "phones": phones, "watch": watch,
       "armband": armband, "shirt": shirt, "jacket": lambda a, b: shirt(a, b, True)}

counter = {}
out = []
for x in I:
    p = PREFIX[x["cat"]]
    counter[p] = counter.get(p, 0) + 1
    iid = "EQ-%s-%03d" % (p, counter[p])
    path = os.path.join(OUT_IMG, iid + ".webp")
    if x["img"]:
        src = Image.open(os.path.join(LIB, x["img"] + ".webp")).convert("RGBA")
        src.thumbnail((192, 192), Image.LANCZOS)
        cv = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        cv.alpha_composite(src, ((192 - src.width) // 2, (192 - src.height) // 2))
        cv.save(path, "WEBP", quality=90)
    else:
        finish(ART[x["art"]](hexc(x["pal"][0]), hexc(x["pal"][1]))).save(path, "WEBP", quality=90)
    out.append({"id": iid, "n": x["n"], "d": x["d"], "cat": x["cat"], "slot": SLOTS[x["cat"]], "rar": x["rar"], "price": x["price"],
                "st": x["st"], "req": x["req"], "brand": x["brand"], "pal": x["pal"], "train": x["train"], "excl": x["excl"], "art": x["art"] or x["img"],
                "img": "res://assets/items/%s.webp" % iid})

json.dump({"version": 1, "items": out}, open(os.path.join(ROOT, "data", "items", "equipment.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(out), "itens")
