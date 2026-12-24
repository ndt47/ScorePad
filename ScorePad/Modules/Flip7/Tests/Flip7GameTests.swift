import XCTest
@testable import ScorePad

final class Flip7GameTests: XCTestCase {

    private func game(players: Int = 3, target: Int = 200, dealer: Int = 0) -> Flip7Game {
        Flip7Game(players: (0..<players).map { .preview("P\($0)") },
                  targetScore: target,
                  startingDealerIndex: dealer)
    }

    /// Plays a whole round in which every player stays on a typed total.
    private func play(_ g: Flip7Game, _ totals: [Int]) {
        let round = g.startRound()!
        for (player, total) in totals.enumerated() {
            g.update(round: round.id, player: player) { $0.setTyped(total, flipSeven: false) }
        }
    }

    // MARK: - Totals

    func testTotalsCountCompletedRoundsOnly() {
        let g = game()
        play(g, [10, 20, 30])
        let open = g.startRound()!
        g.update(round: open.id, player: 0) { $0.setTyped(50, flipSeven: false) }
        XCTAssertNotNil(g.openRound)
        XCTAssertEqual(g.cumulativeScore(for: 0), 10)
        XCTAssertEqual(g.cumulativeScore(for: 2), 30)
        XCTAssertEqual(g.completedRounds.count, 1)
    }

    func testRunningTotalIncludesTheRoundShown() {
        let g = game()
        play(g, [10, 20, 30])
        let open = g.startRound()!
        g.update(round: open.id, player: 0) { _ = $0.add(.number(7)) }
        XCTAssertEqual(g.total(for: 0, throughRound: 1), 17)
        XCTAssertEqual(g.total(for: 0, throughRound: 0), 10)
        XCTAssertEqual(g.total(for: 1, throughRound: 1), 20)
    }

    func testZeroBonusSettingAppliesToTotals() {
        let g = game(players: 1)
        g.zeroBonus = true
        let r = g.startRound()!
        g.update(round: r.id, player: 0) { line in
            _ = line.add(.number(0)); _ = line.add(.number(9)); _ = line.add(.plus(4)); line.stay()
        }
        XCTAssertEqual(g.cumulativeScore(for: 0), 14)
        XCTAssertEqual(g.score(for: 0, in: g.rounds[0]), 14)
        g.zeroBonus = false
        XCTAssertEqual(g.cumulativeScore(for: 0), 13)
    }

    func testFlipSevenRoundCountsOnceEveryoneIsDone() {
        let g = game(players: 2)
        let r = g.startRound()!
        g.update(round: r.id, player: 0) { line in (0...6).forEach { _ = line.add(.number($0)) } }
        g.update(round: r.id, player: 1) { _ = $0.add(.number(9)) }
        XCTAssertNotNil(g.openRound)
        XCTAssertEqual(g.cumulativeScore(for: 0), 0)
        g.update(round: r.id, player: 1) { $0.stay() }
        XCTAssertNil(g.openRound)
        XCTAssertEqual(g.cumulativeScore(for: 0), 36)
        XCTAssertEqual(g.cumulativeScore(for: 1), 9)
    }

    func testDiscardUntouchedOpenRound() {
        let g = game()
        play(g, [10, 20, 30])
        g.startRound()
        XCTAssertTrue(g.discardUntouchedOpenRound())
        XCTAssertEqual(g.rounds.count, 1)
        // A round with anything entered stays.
        let r = g.startRound()!
        g.update(round: r.id, player: 1) { _ = $0.add(.plus(2)) }
        XCTAssertFalse(g.discardUntouchedOpenRound())
        XCTAssertEqual(g.rounds.count, 2)
    }

    // MARK: - Dealer

    func testDealerRotatesPerRoundAndOpenRoundKeepsDealer() {
        let g = game(dealer: 1)
        XCTAssertEqual(g.currentDealerIndex, 1)
        let round = g.startRound()!
        XCTAssertEqual(g.currentDealerIndex, 1)
        XCTAssertEqual(g.dealerIndex(forRound: 0), 1)
        for p in 0..<3 { g.update(round: round.id, player: p) { $0.stay() } }
        XCTAssertNil(g.openRound)
        XCTAssertEqual(g.currentDealerIndex, 2)
        XCTAssertEqual(g.dealerIndex(forRound: 2), 0)
    }

    // MARK: - Game end

    func testFinishedWithSingleLeaderAtTarget() {
        let g = game()
        play(g, [150, 120, 90])
        XCTAssertFalse(g.isFinished)
        play(g, [60, 40, 10])
        XCTAssertTrue(g.isFinished)
        XCTAssertEqual(g.winnerIndex, 0)
        XCTAssertTrue(g.isWinner(0))
        XCTAssertFalse(g.isWinner(1))
    }

    func testTieAtTargetIsNotFinished() {
        let g = game()
        play(g, [205, 205, 100])
        XCTAssertFalse(g.isFinished)
        XCTAssertTrue(g.isTiedAtTarget)
        XCTAssertEqual(g.leaders, [0, 1])
        XCTAssertNil(g.winnerIndex)
        XCTAssertNotNil(g.startRound())
        XCTAssertEqual(g.rounds.count, 2)
    }

    func testThirdPlayerOvertakingTiedLeadersWins() {
        let g = game()
        play(g, [205, 205, 190])
        play(g, [0, 0, 30])
        XCTAssertTrue(g.isFinished)
        XCTAssertEqual(g.winnerIndex, 2)
    }

    func testNotFinishedWhileRoundOpen() {
        let g = game()
        play(g, [250, 10, 10])
        XCTAssertTrue(g.isFinished)
        let earlier = g.rounds[0].id
        g.update(round: earlier, player: 1) { $0.reopen() }
        XCTAssertNotNil(g.openRound)
        XCTAssertFalse(g.isFinished)
    }

    func testStartRoundReturnsOpenRoundInsteadOfAppending() {
        let g = game()
        let first = g.startRound()
        let again = g.startRound()
        XCTAssertEqual(first?.id, again?.id)
        XCTAssertEqual(g.rounds.count, 1)
    }

    func testStartRoundNoOpWhenFinished() {
        let g = game()
        play(g, [250, 10, 10])
        XCTAssertNil(g.startRound())
        XCTAssertEqual(g.rounds.count, 1)
    }

    func testEarlierRoundReopenedDoesNotCountAndBlocksFinish() {
        let g = game()
        play(g, [120, 10, 10])
        play(g, [100, 10, 10])
        XCTAssertTrue(g.isFinished)
        g.update(round: g.rounds[0].id, player: 2) { $0.reopen() }
        XCTAssertEqual(g.incompleteEarlierRounds, [1])
        XCTAssertNil(g.openRound)
        XCTAssertEqual(g.cumulativeScore(for: 0), 100)
        XCTAssertFalse(g.isFinished)
        // The last round is complete, so a new round may still start.
        XCTAssertNotNil(g.startRound())
    }

    func testShortLinesArrayIsSafe() {
        let g = game()
        var round = Flip7Round(playerCount: 2)
        round.lines[0].setTyped(40, flipSeven: false)
        round.lines[1].setTyped(30, flipSeven: false)
        g.rounds = [round]
        XCTAssertNil(g.openRound)
        XCTAssertEqual(g.cumulativeScore(for: 0), 40)
        XCTAssertEqual(g.cumulativeScore(for: 2), 0)
    }

    func testDeleteRound() {
        let g = game()
        play(g, [10, 20, 30])
        play(g, [5, 5, 5])
        g.deleteRound(id: g.rounds[0].id)
        XCTAssertEqual(g.rounds.count, 1)
        XCTAssertEqual(g.cumulativeScore(for: 2), 5)
    }

    func testRoundNumber() {
        let g = game()
        play(g, [1, 2, 3])
        let open = g.startRound()!
        XCTAssertEqual(g.roundNumber(of: open.id), 2)
        XCTAssertNil(g.roundNumber(of: UUID()))
    }

    func testMockMatchesMockup() {
        let g = Flip7Game.mock
        XCTAssertEqual(g.completedRounds.count, 3)
        let open = g.openRound!
        XCTAssertEqual(open.score(for: 0), 66)
        XCTAssertEqual(open.line(1).state, .flipping)
        XCTAssertEqual(open.line(2).bustNumber, 8)
        XCTAssertEqual(open.score(for: 3), 41)
    }
}
