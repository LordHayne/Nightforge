# „Wie lief es?“ nur mit Grund

Stand 29.12.2026, Zweig `claude/abends-spielen-05`. **Thomas wählte am 29.12. B, nur eine Zeile. Gebaut sind die Zeile, die Gründe 1 und 3 und „Bewerten …“; Grund 2 fehlt** (unten, „Was fehlt“). Bild: `docs/entwuerfe/wie-lief-es/entwurf.jpg`, gezeichnet mit den Bausteinen der App, das Spiel darin ist
erfunden. Zusammen gedacht mit der Frage nach einer langsamen Sitzung (`docs/TODO.md`, Abschnitt God of War), damit daraus eine Frage wird und nicht zwei.

## Bis dahin

Nach jeder Runde ab einer Minute kommt „Willkommen zurück“ mit Spielzeit, Spielstand und „Wie lief es?“, auch wenn das Spiel längst bewertet ist (`SessionSummary.swift`, `LibraryModel.swift:1464`). Bewerten
geht nur dort. Das Blatt nach jeder Runde hat Thomas am 27.10. so entschieden.

## Die gewöhnliche Runde: B gewählt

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

## Gebaut (29.12.2026)

- `AfterPlay.swift`: welche Frage kommt (`question`), die Worte der Zeile (`line`), der Blick auf den Spielstand (`followSave`, für Zeile und Blatt derselbe). `SessionSummary.swift`: das Blatt je
  Grund, `RateSheet` für „Bewerten …“. Die Zeile ist eine Meldung unten (`Toast.swift`) mit einem Zusatz, der sich an Ort und Stelle ändert; VoiceOver sagt beides an.
- Absturz: Es zählt nur ein Bericht aus den letzten fünf Minuten der Runde, sonst wäre es ein alter, nach dem weitergespielt wurde. Hat der Spieler das Spiel über Nightforges Menü beendet, wird nicht
  nachgesehen. Mac-Versionen kennen „Am verträglichsten“ nicht, dort entfällt der Blick.
- „Nicht wieder fragen“ gilt, sobald die Frage zu sehen war: beim ersten Mal für immer, nach einem Absturz bis zu einer anderen Grafikwahl. Wer ein Spiel schon vor dieser Version gespielt und nie
  bewertet hat, wird nach der nächsten Runde einmal gefragt.
- Kommt der Spielstand nicht hoch, kommt das Blatt ohne Frage. Steht schon ein anderes Fenster offen, bleibt es bei der Zeile „Spielstand noch nicht gesichert“.
- „Bewerten …“ steht unter „Mehr“ und im Schnellmenü bei Spielen, die installiert und gespielt oder schon bewertet sind, und zeigt die bisherige Antwort.
- Im Konsolenmodus stehen alle Meldungen unten jetzt größer und über der Reihe der Tasten; vorher stießen sie am Fernseher fast an.

## Was fehlt

- **Grund 2, die zu langsame Runde.** Heute wird sie erst beim nächsten Start gelesen (`SlowPlay.learn`); für die Frage muss das am Ende der Runde geschehen, im Hintergrund aus dem Protokoll, wie bisher
  ein einziges Mal. Und noch kein Profil kennt eine leichtere Stufe (`whenSlow`), die Frage käme also nie. Beides gehört zusammen mit God of War Ragnarök als erstem Profil gebaut
  (`docs/ENTWURF-DYNAMISCHE-AUFLOESUNG.md`, Weg c).
- **`whenSlow` schreibt nur über Werte, die der Spieler nie geändert hat.** Ein „Ja, ändern“ ist seine Erlaubnis für genau diese Werte, das muss der Schreibweg neu lernen, mit Kopie wie bisher.
- Mac-Versionen schreiben keine Bildraten ins Protokoll. Für sie gibt es Grund 2 nicht.
- In einer echten Runde ansehen: Kommt die Zeile, wenn der Vorhang weg ist, wird aus „wird gesichert …“ das grüne Zeichen? Und: Manche Spiele stürzen erst beim eigenen Beenden ab. Der Spieler merkt
  davon nichts, Nightforge fragte trotzdem einmal.
