#!/bin/bash
# VR prototype (stage 1, docs/recherche/vr-prototyp.md): DXMT 0.80 with Nightforge's patches plus
# TrailBridge VR's IOSurface export (engine/vr/patches), built on this Mac. Nothing of this ships.
#
#   engine/vr/build-dxmt-vr.sh [graphics folder] [build folder]
#
# [graphics folder] is an installed Nightforge graphics package (…/Components/graphics/<version>/graphics),
# read only. Xcode's Metal compiler isn't needed: DXMT compiles four small Metal shaders at build time,
# and the compiled ones are taken out of that package's winemetal.so and d3d11.dll, which were built
# from the same shader sources (Nightforge's patches and the IOSurface patch change none of them).
# A stand-in xcrun hands them to meson. LLVM is shared with scripts/build-dxmt-local.sh.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
GRAPHICS="${1:-$(ls -d "$HOME/Library/Application Support/Nightforge/Components/graphics/"*/graphics | tail -1)}"
ROOT="${2:-$HOME/Library/Caches/nightforge-dxmt-build}"
JOBS="${NF_BUILD_JOBS:-4}"
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-15.0}"
export PATH="$HOME/Library/Python/3.9/bin:$PATH"

pin() { sed -n "s/^  $1: *\"\{0,1\}\([^\" ]*\)\"\{0,1\}.*/\1/p" "$REPO/.github/workflows/graphics.yml" | head -1; }
DXMT_VERSION="$(pin DXMT_VERSION)"; DXMT_COMMIT="$(pin DXMT_COMMIT)"
WINE_TOOLCHAIN_URL="$(pin WINE_TOOLCHAIN_URL)"; WINE_TOOLCHAIN_SHA256="$(pin WINE_TOOLCHAIN_SHA256)"

for tool in meson ninja git xxd x86_64-w64-mingw32-g++; do
  command -v "$tool" > /dev/null || { echo "Missing: $tool" >&2; exit 1; }
done
[ "$(meson --version)" = 1.10.0 ] || { echo "meson 1.10.0 is pinned, found $(meson --version)" >&2; exit 1; }
[ -f "$ROOT/llvm-darwin/lib/libLLVMCore.a" ] || { echo "No LLVM in $ROOT: run scripts/build-dxmt-local.sh once" >&2; exit 1; }
[ -f "$GRAPHICS/x86_64-unix/winemetal.so" ] && [ -f "$GRAPHICS/x86_64-windows/d3d11.dll" ] || { echo "No graphics package at $GRAPHICS" >&2; exit 1; }

WORK="$ROOT/work/vr"
OUT="$ROOT/out/vr"
SHADERS="$WORK/shaders"
rm -rf "$WORK" "$OUT"
mkdir -p "$WORK/bin" "$SHADERS" "$OUT/x86_64-windows" "$OUT/x86_64-unix"

# The compiled shaders: three AIR files xxd embedded in winemetal.so (their symbols and lengths are
# still in its symbol table) and the one metallib in d3d11.dll (found by its header).
/usr/bin/python3 -I - "$GRAPHICS/x86_64-unix/winemetal.so" "$GRAPHICS/x86_64-windows/d3d11.dll" "$SHADERS" <<'EOF'
import struct, subprocess, sys
so, dll, out = sys.argv[1:4]
data = open(so, "rb").read()
symbols = {}
for line in subprocess.run(["nm", so], capture_output=True, text=True, check=True).stdout.splitlines():
    parts = line.split()
    if len(parts) == 3 and parts[2].startswith("_air_"):
        symbols[parts[2][1:]] = int(parts[0], 16)
# Mach-O: file offset = address - segment vmaddr + segment fileoff, from the segment holding the symbol.
segments = []
for line in subprocess.run(["otool", "-l", so], capture_output=True, text=True, check=True).stdout.splitlines():
    line = line.strip()
    if line.startswith("cmd LC_SEGMENT_64"): segments.append({})
    elif segments and line.split(" ")[0] in ("vmaddr", "vmsize", "fileoff"):
        segments[-1][line.split()[0]] = int(line.split()[1], 0)
def offset(address):
    for s in segments:
        if s.get("vmaddr", 0) <= address < s.get("vmaddr", 0) + s.get("vmsize", 0):
            return address - s["vmaddr"] + s["fileoff"]
    raise SystemExit(f"address {address:#x} in no segment")
for name in ("air_msad", "air_samplepos", "air_tessellation"):
    start, length_at = offset(symbols[name]), offset(symbols[name + "_len"])
    length = struct.unpack("<I", data[length_at:length_at + 4])[0]
    blob = data[start:start + length]
    assert blob[:4] == b"\xde\xc0\x17\x0b" and blob[20:24] == b"BC\xc0\xde", name
    open(f"{out}/{name}.air", "wb").write(blob)
data = open(dll, "rb").read()
found = []
at = data.find(b"MTLB")
while at >= 0:
    size = struct.unpack("<Q", data[at + 16:at + 24])[0]
    if 1024 < size < 16 << 20 and data[at + 4:at + 6] == b"\x01\x80":
        found.append(data[at:at + size])
    at = data.find(b"MTLB", at + 4)
assert len(found) == 1, f"{len(found)} metallibs in d3d11.dll"
open(f"{out}/dxmt_command.metallib", "wb").write(found[0])
EOF

# Stand-in for `xcrun -sdk macosx metal|metallib -o OUT ...`, the two calls DXMT's meson.build makes.
cat > "$WORK/bin/xcrun" <<STANDIN
#!/bin/bash
set -e
tool=""; out=""; input=""
while [ \$# -gt 0 ]; do
  case "\$1" in
    -sdk) shift ;;
    metal|metallib) tool="\$1" ;;
    -o) out="\$2"; shift ;;
    *.metal|*.air) input="\$1" ;;
  esac
  shift
done
name="\$(basename "\${input%.*}")"
case "\$tool" in
  metal) if [ -f "$SHADERS/\$name.air" ]; then cp "$SHADERS/\$name.air" "\$out"; else : > "\$out"; fi ;;
  metallib) cp "$SHADERS/\$name.metallib" "\$out" ;;
  *) echo "stand-in xcrun: unexpected call" >&2; exit 1 ;;
esac
STANDIN
chmod +x "$WORK/bin/xcrun"

TOOLCHAIN="$ROOT/wine-toolchain.tar.gz"
[ -f "$TOOLCHAIN" ] || curl -fsSL -o "$TOOLCHAIN" "$WINE_TOOLCHAIN_URL"
echo "$WINE_TOOLCHAIN_SHA256  $TOOLCHAIN" | shasum -a 256 -c - > /dev/null

git clone -q --depth 1 --branch "$DXMT_VERSION" --recurse-submodules --shallow-submodules \
  https://github.com/3Shain/dxmt.git "$WORK/dxmt" 2> /dev/null
[ "$(git -C "$WORK/dxmt" rev-parse HEAD)" = "$DXMT_COMMIT" ] || { echo "DXMT $DXMT_VERSION isn't commit $DXMT_COMMIT any more" >&2; exit 1; }
for patch in "$REPO"/engine/patches/dxmt-*.patch "$REPO"/engine/vr/patches/dxmt-*.patch; do
  git -C "$WORK/dxmt" apply "$patch"
done

mkdir -p "$WORK/dxmt/toolchains/wine"
tar -xz -C "$WORK/dxmt/toolchains/wine" -f "$TOOLCHAIN"
cp -cR "$ROOT/llvm-darwin" "$WORK/dxmt/toolchains/llvm-darwin"
# As in scripts/build-dxmt-local.sh: only stamps a finished DLL, so nothing prebuilt from the archive runs.
cat > "$WORK/dxmt/toolchains/wine/bin/winebuild" <<'STAMP'
#!/usr/bin/python3 -I
import sys
path = sys.argv[-1]
with open(path, "r+b") as f:
    head = f.read(64)
    assert head[:2] == b"MZ" and int.from_bytes(head[60:64], "little") >= 96, path
    f.seek(64)
    f.write(b"Wine builtin DLL".ljust(32, b"\0"))
STAMP
chmod +x "$WORK/dxmt/toolchains/wine/bin/winebuild"

cd "$WORK/dxmt"
export PATH="$WORK/bin:$PATH"
meson setup --cross-file build-win64.txt -Denable_nvapi=true -Denable_nvngx=true \
  -Dnative_llvm_path=toolchains/llvm-darwin -Dwine_install_path=toolchains/wine \
  build --buildtype release --prefix "$PWD/install64" --strip > "$WORK/setup64.log" 2>&1 || { tail -20 "$WORK/setup64.log" >&2; exit 1; }
nice -n 10 meson compile -C build -j "$JOBS" > "$WORK/compile64.log" 2>&1 || { tail -30 "$WORK/compile64.log" >&2; exit 1; }
meson install -C build > "$WORK/install64.log" 2>&1 || { tail -20 "$WORK/install64.log" >&2; exit 1; }

find install64 -name '*.dll' -exec cp {} "$OUT/x86_64-windows/" \;
find install64 -name winemetal.so -exec cp {} "$OUT/x86_64-unix/" \;
echo "DXMT for VR: $OUT"
