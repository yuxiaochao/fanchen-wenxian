# 《凡尘问仙》Batch-3 Rev2 地形加工与 47-Blob Terrain 审计报告 (TERRAIN_REV2_AUDIT.md)

> **验证范围**：仅限独立验证场景 [art_verification_qingshi.tscn](file:///D:/项目/游戏/fanchen-wenxian/scenes/tests/art_verification_qingshi.tscn) 与 `assets/art_test/terrain_rev2/`；**未修改正式青石村地图，未修改任何现有业务逻辑**。  
> **技术规格**：`32×32 px` 基础瓦片 | `2.0×` 整数摄像机倍率 | `Nearest` 采样 | Godot 4.3 `TileSet` + `TileMapLayer` + `TERRAIN_MODE_MATCH_CORNERS_AND_SIDES`（47 态 Blob 自动连接）。

---

## 一、五套原始素材无损归档与实际网格检测结果

全部 5 张原图已以无损 PNG 归档至 `assets/raw/`，并采用自动暗线检测（非盲目等距切分）剔除全部外边距与内部网格分隔线：

| 批次 | 无损归档路径 | 原图尺寸 | 检测网格布局 | 加工输出图集 |
| :--- | :--- | :---: | :---: | :--- |
| **Rev2-A 青石板路** | `assets/raw/chatgpt_terrain_rev2_a_stone_path.png` | `1024×682` | `7列×4行` (28 格，外框留白 19~60px) | `assets/art_test/terrain_rev2/rev2_a_stone_blob47.png` (`256×192`, 47 态+备选中心) |
| **Rev2-B 泥土小径** | `assets/raw/chatgpt_terrain_rev2_b_dirt_path.png` | `1024×682` | `6列×5行` (30 格) | `assets/art_test/terrain_rev2/rev2_b_dirt_blob47.png` (`256×192`, 47 态+备选中心) |
| **Rev2-C 溪流河岸** | `assets/raw/chatgpt_terrain_rev2_c_river_bank.png` | `1024×682` | `12列×8行` (96 格) | `rev2_c_river_blob47.png` (`256×192`, 47 态) + `rev2_c_water_decor.png` (`384×32`, 12 件透明水体装饰) |
| **Rev2-D 水面动画** | `assets/raw/chatgpt_terrain_rev2_d_water_animation.png` | `1024×341` | `4列×1行` (单帧 `243×244`) | `rev2_d_water_anim_4f.png` (`128×32`, 4 帧 4 FPS 无缝循环) + `04_rev2_water_animation.gif` |
| **Rev2-E 草地装饰** | `assets/raw/chatgpt_terrain_rev2_e_grass_decoration.png` | `1024×682` | `8列×6行` (上 3 行草地 + 下 3 行独立装饰) | `rev2_e_grass_base.png` (`256×96`) + `rev2_e_decor_props.png` (`256×96`, 24 件透明装饰) |

---

## 二、草地与水体色彩统一校准说明

- **草地统一基准（Rev2-E）**：采样 Rev2-E 清爽草地 `(0,0)~(2,0)` 中位 HSV = `(H=0.221, S=0.575, V=0.475)`，仅对 Rev2-A / Rev2-B / Rev2-C 中的绿色草地像素区（`H ∈ [0.16, 0.38]`）执行柔化色相与饱和度对齐，完全保留青石板冷灰、泥土暖褐与溪水碧青本色。
- **水体统一基准（Rev2-D）**：将 Rev2-D 四帧统一均值/方差并施加 3px 周期无缝羽化；同时将 Rev2-C 河岸中的水面区域统一校准至 Rev2-D 基准碧青色，实现“静态河岸 + 中心 4 FPS 动态水面”无缝融合。

---

## 三、Godot 4.3 `Match Corners and Sides` (47 Blob 态) 覆盖审计

三套二元地形（青石板路、泥土小径、溪流河岸）均在 Godot 4.3 `TileSet` 中注册了完整的 **47/47（100%）** 合法 8 邻域比特掩码（4 直边 + 4 仅在相邻直边成立时生效的对角），所有状态均严格来源于原始 ChatGPT 纹理（零简单几何绘图）：

| Terrain Set | 合法 Blob 态总数 | 原图直采/单向镜像态 | 基于真实原图边/角四象限无缝合成态 | 覆盖率 | 物理碰撞配置 |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Terrain 0：Rev2-A 青石板路** | 47 | 14 态（中心、4 直边、4 外角、十字口、横竖直道、T 字口） | 33 态（由真实原图中心/直边/内外角 16×16 象限拼接 + 1px 接缝柔化） | **100% (47/47)** | 无碰撞（可行走） |
| **Terrain 1：Rev2-B 泥土小径** | 47 | 10 态（中心、4 直边、2 外角、横竖直道、十字口） | 37 态（由真实原图直边/转角/十字内角象限合成） | **100% (47/47)** | 无碰撞（可行走） |
| **Terrain 2：Rev2-C 溪流河岸** | 47 | 6 态（Rev2-D 中心平静水、4 方向直岸、水平窄溪） | 41 态（由真实原图四向河岸与弯角象限合成） | **100% (47/47)** | 按水体所在侧缩进 6px 贴合水面配置多边形碰撞 |

> **详细状态表**：每格 `(col, row)`、8 位比特掩码与来源标注均完整记录于 [terrain_rev2_meta.json](file:///D:/项目/游戏/fanchen-wenxian/assets/art_test/terrain_rev2/terrain_rev2_meta.json)。

---

## 四、实机验证截图与回归测试结果

### 4.1 交付截图与动图清单（`docs/screenshots/art_test_rev2/`）
1. **10×10 基础草地连续铺设测试**：`01_test_grass_10x10.png`（`1280×720`, `2.0×`）
2. **青石板路 & 泥土小径 47-Blob 连接测试**：`02_test_stone_and_dirt_paths.png`（`1280×720`, `2.0×`）
3. **河流转弯、内外角与 4FPS 水面融合测试**：`03_test_river_curves_and_corners.png`（`1280×720`, `2.0×`）
4. **4×4 无缝水面循环动画 GIF（4 FPS）**：`04_rev2_water_animation.gif`
5. **综合实机 1（自然村道 + 普通民居 + 泥土岔路 + 林凡）**：`05_showcase_village_plaza_2x.png`（`1280×720`, `2.0×`）
6. **综合实机 2（弯曲泥土小径通往后山古祠 + 村长宅院错落构图）**：`06_showcase_shrine_dirt_path_2x.png`（`1280×720`, `2.0×`）
7. **综合实机 3（村长宅院 + 弯曲溪流 + 荷花瀑布 + 4FPS 动态水面）**：`07_showcase_river_creek_2x.png`（`1280×720`, `2.0×`）
8. **综合实机 4（Y-Sort 屋脊遮挡与碰撞调试视图）**：`08_showcase_ysort_collision_2x.png`（`1280×720`, `2.0×`）

### 4.2 自动化与物理回归结果
- **美术测试场景物理与 Y-Sort 校验**：`building_blocked=true`、`water_blocked=true`、`behind_free=true`（`ALL_PASSED=true`，0 报错）
- **现有完整游戏业务回归测试（`tests/test_scene.tscn`）**：**45 / 45 全部通过，失败 0 项**（零业务改动、零回归破坏）

---

## 五、仍未解决的美术及技术细节（诚实透明记录，供 ChatGPT 验收定夺）

1. **基础草地多变体间存在轻微亮度格子感**（见 `01_test_grass_10x10.png`）：Rev2-E 原图 `(0,0)~(3,0)` 各格平均明度略有差异，大面积混铺时仍可见隐约的 32×32 明暗格纹。后续可在管线中对基础草地变体做统一平均亮度归一化，并在正式青石村场景叠加极轻微的世界空间低频明暗渐变 Shader 彻底消除。
2. **河流 4 个外角存在约 4px 缺口**（见 `03_test_river_curves_and_corners.png` 与 `07_showcase_river_creek_2x.png`）：Rev2-C 原图提取的弯角瓦片岸堤厚度略窄于直岸 `row 1 col 1`，导致外角拐点处露出微小水面尖角。若需 100% 圆润河湾，建议后续由 ChatGPT 补绘 1 组与直岸等厚的圆弧外角瓦片，或在阶段 C 对外角象限做 4px 岸石对齐精修。
3. **1 格宽青石板死胡同端头略显收尖**（见 `02_test_stone_and_dirt_paths.png` 顶部）：青石板主路在正式青石村中规划为 2~3 格宽（实测 2~3 格宽的广场、转弯与支路已非常自然），1 格窄路将统一使用 Rev2-B 泥土小径。
