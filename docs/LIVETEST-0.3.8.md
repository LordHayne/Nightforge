# Live-Runde: Battle.net Stufe 1 (0.3.8, Stand 8.12.2026)

Gebaut und geprüft nur mit Tests auf den Beispieldateien, nie am echten Client gesehen. Grundlage: `docs/recherche/battlenet-integration.md`.
Vorher: Netzteil, Bildschirm entsperrt, Hearthstone und WoW im Client installiert und angemeldet, Nightforge mit dem Zweig `claude/battlenet-stufe1-038`.
Protokoll: `~/Library/Application Support/Nightforge/Logs/wine.log`.

## Stufe 0: die Fragen aus dem Bericht

| Frage | Tun | Sehen |
|---|---|---|
| Startet `--exec` noch? | Hearthstone: Client läuft, Spielen drücken; dann Client beenden und noch einmal | Spiel startet; Zeile `Game launch options` im Client-Log |
| Bricht B bei der Anmeldung ab? | Abmelden, Spielen, im Client-Fenster B am Pad | Start endet ohne Hänger |
| Fenster nach dem Spielende? | Spiel beenden, Client nicht anfassen | Kommt sein Fenster nach vorn? (Ja: Schalter unten wird gebraucht) |
| `launch <Code>` bei offenem Update? | Ein Spiel mit wartendem Update über Nightforge starten (auf ein echtes Update warten) | Nur Update, Update und Start, oder nichts: aufschreiben |
| `battlenet://<Code>` bei nicht installiertem Spiel? | Im Browser `battlenet://s2` öffnen | Spielseite mit „Installieren“? |
| Wie oft schreibt der Agent `product.db`? | `stat -f %m /Users/Shared/Battle.net/Agent/product.db` alle 2 s während eines Downloads | Wie oft ändert sich die Zeit |
| Erreicht der Pad-Zeiger das Client-Fenster? | Anmeldefenster offen, Stick am Pad | Zeiger bewegt sich im Fenster |

## 1. Cover und Texte

- Tun: Battle.net verbunden, Nightforge starten (WoW, Hearthstone oder StarCraft II installiert).
- Sehen: Karte mit Cover statt Schrift-Kachel, Seite mit Hintergrund und Beschreibung (englisch). `wow_classic_era` behält die Kachel.
- Protokoll: keines; die Bilder kommen von `gamesdb.gog.com`, nur der Produktcode geht hinaus.

## 2. Vorhang ab dem Klick

- Tun: Hearthstone, Client beendet; Spielen drücken.
- Sehen: Vorhang sofort, nicht erst nach Minuten; bei Abmeldung geht er weg und das Client-Fenster kommt, danach zurück.
- Protokoll: `Curtain stays for` fehlt bei der Anmeldung, dafür `Curtain away for <Spiel>: the saves to choose or Battle.net's window are what's asked`.

## 3. Updates

- Tun: Spiel mit wartendem Update, Spielen drücken. Knopf vorher: „In Battle.net aktualisieren · <Größe>“.
- Sehen: Client öffnet die Spielseite, Vorhang weg, Zeile „Aktualisiere im Battle.net-Fenster“; dort Update drücken; nach dem Ende startet das Spiel von selbst.
- Protokoll: `Battle.net: <Spiel> has an update waiting` und danach `the update of <Spiel> is through, starting it`.
- Klären: Zeigt der Agent Update/Reparatur als Vorgang und danach `playable` und `updateComplete`? B bricht das Warten ab.

## 4. Aufräumen (Schalter, standardmäßig aus)

- Einschalten: `defaults write <Bundle-ID von Nightforge> battleNetTidyClient -bool true` (Nightforge neu starten). Aus: `-bool false`.
- Tun: Spiel über Nightforge starten (Client war aus), beenden, dann Nightforge beenden.
- Sehen: Client nach dem Spiel versteckt; mit Nightforge beendet, wenn nichts lädt; bleibt, wenn ein Download läuft oder der Client vor Nightforge schon offen war.
- Protokoll: `Battle.net ends with Nightforge: nothing under way in product.db` oder `Battle.net stays: …`.

## 5. product.db beobachten

- Tun: Nightforge offen lassen, in Battle.net ein Spiel installieren, dann ein Update fertig laufen lassen.
- Sehen: Karte erscheint bzw. „Update“ verschwindet binnen weniger Sekunden, ohne Zurückschalten oder Neuladen.
