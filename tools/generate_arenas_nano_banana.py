"""Generate 4 faction-harmonized isometric RTS arenas and 4 matching parallax backgrounds
using Gemini Nano Banana 2.1 (`gemini-nano-banana-2.1`) via the Interactions API.

Usage examples:
  python tools/generate_arenas_nano_banana.py --list
  python tools/generate_arenas_nano_banana.py --print-prompts
  python tools/generate_arenas_nano_banana.py --dry-run --use-refs
  python tools/generate_arenas_nano_banana.py --use-refs --size 2K
  python tools/generate_arenas_nano_banana.py --faction gaia --kind arena --use-refs
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "assets" / "originals" / "arenas"
ARENA_OUT_DIR = ROOT / "assets" / "environment" / "terrain"
BG_OUT_DIR = ROOT / "assets" / "backgrounds_ready"

API_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
DEFAULT_MODEL = "gemini-nano-banana-2.1"

ARENA_COMPOSITION_RULE = (
    "Strictly top-down 2:1 true isometric tactical RTS battlefield terrain plate (30-degree dimetric projection, "
    "no horizon line, no sky, edge-to-edge ground surface). Clean low-clutter flat buildable pads and wide "
    "navigable lanes with dark matte value range so bright faction buildings and units pop with razor contrast. "
    "NO buildings, NO units, NO soldiers, NO vehicles, NO characters, NO UI, NO text, NO borders."
)

BG_COMPOSITION_RULE = (
    "Widescreen 16:9 atmospheric sci-fi parallax skybox/horizon backdrop for an isometric RTS battlefield. "
    "Rich atmospheric perspective, soft cinematic depth-of-field in foreground/midground, balanced mid-dark "
    "exposure so foreground isometric battlefields and neon HUD remain crystal clear. "
    "NO UI, NO text, NO logos, NO characters in foreground."
)

ASSETS: dict[str, dict] = {
    # 1) DEUS — SYSTEM REBOOT
    "arena_deus_reboot_citadel": {
        "faction": "deus",
        "kind": "arena",
        "stage_ar": "المرحلة 1 — SYSTEM REBOOT",
        "palette": ["#0A1324", "#14243D", "#00D4FF", "#38BDF8", "#F59E0B"],
        "refs": [ROOT / "assets" / "processed" / "deus" / "buildings" / "deus_command_center.png"],
        "prompt": (
            "Create a 2D sci-fi isometric RTS battlefield arena plate for the DEUS faction (System Reboot sector). "
            "Deep matte navy-slate brushed steel floor panels (#0A1324 to #14243D) with subtle recessed alloy seams, "
            "crisp glowing electric-cyan energy conduit highways (#00D4FF, #38BDF8), a wide flat central command pad "
            "outlined in clean white-blue geometric trim, small recessed amber alloy crystal mineral nodes (#F59E0B) "
            "at sector flanks, and low beveled dark-steel tactical pillars. Keep the floor intentionally dark and calm "
            "so white-and-blue DEUS structures stand out sharply. " + ARENA_COMPOSITION_RULE
        ),
    },
    "bg_deus_reboot_citadel": {
        "faction": "deus",
        "kind": "background",
        "stage_ar": "المرحلة 1 — SYSTEM REBOOT",
        "title_ar": "قلعة إعادة تشغيل DEUS",
        "title_en": "DEUS Reboot Citadel",
        "chapter": "chapter_1_cyber_city",
        "accent_color": "#00D4FF",
        "sky_tint": "#071020",
        "refs": [ROOT / "assets" / "processed" / "deus" / "buildings" / "deus_command_center.png"],
        "prompt": (
            "Create a breathtaking sci-fi cyber-metropolis horizon vista matching the DEUS faction aesthetic "
            "(white ceramic armor, dark titanium steel, glowing #00D4FF cyan energy). Towering distant orbital "
            "citadel spires emerging from cool twilight indigo mist, gentle vertical cyan data-uplink light beams "
            "piercing clean futuristic clouds, distant skybridges, soft atmospheric bokeh. " + BG_COMPOSITION_RULE
        ),
    },
    # 2) ORACLE — LOST SIGNAL
    "arena_oracle_signal_sanctum": {
        "faction": "oracle",
        "kind": "arena",
        "stage_ar": "المرحلة 2 — LOST SIGNAL",
        "palette": ["#0E0C20", "#1D1A3B", "#B388FF", "#8B5CF6", "#38BDF8"],
        "refs": [ROOT / "assets" / "processed" / "oracle" / "buildings" / "oracle_hq.png"],
        "prompt": (
            "Create a 2D sci-fi isometric RTS battlefield arena plate for the ORACLE faction (Lost Signal sanctum). "
            "Obsidian-indigo matte glass and dark slate stone floor (#0E0C20 to #1D1A3B) arranged in subtle "
            "hexagonal telemetry tiles, intersecting violet fiber-optic signal lines (#B388FF, #8B5CF6) linking "
            "circular cyan relay pads (#38BDF8), shallow dark reflective data channels, and smooth crystal-rimmed "
            "chokepoints. Maintain deep low-glare obsidian ground so violet ORACLE and blue DEUS units read cleanly. "
            + ARENA_COMPOSITION_RULE
        ),
    },
    "bg_oracle_signal_sanctum": {
        "faction": "oracle",
        "kind": "background",
        "stage_ar": "المرحلة 2 — LOST SIGNAL",
        "title_ar": "محراب إشارة ORACLE",
        "title_en": "ORACLE Signal Sanctum",
        "chapter": "chapter_4_deus_ex_core",
        "accent_color": "#B388FF",
        "sky_tint": "#090818",
        "refs": [ROOT / "assets" / "processed" / "oracle" / "buildings" / "oracle_hq.png"],
        "prompt": (
            "Create a mysterious deep-night quantum observatory horizon vista matching the ORACLE faction aesthetic "
            "(obsidian glass, amethyst-violet #B388FF glow, celestial cyan #38BDF8). Translucent rotating holographic "
            "astrolabe rings floating high in a starry indigo sky above distant dark crystalline monoliths and "
            "soft aurora-violet fog, generous calm negative space. " + BG_COMPOSITION_RULE
        ),
    },
    # 3) ARES — ECONOMY & DIPLOMACY (IRON FRONT)
    "arena_ares_iron_front": {
        "faction": "ares",
        "kind": "arena",
        "stage_ar": "المرحلة 3 — الاقتصاد والعلاقات الخارجية",
        "palette": ["#1A1412", "#2D211C", "#FB923C", "#EF4444", "#F59E0B"],
        "refs": [ROOT / "assets" / "processed" / "ares" / "buildings" / "ares_hq.png"],
        "prompt": (
            "Create a 2D sci-fi isometric RTS battlefield arena plate for the ARES faction (Iron Front mining plateau). "
            "Heavy matte charcoal-basalt and gunmetal deck plating (#1A1412 to #2D211C), riveted dark-iron convoy "
            "roads, recessed thermal power trenches glowing softly in amber-orange (#FB923C, #EA580C), rich clusters "
            "of raw golden-amber rare-earth ore crystals (#F59E0B) along mining ridges, and flat fortified terrace "
            "pads. Keep surfaces muted charcoal so crimson-black ARES and cyan-white DEUS armies pop vividly. "
            + ARENA_COMPOSITION_RULE
        ),
    },
    "bg_ares_iron_front": {
        "faction": "ares",
        "kind": "background",
        "stage_ar": "المرحلة 3 — الاقتصاد والعلاقات الخارجية",
        "title_ar": "الجبهة الحديدية لـ ARES",
        "title_en": "ARES Iron Front",
        "chapter": "chapter_2_skybridges_outposts",
        "accent_color": "#FB923C",
        "sky_tint": "#170D0B",
        "refs": [ROOT / "assets" / "processed" / "ares" / "buildings" / "ares_hq.png"],
        "prompt": (
            "Create a dramatic volcanic-industrial twilight skyline matching the ARES faction aesthetic "
            "(armored dark steel, crimson accents #EF4444, molten amber #FB923C). Distant colossal orbital foundries "
            "and fortified iron bastions silhouetted against moody crimson-amber sunset clouds, subtle distant "
            "heat-haze and sparse drifting ember sparks, clean uncluttered center for readability. "
            + BG_COMPOSITION_RULE
        ),
    },
    # 4) GAIA & PROMETHEUS — THE GREEN DOMAIN
    "arena_gaia_bio_domain": {
        "faction": "gaia",
        "kind": "arena",
        "stage_ar": "المرحلة 4 — التوازن الحيوي (GAIA)",
        "palette": ["#0B1F1B", "#15362C", "#00FFA3", "#5C4938", "#FFD740"],
        "refs": [
            ROOT / "assets" / "processed" / "gaia" / "buildings" / "gaia_hq.png",
            ROOT / "assets" / "processed" / "prometheus" / "buildings" / "prometheus_hq.png",
        ],
        "prompt": (
            "Create a 2D sci-fi isometric RTS battlefield arena plate for GAIA & PROMETHEUS (The Green Domain). "
            "Rich deep emerald-slate and dark mossy stone terraces (#0B1F1B to #15362C), flowing bioluminescent "
            "emerald-mint energy-water canals (#00FFA3, #10B981) crossed by clean dark-bronze geometric bridges "
            "(#5C4938), flat buildable sanctuary plazas trimmed in warm bronze, and glowing golden PROMETHEUS "
            "resonance crystal nodes (#FFD740). Keep the ground rich dark emerald so GAIA's sandy-cream, bronze, "
            "and gold structures shine clearly. " + ARENA_COMPOSITION_RULE
        ),
    },
    "bg_gaia_bio_domain": {
        "faction": "gaia",
        "kind": "background",
        "stage_ar": "المرحلة 4 — التوازن الحيوي (GAIA)",
        "title_ar": "النطاق الحيوي لـ GAIA و PROMETHEUS",
        "title_en": "GAIA & PROMETHEUS Bio-Domain",
        "chapter": "chapter_3_ancient_temples",
        "accent_color": "#00FFA3",
        "sky_tint": "#071814",
        "refs": [ROOT / "assets" / "processed" / "gaia" / "buildings" / "gaia_hq.png"],
        "prompt": (
            "Create a serene eco-futuristic valley horizon vista matching the GAIA & PROMETHEUS faction aesthetics "
            "(sandy-cream lotus architecture, dark bronze, emerald bio-glow #00FFA3, golden solar rings #FFD740). "
            "Distant translucent glass bio-domes perched on misty emerald cliff waterfalls, floating golden-trimmed "
            "solar halos in a soft mint-and-amber dawn sky, calm atmospheric depth. " + BG_COMPOSITION_RULE
        ),
    },
}


def encode_image_part(path: Path) -> dict:
    ext = path.suffix.lower()
    mime = "image/jpeg" if ext in (".jpg", ".jpeg") else "image/png"
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return {"type": "image", "mime_type": mime, "data": b64}


def extract_image_b64_from_dict(resp_json: dict) -> str:
    for step in resp_json.get("steps", []):
        if step.get("type") == "model_output":
            for part in step.get("content", []):
                if part.get("type") == "image" and part.get("data"):
                    return str(part["data"])
    for out in resp_json.get("outputs", []):
        if out.get("type") == "image" and out.get("data"):
            return str(out["data"])
    return ""


def call_nano_banana_sdk(
    api_key: str,
    model: str,
    input_parts: list[dict] | str,
    aspect_ratio: str,
    image_size: str,
) -> bytes:
    """Primary path using current `google-genai` SDK (>= 3.5.0)."""
    from google import genai  # type: ignore

    client = genai.Client(api_key=api_key)
    interaction = client.interactions.create(
        model=model,
        input=input_parts,
        response_format={
            "type": "image",
            "aspect_ratio": aspect_ratio,
            "image_size": image_size,
        },
    )
    out_img = getattr(interaction, "output_image", None)
    if out_img is not None and getattr(out_img, "data", None):
        return base64.b64decode(out_img.data)
    raise RuntimeError("No output_image returned by google-genai SDK interaction.")


def call_nano_banana_rest(
    api_key: str,
    model: str,
    input_parts: list[dict] | str,
    aspect_ratio: str,
    image_size: str,
) -> bytes:
    """Zero-dependency REST fallback when `google-genai` package is not installed."""
    payload = {
        "model": model,
        "input": input_parts,
        "response_format": {
            "type": "image",
            "aspect_ratio": aspect_ratio,
            "image_size": image_size,
        },
    }
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        API_URL,
        data=body,
        method="POST",
        headers={
            "x-goog-api-key": api_key,
            "Content-Type": "application/json",
            "Api-Revision": "2026-05-20",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            raw = resp.read().decode("utf-8")
    except urllib.error.HTTPError as exc:
        err_body = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {exc.code}: {err_body}") from exc

    parsed = json.loads(raw)
    img_b64 = extract_image_b64_from_dict(parsed)
    if not img_b64:
        raise RuntimeError(f"No image returned by REST API: {raw[:500]}")
    return base64.b64decode(img_b64)


def target_paths_for(asset_id: str, spec: dict) -> tuple[Path, Path]:
    orig_path = ORIG_DIR / f"{asset_id}_orig.png"
    ready_dir = ARENA_OUT_DIR if spec["kind"] == "arena" else BG_OUT_DIR
    ready_path = ready_dir / f"{asset_id}.png"
    return orig_path, ready_path


def filter_assets(only: list[str] | None, faction: str | None, kind: str | None) -> list[str]:
    selected: list[str] = []
    for aid, spec in ASSETS.items():
        if only and aid not in only:
            continue
        if faction and spec["faction"] != faction:
            continue
        if kind and spec["kind"] != kind:
            continue
        selected.append(aid)
    return selected


def generate_asset(
    asset_id: str,
    api_key: str,
    model: str,
    aspect_ratio: str,
    image_size: str,
    use_refs: bool,
    overwrite: bool,
    dry_run: bool,
) -> bool:
    spec = ASSETS[asset_id]
    orig_path, ready_path = target_paths_for(asset_id, spec)

    if ready_path.exists() and not overwrite:
        print(f"SKIP (exists): {ready_path.relative_to(ROOT)}")
        return True

    refs: list[Path] = list(spec.get("refs", []))
    if use_refs:
        for rp in refs:
            if not rp.exists():
                raise FileNotFoundError(f"Missing reference image for {asset_id}: {rp}")

    if dry_run:
        ref_labels = [str(p.relative_to(ROOT)) for p in refs] if use_refs else ["none"]
        print(
            f"[DRY-RUN] {asset_id} | model={model} | {aspect_ratio} @ {image_size} | "
            f"refs={ref_labels} -> {orig_path.relative_to(ROOT)} & {ready_path.relative_to(ROOT)}"
        )
        return True

    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    ready_path.parent.mkdir(parents=True, exist_ok=True)

    if use_refs and refs:
        input_payload: list[dict] | str = [{"type": "text", "text": spec["prompt"]}] + [
            encode_image_part(rp) for rp in refs
        ]
    else:
        input_payload = spec["prompt"]

    try:
        import google.genai  # noqa: F401
        img_bytes = call_nano_banana_sdk(api_key, model, input_payload, aspect_ratio, image_size)
    except ImportError:
        img_bytes = call_nano_banana_rest(api_key, model, input_payload, aspect_ratio, image_size)

    orig_path.write_bytes(img_bytes)
    ready_path.write_bytes(img_bytes)
    print(f"GENERATED: {ready_path.relative_to(ROOT)} (original saved: {orig_path.relative_to(ROOT)})")
    return True


def export_catalog_json() -> str:
    entries = []
    for aid, spec in ASSETS.items():
        if spec["kind"] != "background":
            continue
        entries.append(
            {
                "id": aid.removeprefix("bg_"),
                "title_ar": spec["title_ar"],
                "title_en": spec["title_en"],
                "chapter": spec["chapter"],
                "source": "nano_banana_2.1",
                "path": f"res://assets/backgrounds_ready/{aid}.png",
                "accent_color": spec["accent_color"],
                "sky_tint": spec["sky_tint"],
                "recommended_zoom": 0.72,
            }
        )
    return json.dumps(entries, ensure_ascii=False, indent=2)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate 4 faction-harmonized RTS arenas and 4 backgrounds via Nano Banana 2.1."
    )
    parser.add_argument("--only", nargs="*", help="Specific asset IDs to process")
    parser.add_argument("--faction", choices=["deus", "oracle", "ares", "gaia"], help="Filter by faction")
    parser.add_argument("--kind", choices=["arena", "background"], help="Filter by asset type")
    parser.add_argument("--model", default=DEFAULT_MODEL, help=f"Gemini image model (default: {DEFAULT_MODEL})")
    parser.add_argument("--aspect-ratio", default="16:9", help="Output aspect ratio (default: 16:9)")
    parser.add_argument("--size", choices=["1K", "2K", "4K"], default="2K", help="Image size tier (default: 2K)")
    parser.add_argument("--use-refs", action="store_true", help="Attach faction HQ sprites as palette/style refs")
    parser.add_argument("--overwrite", action="store_true", help="Overwrite existing generated files")
    parser.add_argument("--list", action="store_true", help="List all 8 configured arena/background jobs")
    parser.add_argument("--print-prompts", action="store_true", help="Print ready-to-copy prompts for each job")
    parser.add_argument("--dry-run", action="store_true", help="Validate refs & paths without calling Gemini API")
    parser.add_argument("--export-catalog-json", action="store_true", help="Print backgrounds_catalog.json entries")
    args = parser.parse_args()

    if args.only:
        unknown = [a for a in args.only if a not in ASSETS]
        if unknown:
            print(f"ERROR: Unknown asset ID(s): {', '.join(unknown)}", file=sys.stderr)
            return 2

    if args.export_catalog_json:
        print(export_catalog_json())
        return 0

    targets = filter_assets(args.only, args.faction, args.kind)
    if args.list:
        for aid in targets:
            spec = ASSETS[aid]
            _, ready_path = target_paths_for(aid, spec)
            pal = spec.get("palette", [spec.get("accent_color", ""), spec.get("sky_tint", "")])
            print(
                f"- {aid:<30} | {spec['kind']:<10} | {spec['faction']:<6} | "
                f"palette={','.join(pal)} | -> {ready_path.relative_to(ROOT)}"
            )
        return 0

    if args.print_prompts:
        for aid in targets:
            spec = ASSETS[aid]
            pal = spec.get("palette", [spec.get("accent_color", ""), spec.get("sky_tint", "")])
            print(f"\n=== {aid} ({spec['faction'].upper()} | {spec['kind']} | {spec['stage_ar']}) ===")
            print(f"Palette: {', '.join(pal)}")
            print(f"Prompt:\n{spec['prompt']}")
        return 0

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not args.dry_run and not api_key:
        print(
            "ERROR: GEMINI_API_KEY environment variable is not set. "
            "Use --dry-run or --print-prompts to inspect without an API key.",
            file=sys.stderr,
        )
        return 2

    for aid in targets:
        generate_asset(
            asset_id=aid,
            api_key=api_key,
            model=args.model,
            aspect_ratio=args.aspect_ratio,
            image_size=args.size,
            use_refs=args.use_refs,
            overwrite=args.overwrite,
            dry_run=args.dry_run,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
