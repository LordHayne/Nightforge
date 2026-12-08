import Foundation

/// Watches Battle.net's product.db, so that an install or an update shows on the card at once, not at the next
/// scan. Only a change of what the cards show brings a scan (`signature`): the Agent may write the file every
/// few seconds during a download, and the progress has its own, cheaper look (watchDownloads).
@MainActor
final class BattleNetWatch {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var pending: Task<Void, Never>?
    private var lastSignature: [String]?
    private var onChange: (() -> Void)?
    private let file: URL
    private let quiet: Duration

    init(file: URL = BattleNetLibrary.Client.mac.database, quiet: Duration = .seconds(2)) {
        self.file = file
        self.quiet = quiet
    }

    /// What the cards show of a list: no progress, no sizes.
    nonisolated static func signature(_ installs: [ProductDB.Install]?) -> [String]? {
        installs?.map { "\($0.code)|\($0.installed)|\($0.playable)|\($0.updateComplete)|\($0.operation.map { String($0.rawValue) } ?? "-")|\($0.version)" }.sorted()
    }

    /// Starts watching, or stops when the store isn't connected. Safe to call after every scan.
    func run(connected: Bool, onChange: @escaping () -> Void) {
        guard connected else { return stop() }
        self.onChange = onChange
        guard sources.isEmpty else { return }
        arm()
        if lastSignature == nil { lastSignature = Self.signature(BattleNetLibrary.read(file)) }
    }

    func stop() {
        sources.forEach { $0.cancel() }
        sources = []
        pending?.cancel()
        pending = nil
        onChange = nil
        lastSignature = nil
    }

    /// The Agent's folder (the file may be replaced) and the file itself (written in place). Nothing to watch
    /// where the client has left no list; the next scan tries again.
    private func arm() {
        sources.forEach { $0.cancel() }
        sources = [file.deletingLastPathComponent(), file].compactMap { url in
            let descriptor = open(url.path, O_EVTONLY)
            guard descriptor >= 0 else { return nil }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .extend, .delete, .rename], queue: .main)
            source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.changed() } }
            source.setCancelHandler { close(descriptor) }
            source.resume()
            return source
        }
    }

    /// Events come in bursts: one look after a quiet moment.
    private func changed() {
        guard pending == nil else { return }
        pending = Task { [weak self, quiet] in
            try? await Task.sleep(for: quiet)
            guard let self, !Task.isCancelled else { return }
            self.pending = nil
            self.arm()  // a replaced file is another file now
            let file = self.file
            let signature = await Task.detached(priority: .utility) { Self.signature(BattleNetLibrary.read(file)) }.value
            guard signature != nil, signature != self.lastSignature else { return }
            self.lastSignature = signature
            self.onChange?()
        }
    }
}
