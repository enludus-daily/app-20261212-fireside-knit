"""アイコン（1024×1024・透過なし）：暖炉の夜の地に、赤と生成りの編み目（V）と編み棒。python3 scripts/icon.py"""
from PIL import Image, ImageDraw, ImageFilter
import math, pathlib
S = 1024
img = Image.new("RGB", (S, S), (43, 22, 17))
d = ImageDraw.Draw(img)
# 火の明かり
glow = Image.new("RGB", (S, S), (0, 0, 0))
g = ImageDraw.Draw(glow)
for r in range(620, 0, -20):
    k = 1 - r / 620
    g.ellipse([S*0.5-r, S*1.02-r, S*0.5+r, S*1.02+r], fill=(int(232*k*0.8), int(116*k*0.7), int(59*k*0.5)))
img = Image.blend(img, glow, 0.5)
d = ImageDraw.Draw(img)
red, cream = (184, 50, 42), (244, 231, 208)
motif = ["......", "..##..", ".####.", "######", ".####.", "..##.."]
cell = 120
x0 = (S - cell*6)//2; y0 = 250
def leg(cx, cy, ang, col):
    w, h = cell*0.21, cell*0.5
    pts = []
    for t in range(40):
        a = 2*math.pi*t/40
        x, y = w*math.cos(a), h*math.sin(a)
        ca, sa = math.cos(ang), math.sin(ang)
        pts.append((cx + x*ca - y*sa, cy + x*sa + y*ca))
    d.polygon(pts, fill=col, outline=tuple(int(c*0.7) for c in col))
for r, row in enumerate(motif):
    for c, ch in enumerate(row):
        col = cream if ch == "#" else red
        cx = x0 + c*cell + cell/2; cy = y0 + r*cell*0.92 + cell/2
        leg(cx - cell*0.19, cy, math.radians(-26), col)
        leg(cx + cell*0.19, cy, math.radians(26), col)
# 編み棒
ny = y0 - 40
d.rounded_rectangle([x0 - 90, ny - 18, x0 + cell*6 + 90, ny + 18], radius=18, fill=(168, 116, 63))
d.polygon([(x0 - 90, ny - 18), (x0 - 160, ny), (x0 - 90, ny + 18)], fill=(168, 116, 63))
d.ellipse([x0 + cell*6 + 70, ny - 34, x0 + cell*6 + 138, ny + 34], fill=(94, 59, 33))
out = pathlib.Path(__file__).resolve().parent.parent / "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.save(out)
print("wrote", out)
