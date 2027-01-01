# Audit 0.4: Dateien – Verschieben, Entfernen, Laufwerke, Spielstände

Stand 24.12.2026, Zweig `claude/audit-dateien-04` von `15b693ac`. Ziel: Nightforge löscht und überschreibt nie etwas, das der Spieler
behalten wollte, auch nicht bei Abbruch, voller Platte oder abgezogenem Laufwerk.

Gelesen: jede Stelle in `Sources/Nightforge`, die löscht, verschiebt, ersetzt oder kopiert (138 × `removeItem`, 27 × `moveItem`,
34 × `copyItem`, 7 × `replaceItemAt`, 1 × `trashItem`, dazu `rename`, `unlink`, `ditto` und die eingebetteten Skripte), ganz gelesen
`GameMove.swift`, `DriveMoves.swift`, `CompleteRemoval.swift`, `SaveTransfer.swift`, `ForgetDrive.swift`, `Migration.swift`,
`CloudSaves.swift`, die Entfernen-Wege aller Stores, `scripts/install.sh`. Für den Cloud-Abgleich die Quellen von gogdl 1.4.0
(`gogdl/saves.py`) und legendary 0.21.1 (`cli.py`, `core.py`, `models/game.py`), das sind die Versionen aus `components/manifest.json`.
Kein Spiel, kein Wine, kein Nightforge wurde gestartet; Tests nur mit Wegwerf-Ordnern.

Was die Code-Prüfung (`AUDIT-0.4-CODE.md`) schon behoben hat, steht hier nicht noch einmal: Spielstände beim Wechsel zwischen
Windows- und Mac-Version (alle oder keiner), das Aufräumen unfertiger Kopien, Cookies beim vollständigen Entfernen.

## Befunde

| Nr. | Priorität | Befund | Stand |
|---|---|---|---|
| 1 | hoch | Ein Spiel entfernen nimmt den ganzen Spielordner mit, auch Spielstände und Mods darin; die Frage nennt nur die Cloud | Die Frage nennt es jetzt (Richtungsfrage 1, Satz a); eine Sicherung gibt es nicht |
| 2 | hoch | GOG: Nach einem Konflikt (hier und in der Cloud geändert) hieß es „Dein Spielstand ist bei GOG.“; der Abgleich nach der nächsten Runde schreibt dann die Stände dieses Macs über die der Cloud | behoben in 0.4.1 (`CloudSaveSync.swift`): Ein Stand ersetzt nur den, aus dem er entstanden ist; sonst bleiben beide |
| 3 | mittel | Epic: Der Stand mit dem jüngeren Datum gewinnt, ohne Sicherung; legendary löscht die Stände auf dem Mac, bevor es die aus der Cloud holt | behoben in 0.4.1 (`CloudSaveSync.swift`): Ein Stand ersetzt nur den, aus dem er entstanden ist; sonst bleiben beide |
| 4 | mittel | Umzug: Brach das Löschen des Originals ab (Nightforge beendet, Strom weg), blieb ein halb gelöschter Spielordner unter dem Namen des Spiels, den nichts zeigt und nichts wegräumt | behoben |
| 5 | mittel | Umzug: Verschwand die Quelle während der Prüfung (Laufwerk abgezogen), galt die Kopie als geprüft und wurde dem Store gemeldet; bei Steam blieb ein Ordner ohne Manifest | behoben |
| 6 | mittel | Entfernen fragte bei der Bestätigung nicht noch einmal, ob inzwischen ein Spiel läuft oder ein Umzug begann | behoben |
| 7 | niedrig | Das Aufräumen unfertiger Kopien erkannte die Kopie eines laufenden Umzugs am Erstellungsdatum; eine fertige Kopie trägt aber das Datum ihres Originals | behoben |
| 8 | niedrig | „Vollständig entfernen“ sichert Stände neben dem Programm nur bei Steam-Spielen mit bekannter Regel, `users/Public` und `ProgramData` gar nicht | offen, Richtungsfrage 3 |
| 9 | niedrig | Beenden zwischen dem Umbenennen der Kopie und dem Eintrag im Store lässt einen Ordner ohne Besitzer am Ziel | offen, Richtungsfrage 4 |
| 10 | niedrig | Epic: Jeder Abgleich mit Code 0 gilt als hochgeladen, auch wenn legendary das Spiel übersprungen hat | behoben 25.12., nach legendarys Protokoll (`Legendary.saveUpload`) |
| 11 | niedrig | Entfernen eines Steam-Spiels fragt nach dem Stopp nicht nach, ob Steam wirklich beendet ist (der Umzug tut es) | behoben am 25.12. (`Engine.removeGame`) |
| 12 | niedrig | `scripts/install.sh` löscht die alte App, bevor die neue liegt | behoben am 25.12. (Kopie daneben, dann Tausch) |
| 13 | niedrig | Abgebrochene Ersteinrichtung: Der zweite Versuch legt die Windows-Umgebung nicht neu an, sobald `drive_c` da ist | nicht belegt, Live-Lauf 3 |

### 1. Entfernen nimmt auch mit, was der Spieler im Spielordner hat (hoch, offen)

**Was geschieht.** Bei allen drei Stores geht der ganze Ordner des Spiels: Steam `steamapps/common/<Ordner>`
(`Engine.removeGameFiles`, `Engine.swift:3704`, auch für Steam für Mac über `MacSteam.uninstall`, `MacSteam.swift:630`), Epic der
Ordner in „Epic Games“ (`EpicStore.uninstall`, `EpicStore.swift:806`: „with whatever is in it“), GOG der Ordner in „GOG Games“
(`GOGStore.removeFolder`, `GOGStore.swift:656`). Spiele, die neben ihrem Programm speichern (viele ältere Titel, gerade aus GOGs
Katalog), verlieren damit ihre Spielstände, ebenso Mods und eigene Einstellungsdateien. Eine Sicherung gibt es nicht.

**Was die Frage sagt.** `Game.uninstallMessage` (`DriveViews.swift:99`): „This removes the game from your Mac and frees … It stays in
your Steam library, so you can download it again any time. Saves in the Steam Cloud are kept.“ Das stimmt, sagt aber nichts über
Stände, die nicht in der Cloud liegen. Wer den Satz liest, rechnet nicht damit, dass ein Stand verloren geht.

**Vergleich.** Ein Epic-Spiel außerhalb der eigenen Spielordner lässt Nightforge von legendary entfernen, „its own files only“
(Kommentar in `EpicStore.uninstall`). In den eigenen Spielordnern nimmt es bewusst alles, damit die von Nightforge daneben
gelegten Dateien (`dxmt.conf`) und abgebrochene Downloads nicht liegen bleiben.

**Warum nicht gleich behoben.** Nightforge weiß nur bei Steam-Spielen mit einer Steam-Cloud-Regel für den Spielordner, welche
Dateien Stände sind (`CompleteRemoval.gameFolderSaves`); genau diese Stände liegen ohnehin in der Cloud. In `profiles.json`
hat eines der 748 Profile Regeln für Stände, keines für den Spielordner. Für den Rest gibt es keine Regel, also wäre jede
Lösung eine neue Funktion oder ein neuer Satz in der Frage: Richtungsfrage 1.

### 2. GOG: Konflikt zwischen Mac und Cloud (hoch, Meldung behoben, Überschreiben offen)

**Beleg, gogdl 1.4.0 `saves.py`.** gogdl teilt Dateien danach ein, ob sie seit dem letzten Abgleich (`--ts`) geändert wurden.
Geändert nur hier: hochladen, und in der Cloud löschen, was es hier nicht gibt. Geändert nur in der Cloud: holen, und hier
löschen, was es dort nicht gibt. Auf beiden Seiten geändert: `"Files in conflict force downloading or uploading of files"`,
es bewegt nichts. In jedem dieser Fälle schreibt es am Ende die aktuelle Zeit auf die Ausgabe und endet mit Code 0.

**Was Nightforge daraus machte.** `GOGStore.syncSaves` (`GOGStore.swift:894`) nahm die Zeit als neuen Stand des Abgleichs und meldete
„synced“. Folge 1: „Willkommen zurück“ sagte „Dein Spielstand ist bei GOG. Du kannst den Mac zuklappen.“, obwohl nichts hochging.
Folge 2: Mit der neuen Zeit sieht der nächste Abgleich den Konflikt nicht mehr. Nach der nächsten Runde gelten nur die Stände
dieses Macs als geändert, gogdl lädt sie hoch und löscht in der Cloud, was hier fehlt. Was auf dem anderen Rechner gespielt
wurde, ist dann in der Cloud überschrieben, und der andere Rechner holt sich beim nächsten Start diesen Stand.

**Wann es dazu kommt.** Auf beiden Seiten geändert heißt: auf diesem Mac liegt ein Stand, der nie hochging (ohne Netz gespielt,
abgemeldet, Abgleich fehlgeschlagen), und danach wurde woanders gespielt. Oder: erster Abgleich auf diesem Mac (Zeit 0), und im
Speicherordner liegen schon Dateien, während die Cloud Stände von einem anderen Rechner hat.

**Behoben.** `GOGSaves.synced` (`GOGLibrary.swift:375`, reine Regel) liest gogdls Protokoll: Ein Konflikt ist kein fertiger Abgleich.
„Willkommen zurück“ sagt dann, dass der Stand auf diesem Mac sicher ist und nach der nächsten Runde hochgeht, und `wine.log`
bekommt eine Zeile. Test in `tests/GOGTest`.

**Offen.** Die Zeit schreibt Nightforge auch nach einem Konflikt weiter fort, wie bisher. Hielte Nightforge sie fest, bliebe der Konflikt stehen und nichts würde überschrieben; ohne eine Wahl für den Spieler käme er
dann aber nie wieder heraus, auch nicht bei einem Scheinkonflikt (Uhr des Macs geht nach, ein Start ohne Netz). Das ist eine
Entscheidung: Richtungsfrage 2.

**Die Hälfte auf dem Mac** (gogdl holt, überschreibt hier und löscht, was es in der Cloud nicht gibt) deckt seit dem Nachtrag
unten die Sicherung vor dem Holen ab. Was gogdl in der Cloud überschreibt, deckt sie nicht ab.

### 3. Epic: Das jüngere Datum gewinnt, ohne Sicherung (mittel, Sicherung gebaut)

**Beleg, legendary 0.21.1.** `check_savegame_state` vergleicht die jüngste Änderungszeit im Speicherordner mit der Zeit im Namen
des Cloud-Stands, 60 s Toleranz. Einen Konflikt kennt es nicht. Ist die Cloud jünger, ruft `sync_saves`
`download_saves(..., clean_dir=True)`: Erst werden die Stände im Ordner gelöscht (nach den Ein- und Ausschlusslisten des Spiels),
dann wird geholt. Eine Sicherung legt es nicht an; bricht das Holen danach ab, ist der Ordner schon geleert.

**Was das heißt.** Vor jedem Start ruft Nightforge `sync-saves --skip-upload` (`EpicStore.swift:1132`). Liegt hier ein Stand, der nie
hochging, und wurde danach auf einem anderen Rechner gespielt, ist der Stand hier weg und durch den anderen ersetzt. Das ist
„das Neuere gewinnt“, wie es im ROADMAP steht, nur ohne Netz darunter. Der Windows↔Mac-Wechsel sichert in demselben Fall
erst nach `Backups/` (`SaveTransfer.takeNewer`). Seit dem Nachtrag unten sichert Nightforge auch hier vorher; wer gewinnen
soll, bleibt Richtungsfrage 2.

### Nachtrag (24.12., nach dem Gegenlesen): Sicherung vor dem Holen aus der Cloud

Auftrag des Coordinators zu Befund 3 und zur Hälfte von Befund 2, die auf dem Mac spielt. Gebaut in `CloudSaveBackup.swift`,
eingehängt in `EpicStore.syncSaves` und `GOGStore.syncSaves`, nur beim Abgleich vor dem Start (`--skip-upload`). Kein neuer
Text, keine Frage, kein Schalter; Zeilen nur in `wine.log`.

- **Was.** Bevor legendary oder gogdl holen darf, kopiert Nightforge die Dateien im Speicherordner des Spiels nach
  `Backups/<Spiel>-<Store>-cloud-saves-<JJJJ-MM-TT-HHMMSS>/<Speicherordner>/…`, neben die Sicherungen des Windows↔Mac-Wechsels
  (`<Spiel>-saves-…`). Bei GOG alle Speicherorte des Spiels in einer Sicherung.
- **Wann.** Nur, wenn Dateien da sind und sich seit der letzten solchen Sicherung dieses Spiels etwas geändert hat (Name, Größe,
  Änderungszeit). Im Alltag also eine Sicherung je gespielter Runde, beim nächsten Start.
- **Wie viele.** Die letzten drei je Spiel und Store (seit 30.12. mehr, siehe „Dritte Gegenprüfung“). Weggeräumt wird nur, was genau so heißt: Spielname, Store, `-cloud-saves-`
  und eine Zeit in genau dieser Form, und nur echte Ordner. Die Sicherungen des Wechsels, die anderer Spiele und eigene Ordner
  des Spielers bleiben. Ein Spielname enthält im Ordnernamen nie einen Bindestrich, deshalb kann kein anderes Spiel in dieses
  Muster fallen.
- **Wann nicht.** Speicherordner über 1 GB oder über 10 000 Dateien, weniger als die Sicherung plus 100 MB frei (bis 31.12. 1 GB), der Ordner ist
  das Home-Verzeichnis oder liegt darüber, oder die Kopie schlägt fehl: keine Sicherung, eine Zeile in `wine.log`, der Abgleich
  läuft wie bisher. Eine halbe Sicherung bleibt nicht liegen (versteckter Name bis zum Schluss).
- **Verweise.** Im Speicherordner werden sie weder verfolgt noch mitgenommen. Der Speicherordner selbst darf über einen Verweis
  erreicht werden, denn dort arbeitet auch der Abgleich.
- **Tempo.** Abseits des Hauptthreads; auf der Platte des Macs ist die Kopie ein Klon. In einem Wegwerf-Ordner gemessen:
  `copyItem` für 512 MB dauert 0,4 ms, belegt keinen Platz und behält die Änderungszeit. Im echten Start nicht gemessen
  (Live-Lauf 4); liegt der Speicherordner auf einem Laufwerk, wird wirklich kopiert, höchstens 1 GB.
- **Epic, woher der Ordner kommt.** Aus legendarys eigener Liste: `installed.json`, Feld `save_path`. legendary trägt ihn dort
  beim ersten Abgleich ein, mit allen Variablen aufgelöst (`cli.py`, `sync_saves`; gelesen in `models/game.py` als
  `json.get('save_path')`). Keine Anfrage an Epic. Selbst ausrechnen wollte ich ihn nicht: Dafür braucht legendary die
  Kontokennung (`{epicid}`) und die Ordner aus der Registry des Prefix.

**Was die Sicherung nicht abdeckt**

1. **Epic, allererster Abgleich eines Spiels auf diesem Mac.** Solange legendary den Ordner noch nicht eingetragen hat, weiß
   Nightforge ihn nicht und sichert nicht. Gefährdet ist das nur, wenn hier schon gespielt wurde, bevor je ein Abgleich
   gelang (ohne Netz installiert und gespielt), und die Cloud einen jüngeren Stand hat. *Behoben am 25.12.:* Nightforge fragt
   legendary vorher nur nach dem Ordner (`EpicStore.saveFolderBeforeFetch`). Das galt auch für jedes neu installierte Spiel, denn
   mit dem Entfernen vergisst legendary den Ordner, während die Stände im Prefix bleiben.
2. **Spiele, deren Speicherordner der Spielordner ist** (oder sonst über 1 GB): keine Sicherung, Zeile im Protokoll. legendary
   kennt für solche Spiele Ein- und Ausschlusslisten; Nightforge wertet sie nicht aus.
3. **Die Cloud.** Was gogdl nach einem Konflikt dort überschreibt (Befund 2), ist damit nicht gesichert.
4. **Der Rückweg.** Zurückholen muss man von Hand: Der Ordner liegt in `~/Library/Application Support/Nightforge/Backups`.
   Ob Nightforge das anbieten soll, steht bei Richtungsfrage 2.

Beim vollständigen Entfernen wandern diese Sicherungen mit nach „Dokumente › Nightforge Saves“ (der Name enthält `saves`,
`CompleteRemoval.saveSources`). Reihe: `tests/CloudSaveBackupTest`.

### 4. Umzug: Abbruch beim Löschen des Originals (mittel, behoben)

**Vorher.** Nach geprüfter Kopie und Eintrag im Store löscht `GameMover.move` das Original. Das dauert bei einem großen Spiel
auf einer langsamen Platte. Wurde Nightforge in dieser Zeit beendet (⌘Q, Ein/Aus-Menü, Absturz, Strom weg; Beenden wartet nur beim
vollständigen Entfernen, `App.swift:132`), blieb unter `common/<Spiel>` ein halb gelöschter Ordner ohne Manifest. Kein Verlust, die
Kopie am Ziel ist ganz. Aber: Gigabytes, die nichts zeigt und nichts wegräumt, und ein späterer Umzug zurück scheitert mit
„There's already a folder … where it would go.“

**Jetzt.** Das Original bekommt in einem Schritt den versteckten Namen einer unfertigen Kopie (`.nightforge-moving-<Ordner>`) und
wird dann gelöscht (`GameMover.remove(original:)`, `GameMove.swift:300`). Bricht das ab, räumt der nächste Start den Rest weg
(`clearLeftovers`, wie bei unfertigen Kopien). Nur dort, wo dieses Aufräumen hinsieht: in den eigenen Ordnern auf dem Mac und
auf dem Laufwerk. Ein Original in einer vom Spieler selbst angelegten Steam-Bibliothek geht wie bisher.
Tests in `tests/ExternalDriveTest` (auch: verlinkter Spielordner, alter Rest unter demselben Namen).

### 5. Umzug: Quelle verschwindet während der Prüfung (mittel, behoben)

**Vorher.** `FolderCopy.difference` übergeht, was es an der Quelle nicht mehr findet („gone meanwhile“). Wurde das Laufwerk mit dem
Original während der Prüfung abgezogen, endete die Prüfung ohne Unterschied, die Kopie bekam ihren Namen und der Store den
neuen Ort. Bei Steam kopierte der Abschluss nur Manifeste, die es an der Quelle noch gab: Am Ziel lag dann ein Spielordner,
den kein Steam kennt, und die Meldung lautete „… is back on your Mac“. Das Original auf dem Laufwerk blieb ganz.

**Jetzt.** Vor dem Abschluss wird jede Quelle noch einmal gesucht (`GameMover.stillThere`, `GameMove.swift:290`), und der Abschluss für
Steam bricht ab, wenn das Manifest der Quelle fehlt. Der Umzug endet dann mit „… couldn't be moved … It's still where it was“,
die Kopie wird weggenommen. Tests in `tests/ExternalDriveTest`.

### 6. Entfernen ohne zweiten Blick (mittel, behoben)

`canUninstall` wurde nur gefragt, wenn die Frage aufging. Blieb sie offen und startete inzwischen ein Spiel über seine App in
„Programme“ oder das Dock-Menü, oder begann ein Umzug, lief das Entfernen trotzdem: Es stoppt Steam und damit das laufende Spiel.
Dasselbe bei „N deinstallieren & laden“ im Platz-Blatt. Jetzt fragt `LibraryModel.uninstall` (`LibraryModel.swift:8544`) noch einmal und
sagt, warum nichts geschieht („… kann gerade nicht deinstalliert werden …“, an die Umzugsmeldung angelehnt). Test in
`tests/ModelFlowsTest`.

### 7. Aufräumen und das Datum der Kopie (niedrig, behoben)

`clearLeftovers(before:)` sollte „nie die Kopie eines laufenden Umzugs“ nehmen und erkannte sie am Erstellungsdatum. Eine fertig
kopierte Kopie trägt aber die Daten des Originals, und macOS setzt mit einer älteren Änderungszeit auch die Erstellungszeit
zurück (in einem Wegwerf-Ordner nachgemessen: die Kopie eines 30 Tage alten Ordners ist „30 Tage alt“). Während der Prüfung
schützte das Datum also nicht mehr. Dass nichts passierte, lag an `move == nil` im Aufrufer. Jetzt führt `GameMover.underWay`
(`GameMove.swift:204`) die Kopien des laufenden Umzugs, und das Aufräumen übergeht sie. Test in `tests/ExternalDriveTest`.

### 8. „Vollständig entfernen“: was die Sicherung nicht erfasst (niedrig, offen)

Die Frage sagt: „Saves that are only on this Mac (…) are copied to Documents › Nightforge Saves first.“ Gesichert werden die
Ordner jedes Windows-Benutzers (Documents, Saved Games, AppData), `Backups/*saves*`, Steams `userdata` und bei Steam-Spielen die
Stände im Spielordner, für die eine Regel bekannt ist (`CompleteRemoval.saveSources`, `CompleteRemoval.swift:97`). Nicht gesichert:
Stände im Spielordner von Epic- und GOG-Spielen und von Steam-Spielen ohne Regel, dazu `users/Public` und `ProgramData`. Für die
Spiele im Spielordner gilt dasselbe wie bei Befund 1: Es fehlt die Regel. Richtungsfrage 3.

### 9. Beenden zwischen Umbenennen und Store-Eintrag (niedrig, offen)

Zwischen `moveItem(staging → Ziel)` und dem Ende von `commit()` liegt bei Steam ein Wimpernschlag, bei Epic etwa eine Sekunde je
Eintrag (`legendary move --skip-move`). Endet Nightforge genau dort, liegt am Ziel eine ganze Kopie unter dem Namen des Spiels,
von der kein Store weiß; das Original ist unberührt. Folge wie bei Befund 4, nur am Ziel. Eine Kopie unter dem echten Namen
räumt Nightforge nicht von selbst weg, und das soll es auch nicht. Abhilfe wäre, das Beenden in der Phase „finishing“ warten zu
lassen: Richtungsfrage 4.

### 10. bis 13.

- **10, Epic-Meldung.** `EpicStore.syncSaves` gibt `status == 0` zurück. legendary endet auch mit 0, wenn es das Spiel
  überspringt („Path contains unprocessed variables“, „Save game downloading is disabled“). Dann steht „Dein Spielstand ist bei
  Epic Games.“ da, ohne dass etwas hochging. **Behoben am 25.12.** (`Legendary.saveUpload`): Es zählen nur noch legendarys eigene Zeilen. Die
  Wortlaute kommen aus dem Programmarchiv von 0.21.1 (`cli.sync_saves`, `core.upload_save`), ein echter Lauf steht aus.
- **11, Steam beim Entfernen.** `Engine.uninstall` (`Engine.swift:3690`) und `MacSteam.uninstall` stoppen Steam und löschen dann. Der
  Umzug und „Laufwerk vergessen“ fragen dazwischen `Engine.steamStillThere`. Ein Steam, das nicht endete, sähe seine Dateien
  verschwinden; verloren geht nichts, was nicht ohnehin gehen sollte.
- **12, Installationsskript.** `scripts/install.sh:233` löscht `Nightforge.app` und kopiert dann mit `ditto`. Schlägt die Kopie fehl
  (Platte voll), ist die App weg, bis das Skript noch einmal läuft; Spiele und Einstellungen sind nicht betroffen. Der Updater
  in der App tauscht in einem Schritt (`replaceItemAt`). Das Skript wird von `main` geladen, deshalb nicht kurz vor dem Release.
- **13, abgebrochene Ersteinrichtung.** `Setup.swift:350`: `wineboot --init` läuft nur, wenn `drive_c` fehlt. Nach einem Abbruch
  mitten darin ist `drive_c` da und halb gefüllt. Vermutung: Wine holt das beim nächsten Programmstart selbst nach, weil
  `.update-timestamp` fehlt. Nicht belegt, deshalb Live-Lauf 3.

## Jede Stelle, die löscht, verschiebt, ersetzt oder kopiert

Woher der Pfad kommt, was ihn begrenzt und was ein Abbruch hinterlässt. Stellen, die nur Nightforges eigene Bausteine und
Zwischenstände betreffen, sind zu Gruppen gefasst.

| Bereich | Stelle | Pfad kommt aus | Begrenzung | Abbruch in der Mitte |
|---|---|---|---|---|
| Steam-Spiel entfernen | `Engine.removeGameFiles` | `installdir` des Manifests, Bibliothek aus dem Ort des Spiels | Name nicht leer, kein `/`, nicht `.`/`..`; Manifest geht zuletzt und nur, wenn der Ordner weg ist | Spiel gilt weiter als installiert, lässt sich noch einmal entfernen |
| Epic-Spiel entfernen | `EpicStore.uninstall` | `install_path` aus legendarys Liste | eigener Ordner nur, wenn genau eine Ebene unter „Epic Games“ (Mac oder Laufwerk); sonst entfernt legendary nur seine Dateien | Ordner zuerst, legendary vergisst erst danach |
| GOG-Spiel entfernen | `GOGStore.removeFolder`, `removeGOGDLFiles` | Nightforges eigener Eintrag | Ordner nur genau eine Ebene unter einem GOG-Spielordner; Kennungen sind Zahlen (`GOGRelease.isProductID`) | Eintrag bleibt, bis der Ordner weg ist |
| Battle.net | `BattleNetStore.uninstall` | – | entfernt nichts, verweist auf Battle.net | – |
| Rest der Windows-Version | `confirmLeftoverRemoval` | `windowsLeftoverDir` | wie Steam | wie Steam |
| Umzug | `GameMover.move` | Ort des Spiels, Ziel aus `DriveLibrary` | Kopie unter verstecktem Namen, Prüfung, Umbenennen, Store, dann Original; Ziel mit Inhalt wird nie angefasst | siehe Befunde 4, 5, 9; sonst bleibt das Original, die Kopie räumt der nächste Start weg |
| Umzug Steam, Abschluss | `moveSteamGame` | Manifeste beider Bibliotheken | Steam noch einmal gefragt; Listen vorher gemerkt und zurückgeschrieben | zwei Manifeste möglich (Spiel doppelt), kein Verlust |
| Unfertige Kopien | `clearLeftovers` | feste Orte aus `places(on:)` | nur Namen mit `.nightforge-moving-`, nur Ordner, keine Verweise, nicht die laufende Kopie | – |
| Laufwerk vergessen | `ForgetDrive`, `SteamLibraries.forget` | Listen der Stores | ändert nur Listen, nie Dateien auf einem Laufwerk; nur für ein Laufwerk, das nicht steckt | Listen werden einzeln und ganz geschrieben |
| Laufwerk übernehmen | `DriveTakeover`, `adopt` | Funde auf dem Laufwerk | schreibt nur Listen; ein Spiel, das schon auf dem Mac liegt, gewinnt | – |
| Store trennen | `EpicStore.disconnect`, `GOGStore.disconnect` | feste Dateien | nur Anmeldedateien; Spiele bleiben | – |
| Vollständig entfernen | `CompleteRemoval.run` | `Places`, fest | Stände zuerst nach „Dokumente“, bei Fehler wird nichts gelöscht; nichts außerhalb der eigenen Ordner; Einstellungen zuletzt; App in den Papierkorb | Rest bleibt, die App bleibt und kann es noch einmal tun |
| Sicherung dabei | `CompleteRemoval.copySaves` | Ordner der Windows-Benutzer | neuer Ordner mit Zeitstempel, nie über einen vorhandenen; halbe Kopie wird weggenommen | nichts gelöscht |
| Windows↔Mac-Stände | `SaveTransfer.carryOver`, `takeNewer` | Regeln aus Steam Cloud und Profilen | kein `..`, nie ein ganzer Stammordner, nur im Prefix; Sicherung vor dem Ersetzen | alle oder keiner |
| Steam für Mac zurücknehmen | `MacSteam.removeFreshInstall` | gemerkter Pfad | nur das von Nightforge selbst auf einem Mac ohne Steam installierte, niemand angemeldet, kein Spiel darin | – |
| Benutzerordner im Prefix | `Engine.detachUserFolders` | `drive_c/users/*/Documents` … | entfernt nur Verweise, nie den Ordner des Macs dahinter | – |
| DXVK neben dem Spiel | `Engine.placeDXVK` | Programme im Spielordner | fasst nur an, was fehlt oder bytegleich mit DXVK ist; eine DLL des Spiels bleibt | – |
| Einstellungen des Spiels | `GameResolution`, `Engine.writeConfig` | bekannte Dateien | nur Dateien mit Nightforges Kennzeile oder nur die Auflösungswerte; nicht, während das Spiel läuft | Datei wird ganz geschrieben |
| Steams Startoptionen | `SteamProgram` | `localconfig.vdf` | Sicherung daneben vor der ersten Änderung, ganz geschrieben | – |
| Shader-Zwischenspeicher | `ShaderCaches` | Nutzer-Cache der App | eigener Verweis `d3dm`, fremde Verweise bleiben | Cache, lässt sich neu aufbauen |
| Verknüpfungen | `GameShortcut.create` | `~/Applications/Nightforge Games` | eigener Ordner, nie `~/Applications` selbst | – |
| Umzug vom alten Namen | `LegacyMigration.moveContents` | `Application Support/Nachtschicht` | verschiebt, löscht nie; was es im neuen Ordner schon gibt, bleibt im alten liegen | nächster Start versucht es wieder |
| Updater | `Updater.install` | eigene App | Signatur vor dem Entpacken, Tausch in einem Schritt | alte App bleibt |
| Installationsskript | `scripts/install.sh` | `/Applications` oder `~/Applications` | `${target:?}`; alte App wird vor der Kopie gelöscht | Befund 12 |
| Bausteine, Engine, D3DMetal | `Components`, `EngineRollback`, `D3DMetalSupply`, `Legendary`, `GameBundle`, `Detached` | eigener Ordner unter „Application Support“ | Kopie daneben, dann Tausch; das importierte D3DMetal ist eine Kopie, das Toolkit des Spielers bleibt | fehlt beim nächsten Start und wird neu geholt |
| Protokolle, Merker, Zwischendateien | `GameLog`, `PlayPermit`, `PageCatch`, `WayCheck`, `SteamPackages`, `Artwork`, eingebettete Skripte (`rm -f` auf PID- und Merkdateien) | feste Namen im eigenen Ordner oder im Temp-Ordner | – | – |

## Die fünf Punkte des Auftrags, kurz

1. **Stellen:** Tabelle oben. Ein leerer oder zu hoher Pfad ist an jeder Stelle, die etwas des Spielers löschen könnte,
   abgefangen. Verweise werden nirgends verfolgt: `removeItem` nimmt den Verweis, `FolderCopy` kopiert ihn als Verweis.
2. **Umzug:** Abbruch beim Kopieren und Prüfen lässt das Original ganz, die Kopie räumt der nächste Start weg. Zu wenig Platz
   wird vorher gefragt und beim Kopieren in Worten gemeldet. Ein Ordner gleichen Namens mit Inhalt stoppt den Umzug, beide
   bleiben. Groß- und Kleinschreibung entscheidet das Ziellaufwerk selbst (`fileExists`), überschrieben wird nie. Ein Spiel, das
   lädt oder läuft, kann nicht umziehen, und während des Umzugs startet nichts aus demselben Steam. Lücken: Befunde 4, 5, 9.
3. **Entfernen:** Frage und Wirkung stimmen bei Spiel, Laufwerk und Store überein, bis auf die Stände im Spielordner (Befund 1)
   und die Sicherung beim vollständigen Entfernen (Befund 8). Spiele in CrossOver-Flaschen lassen sich weder entfernen noch
   verschieben, das vollständige Entfernen zählt und berührt sie nicht. Steam für Mac und seine Spiele bleiben beim
   vollständigen Entfernen, wie die Frage es sagt.
4. **Spielstände:** Befunde 2 und 3. Steam gleicht selbst ab und fragt bei einem Konflikt in seinem eigenen Fenster.
5. **Einrichtung:** Die Einrichtung löscht nichts außer ihrem Installer und Steams Browser-Zwischenspeicher vor der ersten
   Anmeldung. Ein vorhandenes Prefix wird weiterverwendet. Der Umzug vom alten Namen verschiebt nur. Offen: Befund 13.

## Nachtrag vom 30.12.: der Cloud-Abgleich, nachgestellt (`claude/spielstand-cloud-05`)

gogdl 1.4.0 und legendary 0.21.1 liefen unverändert aus ihrem Quelltext, mit den Argumenten von 0.4.0, gegen einen eigenen Server auf 127.0.0.1, ohne Verbindung nach draußen. „Verlust“ heißt: Ein Stand ist in der Cloud nicht mehr da oder nicht mehr der,
den der nächste Rechner bekommt.

| Fall | GOG, wie 0.4.0 | Epic, wie 0.4.0 |
|---|---|---|
| Neu installiert, erster Start ohne Netz, dann gespielt | **Verlust** nach der zweiten Runde: gogdl löscht in der Cloud, was hier fehlt. Steht vom früheren Spielen noch eine Abgleichszeit da, schon nach der ersten | **Verlust**: Zehn Minuten gelten als neuer als vierzig Stunden |
| Mac leer, Cloud voll, mit Netz | in Ordnung | in Ordnung; liegen die Stände im Spielordner, **Verlust** auch mit Netz, weil die frisch geladenen Spieldateien jünger sind |
| Beide geändert | Erst ein Konflikt, nach der nächsten Runde **Verlust** des anderen Stands | **Verlust** einer Seite, das jüngere Datum gewinnt |
| Cloud neuer | geholt, aber eine Datei, die es nur hier gibt, wird gelöscht | geholt |
| Mac neuer | hochgeladen, aber eine Datei, die es nur dort gibt, wird gelöscht | hochgeladen, eine Runde unter einer Minute nicht |
| Uhr des Macs geht vor oder nach | **Verlust**: Der Stand vom PC wird nicht gesehen und überschrieben, oder die eigene Runde geht nie hoch | **Verlust** der eigenen Runde |
| Abbruch oder Fehler beim Übertragen | Gilt als erledigt; beim nächsten Mal wird gelöscht, was nicht ankam | halbe Stände auf dem Mac, die danach hochgehen; ein leerer Ordner |
| Letzter Abgleich fehlt oder stammt von woanders | wie der erste Fall | kennt keinen |

Bei Epic bleiben ältere Stände in der Cloud liegen, sie kommen nur nicht mehr von selbst. Bei GOG sind sie weg.

Die Regel danach steht in `docs/TODO.md` und in `CloudSaveSync.swift`. Sie weicht vom ersten Vorschlag („nur hochladen, wenn vorher geholt“) in einem Punkt ab: Ob etwas geholt wurde, sagt nicht genug, denn der PC kann während der Runde
hochladen, und nach einem Abbruch weiß niemand, was ankam. Verglichen wird deshalb vor jedem Hochladen der gemerkte Inhalt.

### Gegenprüfung (30.12.): was die erste Fassung noch offen ließ

Ein zweiter Prüfer suchte Abläufe bis zum Schaden. Die Fälle sind feste Prüfungen in `tests/CloudSyncTest/found.swift`, rot mit der ersten Fassung (`1dec2f7e`) und jetzt grün, mit den nachgebauten und mit den echten Programmen.

| Fall | Was geschah | Jetzt |
|---|---|---|
| GOG: Windows-Version gespielt, dann die Mac-Version | Der Merker hing am Spiel: 41 Stunden in der Cloud ersetzt durch 10 Minuten, ohne Kopie | Ein Merker je Ordner, auch bei Epic und nach einem neuen Wine-Prefix |
| GOG: einmal fälschlich „nichts da“ (404) | gogdl lud schon beim Nachsehen alles hoch | Nachsehen mit leerem Ordner; der Ordner zum Hochladen enthält die ganze Cloud |
| Epic: ein Teil eines Stands kommt nicht an | „gesichert“, obwohl niemand ihn holen kann | gesichert erst, wenn er vollständig zurückkam |
| Start abgebrochen und neu, das Holen dauert an | Der geholte Stand kam unter das laufende Spiel und wurde überschrieben | Nach dem Start kommt nichts mehr in den Ordner |
| Umzug, Sommerzeit, Stände aus 0.4.0, Ende mitten im Holen, früher gesendeter Inhalt | Konflikt für immer, nichts ging mehr hoch | erkannt, der Abgleich geht weiter |
| Spielordner von Hand gelöscht, neu geladen | ein mitgelieferter Stand ersetzte den der Cloud | der aus der Cloud kommt, solange niemand gespielt hat |
| Nightforge beim Ende nicht da | ging nie hoch, Starts meldeten „gesichert“ | geht beim nächsten Öffnen oder Start hoch |
| Ordner anders großgeschrieben, zu viele Dateien, zwei Speicherordner | dauernd „fehlgeschlagen“, Stille, ein halber Stand | geht hoch; eigener Satz; alle Ordner oder keiner |

**0.4.0** verliert im ersten Fall den Stand der Cloud, wenn im Ordner der Mac-Version schon ein älterer liegt (ein Zeitpunkt je Spiel, nicht je Version); ist der Ordner leer, holt es richtig. Im dritten Fall meldet 0.4.0 den halben Stand als
gesichert; auf einem anderen Rechner kommt er dann nicht oder nur zum Teil an. Beides mit den echten Programmen und den Argumenten von 0.4.0 nachgestellt.

Gelaufen am 30.12.: `scripts/run-tests.sh` (207 Reihen grün), `tests/CloudSyncTest/probe.sh` mit gogdl 1.4.0 und legendary 0.21.1, dazu die Abläufe des Prüfers noch einmal ganz, an die neuen Aufrufe angepasst.

### Zweite Gegenprüfung (30.12.): was `106f50cc` noch offen ließ

Der Prüfer fuhr alle alten Fälle und 13.000 zufällige Abläufe ohne Verlust auf dem Mac. Diese Fälle blieben; jeder ist jetzt eine feste Prüfung, rot mit `106f50cc`.

| Fall | Was geschah | Jetzt |
|---|---|---|
| GOG: die Mac-Fassung hat keine Cloud, dann die Windows-Fassung | „keine Cloud“ galt für das Spiel: Der erste Start fragte nicht nach dem Stand | gemerkt je Fassung |
| Ein Update des Spiels ersetzt eine Datei im Speicherordner | Sie galt als gespielt und ging über den Stand der Cloud, ohne Kopie | Kopie vor dem Update; was beim Update geschrieben wurde, weicht dem Stand der Cloud |
| 0.4.0 hatte eine Runde nicht hochgeladen | Konflikt ohne Ende, auch wenn niemand sonst spielte | geht hoch, wenn eine Kopie aus 0.4.0 den Stand der Cloud enthält; der liegt dann auch in `Backups/` |
| Das Spiel legt seinen Speicherordner neu an, und Nightforge ist beim Ende nicht da | Konflikt ohne Ende | War die Runde offen, gilt es als Werk des Spiels; der Merker bleibt. Ersetzt der neue Stand bei GOG einen in der Cloud, liegt der vorher in `Backups/`: Es kann auch der Spieler gewesen sein, der von vorn beginnt |
| GOG: Stände fehlen in der Cloud, andere liegen noch dort | „gesichert“, obwohl sie nur noch auf dem Mac lagen | gehen wieder hoch |
| GOG: „nichts da“ an zwei Tagen, beide Male falsch | Der Stand vom PC wurde ersetzt | zweimal nachsehen, bevor es gilt |
| GOG: eine Datei kommt an, eine andere lässt sich nicht bestätigen | Beide Vermerke gingen verloren, danach ein Konflikt | nur der bestätigte geht |
| Epic: ein Stand, der nicht später ist als der letzte in der Cloud | Er bekam einen Namen bis zu einer Stunde in der Zukunft; eine Runde danach am PC mit legendary allein galt als älter | höchstens gut zwei Minuten über dem letzten |
| Epic: ein Stand kommt zwischen Liste und Holen an | Konflikt mit dem Stand, der gerade geholt wurde | von vorn, mit neuer Liste |
| Epic: eine leere Datei vom ersten Start ohne Netz | Konflikt, der Stand kam nicht | steht dem Holen nicht im Weg |

### Dritte Gegenprüfung (30.12.): die Kopie vor einem Update

Die Regel selbst hielt 10.000 zufälligen Abläufen stand. Offen war, was um ein Update des Spiels herum geschieht, wenn es eine Datei in den Speicherordner legt. Jeder Fall ist eine feste Prüfung, rot mit `d4898ef7`.

| Fall | Was geschah | Jetzt |
|---|---|---|
| Update, bevor Nightforge den Speicherordner vermerkt hat (von 0.4.0 gekommen, bisher nur ohne Netz gespielt; Epic: legendary hat noch keinen `save_path`) | keine Kopie, die letzte Runde war weg | GOG wird vorher gefragt, wo die Stände liegen, bei Epic sagen es die Daten des Spiels. Ist das nicht zu erfahren, startet das Spiel ohne Update |
| Mehrere Updates oder Runden ohne Netz nacheinander | Nach zwei bis drei Kopien war die einzige einer ersetzten Runde verdrängt | bis zu 20 Kopien je Spiel, zusammen höchstens 1 GB, die letzten drei immer. Was schon als Kopie da ist, wird nicht noch einmal kopiert, sondern gilt als die neueste |
| Update, während die Runde davor hochgeht | Die mitgelieferte Datei ging über den Stand der Cloud, gemeldet als „gesichert“ | Update und Abgleich eines Spiels warten aufeinander; hochgeladen wird nur, wofür entschieden wurde. Begann das Update **vor** dem Abgleich der Runde, blieb der Fehler; behoben erst am 31.12. (nächste Tabelle) |
| Zwei Kopien in derselben Sekunde; zwei Speicherordner mit demselben Namen im Spielordner | die zweite Kopie fehlte | nächste freie Sekunde; beide Ordner werden kopiert |
| Weniger als 1 GB frei | Jedes „Aktualisieren & spielen“ brach ab, das Spiel startete nicht | Vor einem Update genügen die Kopie und 100 MB. Reicht auch das nicht, startet das Spiel ohne Update und sagt, warum. Das Holen danach verlangte weiter 1 GB; behoben am 31.12. |

### Vierte Gegenprüfung (31.12.): Update und Runde zur selben Zeit

Jeder Fall ist eine feste Prüfung in `tests/CloudSyncTest`, die meisten in `roundsBesideUpdates` (die für die andere Fassung im selben Ordner kam erst mit der fünften Gegenprüfung dazu). Rot mit `5912a2ad`; die Grenze für den freien Platz und der eigene Satz nach 30 s sind mit der alten Regel in den neuen Quellen gegengeprüft.

| Fall | Was geschah | Jetzt |
|---|---|---|
| Das Update beginnt nach dem Spiel, aber vor dem Abgleich der Runde | Die mitgelieferte Datei ging als neuer Stand hoch, gemeldet als „gesichert“; die Runde lag nur in `Backups/` | Eine offene Runde geht zuerst hoch, das Update wartet darauf höchstens 30 s. Klappt es nicht: Kopie, dann Update. Eine mitgelieferte Datei gilt auch nach einer Runde nicht als gespielt. Ersetzt das Update einen Stand, der nie hochging, heißt es „verschiedene Spielstände“, nie „gesichert“ |
| 100 MB bis 1 GB frei | Das Update lief, das Holen danach nicht: Das Spiel begann mit der mitgelieferten Datei | dieselbe Grenze für beide Kopien: sie selbst und 100 MB |
| GOG nennt einen anderen Ordner als den vermerkten, oder die andere Fassung liegt im selben Ordner | nur der vermerkte wurde kopiert | GOG wird immer gefragt; vermerkte und genannte Ordner werden kopiert |
| Der Speicherordner im Spielordner ist eine Verknüpfung nach außen | keine Kopie, und die mitgelieferte Datei ging hoch | Es zählt der Weg mit und ohne aufgelöste Verknüpfungen; kopiert wird der Inhalt am Ziel |
| GOG antwortet auf die Frage nach dem Ordner mit 404 | Das Spiel bekam nie wieder ein Update | Bei 4xx gelten die Vermerke; ohne Vermerke läuft das Update mit einer Zeile im Protokoll. Keine Antwort, 408, 429 und 5xx: dieses Mal kein Update |
| Der eigene Abgleich läuft nach 30 s noch | „Ein anderer Download läuft“ beim Start, „nicht erreichbar“ am Knopf | ein eigener Satz |
| Das Spiel schreibt noch, während seine Runde hochgeht | „noch nicht gesichert“ bis zum nächsten Öffnen oder Start | nach 4 s genau ein zweiter Versuch |
| Eine verpasste Runde kommt erst nach dem nächsten Start an die Reihe; ein „%“ im Installationspfad bei Epic | Die laufende Runde galt als erledigt; der Speicherordner war nicht zu erfahren | Sie tut dann nichts, und eine Runde, die inzwischen begann, bleibt offen; nur was Epic nennt, wird auf Variablen geprüft |

### Fünfte Gegenprüfung (31.12.): seltene Reste

Freigegeben ist die Behebung oben. Diese Fälle sind selten, die meisten waren älter. Jeder ist eine feste Prüfung, rot mit `9db35bca` (die letzte Zeile war dort behoben, aber ohne Prüfung).

| Fall | Was geschah | Jetzt |
|---|---|---|
| Das Laufwerk läuft voll, während der Stand der Cloud eingesetzt wird, auch der alte lässt sich nicht zurücklegen, und es wird gespielt | Der nächste Start legte den alten Stand zurück, die gespielte Runde war weg | Erst kommt der Ordner nach `Backups/`, auch ohne Netz. Gelingt das nicht, bleibt er, wie er ist, und es wird nicht abgeglichen |
| Zwei Updates, dazwischen an Nightforge vorbei gespielt; oder die Uhr wird zwischen zwei Updates zurückgestellt | Beide galten als eine Zeitspanne: Der gespielte Stand galt als mitgeliefert, der Stand der Cloud ersetzte ihn (Kopie in `Backups/`) | Jedes Update hat seine eigene Zeitspanne |
| GOG: Der Speicherordner wird mitten in einer Runde neu angelegt, und erst Runden später ersetzt ein Stand einen in der Cloud | keine Kopie von dem in der Cloud | Der Vermerk geht erst, wenn der Stand der Cloud in `Backups/` liegt oder ohnehin ganz im Ordner ist |
| Ein Update ersetzt eine nie hochgegangene Runde, und ein zweiter Abgleich folgt vor dem nächsten Start | „gesichert“, obwohl die Runde nur in `Backups/` liegt | „verschiedene Spielstände“, bis das Spiel startet |
| Zwei Kopien zur selben Zeit (vor dem Update und für einen Abgleich, auf den es nicht mehr wartet) | Die eine räumte die halbe der anderen weg; jede zweite scheiterte | eine nach der anderen, nie auf dem Hauptfaden |
| Das Laufwerk ist schon voll, während die Stände beiseitegelegt werden | Die halbe Kopie blieb liegen, bis zum nächsten Holen | sie geht sofort |
| Die Mac-Fassung liegt im Ordner der Windows-Fassung und hat ihre Stände dort woanders | seit der vierten Prüfung behoben | jetzt mit Prüfung |

## Richtungsfragen

1. **Entfernen und Stände im Spielordner.** Drei Wege, auch zusammen: (a) ein Satz in der Frage, etwa „Spielstände, die das Spiel
   in seinem eigenen Ordner hält, gehen mit.“; (b) vor dem Löschen sichern, was als Stand bekannt ist, nach `Backups/` (deckt
   heute fast nur ab, was ohnehin in der Steam Cloud liegt); (c) nur löschen, was zum Spiel gehört, und den Rest liegen lassen
   (braucht die Dateilisten der Stores, größerer Umbau). Mein Vorschlag: (a) jetzt, (c) später.
2. **Cloud-Konflikt bei GOG und Epic.** Wer gewinnt, wenn hier und woanders gespielt wurde? Vorschlag: Bei GOG die Zeit nach
   einem Konflikt festhalten, damit nichts überschrieben wird, und den Spieler vor dem nächsten Start wählen lassen, mit dem
   Blatt aus ROADMAP 3.2 („Mit welchem Spielstand willst du weiterspielen?“, gogdl kennt dafür `forcedownload` und
   `forceupload`). Die Sicherung vor dem Holen ist gebaut (Nachtrag bei Befund 3), sie rettet den Stand dieses Macs, sagt dem
   Spieler aber nichts. Dazu gehört die Frage, ob Nightforge den Stand von vorher wieder anbieten soll, wenn die Cloud einen
   anderen gebracht hat, oder ob der Ordner in `Backups/` genügt.
   **Entschieden am 25.12.** (Heinzel, Thomas überließ ihm die Punkte), nach 0.4.0: beide Stände mit Datum zeigen, der Spieler
   wählt, der vorige Stand wird aus `Backups/` wieder angeboten. Dazu aus dem Schlussaudit: gogdl löscht beim Hochladen in der
   Cloud auch, was auf dem Mac fehlt, etwa nach einer Neuinstallation und einem ersten Start ohne Netz.
3. **Vollständig entfernen.** Soll die Frage sagen, dass Stände neben dem Programm nicht in jedem Fall gesichert werden? Oder
   sollen `users/Public` und `ProgramData` mit in die Sicherung (kann groß werden)?
4. **Beenden während eines Umzugs.** Soll Nightforge in der Phase „finishing“ mit dem Beenden warten, wie beim vollständigen
   Entfernen? Seit Befund 4 behoben ist, bleibt dafür nur das kurze Fenster aus Befund 9.
5. **Text nach einem GOG-Konflikt.** „Willkommen zurück“ zeigt jetzt den vorhandenen Satz „GOG couldn't take your save just now.
   It's safe on this Mac and goes up after your next session.“ Für den Konflikt wäre ein eigener Satz genauer.

## Live-Läufe für den Coordinator

1. **Umzug, Abbruch beim Aufräumen.** Ein großes Spiel auf ein Laufwerk verschieben; sobald „Geprüft – Verschieben wird
   abgeschlossen …“ steht, Nightforge über das Ein/Aus-Menü beenden. Erwartet: Am alten Ort liegt höchstens ein Ordner
   `.nightforge-moving-<Spiel>`, nach dem nächsten Start ist er weg, und `wine.log` sagt „Unfinished copies of a move taken away“.
   Das Spiel startet vom Laufwerk.
2. **GOG-Konflikt.** Ein GOG-Spiel mit Cloud-Ständen: ohne Netz spielen und speichern, dann auf einem zweiten Rechner (oder in GOG
   Galaxy) spielen, danach hier mit Netz starten und beenden. Erwartet: „Willkommen zurück“ sagt nicht „Dein Spielstand ist bei
   GOG.“, und `wine.log` hat die Zeile „changed here and in the cloud since the last sync“. Der Lauf zeigt auch, ob gogdl sein
   Protokoll so schreibt, wie die Regel es liest.
3. **Ersteinrichtung abbrechen.** In einem leeren HOME (`build/fh`) während „Windows-Umgebung“ beenden, neu starten. Erwartet: Die
   Einrichtung läuft durch, Steam installiert sich.
4. **Sicherung vor dem Holen.** Ein Epic- und ein GOG-Spiel mit Cloud-Ständen je zweimal starten, dazwischen speichern. Erwartet:
   Nach dem zweiten Start liegt in `Backups/` ein Ordner `<Spiel>-Epic-cloud-saves-<Zeit>` (und `-GOG-`) mit den Ständen von vor
   dem Start, `wine.log` hat die Zeile „the saves on this Mac are copied to Backups/…“, ein dritter Start ohne neue Runde legt
   nichts an. Zwischen „Epic's saves: sync begins“ und „synced“ im Protokoll darf nicht spürbar mehr Zeit liegen als vorher.
   Bei Epic zeigt der Lauf auch, ob `save_path` in `installed.json` so steht, wie die Quelle es sagt.

## Geprüft und in Ordnung

- Steam: ein leerer oder schräger Ordnername löscht nie `steamapps/common`; das Manifest bleibt, solange der Ordner bleibt.
- Epic und GOG: gelöscht wird nur ein Ordner genau eine Ebene unter dem jeweiligen Spielordner; ein `..` im Pfad fällt heraus.
- Ein Spielordner, der ein Verweis ist: Entfernen und Umzug nehmen den Verweis, nie das Ziel dahinter.
- Umzug: Die Kopie wird Datei für Datei verglichen (Größe und Bytes), erst dann erfährt der Store davon, erst dann geht das
  Original. Jeder Fehler davor nimmt die Kopie weg und lässt Listen und Manifeste, wie sie waren (Reihe `ExternalDriveTest`).
- Umzug, Entfernen und „Laufwerk vergessen“ schließen einander aus; ein Laufwerk muss beim Start des Umzugs noch stecken.
- „Laufwerk vergessen“ ändert nur Listen und nur für ein Laufwerk, das nicht steckt.
- Laufwerk übernehmen: schreibt nichts auf das Laufwerk; das Spiel auf dem Mac gewinnt gegen dasselbe auf dem Laufwerk.
- Store trennen: Spiele bleiben, nur die Anmeldung geht.
- Vollständig entfernen: Stände zuerst, bei einem Fehler wird nichts gelöscht; nichts außerhalb der eigenen Ordner; Spiele auf
  einem Laufwerk und in CrossOver-Flaschen bleiben und werden nicht mitgezählt.
- Die Benutzerordner im Prefix: Verweise auf „Dokumente“ des Macs werden als Verweise entfernt, der Ordner des Macs nie.
- GOGs Speicherorte aus dem Netz: Pfade mit `..` oder Laufwerksbuchstaben und unbekannte Variablen fallen heraus (`GOGSaves.resolve`).
- GOG-Kennungen sind an der Quelle auf Zahlen begrenzt; eine leere Kennung, die auf den ganzen `Support`-Ordner zeigte, kommt nicht vor.
- Die Einrichtung löscht kein Prefix, auch nicht beim zweiten Versuch. `rebuildEngine` tauscht nur Bausteine.
- Umzug vom alten Namen: nur Verschieben; was im neuen Ordner schon liegt, bleibt im alten liegen und wird nicht gelöscht.
- Verknüpfungen liegen im eigenen Ordner `~/Applications/Nightforge Games`; eine App des Spielers gleichen Namens ist nicht betroffen.
- Der Updater prüft die Signatur vor dem Entpacken und tauscht die App in einem Schritt.

## Gelaufene Testreihen

Alle über die Bau-Schlange, `-P 2`, am 24.12. ab 19:00: Typprüfung (rc 0), dann `ExternalDriveTest`, `GOGTest`, `ModelFlowsTest`,
`StringsTest`, `StringRulesTest`, `DriveTakeoverTest`, `CompleteRemovalTest` grün. Nach der letzten Änderung (Befund 7) noch einmal
`ExternalDriveTest` und `ModelFlowsTest`, dazu `QuitDrivesTest` und `BugQuitExternalLibrariesTest`, alle vier grün. Die ganze Kette
lief nicht.

Für den Nachtrag (Stand `5c8fb066` plus Sicherung), ab 19:25: `CloudSaveBackupTest` (neu), `EpicTest`, `GOGTest`, `LaunchEdgeTest`,
`SmallLogicTest`, `GameOverlayTest`, `CompleteRemovalTest`, `SaveTransferEdgeTest`, `ModelFlowsTest` grün, Typprüfung rc 0. Nicht
gelaufen: ein echter Abgleich mit legendary oder gogdl (Live-Lauf 4).
