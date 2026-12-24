import AppKit
import GameController
import ServiceManagement
import SwiftUI

/// Title and tabs flush with the rows below: a form never gets wider than this and keeps to the middle of a wider dialog (a TV's).
private struct OverForm: ViewModifier {
    var inset: CGFloat = 28

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: 704)
            .padding(.horizontal, inset)
            .frame(maxWidth: .infinity)
    }
}

/// Settings in tabs: where the games come from, how they run, the controller, and what
/// Nightforge is built on. The tabs are a row of buttons, so the pad reaches them too.
struct SettingsView: View {
    /// Four tabs (menu rebuild 0.4): the names are placeholders, kept in MenuNames.
    enum Tab: CaseIterable {
        case general, controller, storage, advanced

        var label: String {
            switch self {
            case .general: return MenuNames.tabAllgemein
            case .controller: return L10n.t("Controller")
            case .storage: return L10n.t("Storage")
            case .advanced: return MenuNames.erweitert
            }
        }
    }

    @State private var tab: Tab
    @EnvironmentObject private var model: LibraryModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.textScale) private var textScale
    @ObservedObject private var padFocus = PadFocus.shared

    /// Every tab as tall as the others. It grows with the text, or a TV shows half as many rows as there is room for.
    private var tabHeight: CGFloat { 440 * textScale }

    init(tab: Tab = .general) {
        _tab = State(initialValue: tab)
    }

    /// Console mode's own pages show: the tabs stand as a list beside the settings, as wide as the screen allows for.
    private var console: Bool { model.consoleSurface }
    private static let columnWidth: CGFloat = 176
    /// Beside the list a form gets no more than it fills (OverForm's 704 and its margins): wider, it would stand in the
    /// middle of its half, away from the ×. Before the text's size, which scaledWidth adds.
    private static func pageWidth(_ scale: CGFloat) -> CGFloat { min(640, 760 / scale) }

    private var column: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(Tab.allCases.enumerated()), id: \.element) { index, one in
                let on = one == tab
                Button { tab = one } label: {
                    HStack(spacing: 12) {
                        Capsule()
                            .fill(Color(nsColor: BrandArt.seamBlue))
                            .frame(width: 3, height: 18 * textScale)
                            .opacity(on ? 1 : 0)
                        Text(one.label)
                            .font(size: 16, weight: .semibold)
                            .foregroundStyle(Theme.muted.or(Theme.ink, when: on))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9)
                    .padding(.trailing, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .padFocus("settings.tab.\(index)", cornerRadius: 10, preferred: on, activate: { tab = one })
            }
            if model.controllerConnected {
                HStack(spacing: 8) {
                    ShoulderKey(model.padSymbols.shoulders[0])
                    ShoulderKey(model.padSymbols.shoulders[1])
                }
                .padding(.leading, 15)
                .padding(.top, 14)
            }
        }
        .padding(.leading, 20)
        .padding(.top, 6)
        .scaledWidth(Self.columnWidth)
        .animation(.easeOut(duration: 0.18), value: tab)
    }

    private var foot: some View {
        RowHintFoot()
            .modifier(OverForm())
            .padding(.bottom, 8)
    }

    private var page: some View {
        Group {
            switch tab {
            case .general:
                Form {
                    StoresSettings(part: .basic)
                    HomeSettingsForm(sources: model.homeSources, pinned: model.pinnedHomeGames, set: model.setHomeSource) {
                        model.movePin($0, by: $1)
                    }
                    GeneralSettings(part: .basic)
                }
                .frame(idealHeight: tabHeight)  // as tall as the others: the tabs stay where they are when one is chosen
            case .controller: ScrollView { ControllerSettings() }
                    .frame(idealHeight: tabHeight)  // every button's row scrolls
            case .storage: StorageSettings()
                    .frame(idealHeight: tabHeight)  // the list of games scrolls
            case .advanced:
                Form {
                    GeneralSettings(part: .advanced)
                    ControllerFineSettings()
                    StoresSettings(part: .advanced)
                    MaintenanceSettings()
                    AboutSettings()
                }
                .frame(idealHeight: tabHeight)  // the list of projects scrolls
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, 1, for: .scrollContent)  // under the title: a wide form keeps to the middle by itself
        .toggleStyle(GlassSwitchStyle())
        .buttonStyle(GlassTextButtonStyle(small: true))
        .padding(.horizontal, 8)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if console {
                GlassDialogHeader(title: L10n.t("Settings"), id: "settings") { dismiss() }
                    .padding(.leading, 35)  // over the list's words
                    .padding(.trailing, 36)
                    .padding(.top, 28)
                HStack(alignment: .top, spacing: 0) {
                    column
                    VStack(alignment: .leading, spacing: 0) {
                        page
                        foot
                    }
                }
                .padding(.top, 14)
            } else {
                GlassDialogHeader(title: L10n.t("Settings"), id: "settings") { dismiss() }
                    .modifier(OverForm())
                    .padding(.top, 28)
                // The pad starts on the tab that's open, not on the × above; L1/R1 go through the tabs.
                HStack(spacing: 8) {
                    if model.controllerConnected { ShoulderKey(model.padSymbols.shoulders[0]) }
                    Segmented(options: Tab.allCases.map { ($0, $0.label, nil) }, selection: tab, name: L10n.t("Settings"), id: "settings.tab",
                              preferSelected: true) { tab = $0 }
                    if model.controllerConnected { ShoulderKey(model.padSymbols.shoulders[1]) }
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(OverForm())
                    .padding(.top, 14)
                    .padding(.bottom, 2)
                page
                foot
            }
        }
        .scaledWidth(console ? Self.columnWidth + Self.pageWidth(textScale) : 640)
        // Never past the window: the tab's form scrolls instead, under the title and the tabs.
        .frame(maxHeight: DialogRoom.height)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: padFocus.focused) { _, id in padFocus.reveal(id) }
        .onChange(of: model.settingsTabStep) { _, step in
            let tabs = Tab.allCases
            guard let current = tabs.firstIndex(of: tab),
                  let next = PadRules.settingsTab(step.shoulder, current: current, count: tabs.count) else { return }
            tab = tabs[next]
            // The highlight was in the tab that's gone: it shows on the new one.
            if padFocus.focused != nil { padFocus.focus("settings.tab.\(next)") }
        }
        // The design's dialog: thick glass over the dimmed library, not a window of its own.
        .glassDialogBackground()
    }
}

/// Which half of a settings group a tab shows: the first level or what sits behind "Advanced".
private enum SettingsPart { case basic, advanced }

// MARK: - Stores

private struct StoresSettings: View {
    let part: SettingsPart
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var takeover = DriveTakeover.shared
    @AppStorage(Prefs.Keys.bottlesRoot) private var bottlesRoot = ""
    @AppStorage(Prefs.Keys.runnerPath) private var runnerPath = ""
    /// Folded away unless something is filled in: most players never need it.
    @State private var showsOwnWine = false
    /// The field the pad's A put the cursor in, as in every GlassTextField: a keyboard types there.
    @FocusState private var typing: OwnWineField?
    private enum OwnWineField { case bottles, wine }

    var body: some View {
        Group {
            if part == .basic {
            Section {
                LabeledContent {
                    Button(L10n.t("Manage")) { model.openLaunchers() }
                        .buttonStyle(GlassTextButtonStyle(small: true))
                        .padFocus("settings.launchers", activate: { model.openLaunchers() })
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("Launchers"))
                        Text(L10n.t("%ld of %ld signed in", model.signedInLaunchers, model.launchers.count))
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                        // What the dot on the gear is about.
                        if let ended = LauncherState.signedOutLine(model.launchers) {
                            Text(ended)
                                .font(size: 11, weight: .semibold)
                                .foregroundStyle(Theme.sodium)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .rowHint("settings.launchers", L10n.t("Nightforge downloads and starts Epic and GOG games itself. It never sees your login."))
                // Games on a drive that wait for this store's sign-in or for Steam for Mac.
                ForEach(takeover.lines(onDrives: Set(ExternalDrive.connected().map(\.url.path)))) { line in
                    DriveWaitRow(line: line, place: "stores")
                }
            }
            }

            // Only for players who bring their own Wine setup; Nightforge needs none of it.
            if part == .advanced {
            Section {
                Button { showsOwnWine.toggle() } label: {
                    HStack {
                        Text(L10n.t("CrossOver, Whisky and your own Wine"))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(size: 12, weight: .semibold, scales: false)
                            .foregroundStyle(Theme.muted)
                            .rotationEffect(.degrees(showsOwnWine ? 90 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(showsOwnWine ? L10n.t("Expanded") : L10n.t("Collapsed"))
                .padFocus("settings.ownWine", activate: { showsOwnWine.toggle() })
                .rowHint("settings.ownWine", L10n.t("Only needed to also show games from your own bottles."))
                if showsOwnWine {
                LabeledContent(L10n.t("Bottles Folder")) {
                    HStack {
                        TextField("", text: $bottlesRoot, prompt: Text(LibraryScanner.defaultBottlesRoot().path).foregroundStyle(Theme.dialogMuted))
                            .truncationMode(.middle)
                            .labelsHidden()
                            .focused($typing, equals: .bottles)
                            .accessibilityLabel(L10n.t("Bottles Folder"))
                            .padFocus("settings.bottlesRoot", activate: { typing = .bottles })
                        Button(L10n.t("Choose …")) { model.chooseBottlesFolder() }
                            .padFocus("settings.chooseBottles", activate: { model.chooseBottlesFolder() })
                            .rowHint("settings.chooseBottles", L10n.t("Where your CrossOver or Whisky bottles are."))
                    }
                }
                .rowHint("settings.bottlesRoot", L10n.t("Where your CrossOver or Whisky bottles are."))
                LabeledContent("Wine") {
                    TextField("", text: $runnerPath, prompt: Text(Launcher.detectRunner()).foregroundStyle(Theme.dialogMuted))
                        .truncationMode(.middle)
                        .labelsHidden()
                        .focused($typing, equals: .wine)
                        .accessibilityLabel(Text(verbatim: "Wine"))
                        .padFocus("settings.runnerPath", activate: { typing = .wine })
                }
                .rowHint("settings.runnerPath", L10n.t("Leave it empty for CrossOver. For Whisky or your own Wine, the path to its wine file."))
                Button(L10n.t("Rescan Library")) { model.rescan() }
                    .padFocus("settings.rescan", activate: { model.rescan() })
                }
            }
            }
        }
        .animation(.easeOut(duration: 0.2), value: showsOwnWine)
        .onAppear { showsOwnWine = !bottlesRoot.isEmpty || !runnerPath.isEmpty }
    }
}

// MARK: - General

private struct GeneralSettings: View {
    let part: SettingsPart
    @EnvironmentObject private var model: LibraryModel
    @AppStorage(Prefs.Keys.afterLaunch) private var afterLaunch = AfterLaunch.hide.rawValue
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @AppStorage(Prefs.Keys.performanceHUD) private var performanceHUD = false
    @AppStorage(Prefs.Keys.gameMode) private var gameMode = true
    @AppStorage(Prefs.Keys.notifyDownloads) private var notifyDownloads = true
    @AppStorage(Prefs.Keys.keepAwakeMinutes) private var keepAwakeMinutes = 0
    @AppStorage(Prefs.Keys.saveBattery) private var saveBattery = false
    @AppStorage(Prefs.Keys.backgroundUpdates) private var backgroundUpdates = false
    @AppStorage(Prefs.Keys.reduceMotion) private var reduceMotionSetting = ""
    @AppStorage(Prefs.Keys.largerText) private var largerText = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    private static func keepAwakeLabel(_ minutes: Int) -> String {
        switch minutes {
        case 0: return L10n.t("As usual")
        case 60: return L10n.t("1 hour")
        case let hours where hours % 60 == 0: return L10n.t("%ld hours", hours / 60)
        default: return L10n.t("%ld minutes", minutes)
        }
    }

    var body: some View {
        Group {
            if part == .basic {
            Section {
                Toggle(isOn: $backgroundUpdates) {
                    Text(L10n.t("Keep games up to date"))
                }
                .padFocus("settings.backgroundUpdates", toggle: $backgroundUpdates)
                .rowHint("settings.backgroundUpdates", L10n.t("Updates from Steam, Epic and GOG load while Nightforge is open and the Mac is plugged in. They wait while you play or download, and on a hotspot."))
                Toggle(isOn: $saveBattery) {
                    Text(L10n.t("Save battery"))
                }
                .padFocus("settings.saveBattery", toggle: $saveBattery)
                .rowHint("settings.saveBattery", L10n.t("On battery, games run at 30 FPS at most. Takes effect at the next game start."))
            } header: {
                SectionTitle(L10n.t("Games"))
            }
            Section {
                ChoiceRow(title: L10n.t("Language"), id: "settings.language", selection: $language,
                          options: AppLanguage.allCases.map { ($0.rawValue, $0.label) })
                LoginItemRow()
            } header: {
                SectionTitle(L10n.t("Nightforge"))
            }
            Section {
                Toggle(isOn: reduceMotion) {
                    Text(L10n.t("Reduce motion"))
                }
                .padFocus("settings.reduceMotion", toggle: reduceMotion)
                .rowHint("settings.reduceMotion", L10n.t("Cross-fades instead of zooming and sliding. Follows macOS until you change it here."))
                Toggle(isOn: $largerText) {
                    Text(L10n.t("Larger text"))
                }
                .padFocus("settings.largerText", toggle: $largerText)
                .rowHint("settings.largerText", L10n.t("All of Nightforge's text one step larger."))
            } header: {
                SectionTitle(L10n.t("Accessibility"))
            }
            } else {
            Section {
                LabeledContent {
                    HStack(spacing: 10) {
                        Text(model.d3dMetalStatus)
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.trailing)
                        Button(Engine.d3dMetalReady ? L10n.t("Change …") : L10n.t("Set Up …"), action: setUpDirectX12)
                            .padFocus("settings.d3dmetal", activate: setUpDirectX12)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("DirectX 12 (Apple's D3DMetal)"))
                        if model.d3dMetalIsBeta {
                            Text(L10n.t("This is a beta. Apple's finished version, %@, is under Change ….", D3DMetalSupply.finishedVersion))
                                .font(size: 12)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                .rowHint("settings.d3dmetal", L10n.t("For games that need DirectX 12."))
            } header: {
                SectionTitle(L10n.t("Graphics"))
            }
            Section {
                Toggle(isOn: $gameMode) {
                    Text(L10n.t("Game Mode"))
                }
                .onChange(of: gameMode) { _, _ in model.applySteamSettings() }
                .padFocus("settings.gameMode", toggle: $gameMode)
                .rowHint("settings.gameMode", L10n.t("Games get priority, controllers and headphones respond faster. Turn it off if the sound crackles."))
                Toggle(isOn: $performanceHUD) {
                    Text(L10n.t("Performance HUD in games"))
                }
                .onChange(of: performanceHUD) { _, shown in
                    model.applySteamSettings()
                    model.hudSettingChanged(shown)
                }
                .padFocus("settings.hud", toggle: $performanceHUD)
                .rowHint("settings.hud", L10n.t("Frames per second and frame times. Can be switched in the menu during a game, too."))
                ChoiceRow(title: L10n.t("Nightforge once a game has started"), id: "settings.afterLaunch", selection: $afterLaunch,
                          options: AfterLaunch.allCases.map { ($0.rawValue, $0.label) })
            } header: {
                SectionTitle(L10n.t("In games"))
            }
            Section {
                ChoiceRow(title: L10n.t("Keep the Mac awake"), id: "settings.keepAwake", selection: $keepAwakeMinutes,
                          options: IdleAwake.choices.map { ($0, Self.keepAwakeLabel($0)) })
                    .rowHint("settings.keepAwake", L10n.t("This long after the last input, only when plugged in. The screen may go dark."))
                Toggle(isOn: $notifyDownloads) {
                    Text(L10n.t("Notification after downloads"))
                }
                .padFocus("settings.notify", toggle: $notifyDownloads)
                .rowHint("settings.notify", L10n.t("Comes when Nightforge is in the background."))
            } header: {
                SectionTitle(L10n.t("Mac"))
            }
            }
        }
    }

    private func setUpDirectX12() {
        let change = Engine.d3dMetalReady
        model.closeSettings { model.askAboutD3DMetal(for: nil, change: change) }
    }

    /// Shows what applies now; set back to what macOS says, it follows macOS again.
    private var reduceMotion: Binding<Bool> {
        Binding(
            get: { Prefs.reduceMotion(system: systemReduceMotion, stored: reduceMotionSetting) },
            set: { reduceMotionSetting = $0 == systemReduceMotion ? "" : ($0 ? "on" : "off") }
        )
    }
}

/// Whether Nightforge opens with the Mac. macOS keeps the answer, and the player can change it there.
private struct LoginItemRow: View {
    @State private var loginItem = LoginItem.state(of: LoginItem.service.status)

    /// On while it's registered, also while macOS still waits for its OK.
    private var startsAtLogin: Binding<Bool> {
        Binding(get: { loginItem != .off },
                set: { loginItem = LoginItem.set($0, service: LoginItem.service, note: { GameLog.note($0) }) })
    }

    var body: some View {
        Toggle(isOn: startsAtLogin) {
            Text(L10n.t("Open when you log in"))
        }
        .padFocus("settings.loginItem", toggle: startsAtLogin)
        .rowHint("settings.loginItem", L10n.t("Nightforge starts when you log in to the Mac."))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem = LoginItem.state(of: LoginItem.service.status)
        }
        if loginItem == .needsApproval {
            Button(L10n.t("Confirm in System Settings …")) { SMAppService.openSystemSettingsLoginItems() }
                .padFocus("settings.loginItemApprove", cornerRadius: 15, activate: { SMAppService.openSystemSettingsLoginItems() })
        }
    }
}

/// A choice from a few values: the usual pop-up menu on a Mac screen, and on a TV (larger than the
/// Mac's steps) a row of buttons that grows with the text and that the pad reaches segment by segment.
private struct ChoiceRow<Value: Hashable>: View {
    let title: String
    let id: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    @Environment(\.textScale) private var textScale

    var body: some View {
        if textScale > TextLevels.larger {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                Segmented(options: options.map { ($0.value, $0.label, nil) }, selection: selection, name: title, id: id) { selection = $0 }
            }
        } else {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.value) { Text($0.label).tag($0.value) }
            }
            .padFocus(id, selection: $selection, values: options.map(\.value))
        }
    }
}

// MARK: - Controller, the fine-tuning (in Advanced)

private struct ControllerFineSettings: View {
    @EnvironmentObject private var model: LibraryModel
    @AppStorage(Prefs.Keys.padGlyphs) private var padGlyphs = PadSymbols.Style.automatic.rawValue
    @AppStorage(Prefs.Keys.padHaptics) private var padHaptics = true

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("Button labels"))
                Segmented(options: PadSymbols.Style.allCases.map { ($0.rawValue, $0.label, nil) }, selection: padGlyphs,
                          name: L10n.t("Button labels"), id: "settings.padGlyphs") { padGlyphs = $0 }
                    .onChange(of: padGlyphs) { _, _ in model.refreshPadSymbols() }
            }
            Toggle(isOn: $padHaptics) {
                Text(L10n.t("Vibration"))
            }
            .padFocus("settings.padHaptics", toggle: $padHaptics)
            .rowHint("settings.padHaptics", L10n.t("A short tap when you confirm or start a game, and while you hold the sticks for Nightforge's menu."))
        } header: {
            SectionTitle(L10n.t("Controller"))
        }
    }
}

// MARK: - Controller

/// A button in Settings › Controller › Every button: its symbol (two with "+" for a chord), or its
/// printed name on a small cap.
private struct PadGuideGlyph: View {
    let glyph: PadGuideRow.Glyph

    var body: some View {
        switch glyph {
        case .symbols(let names, let chord):
            HStack(spacing: 3) {
                ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                    if chord, index > 0 { Text("+").font(size: 12, weight: .semibold) }
                    PadGlyph(name, size: 17)
                }
            }
            .foregroundStyle(Theme.ink.opacity(0.88))
        case .label(let name):
            Text(name)
                .font(size: 10.5, weight: .bold)
                .foregroundStyle(Theme.ink.opacity(0.88))
                .padding(.horizontal, 7)
                .frame(height: 20)
                .background(Color.white.opacity(0.12), in: Capsule())
        }
    }
}

private struct ControllerSettings: View {
    @EnvironmentObject private var model: LibraryModel
    @AppStorage(Prefs.Keys.padPointer) private var padPointer = true
    @AppStorage(Prefs.Keys.pointerSpeed) private var pointerSpeed = 0
    @AppStorage(ConsoleMode.tvAutoKey) private var consoleOnTV = false
    @AppStorage(ConsoleMode.soundOnTVKey) private var consoleSound = true
    /// Looked up again whenever Nightforge comes back, from System Settings for example.
    @State private var pointerAccess = PadPointerAccess.state
    @State private var screenshotsAllowed = ScreenshotAccess.granted
    /// Bumped when a controller comes or goes, or its battery may have changed.
    @State private var refresh = 0
    @State private var pairing = false

    private var pointerAccessText: String {
        switch pointerAccess {
        case .granted: return L10n.t("Allowed. The controller reaches Steam's windows and questions from macOS.")
        case .afterRestart: return L10n.t("Allowed. It works once Nightforge has restarted.")
        case .missing: return L10n.t("Steam's windows and questions from macOS need the Accessibility permission. Turn it on once with a mouse or trackpad; after that it works from the couch.")
        }
    }
    @State private var homeButton = HomeButtonSetup.State.unavailable
    @State private var homeButtonIsOurs = false

    private static let bluetoothSettings = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!

    var body: some View {
        let pads = GCController.controllers().filter { $0.extendedGamepad != nil }
        VStack(alignment: .leading, spacing: 14) {
            // The connected controllers in one box, like the design's.
            VStack(spacing: 0) {
                if pads.isEmpty {
                    Text(L10n.t("No controller connected."))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                ForEach(Array(pads.enumerated()), id: \.offset) { index, pad in
                    if index > 0 { Rectangle().fill(.white.opacity(0.1)).frame(height: 1).padding(.horizontal, 14) }
                    padRow(pad)
                }
            }
            .glassWell()
            .id(refresh)

            Button(L10n.t("Pair a Controller …"), action: pair)
                .padFocus("settings.pair", cornerRadius: 15, activate: pair)
            if pairing {
                Text(L10n.t("PlayStation: hold PS and Create until the light flashes. Xbox: hold the pair button on top until the logo flashes. Nintendo: hold the sync button. Then choose it in the Bluetooth settings."))
                    .font(size: 12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // macOS 27: the PS or Xbox button opens Nightforge. Only the player can set that, in two steps
            // (System Settings for the held button, then macOS's question for the short press): one button.
            if HomeButtonSetup.exists, !pads.isEmpty {
                HStack(spacing: 12) {
                    Text(L10n.t("Open Nightforge with the controller's button"))
                    Spacer(minLength: 0)
                    if homeButton == .opensNightforge && homeButtonIsOurs {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.sodium)
                            .accessibilityLabel(L10n.t("Set up"))
                            .accessibilityRemoveTraits(.isSelected)
                    } else {
                        Button(L10n.t("Set Up …"), action: setUpHomeButton)
                            .padFocus("settings.homeButton", cornerRadius: 15, activate: setUpHomeButton)
                    }
                }
                .rowHint("settings.homeButton", L10n.t("Hold the PS or Xbox button to open Nightforge, press it briefly to go to Home. Set up once: System Settings first, then macOS asks for the button."))
                .onAppear { readHomeButton() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in readHomeButton() }
            }

            // Console mode (ConsoleMode): the same switch as in the power menu.
            let console = Binding(get: { model.consoleMode }, set: { model.setConsoleMode($0, by: "Settings") })
            SectionTitle(L10n.t("Console mode"))
                .padding(.top, 6)
            Toggle(isOn: console) {
                Text(L10n.t("Console mode"))
            }
            .padFocus("settings.consoleMode", toggle: console)
            .rowHint("settings.consoleMode", L10n.t("Full screen on every screen, the Dock stays away while you play."))

            Toggle(isOn: $consoleOnTV) {
                Text(L10n.t("Automatic on a TV"))
            }
            .padFocus("settings.consoleOnTV", toggle: $consoleOnTV)
            .rowHint("settings.consoleOnTV", L10n.t("Starts without asking once a TV is connected."))

            Toggle(isOn: $consoleSound) {
                Text(L10n.t("Sound from the TV"))
            }
            .padFocus("settings.consoleSound", toggle: $consoleSound)
            .rowHint("settings.consoleSound", L10n.t("Also when headphones were chosen. Afterwards your own output is back."))

            // What a mouse is otherwise needed for: Steam's windows, a question from macOS.
            Toggle(isOn: $padPointer) {
                Text(L10n.t("Controller as a mouse"))
            }
            .padFocus("settings.padPointer", toggle: $padPointer)
            .rowHint("settings.padPointer", L10n.t("Touchpad moves the pointer, press to click, two fingers scroll, press with two to right-click. Other pads: right stick and trigger while another app is in front."))
            if padPointer {
                HStack(spacing: 10) {
                    Text(L10n.t("Mouse speed"))
                    Spacer(minLength: 0)
                    Image(systemName: "tortoise.fill").font(size: 12).foregroundStyle(Theme.muted)
                    GlassStepSlider(step: $pointerSpeed, steps: PointerSpeed.steps)
                    Image(systemName: "hare.fill").font(size: 12).foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.t("Mouse speed"))
                .accessibilityValue(pointerSpeed == 0 ? L10n.t("Automatic") : String(format: "%+d", pointerSpeed))
                .accessibilityAdjustableAction { pointerSpeed = PointerSpeed.clamped(pointerSpeed + ($0 == .increment ? 1 : -1)) }
                // A puts it back into the middle.
                .padFocus("settings.pointerSpeed", activate: { pointerSpeed = 0 },
                          adjust: { pointerSpeed = PointerSpeed.clamped(pointerSpeed + $0) })
                .rowHint("settings.pointerSpeed", L10n.t("Goes by the size of the screen. In the middle, Nightforge's own speed."))
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(pointerAccessText)
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    switch pointerAccess {
                    case .granted:
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.sodium)
                            .accessibilityHidden(true)  // the text beside it says so
                    case .afterRestart:
                        // The switch is on, and macOS lets it count from Nightforge's next start: the way there, in one press.
                        Button(L10n.t("Restart")) { model.restartNightforge() }
                            .padFocus("settings.padPointerRestart", cornerRadius: 15, activate: { model.restartNightforge() })
                    case .missing:
                        Button(L10n.t("Allow …"), action: PadPointerAccess.ask)
                            .padFocus("settings.padPointerAllow", cornerRadius: 15, activate: PadPointerAccess.ask)
                    }
                }
            }

            // The overlay's buttons (GameOverlay), so they can be found before they're needed.
            SectionTitle(L10n.t("In a game"))
                .padding(.top, 6)
            HStack(spacing: 12) {
                OverlayChord(symbols: model.padSymbols)
                    .font(size: 16, weight: .semibold, scales: false)
                    .foregroundStyle(Theme.sodium)
                Text(L10n.t("Nightforge's menu in a game"))
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .padFocus("settings.overlayChord", cornerRadius: 10, activate: {})
            .rowHint("settings.overlayChord", L10n.t("Press both sticks and hold them for 2 seconds: continue, quit the game (also one that hangs) or go to Nightforge."))
            // The menu shows its screenshot row only with the permission, and that is given with a mouse or trackpad: here.
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.t("Screenshots in a game"))
                    if !screenshotsAllowed {
                        Text(L10n.t("Needs a permission from macOS once, given with a mouse or trackpad."))
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if screenshotsAllowed {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.sodium)
                        .accessibilityLabel(L10n.t("Allowed"))
                        .accessibilityRemoveTraits(.isSelected)  // the check mark brings it along
                } else {
                    Button(L10n.t("Allow …"), action: ScreenshotAccess.ask)
                        .padFocus("settings.screenshotsAllow", cornerRadius: 15, activate: ScreenshotAccess.ask)
                }
            }
            .rowHint("settings.screenshotsAllow", L10n.t("Nightforge then takes the picture from its menu in the game: only the game's window, saved where macOS saves its own."))

            // Every button, to look up any time. Each row takes the pad's highlight, so ↓ walks the
            // list and it scrolls along.
            SectionTitle(L10n.t("Every button"))
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 0) {
                let present = GCController.current?.extendedGamepad.map { PadPart.present(on: $0) }
                ForEach(PadGuideRow.all(model.padSymbols, present: present), id: \.id) { row in
                    HStack(spacing: 12) {
                        PadGuideGlyph(glyph: row.glyph)
                            .frame(width: 84, alignment: .leading)
                        Text(row.meaning)
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    // The symbols' own names are macOS's ("Close" for X): the button as it's printed, with what it does.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.name)
                    .accessibilityValue(row.meaning)
                    .padFocus("settings.button.\(row.id)", cornerRadius: 10, activate: {})
                }
            }
        }
        .modifier(OverForm(inset: 20))  // the tabs' own 8 come on top: as wide as the forms of the other tabs
        .padding(.top, 14)
        .padding(.bottom, 12)
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in refresh += 1; pairing = false }
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in refresh += 1 }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            pointerAccess = PadPointerAccess.state
            screenshotsAllowed = ScreenshotAccess.granted
        }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in refresh += 1 }
    }

    private func setUpHomeButton() {
        if homeButton == .opensNightforge {
            model.askForHomeButton()
        } else {
            HomeButtonSetup.openSettings()
        }
    }

    private func readHomeButton() {
        homeButton = HomeButtonSetup.current()
        homeButtonIsOurs = HomeButtonSetup.appMayHaveButton()
    }

    /// One controller: its name, that it works everywhere, and its battery.
    private func padRow(_ pad: GCController) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "gamecontroller")
                .font(size: 16, weight: .semibold, scales: false)
                .foregroundStyle(Theme.sodium)
            VStack(alignment: .leading, spacing: 3) {
                Text(pad.vendorName ?? pad.productCategory)
                    .font(size: 13.5, weight: .semibold)
                Text(L10n.t("Connected · works in Nightforge and in games with controller support"))
                    .font(size: 12)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            if let battery = pad.battery, battery.batteryState != .unknown {
                Label(Format.percent(Int((battery.batteryLevel * 100).rounded())),
                      systemImage: battery.batteryState == .charging ? "battery.100.bolt" : Self.batterySymbol(battery.batteryLevel))
                    .font(size: 12).monospacedDigit()
                    .foregroundStyle(Theme.muted.or(Theme.sodium, when: battery.batteryLevel < 0.2 && battery.batteryState != .charging))
                    .help(L10n.t("Controller battery"))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.t("Controller battery"))
                    .accessibilityValue(Format.percent(Int((battery.batteryLevel * 100).rounded())))
            }
        }
        .padding(14)
    }

    /// Pairing happens in macOS: open its Bluetooth settings and say what to press on the controller.
    private func pair() {
        pairing = true
        NSWorkspace.shared.open(Self.bluetoothSettings)
    }

    private static func batterySymbol(_ level: Float) -> String {
        switch level {
        case ..<0.13: return "battery.0percent"
        case ..<0.38: return "battery.25percent"
        case ..<0.63: return "battery.50percent"
        case ..<0.88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}

// MARK: - Maintenance (in Advanced)

/// Shader caches, restart and complete removal.
private struct MaintenanceSettings: View {
    @EnvironmentObject private var model: LibraryModel
    /// The shader caches' size; nil while measured or cleared.
    @State private var shaderSize: Int64?
    @State private var clearingShaders = false
    /// "Remove Nightforge completely": what it would take, once measured; then the question.
    @State private var removal: RemovalPlan?
    @State private var measuringRemoval = false
    @State private var removing = false
    @State private var removalPhase: CompleteRemoval.Phase?
    @State private var removalError: String?

    private struct RemovalPlan: Identifiable {
        let id = UUID()
        /// The games in Nightforge's folder (Windows games, GOG's Mac versions) and their stores.
        let games: Int
        let gamesSize: Int64
        let stores: Set<Provider>
        let ownSize: Int64
        let savesSize: Int64
    }

    var body: some View {
        Group {
            Section {
                LabeledContent {
                    HStack(spacing: 8) {
                        if let shaderSize {
                            Text(Format.bytes(shaderSize)).monospacedDigit().foregroundStyle(Theme.muted)
                        } else {
                            GlassSpinner()
                        }
                        Button(L10n.t("Clear"), action: clearShaders)
                            .disabled(!canClearShaders)
                            .padFocus("storage.clearShaders", enabled: canClearShaders, activate: clearShaders)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("Shader caches"))
                        if gameBusy {
                            Text(L10n.t("Quit the game first – it's using them."))
                                .font(size: 12)
                                .foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .rowHint("storage.clearShaders", L10n.t("Rebuilt by itself – the next start of each game takes a moment longer."))
            } header: {
                SectionTitle(L10n.t("Caches"))
            }
            .task { await measureShaders() }

            Section {
                HStack {
                    Button(L10n.t("Remove Nightforge Completely …"), action: planRemoval)
                        .disabled(gameBusy || measuringRemoval || removing)
                        .padFocus("storage.removeAll", enabled: !gameBusy && !measuringRemoval && !removing, activate: planRemoval)
                    if measuringRemoval || removing {
                        GlassSpinner()
                        Text(removing ? removalText : L10n.t("Measuring …")).font(size: 12).foregroundStyle(Theme.muted)
                    }
                }
                .rowHint("storage.removeAll", L10n.t("Deletes the engine, the Windows environment with its games, caches and settings. Saves only on this Mac are copied to Documents first."))
                // On a row, not on the Section: there they would be asked once per row.
                .sheet(item: $removal) { plan in
                    GlassQuestion(L10n.t("Remove Nightforge completely?"), message: removalMessage(plan), id: "removeAll") {
                        // Return keeps everything; removing takes a deliberate click or a pad move first.
                        Button(L10n.t("Cancel")) { removal = nil }
                            .buttonStyle(GlassTextButtonStyle())
                            .keyboardShortcut(.defaultAction)
                            .padFocus("removeAll.cancel", cornerRadius: 21, preferred: true, activate: { removal = nil })
                        Button(L10n.t("Remove Everything"), action: removeEverything)
                            .buttonStyle(GlassTextButtonStyle(destructive: true))
                            .padFocus("removeAll.confirm", cornerRadius: 21, activate: removeEverything)
                    }
                }
                .sheet(item: DialogMessage.item($removalError)) { error in
                    GlassQuestion(L10n.t("Nothing was removed"), message: error.text, id: "removeAllFailed") {
                        Button(L10n.t("OK")) { removalError = nil }
                            .buttonStyle(GlassTextButtonStyle(prominent: true))
                            .keyboardShortcut(.defaultAction)
                            .padFocus("removeAllFailed.ok", cornerRadius: 21, preferred: true, activate: { removalError = nil })
                    }
                }
            }
        }
    }

    /// A game running or starting has its shaders open.
    private var gameBusy: Bool { !model.running.isEmpty || model.launchingID != nil }

    private var canClearShaders: Bool { !gameBusy && !clearingShaders && (shaderSize ?? 0) > 0 }

    nonisolated private static var shaderFolders: [URL] {
        ShaderCaches.folders(steamapps: LibraryScanner.libraryFolders(steamRoot: Engine.steamRoot, bottle: Engine.bottle))
    }

    private func measureShaders() async {
        shaderSize = await Task.detached(priority: .utility) { ShaderCaches.size(Self.shaderFolders) }.value
    }

    private func clearShaders() {
        guard canClearShaders else { return }
        clearingShaders = true
        shaderSize = nil
        Task {
            _ = await Task.detached(priority: .userInitiated) { ShaderCaches.clear(Self.shaderFolders) }.value
            clearingShaders = false
            await measureShaders()
        }
    }

    private func planRemoval() {
        guard !gameBusy else { return }
        measuringRemoval = true
        // Games on a drive aren't in Nightforge's folder: they stay there (`inNightforgeFolder`).
        let games = model.allGames.filter { $0.inNightforgeFolder && $0.install != .notInstalled && $0.install != .inStore }
        let gamesSize = games.reduce(Int64(0)) { $0 + $1.sizeOnDisk }
        Task {
            let (own, saves) = await Task.detached(priority: .userInitiated) {
                let total = CompleteRemoval.targets().reduce(Int64(0)) { $0 + LibraryScanner.folderSize($1) }
                let saves = CompleteRemoval.saveSources().reduce(Int64(0)) { $0 + LibraryScanner.folderSize($1.source) }
                return (total, saves)
            }.value
            measuringRemoval = false
            removal = RemovalPlan(games: games.count, gamesSize: gamesSize, stores: Set(games.map(\.provider)),
                                  ownSize: max(0, own - gamesSize), savesSize: saves)
        }
    }

    private func removalMessage(_ plan: RemovalPlan) -> String {
        var parts: [String] = []
        if let games = CompleteRemoval.gamesNote(count: plan.games, size: plan.gamesSize, stores: plan.stores) { parts.append(games) }
        parts.append(L10n.t("The game engine, the Windows environment, caches and settings: %@.", Format.bytes(plan.ownSize)))
        if plan.savesSize > 0 {
            parts.append(L10n.t("Saves that are only on this Mac (%@) are copied to Documents › Nightforge Saves first.", Format.bytes(plan.savesSize)))
        }
        parts.append(L10n.t("Steam for Mac with its Mac games and your saves in your stores' clouds stay. Then Nightforge moves itself to the Bin and quits."))
        return parts.joined(separator: "\n\n")
    }

    private func removeEverything() {
        removal = nil
        removing = true
        removalPhase = nil
        Task {
            do {
                try await CompleteRemoval.run { removalPhase = $0 }
            } catch {
                removing = false
                removalPhase = nil
                // The error says which of the two it was (CompleteRemoval.RemovalError).
                removalError = error.localizedDescription
            }
        }
    }

    /// What the line under the button says while the job runs.
    private var removalText: String {
        switch removalPhase {
        case .stopping: return L10n.t("Ending Steam and Wine …")
        case .copyingSaves: return L10n.t("Copying saves …")
        case .deleting: return L10n.t("Deleting files …")
        case nil: return L10n.t("Removing …")
        }
    }
}

// MARK: - Storage

private struct StorageSettings: View {
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var takeover = DriveTakeover.shared
    /// Nightforge's own folder without the games in it (engine, Windows environment, Steam, caches);
    /// nil while it's being measured.
    @State private var ownSize: Int64?
    /// A drive that isn't coming back: asking whether to forget it.
    @State private var forgetting: String?
    /// The game (`Game.id`) whose entries are unfolded.
    @State private var unfolded: String?

    private struct Disk {
        let name: String
        let total: Int64
        let free: Int64
    }

    private var disk: Disk? {
        let keys: Set<URLResourceKey> = [.volumeLocalizedNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? SpaceCheck.existingFolder(for: Engine.supportDir).resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity else { return nil }
        return Disk(name: values.volumeLocalizedName ?? "Macintosh HD", total: Int64(total),
                    free: values.volumeAvailableCapacityForImportantUsage ?? 0)
    }

    /// Installed and downloading games on the Mac itself, biggest first.
    private var games: [Game] {
        model.allGames.filter { $0.install != .notInstalled && $0.install != .inStore && DriveLibrary.drive(of: $0.installDir) == nil }
            .sorted { $0.sizeOnDisk > $1.sizeOnDisk }
    }

    /// Every external drive plugged in, an empty one too, each with its games (not Time Machine disks or disk images).
    private var drives: [(drive: ExternalDrive, games: [Game])] {
        ExternalDrive.withGames(ExternalDrive.connected(), games: model.allGames)
    }

    /// Games on drives that aren't plugged in, by drive.
    private var unplugged: [(drive: String, games: [String])] {
        Dictionary(grouping: model.allGames.filter { $0.missingDrive != nil }, by: { $0.missingDrive ?? "" })
            .map { ($0.key, $0.value.map(\.name).sorted()) }
            .sorted { $0.drive < $1.drive }
    }

    var body: some View {
        let games = self.games
        let gamesSize = games.reduce(Int64(0)) { $0 + $1.takesNow }
        Form {
            if let disk {
                Section {
                    let own = ownSize ?? 0
                    let other = max(0, disk.total - disk.free - gamesSize - own)
                    StorageBar(parts: [(gamesSize, Theme.sodium), (own, Theme.storageNightforge), (other, .white.opacity(0.25))],
                               total: disk.total)
                    HStack(spacing: 16) {
                        legend(L10n.t("Games"), gamesSize, Theme.sodium)
                        if let ownSize {
                            legend("Nightforge", ownSize, Theme.storageNightforge)
                        } else {
                            HStack(spacing: 6) { GlassSpinner(size: 12); Text(L10n.t("Measuring Nightforge …")) }
                                .font(size: 12).foregroundStyle(Theme.muted)
                        }
                        legend(L10n.t("Other"), other, .white.opacity(0.25))
                        Spacer()
                        Text(L10n.t("%@ free", Format.room(disk.free)))
                            .font(size: 12).monospacedDigit()
                            .foregroundStyle(Theme.muted)
                    }
                    .accessibilityElement(children: .combine)
                    .padFocus("storage.disk", cornerRadius: 10, activate: {})
                    .rowHint("storage.disk", L10n.t("“Nightforge” is the game engine, the Windows environment and Steam itself – everything besides the games."))
                } header: {
                    SectionTitle(disk.name)
                }
            }

            // Each drive plugged in, an empty one too, under the Mac's disk: its bar, its format and what that means for games.
            ForEach(drives, id: \.drive.id) { drive, games in
                Section {
                    let size = games.reduce(Int64(0)) { $0 + $1.takesNow }
                    let other = max(0, drive.total - drive.free - size)
                    StorageBar(parts: [(size, Theme.sodium), (other, .white.opacity(0.25))], total: drive.total)
                    HStack(spacing: 16) {
                        legend(L10n.t("Games"), size, Theme.sodium)
                        legend(L10n.t("Other"), other, .white.opacity(0.25))
                        Spacer()
                        Text(L10n.t("%@ free", Format.room(drive.free)) + " · " + drive.formatName + " · " + drive.check.verdict)
                            .font(size: 12).monospacedDigit()
                            .foregroundStyle(Theme.muted)
                    }
                    if let note = drive.check.note(drive.name) {
                        Text(note).font(size: 12).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                    }
                    DrivePrepareRows(drive: drive)
                    // Games there that wait for a sign-in or Steam for Mac: one line each, with its button.
                    ForEach(takeover.lines(onDrives: [drive.url.path])) { line in DriveWaitRow(line: line, place: "storage") }
                    if games.isEmpty && takeover.lines(onDrives: [drive.url.path]).isEmpty {
                        Text(L10n.t("No games on %@ yet.", drive.name)).foregroundStyle(Theme.muted)
                    }
                } header: {
                    SectionTitle(drive.name)
                }
            }

            Section {
                if games.isEmpty {
                    Text(L10n.t("No games on this Mac yet.")).foregroundStyle(Theme.muted)
                }
                ForEach(games) { game in row(game) }
            } header: {
                SectionTitle(L10n.t("Games on this Mac"))
            }

            // Then the games, drive by drive: they move like the Mac's. An id of their own: the drive's
            // bar above goes by drive.id, and two sections with one id in a Form lose their rows.
            ForEach(drives.filter { !$0.games.isEmpty }, id: \.drive.gamesSectionID) { drive, games in
                Section {
                    ForEach(games) { game in row(game) }
                } header: {
                    SectionTitle(L10n.t("Games on %@", drive.name))
                }
            }

            ForEach(unplugged, id: \.drive) { drive, names in
                Section {
                    Text(names.count == 1 ? L10n.t("%@ – plug it in to play or move it.", names[0])
                                          : L10n.t("%@ – plug it in to play or move them.", names.joined(separator: ", ")))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    // Lost, broken or formatted anew: its games stop waiting for it and download again.
                    Button(L10n.t("Forget Drive …")) { forgetting = drive }
                        .disabled(!model.canForgetDrive)
                        .padFocus("storage.forget.\(drive)", enabled: model.canForgetDrive, activate: { forgetting = drive })
                } header: {
                    SectionTitle(L10n.t("%@ · not connected", drive))
                }
            }

        }
        .sheet(item: DialogMessage.item($forgetting)) { drive in
            GlassQuestion(L10n.t("Forget %@?", drive.text), message: L10n.t("Its games count as not installed afterwards and can be downloaded again, onto your Mac or another drive. They stay in your store libraries, nothing is deleted on your Mac, and saves in the Windows environment stay. Plugged in again later, %@ brings its games back without a download.", drive.text), id: "forgetDrive") {
                // Return keeps the drive in the list; forgetting takes a deliberate click or a pad move first.
                Button(L10n.t("Cancel")) { forgetting = nil }
                    .buttonStyle(GlassTextButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .padFocus("forgetDrive.cancel", cornerRadius: 21, preferred: true, activate: { forgetting = nil })
                Button(L10n.t("Forget Drive")) { forgetDrive(drive.text) }
                    .buttonStyle(GlassTextButtonStyle(destructive: true))
                    .padFocus("forgetDrive.confirm", cornerRadius: 21, activate: { forgetDrive(drive.text) })
            }
        }
        .task(id: model.allGames.count) {
            let builtIn = model.allGames.filter { $0.inNightforgeFolder && $0.install != .notInstalled && $0.install != .inStore }
                .reduce(Int64(0)) { $0 + $1.takesNow }
            let folder = Engine.supportDir
            let total = await Task.detached(priority: .utility) { LibraryScanner.folderSize(folder) }.value
            ownSize = max(0, total - builtIn)
        }
    }

    /// One game: its size, and behind "⋯" its folder, "Move to …" and "Uninstall …" (the quick menu's words).
    /// The entries unfold under it: a Menu can't be opened with the controller.
    private func row(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent {
                HStack(spacing: 8) {
                    Text(Format.bytes(game.takesNow)).monospacedDigit().foregroundStyle(Theme.muted)
                    Button { toggleActions(game) } label: { Image(systemName: "ellipsis") }
                        .accessibilityLabel([L10n.t("More"), game.name].joined(separator: ", "))
                        .accessibilityValue(unfolded == game.id ? L10n.t("Expanded") : L10n.t("Collapsed"))
                        .padFocus("storage.more.\(game.id)", activate: { toggleActions(game) })
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.name).lineLimit(1)
                    Text(model.move?.game.id == game.id ? L10n.t("Moving …")
                         : Self.loading(game) ?? game.lastPlayed.map { L10n.t("Last played %@", Format.relative($0)) } ?? L10n.t("Never played"))
                        .font(size: 12)
                        .foregroundStyle(Theme.muted)
                    if let note = game.moveNote {
                        Text(note).font(size: 12).foregroundStyle(Theme.muted)
                    }
                }
            }
            if unfolded == game.id {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Button(GameAction.reveal.title(game)) { reveal(game) }
                        .padFocus("storage.reveal.\(game.id)", activate: { reveal(game) })
                    if model.canMove(game) {
                        Button(GameAction.move.title(game)) { move(game) }
                            .padFocus("storage.move.\(game.id)", activate: { move(game) })
                    }
                    if model.canUninstall(game) {
                        Button(game.isInstalled ? L10n.t("Uninstall …") : L10n.t("Cancel Download")) { uninstall(game) }
                            .padFocus("storage.uninstall.\(game.id)", activate: { uninstall(game) })
                    }
                }
            }
        }
    }

    /// "Downloading … 48 %" instead of when it was played.
    private static func loading(_ game: Game) -> String? {
        guard case .downloading(let fraction) = game.install else { return nil }
        return PlayButton.download(fraction, paused: game.downloadPaused || game.downloadNeedsSpace != nil)
    }

    private func toggleActions(_ game: Game) { unfolded = unfolded == game.id ? nil : game.id }

    private func forgetDrive(_ name: String) {
        forgetting = nil
        Task { if await model.forgetDrive(name) { Toasts.shared.show(L10n.t("%@ is forgotten – its games can be downloaded again", name)) } }
    }

    private func legend(_ title: String, _ bytes: Int64, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text("\(title) \(Format.bytes(bytes))").monospacedDigit()
        }
        .font(size: 12)
    }

    private func reveal(_ game: Game) {
        let folder = FileManager.default.fileExists(atPath: game.installDir.path) ? game.installDir : game.installDir.deletingLastPathComponent()
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }

    /// Asks in the main window, like the game's own Uninstall button.
    private func uninstall(_ game: Game) {
        model.closeSettings { model.requestUninstall(game) }
    }

    /// Asks where in the main window, where the downloads panel then shows the move.
    private func move(_ game: Game) {
        model.closeSettings { model.requestMove(game) }
    }
}

/// How a disk is used: one bar, parts left to right, the rest free.
private struct StorageBar: View {
    let parts: [(bytes: Int64, color: Color)]
    let total: Int64

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Rectangle().fill(part.color)
                        .frame(width: max(0, geo.size.width * CGFloat(part.bytes) / CGFloat(max(total, 1))))
                }
                Spacer(minLength: 0)
            }
            .background(Color.white.opacity(0.1))
            .clipShape(Capsule())
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

// MARK: - About

private struct AboutSettings: View {
    @EnvironmentObject private var model: LibraryModel
    /// What the player's own look for a newer version brought; nil before it.
    @State private var answer: Updater.Answer?
    @State private var asking = false

    private struct Credit: Identifiable {
        let name: String
        let version: String?
        let role: String
        let license: String
        var id: String { name }
    }

    var body: some View {
        Group {
            Section {
                LabeledContent {
                    if model.availableUpdate != nil {
                        Button(L10n.t("Update"), action: install)
                            .buttonStyle(GlassTextButtonStyle(prominent: true, small: true))
                            .disabled(model.updating)
                            .padFocus("settings.update", enabled: !model.updating, activate: install)
                    } else {
                        Button(L10n.t("Check for Updates"), action: look)
                            .disabled(asking)
                            .padFocus("settings.checkUpdate", enabled: !asking, activate: look)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("Version %@", Updater.currentVersion))
                        if let line = updateLine {
                            Text(line)
                                .font(size: 12)
                                .foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Label {
                    Text(L10n.t("No account. No telemetry. No background service."))
                        .fontWeight(.semibold)
                } icon: {
                    Image(systemName: "lock.fill")
                }
                .padFocus("settings.privacy", activate: {})
                .rowHint("settings.privacy", L10n.t("No data goes to Nightforge. For covers, details and updates the app asks Steam, GOG, Epic and GitHub. A problem report only becomes public once you submit it."))
                // Calm on purpose: nothing is wrong on this Mac, an online list just didn't count.
                if !SignedLists.refused.isEmpty {
                    Label {
                        Text(L10n.t("An online list (game fixes, components or AppleGamingWiki's reports) wasn't signed by Nightforge, so it was left out. Nightforge keeps using the lists it has."))
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "checkmark.shield")
                    }
                }
                if !SignedLists.older.isEmpty {
                    Label {
                        Text(L10n.t("An online list was older than the one Nightforge already has, so it was left out. Nightforge keeps the newer one."))
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "checkmark.shield")
                    }
                }
            } header: {
                SectionTitle(L10n.t("About Nightforge"))
            }

            Section {
                Text(L10n.t("Nightforge is free software under the GPL-3.0. It stands on these projects – thank you to everyone behind them. Their licence files ship inside the app."))
                    .font(size: 12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(credits) { credit in
                    LabeledContent {
                        Text(credit.license)
                            .font(size: 12)
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 220, alignment: .trailing)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(credit.name)
                                if let version = credit.version {
                                    Text(version).font(size: 12).foregroundStyle(Theme.muted).monospacedDigit()
                                }
                            }
                            Text(credit.role).font(size: 12).foregroundStyle(Theme.muted)
                        }
                    }
                }
                Button(L10n.t("Show Licence Files"), action: showLicences)
                    .padFocus("settings.licences", activate: showLicences)
                Button(L10n.t("Show the First Start Again"), action: showReveal)
                    .padFocus("settings.reveal", activate: showReveal)
                Button(L10n.t("Show the Tour Again"), action: showTour)
                    .padFocus("settings.tour", activate: showTour)
            } header: {
                SectionTitle(L10n.t("Built on"))
            }
        }
    }

    private var updateLine: String? {
        if asking { return L10n.t("Checking …") }
        if let update = model.availableUpdate { return L10n.t("Version %@ is ready.", update.version) }
        switch answer {
        case .current: return L10n.t("Nightforge is up to date.")
        case .silent: return L10n.t("GitHub doesn't answer right now. Try again later.")
        case .newer, nil: return nil
        }
    }

    private func look() {
        guard !asking else { return }
        asking = true
        Task {
            answer = await model.lookForAppUpdate()
            asking = false
        }
    }

    /// The dialog closes first: what holds an update back is said over the library.
    private func install() { model.closeSettings { model.installUpdate() } }

    /// From the component list at hand (the last one fetched, else the app's own) – no network.
    private var credits: [Credit] {
        let components = ComponentStore.localManifest()?.components ?? []
        // Apple's D3DMetal comes from the player's choice, not always from the list.
        let apple = components.contains { $0.id == Engine.d3dMetalID } || !Engine.d3dMetalReady ? []
            : [Credit(name: "D3DMetal", version: nil, role: L10n.t("DirectX 12 on Metal (Apple)"), license: "Apple Game Porting Toolkit licence")]
        return components.map { Credit(name: Self.name(of: $0), version: $0.version, role: Self.role(of: $0), license: $0.license) }
            + apple
            + [Credit(name: "umu-protonfixes", version: nil, role: L10n.t("Fixes for single games"), license: "BSD-2-Clause"),
               Credit(name: "AreWeAntiCheatYet", version: nil, role: L10n.t("Which games' anti-cheat runs where"), license: "MIT"),
               Credit(name: "FileDetectionRuleSets (SteamDB)", version: nil, role: L10n.t("Anti-cheat and launchers by file name"),
                      license: "MIT")]
    }

    private static func name(of component: Component) -> String {
        switch component.id {
        case "wine": return "Wine"
        case "winecx": return "Wine (CrossOver)"
        case "d3dmetal": return "D3DMetal"
        case "dxmt": return "DXMT"
        case "dxvk-macos": return "DXVK-macOS"
        case "dxvk": return "DXVK"
        case "moltenvk": return "MoltenVK"
        case "kosmickrisp": return "KosmicKrisp (Mesa)"
        case "winetricks": return "winetricks"
        case "cabextract": return "cabextract"
        case "gamepad": return L10n.t("Wine with controller support")
        case "graphics": return L10n.t("Wine with DXMT")
        default: return component.id
        }
    }

    private static func role(of component: Component) -> String {
        switch component.id {
        case "wine", "winecx", "gamepad", "graphics": return L10n.t("Runs Windows games on the Mac")
        case "d3dmetal": return L10n.t("DirectX 12 on Metal (Apple)")
        case "dxmt": return L10n.t("DirectX 10 and 11 on Metal")
        case "dxvk-macos": return L10n.t("DirectX 9 to 11 on Vulkan")
        case "dxvk": return L10n.t("DirectX 9 on Vulkan, with KosmicKrisp")
        case "moltenvk": return L10n.t("Vulkan on Metal")
        case "kosmickrisp": return L10n.t("Vulkan on Metal, for DirectX 9 games")
        case "winetricks": return L10n.t("Installs what games need from Windows")
        case "cabextract": return L10n.t("Unpacks Windows installers")
        default:
            switch component.kind {
            case .engine: return L10n.t("Runs Windows games on the Mac")
            case .graphics: return L10n.t("Graphics")
            case .tool: return L10n.t("Tool")
            }
        }
    }

    /// The first start once more, in the main window: the welcome, the library check, the reveal.
    private func showReveal() {
        model.closeSettings { model.showFirstStartAgain() }
    }

    private func showTour() {
        model.closeSettings { model.showTour() }
    }

    private func showLicences() {
        let files = ["LICENSE", "LICENSE-umu-protonfixes", "LICENSE-areweanticheatyet", "LICENSE-filedetectionrulesets",
                     "Apple-GPTK-License.rtf"]
            .compactMap { Bundle.main.url(forResource: $0, withExtension: nil) }
        if files.isEmpty {
            NSWorkspace.shared.open(URL(string: "https://github.com/LordHayne/Nightforge")!)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(files)
        }
    }
}
