# Audit 0.4.0: Downloads, Updates und Käufe

Stand 24.12.2026, geprüft am Quelltext von `15b693ac`, Behebungen auf `claude/audit-downloads-04`. Kein Spiel, kein Wine und kein Nightforge gestartet,
kein Store gefragt. „Nachgestellt“ heißt: in einer Testreihe mit einem eigenen Ladeprogramm gezeigt. „Aus dem Code“ heißt: hergeleitet, nie gesehen.

**Kurz:** Bei Epic und GOG ging die Schlange der Downloads verloren, sobald etwas dazwischenkam, das mit dem Download nichts zu tun hat: kein Netz, das
Laufwerk abgezogen, vom Store abgemeldet. Ein Download nach dem anderen wurde aufgegeben, jeder mit eigener Meldung, ohne Netz sogar mit der falschen
(„Die Anmeldung bei Epic Games hat nicht geklappt“). Jetzt behalten sie ihren Platz, stehen als „Pausiert“ da und gehen von selbst weiter.

## Befunde

| Nr. | Priorität | Befund | Beleg | Stand |
|---|---|---|---|---|
| D1 | hoch | **Ohne Netz ging die ganze Schlange verloren** (Epic, GOG). Nightforge ohne Netz geöffnet oder der nächste in der Schlange ohne Netz begonnen: legendary endet mit „Login failed“, der Download fällt heraus, der nächste beginnt, binnen Sekunden sind alle weg. Übrig bleibt nur die letzte Meldung. | `EpicStore.downloadEnded`, `startNext`, `GOGStore.ended`; nachgestellt | behoben: `DownloadLine.wait`. Ohne Netz beginnt nichts und fällt nichts heraus. Hat der Router kein Internet, sagt macOS trotzdem „Netz da“: Dann entscheidet das Protokoll des Ladeprogramms, und der nächste Versuch kommt nach 1, 2, 4, höchstens 10 min. Reihe `DownloadLineTest` |
| D2 | hoch | **Ein Ende, das niemand hörte.** Beide Stores hängen sich erst nach dem Start an das Ende des Ladeprogramms. Endet es vorher, oder läuft es ohne den Helfer (Rückfallweg), erfuhr Nightforge nie davon: Der Download gilt für immer als laufend, die Schlange steht. | `DetachedProcess.terminationHandler`; nachgestellt, im Rückfallweg jedes Mal | behoben an der Wurzel: Wer sich später anhängt, hört es auch. Reihe `DetachedProcessTest` |
| D3 | mittel | **Abmelden während eines Downloads:** Meldung „Der Download von … hat aufgehört“, danach dasselbe für jeden weiteren, weil der nächste abgemeldet begann. Downloads eines früheren Nightforge und GOGs Update liefen weiter. | `disconnect` in beiden Stores; nachgestellt | behoben: Erst das Konto, dann das Anhalten. Keine Meldung, die Schlange geht nach der nächsten Anmeldung weiter |
| D4 | mittel | **Laufwerk ab:** Ein Download auf ein abgezogenes Laufwerk wurde mit einer rohen Fehlermeldung aufgegeben, die halben Dateien blieben verwaist liegen. Ein fertiger GOG-Download endete mit „seine Dateien liegen nicht dort, wo sie hingehören“. | wie D1; nachgestellt | behoben: Er wartet auf sein Laufwerk, die anderen laden weiter, Verschieben und Updates sind nicht blockiert (`isBusy`). „Laufwerk vergessen“ geht erst, wenn der Download abgebrochen ist |
| D5 | mittel | **„Weiter laden“ nach voller Platte (Steam) konnte verpuffen.** Nightforge nimmt die Pause aus Steams Manifest, während Steam läuft. Steam schreibt beim Beenden seine eigene Fassung zurück, die Pause mit ihr. | `resumeDownload`, `Engine.unpauseDownload`; dass Steam zurückschreibt, steht in `docs/recherche/updates.md`, 1.4. Der Fehler selbst ist aus dem Code | behoben: noch einmal unmittelbar vor dem nächsten Steam-Start (`SteamResumes`), einmalig. Live offen, Ablauf 2 |
| D6 | mittel | **GOG: Ein einziges Produkt sperrte alle neuen Käufe.** Antwortet GOGs Spieledatenbank für ein neues Produkt nicht, brach das ganze Laden ab, bei jedem Versuch. | `GOGStore.load`; nachgestellt | behoben: Es zählt, wie viel der ganzen Bibliothek unbekannt ist, nicht der letzten Anfrage |
| D7 | mittel | **GOG: Ein frischer Kauf blieb bis zu einer Woche unsichtbar**, wenn GOGs Spieledatenbank ihn noch nicht kannte (404): Er wurde als „kein Spiel“ gemerkt. | `GOGStore.load`, `GOGReleases`; nachgestellt | behoben: einen Tag lang wird wieder gefragt |
| D8 | mittel | **„0 GB frei“ auf manchen Laufwerken.** macOS beantwortet die Frage nach dem freien Platz „für Wichtiges“ nicht auf jedem Volume. Auf einem internen Volume mit 606 GB kam 0 (gemessen). Dort wären Update und „Weiter laden“ für immer gesperrt. Auf dem Laufwerk „Games“ (APFS) stimmt die Zahl. | `LibraryModel.freeSpace` | behoben: nie weniger als die einfache Zählung |
| D9 | mittel | **„Spiele aktuell halten“ ausgeschaltet, und Steam lädt weiter sofort.** Mit dem Schalter setzt Nightforge Steams Einstellung je Spiel von „wie überall“ auf „sofort“. Beim Ausschalten blieb sie so. | `SteamAutoUpdate`; aus dem Code | behoben: gemerkt und beim nächsten Steam-Start zurückgestellt. Hat der Spieler inzwischen selbst etwas gewählt, bleibt es. Reihe `BackgroundUpdatesTest` |
| D10 | mittel | **Der große Knopf sagte „Lädt … 42 %“ mit drehendem Rad, wenn der Download angehalten war.** In der Download-Liste und im Spielmenü stand schon „Pausiert“. | `PlayButton.title` | behoben: „Pausiert · 42 %“, Zeichen für Pause; ebenso unter Einstellungen › Speicher und für VoiceOver |
| D11 | niedrig | Epic: Ließ sich legendary nicht starten, versuchte Nightforge es bei jedem Blick still neu, ohne Ende und ohne ein Wort. | `EpicStore.startNext` | behoben: einmal gesagt, wie bei GOG |
| D12 | niedrig | GOG: Zweimal schnell „Laden“, während die Größe gefragt wird, setzte das Spiel doppelt in die Schlange. | `GOGStore.install` | behoben |
| D13 | niedrig | Kaum noch Tempo ergab Restzeiten von Wochen. | `DownloadRate.secondsLeft` | behoben: ab 100 Stunden steht nur das Tempo da |
| D14 | niedrig | Epic, nach einer Unterbrechung: legendary nennt als Größe wohl nur noch den Rest. Die Anzeige spränge dann von „60 % von 12 GB“ auf „0 % von 5 GB“. In den Protokollen hier gibt es keinen fortgesetzten Download, darum unbelegt. | `Legendary.progress`, `EpicStore.jobProgress` | offen, Ablauf 3 |
| D15 | niedrig | Der zweite in Epics oder GOGs Schlange steht als „Wird vorbereitet …“ da, obwohl er nur wartet. | `DownloadsPanel.line`, `OverlayRules.download` | behoben 25.12.: „Wartet“ (`DownloadLine.standing`) |
| D16 | niedrig | Steam: „Laden“ ohne fertige Spiele-Engine tut nichts und sagt nichts. Nur zu erreichen, wenn die Engine nach der Einrichtung fehlt. | `SteamStore.install` | behoben 25.12.: Frage „Die Spiel-Engine fehlt“ mit „Einrichten“ (`EngineMissing`) |
| D17 | niedrig | Bricht das Netz mitten in einem Epic-Update ab, versucht legendary es endlos. Der Prozentwert steht, bis das Netz zurück ist. Updates im Hintergrund treten dann zur Seite, ein selbst gestartetes nicht. | `EpicStore.updatePart` | offen, „Abbrechen“ geht |
| D18 | niedrig | Unbekannte Fehlerzeilen von legendary und gogdl erscheinen auf Englisch. Der häufigste Grund, die Verbindung, kommt seit D1 nicht mehr vor. | `Legendary.spoken`, `GOGDL.progress` | offen |

Woran `DownloadLine.connectionLost` eine verlorene Verbindung erkennt, sind die üblichen Zeilen von Pythons Netzbibliothek. An echten Protokollen ohne
Internet ist das nicht geprüft (Ablauf 1). Erkennt es eine nicht, ist es wie bisher: eine Meldung, der Download fällt heraus.

## Verändern Updates etwas, das der Spieler in Steam eingestellt hat?

- **Je Spiel:** „Nur beim Start“ und „Steam entscheidet“ bleiben, angehaltene Spiele auch. Nur „wie überall eingestellt“ wird „sofort“, und nur mit dem Schalter.
  Seit D9 kommt es beim Ausschalten zurück.
- **Für alle Spiele:** Wer in Steam selbst „nur beim Start aktualisieren“ für alles gewählt hat, bekommt mit Nightforges Schalter trotzdem sofort
  Updates. Der Schalter sagt genau das zu, darum so gelassen (Richtungsfrage 2).
- **„Aktualisieren“ auf dem Knopf** ändert nur dieses eine Spiel und stellt danach zurück (`SteamUpdateWishes`).
- **Steam für Mac:** Seine Dateien fasst Nightforge für Updates nicht an.

## Richtungsfragen

1. **Warum pausiert?** Heute steht überall nur „Pausiert“. Möglich wäre der Grund daneben, wie schon bei „Pausiert – zu wenig Platz“: „kein Internet“,
   „T7 anschließen“, „bei Epic Games anmelden“. Und für den zweiten in der Schlange „Wartet“ statt „Wird vorbereitet …“. Empfehlung: ja, nach 0.4.0.
   **Gebaut am 25.12.** auf `claude/downloads-rest-04`. Steht das WLAN und der letzte Versuch kam nicht durch, heißt es „Epic Games nicht erreichbar“, nicht „kein Internet“.
2. **Globale Einstellung in Steam:** Soll „nur beim Start aktualisieren“ für alle Spiele stärker sein als Nightforges Schalter? Empfehlung: nein, Steam
   ist unsichtbar, der Schalter in Nightforge ist die Stelle dafür.
3. **Download auf ein Laufwerk, das nie wiederkommt:** Er wartet, bis der Spieler ihn abbricht. Empfehlung: so lassen.

## Live-Abläufe

1. **Netz weg (10 min, D1).** Ein kleines Epic- und ein kleines GOG-Spiel laden, dazu je ein zweites in die Schlange. WLAN aus: Nach kurzer Zeit steht
   „Pausiert“, keine Meldung. WLAN an: Beide gehen weiter, spätestens nach einer Minute. Dann Nightforge beenden, WLAN aus, öffnen: Alle vier stehen als
   „Pausiert“ da. Zuletzt dasselbe mit WLAN an und gezogenem Internetkabel am Router, danach `Epic/Logs/<Spiel>.log` und `GOG/Logs/<Spiel>.log` mit
   `DownloadLine.signs` vergleichen.
2. **Volle Platte (15 min, D5).** Auf ein kleines Laufwerk ein Steam-Spiel laden, das nicht ganz passt. Hält Steam an, Platz schaffen, „Weiter
   laden“. Im Protokoll steht „carries on with this start of Steam“, danach läuft der Download. Einmal ohne und einmal neben einem laufenden Spiel.
3. **Epic fortsetzen (5 min, D14).** Bei rund 50 % Nightforge beenden, `legendary` läuft weiter; Mac neu starten, Nightforge öffnen. „Download size“ im
   neuen Protokoll mit der Größe auf der Spielseite vergleichen.
4. **Abmelden (3 min, D3).** Zwei Epic-Downloads, in den Einstellungen abmelden: keine Meldung. Anmelden: Beide gehen weiter.
5. **Laufwerk ab (5 min, D4).** Epic-Download auf ein Laufwerk, abziehen: „Pausiert“, ein zweiter für den Mac lädt weiter. Anstecken: Er geht weiter.

## Geprüft und in Ordnung

- **Weiterladen:** Epic- und GOG-Downloads laufen ohne Nightforge weiter und werden beim nächsten Öffnen übernommen. Fehlt die Prozessliste, beginnt kein
  zweiter Download, und keiner gilt als beendet.
- **Abbruch:** wartet auf das Ende des Ladeprogramms, bevor Dateien gehen. Eines, das hängt, wird nach 10 s beendet.
- **Updates im Hintergrund** halten bei einem Spielstart an, warten 120 s nach dem Spiel, ruhen auf Akku, mit schwachem Netzteil, im Stromsparmodus, am
  Hotspot und solange der Spieler etwas tut. Danach geht es weiter, wo es war. „Aktualisieren“ übernimmt ein laufendes.
- **Ruhezustand:** Die 90-Sekunden-Regel für stille Updates zählt Blicke, nicht die Uhr, und `PlayerUpdater` stellt seine Zeiten nach dem Aufwachen neu.
  Angehaltene Downloads halten den Mac nicht wach.
- **Käufe:** Steams Dateien werden alle 2 bis 10 s angesehen, Epic und GOG nach dem Browser nach 0, 15 und 45 s gefragt, sonst alle 5 min. Eine
  gescheiterte Abfrage lässt die Bibliothek stehen, ein abgemeldeter Store sagt es im Banner.
- **Zahlen:** 0, unbekannt, sehr groß, rückwärts und „keine Zahl“ sind abgefangen (`clampedBytes`, `largestSize`, `DownloadRateTest`).
- **Meldungen:** „Steam lädt … nicht, das Spiel ist nicht in deiner Bibliothek“ und ein gescheiterter GOG-Download kommen genau einmal, das Protokoll bleibt.
- **Beide Steams:** Wer lädt, ist reihum dran, und kein Wechsel ohne Download (`BugDownloadTurnsTest`, 512 Zustände).

Battle.net und die Mac-Fassungen aus Steam standen nicht im Auftrag. Bekannte offene Punkte zu ihnen stehen in `docs/TODO.md`.
