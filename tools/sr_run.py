"""Super-resolução dos sprites (v17): Real-ESRGAN anime x4 (ONNX) + redução LANCZOS para o tamanho
final + leve nitidez. Alpha também passa pelo modelo (bordas limpas).
Uso: python3 tools/sr_run.py modelo.onnx fator_final entrada... (sobrescreve, guarda .orig no dir de backup)"""
import sys, os, time
import numpy as np
import onnxruntime as ort
from PIL import Image, ImageFilter

def session(path):
    o = ort.SessionOptions(); o.intra_op_num_threads = os.cpu_count()
    return ort.InferenceSession(path, o, providers=['CPUExecutionProvider'])

def run(sess, rgb, tile=160, pad=10):
    """rgb: HxWx3 float 0..1 -> 4H x 4W x 3 (em blocos com sobreposição)."""
    h, w, _ = rgb.shape
    out = np.zeros((h * 4, w * 4, 3), np.float32)
    for y in range(0, h, tile):
        for x in range(0, w, tile):
            y0, x0 = max(0, y - pad), max(0, x - pad)
            y1, x1 = min(h, y + tile + pad), min(w, x + tile + pad)
            inp = rgb[y0:y1, x0:x1].transpose(2, 0, 1)[None].astype(np.float32)
            r = sess.run(None, {'input': inp})[0][0].transpose(1, 2, 0)
            ty, tx = (y - y0) * 4, (x - x0) * 4
            hh, ww = min(tile, h - y) * 4, min(tile, w - x) * 4
            out[y * 4:y * 4 + hh, x * 4:x * 4 + ww] = r[ty:ty + hh, tx:tx + ww]
    return np.clip(out, 0, 1)

def upscale(sess, im, factor):
    has_a = im.mode in ('RGBA', 'LA') or (im.mode == 'P' and 'transparency' in im.info)
    im = im.convert('RGBA' if has_a else 'RGB')
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb = run(sess, a[..., :3])
    big = Image.fromarray((rgb * 255 + 0.5).astype(np.uint8), 'RGB')
    if has_a:
        al = run(sess, np.repeat(a[..., 3:4], 3, axis=2))[..., 0]
        big.putalpha(Image.fromarray((al * 255 + 0.5).astype(np.uint8), 'L'))
    tw, th = round(im.width * factor), round(im.height * factor)
    res = big.resize((tw, th), Image.LANCZOS) if factor != 4 else big
    return res.filter(ImageFilter.UnsharpMask(radius=1.2, percent=40, threshold=2))

if __name__ == '__main__':
    sess = session(sys.argv[1]); factor = float(sys.argv[2])
    for f in sys.argv[3:]:
        t = time.time()
        im = Image.open(f)
        out = upscale(sess, im, factor)
        out.save(f, 'WEBP', quality=90, method=6) if f.endswith('.webp') else out.save(f, optimize=True)
        print(f'{f}: {im.size} -> {out.size} em {time.time() - t:.1f}s', flush=True)
