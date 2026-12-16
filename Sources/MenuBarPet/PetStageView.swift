import PetCore
import SwiftUI

final class FloatingEffect: ObservableObject {
    @Published var current: Effect?
    @Published var risen = false
}

/// The pet "room": animated sprite, poops on the floor, floating action effects.
struct PetStageView: View {
    let pet: Pet
    let stage: Stage
    let mood: Mood
    var effect: Effect?
    /// Horizontal nudge used by the mini-game hop.
    var hopOffset: CGFloat = 0

    @StateObject private var fx = FloatingEffect()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .bottom) {
                room
                HStack(spacing: 4) {
                    ForEach(0..<(mood == .dead ? 0 : pet.poops), id: \.self) { _ in
                        SpriteView(sprite: SpriteArt.poop, palette: SpriteArt.poopPalette, pixel: 3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 14)
                .padding(.bottom, 10)

                creature(t: t)
                    .offset(x: hopOffset)
                    .padding(.bottom, 8)

                if mood == .sleeping {
                    sleepZs(t: t)
                }
                if let floating = fx.current {
                    Text(floating.symbol)
                        .font(.system(size: 28))
                        .offset(y: fx.risen ? -110 : -50)
                        .opacity(fx.risen ? 0 : 1)
                }
            }
            .frame(height: 160)
        }
        .onChange(of: effect) { newValue in
            guard let newValue else { return }
            fx.current = newValue
            fx.risen = false
            withAnimation(.easeOut(duration: 1.2)) { fx.risen = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [fx] in
                if fx.current?.id == newValue.id { fx.current = nil }
            }
        }
    }

    private var room: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(
                LinearGradient(
                    colors: mood == .dead
                        ? [Color(hex: 0x3A3F4B), Color(hex: 0x2A2E37)]
                        : mood == .sleeping
                        ? [Color(hex: 0x2B3260), Color(hex: 0x1E2347)]
                        : [Color(hex: 0xDDF1FF), Color(hex: 0xF4FBFF)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(mood == .dead ? Color(hex: 0x23262E) : mood == .sleeping ? Color(hex: 0x171B38) : Color(hex: 0xBFE3C8))
                    .frame(height: 22)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private func creature(t: TimeInterval) -> some View {
        if mood == .dead {
            SpriteView(sprite: SpriteArt.tombstone, palette: SpriteArt.tombstonePalette, pixel: 8)
        } else if stage == .egg {
            // Rock now and then, more often as hatching nears.
            let wobble = sin(t * 9) * (sin(t * 0.9) > 0.6 ? 8 : 0)
            SpriteView(sprite: SpriteArt.egg, palette: SpriteArt.eggPalette(for: pet.species), pixel: 7)
                .rotationEffect(.degrees(wobble), anchor: .bottom)
        } else {
            let sprite = SpriteArt.sprite(for: pet.species, stage: stage)
            let pixel = (8 * SpriteArt.scale(for: stage)).rounded()
            let asleep = mood == .sleeping
            let blink = !asleep && t.truncatingRemainder(dividingBy: 4.2) < 0.15
            let face: Face = asleep ? .asleep : blink ? .blink : (mood == .sad || mood == .sick || mood == .hungry) ? .frown : .normal
            let speed = asleep ? 1.2 : mood == .happy ? 4.0 : 2.5
            let bounce = asleep ? 0 : abs(sin(t * speed)) * (mood == .happy ? 6 : 3)
            let squash = 1 + sin(t * speed * 2) * (asleep ? 0.03 : 0.025)
            SpriteView(sprite: sprite, palette: SpriteArt.palette(for: pet.species), face: face, sick: pet.isSick, pixel: pixel)
                .scaleEffect(x: 2 - squash, y: squash, anchor: .bottom)
                .rotationEffect(.degrees(mood == .sick ? sin(t * 1.5) * 3 : 0), anchor: .bottom)
                .offset(y: -bounce)
        }
    }

    private func sleepZs(t: TimeInterval) -> some View {
        ZStack {
            ForEach(0..<3) { i in
                let phase = (t * 0.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                Text("z")
                    .font(.system(size: 12 + CGFloat(phase) * 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(1 - phase))
                    .offset(x: 40 + CGFloat(phase) * 20, y: -80 - CGFloat(phase) * 40)
            }
        }
    }
}
