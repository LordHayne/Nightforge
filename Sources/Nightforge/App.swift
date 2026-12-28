import AppKit
import SwiftUI
import UserNotifications

@main
struct NightforgeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = LibraryModel()
    /// Views read strings through L10n, so the window content is rebuilt when this changes.
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    /// The margins differ on a TV: rebuilt with them, like the language.
    @ObservedObject private var tv = TVLayout.shared

    init() {
        LegacyMigration.run()  // before anything reads settings or the data folder
        GameIDMigration.run()  // settings kept per game: from Steam app IDs to store and ID
        // A start the last session left without its end gets one, before anything starts (StartEvidence.closeLeftOpen).
        StartEvidence.closeLeftOpenAtLaunch()
        // macOS's "Enter Full Screen" out of the View menu: Nightforge's own takes ⌃⌘F (FullScreen).
        UserDefaults.standard.register(defaults: ["NSFullScreenMenuItemEverywhere": false])
    }

    var body: some Scene {
        Window("Nightforge", id: "main") {
            LibraryView()
                .id(language + (tv.isOn ? ".tv" : ""))
                .environmentObject(model)
                .modifier(AccessibilityFromSettings())
                .frame(minWidth: 980, minHeight: 640)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 880)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(L10n.t("Rescan Library")) { model.rescan() }
                    .keyboardShortcut("r")
            }
            // A dialog over the library, not a window of its own.
            CommandGroup(replacing: .appSettings) {
                Button(L10n.t("Settings …")) { model.openSettings() }
                    .keyboardShortcut(",")
            }
            // Also with a sheet open, which AppKit's own Quit waits for (Quit).
            CommandGroup(replacing: .appTermination) {
                Button(L10n.t("Restart Nightforge")) { model.restartNightforge() }
                Button(L10n.t("Quit Nightforge")) { Quit.now(by: "the menu") }
                    .keyboardShortcut("q")
            }
            // Without a Space of its own: starting a game slides nothing (FullScreen).
            CommandGroup(after: .toolbar) {
                Button(L10n.t("Full Screen")) { FullScreen.toggle() }
                    .keyboardShortcut("f", modifiers: [.control, .command])
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // First: the launch's own event is the current one only here, before anything runs the run loop (LoginStart).
        let atLogin = LoginStart.asLoginItem(NSAppleEventManager.shared().currentAppleEvent)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        GameDisplay.follow()
        // Started from a shell: which of its variables stay behind (CleanEnvironment), by name.
        CleanEnvironment.noteAtStart { GameLog.note($0) }
        startedByMacOS(atLogin: atLogin)
        TVLayout.shared.start()
        GameOverlay.resumeLeftovers()
        // The Dock's setting, should the last session have ended without putting it back (DockAutoHide).
        DockAutoHide.run({ DockAutoHide.restore($0) }, why: ", after the last session ended without it")
        CurtainPreview.startIfAsked()
        MacIntegration.setUp(delegate: self)
        // Game apps an older Nightforge wrote get the key that lets their link start the game.
        Task.detached(priority: .utility) { GameShortcut.addKey(GameShortcut.key()) }
        // Quit from the Dock, `osascript … quit`, logging out: in place of AppKit's own handler,
        // which answered "User canceled" (-128) while a sheet was open (Quit).
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(quitEvent(_:withReplyEvent:)),
                                                     forEventClass: AEEventClass(kCoreEventClass),
                                                     andEventID: AEEventID(kAEQuitApplication))
    }

    /// Opened at login with console mode on: Nightforge sees to it that it's in front (LoginStart).
    @MainActor private func startedByMacOS(atLogin: Bool) {
        let plan = LoginStart.plan(asLoginItem: atLogin, consoleModeOn: ConsoleMode.isOn())
        if let line = LoginStart.line(asLoginItem: atLogin, plan: plan) { GameLog.note(line) }
        guard plan == .consoleInFront else { return }
        let start = Date()
        let mac = LoginStart.Mac(
            sleep: { try? await Task.sleep(for: .seconds($0)) },
            frontmost: { NSApp.isFrontmost },
            gameOn: { MacIntegration.model?.gameOnScreen == true },
            playerMoved: { LibraryModel.playerActed(within: Date().timeIntervalSince(start)) },
            comeToFront: {
                // With its window key, so the controller's highlight and presses reach it.
                NSApp.comeToFront { NSApp.windows.first { $0.title == "Nightforge" }?.makeKeyAndOrderFront(nil) }
            },
            note: { GameLog.note($0) })
        Task { await LoginStart.seeToTheFront(mac) }
    }

    /// The answer waits until Nightforge really quits (Quit.now): logging out or restarting goes on
    /// then, rather than hearing yes while Nightforge is still there.
    @MainActor @objc private func quitEvent(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        let manager = NSAppleEventManager.shared()
        let by = Self.sender(of: event)
        guard let held = manager.suspendCurrentAppleEvent() else {
            if !Quit.now(by: by) {
                reply.setParam(NSAppleEventDescriptor(int32: Int32(userCanceledErr)), forKeyword: keyErrorNumber)
            }
            return
        }
        guard !Quit.now(by: by, beforeQuitting: { manager.resume(withSuspensionID: held) }) else { return }
        // Removing itself: the sender hears that nothing happens now, as from AppKit.
        manager.replyAppleEvent(forSuspensionID: held)
            .setParam(NSAppleEventDescriptor(int32: Int32(userCanceledErr)), forKeyword: keyErrorNumber)
        manager.resume(withSuspensionID: held)
    }

    /// Who sent a quit, for wine.log: the Dock, `osascript` (an install script), logging out.
    private static func sender(of event: NSAppleEventDescriptor) -> String {
        guard let pid = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value, pid > 0 else {
            return "an Apple Event"
        }
        var name = [CChar](repeating: 0, count: 256)
        let length = proc_name(pid, &name, UInt32(name.count))
        return "an Apple Event from \(length > 0 ? String(cString: name) : "process \(pid)")"
    }

    /// Never a silent no: the one time it waits, Quit says why in wine.log.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard Quit.answer(removing: CompleteRemoval.isRunning) == .wait else { return .terminateNow }
        GameLog.note("Quit waits: Nightforge is removing itself and quits when that's done")
        return .terminateCancel
    }

    /// Right-click on the Dock icon: the last games played, one click to play.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        MacIntegration.dockMenu(target: self, action: #selector(playFromDock(_:)))
    }

    /// nightforge://play/<app ID> – from a game's app in ~/Applications (with its key it plays, else its page shows).
    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach { MacIntegration.open($0) }
    }

    @MainActor @objc private func playFromDock(_ item: NSMenuItem) {
        MacIntegration.open(id: item.representedObject as? String, play: true)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        MacIntegration.handle(response)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        GameLog.note("Quit by the last window closing")
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        // The script goes through the detached helper, which can take its time (Launch Services busy:
        // up to 30 s, DetachedProcess.run): Nightforge is still listed meanwhile, a quit that looks hung.
        let start = Date()
        // A game Nightforge knows of (its own start, or a Windows program from a game folder in its session) brings it
        // back when it ends; what other processes merely name doesn't (Engine.steamShutdownScript, GAME_AT_QUIT).
        // Unknown (no process list) is no game here: it only decides whether Nightforge comes back after one (12:08 on
        // 23.11.2026, a quit under three test chains).
        let gameAtQuit = Engine.gameAtQuit(started: MacIntegration.model?.running.isEmpty == false, windowsGame: Engine.windowsGameRunningKnown)
        Engine.scheduleSteamShutdown(restart: Engine.restarting, gameAtQuit: gameAtQuit, macGames: MacIntegration.model?.macGamesRunning ?? [])
        let took = Date().timeIntervalSince(start)
        if took >= 2 { GameLog.note("Quit: handing Steam's shutdown to its script took \(Int(took)) s") }
        // Battle.net's client, when the player turned that on and it has nothing under way (BattleNetTidy).
        let battleNetGame = MacIntegration.model?.battleNetGameRunning ?? false
        BattleNetTidy.quitClientIfIdle(gameRunning: battleNetGame)
        MacIntegration.model?.stopUpdatesForQuit()
        GameDisplay.quitting()
        GameOverlay.close()  // a game paused under the overlay runs on
        // Before Nightforge goes, not in a task that may not get to run: the Dock as the player had it.
        // In the line of the Dock's steps, after any still waiting (W1, 23.11.2026), and waited for.
        if let line = DockAutoHide.seriallyAndWait({ DockAutoHide.restore(DockAutoHide.live) }).logLine {
            GameLog.note(line + ", as Nightforge quits")
        }
    }
}
