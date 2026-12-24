# Audit vor 0.4.0: Sicherheit, Stabilität, Codequalität (24.12.2026)

Drei Prüfungen am Quelltext auf c882e556, danach die Behebungen auf `claude/konsole-flaeche-04`. „Belegt“ heißt: im Quelltext, in Apples
Kopfdateien oder in einem Protokoll nachgelesen. Was im Spiel oder am Fernseher noch zu zeigen ist, steht dabei. Die vier weiteren Audits
(Konsole, Leistung, Start, Texte) haben eigene Berichte.

## Behoben

**Stabilität**
- Volle Platte: Die nächste Protokollzeile beendete Nightforge (`FileHandle.write` wirft eine Ausnahme, die Swift nicht fängt). Jetzt schreibt das
  Protokoll dann nichts und Nightforge läuft weiter.
- Bildschirmmeldungen: macOS meldete am 24.12. bis zu 240-mal in drei Sekunden „Bildschirme geändert“, ohne dass sich etwas änderte. Sechs Stellen
  machten jedes Mal ihre ganze Arbeit. Jetzt hört eine Stelle zu (`ScreenWatch`) und gibt nur echte Änderungen weiter. Ob das zum Ruckeln beitrug, ist
  nicht gemessen; eine Zeile im Protokoll nennt künftig Zahl und Helligkeitsbereich.
- Fernseher aus, während das Menü im Spiel offen ist: Das Menü verschwand, das Spiel blieb angehalten. Jetzt zieht das Menü auf den Bildschirm des
  Spiels um. *Am Fernseher zu zeigen.*
- Fernseher während eines Spiels angesteckt: Bild und Ton werden nach dem Spiel nachgeholt. *Am Fernseher zu zeigen.*
- Konsolenmodus aus und sofort wieder an: Das Fernsehbild folgt.
- Warten ohne Ende (`waitUntilExit`) an zwölf Stellen, drei davon beim Spielstart und beim Beenden: jetzt mit Zeitgrenze.
- Spielstände beim Wechsel zwischen Windows- und Mac-Version: alle oder keiner. Abgebrochene Umzüge auf ein Laufwerk werden aufgeräumt.
- Kleineres: Vorhang nach „Spiel neu starten“, gemerkte Spielseite, Markierung für den Controller nach gescheitertem Start, Cover in einem Schritt.

**Beenden und „Läuft ein Spiel?“**
- Eine Regel statt drei: Browserhelfer und Absturzmelder, die nach dem Spiel stehen bleiben, zählen nirgends mehr als Spiel. Vorher kam ein beendetes
  Nightforge danach nicht zurück.
- Nach einem Mac-Spiel aus Steam kam Nightforge erst nach rund 30 s zurück, nach einem Mac-Spiel von GOG gar nicht. Beides behoben, mit Tests.

**Sicherheit**
- `install.sh` nimmt nichts mehr ohne Signatur und prüft, ob die Version im ZIP zum Namen passt. `sign-release.sh` vergleicht jede Windows-Datei der App.
- Anfragen mit Anmeldung (GOG, Epic) und die Suchen der Stores hinterlassen keine Cookies und keinen Zwischenspeicher.
- Seiten, die ein Spiel öffnen will, werden abgesichert gelesen. „Vollständig entfernen“ nimmt auch Cookies und Web-Zwischenspeicher mit.
- Protokoll für Fehlerberichte: Token, Adressen und BattleTags werden geschwärzt. In Tests stehen nur noch erfundene Kontonummern, ein Test wacht darüber.
- Die Listen der Wine-Sandbox sind auf dem Stand des Codes.

**Tests und Skripte**
- GitHub startet jetzt alle Python-Tests, vorher liefen 27 von 47 dort nie.
- Zwei Testläufe im selben Ordner löschen einander nicht mehr die Ergebnisse. Ausgelassene Prüfungen werden genannt.
- Der Schalter zum Messen heißt `gameTest.playFrames`; ein Release wird darauf geprüft.

## Offen

| Was | Warum nicht jetzt |
|---|---|
| Satz „Nightforge sendet von selbst nichts“ (Einstellungen, README, FAQ): Für Cover, Infos und Updates fragt die App Steam, GOG, Epic und GitHub | Öffentlicher Text, Vorschlag liegt Thomas vor |
| Wine-Sandbox einschalten | Braucht den Live-Test aus der TODO. Bekannte Grenzen: `LaunchAgents`, Shell-Startdateien, und über `open` startet ein Programm darin ein anderes außerhalb |
| `enginefix.yml`, `gamepad.yml`, `kosmickrisp.yml`: Bau nur lesend, Veröffentlichen als eigener Job, `persist-credentials: false`, Prüfsummen für SDL und Gcenx | Jede Änderung an diesen Dateien baut und veröffentlicht die Pakete neu. Nach 0.4.0, zusammen mit dem nächsten Paketbau |
| Zwischendatei des Schlüssels für Spiel-Apps (`shortcut-key.*.tmp`) in der Sandbox lesbar | Besteht nur für Millisekunden, wirkt erst mit eingeschalteter Sandbox |
| `ps` auf dem Hauptthread (höchstens 4,5 s, wenn `ps` hängt) | Bekannt, eigener Punkt in der TODO |
| `Profiles.swift:629`: doppelte Nummer in einer eigenen Profilliste; `rescan()` ohne Zeitgrenze | Theoretisch, nie gesehen |
| `console.macScreenOff` im Release enthalten, aus (`direct.look` seit dem 24.12. nicht mehr) | nach der Fernsehrunde |
| Toter Code: `RosettaSupport.isGoneHere`, `MacSources.wikiLicense`, `D3DMetalVersions.staysBeside`, `GameTest.macOSAsking`, Schreiben von `LearnedFixes.addWinetricks`/`setNoAVX` | Nach 0.4.0 |
| `LibraryModel.swift` teilen: Spielseiten, Kaufbeobachtung, Rosetta-Frage | Nach 0.4.0 |
| Tests für den Ablauf von `TVPicture` (Fernseher geht zweimal weg) und `EpicStore.refuseOtherLauncher` | Nach 0.4.0 |

## In Ordnung
**Update von 0.3.7** (gelesen am 24.12., `git diff v0.3.7`): Der Updater von 0.3.7 prüft Signatur, Kennung, Version, `codesign` und das nötige macOS, das neue Paket
erfüllt alles davon. Kein gespeicherter Schlüssel fällt weg, kein gespeichertes Format ändert sich unverträglich: neue Felder werden mit Rückfall gelesen
(`GameOptions.d3dMetal4`), „Ausgewogen“ und der alte Schalter „Schön & flüssig“ wandern einmal um, mit Sicherung unter `options.legacy04.` (Reihe
`GraphicsPresetTest`). Wer aktualisiert, bekommt die Tour nicht von selbst. Ein echter Lauf mit einer Kopie der Einstellungen steht noch in `RELEASE-0.4.0-LIVE.md`.

Kein Weg gefunden, auf dem jemand ohne GitHub-Rechte Code auf fremde Macs bringt. Updates, Listen und Bauteile werden vor dem Entpacken geprüft. Kein
Absturzbericht von Nightforge selbst. „Keine Prozessliste“ und „kein Spiel“ bleiben überall zwei Antworten.
