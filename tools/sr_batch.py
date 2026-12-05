"""v17: amplia/limpa todos os sprites com o Real-ESRGAN anime (ver sr_build.py / sr_run.py).
Tamanho final por pasta (maior lado, px). Originais copiados para BACKUP antes.
Uso: python3 tools/sr_batch.py modelo.onnx pasta_backup"""
import sys, os, glob, shutil, time
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from sr_run import session, upscale

RULES = [  # (padrão glob, alvo do maior lado, limpar mesmo sem ampliar)
    ('players/*/corpo.webp', 724, True), ('players/*/retrato.webp', 420, True), ('players/*/*.webp', 384, True),
    ('npc/*/*.webp', 400, True), ('cast/*.webp', 520, True), ('girls/*/*.webp', 480, True),
    ('rivals/*.webp', 420, True), ('hugo/*.webp', 440, True), ('lib/staff/*.webp', 360, True),
    ('life/*.webp', 420, False), ('news/*.webp', 720, False), ('news2/*.webp', 720, False),
    ('backgrounds/*.webp', 1080, False), ('icons/*.webp', 192, False), ('icons/cal/*.png', 192, False),
    ('lib/icones/*.webp', 192, False), ('lib/itens/*.webp', 224, False), ('lib/escudos/*.webp', 256, False),
    ('fx/faixas/*.webp', -3, False), ('fx/*.webp', 420, False), ('menu/*.webp', 420, False), ('menu/*.png', 420, False),
    ('trophies/*.webp', 480, False), ('trophies/*.png', 480, False), ('badges/*.png', 288, False),
]
SKIP = {'fx/pitch_grass.webp', 'fx/crowd_strip.webp'}

def main():
    sess = session(sys.argv[1]); backup = sys.argv[2]
    os.chdir(os.path.join(os.path.dirname(__file__), '..', 'assets'))
    done = set(); t0 = time.time(); n = 0
    for pat, target, clean in RULES:
        for f in sorted(glob.glob(pat)):
            if f in done or f in SKIP: continue
            done.add(f)
            im = Image.open(f); m = max(im.size)
            if target < 0: k = float(-target)
            else:
                k = min(4.0, target / m)
                k = round(k * 4) / 4
                if k < 1.15:
                    if not clean: continue
                    k = 1.0
            dst = os.path.join(backup, f)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            if not os.path.exists(dst): shutil.copy2(f, dst)
            out = upscale(sess, Image.open(dst), k)
            if f.endswith('.webp'): out.save(f, 'WEBP', quality=88, method=6)
            else: out.save(f, optimize=True)
            n += 1
            print(f'{f}: {im.size} x{k} -> {out.size}', flush=True)
    print(f'TOTAL {n} imagens em {time.time() - t0:.0f}s')

main()
