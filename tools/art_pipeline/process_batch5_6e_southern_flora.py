"""Batch-5.6E 青石村南部植被素材加工管线
- 校验 manifest.json 的 SHA-256 与 1536x1024 RGBA 规格（原样归档至 assets/raw/）。
- 使用 Alpha >= 150、8 邻域的 12 个主体连通域作为种子掩膜，通过欧氏距离场将离散合理细节（白花、竹叶、细枝、草穗）
  精确归属到对应主体，彻底避免 camphor 与 oak 外框重叠裁切串图。
- 硬二值 Alpha 清理低透明度底色，按 manifest 建议游戏高度做等比 Image.NEAREST 缩放。
- 输出 12 个独立 PNG、batch5_6e_meta.json 及明暗背景 1x/2x 透明边缘检视图。
"""
import hashlib
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ZIP_DIR = Path(r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486\scratch\batch5_6e_zip")
RAW_DST = ROOT / "assets/raw/chatgpt_batch5_6e_southern_flora.png"
OUT = ROOT / "assets/art_test/batch5_6/southern_flora"
SHOT_DIR = ROOT / "docs/screenshots/batch5_6e"

# 碰撞与分类声明（树干/实体石块阻挡，草花不挡人，灌丛默认不挡或仅中心小碰撞）
COLLISION_SPEC = {
    "camphor":    ("tree", True,  [20, 10]),
    "oak":        ("tree", True,  [22, 10]),
    "elm":        ("tree", True,  [16, 9]),
    "persimmon":  ("tree", True,  [14, 8]),
    "sapling":    ("tree", True,  [10, 6]),
    "tea_shrub":  ("shrub", True, [22, 10]),
    "hedge":      ("shrub", True, [56, 12]),
    "bamboo":     ("tree", True,  [16, 8]),
    "moss_log":   ("prop", True,  [40, 10]),
    "fern_rocks": ("rock", True,  [34, 12]),
    "daisies":    ("grass", False, [0, 0]),
    "seed_grass": ("grass", False, [0, 0]),
}


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    SHOT_DIR.mkdir(parents=True, exist_ok=True)

    manifest = json.loads((ZIP_DIR / "manifest.json").read_text(encoding="utf-8"))
    raw_src = ZIP_DIR / manifest["file"]
    # 字节级原样归档（不经重编码）
    RAW_DST.write_bytes(raw_src.read_bytes())

    actual_sha = sha256_file(RAW_DST)
    im = Image.open(RAW_DST)
    sha_ok = (actual_sha == manifest["sha256"])
    size_ok = (list(im.size) == manifest["size"] and im.mode == "RGBA")
    print(f"SHA-256 match: {sha_ok} ({actual_sha})")
    print(f"Size/Mode match: {size_ok} ({im.size}, {im.mode})")
    assert sha_ok and size_ok, "Raw PNG verification failed!"

    arr = np.array(im)
    thresh = int(manifest["threshold"])
    mask = (arr[:, :, 3] >= thresh).astype(np.uint8)
    n_cc, lab, stats, _ = cv2.connectedComponentsWithStats(mask, 8)

    # 1. 将 12 个 manifest 主体模块匹配到对应的最大连通域种子
    seed_labels = []
    seed_masks = []
    for mod in manifest["modules"]:
        x0, y0, x1, y1 = mod["main_bbox_xyxy_exclusive"]
        best_l, best_overlap = -1, -1
        for l_idx in range(1, n_cc):
            sx, sy, sw, sh, area = stats[l_idx]
            if area < 5000:
                continue
            # 计算与 manifest bbox 的交集面积
            ix0, iy0 = max(x0, sx), max(y0, sy)
            ix1, iy1 = min(x1, sx + sw), min(y1, sy + sh)
            if ix1 > ix0 and iy1 > iy0:
                ov = (ix1 - ix0) * (iy1 - iy0)
                if ov > best_overlap:
                    best_overlap = ov
                    best_l = l_idx
        assert best_l != -1, f"Seed not found for {mod['id']}"
        seed_labels.append(best_l)
        seed_masks.append((lab == best_l))

    # 2. 为 12 个主体计算距离场，将合理离散细节（白花/竹叶/细枝/草穗，距主体 <= 30px 且面积 >= 4）归属到最近主体
    dist_maps = []
    for sm in seed_masks:
        inv = (~sm).astype(np.uint8)
        dist_maps.append(cv2.distanceTransform(inv, cv2.DIST_L2, 3))
    dist_stack = np.stack(dist_maps, axis=0)  # (12, H, W)

    owner_masks = [sm.copy() for sm in seed_masks]
    seed_set = set(seed_labels)
    attached_details = [0] * len(seed_labels)
    discarded_noise = 0
    for l_idx in range(1, n_cc):
        if l_idx in seed_set:
            continue
        area = int(stats[l_idx, 4])
        if area < 4:
            discarded_noise += 1
            continue
        ys, xs = np.where(lab == l_idx)
        # 取该小连通域到各主体距离的最小值
        min_dists = dist_stack[:, ys, xs].min(axis=1)
        best_m = int(np.argmin(min_dists))
        if float(min_dists[best_m]) <= 32.0:
            owner_masks[best_m][ys, xs] = True
            attached_details[best_m] += 1
        else:
            discarded_noise += 1

    print(f"Attached discrete details per module: {attached_details} | discarded stray noise CCs: {discarded_noise}")

    meta = {
        "batch": "Batch-5.6E Southern Flora",
        "raw": "res://assets/raw/chatgpt_batch5_6e_southern_flora.png",
        "sha256_verified": actual_sha,
        "raw_size": [im.width, im.height],
        "alpha_threshold": thresh,
        "resample": "NEAREST",
        "items": {},
    }

    extracted_imgs = []
    for idx, mod in enumerate(manifest["modules"]):
        mid = mod["id"]
        target_h = int(mod["suggested_game_height_px"])
        om = owner_masks[idx]
        ys, xs = np.where(om)
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1

        crop = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        sub_m = om[y0:y1, x0:x1]
        crop[sub_m] = arr[y0:y1, x0:x1][sub_m]
        crop[sub_m, 3] = 255  # 硬二值透明，清除低透明度光晕

        raw_w, raw_h = x1 - x0, y1 - y0
        scale = float(target_h) / float(raw_h)
        target_w = max(1, int(round(raw_w * scale)))
        scaled = Image.fromarray(crop).resize((target_w, target_h), Image.NEAREST)
        s_arr = np.array(scaled)
        s_arr[s_arr[:, :, 3] < 128, 3] = 0
        s_arr[s_arr[:, :, 3] >= 128, 3] = 255
        # 检查缩放后是否产生孤立断枝小点（仅记录，不强行删改细节）
        sn, _, s_st, _ = cv2.connectedComponentsWithStats((s_arr[:, :, 3] > 0).astype(np.uint8), 8)
        detached_after = int(sn - 2) if sn > 1 else 0

        out_path = OUT / f"{mid}.png"
        Image.fromarray(s_arr).save(out_path)
        extracted_imgs.append((mid, Image.fromarray(s_arr)))

        # 按树根/底部实心像素重心计算精确 Y-Sort 锚点
        bot_band = s_arr[max(0, target_h - 6):target_h, :, 3] > 0
        bx = np.where(bot_band)[1]
        anc_x = int(round(float(bx.mean()))) if len(bx) > 0 else (target_w // 2)
        anc_y = target_h - 3 if target_h >= 30 else target_h - 2
        kind, blocks, col_wh = COLLISION_SPEC[mid]

        meta["items"][mid] = {
            "kind": kind,
            "res_path": f"res://assets/art_test/batch5_6/southern_flora/{mid}.png",
            "raw_mask_bbox_xyxy": [x0, y0, x1, y1],
            "attached_detail_ccs": attached_details[idx],
            "scale_factor": round(scale, 4),
            "size": [target_w, target_h],
            "anchor_px": [anc_x, anc_y],
            "sprite_offset_uncentered": [-anc_x, -anc_y],
            "blocks_movement": blocks,
            "collision_size": col_wh,
            "detached_ccs_after_nearest": detached_after,
        }
        print(f"{mid:12s} raw={raw_w:3d}x{raw_h:3d} -> game={target_w:3d}x{target_h:3d} (scale={scale:.3f}) anc=({anc_x},{anc_y}) detached_after={detached_after}")

    (OUT / "batch5_6e_meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

    # 3. 生成明/暗背景透明边缘检查图（1x 与 2x）
    def make_edge_sheet(zoom: int, out_name: str) -> None:
        W_h = 640 * zoom
        H_h = 360 * zoom
        canvas = Image.new("RGBA", (W_h * 2, H_h), (0, 0, 0, 255))
        # 左半暗背景，右半亮背景
        canvas.paste(Image.new("RGBA", (W_h, H_h), (26, 30, 36, 255)), (0, 0))
        canvas.paste(Image.new("RGBA", (W_h, H_h), (222, 228, 214, 255)), (W_h, 0))
        dr = ImageDraw.Draw(canvas)
        dr.text((8, 6), f"Batch-5.6E Dark BG Edge Check ({zoom}x)", fill=(235, 235, 220))
        dr.text((W_h + 8, 6), f"Batch-5.6E Light BG Edge Check ({zoom}x)", fill=(30, 35, 30))
        positions = [
            (20, 30), (150, 42), (305, 30), (440, 62),
            (24, 185), (120, 215), (225, 208), (380, 182),
            (24, 290), (135, 286), (260, 298), (390, 294),
        ]
        for (mid, img), (px, py) in zip(extracted_imgs, positions):
            z_img = img.resize((img.width * zoom, img.height * zoom), Image.NEAREST) if zoom > 1 else img
            canvas.alpha_composite(z_img, (px * zoom, py * zoom))
            canvas.alpha_composite(z_img, (W_h + px * zoom, py * zoom))
        canvas.convert("RGB").save(SHOT_DIR / out_name)

    make_edge_sheet(1, "01_edge_check_light_dark_1x.png")
    make_edge_sheet(2, "02_edge_check_light_dark_2x.png")
    print("Saved 01_edge_check_light_dark_1x.png and 02_edge_check_light_dark_2x.png")


if __name__ == "__main__":
    main()
