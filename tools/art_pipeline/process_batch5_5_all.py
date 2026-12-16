"""
Batch-5.5A ~ 5.5E Comprehensive Scene-Fusion Asset Processing Pipeline
Processes both uploaded sheets WITHOUT redrawing any pixels:
  - Batch-5.5A (pure #000000 cliffs):   assets/raw/chatgpt_batch5_5a_cliffs_black.png
  - Batch-5.5B~E (mottled grey fusion): assets/raw/chatgpt_batch5_5be_fusion.png
Extracts cleanly by actual sprite boundaries (no blind equal-grid slicing):
  - assets/art_test/batch5_5/cliffs/     (Batch-5.5A: pure-#000000 cliffs, plateaus, stairs)
  - assets/art_test/batch5_5/flora/      (Batch-5.5B: young tree, shrubs, stump, fallen log, ferns, rocks)
  - assets/art_test/batch5_5/farmland/   (Batch-5.5C: 32x32 tilled soil, crops, modular fences, thatched gate)
  - assets/art_test/batch5_5/water/      (Batch-5.5D: curved riverbanks, 4 waterfalls, lotus, reeds, river rocks)
  - assets/art_test/batch5_5/courtyard/  (Batch-5.5E: 32x32 courtyard cobbles, curved corner, stone walls, planters, bench)
Harmonizes green grass tones to Rev2-E muted sage-olive HSV (0.221, 0.575, 0.475).
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
SRC_55A = r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486\.user_uploaded\media_1797441047260_306720c1.jpg"
SRC_55BE = r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486\.user_uploaded\media_1797441047284_c6408cdf.jpg"

RAW_55A = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_batch5_5a_cliffs_black.png")
RAW_55BE = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_batch5_5be_fusion.png")
OUT_BASE = os.path.join(PROJECT_ROOT, "assets", "art_test", "batch5_5")

REF_GRASS_HSV = np.array([0.221, 0.575, 0.475], dtype=np.float32)


def rgb_to_hsv_np(rgb: np.ndarray) -> np.ndarray:
    f = rgb.astype(np.float32) / 255.0
    r, g, b = f[:, :, 0], f[:, :, 1], f[:, :, 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    h = np.zeros_like(mx)
    mr = (df > 1e-5) & (mx == r)
    mg = (df > 1e-5) & (mx == g)
    mb = (df > 1e-5) & (mx == b)
    h[mr] = ((g[mr] - b[mr]) / df[mr]) % 6.0
    h[mg] = ((b[mg] - r[mg]) / df[mg]) + 2.0
    h[mb] = ((r[mb] - g[mb]) / df[mb]) + 4.0
    h = h / 6.0
    s = np.where(mx > 1e-5, df / np.maximum(mx, 1e-5), 0.0)
    return np.stack([h, s, mx], axis=2)


def hsv_to_rgb_np(hsv: np.ndarray) -> np.ndarray:
    h, s, v = hsv[:, :, 0] * 6.0, hsv[:, :, 1], hsv[:, :, 2]
    i = np.floor(h).astype(np.int32) % 6
    f = h - np.floor(h)
    p = v * (1.0 - s); q = v * (1.0 - f * s); t = v * (1.0 - (1.0 - f) * s)
    r = np.select([i==0, i==1, i==2, i==3, i==4, i==5], [v, q, p, p, t, v])
    g = np.select([i==0, i==1, i==2, i==3, i==4, i==5], [t, v, v, q, p, p])
    b = np.select([i==0, i==1, i==2, i==3, i==4, i==5], [p, p, t, v, v, q])
    return np.clip(np.stack([r, g, b], axis=2) * 255.0, 0, 255).astype(np.uint8)


def harmonize_grass_rgba(rgba: np.ndarray, strength: float = 0.72) -> np.ndarray:
    rgb = rgba[:, :, :3]
    alpha = rgba[:, :, 3]
    hsv = rgb_to_hsv_np(rgb)
    h, s, v = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    gm = (alpha > 0) & (h >= 0.16) & (h <= 0.38) & (s >= 0.24) & (v >= 0.18)
    if gm.sum() < 16:
        return rgba
    src_h = float(np.median(h[gm]))
    src_s = float(np.median(s[gm]))
    src_v = float(np.median(v[gm]))
    w = np.clip((s - 0.18) / 0.16, 0.0, 1.0) * np.where((h >= 0.15) & (h <= 0.39), 1.0, 0.0) * strength
    out_hsv = hsv.copy()
    out_hsv[:, :, 0] = (h + (REF_GRASS_HSV[0] - src_h) * w) % 1.0
    out_hsv[:, :, 1] = np.clip(s * (1.0 + (np.clip(REF_GRASS_HSV[1] / max(src_s, 0.05), 0.62, 1.15) - 1.0) * w), 0.0, 1.0)
    out_hsv[:, :, 2] = np.clip(v * (1.0 + (np.clip(REF_GRASS_HSV[2] / max(src_v, 0.05), 0.75, 1.12) - 1.0) * w), 0.0, 1.0)
    out_rgb = hsv_to_rgb_np(out_hsv)
    out_rgb[alpha == 0] = 0
    return np.dstack([out_rgb, alpha])


def downscale_crisp(rgba: np.ndarray, target_wh: tuple[int, int], harmonize: bool = True) -> Image.Image:
    tw, th = target_wh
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
    out = np.dstack([rgb_arr, a_hard])
    if harmonize:
        out = harmonize_grass_rgba(out)
    return Image.fromarray(out, mode="RGBA")


def extract_pure_black_components(arr: np.ndarray, min_area: int = 700) -> list[tuple[int, int, int, int, np.ndarray]]:
    h, w, _ = arr.shape
    mx = arr.max(axis=2)
    fg = mx > 18
    # 1px dark fringe cleanup touching pure black
    bg = ~fg
    padded = np.pad(bg, 1, mode="constant", constant_values=True)
    touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    fg[fg & touches & (mx < 24)] = False

    vis = np.zeros((h, w), dtype=bool)
    comps = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not vis[y, x]:
                q = deque([(y, x)])
                vis[y, x] = True
                pts = []
                x0 = x1 = x; y0 = y1 = y
                while q:
                    cy, cx = q.popleft()
                    pts.append((cy, cx))
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                if len(pts) >= min_area:
                    ch, cw = y1 - y0 + 1, x1 - x0 + 1
                    sa = np.zeros((ch, cw), dtype=np.uint8)
                    for py, px in pts:
                        sa[py - y0, px - x0] = 255
                    sr = arr[y0 : y1 + 1, x0 : x1 + 1].copy()
                    sr[sa == 0] = 0
                    comps.append((x0, y0, x1 + 1, y1 + 1, np.dstack([sr, sa])))
    return comps


def extract_mottled_grey_components(arr: np.ndarray, y_band: tuple[int, int], min_area: int = 500, clear_holes: bool = False) -> list[tuple[int, int, int, int, np.ndarray]]:
    """
    Remove exterior mottled neutral mid-grey backdrop ([100..185], chroma <= 10)
    via boundary BFS, stopping at crisp dark pixel outlines or colored interiors.
    """
    yb0, yb1 = y_band
    sub = arr[yb0:yb1, :]
    h, w, _ = sub.shape
    rgb16 = sub.astype(np.int16)
    mx = rgb16.max(axis=2)
    mn = rgb16.min(axis=2)
    chroma = mx - mn
    gray = rgb16.mean(axis=2)
    gx = np.abs(np.diff(gray, axis=1, prepend=gray[:, :1]))
    gy = np.abs(np.diff(gray, axis=0, prepend=gray[:1, :]))
    grad = np.maximum(gx, gy)

    # Mottled grey backdrop in Batch-5.5B~E spans [70..195] with very low chroma (<= 11)
    # Use global neutral-grey backdrop check + border/gap BFS so dark shadow clouds between sprites separate cleanly!
    is_bg_cand = (chroma <= 11) & (mn >= 68) & (mx <= 198) & (grad <= 24)
    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if is_bg_cand[0, x]: is_bg[0, x] = True; q.append((0, x))
        if is_bg_cand[h - 1, x]: is_bg[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not is_bg[y, 0]: is_bg[y, 0] = True; q.append((y, 0))
        if is_bg_cand[y, w - 1] and not is_bg[y, w - 1]: is_bg[y, w - 1] = True; q.append((y, w - 1))
    # Also seed from any pure-gap horizontal/vertical grid intersections (step 12px) that are smooth neutral grey
    for y in range(4, h - 4, 8):
        for x in range(4, w - 4, 8):
            if not is_bg[y, x] and chroma[y, x] <= 7 and 75 <= mn[y, x] <= 185 and grad[y, x] <= 10:
                # Verify 3x3 neighborhood is also neutral grey (never inside a stone tile with dark cracks)
                if chroma[y-1:y+2, x-1:x+2].max() <= 9 and grad[y-1:y+2, x-1:x+2].max() <= 14:
                    is_bg[y, x] = True
                    q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not is_bg[ny, nx] and is_bg_cand[ny, nx]:
                is_bg[ny, nx] = True
                q.append((ny, nx))

    if clear_holes:
        hc = (~is_bg) & (chroma <= 9) & (mn >= 72) & (mx <= 188) & (grad <= 18)
        vis_h = np.zeros((h, w), dtype=bool)
        for y in range(h):
            for x in range(w):
                if hc[y, x] and not vis_h[y, x]:
                    hq = deque([(y, x)])
                    vis_h[y, x] = True
                    pts = []
                    while hq:
                        cy, cx = hq.popleft()
                        pts.append((cy, cx))
                        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and hc[ny, nx] and not vis_h[ny, nx]:
                                vis_h[ny, nx] = True
                                hq.append((ny, nx))
                    if len(pts) >= 12:
                        ys, xs = zip(*pts)
                        is_bg[ys, xs] = True

    fg = ~is_bg
    # 1px neutral-grey fringe cleanup touching background
    padded = np.pad(is_bg, 1, mode="constant", constant_values=True)
    touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    fg[fg & touches & (chroma <= 12) & (mn >= 95) & (mx <= 185)] = False

    vis = np.zeros((h, w), dtype=bool)
    comps = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not vis[y, x]:
                cq = deque([(y, x)])
                vis[y, x] = True
                pts = []
                x0 = x1 = x; y0 = y1 = y
                while cq:
                    cy, cx = cq.popleft()
                    pts.append((cy, cx))
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            cq.append((ny, nx))
                if len(pts) >= min_area:
                    ch, cw = y1 - y0 + 1, x1 - x0 + 1
                    sa = np.zeros((ch, cw), dtype=np.uint8)
                    for py, px in pts:
                        sa[py - y0, px - x0] = 255
                    sr = sub[y0 : y1 + 1, x0 : x1 + 1].copy()
                    sr[sa == 0] = 0
                    comps.append((x0, yb0 + y0, x1 + 1, yb0 + y1 + 1, np.dstack([sr, sa])))
    return comps


def save_category(comps: list, out_sub: str, prefix: str, scale: float, tile_snap_32: bool = False) -> dict:
    out_dir = os.path.join(OUT_BASE, out_sub)
    os.makedirs(out_dir, exist_ok=True)
    # Remove stale files from prior runs
    for f in os.listdir(out_dir):
        if f.endswith(".png") or f.endswith(".json"):
            os.remove(os.path.join(out_dir, f))

    comps.sort(key=lambda t: (t[1] // 68, t[0]))
    entries = {}
    for idx, (x0, y0, x1, y1, rgba) in enumerate(comps):
        rh, rw = rgba.shape[0], rgba.shape[1]
        if tile_snap_32 and abs(rw - rh) <= 14 and 46 <= rw <= 82:
            # Square ground tile -> exact 32x32 tile
            im = downscale_crisp(rgba, (32, 32), harmonize=True)
            cw, ch = 32, 32
            ax, ay = 16, 16
        else:
            tw = max(4, int(round(rw * scale)))
            th = max(4, int(round(rh * scale)))
            scaled = downscale_crisp(rgba, (tw, th), harmonize=True)
            cw = ((scaled.width + 4 + 1) // 2) * 2
            ch = ((scaled.height + 4 + 1) // 2) * 2
            im = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            im.paste(scaled, ((cw - scaled.width) // 2, ch - 2 - scaled.height))
            ax, ay = cw // 2, ch - 6

        mid = f"{prefix}_{idx + 1:02d}"
        fname = f"{mid}.png"
        im.save(os.path.join(out_dir, fname), "PNG")
        entries[mid] = {
            "res_path": f"res://assets/art_test/batch5_5/{out_sub}/{fname}",
            "raw_box": [x0, y0, x1, y1],
            "raw_size": [rw, rh],
            "target_size": [cw, ch],
            "anchor_px": [ax, ay],
            "sprite_offset_uncentered": [-ax, -ay],
        }
    return entries


def main() -> None:
    os.makedirs(os.path.dirname(RAW_55A), exist_ok=True)
    os.makedirs(OUT_BASE, exist_ok=True)

    im_a = Image.open(SRC_55A).convert("RGB")
    im_a.save(RAW_55A, "PNG", compress_level=6)
    arr_a = np.array(im_a)
    print(f"Archived Batch-5.5A (pure black) -> {RAW_55A} ({im_a.width}x{im_a.height})")

    im_be = Image.open(SRC_55BE).convert("RGB")
    im_be.save(RAW_55BE, "PNG", compress_level=6)
    arr_be = np.array(im_be)
    print(f"Archived Batch-5.5B~E (fusion)   -> {RAW_55BE} ({im_be.width}x{im_be.height})")

    # 1. Batch-5.5A: Pure-#000000 Cliffs, Plateaus, Stairs
    c_cliffs = extract_pure_black_components(arr_a, min_area=650)
    m_cliffs = save_category(c_cliffs, "cliffs", "cliff", scale=0.78, tile_snap_32=False)
    print(f"[OK] Batch-5.5A cliffs:    {len(m_cliffs)} sprites")

    # 2. Batch-5.5B: Top flora, young tree, shrubs, stump, fallen log, mossy rocks (y: 0..162)
    c_flora = extract_mottled_grey_components(arr_be, (0, 162), min_area=380, clear_holes=False)
    m_flora = save_category(c_flora, "flora", "flora", scale=0.72, tile_snap_32=False)
    print(f"[OK] Batch-5.5B flora:     {len(m_flora)} sprites")

    # 3. Batch-5.5C: Farmland tilled soil, crops, modular wood fences & thatched gate (y: 162..326)
    c_farm = extract_mottled_grey_components(arr_be, (162, 326), min_area=450, clear_holes=True)
    m_farm = save_category(c_farm, "farmland", "farm", scale=0.58, tile_snap_32=True)
    print(f"[OK] Batch-5.5C farmland:  {len(m_farm)} sprites")

    # 4. Batch-5.5D: Curved riverbanks, multi-tier waterfalls, lotus, reeds, river rocks (y: 326..484)
    c_water = extract_mottled_grey_components(arr_be, (326, 484), min_area=420, clear_holes=False)
    m_water = save_category(c_water, "water", "water", scale=0.62, tile_snap_32=False)
    print(f"[OK] Batch-5.5D water:     {len(m_water)} sprites")

    # 5. Batch-5.5E: Courtyard cobbles, grass-dirt transitions, curved stone corner, walls, planters, bench (y: 484..682)
    c_court = extract_mottled_grey_components(arr_be, (484, 682), min_area=420, clear_holes=False)
    m_court = save_category(c_court, "courtyard", "court", scale=0.56, tile_snap_32=True)
    print(f"[OK] Batch-5.5E courtyard: {len(m_court)} sprites")

    master = {
        "batch": "Batch-5.5A~E Scene Fusion Supplement",
        "raw_files": {
            "batch5_5a_cliffs": "res://assets/raw/chatgpt_batch5_5a_cliffs_black.png",
            "batch5_5be_fusion": "res://assets/raw/chatgpt_batch5_5be_fusion.png",
        },
        "counts": {
            "cliffs": len(m_cliffs),
            "flora": len(m_flora),
            "farmland": len(m_farm),
            "water": len(m_water),
            "courtyard": len(m_court),
        },
        "categories": {
            "cliffs": m_cliffs,
            "flora": m_flora,
            "farmland": m_farm,
            "water": m_water,
            "courtyard": m_court,
        },
    }
    meta_path = os.path.join(OUT_BASE, "batch5_5_meta.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(master, f, ensure_ascii=False, indent=2)
    print(f"[OK] Saved Batch-5.5 master metadata -> {meta_path}")


if __name__ == "__main__":
    main()
