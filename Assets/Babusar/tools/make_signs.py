"""Draws the sign textures for Babusar Top into Assets/Babusar/Textures.

milestone.png: the face of the stone milestone at the pass, after the reference photo
  Reference/BabusarTop/Milestone_Map_at_Babusar_Top.jpg. Transparent where the stone shows.
pass_board.png: the black "Babusar Pass" elevation board.
pk_flag.png: the flag of Pakistan.
Cars/Textures/colormap_{white,silver,dark}.png: the Kenney car palette with the bright paint
  colors muted to the white, silver and dark grey of most cars at the pass.
shop_signs.png: eight shop signboards, 1024x256 each, in two columns: Urdu names over a row of
  food pictures, after the boards in the walk-around video.
stall_goods.png: top half shelves of snack packets, bottom half a counter of fried pakoras,
  boiled eggs, fruit and milk cartons.
quilt.png: the red floral quilt fabric that lines the tea tents.
pizza_king.png: the red Pizza King shop board.
info_board.png: the blue Information Center board on the rest house wall.
canvas.png: weathered off-white tent canvas, dirtier toward the bottom edge.
Run with: python3 make_signs.py
"""

import math
import os

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
FONTS = "/usr/share/fonts/noto/"
BOLD = FONTS + "NotoSans-Bold.ttf"
REGULAR = FONTS + "NotoSans-Regular.ttf"
URDU = FONTS + "NotoNastaliqUrdu-Regular.ttf"

# Face of the milestone, in meters: 6.2 wide, 4.0 tall
PX = 330
W, H = int(6.2 * PX), int(4.0 * PX)

LEFT = [("CHILLAS", "44 km", "چلاس"), ("GILGIT", "180 km", "گلگت"), ("KHUNJRAB", "384 km", "خنجراب"),
        ("KASHGHAR", "802 km", "کاشغر"), ("TASHKENT", "1866 km", "تاشقند"), ("BEIJING", "5252 km", "بیجنگ")]
RIGHT = [("NARAN", "70 km", "ناران"), ("ISLAMABAD", "326 km", "اسلام آباد"), ("KABUL", "804 km", "کابل"),
         ("QUETTA", "1200 km", "کوئٹہ"), ("KARACHI", "1736 km", "کراچی"), ("TEHRAN", "2806 km", "تہران")]


def box(x0, y0, x1, y1):
    """Meters from the bottom left of the face to a pixel box"""
    return (int(x0 * PX), int(H - y1 * PX), int(x1 * PX), int(H - y0 * PX))


def table(d, rows, rect):
    x0, y0, x1, y1 = rect
    d.rectangle(rect, fill=(236, 236, 230, 255), outline=(30, 30, 30, 255), width=6)
    row_h = (y1 - y0) / len(rows)
    name_font = ImageFont.truetype(BOLD, int(row_h * 0.38))
    km_font = ImageFont.truetype(BOLD, int(row_h * 0.34))
    urdu_font = ImageFont.truetype(URDU, int(row_h * 0.34))
    col1 = x0 + (x1 - x0) * 0.47
    col2 = x0 + (x1 - x0) * 0.73
    for i, (name, km, urdu) in enumerate(rows):
        top = y0 + i * row_h
        if i:
            d.line([(x0, top), (x1, top)], fill=(30, 30, 30, 255), width=4)
        mid = top + row_h / 2
        d.text((x0 + 24, mid), name, font=name_font, fill=(15, 15, 15, 255), anchor="lm")
        d.text(((col1 + col2) / 2, mid), km, font=km_font, fill=(15, 15, 15, 255), anchor="mm")
        d.text((x1 - 22, mid), urdu, font=urdu_font, fill=(15, 15, 15, 255), anchor="rm", direction="rtl")
    for c in (col1, col2):
        d.line([(c, y0), (c, y1)], fill=(30, 30, 30, 255), width=4)


def route_map(d, rect):
    x0, y0, x1, y1 = rect
    d.rectangle(rect, fill=(240, 240, 236, 255), outline=(30, 30, 30, 255), width=6)
    fx = lambda u: x0 + (x1 - x0) * u
    fy = lambda v: y0 + (y1 - y0) * v
    # The N-15 from Chilas (bottom left) over the pass to Naran (top right)
    road = [(0.08, 0.92), (0.1, 0.78), (0.18, 0.66), (0.28, 0.58), (0.35, 0.5), (0.5, 0.44), (0.62, 0.36), (0.7, 0.3), (0.8, 0.16), (0.92, 0.12)]
    d.line([(fx(u), fy(v)) for u, v in road], fill=(200, 30, 30, 255), width=8, joint="curve")
    d.ellipse([fx(0.6) - 50, fy(0.33) - 18, fx(0.6) + 50, fy(0.33) + 18], fill=(60, 120, 200, 255))
    small = ImageFont.truetype(BOLD, 26)
    for (u, v), label in zip([(0.08, 0.92), (0.1, 0.78), (0.28, 0.58), (0.5, 0.44), (0.62, 0.36), (0.72, 0.28), (0.8, 0.16), (0.92, 0.12)],
                             ["CHILAS", "THAK PASS", "DEONG", "GITIDAS", "LULUSAR LAKE", "BAISAL", "JALKHAD", "NARAN"]):
        d.ellipse([fx(u) - 9, fy(v) - 9, fx(u) + 9, fy(v) + 9], fill=(30, 30, 30, 255))
        if u > 0.7:
            d.text((fx(u) - 14, fy(v) + 22), label, font=small, fill=(20, 20, 20, 255), anchor="rm")
        else:
            d.text((fx(u) + 14, fy(v)), label, font=small, fill=(20, 20, 20, 255), anchor="lm")
    d.rectangle([fx(0.22), fy(0.25), fx(0.48), fy(0.36)], outline=(200, 30, 30, 255), width=3)
    d.text((fx(0.35), fy(0.305)), "BABUSAR TOP\n(13700 FT)", font=ImageFont.truetype(BOLD, 20), fill=(20, 20, 20, 255), anchor="mm", align="center")
    d.line([(fx(0.35), fy(0.36)), (fx(0.42), fy(0.47))], fill=(200, 30, 30, 255), width=3)


def milestone():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    table(d, LEFT, box(0.3, 0.35, 2.2, 2.4))
    route_map(d, box(2.35, 0.35, 3.85, 2.4))
    table(d, RIGHT, box(4.0, 0.35, 5.9, 2.4))
    title = box(2.0, 2.55, 4.2, 3.15)
    d.rectangle(title, fill=(244, 244, 240, 255), outline=(20, 20, 20, 255), width=6)
    d.text(((title[0] + title[2]) / 2, title[1] + (title[3] - title[1]) * 0.33), "BABUSAR TOP", font=ImageFont.truetype(BOLD, 96), fill=(10, 10, 10, 255), anchor="mm")
    d.text(((title[0] + title[2]) / 2, title[1] + (title[3] - title[1]) * 0.76), "(13700 FT)", font=ImageFont.truetype(BOLD, 64), fill=(10, 10, 10, 255), anchor="mm")
    crest = box(2.62, 3.28, 3.58, 3.82)
    d.ellipse(crest, fill=(244, 244, 240, 255), outline=(20, 20, 20, 255), width=5)
    cx = (crest[0] + crest[2]) / 2
    d.text((cx, crest[1] + 38), "SAVIOURS OF KKH", font=ImageFont.truetype(BOLD, 24), fill=(180, 30, 30, 255), anchor="mm")
    d.ellipse([cx - 26, crest[1] + 60, cx + 26, crest[1] + 112], fill=(190, 40, 40, 255))
    d.text((cx, crest[3] - 34), "142 RMB", font=ImageFont.truetype(BOLD, 24), fill=(20, 20, 20, 255), anchor="mm")
    img.save(os.path.join(OUT, "milestone.png"))


def pass_board():
    img = Image.new("RGB", (1200, 760), (18, 18, 20))
    d = ImageDraw.Draw(img)
    d.rectangle([12, 12, 1188, 748], outline=(225, 225, 225), width=6)
    d.text((600, 120), "Babusar Pass", font=ImageFont.truetype(BOLD, 120), fill=(240, 240, 240), anchor="mm")
    d.text((600, 235), "Elevation: 4,170 m (13,690 ft)", font=ImageFont.truetype(REGULAR, 54), fill=(235, 235, 235), anchor="mm")
    body = ("Babusar Pass connects Gilgit with Kaghan via Chilas during\n"
            "summers. Looking north from the top, Rakaposhi stands in the\n"
            "distance. In 1890 the British built a shorter track across\n"
            "Babusar, directly connecting Gilgit and British India. The\n"
            "Babusar road was the main route from Rawalpindi to Gilgit\n"
            "from 1947 until 1978, when the Karakoram Highway opened.")
    d.multiline_text((600, 505), body, font=ImageFont.truetype(REGULAR, 36), fill=(225, 225, 225), anchor="mm", align="center", spacing=14)
    img.save(os.path.join(OUT, "pass_board.png"))


def star(cx, cy, r):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.382
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def pk_flag():
    w, h = 1500, 1000
    img = Image.new("RGB", (w, h), (1, 65, 28))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w // 4, h], fill=(255, 255, 255))
    # Crescent and star on the green, opening toward the upper corner away from the white band
    cx, cy = w // 4 + (w * 3 // 4) / 2, h / 2
    r_out, r_in = 0.30 * h, 0.275 * h
    d.ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=(255, 255, 255))
    ox, oy = cx + 0.07 * h, cy - 0.06 * h
    d.ellipse([ox - r_in, oy - r_in, ox + r_in, oy + r_in], fill=(1, 65, 28))
    d.polygon([(x, y) for x, y in star(cx + 0.21 * h, cy - 0.17 * h, 0.1 * h)], fill=(255, 255, 255))
    img.save(os.path.join(OUT, "pk_flag.png"))


def car_paints():
    import colorsys
    cars = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Cars", "Textures")
    src = Image.open(os.path.join(cars, "colormap.png")).convert("RGB")
    for name, (base, spread) in {"white": (0.86, 0.1), "silver": (0.6, 0.12), "dark": (0.2, 0.06)}.items():
        out = src.copy()
        px = out.load()
        for y in range(out.height):
            for x in range(out.width):
                r, g, b = (c / 255 for c in px[x, y])
                hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
                # Bright, colorful swatches are paint; greys, black glass and tires stay
                if ss > 0.3 and ll > 0.3:
                    v = base + (ll - 0.5) * spread
                    px[x, y] = tuple(int(max(0, min(1, v + t)) * 255) for t in (0.0, 0.005, 0.015))
        out.save(os.path.join(cars, f"colormap_{name}.png"))


SIGNS = [("رضاء الدین کینگ ہوٹل بابوسر ٹاپ", (40, 110, 200), (255, 255, 255)),
         ("بابوسر ٹاپ فاسٹ فوڈ", (200, 30, 40), (255, 240, 120)),
         ("چائے پراٹھا ہوٹل", (250, 210, 40), (120, 20, 20)),
         ("شنواری تکہ ہاؤس", (30, 120, 60), (255, 255, 255)),
         ("کافی بار", (90, 50, 30), (255, 230, 180)),
         ("گلگت جنرل سٹور", (245, 245, 240), (20, 60, 160)),
         ("پکوڑا سموسہ سنٹر", (230, 110, 20), (255, 255, 255)),
         ("ناران ویو ریسٹورنٹ", (20, 150, 190), (255, 255, 255))]
FOODS = [((250, 200, 120), (190, 110, 40)), ((240, 230, 220), (150, 90, 60)), ((255, 220, 90), (220, 120, 30)),
         ((230, 80, 60), (250, 230, 200)), ((120, 70, 40), (230, 200, 150)), ((250, 250, 245), (240, 200, 60))]


def food(d, x, y, w, h, rng_i):
    """A food photo: a plate seen from the side on a light background"""
    bg, item = FOODS[rng_i % len(FOODS)]
    d.rounded_rectangle([x, y, x + w, y + h], 10, fill=(250, 250, 248), outline=(80, 80, 80), width=2)
    d.ellipse([x + w * 0.1, y + h * 0.45, x + w * 0.9, y + h * 0.9], fill=(235, 235, 235), outline=(170, 170, 170), width=2)
    for k in range(5):
        cx = x + w * (0.25 + 0.12 * k)
        cy = y + h * (0.55 - 0.08 * (k % 2))
        d.ellipse([cx - w * 0.13, cy - h * 0.16, cx + w * 0.13, cy + h * 0.12], fill=bg if k % 2 else item)


def shop_signs():
    img = Image.new("RGB", (2048, 1024))
    d = ImageDraw.Draw(img)
    for i, (name, bg, fg) in enumerate(SIGNS):
        x0, y0 = (i % 2) * 1024, (i // 2) * 256
        d.rectangle([x0, y0, x0 + 1023, y0 + 255], fill=bg)
        d.rectangle([x0 + 6, y0 + 6, x0 + 1017, y0 + 249], outline=fg, width=5)
        font = ImageFont.truetype(URDU, 70)
        d.text((x0 + 512, y0 + 62), name, font=font, fill=fg, anchor="mm", direction="rtl")
        for k in range(7):
            food(d, x0 + 40 + k * 136, y0 + 128, 120, 106, i * 3 + k)
    img.save(os.path.join(OUT, "shop_signs.png"))


def stall_goods():
    import random
    rnd = random.Random(4)
    img = Image.new("RGB", (1024, 1024), (70, 50, 35))
    d = ImageDraw.Draw(img)
    # Shelves of snack packets and boxes
    for row in range(5):
        y = 20 + row * 98
        d.rectangle([0, y + 84, 1023, y + 96], fill=(120, 85, 55))
        x = 8
        while x < 1010:
            w = rnd.randint(30, 70)
            h = rnd.randint(45, 82)
            c = rnd.choice([(220, 30, 40), (250, 200, 30), (30, 90, 200), (240, 120, 20), (250, 250, 250), (40, 160, 70), (150, 30, 120), (200, 40, 40)])
            d.rectangle([x, y + 84 - h, x + w, y + 84], fill=c, outline=tuple(int(v * 0.6) for v in c), width=2)
            d.rectangle([x + w * 0.2, y + 84 - h * 0.7, x + w * 0.8, y + 84 - h * 0.45], fill=(255, 255, 255) if c != (250, 250, 250) else (220, 30, 40))
            x += w + rnd.randint(1, 5)
    # Counter: trays of pakoras and eggs, crates of fruit and milk cartons on a blue sheet
    y0 = 512
    d.rectangle([0, y0, 1023, 1023], fill=(40, 80, 170))
    def tray(x, y, r, fill_fn):
        d.ellipse([x - r, y - r * 0.55, x + r, y + r * 0.55], fill=(190, 190, 195), outline=(120, 120, 125), width=3)
        for _ in range(int(r * 1.5)):
            a = rnd.random() * 6.283
            rr = rnd.random() ** 0.5 * r * 0.8
            px, py = x + math.cos(a) * rr, y + math.sin(a) * rr * 0.5
            fill_fn(px, py)
    pakora = lambda px, py: d.ellipse([px - 14, py - 10, px + 14, py + 10], fill=rnd.choice([(200, 120, 40), (180, 95, 30), (215, 140, 55)]))
    egg = lambda px, py: d.ellipse([px - 12, py - 9, px + 12, py + 9], fill=(250, 248, 240), outline=(200, 200, 190))
    jalebi = lambda px, py: d.ellipse([px - 16, py - 6, px + 16, py + 6], fill=(240, 160, 40))
    tray(150, y0 + 130, 120, pakora)
    tray(400, y0 + 130, 110, egg)
    tray(640, y0 + 130, 115, jalebi)
    for k, c in enumerate([(240, 200, 50), (200, 40, 40), (250, 150, 40)]):
        x = 820 + (k % 2) * 100
        y = y0 + 60 + k * 100
        d.rectangle([x - 50, y - 40, x + 50, y + 40], fill=(150, 110, 70))
        for _ in range(14):
            px, py = x + rnd.randint(-40, 40), y + rnd.randint(-30, 30)
            d.ellipse([px - 11, py - 11, px + 11, py + 11], fill=c)
    for k in range(8):
        x = 60 + k * 115
        d.rectangle([x, y0 + 300, x + 90, y0 + 470], fill=(250, 250, 250), outline=(200, 30, 40), width=6)
        d.rectangle([x, y0 + 300, x + 90, y0 + 350], fill=(200, 30, 40))
        d.text((x + 45, y0 + 400), "MILK", font=ImageFont.truetype(BOLD, 22), fill=(30, 90, 170), anchor="mm")
    img.save(os.path.join(OUT, "stall_goods.png"))


def quilt():
    img = Image.new("RGB", (512, 512), (190, 30, 45))
    d = ImageDraw.Draw(img)
    for i in range(4):
        for j in range(4):
            x, y = i * 128, j * 128
            light = (i + j) % 2 == 0
            d.rectangle([x + 4, y + 4, x + 124, y + 124], fill=(240, 220, 215) if light else (200, 40, 55), outline=(150, 20, 30), width=4)
            cx, cy = x + 64, y + 64
            for a in range(6):
                ang = a * math.pi / 3
                px, py = cx + math.cos(ang) * 22, cy + math.sin(ang) * 22
                d.ellipse([px - 16, py - 16, px + 16, py + 16], fill=(170, 20, 40) if light else (240, 190, 200))
            d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(250, 220, 90))
            for a in range(4):
                ang = a * math.pi / 2 + math.pi / 4
                px, py = cx + math.cos(ang) * 46, cy + math.sin(ang) * 46
                d.ellipse([px - 9, py - 5, px + 9, py + 5], fill=(40, 120, 50))
    img.save(os.path.join(OUT, "quilt.png"))


def pizza_king():
    img = Image.new("RGB", (1024, 256), (200, 20, 30))
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, 1017, 249], outline=(255, 220, 60), width=6)
    d.text((330, 128), "Pizza King", font=ImageFont.truetype(BOLD, 110), fill=(255, 255, 255), anchor="mm")
    for k in range(3):
        cx, cy = 720 + k * 105, 128
        d.ellipse([cx - 46, cy - 46, cx + 46, cy + 46], fill=(240, 180, 60), outline=(150, 80, 20), width=5)
        for a in range(5):
            ang = a * 1.256 + k
            d.ellipse([cx + math.cos(ang) * 24 - 9, cy + math.sin(ang) * 24 - 9, cx + math.cos(ang) * 24 + 9, cy + math.sin(ang) * 24 + 9], fill=(190, 30, 30))
    img.save(os.path.join(OUT, "pizza_king.png"))


def info_board():
    img = Image.new("RGB", (1024, 384), (25, 90, 175))
    d = ImageDraw.Draw(img)
    d.rectangle([8, 8, 1015, 375], outline=(255, 255, 255), width=8)
    d.text((512, 120), "INFORMATION CENTER", font=ImageFont.truetype(BOLD, 84), fill=(255, 255, 255), anchor="mm")
    d.text((512, 270), "معلوماتی مرکز بابوسر ٹاپ", font=ImageFont.truetype(URDU, 70), fill=(255, 255, 255), anchor="mm", direction="rtl")
    img.save(os.path.join(OUT, "info_board.png"))


def canvas():
    import numpy as np
    rnd = np.random.default_rng(5)
    size = 512
    y, x = np.mgrid[0:size, 0:size]
    weave = 0.03 * np.sin(x * 1.9) * np.sin(y * 1.9)
    blotch = np.zeros((size, size))
    for k in range(5):
        f = 2 ** k
        n = rnd.random((f + 1, f + 1))
        blotch += np.array(Image.fromarray((n * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)) / 255.0 / (k + 1.5)
    blotch = (blotch - blotch.min()) / (blotch.max() - blotch.min())
    grime = np.clip((y / size - 0.55) * 1.6, 0, 1) * 0.25 + blotch * 0.12
    base = np.array([0.9, 0.88, 0.82])
    dirt = np.array([0.55, 0.47, 0.38])
    rgb = base[None, None, :] * (1 - grime[..., None]) + dirt[None, None, :] * grime[..., None] + weave[..., None]
    # Seams every quarter
    rgb[:, (x[0] % 128) < 3] *= 0.85
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "canvas.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    milestone()
    pass_board()
    pk_flag()
    car_paints()
    shop_signs()
    stall_goods()
    quilt()
    pizza_king()
    info_board()
    canvas()
