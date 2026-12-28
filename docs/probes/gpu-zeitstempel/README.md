# Probe: Stimmen die GPU-Zeitstempel?

Die meisten dynamischen Auflösungen regeln nach der GPU-Zeit, die das Spiel mit Zeitstempel-Abfragen misst. Diese Probe vergleicht sie mit der Zeit bis zum
Fence (Direct3D 12) oder bis zur Event-Abfrage (Direct3D 11). Ohne Fenster, ohne Spiel, ohne Steam. Einordnung und Vorschlag: `docs/ENTWURF-DYNAMISCHE-AUFLOESUNG.md`.

```bash
docs/probes/gpu-zeitstempel/run.sh <Arbeitsordner> d3d12 16 40   # D3DMetal, Direct3D 12
docs/probes/gpu-zeitstempel/run.sh <Arbeitsordner> d3d11 16 40   # D3DMetal, Direct3D 11
docs/probes/gpu-zeitstempel/run.sh <Arbeitsordner> dxmt  16 40   # DXMT, Direct3D 11
```

Braucht `x86_64-w64-mingw32-g++` und die eingespielte Engine, die nur gelesen und ausgeführt wird. Prefix und Programme liegen im
Arbeitsordner. `ENGINE=<Wine-Ordner>` und `DXMT=<Ordner>` nehmen andere Fassungen. Ein Lauf dauert ein bis zwei Minuten.

## Was gerechnet wird

Ein Bild aus vier Teilen, jeder braucht das Ergebnis des vorigen, damit sich auf der GPU nichts überlappt: A (Zeichnen, eigener Renderpass), C (Compute),
B1 und B2 (zwei Zeichenaufrufe in einem Renderpass). Fünf Zeitstempel: davor, dazwischen, dahinter. Laststufen 1, 3, 8 und 20 (etwa 2,5 bis 45 ms je Bild).

- **fence / alone:** die Zeit von außen, für das ganze Bild und für jeden Teil einzeln, abzüglich eines leeren Bildes. **stamps / stamp:** was die Zeitstempel sagen. „none“: nie geschrieben.
- **Kontrolle:** eine Occlusion-Abfrage im selben Ablauf. Stimmt sie, liegt eine falsche Zeit nicht am Aufbau der Probe.
- **Inside one render pass:** ein leichter und ein schwerer Aufruf in einem Pass, in beiden Reihenfolgen. Wären Zeitstempel nur an Passgrenzen genau, käme zweimal dasselbe heraus.
- **A dynamic resolution that goes by the stamps:** ein einfacher Regler, wie Spiele ihn haben (`nextScale` in `common.h`), an fünf Szenen, ohne Grenze und mit 60 Bildern.
- **Three frames in flight** auf D3DMetal mit Direct3D 11: Die 0,05 bis 0,2 ms je Bild sind kein Tempo der GPU. Die Probe wartet dort auf ihre Zeitstempel, und die sind sofort da.

## Ergebnis

Alle Zahlen in `result.txt` (M5 Pro, macOS 27.3, 28.12.2026).

| Weg | Frequenz | Zeitstempel | Urteil |
|---|---|---|---|
| D3DMetal 3.0 und 4.0b3, Direct3D 12 | 60 je Sekunde | Der Zielpuffer wird nie beschrieben | fehlen |
| D3DMetal 3.0 und 4.0b3, Direct3D 11 | 1000 je Sekunde, „nicht disjoint“ | immer 30, sofort fertig | jeder Abstand 0 ms |
| DXMT 0.80, Direct3D 11 | 1 GHz | 98 bis 100 % der Zeit von außen, auch mitten im Renderpass | richtig |
