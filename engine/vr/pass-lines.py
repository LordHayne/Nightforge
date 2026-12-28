#!/usr/bin/env python3
"""VR prototype: what each pass of a frame costs on the graphics unit.

    python3 -I engine/vr/pass-lines.py [--last N] [--top N] [--names] <game log>

Reads the blocks DXMT writes every five seconds with DXMT_NF_PASS_LOG=1
(engine/vr/patches/dxmt-0.80-vr-pass-log.patch) and prints the passes of a frame in their order,
averaged over the last N blocks (default 6, half a minute), then the sums and the dearest passes.
A pass's time is the span between the GPU's timestamps at its stage boundaries; spans of different
passes can overlap, so their sum may exceed the time the GPU was busy.

The table holds the passes that keep their place in at least half the frames, with the time of a
frame in which they run: a pass that only some frames have moves the later ones by a place, and
those frames' rows are left out of the table. The sums below it count every frame.

With each of the dearest passes come its draw calls a frame and the shaders they use, as DXMT names
them: vs_/ps_ plus the first eight digits of the SHA-1 of the Direct3D bytecode (--names: the whole
name with the variant, as it stands in DXMT's shader cache).
"""
import re
import sys

FORMATS = {
    0: "-", 10: "R8", 20: "R16", 25: "R16F", 30: "RG8", 55: "R32F", 60: "RG16", 65: "RG16F", 70: "RGBA8",
    71: "RGBA8s", 72: "RGBA8sn",
    80: "BGRA8", 81: "BGRA8s", 90: "RGB10A2", 92: "RG11B10F", 93: "RGB9E5", 105: "RG32F",
    110: "RGBA16", 115: "RGBA16F", 125: "RGBA32F", 250: "D16", 252: "D32F", 253: "S8",
    255: "D24S8", 260: "D32FS8",
}
LOAD = {0: "-", 1: "load", 2: "clear"}
STORE = {0: "-", 1: "store", 2: "resolve", 3: "store+resolve"}
HEAD = re.compile(r"\[nightforge-vr\] passes: ([\d.]+) s, (\d+) frames, ([\d.]+) passes a frame, (\d+) unsampled, "
                  r"(\d+) bad timestamps, 1 tick = ([\d.]+) ns")
RENDER = re.compile(r"\[nightforge-vr\] pass (\d+) render (\d+)x(\d+) c(\d+)x(\d+) d(\d+) a(\d+) s(\d+) load(\d+) "
                    r"store(\d+) \| ([\d.]+) a frame \| vertex ([\d.]+) ms \| fragment ([\d.]+) ms")
OTHER = re.compile(r"\[nightforge-vr\] pass (\d+) (compute|blit) \| ([\d.]+) a frame \| ([\d.]+) ms")
DRAWS = re.compile(r"\[nightforge-vr\] pass (\d+) draws ([\d.]+) a frame:(.*)")
USE = re.compile(r" (\S+) x([\d.]+)")


def name(number):
    return FORMATS.get(number, f"#{number}")


def blocks(path):
    found, block, key = [], None, None
    for line in open(path, errors="replace"):
        head = HEAD.search(line)
        if head:
            block = {"seconds": float(head[1]), "frames": int(head[2]), "passes": float(head[3]),
                     "unsampled": int(head[4]), "bad": int(head[5]), "tick": float(head[6]), "rows": {},
                     "draws": {}}
            found.append(block)
            key = None
            continue
        if block is None:
            continue
        render = RENDER.search(line)
        if render:
            n = [int(x) for x in render.groups()[:10]]
            what = f"{n[1]}x{n[2]} {name(n[3])}" + (f" x{n[4]}" if n[4] > 1 else "") + f" {name(n[5])}"
            if n[6] > 1: what += f" layers {n[6]}"
            if n[7] > 1: what += f" msaa {n[7]}"
            what += f" {LOAD.get(n[8], n[8])}/{STORE.get(n[9], n[9])}"
            key = (n[0], "render", what, n[1] * n[2] * max(1, n[6]))
            block["rows"][key] = (float(render[11]), float(render[12]), float(render[13]))
            continue
        other = OTHER.search(line)
        if other:
            key = (int(other[1]), other[2], "", 0)
            block["rows"][key] = (float(other[3]), 0.0, float(other[4]))
            continue
        draws = DRAWS.search(line)
        if draws and key is not None and key[0] == int(draws[1]):   # belongs to the pass line before it
            block["draws"][key] = (float(draws[2]), {use[0]: float(use[1]) for use in USE.findall(draws[3])})
    return found


def main(arguments):
    last, top, names = 6, 8, False
    while arguments and arguments[0] in ("--last", "--top", "--names"):
        if arguments[0] == "--names":
            names, arguments = True, arguments[1:]
            continue
        if arguments[0] == "--last": last = int(arguments[1])
        else: top = int(arguments[1])
        arguments = arguments[2:]
    if len(arguments) != 1:
        sys.exit(__doc__)
    found = [b for b in blocks(arguments[0]) if b["frames"]]
    if not found:
        sys.exit("no pass blocks with frames in the log (DXMT_NF_PASS_LOG=1?)")
    taken = found[-last:]
    frames = sum(b["frames"] for b in taken)
    seconds = sum(b["seconds"] for b in taken)
    rows, drawn = {}, {}
    for block in taken:   # weighted by the block's frames: a per-frame mean over all of them
        for key, (count, vertex, fragment) in block["rows"].items():
            row = rows.setdefault(key, [0.0, 0.0, 0.0])
            for i, value in enumerate((count, vertex, fragment)):
                row[i] += value * block["frames"] / frames
        for key, (count, uses) in block["draws"].items():
            entry = drawn.setdefault(key, [0.0, {}])
            entry[0] += count * block["frames"] / frames
            for label, value in uses.items():
                entry[1][label] = entry[1].get(label, 0.0) + value * block["frames"] / frames
    print(f"{len(taken)} blocks of {len(found)}, {seconds:.0f} s, {frames} frames, {frames / seconds:.1f} frames/s, "
          f"{sum(b['passes'] * b['frames'] for b in taken) / frames:.1f} passes a frame, "
          f"{sum(b['unsampled'] for b in taken)} unsampled, {sum(b['bad'] for b in taken)} bad timestamps, "
          f"1 tick = {taken[-1]['tick']:.3f} ns")
    print(f"{'#':>4} {'kind':7} {'frames':>6} {'vertex':>7} {'fragment':>8} {'draws':>6}  target")
    steady = {key: (count, vertex / count, fragment / count) for key, (count, vertex, fragment) in rows.items()
              if count >= 0.5}
    for key in sorted(steady):
        count, vertex, fragment = steady[key]
        draws = f"{drawn[key][0] / count:>6.0f}" if key in drawn else f"{'':>6}"
        print(f"{key[0]:>4} {key[1]:7} {count:>6.0%} {vertex:>7.3f} {fragment:>8.3f} {draws}  {key[2]}")
    kinds = {}
    for key, (count, vertex, fragment) in rows.items():
        kind = kinds.setdefault(key[1], [0.0, 0.0, 0.0])
        kind[0] += count; kind[1] += vertex; kind[2] += fragment
    print()
    for kind in ("render", "compute", "blit"):
        if kind in kinds:
            count, vertex, fragment = kinds[kind]
            parts = f"vertex {vertex:.2f} ms, fragment {fragment:.2f} ms" if kind == "render" else f"{fragment:.2f} ms"
            print(f"{kind:7} {count:5.1f} a frame: {parts}")
    print(f"all spans added: {sum(k[1] + k[2] for k in kinds.values()):.2f} ms a frame")
    print()
    print(f"the {top} dearest:")
    dearest = sorted(steady.items(), key=lambda item: -(item[1][1] + item[1][2]))[:top]
    for key, (count, vertex, fragment) in dearest:
        megapixels = f", {(vertex + fragment) / (key[3] / 1e6):.2f} ms per million pixels" if key[3] else ""
        print(f"{key[0]:>4} {key[1]:7} {vertex + fragment:>7.3f} ms  {key[2]}{megapixels}")
        if key in drawn:   # the shaders a pass's draw calls use, the most used first
            uses = {}
            for label, value in drawn[key][1].items():
                short = label if names else "+".join(part[:11] for part in label.split("+"))
                uses[short] = uses.get(short, 0.0) + value
            for short, value in sorted(uses.items(), key=lambda use: -use[1])[:5]:
                print(f"{'':13}{value / count:>7.1f} draws  {short}")


if __name__ == "__main__":
    main(sys.argv[1:])
