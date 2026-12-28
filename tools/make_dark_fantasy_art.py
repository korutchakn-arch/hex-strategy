"""Рисует временную графику карты мира в стиле dark fantasy.

Все картинки нарисованы этим скриптом, сторонних лицензий нет.
Запуск из корня проекта: python tools/make_dark_fantasy_art.py
Результат: assets/dark_fantasy/*.png. Нужен Pillow (pip install pillow).
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

SS = 4  # рисуем в 4 раза крупнее и уменьшаем: сглаженные края
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "dark_fantasy")

OUTLINE = (14, 12, 11, 255)
BARK = (58, 47, 40, 255)
BARK_LIGHT = (84, 70, 58, 255)
DEAD_BARK = (72, 66, 60, 255)
FOLIAGE = (52, 62, 42, 255)
FOLIAGE_DARK = (34, 42, 30, 255)
PINE = (31, 43, 35, 255)
PINE_LIGHT = (44, 58, 46, 255)
STONE = (88, 90, 92, 255)
STONE_DARK = (58, 60, 63, 255)
STONE_LIGHT = (118, 120, 120, 255)
MOSS = (74, 86, 48, 255)
MOSS_DARK = (55, 66, 38, 255)
SNOW = (196, 202, 210, 255)
BONE = (196, 184, 156, 255)
BONE_DARK = (140, 128, 104, 255)
IRON = (36, 34, 36, 255)
IRON_LIGHT = (70, 66, 64, 255)
EMBER = (196, 98, 40, 255)


def canvas(w, h):
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name, shadow=True):
    w, h = img.size[0] // SS, img.size[1] // SS
    if shadow:
        # Мягкая тень под предметом, чтобы он «стоял» на земле.
        sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(sh)
        cx, by = img.size[0] / 2, img.size[1] - 2 * SS
        d.ellipse([cx - img.size[0] * 0.36, by - 5 * SS, cx + img.size[0] * 0.36, by + 1 * SS], fill=(0, 0, 0, 90))
        sh = sh.filter(ImageFilter.GaussianBlur(2 * SS))
        sh.alpha_composite(img)
        img = sh
    img.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))


def poly(d, pts, fill, outline=OUTLINE, width=1.5):
    pts = [(x * SS, y * SS) for x, y in pts]
    d.polygon(pts, fill=fill)
    if outline:
        d.line(pts + [pts[0]], fill=outline, width=int(width * SS), joint="curve")


def line(d, pts, fill, width):
    d.line([(x * SS, y * SS) for x, y in pts], fill=fill, width=int(width * SS), joint="curve")


def ellipse(d, box, fill, outline=OUTLINE, width=1.5):
    d.ellipse([v * SS for v in box], fill=fill, outline=outline, width=int(width * SS))


def branch(d, rng, x, y, angle, length, width, depth, color):
    if depth == 0 or length < 2:
        return
    x2 = x + math.cos(angle) * length
    y2 = y + math.sin(angle) * length
    line(d, [(x, y), (x2, y2)], OUTLINE, width + 1.2)
    line(d, [(x, y), (x2, y2)], color, width)
    for side in (-1, 1):
        if rng.random() < 0.85:
            branch(d, rng, x2, y2, angle + side * rng.uniform(0.35, 0.8), length * rng.uniform(0.55, 0.75),
                   max(1.3, width * 0.62), depth - 1, color)


def dead_tree(seed):
    rng = random.Random(seed)
    img, d = canvas(36, 52)
    branch(d, rng, 18, 50, -math.pi / 2 + rng.uniform(-0.15, 0.15), 17, 5.5, 5, DEAD_BARK)
    return img


def rotten_tree(seed):
    rng = random.Random(seed)
    img, d = canvas(40, 54)
    # Кривой ствол и редкие тёмные клочья листвы.
    trunk = [(12, 52), (16, 48), (17, 39), (15, 30), (18, 22), (23, 22), (24, 30), (22, 39), (24, 48), (29, 52)]
    poly(d, trunk, BARK)
    branch(d, rng, 20, 26, -math.pi / 2 - 0.7, 9, 2.2, 3, BARK)
    branch(d, rng, 20, 26, -math.pi / 2 + 0.6, 9, 2.2, 3, BARK)
    for _ in range(5):
        cx, cy = 20 + rng.uniform(-11, 11), 15 + rng.uniform(-8, 6)
        r = rng.uniform(5, 8)
        ellipse(d, [cx - r, cy - r * 0.8, cx + r, cy + r * 0.8], FOLIAGE if rng.random() < 0.5 else FOLIAGE_DARK)
    # Свисающий мох.
    for _ in range(4):
        x = 20 + rng.uniform(-10, 10)
        y = 18 + rng.uniform(-2, 6)
        line(d, [(x, y), (x + rng.uniform(-1, 1), y + rng.uniform(6, 11))], MOSS_DARK, 1.2)
    return img


def dark_pine(seed):
    rng = random.Random(seed)
    img, d = canvas(30, 54)
    poly(d, [(13.5, 52), (13.5, 42), (16.5, 42), (16.5, 52)], BARK)
    for i, (y, half) in enumerate([(44, 13), (34, 11), (25, 9), (17, 6.5)]):
        jag = rng.uniform(-1.5, 1.5)
        tip = y - 13
        pts = [(15 + jag * 0.3, tip), (15 + half, y), (15 + half * 0.45, y - 1.5), (15, y + 0.5),
               (15 - half * 0.45, y - 1.5), (15 - half, y)]
        poly(d, pts, PINE if i % 2 == 0 else PINE_LIGHT)
    return img


def mossy_rock(seed, w=34, h=26, snowy=False):
    rng = random.Random(seed)
    img, d = canvas(w, h)
    n = 9
    pts = []
    for i in range(n):
        a = math.pi + i / (n - 1) * math.pi
        rx, ry = w * 0.45, h * 0.8
        pts.append((w / 2 + math.cos(a) * rx * rng.uniform(0.85, 1.0), h - 2 + math.sin(a) * ry * rng.uniform(0.75, 1.0)))
    poly(d, pts, STONE)
    # Тёмная сторона и трещина.
    poly(d, [(w / 2, h - 2), pts[-3], pts[-2], pts[-1]], STONE_DARK, outline=None)
    line(d, [(w * 0.45, h * 0.35), (w * 0.52, h * 0.55), (w * 0.47, h * 0.75)], STONE_DARK, 1.2)
    top = [p for p in pts[2:7]]
    cap = top + [(top[-1][0] - 2, top[-1][1] + h * 0.22), (w / 2, top[2][1] + h * 0.3), (top[0][0] + 2, top[0][1] + h * 0.22)]
    poly(d, cap, SNOW if snowy else MOSS, outline=None)
    if not snowy:
        for _ in range(3):
            x, y = rng.uniform(w * 0.3, w * 0.7), rng.uniform(h * 0.25, h * 0.45)
            ellipse(d, [x - 1.5, y - 1, x + 1.5, y + 1], MOSS_DARK, outline=None)
    line(d, [(x, y) for x, y in pts], OUTLINE, 1.5)
    return img


def crag(seed, snowy=False):
    rng = random.Random(seed)
    img, d = canvas(52, 50)
    peaks = [(4, 48), (12, 26), (18, 30), (26, 6), (34, 22), (40, 18), (48, 48)]
    peaks = [(x + rng.uniform(-1.5, 1.5), y + rng.uniform(-1.5, 1.5)) if 0 < i < 6 else (x, y)
             for i, (x, y) in enumerate(peaks)]
    poly(d, peaks, STONE)
    poly(d, [peaks[3], peaks[4], peaks[5], peaks[6], (26, 48)], STONE_DARK, outline=None)
    line(d, [peaks[3], (24, 26), (27, 40)], STONE_LIGHT, 1.2)
    cap_col = SNOW if snowy else MOSS
    if snowy:
        poly(d, [peaks[3], (30.5, 15), (27, 13), (24, 17), (21.5, 15)], cap_col, outline=None)
    else:
        poly(d, [(6, 46), (12, 34), (17, 40), (22, 44), (14, 47)], MOSS, outline=None)
        poly(d, [(36, 40), (42, 34), (46, 46), (38, 47)], MOSS_DARK, outline=None)
    line(d, peaks, OUTLINE, 1.6)
    return img


def tombstone(seed):
    rng = random.Random(seed)
    img, d = canvas(16, 22)
    tilt = rng.uniform(-1.5, 1.5)
    poly(d, [(3 + tilt, 20), (3, 7), (8, 2), (13, 7), (13 - tilt, 20)], STONE_DARK)
    line(d, [(8, 7), (8, 15)], OUTLINE, 1)
    line(d, [(5.5, 10), (10.5, 10)], OUTLINE, 1)
    poly(d, [(3 + tilt, 20), (5, 15), (8, 18), (13 - tilt, 20)], MOSS_DARK, outline=None)
    return img


def reeds(seed):
    rng = random.Random(seed)
    img, d = canvas(26, 28)
    for _ in range(7):
        x = rng.uniform(5, 21)
        top = rng.uniform(4, 12)
        bend = rng.uniform(-3, 3)
        line(d, [(x, 26), (x + bend * 0.5, (26 + top) / 2), (x + bend, top)], (52, 56, 38, 255), 1.3)
        if rng.random() < 0.5:
            ellipse(d, [x + bend - 1.3, top - 1, x + bend + 1.3, top + 4], (60, 44, 32, 255), outline=None)
    return img


def dry_grass(seed):
    rng = random.Random(seed)
    img, d = canvas(20, 14)
    for _ in range(9):
        x = rng.uniform(4, 16)
        a = -math.pi / 2 + rng.uniform(-0.7, 0.7)
        L = rng.uniform(5, 10)
        line(d, [(x, 13), (x + math.cos(a) * L, 13 + math.sin(a) * L)], (112, 104, 70, 255), 1)
    return img


def bones(seed):
    rng = random.Random(seed)
    img, d = canvas(22, 14)
    for _ in range(2):
        x, y = rng.uniform(5, 16), rng.uniform(7, 11)
        a = rng.uniform(-0.6, 0.6)
        dx, dy = math.cos(a) * 5, math.sin(a) * 5
        line(d, [(x - dx, y - dy), (x + dx, y + dy)], BONE_DARK, 2)
        line(d, [(x - dx, y - dy), (x + dx, y + dy)], BONE, 1.2)
    ellipse(d, [12, 4, 18, 10], BONE, outline=BONE_DARK, width=1)
    ellipse(d, [13.6, 6.2, 14.8, 7.4], OUTLINE, outline=None)
    ellipse(d, [15.4, 6.2, 16.6, 7.4], OUTLINE, outline=None)
    return img


# --- Иконки объектов: тёмный железный медальон с костяным силуэтом ----------

def badge():
    img, d = canvas(64, 64)
    ellipse(d, [3, 3, 61, 61], IRON, outline=OUTLINE, width=2)
    ellipse(d, [7, 7, 57, 57], (46, 43, 42, 255), outline=IRON_LIGHT, width=1.2)
    for i in range(8):
        a = i / 8 * math.tau
        x, y = 32 + math.cos(a) * 27.5, 32 + math.sin(a) * 27.5
        ellipse(d, [x - 1.3, y - 1.3, x + 1.3, y + 1.3], IRON_LIGHT, outline=None)
    return img, d


def crenel_tower(d, x, y_top, w, y_bottom, fill=BONE):
    poly(d, [(x, y_bottom), (x, y_top), (x + w * 0.25, y_top), (x + w * 0.25, y_top - 3), (x + w * 0.5 - 0.5, y_top - 3),
             (x + w * 0.5 - 0.5, y_top), (x + w * 0.5 + 0.5, y_top), (x + w * 0.5 + 0.5, y_top - 3), (x + w * 0.75, y_top - 3),
             (x + w * 0.75, y_top), (x + w, y_top), (x + w, y_bottom)], fill, width=1.2)


def icon_castle():
    img, d = badge()
    crenel_tower(d, 15, 26, 9, 46)
    crenel_tower(d, 40, 26, 9, 46)
    crenel_tower(d, 22, 32, 20, 46, BONE_DARK)
    poly(d, [(27, 18), (32, 9), (37, 18), (37, 34), (27, 34)], BONE, width=1.2)
    poly(d, [(29, 46), (29, 40), (32, 37), (35, 40), (35, 46)], OUTLINE, outline=None)
    line(d, [(32, 9), (32, 4)], OUTLINE, 1)
    poly(d, [(32, 4), (38, 6), (32, 8)], (120, 30, 30, 255), outline=None)
    return img


def icon_city():
    img, d = badge()
    crenel_tower(d, 17, 30, 8, 46)
    crenel_tower(d, 39, 30, 8, 46)
    poly(d, [(25, 46), (25, 34), (39, 34), (39, 46)], BONE_DARK, width=1.2)
    poly(d, [(28, 34), (28, 24), (32, 18), (36, 24), (36, 34)], BONE, width=1.2)
    poly(d, [(30, 46), (30, 41), (32, 39), (34, 41), (34, 46)], OUTLINE, outline=None)
    return img


def icon_mine():
    img, d = badge()
    poly(d, [(10, 46), (22, 22), (32, 16), (44, 24), (54, 46)], STONE, width=1.2)
    poly(d, [(24, 46), (24, 34), (32, 28), (40, 34), (40, 46)], OUTLINE, outline=None)
    line(d, [(24, 46), (24, 34), (32, 28), (40, 34), (40, 46)], BARK_LIGHT, 2)
    line(d, [(18, 20), (28, 30)], BARK_LIGHT, 2)
    poly(d, [(13, 22), (18, 16), (24, 15), (19, 20)], BONE, width=1)
    return img


def icon_lumber():
    img, d = badge()
    ellipse(d, [18, 34, 46, 46], BARK, width=1.2)
    ellipse(d, [21, 35, 43, 42], BARK_LIGHT, outline=OUTLINE, width=1)
    ellipse(d, [29, 37, 35, 40], BARK, outline=None)
    line(d, [(36, 37), (44, 16)], BARK_LIGHT, 2.4)
    poly(d, [(41, 15), (48, 18), (47, 25), (42, 22)], BONE, width=1)
    return img


def icon_ruins():
    img, d = badge()
    poly(d, [(14, 46), (14, 24), (18, 22), (20, 28), (22, 26), (22, 46)], STONE, width=1.2)
    poly(d, [(26, 46), (26, 32), (30, 29), (34, 34), (38, 30), (38, 46)], STONE_DARK, width=1.2)
    poly(d, [(42, 46), (42, 20), (46, 18), (50, 22), (50, 46)], STONE, width=1.2)
    poly(d, [(29, 46), (29, 40), (32, 37), (35, 40), (35, 46)], OUTLINE, outline=None)
    ellipse(d, [16, 14, 24, 21], BONE, outline=BONE_DARK, width=1)  # череп над входом
    ellipse(d, [17.8, 16.5, 19.6, 18.3], OUTLINE, outline=None)
    ellipse(d, [20.4, 16.5, 22.2, 18.3], OUTLINE, outline=None)
    return img


def icon_graveyard():
    img, d = badge()
    for x, h in [(16, 14), (40, 12)]:
        poly(d, [(x, 46), (x, 46 - h), (x + 4, 46 - h - 4), (x + 8, 46 - h), (x + 8, 46)], STONE_DARK, width=1.2)
    line(d, [(32, 48), (32, 16)], BONE, 3)
    line(d, [(25, 24), (39, 24)], BONE, 3)
    line(d, [(32, 48), (32, 16)], BONE_DARK, 1)
    poly(d, [(10, 48), (54, 48), (50, 44), (14, 44)], MOSS_DARK, outline=None)
    return img


def icon_tower():
    img, d = badge()
    poly(d, [(26, 48), (27, 22), (37, 22), (38, 48)], BONE, width=1.2)
    crenel_tower(d, 24, 20, 16, 24, BONE_DARK)
    poly(d, [(30.5, 30), (30.5, 26), (33.5, 26), (33.5, 30)], EMBER, outline=None)
    poly(d, [(29.5, 48), (29.5, 42), (32, 39), (34.5, 42), (34.5, 48)], OUTLINE, outline=None)
    return img


def icon_camp():
    img, d = badge()
    poly(d, [(12, 44), (25, 18), (38, 44)], BARK_LIGHT, width=1.2)
    poly(d, [(22, 44), (25, 32), (28, 44)], OUTLINE, outline=None)
    line(d, [(40, 46), (50, 42)], BARK, 2)
    line(d, [(40, 42), (50, 46)], BARK, 2)
    poly(d, [(41, 42), (45, 30), (49, 42)], EMBER, outline=None)
    poly(d, [(43, 42), (45, 35), (47, 42)], (236, 184, 92, 255), outline=None)
    return img


def icon_altar():
    img, d = badge()
    poly(d, [(16, 48), (19, 43), (45, 43), (48, 48)], STONE_DARK, width=1.2)
    poly(d, [(23, 43), (25, 33), (39, 33), (41, 43)], STONE, width=1.2)
    poly(d, [(18, 33), (20, 28), (44, 28), (46, 33)], STONE_LIGHT, width=1.2)
    poly(d, [(32, 9), (38, 20), (35, 27), (29, 27), (26, 20)], (92, 176, 146, 255), width=1.2)
    poly(d, [(32, 15), (35, 21), (32, 26), (29, 21)], (190, 236, 214, 255), outline=None)
    return img


def mountain(seed, snowy=False):
    """Большая гора для изометрической карты: несколько пиков, тёмная теневая сторона."""
    rng = random.Random(seed)
    img, d = canvas(96, 80)
    peaks = []
    for cx, top, half in [(30, 30, 26), (62, 22, 30), (46, 10, 26)]:
        cx += rng.uniform(-3, 3)
        top += rng.uniform(-3, 3)
        peaks.append((cx, top, half))
    for cx, top, half in peaks:
        base = 76
        left, right = (cx - half, base), (cx + half, base)
        tip = (cx, top)
        poly(d, [left, tip, right], STONE)
        # Теневая сторона справа (свет с северо-запада).
        poly(d, [tip, right, (cx + half * 0.15, base)], STONE_DARK, outline=None)
        # Хребты и трещины.
        line(d, [tip, (cx - half * 0.25, top + (base - top) * 0.45), (cx - half * 0.15, base - 6)], STONE_LIGHT, 1.2)
        line(d, [tip, (cx + half * 0.3, top + (base - top) * 0.5)], OUTLINE, 1)
        if snowy or top < 20:
            k = 0.32 if snowy else 0.2
            poly(d, [tip, (cx + half * k, top + (base - top) * k), (cx + half * k * 0.2, top + (base - top) * k * 0.7),
                     (cx - half * k * 0.5, top + (base - top) * k * 1.1), (cx - half * k, top + (base - top) * k)],
                 SNOW, outline=None)
        else:
            poly(d, [(cx - half * 0.9, base), (cx - half * 0.5, base - 12), (cx - half * 0.1, base - 6), (cx, base)],
                 MOSS_DARK, outline=None)
        line(d, [left, tip, right], OUTLINE, 1.6)
    return img


def squad_banner(seed):
    """Отряд игрока на карте: всадник со знаменем. Цвет флага задаётся в игре."""
    img, d = canvas(40, 56)
    # Конь.
    poly(d, [(8, 40), (12, 33), (27, 32), (32, 27), (36, 28), (34, 34), (30, 36), (29, 44), (27, 44), (26, 38),
             (15, 38), (14, 44), (12, 44), (11, 39)], (44, 36, 32, 255), width=1.2)
    # Всадник.
    poly(d, [(17, 33), (18, 22), (24, 22), (24, 33)], IRON_LIGHT, width=1.2)
    ellipse(d, [18, 15, 24, 22], STONE_LIGHT, width=1.2)
    line(d, [(19, 18.5), (23, 18.5)], OUTLINE, 1)
    # Древко и белый флаг (в игре он перекрашивается в цвет игрока).
    line(d, [(14, 42), (14, 4)], BARK_LIGHT, 1.6)
    poly(d, [(14, 5), (4, 7), (7, 11), (4, 15), (14, 14)], (235, 235, 235, 255), width=1.2)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for i in range(3):
        save(dead_tree(10 + i), "dead_tree_%d" % (i + 1))
        save(rotten_tree(20 + i), "rotten_tree_%d" % (i + 1))
        save(dark_pine(30 + i), "dark_pine_%d" % (i + 1))
        save(mossy_rock(40 + i), "mossy_rock_%d" % (i + 1))
    save(mountain(100), "mountain_1")
    save(mountain(101), "mountain_2")
    save(mountain(102, snowy=True), "mountain_snow")
    save(squad_banner(0), "squad")
    save(crag(50), "crag")
    save(crag(51, snowy=True), "crag_snow")
    save(mossy_rock(52, 40, 30, snowy=True), "rock_snow")
    for i in range(2):
        save(tombstone(60 + i), "tombstone_%d" % (i + 1))
        save(reeds(70 + i), "reeds_%d" % (i + 1), shadow=False)
        save(dry_grass(80 + i), "dry_grass_%d" % (i + 1), shadow=False)
    save(bones(90), "bones", shadow=False)
    icons = {"icon_castle": icon_castle, "icon_city": icon_city, "icon_mine": icon_mine,
             "icon_lumber": icon_lumber, "icon_ruins": icon_ruins, "icon_graveyard": icon_graveyard,
             "icon_tower": icon_tower, "icon_camp": icon_camp,
             "icon_altar": icon_altar}
    for name, fn in icons.items():
        save(fn(), name)
    print("Готово:", os.path.normpath(OUT))


if __name__ == "__main__":
    sys.exit(main())
