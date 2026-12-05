"""v19.0: recorta as folhas de arte enviadas (fundo transparente) em ícones individuais.
Detecta cada peça pela transparência (componentes conectados), ordena por linha e coluna e salva
em webp. Uso: python3 tools/slice_art_v190.py <pasta_com_as_folhas>"""
import sys, os
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets')
SHEETS = {
    'a4cf8c37-image.png': ('art/cat', (7, 2), ['carreira', 'titulos', 'contratos', 'treino', 'relacionamentos', 'familia', 'casas',
                                          'carros', 'investimentos', 'calendario', 'saude', 'midia', 'legado', 'aposentadoria']),
    'cb4e6179-image.png': ('art/awards', (7, 2), ['bola_de_ouro', '-', 'chuteira_de_ouro', 'luva_de_ouro', 'melhor_jovem', '-', '-',
                                             '-', '-', '-', '-', '-', 'artilheiro', 'jogador_do_ano']),
    '342e62ed-image.png': ('art/life', (8, 5), ['casa', 'apartamento', 'mansao', 'estadio', 'academia', 'hospital', 'banco', 'shopping',
                                           'carro', 'moto', 'aviao', 'iate', 'onibus', 'viagem', 'passaporte', 'contrato',
                                           'namorada', 'noivado', 'casamento', 'filho', 'familia', 'amigos', 'empresario', 'imprensa',
                                           'financas', 'investimentos', 'despesas', 'salario', 'patrocinios', 'compras', 'inventario', 'saude',
                                           'treino', 'evolucao', 'objetivos', 'missoes', 'eventos', 'conquistas', 'ranking', 'configuracoes']),
    '5ff5c5ed-image.png': ('art/parents', (2, 1), ['pai', 'mae']),
}
# '-' = peça com marca/troféu real de competição (FIFA, Champions, Libertadores, Copa do Brasil,
# Brasileirão, Copa do Mundo): não entra no jogo.

def pieces(img, grid):
    """Grade regular (colunas x linhas); cada célula é aparada pela transparência."""
    cols, rows = grid
    w, h = img.size
    al = np.array(img)[..., 3]
    out = []
    for r in range(rows):
        for c in range(cols):
            x0, x1 = int(c * w / cols), int((c + 1) * w / cols)
            y0, y1 = int(r * h / rows), int((r + 1) * h / rows)
            m = al[y0:y1, x0:x1] > 20
            # só a peça principal da célula (descarta lascas do brilho das vizinhas)
            lab, k = ndimage.label(ndimage.binary_dilation(m, iterations=3))
            if k > 1:
                sizes = ndimage.sum(np.ones_like(lab), lab, range(1, k + 1))
                m = m & (lab == (int(np.argmax(sizes)) + 1))
            ys, xs = np.where(m)
            if len(xs) == 0:
                out.append((x0, y0, x1, y1)); continue
            out.append((x0 + xs.min(), y0 + ys.min(), x0 + xs.max() + 1, y0 + ys.max() + 1, m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]))
    return out

for f, (sub, grid, names) in SHEETS.items():
    img = Image.open(os.path.join(SRC, f)).convert('RGBA')
    bx = pieces(img, grid)
    print(f, 'peças:', len(bx), 'esperadas:', len(names))
    os.makedirs(os.path.join(OUT, sub), exist_ok=True)
    for b, nm in zip(bx, names):
        if nm == '-': continue
        crop = img.crop(b[:4])
        if len(b) > 4:
            mk = ndimage.binary_dilation(b[4], iterations=4)
            arr = np.array(crop)
            arr[..., 3] = np.where(mk, arr[..., 3], 0)
            crop = Image.fromarray(arr, 'RGBA')
        crop.save(os.path.join(OUT, sub, nm + '.webp'), 'WEBP', quality=90, method=6)
        # versão só do ícone (sem a faixa de texto) para tamanhos pequenos: parte de cima
        if sub in ('art/cat', 'art/awards'):
            w, hh = crop.size
            ic = crop.crop((0, 0, w, int(hh * (0.66 if sub == 'art/cat' else 0.64))))
            ic.save(os.path.join(OUT, sub, nm + '_icon.webp'), 'WEBP', quality=90, method=6)
