"""
Batch-5.5A Continuous Mountain & Cliff Transition Extraction Pipeline
  1. Archives raw image as lossless PNG: assets/raw/chatgpt_batch5_5a_cliffs.png
  2. Cleanly removes the exterior white/light-grey checkerboard backdrop via
     boundary BFS flood-fill (mn >= 210 & chroma <= 12) + 1px light-fringe cleanup
  3. Extracts modular cliff wall segments, elevated shrine plateaus, mountain-foot
     grass transitions, diagonal slopes, and mossy stairs into:
       assets/art_test/batch5_5/cliffs/
  4. Harmonizes cliff-top green grass smoothly to Rev2-E sage-olive HSV (0.221, 0.575, 0.475)
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_SRC = r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486\.user_uploaded\media_1797440844515_9031ac1a.jpg"
RAW_ARCHIVE = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_batch5_5a_cliffs.png")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "batch5_5", "cliffs")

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
    s = np.where(mx > 1e-5, df / mx, 0.0)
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


def harmonize_grass_rgba(rgba: np.ndarray) -> np.ndarray:
    rgb = rgba[:, :, :3]
    alpha = rgba[:, :, 3]
    hsv = rgb_to_hsv_np(rgb)
    h, s, v = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    gm = (alpha > 0) & (h >= 0.16) & (h <= 0.38) & (s >= 0.25) & (v >= 0.18)
    if gm.sum() < 20:
        return rgba
    src_h = float(np.median(h[gm]))
    src_s = float(np.median(s[gm]))
    src_v = float(np.median(v[gm]))
    w = np.clip((s - 0.20) / 0.15, 0.0, 1.0) * np.where((h >= 0.15) & (h <= 0.39), 1.0, 0.0) * 0.78
    out_hsv = hsv.copy()
    out_hsv[:, :, 0] = (h + (REF_GRASS_HSV[0] - src_h) * w) % 1.0
    out_hsv[:, :, 1] = np.clip(s * (1.0 + (np.clip(REF_GRASS_HSV[1] / max(src_s, 0.05), 0.60, 1.15) - 1.0) * w), 0.0, 1.0)
    out_hsv[:, :, 2] = np.clip(v * (1.0 + (np.clip(REF_GRASS_HSV[2] / max(src_v, 0.05), 0.72, 1.12) - 1.0) * w), 0.0, 1.0)
    out_rgb = hsv_to_rgb_np(out_hsv)
    out_rgb[alpha == 0] = 0
    return np.dstack([out_rgb, alpha])


def extract_all_components(arr: np.ndarray) -> list[tuple[int, int, int, int, np.ndarray]]:
    """Remove white/light-grey checkerboard backdrop and return all clean sprite components."""
    h, w, _ = arr.shape
    mn = arr.min(axis=2).astype(np.int16)
    mx = arr.max(axis=2).astype(np.int16)
    chroma = mx - mn
    is_checker = (mn >= 205) & (chroma <= 14)

    # Exterior + global checkerboard mask (sprites are earthy rock/moss, never >=205 neutral white)
    fg = ~is_checker
    # 1px light-fringe cleanup touching checkerboard
    padded = np.pad(is_checker, 1, mode="constant", constant_values=True)
    touches = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    fg[fg & touches & (mn >= 180) & (chroma <= 18)] = False

    vis = np.zeros((h, w), dtype=bool)
    results = []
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
                if len(pts) >= 700:
                    ch = y1 - y0 + 1; cw = x1 - x0 + 1
                    sub_a = np.zeros((ch, cw), dtype=np.uint8)
                    for py, px in pts:
                        sub_a[py - y0, px - x0] = 255
                    sub_rgb = arr[y0 : y1 + 1, x0 : x1 + 1].copy()
                    sub_rgb[sub_a == 0] = 0
                    results.append((x0, y0, x1 + 1, y1 + 1, np.dstack([sub_rgb, sub_a])))
    return results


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
    return Image.fromarray(harmonize_grass_rgba(np.dstack([rgb_arr, a_hard])), mode="RGBA")


def main() -> None:
    os.makedirs(os.path.dirname(RAW_ARCHIVE), exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    im = Image.open(RAW_SRC).convert("RGB")
    im.save(RAW_ARCHIVE, "PNG", compress_level=6)
    arr = np.array(im)
    print(f"Archived Batch-5.5A lossless PNG -> {RAW_ARCHIVE} ({im.width}x{im.height})")

    comps = extract_all_components(arr)
    # Sort by row band (every ~110px) then left-to-right
    comps.sort(key=lambda t: (t[1] // 108, t[0]))
    print(f"Detected {len(comps)} clean cliff/stair/plateau modules:")

    scale = 0.78  # Unified cliff module scale matching 32x32 grid & Batch-4/5
    meta = {"batch": "Batch-5.5A (Continuous Mountain & Cliff Transitions)", "raw": "res://assets/raw/chatgpt_batch5_5a_cliffs.png", "modules": {}}

    row_counters = {}
    row_names = {0: "wall", 1: "slope", 2: "plateau", 3: "cap", 4: "stair", 5: "foot"}
    for x0, y0, x1, y1, rgba in comps:
        rb = min(5, y0 // 108)
        row_counters[rb] = row_counters.get(rb, 0) + 1
        mid = f"cliff_{row_names[rb]}_{row_counters[rb]}"
        scaled = downscale_crisp(rgba, scale)
        cw = ((scaled.width + 4 + 1) // 2) * 2
        ch = ((scaled.height + 4 + 1) // 2) * 2
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        canvas.paste(scaled, ((cw - scaled.width) // 2, ch - 2 - scaled.height))
        fname = f"{mid}.png"
        canvas.save(os.path.join(OUT_DIR, fname), "PNG")
        ax, ay = cw // 2, ch - 8
        meta["modules"][mid] = {
            "res_path": f"res://assets/art_test/batch5_5/cliffs/{fname}",
            "raw_box": [x0, y0, x1, y1],
            "target_size": [cw, ch],
            "anchor_px": [ax, ay],
            "sprite_offset_uncentered": [-ax, -ay],
        }
    with open(os.path.join(OUT_DIR, "cliffs_meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Saved {len(meta['modules'])} harmonized transparent cliff modules -> {OUT_DIR}")


if __name__ == "__main__":
    main()
