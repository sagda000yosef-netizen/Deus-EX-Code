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
import wave
from pathlib import Path

SR = 44100
TAU = 2.0 * math.pi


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
    crunch_mix: float = 0.22,
    room_wet: float = 0.13,
) -> tuple[list[float], list[float]]:
    n = len(left)
    d = max(1, int(round(SR * delay_ms / 1000.0)))
    w_l = [0.0] * n
    w_r = [0.0] * n
    for i in range(n):
        delayed_r = right[i - d] if i >= d else 0.0
        delayed_l = left[i - d] if i >= d else 0.0
        w_l[i] = left[i] + delayed_r * cross - delayed_l * (cross * 0.3)
        w_r[i] = right[i] + delayed_l * cross - delayed_r * (cross * 0.3)
    r_l, r_r = industrial_room(w_l, w_r, wet=room_wet)
    return (
        bit_and_rate_crunch(r_l, sr_div=2, bits=12, mix=crunch_mix),
        bit_and_rate_crunch(r_r, sr_div=2, bits=12, mix=crunch_mix),
    )


def write_stereo_wav(
    path: Path,
    left: list[float],
    right: list[float],
    sr: int = SR,
    peak: float = 0.86,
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
    """Hydraulic piston slam + metallic inharmonic clang + heavy sub-thump + electric arc snap."""
    rng = random.Random(seed)
    dur = 0.28
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_piston = BiquadFilter("bandpass", 650.0, q=2.0)
    hp_arc = BiquadFilter("highpass", 2400.0, q=1.1)
    lp_sub = BiquadFilter("lowpass", 240.0, q=0.8)

    p_sub = 0.0
    p_c1 = 0.0
    p_c2 = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # 1. Hydraulic piston air slam (0..90ms)
        bp_piston.set_params(exp_sweep(380.0, 1450.0, min(1.0, u * 2.8)), 1.8)
        piston_env = math.sin(min(1.0, u / 0.38) * math.pi) * ((1.0 - u) ** 0.9)
        piston = bp_piston.process(rng.uniform(-1.0, 1.0)) * piston_env * 0.95

        # 2. Heavy sub-thump (sub_start_hz -> 44 Hz) at impact (u >= 0.07)
        imp_u = max(0.0, (u - 0.07) / 0.93)
        sub_f = exp_sweep(sub_start_hz, 44.0, min(1.0, imp_u * 2.2))
        p_sub += sub_f / SR
        sub_env = (min(1.0, imp_u / 0.025) if u >= 0.07 else u / 0.07 * 0.2) * ((1.0 - imp_u) ** 2.1)
        sub = lp_sub.process(math.sin(p_sub * TAU)) * sub_env * 1.25

        # 3. Metallic inharmonic clang via ring modulation
        p_c1 += clang_hz / SR
        p_c2 += (clang_hz * 1.63) / SR
        clang_env = (min(1.0, max(0.0, u - 0.06) / 0.015)) * ((1.0 - imp_u) ** 1.8)
        metal = ring_mod(saw_wave(p_c1), math.sin(p_c2 * TAU)) * clang_env * 0.65

        # 4. Crisp electric arc snap at impact
        arc_t = max(0.0, t - 0.02)
        arc_env = math.exp(-arc_t / 0.008) if t >= 0.02 else 0.0
        arc = hp_arc.process(rng.uniform(-1.0, 1.0)) * arc_env * 0.72

        left[i] = soft_clip(piston + sub + metal + arc, 1.85)
        right[i] = soft_clip(piston * 0.92 + sub + metal * 1.06 - arc * 0.85, 1.85)

    return stereo_widen_and_crunch(left, right, delay_ms=0.9, cross=0.17, crunch_mix=0.25, room_wet=0.16)


def gen_rapid_pulse(seed: int, bark_hz: float, mod_ratio: float) -> tuple[list[float], list[float]]:
    """Punchy C&C staccato pulse-carbine bark: mechanical bolt clack + resonant saw bark + chest punch."""
    rng = random.Random(seed)
    dur = 0.14
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hp_bolt = BiquadFilter("highpass", 1900.0, q=1.0)
    bp_bark = BiquadFilter("bandpass", 920.0, q=2.1)

    p_saw = 0.0
    p_mod = 0.0
    p_punch = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # 1. Sharp 2.5ms mechanical bolt clack
        bolt_env = math.exp(-t / 0.0024)
        bolt = hp_bolt.process(rng.uniform(-1.0, 1.0)) * bolt_env * 1.05

        # 2. Resonant mid-range saw/FM bark (bark_hz -> 240 Hz)
        f_bark = exp_sweep(bark_hz, 240.0, min(1.0, u ** 0.74))
        p_saw += f_bark / SR
        p_mod += (f_bark * mod_ratio) / SR
        bark_env = min(1.0, t / 0.0014) * ((1.0 - u) ** 1.45)
        osc = saw_wave(p_saw) * 0.65 + math.sin(p_saw * TAU + 1.8 * math.sin(p_mod * TAU)) * 0.45
        bark = bp_bark.process(osc + rng.uniform(-0.22, 0.22)) * bark_env * 1.35

        # 3. Tight chest punch (175 -> 58 Hz)
        f_punch = exp_sweep(175.0, 58.0, min(1.0, u * 2.1))
        p_punch += f_punch / SR
        punch_env = min(1.0, t / 0.0015) * ((1.0 - u) ** 2.4)
        punch = math.sin(p_punch * TAU) * punch_env * 0.90

        left[i] = soft_clip(bolt + bark + punch, 1.95)
        right[i] = soft_clip(bolt * 0.9 + bark * 1.04 + punch, 1.95)

    return stereo_widen_and_crunch(left, right, delay_ms=0.55, cross=0.14, crunch_mix=0.28, room_wet=0.12)


def gen_laser_beam(seed: int, f_start: float, f_end: float) -> tuple[list[float], list[float]]:
    """Iconic C&C Obelisk / Heavy Industrial Laser: capacitor crack + gritty PWM/saw roar + 120Hz grid buzz + sub boom."""
    rng = random.Random(seed)
    dur = 0.48
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hp_crack = BiquadFilter("highpass", 2100.0, q=1.0)
    bp_roar_l = BiquadFilter("bandpass", 1500.0, q=2.2)
    bp_roar_r = BiquadFilter("bandpass", 1560.0, q=2.2)

    p_pwm_l = 0.0
    p_pwm_r = 0.0
    p_saw = 0.0
    p_grid = 0.0
    p_sub = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # 1. Instant high-voltage capacitor crack
        crack_env = math.exp(-t / 0.0065) if t < 0.032 else 0.0
        crack = hp_crack.process(rng.uniform(-1.0, 1.0)) * crack_env * 1.10

        # 2. Gritty PWM / sawtooth laser roar (f_start -> f_end)
        l_freq = exp_sweep(f_start, f_end, u ** 0.65)
        p_pwm_l += l_freq / SR
        p_pwm_r += (l_freq * 1.006) / SR
        p_saw += (l_freq * 0.5) / SR
        duty = 0.25 + 0.45 * math.sin(u * 14.0)
        roar_env = min(1.0, t / 0.003) * ((1.0 - u) ** 1.1)
        raw_l = square_wave(p_pwm_l, duty) * 0.62 + saw_wave(p_saw) * 0.48
        raw_r = square_wave(p_pwm_r, duty) * 0.62 + saw_wave(p_saw) * 0.48
        bp_roar_l.set_params(exp_sweep(2600.0, 520.0, u), 2.1)
        bp_roar_r.set_params(exp_sweep(2700.0, 550.0, u), 2.1)
        roar_l = (raw_l * 0.55 + bp_roar_l.process(raw_l + rng.uniform(-0.28, 0.28)) * 0.65) * roar_env
        roar_r = (raw_r * 0.55 + bp_roar_r.process(raw_r + rng.uniform(-0.28, 0.28)) * 0.65) * roar_env

        # 3. 120Hz industrial power-grid buzz
        p_grid += 120.0 / SR
        grid_env = min(1.0, t / 0.01) * ((1.0 - u) ** 1.35)
        grid = saw_wave(p_grid) * grid_env * 0.34

        # 4. Deep sub boom (110 -> 38 Hz)
        sub_f = exp_sweep(110.0, 38.0, min(1.0, u * 1.45))
        p_sub += sub_f / SR
        sub_env = min(1.0, t / 0.004) * ((1.0 - u) ** 1.65)
        sub = math.sin(p_sub * TAU) * sub_env * 0.85

        left[i] = soft_clip(crack + roar_l + grid + sub, 1.9)
        right[i] = soft_clip(crack * 0.92 + roar_r + grid + sub, 1.9)

    return stereo_widen_and_crunch(left, right, delay_ms=1.05, cross=0.18, crunch_mix=0.26, room_wet=0.16)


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
    """Metallic armor/kinetic shield ricochet + gritty spark burst + damped low-mid thump."""
    rng = random.Random(seed)
    dur = 0.21
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    hp_spark = BiquadFilter("highpass", 2600.0, q=1.2)
    lp_thump = BiquadFilter("lowpass", 360.0, q=0.8)

    p_r = 0.0
    p_r2 = 0.0
    p_thud = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # Ricochet metallic ping sweeping down slightly
        rf = exp_sweep(ricochet_hz, ricochet_hz * 0.68, u ** 0.7)
        p_r += rf / SR
        p_r2 += (rf * 1.47) / SR
        ping_env = min(1.0, t / 0.0018) * ((1.0 - u) ** 1.85)
        ping = ring_mod(saw_wave(p_r), math.sin(p_r2 * TAU)) * ping_env * 0.72 + math.sin(p_r * TAU) * ping_env * 0.35

        # Gritty spark burst
        spark_env = math.exp(-t / 0.018)
        spark = hp_spark.process(rng.uniform(-1.0, 1.0)) * spark_env * 0.62

        # Damped armor thump (190 -> 64 Hz)
        tf = exp_sweep(190.0, 64.0, min(1.0, u * 2.2))
        p_thud += tf / SR
        thud_env = min(1.0, t / 0.002) * ((1.0 - u) ** 2.6)
        thud = lp_thump.process(math.sin(p_thud * TAU)) * thud_env * 0.95

        left[i] = soft_clip(ping + spark + thud, 1.75)
        right[i] = soft_clip(ping * 0.94 - spark * 0.85 + thud, 1.75)

    return stereo_widen_and_crunch(left, right, delay_ms=0.75, cross=0.16, crunch_mix=0.25, room_wet=0.15)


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
    """Dune 2000 Sonic Tank style seismic/sonic pulse: pulsing AM-modulated low-mid wave + sub pressure + air blast."""
    rng = random.Random(seed)
    dur = 0.38
    n = int(dur * SR)
    left = [0.0] * n
    right = [0.0] * n

    bp_wave = BiquadFilter("bandpass", 420.0, q=2.5)
    p_sonic_l = 0.0
    p_sonic_r = 0.0
    p_sub = 0.0
    p_am = 0.0

    for i in range(n):
        t = i / SR
        u = i / n

        # 24Hz pulsing AM warble (classic Sonic Tank texture)
        p_am += 24.0 / SR
        am = 0.55 + 0.45 * math.sin(p_am * TAU)

        f_sonic = exp_sweep(260.0, 90.0, u ** 0.78)
        p_sonic_l += f_sonic / SR
        p_sonic_r += (f_sonic * 1.01) / SR
        env = min(1.0, t / 0.015) * ((1.0 - u) ** 1.2)
        s_l = (saw_wave(p_sonic_l) * 0.65 + math.sin(p_sonic_l * 2.0 * TAU) * 0.35) * am * env * 0.85
        s_r = (saw_wave(p_sonic_r) * 0.65 + math.sin(p_sonic_r * 2.0 * TAU) * 0.35) * am * env * 0.85

        # Deep sub pressure wave
        p_sub += exp_sweep(125.0, 38.0, u) / SR
        sub = math.sin(p_sub * TAU) * min(1.0, t / 0.012) * ((1.0 - u) ** 1.5) * 0.88

        # Gritty expanding air blast
        bp_wave.set_params(exp_sweep(340.0, 1700.0, min(1.0, u * 1.8)), 2.2)
        blast = bp_wave.process(rng.uniform(-1.0, 1.0)) * env * 0.85

        left[i] = soft_clip(s_l + sub + blast, 1.8)
        right[i] = soft_clip(s_r + sub - blast * 0.85, 1.8)

    return stereo_widen_and_crunch(left, right, delay_ms=1.2, cross=0.20, crunch_mix=0.25, room_wet=0.17)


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
