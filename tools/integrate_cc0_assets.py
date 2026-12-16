#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
将 CC0 1.0 开源美术与音频包 Ninja Adventure (by Pixel-Boy & AAA) 及主界面仙侠像素原画
精切、重排并集成至《凡尘问仙》assets/ 各模块目录（保持 2x Nearest 纯正像素锐度）。
"""

import os
import shutil
from PIL import Image

RAW = r"D:\项目\游戏\.tools\cc0_raw\Assets"
TITLE_SRC = r"C:\Users\10703\.gemini\antigravity\brain\594e63e9-154b-4e18-b648-8219f6712486\title_bg_1797353027927.jpg"
PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(PROJECT, "assets")


def raw_img(rel_path: str) -> Image.Image:
    full = os.path.join(RAW, rel_path.replace("/", os.sep))
    return Image.open(full).convert("RGBA")


def crop_grid(sheet: Image.Image, gx: int, gy: int, gw: int = 1, gh: int = 1, scale: int = 2) -> Image.Image:
    box = (gx * 16, gy * 16, (gx + gw) * 16, (gy + gh) * 16)
    sub = sheet.crop(box)
    if scale != 1:
        sub = sub.resize((sub.width * scale, sub.height * scale), Image.NEAREST)
    return sub


def make_strip(tiles: list[Image.Image]) -> Image.Image:
    w = tiles[0].width
    h = tiles[0].height
    out = Image.new("RGBA", (w * len(tiles), h), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        out.paste(t, (i * w, 0))
    return out


# =====================================================================
# 1. 地形瓦片集集成 (32x32 2x 像素瓦片)
# =====================================================================
def integrate_tilesets():
    out_dir = os.path.join(ASSETS, "tilesets")
    os.makedirs(out_dir, exist_ok=True)

    t_floor = raw_img("Backgrounds/Tilesets/TilesetFloor.png")
    t_ifloor = raw_img("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png")
    t_water = raw_img("Backgrounds/Tilesets/TilesetWater.png")
    t_ripples = raw_img("Backgrounds/Animated/Water Ripples/SpriteSheet16x16.png")
    t_nature = raw_img("Backgrounds/Tilesets/TilesetNature.png")

    # 青石村草甸 (4 variants)
    grass = make_strip([
        crop_grid(t_floor, 0, 12),
        crop_grid(t_floor, 1, 12),
        crop_grid(t_floor, 2, 12),
        crop_grid(t_floor, 3, 12),
    ])
    grass.save(os.path.join(out_dir, "grass_tiles.png"))

    # 落霞森林深绿苔地 (4 variants)
    forest = make_strip([
        crop_grid(t_floor, 11, 12),
        crop_grid(t_floor, 12, 12),
        crop_grid(t_floor, 13, 12),
        crop_grid(t_floor, 14, 12),
    ])
    forest.save(os.path.join(out_dir, "forest_floor.png"))

    # 隐雾山脉青褐山岩地 (4 variants)
    mountain = make_strip([
        crop_grid(t_floor, 11, 19),
        crop_grid(t_floor, 12, 19),
        crop_grid(t_floor, 13, 19),
        crop_grid(t_floor, 14, 19),
    ])
    mountain.save(os.path.join(out_dir, "mountain_floor.png"))

    # 青云坊市/临川城/青玄宗 连贯青石广场砖 (4 seamless variants)
    market = make_strip([
        crop_grid(t_ifloor, 5, 13),
        crop_grid(t_ifloor, 6, 13),
        crop_grid(t_ifloor, 7, 13),
        crop_grid(t_ifloor, 6, 14),
    ])
    market.save(os.path.join(out_dir, "market_pavement.png"))

    # 古修洞府 连贯玄色古石砖 (4 seamless variants)
    cave = make_strip([
        crop_grid(t_ifloor, 15, 13),
        crop_grid(t_ifloor, 16, 13),
        crop_grid(t_ifloor, 17, 13),
        crop_grid(t_ifloor, 16, 14),
    ])
    cave.save(os.path.join(out_dir, "cave_floor.png"))

    # 黄土石径 dirt_path.png
    crop_grid(t_floor, 6, 9).save(os.path.join(out_dir, "dirt_path.png"))

    # 碧波灵溪 4帧动画 water_tile.png
    base_water = crop_grid(t_water, 1, 9)
    water_frames = []
    n_rip = max(1, t_ripples.width // 16)
    for f in range(4):
        fr = base_water.copy()
        rip = crop_grid(t_ripples, f % n_rip, 0)
        fr.alpha_composite(rip)
        water_frames.append(fr)
    make_strip(water_frames).save(os.path.join(out_dir, "water_tile.png"))

    # 中式木板桥 wooden_bridge.png
    crop_grid(t_water, 1, 13).save(os.path.join(out_dir, "wooden_bridge.png"))

    # 边界山崖岩壁 & 古洞石墙
    crop_grid(t_nature, 16, 6).save(os.path.join(out_dir, "cliff_wall.png"))
    crop_grid(t_ifloor, 14, 15).save(os.path.join(out_dir, "cave_wall.png"))


# =====================================================================
# 2. 东方古风建筑、古祠山门、苍松翠竹、矿脉灵草与洞府机关
# =====================================================================
def integrate_environments():
    out_dir = os.path.join(ASSETS, "environments")
    os.makedirs(out_dir, exist_ok=True)

    t_house = raw_img("Backgrounds/Tilesets/TilesetHouse.png")
    t_nature = raw_img("Backgrounds/Tilesets/TilesetNature.png")
    t_elem = raw_img("Backgrounds/Tilesets/TilesetElement.png")
    t_dung = raw_img("Backgrounds/Tilesets/TilesetDungeon.png")
    t_flag_b = raw_img("Backgrounds/Animated/Flag/FlagBlue16x16.png")
    t_flag_r = raw_img("Backgrounds/Animated/Flag/FlagRed16x16.png")

    # 1) 青石村民居瓦舍 house_village.png (128x96) & 城镇商铺 house_town.png
    hv = crop_grid(t_house, 0, 0, 4, 3)
    lantern = crop_grid(t_house, 6, 3, 1, 1)
    hv.alpha_composite(lantern, (16, 46))
    hv.save(os.path.join(out_dir, "house_village.png"))

    ht = crop_grid(t_house, 16, 0, 3, 3)
    ht.save(os.path.join(out_dir, "house_town.png"))

    # 2) 青云坊市朱檐仙阁 pavilion_market.png & 百草青瓦丹阁 pavilion_jade.png
    pm = crop_grid(t_house, 12, 0, 4, 3)
    pm.alpha_composite(lantern, (8, 44))
    pm.alpha_composite(lantern, (90, 44))
    pm.save(os.path.join(out_dir, "pavilion_market.png"))

    pj = crop_grid(t_house, 19, 0, 4, 3)
    pj.save(os.path.join(out_dir, "pavilion_jade.png"))

    # 3) 后山测灵古祠 ancient_shrine.png (128x128: 古石阶+青苔仙像抱灵珠+朱红鸟居牌坊)
    shrine = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    stairs = crop_grid(t_house, 10, 19, 3, 3)
    shrine.alpha_composite(stairs, (16, 32))
    arch = crop_grid(t_house, 0, 5, 3, 2)
    shrine.alpha_composite(arch, (16, 0))
    statue_orb = crop_grid(t_house, 3, 19, 2, 2)
    shrine.alpha_composite(statue_orb, (32, 26))
    incense = crop_grid(t_elem, 8, 1, 1, 1)
    shrine.alpha_composite(incense, (48, 84))
    shrine.save(os.path.join(out_dir, "ancient_shrine.png"))

    # 4) 青玄宗迎仙山门 sect_gate.png (160x128: 登仙大石阶+青玉山门栏阙+左右护法石像+旌旗)
    gate = Image.new("RGBA", (160, 128), (0, 0, 0, 0))
    big_stairs = crop_grid(t_house, 10, 15, 3, 3)
    gate.alpha_composite(big_stairs, (32, 36))
    iron_gate = crop_grid(t_house, 9, 11, 5, 3)
    gate.alpha_composite(iron_gate, (0, 4))
    guard_statue = crop_grid(t_house, 5, 17, 2, 2)
    gate.alpha_composite(guard_statue, (0, 56))
    gate.alpha_composite(guard_statue, (96, 56))
    flag_frame = crop_grid(t_flag_b, 0, 0, 1, 1)
    gate.alpha_composite(flag_frame, (18, 0))
    gate.alpha_composite(flag_frame, (110, 0))
    gate.save(os.path.join(out_dir, "sect_gate.png"))

    # 5) 古修洞府封印石门 cave_portal.png (128x96)
    portal = Image.new("RGBA", (128, 96), (0, 0, 0, 0))
    cave_mouth = crop_grid(t_house, 3, 8, 3, 2)
    portal.alpha_composite(cave_mouth, (16, 24))
    stone_arch = crop_grid(t_house, 29, 20, 4, 3)
    portal.alpha_composite(stone_arch, (0, 0))
    portal.save(os.path.join(out_dir, "cave_portal.png"))

    # 6) 苍松、灵树、仙桃树、翠竹与山岩
    crop_grid(t_nature, 0, 2, 4, 3).save(os.path.join(out_dir, "pine_tree.png"))
    crop_grid(t_nature, 3, 18, 3, 3).save(os.path.join(out_dir, "spirit_tree.png"))
    crop_grid(t_nature, 0, 18, 3, 3).save(os.path.join(out_dir, "peach_tree.png"))
    crop_grid(t_nature, 14, 16, 2, 2).save(os.path.join(out_dir, "rock_boulder.png"))

    bamboo = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
    stalk_tall = crop_grid(t_nature, 11, 8, 1, 3)
    stalk_short = crop_grid(t_nature, 12, 9, 1, 2)
    bamboo.alpha_composite(stalk_tall, (14, 0))
    bamboo.alpha_composite(stalk_tall, (30, 4))
    bamboo.alpha_composite(stalk_short, (2, 32))
    bamboo.save(os.path.join(out_dir, "bamboo_clump.png"))

    # 7) 凡药、灵草、灵矿脉、宝箱、蒲团、丹炉、器炉、告示牌
    crop_grid(t_nature, 1, 11, 1, 1).save(os.path.join(out_dir, "mortal_herb_node.png"))

    sherb = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    sherb.alpha_composite(crop_grid(t_nature, 6, 11, 1, 1), (0, 0))
    sherb.save(os.path.join(out_dir, "spirit_herb_node.png"))

    crop_grid(t_nature, 7, 16, 2, 2).save(os.path.join(out_dir, "ore_vein_node.png"))
    crop_grid(t_elem, 6, 0, 1, 1).save(os.path.join(out_dir, "chest_closed.png"))
    crop_grid(t_elem, 7, 0, 1, 1).save(os.path.join(out_dir, "chest_open.png"))
    crop_grid(t_elem, 8, 3, 1, 1).save(os.path.join(out_dir, "meditation_mat.png"))
    crop_grid(t_elem, 11, 1, 3, 1).save(os.path.join(out_dir, "notice_board.png"))
    crop_grid(t_house, 31, 12, 2, 3).save(os.path.join(out_dir, "alchemy_furnace.png"))
    crop_grid(t_house, 29, 13, 2, 2).save(os.path.join(out_dir, "forging_anvil.png"))

    # 8) 古修洞府五行宝珠石碑 (金0, 木1, 水2, 火3, 土4) & 毒刺地砖机关
    # TilesetDungeon row 2: x=3(灰土), 4(蓝水), 5(白金), 6(赤火), 7(黄琥珀); 另取翠绿水晶嵌合木碑
    p_gold = crop_grid(t_dung, 5, 2, 1, 1)
    p_water = crop_grid(t_dung, 4, 2, 1, 1)
    p_fire = crop_grid(t_dung, 6, 2, 1, 1)
    p_earth = crop_grid(t_dung, 7, 2, 1, 1)
    p_wood = crop_grid(t_dung, 3, 2, 1, 1)
    green_gem = crop_grid(t_nature, 3, 15, 1, 1)
    p_wood.alpha_composite(green_gem, (0, -2))
    make_strip([p_gold, p_wood, p_water, p_fire, p_earth]).save(os.path.join(out_dir, "element_pillar.png"))

    trap_dormant = crop_grid(t_dung, 5, 1, 1, 1)
    trap_active = crop_grid(t_dung, 4, 1, 1, 1)
    make_strip([trap_dormant, trap_active]).save(os.path.join(out_dir, "trap_tile.png"))


# =====================================================================
# 3. 角色四方向行走图集重排与高清像素头像集成
# =====================================================================
def convert_char_sheet(actor_folder: str, out_sprite_name: str, out_portrait_name: str):
    char_dir = os.path.join(ASSETS, "characters")
    port_dir = os.path.join(ASSETS, "portraits")
    os.makedirs(char_dir, exist_ok=True)
    os.makedirs(port_dir, exist_ok=True)

    src = raw_img(f"Actor/Characters/{actor_folder}/SpriteSheet.png")
    # Ninja Adventure 列序: col0=Down, col1=Up, col2=Left, col3=Right; 行0..3为四帧步态
    # 游戏引擎期望行序: row0=Down, row1=Left, row2=Right, row3=Up; 列0..3为四帧步态
    col_for_engine_row = {0: 0, 1: 2, 2: 3, 3: 1}
    out = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for eng_row, src_col in col_for_engine_row.items():
        for step_col in range(4):
            tile = crop_grid(src, src_col, step_col, 1, 1, scale=2)
            out.paste(tile, (step_col * 32, eng_row * 32))
    out.save(os.path.join(char_dir, out_sprite_name))

    face_rel = f"Actor/Characters/{actor_folder}/Faceset.png"
    face_full = os.path.join(RAW, face_rel.replace("/", os.sep))
    if os.path.exists(face_full):
        fim = Image.open(face_full).convert("RGBA")
        fim = fim.resize((fim.width * 2, fim.height * 2), Image.NEAREST)
        fim.save(os.path.join(port_dir, out_portrait_name))


def integrate_characters_and_monsters():
    mapping = [
        ("Boy", "player_mortal.png", "player_mortal.png"),
        ("SamuraiBlue", "player_cultivator.png", "player_cultivator.png"),
        ("OldMan", "npc_elder.png", "elder_chen.png"),
        ("Master", "npc_taoist.png", "taoist_xuanchen.png"),
        ("Hunter", "npc_villager.png", "villager_ahu.png"),
        ("Monk2", "npc_physician.png", "physician_lin.png"),
        ("Noble", "npc_merchant.png", "master_wanbao.png"),
        ("Princess", "npc_alchemist.png", "alchemist_su.png"),
        ("Knight", "npc_smith.png", "smith_tie.png"),
        ("Samurai", "npc_sect_envoy.png", "envoy_ling.png"),
    ]
    for folder, sname, pname in mapping:
        convert_char_sheet(folder, sname, pname)

    # 妖兽与敌人 4帧水平动画条带 (兼容 EnemyActor hframes=4)
    mon_dir = os.path.join(ASSETS, "monsters")
    os.makedirs(mon_dir, exist_ok=True)

    def convert_4frame_monster(rel_sheet: str, out_name: str, scale: int = 2):
        im = raw_img(rel_sheet)
        # 取正面/侧面行走4帧 (col=0, row=0..3)
        frames = [crop_grid(im, 0, r, 1, 1, scale=scale) for r in range(4)]
        make_strip(frames).save(os.path.join(mon_dir, out_name))

    convert_4frame_monster("Actor/Monsters/Beast/Beast.png", "monster_boar.png", 2)
    convert_4frame_monster("Actor/Monsters/Beast2/Beast2.png", "monster_wolf.png", 2)
    convert_4frame_monster("Actor/Monsters/Snake3/Snake3.png", "monster_serpent.png", 2)
    convert_4frame_monster("Actor/Characters/GoldStatue/SpriteSheet.png", "monster_puppet.png", 2)
    convert_4frame_monster("Actor/Characters/SorcererBlack/SpriteSheet.png", "monster_rogue.png", 2)

    # 森林守护 Boss 千年巨竹木妖 (GiantBamboo/Idle.png: 6帧 62x62 -> 取前4帧)
    gb = raw_img("Actor/Boss/GiantBamboo/Idle.png")
    fw = gb.width // 6
    fh = gb.height
    b_frames = [gb.crop((i * fw, 0, (i + 1) * fw, fh)) for i in range(4)]
    make_strip(b_frames).save(os.path.join(mon_dir, "monster_treant.png"))


# =====================================================================
# 4. 法术特效、28种物品图标、UI九宫格木竹边框、主菜单原画与原声音乐集成
# =====================================================================
def integrate_fx_icons_ui_audio():
    fx_dir = os.path.join(ASSETS, "effects")
    ic_dir = os.path.join(ASSETS, "icons")
    ui_dir = os.path.join(ASSETS, "ui")
    au_dir = os.path.join(ASSETS, "audio")
    for d in (fx_dir, ic_dir, ui_dir, au_dir):
        os.makedirs(d, exist_ok=True)

    # 飞剑: 旋转水平向右的精绘像素名刀 Katana + 剑气微光
    kat = raw_img("Items/Weapons/Katana/Sprite.png").rotate(-90, expand=True)
    kat = kat.resize((kat.width * 2, kat.height * 2), Image.NEAREST)
    fsw = Image.new("RGBA", (36, 18), (0, 0, 0, 0))
    fsw.alpha_composite(kat, ((36 - kat.width) // 2, (18 - kat.height) // 2))
    fsw.save(os.path.join(fx_dir, "flying_sword.png"))

    # 剑气斩弧 (SlashCurved 第2帧)
    sl_sheet = raw_img("FX/SlashFx/SlashCurved/SpriteSheet.png")
    sl_sheet.crop((32, 0, 64, 32)).resize((40, 40), Image.NEAREST).save(os.path.join(fx_dir, "slash_arc.png"))

    # 五行法术弹与灵符
    raw_img("FX/Projectile/ShurikenMagic.png").crop((0, 0, 16, 16)).resize((28, 28), Image.NEAREST).save(os.path.join(fx_dir, "spell_gold.png"))
    raw_img("FX/Projectile/PlantSpike.png").crop((0, 0, 24, 20)).resize((32, 26), Image.NEAREST).save(os.path.join(fx_dir, "spell_wood.png"))
    raw_img("FX/Projectile/IceSpike.png").crop((0, 0, 18, 10)).resize((32, 18), Image.NEAREST).save(os.path.join(fx_dir, "spell_water.png"))
    raw_img("FX/Projectile/Fireball.png").crop((0, 0, 16, 16)).resize((28, 28), Image.NEAREST).save(os.path.join(fx_dir, "spell_fire.png"))
    raw_img("FX/Projectile/SpriteSheetRock.png").crop((0, 0, 16, 16)).resize((28, 28), Image.NEAREST).save(os.path.join(fx_dir, "spell_earth.png"))
    raw_img("Items/Scroll/ScrollFire.png").resize((26, 26), Image.NEAREST).save(os.path.join(fx_dir, "talisman_proj.png"))

    # 护盾与打坐灵环
    sh_sheet = raw_img("FX/Magic/Shield/SpriteSheetBlue.png")
    sh_fw = sh_sheet.width // 6
    sh_sheet.crop((sh_fw * 2, 0, sh_fw * 3, sh_sheet.height)).resize((48, 48), Image.NEAREST).save(os.path.join(fx_dir, "shield_aura.png"))

    sp_sheet = raw_img("FX/Magic/Circle/SpriteSheetSpark.png")
    sp_fw = sp_sheet.width // 4
    sp_sheet.crop((sp_fw, 0, sp_fw * 2, sp_sheet.height)).resize((48, 48), Image.NEAREST).save(os.path.join(fx_dir, "meditate_aura.png"))

    # 28 种精细 CC0 像素物品图标 (统一居中在 32x32 透明底上)
    icon_sources = {
        "herb_common.png": "Items/Resource/Grass.png",
        "herb_spirit.png": "Items/Food/TeaLeaf.png",
        "herb_crimson.png": "Items/Potion/Heart.png",
        "ore_iron.png": "Items/Resource/Rock.png",
        "ore_spirit.png": "Items/Resource/BarMithril.png",
        "spirit_wood.png": "Items/Resource/Branch.png",
        "monster_core.png": "Items/Resource/GemRed.png",
        "monster_fang.png": "Items/Resource/feather.png",
        "stone_chipped.png": "Items/Resource/Water.png",
        "stone_low.png": "Items/Resource/GemGreen.png",
        "stone_mid.png": "Items/Resource/GemYellow.png",
        "stone_high.png": "Items/Resource/GemPurple.png",
        "pill_qi.png": "Items/Potion/WaterPot.png",
        "pill_heal.png": "Items/Potion/LifePot.png",
        "pill_breakthrough.png": "Items/Object/Gourd.png",
        "pill_mind.png": "Items/Potion/MilkPot.png",
        "talisman_fire.png": "Items/Scroll/ScrollFire.png",
        "talisman_speed.png": "Items/Scroll/ScrollIce.png",
        "talisman_shield.png": "Items/Scroll/ScrollRock.png",
        "sword_iron.png": "Items/Weapons/Sword/Sprite.png",
        "sword_cyan.png": "Items/Weapons/Katana/Sprite.png",
        "sword_ancient.png": "Items/Weapons/BigSword/Sprite.png",
        "mirror_defense.png": "Items/Treasure/GoldCoin.png",
        "manual_basic.png": "Items/Scroll/Scroll.png",
        "manual_element.png": "Items/Object/Book.png",
        "manual_ancient.png": "Items/Scroll/ScrollThunder.png",
        "map_fragment.png": "Items/Other/Letter.png",
        "sect_token.png": "Items/Other/Stamp.png",
    }
    for out_ic, src_rel in icon_sources.items():
        im = raw_img(src_rel)
        im2 = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        ox = max(0, (32 - im2.width) // 2)
        oy = max(0, (32 - im2.height) // 2)
        canvas.alpha_composite(im2.crop((0, 0, min(32, im2.width), min(32, im2.height))), (ox, oy))
        canvas.save(os.path.join(ic_dir, out_ic))

    # UI 东方木纹/翠竹九宫格纹理 & 主菜单原画背景
    for ui_rel, dst_name in [
        ("Ui/Theme/Theme Wood/nine_path_panel.png", "wood_panel.png"),
        ("Ui/Theme/Theme Wood/nine_path_bg_2.png", "wood_bg.png"),
        ("Ui/Theme/Theme Wood/button_normal.png", "btn_normal.png"),
        ("Ui/Theme/Theme Wood/button_hover.png", "btn_hover.png"),
        ("Ui/Theme/Theme Wood/button_pressed.png", "btn_pressed.png"),
        ("Ui/Theme/Theme Wood/inventory_cell.png", "slot_bg.png"),
        ("Ui/Theme/Wip/ThemeBamboo/nine_path_panel.png", "bamboo_panel.png"),
        ("Ui/Dialog/FacesetBox.png", "faceset_box.png"),
    ]:
        im = raw_img(ui_rel)
        im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(ui_dir, dst_name))

    if os.path.exists(TITLE_SRC):
        tbg = Image.open(TITLE_SRC).convert("RGBA")
        tbg.resize((1280, 720), Image.LANCZOS).save(os.path.join(ui_dir, "title_bg.png"))
        # 截取仙亭与青云群峰作为 64x64 窗口图标
        w, h = tbg.size
        sq = min(w, h)
        tbg.crop((0, 0, sq, sq)).resize((64, 64), Image.LANCZOS).save(os.path.join(ui_dir, "icon.png"))

    # CC0 专业 RPG 原声配乐 (.ogg) 与音效 (.wav)
    audio_copies = {
        "Audio/Musics/33 - Calm Village.ogg": "bgm_peaceful.ogg",
        "Audio/Musics/12 - Temple.ogg": "bgm_market.ogg",
        "Audio/Musics/2 - The Cave.ogg": "bgm_cave.ogg",
        "Audio/Musics/13 - Mystical.ogg": "bgm_title.ogg",
        "Audio/Sounds/Whoosh & Slash/Slash2.wav": "sfx_attack.wav",
        "Audio/Sounds/Whoosh & Slash/Sword2.wav": "sfx_sword_fly.wav",
        "Audio/Sounds/Magic & Skill/Magic2.wav": "sfx_spell.wav",
        "Audio/Sounds/Hit & Impact/Hit2.wav": "sfx_hit.wav",
        "Audio/Sounds/Bonus/Coin2.wav": "sfx_pickup.wav",
        "Audio/Sounds/Magic & Skill/Spirit.wav": "sfx_meditate.wav",
        "Audio/Jingles/LevelUp1.wav": "sfx_breakthrough.wav",
        "Audio/Jingles/Success1.wav": "sfx_craft.wav",
        "Audio/Sounds/Menu/Accept2.wav": "sfx_ui_click.wav",
    }
    for s_rel, d_name in audio_copies.items():
        s_full = os.path.join(RAW, s_rel.replace("/", os.sep))
        if os.path.exists(s_full):
            shutil.copyfile(s_full, os.path.join(au_dir, d_name))


def write_license_doc():
    lic_path = os.path.join(ASSETS, "THIRD_PARTY_LICENSES.md")
    with open(lic_path, "w", encoding="utf-8") as f:
        f.write("""# 第三方开源美术与音频资产许可声明 (THIRD_PARTY_LICENSES.md)

## 1. Ninja Adventure Asset Pack
- **作者 (Authors)**：Pixel-Boy and AAA
- **官方主页**：https://pixel-boy.itch.io/ninja-adventure-asset-pack / https://github.com/pixel-boy/NinjaAdventure
- **开源许可证 (License)**：**Creative Commons Zero v1.0 Universal (CC0 1.0 Public Domain)**
- **权利说明**：该资源包已由原作者正式释出至公共领域（CC0 1.0），允许在个人及商业项目中自由复制、修改、重排与分发。
- **使用范围**：地形瓦片、东方屋檐建筑、草木矿石、角色四方向行走序列帧与角色头像（Faceset）、妖兽与守护 Boss 序列帧、刀剑丹药卷轴图标、法术特效、木纹/翠竹 UI 组件及 OGG/WAV 配乐音效。

## 2. 主菜单仙侠云海像素背景图 (`assets/ui/title_bg.png`)
- **来源**：本项目专属生成像素原画，无第三方版权限制。
""")


if __name__ == "__main__":
    integrate_tilesets()
    integrate_environments()
    integrate_characters_and_monsters()
    integrate_fx_icons_ui_audio()
    write_license_doc()
    print("CC0 Ninja Adventure pixel art & audio assets fully integrated!")
