# Audit 0.4: Texte, Übersetzung, Barrierefreiheit, Lesbarkeit am Fernseher

Stand 24.12.2026, Ausgang `c882e556`, Zweig `claude/audit-texte-04`. Geprüft am Quelltext, an 106 gezeichneten Bildern (1080p und 4K,
beide Sprachen) und mit Testreihen. Kein Nightforge, kein Spiel, kein VoiceOver lief dabei.

## Befunde

| Prio | Befund | Beleg | Stand |
|---|---|---|---|
| hoch | Mehrere Knöpfe, Felder und Schalter hatten für VoiceOver keinen oder einen falschen Namen: Textfelder ohne Namen, viermal nur „Mehr“ in der Speicherliste, „Abbrechen“ ohne das Spiel, die X-Taste als „Schließen“, eine zugeklappte Zeile als „Aus“. | `VoiceOverTest` liest rund 35 echte Seiten, Blätter und Einstellungen | behoben: `3a8a4c8d` |
| mittel | „Transparenz reduzieren“ und „Kontrast erhöhen“ (macOS) kamen bei allem, was Nightforge selbst zeichnet, nicht an: Glas, Cover-Zeichen, graue Schrift. | `Glass.swift`, `Theme.swift` | behoben: `765fdd7e`, `GlassRules.swift`. Ohne die beiden Schalter ändert sich nichts |
| mittel | Bricht ein Epic-Download ab, stand legendarys englische Zeile mitten im deutschen Satz: „Der Download von … hat aufgehört: Not enough available disk space! 0.20 GiB < 0.29 GiB“. | `EpicStore.swift`, `Legendary.progress` | behoben: `Legendary.spoken` nennt Platz, Anmeldung und einen laufenden Download in der Sprache des Spielers, und beim Platz nicht mehr „auf dem Mac“, weil das Spiel auf ein Laufwerk gehen kann; unbekannte Zeilen bleiben, die Rohzeile eines Downloads steht im Protokoll |
| mittel | Falsche Aussage: Die Leistungsanzeige stehe „oben links im Spiel“. Apples Anzeige steht oben rechts, Nightforge setzt keine Ecke. | `SettingsViews.swift`, kein `MTL_HUD_ALIGNMENT` im Code | behoben: „über dem Spiel“ |
| mittel | Verweis ins Leere: „Eigene: deine eigene Wahl in den Expertenoptionen darunter.“ Der Bereich heißt „Erweitert“. | `Launcher.swift`, `MenuNames.erweitert` | behoben: „Eigene: deine Wahl unter „Erweitert“.“ |
| mittel | Unverständlich, wenn kein Platz ist: „Kein Spiel hier wurde seit einem Monat nicht gespielt.“ | `LibraryView.swift`, `SpaceCheck` | behoben: „Hier ist kein Spiel, das du seit einem Monat nicht gespielt hast.“ |
| mittel | Versionstext: „Wer „Ausgewogen“ gewählt hatte, bekommt „Automatisch““ stimmt nur mit Retina-Display und dem alten Schalter „Schön & flüssig“. Sonst werden daraus dieselben Werte als „Eigene“. | `GameOptionsStore.migrated` | behoben, beide Sprachen |
| niedrig | Der Vorhang hatte zwei Zeilen, obwohl der Spieler nichts tun muss: „Warte auf Ubisoft Connect …“ und „Das Spiel startet, sobald Ubisoft Connect so weit ist.“ | `StarterWait.curtainWords` | behoben: nur die erste Zeile |
| niedrig | 58 Texte in `Strings.swift` nannte kein Code mehr (in `docs/TODO.md` standen 44). Keine Online-Liste braucht einen davon. | `tests/StringsTest/check.py` | entfernt; die Reihe meldet ab jetzt jeden Text ohne Aufrufer |
| niedrig | Fachwörter in Fehlermeldungen: „legendary hat aufgehört (Code 1)“, „gogdl …“, „tar-Code“, „Wines Sitzung lässt sich gerade nicht ansehen …“. | `EpicStore`, `GOGStore`, `Components`, `Setup` | behoben: „kein Grund genannt (Code 1)“ und ein Satz ohne Wine |
| niedrig | Mehrzahl bei nur einem Spiel: „1 · Läuft nicht – Ihr Anti-Cheat braucht Windows selbst.“ | `LibraryReveal.swift` | behoben: „Der Anti-Cheat …“ |
| niedrig | Uneinheitliche Wörter: „Welches Anti-Cheat“, „Vorabversion“ neben „Beta“, „vermerkt“ neben „notiert“, „Spiele-Engine“ neben „Spiel-Engine“, „Drücke/Drück“, „Schließe/Schließ“, „klick“ auch mit Controller. | `Strings.swift` | behoben |
| niedrig | Dieselbe Übersicht sagt bei einem einzelnen Spiel noch „Noch niemand hat sie … probiert“ und „Nightforge startet sie noch nicht“. | `LibraryReveal.swift` | offen, liest sich noch richtig |
| niedrig | Schlägt die Anmeldung bei Epic fehl, steht der Grund in Klammern auf Englisch. | `EpicError.signInFailed` | offen, nach 0.4.0 |
| niedrig | Spielmenü am Fernseher: Bei einem langen Namen kürzt die Download-Zeile mitten in der Restzeit: „Kingdom Come: D…och 1 Std., 30 Min.“ Name und Zeit sind ein Text, der in der Mitte gekürzt wird. | Bild `menue-im-spiel-tv-720-menu-1.6-german`, `Overlay*` | behoben beim Zusammenführen: nur der Name wird gekürzt |

Für Konsole: `HintBar` liest VoiceOver Taste und Wort als zwei Halte vor („↵“, „Spielen“). `HintLine.swift` kennt beide, dort ließen sie sich
zusammenfassen.

## Am Fernseher

- **Größen:** Fließtext 13 pt wird 17,5 pt (Stufe 1,35), mit „Größerer Text“ 21 pt (1,6). Die kleinste Schrift, 10 pt in der Laufwerksliste, wird
  13,5 und 16 pt. Das Fenster ist in 1080p und 4K gleich viele Punkte groß, also bleibt die Schrift gleich hoch, 4K zeigt sie nur schärfer. Ob das
  von der Couch reicht, ist schon als J6 in `LIVETEST-0.4.md` offen.
- **Abgeschnitten** ist in den Bildern nur die Download-Zeile im Spielmenü (oben), sonst nichts, weder Deutsch noch Englisch, auch nicht mit
  größerer Schrift.
- **Fußzeile der Einstellungen:** Neben der Liste der Bereiche hat sie im Konsolenmodus weniger Platz. `RowHintTest` misst das jetzt mit: Jeder
  Hinweis passt in beiden Sprachen und beiden Größen in zwei Zeilen.
- **Kontrast** (4,5:1 ist die Marke für kleine, 3:1 für große Schrift): Konsole 6,7 bis 8,6. Spielmenü über einem weißen Bild, gerechnet: weiße
  Schrift 7,4 bis 12,6, graue 3,3 bis 5,6. Grau auf dem Glas der Einstellungen 3,2 bis 4,0, siehe Richtungsfrage 1.

## Richtungsfragen

1. **Graue Schrift auf dem Glas der Dialoge heller?** „Nicht eingerichtet“, „empfohlen“, „0 von 4 angemeldet“.
   - Vorher: `#9AA3AF` und das Grau von macOS, 3,2 bis 4,0:1. Nachher: `#B4BCC7`, 4,7 bis 5,3:1. Nur in Dialogen, sonst bleibt alles.
2. **Cover-Zeichen (EPIC, MAC, Controller) über hellen Covern dunkler?**
   - Vorher: Schleier 0,62, über einem weißen Cover 3,6:1. Nachher: 0,75, dort 5,7:1. Das Zeichen wirkt dann weniger durchsichtig.
3. **Zwei Hinweise für Lagen, in denen Nightforge heute nichts sagt** (aus `AUDIT-0.4-START.md`, dort Frage 3):
   - Stehendes Bild. Vorher: nichts. Nachher: „Das Bild steht. Halt beide Sticks gedrückt, dann kannst du das Spiel beenden.“
   - Ende kurz nach dem Bild. Vorher: nichts. Nachher: „… hat sich gleich wieder beendet. Drück noch einmal auf „Spielen“.“
4. **„Nightforge sendet von selbst nichts.“** (Einstellungen, FAQ, README): Vorher/Nachher liegt Thomas schon vor. Nicht geändert.
5. **Versionstext, nur Stil und Genauigkeit:**
   - Startoption. Vorher: „Bietet Steam mehrere an, wählst du sie dort.“ Nachher: „Kann Nightforge mehrere davon starten, wählst du sie dort.“ Grund: Manche
     Startoptionen lassen sich nur in Steams eigener Frage wählen, die zeigt die Seite nicht.
   - Ein/Aus. Vorher: „Ein/Aus neben der Uhr“. Nachher: „Ein/Aus oben rechts“. Grund: Im Konsolenmodus liegt der Status von Steam dazwischen.
6. **Webseite, FAQ** (`site/faq/index.html`, nichts geändert; README und VR stehen schon in `readme-texte-040.md` im Notizordner):
   - Einstellungen. Vorher: „Unter jedem Schalter steht, was er tut. Allgemein: Sprache, Bild, Akku und Mitteilungen.“ Nachher: „Was eine Einstellung
     bewirkt, steht unten, sobald du sie auswählst. Allgemein: Stores, Sprache, Akku und Mitteilungen.“
   - Spielstände. Vorher: „Spielstände in der Steam Cloud gleicht Steam ab.“ Nachher: „Spielstände in der Cloud gleicht Nightforge mit Steam, Epic und GOG ab.“
   - Ladebildschirm. „… gibt es noch kleine Anzeigefehler“: nach der Fernsehrunde prüfen, ob der Absatz noch stimmt.

## Live prüfen

- VoiceOver einmal mit den Ohren: Startseite, Spielseite, Einstellungen, Blatt „Optionen“ (Thomas schaltet es ein, 5 min).
- „Transparenz reduzieren“ und „Kontrast erhöhen“ je einmal einschalten: Startseite, Spielmenü über einem hellen Spiel, Einstellungen (5 min).
- Einen Epic-Download abbrechen lassen, indem kein Platz ist: Die Meldung ist ganz auf Deutsch.

## Geprüft und in Ordnung

- 1437 Texte: Platzhalter in beiden Sprachen gleich viele und in richtiger Reihenfolge, gleiche Satzzeichen am Ende, kein doppeltes Leerzeichen, überall
  „du“, deutsche Anführungszeichen.
- Vorhang: Sonst überall eine Zeile; eine zweite nur, wenn der Spieler antworten muss, beim langen ersten Start und beim Ende („Gleich bist du zurück …“).
- Versionstext gegen den Code: Konsolenfrage je Controller und Fernseher, Spielmenü, Ton, Zeiger, Buchstaben, Ruhebild nach fünf Minuten, Bild an für eine
  halbe Stunde, 21 von 22, NVIDIA-Schnittstelle, Prüfung nach Updates, ein Weg bei Anti-Cheat, Direkt aufs Display ohne Anti-Cheat, 3,5 statt 12 Sekunden,
  Updates nur laden, Bedingungen fürs Aktuellhalten, neue Käufe, Tour, Epics Gratisspiel, Laufwerk, bekannte Punkte. Messwerte sind mit `docs/TODO.md`
  verglichen, nicht neu gemessen.

## Gelaufene Testreihen

Über die Bau-Schlange, alle grün (24.12.): `VoiceOverTest`, `GlassRulesTest`, `RowHintTest`, `StringsTest`, `StringRulesTest`, `EpicTest`, `GOGTest`,
`StarterWaitTest`, `BattleNetStage2Test`, `FirstStartTest`, `SmallLogicTest`, `MenuTextTest`, `TextScaleRenderTest`, `ConsoleRenderTest`,
`DriveTakeoverTest`, `UpdatesBoardTest`. Die ganze Kette lief nicht.
