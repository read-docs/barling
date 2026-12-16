import Foundation

/// A quirk rolled at hatching. It nudges decay rates on top of the species traits,
/// and the UI uses it for flavor text.
public enum Personality: String, Codable, CaseIterable, Sendable {
    case easygoing, greedy, sleepy, clingy, tidy, cheerful

    public var displayName: String { rawValue.capitalized }

    public var blurb: String {
        switch self {
        case .easygoing: "Takes life as it comes."
        case .greedy: "Always thinking about the next snack."
        case .sleepy: "Tires quickly, but sleeps like a log."
        case .clingy: "Gets lonely fast, loves playtime extra."
        case .tidy: "Stays clean, but hates any mess."
        case .cheerful: "Hard to bring down."
        }
    }

    var hunger: Double { self == .greedy ? 1.3 : 1 }
    var happiness: Double {
        switch self {
        case .clingy: 1.35
        case .cheerful: 0.7
        default: 1
        }
    }
    var energy: Double { self == .sleepy ? 1.3 : 1 }
    var energyRecovery: Double { self == .sleepy ? 1.3 : 1 }
    var hygiene: Double { self == .tidy ? 0.7 : 1 }
    /// Multiplies the happiness lost per poop on the floor.
    var poopUnhappiness: Double { self == .tidy ? 2.5 : 1 }
    /// Multiplies the happiness gained from playing.
    var playJoy: Double { self == .clingy ? 1.3 : 1 }
    /// Extra happiness from a meal.
    var mealJoy: Double { self == .greedy ? 5 : 0 }
}

/// What a pet grows into at adulthood, decided by how well it was looked after while growing up.
public enum AdultForm: String, Codable, CaseIterable, Sendable {
    case radiant, plain, scruffy

    public var displayName: String { rawValue.capitalized }

    /// `neglect` is in stat-hours: one stat sitting below the critical threshold for an hour
    /// counts 1, as does an hour of sickness.
    public static func from(neglect: Double, rules: PetRules = .standard) -> AdultForm {
        if neglect <= rules.radiantMaxNeglect { return .radiant }
        if neglect <= rules.plainMaxNeglect { return .plain }
        return .scruffy
    }
}
