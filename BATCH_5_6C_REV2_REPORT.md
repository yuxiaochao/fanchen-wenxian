# Batch-5.6C Rev2 — 三层地表施工重构独立验收报告

> 范围：零新增美术素材，全面重构地表施工逻辑为**三层地表架构**，独立归档 Rev2，完整保留 Batch-5.6C Rev1 全部成果。
> 严格遵守约束：**正式青石村地图 (`qingshi_village.tscn`)、正式 TileSet (`qingshi_rev2_tileset.tres`)、正式地图构建脚本与业务逻辑继续冻结，未进入 C4～C7，未提前开始 Batch-5.6D。**
> 运行环境：Godot 4.3 stable，Compatibility (OpenGL 3.3)，AMD Radeon RX 6750 GRE 12GB，1280×720，2.0× 整数倍率，Nearest 采样。

---

## 1. P0：三层地表施工架构落地

严格纠正 Rev1“以 C6 不规则斑块代替完整地表”的错误做法，建立标准三层地表体系：

- **Layer 1（基础草地）**：Batch-3 Rev2 无条纹基础草地 (`qingshi_grass_base.png`)。
- **Layer 2（连续地表主体）**：从已验收的 Batch-3 Rev2 47-Blob 中心格 `(6, 5)` 提取无缝平铺中心纹理（`body_stone_seamless_32.png` 与经 1D 行列去趋势去竖缝处理的 `body_dirt_seamless_32.png`，零模糊、不含固定草带），结合 **Catmull-Rom 样条曲线** 驱动 `Polygon2D`（`TEXTURE_REPEAT_ENABLED`）生成连续无缝的石板广场、变宽石板商业街、弯曲林间泥土路与建筑前庭主体，外缘辅以 4.5px 柔和土草过渡肩，保持纯平面感。
- **Layer 3（自然边缘与细节点缀）**：严格按职责使用 Batch-5.6C 素材——C6 不规则地块**仅用于外围自然侵蚀与局部过渡**（绝不代替 Layer 2），C7 用于低密度平石、碎石与野花点缀，不靠植物遮挡边缘。

---

## 2. P1～P3：核心场景重构验收结果

测试场景：`scenes/tests/art_test_batch5_6c_rev2_ground_transitions.tscn`（`scripts/tests/art_test_batch5_6c_rev2_ground_transitions.gd`）

1. **纯净连续石板广场与边缘细节（`01_continuous_stone_plaza_2x.png`、`07_ground_edge_detail_1x.png`、`08_ground_edge_detail_2x.png`）**：
   - 尺寸约 `320×224px`，采用闭合 Catmull-Rom 不规则有机轮廓替代矩形边框，内部为完整无缝石板主体，东西两端自然接出 64～76px 连续石板路，边缘平面自然无悬浮石墙感。
2. **完整古树广场（`02_ancient_tree_plaza_2x.png`）**：
   - 广场中央保留宽敞完整的可活动石板空间，古树、石碑、古石井、石桌环绕布局，连接西/东石板主街与南侧 44px 泥土支路，彻底消除 Rev1 零散石板孤岛。
3. **连续商业街石板道路（`03_continuous_commercial_street_2x.png`）**：
   - 宽 `66～92px`（符合 64～96px 要求），沿 Catmull-Rom 曲线自然微曲变化，向北分出 42～52px 支路，外缘非均匀点缀 C6 侵蚀斑块与 C7 碎石。
4. **连续林间泥土小路（`04_continuous_forest_path_2x.png`）**：
   - 宽 `34～46px`（符合 32～48px 要求），使用去竖缝处理的 `body_dirt_seamless_32.png` 连续填充，彻底根除 Rev1 斑块串联断裂与 `c2_dirt_grass_02/03` 横向草纹问题。
5. **建筑入口与庭院融合（`05_building_courtyard_2x.png`）**：
   - 杂货铺与医馆前庭采用连续有机石板主体自然汇入 76～80px 商业主街，两栋建筑间以 36px 连续泥土小径衔接。
6. **桥头道路、水磨坊与完整 Batch-5.6B Rev2.1 水系融合（`06_bridge_watermill_integration_2x.png`）**：
   - **完整复用 Batch-5.6B Rev2.1 共享样条水系**（4 FPS 动态水面 + 连续曲线浅水/深水带 + 剥离静态水体四向河岸 + 共享样条碰撞 + 分层石桥前护栏遮挡 + 水磨坊旋转水车），未做任何简化；
   - 石桥东西两端分别无缝衔接 68～74px 连续石板道路，水磨坊台阶由 42px 连续泥土路直连主街。
7. **Rev1 vs Rev2 四场景同视角对比（`09_comparison_rev1_vs_rev2.png`）**：
   - 清晰展示古树广场、林间土路、建筑庭院、桥头与水磨坊四个核心场景从“散落斑块/简版河岸”到“三层连续主体 + 完整 Rev2.1 水系”的质变。

---

## 3. 真实角色行走与碰撞测试结果

详见 `docs/screenshots/batch5_6c_rev2/collision_results.txt`（全部由林凡 `CharacterBody2D.move_and_slide()` 实测）：

- 古树广场三层地表穿行：`end=(1216, 236)` — **`zero_false_collision=true`**
- 林间连续泥土路穿行：`end=(418, 776)` — **`zero_false_collision=true`**
- 桥南西岸 Rev2.1 样条河岸阻挡：`end=(1738, 894)` — **`blocked=true`**
- 桥头石板路 + 分层石桥西 → 东完整过桥：`end=(2017, 806)` — **`pass=true`**

---

## 4. 如实记录的细微待优化项

- 在未放置 C6 侵蚀斑块的曲线段落，外缘 4.5px 半透明土草过渡肩边缘仍呈较平滑的矢量曲线边界（近看 `08_ground_edge_detail_2x.png` 可见）；在正式青石村地图整合时，可于少量关键转角增加轻微像素级噪声扰动顶点或克制的 C7 草簇点缀，进一步弱化曲线规则感。
- 道路端头（如 `04` 与 `05` 中断处）为独立测试区截断边界，正式地图中所有道路均连接至广场、建筑或村口出口，不存在悬空截断端头。

---

## 5. 交付物清单

- 无缝主体纹理：`assets/art_test/batch5_6/ground_transitions_rev2/body_stone_seamless_32.png`、`body_dirt_seamless_32.png`
- 独立测试场景：`scenes/tests/art_test_batch5_6c_rev2_ground_transitions.tscn` / `scripts/tests/art_test_batch5_6c_rev2_ground_transitions.gd`
- 9 张验收截图与碰撞日志 (`docs/screenshots/batch5_6c_rev2/`)：
  - `01_continuous_stone_plaza_2x.png`
  - `02_ancient_tree_plaza_2x.png`
  - `03_continuous_commercial_street_2x.png`
  - `04_continuous_forest_path_2x.png`
  - `05_building_courtyard_2x.png`
  - `06_bridge_watermill_integration_2x.png`
  - `07_ground_edge_detail_1x.png`
  - `08_ground_edge_detail_2x.png`
  - `09_comparison_rev1_vs_rev2.png`
  - `collision_results.txt`
