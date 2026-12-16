import AppKit
import PetCore
import SwiftUI

@main
struct MenuBarPetApp: App {
    @StateObject private var model = PetViewModel()

    init() {
        // Under `swift run` there is no Info.plist with LSUIElement, so hide the Dock icon here too.
        NSApplication.shared.setActivationPolicy(.accessory)
        Snapshot.runIfRequested()
    }

    var body: some Scene {
        MenuBarExtra {
            PetPopover(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    @ObservedObject var model: PetViewModel

    var body: some View {
        HStack(spacing: 2) {
            Image(nsImage: icon)
            if let badge {
                Text(badge)
            }
        }
        .help(model.pet.map { "\($0.name): \(model.mood?.rawValue ?? "")" } ?? "No pet yet")
    }

    private var icon: NSImage {
        guard let pet = model.pet, let stage = model.stage else {
            return MenuBarIcon.image(for: SpriteArt.egg, eyesClosed: false)
        }
        if pet.isDead { return MenuBarIcon.image(for: SpriteArt.tombstone, eyesClosed: false) }
        return MenuBarIcon.image(for: SpriteArt.sprite(for: pet.species, stage: stage, form: pet.adultForm), eyesClosed: pet.isAsleep)
    }

    /// A small mood marker next to the icon, only when something is up.
    private var badge: String? {
        switch model.mood {
        case .hungry: "🍙"
        case .dirty: "💩"
        case .tired: "🥱"
        case .sad: "💧"
        case .sick: "🤒"
        case .sleeping: "💤"
        case .away: "🧳"
        default: nil
        }
    }
}
