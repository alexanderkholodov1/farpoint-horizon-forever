extends RefCounted
## Hints after repeated failures (issue #28). A player who fails the same step of a mission twice in a row hears a
## cuy say what to try, not the answer; after a third failure, the cuy names the exact action. The count is per step
## and clears when that step is passed.
## The missions rebuild their screen for every try, so the counts live on the Engine, not on the screen.
## Lines: data/hints.json (English), i18n/cuy-hints.csv (Spanish).

const Kit := preload("res://scripts/ui/kit.gd")
const PATH := "res://data/hints.json"
const NUDGE_AT := 2            ## Failures in a row before the first hint.
const EXACT_AT := 3            ## Failures in a row before the hint names the exact action.
const META := "retry_hints"


static func _counts() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


static func lines() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return d if d is Dictionary else {}


## Counts one more failure on `step` of `mission` and returns what a cuy says about it: {} on the first failure,
## else {"who", "text"}. `hint` picks the line when one step can fail in several ways (default: the step itself).
static func fail(mission: String, step: String, hint := "") -> Dictionary:
	var c := _counts()
	var k := mission + "/" + step
	c[k] = int(c.get(k, 0)) + 1
	return line(mission, step if hint == "" else hint, int(c[k]))


## The cuy's line for the `n`th failure in a row ({} before the first hint).
static func line(mission: String, hint: String, n: int) -> Dictionary:
	if n < NUDGE_AT:
		return {}
	var m: Dictionary = lines().get(mission, {})
	var d: Dictionary = m.get(hint, {})
	if d.is_empty():
		push_warning("retry_hints: no hint for %s/%s" % [mission, hint])
		return {}
	var text := str(d.exact if n >= EXACT_AT else d.nudge)
	return {"who": str(d.who), "text": TranslationServer.translate(text)}


## What is said when a mission starts again at the stage that failed (#30): {"who", "text"} from the "resume" lines.
static func resumed(mission: String) -> Dictionary:
	var d: Dictionary = lines().get("resume", {}).get(mission, {})
	if d.is_empty():
		push_warning("retry_hints: no resume line for " + mission)
		return {"who": "", "text": ""}
	return {"who": str(d.who), "text": TranslationServer.translate(str(d.text))}


## The step was passed: its count starts again.
static func passed(mission: String, step: String) -> void:
	_counts().erase(mission + "/" + step)


## The cuy's line as the dialogue plate shows it (name chip, then the line), for the screen after a failure.
## Empty (and invisible) when there is no hint yet.
static func plate(h: Dictionary, w := 760.0) -> Control:
	var p := Kit.panel_box(14)
	p.visible = not h.is_empty()
	if h.is_empty():
		return p
	var row := Kit.hbox(Kit.GAP)
	p.add_child(row)
	var chip := Kit.chip(str(h.who), Kit.C_GOLD)
	chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(chip)
	var l := Kit.lbl(str(h.text), Kit.T_ACTION - 2, Kit.C_TEXT, Kit.FONT_B, true)
	l.custom_minimum_size.x = w
	row.add_child(l)
	return p
