import Foundation

/// Games whose setup waits: their download ended while a game had the Mac (LibraryModel.prepare). Until 29.12.2026 such a
/// game's setup was dropped and came with its first Play, the one moment somebody waits for it. Kept in memory only: after
/// Nightforge's next start its first Play does it, as before.
@MainActor
final class PrepareQueue {
    private(set) var waiting: [GameID] = []
    private var watch: Task<Void, Never>?
    /// How often it looks, and how many looks in a row have to find the Mac free: a minute. A setup installs into the Windows
    /// folder every game shares, and right after a game the next one often follows ("Play Again", another cover).
    var pause: Duration = .seconds(15)
    static let calmLooks = 4

    private let busy: () -> Bool
    /// Sets the game up, back once that's done: one after the other, and the Mac has to be free for each.
    private let setUp: (GameID) async -> Void

    init(busy: @escaping () -> Bool, setUp: @escaping (GameID) async -> Void) {
        (self.busy, self.setUp) = (busy, setUp)
    }

    func add(_ game: GameID) {
        if !waiting.contains(game) { waiting.append(game) }
        guard watch == nil else { return }
        watch = Task {
            while !waiting.isEmpty {
                var calm = 0
                while calm < Self.calmLooks {
                    try? await Task.sleep(for: pause)
                    calm = busy() ? 0 : calm + 1
                }
                await setUp(waiting.removeFirst())
            }
            watch = nil
        }
    }
}
