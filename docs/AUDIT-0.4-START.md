# Audit 0.4: Startweg-Vorhersage und Selbstheilung

Stand 24.12.2026, Zweig `claude/audit-start-04` von `c882e556`. Gelesen: `LaunchHealth.swift`, `StartMoves.swift`, `StartConfirm.swift`,
die Start- und Endabschnitte in `LibraryModel.swift`, `tests/StartJourneyTest`, `tests/LaunchHealthTest` und die Startmitschrift
dieses Macs (`start-evidence.jsonl`: 227 Starts von 24 Spielen, 15.11. bis 24.12.). Kein Spiel, kein Wine und kein Nightforge wurde
dafür gestartet.

## Befunde

| Nr. | Priorität | Befund | Stand |
|---|---|---|---|
| 1 | hoch | Zwei kurze, selbst beendete Läufe nehmen einem bewährten Weg den Beleg, der dritte schickt das Spiel auf einen anderen Grafikweg | behoben für den Fall, den Nightforge erkennen kann |
| 2 | mittel | Ein nie bewährter erster Weg, der läuft, wird verlassen, wenn der Spieler früh über das Spielmenü geht | offen, Richtungsfrage 1 |
| 3 | mittel | Die Zeit im Ruhezustand zählt als Bildzeit; ein über den Ruhezustand verschwundenes Spiel zählt als kurzer Lauf | behoben beim Zusammenführen (`SleepWatch`), ein Lauf mit Deckel fehlt |
| 4 | mittel | Steht das Bild, weiß Nightforge es und sagt nichts; der Spieler muss selbst beenden | offen, Richtungsfrage 3 |
| 5 | niedrig | Ein Weg, den Nightforge wegen eines inzwischen behobenen Fehlers verlassen hat, kommt nie wieder an die Reihe | offen, Richtungsfrage 4 |
| 6 | niedrig | Ein DXVK-Grafikfehler im gemeinsamen Protokoll wird keinem Spiel zugeordnet | behoben beim Zusammenführen, Reihe `StarterWaitTest` |
| 7 | niedrig | Ändern sich die Dateien eines Spiels, zählt es als nie gestartet; der bewährte Grafikweg bleibt nicht vorn | offen, nach 0.4.0 |
| 8 | niedrig | Gelernte Abhilfen verfallen nie | offen, Richtungsfrage 4 |
| 9 | niedrig | Die DirectX-Liste fehlt draußen weiter: Die geladene `agw.json` ist vom 2.11. | offen, Thomas' Signatur |

### 1. Kurze, selbst beendete Läufe nehmen einem bewährten Weg den Beleg (hoch, behoben)

**Der Fall.** God of War Ragnarök war auf D3DMetal bewährt. Am 24.12. um 16:43 und 16:48 lief es 85 s und 58 s, mit Bild, und wurde
im Spiel selbst beendet. Die Mitschrift nennt beide Enden „ended shortly after its first picture“, das Protokoll nach dem zweiten
„its way isn't proven any more“. Der Start um 16:52 lief als unbekannter Weg (`known: false`) und wurde nach drei Minuten wieder bewährt.

**Wie es dazu kommt.** Ein Ende über das Menü des Spiels oder mit ⌘Q erreicht Nightforge nicht: Die Taste geht an das Spiel, kein
Vermerk entsteht. Die Wache nach den ersten Sekunden sieht nur, dass das Spiel weg ist und das Bild keine 60 s stand
(`LaunchHealth.watched` → `.brief`, `StartMoves.swift`). `LaunchHealth.endedBriefly` zählt das bei einem bewährten Weg einmal
(`.counted`) und nimmt beim zweiten Mal in Folge den Beleg (`.unconfirmed`). Beim dritten nimmt der nächste Start den nächsten Weg
der Leiter. Die Regel stammt vom 5.12. (GTFO: 14 s Bild, dann weg, ohne jede Spur) und war so gewollt; `tests/StartJourneyTest`
schloss „zweimal in Folge“ ausdrücklich aus seinem Gesetz aus.

**Was der Spieler merkt.** Bei einem Spiel mit einem einzigen Weg (God of War) nur mittelbar: Der nächste Start gilt als unbekannt,
Nightforge wartet wieder auf das Bild und urteilt über den Weg wie beim ersten Mal, und der Schutz vor einem Engine-Update, das
das Spiel bricht, zählt den Weg nicht mehr zu den guten (`EngineRollback.settle` nimmt nur bewährte Wege). Bei einem Spiel mit
mehreren Wegen startet es nach dem dritten kurzen Blick auf einem anderen Grafikweg. Läuft es dort drei Minuten, gilt dieser als
bewährt, auch wenn er der schlechtere ist.

**Wie oft.** In der Mitschrift stehen 136 Starts auf einem bewährten Weg. Sechs endeten „kurz nach dem ersten Bild“ (OxyRail,
Frostpunk, GTFO, dreimal God of War), keiner davon war ein Fehler des Wegs. Dreimal ging ein Beleg verloren: OxyRail am 21.12.
(die Dateien zeigten nach einem Update DirectX 12, Befund 7), der Wukong-Benchmark am 28.11. (aus der Mitschrift nicht zu klären)
und God of War am 24.12., zu Unrecht.

**Behoben.** Nightforge sieht das Ende nicht, aber die Hände. `HandsWatch` (`StartMoves.swift`) merkt sich bei jedem Blick der
Wachen, wann Taste, Maus oder Pad zuletzt benutzt wurden (`InputRouter.secondsSinceUse`, das Pad wird auch im Hintergrund gehört).
War der Spieler an den Bedienelementen, während das Bild stand, gilt ein kurzer Lauf höchstwahrscheinlich als sein eigenes Ende:
Ein bewährter Weg behält dann seinen Beleg bis zum vierten solchen Ende in Folge (`LaunchHealth.playersEnds`), statt bis zum zweiten.
Ohne Eingabe bleibt es bei zwei. Ein Absturzbericht, ein stehendes Bild und ein Grafikfehler zählen wie bisher sofort, ein Weg ohne
Beleg gewinnt nichts.

Das Protokoll sagt dann: „… ended 25 s after its picture, not quit through Nightforge – the player was at the controls, most likely
their own end: its proven way stays“.

**Was die Regel nicht kann.** Sie beweist nicht, dass der Spieler beendet hat. Ein Spiel, das von selbst geht, während jemand sein
Intro überspringt, sieht von außen gleich aus. Deshalb zählt so ein Lauf schwächer und nicht gar nicht: Ein Weg, den ein Update
wirklich bricht, wird weiter verlassen, nur drei Plays später (Gesetz „Ein bewiesener Weg, der kaputt ist, wird verlassen“). Der
erste Blick, der das Spiel nicht mehr sieht, nimmt die letzte Eingabe noch mit, weil sie der Befehl zum Beenden gewesen sein kann.
Wer in den bis zu fünf Sekunden nach einem Selbstende in Nightforge eine Taste drückt, entschuldigt es damit. Der Blick beim nächsten
Play desselben Spiels zählt nicht, denn da ist die letzte Eingabe der Druck auf Play.

**Tests.** `tests/LaunchHealthTest`: die Regel am gespeicherten Stand (zwei, drei, vier Enden in Folge, Lauf dazwischen, ohne Hände,
mit Absturzbericht, mit stehendem Bild, Weg ohne Beleg, Weg nach Rezeptwechsel, Spiel mit einem Weg), `earlyEnd` selbst und
`HandsWatch` (Druck auf Play vor dem Bild, ⌘Q ohne Taste davor, Eingabe nach dem Ende, Übergabe an einen Launcher).
`tests/StartJourneyTest`: Der Spieler, der über das Menü geht, ist in der gespielten Welt an den Bedienelementen; neues Gesetz
„ein, zwei, drei Mal früh über das Menü beendet: der Weg bleibt, wo er ist, und bewährt“.

**Live zu prüfen**, mit echten Händen (Thomas): God of War zweimal starten und je innerhalb einer Minute nach dem Bild über das
Spielmenü beenden. Erwartet: zweimal die Zeile oben, der dritte Start in der Mitschrift mit `known: true`.

### 2. Der erste Weg wird verlassen, obwohl er lief (mittel, offen)

Ein Weg ohne Beleg, der ein Bild zeigt und binnen einer Minute endet, gibt den nächsten Start an den nächsten Weg ab
(`LaunchHealth.earlyEnd`: `drew && !trusted` → `.nextStart`). Das fängt GTFO (5.12.: 14 s Bild, dann weg). Es trifft aber auch
den Spieler, der beim ersten Start die Sprache oder die Auflösung stellt, „Neustart nötig“ liest und über das Menü geht. Der
zweite Start läuft dann auf dem zweiten Weg. Endet auch der kurz, geht es zurück zum ersten; steht dort das Bild drei Minuten,
bleibt das Spiel für immer auf dem zweiten.

**Beleg.** In der Mitschrift stehen fünf solche Enden auf Wegen ohne Beleg, alle von Guardians of the Galaxy am 22.12. auf
D3DMetal, seinem einzigen lauffähigen Weg (45 bis 81 s, kurze Testläufe). Danach begann das Play dreimal wieder auf DXMT und
scheiterte dort sichtbar („Kein geeigneter D3D12 Adapter“), bevor D3DMetal wieder dran war. Für genau diesen Fall gibt es seit dem
22.12. eine Regel (`b2d81d09`): Nennt der Fehlstart eine Ursache, die andere Wege ausschließt, bleibt das Spiel nach einem kurzen
Blick, wo es gezeichnet hat. Ohne genannte Ursache wandert es weiter. Die Hände allein entscheiden hier nichts: GTFOs Ende sah
von außen genauso aus. Deshalb nichts geändert; Richtungsfrage 1.

### 3. Ruhezustand während der Wache (mittel, offen)

Die Wache misst mit der Wanduhr (`confirmOnceDrawing`: `Date().timeIntervalSince(startedAt)`, `pictureStood` bis zum letzten Blick).
Schläft der Mac mit laufendem Spiel, zählt die Schlafzeit nach dem Aufwachen als Laufzeit und als Bildzeit: Ein neues Spiel, zehn
Sekunden Bild, Deckel zu, Deckel auf, und der Weg gilt als bewährt (180 s gelaufen, Bild stand über 60 s), sofern das Bild sich
danach bewegt. Ist das Spiel beim Aufwachen weg, zählt der Lauf als „kurz nach dem Bild beendet“ gegen den Weg. Betroffen sind nur
die ersten drei Minuten eines Starts. Im Quelltext gibt es dafür nichts (`willSleep`, `didWake` kommen in der Wache nicht vor), in
der Mitschrift keinen Fall. Vorschlag: Liegt zwischen zwei Blicken deutlich mehr als ihr Abstand, wird die Lücke von Lauf- und
Bildzeit abgezogen, und ein Spiel, das am ersten Blick danach fehlt, wird nicht beurteilt. Vorher einmal ansehen, was wirklich
geschieht: ein Spiel ohne Beleg starten, 10 s nach dem Bild den Deckel schließen, nach fünf Minuten öffnen, Protokoll lesen.

### 4. Ein stehendes Bild bleibt unausgesprochen (mittel, offen)

`StillPicture` erkennt ein Bild, das steht, schreibt es ins Protokoll und zählt es gegen den Weg. „Nothing is ended and nothing is
said to the player“ (`confirmOnceDrawing`). Der Spieler sitzt vor Schwarz und muss wissen, wie er das Overlay ruft. Das ist die eine
Stelle, an der Nightforge weiß, dass er handeln muss, und schweigt. Richtungsfrage 3.

### 5. Ein verlassener Weg kommt nicht wieder (niedrig, offen)

REANIMAL begann am 21.12. auf D3DMetal (R1), stürzte dort ab und wurde auf `dxmt -dx11` bewährt. Die Ursache der Abstürze lag bei
Nightforge und ist seit dem 23.12. behoben (Register `gs`, `hide-steam-dock.dylib`); auf D3DMetal lief das Spiel danach zweimal gut
zwei Minuten mit 60 Bildern. Auf diesem Mac bleibt es trotzdem auf `dxmt -dx11`: Ein bewährter Weg steht über den Regeln, und
nichts lässt den ersten Weg der Regeln noch einmal antreten. Bei allen sieben Starts seit dem 22.12. steht `known: true` mit
`dxmt -dx11`. Betroffen ist nur, wer das Spiel vor der Behebung gestartet hat; neue Spieler beginnen auf D3DMetal. Zurück führt
nur ein Umweg: in den Spieloptionen einen Grafikweg von Hand wählen und sichern (das löscht den gelernten Stand), danach wieder
„Automatisch“. Richtungsfrage 4.

### 6. Grafikfehler im gemeinsamen Protokoll (niedrig, offen)

`GameLog.graphicsFailed(since:layer:)` liest für einen DXVK-Start alle Zeilen der Sitzung seit dem Start, nur ohne fremde Launcher.
`direct3D9Failed` filtert schon nach den Programmen des Spiels. Laufen zwei Spiele auf DXVK und das ältere meldet einen
Gerätefehler, wird das neue in seinen ersten Sekunden beendet (`survivesFirstSeconds`) und auf den nächsten Weg gesetzt. Sehr
selten: Ein Spiel, das so eine Zeile schreibt, wäre selbst beendet worden. `GameLog.swift` gehört nicht zu diesem Audit.

### 7. Geänderte Dateien: das Spiel zählt als nie gestartet (niedrig, offen)

Der gespeicherte Stand gilt für eine Liste von Wegen (`LaunchHealth.saved`). `byReports` baut frühere Listen nach (ohne Bericht,
ohne Wegregeln, ohne D3DMetal), aber immer aus denselben Merkmalen. Liest Nightforge die Dateien anders, nach einem Spiel-Update
oder einer neuen Analyse, und die neue Liste ist weder eine Verlängerung noch eine Umordnung der alten, beginnt das Spiel von vorn.
OxyRail am 21.12.: DirectX 12 kam dazu, der bewährte Weg `dxmt` hieß nun `dxmt -force-d3d11`, der Start galt als unbekannt und
lief. Besser wäre: Nennt die neue Liste den bewährten Grafikweg, steht er vorn. Für 0.4.0 geprüft: Die beiden Analyse-Änderungen
vom 23.12. lassen bei 25 von 26 installierten Spielen Merkmale und ersten Weg gleich. Beim 26. („Hold the door!“, nie gestartet)
ändern sich die Merkmale, der erste Weg nicht.

### 8. Gelernte Abhilfen verfallen nie (niedrig, offen)

Was die Diagnose einem Spiel beigebracht hat (`LearnedFixes`: DLLs, die draußen bleiben, Laufzeiten, AVX aus), bleibt, bis ein
Start ganz scheitert und der Spieler auf der Seite danach noch einmal von vorn beginnt (`beginAnew`). Eine Abhilfe für einen Fehler, den ein Engine-Update behoben hat, kostet weiter, was sie kostet
(`nvapi64` draußen nimmt DLSS mit). Richtungsfrage 4.

### 9. Die DirectX-Liste (niedrig, offen, Thomas)

Die Angaben von PCGamingWiki erreichen die App nur über `agw.json`: online, signiert, nicht im Programm (`AGWStore`). In
`profiles/pcgw.json` stehen sie seit dem 9.11. (2.396 Spiele), in `agw.json` auf `main` nicht (Stand 2.11.). Der nächtliche Lauf
schreibt sie nur hinein, wenn die Abfrage von AppleGamingWiki gelingt (`profiles.yml`, Schritt mit `continue-on-error`). Der
Bot-Vorschlag vom 23.12. (`7a14739a`) änderte nur `profiles.json`, der vom 24.12. (PR 40, `6c1f5bcf`) enthält `agw.json`,
`pcgw.json` und `profiles.json`. Die Kopie, die Nightforge auf diesem Mac am 24.12. um 17:32 geladen hat, trägt weiter den Stand
vom 2.11. und keinen Schlüssel `directX`. Ohne Live-Lauf schließen lässt sich daran nichts außer durch Thomas' Signatur unter
PR 40. Danach prüfen: `agw.json` auf `main` hat `directX`. Bis dahin greift die Ausnahme in R2b (`pcgwDirectXNot`) bei keinem
Spieler: Ein Spiel, das laut Wiki nur DirectX 12 kann, beginnt auf DXMT und wechselt erst nach dem Fehlstart.

## Wie ein Lauf endet und was das für den Weg heißt

| Ende | Vermerk | Bewährter Weg | Weg ohne Beleg |
|---|---|---|---|
| „Spiel beenden“, „Neu starten“ im Overlay, Pad-Neustart am Vorhang | `playerQuit` | Bild stand 60 s: bestätigt; kürzer: nichts | ebenso |
| „Spiel beenden“ auf die Frage „startet nicht?“ | `playerQuit` und `saidNotStarting` | einmal gezählt, zweites Mal in Folge: Beleg weg | arbeitet das Spiel noch: einmal vermerkt; sonst nächster Weg |
| „Zurück zu Nightforge“ am Vorhang | `leftForNightforge` | nichts | nichts, auch nicht aus Steams Protokoll |
| Menü des Spiels, ⌘Q, Bild unter 60 s | keiner | mit Eingaben: bis zum vierten in Folge nichts (neu); ohne: bis zum zweiten | nächster Start nimmt den nächsten Weg (Befund 2) |
| Menü des Spiels, ⌘Q, Bild über 60 s | keiner | Zählung beginnt neu | nichts gelernt; bewährt erst, wenn Bilder gezählt wurden (DXMT, DXVK) oder nach 180 s |
| Fenster des Spiels vor dem Bild geschlossen (Unity, eigener Launcher) | `endedAtOwnQuestion` | nichts | nichts, außer die Diagnose sah einen Fehler |
| Absturz mit Bericht nach dem Bild | `CrashSigns` | Beleg sofort weg | nächster Start, nächster Weg |
| Absturz ohne Bericht, Bild unter 60 s | keiner | wie Menü ohne oder mit Eingaben | nächster Start, nächster Weg |
| Stehendes Bild | `StillPicture` | Beleg weg (beim Beenden über Nightforge: beim zweiten Mal) | nächster Start, nächster Weg |
| Ende ohne Bild in den ersten Sekunden | keiner | einmal still neu gestartet, zweites Mal: Beleg weg | Diagnose, Abhilfe oder nächster Weg im selben Play |
| Grafikfehler von DXVK | Protokoll | sofort nächster Weg | sofort nächster Weg |
| Ruhezustand | keiner | Befund 3 | Befund 3 |
| Strom weg, Nightforge beendet oder abgestürzt | Start bleibt offen | nichts (`review` nur für Wege ohne Beleg) | Steams Protokoll beim nächsten Play; ohne beendete Sitzung darin: nichts |
| Bildschirmwechsel | keiner | nichts: `StillPicture` urteilt nur, wenn das Spiel seinen Bildschirm füllt | ebenso; der nächste Start beginnt eine frische Wine-Sitzung |
| Steam startet neu | keiner | nichts: ohne „removed“ in Steams Protokoll keine Sitzung | ebenso |
| Nächstes Play desselben Spiels, während die Wache noch läuft | `endStartWatch` | der alte Start wird einmal beurteilt, mit dem, was gesehen wurde | ebenso |

## Die Selbstheilung, fünf Fragen

- **Im Kreis laufen?** Innerhalb eines Plays nicht: Jeder Weg hat einen Start (`LaunchHealth.within`), derselbe Weg höchstens
  `NextStart.againLimit` weitere, ein bewährter einen stillen zweiten. `StartJourneyTest.bounded` prüft das über alle gespielten
  Welten. Über mehrere Plays wandert ein Spiel, das auf jedem Weg kurz nach dem Bild endet, mit Absicht reihum.
- **Einen guten Weg überschreiben?** Ja, an drei Stellen: Befund 1 (behoben), Befund 2, Befund 7. Umgekehrt hält sich ein
  zweitbester Weg, wenn er einmal bewährt ist (Befund 5). Ein auf einem Mac getestetes Profil steht mit Absicht über einem
  bewährten Weg.
- **Eine Wahl des Spielers überschreiben?** Nein. Mit einem Grafikweg von Hand gibt es keine Leiter (`automatic` ist falsch), und
  jede Änderung am Stand hängt an ihr. Umgekehrt löscht jedes Sichern der Spieloptionen mit einem Weg von Hand den gelernten Stand
  (`GameOptionsSheet.save`): Zurück auf „Automatisch“ beginnt das Spiel von vorn. Gewollt, Richtungsfrage 2.
- **Veralten nach einem Update?** Engine: abgedeckt (`EngineRollback.needsWatch`, Rezeptvergleich `LaunchHealth.holds`). Spiel:
  Befund 7. macOS: Nichts merkt es sich; ein Weg, der danach bricht, fällt nur durch die allgemeinen Regeln auf. Nightforge selbst:
  Befunde 5 und 8, was einmal gelernt ist, bleibt.
- **Zwei Spiele gleichzeitig?** Der Stand ist je Spiel geführt, die Wachen auch. Gemeinsam sind die Wine-Sitzung und ihr Protokoll:
  Befund 6. Die Sitzung selbst wird für ein zweites Spiel nicht umgebaut, solange ein Windows-Spiel läuft (msync, D3DMetal,
  Retina-Modus: `anyRunning(.windows)`).

## Meldungen

Ein Start, der ohne Bild endet, hat in jedem Zweig ein Wort am Vorhang (`LaunchRepair`): „Noch ein Versuch …“, „Wird eingerichtet …“,
„Das hat nicht geklappt.“, danach die Seite mit dem, was versucht wurde. Still bleibt Nightforge an vier Stellen:

1. **Ende kurz nach dem Bild**, auch mit Absturzbericht: Das Spiel ist weg, die Bibliothek ist da, kein Wort. Der nächste Start
   nimmt von selbst den nächsten Weg. Der Spieler muss nur wissen, dass ein zweiter Druck auf Play lohnt.
2. **Stehendes Bild** (Befund 4): Hier muss er handeln und erfährt es nicht.
3. **Erstes frühes Ende eines bewährten Wegs** bei einem Spiel mit eigenem Launcher oder Anti-Cheat: kein stiller zweiter Start,
   kein Wort. Beim zweiten Mal spricht der Vorhang.
4. **Ende ohne Bild nach den ersten Sekunden auf einem bewährten Weg**: nur das Protokoll.

Neue Texte sind neue Funktion und fremde Dateien (`Strings.swift`): nichts geändert, Richtungsfrage 3.

## Vorhersage: was offen bleibt

Aus „Erster Weg aus den Dateien“ (`docs/ENTWURF-SMARTER-START.md`, Abschnitt 12) lässt sich ohne Live-Lauf nichts weiter schließen.
R2b ruht auf zwei Spielen, R7 hat eines mit Lauf, Unity vor 5.5 braucht ein Spiel, das hier nicht installiert ist. Die
DirectX-Liste: Befund 9. Neu aus der Mitschrift:

- **Vier installierte Spiele laufen und gelten nicht als bewährt:** Hydroneer (9 Starts), Dishonored (4), Batman (4), Alan Wake
  (3). Fast alle ihre Läufe waren Spieletests, und die lernen mit Absicht nichts (`playerQuitEnds`: `guard !GameTest.active`).
  Ein normales Play von gut drei Minuten belegt jeden dieser Wege.
- Guardians of the Galaxy, Frostpunk und GTFO stehen in der Mitschrift, sind aber nicht mehr installiert.
- Metal Gear Solid V lief am 24.12. auf DXMT (`worked`), Kingdom Come: Deliverance am 24.12. ebenso. Das sind Belege für die Messung,
  keine neuen blinden Treffer: Nur für Kingdom Come stand eine Vorhersage vorher fest.

## Starts, die am meisten verraten

Nur installierte Spiele. „Normales Play“ heißt: kein Spieletest, sonst lernt Nightforge nichts und die Mitschrift zeigt nur
„quit by the player“. D3DMetal und WineD3D zählen keine Bilder: Der Weg gilt dort erst nach 180 s Laufzeit mit Bild als bewährt.
Die Nummern 5 und 6 prüfen die neue Regel und brauchen diesen Zweig im Testbau.

| Nr. | Spiel | Vorhersage | Im Protokoll und in der Mitschrift | Ohne Thomas? |
|---|---|---|---|---|
| 1 | **Palworld** (Unreal 5.1, nie gestartet), normales Play, 200 s | D3DMetal nach R1, eingetragen am 23.12. | Planzeile nennt R1 und `d3dmetal`; Zeit bis zum Bild; `worked`. Bei Fehlstart: Diagnosezeilen und welcher Weg folgt. Läuft es erst auf `dxmt -dx11`, hat R7 sein zweites Spiel | nur, wenn Steams Lizenzfenster schon angenommen ist |
| 2 | **Hydroneer** (Unreal 4.26), normales Play, 200 s | `worked d3dmetal` | Neun Starts mit Bild, nie bewährt. Danach muss der nächste Start `known: true` tragen | ja |
| 3 | **REANIMAL**, vorher in den Spieloptionen einen Grafikweg von Hand sichern und wieder „Automatisch“ (löscht den gelernten Stand), dann normales Play, 200 s | beginnt auf D3DMetal (R1), `worked d3dmetal` | Befund 5: Hält die Behebung vom 23.12. in einem normalen Start? Im Protokoll „a signal came, and the thread kept macOS's block“, kein Absturzbericht. Endet es doch, zeigt die Mitschrift, ob es von selbst zu `dxmt -dx11` zurückfindet | ja |
| 4 | **Dishonored** (oder Alan Wake, Batman), normales Play, 200 s | `worked wined3d` | WineD3D schreibt keine Bildzeilen: Der Beleg kommt mit der 180. Sekunde, nicht früher. Steht dort nach 200 s kein `worked`, fehlt der Wache etwas | ja |
| 5 | **OxyRail** (bewährt), 20 bis 40 s nach dem Bild von außen beenden, ohne Eingabe und nicht über Nightforge | „… not quit through Nightforge – once: its proven way stays“ | Gegenprobe zur neuen Regel. Steht dort „the player was at the controls“, zählen auch Eingaben eines Skripts als Hände: bitte melden. Danach ein Lauf mit 60 s Bild, damit die Zählung wieder bei null steht | ja |
| 6 | **God of War Ragnarök**: zweimal starten, je binnen einer Minute nach dem Bild über das Spielmenü beenden | zweimal „… the player was at the controls, most likely their own end: its proven way stays“ | Der dritte Start trägt `known: true`. Vorher muss der Weg bewährt sein (ein Lauf von drei Minuten) | nein, braucht echte Hände am Pad |
| 7 | **ASTRONEER** (Unreal 4.27), normales Play, 200 s | D3DMetal nach R1, eingetragen am 22.12. | Dritter blinder Punkt für R1. Am 22.12. „called off before the game started“ | nein, erst Thomas' Klick in Steams Lizenzfenster |
| 8 | **Just Cause 4** auf DXMT, mit Blick ins Bild | fehlende Flächen dort, wo das Spiel Tessellation nutzt | DXMT 0.80 zeichnet im Selbsttest keine Tessellation, das Spiel bringt 7 Hull- und 29 Domain-Shader mit. Der Start gilt als bewährt, das sagt über das Bild nichts | mit einem Bildschirmfoto, sonst braucht es Augen |

Nicht in der Liste: Anno 2070 und Die Siedler 7 (Vorhersagen vom 23.12.) brauchen Thomas' Anmeldung bei Ubisoft Connect. „Hold
the door!“ (Unity 5.6, Vorhersage `dxmt`, 23.12.) ist ein VR-Spiel und braucht die Brille. Nach jedem Start in
`tests/StartGuessTest/fixtures/blind.json` nur `works`, `fails` und `proof` füllen, `predicted` nie.

## Richtungsfragen

1. **Soll ein kurzer Lauf mit Bild auch einem Weg ohne Beleg einmal verziehen werden**, wenn der Spieler an den Bedienelementen
   war (Befund 2)? Dafür: „Einstellung, Neustart“ beim ersten Start wechselt nicht mehr den Grafikweg. Dagegen: Ein Spiel wie GTFO
   braucht dann zwei Starts statt einem, bis es weiterzieht.
2. **Soll ein kurzer Lauf mit Eingaben einem bewährten Weg gar nicht mehr angerechnet werden**, statt erst beim vierten in Folge?
   Dann wird ein Weg, den ein Update still bricht, nicht mehr von selbst verlassen, solange jemand Tasten drückt. Und: Soll der
   gelernte Stand einen Abstecher auf einen Grafikweg von Hand überleben?
3. **Soll Nightforge etwas sagen, wenn das Bild steht**, und nach einem Ende kurz nach dem Bild? Das wären neue Hinweise am Spiel
   und in der Bibliothek.
4. **Soll Gelerntes nach einem Nightforge- oder Engine-Update einmal neu geprüft werden?** Gelernte Abhilfen einmal ohne sie
   (Befund 8), und der erste Weg der Regeln einmal vor einem bewährten zweiten (Befund 5). Beides kostet im schlechten Fall einen
   Fehlstart, den der Spieler am Vorhang sieht.
5. **Womit unterscheidet Nightforge auf Dauer das eigene Ende vom Selbstende?** Die Hände sind ein Indiz. Sicherer wäre: Hat sich
   seit dem letzten guten Lauf nichts geändert (derselbe Engine-Bau, derselbe Spielstand, dasselbe macOS), sagt ein kurzer Lauf
   nichts über den Weg. Der Engine-Bau ist schon vermerkt (`EngineRollback`), Spielstand und macOS nicht.

## Entwurf zu Richtungsfrage 4: wann ein gelernter Weg neu antritt (25.12., nicht gebaut)

Anlass ist REANIMAL: gelernt `dxmt -dx11`, obwohl D3DMetal seit der Behebung vom 23.12. läuft.

**Heute, aus dem Quelltext.** Der gelernte Stand je Spiel (`LaunchHealth.State`: Leiter, Platz, bewährt, Rezept) steht über den
Regeln. Ändern neue Regeln oder Hinweise die Leiter, bleibt ein Spiel, das schon lief, auf seiner alten (`ranOn`). Neu bewertet
wird nur in vier Fällen: neuer Engine-Bau (`EngineRollback.needsWatch`, bei Fehlstart zurück auf den Bau davor), geändertes Rezept
(`LaunchHealth.holds`), vier kurze Enden in Folge (`doubt`), und von Hand (Grafikweg sichern und zurück auf „Automatisch“, oder
„von vorn“ nach einem Fehlstart). Keiner dieser Fälle bringt einen verlassenen Weg zurück. Warum ein Weg verlassen wurde, steht
nur im Beweisbuch (`start-evidence.jsonl`: Weg, Engine-Bau, Nightforge-Version, Grund), nicht im Stand. Ein auf einem Mac
getestetes Profil entscheidet den ersten Weg: REANIMAL hat in `profiles/mac.json` `graphics: dxmt`, mit der nächsten signierten
Liste beginnen dort also auch neue Spieler auf DXMT. Der gelernte Stand gilt, solange die Leiter dieselbe bleibt oder nur hinten
wächst (`LaunchHealth.saved`); jede andere Änderung der Leiter beginnt von vorn.

**Vorschlag.** Eine Behebung gibt einem verlassenen Weg genau einen neuen Start.

1. Auslöser ist eine Marke, die wir setzen, nicht eine Vermutung des Programms: eine kurze Liste „Behebungen“ in der signierten
   Profil-Liste, je Eintrag die Grafikebene, woran das alte Scheitern zu erkennen ist (Ende oder Absturzbericht kurz nach dem Bild,
   eine Regel der Diagnose) und ab welchem Bau sie gilt (Nightforge-Version oder Baustein). Beispiel: `gs-after-signal`,
   `d3dmetal`, „Ende binnen 60 s nach dem Bild“, ab 0.4.0.
2. Betroffen ist ein Spiel nur, wenn sein bewährter Weg nicht der erste seiner Leiter ist, im Beweisbuch ein Start auf einem Weg
   davor so endete, wie die Marke es beschreibt, mit einem Bau vor der Marke, der Weg nicht aus anderem Grund ausgeschlossen ist
   (`ruledOut`, etwa „braucht DirectX 12“) und die Marke für dieses Spiel noch nicht verbraucht ist.
3. Beim nächsten „Spielen“ bekommt der frühere Weg einen Probestart. Der bewährte Weg behält Platz und Beleg. Trägt die Probe
   (Bild und die übliche Wache), ist sie der neue bewährte Weg. Scheitert sie oder endet sie kurz nach dem Bild, startet Nightforge
   im selben „Spielen“ wieder auf dem bewährten Weg, am Vorhang steht dabei „Noch ein Versuch …“ wie heute. In beiden Fällen ist
   die Marke für das Spiel verbraucht.
4. Nie bei von Hand gewähltem Grafikweg, bei Cheat-Schutz oder eigenem Launcher (dort startet Nightforge nicht still neu), wenn
   ein Profil den Weg nennt, und nie im Spieletest.
5. Ein neuer Baustein allein ist keine Marke. Sonst bekäme nach jedem Update jedes Spiel mit einem verlassenen Weg einen
   Probestart, auch wenn der Weg aus gutem Grund verlassen wurde. Wer einen Baustein mit einer Behebung ausliefert, trägt die Marke
   dazu ein.
6. Für gelernte Abhilfen (Befund 8) dasselbe Muster: Die Marke nennt die Abhilfe, die sie überflüssig macht, ein Start ohne sie,
   bei Fehlstart kommt sie zurück.

**Kosten.** Im schlechten Fall ein Fehlstart je Spiel und Marke, den der Spieler am Vorhang sieht. **Was es am Lernen ändert:**
ein neues Feld im Stand (verbrauchte Marken), ein neuer Zweig vor der Wahl des ersten Wegs, und das Beweisbuch entscheidet zum
ersten Mal mit über den Weg des eigenen Spiels. Deshalb nicht gebaut.

**Ohne das Lernen zu ändern, für REANIMAL:** Das Profil in `profiles/mac.json` nennt `dxmt` und gilt mit der nächsten signierten
Liste für alle, die REANIMAL dann zum ersten Mal starten. Soll D3DMetal ihr erster Weg sein, muss der Eintrag vorher auf
`d3dmetal` (oder `graphics` weg, dann gilt R1), sobald D3DMetal dort länger als die zweimal zwei Minuten vom 23.12. gezeigt ist.
Einem Mac, der `dxmt -dx11` auf der Leiter von R1 gelernt hat, hilft das nicht: Die Leiter bleibt dieselbe, also bleibt der Stand
(`LaunchHealth.saved`). Dort hilft nur der Probestart oder der Umweg von Hand.

**Zu entscheiden (Thomas):** ob überhaupt; Marken von Hand oder jeder neue Baustein als Marke; ob der Vorhang den Probestart mit
einer eigenen Zeile nennt.

## Geprüft und in Ordnung

- Eine Wahl des Spielers (Grafikweg von Hand) wird von der Selbstheilung nie geändert.
- Kein endloser Lauf innerhalb eines Plays; jeder Start in der Mitschrift bekommt genau ein Ende (`tests/StartEndTest`).
- Ein Ende über Nightforge zählt nie gegen den Weg, auch nicht später aus Steams Protokoll.
- „Zurück zu Nightforge“ am Vorhang wird in keiner Richtung gewertet.
- Absturzbericht und stehendes Bild gehen jeder Entschuldigung vor: mit Eingaben wie ohne.
- Spiele mit Anti-Cheat wechseln ihren Weg nie von selbst (`locked`), die neue Regel ändert daran nichts.
- Ein Engine-Update lässt den nächsten Start wieder beobachten; ein anderes Rezept nimmt dem Weg den Beleg, nicht den Platz.
- Bildschirmwechsel, Steam-Neustart und Stromausfall führen zu keinem Urteil über den Weg.
- Der Stand ist je Spiel geführt; zwei Spiele kommen sich dort nicht in die Quere.
- Ein zweites Spiel baut die laufende Wine-Sitzung nicht um: Mit einem laufenden Windows-Spiel bleibt `msyncWanted` leer
  („a game joining one that runs takes it as it is“), D3DMetal-Tausch und Retina-Modus fragen `anyRunning(.windows)`.
- Kein Hinweis und kein Abzeichen in der Oberfläche hängt am Beleg: Verliert ein Weg ihn, ändert sich für den Spieler kein Text.

## Gelaufene Testreihen

Über die Bau-Schlange, alle grün (24.12., 17:39 und 17:42): `LaunchHealthTest`, `StartJourneyTest`, `StartRulesTest`,
`StartGuessTest`, `StartEndTest`, `LaunchEdgeTest`. Die ganze Kette lief nicht. Live geprüft ist nichts davon.
