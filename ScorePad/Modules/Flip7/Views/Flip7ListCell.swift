import SwiftUI

struct Flip7ListCell: View {
    @State var game: Flip7Game
    @Environment(\.selected) var selected

    init(game: Flip7Game) {
        self.game = game
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(game.players.map(\.cachedName).joined(separator: ", "))
                .fontWeight(.light)
                .font(.subheadline)
                .lineLimit(1)
                .allowsTightening(true)

            // Up to 4 players shown; the rest collapse to "+N more"
            VStack(alignment: .leading, spacing: 3) {
                ForEach(game.players.indices.prefix(4), id: \.self) { i in
                    HStack(spacing: 6) {
                        PlayerMarker(color: Flip7Style.playerColor(for: i), isWinner: game.isWinner(i))
                        Text(game.players[i].cachedName)
                            .font(.caption).fontWeight(.medium)
                            .lineLimit(1)
                        Spacer()
                        Text(game.cumulativeScore(for: i).formatted(.number.grouping(.never)))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundColor(selected ? .white : .secondary)
                    }
                }
                if game.players.count > 4 {
                    Text("+\(game.players.count - 4) more")
                        .font(.caption2)
                        .foregroundColor(selected ? .white : .secondary)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                if let open = game.openRound, let number = game.roundNumber(of: open.id) {
                    Text("Round \(number) in progress").bold()
                } else {
                    Text("Last played").bold()
                    Text(game.lastModified.formatted(date: .abbreviated, time: .shortened))
                }
            }
            .font(.caption)
            .foregroundColor(selected ? .white : .gray)
        }
    }
}

#Preview {
    let finished = Flip7Game.mock
    finished.targetScore = 75
    finished.rounds.removeLast()  // Bob's 76 ends it
    return VStack(spacing: 0) {
        Flip7ListCell(game: .mock)
            .padding()
        Divider()
        Flip7ListCell(game: finished)
            .padding()
        Divider()
        Flip7ListCell(game: finished)
            .selected(true)
            .padding()
            .background(Color.accentColor)
    }
}
