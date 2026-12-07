#!/usr/bin/env python3
"""Transcript panel screenshot for the site: the app's offscreen render with GLS-01 glass over a blurred Breeze.

usage: make-glass-shot.py "<Ionian Flow.app>" <out.png> [--dark] [--blur PX]

The offscreen renderer cannot blur what is behind the glass. So the surface is rendered twice with the Breeze still
swapped for plain black and plain white (in a temporary copy of the app, the original is not touched). The two
renders give each pixel's glass coverage (transmittance = (white - black) / 255) and its premultiplied colour (the black
render). Inside the panel outline that colour is composited over Breeze blurred with blur(26px) saturate(180%),
scaled to the 2x canvas; outside it the normal render stays, so the desktop around the panel remains sharp.
Needs Pillow.
"""
import subprocess, sys, tempfile, os
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageEnhance

app, out = sys.argv[1], sys.argv[2]
dark = "--dark" in sys.argv
blur = float(sys.argv[sys.argv.index("--blur") + 1]) if "--blur" in sys.argv else 26 * 2  # 26 pt at 2x
W, H = 1120, 1400                      # surface "panel": 560 x 700 pt at 2x
PANEL = (160, 60, 960, 1340)           # the 400 x 640 pt panel, centred
RADIUS = 40                            # Radius.md, 20 pt at 2x


def render(bundle, path):
    exe = os.path.join(bundle, "Contents/MacOS/IonianFlow")
    subprocess.run([exe, "--render", "panel", path] + (["--dark"] if dark else []), check=True, stdout=subprocess.DEVNULL)
    return Image.open(path).convert("RGB")


with tempfile.TemporaryDirectory() as tmp:
    still = os.path.join(app, "Contents/Resources/Chrome/breeze.jpg")
    renders = {}
    for name, color in (("real", None), ("black", 0), ("white", 255)):
        bundle = os.path.join(tmp, name + ".app")
        subprocess.run(["cp", "-cR", app, bundle], check=True)
        if color is not None:
            Image.new("RGB", (64, 64), (color,) * 3).save(os.path.join(bundle, "Contents/Resources/Chrome/breeze.jpg"), quality=100, subsampling=0)
        renders[name] = render(bundle, os.path.join(tmp, name + ".png"))

real, black, white = renders["real"], renders["black"], renders["white"]
see = ImageChops.subtract(white, black)  # how much of the backdrop shows through, per channel

# Breeze exactly as ChromeStill lays it out: aspect fill, centred.
src = Image.open(still).convert("RGB")
k = max(W / src.width, H / src.height)
sw, sh = round(src.width * k), round(src.height * k)
sharp = src.resize((sw, sh), Image.LANCZOS).crop(((sw - W) // 2, (sh - H) // 2, (sw - W) // 2 + W, (sh - H) // 2 + H))
frosted = ImageEnhance.Color(sharp.filter(ImageFilter.GaussianBlur(blur))).enhance(1.8)

ss = 4  # mask supersampling
mask = Image.new("L", (W * ss, H * ss), 0)
ImageDraw.Draw(mask).rounded_rectangle([v * ss for v in PANEL], radius=RADIUS * ss, fill=255)
mask = mask.resize((W, H), Image.LANCZOS)

glass = ImageChops.add(black, ImageChops.multiply(see, frosted))
result = Image.composite(glass, real, mask)

# The level meters animate with the clock, so their bars differ between the three renders and the black/white
# recovery above smears them. There, take the real render and only swap its backdrop: real - T * sharp + T * frosted,
# with T read from the bar-free gap next to each meter and switched off on the bars themselves (saturated blue).
for x0, x1, gap in ((262, 318, (252, 260)), (437, 493, (430, 435))):
    box = (x0, 205, x1, 240)
    w, h = x1 - x0, 35
    t = see.crop((gap[0], 205, gap[1], 240)).resize((1, h), Image.BOX).resize((w, h), Image.NEAREST)
    r, _, b = real.crop(box).split()
    bar = ImageChops.subtract(b, r).point(lambda v: 255 - min(255, max(0, (v - 70) * 255 // 40)))  # 0 on bars
    t = ImageChops.multiply(t, Image.merge("RGB", (bar, bar, bar)))
    patch = ImageChops.subtract(real.crop(box), ImageChops.multiply(t, sharp.crop(box)))
    patch = ImageChops.add(patch, ImageChops.multiply(t, frosted.crop(box)))
    result.paste(patch, box)
result.save(out)
print("wrote", out)
