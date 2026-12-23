import SwiftUI

/// Placeholder until the score sheet is built.
struct Flip7GameView: View {
    let game: Flip7Game?

    var body: some View {
        Text(game == nil ? "Select a game" : "Flip 7")
            .font(.largeTitle)
    }
}
