"""Prototype: Procedural 3D SDF Modular DEUS Fortress Kit + Technical Maps + Audio SFX.

Demonstrates Python's ceiling using pure NumPy + Pillow (no Blender/AI API required):
- True 3D Signed Distance Field (SDF) raymarching with Z-buffer, bevels, AO, cast shadows,
  procedural panel-seam micro-normals, and edge highlights.
- Consistent DEUS visual identity (dark titanium base, white armored hull, cobalt-blue ribs,
  electric-cyan recessed conduits, restrained amber safety markings).
- Modular snappable pieces: Wall 1x, Wall 2x, Corner Bastion, Gate, Foundation Base,
  Tower Core, and Detachable Roof Turret.
- Multi-projection & extensibility:
  * 4-Direction true orientations (0, 90, 180, 270 deg) with fixed world lighting
  * Horizontal 2.5D side-stage perspective from the exact same 3D geometry
  * Normal Map, Emissive Mask, Dynamic Light State Shift, and 3D-carved Damage State
- Procedural NumPy DSP audio SFX samples for module locking and shield/armor impact.
"""

from __future__ import annotations

import math
import time
import wave
from pathlib import Path
from typing import Callable

import numpy as np
from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse" / "modular_prototype"
SFX_DIR = OUT_DIR / "sfx"

# Sprite output size (rendered at 2x supersampling then downsampled with Lanczos)
OUT_SIZE = 256
SS = 2
RENDER_SIZE = OUT_SIZE * SS

# Isometric 2:1 grid scale (1 world unit = 128x64 diamond at 1x sprite scale)
ISO_TILE_HALF_W = 64.0
ISO_TILE_HALF_H = 32.0
ISO_Z_SCALE = 74.0
ISO_ANCHOR_Y_FRAC = 0.67

# Horizontal 2.5D stage scale
HORIZ_SCALE = 112.0
HORIZ_TILT_RAD = math.radians(20.0)
HORIZ_ANCHOR_Y_FRAC = 0.78

# Material IDs
MAT_TITANIUM = 1
MAT_ARMOR_WHITE = 2
MAT_COBALT = 3
MAT_STEEL_MID = 4
MAT_HAZARD = 5
MAT_EMISSIVE_CYAN = 6
MAT_DAMAGE_SCORCH = 7


# ---------------------------------------------------------------------------
# Vectorized 3D SDF Primitives (all operate on p[..., 3] float32 arrays)
# ---------------------------------------------------------------------------

def sd_box(p: np.ndarray, b: tuple[float, float, float], r: float = 0.0) -> np.ndarray:
    q = np.abs(p) - np.array(b, dtype=np.float32)
    outside = np.linalg.norm(np.maximum(q, 0.0), axis=-1)
    inside = np.minimum(np.maximum(q[..., 0], np.maximum(q[..., 1], q[..., 2])), 0.0)
    return outside + inside - r


def sd_box_z_range(
    p: np.ndarray,
    hx: float,
    hy: float,
    z0: float,
    z1: float,
    r: float = 0.0,
) -> np.ndarray:
    cz = 0.5 * (z0 + z1)
    hz = 0.5 * (z1 - z0)
    q = p.copy()
    q[..., 2] -= cz
    return sd_box(q, (hx - r, hy - r, hz - r), r=r)


def sd_tapered_box(
    p: np.ndarray,
    hx0: float,
    hy0: float,
    hx1: float,
    hy1: float,
    z0: float,
    z1: float,
    r: float = 0.012,
) -> np.ndarray:
    """Box whose X/Y half-extents linearly taper from z0 to z1."""
    h = max(1e-4, z1 - z0)
    t = np.clip((p[..., 2] - z0) / h, 0.0, 1.0)
    hx = hx0 + (hx1 - hx0) * t - r
    hy = hy0 + (hy1 - hy0) * t - r
    cz = 0.5 * (z0 + z1)
    hz = 0.5 * h - r
    dx = np.abs(p[..., 0]) - hx
    dy = np.abs(p[..., 1]) - hy
    dz = np.abs(p[..., 2] - cz) - hz
    outside = np.sqrt(np.maximum(dx, 0.0) ** 2 + np.maximum(dy, 0.0) ** 2 + np.maximum(dz, 0.0) ** 2)
    inside = np.minimum(np.maximum(dx, np.maximum(dy, dz)), 0.0)
    return (outside + inside - r) * 0.78


def sd_cylinder_z(
    p: np.ndarray,
    cx: float,
    cy: float,
    radius: float,
    z0: float,
    z1: float,
    r: float = 0.008,
) -> np.ndarray:
    dx = p[..., 0] - cx
    dy = p[..., 1] - cy
    radial = np.sqrt(dx * dx + dy * dy) - (radius - r)
    cz = 0.5 * (z0 + z1)
    hz = 0.5 * (z1 - z0) - r
    dz = np.abs(p[..., 2] - cz) - hz
    outside = np.sqrt(np.maximum(radial, 0.0) ** 2 + np.maximum(dz, 0.0) ** 2)
    inside = np.minimum(np.maximum(radial, dz), 0.0)
    return outside + inside - r


def sd_oct_prism_z(
    p: np.ndarray,
    radius: float,
    z0: float,
    z1: float,
    r: float = 0.01,
) -> np.ndarray:
    """Chamfered octagonal prism along Z."""
    ax = np.abs(p[..., 0])
    ay = np.abs(p[..., 1])
    oct_xy = np.maximum(np.maximum(ax, ay), (ax + ay) * 0.70710677) - (radius - r)
    cz = 0.5 * (z0 + z1)
    hz = 0.5 * (z1 - z0) - r
    dz = np.abs(p[..., 2] - cz) - hz
    outside = np.sqrt(np.maximum(oct_xy, 0.0) ** 2 + np.maximum(dz, 0.0) ** 2)
    inside = np.minimum(np.maximum(oct_xy, dz), 0.0)
    return (outside + inside - r) * 0.85


def sd_sphere(p: np.ndarray, center: tuple[float, float, float], radius: float) -> np.ndarray:
    d = p - np.array(center, dtype=np.float32)
    return np.linalg.norm(d, axis=-1) - radius


def sd_capsule_x(p: np.ndarray, x0: float, x1: float, y: float, z: float, radius: float) -> np.ndarray:
    px = np.clip(p[..., 0], x0, x1)
    dx = p[..., 0] - px
    dy = p[..., 1] - y
    dz = p[..., 2] - z
    return np.sqrt(dx * dx + dy * dy + dz * dz) - radius


def sd_capsule_y(p: np.ndarray, x: float, y0: float, y1: float, z: float, radius: float) -> np.ndarray:
    py = np.clip(p[..., 1], y0, y1)
    dx = p[..., 0] - x
    dy = p[..., 1] - py
    dz = p[..., 2] - z
    return np.sqrt(dx * dx + dy * dy + dz * dz) - radius


def sd_capsule_z(p: np.ndarray, x: float, y: float, z0: float, z1: float, radius: float) -> np.ndarray:
    pz = np.clip(p[..., 2], z0, z1)
    dx = p[..., 0] - x
    dy = p[..., 1] - y
    dz = p[..., 2] - pz
    return np.sqrt(dx * dx + dy * dy + dz * dz) - radius


def op_union(d1: np.ndarray, m1: np.ndarray, d2: np.ndarray, m2: int | np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    mask = d2 < d1
    d = np.where(mask, d2, d1)
    m = np.where(mask, m2, m1)
    return d, m


def op_subtract(d1: np.ndarray, m1: np.ndarray, d_cut: np.ndarray, cut_mat: int | None = None) -> tuple[np.ndarray, np.ndarray]:
    neg_cut = -d_cut
    mask = neg_cut > d1
    d = np.where(mask, neg_cut, d1)
    if cut_mat is not None:
        m = np.where(mask, cut_mat, m1)
    else:
        m = m1
    return d, m


# ---------------------------------------------------------------------------
# Modular DEUS SDF Builders (local coordinates: X=along wall, Y=depth, Z=up)
# ---------------------------------------------------------------------------

def _hash_noise3(p: np.ndarray) -> np.ndarray:
    """Fast deterministic pseudo-noise in 3D for cracks & micro-wear."""
    s = np.sin(p[..., 0] * 17.3 + p[..., 1] * 31.7 + p[..., 2] * 47.1)
    c = np.cos(p[..., 0] * 43.1 - p[..., 1] * 19.9 + p[..., 2] * 29.3)
    return 0.5 + 0.5 * np.sin((s + c) * 12.7)


def _apply_damage_carve(
    p: np.ndarray,
    d: np.ndarray,
    mat: np.ndarray,
    damage: float,
) -> tuple[np.ndarray, np.ndarray]:
    if damage <= 0.0:
        return d, mat

    # Carve two physical plasma/impact craters in upper parapet & front armor
    c1 = sd_sphere(p, (0.14, 0.20, 0.68), 0.14 * damage)
    c2 = sd_sphere(p, (-0.28, 0.22, 0.42), 0.11 * damage)
    noise_disp = (
        0.025 * np.sin(p[..., 0] * 34.0 + p[..., 2] * 27.0)
        + 0.015 * np.cos(p[..., 1] * 41.0 - p[..., 0] * 23.0)
    )
    craters = np.minimum(c1, c2) + noise_disp

    # Inner crater becomes scorched titanium/damage material
    scorch_zone = np.minimum(c1, c2) + noise_disp - 0.055
    d, mat = op_subtract(d, mat, craters, MAT_DAMAGE_SCORCH)
    mat = np.where((scorch_zone < 0.0) & (d < 0.02), MAT_DAMAGE_SCORCH, mat)

    # Disable part of emissive strip near hit zone
    broken_cyan = (mat == MAT_EMISSIVE_CYAN) & (c1 < 0.16)
    mat = np.where(broken_cyan, MAT_TITANIUM, mat)
    return d, mat


def sdf_foundation_base(p: np.ndarray, half_len_x: float = 0.5, half_len_y: float = 0.46) -> tuple[np.ndarray, np.ndarray]:
    """Modular stepped dark titanium base pad with chamfered corners and corner anchor pylons."""
    d = sd_tapered_box(p, half_len_x, half_len_y, half_len_x - 0.04, half_len_y - 0.04, 0.0, 0.12, r=0.012)
    mat = np.full(d.shape, MAT_TITANIUM, dtype=np.int32)

    # Upper titanium deck plate
    d_deck = sd_box_z_range(p, half_len_x - 0.05, half_len_y - 0.05, 0.10, 0.16, r=0.008)
    d, mat = op_union(d, mat, d_deck, MAT_STEEL_MID)

    # Recessed hazard deck lip on front edge (+Y)
    p_haz = p.copy()
    p_haz[..., 1] -= (half_len_y - 0.04)
    d_haz = sd_box_z_range(p_haz, half_len_x - 0.12, 0.035, 0.09, 0.135, r=0.004)
    d, mat = op_union(d, mat, d_haz, MAT_HAZARD)

    # 4 corner anchor clamps + cyan status pips
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            pc = p.copy()
            pc[..., 0] -= sx * (half_len_x - 0.09)
            pc[..., 1] -= sy * (half_len_y - 0.09)
            d_pad = sd_box_z_range(pc, 0.07, 0.07, 0.12, 0.21, r=0.01)
            d, mat = op_union(d, mat, d_pad, MAT_COBALT)
            d_led = sd_box_z_range(pc, 0.025, 0.025, 0.20, 0.225, r=0.004)
            d, mat = op_union(d, mat, d_led, MAT_EMISSIVE_CYAN)

    return d, mat


def _wall_span_core(
    p: np.ndarray,
    half_len: float,
    buttress_xs: tuple[float, ...],
) -> tuple[np.ndarray, np.ndarray]:
    """Shared modular wall cross-section so 1x, 2x, and corners snap identically at x=±half_len."""
    # Stepped dark titanium foundation (ends flush at ±half_len for exact snap)
    d = sd_tapered_box(p, half_len, 0.30, half_len, 0.24, 0.0, 0.15, r=0.012)
    mat = np.full(d.shape, MAT_TITANIUM, dtype=np.int32)

    # Lower steel core wall
    d_core = sd_box_z_range(p, half_len, 0.21, 0.13, 0.56, r=0.01)
    d, mat = op_union(d, mat, d_core, MAT_TITANIUM)

    # Front and back cobalt armored recessed skirts
    d_cobalt_band = sd_tapered_box(p, half_len - 0.01, 0.245, half_len - 0.01, 0.215, 0.14, 0.42, r=0.01)
    d, mat = op_union(d, mat, d_cobalt_band, MAT_COBALT)

    # Recessed horizontal energy groove carved into front/back + glowing cyan conduit
    groove = sd_box_z_range(p, half_len + 0.02, 0.26, 0.425, 0.485, r=0.004)
    d, mat = op_subtract(d, mat, groove, MAT_TITANIUM)
    conduit = sd_box_z_range(p, half_len - 0.002, 0.222, 0.438, 0.472, r=0.005)
    d, mat = op_union(d, mat, conduit, MAT_EMISSIVE_CYAN)

    # Upper chamfered white armor parapet & walkway crown
    d_white = sd_tapered_box(p, half_len, 0.25, half_len, 0.21, 0.50, 0.72, r=0.014)
    d, mat = op_union(d, mat, d_white, MAT_ARMOR_WHITE)

    # Walkway inner recessed steel catwalk along top
    catwalk_cut = sd_box_z_range(p, half_len + 0.02, 0.11, 0.67, 0.75, r=0.005)
    d, mat = op_subtract(d, mat, catwalk_cut, MAT_STEEL_MID)

    # Front/back beveled sci-fi battlements (crenellation shields)
    for bx in buttress_xs:
        pb = p.copy()
        pb[..., 0] -= bx
        # Heavy cobalt + white vertical rib
        d_rib = sd_tapered_box(pb, 0.085, 0.285, 0.068, 0.235, 0.13, 0.77, r=0.012)
        d, mat = op_union(d, mat, d_rib, MAT_ARMOR_WHITE)

        # Cobalt accent strip on rib face
        d_rib_blue = sd_tapered_box(pb, 0.052, 0.292, 0.044, 0.255, 0.16, 0.54, r=0.008)
        d, mat = op_union(d, mat, d_rib_blue, MAT_COBALT)

        # Vertical cyan sensor slot on rib
        d_slot = sd_capsule_z(pb, 0.0, 0.258, 0.56, 0.70, 0.013)
        d, mat = op_union(d, mat, d_slot, MAT_EMISSIVE_CYAN)
        d_slot_b = sd_capsule_z(pb, 0.0, -0.258, 0.56, 0.70, 0.013)
        d, mat = op_union(d, mat, d_slot_b, MAT_EMISSIVE_CYAN)

    # Interlocking end socket flanges at x = ±half_len
    for end_s in (-1.0, 1.0):
        pe = p.copy()
        pe[..., 0] -= end_s * (half_len - 0.03)
        d_flange = sd_box_z_range(pe, 0.03, 0.24, 0.14, 0.73, r=0.008)
        d, mat = op_union(d, mat, d_flange, MAT_STEEL_MID)

    return d, mat


def sdf_wall_1x(p: np.ndarray, damage: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    d, mat = _wall_span_core(p, half_len=0.5, buttress_xs=(-0.24, 0.24))
    # Hazard warning stripe along front base lip
    p_h = p.copy()
    p_h[..., 1] -= 0.265
    d_h = sd_box_z_range(p_h, 0.34, 0.03, 0.01, 0.08, r=0.005)
    d, mat = op_union(d, mat, d_h, MAT_HAZARD)
    return _apply_damage_carve(p, d, mat, damage)


def sdf_wall_2x(p: np.ndarray, damage: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """True 2x-length wall segment with reinforced central pier (not stretched)."""
    d, mat = _wall_span_core(p, half_len=1.0, buttress_xs=(-0.72, -0.24, 0.24, 0.72))

    # Central heavy reinforced armor pier at x=0 for structural variety
    d_pier = sd_tapered_box(p, 0.16, 0.33, 0.13, 0.26, 0.02, 0.80, r=0.014)
    d, mat = op_union(d, mat, d_pier, MAT_TITANIUM)
    d_pier_cap = sd_tapered_box(p, 0.14, 0.28, 0.11, 0.23, 0.48, 0.84, r=0.014)
    d, mat = op_union(d, mat, d_pier_cap, MAT_ARMOR_WHITE)
    d_pier_node = sd_cylinder_z(p, 0.0, 0.0, 0.075, 0.82, 0.88, r=0.008)
    d, mat = op_union(d, mat, d_pier_node, MAT_COBALT)
    d_pier_glow = sd_cylinder_z(p, 0.0, 0.0, 0.04, 0.86, 0.90, r=0.005)
    d, mat = op_union(d, mat, d_pier_glow, MAT_EMISSIVE_CYAN)

    return _apply_damage_carve(p, d, mat, damage)


def sdf_corner_bastion(p: np.ndarray, damage: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """L-corner bastion connecting +X and +Y walls at tile (0,0) with higher corner pier."""
    # +X arm (from x=0 to +0.5)
    px = p.copy()
    px[..., 0] -= 0.25
    dx, mx = _wall_span_core(px, half_len=0.25, buttress_xs=(0.08,))

    # +Y arm (from y=0 to +0.5, rotated 90 deg)
    py = p.copy()
    py[..., 0], py[..., 1] = p[..., 1] - 0.25, -p[..., 0]
    dy, my = _wall_span_core(py, half_len=0.25, buttress_xs=(0.08,))

    d, mat = op_union(dx, mx, dy, my)

    # Central heavy octagonal corner bastion core (taller than walls)
    d_base = sd_oct_prism_z(p, 0.36, 0.0, 0.20, r=0.014)
    d, mat = op_union(d, mat, d_base, MAT_TITANIUM)

    d_mid = sd_oct_prism_z(p, 0.30, 0.18, 0.58, r=0.014)
    d, mat = op_union(d, mat, d_mid, MAT_COBALT)

    d_top = sd_oct_prism_z(p, 0.31, 0.54, 0.86, r=0.016)
    d, mat = op_union(d, mat, d_top, MAT_ARMOR_WHITE)

    # Vertical cyan energy core on front corner bevel
    d_glow = sd_capsule_z(p, 0.21, 0.21, 0.24, 0.80, 0.022)
    d, mat = op_union(d, mat, d_glow, MAT_EMISSIVE_CYAN)

    # Top recessed roof plate & node beacon
    d_roof = sd_oct_prism_z(p, 0.20, 0.85, 0.90, r=0.008)
    d, mat = op_union(d, mat, d_roof, MAT_STEEL_MID)
    d_ring = sd_cylinder_z(p, 0.0, 0.0, 0.085, 0.89, 0.93, r=0.006)
    d, mat = op_union(d, mat, d_ring, MAT_EMISSIVE_CYAN)

    return _apply_damage_carve(p, d, mat, damage)


def sdf_gate(p: np.ndarray, damage: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """Fortress wall gate spanning 1x along X with twin piers, hazard ramp, and cyan barrier."""
    # Two side piers at x = ±0.35
    d = np.full(p.shape[:-1], 1e4, dtype=np.float32)
    mat = np.full(p.shape[:-1], MAT_TITANIUM, dtype=np.int32)

    for sx in (-1.0, 1.0):
        pp = p.copy()
        pp[..., 0] -= sx * 0.35
        dp = sd_tapered_box(pp, 0.15, 0.31, 0.15, 0.24, 0.0, 0.84, r=0.014)
        d, mat = op_union(d, mat, dp, MAT_ARMOR_WHITE)
        dp_base = sd_tapered_box(pp, 0.15, 0.33, 0.15, 0.28, 0.0, 0.22, r=0.012)
        d, mat = op_union(d, mat, dp_base, MAT_TITANIUM)
        dp_blue = sd_box_z_range(pp, 0.11, 0.265, 0.20, 0.56, r=0.01)
        d, mat = op_union(d, mat, dp_blue, MAT_COBALT)
        # Emitter node on inner gate jamb
        pe = pp.copy()
        pe[..., 0] += sx * 0.13
        d_em = sd_capsule_z(pe, 0.0, 0.0, 0.16, 0.66, 0.018)
        d, mat = op_union(d, mat, d_em, MAT_EMISSIVE_CYAN)

    # Overhead armored lintel arch connecting both piers
    d_lintel = sd_tapered_box(p, 0.50, 0.26, 0.48, 0.22, 0.64, 0.88, r=0.015)
    d, mat = op_union(d, mat, d_lintel, MAT_ARMOR_WHITE)
    d_lintel_trim = sd_box_z_range(p, 0.30, 0.255, 0.72, 0.79, r=0.008)
    d, mat = op_union(d, mat, d_lintel_trim, MAT_COBALT)
    d_crest = sd_box_z_range(p, 0.08, 0.27, 0.70, 0.86, r=0.008)
    d, mat = op_union(d, mat, d_crest, MAT_EMISSIVE_CYAN)

    # Ground threshold ramp with hazard stripes
    d_ramp = sd_tapered_box(p, 0.24, 0.34, 0.22, 0.29, 0.0, 0.07, r=0.008)
    d, mat = op_union(d, mat, d_ramp, MAT_STEEL_MID)
    d_haz = sd_box_z_range(p, 0.20, 0.32, 0.01, 0.078, r=0.005)
    d, mat = op_union(d, mat, d_haz, MAT_HAZARD)

    # Recessed laser/energy gate slats across center
    for z_bar in (0.20, 0.34, 0.48):
        d_bar = sd_capsule_x(p, -0.22, 0.22, 0.0, z_bar, 0.016)
        d, mat = op_union(d, mat, d_bar, MAT_EMISSIVE_CYAN)

    return _apply_damage_carve(p, d, mat, damage)


def sdf_tower_core(p: np.ndarray, damage: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """Modular tower shaft (designed to sit on Foundation Base and receive a Roof Turret)."""
    d = sd_oct_prism_z(p, 0.34, 0.14, 0.24, r=0.012)
    mat = np.full(d.shape, MAT_TITANIUM, dtype=np.int32)

    # Mid cobalt core cylinder/octagon
    d_core = sd_oct_prism_z(p, 0.26, 0.22, 0.62, r=0.012)
    d, mat = op_union(d, mat, d_core, MAT_COBALT)

    # Four white corner armor fins around tower
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        c, s = math.cos(ang), math.sin(ang)
        pf = p.copy()
        pf[..., 0] = p[..., 0] * c + p[..., 1] * s - 0.24
        pf[..., 1] = -p[..., 0] * s + p[..., 1] * c
        d_fin = sd_tapered_box(pf, 0.08, 0.09, 0.055, 0.07, 0.16, 0.78, r=0.01)
        d, mat = op_union(d, mat, d_fin, MAT_ARMOR_WHITE)
        d_slit = sd_capsule_z(pf, 0.065, 0.0, 0.30, 0.64, 0.014)
        d, mat = op_union(d, mat, d_slit, MAT_EMISSIVE_CYAN)

    # Upper collar mount ring at z=0.76..0.84 (socket for modular roof/turret)
    d_ring = sd_cylinder_z(p, 0.0, 0.0, 0.25, 0.72, 0.84, r=0.012)
    d, mat = op_union(d, mat, d_ring, MAT_ARMOR_WHITE)
    d_socket = sd_cylinder_z(p, 0.0, 0.0, 0.19, 0.82, 0.86, r=0.008)
    d, mat = op_union(d, mat, d_socket, MAT_STEEL_MID)
    d_glow_ring = sd_cylinder_z(p, 0.0, 0.0, 0.255, 0.755, 0.785, r=0.004)
    d, mat = op_union(d, mat, d_glow_ring, MAT_EMISSIVE_CYAN)

    return _apply_damage_carve(p, d, mat, damage)


def sdf_roof_turret(p: np.ndarray, damage: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """Detachable modular DEUS prism/sensor turret roof mounted at z=0.84 (or standalone)."""
    # Turret swivel collar
    d = sd_cylinder_z(p, 0.0, 0.0, 0.18, 0.82, 0.90, r=0.01)
    mat = np.full(d.shape, MAT_TITANIUM, dtype=np.int32)

    # Armored white turret cowling
    d_cowl = sd_tapered_box(p, 0.19, 0.17, 0.14, 0.13, 0.89, 1.07, r=0.016)
    d, mat = op_union(d, mat, d_cowl, MAT_ARMOR_WHITE)

    # Cobalt side sensor pods
    for sy in (-1.0, 1.0):
        ps = p.copy()
        ps[..., 1] -= sy * 0.185
        d_pod = sd_box_z_range(ps, 0.11, 0.045, 0.92, 1.03, r=0.008)
        d, mat = op_union(d, mat, d_pod, MAT_COBALT)

    # Twin forward pulse emitters along +X
    for sy in (-0.06, 0.06):
        d_barrel = sd_capsule_x(p, 0.14, 0.34, sy, 0.97, 0.022)
        d, mat = op_union(d, mat, d_barrel, MAT_STEEL_MID)
        d_tip = sd_capsule_x(p, 0.32, 0.36, sy, 0.97, 0.016)
        d, mat = op_union(d, mat, d_tip, MAT_EMISSIVE_CYAN)

    # Top glowing prism core + communications mast
    d_lens = sd_cylinder_z(p, -0.02, 0.0, 0.065, 1.05, 1.11, r=0.008)
    d, mat = op_union(d, mat, d_lens, MAT_EMISSIVE_CYAN)
    d_mast = sd_capsule_z(p, -0.10, -0.08, 1.06, 1.32, 0.010)
    d, mat = op_union(d, mat, d_mast, MAT_STEEL_MID)
    d_beacon = sd_sphere(p, (-0.10, -0.08, 1.33), 0.022)
    d, mat = op_union(d, mat, d_beacon, MAT_EMISSIVE_CYAN)

    return _apply_damage_carve(p, d, mat, damage)


# ---------------------------------------------------------------------------
# Vectorized 3D Raymarcher + PBR/AO/Shadow Shader
# ---------------------------------------------------------------------------

def _rotate_xy(p: np.ndarray, dir_idx: int) -> np.ndarray:
    """Rotate local geometry by dir_idx * 90 deg in XY while keeping world sun fixed."""
    dir_idx = dir_idx % 4
    if dir_idx == 0:
        return p
    out = p.copy()
    x, y = p[..., 0], p[..., 1]
    if dir_idx == 1:  # +90 deg
        out[..., 0] = y
        out[..., 1] = -x
    elif dir_idx == 2:  # +180 deg
        out[..., 0] = -x
        out[..., 1] = -y
    elif dir_idx == 3:  # +270 deg
        out[..., 0] = -y
        out[..., 1] = x
    return out


def _eval_normals(sdf_fn: Callable[[np.ndarray], tuple[np.ndarray, np.ndarray]], pts: np.ndarray, eps: float = 0.0035) -> np.ndarray:
    """Central-difference 3D surface normals on hit points only."""
    n = np.zeros_like(pts)
    for axis in range(3):
        off = np.zeros(3, dtype=np.float32)
        off[axis] = eps
        dp, _ = sdf_fn(pts + off)
        dm, _ = sdf_fn(pts - off)
        n[..., axis] = dp - dm
    norm = np.linalg.norm(n, axis=-1, keepdims=True)
    return n / np.maximum(norm, 1e-6)


def _compute_ao(sdf_fn: Callable[[np.ndarray], tuple[np.ndarray, np.ndarray]], pts: np.ndarray, normals: np.ndarray) -> np.ndarray:
    ao = np.zeros(pts.shape[:-1], dtype=np.float32)
    weight = 0.55
    for step_d in (0.028, 0.065, 0.13, 0.24):
        sample_p = pts + normals * step_d
        d, _ = sdf_fn(sample_p)
        ao += weight * np.maximum(0.0, step_d - d) / step_d
        weight *= 0.62
    return np.clip(1.0 - ao * 0.95, 0.22, 1.0)


def _compute_soft_shadow(
    sdf_fn: Callable[[np.ndarray], tuple[np.ndarray, np.ndarray]],
    pts: np.ndarray,
    normals: np.ndarray,
    light_dir: np.ndarray,
) -> np.ndarray:
    t = np.full(pts.shape[:-1], 0.022, dtype=np.float32)
    res = np.ones(pts.shape[:-1], dtype=np.float32)
    origin = pts + normals * 0.012
    for _ in range(18):
        p = origin + t[..., None] * light_dir
        d, _ = sdf_fn(p)
        res = np.minimum(res, np.clip(10.0 * d / np.maximum(t, 0.02), 0.0, 1.0))
        t += np.clip(d, 0.018, 0.16)
    return np.clip(0.32 + 0.68 * res, 0.32, 1.0)


def _compute_edge_highlight(
    sdf_fn: Callable[[np.ndarray], tuple[np.ndarray, np.ndarray]],
    pts: np.ndarray,
    normals: np.ndarray,
) -> np.ndarray:
    """Estimate convex edges in 4 SDF taps (positive SDF at tangent offsets = convex edge)."""
    up = np.zeros_like(normals)
    up[..., 2] = 1.0
    alt = np.zeros_like(normals)
    alt[..., 0] = 1.0
    ref = np.where(np.abs(normals[..., 2:3]) > 0.9, alt, up)
    t1 = np.cross(normals, ref)
    t1 /= np.maximum(np.linalg.norm(t1, axis=-1, keepdims=True), 1e-6)
    t2 = np.cross(normals, t1)

    off_d = 0.018
    d1, _ = sdf_fn(pts + t1 * off_d)
    d2, _ = sdf_fn(pts - t1 * off_d)
    d3, _ = sdf_fn(pts + t2 * off_d)
    d4, _ = sdf_fn(pts - t2 * off_d)
    convex = np.maximum(0.0, d1) + np.maximum(0.0, d2) + np.maximum(0.0, d3) + np.maximum(0.0, d4)
    return np.clip(convex * 28.0, 0.0, 1.0)


def _ray_aabb_intersect(
    ro: np.ndarray,
    ray_dir: np.ndarray,
    bmin: tuple[float, float, float],
    bmax: tuple[float, float, float],
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Analytical slab intersection so rays start right at AABB entry and stop at exit."""
    inv_d = np.where(np.abs(ray_dir) > 1e-6, 1.0 / np.where(np.abs(ray_dir) > 1e-6, ray_dir, 1.0), 1e6)
    bmin_a = np.array(bmin, dtype=np.float32)
    bmax_a = np.array(bmax, dtype=np.float32)

    t1 = (bmin_a[None, None, :] - ro) * inv_d[None, None, :]
    t2 = (bmax_a[None, None, :] - ro) * inv_d[None, None, :]

    # Handle ray components parallel to an axis (|ray_dir| <= 1e-6)
    parallel = np.abs(ray_dir) <= 1e-6
    for ax in range(3):
        if parallel[ax]:
            inside_ax = (ro[..., ax] >= bmin_a[ax]) & (ro[..., ax] <= bmax_a[ax])
            t1[..., ax] = np.where(inside_ax, -1e6, 1e6)
            t2[..., ax] = np.where(inside_ax, 1e6, -1e6)

    tmin = np.max(np.minimum(t1, t2), axis=-1)
    tmax = np.min(np.maximum(t1, t2), axis=-1)
    hits_box = (tmax >= np.maximum(tmin, 0.0))
    return hits_box, np.maximum(tmin, 0.0), tmax


def render_module(
    raw_sdf_fn: Callable[[np.ndarray], tuple[np.ndarray, np.ndarray]],
    dir_idx: int = 0,
    proj: str = "iso",
    light_variant: str = "cyan",
    damage: float = 0.0,
    ground_shadow: bool = True,
    bbox_xy: float = 0.68,
    bbox_z: tuple[float, float] = (-0.04, 1.45),
) -> dict[str, Image.Image]:
    """Render lit RGBA, Normal Map, and Emissive Mask for a modular 3D SDF asset."""
    w = h = RENDER_SIZE
    scale = float(SS)

    def rotated_sdf(p_world: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        return raw_sdf_fn(_rotate_xy(p_world, dir_idx))

    # Pixel coordinates centered at anchor
    xs = (np.arange(w, dtype=np.float32) + 0.5) - (w * 0.5)
    if proj == "iso":
        anchor_y = h * ISO_ANCHOR_Y_FRAC
        ys = (np.arange(h, dtype=np.float32) + 0.5) - anchor_y
        sx, sy = np.meshgrid(xs / scale, ys / scale)
        x0 = 0.5 * (sx / ISO_TILE_HALF_W + sy / ISO_TILE_HALF_H)
        y0 = 0.5 * (sy / ISO_TILE_HALF_H - sx / ISO_TILE_HALF_W)
        z0 = np.zeros_like(x0)

        ray_dir = np.array([-1.0, -1.0, -(ISO_TILE_HALF_W / ISO_Z_SCALE)], dtype=np.float32)
        ray_dir /= np.linalg.norm(ray_dir)
        light_dir = np.array([-0.32, 0.86, 1.05], dtype=np.float32)
        light_dir /= np.linalg.norm(light_dir)
    else:  # Horizontal 2.5D side-stage
        anchor_y = h * HORIZ_ANCHOR_Y_FRAC
        ys = (np.arange(h, dtype=np.float32) + 0.5) - anchor_y
        sx, sy = np.meshgrid(xs / scale, ys / scale)
        sin_t = math.sin(HORIZ_TILT_RAD)
        cos_t = math.cos(HORIZ_TILT_RAD)
        x0 = sx / HORIZ_SCALE
        y0 = sy / (HORIZ_SCALE * sin_t)
        z0 = np.zeros_like(x0)

        ray_dir = np.array([0.0, -cos_t, -sin_t], dtype=np.float32)
        ray_dir /= np.linalg.norm(ray_dir)
        light_dir = np.array([-0.58, 0.55, 1.02], dtype=np.float32)
        light_dir /= np.linalg.norm(light_dir)

    p_ground = np.stack([x0, y0, z0], axis=-1)
    t_start_dist = 3.2
    ro_all = p_ground - t_start_dist * ray_dir[None, None, :]

    # Tight AABB clip in world space
    cand_mask, t_near, t_far = _ray_aabb_intersect(
        ro_all,
        ray_dir,
        (-bbox_xy, -bbox_xy, bbox_z[0]),
        (bbox_xy, bbox_xy, bbox_z[1]),
    )

    cand_idx = np.flatnonzero(cand_mask.ravel())
    ro_flat = ro_all.reshape(-1, 3)[cand_idx]
    t = t_near.ravel()[cand_idx].astype(np.float32)
    t_max_arr = t_far.ravel()[cand_idx].astype(np.float32)
    hit = np.zeros(len(cand_idx), dtype=bool)
    hit_mat = np.zeros(len(cand_idx), dtype=np.int32)

    active = np.arange(len(cand_idx))
    for _ in range(44):
        if len(active) == 0:
            break
        pts = ro_flat[active] + t[active, None] * ray_dir[None, :]
        d, m = rotated_sdf(pts)
        newly_hit = d < 0.0028
        if np.any(newly_hit):
            h_idx = active[newly_hit]
            hit[h_idx] = True
            hit_mat[h_idx] = m[newly_hit]

        t[active] += np.maximum(d * 0.96, 0.003)
        keep = (~newly_hit) & (t[active] <= t_max_arr[active])
        active = active[keep]

    lit_rgba = np.zeros((h * w, 4), dtype=np.float32)
    normal_rgba = np.zeros((h * w, 4), dtype=np.float32)
    emissive_rgba = np.zeros((h * w, 4), dtype=np.float32)

    # Soft ground contact shadow under z=0 footprint
    if ground_shadow:
        g_pts = p_ground.reshape(-1, 3)[cand_idx]
        d_foot, _ = rotated_sdf(g_pts + np.array([0.0, 0.0, 0.05], dtype=np.float32))
        shadow_falloff = np.exp(-np.maximum(d_foot, 0.0) * 14.0) * 0.52
        lit_rgba[cand_idx, 0] = 6.0
        lit_rgba[cand_idx, 1] = 14.0
        lit_rgba[cand_idx, 2] = 28.0
        lit_rgba[cand_idx, 3] = shadow_falloff * 255.0

    hit_global = cand_idx[hit]
    if len(hit_global) > 0:
        pts_hit = ro_flat[hit] + t[hit, None] * ray_dir[None, :]
        mats = hit_mat[hit]
        p_local = _rotate_xy(pts_hit, dir_idx)

        n_world = _eval_normals(rotated_sdf, pts_hit)
        ao = _compute_ao(rotated_sdf, pts_hit, n_world)
        shadow = _compute_soft_shadow(rotated_sdf, pts_hit, n_world, light_dir)
        edge_hl = _compute_edge_highlight(rotated_sdf, pts_hit, n_world)

        # Micro-surface panel seams & brushed grain in local object space
        seam_x = np.abs(np.mod(p_local[..., 0] + 0.11, 0.22) - 0.11)
        seam_z = np.abs(np.mod(p_local[..., 2] + 0.09, 0.18) - 0.09)
        seam_y = np.abs(np.mod(p_local[..., 1] + 0.11, 0.22) - 0.11)
        min_seam = np.minimum(seam_x, np.minimum(seam_z, seam_y))
        is_seam = (min_seam < 0.0055) & ((mats == MAT_ARMOR_WHITE) | (mats == MAT_COBALT))

        grain = (_hash_noise3(p_local * 3.2) - 0.5) * 12.0

        # Base albedo palette (DEUS identity)
        albedo = np.zeros((len(hit_global), 3), dtype=np.float32)
        roughness = np.full(len(hit_global), 0.45, dtype=np.float32)

        m_tit = mats == MAT_TITANIUM
        albedo[m_tit] = np.array([34.0, 46.0, 64.0])
        roughness[m_tit] = 0.52

        m_wh = mats == MAT_ARMOR_WHITE
        albedo[m_wh] = np.array([218.0, 228.0, 238.0])
        roughness[m_wh] = 0.36

        m_cb = mats == MAT_COBALT
        albedo[m_cb] = np.array([26.0, 92.0, 186.0])
        roughness[m_cb] = 0.32

        m_st = mats == MAT_STEEL_MID
        albedo[m_st] = np.array([102.0, 118.0, 138.0])
        roughness[m_st] = 0.40

        m_hz = mats == MAT_HAZARD
        stripe = np.sin((p_local[m_hz, 0] + p_local[m_hz, 1]) * 52.0) > 0.0
        haz_col = np.where(
            stripe[:, None],
            np.array([[232.0, 174.0, 40.0]], dtype=np.float32),
            np.array([[26.0, 34.0, 46.0]], dtype=np.float32),
        )
        albedo[m_hz] = haz_col

        m_dmg = mats == MAT_DAMAGE_SCORCH
        albedo[m_dmg] = np.array([22.0, 25.0, 32.0])
        roughness[m_dmg] = 0.85

        if light_variant == "amber":
            emissive_rgb = np.array([255.0, 185.0, 52.0], dtype=np.float32)
            emissive_core = np.array([255.0, 240.0, 185.0], dtype=np.float32)
            emissive_mult = 1.0
        elif light_variant == "standby":
            emissive_rgb = np.array([45.0, 95.0, 145.0], dtype=np.float32)
            emissive_core = np.array([80.0, 140.0, 185.0], dtype=np.float32)
            emissive_mult = 0.28
        else:  # default DEUS cyan
            emissive_rgb = np.array([45.0, 215.0, 255.0], dtype=np.float32)
            emissive_core = np.array([210.0, 252.0, 255.0], dtype=np.float32)
            emissive_mult = 1.0

        m_em = mats == MAT_EMISSIVE_CYAN
        albedo[m_em] = emissive_rgb

        # Add surface panel seam darkening + micro grain + damage surface scratches
        albedo = np.clip(albedo + grain[:, None], 0.0, 255.0)
        albedo[is_seam] *= 0.62

        if damage > 0.0:
            cracks = _hash_noise3(p_local * 1.45)
            crack_line = np.abs(cracks - 0.5) < (0.018 * damage)
            scorch = (_hash_noise3(p_local * 0.7) > (0.76 - 0.14 * damage)) & (~m_em)
            albedo[scorch] *= 0.52
            albedo[crack_line & (~m_em)] = np.array([15.0, 18.0, 24.0])

        # PBR-like direct + ambient + specular + rim + edge highlight
        view_dir = -ray_dir
        half_vec = light_dir + view_dir
        half_vec /= np.linalg.norm(half_vec)

        ndotl = np.clip(np.sum(n_world * light_dir[None, :], axis=-1), 0.0, 1.0)
        ndoth = np.clip(np.sum(n_world * half_vec[None, :], axis=-1), 0.0, 1.0)
        ndotv = np.clip(np.sum(n_world * view_dir[None, :], axis=-1), 0.0, 1.0)

        spec_pow = np.where(m_cb | m_wh, 28.0, 16.0)
        spec = (ndoth ** spec_pow) * shadow * (1.0 - roughness) * 0.65
        rim = ((1.0 - ndotv) ** 2.6) * 0.22

        # Cool sky ambient + subtle warm/blue bounce
        sky_amb = 0.24 + 0.14 * np.clip(n_world[..., 2] * 0.5 + 0.5, 0.0, 1.0)
        direct = ndotl * shadow * 0.88
        shade = (sky_amb[:, None] * np.array([[0.82, 0.90, 1.08]], dtype=np.float32) + direct[:, None]) * ao[:, None]

        lit_rgb = albedo * shade
        # Specular + edge bevel highlight + cool rim
        spec_tint = np.where(m_cb[:, None], np.array([[135.0, 195.0, 255.0]]), np.array([[235.0, 245.0, 255.0]]))
        lit_rgb += spec_tint * spec[:, None]
        lit_rgb += np.array([175.0, 215.0, 255.0])[None, :] * (edge_hl * (0.16 + 0.22 * ndotl) * ao)[:, None]
        lit_rgb += np.array([50.0, 140.0, 220.0])[None, :] * (rim * ao)[:, None]

        # Emissive self-illumination override + subtle local cyan bounce on neighbors
        fresnel_em = np.clip(0.45 + 0.55 * ndotv, 0.0, 1.0)
        lit_rgb[m_em] = (
            emissive_rgb * (1.0 - fresnel_em[m_em, None] * 0.5)
            + emissive_core * (fresnel_em[m_em, None] * 0.5)
        ) * emissive_mult

        lit_rgba[hit_global, :3] = np.clip(lit_rgb, 0.0, 255.0)
        lit_rgba[hit_global, 3] = 255.0

        # Normal map in screen-aligned tangent basis (R=+right, G=+up, B=+towards camera)
        if proj == "iso":
            cam_right = np.array([1.0, -1.0, 0.0], dtype=np.float32)
        else:
            cam_right = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        cam_right /= np.linalg.norm(cam_right)
        cam_up = np.cross(cam_right, -ray_dir)
        cam_up /= np.linalg.norm(cam_up)
        cam_fwd = -ray_dir

        nx = np.sum(n_world * cam_right[None, :], axis=-1)
        ny = np.sum(n_world * cam_up[None, :], axis=-1)
        nz = np.sum(n_world * cam_fwd[None, :], axis=-1)
        normal_rgba[hit_global, 0] = np.clip((nx * 0.5 + 0.5) * 255.0, 0.0, 255.0)
        normal_rgba[hit_global, 1] = np.clip((ny * 0.5 + 0.5) * 255.0, 0.0, 255.0)
        normal_rgba[hit_global, 2] = np.clip((nz * 0.5 + 0.5) * 255.0, 0.0, 255.0)
        normal_rgba[hit_global, 3] = 255.0

        # Isolated Emissive Mask
        emissive_rgba[hit_global[m_em], :3] = np.clip(emissive_rgb * emissive_mult, 0.0, 255.0)
        emissive_rgba[hit_global[m_em], 3] = 255.0

    def to_pil(buf: np.ndarray) -> Image.Image:
        arr = buf.reshape(h, w, 4).astype(np.uint8)
        img = Image.fromarray(arr, mode="RGBA")
        return img.resize((OUT_SIZE, OUT_SIZE), Image.Resampling.LANCZOS)

    return {
        "lit": to_pil(lit_rgba),
        "normal": to_pil(normal_rgba),
        "emissive": to_pil(emissive_rgba),
    }


# ---------------------------------------------------------------------------
# Procedural NumPy Audio SFX Prototype (Module Lock + Shield/Armor Deflection)
# ---------------------------------------------------------------------------

def _write_wav_stereo(path: Path, left: np.ndarray, right: np.ndarray, sr: int = 44100) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))), 1e-6)
    scale = 0.88 / peak
    l16 = np.clip(left * scale, -1.0, 1.0)
    r16 = np.clip(right * scale, -1.0, 1.0)
    interleaved = np.column_stack((l16, r16)).ravel()
    pcm = (interleaved * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def generate_sfx_samples() -> list[Path]:
    sr = 44100
    rng = np.random.default_rng(2026)
    saved: list[Path] = []

    # 1. DEUS Module Magnetic Snap & Pneumatic Lock (0.62s)
    dur1 = 0.62
    n1 = int(sr * dur1)
    t1 = np.linspace(0.0, dur1, n1, endpoint=False)

    # Heavy hydraulic sub-thump (165Hz -> 48Hz)
    f_sub = 48.0 + 120.0 * np.exp(-t1 * 28.0)
    phase_sub = np.cumsum(2.0 * np.pi * f_sub / sr)
    thump = np.sin(phase_sub) * np.exp(-t1 * 12.0)

    # Metallic latch modal clang at t=0.055s
    t_latch = np.maximum(0.0, t1 - 0.055)
    latch_mask = (t1 >= 0.055).astype(np.float64)
    modes = [(540.0, 1.0, 18.0), (1185.0, 0.65, 24.0), (1960.0, 0.45, 32.0), (3120.0, 0.28, 45.0)]
    clang = np.zeros(n1)
    for freq, amp, dec in modes:
        clang += amp * np.sin(2.0 * np.pi * freq * t_latch) * np.exp(-t_latch * dec)
    clang *= latch_mask

    # Pneumatic hiss burst
    noise = rng.normal(0.0, 1.0, n1)
    hiss = np.convolve(noise, np.array([0.25, -0.5, 0.25]), mode="same")
    hiss *= np.exp(-np.maximum(0.0, t1 - 0.02) * 24.0) * 0.35

    # Clean DEUS energy lock chime at t=0.14s (C5 -> G5 harmonic)
    t_chime = np.maximum(0.0, t1 - 0.14)
    chime_mask = (t1 >= 0.14).astype(np.float64)
    chime = (
        0.5 * np.sin(2.0 * np.pi * 523.25 * t_chime)
        + 0.38 * np.sin(2.0 * np.pi * 783.99 * t_chime)
        + 0.18 * np.sin(2.0 * np.pi * 1567.98 * t_chime)
    ) * np.exp(-t_chime * 9.5) * chime_mask * 0.42

    mono1 = np.tanh((thump * 0.85 + clang * 0.55 + hiss + chime) * 1.25)
    delay = int(0.0012 * sr)
    left1 = mono1.copy()
    right1 = np.roll(mono1, delay) * 0.94
    right1[:delay] = 0.0
    p1 = SFX_DIR / "sfx_deus_module_lock.wav"
    _write_wav_stereo(p1, left1, right1, sr)
    saved.append(p1)

    # 2. DEUS Wall Armor + Cyan Shield Deflection (0.55s)
    dur2 = 0.55
    n2 = int(sr * dur2)
    t2 = np.linspace(0.0, dur2, n2, endpoint=False)
    # Modal steel plate resonance
    plate = np.zeros(n2)
    for freq, amp, dec in [(290.0, 0.9, 14.0), (635.0, 0.7, 19.0), (1410.0, 0.45, 26.0), (2680.0, 0.30, 38.0)]:
        plate += amp * np.sin(2.0 * np.pi * freq * t2 + 0.5 * np.sin(2.0 * np.pi * 38.0 * t2)) * np.exp(-t2 * dec)
    # Energy shield deflection shimmer (FM sweep)
    f_sh = 1480.0 * np.exp(-t2 * 3.8) + 260.0
    ph_sh = np.cumsum(2.0 * np.pi * f_sh / sr)
    shield = np.sin(ph_sh + 1.4 * np.sin(2.0 * np.pi * 190.0 * t2) * np.exp(-t2 * 8.0)) * np.exp(-t2 * 7.5) * 0.55
    mono2 = np.tanh((plate * 0.65 + shield) * 1.2)
    left2 = mono2.copy()
    right2 = np.roll(mono2, int(0.0016 * sr))
    p2 = SFX_DIR / "sfx_deus_armor_deflect.wav"
    _write_wav_stereo(p2, left2, right2, sr)
    saved.append(p2)
    return saved


# ---------------------------------------------------------------------------
# Contact Sheets & Live Modular Assembly Preview
# ---------------------------------------------------------------------------

def _paste_anchored(canvas: Image.Image, sprite: Image.Image, anchor_x: int, anchor_y: int) -> None:
    top_left_x = int(round(anchor_x - OUT_SIZE * 0.5))
    top_left_y = int(round(anchor_y - OUT_SIZE * ISO_ANCHOR_Y_FRAC))
    canvas.alpha_composite(sprite, (top_left_x, top_left_y))


def build_kit_and_castle_preview(parts: dict[str, Image.Image]) -> Image.Image:
    sheet = Image.new("RGBA", (1480, 920), (8, 16, 30, 255))
    draw = ImageDraw.Draw(sheet)

    # Subtle grid background
    for gx in range(0, 1480, 40):
        draw.line((gx, 0, gx, 920), fill=(18, 34, 58, 255), width=1)
    for gy in range(0, 920, 40):
        draw.line((0, gy, 1480, gy), fill=(18, 34, 58, 255), width=1)

    draw.text((28, 20), "DEUS MODULAR FORTRESS PROTOTYPE (NUMPY 3D SDF) - SEPARATE PARTS", fill=(165, 225, 255, 255))

    cards = [
        ("1. FOUNDATION BASE", parts["base"]),
        ("2. WALL 1X (DIR 0)", parts["wall_1x_dir0"]),
        ("3. WALL 2X (EXTENDED)", parts["wall_2x_dir0"]),
        ("4. CORNER BASTION", parts["corner_dir0"]),
        ("5. FORTIFIED GATE", parts["gate_dir0"]),
        ("6. TOWER CORE + CAP", None),
    ]
    for idx, (label, img) in enumerate(cards):
        col = idx % 3
        row = idx // 3
        bx = 30 + col * 245
        by = 54 + row * 250
        draw.rounded_rectangle((bx, by, bx + 228, by + 232), radius=10, fill=(13, 25, 45, 255), outline=(42, 92, 145, 255))
        if img is not None:
            sheet.alpha_composite(img.resize((208, 208), Image.Resampling.LANCZOS), (bx + 10, by + 4))
        else:
            # Show separated base + tower core + turret cap exploded vertically
            sheet.alpha_composite(parts["tower_core"].resize((160, 160), Image.Resampling.LANCZOS), (bx + 34, by + 54))
            sheet.alpha_composite(parts["roof_turret"].resize((160, 160), Image.Resampling.LANCZOS), (bx + 34, by - 4))
        draw.text((bx + 14, by + 210), label, fill=(215, 238, 255, 255))

    # Right half: Live Assembled Castle snapped directly from the modular PNGs
    ax0, ay0 = 1090, 320
    draw.rounded_rectangle((775, 54, 1450, 885), radius=12, fill=(10, 21, 39, 255), outline=(48, 175, 235, 255), width=2)
    draw.text((800, 72), "LIVE Y-SORTED ASSEMBLY FROM SEPARATE PNG MODULES", fill=(115, 230, 255, 255))

    # Draw subtle isometric grid floor under assembled castle
    for gx in range(-1, 4):
        for gy in range(-1, 4):
            cx = ax0 + (gx - gy) * int(ISO_TILE_HALF_W)
            cy = ay0 + (gx + gy) * int(ISO_TILE_HALF_H)
            pts = [
                (cx, cy - int(ISO_TILE_HALF_H)),
                (cx + int(ISO_TILE_HALF_W), cy),
                (cx, cy + int(ISO_TILE_HALF_H)),
                (cx - int(ISO_TILE_HALF_W), cy),
            ]
            draw.polygon(pts, outline=(28, 62, 98, 255))

    # Y-sorted placement list: (gx + gy, gx, gy, sprite_key)
    placements = [
        # Back corner (0, 0) & back-right wall (1, 0) & back-left wall (0, 1)
        (0, 0.0, 0.0, "corner_dir0"),
        (1, 1.0, 0.0, "wall_1x_dir0"),
        (1, 0.0, 1.0, "wall_1x_dir1"),
        # Right corner (2, 0) & Tower keep inside courtyard (1, 1)
        (2, 2.0, 0.0, "corner_dir1"),
        (2, 1.0, 1.0, "base"),
        (2, 1.0, 1.0, "tower_core"),
        (2, 1.0, 1.0, "roof_turret"),
        # Front-left corner (0, 2) & right wall (2, 1)
        (2, 0.0, 2.0, "corner_dir3"),
        (3, 2.0, 1.0, "wall_1x_dir1"),
        # Front wall with gate (1, 2) and front-right corner (2, 2)
        (3, 1.0, 2.0, "gate_dir0"),
        (4, 2.0, 2.0, "corner_dir2"),
    ]
    placements.sort(key=lambda item: (item[0], item[1]))
    for _, gx, gy, key in placements:
        px = ax0 + int((gx - gy) * ISO_TILE_HALF_W)
        py = ay0 + int((gx + gy) * ISO_TILE_HALF_H)
        _paste_anchored(sheet, parts[key], px, py)

    # Separate Foundation + Tower + Roof preview on bottom-left
    draw.rounded_rectangle((30, 565, 745, 885), radius=10, fill=(13, 25, 45, 255), outline=(42, 92, 145, 255))
    draw.text((48, 580), "STACKABLE ARCHITECTURE: FOUNDATION + TOWER CORE + DETACHABLE ROOF", fill=(165, 225, 255, 255))
    sheet.alpha_composite(parts["base"], (65, 620))
    draw.text((145, 852), "BASE", fill=(210, 232, 255, 255))
    sheet.alpha_composite(parts["tower_core"], (275, 620))
    draw.text((345, 852), "TOWER CORE", fill=(210, 232, 255, 255))
    sheet.alpha_composite(parts["roof_turret"], (485, 620))
    draw.text((545, 852), "ROOF TURRET", fill=(210, 232, 255, 255))

    return sheet


def build_directions_horiz_states_preview(samples: dict[str, Image.Image]) -> Image.Image:
    sheet = Image.new("RGBA", (1240, 880), (8, 16, 30, 255))
    draw = ImageDraw.Draw(sheet)

    draw.text((28, 18), "EXTENSIBILITY DEMO: 4 TRUE-LIT DIRECTIONS + HORIZONTAL 2.5D + MAPS & DAMAGE", fill=(165, 225, 255, 255))

    # Row 1: 4 Directions with fixed top-left sun
    row1 = [
        ("CORNER DIR 0 (0 deg)", samples["corner_dir0"]),
        ("CORNER DIR 1 (90 deg)", samples["corner_dir1"]),
        ("CORNER DIR 2 (180 deg)", samples["corner_dir2"]),
        ("CORNER DIR 3 (270 deg)", samples["corner_dir3"]),
    ]
    for i, (lbl, img) in enumerate(row1):
        x = 30 + i * 295
        y = 50
        draw.rounded_rectangle((x, y, x + 275, y + 250), radius=8, fill=(13, 25, 45, 255), outline=(42, 92, 145, 255))
        sheet.alpha_composite(img, (x + 10, y - 5))
        draw.text((x + 48, y + 228), lbl, fill=(210, 232, 255, 255))

    # Row 2: Horizontal 2.5D Side-Stage perspective
    row2 = [
        ("HORIZ 2.5D WALL 1X", samples["horiz_wall_1x"]),
        ("HORIZ 2.5D WALL 2X", samples["horiz_wall_2x"]),
        ("HORIZ 2.5D GATE", samples["horiz_gate"]),
        ("HORIZ 2.5D TOWER+CAP", samples["horiz_tower"]),
    ]
    for i, (lbl, img) in enumerate(row2):
        x = 30 + i * 295
        y = 320
        draw.rounded_rectangle((x, y, x + 275, y + 250), radius=8, fill=(13, 25, 45, 255), outline=(42, 92, 145, 255))
        sheet.alpha_composite(img, (x + 10, y - 5))
        draw.text((x + 50, y + 228), lbl, fill=(210, 232, 255, 255))

    # Row 3: Maps & Gameplay States
    row3 = [
        ("NORMAL MAP (GODOT 2D LIGHT)", samples["wall_normal"]),
        ("EMISSIVE MASK (ISOLATED)", samples["wall_emissive"]),
        ("DYNAMIC LIGHT (AMBER ALERT)", samples["wall_amber"]),
        ("DAMAGE / DESYNC (3D CARVED)", samples["wall_damaged"]),
    ]
    for i, (lbl, img) in enumerate(row3):
        x = 30 + i * 295
        y = 590
        draw.rounded_rectangle((x, y, x + 275, y + 255), radius=8, fill=(13, 25, 45, 255), outline=(42, 92, 145, 255))
        sheet.alpha_composite(img, (x + 10, y - 5))
        draw.text((x + 30, y + 232), lbl, fill=(210, 232, 255, 255))

    return sheet


def main() -> int:
    t0 = time.perf_counter()
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    parts: dict[str, Image.Image] = {}
    extra: dict[str, Image.Image] = {}

    # 1. Core Isometric Modular Pieces
    print("Rendering modular isometric pieces...")
    parts["base"] = render_module(lambda p: sdf_foundation_base(p), dir_idx=0)["lit"]
    parts["wall_1x_dir0"] = render_module(lambda p: sdf_wall_1x(p), dir_idx=0)["lit"]
    parts["wall_1x_dir1"] = render_module(lambda p: sdf_wall_1x(p), dir_idx=1)["lit"]
    parts["wall_2x_dir0"] = render_module(lambda p: sdf_wall_2x(p), dir_idx=0, bbox_xy=1.15)["lit"]
    parts["gate_dir0"] = render_module(lambda p: sdf_gate(p), dir_idx=0)["lit"]
    parts["tower_core"] = render_module(lambda p: sdf_tower_core(p), dir_idx=0, ground_shadow=False)["lit"]
    parts["roof_turret"] = render_module(lambda p: sdf_roof_turret(p), dir_idx=0, ground_shadow=False)["lit"]

    for d_idx in range(4):
        key = f"corner_dir{d_idx}"
        res = render_module(lambda p: sdf_corner_bastion(p), dir_idx=d_idx)
        parts[key] = res["lit"]
        extra[key] = res["lit"]

    # 2. Horizontal 2.5D Variants
    print("Rendering horizontal 2.5D variants...")
    extra["horiz_wall_1x"] = render_module(lambda p: sdf_wall_1x(p), proj="horiz")["lit"]
    extra["horiz_wall_2x"] = render_module(lambda p: sdf_wall_2x(p), proj="horiz", bbox_xy=1.15)["lit"]
    extra["horiz_gate"] = render_module(lambda p: sdf_gate(p), proj="horiz")["lit"]

    def sdf_full_tower(p: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        d1, m1 = sdf_foundation_base(p, 0.44, 0.44)
        d2, m2 = sdf_tower_core(p)
        d3, m3 = sdf_roof_turret(p)
        d, m = op_union(d1, m1, d2, m2)
        return op_union(d, m, d3, m3)

    extra["horiz_tower"] = render_module(sdf_full_tower, proj="horiz")["lit"]

    # 3. Technical Maps & Damage/State Variants on Wall 1x
    print("Rendering normal, emissive, amber, and damaged variants...")
    wall_maps = render_module(lambda p: sdf_wall_1x(p), dir_idx=0)
    extra["wall_normal"] = wall_maps["normal"]
    extra["wall_emissive"] = wall_maps["emissive"]
    extra["wall_amber"] = render_module(lambda p: sdf_wall_1x(p), dir_idx=0, light_variant="amber")["lit"]
    extra["wall_damaged"] = render_module(lambda p: sdf_wall_1x(p, damage=0.85), dir_idx=0, light_variant="standby")["lit"]

    # Save individual transparent PNGs
    for name, img in {**parts, **extra}.items():
        out_path = OUT_DIR / f"deus_proto_{name}.png"
        img.save(out_path, "PNG")

    # Save visual preview sheets
    sheet1 = build_kit_and_castle_preview(parts)
    p_sheet1 = OUT_DIR / "preview_01_modular_kit_and_castle.png"
    sheet1.save(p_sheet1, "PNG")

    sheet2 = build_directions_horiz_states_preview(extra)
    p_sheet2 = OUT_DIR / "preview_02_directions_horizontal_states.png"
    sheet2.save(p_sheet2, "PNG")

    # Save audio SFX samples
    sfx_paths = generate_sfx_samples()

    elapsed = time.perf_counter() - t0
    print(f"Done in {elapsed:.2f}s:")
    print(f"  - {p_sheet1}")
    print(f"  - {p_sheet2}")
    for sp in sfx_paths:
        print(f"  - {sp}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
