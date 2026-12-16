import PetCore
import SwiftUI

final class GameState: ObservableObject {
    @Published var results: [Bool] = []
    @Published var hop: CGFloat = 0
    @Published var busy = false
    @Published var lastLine = ""
}

/// "Hop Guess": guess which way the pet will hop. Three rounds, win two to win the game.
struct MiniGameView: View {
    @ObservedObject var model: PetViewModel
    let pet: Pet
    let stage: Stage
    let mood: Mood
    /// nil = cancelled, otherwise whether the player won.
    let finish: (Bool?) -> Void

    enum Side { case left, right }
    static let rounds = 3

    @StateObject private var game = GameState()

    private var wins: Int { game.results.filter { $0 }.count }
    private var over: Bool { game.results.count == Self.rounds }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Hop Guess").font(.title3.bold())
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<Self.rounds, id: \.self) { i in
                        Circle()
                            .fill(i < game.results.count ? (game.results[i] ? Color.green : Color.red) : Color.primary.opacity(0.15))
                            .frame(width: 10, height: 10)
                    }
                }
            }
            PetStageView(pet: pet, stage: stage, mood: mood, hopOffset: game.hop)
            Text(over ? (wins >= 2 ? "You win! \(pet.name) loved that." : "\(pet.name) out-hopped you!") :
                    (game.lastLine.isEmpty ? "Which way will \(pet.name) hop?" : game.lastLine))
                .font(.callout)
                .frame(height: 18)
            if over {
                Button {
                    finish(wins >= 2)
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                HStack {
                    Button { guess(.left) } label: {
                        Label("Left", systemImage: "arrow.left").frame(maxWidth: .infinity)
                    }
                    Button { guess(.right) } label: {
                        Label("Right", systemImage: "arrow.right").frame(maxWidth: .infinity)
                    }
                }
                .controlSize(.large)
                .disabled(game.busy)
                Button("Stop playing") { finish(nil) }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
        }
    }

    private func guess(_ side: Side) {
        game.busy = true
        let actual: Side = Bool.random() ? .left : .right
        withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) {
            game.hop = actual == .left ? -80 : 80
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let correct = actual == side
            game.results.append(correct)
            game.lastLine = correct ? "Got it!" : "Nope, it went \(actual == .left ? "left" : "right")."
            withAnimation(.easeInOut(duration: 0.3)) { game.hop = 0 }
            game.busy = false
        }
    }
}
