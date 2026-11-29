# Power-Menü, Proben (Roadmap B4, Teil 2), 29.11.2026

MacBook Pro M5 Pro, macOS 27.2.1 (26B131). Die Proben fragen nur ab. Sie senden kein Apple Event, starten den Mac nicht neu, schalten ihn nicht aus und legen ihn nicht schlafen. Die Home-Probe setzt `preferredSystemGestureState` nicht, deshalb kommt die Frage von macOS nicht.

`run.sh power` und `run.sh home [s]` bauen eine kleine Hintergrund-App (ad hoc signiert wie Nightforge: kein Hardened Runtime, keine Entitlements) und starten sie über `open`. So ist sie selbst der verantwortliche Prozess, und die Antwort ist die einer frischen App.

## 2. Neustart und Ausschalten über `loginwindow`: Erlaubnis nötig

`AEDeterminePermissionToAutomateTarget(…, askUserIfNeeded: false)` an `com.apple.loginwindow` ergibt `result-power.txt`:

| Ereignis | Ergebnis |
|---|---|
| `aevt/rest` Neustart, `aevt/shut` Ausschalten | −1744 `errAEEventWouldRequireUserConsent` |
| `aevt/slep` Ruhezustand | −1744 |
| `aevt/rrst`, `aevt/rsdn` (nur den Dialog von macOS zeigen) | −1744 |

- **macOS fragt einmal:** „Nightforge möchte ‚loginwindow' steuern“ (Automation, Datenschutz & Sicherheit). Das gilt auch für die harmlosen Dialog-Ereignisse. Es gibt keinen Weg ohne Erlaubnis.
- **Mit und ohne `NSAppleEventsUsageDescription` gleich (−1744).** Den Unterschied zeigt erst die echte Frage. Nightforge hat den Schlüssel heute nicht (Info.plist hat nur das Mikrofon). Er gehört vor dem Bau hinein, mit einem Satz, der den Zweck nennt.
- **Ohne Admin:** `shutdown`/`reboot` brauchen root, das bleibt draußen. System Events wäre derselbe TCC-Weg mit einer App mehr (lief hier nicht, −600).
- **Was offen bleibt:** Ein echter Durchlauf der Frage (Erlauben/Ablehnen) legt einen TCC-Eintrag an, das macht die Probe nicht. Das klärt ein Live-Test mit Thomas, der den Mac nicht neu startet: `askUserIfNeeded: true` nur für `rrst` beantworten lassen, danach mit `false` erneut abfragen (erwartet 0), kein Ereignis senden.

**Folge für den Bau:** Die Frage kommt als Fenster von macOS und lässt sich am Pad nicht beantworten. Deshalb nicht beim ersten Druck auf „Neu starten“ am Sofa fragen. Besser in den Einstellungen eine Zeile „Neu starten und Ausschalten im Power-Menü … Einrichten“ (wie die Home-Taste, `HomeButtonSetup`). Bis dahin zeigt das Blatt die beiden Einträge nicht. Abgelehnt: der Knopf öffnet Datenschutz › Automation. Vor dem Senden fragt Nightforge im Blatt nach (wie bei Beenden). Dann `aevt/rest` bzw. `aevt/shut` senden, nicht den Countdown-Dialog `rrst`, denn den kann man am Pad nicht bedienen. Lehnt eine App mit ungesichertem Dokument ab, bleibt der Mac an. Das muss das Blatt melden.

## 3. Ruhezustand: geht ohne Erlaubnis

- `PowerMenu.sleepMac` nutzt `pmset sleepnow` (K6). `/usr/bin/pmset` ist nicht setuid (`-rwxr-xr-x root wheel`) und ruft `IOPMSleepSystem`.
- Der Kernel (xnu `RootDomainUserClient::secureSleepSystemOptions`) erlaubt das dem **angemeldeten lokalen Nutzer oder** einem Admin (`kIOClientPrivilegeLocalUser || …Administrator`), ohne Entitlement. Nightforge läuft in der Sitzung des Nutzers, das reicht. Über SSH oder aus einem Hintergrunddienst ohne Konsole gäbe es `kIOReturnNotPrivileged`.
- Die Probe bekommt den Anschluss (`IORegisterForSystemPower`) und `IOPMSleepEnabled` = 1. Mehr lässt sich ohne Schlafen nicht belegen.
- **Kein Apple Event fürs Schlafen:** `aevt/slep` an loginwindow bräuchte die Erlaubnis (oben).
- **Was offen bleibt:** Assertions. Auf diesem Mac hält `caffeinate` für Claude (pid 1044) seit Tagen `PreventSystemSleep`. Ob ein expliziter Ruhezustand darüber hinweggeht, ist hier nicht geprüft. Bei Spielern ist das selten, das Blatt könnte nach 5 s nachsehen (`IOPMCopyAssertionsStatus`) und es dann sagen.

## 1. Langer Druck auf die Home-Taste: Probe steht, Ergebnis braucht Thomas am Pad

Am 29.11. um 10:05 war der Mac gesperrt (vorne `loginwindow`) und der DualSense aus. `home-probe.swift` hört, ohne etwas zu verändern:

- `buttonHome` kurz und lang, mit Haltedauer und der App vorne. Dazu jeder App-Wechsel (zeigt, ob das System eine App holt). Dazu A zum Vergleich: Hört eine Hintergrund-App das Pad überhaupt?
- Die Einstellung von macOS (`readControllerHomeButtonSystemAction` / `InAppAction` mit „customized“). Achtung: Wert 1 heißt „öffnet die *lesende* App“, aus Sicht der Probe also nie 1.

**Ablauf (5 min, Thomas):** `docs/probes/power-menu/run.sh home 300`, Pad einschalten, dann:
1. Nightforge vorne: kurz, dann 2 s halten.
2. Finder vorne: kurz, dann lang.
3. Ein Spiel vorne (Windows und Mac-Version): kurz, dann lang.
4. In den Systemeinstellungen den langen Druck auf „Nightforge öffnen“ bzw. „Aus“ stellen (nur mit Thomas' OK, die Probe tut es nicht) und 1–3 wiederholen.

Bis das geklärt ist, öffnet ⧉ das Blatt.
