# Fernseher über den Denon: Werte vor dem Kabeltausch

Stand 24.12.2026, MacBook Pro M5 Pro, Denon AVR-X2600H (HDMI bis 18 Gbit/s), TCL dahinter, alte HDMI-Kabel. Die neuen Kabel (HDMI 2.1) kommen am 28.12.
Alles aus dem Systemprotokoll von macOS, nur gelesen. macOS hebt diese Zeilen nur etwa einen Tag auf, darum steht es hier.

## Was der Mac schickte

| Signal | Farbformat | Bereich | Bit | Farbraum | HDR | Wann |
|---|---|---|---|---|---|---|
| 1080p, 60 Hz | YCbCr 4:4:4 | begrenzt | 10 | BT.709 | aus | 15:50:57 |
| 1080p, 120 Hz | YCbCr 4:4:4 | begrenzt | 10 | BT.709 | aus | 15:58:55 |
| 1080p, 120 Hz | YCbCr 4:4:4 | begrenzt | 10 | BT.2020 | an (PQ) | 15:59:03 |
| 4K, 60 Hz | YCbCr 4:4:4 | begrenzt | 8 | BT.709 | aus | 15:57:30, 15:58:22, 16:07:00 |
| 4K, 60 Hz | YCbCr 4:2:0 | begrenzt | 10 | BT.2020 | an (PQ) | 16:01:14 und seit 16:07:43, auch nach jeder Neuverbindung |

RGB mit vollem Bereich nennt das Protokoll ein einziges Mal, um 16:32:13 beim Verbinden, für weniger als eine Sekunde und ohne dass ein Bildmodus damit lief. 4K mit 120 Hz bot der Weg über
den Denon nie an.

## Neuverbindungen

| Weg | Wieder da | Dauer |
|---|---|---|
| 15:57:28 | 15:57:29 | 2 s |
| 15:58:16 | 15:58:22 | 6 s |
| 16:04:15 | 16:04:31 | 16 s |
| 16:08:33 | 16:09:11 | 39 s |
| 16:16:53 | 16:16:56 | 3 s |
| 16:16:57 | 16:17:00 | 3 s |
| nicht im Protokoll | 16:32:13 | |
| 16:33:06 | 16:33:10 | 4 s |
| 17:11:20 | an dem Tag nicht mehr | |

Acht Verluste in 80 Minuten, dazu eine Rückkehr ohne vermerkten Verlust. Welche davon jemand durch Umschalten oder Umstecken ausgelöst hat, steht nicht im Protokoll. HDR kam nach dem Bild
sofort bis 12 Sekunden später.

## Nach dem Kabeltausch

Fünf Minuten an derselben Stelle, erst ohne, dann mit HDR, danach das Leseskript `leitung.sh "<Beginn>" "<Ende>"` aus dem Notizordner (es nennt jetzt auch die Neuverbindungen).

| Frage | Vorher | Nachher |
|---|---|---|
| Neuverbindungen in einer Stunde, ohne dass jemand umschaltet | bis zu 8 in 80 min | |
| 4K, 60 Hz, HDR: Farbformat | 4:2:0, 10 Bit | |
| 4K, 60 Hz, ohne HDR: Farbformat | 4:4:4, 8 Bit | |
| Bereich | begrenzt | |
| 4K mit 120 Hz angeboten | nein | |
| Bild blass (Thomas) | ja, mit und ohne HDR | |

Zu erwarten ist: Über den Denon bleiben Farbformat und 60 Hz gleich, denn er schafft auch mit neuen Kabeln nur 18 Gbit/s. Weniger werden sollten die Neuverbindungen, wenn die Kabel schuld waren.
Erst ein Kabel vom Mac direkt in den TCL kann 4K mit 120 Hz und 4:4:4 mit 10 Bit bringen, sofern der HDMI-Eingang des TCL dafür eingestellt ist.
