# Spiele über den Rockstar Games Launcher und die EA app

Säule D, D2 und D3. Stand 30.12.2026, Zweig `claude/rockstar-ea-05`. Nur Einzelspieler. Online-Modi mit Cheat-Schutz bleiben gesperrt.
Anmelden, Bedingungen annehmen und kaufen macht immer der Spieler selbst.

Wie sicher eine Aussage ist: **[Code]** gelesen in Nightforge, **[Mac]** auf einem unserer Macs gesehen, **[Quelle]** fremde Doku, Quelltext oder Bericht (Liste am
Ende), **[Vermutung]** nicht belegt. „Recherche“ meint `docs/recherche/launcher.md`.

## Das Wichtigste

- **Der Ablauf in Nightforge steht.** Warten auf das Spiel, Vorhang für die Anmeldung, kein gezählter Fehlstart: gebaut. Die Regeln sind mit erfundenen Prozesslisten geprüft, ihr Einbau in `LibraryModel` nur gelesen.
  Mit einem echten Launcher lief es nie.
- **Rockstar hängt an der Engine.** Am 9.11. brach Rockstars Launcher auf dem alten Mac nach 8 bis 10 s mit „konnte nicht initialisiert werden“ ab, auf D3DMetal und auf DXMT
  [Mac]. Dasselbe Bild meldet ein Spieler von CrossOver 26.3 auf macOS 27; dessen Vorabversion soll laufen [Quelle 1, nur als Suchauszug gelesen]. Unsere Engine
  baut auf den Quellen von 26.3 (`docs/recherche/engines-stand-2026-12.md`). Bevor das nicht geklärt ist, lohnt kein weiterer Bau.
- **EA lässt sich ohne Kauf prüfen:** Die Sims 4 ist im Grundspiel kostenlos und auf Steam nur für Windows da [Quelle 2].

## 1. Vom Klick bis zum Bild

| Weg | Kette | Trägt heute | Fehlt |
|---|---|---|---|
| **Rockstar über Steam** | Steam → `PlayGTAV.exe` / `PlayRDR2.exe` im Spielordner (Redirector, wartet ohne Zeitlimit) → `Launcher.exe -skipPatcherCheck -steamAppId=… -steamLocation "<Spielordner>"` → `RockstarService.exe`, `SocialClubHelper.exe` → `GTA5.exe`, `GTA5_Enhanced.exe`, `RDR2.exe` [Quelle 1, Recherche 2; Startoptionen von GTA V: Mac, Steams Katalog] | Start, Warten, Vorhang, Urteil nur über das Spiel | ein Launcher, der hochkommt (Stufe 1), sauberes Ende (Stufe 2) |
| **Rockstar über Epic** | legendary → `PlayGTAV.exe` … Der Launcher erkennt den Kauf nur, wenn der Elternprozess `EpicGamesLauncher.exe` heißt [Recherche 1.7] | dasselbe ab dem Redirector | der Elternprozess. Andere Projekte legen ein Programm dieses Namens dazwischen (`LEGENDARY_WRAPPER_EXE`). Das gibt sich als Epics Launcher aus: Entscheidung von Thomas, nicht gebaut |
| **EA über Steam** | Steam öffnet eine Adresse statt eines Programms: `steam2ea://launchgame/1222670?platform=steam&theme=ts4` (Sims 4 [Mac, Steams Katalog]) → `Link2EA.exe`, `EADesktop.exe`, `EABackgroundService.exe` → Spiel | Erkennung an der Adresse, Warten, Vorhang | die Reparaturen, die Proton vor jedem Start macht (unten) |
| **EA über Epic** | `legendary launch --origin` gibt `link2ea://launchgame/<App>?AUTH_PASSWORD=…` aus und wartet nicht [Quelle 3] | nichts: gesperrt (`OtherLauncher`, `EpicStore.refuseOtherLauncher`) [Code] | alles; zuletzt |

Zum Vergleich Battle.net: Dort spricht Nightforge mit der Mac-App (`--exec`) und liest deren Datenbank. Für Rockstar und EA gibt es beides nicht. Steam bleibt der
Auftraggeber, Nightforge sieht nur Prozesse und Fenster.

**Was Proton vor einem EA-Start erledigt** [Quelle 4, `steam_helper/steam.c`]: `IsUnavailable` in der Registry auf 0, `backgroundservice.ini` löschen, wenn der Dienst steht, eine fehlende
Verknüpfung `EA Desktop\EA Desktop` neu anlegen, und die EA app entfernen, wenn `link2ea` nicht mehr zugeordnet ist, damit Steam sie neu installiert. Nightforge
startet das echte Windows-Steam, dort passiert davon nichts von allein.

### Was daran falsch lief und jetzt gebaut ist

Welcher Prozess zum Spiel gehört, entscheidet der Spielordner in der Befehlszeile (`GameProcesses.runsFrom`). Bei Rockstar trifft das die Falschen [Code]:

1. `Launcher.exe` bekommt den Spielordner als Argument. Sein Anmeldefenster galt als Bild des Spiels: Vorhang weg, der Grafikweg womöglich bestätigt.
   Ob der Ordner mit abschließendem `\` dort steht (nur dann traf es zu), zeigt erst der Live-Test.
2. Der Redirector liegt im Spielordner und wartet. Das Spiel galt als laufend, `StarterWait` begann nie, nach einer Weile kam „startet nicht?“.
3. Rockstars Installer liegen in `Redistributables\` im Spielordner. Ihr Fenster ab 640 × 360 galt ebenfalls als Bild.
4. EAs Installer liegt in `__Installer\` und galt als Steams Einrichtung. Ein Fenster ab 640 × 360 wäre unter dem Vorhang geblieben.

`Starters.apart` rechnet diese Programme jetzt dem Launcher zu, aber nur dort, wo ein Start beurteilt wird: beim Vorhang, in den ersten Sekunden, beim Warten und in der Beobachtung danach.
Damit gilt für sie, was seit Far Cry 3 für Ubisoft Connect gilt. Zwei Lücken, die dabei auffielen, sind mit geschlossen:

- Ohne einen Prozess des Spiels hörte der Wächter am Vorhang sofort auf. Bei EA gibt es am Anfang nie einen. Jetzt hält ihn der Launcher wach (`StarterHold`), auch bei einem Start, dessen Weg schon bewiesen ist.
- Eine EA app, die noch von vorher offen war, zählte nicht als „hat den Start“, nach 15 s wäre es ein Fehlstart gewesen. Lief kein Prozess des Spiels, hat jetzt sie ihn (`StarterWait.gameSeen`).

Beenden und „läuft es noch?“ gehen weiter nach der ganzen Liste. Das alles gilt nur für diese zwei Launcher. Benannt sind nur Programme mit Beleg;
weitere Redirectors (GTA IV, RDR, GTA-Trilogie) kommen dazu, wenn ihr Name feststeht.

## 2. Installer und Updates

| | Rockstar | EA |
|---|---|---|
| Woher | Steam legt `Social-Club-Setup.exe` und `Rockstar-Games-Launcher.exe` in den Spielordner und startet sie einmal vor dem ersten Start [Mac 9.11.] | Steam legt `EAappInstaller.exe` in `__Installer\` [Recherche 1.3] |
| Was man sieht | Trotz `/s /t` Sprache, Bedingungen, Ordner, „Fertig“ [Recherche 2]. Am 9.11. liefen beide durch [Mac] | unbekannt |
| Updates | der Launcher selbst, beim Start | die EA app selbst, beim Start. Unter Wine lief sie danach wiederholt nicht mehr, zuletzt im Januar 2026 [Quelle 5] |

**Hinter dem Vorhang bleiben** Steams Skript, das Hochkommen des Launchers, stille Updates und die Übergabe ans Spiel. **Zu sehen sind** Fenster des Launchers ab 200 × 100, weil Nightforge nicht
lesen kann, was darin steht. Den Launcher vorher selbst still zu installieren (`/s /f` bei Rockstar) würde die Bedingungen für den Spieler annehmen: nicht vorgesehen.

## 3. Anmeldung

- **Wo:** im Fenster des Launchers, einem Chromium-Fenster. Beim ersten Mal wird das Steam-Konto verknüpft, bei Rockstar mit einem Code per E-Mail [Recherche 1.6].
- **Wie lange:** Rockstar nennt keine Frist. Offline geht nur, wer sich an diesem Rechner schon online mit „Remember me“ angemeldet hat [Quelle 6]. EA verlangt mindestens alle 30 Tage eine
  Anmeldung mit Internet und den Haken „Keep me signed in“ [Quelle 7]. Die Anmeldung liegt im Prefix; wird es neu angelegt, ist sie weg [Vermutung].
- **Was Nightforge nie sieht:** Eingaben, Kontonamen, Fensterinhalt. Es kennt Prozess, Größe und Nummer des Fensters (`GameProcesses.starterWindows`) [Code]. Bei EA über Epic
  stünde ein Einmal-Token in der Befehlszeile. `GameLog.redacted` streicht ihn schon, trotzdem darf keine solche Zeile je ins Protokoll [Code].
- **Wann der Vorhang aufgeht:** sobald der Launcher seit „Spielen“ läuft und ein Fenster zeigt. Er weicht unter das Fenster, gibt ihm die Tastatur und sagt „Rockstar Games Launcher fragt etwas“. Ist es zu,
  schließt er sich. B oder Esc führen jederzeit zurück. Grenzen: 3 min ohne Fenster, 30 min mit Fenster [Code, `StarterWait`].
- **Offen:** ein Startbild des Launchers löst dasselbe aus und blitzt kurz auf. Ob das stört, zeigt der erste Live-Test. Mit dem Controller geht nur der Zeiger; für den E-Mail-Code braucht es eine Tastatur.

## 4. Beenden

Heute [Code]: „Spiel beenden“ beendet alles, dessen Befehlszeile den Spielordner nennt, also auch Rockstars Launcher und Redirector. Endet das Spiel von selbst, läuft es für Nightforge weiter, bis der Launcher zu ist;
ohne Fenster kommt Nightforge nach 10 s trotzdem zurück (`GameStage.endsInBackground`). Beim Beenden von Nightforge wartet das Skript, solange noch ein Prozess den Spielordner nennt.

Das ist vorsichtig, und dabei bleibt es bis zum Live-Test. Danach in dieser Reihenfolge:

1. Das Spiel endet (`RDR2.exe` weg). Nightforge kommt zurück.
2. Der Launcher behält Zeit für seinen eigenen Abgleich der Spielstände. Wie lange er braucht, ist zu messen.
3. Bleibt er danach stehen, wird er gebeten zu schließen, nie hart beendet. Endet er mit einem Fehlercode, zeigt der Redirector einen Fehlerdialog [Recherche 2]; er kann auch in `SHUTDOWN_IN_PROGRESS`
   hängen, dann zählt Steam das Spiel weiter als laufend [Recherche 2].
4. Die EA app kommt nach dem Spiel von selbst wieder nach vorn [Recherche 4]. Der Vorhang muss sie verdecken.

Ein bekannter Rest: Hängt der Launcher ohne Fenster, sagt Nightforge nach 3 min „hat das Spiel nicht gestartet. Drück noch einmal auf Spielen“, der Redirector lebt aber noch, und das Spiel steht als laufend da. Dann hilft
„Spiel beenden“. Ob Nightforge das selbst tun darf, ohne ein Update des Launchers zu treffen, entscheidet der Live-Test.

## 5. Welche Spiele

| Spiel | Einzelspieler | Sicherheit |
|---|---|---|
| Red Dead Redemption 2 | ja, Profil `-fullscreen -vulkan` vorhanden | Launcher offen. Red Dead Online getrennt und nicht vorgesehen |
| GTA V Legacy, Enhanced | ja, wenn der Spieler BattlEye für die Story abschaltet. Rockstar sieht das vor [Quelle 8]. Nightforge schaltet es nie selbst ab | Legacy steht als „nur online gesperrt“ in der Liste; Enhanced ohne Eintrag (Thomas, 9./10.11.) |
| GTA IV, RDR, GTA-Trilogie, Max Payne 3, L.A. Noire | vermutlich | ungeprüft, Startkette nicht belegt |
| Die Sims 4 | ja | EA app offen; kein Cheat-Schutz bekannt [Recherche 4] |
| Mass Effect Legendary Edition, Dead Space, Star Wars Jedi, Titanfall 2 (Kampagne) | ja [Recherche 4] | ungeprüft |
| It Takes Two, Split Fiction, Dragon Age: The Veilguard | laufen ohne EA app [Recherche 4] | It Takes Two hat ein eigenes Profil |
| Battlefield 1, V, 2042, 6 · FC 25, FC 26 | **gesperrt**: EAs Cheat-Schutz auch in der Story | in der Profilliste, geprüft 30.12. |
| FC 24 (2195250) | laut Recherche ebenfalls EAs Cheat-Schutz | **fehlt in der Liste.** Sie wird erzeugt und signiert, darum hier nicht von Hand geändert |

`__Installer\installerdata.xml` steht auch in EA-Spielen, die die EA app nicht mehr brauchen. Das schadet nicht: Ohne einen Launcher, der seit „Spielen“ läuft, urteilt Nightforge 15 s später wie immer [Code, `handOverGap`].
Nur wenn nach „Spielen“ gar kein Prozess kommt, weder Spiel noch EA app, bleibt der Vorhang bei ihnen bis zu 20 s länger stehen [Code, `StarterHold`].

## 6. Stufen

| Stufe | Was | Aufwand | Ohne Konto | Braucht den Spieler |
|---|---|---|---|---|
| **0** | Erkennung, Warten, Vorhang (gebaut 30.12.) | klein | ja, fertig | – |
| **1** | Rockstars Launcher kommt hoch. Zuerst der Launcher so, wie er ist, dann DXVK für `Launcher.exe` und `SocialClubHelper.exe` über AppDefaults, dann eine neuere Engine | klein bis groß, je nach Ursache | die Varianten vorbereiten | ein Rockstar-Spiel auf Steam |
| **2** | Ende nach Abschnitt 4, „Läuft“ und „Zuletzt gespielt“ nur für das Spiel | mittel | Regeln und Tests | eine Runde mit Speichern und Beenden |
| **3** | EA über Steam: Protons Reparaturen vor dem Start, Rückkehr trotz EA-Fenster | mittel, dazu dauerhafte Pflege | Reparaturen gegen ein erfundenes Prefix | Sims 4 und ein EA-Konto |
| **4** | Rockstar über Epic | klein | nach Thomas' Entscheidung | ein Rockstar-Spiel auf Epic |
| **5** | EA über Epic, Sperre je Launcher aufheben | mittel | Teile | ein EA-Spiel auf Epic |

Stufe 2 berührt `GameOverlay.swift` und das Quit-Skript, also nach `claude/pause-05`.

## 7. Live-Test, kürzester Weg zuerst

Jeder Schritt entscheidet, ob der nächste lohnt.

1. **Rockstar, 5 min:** „Spielen“ bei einem Rockstar-Spiel aus Steam. Kommt ein Anmeldefenster? Weicht der Vorhang? Bricht der Launcher wie am 9.11. ab, ist hier Schluss: `launcher.log` (Documents\Rockstar Games\Launcher)
   ansehen, Kontonamen darin schwärzen, weiter mit Stufe 1.
2. Was sagt das kleine Fenster (332 × 134, gesehen am 10.11.)?
3. Nennt `Launcher.exe` in der Prozessliste den Spielordner mit abschließendem `\`? Wird dabei nur `RDR2.exe` bzw. `GTA5*.exe` als Spiel gezählt?
4. Der Spieler meldet sich an und verknüpft Steam. Kommt das Spiel ohne weiteren Klick?
5. Speichern, im Spiel beenden. Wie lange laufen Launcher und Redirector weiter? Ist der Spielstand in der Wolke?
6. Zweiter Start: Bleibt die Anmeldung, bleibt der Vorhang zu?
7. **EA, 15 min:** Sims 4 laden, „Spielen“. Zeichnet die EA app ihr Fenster? Dann 4 bis 6 wie oben.
8. Beenden mit „Spiel beenden“, einmal während der Launcher noch offen ist.

## Quellen

1. CodeWeavers-Forum, „Rockstar Games Launcher fails to initialize on CrossOver 26.3 (Apple M4 / macOS 27)“, zuletzt 26.10.2026: codeweavers.com/compatibility/crossover/forum/rockstar-games-launcher?msg=361171. Die Seite selbst wies den
   Abruf ab, gelesen sind Suchauszüge: Redirector, Argumente, Abbruch nach 4 bis 9 s, „Vorabversion läuft“.
2. EA, „Play The Sims 4 for free beginning October 18“ (2022): ea.com/news/play-the-sims-4-for-free-beginning-october-18. Nur Windows: Steams Katalog, App 1222670, gelesen 30.12.2026. EA selbst
   bietet auch eine Mac-Version an, über die EA app für den Mac; sie ist hier nicht betrachtet.
3. legendary, `core.py` (`get_origin_uri`) und `cli.py` (`_launch_third_party`), GitHub, gelesen 30.12.2026.
4. Proton, `steam_helper/steam.c`, Stand bc896217, gelesen 30.12.2026.
5. GamingOnLinux, Januar 2026: Proton Experimental behebt die EA app erneut.
6. Rockstar Support, Fehler 6000.80: support.rockstargames.com/articles/4hU6C8iiu2xAa9nYoaogdb.
7. EA-Hilfe, „Play games offline“: help.ea.com/en/articles/platforms/play-games-offline-ea-app.
8. Rockstar Support, BattlEye-FAQ: support.rockstargames.com/articles/1nenwhZlVrJY6CTFeSS2Fx.

Dazu `docs/recherche/launcher.md` (1.11.) und `docs/KOMPATIBILITAET-0.4.md`, Abschnitt 4. Überholt ist in der Recherche 1.8: GTA V Legacy ist nicht mehr ganz gesperrt.
