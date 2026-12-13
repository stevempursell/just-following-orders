#!/usr/bin/env python3
"""Synthesizes every sound effect and music loop for the game.
Output: assets/audio/*.ogg (via ffmpeg). Deterministic (fixed seeds).
Run: python3 tools/make_audio.py
"""
import numpy as np, wave, subprocess, os, sys

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(417)

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, d=0.2, s=0.0, r=0.05):
    x = np.zeros(n)
    ai = int(a * SR); di = int(d * SR); ri = int(r * SR)
    ai = max(ai, 1)
    x[:ai] = np.linspace(0, 1, ai)
    e = min(n, ai + di)
    x[ai:e] = np.linspace(1, s, e - ai) if e > ai else 1
    x[e:] = s
    if ri > 0 and n > ri:
        x[-ri:] *= np.linspace(1, 0, ri)
    return x
def expdec(n, k): return np.exp(-np.arange(n) / SR * k)
def note(f): return 440.0 * 2 ** ((f - 69) / 12)
def lp(x, a=0.2):
    y = np.zeros_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc); y[i] = acc
    return y
def lp_fast(x, k=8):
    return np.convolve(x, np.ones(k) / k, mode="same")

def bell(f, d=1.0, k=4.0, partials=((1, 1), (2.76, 0.35), (5.4, 0.12), (2.0, 0.2))):
    tt = t(d); y = np.zeros_like(tt)
    for m, a in partials:
        y += a * np.sin(2 * np.pi * f * m * tt) * expdec(len(tt), k * (1 + m * 0.3))
    return y

def epiano(f, d, vel=0.6):
    tt = t(d)
    y = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2 * f * tt + 0.2) * expdec(len(tt), 6)
         + 0.12 * np.sin(2 * np.pi * 3.01 * f * tt) * expdec(len(tt), 10))
    trem = 1 + 0.08 * np.sin(2 * np.pi * 4.5 * tt)
    return vel * y * trem * expdec(len(tt), 1.6) * env(len(tt), 0.004, d, 1.0, 0.08)

def write(name, y, gain=0.8):
    y = np.asarray(y, dtype=np.float64)
    peak = np.max(np.abs(y)) or 1.0
    y = y / peak * gain
    pcm = (np.clip(y, -1, 1) * 32767).astype(np.int16)
    wav = os.path.join("/tmp", name + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", ogg], check=True)
    os.remove(wav)
    print("wrote", ogg)

def noise(d): return rng.uniform(-1, 1, int(SR * d))

# ---------------------------------------------------------------- SFX
def sfx():
    n = noise(0.03); write("click", lp_fast(n, 3) * expdec(len(n), 180), 0.35)
    n = noise(0.025); write("tap", (n - lp_fast(n, 6)) * expdec(len(n), 250), 0.25)
    y = np.concatenate([bell(note(88), 0.18, 9), np.zeros(0)])
    y2 = bell(note(93), 0.6, 6)
    out = np.zeros(int(SR * 0.75)); out[:len(y)] += y; out[int(SR * 0.11):int(SR * 0.11) + len(y2)] += y2
    write("mail", out, 0.45)
    out = np.zeros(int(SR * 0.9))
    for i, m in enumerate([76, 81, 85]):
        b = bell(note(m), 0.5, 7, ((1, 1), (4, 0.2), (10, 0.05)))
        s = int(SR * 0.09 * i); out[s:s + len(b)] += b
    write("case", out, 0.45)
    # cash register: drawer clunk + bell
    clunk = lp_fast(noise(0.08), 20) * expdec(int(SR * 0.08), 40)
    out = np.zeros(int(SR * 0.9)); out[:len(clunk)] += clunk * 2
    b = bell(note(96), 0.8, 3.5); out[int(SR * 0.06):int(SR * 0.06) + len(b)] += b * 0.8
    write("cash", out, 0.5)
    tt = t(0.32)
    buzz = np.sign(np.sin(2 * np.pi * 110 * tt)) * 0.3 + np.sin(2 * np.pi * 104 * tt)
    write("error", lp_fast(buzz, 6) * env(len(tt), 0.01, 0.25, 0.0, 0.05), 0.35)
    out = np.zeros(int(SR * 1.6))
    for i, m in enumerate([79, 74, 67]):
        b = bell(note(m), 1.0, 3)
        s = int(SR * 0.28 * i); out[s:s + len(b)] += b
    write("alert", out, 0.45)
    n = noise(0.35); write("page", (lp_fast(n, 3) - lp_fast(n, 30)) * env(len(n), 0.05, 0.25, 0, 0.05), 0.25)
    out = np.zeros(int(SR * 0.3))
    for i in range(3):
        c = (noise(0.02) - lp_fast(noise(0.02), 5)) * expdec(int(SR * 0.02), 200)
        s = int(SR * (0.0 + 0.08 * i + 0.01 * i * i)); out[s:s + len(c)] += c
    write("type", out, 0.25)
    write("chime", bell(note(84), 0.9, 4), 0.35)
    tt = t(0.4)
    th = np.sin(2 * np.pi * 70 * tt * (1 - 0.4 * tt)) * expdec(len(tt), 14)
    slap = lp_fast(noise(0.05), 2) * expdec(int(SR * 0.05), 90)
    out = th.copy(); out[:len(slap)] += slap * 0.8
    write("stamp", out, 0.6)
    n = noise(0.5); sweep = lp_fast(n, 12) * env(len(n), 0.2, 0.25, 0, 0.05)
    tick = bell(note(100), 0.2, 20); sweep[int(SR * 0.3):int(SR * 0.3) + len(tick)] += tick * 0.3
    write("news", sweep, 0.3)
    tt = t(0.35); write("thud", np.sin(2 * np.pi * 55 * tt) * expdec(len(tt), 12) + lp_fast(noise(0.35), 30) * expdec(len(tt), 25), 0.55)
    out = np.zeros(int(SR * 2.4))
    for i, m in enumerate([84, 79, 72, 67]):
        b = bell(note(m), 1.4, 2.2)
        s = int(SR * 0.32 * i); out[s:s + len(b)] += b
    write("day_end", out, 0.5)

# ---------------------------------------------------------------- music
def song(name, bpm, chords, bars_per_chord=1, swing=0.0, minor_wobble=0.0, hat=True, bass=True, melody=None, detune=0.0, flutter=0.0, gain=0.6, pad=False):
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * bars_per_chord * len(chords)
    out = np.zeros(int(SR * total) + SR)
    for ci, ch in enumerate(chords):
        start = ci * bar * bars_per_chord
        for b in range(bars_per_chord):
            bs = start + b * bar
            # comping: chord on beat 1 and the "and" of 2
            for hit, vel, dur in [(0, 0.5, beat * 1.8), (1.5 + swing, 0.35, beat * 1.2), (3, 0.3, beat * 0.9)]:
                s = int(SR * (bs + hit * beat))
                for m in ch[1:]:
                    f = note(m) * (1 + detune * rng.uniform(-1, 1))
                    y = epiano(f, dur, vel / len(ch) * 2.2)
                    out[s:s + len(y)] += y
            if pad:
                tt = t(bar)
                p = sum(np.sin(2 * np.pi * note(m) * tt * (1 + 0.002 * k)) for k, m in enumerate(ch[1:]))
                p *= env(len(tt), 0.4, bar, 1.0, 0.4) * 0.05
                s = int(SR * bs); out[s:s + len(p)] += p
            if bass:
                root = ch[0]
                for k, (bt, m) in enumerate([(0, root), (2, root + 7), (3.5, root + 12 if b % 2 else root)]):
                    tt = t(beat * 1.4)
                    y = np.sin(2 * np.pi * note(m) * tt) * expdec(len(tt), 3) * env(len(tt), 0.01, 1, 1, 0.05) * 0.5
                    s = int(SR * (bs + bt * beat)); out[s:s + len(y)] += y
            if hat:
                for k in range(8):
                    off = (k * 0.5 + (swing if k % 2 else 0)) * beat
                    n = noise(0.04); h = (n - lp_fast(n, 4)) * expdec(len(n), 120) * (0.10 if k % 2 else 0.06)
                    s = int(SR * (bs + off)); out[s:s + len(h)] += h
    if melody:
        for (pos, m, dur) in melody:
            if m is None:
                continue
            y = bell(note(m), dur * beat + 0.3, 3, ((1, 1), (2, 0.15), (3, 0.05))) * 0.35
            s = int(SR * pos * beat); out[s:s + len(y)] += y
    # wrap the tail into the start so the loop is seamless
    L = int(SR * total)
    tail = out[L:]
    out = out[:L]; out[:len(tail)] += tail
    if flutter > 0:
        idx = np.arange(L) + flutter * SR * np.sin(2 * np.pi * 0.6 * np.arange(L) / SR) * 0.004
        out = np.interp(np.clip(idx, 0, L - 1), np.arange(L), out)
    write(name, lp_fast(out, 2), gain)

def music():
    # Office: gentle major-7 muzak. (bass root, chord tones...)
    office = [[48, 64, 67, 71, 74], [45, 64, 67, 69, 72], [50, 65, 69, 72, 76], [43, 65, 67, 71, 74]] * 2
    mel = []
    seq = [76, 74, 71, 72, None, 74, 76, 79, 77, 76, 72, 74, None, 71, 72, 74]
    for i, m in enumerate(seq):
        mel.append((i * 2 + (0.5 if i % 3 == 0 else 0), m, 1.5))
    song("music_office", 84, office, swing=0.12, melody=mel, gain=0.5)
    # Tense: same office, minor, slower, ticking.
    tense = [[45, 60, 64, 67, 71], [41, 60, 64, 65, 69], [38, 60, 62, 65, 69], [40, 59, 62, 64, 68]] * 2
    song("music_tense", 72, tense, swing=0.0, hat=True, detune=0.004, pad=True, gain=0.5)
    # Eval: hold music, slightly warped.
    evalc = [[53, 69, 72, 76], [50, 69, 72, 74, 77], [55, 67, 71, 74, 77], [48, 67, 72, 76, 79]] * 2
    mel2 = [(i * 2, m, 1.6) for i, m in enumerate([81, 79, 77, 76, 74, 72, 74, 76, 77, 76, 74, 72, 71, 72, 74, 72])]
    song("music_eval", 96, evalc, swing=0.18, melody=mel2, flutter=1.0, gain=0.45)
    # Title: lobby version.
    title = [[48, 64, 67, 71], [53, 65, 69, 72, 76], [50, 65, 69, 72], [55, 65, 67, 71, 74]] * 2
    mel3 = [(i * 2, m, 1.8) for i, m in enumerate([72, 76, 79, 77, 76, 74, 72, 71, 72, 76, 79, 81, 79, 77, 76, 74])]
    song("music_title", 76, title, swing=0.1, melody=mel3, hat=False, pad=True, gain=0.45)

if __name__ == "__main__":
    sfx()
    if "--sfx-only" not in sys.argv:
        music()
