"""v18.0: efeitos sonoros novos (sintetizados): chute na bola, torcida explodindo no gol,
corneta de estádio, impacto de cinema e a subida (riser) da abertura. Saída: assets/audio/sfx/*.wav"""
import os, sys
import numpy as np
from scipy.io import wavfile
sys.path.insert(0, os.path.dirname(__file__))
from compose_audio import SR, lp, hp, bp, noise, exp_decay, reverb, master, t_axis

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio', 'sfx')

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

def ball_kick():
    n = int(0.28 * SR); t = np.arange(n) / SR
    thump = np.sin(2 * np.pi * (90 + 160 * np.exp(-t / 0.012)) * t) * exp_decay(n, 0.05)
    slap = bp(noise(n), 900, 5200) * exp_decay(n, 0.012)
    leather = bp(noise(n), 250, 1200) * exp_decay(n, 0.03) * 0.5
    return np.tanh((thump * 1.1 + slap * 0.9 + leather) * 1.4)

def crowd_roar():
    dur = 3.2; n = int(dur * SR); t = np.arange(n) / SR
    swell = np.clip(t / 0.35, 0, 1) ** 1.5 * np.exp(-np.maximum(t - 1.2, 0) / 1.1)
    base = bp(noise(n), 300, 2600) * 0.9 + bp(noise(n), 1800, 6000) * 0.35
    # vozes: muitos "ôôô" desafinados (senoides com vibrato) somados ao ruído
    voices = np.zeros(n)
    rng = np.random.default_rng(7)
    for _ in range(40):
        f = rng.uniform(180, 520); vib = rng.uniform(4, 7); ph = rng.uniform(0, 6.28)
        voices += np.sin(2 * np.pi * f * t + 0.6 * np.sin(2 * np.pi * vib * t) + ph) * rng.uniform(0.2, 1.0)
    voices = bp(voices / 40.0, 200, 3000)
    x = (base * 0.7 + voices * 1.6) * swell
    return reverb(np.stack([x, np.roll(x, 900)], axis=1), seconds=1.6, mix=0.25)

def air_horn():
    dur = 1.1; n = int(dur * SR); t = np.arange(n) / SR
    env = np.clip(t / 0.03, 0, 1) * np.clip((dur - t) / 0.15, 0, 1)
    f = 233.0
    x = sum(np.sign(np.sin(2 * np.pi * f * k * t)) / k for k in (1, 1.5, 2.0)) * env
    x = lp(x, 2600) * 0.6 + lp(np.sin(2 * np.pi * f * 2.01 * t), 3000) * 0.3 * env
    return np.tanh(x * 1.5)

def impact():
    n = int(1.6 * SR); t = np.arange(n) / SR
    sub = np.sin(2 * np.pi * (40 + 60 * np.exp(-t / 0.05)) * t) * exp_decay(n, 0.5)
    crack = hp(noise(n), 2500) * exp_decay(n, 0.04) * 0.7
    body = lp(noise(n), 900) * exp_decay(n, 0.25) * 0.6
    x = np.tanh((sub * 1.4 + crack + body) * 1.3)
    return reverb(np.stack([x, x], axis=1), seconds=2.2, mix=0.3)

def riser():
    dur = 1.4; n = int(dur * SR); t = np.arange(n) / SR
    k = t / dur
    sweep = np.sin(2 * np.pi * np.cumsum(220 + 1400 * k ** 2) / SR) * 0.35
    nz = hp(noise(n), 1500) * k ** 2 * 0.6
    x = (sweep + nz) * (k ** 1.6)
    return reverb(np.stack([x, np.roll(x, 600)], axis=1), seconds=1.2, mix=0.2)

save('kick', ball_kick(), 0.1)
save('crowd_roar', crowd_roar())
save('horn', air_horn(), 0.2)
save('impact', impact())
save('riser', riser())
