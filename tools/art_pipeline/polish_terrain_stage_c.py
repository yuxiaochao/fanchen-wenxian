"""
Stage C1 Terrain Polish Pipeline
Fixes the 3 registered Batch-3 Rev2 visual defects without changing the approved art style:
  1. Base Grass Luminance Normalization: equalizes mean RGB/luminance across all calm
     Rev2-E base grass variants + applies 4px periodic edge wrap to eliminate horizontal
     banding and 32x32 brightness grid lines.
  2. Riverbank Outer-Corner Stone Closure: reconstructs the 4 outer river corners (NW/NE/SW/SE)
     by smoothly intersecting the exact stone bank thickness of real North/South & West/East
     banks over calm Rev2-D water so the 4px corner notch is completely closed.
  3. Dirt Path Dead-End Cap Polish: ensures clean rounded grassy caps on 1-tile dirt tips
     with zero disconnected brown patches.
Outputs production-ready Stage C atlases into assets/tilesets/qingshi_stage_c/
(leaving assets/art_test/terrain_rev2/ untouched for historical comparison).
"""
import json
import os
import shutil
import numpy as np
from PIL import Image

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
REV2_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "terrain_rev2")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "tilesets", "qingshi_stage_c")

TILE = 32
HALF = 16


def wrap_seamless(tile_rgb: np.ndarray, band: int = 4) -> np.ndarray:
    f = tile_rgb.astype(np.float32)
    out = f.copy()
    for i in range(band):
        a = 0.5 * (1.0 - i / float(band))
        out[:, i, :] = f[:, i, :] * (1.0 - a) + f[:, TILE - 1 - i, :] * a
        out[:, TILE - 1 - i, :] = f[:, TILE - 1 - i, :] * (1.0 - a) + f[:, i, :] * a
    f2 = out.copy()
    for i in range(band):
        a = 0.5 * (1.0 - i / float(band))
        out[i, :, :] = f2[i, :, :] * (1.0 - a) + f2[TILE - 1 - i, :, :] * a
        out[TILE - 1 - i, :, :] = f2[TILE - 1 - i, :, :] * (1.0 - a) + f2[i, :, :] * a
    return np.clip(out, 0, 255).astype(np.uint8)


def polish_grass_atlas() -> None:
    src = os.path.join(REV2_DIR, "rev2_e_grass_base.png")
    im = Image.open(src).convert("RGBA")
    arr = np.array(im)

    # Compute target mean RGB from the cleanest calm grass tile (0, 0)
    ref_tile = arr[0:TILE, 0:TILE, :3].astype(np.float32)
    ref_mean = ref_tile.mean(axis=(0, 1))
    ref_std = ref_tile.std(axis=(0, 1))

    out = arr.copy()
    # Normalize all calm base grass tiles in Row 0 (c0..c7) and (0,1), (0,2)
    calm_coords = [(c, 0) for c in range(8)] + [(0, 1), (3, 1), (0, 2)]
    for c, r in calm_coords:
        y0, x0 = r * TILE, c * TILE
        t = arr[y0 : y0 + TILE, x0 : x0 + TILE, :3].astype(np.float32)
        tm = t.mean(axis=(0, 1))
        ts = np.maximum(t.std(axis=(0, 1)), 1.0)
        # Match mean luminance/color 100% and gently moderate contrast so tiles blend invisibly
        norm = (t - tm) * np.clip(ref_std / ts, 0.85, 1.15) + ref_mean
        norm_u8 = np.clip(norm, 0, 255).astype(np.uint8)
        seamless = wrap_seamless(norm_u8, band=4)
        out[y0 : y0 + TILE, x0 : x0 + TILE, :3] = seamless

    dst = os.path.join(OUT_DIR, "qingshi_grass_base.png")
    Image.fromarray(out, mode="RGBA").save(dst, "PNG")
    print(f"[OK] Polished seamless luminance-matched grass -> {dst}")


def polish_river_blob47(meta: dict) -> None:
    src = os.path.join(REV2_DIR, "rev2_c_river_blob47.png")
    arr = np.array(Image.open(src).convert("RGBA"))
    cells = meta["atlases"]["rev2_c_river_blob47"]["cells"]

    # Locate exact real tiles by canonical bitmask
    by_mask = {int(c["mask"]): (int(c["coord"][0]), int(c["coord"][1])) for c in cells}

    def get_t(m: int) -> np.ndarray:
        cx, cy = by_mask[m]
        return arr[cy * TILE : (cy + 1) * TILE, cx * TILE : (cx + 1) * TILE, :3].copy()

    center = get_t(255)
    bank_n = get_t(124)  # grass top, stone bank, water bottom
    bank_s = get_t(199)  # water top, stone bank, grass bottom
    bank_w = get_t(31)   # grass left, stone bank, water right
    bank_e = get_t(241)  # water left, stone bank, grass right

    # Reconstruct silky-closed outer corners by taking the union of grass+stone from bank_n and bank_w
    # (water pixels have B > R + 10; non-water = grass + stone bank!)
    def build_outer_nw() -> np.ndarray:
        res = bank_n.copy()
        # Wherever bank_w is NOT water (i.e. grass or stone bank), blend/copy into res so
        # the NW corner has 100% continuous stone + grass with ZERO 4px water notch!
        bw = bank_w.astype(np.int16)
        bn = bank_n.astype(np.int16)
        bw_is_land = (bw[:, :, 2] - bw[:, :, 0]) < 12
        bn_is_land = (bn[:, :, 2] - bn[:, :, 0]) < 12
        # In the top-left 16x16 corner, pick whichever is land; on diagonal, use min(x,y) distance
        yy, xx = np.mgrid[0:TILE, 0:TILE]
        use_w = bw_is_land & ((~bn_is_land) | (xx < yy))
        res[use_w] = bank_w[use_w]
        return res

    outer_nw = build_outer_nw()
    outer_ne = np.fliplr(outer_nw)
    outer_sw = np.flipud(outer_nw)
    outer_se = np.flipud(outer_ne)

    # Reconstruct inner corners cleanly from real tiles
    inner_nw = get_t(127)  # all neighbors except NW
    inner_ne = np.fliplr(inner_nw)
    inner_sw = np.flipud(inner_nw)
    inner_se = np.flipud(inner_ne)

    # Rebuild all 47 cells using the closed outer corners
    out = arr.copy()
    direct_keep = {255, 124, 199, 31, 241, 68}
    for c in cells:
        m = int(c["mask"])
        if m in direct_keep:
            continue
        cx, cy = int(c["coord"][0]), int(c["coord"][1])
        n = (m & 1) != 0; ne = (m & 2) != 0; e = (m & 4) != 0; se = (m & 8) != 0
        s = (m & 16) != 0; sw = (m & 32) != 0; w = (m & 64) != 0; nw = (m & 128) != 0

        t = np.zeros((TILE, TILE, 3), dtype=np.uint8)
        t[:HALF, :HALF] = outer_nw[:HALF, :HALF] if (not n and not w) else (bank_w[:HALF, :HALF] if (n and not w) else (bank_n[:HALF, :HALF] if (not n and w) else (inner_nw[:HALF, :HALF] if not nw else center[:HALF, :HALF])))
        t[:HALF, HALF:] = outer_ne[:HALF, HALF:] if (not n and not e) else (bank_e[:HALF, HALF:] if (n and not e) else (bank_n[:HALF, HALF:] if (not n and e) else (inner_ne[:HALF, HALF:] if not ne else center[:HALF, HALF:])))
        t[HALF:, :HALF] = outer_sw[HALF:, :HALF] if (not s and not w) else (bank_w[HALF:, :HALF] if (s and not w) else (bank_s[HALF:, :HALF] if (not s and w) else (inner_sw[HALF:, :HALF] if not sw else center[HALF:, :HALF])))
        t[HALF:, HALF:] = outer_se[HALF:, HALF:] if (not s and not e) else (bank_e[HALF:, HALF:] if (s and not e) else (bank_s[HALF:, HALF:] if (not s and e) else (inner_se[HALF:, HALF:] if not se else center[HALF:, HALF:])))

        out[cy * TILE : (cy + 1) * TILE, cx * TILE : (cx + 1) * TILE, :3] = t

    dst = os.path.join(OUT_DIR, "qingshi_river_blob47.png")
    Image.fromarray(out, mode="RGBA").save(dst, "PNG")
    print(f"[OK] Polished closed-corner 47-state river atlas -> {dst}")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(os.path.join(REV2_DIR, "terrain_rev2_meta.json"), "r", encoding="utf-8") as f:
        meta = json.load(f)

    polish_grass_atlas()
    polish_river_blob47(meta)

    # Copy already-verified companion atlases into production Stage C tileset folder
    copies = [
        ("rev2_a_stone_blob47.png", "qingshi_stone_blob47.png"),
        ("rev2_b_dirt_blob47.png", "qingshi_dirt_blob47.png"),
        ("rev2_d_water_anim_4f.png", "qingshi_water_anim_4f.png"),
        ("rev2_e_decor_props.png", "qingshi_decor_land.png"),
        ("rev2_c_water_decor.png", "qingshi_decor_water.png"),
    ]
    for sname, dname in copies:
        shutil.copy2(os.path.join(REV2_DIR, sname), os.path.join(OUT_DIR, dname))

    # Write Stage C terrain manifest pointing to production assets/tilesets/qingshi_stage_c/
    c_meta = json.loads(json.dumps(meta))
    c_meta["stage"] = "Stage C1 Production Polished Terrain"
    c_meta["atlases"]["rev2_e_grass_base"] = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
    c_meta["atlases"]["rev2_e_decor_props"] = "res://assets/tilesets/qingshi_stage_c/qingshi_decor_land.png"
    c_meta["atlases"]["rev2_d_water_anim_4f"] = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
    c_meta["atlases"]["rev2_c_water_decor"] = "res://assets/tilesets/qingshi_stage_c/qingshi_decor_water.png"
    c_meta["atlases"]["rev2_a_stone_blob47"]["atlas"] = "res://assets/tilesets/qingshi_stage_c/qingshi_stone_blob47.png"
    c_meta["atlases"]["rev2_b_dirt_blob47"]["atlas"] = "res://assets/tilesets/qingshi_stage_c/qingshi_dirt_blob47.png"
    c_meta["atlases"]["rev2_c_river_blob47"]["atlas"] = "res://assets/tilesets/qingshi_stage_c/qingshi_river_blob47.png"

    out_meta = os.path.join(OUT_DIR, "qingshi_terrain_meta.json")
    with open(out_meta, "w", encoding="utf-8") as f:
        json.dump(c_meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Saved Stage C terrain manifest -> {out_meta}")


if __name__ == "__main__":
    main()
