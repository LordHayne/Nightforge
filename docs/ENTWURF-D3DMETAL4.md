# Entwurf: D3DMetal 4 neben 3.0, je Spiel (0.4, Engine-Punkt 1)

Stand 23.11.2026, Zweig `claude/d3dmetal4-messen-04` auf `claude/staging-035`. Gebaut, die Testreihe D3DMetal ist grün.
Live ist noch nichts geprüft. Die Messung macht Thomas nach der Liste unten.

## Rahmen

- D3DMetal 3.0 bleibt für alle Spiele der Standard, bis Apples GPTK 4 fertig ist.
- 4.x kommt nur über den Import des Nutzers aus Apples DMG. Nightforge gibt nie eine Beta weiter. Das frühere Release
  `d3dmetal-4.0b3` ist seit dem 23.11. gelöscht.
- Entschieden ist **Weg B:** Die D3DMetal-Fassung gehört zur Wine-Sitzung wie msync oder der Retina-Modus.

## Was gebaut ist

**Import.** Eine Beta wird nie global. Importiert der Spieler das Toolkit 4.0b3, bleibt die bisherige Wahl (3.0) stehen,
und die Beta liegt als Zusatz unter `D3DMetal/Apple/<version>`. Gibt es noch keinen Standard, wird Nightforges Download
(3.0) der Standard, und die Beta liegt daneben. Gibt es auch den nicht, sagt das Blatt, dass zuerst das Toolkit 3.0
importiert werden muss. `pruneImports` lässt die Beta neben der gewählten Fassung stehen. Eine ältere Wahl, die auf eine
Beta zeigt (Import oder Nightforges früherer Download), weicht der fertigen Fassung, wenn es sie gibt.

**Je Spiel.** Das Profilfeld `"d3dmetal4": true` lässt D3DMetal 4 für ein Spiel zu. In den Spieloptionen (Experte) gibt
es die Zeile „D3DMetal 4“ mit Automatisch / Zulassen / Aus. Sie erscheint nur, wenn ein D3DMetal 4 importiert ist und das
Spiel mit D3DMetal zeichnen kann. „Automatisch“ folgt dem Profil. Ohne Import starten alle Spiele still auf 3.0.

**Sitzung.** Ein Start über Steam nennt die gewünschte Fassung in `prepareLaunchEnvironment`. Weicht sie ab, startet Steam
neu (`restartParts` nennt dann „d3dmetal“), und die Fassung in der Engine wird vor dem Steam-Start bei gestoppter
Sitzung getauscht (`applySessionSettings` → `applyD3DMetalVersion`). Epic- und GOG-Spiele tauschen vor ihrem eigenen
Start, ebenfalls nur ohne laufendes Windows-Spiel. Läuft schon ein Windows-Spiel, startet das neue mit der Fassung der
Sitzung, und das Protokoll sagt es.

**Notschalter.** `"environment": {"D3DM_MTL4": "0"}` im Profil hält ein Spiel unter D3DMetal 4 auf dem Metal-3-Backend.
Auf 3.0 wird der Schalter weggelassen, damit er zwischen zwei 3.0-Spielen keinen Steam-Neustart auslöst.

**Protokoll.** Jeder D3DMetal-Start schreibt eine Zeile, zum Beispiel:

    D3DMetal for Black Myth: Wukong Benchmark Tool: apple-4.0b3, Metal 4 backend (D3DMetal 4 is allowed for it, imported)
    D3DMetal for Hogwarts Legacy: 3.0, Metal 3 backend (the standard one)
    D3DMetal for X: 3.0, Metal 3 backend (D3DMetal 4 is allowed for it, imported); a session runs, so the one in the engine stays

Das Backend ist aus den Regeln abgeleitet (4.x auf macOS 27 ohne `D3DM_MTL4=0` → Metal 4, sonst Metal 3), nicht aus
D3DMetal gelesen. Ob D3DMetal 4 auf macOS 27.2 wirklich Metal 4 nimmt, zeigt erst die Messung.

**Verdecktes Fenster.** Mit Beta 2 blieb das Bild stehen, wenn das Fenster beim Start verdeckt war. Belegt ist das nur für
Beta 2, und es wird erst live geprüft. Bis dahin gilt für Spiele auf 4.x:
- Der Vorhang senkt sich nach der kurzen Ruhe (1 s statt 2 s), wie bei einem auf diesem Mac bewährten Spiel. Für Spiele
  mit Anti-Cheat und für Overwatch bleibt es bei 2 s.
- 10 und 30 s nach dem Senken steht im Protokoll, wie das Spiel von außen aussieht (CPU, Ton, Fenster):

      D3DMetal 4, Wukong 10 s after the curtain: works (CPU 84 %, sound yes)
      D3DMetal 4, Wukong 10 s after the curtain: quiet and silent, its picture may stand still (CPU 1 %, sound no)

  Das ist ein Hinweis, kein Beweis: Ein Spiel, dessen Bild steht, das aber weiter rechnet, sieht von außen aus wie eines,
  das läuft. Sicher ist nur das Bildlog des Spieletests (siehe unten). Bildschirmaufnahmen nimmt Nightforge nicht.

## Gemessen am 24.12.2026: 3.0 bleibt für alle Spiele (Thomas)

MacBook Pro M5 Pro, macOS 27.3, eigenes Display (1512×982, 120 Hz), Titelbild, je Spiel 3.0, 4.0b3, 4.0b3, 3.0, gemessen die zweite Minute,
in der kein Spiel mehr Shader baute. Alle drei sind auf beiden Fassungen Direct, die Farben gleich.

| Spiel, Grenze | 3.0: FPS | 4.0b3: FPS | 3.0: über 25 ms je Minute | 4.0b3 | 3.0: Mac | 4.0b3 |
|---|---|---|---|---|---|---|
| God of War, ohne | 84,8 / 84,9 | 76,6 / 76,7 | 2 / 0 | 131 / 105 | 74,1 / 77,4 W | 61,2 / 64,6 W |
| God of War, 60 | 60,0 / 59,5 | 60,0 / 60,0 | 8 / 2 | 0 / 11 | 49,0 / 50,0 W | 57,7 / 55,1 W |
| Hogwarts, ohne | 101,8 / 120,0 | 115,8 / 115,6 | 1 / 1 | 2 / 0 | 65,4 / 63,8 W | 70,3 / 70,6 W |
| Hogwarts, 60 | 60,0 / 60,0 | 60,0 / 60,0 | 15 / 11 | 14 / 6 | 34,5 / 31,1 W | 30,0 / 27,4 W |
| Wukong, 60 | 59,9 / 59,9 | 59,9 / 59,9 | 5 / 2 | 19 / 7 | 19,0 / 18,0 W | 17,9 / 20,5 W |

- God of War ist auf 4.0b3 ohne Grenze 10 % langsamer und ungleichmäßiger, mit Grenze braucht der Mac dort mehr Strom. Hogwarts und Wukong
  zeigen keinen klaren Unterschied (Hogwarts läuft ohne Grenze an die 120 Hz; Wukong rechnet auf beiden 240 bis 300 Bilder je Sekunde).
- Jedes Spiel baut seine Shader auf 4.0b3 neu, weil jede Fassung ihren eigenen Speicher hat: God of War gut neun Minuten, Hogwarts einmal
  28 Sekunden am Stück ohne Bild.
- Ein Titelbild ist keine Spielszene, und 4.0 ist eine Vorabfassung. Eine fertige 4.0 wird neu gemessen.

Entscheidung (Thomas, 24.12. 14:36): „OK dann bleiben wir bei 3.0.“ Kein Profil bekommt `d3dmetal4`, der Weg wird nicht weiter ausgebaut. Wer 4.0
selbst importiert, kann ein Spiel weiter von Hand zulassen, und die Bildgrenze hält dort.

## Offen

1. Live: der Fehler mit dem verdeckten Fenster unter 4.0b3 (mit Bildschirmaufnahme oder Bildlog).
2. Behoben am 24.12.: Die Bildraten-Sperre griff unter 4.0b3 nicht, Wukong und Hogwarts liefen trotz Sperre 60 mit 115 Bildern, und
   im Protokoll stand trotzdem „60 FPS“. Auf Metal 4 gibt D3DMetal das Bild selbst ab, nicht über einen Befehlspuffer: Wukong mit
   `present`, Hogwarts mit `presentAfterMinimumDuration:`. `wrapper/d3dmetal-pace.m` hält jetzt alle Wege, das Protokoll nennt den
   benutzten („hands its pictures over through …“), `D3DMetalPaceTest` prüft jeden mit einer echten `MTL4CommandQueue`. Beide Spiele
   live bei 60,0. Damit zählt `FramePacing` die Bilder auch unter 4.x.
3. Erledigt: Kein Spiel bekommt das Profil `d3dmetal4` (Messung oben).
4. Der Hinweis „Das ist eine Beta …“ in den Einstellungen und das Angebot „fertige Fassung“ nach einem gescheiterten
   Start greifen nur noch, wenn der Standard selbst eine Beta ist (ohne Liste mit fertiger Fassung). Ein eigenes Angebot
   „D3DMetal 4 für dieses Spiel ausschalten“ nach einem gescheiterten 4.x-Start fehlt noch.

## Messliste für Thomas

### GPTK 4 holen und importieren (dein Apple-Konto)

1. Auf <https://developer.apple.com/download/all/?q=game%20porting%20toolkit> mit deinem Apple-Konto anmelden. Ein
   kostenloses Konto reicht.
2. „Game Porting Toolkit 4.0 beta 3“ laden (die .dmg). Nicht öffnen, sie bleibt in „Downloads“.
3. Nightforge › Einstellungen › Grafik › DirectX 12 › „Ändern …“, dann „Datei wählen …“ und die .dmg wählen. Liegt sie
   schon in „Downloads“, fragt Nightforge auch von selbst, ob es sie importieren soll. Danach steht dort
   „D3DMetal 3.0, von Nightforge · D3DMetal 4.0 beta 3 für die Spiele, die es zulassen“.
4. Für jedes Messspiel: Optionen › Expertenoptionen › „D3DMetal 4“ auf „Zulassen“ (für 3.0 zurück auf „Automatisch“).

### Messen ohne sichtbares HUD

- Vorher einmal im Terminal: `defaults write io.github.lordhayne.nightforge gameTest.measurePlay -bool true`.
  Dann loggt Apples Metal-HUD die Bilder unsichtbar nach `wine.log`, solange die Leistungsanzeige aus ist.
  `scripts/laeuft-liste.py` liest die Sitzung daraus.
- Danach wieder aus: `defaults delete io.github.lordhayne.nightforge gameTest.measurePlay`.
- Im Spiel mindestens 60 s spielen, nicht im Menü messen. Am Netzteil, Bildraten-Sperre einmal „Aus“ und einmal 60.

### Spiele, je 3.0 gegen 4.0b3

| Spiel | Wie | Was notieren |
|---|---|---|
| Black Myth: Wukong Benchmark Tool | eigener Ablauf, gleiche Voreinstellung | Ø FPS und 1 %-Tief aus dem Ergebnisbild, Startzeit bis Bild, Nachlauf beim Beenden |
| Hogwarts Legacy (DX12) | Spielstand laden, 60 s durch Hogsmeade gehen | Ø FPS aus dem Bildlog, Ruckler ja/nein, Bild nach dem Vorhang |
| Control (DX12-Programm) | Spielstand laden, 60 s im Ältesten Haus | wie oben, dazu Raytracing aus und an |
| (falls Zeit) The Caretaker Demo (UE5) | bis zum ersten Raum | wie oben |

Pro Lauf aus `wine.log` die Zeile `D3DMetal for …` (Fassung und Backend) und die Zeilen `D3DMetal 4, … after the
curtain` mitnehmen. Einmal je Spiel unter 4.0b3 mit `D3DM_MTL4=0`, um Metal 4 gegen Metal 3 innerhalb derselben Fassung
zu sehen. Dafür gibt es keinen Schalter in Nightforge. Den Eintrag `"environment": {"D3DM_MTL4": "0"}` setzt eine Session
in die Profilliste, nicht du.

### Bildraten-Sperre unter 4.x

Einmal je Fassung mit der Sperre 60 (Optionen › Expertenoptionen › FPS-Limit 60), am besten im Wukong-Benchmark:
- In `wine.log` muss die Zeile `D3DMetal frame limit 60 FPS: each frame shown no sooner than 16.67 ms after the last, …`
  kommen.
- Der Benchmark muss wirklich bei 60 bleiben (Ø um 60, nicht darüber).

Kommt die Zeile unter 4.0b3 nicht, oder läuft der Benchmark trotzdem über 60, greift `D3DMetalPace` beim
Metal-4-Backend nicht. Dann noch einmal mit `D3DM_MTL4=0` gegenprüfen.

Zum Wechsel: Zwischen einem 3.0- und einem 4.x-Spiel startet Steam neu, das kostet etwa 20 s. Das ist so gewollt.
