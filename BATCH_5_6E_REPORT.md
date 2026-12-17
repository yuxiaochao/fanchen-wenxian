# Batch-5.6E 南部植被与环境（Southern Flora）加工与独立验收报告

## 1. 原始素材归档与完整性校验

- **归档路径**：`assets/raw/chatgpt_batch5_6e_southern_flora.png`（原样无损归档，未覆盖任何历史批次）
- **分辨率与色彩模式**：`1536×1024 RGBA`（与 `manifest.json` 100% 一致）
- **SHA-256 校验**：`13ddc23503ba6962fceaba87c5e4a5219124c9c67e34cd9f62f204c3631498b3`（**MATCH = True**）
- **Alpha 通道核查**：原生透明底 RGBA，边缘存在轻度半透明羽化过渡像素；加工管线使用 `alpha >= 150` 二值阈值 + `Image.NEAREST` 整数最近邻缩放，严禁双线性插值与半透明光晕残留。

---

## 2. 素材提取方法与 12 项成品规格

加工脚本：`tools/art_pipeline/process_batch5_6e_southern_flora.py`  
元数据清单：`assets/art_test/batch5_6/southern_flora/batch5_6e_meta.json`

### 2.1 `camphor` 与 `oak` 树冠重叠防串色处理

原图中 `camphor`（`x=9..354`）与 `oak`（`x=341..807`）外接矩形在 `x=341..354` 区间存在轻微重叠。加工管线没有采用矩形盲切，而是基于 `alpha >= 150` 提取 12 个主干 8-连通域作为种子掩膜，并对离散细枝/花蕾/叶尖（`area >= 4`）使用欧氏距离变换（`dist <= 32px`）归属至最近主掩膜，确保 `camphor` 与 `oak` 零串色、零裁断。

### 2.2 12 项独立成品规格表

| ID | 类别 | 原图掩膜范围 (`xyxy`) | 缩放系数 | 成品尺寸 (px) | 脚底锚点 (`anchor_px`) | 是否阻挡 | 碰撞盒 (px) | NEAREST 后离散碎像素 (`detached_ccs`) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `camphor` | tree | `[9, 10, 354, 441]` | 0.3202 | `110×138` | `(51, 135)` | 是（仅树干） | `20×10` | 0 |
| `oak` | tree | `[341, 56, 807, 441]` | 0.3195 | `149×123` | `(74, 120)` | 是（仅树干） | `22×10` | 0 |
| `elm` | tree | `[827, 11, 1184, 441]` | 0.3209 | `115×138` | `(35, 135)` | 是（仅树干） | `16×9` | 1（原生外缘单叶尖） |
| `persimmon` | tree | `[1213, 123, 1523, 441]` | 0.3208 | `99×102` | `(38, 99)` | 是（仅树干） | `14×8` | 0 |
| `sapling` | tree | `[65, 485, 273, 753]` | 0.3209 | `67×86` | `(33, 83)` | 是（仅树干） | `10×6` | 0 |
| `tea_shrub` | shrub | `[387, 541, 664, 743]` | 0.2376 | `66×48` | `(31, 45)` | 是（中心小碰撞） | `22×10` | 0 |
| `hedge` | shrub | `[720, 510, 1187, 745]` | 0.2383 | `111×56` | `(54, 53)` | 是（中心碰撞） | `56×12` | 0 |
| `bamboo` | tree | `[1233, 466, 1474, 751]` | 0.3193 | `77×91` | `(33, 88)` | 是（竹丛基座） | `16×8` | 1（顶部竹叶尖） |
| `moss_log` | prop | `[33, 834, 337, 978]` | 0.2083 | `63×30` | `(21, 27)` | 是（倒木主体） | `40×10` | 0 |
| `fern_rocks` | rock | `[387, 821, 719, 981]` | 0.2125 | `71×34` | `(40, 31)` | 是（岩石主体） | `34×12` | 0 |
| `daisies` | grass | `[796, 849, 1112, 978]` | 0.1318 | `42×17` | `(21, 15)` | **否（可自由踩踏）** | `0×0` | 8（独立小白花朵） |
| `seed_grass` | grass | `[1208, 820, 1496, 978]` | 0.1392 | `40×22` | `(19, 20)` | **否（可自由踩踏）** | `0×0` | 10（独立草穗尖端） |

> **如实说明（离散连通域）**：`daisies`（8）与 `seed_grass`（10）在 NEAREST 缩放后存在若干 1–3px 独立像素块，对应原画中的分散花蕾与细长草穗尖端；`elm`（1）与 `bamboo`（1）各有 1 处极细叶尖。在深/浅双背景边缘核查图（`01` / `02`）中均呈现为干净锐利的植物轮廓，无灰白光晕或背景杂色。

---

## 3. 碰撞策略声明

严格遵循 `Gemini_README.md` 约定：
- **树木与竹丛**（`camphor` / `oak` / `elm` / `persimmon` / `sapling` / `bamboo`）：仅树干/基座底部设置小型 `RectangleShape2D` 碰撞盒，**树冠绝不阻挡玩家**，确保玩家可顺畅绕行树冠后方并触发 Y-Sort 遮挡。
- **地面低矮植被**（`daisies` / `seed_grass`）：**完全无碰撞**（`blocks_movement = false`），置于地表装饰层（`z_index = -4`），始终位于角色脚底下方。
- **灌木与硬质环境物**：`tea_shrub`（`22×10`）、`hedge`（`56×12`）、`moss_log`（`40×10`）、`fern_rocks`（`34×12`）均显式配置中心阻挡碰撞盒，防止角色穿模穿过灌木丛、岩石或倒木。

---

## 4. 独立实机场景验收与真实物理测试

测试场景：`scenes/tests/art_test_batch5_6e_southern_flora.tscn`  
测试脚本：`scripts/tests/art_test_batch5_6e_southern_flora.gd`  
运行环境：Godot 4.3 Stable（OpenGL 3.3 Compatibility / AMD Radeon RX 6750 GRE 12GB），1280×720，Nearest 采样，2.0× 整数摄像机倍率（全景图为 1.0×）。

### 4.1 6 项真实 `CharacterBody2D.move_and_slide()` 物理测试结果

完整日志：`docs/screenshots/batch5_6e/collision_results.txt`

| 测试项 | 起点 | 终点 | 结论 | 验证内容 |
| --- | --- | --- | --- | --- |
| `TEST1_TREE_TRUNK_BLOCK` | `(604, 268)` | `(604, 257)` | **PASS** | 向上行走被 `oak` 树干碰撞盒准确阻挡，无法穿树干 |
| `TEST2_BEHIND_CANOPY_PASS` | `(552, 218)` | `(654, 218)` | **PASS** | 从 `oak` 树冠后方水平穿行完全通畅，无树冠误碰撞 |
| `TEST3_GROUND_COVER_ZERO_COLLISION` | `(482, 354)` | `(589, 367)` | **PASS** | 直接踩踏穿越 `daisies` 与 `seed_grass`，零误碰撞 |
| `TEST4A_CREEK_BANK_WALK` | `(920, 260)` | `(920, 332)` | **PASS** | 沿东南溪流西岸正常步行通畅 |
| `TEST4B_CREEK_WATERLINE_BLOCK` | `(922, 300)` | `(948, 300)` | **PASS** | 向右迈入溪水被冻结的 Batch-5.6B Rev2.1 共享样条水线准确阻挡 |
| `TEST5_FARMLAND_ENTRANCE_PASS` | `(362, 268)` | `(269, 268)` | **PASS** | 从东侧开放入口无阻碍步入 7×6 农田内部，柿树与围栏不堵门 |

### 4.2 交付截图与实机录像清单（`docs/screenshots/batch5_6e/`）

1. `01_edge_check_light_dark_1x.png` — 全部 12 项素材深/浅双背景边缘检查（1×）
2. `02_edge_check_light_dark_2x.png` — 全部 12 项素材深/浅双背景边缘检查（2×，逐项核查零灰边、零光晕、零串色）
3. `03_sw_farmland_persimmon_2x.png` — 西南农田边缘：冻结 Batch-5.6A 围栏 + 小型柿树林 + 东侧开放入口（2×）
4. `04_south_broadleaf_woodland_2x.png` — 南部阔叶林：疏密层次 + 冻结 Batch-5.6C Rev2.1 像素侵蚀林间草径（2×）
5. `05_se_creek_bend_flora_2x.png` — 东南溪弯：冻结 Batch-5.6B Rev2.1 4 FPS 动态溪流与清晰暴露水线 + 竹丛/蕨石/倒木（2×）
6. `06_southern_panorama_1x.png` — 南部植被西→中→东连续全景 + 东北角冻结 Batch-5.6D 山脚与茶灌点缀（1×）
7. `07_ysort_front_back_occlusion_2x.png` — 树前（`camphor` 根前完整可见）vs 树后（`oak` 冠后自然遮挡上半身）同屏 Y-Sort 对比（2×）
8. `08_tree_front_to_back_walk_6s.mp4` — **5.87 秒（88 帧 @ 15 FPS，1280×720）真实 `move_and_slide()` 绕树前→树后→树前连续行走实机录像**

---

## 5. 承接说明：Batch-5.6D Rev3 正式组装备忘

已记录 ChatGPT 在 Batch-5.6D（8.5/10 验收冻结）中提出的 5 项说明，无需返工山体素材，将于正式青石村 Rev3 拼装阶段直接落实：
1. 仓库内 Batch-5.6D 原图为 `1024×512`（相较外部原件 `1774×887`），后续正式地图按已冻结的 `assets/art_test/batch5_6/mountain_ridges/` 9 项成品原尺寸组装；
2. 上层山脊两端外露切口通过地形边界或松竹植被自然收边；
3. 高台/山脊边缘树木根部严格内缩，避免悬空压岩面；
4. 石阶底部泥土参道与石阶中线精确对齐，消除横向偏移；
5. 石阶底部与顶部通道斜向切入碰撞导轨同步留足通行余量。

---

## 6. 冻结边界确认

本轮仅新增 Batch-5.6E 专属归档、素材、加工脚本、独立测试场景、截图录像及本报告。以下内容保持 **100% 冻结未修改**：
- 正式青石村地图 `scenes/world/maps/qingshi_village.tscn`
- 正式 TileSet 与正式构建脚本 `tools/build_qingshi_village_scene.gd`
- 所有既有玩法业务逻辑与存档系统
- 所有已冻结历史批次（Batch-5.6A / 5.6B Rev2.1 / 5.6C Rev2.1 / 5.6D）

本批次完成后立即暂停，等待 ChatGPT 独立验收。
