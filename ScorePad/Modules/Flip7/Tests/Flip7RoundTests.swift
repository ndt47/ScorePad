import XCTest
@testable import ScorePad

final class Flip7RoundTests: XCTestCase {

    /// A line built by tapping `cards` in order, as the pad would.
    private func line(_ cards: [Flip7Card]) -> Flip7Line {
        var line = Flip7Line()
        for card in cards { _ = line.add(card) }
        return line
    }

    private func numbers(_ values: Int...) -> [Flip7Card] {
        values.map { .number($0) }
    }

    // MARK: - Scoring

    func testPlainSum() {
        XCTAssertEqual(line(numbers(3, 7, 9)).score, 19)
    }

    func testDoubleOnlyNumbers() {
        // FAQ: 28 from numbers, doubled to 56, plus 4 = 60.
        let l = line(numbers(12, 9, 7) + [.double, .plus(4)])
        XCTAssertEqual(l.numberSum, 28)
        XCTAssertEqual(l.score, 60)
    }

    func testFlipSevenBonusNotDoubled() {
        var l = line(numbers(0, 1, 2, 3, 4, 5, 6))
        XCTAssertEqual(l.state, .flipSeven)
        XCTAssertEqual(l.score, 21 + 15)
        // ×2 can't be tapped once the line is locked, so build it with the double first.
        l = line([.double] + numbers(0, 1, 2, 3, 4, 5, 6))
        XCTAssertEqual(l.score, 21 * 2 + 15)
    }

    func testFAQSevenNumbers42() {
        XCTAssertEqual(line(numbers(1, 2, 4, 6, 8, 9, 12)).score, 57)
    }

    func testBustScoresZero() {
        var l = line([.number(12), .double, .plus(10)])
        l.bust(on: 12)
        XCTAssertEqual(l.state, .bust)
        XCTAssertEqual(l.bustNumber, 12)
        XCTAssertEqual(l.score, 0)
    }

    // MARK: - Entry rules

    func testDuplicateReturnsDuplicateAndChangesNothing() {
        var l = line(numbers(5, 8))
        let before = l
        XCTAssertEqual(l.add(.number(8)), .duplicate)
        XCTAssertEqual(l, before)
    }

    func testEighthNumberIsFull() {
        var l = Flip7Line(cards: numbers(0, 1, 2, 3, 4, 5, 6), state: .flipping)
        XCTAssertEqual(l.add(.number(7)), .full)
        XCTAssertEqual(l.numbers.count, 7)
    }

    func testModifiersToggle() {
        var l = line([.plus(4), .double])
        XCTAssertEqual(l.modifiers, [4])
        XCTAssertTrue(l.hasDouble)
        XCTAssertEqual(l.add(.plus(4)), .added)
        XCTAssertEqual(l.add(.double), .added)
        XCTAssertEqual(l.modifiers, [])
        XCTAssertFalse(l.hasDouble)
    }

    func testLockedUnlessFlipping() {
        var l = line(numbers(3))
        l.stay()
        XCTAssertEqual(l.add(.number(4)), .locked)
        XCTAssertEqual(l.numbers, [3])
    }

    func testRemovingSeventhNumberUndoesFlipSeven() {
        var l = line(numbers(0, 1, 2, 3, 4, 5, 6))
        XCTAssertEqual(l.state, .flipSeven)
        l.removeLast()
        XCTAssertEqual(l.state, .flipping)
        XCTAssertEqual(l.numbers, [0, 1, 2, 3, 4, 5])
    }

    func testRemoveLastRemovesModifierEnteredLast() {
        var l = line([.number(5), .plus(4), .double])
        l.removeLast()
        XCTAssertFalse(l.hasDouble)
        XCTAssertEqual(l.modifiers, [4])
    }

    func testReopenClearsBust() {
        var l = line(numbers(8))
        l.bust(on: 8)
        l.reopen()
        XCTAssertEqual(l.state, .flipping)
        XCTAssertNil(l.bustNumber)
        XCTAssertEqual(l.score, 8)
    }

    func testTypedTotalOverridesCards() {
        var l = line(numbers(10, 12, 8))
        l.setTyped(41, flipSeven: false)
        XCTAssertEqual(l.state, .stayed)
        XCTAssertEqual(l.score, 41)
        XCTAssertTrue(l.isTyped)
    }

    func testTypedFlipSevenAddsNothing() {
        var l = Flip7Line()
        l.setTyped(50, flipSeven: true)
        XCTAssertEqual(l.state, .flipSeven)
        XCTAssertEqual(l.score, 50)
    }

    func testTypedTotalClamped() {
        var l = Flip7Line()
        l.setTyped(-5, flipSeven: false)
        XCTAssertEqual(l.score, 0)
        l.setTyped(5000, flipSeven: false)
        XCTAssertEqual(l.score, 999)
    }

    func testClearTypedReturnsToCards() {
        var l = line(numbers(4, 6))
        l.setTyped(30, flipSeven: false)
        l.clearTyped()
        XCTAssertFalse(l.isTyped)
        XCTAssertEqual(l.state, .flipping)
        XCTAssertEqual(l.score, 10)
    }

    func testMathDescription() {
        XCTAssertEqual(line(numbers(3, 7, 9, 12)).mathDescription, "31")
        XCTAssertEqual(line(numbers(3, 7, 9, 12) + [.double, .plus(4)]).mathDescription,
                       "31 ×2 = 62 +4 = 66")
        XCTAssertEqual(line(numbers(1, 2, 4, 6, 8, 9, 12)).mathDescription, "42 +15 = 57")
        XCTAssertNil(Flip7Line().mathDescription)
        var typed = line(numbers(5))
        typed.setTyped(20, flipSeven: false)
        XCTAssertNil(typed.mathDescription)
    }

    // MARK: - Rounds

    private func round(_ lines: [Flip7Line]) -> Flip7Round {
        var r = Flip7Round(playerCount: lines.count)
        r.lines = lines
        return r
    }

    private func stayed(_ cards: [Flip7Card]) -> Flip7Line {
        var l = line(cards)
        l.stay()
        return l
    }

    func testRoundCompleteWhenAllStayedOrBust() {
        var bust = line(numbers(9))
        bust.bust(on: 9)
        XCTAssertTrue(round([stayed(numbers(4)), bust]).isComplete)
    }

    func testRoundIncompleteWhileFlipping() {
        XCTAssertFalse(round([stayed(numbers(4)), line(numbers(2))]).isComplete)
        XCTAssertFalse(Flip7Round(playerCount: 3).isComplete)
    }

    func testFlipSevenRoundWaitsForTheOthersCards() {
        // A Flip 7 ends the flipping, but the round is only over once everyone still in has had
        // their cards entered and marked done (stay), or busted.
        var r = round([line(numbers(5, 6)), line(numbers(0, 1, 2, 3, 4, 5, 6))])
        XCTAssertEqual(r.flipSevenIndex, 1)
        XCTAssertFalse(r.isComplete)
        XCTAssertEqual(r.score(for: 0), 11)
        XCTAssertEqual(r.score(for: 1), 36)
        r.apply(player: 0) { $0.stay() }
        XCTAssertTrue(r.isComplete)
    }

    func testCardsOnlyPlayerCanStillBust() {
        // The scorekeeper is a step behind: the bust happened before the Flip 7 was entered.
        var r = round([line(numbers(3, 8, 11)), line(numbers(0, 1, 2, 3, 4, 5, 6))])
        XCTAssertEqual(r.entryMode(for: 0), .cardsOnly)
        r.apply(player: 0) { $0.bust(on: 8) }
        XCTAssertEqual(r.score(for: 0), 0)
        XCTAssertEqual(r.line(0).state, .bust)
        XCTAssertTrue(r.isComplete)
    }

    func testAllTypedRoundCompletes() {
        var a = Flip7Line(), b = Flip7Line()
        a.setTyped(20, flipSeven: false)
        b.setTyped(35, flipSeven: false)
        XCTAssertTrue(round([a, b]).isComplete)
    }

    func testOnlyOneFlipSevenPerRound() {
        var r = round([line(numbers(0, 1, 2, 3, 4, 5, 6)), line(numbers(0, 1, 2, 3, 4, 5))])
        r.apply(player: 1) { _ = $0.add(.number(12)) }
        XCTAssertEqual(r.flipSevenIndex, 0)
        XCTAssertEqual(r.lines[1].numbers.count, 6)
        r.apply(player: 1) { $0.setTyped(40, flipSeven: true) }
        XCTAssertEqual(r.lines[1].state, .flipping)
    }

    func testEntryModes() {
        var r = round([line(numbers(0, 1, 2, 3, 4, 5, 6)), line(numbers(5)), stayed(numbers(4))])
        // Someone else's Flip 7 ended the flipping: a player still in has the cards they hold
        // entered, then is marked done (or bust).
        XCTAssertEqual(r.entryMode(for: 1), .cardsOnly)
        XCTAssertEqual(r.entryMode(for: 0), .locked)
        XCTAssertEqual(r.entryMode(for: 2), .locked)
        r.lines[0].removeLast()
        XCTAssertEqual(r.entryMode(for: 1), .full)
    }

    func testFlippingLineTakesCardsAfterAnotherFlipSeven() {
        var r = round([line(numbers(0, 1, 2, 3, 4, 5, 6)), line(numbers(5))])
        r.apply(player: 1) { _ = $0.add(.number(9)) }
        r.apply(player: 1) { _ = $0.add(.plus(4)) }
        XCTAssertEqual(r.score(for: 1), 18)
    }

    func testReopenFlipSevenDropsSeventhNumber() {
        var l = line(numbers(0, 1, 2, 3, 4, 5, 6) )
        l.reopen()
        XCTAssertEqual(l.state, .flipping)
        XCTAssertEqual(l.numbers, [0, 1, 2, 3, 4, 5])
        XCTAssertEqual(l.score, 15)
    }

    func testReopenTypedFlipSevenKeepsTotal() {
        var l = Flip7Line()
        l.setTyped(50, flipSeven: true)
        l.reopen()
        XCTAssertEqual(l.state, .flipping)
        XCTAssertEqual(l.typedTotal, 50)
    }

    // MARK: - Stay with a typed score

    func testStayWithTypedScoreSavesIt() {
        var l = line(numbers(4, 9))
        l.stay(typed: 30)
        XCTAssertEqual(l.state, .stayed)
        XCTAssertEqual(l.score, 30)
        XCTAssertEqual(l.cards, numbers(4, 9))   // the cards are kept, the typed score wins
    }

    func testStayWithoutTypedScoreClearsAnEarlierOne() {
        var l = line(numbers(4, 9))
        l.setTyped(30, flipSeven: false)
        l.reopen()
        l.stay(typed: nil)
        XCTAssertEqual(l.state, .stayed)
        XCTAssertNil(l.typedTotal)
        XCTAssertEqual(l.score, 13)
    }

    func testStayTypedScoreIsClamped() {
        var l = Flip7Line()
        l.stay(typed: 5000)
        XCTAssertEqual(l.score, Flip7Line.maxTypedTotal)
    }

    // MARK: - Zero bonus (National Parks deck)

    func testZeroBonusAddsOnePerBonusCardIncludingDouble() {
        let l = line(numbers(0, 5, 8) + [.double, .plus(4)])
        XCTAssertEqual(l.score(zeroBonus: false), 30)
        XCTAssertEqual(l.score(zeroBonus: true), 32)    // 13 ×2 + 4 + 1 + 1
    }

    func testZeroBonusNeedsTheZero() {
        let l = line(numbers(5, 8) + [.double, .plus(4)])
        XCTAssertEqual(l.score(zeroBonus: true), 30)
    }

    func testZeroBonusWithFlipSevenAndBust() {
        let seven = line([.plus(10)] + numbers(0, 1, 2, 3, 4, 5, 6))  // the 7th number locks the line
        XCTAssertEqual(seven.score(zeroBonus: true), 21 + 10 + 15 + 1)
        var bust = line(numbers(0) + [.plus(6)])
        bust.bust(on: 0)
        XCTAssertEqual(bust.score(zeroBonus: true), 0)
    }

    func testZeroBonusIgnoresTypedTotal() {
        var l = line(numbers(0) + [.plus(6)])
        l.setTyped(20, flipSeven: false)
        XCTAssertEqual(l.score(zeroBonus: true), 20)
    }

    func testRoundScoreWithZeroBonus() {
        let r = round([stayed(numbers(0) + [.plus(2)])])
        XCTAssertEqual(r.score(for: 0, zeroBonus: true), 3)
        XCTAssertEqual(r.score(for: 0, zeroBonus: false), 2)
    }

    func testMathDescriptionShowsZeroBonus() {
        let l = line(numbers(0, 5, 8) + [.double, .plus(4)])
        XCTAssertEqual(l.mathDescription(zeroBonus: true), "13 ×2 = 26 +4 +2 = 32")
    }

    func testLineAccessIsBoundsSafe() {
        let r = round([stayed(numbers(4))])
        XCTAssertEqual(r.score(for: 3), 0)
        XCTAssertEqual(r.line(3).state, .stayed)
    }
}
