import AppKit
import SwiftUI

struct GameOptionsSheet: View {
    let game: Game
    /// What Nightforge knows about the game: which layers fit it and which way "Automatic" takes.
    let insight: GameInsight?
    let report: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.textScale) private var textScale
    @State private var options: GameOptions
    /// What was stored when the sheet opened: what's changed by hand since overrides what self-healing learned (`settle`).
    /// There's no way back to it: each choice is stored as it's made, and every way out keeps it – on 24.12.2026 60 FPS
    /// picked with the pad were gone after ○, and the game started with 30.
    @State private var before: GameOptions
    /// Known fixes for the game, so "Automatic" shows what it will really do.
    @State private var profile: GameProfile?
    /// The expert options are open – from the start when they're what counts (Custom).
    @State private var expertOpen: Bool
    /// How tall the options are: they scroll only when the window leaves less room.
    @State private var contentHeight: CGFloat = 0
    @ObservedObject private var padFocus = PadFocus.shared
    /// The program the store starts (Steam's launch option, its one without anti-cheat when there is
    /// one; Epic's, GOG's), and the game's programs beside it. Looked up off the main thread once the
    /// options are open: Steam's comes from appinfo.vdf, megabytes with a big library (release review C4).
    @State private var storeProgram: URL?
    @State private var programs: [String] = []
    /// A game with an anti-cheat: no way to tinker with its graphics here (menu rebuild, choice 4).
    @State private var antiCheat = false

    init(game: Game, insight: GameInsight?, report: @escaping () -> Void) {
        self.game = game
        self.insight = insight
        self.report = report
        let stored = GameOptionsStore.load(game.gameID)
        _options = State(initialValue: stored)
        _before = State(initialValue: stored)
        _expertOpen = State(initialValue: stored.preset == .custom || stored.preset == .compatible)
        Hardware.refresh()  // so "Automatic (…)" shows what a start now would do
    }

    /// The program a game's store starts, inside its folder.
    nonisolated private static func storeProgram(of game: Game) -> URL? {
        guard game.bottle.isBuiltIn, game.isInstalled else { return nil }
        let relative: String?
        switch game.provider {
        case .epic: relative = EpicStore.executable(of: game.gameID.id)
        case .gog: relative = GOGStore.executable(of: game.gameID.id, in: game.installDir)
        case .steam: relative = SteamProgram.storeProgram(SteamCatalog.launchEntries(appID: game.appID, steamRoot: game.steamRoot))
        case .battlenet: relative = nil
        }
        return relative.map { game.installDir.appendingPathComponent($0.replacingOccurrences(of: "\\", with: "/")) }
    }

    var body: some View {
        GlassDialog(game.name, id: "options", width: 520, spacing: 20) {
            // The line about the row in focus sits close under the options and into the sheet's edge: it's empty while nothing
            // has something to say, and with no buttons under it that was a band of bare glass.
            VStack(alignment: .leading, spacing: 6) {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 22) {
                            profileLine
                            if game.switchable { versionChoice }
                            if game.bottle.isBuiltIn { presets }
                            if !antiCheat { advancedSection }
                        }
                        // Room for the pad's highlight, which reaches a little past each control.
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(contentHeight, maxScrollHeight))
                    .padding(.horizontal, -8)
                    .onChange(of: padFocus.focused) { _, id in
                        // The pad's highlight stays in view, so what's further down comes up as it moves on.
                        guard let id, let section = Self.sections.first(where: { id.hasPrefix($0) }) else { return }
                        withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(section, anchor: .center) }
                    }
                    .onChange(of: expertOpen) { _, open in
                        guard open else { return }
                        withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo("options.expert", anchor: .top) }
                    }
                }

                RowHintFoot()
                    .padding(.bottom, -16)
            }
        }
        // Return leaves it as Esc, ○ and the × do: there's nothing to confirm.
        .background {
            Button("") { dismiss() }
                .keyboardShortcut(.defaultAction)
                .focusable(false)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .onChange(of: options) { _, new in GameOptionsStore.save(new, for: game.gameID) }
        .onDisappear(perform: settle)
        .task {
            let game = self.game
            let found = await Task.detached(priority: .userInitiated) { () -> (URL?, [String]) in
                let store = Self.storeProgram(of: game)
                return (store, store.map { GameAnalysis.programs(near: $0, in: game.installDir) } ?? [])
            }.value
            // The learned limit is kept per energy mode, and before the first start since Nightforge opened nobody has asked
            // macOS for it: the row would show normal play's. Before what's set below, which draws it again.
            if game.bottle.isBuiltIn {
                let mode = await Engine.offMain { Hardware.readEnergyMode() }
                Hardware.setHighPower(mode == 2)
            }
            storeProgram = found.0
            programs = found.1
            if game.bottle.isBuiltIn || game.switchable { profile = await ProfileStore.shared.profile(for: game.gameID) }
            if game.bottle.isBuiltIn {
                let block = game.antiCheatBlock, dir = game.installDir, found = profile
                antiCheat = await Task.detached(priority: .userInitiated) {
                    ShaderCaches.hasAntiCheat(profile: found, block: block, installDir: dir)
                }.value
            }
        }
    }

    /// The parts that scroll into view with the pad, by the start of their controls' ids.
    private static let sections = ["options.reset", "options.version", "options.preset", "options.hud", "options.expert",
                                   "options.graphics", "options.frameLimit", "options.upscaling", "options.d3dmetal4", "options.hdr", "options.program",
                                   "options.args"]
}

// MARK: - Parts

private extension GameOptionsSheet {
    /// Where the game's fixes come from, and the way back to them once something is changed.
    @ViewBuilder var profileLine: some View {
        let origin = ProfileOrigin(profile)
        if origin != nil || options != GameOptions() {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    if let origin {
                        Label(origin.text, systemImage: origin.symbol)
                            .font(size: 13.5, weight: .medium)
                            .help(origin.note ?? origin.text)
                    }
                    if options != GameOptions() {
                        Text(L10n.t("Your own settings."))
                            .font(size: 12.5)
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer(minLength: 0)
                if options != GameOptions() {
                    Button(origin == nil ? L10n.t("Back to Automatic") : L10n.t("Back to the Profile")) { options = GameOptions() }
                        .buttonStyle(GlassTextButtonStyle(small: true))
                        .fixedSize()
                        .padFocus("options.reset", cornerRadius: 15, activate: { options = GameOptions() })
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .glassWell()
            .id("options.reset")
        }
    }

    var versionChoice: some View {
        VStack(alignment: .leading, spacing: 8) {
            title(L10n.t("Version"))
            Segmented(options: [(GameVersion.automatic, automaticLabel(automaticVersion == .mac ? "Mac" : "Windows"), nil),
                                (.mac, "Mac", nil), (.windows, "Windows", nil)],
                      selection: options.version, name: L10n.t("Version"), id: "options.version", explains: Self.versionHint) { options.version = $0 }
        }
        .id("options.version")
    }

    /// The one graphics choice: two stellungen side by side; none is lit while the advanced options say otherwise.
    var presets: some View {
        // Room for the highlight, which lay on the title and on the card beside it.
        VStack(alignment: .leading, spacing: 14) {
            title(MenuNames.grafikWahl)
            Grid(horizontalSpacing: 18, verticalSpacing: 18) {
                GridRow {
                    ForEach(GraphicsPreset.choices) { presetCard($0) }
                }
            }
            if options.preset == .custom {
                Label(GraphicsPreset.custom.help, systemImage: "slider.horizontal.3")
                    .font(size: 12.5, weight: .medium)
                    .foregroundStyle(Theme.ink.opacity(0.85))
            }
        }
        .id("options.preset")
    }

    func presetCard(_ preset: GraphicsPreset) -> some View {
        let on = options.preset == preset
        return Button { options.choose(preset) } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(preset.label)
                        .font(size: 13.5, weight: .semibold)
                    if preset == .automatic {
                        Text(L10n.t("recommended"))
                            .font(size: 11, weight: .semibold)
                            .foregroundStyle(Theme.muted.or(Theme.night.opacity(0.6), when: on))
                    }
                }
            }
            .foregroundStyle(on ? Theme.night : Theme.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
        }
        .buttonStyle(PresetCardStyle(on: on))
        .accessibilityAddTraits(on ? .isSelected : [])
        .padFocus("options.preset.\(preset.rawValue)", cornerRadius: 16, preferred: on, activate: { options.choose(preset) })
        .rowHint("options.preset.\(preset.rawValue)", preset.help)
    }

    /// The single switches the presets stand for, folded away: changing one makes it "Custom".
    var advancedSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Button(action: toggleExpert) {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(size: 11, weight: .bold)
                        .rotationEffect(.degrees(expertOpen ? 90 : 0))
                    Text(MenuNames.erweitert)
                        .font(size: 14, weight: .medium)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.ink.opacity(0.9))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expertOpen ? L10n.t("Expanded") : L10n.t("Collapsed"))
            .padFocus("options.expert", cornerRadius: 8, activate: toggleExpert)
            .id("options.expert")

            if expertOpen {
                VStack(alignment: .leading, spacing: 18) {
                    if game.bottle.isBuiltIn {
                        VStack(alignment: .leading, spacing: 8) {
                            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                                GridRow { ForEach(GraphicsPreset.advancedChoices) { presetCard($0) } }
                            }
                        }
                        expertOptions
                    }
                    if !game.bottle.isBuiltIn && game.platform == .windows {
                        Toggle(isOn: $options.metalHUD) {
                            title(L10n.t("Performance HUD in game"))
                        }
                        .toggleStyle(GlassSwitchStyle())
                        .padFocus("options.hud", toggle: $options.metalHUD)
                        .rowHint("options.hud", L10n.t("Shows frames per second, frame times and GPU load over the game."))
                        .id("options.hud")
                    }
                    // A few programs side by side (Control's DirectX 11 and 12); more is a folder of tools.
                    if (2...4).contains(programs.count) { programChoice }
                    launchOptions
                    if game.bottle.isBuiltIn {
                        Button(L10n.t("Report Problem …"), action: reportProblem)
                            .buttonStyle(GlassTextButtonStyle())
                            .help(L10n.t("Opens a problem report on GitHub, filled in with the game and its settings. GitHub gets that as the page opens; it's public only once you submit it. The error lines from the last start go on your clipboard, to paste if you want."))
                            .padFocus("options.report", cornerRadius: 21, activate: reportProblem)
                            .rowHint("options.report", L10n.t("GitHub gets the report as the page opens; public only once you submit it. The last start's error lines go on your clipboard."))
                    }
                }
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder var expertOptions: some View {
        let shown = expert
        // Nothing to choose, nothing to read.
        if !layers.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                title(L10n.t("Graphics layer"))
                Segmented(options: layers.map { ($0, $0 == .automatic ? automaticLabel(automaticWay.shortLabel) : $0.shortLabel, nil) },
                          selection: shown.graphics, name: L10n.t("Graphics layer"), id: "options.graphics", explains: { Self.graphicsHint($0, analysis: insight?.analysis) }) { layer in change { $0.graphics = layer } }
            }
            .id("options.graphics")
        }

        VStack(alignment: .leading, spacing: 8) {
            title(L10n.t("Frame limit"))
            Segmented(options: [(Int?.none, automaticLabel(automaticLimit.fpsLabel), nil)]
                        + GameOptions.frameLimits.map { (Int?.some($0), $0 == 0 ? L10n.t("Off") : "\($0)", nil) },
                      selection: shown.frameLimit, name: L10n.t("Frame limit"), id: "options.frameLimit") { limit in change { $0.frameLimit = limit } }
        }
        .rowHint("options.frameLimit", frameLimitHint)
        .id("options.frameLimit")

        // WineD3D draws through OpenGL, which MetalFX can't reach: nothing to choose there.
        if canChooseUpscaling {
            VStack(alignment: .leading, spacing: 8) {
                title(L10n.t("MetalFX upscaling"))
                Segmented(options: [(Choice.automatic, automaticLabel(GameOptions().effectiveUpscaling(profile: profile) ? L10n.t("On") : L10n.t("Off")), nil),
                                    (.on, L10n.t("On"), nil), (.off, L10n.t("Off"), nil)],
                          selection: shown.upscaling, name: L10n.t("MetalFX upscaling"), id: "options.upscaling") { choice in change { $0.upscaling = choice } }
                }
            .rowHint("options.upscaling", L10n.t("Sharpens the picture."))
            .id("options.upscaling")
        }

        // Only where the player imported a D3DMetal 4 and the game can draw with D3DMetal; not part of any preset either.
        if let beside = d3dMetal4Beside {
            VStack(alignment: .leading, spacing: 8) {
                title(L10n.t("D3DMetal 4"))
                Segmented(options: [(Choice.automatic, automaticLabel(profile?.d3dmetal4 == true ? L10n.t("Allowed") : L10n.t("Off")), nil),
                                    (.on, L10n.t("Allow"), nil), (.off, L10n.t("Off"), nil)],
                          selection: options.d3dMetal4, name: L10n.t("D3DMetal 4"), id: "options.d3dmetal4") { choice in options.d3dMetal4 = choice }
                }
            .rowHint("options.d3dmetal4", L10n.t("Apple's D3DMetal %@ instead of %@ for this game. Steam starts again when you switch between a game with it and one without.",
                               D3DMetalSupply.displayVersion(beside), D3DMetalSupply.finishedVersion))
            .id("options.d3dmetal4")
        }

        // Not part of any preset: it doesn't make them "Custom". Only where the game's way can show it.
        if canUseHDR {
            Toggle(isOn: $options.hdr) {
                title("HDR")
            }
            .toggleStyle(GlassSwitchStyle())
            .padFocus("options.hdr", toggle: $options.hdr)
            .rowHint("options.hdr", L10n.t("For games that draw through Vulkan, on the XDR display. Off by default: under Wine HDR mostly looks washed out."))
            .id("options.hdr")
        }
    }

    /// Which of the game's programs starts it (GameProgram): Automatic, or one picked by hand.
    var programChoice: some View {
        VStack(alignment: .leading, spacing: 8) {
            title(L10n.t("Program"))
            Segmented(options: [("", L10n.t("Automatic"), nil)]
                        + programs.map { ($0, (($0 as NSString).lastPathComponent as NSString).deletingPathExtension, nil) },
                      selection: options.program, name: L10n.t("Program"), id: "options.program") { program in options.program = program }
        }
        .rowHint("options.program", L10n.t("Which of the game's programs starts. Automatic: %@.", automaticProgram))
        .id("options.program")
    }

    /// The program "Automatic" starts with the layer the game draws with.
    var automaticProgram: String {
        guard let storeProgram else { return "" }
        return GameProgram.resolve(store: storeProgram, installDir: game.installDir, layer: drawsWith, chosen: "",
                                   profile: profile?.executable).lastPathComponent
    }

    var launchOptions: some View {
        VStack(alignment: .leading, spacing: 8) {
            title(L10n.t("Launch Options"))
            GlassTextField(name: L10n.t("Launch Options"), prompt: L10n.t("e.g. -dx11 -skipintro"), text: $options.extraArgs, id: "options.args", monospaced: true)
        }
        .rowHint("options.args", L10n.t("Passed straight to the game at launch."))
        .id("options.args")
    }
}

// MARK: - What it means

private extension GameOptionsSheet {
    func title(_ text: String) -> some View {
        Text(text).font(size: 14, weight: .medium)
    }

    func toggleExpert() {
        withAnimation(.easeOut(duration: 0.2)) { expertOpen.toggle() }
    }

    func reportProblem() {
        report()
        dismiss()
    }

    /// The sheet is gone, whichever way: picking a layer or version by hand overrides what self-healing learned.
    func settle() {
        let forget = options.overrides(before)
        if forget.layer { LaunchHealth.reset(game.gameID) }
        if forget.version { MacHealth.reset(game.appID) }
    }

    /// The expert options as the preset sets them – what they show, and where "Custom" starts from.
    var expert: GameOptions {
        var shown = options.resolved(refreshRate: refreshRate, profile: profile)
        // "Most compatible" turned "Custom" keeps the layer it draws with, rather than Automatic's.
        if options.preset == .compatible, choosableLayers.contains(way(for: .compatible).graphics) {
            shown.graphics = way(for: .compatible).graphics
        }
        return shown
    }

    /// One expert option changed: from now on the expert options count, unless all are automatic again.
    func change(_ edit: (inout GameOptions) -> Void) {
        var next = expert
        edit(&next)
        next.preset = next.graphics == .automatic && next.frameLimit == nil && next.upscaling == .automatic ? .automatic : .custom
        options = next
    }

    var refreshRate: Int { GameDisplay.screen?.maximumFramesPerSecond ?? 60 }

    /// Leaves room for the title, the line about the row in focus and the sheet's edges in the main window.
    var maxScrollHeight: CGFloat { max(220, DialogRoom.height - 140 - RowHintFoot.height * textScale) }

    /// What the next start uses for "Automatic", including what Nightforge learned (FramePacing).
    var automaticLimit: Int {
        let automatic = Self.asStarted(expert, way: insight?.attempts.isEmpty == false ? automaticWay : nil)
        return FramePacing.automaticLimit(game: game.gameID, options: automatic, profile: profile, refreshRate: refreshRate).limit
    }

    /// What the limit is for, and on Automatic why it's lower than usual here.
    var frameLimitHint: String {
        let automatic = Self.asStarted(expert, way: insight?.attempts.isEmpty == false ? automaticWay : nil)
        guard expert.frameLimit == nil,
              let kept = FramePacing.heldBelow(game: game.gameID, options: automatic, profile: profile, refreshRate: refreshRate)
        else { return L10n.t("Keeps the frames even.") }
        return L10n.t("The game doesn't hold %@ on this Mac. At %@ it runs evenly.", kept.even.fpsLabel, kept.held.fpsLabel)
    }

    func automaticLabel(_ value: String) -> String { L10n.t("Automatic (%@)", value) }

    /// The version "Automatic" would play (VersionChoice), from what the entry knows about both.
    var automaticVersion: Platform {
        let facts = VersionChoice.Facts(
            macNative: true, mac64: game.mac64, windows: game.windowsBuild,
            macInstalled: game.platform == .mac && game.isInstalled,
            windowsInstalled: game.platform == .windows ? game.isInstalled : game.windowsLeftover != nil)
        return VersionChoice.decide(facts, choice: .automatic, preferWindows: profile?.preferWindows == true,
                                    macFailed: MacHealth.failed(game.appID)).0
    }

    /// The layers that fit what the game draws with; none for Vulkan, OpenGL and DirectX 12.
    /// DirectX 11 can take D3DMetal too, once it's set up.
    var choosableLayers: [GraphicsLayer] {
        if let analysis = insight?.analysis, !analysis.usesD3D11, !analysis.apis.isEmpty {
            return analysis.usesD3D9 ? [.automatic, .dxvk, .wined3d] : []
        }
        return Engine.d3dMetalReady ? [.automatic, .dxmt, .dxvk, .d3dmetal] : [.automatic, .dxmt, .dxvk]
    }

    /// The choosable layers, plus one picked before that no longer fits (D3DMetal, say).
    var layers: [GraphicsLayer] {
        var list = choosableLayers
        let picked = expert.graphics
        if !list.isEmpty, !list.contains(picked) { list.append(picked) }
        return list
    }

    /// The way a preset's list takes right now (LaunchHealth).
    func way(for preset: GraphicsPreset) -> LaunchAttempt {
        let attempts = LaunchHealth.ladder(insight?.attempts ?? [], preset: preset, profile: profile, hint: insight?.hint)
        guard !attempts.isEmpty else { return LaunchAttempt(graphics: Engine.defaultGraphics) }
        return attempts[LaunchHealth.current(game.gameID, attempts).index]
    }

    /// The way "Automatic" takes in the graphics layer row: in "Most compatible"'s order there.
    var automaticWay: LaunchAttempt { way(for: options.preset) }

    var drawsWith: GraphicsLayer { expert.graphics == .automatic ? automaticWay.graphics : expert.graphics }

    /// The imported D3DMetal 4 this game may be allowed, where it can draw with D3DMetal (D3DMetalVersions).
    var d3dMetal4Beside: String? {
        guard game.bottle.isBuiltIn, game.platform == .windows, Engine.d3dMetalReady,
              drawsWith == .d3dmetal || choosableLayers.contains(.d3dmetal) || insight?.analysis.apis.contains(.d3d12) == true
        else { return nil }
        return D3DMetalVersions.imported4()
    }

    var canChooseUpscaling: Bool { drawsWith.upscales && !layers.isEmpty }

    var canUseHDR: Bool { !(drawsWith == .dxmt && insight?.analysis.apis.contains(.vulkan) != true) }
}

// MARK: - Hints

extension GameOptionsSheet {
    static func versionHint(_ version: GameVersion) -> String {
        switch version {
        case .automatic: return L10n.t("Takes the Mac version when it runs on current Macs.")
        case .mac: return L10n.t("Steam's Mac version, without any Windows translation. Its graphics settings are in the game itself.")
        case .windows: return L10n.t("The Windows version, through Wine.")
        }
    }

    /// What each way to the Mac's graphics is good for, one at a time.
    static func graphicsHint(_ layer: GraphicsLayer, analysis: GameAnalysis?) -> String {
        switch layer {
        case .automatic:
            guard let analysis, !analysis.apis.isEmpty else { return L10n.t("Switches by itself if a game doesn't start.") }
            return L10n.t("This game uses %@. Automatic switches by itself if a game doesn't start.", analysis.summary)
        case .dxmt: return L10n.t("Translates DirectX 10/11 straight to Metal. Usually faster.")
        case .dxvk:
            return analysis?.usesD3D9 == true && analysis?.usesD3D11 != true ? L10n.t("Goes through Vulkan. Usually faster.")
                : L10n.t("Takes a detour through Vulkan and works with more games.")
        case .wined3d: return L10n.t("Runs some older games that DXVK can't.")
        case .d3dmetal: return L10n.t("Apple's own way, also for DirectX 12.")
        }
    }
}

/// A preset's card: ink while it's the one chosen, a pane of glass that lightens under the pointer otherwise.
private struct PresetCardStyle: ButtonStyle {
    let on: Bool

    func makeBody(configuration: Configuration) -> some View {
        PresetCard(label: configuration.label, on: on, pressed: configuration.isPressed)
    }

    private struct PresetCard<Label: View>: View {
        let label: Label
        let on: Bool
        let pressed: Bool
        @State private var hovering = false
        @Environment(\.reduceMotion) private var reduceMotion

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
            label
                .background {
                    shape.fill(on ? Theme.ink : .white.opacity(hovering ? 0.13 : 0.06))
                        .shadow(color: .black.opacity(on ? 0.3 : 0), radius: 6, y: 3)  // the card's, not its words'
                }
                .overlay(shape.strokeBorder(.white.opacity(on ? 0 : 0.09)))
                .contentShape(shape)
                .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
                .onHover { hovering = $0 }
                .animation(.easeOut(duration: 0.15), value: hovering)
                .animation(.easeOut(duration: 0.15), value: on)
        }
    }
}

extension GameOptionsSheet {
    /// The options a start on Automatic hands to FramePacing: with the layer of its way in them, under which the learned
    /// limit is kept. Asked with "Automatic" itself, the row said 60 while the game ran at the 30 it had learned (God of
    /// War Ragnarök, 24.12.2026). `way`: nil where the game has no list of ways, and the start says Automatic too.
    static func asStarted(_ options: GameOptions, way: LaunchAttempt?) -> GameOptions {
        var started = options
        started.frameLimit = nil
        if started.graphics == .automatic, let way { started.graphics = way.graphics }
        return started
    }
}

private extension Int {
    var fpsLabel: String { self == 0 ? L10n.t("Off") : "\(self) FPS" }
}
