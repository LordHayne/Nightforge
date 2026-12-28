import IOKit.pwr_mgt
import SwiftUI

/// Keeps the Mac awake while games download: an idle Mac would otherwise sleep and stop Steam.
/// The display may still turn off; only system sleep waits.
@MainActor
enum KeepAwake {
    private static var assertion: IOPMAssertionID = 0
    private static var holding = false
    /// Whether the Mac is really being held awake right now (DownloadStanding says so only then).
    static var isHolding: Bool { holding }

    /// Whether anything can be fetching this game now. A download counts by what its store left on disk, and
    /// that stays when the store isn't running: the Mac then never slept for as long as Nightforge was open,
    /// which a start at login makes all day. Paused means the Mac may sleep, with no grace period (the user, 8.11.).
    /// Epic's and GOG's are Nightforge's own jobs, gone when they end; a Steam in a bottle of the player's can't be looked at.
    nonisolated static func counts(provider: Provider, platform: Platform, builtIn: Bool, paused: Bool,
                                   steamRunning: Bool, macSteamRunning: Bool, battleNetRunning: Bool) -> Bool {
        guard !paused else { return false }
        switch provider {
        case .steam: return platform == .mac ? macSteamRunning : (!builtIn || steamRunning)
        case .battlenet: return battleNetRunning
        case .epic, .gog: return true
        }
    }

    /// One download a scan found.
    struct Download: Equatable {
        var name: String
        var provider: Provider
        var platform: Platform
        var builtIn: Bool
        var paused: Bool
    }

    /// A game's downloads: its own, unless it waits for room, and the Mac version's coming beside an installed
    /// Windows one (`macPending`), which is Steam for Mac's.
    nonisolated static func downloads(of game: Game) -> [Download] {
        var found: [Download] = []
        if case .downloading = game.install, game.downloadNeedsSpace == nil {
            found.append(Download(name: game.name, provider: game.provider, platform: game.platform,
                                  builtIn: game.bottle.isBuiltIn, paused: game.downloadPaused))
        }
        if case .downloading? = game.macPending {
            found.append(Download(name: game.name, provider: .steam, platform: .mac, builtIn: false, paused: game.macPendingStopped))
        }
        return found
    }

    /// A store gone with its download still listed may be between two starts: the Steams changing over took
    /// 1 min 33 s on 8.11. (22:27:13 to 22:28:47), and the hold was gone for it. Past this it has really ended.
    nonisolated static let storeAwayGrace: TimeInterval = 300

    /// What keeps the Mac awake now, and when a store was last seen fetching something. A pause doesn't get
    /// this grace: paused means the Mac may sleep.
    nonisolated static func held(_ downloads: [Download], steamRunning: Bool, macSteamRunning: Bool, battleNetRunning: Bool,
                                 storeSeen: Date?, now: Date) -> (names: [String], storeSeen: Date?) {
        let unpaused = downloads.filter { !$0.paused }
        let fetched = unpaused.filter {
            counts(provider: $0.provider, platform: $0.platform, builtIn: $0.builtIn, paused: false,
                   steamRunning: steamRunning, macSteamRunning: macSteamRunning, battleNetRunning: battleNetRunning)
        }
        if !fetched.isEmpty { return (fetched.map(\.name), now) }
        guard !unpaused.isEmpty, let storeSeen, now.timeIntervalSince(storeSeen) < storeAwayGrace else { return ([], nil) }
        return (unpaused.map(\.name), storeSeen)
    }

    private static var storeSeen: Date?

    /// Of these downloads, the names that keep the Mac awake.
    static func fetched(_ downloads: [Download]) -> [String] {
        guard !downloads.isEmpty else {  // the usual case: no process list asked for
            storeSeen = nil
            return []
        }
        let steam = Engine.steamRunningKnown ?? true  // not known: as before
        let mac = MacSteam.isRunning
        let battleNet = !NSRunningApplication.runningApplications(withBundleIdentifier: BattleNetClient.bundleID).isEmpty
        let result = held(downloads, steamRunning: steam, macSteamRunning: mac, battleNetRunning: battleNet, storeSeen: storeSeen, now: Date())
        storeSeen = result.storeSeen
        return result.names
    }

    static func update(downloading names: [String]) {
        if names.isEmpty {
            guard holding else { return }
            IOPMAssertionRelease(assertion)
            holding = false
        } else if !holding {
            let reason = L10n.t("Nightforge is downloading %@", names.joined(separator: ", ")) as CFString
            holding = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                                  IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &assertion) == kIOReturnSuccess
        }
    }
}

/// The top bar's download ring: how far the downloads (and a game moving to another drive) have
/// got and how many there are (D).
struct DownloadsButton: View {
    @EnvironmentObject private var model: LibraryModel
    @Environment(\.barScale) private var bar
    @ObservedObject private var tv = TVLayout.shared

    var body: some View {
        let downloads = model.downloads
        let count = downloads.count + (model.move == nil ? 0 : 1)
        let standing = model.downloadStanding
        let ring = ringView(count: count, fraction: Self.progress(downloads, move: model.move), resting: standing.mayDoze)
        Button { model.showingDownloads.toggle() } label: {
            // The word goes first when the bar is tight; the panel has the whole sentence.
            ViewThatFits(in: .horizontal) {
                if let word = standing.ringWord {
                    HStack(spacing: 7) {
                        ring
                        Text(word)
                            .font(size: tv.isOn ? 18 * bar : 12, weight: .semibold, scales: !tv.isOn)
                            .foregroundStyle(standing == .awakeLidOpen ? Theme.sodium : standing.mayDoze ? Theme.mutedColor : Theme.ink)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                ring
            }
        }
        .buttonStyle(GlassGroupButtonStyle(wide: standing.ringWord != nil))
        .help(count == 1 ? L10n.t("1 download (D)") : L10n.t("%ld downloads (D)", count))
        .accessibilityLabel([count == 1 ? L10n.t("1 download") : L10n.t("%ld downloads", count), standing.ringWord]
            .compactMap { $0 }.joined(separator: ", "))
        // With the pad, the highlight goes into the panel it opens.
        .padFocus("top.downloads", cornerRadius: 15 * bar, activate: {
            if model.showingDownloads { model.closeDownloads() } else {
                model.showingDownloads = true
                PadFocus.shared.focus("downloads.close")
            }
        })
    }

    private func ringView(count: Int, fraction: Double, resting: Bool) -> some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.15), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: max(0.03, fraction))
                .stroke(resting ? Theme.ink.opacity(0.34) : Theme.sodium, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(count)")
                .font(size: TextLevels.barSymbol(10, bar: bar), weight: .bold, scales: false).monospacedDigit()
                .foregroundStyle(Theme.ink)
        }
        .frame(width: TextLevels.barSymbol(22, bar: bar), height: TextLevels.barSymbol(22, bar: bar))
    }

    static func progress(_ downloads: [Game], move: GameMove? = nil) -> Double {
        let fractions = downloads.map { game -> Double in
            if case .downloading(let fraction) = game.install { return fraction ?? 0 }
            return 0
        } + (move.map { [$0.phase == .finishing ? 1 : $0.fraction ?? 0] } ?? [])
        return fractions.isEmpty ? 0 : fractions.reduce(0, +) / Double(fractions.count)
    }
}

/// What's downloading, how far, and a way to stop each one: the design's glass panel under the
/// top bar (LibraryView lays it out).
struct DownloadsPanel: View {
    @EnvironmentObject private var model: LibraryModel
    @Environment(\.textScale) private var textScale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("Downloads"))
                    .displayFont(16)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { model.showingDownloads = false } label: {
                    Image(systemName: "xmark")
                        .font(size: 11, weight: .bold, scales: false)
                        .foregroundStyle(Theme.ink.opacity(0.8))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(GlassButtonStyle(shape: Circle()))
                .accessibilityLabel(L10n.t("Close"))
                .help(L10n.t("Close"))
                .padFocus("downloads.close", cornerRadius: 14, activate: { model.closeDownloads() })
            }
            LowSpaceNote()
            if model.downloads.isEmpty && model.move == nil {
                Text(L10n.t("Nothing is downloading."))
                    .font(size: 13)
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
            if let move = model.move {
                moveRow(move)
            }
            ForEach(model.downloads) { game in
                row(game)
            }
            if let sentence = model.downloadStanding.sentence {
                Rectangle().fill(.white.opacity(0.1)).frame(height: 1)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: sentence.symbol)
                        .foregroundStyle(sentence.action == nil ? Theme.mutedColor : Theme.sodium)
                        .accessibilityHidden(true)
                    Text(Self.styled(sentence))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(size: 12)
                .foregroundStyle(Theme.muted)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(16)
        .frame(width: 380 * textScale)  // grows with the text, so the names keep their room
        .background(GlassBackground(glass: .thick, shape: RoundedRectangle(cornerRadius: 24, style: .continuous)))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    /// What matters stands out: a store that's gone, and the one thing the player has to do.
    private static func styled(_ sentence: DownloadStanding.Sentence) -> AttributedString {
        var text = AttributedString()
        if let lead = sentence.lead {
            var part = AttributedString(lead + " ")
            part.foregroundColor = Theme.ink
            part.inlinePresentationIntent = .stronglyEmphasized
            text += part
        }
        text += AttributedString(sentence.text)
        if let action = sentence.action {
            var part = AttributedString(" " + action)
            part.foregroundColor = Theme.sodium
            part.inlinePresentationIntent = .stronglyEmphasized
            text += part
        }
        return text
    }

    /// Nothing is coming down for this game: the row says so and its bar goes grey.
    private func resting(_ game: Game) -> Bool {
        if case .storeStopped = model.downloadStanding { return true }
        return DownloadLine.words(of: game) != nil
    }

    private func row(_ game: Game) -> some View {
        HStack(spacing: 12) {
            DownloadCover(game: game)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(game.name)
                        .font(size: 13.5, weight: .semibold)
                        .lineLimit(1)
                    // A game the player has in several stores: which one this download comes from.
                    if model.card(holding: game.id)?.others.isEmpty == false {
                        StoreBadge(store: game.provider.label)
                    }
                }
                DownloadBar(fraction: fraction(game), resting: resting(game))
                statusLines(line(game))
            }
            .accessibilityElement(children: .combine)  // before its "Cancel", not half of it after
            if model.canUninstall(game) {
                Button(L10n.t("Cancel")) { model.requestUninstall(game) }
                    .buttonStyle(GlassTextButtonStyle(small: true))
                    .accessibilityLabel([L10n.t("Cancel"), game.name].joined(separator: ", "))
                    .padFocus("downloads.cancel.\(game.id)", cornerRadius: 15, activate: { model.requestUninstall(game) })
            }
        }
        .padding(10)
        .glassWell()
    }

    /// A game moving to another drive: how far the copy is, and Cancel until it's copied.
    private func moveRow(_ move: GameMove) -> some View {
        HStack(spacing: 12) {
            DownloadCover(game: move.game)
            VStack(alignment: .leading, spacing: 6) {
                // "Hades → Spiele test": where it goes stays readable, the name gives way.
                HStack(spacing: 6) {
                    Text(move.game.name)
                        .font(size: 13.5, weight: .semibold)
                        .lineLimit(1)
                    Image(systemName: "arrow.right")
                        .font(size: 10.5, weight: .bold)
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                    Text(move.drive ?? L10n.t("This Mac"))
                        .font(size: 12.5, weight: .medium)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityLabel(move.drive.map { L10n.t("Moving to %@", $0) } ?? L10n.t("Moving back to your Mac"))
                }
                DownloadBar(fraction: move.phase == .copying ? move.fraction : move.phase == .finishing ? 1 : nil)
                statusLines(moveLine(move))
            }
            .accessibilityElement(children: .combine)
            if move.phase != .finishing {
                Button(L10n.t("Cancel")) { model.cancelMove() }
                    .buttonStyle(GlassTextButtonStyle(small: true))
                    .accessibilityLabel([L10n.t("Cancel"), move.game.name].joined(separator: ", "))
                    .padFocus("downloads.cancelMove", cornerRadius: 15, activate: { model.cancelMove() })
            }
        }
        .padding(10)
        .glassWell()
    }

    /// How far, and below it how fast and how long still: on one line the panel cut off the time left.
    private func statusLines(_ status: (progress: String, speed: String?)) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(status.progress)
                .lineLimit(2)  // "Paused – connect …" with a drive's long name: what to do stands at its end
                .fixedSize(horizontal: false, vertical: true)
            if let speed = status.speed { Text(speed).lineLimit(1) }
        }
        .font(size: 11.5).monospacedDigit()
        .foregroundStyle(Theme.muted)
    }

    /// "37 % of 12 GB" and "25 MB/s · 8 min left" once the speed is known.
    private func moveLine(_ move: GameMove) -> (progress: String, speed: String?) {
        switch move.phase {
        case .stoppingSteam:
            return (move.game.provider == .steam ? L10n.t("Closing Steam for the move …") : L10n.t("Preparing …"), nil)
        case .copying:
            guard let fraction = move.fraction else { return (L10n.t("Moving …"), nil) }
            return Self.status(fraction: fraction, total: move.progress.total, rate: move.rate)
        case .finishing:
            return (L10n.t("Checked – finishing the move …"), nil)
        }
    }

    private func fraction(_ game: Game) -> Double? {
        if game.downloadNeedsSpace != nil { return nil }
        if case .downloading(let fraction?) = game.install { return fraction }
        return nil
    }

    /// "37 % of 12 GB" and "12 MB/s · 25 min left" – as much as is known.
    private func line(_ game: Game) -> (progress: String, speed: String?) {
        let rest = DownloadLine.words(of: game) ?? (resting(game) ? L10n.t("Stopped") : nil)
        if game.downloadNeedsSpace != nil { return (rest ?? "", nil) }
        guard case .downloading(let fraction?) = game.install else { return (rest ?? L10n.t("Preparing …"), nil) }
        let status = Self.status(fraction: fraction, total: game.sizeOnDisk, rate: model.downloadRates[game.gameID])
        return rest.map { ($0, status.progress) } ?? status
    }

    /// "37 % of 12 GB" (or "37 %" while the size isn't known), and the speed and time left once
    /// they are – in what the store downloads, as the game page says it.
    nonisolated static func status(fraction: Double, total: Int64, rate: DownloadRate?) -> (progress: String, speed: String?) {
        let percent = Int(fraction * 100)
        let progress = total > 0 ? L10n.t("%ld%% of %@", percent, Format.bytes(total)) : Format.percent(percent)
        return (progress, rate?.label(total: Double(total)))
    }
}

/// The game's cover in a download row.
private struct DownloadCover: View {
    let game: Game
    @State private var cover: NSImage?

    var body: some View {
        ZStack {
            TypoCover.background(width: 36)
            if let cover {
                Image(nsImage: cover).resizable().scaledToFill()
            }
        }
        .frame(width: 36, height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityHidden(true)
        .task(id: game.id) { cover = await ArtworkStore.shared.image(for: game, kind: .cover) }
    }
}

/// A thin sodium bar; without a known share, a short piece sweeps across while Steam prepares.
private struct DownloadBar: View {
    let fraction: Double?
    var resting = false
    @State private var sweep = false
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.1))
                if let fraction {
                    Capsule().fill(resting ? Theme.ink.opacity(0.34) : Theme.sodium)
                        .frame(width: max(5, geo.size.width * fraction))
                        .animation(.easeOut(duration: 0.5), value: fraction)
                } else if !resting {  // nothing moves while nothing is coming down
                    Capsule().fill(Theme.sodium.opacity(0.7))
                        .frame(width: geo.size.width * 0.25)
                        .offset(x: sweep ? geo.size.width * 0.75 : 0)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: sweep)
                        .onAppear { sweep = true }
                }
            }
        }
        .frame(height: 5)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}
