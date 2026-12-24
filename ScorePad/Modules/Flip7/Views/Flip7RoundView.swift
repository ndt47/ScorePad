import OSLog
import SwiftData
import SwiftUI

/// The round sheet: every player's row on one page, in seat order, filled in as players stay or
/// bust. Every tap is written straight into the game, so closing the sheet mid-round — or leaving
/// the app — loses nothing; that is why there is no Cancel.
///
/// Opened to play, the sheet keeps playing: when a round ends it starts the next one (the deal
/// passes left), until someone wins or the sheet is closed. Opened on an earlier round from the
/// ledger, it only edits that round.
struct Flip7RoundView: View {
    @EnvironmentObject var game: Flip7Game
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var roundID: UUID
    /// Whether this sheet follows play into the next round.
    private let followsPlay: Bool
    @State private var advance: Advance?
    @State private var confirmingDelete = false

    /// The change that ended a round, kept for a few seconds so a mis-tapped Stay can be undone.
    struct Advance: Equatable {
        let finishedRoundID: UUID
        let finishedNumber: Int
        let player: Int
        let lineBefore: Flip7Line
        let nextRoundID: UUID?
    }

    init(roundID: UUID, followsPlay: Bool = false) {
        _roundID = State(initialValue: roundID)
        self.followsPlay = followsPlay
    }

    private static let log = Logger(subsystem: "com.nathan47.ScorePad", category: "Flip7")

    private var round: Flip7Round? {
        game.rounds.first { $0.id == roundID }
    }

    private var roundIndex: Int {
        game.rounds.firstIndex { $0.id == roundID } ?? 0
    }

    private var dealer: Int {
        game.dealerIndex(forRound: roundIndex)
    }

    private var leaders: Set<Int> {
        let totals = game.players.indices.map { game.total(for: $0, throughRound: roundIndex) }
        guard let best = totals.max(), best > 0 else { return [] }
        return Set(game.players.indices.filter { totals[$0] == best })
    }

    private let columns = [GridItem(.adaptive(minimum: 340), spacing: 10, alignment: .top)]

    private func name(_ player: Int) -> String {
        game.players.indices.contains(player) ? game.players[player].cachedName : "Player \(player + 1)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let round {
                    VStack(alignment: .leading, spacing: 10) {
                        status
                        LazyVGrid(columns: columns, spacing: 8) {
                            // Seat order, every round: rows never move, so players are easy to find.
                            ForEach(game.players.indices, id: \.self) { player in
                                row(player, in: round)
                                    // A fresh row per round (one id per row), so a half-typed score
                                    // never carries over.
                                    .id("\(round.id)-\(player)")
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                } else {
                    Text("This round was deleted.")
                        .foregroundStyle(.secondary)
                        .padding()
                }
            }
            .background(Color.secondary.opacity(0.08))
            // Banners sit in a bar at the bottom, never above the rows: a banner coming or going
            // must not move the keys under a finger.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let round, hasBanner(round) {
                    VStack(spacing: 6) {
                        banners(round)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                    .background(.bar)
                }
            }
            .navigationTitle("Round \(roundIndex + 1)")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(round?.isComplete == true || game.isFinished ? "Done" : "Close") { dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Menu {
                        Button("Delete Round \(roundIndex + 1)", systemImage: "trash", role: .destructive) {
                            confirmingDelete = true
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                    .disabled(round == nil)
                }
            }
            .confirmationDialog("Delete Round \(roundIndex + 1)?", isPresented: $confirmingDelete,
                                titleVisibility: .visible) {
                Button("Delete Round", role: .destructive) { deleteRound() }
            } message: {
                Text("Its scores are removed, and the deal moves back one seat for the rounds after it.")
            }
            .task(id: advance) {
                // The Undo offer lasts a few seconds, then the banner goes.
                guard advance != nil else { return }
                try? await Task.sleep(for: .seconds(6))
                if !Task.isCancelled { withAnimation { advance = nil } }
            }
        }
#if os(macOS)
        .frame(minWidth: 420, minHeight: 600)
#endif
    }

    // MARK: - Rows

    private func row(_ player: Int, in round: Flip7Round) -> some View {
        Flip7PlayerPad(
            player: player,
            name: name(player),
            isDealer: player == dealer,
            line: round.line(player),
            mode: round.entryMode(for: player),
            roundScore: game.score(for: player, in: round),
            total: game.total(for: player, throughRound: roundIndex),
            isLeader: leaders.contains(player)
        ) { change in
            apply(player: player, change)
        }
    }

    private func apply(player: Int, _ change: (inout Flip7Line) -> Void) {
        guard let before = round else { return }
        let finishedNumber = roundIndex + 1
        game.update(round: roundID, player: player, change)
        if followsPlay, !before.isComplete, round?.isComplete == true, roundID == game.rounds.last?.id {
            // That change ended the round: score it and deal the next, unless someone has won.
            let finished = roundID
            let next = game.isFinished ? nil : game.startRound()?.id
            withAnimation {
                advance = Advance(finishedRoundID: finished, finishedNumber: finishedNumber, player: player,
                                  lineBefore: before.line(player), nextRoundID: next)
                if let next { roundID = next }
            }
        } else if let advance, roundID == advance.nextRoundID, round?.isUntouched == false {
            // Play has moved on in the new round: the undo offer is over.
            self.advance = nil
        }
        save()
    }

    private func undoAdvance() {
        guard let advance else { return }
        if let next = advance.nextRoundID, game.rounds.first(where: { $0.id == next })?.isUntouched == true {
            game.deleteRound(id: next)
        }
        let restored = advance.lineBefore
        game.update(round: advance.finishedRoundID, player: advance.player) { $0 = restored }
        withAnimation {
            roundID = advance.finishedRoundID
            self.advance = nil
        }
        save()
    }

    private func deleteRound() {
        guard let round else { return }
        let index = roundIndex
        game.deleteRound(id: round.id)
        save()
        advance = nil
        if game.rounds.isEmpty {
            dismiss()
        } else {
            // Stay on the round now in this position, or the one before it.
            roundID = game.rounds[min(index, game.rounds.count - 1)].id
        }
    }

    /// Save each tap now rather than at the next autosave, so a crash or a force-quit mid-round
    /// can't drop the last cards.
    private func save() {
        do {
            try modelContext.save()
        } catch {
            Self.log.error("Saving a Flip 7 round failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Status and banners

    private var status: some View {
        HStack(spacing: 6) {
            DealerBadge()
            Text("\(name(dealer)) deals · \(name((dealer + 1) % max(game.players.count, 1))) flips first")
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer()
            Text("to \(game.targetScore.formatted(.number.grouping(.never)))")
                .monospacedDigit()
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    private func hasBanner(_ round: Flip7Round) -> Bool {
        advance != nil || game.winnerIndex != nil
            || (game.isTiedAtTarget && roundID == game.rounds.last?.id)
            || (round.flipSevenIndex != nil && !round.isComplete)
    }

    @ViewBuilder
    private func banners(_ round: Flip7Round) -> some View {
        let showsUndo = advance.map { $0.nextRoundID == roundID || $0.nextRoundID == nil } ?? false
        if let winner = game.winnerIndex {
            HStack {
                Label("\(name(winner)) wins with \(game.cumulativeScore(for: winner))!", systemImage: "trophy.fill")
                Spacer()
                if showsUndo { Button("Undo") { undoAdvance() } }
            }
            .bannerStyle(.orange)
        } else if showsUndo, let advance {
            HStack {
                Label("Round \(advance.finishedNumber) scored. \(name(dealer)) deals.",
                      systemImage: "checkmark.circle.fill")
                Spacer()
                Button("Undo") { undoAdvance() }
            }
            .bannerStyle(.green)
        }
        if game.isTiedAtTarget, let leader = game.leaders.first, roundID == game.rounds.last?.id {
            Label("Tied at \(game.cumulativeScore(for: leader)). Play on!", systemImage: "equal.circle.fill")
                .bannerStyle(.blue)
        }
        if let winner = round.flipSevenIndex, !round.isComplete {
            Label("\(name(winner)) flipped 7! Enter what the others hold, then tap Done.",
                  systemImage: "7.square.fill")
                .bannerStyle(Flip7Style.flipSevenColor)
        }
    }
}

private extension View {
    func bannerStyle(_ color: Color) -> some View {
        font(.subheadline.weight(.semibold))
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.18)))
    }
}

#Preview {
    let game = Flip7Game.mock
    return Flip7RoundView(roundID: game.rounds.last!.id, followsPlay: true)
        .environmentObject(game)
}

#Preview("Flip 7 waiting for the others") {
    let game = Flip7Game.mock
    let open = game.rounds.last!
    game.update(round: open.id, player: 1) { line in
        line.reopen()
        [0, 1, 2, 3, 4].forEach { _ = line.add(.number($0)) }
    }
    game.update(round: open.id, player: 0) { $0.reopen() }
    return Flip7RoundView(roundID: open.id, followsPlay: true)
        .environmentObject(game)
}
