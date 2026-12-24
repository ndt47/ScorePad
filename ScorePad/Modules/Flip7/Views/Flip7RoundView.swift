import SwiftUI

/// The round sheet: every player's cards on one page, each with their own pad, filled in as
/// players stay or bust. Every tap is written straight into the game, so closing the sheet
/// mid-round — or leaving the app — loses nothing; that is why there is no Cancel.
struct Flip7RoundView: View {
    @EnvironmentObject var game: Flip7Game
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var sizeClass

    let roundID: UUID

    private var round: Flip7Round? {
        game.rounds.first { $0.id == roundID }
    }

    private var roundIndex: Int {
        game.rounds.firstIndex { $0.id == roundID } ?? 0
    }

    private var dealer: Int {
        game.dealerIndex(forRound: roundIndex)
    }

    /// Seat order starting left of the dealer: the order players flip in.
    private var playOrder: [Int] {
        let n = game.players.count
        return (0..<n).map { (dealer + 1 + $0) % n }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
              count: sizeClass == .regular ? 2 : 1)
    }

    private func name(_ player: Int) -> String {
        game.players.indices.contains(player) ? game.players[player].cachedName : "Player \(player + 1)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let round {
                    VStack(alignment: .leading, spacing: 12) {
                        status(round)
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(playOrder, id: \.self) { player in
                                Flip7PlayerPad(
                                    player: player,
                                    name: name(player),
                                    line: round.line(player),
                                    mode: round.entryMode(for: player)
                                ) { change in
                                    game.update(round: roundID, player: player, change)
                                    // Save each tap now rather than at the next autosave, so a
                                    // crash or a force-quit mid-round can't drop the last cards.
                                    try? modelContext.save()
                                }
                            }
                        }
                    }
                    .padding()
                } else {
                    Text("This round was deleted.")
                        .foregroundStyle(.secondary)
                        .padding()
                }
            }
            .background(Color.secondary.opacity(0.08))
            .navigationTitle("Round \(roundIndex + 1)")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(round?.isComplete == true ? "Done" : "Close") { dismiss() }
                }
            }
        }
#if os(macOS)
        .frame(minWidth: 520, minHeight: 600)
#endif
    }

    @ViewBuilder
    private func status(_ round: Flip7Round) -> some View {
        HStack(spacing: 6) {
            DealerBadge()
            Text("\(name(dealer)) deals")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(round.isComplete ? "Round over" : "\(round.lines.filter { $0.state == .flipping }.count) still flipping")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        if let winner = round.flipSevenIndex {
            Label("\(name(winner)) flipped 7. Round over.", systemImage: "7.square.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Flip7Style.flipSevenColor)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Flip7Style.flipSevenColor.opacity(0.12)))
        }
    }
}

#Preview {
    let game = Flip7Game.mock
    return Flip7RoundView(roundID: game.rounds.last!.id)
        .environmentObject(game)
}
