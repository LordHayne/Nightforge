import AppKit
import SwiftUI

/// The hint at a drive that was just plugged in ("Prepare for Games") and the preparing itself, from Settings › Storage.
/// It reacts to the plug-in event only and writes nothing to a drive before the player chooses "Prepare for Games".
@MainActor
final class DriveHints: ObservableObject {
    static let shared = DriveHints()

    /// Drives prepared since Nightforge started: Settings looks again at them (their folder is there now).
    @Published private(set) var prepared: Set<String> = []
    /// A drive that couldn't be prepared, with the reason, for its row.
    @Published private(set) var failures: [String: String] = [:]
    private var preparing: Set<String> = []

    var memory = DriveHintMemory()

    /// The volume id: what a drive is remembered by, apart from its name.
    nonisolated static func identifier(of volume: URL) -> String? {
        try? volume.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString
    }

    /// A volume was mounted: a toast when it's a drive for games that Nightforge hasn't set up.
    func pluggedIn(_ volume: URL, model: LibraryModel) {
        guard let drive = ExternalDrive.at(volume) else { return }
        let local = (try? volume.resourceValues(forKeys: [.volumeIsLocalKey]))?.volumeIsLocal != false
        let candidate = DrivePrepareRules.Candidate(
            check: drive.check, hasLibrary: drive.hasLibrary, isNetwork: !local,
            isImage: ExternalDrive.isDiskImage(volume), isBackup: ExternalDrive.isBackupVolume(volume),
            identifier: Self.identifier(of: volume))
        // DriveTakeover asks about the drives that hold Nightforge's folder: not a second question here.
        guard let id = candidate.identifier, !DriveTakeover.drives().contains(where: { $0.url.path == drive.url.path }) else { return }
        let moment = DrivePrepareRules.Moment(gameUnderWay: model.gameUnderWay || model.awaitingSteam || model.launchNeedsConfirmation,
                                              firstStart: model.showsFirstStart)
        let shown = memory.shown(id)
        guard DrivePrepareRules.shouldHint(candidate, moment: moment, shown: shown) else { return }
        memory.note(id, count: shown + 1)
        Toasts.shared.show(L10n.t("“%@” plugged in", drive.name), action: .init(label: L10n.t("Prepare for Games")) { [weak self, weak model] in
            // The player looked: no more toasts for this drive.
            self?.memory.note(id, count: DrivePrepareRules.maxHints)
            model?.openSettings(tab: .storage)
        })
    }

    func isPreparing(_ drive: ExternalDrive) -> Bool { preparing.contains(drive.id) }

    /// "Prepare for Games": the folder, nothing else.
    func prepare(_ drive: ExternalDrive) {
        guard !preparing.contains(drive.id) else { return }
        preparing.insert(drive.id)
        failures[drive.id] = nil
        objectWillChange.send()
        Task {
            let result = await Engine.offMain { DrivePrepareRules.prepare(drive, current: ExternalDrive.at(drive.url)) }
            preparing.remove(drive.id)
            switch result {
            case .created, .alreadyThere:
                prepared.insert(drive.id)
                GameLog.note("Drive prepared: \(DriveLibrary.folderName) on \(drive.name) (\(result == .created ? "made" : "was there"))")
                if result == .created { Toasts.shared.show(L10n.t("“%@” is ready for games", drive.name)) }
            case .gone:
                failures[drive.id] = L10n.t("%@ isn't plugged in any more.", drive.name)
            case .notAllowed(let check):
                failures[drive.id] = check.note(drive.name)
            case .failed(let reason):
                GameLog.note("Drive prepare failed on \(drive.name): \(reason)")
                failures[drive.id] = L10n.t("“%@” couldn't be prepared: %@", drive.name, reason)
            }
        }
    }
}

/// The lines under a drive's bar in Settings › Storage: what's to do before games go there, and how slow it is.
struct DrivePrepareRows: View {
    let drive: ExternalDrive
    @ObservedObject private var hints = DriveHints.shared
    /// Read off the main thread, once per drive shown.
    @State private var speed = DriveSpeed.Facts()

    var body: some View {
        Group {
            if DrivePrepareRules.canPrepare(drive.check, hasLibrary: drive.hasLibrary) {
                LabeledContent {
                    Button(L10n.t("Prepare for Games")) { hints.prepare(drive) }
                        .buttonStyle(GlassTextButtonStyle(prominent: true, small: true))
                        .disabled(hints.isPreparing(drive))
                        .padFocus("storage.prepare.\(drive.id)", enabled: !hints.isPreparing(drive), activate: { hints.prepare(drive) })
                } label: {
                    Text(L10n.t("Not set up for games yet. Preparing adds a folder “Nightforge Games”; nothing on %@ is changed or erased.", drive.name))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let failure = hints.failures[drive.id] {
                Text(failure).font(size: 10).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            if drive.check.allowed, speed.slow {
                Text(L10n.t("Connected through USB 2 – games load slowly from %@. A USB 3 port or cable is faster.", drive.name))
                    .font(size: 10).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .task(id: drive.url.path) {
            let url = drive.url
            speed = await Engine.offMain { DriveSpeed.read(url) }
        }
    }
}
