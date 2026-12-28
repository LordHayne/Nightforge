// Checks what Nightforge hands on of its own environment to the programs it starts (CleanEnvironment): with a made-up
// environment, through Subprocess and DetachedProcess on programs of the system's own (/usr/bin/env), with Engine's, legendary's
// and gogdl's environments, and in the sources – every start takes Nightforge's environment through CleanEnvironment.
// Never starts Wine, Steam or Nightforge: tests/CleanEnvironmentTest/run.sh
import Foundation

@main
struct CleanEnvironmentTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// What a shell of a coding session, a Terminal or a developer had, beside what every app has.
    static let foreign: [String: String] = [
        "CLAUDE_FOO": "1", "CLAUDECODE": "1", "CLAUDE_CODE_SESSION_ID": "x", "CLAUDE_CODE_USER_EMAIL": "someone@example.org",
        "ANTHROPIC_X": "1", "ANTHROPIC_BASE_URL": "https://example.org", "npm_config_cache": "/tmp/npm", "NODE_OPTIONS": "--inspect",
        "PYTHONPATH": "/tmp/py", "PYTHONHOME": "/tmp/py", "PYTHONDONTWRITEBYTECODE": "1",
        "DYLD_INSERT_LIBRARIES": "/nonexistent/library.dylib", "DYLD_LIBRARY_PATH": "/tmp/lib", "DYLD_FALLBACK_LIBRARY_PATH": "/tmp/lib",
        "__XPC_DYLD_LIBRARY_PATH": "/tmp/lib", "LD_PRELOAD": "/nonexistent/library.so", "GIT_EDITOR": "true", "MallocNanoZone": "0",
        "OSLogRateLimit": "64", "PWD": "/tmp", "OLDPWD": "/", "SHLVL": "2", "_": "/usr/bin/env", "TERM": "xterm-256color",
        "TERM_PROGRAM": "Apple_Terminal", "https_proxy": "http://proxy:3128", "DISPLAY": ":0", "TZ": "UTC",
        "_PYI_APPLICATION_HOME_DIR": "/tmp/_MEI", "LEGENDARY_CONFIG_PATH": "/tmp/legendary", "XDG_CONFIG_HOME": "/tmp/xdg",
        "SDL_GAMECONTROLLERCONFIG": "x", "API_TIMEOUT_MS": "1", "MCP_SERVER_CONNECTION_BATCH_SIZE": "1",
    ]

    /// What macOS gives every app, and what Nightforge, Wine and the graphics layers take.
    static let needed: [String: String] = [
        "HOME": "/tmp/test-home", "USER": "test", "LOGNAME": "test", "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "SHELL": "/bin/zsh",
        "TMPDIR": "/var/folders/xx/T/", "LANG": "de_DE.UTF-8", "LC_ALL": "de_DE.UTF-8", "LC_CTYPE": "UTF-8", "LANGUAGE": "de",
        "__CF_USER_TEXT_ENCODING": "0x1F5:0x0:0x3", "SSH_AUTH_SOCK": "/private/tmp/com.apple.launchd.x/Listeners",
        "COMMAND_MODE": "unix2003", "XPC_SERVICE_NAME": "application.io.github.lordhayne.nightforge.1.2", "XPC_FLAGS": "0x0",
        "__CFBundleIdentifier": "io.github.lordhayne.nightforge", "LaunchInstanceID": "ABC", "SECURITYSESSIONID": "186a6",
        "CFFIXED_USER_HOME": "/tmp/home",
        "WINE": "/opt/wine", "WINEDEBUG": "+loaddll", "WINEPREFIX": "/tmp/prefix", "WINE_LARGE_ADDRESS_AWARE": "1",
        "WINEDLLOVERRIDES": "d3d11=n", "DXVK_HUD": "fps", "DXMT_SHADER_CACHE_PATH": "/tmp/dxmt", "MTL_HUD_ENABLED": "1",
        "D3DM_ENABLE_METALFX": "1", "MVK_CONFIG_LOG_LEVEL": "1", "VKD3D_CONFIG": "dxr", "CX_APPLEGPTK_LIBD3DSHARED_PATH": "off",
        "VK_DRIVER_FILES": "/tmp/icd.json", "MESA_SHADER_CACHE_DIR": "/tmp/mesa", "ROSETTA_ADVERTISE_AVX": "1",
        "NIGHTFORGE_QUIT_LIMIT": "5", "NIGHTFORGE_TEST_STEAM_SECONDS": "1", "NIGHTFORGE_SPAWN_QOS": "utility",
        "DISABLE_NIGHTFORGE_VULKAN_LAYER": "1",
    ]

    static func sources() -> [(name: String, text: String)] {
        let folder = "Sources/Nightforge/"
        return ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".swift") }.sorted()
            .map { ($0, (try? String(contentsOfFile: folder + $0, encoding: .utf8)) ?? "") }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        // The real ps is never asked.
        ProcessList.program = "/usr/bin/false"

        // MARK: The list, with a made-up environment
        let made = foreign.merging(needed) { _, needed in needed }
        let kept = CleanEnvironment.filtered(made)
        check(kept == needed, "exactly what's needed passes, values as they were; extra: \(Set(kept.keys).subtracting(needed.keys).sorted()), missing: \(Set(needed.keys).subtracting(kept.keys).sorted())")
        for name in foreign.keys.sorted() { check(!CleanEnvironment.keeps(name), "\(name) stays behind") }
        check(CleanEnvironment.leftOut(made) == foreign.keys.sorted(), "what stays behind, sorted: \(CleanEnvironment.leftOut(made))")
        check(CleanEnvironment.filtered([:]).isEmpty, "nothing in, nothing out")
        // DYLD_* never, whatever it looks like.
        check(!["DYLD_INSERT_LIBRARIES", "DYLD_FRAMEWORK_PATH", "DYLD_PRINT_LIBRARIES", "DYLD_"].contains(where: CleanEnvironment.keeps),
              "no DYLD_* from the environment Nightforge was started with")
        check(!CleanEnvironment.ownPrefixes.keys.contains { "DYLD_X".hasPrefix($0) } && CleanEnvironment.system.keys.allSatisfy { !$0.hasPrefix("DYLD_") },
              "no family and no name on the list could let one through")
        // The marker that lets Nightforge's library hold a frame limit on D3DMetal: only a start's own decision sets it, never
        // the environment Nightforge was started with – a game with an anti-cheat would have it as well.
        check(!CleanEnvironment.keeps(D3DMetalPace.marker) && CleanEnvironment.keeps("NIGHTFORGE_QUIT_LIMIT"), "no marker for the frame limit from outside")
        // Lower case is another name: npm's and proxies' variables are no family of Nightforge's.
        check(!CleanEnvironment.keeps("wineprefix") && !CleanEnvironment.keeps("lc_all"), "the families are upper case")
        check(CleanEnvironment.system.values.allSatisfy { !$0.isEmpty } && CleanEnvironment.ownPrefixes.values.allSatisfy { !$0.isEmpty },
              "every name and family says why it's there")

        // MARK: The log line, names only
        check(CleanEnvironment.line(leftOut: []) == nil, "a start from the Dock: no line")
        let line = CleanEnvironment.line(leftOut: CleanEnvironment.leftOut(made)) ?? ""
        check(line.hasPrefix("Environment: \(foreign.count) variables Nightforge was started with reach no program it starts: "),
              "how many: \(line)")
        check(line.contains("CLAUDE_* (3)") && line.contains("CLAUDECODE") && line.contains("ANTHROPIC_* (2)") && line.hasSuffix(", …"),
              "names that share their first word as one, at most \(CleanEnvironment.shownInLine): \(line)")
        check(!foreign.values.contains { $0.count > 2 && line.contains($0) }, "never a value: \(line)")
        check(CleanEnvironment.line(leftOut: ["CLAUDECODE"]) == "Environment: 1 variable Nightforge was started with reach no program it starts: CLAUDECODE",
              "one alone")

        // MARK: Programs started without an environment of their own
        for (name, value) in foreign { setenv(name, value, 1) }
        setenv("WINEDEBUG", "+seh", 1)
        let plain = Subprocess.run("/usr/bin/env", [], capture: true, timeout: 5)
        let names = Set(plain.text.split(separator: "\n").compactMap { $0.split(separator: "=", maxSplits: 1).first.map(String.init) })
        check(plain.succeeded && names.contains("HOME") && names.contains("PATH"), "Subprocess: what every program needs is there (\(names.sorted()))")
        check(names.isDisjoint(with: foreign.keys), "Subprocess: nothing foreign (\(names.intersection(foreign.keys).sorted()))")
        check(plain.text.contains("WINEDEBUG=+seh"), "Subprocess: a developer's Wine switch passes as before")
        let given = Subprocess.run("/usr/bin/env", [], environment: ["CLAUDE_FOO": "given", "PATH": "/usr/bin:/bin"], capture: true, timeout: 5)
        check(given.text.contains("CLAUDE_FOO=given"), "an environment given by the caller is the caller's: what Nightforge builds isn't filtered")

        let output = FileManager.default.temporaryDirectory.appendingPathComponent("clean-environment-\(UUID().uuidString).txt")
        FileManager.default.createFile(atPath: output.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: output) }
        let detached = DetachedProcess()
        detached.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        detached.standardOutput = try? FileHandle(forWritingTo: output)
        do {
            try detached.run()
            check(detached.waitUntilExit(timeout: 10), "DetachedProcess: env ended")
        } catch {
            check(false, "DetachedProcess: env didn't start (\(error))")
        }
        let text = (try? String(contentsOf: output, encoding: .utf8)) ?? ""
        check(text.contains("HOME=") && !text.contains("CLAUDE_") && !text.contains("DYLD_") && !text.contains("PYTHONPATH="),
              "DetachedProcess without an environment: Nightforge's, filtered (\(text.split(separator: "\n").count) lines)")

        // MARK: The environments Nightforge builds
        let wine = URL(fileURLWithPath: "/nonexistent/engine/bin/wine")
        let engine = Engine.environment(wine: wine)
        check(Set(engine.keys).isDisjoint(with: foreign.keys.filter { $0 != "DYLD_INSERT_LIBRARIES" }), "Engine.environment: nothing foreign")
        check(engine["DYLD_INSERT_LIBRARIES"] == DockHider.path(), "Engine.environment: DYLD_INSERT_LIBRARIES only as Nightforge sets it (DockHider), never the shell's")
        check(engine["WINEPREFIX"] == Engine.prefix.path && engine["PATH"]?.hasPrefix("/nonexistent/engine/bin:") == true && engine["HOME"] != nil,
              "Engine.environment: Nightforge's own on top, Wine's folder first in PATH")
        let program = URL(fileURLWithPath: "/nonexistent/legendary")
        for (store, environment) in [("legendary", Legendary.environment(program: program)), ("gogdl", GOGDL.environment(program: program))] {
            check(Set(environment.keys).isDisjoint(with: foreign.keys.filter { $0 != "LEGENDARY_CONFIG_PATH" }), "\(store): nothing foreign")
            check(environment["WINEPREFIX"] == Engine.prefix.path && environment["HOME"] != nil, "\(store): its own on top")
        }
        check(Legendary.environment(program: program)["LEGENDARY_CONFIG_PATH"] == Legendary.configDir.path, "legendary: its folder, not the shell's")

        // MARK: The sources: every start goes through CleanEnvironment
        let files = sources()
        check(files.count > 100, "the sources are read (\(files.count))")
        for (name, text) in files where name != "CleanEnvironment.swift" {
            check(!text.contains("ProcessInfo.processInfo.environment"), "\(name) reads Nightforge's environment itself instead of CleanEnvironment.inherited")
        }
        // A Process without an environment of its own gets all of Nightforge's: each one sets it.
        let created = #/let (\w+) = Process\(\)/#
        var processes = 0, named = 0
        for (name, text) in files {
            let lines = text.components(separatedBy: "\n")
            for (index, line) in lines.enumerated() {
                let code = line.components(separatedBy: "//")[0]
                if code.contains(#/\bProcess\(\)/#) { named += 1 }
                guard let match = line.firstMatch(of: created) else { continue }
                processes += 1
                let variable = String(match.1)
                let following = lines[index..<min(lines.count, index + 30)].joined(separator: "\n")
                let runs = following.range(of: "\(variable).run()") ?? following.range(of: "(\(variable))")
                let sets = following.range(of: "\(variable).environment = ")
                check(sets != nil && (runs == nil || sets!.lowerBound < runs!.lowerBound),
                      "\(name):\(index + 1): \(variable) runs without an environment of its own")
            }
        }
        // Most starts go through Subprocess and DetachedProcess; the few made by hand are all of the shape looked for above.
        check(processes == named && processes >= 2, "every Process in the sources is looked at (\(processes) of \(named))")
        let detachedText = files.first { $0.name == "Detached.swift" }?.text ?? ""
        check(detachedText.contains("(environment ?? CleanEnvironment.inherited)") && detachedText.contains("process.environment = environment ?? CleanEnvironment.inherited"),
              "DetachedProcess: through the helper and without it, nil is CleanEnvironment.inherited")
        let subprocessText = files.first { $0.name == "Subprocess.swift" }?.text ?? ""
        check(subprocessText.contains("process.environment = environment ?? CleanEnvironment.inherited"), "Subprocess: nil is CleanEnvironment.inherited")
        let app = (try? String(contentsOfFile: "Sources/Nightforge/App.swift", encoding: .utf8)) ?? ""
        check(app.contains("CleanEnvironment.noteAtStart { GameLog.note($0) }"), "the start says what stayed behind")

        print(failures == 0 ? "✓ CleanEnvironment" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
