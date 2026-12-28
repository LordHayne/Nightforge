<!-- VR-Prototyp Stufen 1 und 2, ab 6.12.2026. Kein Produktbau: nichts davon wird ausgeliefert. -->

# PC-VR-Prototyp: erstes Bild im Headset (Stufe 1), ein Spiel aus Nightforges Steam (Stufe 2)

*Stand 12. Dezember 2026. Grundlage: [vr-machbarkeit.md](vr-machbarkeit.md), Weg 2 auf dem MIT-Code von TrailBridge VR / BasaltVR.*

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
| Wo die Zeit eines Bildes bleibt (Spiel ohne Brille, 7. und 8.12.) | gemessen: GPU 15,9 ms, DXMT 1,4 ms je Bild, auf Akku wie am Netzteil; sie fällt mit der Pixelzahl, siehe [Messläufe ohne Brille](#messläufe-ohne-brille-am-712-die-gpu-ist-die-grenze) |
| DXMTs Übersetzung der Shader (8.12.) | eins zu eins, aber mit strenger Rechnung; gelockert braucht die GPU 14,0 statt 15,9 ms je Bild, das Menü kommt von 63 auf 71 Bilder/s. Schalter `VR_RELAXED_MATH=1` im VR-Lauf, in der Brille noch nicht gesehen |
| Runde mit gelockerter Rechnung (12.12., WLAN) | 72 Bilder/s fast durchgehend, keine Abbrüche; Neuausrichten mit beiden Sticks klappt nicht, siehe [Runde vom 12.12.](#runde-vom-1212-gelockerte-rechnung-in-der-brille) |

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

## Stufe 2: ein Spiel aus Nightforges Steam im Headset

6. Dezember 2026, ab 1:30 Uhr. Testspiel ist **Gunman Contracts – Stand Alone** (Unity mit IL2CPP und eigenem OpenXR-Plugin, Direct3D 11 mit `-force-d3d11`), von Thomas gekauft. Als Spiel mit OpenVR liegt **Hold the door!** (Unity 5.6) bereit.

| Schritt | Ergebnis |
|---|---|
| Herunterladen über Nightforges Steam | **geht** (`vr-test.sh download`) |
| Spiel in Nightforges Wine-Sitzung mit VR-DXMT und TrailBridge-Laufzeit | **läuft**, SteamAPI findet Nightforges Steam |
| Bild, Kopf und Hände im Headset (USB) | **bestanden** (Thomas: Bild da, Hände bewegen sich) |
| Kopfhöhe | **passt**, nachdem der Boden der Quest neu eingerichtet war |
| WLAN statt Kabel | **geht**, eigenes 6-GHz-Netz nur für Mac und Quest |
| 72 Bilder/s über WLAN | **erreicht** in ruhigen Abschnitten (7.12.); über die ganze Runde 69,5 wegen Abbrüchen und Rucklern (siehe [Runde vom 7.12.](#runde-vom-712-wlan-ohne-60er-grenze)) |
| Bildschärfe | über WLAN „extrem pixelig“ mit H.264, 1344×1408, 40 Mbit/s; mit HEVC, 1680×1760 und bis 240 Mbit/s kein Einwand mehr (Thomas: „hat gut funktioniert“), ein ausdrückliches Urteil zur Schärfe steht aus |
| Neu ausrichten | beide Sticks: im Headset am 12.12. ohne Wirkung, ohne Brille geprüft; Meta-Taste halten: neu gebaut (12.12.), ohne Brille geprüft; beides zeichnet jetzt mit, was ankommt |
| OpenComposite (OpenVR-Spiele) | gebaut; Hold the door! startet darüber eine OpenXR-Sitzung (ohne Brille geprüft), Bild im Headset steht aus |

### Wie ein Spiel startet

- **Herunterladen:** `vr-test.sh download <appid> <Name> <Ordner>` legt in Nightforges Steam eine Download-Anmeldung an (`appmanifest_<appid>.acf` mit `StateFlags 1026`, Felder wie bei Nightforge). Steam lädt das Spiel beim nächsten Start. Eine vorhandene Anmeldung wird nie überschrieben.
- **Starten:** `vr-test.sh game <selftest|wired|wireless> <appid> <exe> [Argumente]`. Das Spiel läuft im Prefix von Nightforge und in derselben Wine-Sitzung wie dessen Steam (`WINEMSYNC=1` wie Nightforges wineserver), mit der winecx-Kopie aus Stufe 1. So findet SteamAPI das angemeldete Steam, ohne dass Steam das Spiel selbst startet (`steam_appid.txt` für die Dauer des Laufs).
- **Nur für die Dauer eines Laufs** liegen die DLLs `d3d11`, `dxgi` und `d3d10core` aus dem VR-DXMT neben der `.exe`. Außerdem steht die Laufzeit als `ActiveRuntime` unter `HKLM\Software\Khronos\OpenXR\1`. Am Ende wird beides entfernt bzw. auf den alten Wert zurückgesetzt, auch nach Strg-C oder einem TERM-Signal. Nightforges Engine, sein DXMT in `system32` und sein wineserver bleiben unberührt.
- **Registry statt `XR_RUNTIME_JSON`:** Der OpenXR-Loader ignoriert die Umgebungsvariable in einem Prozess mit erhöhten Rechten. Unter Wine gilt jeder Prozess als erhöht.
- **OpenXR-Version:** Unity fragt zuerst OpenXR 1.1.36 an. Die Laufzeit kann nur 1.0 und lehnt ab, Unity versucht es dann mit 1.0 und kommt durch.
- **Nightforges `dxmt.conf`:** Nightforge schreibt vor jedem Spielstart eine `dxmt.conf` neben das Spiel, mit Thomas' 60-FPS-Sperre, MetalFX und Shader-Vorbereitung. Ein VR-Lauf nach einem solchen Start las sie mit (siehe Bildrate). Der VR-Lauf zeigt DXMT jetzt mit `DXMT_CONFIG_FILE` auf eine eigene Datei ohne Bildratengrenze; Nightforges Datei bleibt unverändert. **Für ein Produkt:** Die 60-FPS-Sperre darf in VR-Sitzungen nicht greifen, dort gibt das Headset den Takt vor.

### Höhe und Ausrichtung

- Der ALVR-Client 20.14.1 meldet den Kopf relativ zum Boden der Quest (STAGE). Die Laufzeit übernimmt die Höhe unverändert. LOCAL, LOCAL_FLOOR und STAGE haben denselben Ursprung auf Bodenhöhe; Gunman Contracts legt VIEW, LOCAL und STAGE an.
- Erster Eindruck im Headset: viel zu niedrig. Die Laufzeit schreibt jetzt alle 10 s die Kopfhöhe ins Protokoll: Die Quest meldete 0,4 bis 1,0 m über ihrem Boden. Nachdem Thomas Boden und Begrenzung der Quest neu eingerichtet hatte, waren es 1,6 m, und die Höhe passte. Der Fehler lag in der Bodeneinrichtung der Quest, nicht in der Laufzeit.
- **Neu ausrichten:** TrailBridge richtet neu aus, wenn die Systemtaste rechts 600 ms gehalten wird. Die Quest behält diese Taste aber für sich. Neu ist deshalb: beide Sticks gleichzeitig gedrückt halten (Patch `trailbridge-recenter-sticks-height-log.patch`, angewendet von `build-runtime-vr.sh`). In der Runde vom 12.12. löste das nicht aus, siehe unten.
- **Neu ausrichten wie auf der Quest gewohnt (12.12.):** Hält man die Meta-Taste, richtet die Quest ihre eigene Ansicht neu aus. Der ALVR-Client meldet den Kopf relativ zum Boden der Quest (STAGE). Bleibt STAGE dabei stehen, merkt das Spiel nichts davon; ob es stehen bleibt, ist nicht geprüft. Sicher ist: Der Client schickt dann eine Meldung (PlayspaceSync), und die verwarf der Sender bisher stillschweigend. Jetzt reicht er jede solche Meldung nach der ersten an die Laufzeit weiter, die erste kommt mit dem Start des Stroms. Die Laufzeit richtet LOCAL und STAGE 0,3 s später neu aus, damit noch unterwegs befindliche Kopfdaten aus der Zeit davor nicht mitzählen (`trailbridge-streamer-recenter-quest.patch`). Eine PlayspaceSync schickt der Client auch, wenn die Begrenzung neu eingerichtet wird; auch dann richtet sich das Spiel neu aus.
- **Prüfung ohne Brille:** `engine/vr/vr-test.sh recenter` (Sender mit erdachter Kopfhaltung, `hello_xr`, kein Steam, kein Spiel, nimmt den Bildschirm nicht). Erdachte Stick-Klicks: zweimal beide 1 s gehalten richtet zweimal neu aus, beide 0,3 s und ein Stick allein nicht. Eine erdachte Neuausrichtung der Quest richtet ein drittes Mal neu aus. `hello_xr` bekam jedes Mal die Meldungen über den verschobenen Raum, für LOCAL und STAGE. Lauf vom 12.12., 14:49: bestanden.

### Bildrate und Bildschärfe

Messwerte aus den Sender-Berichten (alle 2 s; nur Abschnitte mit Spielbild, also über 1 Mbit/s):

| Runde | Weg | je Auge, Codec, Obergrenze | Bilder/s (Sender / Quest) | tatsächlich Mbit/s (Median / höchster) | Kodieren p50 | Tracking bis Anzeige p50 | davon Dekodieren / Vsync |
|---|---|---|---|---|---|---|---|
| 01:55 | USB | 1344×1408, H.264, 30 | 72,0 / 72,0 | 14 / 31 | 7,6 ms | 70 ms | 22 / 17 ms |
| 11:32 | USB | 1680×1760, H.264, 60 | 69,7 / 69,0 | 56 / 61 | 11,3 ms | 99 ms | 29 / 21 ms |
| 11:39 | WLAN | 1344×1408, H.264, 40 | 60,0 / 60,0 | 36 / 42 | 7,6 ms | 122 ms | 27 / 43 ms |
| 11:53 | WLAN | 1680×1760, HEVC, 100 | 60,0 / 60,0 | 24 / 100 | 12,1 ms | 109 ms | 9 / 43 ms |
| 7.12., 14:49 | WLAN 6 GHz | 1680×1760, HEVC, 240 | 70,9 / 69,5 | 62 / 156 | 12,2 ms | 90 ms | 14 / 21 ms |

Was die Zahlen zeigen:
- **Die 60 Bilder/s über WLAN kamen nicht vom Netz.** Im Mitschnitt der Laufzeit wartete das Spiel 10,4 ms pro Bild darauf, dass der Sender das vorige Bild abnimmt. Gerendert hat es in 4 ms. Die GPU gab jedes Bild erst nach 16,5 ms frei, und DXMT meldete genau 60,0 FPS. Ursache war `d3d11.preferredMaxFrameRate = 60` aus Nightforges `dxmt.conf`. Nightforge hatte sie um 11:44 neben das Spiel geschrieben, zwischen der letzten USB-Runde und der ersten WLAN-Runde. Das Zusammentreffen mit dem Wechsel auf WLAN war Zufall.
- **Das Warten auf Vsync von 43 ms** über WLAN gehört dazu: Ein Strom mit 60 Bildern auf einer 72-Hz-Anzeige staut sich in der Quest.
- **HEVC dekodiert die Quest dreimal so schnell wie H.264** (9 statt 27 bis 29 ms). Der Mac kodiert HEVC bei 1680×1760 in 12,1 ms, bei 72 Hz bleiben 13,9 ms je Bild. Das ist knapp; der höchste p95-Wert lag bei 18 ms.
- **Die erlaubte Datenrate wird nicht ausgeschöpft.** Bei 100 Mbit/s Obergrenze lagen Spielszenen bei 55 bis 58 Mbit/s, Ladeszenen bei 4 bis 5. Der Sender nimmt für HEVC höchstens 240 Mbit/s an, für H.264 300; darüber lehnt er ab, weil die Dekoder solche Ströme nicht mehr lesen. Die WLAN-Regelung des Senders (senkt die Rate bei Paketverlust) hat in keiner Runde eingegriffen.
- **Das Netz:** eigenes WLAN nur für Mac und Quest. Nach den beiden WLAN-Runden hat Thomas auf 6 GHz gewechselt: 160 MHz Kanalbreite, der Mac mit 1,9 Gbit/s Verbindung, die Quest mit 2,4 Gbit/s. macOS warnt, weil das 6-GHz-Netz einen eigenen Namen hat. Das betrifft AirPlay und ähnliche Apple-Dienste, nicht diesen Strom.
- Foveated Encoding ist aus; die Ränder werden nicht stärker komprimiert als die Mitte.

### Runde vom 7.12.: WLAN ohne 60er-Grenze

7. Dezember, 14:49 bis 15:05, Gunman Contracts über das 6-GHz-Netz, HEVC, 1680×1760, bis 240 Mbit/s. Thomas: Es hat gut funktioniert, mit ein paar Unterbrechungen am Anfang, ein paar Aussetzern in der Mitte und Rucklern.

- **72 Bilder/s kommen über WLAN an.** In ruhigen Minuten meldet die Quest 72,0. Das Warten auf Vsync fällt von 43 auf 21 ms, die Latenz von 109 auf 90 ms.
- **Fünf Abbrüche in den ersten sieben Minuten**, danach neun Minuten keiner:
  - Dreimal kam 5 bis 6,5 s lang kein einziges Paket mehr von der Quest (weder Tracking noch Statistik). Der Sender trennt dann und verbindet neu; das Bild fehlte jeweils 9,5 bis 13 s (14:50:34, 14:53:23, 14:55:07).
  - Zweimal schloss die Quest die Steuerverbindung selbst und war nach 1,1 s wieder da (14:54:55, 14:56:03).
  - Vor den Abbrüchen lief der Strom unauffällig mit 72 Bildern/s; die WLAN-Regelung des Senders hat nie eingegriffen. Ob die Funkverbindung weg war oder der ALVR-Client stand, ist vom Mac aus nicht zu sehen: Das Systemprotokoll des Mac ist ohne Administratorrechte nicht lesbar. `vr-test.sh game wireless` pingt deshalb jetzt Quest und Router viermal pro Sekunde und schreibt beides mit.
- **Ruckler:** 1.826 von 62.192 Bildern kamen mehr als 20 ms nach dem vorigen (3 %). Sie häufen sich in der Minute nach einem Abbruch (14:51: 609, 14:56: 397; der Strom lief dort mit etwa 50 Bildern/s) und in zwei Spielminuten (15:02: 217, 15:03: 128).
  - In diesen Phasen wartet das Spiel auf die GPU, nicht auf den Kodierer: Die GPU gab ein Bild erst nach 19 bis 20 ms frei statt nach 13 bis 14, und der Sender nahm es danach in 1,5 ms ab. Die Kodierzeit blieb bei 12,2 ms.
  - Vom Abgeben eines Bildes bis es fertig ist vergehen im Mittel 13,7 ms bei 13,9 ms Bildabstand. Für durchgehend 72 Bilder/s fehlt Reserve. Dass die GPU selbst an der Grenze ist, folgt daraus nicht (nächster Abschnitt); am Abend gemessen, siehe [Messläufe ohne Brille](#messläufe-ohne-brille-am-712-die-gpu-ist-die-grenze).
  - Warum der Strom nach einem Abbruch eine Minute lang bei etwa 50 Bildern/s bleibt, ist offen.
- **Datenrate:** im Mittel 62 Mbit/s, in der Spitze 156. Die Obergrenze von 240 wird nicht erreicht.
- **Neuausrichten mit beiden Sticks:** im Protokoll kein Neuausrichten. Ob Thomas es probiert hat, ist offen.

### Wo die Leistung bleibt

Nach der Runde vom 7.12. gemessen, ohne Brille. Thomas' Vorgabe: nicht weniger Pixel, sondern mehr aus dem M5 Pro holen.

**Die Bildspur der Runde, aufgeteilt** (`engine/vr/trace-split.py`, 62.192 Bilder, ms):

| Abschnitt | p10 | p50 | p90 |
|---|---|---|---|
| Bildabstand | 13,4 | 14,1 | 16,8 |
| Spiel zeichnet (`xrBeginFrame` bis `xrEndFrame`) | 2,4 | 3,5 | 7,2 |
| danach bis zum nächsten `xrWaitFrame` | 1,8 | 2,8 | 4,4 |
| in `xrWaitFrame`: Schlaf bis zum Takt der Brille | 0,0 | 3,9 | 8,7 |
| in `xrWaitFrame`: gebremst, weil zwei Bilder noch nicht abgenommen sind | 0,0 | 0,0 | 9,8 |
| von `xrEndFrame` bis das Bild fertig ist | 11,9 | 13,7 | 16,1 |
| Abnahme durch den Sender danach | 1,3 | 1,6 | 1,9 |

- Das Spiel selbst braucht rund 6 von 14 ms und wartet den Rest. 44 % der Bilder werden gebremst, weil die Strecke dahinter nicht nachkommt.
- Die Strecke nach `xrEndFrame` dauert fast immer 12 bis 14 ms, auch in leichten Szenen. In ihr stecken zwei Dinge: DXMT übersetzt die Zeichenbefehle des Bildes nach Metal (im Wine-Prozess, also unter Rosetta), und die GPU führt sie aus. Welcher Anteil wem gehört, war hier noch nicht gemessen; „GPU an der Grenze“ war ein Schluss aus dieser Wartezeit. Die [Messläufe ohne Brille](#messläufe-ohne-brille-am-712-die-gpu-ist-die-grenze) zeigen: fast alles gehört der GPU.
- DXMT zählt seine Übersetzungszeit je Bild schon mit (für seine Anzeige) und kann Start und Ende jedes Befehlspuffers auf der GPU lesen. Ein kleiner Patch, der beides einmal pro Sekunde ins Protokoll schreibt, trennt die Anteile.
- Unity zeichnet bei uns jedes Auge in einem eigenen Durchgang: Der Patch `basalt-unity-multipass` meldet die dafür nötige Fähigkeit ab, weil sonst in manchen Spielen Licht und Nebel nur ein Auge erreichen. Das verdoppelt die Zeichenbefehle. `VR_SINGLE_PASS=1` vor `vr-test.sh game` schaltet auf einen Durchgang für beide Augen zurück; ob das Bild in Gunman Contracts dann stimmt, zeigt nur die Brille. **Für Gunman Contracts trifft das nicht zu:** Die Messung je Durchgang vom 8.12. zeigt, dass es trotz des Patches beide Augen in einem Durchgang zeichnet.
- `vr-test.sh game` schreibt jetzt jede Sekunde die Auslastung der GPU (IOAccelerator, ohne Administratorrechte lesbar) und den CPU-Anteil von Spiel und Sender mit (`game-<appid>-load-<Zeit>.log`).
- Der Mac bietet den Energiemodus „Hohe Leistung“; er war am 7.12. aus (Batterie und Netzteil auf „Automatisch“). Einstellung des Nutzers. Am 8.12. stand er am Netzteil auf „Hohe Leistung“; an der Bildrate im Hauptmenü ändert das nichts (Messläufe unten).
- Das Spiel bringt DLSS mit und meldet „DLSS is not supported“. DXMT kann DLSS auf MetalFX abbilden, wenn sich die GPU als Nvidia ausgibt; dieser Weg ist für Nightforge bisher ausgeschlossen.

**Der Kodierer allein** (`engine/vr/encbench.swift`: VideoToolbox mit den Einstellungen des Senders, bewegtes Testbild, kein Spiel läuft):

| Bild | Eingabe | Kodierzeit p50 | höchste Rate |
|---|---|---|---|
| 3360×1760 HEVC (heute) | BGRA | 12,8 ms | 77/s |
| 3360×1760 H.264 | BGRA | 12,0 ms | 81/s |
| 3360×1760 HEVC | NV12 | 10,8 ms | 92/s |
| 3360×1760 H.264 | NV12 | 9,9 ms | 99/s |
| 3360×1760 HEVC, 10 Bit | BGRA | 14,4 ms (p95 47) | – |
| 3360×1760 HEVC ohne Low-Latency-Regelung | BGRA | 16,0 ms | – |
| 2× 1680×1760 HEVC nebeneinander | BGRA | 11,0 ms | 77/s |
| 4128×2208 HEVC (Anzeige der Quest 3) | BGRA / NV12 | 18,3 / 16,2 ms | 54 / 61/s |
| 2688×1408 HEVC | BGRA | 8,7 ms | – |
| 2432×1152 HEVC | BGRA / NV12 | 7,2 / 5,5 ms | über 90/s |
| 2432×1152 HEVC, 10 Bit | BGRA | 7,6 ms | – |
| 1984×928 HEVC | BGRA | 6,2 ms | 127/s |

- In der Runde brauchte der Kodierer 12,2 ms, allein 12,8 ms: Er läuft an seiner eigenen Grenze, das Spiel bremst ihn nicht. Bei der heutigen Größe sind höchstens 77 Bilder/s möglich, also weder 80 oder 90 Hz noch die Auflösung der Anzeige. Zwei Kodierer nebeneinander bringen nichts.
- Während des Kodierens blieb die GPU-Auslastung auf Leerlaufniveau (12 bis 29 %). Der Kodierer nimmt dem Spiel keine GPU-Zeit.
- **NV12 statt BGRA:** Der Sender setzt die Augenbilder mit Metal zusammen und gibt BGRA weiter; VideoToolbox wandelt dann selbst um. Schreibt die Zusammensetzung gleich NV12, steigt die Grenze von 77 auf 92 Bilder/s. Kein Pixel geht verloren.
- **Foveated Encoding:** ALVRs Verfahren staucht vor dem Kodieren die Ränder und lässt die Mitte 1:1; der ALVR-Client auf der Quest entzerrt wieder. Der Client 20.14.1 kann es, TrailBridges Sender nicht („ALVR's foveated encoder transform is not implemented“). Mit ALVRs Voreinstellung werden aus 2064×2208 je Auge 2432×1152 für beide: 5,5 bis 7,2 ms statt 12,8, auch bei 90 Hz, und 10 Bit kostet dann kaum mehr. Der Kodierer trägt damit in der Bildmitte mehr Auflösung als heute, in etwa der halben Zeit; die Quest dekodiert entsprechend schneller.

**Andere Projekte:**

- TrailBridge VR 0.2.5 ist der neueste Stand; danach kam nur eine Änderung am README.
- ALVR (Windows, Linux; Treiber für SteamVR): Foveated Encoding, 10 Bit, geregelte Datenrate. Kein Sender für den Mac.
- WiVRn (Linux; eigene OpenXR-Laufzeit, eigene App auf der Brille): mehrere Kodierer für Bildteile nebeneinander, Foveation. Nur Linux.
- Virtual Desktop hat einen Mac-Streamer, aber kein PC-VR auf dem Mac. Steam Link ebenso.
- „OpenXR OSX“ wurde im Mai 2026 angekündigt (eigene Laufzeit, eigener Client); Stand nicht geprüft.
- Auf dem Mac ist kein Projekt weiter. Was die anderen besser machen, betrifft den Sender, und der Client auf der Quest versteht es schon.

**Reihenfolge:** erst messen (Anteile nach `xrEndFrame`, Auslastung), ein Durchgang für beide Augen im Headset vergleichen, NV12, Foveated Encoding, danach 10 Bit und mehr Hertz oder mehr Auflösung. Messpatch, NV12 und Foveated Encoding sind gebaut, siehe nächster Abschnitt. Nach den [Messläufen ohne Brille](#messläufe-ohne-brille-am-712-die-gpu-ist-die-grenze) entfällt der Vergleich mit einem Durchgang, und vor 10 Bit, mehr Hertz oder mehr Auflösung steht die GPU-Zeit je Bild.

### Gebaut am 7.12.: Lastprotokoll in DXMT, NV12, gestauchte Ränder

Die ersten Punkte der Reihenfolge sind gebaut und ohne Brille geprüft. In der Brille lief davon noch nichts.

**Lastprotokoll in DXMT** (`patches/dxmt-0.80-vr-load-log.patch`; `vr-test.sh game` schaltet es mit `DXMT_NF_LOAD_LOG=1` ein). Einmal je Sekunde steht im Protokoll des Spiels:

```
[nightforge-vr] 72.0 frames/s | per frame: encode … ms, GPU … ms, waits: present … commit … sync … ms (…x), … passes, … buffers | GPU busy … % (sum … %)
```

- `encode`: so lange übersetzt DXMTs eigener Thread die Zeichenbefehle eines Bildes nach Metal (ohne das Warten auf die Fensterfläche).
- `GPU`: so lange lief mindestens ein Befehlspuffer des Spiels auf der GPU, je Bild (aus Start und Ende jedes Puffers, wie Metal sie meldet). `GPU busy` ist derselbe Wert als Anteil der Sekunde; `sum` zählt überlappende Puffer mehrfach.
- `waits`: Wartezeiten des Spiel-Threads in DXMT (Bildvorrat, Übergabe an den Übersetzer, Synchronisieren mit ihm).
- Ein Programm ohne Fensterausgabe (`hello_xr`) bekommt nur Puffer je Sekunde und GPU-Anteil: `no Present | 72 buffers/s | GPU busy 2 %`.

**NV12 aus dem Kompositor** (`--encoder-input nv12`) und **gestauchte Ränder** (`--foveation light|alvr|…`), beides in `patches/trailbridge-streamer-foveation-nv12.patch`:

| `--foveation` | aus 1680×1760 je Auge wird | Anteil der Pixel |
|---|---|---|
| aus | 3360×1760 | 100 % |
| `light` (Mitte 60 % × 60 %, Ränder 2:1) | 2688×1408 | 64 % |
| `alvr` (ALVRs Voreinstellung: Mitte 45 % × 40 %, Ränder 4:1 und 5:1) | 1984×928 | 31 % |

Die Mitte bleibt pixelgenau, die Ränder werden vor dem Kodieren gestaucht, und der ALVR-Client entzerrt sie. Der Sender handelt das mit dem Client aus (`enable_foveated_encoding` und `foveated_encoding` in den Sitzungseinstellungen) und bricht ab, wenn der Client es nicht kann.

**Selbsttest des Kompositors** (`basalt-streamer composer-selftest`, ohne Spiel und ohne Brille; alle Punkte bestanden):

| Prüfung | Ergebnis |
|---|---|
| BGRA: jede Bildhälfte gegen ihr Auge | genau gleich |
| NV12 gegen BT.709 (Videobereich) nachgerechnet | höchstens 1 von 255 daneben |
| NV12 gegen VideoToolbox' eigene Umwandlung des BGRA-Bildes | höchstens 1 von 255 |
| HEVC kodiert und dekodiert, aus BGRA und aus NV12 | Farbflächen höchstens 3 und 2 von 255 daneben; beide Ströme tragen dieselben Farbangaben |
| Stauchen gegen den Rückweg des Clients (nach ALVRs `stream.wgsl`) | treffen sich auf 0,004 Pixel |
| gestaucht und entzerrt, im Mittel von 255 | Mitte 0,00; Ränder 0,36 (`light`) und 0,64 (`alvr`) |
| Zeit des Kompositors je Bild | BGRA 0,67 ms, NV12 0,37 ms, gestaucht 0,32 bis 0,38 ms |

**Die ganze Strecke ohne Brille** (`vr-test.sh headset local`, `vr-test.sh game local …`): Mit `--test-head-pose` denkt sich der Sender eine Kopfhaltung aus (1,6 m hoch, dreht sich langsam hin und her); ohne Kopfhaltung reicht weder `hello_xr` noch Unity ein Bild ein. Er setzt zusammen und kodiert wie für die Brille und legt den Strom in den Protokollordner.

Mit `hello_xr` liefen so vier Fassungen je 15 s bei 72 Bildern/s ohne Fehler: BGRA, NV12, NV12 mit `light`, NV12 mit `alvr`. Die Ströme haben 3360×1760, 2688×1408 und 1984×928 Pixel. Ein herausgegriffenes Bild zeigt beide Augen richtig herum und bei `alvr` die Würfel am Rand gestaucht. Von `xrEndFrame` bis das Bild fertig ist, vergehen dabei 1,3 bis 1,6 ms, im Spiel 13,7: Die Strecke selbst kostet wenig, die Zeit im Spiel gehört seinen Zeichenbefehlen.

**Messläufe als ein Kommando:** `engine/vr/vr-load-rounds.sh` fährt Gunman Contracts zweimal je 120 s ohne Brille, erst wie bisher, dann mit `VR_SINGLE_PASS=1`, und stellt beide Läufe nebeneinander: DXMTs Zeilen und die Auslastung (`engine/vr/load-lines.py`, Median der letzten 60 s) und die Bildspur (`trace-split.py`). Von jedem Lauf bleibt ein Bild aus dem kodierten Strom, damit zu sehen ist, was das Spiel gezeigt hat. Das Skript startet nur, wenn Nightforges Steam läuft, der Bildschirm entsperrt ist und der Mac am Netzteil hängt; `LOAD_ROUNDS_ANYWAY=1` übergeht die Prüfung von Bildschirm und Netzteil.

### Messläufe ohne Brille am 7.12.: die GPU ist die Grenze

7. Dezember, 21:51 bis 21:56, `LOAD_ROUNDS_ANYWAY=1 engine/vr/vr-load-rounds.sh`: Gunman Contracts zweimal je 120 s, 1680×1760 je Auge, HEVC aus BGRA, 72 Hz, erfundene Kopfhaltung. Der Mac lief **auf Akku** (74 → 66 %, Energiemodus „Automatisch“), der Bildschirm war entsperrt, sonst lief nichts Schweres. Beide Läufe standen nach rund 15 s Laden im Hauptmenü; die Bilder aus dem Strom zeigen es in beiden Augen gleich ausgeleuchtet. Im Spiel selbst ist nichts gemessen.

Median der letzten 60 s (in Klammern p10 bis p90):

| | wie bisher | `VR_SINGLE_PASS=1` |
|---|---|---|
| Bilder/s | 63,0 (62,2–65,6) | 62,9 (61,8–63,9) |
| DXMT übersetzt nach Metal, ms je Bild | 1,4 (1,3–1,4) | 1,4 (1,3–1,4) |
| GPU arbeitet, ms je Bild | 15,9 (15,2–16,1) | 15,9 (15,7–16,2) |
| GPU mit den Befehlspuffern des Spiels belegt | 100 % | 100 % |
| GPU-Auslastung des ganzen Mac (IOAccelerator) | 100 % | 100 % |
| Spiel zeichnet (`xrBeginFrame` bis `xrEndFrame`), ms | 2,2 | 2,3 |
| von `xrEndFrame` bis das Bild fertig ist, ms | 15,3 | 16,0 |
| Abnahme durch den Sender danach, ms | 1,6 | 1,6 |
| Bilder, die die Laufzeit bremst | 90 % | 91 % |
| Renderdurchgänge / Befehlspuffer je Bild | 39 / 2 | 39 / 2 |
| Spielprozess, CPU (Anteil eines Kerns) | 85 % | 85 % |
| Sender, CPU (Anteil eines Kerns) | 10 % | 10 % |

- **Die Zeit nach `xrEndFrame` gehört der GPU.** DXMT übersetzt die Zeichenbefehle eines Bildes in 1,4 ms. Die GPU ist danach 15,9 ms damit beschäftigt und ohne Pause belegt. Das Spiel wartet in `xrWaitFrame` rund 12 ms je Bild darauf, dass sie fertig wird. Es wartet weder auf Rosetta noch auf den Kodierer.
- **Im Hauptmenü reicht es für 63 statt 72 Bilder/s.** Für 72 müsste die GPU-Arbeit je Bild unter 13,9 ms fallen, also um mindestens 13 %.
- Während des Ladens (19 Durchgänge je Bild, 5,5 ms auf der GPU, sie ist zu 36 % belegt) hält derselbe Lauf 71 bis 72 Bilder/s. Die Strecke vom Spiel zum Sender bremst nicht.
- **Ein Durchgang für beide Augen ändert nichts.** Alle Zahlen sind gleich, auch die 39 Renderdurchgänge je Bild. Das spricht dafür, dass Unity in diesem Spiel mit dem Schalter genauso zeichnet wie ohne. Ob der Schalter im Spiel ankommt, zeigt das Protokoll nicht: Unity meldet in beiden Läufen „Render Mode: Single Pass Instanced“, das ist die Einstellung des Spiels. Ein Durchgang spart Zeichenbefehle, also CPU-Zeit, und die ist hier nicht knapp. Als Hebel für die Bildrate ist der Schalter damit erledigt, der Vergleich in der Brille entfällt. Der Grund steht in der Messung je Durchgang weiter unten: Das Spiel zeichnet ohnehin beide Augen in einem Durchgang.
- **Gestauchte Ränder und NV12 entlasten den Kodierer, nicht die GPU.** Sie senken Kodierzeit und Latenz und heben die Grenze des Kodierers. In Szenen, in denen die GPU länger als 13,9 ms braucht, bringen sie keine 72 Bilder/s.

**Wiederholt am Netzteil:** 8. Dezember, 14:34 bis 14:39, derselbe Befehl ohne `LOAD_ROUNDS_ANYWAY`. Der Mac hing am Netzteil (Akku 80 %, lädt nicht), dort im Energiemodus „Hohe Leistung“; Thomas war am Mac. Wieder das Hauptmenü, wieder 39 Renderdurchgänge je Bild in beiden Läufen. Je Zelle: wie bisher / `VR_SINGLE_PASS=1`.

| | Akku, „Automatisch“ (7.12.) | Netzteil, „Hohe Leistung“ (8.12.) |
|---|---|---|
| Bilder/s | 63,0 / 62,9 | 62,4 / 62,9 |
| DXMT übersetzt nach Metal, ms je Bild | 1,4 / 1,4 | 1,3 / 1,1 |
| GPU arbeitet, ms je Bild | 15,9 / 15,9 | 16,0 / 15,9 |
| GPU belegt | 100 % / 100 % | 100 % / 100 % |
| von `xrEndFrame` bis das Bild fertig ist, ms | 15,3 / 16,0 | 16,1 / 15,4 |
| Spielprozess, CPU (Anteil eines Kerns) | 85 % / 85 % | 83 % / 89 % |

- **Netzteil und „Hohe Leistung“ ändern nichts.** Die GPU braucht für das Hauptmenü 16 ms je Bild, auf Akku wie am Netzteil. Die Grenze ist die Arbeit, die das Spiel der GPU bei dieser Auflösung gibt, nicht die Stromversorgung.
- Weil sich nichts bewegt hat, braucht es keinen weiteren Lauf, der Netzteil und Energiemodus trennt.

**Das Fenster des Spiels auf dem Mac:** 8. Dezember, 14:43 bis 14:45, ein Lauf mit `-screen-fullscreen 0 -screen-width 640 -screen-height 360`, sonst wie oben. Das Spiel lädt im Fenster und stellt im Hauptmenü selbst wieder Vollbild ein, diesmal mit 960×600 statt 1512×982, also 39 % der Pixel. Die Zahlen bleiben: 62,7 Bilder/s, GPU 16,0 ms je Bild (15,7–16,2), 100 % belegt, 39 Renderdurchgänge. **Das Fenster kostet nichts Messbares.**

- Das Spiel hat dafür die Anzeige des Mac auf 960×600 gestellt (`Setting display mode` im Protokoll); nach dem Lauf stand sie wieder auf 3024×1964.
- Unity merkt sich die Fenstergröße in der Registry des Präfix (`HKCU\Software\<Hersteller>\<Spiel>`, Werte `Screenmanager …`). Der Lauf hat vier davon geändert. Sie waren vorher gesichert und sind zurückgespielt (zur Nebenwirkung auf die Lautstärkeregler siehe unten).

**Pixelzahl und Einstellungen des Spiels:** 8. Dezember, 14:50 bis 14:57, vier Läufe je 90 s am Netzteil, alle im Hauptmenü mit 39 Renderdurchgängen je Bild. Median der letzten 60 s.

| Lauf | Bilder/s | GPU je Bild | GPU belegt | gebremste Bilder |
|---|---|---|---|---|
| 1680×1760 je Auge (Vergleich, 14:34) | 62,4 | 16,0 ms | 100 % | 91 % |
| 1344×1408 je Auge, 64 % der Pixel | 72,0 | 10,6 ms | 76 % | 1 % |
| 1680×1760, `UnityGraphicsQuality` auf 0 | 62,6 | 16,0 ms | 100 % | 87 % |
| 1680×1760, Texturqualität und anisotrope Filterung auf 0 | 62,8 | 15,9 ms | 100 % | 87 % |

- **Die GPU-Zeit fällt mit der Pixelzahl.** 64 % der Pixel brauchen 66 % der Zeit. Aus den beiden Punkten: rund 1 ms fest und 2,5 ms je Million Pixel. Heute sind es 5,9 Millionen für beide Augen. Mit 1552×1632 je Auge (86 % der Pixel) käme das Menü auf 13,8 ms, also genau an die Grenze; mit 1472×1536 (76 %) auf 12,5 ms und damit auf 72 Bilder/s mit 10 % Reserve. Das sind Rechenwerte aus zwei Messpunkten.
- **Die Einstellungen des Spiels sind kein Hebel.** `UnityGraphicsQuality` setzt das Spiel beim Start selbst wieder auf 3. Texturqualität und anisotrope Filterung auf dem niedrigsten Wert ändern an der GPU-Zeit nichts; ob das Spiel sie beim Start übernimmt, ist nicht belegt. Eine eigene Einstellung für die Zeichenauflösung speichert das Spiel nicht.
- **Was bleibt:** Die Zeit fehlt nicht bei CPU, DXMT oder Kodierer, sondern bei den gezeichneten Pixeln: 39 Durchgänge über 5,9 Millionen Pixel. Die Fassung `light` der gestauchten Ränder hat genau 1344×1408 je Auge. Könnte das Spiel schon so zeichnen, mit voller Schärfe in der Mitte und weniger Pixeln am Rand, hielte es 72 Bilder/s mit einem Viertel Reserve. Metal kann das (Rasterisierungsraten je Bildbereich); DXMT nutzt es nicht, und ein Spiel mit vielen Zwischenbildern macht es nicht einfach.

**GPU-Zeit je Durchgang:** 8. Dezember, 15:07, ein Lauf von 90 s am Netzteil im Hauptmenü mit `PASS_LOG=1`. Der Patch `dxmt-0.80-vr-pass-log.patch` gibt jedem Render-, Compute- und Blit-Durchgang Zeitstempel der GPU an seinen Stufengrenzen; `engine/vr/pass-lines.py` mittelt die letzten 30 s (1898 Bilder). Die Messung bremst nicht: 63,3 Bilder/s und 15,8 ms GPU je Bild wie ohne sie.

Ein Bild hat 41 Durchgänge (40 Render, 1 Blit). Die teuren, in ms je Bild; die Deutung folgt aus Ziel und Reihenfolge und ist nicht aus dem Spiel abgelesen:

| Platz | Ziel | Zeit | Deutung |
|---|---|---|---|
| 10 | 1680×1760, zwei Ebenen, HDR-Farbe und Tiefe, frisch geleert | 7,4 | Hauptdurchgang: undurchsichtige Flächen mit Licht |
| 18 | dasselbe Ziel, weitergezeichnet | 3,5 | Transparentes, hier der Nebel |
| 6 | 1680×1760, zwei Ebenen, Normalen und Tiefe | 1,6 | Vorabdurchgang für Tiefe und Normalen |
| 19 | 1680×1760, zwei Ebenen, HDR-Farbe ohne Tiefe | 0,9 | Vollbild-Schritt der Nachbearbeitung |
| 7 bis 9 | 1680×1760, zwei Ebenen | 0,9 | weitere Vorabdurchgänge |
| 20 bis 37 | Kette von 840×880 bis 26×27 und zurück | 0,8 | Bloom und Abschluss |
| 13 bis 16 | 840×880, zwei Ebenen | 0,4 | Verdeckung in halber Größe |
| 4 | 8192×4096, nur Tiefe | 0,3 | Schattenkarte |
| 38 und 39 | Ausgabe in die beiden Augenbilder | 0,3 | |
| 40 | 1512×982 | 0,07 | das Fenster auf dem Mac |

- **Zwei Durchgänge nehmen zwei Drittel der GPU-Zeit:** der Hauptdurchgang mit dem Licht (7,4 ms) und der Nebel (3,5 ms). Mit dem Vorabdurchgang sind es drei Viertel. Alle Spannen zusammen ergeben 16,8 ms bei 15,8 ms Bildabstand; die Fragment-Stufen allein füllen die Zeit lückenlos.
- **Es ist Pixelarbeit, nicht Geometrie.** Die Vertex-Stufen aller Durchgänge brauchen zusammen 0,9 ms. Der Hauptdurchgang kostet 1,25 ms je Million gezeichneter Pixel, der Nebel 0,6.
- **Das Spiel zeichnet schon beide Augen in einem Durchgang.** Jeder augengroße Durchgang hat zwei Ebenen. Deshalb ändert `VR_SINGLE_PASS=1` nichts, und die frühere Annahme, jedes Auge werde einzeln gezeichnet, war für dieses Spiel falsch.
- **Auf unserer Seite ist nichts doppelt.** Keine zusätzlichen Kopien, das Fenster auf dem Mac kostet 0,07 ms, die Ausgabe in die Augenbilder 0,3 ms.
- Ob der übersetzte Shader des Hauptdurchgangs langsamer ist, als er sein müsste, steht im nächsten Abschnitt.

**Shader des Hauptdurchgangs und DXMTs Übersetzung:** 8. Dezember, 15:36 bis 15:47, drei Läufe im Hauptmenü am Netzteil. Das Durchgangs-Protokoll nennt jetzt zu jedem Durchgang die Zeichenaufrufe und ihre Shader. Der Patch `dxmt-0.80-vr-shader-probe.patch` schreibt den Direct3D-Code der Shader mit (`DXMT_NF_SHADER_DUMP`) und kann die Rechenweise der Pixel-Shader umstellen (`DXMT_NF_MATH`). Die Übersetzung stammt aus DXMTs Shader-Cache und ist mit `llvm-dis` gelesen; `engine/vr/shader-look.py` stellt beides nebeneinander.

Was der Hauptdurchgang zeichnet:

- 583 Zeichenaufrufe, bis auf einen alle mit demselben Pixel-Shader (`ps_eba02493`). Der Vorabdurchgang zeichnet dieselben 583 Objekte mit einem kleinen Shader, der Nebel-Durchgang hat 22 Aufrufe mit fünf Shadern.
- Der Shader hat 1037 Direct3D-Anweisungen. 90 davon fragen eine Schattenkarte ab: weiche Schatten an drei Stellen (Hauptlicht und zwei Schleifen über weitere Lichter), jede mit Zweigen für 1, 4, 9 oder 16 Abfragen. Dazu kommen 10 Texturabfragen und 5 Schleifen. Wie viele Lichter und welche Güte im Menü laufen, zeigt der Code nicht.

Wie DXMT ihn übersetzt:

- **Eins zu eins.** 220 `mad` werden 220 `air.fma`, 90 `sample_c_lz` werden 90 `sample_compare_depth_2d` auf fester Stufe 0, 142 `mul` werden 142 `fmul`, 24 `dp3` werden 24 `air.dot`. Um die Abfragen steht nichts Zusätzliches, keine Prüfungen, kein Begrenzen.
- Der Zwischencode hat 2982 Zeilen; die Hälfte davon sortiert nur Register um, was der Compiler der GPU auflöst.
- Der Shader verwirft keine Pixel und schreibt keine eigene Tiefe. Die GPU kann verdeckte Flächen also aussortieren, bevor sie rechnet. Ob sie es tut, zeigt die Messung nicht: Diese GPU bietet als Zähler nur Zeitstempel, keine Zahl gerechneter Pixel.
- **Der Unterschied liegt in der Rechenweise.** DXMT erlaubt dem Compiler der GPU, Rechnungen umzuformen (zusammenfassen, umsortieren, Kehrwert statt Division), wenn der Direct3D-Code das Kennzeichen `refactoringAllowed` trägt. 108 der 120 Shader, die das Spiel bis ins Menü anlegt, sind Shader Model 4.0 und tragen es nicht; die 12 mit Shader Model 5.0 tragen es alle. Die 108 übersetzt DXMT mit strenger Rechnung: Im Hauptshader hat keiner der 665 Rechenschritte eine Erlaubnis.

Gemessen, je 30 s am Ende des Laufs, Zeiten in ms je Bild:

| Lauf | Bilder/s | GPU | Hauptdurchgang | Nebel | alle Spannen |
|---|---|---|---|---|---|
| wie bisher, streng | 63,0 | 15,9 | 7,35 | 3,51 | 16,7 |
| gelockert (`DXMT_NF_MATH=relaxed`) | 71,4 | 14,0 | 6,90 | 2,32 | 14,8 |
| dazu „kein NaN, kein Unendlich“ (`fast`, Metals Voreinstellung) | 71,5 | 14,0 | 6,90 | 2,32 | 14,8 |

- **1,9 ms je Bild weniger bei gleicher Pixelzahl**, 12 % der GPU-Zeit. Das Menü kommt damit von 63 auf 71 Bilder/s und liegt an der Grenze von 13,9 ms, nicht darunter: Die GPU bleibt zu 100 % belegt.
- Der Nebel gewinnt ein Drittel (1,2 ms), der Hauptdurchgang 6 % (0,45 ms), der Rest zusammen 0,25 ms. „Gelockert“ sind die Erlaubnisse, die DXMT bei gekennzeichneten Shadern ohnehin setzt. Die Annahme „kein NaN, kein Unendlich“ bringt darüber hinaus nichts.
- DXMTs Ausgabe ändert sich dabei kaum (2979 statt 2982 Zeilen, 654 von 662 Rechenschritten mit Erlaubnis). Den Gewinn holt der Compiler der GPU.
- Das Bild aus dem Strom zeigt in allen drei Läufen dieselbe Szene mit gleichem Licht, Nebel und Glanz auf dem Boden. Pixel für Pixel ist es nicht verglichen: Die Testbewegung des Kopfes steht zum Zeitpunkt des Bildes jeweils woanders.
- Umgestellt sind nur Pixel-Shader. Vertex-Shader rechnen wie bisher, damit Vorabdurchgang und Hauptdurchgang dieselbe Tiefe ergeben.

**Als Schalter im VR-Lauf:** `VR_RELAXED_MATH=1` vor `engine/vr/vr-test.sh game …` schaltet die gelockerte Rechnung ein und gibt diesen Übersetzungen einen eigenen Shader-Cache (`dxmt-cache-relaxed`). `engine/vr/vr-load-rounds.sh` kennt dafür die Runde `relaxed` (`ROUNDS="normal relaxed"` stellt beide nebeneinander).

- Geprüft am 8. Dezember, 15:57, 75 s im Hauptmenü: 71,8 Bilder/s, GPU 14,0 ms je Bild, Hauptdurchgang 6,99 ms, Nebel 2,19 ms. Das sind die Werte der Messläufe.
- Der eigene Cache enthält bisher nur die Shader des Menüs. Die erste Runde in einem Level übersetzt dessen Shader neu, und die GPU kompiliert sie neu; das kann beim ersten Laden stocken. Ab der zweiten Runde liegt alles im Cache.
- Ohne den Schalter läuft alles wie bisher, mit dem gewohnten Cache.

Was das nicht trägt:

- Gemessen ist das Hauptmenü, ohne Brille, an einem Spiel. Im Level können andere Shader zählen.
- Ein Shader, der sich auf die genaue Rechnung verlässt (etwa Rauschen aus Nachkommastellen), kann gelockert anders aussehen. Gesehen wurde das hier nicht; geprüft ist nur diese eine Szene.
- Warum die Shader-Model-4.0-Shader das Kennzeichen nicht tragen, ist nicht untersucht. Fehlt es bei 4.0 grundsätzlich, träfe die strenge Rechnung viele Unity-Spiele unter DXMT, auch außerhalb von VR. Das ist eine Vermutung aus diesem einen Spiel.
- Mehr als diese 1,9 ms hat die Übersetzung nicht gezeigt. Die übrigen 6,9 ms des Hauptdurchgangs kommen nach diesem Befund aus dem, was das Spiel rechnen lässt: bis zu 16 Abfragen der Schattenkarte je Licht und Pixel.

**Nebenwirkung der Messreihe, behoben:** Das Zurückspielen der Spieleinstellungen (`reg export`, danach `reg import`) hat vier Werte beschädigt. Unity legt Kommazahlen als 8 Byte unter dem Typ `REG_DWORD` ab; Wines `reg export` schreibt davon nur 4 Byte. Die vier Lautstärkeregler des Spiels standen danach auf dem kleinsten Wert. Der Vergleich „Wert für Wert“ hat das nicht gezeigt, weil auch `reg query` nur 4 Byte anzeigt.

- Behoben: Die vier Werte `Slider_…Volume` sind entfernt; beim nächsten Start (15:36) hat das Spiel sie selbst neu geschrieben, alle vier stehen auf 1,0. Hatte Thomas eigene Lautstärken eingestellt, sind sie verloren und im Spiel neu zu setzen. Die gesicherten 4 Byte (alle null) passen zu glatten Werten wie 1,0 oder 0,5.
- Die Körpergröße (`SaveHVRHeight`) steht auf 1,60 m; das Spiel hat sie selbst neu geschrieben, und die gesicherten 4 Byte passen zu 1,60.
- Die Messwerte berührt das nicht: Die Bilder aus dem Strom zeigen vor und nach dem Zurückspielen dieselbe Ansicht des Menüs.
- Für künftige Läufe: Einstellungen eines Unity-Spiels nicht mit `reg export` und `reg import` sichern. Nur die ganzzahligen Werte merken, die ein Lauf ändert, und genau diese mit `reg add` zurücksetzen.

Was die Messung nicht trägt:

- Sie zeigt nur das Hauptmenü. In der Runde im Headset dauerte die Strecke nach `xrEndFrame` 13,7 ms, in ruhigen Minuten kamen 72,0 Bilder/s an: Die Level liegen teils unter, teils über der Grenze.
- „Belegt“ ist die Zeit vom Beginn bis zum Ende der Befehlspuffer des Spiels auf der GPU. Das Fenster des Spiels auf dem Mac steckt darin (es wird in jedem Bild mitgezeichnet), und das Zusammensetzen im Sender (0,4 bis 0,7 ms je Bild) verzögert sie. Wie viel beides ausmacht, trennt die Messung nicht.

**Was daraus für die Runden über WLAN folgt:**

- **Ruckler** sind GPU-Zeit: Braucht eine Szene mehr als 13,9 ms, kommen weniger als 72 Bilder/s, und die Brille zeigt Bilder doppelt. Das passt zur Runde vom Nachmittag, in der die GPU ein Bild in den Ruckelphasen erst nach 19 bis 20 ms freigab. Abhilfe liegt bei der GPU-Arbeit je Bild, nicht beim Sender.
- **Abbrüche** folgen nicht aus der Last auf dem Mac. Auch bei voll belegter GPU nimmt der Sender jedes Bild in 1,6 ms ab und braucht 10 % eines Kerns. In der Runde lief der Strom vor jedem Abbruch mit 72 Bildern/s, und es fehlten die Pakete von der Quest. Es bleiben Funkstrecke und Client; der Ping-Mitschnitt der nächsten Runde über WLAN entscheidet.
- **50 Bilder/s in der Minute nach einem Abbruch:** weiter offen. Ohne Brille lässt sich ein Abbruch nicht nachstellen.

**Hebel für die GPU-Zeit** (Netzteil, Energiemodus, das Fenster des Spiels und seine Einstellungen sind es nicht, siehe oben):

- die Pixel-Shader gelockert rechnen lassen (`VR_RELAXED_MATH=1`): 1,9 ms je Bild im Menü, gemessen, ohne einen Pixel zu streichen. Es fehlt der Blick in ein Level und in die Brille;
- die beiden teuren Durchgänge sind danach weiter die teuren (Hauptdurchgang 6,9 ms, Nebel 2,3 ms). An der Übersetzung liegt das nicht mehr, sondern an den weichen Schatten und am Nebel des Spiels;
- am Rand weniger Pixel zeichnen statt nur kodieren (Foveated Rendering): bis zu einem Drittel weniger GPU-Zeit, braucht aber Unterstützung in DXMT oder im Spiel, die es heute nicht gibt;
- überall weniger Pixel zeichnen (1472×1536 je Auge hielte im Menü 72 Bilder/s), mit oder ohne Hochrechnen durch MetalFX: widerspricht Thomas' Vorgabe „nicht weniger Pixel“.

Nach den Läufen beider Tage geprüft: kein Spielprozess übrig, im Spielordner keine eingelegten Dateien, der Eintrag `ActiveRuntime` wieder entfernt. Nightforge und sein Steam liefen weiter.

### Runde vom 12.12.: gelockerte Rechnung in der Brille

12. Dezember, 14:10 bis 14:18, Gunman Contracts über WLAN wie am 7.12. (HEVC, 1680×1760, bis 240 Mbit/s), mit `VR_RELAXED_MATH=1` und `DXMT_NF_PASS_LOG=1`. Der Mac lief auf Akku (74 %). Das Spiel lief gut sieben Minuten, nach dem Laden in zwei Szenen.

- **72 Bilder/s fast durchgehend.** Die Quest meldete nach der ersten Minute im Median 71,5 Bilder/s. Von 29.944 Bildern kamen 191 mehr als 20 ms nach dem vorigen (0,6 %; am 7.12. waren es 3 %). 112 davon fielen in die erste Minute, in der das Spiel lud und die Shader der Szenen zum ersten Mal übersetzt wurden; danach waren es 0,3 %.
- **Keine Abbrüche.** Von 1.720 Pings an die Quest ging einer verloren, an den Router keiner; die längste Antwort kam nach 41 ms. Die Latenz lag im Median bei 80 ms (7.12.: 90 ms).
- **Die GPU hatte Luft:** 9 bis 12 ms je Bild in den beiden Szenen. Nur 7 % der Bilder warteten auf das Bildbudget, im Menü ohne Brille waren es 90 %. Der Hauptdurchgang kostete 3,8 und 3,2 ms, etwa die Hälfte des Menüs.
- **Was das für den Schalter heißt:** Beide Szenen sind leichter als das Menü. Nach dem Gewinn im Menü (12 %) hätten sie wohl auch ohne den Schalter 72 Bilder/s gehalten. Die Runde zeigt, dass der Schalter in der Brille läuft, aber nicht, wie viel er dort bringt. Die Ruckler vom 7.12. fielen vor allem in die Minuten nach Abbrüchen, und die gab es diesmal nicht.
- Der eigene Shader-Cache wuchs von 86 auf 422 Übersetzungen. Die nächste Runde findet die Shader dieser Szenen vor.
- **Neuausrichten klappt nicht** (Thomas). Im Protokoll der Laufzeit steht kein Neuausrichten. Die Kennungen der Stick-Klicks, auf die die Laufzeit wartet, sind dieselben, die der ALVR-Client sendet (nachgerechnet wie in ALVR 20.14.1), und der Sender reicht alle Knöpfe an die Laufzeit weiter. Ohne Brille, mit erdachten Klicks auf demselben Weg, richtet die Laufzeit richtig neu aus (`vr-test.sh recenter`). Ob die Klicks der Quest ankamen, schrieb in dieser Runde nichts mit; das tun Sender und Laufzeit jetzt. Hielt Thomas die Meta-Taste, merkte das Spiel davon wahrscheinlich nichts; die Weitergabe ist jetzt gebaut (siehe [Höhe und Ausrichtung](#höhe-und-ausrichtung)).

Nach der Runde geprüft: kein Spielprozess übrig, im Spielordner nichts eingelegt, `ActiveRuntime` entfernt. Nightforge und sein Steam liefen weiter.

### OpenComposite für OpenVR-Spiele

`engine/vr/build-opencomposite-vr.sh` baut OpenComposite (Commit `cff07db`) mit Homebrews mingw-w64 zu `vrclient_x64.dll`. Die Quellen sind für MSVC geschrieben. Nötig waren:
- `-DWIN32`, das MSVC setzt, mingw unter `-std=c++20` aber nicht;
- ein kleines `atlbase.h` mit `CComPtr` und `CComQIPtr` (mingw hat kein ATL);
- eine vorab eingebundene Datei mit `fsync` und `CD3D11_VIEWPORT` (Hilfsklasse aus dem Windows-SDK);
- ein Patch mit den Stellen, die MSVC durchgehen lässt: `wstring` an `ifstream`, leeres `__VA_ARGS__`, die Bibliotheksgruppe beim Linken (GNU ld braucht sie wie unter Linux) und der Protokoll-Strom. Den legt OpenComposite als globale Variable an, und andere statische Initialisierer schreiben schon vorher hinein. Mit GCC ist die Reihenfolge anders als mit MSVC, die DLL stürzte beim Laden ab (`DllMain` schlug fehl, Zugriff auf einen noch nicht angelegten `ofstream`). Er entsteht jetzt beim ersten Gebrauch;
- eine Importbibliothek für `vulkan-1.dll` aus Wines eigener DLL und die Khronos-Header v1.3.296;
- ein `windres`-Aufruf ohne `-fvisibility`, das CMake sonst an Ressourcendateien weiterreicht.

OpenComposite steht unter GPL-3.0 und wird nur auf diesem Mac zum Testen gebaut. `vr-test.sh game` erkennt ein OpenVR-Spiel an seiner `openvr_api.dll` und setzt `VR_OVERRIDE`; `openvr_api.dll` lädt dann OpenComposites `vrclient_x64.dll` statt SteamVR. Ältere Fassungen von `openvr_api.dll` (die von Unity 5.6) verlangen vorher OpenVRs Pfaddatei `openvrpaths.vrpath` und melden sonst `PathRegistryNotFound` (110). Das Skript legt sie für die Dauer des Laufs im Prefix an und nimmt sie danach wieder weg, ebenso OpenComposites Protokollordner (das Protokoll kommt nach `~/Library/Caches/nightforge-vr/logs`).

Stand mit Hold the door! ohne Brille: OpenComposite lädt, findet die Laufzeit, startet die OpenXR-Sitzung mit D3D11 und beginnt sie. In einem Versuch beendete Unity die Sitzung sofort wieder (`VR_ShutdownInternal`), im nächsten blieb sie offen. In beiden Fällen ruft das Spiel kein `xrWaitFrame` auf. Vermutlich wartet es auf eine gültige Kopfposition; die gibt es nur mit der Quest.

Der Selbsttest ohne Brille (`game selftest`) zählt bei echten Spielen keine Bilder: Er schickt keine Kopfposition, und Unity reicht ohne gültige Pose keine Ebene an die Laufzeit. Für die Bildrate taugt er trotzdem (DXMT meldet sie), und mit `SELFTEST_LINGER=<s>` läuft das Spiel nach dem Ende des Senders noch so lange weiter.

## Übergabe: Leinwand im Headset

Für den nächsten Schritt: Nightforges Oberfläche als Leinwand in der Brille, bedient mit den Controllern der Quest. Dieser Abschnitt beschreibt nur; gebaut ist davon nichts. Die Pfade meinen TrailBridge VR v0.2.5 mit unserem Patch (`streamer/Sources/` und `runtime/pe/`), die Zeilennummern gelten für diesen Stand.

### Aufbau des Senders

`basalt-streamer` ist ein Prozess ohne Fenster. `BasaltStreamerApp.runSession` (`BasaltStreamer/App.swift`) legt alle Teile einmal an, verbindet sie über Rückrufe und wartet dann auf sein Ende (SIGINT oder SIGTERM). Größe und Bildrate des Kodierers stehen ab dem Start fest.

| Teil | Datei in `BasaltCore/` | Aufgabe | läuft auf |
|---|---|---|---|
| `RuntimeLink` | `RuntimeLink.swift` | Steuerkanal zur OpenXR-Laufzeit im Spiel: lauscht auf 127.0.0.1, schreibt Port und Token in die Steuerdatei (`BASALT_CONTROL`), nimmt Swapchains und fertige Bilder an, schickt Kopfhaltung, Hände und Knöpfe | Warteschlange `basalt.runtime-link` |
| `RuntimeStereoComposer` | `RuntimeStereoComposer.swift` | setzt zwei Augenbilder (IOSurface) mit Metal nebeneinander, staucht auf Wunsch die Ränder, gibt BGRA oder NV12 aus | Metal; Rückruf auf `basalt.runtime-stereo-composer.completions` |
| `VideoEncoder` | `Encoder.swift` | VideoToolbox; höchstens zwei Bilder gleichzeitig in Arbeit | Rückruf auf einem Thread von VideoToolbox |
| `AlvrVideoStreamRouter`, `AlvrVideoStreamSender` | `AlvrVideoStream.swift` | zerlegt das kodierte Bild in Pakete und schickt sie zur Brille (UDP 9944, am Kabel TCP); liest in Gegenrichtung Kopfhaltung, Haltung der Hände und Statistik | `basalt.alvr.video` |
| Sitzung mit dem ALVR-Client | `AlvrControl.swift`, `AlvrSession.swift` | Aushandeln (TCP 9943), danach Knöpfe, Sichtfeld und Augenabstand, Bitten um ein Schlüsselbild | `basalt.alvr.control.live` |
| `AlvrDiscoveryListener`, `HeadsetReconnectController` | `Discovery.swift`, `HeadsetReconnectController.swift` | hört die Rufe des ALVR-Clients (UDP 9943), baut die Verbindung auf und nach einem Abbruch wieder | `basalt.discovery`, ein Swift-Task |
| `ScreenCapture`, `StereoFrameComposer` | `Capture.swift`, `StereoFrameComposer.swift` | eine zweite Bildquelle, die es schon gibt: der ganze Bildschirm über ScreenCaptureKit, für beide Augen verdoppelt. Nur ohne `--runtime` | `basalt.capture` |
| Ton | `GameAudioTap.swift`, `GameAudioCapture.swift` | Ton des Macs zur Brille | eigene Warteschlangen |

**Der Weg eines Bildes** (`link.onFrame`, App.swift Zeile 304):

1. Das Spiel legt seine Swapchains an. Die Laufzeit meldet je Swapchain die Nummern der IOSurfaces (`CREATE_SWAPCHAIN`); `RuntimeLink.handleCreateSwapchain` holt sie mit `IOSurfaceLookup` und hält sie fest. DXMT legt sie dafür als globale IOSurface an (`IOSurfaceIsGlobal`).
2. Nach `xrEndFrame`, sobald die GPU fertig ist, schickt die Laufzeit `FRAME_READY`: je Auge Swapchain, Bildnummer und Ausschnitt, dazu den Zeitstempel der Kopfhaltung, für die das Bild gezeichnet wurde. `handleFrameReady` ruft `onFrame(frame, consumption)`.
3. `onFrame` prüft, ob eine Brille verbunden ist und der Kodierer Platz hat, und ruft `runtimeComposer.composeAsync(left:right:leftRect:rightRect:)`.
4. Ist Metal fertig, folgt `consumption.complete()` (die Laufzeit bekommt `FRAME_CONSUMED` und gibt das nächste Bild frei) und dann `encoder.encode(pixelBuffer, pts:)`. Der Zeitstempel der Kopfhaltung reist als `pts` mit.
5. Der Rückruf des Kodierers (App.swift Zeile 209) gibt das kodierte Bild an `alvrVideo.send(annexB:isIDR:timestampNanoseconds:)`. Der ALVR-Client zeigt es mit der Kopfhaltung dieses Zeitstempels, und die Quest gleicht die Kopfdrehung seither aus.

**Die Gegenrichtung** (`connectHeadset`, App.swift ab Zeile 589): `videoSender.onHeadPose`, `onControllerMotion` und `onControllerMask` kommen aus dem Videokanal; `handshake.onButtons`, `onViewsConfig` und `onActiveInteractionProfile` aus dem Steuerkanal der Brille. Alle sechs reichen heute nur an `runtimeLink.publish…` weiter.

### Wo die Leinwand als zweite Bildquelle einhängt

Die vorhandene Bildschirm-Quelle taugt dafür nicht: Sie braucht die Freigabe „Bildschirmaufnahme“, nimmt den ganzen Bildschirm, und ihr Bild klebt am Kopf, weil es mit der jeweils neuesten Kopfhaltung gesendet wird, ohne für sie gezeichnet zu sein.

Die Leinwand gehört an dieselbe Stelle wie das Spiel, vor `runtimeComposer.composeAsync`. Sie liefert, was die Laufzeit liefert: zwei Augenbilder als IOSurface und den Zeitstempel einer Kopfhaltung. Stauchen, NV12, Kodierer und Versand bleiben, wie sie sind, und der Client braucht keine Änderung.

- **Neuer Teil im Sender** (Arbeitsname `CanvasSource`): hält Nightforges Fensterbild als Metal-Textur und zeichnet es als Rechteck in einem dunklen Raum, einmal je Auge, in zwei eigene IOSurfaces der Größe `options.perEyeResolution`.
  - Kopfhaltung mit Zeitstempel: aus `videoSender.onHeadPose` (Zeile 670), dort zusätzlich abzweigen.
  - Augenabstand und Sichtfeld je Auge: `AlvrViewsConfig` aus `handshake.onViewsConfig` (Zeile 589).
  - Takt: ein eigener Zeitgeber in der Bildrate der Brille. Die Leinwand steht nur ruhig im Raum, wenn jedes Bild für eine frische Kopfhaltung gezeichnet ist.
  - Übergabe: derselbe Ablauf wie in `link.onFrame`, Schritte 3 bis 5. Am einfachsten wird der Rumpf von `link.onFrame` eine Funktion, die beide Quellen rufen.
- **Nightforges Fensterbild:** Nightforge zeichnet sein Fenster in eine globale IOSurface und nennt dem Sender Nummer und Größe. Der Sender holt sie mit `IOSurfaceLookup` und macht daraus eine Textur, wie `RuntimeStereoComposer.source(for:)` es für die Spielbilder tut (Zeile 365). Diesen Weg nutzt DXMT schon, auf diesem macOS geprüft. Apple führt `IOSurfaceIsGlobal` als veraltet; die Alternative ist ein Mach-Port (`IOSurfaceCreateMachPort`). Ob Nightforge sein Fenster ohne die Freigabe „Bildschirmaufnahme“ in eine IOSurface bekommt, ist ungeprüft.
- **Strombudget:** Nightforge erneuert die IOSurface nur bei einer Änderung oder mit etwa 30 Hz. Der Sender zeichnet trotzdem im Takt der Brille. Der Kompositor braucht je Bild unter 1 ms; wie viel der Kodierer für ein fast stehendes Bild braucht, ist nicht gemessen.
- **Kanal zwischen Nightforge und Sender:** Startet Nightforge den Sender als Kindprozess, genügen dessen Standardeingabe und Standardausgabe (Zeilen für Fläche, Knopf, Sitzung). `ParentProcessWatch.swift` enthält die Überwachung, die den Sender beendet, wenn sein Elternprozess verschwindet; im Sender ist sie nicht verdrahtet.

### Umschalten zwischen Leinwand und Spiel

Vom Spiel erfährt der Sender nur über den Steuerkanal:

| Ereignis | Auslöser im Spiel | Stelle im Sender |
|---|---|---|
| Sitzung beginnt | `xrCreateSession` ruft `controlSessionCreated` (`graphics.cpp`, `control.cpp`): Die Laufzeit liest die Steuerdatei, verbindet sich und schickt `HELLO` mit dem Token | `RuntimeLink.completeHello`, dann `link.onHello` (App.swift Zeile 293) |
| erstes Bild | `xrEndFrame` mit einer Ebene, GPU fertig | `link.onFrame` (Zeile 304) |
| Sitzung endet | `xrDestroySession` ruft `controlSessionDestroyed` und schickt `TEARDOWN`. Ebenso, wenn die Verbindung abreißt (Spiel beendet oder abgestürzt) oder ein neues `HELLO` die alte Sitzung ersetzt | `RuntimeLink.dropConnection`, dann `link.onTeardown` (Zeile 298) |

- Zum Spiel umschalten beim ersten Bild, nicht bei `HELLO`. Dazwischen lädt das Spiel, und manche Spiele öffnen eine Sitzung und reichen lange kein Bild ein (Hold the door! ohne Kopfhaltung). So lange bleibt die Leinwand stehen, etwa mit „Spiel startet“.
- Zurück zur Leinwand bei `onTeardown`. `xrBeginSession`, `xrEndSession` und der Zustand der Sitzung werden nicht gemeldet. Für Ladepausen mitten im Spiel braucht es deshalb eine eigene Regel, etwa die Leinwand nach einer Sekunde ohne Bild.
- Beide Quellen teilen sich Kompositor und Kodierer; ein Schalter mit zwei Zuständen entscheidet, wer einreicht. Beim Wechsel `encoder.forceKeyframe()`, wie heute bei `onHello`.
- Der Sender muss vor dem Spiel laufen und über mehrere Spiele hinweg; heute startet `vr-test.sh` ihn je Lauf. Im Betrieb mit Brille schreibt er die Steuerdatei erst nach dem Aushandeln; dass es sie gibt, ist das Zeichen, dass ein Spiel starten darf. Die Größe je Auge gilt dann für alle Spiele, solange der Sender läuft.
- Höhe und Blickrichtung richtet die Laufzeit für das Spiel selbst ein (`space.cpp`, unser Patch zum Neuausrichten). Die Leinwand im Sender sieht die rohe Kopfhaltung der Brille und braucht eine eigene Regel, wo sie steht, etwa vor dem Kopf im Augenblick des Verbindens.

### Controller der Quest und der Weg zu PadFocus

| Was | kommt an in | Inhalt |
|---|---|---|
| Knöpfe, Sticks, Abzüge | `handshake.onButtons` (App.swift Zeile 597; Steuerkanal, `AlvrControl.swift`) | Liste von `AlvrButtonEntry`: ALVRs Pfadnummer (64 Bit) und ein Wert, entweder an/aus oder eine Zahl (Abzug 0 bis 1, Stick −1 bis 1) |
| Haltung der Hände | `videoSender.onControllerMotion` (Zeile 675; Videokanal) | Lage, Drehung und Geschwindigkeit je Hand, für einen Zeigestrahl |
| welche Hand verfolgt wird | `videoSender.onControllerMask` | Bitmaske |
| Vibration zur Hand | `videoSender.sendHaptics`, heute gerufen aus `runtimeLink.onHaptic` (Zeile 683) | Dauer, Frequenz, Stärke |

- Welche Pfadnummer welcher Knopf ist, steht in der Laufzeit: `runtime/pe/input.cpp`, Tabelle ab Zeile 312 (`/user/hand/right/input/a/click`, `/user/hand/left/input/thumbstick/x` und so weiter, für die Touch-Controller der Quest). Der Sender kennt die Bedeutung nicht.
- Heute geht alles an `runtimeLink.publishButtons`. Für die Leinwand entscheidet derselbe Schalter wie beim Bild: Spiel sichtbar, dann an die Laufzeit; Leinwand sichtbar, dann an Nightforge. Beim Wechsel wird die Seite zurückgesetzt, die die Eingaben verliert (`runtimeLink.resetInputs()` gibt es dafür), damit kein Knopf gedrückt hängen bleibt.
- In Nightforge kommen Controller in `InputRouter.attach` an (`Sources/Nightforge/InputRouter.swift`, Zeile 491): je Element eines `GCExtendedGamepad` ein Handler, der `steer`, `scrollWithStick` und die Aktionen der Knöpfe ruft; von dort geht es zu `PadFocus`. Zwei Wege ohne virtuelles HID-Gerät:
  1. Die Rümpfe dieser Handler werden benannte Aktionen, die auch der Kanal vom Sender ruft.
  2. Nightforge legt einen Controller im eigenen Prozess an (`GCController.withExtendedGamepad()`, ein „Snapshot“, dessen Elemente sich setzen lassen) und gibt ihn wie einen echten an `attach`. Ob seine Handler beim Setzen auslösen, ist ungeprüft.
- Belegung als Vorschlag: linker Stick für die Richtung, A bestätigt, B geht zurück, X und Y wie am Pad, der Menüknopf links öffnet das Menü. Der Systemknopf rechts gehört der Quest.

### Ungeprüft

- Nightforges Fenster in eine IOSurface, ohne Freigabe „Bildschirmaufnahme“.
- Ob die Leinwand ruhig im Raum steht, wenn der Sender sie selbst zeichnet (Verzögerung zwischen Kopfhaltung und Anzeige); das zeigt nur die Brille.
- Der Snapshot-Controller als Eingang für `InputRouter`.
- Wie Raum und Leinwand aussehen, legt Thomas fest, bevor es Produkt wird.

## Leinwand, Stufe L1

Gebaut ist die Sender-Seite der Leinwand, geprüft ohne Brille (8.12.). Nightforges App ist nicht angefasst. Der Code steht im Patch `engine/vr/patches/trailbridge-streamer-l1-canvas.patch` (wird nach dem Foveation-Patch angewendet, siehe `NOTICE.md`).

### Was es ist

- **`--canvas`** am Sender (nur mit `--runtime`): Ohne den Schalter ändert sich nichts. Mit ihm zeichnet `CanvasSource` (`BasaltCore/CanvasSource.swift`) ein Bild als Rechteck in einem dunklen Raum, einmal je Auge, in zwei eigene IOSurfaces der Größe `perEyeResolution`, in der Bildrate der Brille und für die jeweils neueste Kopfhaltung (Zeitstempel dieser Haltung). Ein Metal-Kernel schneidet je Pixel den Sehstrahl mit der Ebene der Leinwand. Danach geht das Bild denselben Weg wie das eines Spiels: Der Rumpf von `link.onFrame` ist die Funktion `submitEyes` (Kompositor, Kodierer, Versand), die beide Quellen rufen.
- **Wo die Leinwand steht:** 2,0 m vor dem Kopf, 2,4 m breit, Höhe nach dem Seitenverhältnis des Bildes, Mitte auf Augenhöhe, aufrecht und dem Kopf zugewandt; nur die Blickrichtung am Boden zählt, nicht die Neigung. Die Maße stehen an einer Stelle (`CanvasSource.Layout`). Sie stehen im Augenblick der ersten Kopfhaltung fest und werden bei jedem Wechsel zurück zur Leinwand neu genommen (nach einem Spiel sieht der Spieler sonst vielleicht in eine andere Richtung). Das Aussehen (Raumfarbe, Rand) ist vorläufig, schlicht und dunkel.
- **Umschalten** (`SourceSwitch`): Leinwand bis zum ersten Spielbild; zurück bei `onTeardown`; zurück auch nach einer Sekunde ohne Spielbild. Beim Wechsel `encoder.forceKeyframe()`, die Seite, die den Schirm verliert, wird zurückgesetzt (zur Laufzeit `resetInputs()`, zur Leinwand die Zeile `reset`). Knöpfe der Brille gehen an die Laufzeit, solange das Spiel sichtbar ist, sonst als Zeilen auf den Kanal (`InputRoute`).
- **Ersatz für Nightforges Fenster:** `basalt-streamer canvas-feed` legt eine globale IOSurface (BGRA, 1280x800) an und füllt sie mit 30 Hz: dunkle Fläche, Schriftzug, Bildzähler, farbige Ecken (rot oben links, grün oben rechts, blau unten links, weiß unten rechts: zeigen eine Spiegelung) und ein Balken, der das Bild zweimal in der Sekunde durchquert. Er nennt die Fläche einmal je Sekunde.

### Zeilenprotokoll

Eine Zeile UTF-8 je Nachricht, mit Zeilenvorschub (`CanvasChannel`).

| Richtung | Zeile | Bedeutung |
|---|---|---|
| Eltern → Sender (Standardeingabe) | `surface <id> <breite> <höhe>` | Das Bild der Leinwand ist die globale IOSurface `<id>` (BGRA). Wiederholen ist harmlos; die Größe nimmt der Sender aus der Fläche |
| | `surface none` | kein Bild |
| | `test-button <pfad> <on\|off\|zahl>` | ein erdachter Knopf, nur mit `--test-head-pose`, für Läufe ohne Brille |
| | `test-recenter` | ein erdachtes Neuausrichten der Quest (Meta-Taste gehalten), nur mit `--test-head-pose` |
| Sender → Eltern (Standardausgabe, zwischen den Protokollzeilen des Senders) | `NF-CANVAS session <canvas\|game>` | was die Brille jetzt zeigt |
| | `NF-CANVAS button <pfad> <on\|off\|zahl>` | ein Eintrag aus der Knopfmeldung der Brille, solange die Leinwand sichtbar ist; `<pfad>` ist ALVRs Pfadnummer in Hex (Bedeutung: `runtime/pe/input.cpp`), die Zahl ein Abzug (0 bis 1) oder Stick (−1 bis 1) |
| | `NF-CANVAS reset` | alle Knöpfe oben (die Leinwand hat die Eingaben verloren) |

Fläche, Knopf und Sitzung sind damit abgedeckt. Haltung der Hände (Zeigestrahl) fehlt noch; sie käme als weitere Zeile.

### Starten

- Neuausrichten ohne Brille: `engine/vr/vr-test.sh recenter` (siehe [Höhe und Ausrichtung](#höhe-und-ausrichtung)); `test-recenter` auf dem Zeilenkanal steht für das Neuausrichten der Quest.
- Ohne Brille, alles zusammen: `engine/vr/vr-test.sh canvas` (nur Streamer, Wine mit hello_xr und ffmpeg; kein Steam, kein Spiel). Zeiten der Phasen über `CANVAS_A`, `CANVAS_B`, `CANVAS_C` (30, 15, 10 s), Sender-Optionen über `STREAMER_ARGS` (Voreinstellung `--fps 72 --codec hevc --resolution 1680x1760 --mbps 60`).
- Mit Brille käme der Elternprozess so: `basalt-streamer --wireless --runtime <Steuerdatei> --canvas …`, dessen Standardeingabe die Zeilen aus der Tabelle bekommt (Nightforge, oder zum Probieren `canvas-feed` über eine Pipe).

### Was der Selbsttest prüft

Der Sender läuft mit erdachter Kopfhaltung und nimmt den kodierten Strom auf. Phase A: nur die Leinwand. Phase B: hello_xr schickt Bilder (ein Spielbild ohne Steam). Phase C: hello_xr ist beendet. Aus jeder Phase wird ein Bild des Stroms geholt (`engine/vr/canvas-check.py`; die Bilder liegen in `~/Library/Caches/nightforge-vr/logs/canvas-picture-*.png`) und je Auge geprüft, außerdem angesehen.

Lauf vom 8.12. (Akku, `--fps 72 --codec hevc --resolution 1680x1760 --mbps 60`, ohne Foveation, BGRA):

- Umschalten: `session canvas` beim Start, `session game` beim ersten Bild von hello_xr, `session canvas` nach dessen Ende (Grund: Sitzung beendet, Bild 2294 bis 3242 gehören dem Spiel).
- Phase A und C: Die Leinwand ist in beiden Augen zu sehen (Hintergrund der Leinwand 14 bis 20 % der Pixel, Eckmarken da, richtig herum, Schrift lesbar, Rand und Verzerrung stimmen mit der Drehung des Kopfes). Phase B: nur hello_xrs Bild (Würfel auf grünlichem Grund), 0 % Leinwandpixel, in beiden Augen.
- Knöpfe: in A und C kam die erdachte Zeile als `NF-CANVAS button` auf dem Kanal an, in B ging sie an die Laufzeit (Protokollzeile des Senders, nicht an der Gegenseite beobachtet); beim Wechsel zum Spiel kam `NF-CANVAS reset`.

### Strombudget der Leinwand

30 s nur Leinwand bei 72 Hz, 3360x1760 (zwei Augen zu 1680x1760), HEVC 60 Mbit/s, BGRA, Mittel über sechs Fünf-Sekunden-Fenster (der Sender druckt `canvas stats`):

| | Mittel | Höchstwert im Fenster |
|---|---|---|
| Zeichnen der Leinwand (GPU, beide Augen) | 0,51 ms | 0,58 ms |
| Kompositor je Bild (Aufruf bis fertig) | 1,4 ms | 1,9 ms |
| Kodierer (Übergabe bis kodiertes Bild) | 12,5 ms | 13,5 ms (einmal 54 ms beim Anlaufen) |
| CPU des Senders | 11 % eines Kerns | |
| Bilder je Sekunde | 72,0 | |

Der Kodierer ist damit der größte Posten: Das fast stehende Bild braucht 12,5 ms von der Übergabe bis zum kodierten Bild. Das ist die Laufzeit durch VideoToolbox, nicht Rechenzeit (die CPU des Senders bleibt bei einem Zehntel eines Kerns); ein Vergleich mit einem bewegten Bild bei gleichen Einstellungen wurde nicht gemacht. Die Leinwand braucht danach etwa 2 ms Grafikeinheit und 11 % eines Kerns je Bild bei 72 Hz. Der Kompositor liegt über der früheren Schätzung von 1 ms, weil das Zeichnen davor auf derselben GPU läuft und im Messwert mit steckt. Gemessen am Netzteil und mit Brille steht aus.

### Ungeprüft

- **Mit Brille:** ob die Leinwand ruhig im Raum steht (Verzögerung zwischen Kopfhaltung und Anzeige), ob die Größe und der Abstand passen, ob die Ränder bei `--foveation` stimmen (der Selbsttest lief ohne Foveation), die Leistung bei wirklicher Verbindung (`alvrVideo.hasSender`), das Umschalten mit echtem Spiel und echten Knöpfen.
- **Nur gebaut, nicht gelaufen:** der Weg mit Brille (`connectHeadset`: Kopfhaltung, Sichtfeld und Knöpfe an die Leinwand, `resetAll` beim Abbruch) und ein Spiel mit Steam; getestet ist die Kopfhaltung aus `--test-head-pose`.
- **App-Seite:** Nightforges Fenster in eine IOSurface ohne Freigabe „Bildschirmaufnahme“ (heute liefert nur `canvas-feed` ein Bild); `IOSurfaceIsGlobal` ist veraltet (Alternative Mach-Port); der Weg der Knopfzeilen nach `PadFocus`; Start des Senders als Kindprozess mit Überwachung des Elternprozesses (`ParentProcessWatch` ist im Sender nicht verdrahtet; beim Ende der Standardeingabe bleibt die letzte Leinwand stehen).
- **Aussehen:** Raum, Rand, Größe und Abstand der Leinwand legt Thomas fest. Die Leinwand wird nicht kantengeglättet und nicht mit Mipmaps gesampelt; eine 1280x800-Fläche wirkt in der Brille vermutlich unscharf (Auflösung der Fläche, Schärfe).

## Offen

- **Abbrüche über WLAN:** Ursache finden. In der Runde vom 12.12. gab es keinen, die Pings blieben sauber; erst eine Runde mit Abbruch zeigt, auf welcher Seite er liegt.
- **Ruckler:** Die GPU ist die Grenze ([Messläufe ohne Brille](#messläufe-ohne-brille-am-712-die-gpu-ist-die-grenze)). GPU-Arbeit je Bild senken, ohne Pixel zu streichen, dann erneut messen. Der Strom bleibt nach einem Abbruch etwa eine Minute bei 50 Bildern/s; Grund offen.
- **Messläufe ohne Brille** (`engine/vr/vr-load-rounds.sh`): in einem Level statt im Hauptmenü wiederholen (Akku und Netzteil geben dasselbe). Mit `PASS_LOG=1` zeigt der Lauf dann auch, welche Durchgänge dort die Zeit nehmen. Für das Menü ist das gemessen: Hauptdurchgang 7,4 ms, Nebel 3,5 ms.
- **Gelockerte Rechnung in den Pixel-Shadern** (`VR_RELAXED_MATH=1`, 1,9 ms je Bild im Menü): lief am 12.12. in der Brille, ohne Abbruch und mit 72 Bildern/s. Offen sind Thomas' Urteil zum Bild und ein Level, das schwerer ist als das Menü; erst dort zeigt sich, was der Schalter in der Brille bringt. Danach entscheiden, ob daraus eine Einstellung von DXMT wird, für VR oder für alle Spiele ohne das Kennzeichen. Ein solcher Patch ändert DXMT (LGPL) und braucht vor dem Ausliefern Thomas' Ja.
- **Lautstärke in Gunman Contracts:** steht nach der Messreihe vom 8.12. auf der Voreinstellung des Spiels (alle vier Regler 1,0); bei Bedarf im Spiel neu setzen.
- **Im Headset prüfen:** ausdrückliches Urteil zur Bildschärfe.
- **Neuausrichten in der Brille prüfen** (12.12. gebaut): Meta-Taste halten und beide Sticks 1 s halten. Danach im Protokoll des Senders die Zeilen `input: …` und `ALVR: the Quest changed its play space …`, im Spielprotokoll `Basalt OpenXR: … thumbstick click …` und `recentered LOCAL …`. Kommen die Stick-Klicks nicht an, liegt es vor dem Sender.
- **Im Headset prüfen, neu:** `VR_RELAXED_MATH=1` (siehe oben) und `STREAMER_ARGS="--foveation light --encoder-input nv12"` (dann `alvr`), ob die Ränder sauber entzerrt sind und die Farben stimmen. `VR_SINGLE_PASS=1` entfällt: Der Schalter ändert an der Bildrate nichts.
- Der Strom nennt keine Farbangaben (BT.709, Videobereich), mit BGRA wie mit NV12. So war es schon vorher; ob der Client dann richtig rät, zeigt der Vergleich in der Brille.
- Wenn das Bild weiter unscharf ist: Schärfen und Supersampling der Quest (`--quest-sharpening`, `--quest-supersampling`), höhere Auflösung (die Anzeige der Quest 3 hat 2064×2208 je Auge; dafür ist der Kodierer ohne Foveated Encoding zu langsam).
- OpenComposite mit Hold the door! im Headset testen.
- Ton im Headset, Haptik.
- Latenz senken: Voreinstellung „ultra“, Auflösung.
- VideoToolbox lehnt beim Start zwei Kodierer-Eigenschaften ab (`MaxFrameDelayCount`, `PrioritizeEncodingSpeedOverQuality`, Status −12900). Die Kodierzeit bleibt trotzdem bei 7,6 ms. Ob sich die beiden Eigenschaften auf diesem Mac überhaupt setzen lassen, ist nicht geprüft.
- Der Patch `basalt-unity-multipass` gehört in einem Produkt nur in VR-Sitzungen (siehe oben).
- Ausliefern ist nicht geklärt: TrailBridge-Teile (MIT) und unser DXMT-Bau (LGPL) brauchen Thomas' Ja. Der ALVR-Client kommt aus dem GitHub-Release und wird per `adb` installiert; ein Produkt bräuchte einen Weg ohne Entwicklermodus.
