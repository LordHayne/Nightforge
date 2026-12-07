# Engines und Grafikwege – Stand 7.12.2026

Anschluss an [engines.md](engines.md) (1.11.2026). Alle Angaben am 7.12.2026 an der Quelle
nachgesehen, wenn nichts anderes dabeisteht. „Eigenangabe“ heißt: ein Projekt sagt das über sich
selbst, nachgemessen ist es nicht. „Ungeprüft“ heißt: nicht belegbar. Auf unserem Mac wurde für
diesen Bericht nichts gestartet oder gemessen. VR ist ausgenommen.

## Kurzfassung

Die Engines sind im Wesentlichen aktuell. DXMT 0.80, MoltenVK 1.4.2 und die CrossOver-Quellen
26.3.0 sind die neuesten Veröffentlichungen. Zurück liegen winecx (4.7.3, neu 4.9.0), DXVK
(3.1.1, neu 3.2, Bot-PR #41 offen) und der KosmicKrisp-Stand vom 30.10. Der Fortschritt der Szene
seit November liegt vor allem bei ARM64, bei DirectX 12 auf Metal (Mullion) und bei kleinen
Wine-Korrekturen gegen Ruckler und Tonfehler.

Die drei wichtigsten Empfehlungen:

1. **Shader-Vorbereitung im Spiel testen und ausliefern.** Läuft bereits; es ist die größte
   gemessene Lücke beim flüssigen Bild (Overwatch, erste Runde: 27 Frames über 50 ms je Minute,
   warm 2,3; [ENTWURF-SHADER.md](../ENTWURF-SHADER.md)).
2. **Zwei fremde Wine-Korrekturen in unser Reparaturpaket `enginefix` holen**, ohne die Engine zu
   wechseln: Spielton folgt dem neuen Ausgabegerät (Kopfhörer, AirPods), und Prozesse drehen nicht
   mehr mit voller CPU, wenn der wineserver weg ist.
3. **D3DMetal 4 gegen 3.0 messen.** Der Zweig `claude/d3dmetal4-messen-04` samt Messliste liegt
   bereit, gemessen ist noch nichts.

Mit Termin: Die ARM64-Messung (Schritt M0 in [ENTWURF-ARM64.md](../ENTWURF-ARM64.md), für Dezember
geplant) kann jetzt beginnen.

## Teil 1: Unsere Bausteine

| Baustein | Bei uns | Neuester Stand | Was zählt | Empfehlung |
|---|---|---|---|---|
| winecx (Engine ab 0.3) | 4.7.3 (17.9., CrossOver 26.3 auf Wine 11.17) | 4.9.0 (1.12., Wine 11.23) [1] | Ton folgt Gerätewechsel, Surround auf Stereo, Leerlaufschleife behoben, schwarze Unity-Videos. Unser msync-Fehler steckt dort noch drin | einzelne Korrekturen holen, Paket beobachten |
| CrossOver-Quellen | 26.3.0 | 26.3.0 (21.7.) [2] | seit Juli nichts. CrossOver 27 laut Presse Anfang 2027, nur Apple Silicon, ohne 32-Bit-Flaschen (ungeprüft) | lassen |
| Wine (Gcenx) | 11.18, nur noch für App 0.1/0.2 | 11.23 (4.12.) [3] | upstream: ARM64 auf macOS, Fokus und Tastaturwiederholung im Mac-Treiber | lassen |
| DXMT | 0.80 mit eigenen Patches | 0.80 (23.4.); `main` rund 440 Commits weiter [4] | D3D12 entsteht (ab Werk aus, Entwickler riet im Juli vom Testen ab). D3D11-Korrekturen nur auf `main`: Speicherlecks, ein Deadlock beim Fensterwechsel, HUD auf macOS 27 | lassen, bei 0.81 aktualisieren |
| DXVK (D3D9 auf KosmicKrisp) | 3.1.1 | 3.2 (26.11.) [5] | weniger Ruckler beim Hochladen (D3D11, manche Fälle), Umgang mit vollem Grafikspeicher, Spielkorrekturen | mit PR #41 nach dem Kurztest |
| DXVK-macOS (D3D10/11 über MoltenVK) | 1.10.3 (2023) | unverändert | – | lassen |
| MoltenVK | 1.4.2 | 1.4.2 (24.7.), seit 13.10. nur noch von der Community gepflegt [6] | Khronos empfiehlt auf Apple Silicon KosmicKrisp | lassen |
| KosmicKrisp (Mesa) | Stand 44989e5a (30.10.) + 2 Patches, noch nicht in der Bausteinliste | Mesa 26.3.1 (18.11.), seit unserem Stand 35 Änderungen am Treiber [7] | Absturz des ganzen Macs bei Speichermangel behoben, Barrieren neu, M1/M2-Umweg. Unser Patch 0002 ist upstream | Pin anheben, Plattencache (0003) mitnehmen |
| vkd3d-proton | nicht dabei | 3.2 (4.12.) [8] | neuer Umbau des Shader-Ablaufs, mehr neue Spiele; bei uns erst für ARM64 relevant | beobachten |
| D3DMetal / GPTK | 3.0 mitgeliefert, 4.0b3 kann der Spieler von Apple holen | 4.0 Beta 3 (13.10., Drittquelle); keine Endfassung gefunden (ungeprüft, Download braucht Anmeldung) [9] | Nutzen von 4.0 für unsere Spiele unbekannt | jetzt messen |
| msync | aus winecx + unser alert-fd-Fix | ursprüngliches Projekt seit 8/2024 still; Pflege in winecx [10] | dappermint-Patch 0007 gegen die Leerlaufschleife fehlt uns | Patch holen |
| MetalFX / DLSS | DLSS-Brücke auf D3DMetal, MetalFX Spatial auf DXMT | Mullion bildet DLSS auf MetalFX ab (Eigenangabe); Mesa-Entwurf für MetalFX unter Vulkan [11] | manche Spiele bieten DLSS nicht an; Wege mit vorgetäuschter Grafikkarte bleiben ausgeschlossen | beobachten |
| SDL und Controller | SDL2 2.32 (aus Gcenx) + eigene winebus-Patches | SDL2 2.32.10 (9/2025), SDL3 3.4.22 (1.12.) [12] | nichts, was Spieler merken. winecx 4.9.0 bringt unsere Xbox-Kennungen nicht mit | lassen |
| Maus | wie winecx | Wine hat rohe Mauseingabe über GameController am 30.11. übernommen (nach 11.23) [13] | direktere Maus in Shootern | kommt mit der nächsten Engine |
| Video (GStreamer) | aus dem winecx-Paket (Version ungeprüft) | 1.28.9 (6.11.) [14] | schwarze Unity-Videos auf DXMT in 4.9.0 behoben (Eigenangabe); MetalSharp und Sevoflurane dekodieren in Hardware | beobachten, Unity-Fall im Auge behalten |

Das Mindestsystem von winecx 4.9.0 ist macOS 26.0, dasselbe, das unsere README nennt.

### Zu winecx 4.9.0 und den Korrekturen [1]

- Von den dortigen Patches zählen für Spieler: 0005 (Ton folgt dem Standardgerät), 0006
  (Raumklang auf Stereo, Sprache bleibt hörbar), 0007 (Ende statt Schleife, wenn der wineserver
  weg ist), 0008 (schwarze Videos in Unity auf DXMT). Für Einzelfälle: 0001 (Diablo II), 0002, 0003.
- In unserem Quellstand e0aa380 nachgesehen: kein Lauscher auf Gerätewechsel im Tontreiber.
  Ob Spieler das bei uns merken, zeigt ein Versuch: während eines Spiels AirPods verbinden.
- 0005 und 0007 passen auf unseren Quellstand, 0005 auch nach unserem SpatialMixer-Patch
  (Trockenlauf mit `git apply --check`, nicht gebaut). Sie ändern genau die zwei Module, die
  `enginefix` schon baut. 0006 und 0008 ändern Windows-DLLs (`mmdevapi`, `mfreadwrite`); dafür
  müsste das Paket mehr bauen.
- Unser Patch gegen den msync-alert-fd-Fehler und die Xbox-Kennungen bleiben nötig.
- Ein Engine-Wechsel jetzt widerspricht der Roadmap („kein eigener Wine-Sprung“). Zwischenstände
  hatten eine Regression (Witcher 3), und bei frankea/Whisky brach ein Bau mit `-O2` statt `-O3`
  Spiele [15]. Nach einigen Wochen ohne Meldungen neu entscheiden.
- Die Engine-Repos winecx-gptk (dappermint und frankea) haben keine Lizenzdatei. Die Wine-Patches ändern
  LGPL-Code; Herkunft beim Übernehmen vermerken. Die eigenständigen Zusatz-DLLs („gptk-video“)
  nicht ohne Rückfrage übernehmen.

### Rosetta und ARM64

- Apple: In den Hinweisen zu macOS 27.3 Beta 3 (30.11.) stehen zu Rosetta nur Ankündigungen für
  Audio-Plugins und Druckertreiber; Hinweise zu macOS 28 gibt es noch nicht [16].
- **Wine 11.23 (27.11.) läuft upstream auf ARM64-macOS** (MR 12716, 26.11. übernommen) [17]. Im
  ARM64-Entwurf war das noch offen. Die nötige Apple-Berechtigung bleibt laut unserem Entwurf an
  ein bezahltes Entwicklerkonto gebunden.
- **mach9 0.6.0 (5.12.)**: Wine 12.0-rc1, FEX, DXMT, vkd3d-proton, mtld3d, startet das
  Windows-Steam (Eigenangabe), einbettbar, eigene Teile zlib. Ab 0.5.0 braucht es macOS 27 [18].
- **Hadron 0.4.1 (27.11.)**: Wine + FEX + Metal ohne Rosetta, hängt sich ins Mac-Steam und
  verändert dafür Steam.app; macOS 27, früh, gemischte Lizenzen [19].
- **MetalSharp-Wine 14.0 (7.12.)** zeigt die Reife: erst jetzt kommt dort das Battle.net-Setup im
  FEX-Bau über 25 % hinaus (Eigenangabe) [20].
- FEX-2612 (4.12.): AVX auch für 32-Bit, nutzt Wines neue ARM64EC-Unterstützung; kein offizieller
  macOS-Bau. Box64 0.4.4 und Hangover 11.16 sind Linux. Valves Proton 11.0-3 für ARM (24.11.) nutzt
  FEX [21].
- D3DMetal gibt es weiterhin nur für x86_64. DirectX 12 braucht auf ARM64 also Mullion oder
  vkd3d-proton auf KosmicKrisp; dort fehlt noch Transform Feedback (Mesa-MR 44928 offen) [7].

Empfehlung: M0 jetzt durchführen, mit mach9 0.6.0 als fertiger Engine auf dem M5 Pro. Sessions
führen heruntergeladene Programme nicht aus, den Start macht Thomas mit einem vorbereiteten Skript.
Ob mach9 auf unserem Mac so läuft, ist ungeprüft.

## Teil 2: Andere Projekte

### Was sie besser lösen

| Projekt (Stand, Lizenz) | Technik | Übernehmen? |
|---|---|---|
| Recall 1.6.7 (22.11., Apache-2.0; Wine-Patches LGPL) [22] | Ruckler: wineserver sichert die Registry in einer Kopie des Prozesses; Bibliotheken laden ohne die Speichersperre; rohe Mausbewegung. Auf Overwatch ausgerichtet | ja, Patches; erst bei uns messen |
| mac-gaming-fixes (MIT, 6 Sterne) [23] | Ruckler: rund 240 ms alle 30 s bei 12 MB `system.reg`; WLAN-Schwankungen durch Kennzeichnen der UDP-Pakete. Ein Mac, ein Spiel | als Messanleitung |
| Highball 0.10.29 (24.11., GPL-3.0) [24] | 32-Bit-Teile von Wine mit SSE2 statt x87 gebaut; x87sidecar (Eigenangabe: ein Spiel von 4 auf 58–78 FPS); Mikrofon und Gerätewechsel; Media Foundation je Spiel abschaltbar; ARM64-Weg für Forza Horizon 6 | ja (GPL-3.0); SSE2-Bau lohnt für Klassiker |
| Mullion 0.5 (6.12., LGPL-2.1) [11] | DirectX 10–12 auf Metal als DXMT-Abkömmling, auch ARM64; Pipelines im Hintergrund mit Plattenarchiv; DLSS auf MetalFX. Vorabfassung | noch nicht, beobachten |
| mtld3d 0.18.0 (7.12., zlib) [25] | Direct3D 8/9 direkt auf Metal, Shader im Hintergrund, auch unter ARM64-Wine | Kandidat für 32-Bit-Klassiker; Vergleich lohnt |
| D7VK 2.5 (5.12.) [25] | sehr alte DirectX-Spiele, weniger Abhängigkeit vom alten DDraw | beobachten |
| Sevoflurane 1.17.0 (1.12., MIT) [26] | eigene Steam-Oberfläche vor verstecktem Windows-Steam; Fehlerfenster nennt Ursache und Abhilfe; alte Spiele größenveränderbar mit MetalFX; eigene Engine mit roher Maus und Hardware-Video | Ideen und Code möglich (MIT) |
| Soju 1.14.64 (6.12., GPL-3.0) [27] | alle offiziellen Launcher in einer Bibliothek, DLSS, Streaming per Moonlight auf TV und iPad (Eigenangaben) | Streaming als spätere Idee |
| NotProton 1.3.0 (7.12., GPL-3.0) [28] | Windows-Spiele direkt aus dem Mac-Steam; braucht CrossOver, verändert Steam | nein |
| Bridgeplay 0.7.74 (2.12., GPL-3.0) [29] | freier Ableger mit CodeWeavers-Wine und GPTK; 8BitDo Ultimate 2 über Bluetooth korrigiert | Controller-Korrektur prüfen, falls gemeldet |
| MacGameFix 2.0.1 (7.12., GPL-3.0) [30] | Korrekturen je Spiel zum Installieren, Prüfen und Entfernen (für CrossOver/NotProton) | als Quelle für Profile |
| MetalSharp-Wine 14.0 (eigene Teile AGPL) [20] | Hardware-Video (etwa ein Viertel der CPU-Zeit), schwarzer Rahmen für feste Seitenverhältnisse (Eigenangaben) | nur LGPL-Wine-Patches, AGPL-Teile meiden |
| CrossOver 26.3 (kommerziell) [2] | D3DMetal fertig eingerichtet, Hersteller-Support | – |

Ohne Neues für uns: Heroic (3.0 Beta, 5.12.: neue Oberfläche, Steam auf dem Mac) [31], Mythic
(letzte Version 12/2025, seit 1.11. keine Commits) [32], Sikarugir (keine neue App-Version, eigener
DXVK-Stand 3.2) [33], frankea/Whisky (3.10.5, Engine 4.8.11 mit denselben Korrekturen wie [1]) [15],
D4Mac (klein, Lizenz unklar) [34], Silo, corkscrew, varmint (kleine Launcher) [35]. Porting Kit:
Website nicht lesbar, Stand ungeprüft.

### Zwei Funde zum flüssigen Bild

**Registry-Sicherung alle 30 s.** Der wineserver schreibt geänderte Registry-Zweige alle 30 s und
steht dabei; das gilt auch noch in winecx 4.9.0. Recall nennt rund 0,1 s Pause (Eigenangabe),
mac-gaming-fixes rund 240 ms [22][23]. Unsere Messung im Overwatch-Übungsraum zeigte keinen
20–30-s-Takt; in einem Match und bei großer `system.reg` ist nicht gemessen. Deshalb: erst in einem
echten Match mit Frame-Log messen, dann über den Patch entscheiden. `enginefix` müsste dafür auch
den wineserver bauen.

**WLAN.** Derselbe Autor sieht Datenpakete bis zu 25 ms im WLAN-Chip warten. Weder unsere
Quellen noch winecx kennzeichnen die Pakete. Wirkung ungeprüft; nur mit Messung im Online-Spiel.

### DirectX 12: Stand von Mullion

Eigene Messung des Projekts (Oktober, derselbe Mac): Black Myth Wukong 28 FPS gegen 34 mit
D3DMetal 4.0b3, God of War Ragnarök 26–28 gegen 29–40 [11]. D3DMetal bleibt damit vorn. Interessant
ist Mullion, weil es ARM64 kann und D3DMetal nicht.

### Anti-Cheat, nur als Lagebild

Spiele mit Anti-Cheat im Kernel laufen unter Wine nicht; das schreiben auch Soju und Sevoflurane
über sich. NotProton unterstützt VAC nicht. CodeWeavers hat am 31.8. einen Artikel dazu
veröffentlicht (Seite nicht lesbar, Inhalt ungeprüft). Unsere Profilliste vom 5.12. sperrt 332
Spiele und 221 weitere nur für den Online-Teil. Nichts davon ändert unsere Haltung.

## Teil 3: Was Spielern am meisten bringt

| Rang | Schritt | Gewinn | Aufwand | Risiko | Neuer Grafik-Bau? | Live-Test? |
|---|---|---|---|---|---|---|
| 1 | Shader-Vorbereitung testen und ausliefern; danach PR #41 (DXVK 3.2) | weniger Ruckler beim ersten Spielen | klein bis mittel, gebaut ist es | mittel (DXMT-Eingriff) | ja, liegt in Zweigen | ja |
| 2 | `enginefix`: Ton folgt Gerätewechsel (0005), Leerlaufschleife (0007) | Ton nach Kopfhörerwechsel, kein heißlaufender Mac | klein (ein Tag) | niedrig bis mittel (ntdll, Ton) | nein, nur `enginefix` | ja: zwei Spiele, AirPods mitten im Spiel |
| 3 | D3DMetal 4 gegen 3.0 messen, je Spiel entscheiden | Bild und Bildruhe in DX12-Spielen | eine Messrunde | niedrig, 3.0 bleibt | nein | ja |
| 4 | 30-s-Ruckler im Match messen, bei Befund Registry-Patch | gleichmäßiges Bild in Online-Spielen | Messung klein, Patch mittel | mittel (Registry) | nein, `enginefix` erweitern | ja |
| 5 | ARM64 M0: mach9 0.6.0 mit zwei oder drei Spielen messen | Vorsorge für macOS 28 | ein bis zwei Tage | für Spieler keines | nein | ja, durch Thomas |
| 6 | 32-Bit-Klassiker: KosmicKrisp-Stand anheben, mtld3d und SSE2-Bau (Highball) vergleichen | alte beliebte Spiele flüssiger | mittel | niedrig, eigener Weg je Spiel | ja (KosmicKrisp) | ja |
| 7 | winecx-Nachfolger ab Anfang 2027 prüfen (4.9.x oder CrossOver 27) | rohe Maus, neue Spielkorrekturen | groß | hoch | ja | ja, breit |

Beobachten ohne Arbeit: Mullion, DXMT 0.81, vkd3d-proton auf KosmicKrisp, CrossOver 27.

## Nebenbefunde

- `gamepad.yml` lädt SDL2 aus dem Gcenx-Paket ohne Prüfsumme.
- winecx 4.9.0 und die Fassungen davor liefern Zusatz-DLLs, die Nightforge nicht installiert. Eine
  davon nennt D3DMetal-Spielen eine Treiberversion (Fall: Helldivers 2 meldet veraltete Treiber,
  Eigenangabe). Helldivers 2 hat in unserer Liste kein Profil; vor einem Profil den Anti-Cheat des
  Spiels klären, bevor irgendeine DLL dazukommt.

## Quellen

1. https://github.com/dappermint/winecx-gptk/releases (runtime-v4.9.0, 1.12.; Patchordner; Issue 24)
2. https://www.codeweavers.com/crossover/changelog · https://www.codeweavers.com/crossover/source · zu CrossOver 27
    nur Suchtreffer, etwa windowsforum.com/news/crossover-27-ends-intel-mac-support-and-32-bit-bottles-…
3. https://github.com/Gcenx/macOS_Wine_builds/releases · https://github.com/wine-mirror/wine/tags
4. https://github.com/3Shain/dxmt (Releases, Commits, Issues 161, 257, 266)
5. https://github.com/doitsujin/dxvk/releases/tag/v3.2
6. https://github.com/KhronosGroup/MoltenVK (README, Releases)
7. https://gitlab.freedesktop.org/mesa/mesa (Tags; MR 45795, 44928, 46529; `src/kosmickrisp`)
8. https://github.com/HansKristian-Work/vkd3d-proton/releases
9. https://developer.apple.com/games/game-porting-toolkit/ · https://github.com/apple/game-porting-toolkit
10. https://github.com/marzent/wine-msync
11. https://github.com/dttdrv/mullion (README, Wiki) · Mesa MR 46529
12. https://github.com/libsdl-org/SDL/releases · https://github.com/libsdl-org/sdl2-compat/releases
13. https://gitlab.winehq.org/wine/wine/-/merge_requests/12566
14. https://github.com/GStreamer/gstreamer/tags
15. https://github.com/frankea/Whisky (Releases; PR 424, Issue 428)
16. https://developer.apple.com/documentation/macos-release-notes
17. https://gitlab.winehq.org/wine/wine/-/merge_requests/12716
18. https://github.com/athei/mach9/releases
19. https://github.com/Broyojo/hadron
20. https://github.com/metalsharp/MetalSharp-Wine/releases
21. https://github.com/FEX-Emu/FEX/releases · https://github.com/ptitSeb/box64/releases ·
    https://github.com/AndreRH/hangover/releases · https://github.com/ValveSoftware/Proton/releases
22. https://github.com/AsherJN/recall (Releases, Wine-Patches) – ungeprüft, ob sie auf winecx 4.7.3 passen
23. https://github.com/ilianovi3/mac-gaming-fixes
24. https://github.com/gauthierpiarrette/highball/releases
25. https://github.com/athei/mtld3d · https://github.com/WinterSnowfall/d7vk/releases
26. https://github.com/kageroumado/sevoflurane/releases
27. https://github.com/BCD1210/soju/releases
28. https://github.com/NotProtonNot/NotProton/releases
29. https://github.com/raymondchins/Bridgeplay/releases
30. https://github.com/MathiasKowoll/MacGameFix
31. https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/releases
32. https://github.com/MythicApp/Mythic/releases
33. https://github.com/Sikarugir-App/Sikarugir
34. https://github.com/MichaelLod/D4Mac
35. GitHub-Suche vom 7.12.
