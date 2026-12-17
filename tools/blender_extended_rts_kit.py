"""Blender 5.3 bpy generator for Dune 2000 / Red Alert style Extended 3/4 Oblique RTS Kit.

Reuses shared DEUS/Park mesh & material helpers from blender_deus_modular_kit.py
and adds:
  - Seamless rectangular ground & road/energy-lane tiles (128x96 tile unit)
  - Rectangular-grid modular fortress walls (1x H, 2x H, 1x V, 4 corners, gate, tower + turret)
  - Train cars & kids amusement park rides rendered in consistent 3/4 oblique RTS projection
  - 4 true-lit orientations (East/North/West/South), Normal & Emissive passes, and .blend archive.
"""

from __future__ import annotations

import json
import math
import sys
import time
from pathlib import Path
from typing import Any

import bmesh
import bpy
from mathutils import Vector

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import blender_deus_modular_kit as kit  # noqa: E402
import blender_render_blend as rb  # noqa: E402


# ---------------------------------------------------------------------------
# Seamless Rectangular Ground Tiles (oversized to 1.08 for clean 128x96 crop)
# ---------------------------------------------------------------------------

def build_ground_titanium(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Seamless dark titanium tactical terrain tile."""
    kit.add_box(col, "TilePlate", (0.0, 0.0, -0.02), (1.10, 1.10, 0.04), m["titanium"], bevel=0.0)
    # Recessed modular floor panel lines periodic on 0.5 / 1.0 boundaries
    for sx in (-0.25, 0.25):
        for sy in (-0.25, 0.25):
            kit.add_box(col, f"SubPanel_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.002), (0.46, 0.46, 0.004), m["plaza_deck"], bevel=0.002)
            kit.add_cylinder(col, f"Rivet_{sx:+.2f}_{sy:+.2f}", (sx + 0.18, sy + 0.18, 0.005), 0.012, 0.004, m["steel"], segments=10, bevel=0.001)


def build_ground_road_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Seamless horizontal E-W tactical highway / cyan conduit road tile."""
    kit.add_box(col, "RoadBase", (0.0, 0.0, -0.02), (1.10, 1.10, 0.04), m["titanium"], bevel=0.0)
    kit.add_box(col, "RoadLane", (0.0, 0.0, 0.003), (1.10, 0.58, 0.006), m["steel"], bevel=0.002)
    for sy in (-0.28, 0.28):
        kit.add_box(col, f"Curb_{sy:+.2f}", (0.0, sy, 0.012), (1.10, 0.05, 0.02), m["cobalt"], bevel=0.004)
        kit.add_box(col, f"GlowTrim_{sy:+.2f}", (0.0, sy * 0.84, 0.007), (1.10, 0.018, 0.006), m["emissive_cyan"], bevel=0.001)
    # Subtle dashed center markings
    for dx in (-0.26, 0.26):
        kit.add_box(col, f"Dash_{dx:+.2f}", (dx, 0.0, 0.007), (0.24, 0.028, 0.004), m["amber"], bevel=0.001)


def build_ground_plaza(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Seamless amusement/base steel-slate plaza tile."""
    kit.add_box(col, "PlazaBase", (0.0, 0.0, -0.02), (1.10, 1.10, 0.04), m["plaza_deck"], bevel=0.0)
    for sx in (-0.25, 0.25):
        for sy in (-0.25, 0.25):
            kit.add_box(col, f"Paver_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.004), (0.45, 0.45, 0.008), m["steel"], bevel=0.003)
    kit.add_box(col, "CenterCrossX", (0.0, 0.0, 0.009), (0.96, 0.025, 0.004), m["sky_cyan"], bevel=0.001)
    kit.add_box(col, "CenterCrossY", (0.0, 0.0, 0.009), (0.025, 0.96, 0.004), m["sky_cyan"], bevel=0.001)


# ---------------------------------------------------------------------------
# Modular Rectangular-Grid DEUS Fortress Kit (Snaps cleanly at x/y = ±0.5)
# ---------------------------------------------------------------------------

def _build_wall_span(
    col: bpy.types.Collection,
    m: dict[str, bpy.types.Material],
    half_len: float,
    buttress_xs: tuple[float, ...],
) -> None:
    """Shared rectangular-grid wall span along X so 1x, 2x, V, and corners match flush."""
    full_len = half_len * 2.0
    # Stepped dark titanium base
    kit.add_box(col, "WallFoot", (0.0, 0.0, 0.075), (full_len, 0.50, 0.15), m["titanium"], bevel=0.01, taper_top=0.92)
    # Lower core & cobalt side skirts
    kit.add_box(col, "WallCore", (0.0, 0.0, 0.34), (full_len, 0.36, 0.40), m["titanium"], bevel=0.008)
    kit.add_box(col, "WallCobalt", (0.0, 0.0, 0.27), (full_len - 0.02, 0.41, 0.24), m["cobalt"], bevel=0.008, taper_top=0.94)
    # Recessed cyan conduit strip
    kit.add_box(col, "WallConduit", (0.0, 0.0, 0.43), (full_len - 0.01, 0.38, 0.036), m["emissive_cyan"], bevel=0.002)
    # Upper white chamfered parapet & recessed steel catwalk
    kit.add_box(col, "WallParapet", (0.0, 0.0, 0.59), (full_len, 0.40, 0.20), m["white"], bevel=0.014, taper_top=0.92)
    kit.add_box(col, "WallCatwalk", (0.0, 0.0, 0.695), (full_len - 0.02, 0.19, 0.022), m["steel"], bevel=0.004)

    for idx, bx in enumerate(buttress_xs):
        kit.add_box(col, f"RibWhite_{idx}", (bx, 0.0, 0.46), (0.14, 0.46, 0.56), m["white"], bevel=0.01, taper_top=0.88)
        kit.add_box(col, f"RibCobalt_{idx}", (bx, 0.0, 0.32), (0.095, 0.48, 0.32), m["cobalt"], bevel=0.008, taper_top=0.90)
        kit.add_box(col, f"RibSlot_{idx}", (bx, 0.0, 0.59), (0.03, 0.45, 0.12), m["emissive_cyan"], bevel=0.003)

    for sx in (-1.0, 1.0):
        kit.add_box(col, f"Socket_{sx:+.0f}", (sx * (half_len - 0.025), 0.0, 0.40), (0.05, 0.40, 0.56), m["steel"], bevel=0.006)


def build_wall_h_1x(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _build_wall_span(col, m, half_len=0.5, buttress_xs=(-0.24, 0.24))
    kit.add_box(col, "WallHazardLip", (0.0, -0.255, 0.04), (0.62, 0.03, 0.06), m["amber"], bevel=0.004)


def build_wall_h_2x(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _build_wall_span(col, m, half_len=1.0, buttress_xs=(-0.74, -0.25, 0.25, 0.74))
    # Central heavy bastion pier at x=0
    kit.add_box(col, "CenterPierBase", (0.0, 0.0, 0.38), (0.30, 0.54, 0.76), m["titanium"], bevel=0.012, taper_top=0.88)
    kit.add_box(col, "CenterPierCap", (0.0, 0.0, 0.66), (0.26, 0.46, 0.28), m["white"], bevel=0.012, taper_top=0.90)
    kit.add_cylinder(col, "CenterPierNode", (0.0, 0.0, 0.81), 0.075, 0.04, m["emissive_cyan"], segments=18)


def build_wall_corner(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """NW L-corner (dir0 connects +X East and -Y South). Rotate 90/180/270 for SW/SE/NE."""
    # +X arm (x: 0..0.5)
    kit.add_box(col, "ArmX_Foot", (0.25, 0.0, 0.075), (0.50, 0.50, 0.15), m["titanium"], bevel=0.01)
    kit.add_box(col, "ArmX_Core", (0.25, 0.0, 0.34), (0.50, 0.36, 0.40), m["titanium"], bevel=0.008)
    kit.add_box(col, "ArmX_Cobalt", (0.25, 0.0, 0.27), (0.48, 0.41, 0.24), m["cobalt"], bevel=0.008)
    kit.add_box(col, "ArmX_Glow", (0.25, 0.0, 0.43), (0.49, 0.38, 0.036), m["emissive_cyan"], bevel=0.002)
    kit.add_box(col, "ArmX_Top", (0.25, 0.0, 0.59), (0.50, 0.40, 0.20), m["white"], bevel=0.014)

    # -Y arm (y: 0..-0.5)
    kit.add_box(col, "ArmY_Foot", (0.0, -0.25, 0.075), (0.50, 0.50, 0.15), m["titanium"], bevel=0.01)
    kit.add_box(col, "ArmY_Core", (0.0, -0.25, 0.34), (0.36, 0.50, 0.40), m["titanium"], bevel=0.008)
    kit.add_box(col, "ArmY_Cobalt", (0.0, -0.25, 0.27), (0.41, 0.48, 0.24), m["cobalt"], bevel=0.008)
    kit.add_box(col, "ArmY_Glow", (0.0, -0.25, 0.43), (0.38, 0.49, 0.036), m["emissive_cyan"], bevel=0.002)
    kit.add_box(col, "ArmY_Top", (0.0, -0.25, 0.59), (0.40, 0.50, 0.20), m["white"], bevel=0.014)

    # Central octagonal bastion tower
    kit.add_cylinder(col, "CornerFoot", (0.0, 0.0, 0.10), 0.35, 0.20, m["titanium"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.01)
    kit.add_cylinder(col, "CornerCobalt", (0.0, 0.0, 0.38), 0.30, 0.40, m["cobalt"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.01)
    kit.add_cylinder(col, "CornerWhite", (0.0, 0.0, 0.69), 0.31, 0.26, m["white"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.012)
    kit.add_cylinder(col, "CornerRing", (0.0, 0.0, 0.835), 0.14, 0.035, m["emissive_cyan"], segments=16)


def build_gate_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Fortified E-W Gate spanning x in [-0.5, +0.5] with twin piers and cyan laser barrier."""
    for sx in (-1.0, 1.0):
        px = sx * 0.35
        kit.add_box(col, f"PierFoot_{sx:+.0f}", (px, 0.0, 0.10), (0.30, 0.54, 0.20), m["titanium"], bevel=0.01, taper_top=0.90)
        kit.add_box(col, f"PierBlue_{sx:+.0f}", (px, 0.0, 0.36), (0.24, 0.46, 0.38), m["cobalt"], bevel=0.008)
        kit.add_box(col, f"PierTop_{sx:+.0f}", (px, 0.0, 0.68), (0.28, 0.48, 0.32), m["white"], bevel=0.012, taper_top=0.90)
        kit.add_box(col, f"JambGlow_{sx:+.0f}", (px - sx * 0.13, 0.0, 0.38), (0.03, 0.12, 0.48), m["emissive_cyan"], bevel=0.003)

    kit.add_box(col, "LintelWhite", (0.0, 0.0, 0.75), (0.98, 0.46, 0.20), m["white"], bevel=0.014, taper_top=0.92)
    kit.add_box(col, "LintelCobalt", (0.0, 0.0, 0.74), (0.58, 0.47, 0.08), m["cobalt"], bevel=0.006)
    kit.add_box(col, "LintelCrest", (0.0, 0.0, 0.78), (0.14, 0.48, 0.12), m["emissive_cyan"], bevel=0.004)
    kit.add_box(col, "ThresholdRamp", (0.0, 0.0, 0.03), (0.44, 0.58, 0.06), m["steel"], bevel=0.005)
    kit.add_box(col, "ThresholdWarn", (0.0, -0.24, 0.045), (0.40, 0.06, 0.04), m["amber"], bevel=0.003)
    for zb in (0.18, 0.33, 0.48):
        kit.add_box(col, f"LaserBar_{zb:.2f}", (0.0, 0.0, zb), (0.42, 0.03, 0.028), m["emissive_cyan"], bevel=0.002)


def build_tower_base(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Stackable octagonal DEUS tower core with upper turret mount ring."""
    kit.add_cylinder(col, "TowerPlinth", (0.0, 0.0, 0.10), 0.42, 0.20, m["titanium"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.01)
    kit.add_cylinder(col, "TowerCore", (0.0, 0.0, 0.40), 0.30, 0.44, m["cobalt"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.01)
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        fx = 0.27 * math.cos(ang)
        fy = 0.27 * math.sin(ang)
        kit.add_box(col, f"Fin_{ang:.1f}", (fx, fy, 0.44), (0.14, 0.14, 0.54), m["white"], bevel=0.01, rot_euler=(0, 0, ang), taper_top=0.80)
        kit.add_box(col, f"FinGlow_{ang:.1f}", (fx * 1.18, fy * 1.18, 0.45), (0.03, 0.04, 0.30), m["emissive_cyan"], bevel=0.003, rot_euler=(0, 0, ang))
    kit.add_cylinder(col, "MountCollar", (0.0, 0.0, 0.74), 0.27, 0.11, m["white"], segments=16)
    kit.add_cylinder(col, "MountGlow", (0.0, 0.0, 0.74), 0.275, 0.03, m["emissive_cyan"], segments=16)


def build_tower_turret(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Detachable roof prism turret mounted on top of TowerBase."""
    kit.add_cylinder(col, "SwivelBase", (0.0, 0.0, 0.82), 0.21, 0.08, m["titanium"], segments=16)
    kit.add_box(col, "TurretCowl", (0.0, 0.0, 0.94), (0.38, 0.34, 0.18), m["white"], bevel=0.016, taper_top=0.82)
    for sy in (-0.17, 0.17):
        kit.add_box(col, f"Pod_{sy:+.2f}", (0.0, sy, 0.93), (0.22, 0.08, 0.11), m["cobalt"], bevel=0.008)
    for sy in (-0.06, 0.06):
        kit.add_cylinder(col, f"Barrel_{sy:+.2f}", (0.24, sy, 0.93), 0.024, 0.24, m["steel"], segments=12, rot_euler=(0, math.pi * 0.5, 0))
        kit.add_cylinder(col, f"Tip_{sy:+.2f}", (0.37, sy, 0.93), 0.018, 0.04, m["emissive_cyan"], segments=12, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_cylinder(col, "TopLens", (-0.02, 0.0, 1.05), 0.075, 0.05, m["emissive_cyan"], segments=16)
    kit.add_cylinder(col, "Mast", (-0.11, 0.08, 1.18), 0.012, 0.26, m["steel"], segments=10)
    kit.add_sphere(col, "Beacon", (-0.11, 0.08, 1.32), 0.025, m["emissive_cyan"])


def build_track_curve_nw(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Smooth 90-deg curved track from (-0.5, 0.0) West to (0.0, -0.5) South."""
    cx, cy = -0.5, -0.5
    steps = 12
    for i in range(steps):
        t0 = (i + 0.5) / steps
        ang = (math.pi * 0.5) * (1.0 - t0)
        px = cx + 0.5 * math.cos(ang)
        py = cy + 0.5 * math.sin(ang)
        rot_z = ang - math.pi * 0.5
        kit.add_box(col, f"ExtCurveBed_{i}", (px, py, 0.015), (0.12, 0.44, 0.03), m["titanium"], bevel=0.004, rot_euler=(0, 0, rot_z))
        if i % 2 == 0:
            kit.add_box(col, f"ExtCurveTie_{i}", (px, py, 0.036), (0.055, 0.37, 0.022), m["wood_tie"], bevel=0.003, rot_euler=(0, 0, rot_z))
    for r_off, tag in ((0.5 - 0.14, "Inner"), (0.5 + 0.14, "Outer"), (0.5, "Glow")):
        mat_use = m["emissive_cyan"] if tag == "Glow" else m["rail"]
        hz = 0.036 if tag == "Glow" else 0.056
        dz = 0.012 if tag == "Glow" else 0.024
        for i in range(14):
            a0 = (math.pi * 0.5) * (1.0 - i / 14.0)
            a1 = (math.pi * 0.5) * (1.0 - (i + 1) / 14.0)
            am = 0.5 * (a0 + a1)
            px = cx + r_off * math.cos(am)
            py = cy + r_off * math.sin(am)
            seg_len = r_off * abs(a1 - a0) * 1.06
            kit.add_box(col, f"ExtCurve{tag}_{i}", (px, py, hz), (seg_len, 0.032, dz), mat_use, bevel=0.002, rot_euler=(0, 0, am - math.pi * 0.5))


# ---------------------------------------------------------------------------
# Main Extended RTS Render Job
# ---------------------------------------------------------------------------

def run_job(cfg: dict[str, Any]) -> None:
    t0 = time.perf_counter()
    out_dir = Path(cfg["out_dir"])
    blend_dir = out_dir / "blend"
    blend_dir.mkdir(parents=True, exist_ok=True)
    samples = int(cfg.get("samples", 12))
    force = bool(cfg.get("force", False))

    kit.clear_scene()
    mats = kit.build_materials()
    rig = kit.setup_world_and_lights(warm_festival=False)
    # Orient key sun from South-West-Top so front (-Y) and left (-X) faces are crisp
    rig["sun"].rotation_euler = Vector((0.48, 0.58, -1.05)).normalized().to_track_quat("-Z", "Y").to_euler()
    rig["rim"].rotation_euler = Vector((-0.60, -0.55, -0.60)).normalized().to_track_quat("-Z", "Y").to_euler()
    rig["catcher"].scale = (1.45, 1.25, 1.0)

    builders = {
        "ext_ground_titanium": build_ground_titanium,
        "ext_ground_road_h": build_ground_road_h,
        "ext_ground_plaza": build_ground_plaza,
        "ext_track_h": kit.build_track_1x,
        "ext_track_curve": build_track_curve_nw,
        "ext_wall_h_1x": build_wall_h_1x,
        "ext_wall_h_2x": build_wall_h_2x,
        "ext_wall_corner": build_wall_corner,
        "ext_gate_h": build_gate_h,
        "ext_tower_base": build_tower_base,
        "ext_tower_turret": build_tower_turret,
        "ext_locomotive": kit.build_locomotive,
        "ext_passenger_car": kit.build_passenger_car,
        "ext_cargo_car": kit.build_cargo_car,
        "ext_ferris_wheel": kit.build_ferris_wheel,
        "ext_carousel": kit.build_carousel,
        "ext_slide_tower": kit.build_slide_tower,
        "ext_park_fence": kit.build_park_fence_1x,
    }
    for name, fn in builders.items():
        col = kit.ensure_collection(name)
        fn(col, mats)
        col.hide_render = True

    blend_path = blend_dir / "deus_extended_rts_kit.blend"
    if force or not blend_path.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    cam = rig["cam"]
    catcher = rig["catcher"]

    # 1. Ground Tiles (3 renders, no shadow catcher, exact 256x256 with ortho_scale=2.0 -> 128x96 crop)
    kit.configure_cycles(samples=max(6, samples - 2), size=256, denoise=True)
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)
    catcher.hide_render = True
    for g_name in ("ext_ground_titanium", "ext_ground_road_h", "ext_ground_plaza"):
        kit.show_only_collection(g_name, rig_visible=True)
        print(f"Rendering {g_name}...")
        kit.render_to_file(out_dir / f"{g_name}.png", force=force)

    # 2. 1x1 Modular Pieces in 3/4 Oblique (128px per world unit, ortho_scale=2.0, 256x256)
    kit.configure_cycles(samples=samples, size=256, denoise=True)
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)

    oblique_jobs = [
        ("ext_track_h", 0, "ext_track_h", False),
        ("ext_track_h", 90, "ext_track_v", False),
        ("ext_track_curve", 0, "ext_track_curve_ws", False),
        ("ext_wall_h_1x", 0, "ext_wall_h_1x", True),
        ("ext_wall_h_1x", 90, "ext_wall_v_1x", True),
        ("ext_wall_corner", 0, "ext_corner_nw", True),
        ("ext_wall_corner", 270, "ext_corner_ne", True),
        ("ext_wall_corner", 90, "ext_corner_sw", True),
        ("ext_wall_corner", 180, "ext_corner_se", True),
        ("ext_gate_h", 0, "ext_gate_h", True),
        ("ext_tower_base", 0, "ext_tower_base", True),
        ("ext_tower_turret", 0, "ext_tower_turret", False),
        ("ext_locomotive", 0, "ext_loco_e", True),
        ("ext_locomotive", 90, "ext_loco_n", True),
        ("ext_locomotive", 180, "ext_loco_w", True),
        ("ext_locomotive", 270, "ext_loco_s", True),
        ("ext_passenger_car", 0, "ext_passenger_h", True),
        ("ext_cargo_car", 0, "ext_cargo_h", True),
        ("ext_ferris_wheel", 0, "ext_ferris_wheel", True),
        ("ext_carousel", 0, "ext_carousel", True),
        ("ext_slide_tower", 0, "ext_slide_tower", True),
        ("ext_park_fence", 0, "ext_fence_h", False),
        ("ext_park_fence", 90, "ext_fence_v", False),
    ]
    for col_name, deg, fname, use_shadow in oblique_jobs:
        kit.show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = not use_shadow
        kit.rotate_collection(col_name, deg)
        print(f"Rendering {fname}...")
        kit.render_to_file(out_dir / f"{fname}.png", force=force)
        kit.rotate_collection(col_name, 0)

    # 3. Wall 2x (true 2-tile wide span: 384x256 with ortho_scale=3.0 => exact 128 px/unit!)
    scene = bpy.context.scene
    scene.render.resolution_x = 384
    scene.render.resolution_y = 256
    rb._set_cam_oblique(cam, ortho_scale=3.0, anchor_y_frac=0.72)
    kit.show_only_collection("ext_wall_h_2x", rig_visible=True)
    catcher.hide_render = False
    print("Rendering ext_wall_h_2x...")
    kit.render_to_file(out_dir / "ext_wall_h_2x.png", force=force)

    # 4. Fast Normal & Emissive Maps on Wall 1x H (at 256x256)
    kit.configure_cycles(samples=2, size=256, denoise=False)
    scene.view_settings.view_transform = "Standard"
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)
    kit.show_only_collection("ext_wall_h_1x", rig_visible=True)
    catcher.hide_render = True

    norm_mat = rb._make_normal_override()
    bpy.context.view_layer.material_override = norm_mat
    print("Rendering ext_wall_h_1x_normal...")
    kit.render_to_file(out_dir / "ext_wall_h_1x_normal.png", force=force)
    bpy.context.view_layer.material_override = None

    hold_mat = rb._make_holdout_mat()
    saved_slots: list[tuple[bpy.types.Object, int, bpy.types.Material]] = []
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.0
    for obj in bpy.data.collections["ext_wall_h_1x"].objects:
        if obj.type == "MESH":
            for i, slot in enumerate(obj.material_slots):
                if slot.material and slot.material.name != "DEUS_EmissiveCyan":
                    saved_slots.append((obj, i, slot.material))
                    slot.material = hold_mat
    print("Rendering ext_wall_h_1x_emissive...")
    kit.render_to_file(out_dir / "ext_wall_h_1x_emissive.png", force=force)
    for obj, i, orig_mat in saved_slots:
        obj.material_slots[i].material = orig_mat

    elapsed = round(time.perf_counter() - t0, 2)
    res_json = cfg.get("result_json")
    if res_json:
        Path(res_json).write_text(
            json.dumps({"ok": True, "elapsed_sec": elapsed, "blend_file": str(blend_path)}),
            encoding="utf-8",
        )


def main() -> int:
    argv = sys.argv
    if "--" not in argv:
        raise RuntimeError("Missing '-- <job.json>' argument.")
    cfg_path = Path(argv[argv.index("--") + 1])
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    run_job(cfg)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
