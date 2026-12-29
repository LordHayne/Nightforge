# Selbsttest der Grafikwege, ohne Spiel

Auftrag Thomas, 23.12.2026: Fehler in der Technik sollen gefunden sein, bevor ein Spiel abstürzt, und er will davon nichts merken.
Anlass war REANIMAL: Nach einem Signal hielten macOS' Sperren unter D3DMetal nicht mehr. Kein Test ohne Spiel hätte das gezeigt.

Nightforge startet dafür kein Spiel. Ein eigenes kleines Windows-Programm (`wrapper/way-check.c`) nimmt die Grafikwege in die Hand,
gesteuert von `Sources/Nightforge/WayCheck.swift`.

## 1. Was es prüft

| Schritt | Frage | Findet |
|---|---|---|
| `start` | Kommt ein Gerät zustande? | fehlende oder unpassende DLLs, einen Treiber, der nicht lädt |
| `picture` | Stimmt das Bild? Ein Verlauf, 64 × 64, nur im Speicher gezeichnet, zurückgelesen und verglichen | falsche Farben, leeres Bild, kaputte Shader-Übersetzung |
| `shaders` | Stimmt dasselbe Bild auch über die Teile, auf die Spiele bauen? Sechs Szenen: Textur, Rechen-Shader (gemeinsamer Speicher, Atomics), Instanzen, Tiefe, Mischen, Geometrie-Shader | einen Teil, den ein neues macOS oder eine neue Engine falsch zeichnet |
| `locks` | Halten macOS' Sperren, während ein zweiter Faden den zeichnenden immer wieder anhält? Eine Sekunde lang, dabei entstehen neue Shader | den Fehler aus REANIMAL und Wukong |

Je Weg ein eigener Lauf: DXMT und DXVK mit DirectX 11, D3DMetal mit DirectX 12. Bei DXVK entfällt der Geometrie-Shader, MoltenVK hat
keinen. Eine Zeile je Schritt (`ok locks`, `no shaders depth wrong …`, `no locks crash 0xc000001d`, `no locks hang`), zuletzt `done`. Kein Fenster, kein Ton. Ein Absturz endet im Programm selbst, ohne Wines Fehlerfenster und ohne
Absturzbericht. Hängt es, beendet es sich spätestens nach 16 s, danach beendet Nightforge es von außen.

## 2. Wann es läuft

- Nur wenn Steam für Windows gerade hochgekommen ist, danach 30 s Ruhe, kein Spiel läuft oder startet und kein Umzug.
- Nur wenn sich etwas geändert hat: macOS (Build), Wine, D3DMetal, Nightforges Bibliothek, die DLLs der Wege, das Prüfprogramm.
- Mit niedriger Priorität. „Spielen“ beendet es sofort, es versucht es im nächsten ruhigen Moment noch einmal. Das gilt ab dem Augenblick,
  in dem es nach Ruhe sieht: Bis zum 23.12. ging ein „Spielen“ kurz vor dem ersten Lauf verloren, und die Prüfung lief neben dem Spielstart.
- Ohne Antwort (abgebrochen, kein Shader-Übersetzer) höchstens dreimal je Stand.
- Ausschalten: `defaults write io.github.lordhayne.nightforge wayCheckOff -bool true`.

D3DMetal bekommt dieselbe Abhilfe wie ein Spiel ohne Anti-Cheat, die Erlaubnis dafür liegt in einem eigenen Ordner
(`way-check/home`). DXVK bekommt eine Kopie des Programms mit seinen DLLs daneben (`way-check/dxvk`). Die Freigabe eines Spiels, das gerade startet, bleibt unberührt.

## 3. Was ein Fehler ändert

Ein Weg gilt erst nach zwei Fehlschlägen hintereinander als kaputt. Dann steht er bei Spielen, die auf diesem Mac **noch nie**
gestartet sind, hinter den anderen eigenen Wegen (`LaunchHealth.startWays`, `avoid`). Er bleibt auf der Leiter.

Unverändert bleiben: ein Weg, den das Spiel hier bewiesen hat, ein Profil mit Weg, die eigene Wahl des Spielers, „Am kompatibelsten“ und
jedes Spiel mit Anti-Cheat. Scheitern alle Wege, liegt der Fehler woanders, dann ändert sich nichts. Das Ergebnis steht in `wine.log`
(„Way check without a game: …“) und bleibt auf dem Mac.

## 4. Gemessen am 23.12.2026 (M5 Pro, winecx 4.7.3, D3DMetal 3.0)

| Lauf | Ergebnis |
|---|---|
| D3DMetal ohne die Abhilfe | 9 von 9 Läufen abgestürzt, 0,02 bis 0,11 s nach Beginn des Schritts `locks`; früher am Tag stand ein Lauf nur still |
| D3DMetal mit Abhilfe | 5 von 5 in Ordnung |
| DXMT | 4 von 4 in Ordnung |
| Dauer neben laufendem Steam | 1,3 s je Weg, im allerersten Lauf bis 4,1 s |
| Last | höchstens 1,5 s Rechenzeit, 85 MB Speicher je Lauf |
| Sichtbar | nichts: 1.530 Blicke in 46 s, kein Fenster und kein Symbol im Dock von ihm |
| Alle Schritte, alle drei Wege | in Ordnung, 17:27 neben laufendem Steam |

Bisher von Hand gestartet, neben Steam im echten Prefix. Der Lauf aus Nightforge heraus ist noch nicht gezeigt.

## 5. Fund: Tessellation (23.12.2026)

Eine siebte Szene zeichnet das Bild über Hull- und Domain-Shader. Sie scheitert auf beiden Hauptwegen:

| Weg | Ergebnis |
|---|---|
| DXMT 0.80 | zeichnet nichts (0 von 4.096 Bildpunkten), kein Fehler im Protokoll |
| D3DMetal 3.0 | stürzt ab, `0xc0000005` in Apples `libdxilconv.dylib`, mit DirectX 11 und 12 |
| DXVK 1.10.3 | zeichnet richtig |

An der Szene liegt es nicht, DXVK ist die Gegenprobe. Ebenso ohne Ergebnis: Dreieck statt Viereck, Faktor 1 statt 5, andere Teilung,
Ecken aus einem Vertex-Buffer, Microsofts Shader-Übersetzer statt Wines. Welche Spiele es trifft, ist nicht belegt.

**DXMT 0.81 (8.12.2026) behebt es.** Gemessen am 23.12. um 18:31 in einer getrennten Kopie von winecx 4.7.3, beide Fassungen auf diesem
Mac gebaut (`scripts/build-dxmt-local.sh`, Xcode 27.3):

| Fassung | Tessellation | Alle übrigen Schritte |
|---|---|---|
| 0.80, ausgeliefert (0.80-17) | zeichnet nichts | 2 von 2 in Ordnung |
| 0.80, hier gebaut | 2 von 2 zeichnen nichts | in Ordnung |
| 0.81, hier gebaut | 2 von 2 richtig | 3 von 3 in Ordnung |

Nicht geprüft: ein Spiel auf 0.81, Tempo, 32-Bit-Spiele, der Bau auf GitHub (kein Mac frei).

**Nachtrag 27.12.:** Auf D3DMetal 3.0 liegt es am Format der Shader. Mit Shader Model 6 (DXIL, Microsofts Übersetzer) zeichnet dieselbe Art Szene richtig, in allen drei Teilungsarten. Der Absturz trifft nur
Hull-Shader im alten Format (DXBC), das `libdxilconv` erst umwandelt.

Die Szene läuft deshalb nicht mit, sonst fielen beide Wege immer durch. Von Hand: `way-check.exe dx11 0 tessellation`.

## 6. Grenzen

- Es findet nur, wonach es sucht. Fehler in einem Spiel selbst (Dead Island 2 auf D3DMetal) sieht es nicht. Das zweite Netz, ein anderer
  Weg nach einem Absturz, bleibt.
- Wer Windows-Spiele nur über Epic oder GOG spielt und Steam nie startet, bekommt noch keine Prüfung (0.4.1, Abschnitt 8).
- Hat ein Spiel nur einen eigenen Weg, bleibt der vorn, auch wenn die Prüfung ihn kaputt findet: Ein Weg aus einem Bericht führt nie.
- Ein Weg, den ein Spiel schon bewiesen hat, bleibt auch nach einem macOS-Update vorn, selbst wenn die Prüfung ihn jetzt kaputt findet.
  Offen, ob die Prüfung dann mehr gelten soll.

## 7. Das Programm im Release

`way-check.exe` wird wie die anderen Windows-Helfer auf GitHub gebaut (`.github/workflows/way-check.yml`) und kommt mit ihrer SHA-256 über
einen Bot-PR (`bot/way-check`) ins Repo. Fehlt sie oder passt die Summe nicht, bricht ein Release-Bau ab (`build.sh` mit
`NIGHTFORGE_RELEASE=1`), und `scripts/release-check.sh` meldet es schon vorher. Ein Testbau geht ohne sie weiter und sagt es. Vor dem Release
also: Zweig auf `main`, den Bot-PR ansehen und mergen, dann erst der Tag.

## 8. Später

- 0.4.1, gebaut auf `claude/selbsttest-041-04`, unter Wine noch nicht gelaufen: Prüfung ohne Steam in einer eigenen Wine-Sitzung, Ton als
  stiller Lauf. Beschrieben ist dort auch, was Shader Model 6 braucht.
- D3DMetal auch mit DirectX 11.
- Jeder Fehler der Technik, den ein Spiel zeigt, wird ein weiterer Schritt.
