"""v27.3: sons autorais sintetizados para o lance 3D e a partida: passe (toque macio), quique da bola
na grama, bola na trave (metal), cartão (estalo do cartão levantado) e apito final (três toques, o
último longo). Saída: assets/audio/sfx/*.wav. Nada de amostras de terceiros (ver CREDITOS.md)."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from compose_audio import SR, lp, hp, bp, noise, exp_decay, reverb
from scipy.io import wavfile

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio', 'sfx')

# cópia do save() de sfx_v180.py: importar aquele script regravaria os sons dele (não tem __main__)
def save(name, x, stereo_w=0.0):
    x = np.asarray(x, dtype=np.float64)
    if x.ndim == 1:
        d = int(0.012 * SR)
        r = np.concatenate([np.zeros(d), x])[:len(x)]
        st = np.stack([x * (1 - stereo_w) + r * stereo_w, r * (1 - stereo_w) + x * stereo_w], axis=1)
    else:
        st = x
    st = st / max(1e-9, np.abs(st).max()) * 0.89
    fade = int(0.02 * SR)
    st[-fade:] *= np.linspace(1, 0, fade)[:, None]
    wavfile.write(os.path.join(OUT, name + '.wav'), SR, (st * 32767).astype(np.int16))
    print(name, f'{len(st) / SR:.2f}s')

def ball_pass():
    # toque de lado do pé: mais grave e curto que o chute, sem o estalo forte
    n = int(0.2 * SR); t = np.arange(n) / SR
    thump = np.sin(2 * np.pi * (110 + 90 * np.exp(-t / 0.01)) * t) * exp_decay(n, 0.035)
    soft = bp(noise(n), 300, 1800) * exp_decay(n, 0.018) * 0.45
    return np.tanh((thump + soft) * 1.2) * 0.8

def bounce():
    # baque abafado da bola na grama, com um chiado de folhas
    n = int(0.25 * SR); t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * (70 + 70 * np.exp(-t / 0.015)) * t) * exp_decay(n, 0.045)
    grass = bp(noise(n), 1500, 6000) * exp_decay(n, 0.03) * 0.25
    return np.tanh((thud * 1.2 + grass) * 1.1) * 0.75

def post():
    # trave de metal: parciais inarmônicos com decaimento longo, ataque com estalo
    n = int(1.4 * SR); t = np.arange(n) / SR
    x = np.zeros(n)
    for f, a, d in ((523.0, 1.0, 0.55), (1391.0, 0.55, 0.35), (2632.0, 0.35, 0.22), (3911.0, 0.2, 0.12), (812.0, 0.4, 0.45)):
        x += np.sin(2 * np.pi * f * t) * a * exp_decay(n, d)
    hit = hp(noise(n), 2000) * exp_decay(n, 0.008) * 0.8
    thump = np.sin(2 * np.pi * 95 * t) * exp_decay(n, 0.05) * 0.6
    y = np.tanh((x * 0.6 + hit + thump) * 1.2)
    return reverb(np.stack([y, y], axis=1), seconds=1.2, mix=0.18)

def card():
    # cartão levantado: estalo seco de papel duro e um "swish" curto
    n = int(0.3 * SR); t = np.arange(n) / SR
    snap = hp(noise(n), 3000) * exp_decay(n, 0.006)
    swish = bp(noise(n), 1200, 5000) * np.clip(t / 0.06, 0, 1) * exp_decay(n, 0.07) * 0.5
    return np.tanh((snap * 1.3 + swish) * 1.2) * 0.7

def whistle_end():
    # apito de árbitro: tom ~2,9 kHz com a "bolinha" (trinado ~32 Hz); 0,3 s + 0,3 s + 1,0 s
    parts = []
    for dur in (0.3, 0.3, 1.0):
        n = int(dur * SR); t = np.arange(n) / SR
        trill = 1 + 0.035 * np.sign(np.sin(2 * np.pi * 32 * t))
        ph = 2 * np.pi * np.cumsum(2900.0 * trill) / SR
        tone = np.sin(ph) + 0.25 * np.sin(2 * ph)
        breath = bp(noise(n), 2400, 4200) * 0.18
        env = np.clip(t / 0.02, 0, 1) * np.clip((dur - t) / 0.05, 0, 1)
        parts.append((tone * (0.85 + 0.15 * np.sin(2 * np.pi * 32 * t)) + breath) * env)
        parts.append(np.zeros(int(0.16 * SR)))
    x = np.concatenate(parts[:-1])
    return reverb(np.stack([x, x], axis=1), seconds=0.9, mix=0.15)

if __name__ == '__main__':
    save('pass', ball_pass())
    save('bounce', bounce())
    save('post', post())
    save('card', card())
    save('whistle_end', whistle_end())
