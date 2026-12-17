"""General Python <-> Blender 5.3 asset pipeline tool for Deus Ex Code.

Supports:
  - `check`   : Verify Blender 5.3+ availability without modifying any project files.
  - `inspect` : List Collections and bounding boxes inside any `.blend` file.
  - `render`  : Export any `.blend` (or Collection) into isometric 4-dir RGBA sprites,
                horizontal 2.5D views, Cycles Normal & Emissive masks, fast NumPy/Pillow
                state variants (amber / standby / worn), and a contact sheet preview.
  - `kit`     : Run procedural bpy kits (e.g. `train-park`).

Keeps Godot clean by placing `.gdignore` in draft/original render folders by default.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parent.parent
DEFAULT_BLENDER_PATHS = [
    Path(r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"),
    Path(r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"),
    Path(r"C:\Program Files\Blender Foundation\Blender 4.3\blender.exe"),
]
PROTO_OUT_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse" / "blender_prototype"
EXTENDED_RTS_OUT_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse" / "extended_rts_prototype"
RED_ALERT_CITY_OUT_DIR = ROOT / "exports" / "red_alert_city_kit"
AIRPORT_CITY_OUT_DIR = ROOT / "exports" / "civilian_airport_city_kit"
KIT_SCRIPT = ROOT / "tools" / "blender_deus_modular_kit.py"
EXTENDED_RTS_SCRIPT = ROOT / "tools" / "blender_extended_rts_kit.py"
RED_ALERT_CITY_SCRIPT = ROOT / "tools" / "blender_red_alert_city_kit.py"
AIRPORT_CITY_SCRIPT = ROOT / "tools" / "blender_civilian_airport_kit.py"
RENDER_BLEND_SCRIPT = ROOT / "tools" / "blender_render_blend.py"

SPRITE_SIZE = 256
ISO_TILE_HALF_W = 64.0
ISO_TILE_HALF_H = 32.0
ISO_ANCHOR_Y_FRAC = 0.68

OBLIQUE_TILE_W = 128
OBLIQUE_TILE_H = 96
OBLIQUE_ANCHOR_Y_FRAC = 0.72


def find_blender_executable() -> Path:
    """Locate Blender executable without requiring global PATH edits."""
    env_exe = os.environ.get("BLENDER_EXE", "").strip()
    if env_exe:
        p = Path(env_exe)
        if p.is_file():
            return p

    on_path = shutil.which("blender")
    if on_path:
        return Path(on_path)

    for candidate in DEFAULT_BLENDER_PATHS:
        if candidate.is_file():
            return candidate

    raise FileNotFoundError(
        "Blender executable not found. Set BLENDER_EXE or install Blender 5.3."
    )


def ensure_gdignore(folder: Path) -> Path:
    """Ensure Godot ignores raw/draft `.blend` and unapproved prototype folders."""
    folder.mkdir(parents=True, exist_ok=True)
    gdignore = folder / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text(
            "# Draft Blender assets/renders excluded from Godot auto-import.\n",
            encoding="utf-8",
        )
    return gdignore


def run_blender_job(
    script_path: Path,
    payload: dict[str, Any],
    timeout_sec: int = 900,
) -> dict[str, Any]:
    """Execute a bpy worker script headless (`--factory-startup -b`) with JSON config."""
    blender_exe = find_blender_executable()
    if not script_path.is_file():
        raise FileNotFoundError(f"Blender worker script missing: {script_path}")

    with tempfile.TemporaryDirectory(prefix="deus_blender_") as tmp_dir:
        tmp_path = Path(tmp_dir)
        cfg_path = tmp_path / "job.json"
        res_path = tmp_path / "result.json"
        full_payload = dict(payload)
        full_payload["result_json"] = str(res_path)
        cfg_path.write_text(json.dumps(full_payload, indent=2), encoding="utf-8")

        cmd = [
            str(blender_exe),
            "--factory-startup",
            "-b",
            "--python",
            str(script_path),
            "--",
            str(cfg_path),
        ]
        proc = subprocess.run(
            cmd,
            cwd=str(ROOT),
            capture_output=True,
            text=True,
            timeout=timeout_sec,
            check=False,
        )
        if proc.returncode != 0:
            tail = (proc.stdout or "")[-1800:] + "\n" + (proc.stderr or "")[-1800:]
            raise RuntimeError(f"Blender exited with {proc.returncode}:\n{tail}")

        if res_path.is_file():
            return json.loads(res_path.read_text(encoding="utf-8"))
        return {"ok": True, "stdout_tail": (proc.stdout or "")[-800:]}


# ---------------------------------------------------------------------------
# Fast Python Post-Processing (Amber / Standby / Worn States + Previews)
# ---------------------------------------------------------------------------

def generate_fast_state_variants(
    lit_path: Path,
    emissive_path: Path | None,
    out_dir: Path,
    prefix: str,
    force: bool = False,
) -> dict[str, Path]:
    """Synthesize amber, standby, and worn states in milliseconds using NumPy/Pillow."""
    lit_arr = np.asarray(Image.open(lit_path).convert("RGBA"), dtype=np.float32)
    alpha = lit_arr[..., 3:4]
    rgb = lit_arr[..., :3]

    if emissive_path is not None and emissive_path.is_file():
        em_arr = np.asarray(Image.open(emissive_path).convert("RGBA"), dtype=np.float32)
        em_luma = np.max(em_arr[..., :3], axis=-1, keepdims=True) / 255.0
        em_mask = np.clip(em_arr[..., 3:4] / 255.0, 0.0, 1.0) * np.clip(em_luma * 4.0, 0.0, 1.0)
    else:
        em_mask = np.zeros_like(alpha)
        em_luma = np.zeros_like(alpha)

    outputs: dict[str, Path] = {}

    def _save(tag: str, out_rgb: np.ndarray, out_a: np.ndarray) -> None:
        dst = out_dir / f"{prefix}_{tag}.png"
        if dst.exists() and not force:
            outputs[tag] = dst
            return
        buf = np.concatenate([np.clip(out_rgb, 0.0, 255.0), np.clip(out_a, 0.0, 255.0)], axis=-1)
        Image.fromarray(buf.astype(np.uint8), mode="RGBA").save(dst, "PNG")
        outputs[tag] = dst

    # 1. Amber Alert / Night Festival shift
    night_tint = rgb * np.array([0.74, 0.78, 0.92], dtype=np.float32)
    amber_glow = np.array([255.0, 182.0, 44.0], dtype=np.float32) * np.maximum(0.45, em_luma)
    amber_rgb = night_tint * (1.0 - em_mask) + amber_glow * em_mask
    _save("amber", amber_rgb, alpha)

    # 2. Standby / Desync dimmed state
    luma_only = np.mean(rgb, axis=-1, keepdims=True)
    desat_rgb = rgb * 0.55 + luma_only * 0.45
    standby_base = desat_rgb * 0.78
    dim_glow = np.array([62.0, 118.0, 165.0], dtype=np.float32) * 0.42
    standby_rgb = standby_base * (1.0 - em_mask) + dim_glow * em_mask
    _save("standby", standby_rgb, alpha)

    # 3. Maintenance / Worn state (deterministic procedural scratches & grime)
    h, w = rgb.shape[:2]
    rng = np.random.default_rng(1337)
    noise = rng.normal(0.0, 1.0, (h, w, 1)).astype(np.float32)
    # Smear slightly horizontally for brushed scuffs
    scuff = 0.5 * noise + 0.5 * np.roll(noise, 1, axis=1)
    opaque = (alpha > 190.0).astype(np.float32)
    scratches = (np.abs(scuff) > 1.75).astype(np.float32) * opaque
    worn_rgb = (rgb * 0.76 + luma_only * 0.14) * (1.0 - 0.55 * scratches) + 28.0 * scratches
    worn_rgb = worn_rgb * (1.0 - em_mask * 0.65)
    _save("worn", worn_rgb, alpha)

    return outputs


def build_generic_preview(
    out_dir: Path,
    prefix: str,
    rendered_paths: list[Path],
    variant_paths: dict[str, Path],
) -> Path:
    """Arrange rendered sprites, maps, and state variants into one contact sheet."""
    items: list[tuple[str, Path]] = []
    for p in rendered_paths:
        if p.is_file():
            items.append((p.stem.replace(f"{prefix}_", "").upper(), p))
    for tag, p in variant_paths.items():
        if p.is_file():
            items.append((f"POST: {tag.upper()}", p))

    cols = min(4, max(1, len(items)))
    rows = max(1, (len(items) + cols - 1) // cols)
    card_w, card_h = 260, 260
    pad = 20
    sheet_w = max(560, pad * 2 + cols * card_w + max(0, cols - 1) * 16)
    sheet_h = 64 + rows * card_h + max(0, rows - 1) * 16 + pad

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (9, 17, 31, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 18), f"BLENDER BRIDGE EXPORT: {prefix.upper()}", fill=(168, 226, 255, 255))

    for idx, (label, path) in enumerate(items):
        c = idx % cols
        r = idx // cols
        x = pad + c * (card_w + 16)
        y = 54 + r * (card_h + 16)
        draw.rounded_rectangle(
            (x, y, x + card_w, y + card_h),
            radius=9,
            fill=(13, 25, 44, 255),
            outline=(45, 98, 154, 255),
        )
        img = Image.open(path).convert("RGBA").resize((220, 220), Image.Resampling.LANCZOS)
        sheet.alpha_composite(img, (x + 20, y + 6))
        draw.text((x + 16, y + 234), label[:28], fill=(215, 238, 255, 255))

    out_preview = out_dir / f"preview_{prefix}.png"
    sheet.save(out_preview, "PNG")
    return out_preview


# ---------------------------------------------------------------------------
# Extended 3/4 Oblique Rectangular RTS Map & Parts Previews (Dune 2000 / RA)
# ---------------------------------------------------------------------------

def _crop_seamless_oblique_tiles(out_dir: Path) -> dict[str, Image.Image]:
    """Crop exact 128x96 seamless rectangular tiles from oversized 256x256 ground renders."""
    anchor_y = int(round(SPRITE_SIZE * OBLIQUE_ANCHOR_Y_FRAC))  # 184
    box = (64, anchor_y - OBLIQUE_TILE_H // 2, 64 + OBLIQUE_TILE_W, anchor_y + OBLIQUE_TILE_H // 2)
    mapping = {
        "titanium": ("ext_ground_titanium", "ext_tile_titanium_128x96"),
        "road_h": ("ext_ground_road_h", "ext_tile_road_h_128x96"),
        "plaza": ("ext_ground_plaza", "ext_tile_plaza_128x96"),
    }
    tiles: dict[str, Image.Image] = {}
    for key, (src_stem, dst_stem) in mapping.items():
        cropped = Image.open(out_dir / f"{src_stem}.png").convert("RGBA").crop(box)
        cropped.save(out_dir / f"{dst_stem}.png", "PNG")
        tiles[key] = cropped
    return tiles


def _paste_oblique(
    canvas: Image.Image,
    sprite: Image.Image,
    gx: float,
    gy: float,
    map_x0: int,
    map_y0: int,
) -> None:
    """Paste any 3/4 oblique sprite onto rectangular tile (gx, gy), gy increasing South."""
    ax = map_x0 + int(round(gx * OBLIQUE_TILE_W + OBLIQUE_TILE_W * 0.5))
    ay = map_y0 + int(round(gy * OBLIQUE_TILE_H + OBLIQUE_TILE_H * 0.5))
    tx = ax - sprite.width // 2
    ty = ay - int(round(sprite.height * OBLIQUE_ANCHOR_Y_FRAC))
    canvas.alpha_composite(sprite, (tx, ty))


def build_extended_rts_previews(out_dir: Path, force: bool = False) -> tuple[Path, Path]:
    """Assemble wide 12x7 extended RTS map + separate parts/variants sheet."""
    tiles = _crop_seamless_oblique_tiles(out_dir)

    # Also synthesize fast amber / standby / worn variants on Wall 1x H
    wall_lit = out_dir / "ext_wall_h_1x.png"
    wall_em = out_dir / "ext_wall_h_1x_emissive.png"
    variants = generate_fast_state_variants(
        wall_lit, wall_em if wall_em.is_file() else None, out_dir, "ext_wall_h_1x", force=force,
    )

    # --- Preview 1: Wide 12x7 Extended Rectangular RTS Map (1664 x 840) ---
    cols, rows = 12, 7
    map_x0, map_y0 = 64, 92
    map_w = cols * OBLIQUE_TILE_W
    map_h = rows * OBLIQUE_TILE_H
    sheet1 = Image.new("RGBA", (map_w + 128, map_h + 160), (8, 15, 27, 255))
    draw1 = ImageDraw.Draw(sheet1)

    draw1.text(
        (64, 24),
        "EXTENDED 3/4 OBLIQUE RTS MAP (DUNE 2000 / RED ALERT GRID) - 128x96 RECTANGULAR TILES",
        fill=(168, 226, 255, 255),
    )
    draw1.text(
        (64, 48),
        "DEUS Fortress (Left) + Tactical Energy Road (Center) + Extended Railway & Kids Amusement Park (Right)",
        fill=(120, 185, 225, 255),
    )

    # 1) Seamless rectangular terrain fill across 12 x 7 grid
    for gy in range(rows):
        for gx in range(cols):
            if gy == 4:
                tile_img = tiles["road_h"]
            elif (7 <= gx <= 10 and 1 <= gy <= 3) or (2 <= gx <= 4 and gy == 2):
                tile_img = tiles["plaza"]
            else:
                tile_img = tiles["titanium"]
            sheet1.alpha_composite(tile_img, (map_x0 + gx * OBLIQUE_TILE_W, map_y0 + gy * OBLIQUE_TILE_H))

    # Faint tactical grid overlay (optional subtle guide)
    for gx in range(cols + 1):
        lx = map_x0 + gx * OBLIQUE_TILE_W
        draw1.line((lx, map_y0, lx, map_y0 + map_h), fill=(45, 110, 165, 38), width=1)
    for gy in range(rows + 1):
        ly = map_y0 + gy * OBLIQUE_TILE_H
        draw1.line((map_x0, ly, map_x0 + map_w, ly), fill=(45, 110, 165, 38), width=1)

    sprites = {
        "track_h": _load_sprite(out_dir, "ext_track_h"),
        "track_v": _load_sprite(out_dir, "ext_track_v"),
        "track_curve": _load_sprite(out_dir, "ext_track_curve_ws"),
        "wall_h": _load_sprite(out_dir, "ext_wall_h_1x"),
        "wall_h2": _load_sprite(out_dir, "ext_wall_h_2x"),
        "wall_v": _load_sprite(out_dir, "ext_wall_v_1x"),
        "c_nw": _load_sprite(out_dir, "ext_corner_nw"),
        "c_ne": _load_sprite(out_dir, "ext_corner_ne"),
        "c_sw": _load_sprite(out_dir, "ext_corner_sw"),
        "c_se": _load_sprite(out_dir, "ext_corner_se"),
        "gate": _load_sprite(out_dir, "ext_gate_h"),
        "tower_base": _load_sprite(out_dir, "ext_tower_base"),
        "tower_turret": _load_sprite(out_dir, "ext_tower_turret"),
        "loco": _load_sprite(out_dir, "ext_loco_e"),
        "pass": _load_sprite(out_dir, "ext_passenger_h"),
        "cargo": _load_sprite(out_dir, "ext_cargo_h"),
        "ferris": _load_sprite(out_dir, "ext_ferris_wheel"),
        "carousel": _load_sprite(out_dir, "ext_carousel"),
        "slide": _load_sprite(out_dir, "ext_slide_tower"),
        "fence_h": _load_sprite(out_dir, "ext_fence_h"),
        "fence_v": _load_sprite(out_dir, "ext_fence_v"),
    }

    # 2) Ground-level tracks along extended railway row gy=5, curving South at (10,5) -> (10,6)
    for gx in range(0, 10):
        _paste_oblique(sheet1, sprites["track_h"], gx, 5.0, map_x0, map_y0)
    _paste_oblique(sheet1, sprites["track_curve"], 10.0, 5.0, map_x0, map_y0)
    _paste_oblique(sheet1, sprites["track_v"], 10.0, 6.0, map_x0, map_y0)

    # 3) All standing modular objects sorted North-to-South by gy (then layer, then gx)
    objects: list[tuple[float, int, float, str]] = [
        # Fortress back wall (row 1): NW corner (1,1), Wall 2x (2.5,1), Wall 1x (4,1), NE corner (5,1)
        (1.0, 0, 1.0, "c_nw"),
        (1.0, 0, 2.5, "wall_h2"),
        (1.0, 0, 4.0, "wall_h"),
        (1.0, 0, 5.0, "c_ne"),
        # Fortress side walls & center tower (row 2)
        (2.0, 0, 1.0, "wall_v"),
        (2.0, 0, 3.0, "tower_base"),
        (2.0, 1, 3.0, "tower_turret"),
        (2.0, 0, 5.0, "wall_v"),
        # Fortress front wall + gate (row 3)
        (3.0, 0, 1.0, "c_sw"),
        (3.0, 0, 2.0, "wall_h"),
        (3.0, 0, 3.0, "gate"),
        (3.0, 0, 4.0, "wall_h"),
        (3.0, 0, 5.0, "c_se"),
        # Kids Amusement Park back fence & rides (rows 1..3, cols 7..10)
        (0.6, 0, 7.0, "fence_h"),
        (0.6, 0, 8.0, "fence_h"),
        (0.6, 0, 9.0, "fence_h"),
        (0.6, 0, 10.0, "fence_h"),
        (1.0, 0, 6.6, "fence_v"),
        (2.0, 0, 6.6, "fence_v"),
        (3.0, 0, 6.6, "fence_v"),
        (1.0, 0, 10.4, "fence_v"),
        (2.0, 0, 10.4, "fence_v"),
        (3.0, 0, 10.4, "fence_v"),
        (1.5, 0, 8.0, "ferris"),
        (1.5, 0, 9.5, "carousel"),
        (2.7, 0, 8.2, "slide"),
        (3.4, 0, 7.0, "fence_h"),
        (3.4, 0, 8.0, "fence_h"),
        (3.4, 0, 9.0, "fence_h"),
        (3.4, 0, 10.0, "fence_h"),
        # Extended Train Consist along row 5
        (5.0, 0, 2.0, "cargo"),
        (5.0, 0, 3.0, "pass"),
        (5.0, 0, 4.0, "pass"),
        (5.0, 0, 5.0, "loco"),
    ]
    objects.sort(key=lambda item: (item[0], item[1], item[2]))
    for gy, _, gx, key in objects:
        _paste_oblique(sheet1, sprites[key], gx, gy, map_x0, map_y0)

    draw1.rectangle((map_x0, map_y0, map_x0 + map_w, map_y0 + map_h), outline=(52, 185, 240, 255), width=2)
    p1 = out_dir / "preview_01_extended_rts_map.png"
    sheet1.save(p1, "PNG")

    # --- Preview 2: Separate Modular Parts + 4 Directions + Maps & Variants ---
    cards = [
        ("TILE TITANIUM 128x96", tiles["titanium"]),
        ("TILE ROAD E-W 128x96", tiles["road_h"]),
        ("WALL 1X E-W", sprites["wall_h"]),
        ("WALL 2X E-W (EXTENDED)", sprites["wall_h2"]),
        ("CORNER NW", sprites["c_nw"]),
        ("FORTIFIED GATE", sprites["gate"]),
        ("TOWER BASE", sprites["tower_base"]),
        ("DETACHABLE TURRET", sprites["tower_turret"]),
        ("LOCO EAST (0 deg)", _load_sprite(out_dir, "ext_loco_e")),
        ("LOCO NORTH (90 deg)", _load_sprite(out_dir, "ext_loco_n")),
        ("LOCO WEST (180 deg)", _load_sprite(out_dir, "ext_loco_w")),
        ("LOCO SOUTH (270 deg)", _load_sprite(out_dir, "ext_loco_s")),
        ("WALL NORMAL PASS", _load_sprite(out_dir, "ext_wall_h_1x_normal")),
        ("WALL EMISSIVE MASK", _load_sprite(out_dir, "ext_wall_h_1x_emissive")),
        ("POST: AMBER ALERT", Image.open(variants["amber"]).convert("RGBA")),
        ("POST: STANDBY / WORN", Image.open(variants["worn"]).convert("RGBA")),
    ]
    sheet2 = Image.new("RGBA", (1240, 1140), (8, 15, 27, 255))
    draw2 = ImageDraw.Draw(sheet2)
    draw2.text(
        (26, 18),
        "EXTENDED 3/4 OBLIQUE MODULES + 4 DIRECTIONS (E/N/W/S) + NORMAL / EMISSIVE / STATES",
        fill=(168, 226, 255, 255),
    )
    for idx, (label, im) in enumerate(cards):
        c = idx % 4
        r = idx // 4
        x = 26 + c * 298
        y = 54 + r * 268
        draw2.rounded_rectangle(
            (x, y, x + 280, y + 250),
            radius=9,
            fill=(13, 25, 44, 255),
            outline=(45, 98, 154, 255),
        )
        # Preserve aspect ratio when displaying 128x96 or 384x256 sprites in 220x200 card box
        box_scale = min(230.0 / im.width, 200.0 / im.height)
        nw = max(1, int(round(im.width * box_scale)))
        nh = max(1, int(round(im.height * box_scale)))
        resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
        sheet2.alpha_composite(resized, (x + (280 - nw) // 2, y + (215 - nh) // 2))
        draw2.text((x + 22, y + 226), label, fill=(215, 238, 255, 255))

    p2 = out_dir / "preview_02_extended_parts_and_states.png"
    sheet2.save(p2, "PNG")
    return p1, p2


# ---------------------------------------------------------------------------
# Red Alert-Style Extended 3/4 Oblique Modular City Kit (Cross-Project Pack)
# ---------------------------------------------------------------------------

def _paste_oblique_anchored(
    canvas: Image.Image,
    sprite: Image.Image,
    gx: float,
    gy: float,
    map_x0: int,
    map_y0: int,
    anchor_y_frac: float = OBLIQUE_ANCHOR_Y_FRAC,
) -> tuple[int, int]:
    """Paste any 3/4 oblique sprite onto rectangular tile (gx, gy), returning screen anchor (ax, ay)."""
    ax = map_x0 + int(round(gx * OBLIQUE_TILE_W + OBLIQUE_TILE_W * 0.5))
    ay = map_y0 + int(round(gy * OBLIQUE_TILE_H + OBLIQUE_TILE_H * 0.5))
    tx = ax - sprite.width // 2
    ty = ay - int(round(sprite.height * anchor_y_frac))
    canvas.alpha_composite(sprite, (tx, ty))
    return ax, ay


def _crop_city_tiles(out_dir: Path) -> dict[str, Image.Image]:
    """Crop oversized 256x256 raw terrain renders into seamless 128x96 tiles."""
    raw_dir = out_dir / "raw_tiles"
    tiles_dir = out_dir / "tiles"
    tiles_dir.mkdir(parents=True, exist_ok=True)
    anchor_y = int(round(SPRITE_SIZE * OBLIQUE_ANCHOR_Y_FRAC))  # 184
    box = (64, anchor_y - OBLIQUE_TILE_H // 2, 64 + OBLIQUE_TILE_W, anchor_y + OBLIQUE_TILE_H // 2)

    tile_names = [
        "tile_grass",
        "tile_plaza",
        "tile_road_h",
        "tile_road_v",
        "tile_road_cross",
        "tile_road_t_south",
        "tile_road_t_east",
        "tile_road_t_north",
        "tile_road_t_west",
        "tile_road_corner_se",
        "tile_road_corner_ne",
        "tile_road_corner_nw",
        "tile_road_corner_sw",
        "tile_river_v",
    ]
    tiles: dict[str, Image.Image] = {}
    for name in tile_names:
        src = raw_dir / f"{name}.png"
        dst = tiles_dir / f"{name}.png"
        cropped = Image.open(src).convert("RGBA").crop(box)
        cropped.save(dst, "PNG")
        tiles[name] = cropped
    shutil.rmtree(raw_dir, ignore_errors=True)
    return tiles


def _build_night_ops_map(
    day_img: Image.Image,
    map_x0: int,
    map_y0: int,
    map_w: int,
    map_h: int,
    glow_points: list[tuple[int, int, float, tuple[int, int, int], float]],
) -> Image.Image:
    """Create a rich Night-Ops atmospheric map with additive warm/cyan lighting blooms."""
    arr = np.asarray(day_img.convert("RGBA"), dtype=np.float32)
    h, w = arr.shape[:2]

    # Cool moonlit night grading on map interior while preserving crisp structural detail
    graded = arr.copy()
    rgb = graded[..., :3]
    # Darken & shift toward deep midnight slate-blue inside the map frame
    night_rgb = np.empty_like(rgb)
    night_rgb[..., 0] = rgb[..., 0] * 0.30
    night_rgb[..., 1] = rgb[..., 1] * 0.37
    night_rgb[..., 2] = rgb[..., 2] * 0.56 + 6.0

    # Keep header/border UI clean; grade map rectangle
    y_slice = slice(map_y0, map_y0 + map_h)
    x_slice = slice(map_x0, map_x0 + map_w)
    graded[y_slice, x_slice, :3] = night_rgb[y_slice, x_slice]

    # Preserve bright emissive pixels already glowing in daytime sprites
    map_rgb = rgb[y_slice, x_slice]
    bright_mask = np.clip((np.max(map_rgb, axis=-1, keepdims=True) - 185.0) / 70.0, 0.0, 1.0)
    graded[y_slice, x_slice, :3] = (
        graded[y_slice, x_slice, :3] * (1.0 - 0.55 * bright_mask)
        + map_rgb * (0.65 * bright_mask)
    )

    # Additive radial Gaussian glow pools (calibrated so overlapping lights never wash out detail)
    yy, xx = np.mgrid[0:map_h, 0:map_w].astype(np.float32)
    glow_buf = np.zeros((map_h, map_w, 3), dtype=np.float32)
    for ax, ay, radius, color, strength in glow_points:
        lx = ax - map_x0
        ly = ay - map_y0
        if lx < -radius * 2 or lx > map_w + radius * 2 or ly < -radius * 2 or ly > map_h + radius * 2:
            continue
        dist2 = (xx - lx) ** 2 + (yy - ly) ** 2
        r_eff = radius * 0.58
        falloff = np.exp(-dist2 / (2.0 * (r_eff ** 2))) * (strength * 0.28)
        glow_buf[..., 0] += falloff * color[0]
        glow_buf[..., 1] += falloff * color[1]
        glow_buf[..., 2] += falloff * color[2]

    # Soft screen-like knee compression to preserve highlights
    base_map = graded[y_slice, x_slice, :3]
    compressed_glow = glow_buf * (1.0 - np.clip(base_map / 255.0, 0.0, 0.85) * 0.65)
    graded[y_slice, x_slice, :3] = np.clip(base_map + compressed_glow, 0.0, 255.0)
    out = Image.fromarray(graded.astype(np.uint8), mode="RGBA")
    draw = ImageDraw.Draw(out)
    draw.rectangle((map_x0 - 1, map_y0 - 1, map_x0 + map_w, map_y0 + map_h), outline=(65, 195, 255, 255), width=2)
    return out


def build_red_alert_city_pack(out_dir: Path, force: bool = False) -> tuple[Path, Path, Path]:
    """Assemble Day & Night 16x10 Extended City Panoramas, Asset Catalog, manifest.json & README."""
    tiles = _crop_city_tiles(out_dir)
    sprites_dir = out_dir / "sprites"
    previews_dir = out_dir / "previews"
    previews_dir.mkdir(parents=True, exist_ok=True)

    # Fast state variants on Command HQ & Tank
    variants_hq = generate_fast_state_variants(
        sprites_dir / "bldg_command_hq.png",
        sprites_dir / "bldg_command_hq_emissive.png",
        sprites_dir,
        "bldg_command_hq",
        force=force,
    )
    variants_tank = generate_fast_state_variants(
        sprites_dir / "veh_tank_e.png",
        sprites_dir / "veh_tank_e_emissive.png",
        sprites_dir,
        "veh_tank_e",
        force=force,
    )

    def _sp(name: str) -> Image.Image:
        return Image.open(sprites_dir / f"{name}.png").convert("RGBA")

    sprites = {
        "command_hq": _sp("bldg_command_hq"),
        "power_plant": _sp("bldg_power_plant"),
        "sky_tower": _sp("bldg_sky_tower"),
        "civic_hall": _sp("bldg_civic_hall"),
        "war_factory": _sp("bldg_war_factory"),
        "bridge_h": _sp("tile_bridge_h"),
        "apt_red": _sp("bldg_apartment_red"),
        "apt_cream": _sp("bldg_apartment_cream"),
        "shop": _sp("bldg_shop_corner"),
        "pillbox": _sp("bldg_pillbox"),
        "prism": _sp("bldg_prism_tower"),
        "fountain": _sp("bldg_park_fountain"),
        "wall_h": _sp("wall_concrete_h"),
        "wall_v": _sp("wall_concrete_v"),
        "checkpoint": _sp("wall_checkpoint_h"),
        "trees_oak": _sp("prop_trees_oak"),
        "trees_pine": _sp("prop_trees_pine"),
        "lamp": _sp("prop_streetlamp"),
        "crates": _sp("prop_crates_oil"),
        "tank_e": _sp("veh_tank_e"),
        "tank_n": _sp("veh_tank_n"),
        "tank_w": _sp("veh_tank_w"),
        "tank_s": _sp("veh_tank_s"),
        "truck_e": _sp("veh_truck_e"),
        "truck_s": _sp("veh_truck_s"),
        "sedan_e": _sp("veh_sedan_e"),
        "sedan_n": _sp("veh_sedan_n"),
    }

    # --- 16x10 Extended City Map Grid ---
    cols, rows = 16, 10
    map_x0, map_y0 = 48, 86
    map_w = cols * OBLIQUE_TILE_W  # 2048
    map_h = rows * OBLIQUE_TILE_H  # 960
    canvas_day = Image.new("RGBA", (map_w + 96, map_h + 134), (10, 18, 30, 255))
    draw = ImageDraw.Draw(canvas_day)

    draw.text(
        (map_x0, 22),
        "RED ALERT STYLE MODULAR CITY KIT - EXTENDED 16x10 OBLIQUE BATTLEFIELD (DAYLIGHT OPS)",
        fill=(218, 236, 255, 255),
    )
    draw.text(
        (map_x0, 46),
        "128x96 Seamless Terrain/Road/Canal Tiles  |  2x2 Hero Landmarks (384px)  |  1x1 Buildings, Bridges & Vehicles (256px)  |  Portable .GLB + .BLEND",
        fill=(132, 194, 235, 255),
    )

    # Terrain map matrix (all junctions mathematically aligned)
    terrain: list[list[str]] = [["tile_grass" for _ in range(cols)] for _ in range(rows)]

    # North-South River Canal at gx = 7
    for gy in range(rows):
        terrain[gy][7] = "tile_river_v"

    # Main East-West Highway (gy = 3) & South Avenue (gy = 7)
    for gx in range(cols):
        if gx != 7:
            terrain[3][gx] = "tile_road_h"
            terrain[7][gx] = "tile_road_h"

    # West Base Perimeter Avenue (gx = 1, gy = 3..7)
    terrain[3][1] = "tile_road_t_south"
    for gy in (4, 5, 6):
        terrain[gy][1] = "tile_road_v"
    terrain[7][1] = "tile_road_t_north"

    # East Downtown Boulevard Loop (gx = 10 & gx = 14, gy = 0..9)
    terrain[0][10] = "tile_road_corner_se"
    for gx in (11, 12, 13):
        terrain[0][gx] = "tile_road_h"
    terrain[0][14] = "tile_road_corner_sw"

    for gy in (1, 2, 4, 5, 6, 8, 9):
        terrain[gy][10] = "tile_road_v"
        terrain[gy][14] = "tile_road_v"

    for gy in (3, 7):
        terrain[gy][10] = "tile_road_cross"
        terrain[gy][14] = "tile_road_cross"

    # Paved Plaza Zones (HQ/Power Plant apron, Civic Hall garden, Central Fountain Square, Sky Tower Plaza)
    for gx in range(2, 6):
        for gy in range(1, 3):
            terrain[gy][gx] = "tile_plaza"
    for gx in (11, 12, 13):
        for gy in (1, 2, 4, 5, 6):
            terrain[gy][gx] = "tile_plaza"
    for gx in (11, 12, 13):
        terrain[8][gx] = "tile_plaza"
    for gx in (11, 12):
        terrain[9][gx] = "tile_plaza"

    for gy in range(rows):
        for gx in range(cols):
            tile_img = tiles[terrain[gy][gx]]
            canvas_day.alpha_composite(tile_img, (map_x0 + gx * OBLIQUE_TILE_W, map_y0 + gy * OBLIQUE_TILE_H))

    # Bridges over the canal (drawn right over water before vehicles)
    _paste_oblique_anchored(canvas_day, sprites["bridge_h"], 7.0, 3.0, map_x0, map_y0, OBLIQUE_ANCHOR_Y_FRAC)
    _paste_oblique_anchored(canvas_day, sprites["bridge_h"], 7.0, 7.0, map_x0, map_y0, OBLIQUE_ANCHOR_Y_FRAC)

    # Standing Objects: (sort_y, layer, gx, gy, sprite_key, anchor_y_frac, night_glow_spec)
    # night_glow_spec: None or (dx_px, dy_px, radius, rgb, strength)
    objects: list[tuple[float, int, float, float, str, float, tuple[int, int, float, tuple[int, int, int], float] | None]] = [
        # --- North Woods & Riverbank Framing (row 0) ---
        (0.4, 0, 0.2, 0.2, "trees_pine", 0.72, None),
        (0.4, 0, 1.2, 0.2, "trees_oak", 0.72, None),
        (0.4, 0, 5.9, 0.2, "trees_pine", 0.72, None),
        (0.4, 0, 8.3, 0.3, "trees_oak", 0.72, None),
        (0.4, 0, 9.2, 0.2, "trees_pine", 0.72, None),
        (0.4, 0, 15.2, 0.3, "trees_oak", 0.72, None),

        # --- West Sector: Allied Military Base (rows 1..6, cols 0..6) ---
        (2.42, 0, 2.5, 1.5, "command_hq", 0.66, (30, -35, 110.0, (70, 210, 255), 0.75)),
        (2.42, 0, 4.5, 1.5, "power_plant", 0.66, (0, -35, 125.0, (60, 220, 255), 0.90)),
        (1.4, 0, 0.2, 1.2, "trees_pine", 0.72, None),
        (2.4, 0, 0.2, 2.2, "trees_oak", 0.72, None),
        (2.45, 0, 6.0, 2.0, "prism", 0.72, (0, -56, 76.0, (75, 225, 255), 0.85)),
        (3.35, 0, 6.0, 3.0, "checkpoint", 0.72, (-22, -20, 55.0, (255, 195, 95), 0.65)),
        (3.25, 1, 7.0, 3.0, "tank_e", 0.72, (24, -6, 48.0, (255, 215, 120), 0.55)),
        (3.25, 1, 4.0, 3.0, "tank_e", 0.72, (24, -6, 48.0, (255, 215, 120), 0.55)),
        (3.25, 1, 2.1, 3.0, "truck_e", 0.72, (24, -6, 45.0, (255, 210, 115), 0.50)),
        (4.3, 0, 0.1, 4.0, "wall_v", 0.72, None),
        (5.3, 0, 0.1, 5.0, "wall_v", 0.72, None),
        (6.3, 0, 0.1, 6.0, "wall_v", 0.72, None),
        (4.45, 0, 5.3, 4.2, "pillbox", 0.72, (0, -10, 42.0, (255, 85, 70), 0.45)),
        (5.92, 0, 2.5, 5.0, "war_factory", 0.66, (0, -18, 115.0, (255, 175, 75), 0.80)),
        (6.35, 0, 4.3, 5.8, "crates", 0.72, None),
        (6.45, 0, 6.0, 6.0, "prism", 0.72, (0, -56, 76.0, (75, 225, 255), 0.85)),
        (6.3, 0, 4.9, 6.2, "wall_h", 0.72, None),
        (5.3, 1, 1.0, 5.0, "truck_s", 0.72, (0, 14, 46.0, (255, 210, 115), 0.50)),
        (7.25, 1, 5.4, 7.0, "tank_w", 0.72, (-24, -6, 48.0, (255, 215, 120), 0.55)),
        (7.25, 1, 7.0, 7.0, "tank_e", 0.72, (24, -6, 48.0, (255, 215, 120), 0.55)),
        (8.45, 0, 0.5, 8.2, "trees_pine", 0.72, None),
        (8.45, 0, 2.0, 8.4, "trees_oak", 0.72, None),
        (8.45, 0, 3.6, 8.2, "apt_cream", 0.72, (0, -24, 68.0, (255, 185, 90), 0.60)),
        (8.45, 0, 4.8, 8.2, "apt_red", 0.72, (0, -28, 72.0, (255, 180, 85), 0.65)),
        (8.45, 0, 6.0, 8.4, "pillbox", 0.72, (0, -10, 42.0, (255, 85, 70), 0.45)),
        (9.45, 0, 1.1, 9.1, "trees_pine", 0.72, None),
        (9.45, 0, 5.7, 9.2, "trees_oak", 0.72, None),

        # --- East Sector: Riverfront Park, Civic Hall & Living City ---
        (1.45, 0, 8.4, 1.3, "trees_oak", 0.72, None),
        (1.45, 0, 9.2, 1.5, "lamp", 0.72, (-12, -38, 62.0, (255, 195, 95), 0.78)),
        (2.45, 0, 8.5, 2.2, "apt_red", 0.72, (0, -28, 72.0, (255, 180, 85), 0.65)),
        (2.45, 0, 9.3, 2.3, "trees_pine", 0.72, None),
        (2.42, 0, 11.5, 1.5, "civic_hall", 0.66, (0, -26, 120.0, (255, 190, 95), 0.80)),
        (1.45, 0, 13.0, 1.3, "trees_oak", 0.72, None),
        (2.45, 0, 13.0, 2.2, "apt_cream", 0.72, (0, -24, 68.0, (255, 185, 90), 0.60)),
        (2.45, 0, 15.1, 1.8, "apt_red", 0.72, (0, -28, 72.0, (255, 180, 85), 0.65)),

        # Vehicles on East Highways
        (3.25, 1, 9.0, 3.0, "sedan_e", 0.72, (20, -4, 42.0, (255, 225, 145), 0.55)),
        (3.25, 1, 12.2, 3.0, "truck_e", 0.72, (24, -6, 45.0, (255, 210, 115), 0.50)),
        (3.25, 1, 14.9, 3.0, "sedan_e", 0.72, (20, -4, 42.0, (255, 225, 145), 0.55)),

        # Canal Park & Central Civic Square (rows 4..6)
        (4.45, 0, 8.4, 4.3, "trees_oak", 0.72, None),
        (5.45, 0, 8.8, 5.2, "apt_cream", 0.72, (0, -24, 68.0, (255, 185, 90), 0.60)),
        (6.45, 0, 8.4, 6.2, "pillbox", 0.72, (0, -10, 42.0, (255, 85, 70), 0.45)),
        (4.45, 0, 11.1, 4.1, "apt_red", 0.72, (0, -28, 72.0, (255, 180, 85), 0.65)),
        (4.45, 0, 12.9, 4.1, "shop", 0.72, (0, -20, 68.0, (95, 220, 255), 0.65)),
        (5.45, 0, 11.0, 5.2, "lamp", 0.72, (-12, -38, 62.0, (255, 195, 95), 0.78)),
        (5.45, 0, 12.0, 5.0, "fountain", 0.72, (0, -22, 76.0, (70, 225, 255), 0.72)),
        (5.45, 0, 13.0, 5.2, "lamp", 0.72, (-12, -38, 62.0, (255, 195, 95), 0.78)),
        (6.45, 0, 11.1, 6.0, "shop", 0.72, (0, -20, 68.0, (95, 220, 255), 0.65)),
        (6.45, 0, 12.9, 6.0, "apt_cream", 0.72, (0, -24, 68.0, (255, 185, 90), 0.60)),
        (4.45, 0, 15.1, 4.3, "apt_cream", 0.72, (0, -24, 68.0, (255, 185, 90), 0.60)),
        (5.45, 0, 15.1, 5.4, "trees_oak", 0.72, None),
        (6.45, 0, 15.1, 6.2, "shop", 0.72, (0, -20, 68.0, (95, 220, 255), 0.65)),

        # South Avenue Traffic & Financial Skyscraper District (rows 7..9)
        (5.25, 1, 10.0, 5.2, "sedan_n", 0.72, (0, -18, 40.0, (255, 225, 145), 0.45)),
        (7.25, 1, 9.2, 7.0, "tank_e", 0.72, (24, -6, 48.0, (255, 215, 120), 0.55)),
        (7.25, 1, 12.3, 7.0, "sedan_e", 0.72, (20, -4, 42.0, (255, 225, 145), 0.55)),
        (8.45, 0, 8.6, 8.2, "trees_pine", 0.72, None),
        (9.45, 0, 8.4, 9.1, "trees_oak", 0.72, None),
        (9.42, 0, 11.5, 8.5, "sky_tower", 0.66, (0, -55, 145.0, (255, 198, 105), 0.92)),
        (8.45, 0, 13.0, 8.2, "shop", 0.72, (0, -20, 68.0, (95, 220, 255), 0.65)),
        (9.45, 0, 13.1, 9.1, "lamp", 0.72, (-12, -38, 62.0, (255, 195, 95), 0.78)),
        (8.45, 0, 15.1, 8.3, "apt_red", 0.72, (0, -28, 72.0, (255, 180, 85), 0.65)),
        (9.45, 0, 15.1, 9.2, "trees_oak", 0.72, None),
    ]

    objects.sort(key=lambda it: (it[0], it[1], it[2]))
    glow_points: list[tuple[int, int, float, tuple[int, int, int], float]] = []
    # Also add soft warm bridge lamp glows
    for bx in (7.0,):
        for by in (3.0, 7.0):
            ax = map_x0 + int(round(bx * OBLIQUE_TILE_W + OBLIQUE_TILE_W * 0.5))
            ay = map_y0 + int(round(by * OBLIQUE_TILE_H + OBLIQUE_TILE_H * 0.5))
            glow_points.append((ax, ay - 6, 56.0, (255, 190, 90), 0.45))

    for _, _, gx, gy, key, anchor_frac, glow in objects:
        ax, ay = _paste_oblique_anchored(canvas_day, sprites[key], gx, gy, map_x0, map_y0, anchor_frac)
        if glow is not None:
            dx, dy, rad, col_rgb, strength = glow
            glow_points.append((ax + dx, ay + dy, rad, col_rgb, strength))

    draw.rectangle((map_x0 - 1, map_y0 - 1, map_x0 + map_w, map_y0 + map_h), outline=(65, 175, 235, 255), width=2)
    p1 = previews_dir / "preview_01_red_alert_extended_city_day.png"
    canvas_day.save(p1, "PNG")

    # --- Showcase 2: Night-Ops Illuminated 16x10 Map ---
    canvas_night = _build_night_ops_map(canvas_day, map_x0, map_y0, map_w, map_h, glow_points)
    draw_night = ImageDraw.Draw(canvas_night)
    draw_night.rectangle((0, 0, canvas_night.width, 74), fill=(7, 12, 22, 255))
    draw_night.text(
        (map_x0, 22),
        "RED ALERT STYLE MODULAR CITY KIT - EXTENDED 16x10 BATTLEFIELD (NIGHT-OPS ILLUMINATION)",
        fill=(145, 225, 255, 255),
    )
    draw_night.text(
        (map_x0, 46),
        "Simulated Atmospheric Night Grade + Dynamic Emissive Blooms (Streetlamps, Windows, Power Coils, Prism Towers & Headlights)",
        fill=(110, 178, 220, 255),
    )
    p2 = previews_dir / "preview_02_red_alert_extended_city_night.png"
    canvas_night.save(p2, "PNG")

    # --- Showcase 3: Full Modular Asset Catalog ---
    catalog_items: list[tuple[str, Image.Image]] = [
        ("TILE: GRASS", tiles["tile_grass"]),
        ("TILE: ROAD E-W", tiles["tile_road_h"]),
        ("TILE: CROSSWALK +", tiles["tile_road_cross"]),
        ("TILE: T-JUNCTION", tiles["tile_road_t_south"]),
        ("TILE: CORNER SE", tiles["tile_road_corner_se"]),
        ("TILE: CANAL RIVER", tiles["tile_river_v"]),
        ("1x1: STEEL BRIDGE", sprites["bridge_h"]),
        ("1x1: PLAZA FOUNTAIN", sprites["fountain"]),
        ("2x2: COMMAND HQ", sprites["command_hq"]),
        ("2x2: POWER PLANT", sprites["power_plant"]),
        ("2x2: SKY TOWER", sprites["sky_tower"]),
        ("2x2: CIVIC HALL", sprites["civic_hall"]),
        ("2x2: WAR FACTORY", sprites["war_factory"]),
        ("1x1: RED APT", sprites["apt_red"]),
        ("1x1: CREAM APT", sprites["apt_cream"]),
        ("1x1: CORNER SHOP", sprites["shop"]),
        ("1x1: PILLBOX", sprites["pillbox"]),
        ("1x1: PRISM TOWER", sprites["prism"]),
        ("1x1: BLAST WALL", sprites["wall_h"]),
        ("1x1: CHECKPOINT", sprites["checkpoint"]),
        ("PROP: OAK TREES", sprites["trees_oak"]),
        ("PROP: PINE TREES", sprites["trees_pine"]),
        ("PROP: LAMP & BENCH", sprites["lamp"]),
        ("PROP: CRATES & OIL", sprites["crates"]),
        ("TANK EAST (0 deg)", sprites["tank_e"]),
        ("TANK NORTH (90 deg)", sprites["tank_n"]),
        ("TANK WEST (180 deg)", sprites["tank_w"]),
        ("TANK SOUTH (270 deg)", sprites["tank_s"]),
        ("MILITARY TRUCK", sprites["truck_e"]),
        ("CIVILIAN SEDAN", sprites["sedan_e"]),
        ("HQ NORMAL PASS", _sp("bldg_command_hq_normal")),
        ("HQ EMISSIVE MASK", _sp("bldg_command_hq_emissive")),
        ("HQ AMBER ALERT", Image.open(variants_hq["amber"]).convert("RGBA")),
        ("HQ WORN / BATTLE", Image.open(variants_hq["worn"]).convert("RGBA")),
        ("TANK EMISSIVE", _sp("veh_tank_e_emissive")),
        ("TANK STANDBY", Image.open(variants_tank["standby"]).convert("RGBA")),
    ]

    cat_cols = 6
    cat_rows = (len(catalog_items) + cat_cols - 1) // cat_cols
    cw, ch = 230, 236
    pad = 24
    cat_w = pad * 2 + cat_cols * cw + (cat_cols - 1) * 14
    cat_h = 74 + cat_rows * ch + (cat_rows - 1) * 14 + pad
    cat_sheet = Image.new("RGBA", (cat_w, cat_h), (10, 18, 30, 255))
    cat_draw = ImageDraw.Draw(cat_sheet)
    cat_draw.text(
        (pad, 20),
        f"RED ALERT MODULAR CITY KIT - FULL CATALOG ({len(catalog_items)} VIEWS + 28 PORTABLE .GLB MODELS)",
        fill=(218, 236, 255, 255),
    )
    for idx, (label, im) in enumerate(catalog_items):
        c = idx % cat_cols
        r = idx // cat_cols
        x = pad + c * (cw + 14)
        y = 64 + r * (ch + 14)
        cat_draw.rounded_rectangle(
            (x, y, x + cw, y + ch),
            radius=8,
            fill=(16, 28, 46, 255),
            outline=(48, 108, 168, 255),
        )
        scale = min((cw - 24) / im.width, (ch - 42) / im.height)
        nw = max(1, int(round(im.width * scale)))
        nh = max(1, int(round(im.height * scale)))
        resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
        cat_sheet.alpha_composite(resized, (x + (cw - nw) // 2, y + (ch - 32 - nh) // 2))
        cat_draw.text((x + 14, y + ch - 24), label, fill=(215, 238, 255, 255))

    p3 = previews_dir / "preview_03_modular_asset_catalog.png"
    cat_sheet.save(p3, "PNG")

    # --- Portable manifest.json + README.md ---
    glb_files = sorted(p.name for p in (out_dir / "glb").glob("*.glb"))
    tile_files = sorted(p.name for p in (out_dir / "tiles").glob("*.png"))
    sprite_files = sorted(p.name for p in sprites_dir.glob("*.png"))

    manifest = {
        "kit_name": "Red Alert Style Modular City Kit",
        "projection": {
            "type": "3_4_oblique_rectangular",
            "elevation_deg": 48.5904,
            "tile_px": [OBLIQUE_TILE_W, OBLIQUE_TILE_H],
            "px_per_world_unit": 128,
            "anchor_y_frac_1x1": OBLIQUE_ANCHOR_Y_FRAC,
            "anchor_y_frac_2x2": 0.66,
            "sort_rule": "North-to-South by front ground Y (gy + footprint_half_y)",
        },
        "tiles_128x96": [f"tiles/{n}" for n in tile_files],
        "sprites_rgba": [f"sprites/{n}" for n in sprite_files],
        "models_3d_glb": [f"glb/{n}" for n in glb_files],
        "blend_source": "blend/red_alert_city_kit.blend",
        "previews": [
            f"previews/{p1.name}",
            f"previews/{p2.name}",
            f"previews/{p3.name}",
        ],
    }
    (out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    readme_text = (
        "# Red Alert Style Modular City Kit (Portable Cross-Engine Pack)\n\n"
        "Generated offline using local Blender 5.3 + Python 3.13.\n\n"
        "## Folder Contents\n"
        "- `tiles/` — Seamless `128x96` PNG rectangular terrain, road, junction, corner, plaza & canal tiles.\n"
        "- `sprites/` — Transparent RGBA sprites (`256x256` for 1x1 modules, `384x384` for 2x2 landmarks) + Normal, Emissive & state variants.\n"
        "- `glb/` — Individual `28` portable 3D `.glb` meshes ready for Godot 3D, Unity, Unreal, or Three.js.\n"
        "- `blend/` — Full editable Blender 5.3 source (`red_alert_city_kit.blend`).\n"
        "- `previews/` — Extended 16x10 Day & Night city showcases + full modular catalog.\n"
        "- `manifest.json` — Exact tile dimensions, anchor fractions (`0.72` for 1x1, `0.66` for 2x2), and file index.\n\n"
        "## Quick Import Into Another Project\n"
        "1. **2D RTS / City Builder (Godot / Unity / Custom):** Copy `tiles/` and `sprites/`. Set TileMap cell size to `128x96` px, "
        "set `Sprite2D` bottom-anchor offset so `anchor_y = height * 0.72` (1x1) or `height * 0.66` (2x2), and enable Y-sorting.\n"
        "2. **3D Engine:** Drag any `.glb` from `glb/` directly into Godot (`Node3D`), Unity, or Unreal.\n"
    )
    (out_dir / "README.md").write_text(readme_text, encoding="utf-8")

    return p1, p2, p3


# ---------------------------------------------------------------------------
# Pastel Mint & Violet Civilian Airport + Living City Kit (Cross-Project Pack)
# ---------------------------------------------------------------------------

def _crop_oblique_tiles(out_dir: Path, tile_names: list[str]) -> dict[str, Image.Image]:
    """Crop raw 256x256 terrain renders into seamless 128x96 rectangular tiles."""
    raw_dir = out_dir / "raw_tiles"
    tiles_dir = out_dir / "tiles"
    tiles_dir.mkdir(parents=True, exist_ok=True)
    anchor_y = int(round(SPRITE_SIZE * OBLIQUE_ANCHOR_Y_FRAC))
    box = (64, anchor_y - OBLIQUE_TILE_H // 2, 64 + OBLIQUE_TILE_W, anchor_y + OBLIQUE_TILE_H // 2)
    tiles: dict[str, Image.Image] = {}
    for name in tile_names:
        cropped = Image.open(raw_dir / f"{name}.png").convert("RGBA").crop(box)
        cropped.save(tiles_dir / f"{name}.png", "PNG")
        tiles[name] = cropped
    shutil.rmtree(raw_dir, ignore_errors=True)
    return tiles


def build_civilian_airport_pack(out_dir: Path, force: bool = False) -> tuple[Path, Path, Path]:
    """Assemble Day & Night 16x10 Airport + Mint/Violet Living City Maps, Catalog & Metadata."""
    tile_names = [
        "tile_grass",
        "tile_plaza",
        "tile_tarmac_apron",
        "tile_runway_h",
        "tile_runway_threshold_w",
        "tile_runway_threshold_e",
        "tile_road_h",
        "tile_road_v",
        "tile_road_cross",
        "tile_road_t_south",
    ]
    tiles = _crop_oblique_tiles(out_dir, tile_names)
    sprites_dir = out_dir / "sprites"
    previews_dir = out_dir / "previews"
    previews_dir.mkdir(parents=True, exist_ok=True)

    variants_term = generate_fast_state_variants(
        sprites_dir / "bldg_airport_terminal.png",
        sprites_dir / "bldg_airport_terminal_emissive.png",
        sprites_dir,
        "bldg_airport_terminal",
        force=force,
    )
    variants_van = generate_fast_state_variants(
        sprites_dir / "veh_icecream_van_e.png",
        sprites_dir / "veh_icecream_van_e_emissive.png",
        sprites_dir,
        "veh_icecream_van_e",
        force=force,
    )

    def _sp(name: str) -> Image.Image:
        return Image.open(sprites_dir / f"{name}.png").convert("RGBA")

    sprites = {
        "terminal": _sp("bldg_airport_terminal"),
        "tower": _sp("bldg_control_tower"),
        "hangar": _sp("bldg_aircraft_hangar"),
        "jet_mint_e": _sp("airliner_mint_e"),
        "jet_mint_w": _sp("airliner_mint_w"),
        "jet_violet_e": _sp("airliner_violet_e"),
        "jet_violet_n": _sp("airliner_violet_n"),
        "jet_lilac_e": _sp("airliner_lilac_e"),
        "tug": _sp("veh_airport_tug_e"),
        "travelers": _sp("people_travelers"),
        "crowd": _sp("people_crowd_plaza"),
        "crew": _sp("people_crew"),
        "hatch_e": _sp("veh_hatchback_mint_e"),
        "hatch_n": _sp("veh_hatchback_mint_n"),
        "suv_e": _sp("veh_suv_violet_e"),
        "suv_s": _sp("veh_suv_violet_s"),
        "conv_e": _sp("veh_convertible_lilac_e"),
        "conv_n": _sp("veh_convertible_lilac_n"),
        "taxi": _sp("veh_taxi_mint_e"),
        "amb_e": _sp("veh_ambulance_e"),
        "amb_n": _sp("veh_ambulance_n"),
        "amb_s": _sp("veh_ambulance_s"),
        "garb_e": _sp("veh_garbage_truck_e"),
        "garb_w": _sp("veh_garbage_truck_w"),
        "bus_violet_e": _sp("veh_bus_violet_e"),
        "bus_violet_s": _sp("veh_bus_violet_s"),
        "bus_mint_e": _sp("veh_bus_mint_e"),
        "icecream_e": _sp("veh_icecream_van_e"),
        "icecream_s": _sp("veh_icecream_van_s"),
        "food_truck": _sp("veh_food_truck_violet_e"),
        "cart": _sp("prop_icecream_cart"),
        "stall": _sp("prop_food_stall"),
        "bus_stop": _sp("prop_bus_stop"),
        "trees": _sp("prop_tree_mint_blossom"),
        "lamp": _sp("prop_lamp_pastel"),
    }

    cols, rows = 16, 10
    map_x0, map_y0 = 48, 86
    map_w = cols * OBLIQUE_TILE_W
    map_h = rows * OBLIQUE_TILE_H
    canvas_day = Image.new("RGBA", (map_w + 96, map_h + 134), (16, 20, 34, 255))
    draw = ImageDraw.Draw(canvas_day)

    draw.text(
        (map_x0, 22),
        "MINT & VIOLET CIVILIAN AIRPORT + LIVING CITY KIT - EXTENDED 16x10 PANORAMA (DAYLIGHT)",
        fill=(182, 248, 224, 255),
    )
    draw.text(
        (map_x0, 46),
        "Civilian Airport & Passenger Jets  |  Travelers & Crew  |  Cars, Ambulances, Garbage Trucks & Buses  |  Food Trucks & Ice Cream Carts",
        fill=(214, 186, 255, 255),
    )

    terrain: list[list[str]] = [["tile_grass" for _ in range(cols)] for _ in range(rows)]
    # Row 1: Full 16-tile Aviation Runway
    terrain[1][0] = "tile_runway_threshold_w"
    for gx in range(1, 15):
        terrain[1][gx] = "tile_runway_h"
    terrain[1][15] = "tile_runway_threshold_e"

    # Rows 2..3: Concrete Airport Tarmac Apron
    for gy in (2, 3):
        for gx in range(cols):
            terrain[gy][gx] = "tile_tarmac_apron"

    # Row 4: Terminal Forecourt Plaza (cols 5..14)
    for gx in range(5, 15):
        terrain[4][gx] = "tile_plaza"

    # Row 5: Main Arrivals Boulevard + Row 8 South Avenue + Cols 4 & 11 N-S Avenues
    for gx in range(cols):
        terrain[5][gx] = "tile_road_h"
        terrain[8][gx] = "tile_road_h"
    terrain[5][4] = "tile_road_t_south"
    terrain[5][11] = "tile_road_t_south"
    for gy in (6, 7, 9):
        terrain[gy][4] = "tile_road_v"
        terrain[gy][11] = "tile_road_v"
    terrain[8][4] = "tile_road_cross"
    terrain[8][11] = "tile_road_cross"

    # City Plaza Blocks (West Municipal Yard + Center Ice Cream/Food Festival + East Transit Hub)
    for gx in (1, 2, 3):
        for gy in (6, 7):
            terrain[gy][gx] = "tile_plaza"
    for gx in range(5, 11):
        for gy in (6, 7):
            terrain[gy][gx] = "tile_plaza"
    for gx in (12, 13, 14):
        for gy in (6, 7):
            terrain[gy][gx] = "tile_plaza"

    for gy in range(rows):
        for gx in range(cols):
            canvas_day.alpha_composite(tiles[terrain[gy][gx]], (map_x0 + gx * OBLIQUE_TILE_W, map_y0 + gy * OBLIQUE_TILE_H))

    # Standing Objects: (sort_y, layer, gx, gy, sprite_key, anchor_y_frac, night_glow)
    objects: list[tuple[float, int, float, float, str, float, tuple[int, int, float, tuple[int, int, int], float] | None]] = [
        # Row 0: Landscaped park & lighting along north runway verge
        (0.4, 0, 0.4, 0.1, "trees", 0.72, None),
        (0.4, 0, 2.2, 0.1, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (0.4, 0, 4.4, 0.1, "trees", 0.72, None),
        (0.4, 0, 8.2, 0.1, "trees", 0.72, None),
        (0.4, 0, 11.4, 0.1, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (0.4, 0, 14.8, 0.1, "trees", 0.72, None),

        # Row 1: Passenger Airliners on Runway
        (1.45, 1, 4.6, 1.0, "jet_mint_e", 0.66, (0, -18, 95.0, (95, 255, 205), 0.72)),
        (1.45, 1, 11.8, 1.0, "jet_violet_e", 0.66, (0, -18, 95.0, (205, 135, 255), 0.75)),

        # Rows 2..3: Hangar, Regional Jet, Control Tower, Terminal, Parked Airliner & Ground Ops
        (3.42, 0, 1.5, 2.5, "hangar", 0.66, (0, -16, 105.0, (255, 195, 105), 0.72)),
        (2.85, 1, 3.8, 2.6, "jet_lilac_e", 0.72, (0, -10, 58.0, (215, 155, 255), 0.55)),
        (3.35, 1, 4.8, 2.9, "crew", 0.72, (0, -10, 42.0, (95, 255, 205), 0.45)),
        (3.42, 0, 6.5, 2.5, "tower", 0.66, (10, -82, 105.0, (100, 255, 210), 0.85)),
        (3.42, 0, 9.5, 2.5, "terminal", 0.66, (0, -24, 128.0, (125, 255, 215), 0.80)),
        (3.10, 1, 12.2, 2.5, "jet_violet_n", 0.66, (0, -18, 92.0, (205, 135, 255), 0.72)),
        (3.35, 1, 13.7, 3.0, "tug", 0.72, (10, -8, 44.0, (255, 210, 100), 0.50)),
        (2.85, 1, 14.3, 2.2, "jet_mint_w", 0.66, (0, -18, 92.0, (95, 255, 205), 0.72)),
        (3.45, 1, 5.0, 3.2, "amb_e", 0.72, (0, -14, 54.0, (255, 85, 115), 0.65)),

        # Row 4: Forecourt Promenade (Travelers, Taxi, Trees & Gelato Cart)
        (4.35, 0, 0.6, 4.1, "trees", 0.72, None),
        (4.35, 0, 2.5, 4.1, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (4.35, 0, 3.6, 4.1, "trees", 0.72, None),
        (4.35, 1, 6.8, 4.1, "taxi", 0.72, (16, -6, 44.0, (255, 215, 130), 0.55)),
        (4.40, 1, 8.5, 4.1, "travelers", 0.72, None),
        (4.40, 1, 10.5, 4.1, "travelers", 0.72, None),
        (4.35, 0, 12.0, 4.1, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (4.40, 0, 13.6, 4.1, "cart", 0.72, (0, -16, 56.0, (210, 150, 255), 0.65)),
        (4.35, 0, 15.1, 4.1, "trees", 0.72, None),

        # Row 5: Main Arrivals Boulevard Traffic (Buses, Ambulance, Garbage Truck, Diverse Cars)
        (5.25, 1, 1.4, 5.0, "bus_violet_e", 0.72, (20, -8, 62.0, (205, 135, 255), 0.65)),
        (5.25, 1, 3.1, 5.0, "amb_e", 0.72, (0, -14, 54.0, (255, 85, 115), 0.65)),
        (5.25, 1, 5.6, 5.0, "hatch_e", 0.72, (16, -6, 42.0, (125, 255, 215), 0.50)),
        (5.25, 1, 7.6, 5.0, "suv_e", 0.72, (16, -6, 44.0, (255, 215, 135), 0.55)),
        (5.25, 1, 9.6, 5.0, "garb_e", 0.72, (18, -10, 48.0, (110, 255, 195), 0.55)),
        (5.25, 1, 13.4, 5.0, "conv_e", 0.72, (16, -6, 42.0, (220, 165, 255), 0.50)),

        # Rows 6..7: West Municipal Yard + Center Mint/Violet Food & Ice Cream Plaza + East Transit Hub
        (6.45, 0, 0.2, 6.2, "trees", 0.72, None),
        (6.45, 1, 1.4, 6.4, "amb_n", 0.72, (0, -14, 54.0, (110, 175, 255), 0.60)),
        (7.25, 1, 2.7, 6.8, "garb_w", 0.72, (-18, -10, 48.0, (110, 255, 195), 0.55)),
        (7.35, 1, 0.6, 7.2, "crew", 0.72, None),
        (7.25, 1, 4.0, 6.9, "bus_violet_s", 0.72, (0, 16, 60.0, (205, 135, 255), 0.60)),

        # Center Mint & Violet Food Truck & Ice Cream Festival Plaza
        (6.35, 0, 5.2, 6.2, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (6.45, 1, 6.3, 6.3, "icecream_e", 0.72, (0, -16, 68.0, (120, 255, 215), 0.75)),
        (6.45, 1, 8.5, 6.3, "food_truck", 0.72, (0, -16, 68.0, (215, 145, 255), 0.75)),
        (6.35, 0, 9.8, 6.2, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (7.35, 0, 5.5, 7.2, "cart", 0.72, (0, -14, 52.0, (210, 150, 255), 0.60)),
        (7.40, 1, 6.6, 7.2, "crowd", 0.72, None),
        (7.40, 0, 7.6, 7.1, "stall", 0.72, (0, -16, 62.0, (110, 255, 205), 0.72)),
        (7.40, 1, 8.9, 7.2, "crowd", 0.72, None),
        (7.40, 1, 10.0, 7.1, "travelers", 0.72, None),
        (7.25, 1, 11.0, 6.9, "icecream_s", 0.72, (0, 12, 58.0, (120, 255, 215), 0.65)),

        # East Transit Hub
        (6.45, 0, 12.6, 6.3, "bus_stop", 0.72, (0, -14, 56.0, (110, 255, 205), 0.65)),
        (6.45, 1, 14.3, 6.4, "crowd", 0.72, None),
        (7.25, 1, 13.0, 7.2, "bus_mint_e", 0.72, (20, -8, 62.0, (110, 255, 205), 0.65)),
        (7.45, 0, 15.2, 6.9, "trees", 0.72, None),

        # Row 8: South Avenue Traffic
        (8.25, 1, 1.8, 8.0, "conv_e", 0.72, (16, -6, 42.0, (220, 165, 255), 0.50)),
        (8.25, 1, 6.4, 8.0, "amb_e", 0.72, (0, -14, 54.0, (255, 85, 115), 0.65)),
        (8.25, 1, 9.2, 8.0, "suv_e", 0.72, (16, -6, 44.0, (255, 215, 135), 0.55)),
        (8.25, 1, 13.6, 8.0, "taxi", 0.72, (16, -6, 44.0, (255, 215, 130), 0.55)),

        # Row 9: South Park Promenade
        (9.45, 0, 0.6, 9.1, "trees", 0.72, None),
        (9.45, 0, 2.3, 9.1, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (9.25, 1, 4.0, 9.0, "suv_s", 0.72, (0, 14, 44.0, (255, 215, 135), 0.50)),
        (9.45, 0, 5.4, 9.1, "trees", 0.72, None),
        (9.45, 0, 7.2, 9.1, "cart", 0.72, (0, -14, 52.0, (210, 150, 255), 0.60)),
        (9.45, 1, 8.5, 9.1, "crowd", 0.72, None),
        (9.45, 0, 9.8, 9.1, "trees", 0.72, None),
        (9.25, 1, 11.0, 9.0, "hatch_n", 0.72, (0, -14, 42.0, (125, 255, 215), 0.50)),
        (9.45, 0, 12.6, 9.1, "lamp", 0.72, (-8, -36, 54.0, (255, 200, 120), 0.70)),
        (9.45, 0, 14.6, 9.1, "trees", 0.72, None),
    ]

    objects.sort(key=lambda it: (it[0], it[1], it[2]))
    glow_points: list[tuple[int, int, float, tuple[int, int, int], float]] = []
    # Runway mint edge glow pools for Night-Ops
    for rx in range(0, 16, 2):
        ax = map_x0 + int(round(rx * OBLIQUE_TILE_W + OBLIQUE_TILE_W * 0.5))
        ay = map_y0 + int(round(1.0 * OBLIQUE_TILE_H + OBLIQUE_TILE_H * 0.5))
        glow_points.append((ax, ay, 48.0, (90, 255, 195), 0.42))

    for _, _, gx, gy, key, anchor_frac, glow in objects:
        ax, ay = _paste_oblique_anchored(canvas_day, sprites[key], gx, gy, map_x0, map_y0, anchor_frac)
        if glow is not None:
            dx, dy, rad, col_rgb, strength = glow
            glow_points.append((ax + dx, ay + dy, rad, col_rgb, strength))

    draw.rectangle((map_x0 - 1, map_y0 - 1, map_x0 + map_w, map_y0 + map_h), outline=(115, 235, 195, 255), width=2)
    p1 = previews_dir / "preview_01_airport_city_day.png"
    canvas_day.save(p1, "PNG")

    # --- Showcase 2: Night-Ops Illuminated Panorama ---
    canvas_night = _build_night_ops_map(canvas_day, map_x0, map_y0, map_w, map_h, glow_points)
    draw_night = ImageDraw.Draw(canvas_night)
    draw_night.rectangle((0, 0, canvas_night.width, 74), fill=(12, 14, 28, 255))
    draw_night.text(
        (map_x0, 22),
        "MINT & VIOLET CIVILIAN AIRPORT + LIVING CITY KIT - EXTENDED 16x10 PANORAMA (NIGHT-OPS)",
        fill=(145, 255, 220, 255),
    )
    draw_night.text(
        (map_x0, 46),
        "Mint Runway Beacons, Glowing ATC Tower & Terminal, Neon Food/Ice Cream Trucks, Ambulance Lightbars & Streetlamps",
        fill=(210, 175, 255, 255),
    )
    p2 = previews_dir / "preview_02_airport_city_night.png"
    canvas_night.save(p2, "PNG")

    # --- Showcase 3: Full Asset Catalog ---
    catalog_items: list[tuple[str, Image.Image]] = [
        ("TILE: RUNWAY", tiles["tile_runway_h"]),
        ("TILE: THRESHOLD", tiles["tile_runway_threshold_w"]),
        ("TILE: TARMAC APRON", tiles["tile_tarmac_apron"]),
        ("TILE: CROSSWALK +", tiles["tile_road_cross"]),
        ("TILE: T-JUNCTION", tiles["tile_road_t_south"]),
        ("TILE: PLAZA", tiles["tile_plaza"]),
        ("2x2: TERMINAL", sprites["terminal"]),
        ("2x2: ATC TOWER", sprites["tower"]),
        ("2x2: HANGAR", sprites["hangar"]),
        ("2x2: MINT AIRLINER", sprites["jet_mint_e"]),
        ("2x2: VIOLET AIRLINER", sprites["jet_violet_e"]),
        ("1x1: LILAC COMMUTER", sprites["jet_lilac_e"]),
        ("1x1: PUSHBACK TUG", sprites["tug"]),
        ("PEOPLE: TRAVELERS", sprites["travelers"]),
        ("PEOPLE: CITY CROWD", sprites["crowd"]),
        ("PEOPLE: GROUND CREW", sprites["crew"]),
        ("CAR: MINT HATCH", sprites["hatch_e"]),
        ("CAR: VIOLET SUV", sprites["suv_e"]),
        ("CAR: LILAC CONV.", sprites["conv_e"]),
        ("CAR: MINT TAXI", sprites["taxi"]),
        ("AMBULANCE (EAST)", sprites["amb_e"]),
        ("AMBULANCE (NORTH)", sprites["amb_n"]),
        ("ECO GARBAGE TRUCK", sprites["garb_e"]),
        ("VIOLET CITY BUS", sprites["bus_violet_e"]),
        ("MINT AIRPORT BUS", sprites["bus_mint_e"]),
        ("ICE CREAM VAN (E)", sprites["icecream_e"]),
        ("ICE CREAM VAN (S)", sprites["icecream_s"]),
        ("VIOLET FOOD TRUCK", sprites["food_truck"]),
        ("PROP: GELATO CART", sprites["cart"]),
        ("PROP: FOOD STALL", sprites["stall"]),
        ("PROP: BUS SHELTER", sprites["bus_stop"]),
        ("PROP: BLOSSOM TREES", sprites["trees"]),
        ("PROP: PASTEL LAMP", sprites["lamp"]),
        ("TERMINAL NORMAL", _sp("bldg_airport_terminal_normal")),
        ("TERMINAL EMISSIVE", _sp("bldg_airport_terminal_emissive")),
        ("ICECREAM EMISSIVE", _sp("veh_icecream_van_e_emissive")),
        ("TERMINAL AMBER", Image.open(variants_term["amber"]).convert("RGBA")),
        ("VAN STANDBY", Image.open(variants_van["standby"]).convert("RGBA")),
        ("VAN WORN", Image.open(variants_van["worn"]).convert("RGBA")),
    ]

    cat_cols = 6
    cat_rows = (len(catalog_items) + cat_cols - 1) // cat_cols
    cw, ch = 230, 236
    pad = 24
    cat_w = pad * 2 + cat_cols * cw + (cat_cols - 1) * 14
    cat_h = 74 + cat_rows * ch + (cat_rows - 1) * 14 + pad
    cat_sheet = Image.new("RGBA", (cat_w, cat_h), (16, 20, 34, 255))
    cat_draw = ImageDraw.Draw(cat_sheet)
    cat_draw.text(
        (pad, 20),
        f"MINT & VIOLET CIVILIAN AIRPORT + CITY KIT - CATALOG ({len(catalog_items)} VIEWS + 33 PORTABLE .GLB MODELS)",
        fill=(182, 248, 224, 255),
    )
    for idx, (label, im) in enumerate(catalog_items):
        c = idx % cat_cols
        r = idx // cat_cols
        x = pad + c * (cw + 14)
        y = 64 + r * (ch + 14)
        cat_draw.rounded_rectangle(
            (x, y, x + cw, y + ch),
            radius=8,
            fill=(24, 28, 48, 255),
            outline=(118, 92, 188, 255),
        )
        scale = min((cw - 24) / im.width, (ch - 42) / im.height)
        nw = max(1, int(round(im.width * scale)))
        nh = max(1, int(round(im.height * scale)))
        resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
        cat_sheet.alpha_composite(resized, (x + (cw - nw) // 2, y + (ch - 32 - nh) // 2))
        cat_draw.text((x + 14, y + ch - 24), label, fill=(224, 236, 255, 255))

    p3 = previews_dir / "preview_03_airport_city_catalog.png"
    cat_sheet.save(p3, "PNG")

    glb_files = sorted(p.name for p in (out_dir / "glb").glob("*.glb"))
    tile_files = sorted(p.name for p in (out_dir / "tiles").glob("*.png"))
    sprite_files = sorted(p.name for p in sprites_dir.glob("*.png"))

    manifest = {
        "kit_name": "Pastel Mint & Violet Civilian Airport + Living City Kit",
        "projection": {
            "type": "3_4_oblique_rectangular",
            "elevation_deg": 48.5904,
            "tile_px": [OBLIQUE_TILE_W, OBLIQUE_TILE_H],
            "px_per_world_unit": 128,
            "anchor_y_frac_1x1": OBLIQUE_ANCHOR_Y_FRAC,
            "anchor_y_frac_2x2": 0.66,
            "compatible_with": "exports/red_alert_city_kit",
        },
        "tiles_128x96": [f"tiles/{n}" for n in tile_files],
        "sprites_rgba": [f"sprites/{n}" for n in sprite_files],
        "models_3d_glb": [f"glb/{n}" for n in glb_files],
        "blend_source": "blend/civilian_airport_city_kit.blend",
        "previews": [
            f"previews/{p1.name}",
            f"previews/{p2.name}",
            f"previews/{p3.name}",
        ],
    }
    (out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    readme_text = (
        "# Pastel Mint & Violet Civilian Airport + Living City Kit (Portable Cross-Engine Pack)\n\n"
        "Generated offline with local Blender 5.3 + Python 3.13.\n"
        "100% projection-compatible with `red_alert_city_kit` (`128x96` tiles, `128 px/unit`).\n\n"
        "## Included Categories\n"
        "- Civilian Airport: Terminal with jetway, ATC Control Tower, Hangar, Runway, Thresholds, Apron, Pushback Tug\n"
        "- Passenger Airliners: Mint Green Airliner, Royal Violet Airliner, Lilac Commuter Jet\n"
        "- Stylized People: Travelers with luggage, Street Crowd, Airport Ground Crew\n"
        "- Diverse Cars: Mint Hatchback, Royal Violet SUV, Pastel Lilac Convertible, Mint Taxi\n"
        "- Emergency & Municipal: Ambulance, Eco Mint/Lavender Garbage Truck\n"
        "- Transit: Violet/Plum City Bus, Mint Airport Express Bus, Bus Stop Shelter\n"
        "- Food & Ice Cream: Mint/Lilac Ice Cream Van (with swirled roof cone!), Violet Food Truck, Gelato Cart, Food Kiosk\n"
    )
    (out_dir / "README.md").write_text(readme_text, encoding="utf-8")
    return p1, p2, p3


# ---------------------------------------------------------------------------
# Train & Kids Amusement Park Kit Previews (Legacy Isometric Demo)
# ---------------------------------------------------------------------------

def _paste_iso_anchored(
    canvas: Image.Image,
    sprite: Image.Image,
    gx: float,
    gy: float,
    origin_x: int,
    origin_y: int,
) -> None:
    ax = origin_x + int(round((gx - gy) * ISO_TILE_HALF_W))
    ay = origin_y + int(round((gx + gy) * ISO_TILE_HALF_H))
    tx = int(round(ax - SPRITE_SIZE * 0.5))
    ty = int(round(ay - SPRITE_SIZE * ISO_ANCHOR_Y_FRAC))
    canvas.alpha_composite(sprite, (tx, ty))


def _load_sprite(out_dir: Path, name: str) -> Image.Image:
    return Image.open(out_dir / f"{name}.png").convert("RGBA")


def build_train_and_park_preview(out_dir: Path) -> Path:
    """Create contact sheet of individual modules + live Y-sorted assembled diorama."""
    sheet = Image.new("RGBA", (1560, 960), (9, 17, 31, 255))
    draw = ImageDraw.Draw(sheet)

    for x in range(0, 1560, 40):
        draw.line((x, 0, x, 960), fill=(17, 32, 54, 255), width=1)
    for y in range(0, 960, 40):
        draw.line((0, y, 1560, y), fill=(17, 32, 54, 255), width=1)

    draw.text(
        (26, 18),
        "BLENDER 5.3 + PYTHON BRIDGE: MODULAR DEUS TRAIN & KIDS AMUSEMENT PARK",
        fill=(168, 226, 255, 255),
    )

    cards = [
        ("1. TRACK STRAIGHT", "deus_bl_track_1x"),
        ("2. TRACK CURVE 90", "deus_bl_track_curve"),
        ("3. LOCOMOTIVE", "deus_bl_locomotive_dir0"),
        ("4. PASSENGER CAR", "deus_bl_passenger_car_dir0"),
        ("5. CARGO CAR", "deus_bl_cargo_car_dir0"),
        ("6. PLAZA PAD", "deus_bl_park_pad"),
        ("7. FERRIS WHEEL", "deus_bl_ferris_wheel"),
        ("8. CAROUSEL", "deus_bl_carousel"),
        ("9. SLIDE TOWER", "deus_bl_slide_tower"),
    ]
    for idx, (label, name) in enumerate(cards):
        col = idx % 3
        row = idx // 3
        bx = 24 + col * 242
        by = 54 + row * 282
        draw.rounded_rectangle(
            (bx, by, bx + 228, by + 266),
            radius=10,
            fill=(13, 25, 44, 255),
            outline=(45, 98, 154, 255),
        )
        img = _load_sprite(out_dir, name).resize((212, 212), Image.Resampling.LANCZOS)
        sheet.alpha_composite(img, (bx + 8, by + 10))
        draw.text((bx + 14, by + 240), label, fill=(215, 238, 255, 255))

    draw.rounded_rectangle(
        (768, 54, 1536, 932),
        radius=12,
        fill=(10, 21, 38, 255),
        outline=(50, 182, 240, 255),
        width=2,
    )
    draw.text(
        (792, 72),
        "LIVE Y-SORTED ASSEMBLY FROM SEPARATE BLENDER PNG MODULES",
        fill=(120, 232, 255, 255),
    )

    ox, oy = 1140, 310
    for gx in range(-1, 5):
        for gy in range(-1, 5):
            cx = ox + int((gx - gy) * ISO_TILE_HALF_W)
            cy = oy + int((gx + gy) * ISO_TILE_HALF_H)
            pts = [
                (cx, cy - int(ISO_TILE_HALF_H)),
                (cx + int(ISO_TILE_HALF_W), cy),
                (cx, cy + int(ISO_TILE_HALF_H)),
                (cx - int(ISO_TILE_HALF_W), cy),
            ]
            draw.polygon(pts, outline=(25, 56, 90, 255))

    sprites = {
        "track_x": _load_sprite(out_dir, "deus_bl_track_1x"),
        "track_y": _load_sprite(out_dir, "deus_bl_track_1x_dir1"),
        "track_curve": _load_sprite(out_dir, "deus_bl_track_curve"),
        "loco": _load_sprite(out_dir, "deus_bl_locomotive_dir0"),
        "pass": _load_sprite(out_dir, "deus_bl_passenger_car_dir0"),
        "cargo": _load_sprite(out_dir, "deus_bl_cargo_car_dir0"),
        "pad": _load_sprite(out_dir, "deus_bl_park_pad"),
        "ferris": _load_sprite(out_dir, "deus_bl_ferris_wheel"),
        "carousel": _load_sprite(out_dir, "deus_bl_carousel"),
        "slide": _load_sprite(out_dir, "deus_bl_slide_tower"),
        "fence_x": _load_sprite(out_dir, "deus_bl_park_fence_1x"),
        "fence_y": _load_sprite(out_dir, "deus_bl_park_fence_1x_dir1"),
    }

    ground_items: list[tuple[float, float, str]] = [
        (0.0, 0.0, "pad"),
        (1.0, 0.0, "pad"),
        (0.0, 1.0, "pad"),
        (1.0, 1.0, "pad"),
        (-1.0, 2.0, "track_x"),
        (0.0, 2.0, "track_x"),
        (1.0, 2.0, "track_x"),
        (2.0, 2.0, "track_x"),
        (3.0, 2.0, "track_curve"),
        (3.0, 3.0, "track_y"),
    ]
    ground_items.sort(key=lambda it: (it[0] + it[1], it[0]))
    for gx, gy, key in ground_items:
        _paste_iso_anchored(sheet, sprites[key], gx, gy, ox, oy)

    object_items: list[tuple[float, float, str]] = [
        (0.0, -0.46, "fence_x"),
        (1.0, -0.46, "fence_x"),
        (-0.46, 0.0, "fence_y"),
        (-0.46, 1.0, "fence_y"),
        (0.0, 0.0, "ferris"),
        (1.0, 0.0, "carousel"),
        (0.0, 1.0, "slide"),
        (0.0, 1.46, "fence_x"),
        (1.0, 1.46, "fence_x"),
        (0.0, 2.0, "cargo"),
        (1.0, 2.0, "pass"),
        (2.0, 2.0, "loco"),
    ]
    object_items.sort(key=lambda it: (it[0] + it[1], it[0]))
    for gx, gy, key in object_items:
        _paste_iso_anchored(sheet, sprites[key], gx, gy, ox, oy)

    out_path = out_dir / "preview_01_train_and_park_kit.png"
    sheet.save(out_path, "PNG")
    return out_path


def build_extensibility_preview(out_dir: Path) -> Path:
    """Create contact sheet for 4 directions, horizontal 2.5D, maps, and state shifts."""
    sheet = Image.new("RGBA", (1240, 880), (9, 17, 31, 255))
    draw = ImageDraw.Draw(sheet)

    draw.text(
        (26, 18),
        "BLENDER 5.3 EXTENSIBILITY: 4 TRUE-LIT DIRECTIONS + HORIZONTAL 2.5D + MAPS",
        fill=(168, 226, 255, 255),
    )

    rows = [
        [
            ("LOCOMOTIVE DIR 0 (0 deg)", "deus_bl_locomotive_dir0"),
            ("LOCOMOTIVE DIR 1 (90 deg)", "deus_bl_locomotive_dir1"),
            ("LOCOMOTIVE DIR 2 (180 deg)", "deus_bl_locomotive_dir2"),
            ("LOCOMOTIVE DIR 3 (270 deg)", "deus_bl_locomotive_dir3"),
        ],
        [
            ("HORIZ 2.5D LOCOMOTIVE", "deus_bl_horiz_locomotive"),
            ("HORIZ 2.5D PASSENGER", "deus_bl_horiz_passenger"),
            ("HORIZ 2.5D FERRIS WHEEL", "deus_bl_horiz_ferris"),
            ("HORIZ 2.5D CAROUSEL", "deus_bl_horiz_carousel"),
        ],
        [
            ("CYCLES NORMAL PASS", "deus_bl_loco_normal"),
            ("CYCLES EMISSIVE MASK", "deus_bl_loco_emissive"),
            ("FESTIVAL AMBER LIGHT", "deus_bl_loco_amber"),
            ("MAINTENANCE / SCUFFED", "deus_bl_loco_worn"),
        ],
    ]

    for r_idx, row in enumerate(rows):
        for c_idx, (label, name) in enumerate(row):
            x = 26 + c_idx * 298
            y = 54 + r_idx * 272
            draw.rounded_rectangle(
                (x, y, x + 280, y + 254),
                radius=9,
                fill=(13, 25, 44, 255),
                outline=(45, 98, 154, 255),
            )
            img = _load_sprite(out_dir, name).resize((230, 230), Image.Resampling.LANCZOS)
            sheet.alpha_composite(img, (x + 25, y + 2))
            draw.text((x + 34, y + 230), label, fill=(215, 238, 255, 255))

    out_path = out_dir / "preview_02_blender_extensibility.png"
    sheet.save(out_path, "PNG")
    return out_path


# ---------------------------------------------------------------------------
# Subcommand Handlers
# ---------------------------------------------------------------------------

def cmd_check() -> int:
    blender_exe = find_blender_executable()
    proc = subprocess.run(
        [str(blender_exe), "--version"],
        capture_output=True,
        text=True,
        timeout=20,
        check=False,
    )
    ver_line = (proc.stdout or "").splitlines()[0] if proc.stdout else "unknown"
    print(f"Blender OK: {blender_exe} ({ver_line.strip()})")
    return 0


def cmd_inspect(blend_path: Path) -> int:
    if not blend_path.is_file():
        raise FileNotFoundError(f".blend file not found: {blend_path}")
    res = run_blender_job(
        RENDER_BLEND_SCRIPT,
        {"mode": "inspect", "blend_file": str(blend_path.resolve())},
        timeout_sec=120,
    )
    print(json.dumps(res, indent=2))
    return 0


def cmd_render(args: argparse.Namespace) -> int:
    t0 = time.perf_counter()
    blend_path = Path(args.blend).resolve()
    if not blend_path.is_file():
        raise FileNotFoundError(f".blend file not found: {blend_path}")

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    if not args.no_gdignore:
        ensure_gdignore(out_dir)

    dirs = [int(d.strip()) for d in args.dirs.split(",") if d.strip()]
    prefix = args.prefix or args.collection or blend_path.stem
    payload = {
        "mode": "render",
        "blend_file": str(blend_path),
        "out_dir": str(out_dir),
        "collection": args.collection or "",
        "prefix": prefix,
        "proj": args.proj,
        "dirs": dirs,
        "horiz": bool(args.horiz),
        "maps": bool(args.maps),
        "shadow": not bool(args.no_shadow),
        "keep_lights": bool(args.keep_lights),
        "samples": max(4, int(args.samples)),
        "size": max(64, int(args.size)),
        "force": bool(args.force),
    }
    if float(args.ortho_scale) >= 0.0:
        payload["ortho_scale"] = float(args.ortho_scale)
    res = run_blender_job(RENDER_BLEND_SCRIPT, payload, timeout_sec=900)
    rendered_paths = [Path(p) for p in res.get("files", [])]

    variant_paths: dict[str, Path] = {}
    if args.variants and dirs:
        dir_tag = "oblique" if args.proj == "oblique" else "iso"
        first_lit = out_dir / f"{prefix}_{dir_tag}_dir{dirs[0]}.png"
        em_file = out_dir / f"{prefix}_emissive.png"
        if first_lit.is_file():
            variant_paths = generate_fast_state_variants(
                first_lit,
                em_file if em_file.is_file() else None,
                out_dir,
                prefix,
                force=bool(args.force),
            )

    preview_path = build_generic_preview(out_dir, prefix, rendered_paths, variant_paths)
    elapsed = round(time.perf_counter() - t0, 2)
    print(json.dumps({
        "ok": True,
        "elapsed_sec": elapsed,
        "blender_elapsed_sec": res.get("elapsed_sec"),
        "rendered_files": [str(p) for p in rendered_paths],
        "post_variants": {k: str(v) for k, v in variant_paths.items()},
        "preview": str(preview_path),
    }, indent=2))
    return 0


def cmd_kit(args: argparse.Namespace) -> int:
    t0 = time.perf_counter()
    if args.name == "civilian-airport":
        default_dir = AIRPORT_CITY_OUT_DIR
    elif args.name == "red-alert-city":
        default_dir = RED_ALERT_CITY_OUT_DIR
    elif args.name == "extended-rts":
        default_dir = EXTENDED_RTS_OUT_DIR
    else:
        default_dir = PROTO_OUT_DIR
    out_dir = Path(args.out_dir).resolve() if args.out_dir else default_dir.resolve()
    ensure_gdignore(out_dir)

    if args.name == "train-park":
        payload = {
            "out_dir": str(out_dir),
            "samples": max(4, int(args.samples)),
            "sprite_size": SPRITE_SIZE,
            "force": bool(args.force),
        }
        res = run_blender_job(KIT_SCRIPT, payload)
        print("Blender kit finished:", json.dumps(res, indent=2))
        p1 = build_train_and_park_preview(out_dir)
        p2 = build_extensibility_preview(out_dir)
        previews = [p1, p2]
    elif args.name == "extended-rts":
        payload = {
            "out_dir": str(out_dir),
            "samples": max(4, int(args.samples)),
            "force": bool(args.force),
        }
        res = run_blender_job(EXTENDED_RTS_SCRIPT, payload)
        print("Blender extended-rts kit finished:", json.dumps(res, indent=2))
        p1, p2 = build_extended_rts_previews(out_dir, force=bool(args.force))
        previews = [p1, p2]
    elif args.name == "red-alert-city":
        payload = {
            "out_dir": str(out_dir),
            "samples": max(4, int(args.samples)),
            "force": bool(args.force),
        }
        res = run_blender_job(RED_ALERT_CITY_SCRIPT, payload, timeout_sec=1800)
        print("Blender red-alert-city kit finished:", json.dumps(res, indent=2))
        p1, p2, p3 = build_red_alert_city_pack(out_dir, force=bool(args.force))
        previews = [p1, p2, p3]
    elif args.name == "civilian-airport":
        payload = {
            "out_dir": str(out_dir),
            "samples": max(4, int(args.samples)),
            "force": bool(args.force),
        }
        res = run_blender_job(AIRPORT_CITY_SCRIPT, payload, timeout_sec=1800)
        print("Blender civilian-airport kit finished:", json.dumps(res, indent=2))
        p1, p2, p3 = build_civilian_airport_pack(out_dir, force=bool(args.force))
        previews = [p1, p2, p3]
    else:
        raise ValueError(f"Unsupported kit '{args.name}'. Available: civilian-airport, red-alert-city, extended-rts, train-park")

    elapsed = time.perf_counter() - t0
    print(f"All previews built in {elapsed:.2f}s:")
    for pv in previews:
        print(f"  - {pv}")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="General Python <-> Blender 5.3 asset bridge.")
    parser.add_argument("--check", action="store_true", help="Shortcut for `check` subcommand.")
    sub = parser.add_subparsers(dest="command")

    sub.add_parser("check", help="Verify Blender executable and version.")

    p_insp = sub.add_parser("inspect", help="Inspect collections and bounds inside a .blend file.")
    p_insp.add_argument("--blend", required=True, help="Path to .blend file.")

    p_rend = sub.add_parser("render", help="Render any .blend or collection to modular sprites.")
    p_rend.add_argument("--blend", required=True, help="Path to .blend file.")
    p_rend.add_argument("--collection", default="", help="Collection name inside .blend (optional).")
    p_rend.add_argument("--prefix", default="", help="Output filename prefix.")
    p_rend.add_argument("--out-dir", required=True, help="Output directory for PNGs.")
    p_rend.add_argument("--proj", choices=["oblique", "iso"], default="oblique", help="Camera projection (oblique = Dune2000/RA 3/4 rectangular).")
    p_rend.add_argument("--dirs", default="0,90,180,270", help="Comma-separated Z rotations in deg.")
    p_rend.add_argument("--horiz", action="store_true", help="Also render horizontal 2.5D view.")
    p_rend.add_argument("--maps", action="store_true", help="Also render Normal & Emissive masks.")
    p_rend.add_argument("--variants", action="store_true", help="Generate fast amber/standby/worn variants.")
    p_rend.add_argument("--samples", type=int, default=14, help="Cycles CPU samples.")
    p_rend.add_argument("--size", type=int, default=SPRITE_SIZE, help="Square sprite size in px.")
    p_rend.add_argument("--ortho-scale", type=float, default=-1.0, help="Camera ortho scale (<0=proj default, 0=auto-fit).")
    p_rend.add_argument("--no-shadow", action="store_true", help="Disable ground shadow catcher.")
    p_rend.add_argument("--keep-lights", action="store_true", help="Keep lights stored in the .blend file.")
    p_rend.add_argument("--no-gdignore", action="store_true", help="Do not write .gdignore in out-dir.")
    p_rend.add_argument("--force", action="store_true", help="Overwrite existing output PNGs.")

    p_kit = sub.add_parser("kit", help="Run built-in procedural Blender kit.")
    p_kit.add_argument("--name", default="extended-rts", help="Kit name (civilian-airport, red-alert-city, extended-rts, train-park).")
    p_kit.add_argument("--out-dir", default="", help="Output directory (defaults per kit).")
    p_kit.add_argument("--samples", type=int, default=14, help="Cycles samples per sprite.")
    p_kit.add_argument("--force", action="store_true", help="Overwrite existing PNGs.")

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()

    if args.check or args.command == "check":
        return cmd_check()
    if args.command == "inspect":
        return cmd_inspect(Path(args.blend))
    if args.command == "render":
        return cmd_render(args)
    if args.command == "kit":
        return cmd_kit(args)

    parser.print_help()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
