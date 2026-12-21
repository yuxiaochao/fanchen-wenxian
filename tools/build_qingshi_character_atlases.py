"""Compile approved transparent character sheets into 32×48 Godot frames.

Usage: python tools/build_qingshi_character_atlases.py npc.png mortal.png cultivator.png
Requires Pillow. This utility is not required to run or export the game.
"""
from pathlib import Path
import argparse
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def get_sprite(sheet: Image.Image, x: int, y: int, rows: int) -> Image.Image:
    w, h = sheet.size
    cell = sheet.crop((w * x // 4, h * y // rows, w * (x + 1) // 4, h * (y + 1) // rows))
    alpha = cell.getchannel("A").point(lambda v: 255 if v >= 155 else 0)
    box = alpha.getbbox()
    if not box or (box[3] - box[1]) <= cell.height // 2:
        raise ValueError(f"Missing or incomplete sprite in row {y + 1}, column {x + 1}")
    cell.putalpha(alpha)
    return cell.crop(box)


def game_frame(sprite: Image.Image, height: int) -> Image.Image:
    width = round(height * sprite.width / sprite.height)
    if not 10 <= width <= 28:
        raise ValueError(f"Sprite width {width} does not fit a 32 px frame")
    scaled = sprite.resize((width, height), Image.Resampling.BOX)
    alpha = scaled.getchannel("A").point(lambda v: 255 if v >= 140 else 0)
    scaled.putalpha(alpha)
    clean = Image.new("RGBA", scaled.size)
    clean.paste(scaled, (0, 0), alpha)
    return clean


def save_portrait(sprite: Image.Image, name: str) -> None:
    bust = sprite.crop((0, 0, sprite.width, round(sprite.height * 0.59)))
    bust.thumbnail((116, 116), Image.Resampling.LANCZOS)
    portrait = Image.new("RGBA", (128, 128))
    portrait.alpha_composite(bust, ((128 - bust.width) // 2, 128 - bust.height))
    portrait.save(ROOT / "assets/portraits" / f"{name}.png", optimize=True)


def compile_npcs(path: Path) -> None:
    sheet = Image.open(path).convert("RGBA")
    for y, name, height in ((0, "elder_chen_qingshi", 40), (1, "taoist_xuanchen_qingshi", 44)):
        atlas = Image.new("RGBA", (32, 48 * 4))
        for x in range(4):
            sprite = get_sprite(sheet, x, y, 2)
            frame = game_frame(sprite, height)
            atlas.paste(frame, ((32 - frame.width) // 2, 48 * x + 44 - height))
            if x == 0:
                save_portrait(sprite, name)
        atlas.save(ROOT / "assets/characters" / f"{name}.png", optimize=True)


def compile_hero(path: Path, name: str) -> None:
    sheet = Image.open(path).convert("RGBA")
    atlas = Image.new("RGBA", (128, 192))
    for y in range(4):
        for x in range(4):
            sprite = get_sprite(sheet, x, y, 4)
            # 偶数列是静止/过渡；交替行走帧保持同一足底，防止格间片段抖动。
            height = 40 if x in (0, 2) else 41
            frame = game_frame(sprite, height)
            atlas.paste(frame, (32 * x + (32 - frame.width) // 2, 48 * y + 42 - height))
            if x == 0 and y == 0:
                save_portrait(sprite, name)
    atlas.save(ROOT / "assets/characters" / f"{name}.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("npc", type=Path)
    parser.add_argument("mortal", type=Path)
    parser.add_argument("cultivator", type=Path)
    args = parser.parse_args()
    compile_npcs(args.npc)
    compile_hero(args.mortal, "player_mortal")
    compile_hero(args.cultivator, "player_cultivator")
