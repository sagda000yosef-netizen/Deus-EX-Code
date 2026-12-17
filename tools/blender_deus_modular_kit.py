"""Blender 5.3 bpy generator for modular DEUS Train & Kids Amusement Park assets.

Executed headless inside Blender via tools/blender_bridge.py.
Builds real beveled 3D meshes, saves .blend source files, and renders transparent
Cycles-denoised isometric + horizontal 2.5D sprites, 4 true-lit directions,
normal pass, emissive mask, festival amber variation, and worn maintenance state.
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
from mathutils import Euler, Matrix, Vector


# ---------------------------------------------------------------------------
# Scene Reset & DEUS + Kids Park Material Library
# ---------------------------------------------------------------------------

def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(
    name: str,
    color: tuple[float, float, float],
    metallic: float = 0.25,
    roughness: float = 0.42,
    emission: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
    bump_strength: float = 0.04,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    elif bump_strength > 0.0:
        tex_coord = nodes.new("ShaderNodeTexCoord")
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 34.0
        noise.inputs["Detail"].default_value = 4.0
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.004
        links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_materials() -> dict[str, bpy.types.Material]:
    return {
        "titanium": make_pbr_mat("DEUS_Titanium", (0.045, 0.068, 0.11), metallic=0.65, roughness=0.45),
        "steel": make_pbr_mat("DEUS_Steel", (0.18, 0.23, 0.31), metallic=0.72, roughness=0.34),
        "rail": make_pbr_mat("DEUS_RailChrome", (0.48, 0.56, 0.66), metallic=0.92, roughness=0.20, bump_strength=0.015),
        "white": make_pbr_mat("DEUS_ArmorWhite", (0.76, 0.83, 0.90), metallic=0.12, roughness=0.30, bump_strength=0.02),
        "cobalt": make_pbr_mat("DEUS_CobaltBlue", (0.04, 0.21, 0.62), metallic=0.35, roughness=0.26, bump_strength=0.02),
        "sky_cyan": make_pbr_mat("Park_SkyTeal", (0.08, 0.58, 0.78), metallic=0.10, roughness=0.28, bump_strength=0.015),
        "amber": make_pbr_mat("Park_SunnyAmber", (0.88, 0.52, 0.05), metallic=0.15, roughness=0.28, bump_strength=0.015),
        "coral": make_pbr_mat("Park_PlayCoral", (0.82, 0.18, 0.16), metallic=0.08, roughness=0.30, bump_strength=0.015),
        "brass": make_pbr_mat("Park_Brass", (0.80, 0.60, 0.18), metallic=0.88, roughness=0.22, bump_strength=0.01),
        "plaza_deck": make_pbr_mat("Park_PlazaDeck", (0.11, 0.16, 0.24), metallic=0.10, roughness=0.58, bump_strength=0.03),
        "wood_tie": make_pbr_mat("Track_Sleeper", (0.12, 0.09, 0.08), metallic=0.05, roughness=0.72, bump_strength=0.05),
        "emissive_cyan": make_pbr_mat(
            "DEUS_EmissiveCyan", (0.15, 0.85, 1.0), metallic=0.0, roughness=0.1,
            emission=(0.18, 0.88, 1.0), emission_strength=4.5, bump_strength=0.0,
        ),
        "emissive_warm": make_pbr_mat(
            "Park_EmissiveWarm", (1.0, 0.72, 0.18), metallic=0.0, roughness=0.1,
            emission=(1.0, 0.68, 0.16), emission_strength=3.8, bump_strength=0.0,
        ),
    }


# ---------------------------------------------------------------------------
# Mesh Construction Helpers (bmesh + bevel + crisp edge split)
# ---------------------------------------------------------------------------

def ensure_collection(name: str) -> bpy.types.Collection:
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def _link_obj(obj: bpy.types.Object, col: bpy.types.Collection) -> bpy.types.Object:
    col.objects.link(obj)
    return obj


def add_box(
    col: bpy.types.Collection,
    name: str,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.008,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    taper_top: float = 1.0,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
        if taper_top != 1.0 and v.co.z > 0.0:
            v.co.x *= taper_top
            v.co.y *= taper_top
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    if bevel > 0.0005:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return _link_obj(obj, col)


def add_cylinder(
    col: bpy.types.Collection,
    name: str,
    center: tuple[float, float, float],
    radius: float,
    depth: float,
    mat: bpy.types.Material,
    segments: int = 24,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel: float = 0.004,
    smooth: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    if bevel > 0.0005:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    if smooth:
        es = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        es.split_angle = math.radians(38.0)
    return _link_obj(obj, col)


def add_cone(
    col: bpy.types.Collection,
    name: str,
    center: tuple[float, float, float],
    r1: float,
    r2: float,
    depth: float,
    mat: bpy.types.Material,
    segments: int = 24,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    smooth: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    if smooth:
        es = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        es.split_angle = math.radians(38.0)
    return _link_obj(obj, col)


def add_sphere(
    col: bpy.types.Collection,
    name: str,
    center: tuple[float, float, float],
    radius: float,
    mat: bpy.types.Material,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=radius)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.scale = scale
    obj.data.materials.append(mat)
    return _link_obj(obj, col)


def add_torus_ring(
    col: bpy.types.Collection,
    name: str,
    center: tuple[float, float, float],
    major_r: float,
    minor_r: float,
    mat: bpy.types.Material,
    segments: int = 32,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    """Create clean tubular ring using bmesh spin/circle extrusion."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    minor_segs = 10
    ring_verts: list[list[bmesh.types.BMVert]] = []
    for i in range(segments):
        theta = (i / segments) * math.tau
        ct, st = math.cos(theta), math.sin(theta)
        loop = []
        for j in range(minor_segs):
            phi = (j / minor_segs) * math.tau
            r = major_r + minor_r * math.cos(phi)
            z = minor_r * math.sin(phi)
            loop.append(bm.verts.new((r * ct, r * st, z)))
        ring_verts.append(loop)
    for i in range(segments):
        ni = (i + 1) % segments
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            bm.faces.new((ring_verts[i][j], ring_verts[ni][j], ring_verts[ni][nj], ring_verts[i][nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    return _link_obj(obj, col)


# ---------------------------------------------------------------------------
# Modular Train Assets (track gauge = 0.28, rail top z = 0.065)
# ---------------------------------------------------------------------------

def build_track_1x(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    add_box(col, "TrackBed", (0.0, 0.0, 0.015), (1.0, 0.46, 0.03), m["titanium"], bevel=0.005, taper_top=0.95)
    for i in range(6):
        tx = -0.415 + i * (0.83 / 5.0)
        add_box(col, f"Sleeper_{i}", (tx, 0.0, 0.036), (0.055, 0.38, 0.022), m["wood_tie"], bevel=0.003)
    for sy in (-0.14, 0.14):
        add_box(col, f"Rail_{sy:+.2f}", (0.0, sy, 0.056), (1.0, 0.032, 0.024), m["rail"], bevel=0.003)
    add_box(col, "MagStrip", (0.0, 0.0, 0.036), (1.0, 0.035, 0.012), m["emissive_cyan"], bevel=0.001)


def build_track_curve(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """90-deg curved track from (-0.5, 0.0) to (0.0, -0.5) centered at (-0.5, -0.5)."""
    cx, cy = -0.5, -0.5
    steps = 12
    for i in range(steps):
        t0 = (i + 0.5) / steps
        ang = (math.pi * 0.5) * (1.0 - t0)  # pi/2 at (-0.5, 0) -> 0 at (0, -0.5)
        px = cx + 0.5 * math.cos(ang)
        py = cy + 0.5 * math.sin(ang)
        # Tangential orientation
        rot_z = ang - math.pi * 0.5
        add_box(col, f"CurveBed_{i}", (px, py, 0.015), (0.12, 0.44, 0.03), m["titanium"], bevel=0.004, rot_euler=(0, 0, rot_z))
        if i % 2 == 0:
            add_box(col, f"CurveTie_{i}", (px, py, 0.036), (0.055, 0.37, 0.022), m["wood_tie"], bevel=0.003, rot_euler=(0, 0, rot_z))

    # Smooth curved inner/outer rail segments
    for r_off, tag in ((0.5 - 0.14, "Inner"), (0.5 + 0.14, "Outer"), (0.5, "CenterGlow")):
        mat_use = m["emissive_cyan"] if tag == "CenterGlow" else m["rail"]
        h_z = 0.036 if tag == "CenterGlow" else 0.056
        w_y = 0.032
        hz = 0.012 if tag == "CenterGlow" else 0.024
        seg_n = 14
        for i in range(seg_n):
            a0 = (math.pi * 0.5) * (1.0 - i / seg_n)
            a1 = (math.pi * 0.5) * (1.0 - (i + 1) / seg_n)
            am = 0.5 * (a0 + a1)
            px = cx + r_off * math.cos(am)
            py = cy + r_off * math.sin(am)
            seg_len = r_off * abs(a1 - a0) * 1.06
            add_box(col, f"Curve{tag}_{i}", (px, py, h_z), (seg_len, w_y, hz), mat_use, bevel=0.002, rot_euler=(0, 0, am - math.pi * 0.5))


def _add_bogies_and_couplers(col: bpy.types.Collection, m: dict[str, bpy.types.Material], half_x: float = 0.45) -> None:
    add_box(col, "Chassis", (0.0, 0.0, 0.13), (half_x * 2.0, 0.34, 0.055), m["titanium"], bevel=0.006)
    for bx in (-0.26, 0.26):
        add_box(col, f"Bogie_{bx:+.2f}", (bx, 0.0, 0.105), (0.22, 0.24, 0.04), m["steel"], bevel=0.004)
        for wx in (-0.07, 0.07):
            for wy in (-0.135, 0.135):
                add_cylinder(
                    col, f"Wheel_{bx:.1f}_{wx:.1f}_{wy:.1f}", (bx + wx, wy, 0.098),
                    0.044, 0.025, m["rail"], segments=16, rot_euler=(math.pi * 0.5, 0, 0), bevel=0.003,
                )
    # Front and rear snap couplers at x = ±0.49
    for sx in (-1.0, 1.0):
        add_box(col, f"Coupler_{sx:+.0f}", (sx * 0.48, 0.0, 0.125), (0.06, 0.08, 0.032), m["steel"], bevel=0.004)


def build_locomotive(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_bogies_and_couplers(col, m, half_x=0.45)
    # Main armored body + cobalt side skirts
    add_box(col, "LocoBody", (-0.05, 0.0, 0.26), (0.72, 0.36, 0.22), m["white"], bevel=0.014, taper_top=0.94)
    add_box(col, "LocoCobaltSkirt", (-0.03, 0.0, 0.19), (0.76, 0.37, 0.09), m["cobalt"], bevel=0.008)
    # Streamlined angled nose toward +X
    add_box(col, "LocoNose", (0.34, 0.0, 0.225), (0.24, 0.34, 0.15), m["cobalt"], bevel=0.018, taper_top=0.78)
    add_box(col, "LocoCowcatcher", (0.43, 0.0, 0.12), (0.12, 0.35, 0.06), m["titanium"], bevel=0.008, taper_top=0.80)
    # Glowing cyan visor cockpit + side strip + front headlamp
    add_box(col, "CabVisor", (0.25, 0.0, 0.305), (0.18, 0.31, 0.06), m["emissive_cyan"], bevel=0.006)
    add_box(col, "SideEnergyStrip", (-0.06, 0.0, 0.245), (0.64, 0.372, 0.022), m["emissive_cyan"], bevel=0.002)
    add_cylinder(
        col, "Headlight", (0.455, 0.0, 0.205), 0.038, 0.03, m["emissive_cyan"],
        segments=16, rot_euler=(0, math.pi * 0.5, 0), bevel=0.003,
    )
    # Roof turbine/reactor cowl & glowing core
    add_box(col, "RoofPod", (-0.08, 0.0, 0.40), (0.46, 0.24, 0.07), m["steel"], bevel=0.01, taper_top=0.88)
    add_cylinder(col, "RoofBeacon", (-0.16, 0.0, 0.445), 0.055, 0.03, m["emissive_cyan"], segments=18)
    add_box(col, "AmberSafetyBumper", (0.46, 0.0, 0.15), (0.04, 0.33, 0.025), m["amber"], bevel=0.003)


def build_passenger_car(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_bogies_and_couplers(col, m, half_x=0.45)
    add_box(col, "CarHull", (0.0, 0.0, 0.265), (0.88, 0.35, 0.22), m["white"], bevel=0.014, taper_top=0.94)
    add_box(col, "CarSkirt", (0.0, 0.0, 0.185), (0.90, 0.36, 0.075), m["cobalt"], bevel=0.008)
    add_box(col, "CarRoofCap", (0.0, 0.0, 0.39), (0.82, 0.27, 0.045), m["steel"], bevel=0.008, taper_top=0.90)
    # 3 panoramic glowing cyan windows on both sides
    for wx in (-0.25, 0.0, 0.25):
        add_box(col, f"Window_{wx:+.2f}", (wx, 0.0, 0.28), (0.17, 0.356, 0.075), m["emissive_cyan"], bevel=0.004)
    # Doors & end-wall vestibules
    for dx in (-0.38, 0.38):
        add_box(col, f"Door_{dx:+.2f}", (dx, 0.0, 0.255), (0.08, 0.358, 0.15), m["steel"], bevel=0.004)
    # Roof HVAC pods
    for rx in (-0.22, 0.22):
        add_box(col, f"RoofHVAC_{rx:+.2f}", (rx, 0.0, 0.425), (0.16, 0.16, 0.03), m["white"], bevel=0.006)


def build_cargo_car(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_bogies_and_couplers(col, m, half_x=0.45)
    add_box(col, "FlatDeck", (0.0, 0.0, 0.17), (0.90, 0.37, 0.045), m["steel"], bevel=0.006)
    add_box(col, "SideRails", (0.0, 0.0, 0.205), (0.88, 0.38, 0.035), m["amber"], bevel=0.004)
    # 3 colorful modular supply/amusement crates
    crates = [
        (-0.26, m["cobalt"], m["emissive_cyan"]),
        (0.0, m["white"], m["amber"]),
        (0.26, m["sky_cyan"], m["emissive_cyan"]),
    ]
    for idx, (cx, c_mat, trim_mat) in enumerate(crates):
        add_box(col, f"Pod_{idx}", (cx, 0.0, 0.28), (0.21, 0.28, 0.18), c_mat, bevel=0.012, taper_top=0.95)
        add_box(col, f"PodTrim_{idx}", (cx, 0.0, 0.34), (0.14, 0.29, 0.025), trim_mat, bevel=0.003)


# ---------------------------------------------------------------------------
# Modular Children's Amusement Park Assets (Cyber-Olympics / DEUS Park)
# ---------------------------------------------------------------------------

def build_park_pad(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    add_box(col, "PlazaBase", (0.0, 0.0, 0.02), (1.0, 1.0, 0.04), m["titanium"], bevel=0.008)
    add_box(col, "PlazaSurface", (0.0, 0.0, 0.045), (0.94, 0.94, 0.02), m["plaza_deck"], bevel=0.006)
    add_torus_ring(col, "PlazaRing", (0.0, 0.0, 0.056), 0.32, 0.012, m["sky_cyan"], segments=32)
    for sx in (-0.42, 0.42):
        for sy in (-0.42, 0.42):
            add_box(col, f"PadCorner_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.062), (0.08, 0.08, 0.025), m["white"], bevel=0.005)
            add_cylinder(col, f"PadGlow_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.08), 0.018, 0.018, m["emissive_cyan"], segments=12)


def build_ferris_wheel(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Modular DEUS Kids Ferris Wheel fitting within 1x1 tile."""
    add_box(col, "FerrisPlinth", (0.0, 0.0, 0.045), (0.78, 0.62, 0.09), m["titanium"], bevel=0.012, taper_top=0.92)
    add_box(col, "FerrisDeck", (0.0, 0.0, 0.098), (0.64, 0.50, 0.028), m["white"], bevel=0.008)

    hub_z = 0.64
    wheel_r = 0.42
    # Twin A-frame supports along ±Y
    for sy in (-0.15, 0.15):
        for sx in (-1.0, 1.0):
            dx = -sx * 0.18
            dz = hub_z - 0.10
            length = math.hypot(dx, dz)
            ang_y = math.atan2(dx, dz)
            add_box(
                col, f"Support_{sy:+.2f}_{sx:+.0f}",
                (sx * 0.10, sy, 0.10 + dz * 0.5),
                (0.042, 0.042, length),
                m["cobalt"], bevel=0.006, rot_euler=(0.0, -ang_y, 0.0),
            )

    # Central glowing axle hub
    add_cylinder(col, "Axle", (0.0, 0.0, hub_z), 0.075, 0.40, m["white"], segments=24, rot_euler=(math.pi * 0.5, 0, 0))
    for sy in (-0.205, 0.205):
        add_cylinder(col, f"HubGlow_{sy:+.2f}", (0.0, sy, hub_z), 0.045, 0.02, m["emissive_cyan"], segments=20, rot_euler=(math.pi * 0.5, 0, 0))

    # Twin spoked rims + 8 cheerful gondolas
    for sy in (-0.105, 0.105):
        add_torus_ring(
            col, f"RimOuter_{sy:+.2f}", (0.0, sy, hub_z), wheel_r, 0.016, m["white"],
            segments=32, rot_euler=(math.pi * 0.5, 0, 0),
        )
        add_torus_ring(
            col, f"RimInner_{sy:+.2f}", (0.0, sy, hub_z), wheel_r * 0.55, 0.011, m["sky_cyan"],
            segments=24, rot_euler=(math.pi * 0.5, 0, 0),
        )

    gondola_mats = [m["amber"], m["sky_cyan"], m["coral"], m["cobalt"]]
    n_cars = 8
    for i in range(n_cars):
        ang = (i / n_cars) * math.tau + 0.18
        gx = wheel_r * math.cos(ang)
        gz = hub_z + wheel_r * math.sin(ang)
        # Spokes on both sides
        for sy in (-0.105, 0.105):
            add_cylinder(
                col, f"Spoke_{i}_{sy:+.2f}", (gx * 0.5, sy, hub_z + (gz - hub_z) * 0.5),
                0.009, wheel_r, m["steel"], segments=10, rot_euler=(0.0, math.pi * 0.5 - ang, 0.0), bevel=0.001,
            )
        # Cross bar + upright hanging gondola cabin
        add_cylinder(col, f"CrossBar_{i}", (gx, 0.0, gz), 0.010, 0.22, m["steel"], segments=10, rot_euler=(math.pi * 0.5, 0, 0))
        g_mat = gondola_mats[i % len(gondola_mats)]
        add_box(col, f"GondolaTub_{i}", (gx, 0.0, gz - 0.065), (0.095, 0.11, 0.065), g_mat, bevel=0.012, taper_top=1.12)
        add_box(col, f"GondolaRoof_{i}", (gx, 0.0, gz - 0.008), (0.10, 0.115, 0.018), m["white"], bevel=0.005)
        add_box(col, f"GondolaLight_{i}", (gx, 0.0, gz - 0.032), (0.04, 0.112, 0.015), m["emissive_warm"], bevel=0.002)


def build_carousel(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Modular DEUS Kids Carousel with striped dome, brass poles, and hover-pods."""
    # Stepped circular deck
    add_cylinder(col, "CarouselStep1", (0.0, 0.0, 0.03), 0.45, 0.06, m["titanium"], segments=32)
    add_cylinder(col, "CarouselDeck", (0.0, 0.0, 0.075), 0.40, 0.04, m["white"], segments=32)
    add_torus_ring(col, "CarouselRimGlow", (0.0, 0.0, 0.092), 0.39, 0.010, m["emissive_cyan"], segments=32)

    # Central glowing tower column
    add_cylinder(col, "CenterPillar", (0.0, 0.0, 0.30), 0.11, 0.44, m["cobalt"], segments=24)
    add_cylinder(col, "CenterGlow", (0.0, 0.0, 0.30), 0.116, 0.16, m["emissive_cyan"], segments=24)

    # 8 radial brass poles + stylized colorful hover-ponies/pods
    pod_mats = [m["amber"], m["coral"], m["sky_cyan"], m["white"]]
    for i in range(8):
        ang = (i / 8.0) * math.tau
        px = 0.28 * math.cos(ang)
        py = 0.28 * math.sin(ang)
        pz = 0.22 + 0.035 * math.sin(i * 1.57)
        add_cylinder(col, f"Pole_{i}", (px, py, 0.30), 0.010, 0.44, m["brass"], segments=10, bevel=0.001)
        p_mat = pod_mats[i % len(pod_mats)]
        # Stylized futuristic carousel ride-pod facing tangent direction
        tan_rot = ang + math.pi * 0.5
        add_box(col, f"PodBody_{i}", (px, py, pz), (0.11, 0.055, 0.06), p_mat, bevel=0.015, rot_euler=(0, 0, tan_rot))
        add_sphere(col, f"PodHead_{i}", (px + 0.04 * math.cos(tan_rot), py + 0.04 * math.sin(tan_rot), pz + 0.04), 0.028, m["white"])

    # Scalloped canopy cornice + segmented roof cone + finial beacon
    add_cylinder(col, "CanopyCrown", (0.0, 0.0, 0.53), 0.42, 0.075, m["cobalt"], segments=24)
    add_torus_ring(col, "CanopyWarmLights", (0.0, 0.0, 0.505), 0.425, 0.012, m["emissive_warm"], segments=24)
    add_cone(col, "CanopyDome", (0.0, 0.0, 0.67), 0.41, 0.06, 0.22, m["white"], segments=16)
    # 8 alternating cobalt/amber radial canopy ribs
    for i in range(8):
        ang = (i / 8.0) * math.tau
        rx = 0.21 * math.cos(ang)
        ry = 0.21 * math.sin(ang)
        r_mat = m["amber"] if i % 2 == 0 else m["cobalt"]
        add_box(col, f"CanopyRib_{i}", (rx, ry, 0.675), (0.37, 0.045, 0.025), r_mat, bevel=0.006, rot_euler=(0.0, 0.52, ang))
    add_cylinder(col, "FinialMast", (0.0, 0.0, 0.82), 0.022, 0.12, m["brass"], segments=12)
    add_sphere(col, "FinialOrb", (0.0, 0.0, 0.89), 0.042, m["emissive_cyan"])


def build_slide_tower(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Kids play tower with safety steps, lookout canopy, and curved slide chute."""
    add_box(col, "PlayBase", (0.0, 0.0, 0.025), (0.86, 0.80, 0.05), m["titanium"], bevel=0.008)
    # Main tower platform (-X side)
    for sx in (-0.34, -0.02):
        for sy in (-0.18, 0.18):
            add_cylinder(col, f"Post_{sx:.2f}_{sy:.2f}", (sx, sy, 0.36), 0.028, 0.68, m["white"], segments=14)
    add_box(col, "PlatformDeck", (-0.18, 0.0, 0.36), (0.38, 0.40, 0.04), m["cobalt"], bevel=0.008)
    add_box(col, "SafetyRail_B", (-0.18, 0.19, 0.46), (0.34, 0.025, 0.14), m["sky_cyan"], bevel=0.005)
    add_cone(col, "TowerRoof", (-0.18, 0.0, 0.77), 0.30, 0.03, 0.20, m["amber"], segments=4, rot_euler=(0, 0, math.pi * 0.25))
    add_sphere(col, "RoofBall", (-0.18, 0.0, 0.89), 0.035, m["emissive_cyan"])

    # Climbing stairs on -Y side
    for s in range(5):
        frac = (s + 1) / 5.0
        add_box(
            col, f"Step_{s}", (-0.18, -0.34 + s * 0.045, 0.06 + frac * 0.27),
            (0.18, 0.06, 0.035), m["amber"] if s % 2 == 0 else m["white"], bevel=0.004,
        )

    # Smooth playful slide chute descending toward +X
    n_seg = 9
    for i in range(n_seg):
        u = i / (n_seg - 1)
        sx = 0.02 + u * 0.38
        sz = 0.34 * ((1.0 - u) ** 1.35) + 0.06
        slope = math.atan2(0.34 * 1.35 * ((max(0.05, 1.0 - u)) ** 0.35), 0.38)
        add_box(col, f"SlideBed_{i}", (sx, 0.0, sz), (0.072, 0.18, 0.025), m["coral"], bevel=0.004, rot_euler=(0, slope, 0))
        for sy in (-0.095, 0.095):
            add_box(col, f"SlideRail_{i}_{sy:+.2f}", (sx, sy, sz + 0.028), (0.072, 0.022, 0.05), m["white"], bevel=0.004, rot_euler=(0, slope, 0))


def build_park_fence_1x(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    add_box(col, "FenceCurb", (0.0, 0.0, 0.02), (1.0, 0.10, 0.04), m["titanium"], bevel=0.004)
    for px in (-0.44, 0.0, 0.44):
        add_cylinder(col, f"Bollard_{px:+.2f}", (px, 0.0, 0.11), 0.032, 0.16, m["white"], segments=14)
        add_sphere(col, f"Lantern_{px:+.2f}", (px, 0.0, 0.205), 0.026, m["emissive_cyan"])
    for rz in (0.08, 0.14):
        add_box(col, f"FenceBar_{rz:.2f}", (0.0, 0.0, rz), (0.98, 0.024, 0.018), m["sky_cyan"], bevel=0.003)


# ---------------------------------------------------------------------------
# Camera, Lighting, & Pass Rendering
# ---------------------------------------------------------------------------

def setup_world_and_lights(warm_festival: bool = False) -> dict[str, bpy.types.Object]:
    scene = bpy.context.scene
    world = bpy.data.worlds.new("DEUS_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if warm_festival:
        bg.inputs["Color"].default_value = (0.07, 0.09, 0.18, 1.0)
        bg.inputs["Strength"].default_value = 0.35
    else:
        bg.inputs["Color"].default_value = (0.16, 0.26, 0.42, 1.0)
        bg.inputs["Strength"].default_value = 0.72

    col = ensure_collection("_Rig")

    # Key sun from top-left-front in our (+X, -Y, +Z) isometric view
    sun_data = bpy.data.lights.new("KeySun", type="SUN")
    sun_data.energy = 2.1 if warm_festival else 3.4
    sun_data.angle = math.radians(5.0)
    sun_data.color = (1.0, 0.88, 0.74) if warm_festival else (1.0, 0.98, 0.96)
    sun_obj = bpy.data.objects.new("KeySun", sun_data)
    sun_dir = Vector((0.35, 0.85, -1.05)).normalized()
    sun_obj.rotation_euler = sun_dir.to_track_quat("-Z", "Y").to_euler()
    col.objects.link(sun_obj)

    # Cool rim/fill sun from opposite side
    rim_data = bpy.data.lights.new("RimSun", type="SUN")
    rim_data.energy = 0.95
    rim_data.angle = math.radians(14.0)
    rim_data.color = (0.42, 0.76, 1.0)
    rim_obj = bpy.data.objects.new("RimSun", rim_data)
    rim_dir = Vector((-0.65, -0.55, -0.65)).normalized()
    rim_obj.rotation_euler = rim_dir.to_track_quat("-Z", "Y").to_euler()
    col.objects.link(rim_obj)

    # Camera
    cam_data = bpy.data.cameras.new("RenderCam")
    cam_data.type = "ORTHO"
    cam_obj = bpy.data.objects.new("RenderCam", cam_data)
    col.objects.link(cam_obj)
    scene.camera = cam_obj

    # Ground shadow catcher (hidden during normal/emissive pass)
    mesh = bpy.data.meshes.new("ShadowCatcherMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.92)
    bm.to_mesh(mesh)
    bm.free()
    catcher = bpy.data.objects.new("ShadowCatcher", mesh)
    catcher.location = (0.0, 0.0, -0.001)
    catcher.is_shadow_catcher = True
    col.objects.link(catcher)

    return {"sun": sun_obj, "rim": rim_obj, "cam": cam_obj, "catcher": catcher, "world_bg": bg}


def set_camera_iso(cam_obj: bpy.types.Object, ortho_scale: float = 2.828427, anchor_y_frac: float = 0.68) -> None:
    elev = math.radians(30.0)
    fwd = Vector((-math.cos(elev) / math.sqrt(2.0), math.cos(elev) / math.sqrt(2.0), -math.sin(elev))).normalized()
    shift_frac = anchor_y_frac - 0.5
    target_z = (shift_frac * ortho_scale) / math.cos(elev)
    target = Vector((0.0, 0.0, target_z))
    cam_obj.data.ortho_scale = ortho_scale
    cam_obj.location = target - fwd * 12.0
    cam_obj.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()


def set_camera_horiz(cam_obj: bpy.types.Object, ortho_scale: float = 1.95, target_z: float = 0.36) -> None:
    tilt = math.radians(18.0)
    fwd = Vector((0.0, math.cos(tilt), -math.sin(tilt))).normalized()
    target = Vector((0.0, 0.0, target_z))
    cam_obj.data.ortho_scale = ortho_scale
    cam_obj.location = target - fwd * 12.0
    cam_obj.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()


def configure_cycles(samples: int = 14, size: int = 256, denoise: bool = True) -> None:
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_adaptive_sampling = True
    s.cycles.adaptive_threshold = 0.04
    s.cycles.use_denoising = denoise
    s.cycles.max_bounces = 3
    s.cycles.diffuse_bounces = 1
    s.cycles.glossy_bounces = 2
    s.cycles.transmission_bounces = 1
    s.cycles.transparent_max_bounces = 4
    s.cycles.sample_clamp_indirect = 4.0
    s.cycles.caustics_reflective = False
    s.cycles.caustics_refractive = False

    s.render.resolution_x = size
    s.render.resolution_y = size
    s.render.resolution_percentage = 100
    s.render.film_transparent = True
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "AgX"


def show_only_collection(active_name: str, rig_visible: bool = True) -> None:
    for col in bpy.data.collections:
        if col.name == "_Rig":
            col.hide_render = not rig_visible
        else:
            col.hide_render = (col.name != active_name)


def rotate_collection(col_name: str, angle_deg: float) -> None:
    col = bpy.data.collections[col_name]
    rot_m = Matrix.Rotation(math.radians(angle_deg), 4, "Z")
    # Store/restore via parent pivot empty for exact clean rotation
    pivot_name = f"__pivot_{col_name}"
    pivot = bpy.data.objects.get(pivot_name)
    if pivot is None:
        pivot = bpy.data.objects.new(pivot_name, None)
        col.objects.link(pivot)
        for obj in list(col.objects):
            if obj is not pivot and obj.parent is None:
                obj.parent = pivot
    pivot.rotation_euler = (0.0, 0.0, math.radians(angle_deg))


def make_normal_override_mat() -> bpy.types.Material:
    mat = bpy.data.materials.new("__Override_Normal")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    vtrans = nt.nodes.new("ShaderNodeVectorTransform")
    vtrans.vector_type = "NORMAL"
    vtrans.convert_from = "WORLD"
    vtrans.convert_to = "CAMERA"
    mul = nt.nodes.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = (0.5, 0.5, 0.5)
    add = nt.nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    add.inputs[1].default_value = (0.5, 0.5, 0.5)
    gamma = nt.nodes.new("ShaderNodeGamma")
    gamma.inputs["Gamma"].default_value = 2.2
    nt.links.new(geom.outputs["Normal"], vtrans.inputs["Vector"])
    nt.links.new(vtrans.outputs["Vector"], mul.inputs[0])
    nt.links.new(mul.outputs["Vector"], add.inputs[0])
    nt.links.new(add.outputs["Vector"], gamma.inputs["Color"])
    nt.links.new(gamma.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_emissive_black_mat() -> bpy.types.Material:
    mat = bpy.data.materials.new("__Override_Holdout")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    hold = nt.nodes.new("ShaderNodeHoldout")
    nt.links.new(hold.outputs["Holdout"], out.inputs["Surface"])
    return mat


def render_to_file(out_path: Path, force: bool = False) -> None:
    if out_path.exists() and not force:
        return
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


def run_job(cfg: dict[str, Any]) -> None:
    t0 = time.perf_counter()
    out_dir = Path(cfg["out_dir"])
    blend_dir = out_dir / "blend"
    blend_dir.mkdir(parents=True, exist_ok=True)
    samples = int(cfg.get("samples", 14))
    size = int(cfg.get("sprite_size", 256))
    force = bool(cfg.get("force", False))

    clear_scene()
    mats = build_materials()
    rig = setup_world_and_lights(warm_festival=False)
    configure_cycles(samples=samples, size=size, denoise=True)

    # Build Train kit collections and save .blend
    train_builders = {
        "track_1x": build_track_1x,
        "track_curve": build_track_curve,
        "locomotive": build_locomotive,
        "passenger_car": build_passenger_car,
        "cargo_car": build_cargo_car,
    }
    for name, fn in train_builders.items():
        col = ensure_collection(name)
        fn(col, mats)
        col.hide_render = True

    train_blend = blend_dir / "deus_train_kit.blend"
    if force or not train_blend.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(train_blend))

    # Build Park kit collections in clean second scene OR together in one unified session
    park_builders = {
        "park_pad": build_park_pad,
        "ferris_wheel": build_ferris_wheel,
        "carousel": build_carousel,
        "slide_tower": build_slide_tower,
        "park_fence_1x": build_park_fence_1x,
    }
    for name, fn in park_builders.items():
        col = ensure_collection(name)
        fn(col, mats)
        col.hide_render = True

    park_blend = blend_dir / "deus_train_and_park_kit.blend"
    if force or not park_blend.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(park_blend))

    cam = rig["cam"]
    catcher = rig["catcher"]

    # 1. Core Isometric Sprites
    set_camera_iso(cam)
    iso_jobs = [
        ("track_1x", 0, "deus_bl_track_1x", False),
        ("track_1x", 90, "deus_bl_track_1x_dir1", False),
        ("track_curve", 0, "deus_bl_track_curve", False),
        ("locomotive", 0, "deus_bl_locomotive_dir0", True),
        ("locomotive", 90, "deus_bl_locomotive_dir1", True),
        ("locomotive", 180, "deus_bl_locomotive_dir2", True),
        ("locomotive", 270, "deus_bl_locomotive_dir3", True),
        ("passenger_car", 0, "deus_bl_passenger_car_dir0", True),
        ("cargo_car", 0, "deus_bl_cargo_car_dir0", True),
        ("park_pad", 0, "deus_bl_park_pad", False),
        ("ferris_wheel", 0, "deus_bl_ferris_wheel", True),
        ("carousel", 0, "deus_bl_carousel", True),
        ("slide_tower", 0, "deus_bl_slide_tower", True),
        ("park_fence_1x", 0, "deus_bl_park_fence_1x", False),
        ("park_fence_1x", 90, "deus_bl_park_fence_1x_dir1", False),
    ]
    for col_name, deg, fname, use_shadow in iso_jobs:
        show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = not use_shadow
        rotate_collection(col_name, deg)
        print(f"Rendering {fname}...")
        render_to_file(out_dir / f"{fname}.png", force=force)
        rotate_collection(col_name, 0)

    # 2. Horizontal 2.5D Side-Stage Variants
    set_camera_horiz(cam)
    horiz_jobs = [
        ("locomotive", "deus_bl_horiz_locomotive", 1.85, 0.28),
        ("passenger_car", "deus_bl_horiz_passenger", 1.85, 0.28),
        ("ferris_wheel", "deus_bl_horiz_ferris", 1.95, 0.56),
        ("carousel", "deus_bl_horiz_carousel", 1.85, 0.44),
    ]
    for col_name, fname, o_scale, tz in horiz_jobs:
        show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = False
        set_camera_horiz(cam, ortho_scale=o_scale, target_z=tz)
        print(f"Rendering {fname}...")
        render_to_file(out_dir / f"{fname}.png", force=force)

    # 3. Technical Passes & State Shifts on Locomotive
    set_camera_iso(cam)
    show_only_collection("locomotive", rig_visible=True)
    catcher.hide_render = True

    # 3a. Festival Warm Amber Light Variation
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.65, 0.14, 1.0)
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1.0, 0.68, 0.18, 1.0)
    rig["sun"].data.energy = 1.6
    rig["sun"].data.color = (1.0, 0.80, 0.58)
    rig["world_bg"].inputs["Color"].default_value = (0.05, 0.08, 0.18, 1.0)
    rig["world_bg"].inputs["Strength"].default_value = 0.35
    print("Rendering deus_bl_loco_amber...")
    render_to_file(out_dir / "deus_bl_loco_amber.png", force=force)

    # 3b. Maintenance / Scuffed / Dimmed State
    mats["white"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.50, 0.54, 0.59, 1.0)
    mats["white"].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.68
    mats["cobalt"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.12, 0.32, 1.0)
    mats["cobalt"].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.62
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.7
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.15, 0.48, 0.65, 1.0)
    rig["sun"].data.energy = 2.8
    rig["sun"].data.color = (0.95, 0.96, 1.0)
    print("Rendering deus_bl_loco_worn...")
    render_to_file(out_dir / "deus_bl_loco_worn.png", force=force)

    # 3c. Fast 1-sample Normal Map & Isolated Emissive Mask
    configure_cycles(samples=2, size=size, denoise=False)
    bpy.context.scene.view_settings.view_transform = "Standard"
    norm_mat = make_normal_override_mat()
    bpy.context.view_layer.material_override = norm_mat
    print("Rendering deus_bl_loco_normal...")
    render_to_file(out_dir / "deus_bl_loco_normal.png", force=force)

    # Emissive isolated mask (swap non-emissive material slots temporarily)
    bpy.context.view_layer.material_override = None
    hold_mat = make_emissive_black_mat()
    saved_slots: list[tuple[bpy.types.Object, int, bpy.types.Material]] = []
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.18, 0.88, 1.0, 1.0)
    mats["emissive_cyan"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 3.5
    for obj in bpy.data.collections["locomotive"].objects:
        if obj.type == "MESH":
            for i, slot in enumerate(obj.material_slots):
                if slot.material and slot.material.name != "DEUS_EmissiveCyan":
                    saved_slots.append((obj, i, slot.material))
                    slot.material = hold_mat
    print("Rendering deus_bl_loco_emissive...")
    render_to_file(out_dir / "deus_bl_loco_emissive.png", force=force)
    for obj, i, orig_mat in saved_slots:
        obj.material_slots[i].material = orig_mat

    elapsed = round(time.perf_counter() - t0, 2)
    res_json = cfg.get("result_json")
    if res_json:
        Path(res_json).write_text(
            json.dumps({"ok": True, "elapsed_sec": elapsed, "blend_file": str(park_blend)}),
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
