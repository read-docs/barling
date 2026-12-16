import AppKit
import Combine
import PetCore
import ServiceManagement
import SwiftUI
import UserNotifications

/// A short floating emoji shown over the pet after an action.
struct Effect: Equatable, Identifiable {
    let id = UUID()
    let symbol: String
}

@MainActor
final class PetViewModel: ObservableObject {
    @Published private(set) var pet: Pet?
    @Published private(set) var memorials: [Memorial] = []
    @Published private(set) var now = Date()
    @Published private(set) var message: String?
    @Published private(set) var effect: Effect?
    @Published var notificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: "notificationsEnabled")
            if notificationsEnabled { Notifier.requestPermission() }
        }
    }

    let rules: PetRules
    let timeScale: Double
    private let store: PetStore
    private var timer: Timer?
    private var lastSave = Date.distantPast
    private var lastMood: Mood?
    private var lastNotified: [Mood: Date] = [:]
    private var messageClear: DispatchWorkItem?

    /// A static model for snapshots: no timer, no disk.
    init(snapshotOf pet: Pet?, memorials: [Memorial] = [], at now: Date) {
        timeScale = 1
        rules = .standard
        store = PetStore(url: URL(fileURLWithPath: "/dev/null"))
        notificationsEnabled = false
        self.pet = pet
        self.memorials = memorials
        self.now = now
    }

    func showForSnapshot(message: String) { self.message = message }

    init() {
        let scale = Double(ProcessInfo.processInfo.environment["PET_TIME_SCALE"] ?? "") ?? 1
        timeScale = scale
        rules = PetRules.standard.scaled(by: scale)
        if let path = ProcessInfo.processInfo.environment["PET_SAVE_PATH"] {
            store = PetStore(url: URL(fileURLWithPath: path))
        } else {
            store = PetStore(url: PetStore.defaultURL())
        }
        notificationsEnabled = UserDefaults.standard.object(forKey: "notificationsEnabled") as? Bool ?? true

        if let saved = store.load() {
            pet = saved.pet
            memorials = saved.memorials
        }
        tick()
        lastMood = pet?.mood(at: now)

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.save() }
        }
        if notificationsEnabled { Notifier.requestPermission() }
    }

    // MARK: Derived

    var mood: Mood? { pet?.mood(at: now) }
    var stage: Stage? { pet?.stage(at: now, rules: rules) }

    func availability(_ action: PetAction) -> Availability {
        pet?.availability(of: action, at: now, rules: rules) ?? .unavailable("No pet")
    }

    // MARK: Time

    func tick() {
        now = Date()
        guard var pet else { return }
        pet.advance(to: now, rules: rules)
        self.pet = pet
        handleMoodChange()
        if now.timeIntervalSince(lastSave) > 30 { save() }
    }

    private func handleMoodChange() {
        guard let pet, let mood = mood, mood != lastMood else { return }
        defer { lastMood = mood }
        guard notificationsEnabled else { return }
        if lastMood == .egg && mood != .egg {
            notify(mood, "\(pet.name) hatched!", "Say hello to your new \(pet.species.displayName).")
            return
        }
        switch mood {
        case .hungry: notify(mood, "\(pet.name) is hungry", "A snack would go a long way.")
        case .dirty: notify(mood, "\(pet.name) needs a clean-up", "Things are getting messy.")
        case .sick: notify(mood, "\(pet.name) is sick!", "Medicine, please.")
        case .tired: notify(mood, "\(pet.name) is exhausted", "Time for a nap.")
        case .sad: notify(mood, "\(pet.name) is lonely", "Come play for a minute?")
        case .dead: notify(mood, "\(pet.name) has passed on", "Visit the menu bar to say goodbye.")
        default: break
        }
    }

    private func notify(_ mood: Mood, _ title: String, _ body: String) {
        // At most one alert per mood per 30 minutes.
        if let last = lastNotified[mood], now.timeIntervalSince(last) < 1800 { return }
        lastNotified[mood] = now
        Notifier.send(title: title, body: body)
    }

    // MARK: Actions

    func feed() { act(effect: "🍙") { $0.feed(at: $1, rules: $2) } }
    func play(won: Bool) { act(effect: won ? "🎉" : "💛") { $0.play(won: won, at: $1, rules: $2) } }
    func toggleSleep() {
        let asleep = pet?.isAsleep ?? false
        act(effect: asleep ? "☀️" : "💤") { $0.toggleSleep(at: $1, rules: $2) }
    }
    func clean() { act(effect: "🫧") { $0.clean(at: $1, rules: $2) } }
    func toggleVacation() {
        let away = pet?.isAway ?? false
        act(effect: away ? "🏠" : "🧳") { $0.toggleVacation(at: $1, rules: $2) }
    }
    func medicine() { act(effect: "💊") { $0.giveMedicine(at: $1, rules: $2) } }

    private func act(effect symbol: String, _ body: (inout Pet, Date, PetRules) -> ActionResult) {
        guard var pet else { return }
        now = Date()
        let result = body(&pet, now, rules)
        self.pet = pet
        show(result.message)
        if result.success { effect = Effect(symbol: symbol) }
        handleMoodChange()
        save()
    }

    private func show(_ text: String) {
        message = text
        messageClear?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.message = nil }
        messageClear = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    // MARK: Life cycle

    func layEgg(species: Species, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        now = Date()
        pet = Pet(
            name: trimmed.isEmpty ? species.suggestedNames[0] : String(trimmed.prefix(16)),
            species: species, at: now,
            personality: Personality.allCases.randomElement() ?? .easygoing,
            rules: rules
        )
        lastMood = .egg
        save()
    }

    /// Moves a dead pet to the memorial list and clears the slot for a new egg.
    func sayGoodbye() {
        guard let pet, pet.isDead else { return }
        memorials.insert(Memorial(pet: pet, rules: rules), at: 0)
        self.pet = nil
        lastMood = nil
        save()
    }

    /// Gives a living pet away (no memorial) so a new one can be hatched.
    func release() {
        pet = nil
        lastMood = nil
        save()
    }

    func save() {
        lastSave = Date()
        do {
            try store.save(SaveData(pet: pet, memorials: memorials))
        } catch {
            NSLog("MenuBarPet: failed to save: \(error)")
        }
    }
}

/// Notifications and login items need a real .app bundle; under `swift run` they are skipped.
enum AppBundle {
    static var isBundled: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }
}

enum Notifier {
    static func requestPermission() {
        guard AppBundle.isBundled else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func send(title: String, body: String) {
        guard AppBundle.isBundled else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

enum LoginItem {
    static var isEnabled: Bool {
        AppBundle.isBundled && SMAppService.mainApp.status == .enabled
    }

    static func set(_ enabled: Bool) throws {
        guard AppBundle.isBundled else { return }
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
