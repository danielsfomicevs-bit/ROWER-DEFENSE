extends Node
## All game content and balance numbers live here.
enum {GAZE, MAW, THORN, TIDE, VOID, GOLD, WILD}
const EL_NAME := ["GAZE", "MAW", "THORN", "TIDE", "VOID", "GOLD", "BONE"]
const EL_COL := [Color("7dff3a"), Color("ff3b2a"), Color("ff2f9e"), Color("35e6e6"), Color("9a5cff"), Color("ffd92e"), Color("f4e2bd")]
const EL_BOND := ["marks: +30% damage taken", "bleeds the crosser", "cuts 60% deeper", "slows the crosser", "yanks the crosser back", "may bleed ichor", "no effect, just reach"]
const EL_SEAL := ["All inside stay marked", "Devours the weak (<14% HP)", "Flays twice as hard", "Drowns: 30% slower", "Blinks prey backwards", "Kills inside pay double", "Weak, but still hungry"]
const SEAL_NAME := {3: "TRIAD", 4: "CROSS", 5: "PENTACLE", 6: "HEXAGRAM", 7: "HEPTAGRAM"}
const RAR_COL := [Color("c9b8dd"), Color("35e6e6"), Color("ffb01f")]

## kind idol: dmg cd rng pow (pow = what the idol pours into bonds and seals)
const CARDS := {
	"gazer": {n="GAZER", kind="idol", el=GAZE, cost=3, rar=0, dmg=11.0, cd=0.85, rng=3.3, pow=9.0, d="Stares one horror to death from range."},
	"gnasher": {n="GNASHER", kind="idol", el=MAW, cost=4, rar=0, dmg=16.0, cd=1.0, rng=1.75, pow=12.0, d="Bites everything close. Plant it on a bend."},
	"thorn": {n="THORN SAINT", kind="idol", el=THORN, cost=4, rar=0, dmg=7.0, cd=1.1, rng=3.0, pow=11.0, d="Spits 3 piercing spines."},
	"bell": {n="DROWNED BELL", kind="idol", el=TIDE, cost=3, rar=0, dmg=6.0, cd=1.9, rng=2.5, pow=7.0, d="Tolls. All in reach are hurt and slowed."},
	"hollow": {n="HOLLOW", kind="idol", el=VOID, cost=5, rar=1, dmg=20.0, cd=2.6, rng=4.6, pow=12.0, d="Lobs a tiny abyss that drags horrors together."},
	"midas": {n="MOLAR SAINT", kind="idol", el=GOLD, cost=3, rar=1, dmg=0.0, cd=6.0, rng=0.0, pow=6.0, d="Weeps 1 ichor every 6s while a wave runs."},
	"nail": {n="NAIL", kind="idol", el=WILD, cost=1, rar=0, dmg=0.0, cd=9.0, rng=0.0, pow=6.0, d="Does nothing alone. Cheap corner for big sigils. +50% bond reach."},
	"argus": {n="THOUSAND-EYE", kind="idol", el=GAZE, cost=6, rar=2, dmg=15.0, cd=1.0, rng=3.2, pow=15.0, d="Its glare leaps between 5 horrors.", lock=110},
	"brood": {n="BROOD PIT", kind="idol", el=MAW, cost=5, rar=1, dmg=34.0, cd=3.6, rng=9.0, pow=13.0, d="Births an imp that runs the road backwards and bursts.", lock=70},
	"rot": {n="ROT BLOOM", kind="idol", el=THORN, cost=4, rar=1, dmg=4.0, cd=0.8, rng=2.2, pow=10.0, d="Stacks poison on all in reach, forever deeper.", lock=70},
	"scream": {n="SCREAM", kind="rite", el=GAZE, cost=2, rar=0, r=1.9, dmg=12.0, d="Stuns horrors in the area for 2s."},
	"molarfall": {n="MOLARFALL", kind="rite", el=GOLD, cost=4, rar=0, r=1.7, dmg=48.0, d="A tooth the size of a house lands on them."},
	"rewind": {n="REWIND", kind="rite", el=VOID, cost=3, rar=1, r=2.0, dmg=0.0, d="Entropy runs backwards: horrors in the area walk back for 3s."},
	"bloodlet": {n="BLOODLETTING", kind="rite", el=MAW, cost=0, rar=0, r=0.0, dmg=0.0, d="Lose 1 sanity. Gain 5 ichor."},
	"frenzy": {n="FRENZY", kind="rite", el=THORN, cost=2, rar=1, r=2.4, dmg=0.0, d="Idols in the area act twice as fast for 8s."},
	"ignite": {n="IGNITE", kind="rite", el=MAW, cost=3, rar=1, r=0.0, dmg=0.0, d="All your bonds cut 3x as deep for 6s.", lock=60},
	"falsegod": {n="FALSE GOD", kind="rite", el=GOLD, cost=4, rar=2, r=0.0, dmg=0.0, d="Every seal is instantly ready to awaken.", lock=120},
	"lullaby": {n="LULLABY", kind="rite", el=TIDE, cost=3, rar=1, r=0.0, dmg=0.0, d="Recover 2 sanity. Burns away until next descent.", exhaust=true, lock=60},
}
const RELICS := {
	"eyelid": {n="EXTRA EYELID", d="Idols reach 20% further."},
	"thread": {n="RED THREAD", d="Bonds cut 40% deeper."},
	"finger": {n="SIXTH FINGER", d="Hold 1 more card."},
	"milktooth": {n="MILK TEETH", d="Earn 30% more teeth this run."},
	"weepink": {n="WEEPING INK", d="Every bond also slows."},
	"blackmass": {n="BLACK MASS", d="Seals charge 35% faster."},
	"cruxnail": {n="CRUX NAIL", d="Where bonds cross, bursts hit 2x."},
	"openvein": {n="OPEN VEIN", d="+1 ichor every 5s during waves."},
	"lidless": {n="LIDLESS", d="Idols have 18% chance to hit for 2.5x."},
	"worm": {n="WORM'S PATIENCE", d="Bonds stretch 35% further."},
	"skull": {n="SECOND SKULL", d="Once, wake back up with 6 sanity."},
	"halo": {n="GLASS HALO", d="Idols deal +50%. Max sanity -5."},
	"echo": {n="ECHO CHAMBER", d="The first card of each wave is free."},
	"pentacle": {n="FIFTH POINT", d="Seals of 5+ points hit twice as hard."},
}
## hp spd dmg(sanity) val(ichor) r(scale)
const FOES := {
	"grub": {n="GRUB", hp=26.0, spd=1.05, bite=1, val=1.0, s=0.95, d="Meat. Comes in lines."},
	"skitter": {n="SKITTER", hp=13.0, spd=2.0, bite=1, val=0.5, s=0.8, d="Fast, frail, many."},
	"bloat": {n="BLOAT", hp=130.0, spd=0.68, bite=3, val=3.0, s=0.95, d="Slow wall of meat."},
	"moth": {n="SERAPH", hp=32.0, spd=1.0, bite=1, val=1.2, s=0.8, fly=true, d="Ignores the road. Flies straight at the Dreamer."},
	"mother": {n="MOTHER", hp=95.0, spd=0.72, bite=2, val=1.8, s=0.95, d="Bursts into 4 skitters."},
	"cantor": {n="CANTOR", hp=60.0, spd=0.9, bite=2, val=2.0, s=0.85, d="Heals everything near it."},
	"shears": {n="SHEARS", hp=62.0, spd=1.25, bite=2, val=2.0, s=0.9, d="Severs each bond it crosses for 4s."},
	"husk": {n="HUSK", hp=80.0, spd=0.8, bite=2, val=2.0, s=0.95, armor=7.0, d="Shell shrugs off idols. Bonds and seals ignore it."},
	"molar": {n="THE MOLAR KING", hp=900.0, spd=0.5, bite=10, val=12.0, s=1.0, boss=true, d="Stomps idols numb. Sheds grubs."},
	"watcher": {n="THE WATCHER", hp=1500.0, spd=0.48, bite=10, val=14.0, s=1.0, boss=true, d="Petrifies the idols nearest to it."},
	"emeth": {n="ÆMETH, THE BAD TRIP", hp=2700.0, spd=0.52, bite=20, val=20.0, s=1.05, boss=true, d="Snaps bonds. Refuses to stay dead."},
}
const ACTS := [
	{n="THE COME-UP", boss="molar", sub="It's just starting to kick in."},
	{n="THE PEAK", boss="watcher", sub="Two roads. One of them isn't real."},
	{n="THE BAD TRIP", boss="emeth", sub="You are in the middle of it now."}]
const WAVES := 5
const VESSELS := {
	"dropout": {n="THE DROPOUT", cost=0, d="Balanced. Kills inside seals charge them faster.", model="gazer", mods={charge=0.15},
		deck=["gazer", "gazer", "gazer", "gnasher", "gnasher", "thorn", "bell", "nail", "nail", "scream", "molarfall"]},
	"butcher": {n="THE BUTCHER", cost=120, d="Idols hit 15% harder, but bonds cut 20% less.", model="gnasher", mods={dmg=0.15, bond=-0.2},
		deck=["gnasher", "gnasher", "gnasher", "gnasher", "bell", "bell", "gazer", "nail", "frenzy", "bloodlet", "molarfall"]},
	"weaver": {n="THE WEAVER", cost=160, d="Bonds cut 45% deeper and reach further. Idols hit 25% softer.", model="nail", mods={bond=0.45, blen=0.15, dmg=-0.25},
		deck=["nail", "nail", "nail", "nail", "thorn", "thorn", "gnasher", "gazer", "bell", "gazer", "rewind"]},
	"prophet": {n="THE FALSE PROPHET", cost=220, d="Starts each descent with +5 ichor. Max sanity 14.", model="midas", mods={start=5, sanity=-6},
		deck=["midas", "midas", "hollow", "hollow", "gazer", "gazer", "nail", "nail", "scream", "bloodlet"]},
}
const ALTAR := {
	"start": {n="OPEN WOUND", d="+2 starting ichor", max=5, cost=22, mul=1.55, mod="start", v=2},
	"skull": {n="THICK SKULL", d="+2 max sanity", max=5, cost=22, mul=1.55, mod="sanity", v=2},
	"idol": {n="FED IDOLS", d="+6% idol damage", max=8, cost=26, mul=1.42, mod="dmg", v=0.06},
	"ink": {n="SHARPER INK", d="+7% bond damage", max=8, cost=26, mul=1.42, mod="bond", v=0.07},
	"seal": {n="RESTLESS SEALS", d="Seals charge 7% faster", max=5, cost=30, mul=1.5, mod="charge", v=0.07},
	"reach": {n="LONG THREAD", d="+6% bond reach", max=4, cost=30, mul=1.6, mod="blen", v=0.06},
	"reroll": {n="THIRD EYE", d="+1 reroll per run", max=3, cost=45, mul=1.9, mod="reroll", v=1},
	"grave": {n="GRAVE ROBBER", d="+10% teeth earned", max=5, cost=40, mul=1.6, mod="teeth", v=0.1},
	"choice": {n="FORKED TONGUE", d="Choose from 4 cards, not 3", max=1, cost=180, mul=1.0, mod="choice", v=1},
	"relic": {n="BORN CURSED", d="Begin every run with a relic", max=1, cost=260, mul=1.0, mod="relic", v=1},
}
## ink: how your sigils look.  a,b = colours, p = pattern
const INKS := {
	"raw": {n="RAW NERVE", a="35e6e6", b="ffffff", p=0, cost=0},
	"acid": {n="ACID SPIT", a="7dff3a", b="f6ff9a", p=1, cost=35},
	"vein": {n="OPEN VEIN", a="ff2318", b="ff9d2e", p=2, cost=35},
	"static": {n="DEAD CHANNEL", a="f2f2ff", b="7a35e6", p=3, cost=60},
	"oil": {n="OIL SLICK", a="ff2f9e", b="35e6e6", p=4, cost=90},
	"godhead": {n="GODHEAD", a="ffd92e", b="ff2f9e", p=5, cost=-1, omen="win1"},
}
## vision: the palette the world hallucinates in
const VISIONS := {
	"bruise": {n="BRUISE", c=["160a2b", "4a1e78", "0f8f8f", "ff7a14"], cost=0},
	"mold": {n="BLACK MOLD", c=["06160f", "14603c", "7dff3a", "7a35e6"], cost=50},
	"meat": {n="MEAT CATHEDRAL", c=["1d0409", "7a1024", "ff3b2a", "f4c08a"], cost=50},
	"candy": {n="ROTTEN CANDY", c=["2a0424", "c4125f", "9dff1f", "5a1ea8"], cost=80},
	"void": {n="LAST CHANNEL", c=["050505", "26262e", "e8e8ff", "ff2f9e"], cost=-1, omen="depth3"},
}
## omens: stat, target, teeth
const OMENS := {
	"seal1": {n="FIRST CIRCLE", d="Close your first seal", s="seals", t=1, r=15},
	"wake10": {n="LIGHT SLEEPER", d="Awaken 10 seals", s="awakens", t=10, r=25},
	"kill500": {n="MEAT GRINDER", d="Kill 500 horrors", s="kills", t=500, r=30},
	"penta": {n="FIVE POINTS", d="Close a seal of 5 or more idols", s="best_seal", t=5, r=40},
	"combo40": {n="MASS HYSTERIA", d="Reach a 40 kill combo", s="best_combo", t=40, r=35},
	"act2": {n="STILL PEAKING", d="Reach The Peak", s="best_act", t=2, r=30},
	"act3": {n="NO WAY DOWN", d="Reach The Bad Trip", s="best_act", t=3, r=50},
	"crux": {n="CROSSROADS", d="Kill 100 horrors with crossed bonds", s="crux_kills", t=100, r=45},
	"dose10": {n="HEAVY USER", d="Survive 10 double doses", s="doses", t=10, r=50},
	"win1": {n="SOBER", d="Survive a run. Unlocks GODHEAD ink", s="wins", t=1, r=100},
	"depth3": {n="LOWER", d="Survive depth 3. Unlocks LAST CHANNEL vision", s="best_depth_won", t=3, r=150},
	"kill5000": {n="UNGOVERNABLE", d="Kill 5000 horrors", s="kills", t=5000, r=200},
}
func seal_name(n: int) -> String: return SEAL_NAME.get(n, "%d-GRAM" % n)
func up_name(c: Dictionary) -> String: return CARDS[c.id].n + ("+" if c.up else "")
