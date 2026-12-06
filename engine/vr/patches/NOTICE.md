# Herkunft der Patches in diesem Ordner

Beide Patches stammen unverändert aus TrailBridge VR v0.2.5 (Commit `68b9501`,
<https://github.com/abgitdev/TrailBridge-VR>, Ordner `runtime/dxmt-fork/patches`), das auf
BasaltVR aufbaut (<https://github.com/frenchbaguetteman/BasaltVR>):

| Datei hier | Original |
|---|---|
| `dxmt-0.80-basalt-iosurface-export.patch` | `0001-basalt-iosurface-export.patch` |
| `dxmt-0.80-basalt-unity-multipass.patch` | `0004-force-unity-openxr-multipass.patch` |

Sie gelten nur für den VR-Prototyp (`engine/vr/build-dxmt-vr.sh`), nicht für den Graphics-Bau.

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
