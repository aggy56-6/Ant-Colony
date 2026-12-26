#!/usr/bin/env python3
"""Turns raw takes into the files the game uses. Needs ffmpeg and numpy.

  python3 tools/audio/build.py <folder with raw takes> [name of the effects file]

Raw takes are named <sound>_<take>.<ext> for effects, music_<track>.<ext> and ambience_<place>.<ext>.
Effects are trimmed, evened out and packed into one file, because Roblox limits uploads a month; where each one sits is
written to src/shared/Config/SoundMap.luau. Further effects files (effects_more, effects_new) save uploading the first again.
Whatever is not in the folder keeps its place in SoundMap. Music is cut to a loop at the point where it best matches its own start.
"""
import pathlib, re, subprocess, sys
import numpy as np

RATE = 44100
GAP = 0.12  # seconds of silence between effects
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/audio"


def load(path, channels):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", str(channels), "-ar", str(RATE), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).copy()


def save(name, x, quality):
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ac", str(x.shape[1]), "-ar", str(RATE), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(quality), OUT / f"{name}.ogg"], input=x.astype(np.float32).tobytes(), check=True)


def loudness(x):  # of the loudest 100 ms, so short and long effects compare fairly
    n = RATE // 10
    e = np.convolve((x ** 2).mean(1), np.ones(n) / n, "same" if len(x) >= n else "full")
    return float(np.sqrt(e.max() + 1e-12))


def level(x, target, ceiling=0.89):
    gain = min(target / loudness(x), ceiling / max(1e-6, np.abs(x).max()))
    return x * gain


def trim(x):
    env = np.abs(x).max(1)
    loud = np.nonzero(env > env.max() * 0.02)[0]
    if len(x) < 0.75 * RATE:  # short ones answer a press, so they skip any quiet lead-in
        loud = loud[loud >= np.argmax(env > env.max() * 0.12)]
    if len(loud) == 0:
        return x[:1]
    a, b = max(0, loud[0] - int(0.004 * RATE)), min(len(x), loud[-1] + int(0.03 * RATE))
    x = x[a:b]
    fade = min(len(x) // 2, int(0.025 * RATE))
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    x[:44] *= np.linspace(0, 1, 44)[:len(x[:44]), None]
    return x


def score(x):
    """Higher is better: starts at once, no clipping, not mostly silence."""
    env = np.abs(x).max(1)
    if env.max() < 0.01:
        return -9
    onset = np.argmax(env > env.max() * 0.3) / RATE
    return -4 * onset - 20 * float((env > 0.999).mean()) + min(0.5, (env > env.max() * 0.05).mean())


def loop(x):
    """Finds where the end sounds most like the beginning, and joins them with a short crossfade."""
    hop = 512
    mono = x.mean(1)
    frames = len(mono) // hop
    window = np.hanning(2048)
    spec = np.array([np.log1p(np.abs(np.fft.rfft(mono[i * hop:i * hop + 2048] * window))[2:200]) for i in range(frames - 4)])
    volume = np.array([10 * np.log10((mono[i * hop:i * hop + RATE // 2] ** 2).mean() + 1e-9) for i in range(frames - 4)])
    spec -= spec.mean(1, keepdims=True)
    span = int(3.0 * RATE / hop)
    best = (-2, 0, 0)
    head = int(0.3 * RATE / hop)
    for a in range(head, head + int(12 * RATE / hop), 4):
        A = spec[a:a + span]
        na = np.linalg.norm(A)
        for b in range(int(len(spec) * 0.72), len(spec) - span - int(0.5 * RATE / hop)):
            B = spec[b:b + span]
            c = float((A * B).sum() / (na * np.linalg.norm(B) + 1e-9))
            c -= 0.03 * abs(float(volume[a] - volume[b]))  # a jump in volume gives the join away
            if c > best[0]:
                best = (c, a, b)
    c, a, b = best
    a, b = a * hop, b * hop
    # line the waveforms up to the sample
    n, reach = 8192, hop
    A = mono[a:a + n]
    shift = max(range(-reach, reach, 2), key=lambda s: float((A * mono[b + s:b + s + n]).sum()))
    b += shift
    f = int(0.06 * RATE)
    w = np.linspace(0, 1, f)[:, None]
    out = x[a:b].copy()
    out[:f] = x[a:a + f] * np.sqrt(w) + x[b:b + f] * np.sqrt(1 - w)
    return out, c


MAP = ROOT / "src/shared/Config/SoundMap.luau"


def main(folder, sheet="effects"):
    OUT.mkdir(parents=True, exist_ok=True)
    old = MAP.read_text() if MAP.exists() else ""
    sheets = {name: re.findall(r"\t\t\w+ = \{ .*", body) for name, body in re.findall(r"\n\t(effects\w*) = \{\n(.*?)\n\t\}", old, re.S)}
    files = sorted(p for p in pathlib.Path(folder).iterdir() if p.suffix in (".mp3", ".ogg", ".wav"))
    takes, lines, parts, at = {}, [], [], 0.0
    lengths = {k: float(v) for k, v in re.findall(r"\t\t(\w+) = ([\d.]+),", old)}
    for p in files:
        kind, _, rest = p.stem.partition("_")
        if kind == "music":
            x, match = loop(load(p, 2))
            x = x * (0.11 / float(np.sqrt((x ** 2).mean())))
            x = np.tanh(x * 1.05) / 1.05
            save(p.stem, x, 4)
            lengths[p.stem] = len(x) / RATE
            print(f"{p.stem}: {len(x) / RATE:.1f} s, loop match {match:.2f}")
        elif kind == "ambience":
            x = load(p, 2)
            x = x * (0.06 / float(np.sqrt((x ** 2).mean())))
            save(p.stem, np.tanh(x / 0.6) * 0.6, 3)  # softens the odd loud drip or chirp
            lengths[p.stem] = len(x) / RATE
        else:
            takes.setdefault(p.stem.rpartition("_")[0], []).append(load(p, 1))
    for name, list_ in sorted(takes.items()):
        x = level(trim(max(list_, key=score)), 0.22)
        lines.append(f"\t\t{name} = {{ {at:.3f}, {at + len(x) / RATE:.3f} }},")
        silence = np.zeros((int(GAP * RATE), 1), np.float32)
        parts += [x, silence]
        at += (len(x) + len(silence)) / RATE
        print(f"{name}: {len(x) / RATE:.2f} s from {len(list_)} takes")
    if parts:
        save(sheet, np.concatenate(parts), 5)
        sheets[sheet] = lines
    body = "--!strict\n-- Written by tools/audio/build.py; do not edit.\nreturn {\n\t-- Where each effect sits in the .ogg of that name: { start, stop } in seconds\n"
    for name in sorted(sheets):
        body += f"\t{name} = {{\n" + "\n".join(sheets[name]) + "\n\t} :: { [string]: { number } },\n"
    body += "\t-- Seconds of each long file\n\tlengths = {\n"
    body += "\n".join(f"\t\t{k} = {v:.2f}," for k, v in sorted(lengths.items())) + "\n\t} :: { [string]: number },\n}\n"
    MAP.write_text(body)


main(*sys.argv[1:3])
