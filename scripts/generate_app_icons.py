import os
from PIL import Image, ImageDraw


def _cubic_bezier(p0, p1, p2, p3, steps=60):
    points = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        x = (u**3) * p0[0] + 3 * (u**2) * t * p1[0] + 3 * u * (t**2) * p2[0] + (t**3) * p3[0]
        y = (u**3) * p0[1] + 3 * (u**2) * t * p1[1] + 3 * u * (t**2) * p2[1] + (t**3) * p3[1]
        points.append((x, y))
    return points


def create_icon(
    size=1024,
    mode='dark',
    rounded=True,
    draw_background=True,
    glyph_scale=1.0,
):
    """Renders the split drop/capsule emblem onto a supersampled canvas."""
    scale = 4
    canvas_size = size * scale

    if mode == 'monochrome':
        bg_color = (0, 0, 0, 0)
        border_color = None
        slate_blue = (255, 255, 255, 255)
        sage_green = (255, 255, 255, 255)
        divide_color = (0, 0, 0, 0)
    elif mode == 'light':
        bg_color = (247, 247, 245, 255)
        border_color = (214, 214, 210, 255)
        slate_blue = (54, 92, 122, 255)
        sage_green = (75, 108, 83, 255)
        divide_color = bg_color
    else:
        bg_color = (13, 13, 13, 255)
        border_color = (46, 46, 46, 255)
        slate_blue = (127, 164, 194, 255)
        sage_green = (145, 168, 150, 255)
        divide_color = bg_color

    img = Image.new('RGBA', (canvas_size, canvas_size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    if draw_background:
        if rounded:
            corner_radius = int(canvas_size * (14.0 / 64.0))
            border_width = max(1, int(canvas_size / 64.0))
            draw.rounded_rectangle(
                [(0, 0), (canvas_size - 1, canvas_size - 1)],
                radius=corner_radius,
                fill=bg_color,
                outline=border_color,
                width=border_width,
            )
        else:
            draw.rectangle(
                [(0, 0), (canvas_size - 1, canvas_size - 1)],
                fill=bg_color,
            )

    def c(x, y):
        cx = 32.0 + (x - 32.0) * glyph_scale
        cy = 32.5 + (y - 32.5) * glyph_scale
        return (cx * canvas_size / 64.0, cy * canvas_size / 64.0)

    # Left: Water teardrop half (matches M31 10 C31 10 14 26 14 38 C14 47.3888 21.6112 55 31 55 V10 Z)
    c1 = _cubic_bezier(c(31, 10), c(31, 10), c(14, 26), c(14, 38))
    c2 = _cubic_bezier(c(14, 38), c(14, 47.3888), c(21.6112, 55), c(31, 55))
    water_poly = c1 + c2[1:] + [c(31, 10)]
    draw.polygon(water_poly, fill=slate_blue)

    # Right: Capsule / Medicine half (top/bottom bands separated when transparent divide)
    top_c1 = _cubic_bezier(c(33, 19), c(33, 14.0294), c(37.0294, 10), c(42, 10))
    top_c2 = _cubic_bezier(c(42, 10), c(46.9706, 10), c(51, 14.0294), c(51, 19))
    bot_c1 = _cubic_bezier(c(51, 46), c(51, 50.9706), c(46.9706, 55), c(42, 55))
    bot_c2 = _cubic_bezier(c(42, 55), c(37.0294, 55), c(33, 50.9706), c(33, 46))

    if mode == 'monochrome' or not draw_background:
        upper_poly = top_c1 + top_c2[1:] + [c(51, 31.75), c(33, 31.75), c(33, 19)]
        lower_poly = [c(33, 33.25), c(51, 33.25), c(51, 46)] + bot_c1[1:] + bot_c2[1:] + [c(33, 33.25)]
        draw.polygon(upper_poly, fill=sage_green)
        draw.polygon(lower_poly, fill=sage_green)
    else:
        capsule_poly = top_c1 + top_c2[1:] + [c(51, 46)] + bot_c1[1:] + bot_c2[1:] + [c(33, 19)]
        draw.polygon(capsule_poly, fill=sage_green)
        div_w = max(2, int(round(canvas_size * (2.0 / 64.0) * glyph_scale)))
        draw.line([c(32, 8), c(32, 56)], fill=divide_color, width=div_w)
        cap_div_w = max(2, int(round(canvas_size * (1.5 / 64.0) * glyph_scale)))
        draw.line([c(33, 32.5), c(51, 32.5)], fill=divide_color, width=cap_div_w)

    return img.resize((size, size), Image.Resampling.LANCZOS)


def _save_png(image, path, size, opaque=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    resized = image if image.size == (size, size) else image.resize((size, size), Image.Resampling.LANCZOS)
    if opaque:
        bg = Image.new('RGB', (size, size), (13, 13, 13))
        if resized.mode == 'RGBA':
            bg.paste(resized, mask=resized.split()[3])
        else:
            bg.paste(resized)
        bg.save(path, 'PNG')
    else:
        resized.save(path, 'PNG')


def main():
    os.makedirs('assets/icons', exist_ok=True)

    print("Generating master dark, light, adaptive, and monochrome icons...")
    master_dark = create_icon(1024, mode='dark', rounded=True, draw_background=True, glyph_scale=1.0)
    master_dark.save('assets/icons/app_icon.png', 'PNG')

    master_light = create_icon(1024, mode='light', rounded=True, draw_background=True, glyph_scale=1.0)
    master_light.save('assets/icons/app_icon_light.png', 'PNG')

    master_opaque = create_icon(1024, mode='dark', rounded=False, draw_background=True, glyph_scale=0.86)
    master_adaptive_fg = create_icon(432, mode='dark', rounded=False, draw_background=False, glyph_scale=0.68)
    master_adaptive_mono = create_icon(432, mode='monochrome', rounded=False, draw_background=False, glyph_scale=0.68)

    # 1. Android Legacy Mipmaps & Adaptive Layers
    android_legacy = {
        'android/app/src/main/res/mipmap-mdpi/ic_launcher.png': 48,
        'android/app/src/main/res/mipmap-hdpi/ic_launcher.png': 72,
        'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png': 96,
        'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png': 144,
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': 192,
    }
    for path, size in android_legacy.items():
        _save_png(master_dark, path, size)

    _save_png(master_adaptive_fg, 'android/app/src/main/res/drawable-nodpi/ic_launcher_foreground.png', 432)
    _save_png(master_adaptive_mono, 'android/app/src/main/res/drawable-nodpi/ic_launcher_monochrome.png', 432)

    # 2. All 15 iOS AppIcon PNGs (opaque RGB required by App Store Connect)
    ios_targets = {
        'Icon-App-20x20@1x.png': 20,
        'Icon-App-20x20@2x.png': 40,
        'Icon-App-20x20@3x.png': 60,
        'Icon-App-29x29@1x.png': 29,
        'Icon-App-29x29@2x.png': 58,
        'Icon-App-29x29@3x.png': 87,
        'Icon-App-40x40@1x.png': 40,
        'Icon-App-40x40@2x.png': 80,
        'Icon-App-40x40@3x.png': 120,
        'Icon-App-60x60@2x.png': 120,
        'Icon-App-60x60@3x.png': 180,
        'Icon-App-76x76@1x.png': 76,
        'Icon-App-76x76@2x.png': 152,
        'Icon-App-83.5x83.5@2x.png': 167,
        'Icon-App-1024x1024@1x.png': 1024,
    }
    for filename, size in ios_targets.items():
        _save_png(
            master_opaque,
            f'ios/Runner/Assets.xcassets/AppIcon.appiconset/{filename}',
            size,
            opaque=True,
        )

    # 3. All 7 macOS AppIcon PNGs (rounded RGBA with subtle outer margin)
    master_macos = create_icon(1024, mode='dark', rounded=True, draw_background=True, glyph_scale=0.92)
    macos_targets = {
        'app_icon_16.png': 16,
        'app_icon_32.png': 32,
        'app_icon_64.png': 64,
        'app_icon_128.png': 128,
        'app_icon_256.png': 256,
        'app_icon_512.png': 512,
        'app_icon_1024.png': 1024,
    }
    for filename, size in macos_targets.items():
        _save_png(
            master_macos,
            f'macos/Runner/Assets.xcassets/AppIcon.appiconset/{filename}',
            size,
        )

    # 4. Windows multi-size ICO
    os.makedirs('windows/runner/resources', exist_ok=True)
    master_dark.save(
        'windows/runner/resources/app_icon.ico',
        format='ICO',
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )

    # 5. Web & Cloudflare Pages Favicons / Maskable Icons
    _save_png(master_dark, 'web/favicon.png', 64)
    _save_png(master_dark, 'web/icons/Icon-192.png', 192)
    _save_png(master_dark, 'web/icons/Icon-512.png', 512)
    _save_png(master_opaque, 'web/icons/Icon-maskable-192.png', 192, opaque=True)
    _save_png(master_opaque, 'web/icons/Icon-maskable-512.png', 512, opaque=True)
    _save_png(master_dark, 'deploy/cloudflare-pages/favicon.png', 64)

    # 6. Vector SVG Assets (exact shared geometry and <mask> cutout for monochrome)
    svg_dark = '''<svg width="512" height="512" viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect width="64" height="64" rx="14" fill="#0D0D0D"/>
  <rect x="0.5" y="0.5" width="63" height="63" rx="13.5" stroke="#2E2E2E" stroke-width="1"/>
  <path d="M31 10C31 10 14 26 14 38C14 47.3888 21.6112 55 31 55V10Z" fill="#7FA4C2"/>
  <line stroke="#0D0D0D" stroke-width="2" x1="32" x2="32" y1="8" y2="56"/>
  <path d="M33 19C33 14.0294 37.0294 10 42 10C46.9706 10 51 14.0294 51 19V46C51 50.9706 46.9706 55 42 55C37.0294 55 33 50.9706 33 46V19Z" fill="#91A896"/>
  <line stroke="#0D0D0D" stroke-width="1.5" x1="33" x2="51" y1="32.5" y2="32.5"/>
</svg>'''
    with open('assets/icons/app_icon.svg', 'w') as f:
        f.write(svg_dark)

    svg_light = '''<svg width="512" height="512" viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect width="64" height="64" rx="14" fill="#F7F7F5"/>
  <rect x="0.5" y="0.5" width="63" height="63" rx="13.5" stroke="#D6D6D2" stroke-width="1"/>
  <path d="M31 10C31 10 14 26 14 38C14 47.3888 21.6112 55 31 55V10Z" fill="#365C7A"/>
  <line stroke="#F7F7F5" stroke-width="2" x1="32" x2="32" y1="8" y2="56"/>
  <path d="M33 19C33 14.0294 37.0294 10 42 10C46.9706 10 51 14.0294 51 19V46C51 50.9706 46.9706 55 42 55C37.0294 55 33 50.9706 33 46V19Z" fill="#4B6C53"/>
  <line stroke="#F7F7F5" stroke-width="1.5" x1="33" x2="51" y1="32.5" y2="32.5"/>
</svg>'''
    with open('assets/icons/app_icon_light.svg', 'w') as f:
        f.write(svg_light)

    svg_monochrome = '''<svg width="512" height="512" viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <mask id="cutouts">
      <rect width="64" height="64" fill="white"/>
      <line x1="32" x2="32" y1="8" y2="56" stroke="black" stroke-width="2"/>
      <line x1="33" x2="51" y1="32.5" y2="32.5" stroke="black" stroke-width="1.5"/>
    </mask>
  </defs>
  <g mask="url(#cutouts)">
    <path d="M31 10C31 10 14 26 14 38C14 47.3888 21.6112 55 31 55V10Z" fill="currentColor"/>
    <path d="M33 19C33 14.0294 37.0294 10 42 10C46.9706 10 51 14.0294 51 19V46C51 50.9706 46.9706 55 42 55C37.0294 55 33 50.9706 33 46V19Z" fill="currentColor"/>
  </g>
</svg>'''
    with open('assets/icons/app_icon_monochrome.svg', 'w') as f:
        f.write(svg_monochrome)

    print("All app icon assets generated successfully!")


if __name__ == '__main__':
    main()
