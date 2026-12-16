import Testing
import Foundation
@testable import PetCore

final class PetStoreTests {
    let dir: URL

    init() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("PetStoreTests-\(UUID().uuidString)")
    }

    deinit {
        try? FileManager.default.removeItem(at: dir)
    }

    @Test func missingFileLoadsNil() {
        #expect(PetStore(url: dir.appendingPathComponent("pet.json")).load() == nil)
    }

    @Test func roundTrip() throws {
        let store = PetStore(url: dir.appendingPathComponent("nested/pet.json"))
        let t0 = Date(timeIntervalSinceReferenceDate: 800_000_123.456)
        var pet = Pet(name: "Ember", species: .drakelet, at: t0)
        pet.advance(to: pet.hatchesAt.addingTimeInterval(7200))
        pet.feed(at: pet.hatchesAt.addingTimeInterval(7200))

        var dead = Pet(name: "Old", species: .mewkin, at: t0)
        dead.advance(to: t0.addingTimeInterval(86400 * 30))
        let save = SaveData(pet: pet, memorials: [Memorial(pet: dead)])

        try store.save(save)
        let loaded = try #require(store.load())
        #expect(loaded == save)
        #expect(loaded.pet?.lastActionAt[.feed] == pet.lastActionAt[.feed])
        #expect(loaded.memorials.first?.name == "Old")
    }

    @Test func corruptFileIsMovedAside() throws {
        let url = dir.appendingPathComponent("pet.json")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        #expect(PetStore(url: url).load() == nil)
        #expect(FileManager.default.fileExists(atPath: url.appendingPathExtension("corrupt").path))
        #expect(!(FileManager.default.fileExists(atPath: url.path)))
    }

    @Test func offlineDecayAfterReload() throws {
        let store = PetStore(url: dir.appendingPathComponent("pet.json"))
        let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var pet = Pet(name: "Wobble", species: .gloop, at: t0)
        pet.advance(to: pet.hatchesAt)
        try store.save(SaveData(pet: pet))

        // "Relaunch" five hours later.
        var reloaded = try #require(store.load()?.pet)
        reloaded.advance(to: pet.hatchesAt.addingTimeInterval(5 * 3600))
        #expect(reloaded.stats.hunger < 70)
        #expect(reloaded.poops > 0)
    }
}
