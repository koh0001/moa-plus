#!/usr/bin/env python3
"""모아+ 커스텀 키 클릭음 5종을 합성한다 (녹음 샘플 없음, 표준 라이브러리만).

    python3 scripts/make_click_sounds.py            # MoaPlusKeyboard/Resources/click_*.caf 를 다시 만든다
    python3 scripts/make_click_sounds.py --preview out.wav   # 5종을 차례로 이어 붙인 확인용 파일도 만든다 (afplay out.wav)

각 소리는 '잡음 터짐(필터) + 감쇠 사인(공진)' 을 시간차로 겹친 것이다. 시드가 고정이라 다시 돌려도 같은
파일이 나온다. 이름(raw value)은 `CustomClickSound` 와 맞춘다. 길이는 0.15초 미만이어야 한다
(`ClickSoundSettingsTests`). 플레이어 음량은 1.0 위로 못 올리므로 크기는 파일이 정한다.
그래서 부드러운 포화(tanh)로 피크를 눌러 다섯 소리의 앞 30ms RMS 를 같은 높은 값으로 끌어올리고 피크는 -1 dBFS 로 맞춘다.
CAF 변환에 macOS 의 afconvert 를 쓴다.
"""
import math
import os
import random
import struct
import subprocess
import sys
import tempfile
import wave

SR = 44100
PEAK_DBFS = -1.0
# 다섯 소리를 이 앞 30ms RMS 로 맞춘다 — 피크만 맞추면 소리끼리 7dB 까지 벌어지고 작게 들린다(실기기 "너무 작음").
TARGET_RMS_DBFS = -8.0
MAX_DRIVE = 12.0                                  # 포화 세기 상한 — 넘기면 '지직' 거린다
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "MoaPlusKeyboard", "Resources")


# --- 필터 (RBJ biquad) -------------------------------------------------------

def biquad(x, kind, f0, q=0.707):
    w0 = 2 * math.pi * f0 / SR
    cw, alpha = math.cos(w0), math.sin(w0) / (2 * q)
    if kind == "lp":
        b = ((1 - cw) / 2, 1 - cw, (1 - cw) / 2)
    elif kind == "hp":
        b = ((1 + cw) / 2, -(1 + cw), (1 + cw) / 2)
    else:  # "bp" — 중심 이득 0 dB
        b = (alpha, 0.0, -alpha)
    a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    b0, b1, b2 = (v / a0 for v in b)
    a1, a2 = a1 / a0, a2 / a0
    y, x1, x2, y1, y2 = [], 0.0, 0.0, 0.0, 0.0
    for s in x:
        out = b0 * s + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, s, y1, out
        y.append(out)
    return y


# --- 재료 --------------------------------------------------------------------

def envelope(i, start, attack, tau):
    """start 부터 attack 동안 올라갔다가 tau 로 지수 감쇠."""
    t = i / SR - start
    if t < 0:
        return 0.0
    if attack > 0 and t < attack:
        return 0.5 - 0.5 * math.cos(math.pi * t / attack)
    return math.exp(-(t - attack) / tau)


def mode(n, f, tau, amp, start=0.0, attack=0.0002):
    """감쇠 사인 — 플라스틱·스프링·금속 공진."""
    return [amp * envelope(i, start, attack, tau) * math.sin(2 * math.pi * f * (i / SR - start))
            for i in range(n)]


def burst(n, rng, kind, f, tau, amp, start=0.0, attack=0.0001, q=1.0):
    """필터 거친 잡음 터짐 — 부딪히는 소리."""
    noise = [rng.uniform(-1, 1) for _ in range(n)]
    shaped = biquad(noise, kind, f, q)
    return [amp * envelope(i, start, attack, tau) * s for i, s in enumerate(shaped)]


def mix(*layers):
    return [sum(v) for v in zip(*layers)]


# --- 소리 5종 ----------------------------------------------------------------
# 키를 누르는 순간 한 번 재생된다 — 누름(클릭)과 바닥 닿음(bottom-out)을 한 파일에 담는다.

def clicky(rng):        # 청축: 또렷한 '찰칵' 다음 바닥 닿는 '탁', 스프링 울림 약간
    n = int(SR * 0.065)
    return mix(
        burst(n, rng, "bp", 4500, 0.0007, 1.0, q=1.2),
        mode(n, 3800, 0.0018, 0.5),
        mode(n, 6200, 0.0010, 0.25),
        burst(n, rng, "bp", 1600, 0.0020, 0.55, start=0.009, q=0.9),
        mode(n, 240, 0.0090, 0.45, start=0.009),
        mode(n, 750, 0.0040, 0.25, start=0.009),
        mode(n, 5100, 0.0200, 0.04, start=0.009),
    )


def linear(rng):        # 적축: 클릭 없이 바닥 닿는 부드러운 '탁'
    n = int(SR * 0.060)
    return mix(
        burst(n, rng, "bp", 1300, 0.0025, 0.8, q=0.8),
        burst(n, rng, "hp", 3000, 0.0006, 0.25),
        mode(n, 210, 0.0110, 0.6),
        mode(n, 850, 0.0050, 0.3),
        mode(n, 1900, 0.0030, 0.15),
    )


def capacitive(rng):    # 무접점: 둥글고 묵직한 '도각' — 고음이 적고 시작이 부드럽다
    n = int(SR * 0.080)
    return mix(
        burst(n, rng, "lp", 900, 0.0040, 0.7, attack=0.0015, q=0.7),
        burst(n, rng, "bp", 2200, 0.0008, 0.12),
        mode(n, 150, 0.0160, 0.8, attack=0.0020),
        mode(n, 420, 0.0080, 0.35, attack=0.0010),
        mode(n, 1100, 0.0040, 0.15, start=0.003),
    )


def laptop(rng):        # 노트북(시저 키): 짧고 가벼운 '톡'
    n = int(SR * 0.035)
    return mix(
        burst(n, rng, "bp", 2600, 0.0010, 0.9),
        mode(n, 1150, 0.0025, 0.35),
        mode(n, 3300, 0.0015, 0.2),
        mode(n, 320, 0.0040, 0.15),
    )


def typewriter(rng):    # 타자기: 금속이 때리는 '탁' + 잔향, 이어서 고무 롤러 둔탁음
    n = int(SR * 0.120)
    return mix(
        burst(n, rng, "hp", 800, 0.0012, 1.0),
        mode(n, 2150, 0.025, 0.22),
        mode(n, 3470, 0.018, 0.16),
        mode(n, 5730, 0.012, 0.10),
        mode(n, 1280, 0.030, 0.12),
        mode(n, 125, 0.014, 0.5, start=0.004),
        burst(n, rng, "lp", 600, 0.005, 0.35, start=0.004),
    )


SOUNDS = {"clicky": clicky, "linear": linear, "capacitive": capacitive,
          "laptop": laptop, "typewriter": typewriter}


# --- 마무리·저장 ---------------------------------------------------------------

def finish(x):
    x = biquad(x, "hp", 30)                       # 직류·초저역 제거
    peak = max(abs(v) for v in x)
    x = [v / peak for v in x]
    lo, hi = 1.0, MAX_DRIVE                       # 포화가 셀수록 RMS 가 커진다 — 목표에 닿는 가장 약한 세기를 찾는다
    for _ in range(30):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if rms_dbfs(saturate(x, mid)) < TARGET_RMS_DBFS else (lo, mid)
    return saturate(x, hi)


def saturate(x, drive):
    y = [math.tanh(drive * v) for v in x]
    fade = int(SR * 0.003)                        # 끝 3ms 페이드 — 잘림 팝 방지
    for k in range(fade):
        y[len(y) - fade + k] *= 1 - (k + 1) / fade
    peak = max(abs(v) for v in y)
    return [v / peak * 10 ** (PEAK_DBFS / 20) for v in y]


def rms_dbfs(x, seconds=0.03):
    n = int(SR * seconds)
    return 20 * math.log10(math.sqrt(sum(v * v for v in x[:n]) / n))


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(round(v * 32767))) for v in x))


def main():
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    rendered = {}
    with tempfile.TemporaryDirectory() as tmp:
        for i, (name, fn) in enumerate(SOUNDS.items()):
            x = finish(fn(random.Random(1104 + i)))
            rendered[name] = x
            wav = os.path.join(tmp, name + ".wav")
            write_wav(wav, x)
            caf = os.path.join(OUT_DIR, "click_%s.caf" % name)
            subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16", wav, caf], check=True)
            print("%-11s %5.0f ms  peak %5.1f dBFS  RMS(30ms) %5.1f dBFS  -> %s"
                  % (name, len(x) / SR * 1000, 20 * math.log10(max(abs(v) for v in x)),
                     rms_dbfs(x), os.path.relpath(caf, ROOT)))
    if preview:
        gap = [0.0] * int(SR * 0.18)
        seq = []
        for x in rendered.values():               # 소리마다 네 번, 사이에 쉼
            for _ in range(4):
                seq += x + gap
            seq += [0.0] * int(SR * 0.5)
        write_wav(preview, seq)
        print("preview ->", preview)


if __name__ == "__main__":
    main()
