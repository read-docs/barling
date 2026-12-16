import AppKit
import PetCore
import SwiftUI

/// `MenuBarPet --snapshot <dir>` renders the popover in a few states to PNGs and exits.
/// Used for the README screenshots and for eyeballing the art without clicking around.
@MainActor
enum Snapshot {
    static func runIfRequested() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--icon"), i + 1 < args.count {
            renderAppIcon(to: URL(fileURLWithPath: args[i + 1]))
            exit(0)
        }
        guard let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count else { return }
        let dir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let t0 = Date()
        func pet(_ species: Species, _ name: String, hoursOld: Double, _ tweak: (inout Pet) -> Void = { _ in }) -> Pet {
            let born = t0.addingTimeInterval(-hoursOld * 3600 - PetRules.standard.hatchDuration)
            var p = Pet(name: name, species: species, at: born)
            p.lastUpdate = t0
            tweak(&p)
            return p
        }

        var scenes: [(String, PetViewModel)] = []
        scenes.append(("hatch", PetViewModel(snapshotOf: nil, at: t0)))
        scenes.append(("egg", PetViewModel(snapshotOf: Pet(name: "Cinder", species: .drakelet, at: t0.addingTimeInterval(-20)), at: t0)))
        let happy = PetViewModel(snapshotOf: pet(.gloop, "Wobble", hoursOld: 2) { $0.stats = Stats(hunger: 88, happiness: 92, energy: 80, hygiene: 95, health: 100) }, at: t0)
        scenes.append(("gloop-baby-happy", happy))
        scenes.append(("mewkin-child-dirty", PetViewModel(snapshotOf: pet(.mewkin, "Tofu", hoursOld: 20) {
            $0.stats = Stats(hunger: 55, happiness: 48, energy: 62, hygiene: 22, health: 90)
            $0.poops = 3
        }, at: t0)))
        scenes.append(("drakelet-adult-sick", PetViewModel(snapshotOf: pet(.drakelet, "Cinder", hoursOld: 80) {
            $0.stats = Stats(hunger: 25, happiness: 30, energy: 40, hygiene: 60, health: 38)
            $0.isSick = true
        }, at: t0)))
        scenes.append(("gloop-adult-asleep", PetViewModel(snapshotOf: pet(.gloop, "Pudding", hoursOld: 60) {
            $0.stats = Stats(hunger: 70, happiness: 75, energy: 35, hygiene: 80, health: 100)
            $0.isAsleep = true
        }, at: t0)))
        let full = Stats(hunger: 85, happiness: 90, energy: 80, hygiene: 90, health: 100)
        for species in Species.allCases {
            for form in [AdultForm.radiant, .scruffy] {
                let name = species.suggestedNames[form == .radiant ? 1 : 2]
                scenes.append(("\(species.rawValue)-\(form.rawValue)", PetViewModel(snapshotOf: pet(species, name, hoursOld: 72) {
                    $0.stats = full
                    $0.adultForm = form
                    $0.personality = form == .radiant ? .cheerful : .sleepy
                }, at: t0)))
            }
        }
        scenes.append(("away", PetViewModel(snapshotOf: pet(.mewkin, "Miso", hoursOld: 10) {
            $0.stats = full
            $0.awaySince = t0
            $0.personality = .clingy
        }, at: t0)))
        var deadPet = pet(.mewkin, "Biscuit", hoursOld: 30)
        deadPet.advance(to: t0.addingTimeInterval(86400 * 3))
        scenes.append(("dead", PetViewModel(snapshotOf: deadPet, at: t0.addingTimeInterval(86400 * 3))))

        DayPhase.override = .day
        for (name, model) in scenes {
            render(PetPopover(model: model), to: dir.appendingPathComponent("\(name).png"))
        }
        for phase in [DayPhase.dawn, .dusk, .night] {
            DayPhase.override = phase
            render(PetStageView(pet: happy.pet!, stage: .baby, mood: .happy).frame(width: 282).padding(8),
                   to: dir.appendingPathComponent("room-\(phase).png"))
        }
        DayPhase.override = nil

        // Menu bar icons, magnified.
        var icons: [NSImage] = []
        for species in Species.allCases {
            for stage in [Stage.baby, .adult] {
                icons.append(MenuBarIcon.image(for: SpriteArt.sprite(for: species, stage: stage), eyesClosed: false))
            }
        }
        icons.append(MenuBarIcon.image(for: SpriteArt.egg, eyesClosed: false))
        icons.append(MenuBarIcon.image(for: SpriteArt.tombstone, eyesClosed: false))
        render(
            HStack(spacing: 12) {
                ForEach(icons.indices, id: \.self) { i in
                    Image(nsImage: icons[i]).renderingMode(.template).resizable().interpolation(.none)
                        .foregroundStyle(.black).frame(width: 36, height: 36)
                }
            }
            .padding(10)
            .background(Color.white),
            to: dir.appendingPathComponent("menubar-icons.png")
        )
        print("Wrote snapshots to \(dir.path)")
        exit(0)
    }

    /// A 1024pt app icon: the adult Gloop on a rounded tile.
    static func renderAppIcon(to url: URL) {
        let icon = ZStack {
            RoundedRectangle(cornerRadius: 225, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xBFE6FF), Color(hex: 0xE9F7FF)], startPoint: .top, endPoint: .bottom))
                .frame(width: 824, height: 824)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color(hex: 0xA9DDB8)).frame(height: 190)
                }
                .clipShape(RoundedRectangle(cornerRadius: 225, style: .continuous))
            SpriteView(sprite: SpriteArt.gloopAdult, palette: SpriteArt.palette(for: .gloop), pixel: 38)
                .offset(y: 20)
        }
        .frame(width: 1024, height: 1024)
        render(icon, to: url, opaque: false)
    }

    private static func render<V: View>(_ view: V, to url: URL, opaque: Bool = true) {
        let host = NSHostingView(rootView: view.background(opaque ? Color(nsColor: .windowBackgroundColor) : .clear))
        host.frame.size = host.fittingSize
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = opaque
        window.backgroundColor = .clear
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
