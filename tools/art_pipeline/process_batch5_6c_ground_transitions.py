"""Batch-5.6C 地表融合系统素材加工管线（C1～C7 全分类提取）
原图：assets/raw/chatgpt_batch5_6c_ground_transitions.png (1024x682，源图上传为 JPG，已无损转存 PNG)
输出：assets/art_test/batch5_6/ground_transitions/*.png + batch5_6c_meta.json

加工约束：
- 硬二值透明通道（alpha = 0 或 255），零模糊、零双线性插值、零大范围半透明羽化。
- 全程 Image.NEAREST 缩放：完整方形瓦片缩至 32x32，边缘贴片/不规则地块/地表装饰按 0.50x 缩放。
- 精确对齐 Batch-3 Rev2 色调：
  - 草地 [124,126,58] -> [97,116,52] (R*0.78, G*0.92, B*0.89)
  - 石板 [124,115,111] -> [144,131,129] (R*1.12, G*1.11, B*1.13)
  - 泥土 [163,139,97] -> [189,136,79] (R*1.10, G*0.98, B*0.84)
- 清除外缘 1~2px 暗阴影边，防止地表贴片出现“悬浮平台/凸起石墙”错觉。
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets/raw/chatgpt_batch5_6c_ground_transitions.png"
OUT = ROOT / "assets/art_test/batch5_6/ground_transitions"
SCALE = 0.50

ROW_META = [
    ("C1", "c1_stone_grass", "stone_grass"),
    ("C2", "c2_dirt_grass", "dirt_grass"),
    ("C3", "c3_scatter_stone", "scatter_stone"),
    ("C4", "c4_mixed_ground", "mixed_ground"),
    ("C5", "c5_edge_corner", "edge_corner"),
    ("C6", "c6_irregular_patch", "irregular_patch"),
    ("C7", "c7_ground_detail", "ground_detail"),
]


def clean_flat_ground(crop: np.ndarray, is_full_square: bool) -> np.ndarray:
    """硬二值去黑底 + 剥离外缘暗影边（消除悬浮感），零模糊。"""
    rgba = crop.copy()
    h, w = rgba.shape[:2]
    if is_full_square:
        rgba[:, :, 3] = 255
        if h > 10 and w > 10:
            rgba = rgba[2:h - 2, 2:w - 2]
        return rgba

    r = rgba[:, :, 0].astype(np.int16)
    g = rgba[:, :, 1].astype(np.int16)
    b = rgba[:, :, 2].astype(np.int16)
    mx = np.maximum(np.maximum(r, g), b)
    dark = (mx < 42).astype(np.uint8)
    pad = np.pad(dark, 1, mode="constant", constant_values=1)
    ff = pad.copy()
    mask = np.zeros((h + 4, w + 4), np.uint8)
    cv2.floodFill(ff, mask, (0, 0), 2)
    bg = (ff[1:-1, 1:-1] == 2)

    # 剥离外缘 2px 暗棕/暗黑阴影边（避免平面贴片产生悬浮厚边）
    k3 = np.ones((3, 3), np.uint8)
    for _ in range(2):
        edge = (cv2.dilate(bg.astype(np.uint8), k3) > 0) & (~bg)
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        shadow_rim = edge & (luma < 56)
        bg = bg | shadow_rim

    rgba[:, :, 3] = np.where(bg, 0, 255).astype(np.uint8)
    return rgba


def calibrate_to_rev2(rgba: np.ndarray) -> np.ndarray:
    """按实测 RGB 比例将草地、石板、泥土分别对齐 Batch-3 Rev2 色调。"""
    out = rgba.copy()
    op = out[:, :, 3] > 0
    r = out[:, :, 0].astype(np.float32)
    g = out[:, :, 1].astype(np.float32)
    b = out[:, :, 2].astype(np.float32)

    is_grass = op & (g > b + 20) & (g >= r - 10)
    is_stone = op & (np.abs(r - b) < 18) & (np.abs(r - g) < 18) & ((r + g + b) > 220) & (~is_grass)
    is_dirt = op & (r > g + 12) & (g > b + 12) & (~is_grass) & (~is_stone)

    # 草地对齐 Rev2 [97, 116, 52]
    r[is_grass] = np.clip(r[is_grass] * 0.79, 0, 255)
    g[is_grass] = np.clip(g[is_grass] * 0.92, 0, 255)
    b[is_grass] = np.clip(b[is_grass] * 0.89, 0, 255)

    # 石板对齐 Rev2 [144, 131, 129]
    r[is_stone] = np.clip(r[is_stone] * 1.11, 0, 255)
    g[is_stone] = np.clip(g[is_stone] * 1.10, 0, 255)
    b[is_stone] = np.clip(b[is_stone] * 1.12, 0, 255)

    # 泥土对齐 Rev2 [189, 136, 79]
    r[is_dirt] = np.clip(r[is_dirt] * 1.09, 0, 255)
    g[is_dirt] = np.clip(g[is_dirt] * 0.98, 0, 255)
    b[is_dirt] = np.clip(b[is_dirt] * 0.84, 0, 255)

    out[:, :, 0] = r.astype(np.uint8)
    out[:, :, 1] = g.astype(np.uint8)
    out[:, :, 2] = b.astype(np.uint8)
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    im = Image.open(RAW).convert("RGBA")
    arr = np.array(im)
    mx = arr[:, :, :3].max(axis=2)
    fg = (mx > 46).astype(np.uint8)
    fg[:44, :] = 0
    fg[:, :140] = 0

    row_proj = fg.sum(axis=1)
    in_b = False
    bands = []
    for y, v in enumerate(row_proj):
        if v > 30 and not in_b:
            y0 = y
            in_b = True
        elif v <= 30 and in_b:
            if y - y0 > 24:
                bands.append((y0, y))
            in_b = False
    if in_b:
        bands.append((y0, len(row_proj)))
    assert len(bands) == 7, f"Expected 7 rows, got {len(bands)}"

    meta = {
        "batch": "Batch-5.6C Ground Transitions",
        "raw": "res://assets/raw/chatgpt_batch5_6c_ground_transitions.png",
        "raw_note": "Uploaded as 1024x682 JPEG RGB on dark backdrop (#000000..#201c19), archived losslessly as PNG",
        "alpha_mode": "hard binary (0 or 255), zero blur, zero bilinear, outer 2px dark shadow rim removed for flat ground look",
        "tile_base_px": 32,
        "scale_overlay": SCALE,
        "resample": "NEAREST",
        "color_calibration": "aligned grass/stone/dirt RGB to Batch-3 Rev2 targets",
        "items": {},
    }

    total = 0
    for ri, (y0, y1) in enumerate(bands):
        code, prefix, gtype = ROW_META[ri]
        sub = fg[y0:y1, :]
        _, _, st, _ = cv2.connectedComponentsWithStats(sub, 8)
        bs = [tuple(int(v) for v in s) for s in st[1:] if s[4] > 280]
        bs.sort(key=lambda b: (b[0] // 28, b[1]))

        for ci, (x, y, w, h, area) in enumerate(bs):
            gy0 = y0 + y
            # 区分完整方形地表瓦片 vs 透明叠加贴片
            fill_ratio = float(area) / float(max(1, w * h))
            is_full_sq = (ri <= 3 and ci <= 4) or (ri == 4 and ci <= 3 and fill_ratio > 0.85)
            pad = 0 if is_full_sq else 2
            crop = arr[max(0, gy0 - pad):min(arr.shape[0], gy0 + h + pad),
                       max(0, x - pad):min(arr.shape[1], x + w + pad)]
            cleaned = clean_flat_ground(crop, is_full_sq)
            cleaned = calibrate_to_rev2(cleaned)

            if is_full_sq:
                out_arr = np.array(Image.fromarray(cleaned).resize((32, 32), Image.NEAREST))
            else:
                tw = max(1, round(cleaned.shape[1] * SCALE))
                th = max(1, round(cleaned.shape[0] * SCALE))
                out_arr = np.array(Image.fromarray(cleaned).resize((tw, th), Image.NEAREST))
                out_arr[out_arr[:, :, 3] < 128, 3] = 0
                out_arr[out_arr[:, :, 3] >= 128, 3] = 255
                ys, xs = np.where(out_arr[:, :, 3] > 0)
                if len(ys) > 0:
                    out_arr = out_arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

            item_id = f"{prefix}_{ci + 1:02d}"
            Image.fromarray(out_arr).save(OUT / f"{item_id}.png")
            H, W = out_arr.shape[:2]

            # 推断连接方向与拼接规则
            role = "full_tile32" if is_full_sq else "transparent_overlay"
            dirs = ["N", "S", "E", "W"] if is_full_sq else []
            stitch_rule = "32x32 tile grid" if is_full_sq else "free-position overlay on ground"
            if ri <= 3 and not is_full_sq:
                if ci == 5:
                    dirs = ["E", "W"]; stitch_rule = "N edge strip"
                elif ci == 6:
                    dirs = ["E", "W"]; stitch_rule = "S edge strip"
                elif ci == 7:
                    dirs = ["N", "S"]; stitch_rule = "W edge strip"
                elif ci == 8:
                    dirs = ["N", "S"]; stitch_rule = "E edge strip"
                elif ci in (9, 10):
                    dirs = ["S", "E"]; stitch_rule = "NW outer corner"
                elif ci == 11:
                    dirs = ["S", "W"]; stitch_rule = "NE outer corner"
                elif ci in (12, 13):
                    dirs = ["NE", "SW"]; stitch_rule = "45-deg diagonal"

            meta["items"][item_id] = {
                "category": code,
                "ground_type": gtype,
                "role": role,
                "row": ri + 1,
                "col": ci + 1,
                "res_path": f"res://assets/art_test/batch5_6/ground_transitions/{item_id}.png",
                "raw_rect": [x, gy0, w, h],
                "size": [W, H],
                "anchor_px": [0, 0] if is_full_sq else [W // 2, H // 2],
                "connect_dirs": dirs,
                "stitch_rule": stitch_rule,
                "collision": "none (walkable ground)",
            }
            total += 1
        print(f"{code} (Row {ri+1}): {len(bs):2d} items extracted")

    (OUT / "batch5_6c_meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print("Total Batch-5.6C items:", total, "-> saved batch5_6c_meta.json")


if __name__ == "__main__":
    main()
