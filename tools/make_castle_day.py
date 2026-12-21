"""Дневная версия замка и отдельный слой огней.

Замок assets/Castle/Castle_Human.png собран из тайлов PVGames, огни в окнах
нарисованы прямо в картинке. Скрипт делает обычную попиксельную правку
(без генеративных моделей):

  Castle_Human_day.png     огни в окнах и факелы погашены: тёплые светлые
                           пиксели заменены тёмным стеклом, отсвет вокруг
                           приглушён;
  Castle_Human_lights.png  только огни: исходные пиксели окон и факелов
                           плюс мягкий ореол. Игра кладёт этот слой поверх
                           дневного замка ночью.

Запуск: python tools/make_castle_day.py [путь к Castle_Human.png]
Файлы появятся рядом с исходником. Они не коммитятся (папка в .gitignore).
Запись о правке есть в AI_CONTENT.md.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def dilate(mask, size):
    img = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8))
    return np.asarray(img.filter(ImageFilter.MaxFilter(size))).astype(np.float32) / 255


def blur(mask, radius):
    img = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8))
    return np.asarray(img.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255


def main(src):
    src = Path(src)
    im = np.asarray(Image.open(src).convert("RGBA")).astype(np.float32)
    rgb, alpha = im[..., :3], im[..., 3]
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    opaque = alpha > 0

    # Огонь: светлый тёплый пиксель (красный и зелёный заметно выше синего).
    # Красные знамёна не трогаем: у них зелёный низкий.
    core = (smoothstep(75, 115, r) * smoothstep(45, 75, g)
            * smoothstep(35, 65, r - b) * smoothstep(12, 30, g - b))
    core *= opaque
    # Отсвет: тёплые пиксели потемнее рядом с огнём (мостовая у ворот).
    warm = smoothstep(6, 30, r - b) * smoothstep(25, 60, r) * opaque
    near = blur(dilate(core, 9), 2)
    halo = np.clip(warm * near - core, 0, 1)

    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)

    # Днём: окна тёмные, как стекло, отсвет обесцвечен и чуть темнее.
    glass = np.stack([lum * 0.12 + 14, lum * 0.12 + 16, lum * 0.12 + 22], -1)
    neutral = np.repeat((lum * 0.8)[..., None], 3, -1) * np.array([0.86, 0.93, 1.1])
    keep = np.clip(1 - core - halo, 0, 1)[..., None]
    day = rgb * keep + glass * core[..., None] + neutral * halo[..., None]
    day_img = np.dstack([np.clip(day, 0, 255), alpha]).astype(np.uint8)
    Image.fromarray(day_img).save(src.with_name(src.stem + "_day.png"))

    # Ночью поверх дневного замка: исходные огни и мягкий ореол.
    light_a = np.clip(core + halo, 0, 1)
    glow = blur(core, 3) * 0.55
    glow_rgb = np.array([255, 190, 95], dtype=np.float32)
    out_a = light_a + glow * (1 - light_a)
    w_src = np.divide(light_a, out_a, out=np.zeros_like(out_a), where=out_a > 0)[..., None]
    out_rgb = rgb * w_src + glow_rgb * (1 - w_src)
    lights = np.dstack([np.clip(out_rgb, 0, 255), np.clip(out_a * 255, 0, 255)]).astype(np.uint8)
    Image.fromarray(lights).save(src.with_name(src.stem + "_lights.png"))
    print("готово:", src.with_name(src.stem + "_day.png"), src.with_name(src.stem + "_lights.png"))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "assets/Castle/Castle_Human.png")
