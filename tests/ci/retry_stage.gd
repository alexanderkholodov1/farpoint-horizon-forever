extends SceneTree
## Try again at the stage that failed (issue #30). In Pathfinder, LCROSS and DART, a failure after the first stage
## offers "Try this stage again" (Enter) and "From the start" (R); the screen starts at the stage it was told to, and
## every stage a failure names is one the screen knows how to start at. The state carried over gives the same mission:
## LCROSS's kept aim still lands on Cabeus's dark floor, and DART's kept lock and drift give the same miss.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/retry_stage.gd
## check: retry stage ok

const H := preload("res://scripts/story/retry_hints.gd")
const SCREENS := {"pathfinder": ["ramp"], "lcross": ["instruments"], "dart": ["steer"]}

var errors: Array = []


func _initialize() -> void:
	_screens()
	_lcross_aim_kept()
	_dart_lock_kept()
	if errors.is_empty():
		print("retry stage ok")
		quit(0)
	else:
		for e in errors:
			printerr("retry stage: " + e)
		quit(1)


## Each screen: the stages its failures name are the stages it starts at; Enter tries the stage, R the whole mission;
## and a cuy (or JPL) says where the try starts, in both languages.
func _screens() -> void:
	var named := RegEx.create_from_string(r'"stage": "(\w+)"')
	var starts := RegEx.create_from_string(r'resume\.get\("stage", ""\) == "(\w+)"')
	for s in SCREENS:
		var src := FileAccess.get_file_as_string("res://scripts/screens/%s.gd" % s)
		var a := []
		for r in named.search_all(src):
			if not a.has(r.get_string(1)):
				a.append(r.get_string(1))
		var b := []
		for r in starts.search_all(src):
			b.append(r.get_string(1))
		a.sort()
		b.sort()
		if a != SCREENS[s] or b != SCREENS[s]:
			errors.append("%s.gd: failures name %s, starts at %s, expected %s" % [s, a, b, SCREENS[s]])
		if not src.contains("if k == KEY_ENTER or k == KEY_KP_ENTER:\n\t\t\t_again_here()\n\t\telif k == KEY_R:\n\t\t\t_again()"):
			errors.append("%s.gd: on the lose screen Enter is not this stage and R the whole mission" % s)
		if H.resumed(s).text == "":
			errors.append("no line for starting %s again at a stage" % s)
	var es := {}
	for csv in ["res://i18n/retry-stage.csv"]:
		var f := FileAccess.open(csv, FileAccess.READ)
		f.get_csv_line()
		while not f.eof_reached():
			var row := f.get_csv_line()
			if row.size() >= 2 and row[0] != "":
				es[row[0]] = row[1]
	for k in ["Try this stage again  ·  Enter", "From the start  ·  R"]:
		if not es.has(k) or es[k] == k:
			errors.append("no Spanish for the button " + k)


## The aim kept for a retry (where the Centaur hits) is still inside Cabeus, on its dark floor.
func _lcross_aim_kept() -> void:
	var I = load("res://scripts/missions/lcross/impact.gd").new()
	# a careful aim: small burns toward Cabeus's darkest floor until the verdict is "in"
	var n := 0
	while I.verdict() != "in" and n < 400:
		var to: Vector2 = I.cabeus - I.point
		if not I.nudge(to.normalized() if to.length() > 1.0 else Vector2(0, 1)):
			break
		n += 1
	if I.verdict() != "in":
		errors.append("LCROSS: a careful aim did not reach the dark floor (%s)" % I.verdict())
		return
	var kept := {"x": I.point.x, "y": I.point.y, "used": I.used}
	var J = load("res://scripts/missions/lcross/impact.gd").new()
	J.point = Vector2(float(kept.x), float(kept.y))
	J.used = float(kept.used)
	if J.verdict() != "in":
		errors.append("LCROSS: the kept aim no longer hits the dark floor")


## DART's state kept at the lock gives the same miss on the retry, if the player does the same (nothing).
func _dart_lock_kept() -> void:
	var A = load("res://scripts/missions/dart/approach.gd").new()
	var t := float(A.P.start_s)
	while not A.resolved(t):
		A.update(10.0, t)
		t += 10.0
	var kept := {"t": t, "ox": A.offset.x, "oy": A.offset.y, "vx": A.vel.x, "vy": A.vel.y}
	var B = load("res://scripts/missions/dart/approach.gd").new()
	B.offset = Vector2(float(kept.ox), float(kept.oy))
	B.vel = Vector2(float(kept.vx), float(kept.vy))
	if A.miss(t).distance_to(B.miss(float(kept.t))) > 0.01:
		errors.append("DART: the kept lock gives another miss (%.1f m against %.1f m)" % [B.miss(t).length(), A.miss(t).length()])
