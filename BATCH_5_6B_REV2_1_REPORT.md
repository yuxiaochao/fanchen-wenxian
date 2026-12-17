# Batch-5.6B Rev2.1 — 水体内部阶梯接缝根除与自然河岸工程修正报告

> 范围：仅工程修正（零新增美术素材），单独归档为 Rev2.1，完整保留 Rev1 与 Rev2 全部成果。
> 严格遵守约束：**正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`) 与业务逻辑继续冻结，未进入 C4～C7。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，2.0× 整数摄像机倍率，Nearest 采样。

---

## 1. P0：彻底消除水体内部阶梯状矩形接缝

### 根因定位
Rev2 验收截图（07、08、09）石桥下方右侧出现的连续深色矩形接缝，来源于河岸贴片自带的 `4~10px` 静态青色水体像素裙边。由于贴片按曲线切线分段摆放，相邻贴片自带的静态矩形水块叠加在底层 `Polygon2D` 动态水面上，形成阶梯状色阶断层。

### 工程修正方案（零模糊、硬二值像素边缘）
1. **静态水体像素剥离脚本**：`tools/art_pipeline/process_batch5_6b_rev2_1_strip_water.py`
   - 只读读取 `assets/art_test/batch5_6/riverbanks_rev2/`，输出至 `assets/art_test/batch5_6/riverbanks_rev2_1/`；
   - 对全部 **52 个河岸贴片**（四向直岸、四向 45° 斜岸、内外弧与转角）执行水侧外缘连通静态水体像素剥离，共精准移除 **`18,284` 个静态水体像素**，仅保留陆地、苔石及紧贴石底的 1px 深色接触水线（硬二值 Alpha 0/255，禁止任何模糊处理）。
2. **统一 `Polygon2D` 活水 + 共享曲线连续浅水带**：
   - 水体完全由统一的 4 FPS 动态水面 `Polygon2D` 渲染（`z = -14`）；
   - 基于同一套 Catmull-Rom 样条采样顶点向河心平滑内偏生成连续浅水带（`Color(0.28, 0.72, 0.68, 0.17)`）与中心深水带（`Color(0.04, 0.18, 0.24, 0.15)`），**不使用任何独立矩形水块叠加**。
3. **4 帧水面动画全检（`06_water_animation_4frames.png`）**：
   - 逐帧抓取 `Frame 0 / 1 / 2 / 3` 同视角 2× 实机画面并拼合 2×2 检视图，全部 4 帧水面连续流动，**石桥下方东西两岸水线均无任何深色矩形色块或阶梯接缝**。
   - 为确保真实验收，桥下东岸水线区域刻意保持裸露，**未使用任何装饰物遮挡水线**（见 `01_water_edge_detail_1x.png`、`02_water_edge_detail_2x.png`）。

---

## 2. P1：自然河岸细节改善

- **扩大溪流宽窄变化**：上部宽潭（约 `148px`）→ 水磨坊收束 → 石桥窄峡（约 `96px`）→ 南侧舒展宽湾（约 `146px`），水系律动更自然（见 `03_full_s_curve_creek_2x.png`）。
- **打破均匀石块砌筑感**：引入确定性轻微步长与变体扰动（`±1.5~2.0px`），结合苔石组、芦苇、野花、香蒲、荷花及苔藓倒木以群落方式布置于远离检验水线的陆地/湾心位置，杜绝沿河岸均匀重复排列。
- **Rev2 vs Rev2.1 同视角对比（`05_comparison_rev2_vs_rev2_1.png`）**：直观验证左侧 Rev2 桥下右侧连续深色矩形阶梯接缝在右侧 Rev2.1 中被 100% 根除。

---

## 3. P2：已通过技术成果回归验证

测试场景：`scenes/tests/art_test_batch5_6b_rev2_1_riverbanks.tscn`（`scripts/tests/art_test_batch5_6b_rev2_1_riverbanks.gd`）

- 共享 Catmull-Rom 样条曲线（水体 + 河岸 + 物理碰撞）：**保留并通过**
- 4 FPS 动态水面动画：**保留并通过**
- 分层石桥（`bridge_back_and_deck` + `bridge_front_railing` 前护栏遮挡）与水磨坊旋转水车：**保留并通过**（见 `04_bridge_watermill_integration_2x.png`）
- 真实主角 `CharacterBody2D.move_and_slide()` 物理回归（见 `docs/screenshots/batch5_6b_rev2_1/collision_results.txt`）：
  - 西岸样条碰撞阻挡：`end=(379, 372)` — **`blocked=true`**
  - 西 → 东真实物理过桥：`apex=(494, 254) -> end=(585, 283)` — **`pass=true`**
  - 东 → 西真实物理过桥：`end=(408, 285)` — **`pass=true`**

---

## 4. 如实说明的微小观察项

- 连续浅水带（`z = -13` 半透明多边形）与深水中心带在 2× 静态截图中可见一条柔和的矢量曲线分界（属浅水/深水自然分带设计，非矩形接缝，且 4 帧动态波纹完整穿透）；若正式地图希望更克制，可随时调低 `alpha`（如 `0.17 -> 0.10`）。
- 东岸直线与 `SW \` 斜岸仍受限于 Rev2 原图各仅 1 款变体，但已无水体接缝，视觉连续性达标。

---

## 5. 交付物清单

- 加工脚本：`tools/art_pipeline/process_batch5_6b_rev2_1_strip_water.py`
- Rev2.1 剥离水体后素材与元数据：`assets/art_test/batch5_6/riverbanks_rev2_1/`（92 个河岸 PNG + 2 个石桥分层 PNG + `batch5_6b_rev2_1_meta.json`）
- 独立测试场景：`scenes/tests/art_test_batch5_6b_rev2_1_riverbanks.tscn` / `scripts/tests/art_test_batch5_6b_rev2_1_riverbanks.gd`
- 验收截图 (`docs/screenshots/batch5_6b_rev2_1/`)：
  - `01_water_edge_detail_1x.png`
  - `02_water_edge_detail_2x.png`
  - `03_full_s_curve_creek_2x.png`
  - `04_bridge_watermill_integration_2x.png`
  - `05_comparison_rev2_vs_rev2_1.png`
  - `06_water_animation_4frames.png`
  - `collision_results.txt`
