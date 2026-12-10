# language: Python 3.14, file: make_icon.py
# Genera el icono de relleno 1024x1024 (fondo blanco, cuervo esquemático en negro tinta) para
# que el catálogo de assets compile. Reemplazalo por tu logo definitivo en el mismo sitio.
import os, sys
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "CorvExternal", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(OUT, exist_ok=True)
S = 1024
img = Image.new("RGB", (S, S), (255, 255, 255))
d = ImageDraw.Draw(img)
ink = (11, 11, 13)

# cuerpo del cuervo (silueta simple): cola, dorso, cabeza con pico y patas
body = [(330, 700), (390, 560), (470, 500), (560, 470), (620, 430), (655, 470), (612, 500),
        (560, 545), (520, 610), (700, 700), (760, 780), (640, 745), (520, 720), (470, 760), (430, 745)]
d.polygon(body, fill=ink)
# cabeza + pico
d.polygon([(600, 455), (690, 430), (770, 448), (690, 470), (612, 486)], fill=ink)
d.ellipse([556, 420, 664, 520], fill=ink)
# ojo
d.ellipse([604, 452, 626, 474], fill=(255, 255, 255))
# patas
d.line([(452, 748), (452, 800)], fill=ink, width=12)
d.line([(500, 742), (512, 800)], fill=ink, width=12)
d.line([(430, 800), (520, 800)], fill=ink, width=10)

path = os.path.join(OUT, "icon-1024.png")
img.save(path, format="PNG")
print("icono de relleno:", os.path.abspath(path), os.path.getsize(path), "B")
