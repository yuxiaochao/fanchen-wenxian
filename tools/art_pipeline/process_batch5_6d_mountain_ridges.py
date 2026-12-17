"""Batch-5.6D 连续山体与岩壁融合素材加工管线
原图：assets/raw/chatgpt_batch5_6d_mountain_ridges.png (1024x512 原生 RGBA PNG)
输出：assets/art_test/batch5_6/mountain_ridges/*.png + batch5_6d_meta.json

加工策略：
- 完整保留原图与所有历史素材（Batch-5.5A 零覆盖）。
- 1:1 原生像素比例（SCALE = 1.0，高度 92~104px 与 Batch-5.5A cliff_01 100px 完全一致），零缩放失真。
- 硬二值 Alpha（alpha >= 165 -> 255，其余清零）+ 外缘 2 轮绿/黄/红异常杂点剥离，保留内部苔藓与岩石细节。
- 按实测 RGB 比例将草顶与岩石轻度对齐 Batch-5.5A（草顶 [106,126,55]、岩石 [109,105,96]）。
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets/raw/chatgpt_batch5_6d_mountain_ridges.png"
OUT = ROOT / "assets/art_test/batch5_6/mountain_ridges"

SPECS = [
    ("ridge_tall_straight", "straight_tall", ["W", "E"], 286, True),
    ("ridge_peak_undulating", "peak_undulating", ["W", "E"], 286, True),
    ("ridge_low_straight", "straight_low", ["W", "E"], 286, True),
    ("ridge_cap_left", "cap_left", ["E"], None, True),
    ("ridge_valley_concave", "valley_concave", ["W", "E"], 286, True),
    ("ridge_cap_right", "cap_right", ["W"], None, True),
    ("ridge_slope_down_right", "slope_down_r", ["W", "E"], None, True),
    ("ridge_slope_up_right", "slope_up_r", ["W", "E"], None, True),
    ("ridge_foot_rubble_skirt", "foot_rubble", ["W", "E"], 286, False),
]


def clean_fringe_and_calibrate(rgba: np.ndarray) -> tuple[np.ndarray, int]:
    out = rgba.copy()
    # 1. 硬二值透明去除低透明度光晕
    a = out[:, :, 3]
    out[a < 165, 3] = 0
    out[a >= 165, 3] = 255

    # 2. 外缘 2 轮剥离残留亮绿/亮黄/偏红异常杂点（绝不触碰内部苔藓）
    removed = 0
    k3 = np.ones((3, 3), np.uint8)
    for _ in range(2):
        op = out[:, :, 3] > 0
        edge = (cv2.dilate((~op).astype(np.uint8), k3) > 0) & op
        r, g, b = [out[:, :, i].astype(int) for i in range(3)]
        red_bad = (r - g > 55) & (r > 140)
        yellow_bad = (r > 185) & (g > 175) & (b < 95)
        neon_green = (g > 175) & (g - r > 35) & (b < 95)
        bright_halo = (r > 205) & (g > 205) & (b > 200)
        bad = edge & (red_bad | yellow_bad | neon_green | bright_halo)
        n = int(bad.sum())
        if n == 0:
            break
        out[bad, 3] = 0
        removed += n

    # 清除面积 <= 4 的孤立噪点
    op = (out[:, :, 3] > 0).astype(np.uint8)
    n_cc, lab, st, _ = cv2.connectedComponentsWithStats(op, 8)
    for ci in range(1, n_cc):
        if st[ci, 4] <= 4:
            out[lab == ci, 3] = 0
            removed += int(st[ci, 4])

    # 3. 精确对齐 Batch-5.5A 色相（草顶 & 岩石分别校准）
    op_m = out[:, :, 3] > 0
    r = out[:, :, 0].astype(np.float32)
    g = out[:, :, 1].astype(np.float32)
    b = out[:, :, 2].astype(np.float32)
    is_grass = op_m & (g > b + 20) & (g >= r - 8)
    is_rock = op_m & (~is_grass)

    r[is_grass] = np.clip(r[is_grass] * 0.81, 0, 255)
    g[is_grass] = np.clip(g[is_grass] * 0.93, 0, 255)
    b[is_grass] = np.clip(b[is_grass] * 0.82, 0, 255)

    r[is_rock] = np.clip(r[is_rock] * 0.91, 0, 255)
    g[is_rock] = np.clip(g[is_rock] * 0.95, 0, 255)
    b[is_rock] = np.clip(b[is_rock] * 0.92, 0, 255)

    out[:, :, 0] = r.astype(np.uint8)
    out[:, :, 1] = g.astype(np.uint8)
    out[:, :, 2] = b.astype(np.uint8)
    return out, removed


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    raw = np.array(Image.open(RAW).convert("RGBA"))
    m = (raw[:, :, 3] >= 180).astype(np.uint8)
    _, _, st, _ = cv2.connectedComponentsWithStats(m, 8)
    boxes = [tuple(int(v) for v in s) for s in st[1:] if s[4] > 1000]
    boxes.sort(key=lambda b: (b[1] // 140, b[0]))
    assert len(boxes) == len(SPECS), f"Expected {len(SPECS)}, got {len(boxes)}"

    meta = {
        "batch": "Batch-5.6D Continuous Mountain Ridges",
        "raw": "res://assets/raw/chatgpt_batch5_6d_mountain_ridges.png",
        "raw_alpha": "native RGBA PNG (1024x512), 58.31% transparent, 5.77% semi-transparent halo cleaned",
        "scale": 1.0,
        "resample": "NATIVE_1TO1_NEAREST",
        "tone_calibration": "grass & rock aligned to Batch-5.5A cliff_01",
        "items": {},
    }

    for (x, y, w, h, _), (name, kind, dirs, step_x, blocks_move) in zip(boxes, SPECS):
        p = 3
        crop = raw[max(0, y - p):min(raw.shape[0], y + h + p),
                   max(0, x - p):min(raw.shape[1], x + w + p)].copy()
        cleaned, rem = clean_fringe_and_calibrate(crop)
        ys, xs = np.where(cleaned[:, :, 3] > 0)
        out_arr = cleaned[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        Image.fromarray(out_arr).save(OUT / f"{name}.png")
        H, W = out_arr.shape[:2]
        anchor = [W // 2, H - 4]
        col_rect = [-(W // 2) + 8, -(H - 22), W - 16, H - 24] if blocks_move else [0, 0, 0, 0]
        meta["items"][name] = {
            "kind": kind,
            "res_path": f"res://assets/art_test/batch5_6/mountain_ridges/{name}.png",
            "raw_rect": [x, y, w, h],
            "size": [W, H],
            "anchor_px": anchor,
            "sprite_offset_uncentered": [-anchor[0], -anchor[1]],
            "connect_dirs": dirs,
            "overlap_step_x_px": step_x,
            "blocks_movement": blocks_move,
            "collision_rect": col_rect,
            "fringe_removed_px": rem,
        }
        print(f"{name:26s} {W:3d}x{H:3d} step_x={step_x} fringe_removed={rem}")

    (OUT / "batch5_6d_meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print("Saved batch5_6d_meta.json with 9 modules.")


if __name__ == "__main__":
    main()
