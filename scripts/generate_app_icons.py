import os
import math
from PIL import Image, ImageDraw, ImagePath

def create_icon(size=1024, mode='dark'):
    # Render at 4x for extreme antialiasing quality
    scale = 4
    canvas_size = size * scale
    
    bg_color = (13, 13, 13, 255) if mode == 'dark' else (232, 232, 230, 255)
    border_color = (38, 38, 38, 255) if mode == 'dark' else (200, 200, 200, 255)
    slate_blue = (112, 147, 176, 255) if mode == 'dark' else (30, 30, 30, 255)
    sage_green = (131, 151, 136, 255) if mode == 'dark' else (70, 70, 70, 255)
    divide_color = (13, 13, 13, 255) if mode == 'dark' else (232, 232, 230, 255)

    img = Image.new('RGBA', (canvas_size, canvas_size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 1. Background rounded rect
    corner_radius = int(canvas_size * 0.22)
    border_width = int(canvas_size * 0.015)
    draw.rounded_rectangle(
        [(0, 0), (canvas_size, canvas_size)],
        radius=corner_radius,
        fill=bg_color,
        outline=border_color,
        width=border_width
    )

    # Coordinates scaled to canvas
    def c(x, y):
        return (x * canvas_size / 64.0, y * canvas_size / 64.0)

    # 2. Left: Water teardrop half in slate blue
    # Path: M31 10 C31 10 14 26 14 38 C14 47.3888 21.6112 55 31 55 V10 Z
    # We approximate cubic bezier curves with poly points
    def cubic_bezier(p0, p1, p2, p3, steps=30):
        points = []
        for i in range(steps + 1):
            t = i / steps
            u = 1 - t
            x = (u**3)*p0[0] + 3*(u**2)*t*p1[0] + 3*u*(t**2)*p2[0] + (t**3)*p3[0]
            y = (u**3)*p0[1] + 3*(u**2)*t*p1[1] + 3*u*(t**2)*p2[1] + (t**3)*p3[1]
            points.append((x, y))
        return points

    # Curve 1: (31, 10) to (14, 38) with handles (31, 10) and (14, 26)
    c1 = cubic_bezier(c(31, 10), c(31, 10), c(14, 26), c(14, 38))
    # Curve 2: (14, 38) to (31, 55) with handles (14, 47.3888) and (21.6112, 55)
    c2 = cubic_bezier(c(14, 38), c(14, 47.3888), c(21.6112, 55), c(31, 55))
    water_poly = c1 + c2[1:] + [c(31, 10)]
    draw.polygon(water_poly, fill=slate_blue)

    # 3. Right: Medicine capsule half in herbal sage
    # M33 19 C33 14.0294 37.0294 10 42 10 C46.9706 10 51 14.0294 51 19 V46 C51 50.9706 46.9706 55 42 55 C37.0294 55 33 50.9706 33 46 V19 Z
    # Top arc from (33, 19) to (51, 19)
    top_c1 = cubic_bezier(c(33, 19), c(33, 14.0294), c(37.0294, 10), c(42, 10))
    top_c2 = cubic_bezier(c(42, 10), c(46.9706, 10), c(51, 14.0294), c(51, 19))
    # Right line to (51, 46)
    # Bottom arc from (51, 46) to (33, 46)
    bot_c1 = cubic_bezier(c(51, 46), c(51, 50.9706), c(46.9706, 55), c(42, 55))
    bot_c2 = cubic_bezier(c(42, 55), c(37.0294, 55), c(33, 50.9706), c(33, 46))
    capsule_poly = top_c1 + top_c2[1:] + [c(51, 46)] + bot_c1[1:] + bot_c2[1:] + [c(33, 19)]
    draw.polygon(capsule_poly, fill=sage_green)

    # 4. Center Hairline Divider
    div_w = int(canvas_size * 0.03)
    p_top = c(32, 8)
    p_bot = c(32, 56)
    draw.line([p_top, p_bot], fill=divide_color, width=div_w)

    # 5. Capsule Horizontal Band Divider
    cap_div_w = int(canvas_size * 0.02)
    p_cap_l = c(33, 32.5)
    p_cap_r = c(51, 32.5)
    draw.line([p_cap_l, p_cap_r], fill=divide_color, width=cap_div_w)

    # Downsample to target size with Lanczos
    return img.resize((size, size), Image.Resampling.LANCZOS)

def main():
    os.makedirs('assets/icons', exist_ok=True)
    
    # 1. Generate master 1024x1024 icon
    print("Generating master 1024x1024 icon...")
    master = create_icon(1024, mode='dark')
    master.save('assets/icons/app_icon.png', 'PNG')

    # 2. Android Mipmap Targets
    android_targets = {
        'android/app/src/main/res/mipmap-mdpi/ic_launcher.png': 48,
        'android/app/src/main/res/mipmap-hdpi/ic_launcher.png': 72,
        'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png': 96,
        'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png': 144,
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': 192,
    }
    for path, size in android_targets.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        ico = master.resize((size, size), Image.Resampling.LANCZOS)
        ico.save(path, 'PNG')
        print(f"Saved {path} ({size}x{size})")

    # 3. Web targets
    web_targets = {
        'web/favicon.png': 64,
        'web/icons/Icon-192.png': 192,
        'web/icons/Icon-512.png': 512,
        'web/icons/Icon-maskable-192.png': 192,
        'web/icons/Icon-maskable-512.png': 512,
        'deploy/cloudflare-pages/favicon.png': 64,
    }
    for path, size in web_targets.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        ico = master.resize((size, size), Image.Resampling.LANCZOS)
        ico.save(path, 'PNG')
        print(f"Saved {path} ({size}x{size})")

    # 4. Generate SVG Assets
    svg_dark = '''<svg width="512" height="512" viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect width="64" height="64" rx="14" fill="#0d0d0d"/>
  <rect x="0.5" y="0.5" width="63" height="63" rx="13.5" stroke="#262626" stroke-width="1"/>
  <!-- Left: Water teardrop half in slate blue #7093b0 -->
  <path d="M31 10C31 10 14 26 14 38C14 47.3888 21.6112 55 31 55V10Z" fill="#7093b0"/>
  <!-- 1px Center Hairline Divide -->
  <line stroke="#0d0d0d" stroke-width="2" x1="32" x2="32" y1="8" y2="56"/>
  <!-- Right: Capsule / Medicine half in herbal sage #839788 -->
  <path d="M33 19C33 14.0294 37.0294 10 42 10C46.9706 10 51 14.0294 51 19V46C51 50.9706 46.9706 55 42 55C37.0294 55 33 50.9706 33 46V19Z" fill="#839788"/>
  <line stroke="#0d0d0d" stroke-width="1.5" x1="33" x2="51" y1="32.5" y2="32.5"/>
</svg>'''
    with open('assets/icons/app_icon.svg', 'w') as f:
        f.write(svg_dark)

    svg_light = '''<svg width="512" height="512" viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect width="64" height="64" rx="14" fill="#e8e8e6"/>
  <rect x="0.5" y="0.5" width="63" height="63" rx="13.5" stroke="#d0d0ce" stroke-width="1"/>
  <path d="M31 10C31 10 14 26 14 38C14 47.3888 21.6112 55 31 55V10Z" fill="#1e1e1e"/>
  <line stroke="#e8e8e6" stroke-width="2" x1="32" x2="32" y1="8" y2="56"/>
  <path d="M33 19C33 14.0294 37.0294 10 42 10C46.9706 10 51 14.0294 51 19V46C51 50.9706 46.9706 55 42 55C37.0294 55 33 50.9706 33 46V19Z" fill="#464646"/>
  <line stroke="#e8e8e6" stroke-width="1.5" x1="33" x2="51" y1="32.5" y2="32.5"/>
</svg>'''
    with open('assets/icons/app_icon_light.svg', 'w') as f:
        f.write(svg_light)

    svg_monochrome = '''<svg width="512" height="512" viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M31 10C31 10 14 26 14 38C14 47.3888 21.6112 55 31 55V10Z" fill="currentColor"/>
  <line stroke="transparent" stroke-width="2" x1="32" x2="32" y1="8" y2="56"/>
  <path d="M33 19C33 14.0294 37.0294 10 42 10C46.9706 10 51 14.0294 51 19V46C51 50.9706 46.9706 55 42 55C37.0294 55 33 50.9706 33 46V19Z" fill="currentColor"/>
</svg>'''
    with open('assets/icons/app_icon_monochrome.svg', 'w') as f:
        f.write(svg_monochrome)

    print("All app icon assets generated successfully!")

if __name__ == '__main__':
    main()
