# BAD SIGIL

A 3D psychedelic horror tower defense roguelike for Android (portrait, offline, no ads, no purchases).
Install `builds/BadSigil.apk` (arm64, Android 7+).

## The one different thing: you draw the weapon
Towers are idols. Trace your finger from idol to idol and the line itself becomes a blade that cuts whatever crosses it, coloured by the two idols it joins. Close the line into a ring and the shape wakes up: it hurts everything inside, feeds on deaths, opens an eye, and you tap the eye to detonate it. Lines that cross make a crux that keeps bursting. An idol holds two bonds, so every sigil is one unbroken stroke, and you can redraw it mid-wave.

Rings with the right elements inside are **True Sigils**: ten hidden recipes with a second effect when they awaken. You find them by drawing them, and the Grimoire keeps the ones you learn.

| Idol element | As a bond | As a seal |
|---|---|---|
| Gaze | marks for +30% damage | keeps everything marked |
| Maw | bleeds | devours the weak |
| Thorn | cuts deeper | flays twice as hard |
| Tide | slows | drowns, 30% slower |
| Void | yanks back | blinks prey backwards |
| Gold | may bleed ichor | kills inside pay double |

## Two ways to play
- **Descent**: three acts, five waves each. Each act is a fork between two places, and the place sets the road, the rule, the horrors and the boss.
- **Insomnia**: one board, no end. Every third night you take on a delusion that makes it harder and the pot bigger. Wake up between waves and keep all your teeth, or die and lose half.

| Act | Place | Rule of the land | Boss |
|---|---|---|---|
| 1 | The Come-Up | one plain road | The Molar King |
| 1 | The Nursery | a ring drawn around an egg charges twice as fast | Jack, Who Was You |
| 2 | The Peak | two roads that cross | The Watcher |
| 2 | The Drowned Choir | floods: horrors speed up, bonds cut twice as deep | The Angler |
| 3 | The Bad Trip | the road coils around you | Æmeth |
| 3 | The Dead Channel | the road goes in one screen and out of another | The Host |

## Why each system exists
- **Vessels**: seven characters who sit at the end of the road. Each has a passive, a starting deck and a power charged by kills, so each one asks for a different sigil.
- **Twisted horrors**: elites with one gift each. Veiled ones ignore idols until a bond cuts them.
- **Visitations**: once per act something offers a trade, so a run has a story and a gamble.
- **Deck**: 14 idols, 11 rites. Planted idols leave the deck until the next act, so deck size, burning and grafting matter.
- **Ichor**: one resource for planting, feeding, rites and cycling your hand.
- **Double dose**: opt in to a 45% bigger, 20% tougher horde for double teeth and rarer cards.
- **Combo**: every 10th chained kill pays ichor, which rewards bunching the horde for an awakening.
- **Relics and the comedown**: one relic and one choice (heal, graft, burn) between acts.
- **Shears, Husks, Seraphs, Dolls, Leeches, Skips, Veils**: cut bonds, shrug off idols, ignore the road, put idols to sleep, drink seals, jump over bonds, shield the pack. Each breaks a lazy strategy.
- **Teeth**: permanent currency for the Altar (upgrades), Grimoire (cards), vessels (starting decks) and Mirror (sigil inks, world palettes).
- **Depth**: each win unlocks a harder, better-paid descent.
- **Trip intensity**: a photosensitivity control for warping, flashes and colour drift.

## Layout
- `game/` Godot 4.5.1 project. `scripts/sim.gd` is the whole battle as pure logic; `board.gd` draws it; `battle.gd` handles touch and feedback; `main.gd` is menus and flow; `data.gd` holds all content and balance numbers.
- `game/dev/` balance bot, touch-driven flow check, portrait renderer (not shipped in the APK).
- `tools/sculpt.py`, `tools/audio.py`, `tools/logo.py` generate every model, sound and the logo from code.
- `tools/build_apk.sh` builds the APK.

```
# balance bot: runs, altar level 0..1, depth, vessel, use sigils, places (old, new, mix, night)
godot --headless --path game res://dev/bot.tscn -- 20 0.5 0 dropout 1 mix
```

`tools/sideload.keystore` is a public key for sideloaded builds only. Make a private one before any store release.
Fonts: Metal Mania and Chakra Petch, SIL Open Font License.
