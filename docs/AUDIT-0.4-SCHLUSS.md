# Audit 0.4: Schluss – was nach den sieben Audits dazukam

Stand 25.12.2026, Zweig `claude/konsole-flaeche-04`. Gelesen ist `c882e556..33bcb80f`: 95 Commits, 126 Quelldateien, dazu ihre Tests. Diese
Behebungen vom 24. und 25.12. hatte seit dem Bauen niemand frisch angesehen.

Drei Prüfer mit getrennten Schwerpunkten, die nichts davon selbst gebaut hatten:

- **A** Korrektheit und Abstürze: Spielprozess, D3DMetal, Bildschirme, Konsolenmodus, Wine-Sitzung.
- **B** Dateien und Spielstände: Cloud-Abgleich, Umzug, Entfernen, Downloads, Updater, Skripte.
- **C** Rückwege und Gemerktes: Startleiter, AVX, SlowPlay, Bildgrenze, Startwerte, Update von 0.3.7 und zurück.

Der Koordinator hat jeden Befund und jede geänderte Zeile nachgelesen. Prüfer A las danach die kleinen Änderungen vom Mittag (`3198d073`), die
nach Heinzels Entscheidungen dazukamen (D1 bis D4), Prüfer B die Behebungen des Koordinators. Dabei kamen B11 und B12 dazu, und an B6 und B8 waren vier Stellen
nachzubessern. Alles geschah am Quelltext und mit Testreihen. Es lief kein Spiel, kein Abgleich mit einem echten Konto, kein Fernseher.

**Ergebnis:** 29 Befunde. Einer hoch, neun mittel, der Rest niedrig. 26 sind behoben, drei bleiben mit Absicht. Ein Absturz fand sich nicht.

## Befunde

| Nr. | Priorität | Befund | Stand |
|---|---|---|---|
| A1 | mittel | Hielt ein neues Fernsehbild nicht und begann in den 2 s danach ein Spiel, stellte Nightforge das nächstbeste Bild unter dem startenden Spiel ein | behoben (`TVPicture.answered`): Es kommt nach dem Spiel |
| A2 | niedrig | Fragten mehrere Threads eines Spiels gleichzeitig zum ersten Mal nach dem Grafikspeicher, bekamen einige für diese eine Antwort D3DMetals doppeltes Budget | behoben (`wrapper/d3dmetal-memory.m`). In einem echten Spiel nicht gezeigt |
| A3 | niedrig | Schloss „Beenden“ die Bildfrage und kam das Beenden nicht zustande, spielte die zurückgehaltene Eröffnung nach irgendeiner späteren Frage | behoben (`ConsoleTV.swift`) |
| A4 | niedrig | Fiel der Fernseher in den 0,8 s weg, in denen das Fenster umzieht, ging Nightforge auf dem Bildschirm des Mac in den Vollbildmodus und blieb dort | behoben (`GameDisplay.place`) |
| B1 | hoch | Ein Epic-Spiel, das im eigenen Spielordner speichert, glich seine Stände nach einem Umzug weiter am alten Ort ab | behoben (`EpicInstall.movedSaveFolder`), siehe unten |
| B2 | mittel | Eine Einstellungsdatei, die kein UTF-8 ist, galt als leer und wurde durch Nightforges Zeilen ersetzt, ohne Kopie | behoben (`Engine.iniText`): Sie bleibt, wie sie ist, das Protokoll sagt es |
| B3 | mittel | Scheiterte die Übernahme der Stände beim Wechsel zwischen Mac- und Windows-Version, galt sie als erledigt, und das Spiel begann für immer von vorn | behoben (`SaveTransfer.beforeStart`), siehe unten |
| B4 | niedrig | Antwortete GamesDB einmal mit 404, fehlte ein bekanntes GOG-Spiel bis zu eine Woche lang in der Bibliothek | behoben (`GOGStore`) |
| B5 | niedrig | In einem alten Prefix legte der GOG-Abgleich vor dem Start einen zweiten Windows-Benutzer an | behoben (`GOGSaves.windowsUser`) |
| B6 | niedrig | Die Sicherung vor dem Abgleich fiel ganz aus, wenn einer von mehreren Ordnern zu groß ist | behoben (`CloudSaveBackup.run`): Nur der große fehlt, das Protokoll nennt ihn |
| B7 | niedrig | Zwei Einstellungsdateien gleichen Namens aus zwei Ordnern: Nur die erste wurde vor den Startwerten kopiert | behoben (`StartingValues`). Kein heutiges Profil tut das |
| B8 | niedrig | Wurde Nightforge mitten in der Übernahme der Stände beendet, galt der halb gefüllte Ordner als gefüllt | behoben (`SaveTransfer.fill`): erst daneben kopieren, dann umbenennen |
| B9 | niedrig | Eine einmalige Änderung an einer Einstellungsdatei galt schon als gemacht, bevor sie geschrieben war | behoben (`Engine.applyFileEdits`) |
| B10 | niedrig | Unter hoher Last konnte ein fertiges Hilfsprogramm als gescheitert gelten, etwa beim Entpacken | behoben (`Subprocess.lateStatus`). Hergeleitet, nie beobachtet |
| B11 | mittel | Leerte ein Abgleich einen von zwei Ordnern, oder wuchs er über die Grenze, verdrängten drei weitere Sicherungen seine letzte Kopie | behoben (`CloudSaveBackup.needed`): Die neueste Kopie jedes Ordners bleibt, wie alt sie auch ist |
| B12 | niedrig | Zwei Regeln für denselben Spielstand-Ordner: Was die erste brachte, machte ihn für die zweite voll | behoben (`SaveTransfer.fill`). Ob ein Spiel solche Regeln hat, ist nicht bekannt |
| C1 | mittel | Ein Weg, der nur ohne AVX läuft, wurde nie erreicht, wenn erst ein späterer Weg den unbekannten Befehl meldete | behoben (`Learned.withAVXBack(after:withoutAVX:)`), siehe unten |
| C2 | mittel | Pausen im Overlay zählten als Spielzeit und senkten die gelernte Bildgrenze | behoben (`FramePacing.rates`), siehe unten |
| C3 | mittel | Dieselben Pausen galten als „zu langsam“, der nächste Start hätte leichtere Einstellungen geschrieben | behoben mit C2. Noch nutzt kein ausgeliefertes Profil `whenSlow` |
| C4 | mittel | 120 FPS gewählt, der Fernseher zeigt 60: Ein ruhiges Spiel galt als zu langsam | behoben, seit C6 über die Regel dort |
| C5 | niedrig | Vor jedem Start las Nightforge das ganze Protokoll der letzten Sitzung als Text, bei 12 MB rund 0,7 s | behoben (`GameLog.session`): nur die eigenen Zeilen, 0,02 s |
| C6 | niedrig | An Bildschirmen mit 75, 100 oder 144 Hz galt ein Spiel, das sich selbst auf 60 begrenzt, als zu langsam | behoben (`SlowPlay.enough`): Wer 60 hält, ist nicht langsam |
| C7 | niedrig | Der Schalter für Updates merkte sich ein entferntes Spiel weiter und konnte nach dem Neuladen eine eigene Wahl einmal zurücksetzen | behoben (`SteamAutoUpdate.forget`) |
| C8 | niedrig | Startwerte und Gelerntes überleben das Entfernen eines Spiels | bleibt: Der Weg, der lief, gilt auch nach dem Neuladen |
| C9 | niedrig | Gelernte Abhilfen verfallen nie | bekannt aus `AUDIT-0.4-START.md`, Nr. 8. Bleibt für 0.4.0 |
| D1 | mittel | „Downloads“ am Knopf eines ladenden Spiels ging mit Pad und Tastatur, mit der Maus blieb er gesperrt | behoben (`PlayButton.takesClick`) |
| D2 | niedrig | Nach ○ im Downloads-Feld stand die Hervorhebung oben am Ring statt beim Spiel | behoben (`LibraryModel.closeDownloads`) |
| D3 | niedrig | In „Nightforge beenden?“ hieß ○ „Schließen“, führt aber zur Liste zurück | behoben: Die Leiste sagt „Zurück“ |
| D4 | niedrig | Beginnt ein Hilfsprogramm die Sitzung vor dem direkten Start eines Spiels ohne AVX, meldet Windows im Spiel AVX. Der Prozessor selbst sagt richtig nein | bleibt: Kein bekanntes Spiel fragt nur so (`ENTWURF-AVX.md`) |

### B1. Epic-Spielstände nach einem Umzug (hoch, behoben)

**Was geschah.** `legendary move` ändert den Ordner des Spiels, nicht den gemerkten Ordner der Spielstände. Speichert das Spiel in seinem eigenen
Ordner (`{InstallDir}`, bei 5 von 54 Epic-Spielen mit Cloud-Ständen), arbeitete jeder Abgleich danach am alten Ort: Neue Stände gingen nie hoch,
die aus der Cloud landeten, wo das Spiel nicht liest. Wer das Spiel später entfernte, las, die Stände in der Cloud blieben. Die neuen waren dort nie.

**Behebung.** Liegt der gemerkte Ordner in einem alten Ordner desselben Spiels, geht der neue mit `--save-path` mit, und legendary merkt ihn sich.
Belegt an der zerlegten `cli.py` von legendary 0.21.1 und mit `CloudSaveBackupTest`. Mit einem echten Konto ist es nicht gelaufen.

### B3. Übernahme beim Wechsel der Version (mittel, behoben)

Bei voller Platte oder einem Stand, der sich nicht lesen lässt, nimmt Nightforge die Kopie zurück. Der Wechsel stand trotzdem als gesehen da, und kein
Start sah noch einmal nach. Der alte Test sagte „the next start tries again“, rief aber nur die Kopie zweimal auf, nicht den Start. Jetzt zählt nur ein
Start, der alles übernommen hat. Die Stände der anderen Version waren nie in Gefahr.

### C1. AVX kommt zu früh zurück (mittel, behoben)

Der Rückweg aus `33bcb80f` schaltete AVX wieder ein, sobald alle Wege durch waren. Hatte erst der letzte Weg den unbekannten Befehl gemeldet, waren die
ersten nie ohne AVX dran, und jeder Druck auf „Spielen“ lief dieselbe Runde. Jetzt kommt AVX erst zurück, wenn jeder begonnene Weg auch ohne dran war.
`StartJourneyTest` spielt das nach: ohne Behebung 149 Leitern in acht Versuchen ohne Bild, mit ihr keine.

### C2. Pausen als Spielzeit (mittel, behoben)

Das Overlay hält das Spiel an, die Minute der Messung lief weiter. Zwei Pausen von je 5 s in sechs Minuten, und ein Spiel, das 60 hält, startete beim
nächsten Mal mit 40. Eine Sekunde oder mehr ohne Bild zählt jetzt nicht mehr als Spielzeit. Mehrere Pausen in derselben Minute kennt das Protokoll nur
als die längste. Der Abend vom 25.12. in God of War gilt unverändert ab Minute 42 als zu langsam.

## Für später

- **GOG:** gogdl löscht beim Hochladen in der Cloud auch, was auf dem Mac fehlt. Neu installiert, erster Start ohne Netz, eine Runde gespielt: Der
  nächste Abgleich kann ältere Stände in der Cloud entfernen. Aus der zerlegten `saves.py` gelesen, nicht ausprobiert. Es gehört zum Cloud-Konflikt
  (`AUDIT-0.4-DATEIEN.md`, Richtungsfrage 2), der nach 0.4.0 gebaut wird.
- **Spiel im Hintergrund:** Läuft ein Spiel nach ⌘Tab weiter und zeichnet kaum, könnte es als zu langsam gelten. In den Protokollen fand sich kein
  Beispiel. Vor dem ersten Profil mit `whenSlow` ansehen.

## Gelesen und in Ordnung

- **D3DMetal:** die Speicherregel für 8, 16, 24 und 64 GB durchgerechnet, nie über Metals Grenze. Ein Metal-Gerät holt das Modul erst nach Apples
  eigener Antwort, der Shader-Cache bleibt also. Bei Anti-Cheat kein Eingriff.
- **Bildschirme und Sitzung:** Start mit schlafendem oder gesperrtem Bildschirm, Beginn der Sitzung vor dem Fernseher, zwei Umzüge zugleich. Alle Wartezeiten enden.
- **Tongeräte aufräumen:** läuft nur ohne Spiel und nimmt nur die zwei gewachsenen Namen heraus.
- **Umzug, Entfernen, Sicherungen, Updater, `install.sh`, Signierskripte:** Kopie, Prüfung, Umbenennen, dann erst löschen; Rückweg bei jedem Abbruch.
- **Download-Gründe, Reihenfolge, Pausen, Update-Schalter:** Manifeste nur bei beendetem Steam und in einem Stück.
- **Startleiter, `LaunchHealth`, `SelfHeal`, `EndedAgain`, `EngineRollback`:** kein Kreis außer C1.
- **Update von 0.3.7 und zurück:** Alle neuen Felder sind optional, am Quelltext von 0.3.7 verglichen.
- **Protokoll und Problembericht:** keine Konten in neuen Zeilen; was den Mac verlässt, läuft durch `GameLog.outbound`.

## Nicht geprüft

- **Am Gerät:** A1 mit dem echten Receiver, eine echte Pause im Overlay mit folgendem Neustart, der Fernseher mal an, mal ab über mehrere Tage.
- **Mit echten Konten:** der Epic-Abgleich nach einem Umzug, der GOG-Abgleich mit Konflikt, die Rückkehr zu 0.3.7 mit echten Daten.
- **Laufwerke:** Abziehen während der Kopie, eine wirklich volle Platte.
- **Tests, die nur liefen:** Bei `EpicTest`, `GOGTest`, `ExternalDriveTest`, `MacVersionTest`, `CloudSavesTest`, `DownloadHintsTest`, `DownloadRateTest`,
  `GameWindowTest` und `GlassRulesTest` hat diesmal niemand ganz nachgelesen, ob sie prüfen, was sie behaupten.

## Nachtrag 27.12.: alles seit dem Schlussaudit

Ein unabhängiger Prüfer hat `33bcb80f..6e5265ac` gelesen (19 Code-Commits, 35 Dateien, dazu die neue Messzeile), ohne zu wissen, was wir erwarten. Kein schwerer Fund: kein Weg,
auf dem Spielstände oder Einstellungen überschrieben werden, kein neuer Absturz im Spielprozess, Anti-Cheat-Spiele bleiben unberührt. Jeder Fund ist am Code nachgelesen.

| Fund | Stand |
|---|---|
| **Kopie der Spielstände scheitert** (Platte voll) beim Wechsel zwischen Mac- und Windows-Version: Das Spiel startete leer, ohne ein Wort. Legte es dabei einen frischen Stand an, fragte später niemand mehr, weil der frische neuer ist. Die alten Stände lagen unberührt da. | Behoben: Ein Hinweis nennt es, und beim nächsten Start fragt Nightforge nach diesen Ordnern, egal welcher Stand neuer ist. `SaveTransferEdgeTest`, `freshSaveAfterAFailedCopy` |
| **Langsam-Regel zählte ein Spiel im Hintergrund** (etwa ein Bild je Sekunde) als langsames Spielen. | Behoben: Unter 3 Bildern je Sekunde spielt niemand, und eine Zeile über 120 s unterbricht die Minute am Stück. `StartingValuesTest`. Wirkt heute bei keinem Spiel, weil noch keines leichtere Stufen hat. |
| Dieselbe Regel markiert eine Sitzung auch, wenn nach der langsamen Minute vierzig gute kommen. | So gewollt (Heinzel 27.12.: „Eine Minute bei unter 15 fps reicht“): Die schwere Szene kommt wieder. Vor dem ersten Profil mit `whenSlow` prüfen, ob das Bauen von Shadern bei jedem Start darunterfällt. |
| **Karte der Leistungsanzeige** versprach im angehaltenen Spiel die ganze Anzeige, es kommt aber nur die FPS-Zeile. | Behoben, eigener Satz. `HUDSwitchTest` |
| **Messzeile:** In einem Spiel mit 30 Bildern galt jedes Bild als Hänger, die 40 Zeilen der Minute waren nach einer Sekunde weg. | Behoben: gemessen am üblichen Abstand der Minute davor. Nur mit dem Testschalter. |
| **Speicherbudget auf Macs mit 8 und 16 GB:** Seit `ddfd3020` nennt Nightforge Metals ganze Arbeitsmenge, egal was macOS und das Spiel selbst brauchen. Für God of War auf 16 GB gerechnet rund 20 GB Bedarf, der Mac würde stark auslagern. Mit 24 GB ist es gemessen und gut. | **Behoben** (Thomas 27.12. „Ja“): volle Menge ab 24 GB, darunter die Rechnung vom 25.12. (Mac minus macOS minus das Spiel selbst). Gegenüber 0.3.7 ist beides besser, dort nannte D3DMetal das Doppelte. |

### Nachtrag 27.12., 22:20: Speicherrechnung und Startwerte (`0423e6bf..552ab265`, frischer Prüfer)

| Fund | Schwere | Ergebnis |
|---|---|---|
| Das Limit des ersten Starts (30 auf Akku, 40 im Stromsparmodus) landete für immer in der `settings.ini` von God of War. | mittel | Behoben: Der Eintrag schreibt kein Limit mehr, Nightforge hält es bei jedem Start. |
| Unter 24 GB konnte das Budget an einer 256-MB-Stufe jede Sekunde springen. | mittel | Behoben: weniger sofort, mehr erst ab 512 MB, mit Test. |
| Die Uhr wurde vor dem letzten Zeitpunkt gelesen. | niedrig | Behoben, Reihenfolge getauscht. |
| 0.3.x zeigt God of War als getestet, sobald die Liste unterschrieben ist. | niedrig | Reihenfolge steht in `docs/TODO.md` („Profilliste vor dem Tag“). |

**Nachtrag 28.12.:** Der erste GitHub-Lauf über den ganzen Stand (macOS 26, englisch) war in 5 von 184 Reihen rot. Eine davon zeigte einen echten Fehler, `PadFocus.unregister` (siehe `docs/TODO.md`, Release
0.4.0), vier hingen am Test selbst. Lehre: Vor dem nächsten Release den Zweig früher auf GitHub laufen lassen (`gh workflow run ci.yml --ref`), der Mac hier hat macOS 27 und Deutsch.
