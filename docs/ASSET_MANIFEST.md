# 《凡尘问仙》重构美术素材清单与规格表 (ASSET_MANIFEST.md)

本清单记录统一美术规范下的全部核心视觉资产路径、像素尺寸、用途与当前状态。

## 一、地表与自动过渡瓦片 (`assets/tilesets/`)
| 资源路径 | 尺寸 (px) | 用途 | 状态 |
| :--- | :--- | :--- | :--- |
| `assets/tilesets/terrain_grass_classical.png` | `128×32` (4变体) | 低饱和东方草甸（细碎草叶、苔痕、微光露珠） | 本次重构生成 |
| `assets/tilesets/terrain_path_dirt.png` | `128×32` (4变体) | 乡间暖黄土与青石碎石小径底纹 | 本次重构生成 |
| `assets/tilesets/terrain_farmland.png` | `64×32` (2变体) | 翻耕药圃与梯田垄沟地表 | 本次重构生成 |
| `assets/tilesets/terrain_water_flow.png` | `128×32` (4帧动画) | 黛碧穿村灵溪动态流动水面 | 本次重构生成 |
| `assets/tilesets/terrain_forest_moss.png` | `128×32` (4变体) | 落霞深林青苔落叶地表 | 本次重构生成 |
| `assets/tilesets/terrain_mountain_slate.png` | `128×32` (4变体) | 隐雾山脉青灰岩层地表 | 本次重构生成 |
| `assets/tilesets/terrain_stone_plaza.png` | `128×32` (4变体) | 临川城/青云坊市/青玄宗低饱和青玉石板 | 本次重构生成 |
| `assets/tilesets/terrain_cave_slate.png` | `128×32` (4变体) | 古修洞府墨青阵纹石砖 | 本次重构生成 |
| `assets/tilesets/cliff_wall_classical.png` | `32×32` | 山脉崖壁与村界青石矮墙 | 本次重构生成 |
| `assets/tilesets/cave_wall_classical.png` | `32×32` | 古修洞府刻纹石壁 | 本次重构生成 |

## 二、青石村与青云凡域高精度东方建筑与景物 (`assets/environments/`)
| 资源路径 | 目标尺寸 (px) | 用途 | 状态 |
| :--- | :--- | :--- | :--- |
| `assets/environments/house_village.png` | `160×144` | 青石村白墙黛瓦木构民居（带门廊红灯笼与炊烟烟囱） | 本次 AI 像素精绘+精修 |
| `assets/environments/house_elder.png` | `176×152` | 陈村长青瓦庭院大宅（飞檐翘角、木格花窗） | 本次 AI 像素精绘+精修 |
| `assets/environments/ancient_shrine.png` | `160×160` | 后山青苔古祠与测灵青石碑（幽青灵气微光） | 本次 AI 像素精绘+精修 |
| `assets/environments/stone_bridge.png` | `96×64` | 跨越青石村溪流的古典青石拱桥（含石栏杆与倒影） | 本次 AI 像素精绘+精修 |
| `assets/environments/village_well.png` | `64×64` | 村口古石井（木架辘轳与青苔石台） | 本次 AI 像素精绘+精修 |
| `assets/environments/pine_tree.png` | `96×112` | 苍劲迎客古松（分层松针、树冠阴影） | 本次 AI 像素精绘+精修 |
| `assets/environments/bamboo_clump.png` | `80×112` | 幽静翠竹林丛（多株修长竹节与竹叶阴影） | 本次 AI 像素精绘+精修 |
| `assets/environments/willow_tree.png` | `96×112` | 溪畔垂柳（随风微拂的细长柳丝） | 本次 AI 像素精绘+精修 |
| `assets/environments/pavilion_market.png` | `176×160` | 青云坊市重檐万宝仙阁 | 本次 AI 像素精绘+精修 |
| `assets/environments/pavilion_jade.png` | `160×144` | 百草丹铺 / 济世药堂青瓦阁楼 | 本次 AI 像素精绘+精修 |
| `assets/environments/sect_gate.png` | `192×160` | 青玄宗白玉登仙山门牌坊 | 复用/色彩统一精修 |
| `assets/environments/cave_portal.png` | `144×112` | 隐雾山脉古修洞府封印石门 | 复用/色彩统一精修 |

## 三、东方古典比例人物与立绘头像 (`assets/characters/` & `assets/portraits/`)
| 资源路径 | 尺寸 (px) | 用途 | 状态 |
| :--- | :--- | :--- | :--- |
| `assets/characters/player_mortal.png` | `128×192` (4×4帧, 单帧 `32×48`) | 凡人主角（粗麻褐衣、束发、布履，古典修长比例） | 本次重构精绘 |
| `assets/characters/player_cultivator.png` | `128×192` (4×4帧, 单帧 `32×48`) | 炼气剑修主角（青白道袍、玉冠、背负古剑） | 本次重构精绘 |
| `assets/characters/npc_elder.png` | `128×192` (单帧 `32×48`) | 村长陈伯（长须灰褐长衫、拄竹杖） | 本次重构精绘 |
| `assets/characters/npc_taoist.png` | `128×192` (单帧 `32×48`) | 玄尘道人（沧桑青灰道袍、负伤拂尘散修） | 本次重构精绘 |
| `assets/characters/npc_villager.png` | `128×192` (单帧 `32×48`) | 猎户阿虎（靛青短打猎装、背弓柴刀） | 本次重构精绘 |
| `assets/characters/npc_physician.png` | `128×192` (单帧 `32×48`) | 林掌柜（素青医者儒衫） | 本次重构精绘 |
| `assets/characters/npc_merchant.png` | `128×192` (单帧 `32×48`) | 钱万钧（暗红织金商盟长袍） | 本次重构精绘 |
| `assets/characters/npc_alchemist.png` | `128×192` (单帧 `32×48`) | 苏清荷（竹青襦裙丹师、腰悬药葫芦） | 本次重构精绘 |
| `assets/characters/npc_smith.png` | `128×192` (单帧 `32×48`) | 铁山河（玄铁短褐炼器匠师） | 本次重构精绘 |
| `assets/characters/npc_sect_envoy.png` | `128×192` (单帧 `32×48`) | 凌云霄（月白青玄宗执事剑袍） | 本次重构精绘 |
| `assets/portraits/*.png` | `96×96` | 东方水墨像素风人物半身立绘（主角双形态 + 8位核心NPC） | 本次 AI 像素精绘+精修 |

## 四、古风 UI 纹理组件 (`assets/ui/`)
| 资源路径 | 尺寸 (px) | 用途 | 状态 |
| :--- | :--- | :--- | :--- |
| `assets/ui/title_bg.png` | `1280×720` | 云海仙亭青衫剑修像素主界面原画 | 已就绪（风格标杆） |
| `assets/ui/ui_panel_ink.png` | `96×96` (NinePatch) | 深墨青描暗金回纹九宫格主面板 | 本次精绘 |
| `assets/ui/ui_panel_xuan.png` | `96×96` (NinePatch) | 暖宣纸微纹卷轴底板（用于任务/功法/丹方书卷） | 本次精绘 |
| `assets/ui/ui_slot_frame.png` | `48×48` | 储物袋/快捷栏/炉鼎材料古铜方格 | 本次精绘 |
| `assets/ui/ui_dantian_bg.png` | `320×320` | 修炼界面丹田周天经脉与五行灵根图阵 | 本次精绘 |
| `assets/ui/ui_cauldron_bg.png` | `256×256` | 炼丹/炼器/制符专属工坊背景意象 | 本次精绘 |

## 五、后续阶段可扩展的外部高精度像素素材需求清单（供商业化进一步扩充）
当前版本已完成青石村与核心修仙体验的完整统一风格替换；若未来扩展至九州其余八大域及筑基以上高阶内容，建议按本规范补充以下规格素材：
1. **高阶宗门与城池建筑图集**（`192×192` ~ `256×224`，3/4 斜俯视角）：青玄宗藏经阁、炼丹大殿、临川城城门楼与酒肆茶楼 -> `res://assets/environments/sect_*.png`。
2. **四方向战斗挥剑/御剑/施法独立动作序列帧**（`128×192` / 动作）：主角挥剑、掐诀、打坐盘膝独立帧 -> `res://assets/characters/player_cultivator_combat.png`。
3. **高阶妖兽与筑基期 Boss 独立图集**（`64×64` ~ `96×96` 4方向动画）：赤睛妖狼四方向扑击、千年青木妖根须攻击动画、古修傀儡挥戟动画 -> `res://assets/monsters/*_4dir.png`。
