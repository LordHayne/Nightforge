import Foundation

/// Steam's first-start setup in a game's folder: the redistributables its install script runs before the game – DirectX,
/// Visual C++, .NET, OpenAL, PhysX, XNA – which live in the game's folder and so passed for the game. They aren't the game:
/// neither its process that runs, nor its picture, nor its end. Ending the game still ends them (GameProcesses.targets).
///
/// The measure is Batman: Arkham Asylum on 12./13.12.2026: both starts ran only Steam's `redist\DirectX\DXSETUP.exe`, with 42
/// runs of `infinst.exe`; the game's own `ShippingPC-BmGame.exe` never came. DXSETUP counted as the game ("2 processes, windows
/// none"), the curtain said nothing of it, and the player quit after 145 s and 57 s. Far Cry 3's first start ran Steam's
/// DirectX and Visual C++ packages for about two minutes before the game (13.12.2026).
///
/// Only names and folders no game's program has: never a part like "setup" or "installer" alone (a game may be called
/// "Setup", and GameAnalysis.helpers is meant for picking a program, not for telling processes apart).
enum SteamSetup {
    /// Whole file names, lower-cased.
    static let programs: Set<String> = [
        // DirectX's redistributable (Batman's redist\DirectX\DXSETUP.exe), the helper it runs for each part from a temporary
        // folder, and its web installer.
        "dxsetup.exe", "infinst.exe", "dxwebsetup.exe",
        // OpenAL's installer.
        "oalinst.exe",
        // Windows' installer: it names the game's folder only when it installs a package from it (XNA, PhysX or Visual C++
        // 2005 as .msi), and is never a game.
        "msiexec.exe",
    ]

    /// Beginnings of file names, lower-cased: Visual C++ (vcredist_x64.exe, VC_redist.x64.exe), .NET (dotNetFx40_Full_x86_x64.exe)
    /// and Unreal's prerequisites (UE4PrereqSetup_x64.exe, UEPrereqSetup_x64.exe) – names no game has.
    static let prefixes = ["vcredist", "vc_redist", "dotnetfx", "ue4prereqsetup", "ueprereqsetup"]

    /// Folders inside the game's folder, lower-cased with backslashes: whatever runs from there is a redistributable. Steam's
    /// shared one (`_CommonRedist`), a game's own (`redist`, Batman's), and the install step EA and Ubisoft put there
    /// (`__Installer`) – the two GameAnalysis leaves out of a game's programs as installers. Only past the game's folder:
    /// a drive or library named "Redist" says nothing.
    static let folders = [#"\_commonredist\"#, #"\redist\"#, #"\__installer\"#]

    /// How long a start waits for a game whose setup runs, at the most: as long as Steam's start may take (followsSteam).
    static let patience: TimeInterval = 900
    /// How long a start goes on following Steam after the player quit during its setup: Steam starts the game seconds after
    /// its setup ended (Batman: 3 s after the quit, 13.12.2026), and that's ended too – the player's quit stands.
    static let afterQuit: TimeInterval = 20

    /// Whether a file name is a redistributable's by itself.
    static func isSetupName(_ name: String) -> Bool {
        let name = name.lowercased()
        if programs.contains(name) || prefixes.contains(where: name.hasPrefix) { return true }
        // .NET's offline installers: NDP472-KB4054530-x86-x64-AllOS-ENU.exe – "ndp" and a digit.
        if name.hasPrefix("ndp"), name.dropFirst(3).first?.isNumber == true { return true }
        // PhysX's: PhysX_9.13.0604_SystemSoftware.exe, PhysX-9.14.0702-SystemSoftware.exe, PhysXSetup.exe.
        return name.hasPrefix("physx") && (name.contains("systemsoftware") || name.contains("setup"))
    }

    /// Whether a process (a Windows command line as Wine shows it, its working folder) is Steam's setup of the game in
    /// `marker` (Game.windowsFolderMarker): a redistributable by its name, or a program in one of `folders` inside the game's
    /// folder – by its Windows path, or, started by its bare name, by its working folder.
    static func isSetup(command: String, cwd: String? = nil, marker: String) -> Bool {
        guard let program = Starters.program(ofCommand: command) else { return false }
        let name = program.split(separator: "\\").last.map(String.init) ?? program
        if isSetupName(name) { return true }
        let marker = marker.lowercased()
        if let end = program.range(of: marker)?.upperBound {
            return inside(#"\"# + program[end...])
        }
        guard !program.contains(#"\"#), let cwd else { return false }
        let folder = marker.replacingOccurrences(of: #"\"#, with: "/")
        let path = cwd.lowercased() + "/"
        guard let end = path.range(of: folder)?.upperBound else { return false }
        return inside(("/" + path[end...]).replacingOccurrences(of: "/", with: #"\"#))
    }

    /// `rest`: the path past the game's folder, from a backslash on.
    private static func inside(_ rest: String) -> Bool {
        folders.contains(where: rest.contains)
    }
}

extension GameProcesses {
    /// The games of `folders` (as for `running`: a Windows game's marker → its id) whose Steam setup runs (SteamSetup) – its
    /// first process there, in the order ps lists them. A game can be in both: its own process and its setup.
    nonisolated static func settingUp(_ folders: [String: String], in table: [Entry]) -> [String: pid_t] {
        let games = folders.filter { !$0.key.hasPrefix("/") }
        var result: [String: pid_t] = [:]
        for entry in table where isWindows(entry.command) {
            for (folder, id) in games where result[id] == nil {
                if SteamSetup.isSetup(command: entry.command, cwd: entry.cwd, marker: folder),
                   runsFrom([folder], command: entry.command, cwd: entry.cwd) {
                    result[id] = entry.pid
                }
            }
        }
        return result
    }

    /// Steam's setup among a game's processes (`targets`): its programs and what they started. The rest are the game's own.
    nonisolated static func setup(among pids: Set<pid_t>, marker: String?, in table: [Entry]) -> Set<pid_t> {
        guard let marker, !pids.isEmpty else { return [] }
        let mine = table.filter { pids.contains($0.pid) }
        var found = Set(mine.filter { SteamSetup.isSetup(command: $0.command, cwd: $0.cwd, marker: marker) }.map(\.pid))
        var grew = !found.isEmpty
        while grew {
            grew = false
            for entry in mine where !found.contains(entry.pid) && found.contains(entry.parent) {
                found.insert(entry.pid)
                grew = true
            }
        }
        return found
    }
}
