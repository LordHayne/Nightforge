# Audit 0.4: Konsolenmodus, Bedienung mit dem Controller

Stand 24.12.2026, Ausgang `c882e556`, Zweig `claude/audit-konsole-04`. Geprüft am Quelltext und mit Testreihen; kein
Nightforge, kein Spiel, kein Controller lief dabei. Zeilenangaben gelten für den Stand dieses Zweigs.

## Befunde

| Prio | Befund | Beleg | Stand |
|---|---|---|---|
| hoch | „Konsolenmodus?“ ließ sich mit ○, Esc oder × nicht ablehnen. Das × schloss nur das Blatt, vermerkte nichts, und der nächste Blick der Schleife stellte die Frage wenige Sekunden später wieder. | `LibraryModel.swift:5157` (`offerConsoleModeIfDue`, gerufen in Zeile 1148), `LibraryView.swift:206`, `Glass.swift` (`GlassDialog`, ×) | behoben: × ist „Nicht jetzt“ (`ConsoleModeTest`) |
| mittel | △ öffnete die Update-Liste, schloss sie aber nicht: Die offene Liste zählte als „etwas davor“, obwohl die Regel „öffnet und schließt“ sagt. | `InputRouter.swift:682`, `PadRules.swift:99` und `:134` | behoben: `PadRules.yActs` (`PadRulesTest`) |
| mittel | Die Tour sagte „Mit L1 und R1 in die Bibliothek“. L1 führt immer zur Startseite und tut dort nichts. | `Tour.swift:24`, `InputRouter.swift:1085` | behoben: „Mit L1 und R1 zwischen Startseite und Bibliothek“. Der Satz stammt aus der Zeichnung `4-tour`, siehe R1 |
| niedrig | Nach der Update-Liste steht die Hervorhebung oben am Ring, auch wenn △ sie von den Spielen aus geöffnet hat; zurück geht es mit ○. | `UpdatesPanel.swift` (`closeUpdates`) | offen, so beschrieben |
| niedrig | Auf den Seiten der Ersteinrichtung nennt die Leiste, sobald ein Knopf hervorgehoben ist, „○ Zu den Spielen“, obwohl es dort keine Spiele gibt. ○ nimmt nur die Hervorhebung weg. Kein Konsolenmodus. | `PadRules.swift` (`backHint`, `.highlight`), `HintLine.swift` | offen |

## Die Regel „Leiste sagt = Taste tut“

`HintLine.swift` sagt jetzt für jeden Bildschirm, welche Tasten die Leiste nennt; `HintBar` zeichnet nur noch. Am Aussehen
ändert sich nichts. `tests/HintLineTest` geht alle Kombinationen aus Ansicht, Seite, Modus, Controller, Spiel,
Hervorhebung, laufendem Spiel und Platz durch und hält jeden Hinweis gegen die Regeln, die `InputRouter` für die Taste
fragt (`PadRules.yActs`, `opensOptions`, `viewButton`, `back`, `actsOnGames`):

- kein Hinweis für eine Taste, die dort nichts tut,
- ○ steht genau dann da, wenn es zurückführt (außer bei Ansichten mit eigener Zeile),
- keine Taste zweimal,
- auf der Startseite fehlt ✕ nicht, auf Startseite und Bibliothek ⧉ nicht.

Nicht abgedeckt: Ansichten mit eigener Zeile (Tastatur, Anmelden, Screenshot, Launcher-Karten, Menü im Spiel, Vorhang).
Die sind unten von Hand geprüft. Und die Reihe sieht nicht, ob `InputRouter` eine Regel zusätzlich einschränkt.

## Je Ansicht: was die Tasten tun

„Leiste“ nennt, was unten steht. Nicht genannte Tasten tun dort nichts, soweit nicht aufgeführt. Steuerkreuz und linker
Stick bewegen überall die Hervorhebung oder die Auswahl; der rechte Stick scrollt, wo etwas zu scrollen ist. Touchpad:
Zeiger nur dort, wo eine Maus gebraucht wird. PS-Taste: nur mit erteilter Erlaubnis, kurz zur Startseite. L3+R3 zwei Sekunden (oder ☰+⧉): Menü im Spiel.

### Eröffnung und Ruhebild
| Taste | Wirkung | Leiste |
|---|---|---|
| ✕ ○ □ △ ☰ L1 R1, Steuerkreuz | beendet das Bild und tut sonst nichts | keine |
| beim Ruhebild zusätzlich jeder Stick und Trigger | ebenso | keine |

### Startseite
| Taste | Wirkung | Leiste |
|---|---|---|
| ✕ | großer Knopf des Spiels (Spielen, Laden, Wechseln) | „Spielen“ usw.; nichts, wo der Knopf nur begründet |
| □ | Spielseite | **nicht genannt** (vier Hinweise, R2) |
| △ | Suche, bei offenen Updates deren Liste | „Suchen“ / „Updates“ |
| ☰ kurz / halten | Optionen / Schnellmenü | „Optionen · Halten: Schnellmenü“ |
| ⧉ kurz / halten | Ein/Aus / Einstellungen | „Ein/Aus · Halten: Einstellungen“ |
| R1 | Bibliothek | nicht genannt, die Reiter oben tragen kein Zeichen (R3) |
| L2 / R2 | erstes / letztes Spiel | nicht genannt |
| ↑ / ↓ | obere Leiste / Knöpfe des Spiels | keine |
| ○ | nichts; mit Hervorhebung zurück zu den Spielen | „Zu den Spielen“ nur dann |

### Bibliothek, mit Suche und Filtern
| Taste | Wirkung | Leiste |
|---|---|---|
| ✕ | Spielseite; auf dem Suchfeld die Tastatur; auf einem Filter dessen Liste | „Öffnen“ / „Auswählen“ |
| □ | Spielseite, wie ✕ | nicht genannt (R2) |
| △, ☰, ⧉ | wie auf der Startseite | wie dort |
| L2 / R2 | Regal davor / danach; während der Suche und bei Ausgeblendeten erstes / letztes Spiel | Zeichen an der Regalzeile, nur bei den Regalen |
| R3 halten | nach Buchstaben springen (nach Name sortiert) | „Halten: A–Z“, nur wenn Platz ist |
| L1 | Startseite | nicht genannt (R3) |
| ○ | Suche leeren / alle Spiele / Startseite; mit Hervorhebung zuerst zu den Spielen | genau dieses Wort |

### Offene Liste (Filter), Schnellmenü, Downloads, Updates
| Taste | Wirkung | Leiste |
|---|---|---|
| ✕ | Zeile wählen | „Auswählen“ |
| ○ | schließen, Hervorhebung zurück | „Schließen“ |
| △ | in der Update-Liste: schließt sie | nicht genannt, „Schließen“ steht an ○ |
| L1 R1 L2 R2 □ ☰ ⧉ | nichts | – |

### Spielseite
| Taste | Wirkung | Leiste |
|---|---|---|
| ✕ | großer Knopf bzw. die hervorgehobene Zeile | „Spielen“ usw. / „Auswählen“ |
| ○ | zurück, woher man kam | „Startseite“ / „Bibliothek“ |
| ☰ | Optionen (nicht bei Treffern im Store) | „Optionen“ |
| rechter Stick | scrollt | „Scrollen“ |
| △ | öffnet die Bibliothek mit Tastatur bzw. die Updates | **nicht genannt** (R4) |
| ⧉ kurz / halten | Ein/Aus / Einstellungen | **nicht genannt** (R4) |
| L1 / R1 | Startseite / Bibliothek | nicht genannt |
| L2 / R2 | Seitenanfang (Spielen) / Seitenende | nicht genannt |

### Screenshot groß
Linker Stick blättert, ○ und ✕ schließen. Die eigene Zeile nennt „Blättern“ und „Schließen“ (an ○).

### Spiel-Optionen (Blatt)
✕ wählt, ○ und × schließen ohne zu speichern („Abbrechen“). ☰ tut nichts mehr. Leiste: „Auswählen · Abbrechen“.

### Einstellungen (Allgemein, Controller, Speicher, Erweitert)
✕ wählt, ○ schließt das Fenster („Schließen“), L1/R1 wechseln den Bereich (Zeichen stehen an den Reitern),
rechter Stick scrollt. Sonst nichts.

### Launcher-Seite (vier Karten)
✕ die Aktion der Karte, ○ „Zurück“ / „Weiter“, links und rechts die Karten. Eigene Hinweise. △ ☰ □ L1 R1 ⧉: nichts.

### Anmelden
✕ die Aktion der Bühne (Fenster wieder zeigen, neuer Code, später), □ bei GOG der andere Weg, ○ abbrechen. Die Bühne
nennt sie selbst.

### Ein/Aus-Blatt
✕ wählt, ↑/↓ die Zeilen, ○ und × schließen, ⧉ schließt. Bei der Rückfrage (Neu starten, Beenden) liegt die
Hervorhebung auf „Abbrechen“; ○ schließt das ganze Blatt, nicht nur die Rückfrage.

### Bildschirmtastatur
Eigene Zeile: L2/R2 tippen, L1 löschen, R1 Leerzeichen, ☰ zu den Spielen, ○ zurück. ✕ und Steuerkreuz wählen Tasten.
L3 (Umschalten) und R3 (Zeichenseite) sind Abkürzungen für Tasten, die auf dem Brett stehen. Alle anderen Tasten sind
gesperrt. Wird der Controller getrennt, schließt sie und behält das Getippte.

### Menü im Spiel und „Startet nicht?“
✕ wählt, ○ geht eine Stufe zurück bzw. zurück ins Spiel, links/rechts ändern eine Zeile. Keine Hinweiszeile (gewählte
kleine Karte). Unter dem Vorhang: ✕ nur bei „Neu starten“ oder einer Frage, ○ nur, wo ein Ausweg angeboten wird; der
Vorhang zeigt dann das Zeichen.

### Tour
✕ weiter, ○ überspringen. Alles andere ist gesperrt, auch Stick und Trigger. Die Karte nennt beides.

### Fragen und Fehlerfenster
✕ die hervorgehobene Antwort, ○ und × die ablehnende („Abbrechen“, „Behalten“, „Nicht jetzt“, „Später“, „OK“).
Vorausgewählt ist bei allem, was löscht oder beendet, die ablehnende, sonst die zustimmende. Leiste: „Auswählen ·
Schließen“. Beim Spielstand behält ○ den der Version, zu der man wechselt, wie die zweite Antwort.

### Bildfrage am Fernseher
✕ auf „Ja“ (vorausgewählt), ○ oder keine Antwort: altes Bild bis zum nächsten Start; „Altes Bild“ merkt es sich.

## Richtungsfragen

- **R1 Tour, Startseite:** Der Satz aus der Zeichnung war sachlich falsch und ist geändert. Passt „Mit L1 und R1 zwischen
  Startseite und Bibliothek“, oder lieber „Mit R1 in die Bibliothek, mit L1 zurück“?
- **R2 □ „Details“:** Auf der Konsolen-Startseite steht es nicht (vier Hinweise, so gezeichnet). So lassen, oder statt
  „Suchen“ bzw. als fünften Hinweis?
- **R3 L1/R1 an den Reitern:** Die Konsolen-Kopfzeile zeigt „Startseite · Bibliothek“ ohne die Zeichen, am Schreibtisch
  und in den Einstellungen stehen sie. Zwei kleine Zeichen neben die Reiter?
- **R4 Spielseite:** △ (Suche) und ⧉ (Ein/Aus) wirken dort, stehen aber nirgends. Nennen, oder dort abschalten?
- **R5 Ein/Aus-Rückfrage:** ○ schließt das ganze Blatt. Soll es zuerst zur Liste zurückgehen (eine Ebene)?

**Entschieden am 25.12.** (Heinzel, Thomas überließ ihm die Punkte), nach der Empfehlung: R3 und R5 sind gebaut. R2 und R4 bleiben, wie sie sind.

## Geprüft und in Ordnung

- ○ in Leiste und Taste kommt aus derselben Regel (`PadRules.back` / `backHint`).
- Hinter Blättern, Listen, Tastatur, Vorhang, Eröffnung, Ruhebild und Tour wirken □ △ ☰ L1 R1 L2 R2 ⧉ nicht.
- Blätter haben sofort eine Hervorhebung; im Konsolenmodus wird sie nachgesetzt, falls sie fehlt (`watchConsoleFocus`).
- Nach Schnellmenü und Ein/Aus-Blatt kehrt die Hervorhebung zum Ausgangspunkt zurück.
- Das Ein/Aus-Blatt öffnet nicht, solange ein Spiel läuft; gehaltenes ⧉ öffnet die Einstellungen, und nur das nennt die
  Leiste dann.
- Fällt der Controller weg, werden gehaltene Richtungen und die Tastatur losgelassen.

## Nur am Gerät prüfbar

1. Fernseher anschließen, Controller verbinden, Konsolenmodus noch nie beantwortet: Frage erscheint, ○ drücken, eine
   Minute warten. Erwartet: sie bleibt weg.
2. Mit offenen Updates △, dann wieder △. Erwartet: Liste auf, Liste zu.
3. Nach dem Ziehen des Controllers mitten in der Bibliothek mit der Maus weitermachen: keine verwaiste Hervorhebung.
4. Zweiter Controller: beide bedienen dieselbe Auswahl; die Zeichen folgen dem zuletzt benutzten.

## Gesehen, gehört zu anderen Themen

- `TVPicture`, `TVSignal`, `GameDisplay` wurden nicht angefasst; an der Bedienung der Bildfrage ist nichts aufgefallen.
