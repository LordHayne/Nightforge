import AppKit
import SwiftUI

/// "How should it start?": the sheet before a Steam game with several launch options Nightforge can start (SteamLaunchChoice).
/// Asked before anything of the start, not on the curtain itself: the curtain is a panel that never takes a click or a key
/// (GameBackdrop.CurtainPanel), and the pad reaches a sheet over Nightforge's window as every other question. With Play the
/// curtain comes at once, as without the question.
struct LaunchOptionQuestion: Identifiable {
    let id = UUID()
    let game: Game
    let steam: SteamLaunchChoice.Steam
    let choices: [SteamLaunchChoice.Choice]
    /// The choices' names as the sheet shows them, in their order.
    let labels: [String]
    /// The start had answered the question about D3DMetal already.
    let d3dMetalChecked: Bool
}

extension LibraryModel {
    /// A Steam game whose launch options Nightforge can start more than one of, nothing steering its start and no choice on
    /// file: the sheet comes before anything of the start, and the start follows its answer. True when the start waits –
    /// also while its options are read, which takes a moment once per change of Steam's appinfo.vdf.
    func askLaunchOptionBeforeStart(_ game: Game, d3dMetalChecked: Bool) -> Bool {
        guard game.provider == .steam, game.platform == .mac || game.bottle.isBuiltIn else { return false }
        guard launchOptionQuestion == nil else { return true }  // the sheet is up: its answer starts the game
        let steam: SteamLaunchChoice.Steam = game.platform == .mac ? .mac : .windows
        let appID = game.appID, root = steam == .mac ? MacSteam.root : game.steamRoot
        Task {
            let entries = await Task.detached(priority: .userInitiated) {
                steam == .mac ? SteamCatalog.macLaunchEntries(appID: appID, steamRoot: root)
                    : SteamCatalog.launchEntries(appID: appID, steamRoot: root)
            }.value
            let profile = steam == .windows ? await ProfileStore.shared.profile(for: game.gameID) : nil
            let steered = SteamLaunchChoice.steered(entries, program: GameOptionsStore.load(game.gameID).program,
                                                    profileExecutable: profile?.executable, profileArguments: profile?.arguments ?? [])
            let choices = SteamLaunchChoice.choices(entries)
            let remembered = SteamLaunchChoice.remembered(appID: appID, steam: steam)
            guard SteamLaunchChoice.asks(choices, steered: steered, remembered: remembered), self.launchOptionQuestion == nil else {
                if remembered != nil, steered, !choices.isEmpty {
                    GameLog.note("\(game.name): the launch option on file isn't used, Nightforge picks the program for this start")
                }
                return self.launch(game, d3dMetalChecked: d3dMetalChecked, launchOptionChecked: true)
            }
            let offered = SteamLaunchChoice.offered(entries).count
            GameLog.note("\(game.name): asked how it should start, \(choices.count) of \(offered) launch options"
                         + (choices.count < offered ? " (the others have no way without Steam's question)" : ""))
            let german = AppLanguage.current.resolved == .german
            self.launchOptionQuestion = LaunchOptionQuestion(
                game: game, steam: steam, choices: choices,
                labels: choices.map { SteamLaunchChoice.label($0.entry, game: game.name, german: german) },
                d3dMetalChecked: d3dMetalChecked)
        }
        return true
    }

    /// A choice in the sheet: kept for this game, and the start goes on.
    func playLaunchOption(_ index: Int) {
        guard let question = launchOptionQuestion, question.choices.indices.contains(index) else { return }
        launchOptionQuestion = nil
        let choice = question.choices[index]
        SteamLaunchChoice.remember(choice, label: question.labels[index], appID: question.game.appID, steam: question.steam)
        GameLog.note("\(question.game.name) starts with Steam's launch option “\(question.labels[index])” from now on")
        launch(question.game, d3dMetalChecked: question.d3dMetalChecked, launchOptionChecked: true)
    }

    /// Back, B or Esc: no start, nothing kept.
    func cancelLaunchOption() {
        launchOptionQuestion = nil
    }

    /// The choice on file for `game`, for its page; nil without one.
    func launchOption(of game: Game) -> SteamLaunchChoice.Remembered? {
        guard game.provider == .steam else { return nil }
        return SteamLaunchChoice.remembered(appID: game.appID, steam: game.platform == .mac ? .mac : .windows)
    }

    /// "Change …" on the game's page: the next start asks again.
    func forgetLaunchOption(of game: Game) {
        SteamLaunchChoice.forget(appID: game.appID, steam: game.platform == .mac ? .mac : .windows)
        objectWillChange.send()
        Toasts.shared.show(L10n.t("Nightforge asks at the next start."))
    }
}

/// The sheet: the choices as rows, the pad's cross moves between them, A plays the one it stands on, B goes back.
struct LaunchOptionSheet: View {
    let question: LaunchOptionQuestion
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        GlassDialog(L10n.t("How should it start?"), id: "launchOption", width: 520, close: { model.cancelLaunchOption() }) {
            Text(question.game.name)
                .font(size: 14)
                .foregroundStyle(Theme.ink.opacity(0.85))
            VStack(spacing: 10) {
                ForEach(Array(question.labels.enumerated()), id: \.offset) { index, label in
                    Button { model.playLaunchOption(index) } label: {
                        Text(label)
                            .font(size: 15, weight: .medium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 13)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(index == 0 ? .defaultAction : nil)
                    .padFocus("launchOption.\(index)", cornerRadius: 16, preferred: index == 0,
                              activate: { model.playLaunchOption(index) })
                }
            }
            Text(L10n.t("The choice stays for this game until you change it on its page."))
                .font(size: 12)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 22) {
                Spacer()
                Hint(model.controllerConnected ? .pad(model.padSymbols.back) : .key("esc"), text: L10n.t("Back"))
                Hint(model.controllerConnected ? .pad(model.padSymbols.confirm) : .key("↵"), text: L10n.t("Play"))
            }
        }
    }
}
