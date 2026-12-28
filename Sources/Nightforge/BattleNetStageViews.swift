import AppKit
import SwiftUI

/// The right side of the stage while Blizzard's installer or the client's game page is the player's to use, or while a
/// game downloads: what is open, a way to bring it back, and the progress once there is some.
struct BattleNetStageSlot: View {
    @ObservedObject var stage: BattleNetStage
    @EnvironmentObject private var model: LibraryModel
    @State private var cover: NSImage?

    private var code: String? {
        if case .install(let code, _)? = stage.kind { return code }
        return nil
    }

    var body: some View {
        VStack(spacing: 18) {
            switch stage.phase {
            case .fetching:
                GlassSpinner(size: 22)
            case .installerOpen, .pageOpen:
                Text(L10n.t("%@'s window is open", "Blizzard"))
                    .displayFont(19)
                    .foregroundStyle(Theme.ink)
                Button(L10n.t("Show Window Again")) { model.showBattleNetStageWindow() }
                    .buttonStyle(GlassTextButtonStyle(small: true))
                    .padFocus("battleNetStage.showWindow", cornerRadius: 17, activate: { model.showBattleNetStageWindow() })
            case .downloading(let fraction):
                if let cover {
                    Image(nsImage: cover)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 280)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                if let fraction {
                    GlassProgressBar(value: fraction)
                        .frame(maxWidth: 280)
                    Text(verbatim: Format.percent(Int((fraction * 100).rounded())))
                        .font(size: 13, weight: .medium)
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                } else {
                    GlassSpinner(size: 22)
                }
            case .signIn:
                EmptyView()
            }
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.night.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            if stage.phase != .fetching {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.ink.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
            }
        }
        .task(id: code) {
            guard let code else { return }
            cover = await BattleNetCovers.shared.cover(code: code)
        }
    }
}

/// A frame around Blizzard's window where it stands on the stage (BattleNetWindow.stageRect): the player sees which
/// window is the stage's to use. It lies under the window, so only its edge shows. The stage's words move beside it
/// (BattleNetFollowWords) while it's up.
struct BattleNetWindowFrame: View {
    @ObservedObject var stage: BattleNetStage

    var body: some View {
        if let rect = stage.windowFrame {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.sodium, lineWidth: 3)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// "Install Games" under the Battle.net card's button, once the client is signed in (and the switch is on).
struct BattleNetInstallButton: View {
    let state: LauncherState
    @EnvironmentObject private var model: LibraryModel

    private func act() { model.showsBattleNetInstall = true }

    var body: some View {
        if state.provider == .battlenet, state.isSignedIn, BattleNetSetup.isOn {
            Button(L10n.t("Install Games"), action: act)
                .buttonStyle(GlassTextButtonStyle(small: true))
                .padFocus("launcher.battlenet.install", cornerRadius: 17, activate: act)
        }
    }
}

/// The games Battle.net can bring, and Overwatch over Steam: each with a button that starts it.
struct BattleNetInstallSheet: View {
    @EnvironmentObject private var model: LibraryModel

    private func close() { model.showsBattleNetInstall = false }

    var body: some View {
        let offers = model.battleNetOffers
        GlassDialog(L10n.t("Install Games"), id: "battleNetInstall", width: 560, spacing: 18, close: close) {
            if offers.isEmpty {
                Note(L10n.t("Everything on this list is on your Mac already."))
            } else {
                DialogScroll(spacing: 10) {
                    ForEach(offers) { offer in
                        BattleNetOfferRow(offer: offer) { model.installFromBattleNet(offer) }
                    }
                }
            }
            Note(L10n.t("Blizzard does the download in Battle.net. Overwatch has no Mac version: it comes through Steam."))
            Button(L10n.t("Done"), action: close)
                .buttonStyle(GlassTextButtonStyle(prominent: true))
                .keyboardShortcut(.defaultAction)
                .padFocus("battleNetInstall.done", cornerRadius: 21, preferred: offers.isEmpty, activate: close)
        }
    }
}

private struct BattleNetOfferRow: View {
    let offer: BattleNetInstall.Offer
    let act: () -> Void
    @State private var cover: NSImage?

    private var label: String {
        if case .steam = offer.way { return L10n.t("Get from Steam") }
        return L10n.t("Install in Battle.net")
    }

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let cover {
                    Image(nsImage: cover).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Theme.night
                }
            }
            .frame(width: 40, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .accessibilityHidden(true)
            Text(offer.name)
                .font(size: 15, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button(label, action: act)
                .buttonStyle(GlassTextButtonStyle(small: true))
                .accessibilityLabel([label, offer.name].joined(separator: ", "))
                .padFocus("battleNetInstall.\(offer.code)", cornerRadius: 17, activate: act)
        }
        .task { cover = await BattleNetCovers.shared.cover(code: offer.code) }
    }
}
