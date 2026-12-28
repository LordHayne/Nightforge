// The small tour after the first start (Tour.swift): when it comes, its order, skipping, once, what each station says and
// what of the app's state puts it aside: tests/TourTest/run.sh. A picture per station: $NIGHTFORGE_RENDER_OUT (a folder
// outside the repository), if set.
import AppKit
import Foundation
import SwiftUI

@MainActor var failures = 0
@MainActor func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        failures += 1
        print("✗ \(message)")
    }
}

// MARK: - The rules

@MainActor func rules() {
    typealias R = TourRules

    // A first setup owes it; a replay, a Mac with Steam already, and a tour already seen don't.
    check(R.atSetupBegin(.never, replay: false, steamInstalled: false) == .due, "Let's Go on a new Mac: owed")
    check(R.atSetupBegin(.never, replay: true, steamInstalled: false) == .never, "a replay doesn't owe it")
    check(R.atSetupBegin(.never, replay: false, steamInstalled: true) == .never, "Steam already there (an update): not owed")
    check(R.atSetupBegin(.done, replay: false, steamInstalled: false) == .done, "seen: not again")
    check(R.atSetupBegin(.due, replay: false, steamInstalled: true) == .due, "owed stays owed")

    check(R.begins(.due, firstStart: false), "owed and the first start over: it begins")
    check(!R.begins(.due, firstStart: true), "not during the first start")
    check(!R.begins(.never, firstStart: false), "not owed, not by itself: the update's case")
    check(!R.begins(.done, firstStart: false), "once")

    check(R.shows(onHome: true, somethingOpen: false, gameOn: false, firstStart: false), "on Home with nothing in front")
    check(!R.shows(onHome: false, somethingOpen: false, gameOn: false, firstStart: false), "not in the library")
    check(!R.shows(onHome: true, somethingOpen: true, gameOn: false, firstStart: false), "not under a sheet")
    check(!R.shows(onHome: true, somethingOpen: false, gameOn: true, firstStart: false), "not while a game runs")
    check(!R.shows(onHome: true, somethingOpen: false, gameOn: false, firstStart: true), "not over the first start")

    // Five stations as drawn, in order; skipping ends it at once.
    var station: TourStation? = TourStation.allCases.first
    var seen: [TourStation] = []
    while let at = station {
        seen.append(at)
        station = R.after(.next, at: at)
    }
    check(seen == [.home, .play, .gameMenu, .settings, .automatic], "five stations in order: \(seen)")
    for at in TourStation.allCases { check(R.after(.skip, at: at) == nil, "skip leaves at \(at)") }

    // Return, Enter and Space go on, Esc leaves, the rest is not the tour's.
    for code: UInt16 in [36, 76, 49] { check(R.press(forKey: code) == .next, "key \(code) goes on") }
    check(R.press(forKey: 53) == .skip, "Esc leaves")
    for code: UInt16 in [123, 124, 0, 43] { check(R.press(forKey: code) == nil, "key \(code) is not the tour's") }

    UserDefaults.standard.removeObject(forKey: Prefs.Keys.tour)
    check(TourState.stored == .never, "nothing kept: never")
    TourState.store(.due)
    check(TourState.stored == .due, "kept")
    UserDefaults.standard.removeObject(forKey: Prefs.Keys.tour)
}

// MARK: - What each station says

/// A pad without stick buttons, and one without a View button.
@MainActor var plainPad: PadSymbols {
    var symbols = PadSymbols()
    symbols.overlayChord = ["line.3.horizontal.circle.fill", "rectangle.on.rectangle.circle.fill"]
    symbols.view = nil
    return symbols
}

@MainActor func texts() {
    let playstation = PadSymbols(style: .playstation), xbox = PadSymbols()
    UserDefaults.standard.set(AppLanguage.german.rawValue, forKey: AppLanguage.storageKey)
    // The drawing's words (4-tour), with a PlayStation pad – but for Home: R1 goes to the library and on to Discover, L1 back,
    // so the two don't both take you there, as drawn.
    let drawn: [(TourStation, String, String)] = [
        (.home, "Startseite", "Links und rechts durch deine Spiele. Mit R1 in die Bibliothek und zu Entdecken, mit L1 zurück."),
        (.play, "Spielen", "✕ startet das Spiel. Den Rest macht Nightforge."),
        (.gameMenu, "Menü im Spiel", "L3 und R3 zwei Sekunden halten: weiter, beenden, zurück."),
        (.settings, "Einstellungen", "Create lange halten, von überall."),
        (.automatic, "Automatisch", "Grafik, Bildrate und Bildschirm stellt Nightforge selbst ein."),
    ]
    for (station, title, text) in drawn {
        check(station.title == title, "\(station): the title is \(station.title)")
        check(station.text(playstation, controller: true) == text, "\(station): \(station.text(playstation, controller: true))")
    }
    // Other controllers: their own names, never a PlayStation one.
    check(TourStation.play.text(xbox, controller: true).hasPrefix("A startet"), "an Xbox pad starts with A")
    check(TourStation.gameMenu.text(xbox, controller: true).hasPrefix("LS und RS"), "and opens the menu with its sticks")
    check(TourStation.gameMenu.text(plainPad, controller: true).hasPrefix("Menü und Ansicht"),
          "without stick buttons: Menu and View – \(TourStation.gameMenu.text(plainPad, controller: true))")
    check(TourStation.settings.text(plainPad, controller: true).hasPrefix("Das Zahnrad"), "without a View button: the gear")
    // Without a controller: keys.
    check(TourStation.play.text(xbox, controller: false).hasPrefix("↵ startet"), "the keyboard starts with Return")
    check(TourStation.settings.text(xbox, controller: false).hasPrefix("⌘, öffnet"), "and opens Settings with ⌘,")

    var german: [String] = [], english: [String] = []
    for language in [AppLanguage.german, .english] {
        UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)
        for station in TourStation.allCases {
            for (symbols, controller) in [(playstation, true), (xbox, true), (plainPad, true), (xbox, false)] {
                let text = station.text(symbols, controller: controller)
                check(!text.isEmpty && !text.contains("%"), "\(language) \(station): \(text)")
                check(text.count <= 100, "\(language) \(station): short (\(text.count)): \(text)")
                if language == .german { german.append(text) } else { english.append(text) }
            }
        }
    }
    check(zip(german, english).filter { $0 == $1 }.isEmpty, "every line has a German of its own")
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
}

// MARK: - The model

@MainActor func flow(_ model: LibraryModel) async {
    UserDefaults.standard.removeObject(forKey: Prefs.Keys.tour)
    // An update: Steam is on this Mac already, Let's Go owes nothing.
    model.setup.onBegin?()
    check(TourState.stored == .never, "Steam installed: nothing owed")
    model.startTourIfDue()
    check(model.tourStation == nil, "and nothing begins by itself")

    // A new Mac: no steam.exe as the setup begins.
    let steam = Engine.steamRoot.appendingPathComponent("steam.exe")
    try? FileManager.default.removeItem(at: steam)
    model.setup.onBegin?()
    check(TourState.stored == .due, "a first setup owes it")
    FileManager.default.createFile(atPath: steam.path, contents: Data())

    // The first start ends (Let's Play): the tour begins.
    model.setup.replay(setupDone: true)
    model.startTourIfDue()
    check(model.tourStation == nil, "not while the first start is up")
    model.setup.close()
    check(model.tourStation == .home && model.showsTour, "after Let's Play: the first station")
    check(TourState.stored == .due, "still owed until it ends")

    // Something in front: it waits where it is.
    model.tourPress(.next)
    model.showingSettings = true
    check(!model.showsTour && model.tourStation == .play, "Settings in front: it waits")
    model.showingSettings = false
    check(model.showsTour, "and comes back")

    for _ in 0..<3 { model.tourPress(.next) }
    check(model.tourStation == .automatic, "the fifth station: \(String(describing: model.tourStation))")
    model.tourPress(.next)
    check(model.tourStation == nil && !model.showsTour && TourState.stored == .done, "the last Continue ends it, seen")
    model.startTourIfDue()
    check(model.tourStation == nil, "once")

    // Settings › About: again, the way its button asks for it, and skipped at once.
    model.showingSettings = true
    model.closeSettings { model.showTour() }
    await ModelWorld.settle(700)  // the sheet goes first
    check(model.tourStation == .home && model.showsTour && !model.showingSettings, "shown again from Settings")
    model.tourPress(.skip)
    check(model.tourStation == nil && TourState.stored == .done, "○ leaves it at once")
}

// MARK: - The pictures

/// A MacBook's and a TV's size, with its text size.
let sizes: [(name: String, size: CGSize, scale: CGFloat)] = [
    ("mac", CGSize(width: 1440, height: 900), TextLevels.normal), ("tv", CGSize(width: 1920, height: 1080), TextLevels.tv),
]

@MainActor func pictures(_ model: LibraryModel) async {
    UserDefaults.standard.set(AppLanguage.german.rawValue, forKey: AppLanguage.storageKey)
    model.padSymbols = PadSymbols(style: .playstation)
    for size in sizes {
        DialogRoom.assumedWindow = size.size
        model.controllerConnected = true
        for station in TourStation.allCases {
            model.showTour()
            while model.tourStation != station { model.tourPress(.next) }
            check(model.showsTour, "\(station) at \(size.name) is on screen")
            _ = await draw(LibraryView().environmentObject(model), scale: size.scale, dialog: false,
                           picture: "tour-station-\(station.rawValue + 1)-\(size.name)", size: size.size)
        }
        model.controllerConnected = false
        model.showTour()
        model.tourPress(.next)
        _ = await draw(LibraryView().environmentObject(model), scale: size.scale, dialog: false,
                       picture: "tour-tastatur-\(size.name)", size: size.size)
        model.tourPress(.skip)
    }
    check(!model.inputStarted, "drawing started no input and no watcher")
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
}

// MARK: - The pad's way in

/// The buttons and keys are InputRouter's: it needs a real window and pad, so its lines are read.
@MainActor func router() {
    let source = (try? String(contentsOfFile: "Sources/Nightforge/InputRouter.swift", encoding: .utf8)) ?? ""
    let lines = [
        ("if let press = TourRules.press(forKey: code) { model.tourPress(press) }", "Return and Esc"),
        ("self?.model?.tourPress(.next)", "A goes on"),
        ("model.tourPress(.skip)", "B leaves"),
        ("if model.showsTour { return true }", "nothing behind it moves"),
        ("if LetterJump.shared.isHeld || model?.showsTour == true { stickScroll = 0 }", "nor scrolls"),
        ("|| curtainCovers || model.showsTour", "X, Y, ☰, shoulders and triggers reach nothing"),
    ]
    for (line, what) in lines { check(source.contains(line), "InputRouter: \(what)") }
}

@MainActor func everything() async {
    rules()
    texts()
    router()
    let model = LibraryModel()
    for (id, name) in [(10, "Far Cry® 3"), (11, "Dead Island 2"), (12, "Valheim")] {
        ModelWorld.steamGame(id, name, lastPlayed: 1_700_000_000 + id)
    }
    await ModelWorld.scan(model)
    await flow(model)
    await pictures(model)
    UserDefaults.standard.removeObject(forKey: Prefs.Keys.tour)
}

@main struct Main {
    static func main() async {
        ModelWorld.begin()
        await everything()
        await MainActor.run {
            if failures == 0 { print("✓ Tour: owed once, five stations, skip, waits behind what's in front, the drawing's words") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }
}
