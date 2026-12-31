extends SceneTree
## Hints after repeated failures (issue #28): no hint on the first failure, a nudge on the second, the exact action on
## the third and after; the count is per step and clears when the step is passed. Every step a mission screen counts
## has its lines, and every line has a Spanish version in i18n/cuy-hints.csv.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/retry_hints.gd
## check: retry hints ok

const H := preload("res://scripts/story/retry_hints.gd")
const SCREENS := ["sts61", "pathfinder", "lcross", "dart"]

var errors: Array = []


func _initialize() -> void:
	_lines_complete()
	_screens_use_known_steps()
	_counting()
	if errors.is_empty():
		print("retry hints ok")
		quit(0)
	else:
		for e in errors:
			printerr("retry hints: " + e)
		quit(1)


func _lines_complete() -> void:
	var es := {}
	var f := FileAccess.open("res://i18n/cuy-hints.csv", FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() >= 2 and row[0] != "":
			es[row[0]] = row[1]
	var d := H.lines()
	for m in d:
		if m == "doc":
			continue
		if m == "resume":
			for k in d[m]:
				var t := str(d[m][k].get("text", ""))
				if str(d[m][k].get("who", "")) == "" or t == "" or not es.has(t) or es[t] == t:
					errors.append("resume/%s: no who, no text or no Spanish" % k)
			continue
		for step in d[m]:
			var h: Dictionary = d[m][step]
			for k in ["who", "nudge", "exact"]:
				if str(h.get(k, "")) == "":
					errors.append("%s/%s has no %s" % [m, step, k])
			for k in ["nudge", "exact"]:
				var t := str(h.get(k, ""))
				if t != "" and (not es.has(t) or es[t] == t):
					errors.append("no Spanish for: " + t)


## Each RetryHints.fail(...) in a mission screen names a mission and only lines that data/hints.json holds. The
## Hubble screen picks its line from the job of the step (data/missions/sts61.json) or "pick": all of those exist too.
func _screens_use_known_steps() -> void:
	var d := H.lines()
	var call := RegEx.create_from_string(r'RetryHints\.fail\("(\w+)", (.*)\)')
	var word := RegEx.create_from_string(r'"(\w+)"')
	for s in SCREENS:
		var found := call.search_all(FileAccess.get_file_as_string("res://scripts/screens/%s.gd" % s))
		if found.is_empty():
			errors.append("%s.gd counts no failures" % s)
		for r in found:
			var m := r.get_string(1)
			if s == "sts61":
				continue
			for w in word.search_all(r.get_string(2)):
				if not d.get(m, {}).has(w.get_string(1)):
					errors.append("%s.gd: no hint %s/%s" % [s, m, w.get_string(1)])
	var jobs := ["pick"]
	for walk in JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/sts61.json")).spacewalks:
		for st in walk.steps:
			jobs.append(str(st.get("do", "drag")))
	for j in jobs:
		if not d.sts61.has(j):
			errors.append("no Hubble hint for the job " + j)


func _counting() -> void:
	TranslationServer.set_locale("en")   # the lines are compared in English, whatever the machine's language
	Engine.remove_meta(H.META)
	if not H.fail("dart", "steer").is_empty():
		errors.append("a hint on the first failure")
	if H.fail("dart", "steer").get("text", "") != H.lines().dart.steer.nudge:
		errors.append("no nudge on the second failure")
	if H.fail("dart", "steer").get("text", "") != H.lines().dart.steer.exact:
		errors.append("no exact action on the third failure")
	if H.fail("dart", "steer").get("text", "") != H.lines().dart.steer.exact:
		errors.append("no exact action on the fourth failure")
	if not H.fail("dart", "measure").is_empty():
		errors.append("the count is not per step")
	H.passed("dart", "steer")
	if not H.fail("dart", "steer").is_empty():
		errors.append("passing the step did not clear its count")
	H.fail("dart", "lock")
	if H.fail("dart", "lock", "pick").get("text", "") != H.lines().dart.pick.nudge:
		errors.append("two ways to fail one step do not share its count")
	Engine.remove_meta(H.META)
