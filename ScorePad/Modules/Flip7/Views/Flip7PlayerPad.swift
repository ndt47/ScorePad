import SwiftUI

/// One player's card on the round sheet: their cards as chips, the score and how it was built,
/// and — while they are still flipping — a pad of their own. Every rule lives in `Flip7Line`;
/// this view only calls it through `change`.
struct Flip7PlayerPad: View {
    let player: Int
    let name: String
    let line: Flip7Line
    /// What the pad offers; `.cardsOnly` once someone else's Flip 7 has ended the round.
    let mode: Flip7EntryMode
    let change: ((inout Flip7Line) -> Void) -> Void

    @State private var duplicate: Int?
    @State private var typing = false

    private var color: Color { Flip7Style.playerColor(for: player) }
    private var showsPad: Bool { mode != .locked }
    private var roundEnded: Bool { mode == .cardsOnly }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            // One fixed-height row for the cards and the arithmetic, so the keys never jump.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    chips
                    Spacer(minLength: 4)
                    math
                }
                VStack(alignment: .leading, spacing: 4) {
                    chips
                    math
                }
            }
            .frame(minHeight: 22)
            if line.isTyped && line.state == .flipping {
                typedNotice
            }
            if roundEnded {
                Text("Round ended. Enter the cards \(name) holds; they count.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if showsPad {
                keypad
            }
        }
        .padding(12)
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
        .sheet(isPresented: $typing) {
            Flip7TypedTotalView(name: name,
                                initial: line.typedTotal ?? (line.cards.isEmpty ? nil : line.cardScore),
                                initialFlipSeven: line.state == .flipSeven,
                                allowsFlipSeven: !roundEnded) { total, flipSeven in
                change { $0.setTyped(total, flipSeven: flipSeven) }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(name)
                .fontWeight(.semibold)
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 4)
            Text(line.score.formatted(.number.grouping(.never)))
                .font(.headline.monospacedDigit())
                .foregroundStyle(line.state == .flipping ? .secondary : .primary)
            Button {
                change { $0.reopen() }
            } label: {
                Flip7StateTag(state: line.state, roundEnded: roundEnded)
            }
            .buttonStyle(.plain)
            // A plain flipping tag isn't a control; a "counts" tag stays full colour.
            .disabled(line.state == .flipping && !roundEnded)
            .allowsHitTesting(line.state != .flipping)
            .accessibilityHidden(line.state == .flipping && !roundEnded)
            .accessibilityHint(line.state == .flipping ? "" : "Reopens \(name)'s cards")
        }
    }

    @ViewBuilder
    private var math: some View {
        if line.state != .bust, let math = line.mathDescription {
            Text(math)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
    }

    @ViewBuilder
    private var chips: some View {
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
            Flip7ChipRow(cards: line.cards)
        }
    }

    private var typedNotice: some View {
        HStack {
            Text("Typed total \(line.typedTotal ?? 0) replaces the cards.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Clear") { change { $0.clearTyped() } }
                .font(.caption)
        }
    }

    // MARK: - Keypad

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    private var keypad: some View {
        VStack(spacing: 5) {
            LazyVGrid(columns: columns, spacing: 5) {
                // Ids are the cards, not their values: number 2 and +2 must stay distinct keys.
                ForEach(Flip7Card.numbers.map(Flip7Card.number), id: \.self) { card in
                    key(card, held: line.cards.contains(card))
                }
                Button {
                    change { $0.removeLast() }
                } label: {
                    Image(systemName: "delete.left")
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(Flip7KeyStyle(fill: Color.secondary.opacity(0.12)))
                .disabled(line.cards.isEmpty)
                .accessibilityLabel("Remove last card")

                ForEach(Flip7Card.plusValues.map(Flip7Card.plus), id: \.self) { card in
                    key(card, held: line.cards.contains(card))
                }
                key(.double, held: line.hasDouble)
            }
            HStack(spacing: 5) {
                if mode == .full {
                    Button("Bust") { change { $0.bust(on: nil) } }
                        .buttonStyle(Flip7KeyStyle(fill: .red, text: .white))
                }
                Button("Type total") { typing = true }
                    .buttonStyle(Flip7KeyStyle(fill: Color.secondary.opacity(0.12)))
                if mode == .full {
                    Button {
                        change { $0.stay() }
                    } label: {
                        Label("Stay", systemImage: "checkmark")
                    }
                    .buttonStyle(Flip7KeyStyle(fill: .accentColor, text: .white))
                }
            }
        }
    }

    private func key(_ card: Flip7Card, held: Bool) -> some View {
        Button {
            var result = Flip7AddResult.added
            change { result = $0.add(card) }
            // After someone else's Flip 7 the round is over, so a duplicate can't bust anyone.
            if result == .duplicate, mode == .full, case .number(let n) = card {
                duplicate = n
            }
        } label: {
            Text(card.label)
                .font(.body.weight(.semibold).monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(Flip7KeyStyle(fill: keyFill(card, held: held),
                                   text: held && card.isNumber ? .secondary : .primary))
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

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 34)
            .foregroundStyle(text)
            .background(RoundedRectangle(cornerRadius: 7).fill(fill))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// Enter a player's round score as called out, instead of their cards.
struct Flip7TypedTotalView: View {
    let name: String
    let allowsFlipSeven: Bool
    let onSave: (Int, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var flipSeven = false
    @FocusState private var focused: Bool

    init(name: String, initial: Int?, initialFlipSeven: Bool, allowsFlipSeven: Bool,
         onSave: @escaping (Int, Bool) -> Void) {
        self.name = name
        self.allowsFlipSeven = allowsFlipSeven
        self.onSave = onSave
        self._text = State(initialValue: initial.map(String.init) ?? "")
        self._flipSeven = State(initialValue: initialFlipSeven && allowsFlipSeven)
    }

    private var value: Int? { Int(text.trimmingCharacters(in: .whitespaces)) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Points", text: $text)
#if os(iOS)
                        .keyboardType(.numberPad)
#endif
                        .focused($focused)
                } footer: {
                    Text("The whole round score as called out, including any Flip 7 bonus.")
                }
                Section {
                    Picker("Ended", selection: $flipSeven) {
                        Text("Stayed").tag(false)
                        Text("Flip 7").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .disabled(!allowsFlipSeven)
                } footer: {
                    if !allowsFlipSeven {
                        Text("Someone else already has this round's Flip 7.")
                    }
                }
            }
#if os(macOS)
            .formStyle(.grouped)
#endif
            .navigationTitle("\(name)'s Total")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let value else { return }
                        onSave(value, flipSeven)
                        dismiss()
                    }
                    .disabled(value == nil)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium])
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
        VStack(spacing: 10) {
            ForEach(0..<4, id: \.self) { i in
                Flip7PlayerPad(player: i, name: game.players[i].cachedName, line: round.line(i),
                               mode: round.entryMode(for: i)) { _ in }
            }
        }
        .padding()
    }
    .background(Color.secondary.opacity(0.1))
}
