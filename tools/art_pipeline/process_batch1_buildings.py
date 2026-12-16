"""
Stage B Small-Scale Art Verification Pipeline (Batch 1: 3 Buildings)
Processes ChatGPT's original Qingshi Village sheet WITHOUT redrawing any pixels:
  1. Archives the untouched original sheet into assets/raw/chatgpt_qingshi_batch1_raw.jpg
  2. Isolates the 3 target buildings via connected-component masks:
       - house_village  (Row 2 Center: 普通民居)
       - house_elder    (Row 1 Center: 村长宅院)
       - ancient_shrine (Row 2 Right:  后山古祠)
  3. Removes ONLY the exterior pure-black background via boundary BFS flood-fill
     (protecting all internal dark outlines, eaves shadows, and shadowed doorways)
  4. Applies 1px dark-fringe matting cleanup and uniform scale calibration (0.68x)
     so all 3 buildings share 100% identical texel density
  5. Pads to clean even-pixel canvases with bottom-center ground anchor metadata
"""
import json
import os
import shutil
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_SOURCE = r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486\.user_uploaded\media_1797435874527_3ba9dba4.jpg"
RAW_ARCHIVE = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_qingshi_batch1_raw.jpg")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "qingshi_batch1")

UNIFORM_SCALE = 0.68  # Unified texel-density scale across all 3 buildings

# Exact connected-component seed regions verified on the 1024x682 raw sheet
TARGETS = [
    {
        "id": "house_village",
        "name": "普通民居",
        "filename": "house_village_v3.png",
        "crop_box": (363, 247, 661, 440),  # 2px margin around (365,249,659,438)
        "bottom_pad": 4,
        # Relative to bottom-center anchor (0, 0): foundation footprint blocking player feet
        "collision_rect": [-74, -58, 148, 52],
    },
    {
        "id": "house_elder",
        "name": "村长宅院",
        "filename": "house_elder_v3.png",
        "crop_box": (303, 3, 709, 235),  # 2px margin around (305,5,707,233)
        "bottom_pad": 4,
        "collision_rect": [-116, -68, 232, 62],
    },
    {
        "id": "ancient_shrine",
        "name": "后山古祠",
        "filename": "ancient_shrine_v3.png",
        "crop_box": (666, 230, 1010, 437),  # 2px margin around (668,232,1008,435)
        "bottom_pad": 4,
        "collision_rect": [-90, -64, 180, 58],
    },
]


def extract_clean_rgba(rgb_crop: np.ndarray, bg_thr: int = 18) -> np.ndarray:
    """
    Remove ONLY exterior black background using 4-neighbor BFS from image border.
    Internal dark shadows/outlines remain 100% opaque.
    """
    h, w, _ = rgb_crop.shape
    max_c = rgb_crop.max(axis=2)
    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()

    # Seed from all 4 border edges where pixel is near-black
    for x in range(w):
        if max_c[0, x] <= bg_thr:
            is_bg[0, x] = True
            q.append((0, x))
        if max_c[h - 1, x] <= bg_thr:
            is_bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if max_c[y, 0] <= bg_thr and not is_bg[y, 0]:
            is_bg[y, 0] = True
            q.append((y, 0))
        if max_c[y, w - 1] <= bg_thr and not is_bg[y, w - 1]:
            is_bg[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not is_bg[ny, nx]:
                if max_c[ny, nx] <= bg_thr:
                    is_bg[ny, nx] = True
                    q.append((ny, nx))

    # Keep only the largest foreground connected component (removes stray corner pixels from neighbor sprites)
    fg = ~is_bg
    vis = np.zeros((h, w), dtype=bool)
    best_comp = None
    best_cnt = 0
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
                if len(pts) > best_cnt:
                    best_cnt = len(pts)
                    best_comp = pts

    clean_fg = np.zeros((h, w), dtype=bool)
    if best_comp:
        ys, xs = zip(*best_comp)
        clean_fg[ys, xs] = True

    # 1px JPEG dark-halo cleanup: if a border pixel adjacent to background is very dark (<26), trim it
    bg_final = ~clean_fg
    padded_bg = np.pad(bg_final, 1, mode="constant", constant_values=True)
    touches_bg = (
        padded_bg[:-2, 1:-1]
        | padded_bg[2:, 1:-1]
        | padded_bg[1:-1, :-2]
        | padded_bg[1:-1, 2:]
    )
    halo = clean_fg & touches_bg & (max_c < 26)
    clean_fg[halo] = False

    alpha = np.where(clean_fg, 255, 0).astype(np.uint8)
    rgba = np.dstack([rgb_crop, alpha])

    # Tight crop to non-zero alpha
    ys, xs = np.where(alpha > 0)
    rgba = rgba[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
    return rgba


def downscale_pixel_crisp(rgba: np.ndarray, scale: float) -> Image.Image:
    """
    Downscale RGB with edge-preserving BOX/LANCZOS on un-premultiplied foreground,
    and hard-threshold alpha so there is zero muddy semi-transparent black fringe.
    """
    h, w, _ = rgba.shape
    tw = max(2, int(round(w * scale)))
    th = max(2, int(round(h * scale)))

    # Premultiply color extension: fill transparent pixels with nearest foreground color
    # to prevent black bleed during resampling
    rgb = rgba[:, :, :3].copy()
    alpha = rgba[:, :, 3]
    mask = alpha > 0
    # 2-pass dilation of RGB into transparent border pixels
    for _ in range(3):
        inv = ~mask
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            shifted_mask = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
            shifted_rgb = np.roll(np.roll(rgb, dy, axis=0), dx, axis=1)
            fill = inv & shifted_mask
            rgb[fill] = shifted_rgb[fill]
            mask = mask | fill

    rgb_im = Image.fromarray(rgb, mode="RGB").resize((tw, th), Image.Resampling.LANCZOS)
    a_im = Image.fromarray(alpha, mode="L").resize((tw, th), Image.Resampling.BILINEAR)

    a_arr = np.array(a_im)
    # Hard pixel alpha edge (crisp pixel-art silhouette, no murky fringe)
    a_hard = np.where(a_arr >= 135, 255, 0).astype(np.uint8)
    rgb_arr = np.array(rgb_im)
    rgb_arr[a_hard == 0] = 0

    return Image.fromarray(np.dstack([rgb_arr, a_hard]), mode="RGBA")


def main() -> None:
    os.makedirs(os.path.dirname(RAW_ARCHIVE), exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    # 1. Preserve original raw image verbatim
    if not os.path.exists(RAW_ARCHIVE):
        shutil.copy2(RAW_SOURCE, RAW_ARCHIVE)
        print(f"Archived raw sheet -> {RAW_ARCHIVE}")
    else:
        print(f"Raw sheet already archived -> {RAW_ARCHIVE}")

    raw_im = Image.open(RAW_ARCHIVE).convert("RGB")
    raw_arr = np.array(raw_im)
    meta = {
        "raw_source": "res://assets/raw/chatgpt_qingshi_batch1_raw.jpg",
        "raw_dimensions": [raw_im.width, raw_im.height],
        "uniform_scale": UNIFORM_SCALE,
        "buildings": {},
    }

    for item in TARGETS:
        x0, y0, x1, y1 = item["crop_box"]
        crop = raw_arr[y0:y1, x0:x1]
        rgba = extract_clean_rgba(crop)
        scaled = downscale_pixel_crisp(rgba, UNIFORM_SCALE)

        # Pad to even dimensions with 2px side/top safety padding and bottom_pad
        cw = ((scaled.width + 4 + 1) // 2) * 2
        ch = ((scaled.height + 2 + item["bottom_pad"] + 1) // 2) * 2
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        paste_x = (cw - scaled.width) // 2
        paste_y = ch - item["bottom_pad"] - scaled.height
        canvas.paste(scaled, (paste_x, paste_y))

        out_path = os.path.join(OUT_DIR, item["filename"])
        canvas.save(out_path, "PNG")

        # Bottom-center ground anchor (feet/foundation baseline)
        anchor_x = cw // 2
        anchor_y = ch - item["bottom_pad"] - 4
        # Sprite2D.offset when centered=false is (-anchor_x, -anchor_y)
        meta["buildings"][item["id"]] = {
            "name": item["name"],
            "res_path": f"res://assets/art_test/qingshi_batch1/{item['filename']}",
            "raw_crop_size": [int(rgba.shape[1]), int(rgba.shape[0])],
            "target_size": [cw, ch],
            "display_size_2x": [cw * 2, ch * 2],
            "anchor_px": [anchor_x, anchor_y],
            "sprite_offset_uncentered": [-anchor_x, -anchor_y],
            "collision_rect": item["collision_rect"],
        }
        print(
            f"[OK] {item['id']:15s} raw={rgba.shape[1]}x{rgba.shape[0]} -> "
            f"target={cw}x{ch} (2x={cw*2}x{ch*2}) anchor=({anchor_x},{anchor_y})"
        )

    meta_path = os.path.join(OUT_DIR, "batch1_meta.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"Saved metadata -> {meta_path}")


if __name__ == "__main__":
    main()
