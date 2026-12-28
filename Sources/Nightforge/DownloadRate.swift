import Foundation

/// How fast a download goes and how long it still takes: as Steam's content log says it (`report`), or worked out from the
/// progress of the last looks (`add`), where nothing says it.
struct DownloadRate: Equatable {
    struct Sample: Equatable {
        let date: Date
        let bytes: Double
    }

    /// The last half minute: long enough to even out Steam's bursts, short enough to follow a change.
    static let window: TimeInterval = 30
    /// Shorter than this says nothing yet.
    static let minimumSpan: TimeInterval = 6

    private(set) var samples: [Sample] = []
    /// What Steam's log gives as the speed (`report`) stands for itself, also when it gives none yet.
    private(set) var isReported = false
    private var reported: Double?
    /// How far the download is in bytes of its total, where that isn't what the samples count: gogdl starts counting what
    /// it fetched at 0 again when a download goes on.
    private var position: Double?

    /// Steam's own word on a download (SteamLogProgress): the bytes there, and the speed when it has one.
    mutating func report(bytes: Double, speed: Double?, at date: Date = Date()) {
        samples = [Sample(date: date, bytes: bytes)]
        position = nil
        isReported = true
        reported = speed.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }

    mutating func add(bytes: Double, at date: Date = Date(), position: Double? = nil) {
        if isReported { self = DownloadRate() }  // counted another way from here on
        self.position = position
        // A look with no newer measurement than the last (StagingSizes) adds nothing.
        if let last = samples.last, date <= last.date { return }
        // Less than before: the download started over (another depot, a verify).
        if let last = samples.last, bytes < last.bytes { samples.removeAll() }
        samples.append(Sample(date: date, bytes: bytes))
        samples.removeAll { date.timeIntervalSince($0.date) > Self.window }
    }

    /// Bytes per second, nil until two looks far enough apart show progress.
    var bytesPerSecond: Double? {
        if isReported { return reported }
        guard let first = samples.first, let last = samples.last else { return nil }
        let span = last.date.timeIntervalSince(first.date)
        guard span >= Self.minimumSpan, last.bytes > first.bytes else { return nil }
        return (last.bytes - first.bytes) / span
    }

    /// Seconds until `total` bytes are there at the current speed.
    func secondsLeft(total: Double) -> Double? {
        guard let rate = bytesPerSecond, let there = position ?? samples.last?.bytes, total > there else { return nil }
        return Self.sensible((total - there) / rate)
    }

    /// Four days and more to go says only that it hardly moves: no time then.
    private static func sensible(_ seconds: Double) -> Double? { seconds < 100 * 3600 ? seconds : nil }

    /// "12.4 MB/s · 25 min left" – nil while there's nothing to say.
    func label(total: Double) -> String? {
        guard let rate = bytesPerSecond else { return nil }
        let speed = Format.bytes(rate.clampedBytes) + "/s"
        guard let seconds = secondsLeft(total: total) else { return speed }
        return L10n.t("%@ · %@ left", speed, Self.duration(seconds))
    }

    /// The next look at a store's own count of what it fetched, and the line it makes; nil until two looks show the speed.
    mutating func label(fetched: Int64?, of total: Int64?, at date: Date = Date()) -> String? {
        guard let fetched, let total, total > 0 else { return nil }
        add(bytes: Double(fetched), at: date)
        return label(total: Double(total))
    }

    /// The same line from what a store's own downloader reports.
    static func label(speed: Double?, secondsLeft: Int?) -> String? {
        guard let speed, speed > 0 else { return nil }
        let text = Format.bytes(speed.clampedBytes) + "/s"  // a damaged log's number can be inf
        guard let seconds = secondsLeft.flatMap({ sensible(Double($0)) }) else { return text }
        return L10n.t("%@ · %@ left", text, duration(seconds))
    }

    static func duration(_ seconds: Double) -> String {
        if seconds < 60 { return L10n.t("under a minute") }
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .short
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute]
        formatter.maximumUnitCount = 2
        var calendar = Calendar.current
        calendar.locale = L10n.locale
        formatter.calendar = calendar
        // Whole minutes, rounded up: "1 min" rather than "0 min" for 59 s more.
        return formatter.string(from: (seconds / 60).rounded(.up) * 60) ?? ""
    }
}
