# Entwurf: Steams Abfragen mit dem Controller (0.4.0)

Stand 23.11.2026, Zweig `claude/steam-dialoge-pad-04` (von `claude/staging-035`). Nur gelesen: Code, Doku, die Steam-Protokolle
dieses Macs (nur Schrittnamen gezählt). Kein Spielstart, kein Steam-Fenster geöffnet.

Entscheidung 1 des Nutzers (22.11.): „Controller-only ist hart: alles muss einwandfrei mit dem Pad gehen, auch Steams Abfragen.“

## Kurzfassung

- Heute geht jede Steam-Abfrage mit dem Pad nur über den **Pad-Zeiger**: Touchpad (DualSense, DualShock 4) oder rechter
  Stick, R2 klickt. Das Klicken in Steams Fenster braucht macOS' Erlaubnis „Bedienungshilfen“, und die lässt sich nur mit
  Maus oder Trackpad erteilen. Ohne sie sagt der Vorhang „Antworten mit Maus oder Trackpad“.
- **Ⓐ und Ⓑ tun bei Steams Fragen nichts.** `pad-answer.exe` (G4) drückt nur in Fenstern des Spiels (Klasse `#32770`) und
  lässt Steams Prozesse ausdrücklich aus. Auf dem Vorhang ist Ⓑ nur der Ausweg „Hängt es?“ (`PadRules.back`, `curtain`).
- **Tippen geht nirgends mit dem Pad in Steams Fenstern** (Passwort, Steam-Guard-Code). Die Pad-Tastatur (G1) schreibt nur
  in Nightforges eigene Felder. Bei der Anmeldung bleibt der QR-Code mit dem Handy der Weg ohne Tastatur.
- Gebaut wurde in diesem Schritt **nichts**: Der einzige Weg ohne neue Oberfläche (Tasten in Steams Fenster, Weg B) hängt an
  einer Frage, die nur eine Probe mit echtem Steam-Dialog beantwortet. Alles andere braucht neue Oberfläche oder eine
  neue Erlaubnis-Frage. Siehe „Zur Wahl“ unten.
- **23.11.: Thomas hat die Punkte 1, 3 und 4 gewählt**, gebaut auf `claude/steam-pad-wahl-04`. Siehe Abschnitt 4
  („Entscheidung vom 23.11.2026“) und Abschnitt 6 (was für die Startoption belegt ist).

## 1. Welche Steam-Fenster vor dem Spieler auftauchen können

Belegt heißt: im Code behandelt, in einem Protokoll gesehen oder in einer Live-Runde notiert. Die Schrittnamen stammen aus
Steams `console_log.txt` („waiting for user response to …“). Gezählt auf diesem Mac: Windows-Steam `ShowInterstitials` 10,
`CreatingProcess` 10 (beide Routine, ohne Fenster); Steam für Mac zusätzlich `ShowGameArgs` 1. In der Doku: `ShowEula` 8,
`CloudSync` 2, `SynchronizingCloud` 1.

| # | Fenster | Steam | Wann | Beleg | Vorhang heute |
|---|---|---|---|---|---|
| S1 | Anmelden (Passwort und QR-Code) | beide | erster Start, abgelaufene Anmeldung | `LaunchPhase.signInInSteamWindow`, `.signInAgain`; `SteamQuestion.signIn` | „In Steams Fenster anmelden“, Hinweis auf den QR-Code |
| S2 | Steam Guard (Code aus Mail oder App) | beide | Anmeldung ohne Handy-Bestätigung | `docs/recherche/updates.md`, `docs/ENTWURF-ANMELDEN.md` | wie S1 |
| S3 | Lizenz (EULA) | beide | erster Start, bei 12 von 24 Spielen | `ShowEula`, `SteamLicence` (9.11.) | „Die Lizenz, nur einmal“, Zeiger-Leiste |
| S4 | Startoption wählen | beide | Spiele mit mehreren Startwegen (Drawful 2) | `ShowGameArgs`, Steam für Mac 22.11. | „Wie das Spiel starten soll“ |
| S5 | Cloud: Abgleich fehlgeschlagen („Unable to Sync“) | beide | Netz weg, Steam-Server | `CloudSync`; Valheim 22.11. 14:55 (`docs/AUDIT-LADESCREEN.md` C3) | „Welcher Spielstand zählt“ |
| S6 | Cloud: Spielstände widersprechen sich | beide | zwei Macs, Spiel lief woanders | `SynchronizingCloud`; `MacSteam.waitsInDialog` | wie S5 |
| S7 | Spiel läuft auf einem anderen Gerät (Sitzung übernehmen) | beide | zweites Gerät | `MacSteam.waitsInDialog` („another session to kick“); Schrittname nicht belegt | „Steam fragt etwas“ |
| S8 | Installieren (Ort und Laufwerk wählen) | beide | Demo ohne Lizenz, `steam://install/<id>` | `MacSteam.ask`, `docs/TODO.md` (Demo, nicht live geprüft) | kein Vorhang, Glas-Dialog davor |
| S9 | DLC- oder Store-Fenster über dem Spiel | Windows-Steam | Spielmenü öffnet Steam (Tomb Raider, 8.11.) | `reachWindowOverGame`, `PadPointerRules.handsFront` | kein Vorhang, das Fenster bekommt die Front |
| S10 | Offline-Hinweis (Steam braucht Verbindung) | beide | ohne Netz | `docs/ROADMAP.md` (Offline-Modus), nicht im Protokoll | „Steam fragt etwas“ |

Zum Vergleich, **keine Steam-Fenster**, aber auf demselben Weg zum Spiel:

| # | Fenster | Heute mit dem Pad |
|---|---|---|
| W1 | Frage des Spiels selbst (Treiberwarnung, Wukong) | Ⓐ Standardtaste, Ⓑ Abbrechen (`pad-answer.exe`, G4); sonst Hinweis auf den Zeiger |
| W2 | Unitys „Play!“-Fenster | drückt Nightforge selbst (`UnityDialog`) |
| W3 | macOS' eigene Fragen (Bedienungshilfen, Mitteilungen) | **gar nicht**: macOS nimmt keine erzeugten Eingaben an |

## 2. Was heute mit dem Pad geht

Gelesen in `InputRouter` (Ⓐ/Ⓑ), `PadRules.back`, `SteamLicence.answering`, `GameBackdrop.SteamQuestionFrame`, `PadPointer`, `pad-answer.c`.

| | Ⓐ | Ⓑ | Pad-Zeiger | Tippen |
|---|---|---|---|---|
| S1, S2 Anmelden | nichts | nichts | ja, mit Erlaubnis | **nein** (QR mit dem Handy geht) |
| S3 Lizenz | nichts | Ausweg „Hängt es?“, nicht „Ablehnen“ | ja, mit Erlaubnis; Leiste zeigt Touchpad bzw. Stick + R2 | – |
| S4–S7, S10 | nichts | wie S3 | ja, mit Erlaubnis; dieselbe Leiste | – |
| S8 Installieren | nichts | nichts | ja, mit Erlaubnis; Auswahllisten in Steam sind klein | – |
| S9 Fenster über dem Spiel | nichts | nichts | ja: das Fenster bekommt die Front, sobald ein Finger aufsetzt | – |

Die Leiste unten auf dem Vorhang gilt seit 0.3.5 für alle Fragen, nicht nur für die Lizenz (`LibraryModel.questionLook`). Die Lücke
aus `docs/ENTWURF-LADESCREEN-KONSOLE.md` §5 ist damit zu.

**Die eine harte Grenze:** Ohne „Bedienungshilfen“ kommt kein Klick des Zeigers in Steams Fenster an (`PadPointerAccess`). Die
Erlaubnis selbst ist eine macOS-Frage (W3) und nur mit Maus oder Trackpad zu erteilen. Für „Controller-only“ muss sie also
vorher eingeholt werden, sonst bleibt jede Steam-Frage eine Mausfrage.

## 3. Wege

**A · Pad-Zeiger überall (heute), Erlaubnis bei der Einrichtung.**
Funktioniert für jedes Fenster beider Steams, ohne Steam-Wissen. Fehlt: die Erlaubnis muss vorher da sein; Ⓐ/Ⓑ fühlen sich
nicht nach Konsole an; kleine Knöpfe am TV. Aufwand für den Erlaubnis-Schritt: S, braucht Oberfläche (Einrichtung, Konsolenmodus-Anfrage).

**B · Tasten statt Zeiger im Windows-Steam, innerhalb von Wine.**
`pad-answer.exe` bekommt einen zweiten Teil: Steht ein Steam-Fenster (steamwebhelper) vorn in der Wine-Sitzung, schickt es
per `SendInput` Enter (Ⓐ), Esc (Ⓑ) oder Tab/Umschalt-Tab (Steuerkreuz). Das läuft in Wine, also **ohne macOS-Erlaubnis**, wie G4 heute.
- Offen, nur mit einer Probe zu klären: Nehmen Steams Dialoge (CEF, React-Oberfläche) Enter, Esc und Tab an, und ist der Fokus
  sichtbar? **[Vermutung]**: ja, die Desktop-Oberfläche hat Tastatur-Navigation, belegt ist es hier nicht.
- Ⓑ = Esc schließt bei der Lizenz mit „Ablehnen“; der Start endet dann. Das ist die Antwort des Spielers, Nightforge antwortet nie
  selbst (Regel aus `SteamQuestion`).
- Nur Windows-Steam. Steam für Mac bräuchte dafür `CGEventPost` in ein fremdes Programm, also wieder die Erlaubnis (Weg C).
- Aufwand M; mingw-w64 ist auf diesem Mac da (`build.sh` baut `pad-answer.exe` selbst).

**C · Steam für Mac: Weg B geht dort grundsätzlich nicht.** Steam für Mac ist kein Wine-Programm. Seine Fenster gehören
„Steam Helper“ (`com.valvesoftware.steam.helper`, Chromium), einem gewöhnlichen Mac-Prozess (`MacSteam.helperBundleID`). Es gibt
keine Wine-Sitzung, in der ein Programm wie `pad-answer.exe` mit `SendInput` stehen könnte; Win32-Nachrichten erreichen es nicht.
Jeder Tastendruck von außen ist ein macOS-Ereignis, und macOS lässt ein Programm in fremde Apps nur mit der Erlaubnis
„Bedienungshilfen“ schreiben (dieselbe Prüfung wie für die Zeiger-Klicks: `CGPreflightPostEventAccess`, `PadPointerAccess`).
Was in Frage kommt, alles nur **mit** dieser Erlaubnis:

| Weg | Wie | Dafür | Dagegen |
|---|---|---|---|
| C1 · Taste an die App vorn | `CGEvent(keyboardEventSource:…)` mit Esc, Tab, Enter, `.post(tap: .cghidEventTap)`, wie heute die Klicks (`PadPointer.swift:282`). Vorher bekommt Steam Helper die Front (`MacSteam.comeForward`). | kleinster Bau, dasselbe Muster wie der Zeiger | geht an die App vorn: hat in dem Moment etwas anderes die Front, landet die Taste dort. Vor jedem Druck prüfen, dass Steam Helper vorn ist |
| C2 · Taste an einen Prozess | `CGEvent.postToPid(_:)` an Steam Helper | trifft nur Steam, auch wenn die Front kurz wechselt | Chromium nimmt Tasten oft nur im aktiven Fenster an **[Vermutung]**; Probe nötig |
| C3 · Knopf über die Bedienungshilfen-Schnittstelle | `AXUIElement`: Knopf im Fenster suchen und mit `AXPress` drücken | Ⓐ träfe den richtigen Knopf, nicht nur „Enter“ | Chromium gibt seinen Baum erst auf Anfrage frei (`AXManualAccessibility`); Knöpfe nur am Text erkennbar, und der ändert sich mit Sprache und Steam-Version. Viel Steam-Wissen, zerbrechlich |
| C4 · AppleScript „System Events“ | `keystroke` | – | braucht zusätzlich „Automation“, also eine zweite macOS-Frage. Nicht empfohlen |

Dazu der Weg ohne Fenster, wo es ihn schon gibt: Steam für Mac startet mit `-applaunch` die erste Startoption, ohne zu fragen
(`MacSteam.applaunch`). Die Lizenz geht dort nach dem Ja in derselben Sekunde weiter (`SteamLicence`, 5 von 5).

**Folgerung:** Für Steam für Mac ist die Erlaubnis aus Punkt 1 (Abschnitt 4) die Voraussetzung für alles. Mit ihr klickt der
Zeiger schon heute. C1 bringt zusätzlich Ⓑ = Esc und das Steuerkreuz = Tab, ohne Zeiger. Sinnvoll erst, wenn Probe B im
Windows-Steam zeigt, dass Steams Dialoge Esc und Tab überhaupt annehmen: Beide Steams nutzen dieselbe Oberfläche (Chromium,
React), das Ergebnis gilt also wohl für beide **[Vermutung]**. Ohne die Erlaubnis bleibt bei Steam für Mac nur die Maus.

**D · Steams eigene Controller-Bedienung (Big Picture, Steam Input).** Dort sind alle Dialoge für das Pad gemacht. Dagegen:
Steam müsste das Pad sehen und reicht es dann doppelt an Spiele weiter; die PS-Taste wurde bewusst von Big Picture getrennt
(`docs/TODO.md`, SteamGuideButton); Big Picture übernimmt den Bildschirm. Nicht empfohlen.

**E · Fragen vermeiden oder in Nightforge stellen.**
- S4 Startoption: Nightforge fragt in seiner eigenen, pad-fähigen Auswahl und startet die gewählte Option direkt. Braucht
  Oberfläche (Board) und das Wissen, welche Optionen Steam kennt (appinfo `config/launch`).
- S5/S6 Cloud: Nightforge kann nie wählen, welcher Spielstand zählt (Regel). Es kann nur vorbeugen (Abgleich abwarten, wie
  `savingToCloud`) und die Frage gut sichtbar machen.
- S3 Lizenz: muss der Spieler in Steam beantworten. Nightforge sagt vorher an, dass sie kommt (`SteamLicence.stillOpen`).
- S1/S2 Anmelden: der QR-Code mit dem Handy als erster Vorschlag (`PhoneSignIn`), wie im Entwurf zum Ladebildschirm.

## 4. Zur Wahl (der Nutzer entscheidet, dann wird gebaut)

1. **Erlaubnis „Bedienungshilfen“ in die Konsolenmodus-Anfrage** (Entscheidung 3 des Nutzers): einmal mit Maus oder Trackpad,
   danach klickt der Pad-Zeiger überall. Ohne das bleibt „Controller-only“ bei Steams Fragen unerreichbar. *Braucht Oberfläche: Board.*
2. **Probe zu Weg B** (ohne Oberfläche, ohne Spielstart): ein Steam-Fenster mit Frage öffnen, z. B. `steam://install/<Demo>`
   oder die Startoption von Drawful 2, und von Hand `pad-answer.exe` mit Enter/Esc/Tab schicken. Wirkt es, wird B gebaut:
   Ⓐ/Ⓑ und Steuerkreuz bei Steams Fragen im Windows-Steam, die Leiste nennt dann Ⓐ und Ⓑ statt des Zeigers.
   *Braucht einen Neustart von Steam, also über den Koordinator.*
3. **Leiste ohne Erlaubnis:** statt „Mit Maus oder Trackpad antworten“ ein Satz, der sagt, was einmal nötig ist. *Text, als Vorher/Nachher zur Wahl:*
   - Vorher: „Antworten mit Maus oder Trackpad“
   - Nachher (Vorschlag): „Einmal mit der Maus erlauben, dann geht es mit dem Controller: Einstellungen › Controller“
4. **Startoption in Nightforge** (Weg E, S4): nur, wenn 2 nicht reicht. *Board.*
5. **Tippen in Steams Fenster** (S1/S2): die Pad-Tastatur könnte bei erteilter Erlaubnis in Steams Feld schreiben. Bis dahin der
   QR-Code. *Board, später.*

### Entscheidung vom 23.11.2026

Thomas hat auf der Wahlseite (Steam-Fragen am Controller) die Punkte **1, 3 und 4** gewählt. Punkt 2 (Probe zu Weg B) und
Punkt 5 (Tippen) bleiben offen. Gebaut auf `claude/steam-pad-wahl-04` (Basis `claude/staging-035`), Ziel 0.4.0:

1. **Erlaubnis bei der Konsolenmodus-Frage.** Nach Ⓐ auf „Konsolenmodus“ folgt ein zweites Glasblatt, „Auch in Steams Fenstern?“,
   nur wenn die Erlaubnis fehlt (`PadPointerAccess.state`, nur Preflight, keine Abfrage), der Pad-Zeiger an ist, das Blatt noch nie
   kam und kein Spiel startet oder läuft (`ConsoleMode.asksForAccess`). Es kommt 1,2 s nach dem ersten, wenn das Fenster im
   Vollbild steht. Ⓐ „Erlauben …“ geht denselben Weg wie Einstellungen › Controller (`PadPointerAccess.ask`: macOS' eigene Frage,
   sonst die Seite „Bedienungshilfen“). Ⓑ „Später“ und jedes Schließen merken sich die Antwort (`console.accessAsked`), es fragt
   nicht wieder. Die Zeile „Klicks in anderen Fenstern“ mit „Erlauben …“ unter Einstellungen › Controller gab es schon; sie bleibt.
2. **Leiste ohne Erlaubnis.** Hat der Spieler ein Pad in der Hand, ist der Zeiger an und fehlt nur die Erlaubnis, sagt die Leiste
   „Für den Controller einmal erlauben: Einstellungen › Controller“ (`SteamLicence.Answering.allowOnce`). Ohne Pad oder mit
   ausgeschaltetem Zeiger bleibt „Antworten mit Maus oder Trackpad“, mit Erlaubnis die Leiste wie bisher.
3. **Startoption auf der Spielseite.** Zuerst gebaut als Glasblatt „Wie soll es starten?“ vor dem Start. Die Belege
   (Abschnitt 6) zeigten aber: Bei den Spielen, die eine Wahl hätten (Wukong Benchmark, OxyRail, Project Zomboid, Valheim
   unter Windows), fragt Steam heute gar nicht, `-applaunch` nimmt still die erste Option. Das Blatt wäre eine neue Frage
   gewesen. **Entscheidung von Thomas am 23.11. um 19:37:** keine Frage vor dem Start. Ohne Wahl startet still die erste
   Option wie bisher. Auf der Spielseite steht die Zeile „Startoption <Name> · Ändern …“, nur wenn es eine Wahl gibt.
   „Ändern …“ öffnet ein Glasblatt mit einer Zeile je Option: Das Steuerkreuz wählt, Ⓐ übernimmt, Ⓑ geht zurück. Die Wahl
   gilt je Spiel und je Steam, und der nächste Start nimmt sie, ohne dass Steam fragt. Wählt man wieder Steams erste
   Option, ist nichts mehr gemerkt. Keine Wahl gibt es, wenn Nightforge den Start ohnehin lenkt (Programm in den Optionen,
   Profil mit Programm oder Argumenten, eine Option ohne Anti-Cheat) oder wenn weniger als zwei Optionen einen belegten Weg
   haben. Lizenz, Cloud und Anmeldung bleiben in Steams Fenster.

## 5. Live-Proben (über den Koordinator, nie ab 16:30)

- Probe B wie unter 4.2. Im Protokoll: Exit-Code von `pad-answer.exe`, ob der Fokus in Steams Fenster sichtbar wandert.
- Pad-Zeiger mit Erlaubnis bei S3 und S4: Trifft R2 auf dem TV die Knöpfe sicher? Wie groß sind sie aus 3 m?
- S7 (zweites Gerät): Schrittname im `console_log.txt` notieren, damit der Vorhang eine eigene Überschrift bekommen kann.
- S8: Erscheint Steams Installationsfenster vor Nightforge, und lässt sich die Laufwerksliste mit dem Zeiger öffnen?
- Steam für Mac, erst nach Probe B und nur mit erteilter Erlaubnis: dasselbe Installationsfenster (`steam://install/<Demo>`),
  Esc und Tab über C1. Schließt Esc es, ist C1 baubar.
- Startoption (Abschnitt 6), auf der Spielseite gewählt: Wukong Benchmark (Windows-Steam) mit „Compatibility Mode“, im `console_log.txt`
  kein `ShowLaunchOption`, im Prozess `-saferender`. OxyRail „Repair Launch“: `steam://launch/3907790/Option2`, ohne Frage.
- Steam für Mac, erste Option per `-applaunch` bei mehreren Optionen (Project Zomboid, `-safemode`): `console_log.txt` zeigt die
  Übergabe und kein `ShowLaunchOption`. Bis dahin ist dieser Teil für Steam für Mac nur aus dem vorhandenen Code übernommen.
- Drawful 2, nur als Probe: `steam://launch/442070/Option1` in Steam für Mac. Welches Programm startet (`mpLauncher.sh` oder
  `launch_megapicker`), und fragt Steam? Erst dann kann Nightforge Optionen anbieten, die sich einen Typ teilen.

## 6. Startoption ohne Steams Fenster: was belegt ist

Gelesen am 23.11.2026, nur lesend: `appinfo.vdf` beider Steams (Startoptionen von sieben Spielen), `console_log.txt` beider Steams
(Schrittnamen), `steamui.dylib` von Steam für Mac (Zeichenketten), dazu der vorhandene Code.

- **Steams Fenster heißt `ShowLaunchOption`, nicht `ShowGameArgs`.** In `steamui.dylib` steht die Liste der Startschritte
  (`ELaunchAppTask`): `… ShowGameArgs, ShowCDKey, …, ShowLaunchOption, ShowEula, …`. Das eine `ShowGameArgs` im Protokoll von Steam
  für Mac (22.11. 00:10) kam bei Valheim, das nur **eine** macOS-Option hat, nach `steam://run/892970//-screen-fullscreen%201`:
  Steam fragte, ob der Start diese Argumente mitgeben darf. `SteamQuestion` ordnete das als Startoption ein; jetzt
  `ShowLaunchOption` → „Wie das Spiel starten soll“, `ShowGameArgs` → „Steam fragt etwas“.
  **Folge für 0.3.4/0.3.5:** Der Vollbild-Schalter für Unity-Mac-Fassungen (`MacUnityScreen`, über `steam://run` mit Argumenten)
  löst bei Steam für Mac diese Rückfrage aus. Nicht in diesem Zweig geändert.
- **Erste Option:** `-applaunch` startet im Windows-Steam die erste Option ohne Frage, auch bei mehreren: Black Myth: Wukong
  Benchmark Tool hat zwei Windows-Optionen (Standard, `-saferender`), wurde 7-mal per `-applaunch` gestartet, `console_log.txt`
  hat kein `ShowLaunchOption` (nur `ShowInterstitials` und `CreatingProcess`, je 10). Für Steam für Mac ist das bisher nur im
  Code (`MacSteam.applaunch`, `docs/TODO.md` „Live prüfen“ offen), im Protokoll steht kein `-applaunch`.
- **Eindeutiger Typ:** `steam://launch/<id>/<Typ>` (Namen aus `ELaunchOptionType`: SafeMode … Option3, in `steamui.dylib`)
  startet die Option ohne Frage: Drawful 2, `Option2`, Steam für Mac, live am 8.11. Steam reicht dabei keine Argumente weiter.
- **Gleiches Programm, mehr Argumente:** Steam hängt die Argumente nach `-applaunch <id>` an die erste Option an
  (`SteamCatalog.antiCheatOffArguments`, 7 Days to Die `-forceeac off`; jedes Argument von Nightforge geht so). Eine Option mit
  demselben Programm und Arbeitsordner, deren Argumente mit denen der ersten beginnen, startet also als erste Option plus den Rest.
- **Kein belegter Weg** für eine Option mit anderem Programm, deren Typ `default`, `none`, leer oder mit einer anderen Option geteilt
  ist. In `steamui.dylib` gibt es keinen gemerkten Wert für die zuletzt gewählte Option (nur `autocloud/lastlaunch`), und die
  Auswahl nach Nummer (`nLaunchOption`, `Apps.RunGame`) gibt es nur innerhalb von Steams eigener Oberfläche. Im Windows-Steam
  ginge es über die LaunchOptions (`"…\X.exe" %command%`, `SteamProgram.route`), das braucht aber einen Neustart von Steam und gibt
  Steams Programm als Argument mit; dafür gibt es die Wahl „Programm“ in den Optionen. Solche Optionen stehen nicht zur Wahl;
  bleiben weniger als zwei, gibt es auf der Spielseite keine Wahl, und Steams erste Option startet wie bisher.
- **Keine Wahl** gibt es auch, wenn eine Option Bedingungen hat, die Nightforge nicht prüft (DLC, Prozessorarchitektur, VR): Ob
  Steam sie anbietet, ist dann nicht bekannt. Optionen nur für einen Beta-Zweig (Overwatch: elf Stück mit `BetaKey`) zählen nicht.

Was das für die Spiele auf diesem Mac heißt:

| Spiel | Optionen (für dieses System, ohne Beta) | Zur Wahl auf der Spielseite |
|---|---|---|
| Black Myth: Wukong Benchmark Tool | Standard; `-saferender` | beide (erste; erste + `-saferender`) |
| OxyRail | option1 Normal; option2 Repair | beide (erste; `Option2`) |
| Project Zomboid (Mac) | App; App `-safemode` | beide |
| Project Zomboid (Windows) | 64 Bit; `.bat`; 64 Bit `-safemode` | 64 Bit und `-safemode`, die `.bat` nicht |
| Drawful 2 (beide Steams) | Standalone (option2); zwei Megapicker (beide option1) | keine Wahl, Standalone wie bisher |
| 7 Days to Die, Rocket League | mit und ohne Anti-Cheat | keine Wahl, Nightforge nimmt die ohne |
| Valheim (Windows-Fassung) | Standard; option1 Vulkan (`-force-vulkan`) | beide (erste; `Option1`) |
| Overwatch, Valheim (Mac) | eine | keine Wahl |


**Offener Messpunkt (24.11.2026):** Eine Wahl über den Typ darf eine Option mit anderem Programm als Steams erstem starten; den
Grafikweg hat Nightforge aber für das erste gewählt. wine.log sagt es dann in einer Zeile („the chosen option starts X, not
Steam's first Y; the graphics way … was picked for Y“). Beim Messen auf diese Zeile achten: schwarzes Bild oder Absturz danach
heißt, der Weg passt nicht zur Option. Bringt ein Start eigene Argumente mit, geht er ohnehin nicht über den Typ (Audit SP2).
