import Foundation

/// A GeForce Now game id for a game the profiles know only under its Steam app ID: Epic sells
/// Skull and Bones, Ubisoft Connect runs it, and the list has it as Steam 2853730 with its
/// `geforceNow`. Found by title, and only when exactly one profile has that title – two games under
/// one name, or none, give no button.
enum GeforceNowTitles {
    /// "SKULL AND BONES™" and "Skull  and Bones" are one title: case, accents, ™ ® ©, other marks
    /// and runs of spaces don't count; apostrophes join ("Baldur's" = "baldurs"). Unlike
    /// `DuplicateGames.titleKey`, editions ("Deluxe Edition") stay: they could be another game.
    static func key(_ name: String) -> String {
        let folded = name.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "&", with: " and ")
        return folded.filter { !"'’‘`´™®©".contains($0) }
            .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// `profiles`: (name, geforceNow) of every profile that has one. Nil unless exactly one has `title`'s name.
    static func id(for title: String, in profiles: [(name: String, geforceNow: String)]) -> String? {
        let wanted = key(title)
        guard !wanted.isEmpty else { return nil }
        let matching = profiles.filter { key($0.name) == wanted }
        return matching.count == 1 ? matching[0].geforceNow : nil
    }
}
