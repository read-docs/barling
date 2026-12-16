import Foundation

/// Every tunable number in the simulation. Rates are per real hour, stats run 0...100.
public struct PetRules: Equatable, Sendable {
    // Life cycle (durations are measured from hatching, except `hatchDuration`).
    public var hatchDuration: TimeInterval = 60
    public var childAge: TimeInterval = 6 * 3600
    public var adultAge: TimeInterval = 48 * 3600

    // Decay
    public var hungerPerHour = 8.0
    public var happinessPerHour = 6.0
    public var energyPerHour = 6.0
    public var energyRecoveryPerHour = 20.0
    public var hygienePerHour = 4.0
    /// Sleeping pets burn hunger and happiness at this fraction of the awake rate.
    public var sleepDecayFactor = 0.5

    // Poop
    public var poopIntervalHours = 3.0
    public var digestionPerMeal = 0.3
    public var maxPoops = 4
    public var hygienePerPoopPerHour = 5.0
    public var happinessPerPoopPerHour = 2.0

    // Health
    public var criticalThreshold = 15.0
    public var healthLossPerCriticalStatPerHour = 5.0
    public var sicknessHealthLossPerHour = 3.0
    public var healthRegenPerHour = 2.0
    public var sickThreshold = 50.0

    // Growing up: neglect (stat-hours below critical, plus hours sick) before adulthood
    public var radiantMaxNeglect = 1.0
    public var plainMaxNeglect = 6.0

    // Vacation: everything runs at this fraction of normal speed while at the pet sitter.
    public var vacationPace = 0.1
    public var welcomeHomeHappiness = 15.0
    /// The sitter keeps hunger, happiness, energy and hygiene at least this high, and cleans up.
    public var sitterFloor = 35.0

    // Night (local time). Awake pets tire faster at night, and sleeping pets stay asleep until morning.
    public var nightStartHour = 22
    public var nightEndHour = 7
    public var nightEnergyFactor = 1.5
    public var calendar = Calendar.current

    // Actions
    public var feedAmount = 25.0
    public var playWinHappiness = 25.0
    public var playLoseHappiness = 12.0
    public var playEnergyCost = 12.0
    public var playHungerCost = 4.0
    public var minEnergyToPlay = 10.0
    public var medicineHealing = 30.0
    public var cooldowns: [PetAction: TimeInterval] = [
        .feed: 4, .play: 6, .sleep: 2, .clean: 3, .medicine: 20, .vacation: 2,
    ]

    /// Simulation step used when catching up on elapsed time. Long gaps use bigger steps
    /// so a month away still costs at most ~`maxSteps` iterations.
    public var simulationStep: TimeInterval = 60
    public var maxSteps = 20_000

    public init() {}

    public func isNight(_ date: Date) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return nightStartHour > nightEndHour
            ? hour >= nightStartHour || hour < nightEndHour
            : hour >= nightStartHour && hour < nightEndHour
    }

    public static let standard = PetRules()

    /// Speeds the whole life cycle up by `factor` (decay rates up, durations down).
    /// Cooldowns stay in real seconds. Handy for demos: `PET_TIME_SCALE=120 swift run`.
    public func scaled(by factor: Double) -> PetRules {
        guard factor > 0, factor != 1 else { return self }
        var r = self
        r.hatchDuration /= factor
        r.childAge /= factor
        r.adultAge /= factor
        r.hungerPerHour *= factor
        r.happinessPerHour *= factor
        r.energyPerHour *= factor
        r.energyRecoveryPerHour *= factor
        r.hygienePerHour *= factor
        r.poopIntervalHours /= factor
        r.hygienePerPoopPerHour *= factor
        r.happinessPerPoopPerHour *= factor
        r.healthLossPerCriticalStatPerHour *= factor
        r.sicknessHealthLossPerHour *= factor
        r.healthRegenPerHour *= factor
        r.radiantMaxNeglect /= factor
        r.plainMaxNeglect /= factor
        r.simulationStep = max(1, r.simulationStep / factor)
        return r
    }
}
