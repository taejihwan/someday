#!/usr/bin/env python3
# 사용법: python3 scripts/make-alarm-sounds.py Someday/Sounds
# 알람 기본 소리 4개를 직접 합성한다 (외부 음원 없음). 22.05kHz 모노 16비트 WAV, 30초 미만.
import math, struct, wave, sys, random
RATE = 22050
OUT = sys.argv[1]

def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    gain = 0.85 / peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * gain)) * 32767)) for s in samples))
    print(name, f"{len(samples)/RATE:.1f}s")

def silence(sec): return [0.0] * int(sec * RATE)
def note(freq, sec, partials=((1, 1.0),), decay=3.0, attack=0.005):
    n = int(sec * RATE); out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / attack) * math.exp(-decay * t)
        out.append(env * sum(a * math.sin(2 * math.pi * freq * k * t) for k, a in partials))
    return out
def mix_into(buf, start_sec, part):
    s = int(start_sec * RATE)
    if len(buf) < s + len(part): buf.extend([0.0] * (s + len(part) - len(buf)))
    for i, v in enumerate(part): buf[s + i] += v

C6, E6, G6, C7 = 1046.5, 1318.5, 1568.0, 2093.0
bell = ((1, 1.0), (2.0, 0.35), (2.76, 0.25), (5.4, 0.08))

# 1) 차임: 도-미-솔-도 종소리를 2.4초마다 반복 (약 19초)
buf = []
for r in range(8):
    for j, f in enumerate([C6, E6, G6, C7]):
        mix_into(buf, r * 2.4 + j * 0.22, note(f, 1.6, bell, decay=2.6))
write("alarm-chime", buf)

# 2) 마림바: 부드러운 짧은 선율 (약 17초)
mar = ((1, 1.0), (4.0, 0.12))
melody = [(523.3, 0), (659.3, .25), (784.0, .5), (659.3, .75), (880.0, 1.0), (784.0, 1.5)]
buf = []
for r in range(8):
    for f, t in melody:
        mix_into(buf, r * 2.1 + t, note(f, 0.7, mar, decay=7.0))
write("alarm-marimba", buf)

# 3) 디지털: 삐삐삐삐 (부드럽게 다듬은 네모파) 1초마다 (약 16초)
def beep(freq, sec):
    n = int(sec * RATE); out = []
    for i in range(n):
        t = i / RATE
        env = min(1, t / 0.004) * min(1, (sec - t) / 0.004)
        out.append(env * sum(math.sin(2 * math.pi * freq * k * t) / k for k in (1, 3, 5)))
    return out
buf = []
for r in range(16):
    for b in range(4):
        mix_into(buf, r * 1.0 + b * 0.12, beep(2093.0, 0.07))
write("alarm-digital", buf)

# 4) 새벽: 점점 커지는 부드러운 화음 (약 20초)
buf = []
chords = [(392.0, 493.9, 587.3), (440.0, 554.4, 659.3), (493.9, 587.3, 740.0), (523.3, 659.3, 784.0)]
for r in range(10):
    vol = 0.25 + 0.75 * r / 9
    for k, f in enumerate(chords[r % 4]):
        part = note(f, 2.2, ((1, 1.0), (2, 0.2)), decay=1.4, attack=0.15)
        mix_into(buf, r * 2.0 + k * 0.05, [v * vol for v in part])
write("alarm-sunrise", buf)
