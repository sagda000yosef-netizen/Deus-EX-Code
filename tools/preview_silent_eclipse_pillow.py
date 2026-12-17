"""Generate a procedural Silent Eclipse preview with Pillow."""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parent.parent
OUTPUT_DIR = ROOT / "assets" / "originals" / "scenarios" / "silent_eclipse"
OUTPUT_PATH = OUTPUT_DIR / "preview_silent_eclipse_pillow.png"

WIDTH = 1536
HEIGHT = 1024
random.seed(2219)


def hex_rgba(value: str, alpha: int = 255) -> tuple[int, int, int, int]:
    value = value.lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), alpha


def hexagon_points(cx: int, cy: int, radius: int, rotation: float = 0.0) -> list[tuple[int, int]]:
    points: list[tuple[int, int]] = []
    for index in range(6):
        angle = rotation + (index * math.tau / 6)
        points.append((
            int(cx + radius * math.cos(angle)),
            int(cy + radius * math.sin(angle)),
        ))
    return points


def draw_extended_battlefield() -> Image.Image:
    image = Image.new("RGBA", (WIDTH, HEIGHT), hex_rgba("#050918"))
    draw = ImageDraw.Draw(image, "RGBA")

    for y in range(HEIGHT):
        t = y / max(1, HEIGHT - 1)
        base = (
            int(5 + 9 * t),
            int(9 + 15 * t),
            int(24 + 25 * t),
            255,
        )
        draw.line((0, y, WIDTH, y), fill=base)

    glow = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow, "RGBA")
    glow_draw.ellipse((330, -420, 1320, 330), fill=(28, 206, 255, 70))
    glow_draw.ellipse((590, -300, 1120, 140), fill=(255, 255, 235, 150))
    glow = glow.filter(ImageFilter.GaussianBlur(95))
    image.alpha_composite(glow)

    draw = ImageDraw.Draw(image, "RGBA")
    moon_center = (1040, 265)
    moon_radius = 270
    draw.ellipse(
        (
            moon_center[0] - moon_radius,
            moon_center[1] - moon_radius,
            moon_center[0] + moon_radius,
            moon_center[1] + moon_radius,
        ),
        fill=(2, 5, 16, 255),
        outline=(155, 236, 255, 120),
        width=7,
    )

    for radius in range(moon_radius - 8, moon_radius - 55, -10):
        draw.arc(
            (
                moon_center[0] - radius,
                moon_center[1] - radius,
                moon_center[0] + radius,
                moon_center[1] + radius,
            ),
            200,
            338,
            fill=(95, 220, 255, 35),
            width=3,
        )

    horizon = 520
    draw.polygon(
        [
            (0, horizon + 20),
            (180, 470),
            (310, 500),
            (470, 430),
            (650, 490),
            (820, 440),
            (1030, 500),
            (1210, 455),
            (1536, 520),
            (1536, 720),
            (0, 720),
        ],
        fill=(8, 18, 43, 255),
    )

    for y in range(520, 1024, 46):
        alpha = 70 if y < 650 else 45
        draw.line((0, y, WIDTH, y), fill=(78, 145, 190, alpha), width=2)
    for x in range(-100, WIDTH + 100, 90):
        draw.line((x, 520, x + 220, 1024), fill=(75, 145, 180, 38), width=2)
        draw.line((x, 1024, x + 220, 520), fill=(75, 145, 180, 24), width=2)

    ground_top = 600
    draw.polygon(
        [
            (0, 610),
            (250, 560),
            (500, 590),
            (790, 550),
            (1040, 610),
            (1280, 570),
            (1536, 625),
            (1536, 1024),
            (0, 1024),
        ],
        fill=(11, 28, 49, 255),
    )

    draw.polygon(
        [(0, 690), (350, 650), (760, 670), (1120, 625), (1536, 650),
         (1536, 780), (1120, 810), (760, 770), (350, 795), (0, 760)],
        fill=(17, 44, 68, 255),
        outline=(80, 210, 240, 110),
    )

    central_lane = [(70, 720), (430, 690), (780, 710), (1140, 670), (1460, 700)]
    draw.line(central_lane, fill=(39, 175, 225, 170), width=9, joint="curve")
    for segment in range(len(central_lane) - 1):
        x1, y1 = central_lane[segment]
        x2, y2 = central_lane[segment + 1]
        for i in range(1, 5):
            t = i / 5
            cx = int(x1 + (x2 - x1) * t)
            cy = int(y1 + (y2 - y1) * t)
            draw.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill=(180, 245, 255, 220))

    node_positions = [(320, 680), (760, 650), (1190, 660)]
    for index, (cx, cy) in enumerate(node_positions, start=1):
        glow_radius = 70
        for radius in range(glow_radius, 25, -8):
            alpha = int(15 + (glow_radius - radius) * 0.12)
            draw.ellipse(
                (cx - radius, cy - radius, cx + radius, cy + radius),
                outline=(90, 180, 255, alpha),
                width=3,
            )
        draw.polygon(
            hexagon_points(cx, cy, 32, math.radians(30)),
            fill=(8, 34, 58, 255),
            outline=(116, 224, 255, 255),
        )
        draw.polygon(
            hexagon_points(cx, cy, 15, math.radians(30)),
            fill=(95, 210, 255, 255),
            outline=(230, 252, 255, 255),
        )
        draw.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=(255, 255, 255, 255))

    for _ in range(38):
        cx = random.randint(20, WIDTH - 20)
        cy = random.randint(560, 920)
        radius = random.randint(2, 7)
        color = random.choice([
            (115, 210, 255, 90),
            (177, 137, 255, 70),
            (235, 244, 255, 90),
        ])
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=color)

    for cx in (180, 510, 910, 1320):
        draw.polygon(
            [(cx - 42, 810), (cx, 744), (cx + 42, 810), (cx + 54, 865),
             (cx - 54, 865)],
            fill=(22, 39, 62, 255),
            outline=(104, 177, 211, 130),
        )

    return image


def main() -> int:
    image = draw_extended_battlefield()
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    if OUTPUT_PATH.exists():
        raise FileExistsError(f"Refusing to overwrite existing preview: {OUTPUT_PATH}")
    image.save(OUTPUT_PATH, "PNG")
    print(f"SAVED {OUTPUT_PATH} ({OUTPUT_PATH.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
