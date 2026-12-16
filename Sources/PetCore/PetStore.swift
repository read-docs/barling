import Foundation

/// A pet that has passed on, kept for the memorial list.
public struct Memorial: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var species: Species
    public var age: TimeInterval
    public var stage: Stage
    public var diedAt: Date
    public var cause: CauseOfDeath
    public var personality: Personality?
    public var form: AdultForm?

    public init(pet: Pet, rules: PetRules = .standard) {
        id = UUID()
        name = pet.name
        species = pet.species
        let died = pet.diedAt ?? pet.lastUpdate
        age = pet.age(at: died)
        stage = pet.stage(at: died, rules: rules)
        diedAt = died
        cause = pet.causeOfDeath ?? .neglect
        personality = pet.personality
        form = pet.adultForm
    }
}

/// Everything that gets written to disk.
public struct SaveData: Codable, Equatable, Sendable {
    public var version: Int
    public var pet: Pet?
    public var memorials: [Memorial]

    public init(pet: Pet? = nil, memorials: [Memorial] = []) {
        version = 1
        self.pet = pet
        self.memorials = memorials
    }
}

/// Reads and writes `SaveData` as JSON at a file URL.
public struct PetStore: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `~/Library/Application Support/MenuBarPet/pet.json`
    public static func defaultURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("MenuBarPet", isDirectory: true).appendingPathComponent("pet.json")
    }

    /// Returns nil when there is no save yet. A corrupt file is moved aside (`pet.json.corrupt`)
    /// so the user can start over without losing the evidence.
    public func load() -> SaveData? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(SaveData.self, from: data)
        } catch {
            let aside = url.appendingPathExtension("corrupt")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return nil
        }
    }

    public func save(_ save: SaveData) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(save).write(to: url, options: .atomic)
    }
}
