# Testrunde ab 21.12.2026, Bau 8f21be40: die ausführliche Fassung

Die Kurzliste für Thomas steht oben in [LIVETEST-0.4.md](LIVETEST-0.4.md), mit denselben Blöcken in derselben Reihenfolge.
Hier je Block: welche alten Blöcke er abdeckt, was Claude danach aus den Protokollen liest, was nur Thomas sagen kann und was
draußen blieb.

**Stand.** `claude/backlog-04` auf 8f21be40, seit 20.12. 20:04 eingespielt, Rückweg 895c26c7. In `start-evidence.jsonl` steht seit dem
12.12. kein Spielstart mehr. Alles, was seit der Selbstheilung (13.12.) gebaut wurde, hat also noch kein Spiel gesehen. Welche Spiele
installiert sind, steht in den Steam-Manifesten und in Nightforges Listen für Epic und GOG (gelesen am 20.12.). Fast alles liegt
auf „Games“, das beim Schreiben nicht eingehängt war. Im Prefix liegen nur Gunman Contracts und Hold the door!. Deshalb braucht
jeder Block „Games“.

**Protokolle.** `wine.log` heißt `~/Library/Application Support/Nightforge/Logs/wine.log`. Nightforges Zeilen beginnen mit
`info:  [nightforge] `, die Bildraten unter D3DMetal mit `info:  [nightforge-d3dmetal] `. `start-evidence.jsonl` liegt in
`~/Library/Application Support/Nightforge/`. **Kein Block braucht einen Testschalter.** Zeilen, die nur mit einem Schalter
entstehen, sind unten als solche genannt und werden nicht gebraucht.

## 1. REANIMAL (15 min)

- **Deckt ab:** H2 (Regel R1, D3DMetal zuerst, nie probiert) und aus H14: kurzes Beenden ohne Urteil, „Spiel neu starten“ auf einem
  neuen Weg, „startet nicht?“ mit „Spiel beenden“.
- **Liest Claude ab** (`wine.log`, `start-evidence.jsonl`, kein Testschalter):
  - Nach dem Zurücksetzen über den Grafikweg: „Start plan for REANIMAL: …; now d3dmetal, its files match way rule R1“.
  - Beenden nach 15 s: keine Zeile zum Weg; in der Evidenz `ended` mit „quit by the player“. Der nächste „Start plan“ nennt denselben Weg.
  - Jede Planzeile hat ihren eigenen Start, auch die nach „Spiel neu starten“. Nach dem Bild steht `worked` in der Evidenz, oder
    eine dieser Zeilen und danach der nächste Weg: „… left a crash report after its picture (…)“, „… shows a still picture – …“,
    „… was quit by the player … that picture standing still, not counted as working – its next start takes …“.
  - Nach „startet nicht?“ → „Spiel beenden“: „… quit by the player without a picture, it "isn't starting" (it did no work)“ oder
    „(it may still be at work) – once: its next start takes the same way“.
  - Das Ergebnis kommt in `tests/StartGuessTest/fixtures/games.json`, egal wie es ausgeht.
- **Thomas sagt:** Bildfehler? Kam „Spiel neu starten“ ohne lange Pause?
- **Draußen:** Aus H14 der Fall „ein Spiel auf DXMT oder DXVK friert ein“. Den kann niemand herbeiführen. Dafür gibt es die Zeile
  „Immer“ der Kurzliste.

## 2. OxyRail, Wukong Benchmark, Overwatch (30 min)

- **Deckt ab:** F2a (Spiel neben einem laufenden, danach allein), F2 (60 gegen 40, ein anderes Limit kostet keinen Steam-Neustart,
  Gegenprobe Cheat-Schutz), F2b (Leistungsanzeige während eines Spiels umgelegt) und aus H12 den Teil „Unity-Spiel über sein Menü
  beendet, kein Fehlalarm“.
- **Liest Claude ab** (`wine.log`, kein Testschalter):
  - Wukong neben OxyRail: „Black Myth: Wukong Benchmark Tool starts beside a running game: Steam can't restart for its settings now (…)“.
  - Wukong danach allein: „Steam restarts for Black Myth: Wukong Benchmark Tool: the game's settings come with its environment (…)“
    mit denselben Teilen. Beim Lauf mit 40 steht keine Zeile „Steam restarts for“.
  - Für jeden Lauf allein (neben OxyRail fehlt die Marke, Steam konnte nicht neu starten): „Frame limit of …: 60 FPS at … Hz,
    MetalFX …“ (beim Lauf mit Limit 40 steht dort 40), „… starts on D3DMetal: … NIGHTFORGE_D3DMETAL_PACE=1 …“
    und „D3DMetal frame limit 60 FPS: each frame shown no sooner than …“. Ab 10 s nach dem Bild kommen elf Zeilen
    „[nightforge-d3dmetal] …: … FPS over 10 s, frames … ms on average, slowest … ms“, danach eine je Minute. Fehlen sie, obwohl
    „D3DMetal frame limit“ dasteht, ist das ein Befund.
  - Letzter Wukong-Start: einmal „Steam restarts for …: … (performanceHUD)“. Danach die Leistungsanzeige ohne Spiel aus:
    „Steam restarts in the background: Steam's session settings changed“.
  - Overwatch: kein „performanceHUD“ mehr. Lief Steam mit der Marke: „Steam restarts for Overwatch®: … (… NIGHTFORGE_D3DMETAL_PACE …)“.
    Die Datei `~/Library/Application Support/Nightforge/d3dmetal-pace` ist weg. Für Overwatch gibt es keine Zeile „D3DMetal frame limit“
    und keine „[nightforge-d3dmetal]“. Gelesen werden nur Nightforges eigene Zeilen. Am Spielprozess wird nichts gemessen.
  - OxyRail: keine Zeile „left a crash report“ und keine „… not counted as working“. Sein Weg ist schon bewiesen, also kommt kein
    neues `worked`.
  - Nur wenn Wukong lange genug bei 45 bis 55 FPS lief: Beim nächsten Start steht „Frame limit of …: 40 FPS“, ohne Steam-Neustart. Lief
    der Mac heiß, steht dort „Frame pacing: the last session ran hot, not learned from“.
- **Thomas sagt:** Wirkt der Lauf mit 40 gleichmäßiger als der mit 60?
- **Draußen:** Die Zeilen `metal-HUD:` und „Play measure of …“ entstehen nur mit dem Testschalter `gameTest.measurePlay`. Der
  Vergleich stützt sich deshalb auf die Zeilen „[nightforge-d3dmetal]“. F2a war mit It Takes Two (MetalFX an) geplant. It Takes Two
  startet unter Steam aber mit EAs Konto und Starter (Vermutung, nicht geprüft), und im Prefix gibt es keinen Ordner `Electronic Arts`.
  OxyRail (DXMT) braucht wie It Takes Two eine andere Steam-Umgebung als Wukong und prüft damit denselben Fall (81d4ec09).

## 3. Deliver Us Mars (15 min, gleich nach Block 2)

- **Deckt ab:** die Epic-Karte (Nachtpaket), F6 (Steams Browser tritt neben einem Epic-Spiel zurück) und aus H14: ein bewiesener Weg, der
  nach 10 s beendet wird, bleibt; Fehlalarm bei ruhigem Menü. Dazu aus H12 die Fehlalarme (Menü, Zwischensequenz, offenes
  Controller-Menü) und H4 (Lücke zwischen den Ladebildschirmen).
- **Liest Claude ab** (`wine.log`, `start-evidence.jsonl`, kein Testschalter):
  - „Epic free games: asked (country …), n free now, m next“ beim Öffnen, höchstens alle 6 h, sonst „skipped, …“. Unter
    `~/Library/Caches/Nightforge/Artwork` liegt `epicfree.*`. Alte `cover-*.jpg` in `Caches/Nightforge/EpicFree` sind weg.
  - Beide Plays: „Start plan for Deliver Us Mars: …; now d3dmetal, it has worked on this Mac“. Nach dem Beenden nach 10 s
    steht keine Zeile „that picture standing still“; in der Evidenz steht `ended` mit „quit by the player“.
  - In den stillen Minuten und bei offenem Controller-Menü steht keine Zeile „shows a still picture“. Steht doch eine da,
    nimmt Claude sie mit ihren Zahlen auf.
  - Lücken: „Stage: Deliver Us Mars is in front with no window left: the curtain comes, at …“ und „Stage: … shows a window again,
    at …“. Die Dauer ergibt sich aus den Uhrzeiten.
  - F6 schreibt keine Protokollzeile. Es ist nur live zu sehen, solange das Spiel läuft: `ps -axo pid,pri,command` zeigt
    `steamwebhelper` mit Priorität 4 und `steam.exe` nicht. Nach dem Ende steht es wieder bei etwa 31.
    `~/Library/Application Support/Nightforge/steam-priority.pid` liegt nur da, solange das Skript wacht. Läuft Claude
    während des Blocks nicht mit, bleibt der Punkt offen.
- **Thomas sagt:** Haben die Karten ein Bild? Gibt es die zweite Karte? Erreicht das Pad sie über ↓ und →? Ist zwischen den
  Ladebildschirmen die Bibliothek zu sehen?
- **Draußen:** Die Epic-Karte bei kleinem Fenster, am Fernseher und im Flugmodus (nur zu sehen, wenig Gewicht).

## 4. My Time at Sandrock, erster Start (15 min)

- **Deckt ab:** H8 (neues Spiel ohne Profil, es gibt keinen Eintrag in `profiles/`) und H9 (blinder Teil der Messung). Die Vorabprüfung
  steht in [SANDROCK-VORAB.md](SANDROCK-VORAB.md).
- **Liest Claude ab** (`wine.log`, `start-evidence.jsonl`, kein Testschalter):
  - Die Vorhersage vor dem Ergebnis: „Start plan for My Time at Sandrock: …; now <Weg>, <Grund>“.
  - Evidenz: `started` mit `kind` (Engine, APIs), `known` false, `profiled` false. Danach `worked`, oder `failed` und ein späterer
    Weg mit „the ways before it didn't work“ in der neuen Planzeile.
  - `python3 tests/StartGuessProbe/blind-from-log.py` schlägt danach den Eintrag für `tests/StartGuessTest/fixtures/blind.json` vor.
    Dann läuft `bash tests/StartGuessTest/run.sh` und zeigt „blind: n/m“.
- **Thomas sagt:** Sind Bild, Ton und Pad in Ordnung?
- **Draußen, mit Absicht:** Beendet Thomas vor dem Bild, wird aus dem ersten Start ein `ended` ohne Urteil. Das Skript nennt das
  Spiel dann „OPEN“, und es zählt nicht blind. Darum gibt es hier kein „Spiel beenden“ bei „startet nicht?“ und kein
  „Spiel neu starten“. Beides prüft Block 1.

## 5. Dead Island 2 am Fernseher (20 min)

- **Deckt ab:** J2 (Frage je Fernseher), J5 (Ton zum Fernseher, ohne den Teil mit Kopfhörern) und J6 (Schrift). Aus H12 und H1:
  der Absturzbericht wird erkannt, solange das schwarze Fenster steht. Aus H14: der neue Weg nach dem Zurücksetzen wird bis zum Bild
  beobachtet. Dazu J4 (Zeiger) und J1 (Vollbild nach dem Spiel).
- **Liest Claude ab** (`wine.log`, kein Testschalter):
  - „Console mode: asked, a TV is connected“, nach der Antwort „Console mode on (…)“, dann „Console mode: sound to the TV's output
    (<Gerät>), was <vorher>“.
  - D3DMetal von Hand: Etwa 20 s nach dem Absturz steht „Dead Island 2 left a crash report after its picture (…): nothing changes
    for its way (anti-cheat, Mac version or a way of the player's)“. Einen Weg, den Thomas von Hand gewählt hat, wechselt
    Nightforge nie. Die Zeile zeigt, dass der Bericht während des Laufs gefunden wird.
  - Auf „Automatisch“: „Start plan for Dead Island 2: …; now dxmt -dx11, …“ (Unreal 4.25, also keine Regel R1). Danach steht in
    der Evidenz `worked`.
  - Nach jedem Zurückholen „Pointer: moved out of the game's picture, the pad is in use“. „Full screen: not whole after …, put right
    again“ steht nur da, wenn Nightforge nachhelfen musste.
- **Thomas sagt:** Kommt der Ton vom Fernseher? Ist die Schrift von der Couch lesbar und mit dem Schalter deutlich größer? Ist der
  Mauszeiger im Bild? Ist Nightforge nach dem Spiel ganz im Vollbild, ohne Menüleiste?
- **Draußen:** Der Fall aus H14, dass Nightforge selbst D3DMetal nimmt und dann „Läuft“ ausbleibt: Ohne gespeicherten Weg bekommt
  Dead Island 2 `dxmt -dx11`, und D3DMetal käme nur von Hand. Ebenfalls draußen: J3 (Konsolenmodus startet am Fernseher von selbst)
  und J5 mit Kopfhörern als Ausgabe.

## 6. Far Cry 3 (15 min)

- **Deckt ab:** H3, Teil „Seit Paket 7“: Übergabe, Anmeldung, das Spiel kommt, danach.
- **Liest Claude ab** (`wine.log`, kein Testschalter):
  - „Launcher of Far Cry® 3: Ubisoft Connect has the start, the game is judged once it runs again, at …“.
  - „… a window of Ubisoft Connect's is up (…), the curtain makes way under it“, danach „… its window went, the curtain over
    everything again“.
  - „… the game runs again after N s, at … – judged from here“. Kommt das Spiel nicht, nach 3 min „… runs on, but neither a window
    of its nor the game came in time, … – a word to the player, the way stays“.
  - In keinem Fall „on to …“ und keine Zeile zur Diagnose.
  - Ob `upc.exe` danach weiterläuft, zeigt nur `ps`, live.
- **Thomas sagt:** Lässt sich das Anmeldefenster mit Zeiger und Tastatur bedienen? Meldet Steam beim zweiten Play, das Spiel laufe noch?
- **Draußen:** Den Teil vor dem Start (`tests/StartGuessProbe/run.sh`) erledigt Claude allein. Ob Nightforge übrig gebliebene Starter
  beendet, entscheidet Thomas nach diesem Befund. J6 am Blatt „Erweitert“ steht unter Optional.

## Optional

- **Dying Light am Fernseher, danach Konsolenmodus aus** (H5: Fernseher als zweiter Schirm, ⌘-Tab; J5). Claude: weder „Curtain:
  …'s own full screen hides its picture“ noch „Stage: …'s own full screen hides its picture“; beim Verlassen „Console mode off: sound
  back to …“. Thomas sagt: Kam „Das Vollbild verdeckt das Spiel“? Ist der Ton zurück?
- **Far Cry 3, Blatt „Erweitert“ am Fernseher** (J6). Nur zu sehen. Thomas sagt: Ist mit „Größere Schrift“ an oder aus etwas abgeschnitten?
- **Hogwarts Legacy, Update im Hintergrund** (A6, Schritte 2 bis 5). Claude: „Background update: Hogwarts Legacy begins“,
  „… called off“ oder „… updated“; in `ps` bleibt kein `legendary` übrig. Thomas sagt: Macht „Aktualisieren & spielen“ dort weiter,
  wo das Update stand?
- **Mac stehen lassen** (A6b, Schritte 2 bis 4). Claude, ohne Testschalter:
  - `wine.log`: „Steam sleeps: …“, „Updates: Steam wakes to look for game updates and load them“, „Updates: Steam's look is over, …“,
    „Updates: Steam's round ends (…)“.
  - `Prefix/drive_c/Program Files (x86)/Steam/logs/content_log.txt`: „scheduler update“ und „update started“, kein langes „Update
    delayed for … secs“.
  - In den Manifesten `StateFlags`, und `buildid` gleich `TargetBuildID`. Live dazu `pmset -g assertions`.

Zu Hogwarts Legacy: In legendarys Liste wartet ein Update (installiert 2153883, angeboten 2206568). Mit eingehängtem „Games“
und am Netzteil fängt es von selbst an. Startet Thomas dabei ein anderes Spiel, steht im Protokoll „called off“.
Zu A6b: Den Schritt (1) gab es am 20.12. schon: „Updates: 3 Steam games set to update at once, before Steam starts“ (die drei im
Prefix). Die Spiele auf „Games“ kommen beim nächsten Steam-Start mit eingehängtem Laufwerk dazu.

## Claude allein, ohne Thomas

- Sobald „Games“ eingehängt ist: `bash tests/StartGuessProbe/run.sh`. Es liest nur und deckt H7 und H11 ab: `GameKind`, Starter und
  Cheat-Schutz je Spiel, kein bekanntes Spiel mit `stops`.
- „Vorab ohne Spiel“ ist im Protokoll schon zu sehen: „Environment: 1 variable … reach no program it starts: OSLogRateLimit“ (keine
  `CLAUDE_*`), „File detection: rules built in (33)“, „Epic free games: asked …, 1 free now, 1 next“, Windows-Steam oben.
- Aus allen Starts nebenbei: „no window left for 10 s: the game's Dock icon goes while its process ends“ (A2), „Displays at the
  start of …“, die Dauer der Steam-Neustarts. Startzeiten je Phase („Start phases of …“) gibt es nur mit dem Testschalter
  `gameTest.startPhases`; der bleibt aus.
- Nach der Runde: `blind-from-log.py`, die Fixtures, und die Befunde in `docs/TODO.md`.

## Nicht in dieser Runde

- **Nicht in 8f21be40:** B2 Shader-Tempo, B4 WineD3D unter 32 Bit, C2 Klassiker, C3 vkd3d, D1 Top-50, D2 Fix 7 (diese Zweige sind keine
  Vorfahren des Baus).
- **Ein Paket fehlt:** B1 (`enginefix`), B3 (Overwatch-DXMT, Metal-Toolchain), F1 (Shader-Paket), I2, I3 und I9 (`winemetal.so` mit
  HUD-Patch).
- **Testschalter oder Messrunde:** C1 (D3DMetal 4, `gameTest.measurePlay`), F0, F3 bis F5, F7, F8 (eigener Bau), A7-QoS
  (`gameTest.steamUserInitiated`) und der Speicherteil von F6 (Felder der Zeile `metal-HUD:`).
- **Nicht installiert:** GTFO, The Forest, ABZU, Control, Frostpunk, The Last Caretaker Demo, Red Dead Redemption 2 (H13), Witcher 3,
  Palworld, 7 Days to Die, Left 4 Dead 2, Elden Ring (Cheat-Schutz-Teil von H12), ein Spiel mit PunkBuster und eines mit einem der
  neuen Starter (H11), Project Zomboid.
- **Braucht anderes:** A5 (neues Benutzerkonto), A8 (Ab- und Anmelden, Neustart), A9 (drei Sticks), A4 (Probe und Wahl), D3 (Quest 3),
  H10 und die Sperren aus H2a und H11 (nächste signierte Liste). B3 aus dem Backlog (99b38a3c) braucht ein Laufwerk, dessen
  Mac-Bibliothek Steam für Mac noch nicht kennt; die auf „Games“ kennt es schon. dfe39240 braucht ein D3DMetal-Spiel, das bei
  geschlossenem Nightforge endet. H6 fällt vermutlich weg: Batman startete am 12.12. schon auf derselben Grafik, ein erster Start käme
  erst mit einer neuen.
- **Cheat-Schutz:** A3 (b) (Kosten des Overlays über Overwatch mit `powermetrics`): An Spielen mit Cheat-Schutz wird nichts gemessen.
- **Aus Zeitgründen nicht aufgenommen** (im Bau, an jeden Start anzuhängen): A1 Startoption, A3 (a, c bis f), der Buchstaben-Sprung
  aus A6, I1 und I4 bis I8, Block G, H2a.

## Nachtrag 21.12., Nachtlauf 03:37–04:11 (ohne Zuschauer)

Der Koordinator hat die Blöcke 1 bis 4 teilweise allein gefahren (Auswertung: `docs/TODO.md`, „Nachtlauf 21.12.“). Gesehen: Wukong, OxyRail,
REANIMAL (dxmt -dx11) und Deliver Us Mars laufen; kurzes Beenden nach 10 s und 15 s lässt den Weg stehen; Deliver Us Mars 10 min ohne Fehlalarm
„still picture“. **Sandrock: Vorhersage gegen Wirklichkeit.** Vorhergesagt dxmt (DirectX 11 · Unity), getragen hat d3dmetal (58 FPS, Bild nach
77 s); dxmt und dxvk stürzten gleich ab (Sprung auf 0 aus `GfxPluginNVIDIAReflex.dll`): ein Fehlschlag im blinden Teil, `blind: 0/1`. Unity ist
2021.3, nicht 2019.4. Bild, Ton und Pad sind ungeprüft, niemand saß davor. REANIMAL auf D3DMetal (02:27) stürzte nach 13 s im Netzwerkteil des
Herausgebers ab; die Ursache ist offen.
