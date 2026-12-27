# 0.4.0: was noch live zu sehen ist

## Thomas, am Fernseher

Fernsehrunde vom 27.12. ab 20:20, eingespielt 56e4de61, ab 20:54 ddfd3020. Alle sechs Schritte erledigt.

- [x] **1. God of War:** Das Ruckeln am Feuer kam von der Tessellation. Alles „Ultra“, nur sie auf „Niedrig“: 60 statt 7 Bilder. „Leistungsanzeige“ geht im laufenden Spiel sofort an und aus.
- [x] **2. Rundgang mit dem Stick:** in Ordnung.
- [x] **3. Palworld zum ersten Mal:** Steams Lizenz mit dem Touchpad des Controllers bestätigt, ohne Maus. Das Bild kam.
- [x] **4. Konsolenmodus aus:** einwandfrei.
- [x] **5. Eröffnung, Karte im Spiel, Rückkehr zur Startseite:** Eröffnung einwandfrei. Thomas: „Es sieht jetzt alles fertiger aus, viel runder.“
- [x] **6. Schlafen legen und mit der PS-Taste wecken:** klappt.

**Ab Montag, 28.12.:** neue Kabel anstecken, dann vergleichen wir das blasse Bild.

---

Stand 27.12.2026. Bei Thomas steht nur, was seine Augen, Ohren oder Hände braucht, höchstens eine Handy-Seite. Alles Weitere ab hier ist Sache des Coordinators. Was hier fehlt, wartet bis
nach 0.4.0 (`LIVETEST-0.4.md`; in `TODO.md` mit „(ansehen)“ markiert). Fällt ein Schritt durch, wird der Fehler behoben, oder der Satz dazu geht aus `release-notes/v0.4.0.md` heraus.

## Coordinator, aus dem Protokoll dieser Runde

Im Protokoll vom 24.12. abends (54bc4b48, `TODO.md` › Fernsehabend) steht schon: Eröffnung auf dem Fernseher, Start und Ende von God of War und Hogwarts Legacy im ganzen Bild, die Karte im Spiel. Darum
steht davon nur noch die Frage in Schritt 5 oben.

- [x] Zu 1: Der Speicher war es nicht, die Szene war zu teuer, genauer ihre Tessellation (`TODO.md` › „God of War bricht in großen Szenen ein“, mit Messwerten). Die neue Regel für zu langsame Sitzungen griff
      beim nächsten Start: „Slow play: a minute at 6 FPS last time“. Ohne Werte im Profil änderte sie wie vorgesehen nichts.
- [x] Beim Einstecken und zu 4: „a TV is connected, it starts by itself“ steht da, Konsolenmodus aus und wieder an um 21:36, der Fernseher ging auf 1920×1080 und zurück auf 3840×2160. Eine Zeile „sound back to“ gibt es nicht, und
      das stimmt so: Der DENON war schon der Ausgang, als der Modus anging, also hatte Nightforge nichts umgeschaltet. Der Rückweg zu einem anderen Gerät (J3, J5) ist damit nicht live gesehen, nur in den Tests.
- [x] Bei God of War und Palworld: Vorhang bis zum ersten Bild, Fenster 1920×1080 auf 1920×1080, Zeiger weggeräumt. Hogwarts Legacy lief in dieser Runde nicht.
- [x] Zu 3: Start 21:34:08, Lizenz gezeigt :10, beantwortet :14, von Nightforge noch einmal an Steam geschickt :20, Vorhang herunter :27. 60 Bilder im Menü, danach mit Ladepausen (längste knapp 3 s), beendet über das Menü.
      Weg `dxmt -dx11`, weil das Profil ihn nennt, als „worked“ gespeichert. Die Vorhersage `d3dmetal` (R1) in `blind.json` bleibt deshalb offen.

- [x] Zu 1, Leistungsanzeige: „Performance display off in the running game“, dann an und wieder aus, jedes Mal sofort. Gezeigt mit Apples voller Anzeige; das Bild blieb dabei „Direct“.

## Coordinator, ohne Thomas

Sobald die macOS-Frage auf dem Bildschirm beantwortet ist. Spiele starten nur, wenn er den Mac nicht braucht.

- [ ] **Konsolenmodus am MacBook-Bildschirm:** Ein/Aus-Blatt (Taste M, Esc), Einstellungen mit allen vier Bereichen, Spielseite bis unten und zurück, Ruhebild nach
      fünf Minuten. Die Seiten in Fernsehergröße zeichnen `ConsoleRenderTest`, `MenuTextTest` und `TextScaleRenderTest` bei jeder Kette.
- [x] **Spielstarts mit dem fertigen Stand**, je bis eine Minute nach dem Bild: REANIMAL, Wukong Benchmark, Deliver Us Mars, Kingdom Come, Hogwarts
      Legacy, My Time at Sandrock, ABZU, The Forest, Valheim (Mac). REANIMAL und Kingdom Come dabei ohne gespeicherten Weg (H2). Mit 3d9431bb liefen am 24.12.
      abends REANIMAL und Kingdom Come (beide ohne gespeicherten Weg), Wukong, Hogwarts Legacy, Deliver Us Mars, Dead Island 2, OxyRail, God of War und Valheim, alle
      mit gutem Bild. Just Cause 4 nur bis zum Ladebild. Mit 41b38185 am 25.12. nachts
      auch My Time at Sandrock (ohne Vorwissen, 8,4 s bis zum Bild) und Just Cause 4 bis ins Menü (7,3 s), dazu noch einmal God of War, Hogwarts Legacy,
      Wukong, Kingdom Come und Deliver Us Mars. ABZU und The Forest sind nicht installiert.
      **Mit `f3719e7b`, dem Kandidaten für `main`, am 27.12. 23:16 bis 23:27** am MacBook-Display (Spieletest, je 60 s mit Bild): sieben von sieben mit Bild auf dem ersten Weg,
      Fenster 1512×982 auf 1512×982, kein Absturz. Bild nach: REANIMAL 7 s, Deliver Us Mars 7 s, Sandrock 7 s, Kingdom Come 15 s, Hydroneer 16 s, Wukong 18 s, Hogwarts Legacy
      25 s. Im Mittel 57 bis 60 FPS, Hogwarts 53 (tiefste zehn Sekunden 40, langsamstes Bild 950 ms, Vorspann und Laden; am 24. und 25.12. lag es dort bei 46 bis 52).
      Die Spielstände der drei Epic-Spiele sind danach dieselben. **Valheim hat der Test ausgelassen:** Für das Spiel fehlt noch der Vermerk, in welchem Benutzerordner zuletzt
      gesucht wurde, der nächste Mac-Start sieht deshalb einmal nach alten Spielständen am früheren Platz (`SaveTransfer.lookedElsewhere`), und solche Starts lässt der Test aus.
      Zuletzt gezeigt am 24.12. (27 s bis zum Bild). Bleibt für einen normalen Start durch Thomas.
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
