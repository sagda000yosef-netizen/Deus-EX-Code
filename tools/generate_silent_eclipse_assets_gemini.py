"""Generate Silent Eclipse stage assets with Gemini Nano Banana 3."""

from __future__ import annotations

import argparse
import base64
import os
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse"
MODEL = "gemini-nano-banana-3"


ARENA_PROMPT = (
    "Create a seamless 1536x1024 2D sci-fi extended horizontal battlefield map "
    "for a tactical mind-sport game. This is a wide continuous 2.5D side-stage "
    "perspective, never isometric, never top-down. The ground is a dark orbital "
    "eclipse platform extending from left to right, with a broad central lane, "
    "layered receding lunar terraces, three synchronization nodes, cyan-violet "
    "energy highways, wide buildable pads, and low geometric guard walls. "
    "Palette: navy, cobalt, dark titanium, white, electric cyan, restrained violet. "
    "No characters, no units, no vehicles, no buildings, no text, no logos, no UI, "
    "no borders, no horizon. Crisp clean game-art shapes, cinematic industrial "
    "lighting, low clutter, 16:10 wide composition."
)

BACKGROUND_PROMPT = (
    "Create a cinematic 1536x1024 widescreen sci-fi parallax backdrop for an "
    "extended horizontal 2.5D battlefield. Show a total eclipse over a dark "
    "artificial moon, white-blue corona, distant orbital ring, cyan orbital "
    "elevators, layered floating lunar structures, deep indigo space, and violet "
    "nebula haze. Reserve calm negative space in the lower third for gameplay and "
    "HUD readability. Palette: dark steel, white, cyan, violet. Clean sci-fi game "
    "concept art, not photorealistic. No characters, no units, no vehicles, no UI, "
    "no text, no logos, no watermark."
)


JOBS: dict[str, dict[str, str]] = {
    "arena": {
        "title": "Silent Eclipse extended battlefield plate",
        "prompt": ARENA_PROMPT,
        "output": "arena_silent_eclipse_extended_gemini.png",
    },
    "background": {
        "title": "Silent Eclipse eclipse orbital parallax",
        "prompt": BACKGROUND_PROMPT,
        "output": "bg_silent_eclipse_orbit_gemini.png",
    },
}


def generate_one(api_key: str, job_id: str) -> Path:
    from google import genai

    spec = JOBS[job_id]
    output_path = ORIG_DIR / spec["output"]
    if output_path.exists():
        raise FileExistsError(
            f"Refusing to overwrite existing asset: {output_path}. "
            "Move or rename the old asset before retrying."
        )

    client = genai.Client(api_key=api_key)
    interaction = client.interactions.create(
        model=MODEL,
        input=spec["prompt"],
    )
    output_image = getattr(interaction, "output_image", None)
    if output_image is None or not getattr(output_image, "data", None):
        raise RuntimeError("No image returned by Gemini.")

    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(base64.b64decode(output_image.data))
    return output_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Silent Eclipse assets via Gemini.")
    parser.add_argument("--list", action="store_true", help="List planned asset jobs.")
    parser.add_argument("--dry-run", action="store_true", help="Print jobs without API calls.")
    parser.add_argument("--only", choices=list(JOBS.keys()), help="Generate one asset only.")
    args = parser.parse_args()

    selected = [args.only] if args.only else list(JOBS.keys())
    if args.list or args.dry_run:
        print("Silent Eclipse Gemini asset jobs:")
        for job_id in selected:
            spec = JOBS[job_id]
            print(
                f"- {job_id}: {spec['title']} -> "
                f"assets/originals/scenarios/silent_eclipse/{spec['output']} "
                f"(model={MODEL})"
            )
        return 0

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        print("ERROR: GEMINI_API_KEY is not set in this process.", file=sys.stderr)
        return 2

    for job_id in selected:
        try:
            print(f"Generating {JOBS[job_id]['title']}...")
            output_path = generate_one(api_key, job_id)
            print(f"SAVED {output_path} ({output_path.stat().st_size} bytes)")
        except Exception as error:
            print(f"FAILED {job_id}: {error}", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
