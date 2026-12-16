#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
《凡尘问仙》统一美术规范核心基础资源生成器 (build_classical_world_kit.py)
严格遵循 docs/ART_STYLE_GUIDE.md 低饱和东方古典色板：
1. 生成 32x48 (约2.8头身古典比例) 四方向四帧东方人物精灵图集（主角双形态 + 8位核心NPC）
2. 生成低饱和无缝东方地表瓦片 + 道路/溪岸有机边缘过渡切片
3. 生成深墨青描金回纹九宫格 UI、宣纸底纹、物品格边框、丹田周天阵图与炼丹工坊底图
"""

import math
import os
import random
from PIL import Image, ImageDraw

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(PROJECT, "assets")


def clamp(v: float) -> int:
    return max(0, min(255, int(round(v))))


def mix(c1, c2, t: float):
    return (
        clamp(c1[0] * (1 - t) + c2[0] * t),
        clamp(c1[1] * (1 - t) + c2[1] * t),
        clamp(c1[2] * (1 - t) + c2[2] * t),
        clamp(c1[3] * (1 - t) + c2[3] * t) if len(c1) > 3 else 255,
    )


def shade(c, f: float):
    return (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f), c[3] if len(c) > 3 else 255)


def px(img: Image.Image, x: int, y: int, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def outline_sprite(img: Image.Image, col=(24, 28, 34, 255)):
    w, h = img.size
    src = img.load()
    pts = []
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        pts.append((x, y))
                        break
    for x, y in pts:
        img.putpixel((x, y), col)


# =====================================================================
# 1. 古典修长比例 (32x48) 四方向四帧东方人物精灵 (128x192)
#    行0=下, 行1=左, 行2=右, 行3=上; 列0..3=行走步态
# =====================================================================
def draw_classical_character(
    filename: str,
    robe_main,
    robe_under,
    sash_col,
    hair_col,
    skin_col=(228, 198, 170, 255),
    beard_col=None,
    has_sword=False,
    has_staff=False,
    hair_ornament=None,
    is_female=False,
    short_tunic=False,
):
    out_dir = os.path.join(ASSETS, "characters")
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (128, 192), (0, 0, 0, 0))

    for row in range(4):
        for col in range(4):
            fr = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
            dr = ImageDraw.Draw(fr)
            bob = -1 if col in (1, 3) else 0
            step = -2 if col == 1 else (2 if col == 3 else 0)

            # 柔和墨色脚底接触阴影（位于最底层）
            dr.ellipse((8, 41, 23, 46), fill=(18, 26, 32, 95))

            # 背负长剑（斜挎古典青钢/古剑）
            if has_sword and row in (0, 3):
                for k in range(24):
                    px(fr, 22 - k // 2, 10 + k + bob, (168, 186, 192, 255))
                    px(fr, 23 - k // 2, 10 + k + bob, (110, 128, 136, 255))
                dr.rectangle((21, 7 + bob, 24, 10 + bob), fill=(192, 162, 88, 255))

            # 拄竹杖（村长/长老）
            if has_staff and row in (0, 1, 2):
                sx = 24 if row != 1 else 7
                dr.rectangle((sx, 16 + bob, sx + 1, 43), fill=(108, 86, 56, 255))
                px(fr, sx, 16 + bob, (152, 128, 86, 255))

            # 布履与裤脚
            leg_l_y = 42 + (1 if col == 1 else (-1 if col == 3 else 0))
            leg_r_y = 42 + (-1 if col == 1 else (1 if col == 3 else 0))
            if row in (0, 3):
                dr.rectangle((12, 36, 14, leg_l_y), fill=(52, 50, 54, 255))
                dr.rectangle((17, 36, 19, leg_r_y), fill=(52, 50, 54, 255))
                dr.rectangle((11, leg_l_y - 1, 14, leg_l_y + 1), fill=(38, 36, 40, 255))
                dr.rectangle((17, leg_r_y - 1, 20, leg_r_y + 1), fill=(38, 36, 40, 255))
            else:
                dr.rectangle((14 + step // 2, 36, 17 + step // 2, 43), fill=(46, 44, 48, 255))
                dr.rectangle((14 - step // 2, 37, 17 - step // 2, 42), fill=(62, 58, 64, 255))

            # 古典交领长袍/道袍/短打下摆（带柔和明暗立体折皱）
            hem_bottom = 35 if short_tunic else 40
            if row in (0, 3):
                # 梯形飘逸下摆
                for y in range(25 + bob, hem_bottom + bob + 1):
                    t = (y - (25 + bob)) / max(1, hem_bottom - 25)
                    hw = int(5 + t * (2.5 if not short_tunic else 1.0))
                    sway = int(step * 0.4 * t)
                    for x in range(16 - hw + sway, 16 + hw + sway):
                        c = robe_main
                        if x < 14 + sway:
                            c = shade(robe_main, 1.08)  # 左上受光
                        elif x > 18 + sway:
                            c = shade(robe_main, 0.84)  # 右下背光
                        px(fr, x, y, c)
                # 下摆里衬缘边
                dr.line((10, hem_bottom + bob, 21, hem_bottom + bob), fill=robe_under)
                # 上身交领躯干
                dr.rectangle((11, 17 + bob, 20, 26 + bob), fill=robe_main)
                dr.rectangle((11, 17 + bob, 14, 26 + bob), fill=shade(robe_main, 1.09))
                dr.rectangle((18, 17 + bob, 20, 26 + bob), fill=shade(robe_main, 0.85))
                if row == 0:
                    # 交领右衽 V 领
                    dr.line((13, 17 + bob, 16, 21 + bob), fill=robe_under)
                    dr.line((18, 17 + bob, 15, 21 + bob), fill=robe_under)
                    dr.line((15, 21 + bob, 15, 38 + bob if not short_tunic else 34 + bob), fill=shade(robe_main, 0.78))
                # 束腰玉带与垂绶
                dr.rectangle((11, 24 + bob, 20, 26 + bob), fill=sash_col)
                if row == 0:
                    dr.rectangle((15, 26 + bob, 16, 33 + bob), fill=sash_col)
                # 双袖（自然摆动）
                arm_d = 1 if col == 1 else (-1 if col == 3 else 0)
                dr.rectangle((8, 18 + bob + arm_d, 10, 27 + bob + arm_d), fill=shade(robe_main, 1.04))
                dr.rectangle((21, 18 + bob - arm_d, 23, 27 + bob - arm_d), fill=shade(robe_main, 0.84))
                px(fr, 9, 28 + bob + arm_d, skin_col)
                px(fr, 22, 28 + bob - arm_d, skin_col)
            else:
                # 侧面优雅长袍身形
                facing_r = (row == 2)
                for y in range(25 + bob, hem_bottom + bob + 1):
                    t = (y - (25 + bob)) / max(1, hem_bottom - 25)
                    sway = int((1 if facing_r else -1) * step * 0.45 * t)
                    dr.line((12 + sway, y, 19 + sway, y), fill=robe_main)
                dr.rectangle((12, 17 + bob, 19, 26 + bob), fill=robe_main)
                dr.rectangle((12, 24 + bob, 19, 26 + bob), fill=sash_col)
                # 侧面摆臂广袖
                ax = 15 + (step // 2)
                dr.rectangle((ax - 1, 19 + bob, ax + 2, 27 + bob), fill=shade(robe_main, 1.06))
                px(fr, ax + (1 if facing_r else 0), 28 + bob, skin_col)

            # 颈部与精致古典比例头部 (10x10 居中于 y=7..16)
            dr.rectangle((14, 15 + bob, 17, 17 + bob), fill=shade(skin_col, 0.90))
            dr.ellipse((11, 7 + bob, 20, 16 + bob), fill=skin_col)
            # 头发、发髻/道冠与飘带
            dr.rectangle((11, 6 + bob, 20, 9 + bob), fill=hair_col)
            dr.ellipse((13, 3 + bob, 18, 7 + bob), fill=hair_col)
            if hair_ornament:
                dr.line((13, 4 + bob, 18, 4 + bob), fill=hair_ornament)
            if is_female:
                # 女子垂鬟分肖发髻与鬓发
                dr.rectangle((10, 8 + bob, 11, 15 + bob), fill=hair_col)
                dr.rectangle((20, 8 + bob, 21, 15 + bob), fill=hair_col)

            if row == 3:
                # 背面满头黑发与垂肩长发
                dr.rectangle((11, 7 + bob, 20, 17 + bob), fill=hair_col)
                dr.rectangle((12, 17 + bob, 19, 21 + bob if not is_female else 24 + bob), fill=shade(hair_col, 0.92))
                if hair_ornament:
                    dr.line((13, 5 + bob, 18, 5 + bob), fill=hair_ornament)
            elif row == 0:
                px(fr, 13, 12 + bob, (28, 28, 34, 255))
                px(fr, 18, 12 + bob, (28, 28, 34, 255))
                if beard_col:
                    dr.rectangle((13, 14 + bob, 18, 18 + bob), fill=beard_col)
                    dr.rectangle((14, 18 + bob, 17, 20 + bob), fill=beard_col)
            elif row == 1:
                dr.rectangle((16, 7 + bob, 20, 16 + bob), fill=hair_col)
                px(fr, 12, 12 + bob, (28, 28, 34, 255))
                if beard_col:
                    dr.rectangle((11, 14 + bob, 14, 18 + bob), fill=beard_col)
            elif row == 2:
                dr.rectangle((11, 7 + bob, 15, 16 + bob), fill=hair_col)
                px(fr, 19, 12 + bob, (28, 28, 34, 255))
                if beard_col:
                    dr.rectangle((17, 14 + bob, 20, 18 + bob), fill=beard_col)

            # 只对角色主体加细腻深墨描边（不影响阴影半透像素）
            # 先备份阴影再描边
            body_only = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
            for y in range(48):
                for x in range(32):
                    c = fr.getpixel((x, y))
                    if c[3] > 200:
                        body_only.putpixel((x, y), c)
            outline_sprite(body_only, (22, 26, 32, 255))
            final_fr = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
            fdr = ImageDraw.Draw(final_fr)
            fdr.ellipse((8, 41, 23, 46), fill=(18, 26, 32, 92))
            final_fr.alpha_composite(body_only)

            sheet.paste(final_fr, (col * 32, row * 48))

    sheet.save(os.path.join(out_dir, filename))


def build_all_classical_characters():
    # 主角·凡人粗麻衣
    draw_classical_character(
        "player_mortal.png",
        robe_main=(134, 114, 88, 255),
        robe_under=(188, 176, 154, 255),
        sash_col=(82, 66, 50, 255),
        hair_col=(36, 34, 38, 255),
        short_tunic=True,
    )
    # 主角·炼气期青衫剑修（月白青玉道袍 + 玉冠 + 背剑）
    draw_classical_character(
        "player_cultivator.png",
        robe_main=(104, 146, 146, 255),
        robe_under=(214, 218, 210, 255),
        sash_col=(62, 92, 96, 255),
        hair_col=(32, 32, 38, 255),
        has_sword=True,
        hair_ornament=(198, 168, 92, 255),
    )
    # 村长陈伯（灰褐长衫 + 银须 + 竹杖）
    draw_classical_character(
        "npc_elder.png",
        robe_main=(104, 92, 78, 255),
        robe_under=(174, 164, 146, 255),
        sash_col=(72, 62, 52, 255),
        hair_col=(186, 188, 192, 255),
        beard_col=(208, 210, 214, 255),
        has_staff=True,
    )
    # 玄尘道人（沧桑青灰道袍 + 玉簪）
    draw_classical_character(
        "npc_taoist.png",
        robe_main=(74, 98, 112, 255),
        robe_under=(182, 190, 188, 255),
        sash_col=(52, 68, 78, 255),
        hair_col=(118, 124, 132, 255),
        beard_col=(142, 146, 152, 255),
        hair_ornament=(120, 174, 168, 255),
    )
    # 猎户阿虎（靛青短打山民装）
    draw_classical_character(
        "npc_villager.png",
        robe_main=(68, 86, 108, 255),
        robe_under=(156, 148, 132, 255),
        sash_col=(104, 72, 48, 255),
        hair_col=(38, 34, 34, 255),
        short_tunic=True,
    )
    # 临川济世药堂林掌柜（素青医者儒衫）
    draw_classical_character(
        "npc_physician.png",
        robe_main=(96, 118, 104, 255),
        robe_under=(204, 200, 186, 255),
        sash_col=(70, 82, 74, 255),
        hair_col=(58, 56, 58, 255),
        beard_col=(74, 72, 74, 255),
    )
    # 万宝阁主钱万钧（暗红织金商盟长袍）
    draw_classical_character(
        "npc_merchant.png",
        robe_main=(126, 56, 52, 255),
        robe_under=(206, 184, 138, 255),
        sash_col=(188, 154, 78, 255),
        hair_col=(42, 36, 36, 255),
        hair_ornament=(198, 166, 86, 255),
    )
    # 百草谷炼丹师苏清荷（竹青襦裙女子）
    draw_classical_character(
        "npc_alchemist.png",
        robe_main=(88, 128, 102, 255),
        robe_under=(218, 212, 194, 255),
        sash_col=(172, 136, 86, 255),
        hair_col=(34, 32, 38, 255),
        hair_ornament=(188, 158, 92, 255),
        is_female=True,
    )
    # 天工坊匠师铁山河（玄铁短褐）
    draw_classical_character(
        "npc_smith.png",
        robe_main=(78, 72, 70, 255),
        robe_under=(152, 106, 72, 255),
        sash_col=(118, 74, 48, 255),
        hair_col=(38, 34, 34, 255),
        short_tunic=True,
    )
    # 青玄宗执事凌云霄（月白青玄仙袍 + 长剑）
    draw_classical_character(
        "npc_sect_envoy.png",
        robe_main=(196, 206, 208, 255),
        robe_under=(74, 122, 136, 255),
        sash_col=(74, 122, 136, 255),
        hair_col=(32, 34, 42, 255),
        has_sword=True,
        hair_ornament=(126, 190, 198, 255),
    )


# =====================================================================
# 2. 低饱和东方古典地表瓦片（统一无缝质感，绝不刺眼）
# =====================================================================
def build_classical_tilesets():
    out_dir = os.path.join(ASSETS, "tilesets")
    os.makedirs(out_dir, exist_ok=True)
    rng = random.Random(20261216)

    def make_4tile(filename: str, base_rgb, dark_rgb, light_rgb, detail_fn):
        im = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
        for t in range(4):
            ox = t * 32
            for y in range(32):
                for x in range(32):
                    # 细腻柔和的低频有机像素斑驳，无网格接缝
                    w = math.sin((x + t * 7) * 0.28) * math.cos((y + t * 5) * 0.28)
                    n = rng.randint(-4, 4)
                    c = mix(base_rgb, light_rgb if w > 0 else dark_rgb, abs(w) * 0.25)
                    px(im, ox + x, y, (clamp(c[0] + n), clamp(c[1] + n), clamp(c[2] + n), 255))
            detail_fn(im, ox, t)
        im.save(os.path.join(out_dir, filename))

    # 青石村低饱和东方草甸
    def grass_det(im, ox, t):
        for _ in range(10):
            gx, gy = ox + rng.randint(2, 29), rng.randint(3, 29)
            px(im, gx, gy, (62, 82, 54, 255))
            px(im, gx, gy - 1, (104, 126, 86, 255))
            px(im, gx + 1, gy - 1, (92, 114, 76, 255))
        if t == 2:
            # 素雅小白花/野菊点缀
            for fx, fy in ((8, 12), (22, 24)):
                px(im, ox + fx, fy, (218, 214, 188, 255))
                px(im, ox + fx + 1, fy, (194, 178, 126, 255))

    make_4tile("grass_tiles.png", (84, 106, 74), (66, 86, 58), (102, 124, 88), grass_det)

    # 落霞森林幽深苔藓林地
    def forest_det(im, ox, t):
        for _ in range(12):
            gx, gy = ox + rng.randint(2, 29), rng.randint(2, 29)
            px(im, gx, gy, (46, 62, 42, 255))
            px(im, gx + 1, gy - 1, (76, 98, 68, 255))
        if t in (1, 3):
            for _ in range(3):
                lx, ly = ox + rng.randint(3, 28), rng.randint(3, 28)
                px(im, lx, ly, (124, 94, 62, 255))
                px(im, lx + 1, ly, (142, 110, 74, 255))

    make_4tile("forest_floor.png", (60, 80, 56), (44, 60, 42), (76, 98, 68), forest_det)

    # 隐雾山脉青灰岩层
    def mtn_det(im, ox, t):
        for _ in range(4):
            cx, cy = ox + rng.randint(4, 24), rng.randint(4, 26)
            for k in range(4):
                px(im, cx + k, cy + (k % 2), (66, 74, 78, 255))
                px(im, cx + k, cy + (k % 2) - 1, (108, 116, 120, 255))

    make_4tile("mountain_floor.png", (86, 94, 98), (68, 76, 80), (104, 112, 116, 255), mtn_det)

    # 城镇与青云坊市低饱和青玉石板
    def plaza_det(im, ox, t):
        for x in range(32):
            px(im, ox + x, 0, (86, 94, 96, 255))
            px(im, ox + x, 16, (92, 100, 102, 255))
        for y in range(32):
            px(im, ox + (0 if y < 16 else 16), y, (86, 94, 96, 255))
        if t == 1:
            px(im, ox + 10, 15, (76, 98, 72, 255))
            px(im, ox + 11, 15, (86, 108, 80, 255))

    make_4tile("market_pavement.png", (116, 124, 122), (98, 106, 106), (132, 140, 136), plaza_det)

    # 古修洞府墨青古石砖
    def cave_det(im, ox, t):
        for x in range(32):
            px(im, ox + x, 0, (28, 34, 42, 255))
            px(im, ox + x, 16, (30, 36, 44, 255))
        for y in range(32):
            px(im, ox + (0 if y < 16 else 16), y, (28, 34, 42, 255))
        if t == 3:
            for rx in (12, 13, 14, 15):
                px(im, ox + rx, 8, (64, 134, 142, 255))

    make_4tile("cave_floor.png", (46, 54, 64), (36, 42, 52), (58, 66, 78, 255), cave_det)

    # 乡间暖黄土石径 (128x32 4变体 + 兼容单张 dirt_path.png)
    def dirt_det(im, ox, t):
        for _ in range(5):
            sx, sy = ox + rng.randint(3, 28), rng.randint(3, 28)
            px(im, sx, sy, (118, 108, 92, 255))
            px(im, sx + 1, sy, (164, 152, 130, 255))

    make_4tile("terrain_path_dirt.png", (152, 138, 114), (132, 118, 96), (168, 154, 128), dirt_det)
    Image.open(os.path.join(out_dir, "terrain_path_dirt.png")).crop((0, 0, 32, 32)).save(os.path.join(out_dir, "dirt_path.png"))

    # 农田药圃垄沟 (64x32)
    farm = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    for t in range(2):
        ox = t * 32
        for y in range(32):
            furrow = (y % 8 in (0, 1))
            ridge = (y % 8 in (3, 4))
            for x in range(32):
                n = rng.randint(-4, 4)
                base = (76, 60, 44) if furrow else ((112, 90, 66) if ridge else (96, 76, 56))
                px(farm, ox + x, y, (clamp(base[0] + n), clamp(base[1] + n), clamp(base[2] + n), 255))
        # 垄上嫩绿草药幼苗
        for row_y in (4, 12, 20, 28):
            for col_x in range(4, 30, 8):
                if (col_x + row_y + t) % 2 == 0:
                    px(farm, ox + col_x, row_y - 1, (82, 118, 68, 255))
                    px(farm, ox + col_x + 1, row_y - 2, (114, 148, 92, 255))
                    px(farm, ox + col_x - 1, row_y - 2, (96, 132, 78, 255))
    farm.save(os.path.join(out_dir, "terrain_farmland.png"))

    # 黛碧灵溪流动水面 (128x32, 4帧丝滑水流动画)
    water = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        ox = f * 32
        for y in range(32):
            for x in range(32):
                wy = (y + f * 8) % 32
                wave = math.sin(x * 0.32 + wy * 0.25) + 0.6 * math.cos(wy * 0.4 - x * 0.15)
                if wave > 1.28:
                    c = (162, 198, 196, 255)
                elif wave > 0.35:
                    c = (78, 126, 132, 255)
                else:
                    c = (58, 102, 110, 255)
                px(water, ox + x, y, c)
    water.save(os.path.join(out_dir, "water_tile.png"))


# =====================================================================
# 3. 古风 UI 纹理组件库（深墨青回纹九宫格、暖宣纸、物品格、丹田阵图、丹鼎工坊）
# =====================================================================
def build_classical_ui_textures():
    ui_dir = os.path.join(ASSETS, "ui")
    os.makedirs(ui_dir, exist_ok=True)
    rng = random.Random(9988)

    # 1) 深墨青描暗金回纹九宫格主面板 ui_panel_ink.png (96x96)
    ink = Image.new("RGBA", (96, 96), (17, 25, 31, 240))
    for y in range(96):
        for x in range(96):
            n = rng.randint(-3, 3)
            px(ink, x, y, (clamp(17 + n), clamp(25 + n), clamp(31 + n), 240))
    dr = ImageDraw.Draw(ink)
    gold = (188, 156, 86, 255)
    jade = (62, 112, 106, 220)
    dr.rectangle((0, 0, 95, 95), outline=(10, 14, 18, 255))
    dr.rectangle((1, 1, 94, 94), outline=gold)
    dr.rectangle((4, 4, 91, 91), outline=jade)
    # 四角中式回纹装饰
    for cx, cy, dx, dy in ((2, 2, 1, 1), (93, 2, -1, 1), (2, 93, 1, -1), (93, 93, -1, -1)):
        dr.line((cx, cy, cx + dx * 12, cy), fill=gold)
        dr.line((cx, cy, cx, cy + dy * 12), fill=gold)
        x0, x1 = sorted((cx + dx * 4, cx + dx * 8))
        y0, y1 = sorted((cy + dy * 4, cy + dy * 8))
        dr.rectangle((x0, y0, x1, y1), outline=gold)
    ink.save(os.path.join(ui_dir, "ui_panel_ink.png"))

    # 2) 宣纸微纹书卷底板 ui_panel_xuan.png (96x96, 暗暖古籍羊皮宣纸色调，兼顾浅色文字与深色文字)
    xuan = Image.new("RGBA", (96, 96), (34, 38, 36, 242))
    for y in range(96):
        for x in range(96):
            fiber = 3 if (x * 5 + y * 13) % 19 == 0 else 0
            n = rng.randint(-3, 3) + fiber
            px(xuan, x, y, (clamp(32 + n), clamp(38 + n), clamp(38 + n), 242))
    xdr = ImageDraw.Draw(xuan)
    xdr.rectangle((1, 1, 94, 94), outline=(168, 142, 86, 255))
    xdr.rectangle((3, 3, 92, 92), outline=(88, 118, 108, 180))
    xuan.save(os.path.join(ui_dir, "ui_panel_xuan.png"))

    # 3) 古铜方格物品槽 ui_slot_frame.png (48x48)
    slot = Image.new("RGBA", (48, 48), (16, 22, 28, 230))
    sdr = ImageDraw.Draw(slot)
    sdr.rectangle((0, 0, 47, 47), outline=(10, 14, 18, 255))
    sdr.rectangle((1, 1, 46, 46), outline=(146, 126, 78, 235))
    sdr.rectangle((2, 2, 45, 45), outline=(42, 62, 66, 200))
    for cx, cy in ((3, 3), (44, 3), (3, 44), (44, 44)):
        px(slot, cx, cy, (206, 176, 102, 255))
    slot.save(os.path.join(ui_dir, "ui_slot_frame.png"))

    # 4) 修炼界面·丹田周天五行阵图 ui_dantian_bg.png (256x256)
    dan = Image.new("RGBA", (256, 256), (14, 21, 27, 220))
    ddr = ImageDraw.Draw(dan)
    cx, cy = 128, 128
    for r, col in ((112, (62, 110, 106, 160)), (96, (186, 154, 84, 185)), (62, (62, 110, 106, 140)), (32, (196, 168, 96, 200))):
        ddr.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=2)
    # 八卦方位刻度线
    for i in range(8):
        ang = i * math.pi / 4.0
        x0, y0 = int(cx + math.cos(ang) * 62), int(cy + math.sin(ang) * 62)
        x1, y1 = int(cx + math.cos(ang) * 112), int(cy + math.sin(ang) * 112)
        ddr.line((x0, y0, x1, y1), fill=(168, 142, 82, 120), width=1)
    # 中心太极丹田光核
    ddr.ellipse((cx - 18, cy - 18, cx + 18, cy + 18), fill=(48, 108, 112, 140), outline=(154, 218, 210, 220))
    dan.save(os.path.join(ui_dir, "ui_dantian_bg.png"))


if __name__ == "__main__":
    build_all_classical_characters()
    build_classical_tilesets()
    build_classical_ui_textures()
    print("Classical 32x48 characters, low-saturation tilesets, and Xianxia UI textures built!")
