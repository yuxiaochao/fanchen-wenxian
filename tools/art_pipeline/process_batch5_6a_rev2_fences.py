"""Batch-5.6A Rev2 围栏补充素材加工（单独归档，不覆盖 Rev1）。
原图：assets/raw/chatgpt_batch5_6a_rev2_fences.png (1024x682 原生 RGBA PNG)
输出：assets/art_test/batch5_6/fences_rev2/*.png + batch5_6a_rev2_meta.json

加工规则：
- 严格保留 Rev1 原始/输出文件不变。
- 实测原图 Alpha 通道（max=253，9.08% 半透明棕绿/偏红光晕），采用 alpha>=160 二值化 + 外缘杂色剥离。
- 精确 0.25x (1/4) 最近邻缩放（Image.NEAREST），使单柱尺寸 (12x32) 与 Rev1 (12x32) 完全一致。
- 轻度木材色相校准（仅对非草地木质像素 R*1.09, G*1.04, B*0.94），统一 Rev1 与 Rev2 木色。
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets/raw/chatgpt_batch5_6a_rev2_fences.png"
OUT = ROOT / "assets/art_test/batch5_6/fences_rev2"
SCALE = 0.25  # exact 1/4 integer downsample -> post width 49*0.25=12px, height 126*0.25=32px (matches Rev1!)

# 19 个连通域人工核对后的真实功能分类（不虚报方向）
NAMES = [
    ("fence_v_2post", "ns_segment"),
    ("fence_v_3post", "ns_segment"),
    ("corner_sw_a", "corner_sw"),
    ("corner_se_a", "corner_se"),
    ("corner_sw_b", "corner_sw"),
    ("corner_se_b", "corner_se"),
    ("gate_open_front_a", "gate_ns_facing"),
    ("gate_open_front_b", "gate_ns_facing"),
    ("junction_step_ne", "junction_step"),
    ("junction_step_se_a", "junction_step"),
    ("junction_step_se_b", "junction_step"),
    ("cross_4dir", "cross"),
    ("post_v_end_a", "v_end"),
    ("post_stone_v", "post"),
    ("post_v_end_b", "v_end"),
    ("end_h_right_a", "end"),
    ("end_h_right_b", "end"),
    ("rail_end_l", "end"),
    ("rail_end_r", "end"),
]


def clean_halo_and_calibrate(rgba: np.ndarray) -> tuple[np.ndarray, int]:
    # 1. 硬阈值去除半透明棕绿/偏红光晕（原图 max alpha = 253）
    a = rgba[:, :, 3]
    rgba[a < 160, 3] = 0
    rgba[a >= 160, 3] = 255

    # 2. 外缘 2 轮清理残留异常红/黄/暗绿边
    removed = 0
    k = np.ones((3, 3), np.uint8)
    for _ in range(2):
        a = rgba[:, :, 3]
        tr = (a == 0).astype(np.uint8)
        edge = (cv2.dilate(tr, k) > 0) & (a > 0)
        r, g, b = [rgba[:, :, i].astype(int) for i in range(3)]
        red_fringe = (r - g > 75) & (r > 155)
        dark_halo = (r < 55) & (g < 55) & (b < 55)
        green_halo = (g > r + 18) & (g > b + 20) & (g < 120)
        bad = edge & (red_fringe | dark_halo | green_halo)
        n = int(bad.sum())
        if n == 0:
            break
        rgba[bad, 3] = 0
        removed += n

    # 3. 轻度木材色相校准以统一至 Rev1 暖木色（跳过底部绿草/灰石像素）
    op = rgba[:, :, 3] > 0
    r = rgba[:, :, 0].astype(np.float32)
    g = rgba[:, :, 1].astype(np.float32)
    b = rgba[:, :, 2].astype(np.float32)
    is_wood = op & (r > g + 8.0) & (r > b + 22.0)
    r[is_wood] = np.clip(r[is_wood] * 1.09, 0, 255)
    g[is_wood] = np.clip(g[is_wood] * 1.04, 0, 255)
    b[is_wood] = np.clip(b[is_wood] * 0.94, 0, 255)
    rgba[:, :, 0] = r.astype(np.uint8)
    rgba[:, :, 1] = g.astype(np.uint8)
    rgba[:, :, 2] = b.astype(np.uint8)
    return rgba, removed


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    raw = np.array(Image.open(RAW).convert("RGBA"))
    m = (raw[:, :, 3] >= 200).astype(np.uint8)
    _, _, st, _ = cv2.connectedComponentsWithStats(m, 8)
    boxes = [tuple(int(v) for v in s) for s in st[1:] if s[4] > 400]
    boxes.sort(key=lambda b: ((b[1] + b[3] // 2) // 170, b[0]))
    assert len(boxes) == len(NAMES), f"Expected {len(NAMES)}, got {len(boxes)}"

    meta = {
        "batch": "Batch-5.6A Rev2 Fences",
        "raw": "res://assets/raw/chatgpt_batch5_6a_rev2_fences.png",
        "raw_alpha": "native RGBA (1024x682), max_alpha=253, 62.98% transparent, 9.08% semi-transparent halo cleaned",
        "scale": SCALE,
        "resample": "NEAREST",
        "tone_calibration": "wood pixels R*1.09 G*1.04 B*0.94 to match Rev1",
        "items": {},
    }

    for (x, y, w, h, _), (name, kind) in zip(boxes, NAMES):
        p = 2
        x0, y0 = max(0, x - p), max(0, y - p)
        x1, y1 = min(raw.shape[1], x + w + p), min(raw.shape[0], y + h + p)
        crop = raw[y0:y1, x0:x1].copy()
        # 仅保留最大主连通域，防止相邻光晕混入
        lab_m = (crop[:, :, 3] >= 120).astype(np.uint8)
        n, lab, st2, _ = cv2.connectedComponentsWithStats(lab_m, 8)
        if n > 1:
            keep = 1 + int(np.argmax(st2[1:, 4]))
            crop[lab != keep, 3] = 0
        crop, removed = clean_halo_and_calibrate(crop)
        tw, th = max(1, round(crop.shape[1] * SCALE)), max(1, round(crop.shape[0] * SCALE))
        img = Image.fromarray(crop).resize((tw, th), Image.NEAREST)
        arr = np.array(img)
        arr[arr[:, :, 3] < 128, 3] = 0
        arr[arr[:, :, 3] >= 128, 3] = 255
        ys, xs = np.where(arr[:, :, 3] > 0)
        arr = arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        Image.fromarray(arr).save(OUT / f"{name}.png")
        H, W = arr.shape[:2]

        # 锚点与步长
        anchor = [W // 2, H - 2]
        step_x = None
        step_y = None
        dirs = []
        col_rect = [-(W // 2), -6, W, 7]
        if name == "fence_v_2post":
            step_y = 19
            dirs = ["N", "S"]
            anchor = [6, H - 2]
            col_rect = [-5, -(H - 28), 11, H - 26]
        elif name == "fence_v_3post":
            step_y = 38
            dirs = ["N", "S"]
            anchor = [6, H - 2]
            col_rect = [-5, -(H - 28), 11, H - 26]
        elif kind == "corner_sw":
            dirs = ["N", "E"]
        elif kind == "corner_se":
            dirs = ["N", "W"]
        elif kind == "cross":
            dirs = ["N", "S", "E", "W"]
        elif kind == "gate_ns_facing":
            dirs = ["E", "W"]

        meta["items"][name] = {
            "kind": kind,
            "res_path": f"res://assets/art_test/batch5_6/fences_rev2/{name}.png",
            "raw_rect": [x, y, w, h],
            "size": [W, H],
            "anchor_px": anchor,
            "sprite_offset_uncentered": [-anchor[0], -anchor[1]],
            "connect_dirs": dirs,
            "repeat_step_x_px": step_x,
            "repeat_step_y_px": step_y,
            "collision_rect": col_rect,
            "ysort_origin": [0, 0],
            "fringe_pixels_removed_raw": removed,
            "stitch_test": "pending",
        }
        print(f"{name:22s} {kind:15s} {W:2d}x{H:2d} step_y={step_y} fringe={removed}")

    (OUT / "batch5_6a_rev2_meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print("Saved batch5_6a_rev2_meta.json with", len(meta["items"]), "items")


if __name__ == "__main__":
    main()
