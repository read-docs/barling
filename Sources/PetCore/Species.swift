import Foundation

/// How fast each stat drains for a species, relative to the base rates in `PetRules`.
/// `sturdiness` divides health damage: above 1 means the pet shrugs off neglect a bit longer.
public struct SpeciesTraits: Equatable, Sendable {
    public var hunger: Double
    public var happiness: Double
    public var energy: Double
    public var hygiene: Double
    public var sturdiness: Double

    public init(hunger: Double, happiness: Double, energy: Double, hygiene: Double, sturdiness: Double) {
        self.hunger = hunger
        self.happiness = happiness
        self.energy = energy
        self.hygiene = hygiene
        self.sturdiness = sturdiness
    }
}

public enum Species: String, Codable, CaseIterable, Identifiable, Sendable {
    /// A wobbly jelly blob. Easygoing, but gets grubby fast.
    case gloop
    /// A small round cat-thing with big ears. Needs naps and attention, grooms itself.
    case mewkin
    /// A pocket dragon. Always hungry, but tough.
    case drakelet

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gloop: "Gloop"
        case .mewkin: "Mewkin"
        case .drakelet: "Drakelet"
        }
    }

    public var blurb: String {
        switch self {
        case .gloop: "Wobbly jelly blob. Slow to get hungry, quick to get grubby."
        case .mewkin: "Big-eared fluffball. Naps a lot, wants attention, keeps itself clean."
        case .drakelet: "Pocket dragon. Eats constantly, but hard to knock down."
        }
    }

    public var suggestedNames: [String] {
        switch self {
        case .gloop: ["Wobble", "Jellybean", "Squish", "Blorp", "Pudding"]
        case .mewkin: ["Tofu", "Biscuit", "Pebble", "Miso", "Noodle"]
        case .drakelet: ["Cinder", "Ember", "Scorch", "Pyre", "Toast"]
        }
    }

    public var traits: SpeciesTraits {
        switch self {
        case .gloop:
            SpeciesTraits(hunger: 0.8, happiness: 0.9, energy: 0.9, hygiene: 1.5, sturdiness: 1.0)
        case .mewkin:
            SpeciesTraits(hunger: 1.0, happiness: 1.3, energy: 1.25, hygiene: 0.6, sturdiness: 0.9)
        case .drakelet:
            SpeciesTraits(hunger: 1.4, happiness: 1.0, energy: 0.8, hygiene: 1.0, sturdiness: 1.4)
        }
    }
}

public enum Stage: String, Codable, CaseIterable, Sendable {
    case egg, baby, child, adult

    public var displayName: String { rawValue.capitalized }
}
