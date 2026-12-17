"""Batch-5.6B Rev2 四方向自然河岸素材加工 + 石桥分层拆分脚本
严格保留 Batch-5.6B Rev1 全部文件不覆盖。
原图：assets/raw/chatgpt_batch5_6b_rev2_riverbanks.png (1024x682，源图上传为 JPG，已无损转存 PNG)
输出：assets/art_test/batch5_6/riverbanks_rev2/*.png + batch5_6b_rev2_meta.json

加工约束：
- 仅使用硬二值透明通道（alpha = 0 或 255），禁止模糊、禁止双线性插值、禁止大范围半透明羽化。
- 全程 Image.NEAREST 缩放（自由形状 0.50x，方形过渡/浅水瓦片 32x32）。
- 完整区分四方向直线河岸（N/S/W/E）与四方向 45° 斜向河岸（NW/NE/SW/SE）。
- 只读读取 Batch-4 stone_bridge_v3.png 并输出拆分后的 bridge_back_and_deck.png / bridge_front_railing.png。
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets/raw/chatgpt_batch5_6b_rev2_riverbanks.png"
BRIDGE_SRC = ROOT / "assets/art_test/environment_batch4/stone_bridge_v3.png"
OUT = ROOT / "assets/art_test/batch5_6/riverbanks_rev2"
SCALE = 0.50

# Row 1 (16 items sorted by x//80, y) 人工逐一核对后的真实方向映射
R1_MAP = [
    ("straight_n_01", "straight_n", ["E", "W"]),
    ("straight_s_01", "straight_s", ["E", "W"]),
    ("straight_n_02", "straight_n", ["E", "W"]),
    ("straight_s_02", "straight_s", ["E", "W"]),
    ("straight_n_03", "straight_n", ["E", "W"]),
    ("straight_s_03", "straight_s", ["E", "W"]),
    ("straight_w_01", "straight_w", ["N", "S"]),
    ("straight_w_02", "straight_w", ["N", "S"]),
    ("straight_e_01", "straight_e", ["N", "S"]),
    ("straight_w_03", "straight_w", ["N", "S"]),
    ("straight_s_04", "straight_s", ["E", "W"]),
    ("straight_n_04", "straight_n", ["E", "W"]),
    ("straight_s_05", "straight_s", ["E", "W"]),
    ("straight_n_05", "straight_n", ["E", "W"]),
    ("straight_s_06", "straight_s", ["E", "W"]),
    ("straight_n_06", "straight_n", ["E", "W"]),
]

# Row 2 (12 items sorted left-to-right) 人工逐一核对后的真实 45° 方向映射
R2_MAP = [
    ("diag45_nw_01", "diag45_nw", ["NE", "SW"]),
    ("diag45_nw_02", "diag45_nw", ["NE", "SW"]),
    ("diag45_nw_03", "diag45_nw", ["NE", "SW"]),
    ("diag45_se_01", "diag45_se", ["NE", "SW"]),
    ("diag45_nw_04", "diag45_nw", ["NE", "SW"]),
    ("diag45_nw_05", "diag45_nw", ["NE", "SW"]),
    ("diag45_ne_01", "diag45_ne", ["NW", "SE"]),
    ("diag45_ne_02", "diag45_ne", ["NW", "SE"]),
    ("diag45_sw_01", "diag45_sw", ["NW", "SE"]),
    ("diag45_ne_03", "diag45_ne", ["NW", "SE"]),
    ("diag45_se_02", "diag45_se", ["NE", "SW"]),
    ("diag45_se_03", "diag45_se", ["NE", "SW"]),
]


def clean_hard_binary_bg(crop: np.ndarray, is_square_tile: bool) -> np.ndarray:
    """硬二值透明去黑底/暗黄绿杂边，不做任何模糊或大范围半透明羽化。"""
    rgba = crop.copy()
    h, w = rgba.shape[:2]
    if is_square_tile:
        rgba[:, :, 3] = 255
        if h > 10 and w > 10:
            rgba = rgba[2:h - 2, 2:w - 2]
        return rgba

    r = rgba[:, :, 0].astype(np.int16)
    g = rgba[:, :, 1].astype(np.int16)
    b = rgba[:, :, 2].astype(np.int16)
    mx = np.maximum(np.maximum(r, g), b)
    dark = (mx < 38).astype(np.uint8)
    pad = np.pad(dark, 1, mode="constant", constant_values=1)
    ff = pad.copy()
    mask = np.zeros((h + 4, w + 4), np.uint8)
    cv2.floodFill(ff, mask, (0, 0), 2)
    bg = (ff[1:-1, 1:-1] == 2)

    # 剥离外缘 1px 低亮暗棕/暗黄绿压缩噪点（保持硬二值 alpha）
    k3 = np.ones((3, 3), np.uint8)
    edge = (cv2.dilate(bg.astype(np.uint8), k3) > 0) & (~bg)
    dark_fringe = edge & (mx < 58) & (b < 42)
    bg = bg | dark_fringe
    rgba[:, :, 3] = np.where(bg, 0, 255).astype(np.uint8)
    return rgba


def harmonize_colors(rgba: np.ndarray) -> np.ndarray:
    """将水体与草地色调轻度对齐 Batch-3 Rev2（草地 [97,116,52]、水体 [26,97,97]），保持像素锐利。"""
    out = rgba.copy()
    op = out[:, :, 3] > 0
    r = out[:, :, 0].astype(np.float32)
    g = out[:, :, 1].astype(np.float32)
    b = out[:, :, 2].astype(np.float32)

    is_water = op & (b > r + 10) & (g > r + 10)
    r[is_water] = np.clip(r[is_water] * 0.72, 0, 255)
    g[is_water] = np.clip(g[is_water] * 1.04, 0, 255)
    b[is_water] = np.clip(b[is_water] * 1.05, 0, 255)

    is_grass = op & (g > b + 20) & (g >= r - 12) & (~is_water)
    r[is_grass] = np.clip(r[is_grass] * 0.90, 0, 255)
    g[is_grass] = np.clip(g[is_grass] * 0.97, 0, 255)
    b[is_grass] = np.clip(b[is_grass] * 0.92, 0, 255)

    out[:, :, 0] = r.astype(np.uint8)
    out[:, :, 1] = g.astype(np.uint8)
    out[:, :, 2] = b.astype(np.uint8)
    return out


def split_stone_bridge() -> dict:
    """只读读取 Batch-4 stone_bridge_v3.png (164x86)，按实测前栏杆顶部折线拆分为后桥面+前护栏两层。"""
    src = np.array(Image.open(BRIDGE_SRC).convert("RGBA"))
    h, w = src.shape[:2]
    # 实测前侧护栏顶缘折线（覆盖 6 根前石柱顶部与前侧扶手顶缘）
    ctrl = np.array([
        [0, 62], [24, 54], [27, 43], [35, 43], [42, 32], [50, 32],
        [65, 21], [74, 21], [84, 24], [95, 18], [104, 18], [116, 26],
        [122, 24], [130, 24], [144, 34], [154, 34], [163, 48]
    ], dtype=np.float32)
    xs = np.arange(w, dtype=np.float32)
    ys_cut = np.interp(xs, ctrl[:, 0], ctrl[:, 1])

    front = src.copy()
    back = src.copy()
    yy = np.arange(h, dtype=np.float32)[:, None]
    is_front = (yy >= ys_cut[None, :]) & (src[:, :, 3] > 0)
    front[~is_front, 3] = 0
    # 后桥面保留完整桥体（避免出现 1px 缝隙），前护栏叠加在主角前方即可完美遮挡主角脚部！
    Image.fromarray(back).save(OUT / "bridge_back_and_deck.png")
    Image.fromarray(front).save(OUT / "bridge_front_railing.png")
    return {
        "source": "res://assets/art_test/environment_batch4/stone_bridge_v3.png",
        "size": [w, h],
        "anchor_px": [82, 72],
        "back_and_deck_res": "res://assets/art_test/batch5_6/riverbanks_rev2/bridge_back_and_deck.png",
        "front_railing_res": "res://assets/art_test/batch5_6/riverbanks_rev2/bridge_front_railing.png",
        "walkable_deck_centerline_local": [
            [-74, -15], [-50, -28], [-30, -39], [0, -47], [30, -41], [50, -31], [74, -16]
        ],
    }


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    im = Image.open(RAW).convert("RGBA")
    arr = np.array(im)
    mx = arr[:, :, :3].max(axis=2)
    fg = (mx > 46).astype(np.uint8)
    fg[:, :92] = 0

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
    assert len(bands) == 8, f"Expected 8 rows, got {len(bands)}"

    meta = {
        "batch": "Batch-5.6B Rev2 Natural Riverbanks",
        "raw": "res://assets/raw/chatgpt_batch5_6b_rev2_riverbanks.png",
        "raw_note": "Uploaded as 1024x682 JPG RGB (no native alpha; #000000 backdrop with dark compression fringe), archived losslessly as PNG",
        "alpha_mode": "hard binary (0 or 255), zero blur, zero bilinear, zero wide feathering",
        "scale_freeform": SCALE,
        "tile_base_px": 32,
        "resample": "NEAREST",
        "bridge_layers": split_stone_bridge(),
        "items": {},
    }

    row_prefixes = [None, None, "arc_concave", "arc_convex", "corner", "trans", "shallow", "prop"]
    total = 0
    for ri, (y0, y1) in enumerate(bands):
        sub = fg[y0:y1, :]
        _, _, st, _ = cv2.connectedComponentsWithStats(sub, 8)
        bs = [tuple(int(v) for v in s) for s in st[1:] if s[4] > 450]
        if ri == 0:
            bs.sort(key=lambda b: (b[0] // 80, b[1]))
        else:
            bs.sort(key=lambda b: b[0])

        is_sq = ri in (5, 6)
        for ci, (x, y, w, h, _) in enumerate(bs):
            gy0 = y0 + y
            pad = 2 if not is_sq else 0
            crop = arr[max(0, gy0 - pad):min(arr.shape[0], gy0 + h + pad),
                       max(0, x - pad):min(arr.shape[1], x + w + pad)]
            cleaned = clean_hard_binary_bg(crop, is_sq)
            cleaned = harmonize_colors(cleaned)

            if is_sq:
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

            if ri == 0:
                item_id, cat, dirs = R1_MAP[ci]
            elif ri == 1:
                item_id, cat, dirs = R2_MAP[ci]
            else:
                cat = row_prefixes[ri]
                item_id = f"{cat}_{ci + 1:02d}"
                dirs = ["E", "W"] if ri in (2, 3) else []

            Image.fromarray(out_arr).save(OUT / f"{item_id}.png")
            H, W = out_arr.shape[:2]
            anchor = [W // 2, H // 2] if not is_sq else [0, 0]
            step_x = (W - 2) if cat in ("straight_n", "straight_s") else (32 if is_sq else None)
            step_y = (H - 2) if cat in ("straight_w", "straight_e") else (32 if is_sq else None)
            meta["items"][item_id] = {
                "category": cat,
                "row": ri + 1,
                "col": ci + 1,
                "res_path": f"res://assets/art_test/batch5_6/riverbanks_rev2/{item_id}.png",
                "raw_rect": [x, gy0, w, h],
                "size": [W, H],
                "anchor_px": anchor,
                "connect_dirs": dirs,
                "repeat_step_x_px": step_x,
                "repeat_step_y_px": step_y,
            }
            total += 1
        print(f"Row {ri+1}: {len(bs):2d} items extracted")

    (OUT / "batch5_6b_rev2_meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print("Total Rev2 items:", total, "+ 2 bridge layer PNGs saved.")


if __name__ == "__main__":
    main()
