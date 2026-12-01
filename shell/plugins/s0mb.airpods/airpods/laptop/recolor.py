#!/usr/bin/env python3
"""Turn the lid's rainbow light bar red (his GE63 lid LEDs run red). Writes
*_red.png next to the original textures; the white msi lettering and the red
dragon are left alone (low saturation / already red)."""
from pathlib import Path
from PIL import Image
import colorsys

tex = Path(__file__).with_name("model") / "textures"
for name in ("LaptopLid_baseColor.png", "LaptopLid_emissive.png"):
    im = Image.open(tex / name).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if s > 0.35 and v > 0.08:
                # keep the glow's brightness, swap the hue for a deep red
                nr, ng, nb = colorsys.hsv_to_rgb(0.995, max(s, 0.92), min(1.0, v * 1.05))
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    im.save(tex / name.replace(".png", "_red.png"))
    print("wrote", name.replace(".png", "_red.png"))
