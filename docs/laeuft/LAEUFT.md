# Läuft unter Nightforge

Erzeugt von `scripts/laeuft-liste.py` aus Nightforges eigenen Aufzeichnungen (Start-Evidenz und Spieletest) – nicht von Hand ändern. Was die Stufen bedeuten, unter welchen Bedingungen gemessen wird und was die Zahlen nicht aussagen: [LAEUFT-LISTE.md](../LAEUFT-LISTE.md). Maschinenlesbar: [laeuft.json](laeuft.json).

Stand der Daten: 30.12.2026 (Tage in UTC). Quellen: 631 Einträge der Start-Evidenz, 236 Spieletest-Läufe, 6 Spielsitzungen aus dem Protokoll, 23 Einträge aus der früheren Liste.

**Ein Leistungswert ist nur, was beim Spielen gemessen wurde** (Spalte „Im Spiel gemessen“: ohne die ersten 5 min und die letzte Minute einer Sitzung, mindestens 10 min). Der Spieletest sieht die ersten Minuten eines Spiels – Vorspann, Menü, Laden: Sein Wert belegt den Start und sagt nichts über die Leistung im Spiel.

## Apple M5 Pro · macOS 27.2

Aktueller Build: Nightforge 0.3.7 (gebaut 12.12.2026 22:52 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · dxvk-macos@1.10.3-20230507 · enginefix@4.7.3-4 · gamepad@4.7.3-15 · graphics@11.18-dxmt0.80-17 · moltenvk@1.4.2, gesehen seit dem 12.12.2026. Messwerte stehen mit dem Build, auf dem sie gemessen sind, und bleiben, wenn ein neuerer läuft; die Spalte „Aktueller Build“ sagt, was der jüngste von dem Spiel gesehen hat.

### Läuft (9)

Der Weg ist bestätigt: Das Spiel hat gemessene Frames gezeichnet oder lief 180 s mit Bild.

| Spiel | Laden | Fassung | Weg | Beleg | Im Spiel gemessen | Spieletest | Bild nach | Frame-Limit | In den ersten Minuten | Langsamster Frame | Größe | Messung | Aktueller Build | Hinweis |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Black Myth: Wukong Benchmark Tool | Steam | Windows | d3dmetal | bestätigt 21.11.2026, 4. Start · Nightforge 0.3.3 (gebaut 21.11.2026 22:08 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | mit Profil |
| Dead Island 2 | Epic Games | Windows | d3dmetal | bestätigt vor dem 12.12.2026 (vor der Aufzeichnung) · Nightforge 0.3.7 (gebaut 12.12.2026 22:52 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | Bild 12.12.2026 (Evidenz) | – |
| Deliver Us Mars | Epic Games | Windows | d3dmetal | bestätigt 12.12.2026, 1. Start · Nightforge 0.3.7 (gebaut 12.12.2026 22:52 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | Bild 12.12.2026 (Evidenz) | – |
| Frostpunk | Epic Games | Windows | dxmt | bestätigt 23.11.2026, 1. Start · Nightforge 0.3.4 (gebaut 23.11.2026 12:28 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | – |
| GTFO | Steam | Windows | dxmt | bestätigt 8.12.2026, 2. Start, 2 Wege · Nightforge 0.3.6 (gebaut 7.12.2026 20:44 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | mit Profil |
| Gunman Contracts - Stand Alone | Steam | Windows | dxmt -force-d3d11 | bestätigt 6.12.2026, 1. Start · Nightforge 0.3.6 (gebaut 1.12.2026 17:07 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | – |
| Just Cause 4 | Epic Games | Windows | dxmt | bestätigt 12.12.2026, 1. Start · Nightforge 0.3.7 (gebaut 12.12.2026 22:52 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | Bild 12.12.2026 (Evidenz) | – |
| Overwatch® | Steam | Windows | dxmt | bestätigt 21.11.2026, 1. Start · Nightforge 0.3.4 (gebaut 21.11.2026 23:03 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | mit Profil |
| OxyRail | Steam | Windows | dxmt | bestätigt 21.11.2026, 1. Start · Nightforge 0.3.3 (gebaut 21.11.2026 22:08 UTC) · winecx@4.7.3 | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | Bild 12.12.2026 (Evidenz) | mit Profil |

### Startet (2)

Ein Bild kam, der Weg ist aber nicht (oder nicht mehr) bestätigt. Für Mac-Fassungen zeichnet Nightforge keine Bestätigung auf: Sie stehen höchstens hier.

| Spiel | Laden | Fassung | Weg | Beleg | Im Spiel gemessen | Spieletest | Bild nach | Frame-Limit | In den ersten Minuten | Langsamster Frame | Größe | Messung | Aktueller Build | Hinweis |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Counter-Strike 2 | Steam | Windows | d3dmetal | Bild beim Start 12.12.2026 (Evidenz) | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | – |
| Dishonored - Definitive Edition | Epic Games | Windows | wined3d | Bild beim Start 12.12.2026 (Evidenz) | noch nicht | – | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | nicht gemessen | – | noch nichts | – |

### Versucht, startet bisher nicht (1)

Gehört nicht zur Liste: Das Spiel hatte seine Chance, aber es kam kein Bild, oder es stürzte binnen 30 s nach dem ersten ab.

| Spiel | Laden | Fassung | Letzter Weg | Stand |
|---|---|---|---|---|
| Far Cry® 3 | Steam | Windows | dxvk | 3 Starts aufgezeichnet, kein Bild bestätigt |

### Ohne Ergebnis (1)

Gestartet, aber der Start sagt nichts über das Spiel: Er hing an einer Frage oder einem fremden Fenster, oder jemand beendete ihn vor dem Bild. Kein Beleg für und keiner gegen das Spiel.

| Spiel | Laden | Fassung | Starts | Zuletzt |
|---|---|---|---|---|
| Batman: Arkham Asylum GOTY Edition | Steam | Windows | 2 | 12.12.2026: vor dem ersten Bild vom Spieler beendet |

## Apple M5 Pro · macOS 27.3

Aktueller Build: Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · dxvk-macos@1.10.3-20230507 · enginefix@4.7.3-20 · gamepad@4.7.3-38 · graphics@11.18-dxmt0.80-23 · moltenvk@1.4.2, gesehen seit dem 30.12.2026. Messwerte stehen mit dem Build, auf dem sie gemessen sind, und bleiben, wenn ein neuerer läuft; die Spalte „Aktueller Build“ sagt, was der jüngste von dem Spiel gesehen hat.

### Läuft (18)

Der Weg ist bestätigt: Das Spiel hat gemessene Frames gezeichnet oder lief 180 s mit Bild.

| Spiel | Laden | Fassung | Weg | Beleg | Im Spiel gemessen | Spieletest | Bild nach | Frame-Limit | In den ersten Minuten | Langsamster Frame | Größe | Messung | Aktueller Build | Hinweis |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Alan Wake | Epic Games | Windows | wined3d | bestätigt 30.12.2026, 4. Start · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 4 von 4 | 7 s | keins | nicht gemessen (WineD3D meldet keine ohne Wines fps-Kanal) | nicht gemessen | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |
| Black Myth: Wukong Benchmark Tool | Steam | Windows | d3dmetal | bestätigt vor dem 21.12.2026 (vor der Aufzeichnung) · Nightforge 0.3.7 (gebaut 20.12.2026 19:04 UTC) · winecx@4.7.3 | noch nicht | Bild in 27 von 27 | 18 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 59, tiefste Periode 56, 1-%-Tief 60, über 55 s | üblich 17 ms, schlimmster 604 ms | Fenster 1512×982 Punkte | 27.12.2026 · Nightforge 0.4.0 (gebaut 27.12.2026 21:28 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 60 s | noch nichts | mit Profil |
| Deliver Us Mars | Epic Games | Windows | d3dmetal | bestätigt vor dem 21.12.2026 (vor der Aufzeichnung) · Nightforge 0.3.7 (gebaut 20.12.2026 19:04 UTC) · winecx@4.7.3 | noch nicht | Bild in 11 von 12 | 7 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 55, tiefste Periode 49, über 30 s | üblich 472 ms, schlimmster 1525 ms | Fenster 1512×982 Punkte | 24.12.2026 · Nightforge 0.3.7 (gebaut 24.12.2026 18:40 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 30 s | noch nichts | – |
| Dishonored - Definitive Edition | Epic Games | Windows | wined3d | bestätigt 30.12.2026, 3. Start · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 3 von 3 | 12 s | keins | nicht gemessen (WineD3D meldet keine ohne Wines fps-Kanal) | nicht gemessen | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |
| Ghostrunner | Epic Games | Windows | d3dmetal | bestätigt 30.12.2026, 1. Start · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 1 von 1 | 10 s | keins möglich (verlangt: 60 FPS) | starr, kein Leistungswert: Ø 60, tiefste Periode 57, 1-%-Tief 60, über 200 s | üblich 17 ms, schlimmster 378 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | Bedingungen der ersten Minuten unvollständig: starrer Wert (Film oder Sperre des Spiels) |
| God of War Ragnarök | Steam | Windows | d3dmetal | bestätigt 23.12.2026, 1. Start · Nightforge 0.3.7 (gebaut 23.12.2026 20:50 UTC) · winecx@4.7.3 | noch nicht | Bild in 48 von 48 | 22 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 63, tiefste Periode 59, über 40 s | üblich 39 ms, schlimmster 377 ms | Fenster 1920×1080 Punkte | 24.12.2026 · Nightforge 0.3.7 (gebaut 24.12.2026 19:47 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 40 s | noch nichts | – |
| Gunman Contracts - Stand Alone | Steam | Windows | dxmt -force-d3d11 | bestätigt vor dem 24.12.2026 (vor der Aufzeichnung) · Nightforge 0.3.7 (gebaut 24.12.2026 04:36 UTC) · winecx@4.7.3 | noch nicht | Bild in 3 von 3 | 35 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 54, 1-%-Tief 60, über 199 s | üblich 17 ms, schlimmster 600 ms | 1512×982@120 (Modus des Spiels) | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |
| Hogwarts Legacy | Epic Games | Windows | d3dmetal | bestätigt vor dem 24.12.2026 (vor der Aufzeichnung) · Nightforge 0.3.7 (gebaut 24.12.2026 00:50 UTC) · winecx@4.7.3 | noch nicht | Bild in 31 von 32 | 26 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 52, tiefste Periode 25, über 112 s | üblich 17 ms, schlimmster 5359 ms | Fenster 1512×982 Punkte | 25.12.2026 · Nightforge 0.4.0 (gebaut 25.12.2026 03:30 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 120 s | noch nichts | – |
| Hydroneer | Steam | Windows | d3dmetal | bestätigt vor dem 28.12.2026 (vor der Aufzeichnung) · Nightforge 0.4.0 (gebaut 28.12.2026 02:12 UTC) · winecx@4.7.3 | noch nicht | Bild in 12 von 12 | 7 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 57, tiefste Periode 40, über 60 s | üblich 18 ms, schlimmster 3388 ms | Fenster 1512×982 Punkte | 24.12.2026 · Nightforge 0.3.7 (gebaut 24.12.2026 13:34 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 60 s | noch nichts | – |
| Just Cause 4 | Epic Games | Windows | dxmt | bestätigt vor dem 24.12.2026 (vor der Aufzeichnung) · Nightforge 0.3.7 (gebaut 24.12.2026 04:36 UTC) · winecx@4.7.3 | noch nicht | Bild in 6 von 6 | 7 s | 60 FPS | hält das Limit: Ø 57, tiefste Periode 26, 1-%-Tief 30, über 196 s | üblich 17 ms, schlimmster 867 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Spieletest) | – |
| METAL GEAR SOLID V: THE PHANTOM PAIN | Steam | Windows | dxmt | bestätigt 24.12.2026, 2. Start · Nightforge 0.3.7 (gebaut 24.12.2026 04:36 UTC) · winecx@4.7.3 | noch nicht | Bild in 5 von 5 | 19 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 58, 1-%-Tief 48, über 202 s | üblich 25 ms, schlimmster 108 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |
| My Time at Sandrock | Epic Games | Windows | dxmt | bestätigt 21.12.2026, 5. Start, 3 Wege · Nightforge 0.3.7 (gebaut 21.12.2026 13:31 UTC) · winecx@4.7.3 | noch nicht | Bild in 11 von 11 | 6 s | 60 FPS | hält das Limit: Ø 59, tiefste Periode 52, 1-%-Tief 48, über 200 s | üblich 21 ms, schlimmster 442 ms | 1512×982@120 (Modus des Spiels) | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |
| OxyRail | Steam | Windows | dxmt | bestätigt 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 8 von 8 | 16 s | 60 FPS | hält das Limit: Ø 59, tiefste Periode 50, 1-%-Tief 40, über 199 s | üblich 25 ms, schlimmster 859 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Spieletest) | mit Profil |
| Palworld | Steam | Windows | dxmt -dx11 | bestätigt 27.12.2026, 1. Start · Nightforge 0.4.0 (gebaut 27.12.2026 19:54 UTC) · winecx@4.7.3 | noch nicht | Bild in 3 von 3 | 22 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 55, 1-%-Tief 60, über 200 s | üblich 17 ms, schlimmster 308 ms | nicht gemessen | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | mit Profil; Bedingungen der ersten Minuten unvollständig: Größe nicht aufgezeichnet |
| REANIMAL | Steam | Windows | dxmt -dx11 | bestätigt 21.12.2026, 3. Start, 2 Wege · Nightforge 0.3.7 (gebaut 20.12.2026 19:04 UTC) · winecx@4.7.3 | noch nicht | Bild in 20 von 21 | 18 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 57, 1-%-Tief 60, über 201 s | üblich 17 ms, schlimmster 188 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Spieletest) | mit Profil; einmal gleich nach dem ersten Bild abgestürzt |
| Shadow Tactics Blades of the Shogun | Epic Games | Windows | dxmt | bestätigt 30.12.2026, 1. Start · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 1 von 1 | 14 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 55, 1-%-Tief 60, über 202 s | üblich 17 ms, schlimmster 492 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |
| Sonic Mania | Epic Games | Windows | wined3d | bestätigt 30.12.2026, 1. Start · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 1 von 1 | 5 s | keins | nicht gemessen (WineD3D meldet keine ohne Wines fps-Kanal) | nicht gemessen | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Spieletest) | mit Profil |
| The Stanley Parable | Epic Games | Windows | wined3d | bestätigt 30.12.2026, 1. Start · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 | noch nicht | Bild in 1 von 1 | 10 s | keins | nicht gemessen (WineD3D meldet keine ohne Wines fps-Kanal) | nicht gemessen | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Evidenz) | – |

### Startet (4)

Ein Bild kam, der Weg ist aber nicht (oder nicht mehr) bestätigt. Für Mac-Fassungen zeichnet Nightforge keine Bestätigung auf: Sie stehen höchstens hier.

| Spiel | Laden | Fassung | Weg | Beleg | Im Spiel gemessen | Spieletest | Bild nach | Frame-Limit | In den ersten Minuten | Langsamster Frame | Größe | Messung | Aktueller Build | Hinweis |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Dead Island 2 | Epic Games | Windows | dxmt -dx11 | Bild im Spieletest 30.12.2026 | noch nicht | Bild in 7 von 8 | 8 s | keins | frei: Ø 64, tiefste Periode 60, 1-%-Tief 48, über 200 s | üblich 25 ms, schlimmster 842 ms | Fenster 1512×982 Punkte | 30.12.2026 · Nightforge 0.4.0 (gebaut 29.12.2026 22:43 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-23 · 200 s | Bild 30.12.2026 (Spieletest) | einmal gleich nach dem ersten Bild abgestürzt |
| Kingdom Come Deliverance | Epic Games | Windows | dxmt | Bild beim Start 27.12.2026 (Evidenz) | noch nicht | Bild in 20 von 20 | 15 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 60, 1-%-Tief 60, über 61 s | üblich 17 ms, schlimmster 49 ms | 1512×982@120 (Modus des Spiels) | 27.12.2026 · Nightforge 0.4.0 (gebaut 27.12.2026 21:28 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 60 s | noch nichts | dxmt war bestätigt, seit 27.12.2026 nicht mehr |
| Marvel's Guardians of the Galaxy | Epic Games | Windows | d3dmetal | Bild beim Start 23.12.2026 (Evidenz) | noch nicht | Bild in 1 von 3 | 38 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 30, tiefste Periode 30, über 20 s | üblich 52 ms, schlimmster 197 ms | Fenster 1512×982 Punkte | 23.12.2026 · Nightforge 0.3.7 (gebaut 23.12.2026 07:45 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 20 s | noch nichts | – |
| Valheim | Steam | Mac | mac | Bild im Spieletest 24.12.2026 | noch nicht | Bild in 3 von 3 | 27 s | nicht gemessen | nicht gemessen (Mac-Fassung meldet keine) | nicht gemessen | Fenster 1512×949 Punkte | 24.12.2026 · Nightforge 0.3.7 (gebaut 24.12.2026 17:27 UTC) · 60 s | noch nichts | – |

### Versucht, startet bisher nicht (1)

Gehört nicht zur Liste: Das Spiel hatte seine Chance, aber es kam kein Bild, oder es stürzte binnen 30 s nach dem ersten ab.

| Spiel | Laden | Fassung | Letzter Weg | Stand |
|---|---|---|---|---|
| SOMA | Epic Games | Windows | dxmt | Spieletest 30.12.2026: stürzte binnen 10 s nach dem ersten Bild ab; 1 Start aufgezeichnet |

### Ohne Ergebnis (5)

Gestartet, aber der Start sagt nichts über das Spiel: Er hing an einer Frage oder einem fremden Fenster, oder jemand beendete ihn vor dem Bild. Kein Beleg für und keiner gegen das Spiel.

| Spiel | Laden | Fassung | Starts | Zuletzt |
|---|---|---|---|---|
| ASTRONEER | Steam | Windows | 1 | 22.12.2026: wartete auf eine Antwort (Anmeldung, Lizenz oder eine Frage) |
| Batman: Arkham Asylum GOTY Edition | Steam | Windows | 2 | 24.12.2026: wartete auf einen Klick in einem Fenster vor dem Spiel |
| Dying Light | Steam | Mac | 2 | 24.12.2026: wartete auf einen Klick in einem Fenster vor dem Spiel |
| Far Cry® 3 | Steam | Windows | 1 | 21.12.2026: sein Launcher öffnete das Spiel nicht |
| It Takes Two | Steam | Windows | 1 | 22.12.2026: wartete auf eine Antwort (Anmeldung, Lizenz oder eine Frage) |

## Apple M5 · macOS 27.0

Alle Einträge stammen aus der früheren Liste mit Daten bis zum 15.11.2026: Die Aufzeichnungen dazu gibt es auf dem Mac, der diese Liste gebaut hat, nicht. Sie stehen hier, wie sie damals belegt waren.

Jüngster Build auf diesem Mac: Nightforge 0.3.2 (gebaut 15.11.2026 19:32 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · dxvk-macos@1.10.3-20230507 · enginefix@4.7.3-4 · gamepad@4.7.3-15 · graphics@11.18-dxmt0.80-17 · moltenvk@1.4.2, gesehen seit dem 15.11.2026. Messwerte stehen mit dem Build, auf dem sie gemessen sind, und bleiben, wenn ein neuerer läuft; die Spalte „Aktueller Build“ sagt, was der jüngste von dem Spiel gesehen hat.

### Läuft (18)

Der Weg ist bestätigt: Das Spiel hat gemessene Frames gezeichnet oder lief 180 s mit Bild.

| Spiel | Laden | Fassung | Weg | Beleg | Im Spiel gemessen | Spieletest | Bild nach | Frame-Limit | In den ersten Minuten | Langsamster Frame | Größe | Messung | Aktueller Build | Hinweis |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ABZU | Epic Games | Windows | dxmt -dx11 | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht: zu kurz gespielt (0 min, nötig 16 min) (9.11.2026, dxmt -dx11) | Bild in 11 von 14 | 36 s | 60 FPS | erreicht das Limit nicht: Ø 56, tiefste Periode 52, 1-%-Tief 40, über 40 s | üblich 17 ms, schlimmster 662 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 23:19 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 40 s | Bild 15.11.2026 (Spieletest) | – |
| Alan Wake | Epic Games | Windows | wined3d | bestätigt 11.11.2026, 2. Start, 2 Wege · winecx@4.7.3 | noch nicht | Bild in 3 von 6 | 13 s | keins | frei: Ø 210, tiefste Periode 160 (Wines fps-Kanal), über 192 s | gibt Wines fps-Kanal nicht her | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | – |
| Batman: Arkham Asylum GOTY Edition | Steam | Windows | wined3d | bestätigt 14.11.2026, 1. Start · winecx@4.7.3 | noch nicht | Bild in 3 von 3 | 156 s | keins | frei: Ø 48, tiefste Periode 28 (Wines fps-Kanal), über 192 s | gibt Wines fps-Kanal nicht her | Fenster 1800×1125 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Spieletest) | – |
| Black Myth: Wukong Benchmark Tool | Steam | Windows | d3dmetal | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 4 von 7 | 76 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 201, tiefste Periode 185, 1-%-Tief 160, über 183 s | üblich 14 ms, schlimmster 654 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | mit Profil |
| Control | Epic Games | Windows | d3dmetal | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 7 von 7 | 8 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 113, tiefste Periode 30, 1-%-Tief 30, über 189 s | üblich 8 ms, schlimmster 233 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | mit Profil |
| Dishonored - Definitive Edition | Epic Games | Windows | wined3d | bestätigt 11.11.2026, 3. Start · winecx@4.7.3 | noch nicht | Bild in 5 von 5 | 20 s | keins | frei: Ø 105, tiefste Periode 28 (Wines fps-Kanal), über 194 s | gibt Wines fps-Kanal nicht her | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | – |
| Frostpunk | Epic Games | Windows | dxmt | bestätigt 14.11.2026, 1. Start · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 | noch nicht | Bild in 2 von 2 | 16 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 59, 1-%-Tief 60, über 186 s | üblich 17 ms, schlimmster 116 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | kein Bild 15.11.2026 (Evidenz) | – |
| Hogwarts Legacy | Epic Games | Windows | d3dmetal | bestätigt 9.11.2026, 1. Start · winecx@4.7.3 | noch nicht | Bild in 3 von 4 | 89 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 102, tiefste Periode 38, 1-%-Tief 40, über 187 s | üblich 17 ms, schlimmster 983 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | – |
| It Takes Two | Steam | Windows | d3dmetal | bestätigt 10.11.2026, 6. Start, 3 Wege · winecx@4.7.3 | noch nicht | Bild in 7 von 9 | 62 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 225, tiefste Periode 68, 1-%-Tief 64, über 39 s | üblich 76 ms, schlimmster 138 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 23:37 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 40 s | Bild 15.11.2026 (Spieletest) | mit Profil |
| Just Cause 4 | Epic Games | Windows | dxmt | bestätigt 9.11.2026, 1. Start · winecx@4.7.3 | noch nicht | Bild in 4 von 4 | 7 s | 60 FPS | hält das Limit: Ø 57, tiefste Periode 25, 1-%-Tief 30, über 184 s | üblich 21 ms, schlimmster 912 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Spieletest) | – |
| Left 4 Dead 2 | Steam | Windows | wined3d | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 5 von 5 | 15 s | keins | starr, kein Leistungswert: Ø 24, tiefste Periode 23 (Wines fps-Kanal), über 186 s | gibt Wines fps-Kanal nicht her | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | Bedingungen der ersten Minuten unvollständig: starrer Wert (Film oder Sperre des Spiels) |
| Mafia II (Classic) | GOG | Windows | wined3d | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 9 von 9 | 21 s | keins | frei: Ø 120, tiefste Periode 112 (Wines fps-Kanal), über 193 s | gibt Wines fps-Kanal nicht her | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | mit Profil |
| Marvel's Guardians of the Galaxy | Epic Games | Windows | d3dmetal | bestätigt 14.11.2026, 7. Start, 3 Wege · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 | noch nicht | Bild in 3 von 4 | 31 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 50, tiefste Periode 29, 1-%-Tief 27, über 191 s | üblich 22 ms, schlimmster 617 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 190 s | Bild 15.11.2026 (Evidenz) | – |
| METAL GEAR SOLID V: THE PHANTOM PAIN | Steam | Windows | dxmt | bestätigt 11.11.2026, 7. Start, 2 Wege · winecx@4.7.3 | noch nicht | Bild in 4 von 10 | 50 s | 60 FPS | hält das Limit: Ø 59, tiefste Periode 58, 1-%-Tief 40, über 41 s | üblich 38 ms, schlimmster 125 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 23:19 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 40 s | Bild 15.11.2026 (Spieletest) | – |
| Overwatch® | Steam | Windows | dxmt | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht: zu kurz gespielt (4 min, nötig 16 min) (7.11.2026, dxmt) | Bild in 9 von 20 | 98 s | 40 FPS | hält das Limit: Ø 40, tiefste Periode 39, 1-%-Tief 40, über 30 s | üblich 38 ms, schlimmster 104 ms | Fenster 1512×982 Punkte | 15.11.2026 · Nightforge 0.3.2 (gebaut 15.11.2026 14:05 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 30 s | Bild 15.11.2026 (Spieletest) | mit Profil |
| OxyRail | Steam | Windows | dxvk | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 5 von 5 | 10 s | 60 FPS | hält das Limit: Ø 58, tiefste Periode 53, 1-%-Tief 38, über 38 s | üblich 27 ms, schlimmster 583 ms | Fenster 1512×982 Punkte | 15.11.2026 · Nightforge 0.3.2 (gebaut 15.11.2026 19:32 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 40 s | Bild 15.11.2026 (Spieletest) | mit Profil; auf Akku oder im Stromsparmodus gemessen; Bedingungen der ersten Minuten unvollständig: auf Akku |
| REANIMAL | Steam | Windows | dxmt -dx11 | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 3 von 3 | 41 s | 60 FPS | hält das Limit: Ø 59, tiefste Periode 57, 1-%-Tief 60, über 41 s | üblich 17 ms, schlimmster 233 ms | Fenster 1512×982 Punkte | 15.11.2026 · Nightforge 0.3.2 (gebaut 15.11.2026 19:32 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 40 s | Bild 15.11.2026 (Spieletest) | auf Akku oder im Stromsparmodus gemessen; Bedingungen der ersten Minuten unvollständig: auf Akku |
| The Forest | Steam | Windows | dxvk | bestätigt vor dem 9.11.2026 (vor der Aufzeichnung) · winecx@4.7.3 | noch nicht | Bild in 5 von 7 | 62 s | 60 FPS | hält das Limit: Ø 60, tiefste Periode 55, 1-%-Tief 60, über 187 s | üblich 17 ms, schlimmster 662 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 18:40 UTC) · winecx@4.7.3 · graphics@11.18-dxmt0.80-17 · 190 s | noch nichts | – |

### Startet (5)

Ein Bild kam, der Weg ist aber nicht (oder nicht mehr) bestätigt. Für Mac-Fassungen zeichnet Nightforge keine Bestätigung auf: Sie stehen höchstens hier.

| Spiel | Laden | Fassung | Weg | Beleg | Im Spiel gemessen | Spieletest | Bild nach | Frame-Limit | In den ersten Minuten | Langsamster Frame | Größe | Messung | Aktueller Build | Hinweis |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Asphalt Legends | Steam | Mac | mac | Bild im Spieletest 15.11.2026 | noch nicht | Bild in 6 von 6 | 27 s | nicht gemessen | nicht gemessen (Mac-Fassung meldet keine) | nicht gemessen | Fenster 1512×853 Punkte | 15.11.2026 · Nightforge 0.3.2 (gebaut 15.11.2026 19:32 UTC) · 40 s | Bild 15.11.2026 (Spieletest) | auf Akku oder im Stromsparmodus gemessen |
| Drawful 2 | Steam | Mac | mac | Bild im Spieletest 10.11.2026 | noch nicht | Bild in 1 von 1 | 32 s | nicht gemessen | nicht gemessen (Mac-Fassung meldet keine) | nicht gemessen | nicht gemessen | 10.11.2026 · Nightforge 0.3.2 · 60 s | noch nichts | Last beim Messen hoch |
| Rise of the Tomb Raider: 20 Year Celebration | Epic Games | Windows | d3dmetal | Bild beim Start 15.11.2026 (Evidenz) | noch nicht | Bild in 2 von 2 | 19 s | keins möglich (verlangt: 60 FPS) | frei (kein Limit auf diesem Weg): Ø 115, tiefste Periode 108, 1-%-Tief 120, über 33 s | üblich 382 ms, schlimmster 925 ms | Fenster 1512×982 Punkte | 14.11.2026 · Nightforge 0.3.2 (gebaut 14.11.2026 23:19 UTC) · winecx@4.7.3 · d3dmetal@apple-3.0 · graphics@11.18-dxmt0.80-17 · 40 s | Bild 15.11.2026 (Evidenz) | – |
| Tomb Raider | Steam | Mac | mac | Bild im Spieletest 15.11.2026 | noch nicht | Bild in 3 von 5 | 11 s | nicht gemessen | nicht gemessen (Mac-Fassung meldet keine) | nicht gemessen | Fenster 930×668 Punkte | 15.11.2026 · Nightforge 0.3.2 (gebaut 15.11.2026 19:32 UTC) · 40 s | Bild 15.11.2026 (Spieletest) | auf Akku oder im Stromsparmodus gemessen |
| Valheim | Steam | Mac | mac | Bild im Spieletest 15.11.2026 | noch nicht | Bild in 4 von 4 | 29 s | nicht gemessen | nicht gemessen (Mac-Fassung meldet keine) | nicht gemessen | Fenster 1512×949 Punkte | 15.11.2026 · Nightforge 0.3.2 (gebaut 15.11.2026 19:32 UTC) · 40 s | Bild 15.11.2026 (Spieletest) | auf Akku oder im Stromsparmodus gemessen |

### Ohne Ergebnis (1)

Gestartet, aber der Start sagt nichts über das Spiel: Er hing an einer Frage oder einem fremden Fenster, oder jemand beendete ihn vor dem Bild. Kein Beleg für und keiner gegen das Spiel.

| Spiel | Laden | Fassung | Starts | Zuletzt |
|---|---|---|---|---|
| Grand Theft Auto V Enhanced | Steam | Windows | 2 | 9.11.2026: wartete auf einen Klick in einem Fenster vor dem Spiel |
