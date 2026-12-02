"""Generate the 9 remaining GAIA unit/vehicle sprites using Gemini Interactions API (gemini-nano-banana-2.1)."""

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "assets" / "originals" / "gaia"
PROC_UNITS = ROOT / "assets" / "processed" / "gaia" / "units"
PROC_VEHICLES = ROOT / "assets" / "processed" / "gaia" / "vehicles"
PROC_HQ = ROOT / "assets" / "processed" / "gaia" / "buildings" / "gaia_hq.png"

API_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
MODEL = "gemini-nano-banana-2.1"

COMMON_STYLE = (
    "Match the exact 2D isometric RTS cel-shaded illustration style, clean dark bronze line art, "
    "soft warm lighting, and GAIA color palette: warm sandy-cream armor (#EADBC2, #D9C3A3), "
    "dark bronze/olive mechanical joints and trim (#5C4938, #403226), faceted golden-amber glass/visors "
    "(#FBBF24, #F59E0B), and glowing emerald-green bio-energy conduits (#00FFA3, #10B981). "
    "Render ONE single isolated unit centered with generous margin on a 100% pure solid white (#FFFFFF) background. "
    "No ground cast shadow, no base circle, no text, no borders, and no other units."
)

BACK_VIEW_SUFFIX = (
    "Show the EXACT SAME character/vehicle from the reference image rotated 180 degrees to a 3/4 rear "
    "isometric view (facing away toward the upper-right NE/NW depth direction, back armor/thrusters/backpack "
    "clearly visible, matching every detail, proportion, weapon/turret, and color of the front reference)."
)

JOBS = {
    # Phase 1: Back views of existing 3 units
    "gaia_trooper_back": {
        "refs": [PROC_UNITS / "gaia_trooper.png"],
        "prompt": (
            "Create the 3/4 rear isometric view of the GAIA Guardian Trooper from the reference image. "
            + BACK_VIEW_SUFFIX + " " + COMMON_STYLE
        ),
    },
    "gaia_champion_back": {
        "refs": [PROC_UNITS / "gaia_champion.png"],
        "prompt": (
            "Create the 3/4 rear isometric view of the GAIA Equilibrium Champion from the reference image, "
            "showing the golden crested helmet from behind, cream-and-gold trimmed cloak, emerald-bladed "
            "spear/halberd, and energy shield strapped to the arm. "
            + BACK_VIEW_SUFFIX + " " + COMMON_STYLE
        ),
    },
    "gaia_vehicle_back": {
        "refs": [PROC_VEHICLES / "gaia_vehicle.png"],
        "prompt": (
            "Create the 3/4 rear isometric view of the GAIA Bio-Harvester Tank from the reference image, "
            "showing the rear armored treads, lotus-petal side plating, rear emerald energy exhaust vents, "
            "and twin-pod turret facing away toward upper-right. "
            + BACK_VIEW_SUFFIX + " " + COMMON_STYLE
        ),
    },
    # Phase 2: Front views of 3 new Recon & Support units
    "gaia_recon_drone": {
        "refs": [PROC_VEHICLES / "gaia_vehicle.png", PROC_HQ],
        "prompt": (
            "Design a GAIA Bio-Recon Drone in a 3/4 front isometric view facing toward lower-right: "
            "a sleek hovering lotus-inspired scout drone with curved warm cream armor petals, dark bronze "
            "sensor fins, a central glowing golden-amber faceted optic lens, and emerald-green anti-gravity "
            "bio-energy thruster rings underneath. " + COMMON_STYLE
        ),
    },
    "gaia_maintenance_drone": {
        "refs": [PROC_VEHICLES / "gaia_vehicle.png", PROC_HQ],
        "prompt": (
            "Design a GAIA Bio-Maintenance & Sync-Repair Drone in a 3/4 front isometric view facing toward "
            "lower-right: a hovering spherical-lotus support drone with sandy-cream shell plates, dark bronze "
            "articulated repair arms emitting a soft emerald-green sync-restoration beam/emitter, a faceted "
            "golden-amber core crystal, and emerald bio-conduits. " + COMMON_STYLE
        ),
    },
    "gaia_medevac_helicopter": {
        "refs": [PROC_VEHICLES / "gaia_vehicle.png", PROC_HQ],
        "prompt": (
            "Design a GAIA Bio-Medevac VTOL Aircraft in a 3/4 front isometric view facing toward lower-right: "
            "an elegant twin-rotor VTOL transport with curved sandy-cream fuselage, dark bronze structural ribs, "
            "a faceted golden-amber canopy cockpit, lotus-wing tilt-rotors glowing with emerald-green energy rings, "
            "and a compact emerald medical/recalibration pod underneath. " + COMMON_STYLE
        ),
    },
    # Phase 3: Back views of the 3 new Recon & Support units (referencing their processed front sprites)
    "gaia_recon_drone_back": {
        "refs": [PROC_UNITS / "gaia_recon_drone.png"],
        "prompt": (
            "Create the 3/4 rear isometric view of the GAIA Bio-Recon Drone from the reference image, "
            "showing the rear stabilizer fins and glowing emerald thruster vents facing away toward upper-right. "
            + BACK_VIEW_SUFFIX + " " + COMMON_STYLE
        ),
    },
    "gaia_maintenance_drone_back": {
        "refs": [PROC_UNITS / "gaia_maintenance_drone.png"],
        "prompt": (
            "Create the 3/4 rear isometric view of the GAIA Bio-Maintenance Drone from the reference image, "
            "showing the rear cream-and-bronze capacitor shell and emerald conduits facing away toward upper-right. "
            + BACK_VIEW_SUFFIX + " " + COMMON_STYLE
        ),
    },
    "gaia_medevac_helicopter_back": {
        "refs": [PROC_VEHICLES / "gaia_medevac_helicopter.png"],
        "prompt": (
            "Create the 3/4 rear isometric view of the GAIA Bio-Medevac VTOL Aircraft from the reference image, "
            "showing the rear cargo ramp, twin tail stabilizers, and emerald thruster nacelles facing away toward upper-right. "
            + BACK_VIEW_SUFFIX + " " + COMMON_STYLE
        ),
    },
}


def encode_image_part(path: Path) -> dict:
    ext = path.suffix.lower()
    mime = "image/jpeg" if ext in (".jpg", ".jpeg") else "image/png"
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return {"type": "image", "mime_type": mime, "data": b64}


def extract_image_b64(resp_json: dict) -> str:
    for step in resp_json.get("steps", []):
        if step.get("type") == "model_output":
            for part in step.get("content", []):
                if part.get("type") == "image" and part.get("data"):
                    return str(part["data"])
    # Fallback for alternative response shapes
    for out in resp_json.get("outputs", []):
        if out.get("type") == "image" and out.get("data"):
            return str(out["data"])
    return ""


def generate_one(api_key: str, job_id: str, model: str = MODEL, overwrite: bool = False) -> Path:
    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    out_path = ORIG_DIR / f"{job_id}_orig.jpg"
    if out_path.exists() and not overwrite:
        print(f"SKIP (exists): {out_path}")
        return out_path

    spec = JOBS[job_id]
    input_parts: list[dict] = [{"type": "text", "text": spec["prompt"]}]
    for ref_path in spec["refs"]:
        if not ref_path.exists():
            raise FileNotFoundError(f"Missing reference image for {job_id}: {ref_path}")
        input_parts.append(encode_image_part(ref_path))

    payload = {
        "model": model,
        "input": input_parts,
        "response_format": {
            "type": "image",
            "mime_type": "image/jpeg",
            "aspect_ratio": "1:1",
            "image_size": "1K",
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
        raise RuntimeError(f"HTTP {exc.code} for {job_id}: {err_body}") from exc

    parsed = json.loads(raw)
    img_b64 = extract_image_b64(parsed)
    if not img_b64:
        raise RuntimeError(f"No image returned for {job_id}: {raw[:600]}")

    out_path.write_bytes(base64.b64decode(img_b64))
    print(f"GENERATED: {out_path}")
    return out_path


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*", help="Specific unit sprite ids")
    parser.add_argument("--model", default=MODEL, help="Gemini image model id")
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        print("ERROR: GEMINI_API_KEY is not set.", file=sys.stderr)
        return 2

    targets = args.only if args.only else list(JOBS.keys())
    for jid in targets:
        if jid not in JOBS:
            print(f"ERROR: Unknown job id: {jid}", file=sys.stderr)
            return 2
        generate_one(api_key, jid, model=args.model, overwrite=args.overwrite)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
