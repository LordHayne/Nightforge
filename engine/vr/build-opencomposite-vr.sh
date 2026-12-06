#!/bin/zsh
# VR prototype (stage 2, docs/recherche/vr-prototyp.md): builds OpenComposite (OpenVR on top of OpenXR) for
# Windows with Homebrew's mingw-w64, so OpenVR games reach the TrailBridge runtime. OpenComposite is GPL-3.0:
# built for testing on this Mac only, nothing of it ships.
#
#   engine/vr/build-opencomposite-vr.sh
#
# Needs cmake, ninja and mingw-w64 (Homebrew), and engine/vr/vr-test.sh prepare (the winecx copy, for the
# Vulkan import library) and build-runtime-vr.sh (TrailBridge's mingw toolchain file) before it.
set -euo pipefail

VR=${NF_VR:-$HOME/Library/Caches/nightforge-vr}
OC=$VR/src/opencomposite
COMMIT=cff07db75c4823afe93ed7027b03d5f7bc86f164   # OpenOVR master, 21.7.2025
VULKAN_TAG=v1.3.296
BUILD=$VR/oc-build
SHIM=${0:A:h}/opencomposite-shim
TOOLCHAIN=$VR/src/trailbridge/runtime/cmake/toolchains/mingw-x86_64.cmake
WINE_VULKAN=$VR/winecx-4.7.3/Libraries/Wine/lib/wine/x86_64-windows/vulkan-1.dll

[[ -f $TOOLCHAIN ]] || { print -u2 "run engine/vr/build-runtime-vr.sh first"; exit 1; }
[[ -f $WINE_VULKAN ]] || { print -u2 "run engine/vr/vr-test.sh prepare first"; exit 1; }
if [[ ! -d $OC/.git ]]; then
  git clone -q https://gitlab.com/znixian/OpenOVR.git "$OC"
fi
git -C "$OC" checkout -q -- .
git -C "$OC" checkout -q "$COMMIT"
git -C "$OC" submodule update -q --init libs/glm libs/openxr-sdk
# What MSVC and the Windows SDK accept and mingw-w64 doesn't (see the patch and opencomposite-shim/).
git -C "$OC" apply "${0:A:h}/patches/opencomposite-mingw.patch"

# The Vulkan headers from Khronos, and an import library for vulkan-1.dll made from Wine's own DLL.
if [[ ! -d $VR/src/vulkan-headers ]]; then
  git clone -q --depth 1 --branch "$VULKAN_TAG" https://github.com/KhronosGroup/Vulkan-Headers.git "$VR/src/vulkan-headers"
fi
mkdir -p "$OC/libs/vulkan/Lib" "$BUILD"
ln -sfn "$VR/src/vulkan-headers/include" "$OC/libs/vulkan/Include"
{ print 'LIBRARY vulkan-1.dll\nEXPORTS'
  x86_64-w64-mingw32-objdump -p "$WINE_VULKAN" |
    awk '/\[Ordinal\/Name Pointer\] Table/{t=1;next} t&&/^\t\[/{print $NF} t&&/^$/{if(n++)t=0}'
} > "$BUILD/vulkan-1.def"
x86_64-w64-mingw32-dlltool -d "$BUILD/vulkan-1.def" -l "$OC/libs/vulkan/Lib/vulkan-1.lib" -m i386:x86-64

# -DWIN32: OpenComposite tests for it (MSVC sets it, mingw under -std=c++20 doesn't). The forced include and
# atlbase.h stand in for the SDK parts mingw-w64 lacks; the windres wrapper drops -fvisibility, which
# CMake passes on to resource files. -static as for the runtime: no MinGW DLLs in the prefix.
cmake --fresh -S "$OC" -B "$BUILD" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" -DCMAKE_RC_COMPILER="$SHIM/windres" \
  "-DCMAKE_CXX_FLAGS=-DWIN32 -I$SHIM -include $SHIM/oc-mingw.h" "-DCMAKE_C_FLAGS=-DWIN32" \
  "-DCMAKE_CXX_STANDARD_LIBRARIES=-ld3d11 -ldxgi -ld3dcompiler -ld3d12 -ldbghelp -lshlwapi -lole32 -luuid" \
  -DCMAKE_SHARED_LINKER_FLAGS=-static -DCMAKE_EXE_LINKER_FLAGS=-static > /dev/null
nice -n 19 cmake --build "$BUILD" --parallel 4 --target OCOVR
dll=$(print -l "$BUILD"/**/vrclient_x64.dll(N) | head -1)
[[ -n $dll ]] || { print -u2 "no vrclient_x64.dll in $BUILD"; exit 1; }
if x86_64-w64-mingw32-objdump -p "$dll" | grep -q -i -E 'DLL Name: lib(winpthread|gcc|stdc)'; then
  print -u2 "$dll still needs a MinGW DLL"; exit 1
fi
print "OpenComposite: $dll"
