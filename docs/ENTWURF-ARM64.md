# Entwurf: Nightforge ohne Rosetta (ARM64-Wine mit FEX)

Studie vom 8.11.2026. Nur gelesen und recherchiert: nichts geladen, gebaut oder gestartet.

**Nachtrag vom 23.12.2026: Abschnitt 10** mit dem Stand von heute, dem Vergleich der Wege und dem ersten Bauschritt.
Er gilt vor Abschnitt 9 (Nachtrag vom 21.11.2026: Prototyp und Plan), und dieser vor den Abschnitten 1 bis 7.

Kennzeichnung:
- **[Mac]** am 8.11. auf diesem Mac nachgesehen (macOS 27.0.1).
- **[Beleg]** aus der genannten Quelle gelesen.
- **[gemeldet]** nur eine Projektseite oder Mailingliste sagt es, ungeprüft.
- **[Vermutung]** meine Schlussfolgerung.

Die Nummern in eckigen Klammern verweisen auf die Quellen am Ende.

## Kurzfassung

1. **Der Windows-Weg hängt an Rosetta.** Wine, DXMT, D3DMetal und Nightforges eigene Wine-Teile sind x86_64 [Mac]. Ab
   macOS 28 ist Intel-Software nicht mehr kompatibel, außer alten Spielen [1][3]. Ob Wine darunter fällt, sagt Apple nicht.
2. **Der Weg heraus ist technisch offen, aber noch nicht fertig.** ARM64-Wine mit FEX läuft in einer CrossOver-Vorschau
   und in einem freien Projekt [5][7][8]. Die Wine-Patches waren am 7.11. noch nicht eingereicht [5].
3. **Drei Hürden entscheiden:**
   - **Das Entitlement.** Ohne es gibt es keine 32-Bit-Spiele und wohl auch kein Windows-Steam. Ein kostenloses Konto
     scheiterte daran [5].
   - **D3DMetal gibt es nicht für ARM64** [Mac][8]. Für DirectX 12 braucht es einen anderen Weg.
   - **Die Leistung ist unbekannt.** Ein Vergleich FEX gegen Rosetta in einem Spiel ist nirgends veröffentlicht [8][9].
4. **Empfehlung:** jetzt nur das Risikolose vorbereiten (Abschnitt 6), die Kontofrage entscheiden und bis etwa Mai 2027
   beobachten. Eine eigene ARM64-Engine lohnt erst, wenn Wines Patches oder CrossOvers Quellen vorliegen. Bis dahin
   bliebe nur ein Fremdzweig.

## 1. Ausgangslage auf dem Mac

| Teil | Architektur [Mac] | Ohne Rosetta |
|---|---|---|
| Nightforge, Nightforge Helper | arm64 | läuft |
| legendary (Epic), gogdl (GOG) | arm64 | läuft |
| Steam für Mac | x86_64 + arm64 | läuft |
| MoltenVK | x86_64 + arm64 | läuft |
| winecx 4.7.3 (`wine`, `ntdll.so`) | x86_64 | braucht Ersatz |
| DXMT `winemetal.so` | x86_64 | braucht Ersatz |
| D3DMetal 3.0 (`D3DMetal`, `libd3dshared`) | x86_64 | **kein Ersatz bekannt** |
| `winebus.so` (gamepad), `ntdll.so` (enginefix) | x86_64 | neu gegen die neue Engine bauen |
| `hide-steam-dock.dylib`, Vulkan-Layer, Sandbox-Helfer | x86_64 (`clang -arch x86_64`, `build.sh`) | neu bauen |
| KosmicKrisp (eigener Bau) | x86_64 | neu bauen, arm64 wäre einfacher |

Der Code nimmt x86_64 an mehreren Stellen fest an, vor allem `Engine.swift` (35 Treffer, darunter die Pfade
`lib/wine/x86_64-unix` und `x86_64-windows`), `Setup.swift` und `D3DMetalSupply.swift`. Die Einrichtung installiert Rosetta
schon, wenn es fehlt. Für macOS 28 gibt es noch keine Prüfung und keinen Hinweis.

Am 7.11. warnte macOS 27 schon beim Nightforge Helper, dass eine Komponente in macOS 28 nicht mehr öffnet
(`nightforge-rosetta-macos28`).

## 2. Was Apple sagt

- macOS 27 ist die letzte Version mit Rosetta für Intel-Apps. Für ältere, nicht mehr gepflegte Spiele, die Intel-Frameworks
  brauchen, bleibt ein Teil bestehen [1][2][3] **[Beleg]**.
- In den Release Notes zu macOS 27 steht laut Auszug: Intel-Software ist mit macOS 28.0 nicht mehr kompatibel, Altspiele
  ausgenommen. In Betaversionen schaltet `sudo game-test-tool enable` die Altspiel-Unterstützung ein, deaktiviert dabei
  aber Rosetta. Rosetta wird beim Upgrade auf 27 nicht wiederhergestellt [4] **[Beleg, nur über einen Auszug gelesen]**.
- Welche Spiele dazugehören, sagt Apple nirgends. Es gibt keine Liste, keine API, keinen Plist-Schlüssel und kein
  Entitlement dafür. Wine, CrossOver und das Game Porting Toolkit werden nicht erwähnt [1][2][3][4] **[Beleg]**.
- **[Vermutung]** Wine ist kein altes Spiel, sondern ein laufendes Programm. Darauf sollte Nightforge nicht bauen. Ein
  Projekt meldet, dass die Ausnahme seinen Spiel-Wrapper unter 27.0.1 nicht abdeckt [9] **[gemeldet]**.
- Ein Projekt meldet auch, dass 27.0.1 Rosetta entfernt habe [9] **[gemeldet]**. Auf diesem Mac ist es unter 27.0.1
  installiert **[Mac]**.

## 3. Was ARM64-Wine bräuchte

Das Grundmodell: Wine läuft nativ auf arm64. x86_64-Windows-Programme laufen über FEX als ARM64EC, 32-Bit-Programme über
FEX in WoW64. Die Unix-Seite von Wine und Grafik ist nativ arm64 [5][7][8][11].

| Baustein | Stand | Art |
|---|---|---|
| **Wine für macOS/ARM64** | Vorhanden, aber außerhalb von Wine. CodeWeavers wollte Patches einreichen und sagte das am 9.9. erneut. Am 7.11. fragte jemand nach dem Stand bis zum Wine-12-Freeze, ohne Antwort [5]. Bis Wine 11.18 fand ein Projekt keinen Merge [9]. | [Beleg] / [gemeldet] |
| **macOS-Voraussetzungen** | macOS 26.5 für x18-Modus, 4K-Seiten beim Prozessstart und TSO pro Thread (`thread_set_x86_64_compat`, Threads erben es nicht). Dazu 26.4/Xcode für den Linker-Schalter gegen PAGEZERO [5]. Ein Projekt liest im SDK andere Mindestversionen [9]. | [gemeldet] (Wine-Entwickler) |
| **FEX** | Upstream ist Linux. CodeWeavers baut eine eigene macOS-Fassung. MetalSharp nutzt FEX-2610 mit 34 eigenen Commits, nicht upstream. FEX muss eigens für ARM64EC/WoW64 gebaut sein [7][8][12]. Lizenz MIT [8]. | [Beleg] für MetalSharp, [gemeldet] für CodeWeavers |
| **DXMT (DX10/11)** | Die Doku beschreibt x86_64-PE plus Unix-Teil, nativ arm64 nur für den Bau ohne Wine. Im Repo liegt `build-arm64ec.txt`, ungeprüft [10]. Die CI baut laut einem Projekt eine arm64-Unix-Seite, liefert sie aber nicht aus [9]. CodeWeavers liefert ARM64-DXMT in der Vorschau [6]. MetalSharp nutzt den Fork Mullion mit ARM64X [8]. | [Beleg] / [gemeldet] |
| **DXMT-Haken in winemac** | Sie sind nicht in Wine, sondern Fremdpatches. Bei einem Projekt nur für `__x86_64__` gebaut, und Wine benannte in 11.18 Typen um [9]. Nightforges `graphics`-Komponente baut `winemac.so` genau so und wäre betroffen. | [gemeldet], [Vermutung] |
| **DirectX 9 (DXVK)** | Läuft als opt-in-Weg bei MetalSharp (DXVK-macOS) [8]. Ein arm64-KosmicKrisp wäre hier leichter als heute. MoltenVK ist schon universal [Mac]. | [Beleg], [Vermutung] |
| **D3DMetal (DX12, Teile von DX11)** | Nicht auf arm64 nutzbar [8], fehlt in CrossOvers Vorschau [6]. Das Toolkit 3.0 hier ist x86_64 [Mac]. Eine Aussage von Apple zu einer arm64-Fassung habe ich nicht gefunden. | [Beleg] |
| **Eigene Teile** | `hide-steam-dock`, Vulkan-Layer, Sandbox-Helfer, „Nightforge Game.app“, winebus, enginefix müssen neu gebaut werden. Die Windows-Helfer (`steamwebhelper`-Wrapper, `unity-play.exe`) bleiben x86_64-PE und liefen über FEX. | [Mac], [Vermutung] |

## 4. Die Hürden

### 4.1 Entitlement und Signatur (die erste Entscheidung)

- ARM64-Wine braucht für 4K-Seiten und x86-Kompatibilität eingeschränkte Entitlements:
  `com.apple.developer.cross-architecture-support` für bezahlte Konten, `…-unmanaged` für kostenlose. Dazu ein
  Provisioning-Profil, das im `.app`-Bündel beim Wine-Loader liegt [5] **[gemeldet, Wine-Entwickler]**.
- In der Praxis scheiterte ein kostenloses Konto: Die Seite ist nicht sichtbar, die Fähigkeit wird abgelehnt. Der Betroffene
  arbeitet nun mit abgeschaltetem SIP und AMFI [5] **[gemeldet]**. Das ist für Spieler keine Lösung. CodeWeavers' Entwickler
  hat selbst kein kostenloses Konto und konnte nicht helfen [5].
- In Apples Entitlement-Doku fand ich den Schlüssel nicht (die erwartete Adresse ergibt 404) [4]. Das beweist nichts, passt
  aber zu dem, was der Betroffene berichtet.
- MetalSharp signiert mit Developer ID, bettet ein Profil in ein eigenes Bündel für den Loader ein, nutzt zusätzlich
  `disable-executable-page-protection` und notarisiert [7] **[Beleg]**.
- **Was ohne Entitlement geht** [7] **[Beleg]**: x86_64 und ARM64 mit 16K-Seiten, **kein 32-Bit**.
- **Folgen für Nightforge [Vermutung]:**
  - Nightforge hat ein selbst signiertes Zertifikat und ist nicht notarisiert (`docs/CODESIGNATUR.md`). Für den Vertrieb
    an alle reicht das wohl nicht. Ein kostenloses Profil wäre an registrierte Macs gebunden. Nötig wäre also ein
    bezahltes Apple-Developer-Konto mit Developer ID.
  - Ein neuer Signaturweg ändert die Identität der App. macOS würde die Rechte wieder einmal abfragen.
  - Der gehärtete Lauf verträgt sich womöglich nicht mit `DYLD_INSERT_LIBRARIES` (`hide-steam-dock`). Das müsste man
    ersetzen oder mit einer Ausnahme erlauben.

### 4.2 32-Bit-Spiele

32-Bit läuft nur über FEX-WoW64 und braucht das Entitlement für den unteren 4-GB-Adressraum [7] **[Beleg]**. Das betrifft
Mafia II und Left 4 Dead 2. CrossOver 27 soll laut einer ungeprüften Notiz 32-Bit-Flaschen aufgeben (Blog nicht lesbar).

### 4.3 Launcher

- **Epic und GOG sind der leichte Fall.** legendary und gogdl sind schon arm64 [Mac], die Spiele startet Nightforge direkt.
- **Windows-Steam ist der schwere Fall:**
  - Es enthält laut einem Projekt 31 i386-Programme, braucht also 32-Bit und damit das Entitlement [9] **[gemeldet]**.
  - Sein Browser ist Chromium unter FEX. In MetalSharps Messung ist kalter JIT-Code etwa 380-mal langsamer als nativ [8].
    **[Vermutung]** Das trifft Steams Oberfläche und den Start.
  - CEF läuft dort als Testprogramm, die Steam-Seite lädt, mit Darstellungsfehlern [8]. Einen vollständigen
    Windows-Steam-Client unter FEX bestätigt keine Quelle.
- **Alternative: Steam für Mac als Brücke.** Es ist schon universal [Mac]. MetalSharp und `neutron` lassen Windows-Spiele
  so an Mac-Steam hängen [8][9] **[gemeldet, `neutron` nicht mehr erreichbar]**. Das wäre eine größere Änderung an
  Nightforges Steam-Weg, aber der Weg, der keine 32-Bit-Teile braucht.
- CrossOvers Vorschau hat laut Sekundärquellen Einschränkungen bei Launchern [6]. Die Originalseite war nicht lesbar.

### 4.4 DirectX 12

Ohne D3DMetal bleiben Mullions noch frühes D3D12 und VKD3D-Proton als Option [8]. Wukong, Control und andere
DX12-Spiele hätten damit keinen geprüften Weg. Overwatch hängt zudem an `libd3dshared` (`nightforge-engine-04`).

### 4.5 Leistung

- MetalSharp misst auf einem M4 nur Kleinstprogramme: x86_64 etwa wie nativ bei Integer- und Gleitkomma-Last, 1,67-fach
  bei CPython, 32-Bit 2,42-fach, kalter JIT 380-fach [8] **[Beleg]**.
- Einen Vergleich mit Rosetta und Zahlen aus Spielen gibt es nicht [8][9]. Ein Projekt setzt sich 70 % als Schwelle, mit dem
  Hinweis, das sei eine Einschätzung [9].
- TSO läuft bei MetalSharp per Emulation, nicht in Hardware. Red Dead Redemption 2 hängt ohne [7] **[Beleg]**.

### 4.6 Anti-Cheat

Keine Quelle sagt etwas zu Anti-Cheat unter FEX auf dem Mac. Nightforges Regeln bleiben: keine Umgehung, Hinweis vor dem Download.

## 5. Reihenfolge

Daten: CrossOver 27 wird für Anfang 2027 erwartet [6]. Die Betas von macOS 28 etwa ab Juni 2027 sind eine Erwartung, keine
Aussage von Apple [9]. Der Release wäre nach bisherigem Muster im Herbst 2027 **[Vermutung]**.

| Schritt | Inhalt | Voraussetzung |
|---|---|---|
| **0. Jetzt** | Abschnitt 6, Kontofrage klären, Beobachtung | keine |
| **1. Engine wählen** (bis ~Mai 2027) | Upstream-Wine mit Shanks' Patches, CodeWeavers' Quellen, oder ein Community-Zweig. Sonst: Nutzer bleiben auf macOS 27 | Patches oder Quellen öffentlich |
| **2. Prototyp** | Eigener Prefix, ein 64-Bit-Spiel über Epic/GOG mit DXMT (ABZU), gleicher Tag gegen die x86_64-Engine | Schritt 1, Fremdcode mit dem OK des Nutzers |
| **3. Entscheidung Leistung** | Eigene Schwelle vorher festlegen, etwa 80 % der Bildrate und keine neuen Stopps | Schritt 2 |
| **4. Eigene Teile** | Helfer, Layer, Pfade je Architektur, `winemac`-Haken, Komponenten je Architektur | Schritt 3 |
| **5. 32-Bit und Steam** | Mit Entitlement: WoW64 und Windows-Steam. Ohne: Steam für Mac als Brücke prüfen | Kontofrage |
| **6. DX12** | Beobachten, ob Apple D3DMetal für arm64 bringt. Sonst D3D12 über Mullion oder VKD3D prüfen | offen |
| **7. Parallel ausliefern** | x86_64-Engine bis macOS 27, ARM64-Engine ab 28. Spiele ohne Weg klar benennen | Schritte 4–6 |

Der realistische Fall für Herbst 2027 **[Vermutung]**: 64-Bit-Spiele mit DirectX 10/11 über Epic und GOG zuerst, Steam danach,
DirectX 12 und 32-Bit je nach Apple und Konto später.

## 6. Was jetzt ohne Risiko geht

Nichts davon lädt Fremdcode oder ändert das Verhalten für Spieler auf macOS 27. Gebaut am 8.11. auf `claude/arm64-vorbereitung`:

1. **Hinweis für macOS 28** (gebaut, `RosettaSupport.swift`). Ab macOS 28, wenn `arch -x86_64` nicht läuft: bei der Einrichtung
   und beim Start eines Windows-Spiels ein klarer Satz, ohne Install-Knopf und ohne Versprechen. Bis macOS 27 wird nichts
   zusätzlich geprüft und nichts anders angezeigt. Auf macOS 28 kann noch niemand testen: siehe Punkt 8.
2. **Komponenten mit Architektur** (gebaut). Optionales Feld `arch`, fehlt es: x86_64. Nightforge lässt Einträge weg, die
   nicht unter Rosetta laufen. Alte Apps ignorieren das Feld und würden einen arm64-Bau für ihren halten, darum verlangt
   `validate-manifest.py` dafür eine eigene Kennung (`wine-arm64`). In der echten Liste steht es noch nirgends.
3. **Pfade bündeln** (gebaut, `WineFolders.swift`). Nur `Engine.swift`; `D3DMetalSupply.swift` beschreibt Apples eigenes
   Paket und bleibt.
4. **Eigene Helfer: anders als hier ursprünglich geplant.** Nur der Vulkan-Layer ist jetzt universal, ihn lädt allein der
   x86_64-Loader im Spielebündel. Dock-Hider und Sandbox-Helfer bleiben x86_64, sonst änderte sich das Verhalten:
   `DYLD_INSERT_LIBRARIES` geht an alles, was Steam startet. Heute überspringen arm64-Programme die Bibliothek, universal
   würden sie sie samt AppKit laden. Der Sandbox-Helfer liefe als arm64, weil Nightforge ihn aus einem arm64-Prozess startet.
   Dass beide für arm64 bauen, prüft `tests/test_helper_architectures.py`. Universal werden sie mit der ARM64-Engine.
5. **Keine neuen x86_64-Abhängigkeiten** (Prüfung gebaut, `tests/test_no_new_x86_only.py`, Regel in `CONTRIBUTING.md`).
6. **Vergleichswerte** (gebaut). Berichte sagen jetzt, wie Wine lief (`runsOn`). Die drei Spieletests vom 3.11. mit gemessenen
   Bildraten liegen in `docs/spieletest`. Das ist wenig: ABZU und The Forest, teils mit belastetem Mac. Ein Lauf auf
   ruhigem Mac wäre die bessere Basis.
7. **Beobachtungsliste, monatlich:** Abschnitt 8.
8. **Sobald eine macOS-28-Beta da ist:** `tests/arm64/macos28-probe.sh` auf einem Testvolumen, das nicht zum Spielen dient,
   vor und nach `game-test-tool enable` (der Schalter stellt Rosetta ab [4]). Das Skript zeigt auch, ob `/usr/bin/true` noch
   einen x86_64-Teil hat. **[Vermutung]** Fehlt er, schlüge die Prüfung aus Punkt 1 auch bei vorhandenem Rosetta an. Dann
   muss sie vor dem ersten Einsatz ein anderes Programm nehmen.

## 7. Entscheidungen für den Nutzer

Stand 8.11. Fortgeschrieben und neu geordnet in Abschnitt 9.7.

1. **Apple-Developer-Konto?** Davon hängen 32-Bit-Spiele und wohl Windows-Steam ab, außerdem Notarisierung und Signaturweg.
2. **Fremdzweig oder warten?** Ein Community-Zweig wie MetalSharp wäre früher da, bindet aber an ein kleines Projekt (35 Sterne,
   eigene Skripte unter AGPL [7]). Empfehlung: warten bis Mai 2027, dann entscheiden.
3. **Was sagen wir den Spielern?** Empfehlung: nichts versprechen, ab der macOS-28-Beta klar benennen, was geht.
4. **Spieletest-Werte im Repository?** Die drei Berichte in `docs/spieletest` werden mit dem Merge öffentlich. Die Prüfung
   des Importers fand weder Namen noch Pfade. Sie enthalten Spielenamen, Bildraten und „Apple M5 · macOS 27.0“.
5. **Wer geht die Beobachtungsliste durch?** Von Hand, oder eine monatliche Aufgabe, die nur liest und berichtet.
6. **Testvolumen für die Beta?** Sobald es eine macOS-28-Beta gibt: ein eigenes APFS-Volumen dafür, oder bis zum Release warten.

## 8. Beobachtungsliste

Monatlich durchgehen und die Spalte „Stand“ fortschreiben. Solange nichts Neues kommt, bleibt alles wie heute.

| Was | Wo | Worauf es ankommt | Stand (23.12.2026) |
|---|---|---|---|
| Wine: Merge-Requests zu macOS/ARM64 | https://gitlab.winehq.org/wine/wine/-/merge_requests/12716 | Erscheint Wine 12.0 mit ARM64 für macOS? Bleibt macOS 27 die Untergrenze? Fällt die Pflicht zum Profil? | Gemergt am 26.11., in Wine 11.23, Wine 12.0 bei rc3; verlangt macOS 27 und ein Profil [29] |
| CrossOver 27 und seine Quellen | https://www.codeweavers.com/crossover/source | Ist 27 erschienen? Liegen die ARM64-Quellen samt FEX offen? Bleiben 32-Bit-Flaschen? | Nicht erschienen, Quellen nur für 26.3.0 [32] |
| FEX für macOS | https://github.com/FEX-Emu/FEX/releases | Gibt es upstream einen macOS-Bau? Vergleich mit Rosetta aus einem Spiel? | Upstream nur Linux (FEX-2612.1), macOS nur in Forks, keine Spielzahlen [36] |
| DXMT mit arm64-Paket | https://github.com/3Shain/dxmt/releases | Kommt Direct3D 12 in einen Release? Bleibt das ARM64-Paket dabei? | 0.81 vom 8.12. liefert ARM64X, LGPL; Direct3D 12 nur im Quelltext [35] |
| Toolkit und D3DMetal für arm64 | https://developer.apple.com/games/game-porting-toolkit/ | Enthält 4.0 beta 4 arm64 und CrossArchitecture? Nennt Apple es selbst? Ändert sich die Lizenz? | Für beta 4 von drei Projekten gemeldet [28], von Apple nicht genannt [26]; hier 3.0 und 4.0 beta 3 [27] |
| Apples Definition der Altspiele | https://support.apple.com/en-us/102527 | Liste, API oder Schlüssel? Wird Wine genannt? | Unverändert: Mac-Spiele für Intel, keine Liste, Wine nicht genannt [25] |
| mach9, die fertige ARM64-Engine | https://github.com/athei/mach9/releases | Erscheint es weiter? Bleibt der Loader notarisiert? Was ändert sich für einbettende Launcher? | 0.8.1 vom 16.12., 0.9.0-rc.1 vom 22.12.; verlangt macOS 27; Loader notarisiert, Profil bis 2044 [33][34] |
| Berechtigung für kostenlose Konten | https://gitlab.winehq.org/wine/wine/-/wikis/MacOS-Building/ARM64-Provisioning-Profiles | Fällt die Pflicht zum bezahlten Konto? Dokumentiert Apple die Berechtigung? | Unverändert: bezahltes Konto nötig, keine Doku [30][31] |
| Mullion, Direct3D 10 bis 12 auf Metal | https://github.com/dttdrv/mullion/releases | Läuft der Testkorb? Wie schnell gegen D3DMetal? | 0.5.1 vom 13.12., LGPL, in mach9 0.9.0-rc.1 als Wahl [39] |
| KosmicKrisp für vkd3d-proton | https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44928 | Ist Transform Feedback gemergt? Kommt Descriptor Heap? | Offen seit dem 5.10.; in Mesas Liste fehlt beides für den Treiber [38] |
| macOS 28: Beta und Release Notes | https://developer.apple.com/documentation/macos-release-notes | Gibt es eine Seite für macOS 28? Was steht dort zu Rosetta, Wine und der Berechtigung? | Keine Seite [25] |

## 9. Stand November 2026

> **Nachtrag 23.12.2026.** Maßgeblich ist jetzt Abschnitt 10. Überholt sind hier vor allem: Punkt 5 der Kurzfassung
> (Direct3D 12), der Stand von Wine, DXMT und mach9 in 9.2, die Pfade des Prototyps in 9.3, die Fassung von M0 in
> 9.4 und die Liste der Entscheidungen in 9.7.

Nachtrag vom 21.11.2026, auf diesem Mac (macOS 27.2.1, Apple M5, nur die Command Line Tools). Anders als bei der Studie
wurde geladen, gebaut und gestartet; was genau, steht in 9.3. Die Quellen [13] bis [24] sind vom 21.11.
**[Helfer]** heißt: Die Seite hat ein Hilfsprogramm gelesen und berichtet, nicht ich selbst.

> **Nachtrag 23.11.2026 (nach staging geholt, Zweig `claude/arm64-plan-04`).** Der Abschnitt stammt vom Zweig
> `claude/vibrant-meninsky-0f7097` (26756f3f) und steht hier unverändert. Was seitdem überholt ist, trägt den Vermerk
> **[überholt 23.11.]**. Grundlage ist die Engine-Bestandsaufnahme vom 23.11. (`ROADMAP-0.4.md`, „Engines zuerst“).
> Neu nachgesehen im Netz wurde dafür nichts. Die Stände von mach9, MetalSharp, Wines Merge-Request und FEX sind die
> vom 21.11.
>
> | Am 21.11. | Stand 23.11. |
> |---|---|
> | Plan ab „Dezember 2026, nach 0.3.3“ | 0.3.4 ist erschienen, 0.3.5 im Release. Rosetta ist Punkt 5 der Roadmap 0.4, nach D3DMetal 4, Startzeit, Kompatibilitätsliste und Klassikern. M0 rückt damit hinter diese Punkte. |
> | Direct3D 12 über „vkd3d“ (CrossOvers Bausteinliste) | Wines eigenes vkd3d 2.x reicht für die Spiele nicht. Gemeint ist durchweg **vkd3d-proton 3.1**, und dem fehlt auf KosmicKrisp Transform Feedback (Caretaker-Demo, `TODO.md`). |
> | DXMT „Release 0.80 vom April“ | Weiterhin kein neuer Release seit April. Nightforge fährt 0.80 mit eigenen Patches. ARM64X gibt es nur aus fremdem Bau (mach9). |
> | GPTK 4: „eine arm64-Fassung … nirgends angekündigt“ | Bestätigt: GPTK 4 (4.0b3) hat kein arm64. Auf ARM64 bleibt D3DMetal also ganz weg, auch die neue Wahl „D3DMetal 4 zulassen“ (Zweig `claude/d3dmetal4-messen-04`). |
> | Prototyp unter `tests/arm64/` | Die Quellen und `fex-proto.sh` liegen weiter nur auf `claude/vibrant-meninsky-0f7097` (357137e5), nicht in staging. Für den FEX-Lauf aus 9.3 b) diesen Zweig auschecken oder die fünf Dateien von dort holen. |

### 9.1 Kurzfassung

1. **Es geht, und es gibt es fertig.** Das Projekt mach9 hat seit dem 7.11. fünfmal ein ARM64-Wine mit FEX, DXMT,
   vkd3d-proton und Windows-Steam veröffentlicht, nach eigenen Worten „made to be embedded in a launcher“ [19]. Der
   Loader ist mit Developer ID signiert, von Apple notarisiert und trägt die Berechtigung in einem Profil, das für
   alle Macs gilt **[Mac]**.
2. **Wine zieht nach.** CodeWeavers hat die Patches am 18.11. bei Wine eingereicht (Merge-Request 12716, offen). Sie
   verlangen macOS 27 [16].
3. **Die Berechtigung braucht ein bezahltes Apple-Entwicklerkonto**, 99 US-Dollar im Jahr. Das sagen Apple und Wine
   übereinstimmend [15][17]. Ohne sie startet ein selbst gebautes ARM64-Wine hier nicht; die Probe in 9.3 zeigt, woran.
   Wer mach9s signierten Loader einbettet, braucht kein eigenes Konto.
4. **Der Prototyp ist halb fertig.** Die Rosetta-Seite ist gemessen. Die FEX-Seite ist vorbereitet, aber nicht gelaufen:
   Diese Sitzung darf kein Programm starten, das sie aus dem Netz geladen hat. Ein Befehl des Nutzers holt das nach (9.3).
5. **Direct3D 12 verliert D3DMetal**, und mit ihm dessen Lizenzfrage. An seine Stelle tritt vkd3d-proton auf KosmicKrisp.
   Für Wukong, Control und Overwatch ist das ungeprüft. **[überholt 23.11.]** Gemeint ist vkd3d-proton 3.1, nicht Wines
   vkd3d 2.x. Dem fehlt auf KosmicKrisp heute Transform Feedback.

Die drei offenen Punkte der Studie:

| Offen am 8.11. | Antwort am 21.11. |
|---|---|
| Bekommt ein kostenloses Konto die Berechtigung? | Nein. Apple: „only available to paid teams“ [15]. Die Variante für kostenlose Konten gibt es, sie lässt sich aber nicht beantragen; Apple führt das als Fehler. |
| FEX gegen Rosetta in Zahlen | Weiter nirgends veröffentlicht. Die eigene Messung hat erst die Rosetta-Hälfte (9.3). |
| CodeWeavers' Blog | Sperrt automatische Abrufe weiter (403). Bekannt ist nur, was Suchauszüge zeigen. |

### 9.2 Was heute gilt

**Apple**

| Punkt | Stand | Quelle | Art |
|---|---|---|---|
| Rosetta | macOS 27 ist die letzte Version mit Rosetta für Intel-Apps. Bestehen bleibt ein Teil für „older, unmaintained gaming titles that rely on Intel-based frameworks“. Ab macOS 28 gilt das laut Supportseite nur für „certain“ solche Spiele. | [1] vom 1.9., [3] vom 21.9. | [Beleg], im Wortlaut gelesen |
| Release Notes zu macOS 27 | Jetzt ganz gelesen. Intel-Software ist mit macOS 28.0 nicht mehr kompatibel, „excluding legacy games“. In Betas schaltet `sudo game-test-tool enable` die Altspiel-Unterstützung ein. Das schaltet Rosetta ab, andere Prozesse können abstürzen, und außerhalb von Betas gibt es das Werkzeug nicht. Rosetta kommt beim Upgrade auf 27.0 nicht von selbst zurück. Die Systemeinstellungen listen Intel-Apps, die mit 28 enden; Spiele sollen dort nicht stehen (ein behobener Fehler zeigte „Steam Game“). | [4] | [Beleg] |
| Dieser Mac | Unter 27.2.1 ist Rosetta installiert und läuft. `game-test-tool` gibt es nicht. `/usr/bin/true` hat noch einen x86_64-Teil. | | [Mac] |
| Welche Spiele | Ein Apple-Ingenieur im Entwicklerforum, Juni 2026: „x86_64 macOS games should continue to work as they do on macOS 26.“ Gemeint sind Mac-Spiele für Intel. Wine, CrossOver und Windows-Spiele nennt Apple weiter nirgends. | [14] | [Beleg], [Helfer] |
| Schnittstellen | Apple hat gebaut, was ein ARM64-Wine braucht: den Start mit 4K-Seiten (`posix_spawnattr_set_4k_page_size_np`, ab 26.0) und die freie Nutzung des Registers x18 (`os_set_custom_x18_abi_enabled`, ab 26.4). Der Kommentar im SDK nennt als Zweck „compatibility layers for other ABIs“. | [13] | [Mac] |
| Berechtigung | Xcode 27 kennt die Fähigkeit „Cross-architecture Compatibility Framework“. Sie ergibt `com.apple.developer.cross-architecture-support`. Eine Dokumentation gibt es noch nicht. Für kostenlose Konten siehe 9.1. | [15], Sept. und Okt. 2026 | [Beleg], [Helfer] |
| Game Porting Toolkit | Version 4 ist seit der WWDC 2026 in der Beta. Eine arm64-Fassung von D3DMetal oder der Testumgebung habe ich nirgends angekündigt gefunden. Das hier installierte D3DMetal 3.0 ist x86_64. **[überholt 23.11.]** Bestätigt: Auch GPTK 4 (4.0b3) hat kein arm64. | [24]; [Mac] | nur gesucht, nicht bei Apple gelesen |

**[Vermutung]** Zusammen genommen: Apple lässt Rosetta für Windows-Spiele auslaufen und öffnet zugleich den Weg für ein
natives Wine. Auf die Spiele-Ausnahme zu bauen wäre falsch, sie meint Mac-Spiele.

**Wine und CodeWeavers**

| Punkt | Stand | Quelle | Art |
|---|---|---|---|
| Wine | Merge-Request 12716 „Add support for ARM64 on macOS“ von Brendan Shanks: eingereicht am 18.11.2026, 12 Commits, offen, 26 Kommentare (ohne Anmeldung nicht lesbar), zurzeit mit Konflikten. Er verlangt macOS 27: Die Schnittstellen gibt es ab 26.5, aber erst 27 hält die unteren 8 GB des Adressraums frei. Neu sind `--enable-codesign-identity` und `--enable-provisioning-profile`. Ohne Profil warnt `configure`, Wine stürze beim Start ab. | [16] | [Beleg] |
| Wines Wiki | „a paid Apple Developer membership ($99/year) is required“; an kostenlosen Konten werde gearbeitet. Beschrieben ist ein Entwicklungsprofil, das an registrierte Macs gebunden ist. | [17] | [Beleg] |
| CrossOver 27 | Nicht erschienen, soweit erkennbar: Die Quellseite bietet nur 26.3.0, das Blog-Verzeichnis zeigt bis zum 16.9. keinen Release. Aus Suchauszügen: Vorschau seit 31.7. mit ARM64-Wine und eigenem FEX ab macOS 26.5, nach eigenen Worten „still very unpolished“; CrossOver 27 Anfang 2027, nur noch für Apple silicon, ohne 32-Bit-Flaschen. | [6][18] | [gemeldet] |
| „27.0 braucht kein Rosetta“ | Das ist eine Forenmeinung, keine Aussage von CodeWeavers. Ein anderer Forennutzer berichtet, die Beta starte 32-Bit-Programme über FEX. | [6][15] | [gemeldet] |
| Quelltext | Offen liegt nur CrossOver 26.3.0. Die Liste der Bausteine nennt Wine, vkd3d, DXVK, MoltenVK und LLVM; FEX, DXMT und D3DMetal fehlen. **[überholt 23.11.]** Das vkd3d dort ist Wines vkd3d 2.x. Für Direct3D-12-Spiele reicht es nicht, der Plan meint vkd3d-proton. CodeWeavers legt GPL- und LGPL-Teile je Release offen, für 27 also erst mit dem Release. | [18] | [Beleg], [Helfer] |

**FEX, DXMT, DXVK, Direct3D 12**

| Punkt | Stand | Quelle | Art |
|---|---|---|---|
| FEX | Lizenz MIT. Upstream nennt sich weiter einen Emulator „for Arm64 Linux“, letzter Release FEX-2611.1 vom 11.11.2026. Einen macOS-Bau gibt es dort nicht, aber Mac-Nutzer melden dort Fehler (Overwatch hängt nach zwei Minuten, 19.11.). macOS-Fassungen: CodeWeavers (nicht offen), athei/FEX (offen, MIT), MetalSharp. | [20][23] | [Beleg] |
| DXMT | Lizenz LGPL 2.1 oder neuer, „Feifan He for CodeWeavers“. Release 0.80 vom April enthält nur x86_64. **[überholt 23.11.]** Seit April weiterhin kein Release. Im Repository liegt `build-arm64ec.txt` mit `-marm64x`. mach9 liefert DXMT als ARM64X: Ein x64-Spiel lädt die native Hälfte, nur der Code des Spiels läuft durch FEX. | [21][19] | [Beleg] |
| DXVK | Keines der beiden freien Projekte nimmt es als Standard. MetalSharp bietet es als Schalter, mach9 nimmt für Direct3D 9 das eigene mtld3d (zlib). | [19][22] | [Beleg] |
| Direct3D 12 | D3DMetal gibt es für arm64 nicht. mach9 nimmt vkd3d-proton auf KosmicKrisp; laut Notiz zu 0.4.0 stürzen Unreal-5-Spiele mit `-dx12` im Menü nicht mehr ab. MetalSharp nimmt Mullion, wahlweise VKD3D-Proton. Zu Wukong oder Control berichtet niemand. DXMT bekommt seit November Befehle für DXIL, die Shader-Form von Direct3D 12. **[Vermutung]** Das deutet auf Direct3D 12 in DXMT. | [19][21][22] | [Beleg] |

**Die zwei fertigen ARM64-Engines**

| | mach9 [19] | MetalSharp-Wine [22] |
|---|---|---|
| Stand | 0.4.0 vom 17.11.2026, fünf Releases seit 7.11. | 8.0 vom 18.11.2026 |
| Wine | 11.21 mit CrossOvers Patches (msync) und eigenen | 11.20 |
| Grafik | DXMT (10/11), vkd3d-proton (12), mtld3d (9), Zink (OpenGL) | Mullion (9 bis 12), VKD3D-Proton, DXVK |
| Windows-Steam | läuft laut README | Anleitung im README |
| 32 Bit | ja, über FEX | ja, ab macOS 26.4 |
| macOS | ab 26.4 | ab 15 |
| Download | 132 MB, entpackt 1,1 GB [Mac] | 994 MB |
| Eigene Teile | zlib | AGPL 3.0 |
| Für fremde Launcher | ja: den Ordner `wine/` einbetten, `wine.app` nicht anfassen, Regeln je Spiel über `WINE_COMPATDB` | als App für den eigenen Launcher |
| Sterne auf GitHub | 38 | 37 |

Beide enthalten Wine (LGPL 2.1 oder neuer). mach9 enthält dazu FEX (MIT), DXMT und vkd3d-proton (LGPL 2.1), Mesa (MIT),
GStreamer mit FFmpeg (in der Regel LGPL, nicht nachgeprüft) und mtld3d (zlib) [19][23]. Unter `share/licenses` liegen
im Paket nur vier Texte, die LGPL ist nicht dabei **[Mac]**.

**Was mach9s Signatur zeigt [Mac]** (mit `codesign`, `spctl` und `security cms` gelesen, nichts gestartet):

- Signiert von „Developer ID Application: Alexander Theissen (WLKUUJD25W)“, gehärteter Lauf. Gatekeeper: „accepted,
  source=Notarized Developer ID“.
- Berechtigungen: `com.apple.developer.cross-architecture-support`, `com.apple.security.custom-x18-abi-toggle`,
  `cs.allow-jit`, `cs.disable-executable-page-protection`, `cs.disable-library-validation`, `device.audio-input`.
- Das eingebettete Profil „Mach9 Loader“ gilt für alle Geräte (`ProvisionsAllDevices`), erstellt am 15.10.2026, gültig
  bis 10.10.2044. **Der Weg mit Developer ID reicht also für den Vertrieb an alle**, anders als das Entwicklungsprofil
  aus Wines Wiki. Das beantwortet die Frage aus 4.1.
- Der Loader heißt „Mach9“ (`app.mach9.loader`), Kategorie Spiele, mit Game Mode. So hieße jeder Spielprozess.
- `cs.allow-dyld-environment-variables` fehlt: `DYLD_INSERT_LIBRARIES` wirkt im Loader nicht. So lädt Nightforge heute
  `hide-steam-dock` in Wines Prozesse. `disable-library-validation` erlaubt dagegen eigene, anders signierte
  Unix-Bibliotheken wie Nightforges `winebus.so`.
- Laut mach9s Doku startet Wine ohne die Berechtigung gar nicht, einen Rückfall auf 16K-Seiten gibt es nicht. Wer das
  Paket einbettet, darf `wine.app` weder neu signieren noch ändern [19].

### 9.3 Prototyp

Alles liegt in `build/arm64` (von git ignoriert), die Quellen und das Skript in `tests/arm64/`. Nightforges Prefix und
sein laufendes Wine blieben unberührt; während der Läufe lief auf dem Mac die Live-Runde zu 0.3.3.

**a) Laden und prüfen: lief.**

```
$ curl -L -o wine-v0.4.0-macos-arm64.tar.xz https://github.com/athei/mach9/releases/download/v0.4.0/wine-v0.4.0-macos-arm64.tar.xz
http 200 bytes 131698496
$ shasum -a 256 wine-v0.4.0-macos-arm64.tar.xz
3b81aac9b93d5652872673b400769ec525f3bc2f1f7e2ec82c9f851d0a0db05d
$ spctl -a -t exec -vvv wine/lib/wine/aarch64-unix/wine.app
accepted
source=Notarized Developer ID
origin=Developer ID Application: Alexander Theissen (WLKUUJD25W)
$ lipo -archs wine/lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine
arm64
```

**b) Das ARM64-Wine starten: nicht gelaufen.** Schon `wine --version` hat die Sicherheitsprüfung dieser Sitzung
abgelehnt. Sie startet kein Programm, das sie selbst aus dem Netz geladen hat, auch kein notarisiertes. Das ist eine
Grenze der Sitzung, nicht von macOS. Nachholen kann es der Nutzer mit zwei Befehlen, etwa fünf Minuten:

```
tests/arm64/fex-proto.sh fex build/arm64/mach9-0.4.0/wine
tests/arm64/fex-proto.sh table
```

Der Lauf nimmt einen eigenen Prefix in `build/arm64`, öffnet kein Fenster und startet keinen Loader, den macOS nicht als
notarisiert annimmt. Diese Hälfte des Skripts ist ungetestet. Scheitert der Direct3D-Teil ohne Fenster, lässt
`PROTO_WINDOWS=1` Wines Mac-Treiber an.

**c) Was macOS ohne die Berechtigung erlaubt: lief.** Ein eigenes arm64-Programm versucht, was Wines Loader braucht
(`tests/arm64/proto/entitlement-probe.c`), ad hoc signiert, ohne Schlüssel und ohne Profil:

```
$ tests/arm64/fex-proto.sh probe
macOS 27.2.1, ad hoc signed, no entitlement:
probe: page size 16384
pages: posix_spawn: Malformed Mach-o file
low: memory at 0x1000000: (os/kern) invalid address
x18: custom use switched on and off again
ad hoc signed, claiming com.apple.developer.cross-architecture-support without a profile:
... Killed: 9
exit code 137 (137: macOS killed it at the start)
```

- **4K-Seiten:** Der Start wird verweigert. mach9 und Wines Merge-Request sehen keinen Rückfall auf 16K-Seiten vor.
  Dass es an der Berechtigung liegt, sagen mach9s Doku und die Warnung in Wines `configure` [16][19]; die Probe
  selbst zeigt nur die Weigerung.
- **Speicher unter 4 GB:** verweigert. Den brauchen 32-Bit-Programme und 64-Bit-Programme mit fester Ladeadresse.
- **x18:** geht auch ohne Berechtigung.
- **Berechtigung nur behaupten:** macOS beendet das Programm beim Start.
- Mit Wines Linker-Schaltern (`-pagezero_size,0x200000000`, `-x86_64_layout_emulation`, `-no_fixup_chains`) ist das
  Ergebnis dasselbe. Der Linker der Command Line Tools nimmt sie an.

Ein selbst gebautes ARM64-Wine scheitert hier also nicht am Bauen, sondern am Start. Es fehlt genau ein Profil mit der
Berechtigung, und das gibt es nur mit dem bezahlten Konto. Für DXMT fehlt diesem Mac zusätzlich Xcodes Metal-Compiler.

**d) Die Rosetta-Seite: lief.** Dieselben Programme, die später unter FEX laufen sollen, in einer Kopie der heutigen
Engine (winecx 4.7.3, Wine 11.17, DXMT 0.80) mit eigenem Prefix:

```
$ tests/arm64/fex-proto.sh rosetta 3
side: rosetta
wine: wine-11.17
loader: x86_64
macOS: 27.2.1, Apple M5, load 4.87 3.81 3.07
hello from a 64-bit x86 Windows program
process machine: none (not WoW64), native machine: x86_64
cpuid vendor: GenuineIntel, hypervisor leaf: , brand: VirtualApple @ 2.50GHz
hello from a 32-bit x86 Windows program
process machine: i386, native machine: x86_64
d3d11off 64-bit
device: feature level 0xb000, created in 34 ms
d3d11.dll: Z:\...\build\arm64\proto\rosetta64\d3d11.dll
winemetal.dll (DXMT): loaded
adapter: Apple M5 (vendor 0x106b)
picture: corner ff007fff, centre ff00ff00: PASS
```

Der Direct3D-Test zeichnet ohne Fenster in eine Textur und liest einen Bildpunkt zurück. Gemessen, je der beste von
drei Läufen, in Millisekunden:

| Test | Was er belastet | Rosetta, 64 Bit | Rosetta, 32 Bit | FEX |
|---|---|---:|---:|---|
| `int_hash` | Rechnen in Registern | 338 | 827 | offen |
| `sieve` | Schreiben in Speicher | 336 | 285 | offen |
| `sort` | `qsort` der C-Laufzeit mit Rückruf ins Programm | 348 | 577 | offen |
| `mandel` | Gleitkomma: SSE2 in 64 Bit, x87 in 32 Bit | 65 | 6836 | offen |
| `fib` | Aufrufe und Rücksprünge | 91 | 89 | offen |
| `api_calls` | 23 Mio. Windows-Aufrufe im Prozess | 698 | 742 | offen |
| `heap` | 4 Mio. `HeapAlloc`/`HeapFree` | 209 | 272 | offen |
| `events` | 600 000 Aufrufe an ein Ereignis (msync) | 128 | 140 | offen |
| `threads` | acht Threads, gesperrte Befehle | 122 | 136 | offen |
| Direct3D 11, 20 000 kleine Zeichenaufrufe je Bild | Prozessorseite von DXMT | 6,5 | 17,7 | offen |
| Direct3D 11, schwerer Pixel-Shader auf 2048 × 2048 | Grafikchip | 2,2 | 2,1 | offen |
| Start von `hello64.exe` bei laufendem Wine-Server | Prozessstart | 35 | | offen |

Was die Zahlen sagen und was nicht:

- Es sind Kleinstprogramme. Sie zeigen, wo sich die beiden Wege unterscheiden werden, nicht wie ein Spiel läuft.
- Der Mac war nicht ruhig. Für den Vergleich beide Seiten direkt nacheinander messen.
- x87-Gleitkomma ist unter Rosetta rund hundertmal langsamer als SSE2 (6836 gegen 65 ms). Das trifft alte
  32-Bit-Spiele. mach9 schaltet für x87 eine verringerte Genauigkeit ein [19]. **[Vermutung]** Dort dürfte FEX klar
  vorn liegen, mit anderer Prüfsumme in dieser Zeile.
- 32-Bit-Zeichenaufrufe kosten unter Rosetta das 2,7-Fache der 64-Bit-Aufrufe.
- Auf der FEX-Seite läuft ein anderes Wine (11.21) und ein anderes DXMT. Der Vergleich misst die beiden Engines, wie
  Nightforge sie ausliefern würde, nicht FEX und Rosetta allein.

### 9.4 Plan bis zur macOS-28-Beta

Reihenfolge wie in Abschnitt 5, jetzt mit Monaten. Die Beta im Juni 2027 ist eine Erwartung, keine Zusage von Apple.

| Monat | Meilenstein | Fertig, wenn |
|---|---|---|
| **Dezember 2026**, nach 0.3.3 **[überholt 23.11.: nach den Engine-Punkten 1–4 der Roadmap 0.4]** | **M0 Zahlen und Weg.** Der Nutzer startet den FEX-Lauf aus 9.3. Entscheidungen 1 bis 3 aus 9.7. | Die Spalte „FEX“ ist gefüllt, und es steht fest, ob der erste Versuch mit mach9s Loader läuft. |
| **Januar 2027** | **M1 Ein Spiel.** Hinter einem versteckten Testschalter: Baustein `winecx-arm64` (Arbeitstitel) mit `arch: arm64`, eigener Prefix `Prefix-arm64`, ABZU (64 Bit, Direct3D 11, GOG oder Epic) startet aus Nightforge über DXMT. Dazu nachsehen, ob Wine 12 den Merge-Request enthält. | ABZU startet und endet aus Nightforge, die Bildrate steht neben der der x86_64-Engine vom selben Tag. |
| **Februar 2027** | **M2 Eigene Teile** (9.5): Ordner und Loader je Engine, Grafikweg ohne D3DMetal, Regeln je Spiel, Controller, Overlay, Vorhang, Diagnose. | Der Testkorb der 64-Bit-Spiele mit Direct3D 9 bis 11 von Epic und GOG läuft mit Controller. |
| **März 2027** | **M3 Steam und 32 Bit.** Windows-Steam im ARM64-Prefix: anmelden, laden, starten. Left 4 Dead 2 und Mafia II. Startzeit des Steam-Clients messen. Spätestens jetzt Entscheidung 2 (eigenes Konto). | Ein 64-Bit- und ein 32-Bit-Steam-Spiel starten aus Nightforge; entschieden ist: Windows-Steam unter FEX oder Steam für Mac als Brücke. |
| **April 2027** | **M4 Direct3D 12 und die übrigen Launcher.** Wukong, Control und die Caretaker-Demo über vkd3d-proton. Overwatch und Battle.net, die heute an `libd3dshared` hängen. | Für jedes Spiel im Testkorb steht fest: läuft, läuft schlechter, oder läuft nur bis macOS 27. |
| **Mai 2027** | **M5 Entscheidung.** Schwelle aus Abschnitt 5 prüfen (80 % der Bildrate, keine neuen Stopps). Die ARM64-Engine als Wahl im Testbuild für macOS 27. Texte für Spieler. | Ein Testbuild mit beiden Engines ist auf dem Mac, die Liste der Spiele ohne Weg ist geschrieben. |
| **Juni 2027** | **M6 macOS-28-Beta.** Eigenes Testvolumen, `tests/arm64/macos28-probe.sh`, der Testkorb auf der Beta. `RosettaSupport` wählt ab macOS 28 die ARM64-Engine, statt nur zu warnen. | Ein Windows-Spiel startet aus Nightforge auf der Beta ohne Rosetta. |
| **Herbst 2027** | Release zu macOS 28: x86_64-Engine bis macOS 27, ARM64-Engine ab 28. | |

Jeder Meilenstein ist eine eigene Session auf einem eigenen Zweig. Vor M1 braucht es nichts außer den Entscheidungen 1
bis 3.

### 9.5 Was Nightforge umbauen muss

| Teil | Heute | Mit der ARM64-Engine |
|---|---|---|
| Baustein | `winecx`, x86_64 | Zweiter Baustein mit `arch: arm64` und Kennung auf `-arm64` (Vorarbeit aus Abschnitt 6). Auf macOS 28 wählt Nightforge ihn, bis macOS 27 bleibt `winecx`. |
| Ordner | `WineFolders`: `x86_64-unix`, `x86_64-windows`, `i386-windows` (21 Stellen in `Engine.swift`) | Je Engine: `aarch64-unix`, `aarch64-windows`, `i386-windows`. `WineFolders` wird von festen Werten zu einer Eigenschaft der Engine. |
| Loader | Nightforge baut „Nightforge Game.app“ um Wines Loader (Game Mode, Name im Dock) | Der Loader ist das signierte `wine.app` und darf nicht verändert werden. Mit mach9s Loader heißt der Prozess „Mach9“, mit eigenem Konto „Nightforge“. |
| Direct3D 10/11 | DXMT als eigene Bausteine `dxmt` und `graphics`, als „native“ DLLs im Prefix | DXMT steckt in der Engine. `graphics` und `installDXMTNatives` entfallen für sie. |
| Direct3D 12 | D3DMetal (`D3DMetalSupply.swift`, Profilfelder, `needsRosettaLibrary`; **[23.11.]** dazu `d3dmetal4` und die Wahl „D3DMetal 4“ je Spiel) | Kein D3DMetal, auch nicht in Version 4: vkd3d-proton der Engine (3.1, ohne Transform Feedback auf KosmicKrisp). Profile, die D3DMetal verlangen, brauchen einen zweiten Weg oder den Vermerk „nur bis macOS 27“. |
| Direct3D 9 | DXVK auf KosmicKrisp oder MoltenVK | mtld3d oder WineD3D der Engine. Der eigene KosmicKrisp-Bau entfällt, die Engine bringt einen mit. |
| Regeln je Spiel | DLL-Tausch und Ladereihenfolgen im Prefix (`layerOverrides`) | mach9: Regeln in `WINE_COMPATDB`, je Prozess. Ein kleiner Übersetzer von Nightforges Profilen dorthin. |
| Prefix | einer, gemeinsam für alle Spiele | Zunächst ein zweiter (`Prefix-arm64`), damit der Rückweg bleibt. Spielstände und Steam-Anmeldung übernehmen ist ein eigener Schritt. |
| `winebus.so` (Baustein `gamepad`) | für winecx gebaut, DualSense mit Xbox-Kennung | Für die neue Wine-Fassung als arm64 neu bauen, oder prüfen, ob die Engine es schon richtig macht. Laden geht, siehe `disable-library-validation`. |
| `ntdll.so` (Baustein `enginefix`) | Patch an winecx | Entfällt wohl. Prüfen, ob der Fehler dort noch besteht. |
| Helfer am Mac | `hide-steam-dock` und `nightforge-sandbox` x86_64, Vulkan-Layer universal | Die beiden werden universal (Abschnitt 6, Punkt 4). `hide-steam-dock` kommt heute über `DYLD_INSERT_LIBRARIES` in Wines Prozesse; im signierten Loader wirkt das nicht. Steams Fenster aus dem Dock zu halten braucht dort einen anderen Weg. |
| Windows-Helfer | `steamwebhelper`-Wrapper, `unity-play.exe`, Controller-Antwort: x86_64-PE | Bleiben, laufen durch FEX. Testen. |
| Steam-Client | Windows-Steam im Prefix | In M3 entscheiden: Windows-Steam unter FEX (Chromium durch FEX, Startzeit messen) oder Steam für Mac als Brücke. |
| Rosetta | Einrichtung installiert Rosetta; `RosettaSupport` warnt jenseits von macOS 27 | Auf macOS 28 kein Rosetta verlangen und die ARM64-Engine wählen. |
| Berichte | `runsOn` sagt, wie Wine lief | Um „arm64 mit FEX“ ergänzen, damit Vergleichswerte getrennt bleiben. |
| Anti-Cheat | Hinweis vor dem Download, keine Umgehung, GeForce Now als Hauptknopf | Bleibt unverändert. Keine Quelle sagt etwas zu Anti-Cheat unter FEX; die Liste gilt für beide Engines. |
| CI | Wächter gegen neue x86_64-Teile | Bleibt. Dazu ein Lauf, der den arm64-Baustein prüft: Signatur des Loaders unverändert, Profil nicht abgelaufen. |

### 9.6 Risiken

1. **Ein Mann, ein Zertifikat.** mach9s erster Release ist zwei Wochen alt, das Projekt hat 38 Sterne. Hört es auf oder verliert der Loader
   seine Notarisierung, steht eine eingebettete Engine still. Dagegen hilft nur der eigene Loader (Entscheidung 2);
   die Quellen dafür liegen offen.
2. **Apple ändert die Regeln.** Die Berechtigung ist nicht dokumentiert. Sie kann strenger werden oder für kostenlose
   Konten aufgehen.
3. **Leistung unbekannt.** Bis zum FEX-Lauf gibt es keine Zahl, bis M1 keine aus einem Spiel. Kalter Code ist unter
   FEX langsam (Abschnitt 4.5); das trifft den Start von Steam.
4. **Direct3D 12.** vkd3d-proton auf KosmicKrisp ist jung (**[23.11.]** 3.1, ohne Transform Feedback). Wukong läuft heute mit D3DMetal bei 63 Bildern pro Sekunde;
   ob es dort startet, weiß niemand. Overwatch braucht heute `libd3dshared`.
5. **Zwei Engines bis Herbst 2027.** Jedes Profil und jeder Fix muss auf beiden gelten oder sagen, für welche er ist.
6. **macOS-Untergrenze.** Upstream-Wine verlangt macOS 27, mach9 26.4. Wer älter fährt, bleibt bei der x86_64-Engine.
7. **Der Termin.** Bis zur Beta sind es sieben Monate, daneben laufen 0.3.4 und Folgende. **[überholt 23.11.]** 0.3.4 ist
   erschienen. Vor Rosetta stehen in der Roadmap 0.4 die Engine-Punkte 1–4.

Weggefallen: die Sorge aus 4.1, Developer ID reiche nicht für alle Macs, und die Lizenz von D3DMetal, soweit es die
ARM64-Engine betrifft.

### 9.7 Entscheidungen für den Nutzer

1. **Den FEX-Lauf starten?** Zwei Befehle aus 9.3, fünf Minuten, am besten bei ruhigem Mac. Erst danach gibt es Zahlen.
2. **Fremder Loader oder eigenes Konto?**
   - **A: mach9s signierten Loader einbetten.** Kostet nichts, geht sofort. Nightforge hängt dann an einem fremden
     Zertifikat, und die Spielprozesse heißen „Mach9“.
   - **B: Apple Developer Program**, 99 US-Dollar im Jahr [17] (Apples Preis in Euro habe ich nicht nachgesehen).
     Eigener Loader aus offenen Quellen, eigener Name. Notarisierung löst nebenbei Gatekeeper für Nightforge selbst.
     Dafür ändert sich die Signatur der App, macOS fragt die Rechte einmal neu ab, und der Bau braucht Xcode
     (GitHubs Runner haben es).
   - Empfehlung: M1 mit A, weil es nichts kostet und nichts festlegt. B bis März entscheiden, mit den Zahlen aus M1.
3. **Dürfen LGPL-Teile aus fremdem Bau in einen Baustein?** Wine, DXMT, vkd3d-proton und GStreamer, gebaut von mach9.
   Dieselbe Art Frage wie heute bei winecx und DXMT. Nightforge müsste Lizenztexte und den Weg zu den Quellen
   mitliefern; im Paket selbst fehlen die Texte. Bis zum Ja wird nichts eingebaut.
4. **Kontakt zu mach9s Autor?** Das Projekt sucht Launcher, die es einbetten. Eine Nachricht klärt, ob der Name des
   Loaders wählbar wird und wie lange das Profil trägt. Das ist ein Schritt nach außen, also Sache des Nutzers.
5. **Was fällt bei Direct3D 12 weg?** Annehmen, dass einzelne Spiele ab macOS 28 nicht mehr laufen, und sie klar
   benennen? Oder Direct3D 12 zur Bedingung für den Umstieg machen? Empfehlung: benennen, nicht warten.
6. **Ab welchem macOS bekommt man die ARM64-Engine?** Empfehlung: bis macOS 27 nur als Wahl, ab macOS 28 von selbst.
7. **Testvolumen für die Beta im Juni 2027** (aus Abschnitt 7, Punkt 6): weiter offen.
8. **Was sagen wir den Spielern?** Empfehlung wie am 8.11.: nichts versprechen, ab M5 sagen, was geht.

Nächster Schritt: Entscheidung 1.

## 10. Stand Dezember 2026

Nachtrag vom 23.12.2026, auf diesem Mac (macOS 27.3, nur die Command Line Tools). Gelesen und statisch geprüft:
Pakete wurden geladen, entpackt und mit `lipo`, `codesign`, `security cms` und `plutil` gelesen. Gestartet wurde
nichts davon, auch kein Spiel, kein Wine und kein Nightforge. An Nightforges Code hat diese Sitzung nichts geändert.
Die Quellen [25] bis [44] sind vom 23.12. **[Mac]** heißt in diesem Abschnitt: am 23.12. auf diesem Mac nachgesehen.
Was eine Quelle sagt, steht mit ihrer Nummer. Meine Schlüsse stehen unter „Schluss“ oder tragen **[Vermutung]**.
Wo dieser Abschnitt den Abschnitten 1 bis 9 widerspricht, gilt dieser.

### 10.1 Kurzfassung

1. **Der Termin steht.** Apples Texte sind seit dem 21.11. unverändert: macOS 27 ist das letzte mit Rosetta, danach
   bleibt es nur für ältere Intel-Spiele für den Mac [25]. Zu Wine sagt Apple weiter nichts. Bis zur ersten Beta von
   macOS 28 (erwartet im Juni 2027) sind es knapp sechs Monate.
2. **ARM64-Wine ist kein Sonderbau mehr.** Wines Merge-Request 12716 ist seit dem 26.11. gemergt und steckt in
   Wine 11.23; Wine 12.0 steht beim dritten Release-Kandidaten [29]. DXMT 0.81 vom 8.12. liefert die ARM64-Dateien
   selbst mit, unter LGPL [35] **[Mac]**. Am 21.11. gab es beides nur aus mach9s Bau.
3. **Die Berechtigung kostet weiter ein bezahltes Apple-Konto**, 99 US-Dollar im Jahr [30]. Für kostenlose Konten hat
   sich nichts bewegt [30][31].
4. **mach9 ist bei 0.8.1** (16.12.) und verlangt jetzt macOS 27. Der Loader ist hier geprüft: signiert, notarisiert,
   Profil gültig bis 2044 [34] **[Mac]**. Es bleibt das Projekt eines Einzelnen, und für einen Launcher gelten engere
   Regeln als im November: keine `DYLD_*`-Variablen, kein Eingriff in den Dateibaum, Regeln je Spiel nur über mach9s
   eigene Datenbank [33].
5. **Neu, aber nur gemeldet:** Apples Toolkit 4.0 beta 4 soll D3DMetal für arm64 und eine eigene x86-Übersetzung für
   ARM64-Wine („CrossArchitecture“) enthalten. Das melden drei Projekte, die ihre Importe daran angepasst haben [28];
   Apples Seiten sagen es nicht [26]. Auf diesem Mac liegt nur beta 3 [27]. Stimmt die Meldung, ist Punkt 5 aus 9.1 („Direct3D 12
   verliert D3DMetal“) überholt.
6. **Zahlen fehlen weiter.** Der FEX-Lauf aus 9.3 ist nicht gelaufen, und eine veröffentlichte Messung von FEX gegen
   Rosetta in einem Spiel habe ich nicht gefunden [36][40].
7. **Empfehlung.** Nicht warten: M0 jetzt bauen, also die festen x86-Annahmen im Code hinter eine Beschreibung der
   Engine legen, ohne dass sich am Verhalten etwas ändert, und die fehlende FEX-Messung nachholen. Die ersten Spiele
   mit mach9s fertigem Loader als verborgener Test-Engine starten, weil das nichts kostet und nichts festlegt. Als Ziel
   für macOS 28 den eigenen Loader mit bezahltem Apple-Konto einplanen und darüber bis März 2027 entscheiden; über den
   Weg für Direct3D 12 erst, wenn das Toolkit 4.0 beta 4 geprüft ist.
8. **Der erste Bauschritt (M0)** steht in 10.5 so, dass eine andere Sitzung ihn bauen kann: Inventar der x86-Annahmen,
   fünf Schritte ohne Verhaltensänderung, zwei Messwerkzeuge, Abnahme.

Was sich seit dem 21.11. geändert hat:

| Am 21.11. | Am 23.12. |
|---|---|
| Merge-Request 12716 eingereicht, offen | Gemergt am 26.11., in Wine 11.23, Wine 12.0 bei rc3 [29] |
| DXMT: Release 0.80 nur x86_64, ARM64X nur aus mach9s Bau | Release 0.81 mit `aarch64-unix` und `aarch64-windows`, LGPL 2.1 oder neuer [35] **[Mac]** |
| mach9 0.4.0, läuft ab macOS 26.4 | 0.8.1, verlangt macOS 27, neuer Aufbau des Pakets [33][34] |
| Im mach9-Paket fehlen die Lizenztexte | `share/licenses` enthält die Texte und eine Quellenliste [34] **[Mac]** |
| „Wie lange trägt das Profil?“ offen | Profil gilt vom 15.10.2026 bis zum 10.10.2044, für alle Macs [34] **[Mac]** |
| D3DMetal gibt es nur für x86_64 | Für 4.0 beta 4 als universell gemeldet, hier nicht nachprüfbar [28] |
| vkd3d-proton 3.1 | 3.2; auf KosmicKrisp fehlt Upstream weiter Transform Feedback [37][38] |
| Direct3D 12 auf ARM64: nur vkd3d-proton | Drei Kandidaten: D3DMetal (falls bestätigt), Mullion, vkd3d-proton (10.2) |
| FEX-Lauf wartet auf den Nutzer | Wartet weiter; das Skript braucht vorher neue Pfade (10.5) |

### 10.2 Was die Quellen sagen, und was ich daraus schließe

**a) Apple und Rosetta**

- Developer News vom 1.9. und Support-Dokument 102527: Wortlaut unverändert. macOS 27 ist das letzte mit Rosetta, ab
  macOS 28 bleibt es für bestimmte ältere, nicht mehr gepflegte Spiele, die an Intel-Frameworks hängen [25].
- macOS 27 Release Notes, unverändert: Intel-Software läuft ab 28.0 nicht mehr, ausgenommen Altspiele.
  `sudo game-test-tool enable` schaltet Rosetta zum Testen ab, nur in Betas. Nach einem Upgrade wird Rosetta nicht
  wiederhergestellt [25].
- macOS 27.3 Release Notes: neu sind nur Hinweise für Audio-Plug-ins, Druckdialog-Erweiterungen und Druckertreiber,
  die Rosetta brauchen [25].
- Eine Seite für macOS 28 gibt es nicht (404), eine Dokumentation der Berechtigung auch nicht (404). Die
  Xcode-27.3-Notizen sagen nichts zu Cross-Architecture [25].
- **[Mac]** macOS 27.3, Rosetta installiert. Kein `game-test-tool` (das gibt es nur in Betas). Kein
  CrossArchitecture-Framework im System oder im SDK.

Schluss: Termin und Ausnahme sind unverändert. Die Ausnahme meint Intel-Spiele für den Mac. Die Mac-Fassungen, die
Nightforge startet, können darunter fallen, Wine nicht (wie 9.2). Nachmessen lässt sich das erst mit einer Beta von
macOS 28.

**b) Wine, Merge-Request 12716**

- Gemergt am 26.11. (zehn Commits), enthalten in Wine 11.23 vom 27.11.; die Ankündigung nennt „Support for ARM64
  macOS“ [29].
- Tags: wine-12.0-rc1 (4.12.), rc2 (11.12.), rc3 (18.12.). Wine 12.0 selbst steht aus [29].
- Der Bau verlangt macOS 27, eine Signier-Identität und ein Provisioning-Profil (`--enable-codesign-identity`,
  `--enable-provisioning-profile`) [29].
- Gemergt sind auch AVX und erweiterte Kontexte auf ARM64 (12747, 12733). Offen: 13041 vom 20.12. (lädt
  `libwow64fex.dll` und `wowbox64.dll` als Rückfall) und 12928 (eine Registerabfrage für macOS) [29].
- Einen x86-Übersetzer bringt Wine nicht mit. FEX kommt dazu [29][36].

Schluss: Ein eigener Bau kann von Wine 12 ausgehen statt von CrossOvers unveröffentlichten Patches. Upstream liefert
nicht: FEX für macOS, die Signatur, die Direct3D-Schichten, einen Weg für Direct3D 9.

**c) Die Berechtigung**

- Wine-Wiki, unverändert: Nötig ist eine bezahlte Mitgliedschaft, 99 US-Dollar im Jahr. An kostenlosen Konten werde
  gearbeitet. Entwicklungsprofile gelten nur für eingetragene Macs [30].
- **[gemeldet]** NixOS-Forum: Am 29.11. heißt es, die Berechtigung gebe es nur für bezahlte Konten, die Fassung für
  kostenlose könne Wine noch nicht nutzen. Am 1.12. läuft dort Wine 11.23 als arm64, mit bezahltem Konto, nachdem das
  Profil nach `wine.app/Contents/embedded.provisionprofile` kopiert und signiert wurde [31].
- Apples Forum (Threads [14] und [15]) war am 23.12. nicht lesbar: Die Seite verlangt eine Bot-Prüfung, die nicht
  umgangen wurde. Suchauszüge zeigen keine neue Antwort von Apple. Für diese Threads gilt der Stand vom 21.11.
- **[Mac]** mach9s Profil ist ein Developer-ID-Profil für alle Geräte, erstellt am 15.10.2026, gültig bis zum
  10.10.2044 [34].

Schluss: Ein Profil aus einem bezahlten Konto trägt rund 18 Jahre und gilt für alle Macs. Die Frage aus 9.7, wie lange
das Profil trägt, ist damit beantwortet. Offen bleibt, ob Apple die Berechtigung enger fasst; dokumentiert ist sie
nicht. Den Preis in Euro habe ich nicht nachgesehen, Apples Programmseite nannte ihn beim Abruf nicht.

**d) mach9**

- Releases 0.5.0 (4.12.), 0.6.0 (5.12.), 0.7.0 (7.12.), 0.8.0 (14.12.), 0.8.1 (16.12.), dazu 0.9.0-rc.1 (22.12.) als
  Vorabfassung. 63 Sterne, ein Beitragender, 69 offene Issues [33].
- Seit 0.5.0 braucht es macOS 27; 0.4.0 bleibt für macOS 26 stehen [33]. **[Mac]** `LSMinimumSystemVersion` ist 27.0.
- Seit 0.8.0 ist das Paket anders aufgebaut: `wine/` enthält `wine.app` und drei Verweise (`bin`, `lib`, `share`), Wine
  liegt unter `wine.app/Contents/SharedSupport/wine`, gestartet wird über `bin/wine` [33] **[Mac]**.
- **[Mac]** Paket 0.8.1 [34]: 114,8 MB geladen, 945 MB entpackt. `codesign --verify --deep --strict` meldet keinen
  Fehler. Developer ID, Notarisierung angeheftet, Zeitstempel 16.12. Berechtigungen: `cross-architecture-support`,
  `allow-jit`, `disable-executable-page-protection`, `disable-library-validation`, `custom-x18-abi-toggle`,
  `device.audio-input`. Nicht dabei ist `allow-dyld-environment-variables`. Das Programm `wine` ist nur arm64.
- **[Mac]** Ordner: `aarch64-unix`, `aarch64-windows` (783 Einträge), `i386-windows` (858), kein `x86_64-windows`.
  Enthalten sind `libarm64ecfex.dll` und `libwow64fex.dll` (FEX), DXMT, WineD3D, mtld3d für Direct3D 9, vkd3d-proton,
  KosmicKrisp (`lib/external/libvulkan_kosmickrisp.dylib`), GStreamer, `compatdb.so` und `winebus.so`. Ein
  `lsteamclient` gibt es nicht: Spiele brauchen wie heute den Windows-Steam im Prefix.
- Regeln für Launcher [33]: den Baum samt Verweisen kopieren, `wine.app` nicht verändern und nicht neu signieren (eine
  Datei im Baum bricht das Siegel), `share/licenses` mitgeben. Regeln je Spiel gehen über `WINE_COMPATDB`; geschrieben
  werden sie mit einer Rust-Bibliothek, das Format ist veröffentlicht.
- Grafik [33]: Direct3D 9 über mtld3d, 10 und 11 über DXMT, 12 über vkd3d-proton auf KosmicKrisp mit eigenen
  Mesa-Patches und nur für 64 Bit. 0.9.0-rc.1 bringt Mullion als Wahl für Direct3D 10 bis 12. DLSS über `nvext` zeigt
  dem Spiel eine NVIDIA-Karte.
- Vom Projekt genannte Spiele: Left 4 Dead ist spielbar (0.7.0), der Rockstar-Launcher läuft auf DXMT, dazu
  Korrekturen für Steam und für den DualSense nach einer Neuverbindung (0.8.0). Zu Wukong, Control und Overwatch steht
  nichts da [33].

Schluss:
- Die Lücke aus 9.7 Punkt 3 (Lizenztexte fehlen im Paket) ist geschlossen.
- `hide-steam-dock.dylib` kommt in diesen Loader nicht hinein. An ihr hängen heute das Verstecken im Dock, die
  Netzwerk-Reihenfolge, der D3DMetal-Takt und die Register-Korrektur. Auf ARM64 braucht jedes davon einen anderen Ort
  oder entfällt. Für den ersten Prozess löst mach9 das Dock selbst (Start über `bin/wine`).
- Nightforges Bausteine `gamepad` (`winebus.so`) und `enginefix` (`ntdll.so`) lassen sich nicht in den versiegelten
  Baum legen. Ob ein Ort außerhalb genügt, hat niemand gezeigt **[Vermutung]**.
- Die Spielprozesse heißen „Mach9“.
- `tests/arm64/fex-proto.sh` kennt den alten Aufbau und muss vor dem Lauf angepasst werden (10.5).
- Die Abhängigkeit von einem Autor und einem Zertifikat ist dieselbe wie im November. Das Profil läuft nicht ab; das
  Risiko ist ein Ende des Projekts oder ein Widerruf.

**e) FEX**

- FEX-2612 (4.12.) bringt AVX für WoW64 und nutzt Wines neue AVX-Unterstützung für ARM64EC, der eigene Wine-Patch
  entfällt. FEX-2612.1 folgte am 11.12. [36].
- Upstream baut weiter nur für Linux. Fassungen für macOS gibt es in Forks: bei mach9 und bei MetalSharp;
  CodeWeavers' Fassung ist nicht öffentlich [33][36][40].
- Eine veröffentlichte Messung FEX gegen Rosetta in einem Spiel habe ich nicht gefunden. MetalSharps Zahlen sind weiter
  der Kurztest vom 22.10. [40].

Schluss: FEX ist das Teil, das ein eigener Bau aus einem Fork nehmen müsste (MIT, das ist erlaubt). Zahlen gibt es nur
aus eigener Messung.

**f) DXMT**

- Release 0.81 vom 8.12. `LICENSE`: LGPL 2.1 oder neuer; 0.80 stand unter MIT [35].
- Release-Notiz: DXMT läuft mit ARM64-Wine und lässt sich als ARM64 oder ARM64EC bauen. Direct3D 12 steht im Quelltext
  (über 400 Commits), ist aber nicht im Release, und einen Termin nennt der Autor nicht [35].
- **[Mac]** Paket `dxmt-v0.81.tar.gz` (35,1 MB): Ordner `aarch64-unix`, `aarch64-windows`, `x86_64-unix`,
  `x86_64-windows`, `i386-windows`. `aarch64-unix/winemetal.so` ist arm64. `d3d11.dll`, `dxgi.dll` und `winemetal.dll`
  in `aarch64-windows` tragen den Maschinentyp ARM64 mit CHPE-Metadaten, sind also ARM64X. `nvapi64.dll` und
  `nvngx.dll` liegen dort ebenfalls.

Schluss: Direct3D 10 und 11 auf ARM64 hängen nicht mehr an mach9s Bau. Nightforges eigene DXMT-Patches gibt es für
arm64 erst, wenn der Baustein `graphics` auch dafür gebaut wird; `graphics.yml` baut heute x86_64 und i386. Die
LGPL-Pflichten sind dieselben, die Nightforge seit dem Ja vom 8.11. für seinen DXMT-Bau erfüllt
(`docs/ENTSCHEIDUNG-DXMT-LGPL.md`).

**g) vkd3d-proton auf KosmicKrisp**

- vkd3d-proton 3.2 (4.12.): Descriptor Heap ist jetzt der Standardweg, mit `VKD3D_CONFIG=no_descriptor_heap` als
  Rückfall. Zu macOS steht nichts da [37].
- Mesa, `docs/features.txt`: Der Treiber `kk` steht bei Vulkan 1.0, 1.1 und 1.3 als fertig. Er fehlt bei
  `VK_EXT_transform_feedback`, `VK_EXT_descriptor_heap`, `VK_EXT_descriptor_buffer`, Mesh-Shadern und Ray Query [38].
- Mesas Merge-Request 44928 (Transform Feedback für `kk`) ist offen seit dem 5.10., zuletzt bewegt am 23.12. Der
  Entwurf 46529 (MetalFX) ist seit dem 19.11. unberührt. Mesa 26.3.3 erschien am 21.12. [38].
- mach9 trägt eigene Mesa-Patches für Transform Feedback, Device-Generated Commands und Sparse Resources [33].

Schluss: Mit Mesa aus Upstream fehlt vkd3d-proton auf KosmicKrisp weiter, woran die Caretaker-Demo scheitert. Nur ein
gepatchter Bau schließt das. Ob Nightforges eigener KosmicKrisp-Bau diese Patches tragen könnte, ist nicht geprüft.

**h) D3DMetal für arm64**

- Apples Seite: Toolkit 4 zum Laden, die Evaluierungsumgebung unterstützt Metal 4. Kein Wort zu arm64, zur
  Beta-Nummer oder zu CrossArchitecture. Das README des Repositorys nennt nur „Game Porting Toolkit 4“ [26].
- **[gemeldet]** Drei Projekte beschreiben beta 4 (ab dem 12.12.) gleich [28]: Sie enthält
  `external/CrossArchitecture.framework` (arm64e, von Apple signiert, laut Liesmich eine x86_64-Übersetzung für
  ARM64-Wine), `wine/aarch64-windows` und `wine/aarch64-unix`, und ein universelles `D3DMetal.framework`. cuvee
  (12.12.) und Whisky (13.12., gemergt am 14.12.) haben ihre Importe angepasst. MetalSharp hat D3DMetal am 13.12. in
  seinen arm64-Bau gehängt und am 15.12. CrossArchitecture als Wahl neben FEX ergänzt: braucht macOS 27, war in
  einem Kurztest langsamer als FEX (1,7 s gegen 0,65 s) und ist mit keinem Spiel getestet.
- **[Mac]** Auf diesem Mac liegt das Toolkit 4.0 beta 3, vom Nutzer am 8.12. bei Apple geladen [27]. Das äußere
  Abbild enthält die Evaluierungsumgebung 4.0 beta 3, den Metal Shader Converter und die Remote-Werkzeuge. Das
  innere Abbild verlangt beim Öffnen die Zustimmung zu Apples Lizenz. Das hat diese Sitzung nicht getan, sein Inhalt
  ist hier also nicht gelesen.
- **[Mac]** Der Lizenztext lässt sich ohne Öffnen lesen. Er ist bytegleich mit dem Text von 3.0, den Nightforge
  mitliefert (sha256 `5abb2d05…`). Einzeln weitergeben darf man danach nur `D3DMetal.framework` als Ganzes und die
  Teile im Ordner `redist`, jeweils nicht kommerziell.
- **[Mac]** Nightforges Lager enthält nur D3DMetal 3.0. Der Import (`D3DMetalSupply.swift`) kennt Dateilisten für
  `3.0` und `4.0b3` und lässt genau `D3DMetal.framework` und `libd3dshared.dylib` sowie die Ordner `x86_64-windows`
  und `x86_64-unix` zu [43].

Schluss:
- Stimmt die Meldung, stützt Apple ARM64-Wine als Weg zum Ausprobieren, und Direct3D 12 kann auf ARM64 bei D3DMetal
  bleiben. Bestätigt ist das erst, wenn beta 4 hier gelesen wurde (Entscheidung 2 in 10.7).
- Nightforges Import würde beta 4 heute ablehnen: ein Framework mehr, zwei Ordner mehr, unbekannte Version. Das ist aus
  dem Code gelesen, nicht ausprobiert.
- Die Lizenz ist bis beta 3 unverändert. `CrossArchitecture.framework` kommt in dem gelesenen Text nicht vor; nach
  seinem Wortlaut dürfte es nicht einzeln weitergegeben werden **[Vermutung]**. Ob beta 4 einen neuen Text hat, ist
  offen. Betas gibt Nightforge ohnehin nicht weiter, sie kommen nur über den Import des Nutzers.
- D3DMetal braucht einen Anschluss in Wine. Laut cuvee hat CrossOvers Vorschau ihn im arm64-Wine noch nicht;
  MetalSharp hat ihn für den eigenen Bau ergänzt (AGPL, daraus wird nichts übernommen). Dass mach9s Loader D3DMetal
  laden kann, hat niemand gezeigt.

**i) CrossOver 27, Mullion und die übrigen**

- CodeWeavers: Die Quellseite bietet nur 26.3.0, die Änderungsliste endet bei 26.3.0 (21.7.), der neueste Blogeintrag
  ist vom 24.11. CrossOver 27 ist nicht erschienen [32]. Die Artikel bleiben gesperrt (403). Sekundärquellen nennen
  „Anfang 2027“ und widersprechen sich im Übrigen [44].
- Mullion 0.5.1 (13.12.), LGPL 2.1 oder neuer: Direct3D 10 bis 12 auf Metal, mit ARM64-Wine über ARM64X, Direct3D 12
  nur für 64 Bit [39]. Die eigene Messung des Projekts vom Oktober: Wukong mit 28 Bildern pro Sekunde gegen 34 mit
  D3DMetal 4.0 beta 3 (`docs/recherche/engines-stand-2026-12.md`).
- MetalSharp-Wine 17.0 (19.12.): eigene Teile unter AGPL 3.0, drei Grafikwege, ARM64-App ab macOS 27 [40]. Hadron hat
  seit dem 27.11. keinen Release [41].

Schluss: Für Direct3D 12 auf ARM64 gibt es drei Kandidaten: D3DMetal (falls bestätigt), Mullion und vkd3d-proton.
Keiner ist von uns auf ARM64 gemessen.

### 10.3 Die Wege im Vergleich

| | A: fertigen Loader einbetten | B: selbst bauen | C: warten |
|---|---|---|---|
| Was es ist | mach9s Paket unverändert als Baustein mit `arch: arm64` | Wine 12, ein FEX-Fork und DXMT 0.81 selbst bauen, mit eigenem Konto signieren und notarisieren | Bei x86_64 bleiben, bis CrossOver 27 erscheint, Apple die Berechtigung öffnet oder ein Dritter mehr liefert |
| Welche Spiele | Laut Projekt Windows-Steam, Direct3D 9 bis 11, Direct3D 12 nur 64 Bit; genannt sind Left 4 Dead und der Rockstar-Launcher [33]. Aus Nightforges Testkorb ist keines damit gelaufen | Dieselben Teile, also im Grundsatz dieselben Spiele **[Vermutung]**; dazu Nightforges eigene Korrekturen (Gamepad, `ntdll`, DXMT-Patches), soweit sie für arm64 neu gebaut sind | Bis macOS 27 alle wie heute. Ab macOS 28 kein Windows-Spiel, bis A oder B nachgeholt ist |
| Direct3D 12 | vkd3d-proton auf mach9s gepatchtem KosmicKrisp, ab 0.9.0 wahlweise Mullion. D3DMetal ist ungeklärt: Dateien im Baum brechen das Siegel | Freie Wahl zwischen D3DMetal für arm64 (falls bestätigt, über den Import des Nutzers), Mullion und vkd3d-proton. Jede Wahl ist eigene Bauarbeit | Kein Aufwand, kein Weg |
| Lizenz | Eigene Teile zlib; Wine, DXMT, vkd3d-proton und GStreamer LGPL; FEX und Mesa MIT. Texte und Quellenliste liegen bei [34]. Nightforge gibt `share/licenses` mit und nennt die Quellen. Braucht das Ja zu LGPL-Teilen aus fremdem Bau | Dieselben Lizenzen aus eigenem Bau: Quelltext-Angebot wie heute bei `winecx` und `graphics`. Mullion wäre LGPL. Aus MetalSharp (AGPL) wird nichts übernommen | Keine neue Pflicht |
| Aufwand (Schätzung) | Klein bis mittel: Baustein, zweiter Prefix, Regeln im Format von mach9, Ersatz für alles, was heute über `DYLD_INSERT_LIBRARIES` kommt. Zwei bis vier Sitzungen bis zum ersten Spiel | Groß: Konto, Zertifikat, Profil, Signieren und Notarisieren in CI, Bauketten für Wine, FEX, DXMT und Mesa als arm64. mach9s Skripte (zlib) sind die Vorlage. Sechs bis zehn Wochen neben dem Übrigen | Jetzt keiner. Später derselbe wie bei A oder B, in kürzerer Zeit |
| Risiko | Ein Autor, ein Zertifikat: Endet das Projekt oder verliert der Loader die Notarisierung, steht die Engine. Enge Regeln (kein `DYLD_*`, Name „Mach9“). Leistung ungemessen | Bauketten und Signatur müssen bis zur Beta stehen. Apple kann die Berechtigung ändern. Leistung ungemessen | macOS 28 erscheint, und Nightforge startet dort kein Windows-Spiel |
| Abhängigkeit | mach9 (Releases, Zertifikat, Regelformat), dahinter Wine, FEX und Mesa | Apple (Konto, Berechtigung), Upstream-Wine, ein FEX-Fork für macOS | CodeWeavers' Termin und Apples Entscheidungen |
| Preis | Nichts | 99 US-Dollar im Jahr [30]. Die Signatur der App ändert sich, macOS fragt die Rechte einmal neu ab | Nichts |

**Empfehlung: A jetzt, B als Ziel, C nicht.**

- **A jetzt**, weil erst eine Messung und ein laufendes Spiel sagen, ob FEX für Nightforges Spiele reicht. Das gibt es
  mit mach9 ohne Konto und ohne Bauketten. Die Engine bleibt hinter einem verborgenen Testschalter und in einem zweiten
  Prefix; an der x86_64-Engine ändert sich nichts.
- **B als Ziel**, aus vier Gründen. Erstens brauchen Nightforges Eingriffe in Wines Prozesse (Dock, Netzwerk-Reihenfolge,
  Gamepad, `ntdll`-Korrektur) einen Loader, der sie zulässt; in mach9s versiegeltem Baum geht keiner davon ohne
  Mitarbeit des Autors. Zweitens kommen Wine und DXMT seit dem 26.11. und dem 8.12. aus Upstream, ein eigener Bau hängt
  also nicht mehr an einem Einzelprojekt. Drittens braucht D3DMetal für arm64, falls es sich bestätigt, ein Wine, in
  das Nightforge den Anschluss selbst legen kann. Viertens löst die Notarisierung nebenbei Gatekeeper für Nightforge.
- **Nicht jetzt B**, weil noch keine Zahl sagt, dass sich der Bau lohnt, und A sie ohne Kosten liefert. Der eigene Bau
  braucht nach meiner Schätzung rund zwei Monate bis zur Beta im Juni; die Entscheidung muss deshalb bis März fallen.
- **Nicht C**, weil Warten den Preis nicht senkt: Das bezahlte Konto braucht jeder eigene Loader, auch einer aus
  CrossOvers Quellen, und für kostenlose Konten gibt es kein Zeichen [30][31].

### 10.4 Plan

Der Plan aus 9.4 bleibt, mit drei Änderungen:

1. **M0 ist neu gefasst (10.5) und kann sofort beginnen.** In 9.4 hieß M0 „Zahlen und Weg“ und hing an den
   Entscheidungen des Nutzers. Jetzt hat M0 eine Hälfte im Code, die keine Entscheidung braucht, und eine Hälfte
   Messung, die der Nutzer startet.
2. **M4 (April 2027) misst drei Wege für Direct3D 12** statt eines: D3DMetal für arm64 (falls bestätigt), Mullion,
   vkd3d-proton. Vorher wird nichts davon festgelegt.
3. **Die Entscheidung über das eigene Konto fällt spätestens in M3 (März 2027)**, mit den Zahlen aus M0 und M1.

| Wann | Was |
|---|---|
| Dezember 2026 bis Januar 2027 | M0: Engine als Wert im Code, FEX-Messung, Toolkit 4.0 beta 4 lesen (10.5) |
| Januar bis Februar 2027 | M1: erstes Spiel mit mach9 0.8.x hinter dem Testschalter, zweiter Prefix |
| Februar bis Mai 2027 | M2 bis M5 wie in 9.4, mit den Änderungen oben |
| Juni 2027 | M6: Beta von macOS 28 |

### 10.5 M0: Die Engine wird ein Wert

**Ziel.** Nach M0 sagt genau eine Stelle im Code, welchen Prozessor die Engine hat, wie ihre Ordner heißen, ob sie
Rosetta braucht und welche Umgebungsschlüssel nur zu Rosetta gehören. Für die eine Engine, die es gibt, ändert sich
nichts: dieselben Pfade, dieselbe Umgebung, dieselben Argumente. Eine zweite Beschreibung (arm64) gibt es nur in Tests.

**Grundlage.** Die Arbeitslinie, Commit c007163b vom 23.12. (Zweig `claude/ein-aus-04`). Alle Zahlen unten sind von
dort, gezählt in `Sources/Nightforge` ohne `Strings.swift`. M0 gehört auf die Arbeitslinie, nicht auf `main`: Dort
fehlen `GameBundle.swift` und die neueren Teile von `D3DMetalSupply.swift`. `Strings.swift`, die Menüs und
`WayCheck.swift` fasst M0 nicht an.

**Inventar der festen x86-Annahmen**

| Annahme | Wo | In M0? |
|---|---|---|
| Ordnernamen `x86_64-unix`, `x86_64-windows`, `i386-windows` | `WineFolders.swift` (drei Konstanten), benutzt an 22 Stellen: `Engine.swift` 17, `GameBundle.swift` 4, `HUDSwitch.swift` 1. Dazu als Text in `D3DMetalSupply.swift` | ja, Schritt 1 |
| Ein Baustein passt nur als x86_64 oder universal | `Components.swift`, `fitsThisNightforge` (2 Stellen). In `components/manifest.json` trägt kein Eintrag `arch` | ja, Schritt 2 |
| Rosetta wird immer gebraucht | `RosettaSupport.` an 48 Stellen in 14 Dateien (`LibraryModel` 24, `Engine` 8, `Setup` 4, `Launcher` 2). `Engine.isRosettaInstalled` ruft `arch -x86_64 /usr/bin/true` | ja, Schritt 3 |
| Schlüssel, die nur Rosetta kennt | `ROSETTA_ADVERTISE_AVX`: 8 Stellen in 4 Dateien (`Engine` 5). `CX_APPLEGPTK_LIBD3DSHARED_PATH` und `rosettaLibrary`: 11 Stellen in 5 Dateien (`GameEnvironment` 5, `Engine` 3) | ja, Schritt 4 |
| Bericht „x86_64 under Rosetta“ | `GameTestReport.swift` (`underRosetta`, `runsOn`), gelesen an 14 Stellen in 5 Dateien | ja, Schritt 5 |
| Ein Prefix für alle Spiele | `Engine.prefix`: 20 Stellen in 13 Dateien | nein, erst M1 |
| Eigener Loader „Nightforge Game.app“ | `Engine.installGameBundle`, `loader(for:)`, `GameBundle.swift`: 10 Stellen in 3 Dateien | nein, erst mit der Engine |
| Bibliothek in Wines Prozessen | `DYLD_INSERT_LIBRARIES`: 8 Stellen in 4 Dateien (`DockHider` 5) | nein, erst mit der Engine |
| Aufbau des Toolkits | `D3DMetalSupply.swift`: erlaubte Namen, Versionen `3.0` und `4.0b3` | nein, erst nach der Prüfung von beta 4 |
| Profilfelder `avx`, `needsRosettaLibrary`, `d3dmetal4` | `Profiles.swift` und Leser (`needsRosettaLibrary`: 6 Stellen in 3 Dateien) | nein, bleiben; in M1 bekommen sie eine Aussage je Engine |
| Kennungen `winecx`, `wine`, `engineFolders` | 11 Stellen in 3 Dateien | nein, bleiben; M1 fügt eine hinzu |
| Helfer am Mac | `build.sh`: `hide-steam-dock.dylib` und `nightforge-sandbox` mit `-arch x86_64`, `nightforge-helper` arm64, der Vulkan-Layer universal | nein, siehe unten |
| Windows-Helfer | `build.sh`: `x86_64-w64-mingw32-gcc` für `steamwebhelper.exe`, `unity-play.exe`, `pad-answer.exe`, `way-check.exe` | nein: x86_64-Programme laufen auch unter FEX |
| `wrapper/d3dmetal-registers.c` | `#if defined(__x86_64__)`, korrigiert das Register gs unter Rosetta | nein: dem Wesen nach x86 |
| Bauketten der Bausteine | `scripts/build-kosmickrisp.sh`, `build-enginefix.sh`, `build-dxmt-local.sh`, `build-winebus-local.sh`; Workflows `graphics.yml`, `gamepad.yml`, `enginefix.yml`, `kosmickrisp.yml` | nein: arm64-Ketten gehören zu Weg B |

**M0-A: fünf Schritte ohne Verhaltensänderung, jeder ein eigener Commit**

1. **Die Engine als Wert.** Eine neue Datei, etwa `Sources/Nightforge/EngineLayout.swift`, beschreibt die Engine.
   `WineFolders` leitet auf diese Beschreibung weiter, die drei Namen und die 22 Stellen bleiben. `D3DMetalSupply`
   nimmt seine Ordnernamen von dort. Als Skizze:

   ```swift
   struct EngineLayout: Equatable {
       enum Processor: String { case x86_64, arm64 }
       let processor: Processor
       let unixFolder: String        // "x86_64-unix" oder "aarch64-unix"
       let windowsFolder: String     // "x86_64-windows" oder "aarch64-windows"
       let windows32Folder: String   // "i386-windows"
       let runsOn: String            // "x86_64 under Rosetta" oder "arm64 with FEX"
       var needsRosetta: Bool { processor == .x86_64 }
       static let winecx = EngineLayout(processor: .x86_64, unixFolder: "x86_64-unix",
                                        windowsFolder: "x86_64-windows", windows32Folder: "i386-windows",
                                        runsOn: "x86_64 under Rosetta")
   }
   ```
2. **`fitsThisNightforge` als reine Funktion.** Sie bekommt die Menge der Prozessoren, die dieser Mac und diese
   Nightforge-Fassung ausführen können, statt der festen Liste. Heute ist die Menge x86_64, das Ergebnis also gleich:
   Bausteine mit `arch: arm64` bleiben ausgefiltert. Das Manifest ändert sich nicht.
3. **Die Rosetta-Frage hängt an der Engine.** Eine Funktion wie `RosettaSupport.isNeeded(for:)` steht vor den
   Abfragen in den 14 Dateien. Für `winecx` ist sie immer wahr. Einrichtung, Hinweise und Startprüfung bleiben damit,
   wie sie sind.
4. **Rosettas Schlüssel an einer Stelle.** Eine Funktion gibt für eine Beschreibung die Umgebung zurück, die nur
   Rosetta betrifft (`ROSETTA_ADVERTISE_AVX`, `CX_APPLEGPTK_LIBD3DSHARED_PATH`). Für arm64 ist sie leer. Die
   Aufräumliste in `CleanEnvironment` nennt die Konstanten, nicht mehr die Texte.
5. **`runsOn` kommt aus der Beschreibung**, nicht mehr aus einer Konstante in `GameTestReport.swift`.

**Bewusst nicht in M0**

- **Ein zweiter Prefix.** Er verschiebt Spielstände und Steams Anmeldung und gehört zu M1.
- **Der Loader und `DYLD_INSERT_LIBRARIES`.** Beides hängt daran, welcher Loader es wird (10.3).
- **`hide-steam-dock.dylib` universal bauen.** Das ändert eine Datei, die in jedem Wine-Prozess steckt. Am 23.11. hat
  eine Änderung an ihr Wine gebrochen, obwohl die Tests grün waren. Ohne einen Loader, der die Bibliothek annimmt, bringt
  es nichts.
- **Die Annahme von Toolkit 4.0 beta 4.** Erst lesen (M0-B), dann entscheiden.
- **Ein arm64-Baustein im Manifest** und alle Bauketten.

**M0-B: zwei Messwerkzeuge, kein Produktcode**

1. **FEX-Lauf.** `tests/arm64/fex-proto.sh` und die vier Quellen unter `tests/arm64/proto/` vom Zweig
   `claude/vibrant-meninsky-0f7097` auf die Arbeitslinie holen und für mach9 0.8.1 anpassen: feste Version mit
   Prüfsumme (sha256 `8919bf14…3a25`, 114 815 804 Bytes), neue Pfade (`wine/bin/wine`, der Baum unter
   `wine.app/Contents/SharedSupport/wine`), Abbruch auf einem macOS vor 27. Den Lauf startet der Nutzer, weil eine
   Sitzung kein geladenes Programm ausführt. Das Ergebnis füllt die offene FEX-Spalte der Tabelle in 9.3.
2. **Toolkit lesen.** Ein Skript, etwa `tests/arm64/gptk-check.sh`, liest ein eingehängtes Abbild der
   Evaluierungsumgebung: `lipo -archs` für `D3DMetal.framework` und `CrossArchitecture.framework`, die Ordner unter
   `wine/`, den Unterzeichner, die Prüfsumme der Lizenz gegen `D3DMetalSupply.licenseSHA256`. Es startet nichts. Das
   Abbild hängt der Nutzer ein, weil dabei Apples Lizenz zu bestätigen ist.

**Abnahme: wie man misst, ob es geklappt hat**

| Maß | Wie | Erwartung |
|---|---|---|
| Verhalten unverändert | Vor dem ersten Commit eine Vergleichsdatei erzeugen: für feste Beispielspiele (je eines für DXMT, D3DMetal, DXVK und 32 Bit, je eines von Steam, Epic und GOG) Umgebung, Argumente und Pfade des Starts als Text, ohne etwas zu starten. Nach jedem Schritt neu erzeugen | bytegleich |
| Ein Ort je Annahme | `tests/test_no_new_x86_only.py` erweitern: Die Texte `x86_64-unix`, `x86_64-windows`, `i386-windows`, `ROSETTA_ADVERTISE_AVX`, `CX_APPLEGPTK_LIBD3DSHARED_PATH` und `-x86_64` stehen in `Sources/Nightforge` je in genau einer Datei | heute 3, 3, 2, 4, 4 und 1 Dateien; danach je eine, Kommentare ausgenommen |
| Fremder Aufbau lesbar | Neuer Test mit einem Baum aus leeren Dateien, benannt wie mach9 0.8.1 und DXMT 0.81 (Namen in 10.2 d und f), und einer Beschreibung für arm64 | alle Pfade lösen sich auf, kein x86-Name im Ergebnis; nichts geladen, nichts gestartet |
| Tests | `scripts/run-tests.sh -P 2` | grün; die bestehenden Wächter (`test_wine_folders.py`, `test_component_arch.py`, `test_rosetta_notice.py`, `test_helper_architectures.py`, `EngineLayoutTest`, `GameBundleTest`) laufen unverändert |
| Start am Mac | Nach dem Einspielen je ein Spiel mit DXMT, D3DMetal und DXVK über Steam starten (Regel vom 23.11.) | startet wie vorher, Startzeit wie bei der letzten Messung |
| Messung | FEX-Spalte in 9.3 und die Zeile zu beta 4 in Abschnitt 8 | beide ohne „offen“ |

**Umfang.** Meine Schätzung: M0-A eine Sitzung auf einem eigenen Zweig von der Arbeitslinie, M0-B eine halbe. M0-A
berührt `Engine.swift` in den Schritten 1, 3 und 4 an wenigen Zeilen; wer gleichzeitig dort arbeitet, sollte es wissen.

### 10.6 Risiken, gegenüber 9.6

1. **Ein Autor, ein Zertifikat** bleibt. Das Profil läuft bis 2044, ein Ablauf ist also kein Thema; ein Ende des
   Projekts oder ein Widerruf wären es.
2. **Apple ändert die Regeln** bleibt. Neu ist, dass Apple nach den Meldungen selbst Teile für ARM64-Wine ausliefert.
   Das spricht gegen ein Verbot, ist aber eine Beta und nicht dokumentiert **[Vermutung]**.
3. **Leistung unbekannt** bleibt. Mit CrossArchitecture gäbe es neben FEX einen zweiten Übersetzer; gemessen ist keiner.
4. **Direct3D 12:** drei Kandidaten statt eines, keiner auf ARM64 gemessen.
5. **Zwei Engines bis Herbst 2027** bleibt.
6. **macOS-Untergrenze:** jetzt 27 für Upstream-Wine und für mach9. Wer macOS 26 fährt, bleibt bei der x86_64-Engine.
7. **Der Termin:** sechs Monate bis zur Beta, M0 ist nicht begonnen. In der Rangliste vom 7.12.
   (`docs/recherche/engines-stand-2026-12.md`) steht ARM64 M0 an fünfter Stelle.
8. **Neu: Nightforges Korrekturen stecken in einer x86-Bibliothek.** Was `hide-steam-dock.dylib` heute in Wines
   Prozessen tut, braucht auf ARM64 einen neuen Ort. Mit Weg A gibt es dafür keinen.
9. **Neu: Der Toolkit-Import lehnt beta 4 ab** (10.2 h). Wer sie lädt, bekommt heute eine Absage statt D3DMetal 4.

### 10.7 Entscheidungen für den Nutzer

Jede mit Empfehlung und Preis. Sie ersetzen die Liste in 9.7.

1. **Den FEX-Lauf starten?** Empfehlung: ja, sobald das Skript für mach9 0.8.1 angepasst ist (M0-B). Preis: fünf bis
   zehn Minuten bei ruhigem Mac, 115 MB Download, rund 1 GB auf der Platte. Er muss vom Nutzer kommen.
2. **Das Toolkit 4.0 beta 4 bei Apple laden?** Empfehlung: ja. Es entscheidet, ob Direct3D 12 auf ARM64 bei D3DMetal
   bleiben kann. Preis: eine Anmeldung bei Apple mit dem vorhandenen Konto, gut 100 MB (beta 3 hatte 105 MB), und das
   innere Abbild einmal selbst öffnen, weil dabei Apples Lizenz zu bestätigen ist. Auf dem Mac liegt bisher beta 3.
3. **M0 jetzt freigeben?** Empfehlung: ja, M0-A als eigene Sitzung neben dem Laufenden. Preis: eine Sitzung, ein
   Einspielen mit Startprüfung, und Berührung mit `Engine.swift`, an dem auch andere arbeiten.
4. **Fremder Loader, eigener Loader oder warten?** Empfehlung: mach9 für die Tests (M1), eigener Loader als Ziel.
   Preis von mach9: kein Geld, dafür die Abhängigkeit aus 10.3 und der Prozessname „Mach9“. Preis des eigenen Loaders:
   siehe Punkt 5. Preis des Wartens: im Herbst 2027 womöglich kein Weg.
5. **Apple Developer Program, und wann?** Empfehlung: spätestens im März 2027 entscheiden; früher, wenn M1 ein Spiel
   zum Laufen bringt. Preis: 99 US-Dollar im Jahr (den Preis in Euro habe ich nicht nachgesehen), sechs bis zehn Wochen
   Bauarbeit nach meiner Schätzung, und die Signatur der App ändert sich, sodass macOS die Rechte einmal neu abfragt.
6. **Dürfen LGPL-Teile aus mach9s Bau in einen Baustein?** Empfehlung: ja, für die verborgene Test-Engine. Preis: die
   Pflichten der LGPL, also `share/licenses` unverändert mitgeben und die Quellen nennen. Beides liegt dem Paket bei.
7. **Kontakt zu mach9s Autor?** Empfehlung: ja, nach der ersten Messung. Zu klären: ein wählbarer Prozessname, ein Weg
   für Nightforges Dock- und Gamepad-Korrekturen, Regeln ohne Rust. Preis: ein Schritt nach außen im Namen des
   Projekts.
8. **Welcher Weg für Direct3D 12?** Empfehlung: jetzt nicht festlegen, in M4 messen, und die Spiele benennen, die ab
   macOS 28 keinen Weg haben. Preis: Einzelne Direct3D-12-Spiele können „nur bis macOS 27“ heißen.
9. **Ab welchem macOS die ARM64-Engine?** Vor macOS 27 geht es nicht mehr: Upstream-Wine und mach9 verlangen es.
   Empfehlung: auf macOS 27 als Wahl im Testbuild, ab macOS 28 von selbst. Preis: Wer von macOS 26 direkt auf 28 geht,
   wechselt die Engine ohne Probezeit.
10. **Testvolumen für die Beta im Juni 2027?** Empfehlung: ein eigenes APFS-Volumen auf dem Entwicklungs-Mac, sonst
    gibt es vor dem Release keinen Test. Preis: Plattenplatz für ein zweites System und die Spiele des Testkorbs; die
    Firmware des Macs wird beim Installieren der Beta mit aktualisiert **[Vermutung]**.
11. **DLSS-Wege, die dem Spiel eine NVIDIA-Karte zeigen?** Empfehlung: auch auf ARM64 ausgeschlossen lassen, wie heute.
    Preis: mach9s und Mullions DLSS-Brücke bleiben ungenutzt.
12. **Was sagen wir den Spielern?** Empfehlung wie bisher: nichts versprechen, ab M5 sagen, was läuft. Preis: keiner.

Nächster Schritt: die Entscheidungen 1 bis 3.

### 10.8 Was diese Sitzung nicht prüfen konnte

- Apples Entwicklerforum (Threads [14] und [15]): Bot-Prüfung, nicht umgangen.
- Die Artikel von CodeWeavers: 403. Die Quellseite, die Änderungsliste und das Blog-Verzeichnis waren lesbar.
- Das Toolkit 4.0 beta 4: nicht auf diesem Mac. Bei beta 3 wurde das innere Abbild nicht geöffnet.
- FEX gegen Rosetta: nicht gemessen, kein Programm gestartet.
- Apples Preis in Euro und Apples eigene Preisangabe: nicht gefunden; die 99 US-Dollar stehen im Wine-Wiki [30].
- GitHub wurde ohne Anmeldung gelesen. Sterne und Zahlen offener Issues sind vom 23.12.
- Kein Spiel wurde gestartet. Alle Aussagen über Spiele stammen von den genannten Projekten oder aus früheren eigenen
  Messungen.

## Quellen

Gelesen am 8.11.2026, sofern nicht anders vermerkt.

1. Apple Developer News, „Upcoming changes to Rosetta support for Intel-based macOS apps“, 1.9.2026:
   https://developer.apple.com/news/?id=w5ngl9k2
2. Apple, „About the Rosetta translation environment“:
   https://developer.apple.com/documentation/apple-silicon/about-the-rosetta-translation-environment
3. Apple Support 102527, 21.9.2026: https://support.apple.com/en-us/102527
4. macOS 27 Release Notes (am 8.11. nur als Auszug gelesen, am 21.11. ganz):
   https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes.
   Der Entitlement-Pfad unter `developer.apple.com/tutorials/data/documentation/bundleresources/entitlements/` ergab 404.
5. wine-devel, „Wine on ARM64 macOS“ (Brendan Shanks, CodeWeavers, 7.8.2026, Antworten bis 7.11.2026):
   https://list.winehq.org/hyperkitty/list/wine-devel@list.winehq.org/thread/CKG5CEN2BE5VRXZ7O7NX4YUSBH3247WH/
6. CrossOver-Vorschau. Die Blogartikel von CodeWeavers antworten mit 403, ihre Aussagen stammen aus Suchauszügen und
   Sekundärquellen, die sich beim Zieltermin widersprechen:
   https://www.codeweavers.com/blog/mjohnson/2026/7/31/crossover-preview-the-right-to-bear-arm64-on-mac,
   https://borncity.com/news/crossover-fuer-mac-arm64-version-ohne-rosetta-2-verfuegbar/,
   https://www.ithinkdiff.com/crossover-preview-native-arm64-support-rosetta-2/,
   https://appleinsider.com/articles/26/06/11/crossover-a-windows-to-mac-gaming-tool-goes-apple-silicon-only
7. MetalSharp-Wine, README: https://github.com/metalsharp/MetalSharp-Wine
8. MetalSharp-Wine, `docs/STATUS.md` (23.10.2026) und `docs/PERFORMANCE.md` (22.10.2026, M4):
   https://github.com/metalsharp/MetalSharp-Wine/tree/main/docs
9. Cities-Skylines-2-Portierung: Issue #16 und `docs/plans/arm64-migration.md`:
   https://github.com/macgameport/cities-skylines-2-macos/issues/16.
   Das dort genannte `lixsldotnet/neutron` ergab 404.
10. DXMT, README, `docs/DEVELOPMENT.md`, Releases: https://github.com/3Shain/dxmt
11. Wine auf ARM64 unter Linux mit FEX (GamingOnLinux, 6.11.2025):
    https://www.gamingonlinux.com/2025/11/codeweavers-launch-a-new-crossover-preview-adding-linux-arm64-support
12. FEX, Issue #5222 (ARM64EC/WoW64-Bau für Wine): https://github.com/FEX-Emu/FEX/issues/5222

Nicht lesbar: die Blogartikel von CodeWeavers (403), Phoronix (403). Die Notiz `hermes/queue-035/rosetta28.md` diente nur als
Wegweiser.

Gelesen am 21.11.2026:

13. Apples SDK auf diesem Mac (`MacOSX27.2.sdk`): `usr/include/os/arch/arm64.h`, `usr/include/spawn.h`.
14. Apple Developer Forums, Thread 830692 (Juni 2026, Antwort eines Apple-Ingenieurs):
    https://developer.apple.com/forums/thread/830692
15. Apple Developer Forums, Thread 845976 (September und Oktober 2026, Antworten von Apples Entwickler-Support) und
    Thread 852591 (Oktober 2026): https://developer.apple.com/forums/thread/845976,
    https://developer.apple.com/forums/thread/852591
16. Wine, Merge-Request 12716 „Add support for ARM64 on macOS“ (Brendan Shanks, 18.11.2026), Beschreibung und Commits:
    https://gitlab.winehq.org/wine/wine/-/merge_requests/12716
17. Wine-Wiki, „ARM64 Provisioning Profiles“:
    https://gitlab.winehq.org/wine/wine/-/wikis/MacOS-Building/ARM64-Provisioning-Profiles
18. CodeWeavers, Quellseite und Blog-Verzeichnis: https://www.codeweavers.com/crossover/source,
    https://www.codeweavers.com/blog. Die Artikel vom 11.6. („What's in and what's out for CrossOver 27“) und vom 31.7.
    blieben gesperrt; ein Umweg über ein Webarchiv wurde nicht genommen.
19. mach9 (Lizenz der eigenen Teile: zlib): README, `docs/internals.md`, `docs/maintenance.md`, `docs/building.md`,
    `bin/bundle-wine.sh`, Release 0.4.0 vom 17.11.2026: https://github.com/athei/mach9
20. FEX (MIT), Releases und Issues 5222 und 6141: https://github.com/FEX-Emu/FEX
21. DXMT (LGPL 2.1 oder neuer): `LICENSE`, `docs/DEVELOPMENT.md`, `build-arm64ec.txt`, Commits vom November 2026:
    https://github.com/3Shain/dxmt
22. MetalSharp-Wine (eigene Teile AGPL 3.0), README und Release 8.0 vom 18.11.2026:
    https://github.com/metalsharp/MetalSharp-Wine
23. mach9s Zweige: https://github.com/athei/wine (Wine mit CrossOvers Patches, LGPL), https://github.com/athei/FEX (MIT),
    https://github.com/athei/dxmt, https://github.com/athei/vkd3d-proton (LGPL 2.1), https://github.com/athei/mesa,
    https://github.com/athei/mtld3d (zlib).
24. Apple, Game Porting Toolkit (nur über die Suche gelesen): https://developer.apple.com/games/game-porting-toolkit/

Geladen am 21.11.2026 und nicht Teil des Repositorys: `wine-v0.4.0-macos-arm64.tar.xz` aus [19] nach `build/arm64`
(Lizenzen siehe 9.2). Geprüft, nicht gestartet, nichts daraus eingebaut.

Gelesen am 23.12.2026:

25. Apple, erneut gelesen: [1], [2], [3] und [4]; dazu die macOS 27.3 Release Notes
    (https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes) und die Xcode 27.3
    Release Notes (https://developer.apple.com/documentation/xcode-release-notes/xcode-27_3-release-notes). Eine Seite
    für macOS 28 und eine für die Berechtigung `com.apple.developer.cross-architecture-support` ergaben 404.
26. Apple, Game Porting Toolkit, Seite und Repository: https://developer.apple.com/games/game-porting-toolkit/,
    https://github.com/apple/game-porting-toolkit
27. Game Porting Toolkit 4.0 beta 3, vom Nutzer am 8.12.2026 bei Apple geladen (sha256 `32ce2065…b87b`). Gelesen sind
    das äußere Abbild und der Lizenztext des inneren Abbilds; das innere Abbild selbst wurde nicht geöffnet.
28. Meldungen zum Toolkit 4.0 beta 4: https://github.com/l7aromeo/cuvee/issues/236 (12.12.),
    https://github.com/frankea/Whisky/pull/459 (13.12.), https://github.com/metalsharp/MetalSharp-Wine/pull/255
    (13.12.), https://github.com/metalsharp/MetalSharp-Wine/pull/282 (15.12.), dazu `docs/PROVENANCE.md`,
    `docs/STATUS.md` und `docs/FEATURES.md` von MetalSharp-Wine.
29. Wine: Merge-Request 12716 (gemergt am 26.11.2026) mit seinen Commits, `ANNOUNCE.md` von Wine 11.23, die Tags bis
    wine-12.0-rc3, die Merge-Requests 12733, 12747, 12928 und 13041:
    https://gitlab.winehq.org/wine/wine/-/merge_requests/12716,
    https://gitlab.winehq.org/wine/wine/-/merge_requests/13041,
    https://gitlab.winehq.org/wine/wine/-/merge_requests/12928
30. Wine-Wiki, „ARM64 Provisioning Profiles“, erneut gelesen (wie [17]).
31. NixOS Discourse, „X86_64-darwin removal and Wine“, Beiträge vom 29.11. und 1.12.2026:
    https://discourse.nixos.org/t/x86-64-darwin-removal-and-wine/77532
32. CodeWeavers, Quellseite, Änderungsliste und Blog-Verzeichnis: https://www.codeweavers.com/crossover/source,
    https://www.codeweavers.com/crossover/changelog, https://www.codeweavers.com/blog. Die Artikel aus [18] antworten
    weiter mit 403.
33. mach9: Releases 0.5.0 bis 0.9.0-rc.1, README, `docs/app.md`, `docs/building.md`, `docs/compatdb.md`,
    `docs/internals.md`, `docs/maintenance.md`, `bin/bundle-wine.sh`, `sources.txt` zu 0.8.1:
    https://github.com/athei/mach9, https://mach9.app/compatdb_core/
34. mach9 0.8.1, Laufzeitpaket `wine-v0.8.1-macos-arm64.tar.xz` (114 815 804 Bytes, sha256 `8919bf14…3a25`) aus [33].
35. DXMT 0.81 vom 8.12.2026: Release-Notiz, `LICENSE`, Paket `dxmt-v0.81.tar.gz` (35 092 578 Bytes, sha256
    `476e59ec…cbe3`): https://github.com/3Shain/dxmt/releases
36. FEX: Releases FEX-2612 (4.12.2026) und FEX-2612.1 (11.12.2026), README: https://github.com/FEX-Emu/FEX/releases
37. vkd3d-proton 3.2 vom 4.12.2026: https://github.com/HansKristian-Work/vkd3d-proton/releases
38. Mesa: `docs/features.txt` (Zweig main), Merge-Requests 44928 und 46529, Tags bis mesa-26.3.3:
    https://gitlab.freedesktop.org/mesa/mesa/-/raw/main/docs/features.txt,
    https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44928,
    https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/46529
39. Mullion (LGPL 2.1 oder neuer), README und Releases 0.5 und 0.5.1: https://github.com/dttdrv/mullion
40. MetalSharp-Wine (eigene Teile AGPL 3.0), README, `docs/` und Release 17.0 vom 19.12.2026:
    https://github.com/metalsharp/MetalSharp-Wine
41. Hadron und mtld3d, Releases: https://github.com/Broyojo/hadron, https://github.com/athei/mtld3d
42. Apple Developer Program, Programmseite (nannte beim Abruf keinen Preis): https://developer.apple.com/programs/
43. Nightforge selbst, Arbeitslinie c007163b vom 23.12.2026: `Sources/Nightforge` (darunter `WineFolders.swift`,
    `Components.swift`, `RosettaSupport.swift`, `Engine.swift`, `D3DMetalSupply.swift`, `GameBundle.swift`,
    `GameTestReport.swift`), `build.sh`, `wrapper/`, `components/manifest.json`, `tests/`, dazu
    `docs/recherche/engines-stand-2026-12.md` und `docs/ENTSCHEIDUNG-DXMT-LGPL.md`.
44. Websuche vom 23.12.2026 zu CrossOver 27 und zur Berechtigung für kostenlose Konten. Nur Suchauszüge und
    Sekundärquellen, darunter https://borncity.com/news/crossover-27-codeweavers-streicht-intel-support-komplett/

Geladen am 23.12.2026 und nicht Teil des Repositorys: die Pakete aus [34] und [35]. Entpackt und gelesen, nicht
gestartet, nichts daraus eingebaut. Das Abbild aus [27] wurde nur gelesen und wieder ausgehängt.
