# Batch-5.6B Rev2 — 四方向自然河岸与石桥分层独立验收报告

> 范围：Batch-5.6B Rev2 独立归档、硬二值去背加工、共享样条曲线河道验证、石桥分层遮挡专项修复及 13 秒真实物理过桥录像。
> 严格遵守约束：
> - **完整保留 Batch-5.6B Rev1 全部文件、截图与报告（零覆盖）。**
> - **正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`) 与业务逻辑继续冻结，未进入 C4～C7。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，2.0× 整数倍率，Nearest 采样。

---

## 1. 原始素材检查与硬二值加工

- **归档路径**：`assets/raw/chatgpt_batch5_6b_rev2_riverbanks.png`（上传原图为 `1024×682` JPEG RGB，无原生 Alpha 通道，背景为纯黑 `#000000` 及外缘约 4.34% 低亮暗压缩杂边；已无损转存为 PNG）。
- **加工约束落实**（`tools/art_pipeline/process_batch5_6b_rev2_riverbanks.py`）：
  - 全程采用**硬二值透明通道（`alpha = 0` 或 `255`）**，**零模糊、零双线性插值、零大范围半透明羽化**。
  - 全程使用 `Image.NEAREST` 缩放（自由形状河岸与装饰 `0.50×`，Row 6～7 方形过渡/浅水瓦片 `32×32`）。
  - 共提取 **92 个独立河岸模块**至 `assets/art_test/batch5_6/riverbanks_rev2/` 并生成 `batch5_6b_rev2_meta.json`。
- **实测方向完整度**：
  - **Row 1 直线河岸（四方向齐全，16 件）**：北岸 `straight_n_01..06`（6 款）、南岸 `straight_s_01..06`（6 款）、西岸 `straight_w_01..03`（3 款，含 1-10）、东岸 `straight_e_01`（1 款，1-9）。
  - **Row 2 45° 斜向河岸（四方向齐全，12 件）**：`NW /`（5 款）、`NE \`（3 款）、`SW \`（1 款）、`SE /`（3 款）。
  - **Row 3～8**：内弧 7 件、外弧 7 件、90° 转角 10 件、过渡地块 12 件（32×32）、水下石块 12 件（32×32）、岸边装饰 16 件。

---

## 2. 共享样条曲线河岸架构与连续性验证

测试场景：`scenes/tests/art_test_batch5_6b_rev2_riverbanks.tscn`（`scripts/tests/art_test_batch5_6b_rev2_riverbanks.gd`）

1. **单一真源轮廓数据**：
   - 使用 **Catmull-Rom 三次样条曲线** 对东西两岸控制点进行高密度平滑采样，生成同一套曲线顶点序列，同步驱动：
     1. 底层 **4 FPS 动态水体 `Polygon2D`**（循环平铺 `qingshi_water_anim_4f.png`）；
     2. 沿曲线切线方向自动匹配放置的 **Rev2 四向直岸 + 四向 45° 斜岸连续贴片链**；
     3. 共享同一批顶点生成的 **`SegmentShape2D` 物理河岸碰撞边界**（仅在石桥桥面通道留出通行缺口）。
2. **各项截图验证结论**：
   - `03_straight_4dir_2x.png`：北/南/西/东四方向直线河岸 + 90° 转角完整围合活水池塘，**通过**。
   - `04_diagonal_4dir_2x.png`：NW / NE / SW / SE 四方向原生 45° 斜岸完整围合菱形水潭（零垂直翻转），**通过**。
   - `05_continuous_bank_transitions_2x.png`：直岸 ↔ 凹弧 ↔ 凸弧 ↔ 东岸转角连续衔接，草/泥/浅水过渡条理清晰，**通过**。
   - `06_s_curve_creek_2x.png`、`08_watermill_integration_2x.png`、`09_comparison_rev1_vs_rev2_2x.png`：相比 Rev1，彻底消除了裸露水体边缘、多边形折角、贴片漂浮感与阶梯水渠感，水磨坊旋转水车与 4 FPS 动态溪水自然融合。

---

## 3. 石桥专项修复与真实物理验证

- **石桥分层拆分**（只读读取 Batch-4 `stone_bridge_v3.png`，未改动原文件）：
  - `bridge_back_and_deck.png`（底层桥拱与可通行石阶桥面，`z = -5`）；
  - `bridge_front_railing.png`（按实测 6 根前石柱与扶手顶缘像素折线精准切出的前侧护栏，放入 `YSortObjects` 且锚点位于桥面拱顶南侧）。
- **桥面定位与前后遮挡（`07_bridge_player_occlusion_2x.png`）**：
  - 实测拱桥石面中心线 `y_local = -15 -> -47 -> -16`，主角脚底踩在真实石阶与拱顶之上，前侧石护栏自然遮挡主角脚部与小腿，**彻底根除“站在桥洞前水面上”的视觉错误**。
- **真实物理 `CharacterBody2D.move_and_slide()` 移动测试**（详见 `docs/screenshots/batch5_6b_rev2/collision_results.txt`）：
  - 西岸向东撞击样条河岸：`start=(1620,330) -> end=(1664, 330)` — **阻挡入水 (`blocked=true`)**
  - 西 → 东真实物理沿桥坡过桥：`apex=(1772, 214) -> end=(1863, 244)` — **通过 (`pass=true`)**
  - 东 → 西真实物理过桥返回：`end=(1684, 245)` — **通过 (`pass=true`)**
- **13 秒真实物理实机录像**：`docs/screenshots/batch5_6b_rev2/10_bridge_and_creek_walk_13s.mp4`（195 帧 @ 15 FPS，1280×720，5.8 MB），全程通过 `player.velocity` + `move_and_slide()` 驱动，未使用脚本直接设置坐标，完整展示沿西岸行走碰撞、西→东过桥（前护栏遮挡）、东→西折返过桥及水磨坊水车/活水动画。

---

## 4. 如实记录的遗留小问题

1. **河岸内侧静态水边接缝**：因严格执行硬二值 Alpha（禁用大范围半透明羽化），河岸贴片自带的 `4~8px` 静态水缘与底层 4 FPS 动态水体交界处近看仍可见轻微的直线色阶切边（如 `06_s_curve_creek_2x.png` 右下侧水缘与 `03_straight_4dir_2x.png` 南岸内侧）。后续若河岸素材内侧水缘改用无损透明 PNG 渐变或缩短至 1~2px 岸影，可进一步提升融合度。
2. **部分方向变体数量较少**：Row 1 东岸直线仅 1 款（`straight_e_01`，原图 1-10 实为左草右水的西岸），Row 2 `SW \` 斜岸仅 1 款（`diag45_sw_01`），功能完整但在长段重复时多样性略低。
3. **源图为 JPEG**：少量外缘仍有极轻微 JPG 块状压缩痕迹，建议后续批次继续优先提供无损 PNG。

---

## 5. 交付物清单

- 原始素材：`assets/raw/chatgpt_batch5_6b_rev2_riverbanks.png`
- 加工素材与元数据：`assets/art_test/batch5_6/riverbanks_rev2/`（92 个河岸 PNG + 2 个石桥分层 PNG + `batch5_6b_rev2_meta.json`）
- 加工脚本：`tools/art_pipeline/process_batch5_6b_rev2_riverbanks.py`
- 独立测试场景：`scenes/tests/art_test_batch5_6b_rev2_riverbanks.tscn` / `scripts/tests/art_test_batch5_6b_rev2_riverbanks.gd`
- 验收截图与 13 秒实机录像 (`docs/screenshots/batch5_6b_rev2/`)：
  - `01_all_modules_1x.png`
  - `02_all_modules_2x.png`
  - `03_straight_4dir_2x.png`
  - `04_diagonal_4dir_2x.png`
  - `05_continuous_bank_transitions_2x.png`
  - `06_s_curve_creek_2x.png`
  - `07_bridge_player_occlusion_2x.png`
  - `08_watermill_integration_2x.png`
  - `09_comparison_rev1_vs_rev2_2x.png`
  - `10_bridge_and_creek_walk_13s.mp4`
  - `collision_results.txt`
