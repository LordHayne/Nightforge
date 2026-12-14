import AppKit
import Foundation
import Security

/// "Set up Battle.net" for a Mac that has no client: Nightforge fetches Blizzard's installer, checks that
/// Blizzard signed it, and opens it; from there the installer and then the client are Blizzard's own windows.
/// Nothing is opened that isn't Blizzard's: a download whose signature doesn't match goes unopened and
/// Blizzard's download page opens instead.
///
/// Off until the player has seen it work (docs/LIVETEST-0.3.8.md):
/// `defaults write <Nightforge's bundle ID> battleNetSetup -bool true`. The same switch shows the list of games
/// to install on the Battle.net card (BattleNetInstall).
enum BattleNetSetup {
    static let switchKey = "battleNetSetup"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: switchKey) }

    /// Blizzard's installer for the Mac: the address its own download page uses for "Download for Mac"
    /// (download.battle.net/desktop, looked at on 8.12.2026). It answers with a redirect to
    /// downloader.battle.net/download/installer/mac/<version>/Battle.net-Setup.zip, a 3.7 MB zip.
    nonisolated static let installerURL = URL(string: "https://downloader.battle.net/download/getInstallerForGame?os=mac&gameProgram=BATTLENET_APP&version=Live")!

    /// Blizzard Entertainment's Developer ID team, read from the installed client (`codesign -dv`, 8.12.2026).
    /// Whether the installer carries the same one is for the first live run to say.
    nonisolated static let teamID = "G847MC6JZ5"

    nonisolated static var requirement: String {
        #"anchor apple generic and certificate leaf[subject.OU] = "\#(teamID)""#
    }

    /// A zip that's bigger than this isn't Blizzard's few-MB installer.
    nonisolated static let largestInstaller: Int64 = 200 << 20

    // MARK: Decisions

    /// What a press on "Get Battle.net" does: the setup when the switch is on, Blizzard's page as before otherwise.
    nonisolated static func usesSetup(switchOn: Bool) -> Bool { switchOn }

    /// A download is taken for the installer: it came whole, as a zip, of a size an installer has.
    nonisolated static func plausible(status: Int?, mimeType: String?, size: Int64) -> Bool {
        guard status == 200, size > 0, size <= largestInstaller else { return false }
        let type = (mimeType ?? "").lowercased()
        return type.contains("zip") || type.contains("octet-stream")
    }

    /// The app in the unpacked folder: the one at the top, or one level down. Blizzard's zip holds
    /// "Battle.net-Setup.app"; whatever else is in there isn't looked at.
    nonisolated static func installerApp(in folder: URL) -> URL? {
        let fm = FileManager.default
        func apps(in url: URL) -> [URL] {
            ((try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "app" && !$0.lastPathComponent.hasPrefix(".") }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
        if let top = apps(in: folder).first { return top }
        let below = ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true && $0.pathExtension != "app" }
        return below.lazy.compactMap { apps(in: $0).first }.first
    }

    // MARK: The signature

    /// The app is whole and signed by Blizzard's team (and by nothing else that merely looks alike).
    nonisolated static func signedByBlizzard(_ app: URL, requirement text: String = requirement) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess, let requirement
        else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }

    // MARK: The way in

    enum Failure: Error, Equatable {
        /// No answer, or one that isn't the installer.
        case notFetched
        /// Fetched, but not signed by Blizzard: not opened.
        case notFromBlizzard
        case notUnpacked
    }

    /// Where the installer is unpacked: apart from everything else, replaced at every run.
    nonisolated static var workFolder: URL {
        Engine.supportDir.appendingPathComponent("BattleNet/Setup", isDirectory: true)
    }

    /// Fetches, unpacks and checks the installer; the app to open, or why not.
    static func prepare() async -> Result<URL, Failure> {
        let fm = FileManager.default
        let work = workFolder
        try? fm.removeItem(at: work)
        do {
            try fm.createDirectory(at: work, withIntermediateDirectories: true)
            let (file, response) = try await URLSession.shared.download(from: installerURL)
            let size = (try? fm.attributesOfItem(atPath: file.path)[.size] as? Int64) ?? 0
            let http = response as? HTTPURLResponse
            guard plausible(status: http?.statusCode, mimeType: http?.mimeType, size: size) else {
                try? fm.removeItem(at: file)
                return .failure(.notFetched)
            }
            let zip = work.appendingPathComponent("Battle.net-Setup.zip")
            try fm.moveItem(at: file, to: zip)
            let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
            let app: URL? = await Task.detached(priority: .userInitiated) {
                guard run("/usr/bin/ditto", "-x", "-k", zip.path, unpacked.path) == 0 else { return nil }
                return installerApp(in: unpacked)
            }.value
            guard let app else { return .failure(.notUnpacked) }
            guard signedByBlizzard(app) else {
                try? fm.removeItem(at: work)
                return .failure(.notFromBlizzard)
            }
            return .success(app)
        } catch is CancellationError {
            return .failure(.notFetched)
        } catch {
            return .failure(.notFetched)
        }
    }

    nonisolated private static func run(_ tool: String, _ arguments: String...) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.environment = CleanEnvironment.inherited
        process.arguments = arguments
        guard (try? process.run()) != nil else { return -1 }
        process.waitUntilExit()
        return process.terminationStatus
    }

    /// Opens the checked installer in front; its process, to follow it.
    @MainActor
    static func open(_ app: URL) async -> NSRunningApplication? {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        return try? await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
    }
}
