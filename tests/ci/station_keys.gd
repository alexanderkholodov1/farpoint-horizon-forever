extends SceneTree
## The number keys obey the stations: on a design step, a player of an online room who does not hold its station can
## look but not choose, with the keys as with the mouse. Found in a room of two: the pilot pressed 3 on the engineer's
## rocket step and changed the rocket for everyone.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/station_keys.gd
## check: ok station keys

const LAUNCHER_STEP := 7   ## "lanzador" in GameData.STEPS; asserted below.


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var state: Node = root.get_node("GameState")
	var data = load("res://scripts/core/game_data.gd")
	var bad := 0
	var at := -1
	for i in data.STEPS.size():
		if data.STEPS[i].id == "lanzador":
			at = i
	var role: String = data.STEPS[at].role
	for holds in [false, true]:
		var room = load("res://scripts/net/room_online.gd").new()
		room.transport = load("res://scripts/net/transport_memory.gd").new()
		room.local_mission = func(): return state.mission.to_dict()
		room.create("Tester")
		room.poll(true)
		room.state.stations[role] = {"kind": "human", "pid": room.me if holds else "someone-else", "name": "Ana"}
		state.room = room
		state.mission.orbit = "sso"
		state.mission.launcher = "ride"
		main.go("design", {"step": at})
		await process_frame
		var changed := false
		for key in [KEY_2, KEY_3, KEY_4]:
			var e := InputEventKey.new()
			e.pressed = true
			e.physical_keycode = key
			if main.screen_id != "design":
				break
			main.screen._unhandled_input(e)
			await process_frame
			changed = changed or state.mission.launcher != "ride" or main.screen_id != "design"
		if changed != holds:
			bad += 1
			print("FAIL station keys: ", "the holder could not choose with the keys" if holds else "a player without the station chose with the keys (launcher %s, screen %s)" % [state.mission.launcher, main.screen_id])
		main.go("menu")
		await process_frame
	print("ok station keys" if bad == 0 else "FAILED station keys %d" % bad)
	quit(1 if bad > 0 else 0)
