# Konsolenmodus: was ihn abhebt, Sofa-Test und was für 0.4.0 fehlt

> **Leitsatz: Premium-Konsole. Wir sprechen vom Mac.** Ruhig, hochwertig, flüssige Übergänge ohne Ruckeln, Glas, saubere Typografie, feine Haptik,
> keine sichtbare Technik, nichts Verspieltes. Jeder Punkt hier wird daran gemessen.

Stand 24.12.2026, 01:40. Grundlage: `ENTWURF-KONSOLE.md`, der Abgleich vom 22.11. (K1 bis K10), Thomas' Entscheidungen dazu, der Code auf
`claude/spiel-sicht-04`, der Fernsehtest vom 23./24.12. Entscheidungen von damals: nur mit dem Controller ist ein hartes Kriterium, auch bei
Steams Fragen; Wartezeiten so kurz wie möglich, ohne feste Zahl; die Anfrage „Konsolenmodus“, sobald ein Controller da ist.

**live** = am Gerät gesehen oder im Protokoll belegt · **gebaut** = im Code mit Test, am Gerät nicht gesehen · **offen** = fehlt oder unbekannt

## 1. Was den Konsolenmodus abhebt

Thomas (24.12., 01:37): „Aktuell unterscheidet er sich nur durch den Fullscreen und mehr nicht.“ Der Code bestätigt das: `setConsoleMode` schaltet Vollbild,
Dock, Ton zum Fernseher und die Wahl des Bildschirms, und Steam wird früher gestartet. Startseite, Tastenhinweise und Übergänge sind in beiden Modi gleich.

| # | Was | So soll es sein | K | Aufwand |
|---|---|---|---|---|
| A | **Eröffnung** | 2 Sekunden. Die Seite geht aus, ein blaues Licht zieht im Winkel der Naht durchs Bild, kommt in ihr zur Ruhe, das Metall des N tritt hervor und wandert an seinen Platz, dahinter geht das Spielbild auf. Jede Taste springt ans Ende. Nur beim Wechsel in den Modus und beim Start darin | K5, K10 | M |
| B | **Eigene Startseite** | Das gewählte Spiel füllt den Fernseher, darunter eine Reihe Cover. Links und rechts wechseln Spiel und Bild zusammen. Ⓐ spielt. Angaben wie Version und Belegt nur auf der Spielseite | K7 | M |
| C | **Ein Bild bis ins Spiel** | Beim Start bleibt das Bild stehen, Reihe und Text gehen weg, daraus wird der Vorhang. Nach dem Spiel derselbe Weg zurück. Kein harter Wechsel | K5, K9 | S bis M |
| D | **Nichts vom Mac** | Kein Zeiger, keine Knöpfe nur für die Maus (ⓘ, ‹ ›, ⌘F im Suchfeld), oben rechts nur Akku des Controllers und Uhr | K3 | S |
| E | **Tastenhinweise** | Vier statt sechs, ohne Kasten, immer an derselben Stelle. Was „Halten“ kann, zeigt die Tour und das Blatt selbst | K2, K8 | S |
| F | **Navigation** | Weiche Feder statt Sprung, gehalten wird es schneller, am Rand gibt die Reihe kurz nach. L1 und R1 schieben die Seite | K10 | S bis M |
| G | **Haptik** | Drei Stärken: ein Hauch am Ende der Reihe, ein weicher Stoß bei Ⓐ und in der Eröffnung, zwei beim Beenden. Nicht bei jedem Schritt | K10 | S |
| H | **Ruhebild** | Nach fünf Minuten ohne Eingabe dunkelt die Seite ab, Uhr und Lichtnaht wandern langsam. Schont OLED-Fernseher. Dann schläft das Bild wie in macOS eingestellt | K1 | S bis M |
| I | **Gute Nacht** | „Mac schlafen legen“ schließt mit derselben Bewegung rückwärts: Das Licht läuft aus der Naht, dann Schwarz | K9 | S |

**Ton in der Eröffnung: in 0.4.0 nicht.** Am Fernseher gibt HDMI dem Mac keine Lautstärke, Nightforge weiß also nie, wie laut der Receiver steht, und der Ton käme
ungefragt beim Einschalten. Der weiche Stoß im Controller übernimmt diese Rolle. Ein Eröffnungston gehört zu den Klängen in 0.4.x und wird dort mit angehört.

**Flüssig heißt hier:** nur vorgezeichnete Bilder, die sich bewegen, größer werden und ein- und ausblenden, keine Unschärfe, die in jedem Bild neu gerechnet wird. Gemessen wird
am Fernseher; ruckelt etwas, wird es einfacher und nicht länger.
**Mit „Bewegung reduzieren“** blendet nur das N ein und aus. Muss etwas sofort nach vorne (ein Spiel startet, eine Frage kommt), entfällt die Eröffnung.

**Stand 24.12., 03:00:** Gebaut sind A (Variante A, Thomas 02:11), B und die Bibliothek mit sieben Covern, dazu D und E auf diesen beiden Seiten, C (der Vorhang steht
auf demselben Bild wie die Startseite, es blenden nur Text und Reihe), F (Feder, schneller beim Halten, die Reihe gibt am Rand nach, L1 und R1 schieben die Seite),
G (Haptik) und I (Gute Nacht). Am MacBook gesehen: Startseite und Eröffnung in der eingespielten Fassung (24.12., 03:06). Der Fernseher steht noch aus.
Gebaut und gezeichnet, noch nicht eingespielt: H (Ruhebild, `ConsoleRest`), die Spielseite (`ConsoleGame`: erster Bildschirm wie die Startseite, der Rest
darunter) und die Einstellungen mit den Bereichen als Liste links (L1 und R1 wechseln). Die Suche steht schon in dieser Sprache.

Abgleich mit K1 bis K10: K1 und K9 deckt der Sofa-Test unten ab. K2 bleibt das harte Kriterium (Steams Fragen). K4 ist erledigt. K6 steht in Abschnitt 5, Punkt 6.

**Reihenfolge:** A und B zusammen, weil die Eröffnung in die neue Startseite mündet, dann D und E, C, G, F, I, H. Die Zeichnungen liegen nicht im Repo, weil
darin fremde Cover zu sehen sind.

## 2. Der Sofa-Test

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

## 3. Die Funde vom 24.12.

| Fund | Schritt | Stand |
|---|---|---|
| Spiel auf dem falschen Bildschirm | 9 | eingespielt (24.12.), am Fernseher ansehen |
| „Composited“ statt „Direct“ | 9 | gemessen (24.12.): vier D3DMetal-Spiele Composited, zwei DXMT-Spiele Direct. Zwei Versuche eingespielt und aus, der erste an God of War steht an |
| MacBook-Display beim Spielen aus | 9 | eingespielt und aus, bis der Versuch mit dem sicheren Zurück am Fernseher gelaufen ist |
| Fokus scrollt nicht mit | 4 | eingespielt, für jede Liste, jedes Raster und jedes Blatt |
| Pfade in „Erweitert“ unlesbar, Tab „Controller“ zu breit | 4 | eingespielt |
| Maus mit dem Controller zu schnell | 8 | eingespielt, mit Regler |
| Erklärtexte nur beim fokussierten Eintrag | 4 | eingespielt (Einstellungen, Spieloptionen). Außerhalb stehen nur noch Zustände, Warnungen und Entscheidungen |
| Kleine Tour beim ersten Start | 2 | eingespielt, live ansehen |
| Spielberichte leichter teilen | nach 13 | Vorschlag `VORSCHLAG-SPIELBERICHTE.md`, Thomas entscheidet |

## 4. Gegen echte Konsolen geprüft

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

## 5. Liste nach Wirkung

Aufwand: S bis ½ Tag, M 1 bis 2 Tage, L mehr. „Direkt“ heißt: passt zu Thomas' Linie, ich setze es ohne Rückfrage um.

| # | Punkt | Aufwand | In 0.4.0? | Weg |
|---|---|---|---|---|
| 0 | **Der Konsolenmodus hebt sich ab** (Abschnitt 1, A bis I) | L zusammen | ja | Zeichnung an Heinzel, dann bauen |
| 1 | **Spielen ohne Ruckler auf dem richtigen Bildschirm:** Direct, ein Bildschirm, MacBook-Display aus, Lagerfeuer | M | ja | direkt, läuft |
| 2 | **Aufwachen und schlafen vom Sofa:** ansehen, was der DualSense bei schlafendem Mac tut. Weckt er nicht, legt „Mac schlafen legen“ am Netzteil im Konsolenmodus nur das Bild schlafen, dann genügt ein Tastendruck | S | ja | erst prüfen; die zweite Fassung ändert, was die Zeile tut, also vorher an Heinzel |
| 3 | **Steams Fragen nur mit dem Controller:** Erlaubnis im Konsolenmodus anbieten und eine echte Frage damit beantworten | S bis M | ja, hartes Kriterium | live prüfen, dann nachbessern |
| 4 | **Tour beim ersten Start und Hinweise nur beim Fokus** | M | ja | eingespielt |
| 5 | **Fokus und Lesbarkeit überall:** Mitscrollen, Pfade, gleiche Breiten | S | ja | eingespielt |
| 6 | Wartezeit mit kaltem Steam: im Konsolenmodus am Netzteil Steam schon beim Aufwachen starten | S | ja | tut `SteamOnDemand` schon. Stand Nightforge dabei vorne, kam es bis zu 30 s zu spät; jetzt mit der ersten Eingabe (`ReturnWatch`, 24.12.), live offen |
| 7 | Erlaubnis für Bildschirmfotos in den Einstellungen | S | ja | gebaut (24.12.) |
| 8 | Spielberichte leichter teilen | S bis M | je nach Wahl | Thomas |
| 9 | Zwei Controller im Spiel | S prüfen | nur prüfen | mit Thomas, zwei Controller |
| 10 | Controller aus Nightforge koppeln | L | nein | nach 0.4.0 |
| 11 | Klänge | M | nein | 0.4.x (Thomas 22.11.) |
| 12 | Epic-Anmeldung ohne Tastatur | L | nein | einmaliger Vorgang, die Tastatur mit dem Controller auf Webseiten prüfen |

## 6. Abnahme für 0.4.0

Der Sofa-Test aus Abschnitt 2 am Stück, nur mit dem Controller, am Fernseher: kein Dock, keine Menüleiste, kein Steam-Fenster, das nicht gebraucht
wird, kein Schreibtisch. Schritte 1, 8 und 14 zuerst, weil dort noch nichts belegt ist.
