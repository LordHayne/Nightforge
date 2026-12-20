import Darwin
import Foundation
import IOKit

/// A game whose picture stands still: in front over the whole screen, and it draws nothing any more (docs/ENTWURF-SMARTER-START.md,
/// 3.3a). Dead Island 2 on D3DMetal crashed 21 s after its picture on 13.12.2026, twice, and its black window stayed until the
/// player closed it. Without Screen Recording Nightforge can't see the picture, only what the game does: whether its processes
/// hand the GPU any work (GPUWork), whether they or the Mac use the processor, and whether its layer counts frames.
///
/// A black window alone is nothing – loading screens are black. It counts only when every sign agrees for `span`, the game in
/// front all along and the player not at it: no GPU work from the game's processes after there had been some, the processor
/// quiet (a loading screen or shaders being translated keep it busy, MTLCompilerService's work included through the Mac's
/// share), and no new frame line where the layer writes them. Without data – no Metal device of the game's found, no
/// processor time – nothing counts.
struct StillPicture {
    struct Look: Equatable {
        var now: Date
        /// The game has the front and its window covers the screen it's on.
        var onScreen: Bool
        /// Not the game's moment: the curtain or the overlay is up, something asks, another window lies over it, the
        /// display sleeps, the game is stopped.
        var handsOff: Bool
        /// Seconds since the last key, click, pointer move or pad input.
        var idleFor: TimeInterval
        /// The GPU work of the game's processes so far; nil when none of them has a Metal device.
        var gpu: GPUWork.Sample?
        /// Their processor time so far.
        var cpu: TimeInterval?
        /// The whole Mac's processor time so far, every core.
        var macCPU: TimeInterval?
        /// The game's frame-rate lines in the log so far; nil where its layer writes none (WineD3D, D3DMetal without a limit of
        /// Nightforge's). D3DMetal's count here, though they prove no way (LaunchHealth.drewFrames): a new line only ever
        /// says that the picture isn't standing still.
        var frameLines: Int?
    }

    /// What a look needs from off the main thread (LibraryModel.stillLook): the game's processes, whether one of their
    /// windows fills the screen, their GPU work and processor time, the Mac's, and whether they're stopped (the overlay).
    struct Seen: Sendable {
        var pids: Set<pid_t>
        var fills: Bool
        var gpu: GPUWork.Sample?
        var cpu: TimeInterval?
        var macCPU: TimeInterval?
        var stopped: Bool
    }

    /// What the stretch of agreeing looks showed, for wine.log.
    struct Finding: Equatable {
        var seconds: TimeInterval
        /// The GPU time the game had used before it stopped.
        var gpuBefore: TimeInterval
        /// Its processes' share of one core over the stretch.
        var gameCPU: Double
        /// The Mac's cores in use over it.
        var macCPU: Double
        /// Its layer counts frames, and none came.
        var framesCounted: Bool

        var line: String {
            "in front over the whole screen, no GPU work for \(Int(seconds)) s after \(String(format: "%.1f", gpuBefore)) s of it, "
                + "its processor \(Int((gameCPU * 100).rounded())) % of a core, the Mac \(String(format: "%.2f", macCPU)) cores"
                + (framesCounted ? ", no new frame line" : ", its layer counts no frames")
        }
    }

    enum Verdict: Equatable {
        case none
        /// The signs agree over two looks or more, not for long enough yet: nothing is confirmed meanwhile.
        case suspect
        case still(Finding)
    }

    /// How long every sign must agree: long enough that a title screen waiting for a player who stepped away rarely gets
    /// there, short enough to end well inside the watch's three minutes (Dead Island 2 froze 21 s after its picture).
    static let span: TimeInterval = 45
    /// No input for this long: a player at the game sees it move.
    static let quietInput: TimeInterval = 10
    /// GPU time the game's processes must have used before: their device draws its picture, not a helper's.
    static let workBefore: TimeInterval = 0.1
    /// Less than this share of one core for the game's processes …
    static let gameCPU = 0.05
    /// … and fewer cores than this for the whole Mac.
    static let macCPU = 1.0

    /// The first look of the stretch the signs agree in.
    private var first: Look?
    /// The same without asking for the player's hands: its first look, and how long it lasted when the game was last in front.
    private var quiet: Look?
    private var quietFor: TimeInterval = 0

    /// The game has handed the GPU nothing for `quietInput` while it was in front, and the processor is as quiet as for a still
    /// picture – whatever the player does: who sits before a black screen moves the mouse and presses keys. Not enough to
    /// count against the way while it runs; but nothing is confirmed meanwhile, and a player who quits then quits a picture
    /// that stood still (LaunchHealth.quitEnd). What was seen last holds while the overlay is open: quitting goes through it.
    var stands: Bool { quietFor >= Self.quietInput }

    private mutating func noteQuiet(_ look: Look) {
        guard look.onScreen, !look.handsOff, let gpu = look.gpu, gpu.busy >= Self.workBefore else {
            quiet = nil
            return
        }
        guard let first = quiet, let before = first.gpu, Self.sameWork(before, gpu), !Self.newFrames(first.frameLines, look.frameLines),
              Self.idles(from: first, to: look) else {
            quiet = look
            quietFor = 0
            return
        }
        quietFor = look.now.timeIntervalSince(first.now)
    }

    /// Neither the game's processes nor the Mac had work between two looks; false without the processor's side.
    private static func idles(from first: Look, to look: Look) -> Bool {
        let seconds = look.now.timeIntervalSince(first.now)
        guard seconds > 0, let cpuFrom = first.cpu, let cpuTo = look.cpu, let macFrom = first.macCPU, let macTo = look.macCPU else { return false }
        return max(0, cpuTo - cpuFrom) / seconds < gameCPU && max(0, macTo - macFrom) / seconds < macCPU
    }

    mutating func look(_ look: Look) -> Verdict {
        noteQuiet(look)
        guard Self.agrees(look), let gpu = look.gpu else {
            first = nil
            return .none
        }
        // A game that drew since the stretch began starts a new one here; only a second look without work is a suspicion.
        guard let first, let before = first.gpu, Self.sameWork(before, gpu), !Self.newFrames(first.frameLines, look.frameLines) else {
            self.first = look
            return .none
        }
        let seconds = look.now.timeIntervalSince(first.now)
        guard seconds >= Self.span else { return .suspect }
        guard let cpuFrom = first.cpu, let cpuTo = look.cpu, let macFrom = first.macCPU, let macTo = look.macCPU else {
            self.first = nil  // without the processor's side nothing counts
            return .none
        }
        let game = max(0, cpuTo - cpuFrom) / seconds, mac = max(0, macTo - macFrom) / seconds
        guard game < Self.gameCPU, mac < Self.macCPU else {
            self.first = look  // it works on something: a stretch of its own from here
            return .none
        }
        return .still(Finding(seconds: seconds, gpuBefore: before.busy, gameCPU: game, macCPU: mac,
                              framesCounted: first.frameLines != nil && look.frameLines != nil))
    }

    /// The look on its own: the game in front over the screen, nobody's moment but its own, and a GPU device of its that
    /// has drawn before.
    static func agrees(_ look: Look) -> Bool {
        look.onScreen && !look.handsOff && look.idleFor >= quietInput && (look.gpu?.busy ?? 0) >= workBefore
    }

    /// Nothing handed to the GPU between two samples.
    static func sameWork(_ before: GPUWork.Sample, _ now: GPUWork.Sample) -> Bool {
        now.lastSubmitted == before.lastSubmitted && now.busy - before.busy < 0.001
    }

    static func newFrames(_ before: Int?, _ now: Int?) -> Bool {
        guard let before, let now else { return false }
        return now > before
    }
}

/// The GPU work of processes, from the IORegistry: every Metal device a process opens is a user client of the GPU, and macOS
/// keeps beside it how much GPU time it used and when it last handed work over (`AppUsage`). Read like the window list – no
/// permission, nothing at the process.
enum GPUWork {
    struct Sample: Equatable {
        /// GPU time used so far, in seconds.
        var busy: TimeInterval
        /// When work was last handed to the GPU, in nanoseconds of uptime; 0 for never.
        var lastSubmitted: UInt64
    }

    struct Client: Equatable {
        var pid: pid_t
        var busy: UInt64
        var lastSubmitted: UInt64
    }

    /// The processes' GPU work together; nil when none of them has a device.
    static func sample(_ clients: [Client], pids: Set<pid_t>) -> Sample? {
        let mine = clients.filter { pids.contains($0.pid) }
        guard !mine.isEmpty else { return nil }
        return Sample(busy: Double(mine.reduce(UInt64(0)) { $0 &+ $1.busy }) / 1_000_000_000,
                      lastSubmitted: mine.map(\.lastSubmitted).max() ?? 0)
    }

    static func sample(pids: Set<pid_t>) -> Sample? {
        pids.isEmpty ? nil : sample(clients(), pids: pids)
    }

    /// "pid 419, WindowServer" (IOUserClientCreator).
    static func pid(creator: String) -> pid_t? {
        guard creator.hasPrefix("pid ") else { return nil }
        return pid_t(creator.dropFirst(4).prefix { $0.isNumber })
    }

    /// One user client's entries ("API", "accumulatedGPUTime", "lastSubmittedTime"), added up.
    static func client(pid: pid_t, usage: [[String: Any]]) -> Client {
        func value(_ entry: [String: Any], _ key: String) -> UInt64 { (entry[key] as? NSNumber)?.uint64Value ?? 0 }
        return Client(pid: pid, busy: usage.reduce(0) { $0 &+ value($1, "accumulatedGPUTime") },
                      lastSubmitted: usage.map { value($0, "lastSubmittedTime") }.max() ?? 0)
    }

    /// Every GPU client now: the children of each accelerator (AGXDeviceUserClient on Apple's chips).
    static func clients() -> [Client] {
        var found: [Client] = []
        forEachAccelerator { accelerator in
            var children: io_iterator_t = 0
            guard IORegistryEntryGetChildIterator(accelerator, kIOServicePlane, &children) == KERN_SUCCESS else { return }
            defer { IOObjectRelease(children) }
            var child = IOIteratorNext(children)
            while child != 0 {
                if let creator = property(child, "IOUserClientCreator") as? String, let pid = pid(creator: creator),
                   let usage = property(child, "AppUsage") as? [[String: Any]] {
                    found.append(client(pid: pid, usage: usage))
                }
                IOObjectRelease(child)
                child = IOIteratorNext(children)
            }
        }
        return found
    }

    /// How often the GPU had to be restarted since the Mac started (`recoveryCount` in PerformanceStatistics): for the
    /// log only – it's the whole GPU's, not a game's.
    static func recoveries() -> Int? {
        var total: Int?
        forEachAccelerator { accelerator in
            if let statistics = property(accelerator, "PerformanceStatistics") as? [String: Any],
               let count = (statistics["recoveryCount"] as? NSNumber)?.intValue {
                total = (total ?? 0) + count
            }
        }
        return total
    }

    private static func forEachAccelerator(_ body: (io_registry_entry_t) -> Void) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else { return }
        defer { IOObjectRelease(iterator) }
        var service = IOIteratorNext(iterator)
        while service != 0 {
            body(service)
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
    }

    private static func property(_ entry: io_registry_entry_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }
}

/// The whole Mac's processor time, every core added up: busy ticks since it started.
enum HostLoad {
    private static let host = mach_host_self()

    static func seconds() -> TimeInterval? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let ticks = UInt64(info.cpu_ticks.0) + UInt64(info.cpu_ticks.1) + UInt64(info.cpu_ticks.3)  // user, system, nice
        return Double(ticks) / Double(max(sysconf(Int32(_SC_CLK_TCK)), 1))
    }
}
