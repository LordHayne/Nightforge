# Entwurf: Smarter Start (0.4)

Stand 13.12.2026, Zweig `claude/smarter-start-plan-04` auf `heinzel/testbau-04` (2996aea6). Baut auf
[ENTWURF-STARTREZEPT.md](ENTWURF-STARTREZEPT.md) auf: Startrezept, Diagnose-Tabelle, Kreislauf und Sortenlernen sind dort
beschrieben und gebaut (Stufen 1–4). Messwerkzeug: `tests/StartGuessTest/` (läuft in der Kette mit). Zeilenangaben gelten für
2996aea6.

Ziel (Auftrag vom 13.12.): Ein neu installiertes Spiel startet ohne Profil und ohne Einstellung des Spielers. Nightforge findet den
Weg selbst und zeigt, was gerade passiert. Das hat in 0.4 Vorrang vor neuen Funktionen.

## 0. Kurz

1. Den Weg bestimmen vor dem ersten Start die Dateien des Spiels, über allgemeine Regeln „Merkmal → Weg“. Die Regeln kommen
   als Daten über die signierte Profil-Liste. Nightforge startet dabei nie selbst ein Spiel.
2. Jede Regel wird vorher an `tests/StartGuessTest` gemessen. Heute wählen die Dateien bei 14 von 22 belegten Spielen den
   richtigen ersten Weg (64 %). „Immer WineD3D“, wie CrossOvers Auto ohne Datenbank-Eintrag, trifft 5 von 22. Drei neue Regeln
   heben die Quote auf 19 von 22, mit der DirectX-Angabe von PCGamingWiki auf 20 von 22.
3. Ein Start zählt erst als gelungen, wenn das Bild eine Weile steht und seit dem Start kein Absturzbericht liegt. Das gilt auch,
   wenn der Spieler danach selbst beendet (Dead Island 2).
4. Die Diagnose bestimmt den nächsten Weg. Fehlt der genannte Weg auf der Leiter, kommt er dazu, statt dass still der nächste
   startet (Far Cry 3). Gezählt wird nur, was die Prozesse des Spiels melden.
5. Der Vorhang bleibt von Play bis zum Spielbild und zählt beim Wegewechsel mit, ohne Technik-Namen. Bei Anti-Cheat wechselt
   nichts von selbst, und Nightforge sagt das vor dem Start.

## 1. Grundsätze

- **Kein Start ohne den Spieler.** Kein Probelauf, auch nicht nach dem Download. Das ersetzt Stufe 5 und Abschnitt 2.5,
  Punkt 2 in ENTWURF-STARTREZEPT.md. Die Rettung nach einem Fehlstart bleibt als Netz: innerhalb des Plays, das der Spieler
  gedrückt hat, oder bei seinem nächsten.
- **Reihenfolge der Entscheidung**, stärkste zuerst:
  1. auf einem Mac getestetes Profil
  2. auf diesem Mac belegter Weg
  3. Datei-Regeln
  4. Berichte (Highball, AppleGamingWiki, PCGamingWiki)
  5. Sortenlernen
  6. Vorgabe

  Heute stehen die Berichte vor den Dateien: `LibraryModel.swift:6732-6735`, `LaunchHealth.swift:142-143`. Die Messung spricht
  dagegen (2.2).
- **Regeln sind Daten:** Bedingungen über die Felder von `GameKind` (Engine und Version, APIs, Bits, Middleware, Starter,
  Anti-Cheat), dazu ein Weg. Sie kommen über `profiles.json` (signiert) wie die Profile. Beim Spieler gibt es keine KI und keine
  Telemetrie, und nichts verlässt den Mac.
- **Hürde für eine Regel:** Mindestens zwei belegte Spiele sprechen für sie, im Messsatz widerspricht ihr nichts, und die Quote
  sinkt nicht. Der Test hält die Quote fest.

## 2. Die erste gemessene Quote

### 2.1 Was gemessen wird

- `tests/StartGuessTest/fixtures/games.json` enthält 24 Spiele, je mit `GameKind` und den belegten Wegen, ohne persönliche Pfade.
  Als Beleg gelten nur die Läuft-Liste (`docs/laeuft/`), `docs/KOMPATIBILITAET-0.4.md` und die Live-Runden. „Proven“ oder „has
  worked on this Mac“ allein zählt nicht.
- **Satz A, 13 Spiele:** das `GameKind`, das Nightforge beim Start auf dem Test-Mac aus den Dateien las (`kind` in
  start-evidence). **Satz B, 9 Spiele:** Merkmale aus den Startplan-Zeilen und der Doku nachgebaut, also weniger sicher.
- Das Laufwerk „Games“ war nicht eingehängt. Auf der internen Platte liegen nur zwei Steam-Spiele ohne Beleg.
- **Gezählt wird der erste Weg.** Er kommt aus dem echten Code (`LaunchHealth.attempts`), unter winecx ohne Vulkan-Schicht und
  ohne KosmicKrisp, ohne Profil, Berichte und Gelerntes zum Spiel.
  - Treffer: der Weg ist belegt.
  - Fehlgriff: der Weg ist als gescheitert belegt.
  - Unbelegt: der Weg wurde nie probiert. Das zählt nicht als Treffer.
  - Verglichen werden Ebene und DX11-Schalter. Das `-dx12` von It Takes Two gehört zum Rezept.
- Nicht gezählt, aber gezeigt: Far Cry 3 (kein belegter Weg) und Counter-Strike 2 (Anti-Cheat).

### 2.2 Ergebnis (13.12.2026)

„Versuche bis Bild“: die Summe über die 22 Spiele, wie viele Wege bis zum ersten belegten zu starten wären (eine Obergrenze).

| Wahl | Treffer | Fehlgriff | unbelegt | Versuche bis Bild |
|---|---|---|---|---|
| Messlatte „immer WineD3D“ (CrossOver Auto ohne Eintrag) | 5/22 (23 %) | 0 | 17 | 17 Spiele ohne Weg |
| Messlatte „immer DXMT“ (`Engine.defaultGraphics`) | 9/22 (41 %) | 7 | 6 | 13 Spiele ohne Weg |
| vor den Dateien (`filesDecide: false`, bis 11.11.) | 13/22 (59 %) | 6 | 3 | 40 |
| **heute: nur Dateien** | **14/22 (64 %)** | 5 | 3 | 35 |
| heute, Satz A / Satz B | 8/13 / 6/9 | 2 / 3 | 3 / 0 | 21 / 14 |
| heute: Dateien + Berichte | 14/22 (64 %) | 5 | 3 | 33 |
| heute: Dateien + Sortenlernen | 12/22 (55 %) | 5 | 5 | 32 |
| Sortenlernen nur bei gleicher Engine-Version (R6) | 16/22 (73 %) | 4 | 2 | 31 |
| **R1 + R2 + R3 (nur Dateien)** | **19/22 (86 %)** | 2 | 1 | 25 |
| **R1 + R2b + R3** | **20/22 (91 %)** | 1 | 1 | 24 |
| R1 + R2b + R3, Berichte davor (wie heute) | 15/22 (68 %) | 5 | 2 | 31 |
| R1 + R2b + R3 + R4 | 21/22 (95 %) | 0 | 1 | 23 |
| **0.4 wie gebaut (Paket 3): `way-rules.json` + R5 + R6** | **20/22 (91 %)** | 1 | 1 | 24 |

Seit Paket 3 misst `tests/StartGuessTest` mit der echten `profiles/way-rules.json` und dem Weg der App (`LaunchHealth.decide`,
`LaunchHealth.sorted`). Gehalten: bis 0.3.8 nur Dateien 14, Regeln ohne PCGamingWiki-Angabe 19, Regeln 20, die ganze App 20,
die eingebauten Regeln 20. Jede Regel der Liste braucht dort zwei belegte Spiele für sich und keines gegen sich, und sie darf die
Quote nicht senken.

**Nachmessung 14.12.2026 (`claude/quote-40-04`, berichtigt auf `claude/nachschub-04`):** Gunman Contracts (Unity 6, DX11 und DX12;
erster Weg `dxmt -force-d3d11`, am 6.12. mit Bild bestätigt und ein zweiter Start auf demselben Weg; Beleg: Evidenz und
Protokoll dieses Macs, nicht die Läuft-Liste) hätte die Quote auf 21/23 gebracht, ein Treffer über den üblichen Weg, keine Regel
beteiligt. Der Beleg stammt aber von vor `StartEvidence.sinceStrict` (13.12.2026), als ein Start noch nach den alten, weicheren
Regeln als gelungen galt. Darum steht das Spiel in der Fixture getrennt unter **`soft`** („weicher Beleg“, Begründung in `softAbout`
und je Eintrag in `softBecause`): Die Messung zeigt es mit dem heutigen ersten Weg für sich („weicher Beleg (zählt nicht in die
Quote): 1/1“), es zählt nicht in die Quote und lehrt das Sortenlernen nicht. **Die Quote bleibt 20/22 (91 %)**, die Pins bleiben
14, 19, 20, 20 (eingebaute Regeln 20). Ein Eintrag wechselt nach `games`, sobald ein Start nach dem 13.12. denselben ersten Weg nach
der strengen Zählung bestätigt (`worked` in der Evidenz, kein Absturzbericht seit dem Start); dann steigen die Pins. Blind unverändert **0/0**:
In der Evidenz gibt es seit dem Einspielen am 14.12. 00:13 keinen Spielstart (letzter Eintrag 13.12. 00:56); das Werkzeug
`tests/StartGuessProbe/blind-from-log.py` (Abschnitt 7) findet sie, sobald es sie gibt. 40 Spiele sind mit Belegen nicht
erreichbar: Von den übrigen Spielen der Läuft-Liste und der Kompatibilitätsliste fehlt jedem ein bestätigter Weg auf winecx
(Rise of the Tomb Raider: Bild, Weg „noch nicht bestätigt“; Palworld, 7 Days to Die, Deadlock: nur auf Wine 11.18 gemessen;
GTA V: startet nicht). Sie kommen erst nach einem Lauf dazu.

Die Berichte helfen heute im Saldo nicht: Sie retten fünf Spiele (Just Cause 4, Overwatch, Wukong, Hogwarts, Caretaker) und
kosten fünf. Falsch lagen Highball bei Dead Island 2, It Takes Two und Control sowie AppleGamingWiki bei GTFO; bei MGS V
und REANIMAL nannten AppleGamingWiki und PCGamingWiki einen Weg, der nie belegt wurde. Über die Regeln gestellt, ziehen
sie die Quote von 20 auf 15.

### 2.3 Fehlgriffe heute und das Merkmal, das es verraten hätte

| Spiel | heute zuerst | belegt | Merkmal in den Dateien |
|---|---|---|---|
| Deliver Us Mars | dxmt -dx11 (unbelegt) | d3dmetal | Unreal 4.27 mit DirectX 12 (R1) |
| It Takes Two | dxmt -dx11 (Fehlgriff) | d3dmetal -dx12 | Unreal 4.26 mit DirectX 12 (R1) |
| Black Myth: Wukong | dxmt -dx11 (unbelegt) | d3dmetal | Unreal 5.0 mit DirectX 12 (R1) |
| Hogwarts Legacy | dxmt -dx11 (Fehlgriff) | d3dmetal | Unreal 4.27 mit DirectX 12 (R1) |
| The Last Caretaker Demo | dxmt -dx11 (Fehlgriff) | d3dmetal | Unreal 5.7 mit DirectX 12 (R1) |
| Just Cause 4 | d3dmetal (unbelegt) | dxmt | eigene Engine, DirectX 11 und 12, kein DX12-Programm (R2) |
| Overwatch | d3dmetal (Fehlgriff) | dxmt | wie Just Cause 4 (R2) |
| The Forest | dxmt (Fehlgriff) | dxvk | Unity 5 (R4, nur ein Spiel) |

Dead Island 2 trifft heute schon: Unreal 4.25 bekommt `dxmt -dx11`. Die Antwort auf die Frage aus dem Auftrag lautet deshalb: Die
Engine-Version trennt Dead Island 2 (4.25, D3DMetal stürzt ab) von Deliver Us Mars (4.27, D3DMetal läuft). Belegt ist das an
den zwei Grenzspielen 4.25 und 4.26 (2.5).

### 2.4 Regelvorschläge mit gemessener Wirkung

| Regel | Merkmal → Weg | gewinnt | verliert | Wirkung |
|---|---|---|---|---|
| **R1** | Unreal ab 4.26 mit DirectX 12 → D3DMetal zuerst, ohne `-dx11` | Deliver Us Mars, It Takes Two, Wukong, Hogwarts, Caretaker | REANIMAL (5.4, D3DMetal nie probiert) | +5 / −1 |
| **R2** | eigene Engine mit DirectX 11 und 12, kein eigenes DX12-Programm → DXMT zuerst | Just Cause 4, Overwatch | Guardians of the Galaxy (Fehlgriff) | +2 / −1 |
| **R2b** | wie R2, außer PCGamingWiki nennt DirectX 12 als einzige Version (`profiles/pcgw.json`) | Just Cause 4, Overwatch | – | +2 / 0 |
| **R3** | 32 Bit, Direct3D 9 neben 10/11 → WineD3D auf die Leiter | – (Far Cry 3 bekommt WineD3D als vierten Weg) | – | Leiter, nicht Quote |
| R4 | Unity 5 mit DirectX 11 → DXVK zuerst | The Forest | – | +1, nur ein Spiel: wartet |
| **R5** | Berichte nur, wo die Dateien keinen Renderer nennen | – | – | 15 → 20 neben R1–R3 |
| R6 | Sortenlernen nur bei gleicher Engine-Version und gleichen APIs (`StartEvidence.kinship` ≥ 3) | Deliver Us Mars, Hogwarts (gegenseitig, beide 4.27); gegen das heutige Sortenlernen auch Dead Island 2, ABZU, REANIMAL | It Takes Two (nur gegen das heutige Sortenlernen) | 14 → 16; heutiges Sortenlernen 12 |

Zu R2b: Die DirectX-Liste von PCGamingWiki ist eine Angabe über das Spiel, kein Bericht, wie es lief. Sie liegt schon in der
signierten Liste (`MacSources.swift:166`). Ein reines Datei-Merkmal, das Guardians von Just Cause 4 und Overwatch trennt, fehlt
heute. Kandidat: woher der DirectX-12-Befund stammt (Import, Programmtext, Agility SDK, eigenes Programm). `GameAnalysis.swift:140-216`
liest alle vier, behält aber nur die Summe. Guardians kam über den Programmtext (`GameAnalysis.swift:207-209`), bei Just Cause 4
und Overwatch ist die Quelle unbekannt. Mit eingehängtem Laufwerk messen (Paket 4).

Zu R6: Heute zählt Sortenlernen jede Unreal-4-Version gleich (`StartEvidence.swift:206-212`, schon Stufe 1 bei gleicher
Generation). So schickte die Sorte ABZU (4.12) und Dead Island 2 (4.25) auf D3DMetal (Fehlgriff bzw. unbelegt). Erst ab
gleicher Engine-Version mitzählen. Neben R1 bleibt R6 vorsichtig: Sortenlernen ordnet nur, es wählt nicht.

### 2.5 Was die Zahlen nicht sagen

- 22 Spiele, und die Regeln sind aus denselben Spielen abgeleitet. Satz A mit 13 von 13 ist angepasst, nicht bewiesen. Jedes neu
  belegte Spiel kommt zuerst in die Fixture, dann wird gemessen. Vor dem Release von 0.4 sollen es 40 sein (Laufwerk „Games“,
  Live-Block H).
- Die Grenze 4.26 in R1 liegt zwischen genau zwei Spielen (Dead Island 2 mit 4.25, It Takes Two mit 4.26). Highball stützt
  Unreal 5 (4 von 4 auf D3DMetal), bei Unreal 4 ist es gemischt (2 D3DMetal, 2 DXMT, 2 DXVK). Prüfen: Liegt bei 4.26+ ein
  Agility SDK bei, das DI2 fehlt? Das wäre ein Merkmal mit Ursache statt einer Zahl.
- D3DMetal zeichnet oft „Composited“ statt „Direct“ (Hogwarts, Guardians in KOMPATIBILITAET-0.4). R1 setzt Startsicherheit
  über die Darstellung. Das ist Frage 3.
- REANIMAL (Unreal 5.4) läuft belegt auf `dxmt -dx11`. Unter R1 startet es auf D3DMetal, das nie probiert wurde. Live prüfen.
- Satz B kommt aus Startplan-Zeilen. Ein falsch nachgebautes `apis` ändert dort den Weg. Paket 4 liest die Spiele neu ein.

**Nachmessung 22.12.2026 (`claude/startregeln-1222-04`):** Blind 1 von 2: Kingdom Come (vorhergesagt dxmt, läuft), My Time at
Sandrock (Fehlgriff, seitdem Abhilfe-Regel). REANIMAL zählt jetzt als Fehlgriff von R1, es stürzte auf D3DMetal in drei von drei
Starts ab. Die Quote bleibt 20 von 22. Eine Regel darf ein solches Gegenbeispiel nur haben, wenn ein geprüftes Profil das Spiel auf
einen belegten Weg schickt (`profiles/mac.json`) und mindestens dreimal so viele Spiele für sie sprechen; `StartGuessTest` prüft
beides. **Draußen gelten 19 von 22**, solange die DirectX-Liste nicht signiert ist (R2b ohne PCGamingWiki). Kandidat R7 (Shader im
Unreal-Paket) steht in `docs/TODO.md`, „Erster Start nie gestarteter Spiele“.

**Nachmessung 23.12.2026 (`claude/nachschub-1223-04`):** REANIMAL läuft auf D3DMetal, seit Nightforge Wines Fehler nach einem Signal
abfängt (zwei Läufe von gut 2 min mit 60 FPS, vorher drei Abstürze in drei Starts). R1 hat damit kein Gegenbeispiel mehr. **Quote 21 von 22**,
ohne PCGamingWiki-Angabe 20 von 22; daneben liegt nur noch The Forest (R4, weiter nur ein Spiel). Die Werte gelten für den Bau mit
der Korrektur, nicht für 0.3.x. R7 ist bei Palworld in den Dateien bestätigt, wird aber vorerst nicht gebraucht.

**Nachmessung 23.12.2026 (`smart-start-04`):** Die Quote bleibt 21 von 22. Neu daneben: „jedes Spiel ohne sich selbst“ **18 von
22** (eine Regel zählt für ein Spiel nur, wenn zwei andere sie tragen) und blind **2 von 3** mit fünf offenen Vorhersagen für nie
gestartete Spiele (am selben Abend kam God of War Ragnarök als Treffer dazu: 3 von 4, vier offen). Stand, Lücken und die Starts, die am meisten verraten: Abschnitt 12.

### 2.6 Kommt die Selbstheilung an? (20.12., `claude/backlog-a-04`, `tests/StartJourneyTest`)

2.2 misst nur den ersten Weg. `tests/StartJourneyTest` spielt Spiele Play für Play durch, bis eines auf einem bewiesenen Weg läuft:
die belegten Spiele der Fixture und erfundene Leitern, bei denen nur genau ein Weg läuft (44 Fälle), elf Arten zu scheitern, drei Arten
Spieler (wartet und spielt lange; jedes Mal anders; immer gleich), dazu Ereignisse zwischen den Plays. Uhr, Spiel und Spieler sind
simuliert, jede Entscheidung trifft der Code der App. Kein Spiel startet. Rund 12.000 Reisen in 18 s, feste Zufallssaat.
Mit `JOURNEY_SEED=1` bis `60` auch andere Welten gespielt: alle Eigenschaften halten, der schlechteste Fall des geduldigen Spielers ist
dort der 11. Play statt des 6.

**Plays, bis das Spiel läuft** (geduldiger Spieler; „nie“: auch nach 12 Plays nicht; vorher mit derselben Simulation auf dem Stand vor
den Änderungen gemessen):

| Die anderen Wege … | Reisen | vorher: Plays Ø / max | nie | nachher: Plays Ø / max | nie | Starts Ø / max |
|---|---|---|---|---|---|---|
| scheitern vor dem Bild (Fehler, Absturz, stilles Ende, Hänger) | je 44 | 1,00 / 1 | 0 | 1,00 / 1 | 0 | 1,68 / 4 |
| stürzen 21 s nach dem Bild ab (Dead Island 2) | 44 | 1,26 / 2 | 9 | 1,68 / 4 | 0 | 1,68 / 4 |
| sind 14 s nach dem Bild weg (GTFO) | 44 | 1,26 / 2 | 9 | 1,95 / 6 | 0 | 1,95 / 6 |
| zeigen ein schwarzes Standbild | 44 | 1,26 / 2 | 9 | 1,68 / 4 | 0 | 1,68 / 4 |
| stehen an einem kleinen Fenster | 44 | 1,00 / 1 | 18 | 1,68 / 4 | 0 | 1,68 / 4 |
| gemischt | 132 | 1,27 / 2 | 17 | 1,49 / 5 | 0 | 2,81 / 10 |

Ein Spieler, der jedes Mal anders ist (zwei von fünf Malen nur kurz hineinschaut, schwarze Bilder manchmal nach Sekunden beendet),
erreicht den laufenden Weg jetzt immer, im Mittel nach 1,0 bis 2,2 Plays, spätestens nach 11; vorher nie in 138 von 1.527 Reisen. Bis
der Weg auch bewiesen ist, braucht er im Mittel 1,7 bis 4,5 Plays, im schlechtesten Fall 29.

**Was die Simulation gefunden hat, alles behoben:**
1. **Der dritte Weg kam nie dran.** Enden zwei Wege kurz nach dem Bild, blieb das Spiel für immer auf dem ersten (`endedBriefly`).
   Beleg: Unreal 4.20, nur D3DMetal läuft: `dxmt -dx11`, `dxvk -dx11`, dann `dxmt -dx11` bei jedem weiteren Play. Jetzt bekommt jeder
   Weg seinen Start, dazwischen geht es weiter zurück zum ersten mit Bild. Nach Absturzbericht oder Standbild gibt es kein Zurück.
2. **Ein kaputter Weg galt als bewiesen,** wenn der Spieler ein schwarzes Bild nach Sekunden über Nightforge beendete (2.570 Mal).
   Ein Ende über Nightforge beweist den Weg jetzt erst ab 60 s Bild (`quitEnd`, wie in 3.3 geplant); früher ändert es nichts. Steht
   das Bild seit 10 s ohne GPU-Arbeit, beweist auch die Zeit nichts, und das Beenden zählt als Standbild, auch wenn der Spieler die
   Maus bewegt (`StillPicture.stands`). Das gilt auch, wenn die Ebene vorher Frames gezählt hat, und für den nächsten Play
   (Nachtrag unten).
3. **Ein bewiesener Weg, der nach einem Update hängt oder erst nach den ersten Sekunden endet, wurde nie verlassen.** Jetzt zählt die
   Antwort „Spiel beenden“ auf die Frage „startet nicht?“ im Vorhang, ebenso ein Ende ohne Bild in den ersten drei Minuten: zweimal in
   Folge, und der Weg muss sich neu beweisen (`endedWithoutPicture`). Auf einem unbewiesenen Weg führt dieselbe Antwort weiter:
   sofort, wenn das Spiel zuletzt 15 s nichts getan hat (`PictureWatch.idles`), sonst erst beim zweiten Mal in Folge. Ein Bild
   dazwischen fängt neu an.
4. **Ein Play, der unten auf der Leiter begann, gab auf, ohne die Wege darüber zu versuchen.** Jetzt kommen sie im selben Play dran,
   keiner zweimal (`LaunchHealth.within`).
5. **Ein bewiesener Weg ging verloren, wenn die Leiter sich änderte:** D3DMetal oder KosmicKrisp kommt dazu, ein Profil ohne Mac-Test
   nennt einen Weg (bei einem Spiel mit Wegen aus Berichten oder Sortenlernen), oder der Spieler verlässt das Spiel nach einem neuen
   Rezept früh über sein Menü. 125 von 4.636 Ereignissen, jetzt 0 von 8.280 (`byReports`, `ranOn`, `recipeChanged`).

**Nachtrag, 20.12. (`claude/backlog-funde-04`), nach fremdem Gegenlesen:**
- **Stillstand und Beenden.** Auf einem Weg, dessen Ebene Frames zählt (DXMT, DXVK), endete die Beobachtung nie, wenn das Bild nach
  mehr als 10 s einfror und der Spieler nach mehr als 60 s Bild beendete; der nächste Play bestätigte dann den schwarzen Weg. Jetzt
  endet jede Beobachtung mit dem Spiel (`watched`, `looksGone`): vom Spieler beendet zählt es als Standbild, von selbst geendet ist es
  ein Ende ohne Beweis. Der Stillstand steht auch in den Einstellungen (`noteStill`), damit der nächste Play ihn kennt, wenn
  Nightforge inzwischen beendet war. Beginnt der nächste Play, bevor die Beobachtung fertig ist, urteilt sie noch einmal über ihren
  Start und endet (`endStartWatch`); bestätigt wird nur der Weg, auf dem der Start lief (`confirm(way:)`).
- **„Startet nicht?“ bei der Arbeit.** Die Frage kommt nach 60 s, ein Spiel kann aber 156 s bis zum ersten Bild brauchen. Darum die
  Regel oben in Punkt 3. In der Simulation behält ein Weg, der erst nach 156 s ein Bild zeigt, beim ersten „startet nicht“ seinen
  Platz; bis er läuft, sind es im Mittel 3,0 statt 4,2 Starts, höchstens 14 statt 22 (die anderen Wege enden still). Der Preis:
  Rechnet ein kaputter Weg, ohne je ein Bild zu zeigen, kostet er einen ungeduldigen Spieler einen Start mehr (jedes Mal anders:
  im Mittel 1,92 statt 1,68 Starts, höchstens 6 statt 4; immer gleich: 1,99, höchstens 7). Für den geduldigen ändert sich nichts.
- **Neues Rezept.** Ein Weg, der bis zur Änderung bewiesen war, verliert durch ein erstes Standbild beim Beenden nicht mehr seinen
  Platz (`counts`, dieselbe Regel wie beim frühen Ende).
- Die Reisen kennen dazu: Bild friert nach 40 s ein (auch mit Ende von selbst und mit beendetem Nightforge), langes Laden, Stillstand
  und „startet nicht“ nach einem neuen Rezept.

**Ein bewiesener Weg geht kaputt:** Das Spiel läuft nach 1 (Grafikfehler), 2 (Ende oder Absturz vor dem Bild), 3 (Hänger, spätes
Ende), im Mittel 3,5 (Absturz nach dem Bild, Standbild) oder 5 Plays (weg nach 14 s) auf einem anderen Weg, spätestens nach 8.

**Wenn kein Weg läuft,** ist der Zustand klar:
- Scheitern alle vor dem Bild, geht jeder Play die ganze Leiter einmal durch (im Mittel 3,1 Starts, höchstens 4), der Vorhang sagt am
  Ende wie bisher „Das hat nicht geklappt.“, und der nächste Play beginnt wieder beim ersten.
- Scheitern sie nach dem Bild, ist es ein Start je Play, reihum durch alle Wege. Ohne Absturzbericht oder Standbild bleibt das Spiel
  einen Play länger auf dem ersten Weg mit Bild, dann beginnt die Runde neu. Als bewiesen gilt keiner.

**Nie von selbst** ändert sich der Weg bei Anti-Cheat, bei einer vom Spieler gewählten Grafik und mit einem Starter davor; die
Mac-Fassung hat keine Wege. Alle vier sind Teil der Reihe.

**Grenzen, bekannt und so gelassen:**
- Wer ein schwarzes Bild jedes Mal beendet, bevor rund 45 s seit dem Start um sind, kommt nicht weiter: Bis dahin unterscheidet
  nichts das Bild von einem Ladebildschirm (22 von 132 Reisen des immer gleichen Spielers). Frage 5.
- Ein schwarzes Bild, hinter dem das Spiel weiter zeichnet, sieht wie ein laufendes Spiel aus.
- Beendet der Spieler Nightforge während des Spiels, bevor das Bild 10 s stand, sagt Steams Protokoll nur, wie lange es lief: Drei
  Minuten schwarzes Bild gelten dann als gespielt (1 Reise, vorher 5). Der nächste beobachtete Play rückt es gerade.
- Ein Bild, das sich eine Minute lang bewegt hat, beweist den Weg. Friert es danach ein, zählt das wie ein Fehler nach einem Update.
- Friert das Bild ein und endet das Spiel danach von selbst, während der Spieler die ganze Zeit die Maus bewegt, bleibt der Weg
  unbewiesen, aber auch derselbe: Dem Ende allein sieht man nicht an, ob der Spieler das Spiel über sein Menü verlassen hat.
- Dreimal in Folge nach 20 s über das Menü des Spiels beendet: Das kostet einen bewiesenen Weg weiter seinen Platz (Absicht seit GTFO),
  das Spiel ist nach höchstens 2 Plays zurück. Frage 6.
- Nicht simuliert: Vorhang und sein Sinken, Neustarts von Steam und Engine, `EngineRollback`, die Zertifikat-Frage, eigene Fenster des
  Spiels, die der Spieler schließt, das Warten auf einen Starter (`StarterWaitTest`) und ein Spiel, das sich nicht beenden lässt.

## 3. Die sechs Punkte

### 3.1 Vorher untersuchen (32/64 Bit, DirectX, Engine, Starter, Anti-Cheat)

**Heute:**
- `GameAnalysis.analyze` (`GameAnalysis.swift:123-264`) liest Importe, Programmtext, Engine samt Version, Agility SDK,
  DX12-Programm, Middleware und Bits. `GameKind` (`GameKind.swift:7`) hält das als Sorte.
- `LaunchHealth.fromFiles` (`StartRules.swift:78-83`) und `LaunchHealth.attempts` (`LaunchHealth.swift:139-207`) machen
  daraus die Leiter.

**Lücken:**
- **WineD3D fehlt bei 32-Bit-Spielen mit Direct3D 9 neben 10/11.** Der Zweig `usesD3D11` (`LaunchHealth.swift:160-178`)
  hängt WineD3D nur an, wenn `apis` leer ist (`:153`). Far Cry 3 hat d3d9, d3d10 und d3d11 (`GameAnalysis.swift:218` fügt
  d3d11 über `farcry3_d3d11.exe` hinzu), also: dxmt, dxvk, d3dmetal.
- **Ubisoft Connect wird bei 32-Bit-Spielen nicht erkannt.** Die Starterliste (`GameAnalysis.swift:277-282`) kennt nur die
  64-Bit-Lader (`upc_r1_loader64.dll` …). Far Cry 3 hat `bin/upc_r1_loader.dll` und `UbisoftConnectInstaller.exe`.
- **Anti-Cheat aus den Dateien:** nur Easy Anti-Cheat und BattlEye (`GameAnalysis.swift:267`). Der Rest kommt über Profile und
  Sperrlisten.
- Woher der DirectX-12-Befund stammt, geht verloren (siehe R2b).

**Vorschlag:**
- R3 als Regel.
- Die Starterliste um die 32-Bit-Namen und die Installer ergänzen (`upc_r1_loader.dll`, `upc_r2_loader.dll`,
  `uplay_r1_loader.dll`, `UbisoftConnectInstaller.exe`, `UplayInstaller.exe`).
- `GameKind` bekommt `d3d12From` (`import`, `text`, `agility`, `program`).
- Anti-Cheat breiter erkennen: eigene Liste, oder die aus FileDetectionRuleSets (Frage 1). **Gebaut in Paket 4b** mit den Regeln
  aus FileDetectionRuleSets (Thomas am 13.12.: „Ja, ausliefern“), siehe 8.

### 3.2 Fremdwissen nutzen

**Heute:**
- Berichte stehen vor den Dateien. Die Reihenfolge ist Highball (`reported`), dann PCGamingWiki DX12-only, dann
  AppleGamingWiki (`LibraryModel.swift:6732-6735`).
- `LaunchHealth.hinted` (`LaunchHealth.swift:210`) lässt einen Bericht vor den bekannten DX11-Schalter, wenn er nicht von
  AppleGamingWiki kommt (`MacSources.swift:16`).

**Lücke:** Gemessen bringen die Berichte im Saldo nichts (2.2). Sie bestimmen heute den Weg, wo die Dateien es besser wüssten
(Dead Island 2, Control, GTFO).

**Gebaut (Paket 3, 13.12.):** R5 wie in 7. Ein Bericht bestimmt den ersten Weg nur noch, wo die Dateien keine Grafik-Schnittstelle
zeigen.

**Gebaut (14.12., `claude/testbau-dienstag-04`): Punkt 2 des Vorschlags, fehlende Wege aus Mac-Berichten kommen auf die Leiter.**
- Nennt ein Bericht einen Weg, den die Leiter des Spiels nicht hat, kommt er **ans Ende**: hinter die Wege der Dateien, der
  Regeln und der Diagnose (`LaunchHealth.withReports`, `WayOrder.swift`, Aufruf in `LaunchHealth.startWays`). Er nimmt nie den
  ersten Platz und schiebt keinen Datei-Weg nach hinten. Auch das Sortenlernen (R6) ordnet ihn nicht nach vorn, es ordnet nur
  die Wege davor.
- Alle drei Quellen zählen, nicht nur die erste: Highball (`reported`), PCGamingWiki nur DX12, AppleGamingWiki
  (`LibraryModel.insight`). Jeder Weg kommt einmal, mit der ersten Quelle, die ihn nennt.
- Nur wo der Weg zeichnen kann, was die Dateien zeigen (`reportFits`):
  - D3DMetal bei Direct3D 10 bis 12, wenn die Engine es hat;
  - DXMT und DXVK bei Direct3D 10 und 11;
  - bei Dateien ohne Befund alle drei.
  - Nie bei reinem Direct3D 9. Unter winecx lassen DXMT und D3DMetal Direct3D 9 bei DXVK, das ohne Vulkan-Schicht kein Gerät
    bekommt (`Engine.layerOverrides`). Highballs DXMT für Left 4 Dead 2 und Dishonored heißt dort WineD3Ds Direct3D 9.
  - Nie WineD3D: Kein Bericht nennt es, und „Am verträglichsten“ würde damit beginnen.
- Praktisch betrifft das Spiele mit DirectX 12 neben Vulkan oder OpenGL ohne DirectX 11 (Art Red Dead Redemption 2). Ihre Leiter
  hat sonst nur den üblichen Weg, D3DMetal kommt als zweiter dazu. DirectX-11-Leitern haben DXMT, DXVK und D3DMetal ohnehin.
- Grenzen:
  - Anti-Cheat: Für diese Spiele gibt es keine Regeln (`WayRules.forGame`), also kommt nichts dazu.
  - Ein Profil mit Ebene, getestet oder nicht: Seine Leiter bleibt, wie sie ist.
  - Mac-Fassungen bekommen keine Berichte und haben keine Leiter.
  - Ein auf diesem Mac belegter Weg bleibt. Die Leiter wächst nur am Ende, darum gilt der gespeicherte Stand weiter
    (`LaunchHealth.saved`).
  - Nennt kein Bericht den Weg mehr, bleibt er auf der Leiter eines Spiels, das schon auf ihr gestartet ist (`held`), solange er
    passt. Sonst finge das Spiel von vorn an, auch wenn es auf diesem Weg schon lief.
- Protokoll: neben der Planzeile, die unverändert bleibt (`blind-from-log.py` liest sie), steht
  „<Spiel>: d3dmetal on its ladder as a later way, added: Highball names it“. Im Problembericht steht „· D3DMetal at the end from
  Highball“. Sichtbare Texte gibt es keine neuen.

**Messung (14.12., `tests/StartGuessTest`, eigene Tabelle „Bericht“):**

| Bericht | Spiele mit Bericht | träfe allein den ersten Weg | Fehlgriff | unbelegt | passt nicht zu den Dateien | 0.4 trifft bei denselben | Weg ans Ende gesetzt | belegter Weg erst so auf der Leiter |
|---|---|---|---|---|---|---|---|---|
| Highball | 11 | 6 | 3 | 0 | 2 (Dishonored, Left 4 Dead 2) | 11 | 0 | 0 |
| AppleGamingWiki | 2 | 0 | 1 | 1 | 0 | 2 | 0 | 0 |
| PCGamingWiki (nur DirectX 12) | 3 | 2 | 0 | 1 | 0 | 2 | 0 | 0 |
| alle Berichte | 16 | 8 | 4 | 2 | 2 | 15 | 0 | 0 |

- „Träfe allein“ heißt: die Ebene des Berichts zuerst, mit dem DX11-Schalter, den die Leiter der Dateien ihr gibt.
- **Warum ans Ende und nicht direkt hinter den ersten Weg:**
  - Wo der erste Weg danebenliegt (REANIMAL, The Forest), ist der zweite Weg der Leiter beide Male der belegte. Der Weg eines
    Berichts ist es keinmal.
  - Ein Bericht allein trifft 8 von 16, die Leiter der App bei denselben Spielen 15 von 16.
  - Die Zeile „Weg aus dem Bericht direkt hinter dem ersten (verworfen)“ gewinnt nichts: 20/22, 24 Versuche bis Bild, wie am Ende.
  - Am Ende bleibt jeder gespeicherte Stand gültig. Direkt hinter dem ersten verwürfe er jeden Stand, der schon über den ersten
    Weg hinaus war, auch einen bestätigten.
- Quote und Pins bleiben: 0.4 wie in der App 20/22 (91 %), 1 Fehlgriff, 1 unbelegt, 24 Versuche bis Bild, kein Spiel ohne Weg auf
  der Leiter. Gehalten sind dazu 14, 19, 20 und die eingebauten Regeln mit 20, blind 0/0, weicher Beleg 1/1. Neu gehalten: Ein Weg
  aus einem Bericht ändert bei keinem Spiel den ersten Weg und kostet keinen Versuch.
- Auf dem Messsatz kommt kein Weg dazu. Die 14 Spiele mit Bericht und DirectX 11 haben die genannte Ebene schon, die zwei mit reinem
  Direct3D 9 passen nicht. Die Spalten „Weg ans Ende gesetzt“ und „belegter Weg erst so auf der Leiter“ zeigen es, sobald ein Spiel
  dazukommt, bei dem ein Bericht den fehlenden Weg nennt. Bis dahin ist der Nutzen nur in `tests/WayRulesTest` belegt, nicht live.

**Weiter offen: `verified-local` (und `same-stack`) über einer Regel, nicht gebaut.** Es gibt weiter zu wenige Belege:
- Unter den Highball-Spielen der Messung mit Steam-Schlüssel ist keines `verified-local`.
- `same-stack` sind Overwatch (DXMT, deckt sich mit R2b), Left 4 Dead 2 (passt nicht zu Direct3D 9) und Counter-Strike 2 (DXMT
  gescheitert, nicht gezählt).
- Die Liste hat 15 `verified-local` und 63 `same-stack` von 383 Einträgen. Die App liest den Stand heute nicht:
  `ProfileStore.decodeReported` behält nur `graphics`.

**Vorschlag:**
- Die Berichte bestimmen mit, aber an zwei Stellen:
  1. als erster Weg nur dort, wo keine Datei-Regel greift (R5);
  2. als Hinweis, welche Wege überhaupt auf die Leiter kommen. Ein Weg, den ein Mac-Bericht nennt, kommt dazu, wenn er fehlt.
- Highball-Einträge mit `verified-local` oder `same-stack` dürfen über einer Regel stehen, sobald die Messung das zeigt (heute zu
  wenige für eine Aussage).
- Die Berichte bekommen eine eigene Zeile in der Messung. So ist sichtbar, wenn eine Quelle besser wird.

### 3.3 Erfolg richtig messen

**Heute:**
- `LaunchHealth.verdict` (`LaunchHealth.swift:53`): Bild und 60 s, oder 180 s Laufzeit mit Bild.
- `LaunchHealth.earlyEnd` (`:92-105`) bestätigt bei einem Ende durch den Spieler jeden Weg, der ein Bild zeigte (`:94`).
- `playerQuitConfirms` (`LibraryModel.swift:6586-6594`) liest dabei keinen Absturzbericht.
- `crashed` wird nur ohne Bild bestimmt (`LibraryModel.swift:5811-5812`).
- Ein Fenster ab 320×200 gilt als Bild (`StartRules.swift:67-70`), auch ein schwarzes.
- Die Erststart-Statistik (`StartEvidence.summary`, `StartEvidence.swift:269`) zählt jeden späteren Start auf einem „known“-Weg
  als gelungen.

**Lücke:** Dead Island 2 stürzte auf D3DMetal zweimal rund 21 s nach dem Bild ab. Das schwarze Fenster blieb stehen, der
Spieler beendete nach 172 s, und der Weg galt als bestätigt.

**Vorschlag:**
- Vor jedem Bestätigen, auch nach einem Ende durch den Spieler und auch solange der Prozess lebt, nach Absturzberichten seit
  dem Start sehen: `GameLog.crashReports` und `GameLog.crashDumps` (`GameLog.swift:138`, `:151`). Dazu gehören Unreals
  `Saved/Crashes`, `*.mdmp` neben der exe (wie bei CS2) und Unitys `Crash_*`.
- Liegt einer da: nicht bestätigt, ein Kurzende, und der nächste Play nimmt den nächsten Weg.
- **Schwarzbild nur mit einem zweiten Zeichen werten:** schwarzes Fenster plus Absturzbericht, oder plus keine Frames im Log,
  oder plus Leerlauf der Prozesse (`PictureWatch`). Ein schwarzes Fenster allein ändert nichts. Ladebildschirme sind oft schwarz.
- **„Läuft“** erst nach 3 min Spiel mit Bild (`drawingWindow`, wie heute für die Läuft-Liste). Ein Ende durch den Spieler davor
  beweist das Bild, nicht den Weg.
- `StartEvidence.summary` zählt einen Start nur bei `worked` aus `verdict`, nicht bei `known`. Die alten Zeilen bleiben, wie sie
  sind, und die Statistik bekommt eine zweite Zahl „seit 0.4“.

### 3.3a Signale für Absturz und Schwarzbild (14.12., `claude/selbstheilung-04`)

Auftrag nach Dead Island 2 (13.12., 00:11): Nightforge soll Absturz und schwarzes Bild selbst erkennen. Ein Fehlalarm ist teurer
als ein verpasster Fall. Bildschirmaufnahme und andere neue Rechte sind ausgeschlossen, in den Spielprozess wird nichts geladen.
„Gebaut“ heißt: das Signal zählt für den Weg. „Protokoll“ heißt: nur eine Zeile in wine.log, keine Folge.

| Signal | Quelle | neue Rechte | Engines | Fehlalarm-Risiko | Beleg | Stand |
|---|---|---|---|---|---|---|
| Unreal-Absturzbericht (`Saved/Crashes/…/CrashContext.runtime-xml`, Spielordner und `AppData/Local`) | Datei | nein | Unreal 4/5 | gering, Ensure zählt nicht | Dead Island 2, 13.12.: zwei Berichte 00:03 und 00:08, rund 21 s nach dem Bild | gebaut (Paket 1), jetzt auch alle 20 s während des Spiels |
| Unity-Absturzordner (`Temp/<Firma>/<Produkt>/Crashes/<Absturz>/crash.dmp`, `error.log`) | Datei | nein | Unity (Windows) | gering: der Unterordner entsteht nur beim Absturz, der leere `Crashes` beim Start zählt nicht | OxyRail: leerer `Crashes`-Ordner ohne Absturz | gebaut |
| Unity-Protokoll mit „Crash!!!“ (`LocalLow/<Firma>/<Produkt>/Player.log`, alt `<Spiel>_Data/output_log.txt`) | Datei | nein | Unity, alle Versionen | gering: die Zeile schreibt nur Unitys Absturzbehandlung, die Datei muss seit dem Start geschrieben sein | Unitys Absturzausgabe; kein Absturz auf diesem Mac | gebaut |
| Minidump im Spielordner (`*.dmp`, `*.mdmp` bis Tiefe 5, nicht in einem Unreal-Berichtsordner) | Datei | nein | Source und Source 2 (CS2 neben der exe), CryEngine (`error.dmp`), eigene Absturzbehandlungen | gering bis mittel: ein Spiel könnte bei einem Hänger einen Dump schreiben und weiterlaufen; Unreals Ensure-Dumps ausgenommen | CS2 (12.12.) | gebaut |
| CrashRpt (`AppData/Local/CrashRpt/UnsentCrashReports/…/*.dmp`) | Datei | nein | Spiele mit CrashRpt (u. a. ältere CryEngine) | gering: der Ordner entsteht nur beim Absturz | Aufbau der Bibliothek, kein Fall hier | gebaut |
| Frostbite-Dumps | Datei | nein | Frostbite | unbekannt | kein Pfad belegt, fast alle Spiele haben EA AntiCheat (gesperrt) | verworfen |
| macOS-Absturzbericht (`~/Library/Logs/DiagnosticReports/<Prozess>-….ips`) | Datei | nein (Ordner des Nutzers) | alle Mac-Fassungen | gering, wenn nur `bug_type` 309 ohne `is_simulated` zählt | 13.12. 00:19: `ExcUserFault_steam_osx…` mit `is_simulated`, kein Absturz | gebaut (Rückfall auf Windows in den ersten Sekunden, jetzt nur echte Abstürze) |
| Wines „Unhandled exception“ / „Unhandled page fault“ | wine.log | nein | Windows-Spiele, nicht Unreal (fängt selbst) | mittel bis hoch: das Protokoll teilen sich Steam, steamwebhelper und andere Wine-Programme, ohne `+pid` nicht zuzuordnen | Dead Island 2: keine solche Zeile | Protokoll; wie bisher ein Zeichen nur ohne Bild |
| Prozessende kurz nach dem Bild | Prozessliste | nein | alle | mittel: Spieler beendet über das Menü des Spiels | GTFO, 5.12. | gebaut seit 0.3.8 (`endedBriefly`) |
| Exit-Code | – | – | – | – | Steam startet die Spiele, Nightforge ist nicht ihr Elternprozess; Wine gibt Windows-Ausnahmen nicht verlässlich als Code weiter | verworfen |
| Gezählte Frames (`[nightforge-dxmt]`, `[nightforge-vulkan]`) | wine.log | nein | DXMT, DXVK über die Vulkan-Schicht; nicht D3DMetal, WineD3D, Mac-Fassungen | allein hoch: die Zeile kommt nur mit einem Bild, in den ersten 2 min alle 10 s, danach jede Minute | – | gebaut als Gegenprobe: eine neue Zeile hebt ein Standbild auf; fehlt die Zeile ganz, zählt sie nicht |
| GPU-Arbeit je Prozess (IORegistry, `AppUsage` der Metal-Geräte: `accumulatedGPUTime`, `lastSubmittedTime`) | IOKit | nein (am 14.12. ohne Rechte gelesen) | alle Wege, auch D3DMetal, weil alles über Metal läuft | gering, wenn es heißt „gar keine GPU-Arbeit“, nachdem es welche gab; Rest: ein Spiel hält im Vordergrund an, ohne zu zeichnen | – | gebaut als Zeichen des Standbilds |
| GPU-Auslastung gesamt (`Device Utilization %`) | IOKit | nein | alle | hoch: Nightforge, WindowServer, andere Apps | – | verworfen |
| GPU-Neustart (`recoveryCount`) | IOKit | nein | alle | mittel: gilt für das ganze Gerät | – | Protokoll |
| Prozessorzeit der Spielprozesse und des ganzen Macs | `proc_pidinfo`, `host_statistics` | nein | alle | – | – | gebaut als Gegenprobe: Ladebildschirm und Shader-Übersetzung (auch im `MTLCompilerService`) beschäftigen die CPU |
| Fensterliste: vorn, bildschirmfüllend, Ebene | CGWindowList | nein (Titel bräuchten Bildschirmaufnahme und werden nicht gelesen) | alle | allein hoch: Ladebildschirme sind schwarz | Dying Light, 13.12. (Ebene des eigenen Schirms) | Vorbedingung, kein Zeichen |
| Bildinhalt (Pixel schwarz) | Bildschirmaufnahme | ja | – | – | – | ausgeschlossen |
| Eingabe des Spielers (Tasten, Maus, Pad) | `CGEventSource`, Pad | nein | alle | – | – | Gegenprobe: Eingabe in den letzten 10 s hebt alles auf |
| „Reagiert nicht“ (Beachball) | nur private Schnittstellen | – | – | – | – | verworfen |

**Standbild** (`StillPicture`, gebaut). Zählt nur, wenn alles zugleich gilt, 45 s lang (lang genug, dass ein Titelbild vor einem Spieler, der kurz weg ist, selten so weit kommt; kurz genug für die drei Minuten der Beobachtung):
- Vorbedingung: das Spiel hat die Front, sein Fenster füllt den Schirm, kein Vorhang, kein Overlay, keine Frage, kein fremdes
  Fenster darüber, der Schirm schläft nicht, das Spiel ist nicht angehalten, keine Eingabe in den letzten 10 s.
- Seine Prozesse reichen der GPU nichts ein, nachdem sie es getan hatten (mindestens 0,1 s GPU-Zeit vorher).
- Seine Prozesse brauchen unter 5 % eines Kerns, der ganze Mac unter einem Kern.
- Wo die Ebene Frames zählt: keine neue Zeile.

Ein Signal allein zählt nie. Fehlen Daten (kein Metal-Gerät der Spielprozesse, keine Prozessorzeit), zählt nichts. Die Folge ist
dieselbe wie beim Absturzbericht nach dem Bild (`earlyEnd`): ein unbestätigter Weg bleibt unbestätigt, und der nächste Start nimmt den
nächsten Weg; ein bestätigter verliert seine Bestätigung. Nightforge beendet nichts und sagt dem Spieler nichts (Frage 4). Gilt nur
für Windows-Spiele auf der Leiter, nur in der Beobachtung nach dem Bild bis zu ihrem Urteil (60 s Bild mit Frames, sonst drei
Minuten nach Play; Absturzberichte darin alle 20 s), nie bei Anti-Cheat
(dort nur die Protokollzeile) und nicht für Mac-Fassungen: Sie haben keine Leiter, und ein Video über AVFoundation zeichnet der
WindowServer, nicht das Spiel.

**Dying Light, Ursache des Fehlalarms (13.12., 00:19 und 00:20).** Die Mac-Fassung zeigte ihr Bild zuerst auf L0 (Vorhang sank),
eine Sekunde später lagen dieselben Fenster (gleiche Zahl, „6 hidden“) auf L2147483628, der Ebene des Schirmschutzes
(`CGShieldingWindowLevel`). So legen Mac-Spiele ihr Vollbild ohne eigenen Space; der Modus blieb 1920×1080 bei 60 Hz.
`GameProcesses.showsWindow` zählte ein Fenster auf dieser Ebene nie als Bild, weil es bei Wine der schwarze Schutz ist. `onlyShield`
sah darum nur den Schutz, und nach 10 s meldete `GameStage.hiddenByOwnFullScreen` das verdeckende Vollbild. Paket 5 (fb923861)
zählt ein schirmgroßes Fenster einer Mac-Fassung auf dieser Ebene als Bild, aber nur gegen den Hauptschirm. Dazu kommen jetzt:
- Der Hinweis „Vollbild verdeckt das Spiel“ kommt bei einer Mac-Fassung nie, weder auf der Bühne noch unter dem Vorhang. Er
  beschreibt Wines Verhalten (Fenster versteckt unter dem eigenen Schutz, zurück erst mit ⌘-Tab).
- Das Bild zählt auf jedem aktiven Schirm, nicht nur auf dem Hauptschirm.
- Auch der Blick beim Wechsel der Front (`frontMoved`) kennt die Ebene der Mac-Fassung.

Test: `tests/GameStageTest` liest die Protokollzeilen beider Läufe ein (Fensterlisten wie „1920×44 L2147483628 clear,
1920×1080 L2147483628, 6 hidden“) und spielt sie durch.

### 3.4 Die Diagnose steuert den nächsten Versuch

**Heute:**
- `StartDiagnosis` liefert die Abhilfe (die Regel `direct3d9` steht bei `StartDiagnosis.swift:135`).
- `NextStart.after` (`NextStart.swift:74-107`) und `NextStart.way(answering:)` (`:129-141`) suchen den genannten Weg auf der
  Leiter.
- Fehlt er, startet still der nächste (`?? following.first`, `:140`).
- `GameLog.direct3D9Failed` (`GameLog.swift:278-283`) liest das ganze Log seit dem Start, auch die Zeilen fremder Prozesse.

**Lücke:**
- Bei Far Cry 3 kam der DXVK-Fehler aus dem Chromium-Fenster von Ubisoft Connect, nicht aus dem Spiel.
- Die Abhilfe nannte WineD3D, das nicht auf der Leiter stand.
- Der Sprung auf DXVK stand nur in der Curtain-Zeile.

**Vorschlag:**
- **Die Leiter wächst:** Nennt eine Abhilfe eine Ebene, die fehlt, kommt sie als nächster Weg dazu. Das Log sagt es („on to
  wined3d, added: the diagnosis named it“). Gilt nicht bei Anti-Cheat.
- **Nur die Prozesse des Spiels zählen:** Die Zeilen werden nach den Programmen des Spiels gefiltert (`Engine.executables(in:)`,
  wie `drewFrames`). Die Zeilen von Starter-Prozessen (`upc.exe`, `UplayWebCore.exe`, `EADesktop.exe`, `steamwebhelper.exe`)
  zählen für eine eigene Regel „Starter zeichnet nicht“ mit eigener Abhilfe (3.4a).
- Die Fehlerbilder bleiben im Code (`StartDiagnosis`). Neue Bilder kommen wie bisher mit Test aus dem Protokoll.

**3.4a Starter, die nicht zeichnen.** Bei Far Cry 3 bekam das Chromium-Fenster von Ubisoft Connect auf DXMT und D3DMetal
DXVKs Direct3D 9 und kein Gerät, weil MoltenVK Funktionen fehlen. Danach blieb das Spiel stehen. Vorschlag:
- `HKCU\Software\Wine\AppDefaults\<exe>\DllOverrides` für die Starter-Prozesse: d3d9 von Wine, unabhängig vom Weg des Spiels.
  Das Muster gibt es schon bei GTA V (KOMPATIBILITAET-0.4 §4: CEF lief nur per AppDefaults).
- Dazu `WINE_SIMULATE_WRITECOPY` für `UplayWebCore.exe` (`docs/recherche/launcher.md:108`).
- Highball zeichnet das Fenster mit `DXMT_ALLOW_CROSS_PROCESS_SWAPCHAIN`. Unser DXMT 0.80 kennt diesen Schalter nicht (in den
  ausgelieferten DLLs nachgesehen).
- Nur live prüfbar.
- Gebaut in Paket 7 (14.12.): Starter zählen nie für den Weg, der Start wartet auf das Spiel (§ 8). Die AppDefaults oben nicht.

### 3.5 Sichtbar

**Heute:**
- Der Vorhang sagt „Noch ein Versuch …“ bzw. „… auf anderem Weg …“ (`LaunchRepair.swift:39`), ohne Zähler.
- `longFirstTime` (`LibraryModel.swift:2447`) kennt lange erste Starts.

**Lücke:**
- Batman lief 2:20 min ohne Fenster (bekannt sind 156 s bis zum Bild), und der Vorhang änderte sich in der Zeit nicht.
- Bei Deliver Us Mars war zwischen zwei Ladebildschirmen die Bibliothek zu sehen.
- Bei Dying Light kam „Das Vollbild verdeckt das Spiel“, obwohl das Spiel lief: Das Fenster der Mac-Fassung liegt auf der Ebene
  des eigenen Schirms (L2147483628). `GameStage.hiddenByOwnFullScreen` (`GameStage.swift:117`) hält das für keinen Bildort.

**Vorschlag:**
- Eine Zeile mit Zähler „Versuch 2 von 3“ und der Zeit seit Play, die sichtbar läuft. Keine Ebenen-Namen. Der Weg zurück zu
  Nightforge bleibt.
- Sagen die Dateien „langer erster Start“ (32 Bit auf WineD3D, Unreal 3), sagt der Vorhang das vorher.
- Verschwindet das Fenster nach dem Bild, solange der Prozess lebt, kommt die dunkle Bühne statt der Bibliothek (heute 10 s, Thomas' Wahl; länger nur nach Messung H4 und seinem Ja).
- Bei einer Mac-Fassung gilt ein eigenes Fenster in Schirmgröße auf der Ebene des eigenen Schirms als Bild.

### 3.6 Grenze Anti-Cheat (erledigt 13.12., Paket 6, `claude/smarter-start-p6-04`)

**Heute:**
- Bei Anti-Cheat wechselt der Weg nie von selbst (`LibraryModel.swift:5423-5424`, `NextStart.handsOff`, `NextStart.swift:188`).
  Nightforge lädt dann nichts in den Prozess.
- Den Hinweis vor dem Download gibt es für gesperrte Spiele.
- CS2 bekommt die Markierung (Entscheidung vom 12.12., Ausnahme nach App-ID in `scripts/build-profiles.py`). Gebaut in Paket 6
  (`BLOCKED_DESPITE_VAC`), wirkt mit der nächsten signierten Liste.

**Lücke:**
- Ohne Wechsel zählt der erste Weg doppelt. CS2 bekäme aus den Dateien `dxmt`, und das scheitert.
- Ein Anti-Cheat, den Nightforge nicht kennt, sieht aus wie ein Spiel ohne.

**Vorschlag:**
- Bei Anti-Cheat-Spielen steht ein Profil-Weg vor allem anderen (CS2: D3DMetal).
- Gibt es keinen, sagt die Spielseite vor dem ersten Start: „Nightforge probiert hier nur einen Weg.“ Scheitert er, steht im
  Vorhang, warum kein zweiter kommt.
- Breitere Erkennung siehe 3.1.

## 4. Far Cry 3: Automatik oder Fehler?

Befund aus dem Protokoll der Nacht (lokal gelesen) und dem Code: **Ein Fehler in Nightforge, keine Unterbrechung an der
entscheidenden Stelle.**

**Start 1, 00:26 auf DXMT.**
- Erst Steams Lizenz, Update, DirectX- und VC-Pakete und der Ubisoft-Connect-Installer.
- Der Spieler beendete über das Overlay (186 s).

**Start 2, 00:30 auf DXMT, mit Startplan-Zeile.**
- `farcry3_d3d11.exe` lud DXMTs d3d11 und zeichnete über D3D11.
- Danach gab das Spiel an Ubisoft Connect ab (`upc.exe`, `UplayWebCore.exe`).
- Dessen Chromium-Fenster lud d3d9, also DXVKs, und meldete „DxvkAdapter: Failed to create device“.
- Um 00:31:06 nannte die Diagnose `direct3d9 → start on wined3d`.
- WineD3D stand nicht auf der Leiter, darum startete Nightforge selbst DXVK.
- Die Evidenz-Zeile sagt: dxmt gescheitert, mit dieser Diagnose.

**Danach von Hand, ohne Startplan-Zeile.**
- 00:32 dxmt, 00:33 d3dmetal: `farcry3.exe` (DX9) startete, Ubisoft Connect kam wieder, derselbe DXVK-Fehler.
- 00:34 dxvk.

**Die vier Fehler:**
- (a) WineD3D fehlt auf der Leiter (3.1, R3).
- (b) Der Direct3D-9-Fehler eines fremden Prozesses zählte für das Spiel (3.4).
- (c) `NextStart.way` sprang still weiter (3.4).
- (d) Ubisoft Connect wurde nicht erkannt (3.1).

**Wahrscheinliche Ursache des Hängers:** Ubisoft Connect zeichnet sein Fenster nicht, darum startet es das Spiel nie neu. Ob
WineD3D für die Starter-Prozesse reicht, zeigt erst die Live-Runde (H3).

## 5. Quellen

- **CrossOvers Auto ohne Eintrag = WineD3D:** als Messlatte. Bei uns trifft sie 5 von 22, nur die DX9-Spiele.
- **SteamDatabase/FileDetectionRuleSets (MIT):** seit Paket 4b im Repo, nur die Abschnitte `[AntiCheat]` und `[Launcher]` als
  `profiles/file-detection.json` (Commit 243cf741, 2.4.2026, geholt 13.12.; MIT-Text in `profiles/LICENSE-filedetectionrulesets`).
  - Inhalt: `rules.ini` mit Regex über Dateipfade, rund 129 Engines, 141 SDKs, 16 Anti-Cheat-Systeme, 10 Starter.
  - **Für die Quote bringt es auf unserem Satz nichts.** Die Fehlgriffe liegen bei Unreal-Versionen und eigenen Engines (Just
    Cause 4, Overwatch, Guardians), für die es keine Engine-Regel hat.
  - **Es lohnt sich für Punkt 1 und 6:**
    - Anti-Cheat aus den Dateien: Nightforge kennt dort 2, FDR 16 (unter anderem EA AntiCheat, nProtect, XIGNCODE3, PunkBuster,
      Ricochet).
    - Starter: Ubisoft über `UbisoftConnectInstaller.exe` hätte Far Cry 3 erkannt, dazu EA app, Rockstar, Paradox, Wargaming.
    - Engine-Namen (Source 2, Frostbite, RE Engine …) als künftige Merkmale. „Source 2 → D3DMetal“ wäre ein Kandidat, ist aber nur
      mit CS2 belegt.
  - Ausliefern braucht einen MIT-Hinweis in der Lizenzliste: Frage 1, entschieden 13.12. („Ja, ausliefern“). Der Hinweis steht in
    den Einstellungen (Mitwirkende, Lizenzen), in `THIRD_PARTY_NOTICES.txt` und im README.
- **highball-db (CC0, Stand 12.12.):** ausgewertet.
  - Bestand: 1 083 Spiele, 414 mit Weg, 1 625 Berichte.
  - Datei-Merkmale gibt es nicht, nur `arch` bei 21 Spielen. Highball taugt deshalb nicht allein zum Ableiten von Regeln, aber
    zum Prüfen ihrer Richtung. Verknüpft mit den DirectX-Angaben von PCGamingWiki (`profiles/pcgw.json`):
    - nur DX12: 77 von 91 Spielen auf D3DMetal (85 %). Das stützt den heutigen PCGW-Hinweis.
    - DX11 und DX12: 24 D3DMetal, 23 DXMT, 2 DXVK. Kein Signal, genau die Lücke von R2.
    - ohne DX12: 372 von 559 auf DXMT (67 %).
    - Engines in den Notizen: Unreal 5 4 von 4 auf D3DMetal, Unity 15 von 17 auf DXMT.
  - Die Berichte kommen zu 76 % aus Sikarugir, nicht aus unserem Stapel. Der Filter `same-stack` bleibt richtig.
  - Nutzen: mittel. Wir übernehmen ihn als Gegenprobe in der Messung, nicht als Regelquelle.
  - Das Rezept für Ubisoft Connect ist ein Hinweis für 3.4a.

## 6. Testfälle

| Spiel | was heute passiert | was der Plan ändert |
|---|---|---|
| Dead Island 2 (Epic, Unreal 4.25) | Dateien: `dxmt -dx11`, Highball setzt D3DMetal davor. Absturz 21 s nach dem Bild, das Ende durch den Spieler bestätigt den Weg | R5: Dateien vor Highball, erster Start `dxmt -dx11`. Ein Absturzbericht seit dem Start verhindert die Bestätigung, der nächste Play nimmt den nächsten Weg |
| Far Cry 3 (Steam, 32 Bit, Ubisoft Connect) | Leiter dxmt, dxvk, d3dmetal. Die Diagnose nennt WineD3D, es startet DXVK | R3: WineD3D auf der Leiter. Nur Spielprozesse zählen, die Abhilfe setzt WineD3D dazu. Ubisoft Connect wird erkannt, seine Prozesse bekommen d3d9 von Wine (live) |
| Dying Light (Mac-Fassung) | „Das Vollbild verdeckt das Spiel“ beim Laden | Eigenes Fenster in Schirmgröße auf der Schirmebene gilt als Bild |
| Deliver Us Mars (Epic, Unreal 4.27) | D3DMetal über das Sortenlernen. Bibliothek zwischen zwei Ladebildschirmen, MetalFX aus (Automatisch nur mit Retina, `Launcher.swift:372`) | R1 wählt D3DMetal aus den Dateien. Die dunkle Bühne überbrückt Fenster-Lücken. MetalFX ohne Retina entscheidet LIVETEST F5 |
| Counter-Strike 2 | Rund 3 min Vorhang über drei Wege | Anti-Cheat-Markierung (Coordinator): ein Weg, Profil D3DMetal, Hinweis vorher |
| Batman AA (32 Bit, Unreal 3) | WineD3D zuerst (richtig), 2:20 min ohne Fenster, Vorhang still | Vorhang mit laufender Zeit, „langer erster Start“ vorher angesagt. Steams Frage unter dem Vorhang prüfen (live) |
| Just Cause 4 (Epic) | DXMT beim ersten Versuch, aus dem Highball-Bericht | R2b: DXMT schon aus den Dateien, auch ohne Bericht |

## 7. Regeln als Daten (gebaut in Paket 3, 13.12.)

**Datei und Weg zum Spieler**
- `profiles/way-rules.json`, von Hand gepflegt: `formatVersion` 1, `changed` (Stempel aus `date -u +%Y-%m-%dT%H:%M:%SZ`, nie
  geraten), `rules`. Eine Regel: `id`, `when`, `then`, dazu `about` und `measured` für Menschen.
  - `when`, alle Bedingungen müssen gelten: `engine` (unreal, unity, other), `engineFrom` und `engineBelow` (Version „4.26“),
    `apisAll`, `apisAny`, `apisNone`, `bits` (32, 64), `middleware`, `launcher`, `d3d12Program` (ja/nein), `pcgwDirectX` und
    `pcgwDirectXNot` (PCGamingWiki nennt genau bzw. nicht genau diese DirectX-Versionen).
  - `then`: `first` (dxmt, dxvk, d3dmetal, wined3d) und `add` (Wege, die ans Ende der Leiter kommen, wo sie fehlen).
- Zwei Wege zum Spieler:
  1. `build.sh` legt die Datei ins App-Paket (`Contents/Resources/way-rules.json`).
  2. `scripts/build-profiles.py` prüft sie (`way_rules_problems`) und schreibt sie als `wayRules` in `profiles/profiles.json`.
     Damit kommt sie mit der nächtlichen Liste und der Signatur des Maintainers. Eine Regel, die die App nicht ganz lesen
     könnte, hält den Bau an. Der Workflow prüft `wayRules` noch einmal, bevor er etwas vorschlägt.
- Welche Fassung gilt (`WayRules.pick`): die mit dem neueren `changed`, bei Gleichstand die der Liste. Ist keine lesbar, gelten R1
  und R2b, in `WayRules.builtIn` eingebaut. R3 steht seit Paket 2 im Code der Leiter, nicht in der Datei. Eine leere `rules`-Liste
  heißt: keine Regeln.
- Alte Versionen überspringen den Schlüssel `wayRules`.
  - Ein neueres `formatVersion` lässt die ganze Fassung aus, dann gilt die nächste.
  - Eine Bedingung oder ein Weg, den diese Version nicht kennt, lässt nur diese Regel aus. Eine halbe Regel wäre eine andere Regel.
- Code: `WayRules.swift` (Lesen, Prüfen, Auswahl, reine Funktionen), `WayOrder.swift` (`LaunchHealth.decide`, `sorted`). Tests:
  `tests/WayRulesTest`, `tests/test_build_profiles.py` (`WayRuleTests`; die Listen der Bedingungen und Wege sind dieselben wie in
  der App).

**Reihenfolge, was den ersten Weg bestimmt** (`LaunchHealth.decide` und `startWays`)
1. Ein auf einem Mac getestetes Profil (`source` „mac“).
2. Ein auf diesem Mac belegter Weg: Eine bestätigte Leiter bleibt, auch wenn die Regeln heute eine andere bauen würden. Ein
   angefangener, noch unbelegter Durchlauf behält seine Reihenfolge und seinen Stand.
3. Ein ungetestetes Profil mit Weg.
4. Die erste Datei-Regel, die gilt (R1, R2b). Eine Regel mit D3DMetal zuerst zählt nur, wo die Engine D3DMetal hat.
5. Ein Bericht (Highball, PCGamingWiki nur DX12, AppleGamingWiki), nur wo die Dateien keine Grafik-Schnittstelle zeigen (R5).
6. Der eingebaute Datei-Befund (`fromFiles`: DX12 ohne bekannten DX11-Schalter → D3DMetal).
7. Die übliche Leiter.

Sortenlernen (R6) zählt nur Spiele gleicher Engine-Version und gleicher APIs (`StartEvidence.closestKin` = 3). Es ordnet die Wege
hinter dem ersten. Den ersten Weg wählt es nur, wo dieser bloß der übliche ist (7). In der Planzeile steht die Regel:
„its files match way rule R1“. Im Problembericht steht „… first by way rule R1“.

Seit 14.12. (3.2): Ein Weg, den ein Bericht nennt und den die Leiter nicht hat, kommt hinter alle anderen Wege
(`LaunchHealth.withReports`), auch hinter die Ordnung des Sortenlernens, nicht bei Anti-Cheat und nicht bei einem Profil mit Ebene.
Ein Spiel, das auf einer Ordnung des Sortenlernens gestartet ist, behält sie (Punkt 2), auch wenn ein Bericht danach einen Weg
anhängt: `startWays` erkennt die Vertauschung an den Wegen ohne Bericht und hängt die Wege aus Berichten dahinter (seit 15.12.).

**Anti-Cheat:** Für ein Spiel mit Anti-Cheat (Dateien, Profil, Sperre) gibt es keine Regeln (`WayRules.locked`, `forGame`). Sein
Weg, seine Berichte und sein Sortenlernen bleiben wie bis 0.3.8.

**Messen:** `tests/StartGuessTest` liest dieselbe Datei. Eine Regel, die die Quote senkt, macht die Kette rot, bevor die Liste
signiert wird.

**Blinder Teil:** `tests/StartGuessTest/fixtures/blind.json` hält Spiele, deren ersten Weg die Regeln vorausgesagt haben, bevor
jemand wusste, ob er geht. Die Messung zählt sie für sich („blind: n/m“). Eine leere Liste ist kein Fehler. So füllt sie die
Live-Runde (H9):
1. Beim ersten Play eines neuen Spiels steht im Protokoll die Zeile „Start plan for …; now <Weg>, …“. Ihr erster Weg kommt als
   `predicted` in die Datei, mit `predictedOn` (Datum) und dem `changed` der Regeln (`rulesChanged`). Die Merkmale (`kind`) kommen
   aus dem Eintrag in `start-evidence.jsonl`, ohne persönliche Pfade.
2. Erst danach kommen `works`, `fails` und `proof` aus der Runde dazu.
3. Ein Spiel, aus dem eine Regel abgeleitet wird, wechselt nach `games.json`.

**Werkzeug:** `tests/StartGuessProbe/blind-from-log.py [--since ISO] [--json]` liest `start-evidence.jsonl` (hat die Zeiten, die
das Protokoll nicht hat) und die Zeilen „Start plan for …“ aus `wine.log`, nur lesend. Klar ist ein Spiel, wenn sein erster
Eintrag ein Start nach `--since` ist (Standard 14.12. 00:13), weder `known` noch `profiled`, die Regeln (`changed`) älter als der
Start sind, die Planzeile den ersten Weg bestätigt und das Ergebnis eindeutig ist (erster Weg `worked`, oder `failed` und ein
späterer Weg `worked`). Alles andere steht als „OPEN“ mit Grund da. Die Ausgabe (`--json`) ist ein Vorschlag für `blind.json`
und wird nicht geschrieben. Test: `tests/test_blind_from_log.py`.

Die Messung prüft: Ein belegtes Spiel braucht eine vorher notierte Vorhersage. Kein Spiel steht in beiden Dateien, auch nicht im
weichen Teil von `games.json`. Offene Einträge zeigt sie mit der Vorhersage, die die Regeln heute treffen würden. Das Werkzeug
zählt Spiele aus `games` und `soft` als bekannt.

„Fehlerbild → Abhilfe“ bleibt in `StartDiagnosis`. Jede neue Abhilfe braucht einen Test aus einem Protokoll.

## 8. Worker-Pakete

Ein Paket nach dem anderen, jedes im eigenen Zweig auf `heinzel/testbau-04`, mit Tests aus den Protokollen der Testfälle. Die
Kette läuft am Ende jedes Pakets einmal.

| # | Paket | Modell | Inhalt | Tests |
|---|---|---|---|---|
| 1 | **Erfolg richtig zählen** (3.3), **erledigt 13.12. (dcad1c1a)** | Sonnet | Absturzberichte vor jedem Bestätigen, auch nach Ende durch den Spieler. Schwarzbild nur mit zweitem Zeichen. `summary` ohne `known` | StartRulesTest: Dead Island 2 (Bild, Absturzbericht nach 21 s, Ende durch den Spieler nach 172 s → nicht bestätigt) |
| 2 | **Diagnose → Leiter** (3.4, R3), **erledigt 13.12. (`claude/smarter-start-p2-04`)** | Sonnet | Leiter wächst um die genannte Ebene. `direct3D9Failed` nur für Spielprozesse. R3. Log-Zeile beim Hinzufügen | StartRulesTest/NextStart: Far Cry 3 (UplayWebCore-Zeilen zählen nicht, `farcry3.exe`-Fehler schon, WineD3D kommt dazu) |
| 3 | **Regeln als Daten** (7, R1, R2b, R5, R6), **erledigt 13.12. (`claude/smarter-start-p3-04`)** | Opus | `way-rules.json`, Auswertung in `fromFiles`, Berichte unter die Regeln, Sortenlernen ab gleicher Version, `build-profiles.py`, StartGuessTest liest die Datei | StartGuessTest-Pin 20 von 22. Kein Spiel mit getestetem Profil ändert seinen Weg |
| 4 | **Erkennung ausbauen** (3.1), **erledigt 13.12. (`claude/smarter-start-p4-04`)** | Sonnet | Ubisoft-32-Bit und Installer, `d3d12From` in `GameKind`, Probe `tests/StartGuessProbe` (keine Testreihe, nur lesen) zum Nachmessen auf dem Laufwerk | GameAnalysisTest mit Dateibäumen von Far Cry 3 und Guardians (nur Namen) |
| 5 | **Vorhang** (3.5), **erledigt 13.12. (`claude/smarter-start-p5-04`)** | Sonnet | Zähler und laufende Zeit, „langer erster Start“, dunkle Bühne bei Fenster-Lücken, Schirmebene bei Mac-Fassungen | GameStage-Tests aus den Zeilen von Dying Light und Deliver Us Mars |
| 6 | **Kleinpaket Migration** (Befund aus dem Gegenlesen), **erledigt 13.12. (`claude/smarter-start-p6-04`)**, zusammen mit 3.6 | Sonnet | `GameOptionsStore.migrated` (`Launcher.swift:388-402`): MetalFX `.automatic` statt `.on`, wenn kein Profil bekannt ist (Epic, `Profiles.swift:410` kennt nur Steam/GOG). Das Bildratenlimit des Profils nicht verlieren | MenuMigrationTest: Epic-Spiel mit „Ausgewogen“, Profil ohne MetalFX, Schön & flüssig aus |
| 4b | **Anti-Cheat und Starter aus FileDetectionRuleSets** (3.1, 3.6, Frage 1), **erledigt 13.12. (`claude/fdr-erkennung-04`)** | Opus | `[AntiCheat]` und `[Launcher]` als Datei mit Herkunft und MIT-Text, sichere Auswertung, Wirkung je System als Tabelle, Listen vor Dateien | FileDetectionTest mit Namensbäumen je Wirkung, `test_build_file_detection.py`, StartGuessTest 20 von 22 |
| 7 | **Starter, die nicht zeichnen** (3.4a), **gebaut 14.12. (`claude/paket7-starter-04`)** | Opus | Prozesse und Zeilen eines fremden Starters zählen nie für den Weg; der Start wartet auf das Spiel, der Vorhang sagt es und macht dem Fenster des Starters Platz; Zeitgrenzen; ein Starter-Problem ändert nie den Weg. AppDefaults und Writecopy nicht gebaut (erst nach H3) | StarterWaitTest (Far Cry 3, Anmeldung, Update, Starter endet ohne Spiel, Spiel ohne Starter, Fenster, Prozesse, Steams Protokoll), StartRulesTest |
| 8 | **Absturz und Standbild** (3.3a), **gebaut 14.12. (`claude/selbstheilung-04`)** | Opus | Absturzzeichen von Unity, Source, CryEngine, CrashRpt, echte macOS-Berichte; alle 20 s während der Beobachtung; Standbild aus GPU-Arbeit, Prozessorzeit, Frame-Zeilen und Fenster; Dying-Light-Fehlalarm geschlossen | SelfHealTest (Dateibäume, GPU-Proben, Standbild mit Treffer, Fehlalarmen, ohne Daten), GameStageTest (Protokollzeilen von Dying Light), LaunchHealthTest |

Paket 4 gebaut: Ubisoft Connect auch über die 32-Bit-Lader und die Installer (`GameAnalysis.launchers`, Merkmal `launcher`, in
`way-rules.json` als Bedingung nutzbar; noch keine Regel), `d3d12From` in `GameKind` (`GameAnalysis.d3d12Source`, Vorrang
`import`, `text`, `agility`, `program`; die Regeln lesen es nicht), drei weitere Anti-Cheat-Systeme nach eigenen Dateinamen
(EA AntiCheat, nProtect GameGuard, XIGNCODE3; PunkBuster bewusst nicht, es zählt nur online und steht in den Listen als `antiCheatOnline`; kein Code und keine Daten aus FileDetectionRuleSets, Frage 1 bleibt offen),
Probe `tests/StartGuessProbe/run.sh [--json] [Ordner …]` (liest nur, nennt Spiele nach Ordnername, kein Pfad). Die Quote bleibt
20 von 22, blind 0/0. Tests: `tests/GameAnalysisTest` mit den Dateibäumen von Far Cry 3 und Guardians (nur Namen).

Paket 4b gebaut (13.12., `claude/fdr-erkennung-04`): Die Abschnitte `[AntiCheat]` (16 Systeme, 22 Regeln) und `[Launcher]`
(10 Starter, 11 Regeln) aus `rules.ini` von FileDetectionRuleSets, Commit 243cf741, unverändert als `profiles/file-detection.json`
(`scripts/build-file-detection.py`, Formatversion 1, Herkunft in `source`), daneben `profiles/LICENSE-filedetectionrulesets`; beides
liegt im App-Bundle. Ausgewertet in `FileDetection.swift`:
- Nur ein kleiner Teil der Regex-Syntax gilt (Buchstaben, `^`, `$`, `(?:…)` mit `|`, `?`), kein `*`, `+`, `{}`, `.`, keine Klassen,
  kein Lookaround: kein katastrophales Zurückspringen möglich. Dazu höchstens 64 Wege und 200 Zeichen je Muster, 200 Regeln, Pfade bis
  400 Zeichen, 3 s je Spielordner. Eine kaputte, zu große oder neuere Datei heißt: keine Erkennung aus ihr, die eigenen Namen bleiben.
- Wirkung je System (`AntiCheatSystem.table`, Zahlen aus AreWeAntiCheatYet gesperrt/online):
  - sperrt: Treiber im Kern, EA AntiCheat, nProtect GameGuard, XIGNCODE3, Anti-Cheat Expert, Nexon Game Security (BlackCipher),
    AhnLab HackShield, NetEase Anti-Cheat Expert, Ricochet, TenProtect, Fredaikis, Vanguard (ohne Regel); Weg fest.
  - sperrt Spiele ohne Einzelspieler: Easy Anti-Cheat, BattlEye (wie heute); sonst der Hinweis; Weg fest.
  - nur online: PunkBuster. Hinweis wie bei Easy Anti-Cheat, das Spiel startet, der Weg bleibt frei: PunkBuster läuft nur, wenn ein
    Server es verlangt, und seine Server sind fast alle abgeschaltet. Alte Spiele wie Far Cry 3 brauchen die Leiter (R3, Paket 2).
  - harmlos: VAC (CS2 bleibt die Ausnahme nach App-ID in `build-profiles.py`).
  - noch offen: EQU8, AnyBrain, NetEase Yidun und jedes neue System. Keine Sperre, nur im Problembericht genannt.
- Die Listen gehen vor: Eine Sperre aus den Dateien gibt es nur, wenn weder Sperrliste noch Profil (auch `antiCheat: []`,
  `ownAntiCheat`, `notYet`) das Spiel kennt und AreWeAntiCheatYet es gar nicht führt. Dafür schreibt `build-profiles.py` den Index
  `antiCheatListed` (alle Spiele von AreWeAntiCheatYet, jeder Status) in die Liste. Ohne ihn sperren die Dateien nichts; die Sperren
  wirken also erst mit der nächsten signierten Liste. Startet Steam das Spiel ohne Anti-Cheat (`antiCheatOffArguments`), sperrt nichts.
- Starter aus der Datei zuerst, die eigene Liste aus Paket 4 dahinter. Mehr Starter heißen wie bisher: kein Warten auf „Kein Bild“,
  „braucht Internet“, eigenes Fenster im Vorhang.
- Die Quote bleibt 20 von 22, blind 0/0. Die Probe (`tests/StartGuessProbe`) liest die Datei des Repos und nennt Anti-Cheat mit Wirkung.
- Die Datei kommt auch über die signierte Liste (wie `way-rules.json`), damit neue Regeln ohne App-Version kommen: `build-profiles.py`
  schreibt sie als `"fileDetection"` in die Liste, geprüft mit `file_detection_problems` aus `build-file-detection.py` (Format, Größe,
  Grenzen, sichere Muster; eine ungültige Datei bricht den Bau ab), dazu den MIT-Text als `"fileDetectionLicense"`. Die App nimmt die
  Regeln der Liste, wenn sie dort alle gelten (`FileDetection.inProfileList`, dieselbe Prüfung wie für die eigene Datei, eine neuere
  Formatversion wird verworfen); sonst gilt die Datei im App-Paket, sonst die eigenen Namen. Haben beide Regeln, gilt wie bei den
  Wegregeln (`WayRules.pick`) die neuere: verglichen wird das Datum des Upstream-Commits (`source.commitDate`, `FileDetection.pick`).
  Bei gleichem Stand und ohne lesbares Datum gilt die Liste (seit 15.12.; vorher gewann die Liste immer, auch eine ältere).
  Ins Protokoll kommt eine Zeile je Laden („File detection: rules from the profile list (n)“ bzw. „… built in (n)“, mit „, newer than
  the profile list's“, wenn die Liste ältere hat). Wirkt erst mit der nächsten signierten Liste.

Paket 5 gebaut: Zeile „Versuch n von m“ (ab dem zweiten Weg, nie bei festem Weg oder Anti-Cheat) und die Zeit seit Play, ab 20 s
sekundenweise (`CurtainCount.swift`, eine kleine `TimelineView` in `GameBackdrop`); „Der erste Start dieses Spiels dauert ein paar
Minuten.“ vorher, wenn die Dateien es sagen (32 Bit auf WineD3D oder Unreal 3, noch kein Bild auf diesem Weg); die Lücke ohne Fenster
hält die dunkle Bühne wie bisher 10 s (`GameStage.endingPatience`, Thomas' Wahl vom 22.11. bleibt; ob die Lücke bei Deliver Us Mars länger ist,
misst H4, mehr nur mit seinem Ja); bei einer
Mac-Fassung zählt ein Fenster in Schirmgröße auf der Ebene des eigenen Schirms als Bild (`GameProcesses.showsWindow(ownScreen:)`,
aus `LibraryModel.ownScreenPicture`). Tests: `tests/GameStageTest` (Dying Light, Deliver Us Mars), `tests/CurtainCountTest`.

Paket 6 gebaut: Migration (`GameOptionsStore.migrated(profileLimit:)`, `ProfileStore.migrationFacts` löst Epic-Profile auf); CS2 als Anti-Cheat-Spiel
(`scripts/build-profiles.py`, Ausnahme nach App-ID, VAC sonst harmlos; die Liste ist nicht von Hand geändert, die Sperre wirkt mit der nächsten
signierten); 3.6: ein Profil-Weg steht bei Anti-Cheat schon vor allem anderen (`WayOrder.decide`), ohne ihn sagt die Spielseite „Nightforge
probiert hier nur einen Weg.“ (`AntiCheatWay`, vor dem ersten Start), und der Vorhang nennt am Ende, warum kein zweiter Versuch folgt
(`LaunchRepair.guarded`). Tests: `tests/AntiCheatWayTest`, `tests/GraphicsPresetTest`, `tests/test_build_profiles.py`.

Paket 3 vor 4 ist möglich, weil die Messung schon steht.

Paket 7 gebaut (14.12., `claude/paket7-starter-04`): Ein Spiel, das an einen fremden Starter übergibt (Ubisoft Connect, EA app,
Rockstar und die anderen aus der Starter-Erkennung), wird nicht mehr als Fehlstart gewertet, solange nur der Starter läuft.
- Prozesse trennen (`StarterWait.swift`, `Starters`): Programme der Starter nach Ordner und Namen, nie eines im Spielordner. Sie zählen
  nicht als Spielprozess (`GameProcesses.runsFrom`, auch wenn ihr Arbeitsordner der Spielordner ist), werden nicht mit dem Spiel beendet
  (`targets`), und ihre Zeilen in wine.log zählen für keinen Grafikfehler (`LogProcesses.withoutStarters`, in `GameLog.graphicsFailed`,
  `direct3D9Failed` und der Diagnose nach dem Fehlstart). Far Cry 3: der DXVK-Fehler von `UplayWebCore.exe` führt zu keinem Weg mehr.
- Warten auf das Spiel (`LibraryModel.waitThroughStarter`, `StarterWait.look`): Ist das Spiel weg und hat ein Starter den Start (seit
  Play gestartet, oder der Starter des Spiels zeigt ein Fenster), wartet der Start. Der Vorhang sagt „Warte auf Ubisoft Connect …“.
  Zeigt der Starter ein Fenster (Anmeldung, Update), legt sich der Vorhang darunter, der Zeiger kommt, das Fenster bekommt den Fokus:
  „Ubisoft Connect fragt etwas“. B oder Esc führen sofort zurück (`CurtainEscape.Reason.starterOpen`), die Leiste nennt es nach 30 s.
  Kommt das Spiel wieder, wird es von da an gewertet wie jeder Start, mit Selbstheilung. Bei Spielen mit erkanntem Starter folgt der
  Start dem Spiel bis zum Bild (`followsToPicture`, höchstens 10 min), damit eine späte Übergabe (Far Cry 3 nach Steams
  Installationsskripten) auch erkannt wird. Fenster des Starters neben einem laufenden Spiel ohne Bild: der Vorhang macht Platz.
- Zeitgrenzen (`StarterWait`): 15 s, bis der schon offene Starter des Spiels zeigen muss, dass er den Start hat; 3 min ohne Fenster
  und ohne Spiel; 30 min mit Fenster; 20 s ganz weg (Neustart nach Update); 2 s Spielraum für „seit Play gestartet“.
- Leiter: Ein Starter, der endet oder zu lange braucht, ergibt ein Wort auf dem Vorhang und auf der Spielseite, einen Eintrag „ended“
  ohne Weg in der Statistik und keinen Wegwechsel; Steams kurze Sitzung beim nächsten Play zählt nicht (`LaunchHealth.handedToStarter`).
  Scheitert das Spiel an eigenen Zeilen oder Dateien (Absturzbericht, eigener Grafikfehler), gilt wie bisher die Leiter.
- Nicht gebaut: d3d9 von Wine für die Starter-Prozesse (AppDefaults) und Writecopy aus 3.4a. Erst wenn H3 zeigt, dass das Fenster von
  Ubisoft Connect nicht zeichnet. Nightforge beendet keine Starter-Prozesse.

## 9. Nur live prüfbar (Block H in LIVETEST-0.4.md)

- H1: Dead Island 2 auf D3DMetal mit Paket 1. Der Absturzbericht wird gefunden, der Weg nicht bestätigt, der nächste Play
  nimmt `dxmt -dx11`.
- H2: REANIMAL auf D3DMetal (R1 sagt das voraus, nie probiert).
- H3: Far Cry 3 mit WineD3D, danach Ubisoft Connect mit d3d9 von Wine: Zeichnet das Fenster, startet das Spiel? Seit Paket 7 dazu:
  der Vorhang wartet auf Ubisoft Connect statt auf einen anderen Weg, macht der Anmeldung Platz, und der Weg bleibt.
- H4: Deliver Us Mars: Fenster-Lücke im Protokoll und die dunkle Bühne.
- H5: Dying Light: kein Fehlalarm mehr.
- H6: Batman: Vorhang mit laufender Zeit, und was Steam beim ersten Start fragt.
- H7: Laufwerk „Games“ einhängen, Probe laufen lassen (`tests/StartGuessProbe/run.sh --json /Volumes/Games`). Die Fixture wächst nur um Spiele mit
  belegtem Weg (14.12.: 24 Einträge, 22 gezählt, dazu Gunman Contracts als weicher Beleg; 40 ist nicht erreichbar), die Quote wird
  neu gemessen. Gunman Contracts einmal spielen: mit `worked` nach der strengen Zählung wechselt es von `soft` nach `games`.
  `d3d12From` bei Just Cause 4, Overwatch und Guardians.
- H8: Ein neues Spiel ohne Profil, erster Start mit dem Testbau. Erststart-Statistik und Quote.
- H9: Blinder Teil der Messung: Vorhersage aus der Planzeile notieren, dann spielen, dann eintragen (7). Nach dem Spielen:
  `python3 tests/StartGuessProbe/blind-from-log.py` und die klaren Fälle prüfen.
- H11: Anti-Cheat und Starter aus FileDetectionRuleSets (Paket 4b): Probe auf dem Laufwerk, Lizenz in den Einstellungen, Sperre erst
  mit der Liste, die `antiCheatListed` trägt.
- H12: Absturz und Standbild (Paket 8): Unity ohne Fehlalarm, Dead Island 2 im laufenden Spiel erkannt, keine Standbild-Zeile bei
  Ladebildschirm, Zwischensequenz, Menü, Overlay und Anti-Cheat. H1 und H5 haben dazu je einen Punkt.
- H13: Wege aus Berichten auf der Leiter (3.2): ein Spiel mit DirectX 12 neben Vulkan oder OpenGL ohne DirectX 11 und einem
  Bericht für D3DMetal bekommt D3DMetal als letzten Weg, der erste bleibt; bei den Spielen der Messung kommt nichts dazu.

## 10. Fragen an Thomas

1. **FileDetectionRuleSets (MIT) ausliefern?** (Entschieden 13.12.: „Ja, ausliefern“, gebaut in Paket 4b.) Die Anti-Cheat- und Starter-Regeln (rund 26 Muster) mit MIT-Hinweis in der
   Lizenzliste übernehmen? Sie erkennen 16 statt 2 Anti-Cheat-Systeme und Ubisoft Connect bei älteren Spielen. Ohne das Ja
   schreiben wir eine eigene, kleinere Liste.
2. **Berichte unter die Datei-Regeln?** (Entschieden 13.12.: ja, R5 gebaut in Paket 3. Ein auf diesem Mac belegter Weg und ein
   getestetes Profil für genau dieses Spiel bleiben darüber.) Gemessen trifft „Regeln zuerst, Berichte nur ohne Datei-Befund“ 20 von 22. Mit den
   Berichten davor wie heute sind es 15 von 22. Die Berichte bestimmen dann mit, aber nicht mehr zuerst.
3. **Bei Unreal ab 4.26 zuerst D3DMetal?** (R1 gebaut in Paket 3. Die Darstellung „Composited“ statt „Direct“ steht als eigener
   Leistungspunkt in `docs/TODO.md`.) D3DMetal startet dort sicherer (5 Spiele mehr beim ersten Versuch), zeichnet aber
   oft „Composited“ statt „Direct“. Die Alternative: weiter DXMT `-dx11` zuerst, mit fünf Fehlgriffen in 22 und dem nächsten Weg
   erst nach dem Fehlstart.

4. **Nach Absturz oder Standbild selbst neu starten?** (Offen, 14.12., 3.3a.) Heute zählt ein Absturzbericht oder ein Standbild nach
   dem Bild nur für den nächsten Start: Nightforge beendet nichts, der Spieler sieht das schwarze Fenster, bis er es schließt, und erst
   sein nächstes Play nimmt den nächsten Weg. Die Alternative: Nightforge beendet das Spiel selbst und startet sofort den nächsten Weg,
   der Vorhang zeigt „Versuch 2 von 3“. Schneller für den Spieler, aber ein Fehlalarm kostet dann einen laufenden Spielstand. Vorschlag:
   erst nach H12 entscheiden, und wenn ja, zuerst nur bei Absturzberichten (kein Fehlalarm bisher), nicht beim Standbild.

5. **Mehrmals schnell über Nightforge beendet: weiter zum nächsten Weg?** (Offen, 20.12., 2.6.) Wer ein Spiel dreimal in Folge
   kurz nach dem Start über Nightforge beendet, sieht vielleicht jedes Mal ein schwarzes Bild, oder er schaut nur kurz hinein. Heute
   ändert das nichts. Vorschlag: so lassen, bis H14 zeigt, ob es vorkommt.
6. **Dreimal früh über das Menü des Spiels beendet:** Soll das einen bewiesenen Weg weiter seinen Platz kosten? Es fängt Spiele, die
   nach einem Update von selbst enden (GTFO), trifft aber auch, wer dreimal nur kurz hineinschaut. Vorschlag: so lassen.

## 11. Was bewusst nicht kommt

- Kein Probelauf, kein Start ohne Play.
- Keine Liste je Spiel als Ersatz für Regeln. Profile bleiben für das, was keine Regel abdeckt.
- Keine Übernahme fremder Daten ohne Lizenzklärung (FDR geklärt und übernommen in Paket 4b; CrossOvers Datenbank ist nicht offen).
- Kein Lernen über Macs hinweg. Was ein Mac lernt, bleibt dort, außer es geht als Regel über die signierte Liste.

## 12. Erster Weg aus den Dateien: Stand, Lücken, Selbsttest (23.12.2026, `smart-start-04`)

Auftrag: Ein Windows-Spiel, das Nightforge noch nie gestartet hat, soll beim ersten Mal richtig starten, allein anhand seiner
Dateien. Dieser Abschnitt beschreibt den Stand auf einer Seite (12.1), belegt die Lücken (12.2), entwirft das Zusammenspiel von
Selbsttest und Spieldateien (12.3), nennt das Gebaute (12.4) und die Spielstarts, die am meisten verraten (12.5). Gemessen auf dem
M5 Pro, winecx 4.7.3, über die 26 installierten Windows-Spiele; kein Spiel wurde dafür gestartet.

### 12.1 Wie heute aus Dateien ein erster Weg wird

**Lesen** (`GameAnalysis.analyze`, bis vier Ordner tief, unter 2 s je Spiel, am längsten Just Cause 4 mit 1,7 s):

| Merkmal | Quelle in den Dateien |
|---|---|
| DirectX-Schnittstellen | Importe des Programms, das der Store startet; bei Unreal das `-Shipping`-Programm; sonst das größte Programm; Namen im Programmtext (`D3D12CreateDevice`); Agility SDK (`D3D12Core.dll`); Programme und Bausteine daneben (`apisBeside`) |
| Engine und Version | Unreal aus der Versionsangabe des Programms; Unity an `UnityPlayer.dll` oder am Datenordner des Programms, die Version aus dem Kopf der Datendatei; alles andere heißt „other“ |
| 32 oder 64 Bit | Kopf des größten Programms, das kein Installationsprogramm ist |
| Bausteine | Dateinamen und Importe (DLSS, FSR, XeSS, Streamline, PhysX, Bink, Wwise, Reflex-Modul) |
| Starter, Anti-Cheat | Dateinamen nach der Liste aus FileDetectionRuleSets |

**Entscheiden** (`LaunchHealth.decide`, `startWays`; ausführlich in 7), stärkste Quelle zuerst:

1. Profil, auf einem Mac getestet (`profiles/mac.json`, `source` „mac“).
2. Beleg auf diesem Mac: eine bestätigte oder angefangene Leiter des Spiels bleibt, solange seine Dateien dieselbe Sorte zeigen.
3. Ungetestetes Profil mit Weg aus der Community-Liste.
4. Die erste Wegregel, die gilt (`profiles/way-rules.json`: R1, R2b). Nie bei Anti-Cheat.
5. Ein Bericht (Highball, PCGamingWiki „nur DirectX 12“, AppleGamingWiki), nur wo die Dateien keine Schnittstelle zeigen (R5).
6. Der eingebaute Befund aus den Dateien (`fromFiles`: DirectX 12 ohne DirectX-11-Schalter → D3DMetal; nichts gefunden und
   64 Bit → D3DMetal; nichts gefunden und 32 Bit → die Wege eines alten DirectX-9-Spiels).
7. Die übliche Leiter (DXMT zuerst; nur DirectX 9 → WineD3D; Unreal und Unity mit ihrem DirectX-11-Schalter).

Dahinter, ohne den ersten Weg zu bestimmen: Verwandte Spiele (Sortenlernen R6, nur gleiche Engine-Version und gleiche
Schnittstellen) ordnen die Wege hinter dem ersten und wählen ihn nur, wo er bloß der übliche ist (7). Wege aus Berichten kommen
ans Ende der Leiter. Der Selbsttest (`WayCheck`) stellt einen Weg, der zweimal durchfiel, bei nie gestarteten Spielen hinter die
anderen. Abhilfen vorab (`StartRecipe.ahead`, Abhilfe-Regeln der Liste) ändern den Weg nicht, nur was er mitbekommt.

**Wo sich die Quellen widersprechen können**, mit dem Stand vom 23.12.:

| Paar | Wer gewinnt | Gemessen |
|---|---|---|
| getestetes Profil gegen Beleg auf diesem Mac | das Profil | 8 Messspiele haben ein getestetes Profil mit Weg (`profiles/mac.json`); jedes nennt einen belegten Weg |
| ungetestetes Profil gegen Wegregel | das Profil | heute leer: alle 13 Profile mit Weg in `profiles.json` sind auf einem Mac getestet (748 Einträge, 541 nur Anti-Cheat, 189 nur Zutaten) |
| Wegregel gegen Bericht | die Regel | Highball allein nennt bei 6 von 11 Messspielen einen belegten Weg, AppleGamingWiki bei 0 von 2; darum zählen Berichte nur ohne Datei-Befund |
| Wegregel R2b gegen „Dateien zeigen DirectX 12“ | R2b, außer PCGamingWiki nennt nur DirectX 12 | die Ausnahme trägt genau ein Spiel (Guardians). PCGamingWikis „nur 12“ heißt bei 6 Messspielen dreimal belegt „braucht DirectX 12“ (Hogwarts, Guardians, The Last Caretaker), zweimal nicht (Dead Island 2 und REANIMAL laufen mit DirectX 11), bei Wukong ist es offen |
| Beleg auf diesem Mac gegen neue Dateien | die Dateien: Ein Beleg gilt für die Leiter, für die er gemerkt wurde (`LaunchHealth.saved`). Bauen die Dateien andere Wege, beginnt das Spiel neu | OxyRail: bis 12.12. bekannt auf `dxmt`; seit die Dateien das Agility SDK zeigen, `dxmt -force-d3d11`, am 21.12. als nie gestartet (`known: false`) |
| Selbsttest gegen Wegregel | der Selbsttest, nur bei nie gestarteten Spielen ohne Profil | noch kein Fall |
| Sortenlernen gegen üblichen Weg | das Sortenlernen, nur bei drei nahen Verwandten | in der Messung ändert es keinen Treffer (21 von 22 mit und ohne) |

### 12.2 Lücken und Widersprüche, jeweils mit Beleg

1. **Die Quote ist an den Spielen gemessen, aus denen die Regeln stammen.** Neue Zeile in `tests/StartGuessTest`: „jedes Spiel
   ohne sich selbst“. Eine Regel entscheidet dort nur, wenn zwei andere Messspiele sie tragen, und eine Versionsgrenze liegt beim
   niedrigsten davon. Ergebnis **18 von 22** statt 21 von 22. Es fallen Just Cause 4 und Overwatch (R2b ruht auf genau diesen
   beiden; ohne das eine steht die Regel nicht) und It Takes Two (die Grenze 4.26 in R1 stützt allein dieses Spiel).
2. **Blind, also vorhergesagt vor dem Start: 2 von 3.** Kingdom Come (dxmt, Treffer), Hydroneer (d3dmetal nach R1 bei Unreal
   4.26, Treffer: Bild nach 20 s, Ø 54 FPS, 22.12.), My Time at Sandrock (Fehlgriff, seither Abhilfe-Regel). Hydroneer ist der
   erste Beleg für die Grenze 4.26, der nicht aus der Lernmenge kommt. Drei Spiele sind keine Quote, nur ein Anfang.
3. **Die Messung zählte Merkmale, die die App nicht mehr liest.** OxyRail stand mit „nur DirectX 11“ und den Wegen `dxmt`, `dxvk`
   in der Fixture; seit 21.12. zeigen die Dateien DirectX 11 und 12, und der erste Weg ist `dxmt -force-d3d11`. Diesen Weg
   kannte die Fixture nicht als belegt: Der Treffer für OxyRail galt einem Weg, den die App nicht mehr wählt. REANIMAL und Far
   Cry 3 standen ebenfalls mit alten Merkmalen da, ohne Folgen für den Weg. Werkzeug dagegen: `tests/StartGuessProbe/drift.py`
   (12.4).
4. **Ein Installationsprogramm konnte als „das Spiel“ gelten.** Bei 2 von 26 Spielen war das größte Programm im Ordner eines
   (Batman: `redist/PhysX_…_SystemSoftware.exe`, Far Cry 3: `Support/dotNetFramework/…/netfx35_ia64.exe`). Breite, Engine-Version
   und Programmtext wären von dort gelesen worden. Bei beiden stimmte die Breite zufällig. Zwei erfundene Ordner in
   `tests/GameAnalysisTest` zeigten den Fehler in beide Richtungen (32-Bit-Spiel als 64 Bit, 64-Bit-Spiel als 32 Bit, das dann
   auf WineD3D statt D3DMetal begonnen hätte). Behoben (12.4).
5. **Unity vor 2017.2 wurde nicht als Unity erkannt.** Diese Fassungen haben keine `UnityPlayer.dll`, die Engine steckt im
   Programm. Auf diesem Mac betraf es 1 von 4 Unity-Spielen: „Hold the door!“ stand als „other“ mit OpenGL allein da. The Forest
   (5.6) wurde nur erkannt, weil seine VR-Fassung im selben Ordner die DLL mitbringt. Ohne die Erkennung fehlen Unitys DirectX 11,
   die Version für das Sortenlernen und das Wissen, dass ein Fenster vor dem Spiel (Unitys Einstellfenster) kein Fehlstart ist.
   Behoben (12.4).
6. **„other“ ist die größte Sorte und die, über die Nightforge am wenigsten weiß.** 11 der 26 installierten Spiele haben keine
   erkannte Engine (God of War Ragnarök, Just Cause 4, Kingdom Come, Metal Gear Solid V, Anno 2070, Far Cry 3, Die Siedler 7,
   Alan Wake, Mafia II, Counter-Strike 2, Overwatch). Für sie gibt es nur R2b und die übliche Leiter; das Sortenlernen findet
   dort keine Verwandten, weil ihm die Engine-Version fehlt.
7. **Draußen fehlt die DirectX-Liste von PCGamingWiki** (PR 40 unsigniert). Ohne sie startet Guardians zuerst auf DXMT und
   wechselt nach dem Fehlerfenster; die Quote ist dort 20 von 22. Bekannt, hier nur der Vollständigkeit halber.
8. **Kompilierte Shader lassen sich bei den meisten Spielen nicht lesen** (12.3): vollständig bei 1 von 24, Tessellation bei 1
   von 24. Eine Regel „braucht Tessellation“ lässt sich darauf nicht bauen.

### 12.3 Selbsttest und Spieldateien zusammen

Der Selbsttest sagt, was ein Weg auf diesem Mac kann (Gerät, Bild, sechs Shader-Szenen, Sperren; Tessellation als siebte Szene,
die heute auf DXMT 0.80 nichts zeichnet und auf D3DMetal 3.0 abstürzt). Die Dateien sollen sagen, was ein Spiel braucht. Passt
beides zusammen, müsste kein Spiel auf einem Weg beginnen, dem ein Teil fehlt.

**Was sich aus Dateien lesen lässt** (24 installierte Spiele ohne Anti-Cheat, nur gelesen, 23.12.):

| Merkmal | lesbar bei | wie | Urteil |
|---|---|---|---|
| DirectX-Schnittstelle | 26 von 26 (mit dem Startbefehl des Stores) | Importe, Programmtext, Agility SDK; bei Unity die Vorgabe der Engine | zuverlässig |
| Engine und Version | 15 von 26 (11 Unreal, 4 Unity; vor dem 23.12. 3 Unity) | Versionsangabe, Unity-Datenkopf | zuverlässig, wo es Unreal oder Unity ist; die übrigen 11 bleiben „other“ |
| 32/64 Bit | 24 von 24 stimmen mit dem Spielprogramm überein (die zwei Spiele mit Anti-Cheat nicht geöffnet) | Programmkopf des größten Programms; bei Dead Island 2 ist das gestartete Programm ein 32-Bit-Starter, das Spiel hat 64 Bit | zuverlässig |
| Bausteine, Starter, Anti-Cheat | alle | Dateinamen | zuverlässig; die Fassung eines Bausteins nicht |
| Shader-Fassung nach Dateinamen | 5 von 24 | `RefShaderCache-PC-D3D-SM3` (Unreal 3: Batman, Dishonored), `ShadersDX11_F.shader_bundle` (Just Cause 4), `PCD3D_SM5`/`PCD3D_SM6` im Paket-Index von Unreal 5 (Palworld, REANIMAL; bei Wukong verschlüsselt) | billig (unter 1 s), aber selten; bei Unreal 4 sagt `SM5` nichts |
| Shader-Fassung nach Inhalt | vollständig 1 von 24, Bruchstücke bei 5 | DXBC-Container suchen und ihre Teile lesen (`SHDR` = SM4, `SHEX` = SM5, `DXIL` = SM6) | nicht zuverlässig: Unreal packt und verschlüsselt, Unity legt nur Rechen-Shader offen ab, God of War hat ein eigenes Format (416 MB, kein lesbarer Container) |
| Tessellation, Geometrie-Shader | 1 von 24 | Stufe im Kopf jedes Shaders | nicht zuverlässig; nichts gefunden heißt nichts |
| Raytracing, Mesh-Shader, nötige Fassung von DirectX 12 | 0 | – | nicht lesbar |

Der eine volle Fund: **Just Cause 4 bringt 1.825 DirectX-11-Shader mit, darunter 7 Hull-, 29 Domain- und 10 Geometrie-Shader.**
Es ist das erste Spiel, bei dem belegt ist, dass es Shader für Tessellation mitbringt, und es läuft belegt auf DXMT 0.80
(`docs/laeuft/LAEUFT.md`, 4 von 4). Ein fehlender Teil heißt also nicht „startet nicht“: Das Spiel zeigt ein Bild, es fehlen
allenfalls Flächen. Ob welche fehlen, hat noch niemand angesehen; unser Maß „Bild steht“ sieht es nicht. Die knappe Suche (nur Dateien mit „shader“ im Namen, je höchstens 64 MB) kostet unter 0,3 s je Spiel und
findet genau diesen einen Fall; die breite Suche über die größten Dateien kostet bis 9,5 s und findet nicht mehr.

Gegenprobe an den 12 Messspielen mit einem belegten Fehlweg: Die Schnittstelle erklärt fünf (Alan Wake und Mafia II bekommen
außerhalb von WineD3D kein DirectX-9-Gerät; Hogwarts, Guardians und The Last Caretaker brauchen DirectX 12). Bei den übrigen
sieben sind es Abstürze und Hänger ohne Merkmal in den Dateien (Dead Island 2, Overwatch und GTFO auf D3DMetal, Control, It Takes
Two, Left 4 Dead 2, The Forest). Ein Shader-Merkmal ist bei keinem als Ursache belegt.

**Entwurf**, in dieser Reihenfolge, jede Stufe für sich nützlich:

1. **Der Selbsttest meldet Fähigkeiten statt nur „Weg in Ordnung“.** Je Weg eine Menge: `d3d11`, `d3d12`, `geometry`,
   `tessellation`, `compute`, später `sm6` und 32 Bit. Tessellation läuft als Szene mit, ohne den Weg durchfallen zu lassen. Die
   Zeilen dafür schreibt `way-check.exe` schon; es fehlt nur, sie je Stand zu merken.
2. **Die Dateien melden Bedarf nur, wo er bewiesen ist.** Eine Menge derselben Wörter, aus der Schnittstelle (immer) und aus
   offen liegenden Shadern (selten). „Unbekannt“ ist der Normalfall und ändert nichts. Gelesen mit der knappen Suche, nicht beim
   Start der App.
3. **Abgleich wie heute bei `avoid`:** Fehlt einem Weg etwas, das das Spiel bewiesen braucht, steht er hinter den Wegen, die es
   können. Er bleibt auf der Leiter. Gleiche Grenzen wie beim Selbsttest: nur nie gestartete Spiele, nie gegen ein Profil, einen
   Beleg, die Wahl des Spielers oder bei Anti-Cheat.
4. **Was ein Weg nicht kann, steht im Beleg des Starts** (`start-evidence`, bleibt auf dem Mac). Kommt DXMT 0.81, ist damit
   bekannt, welche Spiele noch einmal angesehen werden sollten.

Stufe 3 hebt die Erststart-Quote heute nicht: Kein belegter Fehlstart hängt an einem Shader-Merkmal, und nur ein Spiel zeigt
seine Shader. Der Nutzen liegt bei Bildfehlern, die heute niemand bemerkt, und bei der Entscheidung über DXMT 0.81. Gebaut ist
davon nichts: `WayCheck.swift` und `wrapper/way-check.c` gehören gerade einer anderen Session.

### 12.4 Gebaut am 23.12. (ohne Spielstart messbar)

| Was | Wo | Wirkung |
|---|---|---|
| Installationsprogramme zählen nicht als Spielprogramm (ganze Ordnernamen: `redist`, `directx`, `dotnetframework`, …) | `GameAnalysis.inInstallerFolder`, `tests/GameAnalysisTest` | Probe über 26 Spiele vorher und nachher: Merkmale und erster Weg bei allen gleich; zwei erfundene Fälle jetzt richtig |
| Unity ohne `UnityPlayer.dll` am Datenordner des Programms erkennen (`<Programm>_Data/globalgamemanagers`, `data.unity3d`; ältere mit `mainData` nicht, sie können DirectX 9 zeichnen) | `GameAnalysis.hasUnityData`, `tests/GameAnalysisTest` | Probe: eine Änderung, „Hold the door!“ von „other, OpenGL“ zu „Unity 5.6, DirectX 11“, erster Weg gleich (dxmt); 4 von 4 Unity-Spielen erkannt statt 3 |
| Zählung „jedes Spiel ohne sich selbst“, Untergrenze 18 | `tests/StartGuessTest` | eine neue Regel, die nur zu ihren eigenen Lernspielen passt, hebt diese Zahl nicht |
| Offene Vorhersagen für nie gestartete Spiele; sie müssen vollständig sein und bleiben stehen, wenn sich die Regeln ändern | `fixtures/blind.json`, `tests/StartGuessTest` | Hydroneer als belegter Treffer; offen: ASTRONEER, Palworld, God of War Ragnarök, Anno 2070, Die Siedler 7 |
| Messspiele gegen die installierten Spiele halten | `tests/StartGuessProbe/drift.py`, `tests/test_start_guess_drift.py` | OxyRail, REANIMAL, Far Cry 3 nachgeführt; heute keine Abweichung mehr |

| Messung | vorher (c007163b) | nachher |
|---|---|---|
| 0.4 wie in der App | 21/22, daneben The Forest | 21/22, daneben The Forest |
| ohne PCGamingWiki-Angabe (draußen) | 20/22 | 20/22 |
| jedes Spiel ohne sich selbst | nicht gemessen | 18/22 |
| blind | 1/2 | 2/3, 5 offen |
| weicher Beleg | 1/1 | 1/1 |
| Weg und Abhilfe | 11/11 | 11/11 |

Kein neuer Weg und keine neue Wegregel: Kein Kandidat hat zwei Spiele für sich (R4 eines, R7 eines mit Lauf und eines nur in den
Dateien). Belegte Wege sind unverändert.

**Für 0.4.0:** Alles aus dieser Tabelle ist im Stand für 0.4.0. Neues Verhalten ohne eigenen Spielstart ist davon nur die Erkennung von
Unity ohne `UnityPlayer.dll`: Der erste Weg bleibt, die Leiter dahinter wächst von DXMT allein auf DXMT, DXVK und D3DMetal.

### 12.5 Spielstarts, die am meisten verraten

Nur installierte Spiele. Die Vorhersage steht jeweils schon in `fixtures/blind.json` oder in der Messung.

| Rang | Spiel | Vorhersage | Frage, die der Start beantwortet |
|---|---|---|---|
| 1 | Palworld (Unreal 5.1; am 27.12. auf `dxmt -dx11` gelaufen, D3DMetal offen) | d3dmetal (R1) | Hält R1 bei Unreal 5.1? Das Paket bringt Shader für DirectX 11 und 12 mit. Ein zweiter Start auf `dxmt -dx11` zeigt, ob R7 ein zweites Spiel bekommt oder fällt |
| 2 | God of War Ragnarök (eigene Engine, nur DirectX 12, nie gestartet) | d3dmetal (Datei-Befund) | Erstes blindes Spiel der Sorte „other“ mit DirectX 12 allein. Reichen die Abhilfen vorab bei Streamline, DLSS und XeSS? |
| 3 | Just Cause 4 auf dxmt, mit Blick ins Bild | dxmt (R2b, belegt) | Fehlen Flächen, weil DXMT 0.80 keine Tessellation zeichnet? Das entscheidet, wie dringend DXMT 0.81 ist. Danach ein Start auf D3DMetal: Stürzt es dort ab, hätte R2b eine Ursache statt einer Liste |
| 4 | ASTRONEER (Unreal 4.27) | d3dmetal (R1), vorhergesagt 22.12. | Dritter blinder Punkt für R1. Vorher muss Thomas einmal Steams Lizenzfenster annehmen |
| 5 | Gunman Contracts (Unity 6 mit Agility SDK) | `dxmt -force-d3d11` | Ein Start nach strenger Zählung macht aus dem weichen Beleg einen harten: 23 gezählte Spiele, und OxyRail bekommt einen Verwandten |
| 6 | Anno 2070 oder Die Siedler 7 (Ubisoft Connect) | dxmt, wined3d | Kommt ein Spiel hinter Ubisoft Connect überhaupt ins Bild? Hängt am offenen Punkt „Ubisoft-Connect-Fenster“ |

Nach jedem Start: `works`, `fails` und `proof` in `blind.json` eintragen, die Vorhersage nicht anfassen.
