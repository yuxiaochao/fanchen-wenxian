"""
Stage B Round-5 Art Verification Pipeline (Batch 5: 5 Core Qingshi Village Buildings)
Processes ChatGPT's pure-#000000 Batch-5 sheet WITHOUT redrawing any pixels:
  1. Uses archived lossless PNG: assets/raw/chatgpt_buildings_batch5_raw.png (1024x682)
  2. Isolates all 5 buildings via exact verified bounding boxes:
       - general_store  (杂货铺)
       - medical_hall   (医馆)
       - player_house   (林凡住所)
       - blacksmith     (铁匠铺)
       - watermill      (水磨坊)
  3. Removes exterior pure-black (#000000) via boundary BFS + outer rack/railing gap
     hole cleanup (preserving dark interior rooms & doorways)
  4. Calibrates all 5 buildings at uniform 0.56x scale to match Batch-1 buildings
     (house_village 204x134, house_elder 278x162) and 42px Lin Fan door proportions
  5. Extracts watermill_water_chute_v3.png as an independent water overlay layer
  6. Exports exact anchors, entrance offsets, foundation collisions, and lantern/forge
     light_points to assets/art_test/buildings_batch5/batch5_meta.json
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_PNG = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_buildings_batch5_raw.png")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "buildings_batch5")

UNIFORM_SCALE = 0.56  # Matches Batch-1 texel density & 42px protagonist door proportion

BUILDINGS = [
    {
        "id": "general_store",
        "name": "杂货铺",
        "box": (6, 27, 338, 322),
        "anchor_dy": 6,
        "collision_rect": [-82, -74, 164, 68],
        "entrance_offset": [10, 6],
        "light_points": [
            {"type": "lantern", "offset": [-50, -64], "color": "#FFB44C", "radius": 44},
            {"type": "lantern", "offset": [80, -68],  "color": "#FFB44C", "radius": 44},
        ],
    },
    {
        "id": "medical_hall",
        "name": "医馆",
        "box": (346, 41, 677, 321),
        "anchor_dy": 6,
        "collision_rect": [-84, -72, 168, 66],
        "entrance_offset": [0, 6],
        "light_points": [
            {"type": "lantern", "offset": [-42, -68], "color": "#FFB44C", "radius": 44},
            {"type": "lantern", "offset": [40, -68],  "color": "#FFB44C", "radius": 44},
        ],
    },
    {
        "id": "player_house",
        "name": "林凡住所",
        "box": (682, 64, 1019, 315),
        "anchor_dy": 6,
        "collision_rect": [-84, -64, 168, 58],
        "entrance_offset": [14, 6],
        "light_points": [
            {"type": "lantern", "offset": [-6, -54],  "color": "#FFB44C", "radius": 42},
            {"type": "window",  "offset": [-48, -38], "color": "#FFCC66", "radius": 34},
        ],
    },
    {
        "id": "blacksmith",
        "name": "铁匠铺",
        "box": (38, 369, 492, 646),
        "anchor_dy": 6,
        "collision_rect": [-114, -68, 228, 62],
        "entrance_offset": [-22, 6],
        "light_points": [
            {"type": "lantern", "offset": [-54, -68], "color": "#FFB44C", "radius": 44},
            {"type": "forge",   "offset": [62, -46],  "color": "#FF7A28", "radius": 62},
        ],
    },
    {
        "id": "watermill",
        "name": "水磨坊",
        "box": (536, 338, 962, 654),
        "anchor_dy": 10,
        "collision_rect": [-106, -72, 212, 66],
        "entrance_offset": [-26, 8],
        "wheel_mount_offset": [108, -28],
        "light_points": [
            {"type": "lantern", "offset": [-22, -74], "color": "#FFB44C", "radius": 44},
            {"type": "window",  "offset": [-72, -52], "color": "#FFCC66", "radius": 32},
            {"type": "window",  "offset": [16, -96],  "color": "#FFCC66", "radius": 36},
        ],
    },
]


def extract_building_rgba(crop_rgb: np.ndarray) -> np.ndarray:
    h, w, _ = crop_rgb.shape
    mx = crop_rgb.max(axis=2)
    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()

    # Exterior pure-black BFS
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

    # Clear enclosed pure-black holes ONLY in outer side racks/railings (x < 18% or x > 82%)
    # so dark interior doorways and furnace shadows stay 100% solid!
    hole_cand = (~is_bg) & (mx <= 10)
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
                if len(pts) >= 10:
                    xs_p = [p[1] for p in pts]
                    cx_mean = sum(xs_p) / len(xs_p)
                    if cx_mean < w * 0.18 or cx_mean > w * 0.82:
                        ys, xs = zip(*pts)
                        is_bg[ys, xs] = True

    fg = ~is_bg
    # Keep largest connected component (the building itself)
    vis2 = np.zeros((h, w), dtype=bool)
    best_pts = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not vis2[y, x]:
                cq = deque([(y, x)])
                vis2[y, x] = True
                pts = []
                while cq:
                    cy, cx = cq.popleft()
                    pts.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis2[ny, nx]:
                            vis2[ny, nx] = True
                            cq.append((ny, nx))
                if len(pts) > len(best_pts):
                    best_pts = pts

    clean_fg = np.zeros((h, w), dtype=bool)
    if best_pts:
        ys, xs = zip(*best_pts)
        clean_fg[ys, xs] = True

    # 1px JPEG dark-fringe cleanup touching exterior
    bg_final = ~clean_fg
    padded = np.pad(bg_final, 1, mode="constant", constant_values=True)
    touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    clean_fg[clean_fg & touches & (mx < 24)] = False

    alpha = np.where(clean_fg, 255, 0).astype(np.uint8)
    rgba = np.dstack([crop_rgb, alpha])
    ys, xs = np.where(alpha > 0)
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
        "batch_version": "Batch-5 (5 Core Qingshi Village Buildings)",
        "raw_source": "res://assets/raw/chatgpt_buildings_batch5_raw.png",
        "uniform_scale": UNIFORM_SCALE,
        "buildings": {},
    }

    for item in BUILDINGS:
        x0, y0, x1, y1 = item["box"]
        rgba = extract_building_rgba(raw_arr[y0:y1, x0:x1])
        scaled = downscale_crisp(rgba, UNIFORM_SCALE)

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
        entry = {
            "name": item["name"],
            "res_path": f"res://assets/art_test/buildings_batch5/{fname}",
            "raw_crop_size": [int(rgba.shape[1]), int(rgba.shape[0])],
            "target_size": [cw, ch],
            "display_size_2x": [cw * 2, ch * 2],
            "anchor_px": [ax, ay],
            "sprite_offset_uncentered": [-ax, -ay],
            "collision_rect": item["collision_rect"],
            "entrance_offset": item["entrance_offset"],
            "light_points": item["light_points"],
        }
        if "wheel_mount_offset" in item:
            entry["wheel_mount_offset"] = item["wheel_mount_offset"]

        # Extract independent water chute layer for watermill
        if item["id"] == "watermill":
            c_arr = np.array(canvas)
            chute = np.zeros_like(c_arr)
            # Right-lower water chute zone (x > 76%, y > 58%): cyan-blue water & bright foam
            yy, xx = np.mgrid[0:ch, 0:cw]
            r16 = c_arr[:, :, 0].astype(np.int16)
            g16 = c_arr[:, :, 1].astype(np.int16)
            b16 = c_arr[:, :, 2].astype(np.int16)
            is_water_chute = (
                (xx >= int(cw * 0.78))
                & (yy >= int(ch * 0.56))
                & (c_arr[:, :, 3] > 0)
                & (((b16 - r16) >= 14) | ((b16 > 180) & (g16 > 180) & (r16 > 150)))
            )
            chute[is_water_chute] = c_arr[is_water_chute]
            chute_path = os.path.join(OUT_DIR, "watermill_water_chute_v3.png")
            Image.fromarray(chute, mode="RGBA").save(chute_path, "PNG")
            entry["water_chute_layer"] = "res://assets/art_test/buildings_batch5/watermill_water_chute_v3.png"
            print(f"[OK] watermill_water_chute_v3.png extracted ({int(is_water_chute.sum())} water px)")

        meta["buildings"][item["id"]] = entry
        print(
            f"[OK] {item['id']:14s} raw={rgba.shape[1]:3d}x{rgba.shape[0]:3d} -> "
            f"{cw:3d}x{ch:3d} (2x={cw*2:3d}x{ch*2:3d}) anchor=({ax},{ay})"
        )

    meta_path = os.path.join(OUT_DIR, "batch5_meta.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Saved Batch-5 metadata -> {meta_path}")


if __name__ == "__main__":
    main()
