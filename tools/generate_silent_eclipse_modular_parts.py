"""Generate geometrically modular DEUS castle and wall parts with Pillow."""

from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parent.parent
ORIGINAL_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse" / "modular_parts"
PREVIEW_PATH = ORIGINAL_DIR / "preview_modular_castle.png"

SIZE = 256
CYAN = (48, 197, 255, 255)
CYAN_DARK = (20, 91, 178, 255)
BLUE = (24, 76, 142, 255)
STEEL = (198, 211, 224, 255)
STEEL_DARK = (72, 88, 112, 255)
NAVY = (14, 31, 52, 255)
AMBER = (255, 195, 62, 255)


def poly(draw: ImageDraw.ImageDraw, points: list[tuple[int, int]], fill: tuple[int, int, int, int],
         outline: tuple[int, int, int, int] = STEEL_DARK, width: int = 3) -> None:
    draw.polygon(points, fill=fill)
    draw.line(points + [points[0]], fill=outline, width=width, joint="curve")


def draw_shadow(image: Image.Image, box: tuple[int, int, int, int]) -> None:
    shadow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.ellipse(box, fill=(0, 0, 12, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(9))
    image.alpha_composite(shadow)


def add_glow(image: Image.Image, points: list[tuple[int, int]], color: tuple[int, int, int, int]) -> None:
    glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    for cx, cy in points:
        glow_draw.ellipse((cx - 9, cy - 9, cx + 9, cy + 9), fill=color)
    glow = glow.filter(ImageFilter.GaussianBlur(7))
    image.alpha_composite(glow)


def wall_part() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_shadow(image, (22, 181, 234, 226))
    draw = ImageDraw.Draw(image, "RGBA")

    poly(draw, [(22, 145), (128, 92), (234, 145), (128, 198)], NAVY)
    poly(draw, [(22, 145), (128, 198), (128, 224), (22, 171)], STEEL_DARK)
    poly(draw, [(128, 198), (234, 145), (234, 171), (128, 224)], STEEL_DARK)

    poly(draw, [(40, 98), (128, 54), (216, 98), (216, 145), (128, 190), (40, 145)], STEEL)
    poly(draw, [(40, 98), (128, 54), (128, 92), (40, 136)], (142, 159, 178, 255))
    poly(draw, [(128, 92), (216, 98), (216, 145), (128, 190)], BLUE)

    for cx in (56, 128, 200):
        cy = int(125 - abs(cx - 128) * 0.10)
        poly(draw, [(cx - 12, cy - 30), (cx, cy - 37), (cx + 12, cy - 30),
                    (cx + 12, cy - 8), (cx, cy - 1), (cx - 12, cy - 8)], STEEL_DARK)
        draw.rectangle((cx - 5, cy - 27, cx + 5, cy - 10), fill=CYAN_DARK)

    draw.line((58, 145, 128, 179, 198, 145), fill=CYAN, width=5)
    return image


def corner_part() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_shadow(image, (28, 180, 228, 230))
    draw = ImageDraw.Draw(image, "RGBA")

    poly(draw, [(32, 150), (128, 101), (224, 150), (128, 207)], NAVY)
    poly(draw, [(48, 112), (128, 72), (208, 112), (208, 166), (128, 206), (48, 166)], STEEL)
    poly(draw, [(48, 112), (128, 72), (128, 112), (48, 152)], (155, 172, 190, 255))
    poly(draw, [(128, 112), (208, 112), (208, 166), (128, 206)], BLUE)

    poly(draw, [(128, 96), (182, 124), (182, 158), (128, 186), (74, 158), (74, 124)], STEEL_DARK)
    poly(draw, [(128, 96), (182, 124), (128, 152), (74, 124)], STEEL)
    poly(draw, [(128, 152), (182, 124), (182, 158), (128, 186)], BLUE)
    poly(draw, [(128, 152), (74, 124), (74, 158), (128, 186)], (108, 128, 149, 255))
    draw.rectangle((123, 112, 133, 173), fill=CYAN_DARK)
    draw.line((128, 112, 128, 173), fill=CYAN, width=4)
    return image


def tower_part() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_shadow(image, (54, 188, 202, 236))
    draw = ImageDraw.Draw(image, "RGBA")

    poly(draw, [(52, 162), (128, 122), (204, 162), (128, 202)], NAVY)
    poly(draw, [(68, 128), (128, 96), (188, 128), (188, 174), (128, 205), (68, 174)], STEEL)
    poly(draw, [(68, 128), (128, 96), (128, 142), (68, 174)], (151, 169, 188, 255))
    poly(draw, [(128, 142), (188, 128), (188, 174), (128, 205)], BLUE)

    poly(draw, [(86, 75), (128, 54), (170, 75), (170, 118), (128, 141), (86, 118)], STEEL)
    poly(draw, [(86, 75), (128, 54), (128, 95), (86, 116)], (174, 190, 205, 255))
    poly(draw, [(128, 95), (170, 75), (170, 118), (128, 141)], BLUE)
    draw.rectangle((112, 65, 144, 76), fill=NAVY)
    poly(draw, [(112, 65), (128, 57), (144, 65), (128, 73)], CYAN_DARK)

    draw.line((128, 57, 128, 24), fill=STEEL_DARK, width=4)
    draw.line((128, 24, 128, 47), fill=CYAN, width=3)
    draw.ellipse((124, 20, 132, 28), fill=(240, 252, 255, 255))

    for cx in (90, 166):
        draw.rectangle((cx - 7, 106, cx + 7, 118), fill=CYAN_DARK)
        draw.rectangle((cx - 4, 108, cx + 4, 115), fill=CYAN)
    add_glow(image, [(128, 24), (128, 112)], (45, 198, 255, 90))
    return image


def gate_part() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_shadow(image, (18, 184, 238, 232))
    draw = ImageDraw.Draw(image, "RGBA")

    poly(draw, [(20, 148), (128, 94), (236, 148), (128, 202)], NAVY)
    poly(draw, [(36, 105), (128, 59), (220, 105), (220, 158), (128, 205), (36, 158)], STEEL)
    poly(draw, [(36, 105), (128, 59), (128, 106), (36, 152)], (152, 169, 188, 255))
    poly(draw, [(128, 106), (220, 105), (220, 158), (128, 205)], BLUE)

    poly(draw, [(70, 103), (128, 74), (186, 103), (186, 176), (128, 205), (70, 176)], STEEL_DARK)
    poly(draw, [(128, 92), (128, 205), (186, 176), (186, 103)], BLUE)
    poly(draw, [(70, 103), (128, 92), (128, 205), (70, 176)], (92, 112, 137, 255))

    draw.line((128, 92, 128, 205), fill=CYAN, width=5)
    for y in (116, 140, 164):
        draw.line((128, y, 186, y - 29), fill=CYAN_DARK, width=4)
    for cx in (78, 178):
        draw.ellipse((cx - 7, 112, cx + 7, 126), fill=CYAN)
    return image


def platform_part() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_shadow(image, (12, 176, 244, 236))
    draw = ImageDraw.Draw(image, "RGBA")

    poly(draw, [(20, 150), (128, 96), (236, 150), (128, 204)], STEEL_DARK)
    poly(draw, [(36, 150), (128, 104), (220, 150), (128, 196)], NAVY)
    draw.line((36, 150, 128, 196, 220, 150), fill=AMBER, width=6)

    for cx, cy in [(128, 150), (80, 174), (176, 174), (128, 126)]:
        draw.ellipse((cx - 10, cy - 10, cx + 10, cy + 10), fill=CYAN_DARK)
        draw.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=CYAN)
    add_glow(image, [(128, 150)], (46, 201, 255, 100))
    return image


def barrier_part() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_shadow(image, (28, 188, 228, 232))
    draw = ImageDraw.Draw(image, "RGBA")

    poly(draw, [(32, 164), (128, 116), (224, 164), (128, 212)], NAVY)
    poly(draw, [(46, 130), (128, 89), (210, 130), (210, 168), (128, 208), (46, 168)], STEEL)
    poly(draw, [(46, 130), (128, 89), (128, 128), (46, 168)], (156, 173, 190, 255))
    poly(draw, [(128, 128), (210, 130), (210, 168), (128, 208)], BLUE)

    for cx in (80, 128, 176):
        draw.rectangle((cx - 8, 146, cx + 8, 158), fill=AMBER)
        draw.line((cx - 8, 158, cx + 8, 158), fill=STEEL_DARK, width=3)
    draw.line((72, 128, 128, 156, 184, 128), fill=CYAN, width=4)
    return image


PARTS = {
    "wall": wall_part,
    "corner": corner_part,
    "tower": tower_part,
    "gate": gate_part,
    "platform": platform_part,
    "barrier": barrier_part,
}


def make_preview(parts: dict[str, Image.Image]) -> Image.Image:
    preview = Image.new("RGBA", (1200, 800), (7, 18, 32, 255))
    draw = ImageDraw.Draw(preview)
    draw.rectangle((0, 0, 1200, 800), fill=(7, 18, 32, 255))
    names = list(parts)

    for index, name in enumerate(names):
        column = index % 3
        row = index // 3
        x = 80 + column * 360
        y = 40 + row * 380
        preview.alpha_composite(parts[name], (x, y))
        draw.text((x + 78, y + 280), name.upper(), fill=(210, 235, 255, 255))

    return preview


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate modular DEUS eclipse castle parts.")
    parser.add_argument("--preview-only", action="store_true")
    args = parser.parse_args()

    ORIGINAL_DIR.mkdir(parents=True, exist_ok=True)
    parts: dict[str, Image.Image] = {}

    for name, generator in PARTS.items():
        output_path = ORIGINAL_DIR / f"deus_{name}_part.png"
        if output_path.exists():
            print(f"SKIP (exists): {output_path}")
            parts[name] = Image.open(output_path).convert("RGBA")
        else:
            image = generator()
            image.save(output_path, "PNG")
            print(f"SAVED {output_path} ({output_path.stat().st_size} bytes)")
            parts[name] = image

    if not PREVIEW_PATH.exists():
        make_preview(parts).save(PREVIEW_PATH, "PNG")
        print(f"SAVED {PREVIEW_PATH} ({PREVIEW_PATH.stat().st_size} bytes)")
    else:
        print(f"SKIP (exists): {PREVIEW_PATH}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
