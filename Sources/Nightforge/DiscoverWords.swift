import SwiftUI

/// What "Discover" says of a game, in its few words: the sign and the word for how it does here, the reason, the price.
struct DiscoverSign: Equatable {
    let symbol: String
    let word: String
    let color: Color

    init(_ verdict: DiscoverVerdict) {
        let level = verdict.compatibility.level
        if verdict.macVersion, verdict.runs {
            (symbol, word, color) = ("laptopcomputer", L10n.t("Mac version"), Theme.ink)
        } else if verdict.cloudOnly {
            (symbol, word, color) = ("cloud.fill", L10n.t("Only on GeForce Now"), Theme.mutedColor)
        } else {
            (symbol, word, color) = (level.symbol, level.label, level.color)
        }
    }
}

enum DiscoverWords {
    /// Why Nightforge says so, in one sentence; nil where it knows no more than the word itself.
    static func reason(_ verdict: DiscoverVerdict) -> String? {
        let rating = verdict.compatibility
        if verdict.cloudOnly { return L10n.t("The anti-cheat needs Windows itself.") }
        if verdict.macVersion, verdict.runs { return L10n.t("Made for the Mac, says the store") }
        if rating.level == .great, !rating.testedOn.isEmpty { return L10n.t("Tested on %@", rating.testedOn.joined(separator: ", ")) }
        return rating.note
    }

    /// The price as the store writes it, but for the gap before the €: Steam leaves none, and GOG's prices stand beside it. Nil
    /// where the store gave none.
    static func price(_ entry: DiscoverEntry) -> String? {
        guard let price = entry.price else { return nil }
        return price.isFree ? L10n.t("Free") : price.text.map(spaced)
    }

    static func before(_ entry: DiscoverEntry) -> String? { entry.price?.beforeText.map(spaced) }

    private static func spaced(_ text: String) -> String {
        guard text.last == "€", text.dropLast().last?.isNumber == true else { return text }
        return text.dropLast() + "\u{a0}€"
    }

    /// "−75 %".
    static func discount(_ percent: Int) -> String { "−" + Format.percent(percent) }

    /// How long the price or the gift lasts, where the store says so.
    static func until(_ entry: DiscoverEntry) -> String? {
        (entry.freeUntil ?? entry.saleEnds).map { L10n.t("until %@", day($0)) }
    }

    /// "4. Januar", "January 4": the month as the card of Epic's free game writes it (`EpicFreeCard.day`).
    static func day(_ date: Date, german: Bool = AppLanguage.current.resolved == .german) -> String {
        date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: german ? "de_DE" : "en_US")))
    }

    /// Over a panel of "Today": what it's there for, and until when. `dated`: false on the game's page, where the prices say it.
    static func kicker(_ pick: DiscoverToday.Pick, dated: Bool = true) -> String {
        let slot = pick.slot.title
        switch pick.slot {
        case .deal, .free: return !dated ? slot : [slot, until(pick.card.lead.entry)].compactMap { $0 }.joined(separator: " · ")
        case .forYou: return pick.like.map { slot + " · " + L10n.t("like %@", $0) } ?? slot
        case .new, .popular: return slot
        }
    }

    /// Stores that didn't answer: "Epic Games nicht erreichbar".
    static func away(_ stores: [Provider]) -> String? {
        stores.isEmpty ? nil : L10n.t("Couldn't reach %@", stores.map(\.label).joined(separator: ", "))
    }

    /// The line of facts under a game's page: what the stores say, and what others report. A store that says nothing is left out.
    static func facts(_ card: DiscoverCard) -> [(label: String, text: String)] {
        var facts: [(label: String, text: String)] = []
        let genres = card.tags.compactMap(StoreFacts.tagName).prefix(3)
        if !genres.isEmpty { facts.append((L10n.t("Genre"), genres.joined(separator: " · "))) }
        let modes = PlayMode.shown(card.offers.lazy.map(\.entry.modes).first { !$0.isEmpty } ?? [])
        if !modes.isEmpty { facts.append((L10n.t("Ways to play"), modes.prefix(3).map(\.label).joined(separator: " · "))) }
        if let controller = card.offers.lazy.compactMap(\.entry.controller).first { facts.append((L10n.t("Controller"), controller.label)) }
        if let released = card.lead.entry.released {
            facts.append((L10n.t("Released"), released.formatted(.dateTime.day().month(.abbreviated).year().locale(L10n.locale))))
        }
        // Somebody else's list: with its name, and no word of ours.
        if let reported = card.verdict.reported { facts.append((SourceHint.name(of: reported.source), L10n.t("Others ran it on a Mac"))) }
        return facts
    }

    /// All of a panel or a cover for VoiceOver.
    static func spoken(_ card: DiscoverCard, kicker: String? = nil, owned: Bool = false) -> String {
        let entry = card.lead.entry
        let price = price(entry).map { "\($0), \(entry.gameID.provider.label)" }
        let discount = card.discount > 0 ? discount(card.discount) : nil
        return [kicker, card.title, DiscoverSign(card.verdict).word, owned ? L10n.t("In your library") : price, owned ? nil : discount]
            .compactMap { $0 }.joined(separator: ". ")
    }
}

extension DiscoverRow {
    var title: String {
        switch self {
        case .deals: return L10n.t("Deals")
        case .popular: return L10n.t("Popular")
        case .new: return L10n.t("New")
        case .freeToKeep: return L10n.t("For free")
        }
    }

    /// The stores' own pages for it, for when none of them answers here.
    var browserPages: [(store: Provider, page: URL)] {
        DiscoverSource.all.filter { $0.row == self }.compactMap { source in browserPage(source.provider).map { (source.provider, $0) } }
    }
}

extension DiscoverToday.Slot {
    var title: String {
        switch self {
        case .deal: return L10n.t("Deal")
        case .free: return L10n.t("For free")
        case .new: return L10n.t("New")
        case .popular: return L10n.t("Popular")
        case .forYou: return L10n.t("For you")
        }
    }
}

extension DiscoverCard {
    var title: String { lead.entry.title }
}
