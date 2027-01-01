# Live-Liste für 0.4.1

Kurz und zusammengelegt. Block A läuft nachts ohne Thomas, Block B ist seine Runde.

## A. Nachttest (Koordinator, nach Heinzels Startsignal)

Voraussetzung: Testbau von `claude/release-041` eingespielt, Netzteil und Laufwerk „Games“ angeschlossen.

1. **Je ein Spiel über Steam, Epic und GOG starten:** Bild da, kein neuer Eintrag in `DiagnosticReports`.
   **Epic und GOG erst mit dem Fix für die Cloud-Spielstände** im eingespielten Testbau, und nur Spiele ohne Stand in der Cloud. Vorher nur Steam.
2. **Pause auf D3DMetal:** Wukong Benchmark, zehnmal 5 s anhalten und 10 s laufen lassen. Dasselbe auf DXMT mit My Time at Sandrock im Hauptmenü. Je Pause eine Zeile
   `Runs on after a pause` in `wine.log`, das Spiel lebt, die Bildrate ist wie vorher.
3. **Spiel mit Cheat-Schutz: nicht starten.** Dass es unter dem Overlay weiterläuft, prüfen nur die Testreihen.
4. **SOMA:** Das Spiel stürzt nach dem ersten Bild ab. Im Bericht des Spieletests steht „crash“, nicht „picture“.
5. **Erster Start:** ein Spiel mit leerem Shader-Cache. Der Satz auf dem Ladebildschirm kommt nach einer Minute im Protokoll.
6. **Shader aufräumen:** vorher `bash tests/ShaderTidyProbe/run.sh`, das zeigt nur an. Danach darf genau das fehlen, was dort stand.
7. **„My Mac Desktop“** ist nach dem ersten Start von Steam aus der Windows-Umgebung verschwunden, der Schreibtisch des Macs ist unverändert.
8. **Laufwerk mit Umlaut** (nur, wenn Thomas eines hat oder umbenennt, Speicherabbilder bietet Nightforge nicht an): „Überspiel“ anstecken, ein kleines Steam-Spiel darauf laden und starten.
   In Steams `libraryfolders.vdf` steht das Laufwerk, das Spiel startet und gilt als laufend. Mit echtem Steam noch nicht gesehen.

**Nacht zum 31.12. (Stand 5b2cbab9):** 2. bestanden, Wukong Benchmark und Palworld (statt Sandrock, dessen Stände in der Cloud liegen) je zehn von zehn. 1. mit Steam und Epic (Deliver Us Mars) gut, GOG nicht gelaufen. 4. wie erwartet. 5. Palworld startet
mit leerem Cache in 27 s, den Satz nach einer Minute gab es also nicht zu sehen. 7. bestanden. 6. zur Hälfte: Die Anzeige nennt nur 3,5 GB einer D3DMetal-Fassung, mit der nichts mehr startet, und knapp 50 MB von drei gelöschten Spielen. Ob danach genau das fehlt, zeigt sich frühestens einen Tag später. Gefunden und behoben: mehrere Pausen in einer Minute zählten als langsames Spiel, und das Protokoll begann unter einem laufenden Steam neu.

## B. Mit Thomas (etwa 20 Minuten)

1. **Pause mit dem Controller (5 min):** in einem laufenden Spiel das Menü zehnmal öffnen und schließen, auch zweimal schnell. Bild, Ton und Controller sind jedes Mal sofort wieder da.
2. **Konsolenmodus (3 min):** auf Startseite und Bibliothek durchblättern, auch schnell. Das Bild wechselt weich, über einem gespielten Spiel
   steht „Weiterspielen“. Danach Einstellungen, „Speicher“: „Leeren“ ist mit dem Controller zu erreichen (nicht drücken).
3. **Just Cause 4 in der Spielwelt (10 min):** einmal mit DXMT 0.80, einmal mit 0.81. Fehlen Flächen an Boden, Wasser oder Felsen? Davon hängt ab, ob 0.81 in 0.4.1 kommt.
4. **Versionstext lesen:** `docs/release-notes/v0.4.1.md`.

**1.1.2027:** 1 bis 3 bestanden. Zu 3: DXMT 0.81 kommt nicht mit, es blieb einmal beim Laden stehen. 4 liest Thomas mit dem letzten Bau.

**Noch einmal mit dem letzten Bau (10 Minuten, am Fernseher):**

1. **Cat Quest:** startet im Vollbild, und unten steht, dass es einmal deine Erlaubnis bei Epic braucht. L3 + R3 zeigt die Seite, und sie bleibt vorn. Danach kein Hinweis auf verschiedene Spielstände.
2. **Dishonored 2:** Der Fernseher bleibt auf 4K, im Spiel und danach.
3. **Nach dem Spielen:** nur die Zeile unten, kein „Wie lief es?“.
4. **Bibliothek:** von „Alle Spiele“ nach rechts direkt zu „Alle Stores“.

**Ergebnis, 1.1. um 16 Uhr:** 3 und 4 bestanden, Vollbild bei Cat Quest auch. Offen: Dishonored 2 ging im Spiel auf 1080p (es verlangt 120 Hz), und beim Zurück von der Seite flackerte es. Beides behoben. Dishonored 2 blieb danach im Spieletest auf 4K.
Die Zeile mit der Erlaubnis bei Epic war unsichtbar (0 × 0 Punkte), auch behoben. Nachgesehen um 17:08 mit `cba58d92`: Die Zeile ist am Fernseher zu lesen, und zwischen Browser und Spiel steht nur kurz der Vorhang. Von Thomas selbst noch nicht angesehen.

## C. Cloud-Spielstände mit den echten Stores (gut 30 Minuten, vor dem Release)

Nur mit je einem GOG- und einem Epic-Spiel, das **noch nie gespielt** wurde und für das in der Cloud nichts liegt. Nie mit einem Spiel, an dessen Stand etwas liegt.
Der Datenordner ist `~/Library/Application Support/Nightforge`. Zuerst `Backups/` ansehen.

1. **Zwei Runden mit Netz:** starten, einmal speichern, beenden, dann noch einmal. Danach steht jedes Mal, dass der Spielstand gesichert ist, und in `wine.log` keine Zeile „GOG's saves of …“ oder „Epic's saves of …“.
   Die Zeit vom Klick bis zum Spiel und vom Beenden bis „gesichert“ mitschreiben: Epic fragt jetzt vor jedem Start einmal mehr, GOG holt nach jeder Runde einmal zur Kontrolle.
2. **Erster Start ohne Netz (GOG):** Spiel entfernen, den Spielstandordner (`folder` in `GOG/cloud.json`) umbenennen, nicht löschen. Neu laden, WLAN aus, neu anfangen, speichern, beenden. WLAN an, noch eine
   kurze Runde. Es heißt „Auf diesem Mac und bei GOG liegen verschiedene Spielstände. Beide bleiben, wie sie sind.“, in `Backups/` liegt der Stand dieses Macs.
3. **Die Cloud ist noch da:** Nightforge beenden, den Spielstandordner wieder umbenennen, mit Netz starten. Im Spiel ist der Stand aus Schritt 1.
4. **Nightforge ist beim Ende nicht da (Epic, 3 min):** Spiel starten, Nightforge beenden, weiterspielen, speichern, Spiel beenden. Nightforge öffnen und eine Minute warten: In `Epic/cloud.json` steht beim Spiel
   `open` auf `false`. Danach ein Start: kein Konflikt.

**Rot, sofort aufhören:** Der Stand aus Schritt 1 ist in Schritt 3 nicht da. Er liegt dann noch im umbenannten Ordner.

**1.1.2027: alle vier Schritte bestanden** (Cat Quest bei Epic, Dishonored 2 bei GOG). In Schritt 2 wurde das Spiel nicht neu geladen, der Ordner nur umbenannt.
