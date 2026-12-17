"""Blender 5.3 bpy generator for a standalone Red Alert-style 3/4 Oblique Modular City Kit.

Executed headless inside Blender via tools/blender_bridge.py:
  blender --factory-startup -b --python tools/blender_red_alert_city_kit.py -- <job.json>

Produces:
  - Seamless 128x96 rectangular ground/road/canal tiles (raw 256x256 renders cropped in bridge)
  - 5 Hero 2x2 Landmark Buildings (384x384 RGBA, ortho_scale=3.0, anchor_y_frac=0.66)
  - 9 Modular 1x1 Urban Buildings, Canal Bridge & Fortifications (256x256 RGBA)
  - Living City Props & Classic Multi-Direction Vehicles (256x256 RGBA)
  - Cycles Normal & Emissive masks
  - Individual portable 3D .glb exports per collection + full editable .blend archive
"""

from __future__ import annotations

import json
import math
import sys
import time
from pathlib import Path
from typing import Any

import bpy
from mathutils import Vector

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import blender_deus_modular_kit as kit  # noqa: E402
import blender_render_blend as rb  # noqa: E402


# ---------------------------------------------------------------------------
# Materials (Direct Base Color for clean .glb export + procedural micro-bump)
# ---------------------------------------------------------------------------

def make_city_mat(
    name: str,
    color: tuple[float, float, float],
    metallic: float = 0.08,
    roughness: float = 0.55,
    emission: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
    bump_strength: float = 0.03,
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
        noise.inputs["Detail"].default_value = 5.0
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.004
        links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_city_materials() -> dict[str, bpy.types.Material]:
    return {
        "grass": make_city_mat("City_Grass", (0.12, 0.27, 0.08), metallic=0.0, roughness=0.88, bump_strength=0.08, noise_scale=28.0),
        "grass_bright": make_city_mat("City_GrassBright", (0.18, 0.35, 0.10), metallic=0.0, roughness=0.84, bump_strength=0.06, noise_scale=30.0),
        "asphalt": make_city_mat("City_Asphalt", (0.075, 0.082, 0.094), metallic=0.0, roughness=0.80, bump_strength=0.07, noise_scale=65.0),
        "road_line_white": make_city_mat("City_RoadWhite", (0.86, 0.88, 0.90), metallic=0.0, roughness=0.55, bump_strength=0.02),
        "road_line_yellow": make_city_mat("City_RoadYellow", (0.90, 0.65, 0.08), metallic=0.0, roughness=0.48, bump_strength=0.02),
        "sidewalk": make_city_mat("City_Sidewalk", (0.48, 0.50, 0.52), metallic=0.0, roughness=0.70, bump_strength=0.04, noise_scale=42.0),
        "concrete_dark": make_city_mat("City_ConcreteDark", (0.25, 0.27, 0.30), metallic=0.04, roughness=0.74, bump_strength=0.05),
        "concrete_light": make_city_mat("City_ConcreteLight", (0.68, 0.70, 0.72), metallic=0.04, roughness=0.56, bump_strength=0.03),
        "water": make_city_mat("City_Water", (0.03, 0.24, 0.37), metallic=0.06, roughness=0.08, bump_strength=0.05, noise_scale=18.0),
        "stone_quay": make_city_mat("City_StoneQuay", (0.37, 0.36, 0.33), metallic=0.0, roughness=0.76, bump_strength=0.07, noise_scale=24.0),
        "brick_red": make_city_mat("City_BrickRed", (0.47, 0.14, 0.10), metallic=0.0, roughness=0.74, bump_strength=0.06, noise_scale=48.0),
        "sandstone": make_city_mat("City_Sandstone", (0.74, 0.66, 0.50), metallic=0.0, roughness=0.62, bump_strength=0.04, noise_scale=34.0),
        "plaster_cream": make_city_mat("City_PlasterCream", (0.82, 0.76, 0.63), metallic=0.0, roughness=0.58, bump_strength=0.03),
        "roof_slate": make_city_mat("City_RoofSlate", (0.13, 0.17, 0.22), metallic=0.08, roughness=0.48, bump_strength=0.04),
        "roof_terracotta": make_city_mat("City_RoofTerracotta", (0.58, 0.22, 0.12), metallic=0.0, roughness=0.62, bump_strength=0.05, noise_scale=44.0),
        "copper_patina": make_city_mat("City_CopperPatina", (0.15, 0.45, 0.38), metallic=0.45, roughness=0.36, bump_strength=0.025),
        "glass_office": make_city_mat("City_GlassOffice", (0.05, 0.17, 0.27), metallic=0.38, roughness=0.08, bump_strength=0.005),
        "steel_dark": make_city_mat("City_SteelDark", (0.16, 0.19, 0.24), metallic=0.78, roughness=0.36, bump_strength=0.02),
        "steel_bright": make_city_mat("City_SteelBright", (0.48, 0.54, 0.60), metallic=0.88, roughness=0.22, bump_strength=0.01),
        "allied_blue": make_city_mat("City_AlliedBlue", (0.06, 0.27, 0.68), metallic=0.28, roughness=0.30, bump_strength=0.015),
        "soviet_crimson": make_city_mat("City_Crimson", (0.68, 0.10, 0.10), metallic=0.18, roughness=0.34, bump_strength=0.015),
        "military_olive": make_city_mat("City_MilitaryOlive", (0.19, 0.26, 0.14), metallic=0.30, roughness=0.44, bump_strength=0.03),
        "hazard_yellow": make_city_mat("City_HazardYellow", (0.90, 0.64, 0.06), metallic=0.10, roughness=0.34, bump_strength=0.015),
        "wood_crate": make_city_mat("City_WoodCrate", (0.45, 0.30, 0.14), metallic=0.0, roughness=0.76, bump_strength=0.05),
        "bark": make_city_mat("City_Bark", (0.20, 0.13, 0.08), metallic=0.0, roughness=0.86, bump_strength=0.08, noise_scale=22.0),
        "foliage_dark": make_city_mat("City_FoliageDark", (0.06, 0.21, 0.06), metallic=0.0, roughness=0.76, bump_strength=0.07, noise_scale=20.0),
        "foliage_light": make_city_mat("City_FoliageLight", (0.14, 0.34, 0.09), metallic=0.0, roughness=0.70, bump_strength=0.06, noise_scale=22.0),
        "car_red": make_city_mat("City_CarRed", (0.72, 0.09, 0.11), metallic=0.38, roughness=0.18, bump_strength=0.0),
        "car_silver": make_city_mat("City_CarSilver", (0.64, 0.68, 0.72), metallic=0.55, roughness=0.20, bump_strength=0.0),
        "car_navy": make_city_mat("City_CarNavy", (0.08, 0.18, 0.42), metallic=0.38, roughness=0.18, bump_strength=0.0),
        "emissive_warm": make_city_mat(
            "City_EmissiveWarm", (1.0, 0.78, 0.36), metallic=0.0, roughness=0.1,
            emission=(1.0, 0.76, 0.32), emission_strength=4.2, bump_strength=0.0,
        ),
        "emissive_cyan": make_city_mat(
            "City_EmissiveCyan", (0.18, 0.88, 1.0), metallic=0.0, roughness=0.1,
            emission=(0.18, 0.88, 1.0), emission_strength=5.0, bump_strength=0.0,
        ),
        "emissive_red": make_city_mat(
            "City_EmissiveRed", (1.0, 0.16, 0.12), metallic=0.0, roughness=0.1,
            emission=(1.0, 0.16, 0.12), emission_strength=4.5, bump_strength=0.0,
        ),
    }


EMISSIVE_MAT_NAMES = {"City_EmissiveWarm", "City_EmissiveCyan", "City_EmissiveRed"}


def setup_city_daylight_rig() -> dict[str, Any]:
    scene = bpy.context.scene
    rig_col = kit.ensure_collection("_Rig")
    rig_col.hide_render = False

    world = bpy.data.worlds.new("RedAlertCityWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.30, 0.44, 0.62, 1.0)
    bg.inputs["Strength"].default_value = 0.64

    # Warm golden-afternoon key sun casting classic Red Alert shadows to NE (+X, +Y)
    sun_data = bpy.data.lights.new("CityKeySun", type="SUN")
    sun_data.energy = 3.8
    sun_data.angle = math.radians(4.5)
    sun_data.color = (1.0, 0.96, 0.88)
    sun_obj = bpy.data.objects.new("CityKeySun", sun_data)
    sun_dir = Vector((0.52, 0.60, -1.05)).normalized()
    sun_obj.rotation_euler = sun_dir.to_track_quat("-Z", "Y").to_euler()
    rig_col.objects.link(sun_obj)

    # Cool sky fill/rim sun from opposite corner
    rim_data = bpy.data.lights.new("CitySkyRim", type="SUN")
    rim_data.energy = 0.95
    rim_data.angle = math.radians(18.0)
    rim_data.color = (0.58, 0.78, 1.0)
    rim_obj = bpy.data.objects.new("CitySkyRim", rim_data)
    rim_dir = Vector((-0.62, -0.52, -0.68)).normalized()
    rim_obj.rotation_euler = rim_dir.to_track_quat("-Z", "Y").to_euler()
    rig_col.objects.link(rim_obj)

    cam_data = bpy.data.cameras.new("CityCam")
    cam_data.type = "ORTHO"
    cam_obj = bpy.data.objects.new("CityCam", cam_data)
    rig_col.objects.link(cam_obj)
    scene.camera = cam_obj

    # Oversized shadow catcher so 2x2 landmark shadows never clip
    mesh = bpy.data.meshes.new("ShadowCatcherMesh")
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=2.8)
    bm.to_mesh(mesh)
    bm.free()
    catcher = bpy.data.objects.new("ShadowCatcher", mesh)
    catcher.location = (0.0, 0.0, -0.001)
    catcher.is_shadow_catcher = True
    rig_col.objects.link(catcher)

    return {"cam": cam_obj, "catcher": catcher, "sun": sun_obj, "rim": rim_obj}


# ---------------------------------------------------------------------------
# 1. Seamless Rectangular Ground Tiles (1.12x1.12 oversized -> 128x96 crop)
# ---------------------------------------------------------------------------

def build_tile_grass(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "GrassBase", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass"], bevel=0.0)
    for idx, (px, py, sx, sy) in enumerate((
        (-0.26, 0.22, 0.34, 0.24),
        (0.24, -0.18, 0.32, 0.28),
        (-0.14, -0.28, 0.26, 0.20),
        (0.22, 0.26, 0.24, 0.22),
    )):
        kit.add_box(col, f"TuftPatch_{idx}", (px, py, 0.001), (sx, sy, 0.004), m["grass_bright"], bevel=0.001)


def build_tile_plaza(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "PlazaUnder", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["concrete_dark"], bevel=0.0)
    for sx in (-0.25, 0.25):
        for sy in (-0.25, 0.25):
            kit.add_box(col, f"Flagstone_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.004), (0.46, 0.46, 0.008), m["sidewalk"], bevel=0.002)
            kit.add_box(col, f"Inlay_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.008), (0.28, 0.28, 0.004), m["concrete_light"], bevel=0.001)


def build_tile_road_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "RoadGrassVerge", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass"], bevel=0.0)
    for sy in (-0.38, 0.38):
        kit.add_box(col, f"Sidewalk_{sy:+.2f}", (0.0, sy, 0.007), (1.14, 0.17, 0.016), m["sidewalk"], bevel=0.002)
        kit.add_box(col, f"Curb_{sy:+.2f}", (0.0, sy * 0.80, 0.008), (1.14, 0.025, 0.018), m["concrete_light"], bevel=0.002)
    kit.add_box(col, "Asphalt", (0.0, 0.0, 0.002), (1.14, 0.60, 0.008), m["asphalt"], bevel=0.0)
    for dx in (-0.28, 0.28):
        kit.add_box(col, f"Dash_{dx:+.2f}", (dx, 0.0, 0.007), (0.22, 0.026, 0.003), m["road_line_yellow"], bevel=0.0)


def build_tile_road_cross(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "CrossGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass"], bevel=0.0)
    kit.add_box(col, "AsphaltH", (0.0, 0.0, 0.002), (1.14, 0.60, 0.008), m["asphalt"], bevel=0.0)
    # Non-overlapping North/South asphalt arms flush at y = +/-0.30 (zero coplanar Z-fighting)
    kit.add_box(col, "AsphaltV_N", (0.0, 0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    kit.add_box(col, "AsphaltV_S", (0.0, -0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            kit.add_box(col, f"WalkCorner_{sx:+.0f}_{sy:+.0f}", (sx * 0.385, sy * 0.385, 0.007), (0.17, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    # Crisp zebra crosswalks on all 4 arms
    for offset in (-0.20, -0.10, 0.0, 0.10, 0.20):
        for sx in (-0.36, 0.36):
            kit.add_box(col, f"ZebraX_{sx:+.2f}_{offset:+.2f}", (sx, offset, 0.008), (0.10, 0.042, 0.003), m["road_line_white"], bevel=0.0)
        for sy in (-0.36, 0.36):
            kit.add_box(col, f"ZebraY_{sy:+.2f}_{offset:+.2f}", (offset, sy, 0.008), (0.042, 0.10, 0.003), m["road_line_white"], bevel=0.0)


def build_tile_road_t_south(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """T-junction: connects West (-X), East (+X), and South (-Y)."""
    kit.add_box(col, "TGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass"], bevel=0.0)
    kit.add_box(col, "TAsphaltH", (0.0, 0.0, 0.002), (1.14, 0.60, 0.008), m["asphalt"], bevel=0.0)
    # Non-overlapping South arm flush at y = -0.30
    kit.add_box(col, "TAsphaltS", (0.0, -0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    # Continuous North sidewalk
    kit.add_box(col, "WalkNorth", (0.0, 0.385, 0.007), (1.14, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    kit.add_box(col, "CurbNorth", (0.0, 0.305, 0.008), (1.14, 0.025, 0.018), m["concrete_light"], bevel=0.002)
    # South corner sidewalks
    for sx in (-0.385, 0.385):
        kit.add_box(col, f"WalkS_{sx:+.2f}", (sx, -0.385, 0.007), (0.17, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    for offset in (-0.20, -0.10, 0.0, 0.10, 0.20):
        kit.add_box(col, f"ZebraS_{offset:+.2f}", (offset, -0.36, 0.008), (0.042, 0.10, 0.003), m["road_line_white"], bevel=0.0)
    for dx in (-0.40, 0.40):
        kit.add_box(col, f"DashT_{dx:+.2f}", (dx, 0.0, 0.008), (0.16, 0.026, 0.003), m["road_line_yellow"], bevel=0.0)


def build_tile_road_corner_se(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """90-deg corner: connects East (+X) and South (-Y). Rotations: 90->NE, 180->NW, 270->SW."""
    kit.add_box(col, "CornerGrass", (0.0, 0.0, -0.025), (1.14, 1.14, 0.05), m["grass"], bevel=0.0)
    # Non-overlapping L-shaped asphalt: East span x in [-0.30, +0.57], South stub y in [-0.57, -0.30]
    kit.add_box(col, "AsphaltE", (0.135, 0.0, 0.002), (0.87, 0.60, 0.008), m["asphalt"], bevel=0.0)
    kit.add_box(col, "AsphaltS", (0.0, -0.435, 0.002), (0.60, 0.27, 0.008), m["asphalt"], bevel=0.0)
    # Non-overlapping Outer L-sidewalk (North + West)
    kit.add_box(col, "OuterWalkN", (0.05, 0.385, 0.007), (1.04, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    kit.add_box(col, "OuterWalkW", (-0.385, -0.135, 0.007), (0.17, 0.87, 0.016), m["sidewalk"], bevel=0.002)
    # Inner SE corner sidewalk block
    kit.add_box(col, "InnerWalkSE", (0.385, -0.385, 0.007), (0.17, 0.17, 0.016), m["sidewalk"], bevel=0.002)
    kit.add_box(col, "CornerCenterMarkX", (0.28, 0.0, 0.008), (0.22, 0.026, 0.003), m["road_line_yellow"], bevel=0.0)
    kit.add_box(col, "CornerCenterMarkY", (0.0, -0.28, 0.008), (0.026, 0.22, 0.003), m["road_line_yellow"], bevel=0.0)


def build_tile_river_v(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """N-S urban canal with stepped stone embankments and glossy water."""
    for sx in (-0.49, 0.49):
        kit.add_box(col, f"RiverGrass_{sx:+.2f}", (sx, 0.0, -0.022), (0.18, 1.14, 0.05), m["grass"], bevel=0.0)
        kit.add_box(col, f"StoneQuay_{sx:+.2f}", (sx * 0.76, 0.0, -0.010), (0.10, 1.14, 0.07), m["stone_quay"], bevel=0.004)
    kit.add_box(col, "CanalWater", (0.0, 0.0, -0.046), (0.68, 1.14, 0.02), m["water"], bevel=0.0)


# ---------------------------------------------------------------------------
# 2. Hero 2x2 Landmark Buildings (Footprint [-0.92, +0.92], max z <= 1.62)
# ---------------------------------------------------------------------------

def build_bldg_command_hq(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Allied Command Center & Radar Base (2x2)."""
    kit.add_box(col, "HQ_Plinth", (0.0, 0.0, 0.045), (1.84, 1.84, 0.09), m["concrete_dark"], bevel=0.012, taper_top=0.97)
    kit.add_box(col, "HQ_PlazaApron", (0.0, -0.58, 0.092), (1.56, 0.56, 0.016), m["sidewalk"], bevel=0.005)
    # Main armored wing + command upper deck
    kit.add_box(col, "HQ_MainBody", (-0.12, 0.14, 0.30), (1.46, 1.18, 0.42), m["concrete_light"], bevel=0.018, taper_top=0.95)
    kit.add_box(col, "HQ_AlliedBelt", (-0.12, 0.14, 0.28), (1.49, 1.21, 0.12), m["allied_blue"], bevel=0.01)
    kit.add_box(col, "HQ_FrontBay", (-0.12, -0.44, 0.22), (0.58, 0.20, 0.26), m["steel_dark"], bevel=0.01)
    kit.add_box(col, "HQ_BayGlow", (-0.12, -0.54, 0.18), (0.42, 0.03, 0.12), m["emissive_cyan"], bevel=0.003)

    # Left-wing helipad tower
    kit.add_box(col, "HQ_HelipadDeck", (-0.48, 0.16, 0.54), (0.72, 0.72, 0.08), m["steel_dark"], bevel=0.01)
    kit.add_cylinder(col, "HQ_HeliCircle", (-0.48, 0.16, 0.585), 0.28, 0.01, m["hazard_yellow"], segments=24, bevel=0.002)
    kit.add_cylinder(col, "HQ_HeliInner", (-0.48, 0.16, 0.588), 0.24, 0.01, m["concrete_dark"], segments=24, bevel=0.002)
    for hx in (-0.07, 0.07):
        kit.add_box(col, f"HQ_HBar_{hx:+.2f}", (-0.48 + hx, 0.16, 0.594), (0.035, 0.20, 0.008), m["road_line_white"], bevel=0.001)
    kit.add_box(col, "HQ_HCross", (-0.48, 0.16, 0.594), (0.14, 0.035, 0.008), m["road_line_white"], bevel=0.001)

    # Right-wing radar ops bunker + rotating parabolic dish + comm spire
    kit.add_box(col, "HQ_OpsPenthouse", (0.36, 0.22, 0.62), (0.58, 0.68, 0.26), m["concrete_light"], bevel=0.015, taper_top=0.92)
    kit.add_box(col, "HQ_OpsWindows", (0.36, -0.12, 0.64), (0.44, 0.04, 0.08), m["emissive_cyan"], bevel=0.003)
    kit.add_cylinder(col, "HQ_DishBase", (0.36, 0.26, 0.80), 0.18, 0.12, m["steel_dark"], segments=16)
    kit.add_cone(col, "HQ_RadarDish", (0.36, 0.22, 0.96), 0.30, 0.06, 0.14, m["concrete_light"], segments=24, rot_euler=(math.radians(52), 0, math.radians(-22)))
    kit.add_cylinder(col, "HQ_DishFeed", (0.38, 0.12, 1.02), 0.022, 0.24, m["steel_bright"], segments=10, rot_euler=(math.radians(52), 0, math.radians(-22)))
    kit.add_sphere(col, "HQ_DishTip", (0.40, 0.06, 1.07), 0.035, m["emissive_cyan"])

    # Tall communications mast (east corner)
    kit.add_box(col, "HQ_MastTower", (0.68, -0.25, 0.44), (0.28, 0.28, 0.72), m["steel_dark"], bevel=0.01, taper_top=0.76)
    kit.add_cylinder(col, "HQ_MastSpire", (0.68, -0.25, 1.02), 0.025, 0.46, m["steel_bright"], segments=12)
    kit.add_sphere(col, "HQ_MastBeacon", (0.68, -0.25, 1.26), 0.042, m["emissive_red"])

    # Corner hazard bollards
    for bx in (-0.82, 0.82):
        kit.add_cylinder(col, f"HQ_Light_{bx:+.2f}", (bx, -0.82, 0.14), 0.035, 0.10, m["emissive_warm"], segments=12)


def build_bldg_power_plant(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Iconic Red Alert Twin-Turbine Power Plant (2x2)."""
    kit.add_box(col, "PP_Plinth", (0.0, 0.0, 0.045), (1.84, 1.84, 0.09), m["concrete_dark"], bevel=0.012, taper_top=0.97)
    kit.add_box(col, "PP_MainDeck", (0.0, 0.05, 0.16), (1.60, 1.48, 0.14), m["steel_dark"], bevel=0.012)
    kit.add_box(col, "PP_HazardTrim", (0.0, -0.69, 0.14), (1.56, 0.04, 0.06), m["hazard_yellow"], bevel=0.004)

    # Twin tapered turbine cooling towers
    for sx in (-0.45, 0.45):
        kit.add_cylinder(col, f"PP_TowerFoot_{sx:+.2f}", (sx, 0.10, 0.34), 0.38, 0.24, m["concrete_light"], segments=24, bevel=0.01)
        kit.add_cone(col, f"PP_TowerCore_{sx:+.2f}", (sx, 0.10, 0.74), 0.34, 0.24, 0.58, m["concrete_light"], segments=24)
        kit.add_cylinder(col, f"PP_BlueRing_{sx:+.2f}", (sx, 0.10, 0.48), 0.355, 0.07, m["allied_blue"], segments=24)
        kit.add_torus_ring(col, f"PP_GlowRing_{sx:+.2f}", (sx, 0.10, 0.88), 0.255, 0.032, m["emissive_cyan"], segments=28)
        kit.add_cylinder(col, f"PP_CapLip_{sx:+.2f}", (sx, 0.10, 1.04), 0.26, 0.05, m["steel_dark"], segments=24)
        kit.add_cylinder(col, f"PP_PlasmaCore_{sx:+.2f}", (sx, 0.10, 1.02), 0.18, 0.04, m["emissive_cyan"], segments=20)

    # Central turbine manifold + control building
    kit.add_box(col, "PP_ControlHall", (0.0, -0.36, 0.34), (0.76, 0.56, 0.28), m["concrete_light"], bevel=0.012)
    kit.add_box(col, "PP_ControlStripe", (0.0, -0.64, 0.36), (0.64, 0.03, 0.07), m["emissive_warm"], bevel=0.003)
    kit.add_cylinder(col, "PP_ManifoldPipe", (0.0, 0.10, 0.56), 0.11, 0.90, m["steel_bright"], segments=16, rot_euler=(0, math.pi * 0.5, 0))
    for tx in (-0.55, 0.0, 0.55):
        kit.add_cylinder(col, f"PP_Coil_{tx:+.2f}", (tx, -0.70, 0.32), 0.07, 0.22, m["copper_patina"], segments=14)
        kit.add_sphere(col, f"PP_CoilOrb_{tx:+.2f}", (tx, -0.70, 0.45), 0.045, m["emissive_cyan"])


def build_bldg_sky_tower(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Modern Financial Glass Skyscraper (2x2, max z ~ 1.60 so zero top clipping)."""
    kit.add_box(col, "Sky_Plinth", (0.0, 0.0, 0.045), (1.84, 1.84, 0.09), m["sidewalk"], bevel=0.01, taper_top=0.97)
    # 2-story granite & glass podium
    kit.add_box(col, "Sky_Podium", (0.0, 0.0, 0.20), (1.46, 1.42, 0.22), m["concrete_dark"], bevel=0.012)
    kit.add_box(col, "Sky_LobbyGlass", (0.0, -0.71, 0.18), (0.86, 0.04, 0.14), m["emissive_warm"], bevel=0.003)
    kit.add_box(col, "Sky_Awning", (0.0, -0.78, 0.27), (0.76, 0.20, 0.035), m["steel_bright"], bevel=0.004)

    # Tier 1 + Tier 2 + Tier 3 stepped curtain-wall tower
    tiers = [
        ("T1", (0.0, 0.0, 0.58), (1.16, 1.12, 0.54)),
        ("T2", (0.0, 0.02, 1.02), (0.90, 0.88, 0.36)),
        ("T3", (0.0, 0.04, 1.32), (0.64, 0.64, 0.26)),
    ]
    for tag, ctr, sz in tiers:
        kit.add_box(col, f"Sky_Glass_{tag}", ctr, sz, m["glass_office"], bevel=0.01)
        # Corner concrete mullions
        for sx in (-1.0, 1.0):
            for sy in (-1.0, 1.0):
                kit.add_box(
                    col, f"Sky_Pillar_{tag}_{sx:+.0f}_{sy:+.0f}",
                    (ctr[0] + sx * (sz[0] * 0.48), ctr[1] + sy * (sz[1] * 0.48), ctr[2]),
                    (0.08, 0.08, sz[2] + 0.01), m["concrete_light"], bevel=0.005,
                )
        # Glowing office bands inside curtain wall
        kit.add_box(
            col, f"Sky_LitBand_{tag}",
            (ctr[0], ctr[1], ctr[2] + 0.02),
            (sz[0] + 0.01, sz[1] + 0.01, 0.055), m["emissive_warm"], bevel=0.002,
        )

    # Rooftop mechanical crown & twin radio beacons
    kit.add_box(col, "Sky_Crown", (0.0, 0.04, 1.48), (0.44, 0.44, 0.09), m["steel_dark"], bevel=0.008)
    for mx in (-0.12, 0.12):
        kit.add_cylinder(col, f"Sky_Spire_{mx:+.2f}", (mx, 0.04, 1.56), 0.014, 0.16, m["steel_bright"], segments=8)
        kit.add_sphere(col, f"Sky_Beacon_{mx:+.2f}", (mx, 0.04, 1.64), 0.022, m["emissive_red"])


def build_bldg_civic_hall(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Grand European City Hall with copper dome & sandstone portico (2x2)."""
    kit.add_box(col, "Civic_Plinth", (0.0, 0.0, 0.045), (1.84, 1.84, 0.09), m["sidewalk"], bevel=0.01, taper_top=0.97)
    kit.add_box(col, "Civic_Steps", (0.0, -0.74, 0.11), (0.86, 0.28, 0.06), m["sandstone"], bevel=0.005)
    # Main symmetrical sandstone hall + slate hipped roof
    kit.add_box(col, "Civic_MainHall", (0.0, 0.06, 0.34), (1.56, 1.12, 0.46), m["sandstone"], bevel=0.012)
    kit.add_box(col, "Civic_Roof", (0.0, 0.06, 0.66), (1.60, 1.16, 0.20), m["roof_slate"], bevel=0.016, taper_top=0.72)

    # Warm lit classical window grid across facade
    for wx in (-0.58, -0.36, 0.36, 0.58):
        for wz in (0.25, 0.43):
            kit.add_box(col, f"Civic_Win_{wx:+.2f}_{wz:.2f}", (wx, -0.505, wz), (0.11, 0.03, 0.11), m["emissive_warm"], bevel=0.002)

    # Front classical portico with 4 columns & pediment
    kit.add_box(col, "Civic_Pediment", (0.0, -0.55, 0.56), (0.68, 0.28, 0.11), m["sandstone"], bevel=0.008, taper_top=0.75)
    for cx in (-0.25, -0.09, 0.09, 0.25):
        kit.add_cylinder(col, f"Civic_Col_{cx:+.2f}", (cx, -0.64, 0.32), 0.032, 0.38, m["plaster_cream"], segments=12)
    kit.add_box(col, "Civic_DoorGlow", (0.0, -0.50, 0.22), (0.20, 0.04, 0.18), m["emissive_warm"], bevel=0.003)

    # Central octagonal drum + copper-patina dome + golden finial
    kit.add_cylinder(col, "Civic_Drum", (0.0, 0.06, 0.85), 0.36, 0.24, m["sandstone"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.008)
    kit.add_sphere(col, "Civic_Dome", (0.0, 0.06, 0.96), 0.33, m["copper_patina"], scale=(1.0, 1.0, 0.86))
    kit.add_cylinder(col, "Civic_Cupola", (0.0, 0.06, 1.26), 0.07, 0.12, m["sandstone"], segments=12)
    kit.add_cone(col, "Civic_Spire", (0.0, 0.06, 1.40), 0.04, 0.005, 0.18, m["hazard_yellow"], segments=12)


def build_bldg_war_factory(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Heavy Industrial Vehicle Assembly Depot (2x2)."""
    kit.add_box(col, "WF_Plinth", (0.0, 0.0, 0.045), (1.84, 1.84, 0.09), m["concrete_dark"], bevel=0.012, taper_top=0.97)
    # Apron ramp
    kit.add_box(col, "WF_Apron", (0.0, -0.64, 0.096), (1.16, 0.46, 0.02), m["asphalt"], bevel=0.003)
    for sx in (-0.52, 0.52):
        kit.add_box(col, f"WF_Chevron_{sx:+.2f}", (sx, -0.68, 0.108), (0.08, 0.36, 0.006), m["hazard_yellow"], bevel=0.001)

    # Left & Right armored assembly walls + open bay interior
    kit.add_box(col, "WF_LeftWall", (-0.56, 0.12, 0.36), (0.36, 1.24, 0.54), m["concrete_light"], bevel=0.012, taper_top=0.92)
    kit.add_box(col, "WF_RightWall", (0.56, 0.12, 0.36), (0.36, 1.24, 0.54), m["concrete_light"], bevel=0.012, taper_top=0.92)
    kit.add_box(col, "WF_BackWall", (0.0, 0.56, 0.36), (1.10, 0.36, 0.54), m["steel_dark"], bevel=0.01)
    kit.add_box(col, "WF_BayGlow", (0.0, 0.36, 0.28), (0.64, 0.04, 0.24), m["emissive_warm"], bevel=0.004)
    kit.add_box(col, "WF_AlliedStripeL", (-0.56, -0.51, 0.38), (0.28, 0.03, 0.12), m["allied_blue"], bevel=0.003)
    kit.add_box(col, "WF_AlliedStripeR", (0.56, -0.51, 0.38), (0.28, 0.03, 0.12), m["allied_blue"], bevel=0.003)

    # Overhead gantry roof + sawtooth skylights
    kit.add_box(col, "WF_RoofDeck", (0.0, 0.12, 0.68), (1.42, 1.20, 0.12), m["steel_dark"], bevel=0.01)
    for ry in (-0.22, 0.12, 0.46):
        kit.add_box(col, f"WF_Saw_{ry:+.2f}", (0.0, ry, 0.80), (1.16, 0.22, 0.14), m["steel_bright"], bevel=0.008, taper_top=0.68)

    # Industrial fuel silos + tall smokestack
    for sy in (-0.16, 0.24):
        kit.add_cylinder(col, f"WF_Silo_{sy:+.2f}", (-0.78, sy, 0.36), 0.13, 0.52, m["brick_red"], segments=16)
        kit.add_cylinder(col, f"WF_SiloCap_{sy:+.2f}", (-0.78, sy, 0.63), 0.135, 0.04, m["steel_bright"], segments=16)
    kit.add_cone(col, "WF_Stack", (0.66, 0.56, 0.72), 0.14, 0.085, 1.20, m["brick_red"], segments=16)
    kit.add_cylinder(col, "WF_StackBand", (0.66, 0.56, 1.18), 0.105, 0.08, m["road_line_white"], segments=16)
    kit.add_cylinder(col, "WF_StackGlow", (0.66, 0.56, 1.31), 0.09, 0.04, m["emissive_red"], segments=16)


# ---------------------------------------------------------------------------
# 3. Modular 1x1 Buildings, Canal Bridge & Fortifications (256x256)
# ---------------------------------------------------------------------------

def build_tile_bridge_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Red Alert Steel Truss Canal Bridge (spans E-W over tile_river_v)."""
    kit.add_box(col, "BridgeDeck", (0.0, 0.0, 0.025), (1.08, 0.60, 0.05), m["asphalt"], bevel=0.003)
    for dx in (-0.26, 0.26):
        kit.add_box(col, f"BridgeDash_{dx:+.2f}", (dx, 0.0, 0.052), (0.22, 0.026, 0.004), m["road_line_yellow"], bevel=0.0)
    # Stone bank abutments
    for sx in (-0.44, 0.44):
        kit.add_box(col, f"Abutment_{sx:+.2f}", (sx, 0.0, 0.04), (0.16, 0.72, 0.09), m["concrete_dark"], bevel=0.006)
    # Side steel Warren trusses
    for sy in (-0.31, 0.31):
        kit.add_box(col, f"LowChord_{sy:+.2f}", (0.0, sy, 0.06), (1.04, 0.045, 0.05), m["steel_dark"], bevel=0.004)
        kit.add_box(col, f"TopChord_{sy:+.2f}", (0.0, sy, 0.34), (0.76, 0.045, 0.045), m["steel_bright"], bevel=0.004)
        for px in (-0.34, 0.0, 0.34):
            kit.add_box(col, f"Post_{sy:+.2f}_{px:+.2f}", (px, sy, 0.20), (0.04, 0.045, 0.28), m["steel_dark"], bevel=0.003)
        for dx, ang in ((-0.42, 0.65), (-0.17, -0.58), (0.17, 0.58), (0.42, -0.65)):
            kit.add_box(col, f"Brace_{sy:+.2f}_{dx:+.2f}", (dx, sy, 0.20), (0.032, 0.036, 0.32), m["steel_bright"], bevel=0.002, rot_euler=(0, ang, 0))
    # Overhead portal beams + warning lights
    for ox in (-0.34, 0.0, 0.34):
        kit.add_box(col, f"OverBeam_{ox:+.2f}", (ox, 0.0, 0.34), (0.045, 0.66, 0.04), m["steel_dark"], bevel=0.003)
    for sx in (-0.46, 0.46):
        for sy in (-0.34, 0.34):
            kit.add_cylinder(col, f"BridgeLamp_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.12), 0.022, 0.08, m["emissive_warm"], segments=10)


def build_bldg_apartment_red(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """4-story European red-brick apartment block with mansard roof."""
    kit.add_box(col, "AptR_Base", (0.0, 0.0, 0.03), (0.90, 0.90, 0.06), m["sidewalk"], bevel=0.006)
    kit.add_box(col, "AptR_Body", (0.0, 0.0, 0.36), (0.76, 0.72, 0.60), m["brick_red"], bevel=0.01)
    # Sandstone corner quoins & floor trim
    for sx in (-0.37, 0.37):
        for sy in (-0.35, 0.35):
            kit.add_box(col, f"AptR_Quoin_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.36), (0.07, 0.07, 0.60), m["sandstone"], bevel=0.004)
    kit.add_box(col, "AptR_Roof", (0.0, 0.0, 0.74), (0.80, 0.76, 0.18), m["roof_slate"], bevel=0.012, taper_top=0.68)
    kit.add_box(col, "AptR_Chimney", (0.22, 0.16, 0.86), (0.10, 0.10, 0.14), m["brick_red"], bevel=0.004)
    # Glowing windows + storefront awning
    for wx in (-0.22, 0.0, 0.22):
        for wz in (0.30, 0.48):
            kit.add_box(col, f"AptR_WinF_{wx:+.2f}_{wz:.2f}", (wx, -0.362, wz), (0.10, 0.02, 0.10), m["emissive_warm"], bevel=0.002)
        kit.add_box(col, f"AptR_WinS_{wx:+.2f}", (-0.382, wx * 0.85, 0.42), (0.02, 0.09, 0.10), m["emissive_warm"], bevel=0.002)
    kit.add_box(col, "AptR_Awning", (0.0, -0.40, 0.18), (0.56, 0.11, 0.04), m["soviet_crimson"], bevel=0.004, rot_euler=(0.35, 0, 0))


def build_bldg_apartment_cream(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """European cream-plaster townhouse with terracotta roof."""
    kit.add_box(col, "AptC_Base", (0.0, 0.0, 0.03), (0.90, 0.90, 0.06), m["sidewalk"], bevel=0.006)
    kit.add_box(col, "AptC_Body", (0.0, 0.0, 0.31), (0.74, 0.70, 0.50), m["plaster_cream"], bevel=0.01)
    kit.add_box(col, "AptC_Roof", (0.0, 0.0, 0.64), (0.80, 0.76, 0.18), m["roof_terracotta"], bevel=0.012, taper_top=0.62)
    for wx in (-0.20, 0.20):
        for wz in (0.24, 0.42):
            kit.add_box(col, f"AptC_Win_{wx:+.2f}_{wz:.2f}", (wx, -0.352, wz), (0.11, 0.02, 0.10), m["emissive_warm"], bevel=0.002)
    kit.add_box(col, "AptC_CafeAwning", (0.0, -0.39, 0.16), (0.48, 0.11, 0.035), m["allied_blue"], bevel=0.004, rot_euler=(0.35, 0, 0))


def build_bldg_shop_corner(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """2-story commercial shop with glowing storefront & rooftop billboard."""
    kit.add_box(col, "Shop_Base", (0.0, 0.0, 0.03), (0.90, 0.90, 0.06), m["sidewalk"], bevel=0.006)
    kit.add_box(col, "Shop_Body", (0.0, 0.0, 0.24), (0.78, 0.74, 0.36), m["concrete_light"], bevel=0.01)
    kit.add_box(col, "Shop_Parapet", (0.0, 0.0, 0.44), (0.82, 0.78, 0.05), m["steel_dark"], bevel=0.005)
    kit.add_box(col, "Shop_Glass", (0.0, -0.372, 0.15), (0.56, 0.02, 0.14), m["emissive_warm"], bevel=0.002)
    kit.add_box(col, "Shop_Awning", (0.0, -0.41, 0.24), (0.64, 0.12, 0.035), m["hazard_yellow"], bevel=0.004, rot_euler=(0.32, 0, 0))
    kit.add_box(col, "Shop_SignBoard", (0.0, -0.26, 0.56), (0.52, 0.05, 0.16), m["allied_blue"], bevel=0.005)
    kit.add_box(col, "Shop_SignGlow", (0.0, -0.288, 0.56), (0.42, 0.015, 0.08), m["emissive_cyan"], bevel=0.002)


def build_bldg_pillbox(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Classic Red Alert concrete defense pillbox with sandbag skirt."""
    kit.add_box(col, "Pill_Pad", (0.0, 0.0, 0.025), (0.86, 0.86, 0.05), m["concrete_dark"], bevel=0.006)
    kit.add_cylinder(col, "Pill_Sandbags", (0.0, 0.0, 0.09), 0.39, 0.10, m["sandstone"], segments=12, bevel=0.01)
    kit.add_cylinder(col, "Pill_Bunker", (0.0, 0.0, 0.21), 0.31, 0.20, m["concrete_light"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.012)
    kit.add_cylinder(col, "Pill_BlueTrim", (0.0, 0.0, 0.16), 0.32, 0.04, m["allied_blue"], segments=8, rot_euler=(0, 0, math.pi / 8.0))
    kit.add_box(col, "Pill_Slit", (0.0, -0.29, 0.22), (0.30, 0.05, 0.05), m["steel_dark"], bevel=0.003)
    kit.add_box(col, "Pill_Visor", (0.0, -0.305, 0.22), (0.20, 0.02, 0.02), m["emissive_red"], bevel=0.001)
    kit.add_cylinder(col, "Pill_Antenna", (0.16, 0.14, 0.42), 0.012, 0.24, m["steel_bright"], segments=8)


def build_bldg_prism_tower(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Iconic Red Alert Prism / Tesla Defense Tower (1x1)."""
    kit.add_box(col, "Prism_Plinth", (0.0, 0.0, 0.04), (0.84, 0.84, 0.08), m["concrete_dark"], bevel=0.008)
    kit.add_cylinder(col, "Prism_Base", (0.0, 0.0, 0.20), 0.30, 0.24, m["steel_dark"], segments=8, rot_euler=(0, 0, math.pi / 8.0), bevel=0.008)
    kit.add_cylinder(col, "Prism_Collar", (0.0, 0.0, 0.36), 0.23, 0.12, m["allied_blue"], segments=16)
    kit.add_cylinder(col, "Prism_Shaft", (0.0, 0.0, 0.54), 0.12, 0.28, m["concrete_light"], segments=16)
    for sx in (-0.12, 0.12):
        kit.add_box(col, f"Prism_Strut_{sx:+.2f}", (sx, 0.0, 0.72), (0.04, 0.06, 0.22), m["steel_bright"], bevel=0.003)
    kit.add_cone(col, "Prism_Crystal", (0.0, 0.0, 0.84), 0.11, 0.015, 0.24, m["emissive_cyan"], segments=6)
    kit.add_torus_ring(col, "Prism_Ring", (0.0, 0.0, 0.66), 0.17, 0.022, m["emissive_cyan"], segments=20)


def build_bldg_park_fountain(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Ornate European stone plaza fountain + 4 corner flowerbeds."""
    kit.add_box(col, "Fount_Plaza", (0.0, 0.0, 0.01), (0.98, 0.98, 0.02), m["sidewalk"], bevel=0.003)
    kit.add_cylinder(col, "Fount_Rim", (0.0, 0.0, 0.07), 0.36, 0.10, m["sandstone"], segments=24, bevel=0.006)
    kit.add_cylinder(col, "Fount_Water", (0.0, 0.0, 0.095), 0.30, 0.04, m["water"], segments=24)
    kit.add_cylinder(col, "Fount_Pedestal", (0.0, 0.0, 0.18), 0.08, 0.16, m["sandstone"], segments=16)
    kit.add_cylinder(col, "Fount_Bowl", (0.0, 0.0, 0.26), 0.16, 0.04, m["sandstone"], segments=20)
    kit.add_sphere(col, "Fount_Jet", (0.0, 0.0, 0.34), 0.06, m["emissive_cyan"], scale=(0.65, 0.65, 1.45))
    for sx in (-0.36, 0.36):
        for sy in (-0.36, 0.36):
            kit.add_box(col, f"Fount_Planter_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.04), (0.16, 0.16, 0.05), m["brick_red"], bevel=0.004)
            kit.add_sphere(col, f"Fount_Shrub_{sx:+.2f}_{sy:+.2f}", (sx, sy, 0.09), 0.065, m["foliage_light"])


def build_wall_concrete_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Segmented Red Alert concrete blast wall (1x1)."""
    kit.add_box(col, "CWall_Foot", (0.0, 0.0, 0.045), (1.00, 0.32, 0.09), m["concrete_dark"], bevel=0.008, taper_top=0.88)
    kit.add_box(col, "CWall_Body", (0.0, 0.0, 0.19), (1.00, 0.22, 0.22), m["concrete_light"], bevel=0.01, taper_top=0.85)
    kit.add_box(col, "CWall_Hazard", (0.0, -0.15, 0.05), (0.86, 0.025, 0.045), m["hazard_yellow"], bevel=0.002)
    for bx in (-0.36, 0.0, 0.36):
        kit.add_box(col, f"CWall_Buttress_{bx:+.2f}", (bx, 0.0, 0.18), (0.11, 0.28, 0.28), m["concrete_dark"], bevel=0.006, taper_top=0.82)


def build_wall_checkpoint_h(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Military checkpoint barrier spanning road with guard booth."""
    kit.add_box(col, "CP_Booth", (-0.34, 0.34, 0.18), (0.24, 0.22, 0.36), m["concrete_light"], bevel=0.008)
    kit.add_box(col, "CP_BoothRoof", (-0.34, 0.34, 0.38), (0.28, 0.26, 0.05), m["allied_blue"], bevel=0.005)
    kit.add_box(col, "CP_BoothGlow", (-0.34, 0.225, 0.24), (0.16, 0.02, 0.10), m["emissive_warm"], bevel=0.002)
    # Concrete jersey barriers on shoulders
    for sy in (-0.28, 0.28):
        kit.add_box(col, f"CP_Barrier_{sy:+.2f}", (0.16, sy, 0.08), (0.28, 0.11, 0.16), m["concrete_light"], bevel=0.006, taper_top=0.72)
    # Striped gate arm across road
    kit.add_box(col, "CP_ArmPost", (0.0, -0.32, 0.14), (0.08, 0.08, 0.28), m["steel_dark"], bevel=0.004)
    for idx, dy in enumerate((-0.20, -0.08, 0.04, 0.16, 0.28)):
        mat_arm = m["soviet_crimson"] if idx % 2 == 0 else m["road_line_white"]
        kit.add_box(col, f"CP_Arm_{idx}", (0.0, dy, 0.22), (0.035, 0.12, 0.035), mat_arm, bevel=0.002)


# ---------------------------------------------------------------------------
# 4. Living City Props & Classic Red Alert Vehicles (256x256)
# ---------------------------------------------------------------------------

def build_prop_trees_oak(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    trees = [
        ((-0.22, 0.18), 0.26, m["foliage_dark"]),
        ((0.22, 0.08), 0.24, m["foliage_light"]),
        ((-0.02, -0.20), 0.21, m["foliage_dark"]),
    ]
    for idx, ((tx, ty), rad, fmat) in enumerate(trees):
        kit.add_cone(col, f"OakTrunk_{idx}", (tx, ty, 0.14), 0.045, 0.028, 0.28, m["bark"], segments=10)
        kit.add_sphere(col, f"OakCanopyA_{idx}", (tx, ty, 0.36), rad, fmat, scale=(1.0, 1.0, 0.88))
        kit.add_sphere(col, f"OakCanopyB_{idx}", (tx + 0.06, ty - 0.04, 0.44), rad * 0.72, m["foliage_light"], scale=(1.0, 1.0, 0.85))


def build_prop_trees_pine(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    pines = [((-0.20, 0.16), 1.05), ((0.20, 0.12), 0.92), ((0.0, -0.20), 0.86)]
    for idx, ((px, py), sc) in enumerate(pines):
        kit.add_cylinder(col, f"PineTrunk_{idx}", (px, py, 0.10 * sc), 0.035 * sc, 0.20 * sc, m["bark"], segments=8)
        for lvl, (cz, r1, h) in enumerate(((0.24, 0.20, 0.24), (0.38, 0.16, 0.22), (0.51, 0.11, 0.20))):
            kit.add_cone(col, f"PineTier_{idx}_{lvl}", (px, py, cz * sc), r1 * sc, 0.015, h * sc, m["foliage_dark"], segments=12)


def build_prop_streetlamp(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    # Cast-iron double-globe lamp + wooden bench
    kit.add_cylinder(col, "LampBase", (-0.12, 0.0, 0.04), 0.045, 0.08, m["steel_dark"], segments=12)
    kit.add_cylinder(col, "LampPole", (-0.12, 0.0, 0.28), 0.018, 0.46, m["steel_dark"], segments=10)
    kit.add_box(col, "LampCross", (-0.12, 0.0, 0.49), (0.22, 0.025, 0.025), m["steel_dark"], bevel=0.002)
    for gx in (-0.22, -0.02):
        kit.add_sphere(col, f"LampGlobe_{gx:+.2f}", (gx, 0.0, 0.53), 0.042, m["emissive_warm"])
    kit.add_box(col, "BenchSeat", (0.16, -0.04, 0.06), (0.26, 0.10, 0.025), m["wood_crate"], bevel=0.003)
    kit.add_box(col, "BenchBack", (0.16, 0.01, 0.11), (0.26, 0.025, 0.09), m["wood_crate"], bevel=0.003)


def build_prop_crates_oil(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    kit.add_box(col, "CratePallet", (0.0, 0.0, 0.015), (0.64, 0.52, 0.03), m["concrete_dark"], bevel=0.003)
    kit.add_box(col, "CrateBig", (-0.14, 0.06, 0.14), (0.24, 0.24, 0.22), m["wood_crate"], bevel=0.006)
    kit.add_box(col, "CrateTop", (-0.12, 0.06, 0.30), (0.16, 0.16, 0.12), m["wood_crate"], bevel=0.005, rot_euler=(0, 0, 0.3))
    for idx, (dx, dy, dmat) in enumerate(((0.16, 0.10, m["soviet_crimson"]), (0.16, -0.10, m["hazard_yellow"]), (-0.02, -0.14, m["allied_blue"]))):
        kit.add_cylinder(col, f"Drum_{idx}", (dx, dy, 0.12), 0.065, 0.18, dmat, segments=14)


def build_veh_tank(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Classic Red Alert Heavy Battle Tank (faces +X East at 0 deg)."""
    # Side track sponsons
    for sy in (-0.21, 0.21):
        kit.add_box(col, f"TankTrack_{sy:+.2f}", (0.0, sy, 0.085), (0.72, 0.12, 0.15), m["steel_dark"], bevel=0.012)
        for wx in (-0.24, -0.08, 0.08, 0.24):
            kit.add_cylinder(col, f"TankWheel_{sy:+.2f}_{wx:+.2f}", (wx, sy * 1.08, 0.075), 0.052, 0.05, m["steel_bright"], segments=12, rot_euler=(math.pi * 0.5, 0, 0))
    # Armored hull + Allied blue ID stripe
    kit.add_box(col, "TankHull", (-0.02, 0.0, 0.14), (0.66, 0.34, 0.14), m["military_olive"], bevel=0.014, taper_top=0.90)
    kit.add_box(col, "TankStripe", (-0.06, 0.0, 0.15), (0.42, 0.35, 0.05), m["allied_blue"], bevel=0.004)
    # Sloped turret + long cannon
    kit.add_box(col, "TankTurret", (-0.03, 0.0, 0.265), (0.36, 0.28, 0.13), m["military_olive"], bevel=0.016, taper_top=0.82)
    kit.add_cylinder(col, "TankHatch", (-0.10, 0.07, 0.34), 0.06, 0.03, m["steel_dark"], segments=12)
    kit.add_cylinder(col, "TankBarrel", (0.32, 0.0, 0.265), 0.028, 0.42, m["steel_bright"], segments=12, rot_euler=(0, math.pi * 0.5, 0))
    kit.add_cylinder(col, "TankMuzzle", (0.53, 0.0, 0.265), 0.036, 0.05, m["steel_dark"], segments=12, rot_euler=(0, math.pi * 0.5, 0))
    # Headlights
    for sy in (-0.11, 0.11):
        kit.add_sphere(col, f"TankLight_{sy:+.2f}", (0.31, sy, 0.15), 0.022, m["emissive_warm"])


def build_veh_truck(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Military Logistics Cargo Truck (faces +X East at 0 deg)."""
    kit.add_box(col, "TruckChassis", (0.0, 0.0, 0.085), (0.72, 0.26, 0.06), m["steel_dark"], bevel=0.006)
    for wx in (-0.25, -0.05, 0.22):
        for wy in (-0.14, 0.14):
            kit.add_cylinder(col, f"TruckWheel_{wx:+.2f}_{wy:+.2f}", (wx, wy, 0.065), 0.055, 0.045, m["steel_dark"], segments=12, rot_euler=(math.pi * 0.5, 0, 0))
    kit.add_box(col, "TruckCab", (0.22, 0.0, 0.18), (0.22, 0.27, 0.18), m["military_olive"], bevel=0.012, taper_top=0.92)
    kit.add_box(col, "TruckWindshield", (0.325, 0.0, 0.21), (0.02, 0.21, 0.075), m["glass_office"], bevel=0.002)
    kit.add_box(col, "TruckCanopy", (-0.12, 0.0, 0.22), (0.44, 0.29, 0.22), m["sandstone"], bevel=0.014, taper_top=0.90)
    for sy in (-0.09, 0.09):
        kit.add_sphere(col, f"TruckLight_{sy:+.2f}", (0.33, sy, 0.12), 0.02, m["emissive_warm"])


def build_veh_sedan(col: bpy.types.Collection, m: dict[str, bpy.types.Material]) -> None:
    """Compact European Civilian Sedan (faces +X East at 0 deg)."""
    for wx in (-0.17, 0.17):
        for wy in (-0.125, 0.125):
            kit.add_cylinder(col, f"CarWheel_{wx:+.2f}_{wy:+.2f}", (wx, wy, 0.048), 0.045, 0.036, m["steel_dark"], segments=12, rot_euler=(math.pi * 0.5, 0, 0))
    kit.add_box(col, "CarBody", (0.0, 0.0, 0.10), (0.54, 0.24, 0.10), m["car_red"], bevel=0.014, taper_top=0.92)
    kit.add_box(col, "CarCabin", (-0.02, 0.0, 0.175), (0.28, 0.20, 0.09), m["glass_office"], bevel=0.012, taper_top=0.80)
    kit.add_box(col, "CarRoof", (-0.02, 0.0, 0.22), (0.22, 0.18, 0.02), m["car_red"], bevel=0.006)
    for sy in (-0.08, 0.08):
        kit.add_sphere(col, f"CarHead_{sy:+.2f}", (0.27, sy, 0.10), 0.018, m["emissive_warm"])
        kit.add_sphere(col, f"CarTail_{sy:+.2f}", (-0.27, sy, 0.10), 0.016, m["emissive_red"])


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
# Main City Kit Job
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
    mats = build_city_materials()
    rig = setup_city_daylight_rig()
    cam = rig["cam"]
    catcher = rig["catcher"]

    builders = {
        # Ground Tiles
        "tile_grass": build_tile_grass,
        "tile_plaza": build_tile_plaza,
        "tile_road_h": build_tile_road_h,
        "tile_road_cross": build_tile_road_cross,
        "tile_road_t_south": build_tile_road_t_south,
        "tile_road_corner_se": build_tile_road_corner_se,
        "tile_river_v": build_tile_river_v,
        # 2x2 Hero Landmarks
        "bldg_command_hq": build_bldg_command_hq,
        "bldg_power_plant": build_bldg_power_plant,
        "bldg_sky_tower": build_bldg_sky_tower,
        "bldg_civic_hall": build_bldg_civic_hall,
        "bldg_war_factory": build_bldg_war_factory,
        # 1x1 Buildings, Bridge & Fortifications
        "tile_bridge_h": build_tile_bridge_h,
        "bldg_apartment_red": build_bldg_apartment_red,
        "bldg_apartment_cream": build_bldg_apartment_cream,
        "bldg_shop_corner": build_bldg_shop_corner,
        "bldg_pillbox": build_bldg_pillbox,
        "bldg_prism_tower": build_bldg_prism_tower,
        "bldg_park_fountain": build_bldg_park_fountain,
        "wall_concrete_h": build_wall_concrete_h,
        "wall_checkpoint_h": build_wall_checkpoint_h,
        # Living Props & Vehicles
        "prop_trees_oak": build_prop_trees_oak,
        "prop_trees_pine": build_prop_trees_pine,
        "prop_streetlamp": build_prop_streetlamp,
        "prop_crates_oil": build_prop_crates_oil,
        "veh_tank": build_veh_tank,
        "veh_truck": build_veh_truck,
        "veh_sedan": build_veh_sedan,
    }

    for name, fn in builders.items():
        col = kit.ensure_collection(name)
        fn(col, mats)
        col.hide_render = True

    # Save full editable .blend archive
    blend_path = blend_dir / "red_alert_city_kit.blend"
    if force or not blend_path.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    # Export every collection as portable .glb 3D model
    glb_exported: list[str] = []
    for name in builders:
        glb_path = glb_dir / f"{name}.glb"
        if export_collection_glb(name, glb_path, force=force):
            glb_exported.append(str(glb_path))

    # -----------------------------------------------------------------------
    # Pass 1: Ground Tiles (256x256 raw -> cropped 128x96 in bridge)
    # -----------------------------------------------------------------------
    kit.configure_cycles(samples=max(6, samples - 4), size=256, denoise=True)
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)
    catcher.hide_render = True

    tile_jobs = [
        ("tile_grass", 0, "tile_grass"),
        ("tile_plaza", 0, "tile_plaza"),
        ("tile_road_h", 0, "tile_road_h"),
        ("tile_road_h", 90, "tile_road_v"),
        ("tile_road_cross", 0, "tile_road_cross"),
        ("tile_road_t_south", 0, "tile_road_t_south"),
        ("tile_road_t_south", 90, "tile_road_t_east"),
        ("tile_road_t_south", 180, "tile_road_t_north"),
        ("tile_road_t_south", 270, "tile_road_t_west"),
        ("tile_road_corner_se", 0, "tile_road_corner_se"),
        ("tile_road_corner_se", 90, "tile_road_corner_ne"),
        ("tile_road_corner_se", 180, "tile_road_corner_nw"),
        ("tile_road_corner_se", 270, "tile_road_corner_sw"),
        ("tile_river_v", 0, "tile_river_v"),
    ]
    for col_name, deg, fname in tile_jobs:
        kit.show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = True
        kit.rotate_collection(col_name, deg)
        print(f"Rendering raw tile {fname}...")
        kit.render_to_file(raw_tiles_dir / f"{fname}.png", force=force)
        kit.rotate_collection(col_name, 0)

    # -----------------------------------------------------------------------
    # Pass 2: 2x2 Hero Landmark Buildings (384x384, ortho_scale=3.0, anchor=0.66)
    # -----------------------------------------------------------------------
    kit.configure_cycles(samples=samples, size=384, denoise=True)
    rb._set_cam_oblique(cam, ortho_scale=3.0, anchor_y_frac=0.66)
    hero_names = [
        "bldg_command_hq",
        "bldg_power_plant",
        "bldg_sky_tower",
        "bldg_civic_hall",
        "bldg_war_factory",
    ]
    for h_name in hero_names:
        kit.show_only_collection(h_name, rig_visible=True)
        catcher.hide_render = False
        print(f"Rendering 2x2 hero {h_name}...")
        kit.render_to_file(sprites_dir / f"{h_name}.png", force=force)

    # -----------------------------------------------------------------------
    # Pass 3: 1x1 Buildings, Bridge, Fortifications, Props & Vehicles (256x256)
    # -----------------------------------------------------------------------
    rb._set_cam_oblique(cam, ortho_scale=2.0, anchor_y_frac=0.72)

    sprite_jobs = [
        ("tile_bridge_h", 0, "tile_bridge_h", False, samples),
        ("bldg_apartment_red", 0, "bldg_apartment_red", True, samples),
        ("bldg_apartment_cream", 0, "bldg_apartment_cream", True, samples),
        ("bldg_shop_corner", 0, "bldg_shop_corner", True, samples),
        ("bldg_pillbox", 0, "bldg_pillbox", True, samples),
        ("bldg_prism_tower", 0, "bldg_prism_tower", True, samples),
        ("bldg_park_fountain", 0, "bldg_park_fountain", False, samples),
        ("wall_concrete_h", 0, "wall_concrete_h", True, max(8, samples - 2)),
        ("wall_concrete_h", 90, "wall_concrete_v", True, max(8, samples - 2)),
        ("wall_checkpoint_h", 0, "wall_checkpoint_h", True, max(8, samples - 2)),
        ("prop_trees_oak", 0, "prop_trees_oak", True, max(8, samples - 2)),
        ("prop_trees_pine", 0, "prop_trees_pine", True, max(8, samples - 2)),
        ("prop_streetlamp", 0, "prop_streetlamp", True, max(8, samples - 2)),
        ("prop_crates_oil", 0, "prop_crates_oil", True, max(8, samples - 2)),
        ("veh_tank", 0, "veh_tank_e", True, max(8, samples - 2)),
        ("veh_tank", 90, "veh_tank_n", True, max(8, samples - 2)),
        ("veh_tank", 180, "veh_tank_w", True, max(8, samples - 2)),
        ("veh_tank", 270, "veh_tank_s", True, max(8, samples - 2)),
        ("veh_truck", 0, "veh_truck_e", True, max(8, samples - 2)),
        ("veh_truck", 270, "veh_truck_s", True, max(8, samples - 2)),
        ("veh_sedan", 0, "veh_sedan_e", True, max(8, samples - 2)),
        ("veh_sedan", 90, "veh_sedan_n", True, max(8, samples - 2)),
    ]
    for col_name, deg, fname, use_shadow, samp in sprite_jobs:
        kit.configure_cycles(samples=samp, size=256, denoise=True)
        kit.show_only_collection(col_name, rig_visible=True)
        catcher.hide_render = not use_shadow
        kit.rotate_collection(col_name, deg)
        print(f"Rendering 1x1 sprite {fname}...")
        kit.render_to_file(sprites_dir / f"{fname}.png", force=force)
        kit.rotate_collection(col_name, 0)

    # -----------------------------------------------------------------------
    # Pass 4: Normal & Emissive Maps on bldg_command_hq (384) & veh_tank_e (256)
    # -----------------------------------------------------------------------
    norm_mat = rb._make_normal_override()
    hold_mat = rb._make_holdout_mat()
    bpy.context.scene.view_settings.view_transform = "Standard"
    catcher.hide_render = True

    map_targets = [
        ("bldg_command_hq", "bldg_command_hq", 384, 3.0, 0.66),
        ("veh_tank", "veh_tank_e", 256, 2.0, 0.72),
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
