#!/usr/bin/env python3
"""Reusable ElevenLabs Audio & Music Asset Library Generator.

Generates, normalizes, and catalogs Sound Effects (SFX), Voices (TTS), and
Background Music (BGM) into a shared cross-project library directory.

Features:
- Reads ELEVENLABS_API_KEY from environment (or Windows HKCU\\Environment).
- Never logs or writes the API key anywhere.
- Keeps untouched raw masters in <library>/raw/ and game-ready normalized
  .wav (SFX/voices) or .ogg (music/ambience) assets in <library>/processed/.
- Skips already-generated items by default (use --force to regenerate).
- Supports --dry-run to preview items and estimated credit usage.
- Writes/updates <library>/catalog.json and <library>/README.md automatically.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import shutil
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import requests

API_BASE = "https://api.elevenlabs.io/v1"
DEFAULT_LIBRARY_DIR = Path(r"E:\Godot_Projects\shared_audio_library")
DEFAULT_TTS_MODEL = "eleven_multilingual_v2"
GEMINI_MUSIC_MODELS = ["lyria-4", "lyria-3.5", "lyria-3-clip-preview"]


def load_env_var(var_name: str) -> str:
    """Load an API key from process env or Windows User registry."""
    key = os.environ.get(var_name, "").strip()
    if key:
        return key
    if sys.platform == "win32":
        try:
            import winreg

            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as reg_key:
                val, _ = winreg.QueryValueEx(reg_key, var_name)
                return str(val).strip()
        except OSError:
            return ""
    return ""


def load_api_key() -> str:
    """Load ELEVENLABS_API_KEY from process env or Windows User registry."""
    return load_env_var("ELEVENLABS_API_KEY")


def probe_duration_seconds(audio_path: Path) -> float | None:
    """Return audio duration in seconds via ffprobe, or None if unavailable."""
    ffprobe = shutil.which("ffprobe")
    if not ffprobe or not audio_path.exists():
        return None
    cmd = [
        ffprobe,
        "-v",
        "error",
        "-show_entries",
        "format=duration",
        "-of",
        "default=noprint_wrappers=1:nokey=1",
        str(audio_path),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0:
        return None
    try:
        return round(float(res.stdout.strip()), 3)
    except ValueError:
        return None


def postprocess_audio(
    raw_path: Path,
    processed_path: Path,
    item_type: str,
    target_format: str,
    trim_silence: bool = True,
    extend_loop_crossfade: bool = False,
) -> bool:
    """Normalize loudness and transcode raw audio into game-ready format via ffmpeg."""
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        print("  [WARN] ffmpeg not found in PATH; copying raw file as fallback.")
        processed_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(raw_path, processed_path)
        return False

    processed_path.parent.mkdir(parents=True, exist_ok=True)

    # Loudness normalization tuned for game audio (-16 LUFS SFX/voices, -18 LUFS BGM)
    target_i = "-18" if item_type == "music" else "-16"

    if extend_loop_crossfade and item_type == "music":
        # Double a ~22s musical bed with a smooth 2.0s crossfade -> ~42s seamless track
        cmd = [
            ffmpeg,
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(raw_path),
            "-i",
            str(raw_path),
            "-filter_complex",
            f"[0:a][1:a]acrossfade=d=2.0:c1=tri:c2=tri,loudnorm=I={target_i}:TP=-1.5:LRA=11[out]",
            "-map",
            "[out]",
            "-ar",
            "44100",
        ]
    else:
        filters: list[str] = []
        if trim_silence and item_type in ("sfx", "voice"):
            filters.append(
                "silenceremove=start_periods=1:start_duration=0.02:start_threshold=-55dB"
            )
        filters.append(f"loudnorm=I={target_i}:TP=-1.5:LRA=11")
        af_chain = ",".join(filters)

        cmd = [
            ffmpeg,
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(raw_path),
            "-af",
            af_chain,
            "-ar",
            "44100",
        ]

    if target_format == "wav":
        cmd += ["-ac", "2", "-c:a", "pcm_s16le", str(processed_path)]
    elif target_format == "ogg":
        cmd += ["-ac", "2", "-c:a", "libvorbis", "-q:a", "6", str(processed_path)]
    else:
        cmd += ["-ac", "2", "-c:a", "libmp3lame", "-b:a", "192k", str(processed_path)]

    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0:
        print(f"  [WARN] ffmpeg failed ({res.stderr.strip()[:200]}); copying raw.")
        shutil.copy2(raw_path, processed_path)
        return False
    return True


def estimate_credits(item: dict[str, Any]) -> int:
    """Rough credit estimate for dry-run planning."""
    item_type = item.get("type", "sfx")
    if item_type == "sfx":
        return 200
    if item_type == "voice":
        return max(10, len(item.get("text", "")))
    if item_type == "music":
        ms = int(item.get("music_length_ms", 45000))
        return max(150, int(round((ms / 60000.0) * 900)))
    return 200


def call_elevenlabs(api_key: str, item: dict[str, Any]) -> tuple[bytes | None, str]:
    """Call the appropriate ElevenLabs endpoint and return (audio_bytes, error_msg)."""
    item_type = item["type"]
    headers = {
        "xi-api-key": api_key,
        "Content-Type": "application/json",
        "Accept": "audio/mpeg",
    }

    if item_type == "sfx":
        url = f"{API_BASE}/sound-generation"
        payload: dict[str, Any] = {
            "text": item["prompt"],
            "prompt_influence": float(item.get("prompt_influence", 0.4)),
        }
        if item.get("duration_seconds") is not None:
            payload["duration_seconds"] = float(item["duration_seconds"])
        timeout = 90
    elif item_type == "voice":
        voice_id = item["voice_id"]
        url = f"{API_BASE}/text-to-speech/{voice_id}?output_format=mp3_44100_128"
        payload = {
            "text": item["text"],
            "model_id": item.get("model_id", DEFAULT_TTS_MODEL),
            "voice_settings": item.get(
                "voice_settings",
                {"stability": 0.5, "similarity_boost": 0.78, "style": 0.25},
            ),
        }
        timeout = 90
    elif item_type == "music":
        url = f"{API_BASE}/music"
        payload = {
            "prompt": item["prompt"],
            "music_length_ms": int(item.get("music_length_ms", 45000)),
            "force_instrumental": bool(item.get("force_instrumental", True)),
        }
        if item.get("model_id"):
            payload["model_id"] = item["model_id"]
        timeout = 240
    else:
        return None, f"Unsupported item type: {item_type}"

    try:
        resp = requests.post(url, headers=headers, json=payload, timeout=timeout)
    except requests.RequestException as exc:
        return None, f"Network error: {exc}"

    if resp.status_code != 200:
        snippet = resp.text[:300].replace("\n", " ")
        return None, f"HTTP {resp.status_code}: {snippet}"

    if not resp.content or len(resp.content) < 512:
        return None, f"Empty/too-small audio payload ({len(resp.content)} bytes)"

    return resp.content, ""


def call_gemini_music(
    gemini_key: str, item: dict[str, Any], preferred_model: str | None = None
) -> tuple[bytes | None, str, str]:
    """Generate music via Gemini Lyria (v1beta Interactions REST API, fail-fast on 429).

    Returns (audio_bytes, raw_ext, error_msg).
    """
    models_to_try = [preferred_model] if preferred_model else list(GEMINI_MUSIC_MODELS)
    prompt = item["prompt"]
    length_ms = int(item.get("music_length_ms", 45000))
    length_sec = max(15, round(length_ms / 1000))
    instrumental_note = (
        " Purely instrumental, no vocals or lyrics."
        if item.get("force_instrumental", True)
        else ""
    )
    full_prompt = f"Create a {length_sec}-second track. {prompt}.{instrumental_note}"

    url = "https://generativelanguage.googleapis.com/v1beta/interactions"
    headers = {
        "x-goog-api-key": gemini_key,
        "Content-Type": "application/json",
    }

    last_err = ""
    for model_name in models_to_try:
        try:
            print(f"    -> Trying Gemini model: {model_name} ...")
            resp = requests.post(
                url,
                headers=headers,
                json={"model": model_name, "input": full_prompt},
                timeout=180,
            )
        except requests.RequestException as exc:
            last_err = f"{model_name}: Network error: {exc}"
            print(f"    -> {last_err}")
            continue

        if resp.status_code != 200:
            snippet = resp.text[:260].replace("\n", " ")
            last_err = f"{model_name}: HTTP {resp.status_code}: {snippet}"
            print(f"    -> {last_err}")
            continue

        data = resp.json()
        audio_b64 = None
        mime = "audio/mpeg"
        for step in data.get("steps", []) or data.get("outputs", []):
            contents = step.get("content", []) if isinstance(step, dict) else []
            if not contents and isinstance(step, dict) and step.get("type") == "audio":
                contents = [step]
            for part in contents:
                if isinstance(part, dict) and part.get("type") == "audio" and part.get("data"):
                    audio_b64 = part["data"]
                    mime = str(part.get("mime_type", "audio/mpeg") or "audio/mpeg")

        if audio_b64:
            ext = "wav" if "wav" in mime else "mp3"
            audio_bytes = base64.b64decode(audio_b64)
            if len(audio_bytes) >= 512:
                return audio_bytes, ext, ""
            last_err = f"{model_name}: audio payload too small ({len(audio_bytes)} bytes)"
        else:
            last_err = f"{model_name}: response contained no audio data"

    return None, "mp3", last_err or "Gemini music generation failed"


def build_catalog_and_readme(library_dir: Path, manifest: dict[str, Any]) -> None:
    """Scan generated files and write catalog.json + README.md."""
    entries: list[dict[str, Any]] = []
    for item in manifest.get("items", []):
        item_id = item["id"]
        category = item["category"]
        item_type = item["type"]
        target_fmt = item.get("format", "ogg" if item_type == "music" else "wav")
        raw_rel = Path("raw") / category / f"{item_id}.mp3"
        proc_rel = Path("processed") / category / f"{item_id}.{target_fmt}"
        raw_abs = library_dir / raw_rel
        proc_abs = library_dir / proc_rel
        exists = proc_abs.exists()
        entries.append(
            {
                "id": item_id,
                "type": item_type,
                "category": category,
                "tags": item.get("tags", []),
                "description": item.get("description", ""),
                "prompt": item.get("prompt") or item.get("text", ""),
                "voice_id": item.get("voice_id"),
                "voice_name": item.get("voice_name"),
                "format": target_fmt,
                "ready": exists,
                "processed_path": str(proc_rel).replace("\\", "/"),
                "raw_path": str(raw_rel).replace("\\", "/"),
                "duration_seconds": probe_duration_seconds(proc_abs) if exists else None,
                "size_kb": round(proc_abs.stat().st_size / 1024.0, 1) if exists else None,
            }
        )

    catalog = {
        "library_name": manifest.get("library_name", "Shared Audio Library"),
        "updated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "total_items": len(entries),
        "ready_items": sum(1 for e in entries if e["ready"]),
        "items": entries,
    }
    catalog_path = library_dir / "catalog.json"
    catalog_path.write_text(
        json.dumps(catalog, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    lines = [
        f"# {catalog['library_name']}",
        "",
        f"- **Updated (UTC):** `{catalog['updated_utc']}`",
        f"- **Assets Ready:** `{catalog['ready_items']} / {catalog['total_items']}`",
        "- **Raw Masters:** `raw/<category>/*.mp3` (untouched ElevenLabs outputs)",
        "- **Game-Ready Assets:** `processed/<category>/*.wav` (SFX/Voices) & `*.ogg` (Music)",
        "",
        "| ID | Type | Category | Format | Duration (s) | Size (KB) | Status |",
        "| :--- | :--- | :--- | :--- | ---: | ---: | :--- |",
    ]
    for e in entries:
        status = "READY" if e["ready"] else "PENDING"
        dur = f"{e['duration_seconds']:.2f}" if e["duration_seconds"] is not None else "-"
        size = f"{e['size_kb']:.1f}" if e["size_kb"] is not None else "-"
        lines.append(
            f"| `{e['id']}` | {e['type']} | `{e['category']}` | `.{e['format']}` | {dur} | {size} | {status} |"
        )
    (library_dir / "README.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate and maintain a reusable ElevenLabs audio asset library."
    )
    parser.add_argument(
        "--library-dir",
        type=Path,
        default=DEFAULT_LIBRARY_DIR,
        help=f"Root directory of the shared audio library (default: {DEFAULT_LIBRARY_DIR})",
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        default=None,
        help="Path to manifest JSON (default: <library-dir>/manifest.json)",
    )
    parser.add_argument(
        "--type",
        choices=["sfx", "voice", "music"],
        default=None,
        help="Filter items by type",
    )
    parser.add_argument("--category", default=None, help="Filter items by category")
    parser.add_argument("--id", dest="item_id", default=None, help="Generate only a single item ID")
    parser.add_argument("--dry-run", action="store_true", help="Preview plan without calling API")
    parser.add_argument("--force", action="store_true", help="Regenerate even if output exists")
    parser.add_argument(
        "--delay",
        type=float,
        default=0.6,
        help="Seconds to pause between API calls (default: 0.6)",
    )
    parser.add_argument(
        "--music-provider",
        choices=["gemini", "elevenlabs", "elevenlabs-sfx"],
        default="elevenlabs-sfx",
        help="Provider for music items (default: elevenlabs-sfx 22s loop extended via ffmpeg)",
    )
    parser.add_argument(
        "--gemini-music-model",
        default=None,
        help="Optional explicit Gemini Lyria model (e.g. lyria-4, lyria-3.5, lyria-3-clip-preview)",
    )
    args = parser.parse_args()

    library_dir: Path = args.library_dir.resolve()
    manifest_path: Path = (args.manifest or (library_dir / "manifest.json")).resolve()
    if not manifest_path.exists():
        print(f"[ERROR] Manifest not found: {manifest_path}")
        return 1

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    items = manifest.get("items", [])

    selected: list[dict[str, Any]] = []
    for item in items:
        if args.type and item.get("type") != args.type:
            continue
        if args.category and item.get("category") != args.category:
            continue
        if args.item_id and item.get("id") != args.item_id:
            continue
        selected.append(item)

    if not selected:
        print("[INFO] No manifest items matched the given filters.")
        return 0

    est_total = 0
    to_generate: list[dict[str, Any]] = []
    for item in selected:
        target_fmt = item.get("format", "ogg" if item["type"] == "music" else "wav")
        proc_path = library_dir / "processed" / item["category"] / f"{item['id']}.{target_fmt}"
        if proc_path.exists() and not args.force:
            continue
        to_generate.append(item)
        est_total += estimate_credits(item)

    print(
        f"Library: {library_dir}\n"
        f"Matched: {len(selected)} | To generate: {len(to_generate)} | "
        f"Already ready (skipped): {len(selected) - len(to_generate)} | "
        f"Est. credits: ~{est_total}"
    )

    if args.dry_run:
        for idx, item in enumerate(to_generate, start=1):
            print(
                f"  [{idx:02d}] {item['type']:5s} | {item['category']}/{item['id']} "
                f"(~{estimate_credits(item)} cr)"
            )
        build_catalog_and_readme(library_dir, manifest)
        return 0

    if not to_generate:
        print("[INFO] All selected assets already exist. Updating catalog...")
        build_catalog_and_readme(library_dir, manifest)
        return 0

    needs_eleven = any(
        it["type"] in ("sfx", "voice")
        or (it["type"] == "music" and args.music_provider in ("elevenlabs", "elevenlabs-sfx"))
        for it in to_generate
    )
    needs_gemini = any(
        it["type"] == "music" and args.music_provider == "gemini" for it in to_generate
    )

    api_key = load_api_key() if needs_eleven else ""
    gemini_key = load_env_var("GEMINI_API_KEY") if needs_gemini else ""

    if needs_eleven and not api_key:
        print("[ERROR] ELEVENLABS_API_KEY is not set in environment or HKCU\\Environment.")
        return 1
    if needs_gemini and not gemini_key:
        print("[ERROR] GEMINI_API_KEY is not set in environment or HKCU\\Environment.")
        return 1

    success = 0
    failed: list[tuple[str, str]] = []

    for idx, item in enumerate(to_generate, start=1):
        item_id = item["id"]
        category = item["category"]
        item_type = item["type"]
        target_fmt = item.get("format", "ogg" if item_type == "music" else "wav")
        proc_path = library_dir / "processed" / category / f"{item_id}.{target_fmt}"

        print(f"[{idx:02d}/{len(to_generate):02d}] Generating {item_type}: {category}/{item_id} ...")
        extend_loop = False
        if item_type == "music" and args.music_provider == "gemini":
            audio_bytes, raw_ext, err = call_gemini_music(
                gemini_key, item, preferred_model=args.gemini_music_model
            )
            raw_path = library_dir / "raw" / category / f"{item_id}.{raw_ext}"
        elif item_type == "music" and args.music_provider == "elevenlabs-sfx":
            sfx_music_item = {
                "type": "sfx",
                "prompt": item["prompt"],
                "duration_seconds": 22.0,
                "prompt_influence": 0.45,
            }
            audio_bytes, err = call_elevenlabs(api_key, sfx_music_item)
            raw_path = library_dir / "raw" / category / f"{item_id}.mp3"
            extend_loop = True
        else:
            audio_bytes, err = call_elevenlabs(api_key, item)
            raw_path = library_dir / "raw" / category / f"{item_id}.mp3"

        if err or audio_bytes is None:
            print(f"  [FAIL] {err}")
            failed.append((item_id, err))
            continue

        raw_path.parent.mkdir(parents=True, exist_ok=True)
        raw_path.write_bytes(audio_bytes)
        ok_proc = postprocess_audio(
            raw_path=raw_path,
            processed_path=proc_path,
            item_type=item_type,
            target_format=target_fmt,
            trim_silence=(item_type != "music"),
            extend_loop_crossfade=extend_loop,
        )
        dur = probe_duration_seconds(proc_path)
        dur_str = f"{dur:.2f}s" if dur is not None else "?"
        print(
            f"  [OK] Saved {proc_path.name} ({dur_str}, ffmpeg={'yes' if ok_proc else 'copy'})"
        )
        success += 1
        if idx < len(to_generate) and args.delay > 0:
            time.sleep(args.delay)

    build_catalog_and_readme(library_dir, manifest)
    print(f"\nDone: {success} generated, {len(failed)} failed.")
    if failed:
        print("Failures:")
        for fid, ferr in failed:
            print(f"  - {fid}: {ferr}")
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
