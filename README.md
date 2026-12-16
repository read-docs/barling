<img src="assets/icon.svg" width="64" height="64" alt="">

# Menu Bar Pet

A small virtual pet that lives in your macOS menu bar. Hatch an egg, feed it, play with it, put it to bed, clean up after it, and keep it alive. It keeps getting hungry while the app is closed.

<p>
  <img src="docs/screenshots/hatch.png" width="260" alt="Choosing an egg">
  <img src="docs/screenshots/gloop-baby-happy.png" width="260" alt="A happy baby Gloop">
  <img src="docs/screenshots/mewkin-child-dirty.png" width="260" alt="A Mewkin that needs cleaning">
</p>

<p>
  <img src="docs/screenshots/mewkin-radiant.png" width="260" alt="A Radiant adult Mewkin">
  <img src="docs/screenshots/drakelet-radiant.png" width="260" alt="A Radiant adult Drakelet">
  <img src="docs/screenshots/away.png" width="260" alt="A pet away at the pet sitter">
</p>

Menu bar icons (template images, so they follow light and dark menu bars):

<img src="docs/screenshots/menubar-icons.png" width="390" alt="Menu bar icons">

## Requirements

- macOS 13 Ventura or later
- Swift 5.9 or later: either Xcode or just the Command Line Tools (`xcode-select --install`)

## Build and run

```sh
swift build
swift run MenuBarPet
```

The pet shows up in the menu bar (no Dock icon). Click it to open the panel.

Two environment variables help while developing:

| Variable | Effect |
| --- | --- |
| `PET_TIME_SCALE=120` | Runs the life cycle 120× faster (cooldowns stay in real seconds). The panel footer shows a ⏩ marker while this is on. |
| `PET_SAVE_PATH=/tmp/pet.json` | Uses a different save file, so you don't touch your real pet. |

```sh
PET_TIME_SCALE=300 PET_SAVE_PATH=/tmp/pet.json swift run MenuBarPet
```

`swift run MenuBarPet --snapshot <dir>` renders the panel in several states to PNGs and exits. The screenshots in this README come from it.

## Tests

```sh
swift test          # or: scripts/test.sh
```

The tests cover the model in `Sources/PetCore`: decay rates, egg and stage timing, poop, sickness and death, offline catch-up, every action and its cooldown, save/load round-trips, and checks that the sprite grids are well formed. They use Swift Testing, which ships with the Command Line Tools as well as Xcode.

With only the Command Line Tools (Swift 6.4), `swift test` sometimes fails with `plugin for module 'TestingMacros' not found` and passes when you run it again. This is a toolchain bug, not a test failure. `scripts/test.sh` works around it: it uses Xcode's toolchain when Xcode is installed (in a separate `.build-xcode` directory), and otherwise retries on that exact error only.

## Install as an app

```sh
scripts/bundle.sh            # builds build/MenuBarPet.app
scripts/bundle.sh --install  # also copies it to ~/Applications and launches it
```

The script builds a release binary, wraps it in a `.app` with `LSUIElement` set (menu bar only, no Dock icon), renders the app icon from the pixel art, and signs it ad hoc. Notifications and **Launch at login** only work from the installed app; under `swift run` they are greyed out in the ⚙︎ menu.

To uninstall, quit the pet and delete `~/Applications/MenuBarPet.app`. To also delete your pet, remove `~/Library/Application Support/MenuBarPet/`.

## How to play

**Hatching.** Pick a species and a name, then lay the egg. It hatches after a minute. Nothing decays inside the egg. Each pet also gets a random personality (see below).

**Species.** Each one drains its stats at a different rate:

| | Gloop | Mewkin | Drakelet |
| --- | --- | --- | --- |
| | Wobbly jelly blob | Big-eared fluffball | Pocket dragon |
| Hunger | slow (0.8×) | normal | fast (1.4×) |
| Happiness | 0.9× | needy (1.3×) | normal |
| Energy | 0.9× | naps a lot (1.25×) | 0.8× |
| Hygiene | gets grubby (1.5×) | self-grooming (0.6×) | normal |
| Toughness | normal | a bit fragile | shrugs off neglect (1.4×) |

**Personality.** Rolled at hatching and shown under the pet's name. It stacks with the species rates:

| Personality | Effect |
| --- | --- |
| Easygoing | No quirks. |
| Greedy | Gets hungry 30% faster, but meals also cheer it up. |
| Sleepy | Tires 30% faster, recovers 30% faster in bed. |
| Clingy | Gets lonely 35% faster, gets 30% more out of playing. |
| Tidy | Gets dirty 30% slower, but poop upsets it 2.5× as much. |
| Cheerful | Loses happiness 30% slower. |

**Stats.** Hunger (fullness), Happiness, Energy, Hygiene and Health, each 0 to 100. At normal speed a full pet gets hungry in about 9 hours.

**Actions.**

| Action | Effect |
| --- | --- |
| Feed | +25 hunger. Refused if already full, which annoys the pet a little. Meals speed up the next poop. |
| Play | Opens **Hop Guess**: guess which way the pet will hop, best of three. Winning gives +25 happiness, losing still gives +12. Costs energy and a bit of hunger. Not possible when exhausted or sick. |
| Sleep / Wake | Asleep, the pet regains energy and burns hunger and happiness at half speed. It wakes by itself when fully rested. Waking it early makes it grumpy. |
| Clean | Removes poop and restores hygiene. Works while the pet sleeps. |
| Medicine | Cures sickness. Giving it to a healthy pet just upsets it. |

Each action has a short cooldown, shown as a countdown on its button.

**Poop.** One appears roughly every 3 hours (sooner after meals), up to four. Each one drags hygiene and happiness down until you clean it up.

**Health, sickness, death.** Any stat below 15 eats into health. When health drops below 50 the pet gets sick, and sickness keeps hurting until you give medicine. At zero health the pet dies. A completely neglected pet lasts somewhere between half a day and two days, depending on species. Dead pets go to the memorial garden (⚙︎ menu), and you can hatch a new egg.

**Growing up.** Baby for the first 6 hours after hatching, child until 2 days, then adult. While it grows, the panel shows **care stars**. Every hour a stat spends below 15, and every hour it spends sick, counts against it. At adulthood the pet turns into one of three forms with its own sprite:

| Care | Neglect before adulthood | Adult form |
| --- | --- | --- |
| ★★★ | up to 1 stat-hour | **Radiant**: gold crown and sparkles |
| ★★☆ | up to 6 stat-hours | **Plain**: the regular adult |
| ★☆☆ | more than that | **Scruffy**: eye bags, patchy fur, a bandage |

The form is fixed once the pet is an adult.

**Pet sitter.** Going away? Choose **Send to the pet sitter** in the ⚙︎ menu. While away, everything runs at 10% speed, the sitter keeps hunger, happiness, energy and hygiene from falling below 35 and cleans up, and no care is lost. You can't interact with the pet until you click **Bring home**, and it's happier to see you when it gets back. A pet at the sitter can't die.

**Day and night.** The room follows your local clock: dawn, day, dusk and a starry night. Between 22:00 and 07:00 an awake pet tires 50% faster, and a pet put to bed sleeps until morning instead of waking as soon as it's rested.

**Time away.** The pet's state is saved as JSON in `~/Library/Application Support/MenuBarPet/pet.json`, with the time of the last update. On launch the simulation catches up on everything that happened while the app was closed, in one-minute steps, so sickness and death happen at the right moment rather than all at once.

**Notifications** (installed app only) fire when the pet hatches, gets hungry, dirty, tired, lonely or sick, or dies. Each kind fires at most once per 30 minutes. Turn them off in the ⚙︎ menu.

## Project layout

```
Package.swift
Sources/
  PetCore/          Plain Swift model, no UI. Fully unit tested.
    Pet.swift         Stats, decay simulation, actions, mood
    PetRules.swift    Every tunable number in one place
    Species.swift     Species traits, names, life stages
    Personality.swift Personalities and adult forms
    PetStore.swift    JSON save file, memorials
    SpriteArt.swift   Pixel art as character grids + palettes
  MenuBarPet/       SwiftUI app
    MenuBarPetApp.swift   MenuBarExtra, menu bar icon
    PetViewModel.swift    1-second tick, saving, notifications, login item
    PetPopover.swift      Panel screens: pet, hatching, grave, memorials, settings
    PetStageView.swift    Animated pet room
    MiniGameView.swift    Hop Guess
    SpriteRendering.swift Draws sprites in SwiftUI and as menu bar template images
    Snapshot.swift        --snapshot and --icon render modes
Tests/PetCoreTests/
scripts/bundle.sh   Builds the .app
scripts/test.sh     Runs the tests, working around a CLT toolchain flake
```

To rebalance the game, change the numbers in `PetRules.swift` and `Species.traits`, then run `swift test`. A few tests pin down the overall feel (for example, a neglected pet should survive a working day but not two days).

## Troubleshooting

- **`plugin for module 'TestingMacros' not found`** from `swift test`: see [Tests](#tests). Use `scripts/test.sh` or run it again.
- **Odd macro or module errors after switching between Xcode and the Command Line Tools** (for example via `DEVELOPER_DIR`): the build cache is mixed. Run `rm -rf .build` and build again.
- **Why no `@State` in the views?** With the Command Line Tools' macOS 27 SDK, `@State` is a macro whose plugin only ships with Xcode. View-local state lives in small `ObservableObject`s instead, so the app builds with either toolchain.
- **The pet doesn't appear:** with a crowded menu bar macOS hides extra items behind the notch. Quit some other menu bar apps or use a bigger display.
