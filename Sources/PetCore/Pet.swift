import Foundation

public struct Stats: Codable, Equatable, Sendable {
    /// Fullness: 100 = stuffed, 0 = starving.
    public var hunger: Double
    public var happiness: Double
    public var energy: Double
    public var hygiene: Double
    public var health: Double

    public init(hunger: Double = 100, happiness: Double = 100, energy: Double = 100, hygiene: Double = 100, health: Double = 100) {
        self.hunger = hunger
        self.happiness = happiness
        self.energy = energy
        self.hygiene = hygiene
        self.health = health
    }

    public static let full = Stats()

    mutating func clamp() {
        hunger = hunger.clamped()
        happiness = happiness.clamped()
        energy = energy.clamped()
        hygiene = hygiene.clamped()
        health = health.clamped()
    }
}

extension Double {
    func clamped(_ lo: Double = 0, _ hi: Double = 100) -> Double { Swift.min(hi, Swift.max(lo, self)) }
}

public enum PetAction: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case feed, play, sleep, clean, medicine, vacation
}

public enum Availability: Equatable, Sendable {
    case available
    case coolingDown(TimeInterval)
    case unavailable(String)

    public var isAvailable: Bool { self == .available }
}

public struct ActionResult: Equatable, Sendable {
    public var success: Bool
    public var message: String
}

public enum Mood: String, Sendable {
    case egg, happy, content, hungry, dirty, tired, sad, sick, sleeping, away, dead

    public var needsAttention: Bool {
        switch self {
        case .hungry, .dirty, .tired, .sad, .sick: true
        default: false
        }
    }
}

public enum CauseOfDeath: String, Codable, Sendable {
    case starvation, illness, exhaustion, neglect

    public var phrase: String {
        switch self {
        case .starvation: "starved"
        case .illness: "fell ill and didn't recover"
        case .exhaustion: "collapsed from exhaustion"
        case .neglect: "was neglected"
        }
    }
}

/// The whole pet, as a value. No UI, no I/O: call `advance(to:)` with the current time,
/// then read `stats`, `mood`, `stage`, or call an action.
public struct Pet: Codable, Equatable, Sendable {
    public var name: String
    public var species: Species
    public var createdAt: Date
    public var hatchesAt: Date
    public var stats: Stats
    public var isAsleep: Bool
    public var isSick: Bool
    public var poops: Int
    /// Grows over time and with meals; each whole unit becomes a poop.
    public var digestion: Double
    public var diedAt: Date?
    public var causeOfDeath: CauseOfDeath?
    public var lastUpdate: Date
    public var lastActionAt: [PetAction: Date]
    public var personality: Personality
    /// Stat-hours of neglect accumulated so far; decides the adult form.
    public var neglect: Double
    /// Set once the pet reaches adulthood.
    public var adultForm: AdultForm?
    /// Set while the pet is at the pet sitter.
    public var awaySince: Date?

    public init(name: String, species: Species, at now: Date, personality: Personality = .easygoing, rules: PetRules = .standard) {
        self.name = name
        self.species = species
        self.personality = personality
        neglect = 0
        createdAt = now
        hatchesAt = now.addingTimeInterval(rules.hatchDuration)
        stats = .full
        isAsleep = false
        isSick = false
        poops = 0
        digestion = 0
        lastUpdate = now
        lastActionAt = [:]
    }

    // Fields added after the first release decode with defaults, so old saves keep loading.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        species = try c.decode(Species.self, forKey: .species)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        hatchesAt = try c.decode(Date.self, forKey: .hatchesAt)
        stats = try c.decode(Stats.self, forKey: .stats)
        isAsleep = try c.decode(Bool.self, forKey: .isAsleep)
        isSick = try c.decode(Bool.self, forKey: .isSick)
        poops = try c.decode(Int.self, forKey: .poops)
        digestion = try c.decode(Double.self, forKey: .digestion)
        diedAt = try c.decodeIfPresent(Date.self, forKey: .diedAt)
        causeOfDeath = try c.decodeIfPresent(CauseOfDeath.self, forKey: .causeOfDeath)
        lastUpdate = try c.decode(Date.self, forKey: .lastUpdate)
        lastActionAt = try c.decodeIfPresent([PetAction: Date].self, forKey: .lastActionAt) ?? [:]
        personality = try c.decodeIfPresent(Personality.self, forKey: .personality) ?? .easygoing
        neglect = try c.decodeIfPresent(Double.self, forKey: .neglect) ?? 0
        adultForm = try c.decodeIfPresent(AdultForm.self, forKey: .adultForm)
        awaySince = try c.decodeIfPresent(Date.self, forKey: .awaySince)
    }

    // MARK: Derived state

    public var isAway: Bool { awaySince != nil }

    /// The form the pet is on track for (or has, once adult).
    public func projectedForm(rules: PetRules = .standard) -> AdultForm {
        adultForm ?? AdultForm.from(neglect: neglect, rules: rules)
    }

    public var isDead: Bool { diedAt != nil }

    public func isEgg(at now: Date) -> Bool { !isDead && now < hatchesAt }

    /// Time since hatching (frozen at death). Zero while still an egg.
    public func age(at now: Date) -> TimeInterval {
        let end = diedAt ?? now
        return max(0, end.timeIntervalSince(hatchesAt))
    }

    public func stage(at now: Date, rules: PetRules = .standard) -> Stage {
        if now < hatchesAt && diedAt == nil { return .egg }
        let age = age(at: now)
        if age >= rules.adultAge { return .adult }
        if age >= rules.childAge { return .child }
        return .baby
    }

    public func mood(at now: Date) -> Mood {
        if isDead { return .dead }
        if isEgg(at: now) { return .egg }
        if isAway { return .away }
        if isAsleep { return .sleeping }
        if isSick { return .sick }
        if stats.hunger < 30 { return .hungry }
        if poops >= 2 || stats.hygiene < 30 { return .dirty }
        if stats.energy < 25 { return .tired }
        if stats.happiness < 30 { return .sad }
        let s = stats
        if min(s.hunger, s.happiness, s.energy, s.hygiene, s.health) >= 70 { return .happy }
        return .content
    }

    // MARK: Time

    /// Catches the simulation up to `now`. Safe to call as often as you like.
    /// A clock that moved backwards is ignored rather than rewinding the pet.
    public mutating func advance(to now: Date, rules: PetRules = .standard) {
        guard !isDead, now > lastUpdate else { return }

        // Nothing decays inside the egg.
        var cursor = max(lastUpdate, min(now, hatchesAt))
        let total = now.timeIntervalSince(cursor)
        guard total > 0 else { lastUpdate = now; return }

        let step = max(rules.simulationStep, total / Double(rules.maxSteps))
        while cursor < now {
            let dt = min(step, now.timeIntervalSince(cursor))
            cursor = cursor.addingTimeInterval(dt)
            let pace = isAway ? rules.vacationPace : 1
            tick(hours: dt / 3600 * pace, night: rules.isNight(cursor), rules: rules)
            if adultForm == nil && cursor.timeIntervalSince(hatchesAt) >= rules.adultAge {
                adultForm = AdultForm.from(neglect: neglect, rules: rules)
            }
            if stats.health <= 0 {
                die(at: cursor)
                break
            }
        }
        lastUpdate = now
    }

    private mutating func tick(hours h: Double, night: Bool, rules r: PetRules) {
        let t = species.traits
        let p = personality
        let slow = isAsleep ? r.sleepDecayFactor : 1
        let poopLoad = Double(poops)

        stats.hunger -= r.hungerPerHour * t.hunger * p.hunger * slow * h
        stats.happiness -= (r.happinessPerHour * t.happiness * p.happiness * slow
            + r.happinessPerPoopPerHour * p.poopUnhappiness * poopLoad) * h
        if isAsleep {
            stats.energy += r.energyRecoveryPerHour * p.energyRecovery * h
        } else {
            stats.energy -= r.energyPerHour * t.energy * p.energy * (night ? r.nightEnergyFactor : 1) * h
        }
        stats.hygiene -= (r.hygienePerHour * t.hygiene * p.hygiene + r.hygienePerPoopPerHour * poopLoad) * h

        digestion += h / r.poopIntervalHours * slow
        while digestion >= 1 {
            digestion -= 1
            poops = min(r.maxPoops, poops + 1)
        }
        stats.clamp()

        if isAway {
            stats.hunger = max(stats.hunger, r.sitterFloor)
            stats.happiness = max(stats.happiness, r.sitterFloor)
            stats.energy = max(stats.energy, r.sitterFloor)
            stats.hygiene = max(stats.hygiene, r.sitterFloor)
            poops = 0
        }

        let critical = criticalStats(rules: r).count
        if adultForm == nil {
            neglect += (Double(critical) + (isSick ? 1 : 0)) * h
        }
        var dHealth = 0.0
        if critical > 0 {
            dHealth -= r.healthLossPerCriticalStatPerHour * Double(critical) * h / t.sturdiness
        }
        if isSick {
            dHealth -= r.sicknessHealthLossPerHour * h / t.sturdiness
        }
        if critical == 0 && !isSick {
            dHealth += r.healthRegenPerHour * h
        }
        stats.health += dHealth
        stats.clamp()

        if !isSick && stats.health < r.sickThreshold {
            isSick = true
        }
        if isAsleep && stats.energy >= 100 && !night {
            isAsleep = false
        }
    }

    private func criticalStats(rules: PetRules) -> [KeyPath<Stats, Double>] {
        let paths: [KeyPath<Stats, Double>] = [\.hunger, \.happiness, \.energy, \.hygiene]
        return paths.filter { stats[keyPath: $0] < rules.criticalThreshold }
    }

    private mutating func die(at date: Date) {
        stats.health = 0
        diedAt = date
        isAsleep = false
        if stats.hunger < 15 {
            causeOfDeath = .starvation
        } else if isSick && stats.hygiene >= 15 && stats.energy >= 15 && stats.happiness >= 15 {
            causeOfDeath = .illness
        } else if stats.energy < 15 {
            causeOfDeath = .exhaustion
        } else {
            causeOfDeath = .neglect
        }
    }

    // MARK: Actions

    public func availability(of action: PetAction, at now: Date, rules: PetRules = .standard) -> Availability {
        if isDead { return .unavailable("\(name) has passed on") }
        if isEgg(at: now) { return .unavailable("Still an egg") }
        if isAway && action != .vacation { return .unavailable("\(name) is at the pet sitter") }
        if isAsleep && action != .sleep && action != .clean && action != .vacation {
            return .unavailable("\(name) is asleep")
        }
        switch action {
        case .play:
            if isSick { return .unavailable("Too sick to play") }
            if stats.energy < rules.minEnergyToPlay { return .unavailable("Too tired to play") }
        default:
            break
        }
        if let last = lastActionAt[action], let cooldown = rules.cooldowns[action] {
            let remaining = cooldown - now.timeIntervalSince(last)
            if remaining > 0 { return .coolingDown(remaining) }
        }
        return .available
    }

    @discardableResult
    public mutating func feed(at now: Date, rules: PetRules = .standard) -> ActionResult {
        advance(to: now, rules: rules)
        if let blocked = blocked(.feed, at: now, rules: rules) { return blocked }
        lastActionAt[.feed] = now
        if stats.hunger >= 95 {
            stats.happiness = (stats.happiness - 3).clamped()
            return ActionResult(success: false, message: "\(name) is too full!")
        }
        stats.hunger = (stats.hunger + rules.feedAmount).clamped()
        stats.happiness = (stats.happiness + personality.mealJoy).clamped()
        digestion += rules.digestionPerMeal
        return ActionResult(success: true, message: "Nom nom!")
    }

    /// `won` is the result of the play mini-game; losing still cheers the pet up a little.
    @discardableResult
    public mutating func play(won: Bool, at now: Date, rules: PetRules = .standard) -> ActionResult {
        advance(to: now, rules: rules)
        if let blocked = blocked(.play, at: now, rules: rules) { return blocked }
        lastActionAt[.play] = now
        stats.happiness += (won ? rules.playWinHappiness : rules.playLoseHappiness) * personality.playJoy
        stats.energy -= rules.playEnergyCost
        stats.hunger -= rules.playHungerCost
        stats.clamp()
        return ActionResult(success: true, message: won ? "\(name) had a blast!" : "Close one! \(name) still had fun.")
    }

    @discardableResult
    public mutating func toggleSleep(at now: Date, rules: PetRules = .standard) -> ActionResult {
        advance(to: now, rules: rules)
        if let blocked = blocked(.sleep, at: now, rules: rules) { return blocked }
        lastActionAt[.sleep] = now
        isAsleep.toggle()
        if !isAsleep && stats.energy < 50 {
            stats.happiness = (stats.happiness - 5).clamped()
            return ActionResult(success: true, message: "\(name) woke up grumpy.")
        }
        return ActionResult(success: true, message: isAsleep ? "Sweet dreams, \(name)." : "Good morning!")
    }

    @discardableResult
    public mutating func clean(at now: Date, rules: PetRules = .standard) -> ActionResult {
        advance(to: now, rules: rules)
        if let blocked = blocked(.clean, at: now, rules: rules) { return blocked }
        lastActionAt[.clean] = now
        if poops == 0 && stats.hygiene >= 95 {
            return ActionResult(success: false, message: "Already sparkling.")
        }
        let hadPoop = poops > 0
        poops = 0
        stats.hygiene = 100
        stats.happiness = (stats.happiness + 3).clamped()
        return ActionResult(success: true, message: hadPoop ? "All cleaned up!" : "Squeaky clean!")
    }

    @discardableResult
    public mutating func giveMedicine(at now: Date, rules: PetRules = .standard) -> ActionResult {
        advance(to: now, rules: rules)
        if let blocked = blocked(.medicine, at: now, rules: rules) { return blocked }
        lastActionAt[.medicine] = now
        guard isSick else {
            stats.happiness = (stats.happiness - 8).clamped()
            return ActionResult(success: false, message: "Yuck! \(name) isn't sick.")
        }
        isSick = false
        stats.health = max(stats.health + rules.medicineHealing, rules.sickThreshold + 5).clamped()
        return ActionResult(success: true, message: "\(name) feels better!")
    }

    /// Sends the pet to the pet sitter (everything slows to `vacationPace`), or brings it home.
    @discardableResult
    public mutating func toggleVacation(at now: Date, rules: PetRules = .standard) -> ActionResult {
        advance(to: now, rules: rules)
        if let blocked = blocked(.vacation, at: now, rules: rules) { return blocked }
        lastActionAt[.vacation] = now
        if isAway {
            awaySince = nil
            stats.happiness = (stats.happiness + rules.welcomeHomeHappiness).clamped()
            return ActionResult(success: true, message: "\(name) missed you!")
        }
        awaySince = now
        isAsleep = false
        return ActionResult(success: true, message: "\(name) is off to the pet sitter.")
    }

    private func blocked(_ action: PetAction, at now: Date, rules: PetRules) -> ActionResult? {
        switch availability(of: action, at: now, rules: rules) {
        case .available: nil
        case .coolingDown: ActionResult(success: false, message: "Give \(name) a moment.")
        case .unavailable(let reason): ActionResult(success: false, message: reason)
        }
    }
}
