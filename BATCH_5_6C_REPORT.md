# Batch-5.6C — 地表融合素材加工与独立验收报告

> 范围：Batch-5.6C（C1～C7）地表融合素材归档、硬二值去暗边与 Rev2 色调校准、元数据及独立测试场景验收。
> 严格遵守约束：**正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`)、正式地图构建脚本与业务逻辑继续冻结，未进入 C4～C7，未提前开始 Batch-5.6D。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，2.0× 整数倍率，Nearest 采样。

---

## 1. 原始素材检查与加工成果

- **原图归档**：`assets/raw/chatgpt_batch5_6c_ground_transitions.png`（上传源图为 `1024×682` JPEG RGB，无原生 Alpha 通道，暗黑背景 `#000000..#201c19` 含顶部标题与左侧中文分类标签；已无损转存为 PNG）。
- **色调校准（对齐 Batch-3 Rev2 基准）**：
  - 实测 5.6C 原始草地 `[124.4, 126.1, 58.1]` 相对 Batch-3 Rev2 草地 `[97.1, 116.3, 51.8]` 偏暖黄约 27 个亮度单位；原始石板偏暗、原始泥土偏冷。
  - `tools/art_pipeline/process_batch5_6c_ground_transitions.py` 对草地（`R*0.79, G*0.92, B*0.89`）、石板（`R*1.11, G*1.10, B*1.12`）、泥土（`R*1.09, G*0.98, B*0.84`）分材质精准校准，并剥离外缘 2px 暗阴影边（消除平面贴片“悬浮平台”错觉）。
  - 全程采用**硬二值 Alpha（0/255）+ `Image.NEAREST`**（完整方形瓦片 `32×32`，边缘/不规则地块/装饰 `0.50×`），**零模糊、零双线性插值、零大范围羽化**。
- **提取统计（共 114 个独立 PNG）**：`assets/art_test/batch5_6/ground_transitions/` + `batch5_6c_meta.json`

| 分类 | 内容 | 数量 | 角色划分 |
|---|---|---:|---|
| C1 | 石板与草地过渡 (`c1_stone_grass_01..18`) | 18 | 前 5 格 `32×32` 完整瓦片，后 13 格透明边缘/转角/斜向贴片 |
| C2 | 泥土与草地过渡 (`c2_dirt_grass_01..17`) | 17 | 前 5 格 `32×32` 完整瓦片，后 12 格透明边缘/转角/斜向贴片 |
| C3 | 零散石板与碎石 (`c3_scatter_stone_01..18`) | 18 | 前 5 格 `32×32` 完整瓦片，后 13 格透明叠加贴片 |
| C4 | 混合地表过渡 (`c4_mixed_ground_01..18`) | 18 | 前 5 格 `32×32` 完整瓦片，后 13 格透明叠加贴片 |
| C5 | 四向边缘/转角/十字/T口/45°斜向 (`c5_edge_corner_01..15`) | 15 | 4 格完整四向边瓦片 + 11 个透明转角/路口/斜向件 |
| C6 | 不规则自然地块 (`c6_irregular_patch_01..10`) | 10 | 纯透明有机不规则石板/泥土/苔草斑块（打破矩形轮廓主力） |
| C7 | 地表细节装饰 (`c7_ground_detail_01..18`) | 18 | 纯透明平石、碎卵石、野花、芦苇、荷花与倒木（零矩形草块） |

---

## 2. 独立实机测试结果（Tests A～I）

测试场景：`scenes/tests/art_test_batch5_6c_ground_transitions.tscn`（`scripts/tests/art_test_batch5_6c_ground_transitions.gd`）

- **A. 石板与草地四方向连续拼接（`03_stone_grass_4dir_2x.png`）**：C1 完整中心瓦片 + 四向边缘（按实际 24px 步长密铺）+ 四角转角连续闭环，草色与底图无缝衔接。
- **B. 泥土与草地四方向连续拼接（`04_dirt_grass_4dir_2x.png`）**：四向边缘完整闭合；但暴露出 `c2_dirt_grass_02/03` 单格顶部自带草带、大面积平铺会形成横纹的问题（见第 3 节）。
- **C. 内外转角、十字/T口与 45° 斜向过渡（`05_corners_diagonal_transitions_2x.png`）**：C5 十字、T 口、转角与 45° 斜向模块比例一致、平面感准确。
- **D. 不规则古树广场（`06_ancient_tree_plaza_2x.png`）**：以 C6 不规则石板斑块 + C7 零散踏步石辐射铺设，彻底消除整格矩形轮廓，且未使用植物遮挡边缘。
- **E. 宽度变化的商业街石板道路（`07_commercial_street_2x.png`）**：左宽 3 格过渡到右窄 2 格，结合 C1 边缘与非均匀 C6 斑块实现自然宽窄变化。
- **F. 自然弯曲的林间泥土小路（`08_forest_dirt_path_2x.png`）**：以 C6 不规则泥土斑块按 26px 紧密间距沿 S 曲线铺设，形成连续弯曲的林间土路。
- **G. 杂货铺与医馆庭院融合（`09_building_courtyard_integration_2x.png`）**：建筑台阶通过 C6 有机石板前庭自然汇入主街，无生硬矩形切边。
- **H. 桥头道路与水磨坊入口衔接（`10_bridge_and_watermill_path_2x.png`）**：复用 Batch-5.6B Rev2.1 动态水系、剥离水体河岸与分层石桥，东西桥头 C6 石板路与水磨坊台阶土路直接衔接。
- **I. 真实主角物理行走无误碰撞测试**（`docs/screenshots/batch5_6c/collision_results.txt`）：
  - 古树广场 C1/C6/C7 穿越：`start=(180,1120) -> end=(417, 1120)` — **`zero_false_collision=true`**
  - 桥头 C6 道路 + 石桥连续穿越：`end=(1247, 1611)` — **`zero_false_collision=true`**
- **新旧地表对比（`11_old_vs_new_ground_comparison_2x.png`）**：右侧 Batch-5.6C 不规则广场明显消除了左侧 Rev2 整格方正瓦片边框感。

---

## 3. 如实记录的视觉缺陷与缺失项

1. **`c2_dirt_grass_02/03` 顶部自带草带导致大面积平铺出现横纹（`04_dirt_grass_4dir_2x.png`）**：该瓦片更适合作为单排边缘过渡，不适合作为大面积连续泥土底铺设；正式地图大面积泥土仍应使用 Rev2 泥土基底或 C6 不规则泥土斑块。
2. **C1/C2 水平边缘贴片（`06/07`）实宽约 `24px`（非 `32px`）**：连续铺设时边缘仍有轻微周期性节律；在广场、庭院和林间小路中优先推荐使用 **C6 不规则地块** 替代长段规则边缘条。
3. **C1～C4 原图缺少原生底部转角（SW/SE）及反向 45° 斜向（`\`）**：原图转角主要为 NW/NE，斜向主要为 `/`；测试中底部转角与反向斜向通过水平/垂直镜像补齐（平面地表可用，但仍如实登记为原图方向未 100% 原生覆盖）。
4. **C6 少数斑块外缘有极少量 1px 孤立 JPG 噪点**：因源图为 JPEG，个别不规则泥土斑块外围有 1~2px 杂点，入图前可在加工脚本中增加小面积连通域过滤（`area <= 4`）一键清除。

---

## 4. 交付物清单

- 原始素材：`assets/raw/chatgpt_batch5_6c_ground_transitions.png`
- 加工素材与元数据：`assets/art_test/batch5_6/ground_transitions/`（114 PNG + `batch5_6c_meta.json`）
- 加工脚本：`tools/art_pipeline/process_batch5_6c_ground_transitions.py`
- 独立测试场景：`scenes/tests/art_test_batch5_6c_ground_transitions.tscn` / `scripts/tests/art_test_batch5_6c_ground_transitions.gd`
- 11 张验收截图与碰撞日志 (`docs/screenshots/batch5_6c/`)：
  - `01_all_modules_1x.png` ～ `11_old_vs_new_ground_comparison_2x.png`
  - `collision_results.txt`
