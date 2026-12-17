# 青石村 Rev3 正式接入回归与性能验收报告

## 1. 分支、基线与阻塞项结论

- **接入分支**：`rev3/qingshi-integration`（仅推送本分支，**未推送或合并 `main`**）
- **预览基线**：`3130878e0adc664f78c785729920ade510ce96e6`（`rev3/qingshi-preview`，完整保留未改动）
- **美术边界**：零美术素材修改，严格复用 `3130878` 已验收 Rev3 整村美术与碰撞体系
- **阻塞项汇总**：**0 项阻塞**（正式入口进 Rev3、切回 Rev2、旧存档安全迁移与二次读档防重复迁移、西/东跨图传送去程与回程、3 位 NPC / 4 处采集 / 1 处宝箱 / 村井 / 8 栋门前 / 核心通道回归、既有 45 项业务测试全部 **PASS**）

---

## 2. 可复现启动方式与 Rev2 一键回退步骤

### 2.1 正式游戏主入口启动（默认加载青石村 Rev3）
```powershell
Godot_v4.3-stable_win64_console.exe --path . --resolution 1280x720 res://scenes/main/main.tscn
```

### 2.2 Rev2 回退启动方式（零代码修改，两种即时回退路径）
1. **命令行参数一键回退 Rev2**：
   ```powershell
   Godot_v4.3-stable_win64_console.exe --path . --resolution 1280x720 res://scenes/main/main.tscn -- --qingshi-version=rev2
   ```
2. **代码默认值 / 运行时回退**：
   - 将 `scripts/world/world_map_builder.gd` 中 `static var default_qingshi_version: String = "rev3"` 改为 `"rev2"`，或运行时调用 `world_builder.set_qingshi_map_version("rev2")` 后重新加载 `qingshi_village`，即可完全恢复原 `1280×800` 程序化青石村及原始实体坐标（`data/maps/maps.json` 与 `data/npcs/npcs.json` 原数据未改动）。

### 2.3 自动化回归复现命令
```powershell
# 1. 正式入口接入回归（28 项全量交互/迁移/回退/同机性能对比，使用隔离临时存档 user://tmp_rev3_integration_saves）
Godot_v4.3-stable_win64_console.exe --path . --audio-driver Dummy --resolution 1280x720 res://scenes/tests/qingshi_rev3_integration_test.tscn

# 2. 既有 45 项业务回归测试套件
Godot_v4.3-stable_win64_console.exe --headless --path . res://tests/test_scene.tscn
```

---

## 3. 正式接入全量回归结果（28/28 PASS，0 FAIL，0 SKIP）

原始测试日志：`docs/screenshots/qingshi_rev3_integration/integration_results.txt`  
正式入口实机截图：`docs/screenshots/qingshi_rev3_integration/01_formal_entry_rev3.png`（Rev3）、`02_fallback_rev2.png`（Rev2 回退）

### 3.1 正式入口进村与 Rev2 回退
- `1A_FORMAL_ENTRY_REV3`：**PASS** — `main.tscn` 启动新游戏直接进入青石村 Rev3（`1600×1024`，初始落点 `(704, 520)`，HUD/小地图/任务追踪正常）
- `1B_FALLBACK_TO_REV2`：**PASS** — 运行时切换 `rev2` 并重载青石村，恢复 `1280×800` 旧版地形与 `(240, 340)` 落点

### 3.2 旧存档安全迁移专项（隔离临时存档副本，零覆盖真实存档）
- `2A_OLD_SAVE_VALID_POS_KEPT`：**PASS** — 无版本号旧档坐标 `(500, 540)` 合法无障碍，原样保留 `(500, 540)`（`mode=old_save_kept_valid`）
- `2B_OLD_SAVE_BLOCKED_BUILDING_MIGRATED`：**PASS** — 旧档坐标 `(958, 460)` 落入水磨坊地基碰撞内，自动迁移至最近无障碍安全点 `(958, 492)`（`mode=old_save_migrated_safe`）
- `2C_OLD_SAVE_BLOCKED_WATER_MIGRATED`：**PASS** — 旧档坐标 `(1072, 720)` 落入灵溪水面内，自动迁移至陆侧安全点 `(1140, 720)`（`mode=old_save_migrated_safe`）
- `2D_SAME_SAVE_DOUBLE_LOAD_NO_REMIGRATION`：**PASS** — 已标记 `map_layout_versions["qingshi_village"] = "rev3"` 的同一存档连续读档两次，坐标严格保持 `(958, 492)` 且两次均跳过迁移（`mode=already_rev3_skip`）

### 3.3 全实体逐项走达并实际触发交互
- **3 位 NPC 对话实测触发**：
  - `elder_chen`（村长陈伯）：实走至 `(832, 402)` 触发 `interact()` → `dialogue_requested` 正式弹窗触发 **PASS**
  - `villager_ahu`（猎户阿虎）：实走至 `(1301, 592)` 触发 `interact()` → `dialogue_requested` 正式弹窗触发 **PASS**
  - `taoist_xuanchen`（玄尘道人）：实走上古祠石阶至 `(1372, 275)` 触发 `interact()` → `dialogue_requested` 正式弹窗触发 **PASS**
- **4 处采集点实测采集入包**：
  - `qs_herb_1`（农田内 `(280, 748)`）：`zhixue_herb` `0→1` **PASS**
  - `qs_herb_2`（农田内 `(280, 812)`）：`zhixue_herb` `1→2` **PASS**
  - `qs_herb_3`（南林空地 `(748, 856)`）：`qingxin_grass` `0→1` **PASS**
  - `qs_herb_4`（东岸竹林空地 `(1380, 880)`）：`ninglu_herb` `0→1` **PASS**
- **1 处宝箱实测开启入包**：
  - `chest_qs_shrine`（古祠前庭 `(1414, 224)`）：`opened_chests=true`，`stone_chipped` `0→6`，`qingxin_grass` `1→3` **PASS**
- **村落交互物件**：
  - `village_well`（古井 `(820, 496)`）：气血 `50→70`（+20 HP）**PASS**
- **8 栋建筑门前实走抵达**：`PlayerHouse` / `GeneralStore` / `MedicalHall` / `ElderHouse` / `Blacksmith` / `Watermill` / `VillagerHouseAhu` / `AncientShrine` **8/8 PASS**
- **2 处跨图传送口去程 + 回程实测**：
  - 西口（青石村 `(36, 546)` → 临川城 → 触发临川城回程传送口 → 精准落回 Rev3 青石村西口无障碍点 `(68, 546)`）**PASS**
  - 东口（青石村 `(1560, 576)` → 落霞森林 → 触发落霞森林回程传送口 → 精准落回 Rev3 青石村东口无障碍点 `(1520, 576)`）**PASS**
- **核心通道回归**：石桥双向通行 **PASS**；农田东篱上/下段阻挡 + 东口进出 **PASS**；古祠石阶上下 + 阶底/阶顶斜向切入 **PASS**

> **实测顺手修复的既有缺陷**：在真实触发采集点与宝箱交互时，捕获到 `world_map_builder.gd` 原有两处 GDScript 2.0 lambda 按值捕获 `holder = null` 导致的 `queue_free()` / `set_meta()` 空引用报错（会导致宝箱奖励中断发放、采集点未销毁）。已改为数组引用容器 `holder_ref = [null]` 修复，同步惠及全七张地图。

---

## 4. 既有 45 项业务测试报告

运行 `res://tests/test_scene.tscn`（Godot 4.3 `--headless`）：
- **通过**：**45 项**
- **失败**：**0 项**
- **跳过**：**0 项**

涵盖：核心数据配置（9 项）、主场景与青云凡域七大地图无缝加载（9 项）、18 步凡人修仙主线闭环（14 项）、即时战斗境界压制与以弱胜强（3 项）、炼丹/炼器/制符统一框架（1 项）、九州历时辰/五阶灵石/硬核死亡保护（4 项）、多槽位存档序列化与 `.bak` 损坏自动恢复（5 项）。

---

## 5. 同机同设置性能对比（Rev2 vs Rev3）

- **测试设备**：Windows PC / AMD Radeon RX 6750 GRE 12GB
- **引擎与渲染**：Godot 4.3 Stable / OpenGL 3.3 Compatibility / 1280×720（同一进程连续采样 120 帧真实行走）

| 指标 | 青石村 Rev2（旧程序化 1280×800） | 青石村 Rev3（正式接入 1600×1024） | 对比结论 |
| --- | --- | --- | --- |
| 进村加载耗时 (`load_ms`) | `444.11 ms` | **`304.92 ms`** | Rev3 加载快约 31%（无需逐像素动态生成大图纹理） |
| 连续走动帧率 (`walk_fps`) | `99.3 FPS`（均值 `10.07 ms/帧`） | **`146.4 FPS`**（均值 `6.83 ms/帧`） | Rev3 远超 60 FPS 目标且帧时间更稳 |
| 场景节点数 (`nodes`) | `741` | `2676` | 独立地表/植被/建筑节点增多，但合批渲染帧率依然 >145 FPS |
| 进程峰值静态内存 (`peak_mem_mb`) | `110.6 MB` | **`110.6 MB`** | 内存峰值持平无明显增长 |

---

## 6. 文档勘误与非阻塞说明

1. **报告勘误已修正**：已更新 `QINGSHI_REV3_PREVIEW_REPORT.md` 第 1 节与第 4C 节，将录像命令统一为 `--supplement-verify`，并明确分开写明游戏内实际耗时 **`13.45s`**（807 物理步）与输出视频时长 **`201 帧 / 15.0 FPS = 13.40s`**，移除旧版 `8.25s` 作为当前录像的描述。
2. **非阻塞说明**：正式 `PlayerController` 当前仍加载项目原有 `assets/characters/player_mortal.png` 角色贴图（未替换为 Batch-2B 4×5 图集），按本阶段“不再改美术”约束保持原状，留待后续角色正式换装阶段统一切换。
