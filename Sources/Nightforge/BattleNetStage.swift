import AppKit
import Foundation

/// What the stage (SignInStage) says while Blizzard's windows are the player's to use for setting up Battle.net or for
/// installing a game: where Nightforge is in it, and the one line that says what to do. The sign-in itself stays
/// the stage's own wording (SignInWords).
@MainActor
final class BattleNetStage: ObservableObject {
    static let shared = BattleNetStage()

    enum Kind: Equatable {
        case setup
        case install(code: String, name: String)
    }

    enum Phase: Equatable {
        /// Setup: Blizzard's installer is being fetched and checked.
        case fetching
        /// Setup: its window is open; the player goes through it, and the client appears.
        case installerOpen
        /// Setup: the client is there, signed in is the stage's stock way (the client's sign-in window).
        case signIn
        /// Install: the game's page is open in the client.
        case pageOpen
        /// Install: the Agent is downloading; the client has stepped back.
        case downloading(Double?)
    }

    @Published private(set) var kind: Kind?
    @Published private(set) var phase = Phase.fetching
    /// Where Blizzard's window stands on the stage (the frame around it), nil while none is up.
    @Published var windowFrame: CGRect?
    /// The installer's process, for bringing its window forward again.
    var installer: pid_t?
    var task: Task<Void, Never>?
    var pointerBrought: Int?

    /// This stage's own words and slot are up (not the stock sign-in).
    var isActive: Bool { kind != nil && phase != .signIn }

    func begin(_ kind: Kind, phase: Phase) {
        end()
        self.kind = kind
        self.phase = phase
    }

    func set(_ phase: Phase) {
        guard kind != nil, self.phase != phase else { return }
        self.phase = phase
    }

    func end() {
        task?.cancel()
        task = nil
        kind = nil
        windowFrame = nil
        installer = nil
        pointerBrought = nil
    }

    // MARK: Words

    /// The stage's title and its one line; nil where the stock sign-in words stand.
    nonisolated static func words(kind: Kind?, phase: Phase) -> (title: String, line: String)? {
        switch (kind, phase) {
        case (.setup?, .fetching):
            return (L10n.t("Setting up Battle.net"),
                    L10n.t("Nightforge gets Blizzard's installer and checks that it is Blizzard's."))
        case (.setup?, .installerOpen):
            return (L10n.t("Follow Blizzard's installer"),
                    L10n.t("Its window is open. Nightforge carries on by itself once Battle.net is installed."))
        case (.install(_, let name)?, .pageOpen):
            return (L10n.t("Press Install in the Battle.net window"),
                    L10n.t("%@'s page is open. Nightforge shows the progress once the download starts.", name))
        case (.install(_, let name)?, .downloading):
            return (L10n.t("%@ is downloading", name),
                    L10n.t("Battle.net downloads in the background. The game appears in your library when it's done."))
        default:
            return nil
        }
    }

    /// The message when the installer can't be used: Blizzard's download page opens instead.
    nonisolated static func failureText(_ failure: BattleNetSetup.Failure) -> String {
        switch failure {
        case .notFromBlizzard:
            return L10n.t("The installer isn't signed by Blizzard, so Nightforge didn't open it. Blizzard's download page is open instead.")
        case .notFetched, .notUnpacked:
            return L10n.t("Nightforge couldn't get Blizzard's installer. Blizzard's download page is open: get Battle.net from there.")
        }
    }
}
