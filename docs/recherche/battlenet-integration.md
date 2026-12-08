# Battle.net so einbinden wie Steam

Prüfung vom 7.12.2026 auf `main` d7c6f5e4. Nur gelesen: kein Code geändert, weder Nightforge noch Battle.net noch Steam
gestartet, nirgends angemeldet, den Agent nicht angesprochen. Was nicht belegt ist, steht als **ungeprüft** da.
Grundlage und Vorgeschichte: [battlenet.md](battlenet.md).

## Kurzfassung

- **Blizzards Mac-Spiele (WoW, Hearthstone, StarCraft II …): ja, weitgehend.** Start und Spielende laufen schon
  (Hearthstone live am 21.11.). Der Eindruck „Workaround“ kommt vor allem aus Lücken in Nightforge selbst: keine Cover,
  der Vorhang kommt spät, „Update & Play“ endet in einer Meldung, Client und Spiele muss man selbst holen.
- **Im Blizzard-Fenster bleiben:** Anmeldung, Zwei-Faktor, Nutzungsbedingungen, Installationsordner, seltene Rückfragen.
- **Besessene, nicht installierte Spiele** gibt es nur über eine undokumentierte Kontoseite nach Web-Anmeldung.
- **Overwatch** ist über Steam bereits eingebaut. Windows-Battle.net im eigenen Prefix wäre ein eigenes Vorhaben.
- **Empfehlung:** Stufe 1 und 2 (zusammen 5–7 Worker-Tage). Stufe 3 und 4 nicht.

## 1. Ist-Stand: Steam gegen Battle.net

| Schritt | Steam | Battle.net (Mac-Client) | Blizzard-Fenster zu sehen? |
|---|---|---|---|
| Client holen | Nightforge richtet Steam selbst ein | Browser öffnet Blizzards Downloadseite | Installation von Hand |
| Anmelden | Steams Fenster über dem Vorhang, QR-Code, einmal | Blizzards Fenster auf der Anmeldebühne; Stand aus dem Client-Log | ja, mit Tastatur |
| Bibliothek installiert | aus Steams Dateien | aus `product.db`, nur lesend; verknüpft sich selbst | nein |
| Bibliothek besessen | ja, aus Steams Dateien | **fehlt** | – |
| Cover und Daten | lokal, CDN, Store-Angaben | nur Overwatch, Diablo IV, CoD (Steam-Zwilling); sonst Textkachel | – |
| Installieren | aus Nightforge, mit Fortschritt, Abbruch, Platzprüfung | nur Anzeige eines laufenden Downloads, kein Abbruch; nur interne Platte | ja, ganz |
| Updates | „Update & Play“, Fortschritt auf dem Vorhang | Hinweis, Spielseite öffnet sich, danach erneut Spielen | ja |
| Start | verstecktes Steam | versteckter Client + `--exec="launch <Code>"` | nur bei Anmeldung oder Rückfrage |
| Vorhang | sofort beim Klick | erst wenn der Client bereit ist; geht bei Rückfragen ganz weg | – |
| Fenster | verborgen; Fragen werden gerahmt, Pad-Zeiger kommt hinein | `hide()`; Fenster wird nicht erkannt; Dock-Symbol bleibt | ja |
| Overlay | ja | wie bei jedem Mac-Spiel (für Battle.net einzeln nicht belegt) | nein |
| Spielende | Prozesse im Spielordner | ebenso; live belegt, Spielzeit misst Nightforge selbst | ungeprüft: kommt das Fenster nach dem Spiel vor? |
| Spielstände | Steam-Cloud-Stand wird gezeigt | liegen bei Blizzard, keine Zeile | nein |
| Controller | durchgehend, Anmeldung per QR | Nightforge selbst ja; Zeiger im Client **ungeprüft** | Tastatur für die Anmeldung |
| Ohne Internet | Offline-Modus, wenn gemerkt | Karte sagt „braucht Internet“ (Blizzards Offline-Modus **ungeprüft**) | – |

Live-Stand 21.11. ([TODO](../TODO.md)): Hearthstone aus Nightforge gestartet, nach 6 s vorn, Ende erkannt, in 4 s zurück;
über dem Spiel stand kurz ein macOS-Mitteilungsfenster. B während der Anmeldung ist nie geprüft worden.

Auf dem heutigen Entwicklungs-Mac stehen in `product.db` nur Client und Agent, kein Spiel. Das jüngste Client-Log (4.12.)
endet nach 3 s mit „AgentClient failed to connect“.

### Wo es sich wie ein Workaround anfühlt

Pfade unter `Sources/Nightforge/`, nach Sichtbarkeit.

1. **Textkacheln statt Cover** für WoW, Hearthstone und die anderen Mac-Titel: `BattleNetLibrary.swift:30–38` (kein
   `steamTwin`), `GameInfoStore.swift:156` und `188` (Battle.net wird übersprungen), `LibraryView.swift:2006` (`TypoCover`).
2. **„Update & Play“ hält nicht, was es sagt:** `LibraryView.swift:1900` und `2158` versprechen das Update vor dem
   Start; `LibraryModel.swift:732–735` zeigt eine Fehlermeldung und schickt in den Client.
3. **Vorhang erst spät:** `LibraryModel.swift:746–748`. Bis dahin (bis 90 s) ändert sich nur der Text im Knopf. Steam hat
   den Vorhang sofort (`LibraryModel.swift:3920`, `5079`).
4. **Client von Hand:** `Launchers.swift:206` und `372` öffnen nur eine Webseite.
5. **Kein Installieren:** `BattleNetStore.swift:95–106`; was nicht in `product.db` steht, gibt es in Nightforge nicht.
6. **Rückfragen werden geraten:** Nach 30 s ohne Spielprozess gilt „Battle.net fragt etwas“ (`BattleNetStart.swift:151`),
   dann geht der Vorhang weg, statt das Fenster zu rahmen (`LibraryModel.swift:2181`).
7. **Client bleibt:** versteckt gestartet (`BattleNetStart.swift:199–207`), aber im Dock, und nach Nightforge läuft er
   weiter. Das war Absicht (ein Beenden könnte einen Download treffen). Sein Dock-Symbol zu entfernen hieße, Blizzards
   App zu ändern.
8. **Anmeldung nur mit Tastatur** (`SignInStage.swift:203–207`). Das bleibt so.
9. **Windows-Titel:** eine Karte aus einem Windows-Client sagt nur „geht noch nicht“ (`LibraryModel.swift:5034–5036`).
   Nightforge richtet keinen Windows-Client ein.

Anfällig ist außerdem die Anmelde-Erkennung über zwei Logzeilen (`Launchers.swift:217–245`). Enthält ein neues Log keine
davon (wie das vom 4.12.), zählt ein älteres.

## 2. Was Battle.net ohne sein Fenster zulässt

### Start

| Weg | Ergebnis | Beleg |
|---|---|---|
| `--exec="launch <Code>"` an den laufenden Client | startet das Spiel | live am 21.11.; ebenso [Lutris](https://github.com/lutris/lutris/blob/master/lutris/services/battlenet.py), [Playnite](https://github.com/JosefNemec/PlayniteExtensions/blob/master/source/Libraries/BattleNetLibrary/BattleNetGameController.cs), [bnetlauncher](https://github.com/dafzor/bnetlauncher) |
| `battlenet://<Code>` | öffnet nur die Spielseite | [Blizzard-Forum](https://us.forums.blizzard.com/en/blizzard/t/shortcuts-do-not-actually-start-the-games/1797); Schema in der `Info.plist` des Mac-Clients nachgesehen |
| `battlenet://` mit Aktion `launch`/`install`/`update` | **ungeprüft** | die Wörter stehen im Client-Kern (2.53.8, nur `strings`), die URL-Form ist unbekannt |
| Spiel direkt starten | ohne Anmelde-Übergabe und Update; nicht nutzen | [battlenet.md](battlenet.md), „`--exec` startet nur über die laufende, angemeldete Battle.net-App“ |

**Wer braucht den Client?** Praktisch alle Mac-Titel. Overwatch und Diablo IV kommen auf Steam ohne ihn aus
(Kontoverknüpfung); bei Diablo II: Resurrected sind die Berichte widersprüchlich. Call of Duty hat Kernel-Anti-Cheat
(RICOCHET) und läuft auf dem Mac auf keinem Weg.

### Der Agent

Der Blizzard-Agent bietet eine HTTP-Schnittstelle auf `127.0.0.1`. [Battle.Net-Installer](https://github.com/barncastle/Battle.Net-Installer)
(nur Windows, **ohne Lizenzdatei**, also kein Code zu übernehmen) holt sich mit `GET /agent` ein Token und installiert,
aktualisiert und repariert damit über `/install`, `/update`, `/repair` samt Fortschritt. Voraussetzung laut README:
Client installiert, aktuell, kürzlich angemeldet.

Das Agent-Log dieses Macs (23.11.) zeigt, dass Blizzards Mac-Client dieselben Wege benutzt: `GET /agent`,
`POST /register`, `POST /install`, wiederholtes `GET /install` als Fortschrittsabfrage, `/version`, `/update`,
`/uninstall`, `/priorities`, `/gamesession`. Ob der Mac-Agent einen fremden Aufrufer annimmt, ist **ungeprüft**; ebenso,
ob dabei die Nutzungsbedingungen eines Spiels übersprungen würden. Rechtlich ist das eine andere Stufe als Dateien lesen:
Die EULA untersagt Verbindungen durch nicht zugelassene Programme ([battlenet.md](battlenet.md), Teil 5).

### Lokale Daten

| Quelle | Sagt | Sagt nicht |
|---|---|---|
| `/Users/Shared/Battle.net/Agent/product.db` | installiert, spielbar, Update offen, Fortschritt, Größe, Ordner, laufender Vorgang. Enthält das Kontoland: nie loggen | Besitz, Anmeldung |
| `~/Library/Application Support/Battle.net/Battle.net.config` | Client-Einstellungen, je Spiel einzelne Merker, Felder zur letzten Anmeldung (nicht lesen) | Besitz: Einträge für Overwatch und WoW stehen hier, obwohl keines installiert ist |
| Client-Logs | angemeldet oder nicht; Start angenommen, abgelehnt, abgebrochen. Enthalten Mailadresse und Land: nur feste Zeilen suchen | eine Zeile für das Spielende ist nicht bekannt, dafür dienen die Prozesse |
| Agent-Logs (`Agent.<n>/Logs/Operations-*.log`) | Beginn und Ende von Update, Prüfung, Deinstallation je Produkt | – |

Wie oft der Agent `product.db` während eines Downloads neu schreibt, ist **ungeprüft**.

### Besessene Spiele

Eine offizielle API gibt es nicht. Playnite meldet den Nutzer in einer Web-Ansicht an und liest
`account.battle.net/api/games-and-subs` und `classic-games`
([BattleNetAccountClient.cs](https://github.com/JosefNemec/PlayniteExtensions/blob/master/source/Libraries/BattleNetLibrary/Services/BattleNetAccountClient.cs)).
Das Passwort ginge nur an Blizzards Seite, die Sitzung (Cookies) läge aber bei Nightforge, sie läuft ab, und die
Schnittstelle ist undokumentiert. Empfehlung: nicht bauen. Aus lokalen Dateien lässt sich der Besitz nicht lesen.

## 3. Wie andere es lösen

| Projekt | Technik | Lizenz | Haltbarkeit |
|---|---|---|---|
| [Lutris](https://github.com/lutris/lutris/blob/master/lutris/services/battlenet.py) (Linux) | Windows-Client in Wine, liest `product.db`, Start per `--exec`, Installieren im Client-Fenster, fester Titelkatalog | GPL-3.0 | gepflegt; Startweg 3/2026 repariert, 22.11.2026 nachgebessert |
| [Bottles](https://github.com/bottlesdevs/programs/blob/HEAD/Games/battlenet.yml) (Linux) | nur Installationsrezept: WebView2 für die Anmeldung, `--in-process-gpu`, passt `Battle.net.config` an | GPL-3.0 (App) | Rezept wechselt mit dem Client (alte Kniffe entfernt, neue dazu) |
| CrossOver | Client in einer Bottle, Bedienung im Client | kommerziell, Wine-Teile LGPL | Overwatch und Diablo IV fielen März–Mai 2026 aus, bis [CrossOver 26.1 mit macOS 26.5](https://www.codeweavers.com/blog/mjohnson/2026/5/18/finally-diablo-iv-and-overwatch-are-playable-with-crossover-261-macos-265) |
| [Heroic](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/issues/4575) | kein Battle.net (Wunsch offen seit 2025) | GPL-3.0 | – |
| [Mythic](https://github.com/MythicApp/Mythic) (Mac) | kein Battle.net gefunden (README: Epic) | GPL-3.0 | – |
| [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) (Mac) | baut Wine-Hüllen, keine Einbindung | keine erkannt | [Diablo IV brach mit Season 14](https://github.com/Sikarugir-App/Sikarugir/issues/242) |
| [bnetlauncher](https://github.com/dafzor/bnetlauncher) (Windows) | Client starten, warten, `--exec`; für Classic/PTR ein simulierter Klick | GPL-3.0 | nur noch Wartungsmodus |
| [Playnite](https://codeberg.org/CrowIsTaken/PlayniteExtensions) (Windows) | `product.db`/Registry, `--exec`, Installieren öffnet den Client, Besitz per Web-Anmeldung | MIT | nach Codeberg umgezogen; Titeltabelle von Hand |
| [Recall](https://github.com/AsherJN/recall) (Mac, nur Overwatch) | eigener Windows-Client in Wine, Anmelden und Installieren im Client, Client wird nach Spielstart beendet | Apache-2.0 | sehr aktiv (1.6.7 am 22.11.), braucht macOS 26.5 |
| [D4Mac](https://github.com/MichaelLod/D4Mac) (Mac) | Wine + GPTK für Diablo IV und II | laut README MIT | bekannte Hänger unter macOS < 26.5 |

Wer Battle.net einbindet, lässt Anmelden und Installieren im Blizzard-Fenster und startet per `--exec`, also auf dem Weg,
den Nightforge heute schon nutzt. Ohne Fenster installiert von den geprüften nur Battle.Net-Installer, über den Agent.

## 4. Vorschlag in Stufen

Aufwand in Worker-Tagen, geschätzt.

### Stufe 0: kurzer Live-Check (0,5 Tage, etwa 45 Minuten mit dem Nutzer)

Der Nutzer meldet sich an und installiert Hearthstone, bei Interesse WoW. Zu klären:

- Startet `--exec` noch, mit laufendem und mit beendetem Client? Bricht B während der Anmeldung ab?
- Zeigt der Client nach dem Spielende ein Fenster?
- Was macht `launch <Code>` bei offenem Update: nur Update, Update und Start, gar nichts?
- Öffnet `battlenet://<Code>` bei einem nicht installierten Spiel die Seite mit dem Installieren-Knopf?
- Wie oft schreibt der Agent `product.db` während des Downloads?
- Erreicht der Pad-Zeiger das Client-Fenster?

### Stufe 1: ein Battle.net-Spiel sieht aus und startet wie jedes andere (2–3 Tage, Risiko niedrig)

1. **Cover und Texte** über `gamesdb.gog.com`, den Dienst, den Nightforge für Epic und GOG schon fragt, mit Plattform
   `battlenet`. Am 7.12. geprüft: Titelbild und Hintergrund kommen für `wow`, `wow_classic`, `hs_beta`, `s2` und über die
   Titelnummer für Diablo III (17459), StarCraft (21297), Warcraft III (22323), Heroes (1214607983). Für
   `wow_classic_era` kommt nichts. Es geht nur der Produktcode hinaus.
2. **Vorhang ab dem Klick**, wie bei Steam.
3. **Updates:** Spielseite zeigen, `product.db` beobachten, nach dem Update selbst starten. Bis dahin heißt der Knopf
   „In Battle.net aktualisieren“.
4. **Aufräumen:** Client nach dem Spiel wieder verbergen; mit Nightforge beenden, wenn `product.db` keinen Vorgang zeigt.
5. `product.db` beobachten, damit Installationen und Updates sofort auf der Karte stehen.

### Stufe 2: alles beginnt in Nightforge (3–4 Tage, Risiko niedrig bis mittel)

1. **„Battle.net einrichten“:** Nightforge lädt Blizzards Installer, prüft die Signatur und öffnet ihn. Adresse und
   Team-ID sind noch zu bestimmen.
2. **Installieren:** Auf der Battle.net-Karte (nicht ungefragt in der Bibliothek) stehen die gängigen Mac-Titel.
   „In Battle.net installieren“ öffnet die Spielseite auf einer Bühne wie bei der Anmeldung. Sobald `product.db` den
   Download zeigt, verschwindet der Client und Nightforge zeigt den Fortschritt.
3. **Overwatch** steht dort mit „Über Steam laden“: ein Klick auf dem vorhandenen, erprobten Weg.
4. **Fenster erkennen** wie bei Steam (`SteamWindow`): auf dem Vorhang rahmen, Pad-Zeiger hineinsetzen.

Risiko: `battlenet://` muss weiter die Spielseite öffnen; sonst bleibt der Client auf seiner Startseite und der Spieler
sucht dort selbst.

### Stufe 3: Installieren und Aktualisieren über den Agent (3–5 Tage plus Dauerpflege, Risiko hoch)

Gewinn: Die Klicks im Blizzard-Fenster beim Installieren entfallen, ein Abbruch aus Nightforge würde möglich. Dagegen:
undokumentiert, ändert sich mit Agent-Updates, Nightforge hielte ein Zugriffstoken, EULA-Frage, auf dem Mac nie
erprobt. **Nicht empfohlen.**

### Stufe 4: Windows-Battle.net im eigenen Prefix (10–15 Tage, Risiko hoch)

Brächte Diablo IV und II für Battle.net-Besitzer und Overwatch ohne Steam. Offen: Client und Anmeldung unter unserem
winecx, eigener wineserver neben Steams, Grafikumgebung, Fenster. Blizzard unterstützt den Weg nicht. **Jetzt nicht;**
neu bewerten, wenn Diablo IV gefragt ist. Ein fertiger Live-Plan liegt bei den Sitzungsnotizen (`battlenet-live-plan.md`).

### Risiken, die alle Stufen betreffen

- **Rosetta:** Der Mac-Client 2.53.8 ist reines x86_64 (`lipo`). Eine Ankündigung von Blizzard für Apple Silicon wurde
  nicht gefunden ([Forum, ab 8.11.](https://us.forums.blizzard.com/en/blizzard/t/battlenet-for-macos-still-running-under-rosetta-2-in-2026/60412));
  Blizzards Supportartikel 385709 dazu liegt hinter einer Anmeldung (**ungeprüft**). Ab macOS 28 kann der ganze Mac-Weg
  ausfallen, auch für das native WoW. Das spricht gegen teure Stufen am Mac-Client.
- **Blizzard ändert Interna:** `--exec`, Logzeilen und `product.db` sind undokumentiert. Fällt `--exec` weg, bleibt der
  heutige Rückfall: Fenster zeigen, der Spieler drückt dort auf Spielen, Nightforge folgt dem Spiel.

## Empfehlung

Mit Stufe 0 und 1 anfangen, darin zuerst die Cover (wenig Arbeit, sofort sichtbar). Danach Stufe 2, passend zu den
Ergebnissen des Live-Checks. Für Overwatch bleibt Steam der Weg. WoW läuft über den Mac-Client und gewinnt durch Stufe 1
und 2 am meisten.
