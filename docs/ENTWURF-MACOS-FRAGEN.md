# macOS' Fragen vorab (0.4, B7)

Stand 29.11.2026, Zweig `claude/macos-fragen-04` auf 0.3.6. Ziel (`ROADMAP-0.4.md`): Keine Frage von macOS kommt mitten
ins Spielen. Beantworten lassen sie sich nur mit Maus oder Trackpad, das Pad reicht dafür nicht.

Gebaut ist, was in Abschnitt 3 steht. Live gesehen ist davon noch nichts.

## 1. Bestandsaufnahme

„Programm“ ist, wem macOS die Frage zuschreibt und unter dessen Namen die Antwort gespeichert wird.

| Frage | Wann | Programm | Vorher auslösbar? | Stand |
|---|---|---|---|---|
| **Lokales Netzwerk**, Windows-Seite | erste Suche im Netz durch Steam oder ein Spiel | Nightforge Helper und Nightforge Game | Helper: ja, durch Nightforge. Game: nicht eigens (siehe 2) | gebaut: Ersteinrichtung |
| **Lokales Netzwerk**, Steam für Mac | beim Start von Steam für Mac | Steam, Steam Helper | nein, fremde App | Steam fragt selbst |
| **Lokales Netzwerk**, Mac-Spiel | erste Suche im Netz durch das Spiel (Valheim, 23.11.) | das Spiel selbst | nein, fremde App | gebaut: Ansage und Zeiger |
| **Mitteilungen** | nach dem Erststart, sobald Maus oder Trackpad zuletzt benutzt wurden | Nightforge | ja | war gebaut; ein Weg mitten ins Spiel ist jetzt zu (3) |
| **Rosetta-Passwort** | Erststart; sonst vor einem Windows-Start, Download oder Steam-Fenster, wenn Rosetta fehlt | Nightforge | ja | schon vor dem Spielen |
| **Bedienungshilfen** | wenn der Spieler „Erlauben …“ drückt | Nightforge | ja | Einstellungen; die Konsolenmodus-Anfrage fragt auf `claude/steam-pad-wahl-main-04` |
| **Anmeldeobjekt** (Mitteilung) | beim Einschalten von „Beim Anmelden öffnen“ | Nightforge | ja | B5, `claude/konsolenstart-04` (`ENTWURF-KONSOLENSTART.md`, Abschnitt 6) |
| **Systemverhalten der PS-Taste** | nur über den Knopf in Einstellungen › Controller | Nightforge | ja | schon vor dem Spielen |
| **Mikrofon** | wenn ein Spiel es zum ersten Mal öffnet, bei Left 4 Dead 2 beim Laden der Karte | Windows: Nightforge Helper; Mac-Spiel: selbst | Helper: ja | offen, Wahl B in Abschnitt 4 |
| **Wechsel- oder Netzlaufwerk** | erster Zugriff, also bei der Übernahme oder beim ersten Start von dort | Nightforge, Nightforge Helper, Mac-Spiel selbst | Nightforge und Helper: ja, bei der Übernahme | offen, nicht gebaut |
| **Steam für Mac steuern** | beim Beenden oder Neustart von Nightforge | Nightforge Helper | nur bei laufendem Steam für Mac | kommt nicht im Spiel |
| **Bildschirmaufnahme** | noch nirgends gefragt (`GameScreenshot` schaut nur nach) | Nightforge | ja | gehört zum Overlay |
| **Bluetooth** | Kopplung eines Controllers in den Systemeinstellungen, von Hand | macOS | – | Nightforge und winecx fragen keine Bluetooth-Erlaubnis an |
| **Firewall** (eingehende Verbindungen) | nur bei eingeschalteter Firewall, wenn ein Spiel Verbindungen annimmt | das jeweilige Programm | nein | wie jede Frage im Lauf: Zeiger und Hinweis |

## 2. „Lokales Netzwerk“: was belegt ist

- **Je Programm eine Antwort.** Auf dem Entwicklungs-Mac (macOS 27.2, nur gelesen:
  `/Library/Preferences/com.apple.networkextension.plist`) stehen eigene, erlaubte Einträge für
  `io.github.lordhayne.nightforge.helper`, `io.github.lordhayne.nightforge.game`, `com.valvesoftware.steam`,
  `com.valvesoftware.steam.helper` und `com.coffeestain.valheim-steam`. Eine Freigabe für Nightforge erreicht also
  Valheim nicht.
- **Wine läuft unter dem Helfer.** Für alle laufenden Wine-Prozesse samt wineserver nennt macOS den Helfer als
  verantwortlich (`responsibility_get_pid_responsible_for_pid`). Trotzdem gibt es daneben den Eintrag für „Nightforge
  Game“, das Bundle, aus dem Windows-Programme laufen.
- **Apples Technote TN3179:** Eine Abfrage oder Anforderung per API gibt es nicht. Die Frage kommt mit dem ersten
  Zugriff; Apples Weg, sie gezielt auszulösen, ist ein UDP-`connect` auf eine lokale Adresse, ohne Datenverkehr. Ein
  Hilfsprogramm zählt zu der App, die es gestartet hat. Nach einer Antwort fragt macOS nicht noch einmal. Der Stand gilt
  je Benutzerkonto.
- **Nicht belegt:** ob „Nightforge Game“ schon bei der Einrichtung seine eigene Frage bekommt. Vermutung: ja, weil das
  Windows-Steam im letzten Schritt aus diesem Bundle startet. Gezielt auslösen ließe sie sich nur mit einem Programm,
  das aus diesem Bundle läuft; ob macOS es dann dem Bundle zuschreibt, zeigt erst ein Versuch. Erst der Live-Test (5)
  sagt, ob das nötig ist.

**Ersteinrichtung oder Konsolenmodus-Anfrage?** Die Ersteinrichtung. Die Konsolenmodus-Anfrage kommt, weil gerade ein
Controller verbunden wurde, und wird mit ihm beantwortet. Eine Frage von macOS an dieser Stelle ließe sich so nicht
beantworten. Deshalb ist dort nichts dazugekommen.

## 3. Gebaut

1. **Ersteinrichtung, „Los geht’s“:** Der Helfer löst „Lokales Netzwerk“ für sich aus (`LocalNetworkQuestion`,
   `nightforge-helper --local-network`). Nur beim echten Erststart, nicht beim erneuten Ansehen, nie aus einem
   Testprogramm. `wine.log`: „Local network: …“. Wer eingerichtet ist, merkt nichts.
2. **Mitteilungen:** Ein fertiger Download fragte bisher selbst nach der Erlaubnis, wenn Nightforge nicht vorne war,
   also vor allem während eines Spiels. Jetzt geht die Mitteilung nur raus, wo macOS schon Ja gesagt hat; gefragt wird
   weiter nur im passenden Moment (`NotificationMoment`).
3. **Zeiger zur Frage** (`MacOSQuestionHelp`): Kommt während eines Starts oder Spiels eine Frage von macOS und der
   Spieler hat zuletzt das Pad benutzt, springt der Zeiger einmal oben in ihr Fenster, auf keinen Knopf; der erste
   Klick zählt erst, nachdem er bewegt wurde. Über einem Spiel erst, wenn macOS’ Fenster vorne ist, sonst drehte sich
   die Kamera. Beantwortet wird nichts, die Tasten bleiben, wo sie sind.
4. **Hinweis über dem Spiel:** Steht der Vorhang nicht mehr (Valheim, 23.11.), zeigt Nightforge den kurzen Hinweis
   „macOS fragt um Erlaubnis“ / „Antworte mit Maus oder Trackpad.“, beides vorhandene Texte.
5. **Ansage auf dem Vorhang:** beim ersten Start einer Mac-Version (noch nie ein Bild auf diesem Mac) mit dem Pad in der
   Hand. Text: Variante A aus Abschnitt 4, bis du wählst.

Grenze von 5: Ein Spiel fragt nicht unbedingt beim ersten Start. Für spätere Fragen bleiben 3 und 4.

## 4. Deine Wahlen

### A. Ansage auf dem Vorhang

**Vorher:** keine Ansage; erst wenn die Frage da ist, steht „macOS fragt um Erlaubnis“ / „Antworte mit Maus oder
Trackpad.“

| | Deutsch | Englisch |
|---|---|---|
| **A** (eingebaut, Empfehlung) | Falls macOS beim ersten Start um Erlaubnis fragt, antworte mit Maus oder Trackpad. | If macOS asks for permission at this first start, answer with the mouse or trackpad. |
| **B** | Halte beim ersten Start Maus oder Trackpad bereit, falls macOS etwas fragt. | Keep the mouse or trackpad at hand for this first start, in case macOS asks something. |
| **C** | keine Ansage, nur 3 und 4 | no announcement |

### B. Mikrofon

Heute kommt die Frage, wenn ein Spiel das Mikrofon öffnet.

| | Was passiert | Dafür | Dagegen |
|---|---|---|---|
| **A** (Empfehlung) | In der Ersteinrichtung fragt der Helfer auch nach dem Mikrofon | keine Frage mehr beim Laden eines Windows-Spiels | jeder wird gefragt, auch ohne Sprachchat; ein Nein bleibt, bis man es in den Systemeinstellungen ändert |
| **B** | lassen; Zeiger und Hinweis (3, 4) helfen | nichts wird auf Vorrat erlaubt | die Frage kommt weiter mitten in den Start |

Mac-Spiele fragen in beiden Fällen selbst.

### C. Begründung in macOS’ Frage

Unter der Frage kann ein Satz von uns stehen (`NSLocalNetworkUsageDescription` im Helfer und in „Nightforge Game“).
Deutsch braucht dafür eine eigene `InfoPlist.strings`; der Mikrofon-Satz ist bisher nur englisch.

| | Deutsch | Englisch |
|---|---|---|
| **Vorher** | nur macOS’ eigener Text | only macOS’ own text |
| **Nachher** (Empfehlung) | Steam und deine Spiele suchen im Netzwerk nach anderen Geräten und Mitspielern. | Steam and your games look for other devices and players on your network. |
| Mikrofon, vorher | Voice chat in your games uses the microphone. | Voice chat in your games uses the microphone. |
| Mikrofon, nachher | Der Sprachchat deiner Spiele nutzt das Mikrofon. | Voice chat in your games uses the microphone. |

## 5. Live-Test (nur du)

Eine frische Frage zeigt macOS nur, wo noch nicht geantwortet wurde. Am saubersten in einem neuen Benutzerkonto mit
eingespieltem Stand dieses Zweigs. Nichts zurücksetzen.

1. Erststart, „Los geht’s“ mit Maus: Kommt „Nightforge Helper“ möchte ins lokale Netzwerk? Im Log „Local network: …“.
2. Einrichtung zu Ende, ein Windows-Spiel starten: Kommt noch eine Frage (für „Nightforge Game“), und wann?
3. Eine Mac-Version zum ersten Mal mit dem Pad starten: Steht die Ansage auf dem Vorhang? Kommt eine Frage, liegt der
   Zeiger in ihrem Fenster? Kommt sie erst im Spiel: Hinweis oben, Zeiger im Fenster, Spiel nicht verdreht?
4. Download fertig werden lassen, während ein Spiel läuft und Mitteilungen noch nie beantwortet sind: keine Frage.
