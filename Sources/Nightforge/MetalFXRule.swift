import Foundation

/// When MetalFX upscales a game's picture, as pure functions (decided 14.12.2026, docs/recherche/leistung-audit-2026-12.md 3.1).
/// MetalFX renders the game below the window's pixels and scales up to them. On a screen without Retina pixels
/// (a TV at 1920×1080 without scaling, an external monitor) the window has no more pixels than the game draws,
/// so the upscaled frame is scaled down again: GPU time for nothing, a lower frame rate and no sharper picture.
/// A profile that rules MetalFX out holds in every case.
enum MetalFXRule {
    /// "Most sharp & smooth" (Automatic): on with the global switch, no profile veto, and a Retina screen.
    static func automatic(sharpAndSmooth: Bool, profileForbids: Bool, retina: Bool) -> Bool {
        sharpAndSmooth && !profileForbids && retina
    }

    /// "Fastest": the highest frame rate. MetalFX only where it can give some: a Retina screen and no veto.
    /// The global "Sharp & smooth" switch does not count here: the choice is the player's own.
    static func fastest(profileForbids: Bool, retina: Bool) -> Bool {
        !profileForbids && retina
    }

    /// "Balanced" (saved choices only, `GameOptionsStore.migrateBalanced`): as before, on unless the profile forbids it.
    static func balanced(profileForbids: Bool) -> Bool {
        !profileForbids
    }
}
