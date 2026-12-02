"""Generate remaining 4 GAIA rear-view unit sprites via OpenAI Images API (gpt-image-1)."""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "assets" / "originals" / "gaia"

COMMON_STYLE = (
    "Clean 2D isometric RTS game unit sprite for the GAIA faction in DEUS EX CODE. "
    "Colors: sandy-cream (#EADBC2 / #D9C3A3) armor plates, dark bronze (#5C4938) chassis and mechanical trim, "
    "golden-amber (#FBBF24 / #F59E0B) accents, and glowing emerald (#00FFA3) energy conduits. "
    "Crisp cel-shaded silhouette, consistent isometric camera angle, full transparent background, "
    "no ground shadow, no text, no watermark, centered single unit."
)

BACK_VIEW_SUFFIX = (
    "Keep the EXACT same design, proportions, colors, armor panels, emblem details, and equipment as the attached reference sprite, "
    "but rotate the unit to a 3/4 isometric REAR view (facing away toward the upper-right / northeast, showing its back, "
    "rear thrusters/pack, and back armor plates cleanly)."
)

JOBS: dict[str, dict[str, str]] = {
    "gaia_champion_back": {
        "ref": "assets/processed/gaia/units/gaia_champion.png",
        "prompt": (
            f"{COMMON_STYLE} {BACK_VIEW_SUFFIX} "
            "Unit: GAIA Champion elite armored exo-suit commander with broad shoulder pauldrons, emerald dorsal power core/backpack, "
            "and ceremonial energy glaive/shield silhouette visible from behind."
        ),
    },
    "gaia_recon_drone_back": {
        "ref": "assets/processed/gaia/units/gaia_recon_drone.png",
        "prompt": (
            f"{COMMON_STYLE} {BACK_VIEW_SUFFIX} "
            "Unit: GAIA hovering tactical recon drone showing rear exhaust vents, twin emerald stabilizer thrusters, "
            "and compact swept-wing sensor carapace from behind."
        ),
    },
    "gaia_maintenance_drone_back": {
        "ref": "assets/processed/gaia/units/gaia_maintenance_drone.png",
        "prompt": (
            f"{COMMON_STYLE} {BACK_VIEW_SUFFIX} "
            "Unit: GAIA hovering engineering maintenance drone showing rear repair power pack, golden-amber utility canisters, "
            "emerald rear thruster glow, and articulated manipulator arms folded along the sides."
        ),
    },
    "gaia_medevac_helicopter_back": {
        "ref": "assets/processed/gaia/vehicles/gaia_medevac_helicopter.png",
        "prompt": (
            f"{COMMON_STYLE} {BACK_VIEW_SUFFIX} "
            "Vehicle: GAIA medical evacuation tilt-rotor VTOL aircraft seen from a 3/4 rear isometric angle, "
            "showing rear cargo ramp/stabilizer tail fin, twin vectored rotor nacelles, and emerald medical bay lights."
        ),
    },
}


def build_multipart_body(fields: dict[str, str], files: list[tuple[str, str, bytes, str]]) -> tuple[bytes, str]:
    """Encode multipart/form-data payload using Python stdlib."""
    boundary = f"----CodexBoundary{uuid.uuid4().hex}"
    chunks: list[bytes] = []
    for name, value in fields.items():
        chunks.append(f"--{boundary}\r\n".encode("utf-8"))
        chunks.append(f'Content-Disposition: form-data; name="{name}"\r\n\r\n'.encode("utf-8"))
        chunks.append(value.encode("utf-8"))
        chunks.append(b"\r\n")
    for field_name, filename, data, content_type in files:
        chunks.append(f"--{boundary}\r\n".encode("utf-8"))
        chunks.append(
            f'Content-Disposition: form-data; name="{field_name}"; filename="{filename}"\r\n'.encode("utf-8")
        )
        chunks.append(f"Content-Type: {content_type}\r\n\r\n".encode("utf-8"))
        chunks.append(data)
        chunks.append(b"\r\n")
    chunks.append(f"--{boundary}--\r\n".encode("utf-8"))
    return b"".join(chunks), f"multipart/form-data; boundary={boundary}"


def generate_one(api_key: str, unit_id: str) -> Path:
    """Call OpenAI images/edits for a single GAIA back-view sprite."""
    spec = JOBS[unit_id]
    ref_path = ROOT / spec["ref"]
    if not ref_path.is_file():
        raise FileNotFoundError(f"Reference image not found: {ref_path}")

    fields = {
        "model": "gpt-image-1",
        "prompt": spec["prompt"],
        "n": "1",
        "size": "1024x1024",
        "quality": "medium",
        "background": "transparent",
        "output_format": "png",
    }
    files = [("image", ref_path.name, ref_path.read_bytes(), "image/png")]
    body, content_type = build_multipart_body(fields, files)

    req = urllib.request.Request(
        "https://api.openai.com/v1/images/edits",
        data=body,
        method="POST",
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": content_type,
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        err_body = err.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {err.code} for {unit_id}: {err_body}") from err

    b64 = payload["data"][0]["b64_json"]
    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    out_path = ORIG_DIR / f"{unit_id}_orig.png"
    out_path.write_bytes(base64.b64decode(b64))
    return out_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate missing GAIA back sprites with OpenAI.")
    parser.add_argument(
        "--only",
        nargs="+",
        choices=list(JOBS.keys()),
        default=list(JOBS.keys()),
        help="Subset of unit IDs to generate.",
    )
    args = parser.parse_args()

    api_key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not api_key:
        print("ERROR: OPENAI_API_KEY is not set in environment.", file=sys.stderr)
        return 2

    for unit_id in args.only:
        print(f"Generating {unit_id}...")
        try:
            out_path = generate_one(api_key, unit_id)
        except Exception as exc:
            print(f"FAILED {unit_id}: {exc}", file=sys.stderr)
            return 1
        print(f"SAVED {out_path} ({out_path.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
