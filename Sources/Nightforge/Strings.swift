import Foundation

/// Display language, picked in Settings. `system` follows the macOS language order.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, english, german

    static let storageKey = "language"

    var id: String { rawValue }

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    /// `system` resolves to whichever of German or English comes first in the user's preferred languages.
    var resolved: AppLanguage {
        guard self == .system else { return self }
        for code in Locale.preferredLanguages {
            if code.hasPrefix("de") { return .german }
            if code.hasPrefix("en") { return .english }
        }
        return .english
    }

    var label: String {
        switch self {
        case .system: return L10n.t("System")
        case .english: return "English"
        case .german: return "Deutsch"
        }
    }
}

/// English strings are the keys; German is looked up from the table below.
enum L10n {
    static var locale: Locale {
        AppLanguage.current.resolved == .german ? Locale(identifier: "de_AT") : Locale(identifier: "en_US")
    }

    static func t(_ english: String) -> String {
        guard AppLanguage.current.resolved == .german else { return english }
        return german[english] ?? english
    }

    static func t(_ english: String, _ args: CVarArg...) -> String {
        String(format: t(english), locale: locale, arguments: args)
    }

    private static let german: [String: String] = [
        // Library
        "1 game": "1 Spiel",
        "%ld games": "%ld Spiele",
        "Rescan Library": "Bibliothek neu einlesen",
        "Restart Nightforge": "Nightforge neu starten",
        "Nightforge restarts in %ld s, once your game's cloud saves are through.": "Nightforge startet in %ld s neu, sobald die Cloud-Spielstände deines Spiels durch sind.",
        "Quit the game first, then restart Nightforge.": "Beende zuerst das Spiel, dann starte Nightforge neu.",
        "Quit the game first, then update Nightforge.": "Beende zuerst das Spiel, dann aktualisiere Nightforge.",
        "Wait until the game has moved, then update Nightforge.": "Warte, bis das Spiel verschoben ist, dann aktualisiere Nightforge.",
        "Ends Steam, Wine and everything else Nightforge runs in the background, then starts Nightforge again. Helps when something hangs.":
            "Beendet Steam, Wine und alles, was Nightforge im Hintergrund laufen lässt, und startet Nightforge dann neu. Hilft, wenn etwas hängt.",
        "Quit Nightforge": "Nightforge beenden",
        "Settings (⌘,)": "Einstellungen (⌘,)",
        "Last played": "Zuletzt gespielt",
        "Never": "Noch nie",
        "Play time": "Spielzeit",
        "Size": "Belegt",
        "Options for this game (O)": "Optionen für dieses Spiel (O)",
        "Show game folder in Finder": "Spielordner im Finder zeigen",
        "Play": "Spielen",
        "Launching …": "Startet …",
        "Options": "Optionen",
        "Select": "Auswählen",
        "Move": "Bewegen",
        "Something went wrong": "Etwas ist schiefgelaufen",

        // Steam store & Mac versions
        "View in Steam Store": "Im Steam-Store ansehen",
        "View in %@ Store": "Im %@-Store ansehen",
        "In the %@ Store": "Im %@-Store",
        "In the Stores": "In den Stores",
        "Also in the %@ Store": "Auch im %@-Store",
        "Also in the %@ Store · %@": "Auch im %@-Store · %@",
        "Search Epic Games in your browser": "Epic Games im Browser durchsuchen",
        "Price": "Preis",
        "Free": "Kostenlos",
        "Add for Free": "Kostenlos hinzufügen",
        "Add the free game": "Kostenloses Spiel hinzufügen",
        "%@ is free. Steam adds the game to your Steam library once: confirm the installation in the Steam window that opens next. After that, Nightforge starts it like any other game.": "%@ ist kostenlos. Steam fügt das Spiel einmal deiner Steam-Bibliothek hinzu: Bestätige dazu im Steam-Fenster, das sich gleich öffnet, die Installation. Danach startet Nightforge es wie jedes andere Spiel.",
        "Coming soon": "Demnächst",

        // Games the account doesn't own: their demo, the store, downloads Steam won't fetch (ROADMAP 2.6)
        "Play Demo": "Demo spielen",
        "Steam won't download %@: it isn't in your Steam library.": "Steam lädt %@ nicht herunter: Das Spiel ist nicht in deiner Steam-Bibliothek.",
        "Steam won't download this game: it isn't in your Steam library. Cancel the download to take the request back.": "Steam lädt dieses Spiel nicht herunter: Es ist nicht in deiner Steam-Bibliothek. Brich den Download ab, um die Anfrage zurückzunehmen.",
        "Nightforge takes the download request back from Steam. Nothing was downloaded.": "Nightforge nimmt die Download-Anfrage bei Steam zurück. Heruntergeladen wurde nichts.",
        "Download Demo": "Demo laden",
        "Free demo": "Kostenlose Demo",
        "Free demo – the full game isn't in your Steam library.": "Kostenlose Demo – das volle Spiel ist nicht in deiner Steam-Bibliothek.",
        "Full Game in Steam Store": "Vollversion im Steam-Store",
        "Add the free demo": "Kostenlose Demo hinzufügen",
        "%@ is free. Steam adds it to your Steam library once: confirm the installation in the Steam window that opens next. After that, Nightforge downloads and starts it like any other game.": "%@ ist kostenlos. Steam fügt die Demo einmal deiner Steam-Bibliothek hinzu: Bestätige dazu im Steam-Fenster, das sich gleich öffnet, die Installation. Danach lädt und startet Nightforge sie wie jedes andere Spiel.",

        // Performance
        "Frame limit": "FPS-Limit",
        "Off": "Aus",
        "MetalFX upscaling": "MetalFX-Hochskalierung",
        "On": "An",
        "Automatic (%@)": "Automatisch (%@)",
        "Automatic follows “Sharp & smooth” in Settings. The frame limit keeps frames even; MetalFX upscales the picture to full Retina sharpness (not with WineD3D) – set a lower resolution in the game for more FPS.":
            "Automatisch folgt „Schön & flüssig“ in den Einstellungen. Das FPS-Limit hält die Bilder gleichmäßig; MetalFX skaliert das Bild auf volle Retina-Schärfe hoch (nicht mit WineD3D) – für mehr FPS im Spiel eine niedrigere Auflösung wählen.",
        "Sharp & smooth": "Schön & flüssig",
        "Update to %@": "Auf %@ aktualisieren",
        "Updating …": "Wird aktualisiert …",
        "Installs the new version and restarts Nightforge. Your games and settings stay.":
            "Installiert die neue Version und startet Nightforge neu. Deine Spiele und Einstellungen bleiben.",
        "The update could not be downloaded. Check your internet connection.":
            "Das Update konnte nicht geladen werden. Prüfe deine Internetverbindung.",
        "The update download is damaged. Please try again.": "Der Update-Download ist beschädigt. Bitte versuch es noch einmal.",
        "The update isn't signed correctly, so it wasn't installed.":
            "Das Update ist nicht korrekt signiert und wurde deshalb nicht installiert.",
        "The update says it's Nightforge %@ but holds %@, so it wasn't installed.":
            "Das Update gibt sich als Nightforge %@ aus, enthält aber %@, und wurde deshalb nicht installiert.",
        "The update holds an older Nightforge than the one you have, so it wasn't installed.":
            "Das Update enthält ein älteres Nightforge als deines und wurde deshalb nicht installiert.",
        "An online list (game fixes, components or AppleGamingWiki's reports) wasn't signed by Nightforge, so it was left out. Nightforge keeps using the lists it has.":
            "Eine Online-Liste (Spielkorrekturen, Komponenten oder die Berichte aus dem AppleGamingWiki) war nicht von Nightforge signiert und wurde ausgelassen. Nightforge nutzt weiter die Listen, die es hat.",
        "An online list was older than the one Nightforge already has, so it was left out. Nightforge keeps the newer one.":
            "Eine Online-Liste war älter als die, die Nightforge schon hat, und wurde ausgelassen. Nightforge behält die neuere.",
        "Nightforge can't replace itself in this folder. Download the update from the release page instead.":
            "Nightforge kann sich in diesem Ordner nicht selbst ersetzen. Lade das Update stattdessen von der Release-Seite.",
        "Games fit": "Spiele passen",
        "exFAT: most games run": "exFAT: die meisten Spiele laufen",
        "FAT32: no files over 4 GB": "FAT32: keine Dateien über 4 GB",
        "Read-only": "nur lesbar",
        "Games on %@": "Spiele auf %@",
        "Forget Drive …": "Laufwerk vergessen …",
        "%@ on “%@” is back": "%@ auf „%@“ ist wieder da",
        "%ld games on “%@” are back": "%ld Spiele auf „%@“ sind wieder da",
        "One Epic game on “%@” is waiting for sign-in": "Ein Epic-Spiel auf „%@“ wartet auf die Anmeldung",
        "%ld Epic games on “%@” are waiting for sign-in": "%ld Epic-Spiele auf „%@“ warten auf die Anmeldung",
        "One GOG game on “%@” is waiting for sign-in": "Ein GOG-Spiel auf „%@“ wartet auf die Anmeldung",
        "%ld GOG games on “%@” are waiting for sign-in": "%ld GOG-Spiele auf „%@“ warten auf die Anmeldung",
        "One Mac game on “%@” is waiting for Steam for Mac": "Ein Mac-Spiel auf „%@“ wartet auf Steam für Mac",
        "%ld Mac games on “%@” are waiting for Steam for Mac": "%ld Mac-Spiele auf „%@“ warten auf Steam für Mac",
        "Set Up": "Einrichten",
        "“%@” plugged in": "„%@“ eingesteckt",
        "Prepare for Games": "Für Spiele vorbereiten",
        "“%@” is ready for games": "„%@“ ist bereit für Spiele",
        "“%@” couldn't be prepared: %@": "„%1$@“ konnte nicht vorbereitet werden: %2$@",
        "Not set up for games yet. Preparing adds a folder “Nightforge Games”; nothing on %@ is changed or erased.":
            "Noch nicht für Spiele eingerichtet. Beim Vorbereiten kommt ein Ordner „Nightforge Games“ dazu; auf %@ wird nichts verändert oder gelöscht.",
        "Connected through USB 2 – games load slowly from %@. A USB 3 port or cable is faster.":
            "Über USB 2 angeschlossen – Spiele laden von %@ langsam. Ein USB-3-Anschluss oder -Kabel ist schneller.",
        "Forget Drive": "Laufwerk vergessen",
        "Forget %@?": "%@ vergessen?",
        "Its games count as not installed afterwards and can be downloaded again, onto your Mac or another drive. They stay in your store libraries, nothing is deleted on your Mac, and saves in the Windows environment stay. Plugged in again later, %@ brings its games back without a download.":
            "Seine Spiele gelten danach als nicht installiert und lassen sich neu laden, auf deinen Mac oder ein anderes Laufwerk. Sie bleiben in deinen Store-Bibliotheken, auf deinem Mac wird nichts gelöscht, und Spielstände in der Windows-Umgebung bleiben. Steckst du %@ später wieder an, sind seine Spiele ohne Download wieder da.",
        "%@ is forgotten – its games can be downloaded again": "%@ ist vergessen – seine Spiele lassen sich neu laden",
        "%@ couldn't be forgotten: %@": "%1$@ konnte nicht vergessen werden: %2$@",
        "Nothing can be forgotten while a game runs or a download or move is under way – wait a moment.":
            "Solange ein Spiel läuft oder ein Download oder Umzug im Gang ist, lässt sich nichts vergessen – einen Moment bitte.",
        "%@ isn't connected. If it isn't coming back, download the game again: that forgets the copy there and installs it on your Mac or another drive.":
            "%@ ist nicht angeschlossen. Kommt es nicht wieder, lade das Spiel neu: Das vergisst die Kopie dort und installiert es auf deinem Mac oder einem anderen Laufwerk.",
        "Download Again": "Neu laden",
        "Downloads already running still need %@ of that.": "Laufende Downloads brauchen davon noch %@.",
        "%@ leaves little room": "%@ lässt wenig Platz",
        "After %@ and the downloads already running, about %@ stay free on your Mac. macOS slows down and can't update when it gets this low.":
            "Nach %@ und den schon laufenden Downloads bleiben auf deinem Mac etwa %@ frei. Bei so wenig Platz wird macOS langsam und kann sich nicht mehr aktualisieren.",
        "Make Room …": "Platz schaffen …",
        "Download Anyway": "Trotzdem laden",
        "Only %@ would stay free on this Mac.": "Auf diesem Mac blieben nur %@ frei.",
        "Make Room": "Platz schaffen",
        "Your Mac has only %@ free – macOS slows down and can't update when it runs this low.":
            "Dein Mac hat nur noch %@ frei – bei so wenig Platz wird macOS langsam und kann sich nicht aktualisieren.",
        "%@ has only %@ free.": "%1$@ hat nur noch %2$@ frei.",
        "This version of Nightforge needs macOS %@ or newer, and this Mac runs macOS %@. Nightforge stays on the version you have.":
            "Diese Version von Nightforge braucht macOS %@ oder neuer, und dieser Mac hat macOS %@. Nightforge bleibt auf der Version, die du hast.",
        "Nightforge runs from a protected place (macOS does that to an app opened straight from a download or a disk image), so it can't update itself. Drag Nightforge into the Applications folder, open it from there and update again.":
            "Nightforge läuft von einem geschützten Ort (macOS macht das bei einer App, die direkt aus dem Download oder aus einem Disk-Image geöffnet wird) und kann sich deshalb nicht selbst aktualisieren. Ziehe Nightforge in den Programme-Ordner, öffne es von dort und aktualisiere noch einmal.",
        "This game didn't start the usual way, so Nightforge now starts it another way, automatically.":
            "Dieses Spiel ist auf dem üblichen Weg nicht gestartet, deshalb startet Nightforge es jetzt automatisch anders.",
        "Starting again with %@ …": "Neuer Start mit %@ …",
        "Setting up .NET for the game …": ".NET wird für das Spiel eingerichtet …",
        "Starts through another launcher: %@. Under Wine its window can stay empty or fail to sign in; if the game doesn't come up, a problem report helps.":
            "Startet über einen weiteren Launcher: %@. Unter Wine kann dessen Fenster leer bleiben oder die Anmeldung scheitern; wenn das Spiel nicht kommt, hilft eine Problemmeldung.",
        "Draws some windows (sign-in, news) with Microsoft WebView2, which can stay empty on a Mac.":
            "Zeigt manche Fenster (Anmeldung, News) mit Microsoft WebView2, die auf dem Mac leer bleiben können.",
        "For games that draw through Vulkan, on the XDR display. Off by default: under Wine HDR mostly looks washed out.":
            "Für Spiele, die über Vulkan zeichnen, auf dem XDR-Display. Standardmäßig aus: Unter Wine wirkt HDR meist blass.",
        "%@ didn't start": "%@ ist nicht gestartet",
        "Report problem": "Problem melden",
        "Report problem …": "Problem melden …",
        "It ended right after starting, with every way Nightforge knows to start it. A problem report helps get it running – it opens on GitHub, filled in with what Nightforge found.":
            "Es hat sich direkt nach dem Start beendet, mit jedem Weg, den Nightforge kennt. Eine Problemmeldung hilft, es zum Laufen zu bringen – sie öffnet sich auf GitHub, schon ausgefüllt mit dem, was Nightforge herausgefunden hat.",
        "This game uses DirectX 12 only, which runs on a Mac in part at best.":
            "Dieses Spiel nutzt nur DirectX 12, das auf dem Mac bestenfalls teilweise läuft.",
        "Uses %@: online play with it doesn't work on a Mac, single player usually does.":
            "Nutzt %@: Online-Spiel damit geht auf dem Mac nicht, Einzelspieler meistens schon.",
        "Opens a problem report on GitHub, filled in with the game and its settings. GitHub gets that as the page opens; it's public only once you submit it. The error lines from the last start go on your clipboard, to paste if you want.":
            "Öffnet eine Problemmeldung auf GitHub, ausgefüllt mit dem Spiel und seinen Einstellungen. GitHub erhält das schon beim Öffnen der Seite, öffentlich wird sie erst, wenn du sie abschickst. Die Fehlerzeilen des letzten Starts legt Nightforge in die Zwischenablage, zum Einfügen, wenn du willst.",
        "This game uses %@. DXMT translates DirectX 10/11 straight to Metal and is usually faster; DXVK takes a detour through Vulkan and works with more games. Automatic switches by itself if a game doesn't start.":
            "Dieses Spiel nutzt %@. DXMT übersetzt DirectX 10/11 direkt in Metal und ist meist schneller; DXVK nimmt den Umweg über Vulkan und läuft mit mehr Spielen. Automatisch wechselt von selbst, wenn ein Spiel nicht startet.",
        "This game uses %@. DXVK is usually faster; WineD3D runs some older games DXVK can't. Automatic switches by itself if a game doesn't start.":
            "Dieses Spiel nutzt %@. DXVK ist meist schneller; WineD3D bringt manche ältere Spiele zum Laufen, die mit DXVK nicht gehen. Automatisch wechselt von selbst, wenn ein Spiel nicht startet.",
        "This game uses %@ and draws without a DirectX layer, so there's nothing to choose here.":
            "Dieses Spiel nutzt %@ und braucht keine DirectX-Übersetzung, hier gibt es also nichts auszuwählen.",
        "Advanced": "Erweitert",
        "CrossOver, Whisky and your own Wine": "CrossOver, Whisky und eigenes Wine",
        "Nightforge brings everything it needs. Fill this in only to also show games from CrossOver or Whisky bottles: leave Wine empty for CrossOver, or enter the path to the wine binary of Whisky or your own Wine.":
            "Nightforge bringt alles selbst mit. Nur ausfüllen, wenn auch Spiele aus CrossOver- oder Whisky-Bottles erscheinen sollen: Wine leer lassen für CrossOver, sonst den Pfad zur wine-Datei von Whisky oder deinem eigenen Wine eintragen.",
        "Most Windows games get Apple's MetalFX upscaling to full Retina sharpness and an even frame rate that fits your display (60 FPS on a 120 Hz screen). Older DirectX 9 games and Mac versions run as they are. Change it per game in its options.":
            "Die meisten Windows-Spiele bekommen Apples MetalFX-Hochskalierung auf volle Retina-Schärfe und eine gleichmäßige Bildrate passend zum Bildschirm (60 FPS auf einem 120-Hz-Display). Ältere DirectX-9-Spiele und Mac-Versionen laufen so, wie sie sind. Pro Spiel in dessen Optionen änderbar.",
        "Low Power Mode is on – games run much slower with it.": "Der Stromsparmodus ist an – Spiele laufen damit deutlich langsamer.",
        "Your Mac is very warm right now. Games run slower then.": "Dein Mac ist gerade sehr warm. Spiele laufen dann langsamer.",
        "The charger gives only %@ W – too little for games: the battery drains while you play. A stronger one helps.":
            "Das Netzteil liefert nur %@ W – zu wenig für Spiele: Beim Spielen entlädt sich der Akku. Ein stärkeres hilft.",
        "The battery drains although the Mac is plugged in – the charger is too weak for games.":
            "Der Akku entlädt sich, obwohl der Mac am Netzteil hängt – das Netzteil ist zu schwach für Spiele.",
        "Battery Settings": "Batterie-Einstellungen",
        "%@ also has a Mac version": "%@ hat auch eine Mac-Version",
        "%@ also has a Mac version of this game. Nightforge uses it once you own the game, if it runs on current Macs.":
            "%@ hat dieses Spiel auch als Mac-Version. Nightforge nutzt sie, sobald dir das Spiel gehört – wenn sie auf aktuellen Macs läuft.",
        "Blizzard's Mac games stay on this Mac: Battle.net can't install to external drives.": "Blizzards Mac-Spiele bleiben auf diesem Mac: Battle.net kann nicht auf externe Laufwerke installieren.",
        "Battle.net has to run and be signed in to start it: it needs internet.": "Battle.net muss laufen und angemeldet sein, damit es startet: Es braucht Internet.",
        "Battle.net installs and removes its games itself: do that in Battle.net.": "Battle.net installiert und entfernt seine Spiele selbst: Bitte dort erledigen.",
        "%@ can't start from Nightforge yet: start it in Battle.net.": "%@ startet noch nicht aus Nightforge: Bitte in Battle.net starten.",
        "%@ starts through Battle.net for Mac, which isn't on this Mac any more.": "%@ startet über Battle.net für den Mac, das auf diesem Mac nicht mehr da ist.",
        "Update in the Battle.net window": "Aktualisiere im Battle.net-Fenster",
        "Press Update in the Battle.net window. The game starts by itself afterwards.": "Drücke im Battle.net-Fenster auf Aktualisieren. Das Spiel startet danach von selbst.",
        "Update in Battle.net": "In Battle.net aktualisieren",
        "Update in Battle.net · %@": "In Battle.net aktualisieren · %@",
        "%@ isn't in Battle.net's list any more, so it didn't start.": "%@ steht nicht mehr in der Liste von Battle.net, darum ist es nicht gestartet.",
        "The update of %@ didn't finish. Press Play to try again.": "Das Update von %@ ist nicht fertig geworden. Drücke noch einmal auf Spielen.",
        "Battle.net didn't take the request.": "Battle.net hat die Anfrage nicht angenommen.",
        "Battle.net isn't signed in, so %@ didn't start. Sign in there and press Play again.": "Battle.net ist nicht angemeldet, darum ist %@ nicht gestartet. Melde dich dort an und drücke noch einmal auf Spielen.",
        "Battle.net didn't get ready, so %@ didn't start. Please try again.": "Battle.net ist nicht bereit geworden, darum ist %@ nicht gestartet. Bitte versuch es noch einmal.",
        "Battle.net couldn't start %@. Its window says why.": "Battle.net konnte %@ nicht starten. Sein Fenster sagt, warum.",
        "Battle.net called off the start of %@. Press Play again to try once more.": "Battle.net hat den Start von %@ abgebrochen. Drücke noch einmal auf Spielen, um es erneut zu versuchen.",
        "Battle.net closed before %@ started. Please try again.": "Battle.net wurde beendet, bevor %@ gestartet ist. Bitte versuch es noch einmal.",
        "Battle.net didn't start %@. Press Play in its window: Nightforge notices the game by itself.": "Battle.net hat %@ nicht gestartet. Drücke in seinem Fenster auf Spielen: Nightforge merkt das Spiel von selbst.",
        "Starting Battle.net …": "Battle.net startet …",
        "Sign in in the Battle.net window": "Melde dich im Battle.net-Fenster an",
        "Battle.net is waiting for you": "Battle.net wartet auf dich",
        "Blizzard's games start through Battle.net, which runs in the background.": "Blizzards Spiele starten über Battle.net, das im Hintergrund läuft.",
        "Battle.net needs you to sign in. Its window is open.": "Battle.net möchte, dass du dich anmeldest. Sein Fenster ist offen.",
        "Its window is open: answer there, or press Play in it.": "Sein Fenster ist offen: Antworte dort, oder drücke dort auf Spielen.",

        // Mac versions through Steam for Mac
        "Version": "Version",
        "Uses the Mac version": "Nutzt die Mac-Version",
        "Nightforge uses the Mac version of this game, made for Apple silicon – no Windows translation needed.":
            "Nightforge nutzt die Mac-Version dieses Spiels, gemacht für Apple Silicon – ganz ohne Windows-Übersetzung.",
        "Nightforge uses the Mac version of this game – no Windows translation needed. It's made for Intel Macs, so Rosetta runs it.":
            "Nightforge nutzt die Mac-Version dieses Spiels – ganz ohne Windows-Übersetzung. Sie ist für Intel-Macs gemacht, deshalb läuft sie über Rosetta.",
        "There's a Mac version of this game that runs without any Windows translation. Nightforge switches to it as soon as it's on your Mac – until then you play the Windows version.":
            "Von diesem Spiel gibt es eine Mac-Version, die ganz ohne Windows-Übersetzung läuft. Nightforge wechselt zu ihr, sobald sie auf deinem Mac ist – bis dahin spielst du die Windows-Version.",
        "Load Mac Version (%@)": "Mac-Version laden (%@)",
        "Load Mac Version": "Mac-Version laden",
        "Loading the Mac version … %ld %%": "Mac-Version wird geladen … %ld %%",
        "Preparing the Mac version …": "Mac-Version wird vorbereitet …",
        "Steam also has a Mac version, but the Windows version runs better, so Nightforge uses that.":
            "Steam hat auch eine Mac-Version, aber die Windows-Version läuft besser, deshalb nutzt Nightforge diese.",
        "Steam's Mac version of this game is too old for current Macs, so Nightforge uses the Windows version.":
            "Die Mac-Version dieses Spiels auf Steam ist zu alt für aktuelle Macs, deshalb nutzt Nightforge die Windows-Version.",
        "The Mac version didn't start, so Nightforge uses the Windows version. You can switch back in the game's options.":
            "Die Mac-Version ist nicht gestartet, deshalb nutzt Nightforge die Windows-Version. In den Optionen des Spiels kannst du zurückwechseln.",
        "The Windows version is still installed and takes %@.": "Die Windows-Version ist noch installiert und belegt %@.",
        "Remove …": "Entfernen …",
        "Remove": "Entfernen",
        "Remove the Windows version of %@?": "Windows-Version von %@ entfernen?",
        "Nightforge uses the Mac version of this game now. Removing the Windows version frees %@; you can switch back and download it again any time.":
            "Nightforge nutzt jetzt die Mac-Version dieses Spiels. Das Entfernen der Windows-Version gibt %@ frei; du kannst jederzeit zurückwechseln und sie wieder herunterladen.",
        "Mac runs Steam's native Mac version through Steam for Mac, without any Windows translation; its graphics settings are in the game itself. Windows runs the Windows version through Wine. Automatic takes the Mac version when it runs on current Macs.":
            "Mac startet die echte Mac-Version über Steam für Mac, ganz ohne Windows-Übersetzung; ihre Grafikeinstellungen findest du im Spiel selbst. Windows startet die Windows-Version über Wine. Automatisch nimmt die Mac-Version, wenn sie auf aktuellen Macs läuft.",
        "Mac runs Steam's native Mac version through Steam for Mac, without any Windows translation. Windows runs the Windows version through Wine. Automatic takes the Mac version when it runs on current Macs.":
            "Mac startet die echte Mac-Version über Steam für Mac, ganz ohne Windows-Übersetzung. Windows startet die Windows-Version über Wine. Automatisch nimmt die Mac-Version, wenn sie auf aktuellen Macs läuft.",
        "Steam for Mac": "Steam für Mac",
        "%@ has a Mac version. It runs without any Windows translation, so it usually looks and runs better. To get it, Nightforge sets up Valve's Steam for Mac – once, in a few minutes.":
            "%@ gibt es auch als Mac-Version. Sie läuft ganz ohne Windows-Übersetzung und sieht deshalb meist besser aus und läuft flüssiger. Dafür richtet Nightforge Valves Steam für Mac ein – einmalig, in wenigen Minuten.",
        "Downloading Steam for Mac": "Steam für Mac wird geladen",
        "You sign in in Steam's own window – Nightforge never sees your login. By installing you accept Valve's Steam Subscriber Agreement.":
            "Du meldest dich in Steams eigenem Fenster an – Nightforge sieht deine Anmeldedaten nie. Mit der Installation akzeptierst du Valves Steam-Nutzungsvertrag.",
        "Steam updates itself first, then asks you to sign in – with the QR code from the Steam app on your phone or with your password. Nightforge never sees your login.":
            "Steam aktualisiert sich zuerst selbst und fragt dann nach deiner Anmeldung – mit dem QR-Code aus der Steam-App auf deinem Handy oder mit deinem Passwort. Nightforge sieht deine Anmeldedaten nie.",
        "Use the Windows Version": "Windows-Version verwenden",
        "Set Up Steam for Mac": "Steam für Mac einrichten",
        "Starting Steam for Mac …": "Steam für Mac startet …",
        // Which Steam runs, and Steam for Mac in the first start (SteamSwitch, MacSteamPrep)
        "Saving to Steam Cloud …": "Spielstand geht in die Steam Cloud …",
        "The last game's save goes up to Steam Cloud first, so it's there wherever you play next.":
            "Der Spielstand des letzten Spiels geht zuerst in die Steam Cloud – so ist er da, egal wo du als Nächstes spielst.",
        "Steam asks you to sign in again – it does that every few months. Its window is open.":
            "Steam möchte, dass du dich neu anmeldest – das kommt alle paar Monate vor. Sein Fenster ist offen.",
        "Setting up Steam for Mac": "Steam für Mac wird eingerichtet",
        "Downloading Steam for Mac …": "Steam für Mac wird geladen …",
        "Steam for Mac updates itself …": "Steam für Mac aktualisiert sich …",
        "Steam for Mac updates itself: %@": "Steam für Mac aktualisiert sich: %@",
        "Ready – you sign in right after Steam": "Bereit – du meldest dich gleich nach Steam an",
        "Already signed in on this Mac": "Auf diesem Mac schon angemeldet",
        "Its sign-in window is open": "Sein Anmeldefenster ist offen",
        "Signed in": "Angemeldet",
        "Signed in with another account – left as it is": "Mit einem anderen Konto angemeldet – bleibt, wie es ist",
        "Not needed – none of your games has a Mac version": "Nicht nötig – keins deiner Spiele hat eine Mac-Version",
        "Later – the first time you play a Mac version": "Später – wenn du zum ersten Mal eine Mac-Version spielst",
        "Later": "Später",
        "If your games have Mac versions, a second code for Steam for Mac follows right after.":
            "Haben deine Spiele Mac-Versionen, kommt gleich danach ein zweiter Code für Steam für Mac.",
        "One more: this window is Steam for Mac. It gets the Mac version of 1 of your games – it runs without any Windows translation. Scan its QR code too.":
            "Noch einer: Dieses Fenster ist Steam für Mac. Es holt die Mac-Version von 1 deiner Spiele – sie läuft ganz ohne Windows-Übersetzung. Scanne auch diesen QR-Code.",
        "One more: this window is Steam for Mac. It gets the Mac versions of %ld of your games – they run without any Windows translation. Scan its QR code too.":
            "Noch einer: Dieses Fenster ist Steam für Mac. Es holt die Mac-Versionen von %ld deiner Spiele – sie laufen ganz ohne Windows-Übersetzung. Scanne auch diesen QR-Code.",
        "1 of them plays as its Mac version – without any Windows translation.":
            "1 davon läuft als Mac-Version – ganz ohne Windows-Übersetzung.",
        "%ld of them play as their Mac version – without any Windows translation.":
            "%ld davon laufen als Mac-Version – ganz ohne Windows-Übersetzung.",
        "1 has a Mac version – Nightforge sets it up the first time you play it.":
            "1 hat eine Mac-Version – Nightforge richtet sie ein, wenn du es zum ersten Mal spielst.",
        "%ld have a Mac version – Nightforge sets it up the first time you play one.":
            "%ld haben eine Mac-Version – Nightforge richtet sie ein, wenn du zum ersten Mal eins davon spielst.",
        "Controller": "Controller",
        "Full": "Voll",
        "Partial": "Teilweise",
        "Mouse & keyboard": "Maus & Tastatur",
        "Full controller support – playable from the couch": "Volle Controller-Unterstützung – spielbar von der Couch",
        "Partial controller support – some menus need a mouse or keyboard":
            "Teilweise Controller-Unterstützung – manche Menüs brauchen Maus oder Tastatur",
        "Made for mouse and keyboard": "Für Maus und Tastatur gemacht",
        "Signing in to Steam …": "Anmeldung bei Steam …",
        "%@ is still running and needs Steam. Steam can be signed in only once at a time, so quit the game first.":
            "%@ läuft noch und braucht Steam. Steam kann immer nur einmal angemeldet sein – beende das Spiel zuerst.",
        "Sign in in the Steam window": "Melde dich im Steam-Fenster an",
        "Steam for Mac could not be downloaded. Check your internet connection.":
            "Steam für Mac konnte nicht geladen werden. Prüfe deine Internetverbindung.",
        "The Steam for Mac download isn't signed by Valve, so it wasn't installed.":
            "Der Download von Steam für Mac ist nicht von Valve signiert und wurde deshalb nicht installiert.",
        "Steam for Mac could not be installed.": "Steam für Mac konnte nicht installiert werden.",
        "No games here yet": "Noch keine Spiele hier",
        "Nightforge shows the Steam games installed in your CrossOver bottles. Install Steam in a bottle, download a game there, then rescan your library.":
            "Nightforge zeigt die Steam-Spiele, die in deinen CrossOver-Bottles installiert sind. Installiere Steam in einer Bottle, lade dort ein Spiel herunter und lies die Bibliothek dann neu ein.",
        "Scanned: %@": "Durchsucht: %@",
        "Rescan": "Neu einlesen",
        "Choose Another Folder …": "Anderen Ordner wählen …",
        "Use This Folder": "Diesen Ordner verwenden",
        "Choose the folder that contains your bottles, or a single bottle.":
            "Wähle den Ordner mit deinen Bottles oder eine einzelne Bottle.",
        "min": "Min.",
        "hrs": "Std.",
        "hr": "Std.",

        // Game options
        "Performance HUD in game": "Leistungsanzeige im Spiel",
        "Shows frames per second, frame times and GPU load in the top left corner of the game.": "Zeigt Bilder pro Sekunde, Frametimes und GPU-Last oben links im Spiel.",
        "Launch Options": "Startparameter",
        "Program": "Programm",
        "Which of the game's programs starts. Automatic: %@.": "Welches Programm des Spiels startet. Automatisch: %@.",
        "D3DMetal draws its DirectX 12 version.": "D3DMetal zeichnet seine DirectX-12-Fassung.",
        "D3DMetal, Apple's own, runs it too.": "D3DMetal, Apples eigenes, kann es auch.",
        "e.g. -dx11 -skipintro": "z. B. -dx11 -skipintro",
        "Passed straight to the game at launch.": "Werden beim Start direkt an das Spiel übergeben.",
        "Cancel": "Abbrechen",
        "Save": "Sichern",

        // Settings
        "General": "Allgemein",
        "Language": "Sprache",
        "System": "System",
        "Library": "Bibliothek",
        "Bottles Folder": "Bottles-Ordner",
        "Choose …": "Wählen …",
        "After Launch": "Nach dem Start",
        "Quit launcher": "Launcher beenden",
        "Hide launcher": "Launcher ausblenden",
        "Keep open": "Offen lassen",

        // Setup
        "Preparing your Mac": "Mac wird vorbereitet",
        "Downloading the game engine": "Spiele-Engine wird geladen",
        "Setting up Windows environment": "Windows-Umgebung wird eingerichtet",
        "Installing Steam": "Steam wird installiert",
        "Signing in to Steam": "Bei Steam anmelden",
        "Welcome to Nightforge": "Willkommen bei Nightforge",
        "Connecting Steam": "Steam wird verbunden",
        "Nightforge plays your Windows games on this Mac – next, it sets up everything they need by itself in a few minutes, and you only sign in to Steam.":
            "Nightforge spielt deine Windows-Spiele auf diesem Mac – gleich richtet es in wenigen Minuten von selbst alles ein, was sie brauchen, und du meldest dich nur bei Steam an.",
        "Let's Go": "Loslegen",
        "Nightforge plays your Windows games on this Mac. Here's once more how your library runs on it.":
            "Nightforge spielt deine Windows-Spiele auf diesem Mac. Hier noch einmal, wie deine Bibliothek darauf läuft.",
        "Windows games need Rosetta from Apple. macOS asks for your password once to install it; by installing you accept Apple's Rosetta license.":
            "Windows-Spiele brauchen Rosetta von Apple. macOS fragt einmal nach deinem Passwort, um es zu installieren; mit der Installation akzeptierst du Apples Rosetta-Lizenz.",
        "Install Rosetta": "Rosetta installieren",
        "Rosetta is missing": "Rosetta fehlt",
        "Rosetta from Apple is missing on this Mac. Windows games need it.": "Auf diesem Mac fehlt Rosetta von Apple. Windows-Spiele brauchen es.",
        "Windows games can't run on this version of macOS: Rosetta, which they need, isn't available here.": "Windows-Spiele können auf dieser macOS-Version nicht laufen: Rosetta, das sie brauchen, gibt es hier nicht.",
        "Sign in in the Steam window – with the QR code from the Steam app on your phone or with your password. Nightforge never sees your login.":
            "Melde dich im Steam-Fenster an – mit dem QR-Code aus der Steam-App auf deinem Handy oder mit deinem Passwort. Nightforge sieht deine Anmeldedaten nie.",
        "Show Steam window again": "Steam-Fenster wieder zeigen",
        // The checklist's live lines (SetupDetail)
        "was already there": "war schon da",
        "in %ld s": "in %ld s",
        "in %ld min %ld s": "in %ld Min. %ld s",
        "Rosetta is there · %@ free": "Rosetta ist da · %@ frei",
        "%@ of %@": "%@ von %@",
        "Unpacking %@ …": "%@ wird entpackt …",
        "%@: %@": "%@: %@",
        "Wine %@ (CrossOver)": "Wine %@ (CrossOver)",
        "Graphics layers": "Grafik-Schichten",
        "Controller support": "Controller-Unterstützung",
        "Engine fixes (sound, stability)": "Engine-Verbesserungen (Ton, Stabilität)",
        "Creating Windows · %ld system files": "Windows wird angelegt · %ld Systemdateien",
        "Creating Windows …": "Windows wird angelegt …",
        "Setting up the graphics layers …": "Grafik-Schichten werden eingerichtet …",
        "Setting up the game environment …": "Spielumgebung wird eingerichtet …",
        "Downloading the Steam installer …": "Steam-Installer wird geladen …",
        "The Steam installer (%@) is running …": "Der Steam-Installer (%@) läuft …",
        "Steam is starting …": "Steam startet …",
        "Downloading Steam's update: %@": "Steams Update wird geladen: %@",
        "Steam looks for its update …": "Steam sucht nach seinem Update …",
        "Steam downloads update 1 of 2: %@": "Steam lädt Update 1 von 2: %@",
        "Steam downloads update 2 of 2, the 64-bit version: %@": "Steam lädt Update 2 von 2, die 64-Bit-Version: %@",
        "Steam downloads its update: %@": "Steam lädt sein Update: %@",
        "Steam installs update 1 of 2 …": "Steam installiert Update 1 von 2 …",
        "Steam installs update 2 of 2, the 64-bit version …": "Steam installiert Update 2 von 2, die 64-Bit-Version …",
        "Steam installs its update …": "Steam installiert sein Update …",
        "Update installed – Steam starts again …": "Update installiert – Steam startet neu …",
        "Steam starts for the first time …": "Steam startet zum ersten Mal …",
        "Steam's sign-in window opens next: scan its QR code with the Steam app on your phone – no typing.":
            "Gleich öffnet sich Steams Anmeldefenster: Scanne seinen QR-Code mit der Steam-App auf deinem Handy – ganz ohne Tippen.",
        "Try again": "Erneut versuchen",
        "Steam is connected": "Steam ist verbunden",
        "Install a game in Steam – it shows up here as soon as it's on your Mac.":
            "Installiere ein Spiel in Steam – es erscheint hier, sobald es auf deinem Mac ist.",
        "Open Steam": "Steam öffnen",
        "The game engine is incomplete. Please try again.": "Die Spiele-Engine ist unvollständig. Bitte versuch es noch einmal.",
        "The Windows environment could not be created.": "Die Windows-Umgebung konnte nicht erstellt werden.",
        "Steam could not be downloaded. Check your internet connection.": "Steam konnte nicht geladen werden. Prüfe deine Internetverbindung.",
        "Steam could not be installed.": "Steam konnte nicht installiert werden.",
        "Steam keeps stopping during its first start. Please try again.": "Steam bricht beim ersten Start immer wieder ab. Bitte versuch es noch einmal.",
        "its ID can't be used in a link": "seine Kennung lässt sich nicht in einem Link verwenden",
        "Wine's session can't be looked at just now, so the engine isn't changed under it. It's tried again at the next start.": "Wines Sitzung lässt sich gerade nicht ansehen, deshalb wird die Engine nicht unter ihr getauscht. Beim nächsten Start wird es noch einmal versucht.",

        // Downloads
        "Download": "Herunterladen",
        "up to %@": "bis zu %@",
        "Downloading … %ld %%": "Lädt … %ld %%",
        "Downloading in Battle.net · %ld %%": "Lädt in Battle.net · %ld %%",
        "Downloading in Battle.net": "Lädt in Battle.net",
        "Continue Download": "Weiter laden",
        "Not enough space: Steam needs %@ to download this game, your Mac has %@ free. Make some room, then continue.": "Zu wenig Speicherplatz: Steam braucht %@ für den Download, dein Mac hat %@ frei. Mach etwas Platz und lade dann weiter.",
        "There's still not enough space: Steam needs %@ for %@, your Mac has %@ free.": "Noch immer zu wenig Platz: Steam braucht %@ für %@, dein Mac hat %@ frei.",
        "Preparing download …": "Download wird vorbereitet …",

        "Confirm in the Steam window": "Bestätige im Steam-Fenster",
        "Setting up the game …": "Spiel wird eingerichtet …",
        "Steam is getting the game ready …": "Steam bereitet das Spiel vor …",
        "Steam installs what the game needs from Windows. Only the first time.": "Steam installiert, was das Spiel von Windows braucht. Nur beim ersten Mal.",
        "Restarting Steam …": "Steam wird neu gestartet …",
        "Steam starts its window again …": "Steam startet sein Fenster neu …",
        "Steam couldn't start %@.": "Steam konnte %@ nicht starten.",
        "Steam didn't respond, so %@ didn't start. Please try again.": "Steam hat nicht reagiert, deshalb ist %@ nicht gestartet. Bitte versuch es noch einmal.",
        "The Wine sandbox is switched on, but its helper is missing from Nightforge, so Windows programs don't start. Reinstall Nightforge or switch the sandbox off.":
            "Die Wine-Sandbox ist eingeschaltet, aber ihr Helfer fehlt in Nightforge. Deshalb starten keine Windows-Programme. Installiere Nightforge neu oder schalte die Sandbox aus.",
        "The Wine sandbox is switched on, but the Windows programs from before it are still running. Quit them, or restart the Mac, then start again.":
            "Die Wine-Sandbox ist eingeschaltet, aber die Windows-Programme von vorher laufen noch. Beende sie oder starte den Mac neu, dann starte noch einmal.",

        "No VR yet": "VR noch nicht",
        "VR controllers": "VR-Controller",
        "Doesn't run on a Mac": "Läuft nicht auf dem Mac",
        "Runs through %@": "Läuft über %@",
        "Runs through another launcher": "Läuft über einen anderen Launcher",
        "Nightforge can't start games from %@ yet.": "Nightforge kann Spiele aus %@ noch nicht starten.",
        "Nightforge can't start games from this launcher yet.": "Nightforge kann Spiele aus diesem Launcher noch nicht starten.",
        "Nightforge can't start games from another launcher yet.": "Nightforge kann Spiele aus einem anderen Launcher noch nicht starten.",
        "Nightforge plays it on GeForce Now, NVIDIA's cloud gaming (own NVIDIA account; free sessions last an hour).":
            "Nightforge spielt es auf GeForce Now, NVIDIAs Cloud-Gaming (eigener NVIDIA-Account; kostenlose Sitzungen dauern eine Stunde).",
        "Nightforge can't start it from its launcher, so it runs on NVIDIA's servers and streams to your Mac – with the copy you own.":
            "Nightforge kann es nicht über seinen Launcher starten, darum läuft es auf NVIDIAs Servern und wird auf deinen Mac gestreamt – mit der Kopie, die dir gehört.",
        "This game's anti-cheat (%@) stops it on a Mac: it needs Windows itself, and getting around it would get your account banned.":
            "Der Anti-Cheat dieses Spiels (%@) verhindert es auf dem Mac: Er braucht Windows selbst, und ihn zu umgehen würde deinen Account sperren lassen.",
        "Nightforge plays it on GeForce Now, NVIDIA's cloud gaming, with your Steam copy (own NVIDIA account; free sessions last an hour).":
            "Nightforge spielt es über GeForce Now, NVIDIAs Cloud-Gaming, mit deinem Steam-Spiel (eigenes NVIDIA-Konto; kostenlos je eine Stunde).",
        "Play on GeForce Now": "Über GeForce Now spielen",
        "Plays on": "Läuft über",
        "Plays on GeForce Now – its anti-cheat doesn't run on a Mac": "Läuft über GeForce Now – sein Anti-Cheat läuft nicht auf dem Mac",
        "Play %@ on GeForce Now?": "%@ über GeForce Now spielen?",
        "Continue to GeForce Now": "Weiter zu GeForce Now",
        "Its anti-cheat doesn't run on a Mac, so it runs on NVIDIA's servers and streams to your Mac – with the copy you own on Steam.":
            "Sein Anti-Cheat läuft nicht auf dem Mac, deshalb läuft das Spiel auf NVIDIAs Servern und wird auf deinen Mac gestreamt – mit deinem Steam-Spiel.",
        "It doesn't start on a Mac yet, so it runs on NVIDIA's servers and streams to your Mac – with the copy you own on Steam.":
            "Es startet auf dem Mac noch nicht, deshalb läuft das Spiel auf NVIDIAs Servern und wird auf deinen Mac gestreamt – mit deinem Steam-Spiel.",
        "The first time, sign in to GeForce Now with an NVIDIA account and link Steam there. Free play lasts an hour at a time, with ads and a queue; GeForce Now's paid plans lift that. GeForce Now forgets the game while you sign in: afterwards, press Play on GeForce Now here once more.":
            "Beim ersten Mal meldest du dich bei GeForce Now mit einem NVIDIA-Konto an und verknüpfst dort Steam. Kostenlos geht es je eine Stunde, mit Werbung und Warteschlange; die Bezahl-Tarife von GeForce Now heben das auf. Beim Anmelden vergisst GeForce Now das Spiel: Klick danach hier noch einmal auf „Über GeForce Now spielen“.",
        "Anti-cheat stops this game on a Mac": "Anti-Cheat verhindert dieses Spiel auf dem Mac",
        // A game that doesn't start on a Mac yet (profile field "notYet"; each reason is a key of its own)
        "Doesn't start on a Mac yet": "Startet auf dem Mac noch nicht",
        "Doesn't start on a Mac yet: %@": "Startet auf dem Mac noch nicht: %@",
        "Plays on GeForce Now – it doesn't start on a Mac yet": "Läuft über GeForce Now – startet auf dem Mac noch nicht",
        "Playable on GeForce Now instead.": "Stattdessen auf GeForce Now spielbar.",
        "Play Anyway": "Trotzdem starten",
        "Overwatch hangs at the start in Nightforge (no window). Nightforge is looking into why.":
            "Overwatch hängt bei Nightforge noch beim Start (kein Bild). Nightforge untersucht die Ursache.",
        "VR game. Nightforge can't use a headset yet.": "VR-Spiel. Nightforge kann die Brille noch nicht ansteuern.",

        // Search & library
        "Search": "Suchen",
        "Search (⌘F)": "Suchen (⌘F)",
        "Clear search": "Suche löschen",
        "%ld of %ld games": "%ld von %ld Spielen",
        "%ld of 1 game": "%ld von 1 Spiel",
        "Settings": "Einstellungen",
        "Settings …": "Einstellungen …",
        "Only needed to also show games from your own bottles.": "Nur nötig, wenn auch Spiele aus deinen eigenen Bottles erscheinen sollen.",
        "Bottle": "Bottle",
        "No games match “%@”": "Keine Spiele zu „%@“",
        "Whole library (L)": "Ganze Bibliothek (L)",
        "Back to the game (L)": "Zurück zum Spiel (L)",
        "Installed": "Installiert",
        "Downloading": "Wird geladen",
        "In your library": "In deiner Bibliothek",
        "Open": "Öffnen",
        "Back": "Zurück",
        // Library header, as in the design: search with an example, the scan, how fresh the library is
        "Search – try “rdr2” or “bg3”": "Suchen – z. B. „rdr2“ oder „bg3“",
        "Scanning …": "Wird eingelesen …",
        "up to date just now": "gerade eben aktualisiert",
        "up to date %ld min ago": "aktuell vor %ld Min.",
        "up to date %ld h ago": "aktuell vor %ld Std.",
        "up to date since yesterday": "aktuell seit gestern",
        "up to date %ld days ago": "aktuell vor %ld Tagen",

        // Uninstall
        "Uninstall": "Deinstallieren",
        "Uninstall …": "Deinstallieren …",
        "Uninstall %@?": "%@ deinstallieren?",
        "Uninstalling …": "Wird deinstalliert …",
        "Cancel Download": "Download abbrechen",
        "Cancel the download of %@?": "Download von %@ abbrechen?",
        "Keep": "Behalten",
        "This removes the game from your Mac and frees %@. It stays in your Steam library, so you can download it again any time. Saves in the Steam Cloud are kept.":
            "Das Spiel wird von deinem Mac entfernt und gibt %@ frei. Es bleibt in deiner Steam-Bibliothek, du kannst es jederzeit wieder herunterladen. Spielstände in der Steam Cloud bleiben erhalten.",
        "The part downloaded so far is deleted. You can start the download again any time.":
            "Der bisher geladene Teil wird gelöscht. Du kannst den Download jederzeit neu starten.",
        "%@ could not be uninstalled: %@": "%@ konnte nicht deinstalliert werden: %@",
        "still there in %@: %@": "noch da in %@: %@",

        "Running": "Läuft",
        "Running – switch to game": "Läuft – zum Spiel wechseln",
        "Switch to Game": "Zum Spiel wechseln",

        "Automatic": "Automatisch",
        "Graphics": "Grafik",
        "How DirectX 10/11 reaches the Mac's graphics. DXMT translates straight to Metal and is usually faster; DXVK takes a detour through Vulkan and works with more games.":
            "Wie DirectX 10/11 zur Grafik des Mac kommt. DXMT übersetzt direkt nach Metal und ist meist schneller; DXVK nimmt den Umweg über Vulkan und läuft mit mehr Spielen.",

        "Performance HUD in games": "Leistungsanzeige in Spielen",
        "Shows frames per second and frame times while you play. Can also be switched in Nightforge's menu during a game; depending on the game it changes at once or from the next start.":
            "Zeigt Bilder pro Sekunde und Frametimes beim Spielen. Lässt sich auch im Spiel in Nightforges Menü schalten; je nach Spiel wirkt es sofort oder ab dem nächsten Start.",

        "Game Mode": "Spielmodus",
        "Gives games priority on the CPU and graphics and halves Bluetooth latency for controllers and headphones. Turn it off if a game's sound crackles.":
            "Gibt Spielen Vorrang bei CPU und Grafik und halbiert die Bluetooth-Latenz für Controller und Kopfhörer. Schalte ihn aus, wenn der Ton eines Spiels knackt.",

        // Navigation
        "Home": "Startseite",
        "Sections": "Bereiche",
        "Home – what you play (L)": "Startseite – was du spielst (L)",
        "Details": "Details",
        "Details (I)": "Details (I)",
        "Back (Esc)": "Zurück (Esc)",
        "Back to Home": "Zurück zur Startseite",
        "Back to the library": "Zurück zur Bibliothek",
        "All games": "Alle Spiele",
        "Free on Epic": "Gratis bei Epic",
        "Free until %@": "Gratis bis %@",
        "Next: %@": "Danach: %@",
        "a surprise game": "ein Überraschungsspiel",
        "Open in Epic Store": "Im Epic Store öffnen",
        "Next week": "Nächste Woche",
        "Free soon": "Demnächst gratis",
        "Free from %@": "Ab %@",
        "All %ld games": "Alle %ld Spiele",
        "Your game": "Dein Spiel",
        "1 in your library": "1 in deiner Bibliothek",
        "%ld in your library": "%ld in deiner Bibliothek",
        "All games, %ld in your library": "Alle Spiele, %ld in deiner Bibliothek",
        "Everything in your library – installed or not – in one place.":
            "Alles aus deiner Bibliothek – installiert oder nicht – an einem Ort.",
        "Open Library": "Bibliothek öffnen",
        "%@ – click again for details": "%@ – noch einmal klicken für Details",
        "Tested on %@": "Getestet auf %@",

        "Continue playing": "Weiterspielen",
        "Pinned, then what you played lately": "Angeheftet, dann was du zuletzt gespielt hast",

        // Settings tabs
        "Stores": "Stores",
        "About": "Über",
        "No controller connected.": "Kein Controller verbunden.",
        "Controller battery": "Akku des Controllers",
        "Connected · works in Nightforge and in games with controller support":
            "Verbunden · funktioniert in Nightforge und in Spielen mit Controller-Unterstützung",
        "Pair a Controller …": "Controller koppeln …",
        "PlayStation: hold PS and Create until the light flashes. Xbox: hold the pair button on top until the logo flashes. Nintendo: hold the sync button. Then choose it in the Bluetooth settings.":
            "PlayStation: PS und Create halten, bis das Licht blinkt. Xbox: die Kopplungstaste oben halten, bis das Logo blinkt. Nintendo: die Sync-Taste halten. Dann in den Bluetooth-Einstellungen auswählen.",
        "Button labels": "Tastensymbole",
        "Open Nightforge with the controller's button": "Nightforge mit der Controller-Taste öffnen",
        "Works – a short press goes to Home here, in a game it's macOS's": "Funktioniert – ein kurzer Druck führt hier zur Startseite, im Spiel gehört sie macOS",
        "Hold the PS or Xbox button to open Nightforge, press it briefly to go to Home while Nightforge is in front. Set up once: first in System Settings, then macOS asks whether Nightforge may have the button.": "PS- oder Xbox-Taste lange drücken öffnet Nightforge, kurz drücken führt zur Startseite, solange Nightforge vorn ist. Einmal einrichten: zuerst in den Systemeinstellungen, dann fragt macOS, ob Nightforge die Taste verwenden darf.",
        "More": "Mehr",
        "Add to Applications": "Zu den Programmen hinzufügen",
        "Like my controller": "Wie mein Controller",
        "No account. No telemetry. No background service.": "Kein Konto. Keine Telemetrie. Kein Hintergrunddienst.",
        "Nightforge sends nothing by itself. A problem report opens on GitHub, filled in with the game and its settings – GitHub gets that as the page opens, it's public only once you submit it. Error lines stay on your clipboard until you paste them.":
            "Nightforge sendet nichts von selbst. Ein Problembericht öffnet sich ausgefüllt auf GitHub, mit dem Spiel und seinen Einstellungen – GitHub erhält das schon beim Öffnen, öffentlich wird er erst, wenn du ihn abschickst. Fehlerzeilen bleiben in deiner Zwischenablage, bis du sie einfügst.",
        "Nightforge %@": "Nightforge %@",
        "Nightforge is free software under the GPL-3.0. It stands on these projects – thank you to everyone behind them. Their licence files ship inside the app.":
            "Nightforge ist freie Software unter der GPL-3.0. Es baut auf diesen Projekten auf – danke an alle, die dahinterstehen. Ihre Lizenzdateien liegen in der App.",
        "Built on": "Gebaut auf",
        "Show Licence Files": "Lizenzdateien zeigen",
        "Fixes for single games": "Korrekturen für einzelne Spiele",
        "Which games' anti-cheat runs where": "Welches Anti-Cheat wo läuft",
        "Anti-cheat and launchers by file name": "Anti-Cheat und Starter nach Dateinamen",
        "Wine with controller support": "Wine mit Controller-Unterstützung",
        "Wine with DXMT": "Wine mit DXMT",
        "Runs Windows games on the Mac": "Lässt Windows-Spiele auf dem Mac laufen",
        "DirectX 12 on Metal (Apple)": "DirectX 12 auf Metal (Apple)",
        // Apple's D3DMetal: the question, the import, the line in Settings
        "Set Up DirectX 12": "DirectX 12 einrichten",
        "Setting Up DirectX 12": "DirectX 12 wird eingerichtet",
        "Download from Apple": "Bei Apple laden",
        "DirectX 12 isn't set up": "DirectX 12 ist nicht eingerichtet",
        "%@ needs Apple's D3DMetal to start on a Mac, even though it draws another way.":
            "%@ braucht Apples D3DMetal, um auf dem Mac zu starten, auch wenn es anders zeichnet.",
        "%@ needs Apple's D3DMetal to start on a Mac. Without it the game doesn't start – set it up in Settings.":
            "%@ braucht Apples D3DMetal, um auf dem Mac zu starten. Ohne startet das Spiel nicht – richte es in den Einstellungen ein.",
        "%@ draws with DirectX 12, which a Mac runs through Apple's D3DMetal.":
            "%@ zeichnet mit DirectX 12, das ein Mac über Apples D3DMetal ausführt.",
        "DirectX 12 games run on a Mac through Apple's D3DMetal.": "DirectX-12-Spiele laufen auf dem Mac über Apples D3DMetal.",
        "D3DMetal is Apple's software, from the Game Porting Toolkit. Apple's licence lets you use it only for developing, testing or evaluating video games, on Apple hardware, and lets Nightforge pass it on only because Nightforge is free and non-commercial. By going on you accept Apple's licence. Nightforge asks this once.":
            "D3DMetal ist Apples Software, aus dem Game Porting Toolkit. Apples Lizenz erlaubt, es nur zum Entwickeln, Testen oder Bewerten von Spielen zu nutzen, auf Apple-Geräten, und erlaubt Nightforge die Weitergabe nur, weil Nightforge kostenlos und nicht kommerziell ist. Wenn du weitermachst, akzeptierst du Apples Lizenz. Nightforge fragt das nur einmal.",
        "Read Apple's Licence": "Apples Lizenz lesen",
        "Nightforge's own download of D3DMetal isn't available at the moment.":
            "Nightforges eigener Download von D3DMetal ist im Moment nicht verfügbar.",
        "Download from Apple and Import": "Bei Apple laden und importieren",
        "Download from Nightforge": "Von Nightforge laden",
        "Apple's download page is open in your browser. Sign in with your Apple Account and download the Game Porting Toolkit – the .dmg file. Nightforge notices it in your Downloads folder and asks you before importing it.":
            "Apples Download-Seite ist in deinem Browser geöffnet. Melde dich mit deiner Apple-Kennung an und lade das Game Porting Toolkit herunter – die .dmg-Datei. Nightforge bemerkt sie in deinem Downloads-Ordner und fragt dich, bevor es sie importiert.",
        "Waiting for the download …": "Warte auf den Download …",
        "Choose File …": "Datei wählen …",
        "Open Apple's Page Again": "Apples Seite noch einmal öffnen",
        "Downloading D3DMetal … %ld %%": "D3DMetal wird geladen … %ld %%",
        "Setting up D3DMetal …": "D3DMetal wird eingerichtet …",
        "Importing %@ …": "%@ wird importiert …",
        "Nothing arrived in your Downloads folder within half an hour. Try again once the download is done, or choose the file yourself.":
            "Innerhalb einer halben Stunde ist nichts in deinem Downloads-Ordner angekommen. Versuch es noch einmal, wenn der Download fertig ist, oder wähle die Datei selbst aus.",
        "Choose the Game Porting Toolkit you downloaded from Apple (the .dmg file, or the folder it opens to).":
            "Wähle das Game Porting Toolkit, das du bei Apple geladen hast (die .dmg-Datei oder den Ordner, in den sie sich öffnet).",
        "DirectX 12 is ready": "DirectX 12 ist bereit",
        "D3DMetal %@ is ready for the games that allow it": "D3DMetal %@ ist bereit für die Spiele, die es zulassen",
        "D3DMetal %@ is a beta. Nightforge only uses it beside the finished version: import Apple's toolkit %@ first.":
            "D3DMetal %@ ist eine Vorabversion. Nightforge nutzt sie nur neben der fertigen Version. Importiere zuerst Apples Toolkit %@.",
        "D3DMetal %@ for the games that allow it": "D3DMetal %@ für die Spiele, die es zulassen",
        "D3DMetal 4": "D3DMetal 4",
        "Allow": "Zulassen",
        "Allowed": "Zugelassen",
        "Apple's D3DMetal %@ instead of %@ for this game. Steam starts again when you switch between a game with it and one without.":
            "Apples D3DMetal %@ statt %@ für dieses Spiel. Steam startet neu, wenn du zwischen einem Spiel mit und einem ohne wechselst.",
        "D3DMetal is ready and goes into the engine once no game is running. Close the game, then press Play again.":
            "D3DMetal ist bereit und kommt in die Engine, sobald kein Spiel mehr läuft. Beende das Spiel und klick dann noch einmal auf „Spielen“.",
        "D3DMetal didn't go into the engine. What was there before is still there. A problem report from the game's page helps.":
            "D3DMetal ist nicht in die Engine gekommen. Was vorher da war, ist noch da. Ein Problembericht von der Seite des Spiels hilft.",
        "D3DMetal couldn't be set up. Check your internet connection and try again.":
            "D3DMetal konnte nicht eingerichtet werden. Prüfe deine Internetverbindung und versuch es noch einmal.",
        "%@ needs DirectX 12, which runs through Apple's D3DMetal. Without it the game doesn't start – set it up in Settings.":
            "%@ braucht DirectX 12, das auf dem Mac über Apples D3DMetal läuft. Ohne startet das Spiel nicht – richte es in den Einstellungen ein.",
        "Not set up": "Nicht eingerichtet",
        "Set up": "Eingerichtet",
        "D3DMetal %@": "D3DMetal %@",
        "D3DMetal %@, from Nightforge": "D3DMetal %@, von Nightforge",
        "D3DMetal %@, imported from Apple": "D3DMetal %@, von Apple importiert",
        "Change DirectX 12": "DirectX 12 ändern",
        "Set up now: %@.": "Eingerichtet ist jetzt: %@.",
        "That is a beta. Apple's finished version is %@ – you can set it up here.":
            "Das ist eine Beta. Apples fertige Version ist %@ – hier kannst du sie einrichten.",
        "A new one replaces it only once it is complete and checked.":
            "Eine neue ersetzt sie erst, wenn sie vollständig und geprüft ist.",
        "This is a beta. Apple's finished version, %@, is under Change ….":
            "Das ist eine Beta. Apples fertige Version, %@, gibt es unter „Ändern …“.",
        "“%@” in your Downloads folder looks like Apple's Game Porting Toolkit. Import it?":
            "„%@“ in deinem Downloads-Ordner sieht nach Apples Game Porting Toolkit aus. Importieren?",
        "Import": "Importieren",
        "Download a New One from Apple": "Neu bei Apple laden",
        "Set Up the Finished D3DMetal …": "Fertiges D3DMetal einrichten …",
        "This game ran on a D3DMetal beta (%@). Apple's finished version, %@, may start it.":
            "Dieses Spiel lief auf einer D3DMetal-Beta (%@). Apples fertige Version, %@, startet es vielleicht.",
        "Remove D3DMetal?": "D3DMetal entfernen?",
        "Removing D3DMetal": "D3DMetal wird entfernt",
        "Removing D3DMetal …": "D3DMetal wird entfernt …",
        "D3DMetal comes off this Mac: Nightforge deletes its copies of Apple's files. DirectX 12 games don't start until you set it up again.":
            "D3DMetal verschwindet von diesem Mac: Nightforge löscht seine Kopien von Apples Dateien. DirectX-12-Spiele starten erst wieder, wenn du es neu einrichtest.",
        "A game is running. Close it, then remove D3DMetal.": "Ein Spiel läuft. Beende es und entferne D3DMetal dann.",
        "D3DMetal is removed": "D3DMetal ist entfernt",
        "Set Up …": "Einrichten …",
        "DirectX 12 (Apple's D3DMetal)": "DirectX 12 (Apples D3DMetal)",
        "DirectX 12 games run through Apple's D3DMetal, which Nightforge sets up when you say so – at the first game that needs it, or here.":
            "DirectX-12-Spiele laufen über Apples D3DMetal. Nightforge richtet es ein, wenn du es sagst – beim ersten Spiel, das es braucht, oder hier.",
        "This isn't Apple's Game Porting Toolkit: Nightforge found no D3DMetal in it.":
            "Das ist nicht Apples Game Porting Toolkit: Nightforge hat darin kein D3DMetal gefunden.",
        "Apple didn't sign this D3DMetal, so Nightforge doesn't use it.":
            "Dieses D3DMetal ist nicht von Apple signiert, deshalb nutzt Nightforge es nicht.",
        "Nightforge doesn't know D3DMetal %@ yet, so it can't check the toolkit's Windows files and doesn't import it. Apple's toolkit %@ can be imported.":
            "Nightforge kennt D3DMetal %@ noch nicht, kann die Windows-Dateien des Toolkits also nicht prüfen und importiert es nicht. Apples Toolkit %@ lässt sich importieren.",
        "The Windows files in this toolkit aren't the ones Apple ships with D3DMetal %@, so Nightforge doesn't import it. Download it from Apple again.":
            "Die Windows-Dateien in diesem Toolkit sind nicht die, die Apple mit D3DMetal %@ ausliefert, deshalb importiert Nightforge es nicht. Lade es noch einmal bei Apple herunter.",
        "Nightforge couldn't open this download. Try downloading it again.":
            "Nightforge konnte diesen Download nicht öffnen. Lade ihn noch einmal herunter.",
        "Nightforge couldn't copy D3DMetal. Check that your Mac has room.":
            "Nightforge konnte D3DMetal nicht kopieren. Prüfe, ob auf deinem Mac genug Platz ist.",
        "DirectX 10 and 11 on Metal": "DirectX 10 und 11 auf Metal",
        "DirectX 9 to 11 on Vulkan": "DirectX 9 bis 11 auf Vulkan",
        "Vulkan on Metal": "Vulkan auf Metal",
        "DirectX 9 on Vulkan, with KosmicKrisp": "DirectX 9 auf Vulkan, mit KosmicKrisp",
        "Vulkan on Metal, for DirectX 9 games": "Vulkan auf Metal, für DirectX-9-Spiele",
        "Installs what games need from Windows": "Installiert, was Spiele von Windows brauchen",
        "Unpacks Windows installers": "Entpackt Windows-Installer",
        "Tool": "Werkzeug",

        "The download is done.": "Der Download ist fertig.",
        "Open when you log in": "Beim Anmelden öffnen",
        "Nightforge is there as soon as the Mac is. macOS tells you once that it's set.": "Nightforge ist da, sobald der Mac da ist. macOS weist einmal darauf hin.",
        "Confirm in System Settings …": "In den Systemeinstellungen bestätigen …",
        "Put the Mac to sleep": "Mac schlafen legen",
        "Put the Mac to sleep?": "Mac schlafen legen?",
        "Sleep": "Schlafen",
        "Quit": "Beenden",
        "Quit Nightforge?": "Nightforge beenden?",
        "Restart Nightforge?": "Nightforge neu starten?",
        "Power": "Ein/Aus",
        "Power (M)": "Ein/Aus (M)",
        "A download is running and keeps the Mac awake.": "Ein Download läuft, der Mac bleibt so lange wach.",
        "It wakes with a key, the lid or the trackpad.": "Wach wird er mit Taste, Deckel oder Trackpad.",
        "Steam finishes its download first, then shuts down.": "Steam lädt erst zu Ende und fährt dann herunter.",
        "Steam shuts down as usual.": "Steam fährt danach wie gewohnt herunter.",
        "Steam shuts down as usual, then Nightforge opens again.": "Steam fährt wie gewohnt herunter, danach öffnet sich Nightforge wieder.",
        "Keep the Mac awake": "Mac wach halten",
        "Plugged in, the Mac stays awake this long after the last input, so the controller finds it ready. The screen may still go dark. Never on battery.": "Am Netzteil bleibt der Mac so lange nach der letzten Eingabe wach, damit der Controller ihn bereit findet. Der Bildschirm darf trotzdem ausgehen. Auf Akku nie.",
        "Let it sleep as usual": "Schlafen wie gewohnt",
        "1 hour": "1 Stunde",
        "%ld hours": "%ld Stunden",
        "%ld minutes": "%ld Minuten",
        "Nightforge keeps the Mac awake for a while, as set in its settings": "Nightforge hält den Mac eine Weile wach, wie in seinen Einstellungen gewählt",
        "Notify me when downloads finish": "Mitteilung, wenn Downloads fertig sind",
        "A macOS notification with a Play button while Nightforge is in the background. Your last five games are in the Dock menu, too.":
            "Eine macOS-Mitteilung mit „Spielen“-Knopf, während Nightforge im Hintergrund ist. Deine letzten fünf Spiele stehen auch im Dock-Menü.",

        "Accessibility": "Bedienungshilfen",
        "Reduce motion": "Bewegung reduzieren",
        "No zoom on covers, no sliding – plain cross-fades. Follows “Reduce motion” in macOS until you change it here.":
            "Kein Zoom auf Covern, kein Gleiten – nur Überblenden. Folgt „Bewegung reduzieren“ in macOS, bis du es hier änderst.",
        "Larger text": "Größere Schrift",
        "All of Nightforge's text one step larger, from the library to the dialogs.":
            "Alle Texte in Nightforge eine Stufe größer, von der Bibliothek bis zu den Dialogen.",

        // Not enough space
        "%@ needs up to %@": "%@ braucht bis zu %@",
        "Your Mac has %@ free – %@ short. Nothing is downloaded until there's room, so nothing stops halfway.":
            "Dein Mac hat %@ frei – es fehlen %@. Geladen wird erst, wenn Platz ist, damit nichts auf halbem Weg abbricht.",
        "No game here has gone unplayed for a month. Remove games or other files you don't need, then try again.":
            "Kein Spiel hier wurde seit einem Monat nicht gespielt. Entferne Spiele oder andere Dateien, die du nicht brauchst, und versuch es dann noch einmal.",
        "Make room – these haven't been played for a while. They stay in your Steam library, and saves in the Steam Cloud are kept.":
            "Platz schaffen – diese wurden länger nicht gespielt. Sie bleiben in deiner Steam-Bibliothek, Spielstände in der Steam Cloud bleiben erhalten.",
        "Last played %@": "Zuletzt gespielt %@",
        "Never played": "Noch nie gespielt",
        "Plays on: %@": "Spielt auf: %@",
        "Frees %@ – enough": "Macht %@ frei – reicht",
        "Frees %@ of %@": "Macht %@ von %@ frei",
        "Uninstall %ld & Download": "%ld deinstallieren & laden",
        // Games on external drives (4.2, 4.3)
        "Or install it on a drive:": "Oder auf einem Laufwerk installieren:",
        "Install on %@": "Auf %@ installieren",
        "An external drive works too: plug one in, then press Download again.":
            "Ein externes Laufwerk geht auch: Schließ eins an und drück dann noch einmal auf Herunterladen.",
        "Not enough space – %@ needed.": "Zu wenig Platz – %@ nötig.",
        "Where should %@ go?": "Wohin soll %@?",
        "It needs up to %@.": "Es braucht bis zu %@.",
        "This Mac": "Dieser Mac",
        "Your Mac": "Dein Mac",
        "%@ is formatted as exFAT, which has no Mac permissions or links. Most games run from it; if one doesn't, move it back to your Mac.":
            "%@ ist als exFAT formatiert, das keine Mac-Rechte und Verknüpfungen kennt. Die meisten Spiele laufen davon; läuft eins nicht, verschieb es zurück auf deinen Mac.",
        "%@ is formatted as FAT32, which can't hold files over 4 GB – most games have some. Erase it as APFS in Disk Utility to put games on it.":
            "%@ ist als FAT32 formatiert und fasst keine Dateien über 4 GB – die haben die meisten Spiele. Formatiere es im Festplattendienstprogramm als APFS, um Spiele darauf zu legen.",
        "Your Mac can only read from %@, not write to it.": "Dein Mac kann von %@ nur lesen, nicht darauf schreiben.",
        "%@ isn't plugged in any more.": "%@ ist nicht mehr angeschlossen.",
        "Steam restarts to set up %@ – quit the game first, then download again.":
            "Steam startet neu, um %@ einzurichten – beende zuerst das Spiel und lade dann noch einmal.",
        "Steam for Mac restarts for the download to %@ – quit the game first, then download again.":
            "Steam für Mac startet für den Download auf %@ neu – beende zuerst das Spiel und lade dann noch einmal.",
        "Move to …": "Verschieben nach …",
        "Move %@": "%@ verschieben",
        "Move to %@": "Auf %@ verschieben",
        "Move back to this Mac": "Zurück auf diesen Mac",
        "Plug in an external drive to move the game there.": "Schließ ein externes Laufwerk an, um das Spiel dorthin zu verschieben.",
        "%@ is copied first and checked, then the old copy goes – if anything fails on the way, the game stays where it is. Steam closes meanwhile and starts again afterwards.":
            "Zuerst werden %@ kopiert und geprüft, dann kommt die alte Kopie weg – geht unterwegs etwas schief, bleibt das Spiel, wo es ist. Steam wird dafür beendet und danach wieder gestartet.",
        "%@ is copied first and checked, then the old copy goes – if anything fails on the way, the game stays where it is.":
            "Zuerst werden %@ kopiert und geprüft, dann kommt die alte Kopie weg – geht unterwegs etwas schief, bleibt das Spiel, wo es ist.",
        "%@ can't move right now – quit the game first, or wait until the download or the other move is done.":
            "%@ kann gerade nicht verschoben werden – beende zuerst das Spiel oder warte, bis der Download oder das andere Verschieben fertig ist.",
        "Moving to %@": "Wird auf %@ verschoben",
        "Moving back to your Mac": "Zurück auf deinen Mac",
        "Closing Steam for the move …": "Steam wird fürs Verschieben beendet …",
        "Checked – finishing the move …": "Geprüft – Verschieben wird abgeschlossen …",
        "Moving …": "Wird verschoben …",
        "%@ is on %@ now": "%@ liegt jetzt auf %@",
        "%@ is back on your Mac": "%@ ist wieder auf deinem Mac",
        "%@ stays where it was": "%@ bleibt, wo es war",
        "%@ was moved, but its old folder couldn't be deleted completely: %@": "%@ wurde verschoben, aber der alte Ordner ließ sich nicht ganz löschen: %@",
        "%@ couldn't be moved: %@ It's still where it was and plays as before.":
            "%@ konnte nicht verschoben werden: %@ Es liegt noch am alten Platz und läuft wie bisher.",
        "%@ is moving – it plays once it's in its new place.": "%@ wird gerade verschoben – spielbar, sobald es am neuen Platz ist.",
        "Steam is closed while %@ moves – a moment, please.": "Steam ist geschlossen, solange %@ verschoben wird – einen Moment bitte.",
        "%@ is moving – the download starts once it's done.": "%@ wird gerade verschoben – der Download startet, sobald das fertig ist.",
        "No games on %@ yet.": "Noch keine Spiele auf %@.",
        "%@ – plug it in to play or move them.": "%@ – schließ es an, um sie zu spielen oder zu verschieben.",
        "%@ – plug it in to play or move it.": "%@ – schließ es an, um es zu spielen oder zu verschieben.",
        "%@ · not connected": "%@ · nicht angeschlossen",
        "Steam's list of libraries (%@) can't be read, so it was left as it is.":
            "Steams Liste der Bibliotheken (%@) ist nicht lesbar, deshalb blieb sie, wie sie ist.",
        "%@ has %@ free – %@ is needed.": "%@ hat %@ frei – %@ sind nötig.",
        "There's already a folder “%@” where it would go.": "Dort liegt schon ein Ordner „%@“.",
        "The game's folder “%@” isn't there.": "Der Ordner des Spiels „%@“ fehlt.",
        "The copy doesn't match the original (%@).": "Die Kopie stimmt nicht mit dem Original überein (%@).",
        "Cancelled.": "Abgebrochen.",
        "The drive is full.": "Das Laufwerk ist voll.",
        "A file is too big for the drive's format.": "Eine Datei ist zu groß für das Format des Laufwerks.",
        "The drive was unplugged or can't be read.": "Das Laufwerk wurde abgezogen oder ist nicht lesbar.",
        "Nightforge isn't allowed to write there.": "Nightforge darf dort nicht schreiben.",
        "Steam started again meanwhile.": "Steam wurde inzwischen wieder gestartet.",
        "Steam didn't end in time. Try again in a moment.": "Steam hat sich nicht rechtzeitig beendet. Versuch es gleich noch einmal.",
        "Nightforge can't tell right now whether Steam is running. Try again in a minute.": "Nightforge kann gerade nicht erkennen, ob Steam läuft. Versuch es in einer Minute noch einmal.",
        "This removes the game from %@ and frees %@ there. It stays in your Steam library, so you can download it again any time. Saves in the Steam Cloud are kept.":
            "Das Spiel wird von %@ entfernt und gibt dort %@ frei. Es bleibt in deiner Steam-Bibliothek, du kannst es jederzeit wieder herunterladen. Spielstände in der Steam Cloud bleiben erhalten.",
        "This removes the game from %@ and frees %@ there. It stays in your %@ library, so you can download it again any time. Saves in its cloud are kept.":
            "Das Spiel wird von %@ entfernt und gibt dort %@ frei. Es bleibt in deiner Bibliothek bei %@, du kannst es jederzeit wieder laden. Spielstände in dessen Cloud bleiben erhalten.",

        // Storage
        "Storage": "Speicher",
        "Games": "Spiele",
        "Other": "Anderes",
        "%@ free": "%@ frei",
        "Measuring Nightforge …": "Nightforge wird gemessen …",
        "“Nightforge” is the game engine, the Windows environment and Steam itself – everything besides the games.":
            "„Nightforge“ ist die Spiel-Engine, die Windows-Umgebung und Steam selbst – alles außer den Spielen.",
        "No games on this Mac yet.": "Noch keine Spiele auf diesem Mac.",
        "Games on this Mac": "Spiele auf diesem Mac",

        // Didn't start
        "It ended right after starting, with every way Nightforge knows to start it.": "Es hat sich gleich nach dem Start beendet – mit jedem Weg, den Nightforge kennt.",
        "Tried: %@": "Versucht: %@",
        "Try Again From the First Way": "Nochmal mit dem ersten Weg versuchen",
        "Helps when something got in the way the first time – Steam updating, a window asking something.":
            "Hilft, wenn beim ersten Mal etwas dazwischenkam – ein Steam-Update oder ein Fenster mit einer Frage.",
        "Choose Graphics by Hand …": "Grafik selbst wählen …",
        "Still no luck? A problem report opens on GitHub, filled in with what Nightforge tried – GitHub gets that as the page opens, it's public only once you submit it. The error lines go on your clipboard, to paste if you want.":
            "Immer noch nicht? Ein Problembericht öffnet sich auf GitHub, ausgefüllt mit dem, was Nightforge versucht hat – GitHub erhält das schon beim Öffnen, öffentlich wird er erst, wenn du ihn abschickst. Die Fehlerzeilen legt Nightforge in die Zwischenablage, zum Einfügen, wenn du willst.",
        "Close": "Schließen",

        // Launch phases
        "Starting Steam …": "Steam startet …",
        "Steam runs invisibly in the background – it only has to start once.": "Steam läuft unsichtbar im Hintergrund – es muss nur einmal starten.",
        "The Mac version starts through Steam for Mac, which runs in the background.": "Die Mac-Version startet über Steam für Mac, das im Hintergrund läuft.",
        "Steam signs in again, so your cloud saves come along.": "Steam meldet sich neu an, damit deine Cloud-Spielstände mitkommen.",
        "Steam signs in with your account.": "Steam meldet sich mit deinem Konto an.",
        "Steam brings your newest save from Steam Cloud first.": "Steam holt zuerst deinen neuesten Spielstand aus der Steam Cloud.",
        "Getting Steam ready for the game …": "Steam wird für das Spiel vorbereitet …",
        "Steam starts again with the settings this game needs.": "Steam startet mit den Einstellungen neu, die dieses Spiel braucht.",
        "The first time takes a little longer.": "Beim ersten Mal dauert es etwas länger.",
        "The first start of this game takes a few minutes.": "Der erste Start dieses Spiels dauert ein paar Minuten.",
        "Try %lld of %lld": "Versuch %lld von %lld",
        "Steam needs you to sign in – its window is open.": "Steam möchte, dass du dich anmeldest – sein Fenster ist offen.",
        "Installing what the game needs from Windows. Only the first time.": "Installiert, was das Spiel von Windows braucht. Nur beim ersten Mal.",
        "Installing .NET, which this game needs. Only the first time.": "Installiert .NET, das dieses Spiel braucht. Nur beim ersten Mal.",
        "Steam got stuck while starting – a fresh start fixes that.": "Steam ist beim Starten hängen geblieben – ein Neustart behebt das.",
        "It closed right away – Nightforge starts it the next way and remembers what works.":
            "Es hat sich sofort beendet – Nightforge startet es auf dem nächsten Weg und merkt sich, was funktioniert.",
        // The curtain after the rule (board "Vorhang nach der Regel", 15.11.2026)
        "Setting up …": "Wird eingerichtet …",
        "Only the first time.": "Nur beim ersten Mal.",
        "You'll be back in the library in a moment.": "Gleich bist du zurück in der Bibliothek.",
        // Another company's launcher has the start (StarterWait, package 7).
        "Waiting for %@ …": "Warte auf %@ …",
        "The game starts once %@ is ready.": "Das Spiel startet, sobald %@ so weit ist.",
        "%@ is asking something": "%@ fragt etwas",
        "Answer in its window, then the game starts.": "Antworte in seinem Fenster, dann startet das Spiel.",
        "%@ closed before the game started.": "%@ wurde beendet, bevor das Spiel gestartet ist.",
        "%@ didn't start the game.": "%@ hat das Spiel nicht gestartet.",
        "%@ closed before %@ started. Press Play to try again.": "%@ wurde beendet, bevor %@ gestartet ist. Drücke noch einmal auf Spielen.",
        "%@ hasn't started %@. Press Play to try again.": "%@ hat %@ nicht gestartet. Drücke noch einmal auf Spielen.",
        "It doesn't run without the certificate.": "Ohne das Zertifikat läuft es nicht.",
        "macOS is asking for permission": "macOS fragt um Erlaubnis",
        "Answer with the mouse or trackpad.": "Antworte mit Maus oder Trackpad.",
        "If macOS asks for permission at this first start, answer with the mouse or trackpad.":
            "Falls macOS beim ersten Start um Erlaubnis fragt, antworte mit Maus oder Trackpad.",
        "The game is asking something": "Das Spiel fragt etwas",
        "Nightforge takes care of the rest.": "Nightforge kümmert sich um den Rest.",
        "Confirm": "Bestätigen",
        "Restart": "Neu starten",
        "Full screen is hiding the game": "Das Vollbild verdeckt das Spiel",
        "⌘⇥ brings it to the front. So it doesn't happen again: %@ in the game.": "⌘⇥ holt es nach vorn. Damit es nicht wieder passiert: im Spiel %@.",
        "⌘⇥ brings it to the front. So it doesn't happen again: “Borderless window” in the game.": "⌘⇥ holt es nach vorn. Damit es nicht wieder passiert: im Spiel „Randloses Fenster“.",
        "OK": "OK",
        "Preparing shaders …": "Shader werden vorbereitet …",
        "Its window is open.": "Sein Fenster ist offen.",
        "Saving your game …": "Spielstand wird gesichert …",
        "The game is starting …": "Das Spiel startet …",
        "Some games take long the first time.": "Manche Spiele brauchen beim ersten Mal lange.",
        "Nightforge adds it only for its Windows games, not to your Mac.": "Nightforge trägt es nur für seine Windows-Spiele ein, nicht auf deinem Mac.",
        "Going back breaks nothing.": "Zurückgehen macht nichts kaputt.",
        "Steam keeps updating and starts the game afterwards.": "Steam aktualisiert weiter und startet das Spiel danach.",
        "The update carries on once Steam can, your saves stay as they are.": "Das Update geht weiter, sobald Steam kann, deine Spielstände bleiben, wie sie sind.",
        // A start Nightforge mends (LaunchRepair, board "Vorhang bei Fehlstart" B, 15.11.2026)
        "One moment …": "Einen Moment …",
        "One more try …": "Noch ein Versuch …",
        "One more try, another way …": "Noch ein Versuch, auf anderem Weg …",
        "That didn't work.": "Das hat nicht geklappt.",
        "A game with an anti-cheat gets only one try.": "Ein Spiel mit Anti-Cheat bekommt nur einen Versuch.",
        "Nightforge tries only one way here.": "Nightforge probiert hier nur einen Weg.",
        "The game closed right away.": "Das Spiel ist gleich wieder zugegangen.",
        "Nightforge found the cause and starts the game once more.": "Nightforge hat die Ursache gefunden und startet das Spiel noch einmal.",
        "The game closed right away. Nightforge starts it once more.": "Das Spiel ist gleich wieder zugegangen. Nightforge startet es noch einmal.",
        "Nightforge remembers what runs.": "Nightforge merkt sich, was läuft.",
        "A piece of Windows, only this once.": "Ein Baustein von Windows, nur dieses eine Mal.",
        "Nightforge takes a closer look and starts the game once more.": "Nightforge sieht genauer hin und startet das Spiel noch einmal.",
        "Nightforge tried everything it knows. You'll be back in the library in a moment.":
            "Nightforge hat alles versucht, was es kennt. Gleich bist du zurück in der Bibliothek.",
        "Started": "Gestartet",
        "Looked into it": "Nachgesehen",
        "Looking into it": "Sieht nach",
        "New try": "Neuer Versuch",
        "Cause found": "Ursache gefunden",
        "Starting again": "Startet noch einmal",
        "Another way": "Anderer Weg",
        "A piece was missing": "Ein Baustein fehlte",
        "Getting it": "Wird geholt",
        "Taking a closer look": "Sieht genauer hin",
        "Tried everything": "Alles versucht",
        // The game's own error box under the curtain (board "Vorhang bei Fehlstart", way 1, 15.11.2026)
        "The game reports an error": "Das Spiel meldet einen Fehler",
        "Press OK – Nightforge takes care of the rest.": "Drück OK – Nightforge kümmert sich um den Rest.",
        "%@ presses OK – Nightforge takes care of the rest.": "%@ drückt OK – Nightforge kümmert sich um den Rest.",
        // The question about a Windows root on the curtain (board "Vorhang bei Fehlstart", 15.11.2026)
        "%@ needs an older certificate": "%@ braucht ein älteres Zertifikat",
        "At its start the game checks one of its files. It is signed with a certificate macOS no longer carries, but Windows does. Nightforge can add it for its Windows games – only there, not to your Mac.":
            "Das Spiel prüft beim Start eine seiner Dateien. Sie ist mit einem Zertifikat signiert, das macOS nicht mehr führt, Windows aber schon. Nightforge kann es für seine Windows-Spiele eintragen – nur dort, nicht in deinem Mac.",
        "Add and Start": "Eintragen und starten",
        "Don't Add": "Nicht eintragen",
        "The certificate is added. The game starts once more.": "Das Zertifikat ist eingetragen. Das Spiel startet noch einmal.",
        "The game doesn't start this way.": "Das Spiel startet so nicht.",
        "It doesn't run without the certificate. Nightforge asks again next time.":
            "Ohne das Zertifikat läuft es nicht. Nightforge fragt beim nächsten Mal wieder.",
        "Certificate added": "Zertifikat eingetragen",
        "Not added": "Nicht eingetragen",
        "First start with this graphics version: shaders are prepared, so it can take a minute. Next time it's quicker.":
            "Erster Start mit dieser Grafikversion: Shader werden vorbereitet, das kann eine Minute dauern. Beim nächsten Mal geht es schneller.",
        "Steam asks something before the game starts – answer it in its window.": "Steam fragt vor dem Start etwas – antworte in seinem Fenster.",

        // Engine rollback (3.3)
        "Trying the previous engine …": "Versucht die vorige Engine …",
        "Starting with the previous engine …": "Startet mit der vorigen Engine …",
        "The newest engine crashed this game, so Nightforge starts it with the previous one – nothing to do. It tries the new one again after the next update.":
            "Die neueste Engine hat dieses Spiel abstürzen lassen, also startet Nightforge es mit der vorigen – du musst nichts tun. Nach dem nächsten Update probiert es die neue wieder.",
        "The newest engine crashed this game, so it runs with the previous one – Steam starts again with that one first.":
            "Die neueste Engine hat dieses Spiel abstürzen lassen, also läuft es mit der vorigen – Steam startet dafür zuerst neu.",
        "Engine": "Engine",
        "%@ (held back)": "%@ (zurückgehalten)",
        "Runs with the previous engine from %@ – the newest one crashed it. Nightforge tries the new one again after the next update.":
            "Läuft mit der vorigen Engine vom %@ – die neueste hat es abstürzen lassen. Nightforge probiert die neue nach dem nächsten Update wieder.",
        "Runs with the previous engine from %@ – Steam didn't start with the newest one. Nightforge tries the new one again after the next update.":
            "Läuft mit der vorigen Engine vom %@ – Steam ist mit der neuesten nicht gestartet. Nightforge probiert die neue nach dem nächsten Update wieder.",
        "Try the Newest Now": "Jetzt die neueste probieren",
        "Next start uses the newest engine (%@). If it crashes again, Nightforge switches back by itself.":
            "Der nächste Start nimmt die neueste Engine (%@). Stürzt es wieder ab, wechselt Nightforge von selbst zurück.",

        // Shortcuts
        "%@ is in Applications now – Spotlight finds it": "%@ ist jetzt in den Programmen – Spotlight findet es",
        "%@ couldn't be added to Applications: %@": "%@ konnte nicht zu den Programmen hinzugefügt werden: %@",
        "In Applications – show it": "In den Programmen – zeigen",

        // Welcome back
        "Welcome back": "Willkommen zurück",
        "Starting …": "Wird gestartet …",
        "%@ isn't starting?": "%@ startet nicht?",
        "It runs, but hasn't shown a picture yet. Some games take long the first time.":
            "Es läuft, zeigt aber noch kein Bild. Manche Spiele brauchen beim ersten Mal lange.",
        "Keep Waiting": "Weiter warten",
        "%@ isn't answering": "%@ antwortet gerade nicht",
        "Esc stops for now, the update carries on next time": "Esc hält an, das Update läuft beim nächsten Mal weiter",
        "Stop for now, the update carries on next time": "Anhalten, das Update läuft beim nächsten Mal weiter",
        "Esc takes you back to Nightforge": "Mit Esc zurück zu Nightforge",
        "Steam is asking something": "Steam fragt etwas",
        "Answer with the mouse or trackpad": "Antworten mit Maus oder Trackpad",
        "To use the controller, allow it once: Settings › Controller": "Für den Controller einmal erlauben: Einstellungen › Controller",
        "The controller answers here from Nightforge's next start, until then the mouse or trackpad": "Der Controller antwortet hier ab dem nächsten Start von Nightforge, bis dahin Maus oder Trackpad",
        "Steam will show the licence once. After that, never again.": "Steam zeigt gleich einmal die Lizenz. Danach nie wieder.",
        "The licence, just once": "Einmal die Lizenz",
        "Steam only asks this at the first start.": "Steam fragt das nur beim ersten Start.",
        "How the game should start": "Wie das Spiel starten soll",
        "The game's start details": "Die Startangaben fürs Spiel",
        "Which save counts": "Welcher Spielstand gilt",
        "Scan the QR code with the Steam app on your phone.": "Scanne den QR-Code mit der Steam-App auf deinem Handy.",
        "Thanks. The game is starting …": "Danke. Das Spiel startet …",
        "Steam won't ask again.": "Steam fragt nicht wieder.",
        "Touchpad moves the pointer": "Touchpad: Zeiger",
        "Press to click": "Drücken klickt",
        "Two fingers scroll": "Zwei Finger blättern",
        "Right stick moves the pointer": "Rechter Stick: Zeiger",
        "%@ clicks": "%@ klickt",
        "Back to Nightforge": "Zurück zu Nightforge",
        "%@ – the update comes from %@ first, the game starts by itself when it's done.":
            "%@ – das Update kommt zuerst von %@, das Spiel startet danach von selbst.",
        "Steam is updating %@": "Steam aktualisiert %@",
        "The update of %@ isn't moving": "Das Update von %@ kommt nicht voran",
        "%@ hasn't started yet. You can keep waiting or go back to Nightforge. Going back breaks nothing.":
            "%@ ist noch nicht gestartet. Du kannst weiter warten oder zu Nightforge zurückgehen. Dabei geht nichts kaputt.",
        "That can take a while. You can go back to Nightforge: Steam keeps updating and starts the game by itself afterwards.":
            "Das kann dauern. Du kannst zu Nightforge zurückgehen: Steam aktualisiert weiter und startet das Spiel danach von selbst.",
        "Steam hasn't got any further for a while. You can go back to Nightforge: the update carries on once Steam can, and your saves stay as they are.":
            "Steam kommt seit einer Weile nicht weiter. Du kannst zu Nightforge zurückgehen: Das Update läuft weiter, sobald Steam kann, und deine Spielstände bleiben, wie sie sind.",
        "Waiting for the first picture …": "Warte auf das erste Bild …",
        "The game is asking something – %@ confirms, %@ cancels, or use the mouse.": "Das Spiel fragt etwas – %@ bestätigt, %@ bricht ab, oder nimm die Maus.",
        "This question needs the pointer": "Diese Frage braucht den Zeiger",
        "Use the touchpad as a mouse, or the right stick and R2.": "Nimm das Touchpad als Maus, oder rechten Stick und R2.",
        "The game is asking something – answer it with the mouse or trackpad.": "Das Spiel fragt etwas – antworte mit Maus oder Trackpad.",
        "macOS is asking for permission – answer it with the mouse or trackpad.": "macOS fragt um Erlaubnis – antworte mit Maus oder Trackpad.",
        "macOS still has a question open.": "macOS hat noch eine Frage offen.",
        "Preparing shaders for the first start …": "Shader werden beim ersten Start vorbereitet …",
        "Full Screen": "Vollbild",
        "Console mode?": "Konsolenmodus?",
        "A TV is connected. Nightforge fills the screen and keeps the Dock away while you play.":
            "Ein Fernseher ist verbunden. Nightforge füllt den Bildschirm und hält das Dock beim Spielen fern.",
        "Sound from the TV in console mode": "Ton vom Fernseher im Konsolenmodus",
        "On a TV, the sound comes from the TV, also when headphones were chosen. After console mode it goes back.": "Am Fernseher kommt der Ton aus dem Fernseher, auch wenn Kopfhörer gewählt waren. Nach dem Konsolenmodus geht er zurück.",
        "Console mode on a TV": "Konsolenmodus am Fernseher",
        "Starts by itself when a TV is connected, without asking.": "Startet von selbst, sobald ein Fernseher verbunden ist, ohne Frage.",
        "Also in Steam's windows?": "Auch in Steams Fenstern?",
        "So the controller can click there, it needs the Accessibility permission once. You give it with the mouse or trackpad.":
            "Damit der Controller dort klicken kann, braucht es einmal die Erlaubnis „Bedienungshilfen“. Die gibst du mit Maus oder Trackpad.",
        "How should it start?": "Wie soll es starten?",
        "The next start takes it. It stays for this game until you change it here.":
            "Der nächste Start nimmt sie. Sie gilt für dieses Spiel, bis du sie hier änderst.",
        "Launch option": "Startoption",
        "Choose": "Wählen",
        "Nightforge fills the screen and keeps the Dock away while you play, too.": "Nightforge füllt den Bildschirm und hält das Dock auch beim Spielen fern.",
        "Console Mode": "Konsolenmodus",
        "Leave Console Mode": "Konsolenmodus beenden",
        "Console mode": "Konsolenmodus",
        "Full screen on every screen, the Dock stays away while you play.": "Vollbild auf jedem Bildschirm, das Dock bleibt beim Spielen weg.",
        "Console mode on. Leave it with the power button at the top right.": "Konsolenmodus an. Beenden über den Power-Knopf oben rechts.",
        "Console mode off.": "Konsolenmodus aus.",
        "Not Now": "Nicht jetzt",
        "Nightforge waits here until you're done.": "Nightforge wartet hier, bis du fertig bist.",
        "Back to Nightforge …": "Zurück zu Nightforge …",
        "Sound now comes from %@": "Ton kommt jetzt aus %@",
        "The game plays its sound on %@ until it starts again.": "Das Spiel spielt seinen Ton bis zum nächsten Start über %@.",
        "Continue Playing": "Weiterspielen",
        "Restart Game": "Spiel neu starten",
        "Controller connected": "Controller verbunden",
        "Controller connected after the start": "Controller nach dem Start verbunden",
        "%@ may only find it after a restart – the overlay offers one.": "%@ erkennt ihn vielleicht erst nach einem Neustart – das Overlay bietet ihn an.",
        "Some games only look for controllers when they start. A restart takes about a minute; your progress stays where the game saves it.":
            "Manche Spiele suchen Controller nur beim Start. Ein Neustart dauert etwa eine Minute, dein Fortschritt bleibt, wo das Spiel ihn speichert.",
        "Quit Game": "Spiel beenden",
        "Go to Nightforge": "Zu Nightforge",
        "Paused": "Pausiert",
        "paused": "angehalten",
        "keeps running": "läuft weiter",
        "Playing for %@": "Seit %@",
        "Volume": "Lautstärke",
        "Sound off": "Ton aus",
        "Set in the game's options.": "Im Optionsblatt des Spiels eingestellt.",
        "no limit": "ohne Grenze",
        "Applies from the next start.": "Gilt ab dem nächsten Start.",
        "In games with anti-cheat, from the next start.": "Bei Spielen mit Anti-Cheat ab dem nächsten Start.",
        "Screenshot": "Bildschirmfoto",
        "Take Now": "Jetzt aufnehmen",
        "Needs the Screen Recording permission, given in System Settings with a mouse.":
            "Braucht die Erlaubnis „Bildschirmaufnahme“, die sich nur in den Systemeinstellungen mit der Maus geben lässt.",
        "Saved in “%@”": "Gespeichert in „%@“",
        "No picture of the game to take right now.": "Gerade ist kein Bild des Spiels zu sehen.",
        "The screenshot didn't work.": "Das Bildschirmfoto hat nicht geklappt.",
        "Current download": "Download",
        "%@ left": "noch %@",
        "%ld more": "%ld weitere",
        "This game still gets your controller input.": "Dieses Spiel bekommt deine Eingaben weiter.",
        "Quit %@?": "%@ beenden?",
        "What wasn't saved is lost. A game that no longer responds ends as well.":
            "Was nicht gespeichert ist, geht verloren. Auch ein Spiel, das nicht mehr reagiert, wird beendet.",
        "Quitting %@ …": "%@ wird beendet …",
        "Hold: this menu": "Halten: dieses Menü",
        "Both sticks pressed": "Beide Sticks gedrückt",
        "In a game": "Im Spiel",
        "Keyboard": "Tastatur",
        "%@ %@ type": "%@ %@ tippen",
        "%@ delete": "%@ löschen",
        "%@ space": "%@ Leerzeichen",
        "%@ to the games": "%@ zu den Spielen",
        "%@ back": "%@ zurück",
        "%@ connected": "%@ verbunden",
        "%@ disconnected": "%@ getrennt",
        "Turn it on again to carry on.": "Schalte ihn wieder ein, dann geht es weiter.",
        "%@: battery at %ld %%": "%@: Akku bei %ld %%",
        "Time to charge it soon.": "Bald aufladen.",
        "Press both sticks and hold them for 2 seconds: Nightforge's menu comes over the game – continue, quit the game (also one that hangs) or go to Nightforge.":
            "Beide Sticks drücken und 2 Sekunden halten: Nightforges Menü kommt über das Spiel – weiterspielen, das Spiel beenden (auch wenn es hängt) oder zu Nightforge.",
        "%@ this time · %@ in total": "%@ diesmal · %@ insgesamt",
        "How did it run?": "Wie lief es?",
        "Ran well": "Lief gut",
        "With problems": "Mit Problemen",
        "Didn't start": "Startet nicht",
        "Stutters": "Ruckelt",
        "Crashed": "Abgestürzt",
        "Low frame rate": "Niedrige Bildrate",
        "Graphics glitches": "Grafikfehler",
        "Sound": "Ton",
        "Thanks – noted on this Mac. It shapes how Nightforge rates the game for you.":
            "Danke – auf diesem Mac vermerkt. Es fließt in Nightforges Bewertung des Spiels für dich ein.",
        "Play Again": "Nochmal spielen",
        "Done": "Fertig",
        "You said it runs well.": "Du hast gesagt, es läuft gut.",
        "You said it didn't run well.": "Du hast gesagt, es lief nicht gut.",
        "You said: %@.": "Du hast gesagt: %@.",

        // Update & Play
        "Update & Play · %@": "Aktualisieren & spielen · %@",
        "Update & Play": "Aktualisieren & spielen",
        "Updating … %ld %%": "Aktualisiert … %ld %%",
        "Steam updates the game first – it starts by itself when the update is done.": "Steam aktualisiert das Spiel zuerst – es startet von selbst, sobald das Update fertig ist.",
        "%@ – Steam updates the game first, it starts by itself when the update is done.":
            "%@ – Steam aktualisiert das Spiel zuerst, es startet von selbst, sobald das Update fertig ist.",
        "An update is waiting": "Ein Update wartet",
        "Installed, update waiting": "Installiert, Update wartet",

        // The updates' ring and list (UpdatesPanel)
        "Updates": "Updates",
        "Updates – loading: %ld, waiting: %ld": "Updates – lädt: %ld, wartet: %ld",
        "Steam loads one after the other": "Steam lädt nacheinander",
        "Waiting": "Warten",
        "waiting": "wartet",

        // Update: it only loads (PlayerUpdates)
        "Update · %@": "Aktualisieren · %@",
        "Update": "Aktualisieren",
        "Updating · %ld %%": "Wird aktualisiert · %ld %%",
        "Update waiting": "Update wartet",
        "Press again to start it afterwards.": "Noch einmal drücken: startet danach.",
        "Starts afterwards. Press again to take that back.": "Startet danach. Noch einmal drücken nimmt es zurück.",
        "Waiting for Steam.": "Wartet auf Steam.",
        "%@ is loading something else first.": "%@ lädt zuerst noch etwas anderes.",
        "Loads once the running game is closed.": "Lädt, sobald das laufende Spiel beendet ist.",
        "Loads once Steam for Mac is done.": "Lädt, sobald Steam für Mac fertig ist.",
        "%@ can't be reached. “Play” starts it without the update.": "%@ ist nicht erreichbar. „Spielen“ startet es ohne das Update.",
        "Steam wants you to sign in again. “Update & Play” takes you there.": "Steam will eine neue Anmeldung. „Aktualisieren & spielen“ führt dich hin.",
        "Steam didn't load the update by itself. “Update & Play” loads it right before the start.":
            "Steam hat das Update nicht von selbst geladen. „Aktualisieren & spielen“ lädt es direkt vor dem Start.",
        "There isn't enough space for the update of %@: it needs %@, %@ is free.": "Für das Update von %@ ist zu wenig Platz: Es braucht %@, frei sind %@.",
        "The update of %@ stopped: %@. Press Update to carry on where it stopped.":
            "Das Update von %@ wurde unterbrochen: %@. Drück auf Aktualisieren, dann geht es dort weiter.",
        "The add-on %@ didn't update: %@": "Der Zusatzinhalt %@ wurde nicht aktualisiert: %@",

        // Downloads
        "Nightforge is downloading %@": "Nightforge lädt %@",
        "1 download (D)": "1 Download (D)",
        "%ld downloads (D)": "%ld Downloads (D)",
        "1 download": "1 Download",
        "%ld downloads": "%ld Downloads",
        "Downloads": "Downloads",
        "Nothing is downloading.": "Gerade lädt nichts.",
        "Your Mac stays awake while games download. The display can still turn off.": "Der Mac bleibt wach, solange geladen wird. Der Bildschirm darf ausgehen.",
        "Keep the lid open.": "Lass den Deckel offen.",
        "Paused: your Mac may sleep.": "Pausiert: Der Mac darf schlafen.",
        "%@ isn't running, so the download has stopped.": "%@ läuft nicht, der Download steht.",
        "Your Mac may sleep.": "Der Mac darf schlafen.",
        "Mac stays awake": "Mac bleibt wach",
        "Keep the lid open": "Deckel offen lassen",
        "Mac may sleep": "Mac darf schlafen",
        "%@ isn't running": "%@ läuft nicht",
        "Stopped": "Steht",
        "The download kept going: %@ while the display was off.": "Der Download lief weiter: %@, während der Bildschirm aus war.",
        "The download kept going while the display was off.": "Der Download lief weiter, während der Bildschirm aus war.",
        "The downloads kept going: %@ while the display was off.": "Die Downloads liefen weiter: %@, während der Bildschirm aus war.",
        "The downloads kept going while the display was off.": "Die Downloads liefen weiter, während der Bildschirm aus war.",
        "%@ finished: %@ while the display was off.": "%1$@ ist fertig: %2$@, während der Bildschirm aus war.",
        "%@ finished while the display was off.": "%@ ist fertig geworden, während der Bildschirm aus war.",
        "Paused – not enough space": "Pausiert – zu wenig Platz",
        "%ld %% of %@": "%ld %% von %@",
        "just now": "gerade eben",
        "Preparing …": "Wird vorbereitet …",
        "%@ · %@ left": "%@ · noch %@",
        "under a minute": "unter einer Minute",
        "Caches": "Caches",
        "Shader caches": "Shader-Caches",
        "Clear": "Leeren",
        "Rebuilt by itself – the next start of each game takes a moment longer.": "Baut sich von selbst neu auf – der nächste Start jedes Spiels dauert etwas länger.",
        "Quit the game first – it's using them.": "Beende zuerst das Spiel – es nutzt sie gerade.",
        "Remove Nightforge Completely …": "Nightforge komplett entfernen …",
        "Which save do you want to play on?": "Mit welchem Spielstand willst du weiterspielen?",
        "Connect %@ to Play": "Schließe %@ an, um zu spielen",
        "%@ has saves from both its Windows and its Mac version, and they're different.":
            "%@ hat Spielstände von der Windows- und von der Mac-Version, und sie sind verschieden.",
        "Newer": "Neuer",
        "Taking the newer one keeps this version's save as a backup in Nightforge's Backups folder.":
            "Nimmst du den neueren, bleibt der Spielstand dieser Version als Sicherung in Nightforges Ordner „Backups“.",
        "The newer save couldn't be copied over (%@). %@ starts with its own.":
            "Der neuere Spielstand ließ sich nicht übernehmen (%@). %@ startet mit seinem eigenen.",
        "The newer save was copied over only in part (%@). The saves from before are in %@.":
            "Der neuere Spielstand wurde nur zum Teil übernommen (%@). Die Spielstände von vorher liegen in %@.",
        "%@; the saves from before are in %@": "%@; die Spielstände von vorher liegen in %@",
        "Removing …": "Wird entfernt …",
        "Nightforge can only remove itself when it runs as the app.":
            "Nightforge kann sich nur entfernen, wenn es als App läuft.",
        "Ending Steam and Wine …": "Steam und Wine werden beendet …",
        "Copying saves …": "Spielstände werden kopiert …",
        "Deleting files …": "Dateien werden gelöscht …",
        "Not everything could be deleted (%@). The rest is still there – try again, or delete it in Finder.":
            "Nicht alles ließ sich löschen (%@). Der Rest ist noch da – versuch es noch einmal oder lösch ihn im Finder.",
        "Measuring …": "Wird gemessen …",
        "Deletes the game engine, the Windows environment with its games, the caches and the settings. Saves that are only on this Mac are copied to Documents first.":
            "Löscht die Spiel-Engine, die Windows-Umgebung mit ihren Spielen, die Caches und die Einstellungen. Spielstände, die nur auf diesem Mac liegen, werden vorher nach „Dokumente“ kopiert.",
        "Remove Nightforge completely?": "Nightforge komplett entfernen?",
        "Remove Everything": "Alles entfernen",
        "Nothing was removed": "Nichts wurde entfernt",
        "1 game (%@) is deleted – it stays in your library on %@ and can be downloaded again.":
            "1 Spiel (%@) wird gelöscht – es bleibt in deiner Bibliothek bei %@ und lässt sich wieder laden.",
        "%ld games (%@) are deleted – they stay in your library on %@ and can be downloaded again.":
            "%ld Spiele (%@) werden gelöscht – sie bleiben in deiner Bibliothek bei %@ und lassen sich wieder laden.",
        "The game engine, the Windows environment, caches and settings: %@.": "Spiel-Engine, Windows-Umgebung, Caches und Einstellungen: %@.",
        "Saves that are only on this Mac (%@) are copied to Documents › Nightforge Saves first.":
            "Spielstände, die nur auf diesem Mac liegen (%@), werden vorher nach Dokumente › Nightforge Saves kopiert.",
        "Steam for Mac with its Mac games and your saves in your stores' clouds stay. Then Nightforge moves itself to the Bin and quits.":
            "Steam für Mac mit seinen Mac-Spielen und deine Spielstände in der Cloud deiner Stores bleiben. Danach legt sich Nightforge in den Papierkorb und beendet sich.",
        "The saves couldn't be copied to Documents (%@), so everything is still there.":
            "Die Spielstände ließen sich nicht nach „Dokumente“ kopieren (%@), deshalb ist noch alles da.",

        // First start
        "Checking your library": "Deine Bibliothek wird geprüft",
        "Asking Steam for your games …": "Frage Steam nach deinen Spielen …",
        "Reading your library …": "Deine Bibliothek wird gelesen …",
        "Steam sends your library a moment after you sign in.": "Steam schickt deine Bibliothek kurz nach der Anmeldung.",
        "Looking up how each one runs on this Mac …": "Nightforge schaut nach, wie jedes davon auf diesem Mac läuft …",
        "Skip": "Überspringen",
        "Your library on this Mac": "Deine Bibliothek auf diesem Mac",
        "%ld of your 1 game runs here": "%ld von deinem 1 Spiel läuft hier",
        "%ld of your %ld games run here": "%ld deiner %ld Spiele laufen hier",
        "Tested by Nightforge, a Mac version, or it started fine here.": "Von Nightforge getestet, eine Mac-Version oder hier schon gut gestartet.",
        "Nightforge applies what they need by itself, at every start.": "Nightforge wendet bei jedem Start selbst an, was sie brauchen.",
        "Nobody has tried them on a Mac with Nightforge yet – most still run. The first start tells, and Nightforge remembers what works.":
            "Noch niemand hat sie mit Nightforge auf dem Mac probiert – die meisten laufen trotzdem. Der erste Start zeigt es, und Nightforge merkt sich, was funktioniert.",
        "Their anti-cheat needs Windows itself – %ld of them play on GeForce Now instead.": "Ihr Anti-Cheat braucht Windows selbst – %ld davon laufen stattdessen auf GeForce Now.",
        "Their anti-cheat needs Windows itself.": "Ihr Anti-Cheat braucht Windows selbst.",
        "1 needs a VR headset.": "1 braucht eine VR-Brille.",
        "%ld need a VR headset.": "%ld brauchen eine VR-Brille.",
        "Let's Play": "Los geht's",
        "Your Steam library has no games yet – the ones you get in Steam show up here by themselves.":
            "In deiner Steam-Bibliothek sind noch keine Spiele – die du in Steam bekommst, erscheinen hier von selbst.",
        "Show the First Start Again": "Ersten Start noch einmal zeigen",

        // Battery
        "Save battery when unplugged": "Akku sparen ohne Netzteil",
        "On battery, games are capped at 30 FPS so the battery lasts longer. Plugged in, everything runs at full speed. Takes effect at the next game start.":
            "Im Akkubetrieb laufen Spiele mit höchstens 30 FPS, damit der Akku länger hält. Am Netzteil läuft alles mit voller Geschwindigkeit. Gilt ab dem nächsten Spielstart.",
        "On battery – games are capped at 30 FPS to last longer": "Im Akkubetrieb – Spiele laufen mit höchstens 30 FPS, damit der Akku länger hält",
        "On battery – “Save battery when unplugged” in Settings caps games at 30 FPS": "Im Akkubetrieb – „Akku sparen ohne Netzteil“ in den Einstellungen begrenzt Spiele auf 30 FPS",
        "On battery: games are capped at 30 FPS to last longer.": "Im Akkubetrieb: Spiele laufen mit höchstens 30 FPS, damit der Akku länger hält.",

        // Cloud saves
        "Your save is in the Steam Cloud.": "Dein Spielstand ist in der Steam Cloud.",
        "You can close your Mac.": "Du kannst den Mac zuklappen.",
        "Steam syncs your save in the background.": "Steam gleicht deinen Spielstand im Hintergrund ab.",
        "Steam is syncing your save with the Steam Cloud …": "Steam gleicht deinen Spielstand mit der Steam Cloud ab …",
        "No Steam Cloud for this game – its saves are on this Mac.": "Keine Steam Cloud für dieses Spiel – seine Spielstände liegen auf diesem Mac.",

        // Offline
        "Offline": "Offline",
        "Ready": "Bereit",
        "Start online once": "Einmal online starten",
        "Update first": "Erst aktualisieren",
        "Needs internet": "Braucht Internet",
        "Not yet": "Noch nicht",
        "Plays without internet: Steam remembers your account and nothing in the game needs to be online.":
            "Spielbar ohne Internet: Steam merkt sich dein Konto, und im Spiel muss nichts online sein.",
        "Start it once while online – many games set themselves up the first time. After that it plays offline.":
            "Starte es einmal mit Internet – viele Spiele richten sich beim ersten Mal ein. Danach läuft es offline.",
        "An update is waiting; Steam won't start the game offline until it's downloaded.":
            "Ein Update wartet; Steam startet das Spiel offline erst, wenn es geladen ist.",
        "Steam lists no single-player mode for it – it needs internet.": "Steam nennt keinen Einzelspielermodus – es braucht Internet.",
        "It starts through %@, which signs in online.": "Es startet über %@, das sich online anmeldet.",
        "Steam doesn't remember your account: sign in once with “Remember me” so it can start offline.":
            "Steam merkt sich dein Konto nicht: melde dich einmal mit „Angemeldet bleiben“ an, damit es offline starten kann.",

        // Profile origin
        "Your own settings.": "Deine eigenen Einstellungen.",
        "Back to Automatic": "Zurück zu Automatisch",
        "Back to the Profile": "Zurück zum Profil",
        "Tested by Nightforge": "Von Nightforge getestet",
        "Tested by Nightforge on %@": "Von Nightforge getestet auf %@",
        "Community fix · from umu-protonfixes": "Community-Fix · aus umu-protonfixes",

        // Graphics presets
        "Balanced": "Ausgewogen",
        "Fastest": "Am schnellsten",
        "Most compatible": "Am verträglichsten",
        "Custom": "Eigene",
        "Beautiful and smooth: what the profile for this game says and what Nightforge learns while you play, MetalFX where it helps, an even frame rate. Your display's resolution stays as it is. The best choice for most games.":
            "Schön und flüssig: was das Profil für dieses Spiel sagt und was Nightforge beim Spielen lernt, MetalFX, wo es hilft, und eine gleichmäßige Bildrate. Die Auflösung deines Bildschirms bleibt, wie sie ist. Für die meisten Spiele das Beste.",
        "MetalFX sharpness where the game can use it, and an even frame rate that fits your display (60 FPS on a 120 Hz screen).":
            "MetalFX-Schärfe, wo das Spiel sie nutzen kann, und eine gleichmäßige Bildrate passend zum Display (60 FPS auf einem 120-Hz-Bildschirm).",
        "The highest frame rate for shooters and fast games: no frame limit, MetalFX upscaling where the screen can show it.": "Die höchste Bildrate für Shooter und schnelle Spiele: kein FPS-Limit, MetalFX-Hochskalierung, wo der Bildschirm sie zeigen kann.",
        "Open options …": "Optionen öffnen …",
        "Your settings were moved to the new graphics choice.": "Deine Grafik-Einstellungen wurden in die neue Wahl übernommen.",
        "The slower, safest graphics path: no MetalFX, 60 FPS. For games that crash or show a black screen.":
            "Der langsamere, sicherste Grafikweg: ohne MetalFX, 60 FPS. Für Spiele, die abstürzen oder schwarz bleiben.",
        "Custom: your own choice in the expert options below.": "Eigene: deine eigene Wahl in den Expertenoptionen darunter.",
        "recommended": "empfohlen",
        "Expert options": "Expertenoptionen",
        "Expanded": "Aufgeklappt",
        "Collapsed": "Zugeklappt",
        "Graphics layer": "Grafikweg",

        // A game's page: "This game"
        "This game": "Dieses Spiel",
        "Change …": "Ändern …",
        "Store": "Store",
        "Performance HUD": "Leistungsanzeige",
        "Launch options": "Startparameter",
        "Options for this game": "Optionen für dieses Spiel",
        "Your own settings, on top of the profile.": "Deine eigenen Einstellungen, zusätzlich zum Profil.",
        "No profile yet – Nightforge uses its automatic settings.": "Noch kein Profil – Nightforge nimmt seine automatischen Einstellungen.",
        "%@ (automatic)": "%@ (automatisch)",
        "In the game": "Im Spiel",

        // "Most compatible" after a failed start and in "Welcome back"
        "Try “Most compatible”": "„Am verträglichsten“ versuchen",
        "Starts it the slower, safest way – no MetalFX, 60 FPS, the safest graphics first – and keeps that for this game. Change it any time in its options.":
            "Startet es auf dem langsameren, sichersten Weg – ohne MetalFX, mit 60 FPS, die sicherste Grafik zuerst – und bleibt dabei für dieses Spiel. Ändern kannst du das jederzeit in seinen Optionen.",
        "Use “Most compatible” next time": "Nächstes Mal „Am verträglichsten“",
        "Thanks – noted on this Mac. Next time it starts with “Most compatible”; change it any time in its options.":
            "Danke – auf diesem Mac notiert. Nächstes Mal startet es mit „Am verträglichsten“; ändern kannst du das jederzeit in seinen Optionen.",

        // Library filters
        "Recently played": "Zuletzt gespielt",
        "Name": "Name",
        "Disk space": "Speicherplatz",
        "Mac version": "Mac-Version",
        "Windows version": "Windows-Version",
        "Your games": "Deine Spiele",
        "A – Z": "A – Z",
        "Largest first": "Größte zuerst",
        "%ld hidden": "%ld ausgeblendet",
        "Games you hid from your library": "Spiele, die du aus der Bibliothek ausgeblendet hast",
        "No games match these filters": "Keine Spiele passen zu diesen Filtern",
        "Clear filters": "Filter zurücksetzen",
        "Store, filters and search back to the start – the order stays": "Store, Filter und Suche zurück auf Anfang – die Sortierung bleibt",

        // The library's row: store, order, filters (LibraryFilterRow)
        "All Stores": "Alle Stores",
        "Games of one store": "Spiele eines Stores",
        "Order": "Reihenfolge",
        "Filter": "Filter",
        "Only some games: running great, with a controller, two on one Mac …": "Nur manche Spiele: läuft super, mit Controller, zu zweit am Mac …",
        "Plays with a controller": "Mit Controller spielbar",
        "Full support": "Volle Unterstützung",
        "Two on one Mac": "Zu zweit am Mac",
        "Local co-op or split screen": "Lokaler Koop oder geteilter Bildschirm",
        "Only on this Mac": "Nur auf diesem Mac",
        "Installed or downloading": "Installiert oder lädt gerade",
        "All filters off": "Alle Filter aus",
        "Remove this filter": "Diesen Filter entfernen",
        "Remove filter %@": "Filter %@ entfernen",
        "Games in several stores count in each.": "Spiele in mehreren Stores zählen bei jedem.",
        "The search finds all %ld games – filters and store rest until you clear it.": "Die Suche findet alle %ld Spiele – Filter und Store ruhen, bis du sie leerst.",

        // A game's page: about the game (GameAbout)
        "About the game": "Über das Spiel",
        "How it's played": "So spielt man es",
        "Ways to play": "Spielmodi",
        "Genre": "Genre",
        "At a glance": "Auf einen Blick",
        "Developer & publisher": "Entwickler & Publisher",
        "Developer": "Entwickler",
        "Publisher": "Publisher",
        "Released": "Erschienen",
        "German": "Deutsch",
        "Text": "Text",
        "Speech": "Sprachausgabe",
        "%@: yes": "%@: ja",
        "%@: no": "%@: nein",
        "Age rating": "Altersfreigabe",
        "Rated %@ %ld": "Freigegeben: %@ %ld",
        "Details from %@ – the same game there.": "Angaben von %@ – dasselbe Spiel dort.",
        "Pictures": "Bilder",
        "Show big": "Groß zeigen",
        "%ld more pictures": "%ld weitere Bilder",
        "Screenshot %ld": "Bild %ld",
        "Screenshot %ld of %ld": "Bild %ld von %ld",
        "Previous (←)": "Vorheriges (←)",
        "Next (→)": "Nächstes (→)",
        "Close (Esc)": "Schließen (Esc)",

        // How a game is played (GameInfo)
        "Single-player": "Einzelspieler",
        "Online co-op": "Online-Koop",
        "Local co-op": "Lokaler Koop",
        "Split screen": "Geteilter Bildschirm",
        "Versus": "Gegeneinander",
        "Co-op": "Koop",
        "Multiplayer": "Mehrspieler",

        // Genres above a game's title (StoreFacts)
        "Adventure": "Abenteuer",
        "Strategy": "Strategie",
        "RPG": "Rollenspiel",
        "Casual": "Gelegenheitsspiel",
        "Racing": "Rennspiel",
        "Sports": "Sport",
        "Platformer": "Jump ’n’ Run",
        "Card Game": "Kartenspiel",
        "RTS": "Echtzeitstrategie",
        "Stealth": "Schleichspiel",
        "Psychological Horror": "Psycho-Horror",
        "Hidden Object": "Wimmelbild",
        "Turn-Based Strategy": "Rundenstrategie",
        "Fighting": "Kampfspiel",
        "Rhythm": "Rhythmusspiel",
        "Board Game": "Brettspiel",
        "Real Time Tactics": "Echtzeittaktik",
        "Action RPG": "Action-Rollenspiel",
        "City Builder": "Aufbauspiel",
        "Grand Strategy": "Globalstrategie",
        "God Game": "Göttersimulation",
        "Puzzle Platformer": "Puzzle-Plattformer",
        "Party Game": "Partyspiel",
        "Trading Card Game": "Sammelkartenspiel",
        "Life Sim": "Lebenssimulation",
        "Turn-Based Tactics": "Rundentaktik",
        "Space Sim": "Weltraumsimulation",
        "Tactical RPG": "Taktik-Rollenspiel",
        "Farming Sim": "Landwirtschaftssimulation",
        "Colony Sim": "Koloniesimulation",
        "Automation": "Automatisierung",
        "Creature Collector": "Monstersammler",
        "Driving Sim": "Fahrsimulation",

        // Hide & pin
        "Hidden": "Ausgeblendet",
        "Hidden games": "Ausgeblendete Spiele",
        "Hide": "Ausblenden",
        "Show": "Einblenden",
        "Pinned to Home": "An die Startseite geheftet",
        "Pin to Home": "An die Startseite heften",
        "Remove from Home": "Von der Startseite nehmen",
        "%@ is off Home until you play it again": "%@ ist von der Startseite, bis du es wieder spielst",
        "Unpin from Home": "Von der Startseite lösen",
        "Hide from library": "Aus der Bibliothek ausblenden",
        "Show in library again": "Wieder in der Bibliothek zeigen",
        "Quick menu": "Schnellmenü",
        "Hold: Quick menu": "Halten: Schnellmenü",
        "Hold: A–Z": "Halten: A–Z",
        "Keep Epic, GOG and Steam games up to date": "Epic-, GOG- und Steam-Spiele aktuell halten",
        "While Nightforge is open and the Mac is plugged in, updates load one after the other. They wait while you play or download something, and on a personal hotspot.": "Solange Nightforge offen ist und der Mac am Netzteil hängt, laden Updates nacheinander. Sie warten, während du spielst oder etwas lädst, und am persönlichen Hotspot.",
        "%@ was updated": "%@ wurde aktualisiert",
        "Options · Hold: Quick menu": "Optionen · Halten: Schnellmenü",
        "Play Later": "Später spielen",
        "Add to Play Later": "Zu „Später spielen“ hinzufügen",
        "Remove from Play Later": "Aus „Später spielen“ entfernen",
        "On your Play Later list": "Auf deiner Liste „Später spielen“",
        "Only the games you marked to play later": "Nur die Spiele, die du für später vorgemerkt hast",
        "%@ is on your Play Later list": "%@ steht jetzt auf deiner Liste „Später spielen“",
        "%@ is off your Play Later list": "%@ ist nicht mehr auf deiner Liste „Später spielen“",
        "Undo": "Rückgängig",
        "%@ is hidden from your library": "%@ ist aus deiner Bibliothek ausgeblendet",
        "%@ is back in your library": "%@ ist wieder in deiner Bibliothek",
        "%@ stays on Home – even when you haven't played it for a while": "%@ bleibt auf der Startseite – auch wenn du es länger nicht gespielt hast",
        "%@ is no longer pinned": "%@ ist nicht mehr angeheftet",
        "Open a game to bring it back.": "Öffne ein Spiel, um es zurückzuholen.",

        "%@ is ready to play": "%@ ist bereit zum Spielen",
        "%ld games are ready to play": "%ld Spiele sind bereit zum Spielen",

        // Compatibility
        "Runs great": "Läuft super",
        "Runs with tweaks": "Läuft mit Anpassungen",
        "Not tested yet": "Noch nicht getestet",
        "Doesn't start yet": "Startet noch nicht",
        "Nightforge doesn't start them yet and is working on it. Some play on GeForce Now meanwhile.":
            "Nightforge startet sie noch nicht und arbeitet daran. Manche laufen solange über GeForce Now.",
        "Its anti-cheat needs Windows itself.": "Sein Anti-Cheat braucht Windows selbst.",
        "Its anti-cheat needs Windows – playable on GeForce Now instead.":
            "Sein Anti-Cheat braucht Windows – stattdessen auf GeForce Now spielbar.",
        "DirectX 12 only: it runs through Apple's D3DMetal, which not every game likes.":
            "Nur DirectX 12: Es läuft über Apples D3DMetal, das nicht jedes Spiel mag.",
        "Online play with %@ doesn't work on a Mac.": "Online-Spiel mit %@ geht auf dem Mac nicht.",
        "Starts with fixes from umu-protonfixes, applied automatically.":
            "Startet mit Korrekturen aus umu-protonfixes, die automatisch angewendet werden.",
        "Nightforge found what it needs by itself and applies it at every start.":
            "Nightforge hat selbst herausgefunden, was es braucht, und wendet es bei jedem Start an.",

        // Epic Games
        "Couldn't reach Epic Games": "Epic Games nicht erreichbar",
        "legendary stopped (code %d)": "legendary hat aufgehört (Code %d)",
        "Epic Games didn't give the launch details for %@.": "Epic Games hat die Startdaten für %@ nicht geliefert.",
        "Signing in to Epic Games …": "Bei Epic Games anmelden …",
        "Getting your save …": "Spielstand wird geholt …",
        "The game gets a fresh sign-in from Epic, so it starts online with your account.":
            "Das Spiel bekommt eine frische Anmeldung von Epic und startet so online mit deinem Konto.",
        "Your newest save comes from Epic's cloud first, so you go on where you stopped.":
            "Dein neuester Spielstand kommt zuerst aus Epics Cloud – so spielst du dort weiter, wo du aufgehört hast.",
        "Epic Games support isn't in the component list yet. Check your internet connection and try again.":
            "Epic Games fehlt noch in der Komponentenliste. Prüfe deine Internetverbindung und versuch es noch einmal.",
        "Epic Games didn't accept the sign-in (%@). Please try again.": "Epic Games hat die Anmeldung nicht angenommen (%@). Bitte versuch es noch einmal.",
        "Epic Games didn't accept the sign-in. Please try again.": "Epic Games hat die Anmeldung nicht angenommen. Bitte versuch es noch einmal.",
        "The download of %@ stopped: %@. Download it again to carry on where it stopped.":
            "Der Download von %@ hat aufgehört: %@. Lade es noch einmal – es geht dort weiter, wo es aufgehört hat.",
        "Nightforge's engine isn't installed yet. Open Settings › Stores, or restart Nightforge to set it up.":
            "Nightforges Engine ist noch nicht installiert. Öffne Einstellungen › Stores oder starte Nightforge neu, damit es sie einrichtet.",
        "%@ couldn't start: %@": "%@ konnte nicht starten: %@",
        "Epic Games is connected – your games are in the library": "Epic Games ist verbunden – deine Spiele sind in der Bibliothek",
        "From %@": "Von %@",
        "Your save is with %@.": "Dein Spielstand ist bei %@.",
        "Your save goes up to %@ in the background.": "Dein Spielstand geht im Hintergrund zu %@.",
        "Uploading your save to %@ …": "Dein Spielstand wird zu %@ hochgeladen …",
        "No %@ cloud saves for this game – its saves are on this Mac.": "Keine %@-Cloud für dieses Spiel – seine Spielstände sind auf diesem Mac.",
        "%@ couldn't take your save just now. It's safe on this Mac and goes up after your next session.":
            "%@ konnte deinen Spielstand gerade nicht annehmen. Er ist sicher auf diesem Mac und geht nach deiner nächsten Runde hoch.",
        "Games from every connected store show up together. Nightforge downloads and starts Epic and GOG games itself – no Epic launcher, no GOG Galaxy. You sign in in the store's own window; Nightforge never sees your login.":
            "Spiele aus allen verbundenen Stores stehen zusammen in der Bibliothek. Epic- und GOG-Spiele lädt und startet Nightforge selbst – ohne Epic-Launcher und ohne GOG Galaxy. Du meldest dich im eigenen Fenster des Stores an; Nightforge sieht deine Anmeldedaten nie.",
        "Try Again": "Erneut versuchen",
        "Disconnect": "Trennen",
        "Waiting for sign-in …": "Warte auf Anmeldung …",
        "Epic Games signed you out – sign in again to play %@": "Epic Games hat dich abgemeldet – melde dich wieder an, um %@ zu spielen",
        "Sign In Again": "Erneut anmelden",
        // Sync status per store (7.5)
        "Updating %@ …": "%@ wird aktualisiert …",
        "%@ – your %@ games show up as soon as it answers.": "%@ – deine Spiele von %@ erscheinen, sobald es antwortet.",
        "%@ – your %@ games are from %@ and still play.": "%@ – deine Spiele von %@ sind auf dem Stand %@ und laufen weiter.",
        "%@ signed you out – your games stay here. Sign in again to download and to play online.":
            "%@ hat dich abgemeldet – deine Spiele bleiben hier. Melde dich wieder an, um zu laden und online zu spielen.",
        "Epic Games doesn't approve it for offline play – it needs internet.": "Epic Games gibt es nicht für Offline-Spiel frei – es braucht Internet.",
        "Epic Games signed you out: sign in again in Settings › Stores, then it starts offline too.":
            "Epic Games hat dich abgemeldet: Melde dich unter Einstellungen › Stores wieder an, dann startet es auch offline.",
        "This removes the game from your Mac and frees %@. It stays in your %@ library, so you can download it again any time. Saves in its cloud are kept.":
            "Das entfernt das Spiel von deinem Mac und gibt %@ frei. Es bleibt in deiner Bibliothek bei %@, du kannst es jederzeit wieder laden. Spielstände in dessen Cloud bleiben erhalten.",
        // Epic: Update & Play
        "The update comes from %@ first – the game starts by itself when it's done.":
            "Das Update kommt zuerst von %@ – das Spiel startet von selbst, sobald es fertig ist.",
        "Epic Games can't be reached – %@ starts without its update.": "Epic Games ist nicht erreichbar – %@ startet ohne das Update.",
        "Another Epic download is running – %@ starts now and updates next time.":
            "Ein anderer Epic-Download läuft – %@ startet jetzt und wird beim nächsten Mal aktualisiert.",
        "The update of %@ stopped: %@. Press Play again to carry on where it stopped.":
            "Das Update von %@ wurde unterbrochen: %@. Drück noch einmal auf Spielen, dann geht es dort weiter.",
        // Epic: add-ons (DLCs)
        "The add-on %@ didn't download: %@. Its game is ready – the add-on follows with its next Update & Play.":
            "Der Zusatzinhalt %@ wurde nicht geladen: %@. Das Spiel ist bereit – der Zusatzinhalt kommt mit dem nächsten „Aktualisieren & spielen“.",
        "The add-on %@ didn't update (%@) – %@ starts without it and tries again next time.":
            "Der Zusatzinhalt %@ wurde nicht aktualisiert (%@) – %@ startet ohne ihn und versucht es beim nächsten Mal wieder.",
        "Your add-on: %@ – it downloads and updates with the game.": "Dein Zusatzinhalt: %@ – er wird mit dem Spiel geladen und aktualisiert.",
        "Your add-ons: %@ – they download and update with the game.": "Deine Zusatzinhalte: %@ – sie werden mit dem Spiel geladen und aktualisiert.",
        "%@ and %ld more": "%@ und %ld weitere",
        // Epic: size before the download
        "Checking the size …": "Größe wird geprüft …",
        "On your Mac": "Auf dem Mac",
        "On %@": "Auf %@",
        "%@ is still running, or it hangs. Quit it first, then press Play again.":
            "%@ läuft noch oder hängt. Beende es zuerst und drück dann noch einmal auf Spielen.",
        "Make room – these haven't been played for a while. They stay in your store's library, and saves in its cloud are kept.":
            "Platz schaffen – diese wurden länger nicht gespielt. Sie bleiben in der Bibliothek ihres Stores, Spielstände in dessen Cloud bleiben erhalten.",
        "There's still not enough space: %@ needs %@, your Mac has %@ free.": "Noch immer zu wenig Platz: %@ braucht %@, dein Mac hat %@ frei.",
        // A game from several stores, one card
        "Start through": "Starten über",
        "Saves stay with each store.": "Spielstände bleiben beim jeweiligen Store.",
        "Downloading from %@ … %ld %%": "Wird von %@ geladen … %ld %%",
        "Preparing the download from %@ …": "Download von %@ wird vorbereitet …",
        "%@ and %@": "%@ und %@",

        // GOG (7.3)
        "Couldn't reach GOG": "GOG nicht erreichbar",
        "GOG is connected – your games are in the library": "GOG ist verbunden – deine Spiele sind in der Bibliothek",
        "GOG signed you out – sign in again to download %@": "GOG hat dich abgemeldet – melde dich wieder an, um %@ zu laden",
        "GOG support isn't in the component list yet. Check your internet connection and try again.":
            "GOG fehlt noch in der Komponentenliste. Prüfe deine Internetverbindung und versuch es noch einmal.",
        "GOG didn't accept the sign-in. Please try again.": "GOG hat die Anmeldung nicht angenommen. Bitte versuch es noch einmal.",
        "Nightforge's GOG helper didn't start, so the sign-in didn't reach GOG. Please try again.":
            "Nightforges GOG-Helfer ist nicht gestartet, deshalb kam die Anmeldung nicht bei GOG an. Bitte versuch es noch einmal.",
        "Nightforge's GOG helper didn't start": "Nightforges GOG-Helfer ist nicht gestartet",
        "Steam isn't responding – restarting it …": "Steam reagiert nicht – wird neu gestartet …",
        "Steam stopped taking requests. A fresh start fixes that – the game starts right after.":
            "Steam nimmt keine Befehle mehr an. Ein Neustart behebt das – das Spiel startet gleich danach.",
        "Steam isn't responding, and restarting it would end the game that's running. Quit that game and press Play again.":
            "Steam reagiert nicht, und ein Neustart würde das laufende Spiel beenden. Beende das Spiel und drück noch einmal auf Spielen.",
        "Windows part: %@ – the game needs it. Only the first time.": "Windows-Baustein: %@ – das Spiel braucht ihn. Nur beim ersten Mal.",
        "The Windows parts the game needs come from GOG. Only the first time.":
            "Die Windows-Bausteine, die das Spiel braucht, kommen von GOG. Nur beim ersten Mal.",
        "GOG's install script": "GOGs Installationsskript",
        "Not all Windows parts for %@ could be set up (%@). It starts anyway; Nightforge tries again at the next start.":
            "Nicht alle Windows-Bausteine für %@ ließen sich einrichten (%@). Es startet trotzdem; beim nächsten Start versucht Nightforge es noch einmal.",
        "Not all Windows parts for %@ could be set up (%@). It starts anyway – if it doesn't run right, this may be why.":
            "Nicht alle Windows-Bausteine für %@ ließen sich einrichten (%@). Es startet trotzdem – läuft es nicht richtig, kann es daran liegen.",
        "there isn't enough space on the Mac": "auf dem Mac ist nicht genug Platz",
        "gogdl stopped (code %d)": "gogdl hat aufgehört (Code %d)",
        "GOG's files for it aren't where gogdl put them": "GOGs Dateien dafür liegen nicht dort, wo gogdl sie hingelegt hat",
        "%@ is missing GOG's start information. Download it again.": "Bei %@ fehlen GOGs Startdaten. Lade es noch einmal.",
        "Your newest save comes from GOG's cloud first, so you go on where you stopped.":
            "Dein neuester Spielstand kommt zuerst aus der GOG-Cloud – so spielst du dort weiter, wo du aufgehört hast.",
        "The Mac version of %@ is too old for this Mac – the Windows version comes instead.":
            "Die Mac-Version von %@ ist zu alt für diesen Mac – stattdessen kommt die Windows-Version.",
        "%@ can't be reached – %@ starts without its update.": "%@ ist nicht erreichbar – %@ startet ohne das Update.",
        "Another %@ download is running – %@ starts now and updates next time.":
            "Ein anderer Download von %@ läuft – %@ startet jetzt und wird beim nächsten Mal aktualisiert.",
        "GOG's games are DRM-free: it plays without internet and without signing in.":
            "GOG-Spiele sind DRM-frei: Es läuft ohne Internet und ohne Anmeldung.",

        // Home's stage (2d) and "To start with"
        "To start with": "Für den Anfang",
        "Continue playing, then to start with": "Weiterspielen, dann für den Anfang",
        "%@ · %ld of %ld": "%@ · %ld von %ld",
        "Previous game": "Vorheriges Spiel",
        "Next game": "Nächstes Spiel",
        "Recommended to start": "Empfohlen zum Start",
        "Continue playing · %@": "Weiterspielen · %@",
        "Up next": "Als Nächstes",
        "The Mac version runs without any Windows translation": "Die Mac-Version läuft ganz ohne Windows-Übersetzung",
        "Runs great on this Mac": "Läuft auf diesem Mac super",
        "Runs on this Mac with tweaks Nightforge applies by itself": "Läuft auf diesem Mac mit Anpassungen, die Nightforge selbst vornimmt",
        "Not tested yet – most games like it run anyway": "Noch nicht getestet – die meisten solcher Spiele laufen trotzdem",
        "%@, and you play it fully with a controller.": "%@, und du spielst es voll mit dem Controller.",
        "%@. A controller does most of it; some menus want a mouse or keyboard.": "%@. Mit dem Controller geht das meiste, manche Menüs brauchen Maus oder Tastatur.",
        "%@. It's played with mouse and keyboard.": "%@. Gespielt wird mit Maus und Tastatur.",
        "Already on your Mac. %@": "Schon auf deinem Mac. %@",
        "Comes as its Mac version – the first time, Nightforge sets up Steam for Mac for it, once, in a few minutes.":
            "Kommt als Mac-Version – beim ersten Mal richtet Nightforge dafür Steam für Mac ein, einmalig in wenigen Minuten.",
        "Downloads in the background – you can browse on, and your Mac stays awake.": "Lädt im Hintergrund – du kannst weiter stöbern, und dein Mac bleibt wach.",

        // First start: the controller test beside the checklist
        "Controller detected: %@": "Controller erkannt: %@",
        "Press a few buttons – they light up.": "Drück ein paar Tasten – sie leuchten auf.",
        "Connect your controller": "Schließ deinen Controller an",
        "By Bluetooth or USB cable – Nightforge recognises PlayStation and Xbox controllers by itself.":
            "Per Bluetooth oder USB-Kabel – PlayStation- und Xbox-Controller erkennt Nightforge von selbst.",
        "Press a button – here it says what it does in Nightforge.": "Drück eine Taste – hier steht, was sie in Nightforge macht.",
        "Everything works": "Alles funktioniert",
        "%ld of %ld tried": "%ld von %ld ausprobiert",
        "Battery %ld %%": "Akku %ld %%",
        "In Nightforge:": "In Nightforge:",
        "Outline of a controller": "Umriss eines Controllers",
        "Your controller – pressed buttons light up": "Dein Controller – gedrückte Tasten leuchten auf",
        "View": "Ansicht",
        "Menu": "Menü",
        "D-pad": "Steuerkreuz",
        "Left stick": "Linker Stick",
        "Right stick": "Rechter Stick",
        "Presses what's highlighted – without a highlight, Home starts the game": "Drückt, was markiert ist – ohne Markierung startet die Startseite das Spiel",
        "Searches your library – while updates are open, shows their list": "Sucht in deiner Bibliothek – sind Updates offen, zeigt es deren Liste",
        "Back, one level up – like Esc": "Zurück, eine Ebene hoch – wie Esc",
        "Opens the selected game's page": "Öffnet die Seite des gewählten Spiels",
        "Options for the selected game – held, its quick menu": "Optionen des gewählten Spiels – gehalten sein Schnellmenü",
        "Goes to Home": "Geht zur Startseite",
        "Goes to the library": "Geht zur Bibliothek",
        "Works – both sticks held for 2 seconds in a game bring Nightforge's menu":
            "Funktioniert – beide Sticks 2 Sekunden gehalten bringen im Spiel Nightforges Menü",
        "Jumps to the first game": "Springt zum ersten Spiel",
        "Jumps to the last game": "Springt zum letzten Spiel",
        "Moves the selection": "Bewegt die Auswahl",
        "Moves the selection – on Home, up goes to the top bar": "Bewegt die Auswahl – auf der Startseite nach oben zur oberen Leiste",
        "Moves the selection – on Home, down goes to the game's buttons": "Bewegt die Auswahl – auf der Startseite nach unten zu den Knöpfen des Spiels",
        "Moves the selection, like the d-pad": "Bewegt die Auswahl, wie das Steuerkreuz",
        "Scrolls pages and lists – in games it's mostly the camera": "Scrollt Seiten und Listen – in Spielen meist die Kamera",
        "Scroll": "Scrollen",
        "To the games": "Zu den Spielen",
        "Browse": "Blättern",
        "Works – it belongs to macOS, Nightforge leaves it alone": "Funktioniert – sie gehört macOS, Nightforge lässt sie in Ruhe",
        "Moves the pointer where a mouse is needed – in games it's the game's": "Bewegt den Mauszeiger, wo eine Maus nötig ist – im Spiel gehört es dem Spiel",
        "One click needs your OK first": "Dieser Klick braucht erst deine Erlaubnis",
        "Allow it once in Settings › Controller, with a mouse or trackpad.": "Erlaube es einmal unter Einstellungen › Controller, mit Maus oder Trackpad.",
        "Controller as a mouse": "Controller als Maus",
        "Touchpad: one finger moves the pointer, press to click, two fingers scroll, press with two for a right click. Other controllers: right stick and R2 while another app is in front.": "Touchpad: Ein Finger bewegt den Zeiger, Drücken klickt, zwei Finger scrollen, mit zwei Fingern drücken ist der Rechtsklick. Andere Controller: rechter Stick und R2, solange ein anderes Programm vorn ist.",
        "Allowed. The controller reaches Steam's windows and questions from macOS.": "Erlaubt. Der Controller erreicht Steams Fenster und Fragen von macOS.",
        "Steam's windows and questions from macOS need the Accessibility permission. Turn it on once with a mouse or trackpad; after that it works from the sofa.": "Steams Fenster und Fragen von macOS brauchen das Recht „Bedienungshilfen“. Schalte es einmal mit Maus oder Trackpad ein, danach geht es vom Sofa aus.",
        "Allow …": "Erlauben …",
        "Allowed. It works once Nightforge has restarted.": "Erlaubt. Es wirkt, sobald Nightforge neu gestartet ist.",
        "Paused while Steam waits for you to sign in": "Pausiert, solange Steam auf deine Anmeldung wartet",

        // First start: the tips while Steam installs
        "Good to know": "Gut zu wissen",
        "Mac versions first": "Mac-Versionen zuerst",
        "When a game also comes for the Mac, Nightforge takes the Mac version – without any Windows translation.":
            "Gibt es ein Spiel auch für den Mac, nimmt Nightforge die Mac-Version – ganz ohne Windows-Übersetzung.",
        "Sharp and smooth by itself": "Schön & flüssig, von selbst",
        "Most Windows games get MetalFX sharpness and an even frame rate – 60 FPS on a 120 Hz display.":
            "Die meisten Windows-Spiele bekommen MetalFX-Schärfe und eine gleichmäßige Bildrate – 60 FPS auf einem 120-Hz-Display.",
        "Anti-cheat? Then through GeForce Now": "Anti-Cheat? Dann über GeForce Now",
        "Games whose anti-cheat needs Windows itself stream through GeForce Now – with your copy from Steam.":
            "Spiele, deren Anti-Cheat Windows selbst braucht, streamt Nightforge über GeForce Now – mit deinem Steam-Spiel.",
        "Your controller in Nightforge": "Dein Controller in Nightforge",
        "The Options button opens a game's options, △ searches (or shows open updates), L1 and R1 go to Home and the library, ○ goes back one step. Every button: Settings › Controller.":
            "Die Options-Taste öffnet die Optionen eines Spiels, △ sucht (oder zeigt offene Updates), L1 und R1 wechseln zwischen Startseite und Bibliothek, ○ geht einen Schritt zurück. Alle Tasten: Einstellungen › Controller.",
        "The Menu button opens a game's options, Y searches (or shows open updates), LB and RB go to Home and the library, B goes back one step. Every button: Settings › Controller.":
            "Die Menütaste öffnet die Optionen eines Spiels, Y sucht (oder zeigt offene Updates), LB und RB wechseln zwischen Startseite und Bibliothek, B geht einen Schritt zurück. Alle Tasten: Einstellungen › Controller.",
        "Nightforge's menu in a game": "Nightforges Menü im Spiel",
        "Hold %@ – both sticks pressed – for 2 seconds: continue, quit the game (also one that hangs) or go to Nightforge.":
            "%@ – beide Sticks gedrückt – 2 Sekunden halten: weiterspielen, das Spiel beenden (auch wenn es hängt) oder zu Nightforge.",
        "Tip: hold %@ to open the menu in a game": "Tipp: %@ halten öffnet im Spiel das Menü",
        "Vibration": "Vibration",
        "A short tap when you confirm or start a game, and while the overlay's buttons are held.": "Ein kurzer Ruck beim Bestätigen und beim Spielstart und während die Overlay-Tasten gehalten werden.",
        "Every button": "Alle Tasten",
        "Swipe and pinch": "Wischen und Zoomen",
        "Two fingers sideways go back. In the library, two fingers apart or together make the covers bigger or smaller.":
            "Zwei Finger zur Seite wischen geht zurück. In der Bibliothek machst du die Cover mit zwei Fingern größer oder kleiner.",
        "After every game Nightforge shows how long you played – and asks how it ran. It remembers that for the next start.":
            "Nach jedem Spiel zeigt Nightforge, wie lange du gespielt hast – und fragt kurz, wie es lief. Das merkt es sich für den nächsten Start.",
        "Downloads keep the Mac awake": "Downloads halten den Mac wach",
        "While games download, your Mac doesn't go to sleep. The display may still turn off.":
            "Solange Spiele laden, schläft dein Mac nicht ein. Der Bildschirm darf trotzdem ausgehen.",
        "Off to the big screen": "Ab auf den großen Bildschirm",
        "Plug in a monitor or TV: Nightforge and your games move over to it by themselves.":
            "Steck einen Monitor oder Fernseher an: Nightforge und deine Spiele ziehen von selbst mit hinüber.",
        "Charger too weak?": "Zu schwaches Netzteil?",
        "If your charger gives too few watts for games, you see it at the top of the window – before the battery runs low.":
            "Liefert dein Netzteil zu wenig Watt fürs Spielen, siehst du es oben in der Leiste – bevor der Akku leer ist.",
        "Nightforge catches crashes": "Abstürze fängt Nightforge ab",
        "When a game crashes with the newest engine, Nightforge starts it with the one before by itself.":
            "Stürzt ein Spiel mit der neuesten Engine ab, startet Nightforge es von selbst mit der vorigen.",
        "Your games in the Dock": "Deine Spiele im Dock",
        "Right-click Nightforge in the Dock: your last five games are there to start right away.":
            "Klick mit rechts auf Nightforge im Dock: Dort stehen deine letzten fünf Spiele zum Direktstart.",

        // What others report (AppleGamingWiki)
        "Mac version (Intel)": "Mac-Version (Intel)",
        "Wine / Game Porting Toolkit": "Wine / Game Porting Toolkit",
        "perfect": "perfekt",
        "playable": "spielbar",
        "runs, with big flaws": "läuft, mit großen Fehlern",
        "only to the menu": "nur bis ins Menü",
        "unplayable": "unspielbar",
        "According to AppleGamingWiki: %@.": "Laut AppleGamingWiki: %@.",
        "According to AppleGamingWiki it runs badly through CrossOver and Wine (%@) – it may not run here either.":
            "Laut AppleGamingWiki läuft es über CrossOver und Wine schlecht (%@) – hier vielleicht auch nicht.",
        "What others report": "Was andere berichten",
        "According to AppleGamingWiki:": "Laut AppleGamingWiki:",
        "Nightforge tries %@ first, as these reports did.": "Nightforge versucht zuerst %@, wie in diesen Berichten.",
        "From AppleGamingWiki (CC BY-NC-SA 3.0), shortened. Found by the game's name – it may be another edition.":
            "Aus dem AppleGamingWiki (CC BY-NC-SA 3.0), gekürzt. Über den Namen des Spiels gefunden – vielleicht eine andere Ausgabe.",
        "From AppleGamingWiki (CC BY-NC-SA 3.0), shortened. Tested with other versions than Nightforge's.":
            "Aus dem AppleGamingWiki (CC BY-NC-SA 3.0), gekürzt. Getestet mit anderen Versionen als denen von Nightforge.",
        "AppleGamingWiki has no ratings for this game yet.": "Im AppleGamingWiki gibt es für dieses Spiel noch keine Bewertung.",
        "No profile yet – %@ first, as AppleGamingWiki reports.": "Noch kein Profil – zuerst %@, wie im AppleGamingWiki berichtet.",
        "No profile yet – %@ first, as Highball's database reports.": "Noch kein Profil – zuerst %@, wie in der Datenbank von Highball berichtet.",
        "No profile yet – %@ first, as PCGamingWiki lists only DirectX 12.": "Noch kein Profil – zuerst %@, weil das PCGamingWiki nur DirectX 12 nennt.",

        "Thanks – noted on this Mac. Next time Nightforge starts it another way.":
            "Danke – auf diesem Mac vermerkt. Beim nächsten Mal startet Nightforge es auf einem anderen Weg.",
        "You said it didn't start.": "Du hast gesagt, es startet nicht.",
        "Share Report …": "Bericht teilen …",
        "Opens a GitHub form in your browser, filled in with the game, your answer and the way it ran – no paths, account names or logs. GitHub gets these values as the page opens; the report is public only once you submit it, with your GitHub name on it.":
            "Öffnet ein GitHub-Formular im Browser, ausgefüllt mit dem Spiel, deiner Antwort und dem Weg, auf dem es lief – ohne Pfade, Kontonamen oder Logs. GitHub erhält diese Werte schon beim Öffnen der Seite; öffentlich wird der Bericht erst, wenn du ihn abschickst, mit deinem GitHub-Namen daran.",
        "The error lines from the last start are on your clipboard – paste them into the report if you want to share them.":
            "Die Fehlerzeilen des letzten Starts sind in deiner Zwischenablage – füge sie in den Bericht ein, wenn du sie teilen willst.",

        // The launcher menus
        "Your launchers": "Deine Launcher",
        "Launchers": "Launcher",
        "Choose where you sign in. After that, the launchers stay in the background and all your games are in one library.":
            "Wähle, wo du dich anmeldest. Danach bleiben die Launcher im Hintergrund, und alle Spiele stehen in einer Bibliothek.",
        "Choose launcher": "Launcher wählen",
        "Not signed in": "Nicht angemeldet",
        "Signed in – %@": "Angemeldet – %@",
        "Signed out": "Abgemeldet",
        "%@ is signed out.": "%@ ist abgemeldet.",
        "%@ and %@ are signed out.": "%@ und %@ sind abgemeldet.",
        "Not reachable": "Nicht erreichbar",
        "Not installed": "Nicht installiert",
        "1 game in your library": "1 Spiel in deiner Bibliothek",
        "%ld games in your library": "%ld Spiele in deiner Bibliothek",
        "Your games stay here. Sign in again to download and to play online.":
            "Deine Spiele bleiben hier. Melde dich wieder an, um zu laden und online zu spielen.",
        "Battle.net for Mac isn't on this Mac yet. Nightforge shows what it has installed.":
            "Battle.net für den Mac fehlt noch. Nightforge zeigt, was es installiert hat.",
        "Your Steam library, Mac and Windows versions alike": "Deine Steam-Bibliothek, Mac- und Windows-Versionen",
        "Your Epic games, Nightforge downloads them itself": "Deine Epic-Spiele, Nightforge lädt sie selbst",
        "Games without copy protection, Nightforge downloads them itself": "Spiele ohne Kopierschutz, Nightforge lädt sie selbst",
        "Starts what Battle.net for Mac has installed: WoW, Hearthstone and more. Overwatch runs through Steam.":
            "Startet, was Battle.net für den Mac installiert hat: WoW, Hearthstone und mehr. Overwatch läuft über Steam.",
        "Sign In to %@": "Bei %@ anmelden",
        "Sign In": "Anmelden",
        "Manage": "Verwalten",
        "Get %@": "%@ laden",
        "Get": "Laden",
        "Continue": "Weiter",
        "%ld of %ld signed in": "%ld von %ld angemeldet",
        "Open %@": "%@ öffnen",
        "The games on this Mac stay and come back with the next sign-in.":
            "Die Spiele auf diesem Mac bleiben und kommen mit der nächsten Anmeldung zurück.",
        "%@ is connected – your games are in the library": "%@ ist verbunden – deine Spiele sind in der Bibliothek",
        "Sign in once": "Einmal anmelden",
        "Your password only goes to %@. After that, %@ runs invisibly in the background.":
            "Dein Passwort geht nur an %@. Danach läuft %@ unsichtbar im Hintergrund.",
        "Your password only goes to %@. After that, Nightforge downloads and starts your games itself.":
            "Dein Passwort geht nur an %@. Danach lädt und startet Nightforge deine Spiele selbst.",
        "%@'s window is open": "Das Fenster von %@ ist offen",
        "Scan the QR code in Steam's window with the Steam app on your phone. No typing needed.":
            "Scanne den QR-Code in Steams Fenster mit der Steam-App auf dem Handy. Tippen musst du nichts.",
        "Battle.net needs a keyboard once: mail address and password go into Blizzard's window, not through Nightforge.":
            "Battle.net braucht einmal eine Tastatur: Mail-Adresse und Passwort gehen in Blizzards Fenster, nicht durch Nightforge.",
        "%@ needs a keyboard once": "Dafür braucht %@ einmal eine Tastatur",
        "You type your password right on %@'s page. A Bluetooth keyboard is enough, or sign in later.":
            "Dein Passwort tippst du direkt auf der Seite von %@. Eine Bluetooth-Tastatur genügt, oder du meldest dich später an.",
        "Sign In Later": "Später anmelden",
        "Sign in with your phone": "Mit dem Handy anmelden",
        "Sign In Here with a Keyboard": "Mit Tastatur hier anmelden",
        "Scan the QR code with your phone, on the same network as this Mac.":
            "Scanne den QR-Code mit dem Handy, im selben Netz wie dieser Mac.",
        "Sign in on %@'s own page. Only %@ sees your password.":
            "Melde dich auf der Seite von %@ an. Dein Passwort sieht nur %@.",
        "Paste the address %@ ends on into the page on your phone.":
            "Füge die Adresse, auf der %@ endet, in die Seite auf dem Handy ein.",
        "QR code for signing in on your phone": "QR-Code zum Anmelden auf dem Handy",
        "Valid for %ld minutes, and only on this network.": "Gilt %ld Minuten und nur in diesem Netz.",
        "The code has run out.": "Der Code ist abgelaufen.",
        "New Code": "Neuer Code",
        "Your phone can't reach this Mac: it isn't on a home or office network. You can still sign in here with a keyboard.":
            "Das Handy erreicht diesen Mac nicht, er hängt in keinem Heim- oder Büronetz. Mit einer Tastatur kannst du dich hier anmelden.",
        "Connect %@": "%@ verbinden",
        "Sign in at %@": "Bei %@ anmelden",
        "You give your password only on %@'s page. Nightforge never sees it.":
            "Dein Passwort gibst du nur auf der Seite von %@ ein. Nightforge sieht es nicht.",
        "Paste the address": "Adresse einfügen",
        "When %@ is through, copy the whole address from the address bar, come back to this tab and paste it here.":
            "Wenn %@ fertig ist, kopiere die ganze Adresse aus der Adresszeile, komm zurück in diesen Tab und füge sie hier ein.",
        "That wasn't %@'s address. Copy the whole address of the page %@ ended on.":
            "Das war nicht die Adresse von %@. Kopiere die ganze Adresse der Seite, auf der %@ gelandet ist.",
        "All done": "Geschafft",
        "Nightforge carries on from here, you can put your phone down.":
            "Nightforge macht jetzt weiter, du kannst das Handy weglegen.",
        "Show Window Again": "Fenster wieder zeigen",
        "%@'s sign-in page doesn't answer. Check your internet connection.":
            "Die Anmeldeseite von %@ antwortet nicht. Prüfe deine Internetverbindung.",
        "Cancel, back to the launcher menu": "Abbrechen, zurück zum Launcher-Menü",
        "Opens and closes the launcher menu – in games it's the game's": "Öffnet und schließt das Launcher-Menü – in Spielen gehört sie dem Spiel",
        "Sign in to %@": "Bei %@ anmelden",

        // Battle.net, stage 2: set up, install, frame
        "Setting up Battle.net": "Battle.net wird eingerichtet",
        "Nightforge gets Blizzard's installer and checks that it is Blizzard's.": "Nightforge lädt Blizzards Installer und prüft, dass er von Blizzard stammt.",
        "Follow Blizzard's installer": "Folge Blizzards Installer",
        "Its window is open. Nightforge carries on by itself once Battle.net is installed.": "Sein Fenster ist offen. Nightforge macht von selbst weiter, sobald Battle.net installiert ist.",
        "Press Install in the Battle.net window": "Drücke im Battle.net-Fenster auf Installieren",
        "%@'s page is open. Nightforge shows the progress once the download starts.": "Die Seite von %@ ist offen. Nightforge zeigt den Fortschritt, sobald der Download beginnt.",
        "%@ is downloading": "%@ wird geladen",
        "Battle.net downloads in the background. The game appears in your library when it's done.": "Battle.net lädt im Hintergrund. Das Spiel steht danach in deiner Bibliothek.",
        "%@ is installed": "%@ ist installiert",
        "The installer isn't signed by Blizzard, so Nightforge didn't open it. Blizzard's download page is open instead.": "Der Installer ist nicht von Blizzard signiert, darum hat Nightforge ihn nicht geöffnet. Stattdessen ist Blizzards Downloadseite offen.",
        "Nightforge couldn't get Blizzard's installer. Blizzard's download page is open: get Battle.net from there.": "Nightforge konnte Blizzards Installer nicht laden. Blizzards Downloadseite ist geöffnet: Lade Battle.net dort herunter.",
        "Install Games": "Spiele installieren",
        "Install in Battle.net": "In Battle.net installieren",
        "Get over Steam": "Über Steam laden",
        "Everything on this list is on your Mac already.": "Alles auf dieser Liste ist schon auf deinem Mac.",
        "Blizzard does the download in Battle.net. Overwatch has no Mac version: it comes over Steam.": "Blizzard lädt in Battle.net. Overwatch hat keine Mac-Version: Es kommt über Steam.",

        // Settings › Home
        "Pinned games": "Angeheftete Spiele",
        "Downloads in progress": "Laufende Downloads",
        "the last %ld days": "die letzten %ld Tage",
        "Suggestions to start with": "Vorschläge zum Start",
        "fills up a short Home": "füllt eine kurze Startseite auf",
        "Nothing pinned yet: a game's quick menu pins it.": "Noch nichts angeheftet: Das Schnellmenü eines Spiels heftet es an.",
        "Pinned · change the order with ↑ ↓": "Angeheftet · Reihenfolge mit ↑ ↓",
        "Pinned": "Angeheftet",
        "Move %@ up": "%@ nach oben",
        "Move %@ down": "%@ nach unten",

        // Errors
        "Component list version %ld needs a newer Nightforge.": "Komponentenliste Version %ld braucht ein neueres Nightforge.",
        "No component list available. Check your internet connection.": "Keine Komponentenliste verfügbar. Prüfe deine Internetverbindung.",
        "The download of %@ is damaged. Please try again.": "Der Download von %@ ist beschädigt. Bitte versuch es noch einmal.",
        "%@ could not be unpacked (tar exit %d).": "%@ konnte nicht entpackt werden (tar-Code %d).",
        "Wine was not found at %@. Install CrossOver or enter the path to your wine binary in Settings.":
            "Wine wurde unter %@ nicht gefunden. Installiere CrossOver oder trag in den Einstellungen den Pfad zu deinem wine ein.",
    ]
}
