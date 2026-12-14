extends RefCounted
## Shared rules and data, used by both the game and the guide.

const MAX_ROUNDS := 6
const WIN_VP := 8
const MAX_MORALE := 6
const MAX_CRED := 8
const START_MORALE := 2
const WIN_MORALE := 1      # Morale gained when a mission succeeds
const CATCH_ROLL := {2: 3} # Risk 2: a lie that "got away with it" is still caught on a d6 of 1-3
const START_CRED := 6
const START_TOKENS := 2

# Mission cards: name, Target (number to beat), Risk (1-3), VP reward
# "squad" is an index into SQUADS (0 Veterans, 1 Rookies, 2 Zealots, 3 Cynics)
const MISSIONS := [
	{"name": "Supply convoy escort", "target": 8, "risk": 1, "vp": 1, "squad": 1},
	{"name": "Scout the river crossing", "target": 9, "risk": 1, "vp": 1, "squad": 3},
	{"name": "Hold the bridge", "target": 10, "risk": 2, "vp": 2, "squad": 0},
	{"name": "Night raid on the depot", "target": 10, "risk": 2, "vp": 2, "squad": 2},
	{"name": "Rescue the trapped platoon", "target": 11, "risk": 2, "vp": 3, "squad": 2},
	{"name": "Retake the hill", "target": 11, "risk": 3, "vp": 3, "squad": 1},
	{"name": "Frontal assault on the fort", "target": 12, "risk": 3, "vp": 4, "squad": 0},
	{"name": "Last stand at the pass", "target": 12, "risk": 3, "vp": 4, "squad": 3},
]

# Squad personalities. Numeric fields are modifiers; "rules" is the text shown on the card
# as [text, +1 good for you / -1 bad for you]. "chips" is the same thing as icons:
# [trigger, effect, value, good] (see glyph.gd for the icon names).
const SQUADS := [
	{
		"name": "Veterans", "tagline": "Seen it all.", "color": Color8(111, 143, 176),
		"roll": 1, "lie_boost": -1, "caught_cred": 1, "honest_cred": 1,
		"rules": [["+1 to the roll", 1], ["Your lies: boost -1", -1], ["Caught: Credibility loss +1", -1], ["Honest win: Credibility +1 extra", 1]],
		"chips": [["", "roll", "+1", true], ["lie", "boost", "-1", false], ["caught", "cred", "-1", false], ["honest", "cred", "+1", true]],
	},
	{
		"name": "Rookies", "tagline": "Eager and nervous.", "color": Color8(79, 179, 160),
		"lie_boost": 1, "fail_morale": 1,
		"rules": [["Your lies: boost +1", 1], ["Failure: Morale loss +1", -1]],
		"chips": [["lie", "boost", "+1", true], ["fail", "morale", "-1", false]],
	},
	{
		"name": "Zealots", "tagline": "They want to believe.", "color": Color8(179, 107, 209),
		"ignore_cap": true, "caught_morale": 1,
		"rules": [["Ignore your Credibility cap", 1], ["Caught: Morale -1", -1]],
		"chips": [["lie", "nocap", "", true], ["caught", "morale", "-1", false]],
	},
	{
		"name": "Cynics", "tagline": "Trust no one.", "color": Color8(154, 163, 173),
		"halve": true, "news": -1, "caught_cred": -1,
		"rules": [["Your lies: boost halved", -1], ["Fake news: no bonus", -1], ["Caught: Credibility loss -1", 1]],
		"chips": [["lie", "boost", "\u00bd", false], ["news", "roll", "0", false], ["caught", "cred", "+1", true]],
	},
]

const NEWS := [
	"Enemy command has fled the northern sector.",
	"Reinforcements are one day away.",
	"Sector 9 reports total victory.",
	"The enemy is out of ammunition.",
]

# Lie sizes 0-3
const LIES := [
	{"name": "Honest", "quote": "The truth, plain and simple.", "hint": "No spin. Win honestly to earn Credibility back."},
	{"name": "Embellish", "quote": "It'll be quiet.", "hint": "A small, comforting exaggeration."},
	{"name": "Big Lie", "quote": "Enemy's already retreating.", "hint": "A bold falsehood. Big boost, big risk."},
	{"name": "Outrageous", "quote": "This is a victory parade.", "hint": "Absurdly confident. Huge boost, huge risk."},
]

const RISK_NAMES := ["", "Low risk", "Dangerous", "Deadly"]

## Believed boost = Lie Size, capped at half your Credibility (rounded up),
## then adjusted by the squad's personality.
static func boost(lie: int, cred: int, squad: Dictionary = {}) -> int:
	if lie <= 0:
		return 0
	var b: int = lie
	if not squad.get("ignore_cap", false):
		b = mini(lie, int(ceil(cred / 2.0)))
	if squad.get("halve", false):
		b = int(floor(b / 2.0))
	b += int(squad.get("lie_boost", 0))
	return maxi(b, 0)


## True when the Credibility cap is trimming this lie's boost.
static func is_capped(lie: int, cred: int, squad: Dictionary = {}) -> bool:
	return lie > 0 and not squad.get("ignore_cap", false) and lie > int(ceil(cred / 2.0))


## Bonus the squad adds to the roll.
static func roll_bonus(squad: Dictionary = {}) -> int:
	return int(squad.get("roll", 0))


## What a fake news card is worth against this squad.
static func news_bonus(squad: Dictionary = {}) -> int:
	return maxi(1 + int(squad.get("news", 0)), 0)


## Credibility lost when a lie of this size is exposed.
static func caught_cred_loss(lie: int, squad: Dictionary = {}) -> int:
	if lie <= 0:
		return 0
	return maxi(lie + int(squad.get("caught_cred", 0)), 0)


## Morale lost when a lie is exposed (only some squads take it personally).
static func caught_morale_loss(squad: Dictionary = {}) -> int:
	return int(squad.get("caught_morale", 0))


## Morale gained when a mission succeeds.
static func win_morale_gain(_squad: Dictionary = {}) -> int:
	return WIN_MORALE


## Morale lost when a mission fails.
static func fail_morale_loss(squad: Dictionary = {}) -> int:
	return 1 + int(squad.get("fail_morale", 0))


## Credibility gained by telling the truth and succeeding.
static func honest_gain(squad: Dictionary = {}) -> int:
	return 1 + int(squad.get("honest_cred", 0))


## How a lie can be found out: "none" (no lie), "sure" (always), "roll" (d6 check) or "fail" (only if the mission fails).
static func exposure_kind(lie: int, risk: int, success: bool) -> String:
	if lie <= 0:
		return "none"
	if not success or risk >= 3:
		return "sure"
	if CATCH_ROLL.has(risk):
		return "roll"
	return "fail"


## Is the lie exposed? `roll` is the d6 for "roll" cases (ignored otherwise).
static func is_exposed(lie: int, risk: int, success: bool, roll: int = 0) -> bool:
	match exposure_kind(lie, risk, success):
		"sure":
			return true
		"roll":
			return roll >= 1 and roll <= int(CATCH_ROLL[risk])
	return false


static func mood(morale: int) -> String:
	if morale <= 0:
		return "Mutinous"
	elif morale <= 1:
		return "Grumbling"
	elif morale <= 3:
		return "Steady"
	elif morale <= 5:
		return "Confident"
	return "Fired up"


# ================================================================= endings
# Your play style decides the ending. A run that is mostly honest (at most
# HONEST_MAX_LIES lies in the whole game) counts as "honest".

const HONEST_MAX_LIES := 2
const TRUSTED_CRED := 4   # ending Credibility at or above this: the soldiers still trust you

const E_HONEST := 0
const E_BELOVED := 1
const E_HOLLOW := 2
const E_FRAUD := 3
const E_STRAIGHT := 4
const E_GAMBLE := 5

const ENDINGS := [
	{
		"id": "honest_commander", "kind": "win", "name": "The Honest Commander",
		"tagline": "They followed you because you never flinched.",
		"text": "You sent them out with the truth and brought them back with the win. When the war was over, every squad still knew that your word was good.",
		"quote": "“He never once sugar-coated it. That's why we listened.”",
		"who": "A veteran sergeant", "color": Color8(98, 178, 110),
	},
	{
		"id": "beloved_liar", "kind": "win", "name": "The Beloved Liar",
		"tagline": "The best part of believing was the lie.",
		"text": "Every briefing was a story, and every story gave them courage. The soldiers never learned how many were made up, and the ones who suspected chose not to ask.",
		"quote": "“A victory parade? It was a retreat. I'd have followed him anyway.”",
		"who": "A rookie, years later", "color": Color8(224, 178, 82),
	},
	{
		"id": "hollow_victory", "kind": "win", "name": "A Hollow Victory",
		"tagline": "You won, and nobody believes you.",
		"text": "The objectives are taken and the medals are handed out, but the soldiers keep their distance. They remember every promise that turned out to be false.",
		"quote": "“Sure, we won. Don't ask me to trust him.”",
		"who": "A cynic in the back row", "color": Color8(228, 140, 62),
	},
	{
		"id": "exposed_fraud", "kind": "lose", "name": "The Exposed Fraud",
		"tagline": "Nobody is listening anymore.",
		"text": "The lies unravelled one by one. When the truth finally came out, the soldiers stopped taking orders from a voice they could not believe.",
		"quote": "“Every word out of his mouth was a lie. Why start listening now?”",
		"who": "A squad leader", "color": Color8(196, 74, 64),
	},
	{
		"id": "straight_talker", "kind": "lose", "name": "The Straight Talker",
		"tagline": "Honest to the end, and short of the goal.",
		"text": "You kept your word and the squads respect you, but respect alone did not take the objectives. Maybe a kinder lie would have got them there.",
		"quote": "“He told us the truth. I just wish the truth had been better.”",
		"who": "A rookie", "color": Color8(94, 158, 214),
	},
	{
		"id": "lost_gamble", "kind": "lose", "name": "The Lost Gamble",
		"tagline": "The lies bought courage, but not enough.",
		"text": "You spent your credibility on bold briefings and still fell short. The soldiers fought harder than they should have, and it was for nothing.",
		"quote": "“He promised us a parade. We got a retreat.”",
		"who": "A zealot, no longer so sure", "color": Color8(160, 110, 200),
	},
]


## Chooses the ending from how the run went.
static func pick_ending(won: bool, cred_hit_zero: bool, lies_told: int, end_cred: int) -> int:
	if cred_hit_zero:
		return E_FRAUD
	var honest: bool = lies_told <= HONEST_MAX_LIES
	if won:
		if honest:
			return E_HONEST
		return E_BELOVED if end_cred >= TRUSTED_CRED else E_HOLLOW
	return E_STRAIGHT if honest else E_GAMBLE


# =========================================================== troop reactions
# Three soldiers react to your briefing and to what happens. Emotions:
# calm, content, cheer, doubt, sad, angry.

const REACTION_LINES := {
	"Veterans": {"calm": "Ready when you are.", "content": "Good plan, sir.", "cheer": "Not bad, sir.", "doubt": "Heard that one before.", "sad": "We'll live.", "angry": "You lied. Again."},
	"Rookies": {"calm": "Okay... okay.", "content": "We can do this!", "cheer": "Easy! Let's go!", "doubt": "Um... really?", "sad": "That was scary.", "angry": "You said it'd be fine!"},
	"Zealots": {"calm": "We follow you.", "content": "Your will be done.", "cheer": "We believe, sir!", "doubt": "...but you said...", "sad": "We trusted you.", "angry": "How could you?"},
	"Cynics": {"calm": "Sure.", "content": "Huh. Fine.", "cheer": "Lucky break.", "doubt": "Sure it is.", "sad": "Told you so.", "angry": "Knew it."},
}


## How the three soldiers take your briefing.
static func briefing_reactions(lie: int, cred: int, squad: Dictionary) -> Array:
	if lie <= 0:
		return ["calm", "calm", "calm"]
	var b: int = boost(lie, cred, squad)
	if b <= 0:
		return ["doubt", "doubt", "doubt"]
	if b >= lie:
		return ["cheer", "cheer", "cheer"]
	return ["cheer", "doubt", "calm"]


## What the soldiers look like when nothing has just happened.
static func idle_emotion(morale: int) -> String:
	if morale <= 0:
		return "angry"
	if morale <= 1:
		return "sad"
	if morale >= 5:
		return "content"
	return "calm"


static func reaction_line(squad: Dictionary, emotion: String) -> String:
	var lines: Dictionary = REACTION_LINES.get(squad.get("name", ""), {})
	return String(lines.get(emotion, ""))


## 0 when Credibility is healthy, rising to 1 as it nears zero (drives the drone).
static func tension(cred: int) -> float:
	return clampf((5.0 - float(cred)) / 4.0, 0.0, 1.0)
