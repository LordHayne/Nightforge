# My Time at Sandrock – Vorhersage vor dem ersten Start (Stand 20.12.2026)

Nur gelesen, nichts gestartet. Das Laufwerk „Games“ war nicht eingehängt: die Spieldateien selbst blieben ungelesen. Die Dateiliste
stammt aus dem Epic-Manifest (`~/Library/Application Support/Nightforge/Epic/legendary/manifests/674b…_Windows_V1.4.2.1_0220.manifest`),
also aus dem, was installiert wurde, nicht aus dem Laufwerk. Version, Programmkopf und `boot.config` stehen deshalb noch aus.

## Befund
- **Installiert:** nur bei Epic (App 674b8fb5…, Version V1.4.2.1_0220, 29,98 GB, Ordner `Epic Games/MyTimeAtSandrock` auf „Games“;
  `legendary/installed.json`, `Epic/sizes.json`). Steam unter Windows: nicht installiert (Manifeste: 228980, 2421750, 501470).
  Steam für Mac: kein Manifest, `libraryfolders.vdf` zeigt auf „Games“ (nicht eingehängt). GOG: nicht in `installed.json`.
  Die Steam-Nummer 1084600 kennt `GameInfo/known.json` als Zwilling des Epic-Spiels; `profiles/mac.json` hat keinen Eintrag.
- **Unity, Mono:** `UnityPlayer.dll`, `UnityCrashHandler64.exe`, `MonoBleedingEdge/`, `Sandrock_Data/Managed/Assembly-CSharp.dll`, kein
  `GameAssembly.dll`. **64 Bit:** `Sandrock_Data/Plugins/x86_64/`, `UnityCrashHandler64.exe`.
- **DirectX 11 erwartet:** kein `D3D12Core.dll`, kein eigenes DX12-Programm; Unity ohne Agility SDK zählt als Direct3D 11
  (`GameAnalysis.analyze`). Die Werte in `boot.config` (`gfx-…`) sind ungelesen.
- **Anti-Cheat: keiner** in der Dateiliste (kein EasyAntiCheat, BattlEye, nProtect …). `EOSSDK-Win64-Shipping.dll` ist Epics Dienst,
  `rail_api64.dll`, `bilisdk.dll`, `PCGameSDK.dll`, `Backtrace…`: SDKs, keine Schutzprogramme. `WayRules.locked` also nein.
- **Fremder Starter:** keiner (Epic liefert es selbst; `OtherLauncher` greift nur bei Epic-Spielen, die Epic nur verkauft).
- **Mac-Fassung:** keine bekannt; Manifest nur „Windows“. **Profil:** keiner (`profiles/profiles.json`: kein Treffer auf Sandrock/1084600).
- **Unsicher (aus dem Gedächtnis, nicht belegt):** Unity-Version, vermutlich 2019.4. Ob das Spiel Unitys Startfenster („Play!“) zeigt:
  im Manifest fehlt `Sandrock_Data/ScreenSelector.bmp`, also nicht. PCGamingWiki-Liste: keine DirectX-Angabe zum Spiel.

## Vorhersage
1. **Erster Weg: DXMT, ohne Startargument.** Kein Profil, keine Wegregel passt (`profiles/way-rules.json`: R1 Unreal, R2b „other“ mit
   DX11+12; Unity+DX11 hat keine), `fromFiles` nil, ein Bericht entscheidet nicht (R5 nur bei leeren Dateibefunden):
   `LaunchHealth.ways` → `Engine.defaultGraphics` = dxmt. Leiter: **dxmt → dxvk → d3dmetal** (D3DMetal nur, wenn bereit). Kein
   `-force-d3d11`, solange kein DX12 erkannt wird (`preferD3D11Arguments` leer). Voreinstellung „Automatisch“: `LaunchHealth.ladder`
   ordnet nur bei „Beste Verträglichkeit“ um (dann dxvk zuerst).
2. **Planzeile:** `Start plan for My Time at Sandrock: dxmt, dxvk, d3dmetal; now dxmt, …` mit Grund „the usual first way for DirectX 11 ·
   Unity“ oder, falls Sortenwissen zählt, „1 game of its sort (unity2019) runs on it on this Mac“ (GTFO, 2019.4, DXMT lief;
   `start-evidence.jsonl`). Von der Leiter bleibt der erste Weg stehen; die zwei hinteren ordnet das Sortenwissen.
3. **Kein „Play!“-Helfer, keine Frame-Limit-Sonderregel:** der Frame-Limit kommt aus `FramePacing.automaticLimit` (Bildwiederholrate,
   gelernt), MetalFX nach `MetalFXRule` (Automatisch: an bei Retina-Bildschirm, ohne Profil-Veto). Nichts davon ist spielspezifisch.
- **Gelerntes:** `launchHealth.epic.674b8fb5…` fehlt in den Einstellungen (`defaults read io.github.lordhayne.nightforge`), auch kein
  Eintrag in `start-evidence.jsonl`: Sandrock wurde nie gestartet. Abdeckung: `tests/StartGuessTest` führt Unity+DX11 mit
  OxyRail, GTFO, The Forest (`fixtures/games.json`); Sandrock selbst steht in keiner Fixture. `tests/StartGuessProbe/run.sh` braucht die
  echten Dateien (Programmköpfe): ohne das Laufwerk las es 0 Spiele; mit „Games“ eingehängt: `tests/StartGuessProbe/run.sh /Volumes/Games`.

## Beim ersten Start zu sehen
- **Vorhang:** eine Zeile zum Start, kein Fenster des Spiels vor dem Bild; bei „Versuch n von m“ ist der Wechsel auf DXVK gemeint.
- **`~/Library/Application Support/Nightforge/Logs/wine.log` (GameLog):** `Start plan for …` (siehe oben), danach die Zeile mit der
  Analyse (`DirectX 11 · Unity`), `Start phase: …`; bei Unity keine Zeile `Unity's window … pressed Play!`.
- **`start-evidence.jsonl`:** ein Eintrag `started` mit `kind` {engine unity, engineVersion, apis [d3d11], bits 64, antiCheat false,
  middleware …}, `recipe.graphics` dxmt; nach Bild `worked` mit `way: dxmt`, beim Ende `ended` mit `picture`/`reason`.

## Nach dem ersten Start vergleicht der Koordinator
- Planzeile: erster Weg `dxmt`, Leiter `dxmt, dxvk, d3dmetal`, Grund (usual / sort).
- `kind` im `started`-Eintrag: Unity-Version (2019.4 geraten), `apis ["d3d11"]`, `bits 64`, `antiCheat false`; abweichend (etwa `d3d12` oder
  ein Anti-Cheat) heißt: die Dateien auf dem Laufwerk sagen mehr als das Manifest.
- Ob DXMT trägt (`worked`/`ended`-Zeilen); falls ein Wechsel auf dxvk kommt, wohin und warum (`wine.log`), und ob der Erststart ohne Wechsel klappte
  (Erststart-Quote). Dann den Eintrag mit Vorhersage in `tests/StartGuessTest/fixtures/blind.json` nachtragen (H9 in `docs/LIVETEST-0.4.md`).

## Nachtrag 21.12.2026: Vorhersage gegen Wirklichkeit
- Die Planzeile stimmte mit der Vorhersage überein (`dxmt, dxvk, d3dmetal`, erster Weg dxmt, „the usual first way for DirectX 11 · Unity“).
  Die Wirklichkeit: dxmt und dxvk stürzten beide gleich ab (0xc0000005 auf Adresse 0 aus `GfxPluginNVIDIAReflex.dll`, aufgerufen aus
  `unityplayer.dll`), `d3dmetal` trug (58 Ø FPS, tiefste 10 s 49, Bild nach 77 s). Ein Fehlschlag, er steht so in `fixtures/blind.json`.
- Unity ist **2021.3**, nicht 2019.4; Zwischenware eos, steamworks, wwise; d3d11, 64 Bit, kein Anti-Cheat. Geladen wurde auch auf dem DXMT-Weg
  D3DMetals `nvapi64.dll`, das Reflex-Modul des Spiels springt dort auf 0.
- Folge: die Regel „nvidia-reflex“ greift bei diesem Sprung (nvapi64 und nvngx aus, derselbe Weg noch einmal), auf DXMT und DXVK, **nie auf D3DMetal**:
  dort bleibt das Rezept wie in dem Lauf, der trug. Am 21.12. um 14:42 belegt: Mit dem Mittel läuft Sandrock auf DXMT (Bild 7 s nach dem zweiten Start, fest 60 FPS), Einzelheiten in `docs/TODO.md`. Bild, Ton und Pad auf D3DMetal sind ungeprüft.
