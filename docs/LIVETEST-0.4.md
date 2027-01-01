# Große Live-Sitzung zu 0.4 (Stand 8.12.2026)

## Testrunde ab 21.12., Bau 8f21be40

Für alles: „Games“, Netzteil, Pad. Knapp 2 Stunden. **Nur 30–45 min:** Block 1 und 2.
**Immer:** Bild steht still oder bleibt schwarz: 1 min warten, Controller-Menü › „Spiel beenden“, neu Spielen (nicht in Block 4).
Was Claude aus den Protokollen liest: [TESTRUNDE-21-12.md](TESTRUNDE-21-12.md).

**Schon erledigt im Nachtlauf 21.12. (03:37–04:11, niemand davor, Auswertung in `docs/TODO.md`, „Nachtlauf 21.12.“):** das kurze Beenden von REANIMAL und Deliver Us Mars (Weg blieb, kein Urteil), OxyRail, Wukong und REANIMAL starten und laufen (Wukong 55/18 FPS, danach 60), Deliver Us Mars 10 min ohne Fehlalarm „still picture“, Sandrock erster Start ohne Eingriff. **Bleibt für dich, weil es Augen, Ohren oder Pad braucht:** Bildfehler und Ton überall, Pad, Fernseher (Block 5), Far Cry 3 (Block 6), FPS-Limit 40 und Leistungsanzeige (Block 2), Epic-Karte (Block 3), „Spiel neu starten“ und „startet nicht?“ (Block 1). **Block 4 (Sandrock) nur noch: sind Bild, Ton und Pad in Ordnung?**

**0. Spielmodus nur noch für das Spiel (macht der Koordinator, ein Spielstart, 5 min, erst nach dem Einspielen von `claude/offen-1221-04`)**
- Ein Spiel starten, für das Steam neu startet, und eines aus Epic. Solange der Vorhang steht: `ps -axo pri,command` zeigt `steam.exe` und das Spiel über 31, nicht auf 4.
- Zeiten gegen vorher: „System startup time“ in Steams `console_log.txt` (bisher hinter dem Vorhang 11,6–12,4 s, sonst 3,3–3,8 s), Sandrock bis zum Bild (bisher 27 s).
- Im laufenden Spiel meldet macOS „Game mode status is now on“ (`log show`, Prozess `gamepolicyd`), mit Schalter „Spielmodus“ aus nicht. Bleibt es im Spiel aus, obwohl der Schalter an ist, kommt der Eintrag wieder heraus.
- Konsolenmodus: Pad, Ton und Animationen wie bisher.
- **Ergebnis 22.12. 00:36–00:50 (Bau 1bfe4910, Spieletests des Koordinators, niemand am Mac):** Steam-Neustarts hinter dem Vorhang „System startup time“ 3,45 s (OxyRail) und 3,79 s (REANIMAL), vorher 11,6–12,4 s. Sandrock bis zum Bild 19,2 s (vorher 27 s). macOS meldet im laufenden Spiel „Game mode status is now on“ (Sandrock 00:36:39, OxyRail 00:39:26, REANIMAL 00:47:57) und „paused“, sobald Nightforge vorne ist; Nightforge selbst wird nicht mehr als Spiel erkannt. Solange der Vorhang stand, hatten `steam.exe` und das Spiel bei `runningboardd` die Rolle UserInteractive, nicht Background; Steam kam erst auf Background, als das Spiel vorne war und der Spielmodus an. Mit Schalter „Spielmodus“ aus (OxyRail, 07:15, Bau 89c949e8) meldete macOS im Spiel kein „on“. **Offen:** Pad im Konsolenmodus.
- **Weitere Spieletests 22.12. 07:14–07:37 (Bau 89c949e8, auf Thomas' Wort):** Hydroneer, erster automatischer Start auf d3dmetal: Bild nach 20 s, Ø 54 FPS, einmal 7,5 s Stillstand. Alan Wake auf wined3d: Bild nach 8,5 s, lief 60 s. REANIMAL mit der Automatik auf dxmt -dx11: Bild nach 7,4 s, Ø 57 FPS. Kingdom Come auf dxmt: gut. ASTRONEER: Steam zeigt eine Lizenz, die nur der Spieler annehmen kann; Nightforge erkannte das vorher und hielt den Start an. Deliver Us Mars von Hand auf dxmt: hängt mit nvapi64, läuft ohne (`docs/TODO.md`).
- **Nach dem Einspielen 22.12. 09:40 (Bau 7ce66385, auf Thomas' Wort, niemand am Mac):** Steam in 3,8 s da und angemeldet. Deliver Us Mars mit dxmt von Hand, Dead Island 2 mit Thomas' Handwahl und Guardians of the Galaxy über „Spielen“ laufen; Guardians wechselt nach seinem Fehlerfenster direkt auf D3DMetal. Einzelheiten in `docs/TODO.md`, „Erster Start nie gestarteter Spiele“. Einstellungen danach gleich, bis auf das, was Nightforge über Guardians gelernt hat.
- **Nach dem Einspielen 22.12. 12:11 (Bau c47d5bc6, auf Thomas' Wort):** Steam 9 s nach dem Start angemeldet. Guardians of the Galaxy ohne Vorwissen über „Spielen“: Nightforge schließt das DirectX-12-Fenster selbst und startet auf D3DMetal, Bild 44 s nach dem Klick, kein Handgriff. Das Spiel steht dabei in einem Fenster von 1280×752.
- **Nach dem Einspielen 22.12. 15:51 (Bau b2d81d09, auf Thomas' Wort):** Steam 6 s nach dem Start angemeldet. Guardians zweimal kurz: Nach 22 s beendet, nimmt der zweite Start gleich D3DMetal, ohne Fehlerfenster, Bild nach 15 s statt 44 s.
- **Nach dem Einspielen 22.12. 19:30 (Bau fbad8e79, auf Thomas' Wort):** Steam 8 s nach dem Start angemeldet. Guardians kommt im Vollbild (1512×982 statt 1280×752), mit dem gelernten Stand und auch wie neu, nach einem Fehlstart davor.

**0a. Apples nvapi64 aus (`apple-nvapi`, macht der Koordinator, erst nach dem Einspielen von `claude/nvapi-aus-04`, jeder Spielstart nur auf Thomas' Wort, 10 min)**
- Ein Unity-Spiel mit Reflex-Modul ohne Datei-Regel auf DXMT: ein Testbau, dessen Liste `reflex-module` nicht hat (oder Sandrock mit gelöschtem Gedächtnis des Spiels und ohne die Regel). Erwartet: Erststart ohne Absturz auf dxmt im Bild, im Protokoll „keeps D3DMetal's NVIDIA libraries out (remedy apple-nvapi)“ und keine Zeile „(rule reflex-module)“.
- OxyRail wie vorher: Spielen, im Protokoll kein „its way was proven with another recipe“, keine Zeile „remedy apple-nvapi“ (der Weg ist mit geladenem Baustein bestätigt und bleibt so), Bild wie gewohnt.
- Auf dxmt und dxvk lädt kein Spiel mehr `system32\nvapi64.dll … builtin` (in `wine.log` nach den Ladezeilen sehen), auf d3dmetal unverändert.
- Counter-Strike 2, ohne Spielstart: Seite „This game's anti-cheat (VAC) stops it on a Mac …“, großer Knopf „Doesn't run on a Mac“, kein GeForce-Now-Hinweis.
- **Ergebnis 22.12. (Bau 1bfe4910):** OxyRail wie vorher, Bild nach 25,6 s, keine der beiden Zeilen im Protokoll. Kein Spiel lud `nvapi64.dll` (Sandrock und Far Cry 3 auf dxmt, OxyRail auf dxmt mit bestätigtem Weg). Geladen haben ihn nur Steams eigene Programme (`steam.exe`, `steamsysinfo.exe`, `steamwebhelper_real.exe`), als Steam mit OxyRails Umgebung neu startete, in der das Mittel nicht gilt; so war es schon vorher, ohne Absturz. Sandrock: „rule reflex-module“ und „remedy apple-nvapi“ im Protokoll, kein Absturz. **Offen:** der erste Punkt (Unity mit Reflex-Modul ohne Regel).
- **Für später, eigener Test:** DXMTs eigene nvapi64 und nvngx als „native“ statt aus (Sandrock ohne Mittel, kein Cheat-Schutz). Erst wenn es Bild hat und nichts anderes bricht, wird das für DXMT der Weg statt „aus“.

**1. REANIMAL · 15 min**
- Optionen › Erweitert › Grafikweg fest wählen, Sichern; zurück auf „Automatisch“, Sichern.
- Spielen, nach 15 s „Spiel beenden“. Wieder Spielen; ist das Bild da: „Spiel neu starten“, 3 min spielen.
- Fragt es „startet nicht?“: „Spiel beenden“, wieder Spielen.
- Achten: Bildfehler? „Spiel neu starten“ ohne lange Pause?
- **Koordinator 22.12. 00:47 (Bau 1bfe4910):** D3DMetal mit AVX aus (Steam startete dafür ohne `ROSETTA_ADVERTISE_AVX` neu): Bild nach 16,9 s, Absturz 6 s später, wieder `EXCEPTION_ILLEGAL_INSTRUCTION`. Laut Minidump liegt die Stelle nicht im Spiel, sondern in macOS: `os_unfair_lock_assert_owner` in `libsystem_platform.dylib` (Adresse mit `vmmap`/`atos` gegen einen laufenden Wine-Prozess derselben Sitzung benannt). Das ist eine absichtliche Notbremse: Ein Programmteil prüft, ob sein Faden eine Sperre hält, und er hält sie nicht. AVX spielt keine Rolle. Wer sie auslöst, ist offen (vermutlich D3DMetal oder Metal, weil es nur auf D3DMetal geschieht). Der Stapel im Absturzbericht des Spiels (diesmal `WaitForSingleObject`, am 21.12. THQGDSCore) ist der wartende Berichtsfaden, nicht die Fehlerstelle. Auf DXMT lief REANIMAL am 21.12.; deine Punkte oben bleiben.

**2. OxyRail, Wukong Benchmark, Overwatch · 30 min**
- OxyRail starten, „Zurück zu Nightforge“, Wukong starten. Beide beenden, OxyRail über sein Menü.
- Wukong auf hoher Grafik laufen lassen, dann mit FPS-Limit 40 (Optionen › Erweitert). Dabei Einstellungen › Erweitert › „Leistungsanzeige in Spielen“ an.
- Wukong noch einmal (FPS-Limit „Automatisch“), beenden, Leistungsanzeige aus. Overwatch bis ins Menü.
- Achten: Läuft 40 gleichmäßiger als 60?

**3. Deliver Us Mars · 15 min · gleich nach 2**
- Startseite: Epic-Karte unten rechts mit Bild, darunter „Nächste Woche“? Mit dem Pad ↓ und → erreichbar?
- Spielen, im Hauptmenü nach 10 s „Spiel beenden“, wieder Spielen.
- Pad je 1–2 min weglegen: im Menü, in einer Zwischensequenz, bei offenem Controller-Menü.
- Achten: Blitzt zwischen zwei Ladebildschirmen die Bibliothek auf?

**4. My Time at Sandrock, erster Start · 15 min** · vorher [SANDROCK-VORAB.md](SANDROCK-VORAB.md)
- Nur Spielen drücken und warten, bis du im Spiel bist; nichts beenden. „Startet nicht?“: „Weiter warten“.
- Stand nach dem Nachtlauf: dxmt und dxvk stürzen ab (Sprung auf 0 aus `GfxPluginNVIDIAReflex.dll`), d3dmetal läuft (58 FPS). Das neue Mittel („nvidia-reflex“, nvapi64 und nvngx aus, nur auf DXMT und DXVK) trägt: Am 21.12. um 14:42 kam im Spieletest nach einem Absturz das Bild auf dxmt, danach fest 60 FPS. Für dich bleibt das Spielen auf DXMT: Bild, Ton und Controller.
- Neu und bestätigt (21.12. 18:06, Bau d2fb3e56): Nightforge erkennt `GfxPluginNVIDIAReflex.dll` vor dem ersten Start und hält nvapi64 und nvngx auf DXMT und DXVK gleich draußen. Mit leerem Gedächtnis des Spiels kam der Erststart ohne den einen Absturz nach 27 s auf dxmt ins Bild, im Protokoll steht „brings Unity's Reflex module“. Ein Spiel, dessen Weg schon trägt, startet unverändert.
- Nach dem Einspielen der Regel-Fassung (Abhilfe als Regel der Liste, `claude/offen-1221-04`): Sandrock startet wie vorher, dasselbe Rezept, kein „its way was proven with another recipe“ im Protokoll; die Zeile lautet jetzt „… brings GfxPluginNVIDIAReflex.dll (rule reflex-module): nvapi64, nvngx stay unloaded on dxmt“ (macht der Koordinator).
- 10 min mit dem Pad spielen. Achten: Bild, Ton, Pad in Ordnung?
- **Bestätigt 22.12. 00:36 (Bau 1bfe4910, Spieletest des Koordinators):** dasselbe Rezept, dxmt, Bild nach 19,2 s, kein Absturz, „rule reflex-module“ und „remedy apple-nvapi“ im Protokoll, kein „proven with another recipe“.

**5. Dead Island 2 am Fernseher · 20 min**
- Fernseher anschließen, Konsolenmodus annehmen. Ton vom Fernseher? Schrift von der Couch lesbar, mit „Größere Schrift“ (Einstellungen › Erweitert) deutlich größer?
- Optionen › Erweitert › Grafikweg „D3DMetal“, Sichern, Spielen. Nach dem Absturz 1 min warten, „Spiel beenden“.
- Grafikweg „Automatisch“, Sichern, Spielen, ein paar Minuten nur mit Pad.
- Achten: Mauszeiger im Bild? Nightforge danach ganz im Vollbild, ohne Menüleiste?

**6. Far Cry 3 · 15 min**
- Spielen. Zeigt Ubisoft Connect ein Anmeldefenster: anmelden. Kurz spielen, beenden, noch einmal Spielen.
- Achten: Fenster mit Zeiger und Tastatur bedienbar? Sagt Steam beim zweiten Mal, das Spiel laufe noch?
- **Koordinator 22.12. 00:41 (Grafikweg kurz auf „Automatisch“, danach zurück auf DXVK):** Die Automatik wählt dxmt, `nvapi` bleibt draußen. Ubisoft Connect startet, meldet sich selbst über Steam an (eigenes Protokoll: „Login Type: ticket, platform: Steam“), zeigt ein Fenster von 714×454 und startet das Spiel nicht. Nach knapp 3½ min habe ich Ubisoft Connect beendet; Nightforge schrieb „its launcher ended without starting it“, der Weg bleibt. Am 13.12. mit DXVK endet Ubisoft Connects Protokoll an derselben Stelle, es liegt also nicht am Grafikweg. Was das Fenster will, kann nur Thomas sehen: das ist dieser Punkt.

**Optional**
- Am Fernseher Dying Light: Kommt „Das Vollbild verdeckt das Spiel“? Danach Konsolenmodus aus: Ton zurück?
- Far Cry 3 › Optionen › Erweitert am Fernseher, „Größere Schrift“ an und aus: etwas abgeschnitten?
- Lädt Hogwarts Legacy im Hintergrund: Spielen. Macht das Update dort weiter?
- Danach den Mac ein paar Stunden am Netzteil stehen lassen, Nightforge offen, „Games“ dran.

---

Alles, was für 0.4 gebaut ist und noch keine Runde am Mac gesehen hat. Basis ist `claude/livetest-04` auf 0f7e8777 (der Stand,
aus dem 0.3.7 wurde; 0.3.7 ist am 8.12.2026 veröffentlicht, der Zweig ist danach mit `main` zusammengeführt). Was dort läuft und
bei der Live-Runde vom 8.12. gesehen wurde, steht in [LIVETEST-0.3.7.md](LIVETEST-0.3.7.md).
Zeiten sind Schätzungen. Je Baustein: Zweig und letzter Commit, was er braucht, die Schritte, **Sehen:** und die offenen
Wahlen für Thomas. Die Schritte sind aus den Unterlagen der Zweige übernommen (`docs/TODO.md`, `docs/ENTWURF-*.md`,
`docs/probes/`), nichts davon ist hier neu erfunden.

Protokoll für alle Punkte: `~/Library/Application Support/Nightforge/Logs/wine.log`.

## Vorab ohne Spiel (vor dem Einspielen bzw. direkt danach)

Prüft, dass jede Komponente mit der sauberen Umgebung (`CleanEnvironment.swift`) noch startet und arbeitet, ohne dass ein Spiel
startet. Es wird nichts gekauft, geladen oder abgemeldet. Alle Befehle lesen nur. Protokoll: `~/Library/Application Support/Nightforge/Logs/wine.log`
(Nightforges eigene Zeilen beginnen mit `info:  [nightforge] `). Merke dir vor dem Öffnen die Zeilenzahl, dann zeigt `tail` nur Neues:

```bash
LOG="$HOME/Library/Application Support/Nightforge/Logs/wine.log"
N=$(wc -l < "$LOG"); echo "$N"        # vor dem Öffnen von Nightforge
tail -n +"$((N+1))" "$LOG" | grep '\[nightforge\]' | cut -c1-160    # danach
```

**Die Zeile „Environment: …“** (`CleanEnvironment.swift:94`, geschrieben von `App.swift:65` einmal je Nightforge-Start): sie erscheint
nur, wenn Nightforge aus einer Shell gestartet wurde, und nennt Zahl und Namen der Variablen, die nicht weitergehen („CLAUDE_* (33)“),
nie Werte. Aus dem Dock, per `build.sh --install` und per `scripts/install.sh` (beide öffnen jetzt mit `env -i`) fehlt sie. Fehlt sie nach
dem Einspielen, ist das richtig. Steht dort noch `CLAUDE_*`, wurde Nightforge aus einer Sitzung geöffnet.

```bash
grep '\[nightforge\] Environment:' "$LOG" | tail -3 | cut -c1-200
```

**Ein Windows-Steam vom alten Stand behält seine alte Umgebung** bis zu seinem nächsten Neustart. Nightforge startet es wegen der
Umgebung nicht neu: `steamConfigSignature` (`Engine.swift:207`) enthält sie nicht, und `ensureSteamRunning` (`Engine.swift:3181`) lässt ein
laufendes Steam bei gleicher Signatur in Ruhe. Neu startet es nur, wenn sich eine Einstellung ändert („Steam restarts in the background:
Steam's session settings changed“, `Engine.swift:3423`; ein beendetes laufendes Steam nennt „Steam ends: <Grund>“, `Engine.swift:3524`) oder
bei den Gründen, die `restartSteamInBackground` und `stopSteam` nennen (Motorwechsel, Laufwerkszug, Spiel mit anderem msync/Retina/D3DMetal).
Ob das Steam alt ist, sieht man an seiner Startzeit gegen den Einspielzeitpunkt: ist sie früher und steht nach dem Öffnen weder „The Windows
Steam starts in the background“ noch „Steam ends“ im Protokoll, läuft es noch mit der alten Umgebung. Mit der neuen sicher: Steam einmal
über Nightforge beenden lassen (zum Beispiel durch einen der Gründe oben) oder den Mac neu starten.

```bash
ps -axo lstart=,command= | grep -i '[s]team\\steam.exe' | cut -c1-60    # Startzeit des Windows-Steam
grep -E '\[nightforge\] (Steam ends|Steam restarts)' "$LOG" | tail -5 | cut -c1-160
```

### Steam für Windows (unter Wine)

1. **Handlung:** Nightforge öffnen. `startBackgroundSteam` (`LibraryModel.swift:3362`) ruft `ensureSteamRunning` auf; ohne laufendes Steam startet
   es hier im Hintergrund (`-silent`). Liegt ein altes Steam schon da, passiert nichts (siehe oben). Kein Spiel.
2. **Geklappt:** `The Windows Steam starts in the background at HH:MM:SS` (`Engine.swift:3795`), danach läuft `steam.exe` (der `ps`-Befehl oben), und
   nach etwa zwei Minuten steht keine Zeile „Steam didn't come up …“ dazu. Ein ausdrückliches „Steam ist oben“ gibt es nicht.
3. **Scheitern:** `Steam didn't come up on engine …` (`LibraryModel.swift:3469–3474`), `Steam's Wine session came up without Wine's network driver`
   (`:3430`), `Steam isn't signed in after … s` (`:5470`, nur beim Spielstart). Im Bild: Wine-Fehlerfenster oder ein Steam, das nie als Prozess erscheint. Hält Steam für Mac das Konto, steht stattdessen `Steam switch: the Windows Steam waits …` (`Engine.swift:3792`): das ist kein Fehler.
4. **Zusätzlich ohne Spiel:** Einstellungen › Launcher › Steam › Verwalten › „Open Steam“ zeigt das Windows-Steam-Fenster (`openSteam`, `LibraryModel.swift:7634`).

```bash
tail -n +"$((N+1))" "$LOG" | grep -E 'Windows Steam starts|Steam didn.t come up|Steam switch|network driver' | cut -c1-160
```

### Steam für Mac

1. **Handlung:** Eine reine Prüfung ohne Spiel gibt es nicht. Nightforge startet Steam für Mac von selbst nur, wenn ein Mac-Download wartet
   (`afterScan`, `LibraryModel.swift:3183`), und sonst beim Spielstart oder bei der Einrichtung. Ohne Mac-Download bleibt dieser Punkt offen.
2. **Geklappt:** Ein Prozess `steam_osx` läuft, `~/Library/Application Support/Steam/logs/` bekommt neue Zeilen. Nightforge schreibt dazu nichts in
   `wine.log`. Steam für Mac startet Nightforge über `NSWorkspace.openApplication` (`MacSteam.swift:256`), ohne Nightforges Umgebung: die saubere
   Umgebung ändert an ihm nichts, nur an den Hilfsprogrammen (`MacSteam.run`).
3. **Scheitern:** Steam öffnet nicht oder bleibt ohne Anmeldung; im Protokoll `Steam asks in a dialog of its own, its windows: …` (`MacSteam.swift:283`) nur,
   wenn Nightforge sein Fenster nach vorn holt.

```bash
pgrep -lf steam_osx | cut -c1-80; ls -t "$HOME/Library/Application Support/Steam/logs" | head -3
```

### legendary (Epic)

1. **Handlung:** Nightforge öffnen (oder wieder nach vorn holen, höchstens alle 15 Minuten, `LibraryModel.swift:523–546`): die Bibliothek wird mit
   `legendary list --json --platform Windows` aktualisiert (`EpicStore.swift:449`). Sofort: Einstellungen › Launcher › Epic › Verwalten › „Try Again“
   (nur sichtbar, wenn Epic „Nicht erreichbar“ zeigt). Kein Spiel, kein Download.
2. **Geklappt:** Nightforge schreibt dazu keine `[nightforge]`-Zeile, und legendary schreibt kein Protokoll bei `list`. Erkennbar: Die Karte Epic zeigt „Angemeldet“ mit
   Spielzahl, und `Epic/library.json` hat eine neue Änderungszeit.
3. **Scheitern:** Die Karte zeigt „Nicht erreichbar“ mit „Couldn't reach Epic Games“ (`EpicStore.swift:459`) oder „Abgemeldet“. Ohne Netz ist das
   Netz die Ursache, nicht die Umgebung; Gegenprobe: dieselbe Karte nach einem Neustart aus dem Dock.

```bash
ls -l "$HOME/Library/Application Support/Nightforge/Epic/library.json"; date
```

### gogdl (GOG)

1. **Handlung:** dieselbe Aktualisierung wie bei Epic (`GOGStore.refresh`, `GOGStore.swift:240`). gogdl läuft dabei nur, wenn der gespeicherte Token abgelaufen
   ist (`gogdl auth`, `GOGStore.swift:36`); sonst fragt Nightforge GOGs Schnittstelle selbst, ohne gogdl. Ein Lauf von gogdl ist also nicht
   erzwingbar, ohne etwas herunterzuladen oder abzumelden; er kommt, sobald der Token (rund eine Stunde) abgelaufen ist und Nightforge aufgerufen wird.
2. **Geklappt:** Karte GOG „Angemeldet“ mit Spielzahl, `GOG/library.json` neu. gogdl schreibt kein Protokoll, solange es klappt.
3. **Scheitern:** „Nightforge's GOG helper didn't start“ (`GOGStore.swift:255`) auf der Karte; dazu schreibt Nightforge `GOG/Logs/auth.log`
   (`GOGDL.swift:49`, ohne Tokens). Das ist das Zeichen, dass gogdl mit der sauberen Umgebung nicht anläuft. „Couldn't reach GOG“ ist das Netz.

```bash
ls -l "$HOME/Library/Application Support/Nightforge/GOG/library.json" "$HOME/Library/Application Support/Nightforge/GOG/Logs/auth.log" 2>&1 | cut -c1-140
```

### Battle.net (Mac-Client, `--exec`)

1. **Handlung:** Einstellungen › Launcher › Battle.net › Verwalten › „Open Battle.net“ zeigt den Client (`BattleNetClient.show`, `Launchers.swift:254`). Den Client
   startet Launch Services, nicht Nightforge; er trägt Nightforges Umgebung nicht. Mit Nightforges Umgebung läuft nur der zweite Start mit `--exec=launch …`
   (`BattleNetStart.swift:216`, `DetachedProcess` mit der sauberen Umgebung), und den gibt es nur für einen Spielstart. Ohne Spiel ist `--exec` nicht prüfbar.
2. **Geklappt (Client):** In `~/Library/Application Support/Battle.net/Logs/battle.net-*.log` stehen `Account manager state has changed to: Ready` (angemeldet)
   und `GameController initialization complete` (bereit für Befehle). Nightforge schreibt dazu nichts in `wine.log`. Die Logs enthalten Mailadresse und Land: nur nach
   diesen festen Zeilen suchen, nichts anderes anzeigen.
3. **Scheitern:** Der Client öffnet sich nicht, oder es steht dort `UAuth: browser state changed: Login` zuletzt (dann will er die Anmeldung).

```bash
grep -h -o -E 'Account manager state has changed to: Ready|GameController initialization complete|Shutting down GameController' \
  "$HOME/Library/Application Support/Battle.net/Logs/"battle.net-*.log 2>/dev/null | sort | uniq -c
```

## Liste für Dienstag, 15.12.

Testbau `claude/testbau-dienstag-04` (Stand siehe `docs/TODO.md`, Abschnitt „Testbau Dienstag 15.12.“). Er enthält den Bau von
Montag (`claude/epic-filter-04`, 3dd0de61, eingespielt, nicht getestet) und dazu die saubere Umgebung, die Wärme-Regel, Wege aus
Mac-Berichten, mitwachsende Schalter am Fernseher und die Erkennungsregeln über die Liste. Rückweg ist 3dd0de61. Vor Thomas'
Runde prüft Heinzel ohne Spiel, dass Steam, Epic, GOG und Battle.net laufen (Abschnitt „Vorab ohne Spiel“ oben). Vorher:
Laufwerk „Games“ eingehängt, Netzteil, DualSense geladen, Fernseher mit AV-Receiver am Mac. Pflichtpunkte zuerst, je Spielstart
sind mehrere Punkte gebündelt; zusammen gut eine Stunde.

**Pflicht**

1. **Ohne Spiel, am Fernseher (10 min).** Mac mit dem Fernseher verbinden, Nightforge vorn.
   - Kommt die Frage nach dem Konsolenmodus, einmal für diesen Fernseher (J2)? „Konsolenmodus“ wählen.
   - Wechselt der Ton auf den Fernseher, auch wenn Kopfhörer gewählt waren (J5)?
   - Ist die Schrift von der Couch lesbar? Macht der Schalter „Größere Schrift“ sie sichtbar größer (J6)? In den Einstellungen
     wachsen die Schalter mit, und „Sprache“, „Mac wach halten“ und „Nach dem Start“ sind am Fernseher Knopfreihen: mit dem Pad
     erreichbar, links/rechts wählt, A schaltet einen Schalter (J6).
   - Battle.net: kostenlose Spiele als Karten, StarCraft II nicht als Update; das Steam-Symbol in der Menüleiste öffnet kein
     schwarzes Fenster ([LIVETEST-0.3.8.md](LIVETEST-0.3.8.md), Punkte 13 bis 16).
2. **Far Cry 3 (Steam mit Ubisoft Connect, 20 min).** Erst das Grafik-Blatt des Spiels mit „Erweitert“ öffnen: nichts
   abgeschnitten (J6). Dann „Spielen“: Startet Steam aus Nightforge? Der Vorhang wartet auf Ubisoft Connect, ein Anmeldefenster
   lässt sich bedienen, der Grafikweg wechselt nicht wegen Ubisoft Connect (H3, Teil „Seit Paket 7“).
3. **Dead Island 2 (Epic, mit Pad am Fernseher, 20 min).** Spielen, bis Bild da ist.
   - Kein Mauszeiger im Bild, solange das Pad spielt (J4).
   - Leistungsanzeige im Controller-Menü umschalten: wirkt ab dem nächsten Start (I1).
   - Großes Overlay öffnen: die Kachel „Grafik“ zeigt „Automatisch“ und „Am schnellsten“. Umschalten (links/rechts oder A):
     die Zeile „Gilt ab dem nächsten Start.“ steht da, das Spiel läuft unverändert weiter. Nach dem Schließen zeigt das
     Optionsblatt des Spiels dieselbe Wahl. Steht das Spiel auf „Eigene“, zeigt die Kachel „Eigene“ mit einer Zeile dazu und
     ein Druck ändert nichts.
   - Stürzt es ab oder bleibt das Bild schwarz: 1 min nichts drücken. Nightforge erkennt es (H1, H12), der nächste Start nimmt
     einen anderen Weg.
   - Danach: Nightforge wieder im Vollbild, ohne Menüleiste (J1).
4. **Dying Light (Mac-Fassung, 5 min).** Starten, laden lassen. Kein Hinweis „Vollbild verdeckt das Spiel“ (H5).
5. **Konsolenmodus verlassen (2 min).** Der Ton geht zurück auf die vorige Ausgabe. Hast du im Modus selbst Kopfhörer gewählt,
   bleiben sie (J5).

**Optional, nach Zeit:** ein Unity-Spiel (OxyRail oder GTFO) ohne Fehlalarm beim Beenden (H12); Ladebildschirm und Overlay je
2 min ohne Eingabe, keine Zeile „shows a still picture“ (H12); Epics Gratisspiel: kurz nach dem Start steht in `wine.log` „Epic free games: asked …, 1 free now, 1 next“
und `Caches/Nightforge/EpicFree` entsteht (das Cover liegt als `epicfree.…_cover.jpg` in `Caches/Nightforge/Artwork`, alte `cover-*.jpg` im Ordner `EpicFree` sind weg); die Karte unten rechts zeigt Skull and Bones Deluxe Edition mit „Gratis bis Donnerstag, 17. Dezember“,
„Danach: ein Überraschungsspiel“ und dem Knopf „Im Epic Store öffnen“ (öffnet die Seite im Browser); die Karte auf der Startseite ist mit dem Pad erreichbar (↓ zu den Knöpfen, → zur Karte); mit einem echten nächsten Angebot und genug Platz (hohes Fenster, 1080p ohne große Schrift) steht darunter die zweite Karte „Nächste Woche“ oder „Demnächst gratis“ mit „Ab …“, die Zeile „Danach“ fehlt dann, ↓ erreicht sie; ein PunkBuster-Spiel (H11); Deliver Us Mars (H4); Batman: Arkham Asylum (H6);
Block A3 bis A9 und B bis G; Deliver Us Mars oder ein anderes
DirectX-Spiel am Fernseher (1920×1080, ohne Skalierung): im Spiel-Blatt „Am schnellsten“ wählen, spielen. MetalFX bleibt aus
(Protokoll: „MetalFX off“), die Bildrate ist nicht niedriger als vorher; am Mac-Schirm bleibt es bei „Am schnellsten“ an.

Neu seit Montag, nur nachsehen (je 1 min, ohne eigenen Spielstart): im Protokoll nach dem Öffnen „File detection: rules built
in (n)“ (H11); bei einem Spiel mit DirectX 12 neben Vulkan oder OpenGL und einem D3DMetal-Bericht die Zeile „… on its ladder as a
later way, added: …“ (H13); D3DMetal-Blatt in den Einstellungen: „Von Nightforge laden“ ist da (nicht drücken). Wird der Mac
beim Spielen sehr warm, steht auf der Spielseite „Dein Mac ist gerade sehr warm. Spiele laufen dann langsamer.“, und beim nächsten
Start „Frame pacing: the last session ran hot, not learned from“.

Was Thomas danach entscheidet: ob 1,35 und 1,6 als Schriftgrößen passen; ob Nightforge nach einem erkannten Absturz selbst
schließt und sofort den nächsten Weg startet (Plan § 10, Frage 4); ob Nightforge übrig gebliebene Starter beendet (H3); ob
Nightforge für „Hohe Leistung“ im Release je Spielstart einmal `pmset -g` lesen darf (`docs/TODO.md`).

## Was bereitzulegen ist

- Netzteil, Bildschirm entsperrt (`caffeinate -d`), Laufwerk „Games“ eingehängt, DualSense geladen, Maus oder Trackpad.
- Ein Fernseher oder AV-Receiver für „Aussehen aus 3 m“ und die Lautstärke über HDMI (Overlay, Block A3).
- Installierte Spiele: Black Myth: Wukong Benchmark Tool, OxyRail, Overwatch (Overlay-Kosten, nur beobachten), je ein
  Epic- und ein GOG-Spiel, dessen Update wirklich wartet (Block A6), Project Zomboid (Mac) optional.
- Für Block C: „Game Porting Toolkit 4.0 beta 3“ als .dmg von Apple in „Downloads“ (Apple-Konto, wie in der 0.3.7-Liste).
- Für Block A5 ein frisches Benutzerkonto auf diesem Mac (Abmelden stört nichts, solange nichts läuft).
- Für Block D: Quest 3, eigenes 6-GHz-Netz, die Spiele aus den Messlisten (Mafia II, Witcher 3, Red Dead Redemption 2,
  Palworld, 7 Days to Die) und Platz zum Laden, falls sie fehlen. Das Laden entscheidet Thomas.
- Für Block F: das Netzteil des Macs (am 14-Zoll-Gerät 96 W oder mehr), ein externer Schirm ohne Retina (1080p, nicht
  skaliert) für F5, ein Terminal neben dem Spiel für `ps` und `pmset -g therm`.

### Reihenfolge

1. Die Pflichtrunde der 0.3.7-Liste ist am 8.12. gelaufen; was offen blieb, steht in `docs/TODO.md` unter „Live-Runde 8.12.“ (Wukong-Absturz, Wahl D3DMetal 4).
2. **Block A** mit einem Testbau (siehe „Testbau“), zusammen gut zwei Stunden. Innerhalb: erst alles, was Steam und
   Spiele startet (A1 bis A4, A6, A7), dann A5 (neues Konto) und zuletzt A8 (Abmelden, Neustart).
3. **Block B** (Pakete, die erst gebaut werden müssen): erst wenn die Pakete da sind (Push und Workflow, nur mit Thomas' OK).
4. **Block C** und **D** sind Messrunden von je ein bis zwei Stunden und lassen sich auf eigene Tage legen.
5. **Block E** (Entscheidungen am Tisch, ohne Testbau) passt an den Anfang oder in eine Pause: Was dort gewählt wird,
   bestimmt, was als Nächstes gebaut wird.
6. **Block F** (Messrunde Leistung, gut drei Stunden, teilbar) geht mit dem Testbau aus Block A; F3 passt zu C1, F1 zu B2.
   F4 braucht 45 Minuten am Stück am Netzteil und einen Mac, der vorher 10 Minuten geruht hat.
7. **Block H** (Smarter Start, gut 1,5 Stunden) erst, wenn die Pakete 1–5 aus `docs/ENTWURF-SMARTER-START.md` im Testbau sind;
   H7 startet nichts und geht jederzeit mit eingehängtem Laufwerk.
8. **Block I** (Leistungsanzeige im laufenden Spiel, gut 30 min): I1 und I4 bis I8 gehen mit jedem Testbau dieses Zweigs, I2, I3 und I9
   erst mit einer `winemetal.so`, die den neuen DXMT-Patch hat (wie Block B: bauen nur mit Thomas' OK).

Immer zuerst `ps` auf ein zweites Nightforge prüfen und den Testbau über seinen Pfad öffnen (nicht über `open -b`).

## Testbau

**Stand 12.12.2026:** Zweig `heinzel/testbau-04`, Code auf babeb833 (Grundlage `claude/epic-suche-038`, also 0.3.8 mit
Battle.net Stufe 1 und 2, Epic-Fremdlaunchern und Epic-Suche, alles hinter Schaltern). Gebaut, nicht eingespielt, nicht am
Bildschirm gesehen. Ergebnis der Kette: 141 Swift-Reihen und 383 Python-Tests grün.

**Drin**, in dieser Reihenfolge zusammengeführt: `menue-umbau-04`, `messlauf-04`, `startoption-zeile-04`, `blitzer-04`,
`macos-fragen-04`, `powermenue-04`, `overlay-glasblatt-04`, `plan04-0712-04`, `ohne-live-0712-04`, `d3dmetal4-messen-04`,
`start-schneller-04`, `overwatch-dxmt-04`, `profilweg-04`, `vr-prototyp-04`, `speicher-vorbereiten-04`, `konsolenstart-04`.

**Fehlt, mit Absicht:** `shader-tempo-04` (eigener Testbau für die Shader-Messung), `klassiker-bau-04`, `vkd3d-kk-04`,
`wined3d-wow64-04`, `profile-top50-04`, `fix7-neu-pruefen-04`.

**Wo die neuen Schalter nach dem Menü-Umbau liegen** (die Blöcke unten sind teils vorher geschrieben):

- „Epic-, GOG- und Steam-Spiele aktuell halten“: Einstellungen › Allgemein.
- „Beim Anmelden öffnen“ (`konsolenstart-04`): Einstellungen › Controller.
- D3DMetal 4 je Spiel: Optionen des Spiels › Erweitert.

**Braucht noch ein Paket:** `ohne-live-0712-04` und `overwatch-dxmt-04` wirken erst mit neu gebauten Paketen (Block B).

---

## Block A: ein Testbau, Steam und Oberfläche

### A1. Startoption auf der Spielseite (8 min)

Zweig `startoption-zeile-04` (b44a5662), baut auf `steam-pad-wahl-04`. Braucht den Testbau, Steam für Windows, Wukong
Benchmark Tool und OxyRail; optional Project Zomboid (Mac).

- [ ] Wukong Benchmark: auf der Spielseite steht die Zeile „Startoption … · Ändern …“. „Ändern …“ öffnet ein Glasblatt mit
  einer Zeile je Option (Steuerkreuz wählt, Ⓐ übernimmt, Ⓑ zurück). `-saferender` wählen, Spielen. **Sehen:** keine Frage
  von Steam, der Benchmark läuft mit der Option; im `wine.log` kein `ShowLaunchOption`.
- [ ] OxyRail, „Repair Launch“ wählen. **Sehen:** Start ohne Frage; die Wahl bleibt beim nächsten Start.
- [ ] Wieder die erste Option wählen. **Sehen:** nichts bleibt gemerkt; Spiele mit nur einer Option zeigen die Zeile nicht.
- [ ] Nach einer Option mit anderem Programm als Steams erster: im `wine.log` steht „the chosen option starts X, not Steam's
  first Y“; ein schwarzes Bild oder Absturz danach heißt, der Weg passt nicht zur Option (Messpunkt aus dem Entwurf).
- [ ] Konsolenmodus-Frage zum ersten Mal beantworten (nur mit Pad, Erlaubnis „Bedienungshilfen“ noch nicht erteilt; sie kommt
  nur, wo die Defaults `console.modeAsked` und `console.accessAsked` noch fehlen, etwa in einem neuen Konto).
  **Sehen:** nach Ⓐ ein zweites Blatt „Auch in Steams Fenstern?“; Ⓑ „Später“ fragt nicht wieder. Ohne Erlaubnis und mit
  Pad in der Hand sagt die Leiste bei einer Steam-Frage „Für den Controller einmal erlauben: Einstellungen › Controller“.

**Wahlen für Thomas:** Punkt 2 (Probe „Weg B“ an einer Frage des Windows-Steam) und Punkt 5 (Tippen) in
`docs/ENTWURF-STEAM-PAD.md` sind noch offen. Dort steht auch, dass der Vollbild-Schalter für Unity-Mac-Fassungen bei
Steam für Mac eine Rückfrage auslöst (nicht in diesem Zweig geändert).

### A2. Blitzer und Nachlauf (10 min)

Zweig `blitzer-04` (93b16bb9). Braucht ein Steam-Spiel mit dem Pad, Wukong Benchmark. Der Zweig ändert `wrapper/hide-steam-dock.m`; ein Steam-Neustart beim ersten Start ist deshalb zu erwarten (nicht belegt).

- [ ] Ein Steam-Spiel nur mit dem Pad starten. **Sehen:** kein Mauszeiger auf dem stehenden Vorhang, sobald das Spiel vorne
  ist; fragt das Spiel, Steam oder macOS etwas, bleibt er.
- [ ] Wukong normal beenden. **Sehen:** das Dock-Symbol ist etwa 10 s nach dem letzten Fenster weg; `wine.log`:
  „no window left for 10 s“. Ein minimiertes Spiel behält es.
- [ ] Optional, über den Koordinator: Probe `docs/probes/nachlauf-sample/` (nur lesend) für die 48 s, die Wukong nach dem
  Fenster noch braucht.

### A3. Großes Overlay, Glasblatt-Leiste (15 min)

Zweig `overlay-glasblatt-04` (7aa38b1d). Braucht den Testbau, MacBook und Fernseher, Overwatch zum Beobachten der Kosten.

- [x] *(überholt, 24.12.)* (a) L3+R3 am MacBook und am Fernseher. **Sehen:** Leiste rechts über die ganze Höhe, etwa ein Drittel der Breite,
  aus 3 m lesbar, das Spiel links gedämpft sichtbar; die Naht an der Kante läuft und steht bei „Bewegung reduzieren“ still.
- [ ] (b) Kosten: Metal-HUD oder `powermetrics` bei offenem Overlay über einem weiterlaufenden Online-Spiel (Overwatch), mit
  und ohne Naht. **Sehen:** kein spürbarer Mehrverbrauch; der Entwurf nennt die Kosten als nicht gemessen.
- [ ] (c) Lautstärke mit dem Pad: links/rechts ein Sechzehntel, Ⓐ stumm. **Sehen:** am MacBook ändert sie sich; am
  AV-Receiver über HDMI fehlt die Karte (erwartet). Ein Klick auf die Karte ändert die Lautstärke nach der Seite, stumm bleibt Ⓐ.
- [x] *(überholt, 24.12.)* (d) Bildrate 30 / 60 / ohne Grenze wählen, Spiel neu starten. **Sehen:** `wine.log` nennt die neue Grenze, die
  Spieloptionen zeigen „Eigene“; die Karte fehlt bei Mac-Spielen, WineD3D und Spielen mit Cheat-Schutz auf D3DMetal.
- [ ] (e) Foto mit und ohne die Freigabe „Bildschirmaufnahme“. **Sehen:** mit Freigabe eine Datei im Bildschirmfoto-Ordner
  und eine Zeile in der Karte (4 s); ohne nur ein Satz, keine Abfrage von macOS.
- [ ] (f) Download-Karte während eines Steam-Downloads. **Sehen:** Stand, Restzeit, wie viele noch.
- [ ] Mit Pad: jede Karte erreichbar (OV1), die Lautstärkekarte fehlt, solange das Spiel woanders spielt (OV2).

**Wahlen für Thomas:** keine offene Variante (Glasblatt-Leiste gewählt am 23.11.). Offen laut Entwurf: ob ein kurzer Klang
nach dem Ändern der Lautstärke nötig ist (nicht gebaut); die Bildrate live im Spiel für D3DMetal ist nicht Teil dieses Zweigs.

### A4. Power-Menü: Probe und Wahl (10 min)

Zweig `powermenue-04` (6acd33f0), nur Proben und das Board `docs/entwuerfe/powermenue/`, kein App-Code. Braucht den Pad und
Nightforge, Finder und ein Spiel zum Vordergrund; bei A4 kein Neustart des Mac.

- [ ] `docs/probes/power-menu/run.sh home 300` im Terminal, Pad einschalten. Nightforge vorne: Home-Taste kurz, dann 2 s
  halten. Dasselbe mit Finder vorne und mit einem Windows- und einem Mac-Spiel vorne. **Sehen:** was die Probe je Druck
  meldet, ob eine App geholt wird, ob eine Hintergrund-App das Pad hört (Vergleich mit Ⓐ).
- [ ] Nur mit Thomas' OK in den Systemeinstellungen den langen Druck auf „Nightforge öffnen“ bzw. „Aus“ stellen und die
  drei Läufe wiederholen (die Probe ändert nichts).
- [ ] Optional: Automation für `loginwindow` einmal echt beantworten (`askUserIfNeeded: true` nur für `rrst`, kein Ereignis
  senden, danach erneut mit `false` abfragen, erwartet 0). Legt einen Eintrag in „Datenschutz & Sicherheit“ an.

Bekannt aus der Probe vom 29.11.: Neustart und Ausschalten über `loginwindow` brauchen die Erlaubnis „Automation“
(−1744), der Ruhezustand (`pmset sleepnow`, gibt es als Eintrag im kleinen Menü seit 0.3.3) nicht.

**Gewählt 23.12.:** Blatt A in der Mitte, gebaut auf `claude/ein-aus-04`. Live:

- [x] 23.12. 19:43 mit 0ac85827, per Klick: Knopf neben der Uhr, Blatt in der Mitte, die Frage im selben Blatt, „Abbrechen“ schließt es.
- [ ] ⧉ am Pad, M an der Tastatur: dasselbe Blatt. Hoch und runter wählt, Ⓑ oder Esc schließt, der Rahmen steht
  danach wieder, wo er war. Am Fernseher aus 3 m lesbar.
- [ ] „Nightforge neu starten“: Steam endet, Nightforge kommt wieder. „Mac schlafen legen“ legt ihn ohne Nachfrage schlafen,
  nach dem Aufwachen ist das Blatt weg.
- [x] 23.12.: Während eines Downloads ist „Mac schlafen legen“ grau und sagt warum. Oben in den Einstellungen steht „Launcher, 4 von 4 angemeldet“.
- [ ] Während eines Spiels fehlt der Knopf.
- [x] 23.12. 19:59 (94b9d3c0): Beim Beenden mit laufendem Steam-Download steht „Steam lädt erst zu Ende und fährt dann herunter.“
- [ ] Ein Store meldet sich ab: Punkt am Zahnrad, sein Name oben in den Einstellungen.

Für Mac-Neustart und Ausschalten fehlt `NSAppleEventsUsageDescription` in der Info.plist, sie müsste vor dem Bau mit einem Satz hinein.

### A5. Fragen von macOS vorab (15 min, neues Benutzerkonto)

Zweig `macos-fragen-04` (a70437eb). Braucht den Testbau im neuen Konto, nichts zurücksetzen (eine frische Frage zeigt macOS
nur, wo noch nicht geantwortet wurde).

- [ ] Erststart, „Los geht's“ mit der Maus. **Sehen:** „Nightforge Helper“ fragt nach dem lokalen Netzwerk bei der
  Einrichtung; im Log „Local network: …“.
- [ ] Einrichtung zu Ende, ein Windows-Spiel starten. **Sehen:** kommt noch eine Frage (für „Nightforge Game“), und wann?
- [ ] Eine Mac-Version zum ersten Mal mit dem Pad starten. **Sehen:** die Ansage auf dem Vorhang; kommt eine Frage, liegt der
  Zeiger in ihrem Fenster; kommt sie erst im Spiel: Hinweis oben, Zeiger im Fenster, das Spiel nicht verdreht.
- [ ] Einen Download fertig werden lassen, während ein Spiel läuft und Mitteilungen noch nie beantwortet sind.
  **Sehen:** keine Frage.

**Wahlen für Thomas** (`docs/ENTWURF-MACOS-FRAGEN.md`, Abschnitt 4): A. Ansage auf dem Vorhang (A eingebaut, B, C keine);
B. Mikrofon in der Ersteinrichtung abfragen (A, Empfehlung) oder lassen (B); C. Begründungssatz in macOS' Frage, deutsch
und englisch, vorher/nachher steht dort.

### A6. Hintergrund-Updates für Epic und GOG, Buchstaben-Sprung (30 min, mit wartendem Update)

Zweig `plan04-0712-04` (956fe20f). Braucht den Testbau, ein Epic- oder GOG-Spiel mit **wirklich** wartendem Update, am
Netzteil. Der Schalter „Epic-, GOG- und Steam-Spiele aktuell halten“ in Einstellungen › Allgemein ist ab Werk aus.

- [ ] (1) Schalter an: `wine.log` „Background update: … begins“, oben in der Kopfleiste der Ring mit der Zahl der offenen
  Updates, in seiner Liste das Spiel mit Prozent; ist es durch, steht es unter „Fertig“, solange noch ein anderes offen ist.
- [ ] (2) Während des Updates ein anderes Spiel starten. **Sehen:** „called off“, kein `legendary`/`gogdl` mehr in `ps`, das
  Spiel startet normal.
- [ ] (3) Genau das aktualisierende Spiel starten. **Sehen:** „Aktualisieren & spielen“ macht dort weiter, wo es stand.
- [ ] (4) Währenddessen etwas herunterladen. **Sehen:** der Download beginnt nach wenigen Sekunden.
- [ ] (5) Nightforge beenden. **Sehen:** kein `legendary`/`gogdl` bleibt übrig.
- [ ] (6) Netzteil ziehen. **Sehen:** Pause.

**A6b. Steam-Spiele im Hintergrund (T1 aus `docs/recherche/updates.md`, 20 min plus Wartezeit).** Zweig `claude/backlog-b-04`.
Braucht ein Steam-Spiel im Prefix, das selten gespielt wurde (Steam zeigt „Update delayed“) und ein wartendes Update hat.
- [ ] (1) Schalter an (Einstellungen › Allgemein), Steam beenden lassen (oder Nightforge neu öffnen). **Sehen:** in `wine.log` vor dem
  Start „Updates: N Steam games set to update at once, before Steam starts“; in `…/Prefix/drive_c/Program Files (x86)/Steam/steamapps/appmanifest_<id>.acf`
  steht `AutoUpdateBehavior "2"` (vorher „0“; ein Spiel, das du in Steam selbst auf „1“ oder „3“ gestellt hast, bleibt so).
  Hatte Steam ein Update schon auf später gelegt, dazu „Updates: Steam's later update date set to 0 for N games, before Steam starts“
  und im Manifest `ScheduledAutoUpdate "0"` (auch bei einem Spiel auf „2“ ohne offenes Update). Ob Steam es daraufhin sofort lädt,
  zeigt (2); das ist noch nicht belegt. Liegt ein Termin noch in der Zukunft (Steam hat das Update verschoben), hält er die Runde nicht:
  nach 10 min „Steam's look is over, nothing waits“, danach kommen Epic und GOG („Background update: …“) dran.
- [ ] (2) Netzteil, nichts spielen, 2 min warten. **Sehen:** in `content_log.txt` des Steam-Ordners „AppID … scheduler update“ und
  „update started“ **ohne** langes „(Update delayed for … secs)“, das Manifest geht über `StateFlags` 6/1030 zu 4, `buildid` = `TargetBuildID`.
  Das ist T1: bei „2“ lädt Steam sofort, bei „0“ hätte es Stunden oder Tage gewartet.
- [ ] (3) Steam schlafen lassen (30 min ohne Eingabe, `wine.log`: „Steam sleeps“), dann abwarten, bis die Nachschau fällig ist
  (6 h; zum Testen hilft ein wartendes Update). **Sehen:** „Updates: Steam wakes to look for game updates and load them“, danach
  nach höchstens 10 min ohne Update „Updates: Steam's look is over, nothing waits“ und später „Steam sleeps“.
- [ ] (4) Während der Runde ein Spiel starten. **Sehen:** „Updates: Steam's round ends (game)“, das Spiel startet ohne Verzögerung,
  Steam wird nicht beendet. Netzteil ziehen: „round ends (battery)“, Steam schläft nach der gewöhnlichen Regel.
  Während der Runde `pmset -g assertions`: eine Sperre von Nightforge nur, solange Steam ein Update lädt (`StateFlags` 1030), keine bei
  einem, das nur wartet. Ein in Steam angehaltenes oder auf später gelegtes Update hält die Runde nicht: nach 10 min „nothing waits“.
  Lädt Steam nacheinander mehrere Spiele, bleibt die Runde bis zum Ende (höchstens 6 h) und endet 10 min nach dem letzten Laden.
- [ ] (5) Steam für Mac öffnen, dann (3) wiederholen. **Sehen:** der Windows-Steam wird nicht geweckt.
- [ ] (6) Schalter aus, Steam neu starten lassen. **Sehen:** kein Manifest wird mehr geändert.

**A6c. „Aktualisieren“ lädt nur (20 min, mit wartenden Updates).** Zweig `claude/befunde-1221-04`. Braucht ein Windows-Steam-Spiel mit
wartendem Update (am besten eines, das Steam auf später gelegt hat) und, wenn da, eines von Epic oder GOG. Schalter für
Hintergrund-Updates aus.
- [ ] (1) Steam-Spiel, Knopf „Aktualisieren · … GB“ drücken. **Sehen:** kein Vorhang; „Update wartet“, Steam startet einmal neu, dann „Wird
  aktualisiert · N %“, am Ende „Spielen“, das Spiel startet nicht. `wine.log`: „Update of … : the player wants it now, no start“,
  „Updates: Steam starts for …“, „Updates: … is to load at this start of Steam, as the player asked (update behaviour 0 → 2, …)“,
  „Update of … : Steam loads it, N s after the start for it“. **Das ist der unbelegte Teil:** Kommt stattdessen nach 5 min „Steam didn't
  begin“ und der Knopf „Aktualisieren & spielen“, reicht der gelöschte Termin nicht; dann `content_log.txt` aufheben.
- [ ] (2) Während es lädt noch einmal drücken. **Sehen:** „Startet danach. …“ unter dem Knopf; wieder drücken nimmt es zurück; mit
  gesetztem Wunsch startet das Spiel nach dem Update von selbst, der Vorhang kommt erst dann.
- [ ] (3) Dasselbe Spiel über sein eigenes Programm (Dock/Launchpad) öffnen, während ein Update wartet. **Sehen:** lädt ohne Vorhang,
  startet danach.
- [ ] (4) Ein Spiel starten, dann bei einem anderen „Aktualisieren“ drücken. **Sehen:** „Lädt, sobald das laufende Spiel beendet ist.“, Steam
  bleibt stehen, nach dem Spielende geht es los.
- [ ] (5) Ein in Steam angehaltenes Update: „Aktualisieren“. **Sehen:** im Protokoll „pause taken off“, dann lädt Steam es (unbelegt).
- [ ] (6) Nach dem nächsten Steam-Start: „Updates: … has its own update behaviour back (2 → 0)“ im Protokoll und `AutoUpdateBehavior "0"`.
- [ ] (7) Epic oder GOG: wie (1) und (2), ohne Steam. Einmal ohne Netz drücken: der Knopf wird „Spielen“, eine Zeile sagt warum.
- [ ] (8) Alles einmal nur mit dem Controller (Ⓐ auf dem Knopf).
- [ ] (9) Der Ring neben „Launcher n/n“. **Sehen:** auf Startseite, Bibliothek, Spielseite und Launcher-Seite dieselbe Zahl wie Spiele mit
  offenem Update; ohne offenes Update kein Ring. Klick oder Ⓐ öffnet die Liste, Ⓑ schließt sie, Ⓐ auf einer Zeile öffnet die Spielseite.
- [ ] (10) Während Steam lädt, Liste offen lassen. **Sehen:** Prozent und Ring laufen mit, unter dem Bild des Spiels nur der Strich am Fuß;
  „Steam lädt nacheinander“ steht da, sobald zwei Steam-Updates offen sind. Eine Steam-Meldung im Protokoll gibt es dafür nicht.
- [ ] (11) Ein eigenes, noch wartendes Update in der Liste mit „Abbrechen“ zurücknehmen. **Sehen:** es steht wieder ohne „Abbrechen“ unter
  „Warten“, der Knopf auf der Spielseite heißt wieder „Aktualisieren“.
- [ ] (12) Am Fernseher mit großer Schrift: nichts in der Kopfleiste oder der Liste ist abgeschnitten, die Liste rollt mit dem Steuerkreuz.

**A6d. Nach Steams Update kommt keine Frage von selbst (5 min, zusammen mit A6c).** Zweig `claude/update-abbruch-04`. Ein Windows-Steam-Spiel mit
wartendem Update über „Aktualisieren & spielen“ starten (nicht „Aktualisieren“ wie in A6c) und nichts drücken.
- [ ] **Sehen:** Während des Updates bleibt der Vorhang ruhig. Wenn es fertig ist, kommt **keine** Frage „Steam antwortet nicht“, auch nicht kurz. Führt Steam danach sein
  Installationsskript aus, bleibt der Vorhang genauso ruhig, und das Spiel kommt unter dem Vorhang. **In `wine.log`:** zwischen „Start phase: updating“ und „Steam started
  its process“ kein „Overlay up (stuck)“. Eventuell steht dort „Steam sets up … (its install script)“.
- [ ] **B während des Updates** (zweiter Versuch, falls noch ein Spiel ein Update hat): Die Frage zeigt „Steam aktualisiert …“, dann „Zurück zu Nightforge“. Steam lädt weiter,
  das Spiel nach dem Update wird verfolgt: Nightforge kommt nach seinem Ende zurück. Im Startprotokoll steht „called off before the game started“, kein `failed`.

**Buchstaben-Sprung** (5 min), Bibliothek mit Sortierung „Name“:

- [ ] R3 halten, Steuerkreuz oder linker Stick. **Sehen:** von Anfangsbuchstabe zu Anfangsbuchstabe, am rechten Rand die
  Leiste „# A–Z“ (eigener Buchstabe in der Akzentfarbe, leere blass); (1) R3 halten geht am DualSense bequem und der rechte
  Stick scrollt dabei nicht, (2) die Leiste ist im Fenster und am Fernseher lesbar, (3) die Hinweisleiste ist im kleinen
  Fenster nicht zu voll, (4) L3+R3 öffnet im Spiel weiter das Overlay.

**Wahlen für Thomas:** Soll der Schalter für Updates ab Werk an sein, wenn die Live-Punkte bestehen? Offenes Risiko: ein
abgebrochenes Update und danach **offline** gestartet startet ohne Update, auch wenn schon Dateien getauscht sind; ob das
Spiel dann läuft, ist nicht geprüft. Zu „The Forest“ unter T: „The“ zu überlesen hieße, auch die Sortierung zu ändern.
Steam fehlt in diesem Zweig (siehe Bericht des Koordinators).

### A7. Steam mit den Einstellungen des nächsten Spiels, Wukongs Nachlauf (20 min)

Zweig `start-schneller-04` (75173e10). Braucht den Testbau, den Konsolenmodus an und ein Spiel unter „Weiterspielen“ vorne,
dessen Einstellungen vom letzten Start bekannt sind (etwa Wukong Benchmark, D3DMetal ohne AVX).

- [ ] Nightforge beenden (Steam endet), neu öffnen. **Sehen:** im Log „Console mode: Steam starts with the settings … had at
  its last start, the game most likely next“. Dann Ⓐ auf diesem Spiel: **Sehen:** keine Zeile „Steam restarts for …“, der
  Start spart die 20 bis 23 s.
- [ ] Ein anderes Spiel mit anderen Einstellungen starten. **Sehen:** der Neustart wie bisher (Spiel lag nicht vorne).
- [ ] Probe `docs/probes/wukong-nachlauf/run.sh <Ordner>` vor dem Ende des Wukong-Benchmarks starten, dann normal beenden.
  **Sehen:** `watch.tsv` zeigt, ob der Prozess in den 48 s arbeitet (CPU), schreibt oder wartet. Ergebnis ohne Pfade mit
  Benutzernamen ablegen.
- [x] *(überholt, 24.12.)* Optional **QoS A/B** (60 bis 90 min, eigener Termin): vier Reihen zu je drei Starts (Netzteil aus/an, Akku aus/an) mit und
  ohne `defaults write io.github.lordhayne.nightforge gameTest.steamUserInitiated -bool true`, Spiel ohne Anti-Cheat
  (OxyRail oder Valheim), Zeiten aus „Start phases of …“; mit Schalter steht „Steam starts as user-initiated work (test
  switch)“. Spart „an“ deutlich, wird es Nightforges Weg, sonst fliegt der Schalter heraus.

**Wahlen für Thomas:** `docs/ENTWURF-SPIELWECHSEL.md`, Abschnitt 4: Weg 1 (Abfangen von `execve` in `steam.exe`, berührt
Anti-Cheat-Prozesse, braucht vorher eine Probe mit Steam), Weg 2 breit (Steam startet neu, sobald man auf einer Spielseite
bleibt; gebaut ist nur die schmale Form) oder Weg 3 (so lassen).

### A8. Konsolenstart: Nightforge nach dem Anmelden im Vollbild (20 min, Ab- und Anmelden, ein Neustart)

Zweig `konsolenstart-04` (d3e53aa6). Braucht den Testbau (die Zusammenführung braucht eine Hand an `docs/TODO.md`), die
App aus `~/Applications`. Als Letztes in Block A, weil es abmeldet.

- [ ] 1. Einstellungen › Allgemein › „Beim Anmelden öffnen“ einschalten. **Sehen:** der Schalter bleibt an, ohne „In den
  Systemeinstellungen bestätigen …“; kommt die Mitteilung von macOS?
- [ ] 2. Konsolenmodus an, Apfelmenü › Abmelden **ohne** „Beim nächsten Anmelden alle Fenster wieder öffnen“, anmelden.
  **Sehen:** Nightforge im Vollbild vorne, kein Dock, keine Menüleiste; im Log „Opened at login, console mode on …“ und
  „Login start: Nightforge is in front“.
- [ ] 3. Controller erst jetzt einschalten. **Sehen:** die Bibliothek reagiert ohne Klick.
- [ ] 4. Dasselbe **mit** „Fenster wieder öffnen“, während Nightforge läuft: ein Start, dieselben Zeilen.
- [ ] 5. Mac neu starten (mit FileVault anmelden): wie 2.
- [ ] 6. Konsolenmodus aus, ab- und anmelden: Fenster wie gewohnt, im Log „… console mode off“.
- [ ] 7. Nightforge beenden und aus dem Dock öffnen: keine Zeile „Opened at login“.
- [ ] 8. Notieren: Wie lange war der Schreibtisch zu sehen? Kam nach 15 s noch ein Fenster davor? Schalter am Ende wieder aus.

**Wahlen für Thomas** (`docs/ENTWURF-KONSOLENSTART.md`, Abschnitt 6): Anfrage „Konsolenmodus“ mit dritter Taste „Auch beim
Anmelden“ (A, Empfehlung), zweiter Frage (B) oder nur Hinweis (C); dazu die Zeile in den Einstellungen vorher/nachher.
Offen auch: ob macOS die Anmeldung mit der selbst ausgestellten Signatur annimmt, aus `~/Applications` oder `/Applications`.

### A9. Speicher: ein Laufwerk für Spiele vorbereiten (15 min, drei Sticks)

Zweig `speicher-vorbereiten-04` (ebddeb59). Braucht den Testbau. Bereitlegen: ein leerer Stick (APFS oder exFAT), einer
mit FAT32, ein USB-2-Hub oder ein altes USB-2-Laufwerk. Die Oberfläche und das Lesen der Anschlussart sind nur gebaut,
nie gesehen; die Regeln deckt `tests/DrivePrepareTest`.

- [ ] 1. Nightforge im Leerlauf, kein Spiel. Leeren Stick einstecken. **Sehen:** Toast „„Name“ eingesteckt“ mit Knopf
  „Für Spiele vorbereiten“; mit dem Pad löst A ihn aus.
- [ ] 2. Knopf drücken. **Sehen:** Einstellungen › Speicher, der Stick unter der Mac-Platte mit der Zeile „Noch nicht für
  Spiele eingerichtet. Beim Vorbereiten kommt ein Ordner „Nightforge Games“ dazu; auf Name wird nichts verändert oder
  gelöscht.“ und dem Knopf. Erreicht ihn das Pad, stimmt die Hinweisleiste?
- [ ] 3. Knopf drücken. **Sehen:** Toast „„Name“ ist bereit für Spiele“, Zeile und Knopf verschwinden; im Finder liegt
  auf dem Stick ein leerer Ordner `Nightforge Games`, sonst nichts Neues. Fragt macOS dabei nach „Wechselmedien“?
- [ ] 4. Ein Spiel laden und den Stick als Ziel wählen. **Sehen:** Der Stick wird angeboten.
- [ ] 5. Stick mit FAT32 einstecken. **Sehen:** kein Toast; in Speicher die bisherige Erklärung, kein Knopf.
- [ ] 6. Den vorbereitbaren Stick über den USB-2-Hub stecken. **Sehen:** in Speicher die Zeile „Über USB 2 angeschlossen
  – Spiele laden von Name langsam. Ein USB-3-Anschluss oder -Kabel ist schneller.“ Am USB-3-Anschluss fehlt sie, bei
  „Games“ (USB4) auch.
- [ ] 7. Nicht-Fälle: Einstecken, während ein Spiel startet oder läuft, und ein Laufwerk, das den Ordner schon hat:
  kein Toast (das zweite übernimmt wie bisher die Frage zur Übernahme).
- [ ] 8. Einen zweiten leeren Stick dreimal einstecken, ohne den Knopf zu drücken. **Sehen:** Der Toast kommt zweimal,
  beim dritten Mal nicht mehr.

**Wahlen für Thomas:** Der Toast lässt sich nicht wegklicken, darum kommt er je Laufwerk höchstens zweimal (einmal wäre
eine Zahl). exFAT gilt wie bei Downloads als tauglich und bekommt den Hinweis. Wird ein Laufwerk während eines Spiels
eingesteckt, holt Nightforge den Hinweis nicht nach; Speicher bietet die Aktion trotzdem an.

---

## Block B: Pakete bauen lassen (Push und Workflow nur mit Thomas' OK)

### B1. Ton folgt dem Gerätewechsel, Leerlaufschleife (10 min)

Zweig `ohne-live-0712-04` (7815b4aa). Braucht das neue `enginefix`-Paket (`enginefix.yml`, Merge, Liste signieren). Die
Schritte stehen schon in der 0.3.7-Liste unter „Ton nach Kopfhörerwechsel“: Kopfhörer in einem D3DMetal- und einem
DXMT-Spiel verbinden und trennen, danach Steam beenden (kein Wine-Prozess mit voller Last), Nightforge unter einem
laufenden Spiel beenden und öffnen (kein „startet nicht?“). Der Entwurf nennt die Patches `winecx-winecoreaudio-follow-default`
und `winecx-ntdll-msync-server-gone`.

### B2. Shader-Tempo, kalt und warm (45 min)

Zweig `shader-tempo-04` (b64c1fa5). Braucht einen eigenen Testbau und ein Grafik-Paket mit beiden DXMT-Patches
(`gh workflow run graphics.yml --ref claude/shader-tempo-04` nach dem Push, oder lokal mit Apples Metal-Toolchain,
Sache des Nutzers). Messanleitung in `docs/ENTWURF-SHADER.md` dort; Voraussetzung `defaults write
io.github.lordhayne.nightforge gameTest.shaderLog -bool true`.

- [ ] ABZU und ein zweites DXMT-Spiel (The Forest oder ein anderes D3D-11-Spiel), je dieselbe Strecke von 5 Minuten, Runden
  A (kalt, Rezepte aus, „Shader löschen“), B (warm), C (kalt, lernt), D (warm mit Rezepten), wahlweise E (nur Metals Cache
  gelöscht, wie nach einem macOS-Update). **Sehen:** nach jeder Runde die Zeile „Shader log of …“; auf dem Vorhang in D und
  E „… von … Shadern“. **Gewinn belegt**, wenn in D höchstens ein Zehntel der Pipelines noch im Frame gebaut wird, die
  Abschnitte über 50 ms in den ersten zwei Minuten mindestens halbiert sind und C gegenüber A nicht mehr als 20 % schlechter ist.

**Wahlen für Thomas:** Soll der Vorhang bis zu einer Frist (10 s im Entwurf) auf die Rezepte warten (bewusst nicht gebaut)?
Der Shader-Pack (fertige Pipelines im Speicher, bis 9,6 GB) nur, wenn die Messung ihn verlangt.

### B3. Overwatch: DXMT gibt geparste Shader frei (30 min)

Zweig `overwatch-dxmt-04` (2146ab4b). Braucht ein Grafik-Paket (Push, Merge löst das Graphics-Release aus: nur mit Thomas' Ja)
und lokal Metal Toolchain und meson 1.10.0.

- [ ] Zuerst OxyRail mit `defaults write … dxmtReleaseShaderIR -bool true`, gemessen nur über die `release-ir:`-Zeilen im
  Protokoll und `gameTest.measurePlay`; erst danach Overwatch von außen gemessen (nur ansehen, kein `sample`). **Sehen:** der
  Speicher fällt (Fork-Angabe: 13 auf 3,9 GB); kein Bildfehler.

### B4. WineD3D unter 32 Bit: CS-Queue aus Wine 11.20 (30 min)

Zweig `wined3d-wow64-04` (d983cb9f). Braucht das `enginefix`-Paket mit der 32-Bit-`wined3d.dll` (Push und Workflow, Hand
an `enginefix.yml` beim Zusammenführen mit B1). Messliste in `docs/KOMPATIBILITAET-0.4.md` › Abschnitt 5, Mafia II als
Fall (am 1.11. 230 bis 440 % CPU, Ton knackte). **Sehen:** CPU und Ton vorher/nachher; ob der Spiel-Thread in `wined3d_pause`
nur wartet.

---

## Block C: Messrunden mit Thomas' Zutaten

### C1. D3DMetal 4 gegen 3.0, je Spiel (40 min)

**Erledigt am 24.12.2026** ohne Thomas: gemessen, 3.0 bleibt (`docs/ENTWURF-D3DMETAL4.md`). Die Schritte unten gelten wieder, wenn Apple eine fertige 4.0 bringt.

Zweig `d3dmetal4-messen-04` (d7e380c4), im Testbau von Block A. Braucht die .dmg „Game Porting Toolkit 4.0 beta 3“.
Messliste in `docs/ENTWURF-D3DMETAL4.md`.

- [x] *(überholt, 24.12.)* Import: Einstellungen › Grafik › DirectX 12 › „Ändern …“ › „Datei wählen …“. **Sehen:** „D3DMetal 3.0, von Nightforge ·
  D3DMetal 4.0 beta 3 für die Spiele, die es zulassen“. Je Messspiel Optionen › Expertenoptionen › „D3DMetal 4“ › „Zulassen“.
- [x] *(überholt, 24.12.)* Vorher `defaults write io.github.lordhayne.nightforge gameTest.measurePlay -bool true` (Metal-HUD loggt unsichtbar),
  hinterher `defaults delete …`; im Spiel mindestens 60 s spielen, am Netzteil, Sperre einmal „Aus“, einmal 60.
- [x] *(überholt, 24.12.)* Wukong Benchmark (Ø FPS, 1 %-Tief, Startzeit, Nachlauf), Hogwarts Legacy (60 s durch Hogsmeade), Control (60 s im
  Ältesten Haus, Raytracing aus und an), wahlweise The Caretaker Demo. Aus `wine.log` die Zeilen `D3DMetal for …` und
  `D3DMetal 4, … after the curtain`.
- [x] *(überholt, 24.12.)* Bildraten-Sperre unter 4.x: bei Sperre 60 muss `D3DMetal frame limit 60 FPS: …` im Log stehen und der Benchmark bei 60
  bleiben. **Sehen:** hält sie unter 4.0b3, oder greift `D3DMetalPace` beim Metal-4-Backend nicht?
- [x] *(überholt, 24.12.)* Zwischen einem 3.0- und einem 4.x-Spiel startet Steam neu (rund 20 s); das ist so gewollt.

**Wahlen für Thomas:** Welche Spiele das Profil `d3dmetal4` bekommen; ein Angebot „D3DMetal 4 für dieses Spiel ausschalten“
nach einem gescheiterten 4.x-Start fehlt noch.

### C2. Klassiker und KosmicKrisp mit Plattencache (60 min)

Zweig `klassiker-bau-04` (cdf78865). Braucht einen eigenen Bau (Konflikt in `ShaderCaches.swift` beim Zusammenführen),
das KosmicKrisp-Testpaket mit Patch 0003 (`docs/LIVE-TEST-KOSMICKRISP-CACHE.md`, `scripts/kosmickrisp/proposed/0003`) und
Mafia II aus GOG. Messliste `docs/MESSLISTE-KLASSIKER.md` (dort die Regeln: gleiche Strecke, zwei Läufe je Seite, Stopps
über 100 ms und 1 s, DEP-Stopps getrennt).

- [ ] 1a: WineD3D (A) gegen DXVK auf KosmicKrisp (B). B gewinnt, wenn die CPU deutlich sinkt und der Ton nicht mehr knackt.
- [ ] 1b: DXVK auf KosmicKrisp (A) gegen dasselbe mit Patch 0003 (B). B gewinnt, wenn Lauf 2 deutlich weniger Stopps über 1 s hat.
- [ ] Größe von `~/Library/Caches/Nightforge/mesa` nach Lauf 1 und 2.

**Wahlen für Thomas:** D7VK ausliefern (Manifest); ein GOG-Spiel mit Direct3D 3 bis 8 als Testfall kaufen (Fall 2 und 3 der
Messliste); der Mesa-Patch 0003 nach außen; der DEP-Patch `nx-compat-04` (LGPL, Fall 1c).

### C3. Direct3D 12 über vkd3d-proton auf KosmicKrisp (40 min)

Zweig `vkd3d-kk-04` (be5884ac), hinter einem versteckten Testschalter (nicht im Release-Bau). Braucht einen eigenen Bau
und das vorbereitete `Application Support/Nightforge/Test/vkd3d` (`tests/vkd3d/stage.sh`). Messliste in
`docs/ENTWURF-VKD3D-KK.md` Abschnitt 5, Wukong Benchmark (Steam 3132990).

- [ ] Lauf A D3DMetal 3.0 (Bezug, zwei Durchgänge). Lauf B `defaults write … gameTest.dx12Way vkd3d`: erwartet lehnt Unreal 5
  FL 11_1 / SM 6.0 ab; Ergebnis notieren. Lauf C zusätzlich `gameEnvironment.steam.3132990` mit `VKD3D_FEATURE_LEVEL 12_0`
  und `VKD3D_SHADER_MODEL 6_6`.
- [ ] Aufräumen: beide Schalter löschen, einen D3DMetal-Start machen, prüfen, dass in `b1/Binaries/Win64` keine
  `d3d12.dll`/`dxgi.dll` mehr liegt. **Sehen:** die Suchworte der Tabelle im Entwurf (z. B. `through vkd3d-proton on
  KosmicKrisp (test switch)`).

**Wahlen für Thomas:** Patches an vkd3d-proton zurückgeben (fremdes Projekt, erst nach dem Live-Lauf).

---

## Block D: Profile, Spiele und Brille (nur wenn Zeit ist)

### D1. Profile aus der Top-50-Liste

Zweig `profile-top50-04` (c02d82de), dazu `profilweg-04` (d03eb362; ohne es nimmt `LaunchHealth` den Standardweg DXMT und
übergeht `profile.graphics`, wenn DirectX 12 und Vulkan gefunden werden). Braucht die neu erzeugten Listen (Konflikt in
`profiles/*.json`, Signatur durch Thomas) und die beiden Spiele.

- [ ] Witcher 3: Welche Fassung startet ohne REDlauncher (DX11 oder DX12), welchen Weg nimmt Nightforge?
- [ ] Red Dead Redemption 2: startet es mit Vulkan, bis in den Spieleinstellungen DirectX 12 gewählt ist? Auf die Zeile zum
  Grafikweg achten. Vorschlag nach dem Test: `fileEdits` in `system.xml` (`kSettingAPI_Vulkan` → DX12).

**Wahlen für Thomas:** der App-Text für ungetestete Profile (eigene Zeile statt „Community fix“); WARDOGS und EA FC 27
als `"untested": true`; Helldivers 2 bleibt gesperrt (Easy Anti-Cheat seit 20.10.).

### D2. Fix 7 auf winecx neu prüfen (je Spiel 16 Minuten Spielzeit)

Zweig `fix7-neu-pruefen-04` (4da6195d). Braucht Palworld und 7 Days to Die (installiert sind sie nicht; Laden entscheidet
Thomas), einen Testbau mit `gameTest.measurePlay`, in den Optionen Grafik „Automatisch“. Ablauf und erwartete Zeilen in
`docs/MESSLISTE-FIX7.md`. **Sehen:** Startplan „now dxmt …“, gleichmäßige Bildrate über mindestens 16 Minuten Spiel (die
ersten 5 und die letzte Minute zählen nicht); 7 Days to Die: Version „Windows“ wählen, `-forceeac off` oder die Option ohne
Anti-Cheat.

**Wahlen für Thomas:** die VAC-Frage (Left 4 Dead 2, Counter-Strike 2, Deadlock) in `docs/KOMPATIBILITAET-0.4.md`.

### D3. VR: Leinwand im Headset, Stufe L1 (45 min)

Zweig `vr-prototyp-04-1a62b0` (954dabe7), nur Werkzeuge und Dokumente (`engine/vr/`), kein App-Code. Braucht die Quest 3, das
6-GHz-Netz, den ALVR-Client 20.14.1, die Spiele Gunman Contracts und Hold the door!. Sessions führen heruntergeladene
Programme nicht aus; Thomas startet die Skripte.

- [ ] Ohne Brille zuerst: `engine/vr/vr-test.sh canvas` (nur Sender, hello_xr, ffmpeg). **Sehen:** Phase A und C die
  Leinwand in beiden Augen, Phase B nur das Spielbild.
- [ ] Mit Brille: Sender mit `--canvas`, die Leinwand steht 2,0 m vor dem Kopf, 2,4 m breit. **Sehen:** sie steht ruhig im
  Raum (Verzögerung zwischen Kopfhaltung und Anzeige), das Umschalten zum Spiel beim ersten Spielbild und zurück bei Ende.
- [ ] Neu ausrichten mit beiden Sticks gedrückt (im Protokoll kam das noch nicht vor).
- [ ] Wie bei den früheren Runden: HEVC, 1680×1760, bis 240 Mbit/s, die Abbrüche vom 7.12. (dreimal 5 bis 6,5 s ohne Paket
  von der Quest) mitschreiben.

**Wahlen für Thomas:** wie Raum und Leinwand aussehen, bevor es Produkt wird.

---

## Block E: Entscheidungen am Tisch (ohne Testbau)

### E1. Menüs vereinfachen (20 min, nur lesen und wählen)

Zweig `menue-audit-04`, nur `docs/ENTWURF-MENUES.md`, kein Code. Gebaut wird erst nach Thomas' Wahl.

- [x] Abschnitt 1 (Kurzfassung) und 4 (Grafikweg und Leistungsprofile) lesen, daneben das Optionsblatt eines Spiels
  offen haben. **Wählen:** Variante 1, 2 oder 3 für die eine Wahl je Spiel; „Ausgewogen“ entfällt in allen dreien.
- [x] Abschnitt 3.1 neben den Einstellungen: sechs Tabs oder vier; was hinter die zweite Ebene darf.
- [x] Abschnitt 3.3 neben einer Spielseite: sechs Rundknöpfe oder ein Menü.
- [x] Die übrigen offenen Wahlen aus Abschnitt 5 (elf Punkte), darunter: Soll Nightforge bei Spielen mit Cheat-Schutz
  den Grafikweg nach einem Fehlstart nicht mehr von selbst wechseln? Eine solche Sperre gibt es heute nicht.
- [ ] Die Namen der Platzhalter legt Thomas fest.

---

## Block F: Messrunde Leistung (gut drei Stunden, teilbar)

Zweig `leistung-audit-04`, nur Dokumente: `docs/recherche/leistung-audit-2026-12.md`. Die Punkte stehen in der Reihenfolge
der Rangliste dort (Abschnitt 6). Gebaut ist davon nichts außer dem Messlauf (Zweig `claude/messlauf-04`, unten); F0 bis F7
gehen mit dem Testbau aus Block A, wenn dieser den Messlauf enthält, F8 braucht einen eigenen. Jeder Punkt sagt, ab welchem
Ergebnis sich das Bauen lohnt.

Für alle Punkte: Netzteil, Stromsparmodus aus, der Mac 10 Minuten in Ruhe, andere Programme geschlossen, `caffeinate -d`.
Vorher `defaults write … gameTest.measurePlay -bool true` (die Metal-HUD schreibt unsichtbar ins Protokoll), hinterher
`defaults delete …`. Je Lauf dieselbe Strecke von 60 s nach 60 s Vorlauf, drei Läufe, der mittlere zählt. Spiele mit
Cheat-Schutz (Overwatch) nur ansehen und von außen messen (`ps`), kein `sample`.

**Der Messlauf (`claude/messlauf-04`, noch in keinem Spiel gelaufen).** Mit dem Schalter schreibt Nightforge am Ende jedes
Laufs (die Prozesse des Spiels sind weg) eine Zeile ins Protokoll `~/Library/Application Support/Nightforge/Logs/wine.log`
(bei mehr als 8 MB landet der ältere Teil in `wine.previous.log`). Sie wird aus den HUD-Zeilen seit dem Start gerechnet,
ohne die ersten 60 s, und liest höchstens die letzten 4 MB des Protokolls (etwa eine Stunde). So sieht sie aus:

```text
Play measure of <Spiel>: 2026-12-08T20:10:29Z, way dxmt, nightforge 0.3.5, engine winecx@4.7.3+graphics@11.18-dxmt0.80-17, limit 60 FPS, refresh 120 Hz, MetalFX off, frames 2401 over 40 s after 60 s lead-in, avg 60.0, low1 60.0, target 16.67 ms, late 0.0 %, longest 16.7 ms, gpu 6.5 ms, gfx 1474 MB, proc 5219 MB, thermal nominal/fair, lowpower off/off, power mains/mains, adapter 96 W/96 W, mode automatic, pressure normal/normal
```

- `avg`, `low1`: Ø FPS und Rate am 99. Perzentil der Frame-Zeiten (1-%-Tief). `late`: Anteil der Frames über dem Doppelten des
  Soll-Abstands `target` (Limit, sonst Bildwiederholrate; mit 1 % Zuschlag für die gerundeten HUD-Werte). `longest`: längster
  Frame. `gpu`: Median der GPU-Zeit je Frame. `gfx`, `proc`: höchster Wert von Grafik- und Prozessspeicher der ganzen Sitzung.
- Paare `a/b` sind Anfang/Ende: Wärmezustand (`ProcessInfo.thermalState`), Stromsparmodus, Stromquelle, Leistung des Netzteils,
  Speicherdruck (`kern.memorystatus_vm_pressure_level`). `mode` (Energiemodus: `automatic`, `low-power`, `high-power`) steht
  nur am Anfang: `pmset -g` läuft einmal beim Start des Laufs, nie im Takt. `?` heißt nicht gelesen.
- Unter 30 s nach den 60 s Vorlauf steht `no frames`. **Nicht in der Zeile:** Direct oder Composited und Game Mode (die
  HUD-Zeile nennt beides nicht, einen anderen verlässlichen Leseweg haben wir nicht gefunden), Takt und Last der GPU, Temperatur.
- **Spiele mit Cheat-Schutz** (Overwatch): keine HUD-Variablen, nichts im Prozess. Die Zeile hat `outside only` und statt der
  Frames die `ps`-Werte der Programme des Spiels (alle 30 s: `ps samples`, `cpu avg`, `cpu peak`, `rss peak`) und den Zustand
  des Macs.

Vergleich zweier Gruppen mit je drei Läufen, erst die drei der Gruppe A, dann die drei der Gruppe B (in einem Punkt von
Block F unterscheidet sich zwischen A und B genau eine Sache):

```sh
LOGS="$HOME/Library/Application Support/Nightforge/Logs"
grep -h 'Play measure of' "${LOGS}/wine.log" | tail -n 6 > /tmp/messlauf.txt
head -n 3 /tmp/messlauf.txt > /tmp/gruppe-a.txt
tail -n 3 /tmp/messlauf.txt > /tmp/gruppe-b.txt
python3 scripts/messlauf-vergleich.py --a /tmp/gruppe-a.txt --b /tmp/gruppe-b.txt --label-a DXMT --label-b D3DMetal
python3 scripts/messlauf-vergleich.py --a /tmp/gruppe-a.txt --b /tmp/gruppe-b.txt --markdown /tmp/vergleich.md
```

`--game "<Spiel>"` wählt ein Spiel, wenn die Zeilen mehrere nennen; `--markdown -` schreibt das Markdown statt der Tabelle auf
den Schirm. Das Skript liest die Dateien nur. Die Tabelle nennt einen Unterschied nur, wenn er größer ist als die größere
Streuung der beiden Gruppen (höchster minus niedrigster Lauf) und als ein Schritt der letzten Stelle; unter drei Läufen je
Gruppe gibt es kein Urteil. Darunter steht, welche Bedingungen sich zwischen den Gruppen unterscheiden (es soll genau eine
sein) und was einen Lauf verdirbt (Akku, Stromsparmodus, ein schon warmer Mac, Speicherdruck, unterschiedlich lange Strecke).

### F0. Ausgangswerte (5 min)

- [ ] Im Terminal: `pmset -g | grep powermode`, `pmset -g therm`, `sysctl kern.memorystatus_vm_pressure_level`,
  `vm_stat | head -6`. **Messen:** Energiemodus (0 automatisch, 2 hohe Leistung), Wärmewarnung, Speicherdruck vor dem
  ersten Start. Die Werte gehören zu jedem späteren Punkt dazu.

### F1. Frühe Shader-Übersetzung: kommt sie an? (10 min, die Messung selbst ist B2)

- [ ] Mit dem ausgelieferten Grafik-Paket (`11.18-dxmt0.80-17`) ein DXMT-Spiel ohne Cheat-Schutz zwei Minuten spielen
  (OxyRail), dann `grep -c 'prepare:' wine.log`. **Messen:** 0 Zeilen heißt, die Option der App wird nicht gelesen (Befund
  des Audits: Die Zeichenkette fehlt in `d3d11.dll`).
- [ ] Dasselbe mit dem Paket aus Bot-PR #41 oder aus B2. **Sehen:** `prepare: on, level 1` im Protokoll. Danach die Runden
  A und B aus B2; das Maß für den Gewinn steht dort.

### F2. Bildtakt auf D3DMetal: 60 gegen 40 (20 min)

- [ ] Black Myth: Wukong Benchmark Tool in einer Einstellung, in der es 60 nicht durchgehend hält, „Automatisch“ (Limit 60).
  **Messen:** aus den Zeilen `metal-HUD:` der Anteil der Frame-Abstände bei 16,67 ms und über 33 ms; dazu die Zeile
  `D3DMetal frame limit 60 FPS: …`.
- [ ] Derselbe Lauf mit Expertenoptionen › FPS-Limit › 40. **Messen:** Anteil der Abstände bei 25 ms. **Sehen:** welcher
  Lauf gleichmäßiger wirkt.
- [ ] **Gewinn belegt**, wenn bei 40 mindestens 95 % der Abstände bei 25 ms liegen und bei 60 weniger als 90 % bei
  16,67 ms: Dann lohnt es, dass `FramePacing` auf D3DMetal lernt. Gebaut ist das schon (`claude/nachtpaket-04`); zeigt der
  Vergleich das Gegenteil, kommt es wieder heraus.
- [ ] **Sehen, im Protokoll:** ab 10 s nach dem ersten Bild Zeilen wie
  `info:  [nightforge-d3dmetal] b1-Win64-Shipping: 58.2 FPS over 10 s, frames 17.2 ms on average, slowest 76 ms`, elf im
  Abstand von 10 s, danach eine je Minute (`over 60 s`):

  ```bash
  grep -F '[nightforge-d3dmetal]' "$HOME/Library/Application Support/Nightforge/Logs/wine.log" | tail -20
  ```

  Die Rate muss zu den Zeilen `metal-HUD:` derselben Zeit passen (± 1 FPS). Im Lauf mit 40 stehen dort 40. Fehlen die Zeilen,
  obwohl `D3DMetal frame limit …` dasteht, gibt dieses D3DMetal seine Bilder auf einem anderen Weg ab (bei 4.x möglich).
- [ ] **Sehen, gelernt:** auf „Automatisch“ mindestens sechs Minuten am Stück bei etwa 45 bis 55 FPS spielen (drei volle Minuten zählen),
  beenden, wieder starten. Dann nennen `Frame limit of <Spiel>: …` und `D3DMetal frame limit …` 40 statt 60, und Steam startet davor
  **nicht** neu. Nach drei Sitzungen, die 40 halten, versucht es wieder 60.
- [ ] **Sehen, zwei D3DMetal-Spiele nacheinander ohne Steam-Neustart** (5 min): ein Spiel auf D3DMetal mit 60 starten und beenden, dann ein
  zweites mit Expertenoptionen › FPS-Limit › 40, MetalFX und alles andere gleich. Beide über Steam, beide ohne Cheat-Schutz.

  ```bash
  grep -E 'Steam restarts for|starts on D3DMetal|D3DMetal frame limit' "$HOME/Library/Application Support/Nightforge/Logs/wine.log" | tail -12
  ```

  Je Spiel steht `<Spiel> starts on D3DMetal: … NIGHTFORGE_D3DMETAL_PACE=1 …` und danach `D3DMetal frame limit 60 FPS: …` oder
  `… 40 FPS: …`. Zwischen den beiden steht kein `Steam restarts for …`. Kommt doch eines, nennt die Klammer den Grund:
  `D3DM_ENABLE_METALFX`, `ROSETTA_ADVERTISE_AVX`, `retina`, `program` oder `d3dmetal` sind andere Einstellungen der Spiele. Steht dort
  `NIGHTFORGE_D3DMETAL_PACE`, obwohl direkt davor ein D3DMetal-Spiel ohne Cheat-Schutz lief, ist es ein Fehler. Auch „Am
  schnellsten“ zeigt `NIGHTFORGE_D3DMETAL_PACE=1`: Ob ein Limit gilt, sagen `Frame limit of …` und `D3DMetal frame limit …`.
- [ ] **Gegenprobe Cheat-Schutz:** danach ein Spiel mit Cheat-Schutz (Overwatch) starten. **Sehen:** `Steam restarts for <Spiel>: …
  (NIGHTFORGE_D3DMETAL_PACE)`, und die Datei `~/Library/Application Support/Nightforge/d3dmetal-pace` ist weg. Sie ist auch nach dem Spielende weg
  (und nach einem Neustart von Nightforge); ein Start aus Steams eigenem Fenster danach hat kein Limit mehr (F2).
- [ ] **Gegenprobe:** Bei einem Spiel mit Cheat-Schutz auf D3DMetal und bei „Am schnellsten“ steht weder `D3DMetal frame limit …`
  noch eine Zeile `[nightforge-d3dmetal]`.

### F2a. Ein Spiel neben einem laufenden, danach allein (10 min)

- [ ] Zwei Steam-Spiele ohne Cheat-Schutz auf D3DMetal, A mit Expertenoptionen › MetalFX an, B mit aus. A starten, B daneben starten,
  beide beenden, B noch einmal starten und beenden, B ein drittes Mal starten.

  ```bash
  grep -E 'Steam restarts for|starts beside a running game' "$HOME/Library/Application Support/Nightforge/Logs/wine.log" | tail -6
  ```

  **Sehen:** beim Start neben A `<B> starts beside a running game: Steam can't restart for its settings now (D3DM_ENABLE_METALFX)`, A
  läuft weiter; beim zweiten Start `Steam restarts for <B>: … (D3DM_ENABLE_METALFX)`; beim dritten keine der beiden Zeilen.

### F2b. Leistungsanzeige während eines Spiels umschalten (5 min)

- [ ] Ein Steam-Spiel starten, in Einstellungen › Erweitert die Leistungsanzeige umlegen (oder Game Mode), das Spiel beenden, ein
  Steam-Spiel starten.

  ```bash
  grep -E 'Steam restarts for' "$HOME/Library/Application Support/Nightforge/Logs/wine.log" | tail -3
  ```

  **Sehen:** beim Start danach `Steam restarts for <Spiel>: … (performanceHUD)` (bzw. `gameMode`), einmal; bei dem Start danach keine
  solche Zeile. Beim Umlegen ohne laufendes Spiel startet Steam sofort neu, der nächste Start findet nichts mehr.

### F3. Grafikweg nach Tempo (40 min, zusammen mit C1)

- [ ] Zwei Spiele, die auf zwei Wegen starten (Kandidaten aus `docs/laeuft/LAEUFT.md`): ein Unreal-Spiel mit DirectX 11
  über DXMT und DirectX 12 über D3DMetal, ein DirectX-11-Spiel über DXMT und über D3DMetal. Weg unter Expertenoptionen ›
  Grafikweg, FPS-Limit „Aus“. **Messen:** je Weg Ø FPS, 1-%-Tief, längster Frame, GPU-Zeit. **Sehen:** Bildfehler.
- [ ] Ins Profil (`graphics`) kommt ein Weg nur, wenn der Unterschied größer ist als die Streuung der drei Läufe und das
  Bild auf dem schnelleren Weg sauber ist.

### F4. Energiemodus und Wärme (45 min am Stück)

- [ ] Wukong Benchmark Tool oder ein forderndes Spiel, „Am schnellsten“, 20 Minuten im Energiemodus „Automatisch“. Im
  Terminal daneben `while true; do date; pmset -g therm; sleep 300; done`. **Messen:** Ø FPS der Minuten 1 bis 2 gegen 19
  bis 20, Wärmewarnungen; den Lüfter nach Gehör.
- [ ] 10 Minuten Ruhe, dann dasselbe mit „Hohe Leistung“ (Systemeinstellungen › Batterie › Energiemodus; stellt der
  Nutzer um).
- [ ] Wahlweise 20 Minuten mit „Automatisch“ und Limit 60: **Sehen:** bleibt die Rate über die ganze Zeit?
- [ ] **Gewinn belegt**, wenn die Rate in „Automatisch“ von den ersten zu den letzten zwei Minuten um mehr als 5 % fällt
  oder eine Wärmewarnung erscheint und in „Hohe Leistung“ nicht: Dann lohnt der Hinweis auf der Spielseite.

### F5. Stellung B: frei gegen gedeckelt, MetalFX ohne Retina (25 min, externer 1080p-Schirm)

- [ ] Ein D3DMetal-Spiel (Wukong Benchmark Tool, It Takes Two) mit „Am schnellsten“ und danach mit FPS-Limit 120.
  **Messen:** Ø FPS (liegt sie frei über 120?), GPU-Zeit, `pmset -g therm` nach je 10 Minuten. **Sehen:** fühlt sich die
  Steuerung anders an?
- [ ] Ein DXMT-Spiel mit „Am schnellsten“. **Messen:** läuft es über 120 FPS oder hängt es am Schirm?
- [ ] Am Schirm ohne Retina: OxyRail mit „Am schnellsten“ (MetalFX erzwungen) und danach mit Expertenoptionen › MetalFX
  „Aus“. **Messen:** Ø FPS und GPU-Zeit beider Läufe. **Sehen:** mit sichtbarer Leistungsanzeige die Bildgröße in der
  Metal-HUD (steht dort 3840×2160? DXMT schreibt die Zielgröße nicht ins Protokoll) und der Unterschied im Bild.
- [ ] **Gewinn belegt**, wenn der Lauf ohne MetalFX mehr als 5 % schneller ist; beim Deckel, wenn der Mac gedeckelt kühler
  bleibt und sich die Steuerung nicht schlechter anfühlt.

### F6. Ruhe beim Spielen: Steam neben einem Epic- oder GOG-Spiel (20 min)

- [ ] Ein Steam-Spiel starten und beenden, sodass Steam für Windows läuft; dann ein Epic- oder GOG-Spiel starten
  (Frostpunk, Control). Im Terminal dreimal im Abstand von einer Minute
  `ps -axo pcpu,rss,comm | grep -i -E 'steam|wine' | sort -rn | head -12`. **Messen:** CPU und Speicher von `steam.exe`
  und `steamwebhelper` neben dem Spiel; Ø FPS und 1-%-Tief.
- [ ] **Priorität (gebaut, `SteamPriority`):** Neben dem Epic- oder GOG-Spiel `ps -axo pid,pri,command | grep -i -E 'steamwebhelper|Steam Helper' | grep -v grep`:
  die Browser-Prozesse stehen auf Priorität 4. `steam.exe` fasst das Skript nicht an, es stand im Nachtlauf (21.12.) aber auch oft auf 4 (neben Epic-Spielen, neben Wukong, um 04:13 ganz ohne Spiel) und bei OxyRail und REANIMAL auf 46; Ursache ist der Spielmodus von macOS (`docs/TODO.md`, „`steam.exe` auf Priorität 4“), nicht das Skript: Im Spiel setzt er alle anderen Programme zurück. Nach dem Spielende sind sie wieder bei etwa 31.
  Ohne laufendes Steam beim Start läuft kein `steam-priority.sh` (`pgrep -fl steam-priority`).
- [ ] Derselbe Lauf ohne laufendes Steam (Nightforge frisch geöffnet, mit `ps` geprüft). **Messen:** dieselben Werte.
- [ ] Speicher: Wukong Benchmark Tool einmal mit einem Browser mit vielen Tabs daneben, einmal ohne. **Messen:**
  `sysctl kern.memorystatus_vm_pressure_level` während des Laufs, die Felder 2 und 3 der Zeile `metal-HUD:` (Grafik- und
  Prozessspeicher), Ø FPS.
- [ ] **Gewinn belegt**, wenn Steam neben dem Spiel mehr als 5 % eines Kerns oder mehr als 1 GB belegt, oder wenn die
  Druckstufe über 1 steigt und die Rate dabei fällt.

### F7. Direct und Game Mode je Spiel (15 min, mit sichtbarer Leistungsanzeige)

- [ ] Einstellungen › Allgemein › „Leistungsanzeige in Spielen“ an. Jedes Spiel der Messrunde im Vollbild. **Sehen:**
  „Direct“ oder „Composited“, „Game Mode On“ oder nicht; je Spiel mit Weg (DXMT, D3DMetal) und ob Vollbild oder Fenster
  in Bildschirmgröße notieren.
- [ ] Das Overlay öffnen und zurück ins Spiel. **Sehen:** steht danach noch „Direct“?
- [ ] Das Ergebnis ist eine Tabelle Spiel, Weg, Direct, Game Mode für `docs/TODO.md`. Sie entscheidet, ob die Probe auf
  `claude/direct-probe` fertig gebaut wird.

### F8. Zwischenstufen 48 und 80 an 120 Hz (15 min, braucht einen eigenen Testbau)

- [ ] Testbau mit 48 und 80 in `GameOptions.frameLimits`. Ein DXMT-Spiel, das über 80 hält (OxyRail), mit Limit 80; eines,
  das um 50 liegt, mit Limit 48. **Messen:** Anteil der Abstände bei 12,5 ms und bei 20,83 ms. **Sehen:** gleichmäßig oder
  ruckelnd; ob DXMT die Stufe annimmt (seine Anleitung verlangt einen Teiler der Bildwiederholrate).

**Wahlen für den Nutzer:** Soll B bei der Bildwiederholrate gedeckelt werden? Soll Nightforge auf den Energiemodus
hinweisen? Welche gemessenen Wege gehen in die Profile?

### G. Menü-Umbau (heinzel/menue-umbau-04, 20 min)

- [ ] Ein Spiel, dessen Optionen vor dem Umbau auf „Ausgewogen“ standen. **Sehen:** steht danach „Automatisch“ (oder
  „Eigene“ mit MetalFX an, wenn Schön & flüssig aus ist) und spielt es gleich?
- [ ] Optionen eines Spiels öffnen. **Sehen:** nur zwei Karten und „Erweitert“; darunter „Am verträglichsten“, Grafikweg,
  FPS-Limit, MetalFX, HDR, Startparameter. Ein Spiel mit Anti-Cheat (Overwatch): kein „Erweitert“.
- [ ] Stellung B an einem Shooter: kein FPS-Lock, MetalFX an; Stellung A: gleichmäßig, Auflösung unverändert.
- [ ] Einstellungen: vier Tabs, mit L1/R1 durchzuschalten; im ersten Stores, Startseite (drei Schalter) und Grundlagen;
  im letzten Wine, D3DMetal, Spielmodus, Leistungsanzeige, Mitteilungen, Wach halten, „Über“. Das Pad erreicht jede Zeile.
- [ ] „startet nicht?“: der Knopf heißt „Optionen öffnen …“ und öffnet das Blatt.
- [ ] Einstellungen › Controller: eine Zeile für die Controller-Taste mit einem Knopf (erst Systemeinstellungen, dann die
  Frage von macOS), „Konsolenmodus“ und „Beim Anmelden öffnen“ darunter, „Controller als Maus“ samt Berechtigung in einem.
  Tastensymbole und Vibration stehen im letzten Tab. Das Pad erreicht alles.
- [ ] Einstellungen › Speicher: je Spiel ein „⋯“, das Ordner, Verschieben und Deinstallieren aufklappt (Maus und Pad).
  Shader-Caches, Neu starten und „Nightforge komplett entfernen …“ stehen im letzten Tab; die Rückfrage erscheint nur einmal
  (abbrechen).
- [ ] Spielseite: neben Play nur „Optionen“ und „⋯“. Das „⋯“ öffnet dieselbe Liste wie das Schnellmenü, neben dem Knopf;
  mit dem Pad landet der Fokus auf dem ersten Eintrag, ○ schließt. „Zu den Programmen hinzufügen“ einmal probieren.
- [ ] Bibliothek: drei Chips. „Später spielen“ und „Ausgeblendet“ sind Schalter im Filter-Blatt; „Später spielen“ steht,
  solange an, als Chip in der Zeile, von den ausgeblendeten Spielen führt „Ausgeblendet“ oben rechts zurück.
- [ ] Beim ersten Start nach dem Umbau, wenn ein Spiel auf „Ausgewogen“ stand: einmal unten der Hinweis, beim zweiten nicht.
- [ ] Anti-Cheat (nur ansehen, falls ein Start ohnehin scheitert): im Protokoll kein Wechsel auf einen anderen Grafikweg.

## Block H: Smarter Start (nach den Worker-Paketen, Plan `docs/ENTWURF-SMARTER-START.md`)

Braucht die Pakete 1–5 aus dem Plan in einem Testbau und das Laufwerk „Games“. Jeder Punkt nennt das Paket, das er prüft.
Erst Spiele, die schon belegt sind, dann ein neues.

### H1. Dead Island 2: Absturz nach dem Bild (Paket 1, 10 min)

- [ ] Dead Island 2 einmal von Hand auf D3DMetal starten und den Absturz abwarten (rund 21 s nach dem Bild), dann beenden.
  **Sehen:** Im Protokoll „Dead Island 2 ended with a crash report after its picture, not counted as working – its next start takes
  dxmt -dx11“ (auch wenn das schwarze Fenster stand und du selbst beendet hast), in `start-evidence.jsonl` ein `ended` mit „crash report
  after its first picture“ und kein `worked`. Der nächste Play startet `dxmt -dx11`.
- [ ] Danach ein Spiel, das sauber läuft, nach Bild und ein paar Minuten selbst beenden. **Sehen:** wie bisher bestätigt, kein
  Absturzbericht-Eintrag. (Prüft, dass die Regel nicht zu viel sperrt: ein alter Bericht von früher zählt nicht.)
- [ ] Mit `claude/selbstheilung-04`: dasselbe, aber das schwarze Fenster stehen lassen und nichts drücken. **Sehen:** binnen 20 s nach
  dem Absturz „Dead Island 2 left a crash report after its picture (unreal: CrashContext.runtime-xml)“ und „… ended with a crash report
  after its picture, not counted as working“, während das Spiel noch läuft. Nightforge beendet nichts und zeigt nichts (Frage 4 im Plan).

### H2. REANIMAL auf D3DMetal (R1, Paket 3, 10 min)

- [ ] REANIMAL ohne gespeicherten Weg starten. **Sehen:** Mit R1 kommt D3DMetal zuerst; die Planzeile im Protokoll endet auf
  „now d3dmetal, its files match way rule R1“. Bild und 3 min Spiel? Das Ergebnis kommt in die Fixture
  (`tests/StartGuessTest/fixtures/games.json`), gleich wie es ausgeht. Ein Fehlschlag kostet R1 ein Spiel: messen
  (`bash tests/StartGuessTest/run.sh`), bevor die Grenze in `profiles/way-rules.json` verschoben wird.
  **23.12.2026 (Bau 1b4caad7, Spieletests, Weg von Hand gewählt):** zweimal gut 2 min mit 60 FPS, kein Absturz. Offen bleibt nur der
  Start ohne gespeicherten Weg.

### H2a. Regeln als Daten (Paket 3, 15 min, zum Teil ohne Spiel)

- [ ] Nach dem Signieren der nächsten Liste (mit `wayRules`): Nightforge neu starten. **Sehen:** Im Problembericht eines Spiels
  ohne Profil, für das eine Regel gilt (Hogwarts Legacy oder Deliver Us Mars, ohne gespeicherten Weg), steht „… first by way
  rule R1“. Ohne signierte Liste gilt die Datei im App-Paket, das Ergebnis ist dasselbe.
- [ ] Ein Spiel, das auf einem alten Weg schon bestätigt ist (Deliver Us Mars, falls bestätigt auf `dxmt -dx11`): Play. **Sehen:**
  Es startet weiter auf dem bestätigten Weg, die Regel ändert nichts.
- [ ] Ein Spiel mit Anti-Cheat (Counter-Strike 2): **Sehen:** Weg und Hinweis wie in 0.3.8, keine Regel in der Planzeile.
- [ ] Just Cause 4 oder Overwatch ohne gespeicherten Weg: **Sehen:** DXMT zuerst, „way rule R2b“ in der Planzeile.

### H3. Far Cry 3 und Ubisoft Connect (Pakete 2, 4 und 7, 35 min)

- [ ] Vor dem Start: Far Cry 3 zeigt in der Probe (`tests/StartGuessProbe/run.sh <Ordner>`) „Ubisoft Connect“ und 32 bit; sonst fehlt
  ein Dateiname in `GameAnalysis.launchers`. Anti-Cheat-Hinweis bei Spielen mit GameGuard, XIGNCODE3 oder EA AntiCheat (seit Paket 4b auch
  PunkBuster, dort ohne festen Weg): erscheint er zu Recht („Online play with … doesn't work on a Mac“)?

- [ ] Far Cry 3 ohne gespeicherten Weg starten. **Sehen:** Die Leiter nennt WineD3D als vierten Weg (Startplan-Zeile im Protokoll).
  Der Direct3D-9-Fehler von `UplayWebCore.exe` zählt nicht als Fehler des Spiels: keine Diagnose-Zeile `direct3d9` allein
  wegen seiner Zeilen. Kommt sie doch (Fehler aus `farcry3.exe`), steht im Protokoll „on to wined3d, added: the diagnosis named it“
  nur, wenn WineD3D fehlte, und der nächste Play startet WineD3D statt DXVK.
- [ ] Prüfen, dass die Zuordnung der Zeilen im echten Protokoll stimmt: Zeilen von `farcry3.exe` tragen vorn Prozess- und
  Thread-Nummer, die DXVK-Zeilen ohne Nummer gehören zur Zeile davor.
- [ ] Zeichnet das Fenster von Ubisoft Connect? Wenn nicht: ein Start mit d3d9 von Wine nur für die Ubisoft-Prozesse
  (Probe aus Paket 7, noch nicht gebaut). **Sehen:** Fenster, Anmeldung (die macht Thomas), danach startet das Spiel?

**Seit Paket 7 (`claude/paket7-starter-04`, 15 min dazu):** Testbau mit Paket 7. Far Cry 3 auf seinem gespeicherten Weg starten.
- [ ] **Übergabe.** `farcry3_d3d11.exe` endet, `upc.exe` läuft. **Sehen:** Vorhang bleibt, nur die Zeile „Warte auf Ubisoft Connect …“;
  im Protokoll „Launcher of Far Cry 3: Ubisoft
  Connect has the start“. Kein „on to …“, keine Diagnose-Zeile, der Weg in den Einstellungen bleibt.
- [ ] **Anmeldung.** Zeigt Ubisoft Connect sein Fenster: **Sehen:** Vorhang liegt darunter, Zeiger da, Tastatur geht ins Fenster,
  Zeile „Ubisoft Connect fragt etwas“; im Protokoll „a window of Ubisoft Connect's is up … the curtain makes way under it“. Im
  Konsolenmodus: steht das Fenster auf dem Space des Vorhangs? Wenn nicht, Protokoll und Bildschirmfoto notieren.
- [ ] **Spiel kommt.** Nach der Anmeldung startet das Spiel: **Sehen:** „the game runs again after … s – judged from here“, Vorhang
  wie bei jedem Start, Bild, Weg bestätigt.
- [ ] **Kein Fenster.** Zeichnet Ubisoft Connect nichts (wie am 13.12., `UplayWebCore.exe` startet immer wieder): nach 3 min
  „Ubisoft Connect hat das Spiel nicht gestartet.“, dann die Spielseite mit „… Drücke noch einmal auf Spielen.“, im Protokoll „runs
  on, but neither a window of its nor the game came in time … the way stays“. B oder Esc vorher: sofort zurück, die Leiste nennt es
  nach 30 s.
- [ ] **Danach.** Läuft `upc.exe` weiter, wenn Nightforge zurück ist? Zeigt Steam Far Cry 3 noch als laufend und verweigert der
  nächste Play deshalb? Beides notieren: Thomas entscheidet dann, ob Nightforge übrig gebliebene Starter beendet.
- [ ] **Gegenprobe ohne Starter.** Ein Spiel ohne Starter, das in den ersten Sekunden endet (oder ein Weg, der scheitert): wie bisher
  der nächste Weg, ohne Warten. Im Protokoll keine Zeile „Launcher of …“.

### H4. Deliver Us Mars: Lücke zwischen Ladebildschirmen (Paket 5, 10 min)

- [ ] Vom Menü in das Spiel laden. **Sehen:** keine Bibliothek zwischen den Ladebildschirmen; im Protokoll die Fenster-Lücke mit Dauer.
  Die dunkle Bühne hält wie bisher 10 s (`Stage: … no window left`). Dauert eine Lücke länger, zeigt das Protokoll, wie lang;
  dann Thomas fragen, ob die Zeit steigen soll (seine Wahl vom 22.11.).

### H5. Dying Light (Paket 5, 5 min)

- [ ] Start bis ins Spiel. **Sehen:** kein „Das Vollbild verdeckt das Spiel“ beim Laden; im Protokoll „picture here“ auch bei
  1920×1080 auf der Ebene 2147483628 (Mac-Fassung). Ein Windows-Spiel auf der Schirmebene zählt weiter nicht als Bild (Overwatch).
- [ ] Mit `claude/selbstheilung-04` auch am Fernseher als zweitem Schirm (Nightforge auf dem MacBook, das Spiel auf dem Fernseher) und
  nach ⌘-Tab zurück ins Spiel: **Sehen:** nie „Vollbild verdeckt das Spiel“, weder auf der Bühne noch unter dem Vorhang.

### H6. Batman: Arkham Asylum, langer erster Start (Paket 5, 10 min)

- [ ] Start auf WineD3D. **Sehen:** Der Vorhang sagt vorher „Der erste Start dieses Spiels dauert ein paar Minuten.“, und ab
  20 s läuft die Zeit sekundenweise (ruhig, ohne dass die Seite springt). Bei einem Wegewechsel steht „Versuch 2 von 3“ davor. Fragt
  Steam beim ersten Start etwas, und sieht man die Frage?

### H6a. Steams Ersteinrichtung beim ersten Start (`claude/vorab-rest-04`, 10 min)

Beim nächsten **ersten** Start eines Steam-Spiels, das Steam vorher einrichtet (DirectX, Visual C++ aus `_CommonRedist` oder `redist`; Batman und Far Cry 3
haben das, solange Steam die Einrichtung nicht als fertig vermerkt hat):
- [ ] **Sehen:** Der Vorhang bleibt ruhig, keine Frage „Startet nicht?“, nach 60 s der Satz „Beim ersten Mal dauert es etwas länger.“; ab 30 s führt B zurück,
  ab 90 s steht das unten. Danach kommt das Spiel unter dem Vorhang.
- [ ] **In `wine.log`:** „Steam sets up … (its install script)“, „Start phase: settingUp“, die Vorhang-Blicke mit „… and N of Steam's setup“ (nicht als Prozesse des
  Spiels), dann „Steam's setup of … is over“. Kein „ended without a picture“, kein Wegwechsel während der Einrichtung.
- [ ] **Beenden während der Einrichtung** (Overlay, beide Sticks): Nightforge kommt sofort zurück; startet Steam das Spiel danach, steht „Steam started … after the
  player's quit: … ended too“, und es bleibt kein Spielfenster offen. Im Startprotokoll: „quit by the player while Steam set the game up“, kein `failed`.
- [ ] **B während der Einrichtung:** zurück in Nightforge, die Einrichtung läuft weiter, das Spiel danach wird verfolgt (Rückkehr nach seinem Ende);
  im Startprotokoll „called off while Steam set the game up“.

### H7. Nachmessen auf dem Laufwerk (Paket 4, 20 min, nichts startet)

- [x] Laufwerk „Games“ einhängen, die Probe aus Paket 4 laufen lassen (liest nur):
  `bash tests/StartGuessProbe/run.sh` (ohne Ordner: Laufwerk „Games“ und die Steam-/Nightforge-Ordner dieses Macs, sonst Ordner angeben;
  `--json` liefert Fixture-Einträge, das dauert bei großen Spielen). Die Ausgabe nennt Spiele nach Ordnername, keine Pfade. **Sehen:** `GameKind` jedes installierten
  Spiels, `d3d12From` bei Just Cause 4, Overwatch und Guardians. Die Fixture wächst, die Quote wird neu gemessen
  (`bash tests/StartGuessTest/run.sh`).

### H8. Ein neues Spiel ohne Profil (alle Pakete, 20 min)

- [x] Ein Spiel installieren, das Nightforge noch nie gestartet hat und für das es kein Profil gibt. Play drücken, sonst nichts.
  **Sehen:** der erste Weg, „Versuch n von m“ beim Wechsel, Bild. Ergebnis mit Weg in die Fixture, vorher die Vorhersage wie in H9.

### H9. Blinder Teil der Messung (Paket 3, je Spiel 5 min neben H8)

Für jedes Spiel, das hier zum ersten Mal startet und noch nicht in `tests/StartGuessTest/fixtures/games.json` steht:
- [x] **Vor dem Ergebnis:** die Planzeile des ersten Starts aus dem Protokoll lesen („Start plan for …; now <Weg>, …“). In
  `tests/StartGuessTest/fixtures/blind.json` eintragen: `name`, `key`, `kind` (aus dem `start-evidence.jsonl`-Eintrag des Starts,
  ohne persönliche Pfade), `predicted` (der Weg nach „now“), `predictedOn` (Datum) und `rulesChanged` (`changed` der geltenden Regeln: das
  neuere aus `profiles/way-rules.json` des Testbaus und `wayRules` der signierten Liste).
- [x] **Danach:** `works`, `fails` und `proof` (Datum und Testbau) aus der Runde nachtragen, `bash tests/StartGuessTest/run.sh`.
  **Sehen:** die Zeile „blind: n/m“. Ein Spiel, aus dem danach eine Regel wird, wandert nach `games.json`.

### H10. Anti-Cheat-Spiele: ein Weg (Paket 6, 10 min, ohne Spielstart)

- [ ] Ein Spiel mit Anti-Cheat in den Dateien, ohne Profil-Weg, noch nie gestartet: **Sehen:** auf der Spielseite „Nightforge probiert hier
  nur einen Weg.“ unter der Bewertung. Nach dem ersten bestätigten Start ist der Satz weg; bei einem Spiel mit Profil-Weg steht er nie da.
- [ ] Scheitert der eine Weg: **Sehen:** der Vorhang sagt „Das hat nicht geklappt.“ und „Ein Spiel mit Anti-Cheat bekommt nur einen
  Versuch.“, kein „Versuch 2 von …“. Nightforge wechselt nichts.
- [x] (26.12., aus der App selbst, ohne neue Liste) Nach der nächsten signierten Liste: Counter-Strike 2 zeigt „Anti-Cheat verhindert dieses Spiel auf dem Mac“ (wie andere gesperrte
  Spiele), Team Fortress 2 und andere VAC-Spiele nicht. Die Liste baut der nächtliche Bot, signiert wird von Thomas.
- [ ] Migration: Epic-Spiel mit gespeichertem „Ausgewogen“ und einem Profil ohne MetalFX, „Scharf & flüssig“ aus. **Sehen:** nach dem Start
  der Version „Eigene“ ohne MetalFX, das Bildratenlimit des Profils (falls es eines hat).

### H11. Anti-Cheat und Starter aus FileDetectionRuleSets (Paket 4b, `claude/fdr-erkennung-04`, 20 min, ohne Spielstart)

- [ ] Laufwerk „Games“ einhängen, `bash tests/StartGuessProbe/run.sh` (liest nur). **Sehen:** In der letzten Spalte stehen Starter und
  Anti-Cheat mit Wirkung in Klammern (`stops`, `stopsOnlineOnlyGames`, `onlinePlay`, `unknown`). Kein Spiel, von dem wir wissen, dass es
  läuft, steht mit `stops` da; kein VAC-Spiel hat einen Eintrag. Treffer, die falsch aussehen, mit Spielname notieren.
- [ ] Protokoll: eine Zeile „File detection: rules built in (n)“ mit der App-Datei; nach der ersten signierten Liste mit `fileDetection`
  „File detection: rules from the profile list (n)“. Fehlt die Zeile oder steht dort „no rule file“, Protokoll und Liste notieren.
- [ ] Einstellungen → Mitwirkende: „FileDetectionRuleSets (SteamDB)“ mit „Anti-Cheat und Starter nach Dateinamen“, MIT. Unter Lizenzen
  steht der Text von `LICENSE-filedetectionrulesets`.
- [ ] Ein Spiel mit PunkBuster (alte Ubisoft- oder EA-Spiele, Crysis, F.E.A.R.), falls installiert: Spielseite zeigt „Uses PunkBuster:
  online play with it doesn't work on a Mac, single player usually does.“ (deutsch entsprechend), die Bewertung „Läuft mit Anpassungen“,
  Play bleibt, und der Weg wechselt bei einem Fehlstart wie bei jedem Spiel ohne Anti-Cheat.
- [ ] Ein Spiel mit einem der neuen Starter (Paradox, Wargaming, EA app, Gaijin, MY.GAMES, Nexon, Glyph, Netmarble), falls installiert:
  Spielseite nennt den Starter, „braucht Internet“, im Vorhang kein „Kein Bild“-Warten auf das Starterfenster.
- [ ] Sperre aus den Dateien erst, wenn die signierte Liste `antiCheatListed` trägt (der nächtliche Bot baut sie, Thomas signiert).
  Danach: ein Spiel, das AreWeAntiCheatYet als laufend führt (etwa Marvel Rivals), bleibt spielbar. Ein Spiel mit einem
  sperrenden System, das keine Liste kennt, zeigt „Läuft nicht auf dem Mac“ wie die gesperrten Spiele, und im Protokoll steht
  „its files show … and no list knows the game“.
- [ ] Problembericht eines Spiels mit EQU8 (etwa Splitgate), falls installiert: die Zeile „Detected“ nennt „EQU8 (anti-cheat, effect
  not set)“, und das Spiel startet wie bisher.

### H12. Absturz und Standbild erkennen (`claude/selbstheilung-04`, 30 min, Plan 3.3a)

Prüft die neuen Zeichen nach dem Bild. Nightforge beendet nie etwas und sagt dem Spieler nichts; alles steht im Protokoll.
- [ ] Ein Unity-Spiel (OxyRail oder GTFO) normal spielen und über sein Menü beenden. **Sehen:** keine Zeile „left a crash report“,
  der Weg bestätigt wie bisher (der leere `Crashes`-Ordner zählt nicht).
- [ ] Dead Island 2 auf D3DMetal (wie H1), schwarzes Fenster stehen lassen, 1 min nichts drücken. **Sehen:** zuerst die Zeile des
  Absturzberichts. Wird der Bericht einmal nicht gefunden: „… shows a still picture – in front over the whole screen, no GPU work
  for 45 s …“ und „… runs on with its picture standing still, not counted as working“.
- [ ] Fehlalarme, je 2 min ohne Eingabe, Pad weggelegt: ein Ladebildschirm (Dying Light Windows oder Deliver Us Mars), eine
  Zwischensequenz, das Hauptmenü eines Spiels, das kaum zeichnet. **Sehen:** keine Zeile „shows a still picture“. Steht doch eine da: die Zeile
  mit ihren Zahlen (GPU vorher, Prozessor, Mac) notieren.
- [ ] Ein Spiel mit Anti-Cheat (etwa Elden Ring offline): nichts außer höchstens einer Zeile „… nothing changes for its way“.
- [ ] Overlay öffnen und 1 min offen lassen. **Sehen:** keine Zeile „shows a still picture“ (das Spiel ist unter dem Overlay angehalten).

### H13. Wege aus Berichten auf der Leiter (Plan 3.2, `claude/testbau-dienstag-04`, 10 min, zum Teil ohne Spielstart)

- [ ] Ein Spiel mit DirectX 12 neben Vulkan oder OpenGL und ohne DirectX 11 (etwa Red Dead Redemption 2), ohne Profil und ohne
  gespeicherten Weg, für das Highball, PCGamingWiki oder AppleGamingWiki D3DMetal nennt: Play. **Sehen:** In der Planzeile steht
  D3DMetal als letzter Weg, der erste ist derselbe wie ohne Bericht. Darunter „… d3dmetal on its ladder as a later way, added: … names
  it“. Im Problembericht „· D3DMetal at the end from …“.
- [ ] Ein Spiel der Messung mit Bericht (Dead Island 2, Hogwarts Legacy, GTFO): **Sehen:** keine solche Zeile, die Planzeile wie vorher.
- [ ] Ein Spiel mit Anti-Cheat und ein Spiel mit Profil-Ebene: **Sehen:** keine solche Zeile.

### H14. Selbstheilung über mehrere Plays (`claude/backlog-a-04`, 20 min, Plan 2.6)

Die Simulation kennt weder den Vorhang noch echte Standbilder. Alles steht im Protokoll, der Spieler sieht keine neuen Texte.
- [ ] Dead Island 2 ohne gespeicherten Weg, zweimal oder dreimal Play, jedes Mal das schwarze Fenster über das Overlay beenden (mit
  bewegter Maus, einmal nach 15 s, einmal nach 1 min). **Sehen:** nach 15 s keine Zeile zum Weg, und der nächste Play nimmt denselben.
  Nach 1 min „… left a crash report after its picture“ oder „… was quit by the player … s after its picture, that picture standing
  still, not counted as working – its next start takes …“. Nie „Läuft“ auf D3DMetal.
- [x] Ein Spiel, das läuft, nach 10 s Bild über das Overlay beenden, dann noch einmal Play. **Sehen:** derselbe Weg. Ein bewiesener
  bleibt bewiesen; ein neuer wird beim zweiten Play wieder bis zum Bild beobachtet.
- [ ] Wenn ein Start ohne Bild hängt: die Frage „… startet nicht?“ abwarten, „Spiel beenden“. **Sehen:** „… quit by the player without
  a picture, it "isn't starting" (it did no work) – its next start takes …“, bei einem bewiesenen Weg „once: its proven way stays“.
- [ ] Dieselbe Frage bei einem Spiel, das noch lädt (lange Shader-Vorbereitung, neuer Weg), „Spiel beenden“. **Sehen:** „… (it may still
  be at work) – once: its next start takes the same way“, der nächste Play nimmt denselben Weg. Beim zweiten Mal in Folge „its next
  start takes …“.
- [ ] Ein Spiel auf DXMT oder DXVK, dessen Bild einfriert: 1 min warten, über das Overlay beenden, noch einmal Play. **Sehen:** eine Zeile
  „… that picture standing still, not counted as working“, der nächste Play nimmt den nächsten Weg, nie „Läuft“ auf dem eingefrorenen.
- [ ] „Spiel neu starten“ im Overlay eines laufenden Spiels auf einem neuen Weg. **Sehen:** das Spiel startet wie bisher, ohne spürbare Pause;
  je Start eine eigene Beobachtung.
- [x] Fehlalarm: ein Spiel mit ruhigem Menü (zeichnet kaum), im Menü 20 s warten, über das Overlay beenden. **Sehen:** keine Zeile „that
  picture standing still“. Steht doch eine da: Spiel und Zeile notieren.

## Block I: Leistungsanzeige im laufenden Spiel (`claude/hud-schalter-04`, gut 30 min)

Gebaut am 13.12. nach Thomas' Befund am Fernseher: die Karte „Leistungsanzeige“ im Controller-Menü (beide Sticks 2 s halten) und der
Schalter in Einstellungen › Erweitert wirken auf DXMT sofort, sonst ab dem nächsten Start. Warum je Weg: `docs/TODO.md` › „Leistungsanzeige
im laufenden Spiel“.

**Vorher:** Testbau dieses Zweigs. Für I2, I3 und I9 eine `winemetal.so` mit `dxmt-0.80-hud-toggle.patch`: aus einem `graphics.yml`-Lauf
(Push und Workflow nur mit Thomas' OK) oder lokal mit `scripts/build-dxmt-local.sh claude/hud-schalter-04` (braucht die Metal-Toolchain,
`xcodebuild -downloadComponent MetalToolchain`, Thomas' Wahl). Einspielen bei beendetem Steam und ohne laufendes Spiel: die Datei aus
`<Bauordner>/out/claude_hud-schalter-04/x86_64-unix/` über `~/Library/Application Support/Nightforge/Components/winecx/4.7.3/Libraries/Wine/lib/wine/x86_64-unix/winemetal.so`
kopieren (die Datei hat einen zweiten Namen in `Nightforge Game.app/Contents/MacOS/`, `cp` ändert beide). Rückweg: dieselbe Datei aus
`Components/graphics/<Version>/graphics/x86_64-unix/`. Danach einmal prüfen, dass Steam startet.

- [x] *(überholt, 24.12.)* **I1. Ohne neues Grafikpaket (5 min).** Leistungsanzeige an, ein DXMT-Spiel (OxyRail) starten, Overlay öffnen. **Sehen:** Karte
  „Leistungsanzeige · An“ unter „Bildrate“ mit „Gilt ab dem nächsten Start.“; im Protokoll „Overlay blocks: … hud (next start)“.
  Nichts verspricht ein sofortiges Umschalten, das die alte `winemetal.so` nicht kann.
- [x] *(überholt, 24.12.)* **I2. DXMT, mit Anzeige gestartet (10 min).** Mit der neuen `winemetal.so`: Steam startet beim ersten Spielstart einmal neu (Signatur
  `-hud2-`). Overlay öffnen: Karte ohne Satz darunter. A drücken, „Weiterspielen“. **Sehen:** Die Anzeige ist mit dem ersten Bild weg,
  das Spiel ruckelt dabei nicht; im Protokoll „Overlay: performance HUD off for …, asked of the game at once“. Wieder an: gleiche Stelle,
  gleiche Größe, gleiche Zeilen. Links und Rechts auf der Karte: Aus und An. Ein reines Online-Spiel, das unter dem Overlay weiterläuft:
  Die Anzeige wechselt schon bei offenem Overlay.
- [x] *(überholt, 24.12.)* **I3. Aus den Einstellungen während des Spiels (5 min).** Spiel läuft, „Zu Nightforge“, Einstellungen › Erweitert › „Leistungsanzeige
  in Spielen“ umschalten, zurück ins Spiel. **Sehen:** Die Anzeige folgt; im Protokoll „Settings: performance HUD …, asked of … at once“;
  kein Steam-Neustart, solange das Spiel läuft. Der neue Hilfetext unter dem Schalter passt in zwei Zeilen.
- [x] *(überholt, 24.12.)* **I4. Mit ausgeschalteter Anzeige gestartet (5 min).** Overlay, An. **Sehen:** „Gilt ab dem nächsten Start.“, die Anzeige kommt
  nicht; beim nächsten Start ist sie da (Steam startet dafür einmal neu, wie bisher).
- [x] *(überholt, 24.12.)* **I5. D3DMetal und DXVK (5 min).** Wukong-Benchmark (D3DMetal) und ein Spiel auf DXVK: **Sehen:** „Gilt ab dem nächsten Start.“, der
  Wechsel kommt mit dem nächsten Start. Auf D3DMetal 4.0 erscheint das HUD laut Notiz nicht (`docs/TODO.md`, „MTL_HUD erscheint unter
  D3DMetal 4.0 nicht“): dort nur notieren.
- [x] *(überholt, 24.12.)* **I6. Mac-Fassung (5 min, Valheim).** **Sehen:** „Gilt ab dem nächsten Start.“; beim nächsten Start Anzeige an bzw. aus
  (`MetalForceHudEnabled`, noch nie live gesehen).
- [x] *(überholt, 24.12.)* **I7. Anti-Cheat (2 min, Overwatch, nur das Overlay).** **Sehen:** „Bei Spielen mit Anti-Cheat ab dem nächsten Start.“, im Protokoll
  kein „asked of the game“.
- [x] *(überholt, 24.12.)* **I8. WineD3D (2 min, ein altes DirectX-9-Spiel auf WineD3D).** **Sehen:** keine Karte (auch „Bildrate“ fehlt dort);
  das Pad springt von der Lautstärke zum Bildschirmfoto.
- [x] *(überholt, 24.12.)* **I9. Kosten eines versteckten HUD (15 min, mit Block F).** Messlauf (`gameTest.measurePlay`) eines DXMT-Spiels dreimal: Anzeige aus
  beim Start, an beim Start, an beim Start und per Overlay versteckt. **Messen:** Ø FPS, 1-%-Tief und GPU-Zeit. Beim versteckten Lauf
  können die `metal-HUD:`-Zeilen fehlen (der Modus „disabled“ schaltet vielleicht auch das Mitschreiben ab): notieren. Das Ergebnis
  beantwortet Thomas' offene Frage, ob jedes DXMT-Spiel das HUD versteckt mitladen soll (`docs/TODO.md`).

## Block J: Konsolenmodus am Fernseher (`claude/konsole-vollbild-04`, gut 20 min, am Fernseher)

- [ ] **J1. Vollbild nach Spielende (10 min, Konsolenmodus an, ein Spiel, das du beenden kannst).** Spiel starten, beenden. **Sehen:** Nightforge
  füllt den Schirm, keine Menüleiste oben, kein Dock. Im Protokoll eventuell „Full screen: not whole after the game, put right again“
  (fehlt, wenn es von selbst ganz war). Auch nach einem Spiel, das abstürzt oder als schwarzes Fenster stehen bleibt.
- [ ] **J2. Fernseher verbinden (5 min, Konsolenmodus aus).** Fernseher abziehen, wieder anstecken. **Sehen:** einmal die Frage „Konsolenmodus?“
  mit „Ein Fernseher ist verbunden …“, mit dem Pad bedienbar; „Nicht jetzt“ → beim nächsten Anstecken keine Frage. Anderer Fernseher: Frage.
- [x] **J3. Von selbst (3 min).** Einstellungen › Controller › „Konsolenmodus am Fernseher“ an, Fernseher abziehen und anstecken.
  **Sehen:** Konsolenmodus startet ohne Frage; Protokoll „a TV is connected, it starts by itself“.
- [ ] **J5. Ton (`claude/konsole-ton-04`, 5 min, Kopfhörer per Bluetooth als Ausgabe gewählt, Fernseher/Receiver verbunden).** Konsolenmodus an.
  **Hören/Sehen:** Ton kommt aus dem Fernseher, Hinweis „Ton kommt jetzt aus …“, Protokoll „Console mode: sound to the TV's output“.
  Konsolenmodus aus: Kopfhörer wieder die Ausgabe („Console mode off: sound back to …“). Dann noch einmal an, im Modus selbst die
  Kopfhörer im Menü wählen, Modus aus: bleibt auf den Kopfhörern. Schalter aus: nichts davon.
- [ ] **J6. Schrift am Fernseher (`claude/tv-schrift-04`, 15 min, am Fernseher, 1920 × 1080, von der Couch).** Nightforge am Fernseher, Schalter
  „Größere Schrift“ aus (Einstellungen › Erweitert). **Sehen:** Bibliothek, Spielseite, Einstellungen und Blätter lesbar von der Couch
  (Grundstufe 1,35). Schalter an: sichtbar größer (1,6), nichts abgeschnitten. Dann das Blatt eines Spiels (Far Cry 3) › Optionen ›
  „Erweitert“, bei Schalter aus und an: Titel, Karten, Grafikweg- und FPS-Zeilen, Umschalter links und rechts ganz sichtbar, lange
  Zeilen laufen auf eine zweite Zeile um. **Schalter:** in Einstellungen sind die Schalter mit der Schrift gewachsen, „Sprache“, „Keep the Mac awake“ und „After Launch“ sind Knopfreihen; mit dem Pad bedienbar (A schaltet, Fokusring sichtbar), am Mac bei 1,0 unverändert. **Wählen:** gefällt 1,35 und 1,6, oder lieber andere Werte (`TextLevels`, eine Stelle).
  Am Mac-Schirm unverändert: aus = normal, an = etwas größer. Entwürfe der Bilder: `tests/TextScaleRenderTest` (`NIGHTFORGE_RENDER_OUT`).
- [ ] **J4. Zeiger (5 min, Dead Island 2 oder ein anderes Spiel mit gefangener Maus, nur Pad).** **Sehen:** kein Zeiger im Bild; Maus
  bewegen → Zeiger da; Maus ruhen lassen, Pad benutzen → wieder weg. Protokoll „Pointer: moved out …“ am Vorhang; holt
  das Spiel den Zeiger selbst zurück (REANIMAL und andere mit Unreals CommonUI), steht dort einmal „the game sets it itself, left to it“.

## Block O: Cloud-Abgleich bei GOG und Epic (`claude/spielstand-cloud-05`, gut 60 min, zu 0.4.1 und 0.5)

Was die Programme allein tun, ist gegen einen eigenen Server belegt (`tests/CloudSyncTest/probe.sh`). Hier geht es um die echten Stores: ob gogdls Protokoll und legendarys Liste dort genauso aussehen. **Nie ein Spiel nehmen, an dessen Stand etwas liegt.**

- [ ] **O1. Spiele aussuchen.** Je ein GOG- und ein Epic-Spiel mit Cloud-Ständen, das noch **nie** gespielt wurde, am besten ein kleines kostenloses. Vorher in GOG Galaxy oder auf Epics Seite nachsehen, dass dort kein Stand liegt. Liegt einer da, ein anderes Spiel nehmen.
      `K` ist der Datenordner von Nightforge. Notieren: `ls "$K/Backups"`.
- [ ] **O2. Erste Runde mit Netz.** Installieren, starten, einmal speichern, beenden. **Bestanden:** Danach steht „Spielstand gesichert“, in `K/GOG/cloud.json` oder `K/Epic/cloud.json` hat das Spiel Einträge unter `here` und `there`, und in
      `wine.log` steht keine Zeile „GOG's saves of …“ oder „Epic's saves of …“. Den Weg vom Beenden bis zum grünen Zeichen stoppen: Er enthält jetzt einen Download der Stände.
- [ ] **O3. Zweite Runde.** Starten, weiterspielen, speichern, beenden. Wieder „Spielstand gesichert“, kein Konflikt. Der Start darf nicht spürbar länger dauern als vorher.
- [ ] **O4. Neu installiert, erster Start ohne Netz (der Fall, um den es geht).** Spiel über Nightforge entfernen. Seinen Spielstandordner (`folder` in `cloud.json`), falls er noch da ist, umbenennen (`mv ORDNER ORDNER.runde3`), nicht löschen.
      Neu laden, WLAN aus, starten, **neu anfangen**, unter demselben Speicherplatz sichern, beenden. WLAN an, noch eine kurze Runde.
      **Bestanden:** „Auf diesem Mac und bei GOG liegen verschiedene Spielstände. Beide bleiben, wie sie sind.“, in `wine.log` „changed here and in the cloud – nothing moves, both stay“, ein neuer Ordner in `Backups/` mit dem Stand dieses Macs.
      Beim nächsten Mal nur die Zeile unten, nicht wieder das Blatt.
- [ ] **O5. Die Cloud ist noch da.** Nightforge beenden, den Spielstandordner in `ORDNER.runde4` umbenennen, das Spiel **mit** Netz starten. **Bestanden:** Der Stand aus O3 ist im Spiel, nicht der neue Anfang aus O4.
- [ ] **O6. Beenden während des Abgleichs.** Nach einer Runde sofort ⌘Q. **Bestanden:** Nightforge sagt, dass es noch auf den Spielstand wartet, und geht dann von selbst; `wine.log`: „waits, at most 30 s: a save is on its way“. Ein zweites ⌘Q geht sofort.
- [ ] **O7. Epic mit Ständen im Spielordner, falls eines da ist.** In legendarys `installed.json` liegt `save_path` im Ordner des Spiels. Nach einem Start enthält der Ordner in `Backups/` nur Stände, keine Spieldateien.
- [ ] **O8. Nightforge ist beim Ende nicht da.** Das GOG- oder Epic-Spiel starten, Nightforge beenden, weiterspielen, speichern, das Spiel beenden. Nightforge öffnen und eine Minute warten. **Bestanden:** In `cloud.json` steht beim Spiel
      `open` auf `false`, und der Stand liegt in der Cloud (GOG Galaxy oder ein zweiter Rechner, falls zur Hand). Danach ein Start: kein Konflikt, nicht länger als sonst.
- [ ] **O9. Windows- und Mac-Version (nur GOG, falls ein Spiel beide hat).** Die Windows-Version spielen und speichern, über Nightforge entfernen, die Mac-Version laden und starten. **Bestanden:** Der Stand der Windows-Version ist da, oder das Spiel
      meldet einen Konflikt; nie ist nach der Runde der Stand in der Cloud kleiner als vorher.
- [ ] **O10. Umzug (falls ein Spiel seine Stände im Spielordner hat).** Auf ein anderes Laufwerk verschieben, starten, speichern, beenden. **Bestanden:** „Spielstand gesichert“, kein Konflikt.
- [ ] **O11. Von 0.4.0 herüber (mit einem dritten, nie gespielten Spiel, solange 0.4.0 noch installiert ist).** In 0.4.0 eine Runde mit Netz spielen und speichern. Noch einmal mit Netz starten, dann WLAN aus, weiterspielen, speichern, beenden.
      Die neue Fassung einspielen, WLAN an, das Spiel starten. **Bestanden:** kein Konflikt, der letzte Stand ist im Spiel und nach der Runde „Spielstand gesichert“; der neueste Ordner des Spiels in `Backups/` enthält `Cloud` mit dem Stand davor.
- [ ] **O12. Update mit Ständen im Spielordner (falls ein Spiel sie dort hat: `folder` in `cloud.json` liegt im Ordner des Spiels).** WLAN aus, weiterspielen, speichern, beenden. Nightforge beenden. Ein Update vortäuschen: in `K/GOG/installed.json`
      beim Spiel `build`, bei Epic in legendarys `installed.json` `version` auf einen anderen Wert setzen (vorher eine Kopie der Datei; Epic lädt dann das ganze Spiel neu, also ein kleines nehmen). WLAN an, Nightforge öffnen, „Aktualisieren & spielen“.
      **Bestanden:** Im neuesten Ordner des Spiels in `Backups/` liegt der Stand der Runde ohne Netz, er ist im Spiel, und nach der Runde steht „Spielstand gesichert“. Er ist schon in der Cloud, bevor das Update lädt (`open` in `cloud.json` steht dann auf `false`). Ob ein echtes Update dort eine eigene Datei ablegt, zeigt das nicht; das belegt nur `tests/CloudSyncTest`.
- [ ] **O13. Danach.** Diese Spiele entfernen. Aus `Backups/` nur ihre Ordner löschen, dazu `ORDNER.runde3` und `ORDNER.runde4`.

**Rot, sofort aufhören:** Ein Stand, der in O2 oder O3 hochging, ist in O5 nicht mehr da. Dann nichts weiter starten; der Stand liegt in `ORDNER.runde3`, die letzten auch in `Backups/`. Das Protokoll sichern.
