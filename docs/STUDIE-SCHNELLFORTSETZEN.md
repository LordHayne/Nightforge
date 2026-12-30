# Studie: Schnellfortsetzen (0.5, Säule C)

Stand 30.12.2026, Zweig `claude/fortsetzen-05`. Die Frage: Spiel anhalten, Mac zu, am nächsten Abend genau dort weiter. Und später: zwischen zwei Spielen wechseln.

Gebaut war mit der Studie nichts an der App; Stufe 0 kam am selben Tag dazu (`claude/pause-05`, unten „Die Reparatur“). Zur Studie gehört eine eigene Probe ohne Spiel und ohne Steam, in einem Wegwerf-Prefix: `docs/probes/schnellfortsetzen/`, alle Zahlen in `result.txt`.
Der Mac wurde dafür nicht schlafen gelegt. Was nur ein echter Ruhezustand zeigt, steht hier als offen und im Messplan (Abschnitt 4).

**Woher eine Aussage kommt:** [Probe] selbst gemessen, [Code] Nightforges Quelltext, [Wine] öffentlicher Quelltext von winecx 4.7.3 (`dappermint/winecx`, e0aa3807), [Apple], [Valve], [Microsoft] und so weiter
öffentliche Unterlagen (Adressen am Ende), [Protokoll] Aufzeichnungen dieses Macs. **Vermutung** heißt: nicht belegt.

## 1. Kurzfassung

| Frage | Antwort |
|---|---|
| Spiel über eine Nacht im Speicher halten, Mac schläft | **offen**, es spricht bisher nichts dagegen: Nach dem Anhalten liefen Prozess, Ton und GPU-Arbeit weiter. Mit einem Spiel und echtem Schlaf nicht geprüft |
| Nur das Spiel anhalten, Wine und Steam laufen lassen | **geht mit der Reparatur aus Stufe 0** (gebaut 30.12., mit einem Spiel noch nicht geprüft). Ohne sie bleiben Verbindungen, auf die ein Faden des Spiels gerade wartet, für immer stumm, auch nach der Pause im Overlay |
| Zeitsprung nach dem Fortsetzen | **kommt immer**: Jede Uhr des Spiels läuft die Nacht über weiter. Ein einzelnes langes Bild, unter Windows nach einem Ruhezustand genauso |
| Ton | **geht** nach dem Anhalten; anderes Ausgabegerät nach dem Schlaf **offen** |
| Controller, Fernseher aus, andere Auflösung, HDR, Metal nach dem Schlaf | **offen**, nur live zu klären |
| Steams Verbindung, Spielzeit und Cloud nach dem Schlaf | **offen**; Nightforges eigene Spielzeit zählt Schlaf und Pausen seit Stufe 0 nicht mehr mit |
| Woanders weiterspielen, während das Spiel hier angehalten ist | **geht nicht sauber**: Der Spielstand geht erst nach dem Beenden in die Cloud |
| Speicher | Anhalten gibt **nichts** frei. Der Grafikspeicher wird aber binnen 5 Sekunden auslagerbar |
| Zwei Spiele zugleich im Speicher | 16 GB: **geht nicht** sinnvoll. 24 GB: nur kleine Spiele (gerechnet, nicht gemessen) |
| Online-Spiele, Cheat-Schutz | **geht nie** |
| Neustart des Macs, macOS-Update, leerer Akku am Desktop-Mac | **geht nie**, das Spiel ist weg |

**Empfehlung:** Zuerst die Reparatur für das Anhalten (Stufe 0), sie hilft auch der heutigen Pause. Dann der Nachttest. Hält er, „Mac schlafen“ aus dem Overlay heraus (Stufe 1).
Den Wechsel zwischen zwei Spielen nicht planen, bevor Stufe 1 einige Wochen getragen hat.

## 2. Die Probe

`resume.c` ist ein kleines Windows-Programm in zwei Rollen. „main“ spielt das Spiel: ein Fenster, eine Schleife mit 60 Bildern, ein stummer Tonstrom, fünf Fäden, die auf Anfragen warten.
„peer“ spielt Steam oder einen Server und fragt jede Sekunde auf fünf Wegen nach einem Lebenszeichen. `run.py` hält einzelne oder alle Prozesse an (`SIGSTOP`) und lässt sie weiterlaufen (`SIGCONT`).

| Fall | Zeitsprung im ersten Bild | Ton danach | Verbindungen danach |
|---|---|---|---|
| Nur das Spiel, 30 s (drei Läufe, zwei davon mit nur einem Socket), 300 s (ein Lauf) | 30,0 s / 300,1 s auf jeder Uhr | läuft | **2 von 2 Sockets und eine von 2 Pipes antworten nie wieder**, ohne Fehlermeldung |
| dasselbe ohne msync | 30,1 s | läuft | alle fünf stehen |
| dasselbe mit `wake-waits.dylib` (Versuch, unten) | 30,0 s | läuft | alle fünf stehen |
| Alles (10 Prozesse samt wineserver), 30 s und 15 s | 30,1 s / 15,0 s | läuft | alle fünf stehen, keine Antwort fehlt |
| Nur der wineserver, 15 s | keiner, das Spiel lief weiter | läuft | steht (nur ein Socket geprüft). `GetTickCount64` blieb solange stehen, 14,9 s hinter `QueryPerformanceCounter` |
| Windows' eigener Weg (`NtSuspendProcess`), 30 s | 30,0 s | läuft | alle fünf stehen |

Grafikspeicher (`gpu-hold.swift`, eigener Prozess ohne Wine, 3 GB private Metal-Puffer, 60 s angehalten): Beim Laufen hielt macOS 3118 MB fest im Speicher, 5 s nach dem Anhalten 0 MB.
Der Speicherbedarf blieb bei 3335 von 3379 MB. Beim Weiterlaufen war das erste GPU-Ergebnis richtig und nach 21 ms wieder alles im Takt.

### Warum die Verbindungen sterben
- Wine beendet das Warten eines Fadens auf einen Socket oder eine Pipe mit einem Signal (`SIGUSR1`, `server/thread.c`, `queue_apc`, Z. 1385–1450) [Wine]. Mit msync wartet der Faden nicht beim wineserver, deshalb braucht es dieses Signal.
- An einen angehaltenen Prozess wird das Signal nur vorgemerkt. Beim Weiterlaufen unterbricht macOS das Warten nicht: „If it's sleeping on an event, it remains so“ (`bsd/kern/kern_sig.c`, Fall `SIGCONT`, ab Z. 2460) [Apple]. Das ist der veröffentlichte Kernel xnu-12377.1.9, älter als der von macOS 27.3; das Verhalten passt dazu.
- **Gegenprobe:** Schickt eine Bibliothek im Prozess nach dem Weiterlaufen jedem Faden ein leeres Signal (`wake-waits.c`, 50 Zeilen), stehen alle fünf Verbindungen. Ohne msync tritt der Fehler gar nicht auf.
- **Was das heute heißt:** Das Overlay hält Windows-Spiele genau so an (`GameOverlay.stop`, nur die Prozesse des Spiels) [Code], und msync ist in Nightforge an. Kommt während der Pause etwas an, auf das ein Faden des Spiels wartet,
  wartet er danach weiter. Welches Spiel das spürt und ob Steams Schnittstelle im Spiel dazugehört, ist nicht untersucht. **Vermutung:** Es trifft Spiele mit Verbindung nach draußen (Bestenlisten, Telemetrie, Mehrspieler) und meist nur deren Netzwerkteil.

### Die Reparatur (Stufe 0, `wrapper/after-pause.c`)
- **Weg:** Unsere Bibliothek im Spiel erfährt über kqueue (`DISPATCH_SOURCE_TYPE_SIGNAL`), dass ein `SIGCONT` kam, sieht zweimal im Abstand von 50 ms nach, welche Fäden seitdem in Wines msync warten, und beendet dieses Warten mit
  `thread_abort_safely`. Das vorgemerkte `SIGUSR1` kommt damit bei Wines eigenem Handler an, wie sonst auch. **Es wird kein Signal geschickt und kein Handler eingerichtet**, also gibt es nichts, was Wines Handler, die des Spiels oder die von D3DMetal stören könnte.
- **Warum kein Signal an jeden Faden** (der Versuch `wake-waits.c`): Es träfe Fäden mitten in Windows-Code, wo das Register gs dem Spiel gehört, und die von macOS (Ton, Metal).
- **Welche Fäden:** nur einer, der einen Windows-Block (TEB) hat und in `__ulock_wait2` steht, aufgerufen aus Wines `ntdll.so`. Ein Spielfaden wartet auch in Metal, D3DMetal oder Rosetta. Dort sperrt macOS Signale womöglich mit Absicht, und `thread_abort_safely` hielte sich
  nicht daran. Solche Fäden bleiben unberührt. Die erste Fassung weckte sie mit; siehe unten „D3DMetal“.
- **Warum „safely“:** Es beendet nur Warten, die sich wiederholen lassen (msync, Semaphoren, Bedingungen, Mach-Nachrichten). `read`, `write` und `select` bleiben, denn ein unterbrochenes `write` an den wineserver beendet in Wine den Faden.
  Wer umsonst geweckt wird, fragt neu: Wines msync wiederholt nach `EINTR` mit der restlichen Frist. Ein `SIGCONT` ohne Pause davor schadet deshalb nicht.
- **Warum nicht in `ntdll.so`:** nicht nötig, und dort läge es in jedem Wine-Prozess. So hängt es an der Erlaubnis je Start (`play-permit`, Zahl 128). Ohne Erlaubnis, also bei jedem Spiel mit Cheat-Schutz, richtet die Bibliothek nichts ein. Weg zurück: `pause.wakeWaits` = false.
- **Warum nicht von Nightforge aus:** Eine Nachricht nach dem `SIGCONT` ginge auch, aber die Bibliothek sieht jedes `SIGCONT`, auch das von `resumeLeftovers` nach einem Absturz von Nightforge.

| Probe (je Fall fünf Läufe, 30.12.) | ohne Erlaubnis | mit Erlaubnis |
|---|---|---|
| Das Spiel 6 s angehalten, fünf Wege | nur zwei antworten wieder, beide Sockets und die OVERLAPPED-Pipe nie (ohne Bibliothek genauso) | alle fünf, spätestens 0,07 s nach dem Weiter; geweckt 3 von 16 bis 18 Fäden |
| 50 Pausen in 10 s, 13 Arten Arbeit in rund 30 Fäden, 64 Bit | Socket und Pipe stehen still | alles läuft, kein falsches Ergebnis |
| dasselbe mit 32 Bit | Socket und Pipe stehen still | alles läuft, kein falsches Ergebnis |
| Selbsttest auf DXMT (`way-check.c`, 15 s), 50 Pausen | besteht | besteht |
| Selbsttest auf D3DMetal, 50 Pausen | besteht | besteht |
| Selbsttest auf D3DMetal, 240 Pausen in 15 s (je zehn Läufe) | besteht | besteht, nach rund 2.300-mal Weiter |

Die Arbeit prüft sich selbst (`load.c`): Summen mit SSE und x87, eigene Daten der Fäden, der letzte Fehler, Bytes in der richtigen Reihenfolge, Ausnahmen, angehaltene Fäden, Fäden, die kommen und gehen. Kommt ein neues `SIGCONT` binnen 50 ms, zählt nur das letzte.
Die Läufe mit Erlaubnis sind von der endgültigen Fassung, die ohne zum Teil von der ersten; ohne Erlaubnis tun beide nichts.
Unverändert blieben (je ein Lauf): alles angehalten, nur der wineserver, `NtSuspendProcess` und eine Sitzung ohne msync (dort gab es nichts zu wecken).

**D3DMetal, ein ungeklärter Absturz:** Die erste Fassung weckte jeden schlafenden Faden von Wine, auch einen, der in D3DMetal wartet. Einer von 20 Läufen des Selbsttests stürzte damit ab (`no locks crash 0xc000001d`, dasselbe Bild wie der alte Register-Fehler),
in 51 Läufen ohne Wecken keiner, davon 34 mit Pausen. Wiederholen ließ er sich nicht, auch nicht mit zehnmal so vielen Pausen; die Ursache ist nicht belegt. Die Schwelle, ab der `d3dmetal-registers.c` aufgibt, war in 17 Läufen mit eigener Meldung dafür nie erreicht, der Absturz selbst kam aber in einem Lauf ohne diese Meldung.
Die endgültige Fassung fasst solche Fäden nicht mehr an und lief 63-mal ohne Absturz: 18 Läufe bei der Entwicklung, 45 weitere am Vormittag des 30.12. mit je 50 Pausen (geweckt 0 bis 1 Faden je Weiter, alle fünf Prüfungen bestanden).
Käme der Fehler noch in einem von 20 Läufen, wäre das mit rund 4 % Zufall. Ausgeschlossen ist er damit nicht, und ein Spiel tut mehr als der Selbsttest. Darum zählt weiter der Nachttest, Block K.

Dazu `tests/AfterPauseTest` ohne Engine: ohne Erlaubnis, mit Erlaubnis ohne diesen Teil und mit der eines anderen Spiels bleibt das Signal liegen, mit ihr kommt es an; ein Faden von macOS und einer, der woanders als in msync wartet, bleiben unberührt, kein Handler ist eingerichtet.

**Was bleibt:** Spiele mit Cheat-Schutz bekommen nie eine Erlaubnis und behielten den Fehler. Darum hält das Overlay ein solches Windows-Spiel seit dem 30.12. nicht mehr an, auch offline nicht (`OverlayRules.stillness`). Ein Spiel ohne Cheat-Schutz, das nicht über „Spielen“ in Nightforge startet, wird weiter angehalten und behält den Fehler.

## 3. Die Fragen im Einzelnen

### 3.1 Welche Prozesse anhalten?
- **Schläft der Mac, steht alles gemeinsam.** Die Frage stellt sich nur davor, danach und in den kurzen Wachphasen der Nacht: Am 29.12. waren es rund 50, je 2 bis 15 s, in gut neun Stunden [Protokoll].
- **Nur das Spiel (wie heute): geht**, mit der Reparatur. Wineserver, `winedevice.exe` und Steam laufen weiter, `GameProcesses.targets` spart sie schon aus [Code]. Nightforge braucht sie: Der Pad-Treiber liegt in `winedevice.exe`.
- **Zeitüberschreitungen, wenn nur ein Teil steht:** Wer das Spiel über Windows fragt, läuft in seine eigene Grenze (in der Probe 2 s je Anfrage). `IsHungAppWindow` meldete nach der ersten abgelaufenen Anfrage kein hängendes Fenster, später wurde nicht mehr gefragt. Wartet das Spiel selbst mit Frist, ist sie nach dem Fortsetzen abgelaufen (5 s Frist, zurück nach 34 s mit „Zeit abgelaufen“) [Probe].
- **Alles anhalten: geht auch**, bringt aber nichts: Steam verlöre **vermutlich** die Verbindung, und jedes andere Programm in der Wine-Sitzung stünde. Den wineserver allein anzuhalten ist falsch, dann laufen zwei Uhren auseinander [Probe].
- **Beim Start von Nightforge läuft ein angehaltenes Spiel weiter:** `resumeLeftovers` (`App.swift:70`) und `GameOverlay.close` beim Beenden (`App.swift:178`) [Code]. Für heute richtig, für eine Nacht zu ändern: Stürzt Nightforge ab oder wird neu gestartet, soll das Spiel stehen bleiben.

### 3.2 Uhr
- **Ein Sprung über die ganze Nacht, auf jeder Uhr.** `QueryPerformanceCounter`, `GetTickCount64`, `timeGetTime`, `QueryUnbiasedInterruptTime` und der Taktzähler (RDTSC) zeigten alle 818.112 s, die Zeit samt 34.627 s Schlaf. Wach war der Mac 783.489 s [Probe].
  Wine nimmt `mach_continuous_time` (`dlls/ntdll/unix/sync.c:90–97`) [Wine], das im Schlaf weiterläuft (`mach/mach_time.h:59–62`) [Apple].
- **Windows macht es genauso:** Der Zähler schließt Schlaf und Ruhezustand ein [Microsoft]. Ein Spiel, das am Windows-Laptop das Zuklappen übersteht, kennt den Sprung also.
- **Die großen Engines begrenzen ihn:** Unity mit `maximumDeltaTime` [Unity], Unreal mit `MaxUndilatedFrameTime` [Unreal]. Eigene Engines: **offen**, je Spiel. Denkbar sind abgelaufene Fristen im Spiel, nicht nur ein Ruck.
- Zeitgeber stauen sich nicht: Der Fenster-Zeitgeber (zehnmal je Sekunde) holte die 300 ausgefallenen Male nicht nach [Probe].
- Den Sprung vor dem Spiel zu verstecken hieße, Wines Uhren zu ändern, und RDTSC bliebe trotzdem falsch. Nicht empfohlen.

### 3.3 Ton
- **Geht nach dem Anhalten:** Der Strom meldete keinen Fehler und lief weiter, auch nach 300 s [Probe].
- **Ein offener Tonstrom hält den Mac wach.** Solange das Spiel steht, behält `coreaudiod` in dessen Namen `PreventUserIdleSystemSleep`, auch nach 300 s [Probe]. Von selbst schläft der Mac mit einem pausierten Spiel also nicht ein.
  Deckel, Apple-Menü und `pmset sleepnow` wirken trotzdem (`IOPMLib.h:275–287`) [Apple]. Nightforge muss den Schlaf deshalb selbst auslösen.
- **Gerät weg oder anders: offen.** Unser Tonmodul folgt dem Standardgerät (`winecx-winecoreaudio-follow-default.patch`) über einen Zuhörer im Spielprozess. Ob er die Änderung nach dem Fortsetzen noch erfährt, ist nicht geprüft.

### 3.4 Controller, Bildschirm, Metal
- **Controller: offen.** Der Treiber läuft weiter, wenn das Spiel steht. Ein neu verbundenes Pad ist für das Spiel ein Ab- und Anstecken. **Vermutung:** Spiele mit XInput merken nichts, andere öffnen ihre „Controller getrennt“-Pause.
- **Bildschirm: offen.** Wine reicht eine Änderung an die Fenster weiter (`winemac.drv/display.c:1067`) [Wine], ein angehaltenes Spiel bekommt sie erst danach. Fernseher aus, anderer Bildschirm, andere Auflösung und HDR müssen einzeln angesehen werden.
- **Wine sagt dem Spiel nichts vom Schlaf.** In den gelesenen Dateien von `winemac.drv`, `win32u`, `kernel32` und `powrprof` gibt es keine Meldung `WM_POWERBROADCAST` [Wine]. Ein Spiel, das vor dem Schlaf selbst speichern würde, tut es hier nicht.
- **Metal: nach dem Anhalten geht es, nach dem Schlaf offen.** Inhalte im Grafikspeicher waren unversehrt [Probe]. Apples Kopfdateien zu Metal und `CAMetalLayer` erwähnen den Schlaf nirgends; ein Fehlschlag käme als `MTLCommandBufferError`
  (Timeout, AccessRevoked, OutOfMemory) oder als `nextDrawable` ohne Bild nach 1 s (`CAMetalLayer.h:147–152`) [Apple]. Wie D3DMetal und DXMT darauf reagieren, zeigt nur der Nachttest.

### 3.5 Steam
- **Verbindung: offen.** Kein Protokoll dieses Macs enthält einen Schlaf mit laufendem Steam. **Vermutung:** Steam meldet sich nach dem Aufwachen neu an, wie nach jedem Netzausfall.
- **Spielzeit:** Steam zählt selbst, über den Schlaf **offen**. Für Epic, GOG und Battle.net rechnete Nightforge Ende minus Anfang nach der Wanduhr, eine Nacht mit angehaltenem Spiel hätte acht Stunden zu viel ergeben. Seit Stufe 0 zählt `PlayTime` die Zeit, in der der Mac wach war, ohne die Pausen des Overlays.
  Rest: Läuft das Spiel beim Zuklappen weiter, zählen die kurzen Wachphasen der Nacht mit, am 29.12. wären das höchstens gut zwölf Minuten gewesen.
- **Cloud:** Steam gleicht beim Beenden ab. Für Spiele, deren Entwickler „Dynamic Cloud Sync“ angehakt haben, auch beim Schlafen und Aufwachen [Valve]; unter den 16 Steam-Spielen auf diesem Mac hat nur God of War Ragnarök das Kennzeichen (`sync_while_suspended`). Da Wine den Schlaf nicht meldet, löst es hier
  **vermutlich** nicht aus.
- **Dasselbe Spiel woanders:** Meldet sich ein anderes Gerät mit demselben Konto zum Spielen an, verdrängt es diese Sitzung („Session Replaced“, `SteamSwitch.swift:153`) [Code]. Dort liegt aber noch der alte Spielstand. Spielt man ihn weiter und setzt dann hier fort, gibt es zwei Stände, und **vermutlich** fragt Steam, welcher gilt (Valves Seite sagt dazu nichts).
  Regel für den Spieler: Wer woanders weiterspielen will, beendet das Spiel. Nightforge sollte das beim Schlafenlegen in einem Satz sagen, nur bei Spielen mit Cloud.

### 3.6 Speicher
- **Kosten im Stehen: so viel wie im Spiel.** Anhalten änderte den Bedarf nicht (30,4 MB vorher und nach 300 s) [Probe]. God of War belegte 17 bis 24,5 GB, davon Grafik 8,3 bis 11,9 GB (`docs/TODO.md`, „Speicher mit vollem Budget“) [Protokoll].
- **Im Schlaf bleibt der Speicher unter Strom**, das Abbild auf der Platte ist nur die Reserve (`hibernatemode 3`, `man pmset`) [Apple]. Am 29.12. blieb die Ladung über neun Stunden bei 39 %, ohne Spiel im Speicher [Protokoll].
- **Was macOS auslagern kann: alles, auch die Grafik.** Fünf Sekunden nach dem Anhalten war nichts mehr fest [Probe]. macOS lagert erst aus, wenn etwas anderes den Platz braucht. Im Schlaf braucht ihn niemand.
- **Wie groß die Auslagerung wird** (gerechnet: Bedarf aller Programme minus Speicher, Kompression nicht abgezogen; 4 GB für macOS und Nightforge angenommen):

| Mac | ein Spiel mit 8 GB | ein Spiel mit 17 GB | zwei Spiele, 17 + 8 GB |
|---|---|---|---|
| 16 GB | nichts | etwa 5 GB, schon beim Spielen | etwa 13 GB |
| 24 GB | nichts | nichts (bei 24,5 GB Bedarf etwa 5 GB) | etwa 5 GB |

  Dazu passt, was gemessen ist: Mit 24 GB und God of War lagen 2,1 bis 2,5 GB auf der Platte, in der schlimmsten Minute wanderten 1964 MB hinaus [Protokoll]. Jeder Wechsel zwischen zwei großen Spielen schriebe und läse mehrere GB. Wie lange das erste Bild dann braucht, ist nicht gemessen.
- Läuft der Speicher ganz voll, fragt macOS den Nutzer, welches Programm es beenden soll. Eine Unterlage von Apple dazu fand ich nicht.

### 3.7 Was nie geht
- **Online-Spiele:** Der Server beendet die Verbindung nach seiner Frist, meist Sekunden bis Minuten. Nightforge kennt sie (`Game.onlineOnly`, `Library.swift:233`) und hält sie schon heute nicht an.
- **Cheat-Schutz:** Regel, keine Messung. Ein angehaltener Prozess sieht aus wie einer im Debugger, und wir probieren daran nichts aus. Erkannt über `ShaderCaches.hasAntiCheat`. Eine öffentliche Aussage der Hersteller zu Pausen fand ich nicht.
- **Neustart des Macs:** macOS hat keine öffentliche Schnittstelle, die einen laufenden Prozess samt GPU-Speicher und offenen Verbindungen auf die Platte schreibt und wieder herstellt. Gesucht, nicht gefunden. Das Ruhezustandsbild gilt für den ganzen Mac und nur bis zum nächsten echten Start.
  Folge: Ein automatisches macOS-Update in der Nacht beendet das Spiel. Bei leerem Akku stellt ein tragbarer Mac laut `man pmset` aus dem Bild auf der Platte wieder her (hier nicht geprüft), ein Desktop-Mac ohne Strom nicht.

### 3.8 Wenn es schiefgeht
- **Sicher ist nur, was das Spiel selbst gespeichert hat.** Alles seit dem letzten Speichern ist weg, wie bei einem Absturz. Die Spielstände auf der Platte fasst das Anhalten nicht an. Ein Rest bleibt: Trifft das Anhalten genau ins Schreiben und stirbt der Prozess danach, ist diese eine Datei halb.
- **Vorher prüfen kann Nightforge:** kein Online-Spiel und kein Cheat-Schutz; kein Download und kein Steam-Abgleich unterwegs; Start abgeschlossen; wann zuletzt ein Spielstand geschrieben wurde. Die Ordner kennt es aus Steams Cloud-Regeln (`SteamCatalog.swift:282`) und für Epic und GOG aus `CloudSaveBackup`, das auch schon kopieren kann.
  Schreibt das Spiel gerade in diesen Ordner, zwei Sekunden warten.
- **Nachher prüfen kann es:** Prozess lebt (`GameProcesses.alive`), es kommt wieder ein Bild (die Wache vom Start, `waitForPicture`, braucht dafür einen eigenen Einstieg), keine Absturzspur seit dem Fortsetzen (`CrashSigns.found`), Ausgabegerät und Bildschirm sind dieselben, Steam ist angemeldet.
- **Klappt es nicht:** nach etwa 20 s ohne Bild ein Satz und zwei Tasten im Overlay, sinngemäß „Das Spiel ist nicht zurückgekommen. Dein letzter Spielstand ist von 23:10.“ mit „Neu starten“ und „Weiter warten“. Nicht von selbst beenden.

## 4. Messplan für den Nachttest

**Spiele.** Ohne Cloud-Spielstände sind auf „Games“ laut Store: Deliver Us Mars und Just Cause 4 (Epic), der Wukong Benchmark (Steam, hat gar keine Spielstände) und Far Cry 3 (scheidet aus, eigener Launcher mit eigener Cloud).
- **Erstes Spiel: Deliver Us Mars.** Einzelspieler, D3DMetal, startet ohne Steam, lief am 21.12. zehn Minuten ohne Fehler. Vorher den Ordner mit den Spielständen kopieren.
- **Zweites: Wukong Benchmark**, für Steams Verbindung und viel Grafikspeicher. Erst wenn das erste gut war.
- God of War erst danach, mit Kopie der Spielstände und jemandem davor.

**Vorbereitung.** Netzteil und „Games“ dran. Ein Bau mit dem Testprotokoll und der Reparatur aus Stufe 0. `pmset -g assertions` darf kein `caffeinate` zeigen (am 30.12. lief eins seit neun Tagen). Automatische macOS-Updates aus dem Weg. Den Mac schlafen legen nur nach Absprache.
Aufwecken ohne jemanden davor geht nur mit `sudo pmset relative wake <Sekunden>`, das muss der Nutzer eingeben; sonst weckt er selbst.

| Runde | Schritte | Dauer |
|---|---|---|
| 0 | Die Probe über einen echten Schlaf, ohne Spiel: `run.py` starten, `pmset sleepnow`, nach 2 min wecken | 5 min |
| 1 | Deliver Us Mars, in der Spielwelt Overlay auf (Spiel steht), 1 min warten, fortsetzen. Ohne Schlaf, als Vergleich | 5 min |
| 2 | Dasselbe mit `pmset sleepnow` und 5 min Schlaf | 10 min |
| 3 | Dasselbe mit Wukong, dazu Steams Protokolle | 10 min |
| 4 | Mit Augen, je ein Schlaf von 2 min: Pad vorher aus, danach an · Fernseher aus · am Fernseher eingeschlafen, am MacBook aufgewacht · Kopfhörer ab | 30 min |
| 5 | Deliver Us Mars über Nacht | 8 h |

**Was im Protokoll stehen muss.** Je Runde eine Zeile vor und eine nach dem Schlaf, dazu die Werte 1, 5 und 60 s nach dem Fortsetzen:
1. Zeit des Anhaltens, des Einschlafens und Aufwachens (`pmset -g log`), Schlafdauer aus Wanduhr minus `systemUptime`.
2. Prozesse vorher und nachher, je Prozess Bedarf und fester Speicher; Auslagerung (`vm.swapusage`) vor dem Schlaf, direkt danach und nach 60 s.
3. Zeit bis zum ersten neuen Bild, die zehn längsten Bilder der ersten Minute, davon geholte MB von der Platte (`gameTest.playFrames` schreibt das schon).
4. Jeder `MTLCommandBufferError`, neue Dateien in `DiagnosticReports`, neue Dumps im Spielordner.
5. Tonausgabe, Bildschirm (Größe, Rate, HDR), Pad: vorher und nachher.
6. Bei Steam: `connection_log.txt` und `console_log.txt` ab dem Aufwachen, die Spielzeit in Steam und in Nightforge gegen die gespielte Zeit.
7. Spielstände Byte für Byte gleich, solange nicht gespielt wurde.

**Bestanden:** Bild binnen 10 s, Ton da, Pad wirkt, nach 5 min Spiel kein Absturz, ein neuer Spielstand lässt sich anlegen und laden.
**Abbruch der Reihe:** Spielstand verändert oder unlesbar · macOS stürzt ab oder startet neu · dieselbe Runde scheitert zweimal · Auslagerung über 10 GB · weniger als 15 % frei auf der Systemplatte · Mac auf Akku unter 30 %. Kein Bild nach 60 s: `sample` des Spiels ziehen, dann Spiel beenden, das ist ein Ergebnis und kein Grund für eine Wiederholung derselben Nacht.

## 5. Stufen

| Stufe | Was der Spieler hat | Was zu bauen ist | Aufwand |
|---|---|---|---|
| **0** (gebaut 30.12.) | Die Pause im Overlay lässt keine Verbindung mehr sterben | Die Wartenden nach `SIGCONT` wecken, in unserer Bibliothek (Abschnitt 2, „Die Reparatur“). Dazu Spielzeit ohne Schlaf und Pause. Offen: `docs/LIVETEST-0.4.md`, Block K | klein |
| **1, kleinster nützlicher Schritt** | „Mac schlafen“ im Overlay, während das Spiel steht. Beim Aufwachen steht das Overlay da, „Weiterspielen“ | Eintrag im Overlay (heute gibt `PowerMenu.rows` mit Spiel nichts zurück), Prüfung vorher, Spiel bleibt auch nach einem Neustart von Nightforge stehen, zwei Zeilen im Protokoll | klein bis mittel |
| **2** | Klappt es nicht, sagt Nightforge es und nennt den letzten Spielstand | Prüfung nach dem Aufwachen (3.8), Bildschirm-, Ton- und Pad-Wechsel abfangen, eine Liste geprüfter Spiele | mittel |
| **3** | Spiel steht, der Spieler ist in Nightforge und stöbert | „Zu Nightforge“ mit angehaltenem Spiel (S2 in `docs/ENTWURF-KONSOLE.md`). Hürde: Wine gibt die Front nur ab, solange das Spiel läuft | mittel |
| **4** | Wechsel zwischen zwei Spielen | Zwei Spiele in einer Wine-Sitzung und einem Steam. Brauchen sie verschiedene Einstellungen (AVX, MetalFX, Vulkan-Treiber), startet Steam neu und beendet das erste (`docs/ENTWURF-SPIELWECHSEL.md`). Speicher: erst ab 24 GB und nur kleine Spiele, eine Regel dafür fehlt | groß |

- Stufe 1 gilt nur für Spiele, die Nightforge schon heute anhält. Kein neuer Schalter: Der Eintrag erscheint, wenn es geht. Aussehen und Ort im Overlay sind eine Gestaltungsfrage, zuerst ein Entwurf.
- Für Stufe 0 gibt es zwei weitere Wege. `NtSuspendProcess` statt `SIGSTOP` rettet die Verbindungen auch, braucht aber jedes Mal ein Windows-Programm in der Sitzung und lässt die Fäden von macOS (Ton, Metal) weiterlaufen. msync auszuschalten scheidet aus, es ist fürs Tempo da.
- **Risiko in Stufe 0:** Das vorgemerkte `SIGUSR1` trifft einen Faden, der vielleicht in D3DMetal wartet. Dort hat Wine nach Signalen schon einmal ein Register falsch gesetzt (REANIMAL, Wukong; behoben, `wrapper/d3dmetal-registers.c`). Es ist dasselbe Signal wie im normalen Spiel,
  und der Selbsttest des D3DMetal-Wegs hält es aus (Abschnitt 2, „D3DMetal“). Ein echtes Spiel fehlt noch: zehnmal Pause und Weiter, Block K.

## 6. Zu entscheiden

1. Stufe 0 ist gebaut. Entschieden am 30.12.: Das Overlay hält ein Windows-Spiel mit Cheat-Schutz nicht mehr an, es läuft weiter wie ein Online-Spiel.
2. Wann darf der Mac für Runde 0 bis 3 schlafen gelegt werden, und wer weckt ihn?
3. Nach einem guten Nachttest: Entwurf für „Mac schlafen“ im Overlay zeichnen?
4. Stufe 4 zurückstellen? Empfehlung: ja.

## 7. Quellen

- Apple: `man pmset`, `man caffeinate`, Kopfdateien des SDK 27 (`mach/mach_time.h`, `IOKit/pwr_mgt/IOPMLib.h`, `QuartzCore/CAMetalLayer.h`, `Metal/MTLCommandBuffer.h`); Kernel: https://github.com/apple-oss-distributions/xnu/blob/f6217f891ac0bb64f3d375211650a4c1ff8ca1ea/bsd/kern/kern_sig.c
- Wine: https://github.com/dappermint/winecx/tree/e0aa380780b73e20fabcfe78fd42713b94929a53
- Microsoft: https://learn.microsoft.com/en-us/windows/win32/sysinfo/acquiring-high-resolution-time-stamps
- Valve: https://partner.steamgames.com/doc/features/cloud
- Unity: https://docs.unity.com/en-us/engine/current/script-reference/unityengine/time/maximumdeltatime
- Unreal: https://dev.epicgames.com/documentation/en-us/unreal-engine/API/Runtime/Engine/AWorldSettings
