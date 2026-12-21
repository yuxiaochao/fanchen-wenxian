"""Rebuild original score assets/audio/bgm_forest.ogg (Python, NumPy, FFmpeg)."""
from pathlib import Path
import subprocess

import numpy as np

RATE, BEAT = 24_000, 0.68
SIZE = round(48 * BEAT * RATE)
song = np.zeros((SIZE, 2))
rng = np.random.default_rng(157)


def voice(beat, midi, length, volume, pan, flute=False):
    t = np.arange(round(length * BEAT * RATE)) / RATE
    freq = 440 * 2 ** ((midi - 69) / 12)
    if flute:
        phase = 2 * np.pi * freq * t + 0.53 * np.sin(2 * np.pi * 4.6 * t)
        phase -= 3.0 * (1 - np.exp(-t / .09))
        env = np.minimum(1, t / .15) * np.minimum(1, (t[-1] - t) / .25)
        breath = np.diff(rng.normal(size=len(t) + 1)) * .018
        note = env * (np.sin(phase) + .16 * np.sin(phase * 2) + .06 * np.sin(phase * 3) + breath)
    else:
        phase = 2 * np.pi * freq * t
        env = np.minimum(1, t / .008) * np.exp(-t / .53) * np.minimum(1, (t[-1] - t) / .17)
        note = env * (np.sin(phase) + .23 * np.sin(phase * 2.003) + .17 * np.sin(phase * 3.009) * np.exp(-t / .26))
    stereo = np.sqrt([(1 - pan) / 2, (1 + pan) / 2])
    song[(round(beat * BEAT * RATE) + np.arange(len(t))) % SIZE] += note[:, None] * volume * stereo


# D pentatonic. Phrases leave space between flute calls and return to the same low open fifth.
for start, notes in (
    (0, [(0.75, 69, 1.3), (2.5, 71, 1.2), (4, 74, 2.25), (6.7, 71, 1.0)]),
    (8, [(0.5, 69, 1.45), (2.3, 66, 1.25), (4, 64, 1.2), (6, 62, 1.6)]),
    (16, [(2, 66, 1.2), (4.2, 69, 2.05)]),
    (24, [(0.35, 74, 1.1), (2, 76, 1.3), (3.65, 74, 2.35), (6.6, 71, 1.0)]),
    (32, [(0, 69, 1.72), (2.35, 66, 1.35), (4.4, 64, 1.0), (6, 66, 1.2)]),
    (40, [(1, 69, 1.2), (2.8, 64, 1.2), (4.6, 62, 2.25)]),
):
    for beat, midi, length in notes:
        voice(start + beat, midi, length, .135, .12, True)
for bar, (root, upper) in enumerate(zip([50, 47, 50, 55, 47, 50], [57, 54, 57, 62, 54, 57])):
    at = bar * 8
    voice(at, root - 12, 4.6, .098, -.28)
    voice(at + .46, upper, 2.3, .066, -.34)
    voice(at + 2.95, root + 12, 1.7, .039, .24)
    voice(at + 4.05, root, 2.55, .084, -.3)
    if bar not in (2, 5):
        voice(at + 6.18, upper + 12, 2.0, .032, .32)

# Wrap reflections across the end, so reverb does not cut off when the track loops.
dry = song.copy()
for delay, gain in ((.043, .13), (.094, .11), (.17, .075), (.32, .06), (.51, .035)):
    song += np.roll(dry[:, ::-1], round(delay * RATE), axis=0) * gain

out = Path(__file__).resolve().parents[1] / "assets/audio/bgm_forest.ogg"
subprocess.run([
    "ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
    "-i", "-", "-af", "loudnorm=I=-18.7:TP=-3:LRA=4:linear=true",
    "-ar", str(RATE), "-c:a", "libvorbis", "-q:a", "2",
    "-metadata", "title=Under the Luoxia Canopy", str(out),
], input=song.astype("<f4").tobytes(), check=True)
