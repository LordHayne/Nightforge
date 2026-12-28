import Foundation

/// The launcher an Epic game runs through when Epic only sells it: legendary lists those games with
/// `customAttributes.ThirdPartyManagedApp` / `ThirdPartyManagedProvider`. Nightforge can't start
/// Ubisoft Connect or the EA app, so these games show as a card that says so – and are never
/// downloaded or started through legendary.
enum OtherLauncher: String, Codable, Equatable {
    case ubisoftConnect, eaApp, other

    /// From the two attribute values Epic gives (either may be nil): "UbisoftConnect" and "Uplay" are
    /// Ubisoft's, "Origin", "EA" and "EADesktop" Electronic Arts'; anything else is another launcher.
    /// Both nil: the game isn't managed by one.
    static func from(app: String?, provider: String?) -> OtherLauncher? {
        guard app != nil || provider != nil else { return nil }
        for value in [provider, app].compactMap({ $0?.lowercased().filter { $0.isLetter || $0.isNumber } }) {
            if value.contains("ubisoft") || value.contains("uplay") || value.contains("ubi") { return .ubisoftConnect }
            if value == "ea" || value.hasPrefix("origin") || value.hasPrefix("ea") || value.contains("electronicarts") { return .eaApp }
        }
        return .other
    }

    var name: String? {
        switch self {
        case .ubisoftConnect: return "Ubisoft Connect"
        case .eaApp: return "EA app"
        case .other: return nil
        }
    }

    /// The card's and the page's one line, and the big button's text.
    var runsLine: String {
        name.map { L10n.t("Runs through %@", $0) } ?? L10n.t("Runs through another launcher")
    }

    /// The page's sentence on why there is no Download or Play.
    var pageNote: String {
        name.map { L10n.t("Nightforge can't start games from %@ yet.", $0) }
            ?? L10n.t("Nightforge can't start games from this launcher yet.")
    }
}

extension AntiCheatBlock {
    /// A game another launcher runs: no anti-cheat, nothing to download or start here. Keeps the
    /// GeForce Now id of the game's profile, when it has one.
    static func other(_ launcher: OtherLauncher, geforceNow: String? = nil) -> AntiCheatBlock {
        var block = AntiCheatBlock(antiCheat: [], geforceNow: geforceNow)
        block.otherLauncher = launcher
        return block
    }
}
