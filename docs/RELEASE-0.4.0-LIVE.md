# 0.4.0: was noch live zu sehen ist

## Thomas, am Fernseher (rund 30 min)

Vorher kurz Bescheid sagen, dann läuft nichts nebenher.

**1. God of War weiterspielen** · 20 min
Dort, wo es geruckelt hat. Im Spiel nichts umstellen, die Messung läuft von selbst mit.
- Ruckelt es noch?
- Knattert der Ton genau dann?
- Bleiben Flächen lange unscharf?
- Ganz am Ende: im Menü „Leistungsanzeige“ an und weiterspielen. Steht oben links sofort „… FPS“? Dann wieder aus: sofort weg?

**2. Rundgang mit dem Stick** · 5 min
Startseite, Bibliothek, Einstellungen, je einmal bis ganz unten.
- Vom Sofa lesbar, nichts abgeschnitten, nichts hakt?
- Oben stehen jetzt L1 und R1 neben „Startseite“ und „Bibliothek“. Gut so?

**3. Palworld zum ersten Mal starten** · 5 min
Die Lizenz bestätigst du selbst.
- Geht das ohne Maus? Kommt das Spiel?

**4. Konsolenmodus aus** (Ein/Aus neben der Uhr)
- Ton wieder am vorigen Gerät?

**5. Vom 24.12., nur sagen:** Sahen Eröffnung, Karte im Spiel und die Rückkehr zur Startseite gut aus?

**6. Ganz zum Schluss: schlafen und wecken** · 2 min
Ein/Aus neben der Uhr, „Mac schlafen legen“. Nach einer Minute die PS-Taste drücken.
- Wacht der Mac auf, und kommt das Bild am Fernseher zurück?

**Ab Montag, 28.12.:** neue Kabel anstecken, dann vergleichen wir das blasse Bild.

---

Stand 26.12.2026. Bei Thomas steht nur, was seine Augen, Ohren oder Hände braucht, höchstens eine Handy-Seite. Alles Weitere ab hier ist Sache des Coordinators. Was hier fehlt, wartet bis
nach 0.4.0 (`LIVETEST-0.4.md`; in `TODO.md` mit „(ansehen)“ markiert). Fällt ein Schritt durch, wird der Fehler behoben, oder der Satz dazu geht aus `release-notes/v0.4.0.md` heraus.

## Coordinator, aus dem Protokoll dieser Runde

Im Protokoll vom 24.12. abends (54bc4b48, `TODO.md` › Fernsehabend) steht schon: Eröffnung auf dem Fernseher, Start und Ende von God of War und Hogwarts Legacy im ganzen Bild, die Karte im Spiel. Darum
steht davon nur noch die Frage in Schritt 5 oben.

- [ ] Zu 1: Die Zeilen „GoWR: … frames in …“ nennen je Minute Bilder, Grafikspeicher und Budget, freien Speicher und das von der Platte Geholte. Viel Geholtes in den
      langsamen Minuten: Speicher. Nichts: Die Szene ist zu teuer, dann einzeln eine Stufe tiefer messen (`TODO.md`). Dazu, ob beim nächsten Start „Slow play: …“ im Protokoll steht.
- [ ] Beim Einstecken und zu 4: „a TV is connected, it starts by itself“ und „sound to the TV's output“ (beides schon am 23.12. im Protokoll), neu „Console mode off: sound back to“
      (J3, J5). Die Frage „Konsolenmodus?“ beim Anstecken (J2) kommt hier nicht, weil der Schalter an ist; ihre Regel hält `ConsoleModeTest`.
- [ ] Bei jedem Spiel: Vorhang bis zum ersten Bild; nach dem Spiel ganzer Bildschirm (J1); Zeiger weggeräumt oder dem Spiel überlassen (J4); bei Hogwarts „Full screen
      GameUserSettings.ini: 1920×1080“.
- [ ] Zu 3: der Weg nach R1 (`d3dmetal`), danach `works`, `fails` und `proof` in `tests/StartGuessTest/fixtures/blind.json`.

- [ ] Zu 1, Leistungsanzeige: im Protokoll „Performance display on in the running game“ und danach „… off …“. Erst am Ende, weil das Bild nicht „Direct“ ist, solange die Zeile steht.
      Umgeschaltet wird, sobald das Spiel weiterläuft; hinter dem offenen Menü steht es. Apples volle Anzeige kommt ab dem nächsten Start. Der eingespielte Stand sagt auf der Karte noch
      „FPS sofort, alles Weitere ab dem nächsten Start“, der nächste Bau „Zeigt sich, sobald du weiterspielst.“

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
- [x] **Erster Start von Nightforge** mit leerem Benutzerordner, der Teil ohne Internet: am 26.12. mit einer umbenannten Kopie der App gezeigt. Willkommen, „Loslegen“ mit der
      Eingabetaste, Rosetta erkannt, Engine (vorher hineinkopiert), Windows-Umgebung in 44 s, bei Steam „keine Verbindung“ mit „Erneut versuchen“. Der Rest: „Nach 0.4.0“.
- [x] **Gegenprobe Anti-Cheat ohne Start** (H10), 26.12.: Counter-Strike 2 nennt den Grund auf der Spielseite, die große Taste ist gesperrt, die Eingabetaste startet nichts. Die Karte
      daneben nannte trotzdem „Automatisch · DXMT“ und „Einmal online starten“; behoben, sie nennt nur noch Store und Version (nächster Bau).
- [ ] **Startseite:** Gratisspiel im Fenster und im Vollbild.
- [ ] **Update-Liste** während eines echten Updates, und **Epic und GOG im Hintergrund** (beginnt, hält an, wenn ein Spiel startet), sobald eines wartet (A6).
- [x] **Update von 0.3.7 auf den Kandidaten** mit einer Kopie der Einstellungen (G), 26.12. mit der umbenannten Kopie der App: „Ausgewogen“ wird „Automatisch“, der alte Wert liegt daneben,
      eigene Werte und „Schnellste“ bleiben. War der frühere Schalter für MetalFX aus, wird daraus „Eigene“ mit dem, was vorher galt. Der Hinweis steht knapp drei Sekunden auf
      der Startseite und kommt beim zweiten Start nicht mehr. Die Einstellungen waren auf den Stand von 0.3.7 zurückgestellt, eine echte 0.3.7 liegt nicht mehr auf dem Mac.
      Nicht dabei: das Laden und Einsetzen der neuen App, dafür braucht es den Release.
- [ ] **Selbsttest der Grafikwege** mit der `way-check.exe` aus dem GitHub-Lauf, nach dem Merge auf `main`. Mit der eigenen lief er am 23.12. (alle drei Wege in Ordnung).

**Am Fernseher, solange er nach Thomas' Runde noch an ist:** MacBook-Display beim Spielen aus und nach einem harten Ende zurück (`lid-probe`, erst danach darf
der Schalter `console.macScreenOff` an), Mafia II, Valheim, Tomb Raider und Dying Light im Vollbild.

## Hält den Release nicht auf

- Braucht Geräte oder einen Neustart: beim Anmelden öffnen (A8), leeres Laufwerk einrichten (A9), Akku statt Netzteil (A6 (6)).
- Bildschirmfoto im Menü des Spiels: braucht einmal die Erlaubnis von macOS (Einstellungen › Controller). Der Versionstext nennt es nicht.
- Leistungsanzeige im laufenden Spiel (I2, I9): Thomas sieht sie in Schritt 1. Der Versionstext nennt sie nicht.
- „Direkt aufs Display“: Messrunde und Versuch laufen für sich (`TODO.md`).

## Nach 0.4.0

- Der volle erste Start (A5): Engine laden, Steam einrichten, anmelden, die vier Stores, die Tour. Braucht Downloads und Thomas' Anmeldung (Heinzel 26.12.: nicht in der Fernsehrunde,
  sondern wenn Thomas ohnehin am Mac sitzt). Der Ablauf selbst ist seit 0.3.7 derselbe. Neu und nie in einem echten ersten Start gesehen: die Frage nach dem lokalen Netzwerk und die Tour.
- Pakete und Messrunden (B, C, F), D3DMetal 4 gegen 3.0, Shader-Vorbereitung, Overwatch-Speicher, DXMT 0.81.
- VR (D), Ubisoft Connect (H3).
- Battle.net einrichten und Epic in der Suche: beide Schalter bleiben in 0.4.0 aus.
