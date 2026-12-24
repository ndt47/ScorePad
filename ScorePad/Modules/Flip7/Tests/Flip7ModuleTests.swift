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

    func testRoundsSurviveSaveAndReload() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("flip7-\(UUID()).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let config = ModelConfiguration(url: url, cloudKitDatabase: .none)
        let mock = Flip7Game.mock
        mock.zeroBonus = true
        let expected = mock.rounds
        do {
            let container = try ModelContainer(for: Flip7Game.self, configurations: config)
            container.mainContext.insert(mock)
            let open = mock.openRound!
            mock.update(round: open.id, player: 1) { _ = $0.add(.double) }
            try container.mainContext.save()
        }
        let container = try ModelContainer(for: Flip7Game.self, configurations: config)
        let fetched = try ModelContext(container).fetch(FetchDescriptor<Flip7Game>())
        XCTAssertEqual(fetched.count, 1)
        let game = try XCTUnwrap(fetched.first)
        XCTAssertTrue(game.zeroBonus)
        XCTAssertEqual(game.rounds.count, expected.count)
        XCTAssertEqual(Array(game.rounds.dropLast()), Array(expected.dropLast()))
        XCTAssertEqual(game.rounds.last?.lines[1].cards, [.number(5), .number(11), .double])
        XCTAssertEqual(game.rounds.last?.lines[2].bustNumber, 8)
    }

    func testModuleIsRegistered() {
        XCTAssertTrue(ScorePadApp.modules.contains { $0.id == "flip7" })
    }
}
