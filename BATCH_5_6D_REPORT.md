# Batch-5.6D — 连续山体与岩壁融合独立验收报告

> 范围：Batch-5.6D 全部 9 个长段山体模块的无损归档、硬二值去杂边与 Batch-5.5A 色相校准、元数据及独立实机验收场景。
> 严格遵守约束：**正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`) 与业务逻辑继续冻结，未进入 C4～C7，未提前开始 Batch-5.6E。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，Nearest 采样。

---

## 1. 原始素材检查与加工成果

- **原图归档**：`assets/raw/chatgpt_batch5_6d_mountain_ridges.png`（原生无损 RGBA PNG，`1024×512`，`58.31%` 完全透明，`5.77%` 半透明边缘光晕）。
- **比例与色相统一**（`tools/art_pipeline/process_batch5_6d_mountain_ridges.py`）：
  - 实测长直崖高度 `92~104px` 与 Batch-5.5A `cliff_01` (`100px`) 高度完全一致，采用 **`1:1` 原生像素比例（零缩放失真）**；
  - 硬二值透明（`alpha >= 165`）+ 外缘 2 轮亮绿/亮黄/偏红异常杂点剥离，完整保留内部苔藓与岩石细节；
  - 对草顶（`R*0.81, G*0.93, B*0.82`）与岩石（`R*0.91, G*0.95, B*0.92`）分别校准对齐 Batch-5.5A 色相（对照见 `01_all_modules_1x.png` 右上角）。
- **提取 9 个独立山体模块**（`assets/art_test/batch5_6/mountain_ridges/` + `batch5_6d_meta.json`）：
  - `ridge_tall_straight` (`314×92`)、`ridge_peak_undulating` (`314×98`)、`ridge_low_straight` (`315×57`)
  - `ridge_cap_left` (`310×104`)、`ridge_valley_concave` (`311×95`)、`ridge_cap_right` (`310×100`)
  - `ridge_slope_down_right` (`313×121`)、`ridge_slope_up_right` (`311×121`)、`ridge_foot_rubble_skirt` (`317×59`)

---

## 2. 独立实机验收结果

测试场景：`scenes/tests/art_test_batch5_6d_mountain_ridges.tscn`（`scripts/tests/art_test_batch5_6d_mountain_ridges.gd`）

1. **全模块 1× / 2× 预览（`01_all_modules_1x.png`、`02_all_modules_2x.png`）**：9 个模块与 Batch-5.5A `cliff_01` 同屏对比，高度、像素密度与色调高度统一，边缘干净无光晕。
2. **1200px+ 连续山脉拼接与高低起伏（`03_continuous_1150px_ridge_1x.png`、`04_ridge_relief_valley_caps_2x.png`）**：
   - 采用左收尾 → 起伏主峰 → 凹形山谷 → 降坡 → 右收尾（相邻重叠约 `28px`），并叠加后层背景山脊与错落松竹桃灌，彻底摆脱旧版“一排独立石墩”观感，零垂直断缝。
3. **后山古祠完整山体高台与石阶（`05_ancient_shrine_plateau_stairs_2x.png`）**：
   - 古祠背靠三段连续 5.6D 后山主脉，前排左右两翼由 `ridge_slope_up_right` / `ridge_slope_down_right` 形成完整台地高差护崖，中央由 Batch-4 青石石阶连接山脚泥土参道与古祠石板前坪，不再是孤立石台。
4. **山脚碎石与植被融合（`06_mountain_foot_flora_detail_2x.png`）**：
   - `ridge_foot_rubble_skirt` 结合松树、竹林与花灌木自然过渡至草地，主角脚底锚点与山脚比例协调。
5. **新旧山体同视角对比（`07_comparison_old_vs_new_mountains.png`）**：
   - 顶部旧版 Rev2 北崖为明显独立岩块排列；中部新版 5.6D 形成 1200px 连续起伏山脉；底部新版后山古祠具备完整双层山势纵深。
6. **林凡真实物理碰撞、石阶通行与 Y-Sort 验证**（`docs/screenshots/batch5_6d/collision_results.txt`）：
   - 左护崖岩壁阻挡（向北撞崖）：`end=(210, 1474)` — **`blocked=true`**
   - 中央青石石阶登古祠高台：`end=(386, 1389)` — **`pass=true`**
   - 右护崖岩壁阻挡（向北撞崖）：`end=(560, 1474)` — **`blocked=true`**

---

## 3. 交付物清单

- 原始素材：`assets/raw/chatgpt_batch5_6d_mountain_ridges.png`
- 加工脚本：`tools/art_pipeline/process_batch5_6d_mountain_ridges.py`
- 9 个山体模块与元数据：`assets/art_test/batch5_6/mountain_ridges/`（9 PNG + `batch5_6d_meta.json`）
- 独立测试场景：`scenes/tests/art_test_batch5_6d_mountain_ridges.tscn` / `scripts/tests/art_test_batch5_6d_mountain_ridges.gd`
- 7 张验收截图与碰撞日志 (`docs/screenshots/batch5_6d/`)：
  - `01_all_modules_1x.png`
  - `02_all_modules_2x.png`
  - `03_continuous_1150px_ridge_1x.png`
  - `04_ridge_relief_valley_caps_2x.png`
  - `05_ancient_shrine_plateau_stairs_2x.png`
  - `06_mountain_foot_flora_detail_2x.png`
  - `07_comparison_old_vs_new_mountains.png`
  - `collision_results.txt`
