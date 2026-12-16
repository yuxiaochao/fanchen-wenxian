"""
Stage B Round-4 Art Verification Pipeline (Batch 4: Qingshi Large Environment Assets)
Processes ChatGPT's Batch-4 environment sheet WITHOUT redrawing any pixels:
  1. Uses archived lossless PNG: assets/raw/chatgpt_environment_batch4_raw.png (1024x682)
  2. Extracts 21 key Qingshi Village environment assets (trees, bamboo, stone bridge,
     waterwheel, well, lanterns, gate, stele, fences, stall, jars, firewood, stone table,
     mountain stairs, farmland, scarecrow, cart, shrub)
  3. Removes the soft smoky charcoal-grey exterior glow halo via chroma/luminance-guided
     boundary BFS flood-fill (stops cleanly at crisp pixel outlines) + RGB border dilation
     + hard pixel alpha threshold
  4. Calibrates all assets with unified scale factors matching Batch-1 (0.68x) & Batch-2B (42px Lin Fan)
  5. Writes clean transparent PNGs + bottom-center anchor & collision metadata to:
       assets/art_test/environment_batch4/batch4_meta.json
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_PNG = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_environment_batch4_raw.png")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "environment_batch4")

# Unified scale matching Batch-1 buildings (0.68x) and 32x48 protagonist
BASE_SCALE = 0.72

ASSETS = [
    # Row 1: Monumental Trees
    {"id": "ancient_tree",    "name": "千年祈福古树", "box": (2, 0, 238, 184),    "scale": 0.78, "anchor_dy": 8,  "col": [-22, -20, 44, 22]},
    {"id": "peach_tree",      "name": "盛开粉霞桃树", "box": (240, 8, 412, 184),  "scale": 0.72, "anchor_dy": 8,  "col": [-14, -16, 28, 18]},
    {"id": "pine_tree",       "name": "苍劲古松",     "box": (412, 2, 582, 184),  "scale": 0.72, "anchor_dy": 8,  "col": [-16, -16, 32, 18]},
    {"id": "willow_tree",     "name": "河畔垂柳",     "box": (582, 2, 738, 184),  "scale": 0.72, "anchor_dy": 8,  "col": [-14, -16, 28, 18]},
    # Row 2: Bamboo & Shrubs
    {"id": "bamboo_clump",    "name": "翠竹林丛",     "box": (2, 184, 148, 330),  "scale": 0.72, "anchor_dy": 8,  "col": [-22, -18, 44, 20]},
    {"id": "shrub_pink",      "name": "粉花灌木",     "box": (330, 198, 418, 276),"scale": 0.65, "anchor_dy": 4,  "col": [-12, -10, 24, 12]},
    # Row 3: Bridges & Village Facilities
    {"id": "stone_bridge",    "name": "青石拱桥",     "box": (4, 348, 200, 454),  "scale": 0.74, "anchor_dy": 10, "col": []},
    {"id": "waterwheel",      "name": "河岸木水车",   "box": (312, 330, 434, 456),"scale": 0.72, "anchor_dy": 14, "col": [-28, -24, 56, 26]},
    {"id": "village_well",    "name": "村口古石井",   "box": (434, 346, 526, 442),"scale": 0.72, "anchor_dy": 6,  "col": [-18, -18, 36, 20]},
    {"id": "stone_lantern",   "name": "青石灯笼",     "box": (532, 348, 580, 440),"scale": 0.68, "anchor_dy": 4,  "col": [-9, -10, 18, 12]},
    {"id": "herb_stall",      "name": "草顶药材摊",   "box": (638, 358, 718, 440),"scale": 0.74, "anchor_dy": 4,  "col": [-22, -14, 44, 16]},
    {"id": "ceramic_jars",    "name": "陶罐水缸组",   "box": (794, 374, 880, 438),"scale": 0.66, "anchor_dy": 4,  "col": [-18, -12, 36, 14]},
    {"id": "firewood",        "name": "村居柴堆",     "box": (882, 376, 954, 434),"scale": 0.66, "anchor_dy": 4,  "col": [-16, -12, 32, 14]},
    # Row 4: Fences, Gate, Stele, Stone Table
    {"id": "fence_wood",      "name": "木质农田围栏", "box": (220, 468, 330, 526),"scale": 0.65, "anchor_dy": 4,  "col": [-30, -10, 60, 12]},
    {"id": "village_gate",    "name": "青瓦木院门",   "box": (418, 448, 514, 535),"scale": 0.74, "anchor_dy": 6,  "col": []},
    {"id": "village_stele",   "name": "青石村石碑",   "box": (734, 464, 774, 530),"scale": 0.76, "anchor_dy": 4,  "col": [-10, -10, 20, 12]},
    {"id": "stone_table",     "name": "村口石桌石凳", "box": (894, 468, 1012, 532),"scale": 0.68, "anchor_dy": 6, "col": [-28, -16, 56, 18]},
    # Row 5: Mountain Stairs & Farmland
    {"id": "mountain_stairs", "name": "青石山道石阶", "box": (346, 540, 512, 676),"scale": 0.70, "anchor_dy": 8,  "col": []},
    {"id": "farmland_wheat",  "name": "金色麦田",     "box": (616, 536, 708, 604),"scale": 0.76, "anchor_dy": 6,  "col": []},
    {"id": "farmland_cabbage","name": "青菜药圃",     "box": (616, 604, 744, 670),"scale": 0.76, "anchor_dy": 6,  "col": []},
    {"id": "scarecrow",       "name": "斗笠稻草人",   "box": (886, 530, 960, 616),"scale": 0.68, "anchor_dy": 4,  "col": [-8, -10, 16, 12]},
]


STONE_IDS = {"stone_bridge", "village_well", "stone_lantern", "village_stele", "stone_table", "mountain_stairs"}


def extract_from_smoky_bg(crop_rgb: np.ndarray, is_stone: bool = False) -> np.ndarray:
    """
    Remove exterior smoky-grey outer-glow halo using chroma + gradient-guided boundary BFS.
    Stops at crisp dark pixel outlines bordering colored/textured sprite interiors.
    """
    h, w, _ = crop_rgb.shape
    rgb16 = crop_rgb.astype(np.int16)
    mx = rgb16.max(axis=2)
    mn = rgb16.min(axis=2)
    chroma = mx - mn
    gray = rgb16.mean(axis=2)

    # Local gradient magnitude (smoke halo is smooth; crisp pixel outlines have high local gradient)
    gx = np.abs(np.diff(gray, axis=1, prepend=gray[:, :1]))
    gy = np.abs(np.diff(gray, axis=0, prepend=gray[:1, :]))
    grad = np.maximum(gx, gy)

    # Exterior smoke halo: low chroma + smooth gradient + below stone/foliage luminance cap
    max_val = 128 if is_stone else 168
    max_chr = 13 if is_stone else 18
    is_smoke = (chroma <= max_chr) & (mx <= max_val) & (grad <= 24)

    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if is_smoke[0, x]: is_bg[0, x] = True; q.append((0, x))
        if is_smoke[h - 1, x]: is_bg[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if is_smoke[y, 0] and not is_bg[y, 0]: is_bg[y, 0] = True; q.append((y, 0))
        if is_smoke[y, w - 1] and not is_bg[y, w - 1]: is_bg[y, w - 1] = True; q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not is_bg[ny, nx] and is_smoke[ny, nx]:
                is_bg[ny, nx] = True
                q.append((ny, nx))

    fg = ~is_bg
    # 2-pass erosion of remaining 1-2px neutral grey smoke fringe touching background
    for _ in range(2):
        bg_now = ~fg
        padded = np.pad(bg_now, 1, mode="constant", constant_values=True)
        touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
        fg[fg & touches & (chroma <= max_chr + 2) & (mx <= max_val)] = False

    # Keep main sprite components
    vis = np.zeros((h, w), dtype=bool)
    comps = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not vis[y, x]:
                cq = deque([(y, x)])
                vis[y, x] = True
                pts = []
                while cq:
                    cy, cx = cq.popleft()
                    pts.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            cq.append((ny, nx))
                comps.append(pts)

    comps.sort(key=len, reverse=True)
    clean_fg = np.zeros((h, w), dtype=bool)
    if comps:
        main_sz = len(comps[0])
        for pts in comps:
            if len(pts) >= max(45, int(main_sz * 0.04)):
                ys, xs = zip(*pts)
                clean_fg[ys, xs] = True

    alpha = np.where(clean_fg, 255, 0).astype(np.uint8)
    rgba = np.dstack([crop_rgb, alpha])
    ys, xs = np.where(alpha > 0)
    if len(ys) == 0:
        return np.zeros((2, 2, 4), dtype=np.uint8)
    return rgba[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]


def downscale_crisp(rgba: np.ndarray, scale: float) -> Image.Image:
    h, w, _ = rgba.shape
    tw = max(2, int(round(w * scale)))
    th = max(2, int(round(h * scale)))

    rgb = rgba[:, :, :3].copy()
    alpha = rgba[:, :, 3].copy()
    mask = alpha > 40
    for _ in range(3):
        inv = ~mask
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sm = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
            sr = np.roll(np.roll(rgb, dy, axis=0), dx, axis=1)
            fill = inv & sm
            rgb[fill] = sr[fill]
            mask = mask | fill

    rgb_im = Image.fromarray(rgb, mode="RGB").resize((tw, th), Image.Resampling.LANCZOS)
    a_im = Image.fromarray(alpha, mode="L").resize((tw, th), Image.Resampling.BILINEAR)
    a_hard = np.where(np.array(a_im) >= 132, 255, 0).astype(np.uint8)
    rgb_arr = np.array(rgb_im)
    rgb_arr[a_hard == 0] = 0
    return Image.fromarray(np.dstack([rgb_arr, a_hard]), mode="RGBA")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    raw_arr = np.array(Image.open(RAW_PNG).convert("RGB"))
    meta = {
        "batch_version": "Batch-4 (Qingshi Large Environment Assets)",
        "raw_source": "res://assets/raw/chatgpt_environment_batch4_raw.png",
        "assets": {},
    }

    for item in ASSETS:
        x0, y0, x1, y1 = item["box"]
        rgba = extract_from_smoky_bg(raw_arr[y0:y1, x0:x1], is_stone=(item["id"] in STONE_IDS))
        scaled = downscale_crisp(rgba, item["scale"])

        cw = ((scaled.width + 4 + 1) // 2) * 2
        ch = ((scaled.height + 4 + 1) // 2) * 2
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        px = (cw - scaled.width) // 2
        py = ch - 2 - scaled.height
        canvas.paste(scaled, (px, py))

        fname = f"{item['id']}_v3.png"
        out_path = os.path.join(OUT_DIR, fname)
        canvas.save(out_path, "PNG")

        ax = cw // 2
        ay = ch - 2 - item["anchor_dy"]
        meta["assets"][item["id"]] = {
            "name": item["name"],
            "res_path": f"res://assets/art_test/environment_batch4/{fname}",
            "raw_size": [int(rgba.shape[1]), int(rgba.shape[0])],
            "target_size": [cw, ch],
            "display_size_2x": [cw * 2, ch * 2],
            "anchor_px": [ax, ay],
            "sprite_offset_uncentered": [-ax, -ay],
            "collision_rect": item["col"],
        }
        print(f"[OK] {item['id']:16s} raw={rgba.shape[1]:3d}x{rgba.shape[0]:3d} -> {cw:3d}x{ch:3d} (2x={cw*2:3d}x{ch*2:3d})")

    meta_path = os.path.join(OUT_DIR, "batch4_meta.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Saved Batch-4 metadata -> {meta_path}")


if __name__ == "__main__":
    main()
