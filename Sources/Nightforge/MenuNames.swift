import Foundation

/// Every display name of the 0.4 menu rebuild (docs/ENTWURF-MENUES.md, the "Platzhalter"), in ONE place.
/// The texts are placeholders: the German ones sit in Strings.swift under the same English keys, and
/// renaming a thing means changing its line here and its entry there – nowhere else.
enum MenuNames {
    /// A: the first stellung, beautiful and smooth (MetalFX where it helps, an even frame rate, the
    /// display's resolution untouched). Was "Automatic".
    static var stellungA: String { L10n.t("Automatic") }
    /// B: the fast one, MetalFX without a frame limit, for shooters and fast games. Was "Fastest".
    static var stellungB: String { L10n.t("Fastest") }
    /// The safest way, kept behind "Advanced". Was "Most compatible".
    static var verträglich: String { L10n.t("Most compatible") }
    /// The one choice both stellungen sit in (was "Graphics").
    static var grafikWahl: String { L10n.t("Graphics") }
    /// The fold-away part of the options (was "Expert options").
    static var erweitert: String { L10n.t("Advanced") }
    /// H: the first settings tab, holding stores, Home and the basics (was "General"). The last tab is `erweitert`.
    static var tabAllgemein: String { L10n.t("General") }
    /// K: "doesn't start?" button that opens the options (was "Choose graphics yourself …").
    static var optionenÖffnen: String { L10n.t("Open options …") }
}
