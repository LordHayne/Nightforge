import SwiftUI

/// The top bar's power button, right beside the clock: sleep, restart and quit are behind it (`PowerSheet`). It took the place
/// of the "Launchers 4/4" pill; the stores are in Settings › Stores.
struct PowerButton: View {
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        Button { model.openPowerMenu() } label: {
            Image(systemName: "power")
                .font(size: 14, weight: .semibold, scales: false)
                .foregroundStyle(Theme.ink)
                .frame(width: 38, height: 38)
        }
        .buttonStyle(GlassButtonStyle(glass: .regular, shape: Circle(), fadesWhenDisabled: false))
        .padFocus("top.power", cornerRadius: 19, activate: { model.openPowerMenu(byPad: true) })
        .help(L10n.t("Power (M)"))
        .accessibilityLabel(L10n.t("Power"))
    }
}

/// The sheet in the middle of the window, like every question: the lines first, then in the same sheet the question whether
/// it's meant (a second sheet would have to wait until the first has gone).
struct PowerSheet: View {
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        if let entry = model.pendingPower {
            GlassQuestion(entry.question, message: entry.consequence(steamLoading: model.steamLoadsOn), id: "power") {
                // The safe answer has the highlight, as in every question.
                Button(L10n.t("Cancel")) { model.closePowerMenu() }
                    .buttonStyle(GlassTextButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .padFocus("power.cancel", cornerRadius: 21, preferred: true, activate: { model.closePowerMenu() })
                Button(entry.answer) { model.confirmPower() }
                    .buttonStyle(GlassTextButtonStyle(prominent: true))
                    .padFocus("power.confirm", cornerRadius: 21, activate: { model.confirmPower() })
            }
        } else {
            GlassDialog(L10n.t("Power"), id: "power", width: 460) {
                let rows = model.powerRows
                VStack(spacing: 6) {
                    ForEach(rows) { row in
                        PowerRow(title: row.entry.title, symbol: row.entry.symbol, tint: row.entry == .sleepMac ? Theme.sodium : Theme.ink,
                                 note: row.available ? nil : L10n.t("A download is running and keeps the Mac awake."),
                                 available: row.available, id: row.entry.focusID, preferred: row.entry == PowerMenu.start(rows)) {
                            model.askPower(row.entry)
                        }
                    }
                    // Console mode, two presses away with the pad: on with a controller in hand, off whenever it's on.
                    if model.consoleMode || model.controllerConnected {
                        PowerRow(title: model.consoleMode ? L10n.t("Leave Console Mode") : L10n.t("Console Mode"),
                                 symbol: model.consoleMode ? "arrow.down.right.and.arrow.up.left" : "gamecontroller",
                                 id: "power.consoleMode") {
                            model.closePowerMenu()
                            model.setConsoleMode(!model.consoleMode, by: "the power menu")
                        }
                    }
                }
            }
        }
    }
}

/// One line: its symbol, what it does, and while it can't be chosen the reason under it.
private struct PowerRow: View {
    let title: String
    let symbol: String
    var tint = Theme.ink
    var note: String?
    var available = true
    let id: String
    var preferred = false
    let act: () -> Void

    var body: some View {
        Button(action: act) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(size: 18, weight: .semibold, scales: false)
                    .foregroundStyle(available ? tint : Theme.muted)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(size: 16, weight: .semibold)
                        .foregroundStyle(available ? Theme.ink : Theme.muted)
                    if let note {
                        Text(note)
                            .font(size: 12.5, weight: .medium)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PowerRowStyle())
        .disabled(!available)
        .padFocus(id, enabled: available, cornerRadius: 16, preferred: preferred, activate: act)
    }
}

/// The well a dialog's rows sit in, a little lighter under the pointer and while pressed.
private struct PowerRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Lit(label: configuration.label, pressed: configuration.isPressed) }

    private struct Lit<Label: View>: View {
        let label: Label
        let pressed: Bool
        @Environment(\.isEnabled) private var enabled
        @State private var hovering = false

        var body: some View {
            label
                .background(.white.opacity(!enabled ? 0 : pressed ? 0.14 : hovering ? 0.08 : 0),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .glassWell()
                .onHover { hovering = $0 }
        }
    }
}

extension PowerMenu.Entry {
    var title: String {
        switch self {
        case .sleepMac: return L10n.t("Put the Mac to sleep")
        case .restartNightforge: return L10n.t("Restart Nightforge")
        case .quitNightforge: return L10n.t("Quit Nightforge")
        }
    }

    var symbol: String {
        switch self {
        case .sleepMac: return "moon"
        case .restartNightforge: return "arrow.clockwise"
        case .quitNightforge: return "rectangle.portrait.and.arrow.right"
        }
    }

    var question: String {
        switch self {
        case .sleepMac: return L10n.t("Put the Mac to sleep?")
        case .restartNightforge: return L10n.t("Restart Nightforge?")
        case .quitNightforge: return L10n.t("Quit Nightforge?")
        }
    }

    /// `steamLoading`: Steam finishes a download after Nightforge has quit (Engine.steamShutdownScript); a restart doesn't wait.
    func consequence(steamLoading: Bool) -> String {
        switch self {
        case .sleepMac: return L10n.t("It wakes with a key, the lid or the trackpad.")
        case .restartNightforge: return L10n.t("Steam shuts down as usual, then Nightforge opens again.")
        case .quitNightforge:
            return steamLoading ? L10n.t("Steam finishes its download first, then shuts down.") : L10n.t("Steam shuts down as usual.")
        }
    }

    var answer: String {
        switch self {
        case .sleepMac: return L10n.t("Sleep")
        case .restartNightforge: return L10n.t("Restart")
        case .quitNightforge: return L10n.t("Quit")
        }
    }

    var focusID: String {
        switch self {
        case .sleepMac: return "power.sleep"
        case .restartNightforge: return "power.restart"
        case .quitNightforge: return "power.quit"
        }
    }
}
