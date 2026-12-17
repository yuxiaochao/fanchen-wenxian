# 青石村 Rev3 首个可走动整村预览验收报告

## 1. 基线、分支与冻结边界核查

- **基线 Commit**：`3a4e506c91dac4bd97dc81e83b7119fc36b320de`（`main`，Batch-5.6A～E 全部冻结基线）
- **独立预览分支**：`rev3/qingshi-preview`（**未合并、未推送 `main`**）
- **世界规格**：`1600×1024` 世界像素（`50×32` 格，32 px 基准）、2.0× 整数摄像机倍率、Nearest 采样、脚底 Y-Sort
- **真实角色控制器配置**：严格沿用项目 `PlayerController` 物理参数（`CharacterBody2D`，`CircleShape2D radius = 9.5`，`collision_layer = 2`，`collision_mask = 1`，`BASE_MOVE_SPEED = 132.0 px/s`），预览场景不调用任何会触发正式切场、进度写入或剧情的逻辑。
- **冻结路径零改动核查**：`git diff --name-only 3a4e506..HEAD` 仅包含以下新增预览文件，正式青石村地图（`scenes/world/maps/qingshi_village.tscn`）、正式 TileSet、Rev2 构建脚本（`tools/build_qingshi_village_scene.gd`）、玩法/存档代码及 Batch-5.6A～E 全部历史素材 **0 行改动**：
  - `scenes/tests/qingshi_rev3_preview.tscn`
  - `scripts/tests/qingshi_rev3_preview.gd`
  - `docs/screenshots/qingshi_rev3_preview/*`（碰撞叠图、整图、七区 2× 截图、前后对比图、连续试玩录像、物理测试日志）
  - `QINGSHI_REV3_PREVIEW_REPORT.md`

### Godot 4.3 启动命令

```powershell
# 交互式自由走动预览（WASD / 方向键）
Godot_v4.3-stable_win64_console.exe --path . --resolution 1280x720 res://scenes/tests/qingshi_rev3_preview.tscn

# 灰盒碰撞叠图与 18 项真实物理预检
Godot_v4.3-stable_win64_console.exe --path . --audio-driver Dummy --resolution 1280x720 res://scenes/tests/qingshi_rev3_preview.tscn -- --greybox-check

# 1600x1024 整图 + 七区 2x 实机截图 + 18 项真实物理测试
Godot_v4.3-stable_win64_console.exe --path . --audio-driver Dummy --resolution 1280x720 res://scenes/tests/qingshi_rev3_preview.tscn -- --capture-rev3

# 1:1 实际游戏时间连续试玩录像与真实 PlayerController 补测（西村口 -> 广场 -> 水磨坊前坪 -> 回桥引道 -> 过桥 -> 古祠）
Godot_v4.3-stable_win64_console.exe --path . --audio-driver Dummy --resolution 1280x720 res://scenes/tests/qingshi_rev3_preview.tscn -- --supplement-verify --video-dir <temp_dir>
```

---

## 2. 固定锚点、门前目标与灰盒微调记录

### 2.1 八栋建筑（100% 保留固定锚点，零移位）

| 建筑节点 | 固定锚点 | 碰撞矩形（局部 `xywh`） | 门前目标 | 真实抵达实测坐标 | 状态 |
| --- | --- | --- | --- | --- | --- |
| `PlayerHouse` | `(240, 312)` | `[-84, -64, 168, 58]` | `(254, 318)` | `(257, 321)` | **PASS** |
| `GeneralStore` | `(248, 496)` | `[-82, -74, 164, 68]` | `(258, 502)` | `(256, 506)` | **PASS** |
| `MedicalHall` | `(500, 360)` | `[-84, -72, 168, 66]` | `(500, 366)` | `(500, 372)` | **PASS** |
| `ElderHouse` | `(848, 326)` | `[-116, -68, 232, 62]` | `(848, 344)` | `(847, 349)` | **PASS** |
| `Blacksmith` | `(624, 720)` | `[-114, -68, 228, 62]` | `(602, 726)` | `(601, 730)` | **PASS** |
| `Watermill` | `(958, 488)` | `[-106, -72, 212, 66]` | `(932, 496)` | `(931, 500)` | **PASS** |
| `VillagerHouseAhu` | `(1344, 524)` | `[-74, -58, 148, 52]` | `(1344, 542)` | `(1343, 546)` | **PASS** |
| `AncientShrine` | `(1372, 204)` | `[-90, -64, 180, 58]` | `(1372, 220)` | `(1372, 225)` | **PASS** |

### 2.2 关键通道与灰盒预检微调坐标表

遵循蓝图「保留建筑锚点 → 微调小道具/局部对齐」原则，灰盒首跑即定位并修正以下坐标偏移：

| 项目 | 蓝图参考 / 初版坐标 | 实际施工坐标 | 调整原因 |
| --- | --- | --- | --- |
| 石桥美术锚点 (`BRIDGE_POS`) | 旧美术锚点 `(1072, 594)` | `(1072, 610)` | 使桥面实测西/东落脚点 `(998, 595)` / `(1146, 594)` 与 R2 控制点 `(984, 594)` / `(1152, 594)` 精确对齐；护栏导轨按 `radius=9.5` 设为 `±13px`（净宽 26 px） |
| `WestVillageGate`（西村口牌坊） | `(96, 540)` 单中块碰撞 | `(96, 524)` 双柱碰撞（`±34, -4`） | 消除门楼双柱挡住东西向 R1 主路（初跑卡在 `x=146`），保留真实门楼双柱碰撞且主路畅通 |
| `VillageStele`（古树石碑） | `(748, 462)` | `(772, 464)` | 初跑绕古树一周在 `x=752` 擦碰石碑；东移 24 px 后绕树动线完全通畅 |
| `PlazaStoneTable`（广场石桌） | `(796, 560)` | `(804, 588)` | 南移避开 R2 桥向主路轴线 |
| `JarsAhu`（阿虎陶罐） | `(1238, 532)` | `(1272, 526)` | 初跑沿 R7 北上古祠在 `(1248, 542)` 撞罐；贴近民居西墙后 R7 畅通 |
| `FirewoodSmith`（铁匠铺柴堆） | `(756, 722)` | `(516, 728)` | 初跑沿 R5 前往南林被铁匠铺东侧柴堆阻挡；移至铁匠铺西侧后 R5 直达观水坪畅通 |
| 东岸双垂柳 (`willow_tree`) | `(1188, 434)` / `(1168, 694)` | `(1214, 428)` / `(1194, 732)` | 树根稳落东岸草地，树冠不再遮挡桥东护栏落脚点 |
| 东岸竹林 `tea_shrub` | `(1322, 748)` | `(1300, 796)` | 移出 R6 泥土支路中线 |

---

## 3. 18 项真实物理碰撞与全路线测试结果

完整原始日志：`docs/screenshots/qingshi_rev3_preview/collision_and_route_results.txt`  
所有测试均以真实 `CharacterBody2D.move_and_slide()`（`radius=9.5`, `132 px/s`）驱动，**18/18 全部 PASS**：

| 编号 | 测试项 | 起点 → 目标/方向 | 实测终点 | 结论 |
| --- | --- | --- | --- | --- |
| `T01` | 出生点起步 + 西村口往返广场 | `(704, 520) → (36, 546) → (704, 544)` | `(698, 544)` | **PASS** |
| `T02` | 中央古树广场绕树一周 | `(704, 544) → 绕 (688, 434) → (704, 520)` | `(707, 518)` | **PASS** |
| `T03` | 八栋建筑门前实测抵达（8 项） | 主路分别实走至 8 个门前目标 | 均抵达目标 `<=6px` | **8/8 PASS** |
| `T04A` | 石桥西→东通行 | `(968, 594) → 桥面轴线 → (1176, 594)` | `(1172, 594)` | **PASS** |
| `T04B` | 石桥东→西通行 | `(1176, 594) → 桥面轴线 → (968, 594)` | `(971, 594)` | **PASS** |
| `T04C` | 桥北紧邻处向东下水阻挡 | `(996, 540)` 持续向右推进 | `(1040, 540)`（被水线挡住） | **PASS** |
| `T04D` | 桥南紧邻处向东下水阻挡 | `(992, 636)` 持续向右推进 | `(1000, 636)`（被水线挡住） | **PASS** |
| `T05A` | 农田东门实走进出折返 | `(384, 768) → (280, 768) → (384, 768)` | `(380, 768)` | **PASS** |
| `T05B` | 农田非入口北/南/西三周阻挡 | 北下推 / 南上推 / 西右推 | `N_y=656.5`, `S_y=876.5`, `W_x=112.5` | **3/3 PASS** |
| `T06` | 南部树干阻挡 + 树冠绕行 + R5 直达西岸观水坪 | `(552, 942)` / `(506, 892)` / `(752, 548)→(936, 876)` | 树干挡、树冠通、观水坪抵达 | **3/3 PASS** |
| `T07` | 古祠石阶上下 + 阶底/阶顶斜向切入 + 左右崖阻挡 + 东边界不掉出 | `(1372, 308)↔(1372, 220)` + 斜向切入 + 左右推崖 + 右推边界 | 7 项子测试全通 | **7/7 PASS** |

---

## 4. 验收证据清单（摆拍截图与连续录像明确分离标注）

目录：`docs/screenshots/qingshi_rev3_preview/`

### A. 碰撞叠图（灰盒预检）
- `00_greybox_collision_overlay.png` — 1600×1024 整图建筑材质框、地基碰撞、水线/护栏碰撞与门前/出口点位叠图
- `00b_collision_bridge_2x.png` — 2× 石桥桥头、护栏导轨与水线切口碰撞特写
- `00c_collision_farm_gate_2x.png` — 2× 农田东口净宽与四周围栏碰撞特写
- `00d_collision_shrine_stairs_2x.png` — 2× 古祠石阶通道与左右崖面碰撞特写

### B. 整图、七区关键截图与前后对比（摆拍定格）
- `01_full_map_1600x1024.png` — 1600×1024 整村 1:1 逻辑像素全景（林凡立于出生点 `(704, 520)`）
- `02_zone_north_mountains_shrine_2x.png` — 区域 1：北部双层山脉、后山古祠前庭与 R7 登山石阶（2×）
- `03_zone_ancient_tree_plaza_2x.png` — 区域 2：中央古树广场与错位成组设施（2×）
- `04_zone_west_gate_commercial_2x.png` — 区域 3：西村口双柱牌坊与商业街巷（2×）
- `05_zone_creek_bridge_watermill_2x.png` — 区域 4：灵溪 4 FPS 动态水体、分层石桥遮挡与旋转水磨坊（2×）
- `06_zone_sw_farmland_2x.png` — 区域 5：西南 7×6 闭合农田、东侧开放入口与柿树林（2×）
- `07_zone_south_broadleaf_woodland_2x.png` — 区域 6：南部阔叶密林/林缘/空地与 R5 西岸石板观水坪（2×）
- `08_zone_east_bamboo_ahu_2x.png` — 区域 7：东岸竹林群落、阿虎民居与 R6 林中空地（2×）
- `09_comparison_rev2_vs_rev3.png` — 同视角前后对比：Stage C CP1 Rev2 (7.5/10) vs Rev3 Preview

### C. 连续实际游戏时间真实试玩录像（零加速、零跳剪、零传送）
- `10_walkthrough_west_to_shrine.mp4`（1280×720，9.11 MB，由 `--supplement-verify` 挂载项目真实 `PlayerController` + 真实 `InputMap` 录制）：
  - **游戏内实际耗时**：`13.45s`（`807` 个 60 Hz 物理步）
  - **输出视频时长**：`201` 帧 / `15.0 FPS` = **`13.40s`**（每 4 物理步采集 1 帧，严格 1:1 实际时间）
  - **完整路线**：西村口 `(44, 548)` → 牌坊 → 商街 → 古树广场 → 水磨坊前坪 `(930, 501)` → 回桥引道 → 跨过分层石桥 → 东岸 R7 → 登上古祠石阶 → 后山古祠前庭 `(1371, 225)`（27/27 途经点全达，详见 `walkthrough_realtime_log.txt`）。

---

## 5. 已知局限与后续正式接入备忘（如实记录）

1. **北端跌水瀑布层级**：北端 `water_waterfall_2tier` 在当前构图中位于上层山脊凹谷与北岸凹弧之间，视觉露出比例偏克制；若验收需要强化北端跌水存在感，可在正式接入时微调瀑布纵坐标（无需改动源图）。
2. **古祠左崖水线裁切**：因 Batch-5.6D 单块山脊原图宽 311 px，古祠石阶左侧山崖采用了精灵 `region_rect` 裁切左侧 122 px 尾缘，避免草坡尾端伸入灵溪水面；碰撞矩形已同步收窄至陆侧实地。
3. **本阶段暂不接入系统**：NPC 日程、任务交互点、正式传送门切场、昼夜灯光与存档坐标迁移均按蓝图要求严格保持隔离，待本轮 Rev3 整村预览评审通过后再进入下一阶段。

---

## 6. 验收补测记录（保留 `bc77daf`，基于 `rev3/qingshi-preview` 增量提交）

### 6.1 项目真实 `PlayerController` 复测与农田东篱上下段补测（9/9 PASS）

本次补测直接在隔离预览场景中实例化项目真实的 `res://scripts/player/player_controller.gd`（`radius = 9.5`, `layer = 2`, `mask = 1`, `BASE_MOVE_SPEED = 132.0`，且关闭任何存档/剧情/切场触发），全部通过真实 `InputMap`（`move_left` / `move_right` / `move_up` / `move_down`）按键驱动。完整原始日志见 `docs/screenshots/qingshi_rev3_preview/supplement_verify_results.txt`：

| 补测项 | 起点 | 实测终点 | 结论 | 验证要点 |
| --- | --- | --- | --- | --- |
| `S1A_PC_BRIDGE_WEST_TO_EAST` | `(968, 594)` | `(1171, 593)` | **PASS** | 真实 `PlayerController` 西→东过桥 |
| `S1B_PC_BRIDGE_EAST_TO_WEST` | `(1176, 594)` | `(973, 593)` | **PASS** | 真实 `PlayerController` 东→西过桥 |
| `S1C_PC_SHRINE_STAIRS_UP` | `(1372, 308)` | `(1372, 224)` | **PASS** | 真实 `PlayerController` 沿古祠石阶上行 |
| `S1D_PC_SHRINE_STAIRS_DOWN` | `(1372, 220)` | `(1372, 304)` | **PASS** | 真实 `PlayerController` 沿古祠石阶下行 |
| `S1E_PC_SHRINE_STAIRS_DIAG_BOT` | `(1344, 308)` | `(1370, 270)` | **PASS** | 真实 `PlayerController` 阶底斜向切入 |
| `S1F_PC_SHRINE_STAIRS_DIAG_TOP` | `(1400, 224)` | `(1374, 262)` | **PASS** | 真实 `PlayerController` 阶顶斜向切入 |
| `S1G_PC_FARM_EAST_FENCE_UPPER_BLOCK` | `(382, 718)` | `(369, 718)` | **PASS** | 农田东篱开口上段（`y < 746`）向西推进被实墙阻挡 |
| `S1H_PC_FARM_EAST_FENCE_LOWER_BLOCK` | `(382, 826)` | `(369, 826)` | **PASS** | 农田东篱开口下段（`y > 790`）向西推进被实墙阻挡 |
| `S1I_PC_FARM_EAST_GATE_IN_OUT` | `(384, 768)` | `(380, 768)` | **PASS** | 农田东篱开口（`y = 768`）双向自由进出 |

### 6.2 1:1 实际游戏时间连续试玩录像（不加速、不跳剪）

- **录像文件**：`docs/screenshots/qingshi_rev3_preview/10_walkthrough_west_to_shrine.mp4`（1280×720，9.11 MB）
- **控制源**：项目真实 `res://scripts/player/player_controller.gd` + 真实 `InputMap` 按键驱动，录制期间帧图像全内存暂存（录制结束后统一落盘），消除磁盘 I/O 对 60 Hz 物理步长的干扰
- **原始帧率**：`15.0 FPS`（严格每 4 个 60 Hz 物理步采样 1 帧，1.00× 实际游戏时间）
- **游戏内实际耗时**：`13.45s`（`807` 物理步；采集 `201` 帧，对应 15 FPS 视频时长 `13.40s`）
- **完整途经点与终点日志**：`docs/screenshots/qingshi_rev3_preview/walkthrough_realtime_log.txt`（**27/27 途经点全部到达，`ROUTE_STATUS: PASS`**）：
  - `t=0.00s` 起点西村口 `(44, 548)` → `t=0.47s` 牌坊 `(106, 549)` → `t=1.45s` 商街 `(235, 549)` → `t=4.97s` 古树广场 `(698, 540)` → `t=7.20s` 水磨坊前坪 `(930, 501)` → `t=8.13s` 桥西引道 `(979, 591)` → `t=8.23s~9.53s` 连续跨过分层石桥 7 轴点 → `t=10.32s` 东岸路口 `(1242, 582)` → `t=12.80s` 古祠石阶底 `(1367, 311)` → `t=13.45s` 终点古祠前庭 `(1371, 225)`

### 6.3 北端溪水平切局部修复同视角对比

- **对比图**：`docs/screenshots/qingshi_rev3_preview/11_north_creek_head_before_vs_after_2x.png`（同一 `2.0×` 相机 `(1280, 224)`，左：`bc77daf` 原版水平水缘；右：局部补充北岸石坎 `straight_n_01/02` + 凹弧 `arc_concave_04` + 岸石 `prop_03/04` 后的自然封闭溪源）
- 同步更新 `02_zone_north_mountains_shrine_2x.png` 与 `01_full_map_1600x1024.png`，其余区域与整图构图零返工。

