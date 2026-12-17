"""Generate Silent Eclipse stage assets with the OpenAI Images API.

Usage:
  python tools/generate_silent_eclipse_assets_openai.py --list
  python tools/generate_silent_eclipse_assets_openai.py --dry-run
  python tools/generate_silent_eclipse_assets_openai.py --only arena
  python tools/generate_silent_eclipse_assets_openai.py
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


ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse"


ARENA_PROMPT = (
    "Create a seamless 1536x1024 2D sci-fi extended battlefield map for a non-violent "
    "tactical mind-sport game named DEUS EX CODE. The viewpoint is a wide continuous "
    "horizontal 2.5D battlefield with deep side depth, not isometric and not top-down. "
    "A dark orbital eclipse platform stretches from left to right with a long central "
    "tactical lane, layered distant lunar terraces, three clearly separated synchronization "
    "nodes, recessed cyan-violet energy highways, broad buildable pads, and subtle guard "
    "walls. Use navy, deep cobalt, dark titanium, white, electric cyan, and restrained "
    "violet glow. Keep the entire middle lane readable and intentionally low-clutter. "
    "There must be no characters, units, vehicles, buildings, text, logos, UI, borders, "
    "horizon, or label boxes. Real game asset, crisp shapes, cinematic sci-fi industrial "
    "lighting, no photorealism."
)

BACKGROUND_PROMPT = (
    "Create a cinematic 1536x1024 widescreen sci-fi parallax backdrop for an extended "
    "horizontal 2.5D battlefield. A massive total eclipse over a dark artificial moon, "
    "white-blue corona light, a distant orbital ring, thin cyan orbital elevators, "
    "layered floating lunar structures, deep indigo space, violet nebula haze, and "
    "subtle data-light beams. Calm negative space in the lower third for gameplay and "
    "HUD readability. DEUS EX CODE art direction: dark steel, white, cyan, violet, "
    "clean sci-fi, not photorealistic, no characters, no units, no vehicles, no UI, "
    "no text, no logos, no watermark."
)


JOBS: dict[str, dict[str, str]] = {
    "arena": {
        "title": "Silent Eclipse extended battlefield plate",
        "prompt": ARENA_PROMPT,
        "output": "arena_silent_eclipse_extended.png",
    },
    "background": {
        "title": "Silent Eclipse eclipse orbital parallax",
        "prompt": BACKGROUND_PROMPT,
        "output": "bg_silent_eclipse_orbit.png",
    },
}


def generate_one(api_key: str, job_id: str) -> Path:
    spec = JOBS[job_id]
    fields = {
        "model": "gpt-image-1",
        "prompt": spec["prompt"],
        "n": 1,
        "size": "1536x1024",
        "quality": "medium",
        "background": "opaque",
        "output_format": "png",
    }
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/generations",
        data=json.dumps(fields).encode("utf-8"),
        method="POST",
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=240) as response:
            payload = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        error_body = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {error.code}: {error_body}") from error

    data = payload.get("data", [])
    if not data or not data[0].get("b64_json"):
        raise RuntimeError(f"No image returned: {payload}")

    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    output_path = ORIG_DIR / spec["output"]
    if output_path.exists():
        raise FileExistsError(
            f"Refusing to overwrite existing asset: {output_path}. "
            "Move or rename the old asset before retrying."
        )
    output_path.write_bytes(base64.b64decode(data[0]["b64_json"]))
    return output_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Silent Eclipse assets via OpenAI.")
    parser.add_argument("--list", action="store_true", help="List planned asset jobs.")
    parser.add_argument("--dry-run", action="store_true", help="Print jobs without API calls.")
    parser.add_argument("--only", choices=list(JOBS.keys()), help="Generate one asset only.")
    args = parser.parse_args()

    selected = [args.only] if args.only else list(JOBS.keys())
    if args.list or args.dry_run:
        print("Silent Eclipse OpenAI asset jobs:")
        for job_id in selected:
            spec = JOBS[job_id]
            print(f"- {job_id}: {spec['title']} -> assets/originals/scenarios/silent_eclipse/{spec['output']}")
            if args.dry_run:
                print(f"  size=1536x1024 model=gpt-image-1 quality=medium")
        return 0

    api_key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not api_key:
        print("ERROR: OPENAI_API_KEY is not set in this process.", file=sys.stderr)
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
