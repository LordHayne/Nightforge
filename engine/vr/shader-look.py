#!/usr/bin/env python3
"""VR prototype: a game's shader next to DXMT's translation of it.

    python3 -I engine/vr/shader-look.py --dxbc <folder> [--cache <shaders_320.db>] [--out <folder>] [<name> …]

<folder> holds the Direct3D bytecode a run kept with DXMT_NF_SHADER_DUMP
(engine/vr/patches/dxmt-0.80-vr-shader-probe.patch), one file per shader, named after its SHA-1.
Without a name the script counts the shaders by model and by the flag "refactoring allowed", which
decides whether DXMT lets the GPU's compiler rearrange a shader's arithmetic.

A name is what the pass log prints (engine/vr/pass-lines.py): ps_eba02493, or the eight digits
alone. For each the script prints the shader's model, flags and instructions. With --cache it also
takes every translation of that shader out of DXMT's shader cache (a copy of the folder's
shaders_320.db with its -wal and -shm files, made while no game runs), writes the LLVM bitcode and,
if llvm-dis is there (Homebrew's llvm), the readable text to --out, and counts its operations and
how many of the floating-point ones carry a fast-math flag.
"""
import collections
import os
import re
import shutil
import sqlite3
import struct
import subprocess
import sys

OPCODES = """add and break breakc call callc case continue continuec cut default deriv_rtx deriv_rty discard div dp2
dp3 dp4 else emit emitthencut endif endloop endswitch eq exp frc ftoi ftou ge iadd if ieq ige ilt imad imax imin imul
ine ineg ishl ishr itof label ld ld_ms log loop lt mad min max customdata mov movc mul ne nop not or resinfo ret retc
round_ne round_ni round_pi round_z rsq sample sample_c sample_c_lz sample_l sample_d sample_b sqrt switch sincos udiv
ult uge umul umad umax umin ushr utof xor dcl_resource dcl_constantbuffer dcl_sampler dcl_indexrange
dcl_gs_out_topology dcl_gs_in_primitive dcl_maxout dcl_input dcl_input_sgv dcl_input_siv dcl_input_ps
dcl_input_ps_sgv dcl_input_ps_siv dcl_output dcl_output_sgv dcl_output_siv dcl_temps dcl_indexable_temp
dcl_globalflags reserved0 lod gather4 sample_pos sample_info""".split()
FLAGS = {11: "refactoringAllowed", 12: "doublePrecision", 13: "forceEarlyDepthStencil",
         14: "rawAndStructuredBuffers", 15: "skipOptimization", 16: "minimumPrecision"}
KINDS = {0: "ps", 1: "vs", 2: "gs", 3: "hs", 4: "ds", 5: "cs"}
FAST = r"(?:nnan|ninf|nsz|arcp|contract|afn|reassoc|fast)"


def bytecode(blob):
    """Model, global flags and instruction counts of a DXBC container, or None."""
    if blob[:4] != b"DXBC":
        return None
    for offset in struct.unpack_from("<%dI" % struct.unpack_from("<I", blob, 28)[0], blob, 32):
        if blob[offset:offset + 4] not in (b"SHEX", b"SHDR"):
            continue
        size = struct.unpack_from("<I", blob, offset + 4)[0]
        words = struct.unpack_from("<%dI" % (size // 4), blob, offset + 8)
        version, length = words[0], words[1]
        ops, flags, precise, at = collections.Counter(), [], 0, 2
        while at < length:
            token = words[at]
            op, count = token & 0x7ff, token >> 24 & 0x7f
            if op == 53:                      # custom data carries its length in the next word
                count = words[at + 1]
            if not count:
                break
            name = OPCODES[op] if op < len(OPCODES) else f"op{op}"
            if op == 106:
                flags = [FLAGS.get(bit, f"bit{bit}") for bit in range(11, 24) if token >> bit & 1]
            elif op != 53 and not name.startswith("dcl_"):
                ops[name] += 1
                precise += 1 if token >> 19 & 0xf else 0
            at += count
        return {"model": f"{KINDS.get(version >> 16, '?')}_{version >> 4 & 0xf}_{version & 0xf}", "flags": flags,
                "ops": ops, "precise": precise}
    return None


def translations(cache, digits):
    """(function name, LLVM bitcode) of every cached translation of the shader whose SHA-1 starts with digits."""
    database = sqlite3.connect(f"file:{cache}?mode=ro", uri=True)
    for (table,) in database.execute("select name from sqlite_master where type = 'table'").fetchall():
        for key, value in database.execute(f"select key, value from {table}"):
            key, value = bytes(key), bytes(value)
            if not key.hex().startswith(digits):
                continue
            name = re.search(rb"(?:vs|ps|cs|gs|hs|ds)_[0-9a-f]{8}_[0-9a-f]{40}", value)
            wrapper = value.find(b"\xde\xc0\x17\x0b")       # the bitcode wrapper inside the Metal library
            if name and wrapper >= 0:
                start, size = struct.unpack_from("<II", value, wrapper + 8)
                yield name[0].decode(), value[wrapper + start:wrapper + start + size]


def text_counts(text):
    body = text[text.index("define "):]
    body = body[:body.index("\n}\n")]
    ops = collections.Counter(re.findall(r"^\s+(?:%[\w.]+ = )?(?:tail )?([a-z]\w*) ", body, re.M))
    calls = collections.Counter(re.findall(r"call [^@\n]*@([\w.]+)\(", body))
    floats = re.findall(r"= (?:fadd|fsub|fmul|fdiv|frem|fneg|fcmp|call (?:" + FAST + r" )*(?:<\d+ x )?float\b)[^\n]*", body)
    flagged = sum(1 for line in floats if re.match(r"= \w+ " + FAST + r" ", line))
    return ops, calls, len(floats), flagged


def main(arguments):
    dump = cache = None
    out = "."
    while arguments and arguments[0] in ("--dxbc", "--cache", "--out"):
        if len(arguments) < 2:
            sys.exit(__doc__)
        if arguments[0] == "--dxbc": dump = arguments[1]
        elif arguments[0] == "--cache": cache = arguments[1]
        else: out = arguments[1]
        arguments = arguments[2:]
    if not dump:
        sys.exit(__doc__)
    files = sorted(name for name in os.listdir(dump) if name.endswith(".dxbc"))
    if not arguments:
        counts = collections.Counter()
        for name in files:
            read = bytecode(open(os.path.join(dump, name), "rb").read())
            if read:
                allowed = "refactoring allowed" if "refactoringAllowed" in read["flags"] else "no such flag"
                counts[(read["model"], allowed)] += 1
        print(f"{len(files)} shaders in {dump}")
        for (model, allowed), count in sorted(counts.items()):
            print(f"  {model}  {allowed:19}  {count}")
        return
    disassembler = shutil.which("llvm-dis") or "/opt/homebrew/opt/llvm/bin/llvm-dis"
    for wanted in arguments:
        digits = wanted.split("_")[1] if "_" in wanted else wanted
        found = [name for name in files if name.startswith(digits)]
        if not found:
            print(f"{wanted}: not in {dump}")
            continue
        read = bytecode(open(os.path.join(dump, found[0]), "rb").read())
        if not read:
            print(f"{wanted}: no shader code in {found[0]}")
            continue
        print(f"{wanted}: {read['model']}, flags {', '.join(read['flags']) or 'none'}, "
              f"{sum(read['ops'].values())} instructions, {read['precise']} marked precise")
        print("  Direct3D: " + ", ".join(f"{name} {count}" for name, count in read["ops"].most_common(24)))
        if not cache:
            continue
        os.makedirs(out, exist_ok=True)
        for name, bits in translations(cache, digits):
            path = os.path.join(out, name + ".bc")
            open(path, "wb").write(bits)
            if not os.path.exists(disassembler):
                print(f"  {name}: bitcode in {path} (no llvm-dis to read it)")
                continue
            subprocess.run([disassembler, path, "-o", path[:-3] + ".ll"], check=True)
            ops, calls, floats, flagged = text_counts(open(path[:-3] + ".ll", errors="replace").read())
            print(f"  {name}: {sum(ops.values())} lines, {floats} floating-point operations, {flagged} with a "
                  f"fast-math flag ({path[:-3]}.ll)")
            print("    Metal: " + ", ".join(f"{call} {count}" for call, count in calls.most_common(16)))


if __name__ == "__main__":
    main(sys.argv[1:])
