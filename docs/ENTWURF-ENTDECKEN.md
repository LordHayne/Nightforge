# Entwurf: der Tab „Entdecken“

Stand 28.12.2026. **Thomas hat C „Heute“ gewählt (28.12.), gebaut ist sie auf `claude/entdecken-ui-05`** (Abschnitt „So ist es gebaut“). Drei Varianten standen zur Wahl. Zum Durchklicken:
[`docs/entwuerfe/entdecken/index.html`](entwuerfe/entdecken/index.html), eine Datei ohne Netz. Oben
schalten A, B und C um, Pfeiltasten bewegen den Fokus. Bilder, Titel und Preise sind erfunden.
Woher die Daten kämen, steht in [`docs/recherche/entdecken.md`](recherche/entdecken.md).

## Was in allen drei gleich ist

- Dritter Tab rechts neben „Bibliothek“. ✕ öffnet das Spiel in Nightforge, erst der Knopf dort führt in den
  Store. Gekauft wird immer im Store.
- Jedes Spiel trägt seine Einschätzung als Zeichen und als Wort, nie nur als Farbe: Mac-Version, Läuft super,
  Läuft mit Anpassungen, Noch nicht getestet, Nur über GeForce Now, Läuft nicht auf dem Mac.
- Was hier nicht läuft, bleibt sichtbar, aber blass. Seine Seite nennt den Grund in einem Satz, und der Knopf
  zum Store ist Glas statt Gelb.
- „Läuft auf meinem Mac“ sitzt als Glasknopf an der Regalzeile und liegt auf □. Er zeigt Mac-Version, Läuft super
  und Läuft mit Anpassungen. Eine Einstellung kommt nicht dazu.
- Fällt ein Store aus, steht das klein in der Regalzeile, die anderen bleiben da.

## Die Varianten

| | A · Bühne | B · Kacheln | C · Heute |
|---|---|---|---|
| **Aufbau** | Ein Spiel füllt den Bildschirm, darunter ein Regal: Angebote, Beliebt, Neu, Gratis | Alle vier Rubriken untereinander: große und kleine Kacheln, eine Rangliste | Fünf Spiele am Tag, die auf diesem Mac laufen; darunter führen vier Wörter zu den vollen Regalen |
| **Das gewählte Spiel** | Seite wie in der Bibliothek, mit Screenshots | Karte über der Seite | Die Tafel geht auf, ←/→ blättert weiter |
| **Stärke** | Nichts Neues zu lernen, sieht aus wie die Startseite | Am meisten auf einen Blick, Preis und Einschätzung ohne Fokus lesbar | Ruhig, in Sekunden erfasst, und jedes Spiel darin läuft |
| **Schwäche** | Man sieht immer nur ein Spiel richtig; leicht mit der Startseite zu verwechseln | Der meiste Text; ungleiche Kacheln machen den Weg des Fokus schwerer vorhersehbar | Steht und fällt mit der Auswahl; zum Stöbern braucht es einen Schritt mehr |
| **Im kleinen Fenster fällt weg** | Ein Screenshot | Zwei Kacheln, je eine Spalte bei „Beliebt“ und „Neu“ | Die Titel auf den schmalen Tafeln, das Datum |
| **Aufwand der Oberfläche** | Klein: Startseite, Regalzeile und Spielseite gibt es | Groß: Raster, Fokuswege, Karte und Fensterfassung sind neu | Mittel: die Tafeln sind neu, die Regale dahinter sind der Aufbau der Bibliothek |

Im Fenster fallen außerdem überall der Name und die Akkuanzeige im Kopf weg. Dazu kommt bei jeder Variante
derselbe Unterbau: Abrufe bei drei Stores mit Zwischenspeicher, Abgleich mit der Profilliste, der dritte Tab. Das
ist nach meiner Schätzung der größere Teil der Arbeit.

## Empfehlung: C

Der Vorteil gegenüber den Stores ist die Einschätzung, und die Liste dafür ist noch kurz. Von 748 Einträgen in
`profiles/profiles.json` stammen 18 aus eigenen Tests (16 Spiele; mit der Liste zu 0.4.0 sind es 19), 189 laufen mit
bekannten Anpassungen, der Rest sind Einträge zum Anti-Cheat. In langen Regalen stünde deshalb an vielen Spielen „Noch nicht getestet“, bei A und B
schon auf der ersten Seite. Ein echter Abruf am 28.12. bestätigt das: Von 95 Angeboten galten 14 als laufend, 11 davon
als Mac-Version. C zeigt zuerst nur, wozu Nightforge etwas sagen kann, und passt am besten zu
„klein und elegant“. Die vollen Regale sind einen Schritt entfernt, es fehlt also nichts.

Je Fach gilt eine feste Regel, niemand pflegt die Auswahl von Hand:

- **Angebot:** der höchste Rabatt unter den beliebten Spielen
- **Gratis:** das Epic-Spiel der Woche, sonst ein kostenloses Spiel
- **Neu** und **Beliebt:** das jeweils oberste in der Liste der Stores
- **Für dich:** ähnlich wie das meistgespielte Spiel; die Spielzeit bleibt auf dem Mac

In allen Fächern zählen nur Spiele, die hier laufen und noch nicht in der Bibliothek sind. Findet ein Fach
nichts, fällt es an dem Tag weg.

Wer A lieber mag, bekommt es mit dem kleinsten Aufwand. B lohnt sich eher, wenn die Liste der getesteten Spiele
deutlich länger ist.

## Was beim Bauen zu beachten ist

- **L1/R1** springen heute fest auf „Startseite“ und „Bibliothek“. Mit drei Tabs müssen sie schrittweise
  gehen; Tour und Controller-Bild nennen die alten Ziele.
- **Bildausschnitt:** Die Querbilder von Steam sind etwa dreimal so breit wie hoch. A und C zeigen davon nur einen
  Teil und brauchen je Spiel einen Mittelpunkt, sonst steht in einer schmalen Tafel nur Hintergrund.
- **Rabatt aufs Cover unten links:** Oben verdeckt er bei vielen echten Covern den Schriftzug.
- **„Nur über GeForce Now“** ist ein neuer Text, die Bibliothek sagt es bisher in einem ganzen Satz.
- **Unsere eigene Liste zuerst nachtragen:** Hydroneer lief in der Testrunde mit rund 60 Bildern und steht nicht darin.
  Solche Spiele hießen im Tab „Noch nicht getestet“ und fehlten bei „Läuft auf meinem Mac“.
- Die Adressen der Stores sind nur nachgelesen, nicht abgerufen. Das gehört an den Anfang des Baus.

## So ist es gebaut

Gebaut am 28.12.2026. Thomas nach den Bildern: „Passt so“ (28.12.). Am Fernseher und mit dem Controller hat er sie noch nicht gesehen. Was vom Entwurf abweicht oder dort offen war:

- **Bilder:** Alle Tafeln zeigen das große Bild ohne Schriftzug, das Steam und GOG für ihre eigene Bibliothek führen. Was
  eine schmale Tafel davon zeigt, sucht Vision auf dem Mac: den Streifen, der den Blick am stärksten zieht. Epic hat
  kein solches Bild, dort steht das Cover ganz vor seiner weichen Fassung.
- **Im Fenster** sind es dieselben Ansichten wie am Fernseher, nur kleiner. Titel und Datum passen und bleiben.
- **Tag:** Die Auswahl liegt als Liste der Spiele in Caches/Nightforge/Discover (`today.json`) und gilt, solange ein Spiel noch
  läuft, im Regal steht und nicht gekauft ist. Am nächsten Tag wird neu gewählt.
- **Gratis:** Ohne Epic-Spiel steht dort ein kostenloses Spiel aus „Beliebt“ oder „Neu“, das hier läuft.
- **Für dich:** Verglichen werden Steams Schlagwörter der meistgespielten Spiele mit denen der Listen. Gerechnet wird auf dem Mac.
- **Zwei Stores:** Beide Preise und beide Knöpfe, auch wenn das Spiel je Store in einem anderen Regal steht.
- **Eigene Spiele:** In den Regalen mit „In deiner Bibliothek“, ihre Seite führt dorthin statt in den Store.
- **Läuft nicht:** Cover blasser, der Knopf ist Glas. Die Bibliothek nennt den Grund, der Tab übernimmt ihren Satz.
- **Tasten:** L1/R1 Tabs (E auf der Tastatur), L2/R2 Regale, □ oder F Filter, △ sucht in der Bibliothek, ←/→ blättert auf der Seite eines
  Spiels aus „Heute“ zum nächsten.
- **Nur für Erwachsene:** Bei GOG und Steam ausgeblendet, nach der Kennzeichnung des Stores.

## Fragen an Thomas (beantwortet am 28.12.)

1. **A, B oder C?** Mischen geht: C vorne, dahinter A statt der Regale mit sieben Covern. *C.*
2. **Soll „Läuft auf meinem Mac“ ungetestete Spiele verstecken?** Der Entwurf tut es. Dann stimmt das Wort, aber
   auch Spiele, die vermutlich laufen, sind weg. *Ja.*
3. **Bleibt die Karte „Gratis bei Epic“ auf der Startseite**, wenn es den Tab gibt? Vorschlag: ja, bis der Tab sich
   bewährt hat. *Ja.*
