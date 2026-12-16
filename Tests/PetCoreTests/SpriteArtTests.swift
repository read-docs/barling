import Testing
@testable import PetCore

struct SpriteArtTests {
    @Test(arguments: SpriteArt.all.map(\.0))
    func spriteIsSquareGrid(name: String) {
        let sprite = SpriteArt.all.first { $0.0 == name }!.1
        #expect(sprite.height > 0)
        #expect(sprite.width == sprite.height, "\(name) should be square")
        for (i, row) in sprite.rows.enumerated() {
            #expect(row.count == sprite.width, "\(name) row \(i) has \(row.count) cells")
        }
    }

    @Test(arguments: Species.allCases, Stage.allCases)
    func everyCellHasAColor(species: Species, stage: Stage) {
        let sprite = SpriteArt.sprite(for: species, stage: stage)
        let palette = stage == .egg ? SpriteArt.eggPalette(for: species) : SpriteArt.palette(for: species)
        for row in sprite.rows {
            for cell in row where cell != "." {
                #expect(palette[cell] != nil, "\(species)/\(stage) uses '\(cell)' with no color")
            }
        }
    }

    @Test(arguments: Species.allCases, AdultForm.allCases)
    func adultFormsAreColoredAndHaveEyes(species: Species, form: AdultForm) {
        let sprite = SpriteArt.sprite(for: species, stage: .adult, form: form)
        let palette = SpriteArt.palette(for: species)
        for cell in sprite.rows.joined() where cell != "." {
            #expect(palette[cell] != nil, "\(species)/\(form) uses '\(cell)' with no color")
        }
        #expect(sprite.rows.joined().contains("e"))
    }

    @Test(arguments: Species.allCases)
    func petsHaveEyes(species: Species) {
        for stage in [Stage.baby, .adult] {
            let cells = SpriteArt.sprite(for: species, stage: stage).rows.joined()
            #expect(cells.contains("e"))
        }
    }
}
