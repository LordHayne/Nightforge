# Live-Runde: Battle.net Stufe 1 und 2 (0.3.8, Stand 8.12.2026)

Gebaut und geprüft nur mit Tests auf den Beispieldateien, nie am echten Client gesehen. Grundlage: `docs/recherche/battlenet-integration.md`.
Vorher: Netzteil, Bildschirm entsperrt, Hearthstone und WoW im Client installiert und angemeldet, Nightforge mit dem Zweig `claude/battlenet-stufe2-038` (enthält Stufe 1).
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

## Stufe 2: alles beginnt in Nightforge

Alle neuen Wege stehen hinter Schaltern, standardmäßig aus. Für die Runde alle an (Nightforge danach neu starten):

`for k in battleNetSetup battleNetFrame battleNetTidyClient epicStoreSearch; do defaults write io.github.lordhayne.nightforge $k -bool true; done`

Danach zurücksetzen:

`for k in battleNetSetup battleNetFrame battleNetTidyClient epicStoreSearch; do defaults delete io.github.lordhayne.nightforge $k; done`

- `battleNetSetup`: „Battle.net holen“ richtet den Client ein; Karte zeigt „Spiele installieren“.
- `battleNetFrame`: der Vorhang beim Start bleibt stehen, wenn Battle.net ein Fenster zeigt, und rahmt es wie bei Steam. Aus: Vorhang geht weg, wie bisher.
- `epicStoreSearch`: die Suche zeigt Treffer aus Epics Store (Abschnitt 11). Aus: nur die Zeile „Epic Games im Browser durchsuchen“, wie bisher.

### 6. Battle.net einrichten (Mac ohne Client)

- Tun: Test-Mac oder Client vorher nach `~/.Trash` legen (nicht löschen), Nightforge › Launcher, Karte Battle.net: „Battle.net holen“.
- Sehen: Bühne „Battle.net wird eingerichtet“, dann Blizzards Installer im Vordergrund, goldener Rahmen um sein Fenster, Zeiger des Pads im Fenster; nach der Installation das Anmeldefenster des Clients wie bisher, danach Karte verbunden.
- Protokoll: `Battle.net setup: Blizzard's installer is checked and open`, danach `the client is installed; its sign-in is next`.
- Klären: Trägt der Installer dieselbe Team-ID wie der Client (`G847MC6JZ5`)? Sonst steht „Der Installer ist nicht von Blizzard signiert“ und Blizzards Seite öffnet sich: dann `codesign -dv --verbose=2` auf dem entpackten `Battle.net-Setup.app` in `~/Library/Application Support/Nightforge/BattleNet/Setup/unpacked` lesen (nur lesen) und die Anforderung in `BattleNetSetup.requirement` anpassen. Fragt der Installer nach dem Passwort des Macs? Bleibt sein Fenster stehen, wenn der Client schon startet?
- Fehlerweg: Netz aus, „Battle.net holen“: Meldung „Nightforge konnte Blizzards Installer nicht laden“, Blizzards Seite offen.

### 7. Spiele installieren

- Tun: Battle.net angemeldet, Karte › „Spiele installieren“, StarCraft II (oder ein anderes) › „In Battle.net installieren“.
- Sehen: Bühne „Drücke im Battle.net-Fenster auf Installieren“, Fenster mit der Spielseite, gerahmt; nach dem Druck auf Installieren tritt der Client zurück, die Bühne zeigt Cover und Fortschritt; am Ende Hinweis „… ist installiert“, Karte steht in der Bibliothek.
- Protokoll: `Battle.net install: <Spiel>'s page is open`, `the Agent is downloading`, `is through`.
- Klären: Öffnet `battlenet://S2` bei einem nicht installierten Spiel die Seite mit „Installieren“ (und `battlenet://WoW` für Classic)? Zeigt `product.db` den Download als `operation` update bei `installed`/`playable` aus (`stat`/Karte „lädt“)? Nach 5 Minuten ohne Druck: Fenster bleibt, keine Meldung. B bricht die Bühne ab, der Download im Client läuft weiter.

### 8. Overwatch über Steam

- Tun: Karte › „Spiele installieren“ › Overwatch › „Über Steam laden“.
- Sehen: Dieselbe Frage wie bei einem kostenlosen Steam-Spiel in der Suche (Lizenz hinzufügen), danach lädt Steam. Overwatch fehlt in der Liste, sobald Steams Kopie in der Bibliothek steht.

### 9. Fenster auf dem Vorhang (`battleNetFrame`)

- Tun: Abmelden, Spiel über Nightforge starten (Anmeldung), und Spiel mit wartendem Update starten.
- Sehen: Vorhang bleibt, Zeile „Battle.net wartet auf dich“, Rahmen um Blizzards Fenster, Zeiger des Pads im Fenster; ohne Fenster nach 8 s geht der Vorhang wie bisher weg.
- Protokoll: `Curtain stays for <Spiel>: Steam asks something, on the curtain` (der Text sagt Steam, gemeint ist hier Battle.net).
- Klären: Gehört das Fenster einem Prozess in `Battle.net.app`? Wenn nicht, bleibt der Rahmen aus und der Vorhang geht nach 8 s weg.

### 10. Epic-Spiel eines anderen Launchers (`OtherLauncher`)

- Tun: Epic verbunden, Skull and Bones in der Epic-Bibliothek; Nightforge öffnen, Bibliothek ansehen, Karte öffnen. Dann Schnellmenü (Rechtsklick) und die Pad-Taste für das Spiel.
- Sehen: Skull and Bones steht mit Cover als Karte, Abzeichen statt Download-Zeichen mit „Läuft über Ubisoft Connect“; auf der Seite derselbe Satz als große Zeile und „Nightforge kann Spiele aus Ubisoft Connect noch nicht starten.“; kein Laden-, kein Spielen-Knopf, im Schnellmenü weder Laden noch Spielen. Filter „Nur auf diesem Mac“ zeigt es nicht, auch wenn Dateien da sind.
- Protokoll: keine Zeile von `legendary install` oder `legendary launch` für das Spiel.
- Klären: Stehen `ThirdPartyManagedProvider` und `ThirdPartyManagedApp` bei anderen Spielen (EA) mit denselben Werten wie angenommen (`UbisoftConnect`, `Uplay`, `Origin`, `EA`)? Ein anderer Wert zeigt „Läuft über einen anderen Launcher“.

### 11. Epic in der Suche (`epicStoreSearch`)

- Tun: Schalter an (Zeile oben), Nightforge neu starten. Bibliothek, Suchfeld: „borderlands“, dann „fall guys“, dann ein Spiel, das du bei Epic schon hast. Einmal mit Epic verbunden (Anmeldung gilt), einmal abgemeldet oder nach einem Tag ohne Nightforge (Token abgelaufen).
- Sehen: Nach kurzer Pause Treffer von Epic neben denen von Steam und GOG, mit Cover, Preis (kostenlos als „Kostenlos“) und Seite im Browser (`store.epicgames.com/<de|en-US>/p/…`); ein Spiel, das du bei Epic hast, erscheint als deine Karte, nicht als Treffer; ein Spiel bei zwei Stores ist eine Karte. Die Browser-Zeile bleibt darunter. Ohne Netz oder bei Abweisung: keine Epic-Treffer, nichts bricht.
- Protokoll: keine Zeile mit dem Token; kein Abruf im Hintergrund, nur beim Suchen.
- Klären: Antwortet `launcher.store.epicgames.com/graphql` auf den Launcher-User-Agent (`EpicGamesLauncher/14.0.8-22004686+++Portal+Release-Live`, aus legendarys `egs.py`), ohne Token und mit Token? Bei 403 oder Leere: stimmt die Version noch (Epics Launcher ist neuer)? Sind Preise im Format des Landes, Cover (`OfferImageTall`) da, öffnet der Link die Produktseite (auch bei Bundles unter `/bundles/`)? Kommen Add-ons oder Demos durch?

### 12. GeForce-NOW-Knopf bei Epic-Spielen anderer Launcher

- Tun: Skull and Bones in der Epic-Bibliothek; Karte, Schnellmenü, Pad-Taste für das Spiel.
- Sehen: Neben „Läuft über Ubisoft Connect“ der Knopf „Play on GeForce Now“ (Seite `play.geforcenow.com`); er fehlt bei einem Epic-Spiel eines anderen Launchers, dessen Titel kein Profil mit `geforceNow` trifft.
