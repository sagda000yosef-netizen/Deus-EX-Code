#!/usr/bin/env python3
"""
ImageMagick 7 & Pillow icon builder and texture audit helper for Deus Ex Code.

Supports:
  - build-ico: build multi-resolution Windows .ico from icon.svg or PNG
  - audit: inspect texture dimensions, alpha channels, and VRAM risk (>1024px)
  - contact-sheet: generate fast visual contact sheets with magick montage
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image


def _require_magick() -> str:
    exe = shutil.which("magick")
    if not exe:
        print("ERROR: 'magick' (ImageMagick) not found in PATH.", file=sys.stderr)
        sys.exit(2)
    return exe


def cmd_build_ico(args: argparse.Namespace) -> int:
    magick_exe = _require_magick()
    src = Path(args.src)
    out = Path(args.out)
    if not src.exists():
        print(f"ERROR: Source icon not found: {src}", file=sys.stderr)
        return 1
    if out.exists() and not args.force:
        print(f"SKIP: Output icon already exists (pass --force): {out}")
        return 0
    out.parent.mkdir(parents=True, exist_ok=True)

    cmd = [
        magick_exe,
        "-background",
        "none",
        str(src),
        "-define",
        "icon:auto-resize=256,128,64,48,32,16",
        str(out),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0 or not out.exists() or out.stat().st_size == 0:
        print(
            f"ERROR building ICO: {res.stderr.strip() or res.stdout.strip()}",
            file=sys.stderr,
        )
        return 1

    print(f"ICON BUILT: {out} ({out.stat().st_size / 1024.0:.1f} KB)")
    return 0


def cmd_audit(args: argparse.Namespace) -> int:
    root = Path(args.dir)
    if not root.exists():
        print(f"ERROR: Directory not found: {root}", file=sys.stderr)
        return 1

    images = sorted(
        p
        for p in root.rglob("*")
        if p.is_file() and p.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp"}
    )
    if not images:
        print(f"No images found under {root}")
        return 0

    oversized: list[tuple[str, int, int, float]] = []
    no_alpha: list[str] = []
    total_bytes = 0
    for img_path in images:
        size_b = img_path.stat().st_size
        total_bytes += size_b
        with Image.open(img_path) as im:
            w, h = im.size
            has_alpha = im.mode in {"RGBA", "LA", "PA"} or (
                im.mode == "P" and "transparency" in im.info
            )
            if max(w, h) > args.max_dim:
                oversized.append((img_path.as_posix(), w, h, size_b / 1024.0))
            if img_path.suffix.lower() == ".png" and not has_alpha:
                no_alpha.append(img_path.as_posix())

    print(
        f"Audited {len(images)} images under '{root}': "
        f"{total_bytes / (1024.0 * 1024.0):.2f} MB total"
    )
    print(f"  - Exceeding {args.max_dim}px (1 GB VRAM guard): {len(oversized)}")
    for path_s, w, h, kb in oversized[:20]:
        print(f"      * {path_s} ({w}x{h}, {kb:.1f} KB)")
    if len(oversized) > 20:
        print(f"      ... and {len(oversized) - 20} more")
    print(f"  - PNGs without alpha channel: {len(no_alpha)}")
    for path_s in no_alpha[:10]:
        print(f"      * {path_s}")
    if len(no_alpha) > 10:
        print(f"      ... and {len(no_alpha) - 10} more")
    return 0


def cmd_contact_sheet(args: argparse.Namespace) -> int:
    magick_exe = _require_magick()
    root = Path(args.dir)
    out = Path(args.out)
    if not root.exists():
        print(f"ERROR: Directory not found: {root}", file=sys.stderr)
        return 1
    pngs = sorted(p for p in root.glob("*.png") if not p.name.startswith("preview_"))
    if not pngs:
        print(f"ERROR: No PNG files found in {root}", file=sys.stderr)
        return 1
    if out.exists() and not args.force:
        print(f"ERROR: Output exists (pass --force): {out}", file=sys.stderr)
        return 1
    out.parent.mkdir(parents=True, exist_ok=True)

    cmd = [
        magick_exe,
        "montage",
        "-background",
        "#0B1220",
        "-fill",
        "#E2E8F0",
        "-label",
        "%t",
        "-geometry",
        f"{args.tile}+6+6",
        "-tile",
        f"{args.cols}x",
        *[str(p) for p in pngs],
        str(out),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0:
        print(f"ERROR creating contact sheet: {res.stderr.strip()}", file=sys.stderr)
        return res.returncode
    print(f"CONTACT SHEET: {out} ({len(pngs)} sprites)")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="ImageMagick icon builder & texture audit helper"
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_ico = sub.add_parser("build-ico", help="Build multi-size Windows .ico")
    p_ico.add_argument("--src", default="icon.svg")
    p_ico.add_argument("--out", default="assets/icons/deus_app.ico")
    p_ico.add_argument("--force", action="store_true")
    p_ico.set_defaults(func=cmd_build_ico)

    p_audit = sub.add_parser("audit", help="Audit texture dimensions and alpha")
    p_audit.add_argument("--dir", default="assets/processed")
    p_audit.add_argument("--max-dim", type=int, default=1024)
    p_audit.set_defaults(func=cmd_audit)

    p_sheet = sub.add_parser("contact-sheet", help="Build contact sheet via montage")
    p_sheet.add_argument("--dir", required=True)
    p_sheet.add_argument("--out", required=True)
    p_sheet.add_argument("--tile", default="128x128")
    p_sheet.add_argument("--cols", type=int, default=6)
    p_sheet.add_argument("--force", action="store_true")
    p_sheet.set_defaults(func=cmd_contact_sheet)
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
