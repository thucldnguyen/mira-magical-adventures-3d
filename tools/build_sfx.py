import math
import os
import random
import struct
import wave

OUT_DIR = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/audio/sfx"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050

def write_wav(name, samples):
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray()
        for s in samples:
            v = max(-0.98, min(0.98, s))
            buf.extend(struct.pack("<h", int(v * 32767)))
        wf.writeframes(buf)

def env_ad(t, dur, attack=0.01):
    if t < attack:
        return t / max(attack, 1e-5)
    return max(0.0, 1.0 - (t - attack) / max(dur - attack, 1e-5))

# 1. Takeoff whoosh + sparkle
dur = 0.55
samples = []
rng = random.Random(101)
lp = 0.0
for i in range(int(SR * dur)):
    t = i / SR
    f = 240.0 + 520.0 * (t / dur) ** 1.4
    tone = math.sin(2 * math.pi * f * t) * 0.25 + math.sin(2 * math.pi * (f * 1.5) * t) * 0.14
    n = rng.uniform(-1, 1)
    lp = lp * 0.88 + n * 0.12
    e = math.sin(math.pi * t / dur)
    samples.append((tone + lp * 0.35) * e * 0.7)
write_wav("takeoff_whoosh.wav", samples)

# 2. Flight hum (seamless 2s loop)
dur = 2.0
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    s = (math.sin(2 * math.pi * 220 * t) * 0.10 +
         math.sin(2 * math.pi * 330 * t) * 0.07 +
         math.sin(2 * math.pi * 440 * t) * 0.04) * (0.75 + 0.25 * math.sin(2 * math.pi * 1.5 * t))
    samples.append(s)
write_wav("flight_hum.wav", samples)

# 3. Soft landing
dur = 0.28
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    f = 220.0 - 110.0 * (t / dur)
    e = env_ad(t, dur, 0.01) ** 1.6
    chime = math.sin(2 * math.pi * 587.33 * t) * 0.18 * math.exp(-t * 14)
    samples.append((math.sin(2 * math.pi * f * t) * 0.32 + chime) * e)
write_wav("land_soft.wav", samples)

# 4. Hammer charge (300ms rising crystal-electric hum)
dur = 0.32
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    p = t / dur
    f = 320.0 + 780.0 * (p ** 1.5)
    buzz = math.sin(2 * math.pi * f * t) * 0.28 + math.sin(2 * math.pi * (f * 2.01) * t) * 0.14
    spark = math.sin(2 * math.pi * 1400 * t) * 0.08 * math.sin(2 * math.pi * 35 * t)
    e = min(1.0, t / 0.04) * (0.4 + 0.6 * p)
    samples.append((buzz + spark) * e * 0.75)
write_wav("hammer_charge.wav", samples)

# 5. Lightning strike (warm magical zap + soft thunder)
dur = 0.52
samples = []
rng = random.Random(202)
lp = 0.0
for i in range(int(SR * dur)):
    t = i / SR
    zap = math.sin(2 * math.pi * (920.0 * math.exp(-t * 8.0) + 140.0) * t) * 0.35 * math.exp(-t * 6.0)
    crackle = (rng.uniform(-1, 1) * (1.0 if rng.random() > 0.7 else 0.2)) * math.exp(-t * 12.0) * 0.45
    lp = lp * 0.92 + rng.uniform(-1, 1) * 0.08
    thunder = lp * 0.55 * math.exp(-t * 4.5)
    chime = math.sin(2 * math.pi * 880.0 * t) * 0.15 * math.exp(-t * 9.0)
    samples.append((zap + crackle + thunder + chime) * 0.8)
write_wav("lightning_strike.wav", samples)

# 6. Transform sparkle (ascending warm major arpeggio)
dur = 0.95
notes = [523.25, 659.25, 783.99, 1046.50, 1318.51]
samples = [0.0] * int(SR * dur)
for idx, freq in enumerate(notes):
    start = int(idx * 0.09 * SR)
    for i in range(start, len(samples)):
        t = (i - start) / SR
        e = math.exp(-t * 4.5) * min(1.0, t / 0.008)
        samples[i] += (math.sin(2 * math.pi * freq * t) * 0.24 + math.sin(2 * math.pi * freq * 2 * t) * 0.08) * e
write_wav("transform_sparkle.wav", samples)

# 7. Rabbit hop
dur = 0.16
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    f = 280.0 + 340.0 * (t / dur)
    e = math.sin(math.pi * t / dur)
    samples.append(math.sin(2 * math.pi * f * t) * e * 0.35)
write_wav("rabbit_hop.wav", samples)

# 8. Flower bloom
dur = 0.55
samples = [0.0] * int(SR * dur)
for idx, freq in enumerate([587.33, 739.99, 880.0, 1174.66]):
    start = int(idx * 0.06 * SR)
    for i in range(start, len(samples)):
        t = (i - start) / SR
        samples[i] += math.sin(2 * math.pi * freq * t) * math.exp(-t * 7.0) * 0.22
write_wav("flower_bloom.wav", samples)

# 9. Mushroom chime
dur = 0.38
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    f = 392.0 + 40.0 * math.sin(2 * math.pi * 12 * t) * math.exp(-t * 8)
    samples.append(math.sin(2 * math.pi * f * t) * math.exp(-t * 8.0) * 0.45)
write_wav("mushroom_chime.wav", samples)

# 10. Magic stone chime
dur = 0.70
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    s = (math.sin(2 * math.pi * 440 * t) * 0.25 +
         math.sin(2 * math.pi * 659.25 * t) * 0.20 +
         math.sin(2 * math.pi * 987.77 * t) * 0.12) * math.exp(-t * 4.0) * min(1.0, t / 0.01)
    samples.append(s)
write_wav("stone_chime.wav", samples)

# 11. Water splash / ripple
dur = 0.35
samples = []
rng = random.Random(303)
lp = 0.0
for i in range(int(SR * dur)):
    t = i / SR
    lp = lp * 0.85 + rng.uniform(-1, 1) * 0.15
    plop = math.sin(2 * math.pi * (420 + 260 * t / dur) * t) * 0.18 * math.exp(-t * 14)
    samples.append((lp * 0.35 * math.sin(math.pi * t / dur) + plop) * 0.7)
write_wav("water_splash.wav", samples)

# 12. Bird chirp
dur = 0.36
samples = []
for i in range(int(SR * dur)):
    t = i / SR
    e1 = math.sin(math.pi * min(1.0, t / 0.14)) if t < 0.14 else 0.0
    e2 = math.sin(math.pi * min(1.0, (t - 0.18) / 0.14)) if 0.18 <= t < 0.32 else 0.0
    f1 = 1800 + 900 * (t / 0.14)
    f2 = 2100 + 800 * ((t - 0.18) / 0.14)
    samples.append((math.sin(2 * math.pi * f1 * t) * e1 + math.sin(2 * math.pi * f2 * t) * e2) * 0.25)
write_wav("bird_chirp.wav", samples)

# 13. Reunion fanfare
dur = 1.8
chord_seq = [
    (0.0, [523.25, 659.25, 783.99]),
    (0.28, [587.33, 739.99, 880.0]),
    (0.56, [659.25, 783.99, 987.77]),
    (0.84, [783.99, 1046.50, 1318.51, 1567.98]),
]
samples = [0.0] * int(SR * dur)
for start_s, freqs in chord_seq:
    st = int(start_s * SR)
    for f in freqs:
        for i in range(st, len(samples)):
            t = (i - st) / SR
            samples[i] += math.sin(2 * math.pi * f * t) * math.exp(-t * 3.0) * min(1.0, t / 0.015) * 0.16
write_wav("reunion_fanfare.wav", samples)

# 14. Gentle valley breeze ambience (4s seamless loop)
dur = 4.0
samples = []
rng = random.Random(404)
lp = 0.0
for i in range(int(SR * dur)):
    t = i / SR
    lp = lp * 0.97 + rng.uniform(-1, 1) * 0.03
    sway = 0.65 + 0.35 * math.sin(2 * math.pi * t / dur)
    samples.append(lp * sway * 0.25)
write_wav("ambience_valley.wav", samples)

print("ALL SFX GENERATED!")
