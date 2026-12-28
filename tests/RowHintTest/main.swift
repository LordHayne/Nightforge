// The line at the foot of Settings and a game's options (RowHint.swift): which row speaks, that every hint fits two lines
// in German and English, and that the foot shows the row in focus: tests/RowHintTest/run.sh. The pictures:
// $NIGHTFORGE_RENDER_OUT (a folder outside the repository), if set.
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

// MARK: - Which row speaks

@MainActor func rule() {
    let still = CGPoint(x: 10, y: 10), moved = CGPoint(x: 20, y: 30)

    // The highlight and the mouse: the one that moved last wins.
    var both = RowHintRule()
    both.focus("settings.hud", pointer: still)
    check(both.row == "settings.hud", "the highlight speaks")
    both.hover("settings.notify", inside: true, pointer: moved, focused: "settings.hud")
    check(both.row == "settings.notify", "the mouse moved after the highlight")
    both.focus("settings.gameMode", pointer: moved)
    check(both.row == "settings.gameMode", "the highlight moved after the mouse")

    // A pointer at rest, rows scrolling past under it: not the mouse.
    both.hover("settings.loginItem", inside: true, pointer: moved, focused: "settings.gameMode")
    check(both.row == "settings.gameMode", "a row under a resting pointer says nothing")
    both.hover("settings.loginItem", inside: true, pointer: still, focused: "settings.gameMode")
    check(both.row == "settings.loginItem", "once the pointer moves, it counts")
    both.hover("settings.loginItem", inside: false, pointer: still, focused: "settings.gameMode")
    check(both.row == "settings.gameMode", "leaving the row gives the line back to the highlight")

    // A choice before the row it is in, whichever is entered first.
    for choiceFirst in [false, true] {
        var choice = RowHintRule()
        let entered = choiceFirst ? ["options.upscaling.1", "options.upscaling"] : ["options.upscaling", "options.upscaling.1"]
        for id in entered { choice.hover(id, inside: true, pointer: still, focused: nil) }
        check(choice.row == "options.upscaling.1", "the choice speaks before its row (\(choiceFirst))")
        choice.hover("options.upscaling.1", inside: false, pointer: still, focused: nil)
        check(choice.row == "options.upscaling", "back in the row: the row speaks")
        choice.hover("options.upscaling", inside: false, pointer: still, focused: nil)
        check(choice.row == nil, "outside and no highlight: nothing")
    }

    // A view that went without saying it was left doesn't stay the one that speaks, however long its name.
    var stale = RowHintRule()
    stale.hover("settings.ownWine.with.a.long.name", inside: true, pointer: still, focused: nil)
    stale.hover("settings.hud", inside: true, pointer: moved, focused: nil)
    check(stale.row == "settings.hud", "another row drops what was left under the pointer")
    stale.hover("settings.hud", inside: false, pointer: moved, focused: nil)
    check(stale.row == nil, "and nothing of it comes back")
}

@MainActor func texts() {
    let texts = ["options.frameLimit": "row", "options.graphics.1": "choice", "options.graphics": "layers"]
    check(RowHintRule.text(for: "options.frameLimit.3", in: texts) == "row", "a segment has its row's text")
    check(RowHintRule.text(for: "options.graphics.1", in: texts) == "choice", "a choice has its own")
    check(RowHintRule.text(for: "options.graphics.2", in: texts) == "layers", "a choice without one has the row's")
    check(RowHintRule.text(for: "options.frameLimitX", in: texts) == nil, "a longer name is no segment")
    check(RowHintRule.text(for: nil, in: texts) == nil, "no row, no text")

    RowHints.shared.set("test.row", "text")
    check(RowHints.shared.texts["test.row"] == "text", "the row's text is kept")
    RowHints.shared.set("test.row", nil)
    check(RowHints.shared.texts["test.row"] == nil, "and taken away with it")
}

// MARK: - Every hint fits

/// The arguments of each `.rowHint(…)` in the views, and whether it's in a game's options (the narrower sheet).
@MainActor func callSites() -> [(arguments: String, narrow: Bool, place: String)] {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Sources/Nightforge")
    let files = ((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [])
        .filter { $0.pathExtension == "swift" }.sorted { $0.path < $1.path }
    var sites: [(String, Bool, String)] = []
    for file in files {
        guard let source = try? String(contentsOf: file, encoding: .utf8) else { continue }
        let chars = Array(source)
        var from = source.startIndex
        while let found = source.range(of: ".rowHint(", range: from..<source.endIndex) {
            from = found.upperBound
            var index = source.distance(from: source.startIndex, to: found.upperBound), depth = 1, inText = false
            let start = index
            while index < chars.count, depth > 0 {
                let c = chars[index]
                if inText {
                    if c == "\\" { index += 1 } else if c == "\"" { inText = false }
                } else if c == "\"" { inText = true } else if c == "(" { depth += 1 } else if c == ")" { depth -= 1 }
                index += 1
            }
            let line = source[..<found.lowerBound].split(separator: "\n", omittingEmptySubsequences: false).count
            sites.append((String(chars[start..<max(start, index - 1)]), file.lastPathComponent == "SettingsViews.swift",
                          "\(file.lastPathComponent):\(line)"))
        }
    }
    return sites
}

/// The texts in `L10n.t("…")` inside a call, as the source writes them.
func literals(_ code: String) -> [String] {
    guard let regex = try? NSRegularExpression(pattern: #"L10n\.t\(\s*"((?:[^"\\\n]|\\.)*)""#) else { return [] }
    let range = NSRange(code.startIndex..., in: code)
    return regex.matches(in: code, range: range).compactMap { match in
        Range(match.range(at: 1), in: code).map { String(code[$0]).replacingOccurrences(of: "\\\"", with: "\"") }
    }
}

/// What a `%@` or `%ld` stands for at its longest, so the length counts what the player reads.
func filled(_ text: String, key: String) -> String {
    let value = key.hasPrefix("Apple's D3DMetal") ? "4.0 beta 9" : key.hasPrefix("This game uses") ? "DirectX 11, DirectX 12 · Unreal Engine"
        : "DeadIsland2-Win64-Shipping.exe"
    return text.replacingOccurrences(of: "%@", with: value).replacingOccurrences(of: "%ld", with: "30")
}

/// How many lines the text takes at the foot's font in that width.
func lines(_ text: String, width: CGFloat, size: CGFloat = 12.5) -> Int {
    let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size)]
    let box = CGSize(width: width, height: .greatestFiniteMagnitude)
    let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
    let one = ("X" as NSString).boundingRect(with: box, options: options, attributes: attributes).height
    return Int(((text as NSString).boundingRect(with: box, options: options, attributes: attributes).height / one).rounded())
}

/// The text's width at the foot of the options (520 pt wide, 28 each side, 15 for the light beside it) and of Settings (640).
let narrowWidth: CGFloat = 520 - 56 - 15, wideWidth: CGFloat = 640 - 56 - 15

/// Settings in console mode on a TV: the list of tabs stands beside the page, which keeps OverForm's 704 pt while its text grows.
let consoleWidth: CGFloat = 704 - 15

@MainActor func checkHint(_ text: String, narrow: Bool, _ what: String) {
    check(text.count <= 170, "\(what): \(text.count) characters, 170 at most: \(text)")
    let count = lines(text, width: narrow ? narrowWidth : wideWidth)
    check(count <= 2, "\(what): \(count) lines, two at most: \(text)")
    guard !narrow else { return }
    for scale in [TextLevels.tv, TextLevels.tvLarger] {
        // As small as the foot lets its text get before it cuts it off.
        let count = lines(text, width: consoleWidth, size: TextScale.size(12.5, scale: scale) * RowHintFoot.give)
        check(count <= 2, "\(what): \(count) lines on a TV at \(scale): \(text)")
    }
}

@MainActor func lengths() {
    let sites = callSites()
    // Texts that come from a property of their own: checked below, by asking for them.
    let asked: Set<String> = ["preset.help", "source.note", "frameLimitHint"]
    check(sites.count > 25, "the hints' call sites are found: \(sites.count)")
    var other = Set<String>()
    for site in sites {
        // The choices' modifier hands its value on: those texts are the views' own functions, below.
        if site.arguments.contains("choice:") { continue }
        if literals(site.arguments).isEmpty {
            let expression = site.arguments.split(separator: ",").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            other.insert(expression)
        }
    }
    check(other.subtracting(asked).isEmpty, "a hint from a source this test doesn't know: \(other.subtracting(asked))")

    var direct = GameAnalysis(), legacy = GameAnalysis()
    direct.apis = [.d3d11, .d3d12]
    direct.engine = .unreal
    legacy.apis = [.d3d9]
    var english: [String] = [], german: [String] = []
    for (language, into) in [(AppLanguage.english, 0), (.german, 1)] {
        UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)
        var seen: [(text: String, narrow: Bool, what: String)] = []
        for site in sites where !site.arguments.contains("choice:") {
            for key in literals(site.arguments) { seen.append((filled(L10n.t(key), key: key), site.narrow, site.place)) }
        }
        for preset in GraphicsPreset.allCases { seen.append((preset.help, true, "preset \(preset)")) }
        for source in HomeSources.Source.allCases {
            if let note = source.note { seen.append((note, false, "home \(source)")) }
        }
        // "Frame limit" where the game is held lower (GameOptionsSheet.frameLimitHint), at the longest rates there are.
        seen.append((L10n.t("The game doesn't hold %@ on this Mac. At %@ it runs evenly.", "120 FPS", "60 FPS"), true, "frame limit, held lower"))
        for version in GameVersion.allCases { seen.append((GameOptionsSheet.versionHint(version), true, "version \(version)")) }
        for layer in GraphicsLayer.allCases {
            for (name, analysis) in [("none", nil), ("d3d11", direct), ("d3d9", legacy)] as [(String, GameAnalysis?)] {
                seen.append((GameOptionsSheet.graphicsHint(layer, analysis: analysis), true, "layer \(layer), \(name)"))
            }
        }
        check(seen.count > 45, "the hints are gathered (\(language)): \(seen.count)")
        for hint in seen { checkHint(hint.text, narrow: hint.narrow, "\(language) \(hint.what)") }
        if into == 0 { english = seen.map(\.text) } else { german = seen.map(\.text) }
    }
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    // German is its own text, not the English one over again.
    check(!english.isEmpty && zip(english, german).filter { $0 == $1 }.isEmpty, "every hint has a German of its own")
}

// MARK: - The foot shows the row in focus

/// The pictures' sizes: a MacBook's and a TV's, with its text size.
let sizes: [(name: String, size: CGSize, scale: CGFloat)] = [
    ("mac", CGSize(width: 1440, height: 900), TextLevels.normal), ("tv", CGSize(width: 1920, height: 1080), TextLevels.tv),
]

@MainActor func foot() async {
    UserDefaults.standard.set(AppLanguage.german.rawValue, forKey: AppLanguage.storageKey)
    let model = LibraryModel()
    ModelWorld.steamGame(220_240, "Far Cry® 3")
    await ModelWorld.scan(model)
    guard let game = model.allGames.first else { check(false, "a game for the options"); return }
    var options = GameOptions()
    options.preset = .custom  // "Advanced" open
    GameOptionsStore.save(options, for: game.gameID)

    let rows: [(tab: SettingsView.Tab, row: String, key: String)] = [
        (.general, "settings.saveBattery", "On battery, games run at 30 FPS at most. Takes effect at the next game start."),
        (.advanced, "settings.gameMode", "Games get priority, controllers and headphones respond faster. Turn it off if the sound crackles."),
        (.controller, "settings.overlayChord", "Press both sticks and hold them for 2 seconds: continue, quit the game (also one that hangs) or go to Nightforge."),
        (.storage, "storage.disk", "“Nightforge” is the game engine, the Windows environment and Steam itself – everything besides the games."),
    ]
    for size in sizes {
        DialogRoom.assumedWindow = size.size
        for row in rows {
            var shown: String?
            _ = await draw(SettingsView(tab: row.tab).environmentObject(model), scale: size.scale, dialog: true,
                           picture: "hinweis-einstellungen-\(row.tab)-\(size.name)", size: size.size, bringing: row.row, focusing: row.row,
                           then: { shown = RowHints.shared.text })
            check(shown == L10n.t(row.key), "\(row.row) at \(size.name): the foot shows its text, got \(shown ?? "nothing")")
        }
        // A tab's button has nothing to explain: the line stays empty.
        var none: String?
        _ = await draw(SettingsView(tab: .general).environmentObject(model), scale: size.scale, dialog: true,
                       picture: "hinweis-ohne-\(size.name)", size: size.size, focusing: "settings.tab.0", then: { none = RowHints.shared.text })
        check(none == nil, "no hint on a tab at \(size.name): \(none ?? "")")

        let cards: [(row: String, text: String, picture: String)] = [
            ("options.preset.fastest", GraphicsPreset.fastest.help, "voreinstellung"),
            ("options.graphics.1", GameOptionsSheet.graphicsHint(.dxmt, analysis: nil), "grafikweg"),
            ("options.frameLimit.0", L10n.t("Keeps the frames even."), "bildrate"),
        ]
        for card in cards {
            var shown: String?
            let result = await draw(GameOptionsSheet(game: game, insight: nil, report: {}), scale: size.scale, dialog: true,
                                    picture: "hinweis-spiel-\(card.picture)-\(size.name)", size: size.size, focusing: card.row,
                                    then: { shown = RowHints.shared.text })
            check(result.controls[card.row] != nil, "\(card.row) is there at \(size.name)")
            check(shown == card.text, "\(card.row) at \(size.name): the foot shows its text, got \(shown ?? "nothing")")
        }
    }
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
}

@main struct Main {
    static func main() async {
        await ModelWorld.begin()
        await MainActor.run {
            rule()
            texts()
            lengths()
        }
        await foot()
        await MainActor.run {
            if failures == 0 { print("✓ Hints: which row speaks, two lines in both languages, the foot shows the row in focus") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }
}
