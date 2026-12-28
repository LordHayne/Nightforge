# Start direkt in den Konsolenmodus (0.4, B5)

Stand 29.11.2026, Zweig `claude/konsolenstart-04` auf 0.3.6. Ziel (`ROADMAP-0.4.md`): Mac an, Controller an, und
Nightforge ist da, ohne Schreibtisch dazwischen. Der Code steht, der Test mit echtem Ab- und Anmelden steht aus.

## 1. Was schon da war

- **Der Schalter** „Beim Anmelden öffnen“ unter Einstellungen › Allgemein (seit 0.3.3, `LoginItem.swift`,
  `SMAppService.mainApp`). Aus, bis der Spieler ihn setzt. Verlangt macOS eine Bestätigung, steht darunter
  „In den Systemeinstellungen bestätigen …“. „Nightforge vollständig entfernen“ nimmt den Eintrag mit.
- **Vollbild im Konsolenmodus bei jedem Start** (`GameDisplay.place`, `ConsoleMode.wantsFullScreen`): War der Modus
  zuletzt an (`console.modeOn`), füllt Nightforge den Bildschirm, egal wie es gestartet wurde. Der sofort stehende
  Fokusrahmen läuft ebenfalls ab dem Programmstart (`LibraryModel.watchConsoleFocus`).
- **Das Dock** hält Nightforges Vollbild fern, solange Nightforge vorne ist. macOS' Dock-Einstellung setzt
  `DockAutoHide` beim ersten Spielstart, wie nach dem Einschalten von Hand.

## 2. Was dazukommt

Offen war nur, ob Nightforge nach der Anmeldung **vorne** ist. macOS darf ein Anmeldeobjekt hinter anderes legen,
andere Anmeldeobjekte öffnen sich danach, und seit macOS 14 kann sich eine hintere App die Front nicht einfach nehmen.
Liegt Nightforge hinten, sind Dock und Menüleiste zu sehen und das Pad erreicht es nicht.

| Start | Konsolenmodus zuletzt | Was passiert |
|---|---|---|
| als Anmeldeobjekt | an | Vollbild; nach 1, 3, 8 und 15 s Blick, ob Nightforge vorne ist, sonst holt es sich nach vorn |
| als Anmeldeobjekt | aus | Start wie jeder andere |
| von Hand (Finder, Dock, `open`, Neustart von Nightforge) | an | Vollbild wie bisher, keine Wache |
| von Hand | aus | wie bisher |

- Die Wache endet sofort, wenn ein Spiel startet oder läuft, oder wenn der Spieler seit dem Start geklickt oder ⌘
  gedrückt hat. Dann ist das, was vorne ist, seine Wahl. Nach 15 s ist Schluss.
- **Der Controller spielt keine Rolle.** Bei der Anmeldung ist er meist noch aus. Kommt er später, gilt das Heutige;
  die Anfrage „Konsolenmodus?“ kommt nur, wenn der Modus aus ist und noch nie gefragt wurde.
- `wine.log`: „Opened at login, console mode on: full screen, and to the front“ bzw. „… console mode off: a start as any
  other“, danach je Anlauf „Login start: …“ und am Ende, ob Nightforge vorne ist.
- Code: `LoginStart.swift` (Regel als reine Funktion, Mac hinter einer Schnittstelle), `App.swift`
  (`applicationDidFinishLaunching`).

## 3. Woran der Anmeldestart erkannt wird

macOS schickt jeder App beim Start das Open-Application-Event (`aevt`/`oapp`). Beim Start als Anmeldeobjekt steht in
`keyAEPropData` der Wert `keyAELaunchedAsLogInItem` (`lgit`).

**Belegt:**

1. **loginwindow baut das Event so** (hier nachgelesen, macOS 27.2.1, 26B131, `otool -tvV` auf `loginwindow`, nur
   gelesen): `LoginItemsLauncher` geht die Anmeldeobjekt-Listen durch (verwaltet, global, Benutzer), und
   `OpenItemAtURL` erzeugt `aevt`/`oapp`, setzt `prdt` = `lgit` (Typ `type`) und startet die App mit
   `LSOpenApplication`. Dieselbe Routine kennt die Startflags „Hide“ und „DontSwitch“: Eine App kann hinten aufgehen.
2. **Fremder Test mit Ab- und Anmelden auf macOS 27** ([sancrisoft/echo #257](https://github.com/sancrisoft/echo/pull/257),
   21.10.2026, mit einer Probe-App): Nur der Start durch loginwindow trägt `lgit`, auch der Start einer App, die beim
   Abmelden noch lief. Finder, Spotlight, Apps und `open` schicken das Event ohne. Lesbar ist es nur während
   `applicationDidFinishLaunching`, davor noch nicht und einen Durchlauf später nicht mehr.
3. **Zweiter fremder Test mit `SMAppService.mainApp`** ([mh-mobile/RoamRun #270](https://github.com/mh-mobile/RoamRun/pull/270),
   25.11.2026, von Hand ab- und angemeldet, macOS-Version nicht genannt): Der Start trug `lgit`.
4. **Die Test-Events** lassen sich so lesen: AppKit liefert für den Typ `type` und für `enum` denselben Wert
   (`tests/LoginStartTest`).

**Nicht belegt:** Mit Nightforge selbst ist noch kein Anmeldestart gemessen; dafür muss der Eintrag wirklich
registriert und der Benutzer ab- und angemeldet werden. Dass der Eintrag von `SMAppService.mainApp` in der Liste
steht, die loginwindow durchgeht, folgt aus Test 3, nicht aus eigenem Mitlesen.

**Wenn die Erkennung ausfällt,** öffnet sich Nightforge trotzdem im Vollbild, denn das hängt nur am Konsolenmodus.
Es fehlen dann die Wache über die Front und die Zeilen im Log. Ein Ersatz über die Zeit („Start kurz nach der
Anmeldung“) ist nicht gebaut: Er träfe auch den, der gleich nach der Anmeldung selbst auf Nightforge klickt, und die
Grenze wäre geraten.

## 4. Standort und Signatur

- **Signatur:** Apples Header (`SMAppService.h`, SDK 26.5): „Apps that use SMAppService APIs must be code signed.“
  `register` meldet sonst `kSMErrorInvalidSignature`. Notarisierung verlangt der Header nur für LaunchDaemons.
- **Standort:** Für `mainApp` nennt der Header keinen. Die Empfehlung `/Applications` steht dort bei den LaunchDaemons.
- **Auf diesem Mac** (nur gelesen): `~/Applications/Nightforge.app` 0.3.6, signiert mit „Nightforge Code Signing“
  (selbst ausgestellt, ohne Team-ID), feste Anforderung aus Kennung und Zertifikat, nicht notarisiert (`spctl` lehnt
  ab). In `/Applications` liegt keine Kopie.
- **Offen:** Ob macOS die Anmeldung mit dieser Signatur annimmt, aus `~/Applications` oder `/Applications`, zeigt erst
  das Einschalten. In den vorhandenen Logs dieses Macs steht noch kein Versuch. Scheitert es, bleibt der Schalter aus, und
  `wine.log` hat „Start at login: couldn't turn it on: …“.
- **Vermutung, im Live-Test zu prüfen:** Weil die Anforderung über Updates gleich bleibt, sollte der Eintrag ein
  Update überstehen. Nach einem Verschieben der App den Schalter aus- und wieder einschalten; nur eine Kopie von
  Nightforge behalten.

## 5. Kein Test registriert etwas

`LoginItem.service` ist der eine Weg zu `SMAppService.mainApp`. Ein Programm, das nicht Nightforge.app ist, bekommt
`NoLoginService`: nichts registriert, nichts zu registrieren. `tests/test_tests_reach_no_session.py` hält fest, dass
sonst keine Stelle und keine Testreihe `SMAppService.mainApp` anfasst.

## 6. Die Anfrage „Konsolenmodus“ (Variante A gewählt am 25.12., gebaut wird sie nach dem Live-Test aus Abschnitt 8)

Die Roadmap legt die Mitteilung, die macOS zum neuen Anmeldeobjekt zeigt, in diese Anfrage. Heute fragt sie nur nach
dem Konsolenmodus; das Anmelden steht allein in den Einstellungen. **Thomas wählt.** Wer „Nicht jetzt“ wählt, bekommt
bei der ersten Frage weder Konsolenmodus noch Anmeldeobjekt. Ist das Anmeldeobjekt schon an, entfällt in A und B
das Angebot.

**Vorher**

| | Deutsch | Englisch |
|---|---|---|
| Titel | Konsolenmodus? | Console mode? |
| Text | Nightforge füllt den Bildschirm und hält das Dock auch beim Spielen fern. | Nightforge fills the screen and keeps the Dock away while you play, too. |
| Knöpfe | Nicht jetzt · **Konsolenmodus** (vorgewählt) | Not Now · **Console Mode** |

**Nachher A: ein dritter Knopf** (Empfehlung: eine Frage, ein Druck, kein neues Bedienelement)

| | Deutsch | Englisch |
|---|---|---|
| Titel | Konsolenmodus? | Console mode? |
| Text | Nightforge füllt den Bildschirm und hält das Dock auch beim Spielen fern. Es kann sich auch beim Anmelden so öffnen, macOS zeigt dazu eine Mitteilung. | Nightforge fills the screen and keeps the Dock away while you play, too. It can also open that way when you log in; macOS shows a notification about it. |
| Knöpfe | Nicht jetzt · **Konsolenmodus** (vorgewählt) · Auch beim Anmelden | Not Now · **Console Mode** · Also at Login |

„Auch beim Anmelden“ schaltet beides ein. Vorgewählt bleibt „Konsolenmodus“: Ein schneller Druck auf Ⓐ macht kein
Anmeldeobjekt.

**Nachher B: eine zweite Frage** nach „Konsolenmodus“

| | Deutsch | Englisch |
|---|---|---|
| Erste Frage | wie heute | as today |
| Titel | Beim Anmelden öffnen? | Open when you log in? |
| Text | Nightforge ist dann nach der Anmeldung im Konsolenmodus da. macOS zeigt dazu eine Mitteilung. | Nightforge is then there in console mode after you log in. macOS shows a notification about it. |
| Knöpfe | **Nicht jetzt** (vorgewählt) · Beim Anmelden öffnen | **Not Now** · Open at Login |

**Nachher C: nur ein Hinweis** in der Anfrage, geschaltet wird weiter in den Einstellungen

| | Deutsch | Englisch |
|---|---|---|
| Text | Nightforge füllt den Bildschirm und hält das Dock auch beim Spielen fern. Beim Anmelden öffnet es sich, wenn du das unter Einstellungen › Allgemein einschaltest. | Nightforge fills the screen and keeps the Dock away while you play, too. It opens when you log in if you turn that on in Settings › General. |
| Knöpfe | wie heute | as today |

**Dazu, wenn gewünscht, die Zeile in den Einstellungen**

| | Deutsch | Englisch |
|---|---|---|
| Vorher | Nightforge ist da, sobald der Mac da ist. macOS weist einmal darauf hin. | Nightforge is there as soon as the Mac is. macOS tells you once that it's set. |
| Nachher | Nightforge öffnet sich nach der Anmeldung, im Konsolenmodus, wenn er zuletzt an war. macOS weist einmal darauf hin. | Nightforge opens after you log in, in console mode if that was on last. macOS tells you once that it's set. |

## 7. Grenzen

- Die Anmeldung selbst (Passwort, Touch ID, mit FileVault immer) bleibt bei macOS.
- Bis Nightforge sein Fenster hat, ist der Schreibtisch zu sehen. Wie lange, zeigt der Live-Test.
- Ob macOS die Bitte um die Front in diesem Moment erfüllt, ist nicht belegt. Das Log sagt es am Ende der Wache.
- Fenster, die nach 15 s kommen (etwa von Steams Start oder späten Anmeldeobjekten), holt die Wache nicht mehr weg.
- macOS' eigene Fragen nach der Anmeldung gehen nicht mit dem Pad.

## 8. Live-Test (Thomas)

Mit eingespieltem Stand dieses Zweigs. Die Zeilen stehen in `~/Library/Application Support/Nightforge/Logs/wine.log`.

1. Einstellungen › Allgemein › „Beim Anmelden öffnen“ einschalten. Bleibt der Schalter an, ohne „In den
   Systemeinstellungen bestätigen …“? Kommt die Mitteilung von macOS?
2. Konsolenmodus einschalten, Apfelmenü › Abmelden, **ohne** „Beim nächsten Anmelden alle Fenster wieder öffnen“,
   wieder anmelden. Erwartet: Nightforge im Vollbild vorne, kein Dock, keine Menüleiste; im Log „Opened at login,
   console mode on …“ und „Login start: Nightforge is in front“.
3. Controller erst jetzt einschalten: Die Bibliothek reagiert ohne Klick.
4. Dasselbe **mit** „Fenster wieder öffnen“, während Nightforge läuft: ein Start, dieselben Zeilen.
5. Mac neu starten (mit FileVault anmelden): wie 2.
6. Konsolenmodus aus, ab- und anmelden: Fenster wie gewohnt, im Log „… console mode off“.
7. Nightforge beenden und aus dem Dock öffnen: keine Zeile „Opened at login“.
8. Notieren: Wie lange war der Schreibtisch zu sehen? Kam nach 15 s noch ein Fenster davor?
9. Wenn nicht gewünscht, den Schalter am Ende wieder ausschalten.
