import SwiftData
import SwiftUI

/// The game screen: a ledger with a column per player and a row per round, newest first.
/// The round being played sits at the top in grey until it completes.
struct Flip7GameView: View {
    let game: Flip7Game?
    @Environment(\.modelContext) private var modelContext
    @State private var presentedRound: PresentedRound?

    struct PresentedRound: Identifiable {
        let id: UUID
        /// Play on into the next round when this one ends.
        let followsPlay: Bool
    }

    var body: some View {
        if let game {
            Flip7Ledger { round in
                presentedRound = PresentedRound(id: round.id, followsPlay: round.id == game.openRound?.id)
            }
                .environmentObject(game)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            if let round = game.startRound() {
                                presentedRound = PresentedRound(id: round.id, followsPlay: true)
                            }
                        } label: {
                            // Spelled out: an icon alone doesn't say a round is waiting.
                            if let open = game.openRound, let number = game.roundNumber(of: open.id) {
                                Text("Continue Round \(number)")
                            } else {
                                Label("Play Round \(game.rounds.count + 1)", systemImage: "play.fill")
                                    .labelStyle(.titleAndIcon)
                            }
                        }
                        .disabled(game.isFinished)
                    }
                }
                .sheet(item: $presentedRound, onDismiss: {
                    // A round dealt automatically and then left unplayed isn't kept.
                    if game.discardUntouchedOpenRound() {
                        try? modelContext.save()
                    }
                }) { presented in
                    Flip7RoundView(roundID: presented.id, followsPlay: presented.followsPlay)
                        .environmentObject(game)
                }
                .navigationTitle("Flip 7 · to \(game.targetScore.formatted(.number.grouping(.never)))")
#if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
#endif
        } else {
            Text("Select a game")
                .font(.largeTitle)
        }
    }
}

struct Flip7Ledger: View {
    @EnvironmentObject var game: Flip7Game
    @Environment(\.modelContext) private var modelContext
    var onSelectRound: (Flip7Round) -> Void
    @State private var roundToDelete: Flip7Round?

    private let labelWidth: CGFloat = 64
    private let columnWidth: CGFloat = 84

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                Section {
                    banners
                    if game.rounds.isEmpty {
                        Text("No rounds yet. Tap Play Round 1 to deal the first one.")
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                    ForEach(Array(game.rounds.enumerated().reversed()), id: \.element.id) { n, round in
                        Button {
                            onSelectRound(round)
                        } label: {
                            roundRow(round, number: n + 1)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Delete Round \(n + 1)", systemImage: "trash", role: .destructive) {
                                roundToDelete = round
                            }
                        }
                        Divider()
                    }
                } header: {
                    VStack(spacing: 0) {
                        header
                        Divider()
                    }
                    .background(.background)
                }
            }
        }
        .defaultScrollAnchor(.topLeading)
        .scrollBounceBehavior(.basedOnSize)
        .confirmationDialog(deleteTitle, isPresented: deleteShown, titleVisibility: .visible) {
            Button("Delete Round", role: .destructive) {
                if let round = roundToDelete {
                    game.deleteRound(id: round.id)
                    try? modelContext.save()
                }
            }
        } message: {
            Text("Its scores are removed, and the deal moves back one seat for the rounds after it.")
        }
    }

    private var deleteShown: Binding<Bool> {
        Binding(get: { roundToDelete != nil }, set: { if !$0 { roundToDelete = nil } })
    }

    private var deleteTitle: String {
        "Delete Round \(roundToDelete.flatMap { game.roundNumber(of: $0.id) } ?? 0)?"
    }

    // MARK: - Banners

    @ViewBuilder
    private var banners: some View {
        if let winner = game.winnerIndex {
            banner("\(game.players[winner].cachedName) wins with \(game.cumulativeScore(for: winner)).",
                   systemImage: "trophy.fill", color: .orange)
        } else if game.isTiedAtTarget, let leader = game.leaders.first {
            banner("Tied at \(game.cumulativeScore(for: leader)). Play another round.",
                   systemImage: "equal.circle.fill", color: .blue)
        }
        ForEach(game.incompleteEarlierRounds, id: \.self) { number in
            banner("Round \(number) isn't finished, so it doesn't count yet.",
                   systemImage: "exclamationmark.triangle.fill", color: .yellow)
        }
    }

    private func banner(_ text: String, systemImage: String, color: Color) -> some View {
        Label(text, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.15)))
            .padding(.horizontal)
            .padding(.vertical, 4)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 3) {
                Rectangle().fill(Color.primary).frame(height: 4)
                Text("Round")
                    .font(.subheadline.bold())
            }
            .frame(width: labelWidth)

            ForEach(game.players.indices, id: \.self) { i in
                Divider()
                headerColumn(i)
            }
        }
        .padding(.vertical, 8)
    }

    private func headerColumn(_ i: Int) -> some View {
        let color = Flip7Style.playerColor(for: i)
        let score = game.cumulativeScore(for: i)
        let isDealer = i == game.currentDealerIndex && !game.isFinished
        return VStack(spacing: 3) {
            Rectangle().fill(color).frame(height: 4)
            Text(game.players[i].cachedName)
                .font(.subheadline.bold())
                .lineLimit(1)
                .padding(.horizontal, 6)
            // Reserve the badge's space in every column so all columns stay the same height.
            ZStack {
                DealerBadge()
                    .opacity(isDealer ? 1 : 0)
                    .accessibilityHidden(!isDealer)
                if game.isWinner(i) {
                    WinnerBadge()
                }
            }
            Text(score.formatted(.number.grouping(.never)))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            UnoProgressBar(fraction: Double(score) / Double(max(game.targetScore, 1)),
                           color: color, showsTarget: false)
                .frame(height: 4)
                .padding(.horizontal, 8)
        }
        .frame(width: columnWidth)
    }

    // MARK: - Rows

    private func roundRow(_ round: Flip7Round, number: Int) -> some View {
        let inProgress = !round.isComplete
        return HStack(spacing: 0) {
            VStack(spacing: 2) {
                Text("\(number)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                if inProgress {
                    Text("playing")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(width: labelWidth)

            ForEach(game.players.indices, id: \.self) { i in
                Divider()
                cell(round.line(i), score: game.score(for: i, in: round), inProgress: inProgress)
                    .frame(width: columnWidth)
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func cell(_ line: Flip7Line, score points: Int, inProgress: Bool) -> some View {
        switch line.state {
        case .bust:
            Text("Bust")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.red)
        case .flipSeven:
            HStack(spacing: 4) {
                score(points, inProgress: inProgress)
                Text("7")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Flip7Style.flipSevenColor))
                    .accessibilityLabel("Flip 7")
            }
        case .stayed, .flipping:
            score(points, inProgress: inProgress)
        }
    }

    private func score(_ points: Int, inProgress: Bool) -> some View {
        Text(points.formatted(.number.grouping(.never)))
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(inProgress ? .tertiary : .primary)
    }
}

#Preview("In progress") {
    NavigationStack {
        Flip7GameView(game: .mock)
    }
}

#Preview("Finished") {
    let game = Flip7Game.mock
    game.targetScore = 75
    game.rounds.removeLast()
    return NavigationStack {
        Flip7GameView(game: game)
    }
}
