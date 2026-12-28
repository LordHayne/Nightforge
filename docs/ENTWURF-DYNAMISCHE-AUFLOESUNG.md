# Dynamische Auflösung als Nachjustierung

Stand 28.12.2026, Zweig `claude/dynres-05`. Untersuchung und Vorschlag, nichts in die App eingebaut, kein Spiel gestartet. Gemessen auf einem M5 Pro
(16 Grafikkerne, 24 GB, macOS 27.3) mit eigenen Testprogrammen (`docs/probes/gpu-zeitstempel/`).

**Frage:** Ein Spiel fällt in schweren Szenen unter sein Limit. Kann Nightforge ohne Schalter und ohne Frage dafür sorgen, dass es dort weniger Pixel rechnet?

**Kurz:**

- Auf D3DMetal gibt es keine brauchbaren GPU-Zeitstempel. Eine dynamische Auflösung, die nach ihnen regelt, sieht 0 ms und bleibt bei voller Auflösung. Auf DXMT stimmen sie.
- Von den gelesenen Spielen auf D3DMetal und DXMT hat nur God of War Ragnarök einen eigenen Schalter in einer Datei. Unreal bringt die Technik mit, gibt sie auf Windows aber erst in neuen Fassungen frei.
- Eine Schicht unter dem Spiel kann die gerechnete Auflösung nicht allgemein ändern, ohne dass das Spiel mitmacht.
- Vorschlag: nach einer zu langsamen Sitzung beim nächsten Start eine feste Stufe kleiner rechnen, mit der vorhandenen Langsam-Regel. Die fehlende GPU-Zeit nachzuliefern ist im
  Testprogramm gelungen, griffe aber in D3DMetal ein. Das ruht, bis die Lizenzfrage geklärt ist.

## 1. Stimmen die GPU-Zeitstempel?

| Weg | Was das Spiel bekommt | Urteil |
|---|---|---|
| D3DMetal 3.0, Direct3D 12 | Frequenz 60 je Sekunde. `EndQuery` und `ResolveQueryData` für `TIMESTAMP` werden verworfen („Unsupported API“ im Protokoll), der Zielpuffer wird **nie beschrieben**. Ein frisch angelegter Puffer liest sich als 0 | fehlen |
| D3DMetal 3.0, Direct3D 11 | Frequenz 1000, „nicht disjoint“, `S_OK`, aber jeder Zeitstempel ist die Zahl 30 | jeder Abstand **0 ms**, sieht gültig aus |
| D3DMetal 4.0b3, beide | dasselbe | dasselbe |
| DXMT 0.80 (eingespielter Bau), Direct3D 11 | Frequenz 1 GHz, steigend, „nicht disjoint“ | **richtig** |

Es ist also kein Faktor und keine Ungenauigkeit an Passgrenzen: Auf D3DMetal fehlt die Zeit, auf DXMT stimmt sie.

Ganzes Bild, Median aus 40 Bildern, in ms. Außen: bis zum Fence oder zur Event-Abfrage, abzüglich eines leeren Bildes.

| Last | D3DMetal 12: außen / Stempel | D3DMetal 11: außen / Stempel | DXMT 11: außen / Stempel |
|---|---|---|---|
| 1 | 2,44 / keiner | 2,45 / 0,00 | 2,43 / 2,38 |
| 3 | 7,00 / keiner | 6,95 / 0,00 | 6,88 / 6,83 |
| 8 | 18,32 / keiner | 18,21 / 0,00 | 18,02 / 17,96 |
| 20 | 45,30 / keiner | 45,14 / 0,00 | 44,84 / 44,73 |

Einzelne Abschnitte auf DXMT, Last 8, einzeln gemessen gegen Stempel: Renderpass 3,71 / 3,67, Compute 3,70 / 3,56, zwei Zeichenaufrufe in einem Pass 1,94 / 1,80 und 9,07 / 8,93.
Mitten im Pass stimmt es auch: leicht vor schwer 1,35 und 13,39, umgekehrt 13,39 und 1,35.

**Gegenproben zur Erklärung „D3DMetal liefert sie nicht“:**

- *Liegt es an der Probe?* Eine Occlusion-Abfrage im selben Ablauf zählt auf D3DMetal genau 2.073.600 von 2.073.600 Pixeln, und dasselbe Direct3D-11-Programm misst auf DXMT richtig.
- *Liegt es am Ablauf?* Mit Leerlauf dazwischen (ein Bild je 33 ms), mit zwei Abgaben je Bild und drei Bildern im Umlauf: gleich.
- *Ist es in 4.0b3 behoben?* Nein, mit Metal 4 und mit Direct3D 11 gleich.
- *Fragt überhaupt ein Spiel danach?* Ja (die Meldung heißt bei Direct3D 11 anders: „Unsupported API: D3D11 timestamp query“): Marvel's Guardians of the Galaxy und Control lösten die Meldung „Unsupported API … Type = 2“ im November und Dezember aus (alte Protokolle; beide sind nicht mehr installiert).
  In den Protokollen von God of War, Hogwarts Legacy, Wukong und Deliver Us Mars steht sie nicht. Das beweist nichts: Bei Spielen aus Steam ist offen, ob D3DMetals Meldungen im Protokoll ankommen.

**`GetClockCalibration`** nennt auf D3DMetal für GPU und CPU dieselbe Uhr in Nanosekunden. Das passt weder zur Frequenz 60 noch zu `QueryPerformanceFrequency` (10 MHz).

**DXMT, zwei Einzelheiten:** Direkt nach einer später gestellten, schon fertigen Event-Abfrage ist der Zeitstempel noch nicht da (0 von 10), im Median 0,03 ms danach. Daran stürzt Unreal 5
mit `-dx11` in Satisfactory ab ([DXMT 230](https://github.com/3Shain/dxmt/issues/230), offen). Und unter einer 60er-Grenze taktet die GPU herunter: Eine Szene von 4,1 ms brauchte dann 8 bis 11 ms, nach
Zeitstempeln wie von außen. Ein Regler sieht das als Last, blieb hier aber unter dem Budget und senkte nichts.

**Was das für einen Regler heißt.** Ein einfacher Regler im Testprogramm (Budget 16,7 ms, Breite und Höhe 50 bis 100 %) an einer Szene, die voll 30 ms braucht:

| Weg | Zeit je Bild | Breite |
|---|---|---|
| D3DMetal, 12 und 11 | 29,7 bis 29,9 ms | 100 %, er regelt nie |
| DXMT | 15,9 ms | 73 % |
| D3DMetal 12 mit nachgelieferter GPU-Zeit (Weg e unten) | 16,2 ms | 73 % |

Szenen von 4 bis 15 ms blieben überall im Median bei 100 %.

### God of War: Was das Titelbild gezeigt hat und was nicht

`docs/TODO.md` nannte die dynamische Auflösung einmal „kein Mittel“, weil die GPU-Zeit am Titelbild mit `FPS_60` gleich blieb. Der Schluss war falsch: Das Titelbild braucht in voller Auflösung
15,6 ms und hält 60 von sich aus. Es gab nichts zu senken.

Aussagekräftiger ist ein anderer Lauf desselben Abends: Mit `FPS_120` und ohne Grenze wäre das Budget 8,3 ms gewesen, die GPU-Zeit blieb bei 15,5 bis 15,6 ms. **Vermutung:** Der Regler sieht keine
GPU-Zeit und behält die volle Auflösung. Nicht bewiesen: Nach welcher Uhr das Spiel regelt, ist unbekannt. In einer schweren Szene ist es nicht getestet.

## 2. Welche installierten Spiele bringen sie mit?

Nur Dateien gelesen, gesucht nach Namen im Programm. „Unreal“ heißt: `r.DynamicRes.*` steht im Programm. Ob es wirkt, ist bei keinem Spiel getestet (Bedingungen in Abschnitt 3b).

| Spiel | Heutiger Weg | Befund |
|---|---|---|
| God of War Ragnarök | D3DMetal | **Eigener Schalter:** `settings.ini` im Spielordner, `DynamicScalingMode` = `Off`, `FPS_30`, `FPS_40`, `FPS_60`, `FPS_120`. Feste Stufen: `ScalerQuality` = `Native` bis `UltraPerformance` |
| Hogwarts Legacy, Deliver Us Mars | D3DMetal | Unreal 4, eigener Zweig |
| It Takes Two, Hydroneer | D3DMetal | Unreal 4.26 |
| Black Myth: Wukong (Benchmark) | D3DMetal | Unreal 5.0 |
| ASTRONEER | D3DMetal | Unreal 4.27 |
| Dead Island 2 | DXMT | Unreal 4, eigener Zweig, dazu ein eigener Wert `fDynamicResChangeFactor` |
| REANIMAL | DXMT | Unreal 5, Fassung nicht lesbar; eigene Wahl DLSS, FSR oder aus |
| Palworld | DXMT | Unreal 5.1, Hauptprogramm nicht gelesen |
| My Time at Sandrock, OxyRail | DXMT | Unity mit Direct3D 11: nur Unitys Bausteine, kein eigener Regler erkennbar |
| Kingdom Come: Deliverance, Far Cry 3, Alan Wake, Just Cause 4, Metal Gear Solid V, Dishonored, Batman: Arkham Asylum, Mafia II, Die Siedler 7, Anno 2070 | verschieden | nichts erkennbar |
| Overwatch, Counter-Strike 2 | Anti-Cheat | nur Dateinamen: Overwatch bringt FSR, XeSS und DLSS mit, bei Counter-Strike 2 nichts. Bleiben außen vor |
| StarCraft II, Dying Light, Tomb Raider, Valheim | Mac-Version | nicht betroffen |

„Nichts erkennbar“ ist kein Beweis: Ein Name kann verschlüsselt sein oder in einer anderen Datei stehen.

## 3. Welche Wege gibt es, und was kostet jeder?

| Weg | Wirkt in der schweren Szene selbst | Reicht für | Aufwand | Urteil |
|---|---|---|---|---|
| a) Schalter des Spiels | auf D3DMetal vermutlich nicht | God of War | ein Wert im Profil | jetzt nicht |
| b) `r.DynamicRes.OperationMode` | vermutlich nicht | keines der installierten belegt | klein, je Spiel zu prüfen | nicht bauen |
| c) nach langsamer Sitzung eine feste Stufe kleiner | nein, ab dem nächsten Start überall | God of War sofort, Unreal nach Prüfung | klein, die Regel gibt es | **als Nächstes** |
| d) Auflösung in der Grafikschicht ändern | – | – | nicht allgemein machbar | nein |
| e) fehlende GPU-Zeit auf D3DMetal nachliefern | ja, wenn das Spiel danach regelt | Spiele mit eigenem Regler | mittel, je D3DMetal-Fassung | ruht (Lizenz) |

**a) Schalter des Spiels.** Für God of War stünde `DynamicScalingMode=FPS_60` in den Startwerten. Fehlt ihm die GPU-Zeit, rechnet das Spiel damit eher **mehr** als mit einer festen Stufe: Es
schreibt selbst `ScalerQuality=Dynamic` und verlässt „Balanced“. Darum bleibt der Wert `Off`, bis eine schwere Szene das Gegenteil zeigt.

**b) Unreal.** `OperationMode` 0 ist aus, 1 folgt der Spieleinstellung, 2 ist immer an; das Zeitbudget steht auf 33,3 ms und müsste mitgesetzt werden. Zuerst prüft Unreal aber, ob die Plattform es
unterstützt. Epic nennt heute Konsolen und Windows mit DirectX 12 oder Vulkan, alle anderen sind ab Werk gesperrt
([Epic](https://dev.epicgames.com/documentation/en-us/unreal-engine/dynamic-resolution-in-unreal-engine)). Windows kam erst spät dazu, eine Rückportierung wird für 5.6 besprochen
([Forum](https://forums.unrealengine.com/t/changes-needed-to-support-dynamic-resolution-for-windows-d3d12-vulkan-on-5-6/2724675)); ältere Fassungen melden „Unsupported“
([Forum, 5.1](https://forums.unrealengine.com/t/ue5-1-dynres-unsupported/694122), dort sagt eine Stimme, in 5.0 sei es gegangen). Die Spiele hier sind, soweit lesbar, 4.26 bis 5.1. Ein Eintrag bliebe
also vermutlich ohne Wirkung, auf D3DMetal fehlte dazu die GPU-Zeit, und Direct3D 11 (alle auf DXMT) steht nicht auf Epics Liste. Nicht im Spiel getestet.

**Unity** hat dynamische Auflösung unter Windows nur mit DirectX 12
([Unity](https://docs.unity.com/en-us/engine/6000.3/manual/cameras/resolution-scale/dynamic-resolution/introduction.md)). Die Unity-Spiele hier laufen mit Direct3D 11.

**c) Beim nächsten Start eine Stufe kleiner.** `SlowPlay.swift` erkennt eine zu langsame Sitzung (drei Minuten unter 85 % des Limits innerhalb von zehn, oder 50 s unter 15 Bildern), `StartingValues.swift`
schreibt danach die nächste Stufe aus dem Profil, nach einer Kopie, nur über unberührte Werte. Es fehlen nur die Stufen. Für Unreal liegt die Datei außerhalb des Spielordners; dort darf kein
Profileintrag mit `once` stehen, weil 0.3.x ihn bei jedem Start setzen würde (`ENTWURF-GRAFIKSTUFE.md`, Abschnitt 3). Das müsste eine Regel in der App sein.
MetalFX als Stufe hilft nur auf Retina-Schirmen: Am Fernseher rechnet das Fenster keine Pixel, die man sparen könnte (`MetalFXRule.swift`).

**d) In der Grafikschicht, ohne das Spiel.** Eine Schicht sieht Texturen fester Größe, Ausschnitte, Compute-Aufrufe mit fester Gruppenzahl und Zahlen in Puffern. Damit das Bild stimmt, müssten alle
zusammen schrumpfen: jeder Pass eines Bildes, jeder Shader, der Pixel nach Nummer liest, jede Auflösung, die das Spiel als Zahl übergibt, dazu Bewegungsvektoren und das Bild davor. Welche Zahl eine
Auflösung ist, weiß nur das Spiel. Das ist eine Überlegung, kein Versuch. Was es gibt, bestätigt sie:

- AMDs Radeon Boost senkt die Auflösung im Treiber, aber nur in einer Liste unterstützter Spiele ([AMD](https://www.amd.com/en/resources/support-articles/faqs/DH3-033.html)).
- Gröberes Schattieren (Variable Rate Shading) spart nur Pixel-Shader. D3DMetal meldet dafür Stufe 0, bietet es Spielen also nicht an.
- MetalFX in DXMT vergrößert, was das Spiel schon kleiner gezeichnet hat. Es macht das Spiel nicht kleiner.

Eine Ausnahme bleibt je Spiel denkbar: Wo ein Spiel DLSS mit wechselnder Eingangsgröße nutzt, kann Metals zeitliches Hochrechnen das aufnehmen (`inputContentMinScale` in Apples SDK). Auch dann
bestimmt das Spiel die Größe. Nicht getestet.

**e) Die fehlende GPU-Zeit nachliefern** (beim Messen dazugekommen). Metal nennt je Befehlspuffer, wann die GPU begann und fertig war. Ein Versuch gab diese Zeit an Direct3D 12 zurück, ein Bild
später, und der Regler des Testprogramms arbeitet damit (Tabelle in Abschnitt 1): 90 bis 99 % der Zeit von außen, ein Lastsprung war ein Bild später zu sehen. Grenzen des Versuchs: Nur die Zeit des
ganzen Bildes stimmt, einzelne Abschnitte nicht. Misst ein Spiel nur einen Abschnitt oder kopiert es das Ergebnis erst auf der GPU, braucht es mehr. Direct3D 11 ist nicht versucht.
Der Versuchscode liegt nicht im Repo. Dagegen spricht:

- Er ändert Einträge in D3DMetals Methodentabellen im Speicher. Apples Lizenz untersagt, D3DMetal zu ändern oder zu disassemblieren (`docs/recherche/d3dmetal-lizenz.md`, §2D). `wrapper/d3dmetal-memory.m` ersetzt schon eine solche
  Stelle; wie Nightforge damit umgeht, ist für Thomas offen (`docs/ROADMAP.md`, „Lizenz“). Bis dahin kommt kein weiterer Eingriff dazu.
- Die Namen der Methoden wechseln je Fassung: In 4.0b3 heißen sie schon anders als in 3.0.
- Spiele, die bisher 0 lasen, bekämen plötzlich Zeiten. Was sie dann tun, ist je Spiel offen.
- Nie bei Spielen mit Anti-Cheat.

Der saubere Weg wäre, dass Apple die Abfragen einbaut. Eine Meldung an Apple kostet wenig, ihr Erfolg ist nicht absehbar.

## 4. Vorschlag

**Als Nächstes bauen: Weg c.**

1. **God of War, Stufen im Profil.** `DynamicScalingMode` bleibt `Off`. Baut auf den Startwerten je Chipklasse auf (`claude/tess-chip-05`, acht Einträge); jede Stufe nennt die Werte, über denen sie gilt, als `untouched`:
   - *M5 Pro, M5 Max und große Max-Chips ab M3* starten mit TAA „Balanced“: `ScalerQuality` auf `Performance`.
   - *Alle kleineren Macs* starten schon mit „Performance“. Dort bleibt nur eine Stufe weniger Schatten, Licht und Spiegelungen, bei 8 und 16 GB auch Texturen. `UltraPerformance` nicht von selbst, das Bild leidet zu
     sehr (Einschätzung, nicht angesehen).
   - *Wer das Spiel schon vorher gestartet hatte*, bekommt keine Startwerte. Hat er nichts verstellt (alles „Low“, `Native`): erst `Balanced`, dann `Performance`.

   `SlowPlay` und `StartingValues` bleiben, wie sie sind: Es gilt die erste Stufe, deren Werte unberührt in der Datei stehen, eine je langsamer Sitzung.
2. **Unreal, erst prüfen, dann bauen.** Unreals Auflösungsstufe `sg.ResolutionQuality` steht in `GameUserSettings.ini`, einer Datei, die `GameResolution` schon findet. Je Spiel am Titelbild: Ändert der Wert
   die GPU-Zeit je Bild? Nur wenn mehrere Spiele darauf hören, lohnt eine Regel in der App (nach langsamer Sitzung 100, 83, 67). Offen ist, woran man „der Spieler hat es selbst gewählt“ erkennt.
3. **Vorprüfung zu Weg a, ein Start ohne Spielstand.** God of War bis zum Titelbild mit mitgeschriebener Ausgabe von D3DMetal und `DynamicScalingMode=FPS_120`: Kommt „Unsupported API … Type = 2“, fragt das Spiel nach
   Zeitstempeln, und die Vermutung aus Abschnitt 1 ist gestützt. Dann bleibt der Schalter des Spiels aus. Weg e folgt daraus nicht von selbst, er ruht (oben).

**Belege ohne Spielstände:**

- Die Regel: `tests/StartingValuesTest` mit Wegwerfordnern und den alten Protokollen vom 25. und 27.12. (langsame Sitzung, Stufe eins, noch eine langsame, Stufe zwei, geänderter Wert bleibt).
- Die Wirkung: GPU-Zeit am Titelbild. Bekannt sind 13,2 ms mit „Performance“ und 15,6 ms mit „Native“ (FSR 3, 1512×982). `Balanced` gegen `Performance` mit TAA fehlt noch.
  Immer ohne Bildratengrenze oder mit dem GPU-Takt daneben, denn bei wenig Last taktet die GPU herunter und die Zeit steigt. `settings.ini` vorher kopieren und zurücklegen.

**Was nur der Spieler sieht:** ob die schwere Szene mit der kleineren Stufe die 60 hält, und ob das Bild dort und in ruhigen Szenen sichtbar schlechter ist.

**Was dagegen spricht:**

- Weg c hilft erst nach einem schlechten Abend, und dann gilt die Stufe für das ganze Spiel, nicht nur für die schwere Szene. Das ist weniger als das Ziel oben.
- Er greift nur bei unberührten Werten. Wer die Grafik selbst eingestellt hat, bekommt nichts.
- Weniger Pixel helfen nur, wenn Pixel die Last sind. Die 7 Bilder in God of War kamen von der Tessellation: 144 ms GPU trotz FSR „Leistung“. Keine dynamische Auflösung hätte das gerettet.
- Am Titelbild spart „Performance“ gegen „Native“ nur 15 % GPU-Zeit. Im Spiel war es mehr (23.12., „High“ mit FSR 3: „Native“ 39 bis 42 Bilder, „Quality“ 55), von `Balanced` auf `Performance` ist es nicht gemessen.
- Einzelne späte Bilder verhindert kein Regler nach GPU-Zeit: Er sieht die Last ein Bild danach. Kurze Häufungen (am 27.12. drei in elf Minuten) lösen auch die Langsam-Regel nicht aus.
- Jede Stufe braucht einen Beleg je Spiel. Gemessen ist nur der M5 Pro.

## 5. Offen und nicht getestet

- God of War mit `FPS_60` in einer schweren Szene; ob und wie das Spiel die GPU-Zeit misst.
- Ob `r.DynamicRes.*` in einem der Unreal-Spiele etwas bewirkt, und ob sie auf `sg.ResolutionQuality` hören.
- Zeitstempel in Befehlslisten vom Typ Compute oder Copy und in Bundles; auf D3DMetal ist für die Compute-Warteschlange nur die Frequenz gelesen (auch 60).
- Andere Chips als der M5 Pro und macOS 26. Dass D3DMetal nichts schreibt, hängt vermutlich nicht am Chip.
- Weg e über das Testprogramm hinaus.
