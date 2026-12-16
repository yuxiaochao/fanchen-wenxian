#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
从 GitHub API 高速并行拉取 CC0 1.0 (Public Domain) 开源像素美术与音效包 Ninja Adventure (by Pixel-Boy & AAA)
"""

import concurrent.futures
import json
import os
import subprocess
import urllib.request

TREE_JSON = r"D:\项目\游戏\.tools\ninja_tree.json"
OUT_ROOT = r"D:\项目\游戏\.tools\cc0_raw"
REPO = "discover3d/DejanPopov__NinjaAdventure-Godot4.4-GDscript"

WANTED_PREFIXES = (
    "Assets/Backgrounds/Tilesets/",
    "Assets/Backgrounds/Animated/Flower/",
    "Assets/Backgrounds/Animated/Plant/",
    "Assets/Backgrounds/Animated/Water Ripples/",
    "Assets/Backgrounds/Animated/Flag/",
    "Assets/Items/Food/TeaLeaf.png",
    "Assets/Items/Object/",
    "Assets/Items/Other/",
    "Assets/Items/Potion/",
    "Assets/Items/Resource/",
    "Assets/Items/Scroll/",
    "Assets/Items/Treasure/",
    "Assets/Items/Weapons/AxeTool/",
    "Assets/Items/Weapons/Sword/",
    "Assets/Items/Weapons/Sword2/",
    "Assets/Items/Weapons/Katana/",
    "Assets/Items/Weapons/BigSword/",
    "Assets/Items/Weapons/MagicWand/",
    "Assets/FX/Projectile/",
    "Assets/FX/SlashFx/SlashCurved/",
    "Assets/FX/Magic/Aura/",
    "Assets/FX/Magic/Shield/",
    "Assets/FX/Magic/Circle/",
    "Assets/FX/Elemental/Flam/",
    "Assets/FX/Elemental/Ice/",
    "Assets/FX/Elemental/Plant/",
    "Assets/FX/Elemental/Thunder/",
    "Assets/Ui/Dialog/",
    "Assets/Ui/Theme/Theme Wood/",
    "Assets/Ui/Theme/Wip/ThemeBamboo/",
)

WANTED_ACTORS = (
    "Assets/Actor/Characters/Villager/",
    "Assets/Actor/Characters/Villager2/",
    "Assets/Actor/Characters/Boy/",
    "Assets/Actor/Characters/SamuraiBlue/",
    "Assets/Actor/Characters/Samurai/",
    "Assets/Actor/Characters/Master/",
    "Assets/Actor/Characters/Monk/",
    "Assets/Actor/Characters/Monk2/",
    "Assets/Actor/Characters/OldMan/",
    "Assets/Actor/Characters/OldMan2/",
    "Assets/Actor/Characters/Hunter/",
    "Assets/Actor/Characters/Noble/",
    "Assets/Actor/Characters/Princess/",
    "Assets/Actor/Characters/Knight/",
    "Assets/Actor/Characters/KnightGold/",
    "Assets/Actor/Characters/GoldStatue/",
    "Assets/Actor/Characters/SorcererBlack/",
    "Assets/Actor/Characters/NinjaRed/",
    "Assets/Actor/Animals/Pig/",
    "Assets/Actor/Monsters/Beast/",
    "Assets/Actor/Monsters/Beast2/",
    "Assets/Actor/Monsters/Snake/",
    "Assets/Actor/Monsters/Snake3/",
    "Assets/Actor/Monsters/Bamboo/",
    "Assets/Actor/Monsters/Spirit/",
    "Assets/Actor/Boss/GiantBamboo/",
    "Assets/Actor/Boss/DemonCyclop/",
)

WANTED_AUDIO = {
    "Assets/Audio/Musics/33 - Calm Village.ogg",
    "Assets/Audio/Musics/12 - Temple.ogg",
    "Assets/Audio/Musics/2 - The Cave.ogg",
    "Assets/Audio/Musics/13 - Mystical.ogg",
    "Assets/Audio/Sounds/Whoosh & Slash/Slash2.wav",
    "Assets/Audio/Sounds/Whoosh & Slash/Sword2.wav",
    "Assets/Audio/Sounds/Whoosh & Slash/Launch.wav",
    "Assets/Audio/Sounds/Magic & Skill/Magic2.wav",
    "Assets/Audio/Sounds/Magic & Skill/Heal2.wav",
    "Assets/Audio/Sounds/Magic & Skill/Spirit.wav",
    "Assets/Audio/Sounds/Hit & Impact/Hit2.wav",
    "Assets/Audio/Sounds/Bonus/Coin2.wav",
    "Assets/Audio/Sounds/Bonus/PowerUp1.wav",
    "Assets/Audio/Sounds/Menu/Accept2.wav",
    "Assets/Audio/Jingles/LevelUp1.wav",
    "Assets/Audio/Jingles/Success1.wav",
}


def should_pick(path: str) -> bool:
    if path.endswith(".import") or path.endswith(".gif"):
        return False
    if path in WANTED_AUDIO:
        return True
    if any(path.startswith(p) for p in WANTED_PREFIXES):
        return True
    for a in WANTED_ACTORS:
        if path.startswith(a):
            # 只取主图集 SpriteSheet / Faceset / Idle / Walk / Beast*.png，跳过拆散小图加速拉取
            sub = path[len(a):]
            if "/" not in sub and sub.endswith(".png"):
                return True
    return False


def main():
    token = subprocess.check_output(["gh", "auth", "token"], text=True).strip()
    tree = json.load(open(TREE_JSON, encoding="utf-8"))["tree"]
    targets = [x for x in tree if x["type"] == "blob" and should_pick(x["path"])]
    print(f"Downloading {len(targets)} verified CC0 asset files via GitHub API...")

    def fetch_one(item):
        rel = item["path"]
        sha = item["sha"]
        dest = os.path.join(OUT_ROOT, rel.replace("/", os.sep))
        if os.path.exists(dest) and os.path.getsize(dest) > 0:
            return rel
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        url = f"https://api.github.com/repos/{REPO}/git/blobs/{sha}"
        req = urllib.request.Request(url, headers={
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github.raw",
            "User-Agent": "fanchen-wenxian-asset-fetcher"
        })
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = resp.read()
        with open(dest, "wb") as f:
            f.write(data)
        return rel

    done = 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=16) as ex:
        for _ in ex.map(fetch_one, targets):
            done += 1
            if done % 25 == 0 or done == len(targets):
                print(f"  Progress: {done}/{len(targets)}")
    print("All CC0 assets downloaded successfully!")


if __name__ == "__main__":
    main()
