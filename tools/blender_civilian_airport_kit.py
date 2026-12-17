"""Blender 5.3 bpy generator for a Pastel Mint & Violet Civilian Airport + Living City Kit.

Executed headless inside Blender via tools/blender_bridge.py:
  blender --factory-startup -b --python tools/blender_civilian_airport_kit.py -- <job.json>

Produces:
  - 10 seamless 128x96 rectangular ground/runway/apron/road tiles (zero Z-fighting)
  - 5 Hero 2x2 models (Airport Terminal, ATC Control Tower, Hangar, Mint Airliner, Violet Airliner)
  - 26 Modular 1x1 models: Regional Jet, Pushback Tug, Travelers/Crowd/Crew, Diverse Cars,
    Ambulances, Eco Garbage Trucks, Violet/Mint Buses, Ice Cream Van (swirled roof cone!),
    Gourmet Food Truck, Gelato Cart, Smoothie Kiosk, Bus Stop, Blossom Trees & Streetlamps
  - 31 portable 3D .glb exports + editable .blend + Normal & Emissive passes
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
# Palette & Materials (Direct Base Color for .glb + micro-bump for Cycles)
# ---------------------------------------------------------------------------

def make_mat(
    name: str,
    color: tuple[float, float, float],
    metallic: float = 0.06,
    roughness: float = 0.45,
    emission: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
    bump_strength: float = 0.025,
    noise_scale: float = 36.0,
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
        noise.inputs["Scale"].default_value = noise_scale
        noise.inputs["Detail"].default_value = 4.0
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.003
        links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_airport_materials() -> dict[str, bpy.types.Material]:
    return {
        # Mint Green Spectrum
        "mint_pastel": make_mat("Mint_Pastel", (0.52, 0.90, 0.76), metallic=0.14, roughness=0.28, bump_strength=0.012),
        "mint_fresh": make_mat("Mint_Fresh", (0.22, 0.78, 0.62), metallic=0.18, roughness=0.26, bump_strength=0.012),
        "mint_deep": make_mat("Mint_Deep", (0.09, 0.50, 0.42), metallic=0.22, roughness=0.34, bump_strength=0.015),
        # Full-Spectrum Violet / Purple
        "violet_lilac": make_mat("Violet_Lilac", (0.74, 0.58, 0.94), metallic=0.14, roughness=0.28, bump_strength=0.012),
        "violet_lavender": make_mat("Violet_Lavender", (0.56, 0.36, 0.84), metallic=0.20, roughness=0.26, bump_strength=0.012),
        "violet_royal": make_mat("Violet_Royal", (0.38, 0.16, 0.68), metallic=0.26, roughness=0.24, bump_strength=0.012),
        "violet_plum": make_mat("Violet_Plum", (0.21, 0.08, 0.38), metallic=0.24, roughness=0.30, bump_strength=0.015),
        # Clean Civilians, Ice Cream, Food & Neutrals
        "pearl_white": make_mat("Pearl_White", (0.92, 0.94, 0.96), metallic=0.10, roughness=0.26, bump_strength=0.01),
        "cream_waffle": make_mat("Cream_Waffle", (0.86, 0.68, 0.42), metallic=0.0, roughness=0.62, bump_strength=0.04),
        "coral_accent": make_mat("Coral_Accent", (0.92, 0.24, 0.32), metallic=0.12, roughness=0.28, bump_strength=0.01),
        "sunny_gold": make_mat("Sunny_Gold", (0.96, 0.76, 0.18), metallic=0.22, roughness=0.26, bump_strength=0.01),
        "skin_light": make_mat("Skin_Light", (0.88, 0.70, 0.56), metallic=0.0, roughness=0.58, bump_strength=0.005),
        "skin_warm": make_mat("Skin_Warm", (0.66, 0.46, 0.32), metallic=0.0, roughness=0.58, bump_strength=0.005),
        # Surfaces, Glass & Metals
        "asphalt": make_mat("Airport_Asphalt", (0.10, 0.11, 0.14), metallic=0.0, roughness=0.80, bump_strength=0.06, noise_scale=62.0),
        "apron_concrete": make_mat("Airport_Apron", (0.58, 0.60, 0.65), metallic=0.0, roughness=0.68, bump_strength=0.035),
        "sidewalk": make_mat("Airport_Sidewalk", (0.70, 0.72, 0.76), metallic=0.0, roughness=0.64, bump_strength=0.03),
        "line_white": make_mat("Airport_LineWhite", (0.92, 0.94, 0.96), metallic=0.0, roughness=0.45, bump_strength=0.01),
        "line_yellow": make_mat("Airport_LineYellow", (0.94, 0.72, 0.10), metallic=0.0, roughness=0.42, bump_strength=0.01),
        "grass_park": make_mat("Airport_Grass", (0.18, 0.40, 0.25), metallic=0.0, roughness=0.86, bump_strength=0.07, noise_scale=28.0),
        "grass_bright": make_mat("Airport_GrassBright", (0.26, 0.50, 0.32), metallic=0.0, roughness=0.82, bump_strength=0.05, noise_scale=30.0),
        "glass_tint": make_mat("Airport_GlassTint", (0.14, 0.12, 0.28), metallic=0.38, roughness=0.08, bump_strength=0.004),
        "steel_dark": make_mat("Airport_SteelDark", (0.16, 0.17, 0.21), metallic=0.72, roughness=0.36, bump_strength=0.02),
        "chrome": make_mat("Airport_Chrome", (0.74, 0.78, 0.84), metallic=0.90, roughness=0.18, bump_strength=0.005),
        "bark": make_mat("Airport_Bark", (0.24, 0.16, 0.11), metallic=0.0, roughness=0.86, bump_strength=0.07),
        # Emissives
        "emissive_warm": make_mat(
            "Airport_EmissiveWarm", (1.0, 0.82, 0.42), metallic=0.0, roughness=0.1,
            emission=(1.0, 0.80, 0.38), emission_strength=4.0, bump_strength=0.0,
        ),
        "emissive_mint": make_mat(
            "Airport_EmissiveMint", (0.35, 1.0, 0.78), metallic=0.0, roughness=0.1,
            emission=(0.30, 1.0, 0.76), emission_strength=4.8, bump_strength=0.0,
        ),
        "emissive_violet": make_mat(
            "Airport_EmissiveViolet", (0.82, 0.48, 1.0), metallic=0.0, roughness=0.1,
            emission=(0.80, 0.44, 1.0), emission_strength=4.8, bump_strength=0.0,
        ),
        "emissive_red": make_mat(
            "Airport_EmissiveRed", (1.0, 0.18, 0.22), metallic=0.0, roughness=0.1,
            emission=(1.0, 0.18, 0.22), emission_strength=4.5, bump_strength=0.0,
        ),
        "emissive_blue": make_mat(
            "Airport_EmissiveBlue", (0.24, 0.56, 1.0), metallic=0.0, roughness=0.1,
            emission=(0.24, 0.56, 1.0), emission_strength=4.5, bump_strength=0.0,
        ),
    }


EMISSIVE_MAT_NAMES = {
    "Airport_EmissiveWarm",
    "Airport_EmissiveMint",
    "Airport_EmissiveViolet",
    "Airport_EmissiveRed",
    "Airport_EmissiveBlue",
}


def setup_bright_daylight_rig() -> dict[str, Any]:
    scene = bpy.context.scene
    rig_col = kit.ensure_collection("_Rig")
    rig_col.hide_render = False

    world = bpy.data.worlds.new("AirportDayWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.38, 0.48, 0.64, 1.0)
    bg.inputs["Strength"].default_value = 0.68

    sun_data = bpy.data.lights.new("AirportKeySun", type="SUN")
    sun_data.energy = 3.9
    sun_data.angle = math.radians(4.5)
    sun_data.color = (1.0, 0.97, 0.92)
    sun_obj = bpy.data.objects.new("AirportKeySun", sun_data)
    sun_obj.rotation_euler = Vector((0.50, 0.60, -1.05)).normalized().to_track_quat("-Z", "Y").to_euler()
    rig_col.objects.link(sun_obj)

    rim_data = bpy.data.lights.new("AirportLavenderRim", type="SUN")
    rim_data.energy = 0.95
    rim_data.angle = math.radians(18.0)
    rim_data.color = (0.74, 0.80, 1.0)
    rim_obj = bpy.data.objects.new("AirportLavenderRim", rim_data)
    rim_obj.rotation_euler = Vector((-0.62, -0.52, -0.68)).normalized().to_track_quat("-Z", "Y").to_euler()
    rig_col.objects.link(rim_obj)

    cam_data = bpy.data.cameras.new("AirportCam")
    cam_data.type = "ORTHO"
    cam_obj = bpy.data.objects.new("AirportCam", cam_data)
    rig_col.objects.link(cam_obj)
    scene.camera = cam_obj

    mesh = bpy.data.meshes.new("AirportShadowCatcherMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=3.0)
    bm.to_mesh(mesh)
    bm.free()
    catcher = bpy.data.objects.new("AirportShadowCatcher", mesh)
    catcher.location = (0.0, 0.0, -0.001)
    catcher.is_shadow_catcher = True
    rig_col.objects.link(catcher)

    return {"cam": cam_obj, "catcher": catcher}


# ---------------------------------------------------------------------------
# 1. Seamless Rectangular Ground Tiles (128x96 after crop, zero Z-fighting)
# ---------------------------------------------------------------------------

def build_tile_grass(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "GrassBase", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass_park"], bevel=0.0)
    for idx, (px, py, sx, sy) in enumerate((
        (-0.25, 0.22, 0.34, 0.24),
        (0.24, -0.20, 0.32, 0.26),
        (-0.14, -0.26, 0.26, 0.18),
    )):
        kit.add_box(col, f"Turf_{idx}", (px, py, 0.001), (sx, sy, 0.004), m["grass_bright"], bevel=0.001)


def build_tile_plaza(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "PlazaGroove", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["violet_plum"], bevel=0.0)
    for sx in (-0.25, 0.25):
        for sy in (-0.25, 0.25):
            kit.add_box(col, f"Paver_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.004), (0.46, 0.46, 0.008), m["sidewalk"], bevel=0.002)
            kit.add_box(col, f"Inlay_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.008), (0.28, 0.28, 0.004), m["pearl_white"], bevel=0.001)


def build_tile_tarmac_apron(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "ApronJoint", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["steel_dark"], bevel=0.0)
    for sx in (-0.25, 0.25):
        for sy in (-0.25, 0.25):
            kit.add_box(col, f"Slab_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.004), (0.47, 0.47, 0.008), m["apron_concrete"], bevel=0.002)
    kit.add_box(col, "TaxiLine", (0.0, 0.0, 0.009), (1.14, 0.028, 0.003), m["line_yellow"], bevel=0.0)
    kit.add_box(col, "MintGuideline", (0.0, -0.34, 0.009), (1.14, 0.022, 0.003), m["mint_fresh"], bevel=0.0)


def build_tile_runway_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "RunwayGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass_park"], bevel=0.0)
    kit.add_box(col, "RunwayAsphalt", (0.0, 0.0, 0.002), (1.14, 0.84, 0.008), m["asphalt"], bevel=0.0)
    for sy in (-0.37, 0.37):
        kit.add_box(col, f"EdgeStripe_{sy:+.2f}", (0.0, sy, 0.008), (1.14, 0.032, 0.003), m["line_white"], bevel=0.0)
        kit.add_cylinder(col, f"EdgeLight_{sy:+.2f}", (0.0, sy * 1.16, 0.015), 0.024, 0.02, m["emissive_mint"], segments=10)
    for dx in (-0.26, 0.26):
        kit.add_box(col, f"CenterDash_{dx:+.2f}", (dx, 0.0, 0.008), (0.28, 0.044, 0.003), m["line_white"], bevel=0.0)


def build_tile_runway_threshold(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """West Runway Threshold (connects East +X to runway_h; rotate 180 for East threshold)."""
    kit.add_box(col, "ThreshGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass_park"], bevel=0.0)
    kit.add_box(col, "ThreshAsphalt", (0.06, 0.0, 0.002), (1.02, 0.84, 0.008), m["asphalt"], bevel=0.0)
    for sy in (-0.37, 0.37):
        kit.add_box(col, f"ThreshEdge_{sy:+.2f}", (0.06, sy, 0.008), (1.02, 0.032, 0.003), m["line_white"], bevel=0.0)
    # Piano-key white threshold bars
    for py in (-0.26, -0.16, -0.06, 0.06, 0.16, 0.26):
        kit.add_box(col, f"Piano_{py:+.2f}", (-0.22, py, 0.008), (0.24, 0.048, 0.003), m["line_white"], bevel=0.0)
        kit.add_cylinder(col, f"ThreshLamp_{py:+.2f}", (-0.42, py, 0.015), 0.022, 0.02, m["emissive_mint"], segments=10)
    kit.add_box(col, "ThreshCenter", (0.28, 0.0, 0.008), (0.26, 0.044, 0.003), m["line_white"], bevel=0.0)


def build_tile_road_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "RoadGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass_park"], bevel=0.0)
    for sy in (-0.385, 0.385):
        kit.add_box(col, f"Sidewalk_{sy:+.2f}", (0.0, sy, 0.007), (1.14, 0.17, 0.016), m["sidewalk"], bevel=0.002)
        kit.add_box(col, f"Curb_{sy:+.2f}", (0.0, sy * 0.79, 0.008), (1.14, 0.024, 0.018), m["pearl_white"], bevel=0.002)
    kit.add_box(col, "Asphalt", (0.0, 0.0, 0.002), (1.14, 0.60, 0.008), m["asphalt"], bevel=0.0)
    for dx in (-0.28, 0.28):
        kit.add_box(col, f"Dash_{dx:+.2f}", (dx, 0.0, 0.008), (0.22, 0.026, 0.003), m["line_yellow"], bevel=0.0)


def build_tile_road_cross(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "CrossGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass_park"], bevel=0.0)
    kit.add_box(col, "AsphaltH", (0.0, 0.0, 0.002), (1.14, 0.60, 0.008), m["asphalt"], bevel=0.0)
    kit.add_box(col, "AsphaltV_N", (0.0, 0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    kit.add_box(col, "AsphaltV_S", (0.0, -0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            kit.add_box(col, f"WalkC_{sx:+.0f}_{sy:+.0f}", (sx * 0.385, sy * 0.385, 0.007), (0.17, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    for off in (-0.20, -0.10, 0.0, 0.10, 0.20):
        for sx in (-0.36, 0.36):
            kit.add_box(col, f"ZebraX_{sx:+.2f}_{off:+.2f}", (sx, off, 0.008), (0.10, 0.042, 0.003), m["line_white"], bevel=0.0)
        for sy in (-0.36, 0.36):
            kit.add_box(col, f"ZebraY_{sy:+.2f}_{off:+.2f}", (off, sy, 0.008), (0.042, 0.10, 0.003), m["line_white"], bevel=0.0)


def build_tile_road_t_south(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "TGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass_park"], bevel=0.0)
    kit.add_box(col, "TAsphaltH", (0.0, 0.0, 0.002), (1.14, 0.60, 0.008), m["asphalt"], bevel=0.0)
    kit.add_box(col, "TAsphaltS", (0.0, -0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    kit.add_box(col, "WalkN", (0.0, 0.385, 0.007), (1.14, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    kit.add_box(col, "CurbN", (0.0, 0.305, 0.008), (1.14, 0.024, 0.018), m["pearl_white"], bevel=0.002)
    for sx in (-0.385, 0.385):
        kit.add_box(col, f"WalkS_{sx:+.2f}", (sx, -0.385, 0.007), (0.17, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    for off in (-0.20, -0.10, 0.0, 0.10, 0.20):
        kit.add_box(col, f"ZebraS_{off:+.2f}", (off, -0.36, 0.008), (0.042, 0.10, 0.003), m["line_white"], bevel=0.0)
    for dx in (-0.40, 0.40):
        kit.add_box(col, f"DashT_{dx:+.2f}", (dx, 0.0, 0.008), (0.16, 0.026, 0.003), m["line_yellow"], bevel=0.0)


# ---------------------------------------------------------------------------
# 2. Hero 2x2 Airport Buildings & Passenger Airliners (384x384)
# ---------------------------------------------------------------------------

def build_bldg_airport_terminal(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Modern Pastel Mint & Violet Civilian Airport Terminal with Jetway (2x2)."""
    kit.add_box(col, "Term_Plinth", (0.0, 0.0, 0.04), (1.86, 1.80, 0.08), m["apron_concrete"], bevel=0.01, taper_top=0.98)
    kit.add_box(col, "Term_Curb", (0.0, -0.76, 0.085), (1.68, 0.24, 0.02), m["sidewalk"], bevel=0.004)
    # Main glass concourse + violet structural columns
    kit.add_box(col, "Term_Body", (0.0, -0.05, 0.28), (1.64, 0.88, 0.40), m["pearl_white"], bevel=0.014)
    kit.add_box(col, "Term_GlassF", (0.0, -0.495, 0.28), (1.42, 0.04, 0.28), m["glass_tint"], bevel=0.004)
    kit.add_box(col, "Term_GlowBand", (0.0, -0.47, 0.26), (1.36, 0.04, 0.12), m["emissive_warm"], bevel=0.003)
    for rx in (-0.64, -0.32, 0.0, 0.32, 0.64):
        kit.add_box(col, f"Term_Rib_{rx:+.2f}", (rx, -0.05, 0.50), (0.08, 1.04, 0.14), m["violet_royal"], bevel=0.008)
    # Sweeping Mint-Green Canopy Roof + Skylight Dome
    kit.add_box(col, "Term_CanopyMain", (0.0, -0.06, 0.54), (1.76, 1.06, 0.10), m["mint_pastel"], bevel=0.02, taper_top=0.88)
    kit.add_box(col, "Term_CanopyTrim", (0.0, -0.58, 0.52), (1.72, 0.06, 0.05), m["violet_lilac"], bevel=0.006)
    kit.add_cylinder(col, "Term_Skylight", (0.0, -0.06, 0.63), 0.26, 0.10, m["mint_fresh"], segments=20, bevel=0.008)
    kit.add_torus_ring(col, "Term_SkylightGlow", (0.0, -0.06, 0.63), 0.265, 0.018, m["emissive_mint"], segments=24)
    # Glowing Arrivals/Departures Sign + South Drop-off Awning
    kit.add_box(col, "Term_DropAwning", (0.0, -0.62, 0.34), (0.96, 0.26, 0.045), m["violet_lavender"], bevel=0.006, rot_euler=(0.18, 0, 0))
    kit.add_box(col, "Term_Sign", (0.0, -0.54, 0.44), (0.72, 0.04, 0.08), m["violet_plum"], bevel=0.004)
    kit.add_box(col, "Term_SignGlow", (0.0, -0.562, 0.44), (0.60, 0.015, 0.04), m["emissive_mint"], bevel=0.001)
    # North Boarding Jetway Bridge extending toward parked airliner
    kit.add_box(col, "Term_Jetway", (0.36, 0.58, 0.28), (0.20, 0.48, 0.18), m["pearl_white"], bevel=0.01)
    kit.add_box(col, "Term_JetwayStripe", (0.36, 0.58, 0.28), (0.21, 0.44, 0.05), m["mint_fresh"], bevel=0.003)
    kit.add_cylinder(col, "Term_JetwayPier", (0.36, 0.72, 0.14), 0.055, 0.22, m["steel_dark"], segments=12)


def build_bldg_control_tower(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Airport ATC Control Tower & Operations Base (2x2, max z ~ 1.60)."""
    kit.add_box(col, "ATC_Plinth", (0.0, 0.0, 0.04), (1.76, 1.76, 0.08), m["apron_concrete"], bevel=0.01, taper_top=0.97)
    # 2-story lavender/white ground operations building
    kit.add_box(col, "ATC_OpsBase", (-0.12, 0.04, 0.24), (1.28, 1.12, 0.34), m["pearl_white"], bevel=0.014)
    kit.add_box(col, "ATC_OpsBelt", (-0.12, 0.04, 0.22), (1.31, 1.15, 0.10), m["violet_lavender"], bevel=0.008)
    kit.add_box(col, "ATC_OpsWin", (-0.12, -0.525, 0.28), (0.96, 0.03, 0.12), m["emissive_warm"], bevel=0.003)
    kit.add_box(col, "ATC_OpsRoof", (-0.12, 0.04, 0.44), (1.34, 1.18, 0.07), m["mint_fresh"], bevel=0.01)

    # Tall tapered octagonal tower shaft
    kit.add_cylinder(col, "ATC_ShaftBase", (0.14, 0.08, 0.64), 0.28, 0.44, m["pearl_white"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.01)
    kit.add_cylinder(col, "ATC_ShaftUpper", (0.14, 0.08, 0.96), 0.23, 0.36, m["mint_pastel"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.01)
    # Cantilevered 360-deg violet-tinted glass control cab
    kit.add_cylinder(col, "ATC_Deck", (0.14, 0.08, 1.18), 0.36, 0.09, m["violet_royal"], segments=16, bevel=0.008)
    kit.add_cone(col, "ATC_CabGlass", (0.14, 0.08, 1.32), 0.32, 0.39, 0.20, m["glass_tint"], segments=16)
    kit.add_torus_ring(col, "ATC_CabGlow", (0.14, 0.08, 1.31), 0.34, 0.016, m["emissive_mint"], segments=24)
    kit.add_cylinder(col, "ATC_Roof", (0.14, 0.08, 1.44), 0.43, 0.07, m["mint_fresh"], segments=16, bevel=0.01)
    # Radar scanner + aviation beacons
    kit.add_cylinder(col, "ATC_RadarMast", (0.14, 0.08, 1.52), 0.04, 0.12, m["chrome"], segments=10)
    kit.add_box(col, "ATC_RadarBar", (0.14, 0.08, 1.59), (0.34, 0.06, 0.05), m["pearl_white"], bevel=0.006)
    kit.add_sphere(col, "ATC_Beacon", (0.14, 0.08, 1.64), 0.032, m["emissive_red"])


def build_bldg_aircraft_hangar(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Curved Mint & Violet Aircraft Maintenance Hangar (2x2)."""
    kit.add_box(col, "Hang_Plinth", (0.0, 0.0, 0.04), (1.84, 1.80, 0.08), m["apron_concrete"], bevel=0.01, taper_top=0.97)
    # Side royal-violet workshop wings
    for sx in (-0.64, 0.64):
        kit.add_box(col, f"Hang_Wing_{sx:+.2f}", (sx, 0.04, 0.28), (0.34, 1.36, 0.40), m["violet_royal"], bevel=0.01)
        kit.add_box(col, f"Hang_Stripe_{sx:+.2f}", (sx, -0.645, 0.28), (0.28, 0.03, 0.10), m["mint_pastel"], bevel=0.003)
    # Main arched mint & pearl hangar bay
    kit.add_box(col, "Hang_Back", (0.0, 0.56, 0.34), (1.16, 0.28, 0.52), m["pearl_white"], bevel=0.01)
    kit.add_box(col, "Hang_InteriorGlow", (0.0, 0.38, 0.30), (0.86, 0.04, 0.28), m["emissive_warm"], bevel=0.004)
    kit.add_cylinder(col, "Hang_Vault", (0.0, 0.04, 0.52), 0.56, 1.34, m["mint_pastel"], segments=20, rot_euler=(math.pi * 0.5, 0, 0), bevel=0.01)
    for ry in (-0.45, -0.15, 0.15, 0.45):
        kit.add_cylinder(col, f"Hang_Rib_{ry:+.2f}", (0.0, ry, 0.52), 0.575, 0.07, m["violet_lavender"], segments=20, rot_euler=(math.pi * 0.5, 0, 0))
    # Windsock pole
    kit.add_cylinder(col, "Hang_SockPole", (0.76, -0.66, 0.44), 0.018, 0.72, m["chrome"], segments=10)
    kit.add_cone(col, "Hang_Windsock", (0.86, -0.66, 0.76), 0.048, 0.022, 0.18, m["coral_accent"], segments=12, rot_euler=(0, math.pi * 0.5, 0))


def _build_airliner_common(
    col: bpy.types.Collection,
    m: dict[str, bpy.types.Material],
    livery_primary: bpy.types.Material,
    livery_accent: bpy.types.Material,
    nav_glow: bpy.types.Material,
) -> None:
    """Shared sleek wide-body commercial passenger jet (faces +X East, wingspan ~1.62)."""
    # Fuselage (pearl white upper + livery belly)
    kit.add_cylinder(col, "FuseMain", (-0.02, 0.0, 0.28), 0.155, 1.24, m["pearl_white"], segments=22, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_box(col, "FuseBelly", (-0.02, 0.0, 0.20), (1.16, 0.22, 0.10), livery_primary, bevel=0.03)
    kit.add_box(col, "FuseCheatline", (-0.02, 0.0, 0.28), (1.18, 0.315, 0.035), livery_accent, bevel=0.004)
    # Nose cone & tail cone
    kit.add_cone(col, "NoseCone", (0.72, 0.0, 0.27), 0.152, 0.03, 0.26, m["pearl_white"], segments=20, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_cone(col, "TailCone", (-0.74, 0.0, 0.29), 0.03, 0.152, 0.24, livery_primary, segments=20, rot_euler=(0, math.pi * 0.5, 0))
    # Cockpit wraparound windshield & glowing cabin window strip
    kit.add_box(col, "CockpitGlass", (0.64, 0.0, 0.33), (0.11, 0.18, 0.065), m["glass_tint"], bevel=0.01)
    kit.add_box(col, "CabinWindows", (0.04, 0.0, 0.315), (0.96, 0.318, 0.028), m["emissive_warm"], bevel=0.002)

    # Swept main wings + winglets + twin turbofan engines
    for sy in (-1.0, 1.0):
        kit.add_box(
            col, f"Wing_{sy:+.0f}", (-0.04, sy * 0.44, 0.23),
            (0.32, 0.72, 0.036), m["pearl_white"], bevel=0.008, rot_euler=(0, 0, sy * -0.32),
        )
        kit.add_box(
            col, f"Winglet_{sy:+.0f}", (-0.19, sy * 0.79, 0.29),
            (0.12, 0.025, 0.12), livery_primary, bevel=0.004, rot_euler=(sy * 0.22, 0, sy * -0.32),
        )
        kit.add_sphere(col, f"WingTipLight_{sy:+.0f}", (-0.21, sy * 0.81, 0.35), 0.02, nav_glow if sy > 0 else m["emissive_red"])
        # Underwing jet engine pod + chrome intake ring
        kit.add_cylinder(col, f"EnginePod_{sy:+.0f}", (0.08, sy * 0.32, 0.17), 0.072, 0.28, livery_primary, segments=16, rot_euler=(0, math.pi * 0.5, 0))
        kit.add_cylinder(col, f"EngineIntake_{sy:+.0f}", (0.22, sy * 0.32, 0.17), 0.076, 0.03, m["chrome"], segments=16, rot_euler=(0, math.pi * 0.5, 0))
        # Tail horizontal stabilizer
        kit.add_box(
            col, f"HStab_{sy:+.0f}", (-0.76, sy * 0.19, 0.32),
            (0.16, 0.30, 0.026), m["pearl_white"], bevel=0.005, rot_euler=(0, 0, sy * -0.36),
        )

    # Tall swept vertical tailfin
    kit.add_box(col, "TailFin", (-0.74, 0.0, 0.50), (0.24, 0.036, 0.34), livery_primary, bevel=0.008, rot_euler=(0, -0.32, 0), taper_top=0.68)
    kit.add_sphere(col, "TailBeacon", (-0.78, 0.0, 0.67), 0.022, m["emissive_red"])
    # Landing gear struts
    for gx, gy in ((0.48, 0.0), (-0.06, -0.14), (-0.06, 0.14)):
        kit.add_cylinder(col, f"Gear_{gx:.2f}_{gy:.2f}", (gx, gy, 0.07), 0.018, 0.12, m["steel_dark"], segments=8)
        kit.add_cylinder(col, f"Tire_{gx:.2f}_{gy:.2f}", (gx, gy, 0.035), 0.035, 0.03, m["steel_dark"], segments=12, rot_euler=(math.pi * 0.5, 0, 0))


def build_airliner_mint(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _build_airliner_common(col, m, m["mint_fresh"], m["mint_pastel"], m["emissive_mint"])


def build_airliner_violet(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _build_airliner_common(col, m, m["violet_royal"], m["violet_lilac"], m["emissive_violet"])


# ---------------------------------------------------------------------------
# 3. 1x1 Regional Jet, People, Cars, Emergency, Buses, Food & Ice Cream (256)
# ---------------------------------------------------------------------------

def build_airliner_lilac(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Compact regional commuter jet in pearl-white & pastel lilac (1x1)."""
    kit.add_cylinder(col, "RegFuse", (0.0, 0.0, 0.18), 0.095, 0.72, m["pearl_white"], segments=18, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_cone(col, "RegNose", (0.43, 0.0, 0.175), 0.092, 0.02, 0.16, m["pearl_white"], segments=16, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_box(col, "RegStripe", (0.0, 0.0, 0.18), (0.68, 0.195, 0.026), m["violet_lilac"], bevel=0.002)
    kit.add_box(col, "RegCockpit", (0.37, 0.0, 0.215), (0.08, 0.11, 0.045), m["glass_tint"], bevel=0.006)
    for sy in (-1.0, 1.0):
        kit.add_box(col, f"RegWing_{sy:+.0f}", (-0.02, sy * 0.26, 0.15), (0.20, 0.42, 0.025), m["pearl_white"], bevel=0.005, rot_euler=(0, 0, sy * -0.28))
        kit.add_cylinder(col, f"RegEng_{sy:+.0f}", (-0.24, sy * 0.12, 0.23), 0.04, 0.16, m["violet_lavender"], segments=12, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_box(col, "RegTail", (-0.34, 0.0, 0.34), (0.15, 0.026, 0.22), m["violet_royal"], bevel=0.005, rot_euler=(0, -0.3, 0), taper_top=0.68)


def build_veh_airport_tug(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Airport Pushback Tractor + Baggage Cart with Mint/Violet Suitcases."""
    kit.add_box(col, "TugBody", (0.24, 0.0, 0.09), (0.34, 0.22, 0.12), m["sunny_gold"], bevel=0.01)
    kit.add_box(col, "TugCab", (0.22, 0.0, 0.18), (0.18, 0.19, 0.10), m["glass_tint"], bevel=0.008)
    kit.add_cylinder(col, "TugBeacon", (0.22, 0.0, 0.25), 0.025, 0.03, m["emissive_warm"], segments=10)
    kit.add_box(col, "TowBar", (-0.02, 0.0, 0.07), (0.22, 0.03, 0.02), m["steel_dark"], bevel=0.002)
    kit.add_box(col, "CartDeck", (-0.25, 0.0, 0.07), (0.32, 0.22, 0.04), m["mint_fresh"], bevel=0.004)
    for idx, (lx, ly, lz, lmat) in enumerate((
        (-0.32, -0.04, 0.13, m["violet_royal"]),
        (-0.20, 0.04, 0.13, m["mint_pastel"]),
        (-0.26, 0.0, 0.20, m["violet_lilac"]),
    )):
        kit.add_box(col, f"Bag_{idx}", (lx, ly, lz), (0.11, 0.08, 0.07), lmat, bevel=0.004)
    for wx in (-0.34, -0.16, 0.14, 0.34):
        for wy in (-0.11, 0.11):
            kit.add_cylinder(col, f"TugWheel_{wx:+.2f}_{wy:+.2f}", (wx, wy, 0.042), 0.04, 0.03, m["steel_dark"], segments=10, rot_euler=(math.pi * 0.5, 0, 0))


def _add_stylized_person(
    col: bpy.types.Collection,
    tag: str,
    pos: tuple[float, float],
    shirt_mat: bpy.types.Material,
    pants_mat: bpy.types.Material,
    skin_mat: bpy.types.Material,
    scale: float = 1.0,
    suitcase_mat: bpy.types.Material | None = None,
) -> None:
    px, py = pos
    kit.add_cylinder(col, f"{tag}_Legs", (px, py, 0.07 * scale), 0.036 * scale, 0.13 * scale, pants_mat, segments=10)
    kit.add_cylinder(col, f"{tag}_Torso", (px, py, 0.18 * scale), 0.048 * scale, 0.12 * scale, shirt_mat, segments=12)
    kit.add_sphere(col, f"{tag}_Head", (px, py, 0.275 * scale), 0.042 * scale, skin_mat)
    if suitcase_mat is not None:
        kit.add_box(col, f"{tag}_Case", (px + 0.07 * scale, py - 0.02, 0.065 * scale), (0.055 * scale, 0.08 * scale, 0.11 * scale), suitcase_mat, bevel=0.005)


def build_people_travelers(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_stylized_person(col, "Trav1", (-0.22, 0.12), m["mint_fresh"], m["violet_plum"], m["skin_light"], 1.05, m["violet_lilac"])
    _add_stylized_person(col, "Trav2", (0.12, 0.18), m["violet_royal"], m["pearl_white"], m["skin_warm"], 1.00, m["mint_pastel"])
    _add_stylized_person(col, "Trav3", (-0.06, -0.16), m["violet_lilac"], m["steel_dark"], m["skin_light"], 0.96, m["coral_accent"])
    _add_stylized_person(col, "Trav4", (0.24, -0.10), m["coral_accent"], m["violet_plum"], m["skin_warm"], 1.02, m["mint_fresh"])


def build_people_crowd_plaza(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_stylized_person(col, "Ped1", (-0.24, 0.14), m["violet_lavender"], m["pearl_white"], m["skin_light"], 1.02)
    _add_stylized_person(col, "Ped2", (-0.04, 0.20), m["mint_pastel"], m["violet_plum"], m["skin_warm"], 0.96)
    _add_stylized_person(col, "Ped3", (0.20, 0.10), m["violet_royal"], m["sidewalk"], m["skin_light"], 1.04)
    _add_stylized_person(col, "Ped4", (-0.14, -0.16), m["sunny_gold"], m["steel_dark"], m["skin_warm"], 0.94)
    _add_stylized_person(col, "Ped5", (0.16, -0.18), m["mint_fresh"], m["violet_royal"], m["skin_light"], 1.00)


def build_people_crew(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    for idx, (cx, cy) in enumerate(((-0.20, 0.10), (0.04, -0.12), (0.22, 0.08))):
        _add_stylized_person(col, f"Crew{idx}", (cx, cy), m["sunny_gold"], m["mint_deep"], m["skin_warm"], 1.04)
        kit.add_sphere(col, f"CrewHelmet_{idx}", (cx, cy, 0.305), 0.046, m["pearl_white"])
        kit.add_box(col, f"CrewWand_{idx}", (cx + 0.055, cy, 0.19), (0.015, 0.015, 0.07), m["emissive_mint"], bevel=0.001)


def _add_car_wheels(col: bpy.types.Collection, m: dict[str, bpy.types.Material], xs: tuple[float, float], y_off: float, rad: float = 0.052) -> None:
    for wx in xs:
        for wy in (-y_off, y_off):
            kit.add_cylinder(col, f"Wheel_{wx:+.2f}_{wy:+.2f}", (wx, wy, rad), rad, 0.04, m["steel_dark"], segments=12, rot_euler=(math.pi * 0.5, 0, 0))


def build_veh_hatchback_mint(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_car_wheels(col, m, (-0.17, 0.17), 0.135)
    kit.add_box(col, "HatchBody", (0.0, 0.0, 0.11), (0.52, 0.25, 0.11), m["mint_fresh"], bevel=0.016, taper_top=0.92)
    kit.add_box(col, "HatchCabin", (-0.04, 0.0, 0.195), (0.28, 0.21, 0.09), m["glass_tint"], bevel=0.012, taper_top=0.82)
    kit.add_box(col, "HatchRoof", (-0.04, 0.0, 0.245), (0.22, 0.19, 0.02), m["mint_pastel"], bevel=0.006)
    for sy in (-0.08, 0.08):
        kit.add_sphere(col, f"Head_{sy:+.2f}", (0.26, sy, 0.11), 0.02, m["emissive_warm"])


def build_veh_suv_violet(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_car_wheels(col, m, (-0.21, 0.21), 0.15, rad=0.058)
    kit.add_box(col, "SUVBody", (0.0, 0.0, 0.13), (0.62, 0.28, 0.13), m["violet_royal"], bevel=0.016, taper_top=0.94)
    kit.add_box(col, "SUVCabin", (-0.05, 0.0, 0.23), (0.38, 0.24, 0.10), m["glass_tint"], bevel=0.012, taper_top=0.86)
    kit.add_box(col, "SUVRoof", (-0.05, 0.0, 0.285), (0.34, 0.22, 0.024), m["violet_lilac"], bevel=0.006)
    for sy in (-0.09, 0.09):
        kit.add_sphere(col, f"Head_{sy:+.2f}", (0.31, sy, 0.13), 0.022, m["emissive_warm"])


def build_veh_convertible_lilac(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_car_wheels(col, m, (-0.18, 0.18), 0.13)
    kit.add_box(col, "ConvBody", (0.0, 0.0, 0.10), (0.56, 0.25, 0.10), m["violet_lilac"], bevel=0.016, taper_top=0.92)
    kit.add_box(col, "ConvInterior", (-0.03, 0.0, 0.145), (0.24, 0.18, 0.04), m["pearl_white"], bevel=0.006)
    kit.add_box(col, "ConvWindshield", (0.11, 0.0, 0.185), (0.04, 0.20, 0.07), m["glass_tint"], bevel=0.004, rot_euler=(0, -0.45, 0))
    for sy in (-0.08, 0.08):
        kit.add_sphere(col, f"Head_{sy:+.2f}", (0.28, sy, 0.10), 0.02, m["emissive_warm"])


def build_veh_taxi_mint(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _add_car_wheels(col, m, (-0.18, 0.18), 0.135)
    kit.add_box(col, "TaxiBody", (0.0, 0.0, 0.105), (0.56, 0.25, 0.10), m["mint_pastel"], bevel=0.014)
    kit.add_box(col, "TaxiStripe", (0.0, 0.0, 0.11), (0.50, 0.258, 0.032), m["violet_plum"], bevel=0.002)
    kit.add_box(col, "TaxiCabin", (-0.02, 0.0, 0.185), (0.28, 0.21, 0.085), m["glass_tint"], bevel=0.01, taper_top=0.82)
    kit.add_box(col, "TaxiSign", (-0.02, 0.0, 0.245), (0.08, 0.11, 0.036), m["emissive_warm"], bevel=0.004)


def build_veh_ambulance(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Pearl-White Ambulance with Mint/Coral Stripes & Red Medical Cross."""
    _add_car_wheels(col, m, (-0.23, 0.22), 0.15, rad=0.056)
    kit.add_box(col, "AmbBox", (-0.08, 0.0, 0.19), (0.52, 0.29, 0.24), m["pearl_white"], bevel=0.014)
    kit.add_box(col, "AmbCab", (0.23, 0.0, 0.15), (0.22, 0.27, 0.16), m["pearl_white"], bevel=0.012, taper_top=0.90)
    kit.add_box(col, "AmbGlass", (0.33, 0.0, 0.185), (0.03, 0.22, 0.08), m["glass_tint"], bevel=0.003)
    kit.add_box(col, "AmbMintStripe", (-0.06, 0.0, 0.12), (0.58, 0.298, 0.05), m["mint_fresh"], bevel=0.003)
    kit.add_box(col, "AmbRedStripe", (-0.08, 0.0, 0.16), (0.53, 0.296, 0.025), m["coral_accent"], bevel=0.002)
    # Red Cross on roof & both sides
    kit.add_box(col, "AmbRoofCrossX", (-0.08, 0.0, 0.314), (0.14, 0.045, 0.012), m["coral_accent"], bevel=0.001)
    kit.add_box(col, "AmbRoofCrossY", (-0.08, 0.0, 0.314), (0.045, 0.14, 0.012), m["coral_accent"], bevel=0.001)
    kit.add_box(col, "AmbSideCrossH", (-0.08, 0.0, 0.23), (0.11, 0.30, 0.03), m["coral_accent"], bevel=0.001)
    kit.add_box(col, "AmbSideCrossV", (-0.08, 0.0, 0.23), (0.03, 0.30, 0.11), m["coral_accent"], bevel=0.001)
    # Glowing Red & Blue emergency lightbar
    kit.add_box(col, "AmbLightR", (0.20, -0.06, 0.245), (0.05, 0.09, 0.036), m["emissive_red"], bevel=0.003)
    kit.add_box(col, "AmbLightB", (0.20, 0.06, 0.245), (0.05, 0.09, 0.036), m["emissive_blue"], bevel=0.003)


def build_veh_garbage_truck(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Eco Recycling & Municipal Garbage Truck in Mint + Lavender."""
    _add_car_wheels(col, m, (-0.28, -0.10, 0.24), 0.155, rad=0.058)
    kit.add_box(col, "GarbChassis", (0.0, 0.0, 0.09), (0.76, 0.27, 0.05), m["steel_dark"], bevel=0.005)
    kit.add_box(col, "GarbCab", (0.25, 0.0, 0.19), (0.22, 0.28, 0.20), m["mint_fresh"], bevel=0.012)
    kit.add_box(col, "GarbWind", (0.355, 0.0, 0.22), (0.025, 0.23, 0.09), m["glass_tint"], bevel=0.002)
    kit.add_box(col, "GarbBeacon", (0.25, 0.0, 0.305), (0.06, 0.10, 0.03), m["emissive_warm"], bevel=0.003)
    # Large sloped compactor hopper
    kit.add_box(col, "GarbBody", (-0.11, 0.0, 0.22), (0.48, 0.30, 0.24), m["mint_deep"], bevel=0.012, taper_top=0.92)
    kit.add_box(col, "GarbStripe", (-0.11, 0.0, 0.23), (0.46, 0.306, 0.05), m["violet_lavender"], bevel=0.003)
    kit.add_box(col, "GarbScoop", (-0.36, 0.0, 0.17), (0.10, 0.28, 0.16), m["mint_pastel"], bevel=0.008, rot_euler=(0, 0.3, 0))


def _build_bus_common(
    col: bpy.types.Collection,
    m: dict[str, bpy.types.Material],
    body_mat: bpy.types.Material,
    stripe_mat: bpy.types.Material,
    sign_glow: bpy.types.Material,
) -> None:
    _add_car_wheels(col, m, (-0.28, 0.26), 0.155, rad=0.056)
    kit.add_box(col, "BusBody", (0.0, 0.0, 0.20), (0.86, 0.29, 0.26), body_mat, bevel=0.014, taper_top=0.96)
    kit.add_box(col, "BusStripe", (0.0, 0.0, 0.14), (0.87, 0.296, 0.055), stripe_mat, bevel=0.003)
    kit.add_box(col, "BusWinBand", (0.02, 0.0, 0.24), (0.80, 0.295, 0.10), m["glass_tint"], bevel=0.004)
    kit.add_box(col, "BusInteriorGlow", (0.0, 0.0, 0.24), (0.72, 0.26, 0.06), m["emissive_warm"], bevel=0.002)
    kit.add_box(col, "BusSign", (0.425, 0.0, 0.30), (0.02, 0.18, 0.036), sign_glow, bevel=0.002)
    for ax in (-0.18, 0.14):
        kit.add_box(col, f"BusAC_{ax:+.2f}", (ax, 0.0, 0.34), (0.16, 0.18, 0.035), m["pearl_white"], bevel=0.006)
    for sy in (-0.09, 0.09):
        kit.add_sphere(col, f"BusHead_{sy:+.2f}", (0.43, sy, 0.11), 0.022, m["emissive_warm"])


def build_veh_bus_violet(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _build_bus_common(col, m, m["violet_royal"], m["violet_lilac"], m["emissive_violet"])


def build_veh_bus_mint(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    _build_bus_common(col, m, m["mint_fresh"], m["mint_pastel"], m["emissive_mint"])


def build_veh_icecream_van(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Mint & Lilac Ice Cream Van with Giant Swirled Soft-Serve Cone on Roof."""
    _add_car_wheels(col, m, (-0.21, 0.20), 0.145, rad=0.052)
    kit.add_box(col, "IC_Lower", (-0.04, 0.0, 0.14), (0.64, 0.28, 0.14), m["violet_lilac"], bevel=0.014)
    kit.add_box(col, "IC_Upper", (-0.07, 0.0, 0.25), (0.54, 0.27, 0.13), m["mint_pastel"], bevel=0.014)
    kit.add_box(col, "IC_CabGlass", (0.27, 0.0, 0.20), (0.04, 0.22, 0.09), m["glass_tint"], bevel=0.004)
    # Serving window & striped awning on South side (-Y)
    kit.add_box(col, "IC_Window", (-0.08, -0.14, 0.23), (0.28, 0.02, 0.10), m["emissive_warm"], bevel=0.003)
    kit.add_box(col, "IC_Awning", (-0.08, -0.19, 0.29), (0.34, 0.10, 0.025), m["violet_royal"], bevel=0.003, rot_euler=(0.35, 0, 0))
    # Giant 3D Swirled Ice Cream Cone on the roof!
    kit.add_cone(col, "IC_WaffleCone", (-0.08, 0.0, 0.37), 0.02, 0.085, 0.14, m["cream_waffle"], segments=14)
    kit.add_sphere(col, "IC_ScoopMint", (-0.08, 0.0, 0.45), 0.09, m["mint_fresh"])
    kit.add_sphere(col, "IC_ScoopLilac", (-0.08, 0.0, 0.52), 0.068, m["violet_lilac"])
    kit.add_sphere(col, "IC_CherryTop", (-0.08, 0.0, 0.585), 0.025, m["coral_accent"])


def build_veh_food_truck_violet(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Royal Violet & Lilac Gourmet Street Food Truck with Serving Hatch."""
    _add_car_wheels(col, m, (-0.22, 0.22), 0.15, rad=0.054)
    kit.add_box(col, "FT_Body", (-0.06, 0.0, 0.20), (0.64, 0.29, 0.24), m["violet_royal"], bevel=0.014)
    kit.add_box(col, "FT_Cab", (0.28, 0.0, 0.16), (0.14, 0.27, 0.16), m["violet_lavender"], bevel=0.01)
    kit.add_box(col, "FT_CabGlass", (0.345, 0.0, 0.195), (0.025, 0.22, 0.085), m["glass_tint"], bevel=0.003)
    kit.add_box(col, "FT_CounterGlow", (-0.08, -0.148, 0.21), (0.36, 0.02, 0.12), m["emissive_warm"], bevel=0.003)
    kit.add_box(col, "FT_Awning", (-0.08, -0.20, 0.29), (0.42, 0.12, 0.028), m["mint_fresh"], bevel=0.004, rot_euler=(0.35, 0, 0))
    # Rooftop glowing menu sign
    kit.add_box(col, "FT_RoofBoard", (-0.06, 0.0, 0.38), (0.44, 0.05, 0.11), m["violet_plum"], bevel=0.004)
    kit.add_box(col, "FT_RoofGlow", (-0.06, -0.028, 0.38), (0.36, 0.015, 0.065), m["emissive_violet"], bevel=0.002)


def build_prop_icecream_cart(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Charming Gelato & Ice Cream Pushcart under Lilac/Mint Umbrella + Bistro Table."""
    kit.add_box(col, "CartBox", (-0.08, 0.0, 0.11), (0.30, 0.20, 0.14), m["mint_fresh"], bevel=0.008)
    kit.add_box(col, "CartTop", (-0.08, 0.0, 0.19), (0.32, 0.22, 0.03), m["pearl_white"], bevel=0.004)
    kit.add_cylinder(col, "CartWheel", (-0.16, -0.11, 0.055), 0.055, 0.025, m["cream_waffle"], segments=14, rot_euler=(math.pi * 0.5, 0, 0))
    kit.add_cylinder(col, "CartPole", (-0.08, 0.02, 0.34), 0.015, 0.30, m["chrome"], segments=8)
    kit.add_cone(col, "CartUmbrella", (-0.08, 0.02, 0.50), 0.26, 0.02, 0.11, m["violet_lilac"], segments=12)
    kit.add_torus_ring(col, "CartUmbTrim", (-0.08, 0.02, 0.45), 0.255, 0.016, m["mint_pastel"], segments=16)
    # Bistro table & two stools
    kit.add_cylinder(col, "TablePost", (0.24, -0.08, 0.08), 0.02, 0.14, m["steel_dark"], segments=10)
    kit.add_cylinder(col, "TableTop", (0.24, -0.08, 0.16), 0.11, 0.02, m["pearl_white"], segments=16)
    for sx in (0.14, 0.34):
        kit.add_cylinder(col, f"Stool_{sx:.2f}", (sx, -0.16, 0.05), 0.04, 0.09, m["violet_lavender"], segments=12)


def build_prop_food_stall(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Cozy Mint & Violet Street Food & Smoothie Kiosk."""
    kit.add_box(col, "StallPad", (0.0, 0.0, 0.015), (0.74, 0.64, 0.03), m["sidewalk"], bevel=0.004)
    kit.add_box(col, "StallBase", (0.0, 0.04, 0.14), (0.54, 0.36, 0.22), m["violet_royal"], bevel=0.008)
    kit.add_box(col, "StallCounter", (0.0, -0.14, 0.24), (0.56, 0.10, 0.03), m["pearl_white"], bevel=0.004)
    kit.add_box(col, "StallGlow", (0.0, -0.14, 0.32), (0.44, 0.04, 0.11), m["emissive_warm"], bevel=0.003)
    for sx in (-0.24, 0.24):
        kit.add_box(col, f"StallPost_{sx:+.2f}", (sx, -0.12, 0.34), (0.04, 0.04, 0.22), m["mint_fresh"], bevel=0.003)
    kit.add_box(col, "StallRoof", (0.0, 0.0, 0.46), (0.62, 0.46, 0.08), m["mint_fresh"], bevel=0.01, taper_top=0.72)
    kit.add_box(col, "StallSign", (0.0, -0.16, 0.54), (0.40, 0.04, 0.08), m["emissive_mint"], bevel=0.003)


def build_prop_bus_stop(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Modern Pastel Glass & Mint/Violet Transit Bus Shelter."""
    kit.add_box(col, "StopPad", (0.0, 0.0, 0.015), (0.76, 0.46, 0.03), m["sidewalk"], bevel=0.004)
    kit.add_box(col, "StopBack", (0.0, 0.14, 0.20), (0.58, 0.03, 0.32), m["glass_tint"], bevel=0.004)
    kit.add_box(col, "StopRoof", (0.0, 0.02, 0.38), (0.64, 0.32, 0.04), m["mint_pastel"], bevel=0.008)
    kit.add_box(col, "StopBench", (-0.06, 0.06, 0.09), (0.36, 0.10, 0.03), m["violet_lilac"], bevel=0.003)
    kit.add_box(col, "StopMapBox", (0.28, 0.06, 0.20), (0.08, 0.14, 0.26), m["violet_royal"], bevel=0.004)
    kit.add_box(col, "StopMapGlow", (0.28, -0.012, 0.22), (0.05, 0.015, 0.16), m["emissive_mint"], bevel=0.002)


def build_prop_tree_mint_blossom(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Ornamental City Park Trees (Mint Canopy + Pastel Lavender Blossom Tree)."""
    trees = [
        ((-0.22, 0.16), 0.24, m["mint_fresh"], m["mint_pastel"]),
        ((0.22, 0.08), 0.23, m["violet_lilac"], m["violet_lavender"]),
        ((-0.02, -0.18), 0.20, m["grass_bright"], m["mint_fresh"]),
    ]
    for idx, ((tx, ty), rad, mat_a, mat_b) in enumerate(trees):
        kit.add_cone(col, f"BlossomTrunk_{idx}", (tx, ty, 0.14), 0.042, 0.026, 0.28, m["bark"], segments=10)
        kit.add_sphere(col, f"BlossomA_{idx}", (tx, ty, 0.36), rad, mat_a, scale=(1.0, 1.0, 0.88))
        kit.add_sphere(col, f"BlossomB_{idx}", (tx + 0.05, ty - 0.03, 0.44), rad * 0.72, mat_b, scale=(1.0, 1.0, 0.85))


def build_prop_lamp_pastel(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_cylinder(col, "LampBase", (-0.08, 0.0, 0.04), 0.045, 0.08, m["violet_plum"], segments=12)
    kit.add_cylinder(col, "LampPole", (-0.08, 0.0, 0.28), 0.018, 0.46, m["violet_royal"], segments=10)
    kit.add_box(col, "LampArm", (-0.08, 0.0, 0.49), (0.22, 0.025, 0.025), m["mint_pastel"], bevel=0.002)
    for gx in (-0.18, 0.02):
        kit.add_sphere(col, f"Globe_{gx:+.2f}", (gx, 0.0, 0.53), 0.042, m["emissive_warm"])
    kit.add_box(col, "PlanterBox", (0.16, -0.02, 0.06), (0.22, 0.16, 0.09), m["pearl_white"], bevel=0.004)
    kit.add_sphere(col, "PlanterBloom", (0.16, -0.02, 0.12), 0.08, m["violet_lilac"])


# ---------------------------------------------------------------------------
# Portable .glb Export Helper
# ---------------------------------------------------------------------------

def export_collection_glb(col_name: str, out_path: Path, force: bool = False) -> bool:
    if out_path.exists() and not force:
        return True
    out_path.parent.mkdir(parents=True, exist_ok=True)
    col = bpy.data.collections[col_name]
    col.hide_render = False
    bpy.ops.object.select_all(action="DESELECT")
    mesh_count = 0
    for obj in col.all_objects:
        if obj.type == "MESH":
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            mesh_count += 1
    if mesh_count == 0:
        col.hide_render = True
        return False
    try:
        bpy.ops.export_scene.gltf(
            filepath=str(out_path),
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_yup=True,
        )
        ok = out_path.is_file()
    except Exception as exc:
        print(f"WARN: GLB export failed for {col_name}: {exc}")
        ok = False
    bpy.ops.object.select_all(action="DESELECT")
    col.hide_render = True
    return ok


# ---------------------------------------------------------------------------
# Main Job
# ---------------------------------------------------------------------------

def run_job(cfg: dict[str, Any]) -> None:
    t0 = time.perf_counter()
    out_dir = Path(cfg["out_dir"])
    blend_dir = out_dir / "blend"
    glb_dir = out_dir / "glb"
    raw_tiles_dir = out_dir / "raw_tiles"
    sprites_dir = out_dir / "sprites"
    for d in (blend_dir, glb_dir, raw_tiles_dir, sprites_dir):
        d.mkdir(parents=True, exist_ok=True)

    samples = int(cfg.get("samples", 12))
    force = bool(cfg.get("force", False))

    kit.clear_scene()
    mats = build_airport_materials()
    rig = setup_bright_daylight_rig()
    cam = rig["cam"]
    catcher = rig["catcher"]

    builders = {
        # Ground Tiles
        "tile_grass": build_tile_grass,
        "tile_plaza": build_tile_plaza,
        "tile_tarmac_apron": build_tile_tarmac_apron,
        "tile_runway_h": build_tile_runway_h,
        "tile_runway_threshold": build_tile_runway_threshold,
        "tile_road_h": build_tile_road_h,
        "tile_road_cross": build_tile_road_cross,
        "tile_road_t_south": build_tile_road_t_south,
        # 2x2 Hero Airport Landmarks & Wide-Body Airliners
        "bldg_airport_terminal": build_bldg_airport_terminal,
        "bldg_control_tower": build_bldg_control_tower,
        "bldg_aircraft_hangar": build_bldg_aircraft_hangar,
        "airliner_mint": build_airliner_mint,
        "airliner_violet": build_airliner_violet,
        # 1x1 Regional Jet, People, Cars, Emergency, Buses, Food & Ice Cream
        "airliner_lilac": build_airliner_lilac,
        "veh_airport_tug": build_veh_airport_tug,
        "people_travelers": build_people_travelers,
        "people_crowd_plaza": build_people_crowd_plaza,
        "people_crew": build_people_crew,
        "veh_hatchback_mint": build_veh_hatchback_mint,
        "veh_suv_violet": build_veh_suv_violet,
        "veh_convertible_lilac": build_veh_convertible_lilac,
        "veh_taxi_mint": build_veh_taxi_mint,
        "veh_ambulance": build_veh_ambulance,
        "veh_garbage_truck": build_veh_garbage_truck,
        "veh_bus_violet": build_veh_bus_violet,
        "veh_bus_mint": build_veh_bus_mint,
        "veh_icecream_van": build_veh_icecream_van,
        "veh_food_truck_violet": build_veh_food_truck_violet,
        "prop_icecream_cart": build_prop_icecream_cart,
        "prop_food_stall": build_prop_food_stall,
        "prop_bus_stop": build_prop_bus_stop,
        "prop_tree_mint_blossom": build_prop_tree_mint_blossom,
        "prop_lamp_pastel": build_prop_lamp_pastel,
    }

    for name, fn in builders.items():
        col = kit.ensure_collection(name)
        fn(col, mats)
        col.hide_render = True

    blend_path = blend_dir / "civilian_airport_city_kit.blend"
    if force or not blend_path.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    glb_exported: list[str] = []
    for name in builders:
        glb_path = glb_dir / f"{name}.glb"
        if export_collection_glb(name, glb_path, force=force):
            glb_exported.append(str(glb_path))

    # Pass 1: 10 Ground Tiles
    kit.configure_cycles(samples=max(6, samples - 4), size=256, denoise=True)
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)
    catcher.hide_render = True

    tile_jobs = [
        ("tile_grass", 0, "tile_grass"),
        ("tile_plaza", 0, "tile_plaza"),
        ("tile_tarmac_apron", 0, "tile_tarmac_apron"),
        ("tile_runway_h", 0, "tile_runway_h"),
        ("tile_runway_threshold", 0, "tile_runway_threshold_w"),
        ("tile_runway_threshold", 180, "tile_runway_threshold_e"),
        ("tile_road_h", 0, "tile_road_h"),
        ("tile_road_h", 90, "tile_road_v"),
        ("tile_road_cross", 0, "tile_road_cross"),
        ("tile_road_t_south", 0, "tile_road_t_south"),
    ]
    for col_name, deg, fname in tile_jobs:
        kit.show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = True
        kit.rotate_collection(col_name, deg)
        print(f"Rendering raw tile {fname}...")
        kit.render_to_file(raw_tiles_dir / f"{fname}.png", force=force)
        kit.rotate_collection(col_name, 0)

    # Pass 2: 2x2 Hero Landmarks & Wide-Body Airliners (384x384)
    kit.configure_cycles(samples=samples, size=384, denoise=True)
    rb._set_cam_oblique(cam, ortho_scale=3.0, anchor_y_frac=0.66)
    hero_jobs = [
        ("bldg_airport_terminal", 0, "bldg_airport_terminal"),
        ("bldg_control_tower", 0, "bldg_control_tower"),
        ("bldg_aircraft_hangar", 0, "bldg_aircraft_hangar"),
        ("airliner_mint", 0, "airliner_mint_e"),
        ("airliner_mint", 180, "airliner_mint_w"),
        ("airliner_violet", 0, "airliner_violet_e"),
        ("airliner_violet", 90, "airliner_violet_n"),
    ]
    for col_name, deg, fname in hero_jobs:
        kit.show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = False
        kit.rotate_collection(col_name, deg)
        print(f"Rendering 2x2 hero {fname}...")
        kit.render_to_file(sprites_dir / f"{fname}.png", force=force)
        kit.rotate_collection(col_name, 0)

    # Pass 3: 1x1 Regional Jet, People, Cars, Emergency, Buses, Food & Props (256x256)
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)
    sprite_jobs = [
        ("airliner_lilac", 0, "airliner_lilac_e", True, max(8, samples - 2)),
        ("veh_airport_tug", 0, "veh_airport_tug_e", True, max(8, samples - 2)),
        ("people_travelers", 0, "people_travelers", True, max(8, samples - 2)),
        ("people_crowd_plaza", 0, "people_crowd_plaza", True, max(8, samples - 2)),
        ("people_crew", 0, "people_crew", True, max(8, samples - 2)),
        ("veh_hatchback_mint", 0, "veh_hatchback_mint_e", True, max(8, samples - 2)),
        ("veh_hatchback_mint", 90, "veh_hatchback_mint_n", True, max(8, samples - 2)),
        ("veh_suv_violet", 0, "veh_suv_violet_e", True, max(8, samples - 2)),
        ("veh_suv_violet", 270, "veh_suv_violet_s", True, max(8, samples - 2)),
        ("veh_convertible_lilac", 0, "veh_convertible_lilac_e", True, max(8, samples - 2)),
        ("veh_convertible_lilac", 90, "veh_convertible_lilac_n", True, max(8, samples - 2)),
        ("veh_taxi_mint", 0, "veh_taxi_mint_e", True, max(8, samples - 2)),
        ("veh_ambulance", 0, "veh_ambulance_e", True, max(8, samples - 2)),
        ("veh_ambulance", 90, "veh_ambulance_n", True, max(8, samples - 2)),
        ("veh_ambulance", 270, "veh_ambulance_s", True, max(8, samples - 2)),
        ("veh_garbage_truck", 0, "veh_garbage_truck_e", True, max(8, samples - 2)),
        ("veh_garbage_truck", 180, "veh_garbage_truck_w", True, max(8, samples - 2)),
        ("veh_bus_violet", 0, "veh_bus_violet_e", True, max(8, samples - 2)),
        ("veh_bus_violet", 270, "veh_bus_violet_s", True, max(8, samples - 2)),
        ("veh_bus_mint", 0, "veh_bus_mint_e", True, max(8, samples - 2)),
        ("veh_icecream_van", 0, "veh_icecream_van_e", True, max(8, samples - 2)),
        ("veh_icecream_van", 270, "veh_icecream_van_s", True, max(8, samples - 2)),
        ("veh_food_truck_violet", 0, "veh_food_truck_violet_e", True, max(8, samples - 2)),
        ("prop_icecream_cart", 0, "prop_icecream_cart", True, max(8, samples - 2)),
        ("prop_food_stall", 0, "prop_food_stall", True, max(8, samples - 2)),
        ("prop_bus_stop", 0, "prop_bus_stop", True, max(8, samples - 2)),
        ("prop_tree_mint_blossom", 0, "prop_tree_mint_blossom", True, max(8, samples - 2)),
        ("prop_lamp_pastel", 0, "prop_lamp_pastel", True, max(8, samples - 2)),
    ]
    for col_name, deg, fname, use_shadow, samp in sprite_jobs:
        kit.configure_cycles(samples=samp, size=256, denoise=True)
        kit.show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = not use_shadow
        kit.rotate_collection(col_name, deg)
        print(f"Rendering 1x1 sprite {fname}...")
        kit.render_to_file(sprites_dir / f"{fname}.png", force=force)
        kit.rotate_collection(col_name, 0)

    # Pass 4: Normal & Emissive Maps on bldg_airport_terminal (384) & veh_icecream_van_e (256)
    norm_mat = rb._make_normal_override()
    hold_mat = rb._make_holdout_mat()
    bpy.context.scene.view_settings.view_transform = "Standard"
    catcher.hide_render = True

    map_targets = [
        ("bldg_airport_terminal", "bldg_airport_terminal", 384, 3.0, 0.66),
        ("veh_icecream_van", "veh_icecream_van_e", 256, 2.0, 0.72),
    ]
    for col_name, out_stem, sz, oscale, anchor in map_targets:
        kit.configure_cycles(samples=2, size=sz, denoise=False)
        rb._set_cam_oblique(cam, ortho_scale=oscale, anchor_y_frac=anchor)
        kit.show_only_collection(col_name, rig_visible=True)

        bpy.context.view_layer.material_override = norm_mat
        print(f"Rendering {out_stem}_normal...")
        kit.render_to_file(sprites_dir / f"{out_stem}_normal.png", force=force)
        bpy.context.view_layer.material_override = None

        saved_slots: list[tuple[bpy.types.Object, int, bpy.types.Material]] = []
        saved_strengths: list[tuple[Any, float]] = []
        for obj in bpy.data.collections[col_name].objects:
            if obj.type != "MESH":
                continue
            for idx, slot in enumerate(obj.material_slots):
                mat = slot.material
                if mat is not None and mat.name in EMISSIVE_MAT_NAMES:
                    bsdf = mat.node_tree.nodes.get("Principled BSDF")
                    if bsdf is not None:
                        es = bsdf.inputs.get("Emission Strength")
                        if es is not None and es.default_value != 1.0:
                            saved_strengths.append((es, float(es.default_value)))
                            es.default_value = 1.0
                else:
                    saved_slots.append((obj, idx, mat))
                    slot.material = hold_mat

        print(f"Rendering {out_stem}_emissive...")
        kit.render_to_file(sprites_dir / f"{out_stem}_emissive.png", force=force)
        for obj, idx, orig_mat in saved_slots:
            obj.material_slots[idx].material = orig_mat
        for es_sock, orig_val in saved_strengths:
            es_sock.default_value = orig_val

    elapsed = round(time.perf_counter() - t0, 2)
    res_json = cfg.get("result_json")
    if res_json:
        Path(res_json).write_text(
            json.dumps({
                "ok": True,
                "elapsed_sec": elapsed,
                "blend_file": str(blend_path),
                "glb_count": len(glb_exported),
            }, indent=2),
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
