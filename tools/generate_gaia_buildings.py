"""Generate the remaining 7 GAIA isometric RTS buildings matching gaia_hq.png via OpenAI /v1/images/edits."""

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
REF_IMAGE = ROOT / "assets" / "processed" / "gaia" / "buildings" / "gaia_hq.png"
ORIG_DIR = ROOT / "assets" / "originals" / "gaia"

STYLE_RULES = (
    "Strictly match the exact 2D isometric RTS art style, 30-degree isometric angle, "
    "clean dark bronze linework, soft warm lighting, and exact color palette of the reference building: "
    "warm sandy/cream curved walls (#EADBC2, #D9C3A3), dark bronze structural arches and ribs (#5C4938, #403226), "
    "faceted golden-amber glass domes (#FBBF24, #F59E0B), glowing emerald-green bio-energy conduits (#00FFA3, #10B981), "
    "and lush green leafy garden terraces (#22C55E, #15803D). "
    "Render ONE single isolated building centered on a fully transparent background with generous margin. "
    "No ground cast shadow, no surrounding terrain slab, no text, no labels, no frames, and no other buildings."
)

BUILDINGS = {
    "gaia_power_plant": (
        "Transform the concept into a GAIA Bio-Solar Power Plant: a compact isometric eco-reactor "
        "featuring a prominent faceted golden-amber solar-energy dome/turbine core, glowing emerald-green "
        "bio-energy conduits flowing down curved sandy-cream walls and bronze arches, and lush green terrace planters."
    ),
    "gaia_unit_factory": (
        "Transform the concept into a GAIA Unit Factory: an isometric bio-cybernetic assembly facility "
        "with a wide bronze-arched deployment hangar bay glowing with bright emerald-green energy inside, "
        "two sleek bronze assembly arms on the roof, a smaller faceted golden-amber control cupola, and leafy terrace gardens."
    ),
    "gaia_mining_cave": (
        "Transform the concept into a GAIA Crystal Mining Cave: an isometric eco-harmonic cavern entrance "
        "carved into a warm sandstone mound framed by dark bronze arches, with glowing emerald-green and golden-amber "
        "rare crystals emerging at the mouth, lush hanging vines, and a clean cream-and-bronze crystal extractor rig."
    ),
    "gaia_research_center": (
        "Transform the concept into a GAIA Bio-Research Center: an isometric scientific sanctuary featuring "
        "twin interlocking faceted glass domes (one golden-amber, one glowing emerald-green), slender bronze "
        "sensor antennae, arched cream observatory windows, glowing emerald conduits, and hanging garden terraces."
    ),
    "gaia_diplomatic_tower": (
        "Transform the concept into a GAIA Diplomatic Tower: a graceful tall isometric spire with layered "
        "sandy-cream arches, dark bronze vertical ribs, a glowing golden-amber and emerald-green harmonic beacon crown, "
        "emerald energy channels, and tiered lush green gardens around the diamond base."
    ),
    "gaia_bank": (
        "Transform the concept into a GAIA Seed & Resource Vault Bank: a fortified octagonal-diamond isometric "
        "treasury with heavy dark bronze arched vault doors, a faceted golden-amber seed preservation dome, "
        "glowing emerald energy locks, and symmetric leafy terrace planters."
    ),
    "gaia_financial_market": (
        "Transform the concept into a GAIA Bio-Exchange Financial Market: an open multi-arched isometric pavilion "
        "with a faceted golden-amber translucent roof canopy, glowing emerald-green exchange courts and conduits, "
        "curved sandy-cream colonnades with bronze trim, and lush garden walkways."
    ),
}


def build_multipart_body(fields: dict[str, str], file_field: str, file_path: Path) -> tuple[bytes, str]:
    boundary = f"----CodexBoundary{uuid.uuid4().hex}"
    parts: list[bytes] = []
    for name, value in fields.items():
        parts.append(
            (
                f"--{boundary}\r\n"
                f'Content-Disposition: form-data; name="{name}"\r\n\r\n'
                f"{value}\r\n"
            ).encode("utf-8")
        )
    img_bytes = file_path.read_bytes()
    parts.append(
        (
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="{file_field}"; filename="{file_path.name}"\r\n'
            f"Content-Type: image/png\r\n\r\n"
        ).encode("utf-8")
        + img_bytes
        + b"\r\n"
    )
    parts.append(f"--{boundary}--\r\n".encode("utf-8"))
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def generate_one(api_key: str, building_id: str, overwrite: bool = False) -> Path:
    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    out_path = ORIG_DIR / f"{building_id}_orig.png"
    if out_path.exists() and not overwrite:
        print(f"SKIP (exists): {out_path}")
        return out_path

    prompt = f"{BUILDINGS[building_id]} {STYLE_RULES}"
    fields = {
        "model": "gpt-image-1",
        "prompt": prompt,
        "n": "1",
        "size": "1024x1024",
        "quality": "medium",
        "background": "transparent",
        "output_format": "png",
    }
    body, content_type = build_multipart_body(fields, "image", REF_IMAGE)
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
            raw = resp.read().decode("utf-8")
    except urllib.error.HTTPError as exc:
        err_body = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {exc.code} for {building_id}: {err_body}") from exc

    parsed = json.loads(raw)
    data = parsed.get("data", [])
    if not data or "b64_json" not in data[0]:
        raise RuntimeError(f"Unexpected response for {building_id}: {raw[:400]}")

    out_path.write_bytes(base64.b64decode(data[0]["b64_json"]))
    print(f"GENERATED: {out_path}")
    return out_path


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*", help="Specific building ids to generate")
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    api_key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not api_key:
        print("ERROR: OPENAI_API_KEY is not set.", file=sys.stderr)
        return 2
    if not REF_IMAGE.exists():
        print(f"ERROR: Reference image missing: {REF_IMAGE}", file=sys.stderr)
        return 2

    targets = args.only if args.only else list(BUILDINGS.keys())
    for bid in targets:
        if bid not in BUILDINGS:
            print(f"ERROR: Unknown building id: {bid}", file=sys.stderr)
            return 2
        generate_one(api_key, bid, overwrite=args.overwrite)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
