#!/bin/zsh
# VR prototype (stage 1, docs/recherche/vr-prototyp.md): builds TrailBridge VR's OpenXR runtime DLL,
# Khronos' hello_xr (D3D11), the test programs and the Swift streamer from source. Nothing of this ships.
#
#   engine/vr/build-runtime-vr.sh
#
# Needs cmake, ninja, mingw-w64 (Homebrew) and Swift from the Command Line Tools.
set -euo pipefail

VR=${NF_VR:-$HOME/Library/Caches/nightforge-vr}
TRAILBRIDGE=$VR/src/trailbridge
TAG=v0.2.5
COMMIT=68b9501ee574aa95ccbec0065abda68a550e39ca
BUILD=$VR/runtime-build

if [[ ! -d $TRAILBRIDGE/.git ]]; then
  git clone -q https://github.com/abgitdev/TrailBridge-VR.git "$TRAILBRIDGE"
fi
git -C "$TRAILBRIDGE" checkout -q "$TAG"
[[ $(git -C "$TRAILBRIDGE" rev-parse HEAD) == $COMMIT ]] || { print -u2 "$TAG isn't $COMMIT any more"; exit 1; }
# Our changes: recentering with both thumbsticks held and the head's height in the log (runtime),
# foveated encoding and NV12 from the compositor (streamer; --foveation, --encoder-input), the canvas
# (streamer; --canvas), the Quest's own recentering passed on to the game and the recentering buttons
# in the logs (runtime and streamer).
git -C "$TRAILBRIDGE" checkout -q -- runtime streamer
git -C "$TRAILBRIDGE" clean -q -f -- streamer/Sources
for patch in "${0:A:h}"/patches/trailbridge-*.patch(N); do git -C "$TRAILBRIDGE" apply "$patch"; done

# -static: Homebrew's mingw-w64 would otherwise leave basalt_openxr.dll needing libwinpthread-1.dll,
# which no Wine prefix has (the OpenXR loader then reports error 126 for the runtime).
cmake -S "$TRAILBRIDGE/runtime" -B "$BUILD" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_TOOLCHAIN_FILE="$TRAILBRIDGE/runtime/cmake/toolchains/mingw-x86_64.cmake" \
  -DBASALT_BUILD_KHR_HELLO_XR=ON -DCMAKE_SHARED_LINKER_FLAGS=-static -DCMAKE_EXE_LINKER_FLAGS=-static > /dev/null
nice -n 10 cmake --build "$BUILD" --parallel 4 --target basalt_openxr khr_hello_xr_d3d11 loader_smoke \
  d3d11_runtime_smoke dxmt_iosurface_probe dxmt_iosurface_pixel_source dxmt_fence_probe
for file in "$BUILD"/bin/*.(dll|exe); do
  if x86_64-w64-mingw32-objdump -p "$file" | grep -q -i -E 'DLL Name: lib(winpthread|gcc|stdc)'; then
    print -u2 "$file still needs a MinGW DLL"; exit 1
  fi
done
swift build -c release --arch arm64 --package-path "$TRAILBRIDGE/streamer" --product basalt-streamer
print "runtime: $BUILD/bin, streamer: $TRAILBRIDGE/streamer/.build/release/basalt-streamer"
