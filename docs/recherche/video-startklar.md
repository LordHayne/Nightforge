# Volle Bibliothek, müder Abend: ein Video und was es für Nightforge heißt

Stand 28.12.2026, Zweig `claude/video-startklar-05-7f601e` (Codestand `9332f1d7`). Nichts gebaut, nichts gestartet.

Video: [„Gib mir 15 Minuten und du hast wieder Bock auf deine Spiele“](https://www.youtube.com/watch?v=Of_fZ-pnPt4), BLINDFLECK GAMING,
8.12.2026, 14:16 Minuten. Gelesen ist das ganze Transkript, angesehen sind sechs Stellen im Bild. Dazu ein Papier von Claude Web zum selben Video
(„Startklar“, „Heute Abend“, „Startklar machen“), geschrieben ohne Kenntnis des Codes. Es liegt nicht im Repo.

## Das Wichtigste

- **Das Video handelt vom Aussuchen, nicht vom Starten.** Wer abends müde ist, scheitert an zu viel Auswahl und an der Mühe, ein neues Spiel
  anzufangen. Abstürze, Kompatibilität oder ein Status je Spiel kommen nicht vor.
- **Nightforge kommt dem schon entgegen.** Es öffnet auf der Startseite mit höchstens zwölf Spielen statt in der Bibliothek, und im Fokus steht
  laut Code das zuletzt gespielte.
- **Die Drei-Spiele-Regel geht in Nightforge laut Code heute schon,** ohne Bau: drei Spiele anheften, „Zuletzt gespielt“ ausschalten. Mehr bringt der zweite
  Hebel des Videos, die Mühe des Einstiegs vom Feierabend fernzuhalten.
- **Das Papier zieht an zwei Stellen in die Gegenrichtung.** Drei neue Plätze sind mehr Auswahl, und der Teststart mit Rückfrage berührt zwei
  Entscheidungen von Thomas.
- **Lohnend ist, was abends noch im Weg steht:** Updates, Grafikeinstellungen im neuen Spiel, die Frage „Wie lief es?“ nach jeder Runde.

**Entschieden (Thomas 28.12.: „Ja, so übernehmen“):** 1, 2, 3 und 5 kommen in 0.4.x, 4 zuerst als Entwurf für 0.5. Alles nach 0.4.0, die Punkte stehen in `docs/ROADMAP.md` und `docs/TODO.md`.

## Die Drei-Spiele-Regel und die zwei anderen Hebel (12:03 bis 13:32)

**Was das Video meint.** Man legt von Hand eine Favoritenliste mit genau drei Spielen an und sieht abends nur noch die. Die drei stehen dafür, wie viel Zeit
und Kraft man gerade hat:

- **Story:** das große Spiel für freie Tage, also gerade nicht für den müden Werktag.
- **Schnell:** 20 Minuten, ohne nachzudenken.
- **Komfort,** im Ton „Wohlfühlspiel“: das vertraute Spiel ohne „Lern-Steuer“. So nennt das Video (10:12) die Mühe, Tasten, Regeln und Welt erst zu
  lernen. Beim alten Stammspiel fällt sie weg.

**Wie es das begründet.** Mit den Marmeladen: weniger Auswahl, weniger Druck. Verglichen wurden dort aber 6 und 24 Sorten, nicht 3 und 100 Spiele. Warum
gerade drei, sagt das Video nicht. Zum Komfort nennt es eine Interviewstudie von 2012 darüber, warum Menschen Bücher, Filme und Orte bewusst
wieder aufsuchen. Um Spiele ging es dort nicht, und die „Lern-Steuer“ ist ein Wort des Videos.

**Was das Papier daraus macht.** Drei feste Plätze unter „Weiterspielen“. Das Weglassen, der Kern der Regel, geht dabei verloren: Alles Bisherige bleibt
stehen, drei Plätze kommen hinzu. „Story“ rutscht vom freien Tag in „Heute Abend“.

**Wie sie zu Nightforge passt:**

| In Nightforge | Was es zur Regel beiträgt | Was fehlt |
|---|---|---|
| „Weiterspielen“ | Zeigt die laufende Story und das schnelle Spiel zwischendurch von selbst, ohne Pflege | Ein Stammspiel, das 90 Tage ruht, fällt heraus (`Navigation.swift:96`) |
| Anheften | Drei Spiele vorn, in eigener Reihenfolge. Ist „Zuletzt gespielt“ aus (Einstellungen, Startseite), bleiben nur sie, laufende Downloads und „Alle Spiele“ | Nur für Spiele auf dem Mac (`LibraryModel.swift:5958`) |
| „Später spielen“ | Vorrat für den freien Tag | Kann beliebig lang werden, steht ab Werk nicht auf der Startseite |
| „Heute“ in „Entdecken“ | Nichts, es zeigt bis zu fünf Spiele, die man noch nicht hat | Kein Platz für die Regel: Vor dem Kaufen statt Spielen warnt das Video (8:08) |

**Die drei Hebel im Vergleich:**

| Hebel | Rat des Videos | Was Nightforge tun kann | Nutzen |
|---|---|---|---|
| 1. Drei Spiele (12:03) | Auswahl klein halten | Das meiste ist da. Offen ist das ruhende Stammspiel (Vorschlag 4) | klein |
| 2. Einstieg vom Feierabend trennen (12:33) | Ein neues, komplexes Spiel nie am müden Werktag beginnen, die erste Stunde auf einen freien Vormittag legen | Den technischen Teil dieser Stunde abnehmen (Vorschläge 1, 2 und 5). Steuerung und Einführung bleiben beim Spieler | **am größten** |
| 3. Zehn Minuten genügen (13:05) | Eines der drei starten und ohne schlechtes Gewissen aufhören dürfen | Schnell hinein, ohne Fragen heraus (Vorschlag 3), keine Uhr | mittel |

**Urteil.** Als eigene Gewohnheit ist die Regel vernünftig, und wer sie mag, hat sie mit dem Anheften. Drei feste Plätze würde ich nicht bauen: Sie wollen nach
jedem beendeten Spiel neu belegt werden, während „Weiterspielen“ von selbst stimmt. Für „Schnell“ könnte Nightforge auch nichts vorschlagen, es kennt
die gesamte Spielzeit, aber nicht die Länge einzelner Runden. Brauchbar ist der Gedanke hinter „Komfort“, er steckt jetzt in Vorschlag 4.

## Fünf Vorschläge, nach Nutzen geordnet

### 1. Updates sind fertig, bevor man sich hinsetzt (0.4.x)

- **Video:** Früher war man in 30 Sekunden im Spiel (2:20), abends zählt jede Hürde (6:47). Updates nennt es nicht, das ist meine Übertragung.
- **Da ist:** Epic, GOG und Steam im Hintergrund, mit Pause bei Spiel, Akku und Hotspot (`BackgroundUpdates.swift:5`). Der Schalter ist ab Werk aus
  (`SettingsView.swift:300`). Steam verschob Updates auf dem Testgerät um bis zu zehn Tage (`docs/TODO.md`).
- **Fehlt:** der Live-Test (`docs/LIVETEST-0.4.md`, A6 und A6b), danach ab Werk an. Wer den Schalter schon bewegt hat, behält seine Wahl.
- **Aufwand** klein, **Risiko** mittel: Ungeprüft ist, ob ein halb geladenes Update ein Spiel offline stört und ob Steam dem neuen Wert folgt.
  Geladen wird nur, solange Nightforge offen ist.

### 2. Ein neues Spiel beginnt mit den richtigen Einstellungen (0.4.x, laufend)

- **Video:** Zehn Minuten Grafik und Helligkeit vor dem ersten Spielen (6:54). Das kann ein Launcher abnehmen, Steuerung und Einführung nicht.
- **Da ist:** Startwerte vor dem ersten Start, einmal, mit Sicherung und nie über eine Wahl des Spielers, gestuft nach Mac (`StartingValues.swift:12`).
- **Fehlt:** Einträge, bisher haben sie zwei Spiele (`profiles/mac.json`). Als Nächstes Unreal-Spiele: Deren Einstellungsdatei findet Nightforge für
  die Auflösung schon (`GameResolution.swift:314`). Neue Werte kommen über die signierte Liste, ohne neue Version.
- **Aufwand** mittel, je Spiel eine Messung. **Risiko** klein, im Zweifel schreibt Nightforge nichts.

### 3. Nach dem Spielen nur fragen, wenn es einen Grund gibt (0.4.x)

- **Video:** Aufhören soll leicht sein, auch nach zehn Minuten (13:05).
- **Da ist:** „Willkommen zurück“ zeigt Spielzeit und ob der Spielstand sicher ist. Das hilft beim Aufhören. Darunter steht aber nach jeder Runde ab einer
  Minute „Wie lief es?“, auch bei längst bewerteten Spielen (`LibraryModel.swift:1464`, `SessionSummary.swift:70` und `:112`).
- **Vorschlag:** nur beim ersten Mal fragen, nach einer zu langsamen Runde (`SlowPlay.swift:8`) oder einem auffälligen Ende. Bewerten muss dann auch
  anderswo gehen, heute geht es nur dort.
- **Aufwand** klein, **Risiko** klein. Das Blatt nach jeder Runde hat Thomas am 27.10. so entschieden: vorher ein Bild und sein Ja.

### 4. Ein Spiel, das man schon hat, statt noch eins aus dem Store (0.5)

- **Video:** Abends hilft das vertraute Spiel (9:32), Neues gehört auf den freien Tag (12:33). Kaufen reizt mehr als Anfangen (8:08).
- **Da ist:** Vorschläge aus der eigenen Bibliothek, aber nur, bis drei Spiele auf der Startseite stehen (`StarterPicks.swift:66`). Danach weist nichts mehr
  auf ein eigenes Spiel hin, das ruht oder nie gestartet wurde. „Später spielen“ erscheint dort ab Werk nicht (`HomeSources.swift:31`), „Heute“
  zeigt mit Absicht nur Fremdes (`DiscoverToday.swift:65`).
- **Vorschlag:** genau eine Karte. An Werktagen das meistgespielte Spiel, das aus der Reihe gefallen ist, am Wochenende ein ungespieltes, zuerst aus „Später
  spielen“. Beides nur, wenn es hier läuft. Als letzte Karte vor „Alle Spiele“ oder als Tafel in „Heute“, wo am 28.12. ein Platz leer blieb.
  Nie im Fokus, nie als Zähler. Spielzeit und letzter Start sind bekannt (`Library.swift:35`).
- **Aufwand** mittel, **Risiko** mittel: Werktag und Wochenende sind nur eine Näherung, und „Entdecken“ ist gerade erst angenommen. Ort und
  Aussehen brauchen einen Entwurf mit Auswahl.

### 5. Die Vorbereitung nach dem Download nie auslassen (0.4.x)

- **Video:** Einrichten gehört nicht in den Feierabend (12:33).
- **Da ist:** Gleich nach dem Download richtet Nightforge ein, was ein Windows-Spiel braucht, unsichtbar und ohne es zu starten
  (`LibraryModel.swift:7353`). Das ist der brauchbare Kern von „Startklar machen“, ohne Knopf.
- **Fehlt:** Läuft gerade ein anderes Spiel, entfällt das und kommt erst beim ersten „Spielen“. Besser nachholen, sobald der Mac frei ist, wie beim
  Lesen der Spieldateien (`LibraryModel.swift:3763`).
- **Aufwand** klein, **Risiko** klein. Wie viel Wartezeit es spart, ist nicht gemessen.

## Was wir lassen sollten

- **Drei Plätze „Story, Schnell, Wohlfühlen“.** Mehr Auswahl und mehr Pflege, siehe oben. Dazu läge „Heute Abend“ neben „Heute“.
- **Teststart mit „Läuft“ oder „Läuft nicht“.** Thomas will keinen Start vorab durch den Mac (13.12.) und keine Frage nach dem Bild. Auf Knopfdruck
  wäre es erlaubt, brächte aber nichts, was der erste richtige Start nicht auch zeigt.
- **Ein zweiter Status neben „Läuft super“, auch von Hand.** „Braucht Einrichtung“ stünde an jedem nie gestarteten Spiel und gäbe eine Aufgabe weiter, die
  Nightforge selbst erledigt.
- **Spieldauer-Filter, Zehn-Minuten-Uhr, ausgeblendete Bibliothek.** Für den Filter fehlen Daten, die Uhr wäre eine Erinnerung mehr, das Ausblenden
  nähme etwas weg.
- **Zeitmessung im fertigen Bau** (kein Tracking) und **Rabatte auf der Startseite**; die bleiben in „Entdecken“, dort höchstens fünf Spiele am Tag.

## Was das Video sagt

| Zeit | Aussage | Einordnung |
|---|---|---|
| 1:05 | Knapp 37 % der Steam-Spiele nie gestartet, neuere Stichproben 28 % | Die 37 % sind **überholt**: 2014 auf rund 26,5 % korrigiert, weil Steam erst seit März 2009 Spielzeit zählt |
| 1:23 | Ungespielte Spiele für 19 Milliarden Dollar | Grobe Hochrechnung aus 10 % der Profile zum Listenpreis, das Video sagt es dazu |
| 2:29 | 24 Marmeladen: 3 % kaufen. 6 Sorten: 30 % | Echte Studie (2000). Eine Auswertung vieler Versuche fand 2010 im Mittel fast keinen Effekt |
| 3:21 | Auswahl lähmt genau dann, wenn vier Bedingungen zugleich gelten | **Zugespitzt.** Die Studie (2015) nennt vier Einflüsse; „zugleich“ fand ich in ihren Zusammenfassungen nicht |
| 4:45 | Nach sechs Stunden Kopfarbeit wählen Müde das Leichte | Echte Studie (2022), rund 40 Leute, Fragen zu Geld und Aufwand. Der Schluss auf Spiele ist Deutung |
| 6:47 | Ein neues Großspiel fühlt sich abends an wie Einarbeitung | Meinung, für Berufstätige plausibel |
| 8:08 | Der Kauf ist schon die Belohnung | Suchtforschung, auf Sales übertragen |
| 9:32 | Das alte Stammspiel ist kein Rückschritt | Interviews zu Filmen, Büchern und Orten (2012), auf Spiele übertragen |
| 10:41 | Viele Großspiele sind aufgebläht | Meinung, als Gegenprobe gedacht |
| 12:03 | Nur drei Spiele: „Alles andere verschwindet aus deinem Blickfeld“ | Rat, nicht getestet |
| 12:33 | Neues an einem freien Vormittag beginnen, danach in zehn Sekunden drin | Rat, die zehn Sekunden ohne Beleg |
| 13:05 | Sich erlauben, nach zehn Minuten aufzuhören | Rat; dass man dann meist weiterspielt, ohne Beleg |

Es spricht Berufstätige mit großer Bibliothek an PC und Konsole an, den Mac nennt es nicht. Für uns taugt die Richtung: wenig zeigen, wenig fragen, schnell
weiterspielen. Eine feste Zahl von drei Spielen belegt es nicht.

## Was das Papier übersehen oder hineingelesen hat

- **Hineingelesen:** „Startklar“, „Läuft nicht“, der Teststart, die Zeitmessung. Mit Einstieg meint das Video vor allem, das Spiel kennenzulernen.
- **Umgekehrt:** die Drei-Spiele-Regel, siehe oben.
- **Übersehen:** Kaufen als Ersatz fürs Spielen (8:08), für uns wegen „Entdecken“ wichtig, und das leichte Aufhören (13:05).
- **Gut getroffen:** keine Uhr, keine Tagesziele, kein Zähler für Ungespieltes, nichts ungefragt anheften, Spielstände nie anfassen.

## Abgleich Punkt für Punkt

Pfade ohne Ordner liegen in `Sources/Nightforge/`.

| Papier | Stand | Beleg und Bemerkung |
|---|---|---|
| **1. Status je Spiel** | teilweise | „Läuft super“, „Läuft mit Anpassungen“, „Noch nicht getestet“, „Startet noch nicht“, „Läuft nicht auf dem Mac“ (`Compatibility.swift:6`). Er sagt, ob ein Spiel läuft; ob es installiert ist, zeigen Knopf und Regal |
| Aus echten Daten, Unbekanntes nicht schönreden | gibt es | `Compatibility.swift:70`, `StartEvidence.swift:64` |
| Erfolgreichen Start erkennen, Prozess allein reicht nicht | gibt es | Es zählen gezeichnete Bilder oder drei Minuten mit Bild; unter 60 Sekunden Bild beweist nichts (`LaunchHealth.swift:30`, `:45`, `:53`) |
| Absturz erkennen | gibt es | Absturzberichte, Grafikfehler, stehendes Bild, dann der nächste Weg (`LaunchHealth.swift:107`) |
| Normales Beenden nie als Fehler | fast | Beenden über Nightforge zählt nie gegen einen Weg. Wer nach wenigen Sekunden im Menü des Spiels beendet, sieht von außen aus wie ein Absturz; Eingaben mildern das (`LaunchHealth.swift:102`) |
| Von Hand ändern | teilweise | Die eigene Bewertung schlägt Profil und Liste, aber nur über „Willkommen zurück“ (`SessionSummary.swift:267`) |
| Kurzer Grund dazu | gibt es | Ein Satz je Urteil (`Compatibility.swift`, `note`), nach einem Fehlstart ein eigenes Blatt (`LibraryView.swift:832`) |
| Nicht nur über Farbe, filterbar, bleibt nach Neustart | gibt es | Symbol und Wort (`Compatibility.swift:194`), Filter „Läuft super“ und „Nur auf diesem Mac“ (`LibraryFilters.swift:23`). In der Übersicht trägt eine Karte nur das Symbol (`LibraryGrid.swift:224`) |
| Unabhängig vom Store | gibt es | Steam, Epic, GOG, Battle.net (`GameID.swift:4`) |
| **2. „Heute Abend“, drei Plätze** | passt nicht | Siehe Drei-Spiele-Regel. Anheften kann es (`LibraryModel.swift:6003`, Reihenfolge in `HomeSources.swift:62`). Nur Spiele auf dem Mac stehen vorn |
| „Weiterspielen“ bleibt das Wichtigste | gibt es | Höchstens zwölf Spiele aus 90 Tagen (`Navigation.swift:94`) |
| Klick startet sofort | gibt es | ✕ auf dem Spiel vorn (`ConsoleHome.swift`) |
| Vorschläge nur, was läuft, nie ungefragt anheften | gibt es | `StarterPicks.swift:23`; sie enden, sobald drei Spiele auf der Startseite stehen, siehe Vorschlag 4 |
| Tastatur und Controller | gibt es | Regel des Projekts, geprüft in `tests/ControllerRulesTest` |
| **3. „Startklar machen“ als Knopf** | passt nicht | Läuft ohne Knopf nach dem Download (`LibraryModel.swift:7353`), Lücke siehe Vorschlag 5 |
| Grafikeinstellungen, nur wo zuverlässig | teilweise | Mechanik da, Einträge für zwei Spiele, siehe Vorschlag 2 |
| Controller prüfen | gibt es | Die Spielseite sagt, wie gut ein Spiel mit Controller geht (`LibraryView.swift:1676`) |
| Teststart mit Bestätigung | passt nicht | `docs/ENTWURF-SMARTER-START.md`, „Kein Start ohne den Spieler“ (Thomas 13.12.); die Frage nach dem Bild wollte er nicht |
| Bei Fehlern: was, was tun, nochmal | gibt es | Nightforge versucht zuerst selbst andere Wege, dann das Blatt mit den Auswegen (`NextStart.swift`, `LibraryView.swift:832`) |
| Einstellungen vorher sichern | teilweise | Bei Startwerten eine Kopie nach `Backups/` (`StartingValues.swift:174`), ohne Knopf zum Zurückholen |
| **Erfolgsmessung** | teilweise, mit Absicht | Testschalter ab „Spielen“, nicht ab dem Öffnen (`GameTest.swift:76`). Letzter belegter Warmstart: 30 Sekunden, davon 24 im Spiel selbst (`docs/ENTWURF-STARTZEIT.md`, 22.11.) |
| **Nicht bauen** (Uhr, Serien, Ausblenden, Zeitfilter) | einverstanden | „Weitere Stores später“ ist überholt, es gibt vier |

## Nebenbei gesehen, nicht geändert

Im Konsolenmodus steht unter dem gewählten Spiel „Installiert · vor 2 Stunden · …“, sobald drei Spiele in der Reihe stehen. „Weiterspielen“ steht
dort nur, solange es weniger sind (`StarterPicks.swift`, `role`, und `ConsoleHome.swift:283`). Der Kommentar im Code beschreibt es andersherum.
Abgelesen, nicht am Bildschirm gesehen. Eine Zeile, falls es stört.

## Quellen und Grenzen

- Korrektur der 37 %: [Game Informer, 16.4.2014](https://gameinformer.com/b/news/archive/2014/04/16/over-one-third-of-purchased-steam-games-have-never-been-played).
  19 Milliarden: [PCGamesN, 2024](https://www.pcgamesn.com/steam/pile-of-shame).
- Auswahl: [Kellogg Insight zu Chernev u. a. 2015](https://insight.kellogg.northwestern.edu/article/what-predicts-consumer-choice-overload),
  [Scheibehenne u. a. 2010](https://abcwest.cogs.indiana.edu/pmwiki/pdf/scheibehenne.options.2010.pdf).
- Vertrautes: [Russell und Levy 2012](https://experts.arizona.edu/en/publications/the-temporal-and-focal-dynamics-of-volitional-reconsumption-a-phe/).
- Glutamat: [Wiehler u. a. 2022](https://hal.sorbonne-universite.fr/hal-04534917), Teilnehmerzahl nach
  [Scientific American](https://www.scientificamerican.com/article/why-thinking-hard-wears-you-out/).
- Die Studien selbst habe ich nicht gelesen, nur Zusammenfassungen und Berichte. Die übrigen Zahlen stehen so im Video und in seiner Beschreibung.
- Zu Nightforge: aus dem Code und den Dokumenten gelesen, nichts in der laufenden App nachgesehen.
