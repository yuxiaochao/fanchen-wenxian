#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
《凡尘问仙》原创东方仙侠 2D 像素美术与古风五声音频资产生成器
生成高细节多层着色像素瓦片、中式飞檐建筑、四方向角色帧动画、妖兽图集、法术特效、24x24图标、UI边框及古琴五声音效。
"""

import math
import os
import random
import struct
import wave
from PIL import Image, ImageDraw

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(BASE_DIR, "assets")


def ensure_dir(path: str) -> None:
    os.makedirs(path, exist_ok=True)


def clamp(v: int) -> int:
    return max(0, min(255, int(v)))


def shade(rgba, factor: float):
    return (
        clamp(rgba[0] * factor),
        clamp(rgba[1] * factor),
        clamp(rgba[2] * factor),
        rgba[3] if len(rgba) > 3 else 255,
    )


def px(img: Image.Image, x: float, y: float, color):
    ix, iy = int(round(x)), int(round(y))
    if 0 <= ix < img.width and 0 <= iy < img.height:
        img.putpixel((ix, iy), color)


def rect(img: Image.Image, x0: int, y0: int, x1: int, y1: int, color):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, color)


def circle_fill(img: Image.Image, cx: float, cy: float, r: float, color):
    icx, icy = int(cx), int(cy)
    ir = int(math.ceil(r))
    for dy in range(-ir, ir + 1):
        for dx in range(-ir, ir + 1):
            if dx * dx + dy * dy <= r * r:
                px(img, icx + dx, icy + dy, color)


def outline_non_transparent(img: Image.Image, outline_col=(20, 18, 28, 255)):
    w, h = img.size
    src = img.load()
    to_set = []
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                        to_set.append((x, y))
                        break
    for x, y in to_set:
        px(img, x, y, outline_col)


# =====================================================================
# 1. 地形瓦片生成 (32x32 x 4 变体条带 128x32)
# =====================================================================
def generate_tilesets():
    out_dir = os.path.join(ASSETS, "tilesets")
    ensure_dir(out_dir)
    rng = random.Random(20261215)

    # 1) 青石村灵草甸 grass_tiles.png (128x32, 4 tiles)
    grass = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    base_greens = [(78, 126, 68, 255), (72, 118, 63, 255), (84, 132, 72, 255)]
    for t in range(4):
        ox = t * 32
        for y in range(32):
            for x in range(32):
                c = base_greens[(x * 3 + y * 5 + t) % len(base_greens)]
                noise = rng.randint(-6, 6)
                px(grass, ox + x, y, (clamp(c[0] + noise), clamp(c[1] + noise), clamp(c[2] + noise), 255))
        # 草叶簇
        for _ in range(14):
            gx = ox + rng.randint(2, 29)
            gy = rng.randint(3, 29)
            px(grass, gx, gy, (52, 92, 48, 255))
            px(grass, gx, gy - 1, (104, 162, 86, 255))
            px(grass, gx + 1, gy - 1, (118, 178, 96, 255))
        # 点缀野花或碎石
        if t in (1, 3):
            for _ in range(3):
                fx = ox + rng.randint(4, 27)
                fy = rng.randint(4, 27)
                col = (242, 226, 138, 255) if t == 1 else (196, 235, 245, 255)
                px(grass, fx, fy, col)
                px(grass, fx + 1, fy, (255, 250, 220, 255))
    grass.save(os.path.join(out_dir, "grass_tiles.png"))

    # 2) 落霞森林苔藓地表 forest_floor.png (128x32)
    forest = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for t in range(4):
        ox = t * 32
        for y in range(32):
            for x in range(32):
                n = rng.randint(-7, 7)
                c = (48 + n, 86 + n, 56 + n, 255)
                px(forest, ox + x, y, c)
        for _ in range(16):
            gx = ox + rng.randint(2, 29)
            gy = rng.randint(2, 29)
            px(forest, gx, gy, (35, 65, 42, 255))
            px(forest, gx + 1, gy - 1, (76, 130, 78, 255))
        # 落叶
        for _ in range(4):
            lx = ox + rng.randint(3, 28)
            ly = rng.randint(3, 28)
            px(forest, lx, ly, (168, 114, 58, 255))
            px(forest, lx + 1, ly, (192, 136, 68, 255))
    forest.save(os.path.join(out_dir, "forest_floor.png"))

    # 3) 隐雾山脉青岩地表 mountain_floor.png (128x32)
    mtn = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for t in range(4):
        ox = t * 32
        for y in range(32):
            for x in range(32):
                n = rng.randint(-8, 8)
                px(mtn, ox + x, y, (88 + n, 96 + n, 108 + n, 255))
        # 岩层裂纹与寒苔
        for _ in range(5):
            cx = ox + rng.randint(3, 25)
            cy = rng.randint(4, 27)
            for k in range(rng.randint(3, 6)):
                px(mtn, cx + k, cy + (k % 2), (58, 64, 74, 255))
                px(mtn, cx + k, cy + (k % 2) - 1, (116, 125, 138, 255))
        if t % 2 == 0:
            px(mtn, ox + 12, 18, (76, 122, 102, 255))
            px(mtn, ox + 13, 18, (92, 144, 118, 255))
    mtn.save(os.path.join(out_dir, "mountain_floor.png"))

    # 4) 古修洞府阵纹石砖 cave_floor.png (128x32)
    cave = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for t in range(4):
        ox = t * 32
        for y in range(32):
            for x in range(32):
                n = rng.randint(-5, 5)
                is_seam = (x in (0, 15, 31)) or (y in (0, 15, 31))
                if is_seam:
                    px(cave, ox + x, y, (34, 38, 48, 255))
                elif x in (1, 16) or y in (1, 16):
                    px(cave, ox + x, y, (72 + n, 78 + n, 94 + n, 255))
                else:
                    px(cave, ox + x, y, (54 + n, 60 + n, 74 + n, 255))
        if t == 2:
            # 微光古符文刻痕
            for rx, ry in ((7, 7), (8, 7), (8, 8), (9, 8), (23, 23), (24, 23), (23, 24)):
                px(cave, ox + rx, ry, (76, 178, 192, 255))
    cave.save(os.path.join(out_dir, "cave_floor.png"))

    # 5) 坊市与青玄宗青玉石板 market_pavement.png (128x32)
    mkt = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for t in range(4):
        ox = t * 32
        for y in range(32):
            for x in range(32):
                n = rng.randint(-4, 4)
                border = (x == 0 or y == 0 or x == 31 or y == 31)
                inner_frame = (x in (2, 29) and 2 <= y <= 29) or (y in (2, 29) and 2 <= x <= 29)
                if border:
                    px(mkt, ox + x, y, (88, 96, 102, 255))
                elif inner_frame and t % 2 == 0:
                    px(mkt, ox + x, y, (148, 164, 166, 255))
                else:
                    px(mkt, ox + x, y, (126 + n, 138 + n, 142 + n, 255))
    mkt.save(os.path.join(out_dir, "market_pavement.png"))

    # 6) 乡间黄土石径 dirt_path.png (32x32)
    dirt = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y in range(32):
        for x in range(32):
            n = rng.randint(-7, 7)
            px(dirt, x, y, (146 + n, 118 + n, 82 + n, 255))
    for sx, sy in ((7, 9), (21, 14), (13, 25)):
        circle_fill(dirt, sx, sy, 2.2, (124, 118, 108, 255))
        px(dirt, sx - 1, sy - 1, (158, 152, 140, 255))
    dirt.save(os.path.join(out_dir, "dirt_path.png"))

    # 7) 碧波灵溪 water_tile.png (128x32, 4动画帧)
    water = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        ox = f * 32
        for y in range(32):
            for x in range(32):
                wave_val = math.sin((x + f * 4) * 0.4) + math.cos((y - f * 3) * 0.35)
                if wave_val > 1.25:
                    col = (168, 230, 238, 255)
                elif wave_val > 0.3:
                    col = (72, 158, 182, 255)
                else:
                    col = (48, 122, 152, 255)
                px(water, ox + x, y, col)
    water.save(os.path.join(out_dir, "water_tile.png"))

    # 8) 悬崖山壁 & 洞府石墙 cliff_wall.png, cave_wall.png (32x32)
    cliff = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y in range(32):
        for x in range(32):
            n = rng.randint(-6, 6)
            if y < 6:
                px(cliff, x, y, (98 + n, 114 + n, 88 + n, 255))
            else:
                stripe = ((x // 6 + y // 8) % 3) * 8
                px(cliff, x, y, (64 + stripe + n, 68 + stripe + n, 78 + stripe + n, 255))
        if y == 6:
            for x in range(32):
                px(cliff, x, y, (42, 46, 54, 255))
    cliff.save(os.path.join(out_dir, "cliff_wall.png"))

    cwall = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y in range(32):
        for x in range(32):
            n = rng.randint(-5, 5)
            mortar = (y % 8 == 0) or ((x + (y // 8) * 8) % 16 == 0)
            if mortar:
                px(cwall, x, y, (22, 25, 34, 255))
            elif y < 5:
                px(cwall, x, y, (68 + n, 76 + n, 96 + n, 255))
            else:
                px(cwall, x, y, (44 + n, 50 + n, 66 + n, 255))
    for rx in range(8, 24, 4):
        px(cwall, rx, 16, (66, 190, 205, 255))
    cwall.save(os.path.join(out_dir, "cave_wall.png"))

    # 9) 木桥 wooden_bridge.png (32x32)
    bridge = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y in range(32):
        for x in range(32):
            if y in (0, 1, 30, 31):
                px(bridge, x, y, (92, 58, 32, 255))
            elif y in (2, 29):
                px(bridge, x, y, (148, 102, 58, 255))
            elif x % 8 == 0:
                px(bridge, x, y, (78, 48, 26, 255))
            else:
                n = rng.randint(-5, 5)
                px(bridge, x, y, (132 + n, 88 + n, 48 + n, 255))
    bridge.save(os.path.join(out_dir, "wooden_bridge.png"))


# =====================================================================
# 2. 东方仙侠建筑与场景交互物 (assets/environments/)
# =====================================================================
def generate_environments():
    out_dir = os.path.join(ASSETS, "environments")
    ensure_dir(out_dir)
    rng = random.Random(8888)

    # 1) 青石村古风瓦舍 house_village.png (96x96)
    house = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    # 地面阴影
    rect(house, 10, 82, 86, 90, (0, 0, 0, 85))
    # 台基
    rect(house, 14, 76, 82, 84, (112, 116, 122, 255))
    rect(house, 14, 76, 82, 77, (148, 152, 158, 255))
    # 白墙与木柱
    rect(house, 18, 42, 78, 75, (226, 220, 206, 255))
    for wx in (18, 19, 77, 78, 38, 58):
        rect(house, wx, 42, wx + 1, 75, (96, 60, 36, 255))
    # 双扇木门与红灯笼
    rect(house, 42, 52, 54, 75, (118, 72, 42, 255))
    rect(house, 48, 52, 48, 75, (68, 38, 20, 255))
    # 木格花窗
    for cx in (24, 63):
        rect(house, cx, 52, cx + 10, 63, (88, 54, 32, 255))
        rect(house, cx + 2, 54, cx + 8, 61, (242, 214, 148, 255))
        rect(house, cx + 5, 54, cx + 5, 61, (88, 54, 32, 255))
        rect(house, cx + 2, 57, cx + 8, 57, (88, 54, 32, 255))
    # 红灯笼
    circle_fill(house, 36, 50, 3.2, (218, 52, 42, 255))
    px(house, 36, 50, (255, 220, 120, 255))
    # 灰青瓦飞檐屋顶
    for ry in range(14, 45):
        half_w = int(20 + (ry - 14) * 1.65)
        eave_lift = 2 if ry > 39 else 0
        for rx in range(48 - half_w - eave_lift, 48 + half_w + eave_lift):
            tile_rib = (rx % 5 == 0)
            col = (58, 70, 84, 255) if tile_rib else (78, 92, 108, 255)
            if ry < 17:
                col = (106, 120, 136, 255)
            elif ry > 41:
                col = (118, 132, 148, 255)
            px(house, rx, ry, col)
    outline_non_transparent(house)
    house.save(os.path.join(out_dir, "house_village.png"))

    # 2) 青云坊市重檐仙阁 pavilion_market.png (112x112)
    pav = Image.new("RGBA", (112, 112), (0, 0, 0, 0))
    rect(pav, 10, 96, 102, 106, (0, 0, 0, 95))
    rect(pav, 14, 88, 98, 98, (132, 140, 146, 255))
    # 一层朱漆柱与雕花墙
    rect(pav, 20, 54, 92, 87, (234, 224, 204, 255))
    for px_col in (20, 38, 74, 90):
        rect(pav, px_col, 54, px_col + 3, 87, (172, 44, 38, 255))
    rect(pav, 46, 62, 66, 87, (84, 46, 28, 255))
    # 金匾额
    rect(pav, 43, 47, 69, 55, (42, 34, 28, 255))
    rect(pav, 44, 48, 68, 54, (224, 184, 72, 255))
    # 一层飞檐（青碧琉璃瓦）
    for ry in range(38, 53):
        hw = int(34 + (ry - 38) * 1.4)
        for rx in range(56 - hw, 56 + hw):
            col = (38, 108, 112, 255) if rx % 5 == 0 else (56, 138, 138, 255)
            if ry == 52:
                col = (218, 182, 84, 255)
            px(pav, rx, ry, col)
    # 二层楼阁与重檐顶
    rect(pav, 28, 24, 84, 38, (222, 212, 192, 255))
    for px_col in (28, 55, 81):
        rect(pav, px_col, 24, px_col + 2, 38, (172, 44, 38, 255))
    for ry in range(8, 26):
        hw = int(12 + (ry - 8) * 1.9)
        for rx in range(56 - hw, 56 + hw):
            col = (38, 108, 112, 255) if rx % 4 == 0 else (64, 152, 148, 255)
            if ry < 11:
                col = (228, 190, 88, 255)
            px(pav, rx, ry, col)
    # 双侧灵灯
    for lx in (18, 94):
        circle_fill(pav, lx, 55, 3.5, (236, 72, 48, 255))
        circle_fill(pav, lx, 55, 1.5, (255, 236, 140, 255))
    outline_non_transparent(pav)
    pav.save(os.path.join(out_dir, "pavilion_market.png"))

    # 3) 后山残破古祠 ancient_shrine.png (96x96)
    shrine = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    rect(shrine, 14, 80, 82, 88, (0, 0, 0, 80))
    rect(shrine, 16, 72, 80, 82, (92, 98, 100, 255))
    rect(shrine, 22, 40, 74, 72, (118, 122, 118, 255))
    rect(shrine, 40, 48, 56, 72, (36, 40, 48, 255))
    # 苔藓痕迹
    for _ in range(25):
        mx = rng.randint(20, 75)
        my = rng.randint(36, 78)
        px(shrine, mx, my, (74, 126, 72, 255))
        px(shrine, mx + 1, my, (88, 142, 82, 255))
    for ry in range(16, 42):
        hw = int(14 + (ry - 16) * 1.45)
        for rx in range(48 - hw, 48 + hw):
            col = (66, 74, 80, 255) if rx % 5 == 0 else (86, 94, 100, 255)
            px(shrine, rx, ry, col)
    # 测灵青石碑与香炉微光
    rect(shrine, 45, 56, 51, 70, (68, 152, 168, 255))
    px(shrine, 48, 61, (168, 245, 255, 255))
    outline_non_transparent(shrine)
    shrine.save(os.path.join(out_dir, "ancient_shrine.png"))

    # 4) 青玄宗白玉山门牌坊 sect_gate.png (128x112)
    gate = Image.new("RGBA", (128, 112), (0, 0, 0, 0))
    rect(gate, 12, 96, 116, 104, (0, 0, 0, 80))
    for gx in (20, 44, 80, 104):
        rect(gate, gx, 34, gx + 6, 98, (228, 236, 240, 255))
        rect(gate, gx + 1, 34, gx + 2, 98, (246, 250, 252, 255))
        rect(gate, gx - 2, 92, gx + 8, 99, (186, 198, 206, 255))
    # 横梁与牌匾
    rect(gate, 18, 36, 112, 43, (192, 210, 220, 255))
    rect(gate, 46, 28, 84, 38, (54, 122, 148, 255))
    rect(gate, 48, 30, 82, 36, (238, 204, 106, 255))
    # 主飞檐与两侧副檐
    for ry in range(12, 29):
        hw = int(18 + (ry - 12) * 1.4)
        for rx in range(65 - hw, 65 + hw):
            px(gate, rx, ry, (58, 146, 176, 255) if rx % 4 else (38, 106, 134, 255))
    for cx_wing in (33, 96):
        for ry in range(22, 36):
            hw = int(10 + (ry - 22) * 1.1)
            for rx in range(cx_wing - hw, cx_wing + hw):
                px(gate, rx, ry, (58, 146, 176, 255) if rx % 4 else (38, 106, 134, 255))
    outline_non_transparent(gate)
    gate.save(os.path.join(out_dir, "sect_gate.png"))

    # 5) 古修洞府封印石门 cave_portal.png (80x80)
    portal = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
    circle_fill(portal, 40, 46, 32, (64, 70, 82, 255))
    rect(portal, 12, 46, 68, 74, (64, 70, 82, 255))
    circle_fill(portal, 40, 48, 21, (20, 28, 42, 255))
    rect(portal, 20, 48, 60, 74, (20, 28, 42, 255))
    # 灵纹光环
    for deg in range(0, 360, 12):
        rad = math.radians(deg)
        rx = int(40 + math.cos(rad) * 24)
        ry = int(48 + math.sin(rad) * 24)
        if ry <= 72:
            px(portal, rx, ry, (88, 226, 240, 255))
            px(portal, rx + 1, ry, (156, 248, 255, 255))
    outline_non_transparent(portal)
    portal.save(os.path.join(out_dir, "cave_portal.png"))

    # 6) 迎客古松 pine_tree.png (64x80)
    pine = Image.new("RGBA", (64, 80), (0, 0, 0, 0))
    circle_fill(pine, 32, 72, 14, (0, 0, 0, 75))
    # 苍劲树干
    for y in range(38, 73):
        shift = int(math.sin(y * 0.15) * 3)
        rect(pine, 28 + shift, y, 35 + shift, y, (92, 58, 36, 255))
        px(pine, 29 + shift, y, (124, 82, 52, 255))
    # 分层松针冠
    canopies = [(32, 20, 15), (20, 30, 12), (44, 28, 13), (32, 34, 14)]
    for cx, cy, cr in canopies:
        circle_fill(pine, cx, cy + 2, cr, (32, 68, 46, 255))
        circle_fill(pine, cx, cy, cr - 1, (48, 98, 62, 255))
        circle_fill(pine, cx - 2, cy - 3, cr * 0.55, (74, 136, 84, 255))
    outline_non_transparent(pine)
    pine.save(os.path.join(out_dir, "pine_tree.png"))

    # 7) 翠竹丛 bamboo_clump.png (48x80)
    bamboo = Image.new("RGBA", (48, 80), (0, 0, 0, 0))
    circle_fill(bamboo, 24, 73, 11, (0, 0, 0, 65))
    for sx in (15, 23, 31):
        for y in range(14, 73):
            col = (54, 128, 64, 255) if y % 9 != 0 else (112, 178, 102, 255)
            rect(bamboo, sx, y, sx + 2, y, col)
            px(bamboo, sx, y, (88, 168, 92, 255))
        # 竹叶簇
        for ly in (14, 24, 34):
            circle_fill(bamboo, sx + (3 if sx > 23 else -3), ly, 6.5, (46, 116, 58, 255))
            circle_fill(bamboo, sx + (2 if sx > 23 else -2), ly - 2, 4.5, (86, 168, 88, 255))
    outline_non_transparent(bamboo)
    bamboo.save(os.path.join(out_dir, "bamboo_clump.png"))

    # 8) 采集节点与宝箱机关
    # 灵草 spirit_herb_node.png (32x32)
    sherb = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    circle_fill(sherb, 16, 24, 7, (60, 180, 190, 55))
    for angle, dx in ((-1, -4), (0, 0), (1, 4)):
        for k in range(10):
            px(sherb, 16 + dx + angle * (k // 3), 25 - k, (58, 198, 168, 255))
            px(sherb, 17 + dx + angle * (k // 3), 25 - k, (124, 242, 224, 255))
    px(sherb, 16, 13, (255, 244, 160, 255))
    px(sherb, 12, 16, (255, 244, 160, 255))
    px(sherb, 21, 15, (255, 244, 160, 255))
    outline_non_transparent(sherb)
    sherb.save(os.path.join(out_dir, "spirit_herb_node.png"))

    # 凡药 mortal_herb_node.png (32x32)
    mherb = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for dx in (-4, 0, 4):
        for k in range(8):
            px(mherb, 16 + dx, 25 - k, (72, 148, 64, 255))
            px(mherb, 17 + dx, 25 - k, (106, 184, 88, 255))
    circle_fill(mherb, 16, 16, 2.2, (242, 236, 190, 255))
    outline_non_transparent(mherb)
    mherb.save(os.path.join(out_dir, "mortal_herb_node.png"))

    # 灵矿脉 ore_vein_node.png (32x32)
    ore = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    circle_fill(ore, 16, 21, 9, (78, 82, 94, 255))
    circle_fill(ore, 14, 19, 6, (102, 108, 122, 255))
    for cx, cy in ((12, 18), (18, 16), (20, 21), (15, 22)):
        rect(ore, cx, cy, cx + 2, cy + 2, (86, 206, 238, 255))
        px(ore, cx, cy, (210, 250, 255, 255))
    outline_non_transparent(ore)
    ore.save(os.path.join(out_dir, "ore_vein_node.png"))

    # 宝箱 chest_closed.png / chest_open.png (32x32)
    for is_open in (False, True):
        ch = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        rect(ch, 6, 14 if not is_open else 16, 25, 26, (124, 68, 36, 255))
        rect(ch, 6, 14, 25, 17, (156, 92, 48, 255) if not is_open else (52, 32, 20, 255))
        if is_open:
            rect(ch, 6, 8, 25, 13, (142, 82, 42, 255))
            rect(ch, 10, 15, 21, 17, (248, 216, 96, 255))
        # 铜边与玉锁
        for bx in (7, 24):
            rect(ch, bx, 14, bx + 1, 26, (208, 168, 72, 255))
        rect(ch, 14, 17, 17, 20, (92, 224, 196, 255))
        outline_non_transparent(ch)
        ch.save(os.path.join(out_dir, "chest_open.png" if is_open else "chest_closed.png"))

    # 五行石碑 element_pillar.png (160x48, 5枚 32x48: 金木水火土)
    pillars = Image.new("RGBA", (160, 48), (0, 0, 0, 0))
    elem_cols = [
        (244, 212, 98, 255),   # 金
        (92, 220, 118, 255),   # 木
        (86, 186, 246, 255),   # 水
        (246, 102, 72, 255),   # 火
        (206, 158, 92, 255),   # 土
    ]
    for idx, ecol in enumerate(elem_cols):
        ox = idx * 32
        rect(pillars, ox + 8, 38, ox + 23, 44, (74, 80, 92, 255))
        rect(pillars, ox + 10, 10, ox + 21, 38, (96, 104, 118, 255))
        circle_fill(pillars, ox + 15, 10, 5.5, (112, 120, 134, 255))
        # 核心符印光纹
        rect(pillars, ox + 14, 16, ox + 17, 30, ecol)
        rect(pillars, ox + 12, 21, ox + 19, 23, ecol)
    outline_non_transparent(pillars)
    pillars.save(os.path.join(out_dir, "element_pillar.png"))

    # 机关地砖 trap_tile.png (64x32: 0=休眠, 1=喷发烈焰毒刺)
    trap = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    for st in range(2):
        ox = st * 32
        rect(trap, ox + 4, 4, ox + 27, 27, (68, 62, 58, 255))
        rect(trap, ox + 7, 7, ox + 24, 24, (44, 40, 38, 255))
        for hx in (10, 16, 21):
            for hy in (10, 16, 21):
                if st == 0:
                    px(trap, ox + hx, hy, (20, 18, 18, 255))
                else:
                    rect(trap, ox + hx - 1, hy - 5, ox + hx + 1, hy, (248, 112, 54, 255))
                    px(trap, ox + hx, hy - 6, (255, 232, 124, 255))
    trap.save(os.path.join(out_dir, "trap_tile.png"))

    # 三足丹鼎 alchemy_furnace.png & 炼器灵炉 forging_anvil.png (48x48)
    furn = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    circle_fill(furn, 24, 41, 13, (0, 0, 0, 80))
    for lx in (15, 24, 33):
        rect(furn, lx - 1, 34, lx + 1, 42, (132, 92, 46, 255))
    circle_fill(furn, 24, 26, 12, (168, 118, 56, 255))
    circle_fill(furn, 22, 24, 8, (198, 146, 72, 255))
    rect(furn, 10, 18, 13, 27, (168, 118, 56, 255))
    rect(furn, 35, 18, 38, 27, (168, 118, 56, 255))
    circle_fill(furn, 24, 14, 7, (144, 102, 48, 255))
    circle_fill(furn, 24, 28, 3.5, (255, 146, 62, 255))
    px(furn, 24, 28, (255, 240, 150, 255))
    outline_non_transparent(furn)
    furn.save(os.path.join(out_dir, "alchemy_furnace.png"))

    forge = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    circle_fill(forge, 24, 41, 14, (0, 0, 0, 80))
    rect(forge, 10, 20, 38, 40, (78, 82, 94, 255))
    rect(forge, 13, 14, 35, 22, (98, 104, 118, 255))
    circle_fill(forge, 24, 28, 6.5, (238, 84, 44, 255))
    circle_fill(forge, 24, 28, 3.5, (255, 218, 104, 255))
    outline_non_transparent(forge)
    forge.save(os.path.join(out_dir, "forging_anvil.png"))

    # 蒲团聚灵阵 meditation_mat.png (32x32)
    mat = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    circle_fill(mat, 16, 18, 13, (88, 214, 226, 55))
    circle_fill(mat, 16, 18, 9, (186, 146, 82, 255))
    circle_fill(mat, 16, 17, 6, (214, 174, 104, 255))
    outline_non_transparent(mat)
    mat.save(os.path.join(out_dir, "meditation_mat.png"))

    # 告示牌 notice_board.png (48x48)
    board = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    rect(board, 11, 18, 13, 43, (96, 60, 34, 255))
    rect(board, 34, 18, 36, 43, (96, 60, 34, 255))
    rect(board, 10, 14, 37, 32, (132, 86, 48, 255))
    rect(board, 14, 18, 23, 28, (238, 226, 196, 255))
    rect(board, 26, 18, 33, 27, (238, 226, 196, 255))
    rect(board, 7, 10, 40, 15, (68, 82, 98, 255))
    outline_non_transparent(board)
    board.save(os.path.join(out_dir, "notice_board.png"))


# =====================================================================
# 3. 角色四方向四帧精灵图 (128x128: 行=下,左,右,上; 列=4步态帧)
# =====================================================================
def make_humanoid_sheet(filename: str, robe_main, robe_trim, hair_col, skin_col=(240, 206, 172, 255), beard=False, sword_back=False, hat_col=None):
    out_dir = os.path.join(ASSETS, "characters")
    ensure_dir(out_dir)
    sheet = Image.new("RGBA", (128, 128), (0, 0, 0, 0))

    for row in range(4):  # 0:Down, 1:Left, 2:Right, 3:Up
        for col in range(4):  # 0:idle, 1:stepL, 2:idle, 3:stepR
            frame = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
            bob = -1 if col in (1, 3) else 0
            leg_l = -2 if col == 1 else (1 if col == 3 else 0)
            leg_r = 1 if col == 1 else (-2 if col == 3 else 0)

            # 脚底阴影
            rect(frame, 11, 28, 20, 29, (0, 0, 0, 80))

            # 背负长剑
            if sword_back and row in (0, 3):
                rect(frame, 20, 6 + bob, 21, 22 + bob, (140, 216, 232, 255))
                rect(frame, 19, 5 + bob, 22, 7 + bob, (226, 186, 78, 255))

            # 双腿/靴子
            rect(frame, 12, 23 + leg_l, 14, 27 + leg_l, (54, 48, 58, 255))
            rect(frame, 17, 23 + leg_r, 19, 27 + leg_r, (54, 48, 58, 255))

            # 道袍/衣衫躯干
            rect(frame, 10, 14 + bob, 21, 24 + bob, robe_main)
            rect(frame, 11, 14 + bob, 20, 23 + bob, shade(robe_main, 1.08))
            # 腰带与衣襟饰边
            rect(frame, 10, 19 + bob, 21, 20 + bob, robe_trim)
            if row == 0:
                rect(frame, 15, 14 + bob, 16, 24 + bob, robe_trim)

            # 双袖摆动
            arm_swing = 1 if col == 1 else (-1 if col == 3 else 0)
            if row in (0, 3):
                rect(frame, 8, 15 + bob + arm_swing, 10, 21 + bob + arm_swing, shade(robe_main, 0.92))
                rect(frame, 21, 15 + bob - arm_swing, 23, 21 + bob - arm_swing, shade(robe_main, 0.92))
                px(frame, 9, 22 + bob + arm_swing, skin_col)
                px(frame, 22, 22 + bob - arm_swing, skin_col)
            elif row == 1:  # Left
                rect(frame, 13 - arm_swing, 15 + bob, 17 - arm_swing, 21 + bob, robe_trim)
                px(frame, 13 - arm_swing, 22 + bob, skin_col)
            else:  # Right
                rect(frame, 14 + arm_swing, 15 + bob, 18 + arm_swing, 21 + bob, robe_trim)
                px(frame, 18 + arm_swing, 22 + bob, skin_col)

            # 头部与五官发髻
            circle_fill(frame, 15.5, 9.5 + bob, 4.8, skin_col)
            # 头发与发冠
            rect(frame, 11, 4 + bob, 20, 7 + bob, hair_col)
            rect(frame, 14, 2 + bob, 17, 4 + bob, hair_col)
            if hat_col:
                rect(frame, 13, 2 + bob, 18, 3 + bob, hat_col)
            if row == 3:
                rect(frame, 11, 5 + bob, 20, 13 + bob, hair_col)
            elif row == 0:
                px(frame, 13, 9 + bob, (28, 24, 32, 255))
                px(frame, 18, 9 + bob, (28, 24, 32, 255))
                if beard:
                    rect(frame, 13, 12 + bob, 18, 16 + bob, (238, 238, 242, 255))
            elif row == 1:
                rect(frame, 16, 5 + bob, 20, 12 + bob, hair_col)
                px(frame, 12, 9 + bob, (28, 24, 32, 255))
                if beard:
                    rect(frame, 11, 12 + bob, 14, 15 + bob, (238, 238, 242, 255))
            elif row == 2:
                rect(frame, 11, 5 + bob, 15, 12 + bob, hair_col)
                px(frame, 19, 9 + bob, (28, 24, 32, 255))
                if beard:
                    rect(frame, 17, 12 + bob, 20, 15 + bob, (238, 238, 242, 255))

            outline_non_transparent(frame)
            sheet.paste(frame, (col * 32, row * 32))

    sheet.save(os.path.join(out_dir, filename))


def generate_characters():
    # 凡人粗布衣衫
    make_humanoid_sheet("player_mortal.png", (142, 116, 86, 255), (96, 74, 52, 255), (42, 36, 38, 255))
    # 炼气修士青云道袍
    make_humanoid_sheet("player_cultivator.png", (76, 158, 172, 255), (222, 238, 242, 255), (36, 32, 40, 255), sword_back=True, hat_col=(218, 188, 92, 255))
    # 村长陈伯
    make_humanoid_sheet("npc_elder.png", (116, 88, 64, 255), (168, 138, 96, 255), (210, 212, 218, 255), beard=True)
    # 受伤散修玄尘道人
    make_humanoid_sheet("npc_taoist.png", (88, 112, 132, 255), (186, 204, 216, 255), (164, 170, 182, 255), beard=True, hat_col=(110, 190, 200, 255))
    # 万宝阁掌柜
    make_humanoid_sheet("npc_merchant.png", (166, 54, 48, 255), (232, 188, 76, 255), (44, 36, 36, 255), hat_col=(232, 188, 76, 255))
    # 百草谷炼丹师
    make_humanoid_sheet("npc_alchemist.png", (62, 136, 86, 255), (186, 226, 158, 255), (46, 44, 48, 255), hat_col=(132, 208, 146, 255))
    # 天工坊炼器师
    make_humanoid_sheet("npc_smith.png", (92, 66, 56, 255), (188, 112, 58, 255), (38, 34, 34, 255))
    # 青玄宗接引执事
    make_humanoid_sheet("npc_sect_envoy.png", (216, 232, 242, 255), (68, 148, 188, 255), (34, 32, 42, 255), sword_back=True, hat_col=(92, 198, 232, 255))
    # 村民与城镇百姓
    make_humanoid_sheet("npc_villager.png", (82, 102, 136, 255), (138, 156, 184, 255), (46, 38, 36, 255))


# =====================================================================
# 4. 妖兽与敌人四帧动画图集 (assets/monsters/)
# =====================================================================
def generate_monsters():
    out_dir = os.path.join(ASSETS, "monsters")
    ensure_dir(out_dir)

    # 1) 山林野猪 monster_boar.png (128x32, 4帧 32x32)
    boar = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        fr = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        by = -1 if f % 2 else 0
        circle_fill(fr, 16, 19 + by, 8, (108, 74, 52, 255))
        circle_fill(fr, 10, 18 + by, 5.5, (94, 62, 44, 255))
        # 獠牙与红眼
        px(fr, 5, 20 + by, (245, 240, 220, 255))
        px(fr, 6, 19 + by, (245, 240, 220, 255))
        px(fr, 8, 17 + by, (220, 56, 48, 255))
        for lx in (11, 14, 19, 22):
            off = (1 if (lx + f) % 2 == 0 else -1)
            rect(fr, lx, 25 + off, lx + 1, 28 + off, (68, 44, 30, 255))
        outline_non_transparent(fr)
        boar.paste(fr, (f * 32, 0))
    boar.save(os.path.join(out_dir, "monster_boar.png"))

    # 2) 赤睛妖狼 monster_wolf.png (128x32)
    wolf = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        fr = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        by = -1 if f % 2 else 0
        rect(fr, 10, 16 + by, 23, 22 + by, (86, 94, 112, 255))
        circle_fill(fr, 9, 15 + by, 4.8, (104, 114, 134, 255))
        # 狼耳与妖异赤瞳
        px(fr, 8, 10 + by, (104, 114, 134, 255))
        px(fr, 11, 10 + by, (104, 114, 134, 255))
        px(fr, 7, 15 + by, (255, 48, 56, 255))
        rect(fr, 23, 14 + by, 27, 17 + by, (124, 136, 158, 255))
        for lx in (11, 14, 20, 22):
            off = (1 if (lx + f) % 2 else -1)
            rect(fr, lx, 22 + off, lx + 1, 28 + off, (62, 68, 84, 255))
        outline_non_transparent(fr)
        wolf.paste(fr, (f * 32, 0))
    wolf.save(os.path.join(out_dir, "monster_wolf.png"))

    # 3) 毒棘灵蛇 monster_serpent.png (128x32)
    serp = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        fr = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        for y in range(10, 27):
            sx = int(16 + math.sin((y + f * 3) * 0.45) * 5)
            circle_fill(fr, sx, y, 3.0 if y < 18 else 2.2, (58, 168, 96, 255))
            px(fr, sx - 1, y, (148, 86, 196, 255))
        hx = int(16 + math.sin((10 + f * 3) * 0.45) * 5)
        circle_fill(fr, hx, 9, 4.2, (74, 196, 112, 255))
        px(fr, hx - 2, 9, (255, 220, 64, 255))
        px(fr, hx + 2, 9, (255, 220, 64, 255))
        outline_non_transparent(fr)
        serp.paste(fr, (f * 32, 0))
    serp.save(os.path.join(out_dir, "monster_serpent.png"))

    # 4) 森林守护兽·千年青木妖 monster_treant.png (192x48, 4帧 48x48)
    treant = Image.new("RGBA", (192, 48), (0, 0, 0, 0))
    for f in range(4):
        fr = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        by = -1 if f % 2 else 0
        rect(fr, 16, 18 + by, 31, 40 + by, (92, 60, 38, 255))
        circle_fill(fr, 24, 14 + by, 12, (46, 122, 64, 255))
        circle_fill(fr, 16, 16 + by, 8, (64, 148, 78, 255))
        circle_fill(fr, 32, 16 + by, 8, (64, 148, 78, 255))
        # 灵木双瞳与灵核
        rect(fr, 19, 23 + by, 21, 24 + by, (116, 248, 172, 255))
        rect(fr, 26, 23 + by, 28, 24 + by, (116, 248, 172, 255))
        circle_fill(fr, 24, 31 + by, 3.0, (92, 242, 206, 255))
        # 藤蔓巨臂
        arm = 2 if f == 1 else (-2 if f == 3 else 0)
        rect(fr, 9, 22 + arm, 15, 34 + arm, (78, 50, 32, 255))
        rect(fr, 32, 22 - arm, 38, 34 - arm, (78, 50, 32, 255))
        outline_non_transparent(fr)
        treant.paste(fr, (f * 48, 0))
    treant.save(os.path.join(out_dir, "monster_treant.png"))

    # 5) 洞府青铜傀儡卫 monster_puppet.png (160x40, 4帧 40x40)
    pup = Image.new("RGBA", (160, 40), (0, 0, 0, 0))
    for f in range(4):
        fr = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
        by = -1 if f % 2 else 0
        rect(fr, 12, 14 + by, 27, 29 + by, (74, 126, 114, 255))
        rect(fr, 14, 16 + by, 25, 27 + by, (168, 134, 72, 255))
        circle_fill(fr, 20, 10 + by, 5, (86, 144, 128, 255))
        rect(fr, 17, 9 + by, 23, 10 + by, (255, 216, 84, 255))
        # 青铜长戟
        rect(fr, 30, 5 + by, 31, 35 + by, (132, 104, 58, 255))
        rect(fr, 28, 6 + by, 34, 12 + by, (106, 218, 212, 255))
        rect(fr, 14, 30, 17, 36 + (f % 2), (64, 108, 98, 255))
        rect(fr, 22, 30, 25, 36 + ((f + 1) % 2), (64, 108, 98, 255))
        outline_non_transparent(fr)
        pup.paste(fr, (f * 40, 0))
    pup.save(os.path.join(out_dir, "monster_puppet.png"))

    # 6) 血煞门邪修 monster_rogue.png (128x32)
    rog = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        fr = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        by = -1 if f % 2 else 0
        rect(fr, 10, 13 + by, 21, 26 + by, (64, 24, 34, 255))
        rect(fr, 14, 13 + by, 17, 26 + by, (168, 38, 48, 255))
        circle_fill(fr, 15.5, 9 + by, 4.5, (52, 20, 28, 255))
        px(fr, 14, 9 + by, (255, 64, 64, 255))
        px(fr, 17, 9 + by, (255, 64, 64, 255))
        # 血煞弯刀
        rect(fr, 22, 11 + by, 24, 22 + by, (224, 54, 68, 255))
        outline_non_transparent(fr)
        rog.paste(fr, (f * 32, 0))
    rog.save(os.path.join(out_dir, "monster_rogue.png"))


# =====================================================================
# 5. 仙侠法术飞剑特效与 24x24 物品图标 & UI 边框
# =====================================================================
def generate_effects_icons_ui():
    fx_dir = os.path.join(ASSETS, "effects")
    ic_dir = os.path.join(ASSETS, "icons")
    ui_dir = os.path.join(ASSETS, "ui")
    ensure_dir(fx_dir)
    ensure_dir(ic_dir)
    ensure_dir(ui_dir)

    # 飞剑 flying_sword.png (32x16)
    fsw = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    rect(fsw, 2, 7, 8, 8, (226, 184, 72, 255))
    rect(fsw, 8, 4, 10, 11, (238, 198, 88, 255))
    rect(fsw, 10, 6, 27, 9, (124, 236, 248, 255))
    rect(fsw, 11, 7, 29, 8, (224, 254, 255, 255))
    px(fsw, 30, 7, (255, 255, 255, 255))
    outline_non_transparent(fsw)
    fsw.save(os.path.join(fx_dir, "flying_sword.png"))

    # 剑气斩弧 slash_arc.png (32x32)
    sl = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for deg in range(-70, 71, 3):
        r = math.radians(deg)
        for rad in range(9, 14):
            x = int(12 + math.cos(r) * rad)
            y = int(16 + math.sin(r) * rad)
            col = (225, 250, 255, 240) if rad >= 12 else (96, 212, 236, 190)
            px(sl, x, y, col)
    sl.save(os.path.join(fx_dir, "slash_arc.png"))

    # 五行法术弹与符箓弹
    spells = {
        "spell_gold.png": ((248, 214, 92, 255), (255, 250, 200, 255)),
        "spell_wood.png": ((76, 218, 112, 255), (192, 255, 198, 255)),
        "spell_water.png": ((74, 184, 248, 255), (206, 244, 255, 255)),
        "spell_fire.png": ((248, 96, 52, 255), (255, 232, 122, 255)),
        "spell_earth.png": ((198, 148, 82, 255), (242, 214, 158, 255)),
    }
    for name, (outer, inner) in spells.items():
        sp = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
        circle_fill(sp, 12, 12, 7.5, (outer[0], outer[1], outer[2], 140))
        circle_fill(sp, 12, 12, 5.0, outer)
        circle_fill(sp, 13, 11, 2.5, inner)
        sp.save(os.path.join(fx_dir, name))

    tal = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    rect(tal, 6, 4, 17, 19, (244, 208, 92, 255))
    rect(tal, 9, 7, 14, 16, (216, 56, 48, 255))
    outline_non_transparent(tal)
    tal.save(os.path.join(fx_dir, "talisman_proj.png"))

    # 护身灵罩与打坐灵气环
    for fn, col in (("shield_aura.png", (102, 224, 246, 170)), ("meditate_aura.png", (246, 216, 118, 175))):
        au = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        for deg in range(0, 360, 4):
            r = math.radians(deg)
            for dr in (18, 19, 20):
                px(au, int(24 + math.cos(r) * dr), int(24 + math.sin(r) * dr), col)
        au.save(os.path.join(fx_dir, fn))

    # 24x24 图标生成函数
    def save_icon(name: str, shape: str, c1, c2):
        ic = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
        if shape == "herb":
            for dx in (-3, 0, 3):
                for k in range(11):
                    px(ic, 12 + dx, 19 - k, c1)
                    px(ic, 13 + dx, 19 - k, c2)
            circle_fill(ic, 12, 8, 2.4, c2)
        elif shape == "stone":
            # 菱形灵石切面
            for y in range(4, 20):
                hw = 7 - abs(12 - y) // 2
                for x in range(12 - hw, 12 + hw + 1):
                    px(ic, x, y, c2 if x < 12 and y < 12 else c1)
        elif shape == "pill":
            circle_fill(ic, 12, 13, 5.8, c1)
            circle_fill(ic, 10, 11, 2.4, c2)
        elif shape == "talisman":
            rect(ic, 6, 3, 17, 20, (242, 206, 98, 255))
            rect(ic, 8, 6, 15, 17, c1)
            px(ic, 11, 11, c2)
        elif shape == "sword":
            for k in range(14):
                px(ic, 6 + k, 18 - k, c1)
                px(ic, 7 + k, 18 - k, c2)
            rect(ic, 5, 16, 9, 19, (220, 180, 74, 255))
        elif shape == "manual":
            rect(ic, 5, 4, 18, 19, c1)
            rect(ic, 7, 4, 8, 19, c2)
            rect(ic, 11, 7, 15, 16, (242, 236, 216, 255))
        elif shape == "ore":
            circle_fill(ic, 12, 13, 6.5, (92, 96, 108, 255))
            rect(ic, 9, 10, 14, 15, c1)
            px(ic, 10, 11, c2)
        elif shape == "mirror":
            circle_fill(ic, 12, 12, 7.2, (214, 176, 78, 255))
            circle_fill(ic, 12, 12, 4.8, c1)
            circle_fill(ic, 10, 10, 1.8, c2)
        outline_non_transparent(ic)
        ic.save(os.path.join(ic_dir, name))

    save_icon("herb_common.png", "herb", (74, 156, 68, 255), (156, 224, 122, 255))
    save_icon("herb_spirit.png", "herb", (54, 196, 178, 255), (172, 252, 242, 255))
    save_icon("herb_crimson.png", "herb", (216, 68, 58, 255), (255, 186, 112, 255))
    save_icon("ore_iron.png", "ore", (138, 152, 168, 255), (218, 230, 242, 255))
    save_icon("ore_spirit.png", "ore", (76, 198, 238, 255), (206, 248, 255, 255))
    save_icon("spirit_wood.png", "manual", (128, 84, 46, 255), (96, 188, 104, 255))
    save_icon("monster_core.png", "pill", (184, 62, 212, 255), (244, 182, 255, 255))
    save_icon("monster_fang.png", "sword", (222, 216, 198, 255), (252, 250, 242, 255))
    save_icon("stone_chipped.png", "stone", (124, 176, 184, 255), (192, 232, 238, 255))
    save_icon("stone_low.png", "stone", (68, 196, 218, 255), (176, 248, 255, 255))
    save_icon("stone_mid.png", "stone", (78, 152, 246, 255), (196, 228, 255, 255))
    save_icon("stone_high.png", "stone", (178, 92, 246, 255), (238, 198, 255, 255))
    save_icon("pill_qi.png", "pill", (72, 198, 182, 255), (196, 255, 244, 255))
    save_icon("pill_heal.png", "pill", (222, 74, 68, 255), (255, 186, 176, 255))
    save_icon("pill_breakthrough.png", "pill", (236, 184, 64, 255), (255, 244, 178, 255))
    save_icon("pill_mind.png", "pill", (102, 144, 238, 255), (202, 224, 255, 255))
    save_icon("talisman_fire.png", "talisman", (224, 66, 48, 255), (255, 232, 128, 255))
    save_icon("talisman_speed.png", "talisman", (62, 188, 168, 255), (206, 255, 242, 255))
    save_icon("talisman_shield.png", "talisman", (206, 152, 52, 255), (255, 238, 168, 255))
    save_icon("sword_iron.png", "sword", (156, 168, 182, 255), (224, 234, 244, 255))
    save_icon("sword_cyan.png", "sword", (68, 208, 224, 255), (196, 252, 255, 255))
    save_icon("sword_ancient.png", "sword", (236, 184, 68, 255), (255, 246, 184, 255))
    save_icon("mirror_defense.png", "mirror", (84, 206, 218, 255), (210, 252, 255, 255))
    save_icon("manual_basic.png", "manual", (76, 132, 168, 255), (186, 224, 242, 255))
    save_icon("manual_element.png", "manual", (64, 158, 112, 255), (196, 242, 208, 255))
    save_icon("manual_ancient.png", "manual", (142, 88, 186, 255), (238, 206, 118, 255))
    save_icon("map_fragment.png", "manual", (168, 136, 92, 255), (228, 204, 158, 255))
    save_icon("sect_token.png", "mirror", (72, 186, 228, 255), (238, 212, 114, 255))

    # 游戏图标 icon.png (64x64: 云海青峰与金剑问仙)
    icon = Image.new("RGBA", (64, 64), (18, 28, 42, 255))
    circle_fill(icon, 46, 18, 10, (246, 224, 152, 255))
    for y in range(24, 64):
        hw = int((y - 22) * 0.75)
        rect(icon, 26 - hw, y, 26 + hw, y, (44, 88, 98, 255))
    for y in range(44, 64):
        rect(icon, 0, y, 63, y, (212, 232, 238, 160 if y < 52 else 220))
    for k in range(32):
        rect(icon, 16 + k, 48 - k, 18 + k, 49 - k, (124, 238, 248, 255))
    icon.save(os.path.join(ui_dir, "icon.png"))

    # UI 东方仙侠九宫格面板底图 panel_bg.png (48x48)
    pan = Image.new("RGBA", (48, 48), (18, 26, 36, 236))
    for i in range(48):
        px(pan, i, 0, (186, 154, 84, 255))
        px(pan, i, 47, (186, 154, 84, 255))
        px(pan, 0, i, (186, 154, 84, 255))
        px(pan, 47, i, (186, 154, 84, 255))
        if 2 <= i <= 45:
            px(pan, i, 2, (74, 134, 142, 200))
            px(pan, i, 45, (74, 134, 142, 200))
            px(pan, 2, i, (74, 134, 142, 200))
            px(pan, 45, i, (74, 134, 142, 200))
    pan.save(os.path.join(ui_dir, "panel_bg.png"))


# =====================================================================
# 6. 古风五声音阶配乐与修仙音效合成 (assets/audio/*.wav)
# =====================================================================
def write_wav(filepath: str, samples, sample_rate: int = 22050):
    with wave.open(filepath, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        packed = bytearray()
        for s in samples:
            val = max(-32767, min(32767, int(s * 32767)))
            packed.extend(struct.pack("<h", val))
        wf.writeframes(bytes(packed))


def pluck_note(freq: float, dur: float, sr: int = 22050, vol: float = 0.22):
    n = int(dur * sr)
    out = []
    for i in range(n):
        t = i / sr
        env = math.exp(-t * 3.2) * min(1.0, t * 80.0)
        sig = (
            0.65 * math.sin(2 * math.pi * freq * t)
            + 0.25 * math.sin(2 * math.pi * freq * 2.0 * t)
            + 0.10 * math.sin(2 * math.pi * freq * 3.0 * t)
        )
        out.append(sig * env * vol)
    return out


def generate_audio():
    au_dir = os.path.join(ASSETS, "audio")
    ensure_dir(au_dir)
    sr = 22050

    # 1) 古琴五声仙侠背景曲 bgm_peaceful.wav (D宫五声: D4, E4, F#4, A4, B4, D5, E5)
    notes = [293.66, 329.63, 369.99, 440.00, 493.88, 587.33, 440.00, 369.99,
             329.63, 293.66, 369.99, 440.00, 493.88, 440.00, 329.63, 293.66]
    bgm = []
    for idx, f in enumerate(notes):
        tone = pluck_note(f, 0.75, sr, 0.18)
        pad_f = 146.83 if idx < 8 else 164.81
        for i in range(len(tone)):
            t = (idx * len(tone) + i) / sr
            drone = 0.05 * math.sin(2 * math.pi * pad_f * t)
            bgm.append(tone[i] + drone)
    write_wav(os.path.join(au_dir, "bgm_peaceful.wav"), bgm, sr)

    # 2) 古修洞府幽玄环境曲 bgm_cave.wav
    cave_notes = [220.0, 261.63, 293.66, 329.63, 261.63, 196.0, 220.0, 164.81]
    cbgm = []
    for idx, f in enumerate(cave_notes):
        tone = pluck_note(f, 1.0, sr, 0.14)
        for i in range(len(tone)):
            t = (idx * len(tone) + i) / sr
            cbgm.append(tone[i] + 0.06 * math.sin(2 * math.pi * 110.0 * t))
    write_wav(os.path.join(au_dir, "bgm_cave.wav"), cbgm, sr)

    # 3) 各类战斗与修仙交互音效
    # 挥剑 sfx_attack.wav
    rng = random.Random(42)
    atk = []
    for i in range(int(0.16 * sr)):
        t = i / sr
        env = math.exp(-t * 22.0)
        freq = 520 - t * 1800
        atk.append((0.5 * math.sin(2 * math.pi * max(120, freq) * t) + 0.4 * (rng.random() * 2 - 1)) * env * 0.28)
    write_wav(os.path.join(au_dir, "sfx_attack.wav"), atk, sr)

    # 飞剑破空 sfx_sword_fly.wav
    fly = [math.sin(2 * math.pi * (680 + i * 0.18) * (i / sr)) * math.exp(-(i / sr) * 14.0) * 0.24 for i in range(int(0.22 * sr))]
    write_wav(os.path.join(au_dir, "sfx_sword_fly.wav"), fly, sr)

    # 五行法术 sfx_spell.wav
    spl = [math.sin(2 * math.pi * (420 + 180 * math.sin(i * 0.02)) * (i / sr)) * math.exp(-(i / sr) * 9.0) * 0.25 for i in range(int(0.28 * sr))]
    write_wav(os.path.join(au_dir, "sfx_spell.wav"), spl, sr)

    # 命中受击 sfx_hit.wav
    hit = [(0.6 * math.sin(2 * math.pi * 140 * (i / sr)) + 0.4 * (rng.random() * 2 - 1)) * math.exp(-(i / sr) * 28.0) * 0.30 for i in range(int(0.12 * sr))]
    write_wav(os.path.join(au_dir, "sfx_hit.wav"), hit, sr)

    # 采集拾取 sfx_pickup.wav
    pck = pluck_note(587.33, 0.10, sr, 0.22) + pluck_note(880.0, 0.16, sr, 0.24)
    write_wav(os.path.join(au_dir, "sfx_pickup.wav"), pck, sr)

    # 吐纳灵气 sfx_meditate.wav
    med = pluck_note(440.0, 0.25, sr, 0.18) + pluck_note(659.25, 0.35, sr, 0.20)
    write_wav(os.path.join(au_dir, "sfx_meditate.wav"), med, sr)

    # 境界突破钟磬齐鸣 sfx_breakthrough.wav
    brk = []
    for i in range(int(0.95 * sr)):
        t = i / sr
        env = math.exp(-t * 2.6)
        sig = (
            0.45 * math.sin(2 * math.pi * 587.33 * t)
            + 0.35 * math.sin(2 * math.pi * 880.0 * t)
            + 0.20 * math.sin(2 * math.pi * 1174.66 * t)
        )
        brk.append(sig * env * 0.30)
    write_wav(os.path.join(au_dir, "sfx_breakthrough.wav"), brk, sr)

    # 炼丹炼器出炉 sfx_craft.wav
    crf = pluck_note(523.25, 0.14, sr, 0.22) + pluck_note(659.25, 0.14, sr, 0.22) + pluck_note(783.99, 0.28, sr, 0.25)
    write_wav(os.path.join(au_dir, "sfx_craft.wav"), crf, sr)

    # UI 玉磬点击 sfx_ui_click.wav
    clk = pluck_note(740.0, 0.07, sr, 0.16)
    write_wav(os.path.join(au_dir, "sfx_ui_click.wav"), clk, sr)


if __name__ == "__main__":
    generate_tilesets()
    generate_environments()
    generate_characters()
    generate_monsters()
    generate_effects_icons_ui()
    generate_audio()
    print("All Eastern Xianxia pixel art & pentatonic audio assets generated successfully!")
