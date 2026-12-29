"""Cuts recordings into clean, game-ready .wav files.

    pip install numpy soundfile

    One file, every hit on its own:
        python tools/slice_sounds.py "monster footsteps.mp3" --name monster_step
    One file as a whole, or as a loop without a seam:
        python tools/slice_sounds.py "player hit.mp3" --name player_hit --mode single
        python tools/slice_sounds.py "outside ambience.mp3" --name outside --mode loop --out assets/loops
    A whole folder, with the settings for each file name from tools/sound_recipes.json:
        python tools/slice_sounds.py --recipes tools/sound_recipes.json "path/to/folder"

For each file it prints when every sound starts, how long, loud and bright it is, and whether it was
kept. Slices are mono, start without a delay, have short fades, and are all equally loud.

Modes:
    hits    One file per sound event, such as footsteps. With --keep, only the most typical ones.
    parts   One long, uneven sound, cut at its quietest moments into --keep pieces.
    single  Everything from the first to the last thing that can be heard.
    loop    The steadiest --length seconds, faded over into its own beginning.
"""

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

FRAME = 0.005  # Seconds per step of the loudness curve.
SILENCE = 1e-6
KNEE = 0.6  # Peaks above this are squeezed together,
CEILING = 0.95  # so that none gets higher than this.

DEFAULTS = {
    "mode": "hits",
    "out": "assets/sounds",
    "keep": 0,  # How many slices to write. 0 is all of them.
    "gap": 0.2,  # Two hits are at least this many seconds apart.
    "rise": 8.0,  # A hit makes the sound this many decibels louder at once.
    "floor": 32.0,  # Whatever is this many decibels below the loudest moment counts as silence.
    "longest": 0.0,  # Cuts slices off after so many seconds. 0 never does.
    "length": 0.0,  # Of a loop. 0 uses as much as there is.
    "flatten": 0.0,  # Evens out how loud a loop is over time, measured over so many seconds.
    "blend": 0.5,  # Seconds that a loop fades over into its beginning.
    "loudness": -16.0,  # Of the loudest tenth of a second, in decibels.
    "from": 0.0,  # Only looks at what comes after this many seconds,
    "to": 0.0,  # and before this many. 0 is the end.
    "lead": 0.004,  # Seconds kept before a sound starts.
    "fade_in": 0.005,
    "fade_out": 0.015,
}


def decibels(value):
    return 20.0 * np.log10(np.maximum(value, SILENCE))


def rms_curve(sound, rate, window):
    """Loudness over time, one value per FRAME, measured over `window` seconds."""
    hop = max(int(rate * FRAME), 1)
    size = max(int(rate * window), hop)
    total = np.concatenate([[0.0], np.cumsum(sound.astype(np.float64) ** 2)])
    starts = np.arange(0, max(len(sound), 1), hop)
    ends = np.minimum(starts + size, len(sound))
    return np.sqrt(np.maximum(total[ends] - total[starts], 0.0) / size)


def loudness_of(sound, rate):
    return float(decibels(rms_curve(sound, rate, 0.1).max()))


def brightness_of(sound, rate):
    """The middle of its spectrum in hertz: thuds are low, clicks and scratches are high."""
    strength = np.abs(np.fft.rfft(sound * np.hanning(len(sound)))) ** 2
    pitches = np.fft.rfftfreq(len(sound), 1.0 / rate)
    return float((strength * pitches).sum() / max(strength.sum(), SILENCE ** 2))


def clean(sound, rate):
    """Takes out a constant offset and the rumble below 30 Hz, which only eat up loudness."""
    spectrum = np.fft.rfft(sound)
    pitches = np.fft.rfftfreq(len(sound), 1.0 / rate)
    spectrum *= np.clip((pitches - 15.0) / 15.0, 0.0, 1.0)
    return np.fft.irfft(spectrum, len(sound))


def find_hits(sound, rate, options):
    """The (start, end) of every sound event, in samples."""
    hop = max(int(rate * FRAME), 1)
    level = decibels(rms_curve(sound, rate, 0.012))
    quiet = level.max() - options["floor"]
    back = max(int(0.03 / FRAME), 1)
    before = np.concatenate([np.full(back, level.min()), level[:-back]])
    rise = np.where(level > quiet, level - before, 0.0)
    apart = max(int(options["gap"] / FRAME), 1)
    # The strongest rises first; each one keeps others at a distance.
    onsets = []
    for frame in np.argsort(-rise):
        if rise[frame] < options["rise"]:
            break
        if all(abs(frame - other) >= apart for other in onsets):
            onsets.append(int(frame))
    onsets.sort()
    hits = []
    for i, onset in enumerate(onsets):
        start = onset
        while start > 0 and level[start - 1] < level[start] and onset - start < 2 * back:
            start -= 1
        limit = onsets[i + 1] - back if i + 1 < len(onsets) else len(level)
        end = onset + 1
        silent = 0
        while end < limit and silent < int(0.04 / FRAME):
            silent = silent + 1 if level[end] < quiet else 0
            end += 1
        hits.append((start * hop, min(end * hop, len(sound))))
    return hits


def find_parts(sound, rate, options):
    """Cuts a sustained sound into even pieces, each cut at the quietest moment nearby."""
    start, end = find_ends(sound, rate, options)
    count = max(options["keep"], 1)
    hop = max(int(rate * FRAME), 1)
    level = rms_curve(sound, rate, 0.03)
    cuts = [start]
    for i in range(1, count):
        middle = start + (end - start) * i / count
        reach = (end - start) / count * 0.35
        low, high = int((middle - reach) / hop), int((middle + reach) / hop)
        cuts.append((low + int(np.argmin(level[low:high]))) * hop)
    cuts.append(end)
    return list(zip(cuts[:-1], cuts[1:]))


def find_ends(sound, rate, options):
    hop = max(int(rate * FRAME), 1)
    level = decibels(rms_curve(sound, rate, 0.012))
    loud = np.flatnonzero(level > level.max() - options["floor"])
    return int(loud[0]) * hop, min(int(loud[-1] + 3) * hop, len(sound))


def tighten(sound, start, rate, options):
    """Moves the start to the first sample that can be heard, minus a tiny lead."""
    window = sound[start:start + int(rate * 0.2)]
    if not len(window):
        return start
    heard = np.flatnonzero(np.abs(window) > np.abs(window).max() * 0.04)
    return max(start + int(heard[0]) - int(rate * options["lead"]), 0) if len(heard) else start


def finish(piece, rate, options):
    """Fades and evens out one slice."""
    piece = piece.copy()
    if options["longest"] > 0.0:
        piece = piece[:int(options["longest"] * rate)]
    fade_in = min(int(options["fade_in"] * rate), len(piece) // 4)
    # Whatever is cut off in the middle of a sound needs a longer goodbye.
    ends_loud = decibels(np.abs(piece[-fade_in * 2 - 1:]).max()) > decibels(np.abs(piece).max()) - 30.0
    fade_out = min(int((max(options["fade_out"], 0.05) if ends_loud else options["fade_out"]) * rate), len(piece) // 3)
    if fade_in:
        piece[:fade_in] *= np.sin(np.linspace(0.0, np.pi / 2.0, fade_in)) ** 2
    if fade_out:
        piece[-fade_out:] *= np.cos(np.linspace(0.0, np.pi / 2.0, fade_out)) ** 2
    return even_out(piece, rate, options)


def even_out(piece, rate, options):
    """Sets the loudness. Short peaks that would be too high are bent down instead of cut off."""
    for _ in range(4):
        piece = piece * 10.0 ** ((options["loudness"] - loudness_of(piece, rate)) / 20.0)
        over = np.maximum(np.abs(piece) - KNEE, 0.0) / (CEILING - KNEE)
        piece = np.sign(piece) * (np.minimum(np.abs(piece), KNEE) + np.tanh(over) * (CEILING - KNEE))
    return piece


def make_loop(sound, rate, options):
    """The steadiest stretch, whose end is faded over into what comes right before its start."""
    blend = int(options["blend"] * rate)
    hop = max(int(rate * FRAME), 1)
    start, end = find_ends(sound, rate, options)
    if options["flatten"] > 0.0:
        size = max(int(options["flatten"] * rate), 1)
        window = np.hanning(size) / np.hanning(size).sum()
        level = np.sqrt(np.convolve(sound ** 2, window, mode="same"))
        sound = sound / np.maximum(level, level.max() * 0.02) * level.max()
    length = min(int(options["length"] * rate) or len(sound), end - start - blend)
    if length <= blend:
        raise SystemExit("  Too short for a loop: use a smaller --blend or --length.")
    level = decibels(rms_curve(sound, rate, 0.05))
    best, best_unrest = start, np.inf
    for first in range(start, end - blend - length + 1, max(int(rate * 0.02), 1)):
        part = level[first // hop:(first + blend + length) // hop]
        if part.std() < best_unrest:
            best, best_unrest = first, part.std()
    whole = sound[best:best + blend + length]
    loop = whole[blend:].copy()
    ramp = np.linspace(0.0, np.pi / 2.0, blend)
    # Equal power, because the two ends have nothing to do with each other.
    loop[-blend:] = loop[-blend:] * np.cos(ramp) + whole[:blend] * np.sin(ramp)
    return best + blend, even_out(loop, rate, options)


def choose(rows, count):
    """The slices with the most usual length and brightness. Only the louder ones are looked at,
    because the quiet ones would come out full of noise."""
    if count <= 0 or len(rows) <= count:
        return set(range(len(rows)))
    loudest = np.argsort([-row["loud"] for row in rows])[:max(count, int(len(rows) * 0.6))]
    table = np.array([[np.log(rows[i]["length"]), np.log(rows[i]["bright"])] for i in loudest])
    middle = np.median(table, axis=0)
    spread = np.median(np.abs(table - middle), axis=0) + 1e-6
    odd = (np.abs(table - middle) / spread).max(axis=1)
    return set(loudest[np.argsort(odd)[:count]].tolist())


def process(path, name, options):
    sound, rate = sf.read(path, always_2d=True)
    sound = clean(sound.mean(axis=1), rate)[int(options["from"] * rate):int(options["to"] * rate) or None]
    out = Path(options["out"])
    out.mkdir(parents=True, exist_ok=True)
    print(f"\n{Path(path).name} -> {name} ({options['mode']}, {len(sound) / rate:.2f} s, {rate} Hz)")
    if options["mode"] == "loop":
        start, loop = make_loop(sound, rate, options)
        sf.write(out / f"{name}.wav", loop, rate, subtype="PCM_16")
        print(f"  from {start / rate:.3f} s, {len(loop) / rate:.2f} s long, {brightness_of(loop, rate):.0f} Hz")
        return
    if options["mode"] == "single":
        slices = [find_ends(sound, rate, options)]
    elif options["mode"] == "parts":
        slices = find_parts(sound, rate, options)
    else:
        slices = find_hits(sound, rate, options)
    rows = []
    for start, end in slices:
        start = tighten(sound, start, rate, options)
        piece = sound[start:end]
        if len(piece) >= rate * 0.02:
            rows.append({"start": start / rate, "length": len(piece) / rate, "piece": piece,
                         "loud": loudness_of(piece, rate), "bright": brightness_of(piece, rate)})
    kept = choose(rows, options["keep"])
    # Older slices of the same name would otherwise stay behind.
    for old in out.glob(f"{name}_[0-9][0-9].wav"):
        old.unlink()
    number = 0
    print("   start   length  loudness  brightness")
    for i, row in enumerate(rows):
        file = ""
        if i in kept:
            number += 1
            file = f"{name}_{number:02d}.wav"
            sf.write(out / file, finish(row["piece"], rate, options), rate, subtype="PCM_16")
        print(f"  {row['start']:6.3f}  {row['length']:6.3f}  {row['loud']:6.1f} dB  {row['bright']:7.0f} Hz  {file or '-'}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", help="a sound file, or with --recipes the folder they are in")
    parser.add_argument("--recipes", help="a .json file with settings for each file name")
    parser.add_argument("--name", help="what the slices are called")
    for option, value in DEFAULTS.items():
        parser.add_argument("--" + option.replace("_", "-"), type=type(value), default=None)
    given = vars(parser.parse_args())
    chosen = {option: given[option] for option in DEFAULTS if given[option] is not None}
    if not given["recipes"]:
        source = Path(given["source"])
        process(source, given["name"] or source.stem.lower().replace(" ", "_"), DEFAULTS | chosen)
        return
    recipes = json.loads(Path(given["recipes"]).read_text(encoding="utf-8"))
    missing = []
    for file, recipe in recipes.items():
        source = Path(given["source"]) / file
        if not source.exists():
            missing.append(file)
            continue
        # Several things can be cut out of one file.
        for each in recipe if isinstance(recipe, list) else [recipe]:
            process(source, each["name"], DEFAULTS | each | chosen)
    if missing:
        print("\nNot found:", ", ".join(missing), file=sys.stderr)


if __name__ == "__main__":
    main()
