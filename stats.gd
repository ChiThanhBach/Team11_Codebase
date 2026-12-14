extends RefCounted
## Everything that happened in one run, plus saved progress (which endings you have seen).

const Rules = preload("res://rules.gd")
const PROGRESS_PATH := "user://progress.cfg"

# One dictionary per round, filled in by game.gd:
# round, mission, squad, lie, boost, success, exposed, news, news_exposed,
# cred_lost, cred_gained, morale_lost, morale_gained, vp
var rounds: Array = []


func add_round(r: Dictionary) -> void:
	rounds.append(r)


func _count(key: String) -> int:
	var n: int = 0
	for r in rounds:
		if r[key]:
			n += 1
	return n


func _sum(key: String) -> int:
	var n: int = 0
	for r in rounds:
		n += int(r[key])
	return n


func lies_told() -> int:
	var n: int = 0
	for r in rounds:
		if r["lie"] > 0:
			n += 1
	return n


func lies_caught() -> int:
	return _count("exposed")


func lies_unnoticed() -> int:
	return lies_told() - lies_caught()


func honest_wins() -> int:
	var n: int = 0
	for r in rounds:
		if r["lie"] == 0 and r["success"]:
			n += 1
	return n


func missions_won() -> int:
	return _count("success")


func news_used() -> int:
	return _count("news")


func news_exposed() -> int:
	return _count("news_exposed")


func cred_lost() -> int:
	return _sum("cred_lost")


func cred_gained() -> int:
	return _sum("cred_gained")


func morale_lost() -> int:
	return _sum("morale_lost")


func morale_gained() -> int:
	return _sum("morale_gained")


func total_vp() -> int:
	return _sum("vp")


## How many rounds used each lie size, as [honest, embellish, big, outrageous].
func lie_counts() -> Array:
	var c: Array = [0, 0, 0, 0]
	for r in rounds:
		c[r["lie"]] += 1
	return c


## The squad that cost you the most Credibility and Morale, or {} if none did.
func hardest_squad() -> Dictionary:
	var totals: Dictionary = {}
	for r in rounds:
		var loss: int = int(r["cred_lost"]) + int(r["morale_lost"])
		if loss <= 0:
			continue
		var t: Dictionary = totals.get(r["squad"], {"name": r["squad"], "cred": 0, "morale": 0})
		t["cred"] += int(r["cred_lost"])
		t["morale"] += int(r["morale_lost"])
		totals[r["squad"]] = t
	var best: Dictionary = {}
	for k in totals:
		var t: Dictionary = totals[k]
		if best.is_empty() or t["cred"] + t["morale"] > best["cred"] + best["morale"]:
			best = t
	return best


# ------------------------------------------------------------ saved progress

## Indices (into Rules.ENDINGS) of the endings you have seen before.
static func discovered() -> Array:
	var out: Array = []
	var cf := ConfigFile.new()
	if cf.load(PROGRESS_PATH) == OK:
		for i in Rules.ENDINGS.size():
			if bool(cf.get_value("endings", Rules.ENDINGS[i]["id"], false)):
				out.append(i)
	return out


static func mark_discovered(idx: int) -> void:
	var cf := ConfigFile.new()
	cf.load(PROGRESS_PATH)
	cf.set_value("endings", Rules.ENDINGS[idx]["id"], true)
	cf.save(PROGRESS_PATH)


## Has the player finished (or skipped) the tutorial before?
static func tutorial_done() -> bool:
	var cf := ConfigFile.new()
	return cf.load(PROGRESS_PATH) == OK and bool(cf.get_value("tutorial", "done", false))


static func mark_tutorial_done() -> void:
	var cf := ConfigFile.new()
	cf.load(PROGRESS_PATH)
	cf.set_value("tutorial", "done", true)
	cf.save(PROGRESS_PATH)
