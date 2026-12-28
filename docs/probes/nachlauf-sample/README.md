# Probe: Was ein Spiel nach seinem letzten Fenster tut (sample)

Black Myth: Wukong (Benchmark Tool) lief am 23.11. nach seinem letzten Fenster noch 48 s weiter, sein Dock-Symbol stand so
lange neben Nightforge. Das Symbol geht seit `claude/blitzer-04` nach 10 s ohne Fenster (`wrapper/hide-steam-dock.m`). Diese
Probe klärt, warum der Prozess so lange braucht. Sie ergänzt `docs/probes/wukong-nachlauf` auf `claude/start-schneller-04`
(CPU, Schreiben, Threads) um den Blick in den Prozess.

## Ablauf (über den Koordinator, Mac frei)

1. Wukong Benchmark aus Nightforge starten.
2. Im Terminal: `docs/probes/nachlauf-sample/run.sh <Ausgabeordner>` (zweites Argument: anderer Prozessname).
3. Den Benchmark laufen lassen und wie gewohnt beenden. Das Skript wartet auf Nightforges Zeile „no window left“, nimmt dann
   alle 15 s ein `sample` von 5 s, bis der Prozess weg ist, höchstens 5 min.

Nur lesend: `sample` hält nichts an und hängt keinen Debugger an. Kein winedbg. Nie an Spielen mit Anti-Cheat.

## Was die Ergebnisse beantworten

- **Wo stehen die Threads?** In `sample-N.txt` die schwersten Stapel: Schreiben (`write`, `fsync`), Warten
  (`semaphore_wait`, `psynch_cvwait`, wineserver-Aufrufe) oder Freigeben (Metal/D3DMetal, `munmap`).
- **Ändert sich das von Probe zu Probe?** Gleich bleibende Stapel bedeuten, dass das Ende an einem einzelnen Schritt hängt.

Unter Rosetta zeigt `sample` die Windows-Seite nur als Adressen. Für deren Namen braucht es stackpeek (Notizordner), und
das nur mit dem OK des Koordinators. Ergebnis hier als `result.txt` ablegen, Pfade sind schon maskiert.
