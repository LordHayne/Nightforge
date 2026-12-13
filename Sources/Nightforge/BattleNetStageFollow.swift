import AppKit
import SwiftUI

/// The stage, once Blizzard's window is up (sign-in, installer, a game's page): macOS puts a window of another app
/// where it likes – mostly in the middle, over the stage's words – and Nightforge can't move it. So the stage
/// follows the window: the frame goes round it (BattleNetWindowFrame) and the title with its one line stand in the
/// free room beside it, with no empty slot left over. Without a window the stage is as it was.
enum BattleNetStageLayout {
    enum Side: Equatable { case left, right, above, below }

    struct Placement: Equatable {
        var side: Side
        /// The room the words get, in the stage's own points (y down).
        var area: CGRect
    }

    /// Room beside a window that a title and a line of text need: width for a side, height above or below.
    nonisolated static let minWidth: CGFloat = 280
    nonisolated static let minHeight: CGFloat = 150

    /// Where the words stand: left or right of `window` where there's width for them (the wider side; the left on a tie,
    /// where the words always were), else above or below it (the taller), else wherever there is most room.
    /// `window`: the framed window on the stage; `reserve`: what the stage keeps free at the bottom (its footer).
    nonisolated static func placement(window: CGRect, stage: CGSize, reserve: CGFloat = 70, margin: CGFloat = 24) -> Placement {
        let height = max(stage.height - reserve, 0)
        let rooms: [(Side, CGRect)] = [
            (.left, CGRect(x: 0, y: 0, width: max(window.minX, 0), height: height)),
            (.right, CGRect(x: min(window.maxX, stage.width), y: 0, width: max(stage.width - window.maxX, 0), height: height)),
            (.above, CGRect(x: 0, y: 0, width: stage.width, height: max(window.minY, 0))),
            (.below, CGRect(x: 0, y: min(window.maxY, height), width: stage.width, height: max(height - window.maxY, 0))),
        ]
        func pick(_ candidates: [(Side, CGRect)], by size: (CGRect) -> CGFloat) -> (Side, CGRect)? {
            candidates.reduce(nil as (Side, CGRect)?) { best, next in
                guard let best else { return next }
                return size(next.1) > size(best.1) ? next : best  // earlier wins a tie
            }
        }
        let sides = rooms.filter { ($0.0 == .left || $0.0 == .right) && $0.1.width >= minWidth + 2 * margin }
        let beyond = rooms.filter { ($0.0 == .above || $0.0 == .below) && $0.1.height >= minHeight + 2 * margin }
        let chosen = pick(sides, by: { $0.width }) ?? pick(beyond, by: { $0.height })
            ?? pick(rooms, by: { $0.width * $0.height }) ?? rooms[0]
        return Placement(side: chosen.0, area: chosen.1.insetBy(dx: margin, dy: margin).standardized)
    }

    /// The words while Blizzard's window is up: the stage's own where it has them, else the sign-in's.
    nonisolated static func words(kind: BattleNetStage.Kind?, phase: BattleNetStage.Phase) -> (title: String, line: String) {
        BattleNetStage.words(kind: kind, phase: phase)
            ?? (SignInWords.title(.battlenet, controller: false, onPhone: false), SignInWords.line(.battlenet))
    }
}

/// Title and line in the room beside Blizzard's window.
struct BattleNetFollowWords: View {
    @ObservedObject var stage: BattleNetStage

    var body: some View {
        GeometryReader { geo in
            if let rect = stage.windowFrame {
                let place = BattleNetStageLayout.placement(window: rect, stage: geo.size)
                let words = BattleNetStageLayout.words(kind: stage.kind, phase: stage.phase)
                VStack(spacing: 12) {
                    Text(words.title)
                        .displayFont(26)
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(words.line)
                        .font(size: 15)
                        .lineSpacing(4)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(width: min(place.area.width, 440))
                .position(x: place.area.midX, y: place.area.midY)
            }
        }
        .allowsHitTesting(false)
    }
}
