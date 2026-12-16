#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
将高精度东方古典仙侠像素原画 2x2 图板进行智能品红去底（含抗溢色去边处理）、自动裁剪与统一比例缩放，
输出至 res://assets/environments/ 与 res://assets/portraits/。
"""

import os
from collections import deque
from PIL import Image, ImageDraw

BRAIN = r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486"
PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV_DIR = os.path.join(PROJECT, "assets", "environments")
PORT_DIR = os.path.join(PROJECT, "assets", "portraits")
os.makedirs(ENV_DIR, exist_ok=True)
os.makedirs(PORT_DIR, exist_ok=True)


def is_magenta(r: int, g: int, b: int) -> bool:
    # 兼容 JPEG 压缩带来的轻微品红波动，同时绝不误伤建筑暖红灯笼或朱漆柱
    return (r > 165 and b > 150 and g < 125 and (r - g) > 65 and (b - g) > 55)


def extract_chroma_quadrant(img: Image.Image, qx: int, qy: int, target_w: int, target_h: int, add_shadow: bool = True) -> Image.Image:
    w, h = img.size
    hw, hh = w // 2, h // 2
    sub = img.crop((qx * hw, qy * hh, (qx + 1) * hw, (qy + 1) * hh)).convert("RGBA")
    sw, sh = sub.size
    pix = sub.load()

    # 从四边向内广度优先泛洪去品红底色（并处理树叶/栏杆间的内部品红镂空）
    visited = [[False] * sw for _ in range(sh)]
    q = deque()
    for x in range(sw):
        for y in (0, sh - 1):
            r, g, b, a = pix[x, y]
            if is_magenta(r, g, b):
                visited[y][x] = True
                q.append((x, y))
    for y in range(sh):
        for x in (0, sw - 1):
            if not visited[y][x]:
                r, g, b, a = pix[x, y]
                if is_magenta(r, g, b):
                    visited[y][x] = True
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        pix[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < sw and 0 <= ny < sh and not visited[ny][nx]:
                r, g, b, a = pix[nx, ny]
                if is_magenta(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # 清除树叶/窗格/栏杆内部的残留品红镂空
    for y in range(sh):
        for x in range(sw):
            r, g, b, a = pix[x, y]
            if a > 0 and r > 185 and b > 175 and g < 110 and (r - g) > 85 and (b - g) > 75:
                pix[x, y] = (0, 0, 0, 0)

    # 1px 边缘抗品红溢色（去除 JPEG 边缘泛紫光晕，转为自然深墨色边缘）
    to_despill = []
    for y in range(sh):
        for x in range(sw):
            r, g, b, a = pix[x, y]
            if a > 0:
                has_trans = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < sw and 0 <= ny < sh and pix[nx, ny][3] == 0:
                        has_trans = True
                        break
                if has_trans and (r - g > 35 and b - g > 25):
                    if r > 140 and b > 125 and g < 120:
                        to_despill.append((x, y, (0, 0, 0, 0)))
                    else:
                        to_despill.append((x, y, (34, 38, 42, 230)))
    for x, y, col in to_despill:
        pix[x, y] = col

    # 紧密裁剪非透明包围盒
    bbox = sub.getbbox()
    if bbox:
        sub = sub.crop(bbox)

    # 按等比缩放适配目标尺寸（保持锐利像素质感）
    ratio = min(target_w / max(1, sub.width), target_h / max(1, sub.height))
    nw = max(16, int(round(sub.width * ratio)))
    nh = max(16, int(round(sub.height * ratio)))
    # 先 LANCZOS 缩至目标尺寸保留精致细节，再轻量化透明边缘
    resized = sub.resize((nw, nh), Image.LANCZOS)
    rpix = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpix[x, y]
            if a < 90:
                rpix[x, y] = (0, 0, 0, 0)
            elif a < 220:
                rpix[x, y] = (r, g, b, 255)

    if not add_shadow:
        return resized

    # 底部添加统一左上光照 -> 右下方柔和冷墨色投影
    out = Image.new("RGBA", (nw + 12, nh + 10), (0, 0, 0, 0))
    dr = ImageDraw.Draw(out)
    sh_y0 = max(4, nh - int(nh * 0.16))
    dr.ellipse((8, sh_y0, nw + 8, nh + 7), fill=(16, 24, 30, 82))
    out.alpha_composite(resized, (4, 0))
    return out


def slice_portraits():
    p1 = Image.open(os.path.join(BRAIN, "xianxia_character_portraits_2x2_1797433267007.jpg")).convert("RGBA")
    p2 = Image.open(os.path.join(BRAIN, "xianxia_npc_portraits_2x2_1797433274666.jpg")).convert("RGBA")

    def save_quad(img: Image.Image, qx: int, qy: int, out_name: str):
        w, h = img.size
        hw, hh = w // 2, h // 2
        pad = int(hw * 0.04)
        sub = img.crop((qx * hw + pad, qy * hh + pad, (qx + 1) * hw - pad, (qy + 1) * hh - pad))
        sub = sub.resize((96, 96), Image.LANCZOS)
        sub.save(os.path.join(PORT_DIR, out_name))

    save_quad(p1, 0, 0, "player_mortal.png")
    save_quad(p1, 1, 0, "player_cultivator.png")
    save_quad(p1, 0, 1, "elder_chen.png")
    save_quad(p1, 1, 1, "taoist_xuanchen.png")

    save_quad(p2, 0, 0, "villager_ahu.png")
    save_quad(p2, 1, 0, "physician_lin.png")
    save_quad(p2, 0, 1, "master_wanbao.png")
    save_quad(p2, 1, 1, "alchemist_su.png")
    # 铁山河与凌云霄复用最契合的古典风格立绘（后续可扩展专属立绘）
    save_quad(p2, 0, 0, "smith_tie.png")
    save_quad(p1, 1, 0, "envoy_ling.png")


def main():
    b_img = Image.open(os.path.join(BRAIN, "xianxia_buildings_2x2_oblique_1797433282234.jpg"))
    extract_chroma_quadrant(b_img, 0, 0, 168, 138, True).save(os.path.join(ENV_DIR, "house_village.png"))
    extract_chroma_quadrant(b_img, 1, 0, 184, 152, True).save(os.path.join(ENV_DIR, "house_elder.png"))
    extract_chroma_quadrant(b_img, 0, 1, 168, 154, True).save(os.path.join(ENV_DIR, "ancient_shrine.png"))
    extract_chroma_quadrant(b_img, 1, 1, 184, 168, True).save(os.path.join(ENV_DIR, "pavilion_market.png"))

    e1 = Image.open(os.path.join(BRAIN, "xianxia_environment_sprites_2x2_v2_1797433286678.jpg"))
    extract_chroma_quadrant(e1, 0, 0, 112, 76, False).save(os.path.join(ENV_DIR, "stone_bridge.png"))
    extract_chroma_quadrant(e1, 1, 0, 68, 72, True).save(os.path.join(ENV_DIR, "village_well.png"))
    extract_chroma_quadrant(e1, 0, 1, 118, 116, True).save(os.path.join(ENV_DIR, "pine_tree.png"))
    extract_chroma_quadrant(e1, 1, 1, 86, 118, True).save(os.path.join(ENV_DIR, "bamboo_clump.png"))

    e2 = Image.open(os.path.join(BRAIN, "xianxia_env_sprites_2x2_1797433275151.jpg"))
    extract_chroma_quadrant(e2, 0, 0, 116, 116, True).save(os.path.join(ENV_DIR, "willow_tree.png"))
    extract_chroma_quadrant(e2, 1, 0, 168, 146, True).save(os.path.join(ENV_DIR, "pavilion_jade.png"))
    extract_chroma_quadrant(e2, 0, 1, 38, 56, True).save(os.path.join(ENV_DIR, "stone_lantern.png"))
    extract_chroma_quadrant(e2, 1, 1, 64, 74, True).save(os.path.join(ENV_DIR, "notice_board.png"))

    # 兼容 house_town 使用古典陈宅样式
    extract_chroma_quadrant(b_img, 1, 0, 174, 144, True).save(os.path.join(ENV_DIR, "house_town.png"))
    # 灵树使用古松与垂柳统一低饱和风格
    extract_chroma_quadrant(e2, 0, 0, 108, 108, True).save(os.path.join(ENV_DIR, "spirit_tree.png"))
    extract_chroma_quadrant(e1, 0, 1, 112, 110, True).save(os.path.join(ENV_DIR, "peach_tree.png"))

    slice_portraits()
    print("All classical Xianxia buildings, props, trees, and portraits sliced cleanly!")


if __name__ == "__main__":
    main()
