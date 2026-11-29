# Schlanke Landingpage (Variante A): was vom Board abweicht oder neu ist

Stand 29.11.2026, Zweig `claude/site-schlank-04`. Nichts davon ist online.

## Startseite

Alle Texte wie im Board (`docs/entwuerfe/landingpage/`, Variante A): 434 sichtbare Wörter deutsch, 448 englisch, im Browser
nachgezählt. Der Hinweis „Platzhalter-Bild“ ist nicht auf der Seite.

## Fragen (`site/faq/`)

Das Board nennt nur einige Überschriften. Die Antworten sind die Sätze der bisherigen Seite an neuem Platz. Hier steht jede
Stelle, die nicht wörtlich übernommen ist.

| Stelle | Vorher | Nachher (DE · EN) |
|---|---|---|
| Titel und Unterzeile | – | „Fragen und Grenzen. Einrichtung, Grenzen und die Funktionen im Einzelnen.“ · “Questions and limits. Setup, limits and the features one by one.” |
| Vorschautext der Seite | – | „Einrichtung, Grenzen und die Funktionen von Nightforge, dem kostenlosen Spiele-Launcher für Macs mit Apple-Chip.“ · “Setup, limits and features of Nightforge, the free game launcher for Apple silicon Macs.” |
| Gruppen | – | „Einrichtung“, „Spielen“, „Wenn etwas nicht geht“, „Mehr“ · “Setup”, “Playing”, “When something doesn’t work”, “More” |
| Neue Überschriften | – | „Wie installiere ich Nightforge?“, „Wie kommen Updates?“, „Einstellungen“, „Tippen und Zeiger“, „Die letzten Versionen“ (die übrigen aus der Liste „Wohin“ oder von den bisherigen Abschnitten) |
| Installieren, DMG | „Weil Nightforge nicht bei Apple registriert ist, fragt macOS beim ersten Öffnen aus dem DMG nach …“ | Der Satz aus dem Board („Beim ersten Öffnen“), mit „aus dem DMG“: „Zieh Nightforge aus dem DMG in den Programme-Ordner und öffne es. …“ |
| Terminal, letzter Satz | „Mit der Terminal-Zeile entfällt das.“ | „Mit der Terminal-Zeile entfällt „Dennoch öffnen“.“ · “The Terminal line skips “Open Anyway”.” |
| Updates | „Danach aktualisiert sich Nightforge selbst: …“ | „Nightforge aktualisiert sich selbst: …“ · “Nightforge updates itself: …” (ohne “from then on”) |
| Mac oder Windows | „… nimmt Nightforge die Mac-Version.“ / „Läuft eine Mac-Version nicht, startet die Windows-Version mit deinen Spielständen.“ | Die Sätze der Kachel aus dem Board, dazu „Deine Spielstände kommen mit.“ · “Your saves come along.” |
| DirectX 10/11 | „DirectX 10 und 11 sind gut abgedeckt.“ und im Diagramm „… gehen über DXMT direkt auf Metal.“ | Ein Satz: „DirectX 10 und 11 sind gut abgedeckt, sie gehen über DXMT direkt auf Metal.“ · “…are well covered; they go straight to Metal through DXMT.” |
| DirectX 9 | „… mit KosmicKrisp werden (siehe „Geplant“).“ | „… mit KosmicKrisp werden, noch ohne Termin.“ · “…should make it faster, no date yet.” (den Abschnitt „Geplant“ gibt es auf der Seite nicht mehr) |
| DirectX 12 | „Seit 0.3.5 gilt die 60-FPS-Grenze auch dort.“ | „Die Bildratengrenze gilt auch dort.“ · “The frame rate limit holds there too.” (keine FPS-Zahlen, so das Board) |
| Controller | Satz zu Y und Touchpad im Absatz | Steht unter „Tippen und Zeiger“ mit den Sätzen der beiden Kacheln. |
| Infos zum Spiel, englisch | “… right on the game’s page. Beside it …” | “… are right on the game’s page. Beside them …” |
| Datenschutz | Kachel „Ohne Konto und ohne Telemetrie“ | Davor der Satz aus dem Board: „Nightforge braucht kein eigenes Konto und sendet keine Telemetrie.“ |
| Kachel „Overwatch läuft“ | „Über Steam, auf DXMT. …“ | Überschrift „Overwatch“, Satz „Overwatch läuft über Steam, auf DXMT. …“ |
| Zeitleiste, Einleitung | „Die erste Version entstand am 24. Oktober 2026. …“ | „Der neueste Eintrag steht unten. Was vor 0.3.0 dazukam, steht in der Geschichte.“ · “The newest entry is at the bottom. What came before 0.3.0 is in the history.” |
| Zeitleiste, 29.11. | – | **„0.3.6: Weniger Warten auf Steam.** Öffnest du Nightforge nach einem Update oder gleich nach dem Beenden wieder, startet Steam für Windows jetzt früher. Bei WARDOGS und EA SPORTS FC 27 sagt Nightforge vor dem Download, dass ihr Anti-Cheat auf dem Mac nicht läuft.“ · **“0.3.6: Less waiting for Steam.** When you reopen Nightforge after an update or right after quitting it, Steam for Windows now starts sooner. For WARDOGS and EA SPORTS FC 27, Nightforge says before the download that their anti-cheat doesn’t run on a Mac.” |
| Unter der Zeitleiste | – | „Alle Versionen auf GitHub ›“ · “All releases on GitHub ›” |

## Weggefallen, steht nirgends mehr

- Die großen Überschriften der Abschnitte („Drei Schritte, bis das erste Spiel läuft“, „Scharf und gleichmäßig, ohne
  Einstellen“ usw.), „Gibt es nur in Nightforge“, „Hol dir Nightforge.“ und die Bildunterschrift zur Startseite.
- „Einschalten. Und genießen.“ samt der gezeichneten Menüleiste um das alte Bild.
- „Was als Nächstes kommt“ steht nach der Liste „Wohin“ nur noch im README, also nur auf Englisch.

## Außerhalb der Seite

- `README.md`: der Satz zum Tippen mit beiden Daumen und oben ein Link „Questions“ auf die FAQ (erreichbar, sobald die
  Seite veröffentlicht ist).
- `site/geprueft/`: Kopf- und Fußzeile wie auf den neuen Seiten.
- Die letzten Versionen stehen auf `site/faq/`, nicht auf der Startseite (Variante A hat dort keine Zeitleiste).
- Die Controller- und die Spielinfo-Aufnahme gibt es nur auf Deutsch; bisher waren sie auch auf der englischen Seite zu
  sehen, jetzt nur auf der deutschen.
- Unverändert und nicht Teil des Boards: „Switch on. And enjoy.“ ist von der Seite weg, im README steht noch „Switch it on and
  enjoy.“ und „Free, one click, no fiddling.“; das Vorschaubild `og.jpg` und das README-Banner sagen „Every game. One place.“
