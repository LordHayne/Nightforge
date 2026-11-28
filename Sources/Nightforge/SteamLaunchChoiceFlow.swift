import AppKit
import SwiftUI

/// A Steam game's launch option, chosen on its page (SteamLaunchChoice; Thomas' decision of 23.11.2026, 19:37): no question
/// before a start. Without a choice Steam's first option starts, as it always did; with one, the next start takes it without
/// Steam's question. The page's line opens the choices as a sheet: the pad's cross moves between them, A chooses, B goes back.
struct LaunchOptionChoices: Equatable {
    let steam: SteamLaunchChoice.Steam
    let choices: [SteamLaunchChoice.Choice]
    /// The choices' names as the sheet and the page show them, in their order.
    let labels: [String]

    /// The one the next start takes: the choice on file while it's still offered, else Steam's first.
    func current(_ remembered: SteamLaunchChoice.Remembered?) -> Int {
        SteamLaunchChoice.pick(choices, remembered: remembered).flatMap { picked in choices.firstIndex(of: picked) } ?? 0
    }
}

/// The sheet's state: the game and its choices.
struct LaunchOptionQuestion: Identifiable {
    let id = UUID()
    let game: Game
    let options: LaunchOptionChoices
}

extension LibraryModel {
    /// The choices for `game`'s page; nil when there's nothing to choose: not a Steam game Nightforge starts, fewer than two
    /// options with a way Steam doesn't ask on, or Nightforge steers the start itself (SteamLaunchChoice.steered). Reads
    /// Steam's appinfo.vdf off the main thread (cached once per change of the file).
    func launchOptionChoices(for game: Game) async -> LaunchOptionChoices? {
        guard game.provider == .steam, game.isInstalled, game.platform == .mac || game.bottle.isBuiltIn else { return nil }
        let steam: SteamLaunchChoice.Steam = game.platform == .mac ? .mac : .windows
        let appID = game.appID, root = steam == .mac ? MacSteam.root : game.steamRoot
        let entries = await Task.detached(priority: .userInitiated) {
            steam == .mac ? SteamCatalog.macLaunchEntries(appID: appID, steamRoot: root)
                : SteamCatalog.launchEntries(appID: appID, steamRoot: root)
        }.value
        let profile = steam == .windows ? await ProfileStore.shared.profile(for: game.gameID) : nil
        guard !SteamLaunchChoice.steered(entries, program: GameOptionsStore.load(game.gameID).program,
                                         profileExecutable: profile?.executable, profileArguments: profile?.arguments ?? [])
        else { return nil }
        let choices = SteamLaunchChoice.choices(entries)
        guard choices.count > 1 else { return nil }
        let german = AppLanguage.current.resolved == .german
        return LaunchOptionChoices(steam: steam, choices: choices,
                                   labels: choices.map { SteamLaunchChoice.label($0.entry, game: game.name, german: german) })
    }

    /// The choice on file for `game`; nil without one.
    func launchOption(of game: Game, steam: SteamLaunchChoice.Steam) -> SteamLaunchChoice.Remembered? {
        SteamLaunchChoice.remembered(appID: game.appID, steam: steam)
    }

    /// "Change …" on the page: the sheet with the choices.
    func openLaunchOptions(_ game: Game, _ options: LaunchOptionChoices) {
        launchOptionQuestion = LaunchOptionQuestion(game: game, options: options)
    }

    /// A choice in the sheet: kept for this game and this Steam. Steam's first is kept as no choice at all – the start
    /// goes as it always did.
    func chooseLaunchOption(_ index: Int) {
        guard let question = launchOptionQuestion, question.options.choices.indices.contains(index) else { return }
        launchOptionQuestion = nil
        let options = question.options, game = question.game
        if SteamLaunchChoice.keepsChoice(options.choices[index]) {
            SteamLaunchChoice.remember(options.choices[index], label: options.labels[index], appID: game.appID, steam: options.steam)
        } else {
            SteamLaunchChoice.forget(appID: game.appID, steam: options.steam)
        }
        GameLog.note("\(game.name) starts with Steam's launch option “\(options.labels[index])” from now on")
        objectWillChange.send()
    }

    /// Back, B or Esc: nothing changes.
    func cancelLaunchOptions() {
        launchOptionQuestion = nil
    }
}

/// The sheet: the choices as rows, the one the next start takes first in the pad's highlight.
struct LaunchOptionSheet: View {
    let question: LaunchOptionQuestion
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        let current = question.options.current(model.launchOption(of: question.game, steam: question.options.steam))
        GlassDialog(L10n.t("How should it start?"), id: "launchOption", width: 520, close: { model.cancelLaunchOptions() }) {
            Text(question.game.name)
                .font(size: 14)
                .foregroundStyle(Theme.ink.opacity(0.85))
            VStack(spacing: 10) {
                ForEach(Array(question.options.labels.enumerated()), id: \.offset) { index, label in
                    Button { model.chooseLaunchOption(index) } label: {
                        HStack(spacing: 10) {
                            Text(label)
                                .font(size: 15, weight: .medium)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if index == current {
                                Image(systemName: "checkmark")
                                    .font(size: 13, weight: .semibold)
                                    .foregroundStyle(Theme.sodium)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(index == current ? .defaultAction : nil)
                    .padFocus("launchOption.\(index)", cornerRadius: 16, preferred: index == current,
                              activate: { model.chooseLaunchOption(index) })
                }
            }
            Text(L10n.t("The next start takes it. It stays for this game until you change it here."))
                .font(size: 12)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 22) {
                Spacer()
                Hint(model.controllerConnected ? .pad(model.padSymbols.back) : .key("esc"), text: L10n.t("Back"))
                Hint(model.controllerConnected ? .pad(model.padSymbols.confirm) : .key("↵"), text: L10n.t("Choose"))
            }
        }
    }
}

/// On a Steam game's page: the launch option the next start takes, and the way to choose another. Only where there is a
/// choice: the page reads them (LibraryModel.launchOptionChoices) and shows the row only with them – a row that would read
/// them itself stays empty until then, and SwiftUI runs no task on an empty Group (28.11.2026).
struct LaunchOptionRow: View {
    let game: Game
    let options: LaunchOptionChoices
    @EnvironmentObject private var model: LibraryModel

    /// When the page reads them again: another game, installed now, or the page instead of Home.
    static func reading(_ game: Game, compact: Bool) -> String { "\(game.id)|\(game.isInstalled)|\(compact)" }

    var body: some View {
        let current = options.current(model.launchOption(of: game, steam: options.steam))
        HStack(spacing: 12) {
            Text(L10n.t("Launch option"))
                .font(size: 13, weight: .medium)
                .foregroundStyle(Theme.muted)
            Text(options.labels[current])
                .font(size: 13, weight: .semibold)
                .lineLimit(1)
            Button(L10n.t("Change …")) { model.openLaunchOptions(game, options) }
                .buttonStyle(GlassTextButtonStyle(small: true))
                .padFocus("detail.launchOption", activate: { model.openLaunchOptions(game, options) })
        }
    }
}
