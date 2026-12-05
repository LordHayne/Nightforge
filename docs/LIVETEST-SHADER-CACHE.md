# Shader-Caches je Engine (0.4, Zweig claude/shader-cache-04)

Stand 30.11.2026. Ziel: Ein zweiter Start desselben Spiels mit derselben Engine kompiliert keine Shader mehr.
`<C>` ist `getconf DARWIN_USER_CACHE_DIR` (/var/folders/…/C). Dieser Ordner übersteht einen Neustart: d3dm vom 21.11. war nach dem Neustart vom 22.11. noch da.

| Engine | Cache-Ort | Wer löscht oder entwertet ihn | Fix |
|---|---|---|---|
| D3DMetal 3.0 / 4.x | `<C>/d3dm/<exe>/shaders.cache` (Metal-Cache liegt darin) | D3DMetal selbst, wenn `version.bin` nicht passt: bei jedem Fassungswechsel und bei jedem macOS-Update, denn `version.bin` enthält „air64-apple-macosx27.2.1“. Nightforge nur über „Shader löschen“ und die Komplett-Entfernung. | 279bc470: `d3dm` wird ein Link auf `nightforge-d3dm/<Fassung>`. Ein macOS-Update baut neu; das lässt sich nicht verhindern. |
| DXMT | Übersetzungen: `~/Library/Caches/Nightforge/dxmt/shaders_<Metal>.db` (DXMT_SHADER_CACHE_PATH). Metal-Code: `<C>/dxmt/<exe>/com.apple.metal` | `limitTranslations` leert die Datei über 4 GB (heute 15 MB). „Shader löschen“. Die Komplett-Entfernung hat `<C>/dxmt` bisher **nicht** erreicht. | Komplett-Entfernung nimmt `<C>/dxmt` mit. Der Kommentar „macOS leert den Ordner bei jedem Neustart“ war falsch und ist korrigiert. |
| DXVK-macOS 1.10.3 (DX10/11) + MoltenVK | Statecache `<exe>.dxvk-cache` im **Arbeitsordner** des Programms, weil kein DXVK_STATE_CACHE_PATH gesetzt war. MoltenVK speichert nichts; Metal cached unter der Bundle-ID des Loaders (`<C>/io.github.lordhayne.nightforge.game/com.apple.metal`). | Ein anderer Arbeitsordner (Start über Launcher oder Unterordner) heißt eine neue, leere Datei. Ein Ordner ohne Schreibrecht heißt gar keine Datei. „Shader löschen“ erreichte die Datei nie. Game Mode an/aus wechselt den Metal-Ordner. | `DXVK_STATE_CACHE_PATH=Z:/…/Library/Caches/Nightforge/dxvk` für Steam und Direktstarts. steamConfigVersion 13 sorgt für einen einmaligen Steam-Neustart. „Shader löschen“ erreicht den Ordner. |
| DXVK 3.1.1 (DX9 auf KosmicKrisp) | DXVK selbst hat keinen Statecache mehr (ab 2.7). Mesa: MESA_SHADER_CACHE_DIR = `~/Library/Caches/Nightforge/mesa` | KosmicKrisp 44989e5a legt **keinen** Disk-Cache an, also wird bei jedem Start NIR→MSL neu übersetzt. Nur Metals Quell-Cache greift. | Kein Code-Fix hier. Mesa muss mit `scripts/kosmickrisp/proposed/0003` neu gebaut werden (eigener Auftrag). Auf diesem Mac ist KosmicKrisp nicht installiert. |
| WineD3D (OpenGL) | Kein eigener Cache. Apples OpenGL-auf-Metal cached unter der Bundle-ID des Loaders. | Game Mode an/aus wechselt den Ordner. | Keiner nötig. |
| D7VK, vkd3d | Werden in Nightforge nicht verwendet: nicht in der Komponentenliste, nicht im Code. | – | – |

**Gefunden, was „Shader neu“ vortäuschte:** Der Vorhang-Hinweis „Erster Start mit dieser Grafikfassung: Shader werden vorbereitet“ hing an **allen** Bauteilen der Art „graphics“. Dazu gehören auch `gamepad` (winebus) und `enginefix` (ntdll, Audio), obwohl beide keine Shader bauen. Jedes Controller- oder Engine-Fix-Update ließ den Hinweis deshalb beim nächsten Start **jedes** Spiels erscheinen. Ein DXVK-Update tat dasselbe bei DXMT-Spielen. Jetzt zählen je Engine nur noch ihre eigenen Bauteile, bei D3DMetal zusätzlich die Fassung in der Engine. Ein früher gespeicherter Schlüssel zählt weiter, deshalb bringt dieses Update den Hinweis nicht von selbst.

**5.12.:** Auch die Wine-Engine zählt für DXMT, DXVK und D3DMetal nicht mehr, weil keiner ihrer Cache-Orte von ihr abhängt (WineD3D: weiterhin). Bei D3DMetal kommt außerdem kein Hinweis, wenn unter `nightforge-d3dm/<Fassung>/<exe>` für eines der Spielprogramme schon Shader liegen. Nach einem macOS-Update baut D3DMetal neu, ohne dass der Hinweis kommt (wie bisher).

**Bleibt außerhalb von Nightforge:**
- Ein macOS-Update entwertet die Metal- und D3DMetal-Caches.
- UE-Spiele verwerfen ihren PSO-Cache, wenn sich die gemeldete GPU oder der Treiber ändert. Das passiert nur bei einem Engine- oder Fassungswechsel oder bei D3DM_VENDOR_ID aus einem Profil.
- Ein Spiel-Update baut selbst neu.

## Live-Test (Coordinator mit Thomas)

Vorher: Den Stand einspielen. Der erste Spielstart danach startet Steam einmal neu (steamConfigVersion 13). Im Terminal:

```sh
C=$(getconf DARWIN_USER_CACHE_DIR)
ls -l "$C/d3dm"                                   # soll ein Link sein: d3dm -> nightforge-d3dm/3.0
```

**Spiel 1, D3DMetal: Black Myth: Wukong** (oder ein anderes DX12-Spiel)
1. Vor dem Start:
   ```sh
   W="$C/nightforge-d3dm/3.0/b1-Win64-Shipping.exe/shaders.cache/MTLGPUFamilyApple10_0"
   stat -f "%Sm %z %N" "$W"/version.bin "$W"/stage_cache.bin
   ```
2. Starten, bis ins Menü und kurz ins Spiel, dann beenden. Den `stat`-Befehl wiederholen. `version.bin` hat dasselbe Datum (nicht neu geschrieben), `stage_cache.bin` ist höchstens etwas gewachsen und nicht von vorn begonnen.
3. Ein zweites Mal starten. Erwartet: **kein** Hinweis „Shader werden vorbereitet“ im Vorhang, ein flüssiger Einstieg, gleiche Werte bei `stat`.
4. `grep -c "Clearing shader cache\|version file contents mismatch" ~/Library/Application\ Support/Nightforge/Logs/wine.log` soll gegenüber vorher nicht steigen.

**Spiel 2, DXMT: Frostpunk** (oder Oxygen Train)
1. Vor dem Start:
   ```sh
   ls -l ~/Library/Caches/Nightforge/dxmt/shaders_*.db; du -sh "$C/dxmt/Frostpunk.exe"
   ```
2. Zweimal starten. Beim zweiten Start **kein** Hinweis. Die `.db` und `$C/dxmt/Frostpunk.exe` wachsen beim zweiten Start kaum.

**Optional, DXVK (DX10/11 mit Grafik „DXVK“):** Nach dem ersten Start liegt `~/Library/Caches/Nightforge/dxvk/<exe>.dxvk-cache` dort. Nach dem zweiten ist die Datei kaum gewachsen, und im Spielordner entsteht keine neue `.dxvk-cache`.

Falls bei Spiel 1 trotzdem neu gebaut wird: `ls -la "$C/nightforge-d3dm"` zeigen und notieren, ob seit dem letzten Start ein macOS-Update kam (`sw_vers`).

**Hinweis ohne Eintrag, D3DMetal:** Vor einem Start eines schon gespielten D3DMetal-Spiels dessen Eintrag löschen (`defaults delete io.github.lordhayne.nightforge shaders.<Spiel>`), dann starten: kein Hinweis, weil der Cache da ist.
