"""Batch-5.6B Rev2.1 工程修正：彻底剥离河岸贴片自带的静态矩形水体像素，仅保留陆地、岩石与 1px 清晰水线接触。
只读读取 assets/art_test/batch5_6/riverbanks_rev2/（零覆盖 Rev1/Rev2）。
输出：assets/art_test/batch5_6/riverbanks_rev2_1/*.png + batch5_6b_rev2_1_meta.json

核心原则：
- 零模糊、零双线性插值、硬二值像素边缘（alpha = 0 或 255）。
- 仅剥离与外围透明背景连通的静态水体像素（B > R + 8 且 G > R + 6 且非草地），保留岩石、草地及紧贴岩石的 1px 水线接触影。
"""
import json
import shutil
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/art_test/batch5_6/riverbanks_rev2"
OUT = ROOT / "assets/art_test/batch5_6/riverbanks_rev2_1"

STRIP_CATS = {
    "straight_n", "straight_s", "straight_w", "straight_e",
    "diag45_nw", "diag45_ne", "diag45_sw", "diag45_se",
    "arc_concave", "arc_convex", "corner",
}


def strip_static_water(rgba: np.ndarray) -> tuple[np.ndarray, int]:
    """剥离与透明边界连通的静态水体像素，保留紧贴岩石的 1px 岸线接触像素，保持硬二值 alpha。"""
    out = rgba.copy()
    h, w = out.shape[:2]
    op = out[:, :, 3] > 0
    r = out[:, :, 0].astype(np.int16)
    g = out[:, :, 1].astype(np.int16)
    b = out[:, :, 2].astype(np.int16)

    # 识别静态水体像素：青蓝色主导（B 与 G 显著高于 R），排除草地（G >> B）与灰石（|B - R| <= 8）
    is_water = op & (b >= r + 10) & (g >= r + 6) & (b >= g - 26)
    # 同时包含水体中带白色/浅青波纹的亮点（高 B 高 G 且与水体邻接）
    is_water_foam = op & (b >= r + 6) & (g >= r + 6) & (b >= 95) & (g >= 105)
    water_cand = is_water | is_water_foam

    # 从图像四边透明/外缘向内做连通域扩展：只移除与水侧外边界相连的静态水体，不误伤岩石内部像素
    k3 = np.ones((3, 3), np.uint8)
    bg_seed = (~op).copy()
    bg_seed[0, :] = True
    bg_seed[-1, :] = True
    bg_seed[:, 0] = True
    bg_seed[:, -1] = True

    # 迭代扩展（像素级水体连通区）
    water_edge = water_cand & (cv2.dilate(bg_seed.astype(np.uint8), k3) > 0)
    prev = np.zeros_like(water_edge)
    cur = water_edge.copy()
    while not np.array_equal(cur, prev):
        prev = cur
        cur = water_cand & (cv2.dilate(cur.astype(np.uint8), k3) > 0)

    # 保留紧贴岩石/陆地的 1px 水线接触边缘（避免石底悬空硬白），移除其余全部静态水块
    land_rock = op & (~cur)
    contact_1px = cur & (cv2.dilate(land_rock.astype(np.uint8), k3) > 0)
    # 仅保留暗青阴影水线（luma < 90），去除亮青/矩形水边
    luma = (0.299 * r + 0.587 * g + 0.114 * b)
    keep_contact = contact_1px & (luma < 86)

    to_remove = cur & (~keep_contact)
    # 再清理残留孤立 1px 水点
    rem_mask = op & (~to_remove)
    n, lab, st, _ = cv2.connectedComponentsWithStats(rem_mask.astype(np.uint8), 8)
    for i in range(1, n):
        if st[i, 4] <= 3:
            to_remove[lab == i] = True

    removed = int(to_remove.sum())
    out[to_remove, 3] = 0
    return out, removed


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    meta = json.loads((SRC / "batch5_6b_rev2_meta.json").read_text(encoding="utf-8"))
    meta["batch"] = "Batch-5.6B Rev2.1 Natural Riverbanks (Static Water Stripped)"
    meta["source_rev2"] = "res://assets/art_test/batch5_6/riverbanks_rev2/batch5_6b_rev2_meta.json"
    meta["water_strip_note"] = "Removed connected static water aprons from all bank sprites (hard binary alpha, zero blur), keeping land + rock + crisp 1px dark waterline contact."

    # 复制石桥分层文件（保持 Rev2 已通过成果不变）
    for bf in ("bridge_back_and_deck.png", "bridge_front_railing.png"):
        shutil.copy2(SRC / bf, OUT / bf)
    meta["bridge_layers"]["back_and_deck_res"] = "res://assets/art_test/batch5_6/riverbanks_rev2_1/bridge_back_and_deck.png"
    meta["bridge_layers"]["front_railing_res"] = "res://assets/art_test/batch5_6/riverbanks_rev2_1/bridge_front_railing.png"

    total_removed = 0
    stripped_count = 0
    for item_id, info in meta["items"].items():
        src_p = SRC / f"{item_id}.png"
        dst_p = OUT / f"{item_id}.png"
        info["res_path"] = f"res://assets/art_test/batch5_6/riverbanks_rev2_1/{item_id}.png"
        if info["category"] in STRIP_CATS:
            arr = np.array(Image.open(src_p).convert("RGBA"))
            cleaned, rem = strip_static_water(arr)
            Image.fromarray(cleaned).save(dst_p)
            info["static_water_pixels_removed"] = rem
            total_removed += rem
            stripped_count += 1
        else:
            shutil.copy2(src_p, dst_p)
            info["static_water_pixels_removed"] = 0

    (OUT / "batch5_6b_rev2_1_meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"Rev2.1 processed: {stripped_count} bank sprites stripped, {total_removed} static water pixels removed.")


if __name__ == "__main__":
    main()
