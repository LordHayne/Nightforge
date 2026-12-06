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
| Bild im Headset, Kopfbewegung | **bestanden** (6.12., Quest 3 per USB, von Thomas bestätigt) |
| Messwerte Bildzeit, Kodierzeit, Latenz | gemessen, siehe [Headset-Runde](#headset-runde) |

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

6. Dezember 2026, kurz nach 1 Uhr. MacBook Pro M5 Pro, macOS 27.2, Quest 3 per USB-C, ALVR-Client 20.14.1 (per `adb install`, Entwicklermodus). Aufruf: `engine/vr/vr-test.sh headset wired --fps 72 --mbps 30`. Sender-Standard: 1344×1408 je Auge, H.264, Latenz-Voreinstellung „low“. Nightforge lief nebenher unverändert weiter.

**Was Thomas im Headset sah:** Die Würfel von `hello_xr` waren da und blieben beim Kopfdrehen im Raum stehen. Beide Augen passten zusammen, es ruckelte nicht.

**Messwerte** über 184 s und 13.218 Bilder (Laufzeit-Mitschnitt `BASALT_FRAME_TRACE` und Berichte des Senders alle 2 s):

| Größe | Median | 95 % | Bemerkung |
|---|---|---|---|
| Bildabstand in `hello_xr` | 13,89 ms | 14,08 ms | 72 Hz; über 20 ms nur 3 Bilder beim Start (bis 326 ms, Shader) und einmal 68 ms nach 24 s |
| Rendern (`xrBeginFrame` bis `xrEndFrame`) | 0,09 ms | 0,20 ms | `hello_xr` zeichnet nur ein paar Würfel |
| Warten auf die GPU (Fence) | 0,47 ms | 0,73 ms | |
| Übergabe an den Sender (bis zur Freigabe) | 0,62 ms | 1,12 ms | Zusammensetzen beider Augen |
| H.264-Kodierung (2688×1408) | 7,6 ms | 8,2 ms (höchster p95) | erstes Bild 256 ms |
| Alter der Kopfpose beim Rendern | 2,8 ms | 4,6 ms | |
| Anzeige auf der Quest | 72,0 Bilder/s | | in 86 von 90 Berichten genau 72,0, sonst 70–71,5 |
| Tracking bis Anzeige (Quest-Messung) | 60,7 ms | 65,9 ms (höchster Mittelwert) | davon Dekodieren 20,8 ms, Dekoder-Warteschlange 7,7 ms, Warten auf Vsync 16,8 ms; Spitze 114 ms |
| Datenrate auf dem Kabel | 0,6–8,4 Mbit/s | | größtes Bild 35 KiB |

Einordnung:
- Auf dem Mac kostet der ganze Weg vom fertigen Bild bis zum kodierten Bild etwa 9 ms, davon gehen 7,6 ms an VideoToolbox. Für ein Spiel bleiben bei 72 Hz knapp 14 ms je Bild auf dem Mac, die Kodierung läuft daneben auf dem eigenen Kodierer.
- Die Latenz von rund 61 ms entsteht großteils auf der Quest: Dekodieren (21 ms) und Warten auf Vsync (17 ms). BasaltVR nennt 47–51 ms mit der Voreinstellung „low“, gemessen mit dem Desktopbild auf einem M3 Max (Auflösung dort nicht genannt). Spielraum: HEVC (der Mac kodiert es laut Machbarkeitsprobe in 8,2 ms; ob die Quest es schneller dekodiert, ist offen), Voreinstellung „ultra“ und kleinere Bilder. Nichts davon ist hier ausprobiert.
- `hello_xr` belastet die GPU kaum. Wie viel ein echtes Spiel übrig lässt, zeigt erst Stufe 2.

**Stolpersteine der Runde:**
- Erster Versuch ohne aufgesetztes Headset: Die Quest meldete StreamReady, schickte aber kein Tracking. Der Sender gab nach neun Handshakes (rund eine Minute) auf. `vr-test.sh headset` startet den Sender jetzt bis zu zehn Minuten lang neu, bis das Headset getragen wird.
- Die Menütaste am linken Controller beendete `hello_xr` nicht: Die Sitzung blieb bis zum Schluss `FOCUSED`. Der Lauf wurde am Mac beendet (Sender per SIGINT, `wineserver -k`). Ob die Taste nicht weitergereicht wird oder die Quest sie für sich behält, ist offen. Für Spiele zählt das mit der Controller-Arbeit in Stufe 2.
- `hello_xr` braucht eine offene Standardeingabe, sonst endet es sofort. Eine Pipe aus `sleep` hielt das Skript nach dem Ende fest; jetzt hält eine FIFO die Eingabe offen.

## Offen

- **Stufe 2** (spielbar): ein echtes Spiel (Unity mit OpenXR, dann OpenComposite für OpenVR-Spiele), Controller und Tasten, Haptik, Ton, WLAN statt Kabel.
- Latenz senken: HEVC, Voreinstellung „ultra“, Auflösung.
- VideoToolbox lehnt beim Start zwei Kodierer-Eigenschaften ab (`MaxFrameDelayCount`, `PrioritizeEncodingSpeedOverQuality`, Status −12900). Die Kodierzeit bleibt trotzdem bei 7,6 ms. Ob sich die beiden Eigenschaften auf diesem Mac überhaupt setzen lassen, ist nicht geprüft.
- Der Patch `basalt-unity-multipass` gehört in einem Produkt nur in VR-Sitzungen (siehe oben).
- Ausliefern ist nicht geklärt: TrailBridge-Teile (MIT) und unser DXMT-Bau (LGPL) brauchen Thomas' Ja. Der ALVR-Client kommt aus dem GitHub-Release und wird per `adb` installiert; ein Produkt bräuchte einen Weg ohne Entwicklermodus.
