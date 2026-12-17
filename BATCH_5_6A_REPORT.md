# Batch-5.6A — 围栏素材处理与独立验收报告

> 范围：仅 Batch-5.6A 围栏素材归档、切割清理、元数据及独立测试场景验收。
> 严格遵守约束：**未修改正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet、正式地图构建脚本或任何业务逻辑，未进入 C4～C7。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，Nearest 采样。

---

## 1. 原始图片质量与背景检测结果

- **归档路径**：`assets/raw/chatgpt_batch5_6a_fences.png`（原样无损保留，未覆盖）
- **格式与分辨率**：原生 RGBA PNG，`1024×512`
- **Alpha 通道实测**：
  - 共 256 个 Alpha 灰阶，并非纯白底伪透明。
  - 完全透明像素（`alpha == 0`）：`62.86%`。
  - 半透明过渡像素（`0 < alpha < 200`）：`15.85%`（共 `83,079` 像素）。
- **边缘杂色实测**：
  - 半透明光晕中检出偏红杂色像素 `44,876` 个、偏黄杂色像素 `8,019` 个。
  - 加工脚本 `tools/art_pipeline/process_batch5_6a_fences.py` 对 `alpha < 128` 清零、`alpha >= 128` 二值化，并在原图分辨率下执行 3 轮外缘红/黄/粉杂色像素剥离，随后使用 `Image.NEAREST` 按 `0.41×` 缩放至与青石村 32×32 瓦片及 42px 主角匹配的像素精度。
  - **清理结果**：最终 34 个独立 PNG 在 1× 与 2× 实机渲染中（`01_all_modules_1x.png`、`02_all_modules_2x.png`）边缘锐利，未见明显红/黄/灰雾残留。

---

## 2. 提取素材数量、尺寸与拼接步长

共从原图实际连通域提取 **34 个独立 PNG**，全部输出至 `assets/art_test/batch5_6/fences/`，元数据登记于 `assets/art_test/batch5_6/fences/batch5_6a_meta.json`：

| 类别 | 数量 | 代表素材与最终尺寸 (px) | 实测重复步长 | 拼接结论 |
|---|---:|---|---|---|
| 东西向连续围栏 (`ew_segment`) | 5 | `fence_h_long_a` (76×29)、`fence_h_long_b` (56×30)、`fence_h_short` (48×36)、`fence_u_short` (38×30)、`fence_low_short` (36×26) | `64` / `45` / `37` / `28` / `29` px | **通过**（`03_horizontal_connection_2x.png` 连续 6 段无缝衔接） |
| 独立连接柱 (`post`) | 10 | `post_a` (12×32)、`post_stone_a~e` (12~14×32~34)、`post_tall_a/b` (10×34~36)、`post_short_a/b` (10×31) | 单柱无横向步长 | 仅可作为独立立柱或端柱使用，**不可冒充南北向围栏** |
| 围栏端头/短接 (`end`) | 6 | `fence_h_end_open_r/l` (38×29/28)、`fence_turn_stub_r_a/b/c` (16~28×35~36)、`fence_turn_stub_l` (19×31) | 无 | 仅横向端头可用；短桩不能拼出连续纵向围栏 |
| 转角 (`corner`) | 4 | `corner_l_a` (26×30)、`corner_l_b` (31×30)、`corner_l_c` (25×30)、`corner_l_d` (33×29) | 无 | **未通过四向转角闭环**（见第 4 节） |
| T 形 / 十字件 (`tee` / `cross`) | 3 | `tee_down` (39×32)、`cross_a` (32×30)、`cross_b` (31×31) | 无 | 单体清晰，但缺少对应南北向直段无法实测纵向接入 |
| 木门与入口 (`gate` / `gate_part`) | 6 | `gate_thatched_fenced` (97×51)、`gate_crossbrace` (46×37)、`gate_open_frame` (48×44)、`gate_plank_door` (37×27)、`gate_post_pair_l/r` (15~16×31~32) | 门宽 35~49 px | **仅正面（南北朝向）入口可用**，缺少东/西侧向门框 |

---

## 3. 是否获得真正可连续拼接的南北向围栏？

**结论：否（缺失）。**

- 经逐一核对原图 34 个连通域，`chatgpt_batch5_6a_fences.png` 中**不存在**真正用于 3/4 俯视角的南北向连续围栏段（即上下两根立柱之间由纵深透视横杆连接、可沿 Y 轴连续拼接的模块）。
- 原图第二行右侧为单根立柱，第二行中段（`fence_turn_stub_r_a/b/c`）与第四行（`gate_post_pair_l/r`）均为横向短桩。
- 如 `04_vertical_connection_2x.png` 实测所示：
  - 堆叠立柱（`post_tall_a`）仅形成一排孤立木桩；
  - 堆叠 `stub_r_c` 或 `post_pair` 形成向右侧伸出的断裂梳齿；
  - 旧 Batch-5.5C 的 `farm_fence_v_seg` 为斜向短段，纵向排列时完全断开。
- 严守要求：**未通过旋转 90° 伪造纵向围栏，也未将单柱/短桩标注为通过测试的南北向围栏。**

---

## 4. 发现的视觉与拼接缺陷（如实列出）

1. **四向转角无法闭环（`05_four_corners_2x.png`）**：4 个转角模块（`corner_l_a~d`）均为单向偏置或短横杆形态，缺少明确对应的 **西北 / 东北 / 西南 / 东南** 四种 90° 俯视转角，与东西向长围栏衔接时会出现立柱重影或横杆高度错位。
2. **东侧入口朝向冲突（`06_closed_farmland_2x.png`）**：测试中将 `gate_open_frame` 放在 7×6 农田东侧，但该门框是正面朝南的横向门框，放在东侧围栏上时两侧门柱横跨农田边界，透视朝向错误。
3. **新旧围栏混用存在明显色差与风格断层（`08_old_vs_new_fences_2x.png`）**：
   - Batch-5.6A 木材色调偏暖橙高饱和、轮廓清晰；
   - 旧 Batch-5.5C 围栏色调偏灰白低饱和，且带有灰白残留外框；
   - 旧 Batch-4 `fence_wood_v3` 色调明显偏暗褐且黑色描边粗重。
   - 结论：**不可将 Batch-5.6A 与旧 5.5C/Batch-4 首尾混拼**，正式入图时应整套使用 Batch-5.6A（补齐纵向段后）全面替换旧围栏。
4. **农田东西两侧仍为占位立柱堆叠**：`06_closed_farmland_2x.png` 中为了完成物理碰撞与围合测试，东西两侧临时使用立柱堆叠并已在画面文字中明确标注“非真正南北向围栏”，不作为正式通过标准。

---

## 5. 农田围合、主角比例、碰撞与 Y-Sort 测试结果

测试场景：`scenes/tests/art_test_batch5_6a_fences.tscn`（`scripts/tests/art_test_batch5_6a_fences.gd`）

- **真实物理移动碰撞测试**（使用 Batch-2B 主角林凡 `CharacterBody2D.move_and_slide()`，日志见 `docs/screenshots/batch5_6a/collision_results.txt`）：
  - 北侧围栏阻挡（从内向北走）：`start=(1592, 596) -> end=(1592, 507)` — **通过 (`true`)**
  - 南侧围栏阻挡（从内向南走）：`start=(1592, 596) -> end=(1592, 689)` — **通过 (`true`)**
  - 东侧入口通行（向东穿过门洞）：`start=(1630, 612) -> end=(1749, 612)` — **通过 (`true`)**
  - 东侧上段立柱阻挡（向东走）：`start=(1630, 540) -> end=(1697, 540)` — **通过 (`true`)**
  - 西侧立柱堆叠阻挡（向西走）：`start=(1592, 596) -> end=(1487, 596)` — **通过 (`true`)**
- **主角比例与 Y-Sort 遮挡（`07_player_scale_and_occlusion_2x.png`）**：
  - 林凡实际身高 `42px` vs Batch-5.6A 围栏高度 `29~36px`，比例协调（约至主角胸腹高度）。
  - 主角站在北侧围栏后方时下半身被围栏正确遮挡；站在南侧围栏前方时完整遮挡围栏，Y-Sort 锚点准确。

---

## 6. 需要 ChatGPT 重新制作的缺失素材清单

为实现青石村农田与庭院真正的四向无缝围合，请 ChatGPT 按 **与本次 Batch-5.6A 相同的暖木色调、像素密度、3/4 俯视角及原生透明 RGBA PNG** 补充以下模块：

| 缺失素材 | 用途 | 关键要求 |
|---|---|---|
| **南北向连续围栏段（至少 2 种变体）** | 农田/庭院东西两侧纵向围合 | 上下立柱位于同一 X 轴、中间以纵深透视双横杆（厚度约 4~6px）连接，支持沿 Y 轴以固定步长（建议 32px 或 48px）无缝拼接 |
| **标准四向 90° 转角（NW / NE / SW / SE）** | 衔接东西向长围栏与南北向围栏 | 明确区分左上、右上、左下、右下 4 个方向，横杆高度与东西向 `fence_h_long_a` 对齐，纵向接口与南北向围栏段对齐 |
| **东/西侧向木门与开放式入口** | 农田东侧或西侧入口 | 侧视 3/4 透视（门洞朝向左右而非正南），可与南北向围栏上下无缝衔接 |
| **其余三方向 T 形连接件（上/左/右）** | 田块内部分隔 | 可选，用于将大块农田分隔为多块小菜畦 |

---

## 7. 交付截图清单 (`docs/screenshots/batch5_6a/`)

- `01_all_modules_1x.png`
- `02_all_modules_2x.png`
- `03_horizontal_connection_2x.png`
- `04_vertical_connection_2x.png`
- `05_four_corners_2x.png`
- `06_closed_farmland_2x.png`
- `07_player_scale_and_occlusion_2x.png`
- `08_old_vs_new_fences_2x.png`
- `collision_results.txt`
