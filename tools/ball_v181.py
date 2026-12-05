"""v18.1: bola de futebol realista renderizada em 3D (numpy).
 - assets/fx/ball_sheet.png : 24 quadros (96x96 cada, em linha) da bola de 32 gomos girando em
   torno do eixo horizontal (rolando "para cima" no quadro). Só cor: branco, pentágonos pretos e
   costuras. A luz NÃO vai aqui (o jogo gira o quadro na direção do movimento).
 - assets/fx/ball_shade.png : camada de luz fixa (sombreado de esfera, brilho especular, borda).
Geometria: os 12 pentágonos ficam nos vértices de um icosaedro; cada ponto da esfera pertence ao
pentágono se estiver perto do vértice (produto escalar), e as costuras são as bordas entre os
gomos (mais perto de dois centros de gomo ao mesmo tempo)."""
import numpy as np
from PIL import Image

N = 96; FR = 24; SS = 3          # tamanho do quadro, nº de quadros, superamostragem
phi = (1 + 5 ** 0.5) / 2
ico = np.array([[-1, phi, 0], [1, phi, 0], [-1, -phi, 0], [1, -phi, 0], [0, -1, phi], [0, 1, phi],
                [0, -1, -phi], [0, 1, -phi], [phi, 0, -1], [phi, 0, 1], [-phi, 0, -1], [-phi, 0, 1]], float)
ico /= np.linalg.norm(ico, axis=1, keepdims=True)
# centros dos 20 hexágonos = centros das faces do icosaedro
faces = []
for i in range(12):
    for j in range(i + 1, 12):
        for k in range(j + 1, 12):
            a, b, c = ico[i], ico[j], ico[k]
            if np.dot(a, b) > 0.4 and np.dot(a, c) > 0.4 and np.dot(b, c) > 0.4:
                f = a + b + c; faces.append(f / np.linalg.norm(f))
hexc = np.array(faces)
centers = np.vstack([ico, hexc])      # 32 gomos
is_pent = np.array([True] * 12 + [False] * 20)

def rot_x(t):
    c, s = np.cos(t), np.sin(t)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])

def rot_y(t):
    c, s = np.cos(t), np.sin(t)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])

M = N * SS
ys, xs = np.mgrid[0:M, 0:M]
u = (xs + 0.5) / M * 2 - 1
v = (ys + 0.5) / M * 2 - 1
r2 = u * u + v * v
inside = r2 <= 1.0
z = np.sqrt(np.clip(1 - r2, 0, 1))
P = np.stack([u, -v, z], axis=-1)     # ponto na esfera (y para cima, z para a câmera)
tilt = rot_y(0.35) @ rot_x(0.5)        # orientação inicial "bonita" (não alinhada)

def frame(t):
    R = (rot_x(-t) @ tilt).T             # rola em torno do eixo X (topo indo para longe)
    Q = P @ R.T
    d = Q.reshape(-1, 3) @ centers.T     # proximidade de cada centro de gomo
    order = np.argsort(-d, axis=1)
    best = order[:, 0]; second = order[:, 1]
    d1 = d[np.arange(d.shape[0]), best]; d2 = d[np.arange(d.shape[0]), second]
    pent = is_pent[best]
    col = np.where(pent[:, None], np.array([[24, 24, 28]]), np.array([[246, 246, 244]])).astype(float)
    # costura: diferença pequena entre os dois gomos mais próximos
    seam = np.clip(1 - (d1 - d2) / 0.018, 0, 1)
    col = col * (1 - seam[:, None] * 0.55) + np.array([[60, 60, 64]]) * seam[:, None] * 0.55
    img = col.reshape(M, M, 3)
    a = inside.astype(float)
    rgba = np.dstack([img, a * 255]).astype(np.uint8)
    return Image.fromarray(rgba, 'RGBA').resize((N, N), Image.LANCZOS)

sheet = Image.new('RGBA', (N * FR, N), (0, 0, 0, 0))
for i in range(FR):
    # um quadro por 1/24 de volta; a bola de 32 gomos repete a cada 1/5 de volta visualmente,
    # mas a volta inteira evita "pulos" no padrão
    sheet.paste(frame(2 * np.pi * i / FR), (i * N, 0))
sheet.save('assets/fx/ball_sheet.png', optimize=True)

# camada de luz: sombreado lambert (luz do alto-esquerda), oclusão na borda e brilho especular
L = np.array([-0.45, 0.6, 0.66]); L /= np.linalg.norm(L)
ndl = np.clip(P @ L, 0, 1)
H = (L + np.array([0, 0, 1])); H /= np.linalg.norm(H)
spec = np.clip(P @ H, 0, 1) ** 40
rim = (1 - z) ** 2.2
dark = np.clip((1 - (0.35 + 0.75 * ndl)) * 0.85 + rim * 0.35, 0, 1)
# camada RGBA: preto com alpha = escurecimento; por cima o brilho branco (pré-composto)
shade_rgb = np.zeros((M, M, 3))
alpha = dark.copy()
w = np.clip(spec * 1.1, 0, 1)
shade_rgb = shade_rgb * (1 - w[..., None]) + 255 * w[..., None]
alpha = np.clip(alpha * (1 - w) + w * 0.9, 0, 1) * inside
img = Image.fromarray(np.dstack([shade_rgb, alpha * 255]).astype(np.uint8), 'RGBA').resize((N, N), Image.LANCZOS)
img.save('assets/fx/ball_shade.png', optimize=True)
print('ok', sheet.size, img.size)
