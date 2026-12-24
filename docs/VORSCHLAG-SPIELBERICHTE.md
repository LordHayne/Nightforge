# Vorschlag: Spielberichte leichter teilen

Stand 24.12.2026. Nur ein Vorschlag, nichts ist gebaut. Entscheiden muss Thomas: Es geht nach außen und betrifft den Datenschutz.

**Feste Vorgabe (Thomas 24.12., 01:26):** „Inhalte oder Informationen teilen muss der Spieler selber entscheiden können … keine Telemetrie … der
Spieler muss selber auf Senden drücken können und dann bestätigen.“

Für jeden Weg gilt deshalb:
1. Der Spieler sieht vor dem Senden genau das, was rausgeht, Zeile für Zeile.
2. Gesendet wird nur nach „Senden“ und einer zweiten Bestätigung.
3. Nie von selbst, nichts im Hintergrund, und Nightforge merkt sich keine Zustimmung für das nächste Mal.
4. Nie dabei: Kontonamen, Pfade, Startoptionen, Protokolle, Seriennummern.

## Heute

Nach dem Spiel fragt Nightforge „Wie lief es?“. „Bericht teilen“ öffnet im Browser ein ausgefülltes Formular als GitHub-Issue (`CompatReport.swift`).
Darin stehen Spiel, Store, Ergebnis, Grafikweg, Probleme, Versionen, Chip und macOS. Das hat drei Schwächen: Es braucht ein GitHub-Konto, am Fernseher
muss der Spieler in einen Browser, und ein guter Lauf ist kein „Issue“. Schon beim Öffnen der Seite stehen die Werte im Verlauf des Browsers.

## Weg 1: GitHub Discussions

Eine Kategorie „Spielberichte“. Nightforge öffnet sie ausgefüllt, der Spieler liest und drückt bei GitHub auf „Start discussion“.

| | |
|---|---|
| Aufwand | S: Discussions einschalten (heute aus), Kategorie anlegen, Link umstellen. Dazu S bis M für ein Skript, das daraus die Liste der geprüften Spiele baut |
| Kosten | keine |
| Datenschutz | Öffentlich unter dem GitHub-Namen des Spielers. Nightforge betreibt nichts und speichert nichts |
| Schwäche | GitHub-Konto und Browser bleiben nötig, am Fernseher unbequem |
| Vorher prüfen | Ob sich eine Discussion per Link ausfüllen lässt. Nutzer berichten es, in GitHubs Anleitung habe ich es nicht gefunden, und bei Formularen soll der Text wegfallen |

## Weg 2: Eigener kleiner Empfänger, ohne Konto

Nightforge zeigt ein Blatt mit den Zeilen, „Senden“, dann „Wirklich senden?“. Alles mit dem Controller, ohne Browser.

Gesendet würden nur: Spiel-ID mit Store, Grafikweg, Ergebnis, Mac-Modell, macOS-Hauptversion, Nightforge-Version, FPS (nur wenn sie ohnehin gemessen sind).

| | |
|---|---|
| Aufwand | M bis L: Empfänger (etwa ein Cloudflare Worker mit kleiner Datenbank), Schutz vor Unsinn, Blatt in Nightforge, Datenschutzhinweis, Pflege |
| Kosten | Zu Beginn wohl keine: Im kostenlosen Tarif nennt Cloudflare 100.000 Anfragen am Tag und 100.000 geschriebene Zeilen. Darüber ab 5 Dollar im Monat |
| Datenschutz | Ohne Konto und Namen. Die Internetadresse sieht der Anbieter aber bei jeder Verbindung, sie darf nicht gespeichert werden. Der Betreiber ist dann Thomas, und die Seite braucht einen Datenschutzhinweis. Das sollte jemand mit Fachwissen ansehen |
| Schwäche | Ein Dienst, der laufen muss. Ohne Konto lassen sich falsche Berichte schwerer erkennen: zählen erst ab mehreren gleichen |

## Weg 3: Beides

„Senden“ geht an den eigenen Empfänger. Wer mehr schreiben will, öffnet mit „Auf GitHub beschreiben“ die Discussion.

| | |
|---|---|
| Aufwand | Weg 1 und 2 zusammen, L |
| Kosten | wie Weg 2 |
| Datenschutz | wie Weg 2; der GitHub-Teil bleibt freiwillig und öffentlich |

## Empfehlung

**Mit 0.4.0 Weg 1, Weg 2 erst danach.** Weg 1 ist klein, kostet nichts und macht aus guten Läufen endlich etwas Brauchbares. Am Fernseher hilft ein
QR-Code auf dem Blatt, dann schickt der Spieler den Bericht mit dem Handy. Weg 2 lohnt sich, wenn es Spieler gibt, die teilen wollen und kein
GitHub-Konto haben; heute gibt es dafür zu wenige.

**Frage an Thomas:** Weg 1 jetzt, oder gleich Weg 3?

Quellen: [Cloudflare Workers, Preise](https://developers.cloudflare.com/workers/platform/pricing/),
[Cloudflare Workers, Grenzen](https://developers.cloudflare.com/workers/platform/limits/),
[Discussions per Link ausfüllen, Frage im GitHub-Forum](https://github.com/orgs/community/discussions/2892),
[Hinweis zu Formularen und Links](https://github.com/langfuse/langfuse/pull/21798). Abgerufen am 24.12.2026.
