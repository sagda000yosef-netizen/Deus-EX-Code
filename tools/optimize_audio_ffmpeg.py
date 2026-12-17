#!/usr/bin/env python3
"""
FFmpeg & FFprobe audio/video pipeline helper for Deus Ex Code.

Non-destructive by default: never overwrites originals or existing outputs
unless --force is explicitly passed.
"""

from __future__ import annotations

import argparse
import glob
import json
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

AUDIO_EXTS = {".wav", ".ogg", ".mp3", ".flac"}


def _require_bin(name: str) -> str:
    exe = shutil.which(name)
    if not exe:
        print(f"ERROR: '{name}' not found in PATH.", file=sys.stderr)
        sys.exit(2)
    return exe


def probe_audio(ffprobe_exe: str, path: Path) -> dict[str, Any]:
    cmd = [
        ffprobe_exe,
        "-v",
        "quiet",
        "-print_format",
        "json",
        "-show_format",
        "-show_streams",
        str(path),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0 or not res.stdout.strip():
        return {"error": res.stderr.strip() or "ffprobe failed"}
    data = json.loads(res.stdout)
    streams = data.get("streams", [])
    a_stream = next((s for s in streams if s.get("codec_type") == "audio"), {})
    fmt = data.get("format", {})
    duration = float(fmt.get("duration") or a_stream.get("duration") or 0.0)
    size_kb = path.stat().st_size / 1024.0
    return {
        "codec": a_stream.get("codec_name", "?"),
        "sample_rate": int(a_stream.get("sample_rate") or 0),
        "channels": int(a_stream.get("channels") or 0),
        "duration_sec": duration,
        "size_kb": size_kb,
    }


def cmd_audit(args: argparse.Namespace) -> int:
    ffprobe_exe = _require_bin("ffprobe")
    root = Path(args.dir)
    if not root.exists():
        print(f"ERROR: Directory not found: {root}", file=sys.stderr)
        return 1

    files = sorted(
        p for p in root.rglob("*") if p.is_file() and p.suffix.lower() in AUDIO_EXTS
    )
    if not files:
        print(f"No audio files found under {root}")
        return 0

    print(
        f"{'File':<48} {'Codec':<10} {'Hz':>6} {'Ch':>3} {'Sec':>7} {'KB':>8}  Recommendation"
    )
    print("-" * 106)
    total_kb = 0.0
    flagged = 0
    for f in files:
        info = probe_audio(ffprobe_exe, f)
        rel = str(f.as_posix())
        if len(rel) > 47:
            rel = "..." + rel[-44:]
        if "error" in info:
            print(f"{rel:<48} ERROR: {info['error']}")
            continue
        total_kb += info["size_kb"]
        rec = "OK"
        if f.suffix.lower() == ".wav" and (
            info["size_kb"] >= args.warn_kb or info["duration_sec"] >= args.warn_sec
        ):
            rec = "Convert to OGG (music/long)"
            flagged += 1
        elif info["sample_rate"] > 48000:
            rec = "Downsample to 44100/48000 Hz"
            flagged += 1
        print(
            f"{rel:<48} {info['codec']:<10} {info['sample_rate']:>6} "
            f"{info['channels']:>3} {info['duration_sec']:>7.2f} {info['size_kb']:>8.1f}  {rec}"
        )

    print("-" * 106)
    print(
        f"Total: {len(files)} files | {total_kb / 1024.0:.2f} MB | Flagged for optimization: {flagged}"
    )
    return 0


def cmd_convert_ogg(args: argparse.Namespace) -> int:
    ffmpeg_exe = _require_bin("ffmpeg")
    src = Path(args.input)
    out_dir = Path(args.out_dir)
    if not src.exists():
        print(f"ERROR: Input not found: {src}", file=sys.stderr)
        return 1
    out_dir.mkdir(parents=True, exist_ok=True)
    if args.gdignore:
        gi = out_dir / ".gdignore"
        if not gi.exists():
            gi.write_text("", encoding="utf-8")

    inputs = (
        [src]
        if src.is_file()
        else sorted(
            p for p in src.rglob("*") if p.is_file() and p.suffix.lower() in AUDIO_EXTS
        )
    )
    if not inputs:
        print("No matching audio files to convert.")
        return 0

    converted = 0
    skipped = 0
    for f in inputs:
        rel_stem = (
            f.stem
            if src.is_file()
            else f.relative_to(src).with_suffix("")
        )
        dst = out_dir / f"{rel_stem}.ogg"
        dst.parent.mkdir(parents=True, exist_ok=True)
        if dst.exists() and not args.force:
            print(f"SKIP (exists, pass --force to overwrite): {dst}")
            skipped += 1
            continue
        cmd = [ffmpeg_exe, "-y" if args.force else "-n", "-i", str(f), "-vn"]
        if args.normalize:
            cmd += ["-af", "loudnorm=I=-16:TP=-1.5:LRA=11"]
        cmd += ["-c:a", "libvorbis", "-q:a", str(args.quality), str(dst)]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if res.returncode != 0:
            print(f"ERROR converting {f}: {res.stderr.strip()}", file=sys.stderr)
            return res.returncode
        in_kb = f.stat().st_size / 1024.0
        out_kb = dst.stat().st_size / 1024.0
        print(f"OGG: {f.name} ({in_kb:.1f} KB) -> {dst} ({out_kb:.1f} KB)")
        converted += 1

    print(f"Done. Converted={converted}, Skipped={skipped}")
    return 0


def cmd_make_video(args: argparse.Namespace) -> int:
    ffmpeg_exe = _require_bin("ffmpeg")
    matches = sorted(glob.glob(args.input_glob))
    if not matches:
        print(f"ERROR: No frames matched glob: {args.input_glob}", file=sys.stderr)
        return 1
    out_path = Path(args.out)
    if out_path.exists() and not args.force:
        print(f"ERROR: Output exists (pass --force): {out_path}", file=sys.stderr)
        return 1
    out_path.parent.mkdir(parents=True, exist_ok=True)

    concat_list = out_path.with_suffix(".frames.txt")
    frame_dur = 1.0 / max(args.fps, 1)
    lines = []
    for m in matches:
        escaped = str(Path(m).resolve()).replace("'", "'\\''")
        lines.append(f"file '{escaped}'")
        lines.append(f"duration {frame_dur:.6f}")
    lines.append(lines[-2])
    concat_list.write_text("\n".join(lines), encoding="utf-8")

    try:
        if out_path.suffix.lower() == ".gif":
            vf = f"fps={args.fps},scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse"
            cmd = [
                ffmpeg_exe,
                "-y",
                "-f",
                "concat",
                "-safe",
                "0",
                "-i",
                str(concat_list),
                "-vf",
                vf,
                str(out_path),
            ]
        else:
            cmd = [
                ffmpeg_exe,
                "-y",
                "-f",
                "concat",
                "-safe",
                "0",
                "-i",
                str(concat_list),
                "-c:v",
                "libx264",
                "-pix_fmt",
                "yuv420p",
                "-crf",
                "20",
                str(out_path),
            ]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if res.returncode != 0:
            print(f"ERROR creating video: {res.stderr.strip()}", file=sys.stderr)
            return res.returncode
    finally:
        if concat_list.exists():
            concat_list.unlink()

    print(f"VIDEO CREATED: {out_path} ({len(matches)} frames @ {args.fps} fps)")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="FFmpeg/FFprobe audio & showcase helper for Deus Ex Code"
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_audit = sub.add_parser("audit", help="Audit project audio files via ffprobe")
    p_audit.add_argument("--dir", default="assets/sounds")
    p_audit.add_argument("--warn-kb", type=float, default=400.0)
    p_audit.add_argument("--warn-sec", type=float, default=5.0)
    p_audit.set_defaults(func=cmd_audit)

    p_ogg = sub.add_parser("convert-ogg", help="Convert audio to Vorbis OGG")
    p_ogg.add_argument("--input", required=True)
    p_ogg.add_argument("--out-dir", required=True)
    p_ogg.add_argument("--quality", type=int, default=5)
    p_ogg.add_argument("--normalize", action="store_true")
    p_ogg.add_argument("--gdignore", action="store_true")
    p_ogg.add_argument("--force", action="store_true")
    p_ogg.set_defaults(func=cmd_convert_ogg)

    p_vid = sub.add_parser("make-video", help="Assemble PNG frames into MP4 or GIF")
    p_vid.add_argument("--input-glob", required=True)
    p_vid.add_argument("--out", required=True)
    p_vid.add_argument("--fps", type=int, default=24)
    p_vid.add_argument("--force", action="store_true")
    p_vid.set_defaults(func=cmd_make_video)
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
