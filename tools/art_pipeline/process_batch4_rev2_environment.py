"""
Stage B Round-4 Rev2 Art Verification Pipeline (Pure #000000 Jet-Black Sheet)
Replaces/upgrades Batch-4 environment assets with ZERO smoke halo & clean perforated cutouts:
  - Uses archived lossless PNG: assets/raw/chatgpt_environment_batch4_rev2_raw.png (1024x682)
  - Removes exterior pure-black (#000000) via boundary BFS (mx <= 18)
  - For perforated sprites (willow, ancient_tree, well, waterwheel_wheel, waterwheel_frame,
    fence_wood, stone_bridge, village_gate, herb_stall), ALSO clears enclosed pure-black
    holes (mx <= 13, area >= 5 px) so hanging willow fronds, wheel spokes, well opening,
    and fence gaps are 100% spotless transparent!
  - Preserves village_stele_v3, stone_table_v3, shrub_pink_v3 from Batch-4 metadata.
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_PNG = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_environment_batch4_rev2_raw.png")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "environment_batch4")
META_PATH = os.path.join(OUT_DIR, "batch4_meta.json")

PERFORATED_IDS = {
    "willow_tree", "ancient_tree", "peach_tree", "pine_tree", "bamboo_clump",
    "village_well", "waterwheel_wheel", "waterwheel_frame", "waterwheel_splash",
    "fence_wood", "stone_bridge", "village_gate", "herb_stall", "scarecrow",
}

ASSETS = [
    {"id": "ancient_tree",      "name": "千年祈福古树",     "box": (4, 2, 244, 188),    "scale": 0.78, "anchor_dy": 8,  "col": [-22, -20, 44, 22]},
    {"id": "peach_tree",        "name": "盛开粉霞桃树",     "box": (238, 6, 412, 186),  "scale": 0.72, "anchor_dy": 8,  "col": [-14, -16, 28, 18]},
    {"id": "pine_tree",         "name": "苍劲古松",         "box": (404, 6, 574, 187),  "scale": 0.72, "anchor_dy": 8,  "col": [-16, -16, 32, 18]},
    {"id": "willow_tree",       "name": "河畔垂柳",         "box": (574, 2, 738, 187),  "scale": 0.72, "anchor_dy": 8,  "col": [-14, -16, 28, 18]},
    {"id": "bamboo_clump",      "name": "翠竹林丛",         "box": (4, 186, 134, 328),  "scale": 0.72, "anchor_dy": 8,  "col": [-22, -18, 44, 20]},
    {"id": "stone_bridge",      "name": "青石拱桥",         "box": (6, 330, 256, 460),  "scale": 0.64, "anchor_dy": 10, "col": []},
    {"id": "waterwheel_wheel",  "name": "水车独立旋转轮体", "box": (500, 344, 596, 440),"scale": 0.76, "anchor_dy": 0,  "col": [], "center_pivot": True},
    {"id": "waterwheel_frame",  "name": "水车独立木支架",   "box": (596, 363, 685, 439),"scale": 0.76, "anchor_dy": 6,  "col": [-24, -18, 48, 20]},
    {"id": "waterwheel_splash", "name": "水车水槽与水花",   "box": (686, 350, 841, 447),"scale": 0.72, "anchor_dy": 8,  "col": []},
    {"id": "village_well",      "name": "村口古石井",       "box": (842, 331, 957, 451),"scale": 0.68, "anchor_dy": 6,  "col": [-18, -18, 36, 20]},
    {"id": "fence_wood",        "name": "木质农田围栏",     "box": (197, 480, 289, 529),"scale": 0.72, "anchor_dy": 4,  "col": [-28, -10, 56, 12]},
    {"id": "village_gate",      "name": "青瓦木院门",       "box": (296, 464, 415, 556),"scale": 0.72, "anchor_dy": 6,  "col": []},
    {"id": "stone_lantern",     "name": "青石灯笼",         "box": (424, 460, 494, 556),"scale": 0.66, "anchor_dy": 4,  "col": [-9, -10, 18, 12]},
    {"id": "herb_stall",        "name": "草顶药材摊",       "box": (563, 460, 651, 556),"scale": 0.70, "anchor_dy": 4,  "col": [-22, -14, 44, 16]},
    {"id": "ceramic_jars",      "name": "陶罐水缸组",       "box": (746, 483, 843, 541),"scale": 0.66, "anchor_dy": 4,  "col": [-18, -12, 36, 14]},
    {"id": "firewood",          "name": "村居柴堆",         "box": (849, 481, 936, 541),"scale": 0.66, "anchor_dy": 4,  "col": [-16, -12, 32, 14]},
    {"id": "cliff_large",       "name": "后山大型岩壁",     "box": (5, 542, 151, 680),  "scale": 0.80, "anchor_dy": 8,  "col": [-50, -48, 100, 48]},
    {"id": "cliff_mid",         "name": "后山中型岩壁",     "box": (153, 543, 231, 656),"scale": 0.80, "anchor_dy": 8,  "col": [-26, -38, 52, 38]},
    {"id": "mountain_stairs",   "name": "青石山道石阶",     "box": (310, 559, 465, 682),"scale": 0.76, "anchor_dy": 8,  "col": []},
    {"id": "cliff_rock_spire",  "name": "后山峻石岩峰",     "box": (464, 561, 549, 680),"scale": 0.80, "anchor_dy": 8,  "col": [-28, -32, 56, 32]},
    {"id": "stone_wall",        "name": "青石院墙",         "box": (546, 585, 636, 635),"scale": 0.76, "anchor_dy": 4,  "col": [-30, -14, 60, 14]},
    {"id": "farmland_wheat",    "name": "金色麦田",         "box": (640, 563, 720, 624),"scale": 0.80, "anchor_dy": 6,  "col": []},
    {"id": "farmland_cabbage",  "name": "青菜药圃",         "box": (642, 626, 767, 677),"scale": 0.80, "anchor_dy": 6,  "col": []},
    {"id": "scarecrow",         "name": "斗笠稻草人",       "box": (887, 562, 961, 637),"scale": 0.74, "anchor_dy": 4,  "col": [-8, -10, 16, 12]},
]


def extract_pure_black_rgba(crop_rgb: np.ndarray, perforated: bool) -> np.ndarray:
    h, w, _ = crop_rgb.shape
    mx = crop_rgb.max(axis=2)
    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()

    # 1. Exterior pure-black BFS
    for x in range(w):
        if mx[0, x] <= 18: is_bg[0, x] = True; q.append((0, x))
        if mx[h - 1, x] <= 18: is_bg[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if mx[y, 0] <= 18 and not is_bg[y, 0]: is_bg[y, 0] = True; q.append((y, 0))
        if mx[y, w - 1] <= 18 and not is_bg[y, w - 1]: is_bg[y, w - 1] = True; q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not is_bg[ny, nx] and mx[ny, nx] <= 18:
                is_bg[ny, nx] = True
                q.append((ny, nx))

    # 2. For perforated sprites, also clear enclosed pure-black holes (mx <= 13, area >= 5 px)
    if perforated:
        hole_cand = (~is_bg) & (mx <= 13)
        vis = np.zeros((h, w), dtype=bool)
        for y in range(h):
            for x in range(w):
                if hole_cand[y, x] and not vis[y, x]:
                    hq = deque([(y, x)])
                    vis[y, x] = True
                    pts = []
                    while hq:
                        cy, cx = hq.popleft()
                        pts.append((cy, cx))
                        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and hole_cand[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                hq.append((ny, nx))
                    if len(pts) >= 5:
                        ys, xs = zip(*pts)
                        is_bg[ys, xs] = True

    fg = ~is_bg
    # Keep significant connected components (drops tiny 1-2px neighbor edge leaks)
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
            if len(pts) >= max(35, int(main_sz * 0.03)):
                ys, xs = zip(*pts)
                clean_fg[ys, xs] = True

    # 1px dark JPEG fringe cleanup touching transparent pixels
    bg_final = ~clean_fg
    padded = np.pad(bg_final, 1, mode="constant", constant_values=True)
    touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    clean_fg[clean_fg & touches & (mx < 24)] = False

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
    a_hard = np.where(np.array(a_im) >= 130, 255, 0).astype(np.uint8)
    rgb_arr = np.array(rgb_im)
    rgb_arr[a_hard == 0] = 0
    return Image.fromarray(np.dstack([rgb_arr, a_hard]), mode="RGBA")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    raw_arr = np.array(Image.open(RAW_PNG).convert("RGB"))

    if os.path.exists(META_PATH):
        with open(META_PATH, "r", encoding="utf-8") as f:
            meta = json.load(f)
    else:
        meta = {"assets": {}}

    meta["batch_version"] = "Batch-4 Rev2 (Pure #000000 Perforated Cutouts + Separated Waterwheel + Cliffs)"
    meta["raw_source_rev2"] = "res://assets/raw/chatgpt_environment_batch4_rev2_raw.png"

    for item in ASSETS:
        x0, y0, x1, y1 = item["box"]
        rgba = extract_pure_black_rgba(raw_arr[y0:y1, x0:x1], perforated=(item["id"] in PERFORATED_IDS))
        scaled = downscale_crisp(rgba, item["scale"])

        cw = ((scaled.width + 4 + 1) // 2) * 2
        ch = ((scaled.height + 4 + 1) // 2) * 2
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        px = (cw - scaled.width) // 2
        py = (ch - scaled.height) // 2 if item.get("center_pivot") else (ch - 2 - scaled.height)
        canvas.paste(scaled, (px, py))

        fname = f"{item['id']}_v3.png"
        out_path = os.path.join(OUT_DIR, fname)
        canvas.save(out_path, "PNG")

        ax = cw // 2
        ay = ch // 2 if item.get("center_pivot") else (ch - 2 - item["anchor_dy"])
        meta["assets"][item["id"]] = {
            "name": item["name"],
            "res_path": f"res://assets/art_test/environment_batch4/{fname}",
            "raw_size": [int(rgba.shape[1]), int(rgba.shape[0])],
            "target_size": [cw, ch],
            "display_size_2x": [cw * 2, ch * 2],
            "anchor_px": [ax, ay],
            "sprite_offset_uncentered": [-ax, -ay],
            "collision_rect": item["col"],
            "source_revision": "Batch-4 Rev2",
        }
        print(f"[OK] {item['id']:18s} raw={rgba.shape[1]:3d}x{rgba.shape[0]:3d} -> {cw:3d}x{ch:3d} (2x={cw*2:3d}x{ch*2:3d})")

    with open(META_PATH, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Updated Batch-4 Rev2 metadata -> {META_PATH}")


if __name__ == "__main__":
    main()
