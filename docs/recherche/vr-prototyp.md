<!-- VR-Prototyp Stufe 1, ab 6.12.2026. Kein Produktbau: nichts davon wird ausgeliefert. -->

# PC-VR-Prototyp, Stufe 1: bis zum ersten Bild im Headset

*Stand 6. Dezember 2026. Grundlage: [vr-machbarkeit.md](vr-machbarkeit.md), Weg 2 auf dem MIT-Code von TrailBridge VR / BasaltVR.*

## Stand

| Schritt | Ergebnis |
|---|---|
| DXMT 0.80 mit unseren 6 Patches und TrailBridges IOSurface-Patch | gebaut |
| OpenXR-Laufzeit-DLL (TrailBridge v0.2.5) und Khronos `hello_xr` (D3D11) mit mingw | gebaut |
| Sender (`basalt-streamer`, Swift, eigenes ALVR-v20-Protokoll) | gebaut |
| D3D11-Textur unter winecx → IOSurface → nativer Prozess | **bestanden**, Pixel für Pixel |
| OpenXR-Bilder → Steuerkanal → Sender → H.264-Kodierer | **bestanden** (23 Bilder, sauberes Ende) |
| `hello_xr` unter winecx ohne Headset | läuft bis zur Sitzung (zwei 1680×1760-Swapchains, `SYNCHRONIZED`) |
| Bild im Headset, Kopfbewegung | **ausstehend** (Headset-Runde mit Thomas) |
| Messwerte Bildzeit, Kodierzeit, Latenz | **ausstehend** |

## Aufbau

```
hello_xr.exe (D3D11)                                     ┐
  → OpenXR-Loader (Khronos 1.1.61)                       │ Wine-Prozess,
  → basalt_openxr.dll (TrailBridge-Laufzeit)             │ winecx 4.7.3 (Kopie)
  → DXMT 0.80 + IOSurface-Patch: Swapchain-Texturen      │
    liegen in IOSurfaces, ID per GetPrivateData          ┘
        │ Steuerkanal (TCP auf 127.0.0.1, Token) + IOSurface-IDs
        ▼
basalt-streamer (arm64, Swift): Stereo-Zusammensetzung → VideoToolbox H.264 → ALVR v20
        │ USB (adb forward) oder WLAN
        ▼
ALVR-Client 20.14.1 auf der Quest 3
```

Alles liegt außerhalb von Nightforge in `~/Library/Caches/nightforge-vr` (Quellen, Bau, winecx-Kopie, Prefix). Nightforges Engine, Prefix und Steam werden nur gelesen.

## Wie gebaut wurde

Skripte in [`engine/vr/`](../../engine/vr):

- **`build-dxmt-vr.sh`**: DXMT `v0.80` mit `engine/patches/dxmt-*.patch` und zwei Patches aus TrailBridge (`engine/vr/patches`, Herkunft und MIT-Hinweis in `NOTICE.md`):
  - `basalt-iosurface-export` (TrailBridge 0001): Texturen mit `D3D11_RESOURCE_MISC_SHARED_NTHANDLE` bekommen mit `DXMT_BASALT_IOSURFACE=1` eine IOSurface; neuer Unix-Call 132.
  - `basalt-unity-multipass` (TrailBridge 0004): meldet `VPAndRTArrayIndexFromAnyShaderFeedingRasterizer` als nicht vorhanden, außer die Laufzeit setzt es für Unreal. Ohne ihn scheitert TrailBridges eigener Laufzeittest. **Im Graphics-Bau würde das alle Spiele betreffen**; für ein Produkt nur in VR-Sitzungen einschalten.
  - Die Kollision aus der Machbarkeitsprobe (`wine11-metal-view` gegen TrailBridge 0003) entfällt: 0003 wird nicht gebraucht, weil unser Patch denselben Fall abdeckt. 0001 passt ohne Änderung auf unsere sechs Patches; die Unix-Call-Tabelle hat danach 133 Einträge, Index 132 ist der neue.
- **Ohne Metal-Compiler:** `xcodebuild -downloadComponent MetalToolchain` bricht ab, weil Xcode erst `xcodebuild -runFirstLaunch` verlangt (CoreSimulator fehlt; das braucht Administratorrechte). DXMT übersetzt beim Bau nur vier kleine Metal-Shader. Das Skript nimmt die fertig übersetzten aus unserem installierten Graphics-Paket (drei AIR-Dateien aus `winemetal.so` über deren Symbole, die Metallib aus `d3d11.dll` über ihren Kopf) und gibt sie über ein Ersatz-`xcrun` an meson. Keiner der Patches ändert Shader-Quellen. Bauzeit: 2½ Minuten (LLVM aus `scripts/build-dxmt-local.sh` wiederverwendet).
- **`build-runtime-vr.sh`**: TrailBridge `v0.2.5` (Commit `68b9501`), Laufzeit-DLL, `hello_xr`, Testprogramme mit Homebrew-mingw (GCC 16.2), Sender mit Swift 6.4 der Command Line Tools. Eine Abweichung: Homebrews mingw bindet `libwinpthread-1.dll` dynamisch, die im Prefix fehlt; der Loader meldet dann Fehler 126 für die Laufzeit. Abhilfe: mit `-static` linken.
- **`vr-test.sh`**:
  - `prepare`: APFS-Klon von winecx 4.7.3, darin `winemetal.dll/.so` aus dem VR-Bau; eigener Prefix; `d3d11/dxgi/d3d10core` als native DLLs im Prefix wie bei Nightforges DXMT-Starts auf winecx; Laufzeit als `ActiveRuntime` unter `HKLM\Software\Khronos\OpenXR\1`; Benutzerordner des Prefix ohne Verweise in den Mac-Home-Ordner.
  - `pixel`, `selftest`: die Prüfungen ohne Headset (oben).
  - `install-client`, `headset`: Headset-Runde.

Rust wird für diesen Weg nicht gebraucht: Der Sender ist Swift und spricht das ALVR-Protokoll selbst.

## Headset-Runde

Ausstehend.

## Offen

- Headset-Runde: Bild, Kopfbewegung, Messwerte.
- Der Sender meldet beim Start, dass VideoToolbox zwei Kodierer-Eigenschaften ablehnt (`MaxFrameDelayCount`, `PrioritizeEncodingSpeedOverQuality`, Status −12900). Ob das die Latenz berührt, zeigt erst die Messung.
