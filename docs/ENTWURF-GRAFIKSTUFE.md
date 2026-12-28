# Grafikstufe vor dem ersten Start

Auftrag Coordinator, 24.12.2026. Anlass: God of War Ragnarök begann am 23.12. auf „Low“, weil Nightforge es wie auf einem Steam Deck startet
(`SteamDeck=1`, sonst scheitert Sonys Laufzeit). Der M5 Pro hält mehr, der Spieler erfährt davon nichts.

Zweig `claude/grafikstufe-04`: der Mechanismus, mit Tests. Der Eintrag für God of War (`profiles/mac.json` und der Test dazu) lag bis zum 27.12. auf
`claude/grafikstufe-eintrag-04` und kommt mit 0.4.0 auf `main`
(Abschnitt 3). Dass das Spiel die Startwerte annimmt, ist seit dem 24.12. abends gezeigt (Abschnitt 4).

## 1. Was gebaut ist

`iniSettings` im Profil kann jetzt **Startwerte** tragen: `"once": true`. Regeln in `Sources/Nightforge/StartingValues.swift`,
eingehängt in `Engine.applyIniSettings`, das beide Startwege rufen (`Launcher.launch`, `Launcher.launchDirect`).

| Feld | Bedeutung |
|---|---|
| `"root": "GameInstall"` | Der Spielordner. Ging bisher nicht: `applyIniSettings` kannte den Ordner des Spiels nicht und überging den Eintrag. Jetzt wird er übergeben, auch für Einträge ohne `once`. |
| `"once": true` | Startwerte: einmal, vor dem ersten Start mit Nightforge. Nur mit `GameInstall` erlaubt (Abschnitt 3). |
| `"mac": {chip, gpuCores, memoryGB, maxScreenPixels}` | Für welchen Mac und welchen Schirm die Werte gelten. Jede genannte Angabe muss erfüllt sein; was der Mac nicht verrät, gilt als nicht erfüllt. |
| `"untouched": {Schlüssel: Wert}` | Was das Spiel selbst schreibt. Nur damit darf eine vorhandene Datei Startwerte bekommen, und nur solange jeder dieser Werte noch dasteht. |
| `"whenSlow": true` | Seit 25.12.: nicht vor dem ersten Start, sondern beim nächsten Start nach einer zu langsamen Sitzung (`SlowPlay.swift`: drei Minuten unter 85 % des Limits, innerhalb von zehn). Nur mit `once` und `untouched`. Mehrere solche Einträge für eine Datei sind Stufen: nach jeder langsamen Sitzung die nächste. |
| `"estimated": true` | Seit 28.12.: Diese Werte hat auf so einem Mac niemand gemessen. Steht so im Protokoll. |
| Mehrere Einträge für dieselbe Datei | Seit 28.12.: Stufen für verschieden große Macs, die größte zuerst. Es gilt die erste, die zu Mac und Schirm passt, einmal. 0.4.0 sieht nur die erste an. |
| Wert `"{frameLimit}"` | Das Limit, auf das Nightforge diesen Start hält (0: keines). |

Die Reihenfolge der Entscheidung, in jedem Zweifel „nichts schreiben“:

1. Schon einmal angesehen (Merker `iniSetting.done.<Spiel>.<Ort>/<Datei>#<Abschnitt>`): nichts.
2. Das Spiel ist mit Nightforge schon gestartet (`LaunchPhase.seenSignatures` nicht leer): nichts.
3. Der Mac ist kleiner als verlangt, oder er verrät Chip oder Grafikkerne nicht: nichts.
4. Der Schirm ist größer als verlangt, oder seine Größe ist nicht zu lesen: nichts.
5. Ein Wert in geschweiften Klammern, den diese Version nicht kennt: nichts.
6. Die Datei fehlt: Sie wird mit dem Abschnitt und den Startwerten angelegt (Windows-Zeilenenden, sonst nichts).
7. Die Datei ist da, das Profil hat kein `untouched`: nichts. Mit `untouched`: Steht einer der Werte nicht mehr so da, nichts. Sonst
   wird die Datei erst nach `Backups/<Spiel>-settings-<Zeit>/` kopiert, dann bekommen die Zeilen ihre Werte. Ohne Kopie kein Schreiben.

Der Merker wird beim ersten Hinsehen gesetzt, wie es auch ausging. Danach schreibt Nightforge in diese Datei nie wieder: nicht nach
einem Wechsel des Schirms, nicht wenn der Spieler die Datei löscht. Ein Verweis (Symlink) an der Stelle der Datei wird nicht beschrieben, ein Pfad
aus dem Spielordner hinaus auch nicht. Im Protokoll steht eine Zeile, geschrieben oder warum nicht.

Warum „schon gestartet“ aus Nightforges eigenem Gedächtnis kommt und nicht aus Steams Spielzeit: Die Spielzeit gilt für das Konto, auch für
Stunden an einem anderen Rechner. Wer das Spiel dort gespielt hat, hat auf diesem Mac noch nichts gewählt.

## 2. Vorschlag für God of War Ragnarök

Eintrag `2322010` in `profiles/mac.json` (Zweig `claude/grafikstufe-eintrag-04`): Voreinstellung und alle neun Einzelstufen „High“,
`ScalerMethod=AMD_FSR3`, `ScalerQuality=Performance`, `FrameRateLimit={frameLimit}`. Die Einzelstufen stehen ausdrücklich da, weil offen
ist, ob das Spiel sie aus `PresetQuality` ableitet (in Thomas' Datei steht „Ultra“ neben gemischten Einzelstufen).

`untouched` nennt, was das Spiel ohne Datei von sich aus schreibt (abgelesen am 24.12., Abschnitt 4): `PresetQuality=Low`, alle neun
Stufen „Low“, `SMS_TAA`, `Native`, `DynamicScalingMode=Off`, `FrameRateLimit=0`. Steht das alles noch so in einer vorhandenen Datei und
ist das Spiel mit Nightforge noch nie gestartet, bekommt sie die Startwerte, nach der Kopie in `Backups/`. Ein geänderter Wert genügt,
und sie bleibt, wie sie ist.

„Performance“ statt „Balanced“ (Entscheidung Coordinator, 24.12.): So spielt Thomas, und es hielt die 60. „Balanced“ wäre mit geschätzten
58 Bildern zu knapp unter dem Limit.

FSR 3 bleibt der Startwert: Nach dem Coordinator (24.12. abends) war DLSS bei gleicher Stufe nicht schneller. Im Spiel heißt DLSS in
`ScalerMethod` wörtlich `NVIDA_DLSS`, so geschrieben.

Grenze: **Chip ab M5, mindestens 16 Grafikkerne, mindestens 24 GB, Schirm höchstens 1920×1080, wie das Spiel ihn sieht.** Darunter und darüber
bleibt alles, wie das Spiel es wählt.

| | |
|---|---|
| **Belegt** (`docs/TODO.md`, 23.12., M5 Pro mit 16 Grafikkernen und 24 GB, 1920×1080, D3DMetal 3.0) | „Low“ hält 60 Bilder. „High“ mit FSR 3 „Native“: 39 bis 42. „High“ mit FSR 3 „Quality“: 55. Der Mac hatte beim Spielen 2,2 GB ausgelagert. |
| **Belegt** (Datei gelesen) | Das Spiel führt `settings.ini` im Spielordner, ein Abschnitt, 27 Schlüssel, die erlaubten Werte als Kommentar je Zeile. Die Werte des Eintrags stehen alle in diesen Listen (`tests/StartingValuesTest`). |
| **Belegt** (Coordinator, 24.12., derselbe Mac, 1920×1080 am Fernseher) | Einzelstufen „High“, nur Licht auf „Low“, FSR 3 „Performance“, Limit 60: 59,9 bis 60,0 Bilder über acht Minuten. |
| **Nicht belegt** | Dieselbe Stufe mit Licht auf „High“. Der Eintrag setzt alle neun Stufen auf „High“, gemessen ist eine darunter. |
| **Geschätzt** | „Balanced“ ist nicht gemessen. Aus den beiden Messpunkten vom 23.12., linear über die gerechneten Pixel: rund 58 Bilder, „Performance“ rund 62. Die Rechnung ist grob, zwei Punkte tragen keine Kurve; die Messung vom 24.12. widerspricht ihr nicht. |
| **Geschätzt** | Dass ein M5 Max die Stufe hält (mehr Kerne, nicht gemessen). |
| **Nicht belegt, darum ausgeschlossen** | Ältere Chips mit vielen Kernen (M4 Max, M3 Max, M2 Ultra). Sie könnten es schaffen; gemessen ist keiner. Macs mit 16 oder 18 GB: Schon mit 24 GB wurde ausgelagert. |
| **Nicht belegt, darum ausgeschlossen** | Größere Schirme. Mit 2560×1440 rechnet das Spiel bei gleicher Stufe 1,8-mal so viele Pixel (Schätzung: unter 50 Bilder). Der Schirm zählt, wie Wine ihn zeigt: in Punkten, mit Retina-Modus in Pixeln. Das MacBook-Display in Punkten (1512×982) liegt darunter. |
| **Belegt** (Coordinator, 24.12. 20:27 bis 20:30) | Das Spiel nimmt eine Datei an, in der nur diese 13 Zeilen stehen, lässt sie unverändert und ergänzt die übrigen 14 Schlüssel (Abschnitt 4). |

Die Kernzahl liest Nightforge aus dem Treiber (`gpu-core-count` des `AGXAccelerator`), den Chip aus seinem Namen („Apple M5 Pro“ → 5), den
Schirm aus `GameResolution.mainScreen`, das der Start ohnehin fragt.

**Seit 27.12. setzt der Eintrag kein Limit mehr** (Audit): Es wird nur einmal geschrieben und bliebe, wie der erste Start es hatte, etwa 30 auf Akku oder 60 an einem Schirm, der später 120 zeigt. Nightforge hält jeden
Start selbst. Vorher galt: `{frameLimit}` ist das Limit des Starts (60 an 60 Hz, 60 an 120 Hz, höchstens 120; das Spiel nimmt 0 bis 120). Damit steht die
Grenze auch **im Spiel**, was nach dem Forumshinweis zu Ⓑ/○ ohnehin zu prüfen war (`docs/TODO.md`, God of War).

## 3. Profil-CI, Signatur, ältere Versionen

**Ältere Versionen (0.3.0 bis 0.3.7, an den Tags nachgelesen):** `applyIniSettings` wird dort ohne Spielordner gerufen,
`SaveTransfer.windowsRoot("GameInstall", …)` gibt nichts zurück, der Eintrag wird übergangen. Unbekannte Felder (`once`, `mac`,
`untouched`) überliest der Decoder. Ein Eintrag mit `once` und einem **anderen** Ort würde dort bei jedem Start gesetzt, über jede Wahl
des Spielers hinweg. Darum lehnt `scripts/build-profiles.py` `once` außerhalb von `GameInstall` ab.

Folge für später: Startwerte in `AppData` (Unreal, Abschnitt 5) gehen über `iniSettings` erst, wenn 0.3.x nicht mehr zählt, oder über ein
neues Feld, das alte Versionen nicht kennen.

**Profil-CI** (`.github/workflows/profiles.yml`): baut `profiles.json` aus `mac.json` und prüft `mac.json` mit `mac_problems`. Neu in
`ini_settings_allowed`: `once` nur `true`/`false`; `once` nur mit `GameInstall`; `untouched`, `mac` und `{frameLimit}` nur in Einträgen mit
`once`; `mac` nur mit den vier bekannten Namen und ganzen Zahlen; ein Wert, der ganz aus `{Name}` besteht, nur `{frameLimit}`. Ein Test
vergleicht die Namen mit dem Quelltext der App (`tests/test_build_profiles.py`). `merge_mac` übernimmt den Eintrag unverändert.

**Signatur:** Sie gilt der Datei als Ganzes (`Signature.signedContents`), neue Felder ändern daran nichts. Der Weg bleibt: `mac.json` auf
`main` → der nächtliche Lauf schlägt `profiles.json` als PR vor → Thomas liest und signiert (`scripts/sign-lists.sh bot/profiles`).
Vorher kennt keine App den Eintrag, auch kein lokaler Bau: Der bringt `profiles/profiles.json` mit, und die ändert nur das Werkzeug.

**Nebenwirkung des Eintrags:** Ein Profil aus `mac.json` zeigt „Getestet von Nightforge auf M5 Pro“. Das gilt auch in 0.3.x, und dort
startet God of War nicht (`SteamDeck=1` kommt erst mit 0.4.0). Die Notiz des Eintrags nennt 0.4.0; die Zeile selbst lässt sich für alte
Versionen nicht ändern. Darum: Eintrag erst mit oder nach dem Release von 0.4.0 auf `main`.

## 4. Live-Beweis: Nimmt das Spiel eine unvollständige Datei?

**Ergebnis (Coordinator, 24.12. 20:27 bis 20:30, zwei Starts): angenommen.** Aus den 295 Bytes der Probe machte das Spiel 1749 Bytes mit
allen 27 Schlüsseln. Die 13 Werte standen unverändert da; ergänzt hat es unter anderem `DisplayMode=Fullscreen`, `WindowSize=1512 x 982`
und `Vsync=1`. `DisplayMode` muss also nicht in die Startwerte. Ganz ohne Datei schrieb es `PresetQuality=Low`, alle neun Stufen „Low“,
`ScalerMethod=SMS_TAA`, `ScalerQuality=Native`, `DynamicScalingMode=Off`, `FrameRateLimit=0`, bei denselben Fensterwerten: die Liste für
`untouched`. Steam hat die Datei nicht aus der Cloud ersetzt. Thomas' Datei liegt wieder unverändert da. Beide Ergebnisse liegen im
Notizordner unter `nacht-direct/gow-stufe-probe/` und `nacht-direct/gow-stufe-ohne/`.

So lief der Beweis. Er brauchte diesen Zweig nicht: Die Datei wurde von Hand hingelegt, die eingespielte App kannte keinen Eintrag für
das Spiel und schrieb nichts hinein.

```bash
G="/Volumes/Games/Nightforge Games/steamapps/common/God of War Ragnarok"
N="$HOME/Library/Application Support/Claude/side-session-notes/local_755bf7fe-d220-412c-ad3d-843646eb80ad/grafikstufe"
```

1. God of War läuft nicht. Thomas' Datei beiseitelegen und die Prüfsumme merken:
   `cp -p "$G/settings.ini" "$N/settings-thomas.ini" && shasum -a 256 "$G/settings.ini" "$N/settings-thomas.ini"`
2. Die Probe hinlegen: `cp "$N/settings-probe.ini" "$G/settings.ini"` (295 Bytes, 14 Zeilen, SHA-256 beginnt mit `c8814f77be6cee63`).
   Sie hat die Form, die Nightforge bei Limit 60 schreibt: der Abschnitt und die 13 Zeilen, nach Namen sortiert, Windows-Zeilenenden.
   In der Probe steht noch `ScalerQuality=Balanced`, im Eintrag inzwischen `Performance`; für die Frage, ob das Spiel so eine Datei
   annimmt, ist das gleich. Den Text des Eintrags hält der Test auf dem Eintrags-Zweig Byte für Byte fest.
3. God of War aus Nightforge starten, bis ins Hauptmenü. Dort unter Grafik ablesen: Voreinstellung, Upscaling, Bildratengrenze.
   Das Spiel über sein Menü beenden, damit es seine Datei schreibt.
4. Ergebnis sichern und lesen: `cp "$G/settings.ini" "$N/settings-ergebnis.ini" && cat "$N/settings-ergebnis.ini"`

   | In der Datei | Heißt |
   |---|---|
   | Alle 27 Schlüssel, `PresetQuality=High`, neun Stufen „High“, `AMD_FSR3`, `Balanced` (wie in der Probe), `FrameRateLimit=60` | Angenommen und ergänzt. Der Eintrag kann so bleiben. |
   | `PresetQuality=Low`, `SMS_TAA`, `Native`, `FrameRateLimit=0` | Verworfen. Dann müsste der Eintrag die ganze Datei tragen; so nicht einspielen. |
   | Gemischt (etwa „High“ als Voreinstellung, Einzelstufen „Low“, oder umgekehrt) | Zeigt, welche Schlüssel zählen. Eintrag danach kürzen oder ergänzen. |
   | Unverändert 295 Bytes | Das Spiel hat nicht geschrieben. Zählt, was das Menü in Schritt 3 zeigte. |

   Dazu ablesen: `DisplayMode` und `WindowSize`. Startet das Spiel ohne diese Zeilen im Fenster oder in fremder Größe, kommt
   `DisplayMode=Fullscreen` in die Startwerte.
5. Zurückstellen, Spiel beendet: `cp -p "$N/settings-thomas.ini" "$G/settings.ini" && shasum -a 256 "$G/settings.ini"`.
   Die Summe muss die aus Schritt 1 sein.

Der zweite Start, gleicher Ablauf ohne Schritt 2 (Datei nur beiseitelegen), zeigte, was das Spiel von sich aus schreibt.

**Die ganze Kette** (Nightforge schreibt selbst) lässt sich auf Thomas' Mac nicht zeigen, ohne sein gelerntes Startwissen zu löschen:
Das Spiel ist hier gestartet, Regel 2 greift. Zu sehen ist nach dem Einspielen mit Eintrag die Gegenprobe: `settings.ini` hat vor und nach
dem Start dieselbe Prüfsumme, im Protokoll steht „no starting values for settings.ini – the game has started with Nightforge before“,
beim zweiten Start keine Zeile mehr. Die Kette selbst prüft `tests/StartingValuesTest` in Wegwerfordnern.

## 5. Allgemeine Unreal-Regel, später

Nicht gebaut. Sie ginge, aber nicht über diesen Weg:

- Unreal hält die Stufen in `GameUserSettings.ini` unter `%LOCALAPPDATA%\<Projekt>\Saved\Config\<Plattform>\`, Abschnitt
  `[ScalabilityGroups]`, Schlüssel `sg.ViewDistanceQuality`, `sg.ShadowQuality`, `sg.TextureQuality` und weitere, Werte 0 bis 4.
  Wo die Datei liegt, findet `GameResolution` schon.
- Der Ort ist nicht der Spielordner. Als `iniSettings` mit `once` würde 0.3.x die Werte bei jedem Start setzen (Abschnitt 3). Eine Regel in
  der App selbst hat das Problem nicht: Alte Versionen kennen sie nicht.
- Unreal wählt beim ersten Start oft selbst eine Stufe nach einem kurzen Leistungstest. Eine Regel müsste zeigen, dass diese Wahl auf dem
  Mac schlechter ist als ihre eigene; ein Beleg dafür fehlt. Viele Spiele legen eigene Schlüssel daneben, die `sg.*` übersteuern.
- Welche Stufe ein Mac hält, hängt am Spiel. Ohne Messung je Spiel bliebe nur eine grobe Tabelle nach Chip. Ehe es die gibt, ist der
  Eintrag je Spiel der vorsichtigere Weg.

## 6. Offen

- **Live-Beweis:** erbracht am 24.12. (Abschnitt 4).
- **Gemessen am 27.12. in der schweren Szene:** alles „Ultra“ 7 Bilder je Sekunde, alles „Ultra“ mit Tessellation „Low“ und TAA „Balanced“ 60. Der Eintrag trägt jetzt diese Werte
  (`PresetQuality=Custom`, sonst gelten die Einzelwerte nicht). Einzelheiten in `docs/TODO.md`, „God of War bricht in großen Szenen ein“.
- **Entschieden (Thomas und Heinzel, 27.12.):** Diese Werte bleiben, auch wenn in schweren Sekunden zwei bis fünf Bilder je Sekunde einen Takt zu spät kommen. Gesenkt wird nur, wenn man eine Stelle sieht.
- **Beide Grenzen zusammen** (die des Spiels und Nightforges, wie mit „Automatisch“): gemessen am 27.12. ab 21:21, so pünktlich wie eine allein.
- Der Mechanismus geht in den Sammelbau, der Eintrag bleibt auf seinem Zweig und kommt erst mit oder nach 0.4.0 auf `main`.
- **Entschieden** (Thomas 27.12.): die Grenze (M5, 16 Kerne, 24 GB, 1920×1080), und der Eintrag kommt mit 0.4.0.
- `claude/grafikstufe-eintrag-04` ist seit 27.12. in `claude/konsole-flaeche-04`. Offen: die Profilliste vor dem Tag neu bauen und unterschreiben (`docs/TODO.md`).
- Wer das Spiel schon gestartet hat, bekommt die Werte nie. Das gilt auch für Thomas.
- **`whenSlow` für God of War:** Der erste Kandidat steht fest, `TesselationQuality` auf „Low“. Er griffe nur bei unberührten Werten, und der Eintrag setzt sie vor dem ersten Start schon so. Als Stufe danach
  bleibt die Auflösung (`ScalerQuality`), noch nicht gemessen. Vorschlag für die Stufen: `docs/ENTWURF-DYNAMISCHE-AUFLOESUNG.md`, Abschnitt 4.
