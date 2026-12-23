import SwiftUI

/// One player's card on the round sheet: their cards as chips, the score and how it was built,
/// and — while they are still flipping — a pad of their own. Every rule lives in `Flip7Line`;
/// this view only calls it through `change`.
struct Flip7PlayerPad: View {
    let player: Int
    let name: String
    let line: Flip7Line
    /// Someone else's Flip 7 has ended the round, so this line takes no more cards.
    let roundEnded: Bool
    /// Another player already holds the round's Flip 7, so a typed Flip 7 isn't offered.
    let flipSevenTaken: Bool
    let change: ((inout Flip7Line) -> Void) -> Void

    @State private var duplicate: Int?
    @State private var typing = false

    private var color: Color { Flip7Style.playerColor(for: player) }
    private var showsPad: Bool { line.state == .flipping && !roundEnded }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if let math = line.mathDescription, line.state != .bust {
                Text(math)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if line.isTyped && line.state == .flipping {
                typedNotice
            }
            if showsPad {
                keypad
            } else if line.state == .flipping && roundEnded {
                Text("Round ended. These cards count.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
                                allowsFlipSeven: !flipSevenTaken) { total, flipSeven in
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
            chips
            Spacer(minLength: 4)
            Text(line.score.formatted(.number.grouping(.never)))
                .font(.headline.monospacedDigit())
                .foregroundStyle(line.state == .flipping ? .secondary : .primary)
            Button {
                change { $0.reopen() }
            } label: {
                Flip7StateTag(state: line.state)
            }
            .buttonStyle(.plain)
            .disabled(line.state == .flipping)
            .accessibilityHint(line.state == .flipping ? "" : "Reopens \(name)'s cards")
        }
    }

    @ViewBuilder
    private var chips: some View {
        if line.state == .bust {
            Text(line.bustNumber.map { "busted on \($0)" } ?? "busted")
                .font(.caption.italic())
                .foregroundStyle(.secondary)
        } else if line.isTyped {
            Text("typed")
                .font(.caption.italic())
                .foregroundStyle(.secondary)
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
                ForEach(Flip7Card.numbers, id: \.self) { n in
                    key(.number(n), held: line.numbers.contains(n))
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

                ForEach(Flip7Card.plusValues, id: \.self) { v in
                    key(.plus(v), held: line.modifiers.contains(v))
                }
                key(.double, held: line.hasDouble)
            }
            HStack(spacing: 5) {
                Button("Bust") { change { $0.bust(on: nil) } }
                    .buttonStyle(Flip7KeyStyle(fill: .red, text: .white))
                Button("Type total") { typing = true }
                    .buttonStyle(Flip7KeyStyle(fill: Color.secondary.opacity(0.12)))
                Button {
                    change { $0.stay() }
                } label: {
                    Label("Stay", systemImage: "checkmark")
                }
                .buttonStyle(Flip7KeyStyle(fill: .accentColor, text: .white))
                .layoutPriority(1)
            }
        }
    }

    private func key(_ card: Flip7Card, held: Bool) -> some View {
        Button {
            var result = Flip7AddResult.added
            change { result = $0.add(card) }
            if result == .duplicate, case .number(let n) = card {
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

    init(name: String, initial: Int?, allowsFlipSeven: Bool, onSave: @escaping (Int, Bool) -> Void) {
        self.name = name
        self.allowsFlipSeven = allowsFlipSeven
        self.onSave = onSave
        self._text = State(initialValue: initial.map(String.init) ?? "")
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
                               roundEnded: false, flipSevenTaken: false) { _ in }
            }
        }
        .padding()
    }
    .background(Color.secondary.opacity(0.1))
}
