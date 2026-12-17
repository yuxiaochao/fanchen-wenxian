"""Batch-5.6C Rev2.1 工程纹理加工（零新增 AI 美术，仅基于已有合格素材）：
1. 基于 body_stone_seamless_32.png 生成 128x128 (4x4) 兼容石板变体拼图 body_stone_4x4_varied_128.png：
   - 严格保持全部 16 格石缝结构 100% 对齐（零旋转、零错位）；
   - 按确定性种子对每格苔藓分布与微弱石块明暗做局部差异化，消除 32px 机械重复苔藓点阵。
2. 从 Batch-3 Rev2 已验收的 qingshi_decor_land.png 提取 4 枚干净细小草叶/苔藓微点缀（硬二值 Alpha），
   用于替代大块黄褐色 C6 斑块，实现自然的草叶侵入石板/泥土边缘效果。
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
STONE_32 = ROOT / "assets/art_test/batch5_6/ground_transitions_rev2/body_stone_seamless_32.png"
DIRT_32 = ROOT / "assets/art_test/batch5_6/ground_transitions_rev2/body_dirt_seamless_32.png"
DECOR_LAND = ROOT / "assets/tilesets/qingshi_stage_c/qingshi_decor_land.png"
OUT = ROOT / "assets/art_test/batch5_6/ground_transitions_rev2_1"


def build_varied_stone_128() -> None:
    base = np.array(Image.open(STONE_32).convert("RGBA"))
    r, g, b = base[:, :, 0].astype(np.int16), base[:, :, 1].astype(np.int16), base[:, :, 2].astype(np.int16)
    # 识别原 32x32 石板中的苔藓绿像素
    is_moss = (g > b + 16) & (g >= r - 4)
    # 计算石缝平均灰石色，用于在部分格中替换掉重复出现的苔藓斑点
    stone_pixels = base[(~is_moss) & (base[:, :, 3] > 0), :3]
    stone_mid = np.median(stone_pixels, axis=0).astype(np.int16)

    rng = np.random.default_rng(202656321)
    canvas = np.zeros((128, 128, 4), dtype=np.uint8)
    for gy in range(4):
        for gx in range(4):
            cell = base.copy().astype(np.int16)
            # 1. 每格按不同局部掩码保留或清除部分苔藓（保留石缝不变，彻底打破 32px 苔藓网格重复！）
            mode = (gx * 3 + gy * 5) % 4
            yy, xx = np.mgrid[0:32, 0:32]
            if mode == 0:
                clear_m = is_moss & (xx < 18)
            elif mode == 1:
                clear_m = is_moss & (yy >= 14)
            elif mode == 2:
                clear_m = is_moss & ((xx + yy) % 3 != 0)
            else:
                clear_m = is_moss & (xx >= 14) & (yy < 20)
            # 将被清除的苔藓点替换为协调的石缝暗灰（保留原像素明暗纹理起伏）
            if clear_m.any():
                luma = (0.3 * cell[clear_m, 0] + 0.6 * cell[clear_m, 1] + 0.1 * cell[clear_m, 2]) / 115.0
                for ch in range(3):
                    cell[clear_m, ch] = np.clip(stone_mid[ch] * (0.72 + 0.25 * luma), 45, 195)

            # 2. 对非边缘内部石块施加极轻微的亮度微调（+-4 亮度，绝不破坏四边 32px 接缝！）
            inner = (xx >= 2) & (xx <= 29) & (yy >= 2) & (yy <= 29) & (~is_moss)
            delta = int(rng.integers(-4, 5))
            cell[inner, :3] = np.clip(cell[inner, :3] + delta, 0, 255)
            canvas[gy * 32:(gy + 1) * 32, gx * 32:(gx + 1) * 32] = cell.astype(np.uint8)

    Image.fromarray(canvas).save(OUT / "body_stone_4x4_varied_128.png")
    print("Saved body_stone_4x4_varied_128.png (128x128, zero seam misalignment)")


def extract_micro_tufts() -> None:
    arr = np.array(Image.open(DECOR_LAND).convert("RGBA"))
    # qingshi_decor_land.png 第 0 行是 8 枚透明细小草叶（32x32 每格），提取前 4 枚最干净的细草叶
    for i in range(4):
        cell = arr[0:32, i * 32:(i + 1) * 32].copy()
        cell[cell[:, :, 3] < 128, 3] = 0
        cell[cell[:, :, 3] >= 128, 3] = 255
        ys, xs = np.where(cell[:, :, 3] > 0)
        if len(ys) > 0:
            crop = cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            Image.fromarray(crop).save(OUT / f"micro_grass_tuft_{i + 1:02d}.png")
            print(f"Saved micro_grass_tuft_{i + 1:02d}.png ({crop.shape[1]}x{crop.shape[0]})")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    build_varied_stone_128()
    # 复制已去竖缝的无缝泥土主体纹理
    Image.open(DIRT_32).save(OUT / "body_dirt_seamless_32.png")
    extract_micro_tufts()


if __name__ == "__main__":
    main()
