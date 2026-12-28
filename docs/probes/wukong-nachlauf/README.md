# Probe: Wukongs Nachlauf beim Beenden

Warum braucht Black Myth: Wukong (Benchmark Tool) nach dem Verschwinden seines Fensters noch etwa 48 s, bis sein Prozess endet?
(ROADMAP-0.4, Engine-Punkt 2; Protokoll vom 23.11.: Fenster weg 19:05:53, Prozess weg 19:06:51.)

## Ablauf (über den Koordinator)

1. Wukong Benchmark aus Nightforge starten und den Benchmark laufen lassen.
2. Vor dem Ende im Terminal: `docs/probes/wukong-nachlauf/run.sh <Ausgabeordner>`. Das Skript wartet auf den Prozess
   `b1-Win64-Shipping` und folgt ihm, bis er weg ist, höchstens 5 min.
3. Das Spiel wie gewohnt beenden.

Das Skript liest nur: `ps` und `proc_pid_rusage` desselben Nutzers sowie das Protokoll. Es startet, beendet und hängt nichts an.

## Was die Ergebnisse beantworten

- **Arbeitet der Prozess oder wartet er?** CPU über die Zeit in `watch.tsv`: Hohe CPU heißt, er räumt auf (Shader-Cache,
  Speicher). Nahe 0 heißt, er wartet auf etwas.
- **Schreibt er?** `written_mb` wächst: Er schreibt in diesen Sekunden. Wohin, sagt die Probe nicht (dafür bräuchte es
  `fs_usage` mit sudo, das nicht unsere Sache ist).
- **Wartet er auf andere?** Welche Wine-Prozesse in den 48 s kommen oder gehen (z. B. ein Absturzmelder, Steams Overlay,
  `winedevice.exe`).
- **Werden die Threads weniger?** `threads` über die Zeit: Bleiben sie bis zum Schluss gleich, hängt das Ende an einem
  einzelnen Schritt.

Ergebnis hier als `result.txt` ablegen, ohne Pfade mit Nutzernamen.
