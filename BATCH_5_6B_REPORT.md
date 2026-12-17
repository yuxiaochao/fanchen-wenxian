# Batch-5.6B — 自然河岸素材加工与独立验收报告

> 范围：仅 Batch-5.6B 自然河岸素材归档、加工、元数据及独立实机测试场景验收。
> 严格遵守约束：**正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`) 与业务逻辑继续冻结，未进入 C4～C7。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，2.0× 整数摄像机倍率，Nearest 采样。

---

## 1. 原始素材检测与加工结果

- **归档路径**：`assets/raw/chatgpt_batch5_6b_riverbanks.png`（源图上传为 `1024×682` JPG，已无损转存为 RGBA PNG；原图保留未覆盖）
- **背景与光晕检测**：
  - 原图无原生透明通道，背景为深黑（`RGB [7, 7, 5]`）并带有一圈暖棕低亮光晕（`RGB 25..46`），左侧含中文分类标签、顶部含标题栏。
  - 加工脚本 `tools/art_pipeline/process_batch5_6b_riverbanks.py` 精确切除标题栏与左侧标签，自动检测全部 **8 行、77 个独立素材**：
    - 非方形岸边/装饰模块（Row 1～5、Row 8）：通过边界漫水填充去除黑底与暖棕光晕，外缘 1px 残留暖暗光晕剥离，水缘 5px 自然透明淡出（保留石岸 100% 锐利），以 **`0.50×` (`1/2`) `Image.NEAREST`** 缩放。
    - 方形过渡与浅水瓦片（Row 6～7）：切除圆角黑边后以 `Image.NEAREST` 缩至 **`32×32`** 标准瓦片尺寸。
- **色调统一**：
  - 将水体像素轻度对齐至 Batch-3 Rev2 碧青水色（`[26, 97, 97]`），草地像素轻度对齐至 Batch-3 Rev2 低饱和草地（`[97, 116, 52]`），保留石块与植被原色。
- **输出**：`assets/art_test/batch5_6/riverbanks/` 共 **77 个 PNG** + `batch5_6b_meta.json`。

| 行 | 类别 | 数量 | 最终尺寸范围 | 说明 |
|---|---|---:|---|---|
| 1 | 直线岸边 (`straight_n_01..06`) | 6 | 61~86 × 29 px | **仅包含北岸（上草下水）** |
| 2 | 45° 斜向岸边 (`diag45_nw_01..11`) | 11 | 29~44 × 29 px | **全部为 `/` 方向 NW 斜岸（左上草、右下水）** |
| 3 | 内弧河岸 (`arc_concave_01..07`) | 7 | 44~68 × 32 px | 凹湾/拱弧岸边 |
| 4 | 外弧河岸 (`arc_convex_01..07`) | 7 | 44~68 × 32 px | 凸岸/半岛弧边 |
| 5 | 河岸转角 (`corner_01..10`) | 10 | 32~41 × 38 px | 含 NW/NE 外角及 SW/SE 内角 |
| 6 | 过渡地块 (`trans_01..12`) | 12 | `32×32` px | 草地 → 泥土 → 鹅卵石 → 浅水 |
| 7 | 浅水与水下石块 (`shallow_01..12`) | 12 | `32×32` px | 浅水底石块、卵石、露出水面溪石 |
| 8 | 水岸装饰 (`prop_01..12`) | 12 | 16~94 × 36 px | 苔石、小瀑布、芦苇、香蒲、野花、荷花、苔藓倒木 |

---

## 2. 独立实机测试与核心发现（如实汇报）

测试场景：`scenes/tests/art_test_batch5_6b_riverbanks.tscn`（`scripts/tests/art_test_batch5_6b_riverbanks.gd`）

### 2.1 通过项
1. **单品美术品质与色调融合（`01_all_modules_1x.png`、`02_all_modules_2x.png`）**：77 个模块均清晰锐利，无黑底/暖晕残留，草地与水色和现有 Rev2 资源高度协调。
2. **北岸直线连续拼接（`03_straight_4dir_and_diag45_2x.png` 上半）**：`straight_n_01..05` 连续 5 段衔接自然，底层 4 FPS 动态水波完整透出。
3. **45° 斜向岸边与平滑转折（`03_straight_4dir_and_diag45_2x.png` 下半）**：原生 `/`（NW）与水平镜像 `\`（NE）斜岸连续拼接效果优秀，且能与直线北岸平滑过渡。
4. **内外弧线、转角与过渡地块（`04_arcs_corners_transitions_2x.png`）**：凹凸弧线与直线衔接顺畅，草地/泥土/浅水过渡条理清晰。
5. **消除阶梯水渠感的技术方案验证（`05_s_curve_creek_bridge_watermill_2x.png`、`06_old_vs_new_creek_comparison_2x.png`）**：
   - **重要工程发现**：Batch-5.6B 的斜岸与弧岸为窄条状岸边贴片（非满格草地遮罩瓦片），若直接叠在 `32×32` 方形水格之上，方形水角会从斜岸背面露出来。
   - 改用 Godot **`Polygon2D` + 4 FPS 循环平铺动态水贴图** 作为底层活水，再将 Batch-5.6B 斜岸/弧岸沿多边形边缘布设后，**彻底消除了 32×32 阶梯直角与方形水角外露**，保留完整 4 FPS 水面动画，且与石桥、水磨坊旋转水车自然融合。
6. **真实主角碰撞（`collision_results.txt`）**：
   - 西岸向东撞击 5.6B 斜岸：`start=(1600, 300) -> end=(1659, 300)` — **阻挡入水通过 (`true`)**
   - 沿石桥从西岸走向东岸：`start=(1680, 236) -> end=(1859, 236)` — **石桥通行通过 (`true`)**

### 2.2 尚未通过 / 明确缺失的方向（如实列出，未强行判定通过）

由于青石村灵溪为**南北走向**，本次实机测试暴露出以下**方向性缺失**，若不补齐则无法用 Batch-5.6B 完整包裹整条灵溪的东/西/南三侧：

1. **缺失西岸（左草右水）、东岸（右草左水）、南岸（下草上水）直线河岸**：
   - 原图 Row 1 的 6 条直线河岸全部为**北岸（上草下水）**。
   - 如 `03_straight_4dir_and_diag45_2x.png` 与 `06_old_vs_new_creek_comparison_2x.png` 右侧中段所示：溪流竖直走向的东/西直岸段落目前无对应素材覆盖，导致水面多边形侧边直接裸露接草地。
2. **缺失朝南斜向 45° 河岸（`SW \` 左下草右上水、`SE /` 右下草左上水）**：
   - 原图 Row 2 全部 11 个斜岸均为 `NW /`（左上草右下水），水平翻转仅能合理派生 `NE \`（右上草左下水），**不可垂直翻转**（会导致石壁透视上下颠倒）。
   - 在 `05` 与 `06` 的下段东岸与上段西岸，暂借 `NW/NE` 斜岸时石壁朝向略显别扭，需要原生朝南斜岸补齐。
3. **源图为 JPG 格式**：部分细碎水花/草叶边缘存在轻微 JPG 压缩噪点，建议后续补充批次优先提供无损 PNG（最好为原生透明 RGBA）。

---

## 3. 建议 ChatGPT 补充的缺失河岸清单（Batch-5.6B Rev2）

| 缺失素材 | 方向定义 | 用途 | 优先级 |
|---|---|---|---|
| **西岸直线河岸（2~3 种变体）** | 左草右水，石壁朝右 | 南北向灵溪西侧直岸 | **P0** |
| **东岸直线河岸（2~3 种变体）** | 右草左水，石壁朝左 | 南北向灵溪东侧直岸 | **P0** |
| **南岸直线河岸（2~3 种变体）** | 下草上水，草坡/浅石缘朝上 | 池塘/河湾南侧封口 | **P0** |
| **SW (`\`) 与 SE (`/`) 朝南 45° 斜岸（各 2~3 种）** | 左下草右上水 / 右下草左上水 | S 形灵溪反向河湾内/外岸 | **P0** |

---

## 4. 交付物清单

- 原始素材：`assets/raw/chatgpt_batch5_6b_riverbanks.png`
- 加工素材与元数据：`assets/art_test/batch5_6/riverbanks/`（77 PNG + `batch5_6b_meta.json`）
- 加工脚本：`tools/art_pipeline/process_batch5_6b_riverbanks.py`
- 独立测试场景：`scenes/tests/art_test_batch5_6b_riverbanks.tscn` / `scripts/tests/art_test_batch5_6b_riverbanks.gd`
- 验收截图 (`docs/screenshots/batch5_6b/`)：
  - `01_all_modules_1x.png`
  - `02_all_modules_2x.png`
  - `03_straight_4dir_and_diag45_2x.png`
  - `04_arcs_corners_transitions_2x.png`
  - `05_s_curve_creek_bridge_watermill_2x.png`
  - `06_old_vs_new_creek_comparison_2x.png`
  - `collision_results.txt`
