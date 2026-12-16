"""
Stage B Round-2 Art Verification Pipeline (Batch 2: Protagonist Lin Fan - Mortal Stage)
Processes ChatGPT's original protagonist design sheet WITHOUT redrawing any character pixels:
  1. Archives the untouched original sheet as lossless PNG: assets/raw/chatgpt_protagonist_batch2_raw.png
  2. Extracts 4-direction Idle (4 frames) and 4-direction Walk (4 dirs x 4 frames = 16 frames)
     from exact verified cell bounds using cell-local boundary BFS flood-fill
     (protects dark hair/boots against the dark slate sheet background)
  3. Standardizes every frame onto a 32x48 transparent canvas with unified foot-center anchor (16, 46)
     to prevent vertical jitter during animation playback
  4. Notes raw-sheet issues transparently in metadata JSON (e.g., Idle Left facing right in raw sheet,
     Idle vs Walk height variance, baked VFX on Attack/Meditate/Gather)
  5. Outputs:
       - assets/art_test/protagonist_batch2/player_mortal_idle_walk_v3.png (128x240, 4 cols x 5 rows)
       - assets/art_test/protagonist_batch2/protagonist_batch2_meta.json
       - docs/screenshots/art_test_batch2/04_walk_4dir_animation.gif (animated 4-dir walk preview)
"""
import json
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = r"D:\项目\游戏\fanchen-wenxian"
RAW_PNG = os.path.join(PROJECT_ROOT, "assets", "raw", "chatgpt_protagonist_batch2_raw.png")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "art_test", "protagonist_batch2")
SHOT_DIR = os.path.join(PROJECT_ROOT, "docs", "screenshots", "art_test_batch2")

FRAME_W = 32
FRAME_H = 48
FOOT_Y = 46  # Unified ground-contact baseline inside 32x48 frame

# Verified cell bounding boxes on the 1024x682 raw sheet
# Note: Idle cell 3 (labeled '←左' on sheet) faces RIGHT in the raw sheet; we record that in audit!
IDLE_CELLS = {
    "down":  (244, 88, 282, 148),
    "right": (284, 88, 320, 148),
    "up":    (322, 88, 358, 148),
    "left_raw": (362, 88, 399, 148),  # Audit: faces right in raw sheet
}

# Walk 4x4 grid cells on the 1024x682 raw sheet (rows: down, right, up, left)
WALK_ROWS = {
    "down":  [(478, 80, 520, 128), (528, 80, 570, 128), (578, 80, 620, 128), (628, 80, 670, 128)],
    "right": [(478, 126, 524, 170), (528, 126, 574, 170), (578, 126, 624, 170), (628, 126, 670, 170)],
    "up":    [(478, 169, 520, 215), (528, 169, 570, 215), (578, 169, 620, 215), (628, 169, 670, 215)],
    "left":  [(478, 213, 524, 260), (528, 213, 574, 260), (578, 213, 624, 260), (628, 213, 670, 260)],
}


def extract_sprite_from_cell(cell_rgb: np.ndarray, tol: int = 11) -> np.ndarray:
    """
    Boundary BFS flood-fill using the cell's own corner median as background color.
    Uses cool-slate chromaticity check (B - R >= 1) in addition to RGB distance so
    warm dark-brown hair pixels are NEVER eaten even when brightness matches the slate bg.
    """
    h, w, _ = cell_rgb.shape
    border = np.concatenate([
        cell_rgb[0, :, :],
        cell_rgb[-1, :, :],
        cell_rgb[:, 0, :],
        cell_rgb[:, -1, :],
    ], axis=0)
    bg_color = np.median(border, axis=0).astype(np.int16)

    rgb16 = cell_rgb.astype(np.int16)
    diff = np.abs(rgb16 - bg_color).max(axis=2)
    # Background is cool slate (B > R), while hair/outlines are warm brown/neutral (R >= B)
    is_cool_slate = (rgb16[:, :, 2] - rgb16[:, :, 0]) >= 2
    bg_candidate = (diff <= tol) & is_cool_slate

    is_bg = np.zeros((h, w), dtype=bool)
    q = deque()

    for x in range(w):
        if bg_candidate[0, x]:
            is_bg[0, x] = True
            q.append((0, x))
        if bg_candidate[h - 1, x]:
            is_bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if bg_candidate[y, 0] and not is_bg[y, 0]:
            is_bg[y, 0] = True
            q.append((y, 0))
        if bg_candidate[y, w - 1] and not is_bg[y, w - 1]:
            is_bg[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not is_bg[ny, nx]:
                if bg_candidate[ny, nx]:
                    is_bg[ny, nx] = True
                    q.append((ny, nx))

    fg = ~is_bg
    # Keep only the largest connected component (character body) so stray 1-2px dots are dropped
    vis = np.zeros((h, w), dtype=bool)
    best_pts = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not vis[y, x]:
                cq = deque([(y, x)])
                vis[y, x] = True
                pts = []
                while cq:
                    cy, cx = cq.popleft()
                    pts.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            cq.append((ny, nx))
                if len(pts) > len(best_pts):
                    best_pts = pts

    clean_fg = np.zeros((h, w), dtype=bool)
    if best_pts:
        ys, xs = zip(*best_pts)
        clean_fg[ys, xs] = True

    # Gentle 1px cool-slate fringe cleanup only on pixels touching exterior with strong slate tint
    bg_final = ~clean_fg
    padded_bg = np.pad(bg_final, 1, mode="constant", constant_values=True)
    touches_bg = (
        padded_bg[:-2, 1:-1] | padded_bg[2:, 1:-1] | padded_bg[1:-1, :-2] | padded_bg[1:-1, 2:]
    )
    fringe = clean_fg & touches_bg & (diff <= tol + 4) & ((rgb16[:, :, 2] - rgb16[:, :, 0]) >= 3)
    clean_fg[fringe] = False

    alpha = np.where(clean_fg, 255, 0).astype(np.uint8)
    rgba = np.dstack([cell_rgb, alpha])
    ys, xs = np.where(alpha > 0)
    if len(ys) == 0:
        return np.zeros((1, 1, 4), dtype=np.uint8)
    return rgba[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]


def place_on_frame(rgba: np.ndarray, max_h: int = 44) -> tuple[Image.Image, list[int]]:
    """
    Place extracted sprite onto a 32x48 transparent frame with unified foot-center anchor (16, 46).
    If sprite exceeds max_h (e.g. Idle 48-50px), gently fit to max_h preserving aspect ratio via NEAREST
    only when strictly necessary to prevent head clipping.
    """
    im = Image.fromarray(rgba, mode="RGBA")
    raw_size = [im.width, im.height]
    if im.height > max_h or im.width > FRAME_W - 2:
        ratio = min((FRAME_W - 2) / im.width, max_h / im.height)
        nw = max(1, int(round(im.width * ratio)))
        nh = max(1, int(round(im.height * ratio)))
        im = im.resize((nw, nh), Image.Resampling.NEAREST)

    frame = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    px = (FRAME_W - im.width) // 2
    py = FOOT_Y - im.height
    frame.paste(im, (px, py))
    return frame, raw_size


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(SHOT_DIR, exist_ok=True)

    raw_im = Image.open(RAW_PNG).convert("RGB")
    raw_arr = np.array(raw_im)

    # Combined sheet: 4 columns x 5 rows (128x240)
    # Row 0: Idle  [col0=down, col1=left(mirrored from right due to raw direction bug), col2=right, col3=up]
    # Row 1: Walk Down  (4 frames)
    # Row 2: Walk Left  (4 frames)
    # Row 3: Walk Right (4 frames)
    # Row 4: Walk Up    (4 frames)
    sheet = Image.new("RGBA", (FRAME_W * 4, FRAME_H * 5), (0, 0, 0, 0))
    extracted_dims = {"idle": {}, "walk": {}}

    # Row 0: Idle
    idle_down_rgba = extract_sprite_from_cell(raw_arr[IDLE_CELLS["down"][1]:IDLE_CELLS["down"][3], IDLE_CELLS["down"][0]:IDLE_CELLS["down"][2]])
    idle_right_rgba = extract_sprite_from_cell(raw_arr[IDLE_CELLS["right"][1]:IDLE_CELLS["right"][3], IDLE_CELLS["right"][0]:IDLE_CELLS["right"][2]])
    idle_up_rgba = extract_sprite_from_cell(raw_arr[IDLE_CELLS["up"][1]:IDLE_CELLS["up"][3], IDLE_CELLS["up"][0]:IDLE_CELLS["up"][2]])
    idle_left_raw_rgba = extract_sprite_from_cell(raw_arr[IDLE_CELLS["left_raw"][1]:IDLE_CELLS["left_raw"][3], IDLE_CELLS["left_raw"][0]:IDLE_CELLS["left_raw"][2]])

    # Fit Idle to max_h=43 so height aligns cleanly with Walk (~40-41px) without jarring shrink
    f_down, sz_down = place_on_frame(idle_down_rgba, max_h=43)
    f_right, sz_right = place_on_frame(idle_right_rgba, max_h=43)
    f_up, sz_up = place_on_frame(idle_up_rgba, max_h=43)
    # Raw 'left' sprite faces RIGHT -> temporarily mirror 'right' for functional 4-dir test & flag clearly in audit
    f_left_temp = f_right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    _, sz_left_raw = place_on_frame(idle_left_raw_rgba, max_h=43)

    sheet.paste(f_down, (0 * FRAME_W, 0))
    sheet.paste(f_left_temp, (1 * FRAME_W, 0))
    sheet.paste(f_right, (2 * FRAME_W, 0))
    sheet.paste(f_up, (3 * FRAME_W, 0))
    extracted_dims["idle"] = {
        "down": sz_down,
        "right": sz_right,
        "up": sz_up,
        "left_raw_bug_facing_right": sz_left_raw,
    }

    # Rows 1..4: Walk in Godot standard order (down, left, right, up)
    walk_order = [("down", 1), ("left", 2), ("right", 3), ("up", 4)]
    walk_frames_by_dir = {}
    for dir_name, row_idx in walk_order:
        extracted_dims["walk"][dir_name] = []
        walk_frames_by_dir[dir_name] = []
        for col_idx, (x0, y0, x1, y1) in enumerate(WALK_ROWS[dir_name]):
            rgba = extract_sprite_from_cell(raw_arr[y0:y1, x0:x1])
            frame_im, rsz = place_on_frame(rgba, max_h=43)
            sheet.paste(frame_im, (col_idx * FRAME_W, row_idx * FRAME_H))
            extracted_dims["walk"][dir_name].append(rsz)
            walk_frames_by_dir[dir_name].append(frame_im)

    sheet_path = os.path.join(OUT_DIR, "player_mortal_idle_walk_v3.png")
    sheet.save(sheet_path, "PNG")
    print(f"[OK] Saved transparent SpriteSheet -> {sheet_path} ({sheet.width}x{sheet.height})")

    # Generate 4-direction animated walking preview GIF (4 panels side-by-side at 4x crisp NEAREST zoom)
    scale_gif = 4
    pad = 16
    panel_w = FRAME_W * scale_gif + pad * 2
    panel_h = FRAME_H * scale_gif + 44
    gif_w = panel_w * 4
    gif_h = panel_h
    gif_frames = []
    dir_labels = [("down", "DOWN"), ("left", "LEFT"), ("right", "RIGHT"), ("up", "UP")]

    for f_idx in range(4):
        canvas = Image.new("RGBA", (gif_w, gif_h), (48, 66, 52, 255))
        draw = ImageDraw.Draw(canvas)
        for p_idx, (dkey, dlabel) in enumerate(dir_labels):
            ox = p_idx * panel_w
            # Draw subtle tile floor & foot baseline guide
            draw.rectangle([ox + 8, 28, ox + panel_w - 8, gif_h - 10], fill=(74, 96, 68, 255), outline=(180, 160, 110, 255))
            base_y = 28 + FOOT_Y * scale_gif
            draw.line([ox + 16, base_y, ox + panel_w - 16, base_y], fill=(235, 200, 90, 200), width=1)
            draw.text((ox + panel_w // 2 - 22, 8), f"{dlabel} F{f_idx+1}", fill=(245, 235, 205, 255))

            spr = walk_frames_by_dir[dkey][f_idx]
            spr_big = spr.resize((FRAME_W * scale_gif, FRAME_H * scale_gif), Image.Resampling.NEAREST)
            canvas.alpha_composite(spr_big, (ox + pad, 28))
        gif_frames.append(canvas.convert("P", palette=Image.Palette.ADAPTIVE, colors=256))

    gif_path = os.path.join(SHOT_DIR, "04_walk_4dir_animation.gif")
    gif_frames[0].save(
        gif_path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=180,
        loop=0,
        optimize=False,
    )
    print(f"[OK] Saved 4-dir walking GIF -> {gif_path} ({gif_w}x{gif_h}, 4 frames @ 180ms)")

    # Write comprehensive metadata & honest raw-sheet audit JSON
    meta = {
        "raw_source": "res://assets/raw/chatgpt_protagonist_batch2_raw.png",
        "raw_dimensions": [raw_im.width, raw_im.height],
        "spritesheet": "res://assets/art_test/protagonist_batch2/player_mortal_idle_walk_v3.png",
        "sheet_size": [sheet.width, sheet.height],
        "frame_size": [FRAME_W, FRAME_H],
        "grid": {"cols": 4, "rows": 5},
        "anchor_px": [FRAME_W // 2, FOOT_Y],
        "sprite_offset_uncentered": [-(FRAME_W // 2), -FOOT_Y],
        "collision_circle_radius": 9.5,
        "animations": {
            "idle_down":  {"row": 0, "cols": [0], "fps": 1, "loop": True},
            "idle_left":  {"row": 0, "cols": [1], "fps": 1, "loop": True, "note": "Temp mirrored from idle_right because raw sheet '←左' faces right"},
            "idle_right": {"row": 0, "cols": [2], "fps": 1, "loop": True},
            "idle_up":    {"row": 0, "cols": [3], "fps": 1, "loop": True},
            "walk_down":  {"row": 1, "cols": [0, 1, 2, 3], "fps": 6, "loop": True},
            "walk_left":  {"row": 2, "cols": [0, 1, 2, 3], "fps": 6, "loop": True},
            "walk_right": {"row": 3, "cols": [0, 1, 2, 3], "fps": 6, "loop": True},
            "walk_up":    {"row": 4, "cols": [0, 1, 2, 3], "fps": 6, "loop": True},
        },
        "extracted_raw_frame_sizes": extracted_dims,
        "audit_findings": [
            "DIRECTION_ERROR: Raw sheet Idle 4th sprite (labeled '←左') actually faces RIGHT (identical direction to '→右'). Temporarily mirrored idle_right for live test; ChatGPT should provide an independent left-facing idle sprite.",
            "HEIGHT_POSTURE_MISMATCH: Raw Idle sprites are 47-50px tall, Walk Down/Up/Left are 39-41px tall, while Walk Right is only 33-37px tall (forward-leaning run pose rather than upright walk matching Walk Left).",
            "SUBTLE_STRIDE_DELTA: Walk Down and Walk Up 4-frame cycles have minimal foot/arm alternation (near-static pose with 1-2px micro-shifts); distinct left-step / contact / right-step / pass key poses are recommended.",
            "DARK_BG_COLOR_COLLISION: Design sheet background (#1E2327) is very close to dark hair/outline (#181A1E); dedicated high-contrast chroma background (#FF00FF) or native transparent PNG is strongly recommended for production sheets.",
            "BAKED_VFX_ON_OTHER_ACTIONS: Attack frames have blue sword-slash arcs baked in; Meditate frames have golden floor auras baked under feet; Gather frames have green herb plants baked next to hands. Recommend delivering clean character-only sheets plus separate VFX sprites."
        ]
    }
    meta_path = os.path.join(OUT_DIR, "protagonist_batch2_meta.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(f"[OK] Saved metadata & audit -> {meta_path}")


if __name__ == "__main__":
    main()
