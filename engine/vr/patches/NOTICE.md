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

`dxmt-0.80-vr-load-log.patch` (für den Prototyp geschrieben, ändert DXMT, LGPL-2.1): Mit
`DXMT_NF_LOAD_LOG=1` schreibt DXMT einmal je Sekunde eine Zeile, was ein Bild kostet: Übersetzen der
Zeichenbefehle, Zeit auf der Grafikeinheit, Wartezeiten. Nur zum Messen.

`trailbridge-streamer-foveation-nv12.patch` (für den Prototyp geschrieben, ändert TrailBridge VRs Streamer,
MIT, Hinweis oben): Stauchen der Bildränder vor dem Kodieren, so wie ALVRs Client es zurückrechnet
(`--foveation`), NV12 statt BGRA aus dem Kompositor (`--encoder-input nv12`), eine erdachte Kopfhaltung für
Läufe ohne Brille (`--test-head-pose`) und ein Selbsttest des Kompositors (`composer-selftest`). Die Formeln
des Stauchens folgen ALVR v20.14.1 (<https://github.com/alvr-org/ALVR>, MIT):
`CompressAxisAlignedPixelShader.hlsl`, `stream.wgsl` und `foveated_encoding_shader_constants`.

```
Copyright (c) 2018-2019 polygraphene
Copyright (c) 2020-2024 alvr-org
```

Der Lizenztext ist derselbe wie oben. Geprüft ohne Brille (Selbsttest, Lauf mit hello_xr); mit einem Spiel
in der Brille noch nicht.

`trailbridge-streamer-l1-canvas.patch` (für den Prototyp geschrieben, ändert TrailBridge VRs Streamer, MIT, Hinweis
oben; setzt `trailbridge-streamer-foveation-nv12.patch` voraus und wird nach ihm angewendet): die Leinwand,
Stufe L1 (`--canvas`): Nightforges Fensterbild als Rechteck in einem dunklen Raum, solange kein Spiel ein Bild
liefert; Zeilenkanal zum Elternprozess, Umschalten zwischen Leinwand und Spiel, Weiterleitung der Knöpfe, ein
Ersatz für Nightforges Fenster (`canvas-feed`) und Messwerte. Geprüft ohne Brille (`vr-test.sh canvas`); in der
Brille noch nicht. Das Muster der Namen: Die Patches werden in der Reihenfolge der Dateinamen angewendet.

`trailbridge-streamer-recenter-quest.patch` (für den Prototyp geschrieben, ändert TrailBridge VRs Laufzeit und
Streamer, MIT, Hinweis oben; wird nach `trailbridge-streamer-l1-canvas.patch` angewendet): Das Neuausrichten der
Quest selbst (Meta-Taste halten) erreicht das Spiel. Der ALVR-Client meldet es als PlayspaceSync. Der Sender
gibt jede Meldung nach der ersten an die Laufzeit weiter, die erste kommt mit dem Start des Stroms. Die
Laufzeit richtet LOCAL 0,3 s später neu aus. Dazu stehen die Stick-Klicks und die rechte Systemtaste im
Protokoll des Senders und die Stick-Klicks im Protokoll der Laufzeit. Geprüft ohne Brille
(`vr-test.sh recenter`); in der Brille noch nicht.

`dxmt-0.80-vr-pass-log.patch` (für den Prototyp geschrieben, ändert DXMT, LGPL-2.1; nur zum
Messen, wird nicht ausgeliefert): mit `DXMT_NF_PASS_LOG=1` bekommt jeder Render-, Compute- und Blit-Durchgang
Zeitstempel der GPU an seinen Stufengrenzen, und alle fünf Sekunden steht im Protokoll, was jeder Durchgang
eines Bildes gekostet hat. Eine zweite Zeile je Render-Durchgang nennt seine Zeichenaufrufe und die Shader,
die sie benutzen. Alles liegt auf der Metal-Seite (`winemetal.so`). Geprüft mit `hello_xr` und mit
einem Spiel ohne Brille.

`dxmt-0.80-vr-shader-probe.patch` (für den Prototyp geschrieben, ändert DXMT, LGPL-2.1; nur zum
Messen, wird nicht ausgeliefert): `DXMT_NF_SHADER_DUMP=<Ordner>` legt den Direct3D-Code jedes Shaders dort ab,
benannt nach der SHA-1, nach der DXMT seine Metal-Funktionen benennt. `DXMT_NF_MATH=relaxed` gibt den
Rechenschritten aller Pixel-Shader die Erlaubnisse, die DXMT sonst nur bei gekennzeichneten Shadern setzt
(`fast` zusätzlich „kein NaN, kein Unendlich“). Ein solcher Lauf braucht einen eigenen Ordner für DXMTs
Shader-Cache (`VR_DXMT_CACHE`), sonst kommt die gewohnte Übersetzung aus dem Cache. `VR_RELAXED_MATH=1` vor
`vr-test.sh game …` setzt beides. Geprüft mit einem Spiel ohne Brille.
