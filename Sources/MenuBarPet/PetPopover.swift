import PetCore
import SwiftUI

// View-local state lives in small ObservableObjects instead of `@State`: with the Command Line
// Tools' macOS 27 SDK, `@State` is a macro whose plugin only ships with Xcode, and this keeps
// `swift build` working on either toolchain.

final class PopoverState: ObservableObject {
    @Published var playing = false
    @Published var showingMemorials = false
}

struct PetPopover: View {
    @ObservedObject var model: PetViewModel
    @StateObject private var ui = PopoverState()

    var body: some View {
        VStack(spacing: 12) {
            if ui.showingMemorials {
                MemorialsView(memorials: model.memorials) { ui.showingMemorials = false }
            } else if let pet = model.pet, let stage = model.stage, let mood = model.mood {
                if pet.isDead {
                    GraveView(model: model, pet: pet)
                } else if ui.playing {
                    MiniGameView(model: model, pet: pet, stage: stage, mood: mood) { won in
                        ui.playing = false
                        if let won { model.play(won: won) }
                    }
                } else {
                    PetMainView(model: model, pet: pet, stage: stage, mood: mood, startGame: { ui.playing = true })
                }
            } else {
                HatchView(model: model)
            }
            Divider()
            FooterView(model: model, showMemorials: { ui.showingMemorials = true })
        }
        .padding(14)
        .frame(width: 310)
    }
}

// MARK: - Main pet screen

struct PetMainView: View {
    @ObservedObject var model: PetViewModel
    let pet: Pet
    let stage: Stage
    let mood: Mood
    let startGame: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            header
            PetStageView(pet: pet, stage: stage, mood: mood, effect: model.effect)
            Text(model.message ?? moodLine)
                .font(.callout)
                .foregroundStyle(model.message == nil ? .secondary : .primary)
                .frame(height: 18)
                .animation(.default, value: model.message)
            if stage == .egg {
                hatchProgress
            } else if pet.isAway {
                stats.opacity(0.5)
                Button(action: model.toggleVacation) {
                    Label("Bring \(pet.name) home", systemImage: "house.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!model.availability(.vacation).isAvailable)
            } else {
                stats
                actions
            }
        }
    }

    private var stageLabel: String { stage.displayName }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(pet.name).font(.title2.bold())
                Text("\(pet.species.displayName) · \(stageLabel)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                if stage != .egg {
                    Label(formatAge(pet.age(at: model.now)), systemImage: "birthday.cake")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if stage != .egg {
                HStack(spacing: 10) {
                    Label(pet.personality.displayName, systemImage: "theatermasks.fill")
                        .help(pet.personality.blurb)
                    if stage == .adult {
                        Label("\(pet.projectedForm(rules: model.rules).displayName) form", systemImage: "sparkles")
                            .help(formHelp)
                    } else {
                        careStars
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private var careStars: some View {
        let stars: Int
        switch pet.projectedForm(rules: model.rules) {
        case .radiant: stars = 3
        case .plain: stars = 2
        case .scruffy: stars = 1
        }
        return HStack(spacing: 1) {
            Text("Care")
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .foregroundStyle(i < stars ? Color.yellow : Color.secondary)
            }
        }
        .help("How well \(pet.name) is looked after while growing up. It decides what \(pet.name) becomes as an adult: 3 stars Radiant, 2 Plain, 1 Scruffy. Letting any stat drop very low, or leaving it sick, costs stars.")
    }

    private var formHelp: String {
        switch pet.projectedForm(rules: model.rules) {
        case .radiant: "Raised with great care."
        case .plain: "Raised with a few rough patches."
        case .scruffy: "Had a rough childhood."
        }
    }

    private var hatchProgress: some View {
        let total = pet.hatchesAt.timeIntervalSince(pet.createdAt)
        let done = model.now.timeIntervalSince(pet.createdAt)
        return VStack(spacing: 4) {
            ProgressView(value: min(1, max(0, done / max(total, 1))))
            Text("Hatching in \(formatCountdown(pet.hatchesAt.timeIntervalSince(model.now)))…")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var moodLine: String {
        if let quirk = personalityLine { return quirk }
        if mood == .happy || mood == .content, model.rules.isNight(model.now) {
            return "It's late. \(pet.name) is yawning."
        }
        return switch mood {
        case .egg: "Something is moving inside…"
        case .happy: "\(pet.name) is happy!"
        case .content: "\(pet.name) is doing fine."
        case .hungry: "\(pet.name) is hungry."
        case .dirty: "\(pet.name) needs cleaning."
        case .tired: "\(pet.name) can barely keep its eyes open."
        case .sad: "\(pet.name) is lonely. Play with it!"
        case .sick: "\(pet.name) is sick. Medicine!"
        case .sleeping: "Shh… \(pet.name) is sleeping."
        case .away: "\(pet.name) is at the pet sitter. Time passes slowly there."
        case .dead: "\(pet.name) has passed on."
        }
    }

    private var personalityLine: String? {
        switch (pet.personality, mood) {
        case (.greedy, .hungry): "\(pet.name) is STARVING. (It ate not long ago.)"
        case (.greedy, .happy): "\(pet.name) is happy, but could go for a snack."
        case (.sleepy, .tired): "\(pet.name) is already half asleep."
        case (.sleepy, .sleeping): "\(pet.name) is snoring softly."
        case (.clingy, .sad): "\(pet.name) is sulking. You've been ignoring it."
        case (.clingy, .happy): "\(pet.name) wants to stay by your side."
        case (.tidy, .dirty): "\(pet.name) is horrified by the mess."
        case (.cheerful, .content): "\(pet.name) is humming to itself."
        case (.cheerful, .happy): "\(pet.name) is bouncing with joy!"
        default: nil
        }
    }

    private var stats: some View {
        VStack(spacing: 6) {
            StatBar(label: "Hunger", icon: "fork.knife", value: pet.stats.hunger, tint: .orange)
            StatBar(label: "Happiness", icon: "heart.fill", value: pet.stats.happiness, tint: .pink)
            StatBar(label: "Energy", icon: "bolt.fill", value: pet.stats.energy, tint: .yellow)
            StatBar(label: "Hygiene", icon: "drop.fill", value: pet.stats.hygiene, tint: .cyan)
            StatBar(label: "Health", icon: "cross.case.fill", value: pet.stats.health, tint: pet.isSick ? .green : .red)
        }
    }

    private var actions: some View {
        HStack(spacing: 6) {
            ActionButton(title: "Feed", icon: "fork.knife", availability: model.availability(.feed), action: model.feed)
            ActionButton(title: "Play", icon: "gamecontroller.fill", availability: model.availability(.play), action: startGame)
            ActionButton(title: pet.isAsleep ? "Wake" : "Sleep", icon: pet.isAsleep ? "sun.max.fill" : "moon.zzz.fill",
                         availability: model.availability(.sleep), action: model.toggleSleep)
            ActionButton(title: "Clean", icon: "sparkles", availability: model.availability(.clean), action: model.clean)
            ActionButton(title: "Medicine", icon: "pills.fill", availability: model.availability(.medicine), action: model.medicine)
        }
    }
}

struct StatBar: View {
    let label: String
    let icon: String
    let value: Double
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .frame(width: 16)
                .foregroundStyle(tint)
            Text(label)
                .font(.caption)
                .frame(width: 62, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))
                    Capsule()
                        .fill(value < 20 ? Color.red : tint)
                        .frame(width: max(4, geo.size.width * value / 100))
                }
            }
            .frame(height: 8)
            Text("\(Int(value.rounded()))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 26, alignment: .trailing)
        }
        .help("\(label): \(Int(value.rounded()))/100")
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let availability: Availability
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack {
                    Image(systemName: icon).font(.system(size: 16))
                    if case .coolingDown(let remaining) = availability {
                        Text("\(Int(remaining.rounded(.up)))")
                            .font(.caption2.bold())
                            .padding(3)
                            .background(Circle().fill(.thinMaterial))
                            .offset(x: 12, y: -8)
                    }
                }
                .frame(height: 20)
                Text(title).font(.caption2).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(TileButtonStyle())
        .disabled(!availability.isAvailable)
        .help(helpText)
    }

    private var helpText: String {
        switch availability {
        case .available: title
        case .coolingDown(let s): "\(title) again in \(Int(s.rounded(.up)))s"
        case .unavailable(let reason): reason
        }
    }
}

struct TileButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color.primary : Color.secondary.opacity(0.6))
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.2 : isEnabled ? 0.1 : 0.04))
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

// MARK: - Hatching

final class HatchState: ObservableObject {
    @Published var species: Species = .gloop
    @Published var name = Species.gloop.suggestedNames.randomElement() ?? "Wobble"
}

struct HatchView: View {
    @ObservedObject var model: PetViewModel
    @StateObject private var ui = HatchState()

    var body: some View {
        VStack(spacing: 12) {
            Text("Choose an egg").font(.title2.bold())
            HStack(spacing: 8) {
                ForEach(Species.allCases) { s in
                    Button {
                        ui.species = s
                        ui.name = s.suggestedNames.randomElement() ?? ui.name
                    } label: {
                        VStack(spacing: 4) {
                            SpriteView(sprite: SpriteArt.sprite(for: s, stage: .adult), palette: SpriteArt.palette(for: s), pixel: 4)
                            Text(s.displayName).font(.caption.bold())
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(ui.species == s ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(ui.species == s ? Color.accentColor : .clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(ui.species.blurb)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(height: 36)
            HStack {
                TextField("Name", text: $ui.name)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(hatch)
                Button {
                    ui.name = ui.species.suggestedNames.filter { $0 != ui.name }.randomElement() ?? ui.name
                } label: {
                    Image(systemName: "dice")
                }
                .help("Suggest a name")
            }
            Button(action: hatch) {
                Label("Lay egg", systemImage: "oval.portrait.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private func hatch() {
        model.layEgg(species: ui.species, name: ui.name)
    }
}

// MARK: - Death

struct GraveView: View {
    @ObservedObject var model: PetViewModel
    let pet: Pet

    var body: some View {
        VStack(spacing: 10) {
            PetStageView(pet: pet, stage: pet.stage(at: model.now, rules: model.rules), mood: .dead)
            Text("Rest well, \(pet.name)").font(.title3.bold())
            Text("\(pet.name) \(pet.causeOfDeath?.phrase ?? "passed on") at \(formatAge(pet.age(at: model.now))) old.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                model.sayGoodbye()
            } label: {
                Label("Say goodbye & find a new egg", systemImage: "oval.portrait").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

struct MemorialsView: View {
    let memorials: [Memorial]
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Memorial garden").font(.title3.bold())
                Spacer()
                Button("Back", action: done)
            }
            if memorials.isEmpty {
                Text("No pets have passed on yet.").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(memorials) { m in
                            HStack(spacing: 10) {
                                SpriteView(sprite: SpriteArt.sprite(for: m.species, stage: m.stage == .egg ? .baby : m.stage, form: m.form),
                                           palette: SpriteArt.palette(for: m.species), face: .asleep, ghost: true, pixel: 2)
                                VStack(alignment: .leading) {
                                    Text("\(m.name) the \(m.species.displayName)").font(.callout.bold())
                                    Text(memorialLine(m))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 240)
            }
        }
    }
}

// MARK: - Footer

final class FooterState: ObservableObject {
    @Published var launchAtLogin = LoginItem.isEnabled
    @Published var confirmRelease = false
}

struct FooterView: View {
    @ObservedObject var model: PetViewModel
    let showMemorials: () -> Void
    @StateObject private var ui = FooterState()

    var body: some View {
        HStack {
            Menu {
                Toggle("Notifications", isOn: $model.notificationsEnabled)
                    .disabled(!AppBundle.isBundled)
                Toggle("Launch at login", isOn: Binding(
                    get: { ui.launchAtLogin },
                    set: { newValue in
                        try? LoginItem.set(newValue)
                        ui.launchAtLogin = LoginItem.isEnabled
                    }
                ))
                .disabled(!AppBundle.isBundled)
                if !AppBundle.isBundled {
                    Text("Install the .app to enable these")
                }
                Divider()
                Button("Memorial garden (\(model.memorials.count))", action: showMemorials)
                if let pet = model.pet, !pet.isDead {
                    if model.stage != .egg {
                        Button(pet.isAway ? "Bring \(pet.name) home" : "Send \(pet.name) to the pet sitter", action: model.toggleVacation)
                            .disabled(!model.availability(.vacation).isAvailable)
                    }
                    Button("Release \(pet.name)…") { ui.confirmRelease = true }
                }
            } label: {
                Image(systemName: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            if model.timeScale != 1 {
                Text("⏩ \(Int(model.timeScale))× time")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .alert("Release \(model.pet?.name ?? "your pet")?", isPresented: $ui.confirmRelease) {
            Button("Release", role: .destructive) { model.release() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It will wander off to live in the wild. You can then hatch a new egg.")
        }
    }
}

// MARK: - Formatting

func memorialLine(_ m: Memorial) -> String {
    var parts: [String] = []
    if let p = m.personality { parts.append(p.displayName) }
    if m.stage == .adult, let form = m.form { parts.append("\(form.displayName) adult") } else { parts.append(m.stage.displayName) }
    return "\(parts.joined(separator: " ")), \(formatAge(m.age)). \(m.cause.phrase.capitalizedFirst)."
}

func formatAge(_ seconds: TimeInterval) -> String {
    let minutes = Int(seconds / 60)
    let days = minutes / 1440, hours = (minutes % 1440) / 60, mins = minutes % 60
    if days > 0 { return "\(days)d \(hours)h" }
    if hours > 0 { return "\(hours)h \(mins)m" }
    if mins > 0 { return "\(mins)m" }
    return "<1m"
}

func formatCountdown(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    return s >= 60 ? "\(s / 60)m \(s % 60)s" : "\(s)s"
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
