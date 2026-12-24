import SwiftUI
import SwiftData

struct Flip7DetailView: GameDetailView {
    var selectedSessionID: String?

    init(selectedSessionID: String?) {
        self.selectedSessionID = selectedSessionID
    }

    @Query(Flip7Game.fetchDescriptor)
    private var games: [Flip7Game]

    private var selectedGame: Flip7Game? {
        guard let id = selectedSessionID.flatMap({ UUID(uuidString: $0) }) else { return nil }
        return games.first { $0.id == id }
    }

    var body: some View {
        Flip7GameView(game: selectedGame)
    }
}
