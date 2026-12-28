"""Прототипы бойцов охраны и каравана (ВРЕМЕННАЯ графика, см. AI_CONTENT.md).

Фигурки собраны из шариков и капсул и отрисованы этим скриптом: без нейросетей,
сторонних моделей и лицензий. Раскладка атласа бойца та же, что у персонажей
PVGames (scenes/battle/character_sheet.gd): 26 колонок x 8 направлений, кадр
160 x 160, ноги в точке (80, 122). Поэтому прототип заменяется настоящим
персонажем без кода: см. README, «Прототипы охраны: как заменить».

Запуск из корня проекта: python tools/make_prototype_units.py
Нужны numpy и Pillow.
"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from PIL.PngImagePlugin import PngInfo

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "prototype")
FRAME = 160
SS = 2
PX = 47.0  # пикселей кадра на метр
PITCH = math.radians(30)  # наклон камеры: круг на земле = эллипс 2:1
# Порядок направлений пака: юг, запад, восток, север, ЮЗ, СЗ, ЮВ, СВ (x вправо, y к зрителю).
DIRS = [(0, 1), (-1, 0), (1, 0), (0, -1), (-1, 1), (-1, -1), (1, 1), (1, -1)]
ANIMS = [("idle", 3), ("walk", 8), ("attack", 6), ("hurt", 3), ("death", 6)]
LIGHT = np.array([-0.5, 0.45, 0.74])
LIGHT /= np.linalg.norm(LIGHT)

BONE = (186, 176, 150)
RUST = (112, 78, 56)
IRON = (104, 108, 114)
DARK_IRON = (66, 68, 76)
LEATHER = (84, 62, 44)
WOOD = (104, 78, 52)
STEEL = (158, 162, 168)
GHOUL = (122, 128, 104)
RAG = (74, 62, 52)
ROBE = (92, 34, 38)
ROBE_DARK = (58, 24, 30)
GLOW = (120, 210, 170)
HORSE = (92, 70, 52)
CANVAS = (168, 154, 124)


class Body:
    """Набор шариков в координатах фигурки: x вперёд, y вправо, z вверх (метры)."""

    def __init__(self):
        self.balls = []

    def cap(self, a, b, r0, color, r1=None, glow=False):
        r1 = r0 if r1 is None else r1
        a, b = np.array(a, float), np.array(b, float)
        n = max(2, int(np.linalg.norm(b - a) / (max(0.012, min(r0, r1)) * 0.45)) + 1)
        for k in np.linspace(0, 1, n):
            self.balls.append((a + (b - a) * k, r0 + (r1 - r0) * k, color, glow))

    def ball(self, p, r, color, glow=False):
        self.balls.append((np.array(p, float), r, color, glow))

    def disc(self, c, normal_yaw, radius, color, rim):
        """Круглый щит: диск, повёрнутый на угол normal_yaw вокруг вертикали."""
        side = np.array([-math.sin(normal_yaw), math.cos(normal_yaw), 0])
        out = np.array([math.cos(normal_yaw), math.sin(normal_yaw), 0])
        c = np.array(c, float)
        for i in range(6):
            r = radius * i / 5
            n = max(1, int(math.tau * r / 0.035))
            for k in range(n):
                a = math.tau * k / n
                p = c + side * math.cos(a) * r + np.array([0, 0, 1]) * math.sin(a) * r
                self.ball(p + out * 0.05 * (1 - (i / 5) ** 2), 0.03, rim if i == 5 else color)
        self.ball(c + out * 0.07, 0.055, STEEL)


def lean(balls, angle, pivot_z=0.0):
    """Наклон тела вперёд (+) или назад (-) вокруг поперечной оси."""
    c, s = math.cos(angle), math.sin(angle)
    out = []
    for p, r, col, g in balls:
        x, z = p[0], p[2] - pivot_z
        out.append((np.array([x * c + z * s, p[1], max(r * 0.8, -x * s + z * c + pivot_z)]), r, col, g))
    return out


def render(balls, direction, shadow=(0.42, 0.30), size=FRAME, anchor=(80, 122)):
    n = size * SS
    depth = np.full((n, n), -1e9)
    rgb = np.zeros((n, n, 3))
    alpha = np.zeros((n, n), bool)
    fx, fy = np.array(direction) / np.hypot(*direction)
    scale = PX * SS
    for p, r, color, glow in balls:
        gx, gy = p[0] * fx - p[1] * fy, p[0] * fy + p[1] * fx
        cx = anchor[0] * SS + gx * scale
        cy = anchor[1] * SS + (gy * math.sin(PITCH) - p[2] * math.cos(PITCH)) * scale
        cz = (gy * math.cos(PITCH) + p[2] * math.sin(PITCH)) * scale
        rad = max(r * scale, 1.0)
        x0, x1 = max(0, int(cx - rad)), min(n, int(cx + rad) + 2)
        y0, y1 = max(0, int(cy - rad)), min(n, int(cy + rad) + 2)
        if x0 >= x1 or y0 >= y1:
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1]
        nx, ny = (xx - cx) / rad, (yy - cy) / rad
        d2 = nx * nx + ny * ny
        nz = np.sqrt(np.clip(1 - d2, 0, 1))
        z = cz + nz * rad
        hit = (d2 <= 1) & (z > depth[y0:y1, x0:x1])
        if not hit.any():
            continue
        lit = np.clip(nx * LIGHT[0] - ny * LIGHT[1] + nz * LIGHT[2], 0, 1)
        k = np.full_like(lit, 1.2) if glow else 0.30 + 0.85 * lit
        depth[y0:y1, x0:x1][hit] = z[hit]
        rgb[y0:y1, x0:x1][hit] = (np.array(color) * k[..., None])[hit]
        alpha[y0:y1, x0:x1] |= hit
    # Тёмный контур на силуэте и на перепадах глубины: фигурка читается на земле.
    edge = np.zeros((n, n), bool)
    for ax in (0, 1):
        for s in (1, -1):
            edge |= alpha & (np.roll(depth, s, ax) < depth - 0.09 * scale)
    rgb[edge] *= 0.42
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = np.clip(rgb, 0, 255)
    img[..., 3] = alpha * 255
    fig = Image.fromarray(img).resize((size, size), Image.LANCZOS)
    base = Image.new("RGBA", (size, size))
    rx, ry = shadow[0] * PX, shadow[1] * PX
    ImageDraw.Draw(base).ellipse([anchor[0] - rx, anchor[1] - ry, anchor[0] + rx, anchor[1] + ry], fill=(0, 0, 0, 120))
    base = base.filter(ImageFilter.GaussianBlur(2.5))
    base.alpha_composite(fig)
    return base


def pose(anim, k):
    """Поза кадра: шаг, взмах оружия (0 внизу, 1 над головой, -1 удар), наклон, дыхание."""
    p = {"step": 0.0, "arm": 0.0, "lean": 0.0, "bob": 0.0, "fall": 0.0}
    if anim == "idle":
        p["bob"] = [0.0, 0.008, 0.016][k]
    elif anim == "walk":
        p["step"] = math.sin(math.tau * k / 8)
        p["bob"] = 0.02 * abs(math.cos(math.tau * k / 8))
    elif anim == "attack":
        p["arm"] = [0.5, 1.0, 0.7, -0.6, -1.0, -0.4][k]
        p["lean"] = [-0.05, -0.12, 0.0, 0.2, 0.25, 0.1][k]
    elif anim == "hurt":
        p["lean"] = [-0.15, -0.28, -0.12][k]
    elif anim == "death":
        p["fall"] = [0.08, 0.22, 0.45, 0.72, 0.94, 1.0][k]
    return p


def hand_at(p, base, reach):
    """Кисть с оружием и направление оружия в плоскости «вперёд-вверх»."""
    a = p["arm"]
    if a >= 0:
        hand = np.array([base[0] + 0.02 * a, base[1], base[2] + 0.62 * a])
        ang = math.radians(35 + 75 * a)
    else:
        hand = np.array([base[0] + reach * -a, base[1], base[2] + 0.12])
        ang = math.radians(35 + 50 * a)
    return hand, np.array([math.cos(ang), 0, math.sin(ang)])


def legs(b, p, hip, r, color, foot, width=0.11):
    for s in (-1, 1):
        x = 0.24 * p["step"] * s
        lift = max(0.0, 0.10 * p["step"] * s) if p["step"] else 0.0
        knee = (x * 0.5 + 0.05, s * width, hip * 0.52)
        b.cap((0, s * width * 0.8, hip), knee, r, color)
        b.cap(knee, (x, s * width, 0.08 + lift * 0.4), r * 0.9, color)
        b.cap((x, s * width, 0.05 + lift * 0.4), (x + 0.12, s * width, 0.04 + lift * 0.4), 0.05, foot)


def ghoul(p):
    """Упырь: сгорбленный, длинные руки с когтями."""
    b = Body()
    z = p["bob"]
    legs(b, p, 0.62, 0.062, GHOUL, GHOUL, 0.13)
    b.cap((0, 0, 0.64 + z), (0.05, 0, 0.72 + z), 0.15, RAG)
    b.cap((0.02, 0, 0.75 + z), (0.24, 0, 1.12 + z), 0.13, GHOUL, 0.17)
    for i in range(4):
        b.ball((-0.09 + i * 0.075, 0, 0.90 + i * 0.105 + z), 0.045, BONE)
    b.ball((0.42, 0, 1.24 + z), 0.125, GHOUL)
    b.cap((0.45, 0, 1.18 + z), (0.55, 0, 1.15 + z), 0.07, GHOUL)
    for s in (-1, 1):
        b.ball((0.53, s * 0.055, 1.26 + z), 0.022, (220, 170, 70), True)
        a = p["arm"]
        sh = np.array([0.24, s * 0.21, 1.12 + z])
        swing = -0.2 * p["step"] * s
        if a >= 0:
            hand = np.array([0.36 + swing + 0.12 * a, s * 0.27, 0.52 + 0.95 * a + z])
        else:
            hand = np.array([0.40 - 0.42 * a, s * 0.10, 0.85 + z])
        elbow = (sh + hand) / 2 + np.array([-0.08, s * 0.08, 0.0])
        b.cap(sh, elbow, 0.052, GHOUL)
        b.cap(elbow, hand, 0.045, GHOUL)
        tip = np.array([0.13, 0, -0.10 if a <= 0 else 0.10])
        for f in (-1, 0, 1):
            b.cap(hand, hand + tip + np.array([0, f * 0.05, 0]), 0.018, BONE, 0.010)
    return b.balls


def bone_guard(p):
    """Костяной страж: скелет с копьём и щитом."""
    b = Body()
    z = p["bob"]
    legs(b, p, 0.82, 0.035, BONE, BONE)
    b.cap((0, -0.10, 0.84 + z), (0, 0.10, 0.84 + z), 0.065, BONE)
    b.cap((0, 0, 0.84 + z), (0, 0, 1.38 + z), 0.036, BONE)
    for i in range(4):
        w = 0.135 + 0.012 * i
        for t in np.linspace(0, math.tau, 26):
            b.ball((0.10 * math.cos(t) + 0.02, w * math.sin(t), 1.03 + i * 0.09 + z), 0.021, BONE)
    b.cap((0, -0.20, 1.38 + z), (0, 0.20, 1.38 + z), 0.04, RUST)
    b.ball((0.03, 0, 1.60 + z), 0.115, BONE)
    b.cap((0.09, 0, 1.51 + z), (0.12, 0, 1.51 + z), 0.055, BONE)
    for s in (-1, 1):
        b.ball((0.125, s * 0.045, 1.60 + z), 0.030, (20, 16, 16))
    b.cap((0.0, 0, 1.67 + z), (0.0, 0, 1.71 + z), 0.118, RUST, 0.085)
    hand, d = hand_at(p, np.array([0.18, 0.25, 1.02 + z]), 0.42)
    if p["arm"] == 0:
        d = np.array([0.12, 0, 0.99])
    elif p["arm"] < 0:
        d = np.array([0.99, 0, -0.08])
    b.cap((0, 0.20, 1.36 + z), hand, 0.030, BONE)
    b.cap(hand - d * 0.75, hand + d * 0.75, 0.020, WOOD)
    b.cap(hand + d * 0.75, hand + d * 0.98, 0.042, STEEL, 0.008)
    b.cap((0, -0.20, 1.36 + z), (0.20, -0.27, 1.08 + z), 0.030, BONE)
    b.disc((0.24, -0.27, 1.06 + z), -0.35, 0.25, WOOD, RUST)
    return b.balls


def cultist(p):
    """Культист: балахон, капюшон, кривой нож и светящаяся чаша."""
    b = Body()
    z = p["bob"]
    st = p["step"]
    b.cap((0.04 * st, 0, 0.20), (0, 0, 1.02 + z), 0.26, ROBE, 0.17)
    b.cap((0, 0, 1.02 + z), (0.02, 0, 1.36 + z), 0.17, ROBE, 0.17)
    for s in (-1, 1):
        b.cap((0.18 * st * s, s * 0.10, 0.05), (0.18 * st * s + 0.14, s * 0.10, 0.05), 0.05, LEATHER)
    for t in np.linspace(0, math.tau, 30):
        b.ball((0.175 * math.cos(t), 0.175 * math.sin(t), 0.98 + z), 0.024, (150, 126, 70))
    b.cap((0.20, 0, 0.94 + z), (0.27, 0, 0.40), 0.035, ROBE_DARK)
    b.ball((0.02, 0, 1.58 + z), 0.155, ROBE)
    b.cap((-0.04, 0, 1.66 + z), (-0.15, 0, 1.74 + z), 0.09, ROBE, 0.03)
    b.ball((0.10, 0, 1.56 + z), 0.105, (18, 12, 14))
    for s in (-1, 1):
        b.ball((0.198, s * 0.04, 1.585 + z), 0.018, GLOW, True)
    hand, d = hand_at(p, np.array([0.24, 0.24, 1.02 + z]), 0.36)
    b.cap((0, 0.17, 1.34 + z), hand, 0.065, ROBE, 0.085)
    b.ball(hand + d * 0.05, 0.045, (150, 120, 98))
    b.cap(hand + d * 0.08, hand + d * 0.42, 0.024, STEEL, 0.010)
    off = np.array([0.27, -0.20, 1.06 + z])
    b.cap((0, -0.17, 1.34 + z), off, 0.065, ROBE, 0.085)
    b.cap(off + [0.05, 0, 0.02], off + [0.05, 0, 0.09], 0.045, DARK_IRON, 0.075)
    b.ball(off + [0.05, 0, 0.15], 0.055, GLOW, True)
    return b.balls


def crypt_knight(p):
    """Склепный рыцарь: крупный, в тёмных латах, с двуручным мечом."""
    b = Body()
    z = p["bob"]
    legs(b, p, 0.92, 0.095, DARK_IRON, IRON, 0.14)
    b.cap((0, 0, 0.92 + z), (0, 0, 1.08 + z), 0.20, LEATHER, 0.19)
    b.cap((0, 0, 1.14 + z), (0.02, 0, 1.46 + z), 0.20, DARK_IRON, 0.24)
    b.cap((0.18, 0, 0.95 + z), (0.20, 0, 0.55 + z), 0.075, ROBE_DARK)
    for s in np.linspace(-0.2, 0.2, 7):
        b.cap((-0.17, s, 1.50 + z), (-0.30 - 0.05 * p["step"], s * 1.4, 0.30), 0.045, ROBE_DARK)
    for s in (-1, 1):
        b.ball((0, s * 0.31, 1.52 + z), 0.145, IRON)
        b.cap((0, s * 0.33, 1.63 + z), (0, s * 0.40, 1.76 + z), 0.030, BONE, 0.008)
    b.cap((0.02, 0, 1.76 + z), (0.02, 0, 1.86 + z), 0.135, DARK_IRON, 0.12)
    b.cap((0.145, -0.075, 1.80 + z), (0.145, 0.075, 1.80 + z), 0.020, (230, 90, 50), glow=True)
    for s in (-1, 1):
        b.cap((0.0, s * 0.12, 1.88 + z), (0.02, s * 0.23, 2.02 + z), 0.035, BONE, 0.010)
    hand, d = hand_at(p, np.array([0.30, 0.12, 1.12 + z]), 0.30)
    if p["arm"] == 0:
        d = np.array([0.45, 0, 0.89])
    b.cap((0, 0.31, 1.46 + z), hand, 0.080, DARK_IRON)
    b.cap((0, -0.31, 1.46 + z), hand - d * 0.13, 0.080, DARK_IRON)
    b.cap(hand - d * 0.22, hand + d * 0.10, 0.028, LEATHER)
    for s in (-1, 1):
        b.cap(hand + d * 0.11, hand + d * 0.11 + np.array([0, s * 0.16, 0]), 0.028, RUST)
    b.cap(hand + d * 0.12, hand + d * 1.02, 0.042, STEEL, 0.020)
    return b.balls


def caravan(k):
    """Крытая повозка с лошадью. Крутятся ноги, повозка чуть качается."""
    b = Body()
    ph = math.tau * k / 4
    bob = 0.012 * math.sin(ph * 2)
    b.cap((0.62, 0, 0.80), (1.18, 0, 0.82), 0.17, HORSE)
    b.cap((1.22, 0, 0.90), (1.42, 0, 1.22), 0.10, HORSE)
    b.cap((1.42, 0, 1.24), (1.62, 0, 1.12), 0.085, HORSE, 0.055)
    b.cap((1.20, 0, 1.04), (1.36, 0, 1.33), 0.045, (44, 34, 28))
    b.cap((0.48, 0, 0.86), (0.38, 0, 0.45), 0.040, (44, 34, 28))
    for i, (x, s) in enumerate([(0.62, -1), (0.62, 1), (1.18, -1), (1.18, 1)]):
        sw = 0.17 * math.sin(ph + (math.pi if i in (1, 2) else 0))
        b.cap((x, s * 0.10, 0.72), (x + sw, s * 0.10, 0.06), 0.052, HORSE, 0.038)
    for s in (-1, 1):
        b.cap((0.30, s * 0.22, 0.50), (1.10, s * 0.19, 0.66), 0.022, WOOD)
        for t in np.linspace(0, math.tau, 40):
            b.ball((-0.38 + 0.30 * math.cos(t), s * 0.40, 0.31 + 0.30 * math.sin(t)), 0.032, LEATHER)
        for q in range(4):
            a = ph / 4 + q * math.pi / 4
            v = np.array([math.cos(a), 0, math.sin(a)]) * 0.29
            b.cap(np.array([-0.38, s * 0.40, 0.31]) - v, np.array([-0.38, s * 0.40, 0.31]) + v, 0.018, WOOD)
    for y in np.linspace(-0.30, 0.30, 7):
        b.cap((-0.95, y, 0.55 + bob), (0.28, y, 0.55 + bob), 0.06, WOOD)
    for x in np.linspace(-0.88, 0.14, 15):
        for t in np.linspace(0, math.pi, 16):
            shade = 0.88 if int((x + 1) * 9) % 3 == 0 else 1.0
            b.ball((x, 0.34 * math.cos(t), 0.72 + 0.46 * math.sin(t) + bob), 0.06, tuple(c * shade for c in CANVAS))
    return b.balls


def save(img, *path):
    full = os.path.join(OUT, *path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    info = PngInfo()
    info.add_text("Comment", "PLACEHOLDER: code-generated prototype art, replace before release (see AI_CONTENT.md)")
    img.save(full, pnginfo=info)


def make_unit(name):
    build = UNITS[name]
    atlas = Image.new("RGBA", (sum(n for _, n in ANIMS) * FRAME, 8 * FRAME))
    col = 0
    for anim, count in ANIMS:
        for k in range(count):
            p = pose(anim, k)
            balls = build(p)
            if p["lean"]:
                balls = lean(balls, p["lean"], 0.5)
            if p["fall"]:
                balls = lean(balls, -p["fall"] * math.pi / 2)
            for row, d in enumerate(DIRS):
                atlas.paste(render(balls, d), (col * FRAME, row * FRAME))
            col += 1
    save(atlas, name, "battle_atlas.png")


def make_caravan():
    """Лист каравана: 8 направлений (строки) x 4 кадра."""
    sheet = Image.new("RGBA", (4 * FRAME, 8 * FRAME))
    for k in range(4):
        balls = caravan(k)
        for row, d in enumerate(DIRS):
            sheet.paste(render(balls, d, (0.95, 0.5)), (k * FRAME, row * FRAME))
    save(sheet, "caravan", "caravan.png")


UNITS = {"ghoul": ghoul, "bone_guard": bone_guard, "cultist": cultist, "crypt_knight": crypt_knight}


def main():
    with ProcessPoolExecutor() as pool:
        jobs = [pool.submit(make_unit, name) for name in UNITS] + [pool.submit(make_caravan)]
        for job in jobs:
            job.result()
    print("Готово:", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
