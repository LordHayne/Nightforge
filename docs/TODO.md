# Nightforge – offene Punkte

Neue Punkte unten in den passenden Abschnitt, Erledigtes löschen (die Geschichte steht im Git-Log).
Jeder Punkt nennt, wo man anfängt.

**So liest sich ein offener Kasten** (alle 255 durchgesehen am 25.12.). Neue bekommen dasselbe Wort, es zählt `grep -c '^ *- \[ \] (ansehen)' docs/TODO.md`:

| Kasten | Heißt | 25.12. |
|---|---|---|
| `- [ ] (ansehen)` | Gebaut und mit Tests. Fertig, sobald es jemand am Gerät gesehen oder gehört hat | 121 |
| `- [ ] (Thomas)` | Wartet auf seine Entscheidung | 11 |
| `- [ ] (Release)` | Geht erst mit dem Merge auf `main` oder danach | 26 |
| `- [ ] (später)` | Mit Absicht nach 0.4.0 | 67 |
| `- [ ]` ohne Wort | Wirklich offen: Ursache unbekannt oder noch nicht gebaut | 17 |

23 Kästen sind weg: drei zeigt das Protokoll der Nacht schon, fünf waren überholt, fünfzehn eine Regel, ein Befund oder doppelt.

**Seit dem 25.12. mittags** sind 20 der 30 Kästen, die auf Thomas warteten, entschieden: Er überließ sie Heinzel (11:58). Was 0.4.0 betrifft, ist gebaut, der Rest trägt `(später)`.
Bei Thomas bleiben Lizenzen, Geld, öffentliche Texte und was seine Hände am Fernseher braucht.

**Wirklich offen, nach Gewicht.** Bis auf eines (die Seite vor dem ersten Bild) braucht jedes den Fernseher, einen Spielstart oder Thomas' Ohren:

1. God of War in großen Szenen: Mit der Voreinstellung „Ultra“ 6 bis 7 Bilder, der Speicher ist nicht die Ursache (nächster Abschnitt). Offen, welche Stufe es ist; davon hängt der Eintrag mit der Grafikstufe ab.
2. Ton am Receiver: Knattern in God of War, die Lücke von 100 ms, 7.1 (Abschnitte „Fernsehrunde am neuen Fernseher“ und „Engine-Fixes“).
3. Blasses Bild am TCL: nach dem Kabelwechsel am 28.12. (`FERNSEHER-VERGLEICH.md`).
4. Direct am Fernseher messen, OpenGL-Spiele nach 0.4.0; dazu die Testnacht über alle Spiele.
5. Just Cause 4: Fehlen Flächen (Tessellation auf DXMT 0.80)?
6. Kleineres: langes Vibrieren nach dem Einschalten des Konsolenmodus, Mafia II mit doppeltem Ton, eine Seite, auf die ein Spiel vor seinem ersten Bild wartet, Messläufe des Leistungs-Audits.

## Release 0.4.1 (Thomas 30.12. 11:18, über Heinzel: „einige Fixes machen wir noch mit 0.4.x“)

Zweig `claude/release-041` ab `v0.4.0`, dazu `main` mit der Seite zu 0.4.0. Nur Fehlerbehebungen. Alles kommt aus dem 0.5-Stand (`claude/stand-05`), wo es schon durch die Testkette
ging; in jedem Commit steht, woher er stammt. Im 0.5-Stand bleibt es ebenfalls, nach dem Release kommt `main` dort hinein.

**Drin (30.12.):**
- [ ] (ansehen) **Einrichtung trotz Steam für den Mac** (Issue 74 auf GitHub, 1.1.2027). Mit einem installierten Mac-Spiel kam der erste Start nie, und die Steam-Karte zeigte nur „Verwalten“: kein Weg zu den
      Windows-Spielen. Jetzt entscheidet `SetupModel.isNeeded`, die Willkommensseite lässt sich überspringen (`setupSkipped`), die Karte hat „Windows-Spiele einrichten“ (`LauncherState.Account.macOnly`).
      Vorher und nachher nachgestellt in `tests/MacGamesFirstTest`. Mit echtem Steam sehen wir es bei Thomas' Neuinstallation.
- [ ] (ansehen) **Cloud-Spielstände bei GOG und Epic** gehen nicht mehr verloren (`CloudSaveRecord`, aus `claude/spielstand-cloud-05`, 1c844284). In 0.4.0 löschte gogdl in der Cloud, was auf dem Mac fehlte, und
      bei Epic galt der jüngste Stand, auch wenn er nur zehn Minuten alt war. Jetzt ersetzt ein Stand nur den, aus dem er entstanden ist; sonst bewegt sich nichts, und beide bleiben. Belegt mit beiden
      echten Programmen gegen einen eigenen Server (`tests/CloudSyncTest/probe.sh`), mit den echten Stores noch nicht (Block C der Live-Liste). Das Blatt zum Wählen kommt mit 0.5. Wer eine nicht
      hochgeladene Runde aus 0.4.0 hat, sieht einmal „verschiedene Spielstände“.
- [ ] (ansehen) **Pause im Overlay:** Verbindungen, auf die ein Windows-Spiel wartete, blieben nach dem Weiterspielen stumm (`wrapper/after-pause.c`, Studie: `docs/STUDIE-SCHNELLFORTSETZEN.md`).
      63 von 63 Läufen ohne Spiel gut, in einem Spiel noch nicht gesehen. Rückweg: `pause.wakeWaits` auf `false`. Die Drossel für Tessellation aus dem 0.5-Stand ist nicht dabei.
- [ ] (ansehen) **Spielzeit** zählt weder den Schlaf des Macs noch die Pausen im Overlay.
- [x] **Mehrere Pausen in einer Minute zählten als langsames Spiel** (31.12., Palworld im Nachttest: 60 Bilder zwischen den Pausen, beim nächsten Start auf 40 begrenzt). Die Zeile im Protokoll nennt nur die längste Pause; eine Minute mit mehreren zählt jetzt nicht mehr
      (`FramePacing.rates`, `SlowPlay.crawled`; Prüfung in `tests/D3DMetalPaceTest`).
- [x] **Über 8 MB begann das Protokoll mitten unter einem laufenden Steam neu** (31.12., Palworld im Nachttest). Seine Spiele schrieben im alten weiter: Bis Steam neu startete, sah Nightforge weder ihre Bildrate noch einen Absturz.
      Jetzt erst, wenn kein Programm mehr hineinschreibt (`GameLog.handleForSteam`, `tests/EngineLayoutTest`).
- [x] **Umlaute in Ordner- und Laufwerksnamen** (31.12.). Der Mac schreibt „ü“ in Pfaden oft als zwei Zeichen, Windows als eines; auch é, が und Koreanisch. Alles mit echtem Wine und einem
      eigenen Windows-Programm in „Spiele für uns/Überraschung“ belegt, ohne Spiel:
      - Die Erlaubnis für ein Spiel galt dort nicht: keine Bildbegrenzung, kein Schutz vor den Abstürzen auf D3DMetal, kein Aufwachen nach der Pause. Sie gilt jetzt in jeder Schreibweise, auch
        wenn ein Pfad beide enthält (`wrapper/d3dmetal-pace-rules.c`).
      - Aus dem Dock gestartet, las Nightforge in der Prozessliste „M-CM-<“ statt „ü“. Mac-Spiele auf so einem Laufwerk galten als nicht gestartet, Windows-Spiele nur dank ihres Arbeitsordners
        als laufend (`ProcessList`, dazu die beiden Skripte).
      - Einstellungen je Programm (Grafikweg, DLLs, Windows-Version) landeten bei „Überraschung.exe“ unter einem falschen Namen (`Engine.registryFile`).
      - Eine Steam-Bibliothek, die Nightforge auf einem Laufwerk mit Umlaut angelegt hat: Ältere Spiele fanden ihre eigenen Dateien nicht. Vorhandene Einträge berichtigt Nightforge vor dem
        nächsten Start von Steam (`Legendary.windowsPath`, `SteamLibraries.spellOut`).
      - Der Problembericht nannte den Rest eines Laufwerksnamens mit Umlaut („…rgens Platte“) (`GameLog.spelledOut`).
- [x] **Vier kleine Fehler** (31.12., `claude/kleine-041`, aus `claude/kleine-fixes-05`; mit Tests, in keinem Spiel gesehen):
      - Unity-Spiele mit Umlaut in Firma oder Titel (Röki) bekommen ihre Auflösung wie jedes andere (`GameResolution.unityKey`).
      - Geht der Mac mitten im Spiel auf Akku oder in den Stromsparmodus, drücken die Minuten danach die gelernte Bildgrenze nicht mehr (`SlowPlay.beforeHeld`). Den Wechsel auf Akku schreibt Nightforge erst jetzt ins Protokoll.
      - Liegt Nightforge in einem Ordner mit Umlaut, erkennt das Beenden-Skript ein neu geöffnetes. Liegt sein Datenordner in einem, wartet es wieder auf ein laufendes Windows-Spiel. Vorher beendete es dort Steam samt Spiel.
        Nicht dabei: Pfade, die das Beenden-Skript einmal mit „ü“ als einem und einmal als zwei Zeichen bekommt. Das kommt mit 0.5 (`ProcessList.spellingFunctions`).
      - Ein halber Steam-Download auf einem angesteckten Laufwerk zählt in „… sind wieder da“ nicht mehr mit (`DriveTakeover.back`).
- [ ] (ansehen) **Spiele mit Cheat-Schutz** laufen unter dem Overlay weiter, sie werden nicht mehr angehalten.
- [ ] (ansehen) **Shader, die kein Spiel mehr braucht**, gehen von selbst: eine alte D3DMetal-Fassung eine Woche nach dem letzten Gebrauch, die Shader eines entfernten Spiels einen Tag, nachdem
      es fehlte. Im Zweifel bleibt alles. `tests/ShaderTidyProbe` zeigt vorher, was gehen würde. „Shader leeren“ vergisst nicht mehr, dass ein Spiel schon gespielt wurde.
- [ ] (ansehen) **Absturz gleich nach dem ersten Bild** ist kein gelungener Start mehr (`PictureCrash`, Anlass: SOMA).
- [ ] (ansehen) **Rockstar und EA app:** Ein Start wartet auf das Spiel, nicht auf den Launcher (Stufe 0, `docs/ENTWURF-ROCKSTAR-EA.md`). Mit keinem echten Launcher geprüft, darum nicht im Versionstext.
- [ ] (ansehen) **Satz beim ersten Start** kommt, solange Shader gebaut werden, und nach einem macOS-Update.
- [ ] (ansehen) **Ein Download, der während eines Spiels fertig wird:** Die Einrichtung wartet auf eine freie Minute statt auf das erste „Spielen“.
- [ ] (ansehen) **Konsolenmodus:** weicher Bildwechsel im Hintergrund; über einem gespielten Spiel stand „Installiert“ statt „Weiterspielen“, sobald drei Spiele gespielt waren.
- [ ] (ansehen) **Mit dem Controller erreichbar** (Durchsicht vom 30.12.): „Leeren“, „Einrichten …“ und „Nach Updates suchen“ in den Einstellungen. Die Leiste nennt kein Ⓐ mehr, wo es nichts tut, und die
      Bibliothek des Konsolenmodus nennt am Xbox-Controller LT und RT.
- [ ] (ansehen) **Zwei Kleinigkeiten aus der Durchsicht:** Bei Spielen, die ihr Anti-Cheat aufhält, stand der Grund zweimal auf der Seite, kurz und lang; jetzt nur noch der lange Satz. In der Bibliothek des
      Konsolenmodus klebte „GOG hat dich abgemeldet …“ an den Regalen; jetzt mit Abstand.
- [x] **Problembericht** (Durchsicht vom 30.12.): Der volle Name aus macOS, Steams Anmelde- und Anzeigename und die Kontonummer standen noch in Fehlerzeilen und Startparametern, die in die Zwischenablage gehen.
      Jetzt fallen sie heraus, und die Grafikzeile ist immer englisch. Grenze: Anzeigenamen bei Epic und GOG gehen nur aus den Startparametern des Stores heraus.
- [x] **Windows-Umgebung:** Die Verknüpfung zum Schreibtisch des Macs („My Mac Desktop“) geht beim nächsten Start von Steam weg, und ein Spiel aus einer CrossOver-Flasche richtet nichts mehr in Nightforges
      Umgebung ein (`tests/test_own_bottles.py`).

**Dazu aus Thomas' Testrunde (1.1.2027):**
- [ ] (ansehen) **Unity-Spiele starten von Anfang an im Vollbild** (`GameResolution.unityPlan`, aus `claude/kleine-fixes-c-05`, be509846). Cat Quest kam mit 1920×1018 auf 1920×1080 in einem Fenster; als Fenster zählt jetzt auch eines, dem oben
      nur die Menüleiste fehlt (`GameResolution.fillsScreen`). Was der Spieler im Spiel selbst wählt, bleibt. Cat Quest und EARTHLOCK noch einmal starten.
- [ ] (ansehen) **4K am Fernseher** ging mit Dishonored 2 beim Start verloren und kam nicht wieder. Das Spiel verlangt 1920×1080, und Wine nimmt den ersten Bildmodus dieser Größe, den ohne 4K (`find_best_display_mode`). Jetzt lässt
      `wrapper/sharp-picture.c` einen Wechsel auf dieselbe Größe mit weniger Pixeln aus, seit der zweiten Runde am Fernseher auch bei anderer Bildrate (Dishonored 2 verlangt 120 Hz, der Fernseher stand auf 60; nur wer
      „Am schnellsten“ oder keine Grenze wählt, bekommt den schnelleren Modus), nur mit Erlaubnis, nie bei Anti-Cheat, nicht in Wines Retina-Modus (Rückweg: `picture.keepSharp` auf `false`). Dazu setzt `TVPicture.gameEnded` 4K nach dem
      Spiel neu, wenn der Fernseher das Bild von vorher zeigt; ein anderes gilt als Wahl des Spielers. Mit nachgespieltem Bildschirm geprüft, im Spiel noch nicht.
- [ ] (ansehen) **„Wie lief es?“ nur mit Anlass** (`AfterPlay`, aus dem 0.5-Stand): beim ersten Mal und nach einem Absturz, dazu das Blatt, wenn ein Spielstand nicht hochkam oder zum ersten Mal zwei verschiedene daliegen. Sonst eine Zeile.
- [ ] (ansehen) **Nach rechts bleibt der Controller in seiner Zeile** (`PadFocus.nearest`): Von „Alle Spiele“ ging es erst nach oben in die Leiste. Gilt überall, in die Leiste führt nur oben.
- [ ] (ansehen) **Erlaubnis bei Epic** (`PageCatch.asksPermission`): Spirit of the North nahm im Menü keine Taste und keinen Klick an, bis Thomas auf Epics Seite zugestimmt hatte. Der Hinweis „hat eine Seite geöffnet“ kommt je Spiel
      nur einmal, und den hatte der Nachttest verbraucht. Jetzt: „… braucht einmal deine Erlaubnis bei Epic“, 30 s lang, bei jedem Start, bis die Seite nicht mehr kommt. Spieletests zählen nicht mehr als gesagt. Mit einer echten Seite noch
      nicht gesehen (Cat Quest öffnet noch eine). Später: die Erlaubnis vor dem Start holen, auf Nightforges eigener Seite, falls Epic sie vorab verrät.
- [ ] (ansehen) **„Seite zeigen“ im Spielmenü:** Die Seite ging auf und lag gleich darauf unter Nightforge. Der Browser war schon vorn, Nightforge holte sich für die Übergabe trotzdem selbst nach vorn, und das kam zu spät an. Jetzt bleibt
      Nightforge im Hintergrund, wenn der Browser vorn steht, und gibt einmal weiter, falls es doch von selbst nach vorn kommt (`giveFront`). Am Fernseher mit Cat Quest ansehen.
- [x] **Die Zeile „… hat eine Seite geöffnet“ war nie zu sehen:** Ihr Fenster war seit dem 24.12. 0 × 0 Punkte groß und galt trotzdem als sichtbar, L3 + R3 öffnete also eine Seite, von der keiner wusste. Gefunden mit einem
      Bildschirmfoto im Spieletest, behoben in `GamePageNote.line`; der Test misst jetzt das echte Fenster und nicht nur eine Zeichnung.
- [x] **Beide Bildschirme schwarz nach dem Spielen** (Thomas 1.1. 17:32, nach My Time at Sandrock, Konsolenmodus aus): Nach dem Ende eines Spiels stellt Wines `explorer.exe` die Größe vom Beginn der Sitzung wieder her. Nightforge hat den Fernseher
      da schon wieder auf 4K, also merkt Wine sich den Wechsel und holt ihn nach, sobald `explorer.exe` vorn ist: Es nimmt sich alle Bildschirme und gibt sie nicht mehr her, erst das Ende von Nightforge half. Jetzt bekommt Wines Desktop die Bildschirme nie
      (`wrapper/sharp-picture.c`) und ist keine App im Dock mehr, der macOS den Platz vorn gibt (`hide-steam-dock.m`). Spur: Arbeitsnotizen, `schwarz-0101/`. Nachgestellt am 1.1. um 18:11 in einer eigenen Wine-Umgebung (Vollbild angemeldet und nicht abgemeldet, Fernseher danach auf anderem Bild, `explorer.exe` nach vorn): vorher beide
      Bildschirme schwarz, mit der Korrektur abgewiesen und das Bild bleibt.
- [ ] **Dishonored 2 nach einem Absturz beim Start nur in 1080p** (Spieletest 1.1. 17:58, 0.4.2): Beim Umschalten ins Vollbild war kurz Chrome vorn, das Spiel legte ein Bild mit 0 × 0 Punkten an und brach ab. Nightforge startete es selbst noch einmal, aber der
      Fernseher stand da noch auf dem Bild des abgebrochenen Spiels. Vor dem zweiten Versuch 4K zurückholen, wie nach dem Spiel (`TVPicture.gameEnded`). Der nächste Start um 18:04 lief ohne Absturz und in 4K.
- [ ] (ansehen) **„… hat eine Seite geöffnet“ ohne Seite** (Thomas 1.1. 17:16, My Time at Sandrock: „es war nur von mir noch der Chrome Browser geöffnet“): Beim Umbau ins Vollbild gab macOS zweimal kurz Chrome den Platz vorn,
      und Nightforge schloss daraus auf eine Seite. Jetzt hinterlässt `open-page.sh` eine Marke, wenn ein Spiel wirklich eine Adresse öffnet, und nur dann kommt die Zeile. Bei Mac-Fassungen lässt es sich nicht wissen, dort sagt Nightforge beim Start nichts.
- [x] **Zurück von der Seite im Browser ohne Flackern:** Chrome und Cat Quest holten sich am 1.1. gut fünf Sekunden lang gegenseitig nach vorn. Im Konsolenmodus wird der Browser jetzt ausgeblendet, bevor das Spiel kommt; „Seite zeigen“ holt ihn zurück.
      Im Spieletest um 16:46 sprang der Browser danach noch ein- bis zweimal vor: Cat Quest minimiert sich hinter ihm und bekam den Platz vorne, während sein Fenster noch verschwand, und Nightforge holte das Browserfenster
      selbst wieder (`reachWindowOverGame`). Jetzt wartet `backFromPage`, bis das Fenster weg ist, und der Vorhang deckt den Weg zurück. Spiele, die ihr Bild behalten, kommen weiter ohne Vorhang. Gesehen am 1.1. um 17:08 am Fernseher: dreimal in gut einer Sekunde zurück, auf den Bildern nur Browser, Vorhang, Spiel. Ab der vierten Seite in einem Spiel greift die alte Regel, dort kam der Browser
      vor dem Vorhang noch einmal kurz.
- [x] Gegenlesen vor dem letzten Bau: 4K kommt auch nach „Spiel neu starten“, nach einem zweiten Grafikweg und nach einem Spiel zurück, dessen letzter Prozess erst später endet. Eine Seite, die der Spieler geöffnet hat, holt das Spiel nicht mehr weg.
- [ ] (später) Aus demselben Gegenlesen: Scheitert das Hochladen eines Spielstands erst nach 90 s oder nach dem Schließen von „Willkommen zurück“, steht das nirgends mehr. Ein Fernseher mit 120 Hz fällt auf 1080p, wenn das Spiel 1080p mit 60 Hz will.
      Wählt jemand beim ersten Start eines Unity-Spiels ein Fenster in Bildschirmgröße, wird daraus beim zweiten Start einmal Vollbild.
- [x] Das Protokoll nannte bei GOG-Spielen Epics Cloud. Auf dem Ladebildschirm stand es richtig.
- [x] DXMT 0.81 bleibt draußen: In einem von zwei Starts blieb Just Cause 4 nach „Fortfahren“ stehen. Aufnahme in den Arbeitsnotizen, weiter mit 0.5.
- [x] Block B 1 bis 3 und Block C bestanden. Cat Quest und Dishonored 2 haben dabei keinen Spielstand verloren.
- [ ] (später) **Just Cause 4 läuft unter dem Overlay weiter, statt anzuhalten:** Epic sagt für das Spiel, dass es ohne Netz nicht startet (`canRunOffline`), und Nightforge liest das als „nur online“. Für die Pause ist das zu grob, ein
      Einzelspieler-Spiel darf stehen. Vorher klären, was Epics Angaben sonst hergeben (Einzelspieler, Online).

**Nicht drin:** Selbstprüfung ohne Steam (`claude/selbsttest-041-04`, 0.5: eine neue Fähigkeit, die sich vor jeden Start der Windows-Umgebung hängt und noch nie unter Wine lief; erst nach der
Trennung der Windows-Sitzungen übertragen), DualSense (`claude/dualsense-041-04` ist ein Entwurf mit einem geprüften Rechenteil, fünf Entscheidungen sind offen), Tessellation-Drossel und Grafikwerte in Stufen, Entdecken, Einschätzung, Mod-Loader, Absturzpaket, Import, Erfolge, VR.

**Audit vom 30.12.** (nur gelesen, `v0.4.0..76363cc6`): kein Blocker, kein Datenverlust. Behoben sind der Problembericht und vier ungenaue Sätze im Versionstext. Bewusst so gelassen:
- [ ] (später) **Pause bei Spielen, die ein Launcher mit bloßem Namen startet** (Control: `Control_DX11.exe -AUTH_LOGIN=…`): `play-permit.c` erkennt nur Programme mit vollem Windows-Pfad, dort wirkt der Pause-Fix also
  wohl nicht, wie auch die übrigen Erlaubnisse. Kein Rückschritt gegenüber 0.4.0. Weg: das Arbeitsverzeichnis mitprüfen, wie `GameOverlay.runsFrom`. Vorher in `wine.log` nachsehen, was Wine übergibt.
- `PictureCrash` kann den Absturz eines Steam-Helfers dem Spiel zurechnen, wenn das Spiel in denselben 30 s ohne Eingabe endet. Dann verliert ein Weg höchstens seine Bestätigung.
- Lädt Rockstars oder EAs Launcher länger als 3 Minuten ohne Fenster, endet das Warten (`StarterWait.quietLimit`) mit einem Hinweis, obwohl er noch arbeitet. Der Grafikweg bleibt, wie er ist.

**Audit vom 31.12.** (zwei Prüfer, `v0.4.0..acf61126`): freigegeben. Behoben sind der Controller auf der Spielseite (von „Zurück“ nach unten kam „Ändern …“ statt „Spielen“), ein Satz im Versionstext, Pausen bei
Programmen mit Klammern im Namen und der alte Hitze-Vermerk aus einer Sitzung unter 0.4.0. Danach noch, aus der Prüfung des Imports: Ein Spielstand-Ordner, der da ist, aber nicht gelesen werden kann, galt als
leer (`CloudSaveBackup.files`). Nightforge meldete ihn als abgeglichen, und mit nachgebauten Clouds ging dabei selten auch ein Stand verloren. Jetzt wird er nicht abgeglichen, und war er vor dem Start nicht
lesbar, ersetzt danach nichts den Stand in der Cloud, es bleibt bei einem Konflikt. Bewusst so gelassen:
- [ ] (später) **Ein Update über einen beschreibbaren, aber nicht lesbaren Spielstand-Ordner** (Rechte 300) läuft ohne Kopie weiter. War das Hochladen vorher gescheitert und bringt das Update eine eigene Datei
  mit, ist die Runde weg. War immer so und ist sehr künstlich. Weg: bei „nicht lesbar“ das Update aufschieben, bei „zu groß“ wie bisher weiter.
- [ ] (später) **`ShaderTidy` kann in zwei seltenen Fällen den Shader-Cache eines installierten Spiels nehmen**, die Folge ist nur ein längerer Start: Das Spiel liegt auf einem abgesteckten Laufwerk, und Steams Liste nennt
  es dort nicht; oder Nightforge sah das Spiel seit dem Update nie, und ein entferntes hat denselben Programmnamen.
- [x] **Ein GOG-Start** von Hand: Dishonored 2 am 1.1.2027.

**Bis zum Release:** Testkette, Testbau einspielen, Nachttest (Block A in `docs/RELEASE-0.4.1-LIVE.md`), Audit über `v0.4.0..claude/release-041`, Runde mit Thomas (Block B), Versionstext
`docs/release-notes/v0.4.1.md` lesen lassen. Push, Tag und Release erst mit Thomas' Ja.

## Release 0.4.0 (Thomas 23.12.: „Gleich 0.4.0“)

0.3.8 entfällt: alles daraus steckt im Zweig `claude/ein-aus-04`. Ab jetzt kommen nur noch Fehlerbehebungen dazu. DXMT 0.81 (LGPL, erst
fragen) folgt als eigene 0.4.x, VR wird das Hauptthema von 0.5 (Thomas 27.12.). Die 40 geprüften Spiele aus `ENTWURF-SMARTER-START.md` 2.5 (heute 22) halten den Release nicht auf.
- [x] `main` mit der neuen Seite in den Arbeitszweig geholt (23.12.).
- [x] Zweige zusammengeführt, nachgesehen am 24.12. 08:31 auf `claude/konsole-flaeche-04`: Audit der Anzeigen (beide Teile), Selbsttest samt `way-check.exe` für den
      Release, Smart Start, Kauf sofort, Hinweise und Tour. Draußen, mit Absicht: `claude/selbsttest-041-04` (0.4.1, unter Wine nie gelaufen),
      `claude/dxmt-081-04`, VR, `claude/shader-tempo-04`, `claude/github-laeufe-04` (PR 64, nächste Zeile).
- [x] (Release) PR 64 (GitHub-Läufe) in `main`, mit PR 66 am 28.12. Vorher stand hier: PR 64 in `main`, danach die Pakete dort bauen lassen. Er kollidiert mit 0.4.0 in vier Dateien (`ci.yml`, `components/sources.json`, ROADMAP, TODO).
      Aufgelöst liegt beides seit dem 25.12. auf `claude/release-mit-pr64-04` (499 Python-Tests grün, nicht gepusht): Dort haben auch `way-check.yml` und `game-start.yml`
      die neuen Actions. Kommt 0.4.0 zuerst in `main`, geht dieser Zweig als neuer Stand von PR 64 hinterher.
- [x] PR 41 (Bauteile) durchgesehen am 25.12.: Er bringt das Controller-Paket `-33` (statt `-15`), Grafik `-20` (statt `-17`) und DXVK 3.2.1. DXVK 3 lädt Nightforge nur zusammen mit
      KosmicKrisp, und das steht nicht in der Liste, also ändert sich dort für niemanden etwas. Das Controller-Paket hat auf diesem Mac noch kein Spiel gesehen: vor dem Unterschreiben einmal mit Controller starten.
- [ ] (Release) Texte für README und Seite liegen auf `claude/release-texte-04` (`docs/RELEASE-0.4.0-SEITE.md` mit Vorher und Nachher), sie gehen erst nach dem Release online.
- [ ] (Release) Thomas: Listen unterschreiben (PR 40 Spieleprofile, PR 41 Bauteile).
- [ ] (Release) PR 28 („Leistung zuerst“, 28.10.) schließen: nur TODO-Text, veraltet und mit Konflikt. Was davon noch offen war, steht jetzt unter „Aus PR 28 übernommen“.
- [ ] (Release) Dependabot PR 21 bis 26 schließen, sobald PR 64 in `main` ist: Er hebt dieselben Bausteine an (cache 6.1.0, setup-python 7.1.0, upload-artifact 7.0.2, download-artifact 8.0.2).
- [x] Live-Runde nach `docs/RELEASE-0.4.0-LIVE.md`: am 27.12. alle sechs Schritte am Fernseher gesehen und in Ordnung (Thomas: „Es sieht jetzt alles fertiger aus, viel runder.“).
- [x] **Runde am Fernseher mit den Bausteinen aus PR 41** (Thomas, 29.12. 21:20 bis 21:47, Controller `-38`, `enginefix` `-20`, Grafik `-23`): REANIMAL mit dem Controller „läuft gut“ (Bild nach 11 s, `dxmt -dx11`),
      God of War „passt, Stimmen kommen aus der Mitte“ (Bild nach 9 s, 5.1 über den DENON). In beiden Protokollen kein Absturz und keine Zugriffsverletzung. Damit kann PR 41 unterschrieben werden.
- [x] **Genau der Stand für den Release geprüft** (29.12., `main` 908bdd7b mit PR 40 `a1674121` und PR 41 `f420279c`): 184 Testreihen, 507 Python-Tests und die sechs statischen Prüfungen grün. PR 40 vom 29.12. enthält gegenüber dem
      Stand vom 28.12. kein geändertes Spiel. Beide Listen kann auch 0.3.7 lesen (keine neuen Felder je Spiel, dieselben Dateien in den Paketen).
- [ ] (Release) **Ton wechselt im Konsolenmodus nicht von selbst auf den Fernseher** (Thomas 29.12. 21:21, Kopfhörer waren die Ausgabe): behoben, Einzelheiten unter „Ton im Konsolenmodus“. Kommt vor dem Tag in `main`, zusammen mit dem Satz
      zur Steam-Bibliothek im Versionstext.
- [ ] (Release) Versionstext `docs/release-notes/v0.4.0.md`: Entwurf vom 24.12. mit dem Konsolenmodus vorn, am Code geprüft, Thomas liest ihn vor dem Release. Nicht darin, weil
      nie live gesehen: Leistungsanzeige im laufenden Spiel, Bildschirmfoto im Menü, das Spiel bleibt auf dem Bildschirm mit Nightforge.
- Beim Prüfen des Versionstexts gefunden (24.12.): „Das lässt sich abschalten“ zum Gratisspiel von Epic stimmte nicht, es gibt nur den versteckten Schalter
      `epicFreeGames`. Der Satz ist weg. Ob die Einstellungen einen Schalter bekommen, entscheidet Thomas; für 0.4.0 nicht nötig.
- [x] Version in `Resources/Info.plist`: 0.4.0 seit dem 25.12. Testbauten und Release heißen damit gleich, unterscheiden lassen sie sich am Datum des Programms (`Updater.currentBuilt`).
      Ein Mac mit einem Testbau bekommt den Release nicht angeboten, er wird dort von Hand eingespielt. Vorher hießen die Testbauten 0.3.7, wie die alte Sicherungskopie, die macOS
      in der Nacht zum 25.12. zweimal statt der eingespielten App öffnete.
- [x] (30.12., `claude/seite-040`) Neue Bilder auf Seite und README: Konsolenmodus mit echten Covern, Einstellungen und Optionen in der Fassung von 0.4.0, je Deutsch und Englisch. Sätze, die nicht mehr passten, sind nachgezogen (Tabelle in `docs/RELEASE-0.4.0-SEITE.md`).
- Tests bei dunklem Bildschirm (24.12. 08:37): `PadFocusTest` war rot, weil SwiftUI dann keine weiteren Listenzeilen aufbaut; er hält den Bildschirm jetzt selbst wach.
      `PhoneSignInTest` war im selben Lauf einmal rot und danach allein dreimal grün, die Ursache ist nicht gezeigt. Kommt es wieder: die Wartezeiten in `serverClosesAfterTheCode`.
- [x] Release-Bau hier geprobt am 25.12. (`scripts/release-check.sh 0.4.0`, mit PR 64 darin): Version, Versionstext, Schlüssel, Signaturen und Codesign stimmen, kein Testschalter im
      Programm. Offen nur `way-check.exe` und `game-start.exe`: Die baut GitHub nach dem Merge, ihre Bot-PRs müssen vor dem Tag in `main`.
- [x] Zusammengeführt am 25.12.: `claude/gow-leistung-04`, `claude/dateien-rest-04`, `claude/downloads-rest-04`, `claude/start-rest-04`. Gegengelesen; geändert dabei: `SlowPlay` vergisst eine langsame
      Sitzung, sobald eine spätere mithielt.
- [ ] (ansehen) Versionstext, erst wenn es live gesehen ist: Spielstände beim Wechsel zwischen Windows- und Mac-Version auf Macs, die mit winecx eingerichtet wurden (bis 0.3.7 landeten Mac-Stände dort in einem Ordner, in dem kein Spiel sucht).
- [x] Audit über alles seit dem Schlussaudit (27.12., `docs/AUDIT-0.4-SCHLUSS.md`, Nachtrag): sechs Funde, vier behoben, einer so gewollt, einer bei Thomas.
- [x] **Speicherbudget unter 24 GB** (Thomas 27.12. 22:11 „Ja“, über Heinzel): ab 24 GB alles, was Metal hergibt, darunter Mac minus 3 GB minus was das Spiel selbst belegt, jede Sekunde neu angesehen, nie unter der Hälfte von Metals Menge. Nach oben erst ab 512 MB, damit der Wert an einer Stufe nicht springt.
      Für kleine Macs gerechnet, nicht auf einem gemessen. `D3DMetalMemoryTest` lässt den Weg auf diesem Mac laufen, mit angehobener Schwelle.
- [ ] (Release) **Profilliste vor dem Tag:** Die Startwerte für God of War stehen in `profiles/mac.json` und kommen erst mit der neu gebauten `profiles.json` in die App (PR 40, der Lauf startet nach dem Merge von selbst). Reihenfolge: Merge, PR 40
      neu gebaut ansehen (Eintrag `2322010` mit `iniSettings`), mergen, Thomas unterschreibt, dann erst der Tag. Kurz vor dem Release, weil 0.3.x das Spiel sonst als getestet zeigt, es dort aber nicht startet.
- [x] (Release) PR 66 gemergt, 28.12. 02:04 (Merge `6ed48553`, „Build and test“ auf GitHub grün, volle Kette hier grün).
- [ ] (Release) Danach der Reihe nach: PR 67 und 68 (`game-start.exe`, `way-check.exe`, gebaut aus `6ed48553`, Prüfsummen nachgerechnet), Probelauf von `release.yml` auf `main`, am Release-Tag PR 40 mergen und
      beide Listen unterschreiben, dann Thomas' Ja zum Tag. PR 40 durchgesehen am 28.12.: God of War mit `iniSettings`, REANIMAL und sieben weitere neu, zwei alte Einträge ohne Wirkung weg.
- [x] `test_build_profiles.py` kam mit einer Liste, die `fileDetection` trägt, nicht zurecht (Hilfsskript fehlte im Prüfordner), mit PR 40 wäre `main` rot geworden. Muss vor PR 40 auf `main`.
- [x] **Absturz unter macOS 26, wenn ein Fenster mit der hervorgehobenen Taste verschwindet** (GitHub-Lauf 28.12. 01:08, `ModelFlowsTest`, „Simultaneous accesses“): `PadFocus.unregister` meldete die
      Änderung mitten in SwiftUIs Abbau. Die Hervorhebung geht jetzt einen Moment später. Im Code seit 26.10., also auch in 0.3.7; bei Spielern nicht belegt. macOS 27 ließ es durchgehen, darum fiel es
      hier nie auf. `PadFocusTest` prüft beides, ohne die Korrektur rot. Dazu vier Tests, die nur auf GitHubs Mac scheiterten (englische Sprache, langsamer Übersetzer, virtuelle Grafik).
- [x] **Spielstarts mit `f3719e7b` am MacBook-Display** (27.12. 23:16 bis 23:27): sieben von sieben mit Bild, Einzelheiten in `docs/RELEASE-0.4.0-LIVE.md`. Valheim ließ der Test aus
      (einmalige Suche nach alten Spielständen beim nächsten Mac-Start), es bleibt für einen normalen Start durch Thomas.
- [ ] (später) **Der Bericht des Spieletests nennt für D3DMetal „keins möglich (verlangt: 60 FPS)“** (`GameTestMeasure.swift`), obwohl das Limit dort seit dem eigenen Taktgeber gilt
      (im Protokoll achtmal „D3DMetal frame limit 60 FPS“). Nur im versteckten Testschalter zu sehen, deshalb nach 0.4.0.

## God of War bricht in großen Szenen ein (Fernsehrunde 25.12. 00:20 bis 01:22, `claude/gow-leistung-04`)

Ab 01:01 fiel God of War von 60 auf 28 bis 54 Bilder je Minute (Kampf gegen Thor), in der Zwischensequenz danach auf rund 6. Vorher 40 Minuten fast ohne langes Bild.

**Fernsehrunde 27.12. ab 20:20 (56e4de61), dieselbe Szene, sofort nach dem Laden des Spielstands:**
- Gemessen: 398 Bilder in der Minute bis 20:23:21, 143,9 ms GPU je Bild. Um 20:23:56 stellte Thomas die Voreinstellung von „Ultra“ auf „Niedrig“, um 20:25:03 auf „Hoch“. Seit 20:24:38 kein langes Bild mehr, 60 Bilder,
  auf „Hoch“ mit 15,5 ms GPU. Zwischen langsam und schnell wechselte auch die Szene: Ob „Hoch“ am Feuer reicht, ist noch nicht gezeigt.
- [x] **Der Speicher macht die 7 Bilder nicht.** In der langsamen Minute waren 7787 MB Grafikspeicher belegt, 90 % dessen, was das Spiel sich erlaubt (drei Viertel des Budgets); in den schnellen danach 9071 MB, 104 %. Am 25.12. gab
      es unsere Richtigstellung noch nicht (sie entstand um 01:36), das Spiel bekam 36 GB genannt, und dieselbe Szene brauchte 150 bis 167 ms je Bild.
- [x] **Die GPU war beschäftigt, sie wartete nicht auf das Spiel.** Der Treiber zählt die Rechenzeit je Programm (`ioreg`, `AGXAccelerator`, `accumulatedGPUTime`): 408,6 s um 20:29:37, unsere Minuten ergeben samt der langsamen 395 s.
      Offen: Ob sie dabei auf den Arbeitsspeicher wartet. Das zeigt nur die Leistung, und die wurde in der Szene nicht mitgeschrieben (Stichprobe im Notizordner, `fernsehrunde-1227/stichprobe.py`).
- **Kleines Feuer, 20:38** („Benutzerdefiniert“, Licht und Reflexionen niedrig, Rest hoch): Thomas sieht Ruckeln, das Protokoll nur einen verpassten Takt in der Minute bis 20:39:21 und keinen in der davor. GPU 14,3 bis 15,1 ms von 16,7.
      Die 10.914 Shader der Minute bis 20:38:21 hielten kein Bild auf. „back from the disk 625 MB“ beim Bild um 20:36:22 war die Summe seit dem vorigen langen Bild zwölf Minuten zuvor, nicht dieses Bild; die Zeile sagt das jetzt, und sie
      nennt auch einzelne verpasste Takte (33 ms). Mit Schatten auf „Mittel“ ab 20:41:18 sieht Thomas es weiter; das Protokoll bis 20:43:21 höchstens einen verpassten Takt je Minute, GPU 12,5 und 14,9 ms.
      Offen: Stockt das ganze Bild oder nur die Flammen? Gemessen wird nur, wann ein Bild erscheint, nicht ob die Bewegung darin gleichmäßig ist.
- [ ] **Zuerst: Wo stockt es am kleinen Feuer?** Bis zum Ausgang des Macs fehlt nichts (`presentedTime`: 3601 Bilder auf 3601 Takte in der Minute bis 20:38:21). Bleiben die Bewegung im Bild und der Weg hinter dem Mac (DENON, TCL).
      Die Minutenzeile nennt jetzt auch „1% within“ und „seen after … to … ms“, damit sprunghafte Schritte des Spiels sichtbar werden. Direct ist am Fernseher gezeigt (27.12. 21:01, WindowServer 0,1 bis 1,6 ms je Sekunde,
      auch mit Apples Leistungsanzeige). Thomas 20:53: Es kommt vom Spiel, nicht vom Fernseher, andere Szenen laufen flüssig.
- [ ] **Ruhiger 60er-Takt bei hohem GPU-Takt** (Thomas 27.12. 20:51: „Die Karte sollte nicht runtertakten!“). Belegt am 27.12., gelesen ohne `sudo` aus der Zählung, die auch `powermetrics` nutzt (`gpu-takt/` im Notizordner, nur Messwerkzeug):
      - Probe ohne Spiel, gleiche Arbeit je Bild: ohne Grenze 1620 MHz und 4,0 ms, mit 60er-Grenze rund 600 MHz und 10,3 ms. Springt die Last, kommt genau ein Bild zu spät (12 von 12), mit und ohne `beginActivity`.
      - God of War mit 60er-Grenze: bis 20:58:10 rund 1600 MHz und 85 bis 90 % beschäftigt, von 20:58:39 bis 20:59:04 rund 965 MHz und 99 %. Wärmestufe 0, Hohe Leistung, Netzteil. Ohne Grenze 88 Bilder bei 1400 bis 1480 MHz.
      - Von sechs Hängern kam einer sicher vom niedrigen Takt (20:58:55). Bei den anderen verlangte das Spiel sein Bild zu spät; worauf es wartet, ist offen. Das Laufwerk „Games“ antwortete im Mittel in 0,32 ms.
      - Apple nennt keinen öffentlichen Weg, einen Takt anzufordern (LSSupportsGameMode, WWDC25 209, Forum 768160). Nachts: Grenze im Spiel gegen Nightforges, `beginActivity` im Dauerlauf, mehr echte Arbeit je Bild. Am Fernseher: 120 Hz mit 60er-Grenze.
- [ ] **„Am schnellsten“ auf einem 60-Hz-Fernseher ruckelt.** Es nimmt unsere Grenze weg und damit auch das erzwungene Vsync (`d3dmetal-pace.m`). God of War, 27.12. 21:01: 88 Bilder auf 60 Takte. Zu prüfen: Vsync dort immer halten.
- [ ] **Dynamische Auflösung des Spiels** (`DynamicScalingMode=FPS_60` in `settings.ini`, heute „Off“) an derselben Stelle messen. Hilft sie, gehört sie in die Startwerte des Profils.
- [ ] **1080p mit 120 Hz am Fernseher** statt 4K mit 60: Das Spiel zeichnet dort ohnehin 1920×1080, ein verspätetes Bild stünde 8 statt 17 ms zu lang. Lief am 24.12. über den DENON. Mit dem Kabelvergleich am 28.12. ansehen.
- [x] **Welche Stufe von „Ultra“ kippt? Die Tessellation** (Thomas 27.12. 21:14, von der Messung bestätigt), schwere Szene, 1920×1080:

      | Einstellung | Bilder je Minute | GPU je Bild | GPU-Takt |
      |---|---|---|---|
      | alles „Ultra“, FSR „Leistung“ (bis 20:23:21) | 398 | 143,9 ms | nicht gemessen |
      | Tessellation „Hoch“, Licht und Spiegelungen „Niedrig“, TAA und dann FSR nativ (bis 21:12:18) | 849 | 55,1 ms | 1620 MHz |
      | alles „Ultra“, nur Tessellation „Niedrig“, TAA „Balanced“ (bis 21:15:18, 21:16:18, 21:17:18) | 3600, 3600, 3600 | 7,6 bis 8,0 ms | 1094, 908, 804 MHz |

      Um 21:17:35 lud das Spiel die nächste Szene: 22 lange Bilder in drei Sekunden (längstes 217 ms, 573 neue Shader, bis 393 MB/s vom Laufwerk). Die Minute danach (bis 21:19:18) wieder 3602 Bilder ohne ein
      spätes, dort aber am Höchsttakt (1611 MHz, 70 W): Reserve hat nicht jede Szene. Nicht gezeigt: ob „Mittel“ auch hält. Die Einzelwerte in `settings.ini` gelten nur bei „Benutzerdefiniert“; was
      hier früher aus ihnen über Thomas' Stufen geschlossen wurde, gilt deshalb nur für die Zeiten mit „Benutzerdefiniert“.
- [x] **Beide Grenzen zusammen sind so pünktlich wie eine** (27.12., Start 21:20:31 mit „Automatisch“, dieselben Einstellungen): in den drei Minuten bis 21:24:43 3599, 3599 und 3601 Bilder, zusammen eines zu
      spät. Vorher hatte der Lauf nur die Grenze des Spiels (60, VSync 1, Reflex an), Nightforges war aus („Am schnellsten“). Der Takt sank auch hier zeitweise auf 700 MHz, ohne dass ein Bild fehlte.
      Offen: ob Thomas beide Läufe gleich weich sieht. Pünktlich war am 27.12. auch der Lauf mit unserer Grenze allein und FSR „Leistung“ (2 späte Bilder je Minute), dort sah er Ruckeln.
- [x] **Die Startwerte bleiben, wie Thomas spielt** (27.12. 21:40: „God of War fühlte sich aber super an zum Schluss.“): „Ultra“, Tessellation „Niedrig“, TAA „Balanced“, 60 mit VSync. Nach dem Laden bis zum Ende des Laufs (21:21:43 bis
      21:32:48) 82 späte Bilder, 69 davon in drei Häufungen: 21:28:09 bis :12, 21:31:03 bis :08 und 21:31:40 bis :50, dort zwei bis fünf je Sekunde, jedes 33 ms. In 636 von 665 Sekunden kein einziges. Es war die GPU (bis 38 ms), keine neuen
      Shader, kaum Laden. In diesen Sekunden lief sie voll beschäftigt mit 1411 bis 1514 statt 1620 MHz, warum, ist offen. Gesenkt wird erst, wenn jemand eine Stelle sieht.
- [ ] (später) **Hänger beim Laden einer Szene:** 22 lange Bilder ab 21:17:35 (längstes 217 ms, dabei 573 neue Shader) und 28 ab 21:21:18 (längstes 83 ms, keine neuen Shader).
- [x] **Ist Tessellation auf Apples GPU allgemein der teure Posten? Nein, aber viele kleine Kacheln sind es** (Nachtziel Thomas 27.12. 21:29; gemessen 21:59 bis 22:04 mit einem eigenen kleinen Testprogramm auf D3DMetal 3.0, M5 Pro, 1920×1088, ohne Spiel und
      ohne Fenster; Notizordner `tessellation/ergebnis.md`). Dieselbe Fläche einmal mit Tessellation, einmal als fertige Dreiecke, vier Lagen je Bild:

      | Kacheln je Lage | Faktor | Tessellation | fertige Dreiecke |
      |---|---|---|---|
      | 16.384 | 1 / 4 / 16 | 1,6 / 2,8 / 11,7 ms | 0,4 / 3,1 / 14,4 ms |
      | 65.536 | 1 / 4 / 8 | 5,7 / 9,5 / 15,4 ms | 1,0 / 8,6 / 14,3 ms |
      | 262.144 | 1 / 2 / 4 | 22,3 / 27,8 / 33,2 ms | 3,6 / 8,7 / 13,9 ms |

      - Jede Kachel kostet fest rund 21 ns, auch wenn sie gar nicht geteilt wird. Die Dreiecke selbst kosten nicht mehr als sonst. Teuer wird es also bei sehr vielen Kacheln und bei hohem Faktor.
      - **Eine Obergrenze von außen geht:** Mit `max_tessellation_factor_fc` auf 4 statt 64 fiel Faktor 16 von 11,7 auf 2,8 ms. Das Bild ist bitgenau dasselbe wie mit einer Grenze im Shader, in allen drei Teilungsarten und bei ungleichen
        Kanten, ohne Lücken. Den festen Preis je Kachel nimmt sie nicht weg. Gröber wird die Oberfläche trotzdem, das muss jemand in einem Spiel ansehen.
      - **Wen es betrifft:** Unter den Spielen im Shader-Zwischenspeicher zeichnet nur God of War in Mengen damit (8863 Treffer auf Hull-Shader, sonst höchstens 24). Unreal 5 hat sie nicht mehr (Wukong, REANIMAL). It Takes Two,
        ASTRONEER und Hydroneer (Unreal 4) können sie, laufen aber über DXMT 0.80, das sie gar nicht zeichnet. Außer God of War gewinnt heute also keines der installierten Spiele.
- [ ] (später) **Vorschlag für „Automatisch“ ohne Profil** (nach 0.4.0, Thomas entscheidet): nicht bei jedem Spiel senken, nur wenn es nötig ist. War ein Spiel auf D3DMetal zu langsam (Langsam-Regel) und benutzt es Tessellation, was Nightforge
      an der Stellgröße selbst sieht, startet es beim nächsten Mal mit Obergrenze 8, danach 4. Ohne Frage, ohne Schalter, nie bei Spielen mit Cheat-Schutz. Vorher in einem Spiel ansehen, am besten God of War mit Tessellation „Ultra“.
  - [ ] Offen: Wie viel die Grenze in God of War bringt. Der Startwert „Niedrig“ löst es dort heute ohne sie.
  - [ ] (später) Regel für Unreal 4: Der Schalter `r.TessellationAdaptivePixelsPerTriangle` steht im Programmtext von It Takes Two, ASTRONEER und Hydroneer. Wird erst mit DXMT 0.81 eine Frage, dann dort auch die Kosten messen.
  - [ ] (später) Selbsttest: Tessellation auf D3DMetal mit Shader Model 6 prüfen. Der Absturz in `libdxilconv` trifft nur Shader im alten Format (DXBC, DirectX 11 und ältere Spiele mit DirectX 12), mit Shader Model 6 zeichnet D3DMetal 3.0 richtig.
- [ ] (ansehen) **Speicher mit vollem Budget:** In der Sitzung mit vielem Umstellen der Grafik wuchs das Spiel von 17,7 (21:03) auf 24,5 GB (21:12), der Mac hat 24; in einzelnen Minuten lagerte er bis 1964 MB aus. Nach dem Neustart
      mit denselben Endwerten („Ultra“, Tessellation „Niedrig“) sind es 17 GB, Grafik 8,3 statt 11,9 GB. Vermutlich behält das Spiel nach einem Wechsel Altes. Offen: eine lange Sitzung ohne Umstellen.
- [ ] (ansehen) **Rote VRAM-Anzeige im Spiel (104 %):** kam von unserem Budget (11.520 MB, davon nimmt sich das Spiel drei Viertel). Jetzt 18.186 MB, dieselben 9071 MB wären rund 66 %. Nach dem Einspielen im Einstellungsmenü ablesen.
      Zu beobachten, weil das Spiel dann mehr Texturen halten darf und schon 18 von 24 GB belegt: „back from the disk“ und „out to it“ je Minute (am 27.12. auf „Hoch“ 18 bis 105 und 0 bis 190 MB). `iogpu.wired_limit_mb` höher
      zu setzen brauchte `sudo`: nicht eingebaut, nur notiert.
- [x] **Eine Minute unter 15 Bildern reicht jetzt als „zu langsam“** (`SlowPlay.crawled`, entschieden von Heinzel, 27.12.). Heute hätte die alte Regel nichts gemerkt: Sie brauchte drei Minuten und zählte die 10-Sekunden-Zeilen der ersten
      zwei Minuten gar nicht. Das Protokoll liegt als `god-of-war-1227.log` bei den Tests. Weiter ohne Wirkung, solange kein Profil leichtere Werte nennt.
- [ ] (später) Nach einer langsamen Sitzung einmal fragen, ob es eine Stufe tiefer gehen soll, wenn der Spieler selbst gewählt hat. Entscheiden Heinzel und Thomas nach 0.4.0.

- [ ] (ansehen) **Belegt: D3DMetal 3.0 sagt den Spielen Falsches über den Grafikspeicher.** Eigene Probe in einem Wegwerf-Prefix, Mac mit 24 GB: Budget 36,4 GB (Metals
      Arbeitsmenge doppelt gezählt), der Verbrauch ist auf 32 Bit abgeschnitten und beginnt alle 4 GB wieder bei 0. God of War rechnet jedes Bild
      `0,75 × Budget − übriger Verbrauch` für seine Texturen, höchstens 8 GB (im Programmtext gelesen): Mit diesen Zahlen kommt immer der Höchstwert heraus, egal wie
      voll der Mac ist. D3DMetal 4.0b3 zählt den Verbrauch richtig (Programmtext).
      **Behoben** in `wrapper/d3dmetal-memory.m`, für jedes Spiel auf D3DMetal ohne Anti-Cheat: der wahre Verbrauch, und als Budget ab 24 GB Metals Arbeitsmenge (18.186 MB auf diesem Mac), wie es auch D3DMetal 4 nennt; darunter, was macOS und das Spiel selbst übrig lassen.
      Bis zum 27.12. zog Nightforge davon ab, was macOS und das Spiel selbst brauchen (11.520 MB in God of War). Thomas entschied am 27.12. um 20:43: alles, was der Mac hergibt. Weg zurück:
      `d3dmetal.memory` = false. Reihe `D3DMetalMemoryTest`. In God of War und Hogwarts Legacy am Startbild gelaufen (unten), in einer Spielwelt noch nicht. Auf 4.0b3 lief auch die Probe nicht.
- [ ] **Nicht belegt: dass der volle Speicher die 6 Bilder gemacht hat.** Dafür spricht der steigende Auslagerungsspeicher (2,1 auf 2,5 GB). Dagegen spricht, dass die GPU-Zeit fast
      so lang war wie das Bild (153 bis 161 von 150 bis 167 ms): So sieht auch eine Szene aus, die zu teuer ist. Beides kann zusammenkommen. Netzteil (100 W, Akku blieb bei 80 %)
      und Shader scheiden für die Einbrüche aus.
- [x] **Die Messung trennt das jetzt** (`gameTest.playFrames`, `wrapper/frame-watch.m`): je Minute Grafikspeicher und Budget, Speicher des Spiels, freier Speicher, von der Platte geholt und
      dorthin gelegt, dazu die Zeit, die macOS zum Bereitstellen braucht; je langem Bild das von der Platte Geholte. Viel zurückgeholt in den langsamen Minuten: Speicher. Nichts: Szene zu teuer.
- [x] **Mechanismus für eine zu langsame Sitzung** (`SlowPlay.swift`, `"whenSlow": true` in `iniSettings`): Lagen drei Minuten unter 85 % des Limits, bekommt die Einstellungsdatei beim
      nächsten Start einmal die leichteren Werte aus dem Profil, nach einer Kopie, und nur wo der Spieler nichts geändert hat. Zählt auch, wenn der Spieler das Limit selbst gewählt hat.
      Noch wirkungslos: Kein Profil nutzt ihn. Welche Werte God of War helfen, muss erst gemessen werden.
- [x] **Hätte er an diesem Abend gegriffen?** Nachgerechnet am 25.12. aus dem Protokoll (60 Minuten in Ruhe gezählt, sie liegen als `tests/StartingValuesTest/god-of-war-1225.log` bei den Tests):
      | Stelle | Bilder je Minute | Die Regel |
      |---|---|---|
      | bis 01:01, auch die Höhle davor | 58 bis 60 | alles gut |
      | Kampf gegen Thor, ab 01:01:28 | 41, 31, 35, dann 28 bis 54 | nach der dritten langsamen Minute erkannt, **01:04:28** |
      | Zwischensequenz, 01:21 | 10 im Schnitt der letzten Minute | allein zu kurz, eine Minute reicht nicht |
      Erkennen heißt: Der nächste Start setzt leichtere Werte, im laufenden Spiel ändert sich nichts. Für Thomas wäre auch dann nichts passiert, denn seine Stufen hat er selbst gewählt, und das Profil nennt noch keine Werte.
      Beim Nachrechnen fielen vier Lücken auf, alle behoben:
      - Startete Steam zwischen zwei Sitzungen, legte es das Protokoll ab 8 MB zur Seite, und der Abend war verloren. So geschah es hier wirklich. Die Marke kennt jetzt ihre Datei (`GameLog.session`), auch für die gelernte Bildgrenze.
      - Wurde der Mac heiß oder ging er in den Stromsparmodus, galt die ganze Sitzung nicht. Dabei heizen gerade die schweren Szenen. Jetzt zählen die Minuten davor.
      - Drei langsame Minuten, über den Abend verstreut, sind Ladezeiten. Sie zählen nur noch innerhalb von zehn Minuten.
      - Ein kurzer Blick ins Menü löschte den Befund, und ein Mittel ohne Wirkung galt als verbraucht. Jetzt nehmen erst zehn gute Minuten ihn zurück, und mehrere Mittel sind Stufen: nach jeder langsamen Sitzung eine.
- [x] **Selbst gewählte Stufen bleiben, auch nach einer langsamen Sitzung** (entschieden von Heinzel, 25.12., nach Thomas' Linie: Automatik ohne Gebastel, aber nie über seinen Kopf hinweg). So ist es gebaut.
- [x] **Drei Spuren aus Spielerberichten geprüft** (Heinzel, 25.12.; MacGamingDB mit acht Berichten, AppleGamingWiki; ohne Spielstart, Probe in `docs/probes/f16c`). Keine erklärt die 6 Bilder:
      | Spur | Befund |
      |---|---|
      | F16C | Läuft richtig: alle 65.536 Halbwerte stimmen, auf macOS und in unserem Wine. Lesen (`vcvtph2ps`) 0,3 bis 0,7 ns je Befehl, schnell. Zurückschreiben (`vcvtps2ph`) 6,6 ns, also langsam, aber im Spiel gibt es davon nur vier Stellen. Alle 15 Stellen zusammen: drei kleine Umrechner und zwölf in Rechenschleifen, die nach dem Hall-Effekt der Tonmischung aussehen (Wwise, `AkHalfPrecisionConvolutionEngine` steht im Programm) |
      | AVX | Ist an, auch an diesem Abend: Die Sitzung begann um 00:19:36 mit „AVX on“, und ohne AVX2 startet das Spiel nicht. Der Bericht über besseren Ton stammt von CrossOver, wo man AVX erst einschalten muss |
      | MSync | Ist an, für jedes Spiel und an diesem Abend („msync: up and running“ zu Beginn derselben Sitzung) |
      Der Hall kostet im Nachbau (4 Sekunden, 6 Kanäle) 0,5 von 21,3 ms je Tonblock, mit und ohne F16C. Das Knattern erklärt er damit nicht, die Vermutung bleibt der knappe Puffer von 42,7 ms.
      Von Einbrüchen auf 6 Bilder berichtet niemand. Ein Spieler mit M4 Pro und 24 GB nennt 1920×1080 auf „High“ ohne Ruckeln, eine Bildrate nennt er nicht.
- [x] **Dabei gefunden und behoben: Ein Absturz konnte God of War für immer aussperren.** Nach einem Absturz mit „illegal instruction“ nimmt Nightforge dem Spiel AVX weg und merkt sich das, bevor es geholfen hat.
      God of War lehnt dann jeden Start ab. Jetzt behält ein Spiel AVX, das selbst sagt, dass es ohne nicht läuft (`AVXNeed`, gelesen nur in diesem Fall, 19 ms, nie bei Anti-Cheat). Bei jedem anderen Spiel kommt AVX
      zurück, wenn ohne AVX kein Weg ein Bild brachte (`Learned.withAVXBack`). `StartRecipeTest`. Im Spiel nicht gesehen, auf Thomas' Mac war kein Spiel so gemerkt.
- [ ] (später) Beginnt ein Abend gleich in der schweren Szene und bleibt mehr als die Hälfte der Minuten unter 57, halbiert `FramePacing` ein automatisches Limit von 60 beim nächsten Start auf 30, ehe leichtere Werte eine Chance
      hatten. Erst mit gemessenen Werten im Profil lohnt die Reihenfolge „erst leichter, dann halbieren“.
- [x] **Die Richtigstellung nahm jedem D3DMetal-Spiel seinen Shader-Cache** (gefunden und behoben in der Nacht zum 25.12., eingespielt war `8b814e86`). God of War am Titelbild, `fps=0`, je 60 Sekunden:
      ohne Richtigstellung 264.412 und 260.444 Shader aus dem Cache in je rund 0,4 ms, längstes Bild 106 und 124 ms. Mit ihr nur 9.097 und 33.442 Shader, je 26 und 7 ms, längstes Bild 3.389 und 855 ms,
      und im Bild stand „Shader werden kompiliert … (6 %)“. Ursache: `d3dmetal-memory.m` holte sich das Metal-Gerät beim Laden. D3DMetal nennt Metal den Cache des Spiels aber erst in `DXGIFactory`
      (`MTLSetShaderCachePath`, gleich danach das Gerät), und das gilt nur vor dem ersten Gerät. Die Shader landeten in `io.github.lordhayne.nightforge.game/com.apple.metal` (270 MB), der Cache des Spiels
      (2 GB) blieb liegen und ist heil. Behoben: Das Gerät kommt erst, wenn das Spiel nach dem Speicher fragt. `D3DMetalMemoryTest` prüft es und schlägt mit dem alten Code an.
- [x] **Gemessen, ohne einen Spielstand zu laden** (25.12. nachts, eingespielt `41b38185`, MacBook-Bildschirm, `fps=0`, kein Compiler nebenher). Am Titelbild kostet und bringt die Richtigstellung nichts:
      | 60 Sekunden | Bilder | 99,9 % unter | längstes | Grafikspeicher von Budget |
      |---|---|---|---|---|
      | an | 5.099 und 5.164 | 20 und 34 ms | 100 und 108 ms | 6.237 von 13.056 MB |
      | aus | 5.090 | 21 ms | 113 ms | 6.237 MB |
      Hogwarts Legacy: 2.893 Bilder mit, 2.900 ohne, GPU je 8,1 ms, Startbild gleich scharf. Das ist nur das Startbild: Ob Texturen in der Spielwelt länger unscharf bleiben, sieht man erst beim Spielen.
      Deliver Us Mars fragt nie nach dem Speicher, dort greift sie nicht. Elf Spielstände danach Byte für Byte gleich, `settings.ini` zurückgelegt (das Spiel schreibt Fensterlage und Größe selbst um).
- [ ] **Die schwere Stelle, wenn Thomas dort weiterspielt:** Die Messung läuft im normalen Spiel mit und schreibt Speicher und Nachladen in `wine.log`. Danach entscheiden, ob Speicher oder Szene.
      Ist es die Szene: erledigt am 27.12., es ist die Tessellation (Abschnitt „God of War bricht in großen Szenen ein“).
      Die dynamische Auflösung des Spiels (`DynamicScalingMode`) ist kein Mittel: Am Titelbild blieb die GPU-Zeit mit und ohne sie gleich (15,5 und 15,4 ms, 24.12.), und sie stellt den Bildaufbau auf „Dynamic“ um. Der Eintrag `claude/grafikstufe-eintrag-04`
      („High“, auch das Licht) hat nach diesem Abend zu wenig Reserve und geht so nicht auf `main`.
- [x] Das Knattern mitgemessen, am MacBook in Stereo (Abschnitt „God of War am TCL“). Am Fernseher mit 6 Kanälen steht die Messung noch aus.

## Spiele im Fenster 1024×768 am Fernseher (24.12. 21:33 und 21:36, eingespielt e6064e0f)

God of War und Hogwarts Legacy standen klein oben links, die Menüleiste war zu sehen. Behoben auf `claude/vollbild-sitzung-04`, eingespielt am 24.12. 21:51 (54bc4b48) und am Fernseher bestätigt.

- [x] **Ursache: Nightforge hielt eine alte Wine-Sitzung für frisch.** Wine merkt sich die Bildschirme, mit denen seine Sitzung beginnt. 21:30:53 weckte die erste Eingabe
      Steam, nur das MacBook war da. 21:31:07 kam der Fernseher, 21:31:11 mit 4K. Erst 21:31:23, nach der langen Pause von 30 s, sah Nightforge die Sitzung zum ersten Mal und
      schrieb ihr den Fernseher zu. Beim Spielstart fehlte deshalb der Neustart „the screens changed since the session began“, der um 16:28 noch kam. Die Prüfung ist vom 1.11.,
      getroffen hat es erst, seit Steam mit der ersten Eingabe aufwacht (`ReturnWatch`, f3f53566): Auch 4ce468e9 hat den Fehler. Behoben: `GameDisplay.wineSessionBegins`
      hält die Bildschirme beim Start der Sitzung fest, die Zeile „Wine session begins“ nennt sie. Warum Wine dann gerade 1024×768 nimmt, ist nicht im Einzelnen gezeigt.
- [x] **Hogwarts bekam die Bildgröße nie** (1512×982 stand noch als bestätigt darin): gesucht wurde unter `users/<Name>`, ein mit winecx begonnenes Prefix hat nur
      `users/crossover`. Behoben (`SaveTransfer.Places.ofGames`), im Protokoll vom 25.12. 04:18: „Full screen GameUserSettings.ini: 1512×982“, danach das Bild auf dem ganzen Schirm.
- [x] **Dieselbe falsche Annahme bei Spielständen und Profil-Dateien** (`claude/dateien-rest-04`, 25.12.). `SaveTransfer.Places` findet den Ordner der Spiele jetzt selbst, damit stimmen
      `applyIniSettings`, `applyFileEdits`, das Übertragen von Spielständen und Unreals Treiberwarnung vor dem ersten Start (`unrealUserConfigs`, dieselbe Falle, stand nicht auf der Liste).
      - **Link:** Alte Prefixe haben `crossover` als Link auf den Ordner des Spielers. Der Pfad über den Link hätte geschadet: Das Auflisten fand darüber null Dateien, ein voller
        Speicherordner galt als leer. Nightforge nimmt deshalb den Ordner hinter dem Link.
      - **Zwei echte Ordner:** Die Spiele nutzen `crossover`. Der andere entsteht vor allem durch Nightforge selbst: Bis 0.3.7 legte es beim Wechsel zur Windows-Version
        Stände dort ab, wo kein Spiel sie sucht, und nach neueren Windows-Ständen fragte es nie. Verloren ging dabei nichts, es waren Kopien der Mac-Stände. Auf Thomas' Mac gibt es keinen solchen Ordner.
      - **Nachholen:** Hat Nightforge bisher am falschen Ort gesucht, sieht es je Spiel einmal nach, mit denselben Regeln: Nur leere Ordner werden gefüllt, bei neueren Ständen der anderen Version
        fragt das bekannte Blatt, Ersetztes liegt vorher in `Backups/`. Falsch abgelegte Stände füllen einen Ordner, der auf beiden Seiten leer ist, und bleiben selbst liegen.
      - **Nebenbei gefunden und behoben:** Ein verlinkter Speicherordner (Stände auf eine andere Platte gelegt) galt als leer und bekam die Stände der anderen Version dazwischen. Ein Benutzerordner,
        der aus dem Prefix hinausführt, galt als innen, solange sein Ende noch fehlte.
      - Tests: `SaveTransferEdgeTest` (sieben Arten von Prefix), `ProfileFilesTest`, `D3DMetalTest`; mit dem alten Verhalten rot.
- [ ] (ansehen) Live: Ein Spiel mit Mac- und Windows-Version starten, das schon einmal lief. Sind die Stände der anderen Version neuer, fragt das Blatt „Mit welchem Spielstand willst du weiterspielen?“ einmal.
      Danach muss die gewählte Version ihren Stand zeigen; der ersetzte liegt in `Backups/<Spiel>-saves-<Zeit>/`.
- [ ] (ansehen) Nach dem Einspielen am Fernseher: Nightforge mit ausgeschaltetem Fernseher offen lassen, Eingabe, Fernseher an, Spiel starten. Im Protokoll muss vor dem Spiel
      „the screens changed since the session began“ stehen und das Spiel den ganzen Bildschirm füllen.
- [ ] (später) Beginnt die Wine-Sitzung bei schlafendem Bildschirm („screens none“, so am 25.12. um 08:49 nach dem Einspielen), kommt vor dem ersten Spiel eine frische, und dieser Start wartet einmal auf Steam.
      Schneller wäre der Neustart, sobald die Bildschirme aufwachen und kein Spiel läuft. Anfang: `GameDisplay.observeWineSession`.

## Fernsehabend mit `54bc4b48` (24.12. ab 21:51 bis 25.12. 01:25), aus dem Protokoll

Was das Protokoll zeigt. Wie es aussah und klang, sagt nur Thomas.

- [x] **Spiele füllen den Fernseher:** God of War zweimal und Hogwarts Legacy mit einem Fenster von 1920×1080 auf 1920×1080 (vorher 1024×768).
- [x] **4K kommt vor der Eröffnung und ohne Frage**, dreimal: „the signal is the same as before“. Beim Beenden ist das alte Bild zurück, auch das Dock.
- [x] **Eröffnung auf dem Fernseher** nach 3,0 bis 3,1 Sekunden, dreimal, sobald das Bild steht.
- [x] **Die Seite, die God of War öffnet, wartet im Menü des Spiels**, zweimal, der Browser kam nicht davor.
- [x] **Menü im Spiel mit dem Controller:** geöffnet, zurück, „Spiel beenden“ mit Nachfrage. Danach Nightforge über das Ein/Aus-Menü beendet, davor einmal darüber neu gestartet.
- [ ] (ansehen) **Start bei schlafendem Bildschirm** (22:24, niemand am Mac): 4K schlug fehl und wurde nicht nachgeholt, die Eröffnung lief im Dunkeln. Um 00:19 stand noch 1080p da, erst
      „Nightforge neu starten“ half. Gebaut am 25.12.: Beides wartet, bis der Bildschirm wach und entsperrt ist (Abschnitt „Fernsehrunde am neuen Fernseher“).
- **God of War ruckelt in der Höhle mit den Lagerfeuern** (15 bis 20 Bilder, Zwischensequenz danach etwa 6): Speicherangaben richtiggestellt und eingebaut, ob es daran lag, zeigen erst die
      Messstarts (Abschnitt „God of War bricht in großen Szenen ein“ oben).

## Fernsehrunde am neuen Fernseher (Thomas 24.12., ab 15:51, eingespielt 5597ac6b)

Der Konsolenmodus kam sofort und „sieht vom feinsten aus“ (15:54). Seine Befunde, mit der Ursache aus dem Quelltext:

- [ ] (ansehen) **Startseite: „Einstellungen“ und „Ein/Aus“ oben sind erst zu sehen, wenn die Markierung dort steht.** So war es gebaut: `ConsoleSurface.toolsShow` gab der
      Kopfzeile mit Controller im Ruhezustand gar nichts. Vorbereitet: `ConsoleSurface.tools`, im Ruhezustand halb sichtbar, voll bei Markierung und mit der Maus. Dieselbe
      Regel gilt für die Filter und die Suche oben rechts in der Bibliothek (Heinzel, 24.12. 15:56: einheitlich im ganzen Konsolenmodus).
- [ ] (ansehen) **Das lange Drücken steht nirgends.** Die Zeile unten hat die Fassung mit „Halten: …“, der Konsolenmodus nahm aber immer die kurze. Vorbereitet: „Optionen · Halten:
      Schnellmenü“, „Ein/Aus · Halten: Einstellungen“ und in der Bibliothek „Halten: A–Z“, der Teil mit dem Halten leiser. Reicht der Platz nicht, bleibt die kurze Fassung.
- [ ] (ansehen) Beides am Fernseher ansehen: Ist die Zeile unten noch ruhig genug, und stören die zwei Knöpfe das Bild der Startseite nicht?
- [ ] (ansehen) **Bester Bildmodus von selbst** (Thomas 16:02: findet die Auflösung des Fernsehers am Mac nicht; Heinzel: im Konsolenmodus soll Nightforge sie wählen, ohne neuen Schalter).
      Um 15:52 war über den Denon nur 1080p wählbar, seit 15:57 auch 4K mit 60 Hz. Ab 16:01 ging zwar ein 4K-Signal hinaus, das Bild darin hatte aber 1920×1080 Pixel (Faktor 1).
      Vorbereitet in `TVPicture.swift`: 4K im Maß von 1920×1080, 60 Hz, direkt am Fernseher 120 vor 144. Vor der Eröffnung, nie im laufenden Spiel, nur für Nightforges Laufzeit
      (`forAppOnly`), beim Verlassen zurück. Je Fernseher und Bild einmal „Siehst du das Bild?“, ohne Antwort ist nach 20 Sekunden das alte zurück und das nächstbeste kommt dran. Ein klares „Altes Bild“ gilt für immer, eine verpasste Frage nur bis zum nächsten Start.
      Reißt die Verbindung beim Umschalten zweimal ab (der Denon brauchte heute 10 bis 20 Sekunden), ruht das Bild bis zum nächsten Start.
      Ausweg: `console.tvPicture` = false.
      - Am Fernseher prüfen: Wechsel vor der Eröffnung, Frage mit A, mit B und ohne Antwort, Konsolenmodus aus, Nightforge beendet, Nightforge hart beendet, Kabel ab während des
        Wechsels, Ton über HDMI danach, Steam-Neustart beim nächsten Spiel (Wines Sitzung kennt die alte Bildgröße in Pixeln), MetalFX an, Direct.
      - **HDR bleibt, wie es in macOS steht.** Einen öffentlichen Aufruf zum Schalten gibt es nicht, und erzwingen darf Nightforge es nicht: Thomas 16:06 „Bild sieht sehr blass aus“, HDR war an.
- [ ] (ansehen) **Zweite Runde mit `ba651a0d`** (eingespielt 16:26, Befunde Thomas 16:28 bis 16:30). Behebungen gebaut am 24.12. ab 17:11, Reihen grün, am Fernseher noch nicht gesehen:
      - 4K kam um 16:26:45 an, die Frage blieb ohne Antwort, 16:27:19 war das alte Bild zurück. Das Signal zum Fernseher war vorher und nachher gleich (3840×2160, 60 Hz),
        schwarz werden konnte nichts. `TVSignal` liest es, die Frage kommt nur noch, wenn es sich ändert oder nicht lesbar ist.
      - Eröffnung lief auf dem Mac-Bildschirm: Sie wartet jetzt auf Fernseher, Bildwechsel und Antwort und läuft auch, wenn der Fernseher später dazukommt.
      - **Eröffnung erst, wenn wirklich ein Bild da ist** (Thomas 18:39, Fernseher und Monitor). Gebaut am 24.12. abends, Reihe `ScreenSteadyTest`, am Fernseher noch nicht gesehen.
        Der Mac erfährt nicht, wann der Fernseher etwas zeigt. Er sieht nur, wann ein Bildschirm kommt, geht oder ein anderes Signal bekommt (Bildgröße, Takt, HDR). `ScreenSteady` wartet
        deshalb im Dunkeln, bis das eine Weile ausbleibt: 8 Sekunden am Fernseher, 11 nach dem Verbinden, am Monitor 3 und 4. Je Bildschirm lernt es dazu (`tvSettings`, die letzten fünf): wie lange er weg war und
        wie lange nach einer Änderung noch eine kam. Für den Denon von heute (43 Sekunden weg, HDR rund 10 Sekunden später) wären das 12 bis 15 Sekunden Ruhe, höchstens werden es 20.
        Bleibt das Signal beim Wechsel auf 4K gleich, wartet nichts. Wer eine Taste drückt, ist sofort auf der Seite. Nach 80 Sekunden läuft das Licht in jedem Fall.
        Die Frage „Siehst du das Bild?“ zählt ihre 20 Sekunden erst ab dann, die Meldung zum Konsolenmodus kommt erst nach der Eröffnung.
      - Am Fernseher prüfen: Kabel ab und an, Receiver aus und an, Wechsel von 1080p auf 4K. Im Protokoll steht „Opening: the light set out after …“ mit der Ruhe davor.
        Kommt das Licht noch zu früh, stimmt die Grundruhe nicht (geschätzt nach dem Abstand von rund 10 Sekunden zwischen Verbinden und HDR).
      - Kreis „Zu den Spielen“ tat nichts: Der Hinweis fragte nur nach einer gemerkten Markierung, die Taste auch, ob es sie noch gibt. Beide fragen jetzt dasselbe (`PadFocus.stands`).
        Dass der von selbst geschlossene Bilddialog sie hinterließ, ist Vermutung.
      - God of War fiel aus dem Vollbild: Größe und Bildschirm stimmten (1920×1080 auf dem DENON, 16:28:55). Das Spiel öffnete eine Seite in Chrome, danach kamen die offenen
        Systemeinstellungen dreizehnmal von selbst nach vorne, auch nach dem Spielende. Im Konsolenmodus blendet Nightforge so ein Programm beim zweiten Mal aus (`ConsoleFront`, wie ⌘H).
        Nie ein Spiel, einen Browser, Steam oder Battle.net. Warum sie nach vorne kommen, ist offen: mit offenen Systemeinstellungen nachstellen.
- [x] **Nightforge arbeitet im Spiel mehr als auf der Startseite**: zwei Ursachen gefunden und behoben. Gegenprobe im eingespielten e6064e0f (24.12. 20:49, God of War): rund 3 % eines Kerns statt 10, kein Dauerlicht mehr.
      Gemessen 24.12. im Spieletest mit God of War: 18:51 rund 18 % eines Kerns, 19:50 noch rund 10 %, auf der Startseite in Ruhe 0.
      1. Der Abgleich der Prozessliste mit den Spielen (`docs/AUDIT-0.4-LEISTUNG.md`, B0).
      2. Beide Lichter der Seite hinter dem Spiel liefen weiter, obwohl sie als verdeckt gemeldet war („The page behind the game is covered“, 19:49:38): das Atmen der
         Lichtnaht und der Gleiter unter dem Namen, der nur durchsichtig war. SwiftUI beendet eine Endlos-Animation nicht, nur weil ihr Wert ohne Animation gesetzt wird.
         In Ruhe gibt es die beiden bewegten Bilder jetzt nicht mehr. `RestingLightTest` misst die Rechenzeit: vorher 2,3 und 1,9 % eines Kerns in Ruhe, jetzt 0.
      Vom Rest gehört rund die Hälfte zum Spieletest selbst (`GameTestRun.processes`, `CrashSigns.found`), in einem normalen Spiel fällt er weg.
- [ ] **God of War am TCL: erst kein Ton, dann nur leises Knattern, dann leise** (Thomas 24.12. 16:35, 16:44, 16:55). Nur lesend untersucht am 24.12. abends, Zweig `claude/gow-ton-04`.
      Ein sicherer Fehler von Nightforge oder unserem Wine, der das erklärt, ist nicht gefunden. Nichts gebaut.
      - **Kein Ton:** Alle drei Starts (16:28, 16:34, 16:38) liefen mit 8 Kanälen, vor der richtigen Zuordnung um 16:42:57. Das Spiel gab dabei Ton aus: macOS zählte 66, 98 und 45 Sekunden ohne
        einen einzigen stillen Block (Zähler `num_continuous_nonzero_io_cycles`, nach seinem Namen gedeutet), auch mit den Systemeinstellungen vorne.
        Stummschalten im Hintergrund scheidet damit aus. Der Ton ging also hinter Wine verloren oder kam aus falschen Boxen.
      - **macOS hat die Zuordnung nicht vergessen:** Es speichert sie je Kennung des DENON, und die enthält die Bildgröße des Fernsehers dahinter. Gespeichert sind zwei Einträge mit derselben
        Zuordnung (Ls Rs L R LFE C, 6 Kanäle): 160×90 cm von früher und 121×68 cm, die Kennung vom 24.12. Neuer Fernseher, neue Kennung, neue Zuordnung. Für 8 Kanäle ist nichts gespeichert,
        dort gilt die Zuordnung nicht. Merken: Der DENON muss in macOS auf 6 Kanälen stehen.
      - **8 Kanäle und unser Wine:** Es meldet dem Spiel das alte „7.1 wide“ (0xFF). Offline gerechnet kommen Kanal 7 und 8 dann nirgends an, vorne, Mitte und Tiefton schon. Allein erklärt das
        „kein Ton“ nicht. Behoben in `winecx-winecoreaudio-home-theater-71.patch` (alle 8 kommen an), gebaut, nicht eingespielt.
      - **Knattern (6 Kanäle, ab 16:43):** kein Mischer, kein Umrechnen, Verstärkung 1. macOS meldet im Spiel keine Aussetzer, auch nicht in den 17 Minuten ab 16:52, und zählte zuletzt 12 Minuten
        ohne einen leeren Block. Offen bleibt eine Lücke mitten im Block: `ca_render_cb` füllt sie still mit Stille auf und schreibt nichts ins Protokoll. Möglich ist sie, weil Wine das Spiel nach einer
        eigenen Uhr weckt (alle 10,67 ms, Puffer mindestens 32 ms) und nicht nach dem Takt des Geräts. Gemessen ist sie nicht.
      - **Leise (16:55):** kommt aus dem Spiel. Der Ausgang blieb offen und gleich, und Wine kann nicht leiser machen: Es setzt die Lautstärke nur am Gerät und nur im Bereich `global`; die eingebauten
        Lautsprecher haben dort keine, HDMI hat gar keine. Das Spiel kennt `Loudness` (Quiet, Balanced, Loud), `VoiceBoost`, `HeadphoneMode`, `AudioPanning`, `CenterPanDialogue` und die Klangprofile
        Nacht, Soundbar, Kopfhörer, Heimkino.
      - **`userpreferences` hilft nicht:** Die Datei ist seit 01:07 unverändert, Byte für Byte gleich der Kopie, obwohl das Spiel um 17:00 bis 17:09 Spielstände schrieb. Die Umstellung von 16:55 steht
        nicht darin. Auch `settings.ini` im Spielordner nennt keinen Ton.
      - **Der Vergleich mit YouTube und Valheim belegt weniger als gedacht:** Beide geben Stereo aus und prüfen nur die zwei vorderen Boxen. Valheim war zudem die Mac-Version, nicht Wine.
      - **Öffentlich:** Spieler berichten zu diesem Spiel dasselbe, Knacken, leise, kein Ton, vor allem auf dem Steam Deck, bis August 2025 ohne bestätigte Lösung (Steam-Forum 2322010, „Audio Issues“).
        Einzelne nennen als Abhilfe: Mono an und wieder aus, Lautstärke des Controllers auf 0, `VoiceBoost`. Die Behauptung dort, ohne die Prozessorbefehle FMA knacke der Ton, trifft uns nicht: Mit
        `ROSETTA_ADVERTISE_AVX=1` meldet Rosetta AVX2, FMA und F16C, 4,8 Millionen FMA-Ergebnisse stimmten bitgenau (eigene Probe), und die Steam-Sitzung lief mit AVX.
        Santa Monicas Versionshinweise ließen sich nicht lesen (403); laut Suchtreffer behob Patch 2 bei Surround einen Fehler „zu leise oder zu laut“.
      - **Gemessen am MacBook (25.12. 05:02, Titelbild, 80 Sekunden, Stereo, 48 kHz):** Das Spiel füllt alle 21,3 ms einen Block und verlangt nur 42,7 ms Puffer. Zwei Lücken, bei 2,6 s (60 ms) und
        bei 9,2 s (46 ms), beide zusammen mit einem langen Bild von 50 bis 54 ms; danach 70 Sekunden keine. Es knattert dort also nicht dauernd. Der Puffer ist aber knapp: Stockt das Spiel länger als
        rund 40 ms, fehlt Ton. In einer Szene mit 6 Bildern je Sekunde wäre das oft der Fall. **Vermutung:** Knattern und Einbrüche haben dieselbe Ursache. Belegt ist es nicht.
      - **Zu klären am Fernseher:** eine Minute mit Tonprotokoll, wenn es knattert. Anleitung und Leseskript im Notizordner, `ton/MESSUNG-GOW-TON.md` und `ton/tonprotokoll.py` (rechnet Lücken aus, die
        Wine nicht meldet). Lücken: dann einen größeren Puffer in unserem `winecoreaudio` bauen. Keine Lücken: nichts an Wine ändern.
      - **27.12. 20:26: Die Stimme kommt von rechts hinten** (Thomas). Am Mac ist nichts verändert: 6 Kanäle, 48 kHz, seine Zuordnung Ls Rs L R LFE C, das Spiel gibt sie direkt aus, die HDMI-Tonverbindung steht seit 20:20:33.
        **Vermutung:** Die Kanäle kommen am DENON einmal in der üblichen Reihenfolge an (L R LFE C Ls Rs) und einmal um zwei verschoben. Am 23.12. waren sie verschoben, dafür stimmt die Zuordnung; heute liegt die Mitte auf Kanal 6, und
        der ist in der üblichen Reihenfolge rechts hinten. macOS hat nichts zurückgesetzt (gelesen 20:27 und 20:33). Es öffnet den DENON beim Anstecken mit 8 Kanälen und stellt 0,1 s später auf 6; ob ein Hin und Her
        zwischen 8 und 6 die Reihenfolge richtet, prüft Thomas nach dem Spielen. Erkennen kann Nightforge die Verschiebung nicht, der Mac meldet an guten und schlechten Tagen dasselbe. Dann landet vorne links im Tieftöner, das könnte auch „leise und nur Knattern“ vom 24.12. sein. Nicht belegt, bei Thomas angefragt.
      - **29.12. 21:24: verschoben, seine Zuordnung stimmt.** Beim Anstecken stand der DENON diesmal auf 8 Kanälen, dafür ist nichts gespeichert, also war „alles weg“. Auf 6 Kanälen, mit dem Testton an jeder Box geprüft (Bildschirmfoto):
        L 3, R 4, Mitte 6, Tiefton 5, hinten links 1, hinten rechts 2, dieselbe wie am 23.12. God of War danach richtig, Stimmen aus der Mitte, kein Knattern gemeldet. Vorher lief es am 27.12. in der üblichen Reihenfolge: Es gibt also beide.
      - [ ] (später) **Hilfe bei der Zuordnung** (Thomas 29.12.: „die zuordnung ist in mac eine echte katastrophe“): Nightforge spielt einen Ton auf einem Kanal, der Spieler sagt mit dem Controller, aus welcher Box er kam, daraus folgt die
        Anordnung (HDMI schickt die Kanäle paarweise). Zuerst klären: Lässt sich die Anordnung über CoreAudio setzen, und reicht es oft schon, den Ausgang von 8 auf 6 Kanäle zu stellen?
      - **Gefragt bei Thomas:** was um 16:55 umgestellt wurde und was dort jetzt steht; ob im Audio-MIDI-Setup der Testton jeder der sechs Boxen aus der richtigen Box kommt.
- [x] **Wine verlängert die Namen getrennter Tongeräte bei jedem Start** (gefunden und behoben 25.12., `SoundDeviceNames`). Jedes Programm, das Ton öffnet, setzt um den gespeicherten Namen noch einmal
      „Speakers (…)“: beim Astro A50 775-mal, 10.000 Zeichen, beim ASUS-Monitor 750-mal. Verbundene Geräte haben ihren richtigen Namen. In Wine 11.0 selbst und in unseren Patches kommt das nicht vor, es
      ist CrossOvers Fassung. **God of War fragt diese Namen ab** (Tonprotokoll 25.12. 05:02), und Wine warnt dabei zwölfmal: „Returned name exceeds length limit of some broken apps/libs, might crash“.
      Abgestürzt ist dabei nichts. **Behebung:** Ist Steam angemeldet und läuft kein Spiel, nimmt Nightforge Namen mit mehr als acht Stufen aus der Registry (ein `regedit` für alle, sonst keines).
      Wine lässt das Gerät dann aus und schreibt den Namen richtig, wenn es wieder verbunden ist; die Kennung des Geräts bleibt. In einem eigenen Prefix mit den echten Einträgen gezeigt: zehn Namen weg,
      zwei weitere Programmstarts brachten keinen zurück, Lautsprecher und Mikrofon des MacBooks blieben richtig. Eingespielt am 25.12. 05:38 (`687122ee`): zehn Namen
      gelöscht, nur Lautsprecher und Mikrofon des MacBooks stehen noch da, beide richtig. Ein Gerät, das danach wieder verbunden wird, ist noch nicht live gesehen (der DENON, sobald der Fernseher an ist).
- [ ] **God of War steht rund 100 ms, Bild und Ton, sobald es seine PlayStation-Seite öffnet** (24.12. abends, einmal je Start). In allen vier Starts des Spieletests ab 19:52 meldete
      macOS einmal, dass der Ton nicht rechtzeitig kam (39 bis 122 ms statt 11), und an derselben Stelle steht im Protokoll „wants to open a page“ (die Zeile hat keine eigene Uhrzeit, die Nachbarzeilen schon).
      In drei Starts kam innerhalb einer Sekunde ein langes Bild von 103 bis 117 ms dazu. Meist ist das vor dem ersten Ton und nicht zu hören, um 19:53:28 lief schon Ton. Das ist eine Lücke,
      kein dauerndes Knattern: Am TCL stand die Meldung je Start auch nur einmal, vor dem ersten Ton.
      - Wahrscheinlicher Grund: Wine startet ein Programm mit `fork()` (`spawn_process` in ntdll). Eigene Probe mit 8 GB belegtem Speicher: Ein Tonfaden im selben Prozess stand dabei 43 ms,
        mit `posix_spawn` 3 ms wie in Ruhe. Im Spiel selbst nicht nachgewiesen.
      - Nicht gebaut: Das ist der Programmstart von Wine in `ntdll.so`, für jedes Spiel und für Steam. Ein Patch auf `posix_spawn` braucht eigene Live-Runden, eher nach 0.4.0.
- [ ] (später) **Ton-Einrichtung je Fernseher.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): Nightforge stellt sie selbst richtig, am DENON 6 Kanäle.
  Gebaut wird erst, wenn am Fernseher gezeigt ist, warum er zwischen 8 und 6 springt und ob er nach dem Neuverbinden mit 6 kommt. Seit dem 24.12. abends merkt sich macOS
  die Einrichtung selbst, je Kennung des DENON samt Fernseher (siehe oben).
- [ ] (ansehen) **„Siehst du das Bild?“ zu oft** (Thomas 16:47: „Jedes Mal die Meldung … macht wenig Sinn.“). Laut Protokoll zweimal, jeweils nach einem Start von Nightforge: 16:26 ohne Antwort, 16:46 mit Ja.
      Das Ja ist je Bildschirm gespeichert (`tvSettings`, Kennung aus der EDID). Mit `TVSignal` entfällt die Frage bei gleichem Signal. Am Fernseher prüfen: nach Spiel, Schlaf und Neuverbinden keine Frage.
- [x] **Start bei schlafenden Bildschirmen: kein 4K, die Eröffnung lief ins Dunkle** (`54bc4b48`, um 22:24 eingespielt, niemand am Mac). `wine.log`: „TV layout on on DENON-AVR“,
      „1920×1080 at 60 Hz stays, macOS didn't change it to 3840×2160 at 60 Hz“, „the light set out after 10.7 s“, und die Wine-Sitzung von 22:24:19 begann mit leerer Bildschirmliste.
      Um 00:19 stand es noch auf 1080p, erst „Restart Nightforge“ brachte 4K. Gebaut am 25.12. (`claude/konsole-rest-04`): Bei Bildschirmruhe stellt Nightforge nichts um. Melden sich die
      Bildschirme zurück, folgen einmal Platz, Bild und Eröffnung, die Eröffnung nicht nach einem Spiel und nichts ohne Konsolenmodus. Lehnt macOS bei wachem Bildschirm ab, ein zweiter
      Versuch nach 5 Sekunden, dann Ruhe, bis ein Bildschirm neu verbunden wird oder zum nächsten Start. Liegt der Sperrbildschirm davor, warten beide bis zum Entsperren. **Am Fernseher noch nicht gesehen:** bei schlafenden Bildschirmen starten lassen, aufwecken; im Protokoll steht
      erst „the screens are off, it waits for them“, dann der Wechsel. Ob `CGDisplayIsAsleep` und die Aufwach-Meldung am Denon so kommen, ist nur dort zu sehen.
- [x] **Kurze Läufe nehmen dem Grafikweg das „bewährt“:** Zwei Tonproben von God of War, nicht über Nightforge beendet, und das Protokoll sagt um 16:48 „its way isn't proven any more“.
      Behoben mit `HandsWatch`: War der Spieler an Taste, Maus oder Pad, zählt ein kurzer Lauf erst beim vierten Mal in Folge gegen einen bewährten Weg.
- [x] **Leichte Ruckler in God of War am TCL** (Thomas 24.12. 16:57): Kein Fehler von Nightforge. Ein Messskript der Fernsehrunde fragte alle 10 Sekunden die Bildschirme ab, dabei stand das Bild
      meist 130 bis 200 ms, einmal 406 ms. Beendet um 16:58:14, danach je Minute 59,5, 59,8 und 60,0 FPS, längstes Bild 27, 27 und 20 ms. `TVSignal` liest dieselben Einträge: nie im laufenden Spiel.
      In den acht Minuten danach 59,9 bis 60,0 FPS, längstes Bild 19 bis 34 ms, einmal 126 ms (Ursache unbekannt).
- [ ] **God of War bei 4K im Maß 1920×1080: Direct oder Composited?** Von außen nicht zu klären, solange das MacBook offen ist: WindowServer mit Spiel im Median 64 ms je Sekunde, ohne Spiel 40
      (24.12. 17:07 bis 17:10). Mit `gameTest.directLook` messen steht es im Protokoll, Thomas hat das auf später verschoben (24.12. 17:13).
- [ ] **Blasses Bild am TCL** (Thomas 16:06 und 16:12: HDR an oder aus ändert kaum etwas). Ohne Fernseher ausgewertet am 24.12. abends: Nightforge und die Spiele sind es nicht, offen ist der Fernseher.
      **Belegt, aus dem Systemprotokoll von macOS** (es nennt jede Umschaltung im Klartext, hebt sie aber nur etwa einen Tag auf; `leitung.sh` im Notizordner `fernseher-neu/`):

      | Zeit (24.12.) | Signal zum Denon | Farbformat | Wertebereich | Farbraum | Kennlinie |
      |---|---|---|---|---|---|
      | 15:50:57 | 1080p, 60 Hz | YCbCr 4:4:4, 10 Bit | begrenzt | BT.709 | SDR |
      | 15:57:30, 15:58:22, 16:07:00 bis 16:07:43 | 4K, 60 Hz | YCbCr 4:4:4, 8 Bit | begrenzt | BT.709 | SDR |
      | 15:58:55 | 1080p, 120 Hz | YCbCr 4:4:4, 10 Bit | begrenzt | BT.709 | SDR |
      | 15:59:03 bis 16:01:14 | 1080p, 120 Hz | YCbCr 4:4:4, 10 Bit | begrenzt | BT.2020 | PQ (HDR an) |
      | 16:01:14 bis 16:07:00, seit 16:07:43 | 4K, 60 Hz | YCbCr 4:2:0, 10 Bit | begrenzt | BT.2020 | PQ (HDR an) |

      - Alle Werte, die Neuverbindungen und die Liste für den Vergleich nach dem Kabeltausch am 28.12.: `docs/FERNSEHER-VERGLEICH.md`.
      - Kein Bildmodus lief je mit RGB oder vollem Bereich. „Begrenzt“ ist bei Fernsehern üblich, am TCL ist damit „Automatisch“ oder „Begrenzt“ richtig und „Voll“ falsch.
      - Felder in `ioreg`: `PixelEncoding` 0 = RGB, 2 = 4:2:2, 3 = 4:4:4; `DynamicRange` 0 = voll, 1 = begrenzt; `EOTF` 0 = SDR, 2 = PQ; `Colorimetry` 1 = BT.709, 7 = BT.2020. Belegt durch die Klartextzeilen, bis auf 4:2:2.
        In den gespeicherten Bildschirmeinstellungen heißt „begrenzt“ dagegen `Range` 0. `ioreg` listet nur, was möglich wäre; was gerade läuft, steht allein im Systemprotokoll.
      - Mit HDR setzt macOS normales Weiß auf 200 nit, der Bildschirm meldet 896 nit als Spitze. Alles ohne eigenes HDR nutzt also nur einen kleinen Teil der Helligkeit.
      - Mit HDR rechnet macOS alle Farben auf BT.2020 um (Farbprofil auf der Platte, 16:07:44). Das ist richtig, solange der Fernseher das Signal als HDR erkennt.
        Läse er es als gewöhnliches Bild, blieben von der Buntheit 68 bis 90 % (gerechnet: Rot 68, Haut 72, Gold 78, Blau 90).
      - Ohne HDR baut macOS ein anderes Profil, sein Inhalt ist nicht erhalten. Vermutung: Folgt es den Grundfarben aus der Kennung, wären es 85 bis 92 %; ist es das übliche Fernsehprofil, fehlt nichts.
      - Die Kennung trägt Namen und Hersteller vom Denon, aber einen Dolby-Vision-Block mit 896 nit. Der stammt vermutlich vom TCL, ein Receiver hat keine eigene Helligkeit.

      - **Leitung hinter dem Denon** (Heinzel 24.12. 20:19: Es ist ein AVR-X2600H, höchstens 18 Gbit/s, dazu alte HDMI-Kabel; neue sind bestellt). An der Tabelle geprüft:
        Die 18 Gbit/s erklären, warum 4K mit 60 Hz und HDR nur als 4:2:0 kommt. RGB fehlt aber auch bei 1080p mit 60 Hz, wo Platz genug wäre: macOS nimmt am Fernseher YCbCr, nicht aus Platznot.
        Für das blasse Bild reicht es allein nicht, denn ohne HDR lief 4K als 4:4:4 mit 8 Bit und sah laut Thomas fast gleich aus. Die falsch gelesene Leitung bleibt damit Punkt 1 unten.
      - **Kein Hinweis an den Spieler** (Heinzel 24.12. 20:49). Ist HDR die Ursache, soll Nightforge im Konsolenmodus selbst das Richtige wählen. Öffentlich geht das nicht, macOS gibt Programmen dafür
        keinen Aufruf. Entschieden wird erst nach der Runde mit den neuen Kabeln (28.12.). Der Vorschlag mit dem Satz weiter unten ist damit hinfällig.
      - **Idee daraus, nichts gebaut:** über 18 Gbit/s bei 4K mit 60 Hz lieber ohne HDR. Dann kommt 4:4:4 statt 4:2:0, also schärfere farbige Schrift, und normales Bild verliert nichts. Spiele mit eigenem HDR
        verlieren es. Öffentlich kann Nightforge HDR nicht schalten und RGB nicht wählen, es bliebe ein Satz an den Spieler. Erst nach der Runde unten entscheiden.
      - Die Neuverbindungen um 16:08, 16:31 und 16:33 können von den alten Kabeln kommen (Vermutung). Nach dem Kabeltausch das Systemprotokoll noch einmal ansehen; die neuen Kabel ändern
        nichts an den 18 Gbit/s des Denon, erst ein direkter Weg vom Mac zum TCL bringt 4K mit 120 Hz.

      **Nightforge und die Spiele als Ursache ausgeschlossen:**
      - Zwischen 15:33 und 16:28 lief kein Spiel, die Meldungen von 16:06 und 16:12 können also keines meinen.
      - Nightforge war von 16:03:52 bis 16:07:12 beendet, lief dann 16 Sekunden auf dem MacBook und erst ab 16:08:27 wieder. Während HDR aus war (16:07:00 bis 16:07:43), zeigte der Fernseher nur macOS.
        Der Vergleich war also kurz und ohne Nightforge im Bild. Darum fragt die Runde unten das noch einmal in Ruhe ab.
      - `tv-1610.jpg` ist eine Bildschirmaufnahme, kein Foto. Sie sagt nichts über den Fernseher, zeigt aber Nightforges Farben richtig (Grund 14/21/28, vorgesehen 15/20/28).
      - God of War zeigt normales Bild, kein HDR. `settings.ini` kennt keinen HDR-Eintrag; HDR, Helligkeit und Kontrast sind Menüpunkte im Spiel, ihr Wert steht nicht lesbar im Spielstand.
        Am Fernseher blieb die HDR-Anforderung in allen Läufen bei höchstens 1,2. Gegenprobe Hogwarts Legacy am MacBook um 14:19: sprang auf 16, seine Bildebene war PQ.
        Die Bildebene von God of War war am MacBook sRGB ohne HDR, ebenso bei REANIMAL, Sandrock, Hydroneer und Wukong. Am Fernseher wurde sie nicht mitgeschrieben.

      **Was bleibt, nach Wahrscheinlichkeit:**
      1. Einstellung des TCL für diesen Eingang: Bildmodus, HDMI-Schwarzwert auf „Voll“ oder HDR nicht erkannt. Passt als einzige Ursache zu „HDR an oder aus ändert kaum etwas“. Vom Mac aus nicht zu sehen. Gegenbeweis: im Menü ablesen.
      2. HDR in macOS: 200 von 896 nit. Erklärt nur das Bild mit HDR. Gegenbeweis: dieselbe Tafel ohne HDR.
      3. Farbprofil von macOS ohne HDR. Erklärt nur das Bild ohne HDR. Gegenbeweis: Profil „sRGB“ wählen.
      4. Der Denon. Laut Handbuch des AVR-S950H von 2019 lässt sich seine Bildanpassung bei 4K nicht einstellen und steht ab Werk auf „Aus“ (Modell von Thomas nicht geprüft). Gegenbeweis: Kabel direkt in den TCL.

      **Runde am Fernseher, höchstens fünf Minuten, kein Spiel offen.** `testtafel.png` (Notizordner `fernseher-neu/`) zuerst auf dem MacBook ansehen, dann auf den Fernseher ziehen:
      1. (60 s) Im Bildmenü des TCL drei Dinge ablesen: Bildmodus, HDMI-Schwarzwert (heißt je nach Gerät auch HDMI-Bereich) und ob der Fernseher HDR anzeigt. Steht „Voll“ da: auf „Automatisch“ stellen. Fehlt HDR, obwohl es
         am Mac an ist: Der Fernseher liest das Signal falsch, dann das HDMI-Format des Eingangs ansehen. Sonst den Bildmodus einmal wechseln. Sieht die Tafel danach aus wie am MacBook, war es das.
      2. (60 s) Systemeinstellungen › Displays › DENON-AVR: HDR aus, warten, bis das Bild steht. Tafel jetzt richtig: Es war HDR. Genauso blass: HDR ist es nicht.
      3. (30 s) HDR bleibt aus, Farbprofil auf „sRGB IEC61966-2.1“. Farben kräftiger: Es war das Profil. Kein Unterschied: Das Profil ist es nicht.
      4. (30 s) Startseite oder YouTube des TCL selbst öffnen. Kräftig: Es liegt am Eingang. Auch blass: Es liegt am Fernseher insgesamt.
      5. (90 s, nur wenn noch blass) HDMI-Kabel vom Mac direkt in den TCL. Richtig: Es war der Denon. Genauso: Der Denon ist es nicht.
      Danach HDR und Farbprofil zurückstellen. Am selben Abend `leitung.sh "<Beginn>" "<Ende>"` laufen lassen, dann steht zu jedem Schritt das wirkliche Signal da.
- [ ] (ansehen) **Bildschirm selbst erkennen** (Thomas 16:12: „Der Monitor oder der Fernseher muss perfekt erkannt werden. Das muss auch smart sein.“)
      - Vorbereitet: Auflösung und Hz von selbst, nach der Liste von macOS und nie nach Zollgröße oder Name, also auch hinter einem Receiver richtig.
      - Geht nicht mit öffentlichen Aufrufen (SDK 27.3 durchgesehen): HDR schalten, Farbformat, Wertebereich, Bittiefe. macOS nennt jeden Modus nur einmal, ohne Unterschied in den Farben.
        Es bleiben private Aufrufe. Ob ein Release sie benutzen darf, entscheidet Thomas.
      - Auch lesen kann Nightforge Farbformat und Wertebereich nicht verlässlich: `ioreg` nennt nur die möglichen, und das Systemprotokoll gibt macOS nur Programmen mit eigener Erlaubnis und Adminkonto.
        Öffentlich lesbar sind HDR an oder aus (`NSScreen`) und das Farbprofil. Was am Fernseher eingestellt ist, erfährt kein Programm.
      - **Vorschlag, nichts gebaut, erst nach der Runde oben:** ein Satz im Konsolenmodus, einmal je Fernseher und nur mit eingeschaltetem HDR, falls Schritt 2 HDR als Ursache zeigt.
        Vorher: kein Hinweis. Nachher: „Wirkt das Bild blass? Schalte HDR in den Systemeinstellungen unter „Displays“ aus.“ / “Does the picture look pale? Turn off HDR in System Settings, under Displays.”
        Preis: Spiele mit eigenem HDR (Hogwarts Legacy schaltete es am MacBook von selbst ein) verlieren es am Fernseher.
        Liegt es am TCL, kein Hinweis in Nightforge, denn erkennen kann es das nicht. Dann ein Satz in den Fragen auf der Webseite:
        „Blasses Bild am Fernseher? Stell den HDMI-Schwarzwert am Fernseher auf „Automatisch“.“
        Liegt es am Farbprofil, gibt es einen öffentlichen Aufruf (`ColorSyncDeviceSetCustomProfiles`). Er ändert eine Einstellung von macOS dauerhaft, also nur mit Thomas' Ja.
- [ ] (ansehen) **Nightforge blieb nach einem Wechsel des Hauptbildschirms auf dem MacBook**, auch nach dem Neustart um 16:07. macOS verschiebt dabei alle Bildschirme, das Fenster liegt danach auf dem
      MacBook, und `windowMoved` hielt das für den Wunsch des Spielers (`gameDisplayDeclined` = 4). Der Vermerk und seine Folge sind gemessen, der Auslöser ist aus dem Quelltext geschlossen.
      Vorbereitet: Im Vollbild und direkt nach einem Wechsel des Hauptbildschirms zählt es nicht als Wunsch, im Konsolenmodus kommt das Fenster zurück, und mit „Am Fernseher automatisch“
      gilt ein alter Vermerk beim Start nicht mehr. Am Fernseher prüfen: In den Systemeinstellungen das MacBook zum Hauptbildschirm machen.
- [ ] (ansehen) Direkt am Fernseher: 4K mit 120 oder 144 Hz und variable Bildrate. Nightforges Bildgrenze ist dann 60 oder 72, die nächsten Stufen 40 und 30 oder 48 und 36.

## Erster Start am Fernseher: God of War Ragnarök (Thomas 23.12. 21:57, `claude/ein-aus-04`)

Stand e6f9d092. HDMI-Wechsel, Vollbild, Lizenzfenster und Controller gingen. Das Spiel selbst startete nicht:

- [x] **„scePsPcInitialize failed 0x8a800111“:** Sonys PlayStation PC SDK läuft unter Wine nicht an. Das Spiel lässt es an zwei Stellen
      selbst weg. Der erste Versuch (`WINE=1`, bd8df412) half nur an der zweiten; das Fehlerfenster kommt von der ersten, und die fragt nur
      Steam, ob es ein Steam Deck ist (`ISteamUtils::IsSteamRunningOnSteamDeck`, das liest `SteamDeck` aus der Umgebung des Spiels).
      **Steam selbst darf die Variable nicht bekommen**, es würde sich für ein Deck halten (eigener Client-Zweig, andere Oberfläche). Darum
      startet Steam über die Startoptionen des Spiels ein eigenes kleines Programm (`wrapper/game-start.c`, `GameStarter.swift`), das
      `SteamDeck=1` und `WINE=1` nur für das Spiel setzt und Steams Startzeile unverändert weitergibt. Nur für Spiele mit Sonys Installer im
      Ordner, nie neben einem Anti-Cheat (`GameEnvironment.byFiles`); eigene Startoptionen des Spielers bleiben stehen, dann fehlt die Variable.
      In einem leeren Wine-Ordner geprüft: Variable, Startzeile mit Anführungszeichen, Arbeitsordner und Exit-Code kommen an.
- [ ] (Release) **Vor dem Release:** nach dem Merge auf `main` den Bot-PR `bot/game-start` (`game-start.yml`) ansehen und mergen. Ohne
      `wrapper/game-start.exe` bricht der Release-Bau ab.
- Nebenwirkung: Das Spiel nimmt seine Voreinstellung für das Steam Deck. Auf Linux meldete ein Spieler, dass sich die Kamera dann nicht mit
      der Maus drehen lässt; mit dem Controller spielt das keine Rolle. **Falls** es mit DualSense am Pad abstürzt: Spieler nennen einen fehlenden
      Registry-Wert „ContainerId“ unter `Enum\HID` als Ursache.
- AVX und F16C: Rosetta bietet beides an, wenn Nightforge AVX einschaltet. Die geänderte `GoWR.exe`, die AppleGamingWiki für CrossOver nennt, ist nicht
      nötig: Ohne AVX2, F16C und FMA lehnt das Spiel den Start ab, und die unveränderte Datei startet hier. Genau gemessen am 25.12., siehe „Spuren aus Spielerberichten“ weiter unten.
- [x] **Bild ging nach zwei Minuten aus** (Mac auf Akku), und der AV-Receiver schaltete sich ab. Beim Start und im Spiel bleibt das Bild
      an, höchstens eine halbe Stunde nach der letzten Eingabe (`PictureAwake`).
- [x] **„Nightforge kümmert sich um den Rest“** steht nur noch da, wenn wirklich ein weiterer Start folgt (`NextStart.goesOn`), sonst
      „Drück OK – danach siehst du, was du tun kannst.“
- [x] **Absturzmelder galt als Bild des Spiels:** Der Vorhang ging auf, der Zeiger verschwand, der Start zählte als gelungen. Jetzt liegt
      der Vorhang darunter und sagt „Das Spiel ist abgestürzt“, auch mitten im Spiel (`CrashReporters`).
- [x] **Menüleiste von macOS** über dem Fehlerfenster: im Konsolenmodus und im Vollbild deckt ein Streifen sie ab.
- [ ] (ansehen) Am Fernseher ansehen: Absturzmelder und Fehlerfenster ohne Menüleiste, Zeiger über das Touchpad.
- [x] In `fixtures/blind.json` nach dem Start `works`/`fails` und `proof` nachtragen. Der erste Start steht auf Thomas' Mac fälschlich als
      gelungen in `start-evidence.jsonl` (22:03, Absturzmelder).

**Danach REANIMAL (22:26, bd8df412):** Start, Menü mit L3 + R3, Beenden und Ladebildschirm danach gut. Drei Befunde:

- [x] **✕ griff im Spielmenü nur manchmal:** Unreals CommonUI klickt mit dem unsichtbaren Mauszeiger, der auf dem gewählten Eintrag liegt.
      Nightforge schob ihn bei jeder Pad-Benutzung aus dem Bild (17-mal in zwei Minuten). Holt das Spiel ihn zurück, während das Pad benutzt
      wird, gehört er jetzt dem Spiel, bis ein anderes startet (`PointerParking.gameSteers`). Am Vorhang wird er weiter weggeräumt.
- [x] **„Läuft – zum Spiel wechseln“ nach dem Beenden:** `EpicWebHelper.exe`, der Browser im Spiel, startet seinen Grafik-Helfer beim Beenden
      noch einmal. Das Beenden schaut jetzt nach (`GameProcesses.endGame`), ein Browser-Helfer allein zählt nie als Spiel, und was nach einem
      Spielende von selbst übrig bleibt, wird beendet (`leftBehind`).
- Menü im Spiel zu groß, Leistungsanzeige sofort schalten: nächster Abschnitt.
- Lautstärke fehlt im Menü am Fernseher, weil HDMI dem Mac keine stellbare Lautstärke gibt; der Receiver regelt sie.
- [ ] (ansehen) Live: ✕ in REANIMALs Menü, Beenden und danach „Spielen“ auf dem Knopf. Stand 26.12.: behoben und eingespielt; die Regel griff am 24.12. in God of War („Pointer: the game
      sets it itself, left to it“), in REANIMAL hat es mit dem Controller noch niemand bestätigt.

## Controller und Menü nach dem Fernsehtest (Thomas 23.12. 22:27–22:36, `claude/ein-aus-04`)

**Tastenhinweise geprüft, jede Ansicht gegen das, was der Druck im Code tut:**

| Falsch oder unsinnig | Änderung |
|---|---|
| In Einstellungen, Spieloptionen und allen Dialogen nannte die Leiste die Tasten der Seite dahinter, Ⓑ zum Beispiel „Zu den Spielen“ | „Schließen“, in den Spieloptionen „Abbrechen“ (Ⓑ verwirft dort) |
| Wartet Nightforge auf Steam, bricht Ⓑ den Start ab; da stand „Startseite“ oder „Bibliothek“ | „Abbrechen“ |
| „Ein/Aus“ stand auch da, während ein Spiel läuft; der Druck tat nichts | steht dann nicht mehr da |
| „Auswählen“ hieß mal Ⓐ, mal der Stick | nur noch Ⓐ; der Stick wird nicht mehr erklärt |
| Startseite: △ öffnet Suche oder Update-Liste, stand aber nicht da | steht da |
| Spielseite: sobald ein Knopf markiert war (fast immer), fehlten ☰ „Optionen“ und das Scrollen | stehen immer da |
| Markierter großer Knopf: „Auswählen“ | sein Wort („Spielen“, „Download“ …) |
| Bibliothek ohne Treffer: „Öffnen“ | steht nicht da |
| Einstellungen: L1/R1 wechseln den Reiter, das stand nirgends | L1 und R1 neben den Reitern, wie oben bei Startseite und Bibliothek |
| Reihenfolge je Seite verschieden | überall: Ⓐ, Details, Optionen, Suche, Ein/Aus, zuletzt Ⓑ |

Das Wort für Ⓑ kommt jetzt aus derselben Regel wie der Druck (`PadRules.back` und `backHint`), `tests/PadRulesTest` hält beides zusammen.
- [x] **Einstellungen direkt mit dem Pad:** Ein/Aus-Taste (Create, View) gehalten, kurz wie bisher das Blatt. Wie ☰: kurz Optionen, gehalten Schnellmenü.
- [ ] (ansehen) Bauen, ansehen (Startseite, Bibliothek, Spielseite, Einstellungen in 1080p und im kleinen Fenster), ganze Kette, live.
- [ ] (später) Erster Start: Ⓑ auf der Seite der vier Stores geht weiter statt zurück. So gebaut, passt aber nicht zu „Ⓑ zurück“; nach 0.4.0 ansehen.

**Menü im Spiel zu groß:** Zwei Vergrößerungen lagen übereinander. Die Maße des Menüs sind schon die eines Fernsehers, dazu kam die Textstufe für
Fernseher (1,35). Auf 1080p ist es ein Drittel des Bildes breit.
Thomas hat die Karte oben rechts gewählt (22:54, `docs/ENTWURF-OVERLAY.md` Abschnitt 10).
- [ ] (ansehen) Gebaut und eingespielt: ein Viertel der Breite, eine Liste, keine Kästen. „Bildschirmfoto“ nur mit der Erlaubnis, „Gilt ab dem nächsten Start.“
      nur unter dem, was gerade geändert wurde. Vom Sofa ansehen (Live-Runde, Punkt 5).
- [ ] (ansehen) Die Erlaubnis für Bildschirmfotos gibt man in Einstellungen › Controller › Im Spiel (`ScreenshotAccess`, gebaut 24.12.). Live ansehen: macOS fragt,
      nach der Erlaubnis steht im Menü des Spiels „Bildschirmfoto“.

**Ein Spiel öffnet eine Webseite** (God of War, 23.12. 22:55): Das Spiel öffnete die PlayStation-Seite in Chrome und wartete darauf. Nightforge hielt
Chrome für eine App, die sich vordrängt, hob den Vorhang und holte nach 5 Sekunden das Spiel zurück. Am Fernseher sah man kurz den Schreibtisch und
danach nur „Auf Antwort des Authentifizierungsservers warten“.
- [ ] (ansehen) Geschrieben am 24.12. nach Thomas' Wahl (Tafel B, `GamePages.swift`), eingespielt seit 229ba27d: Das Spiel kommt sofort und ohne Vorhang zurück, unten
      steht acht Sekunden lang „God of War Ragnarök hat eine Seite geöffnet“, mit Controller dazu „L3 + R3 Seite zeigen“. Danach öffnen die Tasten
      wieder das Menü. Klick, ⌘ oder Wechsel des Schreibtischs kurz davor: die Seite gehört dem Spieler, nichts holt das Spiel zurück.
- [ ] (ansehen) **Im Konsolenmodus nimmt eine Seite den Fernseher nicht mehr** (Thomas 24.12. 16:33: „Was bei GoW lästig ist, ist das Öffnen des Browsers“). Gebaut am 24.12.
      ab 17:11 (`PageCatch.swift`). God of War fragt bei jedem Start nach der PlayStation-Anmeldung (`PSNAccountLinking` in `GoWR.exe`), die Adresse kommt vom Server.
      Wines `winebrowser.exe` startet die Programme aus `HKCU\Software\Wine\WineBrowser\Browsers`; dort steht dann ein Skript von Nightforge. Ab dem ersten Bild
      eines Windows-Spiels im Konsolenmodus legt es die Adresse ab, im Menü des Spiels steht „Seite zeigen“. Die Zeile über dem Spiel kommt einmal je Spiel.
      Vor dem ersten Bild (Anmeldung eines Launchers), am Schreibtisch und ohne Nightforge öffnet die Seite wie bisher. Rückweg: `console.catchPages` auf false.
      Dass Wine den Wert liest, zeigt eine Probe in einem leeren Prefix (24.12. 17:19, über denselben `regedit`-Import). Der Pfad muss in Anführungszeichen stehen,
      sonst endet er am Leerzeichen in „Application Support“. Offen: God of War live. Mac-Spiele gehen diesen Weg nicht, dort holt
      Nightforge das Spiel weiter zurück.
- [ ] Offen: eine Seite, auf die ein Spiel schon vor seinem ersten Bild wartet. Der Vorhang bleibt dann oben, die Zeile kommt erst danach.

**Automatisch macht es richtig** (Thomas 24.12. 00:15, für 0.4.0): Nightforge wählt ohne Gebastel den besten und schönsten Weg, kein Schalter dafür.
- [x] **FPS-Limit:** Die neue Regel ist eingespielt (116371e2). Dazu: Eine nach der alten Regel gelernte Hälfte (60 auf 30) wird einmal vergessen
      (`FramePacing.renewed`), die Spiel-Einstellungen zeigen das Limit, das der nächste Start wirklich nimmt (`GraphicsPresetTest`).
- [x] **DLSS über MetalFX, gemessen** (24.12. 19:49 bis 20:00, God of War am MacBook, sechs Starts). Es ging bisher in keinem Spiel: NVIDIAs Laufzeit prüft die Signatur von
      `system32\nvngx.dll`, dort lag die unsignierte Datei von DXMT (Fehler 0x80092009, „failed to load NGXCore“). Mit Apples signierter Datei am selben Platz, wie
      Apples Anleitung es verlangt, bietet God of War DLSS an und rechnet damit. Nightforge legt sie jetzt vor jedem Start auf D3DMetal hin (`Engine.placeNGX`).
      Ohne Bildgrenze, Stufe „Leistung“, Hauptmenü: DLSS 92 und 86 Bilder je Sekunde, FSR 3 86. Kein Unterschied über die Streuung hinaus, das ruhige Bild gleich gut.
      Deshalb schaltet „Automatisch“ nichts um. DLSS steht im Spiel zur Wahl, wo MetalFX an ist (Retina-Bildschirm oder von Hand).
      Offen: dieselbe Messung in Bewegung und in der Spielwelt; Control war am 3.11. ausgegraut und sollte jetzt gehen (dann `dlss: true` im Profil).
- [ ] (ansehen) **Grafikstufe vor dem ersten Start:** Mit `SteamDeck=1` begann God of War auf „Low“. Es liest `settings.ini` im Spielordner. Plan: `iniSettings` im
      Profil bekommt den Spielordner als Ort und „einmal, nur wenn der Spieler nichts gewählt hat“.
      **Gebaut auf `claude/grafikstufe-04` (24.12.)**, Einzelheiten in `docs/ENTWURF-GRAFIKSTUFE.md`:
  - [x] `iniSettings` kennt den Spielordner (`GameInstall`) und Startwerte (`"once": true`): einmal, vor dem ersten Start mit Nightforge, nie über
        eine Wahl des Spielers. Eine vorhandene Datei bleibt, außer das Profil nennt, was das Spiel selbst schreibt, und alles steht noch so da;
        dann erst die Kopie nach `Backups/`. Regeln in `StartingValues.swift`, Reihe `StartingValuesTest`.
  - [x] Für welchen Mac: `"mac"` im Eintrag (Chip, Grafikkerne, Speicher, größter Schirm). Was der Mac nicht verrät, gilt als nicht erfüllt.
  - [x] Ältere Versionen (0.3.0 bis 0.3.7) überlesen Einträge im Spielordner; `once` an anderen Orten lehnt `build-profiles.py` ab, weil
        sie dort bei jedem Start gesetzt würden.
  - [x] **Eintrag für God of War** (kommt mit 0.4.0, Thomas 27.12. 22:11 „Ja“, über Heinzel; zusammengeführt in 552ab265): seit 27.12. alles „Ultra“, Tessellation „Low“, TAA „Balanced“, ohne Limit in der Datei (Nightforge hält es selbst); ab M5 mit
        16 Grafikkernen und 24 GB, Schirm bis 1920×1080. So lief die schwere Szene mit 60 statt 7 Bildern. Die Reihe `StartingValuesTest` prüft ihn. Beide
        Grenzen zusammen sind gemessen (oben). Der Eintrag zeigt das Spiel auch in 0.3.x als getestet, dort startet es nicht; darum die Reihenfolge oben unter „Profilliste vor dem Tag“.
  - [ ] (später) **Startwerte je Chipklasse** (Thomas 27.12. 21:41: „Dafür sollte die Automatik ja sein: Chip erkennen und Einstellungen anpassen.“). Heute kennt ein Eintrag nur eine Schwelle: Ab dem genannten
        Mac gelten die Werte, darunter schreibt Nightforge nichts, und das Spiel behält seine eigene Wahl (God of War: alles „Low“, TAA „Native“). Zu tun:
    - [ ] Mehrere Stufen für dieselbe Datei. Das geht heute nicht: Passt der erste Eintrag nicht zum Mac, gilt die Datei schon als angesehen, und der zweite kommt nie dran
          (`StartingValues.doneKey`, `apply`). Es muss die größte passende Stufe gelten, einmal, mit Reihe in `StartingValuesTest`. Ältere Versionen (0.3.x) dürfen daran nicht scheitern.
    - [ ] Bezugspunkt God of War: M5 Pro, 16 Grafikkerne, 24 GB, 1920×1080 (oben). Darunter stufenweise: erst Auflösung und Hochrechnen (TAA/FSR), dann Schatten, Licht und Spiegelungen. Tessellation in God of
          War überall „Low“. Bei 8 und 16 GB zusätzlich die Texturen, weil das Spiel hier 8,3 GB Grafikspeicher und 17 GB insgesamt brauchte.
    - [ ] Klassen nach Grafikkernen, Generation und Speicher, nicht nach dem Namen: Pro und Max stecken in der Zahl der Kerne. `Mac` liest alle drei schon.
    - [ ] Die Langsam-Regel (`whenSlow`) senkt danach eine Stufe je langer, zu langsamer Sitzung. Gebaut, aber noch kein Spiel hat Stufen dafür. Sie geht nur nach unten: Ein zu vorsichtiger Start bleibt zu vorsichtig.
    - [ ] Belege: Gemessen ist nur der M5 Pro. AppleGamingWiki nennt bei 793 von 1389 Spielen einen Chip, aber selten Bildrate und Einstellungen; für God of War „perfect“ auf M1 Pro und M3 Pro unter CrossOver,
          ohne beides. Kleinere Klassen sind also geschätzt, bis jemand sie misst, und so stehen sie auch im Eintrag. Keine Telemetrie.
  - [x] **Live** (Coordinator, 24.12. 20:27 bis 20:30): Das Spiel nimmt eine Datei mit nur diesen 13 Zeilen an und ergänzt den Rest, auch
        `DisplayMode=Fullscreen`. Ohne Datei schreibt es alles auf „Low“, `SMS_TAA`, `Native`, Limit 0: Das steht als `untouched` im
        Eintrag, damit auch eine unberührte Datei die Werte bekommt (Entwurf, Abschnitt 4).
  - [ ] (später) Unreal nicht über `iniSettings`, solange 0.3.x zählt (Entwurf, Abschnitt 5). Bis dahin gilt: allgemein je Spiel im Profil, für
      Unreal später eine Regel.
- [x] **Auswahl ging verloren** (24.12. 00:15): Thomas wählte in den Spiel-Einstellungen 60, gespeichert war nichts, der Start lief mit 30: ○ verwarf ohne Nachfrage.
      Behoben 24.12.: Jede Wahl ist sofort gespeichert, egal wie das Blatt zugeht (○, Esc, ×, Return). Die Leiste nennt ○ dort „Schließen“.
      Ein von Hand geänderter Grafikweg lässt wie bisher neu lernen, jetzt aber nur, wenn er sich wirklich geändert hat (`tests/OptionsKeptTest`).
- [x] **„Sichern“ und „Abbrechen“ in den Spiel-Einstellungen weggelassen** (Heinzel 24.12. 20:49; gebaut 25.12., `claude/konsole-rest-04`): Jede Wahl gilt
      sofort, zu ist das Blatt über ×, ○, Esc oder Return. Die Erklärzeile unten sitzt enger am Inhalt. Als Testbild angesehen (Fernsehgröße und
      980×640). **Am Gerät:** einmal mit Controller und einmal mit der Tastatur hinaus.

**Konsolenmodus von vorn bis hinten** (Thomas 24.12. 01:30): Sofa-Test, Funde und Liste nach Wirkung in `docs/PLAN-KONSOLENMODUS-0.4.md`.
- [ ] (ansehen) **Eigene Oberfläche im Konsolenmodus** (Thomas 01:37): Startseite (frei 01:45) und Bibliothek mit sieben Covern (frei 02:11, „sieht super aus“) sind gebaut,
      `claude/konsole-flaeche-04`: `ConsoleSurface` (Regeln und Maße), `ConsoleHome`, `ConsoleLibrary`, `ConsoleViews`, `ConsoleArt`; Tests `ConsoleSurfaceTest`
      und `ConsoleRenderTest` (Fernseher, größerer Text, MacBook). Außerhalb des Konsolenmodus bleibt alles, wie es war. **Am Fernseher ansehen.**
      Danach in derselben Sprache: Spielseite, Suche, Einstellungen, Menü im Spiel (gezeichnet, von Thomas noch nicht einzeln bestätigt).
      Wo im Konsolenmodus steht, was am Schreibtisch oben oder unten liegt:
      Updates und Downloads als Ringe in der Kopfzeile, solange es welche gibt. Einstellungen und Ein/Aus: in der Kopfzeile, sobald man hinaufgeht, oder ⧉.
      Store, Sortierung, Filter: rechts neben den Regalen, sobald man hinaufgeht. Regale „Installiert“, „Alle Spiele“, „Später spielen“: L2 und R2.
      Epics Gratisspiel: beim letzten Feld der Reihe, „Alle Spiele“. Wenig Speicher: Zeile oben auf der Startseite. Launcher: Einstellungen › Stores.
- [x] **Gegengelesen am 24.12. morgens, behoben:** (1) Die Bibliothek ging beim ersten Öffnen nach dem Start nicht zum gewählten Spiel, wenn es weiter unten
      steht (sie rechnete mit einer Spalte, bis sie das erste Mal gezeichnet war). (2) War „Installiert“ leer geworden oder hatte ein Store dort nichts, stand man
      auf keinem Regal, und L2/R2 taten nichts; jetzt kommen alle Spiele. (3) Ein Filter oder Store ließ Spiele weg, ohne dass man es sah: Die Knöpfe dafür bleiben
      dann stehen, und die Zahl am Regal ist die der Cover. (4) Hinter einem Spiel ohne Bild blieb das Bild des vorigen. (5) Die Spielseite rollt mit „Bewegung
      reduzieren“ nicht mehr weich. (6) Von den Covern nach oben kommt man auf das gewählte Regal, nicht immer auf „Installiert“. (7) Die A–Z-Leiste (R3 halten,
      nach Name sortiert) wächst mit dem Text, am Fernseher war sie zu klein. Tests in `ConsoleRenderTest` (gegen das alte Verhalten gegengeprüft: 1, 2 und 4
      schlagen dort an).
- [ ] (ansehen) **Hintergrundbild blendet beim Weiterblättern weich um** (29.12., beim Videoschnitt aufgefallen; nach 0.4.0): Das alte Bild fiel von einem Bild aufs
      nächste auf die Nacht, erst dann kam das neue (Aufnahme von `cd8087fa`: Startseite 107,6 → 32). Ursache: Nimmt SwiftUI ein Bild innerhalb einer Animation
      aus einem `ZStack`, zeichnet es beim Ausblenden hinter die Nachtfläche. Jetzt blendet sich jedes neue Bild selbst über dem alten ein, das erst danach und
      ohne Animation herausgeht; ein Spiel ohne Bild blendet zur Nacht; höchstens zwei Bilder übereinander, wer währenddessen weiterblättert, wartet die Blende
      ab (`ConsoleBackdrop`, `tests/ConsoleBackdropTest`, gegen den alten Code rot). Gemessen an der Probe-Kopie (mittlere Helligkeit im Bildbereich alle 8 ms,
      eigene Messfläche, Nacht allein 19,5), God of War ↔ REANIMAL, vorher → jetzt: Startseite 93,5 → 19,5 → 50,2, jetzt 93,5 → 50,2 ohne Tal (zurück ebenso);
      Bibliothek 32,2 → 19,5 → 28,9, jetzt 32,2 → 28,9. Größter Sprung zwischen zwei Messungen: Startseite vorher bis 74, jetzt bis 3,6; Bibliothek vorher bis
      12,7, jetzt bis 0,4. Auch hin und nach 250 ms zurück fällt nichts unter das dunklere Bild.
      **Am Gerät:** auf Startseite und Bibliothek durchblättern, auch schnell.
- [ ] (ansehen) **Eröffnung beim Wechsel in den Konsolenmodus und beim Start darin:** Variante A gewählt (Thomas 02:11: Das N wandert an seinen Platz), gebaut in
      `ConsoleOpening`. Zweieinhalb Sekunden, jede Taste beendet sie, mit „Bewegung reduzieren“ blendet nur das N. **Am Fernseher ansehen.**
- [ ] (ansehen) **Weg ins Spiel, Haptik, Navigation, Gute Nacht** (Plan C, F, G, I; gebaut 24.12. auf `claude/konsole-flaeche-04`, `GameBackdrop.scene`,
      `ConsoleGive`, `PadRules.repeatPause`, `PadHapticRules`, `ConsoleOpening.close`). Live ansehen: Bild bleibt beim Start und beim Zurückkommen
      stehen (am MacBook mit Kerbe rückt es um rund 3 %, am Fernseher nicht), Reihe gibt am Rand nach, zwei Stöße beim Beenden, „Mac schlafen legen“ schließt
      mit dem Licht und lässt sich in der ersten Sekunde mit einer Taste abbrechen. Schlafen selbst prüft Thomas.
- [ ] (ansehen) **Ruhebild** (Plan H, `ConsoleRest`): Nach fünf Minuten ohne Eingabe wird die Seite schwarz, nur Uhr und N stehen da, alle 40 Sekunden an einem anderen
      Platz. Eine Taste holt die Seite zurück und tut sonst nichts. Der Bildschirm schläft danach wie in macOS eingestellt. Nicht im Spiel, nicht über
      einem Blatt, nicht im Fenster. Es kommt von selbst (siebenmal im Protokoll). Noch ansehen: jede Taste, Stick und Maus beenden es.
- [ ] (ansehen) **Spielseite in der Konsolensprache** (`ConsoleGame`): erster Bildschirm mit Bild, Name, einer Zeile, „Spielen“, „Optionen“, „Mehr“ und den Bildern des
      Spiels, alles Weitere darunter. Was im Weg steht oder eine Entscheidung braucht, bleibt oben (`GameDetail.asks`). Live ansehen: ↓ und ↑, ein Spiel
      mit Anti-Cheat, ein nicht geladenes, eines ohne Bilder.
- [ ] (ansehen) **Launcher-Seite im Glas** (`LauncherViews`), im Konsolenmodus mit denselben Rändern wie die anderen Seiten; ebenso die Frage „startet nicht?“ und die
      Zeilen über dem Spiel (`OverlayView`, `GameHint`, `GamePages`). Live ansehen.
- [x] **Steam wacht mit der ersten Eingabe auf** (`ReturnWatch`): Stand Nightforge vorne, während niemand da war, kam es bis zu 30 s zu spät. Live: nach über
      30 Minuten Pause eine Taste, im Protokoll steht gleich darauf „Steam wakes“. Gesehen am 25.12. um 00:19, nach knapp zwei Stunden ohne Eingabe.
- [ ] (ansehen) **Einstellungen im Konsolenmodus** (`SettingsView`): die vier Bereiche als Liste links mit der Lichtnaht, L1 und R1 wechseln, rechts die Zeilen. Am
      Schreibtisch bleibt die Leiste oben. Live ansehen: Wechsel mit L1 und R1, mit ← in die Liste und mit → zurück.
- [ ] (ansehen) **Hinweise nur beim fokussierten Eintrag** (Thomas 01:34, zugesagt 01:35): Zeilen zeigen Titel und Wert, die Erklärung erscheint beim Fokus oder unter der
      Maus. Warnungen und Zustände bleiben immer sichtbar. Einstellungen und Spiel-Einstellungen sind gebaut (`claude/hinweise-tour-fertig-04`,
      `RowHint.swift`, eine feste Zeile am Fuß des Blatts, `tests/RowHintTest`). Rest der Oberfläche durchgesehen (24.12.): übrig waren nur Zustände,
      Warnungen und Entscheidungen; der Satz auf der Launcher-Seite steht nur noch beim ersten Start. Offen: die Live-Probe mit Pad und Maus.
- [ ] (ansehen) **Kleine Tour beim allerersten Start** (Thomas 01:34, zugesagt 01:35): gebaut auf `claude/hinweise-tour-fertig-04` (`Tour.swift`, `TourView.swift`,
      `tests/TourTest`): fünf Stationen über der Startseite nach dem ersten Start, ✕ weiter, ○ überspringt, wieder unter Einstellungen › Über; wer
      Nightforge schon eingerichtet hat, bekommt sie nicht von selbst. Offen: live mit Controller, Maus und VoiceOver (ein frischer Erststart oder
      „Die Tour noch einmal zeigen“). Zu entscheiden: ohne Controller sagt Station 3, dass das Menü im Spiel einen Controller braucht.
- [ ] (später) **Spielberichte leichter teilen**: Vorschlag in `docs/VORSCHLAG-SPIELBERICHTE.md`. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): nach
  0.4.0, nie von selbst, nur nach Senden und Bestätigen.
- [ ] (ansehen) **Fokus scrollt mit** (Thomas 01:28): behoben an einer Stelle für alles, was scrollt (`PadFocus.follow`), auch für Formulare, deren Zeilen es erst gibt,
      wenn sie ins Bild kommen. Live ansehen: Einstellungen › Erweitert nur mit dem Steuerkreuz bis ganz unten und zurück.
- [ ] (ansehen) **Einstellungen:** Pfade unter „Erweitert“ heller und in der Mitte gekürzt, Tab „Controller“ so breit wie die anderen (Thomas 01:30 und 01:33). Live ansehen.

**Oberfläche am Fernseher** (Thomas 24.12. 00:20 bis 00:28; Linie: klein und elegant vor effektvoll):
- [x] Obere Leiste „eine Nuance größer“: 12 %, Symbole 30 % (dort wuchs bisher nur die Schrift). Am Mac unverändert (`BarSize`, `TextLevels.bar`).
- [ ] (ansehen) Fußleiste klebte an der Bilderreihe: Sie steht jetzt in der Mitte ihres Streifens, Spielseite, Bibliothek und Launcher enden mit Abstand darüber
      und laufen weich aus (`PageFoot`, `TVRules.footEdge`). Nach dem Einspielen in allen Ansichten ansehen.
- [ ] (ansehen) Leerer oranger Rahmen oben rechts bei offener Tastatur: Der Auswahlrahmen des Suchfelds blieb stehen, während das Feld über der Tastatur lag.
      Behoben, live ansehen.
- [ ] (ansehen) **Alles aus einem Glas** (Thomas 24.12. 00:38 „durchgehendes Glas … auch die Tasten“, 00:40 „Nur rein mit der Glasoptik“). Eingespielt
      am 24.12. um 01:51 (5bf7aaa0), live anzusehen; die Lichtnaht ist unverändert:
      1. **Tastatur:** eine Glasplatte mit Unschärfe, die Bibliothek läuft darunter weiter (`Glass.pane`, `safeAreaPadding` im Raster), Tasten als gezeichnete
      Glasplättchen ohne eigene Unschärfe, rund 15 % flacher. Tastensymbole wie in der Fußleiste. Der Leuchtpunkt des Daumens liegt unter dem Tastenglas,
      vorher verdeckte er den Buchstaben. 2. **Dialoge:** durchscheinend (`SheetBackdrop`, ein Blatt ist ein eigenes Fenster), helle statt schwarzer
      Flächen, die dunklen Ecken sind weg. 3. **Zeichen auf den Covern:** Plättchen mit heller Kante, ohne Unschärfe (`coverBadge`), Controller weiß.
      4. **Tastenhinweise** rechts unten im Glas des Controllers links. 5. **Spielseite:** Der Satz zu DirectX 12 geht, sobald das Spiel lief; „Dieses Spiel“ ohne
      leere Zeilen. 6. **Einstellungen:** Zeilen bündig zum Titel, Nebentexte größer, Blatt am Fernseher höher. 7. **Spiel-Einstellungen:** mehr Platz um die
      Auswahl, kürzere Texte, HDR und Grafikweg nur, wo es etwas zu wählen gibt.
- [ ] (ansehen) **Obere Leiste mittig in ihrem Streifen** (Thomas 24.12. 00:40): Am Fernseher hatte sie 54 Punkte Luft oben und keine unten. Jetzt oben und unten gleich
      viel, so weit vom Rand wie die Fußleiste (`TVRules.topEdge`, `underTopBar`); Größe unverändert. Am Mac bleibt der Abstand zur Titelleiste.
- [ ] (ansehen) **„Was andere berichten“** stand allein in der linken Spalte: jetzt so breit wie die Karten darüber, links die Berichte, rechts Quelle und Links.
- [ ] (ansehen) **Mausgeschwindigkeit mit dem Controller** (Thomas 24.12. 00:52 und 00:55 „ein wenig zu schnell“): Grundtempo 18 % niedriger, für Touchpad und rechten
      Stick; es richtet sich weiter nach der Breite des Bildschirms. Dazu ein Regler unter Einstellungen › Controller, sieben Stufen von halb bis doppelt,
      sofort wirksam, Mitte = Automatik (`PointerSpeed`, `GlassStepSlider`). Im laufenden Spiel gehört das Touchpad weiter dem Spiel. Live am Fernseher prüfen.
- [ ] (Release) **„Bild automatisch optimieren“ entfällt** (Thomas 24.12. 00:52 „redundant“): „Automatisch“ optimiert immer. Wer den Schalter aus hatte, bekommt
      einmalig in jedem vorhandenen Spiel „Eigene“ mit MetalFX aus und ohne Limit (`GameOptionsStore.retireSwitch`). In README und auf der Seite steht noch
      „Sharp & smooth“ und „Balanced“: mit den neuen Bildern der Einstellungen ändern.
- [x] Unschärfe der Tastatur gemessen (24.12., MacBook Pro M5 Pro, eingebauter Bildschirm, Last laut Treiber): in Ruhe und mit bewegten Daumen mit und ohne
      Unschärfe rund 0 %. Läuft die Bibliothek darunter dauernd weiter, 61 statt 45 %. Das kommt nur beim Suchen vor, nie im Spiel: Das Glas bleibt so.
      Nicht gemessen: 4K am Fernseher.
- [x] **Hogwarts Legacy: Treiberwarnung** (24.12. 00:24): Der Schalter `r.WarnOfBadDrivers=0` stand nur unter `Config/Windows`, das Spiel liest
      `WindowsNoEditor`. Der Ordner `Config` bestand schon seit dem 22.12. durch einen Absturzmelder, darum galt der Start nicht als erster. Jetzt bekommen am
      Ort des Spielers immer beide Ordner den Schalter (`D3DMetalTest`). Am 25.12. um 04:18 kam das Spiel ohne Rückfrage ins Bild, niemand saß davor.

**Ruckler in God of War trotz 60 FPS im Schnitt** (Thomas 24.12. 01:11: „leichte Ruckler“, eher in hellen Szenen, in dunklen keine):
- Protokoll 00:57–01:11: In 5 von 12 Minuten hing mindestens ein Bild 0,1 bis 0,5 s (504, 326, 289, 206, 105 ms), in den ruhigen war das längste 18 bis
      42 ms. Der Takt an sich ist gleichmäßig, einzelne Hänger verschwinden im Schnitt. Speichern war es nicht (01:10:03 und 01:10:51: längstes Bild 23 ms).
      Die Bildgrenze wartet nicht mit Sleep, sie hängt am Takt des Fernsehers (`afterMinimumDuration`, genau 60 Hz).
- [x] Offen: Das Protokoll zählt, wann das Spiel ein Bild abgibt, nicht, wann es zu sehen ist. Ein verpasster Takt (33 ms) steht darin nicht.
- [x] **Eingespielt am 24.12. 01:51 (5bf7aaa0), erste Messung am Lagerfeuer steht aus:** `wrapper/frame-watch.m` (Schalter `gameTest.playFrames`, nur zum Messen, nie bei Anti-Cheat) schreibt je Minute die Verteilung der Zeiten
      am Bildschirm (95, 99, 99,9 %) und je langem Bild, ob in dieser Zeit Shader gebaut wurden und wie lange. Mit Shadern: beim ersten Auftreten gebaut,
      also vorbereiten. Ohne: teurer Effekt oder Laden, dann GPU-Zeit aus dem Messlauf (`gameTest.measurePlay`) daneben legen.
- **Zweimal-Test** (Thomas 24.12. 01:15 bis 01:17: zweimal ins Haus mit dem Lagerfeuer, beide Male Ruckler beim Drehen). Das Protokoll beweist den Lichteffekt
      nicht: Von 01:15:32 bis 01:16:22 waren die längsten Bilder 41 bis 71 ms, dabei fehlten je zehn Sekunden 1 bis 7 von 600 Bildern, und um 01:16:11 schrieb
      D3DMetal neue Shader. Von 01:16:22 bis 01:17:02 war alles gleichmäßig (höchstens 29 ms), ohne neue Shader. Dagegen hing das Spiel in der Sitzung davor bis
      zu 0,3 s, ohne dass die Shader-Datei wuchs. Die Regel „zweimal gleich, also kein Shader“ war zu einfach: Beim Drehen kommt jedes Mal anderes ins Bild.
      Die GPU arbeitete an anderen Stellen mit 49 bis 92 % bei gehaltenen 60 FPS.
      **Nachtrag 01:22:** Drei- bis viermal im Haus, jedes Mal Ruckler. Von 01:19 bis 01:22 in jeder Minute lange Bilder (161, 86, 303 ms; 18 bis 42 von
      3600 Bildern fehlten), die Shader-Datei wuchs seit 01:18:34 nicht mehr. Shader sind damit als Hauptursache unwahrscheinlich. GPU-Last um 01:22:50
      dauernd 90 bis 95 %. Es bleiben Lichteffekt und GPU, der Weg zum Bildschirm, für einzelne lange Hänger auch Laden.
      **Gemessen, 02:02 bis 02:06 (5bf7aaa0, Automatisch, 60):** Geruckelt hat es nur im Haus am Lagerfeuer, draußen nicht (Thomas 02:08). Um 02:03:03 bis 02:03:23
      kam etwa jedes zehnte Bild einen Takt zu spät, kein Shader in dieser Minute. Um 02:04:27, 02:05:46 und 02:06:16 einzelne Hänger von 50 bis 67 ms, dabei
      36 bis 54 ms GPU statt 9 bis 12. Shader scheiden für diesen Lauf aus, das Feuerlicht im Innenraum ist der wahrscheinlichste Auslöser. Offen: ob in den 20 s
      die GPU, das Spiel oder der Weg zum Bildschirm aufhielt (dafür die Wartezeit in `claude/direct-versuch-04`). Seit 02:04:41 steht das Spiel auf Ultra und FSR „Leistung“.
- [x] **Dynamische Auflösung am Titelbild, 24.12. 17:52 bis 18:10, sieben Läufe:** Das Spiel nimmt `DynamicScalingMode=FPS_60` und `FPS_120` an (es schreibt danach
      selbst `ScalerQuality=Dynamic`). Ob sie auf D3DMetal wirkt, zeigt das Titelbild nicht: Dort hält das Spiel von sich aus 60 Bilder, auch ohne jede Grenze, und sogar
      die volle Auflösung braucht nur 15,6 statt 13,2 ms GPU. Es bleibt der Vergleich im Haus, mit Thomas' Spielstand. Seit Direct (c6f3b4e8) hat er dort noch nichts gemeldet;
      am 24.12. um 17:10 sagte er: „einfach traumhaft, hat sich stabil angefühlt“. Kein Startwert ins Profil, solange das nicht gemessen ist.
- Reihenfolge der Vergleiche im Haus: 1. Direct, 2. einzeln `LightingQuality`, `ShadowQuality`, `AtmosphereQuality` eine Stufe tiefer.
- [x] Die Messung nennt darum je langem Bild auch die GPU-Zeit und wann das Spiel es angefordert hat. GPU-Zeit fast so lang wie das Bild: Effekt zu teuer. Shader gebaut:
      Shader. Rechtzeitig angefordert: Weg zum Bildschirm (Composited). Nichts davon: Laden oder Warten.
- [ ] In der Testrunde bei allen Spielen mitmessen. Helle Szenen erreicht ein Teststart in God of War nicht, dafür muss Thomas mit eingeschalteter Messung spielen.
- **Was Nightforge dann von selbst tut** (kein Schalter, erst nach der Messung):
      1. *GPU zu langsam:* nur die teure Stufe senken (`AtmosphereQuality` für Volumetrik, `ShadowQuality`, `LightingQuality`), nicht das ganze Bild. Gebaut (`SlowPlay`, oben), die Werte fehlen.
      Die dynamische Auflösung von God of War wirkt auf D3DMetal nicht (oben). Unreal hat dafür `r.DynamicRes.OperationMode`, ungeprüft.
      2. *Shader:* D3DMetal baut sie beim ersten Auftreten und hebt sie auf. Für DXMT gibt es den Plan in `ENTWURF-SHADER.md`, für D3DMetal ist kein Weg bekannt, sie vorab zu bauen.
      3. *Weg zum Bildschirm:* „Direkt aufs Display“ unten. 4. *Laden:* Platte und Arbeitsspeicher ansehen (der Mac hat 24 GB und hatte beim Spielen 2,2 GB auf die Platte ausgelagert).

**Steam nach einem Epic- oder GOG-Spiel** (gefunden 24.12. 15:06 in den Messläufen):
- [x] Ein Epic- oder GOG-Spiel, das eine eigene Wine-Sitzung braucht (andere Bildschirme, Retina, msync, D3DMetal), beendet Steam. Das nächste Steam-Spiel wartete dann zehn
      Sekunden auf ein Steam, das gar nicht lief, und sagte „Steam ist beim Starten hängen geblieben“. Jetzt startet Steam sofort, mit den Einstellungen dieses Spiels
      („Steam isn't running: it starts first, for …“). Dieselbe Lücke hatten die Updates im Hintergrund: Sie hielten das beendete Steam für laufend und luden nichts.
      `SteamOnDemand.starts`, Reihe `SteamSwitchTest`.
- [ ] (ansehen) Live ansehen: ein Epic-Spiel mit eigener Sitzung, danach ein Steam-Spiel.

**Direkt aufs Display, für jedes Spiel** (Thomas 24.12.: „immer direkt … und nicht composited“, 01:03: für Windows- und Mac-Spiele, Anti-Cheat ausgenommen; Ziel seit dem 3.11.):
- [ ] **Plan: Direct in allen Spielen, ohne Schalter** (Thomas 24.12. 14:37). Gemessen am 24.12. auf dem M5 Pro, macOS 27.3, MacBook-Display.
      Gelesen von außen, siehe „Von außen lesbar“ darunter.

      | Weg | Heute | Was fehlt |
      |---|---|---|
      | D3DMetal (DirectX 12) | Direct, automatisch, eingespielt | am Fernseher gegenprüfen |
      | DXMT (DirectX 10/11), 8 Bit (sechs von acht gemessenen Spielen) | Direct | nichts |
      | DXMT, 10 Bit (REANIMAL, Dead Island 2) | Composited, Patch gezeigt | neuer Grafik-Baustein |
      | OpenGL (DirectX 9 und älter: Alan Wake, Dishonored, Batman) | Composited | ein Weg über Metal, nach 0.4.0 |
      | DXVK (nur Ausweg), 8 Bit (Sandrock) | Direct | nichts |
      | DXVK, 10 Bit (REANIMAL) | Composited | nach 0.4.0, betrifft fast niemanden |
      | Mac-Spiele mit Metal (Valheim) | Direct | nichts über dem Bild lassen |
      | Mac-Spiele mit OpenGL | vermutlich Composited, noch kein Spiel gemessen | nichts, siehe 4. |

      1. **DXMT:** Der Merge ist für Spieler nötig. Nur auf `main` veröffentlicht `graphics.yml` einen Baustein (dann `-21`, letzter ist `-20`, Spieler haben `-17`), in der
         Nacht darauf nimmt ihn PR 41 auf, Thomas signiert die Liste, danach bekommt ihn jede Nightforge ohne App-Update. PR 41 also erst mit `-21`
         signieren, dann reicht einmal. Auf Thomas' Mac geht es vorher: `scripts/build-dxmt-local.sh` baut in zwei Minuten (LGPL, bleibt auf dem Mac).
      2. **OpenGL:** Ein OpenGL-Fenster wird auf diesem Mac nie Direct. Eigene Probe, 13 Fassungen (deckend, Alpha, Retina, Größe, Ebene, mit Layer, x86_64 und
         arm64): immer Composited; dasselbe Fenster mit Metal sofort Direct. Einstellen lässt sich da nichts, das Bild muss über Metal hinaus. Zwei Wege, beide nach 0.4.0:
         a) DXVK auf KosmicKrisp, gebaut, aber am 4.11. mit Stopps und dunklen Rechtecken in Mafia II; senkt auch die CPU-Last. Zuerst neu testen.
         b) Wines fertiges OpenGL-Bild in ein Metal-Bild kopieren (`winemac.drv`, LGPL). Kleiner, bringt aber nur Direct, keine Entlastung.
      3. **DXVK:** nimmt bei 10 Bit das erste angebotene Format, und das hat Rot zuerst (`d3d11_swapchain.cpp`, 1.10.3 Zeile 598). Nightforges Vulkan-Layer könnte es
         weglassen, lädt unter winecx aber nicht; es bliebe ein eigenes MoltenVK. Lohnt erst, wenn ein Spiel DXVK wirklich braucht.
      4. **Mac-Spiele:** Nightforge hat keinen Code darin und ändert nichts am Bildformat oder an OpenGL. Es kann nur Platz machen: Vollbild, nichts darüber,
         Fragen von macOS vor dem Spiel. Valheim ist so Direct, trotz Apples Leistungsanzeige; steht etwas darüber (Frage von macOS, Mitteilung), kurz nicht.
         Zeichnet eine Mac-Fassung mit OpenGL und die Windows-Fassung liefe auf DXMT, wäre nur die Windows-Fassung Direct. Offen, ob Smart Start das je nutzen soll.
      5. **Anti-Cheat (hergeleitet, nicht gemessen):** Nightforge ändert im Spiel nichts. 8 Bit ist von selbst Direct, 10 Bit auf D3DMetal bleibt Composited. Auf DXMT
         wird 10 Bit mit dem neuen Baustein auch dort Direct, weil DXMT das Bild dann selbst so abgibt.
- [x] **Von außen lesbar, für jedes Spiel** (24.12. 15:20–15:36): macOS führt im Grafiktreiber die Rechenzeit je Programm (`ioreg`, `AGXAccelerator`, `AppUsage`). Ist ein Spiel
      Direct, braucht der WindowServer 0,0 ms je Sekunde, sonst 19 bis 83. Geeicht an Hydroneer mit und ohne Blau zuerst (0,0 gegen 42–44); Valheim 0,0,
      Dishonored 16–28, Batman 11–83, Alan Wake 67–83. Kein Code im Spiel, kein privater Aufruf, keine besonderen Rechte; geht auch bei OpenGL, Mac-Spielen und Anti-Cheat.
      **Nur mit einem Bildschirm eindeutig:** Der Wert gilt für alle zusammen, Fenster auf einem zweiten zählen mit (24.12. 17:10). 0,0 heißt sicher Direct, mehr heißt dann nichts.
      Die Namen im Treiber sagt Apple nicht zu, fehlen sie, heißt es „unbekannt“. Im Bildschirmtreiber selbst steht kein Zeichen. Skript `ws-gpu.py` im Notizordner.
- [ ] (später) Diese Messung in den Spieletest nehmen (`GameTestMeasure`), damit jede Runde Direct oder Composited je Spiel nennt. Nach 0.4.0.
- [x] (behoben, siehe Regel für D3DMetal; Guardians und Control seitdem nicht gestartet) God of War, Hogwarts, Guardians und Control zeigen auf D3DMetal „Composited“. Bei God of War am 24.12. war es weder die Größe (1920×1080 auf
      1920×1080) noch der Vorhang (seit 00:57:25 unten) noch das Menü (nicht offen).
- [x] **Gegenprobe am Fernseher, 24.12. 01:53–01:58 (5bf7aaa0):** Sandrock (DXMT, 8 Bit, BGRA8) ist Direct, God of War (D3DMetal, 10 Bit, RGB10A2)
      `composited` (`0xffff00120017` mit Chrome vorn, `0x900070017` mit dem Spiel vorn). Sonst ist alles gleich: 1920×1080, zwei Bildschirme, HDR aus, Wines Fensterbild und Rahmenfarbe leer. Damit scheiden der
      Fernseher, der zweite Bildschirm und Nightforges eigenes Fenster darüber aus. Für God of War widerlegt ist auch der frühere Hauptverdacht aus mtld3d
      (#1123, #1150: Wines Fensterbild). Das Leeren (`direct.clear`) wirkt, half hier aber nicht.
- [x] **Ursache gefunden, 24.12. 09:42: das Bildformat.** macOS zeigt ein 10-Bit-Bild nur mit Blau zuerst (BGR10A2) direkt an. D3DMetal und DXMT geben
      es mit Rot zuerst ab (RGB10A2), das geht immer durch den Compositor. Der Farbraum spielt keine Rolle, der Versuch damit ist wieder ausgebaut.
      Gemessen auf dem M5 Pro mit macOS 27.3; am Fernseher fehlt die Gegenprobe.
      **Runde am MacBook-Display, 14 Spiele, was Composited war, ohne und mit:**
      - D3DMetal, 10 Bit, mit Blau zuerst Direct, fünf von fünf: God of War, Hogwarts Legacy, Black Myth Wukong, Deliver Us Mars, Hydroneer. Apples Anzeige sagt bei
        God of War und Hogwarts dasselbe. Farben bei God of War und Hydroneer Bild gegen Bild verglichen: gleich.
      - DXMT, 10 Bit, weiter Composited: REANIMAL und Dead Island 2. Der Versuch griff nur bei D3DMetal (nächster Punkt).
      - 8 Bit, ohnehin Direct: Just Cause 4, MGS V, OxyRail, Gunman Contracts, dazu nachts Sandrock und Kingdom Come.
      - Kein Metal-Bild, also nicht lesbar: Alan Wake, Dishonored, Batman (wined3d, OpenGL).
- [x] **Regel ohne Schalter für D3DMetal** (`nightforge_blue_first`, `wrapper/game-window.m`): beginnt, sobald D3DMetal geladen ist, und setzt nur die öffentliche
      Eigenschaft `pixelFormat` des Bildes. Nie bei Anti-Cheat (`PlayPermit`). Weg zurück, falls ein Spiel falsche Farben zeigt: `direct.blueFirst` auf false.
- [ ] (Release) **Dieselbe Änderung in DXMT** (`engine/patches/dxmt-0.80-direct-10bit.patch`, eine Zeile): kommt mit dem nächsten Grafik-Baustein nach dem Merge auf `main`.
      Am 24.12. um 10:36 vorab gezeigt, mit fünf geänderten Bytes in einer Kopie der `d3d11.dll`: REANIMAL und Dead Island 2 durchgehend Direct, Farben
      richtig. Der alte Stand liegt wieder im Prefix. Nach dem Bau des Bausteins beide noch einmal starten.
- [ ] (später) Dead Island 2 zeigt im Vorspannvideo unten einen dünnen grünen Strich, mit und ohne die Änderung (gesehen 24.12. auf zwei Bildern). Kosmetisch.
- [x] **Leistung mit und ohne Direct, 24.12. 11:03–12:18** (MacBook-Display, 120 Hz, 1512×982, Titelbild; je Spiel ohne, mit, mit, ohne; gemessen die zweite
      Minute, in der kein Spiel mehr Shader baute; Skript `leistung.sh` im Notizordner):

      | Spiel, Grenze | | FPS | Bilder über 25 ms je Minute | 99,9 % | Leistung des Macs |
      |---|---|---|---|---|---|
      | God of War, 60 | Composited | 60,0 / 60,0 | 149 / 108 | 25 / 25 ms | 54,9 / 56,3 W |
      | | Direct | 60,0 / 60,0 | 1 / 2 | 21 / 21 ms | 48,5 / 51,3 W |
      | God of War, ohne | Composited | 83,2 / 83,3 | 0 / 0 | 17 / 21 ms | 79,1 / 74,4 W |
      | | Direct | 84,9 / 84,8 | 0 / 0 | 14 / 14 ms | 82,1 / 76,8 W |
      | Hogwarts, 60 | Composited | 60,0 / 60,0 | 1 / 0 | 21 / 21 ms | 38,3 / 31,1 W |
      | | Direct | 60,0 / 60,0 | 6 / 0 | 25 / 17 ms | 33,5 / 34,2 W |
      | Hogwarts, ohne | Composited | 118,8 / 118,3 | 0 / 1 | 17 / 17 ms | 73,0 / 60,6 W |
      | | Direct | 119,9 / 119,9 | 2 / 1 | 8 / 8 ms | 72,6 / 71,9 W |

      Direct bringt vor allem Gleichmaß: In God of War mit 60er Grenze stand vorher gut jedes dreißigste Bild 25 statt 16,7 ms, jetzt fast keines mehr, bei rund
      10 % weniger Strom. Ohne Grenze sind es 2 % mehr Bilder. Hogwarts erreicht ohne Grenze so oder so die 120 Hz des Displays; bei 60 ist kein Unterschied zu
      sehen. Wukong rechnet ohne Grenze in allen vier Läufen 270 bis 288 Bilder je Sekunde; was davon gezeigt wird (190 bis 287), sagt über 120 Hz nichts.
      „GPU je Bild“ aus `gameTest.playFrames` taugt dafür nicht (in Hogwarts zählt Warten mit, unter Metal 4 fehlt es ganz). Ein Titelbild ist keine Spielszene.
- [ ] **60 Bilder fest in God of War ohne jedes Limit, am Fernseher** („Am schnellsten“, `FrameRateLimit=0`, `Vsync=Off`): Composited allein hält den Takt nicht,
      auf dem MacBook-Display lief God of War damit am 24.12. mit 83 Bildern. Am Fernseher noch einmal mit `gameTest.playFrames` messen, jetzt Direct.
- [x] Die Zeile `[nightforge-display]` (Schalter heute `gameTest.directLook`) kommt jetzt bei jeder Änderung, auch bei Vordergrund, Fensterebene und Fenstern darüber, und nennt
      Farbraum, Vsync, Zahl der Bilder und Skalierung. Erlaubnis je Start (`PlayPermit`), nie bei Anti-Cheat.
- [x] **Vorher-Messung, 24.12. 02:19–02:32 (5bf7aaa0), sechs Spiele:** God of War, Hogwarts und Wukong (D3DMetal) und REANIMAL (DXMT) sind Composited, Sandrock und
      Kingdom Come (DXMT) Direct. Die vier haben alle Bildformat 90 (RGB10A2, 10 Bit), die zwei anderen Format 80 (BGRA8). Sonst trennt nichts die Gruppen:
      Fensterebene 26 und `framecolour` haben beide, `wineimage` 1 hat auch Kingdom Come, `fbonly` 0 hat auch REANIMAL. Hogwarts lief auf dem MacBook-Display
      und ist dort ebenso Composited, der Fernseher ist es also nicht.
      Bildzeiten ab Hogwarts sind auf Akku entstanden (Netzteil fiel um 02:22 aus) und taugen nicht zum Vergleich.
- [ ] **Testrunde über alle Spiele, eine Nacht am Fernseher mit stabilem Strom** (Thomas 24.12. 02:44 verschoben, „ein anderes Mal“): alles in einer Nacht, damit
      Fernseher und Receiver nur einmal laufen. 1. und 2. sind am 24.12. am MacBook-Display gelaufen (oben); am Fernseher fehlen God of War mit der
      neuen Regel und Mafia II, Valheim, Tomb Raider, Dying Light. 3. MacBook-Display aus, mit hartem Ende. 4. Menü im Spiel, Leistungsanzeige, Fokus und
      Lesbarkeit als Bildschirmfotos. Vorher prüfen: Netzteil hält eine Stunde unter Last.
- [x] `displayCompositingInternalStatus` läuft bei keinem normalen Start. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): Das Ablesen von außen reicht
  („Von außen lesbar“ oben). Der Aufruf steckt nur noch im Testbau hinter `gameTest.directLook` (aus); ein Release hat weder Schalter noch Aufruf
  (`tests/test_release_switches.py`).
- [ ] (ansehen) **Mac-Spiele, gemessen 24.12.:** Valheim Direct (Apples Anzeige und WindowServer 0,0 ms). Dying Light kam nicht zum Bild: Das Spiel fragte bei beiden Starts „Only AMD Radeon GPUs are
      supported. Graphical issues might occur otherwise.“, OK drückt der Spieler; dabei sind Dock und Menüleiste zu sehen (bekannt, der Vorhang liegt unter der Frage).
      Tomb Raider überspringt der Spieletest, weil der erste Start Spielstände übertragen würde. Beide mit Thomas.
- [ ] (Thomas) **Valheim löst eine Frage von macOS aus** („nach Geräten in lokalen Netzwerken suchen?“), mitten über dem Bild. Thomas beantwortet sie einmal, danach kommt sie nicht wieder.
- [x] Nichts von Nightforge darf im Spiel stehen bleiben. Im Code nachgesehen (24.12.): Menü, Hinweiszeilen und das unsichtbare Zeigerfenster verlassen die
      Fensterreihe (`orderOut`), der Vorhang liegt danach unter dem Spiel, direkt über den Schreibtischsymbolen. Nachmessen in der Direct-Runde.

**Spielbild auf dem falschen Bildschirm** (Thomas 24.12. 00:56, Hogwarts, Fernseher und offener Deckel):
- Der Fernseher war Hauptbildschirm und Wines erster (`macdrv_get_adapters` tauscht ihn nach vorn), das Spiel öffnete dort. Nach dem Laden seiner
      Einstellungen wechselte es selbst aufs MacBook, das links vom Fernseher liegt (−1512, 0). In `GameUserSettings.ini` stehen `ResolutionSizeX=1512`,
      `FullscreenMode=1`, `WindowPosX=-1` und ein eigenes `MonitorIdx=0`. Welches davon den Wechsel auslöst, ist offen.
- [x] Nightforge passte die gemerkte Größe hier nicht an: `GameResolution.unrealSettings` suchte nur `…-Shipping.exe`, das Programm heißt `HogwartsLegacy.exe`.
      Behoben (24.12.): Neben Unreals `Engine/Binaries` zählt jedes Programm unter `Binaries/Win64`, wie schon bei der Treiberwarnung. Am Fernseher ansehen:
      Im `wine.log` steht beim Start „Full screen GameUserSettings.ini: 1920×1080“.
- [ ] (ansehen) **Eingespielt am 24.12. 01:51, nicht live gesehen (`wrapper/one-screen.c`, `OneScreen`):** Im Konsolenmodus sieht Wine nur den Hauptbildschirm, also den mit
      Nightforge. Eine Sitzung, die beide sah, gilt als veraltet und beginnt beim nächsten Spiel neu. Schalter zurück: `console.oneScreen` auf false.
      Bei Anti-Cheat ändert sich im Spiel nichts. D3DMetal fragt `NSScreen`, das noch prüfen.
- [ ] (später) **Eingespielt am 24.12. 01:51, ausgeschaltet (`MacScreen`):** Im Konsolenmodus mit externem Bildschirm geht das MacBook-Display beim Spielen aus. Es kommt
  nach dem Spiel zurück, beim Beenden, sofort beim Abziehen des Fernsehers, und nach einem Absturz durch macOS (`forAppOnly`). Der Aufruf dafür ist nicht öffentlich.
  Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): In 0.4.0 bleibt es aus (`console.macScreenOff`). An kommt es in 0.4.x, sobald die Rückkehr nach einem
  harten Ende gezeigt ist.

**God of War Ragnarök, Stand 23.12. 23:00:** Mit `SteamDeck=1` (845fe790) ist Sonys Fehler weg, das Spiel zeichnet mit 60 Bildern pro Sekunde. Dafür
verlangt es einmal die Verknüpfung von Steam und PlayStation im Browser und zeigt nach Berichten immer Xbox-Zeichen (Proton-Eintrag 8107).
- [x] Das Pad steuert das Spiel einwandfrei, es läuft stabil (Thomas 23:18). Der Vorspann war schon Spielgrafik, kein Video. Vorhersage d3dmetal
      war richtig (`tests/StartGuessTest/fixtures/blind.json`).
- [ ] (Thomas) **Ⓑ/○ ohne Wirkung am Anfang** (Thomas 23:20, danach Tod und Kontrollpunkt). Vermutlich ein Fehler des Spiels: In Steams Forum hängen Spieler an
      Freyas Verfolgung des Schlittens, sie packt Kratos, ○ tut nichts, auch auf Windows (Diskussion 632295902087753662). Einem half eine Grenze
      für die Bildrate **in den Einstellungen des Spiels** (dort steht `FrameRateLimit=0`; unsere 60 kommt von außen, das Spiel weiß davon nichts), ein anderer rät,
      die Belegung auf Standard zu setzen. Im Protokoll steht kein Tastendruck, Nightforge zeichnet keine auf; ein Overlay oder eine Sperre war nicht offen.
      Gegenprobe: Geht ○ an anderer Stelle (Menü zurück, Truhe öffnen), liegt es nicht am Weg der Tasten.
- [ ] (später) Hilft die Grenze im Spiel, setzt Nightforge sie dort künftig mit (`FrameRateLimit` in der `settings.ini`), solange der Spieler nichts gewählt hat.
      Der Eintrag setzt es seit dem Audit vom 27.12. nicht: Einmal geschrieben bliebe das Limit des ersten Starts stehen, etwa 30 auf Akku. Es müsste bei jedem Start nachgezogen werden, solange der Spieler nichts gewählt hat.
- [ ] (später) **PlayStation-Zeichen:** Das Spiel sieht einen Xbox-Controller, weil Nightforge jeden Controller so an Windows-Spiele gibt (winebus-Patch mit 045E:028E,
      `DisableHidraw=1`), nicht wegen Steam Input. Echte Zeichen verlangen hier zweierlei: den DualSense unverändert im Prefix und Sonys `libScePad.dll`,
      die nur mit Sonys Laufzeit kommt (sucht nach Wine, siehe unten). Einen Schalter im Spiel gibt es nach den Berichten nicht. Siehe „DualSense als PlayStation-Pad“.
- [ ] (ansehen) **Kästchen im Hintergrund bei hellen Lichtquellen** (Thomas 23:16). Weg: D3DMetal 3.0, 1080p, 60 FPS, MetalFX aus, kein Upscaler (`SMS_TAA`,
      Native). In der `settings.ini` des Spiels steht aber **alles auf „Low“**, auch Licht, Atmosphäre und Texturen. Vermutung: `SteamDeck=1` lässt
      das Spiel mit der Voreinstellung für das Steam Deck beginnen, und die groben Stufen für Nebel und Licht sieht man als Kästchen. Probe ohne Bau:
      im Spiel die Voreinstellung auf „High“ stellen und dieselbe Stelle ansehen. Bleiben sie, D3DMetal prüfen (Tiefengrenzen fehlen dort laut einem
      Bericht in Apples Forum, Thread 820469; dann D3DMetal 4 dagegenhalten).
- [x] **30 Bilder nach dem Neustart um 23:40 (Nightforges eigene Regel):** `FramePacing` nahm das untere Viertel der Minuten. Vier
      Minuten „Hoch/Nativ“ mit 40 Bildern genügten, und an 60 Hz ist die nächste gerade Stufe die Hälfte. Neu: Wo es auf die Hälfte ginge,
      muss das Spiel das Limit die meiste Zeit verfehlen (`LaunchHealthTest` mit den Zahlen dieses Abends).
- [x] **Absturzmelder unter „Programm“** (`crs-handler`, `crs-uploader`): fallen aus der Liste (`GameAnalysis.programs(near:)`).
- [ ] (ansehen) Ein Spiel, das an 60 Hz dauernd 40 bis 55 Bilder schafft, bleibt bei ruhigen 30. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): keine
  Option, aber das Spiel sagt es. Gebaut am 25.12.: In den Spieloptionen steht unter „FPS-Limit“ dann „60 FPS hält das Spiel auf diesem Mac nicht. Mit 30 FPS läuft es
  gleichmäßig.“ (`FramePacing.heldBelow`).
- [ ] (später) **Leistung (23.12., aus `wine.log`):** „Niedrig“ hält 60. „Hoch“ mit FSR 3 „Nativ“ 39 bis 42 Bilder, mit „Qualität“ 55: Die Grafik bremst.
      Zu messen: „Ausgewogen“, dann MetalFX (`D3DM_ENABLE_METALFX`, das Spiel bringt `nvngx_dlss.dll` mit) gegen FSR 3 bei gleicher Stufe.
      Sieht man DLSS über MetalFX arbeiten, bekommt das Profil `dlss: true`.
- [x] Shader: D3DMetals Cache (`C/d3dm/GoWR.exe`, 1,9 GB) bleibt über Neustarts und wächst weiter. Die Hänger von 0,2 bis 5,3 s kamen mit dem Wechsel auf
      „Hoch“ um 23:26, nach dem nächsten Start keine über 0,05 s.
- [x] Ruckeln bei flackerndem Licht in einer Zwischensequenz (23:53): 30 Bilder durch Nightforges Limit, dazu ein Abstand von 52 ms in der Minute, in der D3DMetal
      neue Shader schrieb (23:53:34). Mit Limit 60 noch einmal ansehen.
- [x] Nach einem macOS-Update verwirft D3DMetal den Cache. Der Ladebildschirm sagte dazu nichts, weil Nightforge nur nachsah, ob ein Cache da ist. Jetzt liest es
      die macOS-Version darin (`D3DMetalCaches.kept`, 24.12.) und zeigt die Zeile zu den Shadern auch beim ersten Start nach dem Update. Belegt an echten
      Caches: einige nennen 27.2.1, der Mac hat 27.3.
- [ ] (Thomas) Entscheidung für Thomas: Sonys Laufzeit richtig installieren (dann ist die Anmeldung laut Sony freiwillig). Ihr Installer sucht nach Wine und
      bricht dort nach Berichten ab. Nicht ohne sein Ja. Ein vorgetäuschtes PlayStation-Konto (PsPcSdkEmulator) kommt nicht in Nightforge.

**DualSense als PlayStation-Pad** (Wunsch Thomas 23.12.: PS5-Zeichen in Spielen, die sie kennen):
- [ ] (später) Heute bekommt jedes Windows-Spiel einen Xbox-360-Controller. Das macht die Tasten überall verlässlich (Unity blieb mit Sonys Kennung stumm), kostet aber
      die Zeichen, Trigger-Effekte und das Touchpad.
- [ ] (später) Zu klären: je Spiel umschalten statt für alle; welche Spiele den DualSense selbst lesen (Steamworks-Angabe, `libScePad`, eigenes HID, SDL); ob das
      über Bluetooth geht (macOS hält ihn dort im erweiterten Modus 0x31, Berichte aus Steams Forum nennen nur Kabel); keine doppelten Eingaben, wenn beide Wege da sind.
- [ ] (später) Größe: eigenes Stück nach 0.4.0, braucht einen neuen `winebus` und Tests je Spiel. In 0.4.0 bleibt der Xbox-Weg. Nur für Spiele, deren Dateien es
      zeigen: It Takes Two und Dead Island 2 bringen `libScePad.dll` selbst mit (24.12.).
- [x] Entschieden am 24.12.: God of War bleibt bei den Xbox-Zeichen. God of War bleibt dabei außen vor: `SteamDeck=1` erzwingt nach einem Bericht (Proton 8107) die Xbox-Zeichen, und Sonys Installer sucht gezielt nach Wine
      und legt eine Manipulationssperre an (nur gelesen). Vorschlag an Thomas 24.12.: so lassen.
- [ ] (später) Steams Meldung beim Verbinden (Befund Thomas 24.12. 00:10): Unten rechts steht „Xbox 360“, obwohl ein DualSense verbunden wird. Vermutlich das
      Windows-Steam, denn es bekommt wie die Spiele die Kennung aus `winebus-winecx-xbox360-ids.patch`; nicht nachgeprüft, das Steam für den Mac war auch
      offen. Offen: Kann Nightforge nur diese Meldung weglassen? Eine Einstellung in Steam ändert Nightforge nur mit Thomas' Ja. Nach 0.4.0.

**Leistungsanzeige sofort im Spiel** (Thomas zum zweiten Mal, zuerst 13.12.):
- [x] *(überholt, 24.12.)* Metal lädt Apples Anzeige nur, wenn das Spiel sein Gerät anlegt. Ein- und ausblenden geht danach jederzeit, aber nur im Prozess des
      Spiels (`developerHUDProperties` der Metal-Ebene). Nightforges eigene Bibliothek läuft dort schon (`hide-steam-dock.dylib`). Plan: Sie lässt die
      Anzeige beim Start versteckt laden und schaltet sie auf Zuruf, gleich für DXMT, D3DMetal und DXVK. Vorher messen, was die versteckte
      Anzeige kostet. Gemessen am 23.12. (Probe unter Rosetta, 60 Bilder): rund 0,5 ms Rechenzeit je Bild mehr, versteckt so viel wie sichtbar,
      die Grafik spürt nichts. Geladen wird sie auf allen drei Wegen (Variable, Vorgabe, Argument); ob das Umschalten sichtbar wirkt, zeigte die Probe
      noch nicht. Nie bei Spielen mit Anti-Cheat. Geht es nicht, zeichnet Nightforge selbst eine schmale Zeile mit Bildern pro Sekunde.
- [ ] (ansehen) **Eingespielt am 24.12. 01:51, nicht live gesehen** (Thomas fragte am 24.12. um 00:56 zum dritten Mal, der Weg ist abgesprochen): War
      Apples Anzeige beim Start an, schaltet sie sofort um, auf D3DMetal, DXMT und DXVK. War sie aus, kommt sofort eine schmale Zeile mit Bildern pro
      Sekunde, Apples Anzeige ab dem nächsten Start; geladen wird nichts im Voraus, das kostete auch versteckt. Solange die Zeile steht, ist das Bild
      nicht „Direct“. Nie bei Anti-Cheat. Erledigt erst, wenn es in einem laufenden Spiel ging. Danach `dxmt-0.80-hud-toggle.patch` herausnehmen.
      Am 26.12. auf D3DMetal mit einem kleinen Testfenster gezeigt (eingespielte Engine, kein Spiel): Mit Apples Anzeige gestartet, geht sie in derselben Sekunde weg und wieder an.
      Ohne sie gestartet, kommt und geht Nightforges Zeile ebenso. Sichtbar wird es erst, wenn das Spiel weiterläuft: Hinter dem offenen Menü steht es, und die Karte sagte das nicht. Am
      24.12. um 16:39 schaltete Thomas in God of War um, sah nichts und beendete das Spiel, vermutlich darum. Gebaut am 26.12. (Heinzel): Bei angehaltenem Spiel steht nach dem Umschalten
      „Zeigt sich, sobald du weiterspielst.“ da, beim Ausschalten „Verschwindet, sobald du weiterspielst.“ Kommt mit den Funden der Fernsehrunde. Dort steht die Anzeige jetzt bei God of War.

## Audit der Anzeigen (Thomas 23.12.: „einen kompletten audit … um solche kleine fehler zu finden“, `claude/ein-aus-04`)

Die App Seite für Seite gegen Platte, Steams Log und Code gehalten. Behoben: Download-Tempo, Menge und Restzeit aus Steams eigenem Log
(`SteamLogProgress`), bei Epic und GOG nach geladenen Bytes statt Aufgaben; Speicher zählt einen laufenden Download mit dem, was schon da
ist (`Game.takesNow`), und Epic-Spiele nach einem Update mit ihrem Ordner statt der Größe des Updates (Hogwarts Legacy: 0 statt 77 GB);
„Weiterspielen“ steht nicht mehr unter einem Download; „Läuft super“ gilt ab dem Öffnen, nicht erst nach einem Blick auf die Spielseite
(`readAhead`); „Download“ statt „Herunterladen“ neben einer Größe; Tastenhilfe nennt „Ein/Aus“; „0 GB frei“ statt „– frei“.
- [ ] (ansehen) Live nach dem Einspielen: Speicher-Tab, Schilder in der Bibliothek kurz nach dem Start, Startseite während eines Downloads.

**Zweiter Teil (23.12., `claude/audit-rest-04-fa3b42`), ohne laufendes Programm geprüft:**
- **Update-Liste:** Größe und Prozent meinen jetzt dasselbe, das ganze Update (`Game.updateSize`), auch wenn Nightforge mittendrin öffnet.
  „Kein Platz“ nennt nie mehr zwei Zahlen, die sich widersprechen (`PlayerUpdateText.noRoom`). Während ein Spiel umzieht, steht der wahre Grund da
  (`Wait.move`). „Spielen“ aus Dock oder Mitteilung sagt, dass zuerst das Update kommt.
- **Schnellmenü:** folgt dem großen Knopf (`GameMenu.State.busy`), bietet „Weiter laden“, wenn Steam aus Platzmangel hielt, lange Zeilen
  brechen um. Fund daneben: Die Hinweisleiste zeigte beim Umzug eines Spiels ungefragt Meldungen (`heldByMove` fragt jetzt still).
- **Menü im Spiel:** Ⓑ und „Abbrechen“ in „Beenden?“ führen bei „Startet nicht?“ zurück statt in ein leeres Feld; „angehalten“ nur, wenn etwas
  angehalten ist; die Download-Karte zählt weiter und nennt „Pausiert“, „zu wenig Platz“ oder „Steht“; am Fernseher war „Zu Nightforge“ und
  „Spiel beenden“ abgeschnitten; wo sie nicht nebeneinander passen, stehen die Knöpfe untereinander (`OverlayPair`).
- **Texte:** Prozent „38%“ auf Englisch, „38 %“ auf Deutsch (`Format.percent`); zwei Meldungen nannten den Reiter „Stores“, den es nicht mehr gibt;
  Einzahl bei 1 Spiel, 1 Bild, 1 auf GeForce Now; ein Name je Sache (Problembericht, Konto, Sofa, „Try Again“, „Nightforges Menü“ statt „Overlay“).
- **Größerer Text:** `tests/MenuTextTest` zeichnet Menü im Spiel, Schnellmenü und Update-Liste in allen Stufen auf Deutsch und Englisch und misst,
  ob die Wörter in ihre Knöpfe passen.
- **Menü im Spiel, Feinschliff (23.12., Thomas: „das konsolenmenü bitte auch überprüfen und perfektionieren“):** Am Fernseher war die Karte
  „Bildschirmfoto“ an den Knöpfen abgeschnitten. Jetzt passen alle Karten in jeder Textgröße, und was darüber hinausgeht (ein Download), läuft
  weich aus. Kein Wert steht mehr doppelt: „Grafik“ zeigt nur die zwei Felder, bei eigenen Werten nur, wo sie eingestellt sind;
  „Leistungsanzeige“ ist eine Zeile mit Schalter. Vor den Akkus steht ein Controller, ab drei Controllern ohne Prozent. „Beenden?“ nennt Ⓐ und Ⓑ.
  Mit „Größerer Text“ wird das Blatt am Fernseher breiter. Im Konsolenmodus bietet das Schnellmenü nichts mehr an, was im Finder endet.
- [ ] (ansehen) Live: L3+R3 am Fernseher (alle Karten mit dem Pad erreichbar), Download-Karte während eines Downloads, bei „Startet nicht?“
  „Spiel beenden“ und dann Ⓑ, Schnellmenü während eines Starts, Update-Liste während eines echten Steam-Updates.

**Einstellungen neu geordnet (23.12., Thomas: „ja zu den einstellungen“):** kürzere Texte, Gruppen „Spiele“, „Nightforge“,
„Konsolenmodus“, „Grafik“, „Beim Spielen“, „Mac“; „Schön & flüssig“ heißt „Bild automatisch optimieren“; „Beim Anmelden
öffnen“ steht unter Allgemein; „Nach Updates suchen“ unter „Über Nightforge“; „Nightforge neu starten“ nur noch hinter
Ein/Aus und im Menü.
- [ ] (ansehen) Live ansehen: alle vier Reiter, mit Pad durch jede Zeile, „Nach Updates suchen“ mit und ohne Netz.
- [ ] (Release) Mit 0.4: Bildschirmfotos der Einstellungen auf Seite und README neu, dort auch „Nightforge neu starten“ berichtigen.

## Ein/Aus-Menü (Thomas 23.12.: „ein schöneres menü für diese punkte“, Wahl A, `claude/ein-aus-04`)

Statt „Launcher 4/4“ sitzt neben der Uhr ein Power-Knopf; das Blatt steht in der Mitte (`PowerMenu.swift` Regeln, `PowerViews.swift` Ansicht).
Live-Prüfung: `docs/LIVETEST-0.4.md`, A4.
- [ ] (später) Mac neu starten und ausschalten (Erlaubnis „Automation“, Satz in der Info.plist), langer Druck auf Home oder Guide.
- [x] „Mac schlafen legen“ wirkt sofort, ohne Nachfrage (Thomas 23.12.: „Ja, sofort“). Neu starten und Beenden fragen weiter.

## Gekauftes Spiel sofort in der Bibliothek (Thomas 23.12.: „muss immer sofort auftauchen egale von welchem store“, `claude/kauf-sofort-04`)

God of War Ragnarök, 23.12. 18:36 im Browser bei Steam gekauft, fehlte. Steam erlaubt eine Anmeldung je Konto: Steam für Mac hatte das
Windows-Steam um 18:33 abgemeldet („Session Replaced“), und nur dessen Lizenzliste las Nightforge. Epic und GOG wurden höchstens alle
15 Minuten gefragt. Jetzt zählt, was eines der beiden Steams kennt (`SteamCatalog.library`), Steams Dateien werden im Vordergrund alle 2 s,
nach drei Minuten alle 10 s angesehen, Epic und GOG bei jeder Rückkehr aus einem Browser gefragt, dann nach 15 und 45 s, sonst alle
5 Minuten (`PurchaseWatch`). An den echten Daten von 18:36 gezeigt: genau dieses Spiel kommt dazu.
- [ ] (ansehen) Live: nach dem Einspielen etwas Kostenloses im Browser holen (je Steam, Epic, GOG) und zurückwechseln. Es steht nach wenigen Sekunden da.
- [ ] (ansehen) Live: ein Spiel laden, das nur Steam für Mac als gekauft kennt. Das Windows-Steam meldet sich dafür neu an.
- Battle.net sagt ohne Web-Anmeldung niemandem, was gekauft ist (`BattleNetLibrary`). Dort erscheint ein Spiel weiter erst, wenn es installiert wird.

## Selbsttest der Grafikwege ohne Spiel (Thomas 23.12.: „nf soll so smart wie möglich sein“, `claude/selbsttest-04`)

Plan, Messwerte und Grenzen: `docs/ENTWURF-SELBSTTEST.md`. Programm `wrapper/way-check.c`, Ablauf `WayCheck.swift`, Reihe `WayCheckTest`.
Fertig: Start, Bild, sechs Shader-Szenen und Sperren für DXMT, D3DMetal und DXVK; ein Weg, der zweimal scheitert, steht bei nie gestarteten Spielen hinten.
- [x] Live 23.12. 19:44 (0ac85827, neben einem Download): „Way check without a game: dxmt fine, d3dmetal fine, dxvk fine, 5.6 s“.
- [ ] (ansehen) Live: „Spielen“ mitten in der Prüfung startet das Spiel ohne Verzögerung.
- [ ] (später) **Ein bewiesener Weg, den die Prüfung nach einem macOS-Update kaputt findet.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): Nightforge
  weicht selbst aus, der alte Weg bleibt als Rückweg. Kommt mit dem Ausbau der Prüfung in 0.4.1: Es greift in den Start jedes bewährten Spiels ein, und ein falscher
  Befund nähme einem laufenden Spiel seinen Weg. Bis dahin wechselt das Spiel nach dem ersten Fehlstart wie bisher. Anfang: `LaunchHealth.startWays` (`avoid`).
- [ ] (später) 0.4.1: Prüfung ohne Steam-Start (nur Epic oder GOG) und Ton als stiller Lauf, gebaut auf `claude/selbsttest-041-04`. Vor dem Merge fehlt
  ein Lauf unter Wine, die Befehle stehen dort in `docs/ENTWURF-SELBSTTEST.md`, Abschnitte 6 und 7.
- [ ] (Thomas) 0.4.1, entscheiden: Shader Model 6 braucht Microsofts `dxc` (Abschnitt 8 im Entwurf auf demselben Zweig).
- [ ] (später) **Tessellation: DXMT 0.80 zeichnet nichts, D3DMetal 3.0 stürzt ab, DXVK zeichnet richtig** (Fund des Selbsttests, 23.12., Abschnitt 5 im
  Entwurf). **DXMT 0.81 zeichnet sie richtig**, gemessen 23.12. 18:31 mit 0.80 aus demselben Bau als Gegenprobe. Alle acht Patches passen auf 0.81,
  `dxmt-0.80-metalfx-config.patch` in der Fassung von `claude/dxmt-081-test`. Offen: Spiele auf 0.81 testen (`scripts/build-dxmt-local.sh`),
  dann Thomas' Ja zum Wechsel, denn ab 0.81 ist DXMT LGPL statt MIT. D3DMetal stürzt weiter ab. Zweig `claude/dxmt-081-04`, mit allen acht
  Patches gebaut am 23.12. 19:42 (64 und 32 Bit); Bild, Shader-Szenen samt Tessellation und Sperren in Ordnung (64 Bit gemessen).
- [ ] (Release) Vor dem Release: nach dem Merge auf `main` den Bot-PR `bot/way-check` (`way-check.yml`) ansehen und mergen. Ohne `wrapper/way-check.exe`
  mit passender SHA-256 bricht der Release-Bau ab.
- [x] `pad-answer.yml` schlug seine erste Datei nie vor: `git diff --quiet` sieht eine neue Datei nicht, deshalb fehlt `pad-answer.exe` seit 0.3.3.
  Behoben am 24.12. wie in `way-check.yml`, mit Test.
- [ ] (Release) Vor dem Release: nach dem Merge auf `main` auch den Bot-PR `bot/pad-answer` ansehen und mergen.

## „Aktualisieren“ lädt nur (Befund Thomas 21.12. 02:23, `claude/befunde-1221-04`)

Ein Druck auf „Aktualisieren“ zeigte sofort den Startbildschirm; ein Update ohne Spielstart gab es nicht. Jetzt lädt der Knopf nur
(`PlayerUpdates.swift` Regeln und Ablauf, `PlayerUpdatesModel.swift` Anschluss): kein Vorhang, kein Start, der Knopf zeigt „Wird
aktualisiert · 38 %“ und danach „Spielen“. Noch einmal drücken heißt „startet danach“, wieder drücken nimmt es zurück. „Spielen“ aus dem
Dock, einer Mitteilung, dem Schnellmenü oder dem eigenen Programm des Spiels lädt ohne Vorhang und startet danach. Ein Update je Store
zugleich, Steam neben Epic und GOG; ein Hintergrund-Update desselben Spiels wird übernommen (`BackgroundUpdater.handOver`).
Steam (Windows, eigener Prefix): vor dem nächsten Steam-Start bekommt genau dieses Manifest `AutoUpdateBehavior 2`, ein künftiger Termin
wird „0“, eine Pause (512) und das letzte Ergebnis gehen weg (`SteamUpdateWishes`); dafür startet Steam neu, aber nie unter einem Spiel,
einem anderen Download, einem Umzug, einem Spielstand auf dem Weg in die Cloud oder während Steam für Mac das Konto hat – dann wartet
das Update sichtbar. Der alte Wert kommt beim nächsten Steam-Start danach zurück (gemerkt in `steamUpdateBefore`). Beginnt Steam 5 min
lang nicht, bietet der Knopf wieder „Aktualisieren & spielen“ an. Ist Epic oder GOG nicht erreichbar, wird er „Spielen“ (ohne Update).
- [ ] (ansehen) Live: Block A6c in `docs/LIVETEST-0.4.md`. Unbelegt sind zwei Annahmen: dass Steam ein schon offenes Update mit einem von Hand auf
  „0“ gesetzten Termin beim Start sofort lädt, und dass ein pausiertes nach dem Löschen von 512 weiterlädt.
- Mac-Fassungen über Steam für Mac und Spiele in fremden Flaschen behalten „Aktualisieren & spielen“: ihre Manifeste schreibt
  Nightforge nicht. Battle.net bleibt, wie es ist.
- [ ] (ansehen) Beim Beenden von Nightforge hält ein Epic- oder GOG-Update an und macht beim nächsten Druck dort weiter (ein Download läuft weiter).

**Der Ring für alle offenen Updates** (Thomas' Wahl: Variante B, der Ring neben „Launcher n/n“). Kopfleiste auf jeder Seite, alle Stores: ein
Ring mit der Zahl (lädt + wartet), nichts offen = kein Ring. Klick oder Ⓐ öffnet die Liste: lädt (Größe und Prozent), wartet, fertig;
Wartende nach dem Alphabet, weil niemand weiß, in welcher Reihenfolge die Stores sie nehmen. Eine Zeile führt zur Seite des Spiels, wo
„Aktualisieren“ es vorzieht. Er ersetzt die Zeile auf der Startseite (`UpdatesNote`). Regeln in `UpdatesBoard.swift`, Oberfläche in
`UpdatesPanel.swift`: eigenes Objekt neben dem LibraryModel, damit ein Prozent mehr nur Ring, offene Liste und die Karte des Spiels neu
zeichnet. Was Steam von selbst lädt, sagen seine Manifeste (alle 3 bis 30 s, nur die der offenen Updates); eines, das 5 min kein Byte
weiterkommt, zählt wieder als wartend. „Fertig“ gilt, bis nichts mehr offen ist, und beginnt nach einem Neustart leer. In einer engen
Kopfleiste weicht der Schriftzug „Nightforge“ seinem Zeichen.
- [x] Ⓨ öffnet die Liste (Entscheidung Thomas 22.12. 03:10, `claude/entscheide-1222-04`): `PadRules.yButton`: Solange Updates offen sind (der Ring steht da) oder die Liste offen ist, öffnet und schließt Ⓨ die Liste (`toggleUpdates(byPad: true)`, Highlight in die Liste); ohne offene Updates bleibt Ⓨ die Suche. Zurückhaltende Lesart, weil der Auftrag nicht sagte, was aus der Suche wird: Die Suche bleibt über das Suchfeld (A) und ⌘F erreichbar. Test in `tests/PadRulesTest`. Nachgezogen (22.12.): Die Hinweiszeile der Bibliothek sagt bei offenen Updates „Updates“, sonst „Suche“; Einstellungen › Controller, der Tipp „Dein Controller“, README und FAQ nennen beides. Dabei gefunden: Ⓐ aufs Suchfeld setzte nur den Cursor, die Pad-Tastatur kam allein über Ⓨ, mit offenen Updates gab es also per Pad keine Suche. Jetzt öffnet Ⓐ dort die Tastatur (`PadRules.confirmOpensKeyboard`, das noch gedrückte Ⓐ tippt nichts: `PadKeyboard.arrive`). **Offen:** nicht live mit Pad gesehen.
- [x] `UpdatesBoardTest` wackelte („twenty looks within one percent“ mit (1, 1)): Zwei Ergebnisse des Scans kamen verspätet mitten in die gezählten Blicke, die Launcher-Karten (`launcherRefresh`/`launcherUpdate`) und die Analyse des gewählten Spiels (`insights`). Der Test wartet jetzt beides ab (`scanSettled`), die Prüfung ist unverändert; im App-Code war nichts falsch.
- [ ] (ansehen) Live: Block A6c, Punkte 9 bis 12.

## Steam-Bibliothek nur mit den installierten Spielen (Befund Thomas 20.12. 23:56, `claude/steam-appinfo-04`)

Der Filter „Steam“ zeigte nur noch die zwei Spiele auf diesem Mac; die gekauften zum Laden und die auf dem Laufwerk „Games“ (sonst mit
„Schließ Games an“) fehlten. Ursache: Steams Windows-Client vom 17.12. schreibt kein `appcache/appinfo.vdf` mehr, sondern 256 Teile
`appcache/appinfo/appinfo_00.vdf` … `_ff.vdf` (Version 30, Magic 0x0756442A, bei SteamDBs SteamAppInfo „v42“; Aufbau im Kommentar von
`SteamCatalog.appInfoShard`). `SteamCatalog` las nur die eine Datei und gab ohne sie still einen leeren Katalog zurück: keine gekauften
Spiele, und `markMissingDrives` hatte nichts zu markieren. Abhilfe: `SteamCatalog.appInfoSource` nimmt die Datei oder die Teile (liegen
beide da, die zuletzt geschriebene); der Zwischenspeicher zählt die Teile und ihren Ordner mit; ein Teil, das sich nicht lesen lässt
(Prüfsumme, unbekannte Version), fällt allein weg; ein unbekanntes Magic, ein fehlender Katalog und eine unbekannte packageinfo-Version
stehen einmal je Lauf in wine.log („Steam catalog: …“, ohne Pfad). Alle Leser gehen über denselben Weg: Besitz, Demos, Mac-Fassungen,
Startoptionen, Spielstand-Regeln, Lizenzen und die Frage in `LibraryModel`, ob Steam für Mac (noch Version 29) einen Katalog hat. Test in
`tests/SteamOwnershipTest` (zwei Teile, eines leer, ein Indexeintrag länger als 80 Byte; ohne die Änderung 9 Prüfungen rot); lokal gegen
den echten Ordner gelesen, alle 256 Teile lesbar.
- [ ] (ansehen) Live: Nightforge neu starten; Bibliothek › Steam zeigt wieder alle gekauften Spiele, die nicht installierten mit Download-Pfeil,
  die auf „Games“ mit „Schließ Games an“. In wine.log keine Zeile „Steam catalog:“.

## Erster Weg aus den Dateien: Stand und Lücken (23.12., `smart-start-04`)

Auftrag: Ein nie gestartetes Windows-Spiel soll allein anhand seiner Dateien beim ersten Mal richtig starten. Beschreibung, Belege und
Entwurf: `docs/ENTWURF-SMARTER-START.md`, Abschnitt 12. Nichts wurde dafür gestartet; gemessen über die 26 installierten Spiele.

- [x] **Zählung „jedes Spiel ohne sich selbst“** in `tests/StartGuessTest`: 18 von 22 gegen 21 von 22 in der gewohnten Zählung. Es
  fallen Just Cause 4 und Overwatch (R2b ruht auf genau diesen beiden) und It Takes Two (die Grenze 4.26 in R1). Untergrenze 18.
- [x] **Offene Vorhersagen für nie gestartete Spiele** in `fixtures/blind.json`: ASTRONEER, Palworld, God of War Ragnarök, Anno 2070,
  Die Siedler 7. Hydroneer als belegter blinder Treffer (d3dmetal, 22.12.), dazu God of War Ragnarök (d3dmetal, 23.12.).
  Blind jetzt 3 von 4, vier Vorhersagen sind offen.
- [x] **Messspiele veralten nicht mehr unbemerkt:** `tests/StartGuessProbe/drift.py` hält die Fixtures gegen die installierten Spiele.
  OxyRail (DirectX 11 und 12 seit 21.12., Weg `dxmt -force-d3d11`), REANIMAL und Far Cry 3 nachgeführt.
- [x] **Installationsprogramme zählen nicht als Spielprogramm** (`GameAnalysis.inInstallerFolder`). Bei Batman und Far Cry 3 war eines
  das größte Programm im Ordner; Breite und Engine-Version wären von dort gekommen. Die Breite stimmte bei beiden nur zufällig; zwei erfundene Ordner in
  `GameAnalysisTest` zeigen den Fehler in beide Richtungen.
- [x] **Unity ohne `UnityPlayer.dll`** (vor 2017.2) am Datenordner erkannt (`GameAnalysis.hasUnityData`). „Hold the door!“ stand als
  „other“ mit OpenGL da. Neues Verhalten ohne Spielstart: Für ein so erkanntes Spiel wächst die Leiter von DXMT allein auf DXMT, DXVK und D3DMetal, der erste Weg
  bleibt. Gedacht war es für 0.4.1, zusammengeführt am 23.12. und seitdem in jeder Kette.
- [ ] (später) Ein Unity-Spiel vor 2017.2 ohne VR starten und ansehen, ob Unitys Einstellfenster richtig behandelt wird. Auf diesem Mac ist keines installiert.
- [ ] (ansehen) **Live, in dieser Reihenfolge** (Vorhersagen stehen schon in `blind.json`, nach dem Start nur `works`, `fails`, `proof` eintragen):
  Palworld (`dxmt -dx11` lief am 27.12. auf winecx 4.7.3, nach dem Profil; offen `d3dmetal` nach R1, die Lizenz ist bestätigt), Just Cause 4 auf dxmt mit Blick ins Bild
  (Tessellation, siehe unten), ASTRONEER (d3dmetal; vorher Steams Lizenzfenster annehmen, Thomas), Gunman Contracts (macht den weichen
  Beleg hart).
- [ ] **Just Cause 4 bringt Shader für Tessellation mit** (7 Hull-, 29 Domain-, 10 Geometrie-Shader in `ShadersDX11_F.shader_bundle`,
  gelesen ohne Start). DXMT 0.80 zeichnet Tessellation im Selbsttest nicht, D3DMetal 3.0 stürzt dabei ab. Ob im Spiel Flächen fehlen, hat
  niemand angesehen. Das ist das erste Spiel für die Frage, wie dringend DXMT 0.81 ist.
- [ ] (später) **Selbsttest und Dateien abgleichen** (Entwurf 12.3): Der Selbsttest meldet Fähigkeiten je Weg, die Dateien Bedarf nur, wo er
  bewiesen ist; ein Weg ohne nötigen Teil steht hinten. Wartet auf `WayCheck.swift` (andere Session). Hebt die Erststart-Quote heute
  nicht: Shader sind bei 1 von 24 Spielen lesbar, kein belegter Fehlstart hängt an einem Shader-Merkmal.
- [ ] (später) **Unity vor 5.5 (`mainData`)** bleibt unerkannt: Diese Spiele können DirectX 9 zeichnen, die Dateien zeigen es nicht. Braucht ein
  installiertes Beispiel.
- [ ] (später) **Sorte „other“:** 11 von 26 Spielen ohne erkannte Engine, für sie gibt es nur R2b und die übliche Leiter. Kandidaten für eine
  Erkennung nach Dateinamen: CryEngine (Kingdom Come: `Engine/shadercache.pak`), Dunia, Fox Engine. Erst sinnvoll mit zwei belegten
  Spielen je Engine.
- [x] *(überholt, 24.12.)* Ein Unity-Spiel vor 2017.2 ohne VR starten und ansehen, ob Unitys Einstellfenster richtig behandelt wird. Auf diesem Mac ist keines
  installiert.
- `tests/StartGuessProbe/drift.py` vor jeder neuen Regel laufen lassen (braucht die installierten Spiele, darum nicht in der Kette).

## Vorab-Erkennung für alle Spiele (21.12., `claude/offen-1221-04`)

Grundlage: die Bestandsaufnahme vom 21.12. (25 gefundene Spiele, nur gelesen, nichts gestartet).

**Was die Machbarkeitsprobe ergab:** Ein Abgleich „Importe und Texte eines Spiels gegen die Exporte unserer Wege“ trägt nicht. Von 20 belegten
Fehlstarts sagte er keinen mit der richtigen Ursache voraus (0/20), und bei 13 bis 15 von 18 nachweislich laufenden Paaren schlug er Alarm. Die
Fehlstarts sind Laufzeitverhalten (DXVK-D3D9 ohne Gerät, D3DMetal-Absturz nach dem Bild, Zustand von nvapi), keine fehlenden Exporte; Wines Bausteine haben
viele ungenutzte Lücken, die Spiele auf jedem Weg nicht stören (Hogwarts importiert `CreateDirect3D11SurfaceFromDXGISurface`, das keine Fassung hat,
und läuft). Text-Namen beliebiger DLLs sind Rauschen (3 bis 212 „fehlende“ DLLs je Spiel). Verworfen. Auch Sandrocks Reflex-Kennungen stehen alle in
beiden nvapi-Tabellen: „unsere nvapi kennt es nicht“ stimmt nicht.

**Gebaut (3 Stücke, je ein Commit):**
- [x] Stück 1, DirectX aus Nachbardateien (`GameAnalysis.apisBeside`): Zeigt nach allen bisherigen Schritten nichts DirectX, liest die Analyse die Programme und Bausteine
  im selben Ordner wie das Startprogramm (nicht tiefer; höchstens 48 Dateien, Text nur in Dateien bis 64 MB und zusammen höchstens 128 MB). Es zählt, was dem Spiel
  gehört: nicht, was `middleware` schon nennt (EOS, Steam, Shader-Compiler, DLSS, …: sie binden alle Schnittstellen ein, die sie können), nicht Overlays, Absturzmelder,
  Installer und Werkzeuge (`ShaderCompileWorker`, Editor), nicht die Grafik-DLLs selbst. Zeigt Direct3D 9 in einer Datei und 10/11/12 in einer anderen, keine mit beidem,
  gibt es keinen Befund (ein Spiel mit Fassung je Startprogramm). Wo das Startprogramm etwas zeigt, ändert sich nichts.
  Messung `tests/StartGuessProbe/run.sh --json` (neu: `--launch` gibt der Analyse das Startprogramm aus Steams appinfo und Legendarys installed.json mit, wie die App;
  `--time` zeigt die Zeit je Spiel): der erste Weg ändert sich nur bei Spielen mit vorher leeren `apis`:

  | Spiel | vorher | nachher | erster Weg |
  |---|---|---|---|
  | Kingdom Come: Deliverance (`WHGame.dll`, 47 MB, nennt d3d9/10/11 nur als Text) | leer | d3d11 | d3dmetal → dxmt (beides unbelegt) |
  | Batman: Arkham Asylum (nur mit Startprogramm: Steam startet `BmLauncher.exe`, das Spiel ist `ShippingPC-BmGame.exe` daneben) | leer | d3d9 | wined3d → wined3d |
  | Far Cry 3 | unverändert (siehe unten) | | |

  Die übrigen 22 Spiele sind Zeichen für Zeichen gleich (`kind` und erster Weg, mit und ohne `--launch`). Die Analyse aller 31 gefundenen Ordner dauert 3,9 s vorher,
  4,2 s nachher; Kingdom Come braucht jetzt etwa 0,2 s statt 0,01 s (ein Durchlauf durch 47 MB), Batman wie vorher (0,27 s). Bestätigte Wege (`LaunchHealth.provenWith`)
  und gemerkte Rezepte hängen am Spiel, nicht an der Sorte: unberührt. Der Sortenschlüssel (`GameKind`) ändert sich bei Batman (`unreal3|d3d9` statt `unreal3|`): damit
  zählt der belegte Weg von Dishonored (gleiche Engine-Fassung, gleiche Schnittstelle, Verwandtschaft 3) auch für Batman, nämlich wined3d, wie belegt. `fixtures/games.json`
  führt Batman jetzt mit `d3d9`; die Quote bleibt 20/22.
  **Far Cry 3, berichtigt am Abend des 21.12.:** Das erkannte DirectX 11 ist richtig. Steams Startprogramm (`bin/FC3UpdaterSteam.exe`) nahm von selbst `farcry3_d3d11.exe`, und das zeichnete am 13.12. über DXMTs d3d11; ob der Spieler ein Bild sah, ist nicht belegt
  (`docs/ENTWURF-SMARTER-START.md`, Abschnitt 4). Die Diagnose „direct3d9“ in den Startbelegen kam vom Chromium-Fenster von Ubisoft Connect (`UplayWebCore.exe`), nicht vom Spiel. Seit Paket 7 zählen fremde Starter
  nicht mehr als Fehler des Spiels (`Starters`, `LogProcesses.withoutStarters`). Eine Regel „nur der genannte Baustein zählt“ hätte das Spiel auf das falsche Programm (DirectX 9, WineD3D) gelegt: verworfen, nichts gebaut.
- [x] Stück 2, Messung von Weg und Abhilfe (`tests/StartGuessTest`): `games.json` und `blind.json` haben je Spiel `needs` (Regel-Kennungen der belegt nötigen Abhilfen, `[]` = belegt ohne; fehlt es: nicht belegt),
  `needsFrom`, `worksWithNeeds` (Wege, die erst mit der Abhilfe tragen) und `files` (Dateinamen, die eine Regel fragen darf; vorher `reflexModule`). Belegt sind 11 Spiele und Sandrock. Der Test baut das Rezept wie die App (`StartRecipe.of`, `StartRecipe.ahead`, Profil aus `profiles/mac.json`) und zählt
  neben den bisherigen Zeilen: Weg und Abhilfe richtig, fehlende, überflüssige Abhilfe. Für jedes Spiel stehen `physx-update-loader` und `untrusted-root` in der Vorhersage (Engine.physXUpdateLoaderOff, Wurzeln in jedem Prefix) und zählen nie als zu viel.

  | Zahl | vorher | nachher |
  |---|---|---|
  | erster Weg, hart (Treffer) | 20/22 | 20/22 |
  | Set A | 13/13 | 13/13 |
  | weich | 1/1 | 1/1 |
  | blind (Weg wie vorher aufgeschrieben) | 0/1 | 0/1 |
  | Weg und Abhilfe richtig, belegte Spiele | nicht gemessen | 11/11, fehlend 0, überflüssig 0 |
  | blind, was die App heute vorhersagt (Sandrock) | nicht gemessen | dxmt mit `nvidia-reflex`: richtig 1/1 |

  Das 11/11 ist schwächer, als es aussieht: die Abhilfen von Overwatch (`nvidia-interface`) und Wukong (`illegal-instruction`) stehen im Profil, das aus genau diesen Beobachtungen geschrieben wurde; echte Vorab-Erkennung ist nur
  Sandrocks Reflex-Modul (ein Spiel). Sandrocks blinder Fehlschlag (`blind: 0/1`) bleibt stehen: der erste Start trug nicht, das Mittel kam erst danach.
- [x] Stück 3, die feste Regel (`tests/StartGuessTest/fixtures/remedy-features.json`): zu jeder der 14 Regeln aus `StartDiagnosis.rules` entweder das Dateimerkmal samt Stelle im Code (4: needs-d3d12, nvidia-reflex, direct3d9, loads-direct3d9),
  „für jedes Spiel“ (2: physx-update-loader, untrusted-root) oder der Grund, warum es keines gibt (8). Der Test liest die Kennungen aus dem Code und wird rot, wenn eine fehlt, eine nicht mehr existiert oder das genannte Symbol nicht mehr in seiner Datei steht
  (Rotbeweis: Eintrag „hung“ entfernt und „ghost“ ergänzt: 2 Fehler). **Feste Regel: Jede neue Abhilfe kommt mit ihrem Dateimerkmal oder dem Grund, warum es keines gibt, und mit einem Test.**

**Abhilfen als Regeln der Liste (21.12., `claude/offen-1221-04`, Thomas: „Ja, bauen“):** Eine Abhilfe, die wir einmal im Test finden, geht künftig mit der signierten Spieleliste an alle, ohne App-Update. Gebaut:
- [x] Bedingung `files` (`WayRule.files`): bis zu 8 genaue Dateinamen, Groß-/Kleinschreibung egal, alle müssen im Spielordner liegen (gleiche Suchtiefe wie die ganze Analyse: vier Ebenen). Kein Muster, kein Pfad (`/ \ * ? [ ]` verboten), höchstens 64 Zeichen je Name.
  **Wie die Regel zu einer neueren Liste passt:** Eine Analyse lebt, solange die App läuft (`LibraryModel.analyses`, nicht gespeichert; gelöscht, wenn sich die Dateien ändern), eine Regel kann aus einer Liste kommen, die erst später eintrifft. Deshalb merkt sich die Analyse alle Dateinamen
  (`GameAnalysis.fileNames`, klein geschrieben, ohne Ordner, nur Dateien; höchstens 50 000, sonst und bei leerem Ordner `nil`), und jede Regel wird bei jedem Aufruf von `insight(of:)` gegen diese Namen gefragt, ohne den Ordner neu zu lesen. Eine Analyse ohne Namen (`nil`, z. B. aus einer älteren Fassung) beantwortet `files` nie mit „ja“.
- [x] Wirkungen in `then`: `dllsOff` (nur `nvapi`, `nvapi64`, `nvngx`, `physxupdateloader`, `physxupdateloader64`; nie Direct3D, DXGI oder Systemdatei) mit Pflichtfeld `on` (Grafikschichten), und `avx: false`. `runtimes` gibt es absichtlich nicht (siehe Offen).
  Eine Regel mit unbekannter Bedingung, Wirkung oder Wert fällt ganz weg. Wegeregeln: die erste gültige gewinnt (`first`/`add`); Abhilfen sammeln sich aus allen gültigen Regeln (`WayRules.remedies`), eine reine Abhilfe-Regel verdrängt keine Wegeregel (`WayRules.match` überspringt sie).
- [x] Die Reflex-Regel steht als `reflex-module` in `profiles/way-rules.json` (mit `about` und `measured`: My Time at Sandrock, 21.12.) und in `WayRules.builtIn`. `GameAnalysis.usesReflexModule` und `StartRecipe.reflexAhead` sind weg: `StartRecipe.ahead` entscheidet an einer Stelle, `StartRecipe.of(…ahead:)` baut das Rezept, `Ahead.lines` die Protokollzeile
  („My Time at Sandrock brings GfxPluginNVIDIAReflex.dll (rule reflex-module): nvapi64, nvngx stay unloaded on dxmt“).
- [x] Die Grenzen von vorher gelten für jede Abhilfe-Regel, je mit Rotbeweis in `tests/StartRecipeTest` und `tests/WayRulesTest`: nie bei Cheat-Schutz, nie gegen ein Profil mit derselben DLL (oder irgendeiner AVX-Angabe), nie auf einem Weg, der schon trägt (außer das gemerkte Rezept hat es schon), D3DMetal nur, wenn `on` es nennt; nichts davon in `LearnedFixes`. Sandrock startet damit mit demselben Rezept (`LaunchHealthTest`: kein `recipeChanged`).
- [x] `scripts/build-profiles.py` (`way_rules_problems`) prüft dieselben Felder wie die App; `tests/test_build_profiles.py` vergleicht die Listen (`conditions`, `actions`, `remedyDlls`, `maxFiles`). `profiles/profiles.json` ist nicht neu gebaut: Die Liste signiert Thomas.
- **Ältere App, neue Liste:** Die alte `WayRule.parse` lässt jede Regel weg, deren `when` oder `then` einen unbekannten Schlüssel hat; die Liste selbst (`formatVersion` 1) liest sie weiter. Eine ältere App verliert also nur die neuen Regeln (geprüft mit dem Stand davor, siehe Bericht).
- **Eine Abhilfe-Regel eintragen:** nur mit Beleg: ein gemessener Start, bei dem das Mittel den Unterschied machte (`measured`: Spiel, Datum, Starts mit und ohne), und ein Dateiname, der den Bedarf zeigt (`files`); `about` sagt in einem Satz, was passiert. Dann `changed` aus `date -u`, `bash tests/StartGuessTest/run.sh` (Zahlen müssen gleich bleiben) und die Zeile in `tests/StartGuessTest/fixtures/remedy-features.json`.
- Wirkt bei Spielern erst mit der nächsten signierten Liste und einer App, die diesen Stand hat.

**Beweisbuch: jeder Start ein Ende (21.12., `claude/vorab-rest-04`):** `StartEvidence.Event` versprach jedem aufgezeichneten Start ein Ende; im Protokoll dieses Macs
(114 Zeilen) hatten 34 von 74 Starts keins, 25 davon auf bestätigtem Weg. Die acht Stellen aus `vorab-alle/URSACHEN.md` (Frage 2), einzeln geprüft:
- [x] 1 App beendet während der Beobachtung: bestätigt, niemand schloss offene Starts. 2 Bestätigter Weg und guter Start (`worked` nur bei `!wayConfirmed`, beide Stellen): bestätigt.
  3 Abbruch vor dem Spielstart (drei `Task.isCancelled`, `guard started`): bestätigt. 4 `guard watchFirstSeconds`: verworfen, jeder aufgezeichnete Start wird beobachtet
  (`watchFirstSeconds = true` unter derselben Bedingung `automatic && !attempts.isEmpty`); trotzdem geschlossen (`End.notWatched`), falls sich das ändert. 5 Starter-Wartezeit
  abgebrochen (`.cancelled`): bestätigt. 6 Ohne Bild und abgebrochen (zwei `Task.isCancelled`) und „läuft noch oder hängt“: bestätigt; nur der Rücksprung im `quietly`-Zweig hatte
  sein Ende schon (erstes kurzes Ende auf bestätigtem Weg), dort verworfen. 7 Zurück auf die vorige Engine: bestätigt. 8 Beobachtung beginnt nicht, weil ein neues Play läuft: bestätigt.
  Dazu gefunden: derselbe Weg noch einmal, wenn nur die Einstellungsdatei repariert wurde (`.again` ohne Rezeptänderung), schrieb kein Ende; `.noOtherWay` auf der Leiter (praktisch nie)
  ebenso; und die Frage nach einer Wurzel schrieb bei Starts mit von Hand gewählter Grafik ein `failed` ohne `started` davor (jetzt nicht mehr).
- [x] Gebaut: `StartEvidence.begin` schreibt `started` und hält den Start offen (Spiel, Weg, Beginn, Protokoll), `close` schreibt sein Ende genau einmal; ein zweites Ende für denselben
  Start und das späte Ende eines Starts, den ein neuerer Start desselben Spiels schon geschlossen hat, werden nicht geschrieben. Jeder Ausgang der Startschleife und der Beobachtung
  schließt mit eigenem Grund (`StartEvidence.End`, `Reason`), und je ein `defer` schließt, was ein übersehener Ausgang offen ließe, als „nicht beurteilt“.
  Beim App-Start (`App.init`, `closeLeftOpenAtLaunch`) wird der letzte Start jedes Spiels ohne Ende als `ended` ohne `picture` geschlossen, Grund „Nightforge ended before the start's end
  was on record“, mit der Zeit des Starts selbst (wann er endete, ist unbekannt); nicht, solange eine zweite Nightforge läuft. Den Wortlaut aus dem Auftrag („… before the start was judged“)
  habe ich geändert, weil er für die alten offenen Starts nicht stimmt: 25 waren gute Starts auf bestätigtem Weg, also beurteilt, nur nicht aufgeschrieben.
- [x] Ende je Ausgang: abgebrochen oder nicht gestartet `ended` ohne Bild; Starter-Wartezeit abgebrochen, von neuem Start abgebrochen, „läuft noch oder hängt“ `ended` mit dem Bild,
  das es gab; vorige Engine `failed` (wie die anderen Leiterschritte, und `laeuft-liste` soll das nicht für einen sauberen Start
  halten); derselbe Weg nach reparierter Einstellungsdatei `ended` ohne Bild (Koordinator, 37c5713c: der Weg hat nichts falsch gemacht und soll bei Spielen derselben Sorte nicht als gescheitert zählen); nicht beurteilt (App-Start, neuerer Start, `defer`, nicht beobachtet) `ended` ohne `picture`.
- [x] **Bestätigter Weg, guter Start:** `ended` mit `picture: true`, Grund „counted as working on its proven way“, nicht ein zweites `worked`. Grund: `summary` zählt jedes `worked`
  als Start, der lief, und machte so aus einem ersten Start, der nie lief, einen „ersten Start sitzt“ (Rotbeweis in `tests/StartEndTest`). `proofs` hat den Weg schon über `known`
  am `started` als `worked`; das Bild fügt dort nichts hinzu (`picture` ⊂ `worked`, `sortScores` gleich). `scripts/laeuft-liste.py` liest den Grund nach einem bekannten Start als
  sauberen Start, auch wenn er vor 180 s bestätigt wurde; ein Ende ohne `picture` liest es wie kein Ende („Ausgang nicht aufgezeichnet“), `blind-from-log.py` überspringt es.
- [x] **Leser vorher und nachher auf einer Kopie des Protokolls dieses Macs** (Testordner, das echte nie geändert; 5 offene Starts geschlossen, die übrigen 29 ohne Ende bleiben,
  weil nichts umgeschrieben wird): `proofs` 15 Spiele gleich, `sortScores` gleich, `summary` 8 / 2 / 0 / 5 (erster Weg, späterer, keiner, offen) gleich, ab der strengen Zählung
  1 / 2 / 0 / 0 gleich; `laeuft-liste` 68 Starts: ok 13, ohne Ausgang 33, zu kurz 14, vor dem Bild beendet 4, mehrere Wege 4, gleich (mit der alten Fassung wären 4 Starts von „ohne
  Ausgang“ zu „vor dem Bild beendet“ gekippt); `blind-from-log` 0 klar / 5 offen (Standard-`since`) und 0 / 15 (seit 1.1.2026), Zeile für Zeile gleich.
  Prüfen: `NIGHTFORGE_EVIDENCE_COPY=<Kopie> scripts/run-tests.sh StartEndTest`.
- [x] Tests: `tests/StartEndTest` (neu), `tests/test_laeuft_liste.py`, `tests/test_blind_from_log.py`; Rotbeweise: Besitzprüfung in `close` entfernt, Startzeit beim Schließen durch
  „jetzt“ ersetzt, `worked` auf bestätigtem Weg, `defer` der Schleife entfernt: 11 Fehler; `laeuft-liste` und `blind-from-log` ohne die neue Lesart: je rot.
- [x] **Live gesehen 22.12.:** Beim App-Start um 00:30 stand im `wine.log` „Start evidence: 5 start(s) left without an end, closed as not judged“, und die Starts von Sandrock, OxyRail und Far Cry 3 haben je genau ein Ende. (Vorher: Nicht live gesehen: Kein Spiel gestartet. Beim nächsten echten Start prüfen, dass jede `started`-Zeile genau ein Ende danach hat und der App-Start die 5 alten offenen Starts schließt
  (Zeile „Start evidence: 5 start(s) left without an end, closed as not judged“ in `wine.log`).)

**Steams Ersteinrichtung ist nicht das Spiel (21.12., `claude/vorab-rest-04`):** Batman ist geklärt (`vorab-alle/URSACHEN.md`): Beide Starte am 12./13.12.
liefen nur in Steams Installationsskript (`redist\DirectX\DXSETUP.exe`, 42-mal `infinst.exe`, laut Steams Protokoll 50 s und 22 s bis zum Beenden durch den Spieler), das Spiel kam nie. DXSETUP liegt
im Spielordner und zählte als Spielprozess; der Spieler beendete über das Overlay, Steam startete drei Sekunden später `BmLauncher.exe` ohne Vorhang. Far Cry 3, erster Start:
ebenso Steams DirectX- und VC-Pakete, gut zwei Minuten vor dem Spiel.
- [x] Eine Stelle, `SteamSetup` (neu): Programme nach ganzem Namen (`dxsetup.exe`, `infinst.exe`, `dxwebsetup.exe`, `oalinst.exe`, `msiexec.exe`), nach Namensanfang
  (`vcredist`, `vc_redist`, `dotnetfx`, `ue4prereqsetup`, `ueprereqsetup`; `ndp` mit Ziffer; `physx` mit `systemsoftware` oder `setup`) und alles unter `\_CommonRedist\`,
  `\redist\`, `\__Installer\` **innerhalb** des Spielordners (ein Laufwerk oder Spielordner namens „Redist“ zählt nicht). Kein „setup“ oder „installer“ allein: ein Spiel
  darf `Setup.exe` heißen (`GameAnalysis.helpers` ist zum Wählen eines Programms da, nicht zum Unterscheiden von Prozessen).
- [x] Benutzt von `GameProcesses.running` (überspringt sie), `settingUp` und `Presence.settingUp` (neu: das Spiel wartet), `curtainLook` (`pids` ohne sie, `setup` daneben:
  nur ihre Fragen zählen), der Bildwache (`waitForPicture`: ihr Fenster ist kein Bild, ihre Arbeit zählt, ein Hänger wird während der Einrichtung nicht beurteilt, höchstens
  `SteamSetup.patience` = 15 min) und `FirstSecondsWatch` (das Fenster von 30 s zählt ohne die Zeit der Einrichtung). `targets` bleibt: „Spiel beenden“ beendet die Einrichtung mit.
  Die Liste der laufenden Spiele (`running` im Modell) führt ein Spiel in Einrichtung weiter, damit das Overlay es beenden kann und nichts Steam oder die Engine neu startet;
  Sitzung und Ende gehen nach den eigenen Prozessen (`watchForGameEnd`).
- [x] Während Steams Installationsskript (`LaunchWatcher.runningInstallScript`): die vorhandene Phase `settingUp` („Setting up the game …“, auf dem Vorhang keine Zeile, nach
  60 s der vorhandene Satz „The first time takes a little longer.“), die Wartezeit läuft nicht ab (wie bisher `quietSeconds` 0, Grenze 15 min), B führt ab 30 s zurück
  (`CurtainEscape.Reason.settingUp`, Hinweis ab 90 s, keine Frage von selbst; die Einrichtung läuft weiter, das Spiel danach wird verfolgt), kein „Startet nicht?“ darüber.
- [x] Ende des Spielers während der Einrichtung im Startprotokoll mit eigenem Grund, ohne `picture` (Weg nicht versucht, nicht beurteilt): „quit by the player while Steam set the
  game up“ (Overlay) und „called off while Steam set the game up“ (B, neues Play). Nach dem Beenden kommt Nightforge sofort zurück, und was Steam in den nächsten 20 s startet,
  wird mit beendet (Batman: `BmLauncher.exe` 3 s nach dem Beenden). „Spiel neu starten“ ist davon ausgenommen.
- [x] Tests: `tests/GameOverlayTest` (`steamSetup`, Batman-Prozesstabelle maskiert), `tests/StartEndTest` (zwei Ausgänge), `tests/PadAndCurtainFuzzTest` (Bit für die Einrichtung).
  Rotbeweise: die sechs Stellen zurückgedreht (`running`, `curtainLook`, `presence`, `FirstSecondsWatch`, `CurtainEscape`, Ordnerregel nach dem Spielordner): 13 Fehler in
  GameOverlayTest, 320 im Fuzz-Test; Grund ohne `picture` und Ausgang `calledOffInSetup` zurückgedreht: 3 Fehler in StartEndTest.
- [x] Vorhang-Zeile während Steams Einrichtung: „Steam bereitet das Spiel vor …“ (Entscheidung Thomas 22.12. 03:10, `claude/entscheide-1222-04`). Neue Phase `LaunchPhase.steamPreparing` (englisch „Steam is getting the game ready …“), gesetzt, solange Steams Installationsskript läuft (statt `.settingUp`, das Nightforges eigene Vorarbeit behält und still bleibt); sie hat eine Vorhangzeile (`curtainTitle`), zählt als „erste Mal“ und erklärt die Wartezeit wie `.settingUp`. Test in `tests/SmallLogicTest`; nicht live gesehen (H6a).
- [ ] (später) Offen: Programme, die ein Spiel nach dem Start selbst als Einrichtung aufruft, sind abgedeckt, aber nicht belegt (kein Fall im Protokoll). EasyAntiCheat-Setup
  (`EasyAntiCheat_Setup.exe`) steht bewusst nicht in der Liste (Cheat-Schutz-Spiele, eigener Weg).
- [ ] (ansehen) Nicht live gesehen: kein Spiel gestartet. Prüfpunkt in `docs/LIVETEST-0.4.md` (H6a).

**REANIMAL nach Steams Update unbeobachtet gestartet (22.12., `claude/update-abbruch-04`):** Der Auftrag nahm an, der Spieler habe während des Updates
„Spiel beenden“ gewählt. **Das stimmt nicht.** `wine.previous.log` 68544–69409 und Steams Protokolle (`content_log`, `console_log`, `gameprocess_log`) zeigen:
Steam lud das Update von 02:22:06 bis 02:27:00 und war um 02:27:02 fertig. Im selben Blick schlug der Vorhang von „updating“ auf „storeQuiet“ um, und die Frage „Steam antwortet nicht“
kam **von selbst** („Overlay up (stuck)“ direkt nach dem Wechsel). Der Grund: Die Wartezeit des Vorhangs lief durch die 5 min des Updates (`phaseExplainsWait` kennt
`.updating` nicht, damit B während des Updates geht), und „storeQuiet“ fragt ab 90 s. Um 02:27:27 wählte der Spieler „Zurück zu Nightforge“. Steam führte von 02:27:02 bis
02:27:31 noch das Installationsskript aus (`RunningInstallScript`), um 02:27:33 kam das Spiel.
- [x] Heute bei B (und „Zurück zu Nightforge“ auf der Frage) während eines Updates: `leaveStuckStart(handedOver: true)` setzt `startedHere`, das Spiel nach dem Update wird
  verfolgt und Nightforge kommt nach seinem Ende zurück. Das war auch bei REANIMAL so: „Epic free games: skipped, a game is running“, dann „Back to Nightforge at 02:31:45“,
  nachdem der Absturzmelder des Spiels zu war. Nicht geändert. Im Startprotokoll steht seit dem Beweisbuch „called off before the game started“ (der Bau vom 20.12.
  schrieb noch kein Ende).
- [x] „Spiel beenden“ während eines Updates gibt es nicht: Jede Stelle, die es anbietet, braucht einen Prozess des Spiels. Die Frage auf dem Vorhang (`.stuck`) kennt nur
  „Weiter warten“ und „Zurück zu Nightforge“, „Startet nicht?“ kommt nur bei `!pids.isEmpty`, das Overlay mit beiden Sticks nur bei `running[game.id]`. Der Spieletest beendet
  ebenfalls nur bei Prozessen. Während Steams Update läuft nichts aus dem Spielordner. Deshalb ist nichts gebaut, was Steams Start nach dem Update beendet. Der Block aus
  0a5acc04 („was quit by the player while Steam set it up“) bleibt, wie er ist. Bei der Einrichtung gibt es den Fall: DXSETUP & Co. laufen im Spielordner, `running` führt das Spiel weiter.
  Eine Verallgemeinerung auf „Steam bereitet vor“ hätte für das Update keinen Auslöser.
- [x] Die gemeinsame Stelle für „Steam bereitet vor (Update oder Einrichtung)“ ist die Frage, die von selbst kommt: `CurtainEscape.Look.preparedAgo` (neu). Das ist die Zeit,
  seit der Vorhang zuletzt Steams Update oder Einrichtung sah (Epic und GOG mit ihrem eigenen Update eingeschlossen). „storeQuiet“ fragt erst 90 s danach (`asks`). B geht
  unverändert, die Worte auch, keine neue Zeile auf dem Vorhang. Mit dem heutigen Code hätte REANIMALs Installationsskript nach dem Update schon „settingUp“
  geheißen. Offen blieben zwei Lücken. Die erste liegt zwischen Update-Ende und Skript, falls Steams Protokollzeile nach dem Manifest kommt: Der Start liest beides jede
  Sekunde, der Vorhang schaut alle 0,5 s. Ob das vorkommt, ist nicht belegt; bei REANIMAL tragen beide 02:27:02. Die zweite liegt zwischen Skript und Spiel, 2 s (02:27:31 bis
  02:27:33). In beiden wäre die Frage aufgegangen, weil dann schon 5 min „Wartezeit“ zählten. Beide Lücken sind jetzt zu.
- [x] Tests: `tests/GameOverlayTest` (`wayOut`, 9 Fälle: direkt nach dem Update, 29 s Skript, 89/90 s, ohne Vorbereitung wie bisher, eigene Wartezeit, gerade beantwortet,
  hängendes Update fragt weiter), `tests/PadAndCurtainFuzzTest` (neue Achse `preparedAgo`, 122 880 Zustände; Regel: „storeQuiet“ fragt nur 90 s nach Steams Arbeit).
  Rotbeweise: die Eigenschaft ohne Wirkung ergab 3 Fehler in GameOverlayTest, die Regel zurückgedreht ergab 80 Fehler im Fuzz-Test (alle aus der neuen Regel).
- [x] Offen bleibt der Absturz selbst (Punkt „REANIMAL auf D3DMetal“ unter „Nachtlauf 21.12.“). Der Spieltest „REANIMAL auf D3DMetal mit AVX aus“ lief am 22.12. und half nicht (dieselbe Ausnahme, Bild nach 16,9 s, Absturz 6 s später); siehe dort.
- [ ] (ansehen) Nicht live gesehen: kein Spiel gestartet. Prüfpunkt in `docs/LIVETEST-0.4.md` (A6d, beim nächsten Update eines Windows-Spiels, zusammen mit A6c).
- [x] Auffällig: `LaunchHealth.review` strich den D3DMetal-Weg nach Steams Protokoll (18 s < 30 s), obwohl Nightforge diesen Start nicht beobachtet hatte
  und der Absturz im Netzwerkteil des Herausgebers lag. Ob ein Start, der nach „Zurück zu Nightforge“ kommt, den Weg beurteilen soll, ist offen.
  **Entschieden 22.12. 03:10 (`claude/entscheide-1222-04`): nein.** `LaunchHealth.leftForNightforge` wird gesetzt, wenn der Spieler auf dem Vorhang „Zurück zu Nightforge“ wählt (`leaveStuckStart`); `review` beurteilt diesen Start dann weder als Erfolg noch als Fehlschlag, auch nicht nach Steams Protokoll. Das gilt für den ganzen Start, auch wenn das Spiel danach läuft und der Spieler es über das Overlay beendet (zurückhaltend: nichts wird gewertet, was Nightforge nicht beobachtet hat). Test in `tests/LaunchHealthTest` (kurze und lange Sitzung). Die Beurteilung im laufenden Nightforge (Folgebegleitung nach dem Zurück) wurde nicht angefasst.

**Apples nvapi64 auf DXMT und DXVK aus, für alle Spiele (21.12., `claude/nvapi-aus-04`):** Grundlage ist die Prüfung der Fehlstarts vom 21.12. (nur gelesen, Fragen 4 und 1).
Auf winecx nennt `Engine.layerOverrides` für dxmt und dxvk weder nvapi64 noch nvngx. Wine nimmt dann den Baustein der Engine, und das ist Apples aus D3DMetal (64 KB, gleich der Fassung, die winecx selbst mitbringt), nicht DXMTs Datei im Prefix.
Alle 5 protokollierten Starts, in denen ein Spiel sie dort lud (Sandrock 3, Counter-Strike 2 2), endeten ohne Bild; 22 Starts von 10 Spielen ohne Laden endeten nicht so; ein Gegenbeispiel gibt es nicht.
- [x] **Feste Abhilfe `apple-nvapi`** (`StartRecipe.appleNVAPI`, `StartRecipe.ownRemedies`): nvapi64 und nvngx bleiben bei jedem Start auf dxmt oder dxvk unter winecx ungeladen. Entschieden wird in `StartRecipe.ahead`, vor den Regeln der Liste und mit denselben Schranken:
  nie bei Cheat-Schutz (`handsOff` und Analyse), nie gegen ein Profil, das eine der DLLs nennt (Overwatch), nie auf einem bestätigten Weg, dessen gemerktes Rezept sie nicht schon aus hat. OxyRail und die anderen bestätigten dxmt-Spiele starten also wie vorher; Sandrock ist mit beiden aus bestätigt und bekommt dasselbe Rezept.
  Nie auf D3DMetal oder WineD3D. Nie auf Gcenx' Engine: Dort legt `installGraphics` DXMTs eigene nvapi64 und nvngx (1,9 und 1,6 MB) als Bausteine in die Engine, und D3DMetal ist dort nicht. Eine Protokollzeile je Start: „OxyRail keeps D3DMetal's NVIDIA libraries out (remedy apple-nvapi): nvapi64, nvngx stay unloaded on dxmt“.
- **Warum im Code und nicht in der Liste:** Die Liste nimmt absichtlich keine Regel ohne Bedingung (`WayRule.parse`). Eine Scheinbedingung (`bits: 64`, oder eine neue wie „engine-Feld fehlt“) würde eine Regel für alle Spiele als bedingt ausgeben.
  Sie gälte außerdem nur für Spiele mit Analyse (`insight?.remedies`), und die Liste kann nicht sagen, unter welcher Wine-Engine sie gilt: `engine` meint die Spiel-Engine. Die Ursache ist der Aufbau unserer Engine (welcher Baustein für nvapi64 in ihr liegt), kein Merkmal eines Spiels.
  Sie ändert sich mit der Engine (siehe Test „DXMTs nvapi64 als native“ unten), also mit einem App-Update. Das ist die Ausnahme von der festen Regel „Abhilfen als Regel der Liste“, die für Merkmale eines Spiels gilt.
- [x] **Counter-Strike 2 nach App-ID auch in der App** (`ProfileStore.blockedDespiteVAC = [730]`, `withBuiltInBlocks`): dieselbe Menge wie `BLOCKED_DESPITE_VAC` im Skript, `tests/test_build_profiles.py` vergleicht beide Seiten.
  Sagt die Liste nichts über das Spiel, sperrt die App es selbst, so wie die Liste es schreiben wird („antiCheat": ["VAC"], die GeForce-Now-Kennung aus dem Profil; für 730 gibt es keine). Das Wort der Liste geht vor. Auch ohne lesbare Liste bleibt die Sperre.
  **Was sich für CS2 sichtbar ändert (gewollt, Entscheidung vom 12.12.):** Die Seite sagt „This game's anti-cheat (VAC) stops it on a Mac …“, der große Knopf „Doesn't run on a Mac“, die Einstufung „no“ („Its anti-cheat needs Windows itself.“).
  Die Windows-Fassung startet nicht mehr aus Nightforge, auch nicht über „Play Anyway“ (das gibt es nur bei „notYet“). Hintergrund-Updates entfallen (`BackgroundUpdatesModel`). Es gibt keinen GeForce-Now-Hinweis, weil `profiles/geforce-now.json` keine Kennung für 730 hat.
  Wegwechsel, Wines Debug-Kanäle und das Lesen nach dem Absturz entfallen, weil Nightforge das Spiel nicht mehr startet. Die `nightforge-vulkan.conf` vom 12.12. neben `cs2.exe` bleibt liegen, nichts räumt sie weg (nur der Name gelesen).
  Nicht geprüft: ob Steams Startoptionen für CS2 eine Fassung ohne Anti-Cheat anbieten (`SteamCatalog.antiCheatOffArguments`, dann gäbe es keine Sperre). Steams appinfo ist nicht gelesen; die Marker (`-noeac` und andere) passen nicht auf VAC.
- [x] **Messung** (`tests/StartGuessTest`): `apple-nvapi` steht in `remedy-features.json` unter dem neuen Schlüssel `ownRemedies` (der Test vergleicht mit `StartRecipe.ownRemedies` und prüft das Symbol). Es zählt wie `physx-update-loader`: in der Vorhersage, wo es greift, nie überflüssig.
  Die Schranke Cheat-Schutz baut der Test jetzt wie `WayRules.locked` (Profil, Analyse, Sperre nach App-ID), vorher nur aus der Analyse. Der erste Weg ändert sich nirgends (alle Wegzeilen Zeichen für Zeichen gleich):

  | Zahl | vorher | nachher |
  |---|---|---|
  | erster Weg, hart | 20/22 | 20/22 |
  | Weg und Abhilfe richtig, belegte Spiele | 11/11, fehlend 0, überflüssig 0 | 11/11, fehlend 0, überflüssig 0 |
  | blind, Vorhersage von heute (Sandrock) | 1/1 (`nvidia-reflex`) | 1/1 (`apple-nvapi`, `nvidia-reflex`) |
  | blind wie aufgeschrieben | 0/1 | 0/1 |
  | `apple-nvapi` in der Vorhersage | – | 7 Erststarts auf dxmt: Dead Island 2, Just Cause 4, Frostpunk, Metal Gear Solid V, OxyRail, GTFO, Sandrock |

  Bei OxyRail zählt der Test einen ersten Start; in der App bleibt sein bestätigter Weg beim gemerkten Rezept.
  Neue Zeile „woher nvapi64/nvngx aus sind“: Overwatch durch das Profil (Cheat-Schutz: die neue Abhilfe greift dort nicht, `nvidia-interface` ist also weiter nur durch das Profil vorab abgedeckt). Sandrock durch `apple-nvapi` und `reflex-module`, ohne die Datei-Regel durch `apple-nvapi` allein.
  Berichtigt: `nvidia-interface` in `remedy-features.json` sagte, Gunman Contracts, Control und Guardians liefen mit geladenem nvapi64. Control und Guardians liefen auf D3DMetal, Gunman Contracts lud auf DXMT kein nvapi64.
- [x] **Rotbeweise:** In einer Kopie der Quellen alle Schranken abgeschaltet, `tests/StartRecipeTest` dagegen: 31 Prüfungen rot, darunter für jede Schranke ihre eigene. Cheat-Schutz: „an anti-cheat game: never, with or without a rule“.
  CS2 nach App-ID (Sperre aus der Menge genommen): „Counter-Strike 2: blocked by its app ID …, so handsOff“ und „… its starts keep what they load“. Profil: „a profile that names nvapi64 or nvngx“. Bestätigter Weg: „proven, no recipe on record“, „proven with nvapi64 loaded …“ und OxyRail mit beiden gemerkten Rezepten.
  D3DMetal (`on` um D3DMetal erweitert): „D3DMetal and WineD3D: never“ und „a D3DMetal recipe stays as it is“. Gcenx' Engine: „Gcenx's engine: never“. `tests/test_build_profiles.py` mit der Menge 731 in der App: rot.
  `tests/StartGuessTest` mit `apple-nvapi` als überflüssig gezählt und ohne `ownRemedies` in der Datei: 3 rot (Weg und Abhilfe 5/11 statt 11/11, blind 0/1, `ownRemedies` fehlt).
- [x] Reihen einzeln: StartRecipeTest, LaunchHealthTest, ProfileFilesTest, StartGuessTest grün, `python3 -m unittest tests/test_build_profiles.py` 55 grün; `./build.sh` rc 0. Keine volle Kette.
- Wirkt bei Spielern mit dem nächsten App-Bau, ohne neue Liste. Die Datei-Regel `reflex-module` bleibt, sie schadet nicht und gilt weiter, wo die feste Abhilfe nicht greift (sie hat dieselben Schranken und dieselben Wege; heute also ein Sonderfall).

**Offen:**
- [x] **Starts mit von Hand gewählter Grafik** stehen nicht im Startprotokoll (`automatic`, `StartEvidence.begin` nur auf der Leiter). Bewusst nicht geändert: Sie würden die Quote der
  Automatik verfälschen (`summary` zählt jedes Spiel, dessen erster Eintrag ein Start ist, `proofs` nähme den Weg als Beleg der Sorte). Besser ein eigenes Feld am `started`
  (etwa `chosen: true`), das `summary`, `proofs`, `laeuft-liste` und `blind-from-log` auslassen.
  **Geprüft und weggelassen (23.12.):** Diese vier sind alle Leser des Protokolls. Müssten sie den Eintrag auslassen, läse ihn niemand, und jeder künftige Leser könnte die
  Ausnahme vergessen. Womit ein solcher Start lief, steht schon in `wine.log` („Start of Dead Island 2: dxmt -dx11 on …“, für jeden Start). Lohnend wird das Feld erst mit
  einem Leser dafür, etwa einer Zeile „läuft mit eigener Wahl“ in der Läuft-Liste oder einem Hinweis, dass ein Weg von Hand besser lief als die Automatik.
- [x] (gebaut `fa6a5ea9`: `StartEvidence.begin` liest das Protokoll und schließt einen offenen `started` des Spiels zuerst als nicht beurteilt; Test in `tests/StartEndTest`, nicht live gesehen) Zwei Nightforge zugleich (Release und Testbau teilen das Protokoll): Der App-Start schließt dann nichts. Beginnt in dieser Zeit ein Start eines Spiels, dessen alter Start
  offen im Protokoll steht, bleibt der alte ohne Ende (der Speicher kennt ihn nicht). Selten; eine Lösung wäre, `begin` das Protokoll des Spiels lesen zu lassen.
- [ ] (später) `runtimes` als Wirkung einer Regel: bewusst nicht gebaut (es installiert etwas) und ohne Beleg; erst nach einem Test auf frischem Prefix.
- [ ] (später) Fehlende Laufzeiten vorab (`missing-runtime`): Importe von msvcp, vcruntime, mfc, d3dx gegen Spielordner, Wine-Baustein und Prefix. Kein Beleg (kein belegter Start mit dieser Regel, alle Rezepte `runtimes: []`); erst ein Test auf frischem Prefix, denn der Prefix dieses Macs hat echte Microsoft-Laufzeiten.
- [x] Streamline `sl.reflex.dll` (Unreal: Deliver Us Mars, Hogwarts, Wukong, REANIMAL) auf DXMT und DXVK. **Gezeigt am 22.12. (Bau 89c949e8, Spieletests, je ein Lauf):** Deliver Us Mars auf dxmt -dx11 mit geladenem Apple-`nvapi64` (builtin) bleibt ohne Fenster hängen, Unreals Protokoll endet bei „Initializing Streamline“ (07:20, nach 5 min abgebrochen). Derselbe Start mit nvapi64 und nvngx aus: Streamline startet, Bild nach 7,3 s, Ø 57 FPS (07:36). `apple-nvapi` trägt also auch für Streamline. REANIMAL läuft auf dxmt -dx11 (21.12. und 22.12.). Hydroneer (Unreal 4.26) läuft dort ebenso: Bild nach 7,4 s, Ø 56 FPS über 60 s (08:08; auf D3DMetal am selben Morgen 20 s, Ø 54). Hogwarts lehnt `-dx11` selbst ab („mutually exclusive“, 08:07), dort bleibt D3DMetal. **DXVK gezeigt am 23.12. (Bau 4f0f9a94):** Deliver Us Mars auf dxvk -dx11 Bild nach 8,4 s, REANIMAL nach 7,3 s, beide 45 s ohne Auffälligkeit; Hogwarts entfällt wie auf DXMT (`-dx11` abgelehnt). **Wukong Benchmark am 23.12. (Bau 1b4caad7):** dxmt -dx11 Bild nach 11,6 s, danach 60 FPS; dxvk -dx11 Bild nach 12,7 s; auf D3DMetal zum Vergleich 19,1 s. Alle vier Spiele mit Streamline laufen damit auf jedem Weg, den sie annehmen. Je ein Lauf von 45 s.
- [x] **Von Hand gewählter Grafikweg bekommt die Abhilfen nicht, wenn die Automatik einen anderen Weg bestätigt hat** (gefunden 22.12. an Deliver Us Mars). Dort ist d3dmetal bestätigt; mit dxmt von Hand fehlt die Zeile „keeps D3DMetal's NVIDIA libraries out“, nvapi64 lädt, das Spiel hängt. Ursache laut Code: `LibraryModel` fragt `LaunchHealth.provenWith(game, attempts)` auch bei Handwahl. Das sagt „bestätigt“ für den Weg der Automatik, und `StartRecipe.ahead` lässt die Abhilfe dann weg, weil das bestätigte Rezept (d3dmetal) sie nicht hat. Betroffen ist nur die Handwahl, die Automatik nicht. **Behoben (Thomas 22.12.: „Ja, beheben“, `claude/handwahl-abhilfe-04`):** `provenWith` bekommt den Weg, der gerade startet, und die Bestätigung zählt nur für ihn. Test in `LaunchHealthTest` (Deliver Us Mars nachgebildet), ohne die Änderung rot.
- [x] Live nach dem Einspielen: Deliver Us Mars mit dxmt von Hand, ohne weiteren Eingriff: im Protokoll „keeps D3DMetal's NVIDIA libraries out (remedy apple-nvapi)“, Bild statt Stillstand. Dazu Dead Island 2 mit Thomas' Handwahl dxmt: Dort bleibt nvapi64 jetzt auch draußen, wenn das Spiel keinen Cheat-Schutz hat; es muss starten wie vorher. **Gezeigt am 22.12. (Bau 7ce66385, Spieletests):** Deliver Us Mars mit dxmt von Hand: Zeile im Protokoll, `nvapi64` nie geladen, Bild nach 12,8 s, Ø 57 FPS über 60 s. Dead Island 2 mit Thomas' Handwahl: Bild nach 9,5 s, Ø 71 FPS, kein Absturz.
- [x] Welche `nvapi64` auf dem DXMT-Weg geladen wird: Apples aus D3DMetal (der Baustein der Engine), nie DXMTs aus dem Prefix (Prüfung vom 21.12., Frage 4). Abhilfe `apple-nvapi` oben.
- [ ] (ansehen) Live (`docs/LIVETEST-0.4.md`, Block 0a, Spielstarts nur auf Thomas' Wort): ein Unity-Spiel mit Reflex-Modul ohne Datei-Regel auf DXMT; OxyRail wie vorher (kein „proven with another recipe“); im Protokoll lädt auf dxmt und dxvk kein `nvapi64`.
- [ ] (später) Test für später: DXMTs eigene nvapi64 und nvngx als „native“ statt aus, auf dxmt (Sandrock ohne Mittel, kein Cheat-Schutz). Erst wenn es Bild hat und nichts anderes bricht, für DXMT „native“ statt „aus“; für DXVK bleibt „aus“ (keine passende Fassung).
- [ ] (später) Gcenx' Engine mit dxvk: Dort ist nvapi64 DXMTs Baustein, auf einem DXVK-Gerät. Nicht belegt, nicht angefasst (Gcenx' Engine ist nur noch Rückfall).
- [ ] (Thomas) Far Cry 3 und Ubisoft Connect: **H3 lief am 22.12. um 00:41** (Koordinator, Grafikweg kurz auf „Automatisch“, danach wieder DXVK). Die Automatik wählt dxmt. Ubisoft Connect meldet sich über Steam an, zeigt ein Fenster von 714×454 und startet das Spiel nicht, wie am 13.12. mit DXVK: nicht der Grafikweg. Nichts zu bauen, bis Thomas gesehen hat, was das Fenster will (`docs/LIVETEST-0.4.md`, Punkt 6).
- [x] Kingdom Come: erster Weg wechselt von D3DMetal auf DXMT. **Gezeigt am 22.12. 07:17 (Bau 89c949e8):** Erststart auf dxmt, erstes Fenster nach 6,4 s, 110 s lang Ø 59,9 FPS, kein Absturz. Beim ersten Start wählt das Spiel selbst eine niedrige Auflösung (1008×567, der Bildschirm ging auf 960×600).
- [x] Kingdom Come: Der Vorhang ging schon über dem kleinen Startfenster des Spiels auf (812×416, 07:17:15), das Vollbild kam erst danach. Ob das stört, sieht nur jemand am Mac. **Gebaut** (Thomas, 22.12.: „Ja, bauen“; `claude/startfenster-vorhang-04`), nächster Punkt.
- [x] **Der Vorhang bleibt über einem kleinen Startfenster, bis das Spiel selbst da ist** (`StartWindow`, verdrahtet in `LibraryModel.watchCurtain`). Startfenster heißt: unter der halben Bildschirmfläche, und der Spielprozess hat noch kein Direct3D geladen, obwohl die Dateien eines nennen. Beleg aus den aufgehobenen Protokollen: 93 von 93 bildschirmgroßen ersten Bildern kamen mit geladenem Direct3D, Kingdom Comes Startbild ohne (d3d11 lud erst nach dem Vorhang), Gunman Contracts zeichnet in 960×632 wirklich. Der Vorhang geht sofort, wenn das Spiel 8 s lang fast keine Rechenzeit braucht, ohne inzwischen Direct3D geladen zu haben (es wartet auf den Spieler), wenn er klickt oder ⌘ drückt, wenn ein Fragefenster kommt, und spätestens nach 20 s. Blieb es so lange klein, wartet der nächste Start nicht mehr; wuchs es kurz danach doch, wartet er bis 40 s (`startWindow.<spiel>`). Nie bei Mac-Fassungen, Unity und Spielen mit eigenem Launcher. Stirbt ein Spiel hinter dem Startbild, zählt das jetzt nicht mehr als Bild. Tests: `StartWindowTest` (echte Fensterfolgen durch `curtainStep` gespielt, neun absichtliche Fehler bemerkt).
- [x] Live 22.12. 22:25 mit 9e460f60: Kingdom Come, der Vorhang blieb über dem Startbild (22:25:45), gab aber nach 5 s auf („does nothing behind its small window“, 22:25:50). Ursache aus dem Protokoll des Spiels und des Systems: Kingdom Come tut von 22:25:46,4 bis 22:25:51,8 nichts (5,4 s), lädt dann Direct3D, meldet sich bei Epic an und wird 22:25:58,5 groß; die Spanne war 3 s. **Behoben:** Spanne 8 s, und sobald Direct3D hinter dem Startbild geladen ist, zählt eine Pause nicht mehr. Der Ablauf dieses Starts steht als Test in `StartWindowTest`; die alten 3 s fallen dort durch.
- [x] Live gezeigt 22.12. 23:00 mit 5b7e085d: Kingdom Come, der Vorhang blieb von 23:00:35 an über dem Startbild (812×416), „has Direct3D now behind its small window“ 23:00:42, „made way for the game's own (1512×982) after 14 s“ 23:00:50, „Curtain down“ 23:00:52 über 1512×982. 60 FPS, keine Auffälligkeit. Bis zur Obergrenze von 20 s blieben 6 s; ein langsamerer erster Start ginge einmal zu früh auf und wartete danach bis 40 s. Gunman Contracts ist als Unity-Spiel von der Regel ausgenommen, dort gilt der alte Weg (im Test gezeigt, live nicht nachgesehen).
- [x] **Kingdom Comes Pause von 5,4 s vor Direct3D: Ursache gefunden (22.12., nur gelesen und an Kopien gemessen).** Rosetta übersetzt in dieser Zeit unsere `winemetal.so` (32 MB); im Systemprotokoll deckt sich „Translating image“ bis „Translation finished“ in beiden Starts mit der Pause (22:25:46,4–51,8 und 23:00:36,8–42,2). macOS hebt die Übersetzung auf, erkennt die Datei aber nicht wieder, wenn sich ihre Metadaten geändert haben. Genau das tut Nightforge: `Engine.installGameBundle` baut „Nightforge Game.app“ neu und legt dabei alle festen Verknüpfungen neu an. Versuch an einer Kopie: erstes Laden 5,75 s, dann 0,00 s; nach einer neuen Verknüpfung 5,53 s, dann 0,00 s; nach Löschen und Neuanlegen wieder 5,53 s.
- [x] **„Nightforge Game.app“ gilt bei jeder Prüfung als veraltet.** Die Prüfung vergleicht Dateinummern; neun Einträge (`d3d10/11/12.so`, `d3d12core.so`, `dxgi.so`, `atidxx64.so`, `nvapi64.so`, `nvngx.so`, `nvngx-on-metalfx.so`) sind Verweise auf `libd3dshared.dylib`, deren Kopie im Paket immer eine andere Nummer hat. Folge: Umbau, sooft die Engine vorbereitet wird, zuletzt 22.12. 22:40:23, eine Sekunde nach dem Start von Nightforge; danach übersetzt Rosetta neu, was gebraucht wird. Alle 35 Dateien zusammen einzeln an Kopien gemessen 15,6 s, davon `winemetal.so` 5,6 s (trifft das erste DXMT-Spiel nach jedem Umbau), der Rest verteilt sich auf Steam und andere Spiele (Wirkung dort nicht gemessen). **Gebaut** (Thomas, 22.12.: „Schnellere Starts“; `claude/paket-abgleich-04`): `GameBundle.lay` gleicht das Paket Stück für Stück ab, Verweise am Ziel, Dateien an der Nummer, `Info.plist` und Vulkan-Treiber am Inhalt, und fasst nur an, was anders ist. Ein Paket der bisherigen Fassungen bleibt unberührt. Probe an Kopien mit echter Übersetzung: erster Abgleich 18 Stücke, Laden 5,56 s; zweiter und dritter 0 Stücke, 0,00 s. Tests: `GameBundleTest` (neun absichtliche Fehler bemerkt).
- [x] Eingespielt 23.12. 00:01 (7b68c4b5), Nightforge zweimal geöffnet: `winemetal.so` behält seine Metadatenzeit (22.12. 23:54:55), keine Zeile „Game bundle:“, Rosetta übersetzt beim zweiten Öffnen 0 Dateien (vorher 17, 1,7 s), Steam ist 5 s nach dem Öffnen angemeldet.
- [x] Kingdom Come 23.12. 00:12 (Thomas: „Ja, jetzt“): noch einmal 7 s vom Startbild (00:12:20) bis Direct3D (00:12:27), davon 5,4 s Übersetzung von `winemetal.so` (Kernelmeldung nennt `/private/var/db/oah/…/winemetal.so.aot`). Erwartbar: Die bisherige Fassung hatte das Paket um 23:54:55 zuletzt umgebaut, und seitdem lief kein DXMT-Spiel. Das Fenster kam wie gestern nach 14 s, Einstellungen zurück „gleich“. Eine Probe danach lud dieselbe Datei über denselben Pfad (`Nightforge Game.app/Contents/MacOS/winemetal.so`) in einem neuen Prozess in 0,02 s, „Using cached aot“: Die Übersetzung des Spiels bleibt erhalten und wird gefunden. Neu gelernt: Auch der Pfad gehört zum Schlüssel, über `lib/wine/x86_64-unix/` war es eine zweite Übersetzung (5,48 s).
- [x] **Schreibtisch blitzt beim Start auf (Thomas, 23.12. 00:17, Kingdom Come), behoben auf `claude/vorhang-bleibt-gross-04`:** Das Spiel stellt den Bildschirm für 63 ms auf 960×600 und zurück (Fensterserver 00:17:47.198 und 47.261). Der Vorhang machte sich mit klein und deckte nach dem Zurückstellen nur noch eine Ecke, bis er nachgezogen hatte. Dieselbe Zeile „The page follows the screen: 960×600“ steht im ersten Lauf vom 22.12.; bei drei anderen Starts kam die Meldung erst nach dem Zurückstellen, dann blieb er groß. Jetzt wird das Fenster des Vorhangs auf seinem Bildschirm nie kleiner (außer es reichte auf einen zweiten); bleibt der Bildschirm eine Sekunde klein, rückt nur der Inhalt in den sichtbaren Teil.
- [x] 32864612 eingespielt 23.12. 02:01 und nachgemessen (`deckung.swift` im Notizordner vergleicht alle 3 ms Bildschirm und Vorhang): **nur halb gelöst.** AppKit hält ein Fenster an der Unterkante des Bildschirms fest. Nach der Umschaltung stand der Vorhang um 382 Punkte zu hoch, unten fehlte 70 bis 81 ms lang ein Streifen (2 von 4 gemessenen Starts, 03:11:40 und 03:15:37); in den übrigen kam AppKits Meldung erst nach dem Zurückschalten.
- [x] Zweite Fassung: Der Vorhang ragt auf allen freien Seiten 3000 Punkte über den Bildschirm hinaus (`GameBackdrop.spread`, nie auf einen zweiten Bildschirm), jede Verschiebung zwischen zwei Größen bleibt so verdeckt; verschoben rückt er sich nach dem Fensterserver zurecht (`hold`), der Inhalt liegt im Ausschnitt des Bildschirms (`State.part`).
- [x] **Gemessen 23.12. 14:36 (Bau af84b0d6):** Kingdom Come stellte auf 960×600 und zurück, macOS verschob den Vorhang um 382 Punkte, und von 8.523 Blicken zeigte keiner eine Lücke. Der Schreibtisch ist beim Start nicht mehr zu sehen.
- [x] Dabei gefunden: Der Vorhang wurde zu weit zurückgeschoben und stand 2,5 s lang 764 Punkte zu tief, sein Inhalt also fast ganz unter dem Rand. Ursache: Zwei Meldungen derselben Umstellung lösten je eine Korrektur nach der alten Lage aus, und AppKit nahm seine eigene Verschiebung danach auch noch zurück. **Behoben:** `hold` schaut eine Sekunde lang alle 50 ms nach und verschiebt nie zweimal ohne Pause dazwischen (`GameBackdrop.back`, Test `GameOverlayTest`).
- [x] **Nachgemessen 23.12. 14:52 bis 14:55 (Bau 4f0f9a94, vier kurze Starts):** 33.908 Blicke, keiner mit einer Lücke. Zweimal verschob macOS den Vorhang um 382 Punkte, nach 34 und 51 ms stand er wieder bei −3000,−3000 und blieb dort, bis er planmäßig aufging. In diesen Millisekunden steht das Ladebild 382 Punkte zu hoch; verhindern lässt sich das nicht, das Verschieben macht AppKit.
- [x] Zweiter Bildschirm: Der Vorhang ragt jetzt auf jeder Seite hinaus, auf der kein anderer Bildschirm liegt, zuerst nach unten (23.12., `claude/nachschub-1223-04`). Vorher blieb er unten knapp, sobald ein Bildschirm darüber stand, und genau dort lag die gemessene Lücke. Daneben oder darüber ist jetzt gedeckt, auch beides zusammen. Test: alle 32 Anordnungen von fünf Nachbarn in `tests/GameOverlayTest`. Mit echtem zweiten Bildschirm nicht gesehen.
- [ ] (später) Offen: Steht ein Bildschirm direkt unter dem des Spiels (Fernseher über dem MacBook), kann unten für einen Moment eine Lücke bleiben, denn der Vorhang legt sich nie auf den anderen. Das Overlay (`GameOverlay.followDisplay`) folgt erst nachträglich; darunter liegt aber das Spiel, nicht der Schreibtisch.
- [x] **Live gezeigt 23.12. 00:17:** Kingdom Come ein zweites Mal (Thomas: „Ja, jetzt“), Rosetta übersetzt nichts. Erstes Bild nach 14,9 s statt 20,3 s (Startbild 00:17:39, großes Fenster 00:17:47, also 8 s statt 14 s), Einstellungen zurück „gleich“. Einmal übersetzen muss weiter der erste Start nach jeder neuen Engine-Fassung. Vergleichswert davor, 22.12. 23:24 mit der bisherigen Fassung: beim Öffnen wurde `winemetal.so` angefasst (22:40:23 → 23:24:47), in 45 s 17 Dateien neu übersetzt, zusammen 1,7 s.
- [x] **Updates von Mac-Fassungen laden nie von selbst** (Thomas, 22.12.: „valheim steht immer noch in der update warteschlange“). Valheim gehört zu Steam für Mac; das lief zuletzt am 13.12. bis 00:22 und hatte das Update (178 MB) auf 04:27 gelegt. Seitdem hat es niemand geöffnet: `SteamUpdateRound` weckt nur das Windows-Steam, und „Aktualisieren“ allein gibt es für Mac-Fassungen nicht (`PlayerUpdateRules.loadsAlone`). Die Liste zeigt trotzdem „wartet“. Bis dahin hilft „Spielen“ auf Valheims Seite: Steam für Mac geht auf und lädt zuerst. Weg nach `docs/recherche/updates.md` (Steam für Mac, Abschnitt 2 und Ablauf): wenn das Tor offen ist und das Windows-Steam nichts mehr lädt, Windows-Steam beenden, Steam für Mac unsichtbar starten, bis nichts mehr wartet, beenden, Windows-Steam wieder starten; nie nebeneinander (ein Konto, eine Anmeldung), nie bei einem Spiel. **Gebaut** (Thomas, 22.12.: „schau dir auch das update thema an“; `claude/mac-updates-04`): `MacUpdateRound` in `MacUpdates.swift`, Umschalten in `SteamSwitch.beginMacUpdates`/`endMacUpdates`.
  - Wann: Schalter für Hintergrund-Updates an, Tor des Planers offen, 5 min niemand am Mac, kein Spiel, kein Download, das Windows-Steam lädt nichts und zeigt kein Fenster, beide Steams merken sich dasselbe Konto, 10 GB frei. Wartet ein fälliges Update, alle 6 h, sonst einmal am Tag (so fallen auch neue Updates von Tomb Raider und Dying Light auf); nach einem Abbruch nach 1 h.
  - Ablauf: Windows-Steam beenden, Steam für Mac unsichtbar starten (auch das Anmeldefenster bleibt verborgen, die Runde endet dann), nach der Anmeldung 3 min Zeit zum Loslegen, laden bis nichts mehr kommt, beenden, Windows-Steam wieder an, wenn es vorher lief. Kommt der Spieler zurück, lädt ein begonnenes Update weiter; lädt noch nichts, ist nach 1 min Schluss. „Spielen“ übernimmt sofort: bei einer Mac-Fassung bleibt Steam für Mac gleich an, bei einem Windows-Spiel wechselt es. Ein Windows-Download, den der Spieler gerade startet, geht ebenfalls vor (`MacUpdateRound.makesRoom`).
  - Die Dateien von Steam für Mac bleiben unberührt. Beleg dafür, dass das reicht: Ist der Termin vorbei, lädt Steam in der Sekunde seines Starts (content_log des Windows-Steam, 17.12. 18:24:23, drei Spiele, „Priority Auto Update“). Am 13.12. fand Steam für Mac das Valheim-Update 5 s nach seinem Start. Grenze: Ein neues Update legt Steam selbst um Stunden bis Tage zurück (Valheim 4 h, beim Windows-Steam bis 12 Tage), so lange wartet auch die Liste. Kürzer ginge es nur mit `AutoUpdateBehavior 2` wie bei den Windows-Spielen, das wäre eine sichtbare Einstellung in Thomas' eigenem Steam (seine Entscheidung).
  - Dazu behoben: Steam für Mac schreibt den Ladestand erst am Ende in sein Manifest; die Liste hätte ein längeres Laden nach 5 min wieder „wartet“ genannt. Jetzt zählt, was angekommen ist (`LibraryModel.macProgress`).
  - Tests: `BackgroundUpdatesTest` (Verläufe, darunter Valheims), `SteamSwitchTest` (Umschalten mit dem Ersatz-Steam im Testordner, jeder Ausweg), `UpdatesBoardTest`; 22 absichtliche Fehler bemerkt.
- [x] **Live gezeigt 23.12. 03:22:** Runde begonnen nach 12 min ohne Eingabe und 5 min nach dem letzten Spiel, Steam für Mac 03:22:49 unsichtbar gestartet, Valheim 03:23:00–03:23:13 geladen und eingespielt (178 MB, Build 26249040 → 27032906, Status 4), Runde zu Ende 03:26:08 („nothing is left to load“), das Windows-Steam 03:26:15 wieder angemeldet. Vorher begann sie von 01:00 bis 03:10 nicht, weil der Mac nie 5 min ohne Eingabe war (Videos).
- [x] Schönheitsfehler dabei: Beim Beenden zeigte Steam für Mac gut eine Sekunde lang zwei Fenster (1152×721 und 540×217, 03:26:07.5–08.7). Losgelassen war `MacSteam.hold` schon seit der Anmeldung (`macUpdatesSignedIn`), danach schaut nur der Fensterwächter, einmal je Sekunde. **Gebaut (23.12., `claude/nachschub-1223-04`):** Zeigt Steam für Mac kein Fenster, wenn es beendet wird, schaut `MacSteam.quit()` bis zu seinem Ende alle 50 ms nach und blendet aus, was aufgeht. Ein Steam, dessen Fenster der Spieler gerade sieht, bleibt unberührt.
- [ ] (ansehen) Live bei der nächsten Runde für Steam für Mac: mit `beobachter` (Notizordner `live-2026-12-23/`) prüfen, ob beim Beenden noch ein Fenster zu sehen ist. Ob sich Steams Fenster mitten im Beenden ausblenden lassen, ist nicht belegt.

### Erster Start nie gestarteter Spiele (22.12., Thomas: „überprüfe weitere spiele um einen wirklich smarten start aller spiele zu gewährleisten“, `claude/startregeln-1222-04`)

Probe `tests/StartGuessProbe/run.sh --launch` über alle 25 installierten Windows-Spiele: Mit dem Startbefehl des Stores erkennt Nightforge bei jedem die Grafikschnittstelle. Danach Spieletests auf 89c949e8:

| Spiel | erster Weg | Ergebnis |
|---|---|---|
| Guardians of the Galaxy (Epic) | dxmt (R2b) | Fehlerfenster „Kein geeigneter D3D12 Adapter gefunden“, kein Bild |
| METAL GEAR SOLID V | dxmt | Bild nach 12,7 s, Ø 59 FPS |
| Kingdom Come, Hydroneer, Alan Wake | dxmt, d3dmetal, wined3d | gut (07:17–07:31) |
| ASTRONEER, It Takes Two | d3dmetal | Steam fragt zuerst den Spieler, angehalten |
| Mafia II (GOG) | wined3d | vom Spieletest ausgelassen, PhysX kommt erst beim echten ersten Start |
| Hold the door! | – | nur VR, ausgelassen |

- [x] **Ein Fenster, das nur DirectX 12 nennt, führt jetzt zu D3DMetal, in jeder Sprache** (`StartFailure.namesOnlyD3D12`, Regel `needs-d3d12`). Vorher kannte Nightforge nur englische Wendungen: Bei Guardians wäre DXVK mit demselben Fenster gefolgt, erst dann D3DMetal. Nennt der Text auch DirectX 11 oder älter, ändert er nichts. Der Vorhang nennt so ein Fenster jetzt „Das Spiel meldet einen Fehler“ statt einer Frage. Tests: `StartRulesTest`, `StartDiagnosisTest`, `SmallLogicTest`. **Gezeigt am 22.12. 09:50 (Bau 7ce66385, normales „Spielen“ bei Guardians ohne Vorwissen):** dxmt, Fenster „Kein geeigneter D3D12 Adapter gefunden“, im Vorhang als Fehlermeldung erkannt, nach dem Schließen (09:50:58) Diagnose `needs-d3d12`, um 09:51:09 Start auf d3dmetal ohne Umweg über DXVK, Bild um 09:51:25, danach 60 FPS. Die Spielseite zeigt „Automatisch · D3DMetal“. Das Schließen kam vom Koordinator über Wines `taskkill` ohne Zwang, anstelle des OK.
- [x] **Der Spieletest folgt einem Start jetzt wie „Spielen“** (23.12., `claude/nachschub-1223-04`). Vorher war das Warten auf das erste Bild (`waitForPicture`) im Spieletest aus; nach einem Fehlerfenster endete er mit „noWindow“, und Nightforge lernte nichts. Jetzt drückt Nightforge auch im Test OK in einem Fenster, das den nächsten Weg nennt, und ein Weg, der ohne Bild endet oder hängt, macht dem nächsten Platz. Weil ein hängender Weg dabei beendet wird, nimmt der Test vorher seine Stichprobe (`beforeHungEnds`, nie bei Cheat-Schutz); im Bericht steht dieser Weg als „hängt“. Das Beenden durch den Test selbst lehrt weiterhin nichts. Unverändert gibt der Test nach `gameTest.pictureWait` auf (120 s, „Spielen“ wartet bei einem arbeitenden Spiel 270 s). Tests: `GameTestTest`.
- [x] Live gezeigt 23.12. 14:38 (Bau af84b0d6): Guardians ohne Vorwissen im Spieletest, niemand hat etwas gedrückt. Bericht mit zwei Wegen: dxmt „noWindow“ (Fenster „Kein geeigneter D3D12 Adapter“, OK von Nightforge, exit 0), d3dmetal „picture“ nach 38,5 s ab „Spielen“ im Vollbild 1512×982. Gelernter Stand danach wieder wie vorher.
- [x] Guardians auf d3dmetal: Der Vorhang ging über einem Fenster von 1280×752 auf einem Bildschirm von 1512×982 auf, obwohl Nightforge das Vollbild eingetragen hatte („Full screen … window → 1512×982“, 09:47). Ob das Spiel danach selbst ins Vollbild geht, ist nicht gesehen. Beim Laden stand das Bild einmal 9 s. **22.12. 13:03:** Gut 35 s nach dem Bild stand das Fenster immer noch bei 1280×752, mittig auf dem Bildschirm (Fensterliste). Von selbst wird es also in dieser Zeit nicht größer. Am 22.12. 18:18 und 18:19 zweimal dasselbe Fenster. **Ursache belegt (22.12. 18:21):** Um 09:47:31 trug Nightforge das Vollbild ein und merkte sich das Spiel in `resolutionScreenKeysFitted`: Ab da gilt ein Fenster als Wahl des Spielers. Derselbe Start lief auf dxmt und scheiterte an DirectX 12; dabei schrieb das Spiel um 09:47:36 seine Vorgabe zurück (`Fullscreen=0`, 1280×720; Zeitstempel des Schlüssels in user.reg, seither unverändert). Jeder spätere Start ließ das Fenster darum in Ruhe. Am 10.11. lief es mit demselben Eintrag im Vollbild, da scheiterte kein Start davor. Abhilfe: das Spiel erst dann als angepasst merken, wenn nach dem Eintragen ein Bild kam; bis dahin vor jedem Start neu eintragen. Dabei prüfen: `user.reg` auf der Platte hinkt bis zu 30 s nach, der zweite Start im selben „Spielen“ liest also womöglich noch den alten Stand. Betrifft auch andere Spiele von Eidos Montréal, Crystal Dynamics und Square Enix mit solchen Schlüsseln. **Gebaut** (Thomas, 22.12.: „Ja, beheben“; `claude/vollbild-merker-04`), siehe nächster Punkt.
- [x] **Ein Fenster gilt erst nach einem Bild als Wahl des Spielers** (`GameResolution.screenPlan`, `ScreenKnown`; Spiele mit `Fullscreen`-Schlüsseln von Eidos Montréal, Crystal Dynamics und Square Enix). Jeder Start im Vollbild wartet auf sein Bild (`resolutionScreens`: `waiting`), das Bild oder ein Start, der als gelungen zählt, macht daraus `seen` (`LaunchHealth.pictureShown`, `confirm`). Ein Fenster nach `waiting` kam vom Spiel und wird wieder Vollbild, auch Wochen später nach einem Fehlstart. Nach einem Start ohne Bild wird alles neu eingetragen, weil `user.reg` bis zu 30 s nachhinkt. Alte Merker (`resolutionScreenKeysFitted`): ein Fenster von 1280×720 wird einmal Vollbild, eines in anderer Größe bleibt das des Spielers. Tests: alle Startfolgen als Zustände durchlaufen, sieben absichtliche Fehler bemerkt. Nicht zu erkennen: Der Spieler wechselt zwischen Fenster und Vollbild, startet innerhalb von 30 s neu, und dieser Start scheitert.
- [x] Live nach dem Einspielen: Guardians über „Spielen“ (gelernter Stand bleibt, der alte Merker ist da): Protokoll „Full screen Guardians of the Galaxy: window → 1512×982“, beim Vorhang ein Fenster in Bildschirmgröße. Danach ohne Vorwissen: erster Start auf dxmt scheitert, vor d3dmetal steht „no picture since the last time, again → 1512×982“, Bild im Vollbild. **Gezeigt am 22.12. 20:29–20:32 (Bau fbad8e79):** Mit altem Merker „window → 1512×982“, Fenster 1512×982 auf 1512×982, Bild nach 17 s. Ohne Vorwissen: dxmt scheitert, OK gedrückt, „no picture since the last time, again → 1512×982“, d3dmetal mit Fenster 1512×982. `user.reg` sagte zwischen beiden Versuchen (20:31:18) noch Vollbild, der Schlüssel änderte sich aber um 20:31:22 beim erneuten Eintragen: Der Fehlstart hatte ihn zurückgesetzt, die Datei hinkte nach.
- [x] **Geprüfte Profile für REANIMAL (dxmt) und Guardians (d3dmetal, Steam und Epic)** in `profiles/mac.json`. Bei den Spielern erst mit der nächsten signierten Liste.
- [ ] (Release) **Die DirectX-Liste fehlt bei allen Spielern** (`agw.json` auf main ist vom 2.11., ohne `directX`; siehe auch oben). Dadurch greift die Ausnahme in R2b nie, und die Quote 20/22 gilt draußen nicht: Ohne die Liste sind es 19/22. Der Bot-Vorschlag in PR 40 (`bot/profiles`, 21.12.) enthält sie, 2.487 Spiele, Guardians darunter. Er wartet auf Thomas' Signatur.
- [ ] (später) **Kandidat R7: Unreal ab 5.1 mit DirectX-11-Shadern im Paket → DXMT zuerst.** Merkmal: Der Index der `.pak`- und `.utoc`-Dateien nennt `PCD3D_SM5`. Ab 5.1 braucht DirectX 12 dort SM6, SM5 liegt also nur bei, wenn das Spiel DirectX 11 unterstützt. REANIMAL (5.4) hat beide und läuft auf DXMT, auf D3DMetal stürzt es ab. Bei Unreal 4 sagt SM5 nichts, weil es für beide gilt; bei Dead Island 2 und Wukong ist der Index verschlüsselt. Bisher ein Spiel dafür, die Hürde verlangt zwei. Es fehlen Spiele mit Unreal 5: The Last Caretaker Demo (5.7) wäre die Gegenprobe. **Geprüft am 23.12.:** In Thomas' Steam-Bibliothek steht schon Palworld (1623730, Unreal 5, startet laut mehreren Anleitungen von sich aus mit DirectX 11), nichts zu kaufen, nur zu laden. VEIN (1857950) nennt nur DirectX 12, Moon Mystery (Epic) ist laut PCGamingWiki Unreal 4. **Palworld geladen am 23.12. (Thomas: „ja palworld laden“):** Unreal 5.1, ein unverschlüsseltes Paket, der Index nennt `PCD3D_SM5` und `PCD3D_SM6`. Das Merkmal passt also bei beiden Spielen, und das Lesen dauert unter einer Sekunde. **Trotzdem vorerst nicht einbauen:** R7 sollte Abstürze wie den von REANIMAL auf D3DMetal vermeiden, und die sind behoben; R1 trifft beide Spiele jetzt vermutlich auch so. Offen: Palworld auf D3DMetal starten (DXMT ist mit winecx gezeigt). Der erste Start war am 27.12. auf `dxmt -dx11`, 60 Bilder im Menü: R7 hat damit sein zweites Spiel. Offen bleibt D3DMetal. Fällt es dort durch oder ist es klar langsamer, kommt R7 wieder dran.
- [x] Just Cause 4 gilt als DirectX 11 und 12, weil der Programmtext `D3D12CreateDevice` nennt. Die Schnittstellen-Kennungen in der Datei zeigen nur DirectX 11 (`IID_ID3D11Texture2D`, kein `IID_ID3D12Resource`). Der Weg stimmt trotzdem (R2b → dxmt). Guardians lässt sich so nicht trennen, es trägt beide Kennungen. **Gemessen am 25.12. (`claude/start-rest-04`), eine Regel über die Kennungen ist nicht gebaut:** Gelesen wurden die Programme von 24 installierten Spielen (Counter-Strike und Overwatch nicht, Cheat-Schutz; `drift.py` am selben Tag: 25 Spiele des Maßstabs wie heute gelesen), je neun Kennungen von DirectX 12 und fünf von DirectX 11 als 16 Byte. Zwölf Programme nennen `D3D12CreateDevice` im Text. Elf tragen alle neun Kennungen von DirectX 12: zehn Spiele, die es wirklich haben (ASTRONEER, Wukong, God of War Ragnarök, Hydroneer, It Takes Two, Palworld, REANIMAL, Dead Island 2, Deliver Us Mars, Hogwarts), und „Hold the door!“ (Unity 5.6), dessen Spieler jede Schnittstelle mitbringt und das zu Recht als DirectX 11 zählt. Just Cause 4 trägt keine. Fehlen die Kennungen, ist es also kein DirectX 12 (ein Spiel, kein Gegenbeispiel); sind sie da, sagt das allein nichts. Eine Regel änderte aber keinen ersten Weg, 0 von 24: Just Cause 4 bliebe mit DirectX 11 allein auf `dxmt`, und nur zwei installierte Spiele lesen DirectX 12 überhaupt aus dem Text (God of War Ragnarök, Just Cause 4). Dagegen spricht: R2b verlöre eines seiner zwei Spiele (es ruht auf Just Cause 4 und Overwatch), und ein Spiel, das seine Kennungen in einer DLL hält, fiele von D3DMetal auf DXMT. Umgekehrt taugen die Kennungen nicht: God of War Ragnarök trägt alle fünf von DirectX 11 und ist DirectX 12 allein. Wieder aufnehmen, wenn ein Spiel wegen des Textes auf dem falschen Weg beginnt.
- [x] **Nightforge drückt OK in einem Fehlerfenster, das den nächsten Weg selbst nennt** (Thomas, 22.12.: „Ja, selbst schließen“; `claude/fehlerfenster-selbst-04`). `NextStart.wayNamed(byBox:)` entscheidet: Das Fenster meldet einen Fehler und fragt nichts, sein Text nennt eine Grafikebene, und genau auf ihr käme nach der Entscheidung für Fehlstarts der nächste Start. Alle anderen Fenster bleiben beim Spieler: Fragen, Texte ohne Ebene, ein Weg, der in diesem „Spielen“ schon dran war, ein bewährter Weg, von Hand gewählte Grafik, Spiele über einen fremden Launcher und alle mit Cheat-Schutz. Gedrückt wird mit `pad-answer.exe`, dem Helfer für das Pad, höchstens dreimal je Start; steht das Fenster nach 8 s noch, gehört es dem Spieler wie bisher. Der Vorhang bleibt oben und sagt „Das Spiel meldet einen Fehler“ und „Nightforge kümmert sich um den Rest.“, beide Sätze gab es schon. Tests: `StartDiagnosisTest`, `SmallLogicTest`. **Gezeigt am 22.12. 10:58:** Der Helfer schließt Guardians' Fenster in unter einer Sekunde, das Spiel beendet sich danach selbst.
- [x] Live nach dem Einspielen: Guardians ohne Vorwissen (gelernten Stand sichern, leeren, danach zurück) über „Spielen“: kein Fenster zu sehen, im Protokoll „names the way to come (d3dmetal) – Nightforge presses OK in it“ und „exit 0“, dann Bild auf D3DMetal ohne einen Klick. Im Spieletest war es aus (seit 23.12. an, siehe oben). **Gezeigt am 22.12. 13:02 (Bau c47d5bc6, über „Spielen“, niemand hat etwas gedrückt):** Start auf dxmt 13:02:08, Fenster erkannt, „presses OK in it“ und „exit 0“, der Vorhang blieb oben, nächster Start auf d3dmetal 13:02:36, Bild 13:02:50, also 44 s nach dem Klick. Gelernter Stand danach wieder wie vorher.
- [x] **Kein Umweg mehr über einen Weg, den der Grund eines Fehlstarts ausschließt** (Thomas, 22.12.: „Ja, beheben“; `claude/umweg-ausgeschlossen-04`). Befund vom 22.12. 13:03: Guardians hatte gerade gesagt, dass es DirectX 12 braucht, lief auf d3dmetal, endete 58 s nach dem Bild nicht über Nightforge, und der nächste Start sollte DXVK nehmen. Jetzt merkt sich Nightforge die ausgeschlossenen Wege (`NextStart.ruledOut`, `State.ruledOut`): ohne DirectX 12 keiner für ein Spiel, das es verlangt; derselbe abgelehnte Schalter; Direct3D 9 ohne Gerät auf D3DMetal und DXMT. Ein Absturz oder ein stilles Ende schließt nichts aus. Nach einem kurzen Blick bleibt das Spiel dann auf seinem Weg. Erst nach dem vierten kurzen Ende in Folge (`LaunchHealth.doubt`) bekommt ein ausgelassener Weg doch einen Start, damit ein falsch gelesener Grund nicht endgültig ist; zeigt so ein Weg ein Bild, gilt der Ausschluss nicht mehr.
- [x] Derselbe Fehler innerhalb eines „Spielen“: Stand D3DMetal in der Liste vor dem gescheiterten Weg, ging es nach dem DirectX-12-Fenster zu DXVK, und das Fenster blieb beim Spieler. Jetzt kommt D3DMetal als Nächstes, sofern es in diesem „Spielen“ noch keinen Start hatte, und Nightforge drückt auch hier OK (`LaunchHealth.within`, `NextStart.wayNamed`). Tests: `LaunchHealthTest`, `StartDiagnosisTest`, `StartJourneyTest` (74 Spielverläufe: das Fenster höchstens einmal).
- [x] Live nach dem Einspielen: Guardians ohne Vorwissen, 20 s nach dem Bild ohne Nightforge beenden, noch einmal „Spielen“: Protokoll „its failed start rules out …“, danach „it stays“, zweiter Start direkt auf d3dmetal ohne Fenster. **Gezeigt am 22.12. 18:18 (Bau b2d81d09, über „Spielen“):** erster Start dxmt → Fenster, OK gedrückt → d3dmetal, „its failed start rules out DXMT (Metal), DXVK (Vulkan)“, 22 s nach dem Bild beendet, „it stays“. Zweiter Start 18:19:30 direkt auf d3dmetal, kein Fenster, Bild nach 15 s, wieder „it stays“. Gelernter Stand danach wie vorher.

## Eingespielt am 21.12. um 18:04: d2fb3e56 (`claude/reflex-vorab-04`)

Enthält bb388954 (unten) und die Vorab-Erkennung des Reflex-Moduls. Geprüft: Steam meldet sich nach 9 s an, die Bibliothek zeigt wie vorher 136 Spiele, kein Absturz; Sandrocks Erststart steht unten bei „Den einen Absturz beim ersten Start vermeiden“.

## Eingespielt am 21.12. um 14:31: bb388954 (`claude/befunde-1221-04`)

- [x] **Nach dem Einspielen geprüft (14:31–14:40):** Steam nach 6 s angemeldet, kein Absturz. Die Bibliothek zeigt 136 Spiele, mit dem
  Steam-Filter 65 (18 installiert); dazu kommen 39 ausgeblendete Steam-Spiele, zusammen 104 bei 103 gekauften plus kostenlosen Titeln. Der Ring
  zeigt das eine offene Update, seine Liste öffnet, und ein Klick auf die Zeile führt zur Seite des Spiels.
- [x] **Gelöschter Termin:** Beim Start um 14:31 stand der Termin von „Steamworks Common Redistributables“ auf „0“, und Steam las die Datei ohne
  Fehler ein. Das Paket war schon aktuell, das beweist also noch nicht, dass Steam danach sofort lädt.
- [ ] (ansehen) **„Aktualisieren lädt nur“ mit einem echten Update (LIVETEST A6c):** Am 21.12. war bei keinem Windows-Spiel eines offen. Das wartende
  Valheim (178 MB) gehört zu Steam für Mac, dort bleibt „Aktualisieren & spielen“. Warten, bis das nächste Windows-Update da ist.

## Nachtlauf 21.12. (03:37–04:11, Bau 8f21be40, `claude/startbefunde-04`)

Ohne Zuschauer gefahren: Bildfehler, Ton und Pad sind ungeprüft. Protokoll aus `wine.previous.log` und `wine.log` (Wechsel um 03:48).

| Spiel | Weg | Bild nach | FPS Ø / tiefste 10 s | Ergebnis |
|---|---|---|---|---|
| My Time at Sandrock (erster Start) | dxmt → dxvk → d3dmetal | 77 s | 58 / 49 | läuft auf D3DMetal, zwei Abstürze davor |
| Deliver Us Mars, 10 s | d3dmetal | 20 s | – | beendet, Weg blieb |
| REANIMAL, 15 s | dxmt -dx11 | 13 s | – | beendet, Weg blieb |
| Wukong Benchmark | d3dmetal | 56 s | 55 / 18, danach fest 60 | gut |
| OxyRail | dxmt -force-d3d11 | 36 s | 59 / 51 | gut |
| REANIMAL | dxmt -dx11 | 13 s | 60 / 57 | gut |
| Dead Island 2 | dxmt -dx11 | 15 s | 65 / 60 (kein Limit) | gut |
| Deliver Us Mars, 10 min | d3dmetal | 13 s | 60 / 45 (beim Laden) | gut, kein „still picture“ |

- [x] H8, H9 (Sandrock als erstes Spiel ohne Profil): Vorhersage dxmt, getragen hat d3dmetal, `blind: 0/1`, der Fehlschlag bleibt stehen. Unity 2021.3, nicht 2019.4.
- [x] F6, soweit ohne Augen prüfbar: `steamwebhelper` steht neben Epic-Spielen auf Priorität 4. Neu: `steam.exe` stand dort auch oft auf 4 (Epic, Wukong, 04:13 ganz ohne Spiel), bei OxyRail und REANIMAL auf 46. Das Skript fasst `steam.exe` nicht an; Ursache: macOS' Spielmodus (nicht App Nap), siehe „`steam.exe` auf Priorität 4“ unten.
- [x] Aus H14: das kurze Beenden (10 s, 15 s) lässt den Weg stehen; keine Fehlalarme „still picture“ bei Deliver Us Mars (10 min) und im ruhigen Menü. Offen aus H14 bleibt der Rest (Standbild, „startet nicht?“, „Spiel neu starten“).
- [x] Sandrock: Absturz auf Adresse 0 aus `GfxPluginNVIDIAReflex.dll` (Unity-Reflex) auf DXMT und DXVK, geladen war D3DMetals `nvapi64`. Eine eigene Regel „nvidia-reflex“ (`StartDiagnosis.isReflexJump`, nur dieses Modul und nur der Sprung auf 0; „nvidia-interface“ bleibt wie für Overwatch) schaltet nvapi64 und nvngx aus, derselbe Weg noch einmal; ist der Absturz gleich, geht es auf der Leiter weiter. Das Mittel wird für das Spiel gemerkt (`LearnedFixes`, `steps` nennt „nvidia-reflex“), **gilt aber nie auf D3DMetal** (`Learned.dllsOff(on:)`): dort bleibt das Rezept wie ohne das Mittel, es sei denn „nvidia-interface“ hat die DLLs auch verlangt. Ein Reflex-Sprung auf D3DMetal selbst löst keinen gleichen Start mehr aus (`NextStart.after`), sondern den nächsten Weg oder das Ende. Der Weg, der trug, bleibt damit unberührt; bei Cheat-Schutz greift nichts.
- [x] **Sandrock läuft auf DXMT mit dem Mittel (Spieletest 21.12. 14:41–14:45, Bau bb388954, gemerkter Stand vorher gelöscht):** Der erste Start auf dxmt
  stürzte wie in der Nacht ab, die Diagnose „nvidia-reflex“ hielt nvapi64 und nvngx draußen, der zweite Start auf demselben Weg hatte 7 s später
  ein Bild (50 s nach dem ersten Start). Ø 59 FPS, tiefste 10 s 53 (nur beim Laden), dann fest 60 mit höchstens 21 ms je Frame; auf D3DMetal waren es 58 / 49.
  Gemerkt ist jetzt dxmt mit dem Mittel. Bild, Ton und Pad hat niemand beurteilt. `fixtures/blind.json` bleibt bei `blind: 0/1`: Der allererste
  Start auf dem vorhergesagten Weg trug nicht, das Mittel kam erst danach.
- [x] **Den einen Absturz beim ersten Start vermeiden** (gebaut 21.12. auf `claude/reflex-vorab-04`, live bestätigt am selben Tag um 18:06): Bringt ein Spiel die Datei
  `GfxPluginNVIDIAReflex.dll` mit (genau sie, Groß-/Kleinschreibung egal; seit dem Umbau auf Regeln siehe „Abhilfen als Regeln der Liste“: `GameAnalysis.fileNames`, die Regel `reflex-module` in `profiles/way-rules.json`), hält `StartRecipe.ahead` nvapi64 und nvngx
  schon beim ersten Start auf DXMT und DXVK draußen. Das ist die einzige Stelle, die das entscheidet; Rezept, gemerktes Rezept und Protokollzeile
  („… brings Unity's Reflex module: nvapi64, nvngx stay unloaded on dxmt“) folgen ihr. Es gilt nie auf D3DMetal, nie bei Cheat-Schutz (`handsOff` und
  Analyse), nie, wenn das Profil nvapi64 oder nvngx nennt, und nie für einen Weg, der schon trägt (`LaunchHealth.provenWith`: bestätigt oder war es bis
  `recipeChanged`, ohne gemerktes Rezept oder mit geladenem nvapi64 bleibt das Rezept, wie es war, also kein `recipeChanged`, keine neue Beobachtung;
  trägt er mit beiden draußen, ist es dasselbe Rezept). Nichts kommt in `LearnedFixes`; die Regel nach dem Absturz bleibt als Netz für Spiele, deren Datei
  nicht gefunden wird (Dateien tiefer als vier Ordner sieht die Analyse nicht). Ein Absturz mit dem Sprung auf einem Start, der die DLLs schon draußen
  hatte, geht auf den nächsten Weg statt auf denselben Start noch einmal. **Beleg (Spieletest 21.12. 18:06–18:08, Bau d2fb3e56, gemerkter Stand
  samt gelernter Mittel vorher gelöscht):** Sandrock kam auf dxmt gleich im ersten Anlauf ins Bild, 27 s nach dem Start (mittags mit dem einen Absturz 50 s), die
  Protokollzeile steht da, weder nvapi64 noch nvngx wurde geladen, das Mittel nach einem Absturz wurde nicht gebraucht. Bildrate über nur 90 s im Akkubetrieb:
  Ø 55, tiefste 10 s 44. Die ersten 40 s (Laden) gleichen dem Lauf vom Mittag, dann 60; danach zwei Hänger von 1,0 und 1,3 s. Beim ersten war kurz eine andere
  App vorne, die Ursache des zweiten (letzte 10 s vor dem Beenden) ist offen. Kein Vergleichswert für die Leistung.
  **Unbelegt:** Ob andere Unity-Spiele mit diesem Modul dasselbe brauchen, ist nicht gesehen.
- [x] **REANIMAL auf D3DMetal:** Absturz nach 13 s (21.12. 02:27, `EXCEPTION_ILLEGAL_INSTRUCTION`, Steam: exit code 3); D3DMetal gilt dort nicht als gescheitert (`fixtures/games.json`). **Lauf 22.12. 00:47 mit AVX aus:** Bild nach 16,9 s, Absturz 6 s später, dieselbe Ausnahme, also nicht AVX. Der Minidump nennt die Stelle: `os_unfair_lock_assert_owner` in macOS' `libsystem_platform.dylib`, eine absichtliche Notbremse (ein Faden prüft eine Sperre, die er nicht hält). Der Stapel im Bericht des Spiels (WS2_32 ← THQGDSCore am 21.12., `WaitForSingleObject` am 22.12.) ist der wartende Berichtsfaden, nicht die Fehlerstelle. `fixtures/games.json` führt D3DMetal für REANIMAL seit dem 22.12. als gescheitert (drei Abstürze in drei Starts); auf DXMT läuft es.
- [x] **Wer die Sperre prüft: geklärt am 23.12., und es betrifft nicht nur REANIMAL.** macOS findet die Kennung eines Fadens über das Register `gs` (`gs:0x18`), Windows dort seinen eigenen Block. In allen drei Dumps ist die Kennung 0, der Faden lief also mit dem Windows-Wert durch macOS' Code. Zweimal fiel es beim Freigeben von Speicher auf (`nanov2_madvise_block_locked`, gerufen aus D3DMetals `libmetalirconverter`, Faden „PSOPrecompilePool“), einmal beim Freigeben einer Sperre, die inzwischen einem anderen gehörte (`_os_unfair_lock_unowned_abort`, „RHISubmissionThread“). Vier der sechs Wukong-Dumps auf diesem Mac (29.11. und 8.12.) zeigen dasselbe, dort auf „RHIThread“ und „RHISubmissionThread“.
  Ursache in winecx 4.7.3 (`dlls/ntdll/unix/signal_x86_64.c`, `leave_handler`): Nach jedem Signal setzt Wine `gs` auf den Windows-Block, wenn der Faden nicht auf Wines eigenem Stapel steht. D3DMetal läuft auf dem Stapel des Spiels. Es genügt also, dass ein Faden darin seinen Stapel vergrößert oder kurz angehalten wird. Nötig ist das Umsetzen dort nicht: Rosetta reicht Windows-Code seinen Block auch so, seit Apples Brücke die Windows-Module anmeldet (mit einem kleinen Programm nachgemessen).
- [x] **Behoben im eigenen Code** (`wrapper/d3dmetal-registers.c` in `hide-steam-dock.dylib`, `claude/nachschub-1223-04`): Verlangt Wine nach einem Signal den Windows-Block, bleibt der Faden bei dem von macOS. Nur mit geladenem D3DMetal, Nightforges Kennzeichen und der Freigabe für genau diesen Start, nie bei Anti-Cheat; Wine selbst bleibt unverändert. Die Freigabe (`D3DMetalPace`) gibt es dafür jetzt auch bei Starts ohne Bildratengrenze, sie sagt dann 0. Test `D3DMetalPaceTest` (`signals.c` macht nach, was Wines Handler tut: ohne die Bibliothek „lost“, mit ihr „whole“; sieben absichtliche Fehler bemerkt).
- [x] **Im Spiel gezeigt am 23.12. (Bau 1b4caad7):** REANIMAL auf D3DMetal zweimal je gut 2 min mit 60 FPS, kein Absturz (15:19 und 15:56; vorher drei Abstürze in drei Starts nach 6–13 s). Wukong Benchmark auf D3DMetal 90 s mit 60 FPS, kein Absturz (15:50). In allen Läufen steht „a signal came, and the thread kept macOS's block“ im Protokoll, der Fall trat also ein und wurde abgefangen. `fixtures/games.json` führt REANIMAL jetzt auf beiden Wegen als belegt; die erste Wahl trifft damit 21 von 22 Spielen statt 20. Das Profil bleibt bei DXMT (Bild nach 7 s statt 8,5–17 s).
- [x] **Dead Island 2 auf D3DMetal ist ein anderer Fehler:** auch mit Bau 1b4caad7 Absturz 20,4 s nach dem Bild (23.12. 16:00). Alle drei Berichte (13.12. 00:03 und 00:08, 23.12.) zeigen dieselbe Stelle: Das Spiel kopiert in seinem DirectX-12-Teil eine Textur zeilenweise (1.920 Byte je Zeile, Ziel 2.048) und liest dabei über das Ende der Quelle hinaus (0xc0000005 in `ucrtbase`, gerufen aus `DeadIsland-Win64-Shipping.exe+25385fe`). Warum die Quelle zu kurz ist, ist offen. Das Spiel läuft auf DXMT, D3DMetal bleibt dort als gescheitert eingetragen.
- [x] **Spieletest zählt REANIMALs Absturz als Bild:** Bericht 22.12. 00:47 „picture … good“, obwohl das Spiel 6 s nach dem Bild abstürzte; danach stand das Fenster von `CrashReportClient.exe` vorne und galt als Bild des Spiels (`check.start` = tooShort, Protokoll „left a crash report after its picture“). Ein Absturzbericht kurz nach dem Bild sollte im Bericht als Absturz stehen. **Gebaut (c8f9e179, `claude/kleine-befunde-04`):** Ein Absturzbericht, der nach dem Bild geschrieben wurde (`CrashSigns`, Dateidatum), gibt dem Eintrag `secondsToCrash` (Sekunden vom Bild bis zum Bericht), `issues` „crashed“ (also `result` „problems“) und `check.start` „crashAfterPicture“; report.md schreibt „N s nach dem Bild abgestürzt (Absturzbericht)“. Das Spielen bricht dann ab, statt die Spielzeit mit dem Fenster des Absturzmelders zu füllen. `outcome` bleibt „picture“ (das Spiel zeigte eines; `scripts/laeuft-liste.py` liest „crashed“ in `issues`). Test in `tests/GameTestTest`; nicht in einem Spiel gesehen. **Live gezeigt 22.12. 07:14 (Bau 89c949e8, REANIMAL auf D3DMetal):** result „problems“, `check.start` „crashAfterPicture“, 7,6 s nach dem Bild, der Test endete gleich.
- [x] **Hinweis eines Spiels bleibt beim nächsten stehen:** „Ubisoft Connect wurde beendet, bevor Far Cry® 3 gestartet ist …“ stand noch, als REANIMAL startete, und kam in dessen Spieletest-Bericht. Prüfen, ob der Hinweis beim Start eines anderen Spiels weg sein soll. **Gebaut (bd335687):** Meldungen, die zu einem Spiel gehören (`gameMessage(_:for:)`, die Starter- und Battle.net-Meldungen, „Steam didn't respond“), merken sich ihr Spiel; `launch` räumt eine solche Meldung weg, wenn ein anderes Spiel startet. Beim selben Spiel bleibt sie bis zum neuen Start, Meldungen ohne Spiel (Platz, Rosetta) bleiben. Test `GameOverlayTest`. Nicht in der App gesehen.
- [x] **Unreal-Absturzberichte unter Wine:** für die Fehlerstelle die Ausnahme im `UEMinidump.dmp` lesen, nicht den Stapel in `CrashContext.runtime-xml`. Adressen um 0x7ff8… liegen in macOS' Bibliotheken; Nightforge könnte das beim „crash report after its picture“ selbst auslesen und ins Protokoll schreiben. **Gebaut (d4f5e60e):** `CrashDump` kennt den gemeinsamen x86_64-Bibliotheksbereich (`mach/shared_region.h`: Basis 0x7FF800000000, Größe 0x7FE000000), `summary` sagt „in macOS' own libraries“; die Regel „illegal-instruction“ gibt für eine solche Falle kein `.noAVX` (Diagnose ohne Mittel, auch bei Wines oder Unreals Wort „illegal instruction“). Bibliothek und Funktion nennt Nightforge nicht: Das geht nur mit einem laufenden x86_64-Prozess derselben Wine-Sitzung (`vmmap`/`atos`), Nightforge selbst läuft als arm64 (Benennung per `dladdr` gebaut und wieder herausgenommen, weil sie im Produkt nie lief). Das ist Handarbeit für die Fehlersuche. Die zwei REANIMAL-Dumps (21.12. 02:27 und 22.12. 00:48) liegen trotz gleichen Hochfahrens 0xB2F0000 auseinander; erklärt, nicht gemessen: Der gemeinsame Bibliotheksbereich (vm_shared_region) wird gezählt und mit dem letzten x86_64-Prozess abgebaut. Die Protokollzeile „left a crash report after its picture“ trägt die Zusammenfassung (`, its dump: …`). Tests mit selbstgebauten Dumps (`StartDiagnosisTest`, `SelfHealTest`). **Noch nicht live gesehen:** die Protokollzeile mit „in macOS' own libraries“. Beim Spieletest am 22.12. 07:14 beendete der Test das Spiel vorher.
  Dass dieser Start unbeobachtet lief, ist erledigt (22.12., „REANIMAL nach Steams Update unbeobachtet gestartet“ oben): Der Spieler wählte „Zurück zu Nightforge“, weil
  „Steam antwortet nicht“ im Moment des Update-Endes von selbst kam. Diese Frage wartet jetzt 90 s nach Steams Arbeit. Offen bleibt der Absturz: Spieltest
  „REANIMAL auf D3DMetal mit AVX aus“.
- [x] **`steam.exe` auf Priorität 4** neben Spielen. **Ursache (21.12., macOS-Protokoll, nicht App Nap):** Nightforge trägt die Kategorie „Spiele“, macOS hielt es für ein Spiel; sobald der Vorhang oder der Konsolenmodus im Vollbild stand, begann eine „Full screen gaming session“, „Game mode enabled“, und `launchservicesd` setzte alle anderen Programme auf die Rolle „Background“ (Priorität 4, Effizienzkerne). Belege: Steam-Starts Background 11,6 / 12,4 / 12,2 s, UserInteractive 3,5 / 3,3 s; Sandrock 18:06:35–18:06:55 auf Background; Nightforge nach vorne → 0,1 s später Steam auf Background, anderes Programm vorne → zurück. Probe mit Mini-Apps: Kategorie Spiele = erkannt, mit `LSSupportsGameMode` false = nicht erkannt. Zweite Probe im Vollbild: ein Bündel wie „Nightforge Game“ (true) bekommt den Spielmodus durch sein eigenes Vollbild-Fenster, es braucht Nightforges Sitzung nicht. **Gebaut:** `LSSupportsGameMode` = false in `Resources/Info.plist` (Kategorie bleibt, `InputRouter.frontAppIsGame` liest sie); „Nightforge Game.app“ (`Engine.swift`, der Lader, gewählt über `Prefs.gameMode`) behält true, also gilt der Schalter „Spielmodus“ weiter für das laufende Spiel; Verknüpfungs-Programme (`GameShortcut`, ohne Fenster, nur Übergabe) und der Helper (ohne Kategorie) bleiben unverändert. Test `tests/test_game_mode_plist.py`. **Live gezeigt 22.12. (Bau 1bfe4910):** Steam-Neustarts hinter dem Vorhang 3,45 und 3,79 s (vorher 11,6–12,4 s), Sandrock bis zum Bild 19,2 s (vorher 27 s), `steam.exe` und Spiel UserInteractive statt Background, solange der Vorhang steht; im Spiel „Game mode status is now on“, Nightforge vorne „paused“ (`docs/LIVETEST-0.4.md`, Punkt 0). Mit Schalter „Spielmodus“ aus blieb er im laufenden Spiel aus (OxyRail, 22.12. 07:15). **Offen:** Pad im Konsolenmodus wie bisher.
- [x] **`tests/TextScaleRenderTest` zeichnet die ganze `LibraryView`** und startet damit über `startInput()` die Wächter der App. Laut Code kann
  einer davon ein Steam für Mac beenden, das während der Kette geöffnet wird (gelesen am 21.12., nicht gesehen). Die Abfrage von Epics
  Gratisspiel ist seit dem 21.12. in `tests/Shared/ModelWorld.swift` abgeschaltet; die Wächter brauchen dasselbe.
  **Gebaut:** `ModelWorld.begin()` setzt `LibraryModel.watchersOff`; `LibraryModel.libraryAppeared()` (statt des `onAppear`-Blocks in `LibraryView`)
  und `startInput()` tun dann nichts. Kein Schlüssel, keine Einstellung, nur die Tests setzen es (`tests/test_library_watchers.py`); die Render-Reihe
  prüft `inputStarted` (ohne den Schalter rot, Bilder gleich).

## Backlog 20.12. (`claude/backlog-04`)

Auf dem Nachtpaket (0c335af0), alles ohne Live-Test gebaut und in keinem Spiel gesehen. Alle offenen Kästchen dieser Datei sind geprüft
und eingeteilt (`docs/BACKLOG-2026-12-20.md`); was übrig ist, braucht ein Spiel, eine Wahl von Thomas oder Push und Paketbau. Gebaut:
das Beenden-Skript nimmt die Erlaubnisdatei des Frame-Limits mit (dfe39240), Leistungsanzeige und Game Mode gelten beim nächsten
Spielstart (d27714f7), Steam-Spiele aktualisieren im Hintergrund, Schalter ab Werk aus (86c9e3a6), die Selbstreparatur über viele Plays
durchgespielt mit fünf geschlossenen Lücken (50d1f0a7), fünf Funde eines fremden Gegenlesens behoben (41ee78eb; es hat auch 81d4ec09
aus dem Nachtpaket gelesen), und solange die Bibliothek eines Laufwerks in Steam für Mac eingetragen wird, startet nichts anderes
dieses Steam (99b38a3c). Damit steht nichts mehr an, was ohne Live-Test und ohne Entscheidung baubar wäre.
- [ ] (ansehen) Live: H14, A6b und F2b in `docs/LIVETEST-0.4.md`, dazu die Blöcke des Nachtpakets. Aus H14 sind das kurze Beenden und die Fehlalarme bei ruhigem Menü seit dem Nachtlauf 21.12. erledigt (siehe dort), der Rest offen.
- [x] Überholt durch `docs/RELEASE-0.4.0-LIVE.md`. Testrunde ab 21.12. (Bau 8f21be40): Kurzliste oben in `docs/LIVETEST-0.4.md`, ausführlich in `docs/TESTRUNDE-21-12.md`.

## Nachtpaket 20.12. (`claude/nachtpaket-04`)

Auf dem Testbau Dienstag (895c26c7, der für Thomas' Test unverändert bleibt), ohne Live-Test gebaut, jeder Schritt mit grüner Kette:
FramePacing lernt auch auf D3DMetal (2ce59883), Steams Browser tritt neben Epic-, GOG- und Battle.net-Spielen zurück (aaaceacb), Epics
nächstes Gratisspiel als eigene Karte (7d7c09cc), der Wine-Test läuft aus einer eigenen Engine-Kopie (fc0863b6, c8b187db), ein anderes
Frame-Limit auf D3DMetal kostet keinen Steam-Neustart (60961da6), sieben Funde aus dem Gegenlesen (47b49aa6), Einstellungen eines
Spiels, das neben einem anderen startete (81d4ec09; nach dem Gegenlesen entstanden, am 20.12. beim Gegenlesen von `claude/backlog-04` mitgelesen).
- [ ] (ansehen) Live: F2, F2a, F6 und die Epic-Karte in `docs/LIVETEST-0.4.md`.
- [x] Entschieden (Thomas, 20.12.): bleibt so. Startet ein Spiel mit Cheat-Schutz neben einem laufenden D3DMetal-Spiel oder aus Steams
  eigenem Fenster, erbt es die Variable `NIGHTFORGE_D3DMETAL_PACE`. Ohne Erlaubnisdatei greift und zählt dort nichts, die Bibliothek
  sieht nur nach, ob D3DMetal geladen wird. Solche Starts werden nicht abgelehnt.
- [x] Rest einer Lücke: Die Erlaubnisdatei geht beim Spielende und beim Start von Nightforge weg. Endet das Spiel, während Nightforge zu
  ist, bleibt sie bis zum nächsten Öffnen liegen. Erledigt 20.12. (`claude/backlog-b-04`): das Beenden-Skript nimmt sie mit
  (`drop_permit` in `Engine.steamShutdownScript`, Dateiname `D3DMetalPace.permitName`) – vor dem Öffnen von Nightforge nach dem Spielende,
  vor dem Beenden der Sitzung und in `finish`; nie bei `reopened`, einem laufenden Spiel oder einem `ps`, das nichts sagt. Test in
  `tests/QuitScriptTest`. Nicht live gesehen.

## Testbau Dienstag 15.12. (`claude/testbau-dienstag-04`)

Thomas testet erst Dienstag (Heinzel, 14.12. 22:35). Ein Zweig auf `claude/nachschub-04` (f8d508cb), der den Bau von Montag
(`claude/epic-filter-04`, 3dd0de61, eingespielt, Rückweg) und `claude/quote-40-04` enthält. Darin, der Reihe nach, jeder Schritt
mit grüner Kette: saubere Umgebung für alle Programmstarts und Gründe für jedes Steam-Ende (`claude/nachschub-04`), D3DMetal-Rückweg
auf 3.0 geprüft (1493e68b), Wärme und Hohe Leistung für FramePacing (2d500a15, f8d508cb), Wege aus Mac-Berichten am Ende der Leiter
(3f201e65, 41a98f41), Schalter und Auswahlen wachsen am Fernseher mit (7ace8b84), Erkennungsregeln über die signierte Liste
(ec2f8eb9), `install.sh` öffnet mit sauberer Umgebung und eine Prüfung ohne Spiel je Launcher (ea902eb4). Nach dem Gegenlesen
(15.12.): ein Speicherplatz je Energiemodus für FramePacing, die Ordnung des Sortenlernens bleibt bei einem neuen Weg aus einem
Bericht, die Erkennungsregeln nach Stand statt „Liste gewinnt“. Liste für den Abend: oben in `docs/LIVETEST-0.4.md`.
- [x] Vor Thomas' Runde: „Vorab ohne Spiel“ in `docs/LIVETEST-0.4.md` (Heinzel). (Verworfen 20.12.: die Signatur um „-cleanenv“ zu erweitern kostete jeden Spieler einen Neustart ohne Nutzen; es betrifft nur Test-Macs mit einem Stand vor dem 14.12. und ist nach deren nächstem Steam-Neustart erledigt.) Ein Windows-Steam vom alten Stand behält seine
  Umgebung bis zu seinem nächsten Neustart (`steamConfigSignature` enthält die Umgebung nicht, nicht gebaut).
- [x] Überholt durch den Abschnitt darunter. Draußen wie am Montag (Thomas' Wahl oder ein Bau fehlt), siehe den Abschnitt darunter.

## Testbau 14.12. abends (`claude/testbau-abend-04`)

Ein Zweig für Thomas' Test am Abend, auf dem eingespielten Stand `claude/epic-gratis-04` (fe01a590). Darin, der Reihe nach:
Selbstheilung (`claude/selbstheilung-04`, c533d840) und Paket 7 (`claude/paket7-starter-04`, ad39f89b). Was bis 15:30 mit grüner
Kette fertig wird, kommt dazu; was nicht, bleibt draußen. Liste für den Abend: oben in `docs/LIVETEST-0.4.md`.
- [ ] (später) Draußen, weil Thomas' Wahl aussteht oder ein Bau fehlt: Shader-Tempo (`claude/shader-tempo-04`, neues DXMT-Paket), WineD3D
  unter 32 Bit (`claude/wined3d-wow64-04`, Engine-Bau), D7VK (`claude/klassiker-bau-04`), vkd3d auf KosmicKrisp (`claude/vkd3d-kk-04`,
  Komponente und Messrunde, Konflikt), Fix 7 (`claude/fix7-neu-pruefen-04`, `profiles.json` von Hand, Konflikt: über den Listenbau neu),
  Top-50- und GeForce-Now-Profile (wirken erst mit der nächsten signierten Liste).
- [x] Enthalten: MetalFX bei „Am schnellsten“ nur mit Retina-Schirm (`claude/metalfx-schnell-04`, `MetalFXRule`); Deliver Us Mars geklärt (siehe unten).
- [x] Enthalten: `claude/nachtrag-abend-04`: Overlay-Kachel „Grafik“ als Umschalter Automatisch / Am schnellsten (Menü-Umbau, siehe dort) und
  Epics Gratisspiel: Abruf nicht mehr an die Karte gebunden, eine Protokollzeile je Ausgang, nachsichtigere Auswertung.

## Saubere Umgebung (14.12., `claude/nachschub-04`)

Befund beim Einspielen am 14.12.: Nightforge gab die Umgebung der Shell, aus der es geöffnet wurde, an Wine und die Spiele weiter,
so kamen die `CLAUDE_*`-Variablen einer Sitzung (mit Kennungen und einem Token) bis in die Spiele. `open` gibt seine Umgebung an
die App weiter (`man open`: „Opened applications inherit environment variables just as if you had launched the application
directly through its full path“), und Nightforge reichte sie bei jedem Start durch.
- [x] **Gebaut:** `CleanEnvironment.swift` (reine Funktion `filtered`, Erlaubt-Liste mit Begründung je Name): was macOS jeder App
  gibt (HOME, USER, LOGNAME, PATH, SHELL, TMPDIR, SSH_AUTH_SOCK, `__CF_USER_TEXT_ENCODING`, COMMAND_MODE, XPC_SERVICE_NAME,
  XPC_FLAGS, `__CFBundleIdentifier`, LaunchInstanceID, SECURITYSESSIONID), Sprache (LANG, LANGUAGE, LC_*), CFFIXED_USER_HOME
  (Test-Heim), dazu die Familien, die Nightforge selbst setzt (WINE*, CX_, D3DM_, DXMT_, DXVK_, VKD3D_, MVK_, MTL_, VK_, MESA_,
  ROSETTA_, NIGHTFORGE_, DISABLE_NIGHTFORGE_). DYLD_* nie; Nightforges eigenes DYLD_INSERT_LIBRARIES (DockHider) kommt nach dem
  Filter. Alles andere bleibt zurück. Alle Startwege nehmen `CleanEnvironment.inherited`: `Engine.environment(wine:)` (Wine,
  wineserver, Steam, regedit, winetricks, Spiele), Legendary, GOGDL, `Launcher.launch` (CrossOver-Flaschen), `Subprocess.run` und
  `DetachedProcess` ohne eigene Umgebung (Helfer, `/usr/bin/open`, Skripte, Steam für Mac per `steam_osx`, Battle.net, GOG-Mac-Spiele),
  jeder eigene `Process` (Systemwerkzeuge). Starts über NSWorkspace bekamen Nightforges Umgebung nie (laut `NSWorkspace.h` nur die
  der Konfiguration, sonst leer, plus die des Systems). Beim Start schreibt Nightforge eine Zeile „Environment: n variables
  Nightforge was started with reach no program it starts: …“ (nur Namen, keine Werte), wenn etwas zurückblieb.
- [x] **`./build.sh --install`** öffnet die App mit `env -i` und der Grundliste vor `/usr/bin/open` (PATH wie launchd ihn einer
  App gibt), so hat der Testbau dieselbe Umgebung wie ein Start aus dem Dock.
- [x] **Tests:** `tests/CleanEnvironmentTest` (erfundene Umgebung; Subprocess und DetachedProcess mit `/usr/bin/env`; Engines,
  legendarys und gogdls Umgebung; Quelltext: kein anderer Lesezugriff auf die Umgebung, jeder `Process` setzt eine),
  `tests/test_install_environment.py` (was `build.sh` der App gibt).
- [ ] (ansehen) **Live prüfen** (mit dem nächsten Testbau): nach dem Einspielen aus einer Sitzung in `wine.log` die Zeile „Environment: …“
  (sie nennt die `CLAUDE_*`); ein Spiel über Steam, eines über Epic und eines über GOG starten; die Zeile fehlt bei einem Start
  aus dem Dock. Ein Steam, das noch vom alten Stand läuft, behält seine alte Umgebung bis zu seinem nächsten Neustart.
- [x] `scripts/install.sh` öffnet die App am Ende mit `open` aus dem Terminal des Spielers. Die App
  filtert seitdem selbst; nur ihre eigene Umgebung trägt dann noch die des Terminals. Erledigt (15.12., `claude/testbau-dienstag-04`): `open_clean` in
  `install.sh` öffnet mit `env -i` und derselben Liste wie `build.sh --install`; Tests `OpenEnvironmentTests` in `tests/test_install_script.py`.
  Dazu der Abschnitt „Vorab ohne Spiel“ in `docs/LIVETEST-0.4.md`.

## Epics Gratisspiel auf der Startseite (14.12., `claude/epic-gratis-04`)

- [x] **Gebaut, nicht live gesehen:** `EpicFreeGames.swift` (Auswertung als reine Funktion, Anfrage, Abrufregel), `EpicFreeCard.swift` (Modell mit
      Zwischenspeicher in Caches/Nightforge/EpicFree, Karte), eingehängt in `LibraryView` unten rechts (erst ab 720 pt Höhe, seit 23.12. nach Platz, siehe unten). Test: `tests/EpicFreeGamesTest/run.sh`
      (Fixture aus der Form in `docs/recherche/entdecken.md` 3.1, keine echte Anfrage). Schalter: `defaults write <Bundle-ID> epicFreeGames -bool false`.
- [x] **Fehler behoben** (23.12., Thomas: „beim Umschalten in den Konsolenmodus … wird das Gratisspiel angezeigt, beim Ausschalten nicht mehr“): Die Karte
      verlangte 720 pt Höhe der Startseite. Ein normales Fenster auf dem 14-Zoll-MacBook hat rund 709, das Vollbild 832. Jetzt entscheidet der Platz unter
      den Covern (`EpicFreeLayout.showsFirst`); neben dem Pfeil gibt die Karte bis zu 50 pt Breite ab, statt ihn zu verdecken (im Vollbild auf 1440 pt breiten
      Bildschirmen lag sie vorher darauf). `EpicCardsRenderTest` zeichnet diese Fenster in jeder Schriftgröße.
- [ ] (ansehen) Live: Karte im Fenster und im Vollbild ansehen.
- [x] **Fehler behoben** (14.12., `claude/nachtrag-abend-04`): nach dem Einspielen entstand kein Ordner `Caches/Nightforge/EpicFree`. Ursache: der Abruf
      lief nur im `.task` der Karte, und die hängt nur auf Home bei ≥ 720 pt Höhe; ohne Angebot war ihr Inhalt leer. Jetzt ruft das
      `LibraryModel` ihn beim Start, beim Zurückkommen in die App und beim Wechsel auf Home auf (`refreshEpicFree`). Je Ausgang eine Zeile
      „Epic free games: …“ im Protokoll (gefragt mit Land und Zahlen, Status oder Fehlerart, nicht verstanden, übersprungen mit Grund;
      dieselbe Überspringzeile nicht zweimal hintereinander). Auswertung nachsichtiger (`promotions: null`, fehlende Bilder, kein Objekt
      in der Liste, Zahlen als Dezimal oder Text). Nicht live gesehen, keine echte Anfrage aus der Sitzung.
- [x] **Filter berichtigt** (14.12. nachmittags, `claude/epic-filter-04`): Epics echte Antwort vom 14.12. ergab „0 free now, 0 next“. Ursachen: beide
      Feiertagsangebote haben `offerType` OTHERS (der Filter ließ nur BASE_GAME/BUNDLE/EDITION zu) und `originalPrice` 0 (Code-Einlösung; der Filter
      verlangte > 0). Jetzt: OTHERS zählt, wenn Epic es unter `games` führt; Preis 0 nur mit Kategorie `freegames`; gratis heißt Fenster mit
      `discountPercentage` 0 (Epic nennt den Rest, der zu zahlen bleibt) und `discountPrice` 0. ADD_ON, DLC, DEMO, Abos, Spielinhalte bleiben draußen.
      Platzhalter ohne Store-Seite („Mystery Game 2“, `productSlug` „[]“) hat keinen Knopf; als nächstes Angebot steht „Danach: ein Überraschungsspiel“
      statt des Dummy-Titels, als aktuelles Angebot erscheint er nie. Test mit der gekürzten echten Antwort (`tests/EpicFreeGamesTest/freeGamesPromotions-2026-12-14.json`):
      1 gratis (Skull and Bones Deluxe Edition, bis 17.12. 16:00 UTC, Cover, Seite `/p/skull-and-bones--deluxe-edition`), 1 danach. Ob die Seite bei Epic
      wirklich öffnet, ist nicht geprüft (keine Anfrage aus der Sitzung).
- [ ] (ansehen) Live prüfen (optional, `docs/LIVETEST-0.4.md`): in `wine.log` die Zeile „Epic free games: …“ kurz nach dem Start, danach der Ordner in Caches; echter Feed (Host ohne `-ipv4`, Land aus dem System), ob das Pad die Karte erreicht (Zone `.extra`: auf Home ↓ zu den Knöpfen des Spiels, dann → zur Karte, ← zurück, ↑ zu den Spielen; Reihenfolge ist in `PadRulesTest` geprüft, am Gerät nicht),
      Platz bei kleinen Fenstern und am Fernseher, Karte weg bei Flugmodus.
- [x] **Gebaut 20.12. (`claude/nachtpaket-04`), nicht live gesehen:** (1) „Nächste Woche“ als zweite, ruhigere Karte unter der ersten (kleineres Cover, Datum „Ab Donnerstag, 24. Dezember“; Überschrift „Nächste Woche“ nur, wenn der Beginn in der Kalenderwoche Mo–So nach heute liegt und mindestens zwei Kalendertage entfernt ist, sonst „Demnächst gratis“; die Karten werden beim Zeichnen gegen die Uhr gerechnet, ein abgelaufenes Angebot bleibt nicht stehen, ein begonnenes rückt auf; nach 1 h wird auch gefragt, wenn nichts Gratis gezeigt wird oder ein gezeigtes nächstes begonnen hat). Nur das früheste nächste Angebot, nur mit echter Seite; ein Platzhalter bleibt die Zeile „Danach: ein Überraschungsspiel“ in der ersten Karte, die Zeile entfällt, wenn die zweite Karte da ist. Platz als reine Funktion `EpicFreeLayout.showsSecond` (Fenster, Textgröße): nicht, wenn die Karten unter die Cover der Bühne reichen oder, wo sie dem Titelband darunter in die Quere kämen, unter dieses; bei 1440 × 900 und bei 1080p mit Textgröße 1,6 bleibt es bei einer Karte. Pad: erste Karte (Zone `.extra`) hat den Anfang, ↓ zur zweiten, ↑ zurück und dann zu den Spielen. Derselbe Schalter `epicFreeGames`. (2) Cover im Bildspeicher (`ArtworkStore.remoteCover`, Schlüssel `epicfree.<id>_cover`, 360 px, Platte und Speicher wie bei den Spielen); `removeCovers` räumt eigene abgelaufene Einträge nach jedem Lesen der Angebote ab (der Speicher selbst räumte nie auf); die alten `cover-*.jpg` in `Caches/Nightforge/EpicFree` fallen beim nächsten erfolgreichen Abruf weg. Tests: `EpicFreeGamesTest`, `PadRulesTest`, neu `EpicCardsRenderTest` (Bilder 1440 × 900 und 1920 × 1080 in allen Textgrößen).
- [ ] (ansehen) Live prüfen: zweite Karte mit echtem nächsten Angebot (Feed am 14.12. hatte nur einen Platzhalter), Cover erscheint, Ordner `Caches/Nightforge/Artwork` enthält `epicfree.*`, alte `cover-*.jpg` weg, Pad ↓/↑ zwischen den Karten.

## Konsolenmodus am Fernseher (13.12., `claude/konsole-vollbild-04`, Befund Thomas am Fernseher 12./13.12.)

- [x] **Gebaut, nicht am Fernseher gesehen:** (1) Vollbild nach Spielende: `FullScreen.verify` (aufgerufen von `GameDisplay.backFromGame`
  nach 0,4/1,5/4 s, beim Nach-vorn-Kommen und nach Schirmänderungen) prüft den echten Zustand (`ConsoleMode.fullScreenIntact`) und setzt
  Titelbalken, Darstellungsoptionen und Rahmen neu. Vermutete Ursache, nicht belegt: `FullScreen.isOn` hieß nur „Fenster wurde einmal
  dorthin gesetzt“, und `showMenuBar` setzte die Optionen nicht neu, wenn `NSApp.presentationOptions` schon „verborgen“ las, obwohl
  macOS sie während des Spiels fallen ließ. (2) „Keine Wirkung“: Die Frage kam nur einmal überhaupt (`console.modeAsked`), nie je
  Fernseher; jetzt `ConsoleMode.onTVConnected`, `ConsoleTV.swift`, je Fernseher einmal (`TVSettings.consoleAsked`), Schalter
  `console.startOnTV`. (3) Zeiger: `PointerParking` parkte einmal je Spiel und wusste nicht, wenn das Spiel (Wine) den Zeiger ohne
  Mausereignis zurück ins Bild setzte; jetzt parkt er neu (`isParked`). Hinter dem Spielprozess ändert sich nichts.
- [ ] (ansehen) **Offen:** Ob der Zeiger in Dead Island 2 wirklich so zurückkam (Ursache nicht belegt); wenn nicht, im Protokoll die
  „Pointer: moved out …“-Zeilen zählen. Der Zeiger bleibt ein Parken am unteren Rand, kein Verstecken (macOS kennt keins für fremde Apps).
- [x] (erledigt: 5fe2e3a2, Ton im Konsolenmodus (claude/konsole-ton-04); der Test am Fernseher steht unter J5, geprüft 20.12.) **Offen:** Ton über HDMI im Konsolenmodus: nicht Teil dieses Zweigs. („Größere Schrift“ am Fernseher: siehe unten.)

## Schrift am Fernseher (14.12., `claude/tv-schrift-04`, Befund Thomas 13.12. 00:09 und 00:32)

- [x] **Gebaut.** Die Stufe ging schon durch die ganze App (Umgebungswert `\.textScale`, `AccessibilityFromSettings` an Hauptfenster, Overlay,
  Hintergrund und Hinweis). Dass sie „nur im Controller-Menü“ wirkte, hatte drei Gründe: (1) Am Fernseher war sie mit 1,18 schon an
  (`setting || onTV`), der Schalter änderte dort nichts. (2) 18 % reichen von der Couch nicht. (3) Breiten blieben fest (Glasblatt 520 pt,
  Einstellungen 640 pt, Karte 310 pt); `Segmented` war `fixedSize` und lief bei größerer Schrift links wie rechts über das Blatt hinaus
  (Far Cry 3, „Erweitert“, 1080p). Jetzt: `TextLevels` (Sources/Nightforge/TextLevels.swift, **eine Stelle**): Mac aus 1,0 / an 1,18 wie bisher,
  Fernseher 1,35, Fernseher mit Schalter 1,6; reine Funktion `TextLevels.scale(setting:onTV:)`. Blätter, Einstellungen, Spielkarte und
  Overlay wachsen mit der Schrift (`scaledWidth`, nie über das Fenster hinaus); `Segmented` bricht in Zeilen um, wenn es nicht passt.
- [x] **Geprüft ohne Start:** `tests/TextScaleRenderTest` zeichnet Optionen mit „Erweitert“, die breitesten Zeilen, Einstellungen, Bibliothek
  und Spielkarte bei 1920 × 1080 in allen vier Stufen offscreen und prüft, dass nichts über das Blatt hinausreicht (mit dem alten Code rot).
  Bilder: `NIGHTFORGE_RENDER_OUT=<Ordner> tests/TextScaleRenderTest/run.sh`. Die Menüs zeichnet `tests/MenuTextTest` (23.12.).
- [x] **Steuerelemente wachsen mit (14.12., `claude/testbau-dienstag-04`):** Der Schalter `GlassSwitch` (alle ~20 `Toggle` der Einstellungen,
  Optionen, Startseitenquellen laufen über `GlassSwitchStyle`) und das Kästchen `GlassCheckboxStyle` (LibraryView:943) wachsen mit `textScale`.
  Die drei Auswahlmenüs der Einstellungen (Sprache, „Keep the Mac awake“, „After Launch“; SettingsView, `ChoiceRow`) sind über 1,18 (also am
  Fernseher) eine `Segmented`-Zeile mit Pad-Fokus je Knopf, bei 1,0 und 1,18 wie bisher das Auswahlmenü. Sonst gibt es kein `Menu`, `Stepper`
  oder `Slider` in der App. Test: `TextScaleRenderTest` › `controlSizes` (mit dem alten Code rot).
- [ ] (ansehen) **Offen (live, LIVETEST-0.4 J6):** Werte 1,35 und 1,6 am Fernseher von der Couch bestätigen oder ändern; dazu Schalter und die
  Auswahlzeilen mit dem Pad bedienen (A schaltet, links/rechts, Fokusring um die Zeile).

## Ton im Konsolenmodus (13.12., `claude/konsole-ton-04`, Vorgabe Thomas 13.12. 00:13)

- [x] **Gebaut, nicht am Fernseher gesehen:** Im Konsolenmodus am Fernseher geht der Ton über den HDMI-/DisplayPort-Ausgang des
  Fernsehers (`GameAudio.decide`, Momente `.consoleOn`/`.consoleOff`, Schalter `console.soundOnTV`, Vorgabe an; Einstellungen › Controller
  „Ton vom Fernseher im Konsolenmodus“), auch wenn Kopfhörer gewählt waren. Der Ausgang ist der bisherige (`GameAudio.output(for:in:)`:
  der einzige HDMI-/DP-Ausgang, sonst der nach dem Bildschirm benannte, sonst keiner). Beim Verlassen kommt die gemerkte Ausgabe zurück,
  nur wenn die Standardausgabe noch Nightforges Wahl ist und das Gerät noch da ist; wählt der Nutzer im Modus selbst, bleibt das. Kam
  die Ausgabe vorher von den Mac-Lautsprechern, bleibt der Ton beim Verlassen am Fernseher (wie ohne Konsolenmodus) und geht beim Verlassen
  des Fernsehers zurück. Im Modus gilt der Wunsch „Lautsprecher für diesen Fernseher“ nicht. Tests: `tests/ConsoleSoundTest`.
- [x] **Live am 29.12. nicht gewechselt, behoben:** Thomas steckte den Fernseher an, Kopfhörer (Bluetooth) waren die Ausgabe. Der Konsolenmodus ging von selbst an, der Ton blieb auf den Kopfhörern, bis er ihn von Hand umstellte.
  Laut macOS-Protokoll hat Nightforge es nicht einmal versucht. **Ursache (aus Code und Protokoll geschlossen):** Der Wechsel auf 4K nimmt den Fernseher für einen Moment weg, das Fenster steht so lange auf dem MacBook. `.consoleOn` fand dann
  keinen Fernseher, und einer, der binnen 30 s zurück ist, zählt nicht als neu angesteckt; danach kam nur noch `.look`, und das schaltete nie. **Jetzt** schaltet im Konsolenmodus auch `.look`, solange nichts umgeschaltet und nichts selbst
  gewählt ist. Eine eigene Wahl bleibt, ohne Konsolenmodus ändert sich nichts. Die Reihenfolge vom 29.12. steht in `tests/ConsoleSoundTest`.
- [ ] (ansehen) **Offen:** Live am Fernseher mit Kopfhörern (Block J5), mit der Korrektur vom 29.12. noch einmal. Die Zuordnung Bildschirm → Ausgang ist weiter die über Namen/Einzigkeit, keine
  EDID-/Display-ID-Zuordnung (öffentliche API gibt keine her); bei zwei Bildschirm-Ausgängen ohne Namenstreffer bleibt der Ton, wie er ist.

## Leistungsanzeige im laufenden Spiel (13.12., `claude/hud-schalter-04`, Befund Thomas am Fernseher 12./13.12.)

- [x] **Gebaut, in keinem Spiel gesehen:** Karte „Leistungsanzeige“ im Controller-Menü (`OverlayHUDTile` in `HUDSwitch.swift`,
  A schaltet um, links Aus, rechts An, PadFocus `overlay.hud`), derselbe Zustand wie bisher: Nightforges Spiele und Mac-Fassungen
  über den Schalter in Einstellungen › Erweitert (`Prefs.performanceHUD`), Spiele in CrossOver-Flaschen über ihre Option
  (`options.metalHUD`). Die Regel der Optionen ist unverändert. Der Schalter in den Einstellungen wirkt während eines Spiels genauso
  (`LibraryModel.hudSettingChanged`).
- **Was live schaltet und warum (geprüft 13.12.):** Metal lädt Apples HUD nur, wenn das Spiel sein Gerät anlegt (`MTL_HUD_ENABLED`,
  `MetalHudEnabled` im Info.plist oder `MetalForceHudEnabled` in den Defaults, die drei Schlüssel stehen in Metal nebeneinander);
  später lädt es nichts mehr. Ein geladenes HUD zeigt oder versteckt `CAMetalLayer.developerHUDProperties` (`mode`), nur im
  Spielprozess an der Ebene, die zeichnet (Test 8.11.). Daraus:
  - **DXMT: ja**, wenn das Spiel mit HUD gestartet ist und das Grafikpaket den neuen Patch hat
    (`engine/patches/dxmt-0.80-hud-toggle.patch`, nur `winemetal.so`): Nightforge setzt den Zustand der Darwin-Notification
    `io.github.lordhayne.nightforge.hud` (1 an, 2 aus), DXMT übernimmt ihn mit dem nächsten Bild, ein angehaltenes Spiel beim
    Weiterspielen. Die Spiele bekommen dafür `DXMT_HUD_TOGGLE=1` nur zusammen mit `MTL_HUD_ENABLED=1`; ohne HUD beim Start steht
    nichts davon im Spiel. Ob das Paket den Patch hat, liest Nightforge am Namen in der `winemetal.so` der Engine
    (`HUDSwitch.listens`, einmal je Datei). Steams Signatur heißt mit HUD jetzt `-hud2-`: ein Steam mit HUD startet einmal neu,
    ohne HUD bleibt alles, `steamConfigVersion` bleibt 13.
  - **D3DMetal, DXVK: nein, ab dem nächsten Start.** D3DMetal ist Apples geschlossene Bibliothek; DXVK zeichnet über MoltenVK auf
    eine Ebene, die winecx' Mac-Treiber anlegt, und sein eigenes HUD liest `dxvk.conf` einmal. Ein Eingriff in `winemac.so` würde
    beide erreichen, ist aber eine fremde Bibliothek mehr: nicht gebaut.
  - **WineD3D:** OpenGL, das HUD zeigt dort nichts: keine Karte.
  - **Mac-Fassungen:** `MetalForceHudEnabled` liest das Spiel beim Start (`MacGameHUD`): ab dem nächsten Start.
  - **Anti-Cheat (NextStart.handsOff):** nie eine Bitte an das laufende Spiel; die Karte sagt „Bei Spielen mit Anti-Cheat ab dem
    nächsten Start.“
- [x] *(überholt, 24.12.)* **Grafikpaket mit dem Patch bauen:** `graphics.yml` (Push und Workflow nur mit Thomas' OK; der Merge nach `main` löst den
  Lauf aus) oder lokal `scripts/build-dxmt-local.sh claude/hud-schalter-04`, das auf diesem Mac die Metal-Toolchain braucht
  (`xcodebuild -downloadComponent MetalToolchain`, fehlt seit dem Umzug; Thomas' Wahl). Geprüft ist nur: alle acht DXMT-Patches
  gehen der Reihe nach auf v0.80 (589adb7), `winemetal_unix.c` kompiliert ohne Warnung, der Kopf des Patches läuft in
  `tests/HUDSwitchTest` gegen die App. Bis dahin sagt die Karte auch bei DXMT „ab dem nächsten Start“.
- [x] *(überholt, 24.12.)* **Live:** Block I in `docs/LIVETEST-0.4.md`.
- [x] *(überholt, 24.12.)* **Frage an Thomas:** Soll „An“ auch in einem Spiel sofort wirken, das ohne HUD gestartet ist? Das ginge nur, wenn jedes
  DXMT-Spiel das HUD versteckt mitlädt. Für Steam-Spiele hieße das `MTL_HUD_ENABLED` in Steams Umgebung für alle Wege, und
  D3DMetal, DXVK und Steams eigene Fenster zeigten es dann sichtbar. Vorher messen, was ein verstecktes HUD kostet (I9).
- Der ungetestete Versuch `claude/dxmt-hud-toggle-033` (8.11.) ist damit überholt (anderer Name, setzte jede Ebene auch ohne Bitte).
  Löschen des Zweigs nur durch Thomas.

## Smarter Start (13.12., `claude/smarter-start-plan-04`, Plan in `docs/ENTWURF-SMARTER-START.md`)

- **Messung steht:** `tests/StartGuessTest` sagt für 22 belegte Spiele (Fixture `tests/StartGuessTest/fixtures/games.json`) den
  ersten Weg voraus, mit dem Weg der App (`LaunchHealth.decide`) und der echten `profiles/way-rules.json`. Bis 0.3.8 14 von 22,
  „immer WineD3D“ 5, mit den Regeln ohne PCGamingWiki 19, mit 20, die ganze App 20 (91 %). Der Test hält 14, 19 und 20 fest. Jedes neu
  belegte Spiel zuerst in die Fixture, dann messen. **Weicher Beleg** (14.12., `claude/nachschub-04`): Gunman Contracts (belegt am 6.12.,
  vor der strengen Zählung `StartEvidence.sinceStrict`) steht getrennt unter `soft` in der Fixture, die Ausgabe nennt es für sich
  („weicher Beleg (zählt nicht in die Quote): 1/1“), es zählt nicht in die Quote. Nach einem Start mit `worked` nach dem 13.12. wechselt
  es nach `games`, dann 21 von 23 und die Pins steigen. Blinder Teil (`fixtures/blind.json`, „blind: n/m“): 21.12. My Time at Sandrock (vorhergesagt dxmt, getragen d3dmetal: ein Fehlschlag, `blind: 0/1`; Quote sonst unverändert 20/22), füllt Live-Block H9 mit
  `python3 tests/StartGuessProbe/blind-from-log.py` (schlägt klare Fälle vor, schreibt nichts). 40 Spiele sind nicht erreichbar: Rise of
  the Tomb Raider (Weg nicht bestätigt), Palworld, 7 Days to Die, Deadlock (nur Wine 11.18) brauchen erst einen Lauf auf winecx. Nach dem
  Einhängen von „Games“: `tests/StartGuessProbe/run.sh --json /Volumes/Games`, nur Spiele mit belegtem Weg in die Fixture.
- **Offen, der Reihe nach (je ein Worker, Plan § 8):**
  1. ~~Erfolg richtig zählen~~ **erledigt 13.12., `claude/smarter-start-p1-04` (dcad1c1a):** Absturzbericht seit dem Start verhindert
     jedes Bestätigen (`LaunchHealth.earlyEnd(crashReport:)`, `playerQuitConfirms`, `confirmOnceDrawing`, `review`), Schwarzbild nur mit
     zweitem Zeichen (`StartConfirm.swift`), `StartEvidence.summary` ohne `known`, dazu `summary(_:since: sinceStrict)`. Live: H1.
     Die Erkennung des stehenden Bildes selbst kam mit Paket 8.
  2. ~~Diagnose → Leiter~~ **erledigt 13.12., `claude/smarter-start-p2-04`:** eine genannte Ebene, die fehlt, kommt ans Ende der
     Leiter (`LadderGrowth.swift`, Aufruf in `LibraryModel` vor `NextStart.after`, Log „on to … added: the diagnosis named it“,
     gemerkt je Spiel unter `launchHealth.added.<Spiel>`, nie bei Anti-Cheat). `GameLog.direct3D9Failed(programs:)` zählt nur Zeilen
     der Spielprozesse (`LogProcesses.swift`: Prozess über die +pid-Zeilen und die geladene exe). R3 eingebaut (`LaunchHealth.attempts`,
     `unknown`): WineD3D zuletzt bei 32 Bit mit D3D9 neben 10/11. Quote bleibt 14 von 22. Live: H3. Die Zeilen der Starter-Prozesse
     zählen seit Paket 7 für keinen Grafikfehler mehr, auf keinem Weg.
  3. ~~Regeln als Daten~~ **erledigt 13.12., `claude/smarter-start-p3-04`:** `profiles/way-rules.json` (R1, R2b), im App-Paket und
     über `build-profiles.py` als `wayRules` in der signierten Liste; die neuere Fassung (`changed`) gilt, sonst eingebaut
     (`WayRules.swift`). Reihenfolge in `LaunchHealth.decide` (`WayOrder.swift`): getestetes Profil, belegter Weg, Profil, Datei-Regel,
     Bericht nur ohne Datei-Befund (R5), Datei-Befund, Sortenlernen nur gleiche Engine-Version (R6). Anti-Cheat-Spiele ohne Regeln.
     Planzeile nennt die Regel. Quote 20 von 22. Live: H2, H2a, H9. **Offen:** `wayRules` kommt erst mit der nächsten signierten Liste
     zu den Spielern (Bot-PR „Update game profiles“ lesen und signieren); bis dahin gilt die Datei im App-Paket.
  4. ~~Erkennung~~ **erledigt 13.12., `claude/smarter-start-p4-04`:** Ubisoft Connect auch bei 32-Bit-Spielen und über die Installer
     (`GameAnalysis.launchers`), `d3d12From` in `GameKind` (`import`, `text`, `agility`, `program`), vier weitere Anti-Cheat-Systeme
     nach eigenen Dateinamen, Probe `tests/StartGuessProbe/run.sh [--json] [Ordner …]` (nur lesen). Quote bleibt 20 von 22, blind 0/0.
     Live: H3, H7. **Offen:** `launcher` ist als Bedingung nutzbar, aber keine Regel nutzt es; eine Regel kommt erst mit einer Messung
     (H7). Die Fixture kennt `d3d12From` und `launcher` noch nicht: H7 trägt sie aus der Probe (`--json`) nach. Die breitere
     Anti-Cheat-Liste nach FileDetectionRuleSets kam mit Paket 4b.
  4b. ~~Anti-Cheat und Starter aus FileDetectionRuleSets~~ **erledigt 13.12., `claude/fdr-erkennung-04`** (Thomas: „Ja, ausliefern“):
     `[AntiCheat]` (16 Systeme, 22 Regeln) und `[Launcher]` (10 Starter, 11 Regeln) von Commit 243cf741 als `profiles/file-detection.json`
     (`scripts/build-file-detection.py`), MIT-Text in `profiles/LICENSE-filedetectionrulesets`, beides im App-Paket, in den Mitwirkenden,
     den Lizenzen, `THIRD_PARTY_NOTICES.txt` und im README. `FileDetection.swift`: nur ein kleiner Regex-Teil (kein `*`, `+`, `.`,
     keine Klassen), Grenzen je Muster, Regel, Pfad und 3 s je Ordner; kaputte oder neuere Datei = keine Erkennung aus ihr. Wirkung je
     System als Tabelle (`AntiCheatSystem.table`): sperrt (Treiber im Kern), sperrt ohne Einzelspieler (EAC, BattlEye wie heute), nur
     online (PunkBuster: Hinweis, Weg frei), harmlos (VAC), offen (EQU8, AnyBrain, Yidun, Neues: nur im Problembericht). Listen vor
     Dateien: Sperre aus den Dateien nur, wenn keine Liste und kein Profil das Spiel kennt und AreWeAntiCheatYet es nicht führt
     (neuer Index `antiCheatListed` aus `build-profiles.py`). Starter aus der Datei zuerst, die eigenen dahinter. Quote 20 von 22,
     blind 0/0. Tests: `tests/FileDetectionTest`, `tests/test_build_file_detection.py`, `test_build_profiles.py`. Live: H11.
     **Offen:** Sperren aus den Dateien wirken erst mit der nächsten signierten Liste, die `antiCheatListed` trägt (Bot-PR lesen und
     signieren). Wirkung von EQU8, AnyBrain und NetEase Yidun festlegen, sobald es Belege gibt. `file-detection.json` reist seit 14.12.
     (`claude/testbau-dienstag-04`) auch als `fileDetection` in der signierten Liste (mit `fileDetectionLicense`). Es gilt die neuere der
     beiden Quellen nach dem Datum ihres Upstream-Commits (`source.commitDate`, `FileDetection.pick` wie `WayRules.pick`, seit 15.12.):
     eine ältere Liste schlägt eine neuere App-Kopie nicht mehr; bei gleichem Stand oder ohne lesbares Datum die Liste. Gewinnt die
     App-Kopie, steht „…, newer than the profile list's“ in der Protokollzeile. **Offen:** das wirkt erst mit der nächsten signierten
     Liste (Thomas signiert), bis dahin gilt die Datei im App-Paket. Regeln von FileDetectionRuleSets
     nachziehen: `python3 -I scripts/build-file-detection.py rules.ini --commit … --commit-date … --fetched …` (CONTRIBUTING).
  5. ~~Vorhang~~ **erledigt 13.12., `claude/smarter-start-p5-04`:** „Versuch 2 von 3“ ab dem zweiten Weg (nie bei festem Weg oder
     Anti-Cheat) und die Zeit seit Play ab 20 s sekundenweise (`CurtainCount.swift`, `CurtainRunLine` in `GameBackdrop`); „Der erste
     Start dieses Spiels dauert ein paar Minuten.“ vorher bei 32 Bit auf WineD3D oder Unreal 3 (`curtainLongStart`); dunkle Bühne
     bei Fenster-Lücken wie bisher 10 s (`GameStage.endingPatience`, Thomas' Wahl; länger nur nach Messung H4 und seinem Ja); Mac-Fassung: eigenes Fenster in Schirmgröße auf der Schirmebene
     gilt als Bild (`showsWindow(ownScreen:)`). Live: H4, H5, H6. **Offen:** der Hinweis „Das Vollbild verdeckt das Spiel“ darf ein
     laufendes Spiel auch sonst nicht nach vorn überdecken (Beobachtung der Nacht, hier nicht angefasst); die erste Zeile zählt nur
     Wege dieses Plays, nicht frühere Plays.
  6. ~~Migration~~ **erledigt 13.12., `claude/smarter-start-p6-04`:** `GameOptionsStore.migrated` bekommt das Bildratenlimit des
     Profils (`profileLimit`), `ProfileStore.migrationFacts` löst auch Epic-Profile (Katalog-Namensraum) über die Bibliothek zu
     Spielschlüsseln auf (`EpicStore.appNames(ofNamespace:)`): Epic-Spiel mit „Ausgewogen“, Profil ohne MetalFX und „Scharf & flüssig“
     aus bekommt kein MetalFX gegen sein Profil mehr. Epic-Spiele, deren Bibliothek noch nicht geladen ist, bleiben bei MetalFX an.
  6a. ~~Plan 3.6, Grenze Anti-Cheat~~ **erledigt 13.12., `claude/smarter-start-p6-04`:** Counter-Strike 2 (App 730) bekommt die
     Anti-Cheat-Markierung (Entscheidung 12.12.), per Ausnahme nach App-ID in `scripts/build-profiles.py` (`BLOCKED_DESPITE_VAC`), VAC
     sonst weiter harmlos; wirkt erst, wenn der nächste Listenbau signiert ist (`profiles/profiles.json` nicht von Hand). Profil-Weg
     steht bei Anti-Cheat schon vor allem anderen (`WayOrder.decide`); ohne ihn sagt die Spielseite vor dem ersten Start „Nightforge
     probiert hier nur einen Weg.“, scheitert er, sagt der Vorhang, dass kein zweiter Versuch folgt (`AntiCheatWay.swift`,
     `LaunchRepair.guarded`). Live: H10, Counter-Strike 2 am 26.12. gesehen; die Karte neben dem Titel nannte dort noch einen Grafikweg, behoben (`Game.hasNoWay`). **Offen:** ein D3DMetal-Profil für CS2 ist kein Eintrag, solange es nicht getestet ist
     (nur das Bild zählt, Spielbarkeit nie bestätigt).
  7. ~~Starter, die nicht zeichnen~~ **gebaut 14.12., `claude/paket7-starter-04`:** Prozesse und wine.log-Zeilen fremder Starter
     (`Starters` in `StarterWait.swift`: Ubisoft Connect, EA app, Rockstar, Paradox, Wargaming, Gaijin, Glyph, MY.GAMES, Netmarble, Nexon)
     zählen nie als Spiel und nie als Grafikfehler (`runsFrom`, `targets`, `LogProcesses.withoutStarters` in `graphicsFailed`,
     `direct3D9Failed` und der Diagnose). Geht das Spiel an einen Starter, wartet der Start (`waitThroughStarter`): „Warte auf … “, bei
     einem Fenster des Starters macht der Vorhang Platz und gibt ihm den Fokus, B/Esc sofort zurück. Grenzen: 15 s Übergabe, 3 min
     ohne Fenster, 30 min mit Fenster, 20 s weg. Endet der Starter ohne Spiel oder dauert zu lange: ein Wort, kein Wegwechsel, Steams
     Sitzung zählt beim nächsten Play nicht. Tests: `tests/StarterWaitTest`, `StartRulesTest`. Live: H3 (erweitert).
     **Offen:** d3d9 von Wine per AppDefaults und Writecopy für die Ubisoft-Prozesse erst, wenn H3 zeigt, dass ihr Fenster nicht
     zeichnet. Ob Steam das Spiel als laufend sieht, solange der Starter offen ist (dann verweigert der nächste Play), und ob
     Nightforge übrig gebliebene Starter-Prozesse je beenden soll: Thomas entscheidet nach H3. Der Starter-Warteschritt gilt nur für
     automatische Wege, nicht bei einer von Hand gewählten Grafik.
  8. ~~Absturz und Standbild~~ **gebaut 14.12., `claude/selbstheilung-04`** (Thomas zu Dead Island: „genau das sollte nightforge
     alleine ermitteln“; Plan 3.3a mit der Signaltabelle): Absturzzeichen in `CrashSigns.swift` (Unreal wie bisher, Unity-Absturzordner,
     „Crash!!!“ in `Player.log`/`output_log.txt`, Minidumps im Spielordner für Source/Source 2/CryEngine, CrashRpt; macOS-Berichte nur
     `bug_type` 309 ohne `is_simulated`). Die Beobachtung nach dem Bild sucht sie alle 20 s, während das Spiel noch läuft, und vor
     jedem Bestätigen, auch im Zweig „beendet“. Standbild (`StillPicture.swift`): 45 s vorn und bildschirmfüllend, keine Eingabe seit
     10 s, keine GPU-Arbeit der Spielprozesse (IORegistry `AppUsage`, ohne Rechte) nach mindestens 0,1 s davor, Spiel unter 5 % eines
     Kerns, Mac unter einem Kern, keine neue Frame-Zeile; Folge wie ein Absturzbericht nach dem Bild, nur auf der Leiter, nie bei
     Anti-Cheat und Mac-Fassungen (dort nur Protokoll). Wine „Unhandled exception“ und GPU-Neustart: nur je eine Protokollzeile.
     Dying-Light-Fehlalarm geschlossen: nie „Vollbild verdeckt das Spiel“ bei einer Mac-Fassung (Bühne und Vorhang), Bild zählt auf
     jedem Schirm, `frontMoved` kennt die Schirmebene. Nightforge beendet nichts, sagt dem Spieler nichts, keine neuen Texte. Tests:
     `tests/SelfHealTest`, `tests/GameStageTest` (Protokollzeilen beider Dying-Light-Läufe), `tests/LaunchHealthTest`. Live: H1, H5, H12.
     **Offen:** Frage 4 (selbst beenden und gleich den nächsten Weg?); Schwellen des Standbilds nach H12 prüfen; Wines Zeilen werden
     erst mit `+pid` einem Prozess zuzuordnen sein.
  9. ~~Plan 3.2, Wege aus Mac-Berichten auf die Leiter~~ **gebaut 14.12., `claude/testbau-dienstag-04`:** Nennt Highball,
     PCGamingWiki (nur DX12) oder AppleGamingWiki einen Weg, der der Leiter fehlt, kommt er ans Ende (`LaunchHealth.withReports`,
     `WayOrder.swift`); nur wo er zeichnen kann, was die Dateien zeigen (`reportFits`), nie bei Anti-Cheat, Profil-Ebene oder
     Mac-Fassung. Ein Spiel, das auf so einer Leiter schon gestartet ist, behält den Weg, auch wenn der Bericht verschwindet (`held`).
     Ein Spiel, das auf einer Ordnung des Sortenlernens gestartet ist, behält sie auch, wenn ein Bericht danach einen Weg anhängt
     (15.12. nach dem Gegenlesen: vorher fing es dann neu an, ein bestätigter Weg ging verloren; `startWays` vergleicht die
     Vertauschung ohne die Wege aus Berichten und hängt diese hinten an).
     Eigene Tabelle „Bericht“ in `tests/StartGuessTest`: allein träfen Highball 6/11, AppleGamingWiki 0/2, PCGamingWiki 2/3, alle 8/16
     (die App bei denselben 15/16); auf dem Messsatz kommt kein Weg dazu. Quote 20/22, 24 Versuche bis Bild, alle Pins gleich. Tests:
     `tests/WayRulesTest` (anhängen, nicht doppelt, Anti-Cheat, erster Weg bleibt, Stand bleibt, Ordnung des Sortenlernens bleibt).
     - [ ] (ansehen) **Live prüfen (H13 in `docs/LIVETEST-0.4.md`):** ein Spiel mit DirectX 12 neben Vulkan oder OpenGL ohne DirectX 11 und einem
       D3DMetal-Bericht (etwa Red Dead Redemption 2): D3DMetal als letzter Weg, der erste unverändert, Zeile „… on its ladder as a
       later way“ im Protokoll; bei den Spielen der Messung keine solche Zeile.
     - [ ] (später) **Offen:** `verified-local` und `same-stack` von Highball über einer Regel: nicht gebaut, zu wenige Belege (in der Messung
       kein `verified-local`); die App liest den Stand aus `reported` heute nicht.
  10. ~~Kommt die Selbstheilung an?~~ **geprüft und nachgebessert 20.12., `claude/backlog-a-04`** (Plan 2.6): `tests/StartJourneyTest`
     spielt 44 Fälle mit elf Arten zu scheitern und drei Arten Spieler Play für Play durch, mit den Entscheidungen der App
     (`StartMoves.swift` hält die kleinen, die in `LibraryModel` steckten). Vorher kam ein Spiel, das nur auf seinem dritten Weg läuft,
     dort nie an (9 von 44 je Art, nach dem Bild zu scheitern), jetzt immer: im Mittel nach 1 bis 2 Plays, spätestens nach 6. Geändert: jeder Weg
     bekommt seinen Start; ein schnelles Ende über Nightforge beweist nichts mehr (erst ab 60 s Bild), ein Standbild nie; „startet
     nicht?“ mit „Spiel beenden“ zählt; ein bewiesener Weg, der hängt, wird nach zwei Plays neu geprüft; ein Play versucht auch die Wege
     vor dem, auf dem er begann; ein bewiesener Weg bleibt, wenn D3DMetal, KosmicKrisp, ein Bericht oder ein ungetestetes Profil
     dazukommt. Pins von `StartGuessTest` gleich (14, 19, 20, 20).
     Nachgebessert 20.12. nach fremdem Gegenlesen (`claude/backlog-funde-04`, Plan 2.6 „Nachtrag“): ein eingefrorenes Bild auf DXMT oder
     DXVK beweist auch beim nächsten Play nichts, und die Beobachtung endet mit dem Spiel; „startet nicht?“ kostet einen neuen Weg erst
     beim zweiten Mal in Folge seinen Platz, wenn das Spiel noch arbeitet; ein Weg mit neuem Rezept behält seinen beim ersten Standbild.
     - [ ] (ansehen) **Live prüfen (H14 in `docs/LIVETEST-0.4.md`).**
     - [ ] (später) **Offen:** wer ein schwarzes Bild jedes Mal in den ersten rund 45 s nach dem Start beendet, kommt nicht weiter (Frage 5); dreimal früh
       über das Menü beendet kostet einen bewiesenen Weg seinen Platz (Frage 6).
- **Fragen an Thomas** (Plan § 10): Fragen 5 und 6 offen (siehe Punkt 10), Frage 4 offen (nach Absturz oder Standbild selbst beenden und gleich den nächsten Weg nehmen?
  Vorschlag: erst nach H12, dann zuerst nur bei Absturzberichten). FileDetectionRuleSets ausliefern: entschieden 13.12. („Ja,
  ausliefern“), gebaut in Paket 4b. Berichte unter die Regeln und R1 sind seit Paket 3 gebaut.
- `docs/ENTWURF-STARTREZEPT.md`: der Probelauf (Stufe 5) entfällt, vermerkt.

## Battle.net Nacharbeit nach der Live-Runde (13.12., `claude/battlenet-nacharbeit-038`, auf `claude/epic-suche-038`)

- **Gesehen am 12.12.:** Epic-Suche geht, „Über GeForce Now spielen“ bei Skull and Bones ist da, Cover für Battle.net gehen. Befunde und was daraus gebaut ist:
  1. **Anmeldefenster liegt über der Bühne.** macOS zentriert Blizzards Fenster, es deckte die Textspalte ab, der Platzhalter rechts blieb leer. Jetzt folgt die
     Bühne dem Fenster (`BattleNetStageFollow.swift`: `BattleNetStageLayout.placement`, `BattleNetFollowWords`): Rahmen um das echte Fenster, Titel und eine Zeile im
     freien Platz (links, rechts, darüber oder darunter, je nach Lage), kein Platzhalter. Gilt für Anmelden (`watchClientSignIn` sieht jetzt auch nach dem Fenster),
     Einrichten und Installieren (Seite offen); ohne Fenster wie vorher. Der Vorhang beim Start (Update, Anmeldung am Spiel) hat seinen Rahmen weiter hinter `battleNetFrame`.
  2. **Kostenlose Blizzard-Spiele als Karten** (`BattleNetFree.swift`): Hearthstone, StarCraft II, Heroes of the Storm stehen bei verbundenem Battle.net und hinter
     `battleNetSetup` auch nicht installiert in der Bibliothek, Knopf „In Battle.net installieren“ (Weg der Liste: Seite, Bühne, Fortschritt). Sobald `product.db` das
     Spiel führt, ist es die echte Karte. Bezahltes nicht. Store-Filter „Battle.net“ zählt sie, „Nur auf diesem Mac“ nicht; die Liste „Spiele installieren“ bietet sie weiter an.
  3. **Erstinstallation ist kein Update.** Ursache, wie der Code sie liest: Während des ersten Downloads führt der Agent das Produkt schon mit Ordner und Endgröße
     (`totalBytes`, die Karte sagte 26,96 GB; deshalb kannte die Bibliothek s2 vor „installiert“), `installed`/`playable` an, `updateComplete` aus: dasselbe Bild wie
     ein installiertes Spiel mit wartendem Update. Die Karte hatte Spielen, der Druck fand „Update wartet“ und das Spiel startete mitten im Download. Jetzt unterscheidet
     `BattleNetFree.firstLoads`: nie vollständig gesehen (Datei `BattleNet/seen-complete.json`) und der Agent arbeitet daran (`operation` update/repair) = erster Download, die
     Karte zeigt „Lädt in Battle.net · 69 %“ und lässt sich nicht drücken. Danach ist sie die normale Karte. **Nicht gebaut:** ein Start „von selbst“ nach dem Download
     (ohne Druck gibt es nichts zu starten). Annahme, nur live zu klären: ein erster Download zeigt `operation` update; ein Spiel, das schon vor Nightforges erstem
     Blick mitten im Update stand, gilt bis zu seinem ersten fertigen Stand als erster Download (harmlos: es wartet nur).
  4. **Steam-Symbol in der Menüleiste** (schwarzes, rahmenloses Fenster ~400×600 pt beim Klick, Steam für Mac lief nicht): Das Symbol gehört dem Windows-Steam unter Wine.
     `Shell_NotifyIcon` geht an explorer.exe, das jeden Eintrag an den Mac-Treiber gibt; das `NSStatusItem` entsteht also im Prozess von **explorer.exe**, nicht in steam.exe
     (so schon im Eintrag „Mehrere Steam-Symbole“ weiter unten gelesen). `wrapper/hide-steam-dock.m` blendete aber nur Items aus, wenn `argv[0]` nach Steam aussah
     (steam.exe, steamwebhelper, steamservice); die Probe testete nur diesen Fall. Das Menü ist ein CEF-Fenster des steamwebhelper, daher der schwarze Kasten. Jetzt blendet die
     Bibliothek auch die Items von explorer.exe aus (`isExplorerProcess`, Probe in `SteamBackgroundTest` mit `explorer.exe` grün). Nebenwirkung: Tray-Symbole von Spielen,
     die im selben Prefix laufen, sind ebenfalls weg. **Live offen:** dass das Item wirklich in explorer.exe entsteht (statisch aus winecx-Quelle gelesen, nicht gesehen):
     neue Bibliothek gilt ab dem nächsten Wine-Sitzungsstart (Nightforge beendet die Sitzung selbst wegen der anderen Prüfsumme); zeigt die Menüleiste danach noch ein
     Steam-Symbol, mit `sample`/`lsappinfo` den besitzenden Prozess lesen.
- **Kleinigkeit, nicht gebaut:** Der Vorhang schreibt „Das Spiel fragt etwas“ zu einem reinen Fortschrittsfenster des Spiels (444×165, SC2 beim Vorbereiten der Daten).
  `asks` kommt aus der Fenstergröße (`LibraryModel` bei „Curtain under a window of …“); ein Fortschrittsfenster lässt sich ohne Bedienungshilfen nicht sicher von einer Frage
  trennen. Anfang: `curtainStep` und die Zeile „The game is asking something“; Größe plus „nach dem Download des Spiels“ als Merkmal prüfen.

## Battle.net Stufe 2 (8.12., `claude/battlenet-stufe2-038`, auf Stufe 1 aufgesetzt)

- **Gebaut, nie live gesehen** (Liste: `docs/LIVETEST-0.3.8.md`, Abschnitte 6 bis 9): 1. „Battle.net holen“ (`BattleNetSetup.swift`): Installer von
  `downloader.battle.net/download/getInstallerForGame?os=mac&gameProgram=BATTLENET_APP&version=Live` (Blizzards Downloadseite verweist dorthin; HEAD zeigte
  `application/zip`, 3,7 MB), Signaturprüfung mit `SecStaticCode` auf Team-ID `G847MC6JZ5` (vom installierten Client gelesen), bei Misserfolg Blizzards Seite
  statt Öffnen. 2. Liste „Spiele installieren“ auf der Battle.net-Karte (`BattleNetInstall.swift`, `BattleNetStageViews.swift`): Mac-Titel, Spielseite
  `battlenet://<Code>`, Bühne wie bei der Anmeldung, nach dem Download-Beginn tritt der Client zurück und `product.db` liefert den Fortschritt.
  3. Overwatch „Über Steam laden“ über den Weg eines kostenlosen Steam-Spiels (`pendingDemoLicense`). 4. Fenster erkennen und rahmen
  (`BattleNetWindow.swift`): auf der Bühne immer, auf dem Start-Vorhang hinter dem Schalter `battleNetFrame` (aus). Schalter `battleNetSetup` (aus) für 1 bis 3.
  5. Stufe 1 nachgearbeitet: Hinweis der Update-Phase sagt „Drücke … auf Aktualisieren“.
- **Annahmen, nur live zu klären:** der Installer trägt dieselbe Team-ID wie der Client; er legt Battle.net.app in `/Applications` ab und startet es;
  `battlenet://<Code>` öffnet bei nicht installierten Spielen die Seite mit „Installieren“; ein erster Download steht in `product.db` als `operation` update
  (so liest ihn schon die Bibliothekskarte); Blizzards Fenster gehört einem Prozess in `Battle.net.app` (oder dem Installer, dessen Prozess Nightforge selbst öffnet).
- **Nicht gebaut:** Diablo IV, Overwatch aus Battle.net (Windows-Client, Stufe 4), Installieren und Aktualisieren über den Agent (Stufe 3, nicht empfohlen),
  Abbrechen eines Downloads aus Nightforge, Auswahl des Installationsordners, Cover für Overwatch in der Liste.

## Battle.net Stufe 1 (8.12., `claude/battlenet-stufe1-038`, Grundlage `docs/recherche/battlenet-integration.md`)

- **Gebaut, nie live gesehen** (Liste: `docs/LIVETEST-0.3.8.md`): 1. Cover, Hintergrund und englische Texte über `gamesdb.gog.com` für `wow`, `wow_classic`,
  `hsb`, `s2`, `d3`, `s1`, `w3`, `hero` (`BattleNetInfo.swift`, Aufruf in `GameInfoStore`); die übrigen Codes behalten die Kachel.
  2. Vorhang ab dem Klick (`launchBattleNetMac`); die Anmeldung nimmt ihn wie bei Steam weg. 3. Wartendes Update: Spielseite im Client, Warten auf
  `product.db` (`BattleNetUpdate`), danach Start von selbst; Knopf „In Battle.net aktualisieren“. 4. Aufräumen (`BattleNetTidy`) hinter dem Schalter
  `battleNetTidyClient` (aus): Client nach dem Spiel verbergen, mit Nightforge beenden, wenn `product.db` keinen Vorgang zeigt und Nightforge ihn gestartet hat.
  5. `product.db` beobachtet (`BattleNetWatch`): nur eine Änderung dessen, was die Karte zeigt, löst einen Scan aus.
- **Annahmen, nur live zu klären:** der Agent zeigt `operation` update/repair während der Arbeit und danach nichts, mit `playable` und `updateComplete`;
  der Update-Knopf auf der Spielseite genügt; `launch <Code>` bei offenem Update wurde nie probiert (darum startet Nightforge erst danach);
  ob der Client nach dem Spielende ein Fenster zeigt; wie oft der Agent `product.db` schreibt (die Beobachtung fasst Ereignisse 2 s zusammen).
- **Offen:** Stufe 3 und 4 nicht (Stufe 2 siehe oben). Texte der Spielseite sind englisch (GamesDB hat keine
  anderen). Codes ohne Treffer (`wow_classic_era`, `osi`, `anbs`, `gryphon`, `w1r`, `w2r`) bräuchten ihre GamesDB-ID, vor dem Eintragen mit einem Abruf prüfen.
  Die Hearthstone-Karte nennt im Client `hsb`, GamesDB `hs_beta`.

## Spielprofile, PR #40 (8.12.)

- mains `profiles/agw.json` (erzeugt 2.11.) hat weder `directX` noch `runtimes`; die App liest beide daraus (`MacSources.swift`). Die Funktionen vom 9.11. (DirectX-12-Liste, Runtimes vor dem ersten Start) laufen bei den Spielern ohne Daten, bis ein signierter Vorschlag auf main kommt.
- Die 52.000 Zeilen weniger in `pcgw.json` sind gewollt: das Skript nimmt seit d8af4063 nur das DRM der Steam-Fassung. Die App liest die Datei nie.
- Fortnite (`epic.fn`) wechselt im Vorschlag von `antiCheat` auf `antiCheatOnline` (AreWeAntiCheatYet: Supported/Running). Die App ließ eine Nur-online-Sperre bei Epic bisher gar nicht gelten (auch 35 andere Epic-Spiele). Zweig `claude/kleinteile-038`: die App wendet sie bei Epic an, wenn Epic selbst „CanRunOffline“ verneint (installiert: legendarys `can_run_offline`, sonst `customAttributes.CanRunOffline` der Bibliotheksliste; nichts bekannt: keine Sperre), und `build-profiles.py` hält Fortnite über `EPIC_ONLINE_ONLY_GAMES` bei einer vollen Sperre, das schützt ältere Apps. **PR #40 erst nach diesem Zweig mergen.** Live offen: ob legendarys Liste `CanRunOffline` für nicht installierte Spiele wirklich liefert (Seite eines Epic-Spiels, das nur online läuft).
- „Update components“ war am 8.12. einmal rot (eine Quelle nicht erreichbar), davor grün.
- Jeder Steam-Neustart nennt seinen Grund: `Engine.restartSteamInBackground(_:reason:)` und `restartHungSteam` schreiben „Steam restarts in the background: <Grund>“ ins Protokoll (wine.log), jedes Beenden eines laufenden Steam „Steam ends: <Grund>“ (`Engine.stopSteam(…, reason:)`, seit 14.12.). Die zwei Neustarts der Live-Runde vom 8.12. sind beim nächsten Mal damit zu erklären.

## Epic-Spiele anderer Launcher (11.12., 0.3.8)

- Gebaut auf `claude/epic-fremdlauncher-038`: Spiele mit `ThirdPartyManagedApp`/`ThirdPartyManagedProvider` bleiben in Epics Liste (`EpicGame.managedBy`, `OtherLauncher.swift`), als Karte „Läuft über Ubisoft Connect“ / „… EA app“ / „… einen anderen Launcher“. Sie tragen einen `AntiCheatBlock` ohne Anti-Cheat (`otherLauncher`), darum greifen die Sperren von Karte, Schnellmenü, Pad und Warteschlange; `EpicStore.install` und `launchCommand` lehnen sie zusätzlich ab, `startNext` überspringt sie.
- Skull and Bones: Die Profile kennen es nur unter der Steam-ID 2853730. Fehlt der Epic-Eintrag (`epic.<namespace>`), sucht `EpicStore` mit `GeforceNowTitles` unter den Profilen mit `geforceNow` nach genau einem mit demselben Titel (Groß-/Kleinschreibung, Satzzeichen, ™ ® ©, Leerzeichen angeglichen, Editionen nicht); ein Treffer gibt den Knopf, null oder mehrere keinen. Zweig `claude/epic-suche-038`. Live offen: Knopf auf der Karte, im Schnellmenü und per Pad.
- [ ] (später) Offen für später: Ubisoft Connect und EA app selbst starten (Stufe wie Battle.net); dann fällt die Sperre je Launcher.

## Epic-Suche (12.12., 0.3.8)

- Gebaut auf `claude/epic-suche-038`, hinter dem Schalter `epicStoreSearch` (aus): `EpicSearch.swift` fragt `launcher.store.epicgames.com/graphql` als Epic-Launcher (User-Agent aus legendarys `egs.py`, legendarys Token aus `user.json`, wenn es noch gilt, sonst ohne), nur wenn der Spieler sucht, 8 s, Treffer als `StoreHit` (`.epic(<Angebots-ID>)`, Doppel-Logik über den Titel). Bei 403, Fehler oder leerer Antwort bleibt die Browser-Zeile. **Nie gegen Epics Server gelaufen.** Live offen: antwortet der Launcher-Host, mit und ohne Token (siehe `docs/LIVETEST-0.3.8.md`, Abschnitt 11); stimmt der User-Agent noch; Preise und Cover; Link `/p/<slug>` öffnet die Seite. Erst nach der Runde den Schalter standardmäßig an oder die Zeile ersetzen.

## Rote Läufe auf GitHub (23.12.)

Ziel (Thomas): Eine Fehlermail kommt nur noch bei einem echten Fehler. Durchgesehen sind 400 Läufe seit dem 6.11.

| Was rot war | Ursache | Behoben |
|---|---|---|
| „Update components“, seit 8.12. täglich | DXMT 0.81 heißt `dxmt-v0.81.tar.gz` statt `…-builtin.tar.gz`; der Aufbau darin ist gleich | Muster nimmt beide Namen, am 25.12. gegen GitHub gelaufen. Ein unbekannter Name in einem neueren Release ist die ersten zwei Tage und montags rot, sonst eine Warnung |
| „Update components“, 30.11.–5.12. | Wine 11.18 unter neuem Dateinamen | seit 5.12. |
| „Update components“, 8.11. | GitHub antwortete nicht | Drei Versuche, dann Warnung, montags rot |
| „Update game profiles“, 20.–23.11. | NVIDIA wies den Abruf ab | seit 22.11. wird NVIDIA nicht mehr gefragt; andere Quellen: wie oben |
| „Signatures“ auf `main`, fünfmal nach einem Merge | Geänderte Listen werden erst nach dem Merge signiert | Der Lauf wartet bis zu 30 Minuten auf die Signatur |
| „Build and test“ 8.12., „Build engine fixes“ bei v0.3.5 | GitHub hatte 15 Minuten lang keinen Mac frei | Teils: Jeder Release-Tag baute drei Pakete unnötig mit, das entfällt |
| „Signatures“ an Pull Requests, seit 5.12. ohne Start | GitHub sperrt `pull_request_target` in öffentlichen Repos | Läuft als `pull_request`; Prüfer und Schlüssel kommen weiter von `main` |
| Läufe der Bot-PRs (kein Mail-Grund) | GitHub hält sie bis zu einer Freigabe an, weil ein Ablauf den PR öffnet, und nennt sie nach 30 Tagen gescheitert | Ein gleicher Vorschlag wird nicht neu gepusht. Eine Signatur darauf bleibt so erhalten |

- [ ] (Release) Vor dem Merge auf dem Zweig laufen lassen, weil „Build and test“ sie nicht abdeckt: `release.yml` (Probelauf), `graphics.yml`,
  `gamepad.yml`, `enginefix.yml`, `kosmickrisp.yml`. Alle Actions sind auf Node 24 gehoben (checkout 7, setup-python 7, upload-artifact 7,
  download-artifact 8, cache 6). `components.yml` und `profiles.yml` erst auf `main` starten: Von einem Zweig aus überschrieben sie den Bot-PR.
- [ ] (Release) Nach dem Merge: Dependabot schließt #21–#26 von selbst oder sie werden geschlossen. Neue kommen gesammelt, einer im Monat.
- [ ] (Release) „Signatures“ bleibt am Pull Request rot, solange eine Liste unsigniert ist. Das ist die Sperre vor dem Merge.
- [ ] (Release) Der PR zu diesem Zweig (#64) ist bei „Signatures“ rot, weil er `signatures.yml` ändert. So ist die Prüfung gebaut: von Hand lesen.
- Ein Pull Request, der `.github/` ändert, könnte die Prüfung „Signatures“ selbst umschreiben. Ihr Grün zählt dort nicht. Spieler schützt die
  App, die jede Signatur selbst prüft, und der Lauf auf `main` nach dem Merge.
- **DXMT 0.81 kommt nicht von selbst mit** (25.12.): Mit dem neuen Muster hätte der nächste Nachtlauf 0.81 in PR 41 gelegt, zusammen mit Grafik- und Controller-Paket, und unter 0.80 stand die Lizenz von 0.81.
  Jetzt bleibt 0.80 mit MIT stehen und wird nicht mehr zur Erneuerung vorgeschlagen (`DXMTFileNameTests`).
- [ ] (Thomas) DXMT 0.81 aufnehmen (LGPL). Nach seinem Ja in `components/sources.json` drei Zeilen: `tag` auf `v0.81`, `license` auf `LGPL-2.1-or-later`, `propose` wieder an. Erst nach 0.4.0, und wenn PR 41 unterschrieben ist.

## Live-Runde 8.12. (0.3.7, Kandidat 40d9b46b)

Die Pflichtpunkte aus [LIVETEST-0.3.7.md](LIVETEST-0.3.7.md) sind bestanden. Offen blieb:

- [x] **Wukong stürzt mit D3DMetal 3.0 ab, `EXCEPTION_ILLEGAL_INSTRUCTION`.** 8.12. um 13:46:50, 125 s nach dem Start;
  am 29.11. zweimal nach 32 und 46 s. Am 8.12. liefen danach zwei Läufe mit 3.0 und einer mit 4.0b3 durch. Der
  Aufrufstapel in `CrashContext.runtime-xml` ist leer. Die drei Ordner `UECC-Windows-…` mit `UEMinidump.dmp` liegen in
  `b1/Saved/Crashes` des Benchmarks und bleiben dort. Während des Laufs vom 8.12. lag zweimal eine andere App vorn.
  Anfangen: Minidump lesen (welches Modul, welcher Befehl), dann prüfen, ob `ROSETTA_ADVERTISE_AVX` beteiligt ist.
- [x] (entschieden am 24.12.: nein, 3.0 bleibt für alle, Zahlen in `docs/ENTWURF-D3DMETAL4.md`) **Entscheidung: Wukongs Profil auf D3DMetal 4?** Gemessen an der Sperre von 60 FPS: 3.0 Ø 60 und 59, Minimum 11
  und 12, unteres Fünftel 57 und 58; 4.0b3 Ø 60, Minimum 44, unteres Fünftel 57. 4.0b3 hatte den einen tiefen Einbruch
  nicht. Ein Lauf ist dafür zu wenig, und 4.0b3 muss jeder Spieler selbst von Apple laden. Nächster Schritt: je drei
  Läufe ohne Sperre mit dem Messlauf (`claude/messlauf-04`).
- [x] (erledigt: der Hinweis steht in docs/LIVETEST-SHADER-CACHE.md Zeile 21 (UE-Spiele und ihr PSO-Cache bei Fassungswechsel), geprüft 20.12.) **Wukong kompiliert nach einem Wechsel der D3DMetal-Fassung selbst neu.** Das Spiel führt einen eigenen Vorab-Cache
  je gemeldeter Grafikkarte (`b1/Saved/D3DDriverByteCodeBlob_V<Hersteller>_D<Gerät>_….ushaderprecache`): 3.0 meldet mit
  MetalFX 0x10DE/0x66AF, 4.0b3 0x10DE/0x2684. Nightforge hat darauf keinen Zugriff, der Cache von D3DMetal blieb liegen.
  In „Bleibt außerhalb von Nightforge“ der Shader-Liste aufnehmen; offen, ob der Rückweg auf 3.0 noch einmal sichtbar
  kompiliert.
- [x] **Zwei Neustarts von Steam kurz nach dem Öffnen, ohne Grund im Protokoll** (13:24:45 und 13:25:33, 8.12.). **Erledigt 14.12.
  (`claude/nachschub-04`):** Alle Wege durchgesehen, die Steam beenden und wieder starten. Ohne Grund waren noch: jedes
  `Engine.stopSteam` (das Beenden selbst schrieb nichts; `Engine.uninstall` startet Steam gleich danach neu, die Starts von Epic- und
  GOG-Spielen beenden Steam für eine eigene Sitzung mit anderem D3DMetal, msync oder Retina, der Motorwechsel, Steam-Wechsel und
  Laufwerke), `restartHungSteam` (nur „Wine session ends: …“), und `restartStuckSteam` schrieb „Steam did not come up“ auch, wenn ein
  Spiel den Neustart für seine Einstellungen brauchte (so am 13.12. 00:32 bei Far Cry 3). Jetzt verlangt `stopSteam` einen Grund und
  schreibt „Steam ends: <Grund>“, sobald es ein laufendes Steam beendet (nil nur, wo die Zeile davor schon steht: Neustart, „Steam
  sleeps“, „Steam switch“); `restartHungSteam` schreibt dieselbe Neustartzeile wie `restartSteamInBackground`; `restartStuckSteam` nennt
  je Aufrufer den Grund. Protokoll dieses Macs seit 13.12. (nur gelesen): sechs Starts von Steam im Hintergrund, keiner ohne Grund
  davor (13.12. 00:33 nach „Steam restarts for Far Cry 3 …“, die übrigen fünf nach dem Öffnen von Nightforge). Steams eigener
  Neustart nach einem Update bleibt ohne Zeile von Nightforge (Steam startet sich selbst). Test: `tests/SteamStopTest` (`stopReasons`).
- [x] **Der Import einer D3DMetal-Fassung entfernt die mitgelieferte** („Wine session ends: D3DMetal is removed“,
  `Components/d3dmetal` ist danach weg). Prüfen, ob der Rückweg auf 3.0 ohne Apples .dmg angeboten wird. **Geprüft 14.12.
  (`claude/nachschub-04`), kein Code geändert:** Nicht der Import hat die 3.0 entfernt, sondern „Entfernen“ im D3DMetal-Blatt.
  Die Protokollzeile hat nur diesen einen Aufrufer (`D3DMetalFlow.removeD3DMetal`, nach der Rückfrage); am 8.12. stand sie um
  13:55 zwischen Lauf 2 und 3, und `choice.json` trägt danach eine neue Zustimmung (12:55:42 UTC). Ein Import schreibt nur in
  `D3DMetal/Apple/<Fassung>`, `pruneImports` räumt nur dort, und `Engine.removeUnusedComponents` behält die Fassung, die die
  Komponentenliste nennt (3.0). Rückwege ohne .dmg, solange die Liste D3DMetal 3.0 hat: „Von Nightforge laden“ im selben Blatt
  (nimmt die 3.0 vom Mac, wenn sie noch da ist, sonst lädt `ensureEngine` sie); eine Antwort, die eine Beta nennt (Stand 0.3.7),
  fällt von selbst auf die 3.0 der Liste zurück; eine Beta, die nach dem Entfernen importiert wird, holt die 3.0 der Liste mit
  (`downloadStandard`). Am 8.12. ging der Rückweg über Apples 3.0-.dmg (14:25), deshalb fehlt `Components/d3dmetal` auf diesem
  Mac bis heute. Test: `tests/D3DMetalTest` (`wayBack`).

## Leistungs-Audit (8.12., `claude/leistung-audit-04`)

Bericht: `docs/recherche/leistung-audit-2026-12.md` (Rangliste in Abschnitt 6). Messrunde: `docs/LIVETEST-0.4.md`, Block F.
Gebaut sind der Messlauf (`claude/messlauf-04`) und das Lernen des Bildtakts auf D3DMetal (`claude/nachtpaket-04`); die übrigen Hebel nicht.

- [ ] (später) Nutzer liest Kurzfassung und Rangliste und wählt, was gebaut wird; die Messrunde (Block F) mit ihm.
- [ ] (Release) **Die frühe Shader-Übersetzung kommt bei Spielern nicht an.** Die App schreibt `d3d11.prepareShaders = 1`
  (`Engine.swift:3150`), die `d3d11.dll` des ausgelieferten Pakets `11.18-dxmt0.80-17` kennt die Option nicht (`strings`,
  8.12.; keine `prepare:`-Zeile im Protokoll). Anfang: Kurztest des gebauten Pakets (`ablauf.sh test`), Bot-PR #41, dann
  Manifest und Signatur (Nutzer). Siehe unten „Der Merge hat ein Grafik-Paket …“.
- [x] **`FramePacing` lernt auch auf D3DMetal** (`claude/nachtpaket-04`, gebaut, in keinem Spiel gesehen). Die Bibliothek, die dort
  das Limit hält (`wrapper/d3dmetal-pace.m`), zählt die abgegebenen Bilder und schreibt `[nightforge-d3dmetal] <Programm>: 58.2 FPS
  over 60 s, …` wie DXMTs Patch: alle 10 s in den ersten zwei Minuten, danach jede Minute. Kein neuer Haken: gezählt wird nur, wo sie das
  Limit hält, also nie bei Spielen mit Cheat-Schutz und nie ohne Limit („Am schnellsten“). `LaunchHealth` zählt die Zeilen nicht als
  Beleg für einen Weg (Dead Island 2 zeichnete auf D3DMetal 21 s und stand dann schwarz), das Standbild (`StillPicture`) und der
  Spieletest lesen sie mit. Test `tests/D3DMetalPaceTest` (C-Regeln gegen den Swift-Leser, Takt, Pause, Lernen wie auf DXMT).
- [ ] (ansehen) Live-Rest dazu: Block F2 in `docs/LIVETEST-0.4.md` (Zeilen im Protokoll, 60 → 40 beim nächsten Start). Wirkt 40 dort nicht
  gleichmäßiger als 60, das Lernen auf D3DMetal wieder abschalten (Anfang: `FramePacing.automaticLimit`).
- [x] **Das Limit auf D3DMetal kostet keinen Steam-Neustart mehr** (20.12., `claude/nachtpaket-04`, in keinem Spiel gesehen). Steams
  Umgebung trägt nur noch die gleichbleibende Marke `NIGHTFORGE_D3DMETAL_PACE=1` (`D3DMetalPace.marker`), das Limit steht allein in der
  Erlaubnisdatei, die jeder Start neu schreibt oder löscht. `D3DM_MAX_FPS` gibt es nicht mehr; D3DMetal 3.0 kannte den Namen nie. Ein
  neu gelerntes Limit, zwei D3DMetal-Spiele mit 60 und 40 und der Wechsel zwischen mit und ohne Limit brauchen keinen Neustart.
  Spiele mit Cheat-Schutz bekommen die Marke nie, Steam startet für sie neu wie bisher. Gemerkte Einstellungen mit der alten Variable
  werden beim Lesen übersetzt. Tests: `EngineLayoutTest` (`antiCheatPace`, `paceAcrossGames`, `paceUnderAnotherGame`,
  `paceFromOldSettings`), `D3DMetalPaceTest`.
- [ ] (ansehen) Live-Rest dazu: der letzte Schritt von Block F2 (zwei D3DMetal-Spiele nacheinander, kein „Steam restarts for …“ wegen des Limits).
- [x] **Verglichen wird mit dem, womit das laufende Steam wirklich begann** (20.12., `claude/nachtpaket-04`, in keinem Spiel gesehen).
  Startete ein Spiel neben einem laufenden, merkte sich Nightforge Einstellungen, die dieses Steam nie bekam, und der nächste Start
  desselben Spiels fragte keinen Neustart an. Jetzt schreiben beide Stellen, die Steam frisch starten (`Engine.startSteam`,
  `Launcher.launch`), die Notiz `Engine.SteamBegan`: Umgebung, Retina-Modus der Sitzung, msync, D3DMetal-Fassung, Frame-Protokoll.
  `prepareLaunchEnvironment`, `setCloserLook` und `setFrameLog` vergleichen damit, auch nach einem Neuöffnen von Nightforge. Fehlt die
  Notiz oder passt sie nicht zur Signatur, gilt das alte Verhalten. Was ein Spiel lässt, wie es ist (D3DMetals Werte auf einer anderen
  Schicht, der Vulkan-Treiber), ist dabei das des laufenden Steam: Hin und Her kostet weiter keinen Neustart. Ein Spiel neben einem
  laufenden bekommt seine Auflösung jetzt nach dem Retina-Modus der Sitzung statt nach seinem Wunsch (`retinaModeForStart`). Die Pfade
  der Notiz gehen wie die des F5-Gedächtnisses nie in einen Problembericht. Tests: `EngineLayoutTest` (`besideARunningGame`,
  `besideAStoresGame`).
- [ ] (ansehen) Live-Rest dazu: Block F2a in `docs/LIVETEST-0.4.md`.
- [x] Wer Leistungsanzeige oder Game Mode umschaltet, während ein Spiel läuft, bekommt sie erst mit Steams nächstem Start:
  `applySteamSettings` wartet dann nicht auf das Spielende, und ein Spielstart verglich diese beiden nicht. Gebaut 20.12.
  (`claude/backlog-b-04`, nicht live gesehen): `Engine.SteamBegan` trägt `hud` und `gameMode` (optional, eine alte Notiz gilt wie
  vorher); `prepareLaunchEnvironment` hält beide gegen die Notiz, der nächste Spielstart bei laufendem, unbeschäftigtem Steam
  startet es einmal neu (Protokoll: `Steam restarts for <Spiel>: … (performanceHUD)` bzw. `(gameMode)`), unter einem Spiel nie. Test
  `displaySwitchedDuringAGame` in `tests/EngineLayoutTest`; live: `docs/LIVETEST-0.4.md` F2b.
- [x] „Am schnellsten“ und MetalFX ohne Retina-Schirm (14.12., `claude/metalfx-schnell-04`, nicht live gesehen). Die Zeilen im alten Befund
  waren verrutscht: `GameOptions.resolved` (`Launcher.swift:327`) setzte MetalFX bei „Am schnellsten“ immer auf an, die Automatik
  (`effectiveUpscaling`, `Launcher.swift:372`) prüfte `Hardware.current.retina`. Jetzt entscheidet die reine Funktion `MetalFXRule`
  (`MetalFXRule.swift`): „Am schnellsten“ = an nur mit Retina-Schirm und ohne Profil-Verbot; „Automatisch“ = Schalter „Schön & flüssig“,
  kein Verbot, Retina. Ein Profil-Verbot gilt immer. Grund: Ohne Retina hat das Fenster nicht mehr Pixel als das Spiel zeichnet, MetalFX
  rechnet hoch und der Schirm wieder herunter (Audit 3.1, Patch rechnet mit Faktor 2); das kostet Bildrate und bringt kein schärferes Bild.
  Von Hand auf „An“ gestelltes MetalFX („Eigene“) bleibt an. „Ausgewogen“ (nur noch gespeicherte Werte) bleibt, wie es war.
  Test `tests/MetalFXRuleTest/run.sh`. Offen: an einem 1080p-Schirm B mit MetalFX an und aus messen (Block F5), erst dann ist der
  Bildraten-Gewinn belegt (bisher aus dem Code gelesen).
- [x] **Deliver Us Mars, MetalFX aus bei „Automatisch“ (13.12. 00:41), geklärt:** Das Spiel lief auf D3DMetal, der Schirm war 1920×1080 bei
  60 Hz ohne Retina; kein Profil, kein Anti-Cheat, kein FramePacing-Eingriff, sondern die Retina-Prüfung der Automatik. Das ist richtig:
  MetalFX hat dort nichts hochzurechnen, und auf D3DMetal kommt MetalFX ohnehin nur über das DLSS des Spiels (Retina-Modus nur mit
  Profilfeld `dlss`). Die 92 % Grafikchip waren also nicht die Folge der Regel, sondern die Last des Spiels bei 1080p mit
  Shader-Übersetzungen im ersten Start. Was hilft, ist eine andere Sache (Auflösung im Spiel senken, zweiter Start nach dem
  Shader-Zwischenspeicher, Profil mit `dlss` prüfen), nicht MetalFX. Test: der Fall steht in `MetalFXRuleTest`.
- [ ] (später) Steam neben Epic- und GOG-Spielen: **Browser-Teil gebaut** (`claude/nachtpaket-04`): `SteamPriority.plan` entscheidet rein
  (Muster, Helfer, starten ja/nein), `watchBesideStore` ruft es nach dem Start eines Epic- oder GOG-Spiels in Nightforges
  Umgebung (`startDirect`, Aufruf in `launch`), einer Mac-Fassung von GOG (`launchGOGMac`) und eines Battle.net-Mac-Spiels. Muster:
  `\Epic Games\<Ordner>\` bzw. `\GOG Games\<Ordner>\` (wie `windowsFolderMarker`, die Regel der Spielerkennung), bei
  Mac-Fassungen der Installationsordner. Beide Helferlisten (Wine-Steam und Steam für Mac). Nur wenn eines der beiden Steams
  läuft: `SteamOnDemand` weckt Steam nicht unter einem Spiel (`gameBusy`), ohne Steam bliebe das Skript ein `ps` alle 10 s
  ohne Wirkung. Zeilen von `legendary` und `gogdl` zählen nicht als Spiel; nie für CrossOver-Flaschen; `steam.exe` bleibt
  unberührt; am Spiel ändert sich nichts (Cheat-Schutz-Spiele gleich). Test: `tests/SteamPriorityTest` (Entscheidung je Startweg,
  Skript gegen gestelltes `ps`). **Offen:** F6 (im Nachtlauf 21.12. gemessen: die Browser stehen neben Epic-Spielen auf 4, `steam.exe` oft auch, siehe „Nachtlauf 21.12.“; erledigt, soweit ohne Augen prüfbar), und Steam
  schläft neben einem Spiel weiterhin nie (`SteamOnDemand.swift`): dieser Teil erst nach F6.
- [x] Hitze und Energiemodus „Hohe Leistung“ (gebaut auf `claude/nachschub-04`, Kette siehe Commit): Erreicht
  `ProcessInfo.thermalState` während einer Sitzung `.serious`/`.critical` (Benachrichtigung
  `thermalStateDidChangeNotification` in `LibraryModel`, dazu ein Blick beim Start in `FramePacing.recordStart`, kein
  Timer), merkt sich `State.ranHot`, dass diese Sitzung nichts lehrt; `learn` verwirft sie mit einer Protokollzeile.
  `Context.highPower` (nur `true`, sonst nil) unterscheidet den Modus; gelesen wird `pmset -g` einmal je Start abseits des
  Main-Threads. Auf der Spielseite ein ruhiger Satz bei Hitze, ohne Knopf. Test: `tests/GraphicsPresetTest` („a hot
  session changes neither limit nor counter“, „an old saved state decodes“, „a High Power context doesn't match one
  without“). Noch offen: im Spiel erlebt (heißer Mac, Hohe Leistung) ist es nicht.
  **Richtiggestellt 15.12.:** Bis dahin gab es einen Speicherplatz je Spiel (`framePacing.<Spiel>`), und ein Start in einem
  anderen Modus überschrieb ihn: Hohe Leistung am Netzteil löschte die im Akku gelernte 40 samt Zählern, ebenso der
  Stromsparmodus (schon länger). Jetzt hat jeder Modus seinen Platz (`FramePacing.key`): normal wie bisher `framePacing.<Spiel>`
  (vorhandene Zustände gelten weiter), daneben `.highPower` und `.lowPower`. Ein Wechsel von Bildwiederholrate, Upscaling oder
  Grafikschicht fängt wie gewollt im selben Platz neu an. `learn` liest die Sitzung dort, wo ihr Start sie angelegt hat (der
  Platz mit `mark`), auch wenn der Modus beim nächsten Start ein anderer ist; ein zweiter Start im selben Play in einem anderen
  Modus beendet die ungelesene Sitzung des ersten. Ein alter Stromspar- oder Hohe-Leistung-Zustand unter dem Spielschlüssel
  zieht beim nächsten Start in seinen Platz um. Test: `tests/GraphicsPresetTest` („Each energy mode keeps its own limit“).
- [x] **`pmset -g` bleibt im Release.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): Es liest nur und bleibt auf dem Mac. `Hardware.readEnergyMode`
  ruft es einmal je Spielstart; `tests/test_release_switches.py` nimmt dafür `Hardware.swift` von der Prüfung aus.
- [x] Messlauf erweitert, hinter `gameTest.measurePlay` (gebaut auf `claude/messlauf-04`, Test und Kette grün, in keinem
  Spiel gelaufen): eine Zeile `Play measure of …` je Lauf (`PlayMeasure.swift`, `PlayMeasureNote.swift`) mit Ø FPS,
  1-%-Tief, Anteil über dem Doppelten des Solls, längstem Frame, GPU-Zeit, Speicher und dem Zustand des Macs am Anfang und
  Ende; dazu `scripts/messlauf-vergleich.py`. Spiele mit Cheat-Schutz bekamen vorher die HUD-Variablen in den Prozess;
  jetzt nicht mehr (`GameTest.logsFrames(handsOff:)`). Aufruf und Zeile: Kopf von Block F in `docs/LIVETEST-0.4.md`.
- [ ] (später) Messlauf, offen: erster Lauf in einem Spiel (zeigt, ob die Zeile ankommt und das Skript sie liest). „Direct oder
  Composited“ und Game Mode je Lauf: kein verlässlicher Leseweg gefunden (die HUD-Zeile nennt beides nicht), nicht gebaut.
- [ ] (später) Wege je Spiel messen und ins Profil (`graphics`): 13 von 748 Profilen nennen einen Weg (F3, C1).
- [x] *(überholt, 24.12.)* **Composited statt Direct bei D3DMetal (R1).** Seit Paket 3 von Smarter Start startet Unreal ab 4.26 mit DirectX 12 zuerst
  auf D3DMetal (`profiles/way-rules.json`, R1): sicherer beim ersten Start, aber D3DMetal zeichnet oft „Composited“ statt
  „Direct“ (Hogwarts Legacy, Guardians in KOMPATIBILITAET-0.4). Anfang: bei den R1-Spielen (Deliver Us Mars, It Takes Two,
  Wukong, Hogwarts, Caretaker) im Metal-HUD Direct/Composited und FPS auf D3DMetal gegen `dxmt -dx11` messen (F7, C1). Zeigt
  DXMT dort Direct und läuft stabil, ist der Weg ein Profil je Spiel oder eine engere Grenze in R1, gemessen mit
  `tests/StartGuessTest`.

## Menü-Audit (8.12., `claude/menue-audit-04`)

- [x] **Menü-Umbau gebaut, Teile 1–3** (`heinzel/menue-umbau-04`, Variante 1, die elf Wahlen nach Empfehlung des Audits
  vorbelegt; Namen sind Platzhalter an einer Stelle: `Sources/Nightforge/MenuNames.swift`):
  - Grafik je Spiel: zwei Stellungen (A „Automatisch“, B „Am schnellsten“, kein FPS-Lock), „Ausgewogen“ entfällt;
    „Am verträglichsten“, Grafikweg, FPS-Limit, MetalFX, HDR, Programm, Startparameter, Problem melden liegen in
    „Erweitert“ des Optionsblatts. Spiele mit Anti-Cheat: kein „Erweitert“ im Blatt (Wahl 4).
  - Migration (einmal, `GameOptionsStore.migrateBalanced`): gespeichertes „Ausgewogen“ wird „Automatisch“ (Schön & flüssig
    an, Retina) oder „Eigene“ mit MetalFX an und dem geraden Anteil; der alte Wert bleibt unter `options.legacy04.<Spiel>`.
    Test: `tests/GraphicsPresetTest`.
  - Einstellungen: 6 → 4 Tabs (Allgemein mit Stores und Startseite · Controller · Speicher · Erweitert mit Wine,
    D3DMetal, Spielmodus, Leistungsanzeige, Mitteilungen, Wach halten, „Nach dem Start“, Über). Startseite ohne
    Schalter „Angeheftete Spiele“ und „Downloads in Arbeit“ (immer an).
- [x] **Menü-Umbau, Rest** (12.12.): Sperre des automatischen Grafikwegwechsels bei Anti-Cheat oder eigenem Cheat-Schutz
  (`LaunchHealth`, `locked`), Controller- und Speicher-Tab (Wartung und Feinschnitt hinter Erweitert), „⋯“ auf der
  Spielseite, Filterzeile mit drei Chips, Einmal-Hinweis, Migration beachtet ein MetalFX-Verbot im Profil (Steam und GOG;
  Epic-Profile gehen nach dem Namensraum, den der Schlüssel nicht trägt).
- [x] **Menü-Umbau, Overlay-Kachel gebaut** (14.12., `claude/nachtrag-abend-04`, nicht am Bildschirm gesehen): „Bildrate“ (30 / 60 / ohne Grenze)
  ist jetzt „Grafik“ mit den zwei Stellungen des Optionsblatts (`OverlayRules.nextMode`, `withMode`, Kachel in `OverlayTiles.swift`).
  Gleiche Namen (`MenuNames`) und gleiche Wirkung wie das Blatt (`GameOptions.choose`), ab dem nächsten Start; gleiche Verfügbarkeit
  wie die alte Kachel (nur Windows-Spiele, nicht WineD3D, nicht D3DMetal mit Anti-Cheat). Steht das Spiel auf „Eigene“ (oder
  „Am verträglichsten“), zeigt die Kachel das samt Zeile „Im Optionsblatt des Spiels eingestellt.“, keine Stellung leuchtet, ein
  Druck tut nichts; eigene Werte werden nie überschrieben. Akku sparen unverändert. Der Nutzer benennt die Platzhalter am Mac und geht
  Block G in `docs/LIVETEST-0.4.md` durch.

## Landingpage nach Apples Vorbild (23.12., `claude/seite-start-vr-04`)

Thomas: smarter Start und VR nach vorn, eine schönere Spieleübersicht, und auf den ersten Blick viel weniger Text. Jede
Bühne hat eine Zeile, einen Satz und ein Bild; die Erklärungen stehen unter „Fragen“ (`#start`, `#vr`).

- `site/geprueft/` zeigt die Spiele als Cover mit Suche, Filtern und Detailkarte. Die Daten stehen in
  `site/geprueft/spiele.json`; `scripts/site-games.py` schreibt sie in die Seiten, `tests/test_site_games.py` prüft das.
  Aufgenommen ist nur, was auf unseren Macs lief (KOMPATIBILITAET-0.4, LAEUFT, Start-Evidenz).
- [ ] (Release) Bei jedem neu geprüften Spiel: Eintrag in `spiele.json`, dann das Skript. `mac` nennt die Chips, auf denen es lief, `fps` nur eine Bildrate aus dem Spiel selbst, `controller` nur, wo damit gespielt wurde.
- [x] **Die Liste als Zeilen statt als gemalte Cover** (`claude/seite-spieleliste`, 30.12.): Suche, Filter für Weg, Store und Controller, Sortieren nach Name oder Datum, je Zeile Ergebnis, Bildrate, Store, Weg, Chip
      und Monat. Dieselbe Datei schreibt die Tabelle im README und die Zeilen auf der Startseite. Thomas hat sie am 30.12. gewählt, ohne Cover.
      - Berichtigt: God of War lief mit dem TAA des Spiels („Balanced“), nicht mit MetalFX. Die Fußzeile sagte, die Cover seien in den Screenshots ausgeblendet; seit 0.4.0 sind sie zu sehen.
      - Beim Zusammenführen mit 0.5: `scripts/spieleliste.py` liest aus `spiele.json` noch keinen Chip, der steht jetzt darin.
- [ ] (Release) Palworld, 7 Days to Die und Deadlock fehlen, bis sie auf der heutigen Engine geprüft sind; Dead Island 2, bis die
  veröffentlichte Version seinen Weg von selbst nimmt.
- [ ] (Release) VR-Bühne der Startseite: „In Arbeit“ statt „In Arbeit für 0.4“, ohne Version und Termin (Thomas 27.12.: VR erst in 0.5). Liegt auf `claude/release-texte-04`, ebenso README und FAQ.

## Landingpage schlank (29.11., `claude/site-schlank-04`)

- [x] (erledigt: v0.3.7 (3c669d95) enthält claude/site-schlank-04, geprüft 20.12.) Thomas sieht `docs/SITE-SCHLANK-VORHER-NACHHER.md` und die Seite; Merge nach `main` (veröffentlicht sofort über
  `pages.yml`) nur mit seinem OK.
- [ ] (Release) Bild im Fernseher: Aufnahme aus dem Konsolenmodus, DE und EN, Cover ausgeblendet (Koordinator). Bis dahin
  `site/img/shots/pad-*.webp` vom 31.10.; beim Tausch auch Alt-Text und Bildunterschrift prüfen.
- [ ] (Release) Englische Aufnahmen für „Einstellungen › Controller“ und „Infos zum Spiel“ fehlen; die FAQ zeigt beide nur auf Deutsch.
- [ ] (Release) Bei jedem Release: Zeitleiste in `site/faq/` („Die letzten Versionen“) und die feste Versionsnummer in
  `site/index.html` und `site/faq/` nachziehen (`main.js` holt sie live, die feste Zahl ist der Rückfall).

## B5: Start direkt in den Konsolenmodus (29.11., Zweig `claude/konsolenstart-04`)

- [ ] (ansehen) Live-Test (Thomas), Schritte in `docs/ENTWURF-KONSOLENSTART.md` Abschnitt 8: Nimmt macOS das Anmeldeobjekt mit der
  selbst ausgestellten Signatur an, kommt Nightforge nach der Anmeldung im Vollbild nach vorn, wie lange ist der
  Schreibtisch zu sehen. Anfang: `LoginStart.swift`, `wine.log` „Opened at login“.
- [ ] (später) Anfrage „Konsolenmodus“ mit Anmeldeobjekt. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): Variante A, ein dritter Knopf „Auch beim
  Anmelden“ (`docs/ENTWURF-KONSOLENSTART.md`, Abschnitt 6). Gebaut wird sie, sobald der Live-Test darüber zeigt, dass macOS das Anmeldeobjekt annimmt: Ein Knopf in der
  ersten Frage muss halten, was er sagt. Der Schalter steht schon in den Einstellungen.

## Nacht 23./24.11. (Befunde und offene Entscheidungen, je eine Zeile)

- [x] 47 s bis Steam nach Update oder schnellem Wieder-Öffnen: ein Steam beim Beenden wurde stehen gelassen. Fix auf
  `claude/update-start-04` 230931cf (wartet bis 20 s, dann Start; build.sh wartet auf das Beenden-Skript), Kette grün, Vorschlag 0.3.6, live beim nächsten Einspielen.
- [x] Nur Entwickler-Macs: `Engine.ownProcesses` zählte die Wine-Prozesse der Testreihen mit (gleicher Components-Ordner;
  „Killed: 9“ vom 23.11. abends). Behoben im Test, nicht im Code, der Prozesse beendet: `tests/WineLibraryTest` startet Wine
  aus einem APFS-Klon der Engine in `build/engine-cache/` (`scripts/engine-copy-lib.sh`, benannt nach Version und Stand,
  erst als `.partial-…`, dann umbenannt; Ablage ohne `cp -c` → Test überspringt mit Grund) und prüft per `lsof -a -d txt`, dass
  kein Prozess der Sitzung seine Programmdatei unter `~/Library/Application Support/Nightforge` hat (mit dem alten Aufruf rot).
  Laufzeit unverändert (~19,5 s warm, ~40 s beim ersten Mal). Von Hand gestartete Skripte, die noch aus Components starten:
  `tests/UnityDialogTest/dialog.sh`, `tests/kosmickrisp/probe-d3d9.sh`, `tests/laufwerke/probe-zugriff.sh` (nur laufen lassen,
  wenn Nightforge nicht läuft, oder mit `WINE=` auf die Kopie zeigen).
- [ ] Langes Vibrieren nach „Console mode on (the small menu)“ (23.11. 20:07), winexinput.sys kurz davor: vermutlich Wine/SDL.
  DualSense, gut 3 s, hörte von selbst auf (Thomas). Probe mit Thomas: a) Pad einschalten ohne Drücken, b) Konsolenmodus
  3× an/aus. Abnahme 23.11.
- [ ] (ansehen) Epic-Blitzer: beim Start von Frostpunk ganz kurz Nightforge zu sehen (Befund A, 23.11. 19:23). Probe bei Worker O, dazu
  eine Bildschirmaufnahme mit ⌘⇧5 durch Thomas.
- [ ] (ansehen) macOS' Fragen vorab (`docs/ENTWURF-MACOS-FRAGEN.md`, `claude/macos-fragen-04`): gebaut, live zu prüfen (Abschnitt 5,
  neues Benutzerkonto). Offene Wahlen (Abschnitt 4): Text der Ansage auf dem Vorhang, Mikrofon in die Ersteinrichtung,
  Begründung in macOS' Frage. Nicht gebaut: Frage zum Wechsellaufwerk bei der Übernahme vorab.
- [ ] (ansehen) Mauszeiger auf stehendem Vorhang (Abnahme 23.11.): Seit `zeiger-park-035` (3573765f) verschwindet er, sobald der
  Vorhang fällt. Offen bleibt der Zeiger, solange der Vorhang steht und das Spiel schon vorne ist. **Gebaut auf
  `claude/blitzer-04`:** Steht der Vorhang, hat das Spiel die Front und sein Bild ist da, parkt Nightforge den Zeiger am
  unteren Rand (`pointerUnderCurtain` → `.park`). Das gilt nur für Pad-Spieler mit ruhender Maus. Fragt das Spiel, Steam
  oder macOS etwas, bleibt er. Live mit Thomas prüfen: Steam-Spiel mit Pad starten, Zeiger auf dem Vorhang?
- [ ] (ansehen) Dock-Symbol eines Spiels im Nachlauf (Wukong, 23.11. 19:08; Beenden dauerte 48 s). **Gebaut auf `claude/blitzer-04`:**
  `hide-steam-dock.dylib` macht den Spielprozess 10 s nach seinem letzten Fenster zur Accessory-App (wie
  `GameStage.endingPatience`), damit geht das Symbol. Ein neues Fenster holt es zurück (winemac). Ein minimiertes oder
  versteckt geschaltetes Spiel behält es. Probe für die 48 s selbst: `docs/probes/nachlauf-sample` (sample, nur lesend),
  Live-Lauf über den Koordinator. Live mit Thomas: Wukong beenden, Symbol nach etwa 10 s weg, wine.log „no window left
  for 10 s“.
- [x] *(überholt, 24.12.)* Steam-QoS messen: Steam 15–25 s bei 5 von 7 Starts am 23.11.; Testschalter `SteamQoS` auf `claude/start-schneller-04`
  (`docs/ENTWURF-SPIELWECHSEL.md`, Abschnitt „Steam mit eigener QoS“), Messung A/B steht aus.
- [ ] (Thomas) Entscheidungen von Thomas, offen: D7VK ausliefern (`claude/klassiker-bau-04`, manifest), KosmicKrisp-Mesa-Patch nach außen
  schicken (`scripts/kosmickrisp/proposed/0003`), DEP-Patch (LGPL, `nx-compat-04`), ein GOG-Kauf als Testfall für D3D 3–8,
  GTA-V-Live-Lauf (`gta-lizenz-livetest.md` im Notizordner).
- [x] (erledigt: d7e380c4, db8ec8ac, 7aa38b1d, 75173e10, f383e29e und 5e55c073; AC1 bleibt beim Signieren der Liste, geprüft 20.12.) Audit der 0.4-Zweige (`docs/AUDIT-0.4.md` auf `claude/audit-04`): DM1–DM4 (d3dmetal4-messen), OV1–OV3 (overlay),
  SS1 (start-schneller), AC1/AC2 (anticheat). SP1–SP5 sind auf `claude/steam-pad-wahl-main-04` erledigt (5e55c073, Kette grün).

## Nach der Abnahme 23.11.

Was nach der Abnahme heute Abend wartet. Stand 23.11.2026, 13:45, `claude/staging-035` 121eb176. Nichts davon ist
gepusht. Gemergt wird erst mit dem OK des Nutzers.

**Wartende Zweige**
- [x] (erledigt: v0.3.5 (1e605c6b) enthält claude/zwei-pads-04, geprüft 20.12.) `claude/zwei-pads-04` (f109d2b0, Kette grün, vom Koordinator geprüft): zwei Pads, gehaltene Richtungen und Scrollen je
  Pad. Fertig, wartet auf den Merge nach der Abnahme (zusammen mit `audit-klein-035`), danach Gegenprüfung mit einem Pad.
  Live mit zwei Pads: Nummern, Licht, Abstecken.
- [x] (erledigt: v0.3.5 (1e605c6b) enthält claude/audit-klein-035, geprüft 20.12.) `claude/audit-klein-035` (395c98ce, Kette grün 13:31): N3–N5 aus `docs/AUDIT-0.3.5-NACHTRAG.md`. Der Blick auf eine
  kaputte Sitzung liest nur den Zuwachs von wine.log. Die Adapter-Zeile zählt nur vor dem ersten Programm eines Spiels.
  `neverSyncs` wird je Steam-Start gemerkt. Vom Koordinator geprüft, Merge nach der Abnahme.
- [x] (erledigt: v0.3.5 (1e605c6b) enthält claude/site-035, geprüft 20.12.) `claude/site-035` (1c24bc23): Landingpage und README für 0.3.5, ungemergt, bis der Nutzer
  `docs/SITE-0.3.5-VORHER-NACHHER.md` gesehen hat. Vor dem Release: das Datum der Zeitleiste, die Versionszeile mit der echten
  DMG-Größe, Sätze zu [offen]-Punkten streichen, die in der Abnahme durchfallen.

**Offene Wahlen des Nutzers** (Übersicht in `docs/ROADMAP-0.4.md`)
- [x] (erledigt: gewählt am 23.11. (Punkte 1, 3, 4), gebaut 5e55c073; Punkt 2 und 5 stehen bei „Steams Abfragen mit dem Pad“, geprüft 20.12.) Steams Fragen mit dem Pad (`docs/ENTWURF-STEAM-PAD.md`): „Bedienungshilfen“ in die Konsolenmodus-Anfrage? Leistentext
  ohne Erlaubnis (Vorher/Nachher)? Startoption in Nightforge fragen? Dazu Probe B an einer Frage des Windows-Steam.
- Pad-only (`docs/ENTWURF-PAD-ONLY.md`): Pad-Tastatur für jedes Textfeld, Ordnerwahl ohne Dateifenster, Berichte per QR,
  Meldungen mit Knopf (erst live prüfen), Epic-Anmeldung.
- Spielwechsel ohne Steam-Neustart (`docs/ENTWURF-SPIELWECHSEL.md`): Weg 1, 2 oder 3 (Empfehlung für 0.3.5: 3).
- Hängendes Spiel (`docs/ENTWURF-HAENGER.md`): erst mit `gameTest.hangWatch` messen, dann Angebot A, B oder C.
- AVX unter Wine (`docs/ENTWURF-AVX.md`): Weg A oder D (Empfehlung für 0.3.5: D).
- [x] (erledigt: 0922b651, Glasblatt-Leiste gewählt am 23.11., geprüft 20.12.) Großes Overlay: die Variante (Board `entwuerfe/Overlay.dc.html`), dazu, was es live können soll
  (`docs/ENTWURF-OVERLAY-FUNKTIONEN.md`). Der DXMT-Patch für eine Bildratengrenze im laufenden Spiel bräuchte das OK wegen LGPL.
  Technik liegt bereit, noch nicht eingehängt: `SystemVolume` (Lautstärke des Macs, Kachel aus ohne Software-Lautstärke) und
  `GameScreenshot` (nur das Spielfenster, Erlaubnis nur geprüft), Testreihe `tests/OverlayServicesTest`.
- [ ] (Thomas) Klänge (0.4.x): einen der drei Sätze in `docs/entwurf-klaenge-04/index.html` anhören und wählen.
- Startzeit (`docs/ENTWURF-STARTZEIT.md`): die drei Starts mit Zeitmarken heute Abend. Der kürzere Vorhang nach dem ersten
  Bild steht zur Wahl.

**Aus der Abnahme selbst** (`docs/release-notes/v0.3.5.md`, die [offen]-Punkte)
- [x] (erledigt: v0.3.5 erschienen (1e605c6b), Rest in docs/release-notes/v0.3.5.md, geprüft 20.12.) Lichtnaht, Konsolenmodus am Spiel, Wukong mit 60 FPS, eine Sekunde Bildruhe, Overwatch, zwei Kopien mit dem Release,
  Startphasen. Was durchfällt, kommt aus den Release-Notizen und aus `claude/site-035` heraus.

## Sessions aufgeräumt (14.11.)

Sechs Sessions sind archiviert, ihre Zweige stecken alle in `claude/staging-033` (Testbuild 4d7806c): Audit
(`claude/audit-033-rest`), Konsolen-Gefühl (`claude/lizenz-randfaelle-033`), Engine/Leerlauf-Ruhe
(`claude/ruhe-im-leerlauf-033`), Ladescreen-Audit (`claude/ruhiger-ladescreen-033`), Overlay (`claude/overlay-entwurf`),
Shader (`claude/recursing-kapitsa-658edc`). Offen bleibt nur die Landingpage-Session. Was sie offen ließen und sonst
nirgends stand:

- **Länder-Lizenz (Konsolen-Gefühl):** Hat ein Spiel eine normale und eine Länder-Lizenz und Steam fragt beide, zählt
  das Speichern der ersten schon als Ja; der eine Neustart geht dann zu früh raus, Steam fragt die zweite noch einmal.
  GTA betrifft es nicht. Anfang: `SteamLicenceFiles`, `SteamLicenceTest`.
- **Leistungsanzeige unter der Overlay-Karte (Overlay):** zwei ungetestete Wege – `MTL_HUD_ALIGNMENT=topleft` (ab dem
  nächsten Spielstart, nur wo Nightforge die Umgebung setzt) oder die Karte rechts senkrecht mittig (weicht vom Board ab).
  Empfehlung der Session: lassen, solange das Spiel bei offenem Overlay steht.
- **Audit:** Entscheidung N2 (Pad ohne Touchpad erreicht ein kleines Fenster über dem Spiel nur mit der Maus), N1 offen,
  vier Live-Tests – alles im Nachtrag von `docs/AUDIT-0.3.3.md`.
- **Leerlauf-Ruhe, Vorhang-Fix, Overlay-Größen, Shader-Kurztest:** nur noch Live-Prüfungen mit dem Nutzer (Abendliste
  W1–W2, R1, R6/T3, S1–S3; Leerlauf-Punkte weiter unten in dieser Datei).

Abgegeben am 14.11.: Schritt C des Startrezepts (Diagnose-Start, mit dem Text der Fehlerfenster als erster Form von D)
an eine eigene Session, Zweig von `claude/start-logik-033`. Schritt E wartet darauf (gleiche Startschleife).

**Läuft-Liste (Idee des Nutzers, 14.11.):** eine Liste der Spiele, die eindeutig starten und laufen, mit Messwerten,
als Referenz für Community und Landingpage. Ebenfalls an eine eigene Session abgegeben (Definition, Generator aus
Evidenz und Spieletest-Berichten, Messwerte im Spieletest; `site/` bleibt bei der Landingpage-Session, Design zuerst).
Danach: ein Messabend mit dem Nutzer (Spieletest mit `gameTest.playSeconds` 200 über die geladenen Spiele).
Zweck (der Nutzer, 14.11.): Spiele, die er nicht braucht, will er erst deinstallieren, wenn ein 100%iger Start gesehen
ist und ein FPS-Wert in der Benchmark-Liste steht; die Werte sollen offen auf die Landingpage (mit ihren Bedingungen,
„hält 60 FPS“ getrennt von Messungen ohne Limit). FPS misst heute nur der DXMT-Weg. (Stand 8.12.: Auch der eigene
Vulkan-Layer schreibt Raten, `FramePacing.swift:6`; D3DMetal und WineD3D nur mit dem Testschalter `gameTest.measurePlay`.)

**Erlebnis-Audit (der Nutzer, 14.11.):** eine Session sucht Fehler in Oberfläche und Logik entlang der Wege des Spielers,
belegt sie mit Tests, behebt die klaren und listet den Rest in `docs/AUDIT-ERLEBNIS-0.3.3.md`. Die Dateien der beiden
anderen Sessions fasst sie nicht an, Fehler dort beschreibt sie nur.

**Eingespielt 14.11., 15:40 (`ed9b785`), mit OK des Nutzers:** Die drei Zweige (Diagnose-Start, Läuft-Liste,
Erlebnis-Audit) stecken im Testzweig (`claude/staging-033` = `claude/start-logik-033`). Kette grün: 118 Testreihen,
264 pytest, Signatur in Ordnung. Live noch nicht gesehen: Schritt C/D (Prüfschritte in der Übergabe der Session,
Testschalter `closerLook`), die sechs Korrekturen des Erlebnis-Audits, das HUD-Protokoll auf D3DMetal, MoltenVK und
WineD3D. Der Reihe nach, weil dieselben Dateien: Läuft-Liste (HUD-Protokoll im Spieletest, `started` mit Version und
Engine-Teilen), dann Erlebnis-Audit E4 und E8, dann Schritt E.

- **Eine Testreihe schreibt ins echte Protokoll (gefunden 14.11.):** `tests/SteamSwitchTest/main.swift:438` ruft
  `Engine.startSteam(…, ["-silent"])` bei zurückgehaltenem Windows-Steam; `GameLog.note` schreibt dabei die Zeile
  „Steam switch: the Windows Steam waits, Steam for Mac has the account, at …“ ins echte `Logs/wine.log`
  (`Engine.supportDir` folgt `HOME` nicht). Gesehen um 15:38:40, als kein Nightforge lief. Harmlos (eine Zeile je Lauf,
  kein Start), aber sie sieht aus wie von Nightforge. Anfang: nur `Engine.holdsBack` prüfen oder der Reihe ein eigenes
  Zuhause geben. Am 14.11. um 15:59:30 stand sie mitten in einem echten Start. Abgegeben an die Erlebnis-Audit-Session.

**Live-Prüfung von Schritt C/D am 14.11. (Testbuild `ed9b785`, Testschalter `closerLook`, Starts über den Spieletest):**

- **Gesehen, Steam-Spiel (Batman, WineD3D):** Steam startet genau einmal neu (15:47:09 Hintergrund, 15:47:50 mit
  Kanälen), im Protokoll `pid:tid:trace:loaddll:…`, die Evidenz schreibt `started` mit `"closerLook":true`, das Spiel
  läuft mit den Kanälen normal (Bild, 190 s; sechs Signaturprüfungen, alle 0). Der Start samt Steam-Neustart ließ das
  Protokoll um 339 KB wachsen (4.423 Zeilen, davon 3.204 `+chain`).
- **Gesehen, Direktstart mit Fehlerfenster (Alan Wake von Hand auf D3DMetal, Epic):** Kanäle im Protokoll, kein
  Steam-Neustart. `+msgbox` druckt wie aus der Quelle geschlossen:
  `0308:030c:trace:msgbox:MSGBOX_OnInit L"Alan Wake could not initialize your 3D graphics card. … Technical: DEVICE_CREATE_ERROR - Not available"`.
  Die Diagnose nennt `direct3d9 … → start on wined3d`; `loads-direct3d9` schweigt dann mit Absicht, der Fenstertext
  wird nicht gesagt (er zählt nur als Wort des Spiels, wenn sonst nichts erklärt). Das Protokoll des Starts liegt im
  Notizordner des Koordinators (`closer-look/live-2026-11-14-alanwake-d3dmetal.log`), als Vorlage für eine Testdatei.
- **Gesehen, ohne Schalter:** Steam startet ohne Kanäle.
- **Nicht gesehen:** der echte Ablauf ohne Schalter (unerklärter Fehlstart, danach „nothing explains why it ended“ und
  ein Start mit Kanälen, `closerLook.<Spiel>` in den Defaults); `untrusted-root` und `signature` an einem echten Fall.
- Alan Wakes Einstellungen und Startgedächtnis sind aus der Sicherung zurück; ein von Hand gewählter Weg schreibt
  keine Evidenz, also blieb dort nichts vom Test.

Funde dabei:

- **Beenden scheitert bei offenem Blatt.** Kurz nach dem Ende eines Spieletests: „Quit by an Apple Event from
  osascript didn't go through: a sheet is still open (SheetPresentationWindow)“ (15:55:00 nach Batman; nach Alan
  Wakes Fehlstart 16:01:16 und 16:01:28, der dritte Versuch schrieb nur „Quit by …“, der vierte ging durch).
  Nightforge bleibt danach einfach stehen. Offen: welches Blatt, und ob es den Spieler mit Cmd+Q genauso trifft.
  Anfang: `Quit.swift` (`Quit.now`, `closeModelSheets`). Abgegeben an die Erlebnis-Audit-Session.
- **Ein Fehlerfenster zählt als Wahl des Spielers.** Alan Wakes Meldung stand unter dem Vorhang („it asks
  something“), das Spiel endete an ihr, und der Start wertete das als „ended right at a question of its own, answered
  by the player“ – kein Fehlstart, kein nächster Weg (hier ohnehin keiner, der Weg war von Hand gewählt). Gedacht war
  das für Unitys Startfenster (The Forest). Mit `+msgbox` ließe sich ein Meldungsfenster mit Fehlertext von einer
  Frage unterscheiden; dazu müsste der Kanal aber bei jedem Start mitlaufen, nicht erst beim genaueren Blick. Für
  Schritt E. Anfang: `LaunchHealth.endedAtOwnQuestion`, `LibraryModel.swift` um Zeile 1620 und 3509.

**Nachzug der Läuft-Liste eingespielt (14.11., 18:41, `548a4eb`, mit OK des Nutzers):** Kette des Koordinators grün
(118 Testreihen, 267 pytest), Signatur in Ordnung. Erlebnis-Audit baut darauf E4, E8, das Beenden und die Testreihe.
Entscheidung des Nutzers (14.11.): Ein Spiel mit sauberem Start und sauberem FPS-Wert bleibt abgehakt, auch wenn
später ein neuer Testbuild kommt; der Build steht am Wert. Die Läuft-Liste-Session baut die Regel um.

**Probelauf des HUD-Protokolls (14.11., 18:43–18:56, Testbuild `548a4eb`, Bericht `GameTests/2026-11-14-1843`):**
drei Spiele, alle mit Bild und FPS-Wert. The Forest (DXVK) Ø 60 / tiefste Periode 55, ABZU (DXMT) Ø 58 / 52,
Control (D3DMetal) Ø 109 / 30. Damit live gesehen: `metal-HUD:`-Zeilen unter Wine auf DXVK/MoltenVK und auf D3DMetal
(600 Zeilen in drei Spielen), die Zeile „Frame limit of …“ je Start, Steam startet für das erste Steam-Spiel einmal
neu und nach dem Lauf zurück, `started` trägt `nightforge`, `built`, `parts`, `name`, das 1-%-Tief steht im Bericht.
Die Werte zählen nicht: Der Mac lief auf Akku, und nebenbei liefen Tests der Sessions. Nicht gesehen: die Anzeige
bei Deckkraft 0 (die Leistungsanzeige des Nutzers ist an).

- **D3DMetal hält das Limit nicht (Control, gefunden im Probelauf):** „Frame limit of Control: 60 FPS at 120 Hz“,
  `D3DM_MAX_FPS` war gesetzt, gemessen sind Ø 109 FPS mit Frames im 8,33-ms-Takt. Erste Messung auf D3DMetal
  überhaupt; der alte Punkt „prüfen, ob die Bildratengrenze auch für D3DMetal-Spiele greift“ hat damit eine Zahl.
  Offen: gilt es nur für den Direktstart (Epic) oder auch über Steam, nur für Control (DX12) oder für alle? Anfang:
  `Engine.swift` (`D3DM_MAX_FPS` in `prepareLaunchEnvironment` und `directLaunchEnvironment`), Gegenprobe mit dem
  Wukong-Benchmark über Steam.
- **Ohne FPS-Wert bleiben** die Spiele auf WineD3D (Batman, Alan Wake, Dishonored, Mafia II, Left 4 Dead 2) und die
  Mac-Fassungen (Dying Light, Tomb Raider, Asphalt Legends, Valheim, Drawful 2): zehn der 23 geladenen Spiele. Für
  die Abhakliste braucht es dort einen eigenen Messweg oder eine Entscheidung des Nutzers.
- **Messabend:** am Netzteil, ohne laufende Sessions (Last), Befehle in `docs/LAEUFT-LISTE.md` Abschnitt 6.

**Messlauf fertig, 14.11., 19:41–21:02 (Testbuild `c453e40`, Bericht `GameTests/2026-11-14-1941`):** die ganze
Zeit am Netzteil, Last zu Beginn 4,6 bei 10 Kernen, keine Session arbeitete. 19 gestartet, 18 mit Bild, 1 „hängt“
(Overwatch), 1 abgebrochen (REANIMAL), 4 ausgelassen. Danach die Schalter weg, Nightforge normal neu gestartet
(21:03). Listen neu erzeugt: **14 fertig (417,2 GB), 8 offen, 1 von Hand.**

- **Fertig:** Guardians of the Galaxy, Hogwarts Legacy, Just Cause 4, It Takes Two, Control, MGS V, Dishonored,
  Left 4 Dead 2, Alan Wake, Frostpunk, Batman: Arkham Asylum, Mafia II, Wukong Benchmark, The Forest.
- **Offen:** Overwatch (Start), REANIMAL (Steams Lizenz ist noch offen: die nimmt nur der Spieler an), ABZU
  (zweiter Anlauf nötig), OxyRail und Drawful 2 (ein Update stünde an), Tomb Raider, Asphalt Legends, Valheim
  (Start gesehen, Mac-Fassung ohne FPS). Von Hand: Dying Light (erster Start der anderen Fassung), Hearthstone.
- **Gesehen: Wines fps-Kanal liefert.** 1285 Zeilen, zwei Arten:
  `06e4:0030:trace:fps:wined3d_cs_exec_present 0A8D1530 @ approx 49.97fps` und
  `06e4:0030:trace:fps:wglSwapBuffers @ approx 23.76fps, total 23.64fps`. Alle fünf WineD3D-Spiele haben Werte
  (Batman Ø 48, Alan Wake Ø 210, Dishonored Ø 105, Mafia II Ø 120, Left 4 Dead 2 Ø 24).
- **Gesehen: das Beenden geht nach E12 jedes Mal beim ersten Anlauf durch** (viermal an diesem Abend).

Befunde aus dem Lauf:

- [x] (erledigt: D3DMetalPace seit 0.3.5, 60961da6; die Messung der übrigen Spiele steht in LIVETEST-0.4 F2, geprüft 20.12.) **D3DMetal hält das Frame-Limit nicht, in vier Spielen.** (**Gebaut seit 0.3.5**, Stand 8.12.: `wrapper/d3dmetal-pace.m` in
  `hide-steam-dock.dylib` und `D3DMetalPace.swift`. Im Protokoll vom 29.11. (M5 Pro, Wukong Benchmark Tool, D3DMetal 3.0,
  Limit 60 an 120 Hz) lagen 98,3 % von 2074 Frame-Abständen bei 16,67 ms: Dort hält die Sperre
  (`docs/recherche/leistung-audit-2026-12.md`, 2.1). Offen sind die drei anderen Spiele und D3DMetal 4; das steht in
  `docs/LIVETEST-0.3.7.md` (Wukong-Läufe) und in `docs/LIVETEST-0.4.md`, C1.) Limit 60 aufgezeichnet, gemessen Wukong Ø 201,
  Control Ø 113, Hogwarts Ø 102, It Takes Two Ø 74 (üblicher Frame bei Control 8 ms = 120 Hz). **Ursache
  gefunden: Apples D3DMetal in winecx 4.7.3 kennt `D3DM_MAX_FPS` gar nicht.** `strings` auf
  `lib/external/D3DMetal.framework/Versions/A/D3DMetal` zeigt 27 `D3DM_`-Schalter (darunter
  `D3DM_ENABLE_METALFX`, `D3DM_SUPPORT_DXR`), keinen für die Bildrate; einzig `setDisplaySyncEnabled:`. Das Limit
  hat auf D3DMetal mit diesem Stand also nie gegriffen, die Zeile „Frame limit of …: 60 FPS“ und der Kommentar in
  `Engine.prepareLaunchEnvironment` („Apple's readme“) stimmen dafür nicht. DXMT und DXVK halten es (MGS V 60,
  Frostpunk 60, The Forest 60). Der Nutzer mag gerade die Sperre auf 60. An die Läuft-Liste-Session gegeben
  (Wege suchen, wie sich D3DMetal begrenzen lässt; erst ein Vorschlag, kein Bau).
- [x] **Die Listen sagen dazu „hält das Limit: Ø 201“.** (Behoben 14.11., `ce7647c`, im Testzweig `4c8c392`: Feld
  `limitState`, D3DMetal-Zahlen gelten als frei, „Limit greift nicht“ über 105 % des Limits.) Gemeint ist „erreicht es“, es liest sich aber, als
  griffe die Sperre. Über dem Limit muss es „Limit greift nicht“ heißen, bevor die Landingpage die Daten nimmt.
- [x] **Fehlerfenster, genauerer Blick und Wurzel-Frage live gelungen (15.11., 15:54–15:56, Testbuild `306c29f`,
  MGS V mit `testRootQuestion`):** D3DMetal, Fenster „Failed to load SteamAPI“, OK → „the window it ended at was no
  question – a window of its own that isn't one of Windows' message boxes … : a failed start“ → „nothing explains why it
  ended – the next start carries Wine's debug channels“ (Steam einmal neu) → DXMT, Fenster, OK → Diagnose
  „untrusted-root: steam_api64.dll's signature (Valve) leads to the root VeriSign … G5“ → die Frage auf dem Vorhang →
  der Nutzer trug ein → Start auf DXMT → Bild. Damit sind E5 (Fenster als Fehlstart), E6 (genauerer Blick, Wurzel-Frage)
  und Vorhang B live belegt. Auf dem Vorhang bei MGS V weiter die alte Zeile „The game is asking something …“, weil
  das Fenster keinen lesbaren Text hat.
- [x] (erledigt: live gelungen am 15.11. 15:54 (Eintrag darüber), 389cb19, geprüft 20.12.) **Wurzel-Frage mit MGS V live nicht gelungen (15.11., 12:18, `testRootQuestion`):** Die Box kam, Nightforge
  las sie als Frage des Spiels („it asks something“) und beendete den Start als Wahl des Spielers, obwohl die Diagnose
  „hung → the next way“ sagte. Keine `trace:msgbox`-Zeile im Protokoll (aber `+pid,+loaddll` liefen); auch am 11.11.
  stand keine. Ob `+msgbox` fehlt oder MGS Vs Box keine user32-MessageBox ist, klärt die Diagnose-Session. Alles
  zurückgestellt; VeriSign kommt mit dem nächsten Spielstart wieder in den Prefix.

**Vorhang B live gesehen (15.11., 12:09, Testbuild `c2da535`, ABZU über „Spielen“, `testFinding=nvidia-interface`,
erster Start nach 3 s beendet):** „Diagnosis for ABZU: nvidia-interface: set by the engine test's switch …“, dann
„ABZU starts once more on the same way: nvidia-interface“, zweiter Start mit Bild; Evidenz `started` → `failed` →
`started` (Rezept `nvapi64`/`nvngx` leer, `steps` nvidia-interface) → `worked`; gelernt `learned.dllsOff` =
nvapi64, nvngx. Der Nutzer: „sah gut aus man sieht die neue Anzeige nur kurz aber passt“. Damit sind E2/E3 (eine
Entscheidung, DLL-Abhilfe) und Vorhang B live belegt. Nebenwirkung: Mit gelöschter Leiter wählte der Startplan
D3DMetal („2 games of its sort (unreal4) run on it“) statt DXMT; ABZU ist danach aus der Sicherung von 00:36
zurückgestellt, die vier Testzeilen der Evidenz liegen im Notizordner.
- Fehler des Koordinators: Das Testskript gab mit `pgrep -fl` die Befehlszeile von ABZU aus, darin Epics
  Einmal-Anmeldecode. Aus der Ausgabe entfernt, nirgends weitergegeben; die Skripte geben keine Befehlszeilen mehr aus.

**Vorhang B, Fehlerfenster, Wurzel-Frage im Testzweig (15.11., Zusammenführung `5c428ac`):** Kette grün, 121
Testreihen, 281 pytest. Nicht eingespielt, live nichts gesehen; Anleitung `closer-look/live-pruefung-schritt-e.md`.
- [x] Die Release-Prüfung im Release-Ablauf sucht nur `gameTest.measurePlay`. Die Schalter `testFinding` (11 Byte,
  steht in einem optimierten Build nicht als Text) und `testRootQuestion` gehören mit hinein; `testFinding` dafür
  auf einen Namen über 15 Byte umstellen. (Erledigt 15.11. auf `claude/diagnose-start-033-92f729`: der Schalter heißt
  `gameTest.testFinding`, der Schritt „No test switches in a release“ prüft alle drei Schlüssel.)

- [ ] (später) **Overwatch: DXMT gibt geparste Shader frei (`d3d11.releaseShaderIR`, 28.11., Zweig `claude/overwatch-dxmt-04`).**
  Der Patch ließ sich im 32-Bit-Teil nicht übersetzen, der nächste Paketbau wäre daran gescheitert; behoben 23.12. (4b6e8eac).
  Patch `engine/patches/dxmt-0.80-release-shader-ir.patch` nach NerRobDogs Fork (dort 13 GB → 3,9 GB, Killcam 22–28 →
  59,9 fps), auf v0.80 + `prepare-shaders` portiert. Er ist aus, solange `dxmt.conf` ihn nicht anfordert, Nightforge setzt ihn nur für
  `overwatch.exe`, und `defaults write … dxmtReleaseShaderIR -bool true` setzt ihn für jedes Spiel. **Offen:** (a) lokaler
  DXMT-Bau (die Metal Toolchain fehlt auf dem M5 Pro, `xcodebuild -runFirstLaunch` braucht sudo), (b) zuerst OxyRail
  mit dem Schalter, gemessen nur über das Protokoll (`release-ir:`-Zeilen) und measurePlay, (c) erst dann Overwatch, von außen
  gemessen, (d) Ausliefern nur mit Thomas' Ja (Merge löst das Graphics-Release aus).
  Geprüft 28.11. abends: alle sieben `dxmt-*.patch` gehen der Reihe nach auf den Pin v0.80 (589adb7), die zwei geänderten
  Dateien kompilieren mit mingw-g++ (`-fsyntax-only`), `handle()` wird nur in den Übersetzungsaufgaben gelesen. Ein
  Graphics-Lauf auf dem Zweig braucht einen Push (nur mit OK), lokal fehlen Metal Toolchain und meson 1.10.0.
- [x] (erledigt: a759361 und 8aa955a, Hinweis auf dem Vorhang gebaut; der Menüwortlaut steht beim Punkt „Overwatchs deutschen Menüwortlaut“, geprüft 20.12.) **Overwatch mit „Randloses Fenster“ im Spiel (vom Nutzer eingestellt, 15.11., 15:36–15:45, Testbuild `306c29f`,
  `overwatch-5/`): 3 von 3 mit Bild** (68, 82, 98 s), kein „Setting display mode“, keine Abschirmung („Displays at
  the start of Overwatch®: no shield, display 1 1512×982 at 120 Hz“), Limit 40 gehalten (40 / 39). Vorher mit
  exklusivem Vollbild etwa jeder zweite Start ohne Bild. Damit ist die Ursache bestätigt: der Wechsel auf 60 Hz mit
  der Übernahme des Bildschirms. **Offen:** Ein neuer Spieler weiß das nicht, und Nightforge ändert bei Overwatch
  keine Datei (eigener Cheat-Schutz). Wege: (a) ein Hinweis auf dem Vorhang, wenn genau dieser Fall eintritt
  (Fenster ausgeblendet unter übernommenem Bildschirm): „Stell im Spiel Randloses Fenster ein“; (b) Nightforge stellt
  den Bildschirm vor dem Start auf den Modus, den das Spiel will (60 Hz). **Entschieden vom Nutzer (15.11.):
  „Hinweis auf dem Vorhang“.** Board „Vollbild verdeckt das Spiel“ (https://claude.ai/artifact/AKjxeNvdNbzo3HYjEStb7F):
  **der Nutzer wählte B** („B, wie empfohlen“, 15.11.): zwei Schritte (⌘⇥ zu Nightforge und zurück; Randloses Fenster),
  leise Zeile für nur Controller mit „Neu starten“, Profilfeld `fullscreenHint`. C (Nightforge schickt ⌘-Tab selbst,
  braucht Bedienungshilfen) später. Bau bei der Diagnose-Session.
  Erkennen gebaut (`a759361`, `claude/diagnose-start-033-92f729`): die Abschirmung gehört dem Spiel, sein großes
  Fenster ist nicht auf dem Schirm, nach zwei Versuchen, es zurückzuholen, und 10 s so. Quellen des Boards
  `docs/entwuerfe/vollbild/`. Mit dem Controller gibt es heute keinen Weg ins Spiel, nur einen neuen Start.
  **Bau von B angehalten (15.11.):** Der Nutzer will den Vorhang schlicht halten. Seine Regel: eine Zeile, höchstens
  ein kurzer Satz; mehr nur, wenn der Spieler handeln muss, dann mit Knopf; alles andere ins Protokoll. Von B ist
  nichts im Code. Bestandsaufnahme aller Vorhang-Zustände, heute und nach der Regel:
  https://claude.ai/artifact/SMv7bMwpPLTukHK4UwqexA, Quellen `docs/entwuerfe/vorhang-regel/`. **Der Nutzer: „Ja, so
  umbauen“ (15.11.).** Gebaut auf `claude/diagnose-start-033-92f729`, `2ef082a` … `eea064a`: Vorhang B eine Zeile;
  Zusammenlegen; Kürzungen; Knöpfe statt Satz bei „Das Spiel fragt etwas“; Vollbild-Hinweis mit Pad-Knopf „Neu
  starten“ und Profilfeld `fullscreenHint` (Overwatch); L3+R3-Tipp nur beim ersten Start. Live-Anleitung
  `closer-look/live-pruefung-regel.md`. Live nichts gesehen.
- [ ] (ansehen) **Vorhang nach der Regel live prüfen:** (a) Ein einziges ⌘⇥ reicht beim Vollbild-Hinweis (die Vorhang-Wache gibt dem
  Spiel die Front selbst zurück) – ungeprüft; (b) „Neu starten“ mit A über die Pad-Zeile, A kommt dabei auch im Spiel
  an – ungeprüft; (c) **Overwatchs deutschen Menüwortlaut im Spiel nachsehen**: „Optionen › Video › Randloses Fenster“
  ist ein Arbeitswort (`profiles/mac.json`, `fullscreenHint.de`). Die Profilliste trägt das Feld mit neuem Stempel und
  wird beim Release signiert.
- [x] (erledigt: die Umbauten sind heraus, ersetzt durch den Hinweis 8aa955a, geprüft 20.12.) **Overwatch: Zurückholen durch Ausblenden live gescheitert (15.11., 12:43–13:21, Builds `3254e96` und
  `19d7879`, Verläufe `overwatch-3/`, `overwatch-4/`):** Erst eine Zehntelsekunde, dann bis zu zwei Sekunden
  ausgeblendet: „the game was hidden, kept the front, the screen still captured, shown again“ – macOS lässt einem
  Spiel, das den Bildschirm übernommen hat, die Front, auch ausgeblendet; Wine gibt den Bildschirm nicht frei, das
  Fenster kommt nicht. Beide Umbauten sind wieder heraus. Das Umschalten des Nutzers wirkte, weil Wines eigenes ⌘-Tab
  (`handleCommandTab`) zuerst den Bildschirm freigibt; ein ⌘-Tab an das Spiel zu senden bräuchte „Bedienungshilfen“.
  **Was bleibt:** (a) In Overwatch selbst „Randloses Fenster“ oder 120 Hz einstellen (macht der Spieler; dann kein
  Moduswechsel, keine Übernahme) – zu prüfen; (b) Nightforge stellt den Bildschirm vor dem Start auf 60 Hz, dann ist
  der Modus schon da und Wine übernimmt nichts (`setMode`: „Already there!“), deckt sich mit Weg B fürs D3DMetal-Limit;
  Entscheidung des Nutzers. Zwei Läufe gingen verloren, weil der Bildschirm gesperrt war („the screen is locked“).
- [x] (erledigt: überholt durch den Befund vom 15.11. 15:36 (Randloses Fenster), a759361, geprüft 20.12.) **Overwatch, zweite Runde mit Position und Space (15.11., 12:23–12:34, Testbuild `c2da535`, Verläufe im
  Notizordner `overwatch-2/`):** Lauf 1 und 2 ohne Bild, Lauf 3 mit Bild. **Das Spielfenster bleibt auf Space 1, ist
  aber ausgeblendet** (1516×891 „off sp1“, dann shield+2 „off sp1“) – es wandert nicht auf einen anderen Space. Im
  guten Lauf ist es einmal kurz „off“ und kommt sofort wieder „on“; im schlechten kommt es nicht wieder. In Lauf 1
  schaltete der Nutzer selbst auf Overwatch um (er hörte den Ton, der Vorhang blieb vorn): Danach war das Fenster
  sofort „on“ über der Abschirmung, das Spiel lief. Die Spiel-App war beim Ausblenden vorn. Ob macOS die App als
  „hidden“ führte, ist nur im guten Lauf 3 mitgeschrieben (nein).
  **Vorschlag:** Nightforges Zurückholen (`handFocus(again:)`, `LibraryModel.swift`) scheitert unter dem übernommenen
  Bildschirm, weil es zuerst selbst nach vorn will. Stattdessen nachmachen, was das Umschalten des Nutzers tat: die
  Spiel-App kurz ausblenden (`NSRunningApplication.hide()`, wie Wines eigenes ⌘-Tab in `handleCommandTab`), dann
  einblenden und aktivieren – Wine zeigt seine Fenster wieder, wenn die App aktiv wird. Ungeprüft.
- [x] (erledigt: überholt durch den Befund vom 15.11. 15:36 (Randloses Fenster), a759361, geprüft 20.12.) **Overwatch live mit Fensterblick (15.11., 11:44–11:55, Testbuild `99405ee`, dreimal über den Spieletest,
  `scratchpad/fensterblick` alle 200 ms, Verläufe im Notizordner `overwatch/`):** Lauf 1 Bild nach 66 s, Läufe 2 und
  3 „hängt ohne Bild“ (DXMT zählte 48 FPS). **Kein `sample` genommen** – die Regel `ownAntiCheat` greift live.
  Der Unterschied liegt Sekunden vor dem Umschalten auf 60 Hz: Das Spielfenster wechselt beim Start mehrmals die
  Größe. Im guten Lauf bleibt es dabei auf dem Schirm (1516×924, 1516×853, 1516×821 „on“), dann L27, dann über der
  Abschirmung (shield+2 „on“). **In beiden schlechten Läufen geht es bei der Größe 1516×891 vom Schirm („off“)** und
  bleibt dort, auch auf shield+2; macOS zeigt nur die Abschirmung. „Off“ heißt ausgeblendet oder auf einem anderen
  Space. Nächster Schritt: Position und Space des Fensters mitschreiben (CGS, nur lesen), um das zu unterscheiden.
  Der Vorhang lag in allen drei Läufen gleich (shield+3), er ist nicht der Unterschied.
- [x] (erledigt: überholt durch den Befund vom 15.11. 15:36 (Randloses Fenster), a759361, geprüft 20.12.) **Overwatch ohne sichtbares Fenster, aus den Protokollen untersucht (15.11., Koordinator; nichts gestartet,
  kein sample):** Das tritt bei **3 von 6 Starts** seit dem 8.11. auf (8.11. 14:53, 10.11. 00:02, 14.11. 20:10;
  gut: 8.11. zweimal, 10.11. 00:49). Overwatch stellt beim Start den Bildschirm von 120 auf **60 Hz** um
  („Setting display mode: 1512x982@60“, exklusiver Vollbildmodus). Dafür übernimmt Wines Mac-Treiber den Bildschirm
  (`CGCaptureAllDisplays` in `-[WineApplicationController setMode:forDisplay:]`, `dlls/winemac.drv/cocoa_app.m`),
  macOS legt die schwarze Abschirmung (L2147483628) darüber, und Wine hebt die Spielfenster darüber (L2147483630).
  **Bei den guten Starts liegt das Spielfenster danach über der Abschirmung; bei den schlechten ist es schon kurz vor
  dem Umschalten versteckt** („windows 6 hidden, picture elsewhere“) und kommt nicht wieder: Auf dem Schirm ist nur
  die Abschirmung, das Spiel zeichnet unsichtbar (DXMT zählt 50 FPS). Nightforges Zurückholen scheitert, weil es
  unter einem übernommenen Bildschirm die Front nicht bekommt. Der Vorhang ist nicht die Ursache. Ungeklärt, warum
  das Fenster versteckt bleibt. Nächster Schritt: Live-Start mit einem Blick auf die Fensterliste alle 200 ms um
  das Umschalten (ohne sample, ohne winedbg). Mögliche Abhilfen, ungeprüft: Overwatch im Spiel auf „Randloses
  Fenster“ stellen (macht der Spieler im Spielmenü, Nightforge ändert keine Datei des Spiels); Nightforges
  Zurückholen für den übernommenen Bildschirm anders lösen.
- [x] (erledigt: überholt durch den Befund vom 15.11. 15:36 (Randloses Fenster), a759361, geprüft 20.12.) **Overwatch: der Spieletest sagt „hängt ohne Bild“, das Spiel zeichnete aber** (DXMT-Protokoll Ø 49 über
  170 s, Limit 40). Vorhang: erst „picture here“ (1512×853 L0), dann das Fenster auf der Abschirmungsebene
  (L2147483628) und „picture elsewhere“; „its window isn't on the screen: fetching it back (1)/(2)“, beide Male
  „Nightforge didn't get the front to hand it over“, dann das Overlay „startet nicht?“. Am 7.11. lief es. Ob auf
  dem Bildschirm ein Bild war, hat niemand gesehen. Zu klären: Vorhang oder Spiel.
- [x] (erledigt: 80a236b, ownAntiCheat: kein sample bei Cheat-Schutz, geprüft 20.12.) **Der Spieletest nahm dabei ein `sample` von Overwatch** (steam.2357570.sample.txt). Overwatch bringt einen
  eigenen Cheat-Schutz mit; für solche Spiele gilt sonst „kein sample“. Frage an den Nutzer: der Spieletest lässt
  das `sample` bei Online-Spielen mit Cheat-Schutz weg (Feld im Profil).
- [x] **Left 4 Dead 2: 122 von 123 Werten zwischen 22 und 26 FPS, drei Minuten lang.** (Geklärt 14.11. von der
  Läuft-Liste-Session: Das Messfenster war der Vorspann, `valve.bik` 13 s und `l4d2_intro.bik` 174 s mit 23,98
  Bildern je Sekunde. Die Liste markiert so einen Wert jetzt als „starr, kein Leistungswert“; er zählt nicht.
  Offen: ein Lauf, der am Vorspann vorbeikommt.) Das sieht nach einem Film
  oder einer Begrenzung aus, nicht nach der Leistung des Spiels; der Bericht meldet „wenig FPS“. Ungeprüft. Der
  Wert taugt nicht für die Landingpage.
- [x] (erledigt: 15.11. 21:03: 21 von 21 ohne zweiten Anlauf, 389cb19, geprüft 20.12.) **ABZU endete beim ersten Anlauf nach Sekunden ohne Fenster, der zweite auf demselben Weg zeigte nach 11 s
  ein Bild.** Die Liste zählt das als „brauchte mehrere Wege“. Im Probelauf um 18:43 kam es beim ersten Anlauf.
  Für Schritt E (derselbe Weg noch einmal) ein echter Fall.
- [x] (erledigt: curtainLongStart sagt den langen ersten Start vorher (claude/smarter-start-p5-04), geprüft 20.12.) **Batman: 156 s bis zum Bild**, davor zwei Fenster des Spiels mit einer Frage (492×506, dann 541×480), der
  erste Prozess endete, ein zweiter kam. Zählt als sauberer Start. Für den Spieler sind das zweieinhalb Minuten
  Vorhang.
- Die Werte sind die ersten drei Minuten (Vorspann, Menü, erste Sekunden), keine feste Szene: steht im Bericht.

**Laufwerk wiedererkennen, Teil A live geprüft (15.11., 11:21–11:22, Testbuild `3c4981c` in leerem HOME
`build/fh`, Disk-Image „NF Test“, nichts angeklickt; Skript `scratchpad/live-laufwerk.sh`):** bestanden.

- A1: Mafia II (GOG) stand **5 s nach dem Start** in `GOG/installed.json`, Ordner
  `/Volumes/NF Test/Nightforge Games/GOG Games/Mafia II/`, `build` 1, `language` de-DE, `platform` windows.
- A2: Epic abgemeldet, legendary nicht gerufen (`installed.json` fehlt). A3: Steam nicht eingerichtet, keine Liste.
- A4: Auf dem Image keine Datei geändert (Prüfsummen gleich). Die echte Anmeldung von Steam für Mac blieb unberührt.
- Der Testbuild zeigte gleich die Startseite („Alle 3 Spiele“), keine Einrichtung; ob Mafia II in der Bibliothek als
  installiert erscheint (A5), ist nicht angesehen. Bildschirmfoto im Notizordner `laufwerk/live-a-bildschirm.png`.
- Aufgeräumt: Image ausgeworfen, Testordner gelöscht, Nightforge wieder offen.
- Offen: Teil B (Steam, Steam für Mac, Epic wirklich zurückholen) – der Nutzer auf dem Mac mini.

**Liste für 0.3.3 (Vorschlag des Koordinators, 15.11. vormittags, dem Nutzer vorgelegt):**

Regel: Was schon im Testzweig liegt, geht mit, wenn es in einer Live-Runde vor dem Release besteht. Was dort
scheitert und sich nicht schnell beheben lässt, wird ausgeschaltet oder herausgenommen, nicht in 0.3.3 repariert.

- **Neu zu bauen für 0.3.3:** Vorhang B (vom Nutzer gewählt), Fehlerfenster des Spiels „einordnen“ und die Frage
  zur Wurzel auf dem Vorhang (beides „Ja, wie empfohlen“, 15.11.), E4 schneller (Rezept sofort übernehmen), ein
  versteckter Testschalter für E3 (nicht im Release). Bei der Diagnose-Session.
- **Im Testzweig, Live-Runde nötig:** Schritt E; Laufwerk wiedererkennen (erst mit nachgebautem Laufwerk, dann der
  Nutzer auf dem Mac mini); ruhiger Ladescreen (13 Punkte oben); Lizenz beim ersten Start; Download-Hinweise; Ruhe
  im Leerlauf; Steam nur bei Bedarf; Battle.net-Start; Einstellungen › Startseite; Anmelden am Sofa; kein `sample`
  bei Cheat-Schutz. Touchpad als Zeiger und Spieler 1/2 nur, wenn ihr Live-Test (DualSense, zwei Pads) besteht.
- **Fehler, die in 0.3.3 geklärt werden:** Overwatch zeichnet ohne sichtbares Fenster (lief am 7.11.); ABZU braucht
  zwei Anläufe (passt zu „Start repariert sich selbst“).
- **Nur für unsere Tests, im Release nicht vorhanden:** Messen beim Spielen (`gameTest.measurePlay`, seit `3c4981c`
  mit Release-Flagge und Prüfung im Release-Ablauf).
- **Auf 0.3.4:** Limit auf D3DMetal (Weg A); Bildschirmtastatur (Board fehlt); Create-Taste im Spiel; Klänge und
  TV-Stufe G2 (Boards fehlen); Konsolen-Modus; HUD im Spiel umschalten; Shader-Vorbereitung; Overlay-Variante B;
  Mac-Fassungen messen; FPS auf der Landingpage (erst nach Messungen beim Spielen).
- **Abschluss wie 0.3.2:** Audit- und Testrunde, Profilliste signieren (Nutzer), Zusammenführen auf `main` (OK des
  Nutzers), Release-Notizen, Bot-PRs #39–#41 entscheiden.

## Umzug der Entwicklung auf das MacBook Pro M5 Pro (vorbereitet 22.11.2026)

Der Nutzer: Das neue MacBook war für erste Tests auf einem frischen Mac gedacht; die Entwicklung zieht ganz dorthin um,
mit Signierung. Sessions der Claude-App ziehen nicht mit (kein dokumentierter Weg); auf dem neuen Mac beginnt eine neue
Koordinator-Session, die zuerst das Memory liest.

- [x] **Alle Zweige gesichert:** `nightforge-alle-zweige-2026-11-22.bundle` (17 MB, 223 Zweige, `git bundle verify` ok),
  darin auch, was nur lokal lag: `claude/staging-035` (diese Liste), `claude/steam-start-probe-035` (F4-Aufzeichnung),
  `claude/vibrant-meninsky-0f7097` (ARM64-Stand November), `claude/airplay-nvidia-shield-app-b56bc2` (Shield-App),
  `claude/dxmt-hud-toggle-033`, `claude/direct-probe`. Liegt im Koordinator-Ordner unter `build/handover/`.
- [x] **Repo am neuen Mac: der vorhandene Klon `~/Development/nightforge`** – erledigt 22.11. nachmittags: `main` per
  `pull --ff-only` auf 66fce01; 15 tote Worktree-Einträge mit Pfaden des alten Macs mit `git worktree prune` entfernt
  (sie ließen den Fetch scheitern: „refusing to fetch into branch … checked out at /Users/thomas/Downloads/Nachtschicht/…“);
  dann der Fetch unten: 7 Zweige neu, 1 vorgespult, keiner abgelehnt; alle 222 `claude/`- und `backup/`-Zweige gleich dem
  Bundle. Achtung: Das Bundle trägt ein veraltetes `refs/heads/main` (785c65d) – nie von dort holen.
  Arbeitszweig wieder als Worktree `build/staging-035`.
  Ursprünglicher Plan: (22.11.: `~/development` ist dort derselbe
  Ordner wie `~/Development` – Groß- und Kleinschreibung zählen nicht – und enthält andere Projekte; Nightforge liegt
  schon geklont darin, `main` ohne eigene Änderungen, 1079 Commits hinter GitHub). Aktualisieren statt neu klonen:
  `git -C ~/Development/nightforge pull`, dann die lokalen Zweige aus dem Bundle (ohne `+`: vorhandene, abweichende
  Zweige werden nicht überschrieben, sondern abgelehnt):
  `git -C ~/Development/nightforge fetch <bundle> 'refs/heads/claude/*:refs/heads/claude/*' 'refs/heads/backup/*:refs/heads/backup/*'`.
- [x] **Memory** – erledigt 22.11.: aus `nightforge-memory-2026-11-22.zip` nach
  `~/.claude/projects/-Users-thomas-Development-nightforge/memory/` (81 Dateien; der Ordner war leer, nichts beiseite gelegt).
  Ursprünglicher Plan (612 KB): Claude Code legt es nach dem Pfad des Repos ab, wie die App ihn sieht (jedes Zeichen außer
  Buchstaben und Ziffern wird zu `-`), vermutlich `~/.claude/projects/-Users-thomas-Development-nightforge/memory/`.
  Den Namen aus `pwd -P` im Repo bilden; liegt dort schon ein `memory/` (frühere Arbeit am alten Klon), erst beiseite
  legen. Vor dem Start der neuen Session entpacken. Pfade im Memory, die auf `~/Downloads/Nachtschicht` zeigen, gelten
  dort sinngemäß für `~/Development/nightforge`.
- [x] **Notizordner** (110 MB, `chain-033.sh`, `stackpeek/`, `env-probe/`, `hermes/`, `live-runde-033/`, Shader-Messung …):
  lag am alten Mac unter `~/Library/Application Support/Claude/side-session-notes/local_50379bcc-…/`. Erledigt 22.11.:
  beide Teile entpackt nach `~/Library/Application Support/Claude/side-session-notes/local_755bf7fe-d220-412c-ad3d-843646eb80ad/`
  (Kennung der neuen Koordinator-Session), Pfad im Memory eingetragen. Dazu `chain-035.sh` (Kette für diesen Mac;
  meldet pytest als übersprungen, solange `python@3.13` fehlt).
- [x] **Signierung (nur der Nutzer)** – erledigt 22.11. nachmittags: Zertifikat importiert (unten), Hauptschlüssel vom
  alten Mac per Zwischenablage in den Schlüsselbund (`security -i`, `-T ""`); geprüft vom Nutzer mit
  `security find-generic-password … -w | build/signing-tool/signing-tool which` → „main“. Plan war: Ed25519-Hauptschlüssel im Schlüsselbund „Anmeldung“ als Kennwort mit Dienst
  `nightforge-signing-key`, Account `main` (`scripts/signing-lib.sh`); Ersatzschlüssel im Passwort-Manager.
  Code-Signing-Zertifikat: `.p12` auf „Games“ (`Nightforge-Code-Signing.p12`, Passwort im Passwort-Manager), Import
  nach `docs/CODESIGNATUR.md` (`security import … -T /usr/bin/codesign`); `scripts/codesign-certificate.sha1` nennt
  `B60A2D36…`. Danach `security find-identity -p codesigning` und ein Probelauf von `scripts/check-signatures.sh`.
  Stand 22.11. nachmittags: **Zertifikat importiert** (Nutzer, `security import` von „Games“): `find-identity -p
  codesigning` zeigt B60A2D36… „Nightforge Code Signing“ (CSSMERR_TP_NOT_TRUSTED, wie erwartet), gleich
  `scripts/codesign-certificate.sha1`. `scripts/check-signatures.sh` grün (rc 0, alle drei Listen mit dem Hauptschlüssel).
  Hauptschlüssel: zuerst kein Schlüsselbund-Eintrag `nightforge-signing-key`/`main`; Weg: am alten Mac in den
  Passwort-Manager, hier mit `security -i` aus der Zwischenablage (wie `make-signing-keys.sh`). Beim ersten Bau mit dem
  Zertifikat fragt macOS, ob `codesign` den Schlüssel nutzen darf („Immer erlauben“, `docs/CODESIGNATUR.md`); bis dahin
  unbeaufsichtigt nur `NIGHTFORGE_AD_HOC=1 ./build.sh`.
- [x] **Werkzeuge** – erledigt 22.11. nachmittags: Homebrew (Nutzer), `python@3.13` 3.13.18, `gh` 2.105.0, `gh auth login`
  (Nutzer, HTTPS). pytest läuft aus einem venv neben dem Hauptklon: `build/pytest-venv` (Homebrews python3.13 + pytest 9.2).
  Der Installer trägt Homebrew in `/etc/paths.d/homebrew` ein: Jede neue Login-Shell findet `brew`, `python3.13` und
  `gh`, ein Eintrag in `~/.zprofile` ist nicht nötig.
  Ursprünglicher Plan: Command Line Tools (`xcode-select` bleibt auf `/Library/Developer/CommandLineTools`), Homebrew,
  `python@3.13` (für das DMG in `sign-release.sh`), `gh` mit `gh auth login`, `jq` (bringt macOS mit).
  Stand 22.11. nachmittags: da sind CLT 27.2 (`xcode-select -p` = CLT), Swift 6.4.2, git 2.54, jq 1.7.1, Rosetta;
  `Xcode.app` liegt in `/Applications` (bleibt ungenutzt, solange `xcode-select` auf CLT zeigt). Es fehlen Homebrew,
  `python@3.13` (mit pytest für die Kette), `gh`. `mingw-w64` ist nicht nötig: `build.sh` nimmt die geprüften
  Windows-Helfer aus `wrapper/`.
- [x] **Erster Probelauf dort:** `./build.sh`, `scripts/run-tests.sh -P 2`, pytest; dann ein Testbuild mit `--install`.
  22.11. nachmittags auf 814b69c (Code = main 66fce01 = 0.3.4): Bau grün in 2 min, 122 Reihen, 0 rot (3,5 min bei -P 2),
  pytest 286 bestanden – dieselben Zahlen wie zuletzt am alten Mac. Testbuild mit OK des Nutzers eingespielt
  (b2beac2, nur Dokumente seit der Kette; `build.sh --install` in 1:41 min): signiert mit B60A2D36
  („Nightforge Code Signing“, `codesign --verify --deep --strict` ok), Version 0.3.4, läuft aus `~/Applications`;
  das Release 0.3.4 in `/Applications` bleibt daneben liegen (gleiche Bundle-ID: Testbuild immer per Pfad öffnen).
- [x] (erledigt: 0.3.5 bis 0.3.7 sind hier gebaut und erschienen, geprüft 20.12.) **Dieser Mac** bleibt Rückfall, bis am neuen ein Release durchgelaufen ist.

## 0.3.5: Ladebildschirm und Wartephasen „wie eine Konsole“ (22.11.2026, Entscheidung des Nutzers)

Der Nutzer nach der Messrunde: „Mit der Optik sind wir wieder ein Stück weiter weg vom Konsolen-Feeling als
zuvor.“ Und um 18:34, als Teilschritt zu 0.4 „Wie eine Konsole“:

- [x] (erledigt: DockAutoHide, v0.3.5, geprüft 20.12.) **Dock im Spielmodus komplett unsichtbar**, nie zu sehen.
- [x] (erledigt: Lichtnaht, v0.3.5 (ad8d44c6), geprüft 20.12.) **Keine Technik- oder Fehlertexte in normalen Phasen** („hängen geblieben“ nur bei einem echten Hänger,
  „Hängt es?“ nicht in erklärenden Phasen; der Cloud-Text nur bei `sessionReplaced`).
- [x] (erledigt: Lichtnaht, v0.3.5 (ad8d44c6), geprüft 20.12.) **Immer sichtbare Bewegung, als schöne Animation** (Entscheidung 18:42, ersetzt den Fortschrittsbalken):
  „Bei einer Konsole will niemand wissen, was technisch passiert.“ Ruhig, im Nightforge-Stil, immer in Bewegung,
  auch beim Vorhang beim Beenden (am 22.11. stand er 1–2 min). Keine Phasentexte im Vordergrund, Technik nur ins
  Protokoll; Text nur, wenn der Spieler handeln muss.
- Vorgehen: erst ein Entwurf mit Vorher/Nachher-Bildern für den Nutzer (Abgleich mit `docs/AUDIT-LADESCREEN.md`,
  `docs/ENTWURF-WARTEZEIT-STARTSEITE.md`, `docs/ENTWURF-KONSOLE.md`), dann bauen. Bestellt bei Heinzel als Worker B
  (Zweig `claude/ladescreen-konsole-035`). Vorlage: die uncommitteten Phasentext-Änderungen eines abgebrochenen
  Workers in `.claude/worktrees/f5-steam-ohne-neustart`.

**Entscheidungen des Nutzers zu 0.4 „Wie eine Konsole“ (22.11., 18:42, über Heinzel):**
1. Controller-only ist hart: alles muss einwandfrei mit dem Pad gehen, auch Steams Abfragen.
2. Zielzeiten: keine Zahlen – „maximal verbessern, was geht“.
3. „Konsolenmodus“: eine Anfrage, sobald ein Controller erkannt wird; ersetzt die heutige Vollbild-Anfrage.
4. Ladeanzeige: schöne Animation, kein Fortschrittsbalken mit Technikschritten.
5. Overlay in 0.4.0, Klänge später in 0.4.x.

- [ ] (ansehen) **Spielstart-Zeit (zu 2., Zweig `claude/startzeit-04`, `docs/ENTWURF-STARTZEIT.md`):** Phasen der Starts vom
  22.11. Bester Fall 30 s: 6 s Nightforge vor der Übergabe, 0 s Steam, 24 s lädt das Spiel. Gebaut: kein Warten mehr
  auf Steams Controller-Abgleich, den dieses Steam nie macht (bis zu 20 s je Start kurz nach einem Steam-Start), und
  Zeitmarken „Start phases of …“ im Protokoll. Offen: die 6-s-Lücke mit den Zeitmarken messen (drei Starts heute
  Abend, Liste im Dokument), Vorhang nach dem ersten Bild (~2,5 s) als Wahl für den Nutzer, Befunde im Dokument.
- [ ] (später) **Steams Abfragen mit dem Pad.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): zuerst Probe B, Tasten im Windows-Steam per Wine, ohne
  die Erlaubnis für Bedienungshilfen; nach 0.4.0. Vorbereitet: 1157602 `--warten`/`--jetzt`, Lesart 5e88238e in `docs/probes/steam-pad-keys/README.md`; Bestand und Wege
  in `docs/ENTWURF-STEAM-PAD.md` (Zweig `claude/steam-dialoge-pad-04`). Heute nur der Pad-Zeiger, der ohne „Bedienungshilfen“ nicht klickt.
  Thomas am 25.12. selbst gefragt, weil „nur mit dem Controller“ seit dem 22.11. seine harte Vorgabe ist: „Ja, erst danach“. **Gezeigt am 27.12. 21:34:** Palworlds
  Lizenzfrage geht ohne Maus, mit dem Touchpad des Controllers und der einmal erteilten Erlaubnis. Ohne Touchpad (Xbox) sind es rechter Stick und R2, das ist bei einer Lizenz noch nicht gesehen.

- [ ] (später) **Nightforges eigene Bildschirme nur mit dem Pad.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): alles nach 0.4.0, also Pad-Tastatur
  für jedes Textfeld, Ordnerwahl ohne Dateifenster, Berichte per QR aufs Handy. Bestand in `docs/ENTWURF-PAD-ONLY.md` (Zweig `claude/pad-only-04`). Fast alles geht schon;
  `tests/test_pad_reach.py` hält es fest.

- [ ] (später) **Spielwechsel ohne Steam-Neustart.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): Weg 2, Steam vorab passend starten; kein Abfangen in
  steam.exe, wegen Anti-Cheat. Nach 0.4.0. `docs/ENTWURF-SPIELWECHSEL.md` (Zweig `claude/spielwechsel-04`): Ein Neustart kostet 27–40 s; Auslöser sind AVX,
  D3DMetal-Grenze/MetalFX, Anti-Cheat, Vulkan-Treiber, Startprogramm, Retina.
- [ ] (später) **Hängendes Spiel erkennen, Stufe 1 (0.4.0, 23.11.):** `docs/ENTWURF-HAENGER.md` (Zweig `claude/haenger-erkennen-04`).
  Regel `HangRule` (vorn, sichtbar, nicht angehalten, 30 s bzw. 90 s beim ersten Start ohne CPU, Lesen und Ton), Zeichen nur von
  außen (`proc_pid_rusage`, Core Audio, Fensterliste), hinter dem Testschalter `gameTest.hangWatch` nur eine Zeile in
  wine.log. Messen: Schalter an, spielen, „Hang watch:“ suchen. Danach Wahl des Angebots im Overlay (A/B/C).

**Aus derselben Runde, technisch:**
- [x] **Zwei Nightforge-Kopien mit gleicher Kennung** (erledigt 23.11.: `claude/library-session-035` nach Inhalt, dazu S2
  `claude/zwei-kopien-035` 1e23c1c – die Sitzung trägt ihre Kennung, siehe Audit-Liste unten) (Release in `/Applications`, Testbuild in `~/Applications`,
  beide „0.3.4“): Launchpad/Spotlight/Finder öffnen das Release, und das ersetzt `hide-steam-dock.dylib` im
  Datenordner durch seine alte. `librarySession` (nur Versionsnummer) merkt das nicht → Sitzung mit alter
  Bibliothek, F4-Timeout. Abhilfe: `librarySession` per Inhalt der Bibliothek (Worker A,
  `claude/library-session-035`, bestellt). Für die Testphase: Release aus `/Applications` nehmen (OK des Nutzers
  offen).
- [x] **F5 live bestätigt (22.11., 19:32–19:38, Stand dcf1183, Messung des Nutzers):** Beim zweiten Start kein
  Steam-Neustart, spürbar schneller. Der erste Start nach dem Öffnen war noch lang (Analyse bei Worker A, zusammen mit
  dem Steam-Ende-Punkt). Beim zweiten Beenden stand das Dock vor dem Ladebildschirm und das Beenden dauerte zu lange
  (gehört zum Lichtnaht-Bau, Worker B).
- [x] **Bau-Ausgaben in Spotlight und Launchpad** (erledigt: 7449c1b2, `build/Nightforge.noindex/`): Der Nutzer sieht drei Nightforge-Apps (Release „Test-Pause“ in
  `/Applications`, Testbuild in `~/Applications`, `build/staging-035/build/Nightforge.app`). Jede `build/Nightforge.app`
  in einem Worktree wird gefunden und bei LaunchServices angemeldet. Abhilfe: Bau-Ausgabe unsichtbar machen (Ordner mit
  `.noindex`, oder nach dem Bau `lsregister -u`), einmal alle vorhandenen abmelden. Nächster freier Worker.
- [x] (erledigt: alle Unterpunkte erledigt, der AppKit-Umbau ist als „kein Umbau“ entschieden, geprüft 20.12.) **Aus dem Audit vor 0.3.5 (`docs/AUDIT-0.3.5.md`, Zweig `claude/audit-035`), für später:**
  - [x] S2 (erledigt 23.11., 1e23c1c, in staging): Zwei Nightforge-Kopien (Release + Testbuild) beenden sich gegenseitig die Wine-Sitzung (librarySession als
    Text, 0.3.4 als Zahl); Steam startet jedes Mal neu, nie unter einem Spiel. Betrifft nur Testphasen.
    **23.11., Zweig `claude/zwei-kopien-035`:** Befund: Das echte Release 0.3.4 (main) notiert gar nichts; die Zahl
    kam aus frühen 0.3.5-Testbauten. Beginnt eine Kopie ohne Notiz (0.3.4) eine Sitzung mit ihrer Bibliothek, sieht
    der Testbau nur seine eigene, passende Notiz und behielt die fremde Sitzung (dieselbe Lücke wie F4). Abhilfe: jede
    Wine-Sitzung trägt `NIGHTFORGE_LIBRARY=sha256:…` in der Umgebung; `applyLibraryVersion` liest es am wineserver
    nach und beendet eine Sitzung mit fremder oder fehlender Kennung auch bei passender Notiz (nie unter einem Spiel),
    mit Zeile im Protokoll, welche andere Kopie läuft („/Applications“, „~/Applications“, „elsewhere“). Der Neustart
    beim Wechsel zwischen verschiedenen Bibliotheken bleibt: er ist richtig. Gleiche Bibliothek in beiden Kopien:
    kein Neustart mehr. Einmalig endet die Sitzung eines älteren 0.3.5-Testbaus (ohne Kennung).
  - [x] S3 (erledigt: `claude/steam-wartezeit-035`, gemergt c85adfb; live 23.11. Steam 1–2 s nach dem Öffnen bei allen
    Einspielungen 07:04–12:37): `waitForSteamToEnd` wartet bis zu 15 s vor einem Steam-Start. Live beobachten, wie oft das voll ausgeschöpft
    wird („Steam's processes still there …“ im Protokoll).
    **Befund 23.11. (Zweig `claude/steam-wartezeit-035`):** Seit es die Wartezeit gibt (22.11. 19:32), steht in `wine.log`
    ein einziges Warten („ended 1 s after steam.exe“). Ein „still there“ kommt nie vor. Messung beim Stopp um 06:37: Die
    Webhelfer gingen mit steam.exe, Steams Dienst 0,6 s danach, die ganze Sitzung nach 1,1 s. Der nächste Start brauchte
    5,01 s. Geändert: Nur noch vor einem neuen Windows-Steam (`waitForSteamToEnd`) und vor Steams Dateien
    (Laufwerk übernehmen, Spiel verschieben, Laufwerk vergessen) wird auf die Reste gewartet. Alle anderen Stopps gehen
    weiter, sobald steam.exe weg ist: Schlaf, Steam für Mac, neue Sitzung für einen Spielstart, Engine-Wechsel. Vor einem
    Start wird 4-mal je Sekunde geschaut statt einmal. Die Protokollzeile nennt, was zuletzt ging. Die Grenzen (15 s,
    Dienst allein 5 s) bleiben.
    **Größer waren die 23–31 s vom Öffnen bis zum Steam-Start** (06:31, 06:37, 06:48; Steam selbst danach 5–6 s). Gemessen
    um 06:48: Dazwischen lief kein Wine-Programm, und `sample` zeigt Nightforge wartend. `startBackgroundSteam` wartet
    auf den ersten Blick auf die laufenden Spiele, der die Spiele kennt. Der erste Blick kam vor dem Einlesen der
    Bibliothek, der nächste erst nach der Pause: 3 s mit Nightforge vorn, 10 s dahinter, 30 s, wenn niemand am Mac ist
    (so morgens, ~6,7 h ohne Eingabe). Jetzt bricht das Einlesen der Bibliothek die Pause ab
    (`IdleRest.pausesBeforeNextLook`, `lookNow`). Live bestätigt 23.11. (Koordinator): Steam-Start 1–2 s nach dem Öffnen bei sechs Einspielungen 07:04–08:18, Steam danach 5,07–5,47 s; vorher 23–31 s.
  - [x] L1 (erledigt 23.11., e0422f8 und c8c5e42, `GameLog.outbound`): Das F5-Gedächtnis (`steamLaunchMemory`) enthält Pfade mit dem Benutzernamen (lokal, nicht im Protokoll):
    gehört auf die Liste „nie in einen Problembericht“.
    **23.11., Zweig `claude/bericht-ohne-pfade-035`:** Wege nach außen gibt es zwei: der Problembericht („Läuft
    nicht?“, Link und Zwischenablage, `ProblemReportText`) und „Bericht teilen …“ (`CompatReport`). Einen Log-Export
    oder Diagnose-Versand gibt es nicht; `StartEvidence` und der Testlauf-Bericht bleiben auf dem Mac. Beide Wege
    laufen jetzt durch `GameLog.outbound`: die Pfade des F5-Gedächtnisses (`Engine.launchMemoryPaths`) gehen als
    `<setting>` ganz heraus, und jeder Benutzerordner verliert seinen Namen, auch ein fremder oder ein kurzer
    (`/Users/<user>`, `C:\users\<user>`). Wines eigene Namen bleiben (steamuser, Public, Shared).
  - [x] L2 (erledigt: `claude/ifnameindex-035`, gemergt a181464, Befund ohne Umbau): `if_nameindex` fragt bei jedem Aufruf alle Schnittstellen ab (nur noch in winedevice.exe).
    **Befund 23.11., kein Umbau:** Wine liest die Schnittstellen bei jeder Aufzählung der NDIS-Tabelle neu ein. Im
    Mitschnitt vom 22.11. (14:46–15:14, `+nsi`) kamen nach der Anmeldung 26 Aufzählungen in 25 Minuten, alle vom
    Steam-Webhelfer, je zwei alle 120 s. Die 5795 in 20 s davor waren die F4-Warteschleife, die es nicht mehr gibt.
    Ein Aufruf (Liste, `getifaddrs`, zwei ioctl je Schnittstelle) kostet hier rund 62 µs unter Rosetta. Ein
    Zwischenspeicher spart also nichts Spürbares und könnte einen Wechsel WLAN ↔ Kabel verschlucken. L3 (`errno`)
    ist auf staging-035 schon erledigt.
  - Umbau für später: `hide-steam-dock.dylib` bindet AppKit, und das lädt Metal und QuartzCore in jeden Wine-Prozess
    mit (Wine selbst lädt AppKit über winemac.drv ohnehin). Ganz verhindern ließe es sich nur mit einer Bibliothek
    ohne AppKit.
    **Befund 23.11., kein Umbau (Test auf `claude/wine-bibliothek-test-04`):** Der Versuch bdbd92a hängte sich an
    `dlopen`. Ein umgeleitetes `dlopen` ruft aus der Bibliothek heraus, und dyld löst `@rpath`, `@loader_path` und
    Suchpfade vom Aufrufer aus auf. Wines Unix-Teile fanden dadurch FreeType und D3DMetal nicht mehr, Steam startete
    am 23.11. um 07:25 gar nicht. Ein Weg ohne Umleitung (Beobachter auf AppKits Start über CoreFoundation)
    funktioniert, Schriften und Dock wie vorher, bringt aber nichts: Wines `ntdll.so` bindet CoreFoundation, `win32u.so`
    bindet AppKit. Ohne Bibliothek haben `plugplay` und ein `winedevice` AppKit schon, alle Windows-Prozesse
    CoreFoundation. Ein Sitzungsstart im Test-Prefix (6 Runden, ruhig): 0,80–0,83 s ohne Bibliothek, 0,82–0,84 s
    mit AppKit, 0,80–0,84 s über CoreFoundation. Die früheren 0,57 gegen 0,81–1,20 s waren Rauschen. Die Bibliothek
    bleibt an AppKit gebunden. Neu: `tests/WineLibraryTest` startet ein Windows-Programm ohne Fenster mit der
    Bibliothek wie aus `build.sh` in echtem winecx und prüft, dass Wine seine Schriften findet. Außerdem darf nichts
    `dlopen`/`dlsym` umleiten. Gegen bdbd92a schlägt der Test an.
  - Erledigt auf `claude/audit-fixes-035` (d673835): M1 (Netzwerk-Reihenfolge nur in winedevice.exe, Metal/QuartzCore
    nicht mehr gebunden), S1 (Wiedereintritts-Sperre in der 60-FPS-Umlenkung), E1 (Fokus-Takt nicht im Spiel), L3.
- [x] **Nightforge öffnete sich während einer Testkette wieder (23.11., 06:56, Zweig `claude/tests-ohne-app-035`, b30028d;
  Nachbesserung 54713395 auf `claude/tests-ohne-steam-035`: „unbekannt“ ist beim Beenden kein Spiel, Windows-Spiele zählen
  im Skript nur als Nightforges eigene Prozesse):**
  Kein Test öffnet die App. Laut Systemprotokoll startete ein `/usr/bin/open` aus dem Beenden-Skript der eben beendeten
  Nightforge (Hilfsprogramm 26117, 7 s nach dem Beenden) sie neu: Der Zweig „Spiel endet: zurück zu Nightforge“ hielt
  einen Testprozess für ein Spiel, denn `has_process` sucht in jedem Prozess des Macs nach `\steamapps\common\` bzw.
  `/steamapps/common/` (GameOverlayTest hat einen Stellvertreter `C:\…\steamapps\common\Stand In Game\StandIn.exe`,
  MacVersionTest hatte zwei). Abhilfe: Nightforge gibt dem Skript mit, ob es selbst beim Beenden ein Spiel kannte
  (`$12`, eigener Start oder Windows-Programm aus einem Spielordner der Sitzung); nur dann öffnet es nach dem Spiel.
  Zusätzlich öffnet ein Programm ohne App-Bündel sich nie über Launch Services (`NSApplication.opensItself`), und
  MacVersionTest nennt seine Stellvertreter nur noch über den `ps`-Ersatz. Gilt erst mit dem neuen Bau: Die
  eingespielte App hat noch das alte Skript, also bis dahin keine Kette, solange ihr Beenden-Skript wartet.
- [x] **Am 23.11. erledigt, ohne eigenen Eintrag bisher:**
  - Problembericht ohne Pfade (L1) und ohne Benutzerordner unter fremdem Namen: e0422f8, c8c5e42.
  - Tests hinterlassen nichts in `~/Library/Preferences`: aa99b8a (MacSourcesTest), 6a50690f (sieben Reihen), Wächter
    `tests/test_tests_leave_nothing.py`.
  - Kein Test öffnet die echte App über Launch Services (`NSApplication.opensItself`): b30028d.
  - Kein Test findet oder erreicht die echte Wine-Sitzung (`TestGuard`, `tests/TestGuardTest`, Wächter
    `tests/test_tests_reach_no_session.py`): b09c6857. Die 12:06-Ereignisse waren Steams eigener Schlaf nach 30 min.
  - Vorhang blieb nach der Vorschau als Waise stehen und Nightforge kam alle 19 s nach vorn (Ausblenden wartete auf eine
    Animation, die bei schlafendem Bildschirm nie endet): a78dacc2, `GameBackdrop.fade`, Wächter `tests/test_no_awaited_animations.py`.
  - Zwei Textfelder unter Einstellungen › Stores mit Pad-Fokus, Wächter `tests/test_pad_reach.py`: fc8319d.
  - Hänger-Erkennung Stufe 1 (nur Protokoll, Testschalter `gameTest.hangWatch`): c2bbc885.
- [ ] (ansehen) **AVX gehört zur Sitzung, wie Retina (`docs/ENTWURF-AVX.md`).** `IsProcessorFeaturePresent(AVX)` zeigt für die ganze Sitzung, was ihr erster Prozess
  hatte. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): ja. Gebaut am 25.12.: Nightforges eigene Wine-Starts tragen das AVX, das auch Steam bekommt
  (`Engine.environment`). In den Protokollen dieses Macs begannen 3 von 53 Sitzungen mit einem regedit ohne AVX. Zu sehen in wine.log: „Wine session begins with regedit,
  AVX on“. Der Rest des Vorschlags, die Sitzung für ein Spiel ohne AVX (Wukong, Caretaker) zu beenden, kommt nur, wenn eines es braucht: CPUID stimmt dort schon, und
  Wukong läuft.
- [x] **Nebenbefund der Starter-Probe (22.11.)** (geklärt 23.11., 84d4e583: kein „immer 0“, sondern der erste Prozess der
  Sitzung entscheidet; Wahl im Eintrag „AVX-Meldung unter Wine“ oben): Unter Wine meldet `IsProcessorFeaturePresent(AVX)` immer 0, auch wenn
  CPUID AVX zeigt (`docs/probes/starter-umgebung/`). Spiele, die so fragen, sehen kein AVX. Bei Profilen mit
  AVX-Problemen bedenken.
- [x] `stopSteam` soll warten, bis alle Steam-Prozesse weg sind (erledigt: `waitForSteamLeftovers`, `waitForSteamToEnd`,
  zuletzt 59172838) (langsame Starts 26–31 s kamen 2–5 s nach dem
  Ende des vorigen Steam; erst prüfen beim nächsten Neustart).
- [x] **Bau mit gesetztem `SDKROOT`:** gebaut auf `claude/build-sdkroot-035` (`scripts/sdk-lib.sh`), geprüft,
  Kette grün, wartet auf das Merge-Go. Achtung für main: `sdk-lib.sh` ist jetzt eine Signier-Datei, alte
  Bot-PRs (#40, #41) müssen danach neu erzeugt werden.

## 0.3.4: Befunde nach dem Release von 0.3.3 (ab 21.11., neues MacBook Pro M5 Pro, alles frisch installiert)

Der Nutzer prüft 0.3.3 auf dem zweiten Mac; sein Protokoll sieht der Koordinator nicht, die Einträge sind seine Beobachtung
oder ein Bildschirmfoto.

- [x] **Laufwerk am zweiten Mac (Teil B):** „spieleerkennung am neuen mac die platte angesteckt funktioniert!“ (21.11.,
  ~20:00, Release 0.3.3 nach dem Update). Welche Läden und ob die Zeile „… sind wieder da“ kam, ist nicht notiert.
- [x] **F1 – Mac-Fassung mit Unity startet auf einem frischen Mac im kleinen Fenster** (erledigt: `MacUnityScreen`, live
  bestätigt 22.11., siehe unten; seit 0.3.5 über -applaunch ohne Steams Frage) (Valheim, Bildschirmfoto 21.11.
  20:01): Das Spiel läuft in einem Fenster mit Titelleiste über dem Ladescreen („Nightforge wartet hier, bis du fertig
  bist.“), Menüleiste und Dock sind zu sehen. Gelesen im Code: `GameResolution.swift` stellt Vollbild und Größe nur für
  Windows-Spiele ein (Registry, `GameUserSettings.ini`) und nur, wo das Spiel selbst Vollbild gewählt hat. Für
  Mac-Fassungen fasst Nightforge den Bildschirmmodus nicht an; Unity nimmt beim allerersten Start seinen Vorgabewert, bei
  Valheim ein Fenster. Auf dem Entwicklungs-Mac fiel das nie auf, weil dort Vollbild längst gespeichert war.
  Richtung für die Abhilfe: vor dem ersten Start einer Unity-Mac-Fassung, die noch keinen eigenen Wert geschrieben hat,
  Unitys Vollbild-Fenster in die Einstellungen des Spiels schreiben (wie `ControllerCompatibility.swift` es für den
  Controller-Schlüssel tut); was der Spieler später im Spiel wählt, bleibt. Zu klären: Schlüssel und Domäne je
  Unity-Fassung, Erkennen von Unity an der App, andere Engines (Feral, Unreal). Bis dahin hilft im Spiel einmal
  „Vollbild“ in den Grafikeinstellungen.
- [x] (erledigt: 5d2bc5c6, in v0.3.5; live gesehen am 21.11., geprüft 20.12.) **F2 (gebaut 21.11., `claude/rosetta-034` 5d2bc5c/94fbdd0/464b6aa, im Arbeitszweig seit e06db69, Kette grün; **live mit dem Testschalter `gameTest.missingRosetta` am neuen MacBook gesehen, der Nutzer am 21.11. nachts: „Lief wie beschrieben“**; geht als 0.3.4 raus) – Windows-Steam startet auf dem neuen MacBook gar nicht; „Ungültiger CPU-Typ im startfähigen Programm“**
  (21.11., 20:35, Bildschirmfoto: Meldung „Etwas ist schiefgelaufen“ in „Deine Launcher“, GOG-Karte gewählt; Steam für
  Mac läuft). Der Wortlaut ist die Systemmeldung für ein Programm, dessen Prozessortyp der Mac nicht ausführen kann.
  Nachgesehen: Intel-Programme (x86_64) sind Wine und wineserver aus den Bausteinen und `nightforge-sandbox` im Bundle;
  Nightforge selbst, sein Helfer, legendary und gogdl sind arm64. Das veröffentlichte 0.3.3 hat dieselben Architekturen
  wie 0.3.2 – am Release liegt es nicht. **Vermutung, vom neuen Mac noch nicht bestätigt:** Dort läuft kein Intel-Code,
  weil Rosetta fehlt oder nach einem macOS-Update neu installiert werden muss. Probe dort:
  `arch -x86_64 /usr/bin/true`; Abhilfe: `softwareupdate --install-rosetta` (Lizenz bestätigt der Nutzer), sonst Neustart.
  **Lücke in Nightforge, unabhängig von der Ursache:** Nach Rosetta fragt nur die erste Einrichtung (`Setup.swift`, erster
  Schritt, `Engine.isRosettaInstalled`). Danach prüft es niemand mehr: Ein Start von Wine, Steam oder der Sandbox
  scheitert dann still oder mit der rohen Systemmeldung. Abhilfe: vor jedem Start von Intel-Code einmal je Sitzung
  prüfen (und bei „Bad CPU type“ erneut), denselben Schritt „Rosetta installieren“ zeigen wie die Einrichtung, die rohe
  Meldung nie durchreichen.
  **Bestätigt und gebaut (21.11.):** Auf dem neuen MacBook fehlte Rosetta (Probe des Nutzers). Der Weg an der Prüfung
  vorbei, belegt im Code: Das Zahnrad steht auch während der Ersteinrichtung in der Kopfleiste; Einstellungen › Launcher ›
  „Verwalten“ öffnet die Karten; die Anmeldung bei Epic, GOG oder Steam für Mac berührt die Einrichtung nicht; mit Spielen
  in der Liste ist `needsSetup` falsch, und der Rosetta-Schritt kommt nie. Jetzt: `RosettaSupport.stateHere` vor jedem
  Start von x86_64-Code (Windows-Spiel, Mac-Fassung für Intel, Steam-Download, Steams Fenster) und einmal je Sitzung,
  sobald die Bibliothek Spiele hat; Frage „Rosetta fehlt“ mit „Rosetta installieren“, danach geht weiter, was der Spieler
  wollte; Fehler 86 wird überall zu „Auf diesem Mac fehlt Rosetta von Apple. Windows-Spiele brauchen es.“ Offen, nur am
  echten Ablauf zu sehen: Passwortabfrage und Rückweg; die Frage, während ein anderes Blatt offen ist; Steam-Starts im
  Hintergrund melden ein fehlendes Rosetta nur im Protokoll. Entscheidung des Nutzers offen: Die Frage kommt einmal je
  Sitzung auch bei Spielern, die nur Mac-Spiele haben (Empfehlung der Session: so lassen).

- [x] **F1 gebaut und live bestätigt (der Nutzer am 22.11., Testbuild 9f32973: „valheim startete im vollbild“; gebaut 21.11. nachts, `claude/mac-vollbild-034` c881d15, im Arbeitszweig seit 10e0bd0, Kette grün):** Eine
  Unity-Mac-Version ohne eigenen gespeicherten Bildschirmmodus startet mit `-screen-fullscreen 1` (`MacUnityScreen.swift`);
  danach gilt, was das Spiel speichert. Belegt: Valheims Vorgabe ist ein Fenster von 1366×768
  (`com.coffeestain.valheim-steam`, „Screenmanager Fullscreen mode Default“ = 3). Nicht Unity und unverändert: Asphalt
  Legends, Drawful 2, Dying Light, No Man's Sky, Tomb Raider. Einen echten Start hat noch niemand gesehen; zum
  Nachstellen am neuen MacBook: `defaults delete com.coffeestain.valheim-steam "Screenmanager Fullscreen mode"`.
- [x] (erledigt: a2797f6, in v0.3.5; live am 22.11., geprüft 20.12.) **F3 – zu wenig Geduld mit dem Windows-Steam auf einem frischen Mac** (Protokoll des Nutzers, 21.11. 23:24–23:43,
  Testbuild e06db69): OxyRail (DXMT) startete in 53 s. Black Myth: Wukong Benchmark Tool (D3DMetal) fünfmal nicht: Steam
  braucht dort vom Start bis „Logged On“ 40–45 s; `LibraryModel` (~4798) wartet 45 s und ruft dann
  `restartStuckSteam`, startet also ein Steam neu, das gerade fertig wurde; je Versuch steht „The Windows Steam starts in
  the background“ zweimal im Protokoll. Nach rund 30 s kommt „Hängt es? Zurück zu Nightforge“ (storeQuiet, Overlay
  „stuck“), obwohl die Phase „Anmeldung bei Steam …“ noch läuft; der Nutzer ging jedes Mal Sekunden vor dem Start
  zurück – die Zeile „starts on D3DMetal“ steht jeweils direkt danach. Auftrag an diagnose-start
  (`claude/steam-geduld-034`): ein Steam, das vorankommt, nicht neu starten; kein doppelter Neustart; „Hängt es?“ erst
  nach der erklärenden Phase; klären, ob „Zurück“ den Start beendet.
  **Gebaut (`claude/steam-geduld-034` a2797f6, im Arbeitszweig seit 9f32973, Kette grün):** bis 120 s warten, solange
  Steam vorankommt (Prozess da, Protokolle bewegen sich); höchstens ein Neustart je Start; „Hängt es?“ zählt nicht in
  Phasen, die das Warten erklären; „Zurück“ beendet den Start; der Neustart heißt „Steam wird neu gestartet …“. Live am
  22.11.: Wukong startete nach dem Wechsel von Valheim von selbst, „ca 70 sekunden bis zum ersten bild“.
- [x] **F4b – ein Neustart von Steam für ein Spiel braucht oft 11–29 s statt 5–6 s** (7.12., nur aus den Protokollen
  gelesen). **Ursache gefunden (21.12.):** der Spielmodus von macOS stellte Steam auf Hintergrund, solange Nightforge vorne war (Steam-Starts 11–12 s auf Background, 3,3–3,5 s auf UserInteractive), Details und Bau bei „`steam.exe` auf Priorität 4“ (`LSSupportsGameMode` false); offen, bis die Zeiten live vorher/nachher gemessen sind. Die Beschreibung darunter ist der Stand vom 7.12. Seit dem 24.11.: 38 Starts, 27 unter 8 s, 11 darüber, keiner mit „Timed out waiting for network“. In den
  langsamen ist nicht ein Schritt lang, sondern alles gleichmäßig 2,5–3× langsamer (Verbindungstest nach 3–4 s statt 1–2,
  Shader-Verzeichnisse fertig nach 9 s statt 4, „WaitingForNetwork“ nach 10–27 s statt 4; von dort bis zur Anmeldung wie
  immer 1–2 s). Die meisten sind Neustarts während eines Spielstarts (Vorhang offen, „Steam wird für das Spiel
  vorbereitet“), aber nicht alle. Netzteil oder Akku macht keinen Unterschied (beides schnell und langsam). Offen, ob
  Rechenzeit fehlt (Vorhang, Rosetta-Übersetzung, Reste des vorigen Steam) oder Steam wartet. Kürzeste Probe, ein Start
  (einer, für den Steam neu startet, etwa der Wukong-Benchmark nach einem anderen Spiel): im Terminal `top -l 30 -s 2 -o cpu -n 10 -stats pid,command,cpu,time > ~/f4b-top.txt`
  starten, sofort in Nightforge „Spielen“. Danach lesen: die letzte „System startup time“ in Steams
  `logs/console_log.txt` und in `f4b-top.txt` die obersten Prozesse der ersten 20 s (`Nightforge`/`WindowServer` =
  Vorhang, `oahd-helper` = Rosetta, ein zweites `steam.exe` = der Vorgänger, nichts mit Last = Steam wartet; dann `sample`).
  **Probe am 8.12. (Wukong nach Frostpunk, Neustart 13:44:09, „System startup time“ 17,26 s statt 5–6 s):** Steam
  wartet nicht, es rechnet. `wine` lag die ganzen 20 s bei 70–140 % einer CPU, `WindowServer` bei 36–56 % (der Vorhang),
  zeitweise `ecosystemd` und `ecosystemanalyticsd` bei 30–40 %; `oahd-helper` blieb unter 25 %. Vermutung, nicht
  geprüft: Der Neustart für ein Spiel läuft mit niedrigerer Priorität auf den Effizienzkernen, das Verhältnis 2,5–3×
  passt dazu. Anfangen: bei einem solchen Start Priorität und Kernwahl der Wine-Prozesse lesen (`ps -o pri,nice`,
  `taskpolicy`), dazu ein `sample` von `steam.exe`.
- [x] **F4 – Windows-Steam braucht auf dem neuen MacBook rund 40 s bis „Logged On“, auf dem Entwicklungs-Mac 6–9 s**
  **Stand 7.12.: behoben.** Die Ursache (Reihenfolge der Netzwerkgeräte, unten) ist seit 0.3.5 korrigiert. Aus
  `console_log`: bis 22.11. 15:14 jeder Start 25–45 s, heute 5,9 s. Die letzten drei Zeitüberschreitungen (23.11. 12:08,
  19:17, 19:18) fielen in Sitzungen, die mit einer anderen `hide-steam-dock.dylib` liefen (um 19:17 lief laut `wine.log`
  ein zweites Nightforge aus `/Applications`). Was an Startzeit bleibt: F4b.
  (gemessen 21./22.11.; dort M5 Pro, 24 GB, frisch eingerichtet). Das Netz ist es nicht (1 s vom ersten
  Verbindungsversuch bis zur Anmeldung); die cryptnet-Wiederholungen stehen hier genauso im Protokoll. Ursache offen.
  Der Wechsel von einer Mac-Version (Steam für Mac) zu einem Windows-Spiel kostet dort deshalb rund 70 s. Aufzeichnung
  dafür: ein Befehl, der Steams Meilensteine des letzten Starts in die Zwischenablage legt (im Bericht der Session,
  am Entwicklungs-Mac geprüft: hier 2 s bis Steams erste Zeile, „System startup time: 5.23 seconds“).
  **Zwei Aufzeichnungen vom neuen MacBook (22.11., Steam-Start 00:14:28), Meilenstein für Meilenstein neben diesem Mac:**
  Wine/Rosetta bis zu Steams erster Zeile 1 s (hier 2 s); Verbindungstest und IPv6-Test wie hier (IPv6 läuft auf beiden in
  die Zeitüberschreitung, daran liegt es nicht); Steams Oberfläche („SP Shared JS Context … LoadEnd“) nach 7,1 s statt
  2,2 s; Anmeldefenster angelegt nach 13,8 s statt 3,3 s; dann „SetLoginState: WaitingForNetwork“ um 00:14:45, die
  Bibliothek auf dem Laufwerk geladen um 00:14:46 („Loaded 8 apps from … Z:\Volumes\Games\Nightforge Games“), und der
  erste Verbindungsversuch erst um 00:15:05 – 20 s in „WaitingForNetwork“, wo dieser Mac in derselben Sekunde weitergeht.
  „System startup time“: 38,51 s dort, 5,23 s hier, gleiche Client-Version. Ursache offen. Nächste Proben, je ein Start:
  ohne angestecktes Laufwerk; am Netzteil; nachdem Steam einmal lange ungestört lief (Updates der übernommenen Spiele fertig).
  **Nachtrag 22.11. (Steams eigene „System startup time“ aus `console_log`):** Neues MacBook, 24 Starts vom 21./22.11.:
  im Leerlauf gleichbleibend 25–26 s, bei Spielstarts 37–45 s. Entwicklungs-Mac, 522 Starts: 260 unter 8 s, 168 mit
  8–15 s, 90 mit 15–30 s, 4 darüber (bei Spielstarts am 15.11. oft 13–20 s). **Zwei getrennte Teile:** (a) ein
  Spielstart kostet auf beiden Macs rund 10–15 s mehr als ein Leerlauf-Start – Steam startet mit der Umgebung des
  Spiels neu (F5); (b) das neue MacBook liegt bei jedem Start rund 20 s über diesem Mac.
  **Spur zu (b), am Entwicklungs-Mac belegt:** Am 7./8.11. stand Steam hier dreimal 11, 19 und 47 s zwischen
  „SetLoginState: WaitingForNetwork“ und „LogOn() called“, ohne eine einzige Protokollzeile, und die Zeilen danach
  waren das Einlesen der Bibliotheken, darunter „Install folder Z:\Volumes\Nightforge Games\… not mounted“ (eine
  Bibliothek auf einem nicht angesteckten Laufwerk). Auf dem neuen MacBook steht Steam 19 s still direkt nach dem
  Einlesen der Bibliothek auf „Games“. Nächste Probe dort: ein Steam-Start mit abgestecktem „Games“ und einer mit
  angestecktem, je danach die letzte „System startup time“; dazu `mdutil -s /Volumes/Games` (indiziert Spotlight die
  Platte auf dem frischen Mac noch?).
  **Ergebnis 22.11. 11:38:** ohne angestecktes „Games“ 26,18 s – das Laufwerk ist es nicht (der Nutzer hatte es
  vermutet). Nächste Probe: wie lange das Auflösen des eigenen Rechnernamens dauert (`gethostbyname`; hier schlägt es in
  0,1 s fehl, ein Stillstand von rund 20 s wäre die typische Zeitüberschreitung einer Namensauflösung), und ob
  Nightforge unter Datenschutz › Lokales Netzwerk steht und erlaubt ist.
  **Ergebnis 22.11. 11:45–11:50:** Lokales Netzwerk auf beiden Macs freigegeben (Steam, Steam Helper, Nightforge Helper,
  Nightforge Game). Rechnername dort (der lokale Name des anderen Macs, hier ausgelassen), in 0,00 s gefunden. Beides ist es nicht. Nächste
  Prüfung: Energiesparmodus (die Oberfläche lädt dort 3–4× langsamer); danach ein `sample` des Steam-Prozesses während
  der 20 stillen Sekunden, als Skript für den Nutzer (kein Anti-Cheat-Spiel beteiligt).
  **Ergebnis 22.11. ~12:00:** macOS 27.2.1 und Rosetta 1793943009 wie hier; Energiemodus dort `powermode 2` (hohe
  Leistung), also nicht gedrosselt. Ausgeschlossen: Laufwerk, Netz, IPv6, Lokales Netzwerk, Namensauflösung,
  System- und Rosetta-Stand, Energiemodus. Bleibt der Blick in den Steam-Prozess während der stillen 20 s (`sample`,
  Windows-Stapel über stackpeek aus dem Notizordner), als Skript, das der Nutzer einmal startet.
  **Ergebnis 22.11. 14:23, jetzt direkt auf dem neuen MacBook (Entwicklungs-Mac seit dem Umzug), Probe nur mit `sample`:**
  Steam wartet nicht auf etwas Langsames, sondern auf ein Signal, das nie kommt: `[ WaitingForNetwork ] Timed out
  waiting for network` (steamui_login) nach 19 s, danach sofort LogOn. Alle Threads warten untätig; nur `IPC:CSteamEngine`
  geht wiederholt über den wineserver in ein Geräte-`ioctl` (`server_ioctl_file`), `winedevice.exe` (darin `nsiproxy`)
  rechnet mit 4–17 % eines Kerns. Wines `ipconfig /all` im Prefix sieht `en0` mit IPv4 und Standard-Gateway, dazu
  viele weitere Schnittstellen (anpi0–2, en1–en6, bridge0, ap1, awdl0, llw0, nan0, utun0–5), `lo0` als
  „Ethernet adapter“ mit Gateway 127.0.0.1, auf `en0` eine ULA-IPv6-Adresse ohne IPv6-Route. Damit sind auch die beiden
  SMB-Freigaben unter `/Volumes` kein Kandidat mehr. Offen: welche Windows-Schnittstelle Steams Netz-Warten abfragt
  (Kandidaten: Network List Manager/`netprofm`, NLA über `WSALookupService`, `iphlpapi`-Benachrichtigungen) und warum sie
  hier nie „verbunden“ meldet. Daten im Notizordner unter `f4-2211/`. Weiter in einer eigenen Session.
  **Ursache 22.11. ~15:30 (Session steam-netz-035, Mitschnitt mit `+iphlpapi,+nsi` um 14:46):** Steams Anmeldung
  (`steamui.dll`) wartet, bis unter den **ersten zehn** Netzwerkgeräten eines „Connected“ ist. `steamclient64.dll`
  nennt ein Gerät so, wenn Windows es als „Up“ mit IPv4 meldet. Wine listet alle Schnittstellen von macOS in dessen
  Reihenfolge und meldet jede eingeschaltete als „Up“, ohne den Link zu prüfen. Hier kommen anpi0–2, en1–en6 und
  bridge0 von den Thunderbolt-Ports (alle ohne Kabel) vor `en0`, das an 14. Stelle steht. Steam findet es nie und geht
  nach 20 s weiter. Auf dem M5 mit weniger Ports liegt `en0` unter den ersten zehn. Im Mitschnitt fragt steam.exe in
  genau diesen 20 s rund 290-mal pro Sekunde `GetAdaptersAddresses` und `GetBestInterface` ab. Der Verbindungstest
  stand schon um 14:46:24 auf „Connected“. Belege und Adressen in `f4-2211/ursache-netzwerkreihenfolge.md`.
  **Abhilfe (Zweig `claude/steam-netz-035-ed68c7`):** `wrapper/network-order.c` in `hide-steam-dock.dylib`
  ersetzt `if_nameindex()`. Schnittstellen mit IPv4 kommen zuerst. Solche ohne Adresse, die keinen Link haben oder
  aus sind, fallen weg (hier 24 → 10, `en0` direkt hinter `lo0`). Kein Wine-Patch. `steamConfigVersion` 12, damit ein
  laufendes Steam einmal neu startet.
  **Messung 22.11., Testbuild a56a3d7 (signiert):** Nach dem Einspielen um 15:13 startete Nightforge nur Steam neu.
  Die Wine-Sitzung blieb, und ihr `winedevice.exe` hatte die alte Bibliothek seit 14:46 geladen. Ergebnis: wieder
  „Timed out waiting for network“, 25,75 s. Nach einem vollen Neustart um 15:18 (Nightforge beendet, Steam
  `-shutdown`, die Sitzung endete von selbst) kamen „WaitingForNetwork“ und „Initiating LogOn“ in derselben Sekunde
  (15:18:37), ohne Zeitüberschreitung. **System startup time 8,70 s statt 25,75 s.** Die Anmeldung lief ohne Rückfrage:
  `LogOnResponse 'OK'`, kein `WaitingForCredentials`, kein Steam Guard. Wines `ipconfig` in der Sitzung zeigt lo0, en0,
  utun0, awdl0, llw0, utun1–5. Deshalb trägt Steams Signatur seit dem nächsten Commit `DockHider.sessionVersion`.
  `Engine.applyLibraryVersion` beendet beim Steam-Neustart einmal eine Sitzung, die mit einer älteren Bibliothek begann
  (wie `applyMsyncMode`: nie unter einem Spiel). Live geprüft wird das beim nächsten Einspielen. Ungeprüft: der alte
  Mac, andere Macs, ein WLAN, das erst nach Wines erstem Blick beitritt, Kopierschutz, der den ersten Adapter als
  Geräte-Kennung nimmt. Der erste Adapter außer lo0 ist jetzt en0 statt gif0, der erste mit MAC-Adresse en0 statt anpi1.
  **In staging-035 seit 22.11. 15:57 (78c2fb2, vorgespult von Heinzel mit Go des Nutzers), eingespielt ~16:01 (Heinzel,
  Go des Nutzers per Knopf), vom Koordinator nachgeprüft:** Testbuild läuft aus `~/Applications` (B60A2D36),
  `librarySession` = 1, wine.log „hide-steam-dock.dylib 1 from this Wine session on“, neue Wine-Sitzung um 16:02:10 –
  `applyLibraryVersion` hat also genau einmal neu gestartet, ohne Hand. Steam: WaitingForNetwork und Anmeldung in
  derselben Sekunde (16:02:18), **System startup time 5,21 s** (vorher 25,7 s; so schnell wie der alte Mac), keine
  Rückfrage. Offen bleibt nur das Ungeprüfte oben.
  **Weitere Steam-Starts am M5 Pro (System startup time, ohne „Timed out“):** 5,21 s (16:02, 78c2fb2), 6,15 s
  (16:52, 187f905 nach vollem Neustart), 5,65 s (19:01, 871c0c8 mit Sitzungsprüfung per Inhalt). Die Runde 16:47–16:51
  mit 26–40 s lief mit dem Release 0.3.4 aus `/Applications` (über Launchpad/Spotlight geöffnet), nicht mit dem
  Testbuild – kein Rückfall von F4.
  **23.11. 11:34, Testbau 6004b62: „CalcUnIPThisBox - GetAdaptersAddresses returned 2“, kein F4-Rückfall (Worker A,
  Zweig `claude/netz-robust-035`, nur dieser Befund):** Steam startete in einer frischen Wine-Sitzung (11:34:56, der Mac
  ~2,5 h unbenutzt, Steam davor im Schlaf) und schrieb keine Zeile in console_log. Fehler 2 heißt in Wines nsi.dll
  `ERROR_FILE_NOT_FOUND` beim Öffnen von `\\.\Nsi` (`get_nsi_device`, `return GetLastError()`): Das Gerät gab es nicht.
  In dieser Sitzung lud winedevice.exe nach `mountmgr.sys` (samt cfgmgr32/setupapi) nichts mehr, `nsiproxy.sys` kam
  nie; plugplay.exe lud dasselbe wie in jeder Sitzung. Sonst folgt `nsiproxy.sys` gleich auf mountmgr (Sitzungen 11:36:13
  und danach). Unter 43 Sitzungen mit Steam in wine.log und wine.previous.log ist es die einzige ohne nsiproxy, und die
  Zeile steht zum ersten Mal da. network-order.c kann daran nichts haben: Es greift nur, wenn nsiproxy `if_nameindex()`
  fragt – nsiproxy war nicht geladen –, und reicht ohne Adressen, ohne Liste oder ohne Speicher die echte Liste durch;
  Wines Schnittstellen-Tabelle selbst liefert nur Erfolg oder „Puffer zu klein“ (von `NsiAllocateAndGetTable`
  wiederholt), nie 2. Wodurch winedevice nach mountmgr hing, sagt das Protokoll nicht (Vermutung ohne Beleg: mountmgr
  nach dem langen Leerlauf, etwa am Netzlaufwerk unter /Volumes). Nightforge fing es selbst: Steam galt als hängend,
  „Wine session ends: Steam didn't end after -shutdown“, neuer Start 11:36:13 in 7,21 s – 77 s verloren. Kein Umbau an
  network-order.c (eine neue Bibliothek beendete bei jedem Spieler einmal die Sitzung, für nichts). Möglich für später:
  die Zeile „GetAdaptersAddresses returned 2“ (oder winedevice ohne nsiproxy) als Zeichen einer kaputt gestarteten
  Sitzung nehmen und sie gleich neu beginnen statt nach ~70 s. Die zwei „Curtain: nobody would take it away“ um
  11:35:47 und 11:36:06 räumten herrenlose Vorhänge während der Vorschau (`takeAwayOrphanCurtain`) und hängen nicht mit
  Steam zusammen.
  **Nachtrag 23.11., Zweig `claude/sitzung-robust-04`:** (1) Netzlaufwerke sind es nicht: winecx' mountmgr.so ruft
  weder getmntinfo noch statfs; DiskArbitration läuft in einem eigenen Thread, nicht in `DriverEntry`, und überspringt
  jedes Volume ohne `DAMediaBSDName` – jede SMB-Freigabe, etwa /Volumes/lexi – vor dem ersten Zugriff; dosdevices hat nur
  `c:` und `z:`; das Systemprotokoll zeigt um 11:35 nichts von smbfs oder diskarbitrationd. Heraushalten bräuchte es
  also nichts. Das Muster in wine.log: In allen 42 guten Sitzungen kam nsiproxy.sys vor steam.exe, nur in dieser
  steam.exe zuerst, und nsiproxy danach nie (mountmgrs `DriverEntry` meldet seine Geräte über plugplay an; wo es dort
  hing, sagt das Protokoll nicht). (2) Gebaut: `Engine.sessionBootBroken` – Steams Zeile „GetAdaptersAddresses returned
  2“ seit seinem Start, oder in einer mit diesem Start begonnenen Sitzung mountmgr.sys und steam.exe ohne nsiproxy.sys
  nach 15 s. Die Wache nach Steams Start (`watchSteamStart`, alle 5 s) beginnt dann sofort eine neue Sitzung
  (`restartHungSteam`, „Wine session ends: the session came up without Wine's network driver“), ohne es der Engine
  anzurechnen; vor einem Spiel gilt Steam beim Warten auf die Anmeldung als hängend (`steamSignInStep`), und der eine
  Neustart beginnt ebenfalls eine neue Sitzung. Beides nur, wenn sicher kein Windows-Spiel läuft. Statt ~70 s dauert
  es so höchstens ~5 s nach Steams Zeile bzw. ~20 s ohne sie. Test: `SteamStopTest.brokenSessionRule`. Live ungeprüft
  (der Fall kam einmal in 43 Sitzungen).
- [x] (erledigt: scripts/sdk-lib.sh, claude/build-sdkroot-035, geprüft 20.12.) **Bau mit gesetztem `SDKROOT` rot (22.11.):** In Heinzels Sessions ist `SDKROOT` auf das Standard-SDK
  (`MacOSX.sdk`, 27.2) gesetzt. `build.sh` (Zeile 9) fällt nur bei leerem `SDKROOT` auf `MacOSX26.5.sdk` zurück, mit
  27.2 fehlen die SwiftUI-Makros („cannot find '$barShown' in scope“). Heinzel baute deshalb mit
  `DEVELOPER_DIR=/Applications/Xcode.app/…` (eine andere Werkzeugkette als sonst). Abhilfe: `build.sh` soll den
  Rückfall auch nehmen, wenn `SDKROOT` auf das Standard-SDK der CLT zeigt; bis dahin `env -u SDKROOT` (die Kette
  `chain-035.sh` im Notizordner tut das schon). Ob künftig mit Xcode statt CLT gebaut wird, entscheidet der Nutzer.
  **Gebaut auf `claude/build-sdkroot-035`, wartet auf den Merge:** `scripts/sdk-lib.sh` (`nightforge_pick_sdk`) nimmt den
  Rückfall auch, wenn `SDKROOT` auf ein CLT-SDK zeigt, das SwiftUI-Makros braucht, und sagt das in einer Zeile; Xcode
  (xcode-select oder `DEVELOPER_DIR`) und SDKs außerhalb der CLT bleiben unberührt. build.sh, Signier-Skripte,
  coverage.sh, compile-once.sh und alle `tests/*/run.sh` fragen die Funktion; Test `tests/test_sdk_choice.py`.
- [x] (erledigt: live bestätigt am 22.11. (Eintrag „F5 live bestätigt“), in v0.3.5, geprüft 20.12.) **F5 – Ein Spielstart startet Steam neu, das kostet 10–15 s** (auf beiden Macs, siehe F4 (a)). Steam übernimmt die
  Umgebung des Spiels (D3DMetal, AVX, Rosetta-Bibliothek, msync) nur bei seinem Start (`Engine.prepareLaunchEnvironment`,
  Neustart in `LibraryModel`). Idee, nicht geprüft: Steam im Hintergrund gleich mit der Umgebung starten, die die meisten
  Spiele brauchen, und nur bei echten Abweichungen neu starten.
  **Ursache (22.11., Zweig `claude/f5-steam-ohne-neustart`):** Die Umgebung, mit der Steam läuft, stand nur im Speicher
  (`Engine.launchSettings`) und war nach jedem Nightforge-Start leer. Beim ersten Spiel eines Laufs weckt „Steam bei
  Bedarf“ Steam ohne die Werte des Spiels, die Startlogik wartet auf die Anmeldung, rechnet dann erst die Umgebung aus
  und startet Steam ein zweites Mal („Steam restarts for …: the game's settings come with its environment“, im Protokoll
  vom 21./22.11. bei Wukong und Overwatch). **Gebaut:** Nightforge merkt sich nach jedem Steam-Spielstart dessen
  Einstellungen (Umgebung ohne Closer-Look-Kanäle, Retina, msync; die letzten 64 Spiele, `steamLaunchMemory`). Ein
  im Hintergrund gestartetes Steam beginnt mit denen des zuletzt gespielten Spiels, ein für „Spielen“ gewecktes mit
  denen dieses Spiels, msync und Retina vorher gesetzt. Hält eine Notiz nicht mehr (andere `steamConfigVersion`, eine
  Datei fehlt, msync- oder Vulkan-Loader-Schalter aus), startet Steam wie bisher. Kommt der Start anders heraus (anderer
  Weg, anderes Spiel bei schon laufendem Steam), startet Steam neu wie bisher. **Offen:** Messung live (erster Start
  eines Laufs, zweimal dasselbe Spiel; erwartet: kein „Steam restarts for“, 10–15 s weniger). Spielwechsel bei
  laufendem Steam kostet weiter einen Neustart, wenn die Umgebungen verschieden sind.

## 0.3.3: Release (21.11., der Nutzer: „bringen wir das release online dann kann ich update und alles prüfen und etwaige bugs bügeln wir in .4 aus“)

**Stand:** Testzweig `08ec62c` plus dieser Commit (Version 0.3.3, Release-Notizen ohne Arbeitskommentare). Die Live-Runde
vom 21.11. endet hier. Was sie nicht mehr gesehen hat, prüft der Nutzer nach dem Update von 0.3.2 auf 0.3.3; Fehler
daraus kommen in 0.3.4.

- **Live bestanden am 21.11.** (Testbuilds `201c63a` bis `08ec62c`): Spieler 1 und 2; Tastatur für den Controller;
  Einstellungen › Startseite; Touchpad als Maus (nach `f9a6042`: „Erlaubt. Es wirkt, sobald Nightforge neu gestartet
  ist.“); ABZU (Vorhang nach 18 s unten, kein Shader-Hinweis, Menü als Leiste rechts, Beenden ohne Flackern); N2 (ein
  frühes Ende von außen: erst der zweite Start, dann „Noch ein Versuch …“); Drawful 2; Hearthstone über Battle.net;
  Ruhe im Leerlauf und Steam bei Bedarf am Protokoll vom 18.–21.11.
- **Aus der Runde gebaut, nicht mehr live gesehen:** der Vollbild-Hinweis, wenn Overwatch sein Bild erst nach dem
  Vorhang verliert (`8aa955a`, Kette grün).
- **Nach dem Release zu prüfen (Fehler → 0.3.4):** Laufwerk am zweiten Mac (Teil B, B1–B11; seit dem 21.11. auf dem
  neuen MacBook Pro M5 Pro statt auf dem Mac mini – mit 0.3.2 passiert dort beim Anstecken nichts, wie erwartet);
  Overwatch im Vollbild (Hinweis, ⌘⇥, „Neu starten“ per Pad); Lizenz beim ersten Start (GTA V); Updates auf dem
  Ladescreen; „Hängt es?“ nach 30 s; Steams Fragen auf dem Ladescreen; B während der Battle.net-Anmeldung; W3; Anmelden
  am Sofa (GOG per QR); Fernseher (T1–T5); Mac bleibt wach beim Laden; Shader-Hinweis nur beim ersten Start. Neu als
  Frage: eine Platte abwechselnd an zwei Macs (Epic und GOG führen ihre Liste je Mac).
- **Der Merge nach `main` stößt an** (nichts davon erreicht Spieler ohne signiertes Manifest): `graphics.yml` baut und
  veröffentlicht einen Grafik-Baustein mit `dxmt-0.80-prepare-shaders.patch` (LGPL, Ja des Nutzers vom 8.11.; der kurze
  Test `ablauf.sh test` ist nicht gelaufen – vor einem Manifest-Eintrag nachholen), `gamepad.yml` (winebus-Stille),
  `profiles.yml`, `pad-answer.yml` (Bot-PR mit `pad-answer.exe`), `signatures.yml` (rot, bis die Listen signiert sind).
- **Schritte:** Kette lokal → Push → PR nach `main` → `ci.yml` grün → Merge (wie #43 als Merge-Commit) →
  `scripts/sign-lists.sh main` (Nutzer) → Tag `v0.3.3` → `release.yml` legt den Entwurf an →
  `scripts/sign-release.sh v0.3.3 --publish` (Nutzer) → Landingpage, Download-Zahlen, `main` zurück in den Arbeitszweig.
- **Veröffentlicht am 21.11.2026, 18:57 (17:57 UTC):** Merge-Commit `3cb9ac8` (#45), Listen signiert `5c9b068`, Tag `v0.3.3`
  darauf, `release.yml` grün, vom Nutzer signiert und veröffentlicht. Nachgeprüft an der veröffentlichten Datei:
  Update-Signatur mit dem Hauptschlüssel gültig, App 0.3.3, Code-Signatur mit dem Nightforge-Zertifikat (gleiche
  Anforderung wie 0.3.2), keine Testschalter, kein `pad-answer.exe`. Ausgangswert der Downloads direkt danach: 0.3.3 = 0;
  0.3.2 DMG 2 / Zip 3; 0.3.1 DMG 2 / Zip 2; 1 Stern.
- **Offen nach dem Release:**
  - [x] Landingpage und README: #46 und #47 gemergt und live angesehen; #48 „Geprüft auf dem Mac“ als eigene Seite mit Tab, ohne die „ehrlich“-Überschriften (main da92cae). Der Textdurchgang ist als #49 online (main 3bbadd0), live bei 1440, 900 und 390 px angesehen.
  - [x] (erledigt: 0.3.4 bis 0.3.7 sind erschienen, geprüft 20.12.) Der Nutzer prüft nach dem Update auf dem neuen MacBook Pro (Liste oben); Fehler → 0.3.4.
  - [x] `scripts/fetch-geforce-now.py` bekommt auf GitHub seit dem 20.11. HTTP 403, „Update game profiles“ ist rot,
    nächtlich und auf `main`. Ursache ansehen; kein Umgehen über einen fremden User-Agent.
    **22.11.:** Ursache: NVIDIA hat das Feld `apps` des GraphQL-Katalogs für anonyme Abfragen gesperrt (403
    „FORBIDDEN“). In staging-035 seit 2ee81de (556c52d): Der Katalog ist optional, ein Fehlschlag macht den Lauf nicht
    mehr rot, und die IDs vom 15.11. bleiben. Ein Versuch mit NVIDIAs öffentlicher Liste (`claude/gfn-oeffentliche-liste`,
    c5b78c8) bleibt ungemergt liegen: Ihre Nummern taugen nicht als Direkt-Link, die App nutzt sie nicht, und NVIDIAs
    Bedingungen verbieten automatische Abrufe auf ihren Seiten. **Entscheidung des Nutzers (16:27, über Heinzel):** „Wenn
    wir wenig Nutzen haben, dann brauchen wir es nicht.“ Also kein Merge, keine Anfrage bei NVIDIA, kein allgemeiner
    GeForce-Now-Hinweis in der Oberfläche.
    **Erledigt, nachgesehen am 5.12.:** durch den Punkt darunter (5292e96a, auf `main`); Skript und Abruf gibt es nicht
    mehr, „Update game profiles“ lief am 3., 4. und 5.12. auf `main` grün.
  - [x] **Den nächtlichen GraphQL-Abruf sauber abschalten** (Entscheidung des Nutzers, 22.11.): Kein automatischer Abruf
    bei NVIDIA mehr. Die GeForce-Now-IDs vom 15.11. bleiben in den Profilen.
    **Gebaut auf `claude/gfn-abruf-aus-035`:** Die IDs vom 15.11. liegen in einer festen Datei
    `profiles/geforce-now.json` (169 IDs, 135 Titel, „from“: 2026-11-15, nur von Hand zu ändern). Sie stammen aus
    `profiles.json` und wurden einmal über den „kept“-Weg ausgelesen. `build-profiles.py` liest nur noch diese Datei und
    prüft ihre Form. Der „kept“-Weg über die letzte Liste ist entfallen, `sources["geforce-now"]` sagt jetzt
    `"from": "2026-11-15"` (eine einmalige Änderung, danach kein nächtlicher Unterschied). `scripts/fetch-geforce-now.py`
    und sein Test sind gelöscht: Ein Handwerkzeug für einen Endpunkt, den NVIDIA bewusst gesperrt hat, lädt nur zum
    Gebrauch gegen deren Willen ein. Die Geschichte behält es. Ein Test sichert, dass kein Workflow und kein Skript mehr
    `games.geforce.com` oder das Skript nennt. Lokaler Probelauf mit den echten übrigen Quellen: 747 Spiele, Prüfung
    des Workflows „ok“, 168 von 169 Links behalten. Der fehlende ist Overwatch, das in `mac.json` kein `notYet` mehr hat
    und deshalb keinen Link mehr bekommt; das wäre auch auf dem alten Weg so gewesen.
  - [ ] (Release) Der Merge hat ein Grafik-Paket mit `dxmt-0.80-prepare-shaders.patch` und ein Controller-Paket gebaut. Vor einem
    Manifest-Eintrag: kurzer Test des Shader-Pakets (`ablauf.sh test`), dann Bot-PR #41 lesen, signieren, mergen.
  - [x] Überholt, Stand oben unter „Release 0.4.0“. Bot-PRs #39–#41 und der neue für `pad-answer.exe`; Dependabot #21–#26.
  - [x] (erledigt: Audit, Startrezept C und Laufwerk sind durch; ARM64: docs/ENTWURF-ARM64.md, geprüft 20.12.) Sessions archivieren, sobald ihre Live-Punkte gesehen sind (Audit, Startrezept C, Laufwerk); ARM64-Entscheidungen.
  - Arbeitszweig für 0.3.4: `claude/staging-034` von `main` (`5c9b068`), lokal.

## 0.3.3: Abschlussliste (15.11., auf Wunsch des Nutzers: „schau mal das wir alles zusammenhaben für den 0.3.3 release“)

**Stand:** Testzweig `claude/staging-033` liegt 397 Commits vor `origin/main` (`2276ccb`, 0.3.2 mit Landingpage) und ist
seit dem 15.11., 17:20 **als Sicherung gepusht** (`origin/claude/staging-033` = `78ac7d0`, mit OK des Nutzers „Ja, pushen“;
kein PR). Vor dem Push geprüft: keine echten Anmeldedaten oder Token im Zweig, nur Testwerte; die echte Steam-ID des
Nutzers steht in fünf Testdateien, die schon auf `origin/main` liegen (nichts Neues durch den Push – ob sie dort
bleiben soll, entscheidet der Nutzer). Kette zuletzt grün (121 Testreihen, 281 pytest). Version in
`Resources/Info.plist` noch 0.3.2. `docs/release-notes/v0.3.3.md` fehlt; `docs/RELEASE-0.3.3-ENTWURF.md` ist vom 9.11.
und überholt (kennt Schritt E, den Vorhang nach der Regel und das Laufwerk nicht, verspricht Ungeprüftes).
`docs/AUDIT-0.3.3.md` ist vom 8.11. (`365f393`), vor Start-Rezept, Laufwerk und Vorhang.

**1. Noch zu bauen (klein):**
- [x] Laufwerk: Board https://claude.ai/artifact/TyJ67wguhLXYyxdNBtNccJ, **der Nutzer wählte A („A, eine Zeile“, 15.11.)**:
  ein Hinweis je Laufwerk, dazu die Zeile mit Knopf für Läden, die auf Anmeldung oder Steam für Mac warten. Gebaut auf
  `claude/sad-nightingale-196da3`, Tests grün, nicht live gesehen (Live-Anleitung Teil B, B9–B11).
- [x] Shader-Hinweis nur beim ersten Mal: Kette auf `bb80f7f` grün (121 Reihen, 281 pytest), noch nicht eingespielt.
- [ ] (ansehen) Erlebnis-Audit. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): nach der Empfehlung. E9 (✕ auf dem Suchfeld öffnet die Tastatur) war
  gebaut. E10 gebaut am 25.12.: ✕ auf einem laufenden Download öffnet die Downloads, die Leiste sagt „Downloads“. E11 (Lade-Kreis) erst messen, nach 0.4.0.
- [x] Ehrliche Zeile für D3DMetal („none possible on D3DMetal“) in `LibraryModel.swift`/`GameLog`/Kommentar `Engine.swift`.
  **5.12.:** Seit 0.3.5 hält Nightforge das Limit auf D3DMetal selbst (`D3DMetalPace`), der Kommentar in `Engine.swift`
  sagt das schon. Ohne Limit bleibt dort nur ein Spiel mit Cheat-Schutz: Dessen Startzeile heißt jetzt „Frame limit
  of …: none …, none possible on D3DMetal with cheat protection (asked 60 FPS)“ statt „60 FPS“. Offen: Der
  Spieletest und die Läuft-Liste behandeln D3DMetal noch ganz als „hält kein Limit“ (`GameTestMeasure.steady` und
  „keins möglich“, `scripts/laeuft-liste.py` prüfen).

**2. Live-Runde auf dem Endstand:**
- Schon live gesehen: Fehlstart → Abhilfe → Bild (ABZU), Fenster des Spiels als Fehlstart, genauerer Blick, Zertifikat-Frage
  (MGS V), Vorhang nach der Regel, Laufwerk Teil A (GOG), kein `sample` bei Overwatch, Overwatch randlos 3 von 3.
- [x] **Start-Runde auf dem Endstand (15.11., 21:03–21:34, Testbuild `389cb19`, Bericht `GameTests/2026-11-15-2103`):
  21 von 21 gestarteten Spielen mit Bild,** auf jedem Weg (D3DMetal 6, DXMT 6, WineD3D 5, DXVK 1, Mac 3), keine
  Reparatur nötig, kein zweiter Anlauf (auch ABZU nicht), Overwatch randlos nach 12 s mit 40 / 40. Nicht gestartet:
  Hearthstone (Battle.net), Drawful 2 (Update stünde an), Dying Light (erster Start der anderen Fassung). Listen neu
  erzeugt: 21 „Start geprüft“ (593,5 GB), 0 im Spiel gemessen.
- [ ] (ansehen) Koordinator allein: Ruhe im Leerlauf und Steam bei Bedarf am Protokoll einer Nacht.
- [ ] (ansehen) Mit dem Nutzer: Overwatch im Vollbild (Hinweis, ein ⌘⇥, „Neu starten“ per Pad); Laufwerk Teil B auf dem Mac mini;
  ruhiger Ladescreen (13 Punkte); Lizenz beim ersten Start (GTA V); Touchpad als Zeiger; Spieler 1 und 2 (zwei Pads);
  Tastatur für den Controller (`PadKeyboardView` ist im Zweig – prüfen, ob sie an ist); Anmelden am Sofa (GOG per QR);
  Battle.net-Start; Einstellungen › Startseite; Fernseher. Was scheitert, wird ausgeschaltet oder wandert auf 0.3.4.

**3. Audit-Runde gelaufen (15.11., Session „Audit 0.3.3: Abschlussrunde“, Bericht `docs/AUDIT-0.3.3-ABSCHLUSS.md`):**
nichts blockiert, sobald B1 eingespielt ist. Behoben und im Testzweig (vom Koordinator nachgelesen): B1 ein Manifest aus
lauter Klammern auf einem angesteckten Laufwerk beendete Nightforge bei jedem Start (`6e0784a`), B2 `installdir` konnte
aus der Bibliothek herausführen (`ca716ab`), B3 jede Datei einer Bibliothek wurde ganz gelesen (`8c19745`), B4 mit `+pid`
füllte ein Fehler die Liste des Problemberichts (`963f526`), B5 Test hält die Testschalter aus dem Release (`c2d4950`).
- [x] S1 `ownAntiCheat` zählt in der Startschleife wie Anti-Cheat (`80a236b`), S2 der Vorhang sagt das Ende, wo kein
  Versuch mehr kommt (`148a67c`), W1 „Noch einmal von vorn“ vergisst das Gelernte (`9522227`): im Testzweig seit `389cb19`.
- [ ] (später) Audit 0.3.3. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): nach der Empfehlung. W3 bleibt, wie seit `e1f79e6` gebaut. W4: Epic und GOG
  prüfen ein übernommenes Spiel vor dem ersten Start einmal; W5: Steams Spiele zählen erst mit Besitz; W7: `start-evidence.jsonl` kürzen (steht in den Notizen von 0.3.3).
  W8 (A für „Neu starten“ kommt im unsichtbaren Spiel an) an Overwatch ansehen. W9 zählt erst, wenn eine Wurzel in `WindowsRoots.onRequest` steht.

**3b. Zweiter Audit vor der Live-Runde (17.11., der Nutzer: „kannst du vorm live prüfen nochmal einen kompletten audit
machen und bugs suchen und beheben“; Bericht: Abschnitte „Zweite Runde“ und „Nachlese des Koordinators“ in
`docs/AUDIT-0.3.3-ABSCHLUSS.md`):**
- Audit-Session, zweite Runde auf `376f0ea`: **kein neuer Fehler** in dem, was die Live-Runde anfasst (Anmelden vom Sofa,
  Pad-Wege, Lizenz, Battle.net-Start, zwei Controller, Startseite) und quer über den ganzen Unterschied zu 0.3.2
  (Nebenläufigkeit, Lebenszyklus, Aufstieg von 0.3.2, Release-Build, Fehlerpfade). Gebaut, je ein Commit mit Test:
  **N2** kein „Noch ein Versuch …“, wo das Ende das des Spielers sein kann (`3afd0b1`); **W3** dasselbe Fenster, das
  nichts sagt, zweimal im selben „Spielen“ und nichts gefunden, das dagegen spricht: Wahl des Spielers (`e1f79e6`).
  Preis von W3: Scheitert ein Spiel wirklich zweimal an einem eigenen Fenster ohne Spur, endet der Start still auf der
  Seite, und der nächste Weg kommt erst mit dem nächsten „Spielen“. Zurück mit `git revert e1f79e6`.
- Koordinator: mechanische Durchsicht aller 14.072 neuen Zeilen (löschen/überschreiben, erzwungenes Auspacken, feste
  Indexzugriffe, Warteschleifen, Unterprozesse) und die Teile, die die zweite Runde nicht vertieft hat
  (Bildschirmtastatur ganz, Ruhe im Leerlauf, Server fürs Anmelden vom Sofa, Änderungen an Steam bei Bedarf,
  Touchpad-Zeiger, Ladebildschirm): ohne Befund.
- **B11, gefunden über GitHub:** Die Prüfkette (`ci.yml`) war für den gesicherten Zweig nie gelaufen. Von Hand
  angestoßen (Lauf 44177202673 auf `78ac7d0`): Bau grün, „Test build shortcut“ rot, alles danach übersprungen. Der Test
  rief sein Skript mit einem erfundenen SDK-Pfad über Apples Python-Stub auf, der mit einem vollen Xcode daran
  scheitert. Lokal nachgestellt, behoben in `tests/test_testbuild.py` (`b61b765`).
- **B12:** Nach dem Push (OK des Nutzers „Ja, pushen“, 17.11.) zweiter Lauf auf `c7397f2`: 120 von 121 Reihen grün,
  `TouchpadPointerTest` baute mit dem Swift von Xcode 26.6 nicht (der von Swift erzeugte Initialisierer ist dort
  privat, mit dem Swift 6.4 dieses Macs nicht). Initialisierer ausgeschrieben (`be14133`), wieder mit OK gepusht.
- [x] **Prüfkette auf GitHub ganz grün** (Lauf 44186316561 auf `be14133`, alle 14 Schritte), zum ersten Mal seit
  0.3.2. `origin/claude/staging-033` = `be14133`. Merksatz: `ci.yml` läuft nur bei `main`, PR oder von Hand – nach
  jedem Push eines Testzweigs `gh workflow run ci.yml --ref <Zweig>`.
- [x] **Eingespielt am 18.11., 17:03, mit „Ja, einspielen“: Testbuild = `201c63a`** (Code wie `be14133`: zweite
  Audit-Runde mit N2 und W3, B11, B12). Kette davor grün (121 Reihen, 286 Python-Tests), Signatur OK, die
  eingespielte Datei ist die gebaute. Damit ist der Stand für die Live-Runde auf dem Mac.
- Für die Live-Runde: in den echten Einstellungen steht kein Testschalter, kein Spiel hat etwas gelernt. Die Liste,
  worauf bei welchem Punkt zu achten ist, steht im Bericht unter „Für die Live-Runde“.
- Z2 Übernahme für Steam für Mac (B3, erledigt auf `claude/backlog-b3-04`): `macTakeoverRunning` hält Hintergrundstarts zurück, ein Spielen wartet höchstens 45 s darauf; live nur mit externem Laufwerk zu sehen.
- Weiter offen (nur beschrieben): Z3 Laufwerk weg mitten
  im Start (langer Vorhang, B führt heraus), N1 (Entscheidung des Nutzers).

**3a. Frühere Fassung dieses Punktes:** Audit- und Testrunde über alles seit dem 8.11.: Start-Rezept und Schritt E, Laufwerk-Übernahme (fasst Steams
Listen, legendary und GOGs Liste an), Vorhang, Frage zur Wurzel, Testschalter. Eigene Session; Befunde prüft der Koordinator.

**4a. Release-Notizen neu geschrieben (15.11., Landingpage-Session, `8db7d86`/`4e42876`, im Testzweig):**
`docs/release-notes/v0.3.3.md` deutsch und englisch; jeder Punkt, der noch nicht live bestanden hat, trägt einen
HTML-Kommentar; `docs/RELEASE-0.3.3-ENTWURF.md` ist die Statusliste dazu. Gestrichen: Zertifikat-Frage (Liste leer),
A/B in Windows-Fragen (kein `pad-answer.exe` im Release), frühe Shader-Übersetzung (braucht den Grafik-Baustein aus
Bot-PR #41). **Offen: die Tastatur für den Controller ist im Build an (Y öffnet sie), steht aber auf der 0.3.4-Liste –
live prüfen oder ausschalten (Entscheidung des Nutzers).**

**4. Texte und Version:** Release-Notizen neu gegen den Endstand (deutsch/englisch, `docs/release-notes/v0.3.3.md`,
Landingpage-Session), Version 0.3.3 in `Info.plist`, `docs/TESTABDECKUNG.md` nachziehen (zuletzt 37 % Zeilen).

**5. Nur der Nutzer:**
- [x] (erledigt: v0.3.3 (5c9b0681) ist erschienen, geprüft 20.12.) OK zum Pushen des Zweigs (Sicherung, CI auf GitHub), zum PR nach `main` und zum Merge.
- [x] (erledigt: v0.3.3 (5c9b0681) ist erschienen, geprüft 20.12.) `scripts/sign-lists.sh main`: Die Profilliste hat neue Felder (`ownAntiCheat`, `fullscreenHint`).
- [x] Überholt, Stand oben unter „Release 0.4.0“. Bot-PRs: #41 (graphics `-17` → `-18`: Inhalt klären, hängt an der DXMT-LGPL-Entscheidung), #40 Profile, #39
  unity-play. Dependabot #21–#26 bleiben liegen.
- Overwatchs deutschen Menüwortlaut für „Randloses Fenster“ im Spiel nachsehen.
- [x] (erledigt: v0.3.3 (5c9b0681) ist erschienen, geprüft 20.12.) Release signieren, Tag `v0.3.3`.

**6. Danach:** Landingpage, Zahlen-Basis, `main` zurück in den Arbeitszweig, Sessions archivieren.

**Risiken:** 397 Commits ohne Sicherung außerhalb dieses Macs; die Startschleife ist umgebaut und nur an drei Spielen
gezielt geprüft; die Laufwerk-Übernahme ist nur für GOG live gesehen; vieles vom 8./9.11. ist nie live gelaufen.

- [x] **„Shader werden vorbereitet …“ kommt zu oft (Frage des Nutzers, 15.11.).** Erledigt in 60d18a70: je Spiel die
  letzten 12 Kombinationen, der Hinweis nur bei einer neuen (`LaunchPhase.seenSignatures`). Der Hinweis kommt, wenn die gemerkte
  Kombination (`shaders.<Spiel>` in den defaults: Engine | Grafikweg | Grafik-Bausteine, `LaunchPhase.graphicsSignature`)
  von der des Starts abweicht – gemerkt wird nur die **letzte**. Wechselt ein Spiel den Weg und kehrt zurück, kommt der
  Hinweis jedes Mal, obwohl die Shader dieses Wegs schon einmal gebaut wurden. Heute bei MGS V (D3DMetal ↔ DXMT in den
  Tests, dreimal) und ABZU. Es wurden keine Shader gelöscht, die Komponentenliste ist seit dem 5.11. dieselbe.
  Vorschlag: je Spiel alle gesehenen Kombinationen merken; der Hinweis kommt dann nur beim wirklich ersten Start einer
  Kombination. **Entschieden vom Nutzer (15.11.): „Ja, beheben“** – bei der Diagnose-Session. Die Testskripte stellten `shaders.*` nicht mit zurück: für ABZU (dxmt) und Alan Wake (wined3d) von
  Hand nachgeholt, 16:49.
  **5.12. nachgezogen, Signatur nach dem Cache-Ort:** DXMT, DXVK und D3DMetal halten ihre Caches außerhalb der
  Wine-Engine, die Signatur begann aber mit deren Pfad: Jedes Engine-Update brachte den Hinweis bei jedem Spiel. Jetzt
  zählen Grafikweg und dessen Bausteine (D3DMetal: die Fassung in der Engine, wie der Cache-Ordner), nur WineD3D zählt
  die Engine; alte Einträge gelten weiter. Liegt für D3DMetal-Fassung und Spielprogramm schon ein Cache
  (`D3DMetalCaches.holds`), kommt kein Hinweis, auch ohne Eintrag. DXMTs 4-GB-Grenze vergisst nur noch DXMT-Starts,
  nicht mehr alle. Live offen: docs/LIVETEST-SHADER-CACHE.md.

**Vorhang nach der Regel, eingespielt und erster Live-Fall (15.11., Testbuild `9bda7de`, 16:36; ABZU 16:40 mit
`gameTest.testFinding`):** „Curtain: "Noch ein Versuch …" – the game closed right away, Nightforge looks into it“,
Diagnose vom Schalter, „Curtain: "Noch ein Versuch …" – the cause found, the same way once more“, zweiter Start mit
Bild; „Start phase: signingInEpic – …“ steht nur noch im Protokoll. **MGS V 16:45–16:47 mit `testRootQuestion`:** die
ganze Kette mit dem neuen Vorhang – Fenster → „Curtain: "Noch ein Versuch …" – the game closed right away“ → „on to
another way“ → genauerer Blick → DXMT, Fenster → `untrusted-root` → Frage → „the player added the root“ → „Curtain:
"Noch ein Versuch …" – the certificate is added, the game starts once more“ → Bild. (Bei der Frage war die Claude-App
vorn: „Overlay up (trustRoot) …: Claude in front“; sie ließ sich trotzdem beantworten.) Offen live: Overwatch im
Vollbild (Hinweis, ein ⌘⇥, „Neu starten“ per Pad). Der Stempel der Profilliste lag in der Zukunft
(17:40Z um 15:30Z) und ließ drei Signatur-Tests scheitern; korrigiert in `9bda7de`.

**Vorhang nach der Regel (entschieden vom Nutzer, 15.11.: „Ja, so umbauen“; Board
https://claude.ai/artifact/SMv7bMwpPLTukHK4UwqexA, Quellen `docs/entwuerfe/vorhang-regel/` im Zweig der Diagnose-Session):**
Regel: eine Zeile, was passiert, höchstens ein kurzer Satz; mehr nur, wenn der Spieler etwas tun muss, mit einem Knopf;
alles andere ins Protokoll. 23 Zustände: Vorhang B ohne Schritte (7 → 3 Zeilen), Start- und Einrichtzeilen
zusammengelegt, erklärende Sätze ins Protokoll, Knöpfe statt Satz bei „Das Spiel fragt etwas“, Vollbild-Hinweis als
Zeile + Satz + „Neu starten“, L3+R3-Tipp nur beim ersten Start. Der Vollbild-Hinweis nach Vorlage B (zwei Schritte)
ist damit ersetzt. Bau bei der Diagnose-Session; live zu prüfen: ein ⌘⇥ reicht, „Neu starten“ über die Pad-Zeile.

**Zuschnitt von 0.3.3 (entschieden vom Nutzer, 15.11.: „ja machen wir 0.3.3 so zugeschnitten. sonst kommen wir
langsamer voran“):** 0.3.3 = „Der Start repariert sich selbst, sichtbar“ (Schritt E live, Vorhang nach dem Board)
und „Laufwerk wiedererkennen“, dazu was schon fertig im Testzweig liegt und geprüft ist. Auf 0.3.4: das Limit auf
D3DMetal (Weg A) und die älteren Punkte des 0.3.3-Plans, die noch ein Board oder einen Live-Test brauchen. Die
genaue Liste (hinein / auf 0.3.4) legt der Koordinator dem Nutzer vor. Der Nutzer will die Laufwerks-Übernahme
selbst auf dem Mac mini testen (frische Installation, Platte anstecken); vorher hier mit nachgebautem Laufwerk.

**Ziel für den Start (der Nutzer, 15.11.):** Nightforge reagiert smart, behebt Fehlstarts selbst und vermittelt
dem Spieler dabei, dass es aktiv an der Lösung arbeitet – „voller Problembehebung bei Fehlern automatisiert“.

- [ ] (später) Jede Abhilfe aus Schritt E braucht einen verlässlichen Weg, sie live auszulösen (Fehler gezielt einbauen),
  damit sie nicht nur durch Tests gedeckt ist.
- [x] (erledigt: Vorhang B und die Regel sind gebaut, live gesehen am 15.11., geprüft 20.12.) Der Vorhang zeigt die Arbeit (Board in Auftrag); Fehlerfenster des Spiels kommen nicht vor den Spieler.
- [ ] (später) Fehlstarts, die keine Regel kennt, sammeln und daraus Regeln machen (Diagnosetabelle wächst mit jedem Fall).

**Gezielte Live-Prüfung von Schritt E, 15.11., 00:36–00:43 (Bericht `GameTests/2026-11-15-0037`, Protokoll im
Notizordner `closer-look/live-2026-11-15-schritt-e-gezielt.log`): die neuen Wirkungen waren nicht zu sehen.**

- [ ] (später) **E3 nicht gesehen:** It Takes Two mit dem Testprofil (`physxupdateloader`, `physxupdateloader64` =
  `native,builtin`, so auch im Rezept der Evidenz) stürzte nicht ab: Bild nach 61 s. Der Absturz vom 10.11. lässt
  sich so nicht mehr auslösen (Vermutung: nvapi64 ist seit dem 7.11. aus). Es braucht einen anderen Auslöser.
- [ ] (später) **E4 nicht gesehen:** trotz anderem Rezept stand `known` an der `started`-Zeile, die Zeile „its way was proven
  with another recipe“ kam nicht (der Zustand trug wohl noch kein Rezept: der Start davor lief nur 40 s).
- [x] (erledigt: live belegt am 15.11. 15:54, geprüft 20.12.) **E5, Fehlerfenster, nicht gesehen:** Alan Wake von Hand auf D3DMetal zeigte die Box (`trace:msgbox` mit dem
  Text steht im Protokoll), der Spieletest brach aber mit „dialog on d3dmetal“ ab, bevor der Start endete: keine
  Diagnosezeile, keine Evidenz. Der Nutzer sah die Box. Zu prüfen ist das mit einem normalen Start über „Spielen“.
- Zurückgestellt: Profil (git), Zustand beider Spiele aus der Sicherung, 2 Evidenzzeilen herausgenommen, sauberer
  Build `ded1d83` wieder eingespielt (00:43, Signatur OK). Nichts ging kaputt.
- **Idee des Nutzers (15.11.):** Der Vorhang soll zeigen, dass Nightforge aktiv an der Fehlerbehebung arbeitet.
  Board bei der Diagnose-Session in Auftrag (Zustände des Vorhangs, Umgang mit dem Fehlerfenster, Frage zur Wurzel).

**Teil 2 eingespielt und erster Probelauf, 15.11., 00:19–00:30 (Testbuild `af20360`, mit „Ja, einspielen“ des
Nutzers; Bericht `GameTests/2026-11-15-0020`, je 40 s):** 6 von 6 mit Bild – MGS V (Steam, dxmt, Ø 59),
It Takes Two (Steam, d3dmetal), ABZU (Epic, dxmt -dx11), Mafia II (GOG, wined3d), Valheim (Mac), Rise of the
Tomb Raider (Epic, erster Start überhaupt: Startplan „d3dmetal, dxmt, dxvk; now d3dmetal, its files show
DirectX 12 …“, am Launcher-Fenster vorbei mit `-nolauncher`, Bild nach 19 s).

- **Gesehen, E1:** Jede `started`-Zeile der Evidenz trägt `recipe` (arguments, avx, dllOverrides, graphics,
  runtimes); die Starts gehen wie vorher, „Game settings as the prefix has them: no regedit“.
- **Gesehen, E5:** Jeder Start trägt die Kanäle (3842 `trace:loaddll`-Zeilen in 6 Starts, +608 KB); Steam
  startete für MGS V einmal neu. Ein Fehlerfenster kam nicht vor.
- **Nicht gesehen:** E2 (fehlende Laufzeit, Hogwarts ohne Profil), E3 (It Takes Two mit Testprofil), E4 (anderes
  Rezept), E6 (Blick für den bewährten Weg), ein Start auf DXVK (The Forest ist gelöscht, OxyRail bräuchte ein
  Update). Anleitung: Notizordner `closer-look/live-pruefung-schritt-e.md`.
- [x] (erledigt: 15.11. 21:03: 21 von 21 ohne zweiten Anlauf, 389cb19, geprüft 20.12.) **ABZU braucht zum dritten Mal in Folge zwei Anläufe** (14.11. 20:14, 15.11. 00:24; am 14.11. 18:43 nicht).
  Mit den Kanälen jetzt lesbar: Der erste Anlauf endet still, ohne Fehlerzeile, nach dem Laden von
  `explorerframe.dll` (101 Bibliotheken); der zweite lädt danach `cryptnet.dll`, `rtworkq`, `mfplat`,
  `mfreadwrite`, `XAudio2_7`, `mmdevapi` und die Vorbis-Bibliotheken (112). Es greift der alte Zweig „ended in
  its first seconds … started once more on it“, ohne Diagnose. Beide Anläufe liegen im Notizordner
  (`closer-look/live-2026-11-15-abzu-anlauf-1.log`, `-2.log`). Für die Diagnose-Session.
- Während des Laufs kam einmal Google Chrome nach vorn (der Nutzer war am Mac); der Vorhang ging hoch und
  wieder herunter, der Test lief weiter.

**Schritt E, Teil 2 ist im Testzweig (15.11., 00:14, Zusammenführung `7d12b51`):** E1 bis E5 und die Logik von E6
in neun Commits der Diagnose-Session. Kette des Koordinators grün: 119 Testreihen, 273 pytest. **Nicht
eingespielt, live nichts gesehen.** Nach dem Einspielen (OK des Nutzers) live: E2 mit einem Spiel mit fehlender
Laufzeit und Hogwarts ohne Profil, E3 mit It Takes Two und einem Testprofil, dazu ein gewöhnlicher Start je Weg.
Die zwei Oberflächen von E6 (Frage zur Wurzel, Vorhangzeile) warten auf ihr Board.

**Neuinstallation und ein Laufwerk mit Spielen (Frage des Nutzers, 15.11.; aus dem Code gelesen, nicht live
probiert):** Nightforge übernimmt die Spiele auf dem Laufwerk nicht von selbst.

- [x] (erledigt: 44a33fb5, DriveTakeover (claude/sad-nightingale-196da3), geprüft 20.12.) **Steam (Windows):** Installiert ist, was in Steams `libraryfolders.vdf` steht (`LibraryScanner.libraryFolders`,
  `Library.swift`). Die Liste einer frischen Installation kennt die Bibliothek auf dem Laufwerk nicht.
  `SteamLibraries.ensure` trägt sie mit den Spielen ein, die schon dort liegen – wird aber nur beim Laden oder
  Verschieben auf das Laufwerk gerufen (`DriveMoves.swift`). `watchDrives` lädt beim Anstecken nur neu. Folge:
  Alle Steam-Spiele des Laufwerks stehen als „nicht installiert“ da, bis der Spieler irgendein Steam-Spiel auf
  dieses Laufwerk lädt; dann kommen alle zurück, ohne neu zu laden (`requestDownload` lässt ein vorhandenes
  Manifest stehen). Steam für Mac ebenso über seine eigene Liste.
- [x] (erledigt: 44a33fb5, DriveTakeover (claude/sad-nightingale-196da3), geprüft 20.12.) **Epic:** Installiert ist, was in legendarys `installed.json` in Nightforges Daten steht; nach der
  Neuinstallation leer. Nichts ruft `legendary import`. Lädt der Spieler das Spiel erneut auf das Laufwerk,
  geht `legendary install --base-path` in den vorhandenen Ordner (ungeprüft: vermutlich lädt es alles neu).
- [x] (erledigt: 44a33fb5, DriveTakeover (claude/sad-nightingale-196da3), geprüft 20.12.) **GOG:** Nightforges eigene `GOG/installed.json`; nach der Neuinstallation leer, nichts liest die Ordner.
- In Einstellungen › Speicher steht das Laufwerk mit seinem Balken, aber ohne Spiele.
- Vorschlag (eigene Session, Karte gestellt): ein Laufwerk mit „Nightforge Games“ beim Anstecken und beim Start
  wiedererkennen und übernehmen, je Laden, ohne neu zu laden; Hinweis an den Spieler erst als Board.
**Neuinstallation und ein Laufwerk mit Spielen (Frage des Nutzers, 15.11.):** gebaut auf
`claude/sad-nightingale-196da3` (Commits ab `ff7c884`), mit Tests, **nicht live gelaufen und nicht eingespielt**.
Anleitung für die Live-Prüfung: `docs/LIVETEST-LAUFWERK.md`. Board: https://claude.ai/artifact/TyJ67wguhLXYyxdNBtNccJ
(Quelle `docs/entwuerfe/LaufwerkUebernahme.dc.html`).

- [x] **Befund nachgelesen, zwei Korrekturen.** Steam und GOG wie notiert. Epic: legendary legt im Spielordner nichts
  Eigenes ab – ein `.egstore` gibt es nur, wo die Spieldateien eines mitbringen (auf „Games“ bei einem von neun) –,
  welcher Ordner welches Spiel ist, sagt erst die Liste des Kontos (Epics Ordnername je Spiel). gogdls `import`
  trägt nichts ein, es liest nur die `goggame-<id>.info` und fragt GOG nach dem Versionsnamen.
- [x] **Erkennen** (`DriveFinds.swift`, rein): was auf dem Laufwerk liegt, aus dessen Dateien allein, und was davon
  Nightforge nicht kennt – zu übernehmen oder wartend, mit Grund. `tests/DriveFindsTest`.
- [x] **Übernehmen** (`DriveTakeover.swift`, dazu je ein Abschnitt in `EpicStore.swift`, `GOGStore.swift`), ohne
  Download, ohne etwas auf dem Laufwerk zu ändern: Steam und Steam für Mac über `SteamLibraries.ensure` bei gestopptem
  Steam, eingereiht wie jeder Steam-Start; Epic über `legendary import` (aus der mitgelieferten 0.21.1 gelesen: braucht
  Anmeldung und Netz, holt das Manifest, prüft Programmdatei und Dateien, endet auch nach einer Weigerung mit 0 –
  darum entscheidet legendarys Liste); GOG als Eintrag in Nightforges `GOG/installed.json`. Nur Spiele des
  angemeldeten Kontos; ein Epic-Download, der abbrach (legendarys `tmp/<App>.resume`), und ein GOG-Download mit
  `.gogdl-resume` bleiben dem Download. `tests/DriveTakeoverTest` (leeres HOME, Ersatz-legendary).
- [x] **Wann:** einmal nach dem Start, nach dem Anstecken, und sobald etwas Wartendes dran sein könnte (Spiel,
  Download oder Umzug vorbei; Steam eingerichtet; Laden angemeldet; Liste des Ladens da). Eine Zeile in
  `LibraryModel.swift` (`lookAtDrives()` in der Schleife, die die laufenden Spiele beobachtet).
- **Was der Testbau auf „Games“ fände (15.11., nur gelesen):** 8 Steam-Spiele (eines halb geladen), 5 für Steam für
  Mac, 9 Epic-Ordner, 1 GOG-Spiel – alle bekannt, also nichts zu tun und nichts wartend. Derselbe Stand ohne Nightforges
  Listen, alle Läden angemeldet: alle 23 werden erkannt, kein Ordner bleibt übrig.
- [x] **Der Nutzer wählte A („A, eine Zeile“, 15.11.), gebaut:** nach einer Übernahme einmal je Laufwerk die Zeile
  „14 Spiele auf „Games“ sind wieder da“ (Toast, nicht über dem ersten Start); in Einstellungen › Speicher beim
  Laufwerk und unter Läden je Laden eine Zeile mit „Anmelden“ (Epic, GOG) oder „Einrichten“ (Steam für Mac, ohne
  Spiel: der Dialog nennt das erste Mac-Spiel des Laufwerks), mit Pad-Fokus. Der Dialog „Laufwerk vergessen“ sagt nicht
  mehr „gilt als neues Laufwerk“, sondern dass die Spiele ohne Download wiederkommen. Nicht live: ob das Blatt von
  Steam für Mac nach dem Schließen der Einstellungen (400 ms) sicher erscheint.
- [ ] (ansehen) **Live prüfen** nach `docs/LIVETEST-LAUFWERK.md`: Teil A im leeren HOME mit einem Disk-Image (dort sieht die
  Übernahme nur Disk-Images an, nie ein echtes Laufwerk); Teil B der echte Fall über „Laufwerk vergessen“ – ändert
  Nightforges echte Listen, also die Entscheidung des Nutzers.
- [ ] (später) **Offen, gelesen und nicht belegt:** (1) Epic trägt nach dem Import den neuesten Stand ein, auch wenn die
  Dateien älter sind, und merkt das Spiel zur Prüfung vor; ob Nightforges „Aktualisieren & Spielen“ damit richtig
  umgeht, ist nicht gelaufen. (2) Ein Epic-Download, dem unter 5 % fehlen, gilt nach dem Import als installiert.
  (3) GOG: gogdl fehlt nach der Übernahme das gespeicherte Manifest; das nächste Update lädt vermutlich alles.
  (4) Ob die auslösende Schleife schon während der ersten Einrichtung läuft.
- Vorschlag für später: Beim Laden auf ein Laufwerk einen Merkzettel dazulegen (Epic: App-Name und Stand, GOG: gogdls
  Manifest). Dann wäre die Übernahme genau und ginge für Epic auch ohne Netz. Nicht gebaut – es schreibt bei jedem
  Download auf das Laufwerk und will eine eigene Entscheidung.
- In Einstellungen › Speicher steht das Laufwerk nach der Übernahme wieder mit seinen Spielen.

**Entschieden vom Nutzer, 15.11. kurz nach Mitternacht:** „aber das menü sagt halt echt nichts aus über die
leistung im spiel“ – die FPS-Werte des Spieletests (Vorspann, Menü) belegen den Start, nicht die Leistung. Ein
Leistungswert ist nur einer, der beim Spielen gemessen wurde. Zum Mitschreiben beim normalen Spielen: „ja aber
nur für unsere tests. im fertigen build soll kein tracking laufen“.

- [x] (erledigt: 3c4981c und fed6e700, gameTest.measurePlay, geprüft 20.12.) **Messen beim Spielen, nur als Testschalter** (Auftrag an die Läuft-Liste-Session, nach der sample-Regel):
  versteckter Schalter in den Defaults, ohne ihn schreibt kein Start etwas mit (Test), nichts verlässt den Mac;
  Leser für eine normale Spielsitzung, der Anfang bleibt weg (Regel als Vorschlag); WineD3D über Wines
  fps-Kanal. Zeilen in `LibraryModel.swift`/`Engine.swift` kommen als Patch nach Teil 2 von Schritt E.
- [x] (erledigt: ce7647c, scripts/laeuft-liste.py trennt „Start geprüft“ und „im Spiel gemessen“, geprüft 20.12.) **Listen umstellen:** Werte des Spieletests unter „Start geprüft“, nicht öffentlich als FPS; Abhakliste mit
  zwei getrennten Aussagen („Start geprüft“, „im Spiel gemessen“). Die Landingpage bekommt FPS nur aus Messungen
  beim Spielen.
- Der Nutzer löscht acht Spiele schon jetzt, wenn ihm „startet sauber“ genügt (Guardians, Just Cause 4, Control,
  Dishonored, Alan Wake, Frostpunk, Batman, The Forest). Behalten für Prüfungen: Hogwarts und It Takes Two
  (Schritt E live), MGS V (Frage zur Wurzel), Wukong Benchmark (Limit auf D3DMetal), Mafia II (Ruckeln, Ton).

**Stand 14.11., 23:50:** Der zweite Commit der Läuft-Liste-Session (`15bc24a`: der Bericht des Spieletests nennt
für D3DMetal „keins möglich (verlangt: 60 FPS)“; Regeln und drei Vorschläge in `docs/LAEUFT-LISTE.md` Abschnitt 9,
Punkte 10 bis 12) ist geprüft (GameTestTest grün) und im Testzweig (`35e3c1b`).

- **Entschieden vom Nutzer („Ja, weglassen“):** Der Spieletest nimmt bei Spielen mit eigenem Cheat-Schutz kein
  `sample` mehr. In Arbeit bei der Läuft-Liste-Session: Feld im Profil, gesetzt für Overwatch; die einzige
  Stelle, die `sample` aufruft, ist `GameTestRun.swift:655`.
- **Overwatch, genauer:** Das HUD-Protokoll fehlte, weil das Fenster des Spiels nie auf dem Bildschirm war (von
  der Session mit einem eigenen Metal-Programm belegt: nie gezeigtes Fenster, 360 Frames, 0 Zeilen). Der Vorhang
  hatte also recht: Das Spiel zeichnete, aber ohne sichtbares Fenster. Verlangt waren 40 FPS, DXMT zählte 50.
  Am 7.11. lief es. Offen, wer das klärt (nach Schritt E; kein sample, kein winedbg).
- **D3DMetal auf 60 halten, drei Wege, nichts gebaut** (**Stand 8.12.: gebaut seit 0.3.5**, Weg A als Takt in
  `hide-steam-dock.dylib` statt in `winemac.so`: `wrapper/d3dmetal-pace.m`, `D3DMetalPace.swift`, nicht für Spiele mit
  Cheat-Schutz): A Takt in `-[WineMetalLayer nextDrawable]` im
  Mac-Treiber von Wine (Patch für `enginefix`, etwa ein Tag mit Engine-Build und Probe; empfohlen), B Bildschirm
  für die Dauer des Spiels auf 60 Hz (hält nur Spiele mit VSync: Control ja, Wukong nicht), C DXMT statt
  D3DMetal, wo ein Spiel dort läuft.
  **Entschieden vom Nutzer, 14.11. („Ja, nach Schritt E“): Weg A wird gebaut, nach Schritt E.** Zuerst eine
  Stunde den Quelltext von `WineMetalLayer` lesen (noch ungelesen), dann der Patch für `enginefix`, Engine-Build
  und Probe mit dem Wukong-Benchmark (Ø 201 ohne Sperre). Der Engine-Build braucht das OK des Nutzers für den
  Workflow; der Quelltext des Patches wird wie bei `enginefix` offen gelegt (LGPL).
- Danach an die Reihe (Protokollzeile erledigt 5.12., siehe „Ehrliche Zeile für D3DMetal“): die Protokollzeile „none possible on D3DMetal (asked 60 FPS)“ in `LibraryModel.swift`,
  `GameLog.d3dMetalStart` und der Kommentar in `Engine.swift` (erst nach Teil 2 von Schritt E, dieselben Dateien);
  Left 4 Dead 2 mit `-novid` über das Profil neu messen.

**Stand 14.11., 23:30:** Um etwa 21:20 traf das Nutzungslimit beide Sessions, seit 23:20 arbeiten sie wieder
(Diagnose-Start an Teil 2 von Schritt E, bisher kein Code; Läuft-Liste am Rest ihrer vier Punkte: Abschnitt 9,
Vorschlag für ein Limit auf D3DMetal, die Anzeige bei Overwatch). Die Listen-Korrektur `ce7647c` ist geprüft
(pytest 273) und im Testzweig (`4c8c392`), die Listen neu erzeugt: **13 fertig (402,2 GB), 10 offen, 1 von Hand.**
Left 4 Dead 2 ist wieder offen (starrer Wert). Neu geladen und offen: Rise of the Tomb Raider (Epic, 38,6 GB),
noch nie gestartet. Eingespielt bleibt `c453e40`; der Mac läuft seit dem Abend auf Akku (Messungen zählen so
nicht). Offen beim Nutzer: `sample` bei Spielen mit Cheat-Schutz, Mac-Fassungen (Probe mit Valheim).

**Schritt E, Teil 1 ist im Testzweig (14.11., 21:13, Zusammenführung `dd99a43`):** Kette grün, 119 Testreihen
(neu: StartRecipeTest), 271 pytest. Nichts außerhalb der eigenen Dateien ruft `NextStart`,
`StartRecipe.Learned` oder `LaunchHealth.ownQuestionWasAChoice` auf (nachgesehen). Nicht eingespielt: Der
Testbuild auf dem Mac bleibt `c453e40`, weil sich am Verhalten nichts ändert. Teil 2 (die Startschleife
verdrahten) wartet auf die vier Entscheidungen des Nutzers (Entwurf 3.3).

**Entschieden vom Nutzer, 14.11. abends („Ja, wie empfohlen“), Entwurf 3.3 › Entscheidungen:**
1. Ein bewährter Weg, der wieder scheitert, bekommt den genaueren Blick: ein stiller Start mehr im selben
   „Spielen“, einmal je Spiel und Engine-Stand.
2. `untrusted-root` wird eine Frage an den Spieler, nur für eine Wurzel, die `WindowsRoots` mit festem
   Fingerabdruck kennt. Board zuerst. Jede weitere Wurzel in `WindowsRoots` braucht weiter das OK des Nutzers.
3. Alle Starts tragen `+pid,+loaddll,+msgbox`.
4. Vorhang beim Start auf demselben Weg: Vorlage A („Noch ein Versuch …“). Board zuerst.
Teil 2 (E1 bis E5 verdrahten, E6 mit Boards) ist an die Diagnose-Session gegeben.

**Messlauf gestartet, 14.11., 19:41 (Testbuild `c453e40`, Bericht `GameTests/2026-11-14-1941`):** 20 von 24
geladenen Spielen, 190 s je Spiel, am Netzteil, mit `wineDebug` `+fps,+pid,+loaddll,+timestamp` für die
WineD3D-Spiele. Im Build: die Abendrunde des Erlebnis-Audits (E4, E8, Beenden an jedem Blatt vorbei, Testreihen
schreiben nicht mehr ins echte Protokoll) und der Leser für Wines fps-Kanal; Kette 118 Testreihen, 271 pytest.
Danach: Bericht lesen, `python3 scripts/laeuft-liste.py`, die erste echte fps-Zeile an die Läuft-Liste-Session.
Schritt E, Teil 1 (`claude/diagnose-start-033-92f729`, `d0d6e22`) ist gebaut und wartet auf Prüfung und
Zusammenführen nach dem Lauf; dazu vier Entscheidungen des Nutzers (Entwurf 3.3) und die Frage, wie Mac-Fassungen
gemessen werden (Probe mit Valheim oder „nur der Start zählt“).

**Stand 14.11., 19:15:** Die Abhak-Regel („einmal sauber gemessen bleibt abgehakt“) ist im Testzweig (`70b38c1`,
pytest 270). Der Messlauf startet, wenn der Nutzer schlafen geht (er sagt Bescheid; Bildschirm entsperrt, Netzteil).
Drei Sessions arbeiten, jede in ihren Dateien:

- **Läuft-Liste:** FPS für WineD3D über Wines Debug-Kanal `fps` (in winecx 4.7.3 vorhanden: `wined3d.dll` trägt
  `%p @ approx %.2ffps`), eingeschaltet über den vorhandenen Schalter `wineDebug` (`+fps,+pid`); Leser, Bericht,
  Regeln. Muss vor dem Messlauf eingespielt sein. Dazu eine Einschätzung, ob die Mac-Fassungen messbar sind.
- **Erlebnis-Audit:** E4, E8, Beenden bei offenem Blatt, Testreihe im echten Protokoll (`Engine.swift`,
  `LibraryModel.swift` außerhalb der Startschleife, `Quit.swift`).
- **Diagnose-Start, Schritt E Teil 1:** Plan (Entwurf 3.3) und die reine Logik (Abhilfe auf ein Rezept anwenden,
  Entscheidung nach einem Fehlstart, Beweise je Rezept, Fehlerfenster gegen Frage), noch ohne die Startschleife.
  Teil 2 (Verdrahten) nach dem Zusammenführen des Erlebnis-Audits.

## Läuft-Liste und Abhakliste (14.11., Zweig `claude/laeuft-liste-033-c4dd4a`)

Zweck (der Nutzer, 14.11.): geladene Spiele abhaken und deinstallieren können, sobald ein 100%iger Start und ein
FPS-Wert vorliegen; die FPS-Werte offen auf der Landingpage. Gebaut: `docs/LAEUFT-LISTE.md` (Regeln),
`scripts/laeuft-liste.py` → `docs/laeuft/` (`laeuft.json`, `LAEUFT.md`, `abhakliste.json`, `ABHAKLISTE.md`,
`namen.json`), Spieletest-Bericht im Format 2 (`GameTestMeasure.swift`: Messwerte, Prüfung je Spiel, Größe, Baudatum,
Leseseite für Apples Metal-HUD-Protokoll).

Nachzug am 14.11. (derselbe Zweig): Jeder Start eines Spieletests lässt Apples Metal-HUD die Frames mitschreiben
(`Engine.setFrameLog`, unsichtbar bei ausgeschalteter Leistungsanzeige), `started` nennt Version, Baudatum,
Engine-Teile und Namen, jeder Start schreibt sein Limit und MetalFX als Zeile ins Protokoll, WineD3D meldet seine
Bildrate über Wines fps-Kanal, und der Generator zählt Starts nach ihrem Build. **Messlauf am 14.11.** (Bericht
`2026-11-14-1941`): HUD-Werte für alle zehn Spiele mit Bild auf D3DMetal, DXMT und DXVK, fps-Kanal-Werte für alle fünf
WineD3D-Spiele. Seitdem sagt die Liste, was das Limit mit einer Zahl gemacht hat (`limitState`: hält, erreicht nicht,
greift nicht, kein Limit auf diesem Weg, frei), führt D3DMetal-Zahlen als frei und markiert starre Werte
(Left 4 Dead 2: Ø 24 war der Vorspann) – die zählen auf der Abhakliste nicht. Stand: 13 fertig, 10 offen, 1 von Hand.

**Seit dem 15.11.: Ein Leistungswert ist nur, was beim Spielen gemessen wurde** (der Nutzer: Das Menü sagt nichts
über die Leistung im Spiel; mitschreiben nur für unsere Tests, im fertigen Build kein Tracking). Gebaut: der
versteckte Schalter `gameTest.measurePlay` (ein Start über „Spielen“ schreibt dann das HUD-Protokoll mit, sonst nie), der
Leser für eine Spielsitzung im Generator (ohne die ersten 5 Minuten und die letzte, mindestens 10 Minuten; auf dem
Protokoll des Messlaufs dieselben Zahlen wie der Bericht), und Liste wie Abhakliste mit zwei getrennten Aussagen:
„Start geprüft“ (mit dem Wert des Spieletests als Nebenangabe „in den ersten Minuten“) und „im Spiel gemessen“.
Stand: 0 im Spiel gemessen, 19 Start geprüft (547,6 GB), 3 Start offen, 1 von Hand.

Als Nächstes (Anfang jeweils `docs/LAEUFT-LISTE.md`):

- **Play-Zeile in `LibraryModel.swift`** (Abschnitt 9, Punkt 14, Patch steht dort): Ohne sie fehlen Netzteil und Last
  im Protokoll, und ein beim Spielen gemessener Wert zählt nicht; WineD3D-Sitzungen lassen sich nicht zuordnen.
  Danach eine erste Sitzung von 16 Minuten und mehr live (Abschnitt 6, „Beim Spielen messen“).
- **Release-Build ohne den Schalter** (Punkt 16): `NIGHTFORGE_RELEASE` in `build.sh` und `release.yml` setzen – der
  Code ist vorbereitet, gesetzt ist die Flagge noch nirgends.
- **WineD3D beim Spielen** (Punkt 15): heute `wineDebug` von Hand; empfohlen ist, dass der Schalter den fps-Kanal für
  WineD3D-Starts selbst setzt (`Engine.swift`, `LibraryModel.swift`, derselbe Bau wie für den Spieletest).
- **D3DMetal auf 60 halten** (Stand 8.12.: gebaut seit 0.3.5 in `wrapper/d3dmetal-pace.m`, `D3DMetalPace.swift`; Abschnitt 9, Punkt 10; der Nutzer legt Wert auf die Sperre): Apples D3DMetal 3.0 hat
  keinen Schalter für die Bildrate. Empfohlen: Takt in `-[WineMetalLayer nextDrawable]` des Mac-Treibers
  (`winemac.so` aus dem winecx-Quelltext, in den Teil `enginefix`), vorher den Quelltext der Klasse lesen; daneben
  DXMT für Spiele, die dort belegt sind. Bis dahin: Protokollzeile in `LibraryModel.swift` und `GameLog.d3dMetalStart`
  ehrlich machen, den Kommentar in `Engine.swift` berichtigen (Liste und Bericht sind es schon).
- **Kein `sample` bei Spielen mit Cheat-Schutz** (Punkt 13, gebaut am 15.11. nach der Entscheidung des Nutzers):
  Profilfeld `ownAntiCheat` (gesetzt für Overwatch), der Spieletest hängt dann nichts an den Prozess und sagt es im
  Bericht (`noSample`). Die Profilliste (`profiles/profiles.json`) ist von Hand ergänzt und trägt einen neuen
  Stempel; **signiert wird sie beim Release** (der Nutzer). Vorgeschlagen, nicht gesetzt: Left 4 Dead 2,
  Counter-Strike 2, Team Fortress 2, Dota 2 (VAC), Diablo IV – der Nutzer entscheidet, mit Beleg.
- **Offen aus dem Messlauf:** `-novid` für Source-Spiele über das Profil prüfen; der Spieletest setzt den fps-Kanal
  selbst, nur für WineD3D-Starts.

Zu entscheiden (der Nutzer):

- **Stufen:** Zählt „vor der Aufzeichnung bestätigt“ (`known`, 8 der 15) als „läuft“, oder erst ein `worked` mit Datum?
  Und: ABZU steht unter „startet“, weil Nightforge die Bestätigung am 10.11. zurückzog – so lassen?
- **100%iger Start:** Reicht die Regel aus Abschnitt 4 (jüngster Start, erster Weg, bestätigt)? Zählt ein Start von
  Hand aus der Evidenz, obwohl Handgriffe dort nicht aufgezeichnet sind?
- **Freie Zahlen:** Zusätzlich zu „hält 60 FPS“ ein Durchgang ohne Limit („Scharf & flüssig“ aus) für die Seite?
- **Seite:** Board für die Landingpage (Vorschlag Abschnitt 7): unter Limit „hält 60 FPS“ plus langsamstes Bild, frei
  gemessen als eigene Zahl, nur Werte mit vollständigen Bedingungen.
- **Schwellen:** „Limit greift nicht“ ab Ø über 105 % des Limits, „starr“ ab tiefsten zehn Sekunden bei 95 % des
  Schnitts über mindestens 60 s (Abschnitt 3) – beides Vorschläge.
- **Regel fürs Messen beim Spielen:** erste 5 Minuten und letzte Minute weg, mindestens 10 Minuten dazwischen – so
  lassen? Und der Wortlaut der Abhakliste („Start geprüft“, „Start geprüft und im Spiel gemessen“, „Start offen“,
  „nein: …“ statt „fehlt“).
- **Abhakliste im Repository?** Sie nennt alle geladenen Spiele dieses Macs mit Größe (keine Pfade, keine Laufwerks-
  namen) und veraltet mit jedem Deinstallieren. Behalten, oder nur lokal erzeugen?
- **Overwatch:** steht unter „läuft“ (Weg vor der Aufzeichnung bestätigt, Bild in 1 von 5 Spieletests); ob es
  Anti-Cheat hat, ist für es nicht aufgezeichnet. Braucht die Liste eine von Hand gepflegte Hinweis-Datei?
- **Community-Beiträge:** Die Evidenz „bleibt auf dem Mac“. Ein Export, den der Spieler selbst auslöst – ja oder nein
  (Abschnitt 8)?
- **Engine-Build:** gezeichnete Auflösung unter DXMT und eine eigene Zählung für WineD3D (die Leistungsanzeige liefert
  dort nichts) – lohnt das einen Build? Oder gelten WineD3D-Spiele ohne FPS-Wert als abhakbar?
- **Stufe „startet“:** Seit dem 14.11. bleibt ein Bild ein Bild; spätere Starts ohne Bild stehen als Hinweis dabei
  (wie bei der Abhakliste ein späterer Fehlstart). Vorher entschied der jüngste Lauf. So lassen?

## Erlebnis-Audit (14.11., Zweig `claude/erlebnis-audit-033-0f5292`, `docs/AUDIT-ERLEBNIS-0.3.3.md`)

Sechs Fehler behoben (im Testbuild `ed9b785`): Hinweisleiste nennt, was A tut (E1), Bildschirmtastatur schließt mit ihrem
Controller (E2), Overlay geht mit dem Spiel (E3), Meldung bleibt nicht mehr stehen (E5), keine Battle.net-Speicherzeile in
„Willkommen zurück“ (E6), offene Felder haben die Tasten (E7).

**Nachtrag vom Abend (auf `5cf8e12`, noch nicht im Testbuild):**

- **Komponenten nach dem Aufwachen (E4):** Die Liste wird nach dem Aufwachen wirklich neu gefragt, ihre Pakete warten in
  `Components/.ahead` und gelten erst, wenn alle da sind (`ComponentStore.askAgain`, `fetchAhead`, `adoptWaiting`).
  Live offen: der echte Wechsel einer Engine im laufenden Nightforge (Live-Prüfung 7 im Bericht).
- **Update-Sperre unter einem Spiel oder Umzug (E8):** `Updater.hold`.
- **Beenden bei offenem Blatt (E12):** `closeAllSheets` kannte die Vollbild-Frage und die Rückfrage des kleinen Menüs
  nicht; das Beenden schloss nur einmal und gab nach zwei Sekunden auf. Jetzt: alle Blätter, erneut alle halbe Sekunde,
  und Nightforge geht, sobald keins mehr steht (zehn Sekunden lang). Das Protokoll nennt das Blatt beim Namen. Welches
  Blatt es am 14.11. war, ist nicht belegt (am ehesten die Vollbild-Frage); der hängende dritte Versuch auch nicht.
- **Testreihen schreiben nicht mehr ins echte `wine.log` (E13):** `GameLog.writes`.
- **`ModelFlowsTest`** wartet auf die Suchleiste statt 80 ms (war einmal grundlos rot).

Offen:

- **Fürs Board:** A auf dem Suchfeld öffnet die Bildschirmtastatur (E9); A auf einem laufenden Download auf der
  Startseite zeigt die Downloads (E10).
- **Frage:** `GlassSpinner` zeichnet mit Bildschirmfrequenz (`Glass.swift:473`): mit Instruments messen, bevor es jemand umbaut.
- **Später:** die Hinweisleiste als Regel mit Matrix-Reihe; eine Regel für Tastatur und Pad („was offen ist, hat die
  Eingabe“, heute zweimal von Hand: `PadRules.back` und `InputRouter.handleKey`); die Blätter aus einer Liste im Modell;
  jede Testreihe in einem eigenen Zuhause (`CFFIXED_USER_HOME`), `SteamSwitchTest` ausgenommen.
- **Zehn Live-Prüfungen** im Bericht, 7 bis 10 für den Nachtrag.

## Smarte Startlogik (9.11., Zweig `claude/start-logik-033`)

Grund: Von vier neuen Spielen am Testabend kam keines beim ersten Mal ins Spiel. Gebaut: `StartRules.swift`, `StartEvidence.swift`.

- **Erste Wahl:** eigenes Profil, dann bewiesener Weg, dann Highball, dann AppleGamingWiki (auch unklare Fälle, der neueste gute Bericht zählt), dann die Dateien. DirectX 12 ohne bekannten Schalter und „Dateien sagen nichts“ starten zuerst auf D3DMetal. Bewiesene Wege bleiben.
- **Dateien:** Zeigt die Importliste nichts, wird der Programmtext gelesen (`ProgramText`).
- **Fehler lesen:** Unreals Absturzberichte auch aus `AppData/Local`, ein abgelehnter Schalter springt direkt zum Weg ohne ihn, der Crash-Reporter hält den nächsten Weg nicht mehr auf.
- **Protokoll:** `start-evidence.jsonl` je Versuch; „First starts so far“ steht im Log. Bleibt auf dem Mac.
- **Highball:** `reported` in `profiles.json` (CC0), nur Grafikweg; `profiles.yml` holt die Liste.

- **Kein Bild heißt nicht gestartet:** Ein unbewiesener Weg wird bis zum ersten Bild beobachtet. Endet er ohne Bild oder hängt (90 s ohne Arbeit, höchstens 270 s), kommt der nächste (`PictureWatch`). Nicht bei fremden Launchern und Anti-Cheat; die Zeit offener Fragen zählt nicht.

- **Testabend 9.11. spät (Build 4cea416), gebaut:**
  - Guardians of the Galaxy: Das eigene Startfenster (Spielen/Optionen/YouTube, 790×445) zählte als Bild, der Vorhang
    ging, das Pad erreichte es nicht. `gotg.exe` kennt `-nolauncher`: `ProgramText.launcherSwitch` liest den Schalter
    aus dem Programm, er geht bei jedem Start mit (kein eigener Weg). Danach lief es im Fenster 1280×720: Das Spiel hatte
    beim ersten Start selbst `Fullscreen=0` in `HKCU\Software\Eidos Montreal\Guardians of the Galaxy` geschrieben.
    `GameResolution.screenKeys` macht solche Schlüssel (Eidos Montreal, Crystal Dynamics, Square Enix) beim ersten Mal
    Vollbild in Bildschirmgröße; danach bleibt ein Fenster das des Spielers (`resolutionScreenKeysFitted`). Seit 22.12. erst nach einem Bild (`resolutionScreens`).
  - Hogwarts Legacy: Unreals Treiber-Warnung kam trotz `r.WarnOfBadDrivers=0`: Das stand nur im Spielordner, Hogwarts
    liest `AppData/Local/HogwartsLegacy/Saved/Config/WindowsNoEditor`, und sein Programm heißt nicht `-Shipping`.
    `Engine.unrealUserConfigs` schreibt jetzt auch dorthin (vor dem ersten Start beide Ordner).
  - Live bestätigt im Nachttest 10.11. (fd58000): Guardians ohne Startfenster, Vollbild 1512×982 (`Fullscreen=1` in user.reg);
    Hogwarts ohne Warnung (`r.WarnOfBadDrivers=0` in AppData/…/WindowsNoEditor/Engine.ini).
- **Offen vom selben Abend:**
  - It Takes Two: ~~stiller Fehlstart~~ behoben in 0df3c58, live bestätigt 10.11. (Bild auf D3DMetal nach 84 s, beim
    zweiten Mal 37 s, `worked` in der Startevidenz). Ursache: Alle acht Absturzberichte seit 9.11. zeigen
    PhysXUpdateLoader64 → nvapi64 → Adresse 0, auf jedem Weg. Den Loader bringt die PhysX System Software mit, die seit
    31.10. für Mafia II im Prefix liegt; `Engine.physXUpdateLoaderOff` schaltet ihn für Spielprogramme ab (Mafia II hat
    weiter Bild). `ShowInterstitials` hing im Nachttest nicht mehr (Antwort in derselben Sekunde). daaf05f: Das `-dx12`
    des Profils ging auf DXMT und DXVK mit („-dx12 -dx11“), jetzt nur auf dem Weg des Profils.
  - „Composited“ in Rot bei D3DMetal (Hogwarts, Guardians): bekannt, D3DMetal zeichnet ohne Retina in halber
    Pixelzahl (siehe Direct-Ziel).
  - Pad im Spiel: Der Nutzer konnte „das Controller-Menü“ bei Hogwarts nur mit der Maus bedienen. Noch klären, ob
    Nightforges Overlay oder das Menü des Spiels gemeint ist (Log: Overlay kam dreimal, `back` zweimal).
- **Nachttest 10.11. (fd58000, dann 0df3c58), Bericht `docs/spieletest/2026-11-10.md`:** 15 von 18 mit Bild.
  - ABZU: sporadisch ohne Fenster (2 von 7 Starts in der Nacht, beide in langen Läufen; nachgestellt mit Steam an/aus,
    nach L4D2 und nach It Takes Two: immer Bild). DXMT meldet sich in den Fehlschlägen gar nicht, das Spiel endet vor
    Direct3D und schreibt nur seine INIs. Der Nutzer, 10.11.: „Ja, wiederholen“ → 03f3c2a
    (`LaunchHealth.startsAgainQuietly`): Ein bestätigter Weg, der früh ohne Bild, Absturz und Grafikfehler endet, startet
    einmal still neu; nicht bei eigenem Launcher oder Anti-Cheat. Eingespielt 10.11. 20:00, live noch nicht gesehen
    (Protokollzeile „started once more on it“).
  - GTA V Enhanced (3240220) steht nicht als BattlEye-Spiel in profiles.json (nur 271590 und Epic); der Test startete
    PlayGTAV.exe, ein 332×134-Fenster wartete 5 min. Der Nutzer, 10.11.: „Nein, so lassen“ – Enhanced bleibt ohne
    Anti-Cheat-Eintrag (wie am 9.11. entschieden). Offen bleibt, was das Fenster sagt (Rockstar-Launcher).
  - Hogwarts: Das Overlay „startet nicht?“ kam beim ersten D3DMetal-Start nach 60 s (`curtainPatience`), Bild kam
    nach 80 s (Shader). Für die Ladescreen-Session: Geduld beim ersten Start eines Weges länger, oder an CPU-Last messen.
  - Der Spieletest bestätigt nie einen Weg: `LaunchHealth` braucht FPS-Zeilen oder 180 s mit Bild, der Test spielt 60 s.
    D3DMetal-Spiele bleiben so unbestätigt. `gameTest.playSeconds` ≥ 190 für Erststarts, oder der Test spielt bis zur
    Bestätigung.
  - `open -b` startete das Release aus /Applications statt des Testbuilds: Testläufe immer per Pfad starten.

- **Startrezept und Lernkreislauf (Entwurf 10.11., `docs/ENTWURF-STARTREZEPT.md`):** ein Rezept statt Grafikweg-Leiter,
  Diagnose-Tabelle mit Minidump-Leser, Lernen nach Steckbrief. 11.11.: A (jeder Start bekommt einen Ausgang) und Stufe 4 in erster Form (Leiter nach
  Beweisen gleicher Sorte) gebaut und eingespielt (4d7806c, Entwurf 3.2); C (genauerer Blick) und D in erster Form
  gebaut am 14.11., siehe den nächsten Punkt; E Rezept als Startgrundlage: Teil 1 (reine Logik) gebaut am 14.11., das Verdrahten ist offen, siehe den übernächsten Punkt. Stufe 1 und 2 gebaut am 10.11. (Steckbrief und Rezept in der Evidenz;
  Minidump-Leser und Diagnose im Protokoll, noch ohne Wirkung auf den Start). Nächste Entscheidung: Stufe 3, die Diagnose
  ändert das Rezept (Vorschlag: vorher ein paar Tage Evidenz sammeln). Eingespielt als 988e721, live gesehen: Evidenzzeile
  von It Takes Two mit Steckbrief `unreal 4.26` und vollem Rezept.

- **Genauerer Blick (Schritt C, 14.11., Zweig `claude/diagnose-start-033-92f729`, eingespielt als `ed9b785`, live geprüft am 14.11. – siehe „Live-Prüfung von Schritt C/D“ oben):** Nach einem
  Fehlstart der Leiter, den die Diagnose nicht erklärt, tragen die folgenden Starts Wines Debug-Kanäle
  (`+pid,+loaddll,warn+debugstr,+wintrust,+chain,+msgbox`); beim letzten Weg startet derselbe Weg einmal still noch
  einmal. Gelesen werden nur die Prozesse des Spiels (`CloserLook.read`). Neue Regeln `untrusted-root`, `signature`,
  `loads-direct3d9`, Auffangzeile `debug-said`; der Text von Meldungsfenstern zählt als Wort des Spiels (erste Form
  von D). Einmal je Spiel und Engine-Stand, nie bei Anti-Cheat. Details im Entwurf 3.2.
  - Gebaut und in Tests geprüft (`CloserLookTest` mit dem echten Protokoll vom 11.11., `StartDiagnosisTest`,
    `EngineLayoutTest`): Leser, Regeln, Entscheidung, `Engine.setCloserLook`/`Engine.wineDebug`.
  - **Live offen:** (1) ein unerklärter Fehlstart, danach die Zeile „nothing explains why it ended“ und ein Start mit
    Kanälen; (2) Steam startet dafür neu, und beim nächsten normalen Start noch einmal ohne Kanäle; (3) Direktstart
    eines Epic- oder GOG-Spiels mit Kanälen, ohne Steam-Neustart; (4) `+msgbox` druckt wirklich den Text eines
    Fehlerfensters; (5) wie groß `wine.log` in einem solchen Start wird (gelesen werden die letzten 4 MB).
    Schnellster Weg zu (1) bis (4): der Testschalter `closerLook` (unten bei Engine-Tests) und ein Spiel, das scheitert.
  - Nicht gebaut: der Blick für einen bewährten Weg, der wieder scheitert (gehört zu E); Fehlerfenster, die kein
    Windows-`MessageBox` sind; die Wurzel trägt niemand von selbst ein (`WindowsRoots`, je Wurzel das OK des Nutzers).
- **Schritt E, Teil 1 (14.11., Zweig `claude/diagnose-start-033-92f729`, noch nicht eingespielt): die reine Logik,
  nichts verdrahtet.** Kein Start läuft anders als vorher. Plan, Ausgänge der Schleife und Schritte E1 bis E6 stehen
  im Entwurf 3.3.
  - Gebaut und in Tests geprüft (`StartRecipeTest` neu, `CloserLookTest` mit Alan Wakes echtem Protokoll vom 14.11.):
    Abhilfe ändert das Rezept (`StartRecipe.Learned`, `StartRecipe.of(way:learned:…)`); die Entscheidung nach einem
    Fehlstart (`NextStart.after`: derselbe Weg mit geändertem Rezept, ein anderer Weg, Aufgeben; höchstens drei Starts
    auf demselben Weg je „Spielen“); das Gelernte als ein Wert (`LearnedFixes.learned`/`keep`); Beweise je Rezept
    (`StartEvidence.Proof.workedWith`, `failedWith`, `holds`; alte Zeilen gelten weiter für ihren Weg); die Regel
    Fehlerfenster gegen Frage (`LaunchHealth.ownQuestionWasAChoice`, `CloserLook.box`, `Reading.endedAtBox`).
  - Maßstab im Test: It Takes Two heilt beim ersten „Spielen“ – ein Fehlstart, derselbe Weg mit dem Loader aus, Bild.
  - Zum Fund „Fehlerfenster zählt als Wahl des Spielers“: Am 14.11. schrieb die Vorhangwache die Zeile; der Start
    selbst nahm das Ende nicht als Wahl, weil `direct3D9Failed` dagegen sprach. Die Lücke bleibt für Fenster ohne
    anderen Befund (Metal Gear Solid V am 11.11.: „closed at a question of its own“ in der Evidenz).
  - **Teil 2 (Verdrahten), E1 bis E3 gebaut (14.11., spät, derselbe Zweig, noch nicht eingespielt, nichts live
    gesehen):** E1 – die Schleife baut je Start ein Rezept, und Prefix, Argumente und AVX lesen daraus; kein Start
    ändert sich. E2 – `NextStart.after` ersetzt die Zweige der Schleife; anders sind nur „alles auf demselben Weg in
    einem Start“ und der Deckel von drei; ein Test hält die Entscheidung gegen die alten Zweige (4.000 Fälle). E3 –
    für Spiele ohne Anti-Cheat wirkt die ganze Tabelle: DLLs aus und derselbe Weg noch einmal, der Weg, auf den ein
    Befund zeigt. Einzelheiten und Abweichungen im Entwurf 3.3 › „Teil 2: Was verdrahtet ist“.
    - **Live zu prüfen** (Anleitung im Notizordner, `closer-look/live-pruefung-schritt-e.md`): E1 jeder Weg einmal;
      E2 ein Spiel mit fehlender Laufzeit, Hogwarts Legacy ohne Profil; E3 It Takes Two mit einem Testprofil, das
      den Loader zurückholt.
    - **Zu wissen:** Die Erststart-Zählung zählt seit E3 Wege statt Starts, auch rückwirkend. Auf D3DMetal nimmt
      `nvidia-interface` einem Spiel DLSS über MetalFX, dauerhaft, bis `learned.dllsOff.<Spiel>` gelöscht wird.
  - **E4 bis E6 gebaut (14.11., nachts, derselbe Zweig, nicht eingespielt, nichts live gesehen):** E4 – ein Weg ist
    für das Rezept bewährt, mit dem er lief; ein Start mit anderem Rezept wird wieder bis zum Bild beobachtet. E5 –
    jeder Start trägt `+pid,+loaddll,+msgbox` (ein Steam-Neustart einmalig), und ein Fehlerfenster zählt als
    Fehlstart. E6 – ein bewährter Weg, der ohne Erklärung wieder endet, startet einmal still mit den Kanälen und
    behält seinen Platz; was auf ein Ja oder Nein zur Wurzel folgt, ist entschieden, aber niemand fragt.
    - **Live zu prüfen:** E4 ein bewährtes Spiel nach einer Profiländerung; E5 der eine Steam-Neustart, Alan Wake
      auf D3DMetal (Fehlerfenster → Fehlstart → Wines Direct3D), The Forest (Beenden in Unitys Fenster bleibt die
      Wahl des Spielers); E6 ein bewährtes Spiel, das abstürzt.
    - **Zu wissen:** Nach einem Update, das die DLL-Schalter eines Layers oder ein Profil ändert, wird der nächste
      Start jedes betroffenen Spiels wie ein erster beobachtet (E4). ABZUs stilles zweites Mal trägt die Kanäle
      des genaueren Blicks bewusst nicht.
  - **Board entschieden und gebaut (15.11., derselbe Zweig, nicht eingespielt, nichts live gesehen):** Vorhang B,
    das Fehlerfenster „einordnen“ und die Frage zur Wurzel auf dem Vorhang; dazu die E4-Übernahme eines Rezepts und
    die versteckten Schalter `testFinding` und `testRootQuestion`. Einzelheiten im Entwurf 3.3, Live-Anleitung im
    Notizordner (`closer-look/live-pruefung-schritt-e.md`).
    - **Offen:** der Knopf auf der Seite des Spiels, mit dem ein Nein zur Wurzel zurückgenommen wird (bis dahin wird
      ein Nein nicht gemerkt); die Wege 2 und 3 für das Fehlerfenster; eine Wurzel in `WindowsRoots.onRequest`
      (jede braucht das OK des Nutzers).
  - **Entscheidungen des Nutzers (14.11., alle wie empfohlen):** genauerer Blick für einen bewährten Weg ja;
    `untrusted-root` als Frage, nur für eine Wurzel, die `WindowsRoots` kennt; die drei Kanäle bei jedem Start;
    Vorhang beim Start auf demselben Weg nach Vorlage A, Board zuerst.
  - Offen dabei: Eine gelernte Änderung bleibt beim Spiel, auch wenn sie nicht half. `physx-update-loader` greift nur
    noch, wenn ein Profil den Loader zurückholt; als neue Wirkung bleibt zunächst `nvidia-interface`.
- **Engine-Test 11.11. (988e721), vier Spiele mit Engines, die nie gestartet waren** (Bericht GameTests/2026-11-11-1925):
  1 von 3 mit Bild, 1 nicht gestartet.
  - Dishonored (Epic, Unreal 3, 64 Bit): Bild auf WineD3D nach 17 s, endete vor 200 s von selbst (unbestätigt).
  - Alan Wake (Epic, MAX-FX, 32 Bit, DirectX 9): „could not initialize your 3D graphics card, DEVICE_CREATE_ERROR“.
    **Behoben in fe1b8fa, live bestätigt 11.11. 20:06** (Startplan „wined3d, the usual first way for DirectX 9“, Bild nach
    10 s, `worked`). Ursachen waren: `GameAnalysis` sah nur importierte Bibliotheken über 3 MB an (das Programm bindet
    `d3dx9_43.dll` ein und lädt `d3d9.dll` per Namen aus `d3d_f_Win32.dll`); die Leiter für „nichts erkannt“ hatte kein
    WineD3D; DXVKs „Failed to create device“ zählte nur auf dem DXVK-Weg; das Ende am Fehlerfenster galt als Wahl des
    Spielers. Jetzt: D3DX nennt sein Direct3D, eigene kleine Bibliotheken werden gefragt, WineD3D ist letzter Weg für
    Unerkanntes (bei 32 Bit erster), `GameLog.direct3D9Failed` → Diagnose `direct3d9` und Sprung zu WineD3D.
    Dishonored: Bild nach 14 s, Steckbrief `unreal3` (Unreal 3 wird an den Ordnern erkannt).
  - Metal Gear Solid V (Steam, Fox Engine, DirectX 11): „Failed to load SteamAPI“ bei jedem Start, auf D3DMetal und DXMT.
    **Ursache bewiesen (11.11.):** Das Spiel prüft die Authenticode-Signatur seiner `steam_api64.dll` (Valve, 19.5.2015,
    Kette VeriSign Class 3 Code Signing 2010 CA → Wurzel „VeriSign Class 3 Public Primary CA – G5“, SHA-1
    4EB6D578499B1CCF5F581EAD56BE3D9B6744A5E5, gültig bis 2036). Wines Wurzelspeicher im Prefix hat 163 Wurzeln, alle aus
    macOS übernommen; Apple führt keine VeriSign-Wurzel mehr, Windows schon. `+wintrust,+chain` zeigt
    `CertGetCertificateChain error status 00000020` und `WinVerifyTrust returning 800b0109` (CERT_E_UNTRUSTEDROOT).
    Mit Steam hat es nichts zu tun: `SteamAPI_Init` wird gar nicht erst aufgerufen. **Der Nutzer, 11.11.: „Ja,
    eintragen“ → e9135bc** (`WindowsRoots`): Die Wurzel steht mit SHA-1 und SHA-256 fest im Code und geht mit den
    Spieleinstellungen vor einem Start in den Root-Speicher des aktuellen Nutzers im Prefix (HKCU, überlebt Wines
    Abgleich mit macOS). Am Mac und am Schlüsselbund ändert sich nichts. **Live bestätigt 11.11. 20:24:** Bild nach 57 s,
    rund 60 FPS auf DXMT, `worked`. Betrifft vermutlich weitere Spiele aus 2010–2016 mit Signaturprüfung; weitere
    Wurzeln nur nach demselben Muster (Windows führt sie, Fingerabdrücke fest) und mit dem OK des Nutzers.
    D3DMetal bekam bei diesem Spiel nie einen fairen Versuch (es scheiterte dort an der Signatur): später vergleichen.
    Nebenbefunde: `wineDebug` greift nur, wenn Nightforge nach dem Setzen frisch startet (einmal hatte das
    Beenden-Skript Nightforge selbst wieder geöffnet); Alan Wake und Dishonored: siehe unten.
  - Batman: Arkham Asylum (Steam, Unreal 3): vom Test ausgelassen (`versionSwitch`: Wechsel Mac↔Windows mit
    Spielstand-Übertragung). **Erledigt 14.11.** mit einem normalen Start des Nutzers (Build 4d7806c, „guter Start“):
    Startplan „wined3d, dxmt, dxvk, d3dmetal; now wined3d, a game of its sort (unreal3) runs on it on this Mac“ –
    der erste echte Erststart, den der Beweis einer Sorte (Dishonored) geordnet hat. Bild nach 90 s (1800×1125),
    `worked` auf wined3d nach 181 s, Erststart-Zählung 3 auf dem ersten Weg (vorher 2).
    Der Nutzer dazu: „einmal die lizenz aber der rest lief super durch für einen erststart“ – die drei Fenster des
    Spiels auf dem Weg (373×169, 492×506, 541×480; der Vorhang ging jeweils darunter) brauchten keinen Handgriff.
  - Diagnose (Stufe 2) schwieg bei beiden Fehlstarts: kein Dump, keine Protokollzeile. Lücken: den Text im Fehlerfenster
    des Spiels liest niemand; Steckbrief erkennt Unreal 3 nicht (`Engine/Config` + `Binaries` + `<Name>Game`, Engine „other“).
Offen: Live-Test; `+loaddll` beim ersten Start (braucht bei Steam einen Neustart); Spiel-Build in der Evidenz; „Läuft“ und „Zuletzt gespielt“ erst nach Bild (Design); Rockstar- und EA-Launcher; Controller-Menü auf dem Ladescreen; Probelauf nach dem Download.

## Rosetta und macOS 28

Plan und Stand in `docs/ENTWURF-ARM64.md`. Maßgeblich ist dort **Abschnitt 10, „Stand Dezember 2026“** (23.12.). Er
gilt vor Abschnitt 9 vom 21.11.; die Umbauliste in 9.5 und der Prototyp in 9.3 gelten weiter, soweit Abschnitt 10
nichts anderes sagt.

- **Es geht ohne Rosetta, und die Teile kommen jetzt aus Upstream.** Wines Merge-Request 12716 ist seit dem 26.11.
  gemergt (Wine 11.23, Wine 12.0 bei rc3), DXMT 0.81 liefert die ARM64-Dateien selbst. Das fertige Paket zum Einbetten
  (mach9) ist bei 0.8.1 und verlangt macOS 27.
- **Die Berechtigung** braucht weiter ein bezahltes Apple-Entwicklerkonto (99 US-Dollar im Jahr) oder einen fremden,
  schon signierten Loader.
- **Gemeldet, nicht bestätigt:** Apples Toolkit 4.0 beta 4 soll D3DMetal für arm64 enthalten. Auf dem Mac liegt beta 3;
  Nightforges Import würde beta 4 heute ablehnen (10.2 h).
- **Empfehlung (10.3):** mach9 als verborgene Test-Engine für die ersten Spiele, eigener Loader mit bezahltem Konto als
  Ziel für macOS 28, Entscheidung bis März 2027. Nicht warten.
- [ ] (später) **M0-A bauen (10.5):** die Engine als Wert im Code, fünf Schritte ohne Verhaltensänderung, mit der Abnahme aus
  10.5. Braucht keine Entscheidung.
- [ ] (später) **M0-B (10.5):** `tests/arm64/fex-proto.sh` vom Zweig `claude/vibrant-meninsky-0f7097` holen und für mach9 0.8.1
  anpassen, dazu ein Skript, das ein eingehängtes Toolkit-Abbild liest. Den FEX-Lauf startet der Nutzer.
- [ ] (Thomas) **Vor 0.4.0 ist nichts davon nötig.** Geprüft am 25.12.: Die Liste ist nicht vom Juli, 10.7 stammt vom 23.12. und gilt. Bei ihm bleiben, der Reihe nach:
  den FEX-Lauf starten, das Toolkit 4.0 beta 4 laden, M0 freigeben. Danach: Apple Developer Program oder fremder Loader, LGPL-Teile aus fremdem Bau, der Weg für Direct3D
  12. Fällig bis März 2027 (10.3).

Die Beobachtungsliste in Abschnitt 8 hat den Stand vom 23.12. und ist monatlich fortzuschreiben. Die Vorarbeit vom
8.11. (Abschnitt 6) ist im Testzweig.

## Nächster Release (0.3.0)

Der Nutzer, 31.10.: „Wenn wir die großen Brocken abgearbeitet haben, brauchen wir einen Stand für einen Release.“
Seit v0.2.0 (25.10., a4a57a0) sind über 340 Commits dazugekommen, alle auf dem lokalen Integrationszweig
`claude/ux-roadmap-next`, nichts davon gepusht.

- **Vorher fertig (jeweils live getestet, gemergt mit OK des Nutzers):**
  - 2.5 größere Schrift: erledigt (a55040a).
  - GOG 7.3: gemergt (159acfa, Fixes d555778), live geprüft. Offen ist nur der Offline-Start.
  - TV-Modus (live am 31.10./1.11.): L1/R1, Overlay, Ton über den Verstärker und die sofortige Rückkehr funktionieren.
    Gebaut auf `claude/tv-fullscreen-61ab1e`, am Fernseher nachzutesten: Vollbild beim Anschließen im Spiegelbetrieb
    (6eb8030), Overcooked im Fenster bzw. Mafia II mit 3024×1964 durch eine frische Wine-Sitzung, wenn sich die
    Bildschirme geändert haben (7d8a440, 0d50047), und der **Lade-Vorhang** mit dem Nightforge-N beim Start und Ende,
    damit kein Desktop und kein Steam-Fenster aufblitzt (dc507c4, 518701b; Nutzer: „für einen richtigen Big-Picture-Modus“).
  - L1/R1 zwischen Startseite und Bibliothek: gebaut auf `claude/tv-fullscreen-61ab1e` (die TV-Session hat es mitgebaut,
    weil sie `InputRouter` ohnehin ändert), live bestätigt.
  - Reichere Spieldaten, Phase 2: Teil A und B gebaut. Das Layout der Spielseite wird nach dem Feedback vom 31.10. überarbeitet.
  - Testabdeckung: gemergt (9becef2). Weitere Tests für TV und Spielinfos nach deren Merge.
  - Kleines Controller-Overlay: beide Sticks 2 s drücken (L3 + R3, weil macOS 26 die PS-Taste fürs Game Overlay nutzt), dann
    Weiterspielen, Spiel beenden (auch wenn es hängt) und Zu Nightforge. Gebaut auf `claude/tv-fullscreen-61ab1e`
    (`GameOverlay.swift`), live in Overcooked 2 und Valheim bestätigt; es wird mit dem TV-Modus gemergt (siehe
    „Controller“). Das schöne große Overlay kommt nach 0.3.0.
  - GOG-Spiele bekommen Spielprofile, dazu das Mafia-II-Profil (Session mafia-ii, Zweig `claude/reverent-goldberg-46e548`,
    95305e4 + 78997a3): mergen. Mafia II startet damit gleich mit WineD3D, ohne Echo.
  - **Nach 0.3.0** (Nutzer, 31.10.): Mafia II flüssig und ohne Knacken. Ursache ist OpenGL im WoW64 für 32-Bit-Spiele
    (zwei bis drei volle CPU-Threads). APEX, DirectSound, Schatten, Geometrie und AO helfen nicht. Der Weg ist DXVK
    auf KosmicKrisp (Session kosmickrisp-dx9), gilt auch für Left 4 Dead 2 und andere DX9-Spiele.
    Der Code ist seit 0.3.1 auf `main`, aber aus: `kosmickrisp` steht nicht in der Komponentenliste (9a6157e, am 4.11.
    Stopps von 3–7,7 s und dunkle Rechtecke in Mafia II). Offen: Live-Test mit Mafia II, L4D2 und einem dritten DX9-Spiel,
    Anleitung in `docs/LIVE-TEST-KOSMICKRISP.md`.
  - Landingpage und README.
  - **Kleine Anzeigefehler kommen in späteren Releases** (Nutzer, 1.11. abends: „diese kleinen anzeige bugs …
    können wir in weiteren releases dann auch beheben. der grundstein ist gelegt“). Damit gemeint sind:
    - der Mauszeiger, der am Ladebildschirm aufblitzt bzw. bei Overcooked wieder sichtbar war (53b3346);
    - ein Fenster des Spiels, das nicht auf dem Ladebildschirm landet (Wukongs Treiber-Warnung);
    - Steams Hauptfenster, das nach dem Spielende kurz vor dem Ladebildschirm auftaucht (ShowInterstitials hatte es geöffnet);
    - das Pad in „startet nicht?“.
    Was die Sitzungen dazu am 1.11. noch committet haben, wird mit getestet. Für 0.3.0 blockiert davon nichts.
    Gebaut am 2.11. auf `claude/display-polish-03x-1a4e06`, dazu das Flackern beim Beenden (Mafia II) und ein
    durchgehender Vorhang über alle automatischen Wege eines Starts (Control), live zu
    prüfen (Schritte unter „Darstellung und Leistung“ › „Nach 0.3.0“); beim Pad bei „startet nicht?“ ist die
    Ursache weiter offen, es gibt neue Log-Zeilen.
    In 0.3.0 gehört dagegen Unreals Treiber-Warnung unter D3DMetal 3.0: Das ist kein Anzeigefehler, ihr „Yes“
    beendet das Spiel. AMD-Liste erledigt (f177076), NVIDIA/Intel bei der Sicherheits-Sitzung.
  - **Kurz gespielt und beendet galt als Fehlstart** (1.11. 23:26, OxyRail und Mafia II; Zweig
    `claude/quick-quit-fix-fcdb40`): Nightforge startete das Spiel danach ungefragt mit der nächsten Grafik neu, bei
    OxyRail über den Vorhang von Valheim, das gerade startete. Jetzt gilt ein Start mit Bild als gelungen und der Weg
    als bestätigt, auch wenn das Spiel in den ersten 30 s endet. Bild heißt: Der Vorhang ist für das Spiel gesunken
    (`LaunchHealth.pictureShown`, auch für Steams Log beim nächsten Start) oder Bildraten stehen im Log. Nur eine
    Grafik-Fehlermeldung rückt dann noch weiter; ein Ende ohne Bild wie bisher. Ein Druck auf „Spielen“ beendet, was
    der Start davor noch tut (die ersten Sekunden beobachten oder das Spiel anders neu starten), und der alte Ablauf
    fasst den neuen Vorhang nicht mehr an. B auf dem Vorhang tut nichts mehr, außer bei „startet nicht?“: Bisher brach
    es nur Nightforges Warten ab, und Steam startete das Spiel trotzdem. Live zu prüfen.
- **Release-Stand einfrieren:**
  - Alle Testreihen grün.
  - Ersteinrichtung mit leerem HOME (`build/fh`, siehe Notizen zum Fresh-Setup-Test).
  - Kurzer Live-Durchlauf: Windows-Spiel über Steam, Mac-Version, Epic, GOG, TV.
  - Version 0.2.1-dev → 0.3.0.
  - Release-Notizen seit v0.2.0 auf Deutsch und Englisch: `docs/release-notes/v0.3.0.md`. `release.yml` setzt die Datei
    zum Tag (`docs/release-notes/<Tag>.md`) vor den Installationstext. Nach den letzten Merges gegenlesen. Sie warnen:
    Auf macOS 14/15 nicht aktualisieren, denn der Updater von 0.2 prüft `LSMinimumSystemVersion` noch nicht und tauscht
    sich gegen ein 0.3.0, das sich dort nicht öffnet. Erst der Updater von 0.3.0 prüft das.
  - Kleine Punkte aus der Gatekeeper-Recherche (unten, „Recherchen vom 1.11.“).
- **Veröffentlichen, nur mit ausdrücklichem OK des Nutzers:**
  - Vorher das Release `d3dmetal-3.0` anlegen, mit `scripts/package-d3dmetal.sh` aus dem Game Porting Toolkit 3.0. Der
    Nutzer hat die DMG am 1.11. geladen.
  - Integrationszweig pushen und über einen PR nach `main` bringen.
  - Tag `v0.3.0` löst `release.yml` aus.
  - [x] Danach das Beta-Release `d3dmetal-4.0b3` samt Tag löschen (Nutzer, 1.11.: „entfernen wir es“; gelöscht am 23.11.2026
    mit seinem Ja, Release und Tag geben 404). Erst dann, denn
    `main` (0.2.0) lädt D3DMetal bis zum Release noch von dort.

## Erledigt in der Nacht 7./8.11. (staging-032, nicht gepusht)

- Aktualisieren-Knopf aus der oberen Leiste (aadd1d9); ⌘R und „Bibliothek neu einlesen“ bleiben.
- „Shader löschen“ leert auch Metals DXMT-Caches je Programm, `$DARWIN_USER_CACHE_DIR/dxmt/<exe>` (ca8961d).
- Ein „startet nicht“ des Spielers verfällt, sobald das Profil des Spiels eine neue Notiz bringt (f0d1adc).
- HUD in Mac-Versionen über Apples `MetalForceHudEnabled` je Spiel (7d33975). **Live prüfen mit Valheim.**
- Left 4 Dead 2: **Der Hänger nach „Redownloading all lightmaps“ hängt an der Mikrofon-Anfrage.** Beim Verbinden mit der Karte öffnet Source das Mikrofon (`Voice_Init`), winecx fragt macOS und wartet ohne Zeitlimit (`dispatch_semaphore_wait`), und macOS verweigerte die Frage, weil `Nightforge Helper` kein `NSMicrophoneUsageDescription` hatte (tccd: alle 12 Läufe mit Ton am 7./8.11., im `-nosound`-Lauf keiner). Der „Stereo-Fix“ 8ecb223 war ein Ablesefehler: „Lord Hayne“ stammt aus dem `-nosound`-Lauf, `windows_speaker_config` 4 ist Stereo, 2 ist Mono. Korrektur: Nutzungstext in Helper und App, Schalter raus aus dem Profil. **Offen:** Live-Test (ohne besondere Startparameter Dead Center laden, die Frage von macOS beantworten, einmal „Erlauben“ oder „Nicht erlauben“); erst danach die Zeile in `docs/release-notes/v0.3.2.md` und im Entwurf ändern. Das Pad kann macOS' Frage nicht beantworten, bei gesenktem Vorhang steht auch kein Hinweis da.

## 0.3.3: ganz oben

- **Download-Hinweise (Board `DownloadHinweise`, A1 und C2; Zweig `claude/download-hinweise-033`, noch nicht live):** Wort am Ring und Satz im Feld folgen dem echten Zustand (`DownloadStanding`), die Zeile „Der Download lief weiter“ wartet beim Zurückkommen (`DarkWatch`). Regeln in `tests/DownloadHintsTest`. **Live prüfen:** (1) Bildschirm über 2 min aus, während etwas lädt, dann an: Zeile erscheint erst nach dem Entsperren, die Zahl passt zum Fortschritt; im `wine.log` steht `Screen back after … s`. (2) Erste Taste am Controller tut, was sie sonst tut, die Zeile geht 4 s später; ein Spielstart nimmt sie sofort weg. (3) Deckel: MacBook allein, mit Bildschirm am Netzteil (kein Satz) und mit Bildschirm am Akku (Satz bleibt: stimmt das?). (4) In Steam auf Pause drücken: Setzt der Knopf Bit 512, kommt „Mac darf schlafen“ (bisher nur bei voller Platte belegt). (5) Steam beenden: „Steam läuft nicht“ erst nach 5 min. (6) Am Fernseher: 24 pt aus drei Metern, Wort am Ring passt in die Leiste.
- **Lizenz beim ersten Start** (Variante A vom Board `EulaErsterStart.dc.html`, vom Nutzer gewählt 9.11.; Befund im Notizordner `eula-befund.md`; Zweig `claude/eula-erster-start-033`, noch nicht live). `SteamLicence.swift`: Ansage auf dem Ladescreen, wenn die Lizenz laut `appinfo` und `localconfig` noch offen ist (nur ein Hinweis), Rahmen sofort bei `LaunchApp changed task to ShowEula` statt nach 8 s, Lichtnaht um Steams vorderstes Fenster, Leiste je nach Pad, Zeiger springt in die Fenstermitte. Nach dem echten Ja (`accepted eula` und `eulas complete` in `webhelper_js.txt`) kommt der Ladescreen zurück, und Windows-Steam bekommt nach 5 s den Start einmal neu, weil es von selbst nicht weitergeht. Nightforge drückt nie auf Zustimmen und schreibt nichts in Steams Dateien.
  - **Live prüfen mit GTA V Enhanced** (Lizenz auf Windows-Steam noch offen, vorher nichts daran auslösen; danach ist sie weg, also Ablauf vorher durchlesen): (1) Ladescreen sagt die Lizenz an. (2) Rahmen kommt sofort, Lichtnaht sitzt genau um das Lizenzfenster, nicht um Steams Hauptfenster; `wine.log`: „Steam shows the licence“. (3) Zeiger steht im Fenster; Touchpad bewegt ihn, Drücken klickt, zwei Finger blättern; A tut nichts. (4) Nach dem Ja „Danke. Das Spiel startet …“, in `wine.log` „Steam has stored the answer …“, dann 5 s nach dem Ja (ohne diese Zeile erst nach 25 s) `… is sent to Steam once more`, im `console_log` genau ein neues `-applaunch`, das Spiel startet. Fragt Steam danach noch einmal, war der Neustart zu früh: `SteamLicence.startAgainAfter` anpassen. (5) Am Fernseher: Text oben und unten groß genug, nichts im Überscan.
  - **Noch offen, braucht einen Live-Fall:** Steams „Abbrechen“ im Lizenzfenster hat in den Logs nie stattgefunden, ein Zeichen dafür ist unbekannt. Es gibt keinen Neustart, und B führt aus dem Rahmen; ob der Rahmen von selbst geht, zeigt der Test. Ob `webhelper_js.txt` zeilenweise geschrieben wird, zeigt die Zeit bis zum „Danke“.

- **DualSense-Touchpad als Mauszeiger** (Wunsch des Nutzers, 8.11.: „das brauchen wir unbedingt“): für alles, was heute noch Maus braucht, etwa Fenster von Steam und macOS-Fragen. `GCDualSenseGamepad` liefert Touchpad und Klick. Muss auch über fremden Fenstern wirken.
  - **Gebaut 8.11.** (`claude/touchpad-tastatur-033`, noch nicht live): `TouchpadPointer.swift` (Regeln, gegen einen Stand-in getestet), `PadPointer.swift` (Controller und Mac), Einstellungen › Controller › Als Maus. Ein Finger bewegt, Drücken klickt, zwei Finger scrollen, mit zwei Fingern drücken ist Rechtsklick. Pads ohne Touchpad: rechter Stick, R2 links, L2 rechts, solange ein anderes Programm vorn ist. Im laufenden Spiel bleibt alles beim Spiel, außer macOS fragt etwas.
  - **Recht:** Bewegen (`CGWarpMouseCursorPosition`) und Klicks in Nightforges eigene Fenster brauchen keins. Klicks und Scrollen in fremden Fenstern brauchen „Bedienungshilfen“ (`CGPreflightPostEventAccess`, `CGRequestPostEventAccess`). Einschalten geht nur mit echter Maus oder Trackpad, das Pad kann ohne das Recht ja gerade nicht klicken. Deshalb fragt Nightforge in den Einstellungen, am Sofa kommt nur ein Hinweis (`GameHint`, höchstens alle 20 s). Das Recht hängt an der Signatur: mit Nightforges Zertifikat bleibt es über Updates, ein ad-hoc-Bau verliert es. **Vorschlag:** die Frage in den Erststart, wo Maus oder Trackpad sicher da sind (zusammen mit K7 aus `docs/ENTWURF-KONSOLE.md`), erst Board.
  - **Live prüfen:** (1) Zeiger springt beim Aufsetzen nicht, Tempo oben/unten wie links/rechts, Klick ohne Zucken. (2) Steam-Fenster vorn, Nightforge hinten: Touchpad kommt an, Klick wirkt nach dem Erlauben. (3) „Erlauben …“: Frage von macOS erscheint, danach steht in Nightforge ohne Neustart „Erlaubt“; ein zweiter Druck öffnet die Bedienungshilfen. (4) Ohne Recht: Knöpfe in Nightforge klicken, über Steam kommt der Hinweis. (5) Versteckter Zeiger kommt mit dem Finger zurück, auch über dem Vorhang; der durchklickbare Vorhang zählt nicht als eigenes Fenster. (6) Im Spiel bewegt das Touchpad nichts, bei einer macOS-Frage (L4D2-Mikrofon) schon. (7) Xbox-Pad über Steam: rechter Stick und R2.
- **Konsolen-Gefühl, Punkte aus `docs/ENTWURF-KONSOLE.md`** (`claude/touchpad-tastatur-033`, 8.11., noch nicht live): je Punkt ein Commit mit eigener Testreihe. Gebaut: K1 Beim Anmelden öffnen, K8 TV nach Größe, K3 TV-Schrift/Ränder/Rahmen (braucht K8), K2 erste Hälfte (Pad weckt das Bild), K4 Controller-Meldungen und Akku im Spiel, K7 Mitteilungs-Frage, K9 Home-Taste einrichten (langer Druck, dazu kurzer Druck zur Startseite, solange Nightforge vorn ist; Entscheidung vom 1.11. am 8.11. aufgehoben), K6 Ein/Aus im kleinen Menü (Board A), K5 Vollbild-Angebot am MacBook, K2 zweite Hälfte als Einstellung „Mac wach halten“ (Standard aus, nur am Netzteil), G1 Tastatur (Board A, „Lichtnaht“, Y öffnet), G4 A/B in Windows-Fragen (`wrapper/pad-answer.c`, das Binärprogramm kommt nach dem Merge aus `pad-answer.yml`; ohne es bleibt A/B beim Spiel, mit mingw-w64 baut `build.sh` es selbst), G3 nur die Motoren (Bestätigen, Spielstart, Overlay-Halten; ein Schalter unter Einstellungen › Controller). G2: Sonde zeigt, dass ganzes Skalieren den Text verwischt, die Stufe muss über `TextScale` und die Layouts gehen (`docs/ENTWURF-KONSOLE.md`, Abschnitt 3). Spielernummer und Lichtleiste liegen bei der Spieler-1/2-Session.
  - **Warten auf den Nutzer:** Klänge (zurückgestellt), Board `TVStufe.dc.html` für G2.
  - **Live prüfen:** K1: Schalter an, abmelden, anmelden; klappt es aus `~/Applications`, kommt die Mitteilung von macOS? K2: Xbox-Pad, Bildschirm aus (`pmset displaysleepnow`), Taste drücken. K3: am TV aus 3 m lesen, Leisten ganz im Bild, Wechsel TV ↔ MacBook baut die Seite ohne Hänger neu auf. K4: Pad im Spiel und in Nightforge aus- und einschalten, Akku unter 15 %. K7: Frage kommt nach dem Erststart, nicht am Sofa. K8: Fernseher ohne bekannten Namen meldet er seine Größe? K9: Auf macOS 27 steht die Zeile unter Einstellungen › Controller, der Knopf öffnet die richtige Seite, danach der Haken. G3: Meldet der DualSense über Bluetooth Motoren? A in Nightforge, Spielstart, L3+R3 halten und früh loslassen; läuft es in einem Windows-Spiel neben SDL? PS-Taste auf macOS 27 (Befund 8.11.: Die stehende Meldung ist macOS' eigene Frage „… möchte das Systemverhalten überschreiben“, ausgelöst durch unser `preferredSystemGestureState = .disabled`; Nightforge fragt jetzt nur nach dem Knopf in den Einstellungen und nie, solange ein Spiel läuft; ein schon erlaubter Mac bleibt erlaubt; prüfen, dass `appMayHaveButton` das „Erlauben“ liest, sonst verlangt die Zeile einmal „Einrichten …“; der lange Druck öffnet ohne Einstellung Apples „Spiele“-App, im Log 22:02:04 `gesture:2`): Einrichten drücken, macOS' Frage mit „Erlauben“ beantworten, kurzer Druck in Nightforge führt zur Startseite, langer Druck wirkt weiter wie eingestellt, im Spiel bleibt die Taste bei macOS; auf macOS 26 ändert sich nichts. Langer Druck während eines Spiels: prüft die Overlay-Session, manche Windows-Spiele können sich minimieren. Zeiger über dem Spiel (`PointerParking`): Pad benutzen über einem Spiel, das den Zeiger nicht selbst versteckt: Er wandert an den unteren Bildrand, nur die Pfeilspitze bleibt; kein Fokusverlust, Spiel minimiert nicht, kein Ruck der Kamera, das Dock kommt nicht hoch, keine aktive Ecke. Maus bewegen: Er ist wieder da. Spiel mit Scrollen am Bildrand (Strategie) beobachten, Ausweg `defaults write io.github.lordhayne.nightforge parkPointerOverGames -bool false`. Controller einschalten mit Nightforge vorn: Zeiger weg. Suchleiste über der Tastatur: Y wandert sie weich aus der Ecke in die Mitte und wird größer, B zurück, keine Lücke beim Übergang zum echten Feld, auch von der Startseite aus; die Treffer enden über ihr und verschwinden nicht unter der Tastatur; mit „Bewegung reduzieren“ springt sie; Tasten und ✕ gehen auch mit der Maus. Steam-Fenster über dem Spiel (Tomb Raider, Menü „Herunterladbare Inhalte“, 8.11.; wine.log: Tomb Raider blieb die App vorn, also hielt es Maus und Zeiger fest): Ein Fenster einer anderen App über dem Spielbild, ab 600×400 sofort, kleinere beim Fingeraufsetzen, bekommt die Front, Touchpad und echte Maus gehen. Prüfen: Maus und Touchpad bewegen, Klicken im Steam-Fenster (Mac und Windows-Steam, Klicks brauchen „Bedienungshilfen“, sie kommen wie eine echte Maus an, das ist noch nicht live belegt), Steam-Fenster schließen: Spiel kommt von selbst zurück, im Vollbild, Unity/Unreal nicht minimiert. Notiert, nicht gebaut: ob sich Steams Fenster selbst mit dem Controller steuern lässt. G1: Y öffnet, Daumen auf beiden Touchpad-Hälften, L2/R2 tippen, Haptik je Hand, Treffer sichtbar über der Tastatur; Xbox-Pad mit beiden Sticks; ☰ und ↵ gehen zu den Spielen, ohne dass A oder ☰ danach noch etwas auslösen. K6: Menü von ⧉, Schlafen und Beenden mit Rückfrage; schläft der Mac ohne Admin-Abfrage? K2: Einstellung auf 15 Min., Netzteil, `pmset -g assertions` zeigt die Sperre, nach 15 Min. ist sie weg. K5: Pad verbinden am MacBook im Fenster, die Frage kommt einmal. G4: Spiel mit einfachem Windows-Dialog vor dem Start (z. B. Wukong-Treiberwarnung): A drückt die Standardtaste, B bricht ab, bei anderen Fenstern kommt der Hinweis auf den Zeiger.
- **Konsolen-Modus** (Idee des Nutzers, 8.11., nur notiert): ein aktivierbarer Modus in den Einstellungen, der den Mac mit Nightforge zur exklusiven Konsolen-Oberfläche macht (`NSApplication.PresentationOptions`, Kiosk).
- **Mac mini als Konsole** (Idee des Nutzers, 8.11.): Nightforge geht bei Nichtnutzung in Ruhe und hält den Mac nie vom Schlafen ab. Updates laufen beim nächsten Aufwachen, ohne Admin-Rechte und ohne geplantes Wecken. Ein Spielstart hat Vorrang vor einem Update.
  - **Gebaut 9.11. (Zweig `claude/ruhe-im-leerlauf-033`, `IdleRest.swift`, `tests/IdleRestTest`):** Niemand da heißt 5 min ohne Eingabe. Dann nur noch alle 30 s ein Blick auf laufende Spiele, auch mit Nightforge vorn. Pausierte Downloads werden nicht mehr alle 3 s gelesen. Die Suche nach Steam-für-Mac-Fenstern läuft ohne Steam für Mac nicht mehr jede Sekunde. Das Windows-Steam ruht nach 30 min auch am Netzteil. Nach einem Aufwachen (mindestens 6 h seit dem letzten Mal) sucht Nightforge nach Updates, Listen und Komponenten: nie während Spiel oder Start, und „Spielen“ bricht weiteres Laden ab.
  - **Im Code belegt:** Schlaf-Sperren gibt es nur für einen laufenden Download (`KeepAwake`, pausiert nicht, 5 min Kulanz bei Store-Wechsel), für „Mac wach halten“ (`IdleAwake`, Standard aus, nur am Netzteil), im Beenden-Skript bei laufendem Download und im Spieletest. Kein geplantes Wecken, keine Admin-Rechte für Updates.
  - **Live prüfen (Nutzer):**
    1. Nightforge offen, Windows-Steam im Leerlauf, nichts lädt: `pmset -g assertions` zeigt nichts von Nightforge, wine oder Steam. Danach schläft der Mac wie eingestellt. Das Windows-Steam ist nie darauf geprüft.
    2. Mit pausiertem Steam-Download dasselbe.
    3. 35 min ohne Eingabe am Netzteil: `wine.log` „Steam sleeps: nobody there“. Taste oder Pad: „Steam wakes“, ein Spiel startet normal.
    4. Mac über Nacht schlafen lassen, morgens wecken: `wine.log` „The Mac woke: Nightforge looks for updates“. Direkt danach „Spielen“: Der Start wartet nicht.
  - **Nicht gebaut, Offen:** Ein App-Update bleibt ein Klick auf das Angebot: selbsttätig würde Nightforge sich neu starten, das braucht erst ein Board. Eine schon laufende Komponenten-Datei lädt nach „Spielen“ zu Ende, aber ohne dass der Start wartet. Beim Start von Nightforge selbst wartet „Spielen“ weiter auf die Komponenten (`startBackgroundSteam`).
- **Bildschirmtastatur für die Suche** bei erkanntem Controller (Nutzer, 8.11.; siehe `docs/ENTWURF-KONSOLE.md`, „Pad-Tastatur“). **Stand 8.11.:** Eingabe ohne Oberfläche gebaut (`PadKeyboard.swift`, `tests/PadKeyboardTest`: Tastenraster, Zeiger je Hälfte, Trefferprüfung, L2/R2, L1/R1, Stick, Steuerkreuz). Das Board `Tastatur.dc.html` wartet auf die Wahl des Nutzers. Danach fehlen: Ansicht, Haptik (`.hover`/`.typed` je Hand, CoreHaptics), Y öffnet sie, `keyboardOpen` in `PadPointerRules.works`. Die Treffer liefert `model.searchText` schon ab dem ersten Buchstaben.
  - Vorbild Steam (Nutzer: „keine hakelige Tastatur“): Tippen mit zwei Daumen auf dem Trackpad, je Daumen ein Zeiger, Taste löst beim Herunterdrücken aus, Haptik je Taste, Schulter-Trigger als Klick (`TrackpadTypingTriggerAsClick`), Empfindlichkeit einstellbar. Auf dem DualSense: `touchpadPrimary`/`touchpadSecondary`, linke und rechte Hälfte je ein Zeiger, L2/R2 tippen. Löschen und Leerzeichen auf L1/R1, nicht auf X/Y (Steam-Nutzer klagen, dass der Daumen dafür das Trackpad verlässt). Stick und Steuerkreuz als Rückfall, QWERTZ, Treffer schon nach dem ersten Buchstaben.
  - Andere Controller (Nutzer, 8.11.): eine Tastatur, die Eingabe je nach Controller. Ohne Touchpad steuert jeder Stick einen Zeiger auf seiner Hälfte, L2/R2 tippen; als Maus dient der rechte Stick. DualShock 4 wie DualSense. Haptik, wo vorhanden.
- **Spieler 1 und 2 unterscheiden** (Nutzer, 8.11.; Zweig `claude/spielernummern-033`): `PlayerSlots` vergibt 1–4 und hält den Platz eines ausgeschalteten Pads frei; `GameController` kennt keine bleibende Kennung, ein Pad kommt daher über seine Art zurück (zwei gleiche, beide aus: der zuerst eingeschaltete wird die kleinere Nummer). `playerIndex` und Lichtleiste (Blau, Rot, Grün, Pink) schreibt Nightforge nur bei einer Änderung und nicht, solange ein Spiel läuft. Die Kapseln unten stehen nach Spielernummer und zeigen „1 · DualSense · 80 %“.
  - **Windows-Spiele: Reihenfolge nicht steuerbar** (winecx e0aa380, gelesen). XInput vergibt Plätze selbst: `xinput1_3/main.c`, `update_controller_list` geht die Geräte in SetupDi-Reihenfolge durch, `find_opened_device` nimmt den kleinsten freien Platz, ein Pad behält ihn, solange sein Gerät besteht. `winebus` ruft nie `SDL_JoystickSetPlayerIndex` auf und hat keinen Schalter dafür (nur `Enable SDL`, `DisableHidraw`, `DisableInput`, `DisableUdevd`, `Split Controllers`, `Map Controllers`). Die Nummern aus Nightforge kommen also im Spiel nicht an: Spieler 1 dort kann der andere Pad sein. Steuern ginge nur mit einem weiteren `winebus`-Patch für beide Engines; erst entscheiden, wenn Sonic Mania zeigt, dass es stört (viele Koop-Spiele lassen ohnehin per Tastendruck beitreten).
  - **Live prüfen (zwei Pads):** Nummern und Lichtfarbe in Nightforge; einen ausschalten und wieder einschalten, er behält seine Nummer; Lichtleiste wirklich blau/rot am DualSense, und ob macOS die Spieler-LEDs mitsetzt; dasselbe mit Pad eingeschaltet, während ein Spiel läuft (Farbe erst zurück in Nightforge); Sonic Mania: bekommt jeder seinen Pad, und welcher ist Spieler 1?
- **Anmelden am Sofa ohne Tastatur** (8.11., Zweig `claude/anmelden-033`, Grundlage `docs/ENTWURF-ANMELDEN.md`): GOG per QR und Handy-Seite im WLAN, Epic sagt ehrlich, dass es eine Tastatur braucht, Texte für Steam und Battle.net. Gebaut, live prüfen: GOG bis zum Ende mit dem Handy, macOS-Firewall und Port, Warnung im Handy-Browser, Epic und GOG auf dem Handy-Layout, Steam-QR vom Sofa, Passkey in Battle.net für Mac, X und A auf der Bühne. README und Release-Notizen sagen noch, dass Anmelden eine Tastatur braucht.
- **Spieler 1 und 2 unterscheiden** (Nutzer, 8.11.): In Nightforge zeigen, welcher Controller welcher Spieler ist (`GCController.playerIndex`, Lichtleiste am DualSense, Kapseln unten mit Nummer). Für Windows-Spiele prüfen, ob die Reihenfolge in winebus/XInput steuerbar ist; bisher ungetestet, Test mit Sonic Mania.
- **„Cloud Out of Date“ bei Valheim** (8.11., Zweig `claude/steam-held-back-033`): Um 16:08:52 meldete sich das Windows-Steam an, während Valheims Mac-Fassung lief. Steam für Mac flog raus („Session Replaced“), sein Abschluss der Sitzung schlug fehl (`Failed sync … AC Exit … login=false`), und die Sitzung blieb beim Steam-Dienst offen. Geändert war nichts: Die Dateien waren „un-modified“. Hintergrund-Starts des Windows-Steam warten jetzt, solange Steam für Mac das Konto hat (`SteamSwitch.macHasAccount`, `Engine.holdsBack`). Wer um 16:08:33 gestartet hat, sagt das Log nicht; jeder Hintergrund-Start schreibt jetzt eine Zeile.
  - **Live prüfen:** Mac-Spiel beenden und binnen 20 s wieder starten. Kein „Session Replaced“ in `connection_log.txt` von Steam für Mac, im `wine.log` gegebenenfalls „the Windows Steam waits“.
  - **Offen:** Bleibt die Frage nach „Cancel“ bestehen, zeigt der nächste Start von Valheims Mac-Fassung. „Play anyway“ ist hier unbedenklich.
- **Live-Abschlusstests 8.11.:** Neues Spiel (REANIMAL), Overwatch, Steam ↔ Steam für Mac, Control/Wukong/OxyRail/ABZU und die Leistungsanzeige laufen.
- **Create macht im Spiel keine Bildschirmfotos** (8.11.; das kleine Menü öffnet sie). Nightforge gibt die Taste frei, wenn es nicht vorn ist (`takeViewButton`). Verdacht: SDL in winebus sperrt die System-Gesten der Controller. Prüfen, ob das schon in 0.3.1 so war.
- **Der Ladebildschirm muss wesentlich ruhiger werden** (Nutzer, 8.11.): gebaut auf `claude/ruhiger-ladescreen-033`, in Tests grün, am echten Spiel noch ungeprüft. Stand und Ursachen: `docs/AUDIT-LADESCREEN.md`, „Für 0.3.3“.
  **Live prüfen** (nach jedem Punkt die Zeilen in `wine.log` ansehen):
  1. **Overwatch starten und beenden, je einmal übers Overlay und übers Spielmenü.** Der Vorhang bleibt stehen, kein Schwarz dazwischen, kein Flackern. Im Log `The curtain goes over a captured display's shield` nur, wenn der Vorhang wechselt.
  2. **ABZU im Spielmenü beenden.** Sofort der Vorhang, kein anderes Fenster davor. Im Log `The game's picture went` oder `A game's process ended`, kein `fetching ABZU back` sichtbar auf dem Schirm.
  3. **Spiel, das die Auflösung wechselt (ABZU in 1920×1200, Control):** Der Vorhang deckt beim Start und beim Ende den ganzen Schirm, nichts kommt von der Seite, kein Desktop daneben. Im Log `The page follows the screen`.
  4. **The Forest beenden, sofort Valheim starten.** Kein Desktop beim Wechsel in Valheims Vollbild.
  5. **Valheim im Spielmenü beenden** (nicht übers Overlay). Der Vorhang steht, bevor die Spaces gleiten; danach kein Steam-Fenster.
  6. **Gegenprobe:** In einem Vollbild-Spiel mit ⌘-Tab zu einer anderen App und zurück, und im Spiel die Grafikeinstellungen ändern. Kein Vorhang beim ⌘-Tab; bei den Einstellungen höchstens kurz der Vorhang, der von selbst wieder geht. Während das Spiel läuft, liegt die Seite nie über dem Bild (im Log kein `the page lay over`).
  7. **„Startet nicht?“ über dem Vorhang** bei einem Windows-Spiel, das hängt: Das Overlay liegt oben und ist bedienbar. ⌘-Tab funktioniert, die Leiste selbst ist unter dem Vorhang nicht zu sehen.
  8. **GOG-Spiel mit fehlendem Windows-Teil** (wenn es sich ergibt): Der Vorhang bleibt, der Hinweis wartet danach auf der Seite.
  9. **Ausweg ohne Spielprozess (B2):** Bei einem Steam-Update oder hängendem Steam steht nach 30 s die Zeile „Hängt es? Zurück zu Nightforge“ auf dem Vorhang, B oder Esc fragt. „Weiter warten“ lässt alles laufen. „Zu Nightforge“ führt auf die Spielseite, Steam und sein Update laufen weiter, und ein Spiel, das Steam danach noch startet, wird bis zum Ende begleitet. Danach sofort wieder „Spielen“: Der neue Start läuft sauber unter seinem Vorhang.
  10. **Epic oder GOG mit wartendem Update (B4):** Vorhang sofort beim Druck auf „Spielen“, darauf Prozent, Tempo und Restzeit. B oder Esc bricht sofort ab und führt auf die Spielseite; beim nächsten „Spielen“ läuft das Update weiter, wo es stand. B während „Spielstand holen“: Der Start ist weg, das Spiel startet nicht, und der Abgleich läuft unsichtbar zu Ende.
  11. **Steams Frage auf dem Vorhang (B3, Wahl C):** Spiel mit eigenem Startparameter (Drawful 2 mit `-condebug`) oder Cloud-Konflikt. Der Vorhang bleibt stehen, die Nightforge-Seite blitzt nicht auf, Steams Fenster liegt darauf und lässt sich mit Maus oder Trackpad beantworten, unten die Leiste. Mit dem Controller geht das Antworten erst über den Touchpad-Zeiger. B führt sofort zu Nightforge, Steams Fenster verschwindet. Antworten: Vorhang wie vorher, Spiel startet. Abbrechen in Steams Fenster: zurück auf die Spielseite. Auch bei abgelaufener Steam-Anmeldung prüfen. Im Log kein `Steam's window isn't to be found`.
  13. **Vorhang nach dem Spielende (Fehler vom Live-Test 8.11., 22:28):** Tomb Raider übers Overlay beenden, Steam wechselt danach im Hintergrund. Es kommt kein zweiter Vorhang nach „Willkommen zurück“. Bliebe doch einer stehen: Nach etwa 8 s geht er von selbst, B oder Esc führt sofort hinaus. Im Log dann `Curtain: nobody would take it away`.
  12. **Fortschrittsbalken (Wahl B):** Bei einem Update (Epic, GOG, Steam) steht der dünne blaue Balken unter „Aktualisiert … %“, darunter Tempo und Restzeit, sobald sie bekannt sind.
- **Beim Beenden von Overwatch und ABZU** kurz ein falsches Bild, der Vorhang kommt manchmal von der Seite herein, dabei ist der Desktop zu sehen (Nutzer: Ladescreen-Session).
- **Create macht im Spiel keine Bildschirmfotos** (8.11.; das kleine Menü öffnet sie). Nightforge gibt die Taste frei, wenn es nicht vorn ist (`takeViewButton`).
  - **Im Code geklärt (8.11.): SDL in winebus ist es nicht.** Unser `libSDL2-2.0.0.dylib` (Gcenx/MacPorts, 2.32.8) bindet `GameController.framework` nicht ein und enthält `preferredSystemGestureState` nicht. Nur der MFi-Treiber in SDLs Quelltext sperrt die Gesten (`SDL_mfijoystick.m:1039`), und der ist in diesem Build nicht drin. HIDAPI öffnet das Gerät ohne Exklusiv-Recht (`hid.c:842`, `kIOHIDOptionsTypeNone`). Auch `winebus.so`, `winemac.so`, `ntdll.so`, `libd3dshared.dylib`, D3DMetal und Steam für Mac enthalten nichts davon.
  - **Der einzige Code in der Kette, der die Geste anfasst, ist unser eigener:** `InputRouter.takeViewButton`, neu seit 4744f22 (0.3.2). In v0.3.1 gibt es keinen Aufruf, und das Gamepad-Paket ist in beiden dasselbe (4.7.3-15). Die Home-Taste, die Nightforge nicht anfasst, öffnet im Windows-Spiel weiter Apples Overlay. Das spricht für uns als Ursache, ist aber nicht bewiesen.
  - **Verdacht:** Nightforge setzt `.enabled` erst in `didResignActive`, also wenn es schon im Hintergrund ist. Vielleicht kommt das bei macOS nicht mehr an, und `.disabled` bleibt stehen.
  - **Fix-Vorschlag (nur Nightforge, kein Grafik-Paket):** die Taste in `willResignActive` freigeben, solange Nightforge noch vorn ist, `didResignActive` bleibt als Absicherung. Erst nach dem Live-Test unten bauen.
  - **Live prüfen, entscheidet die Frage:** (1) Nightforge läuft im Hintergrund, Finder vorn, Create drücken: Bildschirmfoto? (2) Nightforge beendet, ein Spiel aus Steam starten, Create drücken: Bildschirmfoto? Kommt es bei (2), aber nicht mit Nightforge im Hintergrund, liegt es an `takeViewButton`. Kommt es auch bei (2) nicht, ist es macOS oder Wine, und der Vorschlag hilft nicht. Apples Header nennt als Beispiel einen langen Druck, also jeweils kurz und lang drücken.
- **Der Ladebildschirm muss wesentlich ruhiger werden** (Nutzer, 8.11.): Flackern beim Start und Beenden von Overwatch, beim erneuten Start von Valheim direkt nach The Forest war kurz der Desktop zu sehen. Für 0.3.2 reicht der jetzige Stand. Grundlage: `docs/AUDIT-LADESCREEN.md`.

## 0.3.3: Regedit nur bei Änderung, msync je Spiel (Zweig `claude/engine-regedit-msync-033`)

- **Regedit:** `applyGameSettings` ruft `regedit` nur noch, wenn sich etwas geändert hat (`GameRegistryRecord`, je Programmname, Stempel `.nightforge-game-registry` im Prefix). Der Stempel zählt erst, wenn `user.reg` mindestens so neu ist: Ein hart beendeter wineserver verliert sonst, was regedit gerade schrieb. Die vier Profile mit eigenem `registry` schreiben weiter bei jedem Start, weil ein Spiel diese Werte selbst ändern kann.
- **msync:** Profilfeld `"msync": false` (`Engine.msyncWanted`). Standard bleibt an, noch kein Profil nutzt es. Wechselt der Wert, startet Steam mit neuer Wine-Sitzung. Ein Spiel neben einem laufenden Windows-Spiel nimmt die Sitzung, wie sie ist.
- **Live prüfen:**
  - Zweimal dasselbe Spiel starten, mindestens 30 s Abstand: beim zweiten Mal steht im `wine.log` „Game settings as the prefix has them: no regedit“, und das Spiel läuft wie vorher. Wie viele Sekunden das spart, ist nicht gemessen.
  - In den Optionen die Grafik des Spiels wechseln: Die neue gilt beim nächsten Start.
  - msync: `"msync": false` probeweise in einem Testprofil, Start: `wine.log` „msync off from this Wine session on“, Steam kommt neu hoch, Spiel läuft. Danach ein Spiel ohne das Feld: wieder „msync on“.
  - Dasselbe mit einem Spiel aus Epic oder GOG.

## 8.11. mittags (staging-032, nicht gepusht)

- **Zwei Controller in der Leiste** (d5c0316): je eine Kapsel mit Akku. Live gesehen am 8.11. (DualSense 35 % und 65 %).
- **Nightforge neu starten** (Menü „Nightforge“, Einstellungen über „Komplett entfernen“): `steam-shutdown.sh` mit
  `$11 = 1` wartet auf kein Spiel und keinen Download, beendet auch Steam für Mac (wartet bis 20 s), dann
  `wineserver -k`, die Wine-Helfer und zuletzt `open` auf Nightforge. Nach einem Spiel in den letzten fünf Minuten
  bleiben die 30 s für die Cloud-Spielstände. Gesperrt, solange ein Spiel läuft. **Live prüfen:** Neustart ohne Spiel,
  einmal mit hängendem Mac-Steam-Dialog (Drawful 2), danach startet Nightforge von selbst und Steam frisch.
- **Von der Startseite nehmen** (Variante A vom Board „Startseite gestalten“, vom Nutzer gewählt 8.11.): Schnellmenü-Eintrag auf der Startseite statt „Anheften“ (dort sinnlos, Nutzer 8.11.; in der Bibliothek bleibt „Anheften“/„Lösen“), `HomeRemovals` (`marks.offHome`, Spiel → Zeitpunkt). Zurück, sobald gespielt oder angeheftet; ein angeheftetes wird dabei gelöst; Rückgängig im Hinweis. **Live prüfen:** langer Klick auf ein Cover der Startseite, ☰ gehalten am Pad. **Für 0.3.3:** Variante C (Einstellungen › Startseite: Quellen an/aus, Reihenfolge der angehefteten).
- **Erster Start jedes Spiels hing an Steams Controller-Hinweis** (8.11., REANIMAL; ShowInterstitials, `CurrentGamepadSteamInputOptIn`): Der Dialog bleibt unter Wine schwarz. Nightforge setzt in `localconfig.vdf`, Abschnitt WebStorage, „Nicht mehr anzeigen“ für die vier Hinweise je Spiel (`SteamStartNotes`), bei Steam-Start und nur mit Steam aus. **Live prüfen:** Nightforge neu starten, dann ein Spiel zum ersten Mal starten.
- **Spielstände zwischen Mac- und Windows-Version** (Testsession, 8.11.): Dateinamen, die sich nur in der Schreibweise unterscheiden, gelten jetzt als eine Datei; vorher konnte der Ordner danach leer sein. `.DS_Store` zählt nicht mehr als Spielstand.
- **Beenden-Skript wartete auf einen toten Download** (8.11.): It Takes Two lud im Windows-Steam, das für Mac-Steam beendet wurde; `downloading/1426210` mit StateFlags 1026 zählte weiter, Skript und Mac-Steam warteten bis zu 12 h. Ein Download zählt jetzt nur, solange sein Steam läuft. Nebenbei: Der It-Takes-Two-Download steht still, solange Mac-Steam angemeldet ist.
- **Mac-Spiele mit mehreren Startarten** (Drawful 2: „Standalone“ oder Jackbox-Megapicker): Mac-Steam fragte, und
  sein Fenster kam trotz `MacSteam.show()` nicht nach vorn („Bestätige im Steam-Fenster“, nichts zu sehen). Jetzt
  `steam://launch/<id>/Option2` (Steams erste Mac-Option, wenn kein anderer ihren Typ hat; `steamui.dylib` kennt die
  Namen). Warum Steams Frage-Fenster nicht nach vorn kam: Seine Fenster gehören „Steam Helper“ (`com.valvesoftware.steam.helper`, Agent-App), nicht `steam_osx`, und seit macOS 14 kommt eine App nur nach vorn, wenn die aktive ihr den Vortritt lässt. `MacSteam.show`/`ask` holen jetzt den Prozess mit Steams Fenster per `yieldActivation` + `activate` (wie bei Spielen). **Live 8.11.:** Drawful 2 startet ohne Frage (12:54, `steam://launch/442070/Option2`). Mit eigenen Startparametern (`steam://run`, Steam fragt) kam Steams Store nach vorn, aber keine Frage zu sehen: `open/main` legte den Store über das kleine Fenster. Jetzt bleibt `open/main` weg, wenn Steam auf die Startart wartet und ein kleines Steam-Fenster da ist; `show` schreibt Steams Fenster ins wine.log. **Für 0.3.3 prüfen:** Mac-Spiele mit mehreren Startarten vom Typ `none`/leer (Project Zomboid, Golf With Your Friends, Amnesia, Arma 3, 7 Days to Die) fragen weiter, `steam://launch` kennt dafür keinen Namen. Kandidat: `steam_osx -applaunch <id>`, das auch Argumente nimmt.
  **Live prüfen:** Drawful 2 startet ohne Frage.

## 0.3.3: Steam nur bei Bedarf, Mac-Startarten (Zweig `claude/steam-on-demand-033`)

- **Steam nur bei Bedarf (seit 9.11. auch am Netzteil, wenn niemand da ist; `SteamOnDemand.swift`):** Steam schläft, wenn Nightforge 30 min nicht vorne war und nichts es braucht: kein Spiel oder Start, kein Download bei Nightforges Steam, kein Spiel in den letzten 5 min (Cloud), kein Steam-Fenster, kein Client-Update, Anmeldung gemerkt. Es wacht auf, wenn Nightforge nach vorn kommt, Strom angesteckt wird oder „Spielen“ kommt. Warum 30 min: Ein Steam-Start kostet etwa so viel CPU wie 40 min Leerlauf (3,7 %). **Live prüfen:** Akku, Nightforge 30 min im Hintergrund: im `wine.log` „Steam sleeps“, keine Steam-Prozesse; zurück zu Nightforge: „Steam wakes“, angemeldet; danach Spiel starten; ein Spiel direkt aus dem Schlaf über eine Verknüpfung.
- **Mac-Spiele mit Startarten `none` oder leer:** `steam_osx -applaunch <id>`, Argumente gehen mit (`MacSteam.applaunch`); zeigt das Log nach 15 s nichts, wieder `steam://run`. **Live prüfen:** Project Zomboid, Golf With Your Friends, Amnesia, Arma 3 oder 7 Days to Die: Spiel startet ohne Frage in Steam für Mac.

## Audit 0.3.2 (8.11., `docs/AUDIT-0.3.2.md`)

Behoben auf `claude/audit-032-723be8`: Overwatch ohne D3DMetal (fragt jetzt vor dem Start), Neustart bei hängendem Steam, „Spiel neu starten“ gegen das Spielende, Controller-Hinweis beim nächsten Spiel, signierter Helper, GOG-Preise außerhalb des Euro-Raums, feste Schrift auf `TypoCover`.
**0.3.3 (`claude/audit-033`):** Profilfeld `needsRosettaLibrary`, A9–A13 behoben, A8 bleibt bewusst so. Die Profiländerung braucht die signierte Liste (`scripts/sign-lists.sh`), sonst verliert 0.3.3 bei Overwatch die Frage nach D3DMetal.

## 0.3.1: Hänger-Fixes live prüfen (H1–H3 der Codeprüfung, Zweig `claude/h1-h3-031`)

Gebaut und mit Stand-ins getestet (`tests/SubprocessTest`, `tests/QuitScriptTest`, `tests/CompleteRemovalTest`), noch nicht in der
echten App gesehen. Beschreibung der Risiken: `docs/CODE-PRUEFUNG.md` (Zweig `claude/code-review-plan-2f9ae5`, 87e6ef1).

- **Was sich ändert:**
  - `Subprocess.run(…, timeout:)` (neu, `Subprocess.swift`): `Engine.stopAll` (`wineserver -k` 15 s), `Engine.ownProcesses`
    (`ps` 5 s, über `Engine.processTable`), `importRegistry` (regedit 30 s, `DetachedProcess.waitUntilExit(timeout:)`/`end()`),
    `open` und `codesign` in `Detached.swift` (10 s/30 s). Ein Befehl, der nicht zurückkommt, wird beendet (SIGTERM, nach 2 s SIGKILL).
  - „Komplett entfernen“ (`CompleteRemoval`): Steam wird höchstens 20 s freundlich beendet (`withDeadline`), dann SIGKILL für alles, was
    aus Nightforges Ordner läuft (`proc_listallpids`, kein `ps`, kein `wineserver -k`), und für ein wartendes `steam-shutdown.sh`.
    Die Zeile unter dem Knopf zeigt die Phase. Ein Ziel, das sich nicht löschen lässt, hält die anderen nicht auf; die Einstellungen
    bleiben dann stehen, die Meldung nennt, was blieb („Nicht alles ließ sich löschen (…)“). „Spielstände nicht kopiert“ kommt nur noch,
    wenn es wirklich das Kopieren war (dann ist nichts gelöscht). Ordner ohne Schreibrecht werden beschreibbar gemacht und noch einmal versucht.
  - Beenden-Skript: „Nightforge läuft wieder“ heißt jetzt, dass eine Befehlszeile mit dem Programm *dieser* App BEGINNT (nicht nur
    den Pfad nennt) und nicht die beendende Nightforge selbst ist. Wartet höchstens 12 h auf ein Spiel oder einen Download
    (`NIGHTFORGE_QUIT_LIMIT`, Sekunden) und lässt dann alles, wie es ist. Ein pausierter Download (`StateFlags` 512) und ein Rest
    ohne Manifest in `steamapps/downloading` halten Steam nicht mehr.
  - Die Entfernung braucht kein `ps` mehr für das Beenden-Skript: es schreibt seine PID in `steam-shutdown.pid` neben sich (und
    löscht sie am Ende), die Entfernung beendet genau diese PID (nur wenn sie eine `/bin/bash` ist, die beim Schreiben der Datei
    begann). Ein Skript aus einer Nightforge von davor wird über seine Befehlszeile gefunden (`ps`, höchstens ~9 s). Grund: Am 3.11. um
    0:30 hing `ps -ax` auf dem MacBook für alle Aufrufer (56 feststehende `ps`, `ps -p 1` antwortete, SIGKILL half nicht).
  - **`ProcessList`** (`Subprocess.swift`): alle `ps -axo`-Aufrufe (`Engine.processTable`/`ownProcesses`/`isSteamRunning`, `GameProcesses.table`,
    `GameTestRun.ps`, `Legendary.processTable`) laufen mit Frist (4 s); verfehlt `ps` sie, wird eine Minute lang gar keins mehr gestartet
    (jedes wäre nur ein weiteres, das nie endet, und ein weiterer Wartender – oft der Hauptthread). In der Minute bekommen Aufrufer, die eine
    alte Liste vertragen (`isSteamRunning` & Co., `GameProcesses.tableForWatching` für die Spielerkennung), die letzte gute (bis 10 Minuten
    alt), die anderen (Spiel beenden) nichts. `nettop` in `MacSteamProgress` hat ebenfalls eine Frist. Anlass: 3.11. ab ~0:40 hing
    `ps -ax` auf dem MacBook für alle Aufrufer (angehaltene Wine-Prozesse nach einem abgebrochenen winedbg), Nightforge (e8f11cc) stand
    auf dem Hauptthread in `watchDrives` → `Engine.isSteamRunning` → `ps`. Offen: die übrigen `waitUntilExit`/`readDataToEndOfFile`-Stellen
    (Liste in `docs/CODE-PRUEFUNG.md`), und dass der Hauptthread bei einem ersten verfehlten `ps` einmal bis ~6 s steht.
  - **„Ausfall“ ist nicht „leer“** (`ProcessListing`: `.fresh` / `.old` / `.unavailable`): Wer aus einer leeren Prozessliste schloss („Spiel beendet“,
    „Steam läuft nicht“, „kein Download“), tut das bei hängendem `ps` nicht mehr. Der Vorhang (`GameProcesses.curtainLook`) und die Spielerkennung
    (`GameProcesses.runningNow`) nehmen die letzte gute Liste und entscheiden ohne Liste nichts (der Vorhang gibt nach 3 Minuten auf, der Spieletest
    nach 2); `Engine.steamRunningKnown`/`windowsGameRunningKnown`/`ownProcessesKnown` sind `nil` ohne Liste. Dort, wo „nicht laufend“ etwas
    Zerstörerisches erlaubt, gilt jetzt „nicht bekannt“ als „läuft vielleicht“: `applyRetinaMode` (und damit auch Epic/GOG-Spiele, H4 der Prüfung),
    `removeUnusedComponents`, die Haltezeit der Engine-Kopien, Verschieben von Spielen, `startSteam`s Guide-Knopf, `ensureSteamRunning`,
    `GameResolution.fit`, die Download-Erkennung von Epic/GOG (die letzte bekannte Menge) und im Launcher der Block „Steam läuft nicht“ (dort schreibt
    später `SteamProgram.apply` – kleinkram baut es auf `Engine.steamRunningKnown == false`).
    Nachprüfung (`docs/REVIEW-STAGING-031.md`, Nachtrag, N1/N3/N4/N7/N12): **Eine alte Liste sagt nur „da“, nie „weg“** (`GameProcesses.Presence`:
    `running` / `gone` / `unknown`; „weg“ nur aus einer Liste, die eben erfragt wurde). Die Beobachtung der ersten Sekunden eines Starts
    (`FirstSecondsWatch`) zählt Blicke ohne Antwort weder für noch gegen das Spiel (30 in Folge: „unbekannt“, das nichts lernt: weder Rückstufung der
    Engine noch ein zweiter Start; die Mac-Fassung bekommt dann kein `MacHealth.confirm` und keinen Absturzbericht), `stillRunning` vor dem nächsten Weg
    und `bringToFront` ebenso, der Vorhang entscheidet bei einer alten Liste ohne das Spiel nichts. `SteamStartCheck` urteilt ohne Liste nicht
    (`Signs.running` ist `Bool?`). `curtainLook` liefert die Fragesteller von macOS aus derselben Liste (ein `ps` je Blick). `ensureEngine` (alte
    Engine-Ordner), `installMsync` und `applyMsyncMode` warten bei unbekannter Sitzung (`SetupError.sessionUnknown`, nichts vermerkt).
    `Engine.lastSteamStart` liegt hinter einem `LockedValue`.
  - **Tests brauchen kein systemweites `ps` mehr.** `ProcessList.source` nimmt eine Liste von außen an (dann wird nichts gestartet);
    `tests/Shared/FakeProcesses.swift` baut sie aus Zeilen oder aus den eigenen PIDs der Testprozesse (libproc und deren Argumente, nie eine Liste
    aller). Umgestellt: CompleteRemoval, DetachedProcess, Epic, GOG, GameOverlay, MacVersion (der `ps`-Ersatz liest eine Datei mit den
    Stand-ins, echtes `pgrep` ist weg), SteamBackground; QuitScript und Subprocess nutzten nur Ersatzprogramme. Die eine Reihe, die das echte
    `ps -ax` fragt, ist `tests/ProcessListLive/run.sh` (kein `*Test`, `scripts/run-tests.sh` läuft sie nicht; die CI schon, lokal nur auf Wunsch).
    Die neun Reihen liefen mit gesperrtem Start von `ps`, `pgrep`, `pkill` und `top` (`sandbox-exec`): acht grün; DetachedProcessTest
    nicht aussagekräftig, solange die Hilfs-App nicht über Launch Services startet (siehe unten).
  - `CompleteRemoval.Places()` zeigt außerhalb der App (ohne Bundle-ID `io.github.lordhayne.nightforge`, also in jeder Testbinary)
    ins Leere und nimmt die Domäne `nightforge.not-the-app`: ein Test, der einen Ort zu überschreiben vergisst, löscht nichts
    Echtes, und `CompleteRemoval.run()` verweigert sich dort (`requireApp`, bevor etwas beendet wird). Zeigt ein Test einen Ort selbst auf
    das Echte (die Domäne der App, Nightforges Datenordner, die Caches, die Spiel-Apps, oder die Bundle-ID mit dem Library-Ordner des Spielers),
    verweigert auch `remove` (`namesTheRealApp`, `notTheApp`), bevor es etwas anfasst. (Der Punkt unter „Wartbarkeit“, `settingsDomain` falle auf
    die echte Domäne zurück, war damit schon erledigt und ist gestrichen.)
  - **Steam geht nach dem Beenden schneller aus** (war: immer 30 s Cloud-Wartezeit, dann `-shutdown`, dann `wineserver -k`): Das Beenden-Skript
    bekommt als 8. Argument, wann zuletzt ein Spiel lief oder zu starten gebeten wurde (`Engine.lastGameActivity`, gesetzt bei „Spielen“
    und solange die Spielerkennung ein Spiel sieht), und wartet die 30 s nur, wenn das weniger als 5 Minuten her ist (oder es selbst ein Spiel
    laufen sah). Sonst sofort `-shutdown`. Nach „Spielen“ und sofortigem Beenden (Nightforge beenden nach dem Start) bleibt die Wartezeit, damit ein
    Spiel, das noch nicht in der Prozessliste steht, nicht unter Steam weggeräumt wird.
  - **`-shutdown` nie an ein Steam, das nicht läuft** (es würde ein neues starten): `Engine.stopSteam` fragt nach dem Warten auf Steams Update
    noch einmal, ob es läuft (die Schritte sind jetzt als `stopSteam(_:running:installing:shutdown:hardStop:)` prüfbar, `tests/SteamStopTest`);
    das Skript tut es schon nur bei laufendem Steam. Ignoriert Steam das `-shutdown`, folgt nach 20 s `wineserver -k` (beides war so, jetzt getestet).
- **Live zu prüfen** (alles im Test-HOME `build/fh`, nicht im eigenen Konto; „Komplett entfernen“ nie mit dem echten HOME):
  1. Entfernen mit laufender, angemeldeter Steam: die Zeile wechselt „Steam und Wine werden beendet …“ → „Spielstände werden kopiert …“ →
     „Dateien werden gelöscht …“, Nightforge geht in den Papierkorb und endet, nach dem Beenden liegt nichts mehr im Test-HOME außer
     `Documents/Nightforge Saves` (`find build/fh -newer …`; besonders `Saved Application State` und `Preferences`, die AppKit beim
     Beenden neu schreiben könnte).
  2. Dasselbe, nachdem sich Steam abgemeldet hat (die Lage am Mac mini): darf nicht länger als ~25 s bis zum Löschen brauchen. Hängt es
     doch, in der Aktivitätsanzeige „Prozess analysieren“ und den Stapel aufheben.
  3. Entfernen mit absichtlich veraltetem Log: `bootstrap_log.txt` des Test-Prefix mit einem Block, der in „Found pending update“ endet,
     und Steam läuft: früher 120 s Warten, jetzt höchstens 20 s.
  4. Löschfehler: in `build/fh/Library/Caches/Nightforge` eine Datei mit `chflags uchg` sperren, entfernen: Meldung nennt „Nightforge“,
     der Rest ist weg, die Einstellungen bleiben; `chflags nouchg`, zweiter Versuch geht durch.
  5. Ein wartendes Beenden-Skript: Nightforge beenden, während ein Download läuft (neben dem Skript liegt `steam-shutdown.pid`,
     `ps` zeigt `steam-shutdown.sh`), Nightforge neu starten und entfernen: das Skript ist danach weg, die PID-Datei auch.
  6. Beenden-Skript, mit der installierten Nightforge: daneben einen Entwicklungsbau (anderer Ordner) offen lassen, die installierte beenden:
     Steam und die Wine-Sitzung gehen nach ~30 s trotzdem (früher blieben sie, weil der Entwicklungsbau als „wieder geöffnet“ zählte).
  6b. Nightforge beenden ohne Spiel in den letzten 5 Minuten: Steam und die Wine-Sitzung sind in wenigen Sekunden weg (nicht nach ~1 Minute).
     Ein Spiel starten und Nightforge sofort beenden (Nachher-Einstellung „Beenden“): das Spiel läuft weiter, Steam wird nicht darunter beendet.
     Ein Spiel beenden und Nightforge innerhalb einer Minute beenden: ~30 s Wartezeit, dann Steam aus.
  7. Pausierter Download: in Steam einen Download pausieren, Nightforge beenden: Steam geht nach ~30 s aus, kein `steam-shutdown.sh` bleibt.
     Aktiver Download: Steam bleibt, das Skript wartet; Nightforge wieder öffnen beendet das Skript.
  8. Spielstart nach einem festgefahrenen Wine (nur im Test-HOME: den `wineserver` des Test-Prefix mit `kill -STOP` anhalten, ein
     Spiel starten): „Startet …“ endet nach der Frist von `importRegistry` (30 s) mit einem Fehler oder einem Neustart von Steam, statt für
     immer zu stehen. Danach `kill -CONT`/beenden.
- **Nicht gemacht (bleibt für den Umbau):** die übrigen 17 `waitUntilExit()` (Liste in `docs/CODE-PRUEFUNG.md`, H2), die Wartezeit auf
  „installing“ in `stopSteam` (M6), `ComponentStore` entpackt auf dem Actor (M1), `windowsGameRunning` in `applyRetinaMode` (H4).

## Nach dem Engine-Wechsel neu prüfen

Die Tests vom 26.10. liefen größtenteils noch auf Wine 11.18 (Gcenx). Seit PR #7 läuft winecx 4.7.3.

- **Spieletest über Nacht** (2.11., Zweig `claude/angry-heisenberg-1f2283`): Nightforge spielt alle installierten Spiele
  selbst durch – über den normalen Start mit Leiter und Vorhang, bis 120 s auf das Bild, dann 60 s laufen, beenden wie
  „Spiel beenden“ im Overlay – und schreibt `GameTests/<Datum>/report.json` und `report.md` in Nightforges Support-Ordner.
  Nur über den Schalter `defaults write io.github.lordhayne.nightforge gameTest -bool true` (einmalig, wird beim
  Start gelöscht), Abbruch mit `gameTest.stop`. Misst zu Beginn die Systemlast (wartet bis 5 min, bis sie unter der
  Hälfte der Kerne liegt) und vor jedem Spiel; FPS unter hoher Last sind markiert – also nachts auf dem MacBook, wenn keine
  Sitzung baut. Mit `gameTest.basket` (compat-dbs `testkorb.json`) spielt er die installierten Korb-Spiele zuerst, nach
  `score`, und trägt `hint`/`standsFor` in den Bericht ein. Lädt und installiert nichts: Spiele mit Update, fehlenden Laufzeiten,
  D3DMetal-Einrichtung, Anmeldung oder Anti-Cheat stehen unter „Nicht gestartet“. `scripts/import-game-test.py` bringt
  den Bericht nach `docs/spieletest/`. Offen: der erste Lauf mit dem Nutzer, danach nach jeder Engine-Änderung; die
  Einträge (`game`, `store`, `storeID`, `result`, `way`, `issues` wie `compat-report.yml`) in die Kompatibilitätsliste zählen.
  Die zweite Fassung eines Spiels (Windows-Rest neben der Mac-Version) testet er nicht, nur die gewählte.
  Erster Live-Lauf 2.11. 23:37: L4D2 bei Steams Frage nach 3 s abgebrochen, Steam startete es trotzdem (zwei Spiele
  gleichzeitig); Wukong „hängt“, weil die Claude-App vorne war. Behoben auf `claude/game-test-fixes` (30 s für Steams
  Frage, späte Prozesse beenden, Nightforge vor jedem Spiel nach vorn).
- **Steams Frage beim Start** (`claude/game-test-fixes`, 2. Commit): Steams Fenster weiter nach 3 s, aber Vorhang weg und
  „Im Steam-Fenster bestätigen“ erst, wenn die Frage 5 s danach noch steht (`LibraryModel.steamQuestionStep`). Grund: Von
  129 ShowInterstitials-Wartezeiten im Log gingen alle über 4 s erst nach dem Zeigen des Fensters weiter, 0–2 s danach.
  Live prüfen: Wukong-Benchmark (echte Frage, kommt jetzt 5 s später) und ein Spiel wie L4D2 (kein Vorhang-Flackern).
- **Getestete Spiele auf winecx gegenprüfen.** Palworld (DXMT, 60 FPS), Deadlock (DXVK, 60–120 FPS),
  Left 4 Dead 2 (WineD3D) und 7 Days to Die. Die Ergebnisse und Profile in
  `profiles/mac.json` beziehen sich auf 11.18. OxyRail ist am 28.10. auf winecx bestätigt: DXMT mit MetalFX,
  nach dem Laden gleichmäßig 59,7–59,9 FPS am 60er-Limit, laut Thomas scharf und flüssig.
- **Left 4 Dead 2.** Auf 11.18 scheitert DXVK an seinen Puffern (`vkCreateBuffer`, MoltenVK lehnt
  externe Speicher-Handles ab). WineD3D läuft, stürzt aber nach etwa einer Minute ab, und im Spiel fehlte der Ton.
  `-vulkan` (Valves DXVK) und WineD3D mit Vulkan starten nicht. Auf winecx (26.10.) scheitert DXVK schon früher:
  `VK_ERROR_FEATURE_NOT_PRESENT` bei `vkCreateDevice`, weil der Vulkan-Layer dort nicht geladen wird (siehe
  „Aus dem Code-Audit“ → Vulkan-Layer). WineD3D bleibt der Weg. Zum Ton:
  In der Cloud-Konfiguration stehen `volume "0.008"` und Quadro-Lautsprecher, also erst im Spiel unter
  Optionen → Audio hochdrehen, bevor man Wine verdächtigt. Stürzt am 28.10. weiterhin ab, noch nicht genauer
  untersucht.
- **DXVK unter winecx gar nicht nutzbar?** Ursache am 3.11. eingegrenzt: Es fehlt der Vulkan-Loader, also auch der
  Layer. Die Probe dazu und der Weg über `CX_LIBVULKAN` stehen unten bei „Vulkan-Layer und winecx“. Mafia II (31.10., GOG) scheitert genau wie L4D2: `vkCreateDevice` lehnt das
  5. und 39. Feature ab (`geometryShader`, `shaderCullDistance`), „DxvkAdapter: Failed to create device“ – viermal in
  `Logs/wine.log`, dreimal davon gleich nach Steams `gldriverquery`. DXVK-macOS 1.10.3 verlangt beide; ohne den Vulkan-Layer
  (winecx hat keinen Loader) bleibt das so. Für D3D10/11 vermutlich genauso (Geometry-Shader ab Feature-Level 10) – mit
  einem D3D11-Spiel auf DXVK nachprüfen. Gebaut: Unter winecx (`Engine.vulkanLayerLoads` false) ist die D3D9-Leiter nur
  noch „WineD3D“ (seit 1.11.; vorher „WineD3D, DXVK“, und ein frühes Ende schaltete Mafia II auf DXVK weiter, das hier nie
  geht). Mit KosmicKrisp (Branch `claude/quirky-clarke-81fd65`) kommt DXVK für D3D9 zurück auf die Leiter. DXVKs Fehlerzeilen
  zählen nur noch für einen Start auf DXVK (`GameLog.graphicsFailed(…, layer:)`) – das Log ist geteilt.
  Der Ausweg ist KosmicKrisp (unten bei „Vulkan-Layer und winecx“): Er meldet `shaderCullDistance` schon lange und
  `geometryShader` seit Mesa 14f59d06 (29.10.2026). Seit dem Zweig `claude/quirky-clarke-81fd65` ist die Leiter mit den
  Komponenten `kosmickrisp` und `dxvk` „DXVK, WineD3D“, und DXVKs Direct3D 9 läuft dann über KosmicKrisp.
  Die D3D9-Leiter in `LaunchHealth.attempts` fragt das Profil nicht. Ein Profil mit `graphics` ändert für D3D9-Spiele nur
  „Am verträglichsten“ (`ladder`). Für Mafia II reicht das, weil winecx ohnehin mit WineD3D beginnt.
- **Andere Source-Spiele** (Team Fortress 2, Garry's Mod): Sie bekommen jetzt dieselbe DirectX-9-Leiter wie L4D2.
  Noch kein einziges getestet.
- **Unreal-Spiele allgemein.** Bis 26.10. bekam kein Unreal-Spiel DXMT. Die Einstellungen reichten nur drei
  Ordner tief, `<Projekt>/Binaries/Win64/*-Shipping.exe` liegt auf Ebene 4. Wer ein Unreal-Spiel für
  „läuft schlecht“ hielt, sollte es erneut versuchen (z. B. Marvel Rivals).
- **msync (PR #1)** ist auf 11.18 portiert. winecx bringt ein eigenes msync mit, der Patch greift dort nicht.
  Klären, ob der 11.18-Weg noch gebraucht wird. Unter winecx meldet das Log bei jedem Steam-Start
  `msync: up and running` (Test vom 28.10.), also ist dessen eigenes msync aktiv. Beide haben denselben Fehler beim
  Thread-Ende (unten „Engine-Arbeit“). Für winecx behebt ihn `enginefix` (Stück B).

## Ladescreen-Audit (8.11.) – Zweig `claude/ladescreen-audit-2f71a4`, live prüfen

Bericht und Live-Liste: `docs/AUDIT-LADESCREEN.md`. Behoben: schwarzes Schutzfenster galt als Bild (Overwatch 13:40), das
Zeiger-Panel nahm Steam Helper die Tasten, Vorhang ab „Spielen“ auf beiden Steam-Wegen, Steams Store über seinen Dialogen,
`MacSteam.hide` jetzt mit Helper, der Vorhang folgt dem Anzeigemodus, Esc auf dem Vorhang.
Für 0.3.3: kein Ausweg vom Vorhang ohne Spielprozess (B2), Steams Frage auf dem Vorhang statt ohne ihn (B3, Board),
Epic/GOG-Vorlauf unter den Vorhang (B4), Hinweise nehmen den Vorhang weg (B5), `GameStage` holt ein endendes Spiel zurück (B1).

## Vorhang und Bühnenwache (0.3.2) – Zweig `claude/vorhang-032`, live prüfen

- **Was war:** Nightforges Zeiger-Panel (`InputRouter.pointerOverGame`) nahm dem Spiel 50 ms die Tasten. Wine meldet das dem
  Spiel als verlorenen Fokus, und Unity und Unreal minimieren sich dann im Vollbild (The Forest, 6.11. 21:53). Das Panel läuft
  jetzt nie über einem Spiel mit Bild; `GameStage`/`LibraryModel.watchStage` holen ein verschwundenes Spiel zurück.
- **Preis:** Mit dem Pad kann der Zeiger über einem Spiel stehen bleiben, das ihn nicht selbst versteckt, wenn das Bild kam,
  bevor das Spiel 1 s vorne war. Offen: ein Weg ohne Tastenwegnahme. Anfangen bei `watchCurtain` (Zeiger-Block).
- **Live offen:** ABZU verschwand erst 10–20 s nach dem Vorhang; nur die Log-Zeilen `Stage …`, `In front over the page`,
  `Pointer: …` zeigen, ob das dieselbe Ursache war. Valheim: Ob die Seite über dem Spiel lag oder macOS Nightforge die Front
  gab, ist nicht bewiesen; beide Wege sind jetzt abgefangen.
- **Direct:** Nach dem Zurückholen stand die Metal-HUD auf Composited (The Forest). Noch nicht angegangen.

## Engine-Arbeit (ab 0.3.x, seit 2.11.)

Der Nutzer hat am 2.11. entschieden: Wichtige Engine-Verbesserungen kommen in 0.3.x, sobald etwas eindeutig nicht läuft,
nicht erst mit 0.4. Deshalb ist die Arbeit in Stücke geschnitten. Jedes lässt sich für sich mergen, und bei jedem steht,
ob es ein App-Release braucht oder über die Profil- bzw. Komponentenliste zu den Spielern kommt.

- **Stück A, Overwatch** (Zweig `claude/engine-04-overwatch`): `GameAnalysis` (DXMT zuerst), `LaunchHealth` (kein
  „läuft“ ohne Fenster), die Testschalter. **Braucht ein App-Release (0.3.x).** Über die Profilliste allein geht es
  nicht: 0.3.0 wertet bei „nur DirectX 12“ das `graphics` eines Profils gar nicht aus. Das `notYet` im Profil fällt über die
  Profilliste weg, sobald der Live-Test grün ist **und** das 0.3.x mit diesem Stück draußen ist. Vorher liefe Overwatch
  unter 0.3.0 wieder auf D3DMetal.
- **Stück B, `enginefix`** (Zweig `claude/engine-04-703c49`, auf Stück A): msync-Fix und Downmix als eigene Komponente.
  **Braucht einmal ein App-Release** (`Engine.installEngineFix`, eine 0.3.0 kennt die Komponente nicht und lässt sie
  liegen). Danach kommen neue Stände allein über die Komponentenliste: ein neuer Patch, ein Lauf von `enginefix.yml` auf
  `main`, der nächtliche `components.yml`. Workflow und Patches können auch vor dem App-Release nach `main`: Das Release
  entsteht dann schon, und `sources.json` führt es als `optional`.
- **Stück C, Control** (Zweig `claude/engine-04-control`, auf Stück A): DX12-Programm erkennen, Programmwahl,
  Epic-Profile beim Start. **Braucht ein App-Release (0.3.x).** Das Control-Profil
  (`epic.calluna`, `gog.2049187585`) kommt über die Profilliste, wirkt aber erst mit diesem Release: 0.3.0 startet
  Epic-Spiele ohne Profil und kennt `Control_DX12.exe` nicht.

### Control startet nicht (Epic, GOG; Stück C)

Befund vom 2.11. (Nutzer, Release 0.3.0): Epic startet `Control.exe`, ein kleiner Starter, der an `Control_DX11.exe`
übergibt. Direkt nach „Using feature level D3D_FEATURE_LEVEL_11_0“ kommt ein Seitenfehler auf Adresse 0. Das passiert auf
DXMT und auf DXVK, ein Fenster erscheint nie. Laut Mac-Quellen läuft Control nur als `Control_DX12.exe` mit D3DMetal
(`docs/recherche/mac-kompatibilitaet.md`). D3DMetal stand nicht auf der Leiter, weil `GameAnalysis` gar kein
DirectX fand: Die Renderer liegen in DLLs, die sie nicht ansieht.

Gebaut:

- `GameAnalysis`: Programme neben dem des Stores, die DX12/D3D12 bzw. DX11/D3D11 im Namen tragen, zählen als
  DirectX-12- und DirectX-11-Weg. `d3d12Program` merkt sich das DX12-Programm. Control gilt damit als DirectX 11 + 12.
- `GameProgram`: welches Programm startet. Zuerst die Wahl in den Optionen, dann das Profilfeld `executable`, dann auf
  D3DMetal das DX12-Programm, sonst das des Stores. Nur für Epic und GOG, die Nightforge selbst startet. Epics
  Anmeldeparameter gehen mit, ein anderes Programm läuft in seinem eigenen Ordner. `wine.log` meldet
  „<Spiel> starts Control_DX12.exe on d3dmetal instead of Control.exe“.
- Optionen: D3DMetal ist seit de1f146 (koordinierende Session) für jedes DX11-Spiel wählbar und dessen letzter Weg, sobald
  es eingerichtet ist. Live: `Control_DX11.exe` läuft darauf. Wer D3DMetal ausdrücklich wählt, bei dem bekommt Unreal
  `-dx12` und Unity `-force-d3d12`, und die Erklärzeile sagt, was D3DMetal zeichnet. Für Epic- und GOG-Spiele mit 2 bis 4 Programmen gibt es die Zeile „Programm“ (Automatisch oder eines
  davon).
- Die D3DMetal-Frage kommt auch, wenn das Profil D3DMetal nennt und das Spiel ein eigenes DX12-Programm hat.
- Epic-Spiele starten jetzt mit ihrem Profil (`epic.<namespace>`, der Namespace aus `Epic/library.json`). Davon
  profitiert auch Sonic Mania, dessen `iniSettings` (Vollbild) bisher nie angewendet wurden.
- Profil Control: `graphics: d3dmetal`, für Epic und GOG. `profiles.json` hat den neuen `generated`-Stempel, damit die
  Kopie im Build die ältere Online-Liste schlägt. Beim Merge nach `main` gibt es dort einen Konflikt, weil der
  nächtliche Lauf `profiles.json` neu schreibt. Dann einfach neu bauen lassen.
- Die Leiter selbst bleibt, wie sie war (D3DMetal ohne Argumente). So behalten Wukong und The Last Caretaker ihren
  bestätigten Weg.
- `LaunchHealth` (eigener Commit, lässt sich allein übernehmen): Bisher fing ein Spiel mit geänderter Leiter von vorn an.
  Wächst die Leiter nur am Ende (D3DMetal als letzter DX11-Weg), behält das Spiel jetzt, was es gelernt hat. Ohne das
  wäre jedes DX11-Spiel einmal auf DXMT zurückgefallen, auch eines, das DXVK gelernt hatte.

Live-Test (der Nutzer setzt die Grafik vorher auf „Automatisch“): Control (Epic) starten. Ist D3DMetal nicht
eingerichtet, kommt erst die Frage danach. Dann muss `Control_DX12.exe` auf D3DMetal laufen, siehe die Zeile in
`wine.log`. Danach die GOG-Fassung. In den Optionen prüfen: Grafik bietet D3DMetal, die Zeile „Programm“ zeigt
Control, Control_DX11 und Control_DX12. Sonic Mania (Epic) startet jetzt im Vollbild.

Die Programmwahl für Steam ist gebaut, siehe den nächsten Abschnitt. Control gibt es bei Steam ohnehin als Mac-Version.

### Programmwahl für Steam-Spiele (Zweig `claude/steam-programm`, auf 29e458a): Live-Test offen

Befund vom 3.11. aus `steamclient64.dll` und `SteamUI.dll` von Nightforges Steam, die appinfo-Daten von
api.steamcmd.net:

- Steam startet das Programm aus der appinfo-Startoption. Zu einem anderen Programm gibt es zwei Wege:
  - **LaunchOptions mit `%command%`:**
    - steamclient sucht `%command%` in den LaunchOptions des Spiels (`V_stristr`, Groß- und Kleinschreibung
      egal) und setzt dort seine eigene Startzeile ein.
    - Das Ergebnis zerlegt es wie eine Shell (`V_ParseShellCommandLine`). Das erste Wort ist das Programm,
      Steams eigenes Programm folgt als Argument. Der Arbeitsordner bleibt der der Startoption.
    - Steam liest die LaunchOptions beim Start aus `userdata/<id>/config/localconfig.vdf`
      (`UserLocalConfigStore › Software › Valve › Steam › apps › <id> › LaunchOptions`). Beim Beenden schreibt es
      seine Kopie zurück. Schreiben darf Nightforge sie also nur, solange Steam nicht läuft.
  - **Steams eigene Startoptionen nach ihrem Typ:**
    - `steam://launch/<id>/<Typ>` startet die Startoption dieses Typs direkt, ohne Steams Frage nach der Startoption.
    - Typen sind SafeMode, Multiplayer, Config, Server, Editor, Manual, Benchmark und Option1 bis Option3. Die
      Tabelle der ELaunchOptionType-Namen steht in SteamUI.dll.
    - Argumente nimmt dieser Weg nicht mit.
- Rocket League (252950) hat zwei Windows-Startoptionen:
  - Eintrag 0 (Standard): `Binaries/Win64/RocketLeague_EAC.exe`
  - Eintrag 4, Typ `option1`: `Binaries/Win64/RocketLeague.exe`, „Rocket League with Anti-Cheat Disabled (Mods and
    Limited Online Play)“
- Control (870780) hat bei Steam für Windows nur `Control.exe`. `Control_DX12.exe` geht dort nur über die LaunchOptions.

Gebaut:

- `SteamProgram.route` trifft dieselbe Wahl wie bei Epic und GOG (`GameProgram.resolve`): die Wahl in den Optionen,
  dann das Profilfeld `executable`, auf D3DMetal das DX12-Programm.
  - Als Programm des Stores gilt die Startoption ohne Anti-Cheat, wenn es eine gibt, sonst Steams Standard.
- Daraus folgt der Startweg:
  - **Steams Standardprogramm:** `-applaunch` wie bisher. 7 Days to Die behält sein `-forceeac off`.
  - **Programm einer eigenen Startoption mit eindeutigem Typ** (nicht für einen Beta-Zweig):
    `steam://launch/<id>/<Typ>`.
    - Rocket League startet so `RocketLeague.exe` ohne EAC.
    - Argumente von Nightforge (Profil, Leiter, eigene) kommen auf diesem Weg nicht mit; `wine.log` nennt sie.
  - **Jedes andere Programm im Spielordner:** LaunchOptions `"<Windows-Pfad>" %command%`, dazu `-applaunch` mit den
    Argumenten wie bisher.
- `localconfig.vdf`:
  - Nightforge ändert nur die eine Zeile. Der Rest bleibt, wie Steam ihn schrieb (wie beim Guide-Knopf).
  - Eigene LaunchOptions des Spielers bleiben unangetastet: alles, was nicht genau `"…\X.exe" %command%` ist.
  - Geht die Wahl zurück auf Steams Programm, verschwindet Nightforges Zeile wieder.
- Ablauf beim Start:
  - Der Start notiert, was in den LaunchOptions stehen soll (`SteamProgram.prepare`).
  - Weicht eine Datei davon ab und läuft Steam, startet Steam neu wie bei geänderter Umgebung. Das passiert nicht,
    solange ein Windows-Spiel läuft.
  - Geschrieben wird beim Start von Steam (`Engine.startSteam`, `Launcher.launch` ohne laufendes Steam), für jedes
    Konto in `userdata`.
- Die Zeile „Programm“ in den Optionen (2 bis 4 Programme) gibt es jetzt auch für Steam-Spiele.
- `SteamCommands.isLaunch` erkennt auch `steam://launch/<id>/`.
- Test: `tests/SteamProgramTest` arbeitet mit nachgebauter appinfo und localconfig im Temp-Ordner.

Live-Test (nach dem Neustart des Macs; noch nichts davon ist live geprüft):

1. Ein Steam-Spiel mit 2 bis 4 Programmen nehmen, oder Control, falls die Windows-Fassung da ist. In den Optionen ein
   anderes Programm wählen und starten. Erwartet:
   - Steam startet einmal neu.
   - `wine.log` hat „<Spiel> starts X.exe on <Weg> instead of Y.exe (LaunchOptions)“.
   - Das gewählte Programm läuft.
   - In `userdata/<id>/config/localconfig.vdf` steht `"LaunchOptions" "\"…\\X.exe\" %command%"`.
2. Zurück auf „Automatisch“ und starten. Erwartet: wieder ein Steam-Neustart, die Zeile ist weg, Steams Programm läuft.
3. Rocket League, falls es in der Bibliothek ist, starten. Erwartet:
   - keine Steam-Frage nach der Startoption
   - `RocketLeague.exe` läuft
   - `wine.log` hat „starts Steam's launch option Option1 (RocketLeague.exe)“
   - Das Offline-Spiel geht.
4. Offen, das zeigt erst der Live-Test:
   - Stört Steams Programmpfad als erstes Argument ein Spiel? Unreal-Shipping-Builds ignorieren ihn.
   - Kommt `steam://launch` auch an, wenn Steam erst mit diesem Aufruf startet?

### Overwatch hängt beim Start

Befund vom 1.11.: `Overwatch.exe` läuft ohne Fenster bei 0 % CPU (Steam-Fassung, auf `/Volumes/Nightforge Games`).
Laut `docs/recherche/engine-crossover26.md` liegt es nicht an einer alten Engine (4.7.3 enthält CrossOver 26.3 und
Wine 11.17, der Mac hat macOS 27.0.1). Am 2.11. aus Dateien und Einstellungen gefunden:

- **Overwatch lief nur auf D3DMetal (behoben).** `Overwatch.exe` importiert nur `Overwatch_loader.dll`, und erst die
  importiert `d3d11.dll`/`dxgi.dll`. Der Ordner `D3D12/D3D12Core.dll` (Agility SDK) hat `GameAnalysis` „nur DirectX 12“
  sagen lassen, bevor sie die Loader-DLL ansah. Folge: Die Leiter war `['d3dmetal']`, ohne DXMT oder DXVK, und die
  Optionen boten keine Grafikwahl. Jetzt zählt das Agility SDK erst am Ende dazu: Overwatch ist DirectX 11 + 12, die
  Leiter ist DXMT → DXVK → D3DMetal. Test in `tests/GameAnalysisTest`.
- **Der Hänger galt als „läuft“ (behoben).** D3DMetal schreibt keine FPS-Zeilen, also zählten 180 s Laufzeit als
  Beweis. Gespeichert war `confirmed: true`. Jetzt zählen die 180 s nur, wenn der Vorhang für ein Spielfenster gesunken
  ist (`LaunchHealth.verdict(…, showedPicture:)`). Ein Start ohne Fenster bleibt unbestätigt. Er schaltet aber auch nicht
  weiter, das wäre der nächste Schritt (unten bei „Später“).
- **Kandidat msync:** Im winecx-Baum `e0aa380` steht in `alert_fd` unter msync eine msync-Objektnummer.
  `pthread_exit_wrapper` (`dlls/ntdll/unix/thread.c`) schließt sie trotzdem mit `close()`. Damit schließt jeder Thread
  an seinem Ende eine fremde Datei des Prozesses mit dieser Nummer. Liest das Spiel danach aus einem solchen Archiv, schlägt
  das fehl. Wurde die Nummer inzwischen von einer Pipe belegt, wartet der Lesevorgang für immer: 0 % CPU. Den Fix bringt
  Stück B (`enginefix`). Ob das Overwatch trifft, zeigt erst der Test.
- **Kandidat D3DMetal unter Rosetta:** D4Mac fand den hängenden Thread der Blizzard-Spiele in `os_sync_wait_on_address` in
  Apples `libd3dshared.dylib`. Mit DXMT ist D3DMetal nicht im Spiel.
- **Live-Tests vom 2.11. abends** (Plan und Auswertung im Notizordner, `overwatch-engine-04.md`): A (DXMT mit msync),
  B (DXMT ohne msync) und der nächtliche Spieletest (23:46, DXMT mit msync) **hängen gleich**. Es kommt keine Grafikzeile
  ins Log, der Grafikweg ist also nicht schuld. Der Windows-Hauptthread wartet in `NtWaitForAlertByThreadId` auf eine
  Sperre. Ein Thread wartet auf ein Objekt, mit msync über `msync_wait_objs`, ohne msync über `server_select`, also nicht
  msyncs Schuld. Vier Threads wurden angehalten erzeugt und nie fortgesetzt. D3DMetals Rosetta-Deadlock (D4Mac,
  `libd3dshared`) ist es nicht: Die Wartestelle liegt in Wines `ntdll.so`, und D3DMetal ist nicht geladen.
- **Abgleich mit Recall** (AsherJN/recall, CX-26.3-Wine mit DXMT, läuft mit Overwatch): Recall setzt bei jedem Start
  `WINE_SIMULATE_WRITECOPY=1` (CW Hack 22996: `NtProtectVirtualMemory` meldet Write-Copy-Seiten wie Windows, das
  prüfen Anti-Tamper) und `CX_HACK_FILESYSTEM_TYPE=1` (CrossOver-Hack 5870: kein NTFS). Dazu kommen
  `CX_ACTIVE_GRAPHICS_BACKEND=dxmt` und `d3d12,nvapi64,nvngx` aus. Beide Hacks stecken in unserem winecx-Baum, nur
  schaltet sie nichts ein. In CrossOver tut das vermutlich die nicht freie Kompatibilitätsdatenbank. Recall startet
  außerdem über Battle.net statt Steam. Seine Wine-Patches betreffen Ruckler, Maus und msync, nicht den Start.
- **Test E am 3.11. (Testschalter `gameEnvironment`, Staging-Build 51662a5): hängt weiter.**
  - Steam startete für die Werte neu (06:52:32) und startete Overwatch.exe selbst.
  - Die beiden Schalter der Mac-Seite hatte Overwatch damit sicher (`WINE_SIMULATE_WRITECOPY`,
    `CX_ACTIVE_GRAPHICS_BACKEND`): Wine gibt einem Kind die Unix-Umgebung des Elternteils.
  - Für `CX_HACK_FILESYSTEM_TYPE` (Windows-Seite) fehlt noch der Nachweis. `ps eww` taugt dafür nicht: macOS 27 gibt
    die Umgebung fremder Prozesse nicht heraus. Den Nachweis bringt `envpeek` aus dem Notizordner
    (`env-probe/envpeek/`, liest nur).
- **Nächste Schritte** (Bewertung in `overwatch-engine-04.md`, Abschnitte 8 und 9):
  - Im nächsten Live-Test envpeek und eine Spur mit dem Schalter `wineDebug`
    (`+loaddll,+process,+seh,+threadname,+volume,…,err+sync`). `err+sync` bringt Wines Meldung zurück, wer eine
    Critical Section seit 5 s hält; Nightforges `-all` schaltet sie sonst ab.
  - `winedbg` lieber nicht. Sein `attach` startet im Spiel einen Thread, der die Loader-Sperre braucht, und wartet ohne
    Zeitlimit. Hält Overwatch die Sperre, kommt es nie zurück. Beim Beenden nimmt es die angehängten Programme mit
    (`DEBUG_KILL_ON_CLOSE`).
  - Stattdessen `stackpeek` aus dem Notizordner (`stackpeek/`, seit 3.11.). Es hält je Thread unter 0,3 ms an, setzt
    garantiert fort und nennt den Halter der Loader-Sperre und den Besitzer jeder Critical Section, auf die ein Thread
    wartet. Im Scratch-Prefix gegen einen Zeugen mit Loader-Sperre und eigener Section getestet, 64 und 32 Bit.
    Einsatz nur mit dem Nutzer, Anti-Cheat-Abwägung in Abschnitt 9.4.
  - Danach die günstigen Unterschiede zu Recall: D3D12 aus, das Spiel auf `C:` statt auf dem USB-Laufwerk.
  - Battle.net zuletzt.

  Bis dahin bleibt `notYet` im Profil (`profiles/mac.json`).

### Engine-Fixes (`enginefix`)

Eigene Unix-Module über die gepinnte Runtime 4.7.3, nach dem Vorbild von `gamepad.yml`:

- `engine/patches/winecx-ntdll-msync-alert-fd.patch`: `if (!do_msync()) close( data->alert_fd );`. Genauso macht es Recall.
- `engine/patches/winecx-winecoreaudio-spatialmixer.patch`: die fünf Commits aus Wine 11.21 (199ae1d, d20f6c7,
  3e29c36, 8cf6408, 0c61795). Sie passen unverändert, nur mit versetzten Zeilen. Danach gleicht `coreaudio.c` dem aus
  11.21, bis auf CrossOvers Mikrofonfreigabe und winecx' eigene Zeitstempel.
- `scripts/build-enginefix.sh`: baut zuerst die Wine-Werkzeuge nativ, dann nur `ntdll.so` und `winecoreaudio.so` für
  x86_64. Die Configure-Flags sind die von dappermint, das Minimum ist macOS 26.0. Danach prüft das Skript die Ergebnisse
  gegen die Originale der Runtime: exportierte Symbole (D3DMetal patcht ntdll beim Laden), Bibliotheken und rpaths.
- `.github/workflows/enginefix.yml` (macos-26): prüft den SHA-256 der Runtime und baut. Unter Wine mit `WINEMSYNC=1`
  läuft dann `engine/probes/msync-thread-exit.c`, 64- und 32-bit: 1000 Threads enden, 1000 Dateien müssen lesbar
  bleiben. Zum Vergleich läuft die Probe auch auf dem Original. Danach packt der Workflow das Paket mit
  `originals.sha256` und das Quell-Asset (LGPL §4: unveränderter Baum, Patches, Skript, Workflow, NOTICE). Jeder Lauf lädt
  das Paket als Artefakt hoch, ein Release gibt es nur von `main` (`enginefix-winecx4.7.3-N`).
- `components/sources.json`: `enginefix` (kind `graphics`, `optional` bis zum ersten Release).
- App: `Engine.installEngineFix` legt die Module nur über genau die Dateien, für die sie gebaut sind (Version
  `4.7.3-N` zur Engine, SHA-256 aus `originals.sha256`). Die Originale bleiben als `*.engine` liegen und kommen zurück,
  wenn das Paket fehlt oder nicht passt. Das Paket steht im `EngineBuild`, also hält `EngineRollback` den Stand davor
  zurück, falls ein Spiel mit dem Fix abstürzt. `installMsync` (das msync-Paar der Gcenx-Engine) läuft unter winecx nicht
  mehr, sonst hielte es die `*.engine`-Kopien für seine. Tests in `tests/EngineLayoutTest`.
- **Lokal nicht gebaut:** Den Bau der Wine-Quellen auf diesem Mac hat die Rechteprüfung abgelehnt. Der erste Push des
  Zweigs baut und prüft im CI, ohne etwas zu veröffentlichen. Erst danach mergen.
- `graphics.yml` reagiert nur noch auf seine eigenen Patches (`dxmt-*`, `wine-*`, `winebus-11.18-*`) statt auf ganz
  `engine/**`. Der Merge dieser Änderung baut einmal ein neues Grafikpaket. Das wäre durch die neuen Patches unter
  `engine/` ohnehin passiert.
- **Live prüfen, sobald das Release da ist:** Steam-Anmeldung, ein DX12-Spiel auf D3DMetal (Wukong), ein DXMT-Spiel, ein
  32-Bit-Spiel, Overwatch. Dazu ein 5.1/7.1-Spiel am DENON, einmal mit „7.1 Wide“ und einmal mit Stereo: Ist der Hall weg?
- [x] **Ton folgt dem Gerätewechsel, kein Heißlaufen ohne wineserver (7.12., `claude/ohne-live-0712-04`):**
  `winecx-winecoreaudio-follow-default.patch` und `winecx-ntdll-msync-server-gone.patch` (0005 und 0007 aus
  dappermint/winecx-gptk, LGPL). An 0005 eine Änderung: Der Zuhörer läuft auf einem Thread, den Wine nicht kennt; eine
  Wine-Meldung von dort (etwa ein `FIXME` zur Lautsprecheranordnung) hätte das Spiel beendet. Lokal gebaut (ntdll.so,
  winecoreaudio.so), exportierte Symbole, Bibliotheken und rpaths wie beim Original. Nicht unter Wine ausgeführt.
- [x] (erledigt: enginefix-winecx4.7.3-4 steht im Manifest, geprüft 20.12.) Zweig pushen (Sache des Nutzers): `enginefix.yml` baut und prüft; veröffentlicht wird erst von `main`, danach Bot-PR der
  Komponentenliste und Signieren.
- [ ] **7.1 am AV-Receiver: Windows-Spiele bekommen die falsche Anordnung (23.12., TV-Runde, God of War Ragnarök):**
  Das Spiel bietet Surround an, am DENON kommt laut Thomas nur Stereo an.
  - Gelesen, ohne etwas zu ändern: macOS sendet 8 Kanäle, 48 kHz, 24 Bit, Anordnung L R LFE C Ls Rs Rls Rrs (echtes 7.1
    mit hinteren Lautsprechern). Wines `ca_channel_layout_to_channel_mask` kennt Rls und Rrs (Labels 33 und 34) nicht,
    lässt sie weg und rundet auf 8 Kanäle mit Maske 0xFF, das alte „7.1 wide“. So steht es in `system.reg`.
  - Vermutung, nicht belegt: Die Tontechnik des Spiels kennt 0xFF nicht und fällt auf Stereo zurück.
  - Patch `engine/patches/winecx-winecoreaudio-home-theater-71.patch`, am 23.12. lokal gebaut (`scripts/build-enginefix.sh`
    gegen die Originale der Runtime: Bibliotheken, rpaths und Symbole gleich), noch in keinem Spiel gehört. Mit hinterem
    Paar werden Ls und Rs die seitlichen Lautsprecher, die Maske ist 0x63F. Ströme mit seitlichen Lautsprechern bekommen
    CoreAudios Anordnung `WAVE_7_1` oder `MPEG_5_1_A`. 5.1 seitlich (0x60F) geht auf ein 5.1-Gerät ohne Mischer. Gezählt
    werden nur Kanäle mit Lautsprecher: acht Kanäle, auf 5.1 oder Stereo gestellt, gelten als 5.1 oder Stereo.
  - Thomas hat 5.1 und zwei Deckenlautsprecher. Er hat den DENON am 23.12. auf 6 Kanäle und „5.1 Surround“ gestellt; macOS
    meldet dann L R LFE C Ls Rs, Wine macht daraus auch ohne den Patch richtiges 5.1 (0x3F).
  - Nach dem Bau prüfen: SpatialMixer und HALOutput nehmen `WAVE_7_1` an (kleine Probe), jeder Kanal kommt aus dem
    richtigen Lautsprecher, 5.1-Ton landet nicht nur vorne. Hören kann das nur Thomas.
  - **Wines Mischer (23.12., offline nachgerechnet):** Passt das Format des Spiels nicht zum Gerät, legte er alles auf die zwei vorderen
    Lautsprecher, auch Mitte und Surround, und ließ den Tiefton weg. Der Patch stellt ihn für mehr als zwei Lautsprecher um; mit gebaut,
    noch in keinem Spiel gehört.
  - [x] **Stimme vorne rechts statt aus der Mitte (Thomas, 23.12., God of War, 5.1):** weder Nightforge noch Wine. Der Mac führte die sechs Kanäle des
        DENON als L R LFE C Ls Rs; in Wirklichkeit kommen sie als Ls Rs L R LFE C heraus. Kanal 4 galt als Mitte und ist vorne rechts. Thomas
        hat die Lautsprecher im Audio-MIDI-Setup („Lautsprecher konfigurieren“) richtig zugeordnet, seitdem stimmt der Ton. Wine meldet weiter 0x3F,
        Apples Umrechner setzt alle sechs auf die neuen Plätze (offline gerechnet). Merken für ähnliche Meldungen: zuerst dort jeden Lautsprecher
        anklicken. Das Format eines Spiels steht im macOS-Protokoll (`log show`, Subsystem `com.apple.coreaudio`).
  - Auslieferung wie jede Änderung am `enginefix` (LGPL): erst mit Thomas' Ja.
- [ ] (ansehen) Live (`docs/LIVETEST-0.3.7.md`): im laufenden Spiel Kopfhörer verbinden und trennen, in einem 64-Bit-Spiel auf
  D3DMetal und einem DXMT-Spiel; danach Steam beenden und prüfen, dass kein Wine-Prozess mit voller Last zurückbleibt.

### Engine-Tests (versteckte Schalter, ohne Knopf in der App)

Gelesen einmal pro App-Start, also danach Nightforge neu starten. Nur setzen, wenn kein Spiel läuft.

- `defaults write io.github.lordhayne.nightforge msync -bool false`: Wine ohne msync (`WINEMSYNC=0`). Beim nächsten Start
  beendet Nightforge die laufende Wine-Sitzung samt Steam, weil eine Sitzung nur mit oder nur ohne msync laufen kann.
  `wine.log` meldet dann „msync off from this Wine session on“. Zurück mit
  `defaults delete io.github.lordhayne.nightforge msync`.
- `defaults write io.github.lordhayne.nightforge gameEnvironment.steam.2357570 -dict WINE_SIMULATE_WRITECOPY 1
  CX_HACK_FILESYSTEM_TYPE 1 CX_ACTIVE_GRAPHICS_BACKEND dxmt` setzt Wines und CrossOvers eigene Schalter für **ein**
  Spiel (`gameEnvironment.<Schlüssel des Spiels>`, hier Overwatch auf Steam). Gelesen wird das bei jedem Start, ein
  Neustart von Nightforge ist nicht nötig. Es geht vor das Profilfeld `environment`, erlaubt sind dieselben Namen
  (`GameEnvironment.allowed`). Über Steam startet Steam dafür neu. `wine.log` meldet „<Spiel> starts with … through
  Steam“. Zurück mit `defaults delete io.github.lordhayne.nightforge gameEnvironment.steam.2357570`.
- `defaults write io.github.lordhayne.nightforge wineDebug -string "+loaddll,+timestamp,+pid,+tid"` hängt Wine-Kanäle an
  `WINEDEBUG` an. Erlaubt sind nur Buchstaben, Ziffern und `+ - , _`. Steam startet dafür neu. Das Log wächst damit schnell,
  danach `defaults delete io.github.lordhayne.nightforge wineDebug`.
- `defaults write io.github.lordhayne.nightforge closerLook -bool true`: Jeder Start trägt die Kanäle des genaueren
  Blicks (`+pid,+loaddll,warn+debugstr,+wintrust,+chain,+msgbox`, `CloserLook`), nicht erst der nach einem unerklärten
  Fehlstart; die Diagnose liest sie nach jedem Fehlstart. Beim ersten Spielstart startet Steam dafür neu. Das Log
  wächst schnell, danach `defaults delete io.github.lordhayne.nightforge closerLook`.
- `defaults write io.github.lordhayne.nightforge wineSandbox -bool true`: Wine startet in einer macOS-Sandbox, die
  Anmeldedaten sperrt (unten bei „Aus dem Code-Audit“ › Wine-Sandbox). Steam startet dafür neu. Zurück mit
  `defaults delete io.github.lordhayne.nightforge wineSandbox`.
- `defaults write io.github.lordhayne.nightforge unityDialogPlay -bool false`: Nightforge drückt „Play!“ in Unitys
  Auswahlfenster nicht mehr (siehe Steam und Start › Unitys Auswahlfenster; seit dem 3.11. für alle an). Gilt ab dem
  nächsten Spielstart, ohne Neustart der App. Zurück mit `defaults delete io.github.lordhayne.nightforge unityDialogPlay`.

### Profilfeld `environment` (Zweig `claude/engine-env-0f3a`, 3.11.)

- `GameEnvironment`: Wines und CrossOvers eigene Schalter pro Spiel. Erlaubt sind nur `WINE_SIMULATE_WRITECOPY`,
  `CX_HACK_FILESYSTEM_TYPE`, `CX_ACTIVE_GRAPHICS_BACKEND`, `CX_GRAPHICS_BACKEND` und `WINE_LARGE_ADDRESS_AWARE`, mit
  kurzen, schlichten Werten. Nie `DYLD_*`, Pfade oder Leerzeichen, weil ein Profil aus der Online-Liste kommt.
- Wege ins Spiel: Über Steam landen die Schalter in Steams Umgebung (`Engine.prepareLaunchEnvironment`), Steam
  startet neu, wenn sie sich ändern. Das nächste Spiel ohne sie nimmt sie wieder weg. Epic- und GOG-Spiele bekommen
  sie direkt (`Launcher.launchDirect`). Dazu kommt der Testschalter oben.
- `profiles.yml` lehnt anderes ab (`build_profiles.environment_allowed`, dieselbe Liste wie die App, ein Test prüft
  den Gleichlauf).
- **Braucht ein App-Release.** Das Overwatch-Profil bekommt den Eintrag erst, wenn Test E läuft. Er kommt dann über die
  Profilliste, wirkt aber erst mit diesem Release.
- `LibraryModel`: eine Zeile, das Argument `environment:` beim bestehenden Aufruf von `prepareLaunchEnvironment`.

### Spielumgebung: `HKCU\Environment` hat nie ein Spiel erreicht (3.11.)

- **Befund im Code von winecx.** Wine nimmt die Registry-Variablen (`HKCU\Environment` u. a.) nur in die
  **Windows-Seite** eines Programms auf, das vom Mac aus startet, also Steam oder ein Direktstart
  (`dlls/ntdll/unix/env.c`, `build_initial_params` → `add_registry_environment`). Ein Programm, das ein anderes startet,
  also jedes Spiel, das Steam startet, behält die **Unix-Umgebung** seines Elternprozesses:
  `dlls/ntdll/unix/process.c`, `spawn_process` forkt. Von der Windows-Seite gehen nur zwei Dinge hinüber: `WINEDEBUG`
  und Variablen mit dem Vorsatz `__CX_UNIX_` (CW Hack 24717).
- **Probe** im eigenen Prefix (Runtime 4.7.3, nicht der echte Prefix). Ein 64-Bit-Elternprozess startet sich selbst als
  32-Bit-Kind, so wie Steam ein Spiel startet. `WINE_LARGE_ADDRESS_AWARE` liest ntdll auf der Unix-Seite, man sieht es
  am Adressraum des Kinds:

  | Wo der Wert steht | Kind sieht ihn (Windows-Seite) | Adressraum des Kinds |
  |---|---|---|
  | nur `HKCU\Environment` | ja | 2 GB, **wirkt nicht** |
  | Unix-Umgebung des Elternprozesses | ja | 4 GB, wirkt |
  | `HKCU\Environment` als `__CX_UNIX_WINE_LARGE_ADDRESS_AWARE` | nein | 4 GB, wirkt |

- **Folge.** `applyGameEnvironment` schrieb `DXVK_ASYNC`, `MTL_HUD_ENABLED`, `WINEDEBUG`, `MVK_CONFIG_LOG_LEVEL`,
  `DXVK_LOG_LEVEL`, `DXVK_LOG_PATH`, `ROSETTA_ADVERTISE_AVX` und `DXMT_SHADER_CACHE_PATH` in die Registry. Die Leser auf
  der Unix-Seite haben das nie bekommen: Metal-HUD, MoltenVK, Rosetta. Die Leser auf der Windows-Seite (DXVK, DXMT) und
  alle anderen bekamen dieselben Werte ohnehin über Steams eigene Umgebung (`steamEnvironment`) bzw. den Direktstart.
  Bewirkt hat der Registry-Teil also nichts. Die D3DMetal-Werte (`D3DM_*`) und `GameEnvironment` liefen nie über die
  Registry. Einen Haken gab es doch: Wine legt die Registry-Werte über die Unix-Werte, und ein Kind nimmt `WINEDEBUG` von
  der Windows-Seite. Ein dort stehengebliebenes `WINEDEBUG` gewann also für jedes Spiel gegen Steams eigenes.
- **Umgebaut** (Zweig `claude/engine-env-0f3a`): `applyGameEnvironment` ist weg. `applyPrefixRegistry` löscht einmal
  pro Prefix die alten Werte (eigener Stempel `.nightforge-registry`, also auch in bestehenden Prefixen) und schreibt
  die Controller-Einstellung für winebus wie bisher. Nach einer geänderten Einstellung läuft kein `regedit` mehr, Steam
  startet über `steamConfigSignature` neu wie bisher. `LibraryModel`: eine Zeile weniger in `applySteamSettings`.
- **Neu prüfen** (alle hingen schon bisher an Steams Umgebung, sollten also unverändert gehen; geprüft wird nur, dass
  nichts an der Registry hing):
  - Leistungsanzeige (Metal-HUD) ein und aus, in einem DXMT-Spiel (OxyRail).
  - D3DMetals Bildratengrenze und MetalFX (`D3DM_MAX_FPS`, `D3DM_ENABLE_METALFX`) im Wukong-Benchmark, „Automatik
    nach Hardware“ (60 auf 120 Hz).
  - `avx: false` (Wukong startet ohne Rosettas AVX-Hinweis).
  - DXVK async und seine Logzeilen (OxyRail auf DXVK), DXMTs Shader-Cache unter `~/Library/Caches/Nightforge/dxmt`.
  - Der Testschalter `wineDebug`: Die zusätzlichen Kanäle stehen jetzt im Log der Spiele, ein alter Registry-Wert
    überdeckt sie nicht mehr.
  - In `regedit` unter `HKCU\Environment` stehen danach keine Nightforge-Werte mehr. Die drei Testwerte aus Variante E
    entfernt die Hauptsitzung ohnehin.
- Am Rand: Mit `__CX_UNIX_<NAME>` ließen sich Unix-Variablen über die Registry an die Spiele bringen. Das wird erst beim
  nächsten Start von Steam gelesen und bietet deshalb nichts über Steams Umgebung hinaus, ungenutzt.

### Später (nicht angefangen)

- Den Pin auf winecx 4.7.4 oder 4.8.1 heben, wenn dappermint/winecx-gptk#24 geklärt ist. Dabei in `enginefix.yml`
  (`WINECX_COMMIT`, `RUNTIME`, `RUNTIME_SHA256`) und in `gamepad.yml` mitziehen.
- Ein Issue bei dappermint: der `alert_fd`-Fix, dazu die Bitte um eine 11.21-Lane oder den Downmix.
- Selbstheilung bei einem Hänger ohne Fenster: Läuft ein Weg drei Minuten ohne Bild und beendet der Spieler das Spiel,
  könnte Nightforge zum nächsten Weg gehen. Heute bleibt der Weg nur unbestätigt.
- Den msync-Fix in `wine-11.18-msync.patch` nachziehen, falls die Gcenx-Engine `wine` bleibt (eine Änderung dort baut
  über `graphics.yml` ein neues Grafikpaket).

## DirectX 12 (D3DMetal)

- **Echtes DX12-Spiel aus den Top 100 testen.** Gemessen ist bisher nur der Wukong-Benchmark
  (D3DMetal 69 FPS im Schnitt). Stand 8.12.: Gestartet und in den ersten Minuten aufgezeichnet sind laut der Liste vom 15.11. auch
  Control, Hogwarts Legacy, It Takes Two, Guardians of the Galaxy und Rise of the Tomb Raider (`docs/laeuft/LAEUFT.md`);
  einen im Spiel gemessenen Wert hat keines davon. Kandidaten: Elden Ring (offline, ohne EAC),
  Resident Evil 4, Monster Hunter Wilds, Street Fighter 6, Space Marine 2, Planet Zoo 2.
- **Bekannte Stolpersteine** (Stand 1.11., der Wukong-Benchmark ist das Beispiel):
  - `ROSETTA_ADVERTISE_AVX=1` lässt Wukong abstürzen. Das Profil sagt `avx: false`; bei anderen Spielen lernt Nightforge es
    nach einem „illegal instruction“ von selbst (`LearnedFixes.setNoAVX`).
  - Frame Generation schaltet sich beim ersten Start von selbst ein und stürzt das Spiel sofort ab (Absturzbericht: 0 s,
    GameThread). Das Profil dreht `InsertFrame` in `GameUserSettings.ini` auf 0, und der Start wird nach dem Absturz von
    selbst wiederholt (`LibraryModel`, nach `Engine.applyFileEdits`). Die zwei Abstürze vom 1.11., 21:42 und 21:44, sind
    genau das: der erste ist dieser, der zweite (88 s nach dem Start, `InsertFrame=0`) ein anderer. Für andere Spiele gibt
    es das nur mit einem eigenen Profileintrag: Name und Datei der Einstellung sind je Spiel anders.
  - Unreals Warnung „Known issues with graphics driver“: D3DMetal 3.0 meldet AMD 30.0.15.1233, das Unreal auf seiner
    Sperrliste hat, und das „Yes“ beendet das Spiel. `Engine.clearUnrealDriverDenyList` leert die AMD-Liste in
    `Saved/Config/Windows/Hardware.ini` vor jedem Start eines Unreal-Spiels auf D3DMetal. Noch nicht live bestätigt.
    Spieletest 2.11./3.11.: Die Warnung kam trotz geleerter Listen (AMD, NVIDIA, Intel) wieder, als Topmost-Fenster auf
    winecx' Ebene 21 (286×251), das der Vorhang nicht als Frage kannte – Wukong „hing“. Jetzt (`claude/game-test-fixes`)
    zusätzlich `r.WarnOfBadDrivers=0` in `[SystemSettings]` der `Saved/Config/Windows/Engine.ini` (Unreals eigener
    Schalter, steht im Programm), und `GameProcesses.question` nimmt Ebene 21 als Frage: Kommt die Warnung doch, geht der
    Vorhang darunter. Live prüfen: Wukong-Benchmark startet ohne Warnung mit Bild.
- **MTL_HUD** erscheint unter D3DMetal 4.0b3 doch (24.12., macOS 27.3): „D3D12 (Metal 4)“ in God of War, Hogwarts und Wukong. Die ältere Notiz galt für macOS 26.
- **Import von Apples Toolkit (Audit M4, 3.11.):** Apple signiert nur `D3DMetal.framework` und `libd3dshared.dylib`,
  weder die Windows-DLLs noch die DMGs (geprüft an `Game_Porting_Toolkit_4.0_beta_3.dmg` und der Evaluation-DMG darin:
  „not signed at all“). Deshalb nimmt der Import nur die DLLs, deren SHA-256 in `D3DMetalSupply.windowsFiles` steht
  (3.0, 4.0b3), und nichts daneben. Eine neue Toolkit-Version wird abgelehnt, bis ihre Liste dort steht:
  `shasum -a 256 redist/lib/wine/x86_64-windows/*.dll` aus Apples DMG. Die Werte für 3.0 stammen aus der
  Kopie, die Nightforge am 2.11. aus `Game_Porting_Toolkit_3.0.dmg` importiert hat (`License.rtf` stimmt mit der App
  überein). Gegen die DMG selbst geprüft ist bisher nur 4.0b3. Eine Datei, die während des Wartens in „Downloads“
  ankommt, wird nicht mehr still importiert, sondern angeboten wie eine schon vorhandene, und Nightforge hüpft im
  Dock. Das ist live noch zu prüfen. Importe von vor dieser Prüfung werden nicht nachgeprüft.
- **Lizenz:** GPTK 4.0b3 erlaubt die Weitergabe nur nicht-kommerziell und unverändert. Nightforge muss
  kostenlos bleiben, D3DMetal.framework wird nur ganz und unverändert weitergegeben. Kein Streaming-Dienst
  damit (2C). Apple kann die Lizenz jederzeit beenden (Abschnitt 5). Plan B wäre dann, dass Nightforge das
  Toolkit aus Apples eigenem Download holt, wie die kommerzielle App Apara es macht.

## Steam und Start

- **Steam-Fragen vor dem Start** (EULA, Controller-Firmware „ShowInterstitials“, Startoption bei
  Mac-Spielen mit mehreren Optionen wie Project Zomboid): Sie erscheinen, wenn der Spieler in Nightforge
  „Bestätige im Steam-Fenster“ klickt. Ein Klick ist für den Nutzer okay. Wünschenswert wäre, die
  Standard-Startoption automatisch zu wählen. Kandidat: `steam://launch/<id>/<Typ>` (Steam kennt die Typnamen
  Default, Option1…). Ein Versuch blieb ohne Wirkung, lief aber, während schon ein Dialog offen war.
  Also ungeklärt.
- **Unitys Auswahlfenster** (3.11., Branch `claude/unity-play`, seit dem Live-Test für alle an, `claude/unity-play-default`):
  Unity-Spiele
  bis 2019.2 können vor dem Start „<Produkt> Configuration“ zeigen (Auflösung, Qualität, „Play!“). The Forest (Steam
  242760, Unity 5.6.5p4) tut das. Mit dem Pad ist es nicht bedienbar, und keine Startoption überspringt es.
  - Gebaut: `wrapper/unity-play.c` (mingw, `unity-play.exe` mit `.sha256` daneben wie bei N8, Workflow
    `unity-play.yml`) läuft neben dem Spiel in derselben Wine-Sitzung. Es sucht bis zu 180 s ein Fenster der Klasse
    `#32770`, das einem der Spielprogramme gehört (Name des Prozessbilds), dessen Titel das Produkt aus
    `<Programm>_Data/app.info` plus „ Configuration“ ist (Leerzeichen und Groß/klein egal) und das einen Knopf
    „Play!“ hat. Darauf `BM_CLICK`; schließt sich das Fenster nicht, den Befehl des Knopfs. Danach endet es, mit einer
    Zeile im `wine.log`. Kein Bedienungshilfen-Recht nötig.
  - Welche Spiele: `<Name>.exe` neben `<Name>_Data` mit `ScreenSelector.bmp` und `app.info`, Unity vor 2019.3 (Version
    aus den ersten Bytes von `globalgamemanagers`, `mainData` oder `data.unity3d`; unlesbar zählt das Bild allein).
    Nur Nightforges eigene Sitzung, nicht CrossOver. Profilfeld `skipUnityDialog: false` lässt das Fenster stehen,
    für ein Spiel, das dort etwas Wichtiges fragt.
  - Titel: The Forests `app.info` und `globalgamemanagers` nennen das Produkt `TheForest` (Firma SKS), und so
    heißt auch das Fenster: „TheForest Configuration“ (Live-Test). Leerzeichen zählen trotzdem nicht.
  - Getestet: `tests/UnityDialogTest/run.sh` (Erkennen über Dateien) und `tests/UnityDialogTest/dialog.sh`
    (das Programm unter winecx gegen eine Attrappe des Fensters, eigener Prefix, Wines Null-Treiber, 64 und 32 Bit,
    spätes Fenster, fremdes Programm, fremder Titel, falsches Produkt; mit zwei Gegenproben).
  - [x] **Live-Test 3.11.** (Bau fbab7b7, The Forest, warmer Start bei laufendem Steam, nur mit dem Pad): Titel genau
    „TheForest Configuration“. Im `wine.log` „Unity's window: pressing Play! when TheForest.exe, TheForest32.exe,
    TheForestVR.exe shows it“, dann „Unity's window "TheForest Configuration": pressed Play!“, dann der Vorhang.
    Kein Klick nötig, das Spiel im Vollbild, DXVK mit MetalFX 1512×982→3024×1964, 60 FPS. Der Nutzer entschied
    danach: für alle an (Standard `true`, der Ausweg ist `-bool false`).
  - Noch offen:
    - Kalter Start bei beendetem Steam. Steam braucht bis zur Anmeldung oft über eine Minute, das Programm wartet 180 s.
    - Ein Unity-Spiel ohne das Fenster (Overcooked 2, Oxygen Train): keine Unity-Zeile im `wine.log`.
    - Gegenprobe `"skipUnityDialog": false` in `profiles/mac.json`: Das Fenster bleibt.
  - Der Spieletest liest den Schalter wie `UnityDialog.enabled`, also ungesetzt als an, und gibt dem Helfer 30 s, bevor
    er ein stehendes Startfenster als „braucht einen Klick“ zählt.
  - Mit der Wine-Sandbox startet `UnityDialog.start` das Programm über `WineSandbox.process`, wie jeden Wine-Start.
  - **„Quit“ im Fenster galt als gescheiterter Start** (live 3.11. abends, Build fbab7b7): Der Nutzer drückte im
    Fenster „Quit“, das Spiel endete ohne Bild, Nightforge startete es sofort auf DXVK, und
    `launchHealth.steam.242760` stand danach auf `index: 1` (der nächste Start bliebe bei DXVK; den Wert von Hand auf
    `index: 0` zurücksetzen oder in den Spieloptionen eine Grafik wählen und wieder Automatisch). Auf
    `claude/own-question-end` (von 1426ead): Endet ein Spiel ohne Bild höchstens 3 s, nachdem der Vorhang seine eigene
    Frage gesehen hat, und hat der Spieler kurz vorher geklickt oder eine Taste gedrückt (macOS sagt das ohne
    Berechtigung), schreibt der Vorhang `LaunchHealth.endedAtOwnQuestion` und `wine.log` „… ended right at a
    question of its own, answered by the player: no other way“. Der Start versucht dann keinen anderen Weg („Start
    of …: it ended at a question of its own“), außer das Log zeigt einen Grafikfehler oder Absturz (wie nach
    „Play!“ und sofortigem Scheitern). Auch die Nachschau beim nächsten Start rückt nicht weiter. Ein dünnes Fenster
    (mindestens 2,5 : 1, ABZUs Unreal-Splash 601×201) gilt erst nach 4 s als Frage: der Splash zeigte kurz „fragt
    etwas“. Live: The Forest, im Fenster „Quit“ → Nightforge kommt zurück, kein zweiter Start, `index` bleibt;
    ABZU-Start ohne „fragt etwas“; Black Myth: Wukongs Treiberwarnung erscheint weiter sofort über dem Vorhang.
    Live-Befund 4.11. (Staging 834b2fa): griff nicht. Nach „Quit“ brauchten Wine und Unity länger als die 3 s ab
    dem letzten Blick auf die Frage, das Spiel bekam `shortEnds: 1`. Auf `claude/own-question-fix` (von 834b2fa):
    Der Vorhang merkt sich, wann die Frage verschwand und ob der Spieler kurz davor (≤ 4 s) geklickt oder eine
    Taste gedrückt hat. Enden die Prozesse danach binnen 15 s ohne Bild, zählt es als seine Antwort. Dazu bleibt
    der Vorhang über Unitys Fenster, solange der Play!-Helfer für das Spiel läuft (`UnityDialog.isPressing`), höchstens
    5 s, danach gilt es als Frage. Nach dem Hermes-Review von Runde 15: Die Eingabe zählt nur, wenn sie kam, während
    die Frage stand und das Spiel vorne war; der Start nimmt das Ende nur, wenn danach kein Prozess des Spiels mehr
    lief (ein Launcher, dessen Fenster als Frage galt, übergibt sonst ans Spiel), und prüft Abstürze wie sonst auch
    über Unreals Absturzberichte. Live: The Forest mit `unityDialogPlay` false, „Quit“ → „ended right at a question of
    its own“ im `wine.log`, kein neuer Start, `shortEnds` bleibt; mit dem Helfer (Standard) kein „it asks something“ vor
    „pressed Play!“.
- **„Aktualisieren & spielen“ zeigt die ganze Zeit 0 %.** OxyRail am 31.10.: 5,8 GB in 4,5 Minuten, der Knopf
  stand bis zum Schluss auf „Aktualisiert … 0 %“. Steam schreibt `BytesDownloaded` im appmanifest erst am Ende
  (während des Updates `StateFlags 1030`, `BytesDownloaded 0`). `LibraryScanner.updateState` las nur das
  Manifest. Gebaut am 3.11. auf `claude/update-progress-1a4e06` (von 29e458a), nur mit Tests geprüft:
  `content_log.txt` nennt nur Anfang („update started : download 0/5809679168, … stage 0/7151561606“) und Ende,
  dazwischen nur „Current download rate“. Steam entpackt das Update nach `steamapps/downloading/<appid>` (die
  Bibliothek des Spiels, auch auf dem Stick) und verschiebt es am Ende ins Spiel („starting commit from
  …\downloading\3907790“); `BytesToStage` im Manifest ist dieselbe Zahl wie „stage“. Jetzt misst
  `updateState` wie bei Erstinstallationen den belegten Platz in diesem Ordner gegen `BytesToStage`
  (`stagedSoFar`; nicht bei Steam für Mac, das alles vorab belegt). Steam setzt die Dateien vorab auf volle
  Größe („preallocated 476 files (6799 MB)“), Wine lässt sie auf APFS dünn (macOS hat kein `posix_fallocate`),
  also zählt nur Geschriebenes; geprüft mit einer 100-MB-Datei, ein Viertel beschrieben → 25 %. Der Knopf geht
  nie zurück, wenn sich der Ordner beim Verschieben leert (`UpdateProgress`), und unter ihm steht nach ein paar
  Sekunden die Geschwindigkeit wie bei Downloads (4.4): „19 MB/s · noch 4 Min. – Steam aktualisiert das Spiel
  zuerst, …“. Offen: auf einem exFAT-Laufwerk wäre eine vorab volle Datei gleich belegt (dann sofort ~95 %).
  Live: ein Steam-Spiel mit wartendem Update (Bibliothek zeigt „Update“) mit „Aktualisieren & spielen“ starten:
  Prozent steigen gleichmäßig bis 99 %, nach einigen Sekunden die Geschwindigkeit darunter, dann startet das
  Spiel von selbst (OxyRail tat das am 31.10. auch). Der Grund, warum das Update
  am Nachmittag dreimal scheiterte, war ein hängendes Steam (Log stand seit 16:46). Die Erkennung dafür liegt auf
  dem GOG-Zweig (557c2c2).
- **Angemeldete Steam nimmt keine Befehle mehr an** (31.10., OxyRail, Branch `claude/gog-7-3-e69c3b`): Seit etwa
  16:46 kam kein `-applaunch` mehr in `console_log` an. Nightforges Client endete trotzdem nach 0,2–0,3 s (macOS-Log,
  wie bei den funktionierenden Starts), und `configstore_log`/`appinfo_log` liefen weiter. Gebaut (`SteamCommands`):
  War Steam angemeldet und fertig gestartet und loggt 15 s lang kein `ExecCommandLine` für den Start, folgt „Steam
  reagiert nicht – wird neu gestartet …“: `wineserver -k` ohne `-shutdown` (nur wenn kein Windows-Spiel läuft;
  ein Client-Update läuft vorher zu Ende), stiller Neustart, Anmeldung abwarten, Start noch einmal. Live prüfen,
  sobald Steam wieder so hängt. Ursache des Hängers selbst offen (letzte Zeile: `SlowJSMethodCall Messaging.PostMessage`).
- **„Zuletzt gespielt: gerade eben“ direkt nach dem Hinzufügen** (1.11., Wukong-Benchmark über „Kostenlos
  hinzufügen“): Steam setzt `LastPlayed` in `localconfig.vdf` schon beim Installieren auf jetzt (21:34:25, noch
  während des Downloads). Nightforge zeigt das an und reiht das Spiel bei „Weiterspielen“ ein. Gebaut am 3.11.
  auf `claude/small-fixes-1a4e06` (von 29e458a), nur mit Tests geprüft: Ohne Spielzeit zählt ein `LastPlayed`
  nicht als gespielt, wenn es von vor dem Ende des Downloads stammt (`LastUpdated` im appmanifest, beim
  Benchmark 21:40:28) oder das Spiel noch gar nicht installiert ist (`LibraryScanner.played`). Ein kurzes
  Spielen danach liegt später und zählt auch mit 0 Minuten; mit Spielzeit zählt es immer. Live: ein kostenloses
  Spiel über „Kostenlos hinzufügen“ laden: während und nach dem Download „Noch nie gespielt“, nicht bei
  „Weiterspielen“; einmal kurz starten und beenden: „Zuletzt gespielt: gerade eben“.
- **steam-shutdown.sh** hält jeden Prozess unter `\steamapps\common\` für ein Spiel, auch in
  Test-Prefixen, und holt Nightforge dann nach vorne.
- **Steam-Anmeldung zwischen den Steams.** Steam für Mac und die Windows-Steam melden sich gegenseitig ab
  („Session Replaced“). Beobachtet wurde auch: Steam hängt, beendet sich nicht oder drängt sich nach vorne.
  Ursache und Plan (Steam für Mac in die Ersteinrichtung, Regeln für den Wechsel): `docs/PLAN-STEAM-FUER-MAC-EINRICHTUNG.md`.
  Wechselregeln (`SteamSwitch`) und Erststart-Baustein (`MacSteamPrep`) sind gebaut, aber noch nicht live getestet.
  Offen: die Haken in `Setup.swift` (nach setup-speed) und die Anzeige in `SetupView` (nach design-setup-home).

### Engine-Rückfall (3.3, Branch `claude/engine-rollback-02a61e`)

- **Nach dem Zusammenführen mit 0.2 (GameID): erledigt.**
  - `EngineRollback` führt Spiele unter `GameID.key` (`steam.570`, `epic.<…>`, `gog.<…>`).
    `EngineHistory.useGameKeys` liest alte App-IDs als `steam.<id>`.
  - `LaunchHealth.confirmedWays` liest nur `launchHealth.<GameID.key>`. `GameIDMigration` hat die alten Einträge
    einmal dorthin kopiert.
  - Neu (3.11., Zweig `claude/engine-rueckfall-33`): Steht ein Spiel unter beiden Schlüsseln, gilt der Eintrag unter
    dem Store-Schlüssel. Bisher entschied die Reihenfolge in der Datei, und ein alter Pin konnte den neuen
    verdrängen.
- **Nur Abstürze eines Spiels zählen: gebaut (3.11., Zweig `claude/engine-rueckfall-33`), Live-Test offen.**
  - Erkennen (`SteamStartCheck`):
    - Nach einem Steam-Start durch Nightforge (`Engine.lastSteamStart`) gilt Steam als hochgekommen, sobald es seit
      diesem Start angemeldet ist, sein Fenster nach dem Konto fragt, von Steam für Mac abgemeldet wurde oder fertig
      gestartet ist.
    - Es zählen nur Logzeilen seit dem Start. Ein Start, der früh stirbt, hinterlässt sonst das „Logged On“ der
      letzten Sitzung.
    - Als nicht hochgekommen gilt Steam erst nach 90 s, ohne eigenes Update (`SteamBootstrap` nicht `.idle` heißt
      nie Fehlschlag), und nur mit beendetem Prozess oder 45 s stillen Logs.
  - Zählen (`EngineRollback.afterFailedSteamStart`):
    - Zwei Fehlstarts in Folge auf dem neuesten Build führen zum Rückfall. Hochgekommen ist Steam darauf noch nie;
      sonst ist ein Hänger Steams eigene Sache.
    - Dann starten Steam und alle Steam-Spiele mit dem neuesten gehaltenen Build, auf dem Steam schon lief oder
      Steam-Spiele gut liefen. Epic- und GOG-Spiele bleiben auf dem neuesten.
    - Kommt Steam auch dort zweimal nicht hoch, fällt der Pin weg, und dieser Build ist kein Rückweg mehr. So
      pendelt nichts hin und her.
    - Das nächste Update und „Jetzt die neueste probieren“ geben dem neuesten wieder eine Chance.
  - Greifen:
    - `Engine.startSteam` nimmt bei gesetztem Pin die gehaltene Engine (`steamEngine`, mit deren Prefix-Anteil).
    - Steam-Spiele bekommen sie über `pinnedBuild` und `engineForStart`.
    - Gezählt wird beim Startwächter nach App-Start (`watchSteamStart`) und nach jedem Neustart wegen Hängens
      (`restartStuckSteam`). Nach dem zweiten Fehlstart startet Steam gleich auf der gehaltenen Engine, wenn nichts
      darauf wartet.
    - Die Spielseite sagt: „Läuft mit der vorigen Engine vom … – Steam ist mit der neuesten nicht gestartet.“
  - Live-Test: geht nur mit einer Engine, auf der Steam wirklich nicht startet (etwa einem kaputten Test-Build über
    `NightforgeManifestURL`). Prüfen: Nach zwei Fehlstarts steht in `wine.log` „Steam didn't come up on engine … twice“,
    Steam läuft auf der Kopie in `.held`, und ein Steam-Spiel startet. Ein Steam mit Client-Update beim Start darf
    nichts auslösen.
- **Datum der ersten gehaltenen Engine: behoben (3.11., Zweig `claude/engine-rueckfall-33`).**
  - `settle` nimmt als Einrichtungstag den Tag, den die Ordner eines Builds nennen (`EngineRollback.setUpDate`):
    den neuesten `.sha256`-Marker seiner Teile und den Grafik-Stempel der Engine, solange er zu diesem Build passt.
    D3DMetal, MoltenVK und der Rest gehen in die Engine, also gilt der Stempel für sie.
  - Die Kopien in `.held` behalten diese Daten (clonefile). Schon gespeicherte falsche Tage stellt der nächste
    App-Start richtig. Sie werden dabei nur früher, nie später.
  - Sagen die Ordner nichts, bleibt es beim Tag, an dem Nightforge den Build zuerst sah.
  - Auf dem MacBook (gelesen, nichts geändert) stimmte der Tag zufällig: Der gehaltene Build mit D3DMetal 4.0b3 kam
    erst am 1.11. um 21:40 zusammen (Stempel), die Marker der Teile sind vom 23., 26. und 27.10.

## Einstellungen › Startseite (0.3.3, Zweig `claude/startseite-033`)

- **Gebaut nach Variante C des Boards „Startseite“:** Quellen an/aus (`HomeSources`) und die Reihenfolge der angehefteten Spiele
  (`HomePinOrder`), Seite in `HomeSettings.swift`, Tests in `tests/HomeSourcesTest`. Nur offscreen gerendert.
- **Live prüfen:** Controller im Tab (Schalter, Pfeile, Markierung wandert mit dem Spiel), Startseite nach jedem Schalter, alle Quellen aus
  (nur die Kachel „Alle Spiele“), „Später spielen“ mit einem noch nicht geladenen Spiel.

## Launcher-Menü (0.3.2, Zweig `claude/launcher-032`)

- **Gebaut nach dem Canvas vom 7.11.:** `LauncherState` ist der eine Zustand für beide Menüs (`Launchers.swift`), vier Karten und
  Menü oben rechts in `LauncherViews.swift`, Bühne in `SignInStage.swift`. Tests: `tests/LauncherMenuTest`.
- **Live offen:** Nichts davon lief in der echten App. Die Ansichten sind nur offscreen gerendert. Zu prüfen: Epic und GOG in
  der Bühne (Tastatur im `WKWebView`, Zwei-Faktor, „Mit Google anmelden“), Battle.net-Fenster über dem Vorhang, B bei fremdem
  Fenster vorn, Pad auf Karten und Menü, Erststart mit den Karten nach Steams Anmeldung.
- **Fremde Fenster liegen, wo sie wollen:** Steam und Battle.net lassen sich ohne Bedienungshilfen-Recht nicht verschieben, ihr
  echtes Fenster sitzt also nicht genau im Rahmen des Entwurfs. Epic und GOG sitzen genau dort.
- **Battle.net-Anmeldung:** Der Client verrät sie nur im Log. Angemeldet heißt `Account manager state has changed to: Ready`, auch bei
  gemerkter Anmeldung ohne Anmeldeseite. `UAuth: browser state changed: Login…` heißt, die Seite fragt; das spätere Wort zählt.
  „Done“ und „None“ taugen nicht, sie wechseln während der Übergabe (Live-Test 7.11.). Ohne „Angemeldet bleiben“ fragt
  er beim nächsten Start neu, die Karte zeigt dann „Abgemeldet“. Einen Kontonamen zeigt sie nicht: In den Dateien steht nur die Mail.
- **Fenster in Nightforge (wartet aufs OK des Nutzers):** `CGWindowListCopyWindowInfo` liefert die Fensterrahmen von Battle.net ohne
  Bedienungshilfen- und Bildschirmaufnahme-Recht (geprüft 7.11.). Die Bühne könnte ihren Rahmen also dorthin legen, wo das Fenster ist.
- **Battle.net-Karten:** Ist der Mac-Client angemeldet, verknüpft Nightforge Battle.net von selbst (wie Steam), bis der Spieler
  „Trennen“ wählt. „Spielen“ startet die Spiele des Mac-Clients (siehe „Battle.net-Start“ unten); die des Windows-Clients sagen weiter, dass das noch nicht geht.
- **Beendigungen im wine.log:** Seit 7.11. steht jede Beendigung mit Auslöser dort (`[nightforge] Quit by …`, bei Apple Events mit
  dem Absender, etwa `osascript`). Das Beenden im Live-Test 7.11. 21:20:45 war sauber, aber ohne Spur: vorher wurde nur ein
  verweigertes Beenden geloggt.
- **Abgemeldeter Store:** Die Karte bietet nur „Erneut anmelden“, „Trennen“ gibt es erst danach wieder über „Verwalten“.
- **Keine Store-Logos in der App:** Die Kacheln zeigen den Buchstaben mit Farbring in einem eigenen Ton je Store (Canvas 7.11.,
  `LauncherState.tint`). Spiele ohne Cover zeigen die Typo-Karte (`TypoCover.swift`), ohne fremde Bilder.
- **Entschieden (8.11., Nutzer: bleibt), Bilder über Steam-Zwillinge:** Overwatch, Diablo IV und Call of Duty aus Battle.net holen ihr Logo weiter von Steams
  CDN (`steamTwin` in `Artwork.remoteURLs`), wie vor dem Launcher-Menü.
- **⧉ öffnet das kleine Menü (live offen):** View bzw. Create. Beim DualSense ist Create eine Bildschirmfoto-Geste von macOS.
  Nightforge setzt sie nur ab, solange es selbst vorn ist (`preferredSystemGestureState = .disabled`), und gibt sie beim
  Wechsel ins Spiel zurück. Der Header sagt, das sei „not guaranteed to be respected“: am DualSense prüfen, ob Create in
  Nightforge das Menü öffnet und im Spiel weiter Bildschirmfotos macht.

## Battle.net (0.3.2, Zweig `claude/battlenet-032`)

- **Schritte 0–2 stehen:** `ProductDB` liest `product.db` nur lesend, `BattleNetLibrary` macht daraus Karten, Mac-Client
  zuerst, der Windows-Client läuft in `Nightforge/BattleNet/Prefix`, nie in Steams Prefix. Noch startet keine Karte, „Spielen“
  sagt das. Sichtbar werden die Spiele, sobald der Spieler Battle.net auf seiner Launcher-Karte verbindet (derselbe Schlüssel
  `battleNetStore`, jetzt `BattleNetStore.link()`).
- **Echte Daten (6.11.):** Hearthstone lief während des Downloads und danach durch den Parser; die Tests nutzen beide
  Dateien, ohne Pfade, Sprache und Kontoland (`tests/BattleNetTest/fixtures`). `product.db` hält das Land des Kontos und der
  IP in Feld 3.11, 3.12 und den Build-Tags: nie loggen. Während des Downloads steht nur `active_operation`, der Rest ist 0,
  die Karte zeigt dann „Preparing download …“.
- **Mac-Agent und externe Laufwerke:** Der Agent hat keinen Zugriff auf Wechselmedien und steht nicht in „Dateien und
  Ordner“; die Installation auf die NVMe endete mit EPERM (BLZBNTAGT000002BF). Blizzards Mac-Spiele bleiben deshalb
  auf der internen Platte, Nightforge schlägt für sie keinen Umzug vor und sagt das (`Game.moveNote`).
- **Vor Schritt 4:** `Engine.killLeftovers` beendet jedes Wine-Programm aus Nightforges Engine-Ordnern, auch im eigenen
  Prefix. Ein Steam-Neustart träfe also den Battle.net-Client: Ausnahme mit Test. „Nightforge vollständig entfernen“ muss
  den wineserver von Battle.net beenden.
- **DXMT-Lizenz:** Unser 0.80 (589adb7) steht unter MIT, die Angabe in `THIRD_PARTY_NOTICES.txt` stimmt. DXMTs `main` steht
  inzwischen unter LGPL-2.1-or-later: Beim nächsten DXMT-Update den Hinweis ändern und die Quellen wie bei Wine mitliefern.

## Battle.net-Start (0.3.3, Zweig `claude/battlenet-start-033`)

- **Gebaut:** `BattleNetStart.swift`, `LibraryModel.launchBattleNetMac`. Client versteckt hochfahren (`startHidden`), warten bis er
  angemeldet und bereit ist (Log: Konto `Ready` und `GameController initialization complete`), dann ein zweiter Aufruf des
  Programms mit dem einen Argument `--exec=launch <Startcode>`. Ab da wie jedes Spiel: Vorhang, Prozess im Spielordner, Bühne,
  Beenden über das Overlay, Spielzeit in `Nightforge/BattleNet/playtime.json`. Keine neuen UI-Elemente, nur neue Texte in der
  vorhandenen Startzeile. An Spieldateien ändert Nightforge nichts (auch kein `ControllerCompatibility.prepare`/HUD wie bei Steam).
- **Belegt, nur statisch** (Client 2.53.8.17986, nicht ausgeführt): Die Optionsliste hat `exec,e` „Execute a command“; im Kern
  stehen `launch_uid`, `handle_uri` und Log-Zeilen wie `Game launch options: programId=`. Der Loader reicht Argumente an den Kern
  weiter. Ob `launch WTCG` in der zweiten Instanz greift, zeigt erst der Live-Test.
- **Unsicher, Live-Test:** (a) `launch <Code>` auf dem heutigen Mac-Client; (b) `launch_uid wow_classic` für Classic (kein Startcode,
  reine Ableitung); (c) die Logzeilen `Game launch options` als Zeichen „genommen“. Schlägt (a) fehl, kommt nach 30 s das
  Client-Fenster mit „Battle.net wartet auf dich“, der Spieler drückt dort auf Spielen, und Nightforge folgt dem Spiel. Hat der
  Client den Start laut Log angenommen, wartet Nightforge bis 120 s, damit sein Fenster einen normalen Start nicht unterbricht.
- **Live prüfen (mit Hearthstone, `/Users/thomas/games/Hearthstone`):** 1. Client läuft, angemeldet: Spielen, Vorhang, Spiel startet ohne Klick.
  2. Client aus: Spielen startet ihn versteckt, dann das Spiel. 3. Nach dem Spiel: zurück in Nightforge, „Willkommen zurück“, Spielzeit
  auf der Karte (ab 1 Minute). 4. Beenden über das Overlay. 5. B/Esc während des Wartens bricht ab. 6. Keine zweite Battle.net-App bleibt
  im Dock stehen (der Aufruf mit `--exec` soll sich beenden). 7. Abgemeldet: Fenster kommt, „Melde dich im Battle.net-Fenster an“,
  danach startet das Spiel. 8. Update wartet: Client öffnet die Spielseite, Hinweis in Nightforge.
- **Bewusst so:** Der Client bleibt nach dem Spiel versteckt offen (wie Steam für Mac). Ihn zu beenden wäre möglich, kann aber einen Download treffen.
- **`battlenet://`:** `battlenet://<Startcode>` öffnet nur die Spielseite (Fallback-Weg). Der Client hat auch eine Launch-Aktion für URIs (`UriController`,
  `launch`, `update`, `install`); die genaue Form ist nicht belegt und nicht eingebaut.

## Mac-Versionen

- **Windows-Fallback** hat noch nie wirklich ausgelöst (keine Mac-Version ist bisher abgestürzt).
- **Speicherplatz vor Updates prüfen.** Steam für Mac hat Batman bei einem Auto-Update geleert und
  dann wegen Platzmangel pausiert. Nightforge zeigt das an und bietet „Weiter laden“
  (`Engine.unpauseDownload`). Vor einem *Download* prüft Nightforge den Platz inzwischen (`SpaceCheck`, UX-Roadmap 4.1);
  vor *Updates*, die Steam von selbst startet, noch nicht (Steams `BytesToStage`, `UpdateState.pending`).
- **Ein Laufwerk, das es nicht mehr gibt** (Nutzer, 1.11.). Sonic Mania lag auf dem alten Stick „Spiele test“, und
  Nightforge wartet, dass er wieder angesteckt wird („schließ es an, um es zu spielen oder zu verschieben“). Ist der Stick
  weg, kaputt oder neu formatiert, hängt das Spiel fest. Es gibt kein „Vergessen“, und Deinstallieren braucht das
  Laufwerk.
  - Vorschlag: In Einstellungen › Speicher bei einem nicht angeschlossenen Laufwerk „Laufwerk vergessen“, mit
    Rückfrage. Seine Spiele gelten danach als nicht installiert und lassen sich neu laden, auf den Mac oder ein anderes
    Laufwerk. Dafür die Einträge bei Steam (`libraryfolders.vdf`), Epic (legendary) und GOG (`installed.json`) entfernen.
    Spielstände liegen im Prefix auf dem Mac und bleiben.
  - Auf der Spielseite zusätzlich „Neu laden“, das die alte Kopie vergisst.
- **Platzprüfung, was noch fehlt** (Nutzer, 1.11.: Control von Epic und The Evil Within 2 von GOG zugleich, 44 GB frei).
  Laufende und wartende Downloads zählen mit (`SpaceCheck.committed`), der Mac behält 10 GB, unter 20 GB fragt Nightforge
  vorher, und ein knappes Laufwerk zeigt eine ruhige Meldung (676d87f). Seit 3.11. zählt ein Download mit dem, was er
  auf der Platte belegt (`Game.installedSize`: Epics und GOGs Dateien kommen gepackt, Steam entpackt mehr), nicht mit
  dem, was herunterkommt. Offen:
  - Epic- und GOG-Updates beim Start („Aktualisieren und spielen“) prüfen keinen Platz: Ihre Größe kennt Nightforge
    vorher nicht (`pendingUpdate` ist 0). legendary und gogdl könnten sie nennen.
  - Steam für Mac belegt die ganze Größe eines Spiels gleich zu Beginn (`MacSteamProgress`). Ein laufender Download
    dort zählt trotzdem mit seinem Rest, also womöglich doppelt. Am echten Download prüfen, ob der freie Platz sofort
    fällt; dann für Mac-Downloads von Steam nichts mehr anrechnen.
  - `EpicTest` und `GOGTest` liefen für die neue Größe nicht (am 3.11. hing `ps`). Sie haben noch keinen Fall für
    einen laufenden Download.

## Schnellmenü und „Später spielen“ (0.3.2) – Zweig `claude/amazing-archimedes-75496a`, in der echten App prüfen

Gebaut und getestet (`tests/GameMenuTest`), aber noch nie live gesehen. Die Aktionsliste steht an einer Stelle
(`GameMenu.swift`), Rechtsklick und Schnellmenü zeigen dieselbe; ein neuer Eintrag ist ein `case` dort. Zu prüfen:

- **Langer Klick** (`LongClick`, 0,45 s): öffnet das Menü auf einer Karte in Bibliothek und Startseite, ein normaler
  Klick wählt und öffnet weiter wie bisher, und das Loslassen danach löst nichts aus. Synthetische Klicks erreichen
  SwiftUI-Gesten nicht, das geht nur von Hand.
- **Knopf auf der Karte:** „···“ unten in der Mitte beim Überfahren, auch auf der kleinsten Größe (116 pt) neben Controller- und
  Download-Zeichen; auf der Startseite nur auf der vorderen Karte.
- **Pad:** ☰ gehalten öffnet das Menü, kurz die Optionen (jetzt beim Loslassen), B schließt, der Rahmen bleibt drin und
  geht danach zurück. Dazu ☰ + ⧉ an einem Pad ohne Stick-Tasten: öffnet das Overlay, nicht das Menü.
- **Platz:** Menü rechts oder links neben der Karte, am Fensterrand; längste deutsche Zeile in 300 pt.
- **Chip „Später spielen“** in der Bibliothek: erscheint ab dem ersten Spiel, bleibt beim Filtern stehen, geht aus,
  wenn das letzte Spiel die Liste verlässt.

## Controller

- **Die meistgenutzten Controller durchgehen** (Nutzer, 1.11.). In Nightforge ist bisher nur der DualSense live
  bestätigt. Prüfen:
  - Welche Controller verbreitet sind: Xbox Series/One, DualShock 4, DualSense Edge, Switch Pro und Joy-Cons, 8BitDo,
    Steam Controller, günstige XInput-/DirectInput-Pads, MFi.
  - Was macOS' GameController je Modell meldet: Tastennamen, Symbole (beim DualSense ist ☰ nur `capsule.portrait`),
    Akku, Licht, Vibration, Gyro.
  - Wie sie in Windows-Spielen unter Wine ankommen (winebus/SDL, Xbox-IDs).
  - Was Nightforge daraus braucht: Hinweis-Symbole je Stil, Belegung (Nintendo hat A und B vertauscht), Tests.
  - Am besten zuerst als Recherche, dann mit den Geräten, die der Nutzer oder Bekannte haben.
- **DualSense in Windows-Spielen auf winecx:** OxyRail funktioniert seit dem Xbox-360-ID-Patch (PR #8).
  Noch offen: Hotplug auf winecx (auf 11.18 geprüft: SDL nimmt den Pad nach Aus/An wieder auf) und weitere
  Spiele (reine XInput-Spiele, Unreal, DirectInput-Spiele).
- **Preis des Xbox-360-ID-Patches:** Windows-Spiele mit eigener DualSense-Unterstützung zeigen Xbox-Symbole,
  adaptive Trigger, Lichtleiste und Bewegungssensor fehlen. Ein besserer Weg bräuchte beides: den rohen Pad
  für solche Spiele und einen XInput-Pad für den Rest (`engine/patches/winebus-*-xbox360-ids.patch`).
- **Mac-Ports mit dem synthetischen Xbox-Pad** (`ControllerCompatibility`): bisher nur mit Batman geprüft.
  Andere alte Ports (Feral, Aspyr) wären gute Kandidaten.
- **PS-Taste im Spiel** (`SteamGuideButton`, 29.10.): Vor jedem Steam-Start schaltet Nightforge „Guide-Taste
  fokussiert Steam“ ab (`Controller_CheckGuideButton` in `userdata/<id>/config/localconfig.vdf`), bei Windows-Steam
  und Steam für Mac. So öffnet die PS-Taste außerhalb von Spielen kein Big Picture mehr. Laut steamui (Stand Oktober 2026)
  fragt Steam die Einstellung im Spiel nicht ab und reicht den Druck ans Overlay weiter. Ungeprüft: was die Taste
  in einem Windows-Spiel tut (dort gibt es kein Overlay, `gameoverlayrenderer=d`), und ob das Overlay in
  Mac-Spielen damit noch aufgeht.
- **Pad holt Nightforge nach vorne** (Nutzer, 1.11., „ja unbedingt“, gebaut auf `claude/tv-fullscreen-61ab1e`,
  `InputRouter.wakeIfIdle`): Läuft kein Spiel und ist eine andere App vorne, holt ein frischer Druck (A, B, X, Y, ☰,
  Steuerkreuz) Nightforge nach vorne, wie Big Picture. Nicht während ein Spiel aus der Bibliothek läuft oder startet,
  und nicht über einer anderen App, die sich als Spiel ausweist (`LSApplicationCategoryType` games). Am TV prüfen:
  Safari vorne, Druck auf A, Nightforge kommt; ein Spiel vorne, nichts passiert.
- **Kleines Controller-Overlay** (0.3.0, Branch `claude/tv-fullscreen-61ab1e`, `GameOverlay.swift`; Anlass: Left 4 Dead 2
  hing am 31.10. im Ladebildschirm, „Man würde auf der Couch sitzen und könnte nichts machen und müsste aufstehen.“):
  - **Gebaut:** Beide Sticks drücken (L3 + R3) und 2 s halten. Dann kommt ein ruhiges Panel über das Spiel:
    Weiterspielen (B oder die Sticks noch einmal halten), Spiel beenden (mit Rückfrage) und Zu Nightforge (das Spiel
    läuft weiter). Alles mit PadFocus bedienbar, abgedunkelt statt weichgezeichnet. Die Kombination steht im Panel und
    in Einstellungen › Controller › „Im Spiel“. Ein Pad ohne Stick-Tasten nimmt ☰ + ⧉.
  - **Warum die Sticks:**
    - Die PS-/Xbox-Taste öffnet seit macOS 26 Apples Game Overlay (support.apple.com/105118).
    - Die „Home-Tasten-Ausnahmen“ gelten nur für die App vorne, und das ist das Spiel. Für Windows-Spiele schaltet
      auch winebus die Geste nicht ab, denn dessen SDL bindet kein GameController.framework ein, nur IOKit/HIDAPI.
    - Create/Share trägt auf macOS 27 eigene Gesten: Bildschirmfoto, Aufnahme, „Highlight“ der letzten 15 s
      (Strings von GameControllerSettingsUI). Auf DualSense ist das `buttonOptions`, also ⧉ in „Share + Options“.
    - Die Stick-Tasten tragen keine System-Geste. Nightforge fasst die Home-Taste gar nicht mehr an.
  - **Beenden:** Nightforge weckt den ganzen Prozessbaum, bittet um Ende (SIGTERM) und tötet nach 3 s (SIGKILL), auch
    ein hängendes Spiel. Dazu gehören die Programme im Spielordner und alles, was sie gestartet haben, nie aber
    wineserver, `C:\windows\…`, Steam oder Nightforge (`GameProcesses.targets`). Danach räumt der normale Ablauf auf
    (`watchForGameEnd`, Willkommen zurück). `wineserver -k` braucht es dafür nicht.
  - **Technik:**
    - Den Pad liest Nightforge auch im Hintergrund (`GCController.shouldMonitorBackgroundEvents`). Das ist erst seit
      macOS 15.5 verlässlich, und Nightforge setzt es erst beim ersten verbundenen Controller (SDL sah sonst
      Abstürze). Im Spiel wertet `InputRouter` nur das Halten aus (`reach`), sonst nichts.
    - Das Panel ist nicht aktivierend (`.nonactivatingPanel`, Level `.screenSaver`, `.canJoinAllSpaces` und
      `.fullScreenAuxiliary`), also kein Space-Wechsel. Hat ein Spiel den Bildschirm exklusiv belegt (Schild-Fenster),
      kommt Nightforge zusätzlich nach vorne.
    - Windows-Spiele hält Nightforge solange mit `SIGSTOP` an. Begründung: Wines Pad-Treiber läuft in
      `winedevice.exe`, XInput liefert beim Weiterlaufen den aktuellen Zustand statt der Zwischendrücke, und der Ton
      setzt aus. Mac-Spiele laufen weiter und reagieren mit, weil GameController ihnen die Drücke sonst gesammelt
      nachliefert.
  - **Am Fernseher prüfen:**
    - Kommt L3 + R3 halten im Windows- und im Mac-Spiel an (DualSense und Xbox)? Löst macOS dabei nichts aus
      (Game Overlay, Bildschirmfoto)? Was macht das Spiel in den 2 s mit den Stick-Drücken?
    - Liegt das Panel über dem Spiel, ohne Space-Wechsel? Steuert der Pad nur das Panel?
    - Ist ein pausiertes Spiel wirklich still, und läuft es nach Weiterspielen ohne verschluckte oder doppelte
      Eingaben weiter? Was macht Steam (Spielzeit, „läuft“)? Ein Online-Spiel nicht lange pausieren.
    - Spiel beenden bei einem hängenden Spiel (Left 4 Dead 2 im Ladebildschirm): Nach höchstens ~3 s ist es weg,
      danach kommt Willkommen zurück. Bleibt Steam dabei heil?
    - Zu Nightforge: Bibliothek vorn, das Spiel läuft weiter, „Zum Spiel wechseln“ führt zurück.
  - **Unsichtbar über ABZU** (live 3.11. abends, Build ad385b4): ABZU (Epic, DXMT `-dx11`, MetalFX, im Fenster in
    Bildschirmgröße, Metal-HUD „Game Mode On“, „Composited“): L3 + R3 öffnete das Overlay laut `wine.log` („Overlay up
    (menu) …“, „the pad reaches Nightforge“, „resume on menu“), zu sehen war es nicht, das Bild stand (pausiert), der
    Ton knackte. In Control (D3DMetal, ohne Game Mode) kam es. Das Level erklärt es nicht: das Panel liegt auf
    `.screenSaver` (1000), ABZUs Fenster auf L27; eine Probe im Scratchpad (Metal-Fenster auf L27, Panel wie
    Nightforges) zeigt das Panel davor und sichtbar. Verdacht: Mit Game Mode zeigt macOS die Bilder des Spiels direkt
    an und nimmt andere Fenster erst mit dem nächsten Bild hinzu; das Spiel wurde aber sofort angehalten. Auf
    `claude/overlay-visible` (von 48e75ba). Nachtrag des Nutzers: Das Panel lag hinter dem Spielfenster, die
    Eingaben kamen an. Jetzt geht das Panel über das höchste fremde Fenster, das den Bildschirm großteils
    bedeckt (das Spiel, gleich auf welchem Level, oder der Schild eines belegten Bildschirms; nie unter
    `.screenSaver`, Nightforges Vorhang zählt nicht). „Overlay up“ nennt die Fenster des Spiels mit Level, das Level
    des Panels und ob es auf dem sichtbaren Space ist. Angehalten wird erst, wenn nach 300 ms nichts mehr vor dem
    Panel liegt und macOS es als sichtbar zählt (`occlusionState`). Sonst hebt Nightforge es über das, was davor
    liegt, holt es noch einmal nach vorne („Overlay not seen … after 300 ms (in front of it <Besitzer> L.. B×H …):
    raised to L…“) und schaut nach weiteren 300 ms wieder. Klappt auch das nicht, geht das Panel, das Spiel läuft
    vorne weiter, und `wine.log` sagt „Overlay still not seen … (in front of it …): it goes, the game runs on in
    front“. Live: ABZU wie oben, L3 + R3 → Panel sichtbar, „Pausiert“, das Bild steht erst danach. Sonst die beiden
    Zeilen schicken: sie nennen Besitzer, Level und Größe dessen, was vor dem Panel lag. Danach Control und ein
    Spiel mit Game Mode über D3DMetal zum Vergleich.
- **Hängendes Spiel von selbst erkennen** (später): Das Spiel lebt, zeichnet aber keine Bilder mehr (Bildzeilen von DXMT
  oder dem Vulkan-Layer stehen) oder sein Fenster antwortet nicht. Dann bietet Nightforge das Overlay mit „Spiel
  beenden“ an, ohne zu raten, wenn ein Ladebildschirm nur lange dauert.
- **Großes Nightforge-Overlay** (nach 0.3.0, der Nutzer will es „später schön ausarbeiten“): Uhrzeit, Controller-Akku,
  laufende Downloads, Bildschirmfoto, Lautstärke, Leistungsanzeige, Bildratenbegrenzung. Entwurf: `docs/ENTWURF-OVERLAY.md`, drei Varianten auf dem Board `Overlay.dc.html`, die Wahl des Nutzers steht aus. **Anforderung des Nutzers (8.11.):** Solange das Overlay offen ist, bekommt das Spiel keine Controller-Eingaben; Windows über eine stille Eingabe in `winebus` (noch nicht gebaut), Mac-Versionen ohne sauberen Weg, siehe Entwurf. **Gewählt: Variante A** (B bleibt Kandidat für den Konsolen-Modus, C als Idee; Board `docs/entwuerfe/Overlay.dc.html`).
  - **Gebaut, Stufe 1** (`claude/overlay-entwurf`, noch nicht live): Seitenleiste aus Bausteinen (`OverlayTiles.swift`, `OverlayView.swift`) mit Spielname, Sitzungszeit, Uhr, Akku je Controller, Weiterspielen, Spiel beenden, Zu Nightforge. Ein neuer Baustein ist ein neuer Typ und ein Eintrag in `OverlayTiles.all`. Das Panel nimmt nie Tasten, außer bei „Startet nicht?“ (`canBecomeKey` hängt jetzt daran). Das Spiel läuft erst weiter, wenn nichts mehr gedrückt ist, höchstens nach 1 s (`OverlayRules.mayRunOn`; vorher löste „Weiterspielen“ beim Drücken aus und das Spiel sah die Taste). Mac-Versionen stehen jetzt auch; reine Online-Spiele auf dem Mac laufen weiter, das Overlay sagt: „Dieses Spiel bekommt deine Eingaben weiter.“
  - **Größe nach dem Live-Test (8.11., „ein wenig zu groß für Full HD und auf dem Mac dann sowieso“):** `OverlayMetrics` rechnet jetzt nach Sitzplatz (`OverlaySeat`, Fernseher aus `GameDisplay.isTV`) und nach Punkten; Regeln in `tests/GameOverlayTest`, Bilder im Notizordner. **Live prüfen:** MacBook und Full-HD-Fernseher, dazu der 4K-Fernseher, sobald er da ist: mit 1920×1080 Punkten wie Full HD, mit 3840×2160 Punkten gleicher Anteil am Bild. Ein Fernseher ohne bekannten Namen und ohne Größe zählt als Schreibtisch und bekäme die kleine Karte.
  - **Stille Eingabe, gebaut, noch nicht bei Spielern** (Nutzer 8.11. „Ja, bauen“; `engine/patches/winebus-winecx-pad-silence.patch`, `PadSilence.swift`, `tests/PadSilenceTest`): Solange das Overlay offen ist, meldet unser Wine-Treiber dem Spiel einen ruhenden Pad. Nur in `winedevice.exe`, nichts im Spiel. Ohne Nightforges Bitte tut der Patch nichts. **Frist:** Nightforge schreibt eine Ablaufzeit (5 s) und erneuert sie alle 2 s auf dem Haupt-Thread; hängt oder stürzt es ab, hat der Spieler den Pad nach spätestens 5 s wieder. Der Treiber antwortet, nur dann läuft ein reines Online-Spiel weiter, sonst wird angehalten wie bisher. Lokal gebaut mit `scripts/build-winebus-local.sh <ref>`, Ergebnis in `~/Library/Caches/nightforge-winebus-build/out/<ref>/winebus.so`. Für Spieler fehlt noch ein Lauf von `gamepad.yml` und der neue Eintrag in `components/manifest.json`, **erst nach dem Live-Test**. Nur winecx, Wine 11.18 hat den Patch nicht (dort: keine Antwort, also Anhalten). Spielernummern und Stufe 2 folgen.
  - **Live prüfen, stille Eingabe:** Vorbereiten: Spiele und Steam beenden, den gebauten `winebus.so` nach `~/Library/Application Support/Nightforge/Components/winecx/4.7.3/Libraries/Wine/lib/wine/x86_64-unix/winebus.so` kopieren (Rückweg: die Datei aus `Components/gamepad/4.7.3-15/…/x86_64-unix/`), Steam neu starten. (a) Windows-Spiel, Overlay offen: Figur reagiert nicht, nach dem Schließen keine Geisterdrücke, keine Meldung „Controller getrennt“. `notifyutil -g io.github.lordhayne.nightforge.pad-silence` zeigt eine Zahl, geschlossen 0. (b) Reines Online-Spiel (Overwatch): `wine.log` sagt „the pad driver answered: it runs on“, das Overlay „Läuft weiter“, die Figur bewegt sich nicht, die Verbindung bleibt. (c) Sicherung: Nightforge bei offenem Overlay mit `kill -9` beenden, der Pad geht nach höchstens 5 s wieder (ein angehaltenes Spiel läuft erst beim nächsten Nightforge-Start weiter, wie bisher); dasselbe mit `kill -STOP`, danach `kill -CONT`. (d) Rumble im Moment des Öffnens, Spiel mit Steam Input, zweiter Pad eingeschaltet während der Sperre. (e) Ohne den neuen `winebus.so`: Spiel wird angehalten wie vorher, kein Fehler. (f) Mac-Version: `notifyutil` bleibt bei 0.
  - **Gebaut, Glasblatt-Leiste** (Wahl des Nutzers 23.11., Board `docs/entwuerfe/overlay-varianten-04/index.html`, Zweig
    `claude/overlay-glasblatt-04`, noch nicht gemergt, nicht live gesehen): Leiste rechts über die ganze Höhe, etwa ein Drittel
    der Breite, getöntes Glas ohne Unschärfe (`Glass.leaf`), Lichtnaht an der Kante als eigene Core-Animation-Ebene
    (`OverlaySeam.swift`), Karten für Lautstärke des Macs, Bildrate (ab dem nächsten Start), Bildschirmfoto und Download.
    **Live prüfen:** (a) Aussehen am MacBook und am Fernseher, Lesbarkeit aus 3 m, die Naht läuft und steht bei „Bewegung
    reduzieren“ still. (b) Kosten: Metal-HUD oder `powermetrics` bei offenem Overlay über einem Online-Spiel, das weiterläuft
    (Overwatch), mit und ohne Naht. (c) Lautstärke mit dem Pad am MacBook, am AV-Receiver über HDMI (dort wird die Karte
    erwartungsgemäß fehlen). (d) Bildrate wählen, Spiel neu starten: `wine.log` nennt die neue Grenze, die Spieloptionen
    zeigen „Eigene“. (e) Foto mit und ohne „Bildschirmaufnahme“: Datei im Bildschirmfoto-Ordner, ohne Erlaubnis nur der
    Satz, keine Abfrage von macOS. (f) Download-Karte während eines Steam-Downloads.
  - **Live prüfen:** (1) L3 + R3 am Fernseher und am MacBook: Leiste rechts, aus 3 m lesbar, Spiel links sichtbar, nicht abgedunkelt. (2) The Forest und ein Unreal-Spiel: minimieren sich beim Öffnen nicht. (3) A und B auf „Weiterspielen“ und erneutes Halten: Das Spiel sieht keine Taste; in `wine.log` steht „the fingers off the pad after … ms“; **immer 1000 ms** hieße, GameController meldet das Loslassen im Hintergrund nicht. (4) Windows-Spiel: Figur steht, Ton pausiert, nach dem Weiterspielen keine Geisterdrücke. (5) Eine Mac-Version (derzeit keine installiert): steht, und kommt nach dem Weiterspielen ein Stau an Eingaben? (6) Reine Online-Spiele: auf dem Mac läuft es weiter und der Satz steht da; unter Windows, wie lange trägt die Verbindung die Pause (Overwatch)? (7) Maus: Die Knöpfe lassen sich klicken, obwohl das Panel keine Tasten nimmt. (8) Zeiger verschwindet wie bisher. (9) Akku von DualSense und Xbox stimmt im Spiel. (10) Sitzungszeit passt auch bei Spielen mit eigenem Launcher. (11) „Startet nicht?“, der Ausweg vom Vorhang (`.stuck`) und Beenden wie bisher, auch Spiel neu starten bei später verbundenem Controller. (12) Spiel wechselt den Bildschirmmodus (ABZU): Leiste zieht mit.
- **Zwei Controller, lokaler Koop mit Split-Screen** (Nutzer, 29.10.): ungeprüft. Erwartet wird:
  - Windows-Spiele: winebus/SDL gibt jeden Pad als eigenen Xbox-360-Pad weiter (XInput-Plätze 1–4).
  - Neuere Mac-Spiele mit dem GameController-Framework können mehrere Pads von sich aus.
  - Offen ist, ob macOS bei alten Mac-Ports mit dem synthetischen Xbox-Pad (`ControllerCompatibility`) mehr als einen Pad nachbildet.
  - Nightforge selbst hängt sich an jeden Pad (`InputRouter`), beide steuern die Oberfläche.

  Testen mit zwei Pads (DualSense + Xbox oder zwei DualSense):
  - je ein Windows- und ein Mac-Spiel mit lokalem Koop aus der Bibliothek;
  - ob jeder Spieler seinen eigenen Pad bekommt und die Reihenfolge stimmt;
  - ob ein zweiter Pad, der mitten im Spiel eingeschaltet wird, noch ankommt;
  - ob der Controller-Test der Ersteinrichtung bei zwei Pads sinnvoll bleibt (er zeigt nur einen).
- **L1/R1 zwischen Startseite und Bibliothek** (Nutzer, 31.10., gebaut auf `claude/tv-fullscreen-61ab1e` – die TV-Session
  hat es mitgebaut, weil sie `InputRouter` für das Overlay ändert; `InputRouter.section`): L1 führt immer zur Startseite,
  R1 immer zur Bibliothek, auch von einer Spielseite; kein Umschalten, die Richtung steht fest. In einem Sheet, im
  Download-Panel, bei der Ersteinrichtung und im Spiel tun sie nichts. Die Chips „L1“/„R1“ (Xbox „LB“/„RB“) neben
  „Startseite | Bibliothek“ erscheinen nur mit verbundenem Controller. Der Sprung um fünf Spiele ist weg, L2/R2
  bleiben, ☰ öffnet seit 1.11. die Optionen (`docs/ENTWURF-CONTROLLER.md`); der Controller-Test sagt „Geht zur Startseite/Bibliothek“. Live bestätigt (1.11.). Am Gerät noch ansehen:
  Chips und Beschriftungen im Controller-Test, mit DualSense und Xbox-Pad.
- **Suche mit dem Controller** (Nutzer, 31.10., Idee, noch nicht besprochen): Heute erreicht man die Suche nur mit der
  Tastatur (⌘F oder /). Möglichkeiten:
  - Buchstaben-Sprung ohne Tippen: Bei Sortierung „Name“ springt eine Taste plus Stick oder Steuerkreuz von A nach B
    nach C, eine Buchstabenleiste am Rand zeigt, wo man ist. Klein, wie in Konsolen-Bibliotheken.
  - Eigene Bildschirmtastatur aus Glas: Eine Taste öffnet die Suche, zum Beispiel ⧉ Create/Ansicht. Eine kompakte
    ABC-Tastatur, die man mit dem Steuerkreuz bedient. A tippt, B löscht, die Treffer laufen live mit. Weil
    „rdr2“/„bg3“ schon gehen, reichen meist 2–3 Buchstaben.
  - Sprachsuche über das Mac-Mikrofon (Taste halten und Spielnamen sagen, `SFSpeechRecognizer`): bequem, braucht aber
    eine Freigabe von macOS. Eher später.
  - Empfehlung: Buchstaben-Sprung und Bildschirmtastatur zusammen, Sprache später.
  - **Buchstaben-Sprung gebaut am 8.12.** (`claude/plan04-0712-04`, `LetterJump.swift`, `tests/LetterJumpTest`): In der
    Bibliothek bei Sortierung „Name“ **R3 halten** (rechter Stick drücken), dann Steuerkreuz oder linker Stick: ↑/← zum
    vorigen, ↓/→ zum nächsten Anfangsbuchstaben, gehalten geht es weiter. Am rechten Rand steht solange die Leiste
    „# A–Z“, der eigene Buchstabe in der Akzentfarbe, Buchstaben ohne Spiel blass (sie werden übersprungen). Die
    Hinweisleiste nennt „R3 Halten: A–Z“. Nicht bei einer Suche oder anderer Sortierung. R3 war allein frei (nur L3 + R3
    öffnet das Overlay); kommt L3 dazu, verschwindet die Leiste.
    - **Offene Wahl:** „The Forest“ steht unter T, weil das Raster so sortiert. „The“ zu überlesen hieße, auch die
      Sortierung zu ändern.
    - **Live prüfen:** (1) R3 halten geht am DualSense bequem, der rechte Stick scrollt dabei nicht. (2) Leiste im Fenster
      und am Fernseher gut lesbar, verdeckt keine Cover störend. (3) Hinweisleiste im kleinen Fenster nicht zu voll.
      (4) L3 + R3 öffnet im Spiel weiter das Overlay.

## Darstellung und Leistung

- **Shader auf dem DXMT-Weg früher übersetzen** (Plan und Stand `docs/ENTWURF-SHADER.md`, für 0.3.3).
  - Stufe 0 gemessen (7.11.): Die erste Runde ist die Lücke, die zweite fast sauber. Stufe 1 (`engine/patches/dxmt-0.80-prepare-shaders.patch`) ist seit dem Merge auf `main`, und die App schreibt die Option ab Werk (`Engine.swift:3150`). Stand 8.12.: Das ausgelieferte Grafik-Paket `11.18-dxmt0.80-17` enthält den Patch nicht (kein `prepareShaders` in seiner `d3d11.dll`); bei Spielern wirkt Stufe 1 also noch nicht. Weiter nicht gemessen.
  - LGPL vom Nutzer freigegeben (8.11., `docs/ENTSCHEIDUNG-DXMT-LGPL.md`). App schreibt die Option für alle Spiele außer Overwatch und Spielen mit Anti-Cheat (`ShaderCaches.hasAntiCheat`). Offen: Kurztest vor dem Merge, Messung ABZU als späterer Beleg. Overwatch nur mit OK.
  - `ShaderCaches.folders` kennt `C/dxmt/<exe>/com.apple.metal` nicht: „Shader löschen“ lässt Metals Cache stehen.
- **Die Optionen eines Steam-Spiels lesen `appinfo.vdf` auf dem Main-Thread** (Release-Review C4, für 0.3.2).
  - **Teilweise erledigt (8.11., f0d1adc):** Die Datei wird nur noch einmal pro Änderung gelesen (bis 64 MB im
    Speicher), nicht mehr für jedes Spiel neu. Das Auswerten je Spiel läuft weiter auf dem Main-Thread.
  - `SettingsViews` holt `SteamProgram.storeProgram` im `init`.
  - `SteamCatalog.cachedAppInfo` merkt sich das Ergebnis je App-ID, liest die Datei für jedes andere Spiel also ganz
    neu.
  - Hier ist sie 1,0 MB groß, das kostet Millisekunden. Eine Bibliothek mit Tausenden Spielen hat aber eine viel
    größere.
  - Abhilfe: das Programm in einem Task holen oder je Datei einmal einen Index App-ID → Stelle bauen.
  - **Erledigt auf `claude/c4-033` (8.11., für 0.3.3):** Die Optionen holen Programm und Programmliste in einem
    abgekoppelten Task, sobald sie offen sind. Ein Index je Datei lohnt nicht: Die Suche springt von App zu App über
    die Größenangaben und liest nur den einen Eintrag.
- **MetalFX im Vulkan-Layer** (Retina für Vulkan-Spiele, PR #1): Die Metal-Seite ist geprüft, in einem Spiel noch nicht.
- **MoltenVK 1.4.2** (PR #1) ist in keinem Spiel getestet. 1.4.0 scheiterte an Shadern von No Man's Sky.
- **Bildratengrenze auf D3DMetal:** Das Limit steht seit 20.12. in der Erlaubnisdatei, nicht mehr in Steams Umgebung; die Datei wird beim Start von Nightforge und nach dem Ende der gestarteten Spiele gelöscht (Starts an Nightforge vorbei: kein Limit). Ob die gelernte Grenze
  (FramePacing) auch für D3DMetal-Spiele greift, prüft Block F2 in `docs/LIVETEST-0.4.md` (gebaut auf
  `claude/nachtpaket-04`). Für DXMT arbeitet sie: OxyRail schreibt seine Bildrate ins Log, hält 60 und bleibt deshalb bei 60 (28.10.). Ein Spiel, das 60 nicht hält, ist noch nicht durchgelaufen
  (es braucht mindestens drei volle Spielminuten am Stück, bevor das Limit auf 40 geht).
- **Automatik nach Hardware im Spiel prüfen** (`Hardware.swift`, PR #31): Nur mit Tests geprüft.
  An einem externen Monitor ohne Retina muss MetalFX in den Optionen „Automatisch (Aus)“ zeigen, das Spiel ohne
  Hochskalieren starten (im Log keine `MetalFX`-Zeile bzw. kein `metalSpatialUpscale` in `dxmt.conf`) und am
  MacBook-Bildschirm wieder mit. Im Stromsparmodus muss das Bildraten-Limit bei 40 (120 Hz) starten und die
  gelernte Grenze für normales Spielen unverändert bleiben (eigener Platz `framePacing.<Spiel>.lowPower`, seit 15.12.).
- **DXMT-Shader-Cache über einen Neustart** (`~/Library/Caches/Nightforge/dxmt`, PR #1): Der Cache füllt sich
  (4,9 MB nach OxyRail), aber seit dem 26.10. hat der Mac nicht neu gestartet. Nach dem nächsten Neustart prüfen,
  dass `shaders_320.db` noch da ist und die erste Spielminute weniger hakt.
- **Einrichtung direkt nach dem Download** (`LibraryModel.prepare`, PR #1): Ist ein Windows-Spiel fertig geladen,
  installiert Nightforge im Hintergrund, was es braucht (winetricks-Pakete aus dem Profil, Wine Mono für .NET),
  damit der erste Start ohne „Setting up the game …“ losgeht. Mit einem echten Download nie geprüft. Ein Spiel
  mit Profil-Paketen oder .NET laden, warten bis es fertig ist, dann Play: kein Einrichtungs-Hinweis, und
  `winetricks.log` im Prefix nennt die Pakete schon vor dem Start.
- **Steam-Browser im Hintergrund beim Spielen** (`SteamPriority.swift`, PR #1): Das Skript läuft bei jedem
  Spielstart (`steam-priority.sh`), geprüft ist es nur mit nachgestellten Prozessen. Während eines Spiels mit
  `ps -axo pri,command | grep -i steamwebhelper` nachsehen, ob die Browser-Prozesse auf Priorität 4 stehen und
  nach dem Spiel zurückgehen.
- **TV-Modus an einem echten TV** (`GameDisplay.swift`, PR #6): Mit einem Monitor am MacBook bestätigt (Fenster
  wandert beim Anstecken, Windows-Spiel öffnet dort, Hauptbildschirm kommt danach zurück). Am TV noch offen: die
  Erkennung am Namen (`Candidate.isTV`, Liste der Marken) und das Vollbild des Launchers.
- **Hinweis „Spielt auf: …“** neben Play, wenn ein externer Bildschirm das Spiel bekommt, damit man weiß, wo es
  aufgeht. Gebaut am 3.11. auf `claude/small-fixes-1a4e06`, nur mit Tests geprüft: eine Zeile direkt unter Play
  (Spielseite und Bühne auf Home, nur bei installierten Spielen) „Spielt auf: LG TV SSCR2“, sobald es mehr als
  einen Ort gibt (ein gespiegelter Bildschirm zählt nicht extra). Genannt wird der Bildschirm mit Nightforges
  Fenster, also auch das MacBook, wenn der TV dran ist und das Fenster zurückgeschoben wurde
  (`GameDisplay.destination`). Aktualisiert beim An- und Abstecken und wenn das Fenster wandert, sonst nichts
  gemessen. Eine Zeile wie die anderen unter Play, kein eigener Fokus: Das Pad steht auf der Seite ohnehin auf
  Play, die Zeile direkt darunter. Live: MacBook mit TV/Monitor: Zeile mit dem Namen des TVs; Fenster aufs
  MacBook ziehen: Name des MacBooks; Kabel ab: Zeile weg; gespiegelt: keine Zeile.
- **Ziel fürs Sofa (28.10.):** MacBook anstecken, Controller einschalten, alles läuft, ohne Maus und Tastatur.
  - **Vollbild am Fernseher** (31.10., Branch `claude/tv-fullscreen-61ab1e`, `GameResolution.swift`): Overcooked 2
    (Epic, Unity) ging am gespiegelten TV als kleineres Fenster auf. Unity und Unreal merken sich die Auflösung des
    letzten Starts, und unter Wine wird Vollbild in einer anderen Größe als der des Bildschirms zum Fenster. Gebaut:
    Vor jedem Start eines Windows-Spiels (Steam, Epic, GOG über `launchDirect`) bekommt ein Spiel im Vollbild die
    Größe des Hauptbildschirms, wie Wine ihn zeigt (Punkte, mit Retina-Modus Pixel; gespiegelt der Master).
    Unity (Modus 0/1) über die Registry: `Screenmanager Resolution Width/Height` und „Use Native“ = 1, nur Werte, die
    das Spiel selbst angelegt hat, Schlüssel aus `<Spiel>_Data/app.info`, per regedit. Unreal (`FullscreenMode`
    0/1) in `GameUserSettings.ini` unter `AppData/Local/<Projekt>/Saved/Config/Windows*/` (bzw. `Documents/My Games`).
    Fenster-Modus bleibt, und solange das Spiel läuft, wird nichts angefasst. `GameDisplay` sieht einen Spiegel-Satz
    als einen Bildschirm (`newMain`, `Candidate.mirrors`) und stellt beim Spiegeln nichts um. Am Fernseher prüfen:
    - Overcooked 2 am gespiegelten TV: Vollbild? In `Logs/wine.log` steht vor dem Start
      `[nightforge] Full screen Overcooked2: 1512×945 → 1920×1080`.
    - Steht die Zeile da und es bleibt ein Fenster, merkt sich Overcooked 2 die Auflösung auch im eigenen,
      verschlüsselten Spielstand (`SettingsOptions`, `Meta_SaveFile.save`). Dann einmal im Spielmenü per Controller
      Vollbild bzw. 1920×1080 wählen und sehen, ob es beim nächsten Start bleibt.
    - Offene Frage: Der einzige Start war am 31.10. um 16:34 (laut `wine.log`), und die 1512×945 wurden beim Beenden
      um 16:35 geschrieben. War der TV da schon gespiegelt angeschlossen, kam das MacBook-Raster von Wine selbst.
      Dann sieht die laufende Wine-Sitzung (Steam im Hintergrund) den angesteckten TV nicht, und erst ein Neustart der
      Sitzung hilft. Prüfen: TV anstecken, ein Unity-Spiel mit „Use Native“ starten (20 Minutes Till Dawn) und
      danach in `user.reg` nachsehen, ob 1920×1080 drinsteht.
    - Ein Unreal-Spiel (Palworld) am TV, danach zurück am MacBook: wieder bildschirmfüllend 1512×982?
    - **Gespeicherte Auflösung in eigenem Format** (1.11., Profilfeld `resolution`, `GameResolution.savedFitted`):
      Ein Profil sagt, wo ein Spiel seine Auflösung speichert, entweder als Zeile mit Werten
      (`fields: {width, height, fullscreen}`, gezählt ab 0) oder in einer .ini (`section`, `keys`). Vor dem Start
      bekommt das Spiel die Größe des Spielbildschirms, aber nur bei Vollbild in einer Größe, die der Bildschirm
      nicht hat. Ein Fenster oder eine vorhandene Größe bleibt. Erster Eintrag: Mafia II (`mac.json` 50130, auch
      gog.1816059595), `AppData/Local/2K Games/Mafia II/Saves/videoconfig.cfg`, `0 0 1512 982 1 0 0 1`. Am TV prüfen:
      Mafia II nur am TV startet in 1920×1080, im Log `[nightforge] Full screen videoconfig.cfg: 1920×1080`.
    - **Frische Wine-Sitzung bei geänderten Bildschirmen** (1.11., `GameDisplay.wineSessionStale`): Wines Zwischenspeicher
      hatte im Spiegelbetrieb noch das MacBook als eigene Primär-Quelle (Altlast der Sitzung). Eine frische Sitzung
      sieht nur den DENON (winecx' `macdrv_get_adapters` überspringt Spiegel). Am TV prüfen: Der erste Start nach dem
      Anstecken zeigt kurz „Steam startet …“, danach läuft Overcooked 2 randlos in 1920×1080. Mafia II hat sich in der
      alten Sitzung 3024×1964 gemerkt (`videoconfig.cfg`): Prüfen, ob es nach der frischen Sitzung von selbst auf
      1920×1080 geht, sonst einmal in seinen Optionen wählen.
    - Spiegeln mit dem MacBook als Master: Spiele laufen in MacBook-Größe, der TV zeigt sie skaliert. Im Spiegelmodus
      wird auch der Launcher nicht von selbst Vollbild, weil `GameDisplay.place` nur beim Verschieben umschaltet.
  - **Zurück aus dem Spiel wie bei einer Konsole** (31.10., gleicher Branch, `GameBackdrop.swift`): Am TV sah man nach
    dem Spiel den Mac-Schreibtisch, bis Nightforge nach 4–7 s wiederkam. Nightforge blendet sich beim Spiel nicht mehr
    aus („Launcher ausblenden“ und „Offen lassen“ verhalten sich jetzt gleich). Hinter dem Spiel liegt eine ruhige
    Seite „<Spiel> läuft …“, unter allen normalen Fenstern und in jedem Schreibtisch-Space des Spielbildschirms. Sie
    kommt schon beim Übergeben an das Spiel. Das Spielende meldet der Prozess selbst (`DispatchSource`, kqueue); die
    Seite zeigt sofort „Zurück zu Nightforge …“, und eine Sekunde später ist Nightforge vorn (lief das Spiel unter
    einer Minute, nach 3 s, falls ein Launcher übergibt). A/Return tun bis dahin nichts. Der Hauptbildschirm bleibt
    nach dem Spiel der Spielbildschirm, solange Nightforges Fenster dort ist; zurück erst beim Verschieben des Fensters
    oder Beenden, also kein Umstellen der Bildschirme zwischen zwei Spielen. Am Fernseher prüfen:
    - Spiel beenden (Windows über Steam, Epic und GOG, ein Mac-Spiel): kein Schreibtisch, „Zurück zu Nightforge …“, dann
      „Willkommen zurück“, Controller steuert sofort. Wie lange dauert es bis Nightforge vorn ist?
    - Der Wechsel von der Seite in Nightforges Vollbild-Space ist eine kurze Space-Animation. Stört sie, wäre der
      nächste Schritt ein randloses Fenster über den ganzen TV statt macOS-Vollbild (`GameDisplay.place`), dann liegt
      Nightforge im selben Space wie das Spiel. Das ist ein größerer Umbau, ungetestet nicht angefangen.
    - Beim Start: Statt des Schreibtischs die Seite „<Spiel> läuft …“, bis das Spiel zeichnet?
    - Menüleiste/Dock: Ist der TV Hauptbildschirm, kann nach dem Spiel kurz das Dock über der Seite erscheinen.
    - Am MacBook allein: Nightforges Fenster liegt hinter dem Spiel, beim Beenden ist es sofort da, die Seite deckt nur
      den Schreibtisch ab. Ein Spiel im Fenstermodus hat die dunkle Seite drumherum statt des Schreibtischs.
    - GOG-Spiele (Mac über `launchGOGMac`, Windows über `launchDirect`): dasselbe beim Beenden.
  - **Vorhang beim Start und Ende** (1.11., Wunsch des Nutzers nach dem Valheim-Test: beim Start der Schreibtisch, am
    Ende kurz der Schreibtisch und Steams Fenster). Gebaut in `GameBackdrop.swift`:
    - Dieselbe Seite wird zum Vorhang über allem (Ebene knapp unter dem Overlay, alle Spaces, auch Vollbild-Spaces),
      als eigener Ladescreen: das Nightforge-N mit seiner blauen Lichtnaht (pulsiert sanft, nur die Naht, nicht bei
      „Bewegung reduzieren“), darunter Spielname und „Wird gestartet …“ bzw. „Zurück zu Nightforge …“, auf der Nacht
      der App mit dem Hintergrundbild des Spiels ganz schwach dahinter. Aufwendigere Animationen später.
    - Er kommt, sobald das Spiel an seinen Store geht, für Steam, Steam für Mac, Epic und GOG
      (`LibraryModel.raiseCurtain`). Er sinkt hinter das Spiel, sobald dessen App vorne ist und ein Fenster ab 640×360
      zeigt, eine Sekunde später (`GameProcesses.showsWindow`).
    - Eine Rückfrage von Steam, ein Fehler oder ein Start, der nicht klappt, nehmen ihn weg. Zeigt ein laufendes Spiel
      60 s lang nichts, fragt das Overlay „<Spiel> startet nicht?“: Weiter warten, Zu Nightforge, Spiel beenden.
    - Am Ende ist der Vorhang sofort da („Zurück zu Nightforge …“), auch schon bei „Spiel beenden“ im Overlay.
      Steam für Mac wird gleich ausgeblendet, danach kommt die Spielseite des Spiels.
    - Nachtest 1.11. (erweitert) und behoben: Beim Start sprang Nightforges Vollbildfenster aufs MacBook, weil das
      Umsetzen des Hauptbildschirms die Ursprünge verschiebt und das Fenster seine Koordinaten behält. Der TV wird
      jetzt Hauptbildschirm, bevor Nightforge dort ins Vollbild geht (`GameDisplay.place`). Nach jedem Umsetzen kommt
      das Fenster auf seinen Bildschirm zurück (`keepWindow`), notfalls aus dem Vollbild und wieder hinein. Vorhang und
      Overlay liegen auf dem Spielbildschirm (`GameDisplay.gameScreen`), nicht beim Fenster. Der Titel wanderte, weil
      das Pulsieren das erste Layout mitanimierte; jetzt ist nur die Naht animiert. Der Vorhang hatte unten einen
      Streifen (`NSHostingView` passte die Fenstergröße an den Inhalt an); jetzt `sizingOptions = []`.
    - Nachtest 1.11. ~03:15 und behoben:
      - **Falsche App vorne:** Seit macOS 14 kann nur die App vorne die Front weitergeben. Fragt eine App von hinten,
        wird das ignoriert, und macOS gibt die Front der nächsten App im Stapel, hier der Claude-App. Unity baut sein
        Fenster für Vollbild neu auf und verliert dabei die Front. Jetzt sinkt der Vorhang erst, wenn das Spiel eine
        Sekunde vorne ist (`LibraryModel.curtainStep`). Ist ein anderes vorne, holt sich Nightforge (unter dem
        Vorhang) die Front und gibt sie an das Programm des Spiels mit Fenster weiter (`handFocus`). Danach achtet es
        8 s darauf und hebt den Vorhang wieder, wenn eine andere App dem Spiel die Front nimmt. „Zum Spiel wechseln“
        geht denselben Weg statt über `activate(options:)`.
      - **Flackern beim Beenden:** Bisher ging der Vorhang hoch, das Overlay-Panel blieb bis zu 5 s mit „Wird
        beendet …“ darüber. Nach dem Spielende senkte `playing()` den Vorhang, sobald ein Prozess aus dem Spielordner
        nachhing oder neu auftauchte; man sah Nightforge, dann ging er wieder hoch. Das Ausblenden lief nach 0,9 s
        auf Zeit, auch wenn der Space-Wechsel noch lief. Jetzt bei „Spiel beenden“: Vorhang hoch und festgehalten,
        Panel sofort weg, dann das Ende. Der Vorhang kommt nach jedem Space-Wechsel wieder nach vorne und geht erst,
        wenn Nightforges Fenster auf dem gezeigten Space vorne ist (`GameBackdrop.hide(once:)`). Hängt er doch, geht
        er nach 20 s.
    - Nachtest mit 9319ca3 und behoben:
      - Mafia II öffnete beim ersten Start hinten. Sein Fenster lag in einem anderen Space, und die Fenstersuche sah
        nur den gezeigten. Jetzt reicht ein Fenster in irgendeinem Space für die Übergabe; gesenkt wird erst, wenn es
        vorne auf dem gezeigten Space ist.
      - „Willkommen zurück“ blitzte zwischen zwei Vorhängen auf. Es kommt jetzt erst, wenn der Vorhang weg ist.
        Während des Space-Wechsels wird der Vorhang laufend nach vorne geholt.
      - Nach 3 s zeigt der Vorhang eine ruhige Zeile, was passiert: den Start-Hinweis („Neuer Start mit WineD3D …“,
        Shader beim ersten Start) bzw. „Warte auf das erste Bild …“.
    - Nachtest mit 645cca8 (Testbuild f03398f, Deckel offen, erweitert, TV Hauptbildschirm) und behoben:
      - „Zu Nightforge“ im Overlay und der Weg aus dem Spiel brachten die Claude-App nach vorn, das Spiel blieb
        dahinter. Nightforge bat bisher nur höflich um die Front (Launch Services), und das verliert gegen jede App mit
        einem Fenster auf dem gezeigten Space. Jetzt holt es sich die Front ausdrücklich (`NSApp.comeToFront`, also
        `activate(ignoringOtherApps: true)`, laut SDK „activates regardless“), dazu Launch Services für den
        Space-Wechsel. Das Overlay-Panel geht erst danach weg. Das Spiel bekommt beim Weiterspielen alle Fenster nach
        vorn (`.activateAllWindows`).
      - Sonic Mania (Epic) lief im Fenster: Das Spiel schreibt beim ersten Start `windowed=y` (848×480). Neues Profil
        `epic.45e7cf3c49054f2fb20b673d9b0ae69e` mit `windowed=n` in `Sega/SonicMania/Settings.ini`, vor jedem Start.
      - Vorhang-Flackern bei Sonic: Ursache nicht belegt, kein EOS-Overlay im Prefix. Ein anderes Windows-Programm
        vorne (Launcher, Overlay, Dialog, nicht Steam) zählt jetzt als Seite des Spiels. Ging der Vorhang einmal wieder
        hoch, sinkt er erst nach 2,5 s statt 1 s Front. Jedes erneute Hochgehen steht in `wine.log`
        („Curtain up again for … in front“), so zeigt der nächste Test, wer die Front nahm.
      - „Spiel beenden“ im Overlay galt bei Sonic als Fehlstart. Jetzt merkt sich LaunchHealth das Beenden durch den
        Spieler (`playerQuit`): Der Startablauf, Steams Log beim nächsten Start (`review`) und der Rückfall von der
        Mac- auf die Windows-Version lernen daraus nichts, egal nach wie vielen Sekunden und mit welchem Exit-Code.
    - Test am Monitor (ASUS MG278, 2560×1440, Deckel zu, Testbuild baff1f5) und behoben:
      - Einmal Fenster, nach erneutem Anstecken Vollbild: Nightforge macht einen Monitor nie selbst zum Vollbild.
        Wahrscheinlich griffen zwei Umschaltungen ineinander (`place` und `leaveFullScreenOffTV` bei derselben
        Bildschirm-Meldung; die zweite sah das Fenster noch auf dem Weg hinaus und schaltete wieder hinein). Jetzt
        läuft jedes Umschalten über `setFullScreen`, das eine laufende Umschaltung abwartet.
      - Entscheidung des Nutzers: Ein Monitor kommt beim ersten Mal ins Fenster. Danach gilt pro Bildschirm, wie der
        Spieler es dort zuletzt hatte (grüner Knopf, ⌃⌘F; `TVSettings.fullScreen`, gleiche Ablage wie der Ton). Ein
        TV startet im Vollbild, solange nichts anderes gemerkt ist.
      - Mafia II im Fenster oben links: `videoconfig.cfg` stand noch auf 1920×1080 vom TV. Das Profilfeld passte nur
        Größen an, die der Bildschirm nicht hat. Wine stellte den Modus auf 1920×1080 um (4 Bildschirmwechsel unter
        dem Vorhang in `wine.log`) und gab ihn zurück, als das Spiel die Front verlor. Jetzt bekommt ein Spiel im
        Vollbild immer die Größe des Bildschirms, auf dem es startet. Ein Fenster bleibt ein Fenster.
      - Warum die Claude-App dabei vorne stand, ist offen; ein erneutes Hochgehen des Vorhangs steht nicht im Log.
        `handFocus` aktiviert Nightforge jetzt ohne Launch Services, dessen Aktivierung nach der Übergabe kommen
        und dem Spiel die Front nehmen konnte.
    - Am Fernseher prüfen: Valheim (Mac) und Overcooked 2 (Windows) starten und beenden, ohne dass der Schreibtisch
      oder Steams Fenster zu sehen ist. Kommt das Spiel nach dem Vorhang ohne schwarzes Bild? Ein Spiel mit Steam-Frage
      (EULA): Der Vorhang geht weg, die Frage ist zu sehen.
  - **Ton aus dem Fernseher** (31.10., gleicher Branch, `GameAudio.swift`): Beim Live-Test blieb der Ton auf den
    MacBook-Lautsprechern, obwohl ein DENON-AVR per HDMI dran war (macOS merkt sich die Ausgabe pro Gerät). Gebaut:
    Zeigt ein Fernseher Nightforge (Fenster auf einem TV, ein AV-Receiver zählt dazu, oder ein Spiegel-Satz mit einem
    externen Bildschirm), geht die Standardausgabe auf dessen HDMI- bzw. DisplayPort-Gerät. Bei mehreren nimmt
    Nightforge das gleichnamige, im Zweifel keins. Umgeschaltet wird nur von den eingebauten Lautsprechern weg, nie von
    Kopfhörern, AirPods, Bluetooth oder USB. Dazu kommt ein kurzer Hinweis „Ton kommt jetzt aus …“. Zurück auf die
    Lautsprecher geht es, wenn Nightforge den TV verlässt und der Ton noch dort ist, wo Nightforge ihn hingelegt hat.
    Wählt der Spieler am TV selbst eine andere Ausgabe, bleibt die, bis der TV weg ist. Wine (winecoreaudio) liest die
    Standardausgabe nur beim Öffnen und hört nicht auf Wechsel: Der Wechsel muss vor dem Spiel liegen, und
    `GameDisplay.enterGame` prüft es vor jedem Start noch einmal. Am Fernseher prüfen:
    - TV mit DENON-AVR anstecken (gespiegelt und erweitert): Ton kommt aus dem Receiver, Hinweis erscheint. Kommt das
      HDMI-Gerät erst Sekunden nach dem Bild, schaltet der Listener auf die Geräteliste nach.
    - Ein Windows-Spiel: Ton da, auch Dialoge? Wine nimmt das bevorzugte Kanal-Layout des Geräts (Audio-MIDI-Setup ›
      „Lautsprecher konfigurieren“), sonst die 8 Kanäle als 7.1. Fehlt etwas, dort „Stereo“ einstellen.
    - Fenster zurück aufs MacBook bzw. TV abziehen: Ton wieder aus den MacBook-Lautsprechern.
    - Am TV in den Systemeinstellungen auf die Lautsprecher stellen: Nightforge schaltet nicht wieder um.
    - Befund 1.11.: Nightforge schaltete doch wieder um, sobald man zu ihm zurückkam. Jeder Fensterwechsel (Spaces,
      Vollbild) galt als „TV verlassen“ und vergaß die Wahl. Jetzt schaltet Nightforge nur zu zwei Anlässen um:
      wenn ein TV angesteckt wird (Bild oder HDMI-Ton kommt dazu) und wenn ein Spiel auf dem TV startet, beide Male
      nur von den eingebauten Lautsprechern aus (`GameAudio.Moment`). Die eigene Wahl gilt bis zum nächsten
      Anstecken. Zurück geht es nur, wenn das Fenster wirklich auf einem Nicht-TV landet oder der TV weg ist.
    - Befund 1.11. mittags: Der Nutzer stellte im Ton-Menü auf die Lautsprecher, der Ton landete wieder am DENON.
      Gespeichert war der Zustand (UserDefaults), aber die Wahl sah Nightforge erst beim nächsten Anlass. Kam der TV
      vor Nightforges Start, war der Zustand „nicht umgeschaltet“, und der Spielstart schaltete zurück. Jetzt hört
      Nightforge auf die Standardausgabe: Was der Spieler wählt, während ein TV da ist, bleibt bis zum nächsten
      Anstecken. Das eigene Umschalten zählt nicht. Als angesteckt gilt nur ein neuer externer Bildschirm oder
      HDMI-Ausgang, nicht der eingebaute beim Aufklappen und nicht einer, der nach unter 30 s wiederkommt.
      Wechselt die Ausgabe während eines Windows-Spiels, sagt das Overlay „Das Spiel spielt seinen Ton bis zum
      nächsten Start über …“: winecoreaudio bleibt beim Gerät, das es beim Start geöffnet hat.
    - Befund 1.11. nachmittags: HDMI ab und wieder an, auf die Lautsprecher gestellt, Mafia II gestartet: wieder
      DENON. Wahrscheinlicher Weg: Beim Umstellen der Bildschirme zum Spielstart verschwand der HDMI-Ton kurz, kam
      wieder und galt als angesteckt; das löschte die Wahl. Seither zählt das nicht mehr (30 s). Dazu die Idee des
      Nutzers: Nightforge merkt sich die Tonwahl pro TV (`TVSettings`, UserDefaults `tvSettings`, Schlüssel die
      UUID des Bildschirms, sonst sein Name). Ein neuer TV bekommt seinen Ton; einer, bei dem der Spieler die
      Lautsprecher gewählt hat, behält sie, auch nach Abstecken, Neustart oder Umstellung; wählt er wieder den
      Receiver, gilt das. Was macOS in den 3 s nach einem Anstecken selbst umstellt, zählt nicht als Wahl.
      Für das Vorhang-Flackern nach dem Wiederanstecken stehen jetzt in `wine.log` die Bildschirmwechsel unter dem
      Vorhang und jede Umstellung des Hauptbildschirms.
    - Befund 1.11. mit Video (Mafia II am ASUS, Spiel beenden): Für etwa ein Bild Nightforges Startseite vor dem
      Vorhang, dann wieder Vorhang, dann die Spielseite. Mit 15 Bildern pro Sekunde sieht man das Gleiten eines
      Space-Wechsels: Der Vorhang glitt mit dem Space des Spiels hinaus, Nightforges Vollbild-Space mit der alten
      Seite herein. Die Ebene war es nicht (der Vorhang lag schon auf `screenSaver − 1`). Ein normales Fenster darf
      nicht in die Vollbild-Spaces anderer Apps. Jetzt ist der Vorhang ein nicht aktivierendes Panel mit
      `.canJoinAllApplications`, das nie Key wird. Auf dem Rückweg ist die Seite fertig (300 ms), bevor Nightforge
      nach vorne kommt, und der Vorhang geht erst, wenn das Fenster auf genau dieser Seite steht
      (`mayUncover`, nach 3 s ohnehin). Live-Test 1.11. abends (Overcooked 2, MacBook, zwei Videos): Der Vorhang
      gleitet trotzdem mit, sobald zwischen Nightforges Vollbild-Space und dem Schreibtisch-Space des Spiels
      gewechselt wird; dabei ist Nightforges Seite zu sehen. `.canJoinAllApplications` und `.stationary` halten ihn
      nicht. Ursache ist der eigene Vollbild-Space von Nightforge: Das Spiel liegt in einem anderen Space (dem
      Schreibtisch oder einem eigenen), also gleitet jede Übergabe. Vorschlag: Nightforges Vollbild ohne
      eigenen Space (randloses Fenster über den ganzen Bildschirm, Menüleiste und Dock per presentationOptions aus,
      solange Nightforge vorne ist), dann liegen Nightforge, Vorhang und Spiel im selben Space. `CaptureDisplaysFor
      Fullscreen` (winecx kennt es) löst das nicht: Die Aktivierung wechselt den Space trotzdem, und die Abschirmung
      läge über Overlay und Vorhang. Die 10-s-Grenze aus e6aa24e ist wieder weg: Sie deckte Nightforges Seite auf,
      wenn das Fenster des Spiels in einem anderen Space lag. In `wine.log` stehen jetzt, wer unter dem Vorhang nach
      vorne kommt, jeder Space-Wechsel unter ihm und beim Senken die Front und die Fenstergröße des Spiels.
      Overlay „Zu Nightforge“ ohne Wirkung: Das Spiel war dabei noch angehalten (SIGSTOP); es läuft jetzt zuerst
      weiter, bleibt die Front trotzdem beim Spiel, steht es in `wine.log`.
      Entscheidung des Nutzers 1.11.: Vollbild ohne eigenen Space (`FullScreen.swift`). Das Fenster liegt über dem
      ganzen Bildschirm, Menüleiste und Dock sind per presentationOptions automatisch ausgeblendet, solange
      Nightforge vorne ist (sie kommen mit der Maus am Rand). Der grüne Knopf (umgeleitet), ⌃⌘F (Darstellung ›
      Vollbild, macOS' eigener Eintrag ist aus) und Esc ohne Zurück schalten es. Das Merken pro Bildschirm bleibt.
      Ein Bildschirmwechsel setzt das Fenster auf die neue Größe; beim Beenden geht es ins Fenster zurück. Live zu
      prüfen: kein Gleiten bei Start und Ende eines Windows-Spiels, ⌘-Tab weg und zurück (Menüleiste und Dock
      wieder aus), Anstecken/Abstecken/Deckel, die Menüleiste am oberen Rand, der Titelbereich ohne Knöpfe.
      Mauszeiger im Spiel: Nur die App vorne kann ihn ausblenden, aber `setHiddenUntilMouseMoves` hält über den
      Wechsel hinaus (Beobachtung des Nutzers). Nightforge ruft es jetzt auf, solange es oder das Overlay noch
      vorne ist (beim Übergeben ans Spiel, beim Schließen des Overlays), wenn zuletzt das Pad benutzt wurde
      (`PadRules.padUsedLast`: in der letzten Minute, Maus seither nicht bewegt). Mitten im Spiel ginge es nur
      über eine private Schnittstelle (CGS „SetsCursorInBackground“) oder indem man die Maus verschiebt, was das
      Spiel als Mausbewegung sieht.
      Live-Test 794b3e4 (1.11. 20:06, MacBook 14", Overcooked 2): kein Gleiten mehr, rein wie raus; Tippzeile da;
      Zeiger in Nightforge weg. Drei Fehler, alle zuerst mit eigenen AppKit-Proben auf dem MacBook nachgestellt:
      1) Vollbild mit Menüleiste, Fenster erst darunter, runde Ecken: Ein Fenster mit Titelleiste drückt macOS
         auf 1512×950 unter den Notch-Streifen, und `.autoHideMenuBar` blendet die Leiste hier nicht aus, weder
         ohne noch nach einem Zeiger-Warp (`menuBarVisible()` sagt trotzdem nein). Jetzt: im Vollbild ohne
         `.titled` (randlos, keine Ecken, ganzer Bildschirm), Menüleiste und Dock per `.hideMenuBar/.hideDock`
         aus. Die Leiste kommt, wenn der Zeiger oben anstößt (`FullScreen.menuBarShown`, dann nur
         `.autoHideDock`), und geht, wenn er sie verlässt und kein Menü offen ist. Der Inhalt bleibt unter der
         Notch (`additionalSafeAreaInsets`), daneben die Nacht der Seite. SwiftUIs Fensterklasse lässt sich
         randlos nicht Key machen; ihre `canBecomeKey/Main`-Antwort ist für Nightforges Fenster erweitert
         (eine eigene Unterklasse per `object_setClass` brachte SwiftUIs KVO zum Absturz). Nach dem Zurück sind
         die Fensterknöpfe neue, der grüne wird wieder umgeleitet.
      2) „Zurück zu Nightforge“ ohne Wirkung: Solange das Overlay-Panel die Tasten hat, meldet `NSApp.isActive`
         ja, obwohl das Spiel vorne ist (Probe: lsappinfo und NSWorkspace sagen „Spiel“). `comeForward()` stieg
         deshalb aus, Nightforge hat nie gefragt. Jetzt `NSApp.isFrontmost`; `leaveGame` holt Nightforges Fenster
         vor und bittet um die Front. Behält das Spiel sie 0,5 s, wird es ausgeblendet (`hide`), und macOS gibt
         die Front der App davor; landet sie bei einer dritten, kommt das Spiel wieder. Das Overlay bleibt bis
         dahin stehen. „Zum Spiel wechseln“ blendet es wieder ein (`handFocus`). Probe: Ausblenden + Einblenden +
         Übergabe zurück klappt; ausgeblendet gibt macOS die Front der App, die vor dem Spiel vorne war.
      3) Zeiger im Ladebildschirm und im Spiel: Probe mit Bildschirmfoto samt Zeiger, Maus ruhig. Er geht nur
         weg, wenn ein Nightforge-Panel die Tasten hat, unter dem Zeiger liegt, Mausereignisse annimmt und ~50 ms
         Zeit hat; dann bleibt er über dem Spiel weg. Ein 1-pt-Panel, ein Panel, durch das die Maus fällt (wie
         der Vorhang), ohne Tasten oder ohne Warten: Er blieb. Jetzt `InputRouter.hidePointerOverGame` (fast
         durchsichtiges Panel über dem Bildschirm des Zeigers, 50 ms Tasten), unter dem Vorhang, sobald das Spiel
         1 s vorne ist, je Mal, dass es nach vorne kommt (vor dem Senken). Beim Hochgehen ist Nightforge noch
         vorne und blendet direkt aus.
      Live zu prüfen: Vollbild-Bild (keine Leiste, keine Ecken, an der Notch nur ein Streifen Nacht), Leiste bei
      Maus oben und wieder weg, ⌘-Tab zurück, Esc/⌃⌘F/Menü, Tasten und Suchfeld im Vollbild; „Zurück zu
      Nightforge“ (zeigt Nightforge, „Zum Spiel wechseln“ bringt das Spiel samt Bild zurück; was `wine.log` dazu
      sagt); Zeiger im Ladebildschirm und im Spiel weg, das Spiel ohne Stocken durch die 50 ms.
      Live-Test 3463b89 (1.11. 21:28): Vollbild, ⌘F, „Zurück zu Nightforge“ (ohne Ausblenden) und der Zeiger beim
      Start bestätigt. Der Zeiger kam noch zurück nach „Zum Spiel wechseln“ und auf dem Rückweg (Overlay ›
      Beenden, ebenso jedes normale Spielende: derselbe Vorhang und `comeBack`) bis in Nightforge. Jedes Wechseln
      der App vorne bringt ihn zurück. Jetzt `InputRouter.hidePointerSoon` (300 ms danach, über Nightforge direkt,
      über einer anderen App mit dem Panel): nach `handFocus` und `bringToFront` ohne Vorhang, bei jeder App,
      die unter dem Rückweg-Vorhang nach vorne kommt, wenn der Vorhang geht, und nach „Zurück zu Nightforge“.
      Live-Test Wukong-Benchmark (1.11. 21:42–22:05, D3DMetal): 1) Unreals Treiber-Warnung (eigenes Fenster des
      Spiels, ~380×330, Ja/Nein) lag unter dem Vorhang. Sie zählte nicht als Fenster des Spiels (ab 640×360), also
      bekam das Spiel nie die Front. Jetzt `GameProcesses.question`: ein normales Fenster des Spiels auf dem
      gezeigten Space, ab 200×100 und kleiner als ein Bild. Das Spiel bekommt die Front, der Vorhang geht
      direkt darunter (`GameBackdrop.makeWay`, normale Fensterebene, fängt Klicks daneben ab), der Zeiger kommt
      zurück, die Statuszeile sagt „Das Spiel fragt etwas – antworte mit Maus oder Trackpad.“, keine
      „startet nicht?“-Frage darüber. Beantwortet und noch kein Bild: Vorhang wieder über alles. Probe (Stand-ins):
      Frage gefunden, auf dem Vorhang sichtbar, Spiel vorne, Zeiger da; danach deckt der Vorhang wieder alles.
      Den Titel kann Nightforge ohne Bildschirmaufnahme nicht lesen, ein Splash ohne Titel gilt also auch als
      Frage (dann steht er auf dem Vorhang, mit Zeiger). Solange die Frage steht, sind Menüleiste und Dock des
      Spiels über dem Vorhang zu sehen. 2) „startet nicht?“ nahm keine Pad-Tasten: Im Code kennt InputRouter die
      Frage (`reach` = .overlay, A geht an das Panel, Steuerkreuz an PadFocus darin), D3DMetal und winecx binden
      GameController nicht ein. Ursache offen; `wine.log` sagt jetzt, wer beim Öffnen des Overlays vorne ist und
      ob das Pad Nightforge danach erreicht („Overlay: the pad reaches Nightforge“).
      Live-Test 2770d2e (22:51): Pad im Overlay geht. Die Warnung kam wieder nicht auf den Vorhang, ohne eine
      Zeile des Vorhangs dazu. Nach „Zu Nightforge“ lag sie über Nightforges Seite, obwohl Nightforge vorne war.
      Das kann nur ein Fenster auf höherer Ebene: Wine hebt topmost-Fenster auf die Floating-Ebene (Layer 3), und
      `question` nahm nur Layer 0. Jetzt Layer 0 bis Modal-Panel (8); Menüs (101) nicht. Offen bleibt, warum
      unter dem Vorhang nicht einmal „In front under the curtain: Nightforge Game“ stand. Dafür schreibt der
      Wächter jetzt seinen Beginn, jedes Ende mit Grund und bei jeder Änderung eine Zeile „Curtain look at …“
      (Prozesse, wer vorne ist mit PID und ob das Spiel, die Fenster des Spiels mit Größe und Layer, Bild,
      asks, Vorhang). „In front under the curtain“ nennt die PID, weil Steams Wine und das Spiel beide
      „Nightforge Game“ heißen.
      Nach 0.3.0 (Entscheidung des Nutzers 1.11. abends: „kleine Anzeigefehler in weiteren Releases“), gebaut am
      2.11. auf `claude/display-polish-03x-1a4e06`, nur mit Tests geprüft, live zu prüfen:
      - **Zeiger** (272061a): `PadRules.padUsedLast` galt nur 60 s nach dem letzten Pad-Druck und nur, solange
        der Zeiger an derselben Stelle stand. Ein längerer Start, ein TV als neuer Hauptbildschirm (verschiebt
        alle Koordinaten) oder Wine, das den Zeiger setzt, machten es falsch, und nichts versteckte ihn, bis das
        Overlay einmal offen war. Jetzt zählt die Hardware: das Pad wurde nach der letzten echten Bewegung,
        dem letzten Klick oder Scrollen von Maus/Trackpad benutzt (`CGEventSource`, HID-Zustand), ohne
        Zeitgrenze. Unter dem Start-Vorhang wird der Zeiger außerdem gleich versteckt, wenn eine andere App als
        das Spiel nach vorne kommt (Steam, Nightforge bei der Übergabe), beim Spiel wie bisher nach 1 s vorne.
        Live: Overcooked 2 mit dem Pad starten (Maus nicht anfassen), auch einen Start über eine Minute (Steam
        frisch, Shader): kein Zeiger auf dem Vorhang (höchstens kurz beim Wechsel der App) und keiner im Spiel,
        ohne das Overlay zu öffnen. Am TV dasselbe. Maus bewegen: Zeiger kommt.
      - **Steam-Frage beim Start** (c43d69e; Wukong 22:51, console_log „waiting for user response to
        ShowInterstitials“): Der Vorhang-Wächter endete, sobald Steam fragte, und niemand hob den Vorhang wieder.
        Jetzt geht der Vorhang für die Frage weg und kommt wieder, sobald sie beantwortet ist und der Start
        weiterläuft (`LibraryModel.steamTurn`, auch für Steams Anmeldung nach einem Neustart); damit sieht der
        Wächter auch danach die Fenster des Spiels (Treiber-Warnung). Steams Fenster wird nach der Antwort
        ausgeblendet wie mit ⌘H (`SteamWindow.hide`, nichts wird beendet), ebenso beim Spielende, falls es noch
        offen ist; vor dem nächsten Zeigen wieder eingeblendet (`SteamWindow.reveal`; winemac blendet die App
        ohnehin ein, sobald Steam ein Fenster zeigt). Live: ein Spiel mit Steam-Frage (Wukong-Benchmark, sonst
        eines mit EULA beim ersten Start): Frage sichtbar, nach der Antwort Vorhang wieder da, in `wine.log`
        „Curtain away for …: Steam asks something“ und „Curtain up again for …: Steam's question is answered“,
        danach weiter „Curtain look at …“. Die Treiber-Warnung liegt über dem Vorhang („Curtain under a window
        … asks something“). Nach dem Spielende kein Steam-Fenster vor dem Vorhang. Bei der nächsten Steam-Frage
        (oder Play, während Steam fragt) kommt Steams Fenster wieder.
      - **Flackern beim Beenden** (e57bc63; Mafia II aus dem eigenen Menü beendet, 2.11.: kurz Nightforge,
        dann Vorhang): Das Fenster des Spiels geht vor seinem Prozess, und winemac gibt die Front dabei nicht ab
        (es deaktiviert eine App ohne Fenster nie). Zu sehen war das Fenster direkt dahinter, Nightforges, bis
        der Prozess weg war und der Vorhang kam; in `wine.log` fehlte zu diesem Ende „In front under the
        curtain“. Jetzt liegt die Seite hinter dem Spiel direkt über Nightforges Fenster, solange eine andere App
        vorne ist (`GameBackdrop.arrange`). Kommt Nightforge nach vorne und das Spiel zeigt noch sein Fenster
        (⌘-Tab, „Zu Nightforge“), geht sie sofort unter Nightforges Fenster; ohne Fenster des Spiels (macOS gibt
        Nightforge die Front, weil das Spiel endet) bleibt sie, bis der Vorhang des Endes kommt, höchstens 3 s.
        Live: Mafia II und Overcooked 2 aus dem Spielmenü beenden: Seite → „Zurück zu Nightforge …“ →
        Nightforge, kein Bild von Nightforge dazwischen (Video mit 30+ fps hilft). Während eines Spiels ⌘-Tab zu
        Nightforge: Nightforge sofort zu sehen, nicht die Seite; zurück ins Spiel per „Zum Spiel wechseln“.
        Ein Spiel im Fenster: drumherum die Seite statt Nightforge.
      - **Ein Vorhang über alle Wege eines Starts** (5d07e59; Control über Epic, 2.11. ~21:00, stürzt auf jedem
        Weg sofort ab; Nutzer: „Ladescreen, Nightforge, hin- und hergespringe – das ist kein sauberer
        Ladescreen“): Zwischen zwei Wegen galt das Ende wie jedes Spielende (`watchForGameEnd`: „Zurück zu
        Nightforge …“, Nightforge nach vorn), der Wächter nahm den Vorhang weg, der nächste Weg hob ihn neu.
        Jetzt bleibt der Vorhang, solange der Start seine ersten Sekunden beurteilt (`judging`, vom Start des
        Spiels bis zum Urteil von `survivesFirstSeconds`) und das Spiel ohne Bild endet. Ein weiterer Weg hebt
        ihn sofort wieder, über alles, was er vorher braucht (Engine, Laufzeiten, Steam-Neustart). Folgt keiner
        mehr („nicht gestartet“, ein Ende, das als das des Spielers gilt, ein Fehler), kommt Nightforge wie nach
        jedem Spiel zurück, auf die Spielseite (`finishJudging`). „Spiel beenden“ im Overlay und ein Ende nach
        einem Bild bleiben normale Enden. Live: Control starten (Pad, Maus ruhig): durchgehend der Vorhang, die
        Zeile wechselt auf „Neuer Start mit …“, kein Nightforge dazwischen; am Ende „Zurück zu Nightforge …“ und
        die Spielseite mit „Control ist nicht gestartet“. In `wine.log` je Weg „Curtain watch for Control ends:
        its processes are gone, the start decides what's next“, kein „the game ended“. Gegenprobe: ein Spiel,
        das läuft, nach 10 s über das Overlay beenden: sofort „Zurück zu Nightforge …“ wie bisher. Zwischen
        Absturz und nächstem Weg vergehen wie bisher etwa 10–20 s (`bringToFront`, `survivesFirstSeconds`).
      - **Spiel, das sein Launcher mit bloßem Namen startet** (37599f2; Control über Epic, 2.11. 21:21, D3DMetal):
        legendary startet `Control.exe` (Launcher, 90 KB), der `Control_DX11.exe -AUTH_LOGIN=… -epicapp=Calluna`
        startet, ohne Ordner in der Befehlszeile. Wine startet jedes Programm mit launchd als Elternprozess, also
        fand Nightforge es auch nicht unter dem Launcher. Mit dem Ende des Launchers galt das Spiel als beendet:
        Vorhang weg, nichts holte das Spiel nach vorn, L3+R3 ging nicht, und das Beenden-Skript hätte die
        Wine-Sitzung unter ihm beendet. Jetzt gehört ein Windows-Programm auch dann zum Spiel, wenn es aus dessen
        Ordner läuft (Arbeitsordner, den Wine als Unix-Arbeitsordner setzt; nicht Windows' oder Steams eigene
        Programme; `GameProcesses.runsFrom`). Eine Regel für alle Stellen: laufende Spiele (Spielzeit, Spielende,
        Play, Overlay), Vorhang und Overlay, `Engine.windowsGameRunning`, `GameResolution`, die Skripte
        `steam-shutdown` und `steam-priority` (per `lsof`). Live: Control (Optionen › D3DMetal) starten: Vorhang
        bis zum Bild, das Spiel kommt nach vorn, L3+R3 öffnet das Overlay, „Spiel beenden“ beendet es, danach
        „Zurück zu Nightforge …“ und die Spielzeit steigt. In `wine.log` kein „Curtain watch for Control ends:
        the game ended“, solange es läuft; „Curtain look at Control“ nennt 1–2 Prozesse.
      - **Pad bei „startet nicht?“** (84b4dca): Ursache weiter offen. Gefunden und behoben: Das Overlay setzte
        die Markierung, indem es die Knöpfe auf dem Bildschirm suchte, eine Runde nach dem Öffnen. Beim ersten
        Öffnen (oft „startet nicht?“) waren sie noch nicht angelegt, nichts war markiert, und das erste A zeigte
        nur, wo man ist. Jetzt sitzt die Markierung per ID auf der sicheren Antwort (`GameOverlay.defaultButton`).
        Neu in `wine.log`: jede Wahl, die beim Overlay ankommt („Overlay: resume on notStarting, … in front“, mit
        „the panel without the keys“, wenn das Panel die Tasten verloren hat) und „Overlay: A with no button
        highlighted“. Live: ein Spiel, das über eine Minute kein Bild zeigt (oder ein Start mit langer
        Shader-Vorbereitung), bei „startet nicht?“ A, B und Steuerkreuz drücken. Geht es nicht: die Zeilen ab
        „Overlay up (notStarting)“ zeigen, ob die Tasten Nightforge erreichen („the pad reaches Nightforge“) und
        bis zum Overlay kommen.
      - **Abfrage von macOS unter dem Vorhang** (Zweig `claude/system-prompt-curtain-1a4e06` von 29e458a, 3.11.;
        Spieletest in der Nacht: Tomb Raider, Mac-Fassung auf dem Stick): macOS fragte nach dem Zugriff auf den
        Wechseldatenträger, das Fenster lag unter dem Vorhang („in front UserNotificationCenter …, asks no“), und
        zweimal kam „startet nicht?“. tccd zeigt seine Abfragen über CFUserNotification, die
        UserNotificationCenter zeichnet, neuere über AuthorizationPromptService; dazu Gatekeeper
        (CoreServicesUIAgent), Bedienungshilfen (universalAccessAuthWarn), Ortung (CoreLocationAgent), Passwort
        und Touch ID (SecurityAgent, coreautha). Zeigt eines dieser Systemprogramme (nach Pfad unter /System)
        ein Fenster auf dem sichtbaren Space, macht der Vorhang Platz wie bei einer Frage des Spiels (darunter,
        über allem anderen), egal wo der Start gerade ist, sagt „macOS fragt um Erlaubnis – antworte mit Maus oder
        Trackpad.“, schließt ein offenes „startet nicht?“ und lässt es nicht kommen, solange gefragt wird. Danach
        Vorhang wieder über allem, bis das Bild kommt. Ist der Vorhang schon unten, bleibt er unten (vorher hob
        ihn die Abfrage als „andere App vorne“ über sie). Der Zeiger wird dabei weder versteckt noch geholt (das
        Panel dafür nimmt die Tasten, auch einem Passwortfeld). Nichts wird bestätigt, keine Einstellung
        geändert. Live: ein Spiel, für das macOS noch fragt (Tomb Raider vom Stick, falls die Erlaubnis noch
        nicht erteilt ist; sonst ein Mac-Spiel auf einem anderen Wechseldatenträger): Abfrage über dem Vorhang,
        die Zeile darunter, kein „startet nicht?“ auch nach über einer Minute; nach der Antwort Vorhang wieder,
        dann das Spiel. In `wine.log` „Curtain under a question of macOS's for …: UserNotificationCenter in
        front“ und „Curtain up again for …: macOS's question is answered“. Nicht live geprüft: auf welcher Ebene
        die Abfrage liegt (der Vorhang geht auf normale Ebene direkt unter sie, das reicht für jede). Nach dem
        Review (M8, 3.11.): höchstens 3 Minuten (`LibraryModel.macOSTurn`, `macOSPatience`). Danach geht der
        Vorhang wieder über alles, `wine.log` meldet „Curtain stops waiting for macOS's question for … after 180 s:
        the start goes on“, und der Start läuft weiter wie ohne Frage, „startet nicht?“ eingeschlossen. Eine
        hängende oder von einem anderen Fenster verdeckte Abfrage hält den Start so nicht mehr fest. Ist der
        Vorhang schon unten, kommt er nach der Antwort nicht über das Spiel.
        Live-Befund 3.11. (Staging 51662a5): Tomb Raiders Abfrage (UserNotificationCenter, 297×208, Ebene 8) blieb
        nach dem Spieletest offen stehen, und jeder spätere Start meldete „Curtain under a question of macOS's
        for …: Nightforge in front“ und schaute nicht mehr nach dem Spiel: ABZU lief mit 57/41 FPS und zählte
        trotzdem als „hängt ohne Bild“, ebenso The Forest (GameTests/2026-11-03-0735). Behoben: Unter einer
        Abfrage schaut der Vorhang weiter nach dem Spiel. Er liegt unter allen Abfragen von macOS auf dem
        Bildschirm (unter der hintersten), und zeigt das Spiel sein Fenster vorne, sinkt er wie sonst; die
        Abfrage bleibt über dem Spiel. Warten (kein „startet nicht?“, die Zeile „macOS fragt um Erlaubnis …“,
        kein Übergeben der Front an das Spiel, Zeiger unangetastet) gibt es nur für eine Abfrage, die während
        dieses Starts aufkam (`LibraryModel.macOSAsksNow`: nicht unter den Fenstern beim ersten Blick des
        Starts, über alle Wege eines Starts gemerkt). Eine Abfrage von vorher hält nichts an, der Vorhang sagt
        darunter nur „macOS hat noch eine Frage offen.“ (wenn der Start keinen eigenen Hinweis hat), `wine.log`
        „Curtain under a question of macOS's from before …'s start: the start doesn't wait for it“, in den
        Blick-Zeilen „macOS asks now“ bzw. „from before“. M8 passt dazu: Nach 3 Minuten wird eine neue Abfrage
        wie eine von vorher behandelt (Hinweis statt Warten), der Vorhang geht nicht mehr über sie. Hat die
        Abfrage selbst die Front, bekommt das Spiel sie nicht, und ein gesunkener Vorhang kommt nicht wieder.
        Live-Prüfung: (1) Eine Abfrage von macOS offen lassen (z. B. Tomb Raider vom Stick ohne Antwort), dann
        ein anderes Spiel starten (ABZU): Abfrage über dem Vorhang, nach ein paar Sekunden „macOS hat noch eine
        Frage offen.“, das Spiel bekommt die Front, der Vorhang sinkt, „Curtain down for ABZU“ in `wine.log`,
        die Abfrage bleibt über dem Spiel sichtbar; der Spieletest zählt ABZU nicht als „hängt ohne Bild“.
        (2) Eine Abfrage, die während des Starts kommt (Tomb Raider vom Stick ohne Erlaubnis): Zeile „macOS
        fragt um Erlaubnis …“, auch nach über einer Minute kein „startet nicht?“, nach der Antwort weiter wie
        oben. (3) Diese Abfrage über 3 Minuten stehen lassen: „Curtain stops waiting … after 180 s“, danach nur
        noch der Hinweis, „startet nicht?“ darf kommen. Nicht live geprüft: ob die Abfrage über einem Spiel in
        einem eigenen Vollbild-Space sichtbar bleibt (bei Wine-Spielen ohne eigenen Space liegt sie mit Ebene 8
        über dem Spiel).
    - Wunsch des Nutzers 1.11.: der Vorhang im Look des README-Banners. Die Zeichnung des N (gebürstetes Metall,
      Lichtnaht) und der Nacht liegt jetzt in `BrandArt.swift`; `scripts/render-brand.swift` kompiliert sie mit
      (Bilder dabei byteweise unverändert). Der Vorhang zeichnet das N einmal pro Größe und Backing-Scale, die
      Nacht in einem Viertel der Bildschirmgröße (nur Verläufe). Darunter NIGHTFORGE und der Spielname in
      gesperrten blauen Großbuchstaben; das schwache Spielbild ist weg. Bewegung: Ein Licht läuft an der Naht
      entlang (kleiner Kreis, verschoben, mit der Naht als Maske), mit „Bewegung reduzieren“ atmet die Naht nur.
      Die Statuszeile nennt von Anfang an den echten Schritt (`launchPhase`, „Shader werden beim ersten Start
      vorbereitet …“, „Warte auf das erste Bild …“) und blendet über; die Begründung kommt wie bisher nach 3 s.
      Offen: Die frische Wine-Sitzung nach einem Bildschirmwechsel läuft vor dem Vorhang (der Play-Knopf sagt
      „Steam wird gestartet …“). Den Vorhang früher hochzuziehen würde ein Anmeldefenster von Steam verdecken.
      Beim Zurück steht kein Cloud-Abgleich: Epic/GOG laden danach im Hintergrund hoch (die Spielseite zeigt es),
      Steam meldet nichts.
    - Befund 1.11. (Overwatch, Steam, Stick): `Overwatch.exe` lief ohne Fenster bei 0 % CPU. „Zum Spiel wechseln“
      holte Steams Shop nach vorn, L3+R3 ging nicht, weil Nightforge vorne war (`reach == .app`); beenden ging
      nur von Hand. Offen: Ein laufendes Spiel muss mit dem Pad immer zu beenden sein (L3+R3 auch aus Nightforge
      oder „Spiel beenden“ auf der Spielseite und im ☰-Menü, mit Rückfrage). „Zum Spiel wechseln“ zeigt nie
      Steams Fenster; ohne Fenster sagt Nightforge, dass das Spiel läuft, aber noch kein Bild zeigt, und bietet
      Warten oder Beenden an.

## Anti-Cheat und GeForce Now

- **Store-Suche warnt nicht vor reinen Online-Spielen mit Anti-Cheat** (z. B. Bless Unleashed). Die Sperre
  `antiCheatOnline` braucht Steams Kategorie „Einzelspieler“, die die Store-Suche nicht liefert; in der
  Bibliothek greift sie. Ansatz: `StoreSearch.details` um `categories` erweitern (appdetails, Kategorie 2).
- **GeForce-Now-Link beim allerersten Klick:** Führt er über die Anmeldung, landet man danach auf der
  Startseite statt beim Spiel (getestet 26.10.). Der Erklär-Dialog sagt deshalb, danach noch einmal zu klicken.
  Angemeldet landet der Link direkt auf der Spielseite.
- Anti-Cheat wird nie umgangen. Fortschritt gibt es nur, wenn Entwickler, Epic oder BattlEye macOS/Wine freischalten.

## Abdeckung der Top 100

Übersicht vom 26.10.: https://claude.ai/artifact/TWQ3kkV6W7szsgyPyh6dWp
(Artifact, nur für den Besitzer sichtbar.)

- Etwa 28 Spiele haben eine Mac-Version, etwa 21 laufen wahrscheinlich über Wine, 22 sind durch Anti-Cheat
  blockiert, 9 sind reine DX12-Spiele (jetzt Kandidaten für D3DMetal).
- **Launcher-Spiele** sind ungeprüft: EA app (Sims 4, FC), Rockstar Launcher (GTA V, RDR2),
  Battle.net (Overwatch), REDlauncher (Witcher 3, startet DX12 als Standard).
  - **Rockstar Games Launcher unbedingt testen** (Nutzer, 31.10., „wenn wir Zeit haben“): Geht ein
    Rockstar-Spiel über Steam oder Epic nahtlos, also Launcher-Installation, Anmeldung, Start und Rückkehr zu
    Nightforge, ohne dass der Nutzer den Launcher sieht oder bedienen muss? Bei Epic beachten: Rockstar-Spiele
    erwarten `EpicGamesLauncher.exe` als Elternprozess (siehe Epic-Abschnitt).
  - **Battle.net als eigener Store** (Nutzer, 1.11.: „wird ein Thema für die Zukunft … riesige Anzahl von Spielern“;
    noch nicht anfangen): Overwatch 2, World of Warcraft und die anderen Blizzard-Spiele in der Bibliothek, wie Epic
    und GOG.
    - Mac zuerst: WoW, Hearthstone und StarCraft II gibt es nativ für den Mac (WoW auch für Apple Silicon). Sie
      laufen über die Mac-App von Battle.net, ganz ohne Wine.
    - Overwatch 2 und Diablo IV gibt es nur für Windows, aber auch auf Steam. Prüfen, ob der Steam-Weg reicht oder
      Battle.net unter Wine nötig ist, und wie Blizzards Anti-Cheat unter Wine reagiert.
    - Die Cloud-Recherche „Rockstar, EA, Battle.net, Ubisoft unter Wine“ (1.11.) liefert die Grundlage.
    - Anmelden tut sich der Nutzer selbst, keine Anmeldeversuche durch Sessions.
- **Rocket League:** Gebaut auf Zweig `claude/steam-programm`. Die Startoption ohne Anti-Cheat (`RocketLeague.exe`,
  Typ `option1`) startet jetzt über `steam://launch/252950/Option1`. Der Live-Test ist offen, siehe „Programmwahl
  für Steam-Spiele“. Die Mac-Version ist der Stand von 2020 ohne Online-Spiel.
- Übersicht nach DX12- und winecx-Tests aktualisieren (Liste: `ISteamChartsService/GetMostPlayedGames`).

## Problembericht ohne Logzeilen im Link (Audit M3) – Zweig `claude/report-url-m3`

- Der Link zum Problembericht trägt nur noch feste Fakten (Spiel, Versionen, Mac, Erkanntes, Grafikweg, Versuchtes).
  Fehlerzeilen aus `wine.log`, die von gogdl und die Startoptionen legt Nightforge in die Zwischenablage (durch
  `GameLog.redacted`), das Formular sagt im Feld „From the last start“, dass sie dort sind. Ein Toast sagt es auch.
- Texte in App, README, Landingpage und `compat-report.yml` sagen jetzt: GitHub erhält die Werte schon beim Öffnen,
  öffentlich wird es erst beim Absenden.
- **Live geprüft 3.11. (Control, Build 2bf81fd):** Link und Formular tragen nur die festen Fakten, in der
  Zwischenablage stand kein Stick-, Rechner- oder Kontoname. Zwei Kleinigkeiten daraus, Zweig `claude/report-polish`:
  - Eingefügt landete der Block in der fetten Zeile „**From the last start:**“. Jetzt stehen Überschrift
    (`### From the last start`) und Hinweis je auf einer eigenen Zeile, darunter eine leere Zeile zum Einfügen. Der Text
    in der Zwischenablage beginnt und endet mit einer Leerzeile, damit `<details>` auch nach Text in derselben Zeile
    eine eigene Zeile beginnt.
  - Die Fehlerzeilen waren nur Steams Rauschen (`SDL2.dll` für `Steam\bin\gldriverquery.exe`, `status c0000135`).
    `GameLog.errors` lässt Steams eigene Helfer jetzt weg (`gldriverquery`, `vulkandriverquery`, `steamwebhelper`, alles
    unter `Steam\bin\`); Zeilen von `steam.exe` und aus `steamapps` bleiben. Zeilen ohne Programmpfad (etwa DXVKs
    „DxvkAdapter“ nach `gldriverquery`) lassen sich ohne `+pid` im Log keinem Prozess zuordnen und bleiben drin.
  - Noch live prüfen: Einfügen unter der neuen Überschrift.
- **Schwärzung (Audit N7):** `GameLog.redacted` ersetzt jetzt auch Laufwerksnamen (`/Volumes/<drive>`,
  `Z:\Volumes\<drive>`), Rechner- und Hostnamen samt Wines NetBIOS-Namen (`<computer>`), `/var/folders/<id>`,
  GOG-Benutzerkennungen und den Kontonamen als Wort in fremden Zeilen. Spielnamen behalten ein Wort wie den
  Kontonamen („Thomas Was Alone“). Der Spieletest-Import (`scripts/import-game-test.py`, `GameTest.leaks`) weist
  Berichte mit Laufwerks- oder Rechnernamen ab.

## Befunde aus dem Spieletest vom 3.11. (GameTests/2026-11-03-0748) – Zweig `claude/live-findings-0748`

- **ABZU (Epic `Curry`, Unreal 4.8) kam mit 1920×1200 auf dem 1512×982-MacBook.** `GameResolution.fit` lief, fand
  die Datei (`AppData/Local/AbzuGame/Saved/Config/WindowsNoEditor/GameUserSettings.ini`), änderte aber nichts:
  ABZU hat eine eigene Klasse ohne `FullscreenMode`/`ResolutionSizeX`, nur `Fullscreen=ON`,
  `bUseDesktopResolutionForFullscreen=False` und `DesiredScreenWidth/Height=1280×720`. Behoben für alle Spiele
  dieser älteren Art (`GameResolution.olderFitted`), nur Werte, die das Spiel selbst geschrieben hat.
  - Erst (65e2983) Vollbild in Bildschirmgröße (`bUseDesktopResolutionForFullscreen=True`). **Live-Test 3.11.
    abends:** Damit stürzt ABZU gleich nach dem Start ab, vor dem ersten Fenster, ohne Wine- oder UE-Fehler im Log.
    Mit `Fullscreen=OFF` bei sonst gleichen Werten (1512×982) startet es, Nightforge macht das Fenster bildschirmfüllend.
    Vermutlich kann winecx ohne Retina diesen Modus nicht schalten, oder DXMTs Vollbild-Swapchain scheitert.
  - Jetzt (Zweig `claude/abzu-windowed`): ein Fenster in Bildschirmgröße – `Fullscreen=OFF` (bzw. `False`/`0`),
    `DesiredScreenWidth/Height` = Bildschirm, `PreferredFullscreenMode` und `bUseDesktopResolutionForFullscreen`
    bleiben. Auch ein Fenster bekommt die Bildschirmgröße, damit es am TV mitwächst. Eine Datei, die 65e2983 schon
    auf Vollbild geschrieben hat, wird beim nächsten Start ein Fenster.
  - **Live 4.11.:** Start in 1512×982, nach dem Intro schaltete ABZU den Mac auf 1920×1200 (Metal HUD, Bildschirmfoto).
    Ursache: Unreal speichert nur, was von den Vorgaben abweicht, und ABZUs `DefaultGameUserSettings.ini` im Pak hat
    `ResolutionSizeX/Y=1920×1080`, `FullscreenMode=0` (exklusiv). Jetzt (Zweig `claude/abzu-defaults`) schreibt
    `olderFitted` auch Unreals eigene Schlüssel: `ResolutionSizeX/Y`, `LastUserConfirmedResolutionSizeX/Y` = Bildschirm,
    `FullscreenMode`/`LastConfirmedFullscreenMode=2` (Fenster). **Live 4.11. abends:** Damit starb ABZU nach dem
    Ladebild, wie am 3.11. – ohne Log. Gemeinsam ist beiden Abstürzen eine Größe von 1512×982 aus den Einstellungen
    beim Start; ohne Unreals Größen startete es. Jetzt schreibt `olderFitted` nur noch den Modus:
    `FullscreenMode`/`LastConfirmedFullscreenMode=1` (randloses Vollbildfenster, kein Moduswechsel), keine
    `ResolutionSize…`. Ein Fenster, das nicht so groß ist wie einer der Bildschirme des Macs, hat der Spieler gewählt
    und bleibt, wie es ist (Hinweis aus dem Hermes-Review von Runde 15). Für Versuche mit einer von Hand geschriebenen
    Datei: `defaults write io.github.lordhayne.nightforge resolutionFitOff -array epic.Curry` lässt `GameResolution.fit`
    das Spiel aus.
  - **Live prüfen:** ABZU über Epic starten und bis ins Menü spielen; in der Datei `FullscreenMode=1` ohne
    `ResolutionSize…`, der Metal HUD bleibt bei 1512×982, kein Moduswechsel. Offen: das kleine Fenster 601×201 vor dem Spiel.
- **The Forest (Steam 242760, Unity 5.6.5p4) zeigt Unitys Auswahlfenster** („The Forest Configuration“, 464×438,
  „Play!“). Der Spieletest hat es als Hänger gezählt, weil niemand klickte. Ein normaler Start zeigt es unter dem
  Vorhang, mit dem Pad ist es aber nicht bedienbar (PCGamingWiki: „Launcher requires mouse input“).
  - Eine Startoption zum Überspringen gibt es nicht: Unity kennt nur `-show-screen-selector` (erzwingt das Fenster);
    ob es erscheint, steht in den PlayerSettings in `globalgamemanagers`, nicht in der Registry
    (`HKCU\Software\SKS\TheForest` hält nur Auflösung und Qualität). umu-protonfixes und PCGamingWiki nennen auch
    keinen Weg. Darum **kein Profil**.
  - Erkennen: `globalgamemanagers` hat bei The Forest keinen Typbaum (Flag 0), das Feld ist ohne Unity-Version nicht
    lesbar. Ein Hinweis ist `<Spiel>_Data/ScreenSelector.bmp` (das Bild im Fenster): The Forest hat es in allen drei
    Datenordnern, Oxygen Train (neueres Unity, kein Fenster) nicht. Ab Unity 2019.3 gibt es das Fenster nicht mehr.
    Mit mehr Unity-Spielen prüfen, bevor es zählt.
  - **Vorschlag:** ein kleines Wine-Programm (wie `steamwebhelper.exe`, mingw), das bei Unity-Spielen mit
    `ScreenSelector.bmp` bis zu einer Minute nach einem Dialog `#32770` „… Configuration“ des Spiels sucht und
    „Play!“ drückt (IDOK). Ohne Bedienungshilfen-Recht im macOS, weil es innerhalb der Wine-Sitzung läuft. Die
    Auflösung bleibt die, die `GameResolution` vorher in die Registry geschrieben hat. Bis dahin sollte der
    Spieletest das Fenster als „braucht einen Klick“ zählen, nicht als Hänger.

## Mac-Wissen aus Quellen (AGW, Berichte) – Zweig `claude/compat-db-bce7dc`

Entwurf und Regeln: `docs/ENTWURF-BERICHTE.md`. Abdeckung der Top 200: `docs/recherche/mac-abdeckung.md`.

- **In der echten App ansehen** (nur offscreen und mit Tests geprüft): Spielseite eines Windows-Spiels nach unten
  scrollen → „Was andere berichten“ (Bewertungen, Notiz, drei Link-Knöpfe, Pad-Fokus). Ein Spiel ohne
  „Über das Spiel“, das AGW kennt, bekommt den Abschnitt allein. Die Karte „Dieses Spiel“ zeigt bei einem Hinweis
  „Noch kein Profil – zuerst D3DMetal, wie im AppleGamingWiki berichtet“.
- **Control mit dem Hinweis:** D3DMetal kommt nur zuerst, wenn die Analyse DX11 **und** DX12 sieht. Startet Epic
  `Control.exe` (Launcher), hängt das an der Analyse; engine-04 baut dafür das Programmdatei-Feld. Live prüfen, welche
  Leiter Control bekommt (Problembericht-Zeile „Graphics“ nennt „D3DMetal first from AppleGamingWiki“).
- **„Willkommen zurück“:** drei Knöpfe (Lief gut / Mit Problemen / Startet nicht), danach „Bericht teilen …“. Im
  Browser: Sind alle Felder des Formulars gefüllt? Öffnet der alte Problembericht (`issues/new?title=…&body=…`) mit
  dem neuen Vorlagen-Ordner weiter ein leeres Issue? Im Repo das Label `report` anlegen.
- **`agw.json` ist signiert** (signed-updates, nach dem Rebase auf compat-db): `AGWStore` nimmt die Online-Kopie und
  den Cache nur mit `.sig` (`Signature.fetch`), `SIGNED_LISTS` in `scripts/signing-lib.sh` nennt alle drei Listen
  (`sign-lists.sh`, `check-signatures.sh`), `profiles.yml` bringt `agw.json` im PR `bot/profiles` mit. Vor dem
  ersten Schlüssel nimmt eine lokale Build-Kopie also auch kein AGW an: kein Hinweis „zuerst D3DMetal, wie im
  AppleGamingWiki berichtet“, bis `scripts/sign-lists.sh main` gelaufen ist.
- **Später (nur geplant, Nutzer hat zugestimmt 2.11.): freiwillige, anonyme Spielberichte ohne Konto.** Bedingung:
  erst, wenn die Download-Statistik echte Nutzer zeigt. Vorbild GameHub Lite/BannerHub (über 7.000 Configs per
  „Export Config“ in ein GitHub-Repo, ungeprüft) und EmuReady (Abstimmung, Status „verifiziert“). Unser Gegenstück:
  LaunchHealth kennt pro Spiel den bestätigten Weg, das Wissen bleibt bisher auf einem Mac.
  - Opt-in, ohne Konto, anonym; nur das eine Spiel, keine Bibliotheksliste, kein Name.
  - Inhalt: GameID-Schlüssel, bestätigter oder gescheiterter Weg (Grafikweg, Engine-Version, D3DMetal-Version,
    Profilfelder), Ergebnis (Bild / kein Bild / Absturz), Chipfamilie, macOS- und Nightforge-Version, optional FPS.
  - Zurück in die Profile: Ein Bericht bestätigt oder widerlegt ein Profil; mehrere übereinstimmende machen einen
    Weg zum Standard. Macs sind einheitlich, ein Bericht zählt für fast alle – aber nur für dieselbe Engine-Version.
  - Transport ohne Zugangsdaten in der App (z. B. ein Worker, der in ein Repo schreibt); Entscheidung später.
    Entwurf und Zusammenhang mit `reports.json`: `docs/ENTWURF-BERICHTE.md` › Abschnitt 6.
- **Danach bauen:** `reports.yml` (Berichte prüfen, Labels, schließen) und `scripts/build-reports.py` →
  `profiles/reports.json`, sobald die ersten echten Berichte da sind. MacGamingDB-Anfrage abschicken
  (`docs/recherche/macgamingdb-anfrage.md`), AGW/PCGW-Team kurz informieren (Abruf des ganzen Bestands, „nicht
  kommerziell“).

## Wartung und Community

Ziel: Mac-Gaming gemeinsam voranbringen, keine Konkurrenz und kein Geld. Nightforge soll nicht an einer
Person hängen (Whisky ist 2025 daran gescheitert).

- **Hinweis auf CrossOver.** In der README und in den Einstellungen (Über/Hilfe) erwähnen, dass CodeWeavers
  einen großen Teil der Wine-Entwicklung finanziert und CrossOver für Fortgeschrittene und Support die
  richtige Wahl ist. Freundlich, ohne Vergleichstabelle.
- **Nur geprüfte Komponenten ausliefern.** `components.yml` committet nicht mehr direkt: Der nächtliche Lauf schlägt
  neue Versionen als Pull Request auf `bot/components` vor. Ab 0.3.1 nimmt die App `manifest.json` nur mit deiner
  Signatur (`scripts/sign-lists.sh bot/components` vor dem Merge, `docs/SIGNIEREN.md` › 6). Offen bleibt:
  - Die Tests (`ci.yml`) laufen beim Bot-PR erst, wenn dein Signatur-Push ihn anstößt. Vom Bot geöffnete PRs starten
    keine Workflows, also vor dem Merge auf das grüne CI warten. Davor ein kurzer Spieltest.
  - Ein Rückweg: Die vorherige Version bleibt im Manifest, und Nightforge kann auf sie zurückfallen (`ComponentStore`).
  - Rechte pro Job wie in `profiles.yml`: seit dem Review G erledigt (Job `update` liest nur, `propose` schreibt).
- **Tests in der CI** laufen seit PR #5 (`ci.yml`: Build, alle `tests/*Test` parallel über `scripts/run-tests.sh`,
  `tests/ProcessListLive` mit dem echten `ps`, die Python-Tests der Profile, der Signier-Skripte und von AGW, die
  Manifest-Prüfung).
  Offen: dieselben Tests als Pflicht für die Bot-PRs aus dem Punkt darüber. Echte Spiele bleiben Handarbeit.
- **Liegengebliebene Test-Plists aufräumen (macht der Nutzer).** Die Swift-Testreihen schrieben UserDefaults-Domänen
  in das echte `~/Library/Preferences`; jetzt liegen sie im Arbeitsordner jeder Reihe (`tests/Shared/TestDefaults.swift`).
  Übrig sind (Stand 2.11.): 466× `ProfileFilesTest-<UUID>`, 332× `mvt-<UUID>`, 232× `nightforge.engine-rollback-test-<UUID>`,
  61× `nightforge.game-audio-test.<PID>`, 9× `io.github.lordhayne.nightforge.gametest-<UUID>`,
  2× `io.github.lordhayne.nightforge.removal-test-<UUID>` (vom Code-Review-Zweig), je eine
  `io.github.lordhayne.nightforge.removal-test`, `nightforge.duplicate-games-test`, `nightforge.navigation-test`,
  `nightforge.shader-test`, `nightforge.launch-phase-test`, `nightforge.test.oldgame`/`moderngame`/`sdlgame`/`playerchoice`
  und die Standard-Domänen der Testbinaries: `download-rate-test`, `engine-layout-test`, `engine-rollback-test`,
  `gameid-test`, `graphics-preset-test`, `launch-health-test`, `mac-version-test`, `scan-freshness-test`,
  `steam-switch-test`, `store-facts-test`. Ältere Proben ohne Testreihe: `f2w-testA`/`B`/`C`, `nf.test.probe`,
  `local.probe.fullscreen`. Nicht dazu gehören `io.github.lordhayne.nightforge` (die App) und
  `io.github.lordhayne.nightforge.game` (Spiele aus Nightforge). `defaults delete` und `removePersistentDomain` leeren
  eine Domäne nur, die Datei bleibt; also die Dateien selbst löschen, wenn gerade keine Testreihe läuft.
- **Problembericht ausbauen.** `ProblemReport` öffnet schon ein GitHub-Issue. Ergänzen: Komponenten-Versionen,
  Grafik-Layer und Profil mitschicken, Issue-Vorlage im Repo, der Nutzer sieht vorher alles. Nichts automatisch
  senden, kein Tracking. Vorher den Benutzernamen-Befund unter „Aus dem Code-Audit“ beheben.
- **Profile von der Community.** `profiles/` als Ort beschreiben, an dem jeder per PR ein Spiel eintragen kann:
  kurze Anleitung (`CONTRIBUTING.md`), Format erklären, Prüfung per CI (JSON gültig, Felder bekannt).
  Später überlegen, die Profile als offene Liste auch anderen Projekten anzubieten (ähnlich ProtonDB).
- **Fixes an die Ursprungsprojekte zurückgeben.** Kandidaten: DXMT-Patch für Wine 11 (3Shain/dxmt), der
  winebus-Xbox-ID-Patch und msync (Gcenx), die Patches in `engine/patches`. Was dort gemergt wird, müssen wir
  nicht bei jedem Update selbst nachziehen.
- **macOS-Betas früh testen.** Jeden Juni mit der neuen Beta Einrichtung, Steam-Start, ein DXMT-, ein D3DMetal- und
  ein Mac-Spiel durchgehen, damit der September keine Überraschung wird.
- **Ehrlich sagen, was geht.** Eine Liste „geprüft läuft“ in README oder App, alles andere als „probier es aus“.
  Schützt vor Erwartungen, die niemand allein erfüllen kann.
- **Mehr Leute mit Schreibrechten.** Sobald jemand regelmäßig beiträgt, Mitbetreuer aufnehmen. Releases und
  Komponenten-Pakete (`scripts/package-d3dmetal.sh`) so dokumentieren, dass sie nicht nur auf einem Mac gehen.

## Neue Oberfläche (UX-Roadmap, Nacht 26./27.10.) – in der echten App prüfen

Gebaut in PR #27, ein Commit je Roadmap-Punkt (Stand je Punkt in `docs/ROADMAP.md`). Geprüft mit Tests, mit dem echten
`LibraryModel` gegen die echte Bibliothek und mit Offscreen-Renderings – **nicht** per Klick in der laufenden App,
weil die Bildschirmfreigabe abgelehnt war.

- **Navigation mit Maus, Tastatur und DualSense** durchspielen: Startseite ↔ Bibliothek ↔ Spielseite, Esc/B,
  Doppelklick auf nicht installierte Cover, ↑ aus der Leiste und der obersten Rasterzeile in die Knöpfe,
  Filter- und Sortier-Segmente mit dem Pad, Zurück in die Bibliothek an dieselbe Scroll-Position.
- **Live bestätigt am 1.11.:** die Mitteilung „<Spiel> ist bereit zum Spielen“ (Asphalt Legends, Overwatch, Mafia II, Overcooked 2 …), der Download-Ring, das Wachhalten bei einem echten Download (Overwatch, 82 GB über Nacht), „Willkommen zurück“ und das Fehlstart-Sheet.
- **Einmal echt erleben:** Dock-Menü (Rechtsklick aufs Dock-Symbol), Mitteilung „<Spiel> is ready to play“ mit
  „Play“ (macOS fragt beim ersten Mal), `nightforge://play/<id>` und „Add to Applications“ (findet Spotlight die
  App?), „Update & Play“ bei einem echten Update, Download-Ring und Wachhalten bei einem echten Download,
  „Welcome back“ nach einer echten Sitzung (wird die Steam-Cloud-Zeile grün?), das Fehlstart-Sheet, das
  Platz-Sheet.
- **Glas-Look** (`Glass.swift`): Am 27.10. auf dem echten Bildschirm angesehen – der Hintergrund scheint durch, die
  Ränder leuchten, Spielen glänzt bernsteinfarben. „Willkommen zurück“ und die Einstellungen sind seitdem Glas-Dialoge
  im Hauptfenster wie im Entwurf (Branch `claude/ux-roadmap-next`). Seit dem Abend des 27.10. sind auch alle übrigen
  Sheets und alle Alerts Glas-Dialoge (`GlassDialog`/`GlassQuestion` in `Glass.swift`, roter Knopf `Theme.danger`);
  jeden auf dem Bildschirm angesehen, Return/Esc geprüft. Offen: mit einem echten Controller durchgehen (A startet
  jetzt auf der Standardantwort, `padFocus(preferred:)`); die Picker in den Einstellungen bleiben System-Popups mit blauem Pfeil (die Spieloptionen haben seit 2.3 Glas-Segmente); die
  Textfelder im Stores-Tab und der Lade-Kringel im Spielknopf sind noch System (dort arbeiten andere Branches).
- **Entscheidungen (27.10. getroffen):** 2.3 wie vorgeschlagen (siehe Roadmap); „Save battery when unplugged“ (3.4)
  bleibt standardmäßig aus; „Welcome back“ nach jeder Sitzung ab einer Minute. Abweichungen von der Vorlage, die
  angeglichen werden: Genre/Jahr/Store-Zeile über dem Titel, Suche im Bibliothekskopf mit Beispiel, Metascore auf der
  Spielseite, Bibliothekskopf „105 Spiele · aktuell vor 2 Min.“.
- **`syncstate` in `remotecache.vdf`:** Nur „1“ (im Einklang) ist sicher belegt; die anderen Werte während eines
  Uploads einmal beobachten und `CloudSaves` danach schärfen.
- **`LibraryView.swift` (über 1700 Zeilen) und `LibraryModel.swift` (fast 1900)** sind mit der Navigation weiter
  gewachsen. Die drei Ebenen, die Sheets und die Navigation in eigene Dateien ziehen – erst wenn keine anderen
  Branches mehr an diesen Dateien arbeiten.

### Danach gebaut (Branch `claude/ux-roadmap-next`, auf PR #27) – in der echten App prüfen

Nur mit Tests auf Test-Ordnern und Renderings geprüft:

- **Shader-Caches leeren** und **Spielstart** am 27.10. geprüft: 149,7 MB weg, alle Ordner leer; OxyRail startete
  danach „butterweich“ im Vordergrund, „Willkommen zurück“ kam, die Steam-Cloud-Zeile wurde grün. Die Rückkehr zu
  Nightforge dauerte 20–30 s (nach dem Spielende nur alle 10 s geschaut) – behoben, jetzt 4–7 s; einmal nachprüfen.
- **Download-Geschwindigkeit** (4.4): Steht bei einem echten Download „12 MB/s · noch 25 Min.“ unter dem Spiel, und passt die Restzeit ungefähr?
- **Nightforge komplett entfernen** (4.3): **Nicht** im eigenen Konto ausprobieren – es löscht die Windows-Umgebung mit allen Windows-Spielen. Besser mit leerem HOME (`build/fh`, wie beim Test der Ersteinrichtung; am 27.10. mit Test-Spielständen vorbereitet, gelöscht würde nur dort und in den Metal-Caches unter `/var/folders`). Zu prüfen:
  - Landen die Spielstände in `Dokumente/Nightforge Saves/<Datum>`?
  - Fragt macOS nach dem Zugriff auf „Dokumente“?
  - Legt sich die App in den Papierkorb?
- **Spielstand-Wahl** (3.2): Ein Spiel mit Mac- und Windows-Version auf beiden Seiten spielen und dann wechseln. Kommt die Frage „Mit welchem Spielstand …“, und liegt der ersetzte Stand in `Backups/`?
- **Grafik-Voreinstellungen und Karte „This game“** (2.3, Branch `claude/presets-2-3-390808`): Nur offscreen gerendert (echte Views, Deutsch und Englisch) – der Blick in die echte App wurde am 28.10. abgelehnt. In der echten App prüfen: Spieloptionen (Karten, „Expert options“ aufklappen, scrollt es bei kleinem Fenster, folgt der Pad-Fokus?), die Karte rechts neben dem Titel (passt sie bei 980 pt Fensterbreite?), „Back to the Profile“ in der Karte, ein Start mit „Most compatible“ (kommt DXVK bzw. WineD3D zuerst, 60 FPS, ohne MetalFX?).
- **Externes Laufwerk** (4.2/4.3, Branch `claude/external-drive-4-2-710e3d`): Gebaut und mit Test-Ordnern geprüft (auch auf dem USB-Stick „Spiele test“, HFS+), aber noch nie mit echtem Steam. In der echten App prüfen:
  - Ein kleines Windows-Spiel über „Install on Spiele test“ laden (Platz-Sheet oder „Wohin soll …?“). Nimmt Steam die Bibliothek `Z:\Volumes\Spiele test\Nightforge Games` an und lädt dorthin?
  - Dasselbe Spiel in Einstellungen › Speicher mit „Verschieben nach …“ zurück auf den Mac und wieder auf den Stick. Fortschritt im Download-Panel, Steam danach wieder an, findet Steam das Spiel ohne neue Prüfung, startet es?
  - Stick abziehen: „Schließe Spiele test an, um zu spielen“? Wieder einstecken: spielbar, ohne Nightforge neu zu starten? (Beim Einstecken startet Nightforge die Windows-Steam neu, sobald nichts läuft.)
  - Ein Spiel vom Stick deinstallieren und den Stick abziehen: Darf **nicht** „Schließe … an“ zeigen (Steam schreibt seine Liste beim Start neu – sonst bleibt der Eintrag in `apps`).
  - Fragt macOS nach dem Zugriff auf Wechseldatenträger – für Nightforge (Kopieren) und für „Nightforge Helper“ (Steam, Wine)?
  - Mac-Version (Steam für Mac, Bibliothek `…/Nightforge Games/Steam for Mac`) und Epic-Spiel (`…/Nightforge Games/Epic Games`) einmal hin und zurück.
  - Noch nicht gebaut: Ein Laufwerk mit Spielen aus einer früheren Nightforge-Installation wird erst beim nächsten Laden oder Verschieben dorthin wieder als Bibliothek eingetragen (dann mit seinen Spielen), nicht schon beim Einstecken.

### Gefunden beim Test am 27.10.

- **Nur eigene Spiele, Demos für den Rest** (ROADMAP 2.6, Branch `claude/steam-ownership-3b3bdd`): Behoben. Nightforge
  liest Steams Lizenzliste (`userdata/<Konto>/config/licensecache`), 100 von 105 Spielen sind besessen. Noch offen:
  - **Demo ohne Lizenz einmal echt durchspielen.** Der Glas-Dialog und `steam://install/<Demo>` im Windows-Steam sind
    noch nicht in der echten App geprüft. Erscheint Steams Installationsdialog vor Nightforge, und lädt die Demo nach dem Bestätigen?
    Auf diesem Mac hat gerade kein angezeigtes Spiel eine Demo ohne Lizenz.
  - **Steam-Familienbibliothek** ist ungeprüft: Stehen geliehene Spiele in der Lizenzliste (`owner_id` ≠ eigenes Konto)?
  - **Installierte Spiele ohne Lizenz** (z. B. ein Gratis-Wochenende, das nach dem Laden ablief) bleiben „installiert“
    und starten dann nicht. Ansatz: `SteamCatalog.owns` beim Start prüfen und dasselbe ehrlich sagen.
  - **The Last Caretaker Demo** (Unreal 5.7.4): Behoben am 28.10. (Branch `claude/caretaker-demo-black-700351`),
    in der echten App gesehen: D3D12 über D3DMetal, 3024×1964, ~50 FPS mit FSR-Bildgenerierung. Ursache des schwarzen
    Bilds: Unreals DirectX-11-Weg. Unter DXMT bleibt er schwarz, und der Grafikspeicher wächst um ~400 MB/s (die Videos
    sind es nicht, auch ohne `Movies` gleich). DXVK 3 auf KosmicKrisp und D3DMetal stürzen mit `-dx11` ab. Das Profil
    in `profiles/mac.json` startet sie mit DirectX 12 über D3DMetal, ohne AVX-Hinweis (sonst illegale Instruktion beim
    Shader-Vorbereiten nach ~2 min), mit Retina, ohne Nanite und virtuelle Schatten (`Engine.ini`, 30 → 64 FPS), ohne
    Raytracing/MegaLights und mit Startwerten FSR „Performance“ + Bildgenerierung, „Niedrig“. Dafür neu in Profilen:
    `iniSettings`, `retina`, `fileEdits` mit `root`/`once`. Nebenbei behoben: `Engine.installedWineNow` nahm den jüngeren
    Ordner `wine/11.18` statt winecx, damit galt D3DMetal als fehlend und kein D3DMetal-Profil griff (auch Wukong nicht).
    Noch offen:
    - **Erster Start eines neuen Spielers** läuft mit den Werten der Demo (Episch, Raytracing, TSR), weil ihre
      `GameUserSettings.ini` erst danach existiert; die Profil-Änderungen greifen ab dem zweiten Start.
    - **Hintergrundvideo im Menü bleibt schwarz** (4K-H.264, `GStreamer-Video-CRITICAL … gst_caps_is_fixed`). Spielbar,
      aber der Video-Weg in winecx (Electra/WMF über winegstreamer) ist ungeprüft.
    - **Maus im Menü reagiert träge** mit Bildgenerierung (~25–30 echte Bilder/s). Der Nutzer behält sie lieber an.
    - **Ein Start aus Nightforge hing einmal im Ladebildschirm** (Bild eingefroren, 170 % CPU), direkt nach dem ersten
      Umschalten auf Retina und D3DMetal-Variablen. Drei Starts danach liefen durch; Ursache unklar.
    - **„Läuft super“ nach einem schwarzen Start**: `LaunchHealth` bestätigt jeden Weg, der 30 s läuft, und
      `Compatibility.rate` macht daraus „Läuft super“. Für die Demo erledigt (Profil), für Spiele ohne Profil bleibt es so.
      Idee: ein Spiel, das in den ersten Minuten nur Schwarz zeigt oder dessen Speicher davonläuft, als Fehlstart werten.
    - **Retina kostet einen Steam-Neustart** beim Wechsel zwischen einem Retina-Spiel und den anderen. Wine nimmt den
      Retina-Modus nur für eine ganze Sitzung; pro Programm (`AppDefaults\<exe>\Mac Driver`) wirkt er nicht – auch der
      Eintrag für `NMS.exe` im Prefix tut nichts.
  - **Toast „Steam lädt … nicht herunter“** ist in der App nicht gesehen. Der Eintrag selbst wechselte richtig; der Toast
    verschwindet nach 5 s und fiel in die Wartezeit.
- **Beenden mit offenem Dialog geht nicht** (⌘Q und `osascript … quit` tun nichts, solange ein Sheet offen ist). Seit
  die Einstellungen ein Sheet sind, fällt das eher auf; vor dem Beenden Sheets schließen. Gebaut am 3.11. auf
  `claude/quit-always-1a4e06` (von 29e458a), nur mit Tests geprüft: AppKit nimmt kein Beenden an, solange ein Fenster
  ein Sheet zeigt oder ein Panel auf eine Datei wartet; ein eigenes `applicationShouldTerminate` gab es nicht. Jetzt
  laufen alle Wege über `Quit.now`: ⌘Q (vor dem Menü, im Tastenmonitor), „Nightforge beenden“ im Menü, Beenden aus
  dem Dock, `osascript … quit` und Abmelden (eigener Handler für das Quit-AppleEvent statt AppKits), „Nach dem
  Start beenden“, der Neustart nach einem Update (startet aus dem Einstellungen-Sheet) und das Ende von „Komplett
  entfernen“. `Quit.now` bricht ein wartendes Panel ab (wie Abbrechen), schließt alle Sheets, innerste zuerst, und
  beendet dann. Verloren geht dabei nichts: Einstellungen speichern sofort, offene Fragen kommen beim nächsten
  Mal wieder; nur die Spieloptionen haben „Sichern“, sie schließen wie mit „Abbrechen“. Einzige Ausnahme: Während
  „Komplett entfernen“ läuft, wartet das Beenden (Zeile in `wine.log`, das AppleEvent bekommt -128) – die
  Entfernung beendet Nightforge selbst. Live: (1) Einstellungen öffnen, ⌘Q → Nightforge geht zu. (2) Spieloptionen
  offen, im Terminal `osascript -e 'quit app "Nightforge"'` → kein Fehler, Nightforge geht zu. (3) D3DMetal-Frage
  offen (oder deren Dateiauswahl), Rechtsklick aufs Dock-Symbol › Beenden → geht zu. (4) „Willkommen zurück“
  offen, ⌘Q → geht zu. (5) Danach nur eine Nightforge im Aktivitätsmonitor. Nach dem Review (M7, 3.11.): Das
  Quit-AppleEvent wird angehalten und erst beantwortet, wenn Nightforge wirklich geht; ohne wartendes Panel beendet
  es sofort im Event, wie AppKit selbst. Probe mit einer eigenen App (Scratchpad): Mit offenem Sheet antwortet
  AppKits Handler -128, ohne `applicationShouldTerminate` zu fragen (also hilft `.terminateLater` nicht); mit dem
  angehaltenen Event und geschlossenem Sheet meldet `osascript` Erfolg und die App endet, auch mit einer wartenden
  modalen Schleife. (6) Abmelden mit offenen Einstellungen: macOS meldet nicht, Nightforge habe das Abmelden
  abgebrochen.
  Live-Befund 3.11. abends (Build 2bf81fd): Mit offenen Einstellungen beendete weder ⌘Q noch das Menü noch das Dock
  Nightforge, das Sheet blieb stehen, `wine.log` ohne Zeile. Ursache (nachgestellt mit einer eigenen App im
  Scratchpad, SwiftUI-Sheet in einem eigenen Fenster): `NSApp.terminate` tut mit angehängtem Sheet gar nichts, fragt
  nicht einmal `applicationShouldTerminate`. `Quit.now` beendete das Sheet über AppKit (`endSheet`), aber SwiftUI hält
  es über die Bindung (`showingSettings` blieb true), und sobald die Bibliothek neu zeichnet – bei Nightforge ständig –
  war das Sheet wieder angehängt. Nach der Wartesekunde kam `terminate` also mit Sheet und verpuffte. Behoben auf
  `claude/quit-sheets` (von 2bf81fd): `Quit.now` schließt zuerst alle Sheets über das Modell
  (`LibraryModel.closeAllSheets`, über `Quit.closeModelSheets`; eine wartende Frage hört Nein), wartet, bis kein
  Fenster mehr ein Sheet hat, beendet nach 1 s noch Verbliebenes über AppKit (AppKits eigene Sheets) und beendet nach
  höchstens 2 s. Geht das Beenden nicht durch, steht in `wine.log` „Quit by … didn't go through: a sheet is still
  open (…)“ (oder „a panel still waits for a file“ bzw. „AppKit didn't take it“). Live wie (1)–(6), dazu: nach ⌘Q mit
  offenen Einstellungen keine „didn't go through“-Zeile in `wine.log`.
- **`osascript … quit` meldet „abgebrochen“ (-128)** (28.10., beim Test von 7.4): Einmal mit offenen Einstellungen –
  die App lief weiter (siehe oben); einmal endete sie trotz der Meldung wenige Sekunden später. Mit
  `claude/quit-always-1a4e06` beantwortet Nightforge das Quit-AppleEvent selbst, -128 nur noch während „Komplett
  entfernen“. Wer Nightforge per
  Skript beendet, darf sich nicht auf den Rückgabewert verlassen, sondern muss mit
  `pgrep -f "Nightforge.app/Contents/MacOS/Nightforge"` warten, bis sie wirklich weg ist – sonst laufen zwei Nightforge
  (ist dabei für ein paar Sekunden passiert, der Testbuild wurde sofort wieder beendet).
- **Ein `build/`-Ordner eines Worktrees wurde von außen geleert** (28.10. gegen 23:08, Worktree `merge-dupes-7-4`):
  `build/Nightforge.app` war weg, während andere Sitzungen bauten und testeten. Ursache unklar – vielleicht ein Aufräumen
  von Worktree-Builds wegen der `nightforge://`-Links oder der Dock-Symbole. Vor dem Start eines Testbuilds prüfen, dass
  er noch da ist; wer Builds anderer Worktrees aufräumt, sagt es in den Sitzungsnotizen.
- **Download-Knopf oben** erscheint nur, solange etwas lädt; im Entwurf ist er immer da (Panel mit „Nichts lädt
  gerade“). Mit dem Nutzer besprechen (gemeldet von der Sitzung „Vorlage angleichen“, 27.10.).
- **Mehrere Steam-Symbole in der Menüleiste** (Nutzer, 27.10. 21:58: drei auf einmal). Vermutlich bildet Wine das
  Tray-Symbol des unsichtbaren Windows-Steam als macOS-Statussymbol ab, und nach Neustarts von Steam bleiben alte stehen
  (dazu kommt das echte Steam für Mac). Prüfen: wer welches Symbol besitzt; Tray-Symbol des Windows-Steam abschalten
  oder beim Beenden aufräumen. Gebaut am 3.11. auf `claude/steam-tray-1a4e06` (von 29e458a), mit Probe geprüft, live
  offen. Wer welches Symbol hat (winecx-Quelltext): `Shell_NotifyIcon` geht an explorer.exe, das jedes Symbol zuerst
  an den Mac-Treiber gibt (`programs/explorer/systray.c`, `handle_incoming`); winemac macht daraus ein
  `NSStatusItem` im Prozess, der es anlegt (`systray.c`, `cocoa_status_item.m`). Also eins je laufendem Windows-Steam
  (`steam.exe`), weg erst mit dessen Prozess; dazu das eigene von Steam für Mac. Drei auf einmal heißt: zwei
  Windows-Steams zugleich (etwa eins aus einem Test-Prefix oder ein altes, das nach `-shutdown` noch lief) und Steam
  für Mac. Ein Schalter hilft nicht: `NoTrayItemsDisplay` und `ShowSystray` wirken erst nach dem Treiber, und
  `HKCU\Software\Wine\Mac Driver` hat keinen für die Menüleiste (`macdrv_main.c`); eine Steam-Option dafür gibt es
  nicht (`-silent` startet gerade in den Tray). Jetzt blendet die Dock-Bibliothek, die ohnehin in jedem
  Wine-Prozess von Steam steckt (`wrapper/hide-steam-dock.m`), Steams Menüleisten-Symbole aus
  (`statusItemWithLength:` → `visible = NO`, unter eigenem Namen `nightforge.steam-tray.N`, weil macOS den
  Zustand in den Einstellungen des Wine-Bundles behält, das Steam mit den Spielen teilt). Spiele und Steam für Mac
  behalten ihre. Probe (SteamBackgroundTest): Ein x86_64-Programm mit der Bibliothek, `argv[0]` wie Steam →
  „hidden nightforge.steam-tray.0“, wie ein Spiel → „shown Item-0“, ohne Bibliothek „shown“. Live: Nightforge
  starten (die neue Bibliothek gilt ab dem nächsten Steam-Start: Steam einmal neu starten lassen), dann in der
  Menüleiste nur noch das Symbol von Steam für Mac (wenn es läuft), kein zweites Steam-Logo; auch nach einem
  Steam-Neustart über Nightforge nicht.
- **Nightforge Helper (Dock-Fix vom 28.10.) – noch offen:** Steam, Wine, Spiele, Epic-Downloads und die Skripte
  starten über `Nightforge Helper.app` (Datenordner, `Detached.swift`), damit eine beendete Nightforge nicht im Dock
  stehen bleibt. Geprüft: ⌘Q mit Steam, ⌘Q während eines Spiels, Neustart, Spielende. Noch nicht gesehen:
  - **Berechtigungen** gehören für macOS jetzt dem Helfer: Abfragen (Spiele/Bibliotheken auf externen Laufwerken,
    lokales Netzwerk, „Steam steuern“ für das Beenden von Steam für Mac) kommen unter „Nightforge Helper“,
    vielleicht einmal neu.
  - **DMG-Installation** (mit Quarantäne-Flag): Der Helfer wird von Nightforge selbst geschrieben und trägt keins.
    Weist macOS ihn trotzdem ab, startet Nightforge nach höchstens 10 s wie früher als Kindprozess und bleibt für
    den Rest des Laufs dabei (dann wieder zwei Symbole).
  - **Mitteilungen und Dock-Menü** nicht eigens geprüft (es gibt nur noch einen Eintrag, also sollten sie treffen).
- **`reopened()` im Beenden-Skript** (`pgrep -f "Nightforge.app/Contents/MacOS/Nightforge"`) zählt jede Befehlszeile,
  die den Pfad nur erwähnt – im Test hielt es eine Shell dafür und beendete sich, ohne Steam zu beenden. Robuster:
  `pgrep -x Nightforge` (Prozessname). `MacVersionTest` ersetzt `pgrep` und müsste mitziehen.
- **`nightforge://`-Links** öffnen die Standard-Kopie (`~/Applications`), auch wenn gerade ein Worktree-Build läuft – nur
  auf diesem Mac mit vielen registrierten Kopien. Zum Testen: `open -a <Build>.app "nightforge://play/<ID>?key=<Schlüssel>"`
  (der Inhalt von `~/Library/Application Support/Nightforge/shortcut-key`; ohne ihn zeigt der Link nur die Spielseite).
- **Für den Nutzer: eigene Kurzbefehle mit `nightforge://play/…`** (Audit N1, `claude/audit-low`). Ein Play-Link startet
  ein Spiel nur noch mit dem Schlüssel, den Nightforges eigene Spiel-Apps in `~/Applications/Nightforge Games` tragen;
  ohne ihn zeigt er die Spielseite, und gestartet wird mit Play. Die Spiel-Apps bekommen den Schlüssel beim nächsten
  Start von Nightforge von selbst. Wer solche Links in der Kurzbefehle-App, in Skripten oder im Browser nutzt und direkt
  starten will: „Zu den Programmen hinzufügen“ auf der Spielseite und diese App öffnen, oder `?key=<Schlüssel>` anhängen
  (siehe oben). Show-Links (`nightforge://show/…`) sind unverändert.
  - Der erste Klick auf eine Spiel-App von vor dem Update, der Nightforge selbst startet, zeigt einmal nur die Seite:
    Das alte Skript schickt den Link ohne Schlüssel, bevor `addKey` es umschreibt (Review M10). Meist fällt das weg,
    weil Nightforge nach einem Update von selbst neu startet. Bewusst nicht gebaut ist „ein Link ohne Schlüssel kurz
    nach dem Start gilt als eigener“: Eine Webseite, die den Link öffnet, startet Nightforge ebenso und träfe genau
    dieses Fenster.
- **DualSense** fehlte ab 20:08 in Nightforge: zum Laden getrennt, danach scheiterte macOS mit jedem Versuch, ihn
  wieder zu verbinden (bluetoothd „result 329“), obwohl er in der Liste stand. Seit 21:00 wieder verbunden – Nightforge
  zeigte ihn ohne Neustart (Hinweisleiste, Einstellungen › Controller, PlayStation-Symbole). Kein Fehler in Nightforge.

### Epic Games – offene Tests mit echtem Konto (Stand 28.10.)

Schon geprüft: verbinden, Bibliothek (93 Spiele), laden, spielen (20 Minutes Till Dawn, 60 FPS), deinstallieren in der
App (27.10.); Update & Play, Größe vor dem Download, Civ VI mit DLC laden, abbrechen, deinstallieren samt DLC nur ohne
Fenster über ein Testprogramm (28.10., `claude/stoic-gould-8fba7f`). Noch offen – ersetzt die Prüfliste im ersten Punkt
von „Epic Games“ unten:

- [ ] (ansehen) **Cloud-Spielstände:** ein Spiel mit Epic-Cloud (z. B. A Plague Tale, Control) spielen und beenden – vorher
      „Spielstand wird geholt …“, danach im „Willkommen zurück“ „Dein Spielstand ist bei Epic Games“.
- [ ] (ansehen) **Offline-Start:** WLAN aus, ein installiertes Epic-Spiel starten (startet ohne Anmeldecode; „Offline: Bereit“ /
      „Braucht Internet“ auf der Spielseite stimmt).
- [ ] (ansehen) **Weiterladen nach Neustart:** großen Download starten, Nightforge beenden und wieder öffnen (auch nach einem
      Neustart des Macs) – der Download läuft dort weiter, wo er war.
- [ ] (ansehen) **Tempo und Restzeit** im Download-Panel bei einem großen Spiel; zwei Epic-Downloads hintereinander (der zweite
      wartet, läuft danach von selbst an).
- [ ] (ansehen) **In der App selbst** (bisher nur ohne Fenster): „Wird aktualisiert … 42 %“ im Play-Knopf bei einem Update,
      „Download 12 GB · Auf dem Mac 25 GB“ und „Größe wird geprüft …“ auf der Spielseite, Platz-Sheet bei vollem Mac,
      „Deine Zusatzinhalte: …“ auf der Spielseite.
- [ ] (ansehen) **Ownership-Token:** ein Spiel mit `requires_ot` in `installed.json` laden und starten.
- [ ] (ansehen) **Anmeldung:** „Mit Google/Apple anmelden“ im Epic-Fenster; abgelaufene Anmeldung („Erneut anmelden“ im Banner
      und in Einstellungen › Stores) mit einem echt abgelaufenen Login.
- [ ] (ansehen) **Anti-Cheat:** Destiny 2 oder Century – Play öffnet GeForce Now; Fortnite zeigt „Läuft nicht“, ohne Download.
- [ ] (ansehen) **„Spielen“ blendete OxyRail aus** (siehe unten) einmal von Hand nachstellen.

### Epic Games (Branch `claude/epic-games-d52d35`, Roadmap 0.2, 7.1, 7.2)

- **Mit echtem Konto noch prüfen** (verbinden, laden, spielen gingen am 27.10.): ein Spiel mit Epic-Cloud-Spielständen
  (Abgleich vor/nach dem Spielen, Zeile im „Willkommen zurück“), Deinstallieren, Abbrechen eines größeren Downloads,
  Weiterladen nach einem Neustart von Nightforge, Offline-Start, ein Spiel mit Ownership-Token (`requires_ot`),
  „Mit Google/Apple anmelden“ (öffnet im selben Fenster), Tempo/Restzeit im Download-Panel bei einem großen Spiel,
  in der App selbst (28.10. nur ohne Fenster geprüft, siehe Roadmap 7.2): „Wird aktualisiert … 42 %“ im Play-Knopf, offline
  startet die alte Version, „Download 12 GB · Auf dem Mac 25 GB“ und „Größe wird geprüft …“, Platz-Sheet bei vollem Mac,
  „Deine Zusatzinhalte: …“ auf der Spielseite, zwei Epic-Downloads hintereinander (der zweite wartet, läuft dann an).
- **Doppelt gekaufte Spiele (7.4, Branch `claude/merge-dupes-7-4-b22892`):** Am 28.10. in der App mit der Maus gesehen
  (ARK, Karte, Spielseite, Wechsel Steam ↔ Epic, Größe, Zähler 192). Noch offen: Store-Wahl per Pad, ein Download im nicht
  gewählten Store (Fortschritt auf Cover und Spielseite), Ausblenden/Anheften einer zusammengeführten Karte. ARC Raiders
  stand am 28.10. in keiner der beiden Bibliotheken auf dem Mac.
- **Esc auf der Spielseite, wenn die Suche noch den Fokus hatte** (28.10., gefunden beim 7.4-Test, nicht von 7.4): Die
  Bibliothek bleibt hinter einer Spielseite stehen, ihr Suchfeld behielt den Tastaturfokus – Esc leerte die verdeckte
  Suche, statt zurückzugehen, und Buchstaben (H, P, O …) wären in die Suche getippt worden. **Behoben** im selben Branch:
  Das Suchfeld gibt den Fokus ab, sobald die Bibliothek verlassen wird (`LibrarySearchField`, `onChange(of: route)`).
  In der App geprüft (28.10., 23:10): ⌘F, „ark surv“, Spielseite per Klick, Esc → zurück in die Bibliothek, Suche bleibt.
- **„Spielen“ blendete OxyRail aus** (28.10., Prüfung per Fernsteuerung): Ein Klick auf „Spielen“ startete OxyRail und
  zeigte zugleich „OxyRail ist aus deiner Bibliothek ausgeblendet“. Im Code löst nur der Augen-Knopf oder H das aus;
  vermutlich ein Fehlklick, als das Fenster gerade nach vorne kam. Nicht nachvollzogen – im Auge behalten.
- **Update & Play mit DLCs:** Alle Teile zählen gleich viel – bei Spiel + 1-KB-DLC steht der Balken nach dem Spiel auf
  50 % und springt dann auf 100 %. Besser nach Größe gewichten (legendary schreibt die Größe erst, wenn ein Teil startet).
- **DLCs eines schon wartenden Downloads:** Steht ein Spiel schon in `Epic/downloads.json` (von einem Build ohne DLCs),
  kommen seine DLCs nicht dazu; sie folgen erst mit „Aktualisieren & spielen“. Ältere Builds schreiben `library.json`
  ohne `dlcs` – der neue Build holt sie beim nächsten Abgleich zurück.
- **Reste vom Test am 27.10.:** `Prefix/drive_c/Program Files/Epic Games/MinutesTillDawnxgosd` (12 KB, nur
  dxmt.conf/dxvk.conf) – vor dem Fix 6bd8f20 deinstalliert; kann weg.
- **Wartende Epic-Downloads** zeigen „Download wird vorbereitet …“, solange ein anderer Epic-Download läuft (legendary
  installiert nur eins zugleich). Besser: „Wartet auf <Spiel>“ – braucht einen Wartezustand in `InstallState`.
- **Abbrechen während der Zusatzinhalte** entfernt auch das schon geladene Spiel (Spiel und DLCs sind ein Download).
  Vielleicht: dann nur die DLCs abbrechen und das Spiel behalten.
- **Voraussetzungen der Spiele** (VC++-Pakete usw., `prereq_info` in `installed.json`) überspringt legendary mit `-y`.
  Fehlt etwas, lernt Nightforge es aus `wine.log` (winetricks) – oder den Installer des Spiels einmal unter Wine starten.
- **Nicht dabei:** Spiele, die über EA app oder Ubisoft Connect laufen (ausgelassen), Mac-Versionen
  von Epic-Spielen, Rockstar-Spiele, die `EpicGamesLauncher.exe` als Elternprozess erwarten (legendarys Wrapper-Exe).
- **GeForce Now für Epic-Anti-Cheat-Spiele** nur, wenn das Spiel auch auf Steam ist (GeForce-Now-ID des Steam-Zwillings).
  Fortnite & Co. bekommen „Läuft nicht“ ohne GeForce-Now-Knopf; GeForce Nows Katalog hat `EPIC`-Varianten mit eigener ID.
- **Epic ohne Steam:** Die Ersteinrichtung richtet Engine und Prefix nur zusammen mit Steam ein. Wer nur Epic verbindet,
  sieht die Bibliothek, aber Starten scheitert ohne Engine („Nightforges Engine ist noch nicht installiert“).
- **legendary-Updates:** Komponente ist auf 0.21.1 gepinnt (`components/sources.json`). Der Schnellstart (`PackedApp` in
  `Legendary.swift`) nutzt, wie PyInstallers Starter sich selbst startet (`_PYI_APPLICATION_HOME_DIR` usw.). Vor einem
  Update prüfen, dass ein Aufruf aus dem entpackten Ordner weiter ~0,2 s braucht; sonst fällt es auf 5–16 s zurück.
  Sauberer wäre ein eigener onedir-Build per GitHub-Workflow wie bei den Grafik-Paketen.
- **legendary fragt beim Start** `api.legendary.gl/v1/version.json` ab (Epic-Client-Daten, keine Nutzerdaten) – erst
  nach dem Verbinden. In „Über“ erwähnen oder per `config.ini` abschalten (dann fehlen Epics neue Client-Daten).
- **Alte Schlüssel aufräumen:** `GameIDMigration` lässt „options.570“, „library.hidden“ usw. für ältere Builds stehen.
  In einer späteren Version löschen.
- **Noch offen aus der Roadmap:** Store-Filter in der Bibliothek (2.1, mit Warnsymbol bei Sync-Fehler), „Start through
  <anderer Store>“ im Fehlstart-Sheet (1.2; die Store-Wahl selbst ist mit 7.4 da). „Also add Epic Games“ im ersten Start
  (6.1) entfällt nach Entscheidung des Nutzers (29.10.): Epic verbindet man in Settings › Stores.

### GOG (Branch `claude/gog-7-3-e69c3b`, Roadmap 7.3) – offene Tests mit echtem Konto (Stand 31.10.)

Live getestet am 31.10. mit dem echten Konto (0e017bd): Anmeldung, Bibliothek, ein Mac-Download und Spielen klappen. Am
besten weiter im leeren Test-Home (`build/fh`), damit Steam/Epic des Nutzers nicht dazwischenfunken.

- [x] **Anmeldung:** GOGs Seite auf Deutsch, Fenster schließt von selbst, `auth.log` „ended with 0 / answer: credentials“,
      `.runs-packed` angelegt. (Erster Versuch mit a6a2899 scheiterte: gogdl 1.4.0 läuft nicht aus dem entpackten Ordner,
      Roadmap 7.3.) Offen: Zwei-Faktor, Kontoname als Tooltip. Vor dem nächsten Live-Test `tests/GOGTest/run.sh` – mit
      installiertem gogdl startet es das echte Programm.
- [x] **Bibliothek:** 7 Spiele, keine DLCs; Control und The Evil Within 2 mit Epic zu einer Karte zusammengelegt (193 → 198).
- [x] **Mac-Version laden und spielen:** „A New Beginning: Final Cut“, 3,9 GB in ~3 Min. (~21 MB/s), keine gogdl-Reste;
      startet als Mac-App (x86_64 unter Rosetta), „Willkommen zurück“ mit GOG-Cloud-Zeile, danach Platz 1 auf der Startseite.
- [ ] (ansehen) **Nachgebessert, nachprüfen:** „Zuletzt gespielt gerade eben“ statt „in 0 Sekunden“; die Cloud-Zeile in „Willkommen
      zurück“ bricht um (bis 2 Zeilen); im Download-Panel Fortschritt und Tempo/Restzeit in zwei Zeilen; eine GOG-Größe
      „Herunterladen“ vor und während des Downloads und im Panel (die Download-Größe, nicht gogdls Installations-Bytes).
- [x] **Weiterladen** nach Beenden und Neustart von Nightforge (Mafia II, 8,4 GB, deutsch).
- [x] **Doppelt:** Control und The Evil Within 2 als eine Karte EPIC + GOG.
- [ ] (ansehen) **Ein Windows-Spiel – Mafia II (Classic), 1816059595:** Der erste Start (0e017bd) scheiterte an „PhysX SDK not
      initialized“ – Galaxys Abhängigkeiten fehlten. Seit dem Fix (Roadmap 7.3, `GOGRedist`) prüfen: vor dem ersten Start
      „Windows-Bausteine für Mafia II werden eingerichtet …“ mit „Visual C++ Redist 2017“, „NVIDIA PhysX Legacy“,
      „NVIDIA PhysX“ darunter, **kein** Installer-Fenster; `GOG/Redist/__redist/` mit MSVC2017, PHYSXLEGACY, PHYSX, ISI
      (kein DirectX); `Prefix/gog-redist.json` mit den drei und `products` 1816059595; `GOG/Logs/redist.log` mit Exit 0
      je Installer und dem Installationsskript. Dann startet das Spiel ohne PhysX-Fenster (Grafik-Leiter,
      Erstsekunden-Prüfung, Prozess über `\GOG Games\`). Ein zweiter Start richtet nichts mehr ein.
      Live 31.10. (557c2c2): Redists liefen alle (VC_redist 2017 endet mit 102 = 1638 „neuere Version da“, v14 14.51 ist im
      Prefix – zählt richtig als installiert). Mafia II endet dann aber nach 6 s: DXVK-d3d9 bekommt unter winecx kein Gerät
      („DxvkAdapter: Failed to create device“, MoltenVK ohne `geometryShader`/`shaderCullDistance`, siehe oben bei L4D2).
      Seit dem Fix danach: Die alte Bestätigung (ohne Bild-Nachweis) gilt nicht mehr, der Start wird beobachtet und geht nach
      dem Grafikfehler von selbst auf WineD3D – und seit danach beginnt die D3D9-Leiter unter winecx ohnehin mit WineD3D.
      1.11. (TV-Build, nur der TV): Der WineD3D-Start endete nach ~14 s, zwei DXVK-Fehlerzeilen im geteilten Log ließen
      Nightforge ihn als Grafikfehler beenden und auf DXVK weiterschalten (scheitert immer). Behoben: DXVK-Zeilen zählen nur
      auf DXVK, D3D9 unter winecx nur WineD3D. Offen für die TV-Session: `videoconfig.cfg` steht auf 1512×982 Vollbild
      (`0 0 1512 982 1 0 0 1`), den Modus hat der TV nicht – DXVK loggte unter KosmicKrisp um 00:20 genau das
      („D3D9: EnterFullscreenMode: Failed to change display mode“).
      Prüfen: Start mit WineD3D ohne Zutun, kein „Läuft super“ vorher;
      bestätigt erst nach 3 Min. Laufzeit (WineD3D loggt keine Bilder); „Willkommen zurück“ › „Nicht gut“ › gleich „Fertig“
      (oder ×, Esc, B) lässt `rating.gog.1816059595` stehen.
- [ ] **Mafia II ruckelt, der Ton klingt doppelt (WineD3D, 31.10.).** Befunde, Belege und Testanleitung in den
      Notizen der Mafia-II-Sitzung (`mafia-ii.md`).
      - Bis jetzt bekam kein GOG-Spiel ein Profil: Der Start fragte nur Steam-IDs ab. Jetzt gilt „gog.<Produkt-ID>“ in
        `profiles.json`. `mac.json` nennt die GOG-Ausgabe beim Steam-Zwilling (`"gog": ["1816059595"]` bei 50130).
      - Ton: FMOD Ex steckt fest im Programm und gibt unter Windows 10 über WASAPI aus. EAX und OpenAL gibt es nicht im
        Prefix. Die Lautsprecher kommen vom System (MacBook: Stereo, 48 kHz), der Mixer läuft mit 44,1 kHz.
      - Live-Test 31.10. 23:00, ohne Compiler daneben:
        - Das Profil greift, Mafia II startet direkt mit WineD3D.
        - Das Menü klingt sauber. Das Echo im Spiel ist weg, aber Knacken und Aussetzer bleiben.
        - CPU: Menü ~120 %, im Spiel 230–440 %, und dabei zwei Threads mit je ~95 %. Kaum GPU-Last.
        - APEX war schon aus. APEX an ändert nichts, und `windowsVersion: winxp` (DirectSound statt WASAPI) auch nicht.
        - Ausgabeweg und PhysX sind damit ausgeschieden.
        - Folgetest 23:15: Schatten Niedrig, Geometrie Niedrig, AO aus. Kein Unterschied beim Knacken, im Spiel
          weiter 250–460 %, Threads bei 97/88/88/45 %. Die Hebel im Spiel sind damit ausgeschöpft.
        - Für 0.3.0 bleibt Mafia II auf WineD3D: Das Echo ist weg, das Knacken bleibt. Der Weg ist DXVK auf
          KosmicKrisp (Session kosmickrisp-dx9).
      - Ursache, aus winecx gelesen: Mafia II ist ein 32-Bit-Spiel und läuft im neuen WoW64 (winecx hat kein
        `i386-unix`). Jeder OpenGL-Aufruf von WineD3D wird übersetzt. `opengl32.so` kopiert gemappte Puffer um
        („Copying %#zx from wow64 buffer“) und schaltet `GL_ARB_buffer_storage` ab („Disabling … on wow64“).
        Dazu kommt Apples OpenGL unter Rosetta. Das passt zu zwei vollen Threads: Spiel-Thread und WineD3Ds CS-Thread.
      - Ausweg: DXVK über Vulkan. winevulkan braucht für 32-Bit-Spiele `VK_EXT_map_memory_placed`. KosmicKrisp hat es,
        bei MoltenVK ist es offen (Karte „DXVK auf KosmicKrisp“).
      - WineD3D selbst bietet keinen Hebel:
        - `csmt` bleibt an, aus legt beide Threads auf einen.
        - `MaxVersionGL`: WoW64 deckelt bei 4.3, Apple liefert 4.1.
        - `VideoMemorySize` und `strict_shader_math` betreffen die GPU.
        - `OffscreenRenderingMode` gibt es in winecx' wined3d nicht mehr.
        - Eine Bildratengrenze hat WineD3D nicht, das Spiel kennt nur VSync. 60 statt 120 Hz hilft nur, wenn das Spiel
          über 60 FPS kommt.
      - `profile.dat`: Bitfolge, LSB zuerst, mit 32-Bit-Prüfsumme 8 Bytes vor dem Ende (kein CRC32, Adler oder Summe).
        - APEX an statt aus setzt die Bits 39337 und 39370, gleich nach den vier Lautstärken (1.0f).
        - Schreiben kann Nightforge sie nicht. Seit dem Folgetest ist das für Mafia II auch nicht mehr nötig.
- [x] (erledigt: Sources/Nightforge/GOGStore.swift:528 (tookWindowsVersion), geprüft 20.12.) **Mac-Version, die GOG nicht übers Content-System liefert** oder 32-Bit ist: die Windows-Version muss kommen (Toast).
- [x] **Deinstallieren** (A New Beginning: Ordner weg, Karte, Spielzeit und Bewertung bleiben), **Abbrechen** (Dishonored 2:
      nach 3 s kein gogdl mehr, Ordner weg, `downloads.json` leer) – live 31.10. (159acfa). Danach behoben: kein
      „Spielordner im Finder zeigen“ mehr ohne Ordner (`Game.hasFolder`).
- [ ] (ansehen) **Update & Play** (ein Spiel mit neuerem Build oder später gekauftem DLC; danach läuft das Installationsskript neu),
      **Cloud-Spielstände** (Upload nach Mafia II live 31.10. ✓, `saves.json` aktualisiert), **Offline-Start**.
- [x] **Laufwerk:** auf USB-Stick installiert (`/Volumes/Spiele test/Nightforge Games/GOG Games/`), von dort gespielt, ohne
      Stick „Schließe Spiele test an“ – live 31.10. Danach behoben: Die Kennzahlen sagen „Auf Spiele test · 4,11 GB“ statt
      „Herunterladen · bis zu 4,11 GB“ (alle Stores).
- [x] **Abgemeldet:** „GOG hat dich abgemeldet“ und „Erneut anmelden“ mit umbenannter `auth.json` – live 31.10. Erst nach
      einem Neustart: „Neu einlesen“ (⌘R) fragte die Stores nicht. Danach behoben (`rescan()` mit `refreshStores(force: true)`).
- [x] **Steam-Wechsel:** nach Valheim (Steam für Mac) startet Mafia II, an beiden Steams ändert sich nichts – live 31.10.

Bekannte Lücken (bewusst, siehe Roadmap 7.3):
- Keine Mac/Windows-Wahl in den Optionen eines GOG-Spiels (Automatisch = Mac zuerst). Ist eine Mac-Version zwar
  64-Bit, läuft aber schlecht, gibt es noch keinen Weg zur Windows-Version außer Deinstallieren + Datei `GOG/mac-unfit.json`.
- Galaxys Abhängigkeiten: DirectX (June 2010) und .NET Framework 3.5–4.7.2 laufen bewusst nicht (winecx hat DirectX
  eingebaut; für .NET Framework kommt Wine Mono). Alte v1-Builds: ihre `support_commands` laufen nicht, nur ihre Redists.
- Controller-Unterstützung kennt nur Steam: Ein Spiel nur von GOG (oder Epic) hat keine Angabe – auf der Bühne sagt
  „Für den Anfang“ dann nichts über den Controller (statt „Gespielt wird mit Maus und Tastatur“), und der Controller-Filter
  findet es nicht. GOGs `api.gog.com/v2/games/<id>` nennt `controller_support` unter den Features – ein Abruf pro Spiel.
- Läuft ein Windows-Spiel von GOG (oder Epic), lehnt Nightforge den Start einer Steam-Mac-Version ab („… braucht Steam“).
  Das GOG-Spiel braucht Steam nicht, aber das Stoppen der Windows-Steam kann die Wine-Sitzung beenden, in der es läuft
  (`Engine.stopSteam` → `stopAll`). Zulassen hieße: Steam für Mac meldet die Windows-Steam ab, ohne sie zu stoppen – und
  ein späterer Neustart der Windows-Steam (`restartStuckSteam`) darf dann das laufende Spiel nicht treffen. Text stimmt nicht.

### Suche über alle Stores (Zweig `claude/zen-wozniak-b16b21`, für 0.3.2)

- **Vor dem Release:** Der Nutzer entscheidet über GOGs Nutzungsbedingungen (die gemeldete Klausel zu automatisiertem
  Zugriff ist unbestätigt). Abschalten geht an einer Stelle: `GOGStore.search`.
- **Battle.net:** `claude/battlenet-032` war beim Bau nicht auf `main`. Nach dem Merge dort `search` aus der Titeltabelle
  in `BattleNetLibrary.swift` ergänzen, ohne Netz.
- **Kontextmenü:** `GameContextMenu` sagt bei GOG-Treffern noch „Im Steam-Store ansehen“ (die Session `schnellmenue`
  arbeitet dort). Nach deren Merge `game.provider.viewInStore` nehmen und den Text „View in Steam Store“ streichen.
- **Live prüfen:** Treffer von GOG im Raster, Doppel-Karte mit „Auch im GOG-Store“, Epic-Link. Bisher nur Testreihe und Build.

### Trackpad-Gesten (Branch `claude/musing-haslett-71514d`, Roadmap 5.5)

Mit zwei Fingern am 28.10. am echten Trackpad geprüft. Offen:

- **Vor und Cover-Größe gibt es nur am Trackpad.** Die Roadmap-Regel will für jede Aktion einen Tasten- und einen
  Controller-Weg. Möglich wären ⌘[ / ⌘] wie in Safari und ⌘+ / ⌘− für die Cover (`InputRouter.handleKey`,
  `CoverSize.current`), am Pad vielleicht R3 für die Größe.
- **Drei Finger** (`swipe(with:)`) sind nicht ausprobiert, weil beim Nutzer drei Finger zwischen Vollbild-Apps wechseln.
  Die Richtung (`deltaX > 0` = zurück, wie WebKit) ist ungeprüft.
- **macOS 14:** Die Leiste meldet ihre Ränder erst ab macOS 15 (`onScrollGeometryChange`). Unter 14 geht über der Leiste
  nie vor, daneben schon. Nicht auf 14 ausprobiert.
- **Zurück zur Startseite:** Beim Mitgleiten scheint nur die Bibliothek durch (sie liegt schon hinter einer Spielseite).
  Die Startseite erscheint erst am Ende mit dem Überblenden. Sie dahinter vorzurendern wäre schöner.

### Größere Schrift (Branch `claude/larger-text-2-5-2d1360`, Roadmap 2.5)

Nur offscreen gerendert (echte Views, Deutsch und Englisch, aus und an, 1512 × 900 und 980 × 640). Ausgeschaltet
pixelgleich mit vorher, außer den Korrekturen unten. In der echten App prüfen:

- **Umschalten im laufenden Betrieb:** Werden in Einstellungen › Allgemein sofort alle Texte größer, auch im offenen
  Sheet und hinter ihm, ohne dass das Sheet zugeht?
- **Kleines Fenster (980 × 640), Schalter an:** Startseite (runde Knöpfe unter „Spielen“), Spielseite (Logo wird
  kleiner, Knöpfe in zwei Zeilen), Bibliothek (Suchfeld-Hinweis ganz lesbar), Download-Panel, Hinweisleiste mit
  verbundenem Controller (Akku-Pille links) – nicht gerendert.
- **Erster Start unter ~680 pt Fensterhöhe:** Anmeldung (mit QR-Hinweis) und Ergebnis scrollen jetzt, statt die obere
  Leiste hinauszuschieben (die Anmeldung tat das bei 640 pt schon ohne größere Schrift). Holt der Pad-Fokus den Knopf
  am Ende ins Bild? Stört der Scrollbereich das Wischen mit zwei Fingern nicht?
- **Einstellungen und Dialoge im kleinen Fenster** (Nachbesserung nach dem Live-Test, beide Schriftgrößen): Das Sheet
  ist höchstens Fensterhöhe − 40 pt hoch (bei 980 × 640: 568 statt 727/771), Kopf und Tabs stehen, das Formular scrollt.
  Scrollt das Trackpad im Sheet das Sheet und nicht die Bibliothek dahinter? Holt der Pad-Fokus in Allgemein „Größere
  Schrift“ und „Bewegung reduzieren“ ins Bild? Dasselbe im Platz-Dialog (viele Spiele) und in „… ist nicht gestartet“.
  Bei 1512 × 853 bleibt alles wie vorher (771 < 781). Die Werte der System-Popups (Sprache, Nach dem Start) bleiben
  13 pt – wirkt das störend?
- **Bibliothek bei 980 × 640:** Steht das gewählte Spiel in der ersten Reihe, bleibt „Installiert“ mit vollem Abstand
  unter den Filtern, auch nach Spielseite → Esc und nach Pinch auf eine andere Cover-Größe.
- **Spielseite mit vielen Hinweisen** (Kompatibilität, Akku, Low Power Mode, Versionen) bei 640 pt Höhe war schon vorher
  zu hoch und wird mit größerer Schrift höher. Nächster Schritt wäre, dass sie scrollt wie der erste Start.
- **Nicht gerendert:** Controller-Test mit echtem Pad, Epic-Anmeldehinweis und Sync-Banner, leere Bibliothek,
  Store-Wahl (7.4), Hinweise aus der Spielanalyse, Steam-für-Mac-Fortschritt, „Willkommen zurück“ mit Cloud-Zuständen.

## Ideen für später

- **Tastatur für den Controller auch außerhalb von Nightforge** (der Nutzer, 21.11.2026, in der Live-Runde, nachdem
  „Touchpad als Maus“ den ganzen Mac bedienbar machte: „was echt cool wäre … bildschirmtastatur von nightforge
  auserhalb von nightforge für eine schnelle browser suche oder so“). Was es schon gibt: die Tastatur ohne Ansicht
  (`PadKeyboard`), das Lesen des Pads mit einem anderen Programm vorn (`shouldMonitorBackgroundEvents`), das Recht
  „Bedienungshilfen“ für Klicks (dasselbe Recht deckt getippte Zeichen), Fenster über fremden Programmen (Vorhang,
  Overlay). Was fehlt: ein schwebendes Fenster für die Tastatur, das dem Programm vorn den Fokus lässt; getippte
  Zeichen als Tastendrücke an das Feld vorn schicken; ein Knopf, der sie außerhalb öffnet und schließt; Regeln, wann
  sie nicht aufgeht (Spiel vorn, Overlay, Vorhang, Frage von macOS). Heute schließt sie, sobald Nightforge nicht vorn
  ist (`PadRules.keyboardStays`). Erst ein Board (wie sie über einem fremden Programm aussieht, welcher Knopf),
  dann bauen. Kandidat für 0.3.4.

- **Mauszeiger blitzt beim Spielstart kurz auf** (Nutzer, 1.11.: „detailarbeit für irgendwann mal“): Mit dem
  Pad bleibt der Zeiger im Ladebildschirm, im Spiel, nach „Zum Spiel wechseln“ und beim Beenden weg (TV-Zweig
  72a8432, live bestätigt). Nur im Ladebildschirm ist er einen Moment zu sehen, bis `hidePointerOverGame` greift,
  wenn das Spiel nach vorn kommt. Kandidat: das Verstecken schon beim Übergeben an das Spiel.
- **Tab „Entdecken“** (Nutzer, 31.10.; noch nicht anfangen): neben „Startseite | Bibliothek“ ein dritter Tab, in dem man
  durch Steam, Epic und GOG stöbert und neue Spiele findet.
  - Was Nightforge dabei besser kann als die Stores selbst: Jedes Spiel trägt gleich die Einschätzung für **diesen
    Mac**, also Mac-Version, „läuft wahrscheinlich“ über Wine, Anti-Cheat blockiert oder nur über GeForce Now.
    Dazu ein Filter „Läuft auf meinem Mac“.
  - Inhalte: Angebote, Neu und beliebt, „ähnlich wie deine meistgespielten“, kostenlose Spiele (Epic-Gratisspiele).
    Gekauft wird im Store selbst (Browser oder Store-Seite), danach taucht das Spiel von selbst in der Bibliothek auf.
  - Anfangen bei `StoreSearch` (heute nur Steam), Steams store-browse-API und den Store-Treffern aus dem
    Spielinfo-Design (Zweig `claude/game-metadata-a2cee0`, Commit 91d10a7), `Compatibility.rate` für die Einschätzung.
  - Ganz mit dem Controller bedienbar, wie Startseite und Bibliothek.

- **Mehr Infos pro Spiel („Über das Spiel“)** (Wunsch des Nutzers, 31.10.: „kurze Spielbeschreibung usw.“).
  Recherche und Entwurf mit Bildern liegen in `docs/ENTWURF-SPIELINFOS.md` (Branch `claude/game-metadata-a2cee0`).
  Der Nutzer hat am 31.10. entschieden (alle vier Empfehlungen). In Arbeit seit 31.10. (für 0.3.0) in zwei Abschnitten
  (A: Daten, Filter, Bibliothek; B: Spielseite), jeder mit eigenem Live-Test.
  - **Pad auf der Spielseite (TV-Test 1.11.)**: Es scrollte nicht weich, sprang von Punkt zu Punkt und kam nicht bis unten.
    Behoben: Fokuswechsel scrollen weich mit (Platz für die Spielleiste), ↓/↑ hinter dem letzten/ersten Bedienelement
    scrollen seitenweise bis ans Ende, der rechte Stick scrollt stufenlos (alle Seiten mit Scrollbereich), der Rahmen
    beginnt auf „Spielen“ statt auf den Screenshots. Noch am TV zu prüfen.
  - **Nachbesserung nach dem ersten Live-Blick (31.10. nachts)**, Variante 1 nach Wahl des Nutzers: Beschreibung nur einmal
    (unten), feste Spielleiste beim Scrollen, ruhiges Raster mit zwei Karten, deutsche Beschreibung und Screenshots von GOG,
    wo Steam keine hat. Noch ohne Live-Test.
  - **Abschnitt B gebaut (31.10.)**: Die Spielseite scrollt. Oben 2 Zeilen Beschreibung (weichen im kleinen Fenster),
    unten „Über das Spiel“ mit Screenshot-Leiste, Großbild (← → / Pad, Esc/B/A/Return schließt), Genres, Spielmodi und
    der Karte „Auf einen Blick“. Neu: `GameAbout.swift`. Altersfreigabe: Steam liefert sie je Land, in Österreich PEGI
    (No Man's Sky hat dort keine), in Deutschland USK. Noch ohne Live-Test: Prüfliste „Live-Test B“.
  - **Abschnitt A gebaut (31.10.)**, Branch `claude/game-metadata-a2cee0`; noch ohne Live-Test. Prüfliste: „Live-Test A“ in
    `docs/ENTWURF-SPIELINFOS.md`. Neu: `GameInfo.swift`, `GameInfoStore.swift` (Cache `GameInfo/known.json`),
    `LibraryFilterRow.swift`. Offen für den Live-Test: Ein Epic-/GOG-Spiel mit Steam-Profil zeigt jetzt dessen
    „Läuft super“, der Start nimmt das Profil aber weiter nur über die eigene Steam-App-ID (`ProfileStore.profile(for: appID)`).
    Ob das Steam-Profil auch beim Start gelten soll, je Spiel prüfen.
  - Zusatzauftrag (31.10.): Store-Filter „Alle Stores ▾“ und eine einfachere Filterzeile (Sortier-Chip, „Filter ▾“-
    Panel, aktive Filter als Chips, die Suche lässt die Filter ruhen). Entwurf und Bilder 8–13 im selben Dokument.
  - Store-Treffer der Suche: Sie zeigen auch Spiele, die man schon bei Epic oder GOG hat. Neue Steam-Apps zeigen nur
    ein Platzhalter-Cover (Bilder liegen unter einem Hash-Pfad, `ArtworkStore.remoteURLs` findet sie nicht). Namen
    enthalten `&amp;`. Alles drei kommt in Phase 2.
  - Dazu gehört dieser Fehler: Die Filter „Controller“ und „Läuft super“ greifen nur bei Steam-Spielen. Epic- und
    GOG-Spiele sind immer „keine Controller“ (Overcooked! 2 von Epic zeigt „Maus & Tastatur“), und
    `compatibility(of:)` sucht Profile nur per Steam-App-ID. Die Lösung ist dasselbe Spiel auf Steam: Epic-AppName
    oder GOG-ID → GamesDB → Steam-App-ID, sonst ein genau gleicher Name.

- **Echte Speicherverwaltung unter Einstellungen › Speicher** (Nutzer, 31.10.; seit 8.12. freigegeben, gebaut auf
  `claude/speicher-vorbereiten-04`, noch nicht live gesehen):
  - Schon länger gebaut: Ein frisch eingesteckter, leerer Stick taucht auf, mit Balken, Platz, Format und Urteil,
    **oben** direkt unter der Mac-Platte (`ExternalDrive.withGames` in `ExternalDrives.swift`,
    `DriveCheck.verdict`/`note`, `SettingsView.swift` › Speicher).
  - Gebaut (8.12.): Toast „„<Name>“ eingesteckt“ mit Knopf „Für Spiele vorbereiten“ (`DriveHints.pluggedIn`, nur beim
    Einstecken, höchstens zweimal je Laufwerk-Kennung, nicht bei Spiel/Ersteinrichtung, Netz, Abbild, Time Machine,
    schreibgeschützt, FAT32, Laufwerken mit Ordner), Zeile mit Knopf „Für Spiele vorbereiten“ am Laufwerk in Speicher
    (legt nur `Nightforge Games` an; nichts formatiert, gelöscht, umbenannt), Zeile bei USB 2 (`DriveSpeed`, ohne
    Messlauf). Regeln in `DrivePrepareRules.swift`, Test `tests/DrivePrepareTest/`. Bewusst nicht gebaut: Umwandlung
    nach APFS (bleibt Sache des Nutzers, Festplattendienstprogramm). Offen: live prüfen, USB-Erkennung an echtem Stick.
  - Ursprünglicher Wunsch (der Ausgangsbefund darunter ist damit überholt):
  - Heute zeigt der Tab ein Laufwerk nur, wenn Spiele oder ein Ordner `Nightforge Games` darauf liegen
    (`StorageSettings.drives`). Ein frisch eingesteckter, leerer Stick taucht nicht auf.
  - Ziel:
    - Nightforge erkennt einen neu eingesteckten Stick oder eine Platte.
    - Ein kleines Pop-up (Toast) „„Spiele test“ eingesteckt · Für Spiele vorbereiten“ führt direkt zu
      Einstellungen › Speicher.
    - Dort stehen alle Laufwerke mit Platz und Format, **oben** direkt unter „Macintosh HD“, ohne Scrollen
      (Nutzer: wer eine externe Platte dabeihat, will den freien Platz sofort sehen). Heute steht ein
      angeschlossenes Laufwerk erst unter der Spieleliste des Macs.
    - „Vorbereiten“ prüft das Format: exFAT und FAT32 taugen nicht (keine Rechte und Links, FAT32 max. 4 GB pro
      Datei), NTFS ist auf dem Mac nur lesbar. Dafür erklärt es, was zu tun ist, und bietet an, das Laufwerk in
      APFS umzuwandeln. Löschen nur nach ausdrücklicher Bestätigung, mit Hinweis, dass alles darauf verloren geht.
    - Danach legt es `Nightforge Games` an.
  - Dazu gehört ein Hinweis bei langsamen Laufwerken (USB-2-Sticks): „Spiele starten von hier spürbar
    langsamer“, gesehen am 31.10. mit A New Beginning auf „Spiele test“.
  - Anfangen bei `ExternalDrive` (Format steht schon in `format`), `DriveLibrary`, `StorageSettings`, `Toasts`.

- **Von steamac lernen** (github.com/fxgl/steamac, Apache-2.0, angeschaut am 31.10.; noch nicht anfangen):
  - steamac lässt Valves ARM64-SteamOS in einer VM laufen. Spiele laufen dort über Proton und FEX, die Grafik geht den
    Weg Vulkan → Venus → virglrenderer → MoltenVK/KosmicKrisp → Metal. Den Weg übernehmen wir nicht: Er bringt zwei
    Übersetzungsschichten mehr und einen festen RAM-Anteil für die VM. Außerdem braucht er ein Disk-Image von bis zu
    150 GB und eine zweite Steam-Anmeldung. Mac-Versionen, Epic und GOG gibt es dort nicht, und Anti-Cheat sperrt VMs.
    Ihre eigenen Zahlen belegen den Aufwand: Death's Door läuft mit 41 FPS über den Vulkan-Weg und mit 117 FPS über
    DXMT direkt auf Metal (M1 Max).
  - Einzelne Ideen, die sich lohnen könnten:
    - Neue Standard-Tonausgabe sofort übernehmen (steamac 1.9). Passt zum HDMI-Ton im TV-Modus.
    - Eine ruhige Karte „Wird vorbereitet …“, wenn ein Spiel beim ersten Start Shader baut und das Bild steht
      (steamac zeigt „Still working…“, wenn die GPU 2 s lang nichts tut).
    - Das Limit für offene Dateien beim Start anheben. Bei steamac verloren Spiele sonst nach einer Weile die GPU
      (1.7.6). Prüfen, ob Wine und MoltenVK bei uns dasselbe trifft.
    - Steam-Anmeldung per QR-Code mit der Steam-App auf dem Handy, für das Sofa ohne Tastatur. Prüfen, ob Steams
      Anmeldefenster den Code bei uns zeigt, und in der Einrichtung darauf hinweisen.
    - KosmicKrisp ist dort auf macOS 26+ der Standard. Unsere früheren Ergebnisse (Caretaker-Demo) mit neuen
      Versionen nachprüfen.

- **Spiele automatisch aktuell halten** (Nutzer, 31.10., nach den laufenden Merges angehen, vorher recherchieren):
  - Heute:
    - **Steam (Windows):** Nightforge setzt `AutoUpdateBehavior 0` (immer aktuell). Steam lädt Updates aber nur, solange es
      läuft, also solange Nightforge offen ist (`scheduleSteamShutdown`), und verschiebt sie nach eigenem Plan.
      OxyRail hatte am 31.10. „Update delayed for 12165 secs“.
    - **Epic und GOG:** Updates nur über „Aktualisieren & spielen“ (`updateEpic`, `beforeGOGStart`).
    - **Steam für Mac:** läuft nur während eines Mac-Spiels.
  - Folge: Nach ein paar Tagen Pause wartet man auf dem Sofa erst auf ein Update.
  - Ziel wie bei einer Konsole:
    - Solange Nightforge offen ist, Updates im Hintergrund holen, eins nach dem anderen. Steam sofort statt
      verzögert; Epic und GOG über legendary bzw. gogdl selbst.
    - Pause, solange ein Spiel läuft. Nur am Netzteil (`ChargerCheck`). Der Mac bleibt wach wie bei Downloads.
    - Auf der Startseite ruhig sichtbar machen („3 Spiele wurden aktualisiert“). „Aktualisieren & spielen“ bleibt als
      Rückfall.
    - Standardmäßig an, höchstens ein Schalter in den Einstellungen.
  - Erst klären: Wie bringt man Steam zuverlässig zu einem sofortigen Update, ohne das Spiel zu starten?
    Kandidaten: Steams Update-Fenster in `config.vdf`, `ScheduledAutoUpdate`, Konsolenbefehl `app_update`.
    Mit Belegen, keine Experimente am echten Konto des Nutzers ohne Absprache.
  - **Epic und GOG gebaut am 8.12.** (`claude/plan04-0712-04`; `BackgroundUpdates.swift` Planer und Läufer,
    `BackgroundUpdatesModel.swift` Anbindung, `tests/BackgroundUpdatesTest`). Schalter in Einstellungen › Allgemein
    „Epic- und GOG-Spiele aktuell halten“, **ab Werk aus**, bis der Nutzer es live gesehen hat.
    - Fragt die Stores beim Einschalten bzw. Start und alle 6 h, aktualisiert eins nach dem anderen (zuletzt gespielt
      zuerst) über dasselbe `update` wie „Aktualisieren & spielen“.
    - Wartet bei: Spiel oder Start (danach 2 min), Download des Nutzers, Akku oder schwachem Netzteil, Stromsparmodus,
      Hotspot/Datensparmodus/offline, offenen Optionen, Einstellungen oder Schnellmenü, Verschieben, Deinstallieren,
      offener Spielseite desselben Stores. Unter 10 GB frei lädt es nichts. Beim Beenden endet das Update mit.
    - Zu sehen im Ring der Kopfleiste und seiner Liste (seit 21.12., vorher eine Zeile auf der Startseite).
    - **Risiko, offen:** Wird ein Update abgebrochen und das Spiel dann **offline** gestartet, startet es wie bei
      „Aktualisieren & spielen“ ohne Update, auch wenn schon Dateien getauscht sind. Ob ein halb aktualisiertes Spiel
      dann läuft, ist nicht geprüft.
    - Ein hängender Download (auch von Steam) hält die Updates an, solange er läuft.
    - **Live prüfen** (nur mit wirklich wartendem Update): (1) Schalter an, Netzteil: im `wine.log` „Background
      update: … begins“, auf Home die Zeile, am Ende „updated“. (2) Während des Updates ein Spiel starten: „called
      off“, kein legendary/gogdl mehr in `ps`, das Spiel startet normal. (3) Genau das aktualisierende Spiel starten:
      „Aktualisieren & spielen“ macht weiter, wo es stand. (4) Währenddessen etwas herunterladen: der Download beginnt
      nach wenigen Sekunden. (5) Nightforge beenden: kein legendary/gogdl bleibt übrig. (6) Netzteil ziehen: Pause.
  - **Steam (Windows) gebaut am 20.12.** (`claude/backlog-b-04`; `SteamUpdates.swift`, Anbindung in `BackgroundUpdates.swift`,
    `BackgroundUpdatesModel.swift`, Test `tests/BackgroundUpdatesTest`), nur mit eingeschaltetem Schalter (der heißt jetzt
    „Epic-, GOG- und Steam-Spiele aktuell halten“, ab Werk aus):
    - `SteamAutoUpdate.immediate`: ersetzt in einem Manifest nur den Wert „0“ von `AutoUpdateBehavior` durch „2“, kein anderes
      Byte; „1“, „2“, „3“, fehlender oder doppelter Schlüssel, nicht sauber lesbare Datei, schreibgeschützte Datei: unverändert.
    - `SteamAutoUpdate.undated` (21.12., `claude/steam-appinfo-04`): setzt dazu einen noch kommenden Termin in `ScheduledAutoUpdate`
      auf „0“ bei jedem Spiel auf „2“, auch ohne offenes Update (der Termin überlebt sein Update und hält das nächste auf; `justSet`
      entfällt). Ein abgelaufener Termin,
      „1“, „3“ und angehaltene Spiele (`StateFlags` 512, auch ihr `AutoUpdateBehavior`) bleiben, wie sie sind. Protokoll:
      „Updates: Steam's later update date set to 0 for N games, before Steam starts“.
    - Angewendet in `Engine.startSteam`, nur im Zweig „Steam läuft sicher nicht“ (neben `SteamProgram.apply`), auf alle Bibliotheken
      aus `libraryfolders.vdf` ohne die von Steam für Mac, atomar. Kein eigener Neustart. `requestDownload` schreibt weiter „0“
      (bei ausgeschaltetem Schalter wie vorher; bei eingeschaltetem setzt der nächste Start es auf „2“).
    - Das Wann: `BackgroundUpdater` gibt Steam nach dem Tor des Planers (`UpdatePlanner.pause`, wie Epic/GOG) eine Runde
      (`SteamUpdateRound`): schläft Steam (SteamOnDemand), wird es geweckt (`wakeSteam`), 10 min für seine eigene Nachschau gehalten,
      solange Steam wirklich lädt (Manifest `StateFlags` 1030) bis höchstens 6 h – eine Lücke von unter 10 min zwischen zwei Spielen
      reißt die Runde nicht ab; ein Update, das nur wartet, hält sie nicht länger als die 10 min (21.12., `claude/steam-appinfo-04`;
      vorher hielt eines, das Steam auf den 24.12. verschoben hatte, sechs Stunden und sperrte Epic/GOG). Nachschau alle 6 h, bei
      wartendem Update stündlich. Nicht als wartend zählt, was Steam nicht von selbst lädt: angehalten (`StateFlags` 512),
      kein Platz (`UpdateResult` 12), „nur beim Start“ (`AutoUpdateBehavior` 1), auf einen noch kommenden Termin
      (`ScheduledAutoUpdate`) verschoben. Den Mac hält die Runde nur wach, solange Steam
      lädt (`SteamAutoUpdate.standing`, 20.12., `claude/backlog-funde-04`). Epic/GOG kommen erst, wenn Steams Runde zu ist (immer nur einer). Schließt das Tor, endet
      die Runde, Steam geht nach der gewöhnlichen Schlafregel, nichts wird beendet. Steam für Mac offen oder ein Mac-Spiel/-Download:
      Windows-Steam wird nicht geweckt. Protokoll: Zeilen „Updates: Steam …“.
    - **Befund aus `content_log.txt` (20.12., dieser Mac):** Steam verzögert Updates bei „0“ tatsächlich lange: 105 Zeilen „Update
      delayed for N secs“, N bis 878 817 s (10 Tage), viele 2–10 Tage; in der Planerzeile steht „Priority Auto Update“ (47×)
      oder „Priority First“ (38×, nach Spielen oder Wunsch), „update started“ 39×, meist Minuten nach einer solchen Zeile, auch
      mit noch laufender Verzögerungsanzeige. Alle drei Manifeste dort haben „0“; **ein Manifest mit anderem Wert gibt es nicht,
      die Wirkung von „2“ ist also hier nicht belegt** (nur der UI-Text und Forenberichte). Der Plan ist durch das Protokoll
      nicht widerlegt, aber T1 aus `updates.md` bleibt zu tun (`docs/LIVETEST-0.4.md`, A6).
    - **Befund live (21.12., `content_log.txt` und Manifeste, nur gelesen):** „2“ hebt einen Termin nicht auf, den Steam schon
      eingetragen hat. Nach dem Steam-Start um 01:31 standen zwei Spiele auf „2“ mit offenem Update und künftigem Termin; beide lud
      Steam nicht. Das eine kam 3 s nach seinem Termin von selbst (Termin 01:53:33, „scheduler update : Priority First“ 01:53:36), das
      andere (Termin 30.12.) wartet weiter. Ein drittes ohne Termin, dessen Update erst bei diesem Start auffiel, lud sofort. Der
      Termin überlebt außerdem sein Update: einer vom 14.12. galt am 20.12. auch für das nächste. Einzelheiten in
      `docs/recherche/updates.md`, 1.4.
    - **Live, unbewiesen:** Ob Steam ein offenes Update mit `ScheduledAutoUpdate "0"` und „2“ beim nächsten Start sofort lädt oder
      einen neuen Termin setzt. Schalter an, Steam aus, Steam-Start durch Nightforge; dann in `wine.log` die Zeile oben, in
      `content_log.txt` „scheduler update“ ohne „(Update delayed for … secs)“ für das Spiel, dessen Termin am 30.12. liegt.
    - Erledigt (21.12.): Ein Spiel auf „2“ ohne offenes Update verliert seinen künftigen Termin jetzt auch (vorher „Offen gelassen“).
      Findet Steam im Lauf ein neues Update und setzt einen Termin, wartet es bis dahin oder bis zum nächsten Steam-Start durch
      Nightforge; die Runde hält dafür nicht mehr.
    - **Offen:** Steam für Mac bleibt außen vor (zwei Steams, eine Anmeldung; strikt abwechselnd wäre eine eigene Arbeit). config.vdf
      `AllowDownloadsDuringGameplay`/`AutoUpdateWindowEnabled` nicht angefasst. Eine Steam-Runde zeigt auf Home nichts (kein
      „wird aktualisiert“), nur die Protokollzeilen. Läuft Steam schon mit „0“ im Speicher, gilt „2“ erst beim nächsten Start
      von Steam (kein Neustart extra). Nicht live gesehen.
  - Später vielleicht Updates über Nacht bei geschlossenem Nightforge. Das braucht einen Hintergrunddienst; siehe auch
    Roadmap 4.4 (Reihenfolge, Pause, über Nacht).

- **Lizenzen in „Über“ zum Aufklappen** (Idee des Nutzers, 28.10.; noch nicht anfangen):
  - Ein Klick oder A auf eine Komponente (Wine, DXMT …) wechselt im selben Glas-Sheet in eine Detailansicht, kein
    zweites Sheet darüber. Oben „‹ Zurück“ (B/Esc), weiche Überblendung.
  - Darin der vollständige Lizenztext, scrollbar und sauber gesetzt. Für LGPL-2.1, GPL-3.0, Zlib, Apache-2.0 und MIT
    die Standardtexte mitliefern; bisher liegen nur Nightforges, umu-protonfixes' und AreWeAntiCheatYets Dateien in der App.
  - Unten ein unaufdringlicher Knopf zum Quellcode, möglichst zur mitgelieferten Version. Die `source`-URL steht schon in
    `components/manifest.json`. Wo sie aufs Nightforge-Repo zeigt (eigene Builds: Grafik, Gamepad, cabextract), zwei
    Links: „Original: <Projekt>“ und „Unser Build: Nightforge“.
  - D3DMetal ist Apples Game Porting Toolkit, nicht quelloffen: klar sagen („Proprietär, nur auf Apple-Hardware“),
    Apples Lizenztext, kein Quellcode-Knopf.
- **Startseite direkt nach dem ersten Start** (Nutzer, 29.10., mehrfach: „wirkt sehr karg“, „zu leer“, „sieht
  langweilig aus“): Nach „Los geht's“ zeigt Home bei einem neuen Nutzer nur „Alle 100 Spiele“, „Bibliothek öffnen“
  und ein Band mit der einzigen Kachel „Alle Spiele“. **Gebaut und gemergt am 29.10. (a5103ef):** Home ist die
  Bühne (Entwurf 2d, `HomeStage.swift`) mit „Für den Anfang“ (`StarterPicks.swift`). Offen: mit einem wirklich neuen
  Konto ansehen (weniger als drei gespielte Spiele).
- **Wartezeit der Ersteinrichtung lebendig machen** (Nutzer, 29.10.): **gebaut und gemergt am 29.10. (a5103ef).**
  Rechts neben der Checkliste stehen der Controller-Test mit Tasten-Chips und 11 Tipps; live mit DualSense geprüft.
  Kein Epic in der Ersteinrichtung.
- **Emulation** (Nutzer, 29.10., „was wäre, wenn Nightforge emulation machen könnte“; nur Brainstorming):
  - Idee: Konsolenspiele in derselben Bibliothek, mit Covern und Controller-Bedienung wie alles andere.
  - Emulatoren wären Komponenten wie legendary oder gogdl, z. B. RetroArch-Kerne, Dolphin, DuckStation, PPSSPP
    oder PCSX2. Lizenzen (meist GPL) und Apple-Silicon-Versionen sind je Emulator zu prüfen.
  - Grenzen: Nightforge liefert keine ROMs oder BIOS und lädt keine herunter, nur eigene Dumps des Spielers. Keine
    Switch-Emulatoren: Nintendo hat 2024 Yuzu verklagt, Ryujinx wurde danach eingestellt.
  - Vorbild und Konkurrenz auf dem Mac: OpenEmu. Nightforges Vorteil wäre eine einzige Bibliothek für Steam, Epic, GOG
    und Konsolen.
  - Erst besprechen: Umfang (welche Konsolen), Ordner für ROMs, Cover-Quelle, Speicherstände.
- **Ersteinrichtung weiter beschleunigen** (29.10., Session setup-speed, Branch `claude/setup-speed-ec0a53`; Lauf 5:
  Anmeldefenster nach 2:57). Gebaut, der Live-Lauf mit Zeitmessung steht aus:
  - **Steams Update vorab laden** (`SteamPackages.swift`): Installer, 32-Bit-Schritt (19 Pakete, 247 MB) und 64-Bit-Client
    laufen parallel zu `wineboot`, jede Datei per SHA-256 geprüft. Die 32-Bit-Pakete liegen vor Steams erstem Start in
    `package/`. Die 64-Bit-Pakete kommen erst nach dem „Shutdown“ des 32-Bit-Schritts dazu, denn dessen Aufräumen löscht alle
    Paketdateien. Im Probe-Präfix lud danach keiner der beiden Schritte etwas, vorher waren es 13–24 s je Schritt.
    Erwartet: −25 s.
  - **Wrapper im richtigen Moment**: direkt nach „Verification complete“ von Steams eigenem Neustart; nur in dieser Phase
    schaut Nightforge alle 50 ms nach. Davor legt Steams Prüfung Valves Helper zurück, auch bei gleicher Größe und gleichem
    Datum. Danach startet der Client den Wrapper selbst, und es braucht keinen Neustart mehr. Probe-Präfix: Steam-Start bis
    Anmeldefenster 37 s statt 83 s (Lauf 5). Erwartet: −25…30 s.
  - **Wenn der Moment verpasst wird**: Valves Browser endet, und Steams Client startet den Wrapper (siehe unten);
    ein hängender Browser (Chrome begonnen, 5 s keine Message-Loop) ebenso. Das 20-s-Netz bleibt.
  - **Lauf 6** (29.10., 23:24; Probe-Merge mit steam-guide-dylib und external-drive): 4:24, davon Windows 3:10. Der
    Steam-Teil lief live wie geplant: Steam-Start bis Anmeldefenster 38 s statt 83 s, kein Neustart, 64-Bit-Schritt ohne
    Download. Der 32-Bit-Schritt lud noch die 32-Bit-Varianten von CEF (96 MB, 6 s); jetzt kommen beide Varianten vorab.
  - **Nachmessung** in einem leeren Home (Harness mit dem echten `SetupModel`, echte Downloads, ohne App-Oberfläche):
    - Dieselbe Mischung wie Lauf 6: 2:03 (Engine 26 s, Windows 52 s, Steam 44 s).
    - Endstand: 2:05 und 1:50 (Windows 52 s und 41 s, Steam 45 s und 44 s).
    - a5103ef ohne diesen Branch: Der Neustart nach dem Update hing fünfmal hintereinander, dann gab die Einrichtung auf.
  - **Langsamer Windows-Schritt**: Einmal nachgestellt (2:12). 87 s lang lief `wine wineboot --init` ohne wineserver,
    also Wines erster Start der frisch entpackten Engine (Rosetta übersetzt), sonst 5–7 s. Zeitgleich lief Time Machine.
    Auf das Vorabladen wartet der Schritt nicht. Das Vorabladen kostet dort trotzdem Zeit (ohne 37 s, mit 41–58 s) und
    spart im Steam-Schritt ~39 s. Es startet jetzt erst, wenn wineboot Dateien anlegt.
  - **Hänger der Schleife**: Einmal stand die Einrichtung 12 min (Time Machine aktiv). Der Wrapper kam dabei zu spät, Valves
    Helper lief, danach ein Neustart. Wrapper-Tausch und `ps`-Abfrage laufen jetzt neben dem Main-Thread.
  - **Moment verpasst, Browser hängt** (30.10.): Es endet nur Steams Browser (`Engine.endWebHelpers`), und Steams Client startet
    ihn von selbst neu, nach dem Tausch also den Wrapper. Im Probe-Präfix kam er jedes Mal nach ~8 s wieder (4 von 4,
    „Restart webhelper process“). Erst nach drei Browsern ohne Erfolg, oder wenn 25 s lang keiner kommt, startet ganz Steam
    neu wie bisher. Die 20-s-Regel aus console_log greift nicht mehr, sobald dieser Start einen Browser hatte.
  - **Rosetta**: Der langsame Windows-Schritt kam am 30.10. nachmittags wieder, ohne Time Machine und ohne Vorabladen. Eine
    Stichprobe zeigt Wines Loader 12 min lang in `open()` der eigenen Datei, noch in dyld (über Rosetta). Ein natives `open()`
    derselben Datei ging sofort. Rosettas Übersetzungsdienst `oahd` hing also; später erholte er sich von selbst. Abhilfe
    beim Nutzer: Mac neu starten oder `sudo killall oahd`. Vermutung, nicht belegt: Auch der hängende Browser nach einem
    Neustart wartet auf eine Übersetzung.
  - **Verworfen**: Den htmlcache zu leeren half nicht (Lauf 5). Die Ursache des Hängers bleibt offen. In fünf nachgestellten
    Varianten trat er nie auf (kalte/warme Engine, früh/spät beendet, SIGKILL wie `stopAll`, Game-Mode-Loader). Der erste
    Browserstart in einem frischen Präfix hängt nicht.
  - **Windows-Umgebung aus einer Vorlage**: empfohlen, aber nicht gebaut, denn das braucht CI und Hosting (Entscheidung
    Nutzer/Koordinator).
    - Messwerte: `wineboot` 45 s plus 7 s bis der wineserver weg ist. Ein frisches Präfix hat 567 MB, davon 518 MB
      byte-gleiche Kopien der Engine-DLLs. Mit zstd -19 sind es 94 MB, das Entpacken dauert 2,7 s. Der erste Wine-Aufruf
      danach ist nicht langsamer, solange `.update-timestamp` der mtime von `wine.inf` der Engine entspricht (tar erhält sie).
      Sonst läuft `wineboot --update`, nicht schneller als heute, aber auch nicht langsamer.
    - Lizenz: nur Wines eigene Dateien (LGPL wie die Engine), keine Schriften, kein Mono/Gecko.
    - Beim Bauen entfernen: `dosdevices` außer c:/z: (Volumes des Build-Macs), die Benutzerordner-Links und
      „Desktop/My Mac Desktop“ (Home des Build-Macs).
    - Beim Entpacken `MachineGuid` in system.reg neu würfeln, sonst haben alle Nutzer dieselbe. Schlägt etwas fehl: `wineboot`.
    - Weg: CI baut pro winecx-Version ein Archiv als Komponente, geladen parallel zur Engine. Erwartet: −40…45 s. Dann
      bleibt weniger Zeit fürs Vorabladen; der 32-Bit-Schritt (~12 s) passt noch.
    - Eine lokale Vorlage pro Engine hilft nur bei einer zweiten Einrichtung: verworfen.

## Recherchen vom 1.11. (Cloud, Berichte in `docs/recherche/`)

Sieben Cloud-Recherchen, nur gelesen und gesucht, nichts davon am Mac getestet. Sie gingen vom alten `main` (v0.2.0) aus,
deshalb halten manche Berichte Epic und GOG noch für geplant. Den vollen Text hat jeweils die Datei, den Link zur
Cloud-Session ihre erste Zeile.

- **Verteilung und Gatekeeper** (`gatekeeper.md`):
  - 0.3.0: Der Weg bleibt, wie er ist (ad-hoc-Signatur, curl-Einzeiler, DMG). Apple hat nichts angekündigt, was ihn
    schließt.
  - Klein für 0.3.0: Texte an die Terminal-Einfügewarnung seit macOS 26.4 anpassen. Auf GitHub „Immutable Releases“
    einschalten. Der Updater soll eine klare Meldung zeigen, wenn macOS die App aus einem schreibgeschützten Ort
    startet (Translocation). Die Ed25519-Prüfung der Update-ZIPs kommt nur, wenn sie sich vorher testen lässt, sonst
    in 0.3.1.
  - Bis etwa Q1 2027 entscheiden: Apple Developer Program (99 $ im Jahr). Damit gäbe es ein notarisiertes DMG ohne
    Warnung, eine stabile Identität (keine neuen Freigabe-Abfragen nach Updates) und eine echte Herkunftsprüfung.
    Homebrew und Sparkle lohnen sich erst danach.
- **Spiele automatisch aktuell halten** (`updates.md`):
  - Wahrscheinliche Ursache der Verzögerung: `AutoUpdateBehavior 0` heißt seit Ende 2024 „globale Einstellung“, also
    „Steam entscheidet“. Gespielt in den letzten 72 h → sofort, sonst um etwa 4 Uhr früh, verteilt über bis zu
    14 Tage. **2 = sofort.** Vorschlag: im eigenen Prefix alle Spiele auf 2 setzen, bei beendetem Steam; Nightforge
    steuert das Wann über das Laufen von Steam. Die Tests T1–T5 im Bericht bestätigen das.
  - Einen „Jetzt aktualisieren“-Befehl von außen gibt es nicht. Der CEF-Debug-Port ist rot, weil jedes lokale
    Programm damit Steam fernsteuern könnte.
  - Epic (legendary) und GOG (gogdl) sind grün. Achtung: `legendary … -y` ohne `--skip-dlcs` installiert alle DLCs.
    gogdl führt keine Liste installierter Spiele, also speichert Nightforge buildId und ETag selbst, wie Heroic.
  - Steam für Mac und Wine-Steam nur abwechselnd laufen lassen („Session Replaced“).
- **Engines und Wege** (`engines.md`):
  - Die Aufteilung stimmt: DX12 → D3DMetal, DX10/11 → DXMT, DX9 → WineD3D. DXVK 3 auf KosmicKrisp ist für
    CPU-gebundene 32-Bit-DX9-Spiele schneller, ruckelt aber.
  - Vorschläge:
    - Wine 7.7 abschalten, es fehlen alle Audio-Fixes.
    - Ein Frame-Limiter nur mit Teilern der Bildwiederholrate.
    - Getrennte Shader-Caches.
    - D3DMetal-Version pro Spiel.
    - Offene Daten (highball-db, umu-database) neben den eigenen Profilen.
  - **Ton am AV-Receiver:** Wines winecoreaudio rundet Heimkino-7.1 laut Code auf das alte „7.1 wide“. Das passt
    zur Kanalmaske 0xFF, die der DENON hier meldet (Ursache und Patch: „7.1 am AV-Receiver“, 23.12.). Apple empfiehlt in Audio-MIDI-Setup „7.1 Rear Surround“. Wine 11
    behebt vertauschte Center-/LFE-Kanäle, Knacksen (11.16) und den Downmix (11.21). Idee: ein „Audio-Doktor“ vor dem
    Start, der vor 7.1 wide und Stereo-Aushandlung warnt.
  - Risiken:
    - Rosetta gibt es als Allzweckwerkzeug nur bis macOS 27. Ab macOS 28 (Herbst 2027) bleibt ein Spiele-Subset,
      ob Wine dazugehört, ist offen.
    - MoltenVK soll am 13.10.2026 abgekündigt worden sein (unbestätigt).
    - Die Lizenz von D3DMetal erlaubt die Nutzung nur zum Entwickeln, Testen und Bewerten von Spielen. Rechtlich das
      größte Fragezeichen.
    - Bei DXMT widersprechen sich Nightforges Hinweisdatei und Manifest. Leicht zu beheben.
- **Die 200 meistgespielten Spiele** (`top200.md`): 119 von 200 sind auf dem Mac spielbar (57 nativ, 62 über Wine).
  Funde am Build-Skript, an die Anti-Cheat-Session gegeben:
  - AWACY-Einträge ohne Steam-ID gehen verloren: FiveM, Delta Force, EA FC 26, Space Marine 2, Tarkov, F1 25, skate.
  - EAC/BattlEye mit „Running“ brauchen die Linux-Laufzeit genauso: ARC Raiders, Elden Ring Nightreign, Gray Zone,
    The Isle.
  - Gesperrte Spiele aus `mac.json` bekommen keinen GeForce-Now-Link.
  - Weitere Vorschläge:
    - Startfixes: Helldivers 2 `--use-d3d11`, Witcher 3 `--launcher-skip`, RDR2 über D3DMetal, GTA V Story mit
      `-nobattleye`.
    - Ein Profilfeld für Umgebungsvariablen.
  - Die JSON-Liste aller 200 steht nur in der Cloud-Session.
- **Fremd-Launcher** (`launcher.md`): Reihenfolge:
  1. Steam-Fassungen ohne Launcher freischalten.
  2. Rockstar über Steam, dann über Epic. Nur Story, Online sperrt BattlEye.
  3. Battle.net-Client.
  4. EA app (die Sportspiele sperrt Javelin).
  5. Ubisoft Connect (unsicher).
- **Battle.net als Store** (`battlenet.md`): machbar nach dem Steam-Muster. Die Battle.net-App bleibt Pflicht.
  - Installierte Spiele stehen in `product.db`. Gestartet wird mit `--exec="launch <Code>"`, das Spielende zeigen
    die Prozesse im Installationsordner.
  - Mac-Versionen: WoW, Diablo III, Hearthstone, StarCraft, Heroes, Warcraft III.
  - Overwatch, Diablo IV und D2R gibt es auf Steam, mit bloßer Kontoverknüpfung. Call of Duty ist rot (Ricochet).
  - Die Battle.net-App für den Mac ist noch eine Intel-App (Rosetta-Frist).
- **Entdecken** (`entdecken.md`): eine Tabelle Rubrik × Store mit allen Endpunkten (Angebote, Charts, Neu,
  Gratisspiele, Suche, Genres, Mac- und Controller-Kennzeichen). Gekauft wird immer im Store. Die Cloud-Umgebung
  konnte die Store-Hosts nicht erreichen, deshalb vor dem Einbau live prüfen.
- **macOS-Version** (`macos-14-15.md`, Nachmittag): „macOS 14 oder neuer“ stimmt nicht. winecx 4.7.3 ist für macOS
  26.0 und neuer gebaut. Ab 14.4 fehlt zwar kein Symbol, getestet ist es dort aber nicht. Unter 14.4 startet es sicher
  nicht. AVX braucht macOS 15, KosmicKrisp braucht 26. Die App selbst ist sauber für 14.
  - Für 0.3.0: `LSMinimumSystemVersion` 26.0, die Prüfung in `install.sh`, README und Landingpage auf „macOS 26 oder
    neuer“.
  - Später die weiche Grenze: Unter macOS 26 bleibt die App startbar, mit Mac-Versionen und Cloud-Spielen.
- **D3DMetal-Lizenz** (`d3dmetal-lizenz.md`):
  - Weitergabe ist erlaubt (nicht-kommerziell, unverändert). Die Nutzung ist an „developing, testing, or evaluating
    video games“ gebunden, und das gilt für jeden Spieler. Ob Spielen darunter fällt, ist ungeklärt. Viele Projekte
    liefern es seit 2023 mit, Abmahnungen sind keine bekannt.
  - Eigenes Risiko: Wir verteilten **4.0 beta 3**, eine Vorabversion. Das Release `d3dmetal-4.0b3` ist seit 23.11.2026
    gelöscht; seitdem gibt Nightforge nur das fertige 3.0 weiter, 4.x nur über den Import aus Apples DMG.
  - Empfehlung für 0.3.0: kein stiller Download mehr. Beim ersten DX12-Spiel ein Dialog mit Apples Lizenz und zwei
    Wegen: „Bei Apple laden und importieren“ (empfohlen) und „Von Nightforge laden“. Keine Beta weitergeben, sondern das
    finale 3.0, falls winecx damit läuft. Das Paket in ein eigenes Repo legen.
- **Mac-Kompatibilitätsdaten** (`mac-kompatibilitaet.md`):
  - Keine Quelle kennt genau unsere Technik. Fremde Bewertungen füllen nur „Nicht getestet“ und legen die
    Reihenfolge der Grafikwege fest.
  - Reihenfolge der Quellen:
    1. Wikidata als Brücke zwischen den IDs (CC0).
    2. Links zu AppleGamingWiki, CodeWeavers und MacGamingDB auf der Spielseite.
    3. AppleGamingWiki nächtlich übernehmen (CC BY-NC-SA 3.0, vorher das Team anschreiben).
    4. MacGamingDB um Erlaubnis bitten (neo773, nennt den Grafikweg).
    5. CodeWeavers um Zusammenarbeit bitten.
    6. Parallel eigene Berichte über GitHub-Issue-Formulare und eine Action.
  - Control läuft laut allen Mac-Quellen nur über DX12 mit D3DMetal, nicht über DX11. Das passt zum Absturz.

## Aus dem Code-Audit

Befunde vom 26.10., die noch offen sind. Alles andere ist behoben (PR #4, #5, #11, #12, #14–#19).

### Entscheidungen

- **Feste Codesignatur** (Zweig `claude/stable-codesign`, `docs/CODESIGNATUR.md`): `scripts/codesign-app.sh` signiert
  mit dem selbst erstellten Zertifikat „Nightforge Code Signing“ (Designated Requirement: Bundle-ID und SHA-1 des
  Zertifikats), sonst ad hoc. Das Zertifikat bleibt auf dem Mac des Nutzers (Entscheidung 3.11., Zweig
  `claude/local-codesign`): `release.yml` baut ad hoc, `scripts/sign-release.sh` signiert die App mit dem in
  `scripts/codesign-certificate.sha1` gepinnten Zertifikat, packt das ZIP neu und signiert dieses mit Ed25519. Die
  DMG bleibt ad hoc. Zertifikat und Pin sind da (7fbf3ff). Offen:
  - Die `.p12`-Sicherung auf den Stick: `scripts/export-codesign-identity.sh` (der Nutzer selbst).
  - Den ersten Lauf von `sign-release.sh` mit echtem Zertifikat beobachten (Test-Release rc.1).
  - Live prüfen: Nach einem Update mit gleichem Zertifikat fragt macOS nicht mehr nach dem Stick.
  - Live prüfen: Für welche App fragt macOS beim Stick, Nightforge oder „Nightforge Helper“?
  - Der Helfer wird zur Laufzeit ad hoc signiert und fragt neu, sobald sich `wrapper/nightforge-helper.c` ändert.
    Abhilfe: ihn im Build fertig signiert mitliefern und als Daten kopieren, damit kein Quarantäne-Flag mitkommt.
  - Gilt 0.3.1 ohne Zertifikat, den Absatz in `docs/release-notes/v0.3.1.md` streichen.

- **Signierte Updates (0.3.1)** gebaut auf `claude/signed-updates-dda700`: Ed25519 über Update-ZIP, `manifest.json`,
  `profiles.json` und `agw.json`, Schlüssel nur beim Nutzer. Anleitung Schritt für Schritt: `docs/SIGNIEREN.md`,
  Gründe: `docs/SICHERHEIT-0.3.md` › „Signierte Releases“.
  Offen: Schlüssel erzeugen (der Nutzer selbst), Listen auf `main` signieren, Test-Release mit rc.1–rc.4, dann
  `v0.3.1`. `scripts/install.sh` prüft dieselbe Signatur vor dem Auspacken (Ed25519 in `/usr/bin/perl`, Schlüssel
  aus `SigningKeys.swift` auf `main`), unsigniert nur das ZIP von 0.3.0 über seine SHA-256 (Audit H1).
  - **Für den Nutzer, auf GitHub (Einstellungen macht er selbst):**
    - **Tags schützen:** Repository › Settings › Rules › Rulesets, neues *Tag ruleset* für `v*`: Creation,
      Update und Deletion nur für dich (Bypass: Repository admin). Dann kann ein gestohlenes Token mit Schreibrecht
      keinen Release-Tag anlegen, und `release.yml` startet nicht.
    - **`main` schützen:** ein *Branch ruleset* für `main` mit „Require a pull request before merging“ und ohne
      Force-Push. `install.sh` und die Schlüssel kommen von `main`. Mit Schreibrecht allein wären sie sonst
      änderbar. Achtung: `scripts/sign-lists.sh main` pusht direkt auf `main`. Mit der Regel braucht es dich als
      Bypass oder den Umweg über einen Zweig mit Pull Request.
    - **Release-Environment mit Freigabe:** Settings › Environments › `release` mit „Required reviewers“ (du),
      dann in `release.yml` beim Job `environment: release` eintragen. Jeder Release-Lauf wartet so auf deinen Klick.
      Die Zeile in `release.yml` erst einfügen, wenn das Environment existiert, sonst legt GitHub es ohne Regel an.
    - **„Allow GitHub Actions to create and approve pull requests“** (Settings › Actions › General) muss **an**
      bleiben, solange `components.yml` und `profiles.yml` ihre Pull Requests selbst öffnen. Der Audit rät zu
      „aus“. Dann pusht `profiles.yml` den Zweig `bot/profiles` trotzdem, endet rot und nennt den Link zum Öffnen
      von Hand (`components.yml` endet nur rot). Freigeben (approve) kann der Bot nur, wenn ein Ruleset Reviews
      verlangt, und das ist hier nicht so.
  - **Vorschlag (Review M2): ein Anker für `install.sh` außerhalb von GitHub.** Heute kommen Skript und Schlüssel
    beide von `main`. Stärker wäre der Fingerabdruck der Schlüssel auf einer eigenen Domain oder, mit Datum, in der
    README einer zweiten Stelle, die `install.sh` vergleicht.
  - **Offen aus dem Audit M1:** dieselbe Prüfung von `dllOverrides` und `arguments` auch in der App beim Lesen
    (`Profiles.swift`, wie `isSafeWinetricksVerb`). Mit den Signaturen und dem Prüfschritt im Workflow ist das nur
    noch eine zweite Linie.
  `enginefix` fällt unter die Prüfung der Komponentenliste: `Engine` holt es über `ComponentStore.manifest()` (nur
  signiert) und `install` prüft das Paket gegen dessen SHA-256 vor dem Auspacken. Eine eigene `.sig` braucht es nicht.
  Was nicht abgedeckt ist: Den Inhalt baut `enginefix.yml` auf GitHub. Die Signatur bestätigt nur, dass du die
  Prüfsumme dieses Builds freigegeben hast (wie bei Grafik und Gamepad).

### Wine-Sandbox (Audit M2, Zweig `claude/wine-sandbox`): Live-Test offen

**Worum es geht**
- Wine ist keine Sandbox. Über `Z:` und `\\?\unix\` lesen Windows-Programme jede Datei des Benutzers, auch Epics
  und GOGs Token in `~/Library/Application Support/Nightforge` (`docs/AUDIT-SICHERHEIT.md` M2,
  `docs/ENTWURF-LAUFWERKE.md`).
- Mit dem Schalter `wineSandbox` startet Nightforge Wine über `nightforge-sandbox` (`wrapper/nightforge-sandbox.c`,
  `WineSandbox.swift`). Das Profil erlaubt alles außer:
  - `Epic/legendary` (außer `legendary/tmp`, wo Epic-Spiele ihre Besitz-Datei lesen);
  - `GOG/gogdl` und die beiden `account.json`;
  - `~/.ssh`, `~/.gnupg`, `~/.aws`, `~/.config`, `~/.kube`, `~/.docker`, `.netrc`, `.git-credentials`, `.npmrc`,
    `.pypirc`;
  - die Browserprofile von Chrome, Firefox, Brave, Edge und Arc, dazu Claude.
- Was ein Programm in der Sandbox startet, bleibt darin. Steams Spiele erben sie.
- Gebaut und getestet ohne den Nutzer:
  - `tests/WineSandboxTest`: Profil, Escaping, Schalter, der Helfer mit dem erzeugten Profil. Es bleiben `DYLD_*`
    erhalten, die `sandbox-exec` verwirft.
  - Wine mit `readprobe` im eigenen Prefix: Token über `Z:` und `\\?\unix\` gesperrt, `~/.ssh` gesperrt,
    `legendary/tmp` lesbar.
- Ausgeschaltet startet Nightforge Wine genau wie vorher.
- Nach dem Review der Probe-Zusammenführung (`docs/REVIEW-STAGING-031.md`, Abschnitt 1, 3.11.):
  - H1: Jeder Wine-Start geht über `WineSandbox.process`, auch `regedit` (`importRegistry`) und `msiexec` (Wine Mono).
    Der erste Start einer Sitzung beginnt den wineserver, und der öffnet Dateien für alle Programme darin. Eine
    Sitzung ohne Sandbox hätte die Sperre also für alle aufgehoben. `WineSandboxTest` liest die Quellen und meldet
    jeden anderen Programmstart, der nicht auf der Liste der Mac-Programme steht. Wird der Schalter umgelegt, endet
    die laufende Sitzung vor dem nächsten Wine-Start (`settleSession`), egal wer ihren wineserver gestartet hat.
    Unter einem laufenden Spiel wartet das bis zum nächsten Start ohne Spiel.
  - H3: Ist der Schalter an und fehlt der Helfer im Bündel, startet Wine gar nicht (`WineSandbox.HelperMissing`).
    Der Spieler sieht beim Start „Die Wine-Sandbox ist eingeschaltet, aber ihr Helfer fehlt …“. Vorher lief Wine dann
    still ohne Sandbox.
  - H2: Was Nightforge selbst außerhalb der Sandbox ausführt, ist darin nur noch lesbar (`deny file-write*`):
    - `Components/` (wine, wineserver, legendary, gogdl), `Nightforge Helper.app`, `hide-steam-dock.dylib`,
      `steam-shutdown.sh`, `steam-priority.sh` samt pid-Datei, `D3DMetal/` und GOGs Mac-Spiele;
    - das App-Bündel und `~/Applications/Nightforge Games`;
    - `$TMPDIR/Nightforge-runs`: Dort legt `DetachedProcess` die Befehle für seine Helfer-App ab, die sie außerhalb
      der Sandbox startet. Das stand nicht im Review.
    - Das Profil geht als Text im ersten Argument an `nightforge-sandbox`. Die Datei `wine-sandbox.sb` gibt es nicht
      mehr, also auch kein Zeitfenster zwischen Schreiben und Lesen.

**Einschalten** (Nightforge beendet, kein Spiel läuft): `defaults write io.github.lordhayne.nightforge wineSandbox
-bool true`, dann Nightforge öffnen. Die laufende Wine-Sitzung endet vor dem nächsten Wine-Start, Steam startet neu. Das
Profil steht in keiner Datei; `WineSandbox.profile()` erzeugt es bei jedem Start.

**Live-Test mit dem Nutzer.** Jeweils, ob es startet, normal läuft und wieder endet:
1. Ein Steam-Spiel aus dem Prefix (z. B. OxyRail): Start, Steam-Fenster, Overlay, Speichern, Beenden, Cloud-Sync.
2. Ein Steam-Spiel von einem externen Laufwerk („Spiele“ oder „Spiele test“): Start aus `Z:\Volumes\…`.
3. Ein Epic-Spiel mit Besitz-Datei (`requires_ot`): Es muss die Datei aus `legendary/tmp` lesen.
4. Ein GOG-Spiel mit Installer-Skript oder Redistributables: frisch installieren lassen.
5. Controller (DualSense) in einem Windows-Spiel.
6. Game Mode: Meldet macOS beim Spiel „Game Mode an“? Bleibt Steam aus dem Dock?
7. Steams Browser: Laden Bibliothek und Shop, klappt die Anmeldung nach einem Neustart?
8. MetalFX/D3DMetal in einem Spiel, das es nutzt (z. B. Wukong).
9. Die Sperre selbst (Review H1): Sandbox an, Nightforge neu öffnen, ein Spiel starten. Dann aus einer Wine-Konsole
   im Nightforge-Prefix (`wine cmd` über `Engine.run`, oder ein Spiel mit Konsole) `type
   "Z:\Users\<Name>\Library\Application Support\Nightforge\Epic\legendary\user.json"`. Erwartet ist „Zugriff
   verweigert“. Gelingt es, läuft der wineserver außerhalb der Sandbox, und `ps` zeigt seinen Start (Elternprozess,
   Argumente mit `nightforge-sandbox`).
10. H2: aus derselben Konsole `echo x > "Z:\Users\<Name>\Library\Application Support\Nightforge\steam-shutdown.sh"`.
    Erwartet: verweigert. In den Prefix schreiben (`echo x > C:\test.txt`) geht.

Dabei jeweils `~/Library/Application Support/Nightforge/Logs/wine.log` auf „nightforge-sandbox:“ und
„Operation not permitted“ prüfen.

**Ausschalten:** `defaults delete io.github.lordhayne.nightforge wineSandbox`, dann Nightforge neu starten.

**Danach:** Läuft alles, den Schalter standardmäßig einschalten. Bricht etwas, steht der Pfad im Log, und die Sperrliste
wird angepasst.

**Bekannte Grenzen**
- `sandbox_init` gilt bei Apple als veraltet. Fällt es weg, beendet sich der Helfer mit 71 und startet nichts. Mit
  Schalter läuft Wine also nie still ohne Sandbox.
- Steams eigene Anmeldedaten im Prefix bleiben für Spiele lesbar, wie unter Windows.
- Der Khronos-Loader (mit KosmicKrisp) sucht auch in `~/.config/vulkan`. Das ist gesperrt; bei Vulkan-Problemen mit
  KosmicKrisp zuerst dort nachsehen.
- Schreibt Wine doch einmal nach `Components/` oder `D3DMetal/` (ein Cache?), steht „Operation not permitted“ mit dem
  Pfad im Log. Dann die Ausnahme eng fassen, nicht die Sperre aufheben.
- Was der Benutzer außerhalb von Nightforge ausführt, schützt das Profil nicht: `~/Library/LaunchAgents`,
  `~/.zshrc` und ähnliche. Ein Windows-Programm kann dort weiter etwas ablegen. Offen, ob die Sperrliste das
  aufnehmen soll.
- Das Abschluss-Skript ruft `steam.exe -shutdown` nur, wenn Steam läuft, also in dessen Sitzung. Endet Steam genau
  zwischen Prüfung und Aufruf, beginnt das eine Sitzung ohne Sandbox. Das Fenster ist klein, und die Sitzung endet
  gleich danach mit `wineserver -k`.

### Vulkan-Layer und winecx

- **Bestätigt per Probe (3.11., `dxvk-winecx.md` im Notizordner):** Mit MoltenVK direkt scheitert das Gerät, das DXVK
  verlangt (`geometryShader` + `shaderCullDistance`), an `VK_ERROR_FEATURE_NOT_PRESENT`. Über den Khronos-Loader 1.4.350
  mit Nightforges Layer kommt dasselbe Gerät hoch, ohne Layer nicht. Der Hebel steckt in winecx: CW Hack 25909,
  `CX_LIBVULKAN=<Loader>` zusammen mit `CX_ACTIVE_GRAPHICS_BACKEND=wined3d`, dazu `VK_DRIVER_FILES` und
  `VK_ADD_IMPLICIT_LAYER_PATH` auf die Dateien im Spiel-Bundle. Für 32-Bit-Spiele bietet MoltenVK 1.4.2
  `VK_EXT_external_memory_host` und nimmt die `HOST_ALLOCATION`-Puffer an, die Wines WoW64 anlegt (ebenfalls Probe).
  Offen: den x86_64-Loader liefern (Apache-2.0, am besten in CI gebaut) und die Umgebung in `Engine.gameEnvironment`.
  Erst dann L4D2, Mafia II und No Man's Sky auf DXVK bzw. Vulkan prüfen.
- **Warum OxyRail auf DXVK läuft und L4D2/Mafia II nicht** (DXVK-macOS v1.10.3-20230507 gelesen): Das Direct3D 11 von
  DXVK verlangt `geometryShader` und `shaderCullDistance` nur, wenn die GPU sie meldet (`d3d11_device.cpp`:
  `= supported…`). Das Direct3D 9 setzt beide fest auf `VK_TRUE` (`d3d9_device.cpp`), und genau das lehnt MoltenVK ab.
  Der Hebel gehört also zu **Direct3D 9 auf DXVK**. OxyRail (D3D11) braucht ihn nicht, und es bleibt ohne ihn.
- **Gebaut als Testschalter, aus** (Zweig `claude/engine-env-0f3a`): `defaults write io.github.lordhayne.nightforge
  vulkanLoader -bool true`. Er nimmt den Khronos-Loader der Gcenx-Engine (`Components/wine/11.18/…/lib/libvulkan.1.dylib`).
  Statt `true` geht auch der Pfad zu einem anderen x86_64-Loader. Dann bekommt ein D3D9-Spiel auf DXVK unter winecx
  `CX_LIBVULKAN`, `CX_ACTIVE_GRAPHICS_BACKEND=wined3d`, `VK_DRIVER_FILES` und `VK_ADD_IMPLICIT_LAYER_PATH`, über Steam
  in Steams Umgebung (Steam startet neu) und bei Epic/GOG direkt. Die D3D9-Leiter bekommt dann wieder DXVK vorn
  (`vulkanLayerLoads`). Weil sie sich dabei ändert, lernt ein D3D9-Spiel seinen Weg einmal neu. `wine.log` meldet
  „<Spiel> draws Direct3D 9 on DXVK through the Vulkan loader (engine test …)“. Zurück mit
  `defaults delete io.github.lordhayne.nightforge vulkanLoader`. Braucht ein App-Release, wenn es dabei bleibt. Dann
  sollte auch der Loader als eigene Komponente kommen, nicht aus der Gcenx-Engine.
- **Live-Test** (nach dem Neustart, Build von `claude/engine-env-0f3a`, Schalter an):
  1. Left 4 Dead 2: Optionen › Grafik › DXVK (oder Automatisch, dann steht DXVK vorn). Im Log die Zeile oben, dazu
     keine „DxvkAdapter: Failed to create device“ mehr und nach 10 s eine `[nightforge-vulkan] … FPS`-Zeile des Layers.
     Bild? Ton? Absturz nach einer Minute wie bei WineD3D?
  2. Mafia II (GOG): genauso, im Vergleich zu WineD3D (Bild nach 21 s im Spieletest). FPS, Bildfehler.
  3. Gegenprobe OxyRail (D3D11 auf DXVK): Er bleibt ohne Loader, die Zeile darf nicht erscheinen, Bild wie heute
     Nacht (nach 6 s).
  4. Hängt oder scheitert etwas, das Log ab Start sichern: `vkCreateDevice`, `vkCreateBuffer`, `VK_ERROR`, `[mvk-error]`.
- **winecx hat keinen Vulkan-Loader, der Layer wird nie geladen.** Seine `winevulkan.so` lädt `libMoltenVK.dylib`
  direkt (Gcenx' 11.18 ging über `libvulkan.1.dylib`), also findet sich kein Layer aus
  `Nightforge Game.app/…/implicit_layer.d`. Seit PR #7 fehlen damit für Vulkan- und DXVK-Spiele: das Aussortieren
  nicht unterstützter Funktionen (No Man's Sky, DXVK in L4D2 scheitert genau daran), die Sampler-Grenze, der HDR-Filter
  und MetalFX. Ansatz: den Khronos-Loader (aus der Gcenx-Engine oder MoltenVK-Release) in die winecx-Engine legen und
  winevulkan auf ihn lenken (Name `libMoltenVK.dylib` → Loader, MoltenVK per ICD-JSON), dabei die „MoltenVK-ICD-Falle“
  aus den Game-Mode-Notizen beachten. Erst danach lässt sich PR #13 im Spiel prüfen.
- **KosmicKrisp für DXVKs Direct3D 9** (Session kosmickrisp-dx9, Zweig `claude/quirky-clarke-81fd65`, 31.10.):
  - Bau: `scripts/build-kosmickrisp.sh <Arbeitsordner> [Ausgabe]` baut Mesa main 44989e5a (enthält 14f59d06) mit zwei
    Patches aus dappermint/winecx-gptk (`fillModeNonSolid`, Speicherbudget unter Rosetta) und den Khronos-Loader v1.4.367
    für x86_64. Pins und Patches in `scripts/kosmickrisp/`. Dauert ~2 Min., zieht Python-Pakete in ein eigenes venv.
    Ergebnis: `nightforge-kosmickrisp-27.0.0-devel-44989e5a.tar.gz`, nur System-Bibliotheken, zlib vom System.
    Den Bau von fremdem Code verweigert der Auto-Modus; der Nutzer hat ihn im Terminal gestartet.
  - Beleg: `tests/kosmickrisp/probe-d3d9.sh` mit `d3d9probe.c` im eigenen Prefix unter winecx 4.7.3. DXVK 3.1.1 legt auf
    KosmicKrisp ein Gerät an und zeichnet richtig, 32 und 64 Bit, auch durchs „Nightforge Game“-Bundle. Dort findet der
    Khronos-Loader Nightforges Vulkan-Layer, der dann die Bildrate loggt (LaunchHealth bekommt echte Belege). DXVK-macOS
    1.10.3 zeichnet dort auch. Gegenprobe auf MoltenVK: 1.10.3 lehnt das 5. und 39. Feature ab, 3.1.1 meldet
    „required feature 'geometryShader'“.
  - 32-Bit-Spiele (Mafia II, L4D2) laufen im neuen WoW64, und dort braucht winevulkan `VK_EXT_map_memory_placed`. Mit
    `WINEDEBUG=+vulkan` ist das in der 32-Bit-Probe belegt: „Using placed map with alignment 4096“, dann „Using placed
    mapping 0x1b80000“. Die Adresse liegt unter 4 GB, und das zurückgelesene Bild stimmt. Die Warnung „Extension
    VK_EXT_map_memory_placed is not supported“ gilt nur für DXVKs eigene Anfrage, Wine behält die Erweiterung für sich.
    Im 64-Bit-Lauf steht dieselbe Warnung.
  - In winecx 4.7.3 liest nur `win32u.so` die CX-Variablen: `vulkan_init_once` lädt `CX_LIBVULKAN` statt MoltenVK, wenn
    `CX_ACTIVE_GRAPHICS_BACKEND` „wined3d“ ist. Sonst ändert der Wert nur eine Adapter-Abfrage, die für „d3dmetal“
    antwortet, und den setzt Nightforge nie.
  - Eingebaut: Komponenten `kosmickrisp` (eigener Release, `.github/workflows/kosmickrisp.yml`, nur vorbereitet) und
    `dxvk` (Upstream 3.1.1, dessen d3d9 unter winecx an die Stelle von DXVK-macOS' tritt). `Engine.vulkanDriver` wählt
    pro Start: KosmicKrisp für DXVKs Direct3D 9, MoltenVK für DXVKs DirectX 10/11 und Vulkan-Spiele. Spiele ohne Vulkan
    lassen Steams Umgebung, wie sie ist (kein Neustart beim Wechsel zu einem DXMT-Spiel). `d3d9.maxFrameRate` steht jetzt
    neben `dxgi.maxFrameRate` in `dxvk.conf`. In `components.yml` bleibt `kosmickrisp` draußen, bis es einen Release
    hat (`optional`).
  - Mit DirectX 11 und Unreal 5.7 (Caretaker-Demo, 28.10. mit Mesa 063dfae) bleibt es unbrauchbar: vkd3d-proton 3.1
    fehlt Transform Feedback, DXVK 3.1.1 fehlt `VK_KHR_external_memory_win32` für geteilte Ressourcen. Auch Mesa
    44989e5a bietet `VK_EXT_transform_feedback` noch nicht an (nur die Eigenschaften stehen schon da). steamac
    (fxgl/steamac, `host/kosmickrisp/patches` 0010–0014) trägt es in der GS-Emulation.
  - Live-Test Mafia II (GOG) am 1.11., 00:17–00:24, am gespiegelten TV (DENON-AVR, 1920×1080):
    - Automatisch startete auf DXVK, scheiterte aber am Vollbild („EnterFullscreenMode: Failed to change display mode“).
      DXVK meldete dem Spiel die Retina-Größe des eingebauten Displays. LaunchHealth ging zu WineD3D. Das Thema hat
      die TV-Session.
    - Mit 1920×1080 in `videoconfig.cfg` und DXVK von Hand lief es auf KosmicKrisp (`lsof` sah es, der Layer loggte FPS).
      Mal 54–60 FPS, mal 7–17 FPS, einzelne Stopps bis 8,3 s. CPU 130–370 % statt 230–440 %, ein Thread bei 92–100 %.
      Der Nutzer: „Anfang lief echt gut, dann wieder Ruckler“. Echo und Knacken im Ton blieben. Die GPU-Last schwankt
      und erreicht nie 100 %: Die CPU bremst.
    - Das Echo kam mit DXVK und auch beim WineD3D-Rückfall, im Testbau `testcheck` (21:13, 23:00) war es weg. Mein
      Zweig ändert für einen WineD3D-Start eines GOG-Spiels nichts: Seit 9becef2 berührt kein Commit den Ton, und
      `vulkanDriver` gibt für WineD3D keine Variable mit. Anders war das Gerät: um 00:17 der DENON-AVR, vorher die
      MacBook-Lautsprecher. Wine meldet den DENON laut Prefix-Registry (`MMDevices\Audio\Render\{E01B03C4-…}`,
      DeviceFormat) mit 8 Kanälen, 48 kHz, Float und Kanalmaske 0xFF. Das ist Windows' altes „7.1 wide“ mit vorne
      links und rechts von der Mitte statt seitlich, HDMI-7.1 wäre 0x63F. Die MacBook-Lautsprecher: 2 Kanäle, Maske 0x3.
      FMOD übernimmt die Lautsprecher daraus (`getDriverCaps`, `setSpeakerMode`) und mischt dann für 7.1. Kanäle an der
      falschen Stelle und der Abgleich im AVR können wie Hall klingen. Belegt ist das nicht. Test: dieselbe Stelle mit
      der installierten Nightforge (WineD3D) einmal über den DENON und einmal über die MacBook-Lautsprecher. Hängt das
      Echo am DENON, gibt es zwei Wege: in „Audio-MIDI-Setup“ für den DENON 2 Kanäle einstellen (Gegenprobe), oder
      Nightforge meldet Spielen am Fernseher Stereo bzw. echtes 7.1.
    - Nachgeprüft (1.11.):
      - winecx 4.7.3 ist Wine 11.17 (`ntdll.so`). Drin sind der Center/LFE-Fix aus 11.0 (7d1fd7ba, „Couldn't set
        channel layout“) und der Knackfix für die Puffergröße aus 11.16 (07c7fcc8, „Failed to set device buffer frame
        size“). Es fehlen der SpatialMixer-Downmix aus 11.21 (0c61795b) und dessen mmdevapi-Nachtrag (8891603b).
      - macOS hat für den DENON keine Lautsprecheranordnung gespeichert. In `/Library/Preferences/Audio/
        com.apple.audio.DeviceSettings.plist` stehen nur Lautstärken (EDID-Kennung `11EE…` = „DON“). Wine kann das
        Layout deshalb nicht lesen, schätzt es aus 8 Kanälen als „7.1 wide“ und meldet Maske 0xFF.
      - Für den Vergleich in Audio-MIDI-Setup › DENON-AVR nacheinander testen:
        a) wie jetzt;
        b) „Format“ auf 2 Kanäle, 48 kHz;
        c) „Lautsprecher konfigurieren“ › „7.1 Rear Surround“, wie Apple für Heimkino empfiehlt. Wines Label-Tabelle
           kennt „Rear Surround“ allerdings nicht, das kann also wieder auf 0xFF fallen.

        Jeweils Mafia neu starten. Was Wine gemeldet hat, steht danach in `system.reg` unter `"DENON-AVR"`, Eigenschaft
        `{E4870E26-…},3`: Byte 3 = Kanäle, Bytes 21–24 = Maske.
    - Welcher Thread voll läuft, sagt der nächste Lauf: `tests/kosmickrisp/thread-cpu.py <pid> 5 [sample.txt]` liest
      die CPU-Zeit pro Thread mit Namen (DXVKs heißen `dxvk-cs`, `dxvk-submit` …, die des Spiels haben keinen), `sample`
      dazu die Module. In Frage kommen Mafias Hauptthread (Spiel und DXVKs D3D9-Seite, 32-Bit-Code unter Rosetta) und
      `dxvk-cs` (übersetzt Pipelines beim Zeichnen).
  - Warum es ruckelt, aus Quelltext und Caches gelesen:
    - KosmicKrisp bietet keine Graphics Pipeline Library an, nur die Eigenschaften stehen da. DXVK 3 übersetzt dann
      jede Pipeline beim ersten Zeichnen. `dxvk.numCompilerThreads` hilft dabei nicht, `d3d9.maxFrameLatency` und
      `dxvk.latencySleep` glätten nur das Takten.
    - DXVK 3 hat keinen eigenen Pipeline-Cache mehr (seit 2.0). KosmicKrisp legt keinen Mesa-Cache an: Es gibt den
      Shader samt MSL zwar serialisiert (`kk_shader_ops`), ruft aber nie `disk_cache_create` auf. Ein Patch dafür liegt
      ungebaut in `scripts/kosmickrisp/proposed/` (`EXTRA_PATCHES=scripts/kosmickrisp/proposed` baut ihn mit).
      Nightforge setzt `MESA_SHADER_CACHE_DIR` schon auf `~/Library/Caches/Nightforge/mesa`.
    - Metal hebt fertig übersetzte Bibliotheken pro App auf: für das Game-Bundle 9,4 MB, geschrieben während des
      Laufs. Ein zweiter Start spart Metals Übersetzung, nicht aber KosmicKrisps NIR→MSL und DXVKs SPIR-V.
    - Nächster Versuch: DXVK-macOS 1.10.3-async auf KosmicKrisp (zeichnet dort, Probe). Es übersetzt Pipelines im
      Hintergrund, statt zu warten, und legt einen State-Cache an, der beim nächsten Start vorübersetzt.
      `DXVK_ASYNC=1` und `dxvk.enableAsync` setzt Nightforge schon. Später ginge dasselbe mit dxvk-gplasync auf neuem DXVK.
    - Ein arm64-KosmicKrisp hinter dem x86_64-Loader geht nicht. Ein Prozess unter Rosetta ist ganz x86_64, er kann
      keine arm64-Bibliothek laden. Es bliebe Vulkan über einen zweiten Prozess (wie Venus bei steamac): viel Arbeit
      und Kosten pro Aufruf. Metals eigener Compiler läuft ohnehin nativ im MTLCompilerService.
  - Folgepunkte:
    - MetalFX fehlt auf KosmicKrisp: Der Layer skaliert nur mit `VK_EXT_metal_objects`, das KosmicKrisp nicht hat.
      `GraphicsLayer.dxvk.upscales` sagt trotzdem ja.
    - Direct3D 8 (`.legacy`) läuft auf derselben Leiter weiter über Wines d3d8. DXVK 3.1.1 bringt ein `d3d8.dll` mit.
    - DXVK meldet den Apple-Chip als „AMD Radeon RX 6700 XT“. Mafia II stuft eine unbekannte AMD-Karte als Klasse 3 ein
      (NVIDIA: 13), mögliche niedrigere Startwerte.
    - Läuft schon ein anderes Windows-Spiel, startet Steam für KosmicKrisp nicht neu. DXVK findet dann kein Gerät, und
      LaunchHealth geht zu WineD3D weiter, obwohl der Weg ginge.
    - Ohne `VK_EXT_graphics_pipeline_library` kompiliert DXVK Pipelines beim Zeichnen. Das gibt Ruckler beim ersten
      Mal (dappermint: Portal min. 27 bei Ø 72 FPS).
    - Die beiden Patches gehören nach Mesa. Bei jedem neuen Pin prüfen, ob sie noch nötig sind.
  - **Stand 3.11.: Rebase auf `claude/ux-roadmap-next` 29e458a** (mit display-polish, Engine-Stücken A/B/C, Spieletest,
    compat-db). So sind die Konflikte gelöst:
    - LaunchHealth:
      - Ohne Vulkan-Layer und ohne KosmicKrisp ist die D3D9-Leiter nur „WineD3D“ (Stand 1.11.). Mit KosmicKrisp ist
        sie „DXVK, WineD3D“.
      - Die Leiter mit Quellen-Hinweis (AGW) gibt `kosmicKrisp` weiter. Für D3D9 gibt es keine Hinweise.
      - `saved(_:for:)` behält nur Leitern, die hinten gewachsen sind. Ein D3D9-Spiel, das „WineD3D“ bestätigt hat,
        fängt mit KosmicKrisp also neu an, mit DXVK.
      - Das Mafia-II-Profil (`graphics: wined3d`) ändert bei Automatisch nichts, die D3D9-Leiter fragt das Profil nicht.
    - GameLog: DXVKs Fehlerzeilen zählen nur für einen Start auf DXVK, so wie es die Base vorsieht. „No adapters found“
      und „Failed to create Vulkan device“ kommen als Zeichen dazu.
    - Engine: Der Build hat das Engine-Fix und D3DMetal als eigenen Parameter, dazu `kosmickrisp` und `dxvk`.
    - Komponenten: Das `optional` der Base (für D3DMetal und enginefix) trägt auch `kosmickrisp`. `dxvk` (Upstream)
      ist jetzt `propose`: Neuere Releases kommen als Pull Request.
    - Getestet nach dem Rebase: LaunchHealth, EngineLayout, ShaderCaches, ProfileFiles, Strings und pytest (63).
      EngineRollbackTest mit echter Prozessliste (`prefixSwitch()` über `engineForStart`, dort steckt auch der
      D3D9-Teil dieses Zweigs) lief am 3.11. nach dem ps-Hänger grün.
  - **Mit `claude/staging-031`** gibt es drei Konflikte, bei 285dd99 und schon bei b2ee5e5 (`git merge-tree`):
    - `Engine.prepareLaunchEnvironment` braucht `environment` und `vulkan`.
    - `engineForStart` und `useHeld` brauchen den D3D9-Ordner, auch für gehaltene Builds.
    - In `LibraryModel` kommen `programChanged` und der Vulkan-Treiber zusammen.
    - Die Lösung ist ausprobiert und typgeprüft: `kosmickrisp-staging-merge.diff` in den Session-Notizen.
    - Dabei aufgefallen: `CX_ACTIVE_GRAPHICS_BACKEND` ist auf Staging ein Schalter, den ein Spiel setzen darf
      (`GameEnvironment`). Auf MoltenVK bleibt der Wert des Spiels stehen. KosmicKrisp braucht „wined3d“ und setzt es.
  - **Live-Test:** `docs/LIVE-TEST-KOSMICKRISP.md` (Mafia II, Left 4 Dead 2 nur Einzelspieler wegen VAC, The Stanley
    Parable). `tests/kosmickrisp/stage-live-test.sh` nennt KosmicKrisp jetzt in der eigenen Liste eines Testbaus, weil eine
    geänderte `Components/manifest.json` seit den signierten Listen nicht mehr zählt. Der erste Lauf vom 4.11. (Mafia II):
    46–60 FPS, Stopps von 3–7,7 s, dunkle Rechtecke, GPU ~1 %, leerer Mesa-Cache.
- **PR #13** (Entwurf): Layer-Fixes (freigegebene `CAMetalLayer`, Speicherleck pro Frame, Abbau, Retina pro Fenster).
  Kompiliert, aber ungetestet, weil der Layer unter winecx nicht läuft (siehe oben).
- **MetalFX auf der exportierten Metal-Queue** verlässt sich darauf, dass MoltenVK synchron einreicht. Mit
  `MVK_CONFIG_SYNCHRONOUS_QUEUE_SUBMITS=0` könnte das Upscaling ein halbfertiges Bild lesen.
- **`steamwebhelper-wrapper.c`** startet den echten Helper ohne Job-Object. Wird der Wrapper beendet, bleibt CEF
  verwaist (passt zu den bekannten Shutdown-Hängern).

### Lieferkette

- **Nächtliche Daten:** `components.yml` und `profiles.yml` schlagen nur noch Pull Requests vor (`bot/components`,
  `bot/profiles`). Erst mit deiner Signatur erreicht etwas die App. umu-protonfixes und AreWeAntiCheatYet werden weiter
  ab `HEAD` gelesen, darum prüft der Validate-Schritt `dllOverrides` und `arguments` (Audit M1). Siehe „Nur geprüfte
  Komponenten ausliefern“ oben.
- **Build-Eingaben festgelegt** (signed-updates, 3.11.): `graphics.yml` prüft jeden Klon per Tag gegen seinen Commit
  (Wine, DXMT, LLVM, SDL) und jeden Download gegen seine SHA-256 (3Shain-Toolchain, Gcenx-Archiv, inotify-Header,
  dieser über den Commit statt den Tag; meson mit `--require-hashes`). `tools.yml` prüft das cabextract-Archiv,
  `release.yml` installiert dmgbuild mit Prüfsummen. `brew install` endet mit eigenem Fehler statt `|| true`. Die
  Toolchain-Prüfsumme ist die vom 3.11. (GitHub hat für das Asset von 2023 keinen Digest). Ein neuer Wine-, DXMT- oder
  LLVM-Stand braucht jetzt auch den neuen Commit in `graphics.yml`. Die Actions selbst sind seit dem Audit auf
  Commit-SHAs festgelegt, Dependabot hält sie aktuell.
- **Erster Lauf der Lizenz-Pakete (PR #14).** Nach den ersten Releases mit Lizenzen und Quellarchiv prüfen, dass
  `update-components.py` weiter genau ein Asset pro Komponente findet. Beim nächsten DXMT-Update die Lizenz prüfen
  (v0.80 ist MIT, neuere DXMT-Versionen LGPL).

### Steam und Start

- **Steams erstes Update auf einem frischen winecx-Prefix** (früher „rund 11 Minuten“) – Ursache gefunden und behoben
  (29.10., Branch `claude/first-start-6-1-18d92f`, siehe Roadmap 6.1):
  - Nightforge selbst hat die Schleife ausgelöst. Beim Entpacken schreibt Steam Valves `steamwebhelper.exe` zurück. Die
    Einrichtung sah das alle 2 s, tauschte den Wrapper ein und startete Steam neu – mitten in der Installation. Der
    Bootstrapper begann dann wieder mit „installed version 0“, alle 13 s (124-mal in 30 Minuten). Nur wenn die Installation
    zufällig zwischen zwei Prüfungen fertig wurde, ging es weiter.
  - Jetzt liest `SteamBootstrap` Steams Update-Log (nur Marker, die Steam nicht übersetzt). Getauscht und neu gestartet
    wird erst, wenn der neue Client läuft; `stopSteam` und die Hänger-Erkennung warten eine Installation ab.
  - Dazu zwei kleinere Fehler: Der allererste Start mit `-noverifyfiles` prüfte keine Updates und stand 92 s, bis
    Nightforge Steam neu startete. Jetzt startet Steam ohne `-noverifyfiles`, bis der Client da ist, und ein solcher
    Stillstand wird nach 15 s beendet. Und das Quit-Skript beendete Steam ohne `-noverifyfiles`, worauf Steam Valves Helper
    über den Wrapper installierte.
  - Danach hing noch der Neustart nach dem Tausch (93 s): gestartet, während das alte Steam noch beendet wurde. Jetzt
    startet die Einrichtung Steam nur neu, wenn Valves Helper schon läuft, wartet vorher, bis alles von Steam weg ist,
    und startet einen Client, der nach 20 s nicht hochgekommen ist („Client version“ in `console_log.txt`), noch einmal.
  - Gemessen: mit dem Schleifen-Fix 4:39 bis zum Anmeldefenster, im zweiten Lauf (57cb377) 4:13, davon 93 s der hängende
    Neustart, im dritten (a40e22a) 3:09, davon 26 s der hängende Neustart bis zum 20-s-Netz.
  - Der erste Neustart nach dem Update hing in allen drei Läufen beim Einlesen des Browser-Profils (nach „This is Chrome
    version“). Verdacht: Valves Browser hatte seinen Cache (`htmlcache`) halb angelegt, als er beendet wurde (im ersten
    Lauf, 2 s nach dem Client-Start beendet, hing nichts). Seit dem 29.10. leert die Einrichtung den Cache vor dem Neustart
    (vor der Anmeldung steht nichts darin). Ziel um 2:40 – beim nächsten frischen Durchlauf prüfen.
  - Nicht gemacht: den Wrapper schon im ~1-s-Fenster zwischen „Shutdown“ und dem Browser-Start tauschen (schnelleres
    Abfragen). Der neue Client prüft in genau diesem Fenster seine Dateigrößen und lädt einen zu früh getauschten Helper
    neu herunter.

### Leistung

- **Downloads** (erledigt auf `claude/perf-031`, 3.11.): Der Blick alle 3 s liest nur noch die Manifeste der ladenden
  Steam-Spiele (`LibraryModel.lookAtDownloads`, `LibraryScanner.downloadLook`/`takeLook`). Alles außer Fortschritt
  (fertig, weg, Größe ermittelt, Platte voll, Mac-Fassung unterwegs, Epic/GOG) und jeder zehnte Blick gehen an den
  vollen Scan. `downloading/<id>` wird höchstens alle 15 s vermessen (`StagingSizes`), auch bei „Aktualisieren &
  spielen“ (vorher jede Sekunde). Die Geschwindigkeit rechnet mit dem Zeitpunkt der Messung, nicht des Blicks
  (`stagingMeasured`; `DownloadRate.add` nimmt keine Probe ohne neuere Messung), so bleiben Geschwindigkeit und
  Restzeit richtig; der Balken springt dafür alle 15 s. Live: ein Download über ein paar Minuten, Zeile „x MB/s · y
  min“ ruhig und plausibel, am Ende „bereit zum Spielen“ wie bisher.
- **SwiftUI:** `LibraryModel` ist ein `ObservableObject` mit 26 `@Published`, jede Änderung zeichnet alles neu.
  `@Observable` (ab macOS 14) oder das Modell aufteilen.
- **`MacSteam`** (Teil erledigt auf `claude/perf-031`, 3.11.): `quit()` wartete jede Sekunde bis zu 20 s auf das Ende,
  der Stand-in im Testzuhause alle 0,5 s. Jetzt sagt es der Kernel (`ProcessEnd.wait`, eine Exit-Quelle je Prozess).
  Ohne brauchbare pid (NSRunningApplication meldet manchmal -1, dann `clientPID`) bleibt die alte Sekunden-Abfrage
  als Rückfall. Offen: `guardWindows()` schaut weiter jede Sekunde, ob Steams Fenster aufgegangen ist; dafür
  passen Workspace-Meldungen (Start, Einblenden, Aktivieren), keine Exit-Quelle. `prepare()` fragt während der
  Einrichtung auch jede Sekunde (nur beim ersten Start).

### Wartbarkeit

- `LibraryModel`, `Engine` und `LibraryView` haben je über 1000 Zeilen. Den SDK-Fallback gibt es 7-mal
  (`build.sh`, `tests/*/run.sh`), dazu etwa 10 eigene Process-Helfer und mehrfach definierte Pfadkonstanten.
- **`engine/patches`:** Die Patches werden in Glob-Reihenfolge angewendet (`frame-log` baut auf `metalfx-fit-window`
  auf, sortiert aber davor). Nummerieren und eine README mit Upstream-Stand anlegen; ein Umbenennen löst auf `main`
  einen neuen Grafik-Build aus.

### Audit 0.4.0: Leistung und Direct (24.12.2026)

Liste mit Belegen und Messabläufen: `docs/AUDIT-0.4-LEISTUNG.md`. Offen:

- [ ] Messläufe 1 bis 5 dort: Rechenzeit vorher und nachher, welche Abfrage das Bild anhält (`stoer-probe` im Notizordner), Speicher der Seite hinter dem Spiel,
      Fernsehbild bei Verbinden, Abschalten und Spielstart unter der Frage, Direct am Fernseher.
- [x] **Entscheidung** (Heinzel, 24.12.): feste Grenze 60 an 75, 100, 144 und 165 Hz. Der Bildschirm machte daraus 37,5, 50, 48 und 55 Bilder (gerechnet), jetzt
      nimmt Nightforge 75, 100, 72 und 83 (`GameOptions.fitting`). Nie über die Grenze, die das Profil eines Spiels setzt. An so einem Bildschirm nicht gesehen.
- [ ] (später) Vorhang 1 s statt 2 s bei bewährten Wegen. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): ja, nach 0.4.0.
- [x] `wakeIfIdle`: das vordere Programm erst lesen, wenn es entscheidet (`InputRouter`).
- [ ] (später) `SteamPriority`: das Skript mit Dienstklasse `.utility`, nach einer Messung.
- [ ] (später) Das einzelne Bild von 126 ms in God of War am 24.12., Ursache unbekannt.

## Audit 0.4: Startweg und Selbstheilung (24.12., Zweig `claude/audit-start-04`)

Befunde, Belege und die Startliste stehen in `docs/AUDIT-0.4-START.md`. Hier nur, was offen ist.

- **Live prüfen, neue Regel:** Ein bewährter Weg behält seinen Beleg, wenn der Spieler ein Spiel kurz nach dem Bild selbst beendet
  (Hände an Taste, Maus oder Pad, `HandsWatch`). Mit Thomas: God of War zweimal binnen einer Minute nach dem Bild über das
  Spielmenü beenden, im Protokoll steht „the player was at the controls“, der dritte Start trägt `known: true`. Ohne Thomas die
  Gegenprobe: OxyRail von außen beenden, ohne Eingabe, im Protokoll steht „once: its proven way stays“. Zählen dabei Eingaben
  eines Skripts als Hände, muss die Regel sie ausnehmen.
- **Ruhezustand in den ersten drei Minuten:** behoben (`SleepWatch`): Die Schlafzeit zählt nicht mehr als Lauf- oder Bildzeit, und
  ein Spiel, das nach dem Aufwachen fehlt, wird nicht beurteilt. Live ansehen: Spiel ohne Beleg starten, 10 s nach dem Bild Deckel
  zu, nach fünf Minuten auf, Protokoll lesen.
- **Der erste Weg ohne Beleg wird nach einem frühen Ende über das Spielmenü verlassen**, auch wenn er lief. Für eine genannte
  Ursache ist das seit dem 22.12. abgefangen (`ruledOut`), sonst nicht. Richtungsfrage 1.
- **Ein verlassener Weg kommt nicht wieder:** REANIMAL bleibt auf diesem Mac auf `dxmt -dx11`, obwohl D3DMetal seit dem 23.12.
  läuft. Gelernte Abhilfen verfallen ebenso nie. Richtungsfrage 4: nach einem Update einmal neu prüfen, nach 0.4.0 (Heinzel, 24.12.).
  Entwurf vom 25.12. in `docs/AUDIT-0.4-START.md` („Entwurf zu Richtungsfrage 4“), nicht gebaut: Eine von uns gesetzte Marke je
  Behebung gibt dem verlassenen Weg genau einen Probestart, der bewährte Weg behält dabei seinen Platz. Vor der nächsten
  signierten Liste zu klären: REANIMALs Profil in `profiles/mac.json` nennt `dxmt` und gilt dann für alle, die es zum ersten Mal
  starten; soll es D3DMetal sein, erst zehn Minuten dort zeigen (25.12.: zehn Minuten ohne Absturz, aber nur am Warnhinweis vor dem Menü,
  dort wartet es auf eine Taste. Es fehlen zehn Minuten im Spiel). Einem Mac, der `dxmt -dx11` schon gelernt hat, hilft das Profil
  nicht (dieselbe Leiter, der Stand bleibt). Thomas entscheidet beides.
- **Stehendes Bild und Ende kurz nach dem Bild bleiben für den Spieler unausgesprochen.** Richtungsfrage 3, für TEXTE.
- **Geänderte Spieldateien:** Das Spiel zählt als nie gestartet, der bewährte Grafikweg bleibt nicht vorn (OxyRail, 21.12.). Nach
  0.4.0.
- **DirectX-Liste:** Die geladene `agw.json` ist vom 2.11. und hat kein `directX`. PR 40 vom 24.12. enthält sie und wartet auf
  Thomas' Signatur; danach prüfen, dass `agw.json` auf `main` den Schlüssel trägt.
- **Vier Spiele laufen und gelten nicht als bewährt** (Hydroneer, Dishonored, Batman, Alan Wake), weil Spieletests nichts lernen.
  Je ein normales Play von gut drei Minuten.

## Audit 0.4: Konsolenmodus mit dem Controller (24.12., `docs/AUDIT-0.4-KONSOLE.md`)

- [ ] (ansehen) Am Gerät prüfen: „Konsolenmodus?“ mit ○ ablehnen, eine Minute warten, sie bleibt weg.
- [ ] (ansehen) Am Gerät prüfen: mit offenen Updates zweimal △ (Liste auf, Liste zu).
- [x] R1, Tour-Satz: „Mit R1 in die Bibliothek, mit L1 zurück.“ (Heinzel, 24.12.)
- [ ] (ansehen) R2 bis R5 aus der Befundliste. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): nach der Empfehlung. Gebaut am 25.12.: L1 und R1 stehen
  neben „Startseite“ und „Bibliothek“ (R3; sie weichen, solange rechts ein Update oder die Netzteil-Warnung steht), ○ in der Ein/Aus-Rückfrage geht zuerst zur Liste
  zurück (R5). So bleiben: □ „Details“ steht nicht auf der Startseite (R2, vier Hinweise wie gezeichnet), △ und ⧉ wirken auf der Spielseite, ohne dort zu stehen (R4).
- [x] „○ Zu den Spielen“ steht auf den Seiten der Ersteinrichtung nicht mehr.
- [x] Nach der Update-Liste geht die Hervorhebung dorthin zurück, wo sie war, oder ganz weg, wenn sie nirgends stand (25.12.,
      `PadRules.highlightAfterList`). Am Gerät nicht gesehen.

## Aus PR 28 übernommen (27.12.)

- [ ] (später) MetalFX Frame Generation für schwere Spiele unter 60 Bildern: prüfen, ob D3DMetal sie Spielen anbietet. Kostet etwas Eingabeverzögerung.
- [ ] (später) DirectX 12 hat keinen Rückfall: Scheitert D3DMetal, ist Schluss. Mit KosmicKrisp und vkd3d neu prüfen.
- [ ] (später) DirectX 8 und älter laufen nur über WineD3D. dgVoodoo2 wäre ein Weg, zuerst die Lizenz für die Weitergabe klären.
- [ ] (später) OpenGL-Spiele, die 4.3 oder neuer brauchen, starten nicht. Möglicher Weg: Zink auf KosmicKrisp.
- [ ] (später) Winetricks-Zuordnung (`GameLog.winetricksVerb`): XNA (`xna40`) und echtes .NET (`dotnet48`), wo wine-mono nicht reicht.
- [ ] (später) Zwischensequenzen in Unreal und Unity (Media Foundation, H.264) gezielt prüfen.
- [ ] (später) Macs mit wenig Speicher: Steam bei schweren Spielen beenden statt verstecken.

## VR (Hauptthema von 0.5, Thomas 27.12.)

- [ ] (später) **Bildrate: zuerst die Tessellation prüfen** (Thomas über Heinzel). Gemessen am 7.12. ohne Brille, auf Akku: Gunman Contracts im Hauptmenü 63 statt 72 Bilder je Sekunde, 1680×1760 je Auge, GPU 100 % belegt
      mit 15,9 ms je Bild, 13,9 hat sie bei 72 Hz. Der Reihe nach:
  - [ ] Zeichnet das Spiel überhaupt Tessellation? VR läuft über DXMT 0.80, und das zeichnet sie im Selbsttest gar nicht. Dann gäbe es hier nichts zu sparen, erst mit DXMT 0.81.
  - [ ] Falls ja: im Spiel oder über die Obergrenze im Grafikweg senken, vorher und nachher messen, dieselbe Szene, am Netzteil.
  - [ ] Falls nein: weiter mit der Tabelle „Leistung: was als Nächstes zählt“ in `docs/ENTWURF-VR.md`, Abschnitt 4, auf dem VR-Zweig.
- [ ] (später) Alles Übrige steht im Plan auf `claude/vr-prototyp-04-1a62b0` und wartet auf die Runde mit der Brille.

## Audit 0.4: Sicherheit, Stabilität, Code (24.12., `docs/AUDIT-0.4-CODE.md`)

- [x] Text in den Einstellungen: „Keine Daten an Nightforge. Für Cover, Infos und Updates fragt die App Steam, GOG, Epic und GitHub. …“ (Heinzel, 24.12.)
- [ ] (Thomas) Thomas: derselbe Satz in README und FAQ (Vorher/Nachher liegt vor). VR ist entschieden: erst in 0.5, die Texte nennen keine Version (27.12.).
- [x] `direct.look` ist nicht mehr im Release (Heinzel, 24.12.): Der Schalter heißt jetzt `gameTest.directLook`, und `build.sh` lässt den privaten Aufruf aus der
      Bibliothek eines Release-Baus weg.
- [ ] (später) `console.macScreenOff` steckt ausgeschaltet im Release und bleibt es in 0.4.0 (entschieden am 25.12., siehe „`MacScreen`“ oben). Von Thomas am 25.12. bestätigt: „Ja, erst danach“.
- [ ] (später) Wine-Sandbox live prüfen, erst dann einschalten. Danach ein Test, der jeden Pfad unter `Engine.supportDir` gegen ihre Listen hält.
- [ ] (später) Nach 0.4.0: `enginefix.yml`, `gamepad.yml`, `kosmickrisp.yml` in einen lesenden Bau und einen Job zum Veröffentlichen teilen, mit
      Prüfsummen für SDL und Gcenx. Nicht vorher: Jede Änderung daran baut und veröffentlicht die Pakete neu.
- [x] Tests für den Ablauf von `TVPicture` (25.12., `tests/TVPictureTest`, ein gespielter Fernseher, kein Bildschirm wird angefasst). Dabei behoben:
      Ging der Konsolenmodus zu Ende, während der Fernseher weg war, kam er mit Nightforges 4K zurück und blieb so; und wer Nightforge bei offener
      Frage „Siehst du das Bild?“ beendete, galt als „Ja“, die Frage kam nie wieder. **Am Fernseher:** beide Fälle einmal nachstellen.
- [x] Test für `EpicStore.refuseOtherLauncher` (25.12., `EpicTest`): Der alte wäre auch ohne die Sperre grün gewesen, weil dort gar kein legendary liegt.
- [ ] (später) Nach 0.4.0: toter Code, `LibraryModel.swift` teilen.
- [ ] (Release) Mit DXMT 0.81 die Lizenz in `components/sources.json` wieder auf LGPL-2.1-or-later stellen. 0.80 steht unter MIT, dort stand bisher das Falsche.
      Auf `claude/release-mit-pr64-04` passt beides zusammen: Das Muster nimmt den neuen Dateinamen, 0.80 bleibt mit MIT stehen, und 0.81 wird erst vorgeschlagen, wenn Thomas Ja gesagt hat.

## Audit 0.4: Texte, Barrierefreiheit, Lesbarkeit am Fernseher (24.12., `docs/AUDIT-0.4-TEXTE.md`)

- [x] Graue Schrift in Dialogen `#B4BCC7` statt `#9AA3AF`, Schleier der Cover-Zeichen 0,75 statt 0,62 (Heinzel, 24.12.). Am Bildschirm noch nicht angesehen.
- [x] „… hat sich gleich wieder beendet. Drück noch einmal auf „Spielen“.“ (Heinzel: ja) **gebaut am 25.12. (`claude/start-rest-04`, `EndedAgain`).** Vorher sagte Nightforge an vier Stellen nichts: Bild und Ende in den ersten Sekunden; erstes kurzes Ende eines bewährten Wegs ohne Bild, wo kein stiller zweiter Start folgt (eigener Launcher, Cheat-Schutz); Absturzbericht nach dem Bild, sobald das Spiel weg ist; Ende kurz nach dem Bild oder ohne Bild in den ersten drei Minuten. Nicht gesagt wird er nach „Spiel beenden“ über Nightforge, nach einem Ende an einer Frage des Spiels, wenn seit dem Bild (ohne Bild: seit dem Start) Taste, Maus oder Pad benutzt wurden (außer bei einem Absturzbericht), wenn Nightforge selbst neu startet, bei „läuft noch oder hängt“, im Spieletest. Er wartet, bis Nightforge zurück ist, höchstens 30 s, und entfällt, wenn dann schon eine andere Meldung oder „Willkommen zurück“ steht, ein neuer Start begonnen hat oder ein anderes Spiel läuft. Gezeigt wird er wie „… wurde beendet, bevor … gestartet ist“. `tests/EndedAgainTest`; Gegenprobe mit dem alten `LibraryModel` und einer stummen Regel: 15 Prüfungen rot.
- [ ] (ansehen) Live, normales Play (im Spieletest erscheint der Satz nie): OxyRail 20 bis 40 s nach dem Bild von außen beenden, ohne Eingabe. Der Satz steht in der Bibliothek, im Protokoll „ended again right away: said on its page once Nightforge is back“. Danach dasselbe mit Beenden über das Spielmenü: kein Satz.
- [ ] (später) Hinweis bei stehendem Bild. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte): nach der Empfehlung, also nicht in 0.4.0. Ein Fehlalarm stünde
  über einem laufenden Spiel, und die Schwellen von `StillPicture` hat noch keine Runde mit vielen Spielen gesehen. Der nächste Start nimmt schon heute von selbst den
  nächsten Weg.
- [ ] (Thomas) Thomas: zwei Sätze im Versionstext, FAQ (Vorher/Nachher in `AUDIT-0.4-TEXTE.md`).
- [ ] (ansehen) Live: VoiceOver einmal mit den Ohren, dazu „Transparenz reduzieren“ und „Kontrast erhöhen“ je einmal einschalten (zusammen 10 min).
- [x] Spielmenü: In der Download-Zeile nur den Namen kürzen, nicht die Restzeit („Kingdom Come: D…och 1 Std., 30 Min.“).
- [x] `HintBar`: VoiceOver liest Taste und Wort zusammen.
- [x] Epics Grund bei einer abgelehnten Anmeldung auf Deutsch und Englisch (25.12., `claude/downloads-rest-04`, `EpicSignIn.refusal`). Vorher stand dort immer
      legendarys letzte Zeile, „Login attempt failed, please see log for details.“: Der Grund steht darüber. Unterschieden wird nur, was belegt ist: Epic will erst
      etwas bestätigt haben (der eine Code, den legendary 0.21.1 selbst nennt), Epic nicht erreichbar, Störung bei Epic (ab 500). Alles andere: der allgemeine Satz,
      Epics Code steht in `wine.log`.
- [ ] (später) Offen: Kommt eine Ablehnung mit einem anderen Code vor, steht er in `wine.log` („Epic's sign-in didn't work“). Dann dafür einen eigenen Satz.

## Audit 0.4: Downloads, Updates und Käufe (24.12., `docs/AUDIT-0.4-DOWNLOADS.md`)

- [ ] (ansehen) Live, 10 min: Epic und GOG mit je zwei Downloads, WLAN aus und an, dann Internet weg bei stehendem WLAN (Ablauf 1). Erst das zeigt, ob
      `DownloadLine` die Zeilen der Ladeprogramme ohne Internet erkennt.
- [ ] (ansehen) Live, 15 min: Steam-Download auf ein volles Laufwerk, Platz schaffen, „Weiter laden“ (Ablauf 2).
- [ ] (ansehen) Live, je 5 min: Abmelden und Laufwerk abziehen während eines Downloads (Abläufe 4 und 5), Epic nach einem Neustart fortsetzen (Ablauf 3).
- [x] Neben „Pausiert“ steht der Grund (25.12., `claude/downloads-rest-04`, `DownloadLine.words`): „kein Internet“, „Epic Games nicht erreichbar“, „bei Epic Games
      anmelden“, „T7 anschließen“. Überall derselbe Text: Download-Liste, großer Knopf, Spielmenü, Einstellungen › Speicher, VoiceOver. Steams Pause bleibt „Pausiert“,
      ihren Grund kennt Nightforge nicht. Im Spielmenü steht ein zu langer Grund nur als „Pausiert“, sonst bliebe vom Spielnamen nichts übrig.
- [x] Der zweite in Epics oder GOGs Schlange steht als „Wartet“ da, mit Uhr statt Pausezeichen und stehendem Balken (25.12., `DownloadLine.standing`), auch solange
      der Store ein anderes Spiel aktualisiert.
- [x] „Laden“ bei einem Windows-Spiel ohne Spiele-Engine fragt jetzt „Die Spiel-Engine fehlt“ mit „Einrichten“ (25.12., `EngineMissing`): dieselbe Einrichtung wie
      beim ersten Start. Gilt auch für Demos und Gratisspiele.
- [ ] (ansehen) Live, im Ablauf 1 und 5 mit ansehen: die Gründe und „Wartet“ am Fernseher lesbar, langer Laufwerksname in der Liste.
- [ ] (ansehen) Live, 5 min: „Einrichten“ mit umbenanntem Engine-Ordner. Belegt ist nur aus dem Code, dass die Einrichtung Vorhandenes überspringt und Steam angemeldet findet.

## Audit 0.4: Schluss (25.12., `docs/AUDIT-0.4-SCHLUSS.md`)

Alles, was nach den sieben Audits dazukam, von drei frischen Prüfern gelesen: 29 Befunde, 26 behoben, drei bleiben mit Absicht. Hier nur, was offen ist.

- [ ] (ansehen) Epic-Spiel, das im eigenen Ordner speichert, auf ein Laufwerk verschieben, spielen, speichern: In legendarys Liste steht als `save_path` der neue Ordner, und der Stand
      kommt in der Cloud an (B1).
- [ ] (ansehen) In einem Spiel zweimal das Menü für ein paar Sekunden öffnen, danach neu starten: Die Bildgrenze bleibt, wo sie war (C2).
- [ ] (ansehen) Ein Spiel starten, während der Fernseher noch auf sein neues Bild umstellt: kein zweiter Bildwechsel unter dem Spiel (A1).
- [ ] (später) Spiel nach ⌘Tab im Hintergrund: Zeichnet es dort kaum, könnte es als zu langsam gelten. Vor dem ersten Profil mit `whenSlow` ansehen.
- [x] GOG: gogdl löscht beim Hochladen in der Cloud auch, was auf dem Mac fehlt. Bestätigt und behoben am 30.12. (`claude/spielstand-cloud-05`, nächster Abschnitt).

## Cloud-Abgleich bei GOG und Epic verliert keine Stände mehr (30.12., `claude/spielstand-cloud-05`)

Nachgestellt mit den unveränderten Programmen aus dem Quelltext (gogdl 1.4.0, legendary 0.21.1) gegen einen eigenen Server auf 127.0.0.1. Der Verdacht stimmt, und er war nicht der einzige Weg
(`docs/AUDIT-0.4-DATEIEN.md`, Nachtrag vom 30.12.). 0.4.0 ist betroffen.

**Die Regel (`CloudSaveRecord`).** Nightforge merkt sich je Spielstandordner, was dieser Mac und die Cloud zuletzt gemeinsam hatten, nach Inhalt, nie nach der Uhr. Der Merker gilt nur für diesen Ordner: Die Windows- und die Mac-Version haben je
einen, ein neu angelegter Ordner fängt von vorn an (nicht, wenn das Spiel ihn in einer offenen Runde selbst neu anlegt), ein Umzug nimmt ihn mit. Ein Stand ersetzt einen anderen nur, wenn der andere der gemerkte ist. Auf beiden Seiten geändert oder nichts gemerkt und verschieden: Nichts bewegt sich, die Cloud bleibt,
der Stand dieses Macs liegt in `Backups/`. Was auf einer Seite fehlt, wird auf der anderen nie gelöscht. Was ein Holen ersetzt, liegt vorher in `Backups/`; klappt das nicht, wird nichts geholt. Läuft das Spiel, kommt nichts mehr in seinen Ordner.

- [x] GOG (`GOGCloudSaves.swift`): gogdl bekommt den Ordner des Spiels nie. Nachgesehen wird mit einem leeren Ordner und einem Namen, den es in der Cloud nicht gibt: Dabei kann nichts hochgehen, auch wenn GOG fälschlich „nichts da“ (404) sagt.
      Geholt wird in einen leeren Ordner, hochgeladen aus einem eigens gefüllten, in dem jede Datei der Cloud mit ihrem Inhalt liegt. Danach holt Nightforge den Stand noch einmal und vergleicht; erst dann gilt er als angekommen.
      War die Cloud gefüllt und ist plötzlich leer, bewegt sich einen Tag lang nichts.
- [x] Epic (`EpicCloudSaves.swift`): entschieden wird nach Epics Liste der Stände, nicht nach dem Datum der neuesten Datei. legendary arbeitet in einem eigenen Ordner; ein geholter Stand kommt erst an seinen Platz, wenn er vollständig ist, und ein
      gesendeter gilt erst als gesichert, wenn er vollständig zurückkam. Fehlt ein Teil, geht er gleich noch einmal hoch.
- [x] **Gegenprüfung vom 30.12.:** weitere Abläufe, die Stände verloren oder den Abgleich für immer anhielten, behoben: Wechsel zwischen Windows- und Mac-Version, eine falsche leere Liste, halbe Stände bei Epic, ein Holen, das länger dauert
      als der Start wartet, Umzug, Stände aus 0.4.0 im Spielordner, Sommerzeit, Ende mitten im Holen, von Hand gelöschte Spiele mit mitgelieferten Ständen, andere Großschreibung, zu viele Dateien, zwei Speicherordner.
- [x] **Zweite Gegenprüfung vom 30.12.:** zehn Lücken geschlossen (Tabelle im Audit). Ein Update des Spiels legt vorher eine Kopie der Stände an, die im Spielordner liegen, und was es dort ersetzt, geht nicht hoch.
      Lässt sich der Ordner aus einem anderen Grund nicht kopieren (zu groß, nicht lesbar), läuft das Update mit einer Zeile in `wine.log`: Sonst bekäme das Spiel nie wieder eins.
- [x] **Dritte Gegenprüfung vom 30.12.:** fünf Lücken rund um diese Kopie geschlossen (Tabelle im Audit). Es gibt sie auch, bevor der Speicherordner vermerkt ist; ist nicht zu erfahren, wo er liegt, startet das Spiel dieses Mal ohne Update.
      Bis zu 20 Kopien je Spiel, zusammen höchstens 1 GB, die letzten drei immer. Update und Abgleich eines Spiels warten aufeinander. Fehlt für die Kopie der Platz (sie selbst und 100 MB), startet das Spiel ohne Update, mit einem Satz dazu.
      Ein Fall stand hier zu Unrecht als behoben: ein Update, das zwischen dem Ende des Spiels und dem Abgleich beginnt.
- [x] **Vierte Gegenprüfung vom 31.12.:** acht Lücken geschlossen (Tabelle im Audit). Vor einem Update geht eine offene Runde hoch, das Update wartet darauf höchstens 30 s. Ging sie nie hoch und ersetzt das Update ihren Stand,
      heißt es „Zwei verschiedene Spielstände“: Die Runde liegt in `Backups/`, der nächste Start holt den Stand der Cloud. GOG wird vor jedem Update nach dem Speicherordner gefragt.
- [x] **Fünfte Gegenprüfung vom 31.12.:** sechs seltene Reste behoben (Tabelle im Audit): volles Laufwerk mitten im Holen und danach gespielt, zwei Updates und dazwischen an Nightforge vorbei gespielt, zwei Kopien zur selben Zeit.
- [x] Runden, deren Ende Nightforge nicht sah (Einstellung „Beenden“, Absturz, Mac aus, kein Netz), gehen beim nächsten Öffnen oder Start hoch, nach derselben Regel. Ein Start wartet deshalb nicht länger: Der Stand geht neben dem Spiel hoch. Ohne Netz geöffnet heißt es nicht mehr „keine Cloud“.
- [x] Kosten: GOG vor einem Start ein Aufruf von gogdl wie bisher, bei Neuem in der Cloud einer mehr, der alles holt. Nach einer Runde mit Änderungen Nachsehen, Hochladen und einmal alles zurückholen. Epic: vor einem Start `list-saves`, bei Neuem ein
      Holen; nach einer Runde Liste, Hochladen, Liste, einmal zurückholen. Ohne Änderung bleibt es bei einem Aufruf.
      Gegen den eigenen Server (20 Dateien zu 250 KB): Start wie bisher (GOG 0,1 s, Epic 0,2 s), Runde mit Änderung GOG 0,3 statt 0,1 s, Epic 1,1 statt 0,6 s. Mit einem echten Konto nicht gemessen.
- [x] Stände im Spielordner (Epic): Es zählen und sichern nur die Dateien, die Epics Listen nennen (`SaveFilter`), wie groß das Spiel auch ist.
- [x] Ein Konflikt hat einen eigenen Satz. Das Blatt kommt dafür einmal, danach die Zeile „Zwei verschiedene Spielstände“, bis beide Seiten wieder gleich waren.
- [x] Prüfungen: `tests/CloudSyncTest` (gut 70 Fälle; dazu zufällige Reihenfolgen mit Neuinstallation, Umzug, falscher Uhr, Netzausfall, falschen Antworten und Abbruch: Kein Stand verschwindet, und jeder Konflikt hat einen Grund). `probe.sh` dort fährt
      dieselben Fälle mit den echten Programmen; vor jeder neuen Fassung von gogdl oder legendary laufen lassen.
- [ ] (entscheiden) Das Blatt zum Wählen: `docs/ENTWURF-SPIELSTAND-KONFLIKT.md`, zwei Varianten. Bis es da ist, bleibt ein Konflikt stehen: Beide Stände sind sicher, aber es geht nichts mehr hoch.
- [ ] (ansehen) Ein echtes GOG- und ein echtes Epic-Spiel: Live-Runde O in `docs/LIVETEST-0.4.md`.
- [ ] (später) **Epic: Konflikte ohne Grund nach einem neu angelegten Speicherordner.** Wird der Ordner von Hand entfernt oder neu geladen, während dieser Mac Ständen voraus war, die nie hochgingen, oder legt ihn das Spiel mitten in einer
      Runde neu an und er zieht danach auf ein anderes Laufwerk, stehen zwei Stände gegeneinander, obwohl niemand sonst gespielt hat. Es geht nichts verloren, aber auch nichts mehr hoch, bis das Blatt zum Wählen da ist (im Zufallslauf 4 von 9000 Reihenfolgen mit `STEPS=old`: Seeds 1651, 2027, 4387, 7737; höchstens 6 von 9000 mit den neuen Schritten, darunter 3181, 4677, 7923).
- [ ] (später) **GOG: grundloser Konflikt, wenn das Spiel genau beim Nachsehen speichert.** Steht die Datei in dem Augenblick leer da, gilt sie wie nach einem Absturz beim Speichern: Der Vermerk geht, und der zweite Versuch sagt Konflikt.
      Verloren geht nichts. Nötig wäre, eine leere Datei nach einer Runde ein zweites Mal anzusehen.
- [ ] (später) **GOG: 403 eines Verteilservers bei einem nie abgeglichenen Spiel.** Jedes 4xx außer 408 und 429 gilt als Antwort von GOG, das Update läuft dann mit dem, was vermerkt ist. Kommt die 403 von einem Server davor und ist noch
      nichts vermerkt, gibt es keine Kopie der Stände im Spielordner. Nötig wäre, eine solche Antwort an ihrem Inhalt zu erkennen.
- Grenzen: Wer von 0.4.0 kommt und eine nicht hochgeladene Runde hat, sieht nur noch dann einen Konflikt, wenn keine Kopie aus 0.4.0 den Stand der Cloud enthält: nach der allerersten Runde auf diesem Mac, oder wenn das Spiel seit der Kopie neu
  geladen oder umgezogen wurde. Hatte 0.4.0 einen Konflikt und spielt der PC danach weiter, gilt der Stand dieses Macs als abgeglichen: Nach einer Runde ohne Speichern heißt es „gesichert“, und der nächste Start holt den Stand vom PC; der von
  hier liegt dann in `Backups/`. In der Cloud wird nie etwas gelöscht, bei Spielen mit wechselnden Dateinamen wächst sie also. Bei GOG geht auch wieder hoch, was am PC gelöscht wurde und hier noch liegt: Ein dort gelöschter Speicherplatz kommt
  zurück. Ersetzt ein Update eine Datei, während eine andere aus einer nicht hochgeladenen Runde daliegt, ist das ein Konflikt. Bricht ein Update ab und wird das Spiel danach an Nightforge vorbei gespielt, holt der nächste Start den Stand der
  Cloud; der gespielte liegt in `Backups/`. Ersetzt ein Update einen Stand und wird das Spiel danach an Nightforge vorbei begonnen, geht der neue Anfang über den Stand der
  Cloud; der alte liegt in `Backups/`. Löscht jemand den Speicherordner von Hand, während eine Runde offen ist (Nightforge war beim Ende nicht da), und beginnt er an Nightforge vorbei neu, gilt der neue Ordner als der des Spiels: Der neue
  Stand geht hoch. Der alte liegt bei GOG vorher in `Backups/`, sonst geht nichts hoch; bei Epic bleibt er als eigener Stand in der Cloud, denn legendary löscht dort nur mit `clean-saves`, und das ruft Nightforge nie auf. Endet Nightforge bei
  Epic genau zwischen Einsetzen und Vermerk, und spielt gleich danach ein anderer Rechner, bleibt ein Konflikt. Kommt bei GOG ein Stand vom PC genau zwischen Nachsehen und Hochladen an, und sagt GOG im selben Augenblick fälschlich „nichts da“,
  ersetzt gogdl ihn. Ordner über 1 GB oder 10.000 Dateien gleicht Nightforge nicht ab und sagt es. Nach einem Kontowechsel mit leerer Cloud gehen die Stände dieses Macs in das neue Konto. Laden zwei Rechner im selben Augenblick hoch, meldet der
  eine einen Konflikt, und der andere kann beim nächsten Start dessen Stand bekommen; der eigene liegt dann in `Backups/`. Liegt bei Epic ein halber Stand eines anderen Rechners auf Ständen, die dieser Mac nie hatte, heißt es „noch nicht
  gesichert“, bis dort wieder ein ganzer liegt. Zwei Dateien in GOGs Cloud, die sich nur in der Großschreibung unterscheiden, gleicht Nightforge nicht ab.

## Audit 0.4: Dateien, Entfernen, Laufwerke, Spielstände (24.12., `docs/AUDIT-0.4-DATEIEN.md`)

- [x] Richtungsfrage 1: Die Frage beim Entfernen sagt jetzt „Spielstände, die das Spiel in seinem eigenen Ordner hält, gehen mit.“ (Heinzel, 24.12.)
- [ ] (später) **Cloud-Konflikt bei GOG und Epic.** Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte), nach 0.4.0: beide Stände mit Datum zeigen, der
  Spieler wählt, der vorige Stand wird aus `Backups/` wieder angeboten (Blatt aus ROADMAP 3.2). Heute: GOG überschreibt nach einem Konflikt mit dem Abgleich nach der
  nächsten Runde die Cloud mit den Ständen dieses Macs; bei Epic gewinnt das jüngere Datum. Die Stände dieses Macs sichert Nightforge vor dem Holen nach `Backups/`.
- [ ] (später) Dateien, Richtungsfragen 3 bis 5. Entschieden am 25.12. (Heinzel, Thomas überließ ihm die Punkte), nach 0.4.0: vor dem vollständigen Entfernen die
  Spielstände sichern; Beenden während „finishing“ wartet, bis es fertig ist; nach einem GOG-Konflikt ein eigener Satz.
- [ ] (ansehen) Live: Umzug beim Aufräumen abbrechen; der nächste Start nimmt `.nightforge-moving-<Spiel>` am alten Ort weg.
- [ ] (ansehen) Live: GOG-Konflikt nachstellen (ohne Netz spielen, woanders spielen, hier mit Netz spielen): kein „Dein Spielstand ist bei
      GOG.“, Zeile in `wine.log`.
- [ ] (ansehen) Live: Ersteinrichtung während „Windows-Umgebung“ abbrechen, zweiter Versuch läuft durch (leeres HOME).
- [ ] (ansehen) Live: Sicherung vor dem Holen bei einem Epic- und einem GOG-Spiel (Live-Lauf 4): Ordner in `Backups/`, Zeile in
      `wine.log`, Start nicht spürbar länger; bei Epic steht `save_path` in legendarys Liste.
- [x] Epic sichert auch vor dem allerersten Abgleich eines Spiels (`claude/dateien-rest-04`): Kennt legendary den Speicherordner noch nicht, fragt Nightforge erst nur
      danach (`sync-saves` mit `--skip-upload` und `--skip-download` zugleich). legendary 0.21.1 trägt den Ordner dann ein und überträgt nichts (`cli.py`, `sync_saves`).
      Kostet einen zusätzlichen Aufruf beim ersten Start nach dem Installieren, Dauer nicht gemessen.
- [ ] (ansehen) Live: Epic-Spiel mit Cloud-Ständen, frisch installiert, einmal starten. Danach steht `save_path` in legendarys Liste, bei vorhandenen Ständen liegt eine Sicherung in `Backups/`.
- [ ] (später) Nach 0.4.0: Epic-Spiele mit Ständen im Spielordner sichert Nightforge nicht (über 1 GB); dafür legendarys Ein- und Ausschlusslisten auswerten.
- [x] Entfernen fragt nach dem Stopp, ob Steam wirklich beendet ist (`Engine.removeGame`, für beide Steams, `claude/dateien-rest-04`). Läuft es noch oder ist es nicht zu sagen, bleibt das Spiel ganz,
      und die Meldung nennt den Grund. Bis fünf Minuten nach einem Spiel bekommt Steam 45 statt 20 Sekunden zum Beenden, wegen seiner Cloud-Stände.
- [x] `scripts/install.sh` kopiert die neue App daneben und tauscht dann (`claude/dateien-rest-04`). Schlägt die Kopie fehl oder bricht das Skript ab, ist die alte App da, eine laufende wird
      dafür nicht beendet. Braucht kurz Platz für beide.
- [ ] (ansehen) Live: das Skript einmal über eine vorhandene Installation laufen lassen, mit offener App (macOS fragt womöglich, ob das Terminal Apps ändern darf).
- [x] Epic meldet „Dein Spielstand ist bei Epic Games.“ nur, wenn legendarys Protokoll es belegt (25.12., `claude/downloads-rest-04`, `Legendary.saveUpload`):
      „Finished uploading savegame.“ oder „… is up to date“. Code 0 allein gilt als nicht angenommen, mit einer Zeile in `wine.log`; findet legendary gar keinen Stand,
      sagt Nightforge nichts. Die Wortlaute stammen aus legendary 0.21.1 selbst, ein echter Lauf steht aus.
- [ ] (ansehen) Live: nach einer Runde in einem Epic-Spiel mit Cloud „Willkommen zurück“ mit `wine.log` vergleichen. Grenze: legendary prüft nicht, ob Epic die Datei
      angenommen hat (`upload_save` schaut die Antwort nicht an). Mehr als legendarys Wort hat Nightforge nicht.
