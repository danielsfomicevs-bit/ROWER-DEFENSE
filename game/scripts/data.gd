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
	"undertow": {n="UNDERTOW", kind="idol", el=TIDE, cost=5, rar=1, dmg=17.0, cd=4.2, rng=9.0, pow=12.0, d="Sends a wave up the road. It drags every horror it hits backwards.", lock=80},
	"swallow": {n="THE SWALLOW", kind="idol", el=VOID, cost=6, rar=2, dmg=45.0, cd=7.5, rng=2.8, pow=14.0, d="Swallows the leading horror and spits it out at the start of the road.", lock=130},
	"jackpot": {n="ONE-ARMED GOD", kind="idol", el=GOLD, cost=4, rar=1, dmg=20.0, cd=1.15, rng=3.1, pow=9.0, d="Every hit rolls between nothing and triple. A jackpot hits for 6x and pays 1 ichor."},
	"sub": {n="SUBWOOFER", kind="idol", el=WILD, cost=3, rar=1, dmg=0.0, cd=0.8, rng=0.0, pow=9.0, d="Does not attack. Idols bonded to it act 40% faster."},
	"scream": {n="SCREAM", kind="rite", el=GAZE, cost=2, rar=0, r=1.9, dmg=12.0, d="Stuns horrors in the area for 2s."},
	"molarfall": {n="MOLARFALL", kind="rite", el=GOLD, cost=4, rar=0, r=1.7, dmg=48.0, d="A tooth the size of a house lands on them."},
	"rewind": {n="REWIND", kind="rite", el=VOID, cost=3, rar=1, r=2.0, dmg=0.0, d="Entropy runs backwards: horrors in the area walk back for 3s."},
	"bloodlet": {n="BLOODLETTING", kind="rite", el=MAW, cost=0, rar=0, r=0.0, dmg=0.0, d="Lose 1 sanity. Gain 5 ichor."},
	"frenzy": {n="FRENZY", kind="rite", el=THORN, cost=2, rar=1, r=2.4, dmg=0.0, d="Idols in the area act twice as fast for 8s."},
	"ignite": {n="IGNITE", kind="rite", el=MAW, cost=3, rar=1, r=0.0, dmg=0.0, d="All your bonds cut 3x as deep for 6s.", lock=60},
	"falsegod": {n="FALSE GOD", kind="rite", el=GOLD, cost=4, rar=2, r=0.0, dmg=0.0, d="Every seal is instantly ready to awaken.", lock=120},
	"lullaby": {n="LULLABY", kind="rite", el=TIDE, cost=3, rar=1, r=0.0, dmg=0.0, d="Recover 2 sanity. Burns away until next descent.", exhaust=true, lock=60},
	"dejavu": {n="DEJA VU", kind="rite", el=VOID, cost=1, rar=1, r=2.0, dmg=0.0, d="The last rite you cast happens again, here.", lock=60},
	"tether": {n="SIAMESE", kind="rite", el=TIDE, cost=2, rar=1, r=2.6, dmg=0.0, d="Stitches horrors together for 7s. Hurt one and six others feel some of it."},
	"overdose": {n="OVERDOSE", kind="rite", el=MAW, cost=1, rar=0, r=0.0, dmg=0.0, d="All idols act twice as fast for 7s. Then they go numb for 3s."},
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
	"hungryeye": {n="HUNGRY EYE", d="An awakened seal keeps 40% of its charge."},
	"nailbed": {n="BED OF NAILS", d="Nails cost nothing."},
	"scar": {n="SCAR TISSUE", d="Each sanity lost: +3% damage, forever."},
	"metronome": {n="METRONOME", d="Every 8s all idols strike at once."},
	"candle": {n="BLACK CANDLE", d="Your power charges 50% faster."},
	"vulture": {n="VULTURE", d="Sacrificing an idol refunds all its ichor."},
	"septic": {n="SEPTIC", d="Bleeding and poison hurt twice as much."},
	"wire": {n="WET WIRE", d="Bond cuts arc to one more horror for 40%."},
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
	"doll": {n="DOLL", hp=30.0, spd=1.15, bite=1, val=1.2, s=0.8, fly=true, d="Flies to an idol and puts it to sleep for 6s."},
	"leech": {n="LEECH", hp=72.0, spd=0.95, bite=2, val=2.0, s=0.95, d="Drinks the charge out of any seal it crawls through."},
	"skip": {n="SKIP", hp=44.0, spd=0.95, bite=1, val=1.6, s=0.9, d="Bad signal. Jumps ahead, straight over your bonds."},
	"veil": {n="VEIL", hp=90.0, spd=0.8, bite=2, val=2.5, s=0.95, d="Horrors near it take half damage. Kill it first."},
	"molar": {n="THE MOLAR KING", hp=900.0, spd=0.5, bite=10, val=12.0, s=1.0, boss=true, d="Stomps idols numb. Sheds grubs."},
	"watcher": {n="THE WATCHER", hp=1500.0, spd=0.48, bite=10, val=14.0, s=1.0, boss=true, d="Petrifies the idols nearest to it."},
	"emeth": {n="ÆMETH, THE BAD TRIP", hp=2700.0, spd=0.52, bite=20, val=20.0, s=1.05, boss=true, d="Snaps bonds. Refuses to stay dead."},
	"jack": {n="JACK, WHO WAS YOU", hp=720.0, spd=0.5, bite=10, val=12.0, s=0.95, boss=true, d="Hides in his box, then leaps. Hurt him while the lid is open."},
	"angler": {n="THE ANGLER", hp=1450.0, spd=0.46, bite=10, val=14.0, s=1.0, boss=true, d="Brings its own flood. Eats the charge in your seals to heal."},
	"host": {n="THE HOST", hp=2900.0, spd=0.5, bite=20, val=20.0, s=0.95, boss=true, d="Swaps your idols around. Your sigils twist with them."},
}
## Areas. Each act is a fork between two. rule = what the land itself does; c = its palette; skin = ground pattern
const AREAS := {
	"comeup": {act=0, n="THE COME-UP", sub="It's just starting to kick in.", boss="molar", rule="One road. Nothing strange. Yet.", c=["160a2b", "4a1e78", "0f8f8f", "ff7a14"], skin=0, props=["spire", "lattice", "column", "spire", "arch"], pool=["skitter", "moth"], fx=0},
	"nursery": {act=0, n="THE NURSERY", sub="You had this wallpaper.", boss="jack", rule="Eggs in the floor. A ring drawn around one charges twice as fast.", c=["2b0a35", "a3246e", "2fb5c9", "ffc62e"], skin=1, props=["blocks", "horse", "blocks", "horse", "arch"], pool=["skitter", "doll"], fx=1},
	"peak": {act=1, n="THE PEAK", sub="Two roads. One of them isn't real.", boss="watcher", rule="Two roads that cross each other twice.", c=["08160f", "125a3a", "7a35e6", "c6ff2e"], skin=0, props=["lattice", "spire", "arch", "column", "lattice"], pool=["skitter", "moth", "husk", "bloat", "shears", "mother", "veil"], fx=0},
	"choir": {act=1, n="THE DROWNED CHOIR", sub="Everyone is singing. Nobody is breathing.", boss="angler", rule="It floods. In the water horrors run 25% faster, but your bonds cut twice as deep.", c=["041226", "0f3f78", "19b3a6", "ff6f91"], skin=2, props=["organ", "coral", "organ", "coral", "column"], pool=["skitter", "leech", "bloat", "cantor", "moth", "mother", "husk"], fx=2},
	"badtrip": {act=2, n="THE BAD TRIP", sub="You are in the middle of it now.", boss="emeth", rule="The road coils around you. There is no far away.", c=["1d0409", "7a1024", "5a1ea8", "ff8a1f"], skin=0, props=["spire", "spire", "lattice", "arch", "column"], pool=["mother", "shears", "cantor", "husk", "bloat", "moth", "skitter", "veil"], fx=0},
	"channel": {act=2, n="THE DEAD CHANNEL", sub="It has been watching you watch it.", boss="host", rule="The road goes in one screen and out of another. Whatever comes out is marked.", c=["060608", "2b2b3d", "ff2f9e", "9df7ff"], skin=3, props=["tv", "pylon", "tv", "pylon", "tv"], pool=["skip", "shears", "veil", "husk", "leech", "doll", "mother", "bloat"], fx=3},
}
const WAVES := 5
## vessel = who sits at the end of the road. pw = the power you unleash by tapping them, charged by kills
const VESSELS := {
	"dropout": {n="THE DROPOUT", cost=0, d="Balanced. Seals charge 15% faster.", model="dreamer", pw="THIRD EYE", pd="Freezes every horror for 2.5s", el=TIDE, mods={charge=0.15},
		deck=["gazer", "gazer", "gazer", "gnasher", "gnasher", "thorn", "bell", "nail", "nail", "scream", "molarfall"]},
	"butcher": {n="THE BUTCHER", cost=120, d="Idols hit 15% harder, but bonds cut 20% less.", model="v_butcher", pw="CLEAVE", pd="Chops 40% off the 3 healthiest horrors, 15% off a boss", el=MAW, mods={dmg=0.15, bond=-0.2},
		deck=["gnasher", "gnasher", "gnasher", "gnasher", "bell", "bell", "gazer", "nail", "frenzy", "bloodlet", "molarfall"]},
	"weaver": {n="THE WEAVER", cost=160, d="Bonds cut 45% deeper and reach further. Idols hit 25% softer.", model="v_weaver", pw="PLUCK", pd="Every bond lashes out at all horrors near its line", el=VOID, mods={bond=0.45, blen=0.15, dmg=-0.25},
		deck=["nail", "nail", "nail", "nail", "thorn", "thorn", "gnasher", "gazer", "bell", "gazer", "rewind"]},
	"prophet": {n="THE FALSE PROPHET", cost=220, d="Starts each act with +5 ichor. Max sanity 14.", model="v_prophet", pw="TITHE", pd="Gain 7 ichor and draw 2 cards", el=GOLD, mods={start=5, sanity=-6},
		deck=["midas", "midas", "hollow", "hollow", "gazer", "gazer", "nail", "nail", "scream", "bloodlet"]},
	"raver": {n="THE RAVER", cost=200, d="Idols act 1% faster per combo, up to 40%. Max sanity 16.", model="v_raver", pw="THE DROP", pd="All idols act twice as fast for 6s", el=THORN, mods={rave=1, sanity=-4},
		deck=["thorn", "thorn", "gazer", "gazer", "gnasher", "sub", "sub", "bell", "nail", "overdose", "scream"]},
	"digger": {n="THE GRAVEDIGGER", cost=240, d="Every 10th kill crawls back as an imp that fights for you. Idols hit 10% softer.", model="v_digger", pw="EXHUME", pd="8 imps run up the road and burst", el=WILD, mods={grave=1, dmg=-0.1},
		deck=["gnasher", "gnasher", "gnasher", "bell", "bell", "gazer", "gazer", "nail", "nail", "molarfall", "tether"]},
	"acolyte": {n="THE ACOLYTE", cost=280, d="Seals charge 45% faster and hit 25% harder. Idols hit 35% softer.", model="v_acolyte", pw="VIGIL", pd="Every seal awakens at once, ready or not", el=GAZE, mods={charge=0.45, seal=0.25, dmg=-0.35},
		deck=["gazer", "gazer", "gnasher", "gnasher", "thorn", "bell", "bell", "nail", "nail", "nail", "scream"]},
}
## True Sigils: a ring that holds these elements awakens with a second effect. Found by drawing them.
const TRUES := {
	"sun": {n="BLACK SUN", need=[GAZE, MAW, THORN, TIDE, VOID], d="Awakening burns the whole board.", hint="five of them, no two alike"},
	"frozen": {n="FROZEN CHOIR", need=[TIDE, TIDE, GAZE], d="Awakening freezes the whole board for 2s.", hint="two that drown, one that watches"},
	"redtide": {n="RED TIDE", need=[MAW, MAW, TIDE], d="First awakening each wave recovers 1 sanity.", hint="two mouths, one wave"},
	"flayed": {n="THE FLAYED SAINT", need=[GAZE, MAW, THORN], d="Everything it touches bleeds out.", hint="an eye, a mouth, a thorn"},
	"witch": {n="WITCH EYE", need=[GAZE, GAZE, VOID], d="Awakening marks the whole board for 6s.", hint="two that watch the dark"},
	"crown": {n="CROWN OF THORNS", need=[THORN, THORN, GOLD], d="Awakening fires spines from every idol in the ring.", hint="two thorns set in gold"},
	"maw": {n="THE HUNGRY FLOOR", need=[MAW, MAW, VOID], d="Awakening drags everything nearby into the ring first.", hint="two mouths and a hole"},
	"touch": {n="GOLDEN HOUR", need=[GOLD, GAZE, TIDE], d="Each awakening kill pays 1 extra ichor.", hint="gold, seen through water"},
	"exile": {n="EXILE", need=[VOID, VOID, THORN], d="Survivors are thrown back to the start of the road.", hint="two holes, one thorn"},
	"obsess": {n="OBSESSION", need=[], d="Awakening strikes twice.", hint="a ring of only one thing"},
}
## Delusions: INSOMNIA's price. Stack them for a bigger pot.
const CURSES := {
	"swift": {n="RESTLESS LEGS", d="Horrors move 12% faster", mod="fspd", v=0.12, pot=25},
	"thick": {n="THICK SKIN", d="Horrors have 25% more health", mod="fhp", v=0.25, pot=25},
	"famine": {n="FAMINE", d="Kills pay 20% less ichor", mod="kill", v=-0.2, pot=30},
	"short": {n="SHORT THREAD", d="Bonds reach 12% less far", mod="blen", v=-0.12, pot=20},
	"myopia": {n="MYOPIA", d="Idols reach 10% less far", mod="rng", v=-0.1, pot=25},
	"crowd": {n="CROWDED ROOM", d="Two more twisted horrors every wave", mod="elite", v=2, pot=35},
	"glass": {n="THIN GLASS", d="Lose twice as much sanity", mod="glass", v=1, pot=45, once=true},
	"numb": {n="HEAVY LIDS", d="Seals need 20% more charge", mod="charge", v=-0.2, pot=20},
}
## Twisted horrors: 3x health, bigger, one gift, and they pay in teeth
const TWISTS := ["", "SWIFT", "VEILED", "SPLITTING", "RAGING"]
const TWIST_D := ["", "50% faster", "immune to idols until a bond cuts it", "becomes two when it dies", "speeds up as it is hurt"]
const TWIST_COL := [Color.WHITE, Color("35e6e6"), Color("c49bff"), Color("7dff3a"), Color("ff3b2a")]
## Visitations: once per act something talks to you. fx keys are applied by Run.apply
const VISITS := [
	{n="THE TOOTH COLLECTOR", m="stranger", t="It does not want to hurt you. It only wants to count your teeth.", a={t="OPEN WIDE", d="lose 12 teeth from this run, gain a relic", teeth=-12, relic=1}, b={t="LET IT COUNT", d="gain 10 teeth", teeth=10}},
	{n="YOUR REFLECTION", m="veil", t="It blinked first. Now it wants to trade places for a minute.", a={t="TRADE", d="max sanity -3, upgrade 3 random cards", maxs=-3, up=3}, b={t="LOOK AWAY", d="lose 1 sanity, upgrade 1 random card", san=-1, up=1}},
	{n="THE PHONE IS RINGING", m="skip", t="You don't own a phone like that. You know the number.", a={t="ANSWER", d="half the time a relic, half the time lose 4 sanity", gamble=1}, b={t="LET IT RING", d="recover 2 sanity", san=2}},
	{n="THE FRIEND YOU CAME WITH", m="doll", t="They have been standing there since the music stopped.", a={t="STAY WITH THEM", d="recover 7 sanity, lose half your ichor", san=7, half=1}, b={t="KEEP MOVING", d="gain 10 ichor, lose 1 sanity", ich=10, san=-1}},
	{n="A HOLE IN THE FLOOR", m="swallow", t="Warm air comes out of it. It breathes when you do.", a={t="REACH IN", d="lose 3 sanity, pull out a rare card", san=-3, rare=1}, b={t="FEED IT", d="burn 2 random cards from your deck", burn=2}},
	{n="THE DJ WON'T STOP", m="v_raver", t="Seventy-two hours. The same track. It is getting better.", a={t="LOUDER", d="add SUBWOOFER and OVERDOSE to your deck", add=["sub", "overdose"]}, b={t="SIT DOWN", d="recover 3 sanity", san=3}},
	{n="A DOOR THAT WAS A WALL", m="host", t="Behind it: the same room, but the horde is bigger and something shines.", a={t="WALK THROUGH", d="gain a relic, the next wave is a double dose", relic=1, dose=1}, b={t="STAY", d="gain 6 ichor", ich=6}},
	{n="SOMETHING ANCIENT", m="emeth", t="It asks what you would give to remember less.", a={t="EVERYTHING", d="max sanity +4 and recover 4, lose half this run's teeth", maxs=4, san=4, halft=1}, b={t="NOTHING", d="gain 15 teeth, lose 2 sanity", teeth=15, san=-2}},
]
const ALTAR := {
	"start": {n="OPEN WOUND", d="+2 starting ichor", max=5, cost=22, mul=1.55, mod="start", v=2},
	"skull": {n="THICK SKULL", d="+2 max sanity", max=5, cost=22, mul=1.55, mod="sanity", v=2},
	"idol": {n="FED IDOLS", d="+6% idol damage", max=8, cost=26, mul=1.42, mod="dmg", v=0.06},
	"ink": {n="SHARPER INK", d="+7% bond damage", max=8, cost=26, mul=1.42, mod="bond", v=0.07},
	"seal": {n="RESTLESS SEALS", d="Seals charge 7% faster", max=5, cost=30, mul=1.5, mod="charge", v=0.07},
	"reach": {n="LONG THREAD", d="+6% bond reach", max=4, cost=30, mul=1.6, mod="blen", v=0.06},
	"reroll": {n="THIRD EYE", d="+1 reroll per run", max=3, cost=45, mul=1.9, mod="reroll", v=1},
	"nerve": {n="RAW NERVES", d="Powers charge 10% faster", max=5, cost=30, mul=1.5, mod="nerve", v=0.1},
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
	"signal": {n="SEIZED SIGNAL", a="ff3b2a", b="9df7ff", p=3, cost=-1, omen="night20"},
	"godhead": {n="GODHEAD", a="ffd92e", b="ff2f9e", p=5, cost=-1, omen="win1"},
}
## vision: the palette the world hallucinates in
const VISIONS := {
	"bruise": {n="AS IT COMES", c=["160a2b", "a3246e", "19b3a6", "ff7a14"], cost=0},
	"mold": {n="BLACK MOLD", c=["06160f", "14603c", "7dff3a", "7a35e6"], cost=50},
	"meat": {n="MEAT CATHEDRAL", c=["1d0409", "7a1024", "ff3b2a", "f4c08a"], cost=50},
	"candy": {n="ROTTEN CANDY", c=["2a0424", "c4125f", "9dff1f", "5a1ea8"], cost=80},
	"void": {n="LAST CHANNEL", c=["050505", "26262e", "e8e8ff", "ff2f9e"], cost=-1, omen="depth3"},
	"neon": {n="NEON BIBLE", c=["0a0030", "3a00c8", "00ffd0", "ffe600"], cost=-1, omen="true10"},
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
	"power10": {n="OUT OF BODY", d="Unleash your vessel's power 10 times", s="powers", t=10, r=30},
	"true1": {n="IT HAS A NAME", d="Discover a True Sigil", s="trues", t=1, r=20},
	"true5": {n="FLUENT", d="Discover 5 True Sigils", s="trues", t=5, r=80},
	"true10": {n="THE WHOLE ALPHABET", d="Discover all 10 True Sigils. Unlocks NEON BIBLE vision", s="trues", t=10, r=250},
	"twist25": {n="PEST CONTROL", d="Kill 25 twisted horrors", s="twisted", t=25, r=45},
	"night10": {n="UP ALL NIGHT", d="Clear 10 waves of INSOMNIA", s="best_night", t=10, r=60},
	"night20": {n="WHAT DAY IS IT", d="Clear 20 waves of INSOMNIA. Unlocks SEIZED SIGNAL ink", s="best_night", t=20, r=150},
	"boss6": {n="FAMILY PORTRAIT", d="Kill all 6 bosses", s="bosses", t=6, r=120},
	"kill5000": {n="UNGOVERNABLE", d="Kill 5000 horrors", s="kills", t=5000, r=200},
}
func seal_name(n: int) -> String: return SEAL_NAME.get(n, "%d-GRAM" % n)
func up_name(c: Dictionary) -> String: return CARDS[c.id].n + ("+" if c.up else "")
