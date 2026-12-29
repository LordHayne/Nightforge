# „Wie lief es?“ nur mit Grund

Stand 29.12.2026, Zweig `claude/abends-spielen-05`. **Entwurf, nichts davon ist gebaut, Thomas wählt.** Bild: `docs/entwuerfe/wie-lief-es/entwurf.jpg`, gezeichnet mit den Bausteinen der App, das Spiel darin ist
erfunden. Zusammen gedacht mit der Frage nach einer langsamen Sitzung (`docs/TODO.md`, Abschnitt God of War), damit daraus eine Frage wird und nicht zwei.

## Heute

Nach jeder Runde ab einer Minute kommt „Willkommen zurück“ mit Spielzeit, Spielstand und „Wie lief es?“, auch wenn das Spiel längst bewertet ist (`SessionSummary.swift`, `LibraryModel.swift:1464`). Bewerten
geht nur dort. Das Blatt nach jeder Runde hat Thomas am 27.10. so entschieden.

## Zur Wahl: die gewöhnliche Runde

- **A, Blatt ohne Frage.** Spielzeit und Spielstand bleiben, wie am 28.12. übernommen. Ein Druck auf „Fertig“ bleibt nötig.
- **B, nur eine Zeile.** Man steht gleich wieder auf der Seite des Spiels, unten steht „57 Min. gespielt · Spielstand gesichert“ und geht nach ein paar Sekunden von allein. Solange der Spielstand
  hochlädt, sagt die Zeile das und bleibt. Kommt er nicht hoch, kommt das Blatt.

**Empfehlung: B.** Nach einem gewöhnlichen Abend ist nichts zu entscheiden, also auch nichts zu drücken. „Nochmal spielen“ fehlt nicht, „Spielen“ steht auf der Seite.

## In beiden gleich: höchstens eine Frage, der erste zutreffende Grund zählt

| Grund | Woran Nightforge ihn erkennt | Was auf dem Blatt steht |
|---|---|---|
| 1. Abgestürzt | `CrashSigns.found` seit dem Start, bei Mac-Versionen `macReports` | „Das Spiel ist abgestürzt. Beim nächsten Mal ‚Am verträglichsten‘ nehmen?“ |
| 2. Zu langsam, und der Spieler hat die Grafik selbst gewählt | die Regel von `SlowPlay`, und das Profil kennt eine leichtere Stufe | „Zeitweise zu langsam, 20 von 57 Minuten unter 50 Bildern je Sekunde. Beim nächsten Mal ‚Hoch‘ statt ‚Ultra‘?“ |
| 3. Erste Runde, noch keine Bewertung | `GameRatings.load` ist leer, noch nie gefragt | „Wie lief es?“ mit den drei Knöpfen von heute |

- Bei 1 und 2 weiß Nightforge schon, wie es lief. Es fragt deshalb nicht danach, sondern nach der Abhilfe. „So lassen“ und „Ja, ändern“ schließen das Blatt, × zählt wie „So lassen“.
- Hat der Spieler die Grafik nicht selbst gewählt, kommt keine Frage: Die leichtere Stufe setzt der nächste Start von allein (`whenSlow`).
- Gibt es keine Abhilfe (kein Profilwert, „Am verträglichsten“ ist schon an), entfällt auch die Frage.
- Nach „So lassen“ kommt dieselbe Frage für dieses Spiel nicht wieder, bis der Spieler seine Grafik ändert.
- Bewerten oder die Bewertung ändern geht jederzeit auf der Seite des Spiels, „Mehr“, Zeile „Bewerten …“. Sie öffnet dieselben drei Knöpfe.

## Was dafür fehlt

- **Die langsame Sitzung wird heute erst beim nächsten Start gelesen** (`SlowPlay.learn`). Für die Frage muss das am Ende der Runde geschehen, im Hintergrund aus dem Protokoll, wie bisher ein einziges Mal.
- **Leichtere Stufen kennt noch kein Profil** (`whenSlow`). Die erste wäre God of War Ragnarök (`docs/ENTWURF-DYNAMISCHE-AUFLOESUNG.md`, Weg c). Bis dahin käme Grund 2 nie vor.
- **`whenSlow` schreibt nur über Werte, die der Spieler nie geändert hat.** Ein „Ja, ändern“ ist seine Erlaubnis für genau diese Werte, das muss der Schreibweg neu lernen, mit Kopie wie bisher.
- Mac-Versionen schreiben keine Bildraten ins Protokoll. Für sie gibt es Grund 2 nicht.
- Texte in beiden Sprachen, Bedienung mit dem Controller, VoiceOver sagt die Zeile an (B).
