"""Batch-5.6A 围栏素材加工（原生 RGBA，按实际 Alpha 连通域裁切，最近邻缩放，清理红/黄边缘杂色）。
原图：assets/raw/chatgpt_batch5_6a_fences.png（不覆盖）
输出：assets/art_test/batch5_6/fences/*.png + batch5_6a_meta.json
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets/raw/chatgpt_batch5_6a_fences.png"
OUT = ROOT / "assets/art_test/batch5_6/fences"
# 比例：长围栏（0号）相邻立柱中心距 156px 原图 -> 64px（2 瓦片）；立柱高度 ~80px -> ~33px，与 Batch-5.5C 围栏 30~36px 一致
SCALE = 0.41

# 组件按阅读顺序编号（opaque>=200 连通域），人工核对后的功能分类
NAMES = [
    ("fence_h_long_a", "ew_segment"), ("fence_h_long_b", "ew_segment"),
    ("fence_h_end_open_r", "end"), ("fence_h_end_open_l", "end"),
    ("post_a", "post"), ("post_stone_a", "post"), ("post_stone_b", "post"), ("post_stone_c", "post"),
    ("fence_h_short", "ew_segment"),
    ("fence_turn_stub_r_a", "end"), ("fence_turn_stub_r_b", "end"), ("fence_turn_stub_r_c", "end"),
    ("post_tall_a", "post"), ("post_tall_b", "post"), ("post_stone_d", "post"), ("post_stone_e", "post"),
    ("post_short_a", "post"), ("post_short_b", "post"),
    ("corner_l_a", "corner"), ("corner_l_b", "corner"), ("corner_l_c", "corner"),
    ("fence_u_short", "ew_segment"), ("fence_turn_stub_l", "end"),
    ("tee_down", "tee"), ("corner_l_d", "corner"),
    ("cross_a", "cross"), ("cross_b", "cross"),
    ("gate_thatched_fenced", "gate"), ("gate_crossbrace", "gate"), ("gate_open_frame", "gate"),
    ("gate_post_pair_l", "gate_part"), ("gate_post_pair_r", "gate_part"),
    ("fence_low_short", "ew_segment"), ("gate_plank_door", "gate"),
]


def clean_fringe(rgba: np.ndarray) -> tuple[np.ndarray, int]:
    a = rgba[:, :, 3]
    rgba[a < 128, 3] = 0
    rgba[a >= 128, 3] = 255
    removed = 0
    k = np.ones((3, 3), np.uint8)
    for _ in range(3):
        a = rgba[:, :, 3]
        tr = (a == 0).astype(np.uint8)
        edge = (cv2.dilate(tr, k) > 0) & (a > 0)
        r, g, b = [rgba[:, :, i].astype(int) for i in range(3)]
        mx = np.maximum(np.maximum(r, g), b)
        mn = np.minimum(np.minimum(r, g), b)
        red = (r - g > 75) & (r > 150)
        yellow = (r > 200) & (g > 170) & (b < 110) & (mx - mn > 110)
        pinkish = (r > 200) & (b > 120) & (g < r - 50)
        bad = edge & (red | yellow | pinkish)
        n = int(bad.sum())
        if n == 0:
            break
        rgba[bad, 3] = 0
        removed += n
    return rgba, removed


def post_columns(alpha: np.ndarray) -> list[int]:
    h = alpha.shape[0]
    col_h = (alpha > 0).sum(axis=0)
    tall = np.where(col_h >= 0.8 * col_h.max())[0]
    groups, cur = [], []
    for x in tall:
        if cur and x != cur[-1] + 1:
            groups.append(cur)
            cur = []
        cur.append(int(x))
    if cur:
        groups.append(cur)
    return [int(round((g[0] + g[-1]) / 2)) for g in groups if len(g) >= 3]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    raw = np.array(Image.open(RAW).convert("RGBA"))
    m = (raw[:, :, 3] >= 200).astype(np.uint8)
    _, _, st, _ = cv2.connectedComponentsWithStats(m, 8)
    boxes = [tuple(int(v) for v in s) for s in st[1:] if s[4] > 300]
    boxes.sort(key=lambda b: ((b[1] + b[3]) // 110, b[0]))
    assert len(boxes) == len(NAMES), len(boxes)

    meta = {"batch": "Batch-5.6A Fences", "raw": "res://assets/raw/chatgpt_batch5_6a_fences.png",
            "raw_alpha": "native RGBA, 256 alpha levels, 62.9% fully transparent, 15.8% semi-transparent halo",
            "scale": SCALE, "resample": "NEAREST", "items": {}}
    for (x, y, w, h, _), (name, kind) in zip(boxes, NAMES):
        p = 3
        x0, y0 = max(0, x - p), max(0, y - p)
        x1, y1 = min(raw.shape[1], x + w + p), min(raw.shape[0], y + h + p)
        crop = raw[y0:y1, x0:x1].copy()
        # 只保留本组件（避免相邻素材半透明光晕混入）
        lab_m = (crop[:, :, 3] >= 40).astype(np.uint8)
        n, lab, st2, _ = cv2.connectedComponentsWithStats(lab_m, 8)
        if n > 1:
            keep = 1 + int(np.argmax(st2[1:, 4]))
            crop[lab != keep, 3] = 0
        crop, removed = clean_fringe(crop)
        img = Image.fromarray(crop)
        tw, th = max(1, round(img.width * SCALE)), max(1, round(img.height * SCALE))
        img = img.resize((tw, th), Image.NEAREST)
        arr = np.array(img)
        arr[arr[:, :, 3] < 128, 3] = 0
        arr[arr[:, :, 3] >= 128, 3] = 255
        ys, xs = np.where(arr[:, :, 3] > 0)
        arr = arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        Image.fromarray(arr).save(OUT / f"{name}.png")
        H, W = arr.shape[:2]
        posts = post_columns(arr[:, :, 3])
        anchor = [W // 2, H - 2]
        conns = []
        if kind in ("ew_segment", "end", "corner", "tee", "cross", "gate"):
            if posts:
                if kind != "end" or name.endswith("_l") or "stub_l" in name:
                    conns.append({"dir": "W", "px": [posts[0], H - 2]})
                if len(posts) > 1 or kind != "end":
                    conns.append({"dir": "E", "px": [posts[-1], H - 2]})
        step = posts[-1] - posts[0] if len(posts) >= 2 else None
        meta["items"][name] = {
            "kind": kind,
            "res_path": f"res://assets/art_test/batch5_6/fences/{name}.png",
            "raw_rect": [x, y, w, h],
            "size": [W, H],
            "anchor_px": anchor,
            "sprite_offset_uncentered": [-anchor[0], -anchor[1]],
            "post_centers_x": posts,
            "connections": conns,
            "repeat_step_px": step,
            "collision_rect": [-(W // 2), -6, W, 7],
            "ysort_origin": [0, 0],
            "fringe_pixels_removed_raw": removed,
            "stitch_test": "pending",
        }
        print(f"{name:24s} {kind:10s} {W}x{H} posts={posts} step={step} fringe_removed={removed}")
    (OUT / "batch5_6a_meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
