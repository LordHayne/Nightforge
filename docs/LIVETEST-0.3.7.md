# Live-Sitzung zu 0.3.7 (Stand 7.12.2026)

Alles, was auf eine Runde am Mac wartet. Oben die Pflicht vor dem Release (rund 40 Minuten), darunter der Rest nach
Nutzen. Zeiten sind Schätzungen.

## Vorher bereitlegen

- [ ] Netzteil, Bildschirm entsperrt, Laufwerk „Games“ eingehängt.
- [ ] Controller (DualSense) geladen, Maus oder Trackpad.
- [ ] Für den dritten Wukong-Lauf: „Game Porting Toolkit 4.0 beta 3“ als .dmg von Apple in „Downloads“ (Apple-Konto,
  <https://developer.apple.com/download/all/?q=game%20porting%20toolkit>). Noch ist keine 4er-Fassung importiert.

Protokoll für alle Punkte: `~/Library/Application Support/Nightforge/Logs/wine.log`.

## Pflicht

**Gelaufen am 8.12.2026, 13:24 bis 14:30, mit dem Kandidaten 40d9b46b.** Alle vier Punkte sind gesehen.

| Punkt | Ergebnis |
|---|---|
| GTFO, langer Lauf | DXMT, Bild nach 12 s, 4 min gespielt; der nächste Start nennt den Weg „it has worked on this Mac“ |
| GTFO, kurzes Ende | nach 29 s über das Spielmenü beendet: „once: its proven way stays“ (ein Lauf davor endete über das Overlay und zählt nicht) |
| Frostpunk | kein Hinweis; erster Start +1,3 MB Übersetzungen, zweiter Start nichts mehr |
| Wukong Lauf 1, 3.0 | Absturz um 13:46:50, 125 s nach dem Start, `EXCEPTION_ILLEGAL_INSTRUCTION` |
| Wukong Lauf 2, 3.0 | Ø 60, max 84, min 11, unteres Fünftel 57 |
| Wukong Lauf 3, 4.0b3 | Ø 60, max 70, min 44, unteres Fünftel 57; Bild nach 74 s, weil 4.0b3 seinen eigenen Cache aufbaut |
| Wukong Lauf 4, 3.0 | Ø 59, max 70, min 12, unteres Fünftel 58; `version.bin` vom 29.11. unverändert |

In allen Läufen 1512×982, alles „Niedrig“, FSR 73, Sperre 60 FPS. Der Cache von 3.0 blieb über den Wechsel zu 4.0b3 und
zurück liegen (`stage_cache.bin` 72,5 → 73,1 MB, nie von vorn). Die Entscheidung zu Wukongs Profil und was sonst offen
blieb, steht in [TODO.md](TODO.md) unter „Live-Runde 8.12.“.

### 1. Kandidat einspielen (5 min)

- [x] Im Worktree von `claude/kandidat-037` (40d9b46b): `env -u SDKROOT ./build.sh --install`.
- [x] **Sehen:** Nightforge öffnet aus `~/Applications`, Steam startet einmal neu (neue Steam-Einstellungen) und meldet
  sich ohne Rückfrage an.

Der Kandidat ersetzt den bisherigen Testbau samt dessen 0.4-Teilen (D3DMetal 4 je Spiel, Startoption, Blitzer).

### 2. GTFO und die Startregel (8 min)

- [x] GTFO starten, mindestens 2 Minuten im Spiel bleiben, beenden. **Sehen:** Bild kommt, `wine.log` nennt
  „Start of GTFO: dxmt“.
- [x] GTFO noch einmal starten und innerhalb von 60 s nach dem ersten Bild **über das Spielmenü** beenden (nicht über
  Nightforges Overlay). **Sehen:** „GTFO ended … s after its picture, not quit through Nightforge – once: its proven way
  stays“.

Die Reihenfolge zählt: Ohne den langen ersten Lauf wäre der Weg noch nicht bestätigt, und der nächste Start nähme gleich
den nächsten.

### 3. Shader-Cache mit DXMT (5 min)

- [x] „Spiel 2“ aus [LIVETEST-SHADER-CACHE.md](LIVETEST-SHADER-CACHE.md) (Frostpunk, zweimal). **Sehen:** beim zweiten
  Start kein „Shader werden vorbereitet“, die Dateien wachsen kaum.

### 4. Vier Wukong-Läufe (22 min)

Vor Lauf 1 und nach jedem Lauf den `stat`-Befehl aus „Spiel 1“ in [LIVETEST-SHADER-CACHE.md](LIVETEST-SHADER-CACHE.md)
ausführen. Gewechselt wird unter Einstellungen › Grafik › DirectX 12 › „Ändern …“.

- [x] **Lauf 1, 3.0.** Vor „Spielen“ im Terminal `top -l 30 -s 2 -o cpu -n 10 -stats pid,command,cpu,time > ~/f4b-top.txt`
  starten (Probe F4b in [TODO.md](TODO.md): wer rechnet, während Steam neu startet). **Sehen:** `d3dm` ist ein Link auf
  `nightforge-d3dm/3.0`, der Benchmark läuft durch.
- [x] **Lauf 2, 3.0.** **Sehen:** kein Shader-Hinweis, `version.bin` unverändert, flüssiger Einstieg.
- [x] **Lauf 3, 4.0b3** (die .dmg importieren). **Sehen:** Benchmark läuft; Ø FPS neben die 3.0-Läufe schreiben.
- [x] **Lauf 4, wieder 3.0.** **Sehen:** die 3.0-Shader sind noch da (kein Hinweis, gleiche Werte bei `stat`).
- [ ] Stürzt ein 3.0-Lauf ab: Uhrzeit notieren, die Absturzdateien nicht löschen.
- [ ] **Entscheiden:** Soll Wukongs Profil fest auf D3DMetal 4?

## Wenn Zeit ist

### Am selben Kandidaten

- [ ] Rest aus [LIVETEST-SHADER-CACHE.md](LIVETEST-SHADER-CACHE.md): DXVK-Cache am neuen Ort und „Hinweis ohne Eintrag“
  (8 min). **Sehen:** `.dxvk-cache` unter `~/Library/Caches/Nightforge/dxvk`, kein Hinweis trotz gelöschtem Eintrag.

### D3DMetal 4 gegen 3.0, je Spiel (40 min)

Eigener Testbau von `claude/d3dmetal4-messen-04`. Ablauf: „Messliste“ in `docs/ENTWURF-D3DMETAL4.md` auf diesem Zweig.

- [ ] Wukong-Benchmark, Hogwarts Legacy und Control je einmal mit 3.0 und 4.0b3. **Sehen:** Ø FPS, Ruckler, steht das
  Bild nach dem Vorhang; hält die Sperre bei 60 auch unter 4.0b3?

### Shader-Tempo, kalt und warm (45 min)

Braucht vorher ein Grafik-Paket mit beiden DXMT-Patches (Push und `graphics.yml`, oder Apples Metal-Toolchain für den
Bau hier) und einen Testbau von `claude/shader-tempo-04`. Ablauf: „Messanleitung“ in `docs/ENTWURF-SHADER.md` dort.

- [ ] ABZU und ein zweites DXMT-Spiel, Runden A bis D. **Sehen:** auf dem Vorhang „… von … Shadern“, danach je Runde die
  Zeile „Shader log of …“; in D deutlich weniger Haken als in B.

### Ton nach Kopfhörerwechsel (10 min)

Erst möglich, wenn das `enginefix`-Paket mit den neuen Patches veröffentlicht und eingetragen ist (Push, `enginefix.yml`,
Merge, Komponentenliste signieren).

- [ ] In einem D3DMetal- und einem DXMT-Spiel Kopfhörer oder AirPods verbinden und wieder trennen. **Sehen (hören):**
  Der Spielton wandert beide Male mit, ohne Neustart.
- [ ] Danach Steam beenden. **Sehen:** In der Aktivitätsanzeige bleibt kein Wine-Prozess mit voller Last.
- [ ] Nightforge beenden, während ein Spiel läuft, und wieder öffnen. **Sehen:** Zu dem Spiel steht kein „startet
  nicht?“: Ohne wineserver endet ein Prozess jetzt mit Fehlercode 1, und das darf nicht als misslungener Start zählen.

### Die fertigen 0.4-Zweige

Sie brauchen einen eigenen Testbau. Probeweise zusammengeführt (nicht gebaut): `startoption-zeile-04`,
`overlay-glasblatt-04`, `powermenue-04`, `macos-fragen-04` und `blitzer-04` gehen konfliktfrei auf den Kandidaten,
`konsolenstart-04` braucht dazu eine Auflösung in `docs/TODO.md`.

- [ ] **Startoption** (5 min): auf der Spielseite des Wukong-Benchmarks `-saferender` wählen, starten. **Sehen:** keine
  Frage von Steam, der Benchmark läuft mit der Option.
- [ ] **Blitzer** (5 min): ein Steam-Spiel nur mit dem Pad starten, Wukong normal beenden. **Sehen:** kein Mauszeiger auf
  dem Vorhang; das Dock-Symbol ist etwa 10 s nach dem letzten Fenster weg („no window left for 10 s“).
- [ ] **Großes Overlay** (15 min): Punkte (a) bis (f) im Eintrag „Gebaut, Glasblatt-Leiste“ der TODO dieses Zweigs:
  Aussehen und Fernseher, Kosten über Overwatch, Lautstärke, Bildrate, Foto, Download-Karte.
- [ ] **Power-Menü** (10 min): `docs/probes/power-menu/run.sh home 300`, dann die Home-Taste kurz und lang mit
  Nightforge, Finder und einem Spiel vorne. **Sehen:** was die Probe je Druck meldet. Dazu die Variante aus dem Board
  wählen.
- [ ] **Fragen von macOS** (15 min, neues Benutzerkonto): Abschnitt 5 in `docs/ENTWURF-MACOS-FRAGEN.md`. **Sehen:** die
  Frage zum lokalen Netzwerk kommt bei der Einrichtung, nicht mitten im Start. Dazu die Texte A bis C wählen.
- [ ] **Konsolenstart** (20 min, ab- und anmelden, ein Neustart): Abschnitt 8 in `docs/ENTWURF-KONSOLENSTART.md`.
  **Sehen:** nach der Anmeldung Nightforge im Vollbild vorne; wie lange ist der Schreibtisch zu sehen?
