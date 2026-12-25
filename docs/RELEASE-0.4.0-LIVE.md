# 0.4.0: was vor dem Release live zu sehen sein muss

Stand 24.12.2026. Bei Thomas steht nur, was seine Augen, Ohren oder Hände braucht. Was im Protokoll steht oder sich zeichnen lässt, prüft der
Coordinator. Alles, was hier fehlt, wartet bis nach 0.4.0 (`LIVETEST-0.4.md`). Fällt ein Schritt durch, wird der Fehler behoben, oder der Satz dazu
geht aus `release-notes/v0.4.0.md` heraus.

## Thomas, am Fernseher mit dem Controller (sieben Schritte, rund 15 min)

Ein Durchgang in dieser Reihenfolge, nichts muss vorher eingestellt werden. Auf Thomas' Mac ist „Konsolenmodus am Fernseher“ an, er kommt also ohne Frage.

| | Tun | Sehen, hören, fühlen |
|---|---|---|
| 1 | Nightforge öffnen, dann den Fernseher anstecken | Der Konsolenmodus kommt von selbst. Das Bild bleibt dunkel, bis der Fernseher wirklich etwas zeigt, erst dann läuft die Eröffnung, ohne Ruckeln: Das N wandert an seinen Platz |
| 2 | Startseite: Stick links und rechts, auch halten. Dann Bibliothek und Einstellungen, überall einmal ganz nach unten und zurück | Vom Sofa lesbar, nichts abgeschnitten, nichts ruckelt. Der Stoß im Controller am Ende der Reihe ist angenehm |
| 3 | God of War starten | Das Bild der Startseite bleibt, bis das Spiel da ist, kein Schreibtisch dazwischen. Ton aus dem Fernseher |
| 4 | Im Spiel L3 und R3 halten, die Karte ansehen, dort „Spiel beenden“ | Karte vom Sofa lesbar. Danach wieder dieselbe Startseite, kein Schreibtisch, kein Mauszeiger |
| 5 | Hogwarts Legacy starten, bis das Menü da ist, und beenden | Das Spiel bleibt auf dem Fernseher und springt nicht aufs MacBook |
| 6 | Palworld zum ersten Mal starten, die Lizenz selbst mit dem Controller bestätigen | Geht das ohne Maus? Kommt danach das Spiel? |
| 7 | Konsolenmodus im Ein/Aus-Menü neben der Uhr ausschalten | Ton wieder am vorigen Gerät |

**Wenn du magst, hält den Release nicht auf:** God of War im Haus am Lagerfeuer (Ruckler, mit Messung, vorher kurz Bescheid sagen); „Mac schlafen legen“ und
mit dem Controller wieder aufwecken; ein kostenloses Spiel im Browser holen und nachsehen, ob es nach der Rückkehr da ist.

## Coordinator, aus dem Protokoll dieser Runde

Aus dem Abend vom 24.12. (54bc4b48, `TODO.md` › Fernsehabend) sind im Protokoll schon zu sehen: Schritt 1 ohne das Anstecken, Schritt 3, Schritt 4 und Schritt 5. Thomas
muss dazu nur noch sagen, ob es gut aussah. Offen bleiben 2, 6 und 7.

- [ ] Zu 1 und 7: „a TV is connected, it starts by itself“ und „sound to the TV's output“ (beides schon am 23.12. im Protokoll), neu „Console mode off: sound back to“
      (J3, J5). Die Frage „Konsolenmodus?“ beim Anstecken (J2) kommt hier nicht, weil der Schalter an ist; ihre Regel hält `ConsoleModeTest`.
- [ ] Zu 3 bis 5: Vorhang bis zum ersten Bild; nach dem Spiel ganzer Bildschirm (J1); Zeiger weggeräumt oder dem Spiel überlassen (J4); bei Hogwarts „Full screen
      GameUserSettings.ini: 1920×1080“.
- [ ] Zu 6: der Weg nach R1 (`d3dmetal`), danach `works`, `fails` und `proof` in `tests/StartGuessTest/fixtures/blind.json`.

## Coordinator, ohne Thomas

Sobald die macOS-Frage auf dem Bildschirm beantwortet ist. Spiele starten nur, wenn er den Mac nicht braucht.

- [ ] **Konsolenmodus am MacBook-Bildschirm:** Ein/Aus-Blatt (Taste M, Esc), Einstellungen mit allen vier Bereichen, Spielseite bis unten und zurück, Ruhebild nach
      fünf Minuten. Die Seiten in Fernsehergröße zeichnen `ConsoleRenderTest`, `MenuTextTest` und `TextScaleRenderTest` bei jeder Kette.
- [ ] **Spielstarts mit dem fertigen Stand**, je bis eine Minute nach dem Bild: REANIMAL, Wukong Benchmark, Deliver Us Mars, Kingdom Come, Hogwarts
      Legacy, My Time at Sandrock, ABZU, The Forest, Valheim (Mac). REANIMAL und Kingdom Come dabei ohne gespeicherten Weg (H2). Mit 3d9431bb liefen am 24.12.
      abends REANIMAL und Kingdom Come (beide ohne gespeicherten Weg), Wukong, Hogwarts Legacy, Deliver Us Mars, Dead Island 2, OxyRail, God of War und Valheim, alle
      mit gutem Bild. Just Cause 4 nur bis zum Ladebild. Mit 41b38185 am 25.12. nachts
      auch My Time at Sandrock (ohne Vorwissen, 8,4 s bis zum Bild) und Just Cause 4 bis ins Menü (7,3 s), dazu noch einmal God of War, Hogwarts Legacy,
      Wukong, Kingdom Come und Deliver Us Mars. ABZU und The Forest sind nicht installiert.
- [x] **Spielwechsel** D3DMetal, dann DXMT, dann wieder D3DMetal: Steam startet nur neu, wenn der Grund im Protokoll steht (F). 24.12. abends: Wukong, Kingdom
      Come, Hogwarts, Just Cause 4 hintereinander. Neu startete Steam für Wukong und OxyRail, beide Male steht der Grund da (AVX).
- [ ] **Erster Start von Nightforge** mit leerem Benutzerordner bis zur Anmeldung bei Steam, dabei die kleine Tour (A5; das Kennwort für Rosetta entfällt hier).
- [ ] **Gegenprobe Anti-Cheat ohne Start:** Counter-Strike 2 nennt den Grund auf der Spielseite und bietet keinen Weg an (H10).
- [ ] **Startseite:** Gratisspiel im Fenster und im Vollbild.
- [ ] **Update-Liste** während eines echten Updates, und **Epic und GOG im Hintergrund** (beginnt, hält an, wenn ein Spiel startet), sobald eines wartet (A6).
- [ ] **Update von 0.3.7 auf den Kandidaten** mit einer Kopie der Einstellungen: „Ausgewogen“ wird „Automatisch“, der Hinweis kommt einmal (G). Am Quelltext
      geprüft (`AUDIT-0.4-CODE.md`) und mit gestellten Einstellungen in `GraphicsPresetTest`. Thomas' eigene Einstellungen sind den Weg von 0.3.7 her schon gegangen
      (Marke gesetzt, kein Spiel stand auf „Ausgewogen“, also auch kein Hinweis). Den Hinweis selbst hat noch niemand gesehen.
- [ ] **Selbsttest der Grafikwege** mit der `way-check.exe` aus dem GitHub-Lauf, nach dem Merge auf `main`. Mit der eigenen lief er am 23.12. (alle drei Wege in Ordnung).

**Am Fernseher, solange er nach Thomas' Runde noch an ist:** MacBook-Display beim Spielen aus und nach einem harten Ende zurück (`lid-probe`, erst danach darf
der Schalter `console.macScreenOff` an), Mafia II, Valheim, Tomb Raider und Dying Light im Vollbild.

## Hält den Release nicht auf

- Braucht Geräte oder einen Neustart: beim Anmelden öffnen (A8), leeres Laufwerk einrichten (A9), Akku statt Netzteil (A6 (6)).
- Bildschirmfoto im Menü des Spiels: braucht einmal die Erlaubnis von macOS (Einstellungen › Controller). Der Versionstext nennt es nicht.
- Leistungsanzeige im laufenden Spiel (I2, I9): Der Versionstext nennt sie nicht.
- „Direkt aufs Display“: Messrunde und Versuch laufen für sich (`TODO.md`).

## Nach 0.4.0

- Pakete und Messrunden (B, C, F), D3DMetal 4 gegen 3.0, Shader-Vorbereitung, Overwatch-Speicher, DXMT 0.81.
- VR (D), Ubisoft Connect (H3).
- Battle.net einrichten und Epic in der Suche: beide Schalter bleiben in 0.4.0 aus.
