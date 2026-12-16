"""Trayway sound generator: every sound in DESIGN_LANGUAGE "Sound style".

Run from the project root:   python tool/make_sfx.py   -> assets/sfx/*.wav

Synthesised from scratch (no samples, no licences). Deterministic (seeded).
SFX: 44.1 kHz mono 16-bit. Music: 22.05 kHz mono 16-bit (keeps each loop
about 1 MB); 104 bpm, 10 bars = 23.08 s, rendered circularly so the loop is
seamless (tails wrap round to the start).
"""
import math
import os
import wave

import numpy as np

SR = 44100
MSR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')
rng = np.random.default_rng(104)


def write(name, x, rate=SR, peak=0.85, edges=True):
    os.makedirs(OUT, exist_ok=True)
    x = np.asarray(x, dtype=np.float64).copy()
    if edges:  # click-free ends (not for loops: their seam is continuous)
        a, b = int(0.002 * rate), int(0.010 * rate)
        x[:a] *= np.linspace(0, 1, a)
        x[-b:] *= np.linspace(1, 0, b)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    # soft knee: no clipping
    x = np.tanh(x * 1.1) / np.tanh(1.1) * peak
    pcm = np.clip(x * 32767, -32767, 32767).astype('<i2')
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())


def t_(dur, rate=SR):
    return np.arange(int(dur * rate)) / rate


def env(n, attack, decay, rate=SR):
    t = np.arange(n) / rate
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    a = a * a * (3 - 2 * a)          # smooth attack
    return a * np.exp(-decay * t)


def fadeout(x, dur, rate=SR):
    n = min(len(x), int(dur * rate))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def lp_fast(x, cutoff, rate=SR):
    """Vectorised-ish low-pass via FFT brick + gentle roll-off."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / rate)
    X *= 1 / (1 + (f / cutoff) ** 4)
    return np.fft.irfft(X, len(x))


def hp_fast(x, cutoff, rate=SR):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / rate)
    X *= 1 / (1 + (cutoff / np.maximum(f, 1e-3)) ** 4)
    return np.fft.irfft(X, len(x))


def bp_noise(dur, lo, hi, rate=SR):
    n = rng.standard_normal(int(dur * rate))
    return lp_fast(hp_fast(n, lo, rate), hi, rate)


def tone(freq, dur, partials=((1, 1.0),), attack=0.005, decay=6.0, rate=SR, glide=None):
    t = t_(dur, rate)
    f = np.full_like(t, freq) if glide is None else freq * (glide ** (t / dur))
    ph = 2 * np.pi * np.cumsum(f) / rate
    x = sum(a * np.sin(ph * m) for m, a in partials)
    return x * env(len(t), attack, decay, rate)


def bell(freq, dur, decay=5.0, attack=0.004, rate=SR):
    return tone(freq, dur, ((1, 1.0), (2.0, 0.28), (3.0, 0.1), (4.16, 0.05)), attack, decay, rate)


def marimba(freq, dur=0.6, rate=SR, vel=1.0):
    t = t_(dur, rate)
    x = (np.sin(2 * np.pi * freq * t) * np.exp(-7 * t)
         + 0.35 * np.sin(2 * np.pi * freq * 3.93 * t) * np.exp(-22 * t)
         + 0.12 * np.sin(2 * np.pi * freq * 9.2 * t) * np.exp(-45 * t))
    return vel * x * env(len(t), 0.003, 0, rate)


def mix(parts, rate=SR):
    n = max(int(o * rate) + len(s) for o, s in parts)
    out = np.zeros(n)
    for o, s in parts:
        k = int(o * rate)
        out[k:k + len(s)] += s
    return out


def note(n):
    """MIDI note -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


# ================================================================= SFX ====
def sfx():
    # tap: paper tick — a tiny filtered noise click with a soft wooden body
    n = bp_noise(0.06, 1500, 5000) * env(int(0.06 * SR), 0.0015, 90)
    body = tone(620, 0.06, ((1, 1), (2.3, 0.3)), 0.001, 70)
    write('tap', mix([(0, n * 0.8), (0, body * 0.5)]), peak=0.6)

    # draw: soft pencil scratch
    d = 0.11
    s = bp_noise(d, 2000, 6000)
    s *= env(len(s), 0.02, 18) * (0.7 + 0.3 * np.sin(2 * np.pi * 38 * t_(d)))
    write('draw', s, peak=0.35)

    # pickup: two-note plate clink
    write('pickup', mix([(0, bell(1568, 0.35, 14)), (0.07, bell(2093, 0.45, 12))]), peak=0.6)

    # deliver: warm counter "ding"
    ding = tone(1046.5, 1.2, ((1, 1), (2.0, 0.35), (2.76, 0.18), (5.4, 0.05)), 0.003, 3.2)
    write('deliver', mix([(0, ding), (0, tone(523.25, 0.6, ((1, 1),), 0.005, 6) * 0.3)]), peak=0.7)

    # streak: rising chime arpeggio (game can pitch-step it with playback rate)
    arp = [note(n) for n in (72, 76, 79, 84)]
    write('streak', mix([(i * 0.055, bell(f, 0.6, 7)) for i, f in enumerate(arp)]), peak=0.65)

    # huff: low soft "hmph" downward blip (filtered, gliding down)
    h = tone(330, 0.32, ((1, 1), (2, 0.4), (3, 0.15)), 0.02, 7, glide=0.55)
    h += bp_noise(0.32, 200, 900) * env(int(0.32 * SR), 0.01, 14) * 0.25
    write('huff', lp_fast(h, 1400), peak=0.6)

    # bus: friendly two-tone horn "beep beep" + air-brake hiss (1.2 s)
    def horn(f, dur):
        x = tone(f, dur, ((1, 1), (2, 0.5), (3, 0.3), (4, 0.15), (5, 0.08)), 0.02, 0.5)
        x += tone(f * 1.26, dur, ((1, 0.7), (2, 0.3), (3, 0.15)), 0.02, 0.5)
        return lp_fast(fadeout(x, 0.04), 2500)
    hiss = bp_noise(0.5, 2500, 7000) * env(int(0.5 * SR), 0.03, 6) * 0.35
    bus = mix([(0, horn(392, 0.18)), (0.26, horn(392, 0.24)), (0.68, hiss)])
    bus = np.concatenate([bus, np.zeros(max(0, int(1.2 * SR) - len(bus)))])[:int(1.2 * SR)]
    write('bus', fadeout(bus, 0.1), peak=0.65)

    # cup: quick whoosh (noise swept up) + a little sparkle
    d = 0.3
    w = rng.standard_normal(int(d * SR))
    X = np.fft.rfft(w)
    f = np.fft.rfftfreq(len(w), 1 / SR)
    X *= np.exp(-((f - 1800) / 1400) ** 2)
    w = np.fft.irfft(X, len(w)) * np.sin(np.pi * np.linspace(0, 1, len(w))) ** 2
    write('cup', mix([(0, w), (0.16, bell(2637, 0.25, 16) * 0.15)]), peak=0.55)

    # cat: short "mrrp" chirp — trilled voice with a rising formant
    d = 0.32
    t = t_(d)
    f0 = 520 * (1 + 0.35 * np.sin(np.pi * t / d)) * (1 + 0.04 * np.sign(np.sin(2 * np.pi * 32 * t)))
    ph = 2 * np.pi * np.cumsum(f0) / SR
    v = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    v *= env(len(t), 0.025, 0) * np.sin(np.pi * t / d) ** 0.6 * (0.75 + 0.25 * np.sin(2 * np.pi * 32 * t))
    write('cat', lp_fast(v, 2600), peak=0.55)

    # stamp: rubber stamp thunk — low body + short papery slap
    th = tone(110, 0.25, ((1, 1), (1.5, 0.4), (2.2, 0.2)), 0.002, 22, glide=0.7)
    slap = bp_noise(0.05, 400, 2500) * env(int(0.05 * SR), 0.001, 70)
    write('stamp', mix([(0, th), (0, slap * 0.7)]), peak=0.75)

    # win: bright 4-note jingle (marimba + bell sparkle)
    notes = [(0, 72), (0.12, 76), (0.24, 79), (0.38, 84)]
    parts = [(o, marimba(note(n), 0.9) * 0.9) for o, n in notes]
    parts += [(0.38, bell(note(96), 1.2, 3.5) * 0.25), (0.38, marimba(note(60), 1.0) * 0.5)]
    write('win', fadeout(mix(parts), 0.2), peak=0.75)

    # lose: gentle 3-note fall
    notes = [(0, 67), (0.18, 64), (0.38, 60)]
    parts = [(o, marimba(note(n), 0.9) * 0.9) for o, n in notes]
    write('lose', lp_fast(fadeout(mix(parts), 0.2), 3000), peak=0.6)

    # unlock: paper flip + chime
    flip = mix([(i * 0.035, bp_noise(0.04, 1200, 5000) * env(int(0.04 * SR), 0.002, 60)) for i in range(3)])
    write('unlock', mix([(0, flip * 0.7), (0.12, bell(note(79), 0.8, 5)), (0.2, bell(note(86), 1.0, 4) * 0.7)]), peak=0.65)

    # buy: till drawer — rollers rumble, a bell, a soft thud
    roll = bp_noise(0.22, 300, 1600) * env(int(0.22 * SR), 0.01, 9) * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 45 * t_(0.22))))
    thud = tone(140, 0.15, ((1, 1), (2.1, 0.3)), 0.002, 25)
    write('buy', mix([(0, bell(note(88), 0.7, 6) * 0.8), (0.05, roll * 0.6), (0.26, thud)]), peak=0.65)


# =============================================================== music ====
BPM = 104
BEAT = 60.0 / BPM
BARS = 10
LOOP = BARS * 4 * BEAT                 # 23.08 s
N = int(round(LOOP * MSR))
SWING = 0.62                           # shuffle: off-beat 8th at 62 % of the beat

# chords per bar (root MIDI, chord tones as semitone offsets)
PROG = [(48, (0, 4, 7, 11)), (45, (0, 3, 7, 10)), (50, (0, 3, 7, 10)), (43, (0, 4, 7, 10)),
        (48, (0, 4, 7, 9)), (45, (0, 4, 7, 10)), (50, (0, 3, 7, 10)), (43, (0, 4, 7, 10)),
        (41, (0, 4, 7, 11)), (43, (0, 4, 7, 10))]


def place(buf, start_s, x):
    """Circular add: tails wrap to the loop start, so the loop is seamless."""
    k = int(round(start_s * MSR)) % N
    n = len(x)
    end = k + n
    if end <= N:
        buf[k:end] += x
    else:
        first = N - k
        buf[k:] += x[:first]
        rest = x[first:]
        while len(rest):
            m = min(N, len(rest))
            buf[:m] += rest[:m]
            rest = rest[m:]


def eighth(bar, beat, off=False):
    return (bar * 4 + beat + (SWING if off else 0)) * BEAT


def brush(dur, lo, hi, attack, decay):
    x = rng.standard_normal(int(dur * MSR))
    x = lp_fast(hp_fast(x, lo, MSR), hi, MSR)
    return x * env(len(x), attack, decay, MSR)


def kick():
    return tone(62, 0.3, ((1, 1), (2, 0.15)), 0.004, 14, rate=MSR, glide=0.6)


def pluck_bass(freq, dur=0.5):
    """Karplus-Strong plucked upright-ish bass."""
    n = int(dur * MSR)
    p = int(MSR / freq)
    buf = lp_fast(rng.standard_normal(p), freq * 6, MSR)
    out = np.zeros(n)
    for i in range(n):
        v = buf[i % p]
        out[i] = v
        buf[i % p] = 0.5 * (v + buf[(i + 1) % p]) * 0.996
    out = lp_fast(out, 900, MSR) + 0.6 * np.sin(2 * np.pi * freq * t_(dur, MSR)) * np.exp(-5 * t_(dur, MSR))
    return out * env(n, 0.006, 2.5, MSR)


def music():
    rhythm = np.zeros(N)
    bass = np.zeros(N)
    mel = np.zeros(N)
    rush = np.zeros(N)
    # brushed shuffle
    for bar in range(BARS):
        for b in range(4):
            if b in (0, 2):
                place(rhythm, eighth(bar, b), kick() * 0.55)
            if b in (1, 3):
                place(rhythm, eighth(bar, b), brush(0.32, 1200, 5000, 0.03, 9) * 0.45)   # snare sweep
            place(rhythm, eighth(bar, b), brush(0.12, 3000, 7500, 0.004, 30) * 0.22)      # ride swish
            place(rhythm, eighth(bar, b, True), brush(0.09, 3000, 7500, 0.004, 40) * 0.14)
    # plucked bass: root on 1, fifth on 3, swung pickup into the next bar
    for bar, (root, tones) in enumerate(PROG):
        nxt = PROG[(bar + 1) % BARS][0]
        place(bass, eighth(bar, 0), pluck_bass(note(root - 12 + 12), 0.55))
        place(bass, eighth(bar, 2), pluck_bass(note(root + 7 - 12 + 12), 0.55) * 0.85)
        approach = nxt + (1 if nxt < root else -1) + 12 - 12
        place(bass, eighth(bar, 3, True), pluck_bass(note(approach), 0.3) * 0.6)
    # light marimba melody: composed motif over the chord tones, café-bright
    motif = [  # (beat, offset-8th?, chord-tone index or scale step, octave)
        (0, False, 2, 1), (0, True, 3, 1), (1, False, 0, 2), (2, False, 3, 1), (3, True, 2, 1)]
    answer = [(0, False, 1, 2), (1, False, 0, 2), (1, True, 3, 1), (2, True, 2, 1), (3, False, 1, 1)]
    for bar, (root, tones) in enumerate(PROG):
        pat = motif if bar % 2 == 0 else answer
        for beat, off, idx, octv in pat:
            n = root + tones[idx % len(tones)] + 12 * octv
            while n > 84:
                n -= 12
            v = 0.8 if not off else 0.6
            place(mel, eighth(bar, beat, off), marimba(note(n), 0.8, MSR, v))
        # soft chord pad of marimba rolls on beat 1 (quiet)
        for i, iv in enumerate(tones[:3]):
            place(mel, eighth(bar, 0) + 0.018 * i, marimba(note(root + 12 + iv), 0.9, MSR, 0.25))
    # rush layer: bright glockenspiel 16ths arpeggio + shaker
    for bar, (root, tones) in enumerate(PROG):
        for s in range(16):
            beat, sub = divmod(s, 4)
            t0 = (bar * 4 + beat + sub * 0.25) * BEAT
            n = root + 36 + tones[(s * 3 // 2) % len(tones)]
            while n > 96:
                n -= 12
            if s % 2 == 0:
                place(rush, t0, bell(note(n), 0.35, 12, rate=MSR) * (0.32 if s % 4 == 0 else 0.22))
            place(rush, t0, brush(0.05, 4000, 9000, 0.003, 70) * (0.12 if s % 2 else 0.07))
    base = rhythm * 0.9 + bass * 0.9 + mel * 0.75
    base = lp_fast(base, 6500, MSR)
    rush = lp_fast(rush, 8000, MSR)
    write('music_loop', base, MSR, peak=0.7, edges=False)
    # same peak scale for the base part so the crossfade is level
    m = np.max(np.abs(base))
    write('music_rush', base / m * 0.7 + rush / m * 0.7 * 0.9, MSR, peak=0.8, edges=False)


if __name__ == '__main__':
    sfx()
    music()
    keep = os.path.join(OUT, '.keep')
    if os.path.exists(keep):
        os.remove(keep)
    for f in sorted(os.listdir(OUT)):
        print(f'{f:18s} {os.path.getsize(os.path.join(OUT, f)) / 1024:8.1f} KB')
