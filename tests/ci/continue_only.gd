extends SceneTree
## A player who only ever presses Continue reaches a launch, on every mission (issue #7). The real design screen is
## driven, question by question, exactly as its button does.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/continue_only.gd
## check: continue only: 0 failure

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs = root.get_node("GameState")
	var data = root.get_node("GameData")
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for id in data.SCENARIOS:
		gs.start_solo()
		gs.start_mission(id)
		g.go("design", {"step": 0})
		await process_frame
		var d = g.screen
		var presses := 0
		while d.QUESTIONS[d.q][0] != "review" and presses < 40:
			var was: int = d.q
			d.main_btn.pressed.emit()
			await process_frame
			presses += 1
			if g.screen != d:
				break
			if d.q == was:
				print("  %s stays at %s" % [id, d.QUESTIONS[d.q][0]])
				break
		var r: Dictionary = gs.mission.compute()
		var bad := []
		for c in r.checks:
			if c.level == "fatal":
				bad.append(c.title)
		var ok: bool = gs.can_launch(r)
		print(("ok   " if ok else "FAIL ") + "%s: %d presses, launcher %s, %s, instruments %s %s" % [id, presses, gs.mission.launcher, gs.mission.bus, str(gs.mission.instruments), str(bad)])
		if not ok:
			failures += 1
	print("continue only: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
