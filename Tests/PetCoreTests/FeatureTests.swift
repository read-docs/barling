import Foundation
import Testing
@testable import PetCore

/// Personality, adult forms, vacation and night.
struct FeatureTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let rules: PetRules = {
        var r = PetRules.standard
        r.nightStartHour = 0
        r.nightEndHour = 0
        return r
    }()

    func hours(_ h: Double) -> TimeInterval { h * 3600 }

    func hatched(_ species: Species = .gloop, _ personality: Personality = .easygoing, rules: PetRules? = nil) -> (Pet, Date) {
        let rules = rules ?? self.rules
        var pet = Pet(name: "Test", species: species, at: t0, personality: personality, rules: rules)
        pet.advance(to: pet.hatchesAt, rules: rules)
        return (pet, pet.hatchesAt)
    }

    // MARK: Personality

    @Test func greedyGetsHungryFaster() {
        var (calm, hatch) = hatched(.gloop, .easygoing)
        var (greedy, _) = hatched(.gloop, .greedy)
        calm.advance(to: hatch.addingTimeInterval(hours(3)), rules: rules)
        greedy.advance(to: hatch.addingTimeInterval(hours(3)), rules: rules)
        #expect(greedy.stats.hunger < calm.stats.hunger)
    }

    @Test func greedyEnjoysMealsMore() {
        var (calm, hatch) = hatched(.gloop, .easygoing)
        var (greedy, _) = hatched(.gloop, .greedy)
        let now = hatch.addingTimeInterval(hours(4))
        calm.advance(to: now, rules: rules)
        greedy.advance(to: now, rules: rules)
        greedy.stats.happiness = calm.stats.happiness
        calm.feed(at: now, rules: rules)
        greedy.feed(at: now, rules: rules)
        #expect(greedy.stats.happiness > calm.stats.happiness)
    }

    @Test func tidyHatesPoopButStaysClean() {
        var (calm, hatch) = hatched(.gloop, .easygoing)
        var (tidy, _) = hatched(.gloop, .tidy)
        calm.poops = 3
        tidy.poops = 3
        calm.advance(to: hatch.addingTimeInterval(hours(1)), rules: rules)
        tidy.advance(to: hatch.addingTimeInterval(hours(1)), rules: rules)
        #expect(tidy.stats.happiness < calm.stats.happiness)
        #expect(tidy.stats.hygiene > calm.stats.hygiene)
    }

    @Test func clingyLovesPlaytime() {
        var (calm, hatch) = hatched(.gloop, .easygoing)
        var (clingy, _) = hatched(.gloop, .clingy)
        calm.stats.happiness = 40
        clingy.stats.happiness = 40
        calm.play(won: true, at: hatch, rules: rules)
        clingy.play(won: true, at: hatch, rules: rules)
        #expect(clingy.stats.happiness > calm.stats.happiness)
    }

    @Test func cheerfulStaysHappyLonger() {
        var (calm, hatch) = hatched(.gloop, .easygoing)
        var (cheerful, _) = hatched(.gloop, .cheerful)
        calm.advance(to: hatch.addingTimeInterval(hours(4)), rules: rules)
        cheerful.advance(to: hatch.addingTimeInterval(hours(4)), rules: rules)
        #expect(cheerful.stats.happiness > calm.stats.happiness)
    }

    @Test func sleepyTiresFasterAndRecoversFaster() {
        var (calm, hatch) = hatched(.gloop, .easygoing)
        var (sleepy, _) = hatched(.gloop, .sleepy)
        calm.advance(to: hatch.addingTimeInterval(hours(3)), rules: rules)
        sleepy.advance(to: hatch.addingTimeInterval(hours(3)), rules: rules)
        #expect(sleepy.stats.energy < calm.stats.energy)

        calm.stats.energy = 20
        sleepy.stats.energy = 20
        calm.isAsleep = true
        sleepy.isAsleep = true
        calm.advance(to: hatch.addingTimeInterval(hours(4)), rules: rules)
        sleepy.advance(to: hatch.addingTimeInterval(hours(4)), rules: rules)
        #expect(sleepy.stats.energy > calm.stats.energy)
    }

    // MARK: Growing up

    @Test func neglectAccumulatesWhileStatsAreCritical() {
        var (pet, hatch) = hatched()
        pet.stats.hunger = 0
        pet.advance(to: hatch.addingTimeInterval(hours(1)), rules: rules)
        #expect(abs(pet.neglect - 1) < 0.05)
    }

    @Test func noNeglectWhenWellKept() {
        var (pet, hatch) = hatched()
        pet.advance(to: hatch.addingTimeInterval(hours(2)), rules: rules)
        #expect(pet.neglect == 0)
        #expect(pet.projectedForm(rules: rules) == .radiant)
    }

    @Test(arguments: [(0.0, AdultForm.radiant), (3.0, .plain), (20.0, .scruffy)])
    func adultFormDependsOnNeglect(neglect: Double, expected: AdultForm) {
        var (pet, hatch) = hatched()
        pet.neglect = neglect
        // Keep it fed and happy so it survives to adulthood without adding neglect.
        var date = hatch
        while date < hatch.addingTimeInterval(rules.adultAge + 60) {
            date = date.addingTimeInterval(hours(1))
            pet.advance(to: date, rules: rules)
            pet.stats = Stats(hunger: 90, happiness: 90, energy: 90, hygiene: 90, health: pet.stats.health)
            pet.poops = 0
        }
        #expect(pet.stage(at: date, rules: rules) == .adult)
        #expect(pet.adultForm == expected)
    }

    @Test func formIsFixedOnceAdult() {
        var (pet, hatch) = hatched()
        let adult = hatch.addingTimeInterval(rules.adultAge + 60)
        pet.stats = .full
        pet.lastUpdate = adult.addingTimeInterval(-60)
        pet.advance(to: adult, rules: rules)
        #expect(pet.adultForm == .radiant)
        pet.stats.hunger = 0
        pet.advance(to: adult.addingTimeInterval(hours(5)), rules: rules)
        #expect(pet.adultForm == .radiant)
        #expect(pet.neglect == 0, "neglect only counts while growing up")
    }

    // MARK: Vacation

    @Test func vacationSlowsEverythingDown() {
        var (home, hatch) = hatched()
        var (away, _) = hatched()
        #expect(away.toggleVacation(at: hatch, rules: rules).success)
        #expect(away.mood(at: hatch) == .away)
        home.advance(to: hatch.addingTimeInterval(hours(1)), rules: rules)
        away.advance(to: hatch.addingTimeInterval(hours(10)), rules: rules)
        #expect(abs(home.stats.hunger - away.stats.hunger) < 0.01)
    }

    @Test func petSurvivesAMonthAtTheSitter() {
        var (pet, hatch) = hatched(.mewkin)
        pet.toggleVacation(at: hatch, rules: rules)
        pet.advance(to: hatch.addingTimeInterval(hours(24 * 30)), rules: rules)
        #expect(!pet.isDead)
        #expect(pet.poops == 0)
        #expect(pet.stats.hunger >= rules.sitterFloor)
        #expect(pet.neglect == 0)
    }

    @Test func actionsBlockedWhileAwayAndWelcomeHome() {
        var (pet, hatch) = hatched()
        pet.toggleVacation(at: hatch, rules: rules)
        let later = hatch.addingTimeInterval(hours(5))
        #expect(pet.availability(of: .feed, at: later, rules: rules) == .unavailable("Test is at the pet sitter"))
        #expect(pet.availability(of: .vacation, at: later, rules: rules) == .available)
        pet.advance(to: later, rules: rules)
        let before = pet.stats.happiness
        #expect(pet.toggleVacation(at: later, rules: rules).success)
        #expect(!pet.isAway)
        #expect(pet.stats.happiness > before)
    }

    // MARK: Night

    var utcNightRules: PetRules {
        var r = PetRules.standard
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        r.calendar = cal
        return r
    }

    func utc(_ hour: Int) -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = 6; c.day = 1; c.hour = hour
        return utcNightRules.calendar.date(from: c)!
    }

    @Test func isNightWrapsMidnight() {
        let r = utcNightRules
        #expect(r.isNight(utc(23)))
        #expect(r.isNight(utc(3)))
        #expect(!r.isNight(utc(7)))
        #expect(!r.isNight(utc(15)))
    }

    @Test func awakePetsTireFasterAtNight() {
        let r = utcNightRules
        func energyLoss(from hour: Int) -> Double {
            var pet = Pet(name: "N", species: .gloop, at: utc(hour), rules: r)
            pet.hatchesAt = utc(hour)
            pet.advance(to: utc(hour).addingTimeInterval(hours(1)), rules: r)
            return 100 - pet.stats.energy
        }
        #expect(abs(energyLoss(from: 23) - energyLoss(from: 12) * r.nightEnergyFactor) < 0.01)
    }

    @Test func sleepingPetsStayAsleepUntilMorning() {
        let r = utcNightRules
        var pet = Pet(name: "N", species: .gloop, at: utc(21), rules: r)
        pet.hatchesAt = utc(21)
        pet.stats.energy = 60
        pet.isAsleep = true
        pet.advance(to: utc(23).addingTimeInterval(hours(4)), rules: r) // 03:00, energy long since full
        #expect(pet.stats.energy == 100)
        #expect(pet.isAsleep)
        pet.advance(to: utc(23).addingTimeInterval(hours(8)) + 60, rules: r) // just past 07:00
        #expect(!pet.isAsleep)
    }

    // MARK: Old saves

    @Test func oldSavesLoadWithDefaults() throws {
        let json = """
        {"name":"Old","species":"gloop","createdAt":0,"hatchesAt":60,
         "stats":{"hunger":50,"happiness":50,"energy":50,"hygiene":50,"health":50},
         "isAsleep":false,"isSick":false,"poops":1,"digestion":0.5,"lastUpdate":100,"lastActionAt":{}}
        """
        let pet = try JSONDecoder().decode(Pet.self, from: Data(json.utf8))
        #expect(pet.personality == .easygoing)
        #expect(pet.neglect == 0)
        #expect(pet.adultForm == nil)
        #expect(!pet.isAway)
    }
}
