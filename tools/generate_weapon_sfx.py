#!/usr/bin/env python3
"""
Retro 1999 Industrial RTS (Dune 2000 / Command & Conquer) SFX Generator
for Deus Ex Code.
Uses Python 3.13 standard library only (no third-party dependencies).
Generates 18 punchy, metallic, gritty 22kHz-flavored stereo 44.1kHz 16-bit PCM WAV files:
  - assets/sounds/weapons/
  - assets/sounds/gadgets/
"""

from __future__ import annotations

import array
import math
import random
import struct
import wave
from pathlib import Path

SR = 44100
TAU = 2.0 * math.pi
ROOT_DIR = Path(__file__).resolve().parent.parent
TACTICAL_PACK_DIR = ROOT_DIR / "assets" / "sounds" / "tactical_pack"


def load_studio_slice(
    filename: str,
    max_dur_s: float,
    trim_head: bool = True,
    pitch: float = 1.0,
) -> tuple[list[float], list[float]]:
    """Load a read-only studio WAV from tactical_pack, trim leading silence, pitch-shift, fade tail, and normalize."""
    path = TACTICAL_PACK_DIR / filename
    if not path.exists():
        n = int(max_dur_s * SR)
        return [0.0] * n, [0.0] * n
    with wave.open(str(path), "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr_in = wf.getframerate()
        nf = wf.getnframes()
        raw = wf.readframes(nf)
    if sw != 2 or nf == 0:
        n = int(max_dur_s * SR)
        return [0.0] * n, [0.0] * n
    vals = struct.unpack("<" + "h" * (len(raw) // 2), raw)
    if ch == 2:
        l_in = [vals[i] / 32768.0 for i in range(0, len(vals), 2)]
        r_in = [vals[i + 1] / 32768.0 for i in range(0, len(vals), 2)]
    else:
        l_in = [vals[i] / 32768.0 for i in range(0, len(vals), ch)]
        r_in = list(l_in)

    start_idx = 0
    if trim_head:
        peak_raw = max(max(abs(x) for x in l_in), max(abs(x) for x in r_in), 1e-6)
        thresh = peak_raw * 0.045
        for i in range(len(l_in)):
            if abs(l_in[i]) >= thresh or abs(r_in[i]) >= thresh:
                start_idx = max(0, i - int(0.001 * sr_in))
                break
    l_in = l_in[start_idx:]
    r_in = r_in[start_idx:]

    out_n = max(1, int(max_dur_s * SR))
    rate = (sr_in / float(SR)) * max(0.5, pitch)
    out_l = [0.0] * out_n
    out_r = [0.0] * out_n
    in_len = len(l_in)
    for i in range(out_n):
        pos = i * rate
        idx = int(pos)
        if idx >= in_len - 1:
            break
        frac = pos - idx
        out_l[i] = l_in[idx] + (l_in[idx + 1] - l_in[idx]) * frac
        out_r[i] = r_in[idx] + (r_in[idx + 1] - r_in[idx]) * frac

    fade_n = min(int(0.065 * SR), out_n // 2)
    for k in range(fade_n):
        g = ((fade_n - 1 - k) / float(max(1, fade_n - 1))) ** 1.6
        out_l[out_n - fade_n + k] *= g
        out_r[out_n - fade_n + k] *= g

    pk = max(max(abs(x) for x in out_l), max(abs(x) for x in out_r), 1e-6)
    inv = 1.0 / pk
    return [x * inv for x in out_l], [x * inv for x in out_r]


class BiquadFilter:
    """Direct Form II Transposed biquad filter (lowpass, highpass, bandpass)."""

    def __init__(self, mode: str, freq: float, q: float = 0.707, sr: int = SR) -> None:
        self.mode = mode
        self.sr = sr
        self.z1 = 0.0
        self.z2 = 0.0
        self.b0 = 1.0
        self.b1 = 0.0
        self.b2 = 0.0
        self.a1 = 0.0
        self.a2 = 0.0
        self.set_params(freq, q)

    def set_params(self, freq: float, q: float = 0.707) -> None:
        freq = max(20.0, min(freq, self.sr * 0.45))
        q = max(0.1, q)
        w0 = TAU * freq / self.sr
        cos_w0 = math.cos(w0)
        sin_w0 = math.sin(w0)
        alpha = sin_w0 / (2.0 * q)

        if self.mode == "lowpass":
            b0 = (1.0 - cos_w0) * 0.5
            b1 = 1.0 - cos_w0
            b2 = (1.0 - cos_w0) * 0.5
            a0 = 1.0 + alpha
            a1 = -2.0 * cos_w0
            a2 = 1.0 - alpha
        elif self.mode == "highpass":
            b0 = (1.0 + cos_w0) * 0.5
            b1 = -(1.0 + cos_w0)
            b2 = (1.0 + cos_w0) * 0.5
            a0 = 1.0 + alpha
            a1 = -2.0 * cos_w0
            a2 = 1.0 - alpha
        else:  # bandpass
            b0 = alpha
            b1 = 0.0
            b2 = -alpha
            a0 = 1.0 + alpha
            a1 = -2.0 * cos_w0
            a2 = 1.0 - alpha

        inv_a0 = 1.0 / a0
        self.b0 = b0 * inv_a0
        self.b1 = b1 * inv_a0
        self.b2 = b2 * inv_a0
        self.a1 = a1 * inv_a0
        self.a2 = a2 * inv_a0

    def process(self, x: float) -> float:
        y = self.b0 * x + self.z1
        self.z1 = self.b1 * x - self.a1 * y + self.z2
        self.z2 = self.b2 * x - self.a2 * y
        return y


def soft_clip(x: float, drive: float = 1.8) -> float:
    if drive <= 0.0:
        return max(-1.0, min(1.0, x))
    return math.tanh(x * drive) / math.tanh(drive)


def exp_sweep(f_start: float, f_end: float, u: float) -> float:
    u = max(0.0, min(1.0, u))
    if f_start <= 0.0 or f_end <= 0.0:
        return f_start + (f_end - f_start) * u
    return f_start * ((f_end / f_start) ** u)


def saw_wave(phase: float) -> float:
    """Softened sawtooth (sum of first 5 harmonics) for industrial warmth without harsh aliasing."""
    p = phase * TAU
    return (
        math.sin(p)
        + 0.50 * math.sin(2.0 * p)
        + 0.33 * math.sin(3.0 * p)
        + 0.25 * math.sin(4.0 * p)
        + 0.18 * math.sin(5.0 * p)
    ) * 0.62


def square_wave(phase: float, duty: float = 0.5) -> float:
    """Band-softened pulse/square wave via tanh shaping."""
    f = phase % 1.0
    raw = 1.0 if f < duty else -1.0
    return math.tanh(raw * 2.4 + 0.35 * math.sin(phase * TAU))


def ring_mod(a: float, b: float) -> float:
    return a * b


def bit_and_rate_crunch(
    samples: list[float],
    sr_div: int = 2,
    bits: int = 12,
    mix: float = 0.24,
) -> list[float]:
    """Blend a subtle 22kHz / 12-bit Westwood-style DAC grit layer with the clean signal."""
    n = len(samples)
    if n == 0 or mix <= 0.0:
        return samples
    levels = float((1 << max(4, bits - 1)) - 1)
    step = max(1, sr_div)
    held = 0.0
    out = [0.0] * n
    clean_mix = 1.0 - mix
    for i in range(n):
        if i % step == 0:
            s = max(-1.0, min(1.0, samples[i]))
            held = round(s * levels) / levels
        out[i] = samples[i] * clean_mix + held * mix
    return out


def industrial_room(
    left: list[float],
    right: list[float],
    wet: float = 0.14,
) -> tuple[list[float], list[float]]:
    """Short steel-bunker / industrial hall early reflections."""
    n = len(left)
    taps_l = [(int(0.007 * SR), 0.45), (int(0.014 * SR), -0.30), (int(0.023 * SR), 0.20)]
    taps_r = [(int(0.009 * SR), 0.42), (int(0.017 * SR), -0.28), (int(0.026 * SR), 0.18)]
    out_l = [0.0] * n
    out_r = [0.0] * n
    for i in range(n):
        refl_l = 0.0
        for d, g in taps_l:
            if i >= d:
                refl_l += (left[i - d] * 0.7 + right[i - d] * 0.3) * g
        refl_r = 0.0
        for d, g in taps_r:
            if i >= d:
                refl_r += (right[i - d] * 0.7 + left[i - d] * 0.3) * g
        out_l[i] = left[i] + refl_l * wet
        out_r[i] = right[i] + refl_r * wet
    return out_l, out_r


def stereo_widen_and_crunch(
    left: list[float],
    right: list[float],
    delay_ms: float = 0.85,
    cross: float = 0.16,
    crunch_mix: float = 0.0,
    room_wet: float = 0.12,
) -> tuple[list[float], list[float]]:
    n = len(left)
    d = max(1, int(round(SR * delay_ms / 1000.0)))
    w_l = [0.0] * n
    w_r = [0.0] * n
    for i in range(n):
        delayed_r = right[i - d] if i >= d else 0.0
        delayed_l = left[i - d] if i >= d else 0.0
        w_l[i] = left[i] + delayed_r * cross - delayed_l * (cross * 0.25)
        w_r[i] = right[i] + delayed_l * cross - delayed_r * (cross * 0.25)
    r_l, r_r = industrial_room(w_l, w_r, wet=room_wet)
    # Modern warm saturation preserving crisp ballistic transient punch
    drive = 1.15 + max(0.0, min(0.25, crunch_mix)) * 0.4
    return (
        [soft_clip(x, drive) for x in r_l],
        [soft_clip(x, drive) for x in r_r],
    )


def write_stereo_wav(
    path: Path,
    left: list[float],
    right: list[float],
    sr: int = SR,
    peak: float = 0.95,
) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    n = min(len(left), len(right))
    if n == 0:
        return

    fade_samples = min(int(0.002 * sr), n // 4)
    l_buf = left[:n]
    r_buf = right[:n]

    for i in range(fade_samples):
        g_in = i / float(max(1, fade_samples))
        g_out = i / float(max(1, fade_samples))
        l_buf[i] *= g_in
        r_buf[i] *= g_in
        l_buf[n - 1 - i] *= g_out
        r_buf[n - 1 - i] *= g_out

    max_abs = 1e-6
    for i in range(n):
        a = abs(l_buf[i])
        b = abs(r_buf[i])
        if a > max_abs:
            max_abs = a
        if b > max_abs:
            max_abs = b

    scale = peak / max_abs
    pcm = array.array("h")
    for i in range(n):
        lv = max(-32767, min(32767, int(round(l_buf[i] * scale * 32767.0))))
        rv = max(-32767, min(32767, int(round(r_buf[i] * scale * 32767.0))))
        pcm.append(lv)
        pcm.append(rv)

    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def gen_baton_strike(seed: int, clang_hz: float, sub_start_hz: float) -> tuple[list[float], list[float]]:
    """Heavy kinetic shockwave slam: massive sub-bass drop + electric plasma whip + deep armored clang."""
    rng = random.Random(seed)
    dur = 0.32
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_whip = BiquadFilter("bandpass", 1150.0, q=1.5)
    hp_arc = BiquadFilter("highpass", 2200.0, q=0.9)
    lp_sub = BiquadFilter("lowpass", 260.0, q=0.8)
    s_l, s_r = load_studio_slice("sfx_energy_shield_impact.wav", dur, trim_head=True, pitch=0.82 + (seed % 3) * 0.06)

    p_sub = 0.0
    p_c1 = 0.0
    p_c2 = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        bp_whip.set_params(exp_sweep(620.0, 2200.0, min(1.0, u * 3.0)), 1.4)
        whip_env = math.sin(min(1.0, u / 0.28) * math.pi) * ((1.0 - u) ** 0.9)
        whip = bp_whip.process(rng.uniform(-1.0, 1.0)) * whip_env * 0.72

        sub_f = exp_sweep(sub_start_hz * 1.12, 38.0, min(1.0, u * 1.9))
        p_sub += sub_f / SR
        sub_env = min(1.0, t / 0.0025) * ((1.0 - u) ** 1.75)
        sub = lp_sub.process(math.sin(p_sub * TAU)) * sub_env * 1.55

        p_c1 += (clang_hz * 0.85) / SR
        p_c2 += (clang_hz * 1.42) / SR
        clang_env = min(1.0, t / 0.002) * ((1.0 - u) ** 1.6)
        metal = ring_mod(saw_wave(p_c1), math.sin(p_c2 * TAU)) * clang_env * 0.42

        arc_env = math.exp(-t / 0.011)
        arc = hp_arc.process(rng.uniform(-1.0, 1.0)) * arc_env * 0.88

        sl = s_l[i] * 0.58 * ((1.0 - u) ** 0.55)
        sr_v = s_r[i] * 0.58 * ((1.0 - u) ** 0.55)

        left[i] = soft_clip((whip + sub + metal + arc + sl) * 0.55, 1.45)
        right[i] = soft_clip((whip * 0.94 + sub + metal * 1.04 - arc * 0.85 + sr_v) * 0.55, 1.45)

    return stereo_widen_and_crunch(left, right, delay_ms=0.8, cross=0.16, crunch_mix=0.0, room_wet=0.14)


def gen_rapid_pulse(seed: int, bark_hz: float, mod_ratio: float) -> tuple[list[float], list[float]]:
    """Heavy tactical assault/plasma rifle gunshot: explosive muzzle crack + studio plasma transient + chest sub-punch."""
    rng = random.Random(seed)
    dur = 0.26
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_crack = BiquadFilter("bandpass", 2800.0, q=0.85)
    hp_snap = BiquadFilter("highpass", 1500.0, q=0.75)
    bp_body = BiquadFilter("bandpass", 520.0, q=1.2)
    pitch_v = 0.94 + ((seed % 3) * 0.065)
    s_l, s_r = load_studio_slice("sfx_plasma_rifle_burst.wav", dur, trim_head=True, pitch=pitch_v)

    p_punch = 0.0
    p_body = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # 1. Explosive ballistic muzzle crack (first 18ms)
        crack_env = math.exp(-t / 0.0085)
        crack_n = rng.uniform(-1.0, 1.0)
        crack = (bp_crack.process(crack_n) * 1.25 + hp_snap.process(crack_n) * 0.85) * crack_env * 1.15

        # 2. Deep chest-punching sub-kick (195 -> 48 Hz)
        f_punch = exp_sweep(195.0, 48.0, min(1.0, u * 2.2))
        p_punch += f_punch / SR
        punch_env = min(1.0, t / 0.0014) * ((1.0 - u) ** 1.95)
        punch = math.sin(p_punch * TAU) * punch_env * 1.48

        # 3. Punchy low-mid rifle chamber body
        f_body = exp_sweep(bark_hz * 0.42, 115.0, min(1.0, u * 1.6))
        p_body += f_body / SR
        body_env = min(1.0, t / 0.0018) * ((1.0 - u) ** 1.55)
        body = bp_body.process(saw_wave(p_body) * 0.7 + rng.uniform(-0.35, 0.35)) * body_env * 0.78

        # 4. Crisp mechanical bolt snap + slight tail echo
        bolt_t = max(0.0, t - 0.032)
        bolt_env = math.exp(-bolt_t / 0.006) if t >= 0.032 else 0.0
        bolt = hp_snap.process(rng.uniform(-1.0, 1.0)) * bolt_env * 0.30

        # 5. Normalized studio plasma burst layer
        stud_env = (1.0 - u) ** 0.55
        sl = s_l[i] * 0.92 * stud_env
        sr_v = s_r[i] * 0.92 * stud_env

        left[i] = soft_clip((crack + punch + body + bolt + sl) * 0.52, 1.50)
        right[i] = soft_clip((crack * 0.96 + punch + body * 1.04 + bolt * 0.9 + sr_v) * 0.52, 1.50)

    return stereo_widen_and_crunch(left, right, delay_ms=0.65, cross=0.14, crunch_mix=0.0, room_wet=0.13)


def gen_laser_beam(seed: int, f_start: float, f_end: float) -> tuple[list[float], list[float]]:
    """High-power railgun / heavy laser blast: studio railgun transient + thunderous sub-drop + voltage roar."""
    rng = random.Random(seed)
    dur = 0.52
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hp_crack = BiquadFilter("highpass", 1800.0, q=0.85)
    bp_roar_l = BiquadFilter("bandpass", 1400.0, q=1.5)
    bp_roar_r = BiquadFilter("bandpass", 1460.0, q=1.5)
    s_l, s_r = load_studio_slice("sfx_sniper_railgun_shot.wav", dur, trim_head=True, pitch=0.96 + (seed % 2) * 0.07)

    p_saw = 0.0
    p_sub = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        crack_env = math.exp(-t / 0.012)
        crack = hp_crack.process(rng.uniform(-1.0, 1.0)) * crack_env * 1.15

        l_freq = exp_sweep(f_start * 0.82, f_end * 0.65, u ** 0.62)
        p_saw += l_freq / SR
        roar_env = min(1.0, t / 0.0025) * ((1.0 - u) ** 1.05)
        raw = saw_wave(p_saw) * 0.68 + square_wave(p_saw * 0.5, 0.35) * 0.32
        bp_roar_l.set_params(exp_sweep(2400.0, 420.0, u), 1.6)
        bp_roar_r.set_params(exp_sweep(2500.0, 450.0, u), 1.6)
        roar_l = (raw * 0.45 + bp_roar_l.process(raw + rng.uniform(-0.22, 0.22)) * 0.55) * roar_env * 0.72
        roar_r = (raw * 0.45 + bp_roar_r.process(raw + rng.uniform(-0.22, 0.22)) * 0.55) * roar_env * 0.72

        sub_f = exp_sweep(160.0, 38.0, min(1.0, u * 1.5))
        p_sub += sub_f / SR
        sub_env = min(1.0, t / 0.003) * ((1.0 - u) ** 1.35)
        sub = math.sin(p_sub * TAU) * sub_env * 1.38

        stud_env = (1.0 - u) ** 0.35
        sl = s_l[i] * 1.05 * stud_env
        sr_v = s_r[i] * 1.05 * stud_env

        left[i] = soft_clip((crack + roar_l + sub + sl) * 0.54, 1.45)
        right[i] = soft_clip((crack * 0.95 + roar_r + sub + sr_v) * 0.54, 1.45)

    return stereo_widen_and_crunch(left, right, delay_ms=0.95, cross=0.16, crunch_mix=0.0, room_wet=0.15)


def gen_weapon_switch(seed: int) -> tuple[list[float], list[float]]:
    """Chunky mechanical steel latch clunk + classic 1999 tactical console dual-beep."""
    rng = random.Random(seed)
    dur = 0.15
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_latch = BiquadFilter("bandpass", 1700.0, q=2.4)
    p1 = 0.0
    p_sub = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # Chunky steel clunk
        latch_env = math.exp(-t / 0.006)
        p_sub += 140.0 / SR
        clunk = (bp_latch.process(rng.uniform(-1.0, 1.0)) * 0.8 + math.sin(p_sub * TAU) * 0.5) * latch_env

        # 1999 console square-sine dual beep (580 Hz -> 870 Hz)
        bf = 580.0 if u < 0.44 else 870.0
        p1 += bf / SR
        su = (u / 0.44) if u < 0.44 else ((u - 0.44) / 0.56)
        beep_env = min(1.0, su / 0.06) * ((1.0 - su) ** 1.35)
        beep = (math.sin(p1 * TAU) * 0.65 + square_wave(p1, 0.45) * 0.35) * beep_env * 0.58

        left[i] = soft_clip(clunk + beep, 1.55)
        right[i] = soft_clip(clunk * 0.92 + beep, 1.55)

    return stereo_widen_and_crunch(left, right, delay_ms=0.5, cross=0.12, crunch_mix=0.24, room_wet=0.12)


def gen_sync_hit(seed: int, ricochet_hz: float) -> tuple[list[float], list[float]]:
    """Heavy armor / energy shield impact: studio impact slice + low-mid thud + crisp spark crack."""
    rng = random.Random(seed)
    dur = 0.28
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hp_spark = BiquadFilter("highpass", 2000.0, q=0.9)
    lp_thump = BiquadFilter("lowpass", 320.0, q=0.8)
    s_l, s_r = load_studio_slice("sfx_energy_shield_impact.wav", dur, trim_head=True, pitch=0.95 + (seed % 2) * 0.09)

    p_thud = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        spark_env = math.exp(-t / 0.015)
        spark = hp_spark.process(rng.uniform(-1.0, 1.0)) * spark_env * 0.82

        tf = exp_sweep(145.0, 45.0, min(1.0, u * 2.0))
        p_thud += tf / SR
        thud_env = min(1.0, t / 0.002) * ((1.0 - u) ** 2.1)
        thud = lp_thump.process(math.sin(p_thud * TAU)) * thud_env * 1.38

        stud_env = (1.0 - u) ** 0.45
        sl = s_l[i] * 1.05 * stud_env
        sr_v = s_r[i] * 1.05 * stud_env

        left[i] = soft_clip((spark + thud + sl) * 0.58, 1.45)
        right[i] = soft_clip((-spark * 0.85 + thud + sr_v) * 0.58, 1.45)

    return stereo_widen_and_crunch(left, right, delay_ms=0.7, cross=0.15, crunch_mix=0.0, room_wet=0.14)


def gen_hero_jump(seed: int) -> tuple[list[float], list[float]]:
    """Pressurized pneumatic jump-jet burst + hydraulic servo whine (180 -> 580 Hz)."""
    rng = random.Random(seed)
    dur = 0.23
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_jet = BiquadFilter("bandpass", 850.0, q=1.7)
    p_servo = 0.0
    p_sub = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        f_up = exp_sweep(180.0, 580.0, u ** 0.85)
        p_servo += f_up / SR
        p_sub += (f_up * 0.5) / SR
        env = min(1.0, t / 0.01) * ((1.0 - u) ** 1.3)
        servo = (saw_wave(p_servo) * 0.55 + math.sin(p_sub * TAU) * 0.45) * env * 0.72

        bp_jet.set_params(exp_sweep(500.0, 2200.0, u), 1.6)
        jet = bp_jet.process(rng.uniform(-1.0, 1.0)) * env * 0.95

        left[i] = soft_clip(servo + jet, 1.6)
        right[i] = soft_clip(servo - jet * 0.88, 1.6)

    return stereo_widen_and_crunch(left, right, delay_ms=0.8, cross=0.16, crunch_mix=0.22, room_wet=0.13)


def gen_hero_land(seed: int) -> tuple[list[float], list[float]]:
    """Heavy steel exo-boot landing thud (105 -> 36 Hz) + brief hydraulic release hiss."""
    rng = random.Random(seed)
    dur = 0.16
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_hiss = BiquadFilter("bandpass", 1800.0, q=1.8)
    lp_sub = BiquadFilter("lowpass", 280.0, q=0.8)
    p_boot = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        f_boot = exp_sweep(105.0, 36.0, min(1.0, u * 1.9))
        p_boot += f_boot / SR
        thud_env = min(1.0, t / 0.0025) * ((1.0 - u) ** 2.2)
        thud = lp_sub.process(math.sin(p_boot * TAU)) * thud_env * 1.15

        hiss_env = math.exp(-t / 0.025)
        hiss = bp_hiss.process(rng.uniform(-1.0, 1.0)) * hiss_env * 0.52

        left[i] = soft_clip(thud + hiss, 1.7)
        right[i] = soft_clip(thud + hiss * 0.9, 1.7)

    return stereo_widen_and_crunch(left, right, delay_ms=0.55, cross=0.12, crunch_mix=0.24, room_wet=0.15)


def gen_standby_enter() -> tuple[list[float], list[float]]:
    """Classic C&C 'Low Power' industrial reactor spool-down + analog dual-tone warning."""
    dur = 0.46
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    lp = BiquadFilter("lowpass", 1400.0, q=1.1)
    p_turb1 = 0.0
    p_turb2 = 0.0
    p_warn = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        f_turb = exp_sweep(420.0, 85.0, u ** 0.88)
        p_turb1 += f_turb / SR
        p_turb2 += (f_turb * 1.008) / SR
        env = min(1.0, t / 0.015) * ((1.0 - u) ** 1.05)

        t1 = lp.process(saw_wave(p_turb1)) * env * 0.72
        t2 = saw_wave(p_turb2) * env * 0.55

        w_f = 392.0 if u < 0.45 else 261.63
        p_warn += w_f / SR
        warn = (square_wave(p_warn, 0.45) * 0.35 + math.sin(p_warn * TAU) * 0.65) * 0.28 * env

        left[i] = soft_clip(t1 + warn, 1.55)
        right[i] = soft_clip(t2 + warn, 1.55)

    return stereo_widen_and_crunch(left, right, delay_ms=1.1, cross=0.16, crunch_mix=0.25, room_wet=0.16)


def gen_kinetic_push(seed: int) -> tuple[list[float], list[float]]:
    """Heavy tank artillery / shock cannon: studio cannon blast + earth-shaking low-end boom + explosive crack."""
    rng = random.Random(seed)
    dur = 0.56
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hp_crack = BiquadFilter("highpass", 1200.0, q=0.75)
    lp_boom = BiquadFilter("lowpass", 240.0, q=0.8)
    s_l, s_r = load_studio_slice("sfx_heavy_cannon_fire.wav", dur, trim_head=True, pitch=0.98)

    p_sub = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        crack_env = math.exp(-t / 0.018)
        crack = hp_crack.process(rng.uniform(-1.0, 1.0)) * crack_env * 1.15

        p_sub += exp_sweep(130.0, 34.0, min(1.0, u * 1.4)) / SR
        sub_env = min(1.0, t / 0.003) * ((1.0 - u) ** 1.3)
        sub = lp_boom.process(math.sin(p_sub * TAU)) * sub_env * 1.65

        stud_env = (1.0 - u) ** 0.35
        sl = s_l[i] * 1.10 * stud_env
        sr_v = s_r[i] * 1.10 * stud_env

        left[i] = soft_clip((crack + sub + sl) * 0.52, 1.50)
        right[i] = soft_clip((crack * 0.94 + sub + sr_v) * 0.52, 1.50)

    return stereo_widen_and_crunch(left, right, delay_ms=1.0, cross=0.18, crunch_mix=0.0, room_wet=0.16)


def gen_light_barrier(seed: int) -> tuple[list[float], list[float]]:
    """Industrial Tesla / shield generator power-up hum + electric arc crackles + harmonic lock-in."""
    rng = random.Random(seed)
    dur = 0.40
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_arc = BiquadFilter("bandpass", 2600.0, q=2.6)
    p100 = 0.0
    p200 = 0.0
    p400 = 0.0
    p_lock = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        p100 += 100.0 / SR
        p200 += 200.0 / SR
        p400 += 400.0 / SR
        hum_env = min(1.0, t / 0.03) * ((1.0 - u) ** 1.05)
        hum = (saw_wave(p100) * 0.48 + saw_wave(p200) * 0.34 + square_wave(p400, 0.4) * 0.24) * hum_env

        # Electric arc crackle pulses
        arc_burst = 1.0 if ((int(t * 90.0) % 3 == 0) and u < 0.75) else 0.2
        arc = bp_arc.process(rng.uniform(-1.0, 1.0)) * arc_burst * hum_env * 0.65

        # Harmonic lock-in tone rising into 660/880Hz
        lf = 440.0 if u < 0.35 else (660.0 if u < 0.65 else 880.0)
        p_lock += lf / SR
        lock_env = min(1.0, max(0.0, u - 0.15) / 0.1) * ((1.0 - u) ** 1.3)
        lock = math.sin(p_lock * TAU) * lock_env * 0.42

        left[i] = soft_clip(hum + arc + lock, 1.65)
        right[i] = soft_clip(hum * 0.96 - arc * 0.8 + lock, 1.65)

    return stereo_widen_and_crunch(left, right, delay_ms=1.1, cross=0.18, crunch_mix=0.25, room_wet=0.16)


def gen_logic_scramble(seed: int) -> tuple[list[float], list[float]]:
    """1999 Radar Jammer / Stealth interference: analog ring-mod static + stepped telemetry distortion."""
    rng = random.Random(seed)
    dur = 0.42
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hops = [620.0, 1140.0, 460.0, 1380.0, 540.0, 1220.0, 390.0, 880.0]
    bp_stat = BiquadFilter("bandpass", 1300.0, q=2.5)
    p_c = 0.0
    p_m = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        step = min(len(hops) - 1, int(u * len(hops)))
        f = hops[step]
        p_c += f / SR
        p_m += (f * 1.71) / SR
        env = min(1.0, t / 0.008) * ((1.0 - u) ** 1.1)

        jam = ring_mod(saw_wave(p_c), square_wave(p_m, 0.35)) * env * 0.72
        bp_stat.set_params(650.0 + 1600.0 * (0.5 + 0.5 * math.sin(u * TAU * 4.5)), 2.5)
        static = bp_stat.process(rng.uniform(-1.0, 1.0)) * env * 0.65

        pan = 0.5 + 0.4 * math.sin(u * TAU * 3.5)
        left[i] = soft_clip(jam * (1.2 - pan * 0.4) + static, 1.75)
        right[i] = soft_clip(jam * (0.8 + pan * 0.4) - static * 0.85, 1.75)

    return stereo_widen_and_crunch(left, right, delay_ms=0.95, cross=0.19, crunch_mix=0.32, room_wet=0.14)


def gen_weapon_charge(seed: int) -> tuple[list[float], list[float]]:
    """Classic Obelisk high-voltage capacitor charge whine (saw/FM ramp 210 -> 1560 Hz + crackles)."""
    rng = random.Random(seed)
    dur = 0.36
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp = BiquadFilter("bandpass", 1000.0, q=2.3)
    p1 = 0.0
    p2 = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        f = exp_sweep(210.0, 1560.0, u ** 1.12)
        p1 += f / SR
        p2 += (f * 2.01) / SR
        env = min(1.0, t / 0.02) * (0.30 + 0.70 * u) * (1.0 if u < 0.92 else (1.0 - u) / 0.08)

        whine = (saw_wave(p1) * 0.65 + square_wave(p2, 0.35) * 0.35) * env * 0.78
        bp.set_params(f * 1.3, 2.3)
        crackle = bp.process(rng.uniform(-1.0, 1.0)) * env * 0.42

        left[i] = soft_clip(whine + crackle, 1.7)
        right[i] = soft_clip(whine - crackle * 0.8, 1.7)

    return stereo_widen_and_crunch(left, right, delay_ms=0.75, cross=0.16, crunch_mix=0.26, room_wet=0.14)


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    weapons_dir = root / "assets" / "sounds" / "weapons"
    gadgets_dir = root / "assets" / "sounds" / "gadgets"

    jobs: list[tuple[Path, tuple[list[float], list[float]]]] = [
        (weapons_dir / "sfx_baton_strike_01.wav", gen_baton_strike(1101, 490.0, 155.0)),
        (weapons_dir / "sfx_baton_strike_02.wav", gen_baton_strike(1102, 540.0, 165.0)),
        (weapons_dir / "sfx_baton_strike_03.wav", gen_baton_strike(1103, 595.0, 148.0)),
        (weapons_dir / "sfx_rapid_pulse_01.wav", gen_rapid_pulse(1201, 1120.0, 1.48)),
        (weapons_dir / "sfx_rapid_pulse_02.wav", gen_rapid_pulse(1202, 1240.0, 1.62)),
        (weapons_dir / "sfx_rapid_pulse_03.wav", gen_rapid_pulse(1203, 1020.0, 1.38)),
        (weapons_dir / "sfx_laser_beam_01.wav", gen_laser_beam(1301, 2100.0, 260.0)),
        (weapons_dir / "sfx_laser_beam_02.wav", gen_laser_beam(1302, 2320.0, 290.0)),
        (weapons_dir / "sfx_weapon_switch.wav", gen_weapon_switch(1401)),
        (weapons_dir / "sfx_sync_hit_01.wav", gen_sync_hit(1501, 1180.0)),
        (weapons_dir / "sfx_sync_hit_02.wav", gen_sync_hit(1502, 1340.0)),
        (weapons_dir / "sfx_hero_jump.wav", gen_hero_jump(1601)),
        (weapons_dir / "sfx_hero_land.wav", gen_hero_land(1701)),
        (weapons_dir / "sfx_standby_enter.wav", gen_standby_enter()),
        (gadgets_dir / "sfx_kinetic_push.wav", gen_kinetic_push(1801)),
        (gadgets_dir / "sfx_light_barrier.wav", gen_light_barrier(1802)),
        (gadgets_dir / "sfx_logic_scramble.wav", gen_logic_scramble(1803)),
        (gadgets_dir / "sfx_weapon_charge.wav", gen_weapon_charge(1804)),
    ]

    for out_path, (l_buf, r_buf) in jobs:
        write_stereo_wav(out_path, l_buf, r_buf)
        print(f"Generated (1999 Industrial): {out_path.relative_to(root)} ({out_path.stat().st_size} bytes)")

    print(f"Done: {len(jobs)} Retro 1999 Industrial WAV assets generated.")


if __name__ == "__main__":
    main()
