import SwiftUI
import SwiftData

extension Flip7Game: GameSession {
    typealias CellView = Flip7ListCell
    typealias NewSessionView = NewFlip7Game

    static var fetchDescriptor: FetchDescriptor<Flip7Game> {
        FetchDescriptor(sortBy: [SortDescriptor(\Flip7Game.dateCreated, order: .reverse)])
    }
    static var openSectionTitle: String   { "In Progress" }
    static var closedSectionTitle: String { "Completed Games" }
    static var navigationTitle: String    { "Flip 7" }
    static var newButtonTitle: String     { "New Game" }

    var sessionID: String { id.uuidString }
}

extension Flip7ListCell: GameSessionCellView {
    init(session: Flip7Game) {
        self.init(game: session)
    }
}

extension NewFlip7Game: NewGameSessionView {
    init(onSave: @escaping (String) -> Void, rematchOf: Flip7Game?) {
        self.init(rematchOf: rematchOf, onSave: { onSave($0.uuidString) })
    }
}
