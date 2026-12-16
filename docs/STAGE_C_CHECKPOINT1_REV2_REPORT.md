# 阶段 C Checkpoint 1 Rev2 —— 正式青石村整体构图精修报告

> 范围：仅 C1~C3 构图精修。未进入 C4~C7，未接入业务逻辑/存档迁移，未改动其余六张地图，未生成新美术素材。
> 渲染：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，Camera2D zoom 2.0，Nearest。

## 交付物

| # | 内容 | 文件 |
|---|---|---|
| 1 | 草地修复前后 10×10 / 20×20 对比 | `screenshots/stage_c_checkpoint1_rev2/00_grass_banding_before_after_10x10_20x20.png` |
| 2 | 1600×1024 全图总览 | `01_full_map_overview_1600x1024.png` |
| 3 | 中央古树广场 | `02_central_plaza_ancient_tree.png` |
| 4 | 商业街巷 | `03_commercial_lane_store_clinic.png` |
| 5 | 林凡住所 | `04_player_house_courtyard.png` |
| 6 | 灵溪石桥与水磨坊 | `05_creek_bridge_watermill.png` |
| 7 | 后山古祠 | `06_hillside_shrine_cliffs_stairs.png` |
| 8 | 西南农田 | `07_southwest_farmland_garden.png` |
| 9 | 铁匠铺 / 东岸生活区 | `08_blacksmith_yard.png`、`08b_east_bank_village.png` |
| 10 | 65 秒连续探索录像（975 帧 @15fps，1280×720，真实 GPU 帧） | `10_qingshi_rev2_exploration_65s.mp4` |
| 11 | CP1 vs Rev2 同视角对比 | `09_comparison_cp1_vs_rev2.png` |

所有局部截图均来自同一张 `scenes/world/maps/qingshi_village.tscn`，通过 `scenes/tests/qingshi_stage_c_preview.tscn -- --capture-c1-rev2` 生成。录像通过 `-- --record-walkthrough` 生成（脚本驱动位置，不经物理碰撞，仅为视觉巡游；桥梁通行/碰撞专项留待 C4）。

## 本轮改动

1. **P0 草地横纹根因修复**：原始 Rev2-E 草格上下边缘有约 16 亮度的暗晕。`tools/art_pipeline/fix_grass_banding_rev2.py` 内缩 10px 重裁 + 行/列均值去趋势 + 周期边缘衔接，行亮度差 14–16 → 1.1–1.6。未使用模糊、泛光或装饰遮盖。
2. **北部山体**：Batch-5.5A 宽幅崖壁连续重叠，山顶松竹延伸到地图顶边；古祠坐落于两侧护崖之间的高台，石阶连接山脚。
3. **中央广场**：改为不规则多边形石板区，古树根部用苔藓碎石圈；古井、石碑、药材摊、石桌、木凳按功能组团。
4. **灵溪**：河宽逐行变化，北端接双层瀑布（色相已统一到 Rev2-D），荷花、岸石、芦苇成簇布置。
5. **建筑庭院**：杂货铺/医馆/村长宅前庭碎石，石墙、花坛、水钵；林凡住所土路东接医馆支路；铁匠铺门前石坪经土路接入农田主道；东岸后山山道改为绕过民居西侧。
6. **农田**：7×6 连续田块（麦/菜/药/花 + 中央田埂），南北两道水平长围栏 + 茅草农门入口。
7. **植被**：Batch-4 乔木与 Batch-5.5B 幼树/灌木/树桩/枯木/蕨草/苔石组成群落，降低大松树重复率。
8. 残留灰边二次清理：`water_reeds_tall`、`farm_thatched_gate`、`court_planter_pink/yellow`。

## 尚未解决的问题（如实列出）

- **农田东西两侧没有围栏**：缺少真正的南北向（竖向）木围栏素材，按要求留缺口，未伪造闭合。
- 灵溪仍是 47-Blob 逐格台阶状河岸，外角呈锯齿感，“人工水渠”问题有所改善但**没有根除**；需要斜向/弧形河岸过渡瓦片。
- 北部崖壁模块之间仍能看出单元重复，接缝虽已重叠遮挡，但山脊轮廓起伏不够大。
- 地图南部 1/3（y>800）偏空旷，以草地 + 零散树木为主。
- 部分 Batch-5.5B 小物件（幼树、白花灌木、蕨草）仍有 1px 浅灰描边，近看可见。
- 广场石板与草地交界仍是规则瓦片锯齿边，不够自然。
- 录像为脚本驱动位置，非实际输入/物理移动。
- 未做性能测试与业务回归（属于 C7 范围）。

## 缺失素材清单（请 ChatGPT 补充）

| 素材 | 用途 | 规格建议 |
|---|---|---|
| 南北向木围栏段 | 农田东西两侧闭合 | 透明 PNG，约 16×64，锚点底部中心，3/4 俯视 |
| 围栏转角柱 | 围栏拐角 | 透明 PNG，约 16×40 |
| 河岸斜向/弧形过渡瓦片 | 消除台阶状河岸 | 32×32，与 Rev2-C 同色相 |
| 石板—草地不规则边缘贴片 | 广场边缘软化 | 透明 PNG，32×32 / 64×32 |
| 南部林地/小丘装饰 | 填补南部空旷区 | 透明 PNG，独立 Sprite |
| Batch-5.5B 原生透明版小物件 | 去除灰边 | 原生 RGBA PNG |

## 修改文件

- `tools/art_pipeline/fix_grass_banding_rev2.py`（新增）
- `tools/build_qingshi_village_scene.gd`
- `scenes/world/maps/qingshi_village.tscn`
- `assets/tilesets/qingshi_stage_c/`（去横纹草地图集 + 重建 TileSet）
- `assets/art_test/batch5_5/`（农田瓦片精修、灰边清理、瀑布色相统一）
- `scripts/tests/qingshi_stage_c_preview.gd`（新增 `--capture-c1-rev2`、`--record-walkthrough`）
- `docs/screenshots/stage_c_checkpoint1_rev2/*`
- `docs/STAGE_C_CHECKPOINT1_REV2_REPORT.md`
