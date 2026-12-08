# Leistungs-Audit: wo Nightforge Leistung liegen lässt (8.12.2026)

Zweig `claude/leistung-audit-04`. Auftrag des Nutzers vom 8.12.: „Mach dir auch mal Gedanken wo wir Performance liegen
lassen. Ich will das nf wirklich alles rausholt aus der vorhandenen Hardware.“ Davor die Frage, ob sich die Idee von
ZeroHook (ein Windows-Werkzeug, das Overlays und Hintergrund-Software stilllegt) übertragen lässt.

**Was dieser Bericht ist:** eine Bestandsaufnahme aus dem Lesen. Gelesen wurden der Code dieses Zweigs (e053abbc), die
Profile, die Unterlagen der anderen Zweige (`git show`), die Protokolle dieses Macs vom 29.11. bis 8.12. (80.566 Zeilen),
Systemwerte ohne Eingriff (`sysctl`, `pmset -g`, `vm_stat`, `ps`) und zehn Web-Seiten. Nichts wurde gebaut, kein Spiel
gestartet, nichts im Spiel gemessen. Was nur ein Lauf im Spiel klären kann, steht als Messpunkt in
[`docs/LIVETEST-0.4.md`](../LIVETEST-0.4.md), Block F.

**Wörter:** „belegt“ heißt eigene Messung (Repo oder Protokoll dieses Macs) oder im Code nachzulesen. „Fremd“ heißt
Messung anderer, mit Link, hier nicht nachgemessen. „Ungemessen“ heißt: Es gibt keine Zahl. Foren-Aussagen kommen nicht vor.

**Stellungen:** A = „Automatisch“ (heute die Voreinstellung mit „Schön & flüssig“), B = „ohne FPS-Lock“ (heute „Am
schnellsten“), nach `docs/ENTWURF-MENUES.md`, Abschnitt 4. Die Auflösung von A bleibt, wie sie ist, und ist hier kein Hebel.

## 1. Kurzfassung

1. **Die erste Runde eines Spiels auf DXMT ist der größte belegte Verlust, und das Mittel dagegen kommt nicht an.** Die App
   schreibt `d3d11.prepareShaders = 1` (`Engine.swift:3150`), das ausgelieferte Grafik-Paket `11.18-dxmt0.80-17` kennt
   die Option nicht: Die Zeichenkette fehlt in seiner `d3d11.dll`, und in 71.675 Protokollzeilen steht keine
   `prepare:`-Zeile. Gemessene Lücke (Overwatch, 7.11.): kalt 27 Frames über 50 ms je Minute, warm 2,3.
2. **Der Bildtakt lernt nur auf DXMT und Vulkan.** Auf D3DMetal (alle DirectX-12-Spiele) bleibt das Limit bei 60, auch
   wenn das Spiel sie nicht hält (`FramePacing.swift:77`: ohne Raten kein Lernen). Wukong auf dem alten Mac: Ø 70,
   langsamstes Fünftel 56. Auf WineD3D gibt es gar kein Limit (Alan Wake Ø 210 in den ersten Minuten).
3. **Der Grafikweg wird nach Regel und nach „startet oder startet nicht“ gewählt, nie nach Tempo.** 13 von 748 Profilen
   nennen einen Weg. Die eigenen Messungen zeigen je Spiel Unterschiede vom 1,5- bis 2-Fachen, mal für DXMT, mal für
   D3DMetal.
4. **Strom und Wärme:** Nightforge liest nur den Stromsparmodus. Der Energiemodus „Hohe Leistung“ (dieser Mac kann ihn,
   am 8.12. stand er auf „Automatisch“, am 22.11. auf „Hohe Leistung“) und der Wärmezustand werden nicht gelesen.
5. **Stellung B verschenkt an drei Stellen:** MetalFX wird auch ohne Retina-Schirm erzwungen (hochrechnen, dann wieder
   verkleinern), D3DMetal läuft frei über die Bildwiederholrate hinaus (Ø 201 an 120 Hz in den ersten Minuten), und der
   Stromsparmodus ändert an B nichts.
6. **ZeroHook:** Die Overlays, um die es dort geht, lädt Nightforge schon nicht (0 Ladevorgänge in 76.269 Zeilen).
   Übertragbar ist die Ruhe daneben: Steam läuft neben einem Epic- oder GOG-Spiel ungebremst weiter, und einen Blick auf
   Speicher und Hintergrund-Programme vor dem Start gibt es nicht.
7. **Falsch eingestellt ist an der Engine nichts, was sich finden ließ:** msync, async, Debug-Kanäle, Overlay, HUD,
   Registry-Import und Game Mode stehen so, wie sie sollen (Abschnitt 5).
8. **Es fehlt die Messung selbst.** Alle 23 Zeilen der Läuft-Liste mit einer Messspalte tragen bei „Im Spiel gemessen“
   ein „noch nicht“; ihre Daten sind vom 15.11. und vom alten Mac (Apple M5). Die Protokolle dieses Macs enthalten nur
   Startminuten.

## 2. Ausgangslage

### 2.1 Dieser Mac (gelesen am 8.12., ohne Eingriff)

| Was | Wert | Woher |
|---|---|---|
| Chip | Apple M5 Pro: 5 Kerne „Super“, 10 Kerne „Performance“, 16 GPU-Kerne, Metal 4 | `sysctl hw.perflevel*`, `system_profiler` |
| Speicher | 24 GB, Druckstufe 1 (normal) | `hw.memsize`, `kern.memorystatus_vm_pressure_level` |
| Schirm | 3024×1964 Pixel (1512×982 Punkte), bis 120 Hz | `system_profiler`, `NSScreen` |
| Bildtakt des Schirms | kürzestes Bild 1/120 s, längstes 1/24 s, Schritt 1/240 s | `NSScreen` (`minimumRefreshInterval`, `maximumRefreshInterval`, `displayUpdateGranularity`) |
| Energiemodus | 0 („Automatisch“) für Akku und Netzteil; „Stromsparmodus“ und „Hohe Leistung“ möglich | `pmset -g custom`, `pmset -g cap` |
| Wärme | keine Warnstufe aufgezeichnet; lesbar ohne `sudo` | `pmset -g therm` |
| Nightforge in Ruhe | 137 MB, 0 % CPU, kein Wine- oder Steam-Prozess | `ps` |
| Engine | winecx 4.7.3, D3DMetal 3.0, DXMT 0.80 (Paket `11.18-dxmt0.80-17`), DXVK-macOS 1.10.3, DXVK 3.1.1, MoltenVK 1.4.2 | `components/manifest.json` |

**Eigene Messung auf diesem Mac (Protokoll, 29.11.):** Black Myth: Wukong Benchmark Tool, D3DMetal 3.0, Limit 60 an 120 Hz,
Netzteil, Last 5,3 auf 15 Kernen, 36 Zeilen der Metal-HUD über zwei Starts (Menü und Lauf nicht zu trennen). 2074 Frames,
98,3 % der Abstände bei 16,67 ms, 11 Frames über 33 ms, längster 617 ms. GPU-Zeit je Frame im Median 6,42 ms.
Grafikspeicher 1,2 bis 1,5 GB, Prozessspeicher 4,6 bis 5,5 GB. Die Sperre auf D3DMetal hält dort.

### 2.2 Was A und B heute rechnen

| | A „Automatisch“ | B „ohne FPS-Lock“ |
|---|---|---|
| Limit | Profil, sonst 60 an 120 Hz und 60 an 60 Hz (`Launcher.swift:323`); lernt 60 → 40 → 30 (`FramePacing.swift:103`) | keins (`Launcher.swift:304`), kein Lernen (`FramePacing.swift:43`) |
| MetalFX | an, wenn das Profil nichts verbietet und der Schirm Retina hat (`Launcher.swift:343`) | an, außer das Profil verbietet es, auch ohne Retina (`Launcher.swift:295, 303`) |
| Grafikweg | Profil, Regel, Leiter | derselbe (`Launcher.swift:309`) |
| Stromsparmodus | 40 an 120 Hz (`Launcher.swift:325`) | ohne Wirkung (`Launcher.swift:278`) |
| „Akku schonen“ (ab Werk aus) | 30 | auch 30 (`PowerSource.swift:53`) |
| D3DMetal mit Cheat-Schutz | kein Limit möglich (`GameTestMeasure.swift:104`) | dasselbe: A und B sind dort gleich |
| WineD3D | kein Limit (`GameTestMeasure.swift:105`) | dasselbe |

### 2.3 Zahlengrundlage: Was B gegenüber A bringt

B bringt je Spiel den Abstand zwischen der freien Rate und dem Limit von A. Im Spiel gemessen ist das nur auf dem alten
Mac (Apple M5), Quelle sind die Hinweise in `profiles/profiles.json`. Für den M5 Pro gibt es keine Werte.

| Spiel, Weg | frei gemessen | A heute | B bringt |
|---|---|---|---|
| Wukong Benchmark, D3DMetal 4.0 beta 3 (26.10.) | Ø 70, langsamstes Fünftel 56 | 60, wird nicht durchgehend gehalten | +10 FPS im Schnitt, ungleichmäßiger |
| OxyRail, DXMT, „Extreme“ (24.10.) | ~75 | 60 | +15 FPS |
| 7 Days to Die, DXMT (24.10.) | ~63 | 60 | +3 FPS |
| Overwatch, DXMT, im Match (7.11.) | ~57 | 60 wird nicht gehalten; die Lernregel steht auf 40 (Läuft-Liste vom 15.11.: Limit 40, Ø 40) | +17 FPS gegenüber 40, ungleichmäßig |

Die Werte der Läuft-Liste (Wukong Ø 201, It Takes Two Ø 225, Control Ø 113, Hogwarts Legacy Ø 102) stammen aus den ersten
Minuten eines Starts, also aus Vorspann und Menü, und sind kein Leistungswert (`docs/laeuft/LAEUFT.md`, Zeile 7).

## 3. Die Hebel

Je Hebel: **Heute**, **Bleibt liegen**, **Gewinn**, **Aufwand**, **Messen**, **A und B**, **Regeln** (Cheat-Schutz, Lizenz,
ARM64).

### 3.1 Auflösung und Hochskalieren

- **Heute:** Ohne Retina-Modus sieht das Spiel die halbe Auflösung des Schirms. Auf DXMT rechnet MetalFX (räumlich) auf
  die Retina-Pixel des Fensters hoch (`Engine.swift:3147`, `engine/patches/dxmt-0.80-metalfx-fit-window.patch`); belegt
  bei Overwatch: 1512×982 auf 3024×1964 (Profilhinweis, 7.11.). Der eigene Vulkan-Layer tut dasselbe (`upscale = on`,
  `Engine.swift:3155`). Auf D3DMetal gibt es MetalFX nur über das DLSS des Spiels (`D3DM_ENABLE_METALFX`,
  `Engine.swift:392`) und den Retina-Modus nur mit dem Profilfeld `dlss` (`Launcher.swift:334`). `GameResolution.swift`
  passt gemerkte Auflösungen an den Schirm an.
- **Bleibt liegen:**
  1. B erzwingt MetalFX auch auf einem Schirm ohne Retina. Der Patch rechnet immer mit dem Faktor 2 zum Fenster
     (`fit = 2.0 * window / desc`); auf einem 1080p-Monitor entsteht danach ein 4K-Bild, das wieder verkleinert wird
     (aus dem Code gelesen, nicht am Schirm gesehen). A vermeidet das mit Absicht (Kommentar `Launcher.swift:340`).
  2. Das Feld `dlss` hat kein einziges der 748 Profile, `retina` eines. Auf D3DMetal skaliert also macOS das halbe Bild
     hoch, ohne MetalFX. Welche DirectX-12-Spiele ihr DLSS auf D3DMetal anbieten, ist je Spiel zu sehen (Control tut
     es nicht, `Profiles.swift:80–84`).
  3. Zeitliches MetalFX auf DXMT: `DXMT_ENABLE_NVEXT` gibt dem Spiel NVIDIAs Erweiterungen, damit es DLSS anbietet;
     DXMTs Entwickler rät davon ab, das für alle Spiele zu setzen (`docs/recherche/engines.md:156`). Für Spiele mit
     Cheat-Schutz ist es ausgeschlossen (nichts vortäuschen); für die anderen eine Entscheidung des Nutzers je Spiel.
  4. Bildgenerierung: Apple nennt für GPTK 4 „upscaling, denoising, and frame generation“ [Q10]. Eigener Wert: The Last
     Caretaker Demo ~50 FPS mit FSR-Bildgenerierung bei 3024×1964 (`docs/TODO.md`, „Gefunden beim Test am 27.10.“).
     MetalFX hat dafür eine eigene Klasse [Q8]. Ob sie zu „gleichmäßiges Bild vor hohen FPS“ passt, ist am Bild zu
     sehen, nicht zu rechnen.
- **Gewinn:** zu 1 ungemessen (GPU-Zeit für Hoch- und Herunterrechnen entfällt). Zu 2 ungemessen; es ist ein Gewinn an
  Schärfe, nicht an FPS. Zu 3 und 4 ungemessen.
- **Aufwand:** 1 ist eine Zeile in der App (`resolved` wie `effectiveUpscaling`). 2 ist Profilarbeit je Spiel.
- **Messen:** 1 an einem externen 1080p-Schirm, B mit MetalFX an und aus, freie Rate und GPU-Zeit (Block F5). 2 je Spiel:
  Wird DLSS im Menü angeboten, und was zeigt die HUD.
- **A und B:** 1 betrifft nur B. 2 betrifft beide. Die Auflösung von A ändert sich durch nichts davon.
- **Regeln:** 1 gilt auch für Spiele mit Cheat-Schutz (es ist die Einstellung der Grafikschicht, wie heute). 2 und 3
  nicht. Eigener Code, keine Lizenzfrage. 1 überlebt ARM64, 2 hängt an D3DMetal.

### 3.2 Grafikweg je Spiel aus Messung statt Regel

- **Heute:** DXMT ist der Standard (`Engine.swift:31`), DirectX 12 geht an D3DMetal. Unreal- und Unity-Spiele werden mit
  `-dx11` und `-force-d3d11` auf DXMT gelenkt (`GameAnalysis.swift:72`). Scheitert ein Start, probiert die Leiter den
  nächsten Weg (`LaunchHealth.swift:139, 275`). Das Profilfeld `graphics` (`Profiles.swift:13`) haben 13 Spiele: DXMT 5,
  D3DMetal 5, WineD3D 2, DXVK 1.
- **Bleibt liegen:** Der Weg wird nie nach Tempo gewählt. Die Regel „DirectX 11 läuft auf dem Mac weit besser“ steht im
  Code ohne Messung (`GameAnalysis.swift:70`), und das eigene Gegenbeispiel ist Wukong: DirectX 12 über D3DMetal Ø 70,
  DirectX 11 über DXMT ~45 mit Bildfehlern. D3DMetal 4 gegen 3.0 ist hier ungemessen.
- **Gewinn:** belegt je Spiel, nicht übertragbar: 7 Days to Die ~63 (DXMT) gegen ~30 (DXVK), OxyRail ~75 gegen 45 bis
  50, Wukong 70 gegen ~45, GTFO auf D3DMetal 3.0 nach 14 s weg und auf DXMT stabil 60 (alle aus den Hinweisen in
  `profiles/profiles.json`, dort mit Datum und „M5“). Fremd: Wukong 28 gegen 34 FPS mit D3DMetal 4.0 beta 3 [Q13], nicht
  nachgemessen.
- **Aufwand:** nur Profildaten, kein Code. Je Spiel zwei Läufe auf derselben Strecke; die Mechanik (Feld, Leiter,
  Startoption) ist gebaut.
- **Messen:** Block F3 und Block C1 (D3DMetal 4). Je Spiel: dieselbe Strecke, drei Läufe je Weg, Median.
- **A und B:** für beide gleich. Bei A entscheidet, ob das Limit gehalten wird; bei B die freie Rate.
- **Regeln:** Ein Profilweg gilt auch für Spiele mit Cheat-Schutz (er wird vor dem Start gewählt, nichts wird
  vorgetäuscht). Ob die Leiter dort nach einem Fehlstart von selbst wechseln darf, ist eine offene Wahl
  (`docs/ENTWURF-MENUES.md`, Abschnitt 5). D3DMetal steht unter Apples Lizenz (nur zum Entwickeln, Testen und Bewerten,
  `docs/ROADMAP.md`, „Daneben, mit Fristen“). Ob D3DMetal ARM64 überlebt, ist offen; DXMT braucht dann einen eigenen Bau.

### 3.3 Bildtakt

- **Heute:** A startet mit 60 an 120 Hz. DXMT hält das Limit über Metal (`d3d11.preferredMaxFrameRate`,
  `Engine.swift:3142`), DXVK über `dxgi.maxFrameRate`, D3DMetal über die eigene Bibliothek (`wrapper/d3dmetal-pace.m`,
  seit 0.3.5). `FramePacing` liest die Raten der letzten Sitzung und geht eine Stufe tiefer, wenn das untere Viertel
  unter 95 % des Limits lag; nach drei gehaltenen Sitzungen probiert es die höhere Stufe (`FramePacing.swift:74`).
- **Bleibt liegen:**
  1. **D3DMetal lernt nicht.** Die Raten kommen nur aus den Zeilen von DXMT und des Vulkan-Layers; ohne mindestens
     drei Raten ändert sich nichts (`FramePacing.swift:77`). Ein DirectX-12-Spiel, das 60 nicht hält, ruckelt bei jedem
     Start gleich. `d3dmetal-pace.m` sitzt im Spielprozess und könnte die Raten selbst schreiben.
  2. **Die Stufen sind 60, 40, 30** (`FramePacing.swift:103`, Wahlliste `Launcher.swift:232`: 0, 30, 40, 60, 120). Der
     Schirm dieses Macs zeigt Bilder in Schritten von 1/240 s zwischen 1/120 und 1/24 s; 48 FPS (5 Schritte) und 80 FPS
     (3 Schritte) wären danach gleichmäßig darstellbar. DXMTs Anleitung verlangt allerdings einen Teiler der
     Bildwiederholrate [Q5]; ob ein Wine-Fenster den adaptiven Takt bekommt, ist ungemessen. Apple beschreibt ihn nur
     für Vollbild [Q4].
  3. **B läuft auf D3DMetal über die Bildwiederholrate hinaus.** Mit Limit 0 bekommt die Bibliothek keinen Auftrag;
     gemessen wurden vor dem Bau der Sperre Ø 201 bei Wukong (erste Minuten, 120 Hz; `docs/TODO.md`, „D3DMetal hält
     das Frame-Limit nicht“) und Ø 225 bei It Takes Two (`docs/laeuft/LAEUFT.md`). Bilder über 120 je Sekunde zeigt der
     Schirm nicht; sie kosten Strom und Wärme. Ein Deckel bei der Bildwiederholrate wäre kein Lock im Sinn von A. Ob er
     die Eingabe spürbar verzögert, ist ungemessen.
  4. **„Direct“ ist nicht je Spiel bekannt.** Belegt sind Einzelfälle: Overwatch Direct (Profilhinweis), ABZU im
     Fenster in Bildschirmgröße Composited (`docs/TODO.md`, „Unsichtbar über ABZU“), Hogwarts Legacy und Guardians auf
     D3DMetal Composited (`docs/TODO.md`, „Composited in Rot bei D3DMetal“), The Forest nach dem Zurückholen aus
     Nightforge Composited (`docs/TODO.md`, „Direct:“ vor dem Abschnitt „Engine-Arbeit“). Apples Bedingungen: Vollbild
     und eine deckende Metal-Ebene [Q2].
  5. **WineD3D hält kein Limit** (`GameTestMeasure.swift:105`), weder in A noch in B. In den ersten Minuten liefen Alan
     Wake frei mit Ø 210 und Mafia II mit Ø 120 (`docs/laeuft/LAEUFT.md`); fünf Spiele der Liste nehmen diesen Weg. Ein
     Limit kennt der Weg über DXVK auf KosmicKrisp (Block C2).
- **Gewinn:** zu 1 kein FPS-Gewinn, sondern Gleichmaß: belegt ist nur, dass Wukong im langsamsten Fünftel bei 56 liegt,
  also unter 60. Zu 2 rechnerisch 48 statt 40 (+20 %) und 80 statt 60 (+33 %), ungemessen. Zu 3, 4 und 5 ungemessen.
- **Aufwand:** 1 App und `wrapper/` (keine Engine). 2 App, wenn DXMT die Stufen annimmt; sonst ein DXMT-Patch (Paket).
  3 App. 4 eine Probe (`claude/direct-probe`, unfertig) und ein Fix in `winemac` (Engine-Paket).
- **Messen:** Block F2 (D3DMetal bei 60 gegen 40), F5 (B frei gegen gedeckelt), F7 (Direct je Spiel), F8 (48 und 80,
  braucht einen Testbau).
- **A und B:** 1, 2 und 4 betreffen A (2 auch die Wahl von Hand), 3 nur B, 5 beide.
- **Regeln:** Das Limit auf DXMT gilt auch für Spiele mit Cheat-Schutz. Auf D3DMetal bekommen sie die Bibliothek nie
  (`Engine.swift:397`), also auch kein Lernen und keinen Deckel. `winemac`-Änderungen stehen unter LGPL und brauchen das
  Ja des Nutzers. Die App-Teile überleben ARM64, die Bibliothek braucht einen ARM64-Bau.

### 3.4 Strom und System

- **Heute:** Stromsparmodus wird gelesen (`Hardware.swift:21`), senkt das Limit (`Launcher.swift:325`) und wird auf der
  Spielseite gesagt (`LibraryView.swift:1473`). „Akku schonen“ deckelt auf 30 (`PowerSource.swift:13`), ein zu schwaches
  Netzteil wird gemeldet (`PowerSource.swift:63`). Spiele laufen im Game Mode über ein eigenes Bündel
  (`LSSupportsGameMode`, `Engine.swift:2726`; ab Werk an, `Launcher.swift:93`). Steams Browser wird neben einem
  Steam-Spiel gebremst (`SteamPriority.swift`).
- **Bleibt liegen:**
  1. **Energiemodus „Hohe Leistung“:** nicht gelesen (im Code steht nur `isLowPowerModeEnabled`). Apple: lässt die Lüfter
     schneller laufen, für anhaltende Last, auf dem MacBook Pro mit M5 Pro vorhanden [Q3]. Auf diesem Mac stand er am
     22.11. auf 2 („Hohe Leistung“, `docs/TODO.md`, „Ergebnis 22.11. ~12:00“) und am 8.12. auf 0. Setzen kann ihn nur
     der Nutzer (`pmset` verlangt Rechte); möglich ist ein Hinweis mit dem Weg in die Systemeinstellungen.
  2. **Wärmezustand:** `ProcessInfo.thermalState` wird nirgends gelesen. Eine Sitzung auf heißem Mac lehrt
     `FramePacing` heute eine tiefere Stufe, als das Spiel sonst hält; der Stromsparmodus ist dort schon ausgenommen
     (`FramePacing.swift:17`), die Wärme nicht.
  3. **Game Mode je Spiel:** nicht aufgezeichnet. Belegt: ABZU mit Game Mode, Control ohne (`docs/TODO.md`,
     „Unsichtbar über ABZU“). Apple schaltet ihn ein, wenn ein Spiel ins Vollbild geht [Q1].
  4. **B im Stromsparmodus:** kein Limit, während macOS den Chip drosselt. Ob das ein Problem ist, ist ungemessen.
- **Gewinn:** für alle vier ungemessen. Apple nennt für „Hohe Leistung“ und Game Mode keine Zahl [Q1, Q3].
- **Aufwand:** nur App. Energiemodus lesen, Wärmezustand lesen, ein Satz auf der Spielseite wie beim Stromsparmodus.
- **Messen:** Block F4: 20 Minuten freie Last je Energiemodus, erste gegen letzte zwei Minuten, `pmset -g therm`.
- **A und B:** Wärme trifft zuerst B (volle Last). Bei A mit 60 blieb im Protokoll vom 29.11. Luft: GPU-Zeit 6,4 ms von
  16,7 ms bei Wukong (Menü und Lauf nicht getrennt).
- **Regeln:** gilt für alle Spiele, auch mit Cheat-Schutz (nichts im Spielprozess). Eigener Code. Überlebt ARM64.

### 3.5 Shader

- **Heute:** DXMT legt Übersetzungen und Metals Cache ab (`ShaderCaches.swift:12`; [Q6]), die Datenbank wird bei 4 GB geleert
  (`ShaderCaches.swift:59`). DXVK baut asynchron (`Engine.swift:80, 3136`). Die App bestellt die frühe Übersetzung für
  alle Spiele außer Overwatch und Spielen mit Cheat-Schutz (`ShaderCaches.swift:39, 52`, `Engine.swift:3150`).
- **Bleibt liegen:**
  1. **Die Bestellung läuft ins Leere.** `strings` auf `x86_64-windows/d3d11.dll` des eingespielten Pakets findet
     `d3d11.preferredMaxFrameRate` und `d3d11.metalSpatialUpscale`, aber kein `prepareShaders`. Das Paket mit dem Patch
     ist seit dem Merge gebaut und wartet auf den Kurztest und den Manifest-Eintrag (`docs/TODO.md`, „Der Merge hat ein
     Grafik-Paket …“, Bot-PR #41).
  2. Stufe 1b (Rezepte, Zähler auf dem Vorhang) liegt auf `claude/shader-tempo-04`, in keinem Spiel gelaufen.
  3. Nach jedem macOS-Update baut D3DMetal alle Shader neu (`ShaderCaches.swift:9–11`). Dagegen gibt es kein Mittel.
  4. MoltenVK könnte gleichzeitig kompilieren (`MVK_CONFIG_SHOULD_MAXIMIZE_CONCURRENT_COMPILATION`, ab Werk 0) [Q9];
     betrifft nur den DXVK-Weg auf MoltenVK, ungemessen.
- **Gewinn:** Die Lücke ist belegt: Overwatch kalt 27 Frames über 50 ms je Minute (schlimmster 500 ms, 62 von 69 Haken
  bei Compiler oder Übersetzung), warm 2,3 je Minute (`docs/ENTWURF-SHADER.md:92`, Stufe 0, 7.11.). Wie viel der Patch
  davon schließt, ist ungemessen: Übersetzen und Metals Kompilieren fielen in der Messung fast immer zusammen
  (`docs/ENTWURF-SHADER.md:96`), und der Patch nimmt nur das Übersetzen vorweg. Fremd: Shader-Warten −69 %, schlimmster
  Frame 470 auf 148 ms (M1 Pro, leere Caches) [Q11].
- **Aufwand:** Paket ist gebaut; Kurztest `ablauf.sh test`, dann Manifest und Signatur (Nutzer). Kein neuer Code.
- **Messen:** Block F1 und B2 (kalt und warm, mit und ohne Schalter).
- **A und B:** für beide gleich. Bei B ohne Limit fallen Haken stärker auf, weil die Rate davor höher ist (ungemessen).
- **Regeln:** nicht für Spiele mit Cheat-Schutz und nicht für Overwatch. LGPL, Ja des Nutzers vom 8.11.
  (`docs/ENTSCHEIDUNG-DXMT-LGPL.md`). Der Patch liegt in DXMT und überlebt ARM64, wenn DXMT bleibt.

### 3.6 Speicher und Ruhe beim Spielen

- **Heute:** Nightforge selbst ruht (`IdleRest.swift:15`: während eines Spiels ein Blick alle 3 s; 137 MB, 0 % CPU in
  Ruhe). Steams Browser läuft ohne GPU in einem Prozess (`wrapper/steamwebhelper-wrapper.c`) und wird neben einem
  Steam-Spiel in den Hintergrund gestuft (`SteamPriority.swift:14–54`). Steam schläft nach 30 Minuten ohne Bedarf
  (`SteamOnDemand.swift:14`).
- **Bleibt liegen:**
  1. **Epic- und GOG-Spiele:** `SteamPriority.watch` läuft nur nach einem Start über Steam (`LibraryModel.swift:5472`),
     und Steam schläft nie, solange ein Spiel läuft (`SteamOnDemand.swift:60`, `gameBusy`). Ein Steam, das von vorher
     noch läuft, bleibt neben dem Epic-Spiel ungebremst.
  2. **Kein Blick auf den Speicher:** kein Treffer für Speicherdruck, freien Speicher oder Arbeitsspeicher im Code. Die
     Metal-HUD schreibt Grafik- und Prozessspeicher in jede Zeile [Q7], `hudSample` überspringt beide
     (`GameTestMeasure.swift:365`, Schleife ab Feld 3).
  3. **Was neben dem Spiel in Wine läuft**, ist bekannt (steam.exe, steamwebhelper, steamservice, explorer, services,
     winedevice, plugplay, svchost, rpcss; je Spiel Absturzmelder wie UnityCrashHandler64 oder CrashReportClient), aber
     ihr Anteil an CPU und Speicher während eines Spiels ist nicht gefunden.
- **Gewinn:** zu 1 belegt ist Steams Leerlauf mit 3 bis 4 % eines Kerns (`SteamOnDemand.swift:3`, 7.11.); sein Speicher
  ist ungemessen. Zu 2 ungemessen; auf 24 GB vermutlich klein (Wukong 5,5 GB Prozess, 1,5 GB Grafik), auf Macs mit 8 GB
  nicht beurteilbar. Fremd, ungeprüft: Overwatch 13 auf 3,9 GB mit freigegebenen Shadern (`claude/overwatch-dxmt-04`).
- **Aufwand:** nur App. 1 ist eine Bedingung weniger. 2 ist ein Satz vor dem Start („wenig Speicher frei“), ohne fremde
  Programme zu beenden, und zwei Felder in der Messung.
- **Messen:** Block F6: CPU und Speicher von Steam neben einem Epic-Spiel (`ps`, von außen), Speicherfelder der HUD.
- **A und B:** für beide gleich.
- **Regeln:** gilt auch für Spiele mit Cheat-Schutz (es betrifft Steams Helfer und einen Hinweis, nicht das Spiel).
  Eigener Code. Überlebt ARM64. `taskpolicy` kann nur bremsen, nie anheben.

### 3.7 Wine und Rosetta

- **Heute:** msync an (`Engine.swift:2970`, Feld `msync`). Rosetta meldet AVX (`Engine.swift:90`), zwei Profile
  schalten es ab (Wukong, Caretaker: Abstürze, `docs/ENTWURF-AVX.md`). Debug-Kanäle `-all,err+module,err+mscoree` und
  je Start `+pid,+loaddll,+msgbox` (`GameLog.swift:26`, `CloserLook.swift:27`: 88 Zeilen, 10 KB je Start). `regedit`
  läuft nur bei geänderten Einstellungen (`Engine.swift:2397`).
- **Bleibt liegen:**
  1. **Registry-Sichern alle 30 s:** fremd ~0,1 s [Q11] und ~240 ms bei 12 MB `system.reg` [Q12]; hier ist die Datei
     3,9 MB groß, und die eigene Messung vom 7.11. fand keinen Takt von 20 bis 30 s, allerdings nicht in einem Match
     (`docs/ENTWURF-SHADER.md:94`). Erst im Match messen.
  2. **32-Bit-Spiele:** eigene Kleinmessung: x87 unter Rosetta rund 100-mal langsamer als SSE2 (6836 gegen 65 ms),
     Zeichenaufrufe unter 32 Bit 2,7-mal so teuer wie unter 64 Bit (`docs/ENTWURF-ARM64.md:430`). Belegter Fall: Mafia II
     auf WineD3D mit 230 bis 440 % CPU (1.11., `docs/LIVETEST-0.4.md`, B4). Wege: die CS-Queue aus Wine 11.20 (`claude/wined3d-wow64-04`, Block B4), ein
     SSE2-Bau der 32-Bit-Teile, KosmicKrisp mit Plattencache (Block C2).
  3. **Leerlaufschleife und Ton** (Patches 0007 und 0005 im `enginefix`-Paket) und **D3DMetal 4**: stehen im
     Engines-Stand (`claude/engines-stand-04-c98a82:docs/recherche/engines-stand-2026-12.md`) und werden hier nicht
     wiederholt.
  4. **Thread-Prioritäten:** `wineserver` des Pakets enthält `apply_thread_priority` und importiert `thread_policy_set`,
     `ntdll.so` importiert nichts dergleichen. Wie Windows-Prioritäten auf macOS fallen, ließ sich ohne Quelltext nicht
     lesen.
- **Gewinn:** zu 1 klein und unsicher. Zu 2 ungemessen im Spiel. Zu 4 nicht geklärt.
- **Aufwand:** durchweg Engine-Pakete (`enginefix.yml`, `graphics.yml`), Push und Workflow nur mit dem Ja des Nutzers.
- **Messen:** Blöcke B1, B4, C1, C2 bestehen schon; Block F fügt nichts hinzu.
- **A und B:** für beide gleich.
- **Regeln:** Engine-Änderungen treffen alle Spiele derselben Engine, auch die mit Cheat-Schutz; sie greifen nicht ins
  Spiel, werden aber zuerst an einem Spiel ohne Cheat-Schutz gemessen. Wine-Patches LGPL (Ja des Nutzers), ein fremder
  x87-Baustein wäre GPL-3.0. Was Rosetta betrifft (AVX, x87), endet mit macOS 28; die CS-Queue und msync überleben.

### 3.8 Laufwerk

- **Heute:** Die Caches von DXMT, DXVK und Metal liegen im Benutzerordner auf dem internen Laufwerk
  (`Engine.swift:140–160`) und überstehen einen Neustart (`ShaderCaches.swift:21`); Steams eigene liegen in der Bibliothek.
  Spielordner sind vom Time-Machine-Backup ausgenommen (`Engine.swift:3326`). Das Format eines Laufwerks wird geprüft
  (`ExternalDrives.swift:163`); der Hinweis auf ein langsames USB-2-Laufwerk liegt auf `claude/speicher-vorbereiten-04`
  (Block A9).
- **Bleibt liegen:** Ob Spotlight frisch geladene Spielordner indexiert, während gespielt wird, ist nicht untersucht
  (kein `.metadata_never_index`, kein Treffer im Code). Ladezeiten je Laufwerk sind nicht gemessen.
- **Gewinn:** ungemessen. Auf die Bildrate ist keiner zu erwarten, allenfalls auf Ladezeiten und Nachlade-Haken.
- **Aufwand:** App. **Messen:** `gameTest.startPhases` schreibt die Phasen eines Starts schon ins Protokoll; derselbe
  Start von internem und externem Laufwerk. Kein eigener Punkt in Block F.
- **A und B:** für beide gleich. **Regeln:** gilt für alle Spiele, eigener Code, überlebt ARM64.

### 3.9 Messen selbst (Entwurf; Punkte 1, 3 und 4 gebaut auf `claude/messlauf-04`, in keinem Spiel gelaufen)

- **Heute:** `gameTest.measurePlay` lässt die Metal-HUD unsichtbar ins Protokoll schreiben; den Schalter gibt es im
  fertigen Bau nicht (`GameTest.swift:54`, `#if NIGHTFORGE_RELEASE`). Je Start steht fest: Limit, Bildwiederholrate,
  MetalFX, Akku oder Stromsparmodus, Fenster, Schirm, Auflösung vor und nach MetalFX, Last (`GameTestMeasure.swift:68`,
  `GameTest.swift:650`). `scripts/laeuft-liste.py` macht daraus die Liste.
- **Bleibt liegen:** Es fehlen Speicher (zwei Felder der HUD-Zeile), Wärmezustand am Anfang und Ende, Energiemodus,
  Leistung des Netzteils, Direct oder Composited, Game Mode, und die GPU-Zeit je Frame als Maß für die Luft nach oben.
  Es fehlt eine feste Strecke je Spiel und der Vergleich zweier Läufe, in denen sich genau eines unterscheidet.
- **Entwurf:**
  1. Eine Messzeile je Lauf: Ø FPS, 1-%-Tief, Anteil der Frames über dem Doppelten des Solls, längster Frame, GPU-Zeit
     (Median), Grafik- und Prozessspeicher (höchster Wert), Wärmezustand vorher und nachher, Energiemodus, Stromquelle,
     Weg und Version, Limit, MetalFX.
  2. Strecke: wo es ein Benchmark-Werkzeug gibt, dieses; sonst derselbe Spielstand und derselbe Weg von 60 s nach 60 s
     Vorlauf. Drei Läufe, Median. Mac vorher 10 Minuten in Ruhe, Netzteil, Last unter der Hälfte der Kerne (die Regel
     gibt es: `GameTest.lowLoadShare`).
  3. Vergleich: ein Skript neben `laeuft-liste.py`, das zwei Läufe nebeneinanderstellt und den Unterschied nur nennt,
     wenn er größer ist als die Streuung der drei Läufe.
  4. Spiele mit Cheat-Schutz: nur von außen (`ps`, Wärmezustand), keine zusätzliche Variable, keine Bibliothek.
- **Gebaut (`claude/messlauf-04`):** die Messzeile, der Zustand des Macs am Anfang und Ende, das Vergleichsskript
  `scripts/messlauf-vergleich.py`. Die feste Strecke (Punkt 2) bleibt Handarbeit des Nutzers, die App lässt die ersten 60 s
  weg. Nicht gefunden: ein verlässlicher Leseweg für „Direct oder Composited“ und für Game Mode. Spiele mit Cheat-Schutz
  bekamen vor dem Zweig die HUD-Variablen in den Prozess; jetzt gilt Punkt 4. Aufruf: `docs/LIVETEST-0.4.md`, Block F.
- **Gewinn:** keiner für den Spieler; ohne sie bleibt jeder andere Hebel eine Schätzung. **Aufwand:** nur App und
  Skript, hinter dem Testschalter. **Regeln:** kein Tracking im fertigen Bau; eigener Code; überlebt ARM64.

## 4. Die Frage nach ZeroHook

ZeroHook wurde weder geladen noch ausgeführt; beurteilt ist nur die Idee, Overlays und Hintergrund-Software während
eines Spiels stillzulegen.

- **Overlays:** In Nightforges Wine-Umgebung sind sie schon aus. Steams Overlay ist per DLL-Regel abgeschaltet
  (`Engine.swift:523`: `gameoverlayrenderer,gameoverlayrenderer64=d`). In 76.269 `loaddll`-Zeilen der Protokolle dieses
  Macs gibt es keinen Ladevorgang von `gameoverlayrenderer`, `SteamOverlayVulkanLayer`, Epics oder GOGs Overlay oder
  Discords Haken. Die Metal-HUD ist ab Werk aus (`Engine.swift:102`).
- **Hintergrund-Software in Wine:** teils erledigt (Steams Browser gebremst, Steam bei Bedarf), teils offen (Steam neben
  Epic- und GOG-Spielen, Abschnitt 3.6).
- **Hintergrund-Software auf dem Mac:** Fremde Programme zu beenden oder anzuhalten kommt nicht in Frage. Übertragbar
  ist ein Hinweis vor dem Start, wenn der Speicher knapp ist, und das Festhalten in der Messung. macOS' Game Mode
  übernimmt den Rest: höchste Priorität für das Spiel, weniger für Hintergrundaufgaben [Q1].
- **Antwort:** Der Kern der Idee ist hier schon gebaut. Offen sind Steam neben Epic- und GOG-Spielen und ein Hinweis
  bei knappem Speicher; beides ist klein, der Gewinn ungemessen (Block F6 misst ihn).

## 5. Schon erledigt, kein Hebel mehr

| Was | Beleg |
|---|---|
| Limit auf D3DMetal wird gehalten (seit 0.3.5) | `wrapper/d3dmetal-pace.m`, `D3DMetalPace.swift`; Protokoll 29.11.: 98,3 % der Abstände bei 16,67 ms |
| Profile je Spiel sind gebaut; offen sind nur Daten | `Profiles.swift:13–114`, 748 Spiele |
| Metal-HUD ab Werk aus | `Engine.swift:102` |
| Steams Overlay aus, kein fremdes Overlay geladen | `Engine.swift:523`, Protokolle |
| `regedit` nur bei Änderung | `Engine.swift:2397–2403`, `docs/ENTWURF-STARTZEIT.md:111` |
| Debug-Kanäle kosten nichts Messbares | `GameLog.swift:26`, `CloserLook.swift:22–27` |
| msync | `Engine.swift:2970`; fremd: 219 gegen 93 FPS, FF XIV, M2 Max [Q14] |
| DXVK asynchron | `Engine.swift:80, 3136` |
| Steams Browser neben Steam-Spielen gebremst, ohne GPU | `SteamPriority.swift`, `wrapper/steamwebhelper-wrapper.c` |
| Steam nur bei Bedarf; Nightforge ruht beim Spielen | `SteamOnDemand.swift`, `IdleRest.swift:15` |
| Game Mode über eigenes Bündel; Overwatch erreicht ihn (7.11.) | `Engine.swift:2726`, `Launcher.swift:93` |
| Stromsparmodus erkannt und gesagt, Netzteil-Warnung | `Hardware.swift:21`, `LibraryView.swift:1473`, `PowerSource.swift:63` |
| Retina-Modus nie ohne funktionierendes DLSS | `Launcher.swift:328–338` (Control unter 20 FPS, 3.11.) |
| MetalFX nicht größer als das Fenster | `engine/patches/dxmt-0.80-metalfx-fit-window.patch` |
| Gemerkte Auflösung passt zum Schirm | `GameResolution.swift` |
| Caches intern, überstehen Neustart; Datenbank bis 4 GB | `Engine.swift:140–160`, `ShaderCaches.swift:21, 59` |
| Spielordner nicht im Backup | `Engine.swift:3326` |
| DLSS-Brücke, die eine RTX 4090 meldet: ausgeschlossen für Overwatch und jedes Spiel mit Cheat-Schutz | `docs/ENTWURF-SHADER.md:120, 166` |
| `taskpolicy` kann nur bremsen | `SteamPriority.swift` |
| Fremde Zahlen von Recall (M1 Pro) sind nicht nachgemessen und zählen nicht als Beleg | [Q11] |
| VR-Messung 7.12.: DXMT braucht 1,4 ms je Bild, die GPU 15,9 ms; DXMTs Übersetzen ist nicht die Grenze | `claude/vr-prototyp-04-1a62b0:docs/recherche/vr-prototyp.md` |

## 6. Rangliste

Geordnet nach Gewinn mal Sicherheit durch Aufwand. „Cheat-Schutz“: ob der Hebel für diese Spiele gilt. Die drei Klassen
sagen, wie sicher es ist, dass etwas liegen bleibt; wie groß der Gewinn ist, steht in der Spalte, oft mit „ungemessen“.

### Sicher belegt (eigene Messung oder im Code nachzulesen)

| Rang | Hebel | Gewinn | Beleg | Aufwand | Cheat-Schutz |
|---|---|---|---|---|---|
| 1 | Frühe Shader-Übersetzung ausliefern (3.5) | erste Runde: 27 gegen 2,3 Frames über 50 ms je Minute sind die Lücke; Wirkung des Patches ungemessen | eigene Messung 7.11.; `strings` am Paket | Kurztest, Manifest, Signatur (Nutzer) | nein |
| 2 | Messlauf erweitern (3.9) | macht alle anderen Punkte entscheidbar | Läuft-Liste ohne Wert im Spiel | App und Skript, Testschalter | nur von außen |
| 3 | Bildtakt auf D3DMetal lernen lassen (3.3) | gleichmäßiges Bild für DirectX-12-Spiele unter 60 | Code; Wukong langsamstes Fünftel 56 | App und `wrapper/` | nein |
| 4 | Grafikweg je Spiel messen und ins Profil (3.2) | je Spiel bis zum 2-Fachen, in beide Richtungen | vier eigene Messungen | Spielzeit, Profildaten | ja |
| 5 | B: MetalFX ohne Retina-Schirm nicht erzwingen (3.1) | ungemessen; die GPU-Zeit für Hoch- und Herunterrechnen entfällt | Code | eine Zeile App | ja |
| 6 | Steam neben Epic- und GOG-Spielen bremsen oder schlafen legen (3.6) | 3 bis 4 % eines Kerns, Speicher ungemessen | Code; Messung 7.11. | App, klein | ja |

### Plausibel (fremde Quelle oder Herleitung, hier ungemessen)

| Rang | Hebel | Gewinn | Beleg | Aufwand | Cheat-Schutz |
|---|---|---|---|---|---|
| 7 | Energiemodus und Wärmezustand lesen, Hinweis (3.4) | ungemessen; für lange Sitzungen unter voller Last | Apple [Q3]; `pmset` an zwei Tagen | App, klein | ja |
| 8 | Freilauf über der Bildwiederholrate deckeln: B auf D3DMetal, WineD3D in A und B (3.3) | weniger Wärme; Eingabe ungemessen | Ø 201 und Ø 210 an 120 Hz (erste Minuten) | D3DMetal: App; WineD3D: nur über den DXVK-Weg (C2) | DXMT ja, D3DMetal nein |
| 9 | Direct und Game Mode je Spiel (3.3, 3.4) | ungemessen | Apple [Q1, Q2]; eigene Beobachtung | Probe und `winemac` (Paket, LGPL) | nur sehen |
| 10 | Stufen 48 und 80 an 120 Hz (3.3) | rechnerisch +20 % und +33 % gegenüber 40 und 60 | `NSScreen`-Werte | App, vielleicht DXMT-Patch | DXMT ja |
| 11 | D3DMetal 4 je Spiel (3.2, Block C1) | fremd +21 % bei Wukong | [Q13] | Messrunde, Zutat des Nutzers | wie heute |

### Vermutung (kein Beleg für einen Gewinn)

| Rang | Hebel | Warum nur Vermutung | Aufwand |
|---|---|---|---|
| 12 | 32-Bit-Weg: CS-Queue, SSE2-Bau (3.7) | Kleinmessung, kein Spielwert | Engine-Paket |
| 13 | Hinweis bei knappem Speicher (3.6) | auf 24 GB kein Fall gesehen | App |
| 14 | `dlss`-Daten für D3DMetal (3.1) | kein Spiel bekannt, das DLSS dort anbietet | Profilarbeit |
| 15 | Registry-Sichern seltener (3.7) | eigene Messung fand den Rhythmus nicht | Engine-Paket |
| 16 | MoltenVK gleichzeitig kompilieren (3.5) | nur DXVK-Weg, ungemessen | App, eine Variable |
| 17 | Spotlight und Laufwerk (3.8) | nicht untersucht | App |

## 7. Nicht gefunden, nicht geklärt

- Ein im Spiel gemessener Wert auf dem M5 Pro: nicht gefunden. Alle Spielwerte stammen vom alten Mac.
- CPU und Speicher der Wine-Helfer und von Steam während eines Spiels: nicht gefunden.
- Wie winecx Windows-Prioritäten auf macOS abbildet: ohne Quelltext nicht geklärt.
- Ob ein Wine-Fenster den adaptiven Bildtakt des Schirms bekommt und ob DXMT 48 oder 80 annimmt: nicht geklärt.
- Ob B auf DXMT ohne Limit über 120 FPS läuft oder am Schirm hängt: nicht gelesen (DXMT-Quelltext liegt nicht im Repo).
- Eine Zahl von Apple zu „Hohe Leistung“, Game Mode oder Direct: nicht gefunden.
- Was MetalFX räumlich je Frame kostet: nicht gefunden.
- Die Quelle der Angabe „Overwatch 13 auf 3,9 GB“: im Zweig als Angabe des Forks geführt, nicht geprüft.

## 8. Quellen

Eigene: `profiles/profiles.json` (Hinweise mit Datum), `docs/ENTWURF-SHADER.md`, `docs/ENTWURF-ARM64.md`,
`docs/laeuft/LAEUFT.md`, `docs/TODO.md`, Protokolle dieses Macs (29.11. bis 8.12.), die genannten Zweige.

- [Q1] Apple, Game Mode: https://support.apple.com/en-us/105118
- [Q2] Apple, Fenster eines Spiels und Direct: https://developer.apple.com/documentation/metal/managing-your-game-window-for-metal-in-macos
- [Q3] Apple, Energiemodi: https://support.apple.com/en-us/101613
- [Q4] Apple, WWDC21 10147, variable Bildwiederholrate: https://developer.apple.com/videos/play/wwdc2021/10147/
- [Q5] DXMT, Einstellungen: https://github.com/3Shain/dxmt/blob/main/docs/CUSTOMIZATION.md
- [Q6] DXMT, Versionen: https://github.com/3Shain/dxmt/releases
- [Q7] Apple, Metal-HUD und ihr Protokoll: https://developer.apple.com/documentation/xcode/monitoring-your-metal-apps-graphics-performance
- [Q8] Apple, MetalFX: https://developer.apple.com/documentation/metalfx
- [Q9] MoltenVK, Einstellungen: https://github.com/KhronosGroup/MoltenVK/blob/main/Docs/MoltenVK_Configuration_Parameters.md
- [Q10] Apple, Game Porting Toolkit: https://developer.apple.com/games/game-porting-toolkit/
- [Q11] Recall (Messungen auf M1 Pro): https://github.com/AsherJN/recall
- [Q12] mac-gaming-fixes (Registry-Sichern): https://github.com/ilianovi3/mac-gaming-fixes
- [Q13] Mullion (D3DMetal 4.0 beta 3): https://github.com/dttdrv/mullion
- [Q14] wine-msync (Messung des Autors): https://github.com/marzent/wine-msync
