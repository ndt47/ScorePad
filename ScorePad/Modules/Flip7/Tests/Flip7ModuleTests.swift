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

    func testPlayerInAFlip7GameCannotBeDeleted() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let ann = PersonProfile(name: "Ann")
        context.insert(ann)
        context.insert(Flip7Game(players: [PlayerRef(profile: ann), .preview("Ben")]))
        try context.save()

        let service = PlayerProfileService(context: context, modules: ScorePadApp.modules)
        XCTAssertThrowsError(try service.delete([ann])) { error in
            XCTAssertEqual(error as? PlayerProfileError, .playerInUse(name: "Ann", games: 1))
        }
    }

    func testModuleIsRegistered() {
        XCTAssertTrue(ScorePadApp.modules.contains { $0.id == "flip7" })
    }
}
