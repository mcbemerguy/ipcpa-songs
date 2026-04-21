from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("input")
    parser.add_argument("output", nargs="?", default="branding/logo_circle.png")
    parser.add_argument("--center-x", type=float, default=800)
    parser.add_argument("--center-y", type=float, default=750)
    parser.add_argument("--radius", type=float, default=606)
    parser.add_argument("--padding", type=int, default=0)
    return parser.parse_args()


def build_circle_mask(size: int, padding: int) -> Image.Image:
    scale = 4
    mask = Image.new("L", (size * scale, size * scale), 0)
    draw = ImageDraw.Draw(mask)
    inset = padding * scale
    draw.ellipse((inset, inset, size * scale - inset - 1, size * scale - inset - 1), fill=255)
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def main() -> int:
    args = parse_args()
    input_path = Path(args.input)
    output_path = Path(args.output)

    image = Image.open(input_path).convert("RGBA")

    left = round(args.center_x - args.radius)
    top = round(args.center_y - args.radius)
    right = round(args.center_x + args.radius)
    bottom = round(args.center_y + args.radius)

    cropped = image.crop((left, top, right, bottom))
    size = cropped.size[0]
    mask = build_circle_mask(size=size, padding=args.padding)
    cropped.putalpha(mask)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    cropped.save(output_path)

    print(f"Saved {output_path} ({cropped.size[0]}x{cropped.size[1]})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
