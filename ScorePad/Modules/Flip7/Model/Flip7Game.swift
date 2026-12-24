import Foundation
import SwiftData

/// A game of Flip 7: rounds of press-your-luck card flipping, played to a target (200).
/// The last round is the open one while anyone is still flipping; only completed rounds count.
@Model
final class Flip7Game: ObservableObject, Identifiable {
    var id: UUID = UUID()
    var dateCreated: Date = Date.now
    var lastModified: Date = Date.now
    var players: [PlayerRef] = []
    var targetScore: Int = 200
    var startingDealerIndex: Int = 0
    /// National Parks deck: holding the 0 makes each bonus card worth one more.
    var zeroBonus: Bool = false
    var rounds: [Flip7Round] = []

    init(players: [PlayerRef],
         targetScore: Int = Flip7Game.defaultTargetScore,
         startingDealerIndex: Int = 0,
         zeroBonus: Bool = false) {
        self.id = UUID()
        self.dateCreated = .now
        self.lastModified = .now
        self.players = players
        self.targetScore = targetScore
        self.startingDealerIndex = startingDealerIndex
        self.zeroBonus = zeroBonus
        self.rounds = []
    }

    static let defaultTargetScore = 200

    // MARK: - Rounds

    /// The round being played: the last one, while it isn't complete.
    var openRound: Flip7Round? {
        guard let last = rounds.last, !last.isComplete else { return nil }
        return last
    }

    /// Round numbers (1-based) of rounds before the last that an edit has left incomplete.
    var incompleteEarlierRounds: [Int] {
        rounds.dropLast().indices.filter { !rounds[$0].isComplete }.map { $0 + 1 }
    }

    var completedRounds: [Flip7Round] {
        rounds.filter(\.isComplete)
    }

    func roundNumber(of id: UUID) -> Int? {
        rounds.firstIndex { $0.id == id }.map { $0 + 1 }
    }

    // MARK: - Dealer

    func dealerIndex(forRound index: Int) -> Int {
        guard !players.isEmpty else { return 0 }
        return (startingDealerIndex + index) % players.count
    }

    /// The dealer of the open round, or of the next round when none is open.
    var currentDealerIndex: Int {
        dealerIndex(forRound: openRound == nil ? rounds.count : rounds.count - 1)
    }

    // MARK: - Scores

    func score(for player: Int, in round: Flip7Round) -> Int {
        round.score(for: player, zeroBonus: zeroBonus)
    }

    /// Completed rounds only: a round still being played never counts.
    func cumulativeScore(for player: Int) -> Int {
        completedRounds.reduce(0) { $0 + score(for: player, in: $1) }
    }

    /// The running total shown beside a round: completed rounds before it, plus the round itself
    /// as it stands (counted even while it is still being played).
    func total(for player: Int, throughRound index: Int) -> Int {
        guard rounds.indices.contains(index) else { return cumulativeScore(for: player) }
        let before = rounds[..<index].filter(\.isComplete).reduce(0) { $0 + score(for: player, in: $1) }
        return before + score(for: player, in: rounds[index])
    }

    /// The players on the highest total.
    var leaders: [Int] {
        let totals = players.indices.map { cumulativeScore(for: $0) }
        guard let best = totals.max() else { return [] }
        return players.indices.filter { totals[$0] == best }
    }

    private var everyRoundComplete: Bool {
        rounds.allSatisfy(\.isComplete)
    }

    private var targetReached: Bool {
        players.indices.contains { cumulativeScore(for: $0) >= targetScore }
    }

    /// Someone has reached the target but the lead is tied: everyone plays another round.
    var isTiedAtTarget: Bool {
        everyRoundComplete && targetReached && leaders.count > 1
    }

    /// Over once every round is complete, someone has reached the target, and one player leads.
    var isFinished: Bool {
        everyRoundComplete && targetReached && leaders.count == 1
    }

    var winnerIndex: Int? {
        isFinished ? leaders.first : nil
    }

    func isWinner(_ player: Int) -> Bool {
        winnerIndex == player
    }

    // MARK: - Mutations

    /// The open round if there is one; otherwise a new empty round, unless the game is over.
    @discardableResult
    func startRound() -> Flip7Round? {
        if let openRound { return openRound }
        guard !isFinished else { return nil }
        let round = Flip7Round(playerCount: players.count)
        rounds.append(round)
        lastModified = .now
        return round
    }

    func update(round id: UUID, player: Int, _ change: (inout Flip7Line) -> Void) {
        guard let index = rounds.firstIndex(where: { $0.id == id }) else { return }
        var round = rounds[index]
        round.apply(player: player, change)
        guard round != rounds[index] else { return }
        rounds[index] = round
        lastModified = .now
    }

    /// Removes the open round if nothing has been entered in it, e.g. one started automatically
    /// when the last round ended and then left unplayed. Returns whether it removed one.
    @discardableResult
    func discardUntouchedOpenRound() -> Bool {
        guard let open = openRound, open.isUntouched else { return false }
        deleteRound(id: open.id)
        return true
    }

    func deleteRound(id: UUID) {
        rounds.removeAll { $0.id == id }
        lastModified = .now
    }
}

extension Flip7Game: Hashable {
    static func == (lhs: Flip7Game, rhs: Flip7Game) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { id.hash(into: &hasher) }
}

extension Flip7Game {
    /// Four players, three rounds played and round 4 under way, as in the design mockup.
    static var mock: Flip7Game {
        let game = Flip7Game(players: [.preview("Alice"), .preview("Bob"), .preview("Cara"), .preview("Dan")],
                             startingDealerIndex: 3)
        func line(_ cards: [Flip7Card], _ state: Flip7LineState = .stayed, bust: Int? = nil) -> Flip7Line {
            Flip7Line(cards: cards, bustNumber: bust, state: state)
        }
        func typed(_ total: Int) -> Flip7Line {
            var l = Flip7Line()
            l.setTyped(total, flipSeven: false)
            return l
        }
        let n: (Int...) -> [Flip7Card] = { $0.map { .number($0) } }
        let rounds: [[Flip7Line]] = [
            [line(n(4, 11, 6) + [.plus(6)]), line(n(9, 12), .bust, bust: 9), typed(23), line(n(10, 8, 5))],
            [line(n(12, 3)), line(n(0, 1, 2, 3, 5, 7, 12), .flipSeven), line(n(11, 6, 4) + [.double]),
             line(n(7, 9))],
            [typed(18), line(n(10, 2, 9) + [.plus(10)]), line(n(6), .bust, bust: 6), line(n(12, 11, 1))],
            [line(n(3, 7, 9, 12) + [.double, .plus(4)]), line(n(5, 11), .flipping),
             line(n(8, 2), .bust, bust: 8), typed(41)],
        ]
        game.rounds = rounds.map { lines in
            var round = Flip7Round(playerCount: lines.count)
            round.lines = lines
            return round
        }
        return game
    }
}
