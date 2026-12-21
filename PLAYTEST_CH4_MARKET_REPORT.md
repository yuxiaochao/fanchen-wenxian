# 《凡尘问仙》第四章「坊市初行」实机试玩验收报告（Issue #1）

- **对应 Issue**：[yuxiaochao/fanchen-wenxian#1](https://github.com/yuxiaochao/fanchen-wenxian/issues/1)
- **工作分支**：`playtest/ch4-market-first-trip`
- **基线提交**：`291df24baf61dd56777233fcc32921b5dfacd22c`（`playtest/ch1-ch3-onboarding`）
- **实机验证脚本**：`scenes/tests/playtest_ch4_market_first_trip.tscn` / `scripts/tests/playtest_ch4_market_first_trip.gd`
- **结论**：**8/8 项第四章实机检查通过（0 失败）**，45/45 项现有业务回归全部通过，未改地图美术、未扩充内容、未调经济数值。

---

## 一、最小修复清单

| 文件 | 改动内容 | 原因 |
|---|---|---|
| `data/quests/quests.json` | 将 `mq_ch4_market` 目标 0 追踪文案从 `抵达修仙交易地【青云坊市】` 改为 `经村西临川城北上（或村东落霞森林）抵达【青云坊市】` | 新人解锁第四章时仅看到“抵达【青云坊市】”，缺乏出村方向指引，易在青石村内迷路。修改后玩家可明确沿既有路线西行经临川城北上（或东行经落霞森林）前往坊市。 |
| `scripts/save/save_manager.gd` | 在 `--test-save-dir=` 创建目录之前先检查目标路径是否已存在，记录 `test_save_dir_existed_before_init` 与 `test_save_dir_created_by_run`；已存在时不重复创建也不改动内部文件 | 让回归测试能够在 `SaveManager` 创建目录前准确识别已有目录，杜绝接管任何既有存档目录。 |
| `tests/test_runner.gd` | 在所有测试与存档清理执行前新增 `_verify_isolated_save_dir()` 强校验：缺少 `--test-save-dir=<独立临时目录>`、解析到正式/受保护存档目录、或目标目录在本次运行前已存在时，立即以退出码 `2` 拒绝执行 | 确保回归测试仅使用本次运行新建的专用目录，绝不写入、覆盖或清理正式存档或任何已有自定义目录中的存档与 `.bak`。 |

---

## 二、实际验证路线与耗时

前置使用隔离存档目录 `user://tmp_ch4_issue1`，先跑通前三章真实开局试玩（`playtest_ch1_ch3_onboarding.tscn -- --test-save-dir=user://tmp_ch4_issue1 --mode=full-playtest`）生成真实的第四章解锁存档（炼气一层，位于青石村 Rev3 后山古祠 `(1377, 234)`），随后从游戏主菜单点击「再 续 仙 缘」读档，全程以真实 `InputMap`（`WASD` / `E` / `Esc`）与真实 UI 按钮走完闭环（总耗时 **29.85s**）：

1. **青石村 Rev3 出村（去程）**
   - 起点：古祠高台 `(1377, 234)` → 下石阶 → 东岸道路 → 过石桥 → 广场主路 → 村西传送门 `(56, 547)`（提示：`按 E 西行：往【临川城】`）→ 进入 `linchuan_city (930, 340)`。
2. **临川城北上至青云坊市**
   - 沿城内主街西行至十字街口再北上 → 北口传送门 `(517, 98)`（提示：`按 E 北上山道：往【青云坊市】`）→ 进入 `qingyun_market (512, 560)`。
   - 此时任务追踪自动勾选「抵达【青云坊市】 (1/1)」。
3. **坊市交付第四章并解锁第五章**
   - 步行至 `master_wanbao`（万宝阁主·钱万钧，`(340, 250)`），按 `E` 交互并点击「交付」按钮。
   - `mq_ch4_market` 标记完成，解锁 `mq_ch5_forest_clue`（第五章·山中机缘），任务奖励入账后碎灵石余额 `78`（7 下品 8 碎灵石）。
   - 实机截图：`docs/screenshots/playtest_ch4_market/01_ch4_turnin_wanbao.png`。
4. **坊市店铺交易验收（精确扣款与入包）**
   - 在同一对话面板点击「交易灵物」打开 `青云坊市·万宝阁` 货架。
   - 点击首行在售商品 `朱砂灵墨`（`cinnabar_ink`，单价 `8` 碎灵石）的「购入」按钮。
   - 验证结果：灵石余额 `78 -> 70`（7 下品灵石，精确扣款 8 碎灵石），背包数量 `2 -> 3`（精确入包 +1）。
   - 实机截图：`docs/screenshots/playtest_ch4_market/02_ch4_shop_buy_verified.png`。
5. **原路返回青石村 Rev3（返程）**
   - 坊市中央大道南下至南口 `(508, 590)`（提示：`按 E 南下：回【临川城】`）→ 进入 `linchuan_city (512, 120)`。
   - 沿主街南下绕开悬赏皇榜，东行至东口 `(931, 336)`（提示：`按 E 东归：回【青石村】`）→ 返回 `qingshi_village`（Rev3），落点 `(68, 546)` 无碰撞阻塞（`unblocked=true`）。
   - 实机截图：`docs/screenshots/playtest_ch4_market/03_ch4_returned_qingshi_rev3.png`。

---

## 三、实机测试结果汇总

### 3.1 第四章专项实机测试（8/8 PASS）

原始日志见 `docs/screenshots/playtest_ch4_market/playtest_ch4_log.txt`：

| 序号 | 检查项 | 结果 | 实测数据 |
|---|---|---|---|
| 1 | `CH4_01_LOAD_CH4_SAVE` | PASS | `map=qingshi_village ver=rev3 pos=(1377, 234) active=["mq_ch4_market"]` |
| 2 | `CH4_02_EXIT_QINGSHI_TO_LINCHUAN` | PASS | `map=linchuan_city pos=(930, 340)` |
| 3 | `CH4_03_ENTER_QINGYUN_MARKET` | PASS | `map=qingyun_market pos=(512, 560)` |
| 4 | `CH4_04_FIND_MASTER_WANBAO` | PASS | `pos=(340, 250)` |
| 5 | `CH4_05_TURNIN_CH4_UNLOCK_CH5` | PASS | `completed=true active=["mq_ch5_forest_clue"] stones=78` |
| 6 | `CH4_06_SHOP_BUY_DEDUCT_AND_BAG` | PASS | `item=cinnabar_ink price=8 stones=78->70 count=2->3` |
| 7 | `CH4_07_RETURN_TO_LINCHUAN` | PASS | `map=linchuan_city pos=(512, 120)` |
| 8 | `CH4_08_RETURNED_QINGSHI_REV3` | PASS | `map=qingshi_village ver=rev3 land=(68, 546) unblocked=true` |

### 3.2 现有业务回归测试与存档隔离保护（45/45 PASS）

- **回归入口**：`res://tests/test_scene.tscn`（`SaveManager` 在创建目录前检查 `--test-save-dir` 是否已存在；`tests/test_runner.gd` 仅允许本次运行新建的全新专用目录，缺少参数、命中正式/受保护目录或目标目录已存在时均以退出码 `2` 中止，不写入、不覆盖、不清理任何存档）。
- **验证路径 1（临时 `APPDATA` + 哨兵正式存档 `saves/save_slot_0.json`）**：
  - 不带参数：`& $godot --headless --path $proj res://tests/test_scene.tscn` → 退出码 `2`，哨兵存档 SHA-256 不变。
  - 传入正式目录：`-- --test-save-dir=user://saves` → 退出码 `2`，哨兵存档 SHA-256 不变。
- **验证路径 2（已有自定义目录 `user://existing_custom_saves`，内含 `save_slot_1.json` 与 `save_slot_1.json.bak`）**：
  - 传入已有目录：`-- --test-save-dir=user://existing_custom_saves` → 退出码 `2`，两份模拟文件 SHA-256 逐字节不变。
- **验证路径 3（尚不存在的全新专用目录，完整回归）**：
  - 命令：
    ```powershell
    $saveDir = "user://tmp_ch4_regression_$([guid]::NewGuid().ToString('N'))"
    & $godot --headless --path $proj res://tests/test_scene.tscn -- "--test-save-dir=$saveDir"
    ```
  - 结果：本次运行新建目录后跑完 **45 Passed / 0 Failed / 0 Skipped**，退出码 `0`，哨兵正式存档 SHA-256 不变。

### 3.3 1280×720「购入」按钮真实鼠标点击核查（非阻塞，本轮不改 UI）

- 使用真实鼠标事件（`InputEventMouseMotion` + `InputEventMouseButton` 左键按下/抬起）实测万宝阁首行商品 `朱砂灵墨` 的「购入」按钮：
  - 按钮文本：`购入 (8碎灵石)`
  - 按钮全局矩形：`[P: (602, 185), S: (136, 32)]`
  - 经滚动容器裁剪后的可见区域：`[P: (602, 185), S: (31, 32)]`（右侧被裁剪 `105.0 px`，默认不横向滚动时**价格不完整可见** `full_price_visible=false`）
  - 真实鼠标点击可见区域中心 `(618, 201)`：**可点到并成功完成购买**（`stones: 78 -> 70`，`count: 2 -> 3`），底部存在横向滚动条可右滑查看完整价格。

---

## 四、可复现运行方式

```powershell
$env:APPDATA = "D:\项目\游戏\.tools\godot\appdata"
$godot = "D:\项目\游戏\.tools\godot\Godot_v4.3-stable_win64_console.exe"
$proj = "D:\项目\游戏\fanchen-wenxian"

# 1. 第四章隔离试玩验收
$ch4Dir = "user://tmp_ch4_playtest_$([guid]::NewGuid().ToString('N'))"
& $godot --path $proj scenes/tests/playtest_ch1_ch3_onboarding.tscn -- "--test-save-dir=$ch4Dir" --mode=full-playtest
& $godot --path $proj scenes/tests/playtest_ch4_market_first_trip.tscn -- "--test-save-dir=$ch4Dir"

# 2. 45 项业务回归测试（必须携带独立临时存档目录）
$saveDir = "user://tmp_ch4_regression_$([guid]::NewGuid().ToString('N'))"
& $godot --headless --path $proj res://tests/test_scene.tscn -- "--test-save-dir=$saveDir"
```
