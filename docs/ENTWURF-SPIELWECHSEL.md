# Entwurf: Spielwechsel ohne Steam-Neustart (0.4)

Stand 23.11.2026, Zweig `claude/spielwechsel-04` (von `claude/staging-035`, 6bf188f). Gelesen: `Engine.prepareLaunchEnvironment`,
`steamEnvironment`, F5 (`rememberLaunch`, `takeRememberedLaunch`), `SteamProgram`, `GameEnvironment`, `D3DMetalPace`,
`wrapper/d3dmetal-pace*.c/.m`, die Profile, `wine.log`/`wine.previous.log`, `start-evidence.jsonl`, `docs/ENTWURF-STARTZEIT.md`,
`docs/probes/starter-umgebung/`. Eine neue Probe ohne Steam und ohne Spiel: `docs/probes/spielwechsel-umgebung/`.

Aus den Release-Notizen, „Bekannt“: Brauchen zwei Spiele verschiedene Einstellungen, startet Steam beim Wechsel neu.

## Kurzfassung

- **Ein Neustart kostet 27–40 s** (ENTWURF-STARTZEIT, 22.11.: 38,5 s, 38,4 s, 26,9 s, 40,1 s). Am 21./22.11. kamen
  6 Neustarts fürs Spiel auf 14 Starts. Die meisten davon lagen vor F5; seit F5 bleiben die echten Wechsel.
- **Fast alles, was einen Neustart auslöst, liest die Unix-Seite beim Prozessstart:** Rosetta (`ROSETTA_ADVERTISE_AVX`),
  Wine (`WINE_*`, `CX_*`), D3DMetal (`D3DM_*`), der Vulkan-Treiber. Ein Spiel erbt diese Umgebung von steam.exe.
- **Ein Starter in Steams LaunchOptions trägt nicht** (Probe vom 22.11.): Er erreicht nur die Windows-Seite. Und LaunchOptions
  liest Steam selbst nur bei seinem Start.
- **Neu, Probe von heute:** Eine Bibliothek im *startenden* Prozess, die `execve` abfängt, kann die Unix-Umgebung des Kinds
  setzen oder wegnehmen. Rosetta folgt ihr: AVX ließ sich so ein- und ausschalten, ohne den Elternprozess neu zu starten.
  Auf steam.exe übertragen hieße das: Wechsel ohne Neustart für AVX, D3DMetal, Vulkan-Treiber und die Spiel-Schalter.
- **Gebaut: nichts an der App.** Der Weg bringt eine neue Abfangfunktion in `hide-steam-dock.dylib`, also in jeden
  Wine-Prozess, auch in Anti-Cheat-Spiele. Das ist eine Entscheidung (Abschnitt 4), kein kleiner, sicherer Bau. Weitere Neustarts,
  die ohne Neues im Spielprozess vermeidbar wären, fand ich nicht (Abschnitt 3).

## 1. Was sich zwischen Spielen unterscheidet und Steam neu starten lässt

`prepareLaunchEnvironment` vergleicht Steams Umgebung mit der, die das Spiel braucht; `changedParts` nennt die Namen,
`restartParts` dazu „program“, „debug“, „framelog“. Seit 0.3.5 steht die Liste im Protokoll („Steam restarts for … (…)“). Die
Zeilen vom 21./22.11. stammen noch aus Bauten ohne sie.

| Auslöser | Spiele (Profile und Wege heute) | Wer liest es | Wie teuer |
|---|---|---|---|
| `ROSETTA_ADVERTISE_AVX` aus | 2 von 745 Profilen (Wukong Benchmark, The Last Caretaker Demo); gelernt `learned.noAVX` | Rosetta beim exec | Steam-Neustart |
| `D3DM_ENABLE_METALFX` | D3DMetal-Spiele mit anderem MetalFX; Spiele auf anderen Wegen lassen es stehen | D3DMetal | Steam-Neustart |
| `NIGHTFORGE_D3DMETAL_PACE` kommt dazu | erstes D3DMetal-Spiel in einem Steam (seit 20.12.; bis dahin `D3DM_MAX_FPS`, also auch jede andere Bildratengrenze) | `d3dmetal-pace` (nur ob, nicht welches Limit) | Steam-Neustart, einmal |
| Anti-Cheat nimmt `NIGHTFORGE_D3DMETAL_PACE` weg | Overwatch nach einem D3DMetal-Spiel | – (Regel: nichts Neues im Prozess) | Steam-Neustart |
| Vulkan-Treiber (`CX_LIBVULKAN`, `VK_DRIVER_FILES`, `CX_ACTIVE_GRAPHICS_BACKEND`, `MESA_SHADER_CACHE_DIR`) | DX9 über KosmicKrisp ↔ DXVK über MoltenVK | Wine (winevulkan, D3DKMT) | Steam-Neustart |
| Spiel-Schalter (`GameEnvironment.allowed`) | Profile setzen heute keinen; nur Engine-Tests | Wine-Unix, D3DMetal | Steam-Neustart |
| Startprogramm in LaunchOptions („program“) | Spiele mit anderem Programm (Control DX12 u. a.) | Steam beim Start | Steam-Neustart |
| Retina | 1 Profil (The Last Caretaker Demo) | Wines Mac-Treiber, Registry | **Ende der ganzen Wine-Sitzung** |
| msync | nur der Test-Schalter | wineserver | Ende der Sitzung |

Belegt in den echten Starts (start-evidence, 21.11. 22:26 – 22.11. 18:34): OxyRail (DXMT, AVX) ↔ Wukong (D3DMetal, ohne AVX)
↔ Overwatch (DXMT, AVX, Anti-Cheat). Jeder dieser Wechsel kostet einen Neustart: AVX bzw. die D3DMetal-Grenze vor Overwatch.

## 2. Was sich auf dem Weg zum Spiel setzen ließe

| Weg | Erreicht | Ergebnis |
|---|---|---|
| Starter in LaunchOptions (`"starter.exe" %command%`) | nur die Windows-Seite | **nein** (Probe 22.11., `docs/probes/starter-umgebung/ERGEBNIS.md`); außerdem liest Steam LaunchOptions nur beim Start |
| `-applaunch`-Argumente | nur Argumente | nein |
| Konstruktor der Bibliothek *im Spiel* setzt Variablen | was Wine und D3DMetal später lesen | Rosettas AVX nicht (entscheidet beim exec); wirkt im Spielprozess, also auch in Anti-Cheat-Spielen |
| **Bibliothek im *startenden* Prozess fängt `execve` ab** | die ganze Unix-Umgebung des Kinds, vor dem exec | **ja** (Probe heute, unten) |

**Probe 23.11.** (`docs/probes/spielwechsel-umgebung/`, eigener Prefix, winecx 4.7.3, kein Steam, kein Spiel):
`starter.exe` startet `child.exe` mit `CreateProcessW`; `spawn-env.dylib` (x86_64, per `DYLD_INSERT_LIBRARIES` wie
`hide-steam-dock.dylib`) fängt `posix_spawn`, `posix_spawnp` und `execve` ab und ändert bei einem Kind, dessen Argumente
`child.exe` nennen, nur `ROSETTA_ADVERTISE_AVX`.

| Fall | Umgebung des Starters | Abfangen | CPUID AVX im Kind |
|---|---|---|---|
| Kontrolle | AVX=1 | nein | 1 |
| Kontrolle | ohne | nein | 0 |
| Abfangen nimmt weg | AVX=1 | ja, AVX aus | **0** |
| Abfangen setzt | ohne | ja, AVX an | **1** |

Wine startet das Kind über genau ein `execve` (`…/lib/wine/x86_64-unix/wine`, Argumente mit dem Windows-Pfad des Programms);
`posix_spawn` kam nicht vor. Die Windows-Seite des Kinds behält die Werte des Starters; das ist für Rosetta, Wine und D3DMetal
ohne Belang, die die Unix-Seite lesen.

## 3. Ohne Neues im Spielprozess: was sich sonst vermeiden ließe

Geprüft und verworfen:
- **AVX immer an:** Wukong stürzt damit nach ~30 s ab (Profilnotiz), Caretaker ebenso abgeschaltet. Bleibt.
- **Bildrate über die Erlaubnisdatei statt über `D3DM_MAX_FPS`:** Die Variable ist das Tor, das die Bibliothek in Prozessen
  ohne Grenze gar nicht erst aktiv werden lässt (`watchForD3DMetal`). Ohne sie würde sie in jedem Prozess Bilder beobachten,
  auch in Overwatch. MetalFX liest D3DMetal selbst. Kein Gewinn ohne Neues im Spielprozess.
  **Nachtrag 20.12., gebaut (`claude/nachtpaket-04`):** Das Tor bleibt, nur ohne Zahl. Steams Umgebung trägt die gleichbleibende Marke
  `NIGHTFORGE_D3DMETAL_PACE=1`, das Limit steht allein in der Erlaubnisdatei. Spiele mit Cheat-Schutz bekommen die Marke nie, dafür
  startet Steam weiter neu. Damit entfällt der Neustart wegen der Bildrate; MetalFX, AVX und der Rest der Tabelle bleiben. Einzelheiten:
  `docs/ENTWURF-D3DMETAL-FPS.md`, „Das Limit nur in der Erlaubnisdatei“.
- **D3DMetal-Schalter bei Spielen auf anderen Wegen stehen lassen:** geschieht schon („A game on another layer leaves D3DMetal's
  as they are“). `D3DM_VENDOR_ID`/`D3DM_DEVICE_ID` liest auch winecx für jedes Spiel; `D3DM_SUPPORT_DXR` setzt kein Profil.
- **Neustart vor dem Warten auf das alte Steam entscheiden:** in ENTWURF-STARTZEIT als offen geführt (Reihenfolge um
  Cloud-Abgleich und Spielstand-Übernahme); gehört dorthin.
- **Steam schon beim Öffnen der Spielseite passend neu starten:** spart die Wartezeit beim Spielen, kostet aber Neustarts beim
  Blättern und Strom. Neue Verhaltensregel, zur Wahl (Abschnitt 4, Weg 2).

## 4. Zur Entscheidung

**Weg 1 · Startumgebung beim Spielstart (empfohlen zur Probe mit Steam).** `hide-steam-dock.dylib` fängt `execve` ab; wirksam
nur, wenn der Prozess steam.exe ist (wie die Netzwerk-Reihenfolge nur in winedevice.exe wirkt) und das Kind aus dem
Spielordner des Starts kommt. Nightforge schreibt vor dem Start, wie heute die D3DMetal-Erlaubnis, eine Datei: Spielordner
(Windows-Pfad) und die Variablen dieses Starts, nur aus einer festen Liste (`ROSETTA_ADVERTISE_AVX`, `D3DM_*`,
`GameEnvironment.allowed`, die Vulkan-Namen). Steam läuft dann mit einer neutralen Grundumgebung weiter.
- Wirkt für: AVX, MetalFX (die D3DMetal-Grenze braucht es seit 20.12. nicht mehr), Vulkan-Treiber, Spiel-Schalter. Nicht für
  Retina, msync und das Startprogramm in LaunchOptions: die bleiben Neustarts.
- **Anti-Cheat-Spiele:** keine Datei, also bekommen sie genau Steams Umgebung, wie heute. Ist darin etwas, das sie nicht haben
  dürfen, startet Steam neu wie heute. Aber: Die Abfangfunktion selbst liegt, wie jede Funktion der Bibliothek, in jedem
  Wine-Prozess, auch in Overwatch (dort reicht sie nur durch). Das fällt unter die Regel „nichts Neues in Anti-Cheat-Prozessen“
  und braucht das OK des Nutzers, wie bei M1 im Audit.
- Spiele, die über einen eigenen Starter laufen (Launcher → Spiel), erben die Umgebung vom Starter: passt.
- Risiko: eine Änderung an der Bibliothek in jedem Wine-Prozess. Zuletzt brach eine solche Änderung Wine (Revert von
  `claude/dock-dylib-ohne-appkit-04`). Also erst eine Probe mit Steam (ein Spiel ohne Anti-Cheat, zweimal mit
  anderer AVX-Einstellung), dann der Bau mit Tests der Regeln in C wie `d3dmetal-pace-rules.c`.
- Gewinn: 27–40 s je Wechsel zwischen solchen Spielen.

**Weg 2 · Steam vorab passend machen.** Wählt der Spieler ein Spiel und bleibt einige Sekunden auf dessen Seite, während
nichts läuft und nichts lädt, startet Steam im Hintergrund schon mit dessen Einstellungen. Kein Eingriff in Prozesse, aber
Neustarts beim Blättern; braucht eine Regel (Wartezeit, nur am Netzteil?).

**Weg 3 · So lassen** und nur den Vorhang beim Neustart ruhig halten (0.3.5).

## 5. Live (Nutzer bzw. Koordinator)

- Mit dem Protokoll von 0.3.5: bei jedem „Steam restarts for …“ die Namen in Klammern notieren, um die Tabelle in Abschnitt 1
  mit echten Wechseln zu füllen.
- Für Weg 1, erst nach der Entscheidung: Probe mit Steam, ein Spiel ohne Anti-Cheat, zweimal hintereinander gestartet,
  einmal mit, einmal ohne AVX, ohne Steam-Neustart; im Spiel CPUID prüfen lassen oder das Absturzverhalten von Wukong.

## 6. Gebaut am 23.11. (Zweig `claude/start-schneller-04`, Engine-Punkt 2 der ROADMAP-0.4)

### Weg 2, schmal: Steam im Konsolenmodus mit den Einstellungen des wahrscheinlich nächsten Spiels

Startet Nightforge das Windows-Steam für kein bestimmtes Spiel, nimmt es heute die Einstellungen des zuletzt gestarteten
Spiels (F5). Das geschieht beim Öffnen von Nightforge und wenn Steam nach seinem Schlaf aufwacht (`SteamOnDemand`). Im
Konsolenmodus nimmt es jetzt die Einstellungen des ersten Spiels unter „Weiterspielen“, dessen Einstellungen vom letzten Start
bekannt sind (`NextSteamGame`, `takeLikelyNextGamesSettings`). Drückt der Spieler dort Ⓐ, braucht Steam keinen Neustart.

- Nur für ein Steam, das nicht läuft, und ohne laufendes Windows-Spiel (`NextSteamGame.mayTake`). Eine unbekannte
  Prozessliste gilt als Nein. Ein laufendes Steam wird nie dafür neu gestartet, also gibt es keine Neustarts beim Blättern.
- Außerhalb des Konsolenmodus bleibt alles wie bisher.
- Liegt die Vermutung falsch, kostet das den Neustart, den es ohnehin gegeben hätte.
- Im Protokoll: „Console mode: Steam starts with the settings <Spiel> had at its last start, the game most likely next“.
- Tests: `tests/NextSteamGameTest`.

Nicht gebaut ist die breite Form (Steam startet neu, sobald man einige Sekunden auf einer Spielseite bleibt). Sie kostet
Neustarts beim Blättern und braucht eine Regel. Wird sie gewünscht, ist die schmale Form die Grundlage.

### Steam mit eigener QoS, hinter einem Testschalter

`SteamQoS`: Mit dem Schalter startet das Windows-Steam als *user-initiated* statt mit der Klasse, die macOS dem versteckten
Helfer gibt. Beide Startwege (Steam im Hintergrund, ein Spielstart, der Steam erst startet) gehen über
`DetachedProcess.qualityOfService`. Nightforge Helper nimmt die Klasse als Variable `NIGHTFORGE_SPAWN_QOS` entgegen, entfernt
sie wieder aus der Umgebung und setzt sie mit `posix_spawnattr_set_qos_class_np`. Steam und seine Spiele sehen die Variable nie
(`tests/DetachedProcessTest`). Ein Release-Bau kennt den Schalter nicht (`.github/workflows/release.yml`,
`tests/test_release_switches.py`).

Anlass, eigene Auswertung der Protokolle vom 23.11., nicht kontrolliert gemessen: Grundlage waren Steams `console_log`
(„System startup time“) und `pmset -g log`. Am Netzteil lagen 21 Starts zwischen 06:32 und 13:28 bei 5,0–7,8 s, nur einer
war langsam. Auf Akku waren abends 6 von 10 Starts langsam. Die Schritte im Webhelper dauerten dabei 3- bis 4-mal so lang,
etwa „SteamUI browser requested“ +3465 ms gegen +1091 ms.

**Messanleitung (Thomas, je Lauf ein Steam-Start, Nightforge mit Zeitmarken `gameTest.startPhases`):**

1. Schalter aus: `defaults delete io.github.lordhayne.nightforge gameTest.steamUserInitiated`. Schalter an:
   `defaults write io.github.lordhayne.nightforge gameTest.steamUserInitiated -bool true`. Er wird bei jedem Steam-Start gelesen.
2. Vier Reihen zu je drei Starts: Netzteil aus/an, Akku aus/an. Zwischen den Starts Nightforge beenden, sodass Steam endet, und
   10 s warten. Kein anderer Bau, keine Tests nebenbei.
3. Gemessen wird ein Spiel ohne Anti-Cheat mit bekannter Startzeit (OxyRail oder Valheim): „Play“ bis „curtain down“ aus den
   Zeilen „Start phases of …“. Steams eigene Dauer steht zwischen „The Windows Steam starts in the background“ und „Steam
   started its process“.
4. Mit Schalter steht im Protokoll „Steam starts as user-initiated work (test switch)“. Fehlt die Zeile, war er aus.
5. Ergebnis als Tabelle (Reihe, drei Zeiten, Mittel). Spart „an“ auf Akku oder am Netzteil deutlich, wird es Nightforges Weg
   ohne Schalter. Sonst fliegt der Schalter wieder heraus.

### Wukongs Nachlauf: Probe, nur lesend

Am 23.11. war Wukongs Fenster um 19:05:53 weg. Nightforge kam um 19:06:03 zurück („no window left“), und der Prozess endete
erst um 19:06:51 („The rest of the game ended in the background“). `docs/probes/wukong-nachlauf/run.sh` sieht jede Sekunde
nach Wines Prozessen (Zustand, CPU, Speicher) und beim Spiel nach Threads und den seit Beginn gelesenen und geschriebenen Bytes
(`proc_pid_rusage`). Dazu kommen Nightforges Protokollzeilen dieser Sekunden. Kein winedbg, kein sample, keine Signale. Was
die Ergebnisse beantworten sollen, steht in der README daneben.
