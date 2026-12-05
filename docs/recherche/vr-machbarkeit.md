<!-- Machbarkeitsprobe PC-VR, 5.12.2026. Kein Produktbau, Nightforges Code unverändert. -->

# PC-VR über Nightforge: Machbarkeitsprobe

*Stand 5. Dezember 2026. Frage: Lassen sich Windows-VR-Spiele von Steam über Nightforge auf dem Mac spielen, mit Bild per WLAN auf Quest oder Vision Pro?*

## Kurzfassung

- **Ja, machbar, über Weg 2** (eigene kleine OpenXR-Laufzeit unter Wine, Bilder aus DXMT per IOSurface an einen Mac-Prozess, Streaming zum ALVR-Client). Texturübergabe und ALVR-Server sind hier nachgewiesen; die Laufzeit-DLL und den DXMT-Patch haben bisher andere gebaut, wir nicht.
- **Wir sind nicht die Ersten.** Seit Frühjahr 2026 sind mehrere freie Projekte entstanden, einige mit genau diesem Aufbau und MIT-Lizenz. „Auf dem Mac gibt es nichts Vergleichbares“ stimmt nicht mehr. Abheben könnte sich Nightforge nur durch „einschalten und spielen“, und auch damit werben schon andere.
- **Weg 1 (Linux-Kette) nicht verfolgen.** Monado baut zwar teilweise, kann auf macOS aber keine Bilder anlegen, WiVRn ist reines Linux, und MoltenVK ist laut [engines.md](engines.md) abgekündigt.
- **Nicht gemessen:** nichts lief auf einem Headset, kein Wine und kein Spiel wurde gestartet.

## Wie geprüft wurde

- Quellen geholt und, wo möglich, gebaut (MacBook Pro M5 Pro, 16 GPU-Kerne, macOS 27.2, nur Command Line Tools). Stände: Monado `cdfc873`, WiVRn `abe0722`, ALVR `4401c90` und `v20.14.1`, Proton `e78e123`, OpenComposite `cff07db`, DXMT `v0.80`.
- Für ALVR wurde `rust` per Homebrew installiert (blieb installiert; entfernen: `brew uninstall rust`).
- Fremde Mac-VR-Projekte nur als Quelltext angesehen, nichts davon ausgeführt. Ihre Leistungs- und Spielangaben sind **ihre eigenen, ungeprüft**.
- „Einschätzung“ markiert Schlussfolgerungen ohne eigenen Beleg.

## 1. Bauen Monado, WiVRn, ALVR auf macOS? Braucht ALVR SteamVR?

| Baustein | Ergebnis | Woran es hakt |
|---|---|---|
| **ALVR `server_core`** | **Baut ohne Änderung** (arm64-dylib), `v20.14.1` und Entwicklungsstand. Braucht nur das Submodul `openvr` (Header). | Nichts beim Bau. Nicht gestartet. |
| **Monado, ohne Dienst** (`XRT_FEATURE_SERVICE=OFF`, `XRT_MODULE_IPC=OFF`) | Baut vollständig, `libopenxr_monado.dylib`. | Zur Laufzeit unbrauchbar: Der Bild-Allokator gibt auf macOS immer `XRT_ERROR_ALLOCATION` zurück ([a_allocator.c](https://gitlab.freedesktop.org/monado/monado/-/blob/cdfc873/src/xrt/auxiliary/allocation/a_allocator.c)), kein Metal-Client, kein macOS-Ausgabeziel. |
| **Monado, mit Dienst** (Standard) | Bricht ab. | IPC nicht portiert: `#error "Need port"` (`ipc_server.h`), `sys/epoll.h` fehlt. |
| **WiVRn-Server** | Nicht gebaut, Quelltext geprüft: kein einziger macOS-Zweig. | Avahi, PipeWire, libdrm, systemd, `signalfd`/`pidfd`, Encoder nur NVENC/VAAPI/Vulkan/x264, dazu 13 eigene Monado-Patches. Das wäre eine Portierung, kein Bau. |

**ALVR kommt ohne SteamVR aus.** `server_core` ist eine eigene Bibliothek mit C-API (in `v20.14.1` 26 `alvr_*`-Funktionen: Verbindung, Tracking und Tasten abholen, Haptik, fertige H.264/HEVC-Pakete senden). SteamVR braucht nur der Treiber `server_openvr` darüber. [MetalVR](https://github.com/metalsharp/MetalVR) bindet genau diese Bibliothek auf dem Mac ein (`docs/ALVR.md`).

Zwei Haken:
- Die Clients in den Stores sprechen Version 20; Server und Client müssen dieselbe Hauptversion haben. Also `v20.14.1` festhalten, nicht den Entwicklungsstand (21).
- **Ton:** Außerhalb von Linux nimmt ALVR den Spielton über denselben Pfad wie unter Windows auf (`connection.rs`, `audio/src/lib.rs`). Er baut auf dem Mac; ob er dort den Systemton mitschneidet, ist nicht geprüft. TrailBridge hat eine eigene Aufnahme (ab macOS 14.2) oder nutzt BlackHole.

## 2. Taugen Protons `wineopenxr` und `vrclient` als Vorlage für winecx?

Lizenz: ja. Technik: nur als Lesestoff.

- **Lizenz:** `wineopenxr` steht unter [LICENSE.proton](https://github.com/ValveSoftware/Proton/blob/e78e123/LICENSE.proton) (BSD-3), `vrclient_x64` unter eigener BSD-artiger Valve-Lizenz. `lsteamclient` steht unter der **Steamworks-SDK-Lizenz** und gehört nicht in Nightforge; es wird auch nicht gebraucht, weil im Prefix das Windows-Steam läuft.
- **`vrclient`** reicht OpenVR an ein **natives SteamVR** weiter. Das gibt es auf dem Mac nicht, also nutzlos.
- **`wineopenxr`** hängt an drei Dingen:
  1. DXVK-Interop (`openxr_loader.c`): Vulkan-Handles aus dem D3D11-Gerät holen und VkImages als D3D11-Texturen verpacken. Eine Schnittstelle mit derselben GUID hat schon das ursprüngliche DXVK 1.10.3 (den Mac-Fork nicht geprüft). Mit **DXMT** geht das nicht, DXMT ist kein Vulkan.
  2. Wine-Interna `wine/vulkan_driver.h` (`openxr.c`), also an die Wine-Version gebunden.
  3. Eine **native** OpenXR-Laufzeit auf der Unix-Seite mit Vulkan. Die fehlt auf dem Mac (Frage 1).
- Dazu: `winevulkan` in winecx 4.7.3 kennt `VK_EXT_metal_objects` nicht (Zeichenkettensuche in `winevulkan.dll`/`.so`). Die DXVK-Kette bräuchte also auch dort Patches, um an Metal-Objekte zu kommen.

## 3. Lädt OpenComposite unter Wine? Was braucht es von der Laufzeit?

**Es lädt, laut Dritten:** TrailBridge lädt die offizielle `openvr_api.dll` (Zweig `openxr`, von znix.xyz) in den Wine-Prefix und führt viele Spiele als „über OpenComposite“ (darunter Half-Life: Alyx); [MacVapoR](https://github.com/fayep/MacVapoR) ebenso. Selbst nicht ausprobiert.

Die OpenXR-Laufzeit muss liefern (aus dem [Quelltext](https://gitlab.com/znixian/OpenOVR/-/tree/openxr)):
- `XR_KHR_D3D11_enable` (D3D12/Vulkan/GL nur für Spiele, die das nutzen), `XR_KHR_visibility_mask`; Kompilieren zur Laufzeit über `d3dcompiler`.
- Sitzung, Frame-Schleife, Swapchains, Spaces, Views.
- **Das ganze Action-System:** `xrCreateActionSet/Action`, `xrSuggestInteractionProfileBindings`, `xrAttachSessionActionSets`, `xrSyncActions`, `xrGetActionState*`, `xrGetCurrentInteractionProfile`, `xrEnumerateBoundSourcesForAction`, Action-Spaces, Haptik.
- Interaktionsprofile: Oculus Touch, Valve Index, HTC Vive, Microsoft/HP WMR, Khronos Simple. Die Spiele bringen eigene Bindings mit, OpenComposite übersetzt sie (`BaseInput.cpp`); die Laufzeit muss sie auf die Controller des Headsets abbilden.

Größenordnung: Die ganze Laufzeit-DLL von TrailBridge hat rund 9.300 Zeilen C++, davon `input.cpp` 2.150.

## 4. Geht die Texturübergabe an einen Mac-Prozess?

**Ja, per IOSurface. Eigener Versuch:** Ein x86_64-Prozess unter Rosetta legt eine 2064×2208-IOSurface mit globaler ID an und zeichnet mit Metal hinein; ein nativer arm64-Prozess findet sie per `IOSurfaceLookup` und liest die richtige Farbe. Das ist der Weg Wine → Mac-Helfer.

- **DXMT:** DXMT 0.80 teilt Texturen schon über Mach-Ports. TrailBridges Patch [`0001-basalt-iosurface-export`](https://github.com/abgitdev/TrailBridge-VR/tree/main/runtime/dxmt-fork/patches) hinterlegt geteilte Texturen mit einer IOSurface und gibt deren ID über `GetPrivateData` heraus.
- **Versuch mit unserem Stand:** Die ganze Patchserie (15 Stück) passt auf DXMT `v0.80`; darauf passen 5 unserer 6 DXMT-Patches. Nur `dxmt-0.80-wine11-metal-view` kollidiert (beide ändern `winemetal_unix.c` an der Metal-View). Gebaut habe ich das nicht.
- **Haken:** Die globale ID (`kIOSurfaceIsGlobal`) ist von Apple seit Jahren abgekündigt, funktioniert aber auf 27.2. Ersatz wären Mach-Ports.
- **DXVK/MoltenVK:** MoltenVK könnte IOSurfaces über `VK_EXT_metal_objects` herausgeben, `winevulkan` reicht das nicht durch (Frage 2). Nicht probiert.
- **D3DMetal:** geschlossen, kein bekannter Weg. **D3D12-VR bleibt offen**; der Weg gilt für D3D11.

## 5. Leistung auf einem M5 Pro

VR braucht 72–90 Hz, also 11–14 ms je Bild, für rund 2×2K.

**Selbst gemessen: HEVC-Kodierung mit VideoToolbox** (künstliche Testbilder, 100 Mbit/s, ohne Spiel nebenher):

| Bildgröße (beide Augen) | Niedrig-Latenz-Modus | ohne |
|---|---|---|
| 2688×1408 (1344×1408 je Auge) | 8,2 ms je Bild, 127 Bilder/s | – |
| 3712×1920 | 15 ms je Bild | – |
| 4128×2208 (Quest 3 voll) | 19 ms je Bild, 58 Bilder/s | 112 Bilder/s |

Zwei parallele Sitzungen (eine je Auge) bringen nichts. H.264 im Niedrig-Latenz-Modus lieferte über 2688 Breite in diesem Versuch keine Daten. Folge: mit **1344×1408 bis etwa 1700×1800 je Auge** planen, volle Quest-3-Auflösung nicht.

**Fremde Angaben:**
- [BasaltVR](https://github.com/frenchbaguetteman/BasaltVR/blob/main/docs/ARCHITECTURE.md): Übertragungsstrecke stabil 72 Hz bei 1344×1408 je Auge, M3 Max → Quest 3 per **USB-Kabel**, 47–58 ms bis zum Bild. Gemessen mit Desktopbild bzw. Testprogramm, **nicht mit einem Spiel**.
- [VeRantyx](https://github.com/Ag3497120/verantyx) (ohne Wine, eigene Windows-Laufzeit): Half-Life: Alyx 60 fps bei 1440×1620 je Auge auf M1 Max; bei 2560×2880 Renderauflösung 30–37 fps; unter Wine mit DXVK/MoltenVK etwa 30 fps.

**Einschätzung für den M5 Pro** (für Beat Saber fand ich nirgends gemessene fps):
- **Beat Saber und ähnlich leichte Unity-Spiele:** 72 Hz realistisch, 90 Hz wahrscheinlich bei moderater Auflösung.
- **Half-Life: Alyx:** spielbar nur mit klar reduzierter Auflösung, eher 60–72 fps als 90. Rosetta (Hauptthread), DXMT und Kodierung laufen gleichzeitig.
- WLAN statt Kabel kommt obendrauf. Mac per Kabel am Router, Headset auf 5/6 GHz.
- Der Weg hängt wie alles an Rosetta (ab macOS 28 offen, siehe [engines.md](engines.md)).

## 6. Lizenzen

Nightforge selbst steht unter **GPL-3.0**. Damit lässt sich alles Folgende kombinieren; die Pflichten kommen beim Ausliefern. **Ausliefern gibt nur der Nutzer frei.**

| Baustein | Lizenz | Beim Ausliefern |
|---|---|---|
| ALVR | MIT | Lizenztext beilegen |
| OpenComposite | GPL-3.0 | Quelltext zum ausgelieferten Stand bereitstellen. Alternative: wie TrailBridge erst beim Einrichten von der offiziellen Adresse laden (dann ohne feste Prüfsumme, das passt schlecht zu unseren signierten Listen) |
| DXMT | MIT; unser Build mit Shader-Patch LGPL-2.1-or-later | wie heute: Quelltext-Asset am Graphics-Release |
| BasaltVR / TrailBridge / MetalVR / MacVapoR | MIT | Urheberhinweise übernehmen |
| OpenXR-SDK | Apache-2.0 | Hinweise beilegen |
| OpenVR-Header | BSD-3 | Hinweise beilegen |
| Monado / WiVRn | BSL-1.0 u. a. / GPL-3.0 | nur bei Weg 1 |
| Proton `wineopenxr`, `vrclient` / `lsteamclient` | BSD-artig / Steamworks-SDK | `lsteamclient` **nicht** verwenden |
| VRmin | GPL-3.0 | nur falls Code übernommen wird |

## 7. Wer bringt PC-VR schon auf den Mac?

Alle jung, meist Ein-Personen-Projekte. Angaben aus ihren READMEs (Stand 5.12.).

| Projekt | Was | Bemerkung |
|---|---|---|
| [TrailBridge VR](https://github.com/abgitdev/TrailBridge-VR) (MIT) | OpenComposite → eigene Laufzeit → DXMT-Fork → ALVR-Protokoll, Quest; Mac-App mit DMG | nennt 22 geprüfte Spiele, darunter Beat Saber und Alyx, auf Mac mini M4 32 GB; Quest im Entwicklermodus; nicht notarisiert |
| [BasaltVR](https://github.com/frenchbaguetteman/BasaltVR) (MIT) | Grundlage von TrailBridge | „experimentelle Entwickler-Vorschau“ |
| [MetalVR](https://github.com/metalsharp/MetalVR) (MIT) | OpenXR-Laufzeit, ALVR `server_core`, auch kabelgebundene Headsets | Grafik über „Mullion“, nicht DXMT |
| [VRmin](https://github.com/thevermin/VRmin) (GPL-3.0) | eigene Quest-App, SteamVR-Spiele, Mac-Desktop in VR | laut eigener Angabe „vibe-coded“ |
| [MacVR OS](https://github.com/shlingusjambo-glitch/MacVR) (MIT) | eigene Quest-App, „richtet sich beim ersten Start selbst ein“ | nicht notarisiert |
| [MacVapoR](https://github.com/fayep/MacVapoR) (MIT) | **Vision Pro** über ALVR, auf [NotProton](https://github.com/NotProtonNot/NotProton) | nur auf M4 Max geprüft |
| [VeRantyx](https://github.com/Ag3497120/verantyx) (MIT) | eigene Windows-Laufzeit ohne Wine, Vision Pro und ALVR | **am 18.11.2026 eingestellt:** Prüfen je Spiel am Headset zu aufwendig für zu wenige Nutzer |
| [OpenXR OSX](https://skarredghost.com/2026/05/07/openxr-osx-vr-mac/) | native OpenXR-Laufzeit für den Mac mit Headset-Client | Windows-Spiele nur mit Handarbeit |

Außerdem kann macOS 26 selbst eine immersive Szene [vom Mac auf die Vision Pro rendern](https://www.uploadvr.com/macos-spatial-rendering-announced-wwdc25/) (`RemoteImmersiveSpace`). Das wäre für Vision Pro eine Alternative zu ALVR; nicht geprüft.

Das Aus von VeRantyx ist die wichtigste Warnung: Der Aufwand liegt weniger im Code als im Testen je Spiel mit Headset.

## Empfehlung

**Weg 2, und nicht von null.** Die Laufzeit-DLL und die DXMT-Patches aus BasaltVR/TrailBridge (MIT) als Grundlage, unser DXMT und winecx darunter, OpenComposite für OpenVR-Spiele. Beim Senden zuerst deren Streamer nehmen; ALVRs `server_core` (baut, siehe Frage 1) ist die Alternative, die weniger eigenes Protokoll zu pflegen verlangt.

**Stufen** (Worker-Tage sind Schätzungen):

| Stufe | Inhalt | Tage |
|---|---|---|
| 0 | **Erst messen, nichts bauen:** Der Nutzer probiert TrailBridge selbst mit seinem Headset und Beat Saber. Liefert echte fps und Latenz auf seinem Mac und zeigt, ob ihm das Ergebnis reicht. Seine Entscheidung: junges Fremdprogramm, nicht notarisiert. | 0,5 |
| 1 | **Prototyp bis zum Bild:** DXMT mit IOSurface-Patch im Graphics-Bau, Laufzeit-DLL mit mingw, Sender, eigener Test-Prefix, ein Unity-Spiel mit OpenXR bis ins Headset | 4–6 |
| 2 | **Spielbar:** Controller, Haptik, Ton, 72 Hz stabil, ein OpenComposite-Spiel | 6–10 |
| 3 | **Produkt:** Einrichtung ohne Terminal, Kopplung, Bedienung mit Pad, VR-Spiele nicht mehr als „Nur VR“ sperren, Tests, Signatur | 10–20 |

Stufe 0 ist das Tor: Erst danach lohnt die Entscheidung für Stufe 1.

## Was vom Nutzer gebraucht wird

1. **Headset:** Welches ist vorhanden? Am besten belegt ist die **Quest 3** (Quest 3S ähnlich, ungeprüft). Vision Pro geht grundsätzlich (MacVapoR, ALVR-App), ist aber deutlich weniger erprobt.
2. **Netz:** 5/6-GHz-WLAN, Mac per Kabel am Router; für den ersten Versuch ein USB-C-Kabel zur Quest. Für TrailBridge die Quest im Entwicklermodus.
3. **Spiel:** Beat Saber (das meistgeprüfte), falls vorhanden.
4. **Entscheidungen:**
   - Lohnt VR noch, wenn andere es schon können? Das Versprechen wäre dann „am einfachsten“, nicht „als Einzige“.
   - Fremden MIT-Code übernehmen oder selbst schreiben (Einschätzung: selbst schreiben dauert bis zum selben Stand ein Mehrfaches).
   - OpenComposite (GPL-3.0) mitliefern oder nachladen.
5. **Zeit am Headset:** Jede Stufe braucht Tests, die kein Worker allein machen kann.

## Offen

- Leistung mit Spiel auf dem M5 Pro und über WLAN (Stufe 0).
- OpenComposite, Laufzeit-DLL und DXMT-Patch mit **winecx** (die Fremdprojekte nutzen andere Wine-Stände, TrailBridge Wine 11.10).
- Verhalten unseres Windows-Steam beim Start von VR-Titeln (will es SteamVR nachinstallieren?).
- D3D12-VR-Spiele; Vision-Pro-Weg; Ton ohne Zusatztreiber.
- Ob Sender und Mac-App der Fremdprojekte mit den Command Line Tools bauen (nicht versucht).
