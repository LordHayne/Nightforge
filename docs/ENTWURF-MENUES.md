# Entwurf: Menü-Audit – was der Spieler wählen, schalten oder auslösen kann

Stand 8.12.2026, Zweig `claude/menue-audit-04` (Stand = 0.3.7-Kandidat `0f7e8777` plus Doku). Nur gelesen, kein Code geändert.
Was 0.4 dazubringt, steht auf eigenen Zweigen; es ist in den Tabellen mit **[Zweig …]** markiert und in den Zahlen
getrennt ausgewiesen. Neue oder zusammengelegte Punkte heißen hier ‹Platzhalter A›, ‹Platzhalter B› …; bestehende Punkte
stehen mit ihrem heutigen deutschen Text (Fassung aus `Strings.swift`). Das Umbenennen macht der Nutzer.

Leitbild des Nutzers (8.12., laut gedacht, nichts davon entschieden): „Balanced bleibt weg“; „Automatisch“ entspricht dem
heutigen Weg „Schön & flüssig“; die Auflösung dieser Vorgabe bleibt, wie sie ist; denkbar ein zweites Profil für Shooter
und schnelle Spiele ohne FPS-Lock; die Wege D3DMetal/DXMT/DXVK sind für die meisten Spieler Technik und gehören nicht in
die erste Ebene. Maßstab: der Mac als Konsole – eine Konsole fragt wenig.

## 1. Kurzfassung

**Zählweise.** Ein Punkt ist ein Bedienelement, das der Spieler als eines sieht: ein Schalter, eine Auswahlgruppe (Segmente
oder Karten gelten als ein Punkt, ihre Werte stehen extra), ein Knopf, ein Menüeintrag, ein Textfeld. Reine Anzeigen,
„Abbrechen“/„OK“ von Blättern und die Werte einer Wahl zählen nicht. „Fest“ heißt: erscheint im Normalfall; „bedingt“:
nur unter einer Bedingung (steht im Bestand). Dialoge mit Wahl sind in Abschnitt 2.14 gesammelt und nicht in den Summen.

| Bildschirm | heute fest | heute bedingt | nach dem Vorschlag, erste Ebene | zweite Ebene (Erweitert / ⋯) |
|---|---:|---:|---:|---:|
| Einstellungen (alle Tabs, mit Zweigen) | 37 | 8 | 14 | 19 |
| Einstellungen, Tab-Wahl | 6 Tabs | – | 4 Tabs | – |
| Spielseite | 7 | 8 | 3 | 5 (im ⋯-Menü) |
| Optionen je Spiel | 8 | 5 | 2 | 7 |
| Schnell- und Kontextmenü eines Spiels (typisch) | 7 | bis 18 Einträge | 7 | bis 19 Einträge |
| Bibliothek, Kopfzeile | 5 | 2 | 5 | – |
| Bibliothek, Filterzeile | 5 | 1 | 3 | – |
| Launcher-Menü (kleines Menü oben rechts) | 3 | 4 Launcher-Zeilen | 3 | – |
| Overlay im Spiel (mit Zweig `overlay-glasblatt-04`) | 6 | 1 | 6 | – |
| Mac-Menüleiste | 5 | – | 5 | – |
| „startet nicht?“ (Blatt) | 4 | 1 | 4 | – |
| Fragen beim Start („startet nicht?“ im Overlay) | 3 | – | 3 | – |
| „Willkommen zurück“ | 5 | 9 | 5 | – |
| Erste Einrichtung | 3 | 4 | 3 | – |
| **Summe, erste Ebene** | **98** | | **63** | **31** |

Heute liegt alles in der ersten Ebene (98). Nach dem Vorschlag sind es 63 in der ersten Ebene und 31 in einer zweiten
(Erweitert, ⋯-Menü). Die Gesamtzahl sinkt kaum (98 → 94); der Gewinn ist die erste Ebene. Wirklich weg fallen: die Karte
„Ausgewogen“ (ein Wert, nicht gezählt), die Startseiten-Schalter „Angeheftete Spiele“ und „Downloads in Arbeit“, zwei der
drei Symbole je Spiel in „Speicher“ (ein ⋯ statt drei), und zwei Chips der Filterzeile, die zu Schaltern im Filter-Blatt
werden. Zusammengelegt werden Maus-Schalter und Berechtigungszeile sowie die zwei Home-Tasten-Zeilen (beide bedingt, daher
nicht in den Summen). Dazu kommen zwei Punkte, die neu entstehen: das ⋯-Menü der Spielseite und „Am verträglichsten“ als
eigene Zeile unter Erweitert.

**Die fünf größten Vereinfachungen**

1. **Grafik und Leistung pro Spiel als eine Wahl** (Abschnitt 4): „Ausgewogen“ entfällt, „Automatisch“ und „Am schnellsten“
   bleiben als zwei Stellungen; Grafikweg, FPS-Limit, MetalFX, HDR, D3DMetal 4 und „Am verträglichsten“ liegen hinter
   „Erweitert“. Optionsblatt: 8 feste Punkte → 2.
2. **Einstellungen von 37 auf 14 Punkte in der ersten Ebene**, 6 Tabs → 4: Stores und Startseite gehen in „Allgemein“;
   Spielmodus, Leistungsanzeige, Tastensymbole, Vibration, Shader-Caches, Neustart und anderes Wartungsmäßige wandern in
   ein Erweitert.
3. **Spielseite: sechs runde Knöpfe → ein ⋯-Menü**, das dieselbe Liste zeigt wie Schnell- und Kontextmenü (`GameMenu`).
   Ordner, Deinstallieren, Ausblenden, Anheften und „Zu den Programmen“ haben heute vier Orte (Seite, Schnellmenü,
   Kontextmenü, Einstellungen › Speicher).
4. **Konsole als eine Gruppe**: Konsolenmodus, „Beim Anmelden öffnen“, „Mac wach halten“ und die Home-Taste stehen heute in
   drei Tabs und an drei Stellen für denselben Gedanken; sie bilden eine Gruppe im Controller-Tab.
5. **Filterzeile der Bibliothek: fünf Chips → drei**: „Später spielen“ und „Ausgeblendet“ sind Filter und gehören ins
   Filter-Blatt.

## 2. Bestand

Fundstellen sind `Datei:Zeile` unter `Sources/Nightforge/` im Zweigstand. „Wer braucht es“: **J** = jeder Spieler,
**P** = nur bei Problemen, **E** = nur Entwickler und Test. „NF entscheidet“: ob Nightforge das heute schon selbst tut.

### 2.1 Einstellungen › Stores (`SettingsView.swift`)

| Punkt (deutscher Text) | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Launcher › Verwalten | :102 | öffnet das Launcher-Blatt (Anmelden, Trennen); Zeile zeigt „%ld von %ld angemeldet“ | – | J | nein | Launcher-Pille oben (`LauncherViews.swift:160`), Launcher-Menü |
| Anmelden / Einrichten (Zeilen für Spiele auf Laufwerken) | :112 | Spiele auf einem Laufwerk, die auf Store-Anmeldung oder Steam für Mac warten | bedingt: nur mit solchen Spielen | J | teils | Speicher-Tab, gleiche Zeilen (`DriveTakeover.swift:86,93`) |
| CrossOver, Whisky und eigenes Wine (Aufklapper) | :131 | klappt die vier Zeilen darunter auf; offen, wenn eines gefüllt ist | zu | E | ja (nichts nötig) | – |
| Bottles-Ordner (Feld) + Wählen … | :148–154 | Ordner eigener Bottles, damit deren Spiele erscheinen | leer | E | ja | – |
| Wine (Feld) | :158 | Pfad zu einem eigenen wine | leer, erkennt CrossOver selbst | E | ja | – |
| Bibliothek neu einlesen | :168 | liest alle Stores neu | – | P | ja (liest selbst) | Menüleiste ⌘R (`App.swift:34`) |

### 2.2 Einstellungen › Startseite (`HomeSettings.swift`, `HomeSources.swift:7–31`)

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Angeheftete Spiele | HomeSources:14 | zeigt die angehefteten Spiele auf der Startseite | an | J | nein | Eintrag „An die Startseite heften“ |
| Downloads in Arbeit | :15 | zeigt laufende Downloads | an | J | nein | Downloads-Knopf oben |
| Zuletzt gespielt (die letzten %ld Tage) | :16, :25 | zeigt Zuletzt-gespielt | an | J | nein | Sortierung „Zuletzt gespielt“ |
| Später spielen | :17 | zeigt die Liste „Später spielen“ | **aus** | J | nein | Chip „Später spielen“ der Bibliothek |
| Vorschläge für den Anfang (füllt eine kurze Startseite) | :18, :26 | Starter-Auswahl bei wenig Spielen | an | J | ja (`StarterPicks`) | – |
| Pfeile ↑ ↓ der angehefteten Spiele | `HomeSettings.swift:54–72` | Reihenfolge der Angehefteten; nur mit mindestens zwei | bedingt | J | nein | – |

### 2.3 Einstellungen › Allgemein (`SettingsView.swift`)

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Sprache | :213 | Systemsprache, Englisch oder Deutsch | System | J | ja (folgt System) | – |
| Schön & flüssig | :219 | MetalFX-Hochskalierung und gleichmäßige Bildrate (60 FPS auf 120 Hz) für „Automatisch“ (`Launcher.swift:87`) | an | J | ja (Retina, Profil) | **Voreinstellung „Automatisch“ und „Ausgewogen“** (Abschnitt 4) |
| Spielmodus | :228 | macOS-Spielmodus: CPU/GPU-Vorrang, halbe Bluetooth-Latenz | an | P („Ton knackt“) | nein | – |
| Akku sparen ohne Netzteil | :238 | begrenzt Spiele im Akkubetrieb auf 30 FPS (`PowerSource.swift:53`) | aus | J (MacBook) | nein | FPS-Limit, Overlay-Bildrate |
| Leistungsanzeige in Spielen | :247 | Metal-HUD mit FPS und Frametimes | aus | E | nein | Schalter je Spiel (Optionen, nur eigene Bottles) |
| Mitteilung, wenn Downloads fertig sind | :257 | macOS-Mitteilung mit „Spielen“ | an | J | nein | macOS-Mitteilungen |
| Beim Anmelden öffnen | :266 | Login-Item; bei „bestätigen“ ein zweiter Knopf „In den Systemeinstellungen bestätigen …“ :279 | aus | J (Konsole) | nein | Konsolenmodus; **[Zweig `konsolenstart-04`]**: bringt Nightforge bei eingeschaltetem Konsolenmodus nach vorn, kein neuer Punkt |
| Mac wach halten | :283 | Am Netzteil wach nach letzter Eingabe: Schlafen wie gewohnt / 15 / 30 / 60 / 120 Min. (`IdleAwake.swift:10`) | Schlafen wie gewohnt | J (Konsole) | nein | Download hält Mac wach (`Downloads`) |
| Nach dem Start | :292 | was Nightforge selbst nach einem Spielstart tut: Launcher beenden / ausblenden / offen lassen (`Launcher.swift:114`) | ausblenden | P | ja | – |
| DirectX 12 (Apples D3DMetal) › Einrichten … / Ändern … | :307 | öffnet den D3DMetal-Ablauf (laden, importieren, entfernen) | nicht eingerichtet; wird beim ersten Spiel, das es braucht, angeboten | P | ja (fragt beim ersten Bedarf) | Grafikweg D3DMetal, **[Zweig `d3dmetal4-messen-04`]** |
| Bewegung reduzieren | :328 | Überblenden statt Gleiten | folgt macOS | J (wer es braucht) | ja (folgt macOS) | – |
| Größere Schrift | :337 | alle Texte eine Stufe größer | aus | J (wer es braucht) | nein | – |
| **[Zweig `plan04-0712-04`]** Epic- und GOG-Spiele aktuell halten | SettingsView (Zweig), Allgemein | lädt Updates im Hintergrund, solange Nightforge offen ist und der Mac am Netzteil hängt; wartet bei Spiel, Download, Hotspot | **aus** | J (Konsole) | nein | – |

### 2.4 Einstellungen › Controller (`SettingsView.swift`)

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Controller koppeln … | :437 | zeigt die Koppel-Anleitung | – | J | nein | – |
| Nightforge mit der Controller-Taste öffnen › Einrichten … | :450–462 | öffnet die Systemeinstellungen (lange PS-/Xbox-Taste). **Bedingung:** macOS 27 und ein Controller verbunden | – | J (Konsole) | nein | nächste Zeile |
| Kurzer Druck führt zur Startseite › Einrichten … | :468–480 | fragt macOS, ob Nightforge die Taste haben darf. **Bedingung:** wie oben | – | J (Konsole) | nein | vorige Zeile |
| Konsolenmodus | :490 | Vollbild auf jedem Bildschirm, Dock bleibt beim Spielen weg | aus; wird einmal gefragt, sobald ein Controller verbunden ist (`ConsoleMode.swift:21`) | J | ja (fragt) | Launcher-Menü „Konsolenmodus“, Anfrage-Blatt, Menüleiste „Vollbild“ |
| Tastensymbole: Wie mein Controller / Xbox / PlayStation | :502 | Symbolsatz der Hinweise (`InputRouter.swift:1376`) | Wie mein Controller | P | ja | – |
| Controller als Maus | :513 | Touchpad/rechter Stick als Zeiger für Steam-Fenster und macOS-Fragen | an | J | nein | nächste Zeile |
| Klicks in anderen Fenstern › Erlauben … / Neu starten | :524–541 | Bedienungshilfen-Recht holen; erscheint **nur bei eingeschaltetem Maus-Schalter** | bedingt | J | nein | **[Zweig `startoption-zeile-04`]**: eigene Frage „Auch in Steams Fenstern?“ (Später / Erlauben …) nach dem Konsolenmodus, solange das Recht fehlt |
| Vibration | :562 | kurzes Rütteln beim Bestätigen, Spielstart, Overlay-Tasten | an | P | nein | – |
| Alle Tasten (Liste) | :573 | Nachschlageliste, jede Zeile ist anwählbar, tut nichts | – | J (lesen) | – | – |

### 2.5 Einstellungen › Speicher (`SettingsView.swift`)

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Je Spiel (auf dem Mac und je Laufwerk): Ordnersymbol, Laufwerksymbol, Deinstallieren … / Download abbrechen | :908–919 | Finder, „Verschieben nach …“ (nur wenn möglich), Deinstallieren | – | J | nein | Spielseite, Schnellmenü, Kontextmenü: dieselben drei |
| Laufwerk vergessen … | :799 | Spiele eines nicht angeschlossenen Laufwerks gelten als nicht installiert. **Bedingung:** Spiele auf einem fehlenden Laufwerk | – | P | nein | Spielseite „Neu laden“ |
| Shader-Caches › Leeren | :815 | löscht die Caches (baut sich neu auf) | – | P | ja | – |
| Nightforge neu starten | :834 | beendet Steam, Wine und alles Hintergründige, startet neu | – | P | nein | Menüleiste „Nightforge neu starten“ (`App.swift:44`) |
| Nightforge komplett entfernen … | :846 | Entfernen mit Blatt „Alles entfernen“ | – | P | nein | – |
| **[Zweig `speicher-vorbereiten-04`]** Für Spiele vorbereiten | `DriveHints.swift:84`, Zeile in Speicher | legt auf einem frischen Laufwerk den Ordner „Nightforge Games“ an; erscheint auch als Hinweis beim Einstecken. **Bedingung:** Laufwerk nicht vorbereitet | – | J | ja (fragt beim Einstecken) | – |

### 2.6 Einstellungen › Über (`SettingsView.swift`)

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Lizenzdateien zeigen | :1144 | Finder auf die Lizenzen | – | E | – | – |
| Ersten Start noch einmal zeigen | :1146 | spielt den Willkommens-Ablauf noch einmal | – | E | – | – |

### 2.7 Optionen je Spiel (`SettingsViews.swift`, `GameOptionsSheet`; erreichbar über „Optionen für dieses Spiel (O)“)

Alle Punkte außer den ersten drei gelten nur, wenn die Fassung in Nightforges eigener Umgebung läuft (`game.bottle.isBuiltIn`);
eine Bedingung, die die Voreinstellungen für die Mac-Fassung ausblendet, habe ich im Blatt **nicht gefunden** (die
Erklärung zur Version sagt nur, die Grafikeinstellungen der Mac-Fassung lägen im Spiel selbst, :166).

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Zeile mit Profil-Herkunft; „Zurück zu Automatisch“ / „Zurück zum Profil“ | :129–152 | zeigt, woher die Korrekturen kommen; setzt alle eigenen Werte zurück. **Bedingung:** es gibt ein Profil oder eigene Werte | – | P | ja (Profil) | – |
| Version: Automatisch / Mac / Windows | :161 | Mac-Fassung (Steam für Mac) oder Windows (Wine). **Bedingung:** `game.switchable` (Steam hat beide) | Automatisch | P | ja (`VersionChoice`) | Seite: „Mac-Version laden“, „Windows-Version entfernen“ |
| Grafik: Automatisch (empfohlen) / Ausgewogen / Am schnellsten / Am verträglichsten (vier Karten); „Eigene“ erscheint, wenn ein Experten-Wert geändert wurde | :175–220, `Launcher.swift:173–210` | Voreinstellung (Einzelheiten Abschnitt 4) | Automatisch | J | ja | globales „Schön & flüssig“, Grafikweg, FPS-Limit, MetalFX |
| Expertenoptionen (Aufklapper) | :227 | klappt Grafikweg, FPS-Limit, MetalFX, HDR auf; offen bei „Eigene“ | zu | P | – | – |
| Grafikweg: Automatisch (…) / DXMT / DXVK / D3DMetal (bei DirectX 9: DXVK / WineD3D; bei Vulkan, OpenGL, reinem DX12: keine Wahl) | :254, :373 | Schicht, über die Direct3D auf den Mac kommt | Automatisch | P | **ja** (Profil, Quellen, `LaunchHealth`) | Voreinstellung „Am verträglichsten“, „Grafik selbst wählen …“ |
| FPS-Limit: Automatisch (…) / Aus / 30 / 40 / 60 / 120 | :264 | Bildrate, die das Spiel hält | Automatisch | P | ja (Profil, `FramePacing` lernt) | „Akku sparen“, Voreinstellungen, Overlay-Bildrate **[Zweig]** |
| MetalFX-Hochskalierung: Automatisch (…) / An / Aus. **Bedingung:** nicht bei WineD3D | :274 | MetalFX-Skalierung auf Retina-Schärfe | Automatisch | P | ja (Retina, Profil) | „Schön & flüssig“ |
| HDR (Schalter). **Bedingung:** nicht bei DXMT ohne Vulkan | :284 | HDR auf dem XDR-Display; zählt nicht zu „Eigene“ | aus | E | nein | – |
| **[Zweig `d3dmetal4-messen-04`]** D3DMetal 4: Automatisch / Zulassen / Aus. **Bedingung:** D3DMetal 4 importiert und Spiel kann über D3DMetal zeichnen | Zweig, `SettingsViews.swift` | Apples D3DMetal 4 statt der fertigen Version für dieses Spiel | Automatisch (Profilfeld `d3dmetal4`) | E | ja (Profil) | Einstellungen › DirectX 12 |
| Programm: Automatisch / die Programme des Spiels. **Bedingung:** 2 bis 4 Programme neben dem Start-Programm | :296 | welches Programm des Spiels startet | Automatisch | P | ja (`GameProgram`) | **[Zweig `startoption-zeile-04`]** „Startoption“ auf der Seite |
| Startparameter (Textfeld, z. B. „-dx11 -skipintro“) | :314 | wird beim Start an das Spiel gereicht | leer | P | nein | **[Zweig]** „Startoption“ (andere Sache, ähnlicher Name) |
| Leistungsanzeige im Spiel (Schalter). **Bedingung:** Windows-Spiel aus eigener Bottle (nicht Nightforges Umgebung) | :55 | Metal-HUD für dieses Spiel | aus | E | nein | globale „Leistungsanzeige in Spielen“ |
| Problem melden … | :90 | öffnet ein ausgefülltes Problemformular auf GitHub; nur in Nightforges Umgebung | – | P | – | „startet nicht?“, „Bericht teilen“ |
| Abbrechen / Sichern | :96–99 | schließt, verwirft oder speichert | – | – | – | – |

### 2.8 Spielseite (`LibraryView.swift`, `GameDetail`)

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Spielen / Herunterladen / Aktualisieren & spielen / Weiter laden / Über GeForce Now spielen / Kostenlos hinzufügen (ein Hauptknopf) | :1895–1908, :1507 | je nach Zustand die Hauptaktion | – | J | ja (Zustand) | Schnellmenü, Kontextmenü |
| Optionen für dieses Spiel (O). **Bedingung:** Spiel nicht nur im Store | :1516 | öffnet das Optionsblatt | – | J | – | Karte „Dieses Spiel › Ändern …“ (`ThisGameCard.swift:16`) |
| Spielordner im Finder zeigen | :1521 | Finder | – | P | – | Schnell-/Kontextmenü, Speicher |
| Deinstallieren (⌘⌫) / Download abbrechen | :1528 | startet die Rückfrage | – | J | – | Schnell-/Kontextmenü, Speicher |
| Aus der Bibliothek ausblenden (H) / Wieder zeigen | :1536 | blendet das Spiel aus | – | P | – | Schnell-/Kontextmenü |
| Zu den Programmen hinzufügen / In den Programmen – zeigen. **Bedingung:** installiert | :1544 | legt eine App-Verknüpfung für Spotlight und Launchpad an | – | J | – | **nicht** in der Liste `GameAction`, nur hier |
| An die Startseite heften (P) / Von der Startseite lösen | :1556 | heftet an die Leiste der Startseite | – | J | – | Schnell-/Kontextmenü, Startseiten-Schalter |
| Details (I). **Bedingung:** kompakte Seite | :1511 | öffnet die ausführliche Seite | – | J | – | – |
| Starten über: Steam / Epic / GOG / Battle.net. **Bedingung:** Spiel in mehreren Stores | :1717 | Store, über den es startet, lädt und deinstalliert | erster Store | J | teils | – |
| Neu laden. **Bedingung:** Spiel liegt auf nicht angeschlossenem Laufwerk | :1578 | vergisst die Kopie dort, lädt neu | – | P | – | Speicher › Laufwerk vergessen |
| Mac-Version laden (%@) / Abbrechen / Entfernen … **Bedingung:** Steam hat Mac-Fassung | :2489–2527 | lädt die Mac-Fassung; entfernt die übrige Windows-Fassung | – | J | ja (`VersionChoice`) | Optionen › Version |
| Trotzdem starten / Trotzdem laden. **Bedingung:** Anti-Cheat „noch nicht“ | :1830 | startet gegen die Warnung | – | P | – | – |
| Auf %@ aktualisieren (Knopf oben, `LibraryView.swift:1167`). **Bedingung:** Nightforge-Update verfügbar | :1167 | installiert und startet neu | – | J | – | – |
| **[Zweig `startoption-zeile-04`]** Startoption › Ändern … → Blatt „Wie soll es starten?“ (Wählen). **Bedingung:** Steam-Spiel, installiert, mindestens zwei belegbare Startoptionen, keine Wahl durch Profil oder Optionen | `LaunchOptionRow`, `LaunchOptionSheet` (Zweig) | welche Startoption Steams den nächsten Start nimmt, gilt je Spiel | erste Option | P | ja (erste Option) | Optionen › Programm, Startparameter |
| Bilder › Groß zeigen | `GameAbout.swift:255` | Bildbetrachter mit ← → | – | J | – | – |

### 2.9 „Startet nicht?“ und Willkommen zurück

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| „%@ ist nicht gestartet“ › „Am verträglichsten“ versuchen | `LibraryView.swift:690` | setzt die Voreinstellung „Am verträglichsten“, startet | – | P | – | Optionen › Grafik |
| … › Nochmal mit dem ersten Weg versuchen | :704 | setzt die Leiter der Wege zurück | – | P | ja (Leiter) | – |
| … › Grafik selbst wählen … | :717 | öffnet das Optionsblatt | – | P | – | Optionen |
| … › Fertiges D3DMetal einrichten …. **Bedingung:** Spiel lief mit D3DMetal-Beta | :726 | öffnet den D3DMetal-Ablauf | – | P | – | Einstellungen › DirectX 12 |
| … › Problem melden | :747 | Problemformular | – | P | – | Optionen |
| Willkommen zurück › Lief gut / Mit Problemen / Startet nicht | `SessionSummary.swift:141–143` | Selbstauskunft; fließt in die Bewertung | – | J | – | – |
| … nach „Mit Problemen“: sechs Auswahlfelder (Ruckelt, Abgestürzt, Niedrige Bildrate, Grafikfehler, Controller, Ton) + Sichern + „Nächstes Mal „Am verträglichsten““ (nur wenn vorgeschlagen) | :11–16, :129–133 | Symptome | – | P | – | – |
| … Bericht teilen … (nach dem Sichern) | :286 | Problemformular | – | P | – | Optionen › Problem melden |
| … Nochmal spielen / Fertig | :151, :155 | – | – | J | – | – |

### 2.10 Schnell- und Kontextmenü eines Spiels (`GameMenu.swift`, `GameMenuViews.swift:20`)

Eine Liste für Rechtsklick und Schnellmenü (Halten auf der Karte), `GameAction` mit 18 Fällen; jede Zeile nur, wo sie zutrifft
(`GameMenu.actions`, :74–98). Die deutschen Texte stehen im Code: Über GeForce Now spielen · Zum Spiel wechseln · Spielen / Demo
spielen · Herunterladen / Demo laden · Kostenlos hinzufügen · Im Store ansehen (je Store) · Trotzdem starten / Trotzdem laden ·
Zu „Später spielen“ hinzufügen / Aus „Später spielen“ entfernen · An die Startseite heften / Von der Startseite lösen / Von der
Startseite nehmen · Verschieben nach … · Spielordner im Finder zeigen · Aus der Bibliothek ausblenden / Wieder in der Bibliothek
zeigen · Deinstallieren … / Download abbrechen. Ein installiertes Steam-Spiel zeigt typisch sieben davon. Das Quick-Menü ist auch
das Controller-Gegenstück (Halten auf Optionen).

### 2.11 Bibliothek: Kopfzeile, Filterzeile, Raster

| Punkt | Fundstelle | Tut | Vorgabe | Wer | NF entscheidet | Überschneidung |
|---|---|---|---|---|---|---|
| Startseite / Bibliothek (Umschalter, L) | `LibraryView.swift:1285` | wechselt die Hauptansicht | Startseite | J | – | – |
| Suchen (⌘F) | `LibraryGrid.swift:408` | durchsucht die ganze Bibliothek; Filter und Store ruhen währenddessen | – | J | – | – |
| Downloads (D) | `Downloads.swift:125` | öffnet die Downloadliste | – | J | – | – |
| Launcher %ld/%ld (M) | `LauncherViews.swift:182` | öffnet das Launcher-Menü | – | J | – | Einstellungen › Stores |
| Einstellungen (⌘,) | `LibraryView.swift:1206` | öffnet die Einstellungen | – | J | – | Menüleiste |
| Chip Alle Stores (Liste: Alle Stores und die Stores der Bibliothek) | `LibraryFilterRow.swift:46` | Spiele eines Stores | alle | J | – | – |
| Chip Reihenfolge: Zuletzt gespielt / Name / Speicherplatz | :50, `LibraryFilters.swift:11–13` | Sortierung | Zuletzt gespielt | J | – | – |
| Chip Filter: Läuft super / Mit Controller spielbar / Zu zweit am Mac / Mac-Version / Nur auf diesem Mac; „Alle Filter aus“ | :51, `LibraryFilters.swift:26–31` | fünf Schalter | alle aus | J | – | – |
| Chip Später spielen | :57 | zeigt nur vorgemerkte Spiele | aus | J | – | Startseiten-Schalter, Eintrag im Menü |
| Chip Ausgeblendet (`LibraryGrid.swift:263`) | `LibraryGrid.swift:263` | zeigt die ausgeblendeten Spiele | aus | P | – | – |
| Filter zurücksetzen (Chip). **Bedingung:** Filter, Store oder Suche aktiv | :135 | setzt Store, Filter und Suche zurück | – | J | – | – |
| Batterie-Einstellungen (Knopf). **Bedingung:** Stromsparmodus an | `LibraryView.swift:1478` | öffnet macOS | – | P | – | – |

### 2.12 Launcher-Menü (kleines Menü oben rechts, `LauncherViews.swift:188–262`)

| Punkt | Tut | Bedingung | Wer | Überschneidung |
|---|---|---|---|---|
| Launcher-Zeilen (Steam, Epic, GOG, Battle.net) | öffnet Anmelden oder Verwalten je Store; Blatt mit Weiter / Zurück / Trennen / Erneut versuchen / „%@ öffnen“ / Fertig (`LauncherViews.swift:341–393`) | immer | J | Einstellungen › Stores |
| Konsolenmodus / Konsolenmodus beenden (:233) | schaltet den Konsolenmodus | kein Spiel, und Controller verbunden oder Modus an | J | Einstellungen › Controller; Vollbild |
| Mac schlafen legen (:261) | fragt, dann `pmset sleepnow` (`PowerMenu.swift:24`) | kein Spiel am Bildschirm, kein Download, der Schlaf ausschließt | J | – |
| Nightforge beenden (:261) | fragt, dann beenden | kein Spiel am Bildschirm | J | Menüleiste ⌘Q |

**[Zweig `powermenue-04`]** ändert hier **keinen Quelltext**; es liegen Proben und ein Entwurfsboard (Blatt in der Mitte / unter dem Knopf / große
Kacheln, Hinweis auf abgemeldete Stores) in `docs/`, die Wahl steht beim Nutzer. Kein weiterer Punkt gezählt.

### 2.13 Overlay im Spiel (`OverlayView.swift`, `OverlayTiles.swift`, `GameOverlay.swift`)

Öffnet mit beiden Sticks gedrückt, 2 Sekunden gehalten (`SettingsView.swift:554`).

| Punkt | Fundstelle | Tut | Bedingung | Wer | Überschneidung |
|---|---|---|---|---|---|
| Weiterspielen | `OverlayView.swift:81` | schließt das Overlay | immer | J | – |
| Spiel beenden → Rückfrage „%@ beenden?“ (Abbrechen / Spiel beenden) | :83, :214–223 | beendet das Spiel, auch ein hängendes | immer | J | – |
| Zu Nightforge | :84 | zurück in die Bibliothek | immer | J | – |
| Spiel neu starten | :79 | startet das Spiel neu | nur wenn ein Controller nach dem Start verbunden wurde | J | – |
| Kacheln Uhr, Spielzeit/„läuft weiter“, Controller (:107 `OverlayTiles.swift`) | – | nur Anzeige, nichts zu bedienen | immer | – | – |
| **[Zweig `overlay-glasblatt-04`]** Lautstärke | `OverlayTiles.swift` (Zweig) | Mac-Lautstärke ändern | Zweig | J | – |
| **[Zweig, seit 14.12. umgebaut: Umschalter Automatisch / Am schnellsten, `GameOptions.choose`, „Eigene“ bleibt unberührt]** Bildrate: höchstens 30 / höchstens 60 / ohne Grenze | `OverlayTiles.swift`, `frameLimits` (Zweig) | schreibt `GameOptions.frameLimit` (Eigene); „Gilt ab dem nächsten Start.“ Nur für Windows-Spiele, nicht WineD3D, nicht D3DMetal ohne Nightforge-Pacing | bedingt | P | **FPS-Limit der Optionen**, Voreinstellung |
| **[Zweig]** Bildschirmfoto › Jetzt aufnehmen | Zweig | speichert ein Bild; braucht die Erlaubnis „Bildschirmaufnahme“ | bedingt | J | – |
| **[Zweig]** Download (Anzeige) | Zweig | laufender Download, nur Anzeige | bedingt | – | – |
| Fragen beim Laden („%@ startet nicht?“): Weiter warten / Zu Nightforge / Spiel beenden (:166–188) | :172–174 | – | beim ersten Start, wenn es lange dauert | J | – |
| Frage „%@ braucht ein älteres Zertifikat“: Eintragen und starten / Nicht eintragen (:196–208) | – | trägt es in die Windows-Umgebung ein | nur wenn nötig | P | – |

### 2.14 Dialoge mit Wahl (`LibraryView.swift`, `SettingsView.swift` und eigene Dateien)

Jede Zeile ist ein Dialog oder Blatt; in Klammern die Knöpfe.

| Dialog | Fundstelle | Knöpfe |
|---|---|---|
| Etwas ist schiefgelaufen | `LibraryView.swift:168` | OK |
| Rosetta fehlt | :177 | Abbrechen / Rosetta installieren |
| %@ über GeForce Now spielen? | :209 | Abbrechen / Weiter zu GeForce Now |
| Mac schlafen legen? / Nightforge beenden? | :225 | Abbrechen / Schlafen · Beenden |
| Konsolenmodus? (beim ersten Controller) | :241 | Nicht jetzt / Konsolenmodus |
| %@ deinstallieren? / Download von %@ abbrechen? | :254 | Behalten / Deinstallieren · Download abbrechen |
| Windows-Version von %@ entfernen? | :271 | Behalten / Entfernen |
| Mit welchem Spielstand willst du weiterspielen? | :799 | Mac-Version / Windows-Version (je mit „Neuer“) |
| Platz schaffen (Spiele zum Deinstallieren ankreuzen) | :894–946 | Schalter je Spiel, Abbrechen / „%ld deinstallieren & laden“ |
| %@ lässt wenig Platz | :967 | Abbrechen / Platz schaffen … / Trotzdem laden |
| Kostenlose Demo oder Spiel hinzufügen | `Demos.swift:76` | Abbrechen / Steam öffnen |
| D3DMetal einrichten, ändern, entfernen, importieren | `D3DMetalFlow.swift:373–448` | Von Nightforge laden · Bei Apple laden und importieren · Entfernen · Importieren · Neu bei Apple laden · Datei wählen … · Apples Seite noch einmal öffnen · Abbrechen · Erneut versuchen · Schließen · Apples Lizenz lesen |
| Verschieben und Laufwerk (Wohin soll %@?) | `DriveViews.swift:151–208` | Auf %@ verschieben / Zurück auf diesen Mac; „Auf %@ installieren“ |
| Steam für Mac einrichten | `MacSteamSetup.swift:122–138` | Steam für Mac einrichten · Erneut versuchen · Steam-Fenster wieder zeigen · Windows-Version verwenden · Abbrechen |
| Anmelden (Launcher) | `SignInStage.swift:65–137` | Abbrechen · Fenster wieder zeigen · Mit Tastatur hier anmelden / Mit dem Handy anmelden · Später anmelden; QR-Code: Neuer Code (`PhoneSignInView.swift:50`) |
| Store-Hinweiszeile (abgemeldet, langsam) | `StoreSyncBanner.swift:30–32` | Erneut anmelden / Erneut versuchen |
| Laufwerk vergessen? | `SettingsView.swift:873` | Abbrechen / Laufwerk vergessen |
| Nightforge komplett entfernen? | :861 | Abbrechen / Alles entfernen |
| Nichts wurde entfernt | :885 | OK |
| **[Zweig `startoption-zeile-04`]** Auch in Steams Fenstern? | Zweig, `LibraryView.swift` | Später / Erlauben … |
| **[Zweig `speicher-vorbereiten-04`]** „%@“ eingesteckt (Hinweis, kein Blatt) | `DriveHints.swift:38` | Für Spiele vorbereiten |
| Toast-Hinweise mit Knopf (Download fertig, Updates) | `Toast.swift` | je ein Knopf |
| Erste Einrichtung | `SetupView.swift:36–282` | Loslegen · Rosetta installieren · Steam-Fenster wieder zeigen · Erneut versuchen · Später · Los geht’s · Überspringen |

### 2.15 Mac-Menüleiste und Dock (`App.swift:32–54`, `MacIntegration.swift:22`)

| Punkt | Fundstelle | Tut | Überschneidung |
|---|---|---|---|
| Datei › Bibliothek neu einlesen (⌘R) | App.swift:34 | ersetzt „Neu“ | Einstellungen › Stores |
| Nightforge › Einstellungen … (⌘,) | :39 | öffnet das Blatt | Knopf oben |
| Nightforge › Nightforge neu starten | :44 | – | Einstellungen › Speicher |
| Nightforge › Nightforge beenden (⌘Q) | :45 | – | Launcher-Menü |
| Darstellung › Vollbild (⌃⌘F) | :50 | ohne eigenen Space; im Konsolenmodus beendet es den Modus (`ConsoleMode.swift:34`) | Konsolenmodus |
| Dock-Menü: die letzten fünf Spiele | `MacIntegration.swift:26` | startet ein Spiel | – |
| Die übrigen Menüs (Fenster, Bearbeiten, Hilfe) sind die von SwiftUI vorgegebenen; eigene Einträge dort: **nicht gefunden** | – | – | – |

### 2.16 Versteckte Schalter (nur `defaults`-Schlüssel, ohne Oberfläche; zählen nicht)

Zweck der Liste: zeigen, was hinter den Kulissen schon liegt. Domain `io.github.lordhayne.nightforge`.

| Schlüssel | Fundstelle | Wirkung | Vorgabe |
|---|---|---|---|
| `parkPointerOverGames` | `Launcher.swift:73` | Zeiger aus dem Spielbild räumen, solange das Pad benutzt wird | an |
| `unityDialogPlay` | `UnityDialog.swift:11` | Unity-Dialog („Play!“) automatisch bestätigen | an |
| `dxmtEarlyShaders` | `ShaderCaches.swift:34` | frühe Shader-Übersetzung in DXMT | an (nicht bei Spielen mit Anti-Cheat) |
| `msync` | `Engine.swift:2823` | msync für jede Wine-Sitzung | an |
| `vulkanLoader` | `Engine.swift:885` | Engine-Test: Khronos-Lader für DXVK-Direct3D 9 | aus |
| `wineDebug` | `GameLog.swift:28` | zusätzliche Wine-Debug-Kanäle | leer |
| `closerLook` | `CloserLook.swift:33` | Engine-Test: Kanäle bei jedem Start | aus |
| `wineSandbox` | `WineSandbox.swift:10` | Wine in der Sandbox | aus |
| `resolutionFitOff` | `GameResolution.swift:494` | Spiele, deren Auflösung Nightforge in Ruhe lässt (Liste) | leer |
| `gameEnvironment.<store>.<id>` | `GameEnvironment.swift:6,18` | Umgebungsvariablen je Spiel von Hand | leer |
| `gameTest`, `gameTest.measurePlay`, `gameTest.startPhases`, `gameTest.hangWatch`, `gameTest.curtainPreview`, `gameTest.missingRosetta`, `gameTest.testFinding`, `testRootQuestion` | `GameTest.swift:9–81`, `CurtainPreview.swift:6`, `RosettaSupport.swift:109`, `StartDiagnosis.swift:247`, `WindowsRoots.swift:94` | Testläufe und Messungen | aus |
| `UpdateTestRelease` | `Updater.swift:20` | Testrelease als Update | leer |
| `home.source.*`, `console.modeOn`, `console.modeAsked`, `geforceNowExplained`, `homeButtonAsked`, `launchTipShown` | `HomeSources.swift:32`, `ConsoleMode.swift:12`, `Launcher.swift:25,28,34` | Zustand, kein Schalter | – |
| Umgebung `NIGHTFORGE_HANG_LIMIT`, `NIGHTFORGE_PS_LIMIT`, `NIGHTFORGE_QUIT_LIMIT`, `NIGHTFORGE_LIBRARY`, `NIGHTFORGE_VULKAN_LAYER`, `NIGHTFORGE_RELEASE`, `NIGHTFORGE_TEST_STEAM_ACCOUNT`, `NIGHTFORGE_TEST_STEAM_SECONDS` | `Engine.swift`, `CurtainPreview.swift`, `MacSteamTestHome.swift` | Test und Entwicklung | – |
| **[Zweig `plan04-0712-04`]** `backgroundUpdates` | `Launcher.swift` (Zweig) | der Schalter hinter „Epic- und GOG-Spiele aktuell halten“ | aus |

Dazu kommt, was die Profile (`profiles/profiles.json`) je Spiel festlegen und der Spieler nicht sieht: Grafikweg (`graphics`),
`metalFX`, `frameLimit`, `retina`, `dlss`, `preferWindows`, Argumente, DLL-Überschreibungen, Registry, Anti-Cheat-Angaben
(`Profiles.swift:6–73`).

## 3. Vorschlag je Bildschirm

Arten: **zusammenlegen**, **hinter „Erweitert“** (zweite Ebene), **streichen** (Nightforge entscheidet selbst), **bleibt**.
Bei „streichen“ geht nichts verloren, was ein Spieler heute braucht, ohne dass es unten genannt ist.

### 3.1 Einstellungen: 6 Tabs → 4, 37 Punkte → 14 (+19 hinter Erweitert)

Tabs vorher: Stores · Startseite · Allgemein · Controller · Speicher · Über. Nachher: ‹Platzhalter H› (Allgemein, mit Stores und
Startseite) · Controller (mit der Konsolen-Gruppe) · Speicher · ‹Platzhalter I› (Erweitert, mit „Über“).

| Vorher | Nachher | Art | Begründung / was verloren geht |
|---|---|---|---|
| Stores › Launcher › Verwalten | ‹Platzhalter H›, erste Zeile | zusammenlegen | Der Tab hatte außer dieser Zeile nur Wine-Eigenbau; ein Tab für einen Knopf ist teuer. Verloren: nichts. |
| Stores › CrossOver, Whisky und eigenes Wine (4 Zeilen), Bibliothek neu einlesen | Erweitert | hinter Erweitert | Nur für Spieler mit eigenen Bottles; schon heute zugeklappt. „Neu einlesen“ bleibt zusätzlich als ⌘R in der Menüleiste. |
| Startseite: Angeheftete Spiele, Downloads in Arbeit, Zuletzt gespielt, Später spielen, Vorschläge (5 Schalter + Pfeile) | ‹Platzhalter H›: Zuletzt gespielt, Später spielen, Vorschläge (3) | streichen (2) | „Angeheftete“ erscheinen, sobald etwas angeheftet ist, und verschwinden mit „Lösen“; „Downloads in Arbeit“ ist eine Statuszeile, kein Geschmack. Verloren: wer angeheftete Spiele ausblenden will, löst sie. |
| Allgemein › Sprache | ‹Platzhalter H› | bleibt | – |
| Allgemein › Schön & flüssig | Erweitert (Schlüssel bleibt gültig) | hinter Erweitert | „Automatisch“ **ist** Schön & flüssig (Leitbild); der globale Schalter ist nur noch der Ausweg für Spieler, die ihn ausgeschaltet haben. Siehe Abschnitt 4. |
| Allgemein › Spielmodus | Erweitert | hinter Erweitert | An ist richtig; nur bei knackendem Ton nötig. |
| Allgemein › Akku sparen ohne Netzteil | ‹Platzhalter H› | bleibt | Wer ein MacBook auf dem Sofa nutzt, will es finden; Standard bleibt aus (offene Wahl 6). |
| Allgemein › Leistungsanzeige in Spielen | Erweitert | hinter Erweitert | Messwerkzeug. |
| Allgemein › Mitteilung, wenn Downloads fertig sind | Erweitert | hinter Erweitert | Standard an; macOS hat zusätzlich eigene Mitteilungseinstellungen. |
| Allgemein › Beim Anmelden öffnen | Controller-Tab, Konsolen-Gruppe | zusammenlegen | Gehört zum Gedanken „Mac als Konsole“, [Zweig `konsolenstart-04`] macht es zum Konsolenstart. |
| Allgemein › Mac wach halten | Erweitert | hinter Erweitert | Standard „Schlafen wie gewohnt“; Konsolenspieler können es setzen (offene Wahl 7: an, solange der Konsolenmodus läuft). |
| Allgemein › Nach dem Start | Erweitert | hinter Erweitert | Standard passt; keine Wahl, die ein Spieler erwartet. |
| Allgemein › DirectX 12 (Apples D3DMetal) | Erweitert | hinter Erweitert | Nightforge bietet es beim ersten Spiel, das es braucht (:313); die Zeile ist Wartung. |
| Allgemein › Bewegung reduzieren, Größere Schrift | ‹Platzhalter H›, Abschnitt Bedienungshilfen | bleibt | – |
| **[Zweig]** Epic- und GOG-Spiele aktuell halten | ‹Platzhalter H› | bleibt | Konsolen aktualisieren selbst; Standard aus (offene Wahl 8). |
| Controller › Controller koppeln … | Controller | bleibt | – |
| Controller › Nightforge mit der Controller-Taste öffnen + Kurzer Druck führt zur Startseite (zwei Einrichten-Knöpfe, nur macOS 27) | eine Zeile ‹Platzhalter F› mit einem Einrichten-Knopf, der beide Schritte nacheinander führt | zusammenlegen | Zwei Knöpfe, die dasselbe Ziel haben (die Taste gehört Nightforge). Verloren: dass jeder Teil einzeln anstoßbar ist. Technisch zu prüfen: ob beide Schritte in einem Fluss gehen. |
| Controller › Konsolenmodus | Controller, Konsolen-Gruppe | bleibt | – |
| Controller › Tastensymbole | Erweitert | hinter Erweitert | Standard „Wie mein Controller“. |
| Controller › Controller als Maus + Klicks in anderen Fenstern | eine Zeile ‹Platzhalter G›: der Schalter, das Recht erscheint als Unterzeile | zusammenlegen | Die zweite Zeile existiert nur bei eingeschaltetem Schalter. |
| Controller › Vibration | Erweitert | hinter Erweitert | Standard an. |
| Speicher › je Spiel Ordner / Verschieben / Deinstallieren | Speicher › je Spiel ein ⋯ mit denselben Einträgen wie das Schnellmenü | zusammenlegen | Dreifach dieselbe Aktion; ⋯ nimmt die Liste `GameMenu` (nur die Einträge, die zutreffen). Verloren: ein Klick weniger. |
| Speicher › Shader-Caches › Leeren, Nightforge neu starten, Nightforge komplett entfernen … | Erweitert | hinter Erweitert | Wartung. „Neu starten“ bleibt in der Menüleiste. |
| Speicher › Laufwerk vergessen …, [Zweig] Für Spiele vorbereiten | Speicher | bleibt | – |
| Über › Lizenzdateien zeigen, Ersten Start noch einmal zeigen | Erweitert | hinter Erweitert | – |

### 3.2 Optionen je Spiel: 8 feste Punkte → 2 (+7 hinter Erweitert)

Die Einzelheiten der Grafikwahl stehen in Abschnitt 4; hier die Zusammenfassung.

| Vorher | Nachher | Art | Begründung / was verloren geht |
|---|---|---|---|
| Grafik: vier Karten (Automatisch, Ausgewogen, Am schnellsten, Am verträglichsten) | ‹Platzhalter A› / ‹Platzhalter B› (zwei Stellungen) | zusammenlegen | Siehe Abschnitt 4. |
| Ausgewogen | entfällt | streichen | Vorgabe des Nutzers; Wirkung gleicht „Automatisch“ bei eingeschaltetem Schön & flüssig (Abschnitt 4.2). |
| Am verträglichsten | Erweitert; bleibt erreichbar aus „startet nicht?“ und „Willkommen zurück“ | hinter Erweitert | Eine Stellung für den Problemfall, den Nightforge meist selbst anstößt. |
| Expertenoptionen (Aufklapper) | „Erweitert“ im Blatt | bleibt | – |
| Grafikweg, FPS-Limit, MetalFX, HDR, [Zweig] D3DMetal 4 | Erweitert | hinter Erweitert | Technik. |
| Startparameter | Erweitert | hinter Erweitert | Hilfe für Spieler mit Anleitung aus Foren. Der Name ähnelt der Seite-Zeile „Startoption“ **[Zweig]**; die beiden sind nicht dasselbe (Steams Start-Programm gegen eigene Argumente) und gehören mit „Programm“ in ein Wort. |
| Programm (bedingt) + **[Zweig]** Startoption (Seite, bedingt) | ‹Platzhalter J›: eine Wahl „was startet“ | zusammenlegen | Beide wählen, welches Programm Steam oder Nightforge startet (der Zweig verbirgt seine Zeile selbst, sobald die Optionen ein Programm festlegen). Verloren: nichts. Technisch zu prüfen: gemeinsame Quelle der Liste. |
| Version (bedingt) | bleibt | bleibt | – |
| Leistungsanzeige im Spiel (eigene Bottles) | Erweitert | hinter Erweitert | – |
| Problem melden … | Erweitert, zusätzlich in „startet nicht?“ | hinter Erweitert | Dort liegt der Fall, in dem man es braucht. |

### 3.3 Spielseite: 7 → 3

| Vorher | Nachher | Art | Begründung |
|---|---|---|---|
| Spielen (Hauptknopf) | bleibt | bleibt | – |
| Optionen | bleibt | bleibt | – |
| Ordner, Deinstallieren, Ausblenden, Zu den Programmen hinzufügen, Heften | ⋯-Menü mit der Liste des Schnellmenüs, ergänzt um „Zu den Programmen hinzufügen“ | zusammenlegen | Dieselbe Liste wie Rechtsklick und Schnellmenü; Controller und Maus sehen dasselbe. Verloren: ein Klick mehr für selten Gebrauchtes. |
| Starten über, Neu laden, Mac-Version laden, Trotzdem starten, Update, GeForce Now | bleibt | bleibt | Zustandsknöpfe, die nur erscheinen, wenn sie gebraucht werden. |
| **[Zweig]** Startoption › Ändern … | bleibt, mit ‹Platzhalter J› | zusammenlegen | s. o. |

### 3.4 Schnell- und Kontextmenü, Kopfzeile, Filterzeile

| Vorher | Nachher | Art | Begründung / Verlust |
|---|---|---|---|
| Schnell-/Kontextmenü, 18 Einträge | dieselbe Liste, plus „Zu den Programmen hinzufügen“ | bleibt | Einziger Ort für die Liste; die Seite zieht nach. „Später spielen“ und „An die Startseite heften“ überlappen (offene Wahl 5). |
| Kopfzeile (Umschalter, Suche, Downloads, Launcher, Einstellungen) | bleibt | bleibt | – |
| Filterzeile: Store, Reihenfolge, Filter, Später spielen, Ausgeblendet (5 Chips) | Store, Reihenfolge, Filter (3 Chips) | zusammenlegen | „Später spielen“ und „Ausgeblendet“ werden Schalter im Filter-Blatt (5 → 7 Schalter). Verloren: ein Klick weniger für „Später spielen“. |

### 3.5 Launcher-Menü, Overlay, Menüleiste, Dialoge

| Vorher | Nachher | Art | Begründung |
|---|---|---|---|
| Launcher-Menü: Launcher-Zeilen, Konsolenmodus, Mac schlafen, beenden | bleibt | bleibt | Das ist die Konsolen-Ecke; die Wahl der Darstellung steht beim Nutzer (`powermenue-04`, kein Code). |
| Overlay: Weiterspielen, Spiel beenden, Zu Nightforge, Spiel neu starten | bleibt | bleibt | – |
| **[Zweig]** Overlay-Kachel „Bildrate“ (30 / 60 / ohne Grenze) | wird zum Umschalter ‹Platzhalter A› / ‹Platzhalter B› | zusammenlegen | Sonst steht dieselbe Wahl in drei Formen da (Optionen, Overlay, Akku sparen). |
| **[Zweig]** Kacheln Lautstärke, Bildschirmfoto, Download | bleibt | bleibt | – |
| Menüleiste: 5 Einträge | bleibt | bleibt | Dort gehören sie hin; sie sind der Weg, den Einstellungen-Duplikate ersetzen. |
| Dialoge: 22 Zeilen in 2.14 | bleibt | bleibt | Eine Wahl, kein Dauerschalter. Der D3DMetal-Ablauf hat elf Knöpfe; ihn zu vereinfachen wäre ein eigener Auftrag. |
| „Startet nicht?“ (4 Knöpfe) | bleibt; „Grafik selbst wählen …“ heißt dort „Optionen öffnen“ ‹Platzhalter K› | bleibt | Der Text verspricht sonst die Grafikweg-Wahl, die im Blatt unter Erweitert liegt. |
| Erste Einrichtung | bleibt | bleibt | – |

## 4. Schwerpunkt: Grafikweg und Leistungsprofile als eine einfache Wahl

### 4.1 Was es heute gibt

**Wo der Spieler wählt**

| Wahl | Ort | Werte |
|---|---|---|
| Voreinstellung je Spiel | Optionen › Grafik (`SettingsViews.swift:175`, `Launcher.swift:173`) | Automatisch (empfohlen) · Ausgewogen · Am schnellsten · Am verträglichsten · (Eigene) |
| Grafikweg je Spiel | Optionen › Expertenoptionen › Grafikweg (:254) | Automatisch · DXMT · DXVK · D3DMetal; bei DirectX 9: DXVK · WineD3D |
| FPS-Limit je Spiel | Expertenoptionen (:264) | Automatisch · Aus · 30 · 40 · 60 · 120 |
| MetalFX je Spiel | Expertenoptionen (:274) | Automatisch · An · Aus |
| HDR je Spiel | Expertenoptionen (:284) | an / aus |
| **[Zweig]** D3DMetal 4 je Spiel | Expertenoptionen | Automatisch · Zulassen · Aus |
| Schön & flüssig (global) | Einstellungen › Allgemein (:219) | an / aus |
| Akku sparen ohne Netzteil (global) | Einstellungen › Allgemein (:238) | an / aus |
| DirectX 12 (D3DMetal) einrichten (global) | Einstellungen › Allgemein (:307) | Einrichten / Ändern |
| „Am verträglichsten versuchen“, „Grafik selbst wählen …“ | nach einem Fehlstart (`LibraryView.swift:690,717`) | Knöpfe |
| „Nächstes Mal „Am verträglichsten““ | Willkommen zurück (`SessionSummary.swift:133`) | Knopf |
| **[Zweig]** Bildrate im Overlay | im Spiel | höchstens 30 · 60 · ohne Grenze, „ab dem nächsten Start“ |

**Wie die Voreinstellungen im Code rechnen** (`Launcher.swift:273–350`, `FramePacing.swift:40`, `LaunchHealth.swift:275`)

| | FPS-Limit | MetalFX | Grafikweg | lernt `FramePacing`? |
|---|---|---|---|---|
| Automatisch | Profil-Limit, sonst gerader Anteil der Bildwiederholrate (60 bei 120 Hz); mit Schön & flüssig **aus** kein Limit; Nightforge senkt es nach Erfahrung | an, wenn Schön & flüssig an, Profil es nicht verbietet **und** der Bildschirm Retina ist | Profil, sonst Quellen-Hinweis, sonst Vorgabe; bei Fehlstart nächster Weg der Leiter | ja |
| Ausgewogen | wie Automatisch bei eingeschaltetem Schön & flüssig, aber fest (Profil-Limit gilt) | an, außer ein Profil verbietet es (auch ohne Retina) | wie Automatisch | nein |
| Am schnellsten | kein Limit | an, außer ein Profil verbietet es | wie Automatisch | nein |
| Am verträglichsten | 60 | aus | sicherster zuerst: Profil/Hinweis, dann WineD3D, DXVK, DXMT, D3DMetal | nein |
| Eigene | was die Expertenoptionen sagen | – | – | nein |

Die Rangfolge für das Limit (`effectiveFrameLimit`, `PowerSource.cappedLimit`): eigene Wahl des Spielers > Voreinstellung > Profil-Limit >
gelernter oder normaler Anteil; „Akku sparen“ kappt am Ende auf 30, wenn der Mac auf Akku läuft (`LibraryModel.swift:5263`).
Was ein Profil festlegt, das der Spieler übersteuern kann: Grafikweg (nur durch eine Wahl von Hand, die die Selbstheilung
zurücksetzt, `SettingsViews.swift:save`), MetalFX (nur durch „Eigene“; bei einer Voreinstellung gewinnt das Profil-Verbot),
FPS (Voreinstellung ersetzt es, außer bei „Ausgewogen“).

### 4.2 Wo sich die beiden Wahlen überschneiden

1. **Schön & flüssig, Automatisch und Ausgewogen sind eine Sache dreimal.** „Ausgewogen“ ist laut Kommentar „Schön & flüssig fest“
   (`Launcher.swift:175`); sie unterscheidet sich von „Automatisch“ durch drei Dinge: sie folgt dem globalen Schalter nicht,
   erzwingt MetalFX auch ohne Retina-Bildschirm, und `FramePacing` lernt nicht dagegen an. Für einen Spieler mit Standardwerten
   (Schön & flüssig an, Retina) ist das Ergebnis gleich; der Unterschied ist Technik.
2. **Grafikweg und Voreinstellung wählen beide den Weg.** „Am verträglichsten“ ordnet die Leiter der Grafikwege um; die
   Wahl „Grafikweg“ ist die Handwahl derselben Leiter. Die Selbstheilung (`LaunchHealth`) probiert bei Fehlstart den nächsten Weg,
   eine Handwahl schaltet sie für das Spiel ab. Nightforge entscheidet den Weg also schon, die Oberfläche bietet ihn trotzdem an.
3. **Das FPS-Limit steht an fünf Stellen:** Voreinstellung, FPS-Limit der Expertenoptionen, Profil, „Akku sparen“ und [Zweig] die
   Overlay-Kachel; dazu das Lernen von `FramePacing`.
4. **MetalFX steht an drei Stellen:** Schön & flüssig, MetalFX-Zeile, Voreinstellung; das Profil und der Bildschirm (Retina) beeinflussen
   alle drei.
5. **Zwei Namen für „was startet“:** „Programm“ (Optionen), [Zweig] „Startoption“ (Seite) und „Startparameter“ (Optionen).
6. **D3DMetal** ist Grafikweg, globale Einrichtung und [Zweig] eine Version-Wahl je Spiel.

### 4.3 Drei Varianten

Alle drei lassen die Auflösung der Vorgabe (`GameResolution`) unberührt und fügen **keinen neuen Weg** hinzu: gewählt wird
nur unter Grafikwegen, Limits und MetalFX-Einstellungen, die es heute gibt.

#### Variante 1 – zwei Stellungen je Spiel in der ersten Ebene (Empfehlung)

*Was der Spieler sieht.* Im Optionsblatt oben **eine** Wahl mit zwei Werten: ‹Platzhalter A› (heute Automatisch, das
heutige „Schön & flüssig“) und ‹Platzhalter B› (heute „Am schnellsten“: MetalFX an, kein FPS-Lock, für Shooter und schnelle
Spiele). Darunter „Erweitert“: „Am verträglichsten“, Grafikweg, FPS-Limit, MetalFX, HDR, D3DMetal 4, Startparameter. Eine Zeile
mit der Herkunft („Profil aus Nightforge“) bleibt. „Ausgewogen“ gibt es nicht mehr. Das globale „Schön & flüssig“ liegt unter
Erweitert in den Einstellungen.

*Was mit bestehenden Einstellungen geschieht.*

| Gespeichert | Wird | Warum nichts still verloren geht |
|---|---|---|
| Automatisch | ‹Platzhalter A› | gleich |
| Ausgewogen | ‹Platzhalter A›, wenn „Schön & flüssig“ an ist und der Bildschirm Retina; sonst „Eigene“ mit denselben Werten (MetalFX an, fester gerader Anteil) | die drei technischen Unterschiede aus 4.2 Punkt 1 werden nur dann unsichtbar, wenn sie dasselbe ergeben |
| Am schnellsten | ‹Platzhalter B› | gleich |
| Am verträglichsten | bleibt unter Erweitert; „startet nicht?“ und „Willkommen zurück“ setzen es wie heute | – |
| Eigene | bleibt „Eigene“ | – |
| Globales „Schön & flüssig“ aus | wird weiter beachtet, nur an anderer Stelle sichtbar | der Schlüssel `sharpAndSmooth` bleibt gültig |

Beim ersten Start nach der Änderung zeigt Nightforge einmal einen Hinweis, wenn eine Voreinstellung umgesetzt wurde.

*Cheat-Schutz.* Keine Änderung am Spielprozess, keine Hardware vorgetäuscht: A und B sind nur Limit und MetalFX. Heute ist
eine Lücke zu klären: Die Selbstheilung wechselt den Grafikweg bei Fehlstart, auch bei Spielen mit Anti-Cheat-Eintrag; der Code
erwähnt, dass ein Wechsel des Grafikwegs bei Overwatch verdächtig wirken kann (`ShaderCaches.swift:37`) und schaltet dort nur die
frühe Shader-Übersetzung ab. Eine Sperre des automatischen Wechsels für Spiele mit Anti-Cheat habe ich in `LaunchHealth.swift` und `Launcher.swift` **nicht gefunden**.
Vorschlag dazu: für Spiele mit Anti-Cheat-Eintrag (`ShaderCaches.hasAntiCheat`) bleibt „Erweitert“ im Optionsblatt zu und
„Am verträglichsten“ wird nicht angeboten (offene Wahl 4).

#### Variante 2 – eine globale Wahl, je Spiel nur unter Erweitert

*Was der Spieler sieht.* In den Einstellungen eine Wahl ‹Platzhalter A› / ‹Platzhalter B›, die das globale „Schön & flüssig“
ersetzt. Im Optionsblatt der ersten Ebene steht für Grafik nichts; Nightforge setzt B selbst für Spiele, die ein Profil so
kennzeichnet oder deren Genre es vermuten lässt. Im Code gibt es das Genre eines Spiels als Anzeige (`GameAbout.swift:73`), aber
**keine Regel**, die davon eine Leistungswahl ableitet: das wäre neu zu bauen. Je Spiel kann der Spieler unter Erweitert das
Gegenteil wählen.

*Bestehende Einstellungen.* Globales „Schön & flüssig“ aus wird zu A mit der Eigenart „kein FPS-Lock“ (also B global); jede
gespeicherte Voreinstellung eines Spiels bleibt als Wahl unter Erweitert sichtbar und wirksam. Nichts geht verloren; es
liegt nur versteckter.

*Cheat-Schutz.* Wie Variante 1; das automatische Setzen von B nach Genre trifft nur Limit und MetalFX.

#### Variante 3 – A und B als Wahl, „Verträglich“ als Handlung

*Was der Spieler sieht.* Wie Variante 1, aber „Am verträglichsten“ ist kein Dauerzustand im Blatt, sondern der Knopf
‹Platzhalter L› (oben im Blatt und in „startet nicht?“). Er setzt für das Spiel die Stellung, die sich im Blatt als
Zeile ‹Platzhalter M› mit „Zurück“ zeigt. Das zieht die drei heutigen Zugänge (Karte, „startet nicht?“, Willkommen
zurück) auf einen zusammen.

*Bestehende Einstellungen.* wie Variante 1; „Am verträglichsten“ gespeichert bleibt als Zeile sichtbar.

*Cheat-Schutz.* wie Variante 1; zusätzlich wäre der Knopf für Spiele mit Anti-Cheat-Eintrag ausgeblendet.

**Empfehlung: Variante 1.** Sie braucht keine neue Erkennung (die Variante 2 verlangt eine Regel, die es nicht gibt), gibt dem
Nutzer genau das zweite Profil für schnelle Spiele, und der Rest verschwindet aus dem Blick, ohne zu verschwinden. Variante 3
lässt sich später aufsetzen, wenn die Zugänge zu „Am verträglichsten“ zu viele wirken.

## 5. Offene Wahlen für den Nutzer

1. **Grafik je Spiel:** Variante 1, 2 oder 3 (Abschnitt 4.3)? Empfehlung 1.
2. **Namen** für ‹Platzhalter A› bis ‹Platzhalter M› (A/B: die zwei Stellungen; F: Home-Taste-Zeile; G: Maus-Zeile; H, I: Tab-Namen; J: „was startet“; K: „Optionen öffnen“; L, M: Knopf und Zeile der Variante 3).
3. **Einstellungen: 6 Tabs → 4** wie in 3.1, oder bei sechs bleiben und nur die Zeilen verschieben?
4. **Spiele mit Anti-Cheat:** Sperre für den automatischen Grafikwegwechsel und „Erweitert“ im Optionsblatt (4.3, Variante 1)? Das trifft heute nur Spiele, die Nightforge überhaupt startet (z. B. Overwatch über Steam).
5. **„Später spielen“ und „Anheften“** sind zwei Wege auf die Startseite: bleiben beide, oder nur einer?
6. **„Akku sparen ohne Netzteil“:** weiter aus als Standard, oder an für MacBooks im Konsolenmodus?
7. **„Mac wach halten“:** Standard „Schlafen wie gewohnt“, oder wach, solange der Konsolenmodus läuft?
8. **„Epic- und GOG-Spiele aktuell halten“** (Zweig): Standard aus, oder an, weil eine Konsole selbst aktualisiert? Der Zweig lässt es aus.
9. **Startseiten-Schalter „Angeheftete Spiele“ und „Downloads in Arbeit“ streichen** (3.1)?
10. **Spielseite: ⋯-Menü statt sechs Rundknöpfe** (3.3), oder bei Rundknöpfen für Ordner und Deinstallieren bleiben?
11. **Home-Taste (macOS 27):** die beiden Einrichten-Knöpfe in einen führen? Ob ein einzelner Fluss geht, ist technisch zu prüfen.

## 6. Nicht geklärt

- Ob die Voreinstellungskarten für eine Mac-Fassung (`platform == .mac`) im Blatt erscheinen: Bedingung nicht gefunden (2.7).
- Ob die übrigen Menüs (Fenster, Bearbeiten, Hilfe) Einträge bekommen, die Nightforge selbst setzt: nicht gefunden.
- Die genauen deutschen Texte der Zweig-Punkte stehen nur dort, wo `Strings.swift` des Zweigs sie führt; Stellen ohne Eintrag habe ich nicht erfunden.
- Die Kosten der zusammengelegten Home-Taste-Zeile und des gemeinsamen Programm/Startoption-Auswahlblatts sind nicht geschätzt.
- Ob ein Genre-Hinweis für Variante 2 aus den vorhandenen Store-Daten verlässlich ableitbar ist: nicht geprüft.
