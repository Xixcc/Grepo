"""Generates the placeholder music and sound effects for the game (no external assets).

Run:  python tools/gen_audio.py
Writes WAV files into assets/audio/. All sounds are synthesized here, so they are
free to use. They will be replaced by composed music / CC0 packs later.
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
random.seed(7)


def note(n):  # MIDI note -> Hz
    return 440.0 * 2 ** ((n - 69) / 12)


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    peak = max(1e-6, max(abs(s) for s in samples))
    scale = 0.85 / peak
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples))
    print("wrote", name, len(samples) / SR, "s")


def env_adsr(i, n, a, r):
    t = i / SR
    total = n / SR
    if t < a:
        return t / a
    if t > total - r:
        return max(0.0, (total - t) / r)
    return 1.0


def add_tone(buf, start, dur, freq, amp, kind="sine", a=0.01, r=0.1, decay=0.0):
    s0 = int(start * SR)
    n = int(dur * SR)
    for i in range(n):
        if s0 + i >= len(buf):
            break
        t = i / SR
        ph = 2 * math.pi * freq * t
        if kind == "sine":
            v = math.sin(ph)
        elif kind == "soft":  # warm: sine + a little 2nd/3rd harmonic
            v = math.sin(ph) + 0.3 * math.sin(2 * ph) + 0.12 * math.sin(3 * ph)
        elif kind == "pluck":
            v = (math.sin(ph) + 0.5 * math.sin(2 * ph) + 0.25 * math.sin(3 * ph)) * math.exp(-t * 5)
        else:
            v = math.sin(ph)
        e = env_adsr(i, n, a, r)
        if decay:
            e *= math.exp(-t * decay)
        buf[s0 + i] += v * amp * e


def lowpass(buf, alpha):
    out = []
    y = 0.0
    for x in buf:
        y += alpha * (x - y)
        out.append(y)
    return out


def ambient():
    """Slow, calm in-game background music: 4 chords, 12 s each, soft pads + sparse bells."""
    bar = 12.0
    chords = [[57, 60, 64, 67], [53, 57, 60, 64], [48, 52, 55, 62], [55, 59, 62, 66]]  # Am7 Fmaj7 Cadd9 G(maj)
    length = bar * len(chords)
    buf = [0.0] * int(length * SR)
    for ci, ch in enumerate(chords):
        start = ci * bar
        for n in ch:
            add_tone(buf, start, bar + 1.5, note(n), 0.10, "soft", a=3.0, r=3.5)
        add_tone(buf, start, bar, note(ch[0] - 12), 0.12, "sine", a=2.0, r=3.0)
        # sparse pentatonic bell melody
        for k in range(3):
            t = start + 1.5 + k * 3.7 + random.uniform(-0.3, 0.3)
            n = random.choice(ch) + 12
            add_tone(buf, t, 3.0, note(n), 0.05, "sine", a=0.005, r=2.5, decay=1.2)
    # wrap the tail into the beginning so the loop is seamless
    tail = int(1.5 * SR)
    for i in range(tail):
        if len(buf) - tail + i < len(buf):
            pass
    return lowpass(buf, 0.35)


def lobby():
    """Livelier menu / lobby music, 108 bpm, plucky chords and a bouncy bass."""
    bpm = 108
    beat = 60 / bpm
    prog = [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]]  # C Am F G
    bars = 8
    length = bars * 4 * beat
    buf = [0.0] * int(length * SR)
    melody = [72, 74, 76, 79, 76, 74, 72, 69, 72, 74, 76, 74, 72, 71, 72, None]
    for b in range(bars):
        ch = prog[b % 4]
        t0 = b * 4 * beat
        for k in range(4):
            for n in ch:
                add_tone(buf, t0 + k * beat, beat * 0.9, note(n), 0.07, "pluck", a=0.005, r=0.15)
            bass = ch[0] - 24 if k % 2 == 0 else ch[0] - 12
            add_tone(buf, t0 + k * beat, beat * 0.8, note(bass), 0.16, "soft", a=0.01, r=0.12)
        for k in range(8):
            m = melody[(b * 8 + k) % len(melody)]
            if m is not None and (b >= 2):
                add_tone(buf, t0 + k * beat / 2, beat / 2 * 0.95, note(m), 0.06, "sine", a=0.01, r=0.08)
        # light shaker
        for k in range(8):
            s0 = int((t0 + k * beat / 2) * SR)
            for i in range(int(0.05 * SR)):
                if s0 + i < len(buf):
                    buf[s0 + i] += random.uniform(-1, 1) * 0.03 * math.exp(-i / SR * 60)
    return lowpass(buf, 0.6)


def chop():
    n = int(0.35 * SR)
    buf = []
    for i in range(n):
        t = i / SR
        thud = math.sin(2 * math.pi * (160 - 200 * t) * t) * math.exp(-t * 18)
        crack = random.uniform(-1, 1) * math.exp(-t * 45)
        buf.append(thud * 0.9 + crack * 0.5)
    return lowpass(buf, 0.5)


def fell():
    n = int(1.8 * SR)
    buf = [0.0] * n
    # creak: slowly gliding saw-ish tone
    for i in range(int(0.9 * SR)):
        t = i / SR
        f = 90 + 40 * math.sin(t * 7)
        buf[i] += (math.sin(2 * math.pi * f * t) + 0.5 * math.sin(4 * math.pi * f * t)) * 0.25 * min(1, t * 4)
    # crash
    s0 = int(0.95 * SR)
    for i in range(n - s0):
        t = i / SR
        buf[s0 + i] += (math.sin(2 * math.pi * 55 * t) * 1.0 + random.uniform(-1, 1) * 0.6) * math.exp(-t * 4)
    return lowpass(buf, 0.3)


def coin():
    n = int(0.5 * SR)
    buf = [0.0] * n
    add_tone(buf, 0.0, 0.25, note(84), 0.5, "sine", a=0.002, r=0.1, decay=6)
    add_tone(buf, 0.08, 0.4, note(91), 0.5, "sine", a=0.002, r=0.2, decay=6)
    return buf


def breath():
    n = int(2.4 * SR)
    buf = []
    for i in range(n):
        t = i / SR
        e = math.sin(math.pi * (t % 1.2) / 1.2) ** 2
        buf.append(random.uniform(-1, 1) * e * (0.6 if t < 1.2 else 0.4))
    return lowpass(lowpass(buf, 0.08), 0.15)


def pop():
    n = int(0.2 * SR)
    buf = [0.0] * n
    add_tone(buf, 0.0, 0.2, 520, 0.5, "sine", a=0.002, r=0.1, decay=20)
    return buf


if __name__ == "__main__":
    write("music_ambient.wav", ambient())
    write("music_lobby.wav", lobby())
    write("sfx_chop.wav", chop())
    write("sfx_fell.wav", fell())
    write("sfx_coin.wav", coin())
    write("sfx_breath.wav", breath())
    write("sfx_pop.wav", pop())
