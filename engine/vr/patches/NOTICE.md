# Herkunft der Patches in diesem Ordner

Die beiden DXMT-Patches stammen unverändert aus TrailBridge VR v0.2.5 (Commit `68b9501`,
<https://github.com/abgitdev/TrailBridge-VR>, Ordner `runtime/dxmt-fork/patches`), das auf
BasaltVR aufbaut (<https://github.com/frenchbaguetteman/BasaltVR>):

| Datei hier | Original |
|---|---|
| `dxmt-0.80-basalt-iosurface-export.patch` | `0001-basalt-iosurface-export.patch` |
| `dxmt-0.80-basalt-unity-multipass.patch` | `0004-force-unity-openxr-multipass.patch` |

Sie gelten nur für den VR-Prototyp (`engine/vr/build-dxmt-vr.sh`), nicht für den Graphics-Bau.

Die beiden anderen Patches sind für den Prototyp geschrieben und ändern fremden Code:

| Datei hier | ändert | Lizenz des geänderten Codes |
|---|---|---|
| `trailbridge-recenter-sticks-height-log.patch` | TrailBridges OpenXR-Laufzeit (`runtime/pe`): Neuausrichten mit beiden Sticks, Kopfhöhe im Protokoll | MIT, Hinweis unten |
| `opencomposite-mingw.patch` | OpenComposite (<https://gitlab.com/znixian/OpenOVR>, Commit `cff07db`): Bau mit mingw-w64 | GPL-3.0; der Patch steht damit ebenfalls unter GPL-3.0 |

Dasselbe gilt für `../opencomposite-shim/`: Er wird nur in den OpenComposite-Bau eingebunden. OpenComposite wird
nur auf diesem Mac zum Testen gebaut (`engine/vr/build-opencomposite-vr.sh`) und nicht ausgeliefert.

Lizenz der Patches:

```
MIT License

Copyright (c) 2026 BasaltVR contributors
Copyright (c) 2026 abgitdev (TrailBridge VR)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

`dxmt-0.80-vr-load-log.patch` (ours, on DXMT, LGPL-2.1): with `DXMT_NF_LOAD_LOG=1` one log line a second with what a frame costs. Measuring only.

`trailbridge-streamer-foveation-nv12.patch` (ours, changes TrailBridge VR's MIT code): ALVR-compatible foveated encoding (`--foveation`) and NV12 output of the compositor (`--encoder-input nv12`). The squeeze follows ALVR v20.14.1 (MIT): `CompressAxisAlignedPixelShader.hlsl` and `foveated_encoding_shader_constants`. Built, not yet run with a game or a headset.
