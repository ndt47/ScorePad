import SwiftUI

/// One player's row on the round sheet: their game total, this round's points and cards, and —
/// while they are still in — a sideways strip of card keys. Every rule lives in `Flip7Line`;
/// this view only calls it through `change`.
struct Flip7PlayerPad: View {
    let player: Int
    let name: String
    let isDealer: Bool
    let line: Flip7Line
    /// What the row offers; `.cardsOnly` once someone else's Flip 7 has stopped the flipping.
    let mode: Flip7EntryMode
    /// This round's points, with the game's zero bonus applied.
    let roundScore: Int
    /// The game total through this round.
    let total: Int
    let isLeader: Bool
    let change: ((inout Flip7Line) -> Void) -> Void

    @State private var duplicate: Int?
    @State private var confirmingReopen = false
    /// This round's score as typed into the row; Stay saves it. Empty means "use the cards".
    @State private var typed: String
    @FocusState private var typing: Bool

    init(player: Int, name: String, isDealer: Bool, line: Flip7Line, mode: Flip7EntryMode,
         roundScore: Int, total: Int, isLeader: Bool,
         change: @escaping ((inout Flip7Line) -> Void) -> Void) {
        self.player = player
        self.name = name
        self.isDealer = isDealer
        self.line = line
        self.mode = mode
        self.roundScore = roundScore
        self.total = total
        self.isLeader = isLeader
        self.change = change
        _typed = State(initialValue: line.typedTotal.map(String.init) ?? "")
    }

    private var color: Color { Flip7Style.playerColor(for: player) }
    private var isIn: Bool { mode != .locked }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            topRow
            if isIn {
                strip
            }
        }
        .padding(.vertical, 8)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .background(RoundedRectangle(cornerRadius: 12).fill(.background))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12)
                .fill(color)
                .frame(width: 4)
        }
        .confirmationDialog(duplicateTitle, isPresented: duplicateShown, titleVisibility: .visible) {
            Button("Bust", role: .destructive) {
                let number = duplicate
                change { $0.bust(on: number) }
            }
            Button("Second Chance") {}
        } message: {
            Text("A Second Chance discards the duplicate and \(name) keeps flipping.")
        }
        .confirmationDialog("Reopen \(name)'s Flip 7?", isPresented: $confirmingReopen,
                            titleVisibility: .visible) {
            Button("Reopen", role: .destructive) { change { $0.reopen() } }
        } message: {
            Text(line.isTyped
                 ? "The round opens again for everyone."
                 : "This takes back \(name)'s last number and the 15-point bonus, and the round opens again for everyone.")
        }
        .onChange(of: line.typedTotal) { _, newValue in
            typed = newValue.map(String.init) ?? ""
        }
    }

    /// The total as it will be once the player stays: a score being typed counts already.
    private var shownTotal: Int {
        guard isIn, let value = Int(typed.trimmingCharacters(in: .whitespaces)) else { return total }
        return total - roundScore + min(max(value, 0), Flip7Line.maxTypedTotal)
    }

    /// The typed score, if it says something the cards don't.
    private var typedValue: Int? {
        guard let value = Int(typed.trimmingCharacters(in: .whitespaces)) else { return nil }
        return value == roundScore && !line.isTyped ? nil : value
    }

    // MARK: - Top row

    private var topRow: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(name)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    if isDealer {
                        DealerBadge()
                    }
                }
                cards
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The numbers and buttons always keep their size; the name and cards give way.
            scores
                .fixedSize()
            // A fixed width, so every row's total lines up in one column.
            actions
                .frame(width: Self.actionsWidth, alignment: .trailing)
        }
    }

    /// The game total, large, with this round's points under it: a field while the player is in,
    /// showing the cards' score until something is typed over it.
    private var scores: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(shownTotal.formatted(.number.grouping(.never)))
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(isLeader ? color : .primary)
                .accessibilityLabel("Total \(shownTotal)")
            if isIn {
                TextField("Round score", text: $typed, prompt: Text("\(roundScore)"))
#if os(iOS)
                    .keyboardType(.numberPad)
#endif
                    .focused($typing)
                    .multilineTextAlignment(.trailing)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .frame(width: 58)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.12)))
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(typing ? Color.accentColor : .clear, lineWidth: 1.5))
                    .accessibilityLabel("\(name)'s round score")
            } else {
                Text(line.state == .bust ? "bust" : "+\(roundScore)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(line.state == .bust ? .red : .primary)
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch mode {
        case .full, .cardsOnly:
            HStack(spacing: 5) {
                Button("Bust") {
                    typing = false
                    change { $0.bust(on: nil) }
                }
                    .buttonStyle(Flip7KeyStyle(fill: .red, text: .white, height: 36))
                    .frame(width: 54)
                Button {
                    // Stay saves what was typed into the score field, if anything.
                    let value = typedValue
                    typing = false
                    change { $0.stay(typed: value) }
                } label: {
                    // After someone else's Flip 7, the player's cards are banked: "Done".
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark").accessibilityHidden(true)
                        Text(mode == .full ? "Stay" : "Done")
                    }
                }
                .buttonStyle(Flip7KeyStyle(fill: .accentColor, text: .white, height: 36))
                .frame(width: 74)
                .accessibilityLabel(mode == .full ? "Stay" : "Done")
            }
        case .locked:
            Button {
                if line.state == .flipSeven {
                    confirmingReopen = true
                } else {
                    change { $0.reopen() }
                }
            } label: {
                Flip7StateTag(state: line.state)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Reopens \(name)'s cards")
        }
    }

    @ViewBuilder
    private var cards: some View {
        if line.state == .bust {
            Text(line.bustNumber.map { "busted on \($0)" } ?? "busted")
                .font(.caption.italic())
                .foregroundStyle(.secondary)
        } else if line.isTyped && line.state != .flipping {
            Text("typed")
                .font(.caption.italic())
                .foregroundStyle(.secondary)
        } else if line.cards.isEmpty {
            Text(line.state == .flipping ? "No cards yet" : "No cards")
                .font(.caption)
                .foregroundStyle(.tertiary)
        } else {
            // As many cards as fit, newest kept: older ones give way to "…".
            ViewThatFits(in: .horizontal) {
                ForEach(Set([line.cards.count, 6, 4, 2].filter { $0 <= line.cards.count }).sorted(by: >), id: \.self) { shown in
                    HStack(spacing: 3) {
                        if shown < line.cards.count {
                            Text("…").font(.caption2).foregroundStyle(.secondary)
                        }
                        Flip7ChipRow(cards: Array(line.cards.suffix(shown)))
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(line.cards.map(\.accessibilityName).joined(separator: ", "))
        }
    }

    // MARK: - Card strip

    private var strip: some View {
        HStack(spacing: 5) {
            Button {
                change { $0.removeLast() }
            } label: {
                Image(systemName: "delete.left")
            }
            .buttonStyle(Flip7KeyStyle(fill: Color.secondary.opacity(0.12), height: Self.keySize))
            .frame(width: 40)
            .disabled(line.cards.isEmpty)
            .accessibilityLabel("Remove last card")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    // Ids are the cards, not their values: number 2 and +2 must stay distinct keys.
                    ForEach(Self.stripCards, id: \.self) { card in
                        key(card)
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    static let keySize: CGFloat = 44
    private static let actionsWidth: CGFloat = 133
    /// Most common cards first: the deck holds twelve 12s down to one 1 (and one 0),
    /// so the numbers run 12 to 0, then the one-of-each modifier cards.
    private static let stripCards: [Flip7Card] =
        Flip7Card.numbers.reversed().map(Flip7Card.number) + Flip7Card.plusValues.map(Flip7Card.plus) + [.double]

    private func held(_ card: Flip7Card) -> Bool {
        card == .double ? line.hasDouble : line.cards.contains(card)
    }

    private func key(_ card: Flip7Card) -> some View {
        let held = held(card)
        return Button {
            var result = Flip7AddResult.added
            change { result = $0.add(card) }
            // Also after someone else's Flip 7: the duplicate may have come before it.
            if result == .duplicate, case .number(let n) = card {
                duplicate = n
            }
        } label: {
            Text(card.label)
                .font(.body.weight(.semibold).monospacedDigit())
        }
        .buttonStyle(Flip7KeyStyle(fill: keyFill(card, held: held),
                                   text: held && card.isNumber ? .secondary : .primary,
                                   height: Self.keySize,
                                   outlined: held && card.isNumber))
        .frame(width: Self.keySize)
        .accessibilityLabel(card.accessibilityName)
        .accessibilityValue(held ? "held" : "")
    }

    private func keyFill(_ card: Flip7Card, held: Bool) -> Color {
        switch card {
        case .number: return held ? Color.secondary.opacity(0.06) : Color.secondary.opacity(0.15)
        case .plus: return Flip7Style.modifierColor.opacity(held ? 0.55 : 0.18)
        case .double: return Flip7Style.doubleColor.opacity(held ? 0.55 : 0.18)
        }
    }

    // MARK: - Duplicate prompt

    private var duplicateShown: Binding<Bool> {
        Binding(get: { duplicate != nil }, set: { if !$0 { duplicate = nil } })
    }

    private var duplicateTitle: String {
        "\(duplicate.map(String.init) ?? "") again: bust, or Second Chance?"
    }
}

/// The cards a player holds, as small chips.
struct Flip7ChipRow: View {
    let cards: [Flip7Card]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                Text(card.label)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .frame(minWidth: 20)
                    .fixedSize()
                    .background(RoundedRectangle(cornerRadius: 5).fill(fill(card)))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(stroke(card)))
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func fill(_ card: Flip7Card) -> Color {
        card.isNumber ? Color.clear : Flip7Style.color(for: card).opacity(0.2)
    }

    private func stroke(_ card: Flip7Card) -> Color {
        card.isNumber ? Color.secondary.opacity(0.5) : Flip7Style.color(for: card)
    }
}

struct Flip7KeyStyle: ButtonStyle {
    var fill: Color
    var text: Color = .primary
    var height: CGFloat = 44
    /// A held number: drawn hollow, so it reads as already taken.
    var outlined = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(text)
            .background(RoundedRectangle(cornerRadius: 8).fill(fill))
            .overlay {
                if outlined {
                    RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.6), lineWidth: 1.5)
                }
            }
            .opacity(configuration.isPressed ? 0.6 : (isEnabled ? 1 : 0.35))
            .contentShape(Rectangle())
    }
}

extension Flip7Card {
    var isNumber: Bool {
        if case .number = self { return true }
        return false
    }

    var accessibilityName: String {
        switch self {
        case .number(let n): return "\(n)"
        case .plus(let v): return "plus \(v)"
        case .double: return "times two"
        }
    }
}

#Preview {
    let game = Flip7Game.mock
    let round = game.rounds.last!
    return ScrollView {
        VStack(spacing: 8) {
            ForEach(0..<4, id: \.self) { i in
                Flip7PlayerPad(player: i, name: game.players[i].cachedName, isDealer: i == 2,
                               line: round.line(i), mode: round.entryMode(for: i),
                               roundScore: game.score(for: i, in: round),
                               total: game.total(for: i, throughRound: 3), isLeader: i == 0) { _ in }
            }
        }
        .padding()
    }
    .background(Color.secondary.opacity(0.1))
}
