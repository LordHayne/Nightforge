# Konsolenmodus: Sofa-Test und was für 0.4.0 fehlt

Stand 24.12.2026, 01:40. Grundlage: `ENTWURF-KONSOLE.md`, der Abgleich vom 22.11. (K1 bis K10), Thomas' Entscheidungen dazu, der Code auf
`claude/spiel-sicht-04`, der Fernsehtest vom 23./24.12. Entscheidungen von damals: nur mit dem Controller ist ein hartes Kriterium, auch bei
Steams Fragen; Wartezeiten so kurz wie möglich, ohne feste Zahl; die Anfrage „Konsolenmodus“, sobald ein Controller da ist.

**live** = am Gerät gesehen oder im Protokoll belegt · **gebaut** = im Code mit Test, am Gerät nicht gesehen · **offen** = fehlt oder unbekannt

## 1. Der Sofa-Test

| # | Schritt | Stand | Beleg, und was daran offen ist |
|---|---|---|---|
| 1 | Mac im Standby, Controller an | **offen** | Schläft nur das Bild, holt es ein Tastendruck zurück (`DisplayWake`, gebaut). Einen wirklich schlafenden Mac kann Nightforge nicht wecken. Ob macOS es beim DualSense über Bluetooth selbst tut, ist nie geprüft. |
| 2 | Nightforge ist da | **gebaut** | „Beim Anmelden öffnen“ (`LoginStart`), PS-Taste gehalten öffnet Nightforge (`HomeButtonSetup`, ab macOS 27, einmal einzurichten). Beides nicht live (Liste A8). |
| 3 | Konsolenmodus | **gebaut** | Anfrage mit Controller oder neuem Fernseher (`ConsoleMode`). Am Fernseher in Benutzung seit 23.12.; Anstecken (J2, J3) nicht gesehen. |
| 4 | Startseite | **live** | Thomas am Fernseher, 23. und 24.12.: Leisten, Größe und Suche bestätigt. |
| 5 | Spiel suchen | **live** | Tastatur mit dem Controller, 24.12. ohne gelben Rahmen bestätigt. Neues Glas noch nicht gesehen. |
| 6 | Kaufen, installieren | **teils** | Laden mit Fortschritt live. Gekauftes sofort da: gebaut, mit einem neuen Kauf nicht gesehen. Der Kauf selbst läuft im Browser oder im Steam-Fenster. |
| 7 | Starten | **live** | God of War 24.12.: 01:15:00 bis Vorhang weg 01:15:14, davor 00:57:12 bis 00:57:25, Steam lief schon. Mit kaltem Steam dauert es länger. |
| 8 | Fragen beim Start | **teils** | Windows-Fragen mit Ⓐ/Ⓑ (`pad-answer`), Steams Fragen über den Zeiger. Dafür braucht es einmal „Bedienungshilfen“. Nicht live belegt. **Hartes Kriterium.** |
| 9 | Spielen | **teils** | 60 FPS bestätigt, Ruckler am Lagerfeuer in Arbeit. Bildschirmwahl und „Direct“ geschrieben, nicht live. |
| 10 | Menü im Spiel | **live** | L3 + R3, 24.12. 01:23 im Protokoll: geöffnet, „Spiel beenden“ gewählt, bestätigt, nur mit dem Controller. |
| 11 | Ton, Lautstärke | **teils** | Ton kommt aus dem Fernseher. Lautstärke fehlt dort im Menü, weil HDMI dem Mac keine Regelung gibt; der Fernseher oder Receiver regelt sie. |
| 12 | Akku des Controllers | **gebaut** | Anzeige auf der Startseite live (75 %). Warnung bei 15 %, auch im Spiel (`ControllerNotices`), nicht gesehen. |
| 13 | Beenden | **live** | 01:23:30 beendet, 01:23:32 zurück in Nightforge. Kein Schreibtisch, kein Zeiger: noch von Thomas zu bestätigen (J1, J4). |
| 14 | Mac schlafen | **gebaut** | Ein/Aus-Blatt, wirkt sofort. Schlafen vom Sofa ist nicht gesehen; danach greift Schritt 1. |

Der Kreis schließt sich heute an drei Stellen nicht sicher: **1** (aufwachen), **8** (Fragen von Steam) und **14** (schlafen).

## 2. Die Funde vom 24.12.

| Fund | Schritt | Stand |
|---|---|---|
| Spiel auf dem falschen Bildschirm | 9 | geschrieben, im laufenden Bau |
| „Composited“ statt „Direct“ | 9 | geschrieben, erst ausgeschaltet, Messung mit Thomas |
| MacBook-Display beim Spielen aus | 9 | geschrieben, aus bis zum Versuch mit dem sicheren Zurück |
| Fokus scrollt nicht mit | 4 | im laufenden Bau, für jede Liste, jedes Raster und jedes Blatt |
| Pfade in „Erweitert“ unlesbar, Tab „Controller“ zu breit | 4 | im laufenden Bau |
| Maus mit dem Controller zu schnell | 8 | im laufenden Bau, mit Regler |
| Erklärtexte nur beim fokussierten Eintrag | 4 | zugesagt (Thomas 01:35), als Nächstes |
| Kleine Tour beim ersten Start | 2 | zugesagt (Thomas 01:35), als Nächstes |
| Spielberichte leichter teilen | nach 13 | Vorschlag `VORSCHLAG-SPIELBERICHTE.md`, Thomas entscheidet |

## 3. Gegen echte Konsolen geprüft

| Frage | Heute | Urteil |
|---|---|---|
| Controller koppeln oder wechseln | Die Anleitung steht in den Einstellungen, gekoppelt wird in den Bluetooth-Einstellungen von macOS, dafür braucht es einmal eine Maus | nach 0.4.0; einmaliger Vorgang, die Anleitung reicht |
| Warnung bei leerem Akku | gebaut, 15 %, auch im Spiel | einmal ansehen |
| Lautstärke, Tonausgabe | Lautstärke nur, wo der Mac sie regeln darf; am Fernseher geht der Ton von selbst dorthin | so lassen |
| Bildschirmfoto | im Spielmenü, aber nur mit der Erlaubnis; wo man sie gibt, steht nirgends mehr | **0.4.0**, eine Zeile in den Einstellungen |
| Zuletzt gespielt | Startseite beginnt damit | erledigt |
| Mac schlafen und wecken | schlafen ja, wecken unbekannt | **0.4.0**, erst prüfen |
| Downloads im Hintergrund | laufen weiter und halten den Mac wach, Anzeige auf der Startseite; im Spielmenü eine Zeile | erledigt |
| Zwei Controller | Nummern 1 bis 4 und Lichtleiste; welche Nummer ein Windows-Spiel vergibt, entscheidet Wine | einmal mit zwei Controllern prüfen, sonst nach 0.4.0 |
| Ruhemodus nach Inaktivität | Bild und Mac folgen den Einstellungen von macOS; „Mac wach halten“ verlängert das bis zu 2 Stunden | so lassen, siehe Punkt 2 der Liste |

## 4. Liste nach Wirkung

Aufwand: S bis ½ Tag, M 1 bis 2 Tage, L mehr. „Direkt“ heißt: passt zu Thomas' Linie, ich setze es ohne Rückfrage um.

| # | Punkt | Aufwand | In 0.4.0? | Weg |
|---|---|---|---|---|
| 1 | **Spielen ohne Ruckler auf dem richtigen Bildschirm:** Direct, ein Bildschirm, MacBook-Display aus, Lagerfeuer | M | ja | direkt, läuft |
| 2 | **Aufwachen und schlafen vom Sofa:** ansehen, was der DualSense bei schlafendem Mac tut. Weckt er nicht, legt „Mac schlafen legen“ am Netzteil im Konsolenmodus nur das Bild schlafen, dann genügt ein Tastendruck | S | ja | erst prüfen; die zweite Fassung ändert, was die Zeile tut, also vorher an Heinzel |
| 3 | **Steams Fragen nur mit dem Controller:** Erlaubnis im Konsolenmodus anbieten und eine echte Frage damit beantworten | S bis M | ja, hartes Kriterium | live prüfen, dann nachbessern |
| 4 | **Tour beim ersten Start und Hinweise nur beim Fokus** | M | ja | zugesagt, als Nächstes |
| 5 | **Fokus und Lesbarkeit überall:** Mitscrollen, Pfade, gleiche Breiten | S | ja | im laufenden Bau |
| 6 | Wartezeit mit kaltem Steam: im Konsolenmodus am Netzteil Steam schon beim Aufwachen starten | S | ja, wenn Messung es stützt | erst nachsehen, ob `SteamOnDemand` das beim Zurückkommen schon tut |
| 7 | Erlaubnis für Bildschirmfotos in den Einstellungen | S | ja | direkt |
| 8 | Spielberichte leichter teilen | S bis M | je nach Wahl | Thomas |
| 9 | Zwei Controller im Spiel | S prüfen | nur prüfen | mit Thomas, zwei Controller |
| 10 | Controller aus Nightforge koppeln | L | nein | nach 0.4.0 |
| 11 | Klänge | M | nein | 0.4.x (Thomas 22.11.) |
| 12 | Epic-Anmeldung ohne Tastatur | L | nein | einmaliger Vorgang, die Tastatur mit dem Controller auf Webseiten prüfen |

## 5. Abnahme für 0.4.0

Der Sofa-Test aus Abschnitt 1 am Stück, nur mit dem Controller, am Fernseher: kein Dock, keine Menüleiste, kein Steam-Fenster, das nicht gebraucht
wird, kein Schreibtisch. Schritte 1, 8 und 14 zuerst, weil dort noch nichts belegt ist.
