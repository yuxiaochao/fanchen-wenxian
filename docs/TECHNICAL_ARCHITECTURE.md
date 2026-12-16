# 《凡尘问仙》技术架构文档 (TECHNICAL_ARCHITECTURE.md)

## 一、引擎与工程规范

- **游戏引擎**：Godot 4.3 Stable
- **开发语言**：GDScript 2.0（强类型注解优先）
- **视口与渲染**：
  - 逻辑分辨率 `1280 x 720`（`canvas_items` 缩放模式），保证中文 UI 字体清晰锐利。
  - 2D 世界纹理默认采用 `Nearest` 邻近采样，主摄像机缩放 `2.5x`，呈现地道 2D 像素颗粒感与丰富地表细节。
  - 全局中文字体栈通过 `UITheme` 统一注入 `SystemFont`（`KaiTi`, `Microsoft YaHei`, `SimSun`）。

## 二、模块化分层架构

```mermaid
flowchart TD
    subgraph Autoload_Core ["核心单例层 (scripts/core & save)"]
        EB["EventBus (全局信号总线)"]
        DM["DataManager (JSON 数据配置中心)"]
        TM["TimeManager (九州历时辰/天气/寿元)"]
        GS["GameState (角色/背包/世界/坊市状态)"]
        SM["SaveManager (多槽存档与备份恢复)"]
    end

    subgraph Domain_Systems ["领域业务层 (scripts/*)"]
        CS["CultivationSystem (灵根/功法/吐纳/突破)"]
        INV["Inventory & Economy (五阶灵石/动态商店)"]
        CRF["CraftingSystem (炼丹/炼器/制符统一管线)"]
        QST["QuestSystem (主线/支线/隐藏/分支条件)"]
        CMB["CombatSystem (普攻/飞剑/法术/符箓/境界压制)"]
        WLD["WorldBuilder & MapLoader (七大连通像素地图)"]
    end

    subgraph Scene_UI ["表现与交互层 (scenes/*)"]
        PL["PlayerController (八向移动/动画/交互/战斗)"]
        NPC["NPCActor (时辰驱动日程/巡逻/对话)"]
        ENM["EnemyActor (感知/仇恨/技能状态机)"]
        UI["UIManager (东方仙侠主题 HUD 与功能面板)"]
    end

    Domain_Systems --> Autoload_Core
    Scene_UI --> Domain_Systems
    Scene_UI --> EB
```

## 三、核心目录划分

- `res://assets/`：程序化生成的 PNG 像素瓦片集、角色四向序列帧、怪物图集、法术粒子、24x24 图标、WAV 古风五声音频。
- `res://data/`：纯数据驱动 JSON 文件，与业务逻辑解耦：
  - `cultivation/realms.json`、`spirit_roots.json`、`techniques.json`
  - `items/items.json`、`skills/skills.json`、`crafting/recipes.json`
  - `enemies/enemies.json`、`npcs/npcs.json`、`quests/quests.json`
  - `maps/maps.json`（含青云凡域七大地图连接表与九州九大域预留配置）
- `res://scripts/`：按职责拆分为 `core/`、`player/`、`cultivation/`、`combat/`、`inventory/`、`crafting/`、`quest/`、`npc/`、`world/`、`save/`、`ui/`。
- `res://scenes/`：主游戏根场景、玩家预制体、怪物与投射物场景、UI 面板场景。
- `res://tests/`：无头自动化测试脚本（覆盖灵根计算、五阶灵石换算、修炼突破、战斗伤害与境界差、炼丹炼器制符、任务推进、存档序列化与异常恢复）。

## 四、存档格式与可靠性设计

- 路径：`user://saves/slot_{0..3}.json`（槽位 0 为自动存档，1~3 为手动存档）。
- 结构包含 `version` (`"1.0.0"`)、`timestamp`、`summary`（供读档界面展示角色名、境界、地图、九州历年月）、`checksum`（SHA-256 摘要校验）及完整 `payload`（玩家位置、属性、灵根、境界、背包、装备、功法、任务、NPC 关系、已开启宝箱/机关、商人库存、游戏时间与个人洞府状态）。
- 写入采用“先备份旧档至 `.bak` -> 写入临时文件 -> 校验落盘”机制；读取若遇损坏自动回退至 `.bak` 并提示玩家。
