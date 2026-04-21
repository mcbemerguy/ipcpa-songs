from __future__ import annotations

import argparse
import colorsys
from collections import deque
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

CENTER_X = 800
CENTER_Y = 750
RADIUS = 606
SYMBOL_RADIUS_RATIO = 0.693
TRANSPARENCY_THRESHOLD = 8
CIRCLE_MASK_INSET = 3
MASK_SUPERSAMPLE = 8
BACKGROUND_LIGHT = (242, 234, 203, 255)
BACKGROUND_DARK = (42, 60, 44, 255)
FOREGROUND_UPPER = (202, 129, 63, 255)
FOREGROUND_LOWER = (51, 125, 55, 255)
FOREGROUND_OUTLINE = (52, 68, 40, 255)
ANDROID_FOREGROUND_SIZE = 432
SPLASH_SAFE_PADDING = 170
LEGACY_SIZES = {
    'mipmap-mdpi/ic_launcher.png': 48,
    'mipmap-hdpi/ic_launcher.png': 72,
    'mipmap-xhdpi/ic_launcher.png': 96,
    'mipmap-xxhdpi/ic_launcher.png': 144,
    'mipmap-xxxhdpi/ic_launcher.png': 192,
}
SPLASH_SIZES = {
    'drawable-mdpi/launch_logo.png': 200,
    'drawable-hdpi/launch_logo.png': 300,
    'drawable-xhdpi/launch_logo.png': 400,
    'drawable-xxhdpi/launch_logo.png': 600,
    'drawable-xxxhdpi/launch_logo.png': 800,
}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument('input')
    parser.add_argument('--branding-dir', default='branding')
    parser.add_argument('--android-res-dir', default='android/app/src/main/res')
    parser.add_argument('--center-x', type=float, default=CENTER_X)
    parser.add_argument('--center-y', type=float, default=CENTER_Y)
    parser.add_argument('--radius', type=float, default=RADIUS)
    return parser.parse_args()


def crop_circle(image: Image.Image, center_x: float, center_y: float, radius: float) -> Image.Image:
    left = round(center_x - radius)
    top = round(center_y - radius)
    right = round(center_x + radius)
    bottom = round(center_y + radius)
    cropped = image.crop((left, top, right, bottom)).convert('RGBA')
    mask = Image.new('L', cropped.size, 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse((0, 0, cropped.size[0] - 1, cropped.size[1] - 1), fill=255)
    cropped.putalpha(mask)
    return cropped


def has_transparent_padding(image: Image.Image) -> bool:
    alpha = image.getchannel('A').point(lambda value: 255 if value > TRANSPARENCY_THRESHOLD else 0)
    bbox = alpha.getbbox()
    return bbox is not None and bbox != (0, 0, image.size[0], image.size[1])


def crop_to_alpha_square(image: Image.Image) -> Image.Image:
    alpha = image.getchannel('A').point(lambda value: 255 if value > TRANSPARENCY_THRESHOLD else 0)
    bbox = alpha.getbbox()
    if bbox is None:
        raise ValueError('No visible pixels found in branding source image.')

    left, top, right, bottom = bbox
    width = right - left
    height = bottom - top
    side = max(width, height)
    center_x = (left + right) / 2
    center_y = (top + bottom) / 2

    crop_left = round(center_x - side / 2)
    crop_top = round(center_y - side / 2)
    crop_right = crop_left + side
    crop_bottom = crop_top + side

    if crop_left < 0:
        crop_right -= crop_left
        crop_left = 0
    if crop_top < 0:
        crop_bottom -= crop_top
        crop_top = 0
    if crop_right > image.size[0]:
        shift = crop_right - image.size[0]
        crop_left -= shift
        crop_right = image.size[0]
    if crop_bottom > image.size[1]:
        shift = crop_bottom - image.size[1]
        crop_top -= shift
        crop_bottom = image.size[1]

    return image.crop((crop_left, crop_top, crop_right, crop_bottom))


def make_circle_mask(size: int, inset: int = 0) -> Image.Image:
    scaled_size = size * MASK_SUPERSAMPLE
    scaled_inset = inset * MASK_SUPERSAMPLE
    mask = Image.new('L', (scaled_size, scaled_size), 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse(
        (scaled_inset, scaled_inset, scaled_size - scaled_inset - 1, scaled_size - scaled_inset - 1),
        fill=255,
    )
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def normalize_circle_source(image: Image.Image) -> Image.Image:
    square = crop_to_alpha_square(image).convert('RGBA')
    mask = make_circle_mask(square.size[0], inset=CIRCLE_MASK_INSET)
    alpha = ImageChops.multiply(square.getchannel('A'), mask)
    square.putalpha(alpha)
    return square


def is_symbol_pixel(pixel: tuple[int, int, int, int]) -> bool:
    r, g, b, a = pixel
    if a == 0:
        return False
    hue, saturation, value = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    degrees = hue * 360
    return (
        75 <= degrees <= 160 and saturation >= 0.18 and value >= 0.16
    ) or (
        8 <= degrees <= 40 and saturation >= 0.26 and value >= 0.30 and r >= g * 1.02
    )


def fill_mask_holes(mask: Image.Image, max_area: int | None = None) -> Image.Image:
    width, height = mask.size
    pixels = mask.load()
    reachable = [[False] * width for _ in range(height)]
    queue: deque[tuple[int, int]] = deque()

    for x in range(width):
        for y in (0, height - 1):
            if pixels[x, y] == 0 and not reachable[y][x]:
                reachable[y][x] = True
                queue.append((x, y))
    for y in range(height):
        for x in (0, width - 1):
            if pixels[x, y] == 0 and not reachable[y][x]:
                reachable[y][x] = True
                queue.append((x, y))

    while queue:
        x, y = queue.popleft()
        for next_x, next_y in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= next_x < width and 0 <= next_y < height:
                if pixels[next_x, next_y] == 0 and not reachable[next_y][next_x]:
                    reachable[next_y][next_x] = True
                    queue.append((next_x, next_y))

    seen = [[False] * width for _ in range(height)]
    for y in range(height):
        for x in range(width):
            if pixels[x, y] != 0 or reachable[y][x] or seen[y][x]:
                continue
            component: list[tuple[int, int]] = []
            queue.append((x, y))
            seen[y][x] = True
            while queue:
                current_x, current_y = queue.popleft()
                component.append((current_x, current_y))
                for next_x, next_y in (
                    (current_x + 1, current_y),
                    (current_x - 1, current_y),
                    (current_x, current_y + 1),
                    (current_x, current_y - 1),
                ):
                    if 0 <= next_x < width and 0 <= next_y < height:
                        if (
                            pixels[next_x, next_y] == 0
                            and not reachable[next_y][next_x]
                            and not seen[next_y][next_x]
                        ):
                            seen[next_y][next_x] = True
                            queue.append((next_x, next_y))
            if max_area is None or len(component) <= max_area:
                for fill_x, fill_y in component:
                    pixels[fill_x, fill_y] = 255

    return mask


def extract_symbol(circle: Image.Image) -> Image.Image:
    width, height = circle.size
    center_x = width / 2
    center_y = height / 2
    symbol_radius = circle.size[0] * SYMBOL_RADIUS_RATIO / 2
    mask = Image.new('L', circle.size, 0)
    mask_pixels = mask.load()

    for y in range(height):
        for x in range(width):
            dx = x - center_x
            dy = y - center_y
            if dx * dx + dy * dy > symbol_radius * symbol_radius:
                continue
            if is_symbol_pixel(circle.getpixel((x, y))):
                mask_pixels[x, y] = 255

    mask = mask.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(3))
    mask = fill_mask_holes(mask).filter(ImageFilter.GaussianBlur(1.2))
    symbol = circle.copy()
    symbol.putalpha(mask)
    return symbol


def stylize_foreground(image: Image.Image) -> Image.Image:
    alpha = image.getchannel('A').point(lambda value: 255 if value >= 48 else 0)
    alpha = alpha.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(5))
    alpha = fill_mask_holes(alpha, max_area=12000).filter(ImageFilter.GaussianBlur(1.0))

    width, height = image.size
    result = Image.new('RGBA', image.size, (0, 0, 0, 0))
    alpha_pixels = alpha.load()
    source_pixels = image.load()
    result_pixels = result.load()

    for y in range(height):
        for x in range(width):
            current_alpha = alpha_pixels[x, y]
            if current_alpha == 0:
                continue
            red, green, blue, _ = source_pixels[x, y]
            hue, saturation, value = colorsys.rgb_to_hsv(red / 255, green / 255, blue / 255)
            degrees = hue * 360
            if 8 <= degrees <= 40 and saturation >= 0.18 and value >= 0.25 and red >= green * 0.95:
                color = FOREGROUND_UPPER
            elif 75 <= degrees <= 160 and saturation >= 0.10:
                color = FOREGROUND_LOWER
            else:
                color = FOREGROUND_UPPER if y < height * 0.45 else FOREGROUND_LOWER
            result_pixels[x, y] = (*color[:3], current_alpha)

    expanded_alpha = alpha.filter(ImageFilter.MaxFilter(7))
    outline = Image.new('RGBA', image.size, (0, 0, 0, 0))
    expanded_pixels = expanded_alpha.load()
    outline_pixels = outline.load()
    for y in range(height):
        for x in range(width):
            expanded_value = expanded_pixels[x, y]
            base_value = alpha_pixels[x, y]
            if expanded_value and not base_value:
                outline_pixels[x, y] = (*FOREGROUND_OUTLINE[:3], min(200, expanded_value))

    outline.alpha_composite(result)
    return outline


def fit_to_square(image: Image.Image, size: int, padding: int) -> Image.Image:
    bbox = image.getchannel('A').getbbox()
    if bbox is None:
        raise ValueError('No opaque pixels found in branding symbol extraction.')
    cropped = image.crop(bbox)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    cropped.thumbnail((size - padding * 2, size - padding * 2), Image.Resampling.LANCZOS)
    offset = ((size - cropped.size[0]) // 2, (size - cropped.size[1]) // 2)
    canvas.alpha_composite(cropped, offset)
    return canvas


def make_monochrome(image: Image.Image, color: tuple[int, int, int, int]) -> Image.Image:
    monochrome = Image.new('RGBA', image.size, color)
    monochrome.putalpha(image.getchannel('A'))
    return monochrome


def make_background(size: int, color: tuple[int, int, int, int]) -> Image.Image:
    return Image.new('RGBA', (size, size), color)


def compose_icon(background: Image.Image, foreground: Image.Image) -> Image.Image:
    icon = background.copy()
    icon.alpha_composite(foreground)
    return icon


def save_png(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


def write_android_xml(android_res_dir: Path) -> None:
    colors_xml = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#F2EACB</color>
</resources>
'''
    launcher_xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
'''
    values_path = android_res_dir / 'values' / 'ic_launcher_colors.xml'
    anydpi_path = android_res_dir / 'mipmap-anydpi-v26'
    values_path.parent.mkdir(parents=True, exist_ok=True)
    anydpi_path.mkdir(parents=True, exist_ok=True)
    values_path.write_text(colors_xml)
    (anydpi_path / 'ic_launcher.xml').write_text(launcher_xml)
    (anydpi_path / 'ic_launcher_round.xml').write_text(launcher_xml)


def main() -> int:
    args = parse_args()
    input_path = Path(args.input)
    branding_dir = Path(args.branding_dir)
    android_res_dir = Path(args.android_res_dir)

    source = Image.open(input_path).convert('RGBA')
    circle = normalize_circle_source(source) if has_transparent_padding(source) else crop_circle(source, args.center_x, args.center_y, args.radius)
    symbol = extract_symbol(circle)

    logo_circle = fit_to_square(circle, size=1024, padding=0)
    raw_foreground = fit_to_square(symbol, size=1024, padding=120)
    logo_foreground = stylize_foreground(raw_foreground)
    logo_monochrome = make_monochrome(logo_foreground, (255, 255, 255, 255))
    background_light = make_background(1024, BACKGROUND_LIGHT)
    background_dark = make_background(1024, BACKGROUND_DARK)
    launcher_preview = compose_icon(background_light, logo_foreground)
    launcher_preview_dark = compose_icon(background_dark, logo_foreground)
    monochrome_preview = compose_icon(background_dark, logo_monochrome)
    play_store_icon = launcher_preview.resize((512, 512), Image.Resampling.LANCZOS)

    save_png(logo_circle, branding_dir / 'logo_circle.png')
    save_png(logo_foreground, branding_dir / 'logo_tree_foreground.png')
    save_png(logo_monochrome, branding_dir / 'logo_tree_monochrome.png')
    save_png(background_light, branding_dir / 'icon_background_light.png')
    save_png(background_dark, branding_dir / 'icon_background_dark.png')
    save_png(launcher_preview, branding_dir / 'launcher_icon_preview.png')
    save_png(launcher_preview_dark, branding_dir / 'launcher_icon_preview_dark.png')
    save_png(monochrome_preview, branding_dir / 'logo_tree_monochrome_preview.png')
    save_png(play_store_icon, branding_dir / 'play_store_icon_512.png')

    android_foreground = logo_foreground.resize((ANDROID_FOREGROUND_SIZE, ANDROID_FOREGROUND_SIZE), Image.Resampling.LANCZOS)
    android_monochrome = logo_monochrome.resize((ANDROID_FOREGROUND_SIZE, ANDROID_FOREGROUND_SIZE), Image.Resampling.LANCZOS)
    splash_logo = fit_to_square(logo_circle, size=1024, padding=SPLASH_SAFE_PADDING)
    save_png(android_foreground, android_res_dir / 'drawable' / 'ic_launcher_foreground.png')
    save_png(android_monochrome, android_res_dir / 'drawable' / 'ic_launcher_monochrome.png')

    for relative_path, size in LEGACY_SIZES.items():
        output = launcher_preview.resize((size, size), Image.Resampling.LANCZOS)
        save_png(output, android_res_dir / relative_path)

    for relative_path, size in SPLASH_SIZES.items():
        output = splash_logo.resize((size, size), Image.Resampling.LANCZOS)
        save_png(output, android_res_dir / relative_path)

    write_android_xml(android_res_dir)

    print(f'Saved branding assets to {branding_dir}')
    print(f'Updated Android launcher assets in {android_res_dir}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
