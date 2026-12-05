#!/usr/bin/env python3
"""Rumo ao Estrelato — trilhas, torcida e efeitos sonoros gerados por código (v15.1).

Tudo é sintetizado aqui (sem amostras de terceiros): bateria, baixo, pads, metais, piano
elétrico, percussão de samba e torcida. As músicas saem em OGG Vorbis estéreo 44,1 kHz com
loop perfeito (a cauda do reverb volta para o começo); efeitos em WAV mono 44,1 kHz.

    python3 tools/compose_audio.py            # gera tudo em assets/audio/
    python3 tools/compose_audio.py musica     # só as músicas
"""
import os, sys, subprocess, tempfile
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(15)

# ------------------------------------------------------------------ utilidades
def mtof(m): return 440.0 * 2 ** ((m - 69) / 12.0)
def t_axis(dur): return np.arange(int(dur * SR)) / SR

def env_adsr(n, a, d, s, r, sus_len=None):
    """Envelope ADSR com n amostras (r dentro de n)."""
    a, d, r = int(a * SR), int(d * SR), int(r * SR)
    e = np.zeros(n)
    k = 0
    if a > 0:
        m = min(a, n); e[:m] = np.linspace(0, 1, a)[:m]; k = m
    if k < n and d > 0:
        m = min(d, n - k); e[k:k + m] = np.linspace(1, s, d)[:m]; k += m
    rel_start = max(k, n - r)
    e[k:rel_start] = s
    if rel_start < n:
        e[rel_start:] = np.linspace(e[rel_start - 1] if rel_start > 0 else s, 0, n - rel_start)
    return e

def exp_decay(n, tau): return np.exp(-np.arange(n) / (tau * SR))

def lp(x, fc, order=2):
    fc = min(fc, SR * 0.45)
    b, a = signal.butter(order, fc / (SR / 2), "low"); return signal.lfilter(b, a, x)
def hp(x, fc, order=2):
    b, a = signal.butter(order, fc / (SR / 2), "high"); return signal.lfilter(b, a, x)
def bp(x, lo, hi, order=2):
    b, a = signal.butter(order, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], "band"); return signal.lfilter(b, a, x)

def saw(f, t, phase=0.0): return 2.0 * ((f * t + phase) % 1.0) - 1.0
def sqr(f, t, duty=0.5): return np.where(((f * t) % 1.0) < duty, 1.0, -1.0)
def noise(n): return rng.uniform(-1, 1, n)

def add(buf, x, start, pan=0.0, gain=1.0):
    """Soma x (mono) no buffer estéreo a partir de `start` (amostras), com pan -1..1."""
    if start >= buf.shape[0]: return
    end = min(buf.shape[0], start + len(x))
    seg = x[: end - start] * gain
    if len(seg) > 400:                      # micro-fade no fim: nenhuma nota termina cortada seca
        seg = seg.copy(); seg[-128:] *= np.linspace(1, 0, 128)
    l = np.cos((pan + 1) * np.pi / 4); r = np.sin((pan + 1) * np.pi / 4)
    buf[start:end, 0] += seg * l * 1.414
    buf[start:end, 1] += seg * r * 1.414

def reverb(st, seconds=1.8, mix=0.18, bright=5000):
    """Reverb por convolução com resposta de ruído decrescente (L/R descorrelacionados)."""
    n = int(seconds * SR)
    out = st.copy()
    for ch in range(2):
        ir = noise(n) * np.exp(-np.arange(n) / (seconds * SR / 6.5))
        ir = lp(ir, bright)
        ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        wet = signal.fftconvolve(st[:, ch], ir)[: st.shape[0]]
        out[:, ch] = st[:, ch] + wet * mix
    return out

def master(st, target=0.89):
    st = st - np.mean(st, axis=0)
    peak = np.max(np.abs(st)) + 1e-9
    st = st / peak * 1.25
    st = np.tanh(st) / np.tanh(1.25)       # saturação suave (cola a mixagem)
    return st * target

# ------------------------------------------------------------------ instrumentos
def kick(punch=1.0):
    n = int(0.42 * SR); t = np.arange(n) / SR
    f = 46 + 110 * np.exp(-t / 0.035)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * exp_decay(n, 0.16)
    m = int(0.005 * SR)
    x[:m] += lp(noise(m), 4500) * 0.22 * punch * np.linspace(1, 0, m)   # "tac" do batedor, sem estalo
    return np.tanh(x * 1.6) * 0.9

def snare():
    n = int(0.3 * SR); t = np.arange(n) / SR
    body = np.sin(2 * np.pi * 185 * t) * exp_decay(n, 0.05)
    nz = bp(noise(n), 1500, 9000) * exp_decay(n, 0.09)
    return body * 0.55 + nz * 0.9

def clap():
    n = int(0.35 * SR); x = np.zeros(n)
    for k, d in enumerate([0, 0.011, 0.022, 0.034]):
        s = int(d * SR); m = n - s
        x[s:] += noise(m) * exp_decay(m, 0.012 if k < 3 else 0.12)
    return bp(x, 900, 4500) * 1.1

def hat(open_=False):
    n = int((0.3 if open_ else 0.06) * SR)
    x = hp(noise(n), 7000, 3) * exp_decay(n, 0.09 if open_ else 0.018)
    return x * 0.55

def crash():
    n = int(1.8 * SR); t = np.arange(n) / SR
    metal = sum(np.sin(2 * np.pi * f * t) for f in [3200, 4150, 5230, 6900, 8100]) / 5
    x = (hp(noise(n), 4000) * 0.8 + metal * 0.25) * exp_decay(n, 0.45)
    return x * 0.5

def tom(freq=110):
    n = int(0.5 * SR); t = np.arange(n) / SR
    f = freq * (1 + 0.6 * np.exp(-t / 0.05))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_decay(n, 0.18) * 0.8

def surdo(freq=62):
    n = int(0.9 * SR); t = np.arange(n) / SR
    f = freq * (1 + 0.25 * np.exp(-t / 0.04))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_decay(n, 0.35)
    x[: int(0.006 * SR)] += lp(noise(int(0.006 * SR)), 2000) * 0.6
    return x

def tamborim():
    n = int(0.09 * SR); t = np.arange(n) / SR
    return (np.sin(2 * np.pi * 820 * t) * 0.6 + bp(noise(n), 2000, 7000) * 0.6) * exp_decay(n, 0.022)

def agogo(high=True):
    n = int(0.35 * SR); t = np.arange(n) / SR
    f = 950 if high else 700
    x = np.sin(2 * np.pi * f * t + 2.2 * np.sin(2 * np.pi * f * 1.48 * t) * exp_decay(n, 0.06))
    return x * exp_decay(n, 0.11) * 0.45

def shaker():
    n = int(0.08 * SR)
    e = np.minimum(np.linspace(0, 1, n) * 4, 1) * exp_decay(n, 0.025)
    return hp(noise(n), 5000) * e * 0.35

def bass_note(m, dur, bright=900, sub=0.6):
    n = int(dur * SR); t = np.arange(n) / SR; f = mtof(m)
    x = lp(saw(f, t), bright, 2) * 0.8 + np.sin(2 * np.pi * f * t) * sub
    return x * env_adsr(n, 0.004, 0.12, 0.7, min(0.06, dur * 0.4))

def pad_note(m, dur, cutoff=1900, det=0.07, attack=0.35):
    n = int((dur + 0.6) * SR); t = np.arange(n) / SR; f = mtof(m)
    x = sum(saw(f * 2 ** (c * det / 12), t, rng.random()) for c in (-1, 0, 1)) / 3
    x = lp(x, cutoff, 2)
    return x * env_adsr(n, attack, 0.3, 0.8, 0.6)

def brass(m, dur, bright=3200):
    n = int((dur + 0.15) * SR); t = np.arange(n) / SR; f = mtof(m)
    x = sum(saw(f * 2 ** (c * 0.06 / 12), t, rng.random()) for c in (-2, -1, 0, 1, 2)) / 5
    dark, br = lp(x, 900, 2), lp(x, bright, 2)
    fe = exp_decay(n, 0.09)                           # abre brilhante e escurece
    x = br * fe + dark * (1 - fe)
    return x * env_adsr(n, 0.012, 0.15, 0.75, 0.12)

def pluck(m, dur, bright=4200):
    n = int((dur + 0.3) * SR); t = np.arange(n) / SR; f = mtof(m)
    x = saw(f, t) * 0.6 + sqr(f, t, 0.3) * 0.4
    fe = exp_decay(n, 0.05)
    x = lp(x, bright, 2) * fe + lp(x, 700, 2) * (1 - fe)
    return x * exp_decay(n, 0.28) * env_adsr(n, 0.002, 0.0, 1.0, 0.05)

def epiano(m, dur):
    n = int((dur + 0.8) * SR); t = np.arange(n) / SR; f = mtof(m)
    idx = 1.8 * exp_decay(n, 0.25) + 0.25
    x = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    x += 0.25 * np.sin(2 * np.pi * f * 4 * t) * exp_decay(n, 0.05)     # "tine" do ataque
    trem = 1 + 0.12 * np.sin(2 * np.pi * 4.5 * t)
    return x * exp_decay(n, 0.9) * env_adsr(n, 0.003, 0.0, 1.0, 0.25) * trem

def bell(m, dur):
    n = int((dur + 1.0) * SR); t = np.arange(n) / SR; f = mtof(m)
    x = np.sin(2 * np.pi * f * t + 3.0 * exp_decay(n, 0.3) * np.sin(2 * np.pi * f * 3.5 * t))
    return x * exp_decay(n, 0.6)

def lead(m, dur, bright=3600, vib=True):
    n = int((dur + 0.1) * SR); t = np.arange(n) / SR; f = mtof(m)
    if vib:
        f = f * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.18) * 4, 0, 1))
    ph = np.cumsum(f) / SR
    x = (2 * (ph % 1.0) - 1) * 0.55 + np.where((ph % 1.0) < 0.5, 1, -1) * 0.35
    return lp(x, bright, 2) * env_adsr(n, 0.01, 0.1, 0.8, 0.08)

def strings(m, dur):
    n = int((dur + 0.8) * SR); t = np.arange(n) / SR; f = mtof(m) * (1 + 0.004 * np.sin(2 * np.pi * 5 * t))
    ph = np.cumsum(f) / SR
    x = sum(2 * ((ph * 2 ** (c * 0.08 / 12) + rng.random()) % 1.0) - 1 for c in (-1, 0, 1)) / 3
    return lp(x, 2600, 2) * env_adsr(n, 0.25, 0.2, 0.85, 0.7)

# ------------------------------------------------------------------ harmonia
MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]

def chord(root, deg, scale, seventh=False, inv=0):
    """Notas do acorde no grau `deg` (0..6) da escala, a partir de `root` (midi)."""
    idx = [deg, deg + 2, deg + 4] + ([deg + 6] if seventh else [])
    notes = [root + scale[i % 7] + 12 * (i // 7) for i in idx]
    for _ in range(inv): notes = notes[1:] + [notes[0] + 12]
    return notes

def degree_note(root, scale, d):
    return root + scale[d % 7] + 12 * (d // 7)

# ------------------------------------------------------------------ arranjador
class Song:
    def __init__(self, bpm, bars, beats=4):
        self.bpm = bpm; self.bars = bars; self.beats = beats
        self.beat = 60.0 / bpm; self.bar = self.beat * beats
        self.length = self.bar * bars
        self.buf = np.zeros((int((self.length + 3.0) * SR), 2))
        self.dry = np.zeros_like(self.buf)          # sem reverb (bateria/baixo)
        self.kicks = []

    def at(self, bar, beat=0.0): return int((bar * self.bar + beat * self.beat) * SR)
    def put(self, x, bar, beat=0.0, pan=0.0, gain=1.0, wet=True, humanize=0.0):
        s = self.at(bar, beat) + (int(rng.normal(0, humanize) * SR) if humanize else 0)
        add(self.buf if wet else self.dry, x, max(0, s), pan, gain)

    def render(self, rev=1.8, mix=0.2, duck=0.35):
        wet = reverb(self.buf, rev, mix)
        st = wet + self.dry
        if duck > 0 and self.kicks:                 # "sidechain": tudo abaixa um pouco no bumbo
            env = np.ones(st.shape[0])
            dl = int(0.22 * SR)
            shape = 1 - duck * np.exp(-np.arange(dl) / (0.06 * SR))
            for k in self.kicks:
                e = min(st.shape[0], k + dl); env[k:e] = np.minimum(env[k:e], shape[: e - k])
            wet_only = wet * env[:, None]
            st = wet_only + self.dry
        n = int(self.length * SR)
        out = st[:n].copy()
        tail = st[n:]
        out[: tail.shape[0]] += tail                # loop perfeito: a cauda volta ao começo
        return master(out)

def drums(song, bar, style, fill=False, intensity=1.0):
    b = song
    K, S, H, O, C = kick(), snare(), hat(), hat(True), clap()
    if style == "anthem":
        for bt in (0, 1, 2, 3):
            b.put(K, bar, bt, gain=0.95 * intensity, wet=False); b.kicks.append(b.at(bar, bt))
        for bt in (1, 3): b.put(S, bar, bt, gain=0.75 * intensity, pan=0.05); b.put(C, bar, bt, gain=0.4 * intensity, pan=-0.1)
        for k in range(8): b.put(H if k % 2 == 0 else O, bar, k * 0.5 + 0.5 if k % 2 else k * 0.5, pan=0.3, gain=0.35 * intensity, humanize=0.003)
    elif style == "pop":
        for bt in (0, 1.5, 2.5): b.put(K, bar, bt, gain=0.9 * intensity, wet=False); b.kicks.append(b.at(bar, bt))
        for bt in (1, 3): b.put(S, bar, bt, gain=0.6 * intensity, pan=0.05); b.put(C, bar, bt, gain=0.35 * intensity)
        for k in range(16):
            if k % 2 == 0 or rng.random() < 0.4: b.put(H, bar, k * 0.25, pan=0.35, gain=(0.32 if k % 4 == 2 else 0.2) * intensity, humanize=0.004)
    elif style == "tense":
        for bt in (0, 0.75, 2, 2.75): b.put(K, bar, bt, gain=0.95 * intensity, wet=False); b.kicks.append(b.at(bar, bt))
        for bt in (1, 3): b.put(S, bar, bt, gain=0.7 * intensity)
        for k in range(16): b.put(H, bar, k * 0.25, pan=0.3, gain=(0.3 if k % 2 else 0.18) * intensity, humanize=0.002)
        for bt, f in ((3.5, 130), (3.75, 100)): b.put(tom(f), bar, bt, gain=0.5 * intensity, pan=-0.3)
    elif style == "lofi":
        for bt in (0, 1.75, 2.5): b.put(K * 0.8, bar, bt, gain=0.7 * intensity, wet=False); b.kicks.append(b.at(bar, bt))
        for bt in (1, 3): b.put(lp(S, 4500) * 0.8, bar, bt + 0.02, gain=0.5 * intensity)
        for k in range(8): b.put(H, bar, k * 0.5 + (0.08 if k % 2 else 0), pan=0.25, gain=0.18 * intensity, humanize=0.008)
    elif style == "samba":
        for bt in (0, 2): b.put(surdo(68), bar, bt, gain=0.6 * intensity, wet=False)
        for bt in (1, 3): b.put(surdo(56), bar, bt, gain=0.85 * intensity, wet=False); b.kicks.append(b.at(bar, bt))
        tam = [0, 0.75, 1.5, 2, 2.75, 3.5]
        for bt in tam: b.put(tamborim(), bar, bt, pan=0.4, gain=0.5 * intensity, humanize=0.003)
        for k in range(16): b.put(shaker(), bar, k * 0.25, pan=-0.45, gain=(0.5 if k % 4 == 2 else 0.3) * intensity, humanize=0.003)
        ag = [(0, True), (0.5, True), (1, False), (1.75, True), (2.5, False), (3, True)]
        for bt, h in ag: b.put(agogo(h), bar, bt, pan=0.15, gain=0.35 * intensity)
        b.put(S * 0.5, bar, 3.75, gain=0.35 * intensity)
    if fill:
        for k, f in enumerate([180, 150, 120, 95]): b.put(tom(f), bar, 3 + k * 0.25, pan=-0.4 + k * 0.25, gain=0.6 * intensity)

def chord_layer(song, bar, notes, inst, pan_spread=0.5, gain=0.25, dur_beats=None, rhythm=None):
    if rhythm is None:
        dur = (dur_beats or song.beats) * song.beat
        for i, m in enumerate(notes):
            song.put(inst(m, dur), bar, 0, pan=(i / max(1, len(notes) - 1) - 0.5) * 2 * pan_spread, gain=gain)
    else:
        for bt, dl in rhythm:
            for i, m in enumerate(notes):
                song.put(inst(m, dl * song.beat), bar, bt, pan=(i / max(1, len(notes) - 1) - 0.5) * 2 * pan_spread, gain=gain, humanize=0.002)

def melody(song, bar0, line, inst, gain=0.3, pan=0.0):
    """line: lista de (beat absoluto desde bar0, midi, duração em beats); midi None = pausa."""
    for bt, m, d in line:
        if m is None: continue
        song.put(inst(m, d * song.beat), bar0, bt, pan=pan, gain=gain, humanize=0.003)

# ------------------------------------------------------------------ trilhas
def track_menu():
    """Hino épico (lá menor, 118 BPM): metais, cordas e bateria de estádio."""
    s = Song(118, 32)
    root = 57; sc = MINOR
    prog = [0, 5, 2, 6]          # Am F C G
    hook = [(0, 69, 1), (1, 72, 0.5), (1.5, 71, 0.5), (2, 69, 1), (3, 76, 1),
            (4, 74, 1.5), (5.5, 72, 0.5), (6, 71, 1), (7, 67, 1),
            (8, 69, 1), (9, 72, 0.5), (9.5, 71, 0.5), (10, 69, 1), (11, 79, 1),
            (12, 76, 2), (14, 74, 1), (15, 71, 1)]
    for bar in range(32):
        deg = prog[bar % 4]
        sec = bar // 8           # 0 intro, 1 A, 2 B (refrão), 3 A'
        ch = chord(root, deg, sc, inv=1)
        bass = degree_note(root - 24, sc, deg)
        chord_layer(s, bar, ch, strings, 0.6, 0.11 if sec == 0 else 0.09)
        if sec >= 1:
            drums(s, bar, "anthem", fill=(bar % 8 == 7), intensity=0.85 if sec == 1 else 1.0)
            for k in range(8): s.put(bass_note(bass + (12 if k % 2 else 0), s.beat * 0.45, 700), bar, k * 0.5, gain=0.32, wet=False)
            chord_layer(s, bar, [n + 12 for n in ch], brass, 0.5, 0.06 if sec == 1 else 0.085, rhythm=[(0, 0.5), (1.5, 0.5), (2.5, 1.0)])
        else:
            s.put(tom(70), bar, 0, gain=0.6)
            s.put(bass_note(bass, s.bar, 500), bar, 0, gain=0.3, wet=False)
        if bar % 8 == 0 and bar > 0: s.put(crash(), bar, 0, pan=0.3, gain=0.5)
    for start in (8, 16, 24):
        melody(s, start, hook, lead, 0.15 if start != 16 else 0.18, pan=0.0)
        melody(s, start + 4, [(b, m, d) for b, m, d in hook], lead, 0.15 if start != 16 else 0.18)
        if start == 16:   # refrão com metais dobrando a melodia uma oitava abaixo
            melody(s, start, [(b, m - 12, d) for b, m, d in hook], brass, 0.07, pan=-0.2)
            melody(s, start + 4, [(b, m - 12, d) for b, m, d in hook], brass, 0.07, pan=0.2)
    return s.render(2.2, 0.22, 0.3)

def track_carreira():
    """Pop animado (ré maior, 104 BPM): pluck, baixo funk e palmas."""
    s = Song(104, 32)
    root = 62; sc = MAJOR
    prog = [0, 5, 3, 4]          # D Bm G A
    riff = [(0, 74, 0.5), (0.75, 76, 0.25), (1, 78, 0.5), (2, 76, 0.5), (2.5, 74, 0.5), (3, 71, 1),
            (4, 74, 0.5), (4.75, 76, 0.25), (5, 78, 0.5), (6, 81, 0.75), (7, 79, 1)]
    for bar in range(32):
        deg = prog[bar % 4]; sec = bar // 8
        ch = chord(root, deg, sc, seventh=(sec == 2))
        bn = degree_note(root - 24, sc, deg)
        drums(s, bar, "pop", fill=(bar % 8 == 7), intensity=0.7 if sec == 0 else 1.0)
        for bt, o, d in [(0, 0, 0.75), (0.75, 12, 0.25), (1.5, 0, 0.5), (2.5, 0, 0.5), (3, 7, 0.5), (3.5, 12, 0.5)]:
            s.put(bass_note(bn + o, d * s.beat, 1100, 0.5), bar, bt, gain=0.3, wet=False)
        chord_layer(s, bar, ch, pluck, 0.6, 0.09, rhythm=[(0.5, 0.4), (1.5, 0.4), (2.5, 0.4), (3.25, 0.4)])
        chord_layer(s, bar, [n - 12 for n in ch], pad_note, 0.7, 0.05)
        if bar % 8 == 0 and bar > 0: s.put(crash(), bar, 0, pan=-0.3, gain=0.35)
    for start in (8, 12, 16, 20, 24, 28):
        melody(s, start, riff, bell if start in (16, 20) else lead, 0.11 if start in (16, 20) else 0.12, pan=0.1)
    return s.render(1.6, 0.18, 0.28)

def track_partida():
    """Tensa e pulsante (mi menor, 128 BPM): ostinato de baixo, toms e cordas em staccato."""
    s = Song(128, 32)
    root = 52; sc = MINOR
    prog = [0, 0, 5, 6, 0, 0, 3, 4]
    for bar in range(32):
        deg = prog[bar % 8]; sec = bar // 8
        bn = degree_note(root - 12, sc, deg)
        drums(s, bar, "tense", fill=(bar % 8 == 7), intensity=0.75 if sec == 0 else (1.0 if sec != 2 else 0.85))
        for k in range(16):
            o = 12 if k % 4 == 3 else 0
            s.put(bass_note(bn + o, s.beat * 0.22, 1300, 0.45), bar, k * 0.25, gain=0.27, wet=False)
        ch = chord(root + 12, deg, sc)
        chord_layer(s, bar, ch, strings, 0.6, 0.07)
        if sec >= 1:
            chord_layer(s, bar, [n + 12 for n in ch], brass, 0.5, 0.05 if sec != 3 else 0.07, rhythm=[(0, 0.25), (0.75, 0.25), (2, 0.25), (2.75, 0.5)])
        if sec == 2:   # tensão subindo: sino em colcheias
            for k in range(8): s.put(bell(ch[k % 3] + 24, 0.2), bar, k * 0.5, gain=0.05, pan=0.4)
        if bar % 8 == 0: s.put(crash(), bar, 0, pan=0.2, gain=0.4)
    return s.render(1.4, 0.16, 0.32)

def track_conversa():
    """Lo-fi romântico (fá maior, 84 BPM): piano elétrico com sétimas, bateria macia e vinil."""
    s = Song(84, 24)
    root = 53; sc = MAJOR
    prog = [0, 5, 1, 4]          # Fmaj7 Dm7 Gm7 C7
    mel = [(0, 76, 1.5), (1.5, 74, 0.5), (2, 72, 1), (3, 69, 1), (4, 74, 2), (6, 72, 1), (7, 70, 1),
           (8, 69, 1.5), (9.5, 72, 0.5), (10, 76, 1), (11, 77, 1), (12, 76, 3), (15, 72, 1)]
    for bar in range(24):
        deg = prog[bar % 4]; sec = bar // 8
        ch = chord(root, deg, sc, seventh=True)
        drums(s, bar, "lofi", intensity=0.0 if bar < 2 else 0.9)
        s.put(bass_note(degree_note(root - 24, sc, deg), s.beat * 1.6, 500, 0.8), bar, 0, gain=0.26, wet=False)
        s.put(bass_note(degree_note(root - 24, sc, deg) + 7, s.beat * 0.8, 500, 0.8), bar, 2.5, gain=0.2, wet=False)
        chord_layer(s, bar, [n + 12 for n in ch], epiano, 0.6, 0.075, rhythm=[(0, 1.5), (1.75, 0.5), (2.5, 1.5)])
    for start in (4, 12, 16):
        melody(s, start, mel, epiano, 0.1, pan=0.15)
    out = s.render(2.4, 0.25, 0.2)
    crackle = np.zeros(out.shape[0])                  # chiado de vinil bem baixo
    for p in rng.integers(0, out.shape[0] - 200, 900): crackle[p:p + 40] += rng.uniform(-1, 1) * np.exp(-np.arange(40) / 6)
    hiss = lp(noise(out.shape[0]), 6000) * 0.012
    out[:, 0] += crackle * 0.04 + hiss; out[:, 1] += crackle * 0.035 + hiss
    return master(out, 0.8)

def track_festa():
    """Samba de comemoração (sol maior, 124 BPM): bateria de escola, metais e cavaquinho."""
    s = Song(124, 32)
    root = 55; sc = MAJOR
    prog = [0, 3, 4, 0, 5, 1, 4, 0]
    mel = [(0, 79, 0.5), (0.5, 81, 0.5), (1, 83, 1), (2, 81, 0.5), (2.75, 79, 0.75), (3.5, 76, 0.5),
           (4, 78, 0.5), (4.5, 79, 0.5), (5, 81, 1), (6, 79, 0.5), (6.75, 78, 0.75), (7.5, 74, 0.5)]
    for bar in range(32):
        deg = prog[bar % 8]; sec = bar // 8
        ch = chord(root + 12, deg, sc, seventh=(deg in (4, 1)))
        drums(s, bar, "samba", intensity=0.85 if sec == 0 else 1.0)
        bn = degree_note(root - 12, sc, deg)
        for bt, o in [(0, 0), (1, 7), (1.75, 0), (2, 0), (3, 7), (3.5, 5)]:
            s.put(bass_note(bn + o, s.beat * 0.4, 900, 0.5), bar, bt, gain=0.25, wet=False)
        # cavaquinho: acordes curtos sincopados
        chord_layer(s, bar, [n + 12 for n in ch], pluck, 0.4, 0.05,
                    rhythm=[(0, 0.2), (0.75, 0.2), (1.5, 0.2), (2.25, 0.2), (3, 0.2), (3.5, 0.2)])
        if sec >= 1:
            chord_layer(s, bar, ch, brass, 0.5, 0.06, rhythm=[(1.5, 0.4), (3.5, 0.4)])
        if bar % 8 == 0: s.put(crash(), bar, 0, gain=0.4)
    for start in (8, 10, 16, 18, 24, 26, 28, 30):
        melody(s, start, mel, brass if start >= 16 else lead, 0.09 if start >= 16 else 0.11, pan=-0.1)
    return s.render(1.5, 0.16, 0.25)

# ------------------------------------------------------------------ torcida
def crowd_ambient(dur=40.0):
    """Torcida: murmúrio, ondas de barulho, palmas ritmadas e um canto distante (loop de 40 s)."""
    n = int(dur * SR); t = np.arange(n) / SR
    out = np.zeros((n + int(2 * SR), 2))
    for ch in range(2):
        base = lp(noise(out.shape[0]), 1400, 2) + 0.4 * bp(noise(out.shape[0]), 300, 900)
        swell = 0.55 + 0.25 * np.sin(2 * np.pi * (t.size and np.arange(out.shape[0]) / SR) / 11.0 + ch) \
                + 0.15 * np.sin(2 * np.pi * np.arange(out.shape[0]) / SR / 4.3 + 2 * ch)
        out[:, ch] = base * swell * 0.5
    # palmas ritmadas em alguns trechos (3 palmas + pausa, como arquibancada)
    for sec_start in (6.0, 22.0, 33.0):
        bpm = 132; beat = 60 / bpm
        for k in range(24):
            if k % 4 == 3: continue
            p = int((sec_start + k * beat) * SR)
            for v in range(14):        # muitas pessoas, levemente fora de tempo
                j = p + int(rng.normal(0, 0.018) * SR)
                c = clap() * rng.uniform(0.15, 0.35)
                add(out, c, j, pan=rng.uniform(-0.9, 0.9), gain=0.5)
    # canto distante: coro de vozes (vogais "ô" / "é") em duas notas
    def voice(f, d, vowel):
        m = int(d * SR); tt = np.arange(m) / SR
        g = saw(f * (1 + 0.01 * np.sin(2 * np.pi * rng.uniform(4, 6) * tt)), tt, rng.random())
        f1, f2 = (450, 800) if vowel == "o" else (500, 1700)
        x = bp(g, f1 * 0.8, f1 * 1.25) + 0.6 * bp(g, f2 * 0.85, f2 * 1.2)
        return x * env_adsr(m, 0.08, 0.1, 0.8, 0.2)
    for start in (14.0, 28.0):
        notes = [(0, 0.9, 0, "o"), (1.0, 0.9, 4, "e"), (2.0, 0.6, 0, "o"), (2.7, 1.5, 4, "e")]
        for bt, d, semi, vw in notes:
            for v in range(18):
                f = 196 * 2 ** ((semi + rng.normal(0, 0.15)) / 12) * (2 if v % 3 == 0 else 1)
                add(out, voice(f, d, vw) * 0.05, int((start + bt + rng.normal(0, 0.03)) * SR), pan=rng.uniform(-0.8, 0.8))
    out = reverb(out, 2.5, 0.35, 3500)
    loop = out[:n].copy()
    loop[: out.shape[0] - n] += out[n:]
    return master(loop, 0.75)

# ------------------------------------------------------------------ efeitos
def fx_click():
    n = int(0.045 * SR); t = np.arange(n) / SR
    return (np.sin(2 * np.pi * 1800 * t) * exp_decay(n, 0.006) + hp(noise(n), 3000) * exp_decay(n, 0.003) * 0.4) * 0.7

def fx_ok():
    out = np.zeros(int(0.45 * SR))
    for k, m in enumerate([76, 83]):
        x = bell(m, 0.25)[: int(0.4 * SR)]
        s = int(k * 0.07 * SR); out[s:s + len(x)] += x[: len(out) - s] * 0.5
    return out

def fx_bad():
    n = int(0.45 * SR); t = np.arange(n) / SR
    f = 220 * np.exp(-t * 1.2)
    x = lp(saw(1, np.cumsum(f) / SR), 1200) * env_adsr(n, 0.005, 0.1, 0.6, 0.15)
    return x * 0.6

def fx_level():
    out = np.zeros(int(1.2 * SR))
    for k, m in enumerate([72, 76, 79, 84]):
        x = bell(m, 0.6) * 0.4
        ld = lead(m, 0.25, 4000, False) * 0.15; x[: len(ld)] += ld
        s = int(k * 0.09 * SR); e = min(len(out), s + len(x)); out[s:e] += x[: e - s]
    return out

def fx_coin():
    out = np.zeros(int(0.6 * SR))
    for k, m in enumerate([88, 93]):
        x = bell(m, 0.3); s = int(k * 0.06 * SR); e = min(len(out), s + len(x)); out[s:e] += x[: e - s] * 0.45
    return out

def fx_notify():
    out = np.zeros(int(0.5 * SR))
    for k, m in enumerate([81, 88]):
        x = epiano(m, 0.2); s = int(k * 0.08 * SR); e = min(len(out), s + len(x)); out[s:e] += x[: e - s] * 0.5
    return out

def fx_whistle():
    n = int(0.75 * SR); t = np.arange(n) / SR
    f = 2650 * (1 + 0.035 * np.sin(2 * np.pi * 42 * t))       # trinado da bolinha do apito
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.25 * bp(noise(n), 2000, 4000)
    return x * env_adsr(n, 0.02, 0.05, 0.85, 0.12) * 0.5

def fx_page():
    n = int(0.35 * SR)
    x = bp(noise(n), 1500, 7000) * np.concatenate([np.linspace(0, 1, n // 3), np.linspace(1, 0, n - n // 3)]) ** 2
    return x * 0.5

def fx_whoosh(dur=0.45, lo=300, hi=4000):
    n = int(dur * SR); x = noise(n); out = np.zeros(n)
    seg = 512
    for i in range(0, n, seg):            # filtro que varre do grave ao agudo
        k = i / n; fc = lo + (hi - lo) * k ** 1.5
        y = bp(x[max(0, i - 2048): i + seg], fc * 0.6, fc * 1.4)
        out[i:i + seg] = y[-len(out[i:i + seg]):]
    env = np.sin(np.linspace(0, np.pi, n)) ** 1.5
    return out * env * 0.9

def fx_goal():
    """Explosão de gol: bumbo + prato + "uooo" da torcida subindo."""
    n = int(2.6 * SR); out = np.zeros(n)
    k = kick(); out[: len(k)] += k * 0.7
    c = crash(); out[: len(c)] += c * 0.8
    roar = lp(noise(n), 1800, 2) + 0.5 * bp(noise(n), 400, 1200)
    a, b = int(0.25 * SR), int(1.4 * SR)
    env = np.concatenate([np.linspace(0, 1, a), np.ones(b), np.linspace(1, 0, n - a - b)])
    out += roar * env * 0.6
    return out

def fx_stinger():
    w = fx_whoosh(0.55, 200, 6000)
    out = np.zeros(int(1.3 * SR)); out[: len(w)] += w
    hit = kick(1.5) * 0.9 + lp(noise(int(0.42 * SR)), 300) * exp_decay(int(0.42 * SR), 0.1) * 0.6
    s = int(0.42 * SR); out[s:s + len(hit)] += hit
    b = bell(64, 0.6)[: len(out) - s] * 0.2; out[s:s + len(b)] += b
    return out

def fx_flip():
    n = int(0.18 * SR); t = np.arange(n) / SR
    x = bp(noise(n), 2000, 8000) * exp_decay(n, 0.015) + np.sin(2 * np.pi * 900 * t) * exp_decay(n, 0.02) * 0.5
    out = np.zeros(int(0.3 * SR)); out[: n] += x; out[int(0.07 * SR): int(0.07 * SR) + n] += x * 0.6
    return out * 0.7

def fx_cash():
    out = np.zeros(int(0.9 * SR))
    cl = bp(noise(int(0.05 * SR)), 2000, 6000) * exp_decay(int(0.05 * SR), 0.008)
    out[: len(cl)] += cl * 0.8; out[int(0.06 * SR): int(0.06 * SR) + len(cl)] += cl * 0.6
    for k, m in enumerate([93, 98]):
        x = bell(m, 0.4); s = int((0.12 + k * 0.07) * SR); e = min(len(out), s + len(x)); out[s:e] += x[: e - s] * 0.4
    return out

def fx_ooh():
    """"Uuuuh" da torcida (quase-gol): coro em vogal "u" que desce."""
    n = int(1.6 * SR); out = np.zeros(n); t = np.arange(n) / SR
    for v in range(22):
        f0 = rng.uniform(170, 320) * (1 - 0.18 * t / t[-1])
        g = saw(1, np.cumsum(f0) / SR, rng.random())
        x = bp(g, 250, 450) + 0.4 * bp(g, 600, 900)
        out += x * env_adsr(n, rng.uniform(0.05, 0.2), 0.2, 0.7, 0.6) * 0.06
    return reverb(np.stack([out, out], 1), 1.4, 0.3)[:, 0]

def fx_net():
    n = int(0.5 * SR)
    x = bp(noise(n), 800, 5000) * exp_decay(n, 0.09) * (1 + 0.4 * np.sin(2 * np.pi * 28 * np.arange(n) / SR))
    return x * 0.7

def fx_fanfare():
    s = Song(140, 2)
    for bt, notes, d in [(0, [67, 71, 74], 0.4), (0.5, [67, 71, 74], 0.4), (1, [72, 76, 79], 1.5)]:
        for i, m in enumerate(notes): s.put(brass(m, d * s.beat), 0, bt, pan=(i - 1) * 0.4, gain=0.35)
    s.put(crash(), 0, 1, gain=0.3)
    st = s.render(1.2, 0.2, 0)
    return st[: int(1.8 * SR), 0]

def fx_heartbeat():
    out = np.zeros(int(1.0 * SR))
    for s, g in ((0, 1.0), (0.22, 0.75)):
        n = int(0.18 * SR); t = np.arange(n) / SR
        x = np.sin(2 * np.pi * 50 * t) * exp_decay(n, 0.05)
        out[int(s * SR): int(s * SR) + n] += lp(x, 200) * g
    return out * 1.6

def fx_shutter():
    out = np.zeros(int(0.25 * SR))
    for s in (0, 0.07):
        n = int(0.03 * SR); x = bp(noise(n), 1500, 9000) * exp_decay(n, 0.006)
        out[int(s * SR): int(s * SR) + n] += x
    return out * 0.8

def fx_message():
    out = np.zeros(int(0.6 * SR))
    for k, m in enumerate([86, 91, 95]):
        x = bell(m, 0.12)[: int(0.4 * SR)]; s = int(k * 0.06 * SR); e = min(len(out), s + len(x)); out[s:e] += x[: e - s] * 0.3
    return out

def fx_impact():
    n = int(0.9 * SR)
    x = kick(1.5)
    out = np.zeros(n); out[: len(x)] += x
    out += lp(noise(n), 180) * exp_decay(n, 0.2) * 0.8
    return out

def fx_sparkle():
    out = np.zeros(int(1.0 * SR))
    for k in range(6):
        m = rng.choice([88, 91, 93, 95, 98, 100]); x = bell(int(m), 0.15)[: int(0.6 * SR)]
        s = int(k * 0.05 * SR); e = min(len(out), s + len(x)); out[s:e] += x[: e - s] * 0.16
    return out

SFX = {"click": fx_click, "ok": fx_ok, "bad": fx_bad, "level": fx_level, "coin": fx_coin, "notify": fx_notify,
       "whistle": fx_whistle, "goal": fx_goal, "page": fx_page, "whoosh": fx_whoosh,
       "stinger": fx_stinger, "flip": fx_flip, "cash": fx_cash, "ooh": fx_ooh, "net": fx_net, "fanfare": fx_fanfare,
       "heartbeat": fx_heartbeat, "shutter": fx_shutter, "message": fx_message, "impact": fx_impact, "sparkle": fx_sparkle}

# ------------------------------------------------------------------ saída
def write_ogg(path, st, q=4):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        tmp = f.name
    wavfile.write(tmp, SR, (np.clip(st, -1, 1) * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), path], check=True)
    os.remove(tmp)

def write_wav(path, x, peak=0.85):
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    fade = min(len(x), int(0.004 * SR)); x[-fade:] *= np.linspace(1, 0, fade)
    wavfile.write(path, SR, (x * 32767).astype(np.int16))

if __name__ == "__main__":
    what = sys.argv[1:] or ["musica", "torcida", "efeitos"]
    if "musica" in what:
        for name, fn in [("menu", track_menu), ("carreira", track_carreira), ("partida", track_partida),
                         ("conversa", track_conversa), ("festa", track_festa)]:
            st = fn(); write_ogg(os.path.join(ROOT, "music", name + ".ogg"), st)
            print("música %-9s %5.1fs" % (name, st.shape[0] / SR))
    if "torcida" in what:
        st = crowd_ambient(); write_ogg(os.path.join(ROOT, "ambient", "torcida.ogg"), st, 3)
        print("torcida %5.1fs" % (st.shape[0] / SR))
    if "efeitos" in what:
        for name, fn in SFX.items():
            write_wav(os.path.join(ROOT, "sfx", name + ".wav"), fn(), 0.9 if name in ("click",) else 0.85)
        print("efeitos:", len(SFX))
