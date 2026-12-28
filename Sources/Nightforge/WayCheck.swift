import CryptoKit
import Foundation

/// A look at the graphics ways without a game (wrapper/way-check.c, docs/ENTWURF-SELBSTTEST.md): does each one start, draw
/// what it is told – by the parts games lean on: textures, compute, geometry shaders, depth, blending – and keep macOS's
/// locks whole after a signal? Some three seconds a way, in Steam's Wine session, with no
/// window, no Dock icon and no sound, while no game runs; Play ends it at once. It runs again only when something it stands
/// on has changed: macOS, Wine, the DLLs of a way, Nightforge's library (`stamp`).
///
/// What it finds is a hint about the technology, not about a game: a way that failed twice in a row goes to the end for games
/// that have never started here (`LaunchHealth.startWays`, `avoid`). A way a game proved, a tested profile, the player's own
/// choice and games with an anti-cheat stay as they are. If every way fails, the fault lies elsewhere and nothing moves.
/// The result stays on this Mac, in the log and in the settings.
enum WayCheck {
    /// Not WineD3D: it is always last anyway.
    static let layers: [GraphicsLayer] = [.dxmt, .d3dmetal, .dxvk]
    /// What a way is known to lack, left out of its check. DXVK: MoltenVK has no geometry shaders.
    static let lacking: [GraphicsLayer: String] = [.dxvk: "geometry"]
    /// How long the lock step goes on. Without the fix for REANIMAL it fails within 0.1 s (23.12.2026, 6 of 6).
    static let lockSeconds = 1
    /// The program ends itself 15 s after its lock step should have; what is still there then is ended from here.
    static let limit: TimeInterval = 25
    /// Runs that couldn't tell, before it waits for the next change.
    static let mostTries = 3

    enum Verdict: Equatable {
        case fine
        /// The step that failed and how: "locks crash 0xc000001d".
        case failed(String)
        /// Stopped, no shader compiler, no word at all: tells nothing about the way.
        case unknown

        /// From the program's lines; anything else in its output (Wine's, MoltenVK's) is passed over.
        init(output: String) {
            let lines = output.split(whereSeparator: \.isNewline).map(String.init)
            if let no = lines.first(where: { $0.hasPrefix("no ") }) {
                self = .failed(String(no.dropFirst(3)))
            } else if lines.contains("done"), ["ok start", "ok picture", "ok shaders", "ok locks"].allSatisfy(lines.contains) {
                self = .fine
            } else {
                self = .unknown
            }
        }

        /// Whether the program has said its last word: it may linger after a crash.
        static func isLast(_ output: String) -> Bool {
            output.split(whereSeparator: \.isNewline).contains { line in
                line == "done" || line.hasPrefix("can't ") || line.hasPrefix("no ") && (line.contains(" crash ") || line.contains(" hang "))
            }
        }
    }

    struct Record: Codable, Equatable {
        var stamp: String
        var at: Date
        /// By the layer's name; `failed` with the step.
        var fine: [String] = []
        var failed: [String: String] = [:]
        var tries = 1

        /// Every layer got an answer.
        func complete(_ layers: [GraphicsLayer]) -> Bool {
            layers.allSatisfy { fine.contains($0.rawValue) || failed[$0.rawValue] != nil }
        }
    }

    static func due(_ record: Record?, stamp: String, layers: [GraphicsLayer]) -> Bool {
        guard !layers.isEmpty else { return false }
        guard let record, record.stamp == stamp else { return true }
        return !record.complete(layers) && record.tries < mostTries
    }

    /// The layers to keep from the front. None from another stamp, and none unless another way was fine: only then the
    /// check itself had its footing.
    static func avoided(_ record: Record?, stamp: String) -> Set<GraphicsLayer> {
        guard let record, record.stamp == stamp, !record.fine.isEmpty else { return [] }
        return Set(record.failed.keys.compactMap(GraphicsLayer.init(rawValue:)))
    }

    /// Two runs' word on a way: failed only where both failed.
    static func settled(_ first: Verdict, again: () async -> Verdict) async -> Verdict {
        guard case .failed(let step) = first else { return first }
        switch await again() {
        case .failed: return .failed(step)
        case .fine: return .fine
        case .unknown: return .unknown
        }
    }

    // MARK: - What it stands on

    static func stamp(macOS: String, wine: String, d3dMetal: String?, library: String?, files: [String]) -> String {
        let text = ([macOS, wine, d3dMetal ?? "-", library ?? "-"] + files).joined(separator: "\n")
        return SHA256.hash(data: Data(text.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// kern.osversion, "26D5034f": changes with every macOS update, a security response included.
    static var macOSBuild: String {
        var size = 0
        guard sysctlbyname("kern.osversion", nil, &size, nil, 0) == 0, size > 1 else { return "" }
        var text = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.osversion", &text, &size, nil, 0) == 0 else { return "" }
        return String(cString: text)
    }

    private static func note(of file: URL) -> String {
        let facts = try? FileManager.default.attributesOfItem(atPath: file.path)
        let size = (facts?[.size] as? Int) ?? 0, changed = (facts?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(file.lastPathComponent) \(size) \(Int(changed))"
    }

    static func stampNow(wine: URL) -> String {
        let system = Engine.prefix.appendingPathComponent("drive_c/windows/system32", isDirectory: true)
        let files = ["d3d11.dll", "dxgi.dll", "winemetal.dll", "d3d12.dll", "d3dcompiler_47.dll"].map { note(of: system.appendingPathComponent($0)) }
        return stamp(macOS: macOSBuild, wine: wine.path, d3dMetal: Engine.deployedD3DMetalVersion(wine: wine),
                     library: DockHider.fingerprint(), files: files + [Engine.installedComponentNow(Engine.dxvkID)?.path ?? "-", program.map(note) ?? "-"])
    }

    // MARK: - The record

    private static let key = "wayCheck"
    static var record: Record? {
        get { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Record.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: key) }
    }

    /// For a start: the layers to keep from the front as things stand now.
    static func avoidedNow() -> Set<GraphicsLayer> {
        guard let record, !record.failed.isEmpty, let wine = Engine.installedWineNow() else { return [] }
        return avoided(record, stamp: stampNow(wine: wine))
    }

    // MARK: - The run

    /// A test sets its own.
    nonisolated(unsafe) static var program = Bundle.main.url(forResource: "way-check", withExtension: "exe")
    /// `defaults write io.github.lordhayne.nightforge wayCheckOff -bool true` keeps it from running.
    private static var off: Bool { UserDefaults.standard.bool(forKey: "wayCheckOff") }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var running: DetachedProcess?
    nonisolated(unsafe) private static var stops = 0
    static var stopsNow: Int { lock.withLock { stops } }
    @MainActor private static var waiting: Task<Void, Never>?

    /// Ends a run at once: a game is about to start.
    static func stop() {
        let pid: pid_t? = lock.withLock {
            stops += 1
            guard let running, running.isRunning else { return nil }
            return running.processIdentifier
        }
        if let pid, pid > 1 { kill(pid, SIGKILL) }
    }

    /// Once Steam has come up: when nothing has gone on for a while, the ways are looked at, if anything changed. A test hands
    /// in what is asked and the check.
    @MainActor static func whenQuiet(every pause: Duration = .seconds(30), busy: @escaping @MainActor () -> Bool,
                                     engine: @escaping @Sendable () async -> URL? = { await Engine.installedWine() },
                                     quiet: @escaping @Sendable () async -> Bool = {
                                         await Engine.offMain { Engine.steamRunningKnown == true && Engine.windowsGameRunningKnown == false }
                                     },
                                     check: @escaping @Sendable (URL, Int) async -> Bool = { await run(wine: $0, since: $1) }) {
        guard waiting == nil, !off, program != nil else { return }
        waiting = Task { @MainActor in
            defer { waiting = nil }
            for _ in 0..<60 {
                try? await Task.sleep(for: pause)
                guard !Task.isCancelled else { return }
                if busy() { continue }
                // Counted before anything is asked: a Play from here on calls the check off, also one that comes before its
                // first program. Counted in `run`, it went unseen, and the check ran beside the game's start.
                let stopped = stopsNow
                // Asked for each time: an update may have come in meanwhile.
                guard let wine = await engine() else { return }
                guard await quiet(), !busy() else { continue }
                if await check(wine, stopped) { return }
            }
        }
    }

    /// False: a Play stopped it, and it wants another quiet moment. `stopped`: the stops counted as that moment was looked for.
    static func run(wine: URL, since stopped: Int) async -> Bool {
        let stamp = await Engine.offMain { stampNow(wine: wine) }
        let layers = Self.layers.filter {
            $0 == .d3dmetal ? Engine.d3dMetalReady : $0 == .dxvk ? Engine.installedComponentNow(Engine.dxvkID) != nil : true
        }
        let before = record
        guard Engine.isGPTKCapable(wine: wine), due(before, stamp: stamp, layers: layers) else { return true }
        let began = Date()
        @Sendable func still() -> Bool { stopsNow == stopped }
        guard let new = await looked(at: layers, stamp: stamp, before: before, now: began, still: still, look: { layer in
            await Engine.offMain { look(at: layer, wine: wine, still: still) }
        }) else {
            GameLog.note("Way check: stopped, a game starts")
            return false
        }
        record = new
        GameLog.note(line(new, layers: layers, seconds: Date().timeIntervalSince(began)))
        return true
    }

    /// Every layer in turn, a failed one twice; nil once it is to stop, whatever it had found by then.
    static func looked(at layers: [GraphicsLayer], stamp: String, before: Record?, now: Date, still: () -> Bool,
                       look: (GraphicsLayer) async -> Verdict) async -> Record? {
        var new = Record(stamp: stamp, at: now, tries: before?.stamp == stamp ? (before?.tries ?? 0) + 1 : 1)
        for layer in layers {
            guard still() else { return nil }
            let first = await look(layer)
            let verdict = await settled(first) { still() ? await look(layer) : .unknown }
            switch verdict {
            case .fine: new.fine.append(layer.rawValue)
            case .failed(let step): new.failed[layer.rawValue] = step
            case .unknown: break
            }
        }
        return still() ? new : nil
    }

    static func line(_ record: Record, layers: [GraphicsLayer], seconds: Double) -> String {
        "Way check without a game: " + layers.map { layer in
            if let step = record.failed[layer.rawValue] { return "\(layer.rawValue) failed twice (\(step))" }
            return layer.rawValue + (record.fine.contains(layer.rawValue) ? " fine" : " no answer")
        }.joined(separator: ", ") + String(format: ", %.1f s", seconds)
    }

    /// The program's environment: a direct start's, with the layer's DLLs by a variable instead of the registry. D3DMetal
    /// gets what a game without an anti-cheat gets (D3DMetalPace), its permit from a home of the check's own: the one of a
    /// game that starts meanwhile is never touched.
    static func environment(for layer: GraphicsLayer, base: [String: String], overrides: [String: String], home: URL) -> [String: String] {
        var environment = base
        let off = base["WINEDLLOVERRIDES"].map { [$0] } ?? []
        environment["WINEDLLOVERRIDES"] = (off + overrides.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value == "native" ? "n" : $0.value == "builtin" ? "b" : $0.value)" }).joined(separator: ";")
        if layer == .d3dmetal {
            environment[D3DMetalPace.marker] = "1"
            environment["HOME"] = home.path
        }
        if layer == .dxvk {  // no files beside it
            environment["DXVK_STATE_CACHE"] = "0"
            environment["DXVK_LOG_LEVEL"] = "none"
        }
        return environment
    }

    static func arguments(for layer: GraphicsLayer, program: URL) -> [String] {
        [Engine.windowsPath(of: program), layer == .d3dmetal ? "dx12" : "dx11", String(lockSeconds)] + (lacking[layer].map { ["-" + $0] } ?? [])
    }

    /// The program for a layer: the app's own, for DXVK a copy with its DLLs beside it, as a game has them (Engine.placeDXVK).
    private static func placed(for layer: GraphicsLayer, in folder: URL) throws -> URL? {
        guard let program, layer == .dxvk else { return program }
        guard let dxvk = Engine.installedComponentNow(Engine.dxvkID) else { return nil }
        let own = folder.appendingPathComponent("dxvk", isDirectory: true), copy = own.appendingPathComponent(program.lastPathComponent)
        try? FileManager.default.removeItem(at: own)
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: program, to: copy)
        Engine.placeDXVK(true, dxvkDir: dxvk, installDir: own)
        // Without its DLL the prefix's would answer for it: DXMT's.
        return FileManager.default.fileExists(atPath: own.appendingPathComponent("d3d11.dll").path) ? copy : nil
    }

    private static func look(at layer: GraphicsLayer, wine: URL, still: () -> Bool) -> Verdict {
        let folder = Engine.supportDir.appendingPathComponent("way-check", isDirectory: true)
        let output = folder.appendingPathComponent("\(layer.rawValue).txt"), home = folder.appendingPathComponent("home", isDirectory: true)
        let permit = home.appendingPathComponent("Library/Application Support/Nightforge/\(D3DMetalPace.permitName)")
        do {
            guard let program = try placed(for: layer, in: folder) else { return .unknown }
            try FileManager.default.createDirectory(at: permit.deletingLastPathComponent(), withIntermediateDirectories: true)
            let text = D3DMetalPace.permit(limit: 0, gameFolder: Engine.windowsPath(of: program.deletingLastPathComponent()), handsOff: false, d3dMetal: true)
            try (text ?? "").write(to: permit, atomically: true, encoding: .utf8)
            // Made anew, never through a link: the folder stays writable for Windows programs in the sandbox.
            try? FileManager.default.removeItem(at: output)
            try Data().write(to: output, options: .withoutOverwriting)
            let process = try WineSandbox.process(wine, arguments(for: layer, program: program))
            let base = Engine.environment(wine: wine).merging(Engine.directLaunchEnvironment(avx: true, d3dMetal: layer == .d3dmetal, upscaling: false)) { $1 }
            process.environment = environment(for: layer, base: base.filter { !$0.value.isEmpty },
                                              overrides: Engine.layerOverrides(layer, d3dMetalEngine: true), home: home)
            // Not in a game's folder, where it would count as a game (GameProcesses.runsFrom), and what a way may write there
            // stays in the check's own.
            process.currentDirectoryURL = folder
            let file = try FileHandle(forWritingTo: output)
            defer { try? file.close() }
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = file
            process.standardError = FileHandle.nullDevice
            process.qualityOfService = .utility
            guard lock.withLock({ running = process; return true }), still() else { return .unknown }
            try process.run()
            let end = Date().addingTimeInterval(limit)
            var lastWord: Date?
            func said() -> String { (try? Data(contentsOf: output)).map { String(decoding: $0, as: UTF8.self) } ?? "" }
            while process.isRunning, still(), Date() < end, lastWord.map({ Date().timeIntervalSince($0) < 1 }) ?? true {
                if lastWord == nil, Verdict.isLast(said()) { lastWord = Date() }
                usleep(50_000)
            }
            // After a crash the Windows side is gone, but its process may stay (seen 23.12.2026).
            if process.isRunning, process.processIdentifier > 1 { kill(process.processIdentifier, SIGKILL) }
            return still() ? Verdict(output: said()) : .unknown
        } catch {
            return .unknown
        }
    }
}

extension LaunchHealth {
    /// `attempts` with the ways on these layers at the end, in their order.
    static func avoiding(_ layers: Set<GraphicsLayer>, _ attempts: [LaunchAttempt]) -> [LaunchAttempt] {
        attempts.filter { !layers.contains($0.graphics) } + attempts.filter { layers.contains($0.graphics) }
    }
}
