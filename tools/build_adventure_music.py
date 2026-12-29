import math
import os
import struct
import wave

OUT_WAV = "/tmp/valley_adventure.wav"
SR = 22050
BPM = 128.0
BEAT = 60.0 / BPM
BARS = 16
DUR = BARS * 4 * BEAT # ~30.0 seconds seamless joyful adventure loop!

# MIDI note -> Hz
def hz(midi):
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))

# Bright major pentatonic / Lydian fairytale adventure melody (C major -> F -> G -> Am -> F -> G -> C!)
# Each entry: (beat_start, beat_len, midi_note)
MELODY = [
    # Bar 1-2 (C major)
    (0.0, 0.5, 72), (0.5, 0.5, 76), (1.0, 0.5, 79), (1.5, 0.5, 84),
    (2.0, 0.75, 81), (2.75, 0.25, 79), (3.0, 1.0, 76),
    (4.0, 0.5, 74), (4.5, 0.5, 76), (5.0, 0.5, 79), (5.5, 0.5, 76),
    (6.0, 1.5, 72), (7.5, 0.5, 74),
    # Bar 3-4 (F -> G)
    (8.0, 0.5, 77), (8.5, 0.5, 81), (9.0, 0.5, 84), (9.5, 0.5, 81),
    (10.0, 0.75, 79), (10.75, 0.25, 77), (11.0, 1.0, 76),
    (12.0, 0.5, 74), (12.5, 0.5, 79), (13.0, 0.5, 83), (13.5, 0.5, 86),
    (14.0, 1.5, 84), (15.5, 0.5, 79),
    # Bar 5-6 (Am -> Em -> F -> C)
    (16.0, 0.5, 81), (16.5, 0.5, 84), (17.0, 0.5, 88), (17.5, 0.5, 84),
    (18.0, 0.75, 83), (18.75, 0.25, 81), (19.0, 1.0, 79),
    (20.0, 0.5, 77), (20.5, 0.5, 79), (21.0, 0.5, 81), (21.5, 0.5, 84),
    (22.0, 1.5, 79), (23.5, 0.5, 76),
    # Bar 7-8 (Dm7 -> G7 -> C joyful cadence)
    (24.0, 0.5, 74), (24.5, 0.5, 77), (25.0, 0.5, 81), (25.5, 0.5, 79),
    (26.0, 0.5, 76), (26.5, 0.5, 74), (27.0, 1.0, 72),
    (28.0, 0.5, 74), (28.5, 0.5, 76), (29.0, 0.5, 79), (29.5, 0.5, 83),
    (30.0, 1.75, 84),
    # Bar 9-12 (B-section: soaring superhero flight theme!)
    (32.0, 0.75, 84), (32.75, 0.25, 86), (33.0, 0.5, 88), (33.5, 0.5, 84),
    (34.0, 0.75, 81), (34.75, 0.25, 84), (35.0, 1.0, 79),
    (36.0, 0.5, 77), (36.5, 0.5, 79), (37.0, 0.5, 81), (37.5, 0.5, 84),
    (38.0, 0.75, 86), (38.75, 0.25, 84), (39.0, 1.0, 83),
    (40.0, 0.75, 88), (40.75, 0.25, 86), (41.0, 0.5, 84), (41.5, 0.5, 81),
    (42.0, 0.5, 79), (42.5, 0.5, 81), (43.0, 1.0, 84),
    (44.0, 0.5, 81), (44.5, 0.5, 83), (45.0, 0.5, 84), (45.5, 0.5, 86),
    (46.0, 1.75, 88),
    # Bar 13-16 (Playful bounce back to C!)
    (48.0, 0.5, 84), (48.5, 0.5, 81), (49.0, 0.5, 79), (49.5, 0.5, 76),
    (50.0, 0.5, 77), (50.5, 0.5, 79), (51.0, 1.0, 81),
    (52.0, 0.5, 79), (52.5, 0.5, 76), (53.0, 0.5, 74), (53.5, 0.5, 72),
    (54.0, 0.5, 74), (54.5, 0.5, 76), (55.0, 1.0, 79),
    (56.0, 0.5, 77), (56.5, 0.5, 81), (57.0, 0.5, 84), (57.5, 0.5, 81),
    (58.0, 0.5, 79), (58.5, 0.5, 83), (59.0, 1.0, 86),
    (60.0, 0.5, 84), (60.5, 0.5, 79), (61.0, 0.5, 76), (61.5, 0.5, 79),
    (62.0, 1.8, 84),
]

# Chord progression per bar (16 bars): (bass_midi, [chord_midis])
CHORDS = [
    (48, [60, 64, 67]), (48, [60, 64, 67]), (53, [65, 69, 72]), (55, [67, 71, 74]),
    (57, [60, 64, 69]), (53, [65, 69, 72]), (50, [62, 65, 69]), (55, [67, 71, 74]),
    (48, [60, 64, 67]), (53, [65, 69, 72]), (57, [60, 64, 69]), (55, [67, 71, 74]),
    (53, [65, 69, 72]), (48, [60, 64, 67]), (53, [65, 69, 72]), (55, [67, 71, 74]),
]

n_samples = int(SR * DUR)
buf = [0.0] * n_samples

def add_note(start_b, dur_b, freq, amp, timbre="marimba"):
    st = int(start_b * BEAT * SR)
    ln = int(dur_b * BEAT * SR)
    for i in range(ln):
        idx = st + i
        if idx >= n_samples:
            break
        t = i / SR
        rel = i / max(1, ln)
        if timbre == "marimba":
            env = min(1.0, t / 0.008) * math.exp(-t * 5.2)
            s = math.sin(2 * math.pi * freq * t) + 0.30 * math.sin(2 * math.pi * freq * 2.0 * t) * math.exp(-t * 10) + 0.12 * math.sin(2 * math.pi * freq * 4.0 * t) * math.exp(-t * 18)
        elif timbre == "flute":
            env = min(1.0, t / 0.035) * (1.0 - max(0.0, (rel - 0.78) / 0.22))
            vib = 1.0 + 0.004 * math.sin(2 * math.pi * 5.5 * t)
            s = math.sin(2 * math.pi * freq * vib * t) + 0.22 * math.sin(2 * math.pi * freq * 2.0 * t)
        elif timbre == "bass":
            env = min(1.0, t / 0.01) * math.exp(-t * 6.5)
            s = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(2 * math.pi * freq * 2.0 * t) * math.exp(-t * 9)
        elif timbre == "pad":
            env = math.sin(math.pi * rel) ** 0.7
            s = math.sin(2 * math.pi * freq * t) * 0.7 + math.sin(2 * math.pi * freq * 1.003 * t) * 0.3
        elif timbre == "glock":
            env = min(1.0, t / 0.004) * math.exp(-t * 7.5)
            s = math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(2 * math.pi * freq * 2.75 * t) * math.exp(-t * 14)
        else:
            env = math.exp(-t * 10)
            s = math.sin(2 * math.pi * freq * t)
        buf[idx] += s * env * amp

# 1. Lead melody: bright marimba + airy flute doubling!
for b_st, b_len, m in MELODY:
    f = hz(m)
    add_note(b_st, b_len, f, 0.24, "marimba")
    add_note(b_st, b_len, f, 0.14, "flute")
    if b_len >= 0.75:
        add_note(b_st, b_len, f * 2.0, 0.08, "glock")

# 2. Bouncy pizzicato bass + cheerful off-beat harp/marimba chords + warm string pad!
for bar in range(BARS):
    bass_m, triad = CHORDS[bar]
    b0 = bar * 4.0
    # Warm pad
    for cm in triad:
        add_note(b0, 4.0, hz(cm), 0.065, "pad")
    # Bouncy 4-beat bass (root - fifth - root - fifth)
    add_note(b0 + 0.0, 0.6, hz(bass_m), 0.24, "bass")
    add_note(b0 + 1.0, 0.5, hz(bass_m + 7), 0.18, "bass")
    add_note(b0 + 2.0, 0.6, hz(bass_m), 0.22, "bass")
    add_note(b0 + 3.0, 0.5, hz(bass_m + 7), 0.18, "bass")
    # Cheerful off-beat chord plucks (& of 1, 2, 3, 4)
    for beat_off in [0.5, 1.5, 2.5, 3.5]:
        for cm in triad:
            add_note(b0 + beat_off, 0.35, hz(cm), 0.075, "marimba")

# Normalize cleanly to -1.5 dBFS peak (~ -11 dB RMS, lively and crystal clear!)
peak = max(abs(x) for x in buf) or 1.0
scale = 0.84 / peak
with wave.open(OUT_WAV, "w") as wf:
    wf.setnchannels(1)
    wf.setsampwidth(2)
    wf.setframerate(SR)
    out = bytearray()
    for x in buf:
        out.extend(struct.pack("<h", int(max(-0.98, min(0.98, x * scale)) * 32767)))
    wf.writeframes(out)
print("GENERATED UPBEAT VALLEY ADVENTURE SOUNDTRACK:", OUT_WAV)
