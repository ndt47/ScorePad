import SwiftUI
import SwiftData

struct Flip7Module: GameModule {
    let id = "flip7"
    var name: String { "Flip 7" }
    var systemImage: String { "7.square.fill" }
    var subtitle: String { "Press your luck to 200" }
    var modelTypes: [any PersistentModel.Type] { [Flip7Game.self] }

    @MainActor
    func updatePlayerRefs(in context: ModelContext, _ body: (inout [PlayerRef]) -> Void) throws {
        for game in try context.fetch(FetchDescriptor<Flip7Game>()) {
            var refs = game.players
            body(&refs)
            precondition(refs.count == game.players.count, "updatePlayerRefs must not add or remove players")
            if refs != game.players { game.players = refs }
        }
    }

    func sessionListView(selectedSessionID: Binding<String?>) -> GameSessionList<Flip7Game> {
        GameSessionList<Flip7Game>(selectedSessionID: selectedSessionID)
    }

    func detailView(selectedSessionID: String?) -> Flip7DetailView {
        Flip7DetailView(selectedSessionID: selectedSessionID)
    }
}
