"""Generic Blender 5.3 bpy worker for inspecting and rendering any .blend file.

Invoked headless by tools/blender_bridge.py:
  blender --factory-startup -b --python tools/blender_render_blend.py -- <job.json>

Never modifies or overwrites the source .blend file.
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
from mathutils import Matrix, Vector


IGNORED_COLLECTIONS = {"_Rig", "_BridgeRig"}


def _ensure_collection(name: str) -> bpy.types.Collection:
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def _collection_bounds(col: bpy.types.Collection) -> tuple[list[float], list[float], int]:
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    mesh_count = 0
    for obj in col.all_objects:
        if obj.type != "MESH":
            continue
        mesh_count += 1
        mat_w = obj.matrix_world
        for corner in obj.bound_box:
            wc = mat_w @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    if mesh_count == 0:
        return [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], 0
    return [round(v, 4) for v in mins], [round(v, 4) for v in maxs], mesh_count


def inspect_blend(blend_path: Path) -> dict[str, Any]:
    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    cols: list[dict[str, Any]] = []
    for col in bpy.data.collections:
        if col.name in IGNORED_COLLECTIONS:
            continue
        bmin, bmax, n_mesh = _collection_bounds(col)
        cols.append({
            "name": col.name,
            "mesh_count": n_mesh,
            "bbox_min": bmin,
            "bbox_max": bmax,
        })
    return {
        "ok": True,
        "blend_file": str(blend_path),
        "blender_version": bpy.app.version_string,
        "collections": cols,
    }


def _configure_cycles(samples: int, size: int, denoise: bool) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.04
    scene.cycles.use_denoising = denoise
    scene.cycles.max_bounces = 3
    scene.cycles.diffuse_bounces = 1
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 1
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.sample_clamp_indirect = 4.0
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False

    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "AgX"


def _setup_rig(keep_lights: bool) -> dict[str, Any]:
    scene = bpy.context.scene
    # Hide any pre-existing rig/shadow-catcher objects stored inside the .blend
    for col in bpy.data.collections:
        if col.name == "_Rig":
            col.hide_render = True
    for obj in bpy.data.objects:
        if obj.is_shadow_catcher:
            obj.hide_render = True

    rig_col = _ensure_collection("_BridgeRig")
    rig_col.hide_render = False

    if not keep_lights:
        for obj in bpy.data.objects:
            if obj.type == "LIGHT":
                obj.hide_render = True

        if scene.world is None:
            scene.world = bpy.data.worlds.new("DEUS_BridgeWorld")
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg is not None:
            bg.inputs["Color"].default_value = (0.16, 0.26, 0.42, 1.0)
            bg.inputs["Strength"].default_value = 0.72

        sun_data = bpy.data.lights.new("_BridgeKeySun", type="SUN")
        sun_data.energy = 3.4
        sun_data.angle = math.radians(5.0)
        sun_obj = bpy.data.objects.new("_BridgeKeySun", sun_data)
        sun_dir = Vector((0.35, 0.85, -1.05)).normalized()
        sun_obj.rotation_euler = sun_dir.to_track_quat("-Z", "Y").to_euler()
        rig_col.objects.link(sun_obj)

        rim_data = bpy.data.lights.new("_BridgeRimSun", type="SUN")
        rim_data.energy = 0.95
        rim_data.angle = math.radians(14.0)
        rim_data.color = (0.42, 0.76, 1.0)
        rim_obj = bpy.data.objects.new("_BridgeRimSun", rim_data)
        rim_dir = Vector((-0.65, -0.55, -0.65)).normalized()
        rim_obj.rotation_euler = rim_dir.to_track_quat("-Z", "Y").to_euler()
        rig_col.objects.link(rim_obj)

    cam_data = bpy.data.cameras.new("_BridgeCam")
    cam_data.type = "ORTHO"
    cam_obj = bpy.data.objects.new("_BridgeCam", cam_data)
    rig_col.objects.link(cam_obj)
    scene.camera = cam_obj

    mesh = bpy.data.meshes.new("_BridgeCatcherMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.95)
    bm.to_mesh(mesh)
    bm.free()
    catcher = bpy.data.objects.new("_BridgeCatcher", mesh)
    catcher.location = (0.0, 0.0, -0.001)
    catcher.is_shadow_catcher = True
    rig_col.objects.link(catcher)

    return {"cam": cam_obj, "catcher": catcher, "rig_col": rig_col}


def _set_cam_oblique(cam_obj: bpy.types.Object, ortho_scale: float, anchor_y_frac: float = 0.72) -> None:
    """Dune 2000 / Red Alert 3/4 oblique RTS projection (sin(elev)=0.75 => 128x96 rect tiles)."""
    elev = math.asin(0.75)  # ~48.59 deg
    fwd = Vector((0.0, math.cos(elev), -math.sin(elev))).normalized()
    scene = bpy.context.scene
    aspect = float(scene.render.resolution_y) / max(1.0, float(scene.render.resolution_x))
    vert_span = ortho_scale * aspect
    target_z = ((anchor_y_frac - 0.5) * vert_span) / math.cos(elev)
    target = Vector((0.0, 0.0, target_z))
    cam_obj.data.ortho_scale = ortho_scale
    cam_obj.location = target - fwd * 12.0
    cam_obj.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()


def _set_cam_iso(cam_obj: bpy.types.Object, ortho_scale: float, anchor_y_frac: float = 0.68) -> None:
    elev = math.radians(30.0)
    fwd = Vector((-math.cos(elev) / math.sqrt(2.0), math.cos(elev) / math.sqrt(2.0), -math.sin(elev))).normalized()
    target_z = ((anchor_y_frac - 0.5) * ortho_scale) / math.cos(elev)
    target = Vector((0.0, 0.0, target_z))
    cam_obj.data.ortho_scale = ortho_scale
    cam_obj.location = target - fwd * 12.0
    cam_obj.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()


def _set_cam_horiz(cam_obj: bpy.types.Object, ortho_scale: float, target_z: float) -> None:
    tilt = math.radians(18.0)
    fwd = Vector((0.0, math.cos(tilt), -math.sin(tilt))).normalized()
    target = Vector((0.0, 0.0, target_z))
    cam_obj.data.ortho_scale = ortho_scale
    cam_obj.location = target - fwd * 12.0
    cam_obj.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()


def _make_normal_override() -> bpy.types.Material:
    mat = bpy.data.materials.new("__BridgeNormalOverride")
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


def _make_holdout_mat() -> bpy.types.Material:
    mat = bpy.data.materials.new("__BridgeHoldout")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    hold = nt.nodes.new("ShaderNodeHoldout")
    nt.links.new(hold.outputs["Holdout"], out.inputs["Surface"])
    return mat


def _is_emissive_mat(mat: bpy.types.Material | None) -> bool:
    if mat is None or not mat.use_nodes or mat.node_tree is None:
        return False
    for node in mat.node_tree.nodes:
        if node.type == "EMISSION":
            strength = node.inputs.get("Strength")
            if strength is not None and (strength.is_linked or strength.default_value > 0.0):
                return True
        if node.type == "BSDF_PRINCIPLED":
            es = node.inputs.get("Emission Strength")
            ec = node.inputs.get("Emission Color")
            if es is not None and (es.is_linked or es.default_value > 0.0):
                if ec is None or ec.is_linked or sum(ec.default_value[:3]) > 0.01:
                    return True
    return False


def _set_active_collection_visibility(target_col: bpy.types.Collection | None) -> None:
    if target_col is None:
        for col in bpy.data.collections:
            if col.name not in IGNORED_COLLECTIONS:
                col.hide_render = False
        return
    allowed = {target_col.name} | {c.name for c in target_col.children_recursive}
    for col in bpy.data.collections:
        if col.name in IGNORED_COLLECTIONS:
            continue
        col.hide_render = col.name not in allowed


def _attach_rotation_pivot(target_col: bpy.types.Collection | None) -> bpy.types.Object:
    rig_col = _ensure_collection("_BridgeRig")
    pivot = bpy.data.objects.new("__BridgePivot", None)
    pivot.location = (0.0, 0.0, 0.0)
    pivot.rotation_euler = (0.0, 0.0, 0.0)
    rig_col.objects.link(pivot)

    objs = target_col.all_objects if target_col is not None else bpy.context.scene.collection.all_objects
    for obj in list(objs):
        if obj.name.startswith("_Bridge") or obj.name.startswith("__Bridge"):
            continue
        if obj.parent is None:
            obj.parent = pivot
            obj.matrix_parent_inverse = Matrix.Identity(4)
    return pivot


def _detach_rotation_pivot(pivot: bpy.types.Object) -> None:
    pivot.rotation_euler = (0.0, 0.0, 0.0)
    for child in list(pivot.children):
        child.parent = None
    bpy.data.objects.remove(pivot, do_unlink=True)


def _render_file(out_path: Path, force: bool) -> bool:
    if out_path.exists() and not force:
        return False
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    return True


def render_blend(cfg: dict[str, Any]) -> dict[str, Any]:
    t0 = time.perf_counter()
    blend_path = Path(cfg["blend_file"])
    out_dir = Path(cfg["out_dir"])
    col_name = str(cfg.get("collection", "")).strip()
    prefix = str(cfg.get("prefix", col_name or blend_path.stem))
    proj = str(cfg.get("proj", "oblique")).strip().lower()
    dirs = [int(d) for d in cfg.get("dirs", [0])]
    include_horiz = bool(cfg.get("horiz", False))
    include_maps = bool(cfg.get("maps", True))
    use_shadow = bool(cfg.get("shadow", True))
    keep_lights = bool(cfg.get("keep_lights", False))
    samples = int(cfg.get("samples", 14))
    size = int(cfg.get("size", 256))
    default_ortho = 2.0 if proj == "oblique" else 2.828427
    ortho_scale = float(cfg.get("ortho_scale", default_ortho))
    force = bool(cfg.get("force", False))

    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    target_col: bpy.types.Collection | None = None
    if col_name:
        if col_name not in bpy.data.collections:
            avail = [c.name for c in bpy.data.collections if c.name not in IGNORED_COLLECTIONS]
            raise ValueError(f"Collection '{col_name}' not found. Available: {avail}")
        target_col = bpy.data.collections[col_name]

    _set_active_collection_visibility(target_col)
    rig = _setup_rig(keep_lights=keep_lights)
    cam = rig["cam"]
    catcher = rig["catcher"]
    _configure_cycles(samples=samples, size=size, denoise=True)

    # Auto-fit ortho scale if requested (<= 0)
    if ortho_scale <= 0.0:
        if target_col is not None:
            bmin, bmax, _ = _collection_bounds(target_col)
        else:
            bmin, bmax = [-0.6, -0.6, 0.0], [0.6, 0.6, 1.0]
        span = max(bmax[0] - bmin[0], bmax[1] - bmin[1], bmax[2] - bmin[2], 0.8)
        ortho_scale = round(span * 2.2, 4)

    # Center horizontal target Z from bounds
    if target_col is not None:
        bmin, bmax, _ = _collection_bounds(target_col)
        horiz_tz = 0.5 * (bmin[2] + bmax[2])
    else:
        horiz_tz = 0.36

    rendered_files: list[str] = []
    pivot = _attach_rotation_pivot(target_col)
    try:
        # 1. Primary directions (3/4 Oblique Dune2000/RA2 or Isometric)
        if proj == "oblique":
            _set_cam_oblique(cam, ortho_scale=ortho_scale)
            dir_tag = "oblique"
        else:
            _set_cam_iso(cam, ortho_scale=ortho_scale)
            dir_tag = "iso"
        catcher.hide_render = not use_shadow
        for deg in dirs:
            pivot.rotation_euler = (0.0, 0.0, math.radians(deg))
            out_p = out_dir / f"{prefix}_{dir_tag}_dir{deg}.png"
            _render_file(out_p, force=force)
            rendered_files.append(str(out_p))

        pivot.rotation_euler = (0.0, 0.0, 0.0)

        # 2. Horizontal 2.5D view
        if include_horiz:
            _set_cam_horiz(cam, ortho_scale=ortho_scale * 0.85, target_z=horiz_tz)
            out_h = out_dir / f"{prefix}_horiz.png"
            _render_file(out_h, force=force)
            rendered_files.append(str(out_h))

        # 3. Normal & Emissive Maps (at dir0)
        if include_maps:
            if proj == "oblique":
                _set_cam_oblique(cam, ortho_scale=ortho_scale)
            else:
                _set_cam_iso(cam, ortho_scale=ortho_scale)
            catcher.hide_render = True
            _configure_cycles(samples=2, size=size, denoise=False)
            bpy.context.scene.view_settings.view_transform = "Standard"

            # Normal map
            norm_mat = _make_normal_override()
            bpy.context.view_layer.material_override = norm_mat
            out_n = out_dir / f"{prefix}_normal.png"
            _render_file(out_n, force=force)
            rendered_files.append(str(out_n))
            bpy.context.view_layer.material_override = None

            # Emissive isolated mask (non-clipped emission strength=1.0)
            hold_mat = _make_holdout_mat()
            saved_slots: list[tuple[bpy.types.Object, int, bpy.types.Material]] = []
            saved_strengths: list[tuple[Any, float]] = []
            objs = target_col.all_objects if target_col is not None else bpy.context.scene.collection.all_objects
            for obj in objs:
                if obj.type != "MESH":
                    continue
                for idx, slot in enumerate(obj.material_slots):
                    mat = slot.material
                    if _is_emissive_mat(mat):
                        for node in mat.node_tree.nodes:
                            for sock_name in ("Strength", "Emission Strength"):
                                sock = node.inputs.get(sock_name)
                                if sock is not None and not sock.is_linked and sock.default_value > 1.0:
                                    saved_strengths.append((sock, float(sock.default_value)))
                                    sock.default_value = 1.0
                    else:
                        saved_slots.append((obj, idx, mat))
                        slot.material = hold_mat

            out_e = out_dir / f"{prefix}_emissive.png"
            _render_file(out_e, force=force)
            rendered_files.append(str(out_e))

            for obj, idx, mat in saved_slots:
                obj.material_slots[idx].material = mat
            for sock, val in saved_strengths:
                sock.default_value = val
    finally:
        _detach_rotation_pivot(pivot)

    return {
        "ok": True,
        "elapsed_sec": round(time.perf_counter() - t0, 2),
        "prefix": prefix,
        "ortho_scale": ortho_scale,
        "files": rendered_files,
    }


def main() -> int:
    argv = sys.argv
    if "--" not in argv:
        raise RuntimeError("Missing '-- <job.json>' argument.")
    cfg_path = Path(argv[argv.index("--") + 1])
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    mode = cfg.get("mode", "render")
    if mode == "inspect":
        res = inspect_blend(Path(cfg["blend_file"]))
    elif mode == "render":
        res = render_blend(cfg)
    else:
        raise ValueError(f"Unknown mode: {mode}")

    res_json = cfg.get("result_json")
    if res_json:
        Path(res_json).write_text(json.dumps(res, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
