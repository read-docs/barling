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
            let phase = DayPhase.current(at: context.date)
            ZStack(alignment: .bottom) {
                room(phase)
                if phase == .night || mood == .sleeping || mood == .dead {
                    stars(t: t)
                }
                if pet.adultForm == .radiant && stage == .adult && mood != .dead && mood != .away {
                    sparkles(t: t)
                }
                HStack(spacing: 4) {
                    ForEach(0..<(mood == .dead ? 0 : pet.poops), id: \.self) { _ in
                        SpriteView(sprite: SpriteArt.poop, palette: SpriteArt.poopPalette, pixel: 3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 14)
                .padding(.bottom, 10)

                if mood == .away {
                    awaySign
                } else {
                    creature(t: t)
                        .offset(x: hopOffset)
                        .padding(.bottom, 8)
                }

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

    private func room(_ phase: DayPhase) -> some View {
        // Sleeping pets get the lights turned off, whatever the time.
        let (sky, floor): ([UInt32], UInt32) = mood == .dead
            ? ([0x3A3F4B, 0x2A2E37], 0x23262E)
            : mood == .sleeping ? ([0x2B3260, 0x1E2347], 0x171B38)
            : (phase.sky, phase.floor)
        return RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(LinearGradient(colors: sky.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color(hex: floor)).frame(height: 22)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private static let starPositions: [(CGFloat, CGFloat)] = [
        (-120, -130), (-80, -105), (-30, -138), (25, -118), (70, -140), (115, -112), (-100, -80), (95, -85),
    ]

    private func stars(t: TimeInterval) -> some View {
        ZStack {
            ForEach(Self.starPositions.indices, id: \.self) { i in
                let (x, y) = Self.starPositions[i]
                Rectangle()
                    .fill(Color.white.opacity(0.4 + 0.4 * abs(sin(t * 0.8 + Double(i)))))
                    .frame(width: i % 3 == 0 ? 3 : 2, height: i % 3 == 0 ? 3 : 2)
                    .offset(x: x, y: y)
            }
        }
    }

    private func sparkles(t: TimeInterval) -> some View {
        ZStack {
            ForEach(0..<5) { i in
                let cycle = (t * 0.6 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
                let angle = Double(i) * 1.3 + floor(t * 0.6 + Double(i) * 0.37)
                Image(systemName: "sparkle")
                    .font(.system(size: 9 + CGFloat(i % 3) * 3))
                    .foregroundStyle(Color(hex: 0xFFC93C).opacity(sin(cycle * .pi)))
                    .offset(x: CGFloat(cos(angle)) * 80, y: -70 + CGFloat(sin(angle)) * 45)
            }
        }
    }

    private var awaySign: some View {
        VStack(spacing: 6) {
            Text("🧳").font(.system(size: 44))
            Text("Gone to the pet sitter")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(0.8)))
                .foregroundStyle(Color(hex: 0x24405A))
        }
        .padding(.bottom, 30)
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
            let sprite = SpriteArt.sprite(for: pet.species, stage: stage, form: pet.adultForm)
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

/// The room's sky follows the local clock.
enum DayPhase: Equatable {
    case dawn, day, dusk, night

    /// Lets `--snapshot` render a fixed time of day.
    @MainActor static var override: DayPhase?

    @MainActor static func current(at date: Date) -> DayPhase {
        if let override { return override }
        switch Calendar.current.component(.hour, from: date) {
        case 6..<8: return .dawn
        case 8..<18: return .day
        case 18..<22: return .dusk
        default: return .night
        }
    }

    var sky: [UInt32] {
        switch self {
        case .dawn: [0xFFD6C2, 0xFFF1E0]
        case .day: [0xDDF1FF, 0xF4FBFF]
        case .dusk: [0xF7A982, 0xFBD3B0]
        case .night: [0x3A4C88, 0x5468A6]
        }
    }

    var floor: UInt32 {
        switch self {
        case .dawn: 0xC8DDB0
        case .day: 0xBFE3C8
        case .dusk: 0xB9C493
        case .night: 0x2C4A4A
        }
    }
}
