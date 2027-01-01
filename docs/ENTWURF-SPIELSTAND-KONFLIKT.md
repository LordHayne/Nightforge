# Zwei verschiedene Spielstände: der Spieler wählt

Stand 30.12.2026, Zweig `claude/spielstand-cloud-05`. **Nur Entwurf, nichts davon ist gebaut. Thomas wählt.** Betrifft GOG und Epic; Steam
fragt in einem eigenen Fenster.

## Wann es dazu kommt

Hier gespielt und woanders gespielt, ohne dass dazwischen abgeglichen wurde: etwa eine Runde ohne Netz, danach eine am PC. Oder ein Spiel
neu geladen, der erste Start ohne Netz, und in der Cloud liegen ältere Stände desselben Namens. Seit diesem Zweig bewegt Nightforge dann
nichts: Die Cloud bleibt, wie sie ist, der Stand dieses Macs liegt zusätzlich in `Backups/`, und nach der Runde steht einmal „Auf diesem Mac
und bei GOG liegen verschiedene Spielstände. Beide bleiben, wie sie sind.“ Verloren geht nichts, aber es geht auch nichts mehr hoch, bis
jemand entscheidet. Dafür ist das Blatt.

Es kommt **vor dem Start**, wenn das Spiel noch nichts geladen hat, und nur, wenn beide Seiten bekannt sind (mit Netz).

## Variante A: zwei Zeilen untereinander

Das Blatt, das es beim Wechsel zwischen Windows- und Mac-Version schon gibt (`SaveChoiceSheet`), mit anderen Worten.

```
        ╭──────────────────────────────────────────────╮
        │  Mit welchem Spielstand weiterspielen?     × │
        │  The Witcher 3                               │
        │                                              │
        │ ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓ │
        │ ┃  ☁︎  GOG                                  ┃ │
        │ ┃     Gestern, 21:10                       ┃ │
        │ ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛ │
        │ ┌──────────────────────────────────────────┐ │
        │ │  ▭  Dieser Mac                           │ │
        │ │     Heute, 14:02                         │ │
        │ └──────────────────────────────────────────┘ │
        │                                              │
        │  Der andere bleibt in Backups.               │
        ╰──────────────────────────────────────────────╯
          Ⓐ Wählen      Ⓑ Später
```

## Variante B: zwei Karten nebeneinander

Größer, für den Fernseher gedacht. Jede Karte zeigt zusätzlich, wie viel in diesem Stand steckt.

```
  ╭────────────────────────────────────────────────────────────────╮
  │  Mit welchem Spielstand weiterspielen?                       × │
  │                                                                │
  │  ┏━━━━━━━━━━━━━━━━━━━━━━━━━━┓    ┌──────────────────────────┐  │
  │  ┃            ☁︎             ┃    │            ▭             │  │
  │  ┃           GOG            ┃    │        Dieser Mac        │  │
  │  ┃      Gestern, 21:10      ┃    │       Heute, 14:02       │  │
  │  ┃       12 Dateien         ┃    │        1 Datei           │  │
  │  ┗━━━━━━━━━━━━━━━━━━━━━━━━━━┛    └──────────────────────────┘  │
  │                                                                │
  │  Der andere bleibt in Backups.                                 │
  ╰────────────────────────────────────────────────────────────────╯
    Ⓐ Wählen      Ⓑ Später
```

Die Zahl der Dateien hilft genau im gefährlichen Fall: ein Stand mit zehn Minuten gegen einen mit vierzig Stunden. Eine Spielzeit je Stand kennt
Nightforge nicht, die Stores sagen sie nicht.

## Texte

| Deutsch | Englisch |
|---|---|
| Mit welchem Spielstand weiterspielen? | Which save do you want to play on? *(vorhanden)* |
| Dieser Mac | This Mac |
| GOG / Epic Games | GOG / Epic Games |
| Der andere bleibt in Backups. | The other one stays in Backups. |
| Später | Later |
| Spielstand wählen … | Choose a save … |
| Früherer Spielstand … | Earlier save … |

Kein „Neuer“ am jüngeren Stand: Das Datum kommt von der Uhr des Rechners, auf dem gespielt wurde, und der jüngere ist hier oft der falsche.

## Nur mit dem Controller

- Steuerkreuz oder linker Stick wechselt zwischen den beiden (A: hoch und runter, B: links und rechts), Ⓐ wählt, das Spiel startet sofort.
- Hervorgehoben ist beim Öffnen der Stand aus der Cloud: Ein versehentliches Ⓐ legt den Stand dieses Macs nach `Backups/`, und in der Cloud
  ändert sich nichts.
- Ⓑ, × und Esc heißen „Später“: Das Spiel startet mit dem Stand dieses Macs, beide Seiten bleiben. Das Blatt kommt für dieses Spiel dann nicht vor
  jedem Start wieder, sondern steht unter „Mehr“ als „Spielstand wählen …“.
- Keine zweite Rückfrage. Jede Wahl lässt sich zurücknehmen.

## Was die Wahl tut

- **GOG oder Epic:** Der Stand dieses Macs kommt nach `Backups/`, dann holt Nightforge den aus der Cloud, wie vor jedem Start.
- **Dieser Mac:** Der Stand aus der Cloud wird geholt und nach `Backups/` gelegt, erst dann geht der dieses Macs hoch. Klappt das Sichern nicht, geht
  nichts hoch. Dateien, die es nur in der Cloud gibt, bleiben dort.
- **Zurückholen:** „Mehr“, Zeile „Früherer Spielstand …“, solange es Sicherungen gibt. Sie zeigt die letzten drei mit Datum und Herkunft im selben Blatt.
  Der jetzige Stand wird vorher selbst eine Sicherung.

## Empfehlung: A

Das Blatt ist schon da, der Spieler kennt es vom Wechsel zwischen Windows und Mac, und am Fernseher reichen zwei Zeilen. Aus B lohnt sich die Zahl der
Dateien: Sie passt in A hinter das Datum („Gestern, 21:10 · 12 Dateien“). Aufwand ungefähr: das Blatt klein, die Wahl für GOG klein, für Epic mittel
(legendary holt immer in den Speicherordner des Spiels, der Stand muss von dort nach `Backups/`), „Früherer Spielstand …“ klein bis mittel.

## Offene Fragen an Thomas

1. A oder B?
2. Soll „Später“ das Spiel starten (so gezeichnet) oder den Start abbrechen?
3. „Früherer Spielstand …“ gleich mit bauen oder danach?
