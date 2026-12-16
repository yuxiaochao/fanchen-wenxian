"""
Batch-5.5B ~ 5.5E Curated Sprite & Tile Extractor
Extracts 34 cleanly isolated, non-merged fusion assets from assets/raw/chatgpt_batch5_5be_fusion.png
using exact verified per-item bounding boxes + mottled-grey exterior BFS removal + Rev2-E grass harmonization.
Also keeps the 68 spotless pure-#000000 Batch-5.5A cliff modules in assets/art_test/batch5_5/cliffs/.
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_55BE = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_batch5_5be_fusion.png")
OUT_BASE = os.path.join(PROJECT_ROOT, "assets", "art_test", "batch5_5")

REF_GRASS_HSV = np.array([0.221, 0.575, 0.475], dtype=np.float32)

ITEMS = [
    # Batch-5.5B: Flora
    {"cat": "flora", "id": "flora_young_tree",   "box": (4, 2, 126, 100),    "scale": 0.72, "tile32": False, "holes": False},
    {"cat": "flora", "id": "flora_shrub_pink",   "box": (306, 10, 388, 76),  "scale": 0.68, "tile32": False, "holes": False},
    {"cat": "flora", "id": "flora_shrub_white",  "box": (552, 8, 638, 78),   "scale": 0.68, "tile32": False, "holes": False},
    {"cat": "flora", "id": "flora_fern_large",   "box": (438, 74, 536, 154), "scale": 0.64, "tile32": False, "holes": False},
    {"cat": "flora", "id": "flora_stump",        "box": (652, 70, 754, 154), "scale": 0.68, "tile32": False, "holes": False},
    {"cat": "flora", "id": "flora_fallen_log",   "box": (754, 78, 864, 156), "scale": 0.68, "tile32": False, "holes": False},
    {"cat": "flora", "id": "flora_moss_rocks",   "box": (884, 76, 970, 148), "scale": 0.68, "tile32": False, "holes": False},

    # Batch-5.5C: Farmland (32x32 continuous soil/crops + modular fences + thatched gate)
    {"cat": "farmland", "id": "farm_soil_h",         "box": (6, 166, 68, 234),    "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "farmland", "id": "farm_soil_v",         "box": (138, 166, 208, 234), "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "farmland", "id": "farm_cabbage_tile",   "box": (212, 166, 288, 234), "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "farmland", "id": "farm_herb_tile",      "box": (294, 166, 368, 234), "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "farmland", "id": "farm_wheat_tile",     "box": (444, 166, 518, 234), "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "farmland", "id": "farm_flower_bed",     "box": (296, 244, 370, 314), "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "farmland", "id": "farm_fence_h_long",   "box": (686, 172, 838, 214), "scale": 0.66, "tile32": False, "holes": True},
    {"cat": "farmland", "id": "farm_fence_h_mid",    "box": (686, 218, 790, 262), "scale": 0.66, "tile32": False, "holes": True},
    {"cat": "farmland", "id": "farm_fence_v_seg",    "box": (920, 170, 970, 226), "scale": 0.66, "tile32": False, "holes": True},
    {"cat": "farmland", "id": "farm_fence_gate",     "box": (858, 264, 922, 320), "scale": 0.66, "tile32": False, "holes": True},
    {"cat": "farmland", "id": "farm_thatched_gate",  "box": (924, 226, 1022, 318),"scale": 0.72, "tile32": False, "holes": True},

    # Batch-5.5D: Natural Riverbanks, Multi-tier Waterfalls, Lotus, Reeds, Rocks
    {"cat": "water", "id": "water_bank_curve_l",    "box": (122, 330, 186, 404), "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_bank_curve_r",    "box": (186, 330, 250, 404), "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_bank_convex",     "box": (328, 330, 412, 404), "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_waterfall_tall",  "box": (560, 332, 638, 454), "scale": 0.68, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_waterfall_2tier", "box": (638, 332, 762, 470), "scale": 0.70, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_waterfall_river", "box": (766, 332, 848, 414), "scale": 0.68, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_lotus_bloom",     "box": (370, 408, 486, 468), "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_reeds_tall",      "box": (848, 328, 942, 398), "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "water", "id": "water_rocks_cluster",   "box": (486, 414, 558, 466), "scale": 0.62, "tile32": False, "holes": False},

    # Batch-5.5E: Courtyard Cobbles, Curved Path, Walls, Planters, Bench
    {"cat": "courtyard", "id": "court_cobble_1",       "box": (8, 492, 73, 556),     "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "courtyard", "id": "court_cobble_2",       "box": (74, 492, 138, 556),   "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "courtyard", "id": "court_cobble_3",       "box": (140, 492, 206, 556),  "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "courtyard", "id": "court_grass_dirt_1",   "box": (278, 492, 344, 556),  "scale": 0.52, "tile32": True,  "holes": False},
    {"cat": "courtyard", "id": "court_curve_corner",   "box": (734, 492, 836, 552),  "scale": 0.66, "tile32": False, "holes": False},
    {"cat": "courtyard", "id": "court_stone_wall",     "box": (838, 492, 942, 544),  "scale": 0.66, "tile32": False, "holes": False},
    {"cat": "courtyard", "id": "court_stone_steps",    "box": (620, 566, 706, 618),  "scale": 0.64, "tile32": False, "holes": False},
    {"cat": "courtyard", "id": "court_planter_pink",   "box": (832, 556, 936, 618),  "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "courtyard", "id": "court_planter_yellow", "box": (934, 556, 1022, 618), "scale": 0.62, "tile32": False, "holes": False},
    {"cat": "courtyard", "id": "court_wood_bench",     "box": (858, 620, 936, 676),  "scale": 0.62, "tile32": False, "holes": True},
    {"cat": "courtyard", "id": "court_water_basin",    "box": (764, 574, 832, 620),  "scale": 0.64, "tile32": False, "holes": False},
]


def rgb_to_hsv_np(rgb: np.ndarray) -> np.ndarray:
    f = rgb.astype(np.float32) / 255.0
    r, g, b = f[:, :, 0], f[:, :, 1], f[:, :, 2]
    mx = np.maximum(np.maximum(r, g), b); mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    h = np.zeros_like(mx)
    mr = (df > 1e-5) & (mx == r); mg = (df > 1e-5) & (mx == g); mb = (df > 1e-5) & (mx == b)
    h[mr] = ((g[mr] - b[mr]) / df[mr]) % 6.0
    h[mg] = ((b[mg] - r[mg]) / df[mg]) + 2.0
    h[mb] = ((r[mb] - g[mb]) / df[mb]) + 4.0
    h = h / 6.0
    s = np.where(mx > 1e-5, df / np.maximum(mx, 1e-5), 0.0)
    return np.stack([h, s, mx], axis=2)


def hsv_to_rgb_np(hsv: np.ndarray) -> np.ndarray:
    h, s, v = hsv[:, :, 0] * 6.0, hsv[:, :, 1], hsv[:, :, 2]
    i = np.floor(h).astype(np.int32) % 6; f = h - np.floor(h)
    p = v * (1.0 - s); q = v * (1.0 - f * s); t = v * (1.0 - (1.0 - f) * s)
    r = np.select([i==0, i==1, i==2, i==3, i==4, i==5], [v, q, p, p, t, v])
    g = np.select([i==0, i==1, i==2, i==3, i==4, i==5], [t, v, v, q, p, p])
    b = np.select([i==0, i==1, i==2, i==3, i==4, i==5], [p, p, t, v, v, q])
    return np.clip(np.stack([r, g, b], axis=2) * 255.0, 0, 255).astype(np.uint8)


def harmonize_grass_rgba(rgba: np.ndarray, strength: float = 0.72) -> np.ndarray:
    rgb = rgba[:, :, :3]; alpha = rgba[:, :, 3]
    hsv = rgb_to_hsv_np(rgb)
    h, s, v = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    gm = (alpha > 0) & (h >= 0.16) & (h <= 0.38) & (s >= 0.24) & (v >= 0.18)
    if gm.sum() < 16:
        return rgba
    src_h, src_s, src_v = float(np.median(h[gm])), float(np.median(s[gm])), float(np.median(v[gm]))
    w = np.clip((s - 0.18) / 0.16, 0.0, 1.0) * np.where((h >= 0.15) & (h <= 0.39), 1.0, 0.0) * strength
    out_hsv = hsv.copy()
    out_hsv[:, :, 0] = (h + (REF_GRASS_HSV[0] - src_h) * w) % 1.0
    out_hsv[:, :, 1] = np.clip(s * (1.0 + (np.clip(REF_GRASS_HSV[1] / max(src_s, 0.05), 0.62, 1.15) - 1.0) * w), 0.0, 1.0)
    out_hsv[:, :, 2] = np.clip(v * (1.0 + (np.clip(REF_GRASS_HSV[2] / max(src_v, 0.05), 0.75, 1.12) - 1.0) * w), 0.0, 1.0)
    out_rgb = hsv_to_rgb_np(out_hsv)
    out_rgb[alpha == 0] = 0
    return np.dstack([out_rgb, alpha])


def extract_mottled_item(crop: np.ndarray, clear_holes: bool, is_tile32: bool) -> np.ndarray:
    if is_tile32:
        # Trim 3px inside the rounded tile edge so tile fills 32x32 cleanly
        h, w, _ = crop.shape
        sub = crop[3 : h - 3, 3 : w - 3]
        return np.dstack([sub, np.full((sub.shape[0], sub.shape[1]), 255, dtype=np.uint8)])

    h, w, _ = crop.shape
    rgb16 = crop.astype(np.int16)
    mx = rgb16.max(axis=2); mn = rgb16.min(axis=2); chroma = mx - mn
    gray = rgb16.mean(axis=2)
    grad = np.maximum(np.abs(np.diff(gray, axis=1, prepend=gray[:, :1])), np.abs(np.diff(gray, axis=0, prepend=gray[:1, :])))

    is_bg_cand = (chroma <= 11) & (mn >= 72) & (mx <= 195) & (grad <= 24)
    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if is_bg_cand[0, x]: is_bg[0, x] = True; q.append((0, x))
        if is_bg_cand[h - 1, x]: is_bg[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not is_bg[y, 0]: is_bg[y, 0] = True; q.append((y, 0))
        if is_bg_cand[y, w - 1] and not is_bg[y, w - 1]: is_bg[y, w - 1] = True; q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not is_bg[ny, nx] and is_bg_cand[ny, nx]:
                is_bg[ny, nx] = True
                q.append((ny, nx))

    if clear_holes:
        hc = (~is_bg) & (chroma <= 9) & (mn >= 78) & (mx <= 188) & (grad <= 18)
        vis = np.zeros((h, w), dtype=bool)
        for y in range(h):
            for x in range(w):
                if hc[y, x] and not vis[y, x]:
                    hq = deque([(y, x)]); vis[y, x] = True; pts = []
                    while hq:
                        cy, cx = hq.popleft(); pts.append((cy, cx))
                        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and hc[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True; hq.append((ny, nx))
                    if len(pts) >= 10:
                        ys, xs = zip(*pts)
                        is_bg[ys, xs] = True

    fg = ~is_bg
    # 2-pass neutral-grey shadow fringe cleanup touching background
    for _ in range(2):
        bg_now = ~fg
        padded = np.pad(bg_now, 1, mode="constant", constant_values=True)
        touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
        fg[fg & touches & (chroma <= 15) & (mn >= 68) & (mx <= 195)] = False

    # Keep only the main connected component (drops stray corner specks from adjacent sprites)
    vis2 = np.zeros((h, w), dtype=bool)
    best_pts = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not vis2[y, x]:
                cq = deque([(y, x)]); vis2[y, x] = True; pts = []
                while cq:
                    cy, cx = cq.popleft(); pts.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis2[ny, nx]:
                            vis2[ny, nx] = True; cq.append((ny, nx))
                if len(pts) > len(best_pts):
                    best_pts = pts
    clean_fg = np.zeros((h, w), dtype=bool)
    if best_pts:
        ys, xs = zip(*best_pts)
        clean_fg[ys, xs] = True

    alpha = np.where(clean_fg, 255, 0).astype(np.uint8)
    rgba = np.dstack([crop, alpha])
    ys, xs = np.where(alpha > 0)
    if len(ys) == 0:
        return np.zeros((2, 2, 4), dtype=np.uint8)
    return rgba[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]


def downscale_crisp(rgba: np.ndarray, wh: tuple[int, int]) -> Image.Image:
    tw, th = wh
    rgb = rgba[:, :, :3].copy(); alpha = rgba[:, :, 3].copy()
    mask = alpha > 40
    for _ in range(3):
        inv = ~mask
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sm = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
            sr = np.roll(np.roll(rgb, dy, axis=0), dx, axis=1)
            fill = inv & sm; rgb[fill] = sr[fill]; mask = mask | fill
    rgb_im = Image.fromarray(rgb, mode="RGB").resize((tw, th), Image.Resampling.LANCZOS)
    a_im = Image.fromarray(alpha, mode="L").resize((tw, th), Image.Resampling.BILINEAR)
    a_hard = np.where(np.array(a_im) >= 132, 255, 0).astype(np.uint8)
    rgb_arr = np.array(rgb_im); rgb_arr[a_hard == 0] = 0
    return Image.fromarray(harmonize_grass_rgba(np.dstack([rgb_arr, a_hard])), mode="RGBA")


def main() -> None:
    arr = np.array(Image.open(RAW_55BE).convert("RGB"))
    # Clear old merged files in flora/farmland/water/courtyard
    for sub in ["flora", "farmland", "water", "courtyard"]:
        d = os.path.join(OUT_BASE, sub)
        os.makedirs(d, exist_ok=True)
        for f in os.listdir(d):
            if f.endswith(".png"):
                os.remove(os.path.join(d, f))

    meta = {"batch": "Batch-5.5B~E Curated Scene Fusion Assets", "raw": "res://assets/raw/chatgpt_batch5_5be_fusion.png", "items": {}}
    for it in ITEMS:
        x0, y0, x1, y1 = it["box"]
        rgba = extract_mottled_item(arr[y0:y1, x0:x1], clear_holes=it["holes"], is_tile32=it["tile32"])
        if it["tile32"]:
            im = downscale_crisp(rgba, (32, 32))
            cw, ch = 32, 32
            ax, ay = 16, 16
        else:
            tw = max(4, int(round(rgba.shape[1] * it["scale"])))
            th = max(4, int(round(rgba.shape[0] * it["scale"])))
            sc = downscale_crisp(rgba, (tw, th))
            cw = ((sc.width + 4 + 1) // 2) * 2
            ch = ((sc.height + 4 + 1) // 2) * 2
            im = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            im.paste(sc, ((cw - sc.width) // 2, ch - 2 - sc.height))
            ax, ay = cw // 2, ch - 6

        out_path = os.path.join(OUT_BASE, it["cat"], f"{it['id']}.png")
        im.save(out_path, "PNG")
        meta["items"][it["id"]] = {
            "category": it["cat"],
            "res_path": f"res://assets/art_test/batch5_5/{it['cat']}/{it['id']}.png",
            "target_size": [cw, ch],
            "is_tile32": it["tile32"],
            "anchor_px": [ax, ay],
            "sprite_offset_uncentered": [-ax, -ay],
        }
    with open(os.path.join(OUT_BASE, "batch5_5be_meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Extracted {len(ITEMS)} cleanly isolated Batch-5.5B~E assets!")


if __name__ == "__main__":
    main()
