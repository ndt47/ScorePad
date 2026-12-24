import SwiftUI
import SwiftData

struct NewFlip7Game: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PersonProfile.name) private var roster: [PersonProfile]

    @State private var targetScore = Flip7Game.defaultTargetScore
    @State private var zeroBonus = true
    @State private var slots: [PlayerSlot]
    // Tracked by seat identity so the dealer stays with the same player through reordering.
    @State private var dealerID: PlayerSlot.ID

    var onSave: ((Flip7Game.ID) -> Void)?

    static let maxPlayers = 12

    init(rematchOf previous: Flip7Game? = nil, onSave: ((Flip7Game.ID) -> Void)? = nil) {
        if let previous, previous.players.count >= 2 {
            let (seats, dealer) = PlayerSlot.rematch(previous.players, nextDealer: previous.currentDealerIndex,
                                                     from: previous)
            self._slots = State(initialValue: seats)
            self._dealerID = State(initialValue: dealer)
            self._targetScore = State(initialValue: previous.targetScore)
            self._zeroBonus = State(initialValue: previous.zeroBonus)
        } else {
            let initial = [PlayerSlot(), PlayerSlot()]
            self._slots = State(initialValue: initial)
            self._dealerID = State(initialValue: initial[0].id)
        }
        self.onSave = onSave
    }

    private var problem: String? {
        PlayerSlot.problem(with: slots, roster: roster)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(slots) { slot in
                        playerRow(binding(for: slot.id))
                    }
                    .onMove { slots.move(fromOffsets: $0, toOffset: $1) }
                    if slots.count < Self.maxPlayers {
                        Button {
                            slots.append(PlayerSlot())
                        } label: {
                            Label("Add Player", systemImage: "person.badge.plus")
                        }
                    }
                } header: {
                    Text("Players (\(slots.count))")
                } footer: {
                    if let problem {
                        Text(problem)
                    }
                }

                Section {
                    Stepper(value: $targetScore, in: 50...1000, step: 25) {
                        LabeledContent("Play to", value: targetScore.formatted(.number.grouping(.never)))
                    }
                    Toggle("Zero bonus", isOn: $zeroBonus)
                } header: {
                    Text("Scoring")
                } footer: {
                    Text("When a round ends with someone at the target, the highest total wins. A tie for the lead means everyone plays another round.\n\nZero bonus (National Parks deck): holding the 0 makes each bonus card, +2 to +10 and ×2, worth one more point.")
                }

                Section("Dealer") {
                    Picker("Starting Dealer", selection: $dealerID) {
                        ForEach(slots.indices, id: \.self) { i in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Flip7Style.playerColor(for: i))
                                    .frame(width: 10, height: 10)
                                Text(slots[i].name.isEmpty ? "Player \(i + 1)" : slots[i].name)
                            }
                            .tag(slots[i].id)
                        }
                    }
                    Button("Randomize") {
                        dealerID = slots.randomElement()?.id ?? dealerID
                    }
                }
            }
#if os(iOS)
            .environment(\.editMode, .constant(.active))
#endif
#if os(macOS)
            .formStyle(.grouped)
#endif
            .navigationTitle("New Game")
            .toolbar {
#if os(iOS)
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Start") { save() }
                        .disabled(problem != nil)
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
#else
                ToolbarItem { Button("Start") { save() }.disabled(problem != nil) }
                ToolbarItem { Button("Cancel") { dismiss() } }
#endif
            }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder
    private func playerRow(_ slot: Binding<PlayerSlot>) -> some View {
        let i = slots.firstIndex { $0.id == slot.wrappedValue.id } ?? 0
        HStack(spacing: 12) {
            Circle()
                .fill(Flip7Style.playerColor(for: i))
                .frame(width: 12, height: 12)
            PlayerPickerField("Player \(i + 1)", slot: slot)
            if slots.count > 2 {
                Button {
                    remove(slot.wrappedValue)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundColor(.red)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove Player \(i + 1)")
            }
        }
    }

    // Looks the seat up by id on every access, so a row being torn down after its seat was
    // removed (e.g. a focused field resigning) never writes through a stale index.
    private func binding(for id: PlayerSlot.ID) -> Binding<PlayerSlot> {
        Binding(
            get: { slots.first { $0.id == id } ?? PlayerSlot() },
            set: { newValue in
                if let i = slots.firstIndex(where: { $0.id == id }) { slots[i] = newValue }
            }
        )
    }

    private func remove(_ slot: PlayerSlot) {
        slots.removeAll { $0.id == slot.id }
        if dealerID == slot.id, let first = slots.first {
            dealerID = first.id
        }
    }

    private func save() {
        guard problem == nil else { return }
        let profiles = PlayerSlot.resolve(slots, roster: roster, in: modelContext)
        let game = Flip7Game(players: PlayerRef.seats(for: profiles),
                           targetScore: targetScore,
                           startingDealerIndex: slots.firstIndex { $0.id == dealerID } ?? 0,
                           zeroBonus: zeroBonus)
        modelContext.insert(game)
        onSave?(game.id)
        dismiss()
    }
}

#Preview {
    NewFlip7Game()
        .modelContainer(for: [Flip7Game.self, PersonProfile.self], inMemory: true)
}
