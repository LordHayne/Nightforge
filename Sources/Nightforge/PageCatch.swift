import Foundation

/// Console mode: a page a Windows game wants to open doesn't take the TV. God of War asks for the PlayStation sign-in at
/// every start (`PSNAccountLinking` in its program), and the browser took the front from it each time (Thomas at the TV,
/// 24.12.2026). The page may be one the player needs, so it waits in the in-game menu for as long as the game runs. It goes
/// with the game: it would mean nothing without it.
///
/// Wine hands every address a Windows program opens to winebrowser.exe, which starts the programs named in its registry
/// key, the first that runs. Named there is a small script of Nightforge's. While a game plays in console mode it leaves the
/// address in a file; at any other time, before the game's first picture (a launcher that signs in through the browser)
/// or without Nightforge, it opens the page as Wine would.
enum PageCatch {
    static var folder: URL { Engine.supportDir.appendingPathComponent("GamePages", isDirectory: true) }
    static let scriptName = "open-page.sh", noteName = "playing", pageName = "page", openedName = "opened"

    /// Hidden switch, on unless set to false: the way out should a game need its page at once.
    static let key = "console.catchPages"
    static func allowed(defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: key) as? Bool ?? true }

    static func takes(consoleMode: Bool, windowsGame: Bool, picture: Bool, allowed: Bool) -> Bool {
        consoleMode && windowsGame && picture && allowed
    }

    /// The longest address taken; a longer one goes to the browser.
    static let longest = 4096

    /// `playing` holds Nightforge's process: one left behind by a crash counts for nothing.
    static let scriptText = """
        #!/bin/sh
        # Written by Nightforge. Wine starts it with the address a Windows program opens (PageCatch.swift).
        folder=${0%/*}
        case "$1" in
          http://*|https://*)
            if [ "${#1}" -le \(longest) ] && [ -r "$folder/\(noteName)" ] && read -r pid < "$folder/\(noteName)" \\
               && [ "${pid:-0}" -gt 1 ] 2>/dev/null && kill -0 "$pid" 2>/dev/null; then
              umask 077
              if printf '%s\\n' "$1" > "$folder/\(pageName).$$" && mv -f "$folder/\(pageName).$$" "$folder/\(pageName)"; then
                exit 0
              fi
            fi
            /usr/bin/touch "$folder/\(openedName)" ;;
        esac
        exec "${NIGHTFORGE_OPEN:-/usr/bin/open}" "$@"

        """

    /// How long a browser may take to come forward with a page, started for it included.
    static let browserComesWithin: TimeInterval = 20

    /// Whether a Windows program has just sent a page to the browser: the script leaves a mark as it does, without the address.
    /// A browser also comes to the front because the game let go of it for a moment (My Time at Sandrock building its full
    /// screen, 1.1.2027: a line told of a page the game had never opened).
    static func opened(in folder: URL = folder, now: Date = Date()) -> Bool {
        var info = stat()
        guard lstat(folder.appendingPathComponent(openedName).path, &info) == 0 else { return false }
        let ago = now.timeIntervalSince1970 - TimeInterval(info.st_mtimespec.tv_sec)
        return ago >= -1 && ago <= browserComesWithin
    }

    /// Whether the browser that came has a page of this game's; nil where its pages don't pass the script: a Mac version, a
    /// game in one of the player's own bottles, the switch off.
    static func page(windowsGame: Bool, builtIn: Bool, allowed: Bool = allowed(), opened: @autoclosure () -> Bool = opened()) -> Bool? {
        windowsGame && builtIn && allowed ? opened() : nil
    }

    /// Puts the script there, or a newer one. False when it can't be.
    static func install(in folder: URL = folder) -> Bool {
        let place = folder.appendingPathComponent(scriptName), fm = FileManager.default
        guard !TestGuard.keepsOut(place.path) else { return false }
        if (try? String(contentsOf: place, encoding: .utf8)) == scriptText, fm.isExecutableFile(atPath: place.path) { return true }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try scriptText.write(to: place, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: place.path)
            return true
        } catch {
            return false
        }
    }

    /// Wine's own setting for it, for the game settings' import. macOS's `open` stands behind the script, should that be
    /// gone. In quotes, as Wine starts it like a command line: without them the space in "Application Support" ends the path and
    /// the page goes to the browser (probe of 24.12.2026). A path the list or the file can't hold (a comma parts the programs,
    /// winebrowser reads 255 characters) leaves Wine's own choice.
    static func registryText(script: String?) -> String {
        let head = "[HKEY_CURRENT_USER\\Software\\Wine\\WineBrowser]\n\"Browsers\"="
        guard let script, script.allSatisfy({ $0.isASCII && !",\"\\\n\r".contains($0) }) else { return head + "-" }
        guard script.count + 16 < 255 else { return head + "-" }
        return head + #""\"\#(script)\",/usr/bin/open""#
    }

    static var registrySection: String {
        registryText(script: allowed() && install() ? folder.appendingPathComponent(scriptName).path : nil)
    }

    /// The address in the file: a web page and nothing else, as any program in Wine could have written it.
    static func address(_ text: String) -> URL? {
        let text = text.trimmingCharacters(in: .newlines)
        guard text.utf8.count <= longest, !text.unicodeScalars.contains(where: { $0.value <= 0x20 || $0.value == 0x7F }),
              let parts = URLComponents(string: text), ["http", "https"].contains(parts.scheme?.lowercased() ?? ""),
              parts.host?.isEmpty == false, parts.user == nil, parts.password == nil else { return nil }
        return parts.url
    }

    /// The page left there, once.
    static func taken(in folder: URL = folder) -> URL? {
        let file = folder.appendingPathComponent(pageName)
        defer { unlink(file.path) }
        return text(of: file).flatMap(address)
    }

    /// Any Windows program could have put something else there: a pipe nobody writes to or a link would hold Nightforge up,
    /// a huge file fill its memory. So only a plain file of a page's size, read without waiting.
    private static func text(of file: URL) -> String? {
        let handle = open(file.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard handle >= 0 else { return nil }
        defer { Darwin.close(handle) }
        var info = stat()
        guard fstat(handle, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size <= off_t(longest + 2) else { return nil }
        var bytes = [UInt8](repeating: 0, count: longest + 2)
        let count = read(handle, &bytes, bytes.count)
        return count > 0 ? String(bytes: bytes.prefix(count), encoding: .utf8) : nil
    }

    // MARK: - While a game plays

    @MainActor private static var watch: DispatchSourceFileSystemObject?
    @MainActor static var isOn: Bool { watch != nil }

    /// From the game's first picture to its end. `onPage` for each page it wants to open.
    @MainActor static func begin(in folder: URL = folder, onPage: @escaping @MainActor (URL) -> Void) {
        guard watch == nil, !TestGuard.keepsOut(folder.path) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try? fm.removeItem(at: folder.appendingPathComponent(pageName))
        let handle = open(folder.path, O_EVTONLY)
        guard handle >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: handle, eventMask: .write, queue: .main)
        source.setEventHandler {
            MainActor.assumeIsolated {
                if let page = taken(in: folder) { onPage(page) }
            }
        }
        source.setCancelHandler { Darwin.close(handle) }
        source.resume()
        watch = source
        // Last: from here on the script leaves the pages.
        try? "\(getpid())\n".write(to: folder.appendingPathComponent(noteName), atomically: true, encoding: .utf8)
    }

    /// Pages go to the browser again. At Nightforge's start, too.
    @MainActor static func end(in folder: URL = folder) {
        watch?.cancel()
        watch = nil
        guard !TestGuard.keepsOut(folder.path) else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(noteName))
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(pageName))
    }

    // MARK: - Saying so

    static let saidKey = "console.pageSaid"

    /// Epic asks once for each game whether it may know who plays. A game can stand still until that's answered: Spirit of the
    /// North took the stick and no button, and nothing on the screen said why (the user, 1.1.2027). Epic's sign-in pages lie
    /// under /id and /activate.
    static func asksPermission(_ page: URL, of store: Provider) -> Bool {
        guard store == .epic, let host = page.host?.lowercased(), host == "epicgames.com" || host.hasSuffix(".epicgames.com") else { return false }
        return ["id", "activate"].contains(page.pathComponents.first { $0 != "/" })
    }

    /// The line over the game comes once per game; from then on the page waits in the menu without a word. A page the game
    /// needs is said at every start until it doesn't come any more. In a game test nobody reads it, so it doesn't count.
    static func says(_ game: String, needed: Bool = false, test: Bool = false, defaults: UserDefaults = .standard) -> Bool {
        if test { return false }
        if needed { return true }
        var said = defaults.stringArray(forKey: saidKey) ?? []
        guard !said.contains(game) else { return false }
        said.append(game)
        defaults.set(said, forKey: saidKey)
        return true
    }
}
