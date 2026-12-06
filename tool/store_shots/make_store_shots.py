# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Framed store screenshots: navy ground, a headline, the app screen below.

    make_store_shots.py <captures dir> <cards dir> <out dir>

<captures dir> holds iphone/ and ipad/ with the demo screens that
capture.sh takes from the simulators (dark appearance). <cards dir> holds
the Field Report cards (REPORT_RENDER_DIR, see README.md). Writes
<out dir>/iPhone-01-….png … and iPad-01-….png at the App Store sizes
(1320 x 2868 and 2064 x 2752). Needs Pillow: run with Xcode's python3.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONTS = os.path.join(REPO, "assets", "fonts")
ICON = os.path.join(
    REPO, "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png")

NAVY = (1, 1, 26)
ORANGE = (255, 122, 26)
CYAN = (64, 214, 232)
WHITE = (245, 246, 250)
MUTED = (150, 162, 196)

SIZES = {"iPhone": (1320, 2868), "iPad": (2064, 2752)}

# name, kind, source, label, headline line 1, line 2, the orange word
SHOTS = [
    ("01-link-test", "phone", "live-streets", "Link test",
     "Map your mesh", "radio's range.", "range"),
    ("02-compare", "cards", None, "Setup comparison",
     "Which antenna", "wins? Test it.", "wins"),
    ("03-two-meshes", "phone", "survey-both", "Survey: Meshtastic + MeshCore",
     "Two meshes,", "one map.", "one"),
    ("04-coverage", "phone", "estimated", "Estimated coverage",
     "Know where the", "signal drops.", "signal"),
    ("05-terrain", "phone", "profile", "Terrain profile",
     "See what's", "in the way.", "way"),
    ("06-yours", "panel", None, "Yours",
     "No account.", "No tracking.", "No"),
]

PANEL_ROWS = [
    ("Works with your nodes",
     "Meshtastic® and MeshCore™ nodes, over Bluetooth."),
    ("Stays on your phone",
     "Your maps and readings are stored on the phone."),
    ("No ads, no analytics",
     "Nothing in the app tracks you."),
    ("Open source",
     "GPL-3.0. Read the code that reads your radio."),
]

# Enlargements laid over a device, per shot and device. Boxes are fractions
# of the capture (left, top, right, bottom); "at" is where the enlargement's
# centre goes, as fractions of the device's screen.
#   loupe: a round magnifier over the map (the marks are small on a phone).
#   popout: a rectangle of the screen shown larger (a sheet on an iPad).
ZOOMS = {
    ("03-two-meshes", "iPhone"): ("loupe", (0.04, 0.425, 0.20, 0.499), (0.68, 0.40), 0.48),
    ("03-two-meshes", "iPad"): ("loupe", (0.035, 0.425, 0.155, 0.515), (0.36, 0.72), 0.42),
    ("05-terrain", "iPad"): ("popout", (0.19, 0.655, 0.81, 0.985), (0.5, 0.745), 0.92),
}

# Shots whose headline is followed by the key to the map's two marks.
MESH_KEY = {"03-two-meshes"}
GREEN = (38, 166, 91)

TRADEMARKS = (
    "Meshurement™ is a trademark of Andy Brunker. "
    "Meshtastic® is a registered trademark of Meshtastic LLC. Meshtastic "
    "software components are released under various licenses, see GitHub "
    "for details. No warranty is provided - use at your own risk. This app "
    "is not affiliated with or endorsed by Meshtastic LLC. MeshCore™ is a "
    "trademark of MeshCore Technologies Limited. This app is not affiliated "
    "with or endorsed by MeshCore Technologies Limited.")


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), round(size))


def ground(w, h, u):
    img = Image.new("RGB", (w, h), NAVY)
    glow = Image.new("RGB", (w, h), NAVY)
    ImageDraw.Draw(glow).ellipse(
        (-0.25 * w, 0.18 * h, 1.25 * w, 0.8 * h), fill=(14, 28, 78))
    img = Image.blend(img, glow.filter(ImageFilter.GaussianBlur(260 * u)), 0.9)
    d = ImageDraw.Draw(img, "RGBA")
    step = round(110 * u)
    for x in range(0, w, step):
        d.line((x, 0, x, h), fill=(120, 160, 255, 14), width=2)
    for y in range(0, h, step):
        d.line((0, y, w, y), fill=(120, 160, 255, 14), width=2)
    return img.convert("RGBA")


def headline(img, u, label, lines, accent, top):
    """Draws the label and the headline; returns the y under them."""
    d = ImageDraw.Draw(img)
    x = 96 * u
    y = top
    d.polygon([(x + 26 * u, y), (x + 54 * u, y), (x + 28 * u, y + 72 * u),
               (x, y + 72 * u)], fill=ORANGE)
    d.text((x + 84 * u, y + 14 * u), label.upper(),
           font=font("B612Mono-Bold.ttf", 40 * u), fill=CYAN)
    f = font("B612-Bold.ttf", 118 * u)
    y += 128 * u
    for line in lines:
        cx = x
        for word in line.split(" "):
            col = ORANGE if word.strip(".,?!") == accent else WHITE
            d.text((cx, y), word, font=f, fill=col)
            cx += d.textlength(word + " ", font=f)
        y += 140 * u
    return y


def rounded(im, r):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, im.size[0], im.size[1]), r, fill=255)
    im = im.convert("RGBA")
    im.putalpha(mask)
    return im


def soft_shadow(img, box, r, blur, alpha=170):
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(box, r, fill=(0, 0, 0, alpha))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(blur)))


def mesh_key(img, u, y):
    """Round = Meshtastic, diamond = MeshCore, as the app's own map key."""
    d = ImageDraw.Draw(img)
    f = font("B612-Bold.ttf", 54 * u)
    x, r = 96 * u, 26 * u
    cy = y + 34 * u
    d.ellipse((x, cy - r, x + 2 * r, cy + r), fill=GREEN, outline=WHITE,
              width=round(4 * u))
    d.text((x + 2 * r + 22 * u, y), "Meshtastic®", font=f, fill=WHITE)
    x += 2 * r + 22 * u + d.textlength("Meshtastic®", font=f) + 70 * u
    q = r * 1.15
    d.polygon([(x + q, cy - q), (x + 2 * q, cy), (x + q, cy + q), (x, cy)],
              fill=GREEN, outline=WHITE, width=round(4 * u))
    d.text((x + 2 * q + 22 * u, y), "MeshCore™", font=f, fill=WHITE)
    return y + 110 * u


def zoom(img, u, screen, box, spec):
    """Lays an enlargement of part of the screen over it. [screen] is the
    resized capture, [box] where it sits in the image."""
    kind, src, at, size = spec
    sx, sy, sw, sh = box
    crop = screen.crop((round(src[0] * sw), round(src[1] * sh),
                        round(src[2] * sw), round(src[3] * sh)))
    ow = round(size * sw)
    crop = crop.resize((ow, round(crop.height * ow / crop.width)), Image.LANCZOS)
    cx, cy = sx + at[0] * sw, sy + at[1] * sh
    if kind == "loupe":
        side = min(crop.size)
        crop = crop.crop(((crop.width - side) // 2, (crop.height - side) // 2,
                          (crop.width + side) // 2, (crop.height + side) // 2))
        x0, y0 = round(cx - side / 2), round(cy - side / 2)
        soft_shadow(img, (x0, y0 + 24 * u, x0 + side, y0 + side + 24 * u),
                    side / 2, 50 * u, 200)
        img.alpha_composite(rounded(crop, side // 2), (x0, y0))
        ImageDraw.Draw(img).ellipse(
            (x0, y0, x0 + side, y0 + side), outline=ORANGE, width=round(10 * u))
        # Where it was taken from.
        bx = (sx + src[0] * sw, sy + src[1] * sh, sx + src[2] * sw, sy + src[3] * sh)
        ImageDraw.Draw(img).rounded_rectangle(
            bx, 14 * u, outline=ORANGE, width=round(5 * u))
    else:
        x0, y0 = round(cx - crop.width / 2), round(cy - crop.height / 2)
        r = round(34 * u)
        soft_shadow(img, (x0, y0 + 30 * u, x0 + crop.width, y0 + crop.height + 30 * u),
                    r, 70 * u, 220)
        img.alpha_composite(rounded(crop, r), (x0, y0))
        ImageDraw.Draw(img).rounded_rectangle(
            (x0, y0, x0 + crop.width, y0 + crop.height), r,
            outline=(90, 104, 140), width=round(4 * u))


def phone(img, u, device, screen_path, top, spec=None):
    w = img.size[0]
    s = Image.open(screen_path).convert("RGB")
    bez = round(22 * u)
    if device == "iPhone":
        sw = round(w * 0.80)  # runs off the bottom edge
    else:
        # The whole iPad shows: its sheets sit at the bottom of the screen.
        sw = round((img.size[1] - top - bez - 70 * u) * s.width / s.height)
    s = s.resize((sw, round(s.height * sw / s.width)), Image.LANCZOS)
    # Screen corner radius, in screen widths: an iPhone's is far rounder.
    r = round(sw * (0.123 if device == "iPhone" else 0.03))
    x0 = (w - sw) // 2
    body = (x0 - bez, top - bez, x0 + sw + bez, top + s.height + bez)
    soft_shadow(img, (body[0], body[1] + 30 * u, body[2], body[3] + 30 * u),
                r + bez, 60 * u)
    ImageDraw.Draw(img).rounded_rectangle(
        body, r + bez, fill=(12, 14, 22), outline=(70, 80, 110),
        width=round(4 * u))
    img.alpha_composite(rounded(s, r), (x0, round(top)))
    if spec:
        zoom(img, u, s, (x0, round(top), sw, s.height), spec)


def card(path, w, angle, u):
    c = Image.open(path).convert("RGB")
    c = rounded(c.resize((w, round(c.height * w / c.width)), Image.LANCZOS),
                round(36 * u))
    m = round(80 * u)
    pad = Image.new("RGBA", (c.width + 2 * m, c.height + 2 * m), (0, 0, 0, 0))
    sh = Image.new("RGBA", pad.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        (m, m + 30 * u, m + c.width, m + 30 * u + c.height), 36 * u,
        fill=(0, 0, 0, 190))
    pad.alpha_composite(sh.filter(ImageFilter.GaussianBlur(40 * u)))
    pad.alpha_composite(c, (m, m))
    return pad.rotate(angle, resample=Image.BICUBIC, expand=True)


def cards(img, u, device, cards_dir, top):
    w, h = img.size
    front_w = round(w * (0.826 if device == "iPhone" else 0.62))
    back_w = round(front_w * 0.7)
    f = card(os.path.join(cards_dir, "night-compare2-feed.png"), front_w, 0, u)
    fx, fy = (w - f.width) // 2, round(top - 10 * u)
    a = card(os.path.join(cards_dir, "mission-compare2-feed.png"), back_w, 7, u)
    b = card(os.path.join(cards_dir, "pop-compare2-feed.png"), back_w, -6, u)
    if device == "iPhone":
        img.alpha_composite(a, (w - a.width + round(70 * u), fy + round(f.height * 0.72)))
        img.alpha_composite(b, (round(-110 * u), fy + round(f.height * 0.76)))
    else:
        img.alpha_composite(a, (w - a.width + round(40 * u), fy + round(f.height * 0.30)))
        img.alpha_composite(b, (round(-60 * u), fy + round(f.height * 0.36)))
    img.alpha_composite(f, (fx, fy))


def wrap(d, text, f, width):
    lines, cur = [], ""
    for word in text.split(" "):
        t = (cur + " " + word).strip()
        if d.textlength(t, font=f) <= width:
            cur = t
        else:
            lines.append(cur)
            cur = word
    return lines + [cur]


def panel(img, u, device, top):
    w, h = img.size
    d = ImageDraw.Draw(img)
    x = 96 * u
    y = top + 60 * u
    ft, fb = font("B612-Bold.ttf", 62 * u), font("B612-Regular.ttf", 46 * u)
    gap = (150 if device == "iPhone" else 70) * u
    place = "phone" if device == "iPhone" else "iPad"
    for title, body in PANEL_ROWS:
        title, body = title.replace("phone", place), body.replace("phone", place)
        d.polygon([(x + 18 * u, y + 8 * u), (x + 38 * u, y + 8 * u),
                   (x + 20 * u, y + 62 * u), (x, y + 62 * u)], fill=ORANGE)
        d.text((x + 76 * u, y), title, font=ft, fill=WHITE)
        yy = y + 92 * u
        for line in wrap(d, body, fb, w - 2 * x - 76 * u):
            d.text((x + 76 * u, yy), line, font=fb, fill=MUTED)
            yy += 62 * u
        y = yy + gap
    # The icon, then the trademark statement in full at the foot.
    fs = font("B612-Regular.ttf", 27 * u)
    lines = wrap(d, TRADEMARKS, fs, w - 2 * x)
    fy = h - 110 * u - len(lines) * 38 * u
    isz = round(min(300 * u, fy - y - 90 * u))
    icon = rounded(Image.open(ICON).convert("RGB").resize((isz, isz), Image.LANCZOS),
                   round(isz * 0.225))
    iy = round((y + fy - isz) / 2 - 20 * u)
    soft_shadow(img, (x, iy + 20 * u, x + isz, iy + isz + 20 * u), isz * 0.225, 40 * u)
    img.alpha_composite(icon, (round(x), iy))
    d = ImageDraw.Draw(img)
    d.text((x + isz + 56 * u, iy + isz / 2 - 78 * u), "Meshurement™",
           font=font("B612-Bold.ttf", 84 * u), fill=WHITE)
    d.text((x + isz + 58 * u, iy + isz / 2 + 34 * u), "meshurement.com",
           font=font("B612Mono-Regular.ttf", 40 * u), fill=CYAN)
    for line in lines:
        d.text((x, fy), line, font=fs, fill=(110, 122, 158))
        fy += 38 * u


def main():
    captures, cards_dir, out = sys.argv[1:4]
    os.makedirs(out, exist_ok=True)
    for device, (w, h) in SIZES.items():
        u = w / 1320 * (1.0 if device == "iPhone" else 0.86)
        for name, kind, source, label, l1, l2, accent in SHOTS:
            img = ground(w, h, u)
            top = (190 if device == "iPhone" else 150) * u
            under = headline(img, u, label, (l1, l2), accent, top)
            if name in MESH_KEY:
                under = mesh_key(img, u, under + 30 * u) - 60 * u
            if kind == "phone":
                path = os.path.join(captures, device.lower(), source + ".png")
                phone(img, u, device, path, under + 90 * u,
                      ZOOMS.get((name, device)))
            elif kind == "cards":
                cards(img, u, device, cards_dir, under + 60 * u)
            else:
                panel(img, u, device, under)
            dest = os.path.join(out, f"{device}-{name}.png")
            img.convert("RGB").save(dest)
            print(dest)


if __name__ == "__main__":
    main()
