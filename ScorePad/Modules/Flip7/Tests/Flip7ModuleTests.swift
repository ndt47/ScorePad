import XCTest
import SwiftData
@testable import ScorePad

@MainActor
final class Flip7ModuleTests: XCTestCase {

    func testUpdatePlayerRefsRenames() throws {
        let container = try ModelContainer(for: Flip7Game.self, PersonProfile.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let game = Flip7Game(players: [.preview("Alice"), .preview("Bob")])
        context.insert(game)

        try Flip7Module().updatePlayerRefs(in: context) { refs in
            refs[0].cachedName = "Alicia"
        }

        XCTAssertEqual(game.players.map(\.cachedName), ["Alicia", "Bob"])
    }

    func testModuleIsRegistered() {
        XCTAssertTrue(ScorePadApp.modules.contains { $0.id == "flip7" })
    }
}
