import SwiftUI

/// Colours shared by the Flip 7 screens.
enum Flip7Style {
    static let playerColors: [Color] = [
        .red, .yellow, .green, .blue, .orange, .purple, .pink, .teal, .brown, .indigo, .mint, .cyan
    ]

    static func playerColor(for index: Int) -> Color {
        playerColors[index % playerColors.count]
    }

    /// The +2…+10 modifier cards.
    static let modifierColor = Color(red: 0.88, green: 0.62, blue: 0.10)
    /// The ×2 card.
    static let doubleColor = Color(red: 0.86, green: 0.26, blue: 0.52)
    static let flipSevenColor = Color.purple

    static func color(for card: Flip7Card) -> Color {
        switch card {
        case .number: return .secondary
        case .plus: return modifierColor
        case .double: return doubleColor
        }
    }
}

/// A small capsule marking how a player's round ended.
struct Flip7StateTag: View {
    let state: Flip7LineState
    /// Someone else's Flip 7 ended the round, so a player still flipping banks their cards.
    var roundEnded = false

    private var shownState: Flip7LineState {
        state == .flipping && roundEnded ? .stayed : state
    }

    var body: some View {
        Text(title)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(foreground)
            .background(Capsule().fill(background))
    }

    private var title: String {
        if state == .flipping && roundEnded { return "✓ counts" }
        switch state {
        case .flipping: return "flipping"
        case .stayed: return "✓ stayed"
        case .bust: return "BUST"
        case .flipSeven: return "FLIP 7"
        }
    }

    private var foreground: Color {
        switch shownState {
        case .flipping: return .secondary
        case .stayed: return .green
        case .bust: return .red
        case .flipSeven: return Flip7Style.flipSevenColor
        }
    }

    private var background: Color {
        foreground.opacity(0.15)
    }
}
