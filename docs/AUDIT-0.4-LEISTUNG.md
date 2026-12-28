# Audit 0.4.0: Leistung und Direct

Stand 24.12.2026, geprüft am Quelltext von `c882e556`, Behebungen auf `claude/audit-leistung-04`. Kein Spiel, kein Wine und kein Nightforge gestartet.
Zeiten mit „gemessen“ stammen aus einem kleinen Messprogramm auf dem M5 Pro (628 Prozesse, ein Bildschirm, kein Spiel), „gerechnet“ ist aus dem Code hergeleitet.

**Kurz:** Nightforge fragt in einem laufenden Spiel weder das Signal des Fernsehers noch die Liste der Bildmodi ab. Das Messskript, an dem God of War hing, tat beides
alle 10 s; welcher Teil davon das Bild anhielt, zeigt Messlauf 2. Teuerster eigener Blick war eine Prozessliste alle 3 s, jetzt alle 10 s. Ein echter Fehler lag im Bildtakt: an Bildschirmen mit 165 Hz bremste die
automatische Grenze auf 55 Bilder je Sekunde und danach auf 33.

## Was Nightforge in einem laufenden Spiel tut

| Was | Wie oft (vorher → jetzt) | Kosten je Mal | Nötig? |
|---|---|---|---|
| Prozessliste der Hauptschleife (`ps`, `watchRunningGames`) | 3 s → 10 s, sobald das Spiel sein Bild zeigt | 22 bis 88 ms, eigener Prozess (gemessen) | ja, seltener genügt: Das Ende meldet macOS sofort (`watchExits`) |
| Prozessliste der Bühnenwache (`watchStage`) | 30 s; jede Sekunde nur, wenn das Spiel nicht vorn ist | wie oben | ja |
| Fensterliste der Bühnenwache | 2 je Sekunde → 1 je Sekunde | 0,3 bis 0,4 ms (gemessen) | ja, sie sieht Abstürze, Fragen von macOS und Fenster über dem Spiel |
| Bildschirme für die Wine-Sitzung (`observeWineSession`) | 3 s → nur, nachdem macOS eine Änderung gemeldet hat | 0,05 ms je Bildschirm (gemessen) | nicht im Spiel |
| Wineserver suchen (alle Prozesspfade) | 3 s → 10 s | 0,5 bis 1,3 ms (gemessen) | ja |
| Akku, Ladegerät, Wachhalten | 3 s → 10 s | 0,05 bis 0,35 ms (gemessen) | ja |
| Ladestand des Controllers | 180 s | gering | ja |
| Vorrang für Steam (`SteamPriority`, eigenes Skript) | 10 s | ein `ps`, `lsof` nur bei Spielen ohne bekannten Ordner | ja, siehe B8 |
| Startwache (`confirmOnceDrawing`) | 5 s, höchstens rund 3 min | liest höchstens die letzten 4 MB von `wine.log` | ja, endet von selbst |
| Steams Fenster auf der Mac-Seite (`guardWindows`) | 1 s, nur wenn Steam für den Mac läuft | 0,6 bis 0,8 ms (gemessen) | siehe B9 |
| Laufende Downloads | 3 s, nur bei einem Download | liest die Manifeste der ladenden Spiele | ja |
| Controller | bei jeder Taste; Fensterliste höchstens alle 0,5 s und nur vor dem Wegstellen des Zeigers | gering | ja, siehe B7 |
| Hängerwache, `gameTest.playFrames`, `gameTest.directLook`, `direct.clear` | nie ohne versteckten Schalter | – | – |
| Im Spielprozess (`wrapper/`) | je Bild ein Blick auf die Uhr; ein Takt alle 1 bis 2 s nur bei Schalter oder eigener Bildanzeige | unter der Messbarkeit | ja |
| Fernsehsignal (`TVSignal.now`), alle Bildmodi (`CGDisplayCopyAllDisplayModes`) | nie; nur beim Bildwechsel im Konsolenmodus, vor dem Spiel | – | – |

Prozesslisten zusammen je Minute (Schleife, Bühne, Steam-Skript, gerechnet): 28 → 14.

## Befunde

| Nr. | Priorität | Befund | Beleg | Stand |
|---|---|---|---|---|
| B0 | hoch | **Der Abgleich der Prozessliste mit den Spielen kostete ein Zehntel eines Kerns**, dauernd, auch auf der Startseite. Für jedes Paar aus Prozess und Spiel wurde die ganze Kommandozeile neu umgewandelt, obwohl fast kein Prozess ein Windows-Programm ist. Das Audit hatte nur `ps` selbst gemessen. | Abzug von Nightforge auf der Startseite, 24.12. 18:58: 466 von 4661 Proben in `GameProcesses.running` und `settingUp`. Nachgestellt mit 648 Prozessen und 50 Spielen: 142 + 128 ms je Blick, alle 3 s | behoben: was nur vom Prozess abhängt, wird einmal gefragt. 21 + 3 ms, dieselben Ergebnisse |
| B1 | hoch, für wenige | **Automatische Bildgrenze bremst an 165 und 175 Hz.** 165 / 2 wurde auf 82 abgeschnitten. 1/82 s ist einen Hauch länger als zwei Bildwechsel, also wartet jedes Bild auf den dritten: 55 statt 82. `FramePacing` hält das für Überlast und geht beim nächsten Start auf 33. Ebenso im Stromsparmodus an 75 Hz (37 → 25) und 100 Hz (33 → 25). An 60, 120, 144 und 240 Hz trat es nicht auf. | `GameOptions.standardFrameLimit` (`Launcher.swift`), `presentDrawable:afterMinimumDuration:`; gerechnet, hier steht kein solcher Bildschirm | behoben: aufgerundet (83, 88, 38, 34), Reihe `LaunchHealthTest` über zehn Bildraten |
| B2 | mittel | **Prozessliste alle 3 s im ruhigen Spiel**, der teuerste eigene Blick. Dass sie Bilder kostet, ist nicht belegt: God of War lief mit allen Schleifen 59,9 bis 60,0 Bilder, längstes 19 bis 34 ms. | `watchRunningGames`, `IdleRest.lookPause` | behoben: 10 s, solange das Spiel läuft, sein Start bestätigt, der Vorhang unten und Nightforge nicht vorn ist; Reihe `IdleRestTest` |
| B3 | niedrig | Zwei gleiche Fensterlisten je Sekunde, dazwischen konnte sich das Bild ändern. | `watchStage`, `GameProcesses.onStage` | behoben: eine Liste für alles |
| B4 | niedrig | Alle 3 s eine Frage an jeden Bildschirm, obwohl sich nichts geändert hat. Derselbe Bereich wie beim Messskript, aber ein anderer Aufruf; ein Hänger davon ist nicht belegt. | `GameDisplay.observeWineSession` | behoben: gelesen wird erst nach einer Meldung von macOS; beim Spielstart weiter frisch; Reihe `GameDisplayTest` |
| B5 | mittel | **Bild des Fernsehers, während ein Spiel beginnt.** a) Zwei Sekunden nach dem Wechsel auf 4K las Nightforge das Fernsehsignal, auch wenn inzwischen ein Spiel begann. b) Beginnt ein Spiel nicht über Nightforges Startknopf, während „Siehst du das Bild?“ zählt, stellte Nightforge nach 20 s das alte Bild unter dem Spiel zurück. | `TVPicture.follow`, `askAboutPicture` | behoben; b) wie die bestehende Regel „Wer startet, sieht das Bild“. Live offen, Messlauf 4 |
| B6 | mittel | **Nach dem Spiel nicht nachgeholt:** Kommt der Fernseher während eines Spiels dazu oder ändert sich der Konsolenmodus, tat Nightforge richtig nichts, holte Platz, Bild und Ton danach aber nicht nach. | `GameDisplay.followPicture`, `leaveGame` | behoben: einmal nach dem Spiel; Regel `WaitsForGame`, Reihe `GameDisplayTest`. Live offen, Messlauf 4 |
| B7 | niedrig, für Konsole | `wakeIfIdle` fragt bei jedem frischen Tastendruck im Spiel nach dem vorderen Programm und liest dessen `Info.plist`, obwohl schon `gameOnScreen` entscheidet. `frontIsGame` in `wakes(…)` als `@autoclosure` genügt. | `InputRouter.wakeIfIdle` | offen |
| B8 | niedrig | Das Skript für Steams Vorrang läuft ohne Dienstklasse, sein `ps` also mit normaler Priorität neben dem Spiel. `DetachedProcess.qualityOfService = .utility` wäre eine Zeile. Ändert aber, wie schnell Steam zurückgestuft wird, darum erst messen. | `SteamPriority.swift` | offen |
| B9 | niedrig | `MacSteam.guardWindows` liest jede Sekunde alle Fenster, auch neben einem Spiel aus Steam für den Mac. Workspace-Meldungen statt Takt stehen schon in `docs/TODO.md`. | `IdleRest.windowGuardPause` | offen |
| B10 | mittel | **Feste Grenze 60 passt nicht auf jeden Bildschirm** (Voreinstellung „Kompatibel“ und eigene Wahl): 75 Hz → 37,5 Bilder, 100 Hz → 50, 144 Hz → 48, 165 Hz → 55; 40 an 60 Hz → 30. Gleicher Grund wie B1. | `GraphicsPreset.compatibleLimit`, `GameOptions.frameLimits`; gerechnet | behoben: der nächste gerade Teiler darüber (`GameOptions.fitting`) |
| B11 | niedrig | Meldet macOS 59,94 Hz je als 59, hieße das 30 Bilder. Hier nie gesehen, `wine.log` nennt nur 60 und 120 Hz. | `GameOptions.wholeRate` | vorsorglich abgefangen |
| B12 | offen | Ein einzelnes Bild von 126 ms in God of War, nach dem Ende des Messskripts. In dieser Minute steht nichts von Nightforge im Protokoll, Ursache unbekannt. | `wine.log`, 24.12. nach 17:00 | offen, Messlauf 2 |

## Direct: stimmt der Code mit dem Plan überein?

Ja. Verglichen mit `docs/TODO.md`, „Plan: Direct in allen Spielen, ohne Schalter“:

- **D3DMetal:** `nightforge_blue_first` (`wrapper/game-window.m`) setzt RGB10A2 auf BGR10A2, sobald D3DMetal geladen ist. Nie bei Anti-Cheat.
- **DXMT:** 8 Bit unverändert, 10 Bit über `engine/patches/dxmt-0.80-direct-10bit.patch`, wirksam erst mit dem nächsten Grafik-Baustein.
- **DXVK, OpenGL, Mac-Spiele:** kein Code, wie im Plan.

Fenster von Nightforge, solange das Spiel sein Bild zeigt:

| Fenster | Wo es liegt | Über dem Spiel? |
|---|---|---|
| Seite hinter dem Spiel, am Fernseher `4920×7080` | knapp über den Schreibtischsymbolen oder eine Ebene unter dem Spiel | nein. Die Größe ist gewollt: 3000 Punkte Überstand auf jeder Seite ohne Nachbarbildschirm. Deckend, ihre Bewegungen stehen, sobald sie verdeckt ist |
| Vorhang | dasselbe Fenster, vor dem Spiel nur beim Start, am Ende und wenn das Bild fehlt | nur dann |
| Menü im Spiel | Ebene 1000 oder höher | nur offen, danach `orderOut` |
| Hinweiszeilen (`GameHint`, `GamePageNote`) | Ebene 1000 | 6 und 8 s, danach `orderOut` |
| Zeigerfenster (Deckkraft 0,01) | unter dem Zeiger | 50 ms, nie über einem Spiel mit Bild |
| Streifen über der Menüleiste | nur unter einer Frage von macOS | nein |

Kein Fenster mit Deckkraft 0 bleibt in der Fensterliste. Solange ein Hinweis oder das Menü steht, ist das Bild Composited, danach wieder Direct (hergeleitet).

## Startzeit

`docs/ENTWURF-STARTZEIT.md` durchgesehen: Unter „Befunde, nicht gebaut“ steht nichts, was sich ohne Risiko nebenbei erledigen lässt. Jeder Punkt ändert die
Reihenfolge beim Start, kostet einen Rückfall oder braucht eine Entscheidung. Vor 0.4.0 nichts geändert.

## Richtungsfragen

1. **Feste Grenze an krummen Bildschirmen (B10).** Vorschlag: Nightforge nimmt den nächsthöheren Teiler des Bildschirms, aus 60 werden an 75 Hz 75, an 144 Hz 72. In den
   Einstellungen steht weiter 60. Alternative: lassen, wer 60 wählt, bekommt genau das, was der Bildschirm daraus macht.
2. **Vorhang 1 s statt 2 s** bei Wegen, die sich schon bewährt haben (`docs/ENTWURF-STARTZEIT.md`). Spart eine Sekunde je Start, zeigt bei manchen Spielen das erste dunkle Bild.

## Geprüft und in Ordnung

- `TVSignal.now` und `CGDisplayCopyAllDisplayModes` werden nur aus `TVPicture.follow` gerufen, und das kehrt im Spiel sofort um.
- Kein `NSScreen`-Beobachter fragt im Spiel von sich aus; sie laufen nur, wenn macOS eine Änderung meldet.
- Ende eines Spiels: kommt über den Kernel (`watchExits`), unabhängig von der Pause der Hauptschleife.
- `FramePacing`: an 60 Hz halbiert nur noch, was 60 meist verfehlt; 120 Hz mit 60, 40, 30; 144 Hz mit 72, 48, 36; heiße Sitzungen lehren nichts.
- `D3DMetalPace`: jede Stufe zwischen 50 und 240 Hz bekommt eine Erlaubnis, bei Anti-Cheat nie.
- `watchPurchases`, `watchConsoleFocus`, `watchForUpdates`, `PadSilence`, `PageCatch`: enden im Spiel, warten auf ein Ereignis oder kosten nichts.

## Messläufe

Jeweils nur, wenn niemand spielt oder Thomas zusieht. `<Notizen>` ist der Notizordner, Skripte unter `nacht-direct/`.

1. **Nightforges eigene Rechenzeit, vorher und nachher.** Je einmal mit `c882e556` und diesem Zweig: God of War starten, an eine ruhige Stelle, 1 min warten. Dann
   `ps -o time= -p <Prozessnummer von Nightforge>`, 5 min nichts anfassen, noch einmal. Erwartet: nachher kleiner. Die Zeit der gestarteten `ps` steht nicht darin, sie kommen
   nachher halb so oft.
2. **Welche Abfrage hält das Bild an?** `defaults write io.github.lordhayne.nightforge play.frames -bool true`, God of War am Fernseher starten, ruhige Stelle, 1 min warten. Dann
   `swiftc -O stoer-probe.swift -o stoer-probe` (vor dem Spiel bauen) und `./stoer-probe 12 3 > probe.txt`: acht Arten einzeln, je dreimal, rund 5 min, mit „nichts“ als Vergleich
   (einmal ohne Spiel ausprobiert, läuft).
   Auswerten: `python3 stoer-auswertung.py probe.txt ~/Library/Application\ Support/Nightforge/Logs/wine.log`. Hängt „Fernsehsignal“ oder „alle Bildmodi“ und sonst nichts, ist
   das Audit bestätigt. Ohne Spiel dauerte jede dieser Fragen am 24.12. unter 2 ms, der Hänger käme also nicht von der Rechenzeit. Hängt „Bildmodus je Bildschirm“, war B4 mehr als Vorsorge. Hängt „ps“, muss auch der Rest der Prozesslisten weg (B8). Hängt „GPU-Zeit je Programm“, darf
   `ws-gpu.py` nie neben einer Bildmessung laufen. Danach `defaults delete io.github.lordhayne.nightforge play.frames`.
3. **Speicher der Seite hinter dem Spiel.** `footprint -p <Prozessnummer von Nightforge>` einmal auf der Startseite, einmal im Spiel. Über 200 MB mehr wäre ein Anlass, die Seite im
   Spiel zu verkleinern.
4. **Fernsehbild und Spiel, vier Wege, Konsolenmodus an.** a) Fernseher erst während eines Spiels verbinden, Spiel beenden: Nightforge steht danach am Fernseher in 4K, mit Ton.
   b) Konsolenmodus während eines Spiels ausschalten, beenden: das alte Bild ist zurück. c) Frage nach dem Bild offen lassen und ein Spiel aus Nightforge starten: kein Bildwechsel im
   Spiel. d) Dasselbe, das Spiel aber aus Steams eigenem Fenster starten. In `wine.log` darf zwischen dem ersten Bild des Spiels und seinem Ende keine Zeile `TV picture:`
   stehen, die einen Wechsel nennt.
5. **Direct am Fernseher, ein Bildschirm.** MacBook zugeklappt, God of War und Sandrock, je 1 min `python3 ws-gpu.py 60 10`: 0,0 ms/s heißt Direct. Nicht zusammen mit Lauf 2.
6. **B1 an einem 165-Hz-Bildschirm**, falls je einer da ist: ein leichtes Spiel ohne eigene Grenze, Nightforges Bildanzeige soll 82 bis 83 zeigen, vorher 55.
