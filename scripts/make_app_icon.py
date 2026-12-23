#!/usr/bin/env python3
"""Draws Huefold's app icon: a fan of folders behind a frosted glass folder. Needs Pillow."""
import pathlib
from PIL import Image, ImageChops, ImageDraw, ImageFilter

S = 2048  # drawn at twice the final size for smooth edges
OUT = pathlib.Path(__file__).resolve().parent.parent / "Resources" / "AppIcon.png"


def gradient(top, bottom):
    strip = Image.new("RGBA", (1, S))
    for y in range(S):
        t = y / (S - 1)
        strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return strip.resize((S, S))


def rounded(box, radius):
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius, fill=255)
    return mask


def folder(x, y, w, h, radius=90):
    tab = rounded((x, y, x + w * 0.46, y + h * 0.35), radius * 0.8)
    body = rounded((x, y + h * 0.14, x + w, y + h), radius)
    return ImageChops.lighter(tab, body)


def shadow(canvas, mask, offset, blur, alpha, clip=None):
    soft = ImageChops.offset(mask, 0, offset).filter(ImageFilter.GaussianBlur(blur))
    soft = soft.point(lambda v: v * alpha // 255)
    if clip:
        soft = ImageChops.multiply(soft, clip)
    layer = Image.new("RGBA", (S, S), (25, 30, 70, 0))
    layer.putalpha(soft)
    canvas.alpha_composite(layer)


canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
tile = rounded((200, 200, 1848, 1848), 370)
shadow(canvas, tile, 28, 36, 80)
canvas.paste(gradient((255, 255, 255, 255), (222, 228, 245, 255)), (0, 0), tile)

# Three folders stepping down and to the right, so each colour shows.
for colors, box, angle in [(((157, 125, 240), (104, 78, 200)), (500, 480, 830, 700), 9),
                           (((255, 134, 118), (232, 82, 122)), (610, 600, 850, 700), 2),
                           (((255, 211, 82), (247, 150, 60)), (720, 735, 840, 700), -5)]:
    mask = folder(*box).rotate(angle, Image.BICUBIC, center=(1024, 1200))
    shadow(canvas, mask, 6, 30, 85, clip=tile)
    canvas.paste(gradient(colors[0] + (255,), colors[1] + (255,)), (0, 0), mask)

# Frosted glass front: blur what is behind, tint it, then add a bright rim.
front = rounded((450, 990, 1600, 1610), 150)
shadow(canvas, front, 34, 46, 105, clip=tile)
frost = canvas.filter(ImageFilter.GaussianBlur(52))
frost.alpha_composite(gradient((70, 224, 214, 190), (52, 128, 244, 222)))
canvas.paste(frost, (0, 0), front)

rim = ImageChops.subtract(front, rounded((462, 1002, 1588, 1598), 139))
light = Image.new("RGBA", (S, S), (255, 255, 255, 0))
light.putalpha(ImageChops.multiply(rim, gradient((235,) * 4, (70,) * 4).getchannel("A")))
canvas.alpha_composite(light)

canvas.resize((1024, 1024), Image.LANCZOS).save(OUT)
