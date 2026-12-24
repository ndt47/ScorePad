import Foundation

/// A card that counts toward a Flip 7 score. Action cards (Freeze, Flip Three, Second Chance)
/// score nothing and are never recorded.
enum Flip7Card: Codable, Hashable {
    case number(Int)   // 0...12
    case plus(Int)     // +2, +4, +6, +8, +10
    case double        // ×2

    static let numbers = Array(0...12)
    static let plusValues = [2, 4, 6, 8, 10]
    /// Seven different numbers is a Flip 7.
    static let flipSevenCount = 7
    static let flipSevenBonus = 15

    var label: String {
        switch self {
        case .number(let n): return "\(n)"
        case .plus(let v): return "+\(v)"
        case .double: return "×2"
        }
    }
}

enum Flip7LineState: String, Codable {
    /// Still in the round.
    case flipping
    /// Banked their cards; the pad is locked.
    case stayed
    /// Flipped a number they already had; scores 0.
    case bust
    /// Seven different numbers; ends the round for everyone.
    case flipSeven
}

enum Flip7AddResult: Equatable {
    case added
    /// The player already holds this number: bust, unless they use a Second Chance.
    case duplicate
    /// Seven numbers already; no eighth is possible.
    case full
    /// The line isn't flipping, so it takes no cards.
    case locked
}

/// What a player's pad offers.
enum Flip7EntryMode: Equatable {
    /// Cards, Stay, Bust and Type total.
    case full
    /// Someone else's Flip 7 stopped the flipping: the cards this player holds still count. Enter
    /// them, then mark the player done (a stay) — or bust, if they had busted before the Flip 7
    /// was entered.
    case cardsOnly
    /// Stayed, bust or Flip 7: reopen the line to change it.
    case locked
}

/// One player's part of one round: the cards they hold, in the order entered, or a typed total.
/// The score is always derived.
struct Flip7Line: Codable, Equatable {
    var cards: [Flip7Card] = []
    /// The duplicate that busted them, for display ("busted on 8").
    var bustNumber: Int?
    /// When set, the line's whole round score as called out, Flip 7 bonus included.
    var typedTotal: Int?
    var state: Flip7LineState = .flipping

    static let maxTypedTotal = 999

    var numbers: [Int] {
        cards.compactMap { if case .number(let n) = $0 { n } else { nil } }
    }

    var modifiers: [Int] {
        cards.compactMap { if case .plus(let v) = $0 { v } else { nil } }
    }

    var hasDouble: Bool { cards.contains(.double) }
    var numberSum: Int { numbers.reduce(0, +) }
    var isTyped: Bool { typedTotal != nil }
    var hasSevenNumbers: Bool { numbers.count >= Flip7Card.flipSevenCount }

    /// The National Parks deck's 0: while a player holds it, every bonus card (+2…+10 and ×2)
    /// is worth one more point, added like a modifier (never doubled).
    func zeroBonusPoints(_ zeroBonus: Bool) -> Int {
        guard zeroBonus, numbers.contains(0) else { return 0 }
        return modifiers.count + (hasDouble ? 1 : 0)
    }

    /// Numbers (doubled by ×2), then modifiers, then the Flip 7 bonus — the publisher's order.
    func cardScore(zeroBonus: Bool) -> Int {
        numberSum * (hasDouble ? 2 : 1)
            + modifiers.reduce(0, +)
            + zeroBonusPoints(zeroBonus)
            + (hasSevenNumbers ? Flip7Card.flipSevenBonus : 0)
    }

    func score(zeroBonus: Bool) -> Int {
        if state == .bust { return 0 }
        return typedTotal ?? cardScore(zeroBonus: zeroBonus)
    }

    /// Standard rules (no zero bonus).
    var cardScore: Int { cardScore(zeroBonus: false) }
    var score: Int { score(zeroBonus: false) }
    var mathDescription: String? { mathDescription(zeroBonus: false) }

    /// How the score was built, e.g. "31 ×2 = 62 +4 = 66". Nil for typed or empty lines.
    func mathDescription(zeroBonus: Bool) -> String? {
        guard !isTyped, !cards.isEmpty else { return nil }
        var text = "\(numberSum)"
        var running = numberSum
        if hasDouble {
            running *= 2
            text += " ×2 = \(running)"
        }
        let bonus = zeroBonusPoints(zeroBonus)
        let extras = modifiers + (bonus > 0 ? [bonus] : []) + (hasSevenNumbers ? [Flip7Card.flipSevenBonus] : [])
        guard !extras.isEmpty else { return text }
        for value in extras {
            running += value
            text += " +\(value)"
        }
        return text + " = \(running)"
    }

    // MARK: - Entry

    mutating func add(_ card: Flip7Card) -> Flip7AddResult {
        guard state == .flipping else { return .locked }
        switch card {
        case .number(let n):
            if numbers.contains(n) { return .duplicate }
            if hasSevenNumbers { return .full }
            cards.append(card)
            if hasSevenNumbers { state = .flipSeven }
        case .plus, .double:
            // One of each in the deck, so a second tap takes it back.
            if let index = cards.firstIndex(of: card) {
                cards.remove(at: index)
            } else {
                cards.append(card)
            }
        }
        return .added
    }

    /// Removes the card entered last, undoing an automatic Flip 7 if it was the seventh number.
    mutating func removeLast() {
        guard !cards.isEmpty else { return }
        cards.removeLast()
        if state == .flipSeven && !isTyped && !hasSevenNumbers {
            state = .flipping
        }
    }

    mutating func bust(on number: Int?) {
        state = .bust
        bustNumber = number
    }

    mutating func stay() {
        state = .stayed
    }

    /// Stay with the round score typed into the row, or with the cards when nothing is typed
    /// (dropping any total typed earlier).
    mutating func stay(typed total: Int?) {
        if let total {
            setTyped(total, flipSeven: false)
        } else {
            typedTotal = nil
            stay()
        }
    }

    /// Back to flipping, e.g. to correct a stay or a bust. A Flip 7 made from cards gives back
    /// its seventh number, so the line can't bank the bonus without seven numbers being entered.
    mutating func reopen() {
        if state == .flipSeven && !isTyped,
           let last = cards.lastIndex(where: { if case .number = $0 { true } else { false } }) {
            cards.remove(at: last)
        }
        state = .flipping
        bustNumber = nil
    }

    mutating func setTyped(_ total: Int, flipSeven: Bool) {
        typedTotal = min(max(total, 0), Self.maxTypedTotal)
        bustNumber = nil
        state = flipSeven ? .flipSeven : .stayed
    }

    mutating func clearTyped() {
        typedTotal = nil
        state = .flipping
    }
}

/// One round: a line per player, in seat order. Whether it is over is derived from the lines.
struct Flip7Round: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var date: Date = Date.now
    var lines: [Flip7Line]

    init(playerCount: Int) {
        lines = Array(repeating: Flip7Line(), count: playerCount)
    }

    /// The player whose Flip 7 ended the round, if any.
    var flipSevenIndex: Int? {
        lines.firstIndex { $0.state == .flipSeven }
    }

    /// Over when no one is still flipping. A Flip 7 stops the flipping, but the round waits for
    /// everyone else's cards to be entered and marked done.
    var isComplete: Bool {
        !lines.contains { $0.state == .flipping }
    }

    /// Nothing entered for anyone yet.
    var isUntouched: Bool {
        lines.allSatisfy { $0 == Flip7Line() }
    }

    /// `player`'s line; a seat with no line (a damaged round) counts as an empty stay.
    func line(_ player: Int) -> Flip7Line {
        lines.indices.contains(player) ? lines[player] : Flip7Line(state: .stayed)
    }

    func score(for player: Int, zeroBonus: Bool = false) -> Int {
        line(player).score(zeroBonus: zeroBonus)
    }

    func entryMode(for player: Int) -> Flip7EntryMode {
        guard line(player).state == .flipping else { return .locked }
        if let winner = flipSevenIndex, winner != player { return .cardsOnly }
        return .full
    }

    /// Changes `player`'s line, refusing a second Flip 7: only one player can end the round.
    mutating func apply(player: Int, _ change: (inout Flip7Line) -> Void) {
        guard lines.indices.contains(player) else { return }
        let before = lines[player]
        var line = before
        change(&line)
        if line.state == .flipSeven, let other = flipSevenIndex, other != player {
            line = before
        }
        lines[player] = line
    }
}
