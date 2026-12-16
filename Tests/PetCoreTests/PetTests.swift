import Testing
import Foundation
@testable import PetCore

struct PetTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    /// Standard rules with night switched off, so results don't depend on the local timezone.
    let rules: PetRules = {
        var r = PetRules.standard
        r.nightStartHour = 0
        r.nightEndHour = 0
        return r
    }()

    func hours(_ h: Double) -> TimeInterval { h * 3600 }

    /// A freshly hatched pet, `lastUpdate` at the moment of hatching.
    func hatched(_ species: Species = .gloop) -> (Pet, Date) {
        var pet = Pet(name: "Test", species: species, at: t0, rules: rules)
        let hatch = pet.hatchesAt
        pet.advance(to: hatch, rules: rules)
        return (pet, hatch)
    }

    // MARK: Life cycle

    @Test func eggDoesNotDecayAndHatches() {
        var pet = Pet(name: "Egg", species: .gloop, at: t0, rules: rules)
        #expect(pet.stage(at: t0, rules: rules) == .egg)
        #expect(pet.mood(at: t0) == .egg)
        let justBefore = pet.hatchesAt.addingTimeInterval(-1)
        pet.advance(to: justBefore, rules: rules)
        #expect(pet.stats == .full)
        #expect(pet.stage(at: pet.hatchesAt, rules: rules) == .baby)
        #expect(pet.age(at: justBefore) == 0)
    }

    @Test func eggTimeIsNotCountedAsDecay() {
        var pet = Pet(name: "Egg", species: .gloop, at: t0, rules: rules)
        let oneHourAfterHatch = pet.hatchesAt.addingTimeInterval(hours(1))
        pet.advance(to: oneHourAfterHatch, rules: rules)
        let expected = 100 - rules.hungerPerHour * Species.gloop.traits.hunger
        #expect(abs((pet.stats.hunger) - (expected)) < 0.001)
    }

    @Test func stagesByAge() {
        let (pet, hatch) = hatched()
        #expect(pet.stage(at: hatch.addingTimeInterval(hours(1)), rules: rules) == .baby)
        #expect(pet.stage(at: hatch.addingTimeInterval(rules.childAge), rules: rules) == .child)
        #expect(pet.stage(at: hatch.addingTimeInterval(rules.adultAge + 1), rules: rules) == .adult)
    }

    @Test func ageFreezesAtDeath() throws {
        var (pet, hatch) = hatched()
        pet.advance(to: hatch.addingTimeInterval(hours(24 * 10)), rules: rules)
        #expect(pet.isDead)
        let died = try #require(pet.diedAt)
        #expect(abs((pet.age(at: died.addingTimeInterval(hours(100)))) - (died.timeIntervalSince(hatch))) < 0.001)
    }

    // MARK: Decay

    @Test func statsDecayOverTime() {
        var (pet, hatch) = hatched(.gloop)
        pet.advance(to: hatch.addingTimeInterval(hours(2)), rules: rules)
        let t = Species.gloop.traits
        #expect(abs((pet.stats.hunger) - (100 - 2 * rules.hungerPerHour * t.hunger)) < 0.01)
        #expect(abs((pet.stats.energy) - (100 - 2 * rules.energyPerHour * t.energy)) < 0.01)
        #expect(abs((pet.stats.hygiene) - (100 - 2 * rules.hygienePerHour * t.hygiene)) < 0.01)
        #expect(pet.stats.health == 100)
        #expect(pet.poops == 0)
        #expect(!(pet.isSick))
    }

    @Test func advanceIsPathIndependentForShortGaps() {
        var (a, hatch) = hatched()
        var b = a
        a.advance(to: hatch.addingTimeInterval(hours(3)), rules: rules)
        for minute in stride(from: 1.0, through: 180, by: 1) {
            b.advance(to: hatch.addingTimeInterval(minute * 60), rules: rules)
        }
        #expect(abs((a.stats.hunger) - (b.stats.hunger)) < 0.01)
        #expect(abs((a.stats.happiness) - (b.stats.happiness)) < 0.01)
        #expect(a.poops == b.poops)
    }

    @Test func clockGoingBackwardsIsIgnored() {
        var (pet, hatch) = hatched()
        pet.advance(to: hatch.addingTimeInterval(hours(1)), rules: rules)
        let snapshot = pet
        pet.advance(to: hatch, rules: rules)
        #expect(pet == snapshot)
    }

    @Test func speciesDecayDifferently() {
        var (gloop, hatch) = hatched(.gloop)
        var (drake, _) = hatched(.drakelet)
        var (mew, _) = hatched(.mewkin)
        let later = hatch.addingTimeInterval(hours(2))
        gloop.advance(to: later, rules: rules)
        drake.advance(to: later, rules: rules)
        mew.advance(to: later, rules: rules)
        #expect(drake.stats.hunger < gloop.stats.hunger, "dragons get hungry faster")
        #expect(gloop.stats.hygiene < mew.stats.hygiene, "gloops get dirty faster than mewkins")
        #expect(mew.stats.energy < drake.stats.energy, "mewkins tire faster")
    }

    @Test func poopAppearsAndDragsHygiene() {
        var (pet, hatch) = hatched()
        pet.advance(to: hatch.addingTimeInterval(hours(rules.poopIntervalHours) + 60), rules: rules)
        #expect(pet.poops == 1)
        let withPoop = pet.stats.hygiene
        var clean = pet
        clean.poops = 0
        pet.advance(to: hatch.addingTimeInterval(hours(rules.poopIntervalHours + 1)), rules: rules)
        clean.advance(to: hatch.addingTimeInterval(hours(rules.poopIntervalHours + 1)), rules: rules)
        #expect(pet.stats.hygiene < clean.stats.hygiene)
        #expect(pet.stats.hygiene < withPoop)
    }

    @Test func poopsAreCapped() {
        var (pet, hatch) = hatched(.drakelet)
        pet.advance(to: hatch.addingTimeInterval(hours(20)), rules: rules)
        #expect(pet.poops <= rules.maxPoops)
    }

    // MARK: Sickness and death

    @Test(arguments: Species.allCases)
    func neglectCausesSicknessThenDeath(species: Species) throws {
        var (pet, hatch) = hatched(species)
        var becameSickAt: Date?
        var date = hatch
        while !pet.isDead && date < hatch.addingTimeInterval(hours(24 * 7)) {
            date = date.addingTimeInterval(600)
            pet.advance(to: date, rules: rules)
            if pet.isSick && becameSickAt == nil { becameSickAt = date }
        }
        let sick = try #require(becameSickAt, "neglected pet should get sick")
        let died = try #require(pet.diedAt, "neglected pet should die within a week")
        #expect(sick < died)
        // Survives a working day of neglect, but not two full days.
        #expect(died.timeIntervalSince(hatch) > hours(10))
        #expect(died.timeIntervalSince(hatch) < hours(48))
        #expect(pet.mood(at: date) == .dead)
        #expect(pet.causeOfDeath != nil)
    }

    @Test func longAbsenceIsSimulatedCheaplyAndKills() {
        var (pet, hatch) = hatched()
        let start = Date()
        pet.advance(to: hatch.addingTimeInterval(hours(24 * 365)), rules: rules)
        #expect(Date().timeIntervalSince(start) < 2, "a year away must not take long to simulate")
        #expect(pet.isDead)
    }

    @Test func deadPetsDoNotChange() {
        var (pet, hatch) = hatched()
        pet.advance(to: hatch.addingTimeInterval(hours(24 * 5)), rules: rules)
        #expect(pet.isDead)
        let corpse = pet
        pet.advance(to: hatch.addingTimeInterval(hours(24 * 6)), rules: rules)
        #expect(pet == corpse)
        #expect(!(pet.feed(at: hatch.addingTimeInterval(hours(24 * 6)), rules: rules).success))
    }

    @Test func sturdyDragonOutlivesMewkin() {
        func lifespan(_ species: Species) -> TimeInterval {
            var (pet, hatch) = hatched(species)
            pet.advance(to: hatch.addingTimeInterval(hours(24 * 7)), rules: rules)
            return pet.age(at: hatch.addingTimeInterval(hours(24 * 7)))
        }
        #expect(lifespan(.drakelet) > lifespan(.mewkin))
    }

    @Test func wellCaredPetStaysHealthy() {
        var (pet, hatch) = hatched(.mewkin)
        var date = hatch
        for _ in 0..<(24 * 4) { // four days, cared for every hour while awake
            date = date.addingTimeInterval(hours(1))
            pet.advance(to: date, rules: rules)
            if pet.isAsleep { continue }
            if pet.stats.hunger < 70 { pet.feed(at: date, rules: rules) }
            if pet.poops > 0 || pet.stats.hygiene < 60 { pet.clean(at: date, rules: rules) }
            if pet.stats.happiness < 70 { pet.play(won: true, at: date, rules: rules) }
            if pet.stats.energy < 30 { pet.toggleSleep(at: date, rules: rules) }
        }
        #expect(!(pet.isDead))
        #expect(!(pet.isSick))
        #expect(pet.stats.health > 90)
        #expect(pet.stage(at: date, rules: rules) == .adult)
        #expect(pet.adultForm == .radiant)
    }

    // MARK: Actions

    @Test func feedRaisesHungerAndHasCooldown() {
        var (pet, hatch) = hatched()
        let now = hatch.addingTimeInterval(hours(4))
        pet.advance(to: now, rules: rules)
        let before = pet.stats.hunger
        #expect(pet.feed(at: now, rules: rules).success)
        #expect(abs((pet.stats.hunger) - (before + rules.feedAmount)) < 0.001)

        guard case .coolingDown = pet.availability(of: .feed, at: now.addingTimeInterval(1), rules: rules) else {
            Issue.record("feed should be cooling down"); return
        }
        #expect(!(pet.feed(at: now.addingTimeInterval(1), rules: rules).success))
        #expect(pet.availability(of: .feed, at: now.addingTimeInterval(rules.cooldowns[.feed]! + 0.1), rules: rules) == .available)
    }

    @Test func overfeedingIsRefused() {
        var (pet, hatch) = hatched()
        let result = pet.feed(at: hatch, rules: rules)
        #expect(!(result.success))
        #expect(pet.stats.hunger == 100)
        #expect(pet.stats.happiness < 100)
    }

    @Test func feedingSpeedsUpDigestion() {
        var (pet, hatch) = hatched()
        let now = hatch.addingTimeInterval(hours(3))
        pet.advance(to: now, rules: rules)
        let before = pet.digestion
        pet.feed(at: now, rules: rules)
        #expect(abs((pet.digestion) - (before + rules.digestionPerMeal)) < 0.0001)
    }

    @Test func playWinVsLose() {
        var (a, hatch) = hatched()
        let now = hatch.addingTimeInterval(hours(5))
        a.advance(to: now, rules: rules)
        var b = a
        a.play(won: true, at: now, rules: rules)
        b.play(won: false, at: now, rules: rules)
        #expect(a.stats.happiness > b.stats.happiness)
        #expect(a.stats.energy == b.stats.energy)
    }

    @Test func cannotPlayWhenExhaustedOrSick() {
        var (pet, hatch) = hatched()
        pet.stats.energy = 5
        #expect(pet.availability(of: .play, at: hatch, rules: rules) == .unavailable("Too tired to play"))
        pet.stats.energy = 80
        pet.isSick = true
        #expect(pet.availability(of: .play, at: hatch, rules: rules) == .unavailable("Too sick to play"))
    }

    @Test func sleepRestoresEnergyAndAutoWakes() {
        var (pet, hatch) = hatched()
        let evening = hatch.addingTimeInterval(hours(8))
        pet.advance(to: evening, rules: rules)
        let tired = pet.stats.energy
        let hungerBefore = pet.stats.hunger
        pet.toggleSleep(at: evening, rules: rules)
        #expect(pet.isAsleep)
        #expect(pet.mood(at: evening) == .sleeping)

        pet.advance(to: evening.addingTimeInterval(hours(1)), rules: rules)
        #expect(abs((pet.stats.energy) - (tired + rules.energyRecoveryPerHour)) < 0.01)
        let sleepingHungerLoss = hungerBefore - pet.stats.hunger
        #expect(abs((sleepingHungerLoss) - (rules.hungerPerHour * Species.gloop.traits.hunger * rules.sleepDecayFactor)) < 0.01)

        pet.advance(to: evening.addingTimeInterval(hours(10)), rules: rules)
        #expect(!(pet.isAsleep), "pet wakes up by itself once fully rested")
    }

    @Test func sleepingPetCannotBeFedButCanBeCleaned() {
        var (pet, hatch) = hatched()
        let now = hatch.addingTimeInterval(hours(4))
        pet.advance(to: now, rules: rules)
        pet.toggleSleep(at: now, rules: rules)
        #expect(pet.availability(of: .feed, at: now, rules: rules) == .unavailable("Test is asleep"))
        #expect(pet.availability(of: .clean, at: now, rules: rules) == .available)
        #expect(pet.availability(of: .sleep, at: now.addingTimeInterval(5), rules: rules) == .available)
    }

    @Test func cleanRemovesPoop() {
        var (pet, hatch) = hatched()
        let now = hatch.addingTimeInterval(hours(7))
        pet.advance(to: now, rules: rules)
        #expect(pet.poops > 0)
        #expect(pet.clean(at: now, rules: rules).success)
        #expect(pet.poops == 0)
        #expect(pet.stats.hygiene == 100)
    }

    @Test func medicineCuresSickness() {
        var (pet, hatch) = hatched()
        pet.isSick = true
        pet.stats.health = 30
        let result = pet.giveMedicine(at: hatch, rules: rules)
        #expect(result.success)
        #expect(!(pet.isSick))
        #expect(pet.stats.health > rules.sickThreshold)
    }

    @Test func medicineWhenHealthyUpsetsPet() {
        var (pet, hatch) = hatched()
        let result = pet.giveMedicine(at: hatch, rules: rules)
        #expect(!(result.success))
        #expect(pet.stats.happiness < 100)
    }

    @Test func eggCannotBeInteractedWith() {
        let pet = Pet(name: "Egg", species: .gloop, at: t0, rules: rules)
        for action in PetAction.allCases {
            #expect(pet.availability(of: action, at: t0, rules: rules) == .unavailable("Still an egg"))
        }
    }

    // MARK: Mood

    @Test func moodPriorities() {
        var (pet, hatch) = hatched()
        #expect(pet.mood(at: hatch) == .happy)
        pet.stats.hunger = 20
        #expect(pet.mood(at: hatch) == .hungry)
        pet.isSick = true
        #expect(pet.mood(at: hatch) == .sick)
        pet.isSick = false
        pet.stats.hunger = 80
        pet.poops = 2
        #expect(pet.mood(at: hatch) == .dirty)
        pet.poops = 0
        pet.stats.energy = 10
        #expect(pet.mood(at: hatch) == .tired)
        pet.stats.energy = 80
        pet.stats.happiness = 10
        #expect(pet.mood(at: hatch) == .sad)
        pet.stats.happiness = 50
        #expect(pet.mood(at: hatch) == .content)
    }

    // MARK: Rules

    @Test func scaledRulesRunFaster() {
        let fast = rules.scaled(by: 60)
        var slow = Pet(name: "A", species: .gloop, at: t0, rules: rules)
        var quick = Pet(name: "B", species: .gloop, at: t0, rules: fast)
        slow.advance(to: slow.hatchesAt.addingTimeInterval(hours(1)), rules: rules)
        quick.advance(to: quick.hatchesAt.addingTimeInterval(60), rules: fast)
        #expect(abs((slow.stats.hunger) - (quick.stats.hunger)) < 0.01)
        #expect(fast.cooldowns == rules.cooldowns)
    }
}
