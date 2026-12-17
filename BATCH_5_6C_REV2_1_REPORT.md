# Batch-5.6C Rev2.1 — 地表边缘像素侵蚀、4×4 石板变体与交界修复报告

> 范围：Batch-5.6C 最后一次独立工程修正（零新增 AI 美术素材），保留 Rev1 与 Rev2 全部成果。
> 严格遵守约束：**正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`) 与业务逻辑继续冻结，未进入 C4～C7，未提前开始 Batch-5.6D。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，2.0× 整数倍率，Nearest 采样。

---

## 1. P0：彻底消除地表边缘补丁感与等宽黄褐边框

- **移除大块 C6 补丁与等宽边框**：100% 移除 Rev2 中直接压在石板边缘的大块黄褐色 C6 斑块（减少 >90%）及 4.5px 等宽半透明土草描边，保持纯平面感，**零模糊、零半透明羽化**。
- **像素级不规则边缘侵蚀**：对广场与道路的 Catmull-Rom 轮廓按高密度采样施加确定性多频像素级侵蚀（石板 `±3px`、泥土 `±4px`，全部 `round()` 整数像素对齐），使草地与石板/泥土形成自然的像素咬合（见 `01_plaza_edge_detail_2x.png`、`02_ancient_tree_plaza_2x.png`）。
- **细小草叶与碎石微点缀**：从 Batch-3 Rev2 `qingshi_decor_land.png` 提取 4 枚干净细小草叶（`micro_grass_tuft_01..04.png`，`10×10..15×13` 硬二值 Alpha），配合极少量 C7 平石/碎石沿边缘自然侵入地表。

---

## 2. P1：自然林间泥土道路（`03_forest_path_2x.png`）

- 保留无缝连续泥土主体纹理（`body_dirt_seamless_32.png`），道路两侧采用 `2~5px` 不规则像素级侵蚀与细小草叶侵入，完全无等宽描边。
- 两端连接真实目的地：西端汇入石灯青石村口小坪，东端汇入松竹林间石桌空地，彻底消除突兀的矩形截断。

---

## 3. P2：消除石板 32px 机械苔藓重复

- 加工脚本 `tools/art_pipeline/process_batch5_6c_rev2_1_textures.py` 基于 `body_stone_seamless_32.png` 生成 **`128×128`（4×4 格）兼容石板变体纹理 `body_stone_4x4_varied_128.png`**：
  - 全部 16 格严格保持 100% 相同的石缝结构（**零随机旋转、零石缝错位**）；
  - 按确定性局部掩码对每格苔藓分布与非边缘内部石块做 `±4` 轻度明暗差异化，显著消除 32px 机械网格苔藓重复（对比见 `07_comparison_rev2_vs_rev2_1.png` 第 1、3、4 行）。
- **如实记录限制**：由于全部 16 格仍源自同一套 32×32 石砖几何排布，大面积铺设时石块砖缝网格本身仍为 32px 周期（为保证绝对无缝拼接，未做随机旋转）。

---

## 4. P3：水磨坊与桥头地表交界专项修复（`06_bridge_watermill_integration_2x.png`）

- **根除斜向矩形泥土色块覆盖**：将水磨坊入口泥土路下沉至石板路下方（`z = -16` vs 石板 `z = -15`）并自然收敛于石板侵蚀边缘内侧，辅以 2 枚 C7 平石衔接，彻底消除 Rev2 中泥土斜向硬盖石板路的矩形色块。
- 杂货铺与医馆庭院（`05_building_courtyard_2x.png`）、变宽商业街（`04_commercial_street_2x.png`）与完整 Batch-5.6B Rev2.1 水系、分层石桥（`06_bridge_watermill_integration_2x.png`）全部自然衔接。

---

## 5. 物理碰撞回归测试结果

测试场景：`scenes/tests/art_test_batch5_6c_rev2_1_ground_transitions.tscn`（`docs/screenshots/batch5_6c_rev2_1/collision_results.txt`）

- 古树广场穿行：`end=(457, 236)` — **`zero_false_collision=true`**
- 林间泥土路穿行：`end=(1237, 201)` — **`zero_false_collision=true`**
- 桥南西岸 Rev2.1 样条河岸阻挡：`end=(978, 894)` — **`blocked=true`**
- 桥头石板路 + 分层石桥西 → 东完整过桥：`end=(1257, 806)` — **`pass=true`**

---

## 6. 交付物清单

- 纹理加工脚本：`tools/art_pipeline/process_batch5_6c_rev2_1_textures.py`
- Rev2.1 纹理资产：`assets/art_test/batch5_6/ground_transitions_rev2_1/`（`body_stone_4x4_varied_128.png`、`body_dirt_seamless_32.png`、`micro_grass_tuft_01..04.png`）
- 独立测试场景：`scenes/tests/art_test_batch5_6c_rev2_1_ground_transitions.tscn` / `scripts/tests/art_test_batch5_6c_rev2_1_ground_transitions.gd`
- 7 张验收截图与碰撞日志 (`docs/screenshots/batch5_6c_rev2_1/`)：
  - `01_plaza_edge_detail_2x.png`
  - `02_ancient_tree_plaza_2x.png`
  - `03_forest_path_2x.png`
  - `04_commercial_street_2x.png`
  - `05_building_courtyard_2x.png`
  - `06_bridge_watermill_integration_2x.png`
  - `07_comparison_rev2_vs_rev2_1.png`
  - `collision_results.txt`
