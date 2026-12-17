"""Batch-5.6B 自然河岸素材加工管线
原图：assets/raw/chatgpt_batch5_6b_riverbanks.png (1024x682，源为 JPG 转无损 PNG)
输出：assets/art_test/batch5_6/riverbanks/*.png + batch5_6b_meta.json

加工策略：
- 严格去除标题栏、左侧中文标签与深黑/暖棕背景光晕。
- 32px 基础瓦片体系：
  - Row 6 (过渡地块) & Row 7 (浅水与水下石块)：精确裁切正方形内容并 NEAREST 缩至 32x32。
  - Row 1~5 (直线/斜向/内弧/外弧/转角) & Row 8 (水岸装饰)：精确 0.50x (1/2) NEAREST 缩放，保证像素锐利。
- 色调统一：将草地像素轻度贴近 Batch-3 Rev2 草地 [97, 116, 52]，将水体像素贴近 Batch-3 Rev2 碧青水体 [26, 97, 97]。
- 河岸水缘自然透明淡出（保留现有 4 FPS 水面动画，不用大片静态水块覆盖水面）。
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets/raw/chatgpt_batch5_6b_riverbanks.png"
OUT = ROOT / "assets/art_test/batch5_6/riverbanks"
SCALE = 0.50

ROW_SPECS = [
    ("straight", "straight_n", False),
    ("diag45", "diag45_nw", False),
    ("concave", "arc_concave", False),
    ("convex", "arc_convex", False),
    ("corner", "corner", False),
    ("transition", "trans", True),
    ("shallow", "shallow", True),
    ("prop", "prop", False),
]


def remove_dark_bg_and_glow(crop: np.ndarray, is_square_tile: bool, fade_water_bottom: bool) -> np.ndarray:
    """从边界漫水填充去除黑底与暖棕低亮光晕，不破坏内部深色石缝阴影。"""
    rgba = crop.copy()
    h, w = rgba.shape[:2]
    r = rgba[:, :, 0].astype(np.float32)
    g = rgba[:, :, 1].astype(np.float32)
    b = rgba[:, :, 2].astype(np.float32)
    mx = np.maximum(np.maximum(r, g), b)

    if is_square_tile:
        # 过渡/浅水方形瓦片：去掉四周圆角黑边即可，内部 100% 不透明
        rgba[:, :, 3] = 255
        # 内缩 2px 去掉 JPG 圆角黑边
        if h > 10 and w > 10:
            rgba = rgba[2:h - 2, 2:w - 2]
        return rgba

    # 非方形素材：基于亮度从图像外围做 flood-fill 去除黑底 + 暖棕光晕
    dark = (mx < 46).astype(np.uint8)
    # 边界种子漫水填充
    pad = np.pad(dark, 1, mode="constant", constant_values=1)
    ff = pad.copy()
    mask = np.zeros((h + 4, w + 4), np.uint8)
    cv2.floodFill(ff, mask, (0, 0), 2)
    bg = (ff[1:-1, 1:-1] == 2)

    # 再剥离外缘 1px 残留暖暗光晕（低饱和暗棕/暗黄）
    k3 = np.ones((3, 3), np.uint8)
    edge = (cv2.dilate(bg.astype(np.uint8), k3) > 0) & (~bg)
    warm_glow = edge & (mx < 68) & ((r - b) > 8) & (g < 64)
    bg = bg | warm_glow

    rgba[:, :, 3] = np.where(bg, 0, 255).astype(np.uint8)

    # 河岸底部水缘轻度半透明过渡（让底层的 4 FPS 动态水面自然透出）
    if fade_water_bottom:
        op = rgba[:, :, 3] > 0
        is_water = op & (b >= r + 4) & (g >= r + 4) & (mx < 145)
        dist_bg = cv2.distanceTransform(op.astype(np.uint8), cv2.DIST_L2, 3)
        # 距离透明水缘 1..5 px 的水体像素平滑淡出，保留石岸 100% 锐利不透明
        fade = is_water & (dist_bg <= 5.5)
        alpha_f = np.clip((dist_bg - 0.5) / 5.0, 0.0, 1.0) * 255.0
        rgba[:, :, 3] = np.where(fade, alpha_f.astype(np.uint8), rgba[:, :, 3])
    return rgba


def harmonize_colors(rgba: np.ndarray) -> np.ndarray:
    """将草地与水体色调轻度对齐 Batch-3 Rev2（草地 [97,116,52]、水体 [26,97,97]），保留石块原色。"""
    out = rgba.copy()
    op = out[:, :, 3] > 0
    r = out[:, :, 0].astype(np.float32)
    g = out[:, :, 1].astype(np.float32)
    b = out[:, :, 2].astype(np.float32)

    # 水体像素：B 与 G 明显高于 R -> 轻度向 Rev2 碧青 [26, 97, 97] 靠拢
    is_water = op & (b > r + 10) & (g > r + 10)
    r[is_water] = np.clip(r[is_water] * 0.72, 0, 255)
    g[is_water] = np.clip(g[is_water] * 1.04, 0, 255)
    b[is_water] = np.clip(b[is_water] * 1.05, 0, 255)

    # 草地像素：G 明显高于 B 且偏黄绿 -> 轻度降低暖黄偏向 Rev2 低饱和青草
    is_grass = op & (g > b + 22) & (g >= r - 12) & (~is_water)
    r[is_grass] = np.clip(r[is_grass] * 0.90, 0, 255)
    g[is_grass] = np.clip(g[is_grass] * 0.97, 0, 255)
    b[is_grass] = np.clip(b[is_grass] * 0.92, 0, 255)

    out[:, :, 0] = r.astype(np.uint8)
    out[:, :, 1] = g.astype(np.uint8)
    out[:, :, 2] = b.astype(np.uint8)
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    im = Image.open(RAW).convert("RGBA")
    arr = np.array(im)
    mx = arr[:, :, :3].max(axis=2)
    fg = (mx > 52).astype(np.uint8)
    fg[:36, :] = 0
    fg[:, :88] = 0

    # 检测 8 行
    row_proj = fg.sum(axis=1)
    in_b = False
    bands = []
    for y, v in enumerate(row_proj):
        if v > 35 and not in_b:
            y0 = y
            in_b = True
        elif v <= 35 and in_b:
            if y - y0 > 24:
                bands.append((y0, y))
            in_b = False
    if in_b:
        bands.append((y0, len(row_proj)))
    assert len(bands) == 8, f"Expected 8 rows, got {len(bands)}"

    meta = {
        "batch": "Batch-5.6B Natural Riverbanks",
        "raw": "res://assets/raw/chatgpt_batch5_6b_riverbanks.png",
        "raw_note": "Source uploaded as 1024x682 JPG on dark background (#070705 + warm halo), archived losslessly as PNG",
        "tile_base_px": 32,
        "scale_freeform": SCALE,
        "resample": "NEAREST",
        "color_harmonization": "water aligned toward Rev2 teal [26,97,97], grass toward Rev2 [97,116,52]",
        "directional_audit": {
            "straight_banks_present": ["N (grass top, water bottom) x6"],
            "straight_banks_missing": ["S (grass bottom, water top)", "W (grass left, water right)", "E (grass right, water left)"],
            "diag45_present": ["NW '/' (grass top-left, water bottom-right) x11"],
            "diag45_derivable_by_flip_h": ["NE '\\' (grass top-right, water bottom-left)"],
            "diag45_missing": ["SW '\\' (grass bottom-left, water top-right)", "SE '/' (grass bottom-right, water top-left)"],
            "corners_present": ["NW outer (5-1,5-3,5-5,5-7)", "NE outer (5-2,5-4,5-8,5-9)", "SW inner (5-6)", "SE inner (5-10)"],
            "arcs_present": ["Concave (Row 3 x7)", "Convex (Row 4 x7)"],
        },
        "items": {},
    }

    total = 0
    for ri, (y0, y1) in enumerate(bands):
        cat, prefix, is_sq = ROW_SPECS[ri]
        col_proj = fg[y0:y1, :].sum(axis=0)
        in_c = False
        cols = []
        for x, v in enumerate(col_proj):
            if v > 4 and not in_c:
                x0 = x
                in_c = True
            elif v <= 4 and in_c:
                if x - x0 > 18:
                    cols.append((x0, x))
                in_c = False
        if in_c:
            cols.append((x0, len(col_proj)))

        for ci, (x0, x1) in enumerate(cols):
            pad = 2 if not is_sq else 0
            crop = arr[max(0, y0 - pad):min(arr.shape[0], y1 + pad),
                       max(0, x0 - pad):min(arr.shape[1], x1 + pad)]
            fade_water = cat in ("straight", "diag45", "concave", "convex", "corner")
            cleaned = remove_dark_bg_and_glow(crop, is_sq, fade_water)
            cleaned = harmonize_colors(cleaned)

            if is_sq:
                img = Image.fromarray(cleaned).resize((32, 32), Image.NEAREST)
                out_arr = np.array(img)
            else:
                tw = max(1, round(cleaned.shape[1] * SCALE))
                th = max(1, round(cleaned.shape[0] * SCALE))
                img = Image.fromarray(cleaned).resize((tw, th), Image.NEAREST)
                out_arr = np.array(img)
                ys, xs = np.where(out_arr[:, :, 3] > 0)
                if len(ys) > 0:
                    out_arr = out_arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

            item_id = f"{prefix}_{ci + 1:02d}"
            out_path = OUT / f"{item_id}.png"
            Image.fromarray(out_arr).save(out_path)
            H, W = out_arr.shape[:2]

            # 针对不同类别记录锚点、连接方向、步长与碰撞范围
            dirs = []
            step_x = None
            step_y = None
            col_rect = [-(W // 2), -(H // 2), W, H // 2]
            if cat == "straight":
                dirs = ["E", "W"]
                step_x = W - 2
                col_rect = [-(W // 2), -H + 8, W, H - 10]
            elif cat == "diag45":
                dirs = ["NE", "SW"]
                step_x = 24
                step_y = 24
                col_rect = [-(W // 2) + 4, -(H // 2), W - 8, H // 2]
            elif cat in ("concave", "convex"):
                dirs = ["E", "W"]
                col_rect = [-(W // 2) + 4, -(H // 2), W - 8, H // 2]
            elif cat == "corner":
                # 5-1,3,5,7 = NW; 5-2,4,8,9 = NE; 5-6 = SW_inner; 5-10 = SE_inner
                idx1 = ci + 1
                if idx1 in (1, 3, 5, 7):
                    dirs = ["S", "E"]
                elif idx1 in (2, 4, 8, 9):
                    dirs = ["S", "W"]
                elif idx1 == 6:
                    dirs = ["N", "E"]
                else:
                    dirs = ["N", "W"]
            elif is_sq:
                step_x = 32
                step_y = 32
                col_rect = [0, 0, 0, 0] if cat == "transition" else [-16, -16, 32, 32]
            else:
                col_rect = [-(W // 2) + 4, -8, max(8, W - 8), 8]

            anchor = [W // 2, H - 4] if not is_sq else [0, 0]
            meta["items"][item_id] = {
                "category": cat,
                "row": ri + 1,
                "col": ci + 1,
                "res_path": f"res://assets/art_test/batch5_6/riverbanks/{item_id}.png",
                "raw_rect": [int(x0), int(y0), int(x1 - x0), int(y1 - y0)],
                "size": [W, H],
                "anchor_px": anchor,
                "connect_dirs": dirs,
                "repeat_step_x_px": step_x,
                "repeat_step_y_px": step_y,
                "collision_rect": col_rect,
            }
            total += 1
        print(f"Row {ri+1} ({cat:10s}): {len(cols):2d} items extracted")

    (OUT / "batch5_6b_meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print("Total extracted:", total, "-> saved batch5_6b_meta.json")


if __name__ == "__main__":
    main()
