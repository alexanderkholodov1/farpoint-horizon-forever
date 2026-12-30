extends SceneTree
## A rocket built in an online room reaches the other players: whoever holds the launcher's station, host or guest,
## uses their own rocket in the builder, and the other machine gets that same rocket, part by part, not only the
## launcher's name. Without the parts, the other player flew a stock medium launcher in its place.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/room_rocket.gd
## check: ok room rocket


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var state: Node = root.get_node("GameState")
	var Online = load("res://scripts/net/room_online.gd")
	var Mem = load("res://scripts/net/transport_memory.gd")
	var Rocket = load("res://scripts/craft/rocket_design.gd")
	var Mission = load("res://scripts/core/mission.gd")
	var bad := 0
	for builder_is_host in [true, false]:
		var host = Online.new()
		host.transport = Mem.new()
		var guest = Online.new()
		guest.transport = Mem.new()
		var mine = host if builder_is_host else guest   # the room of the machine under test
		var theirs = guest if builder_is_host else host
		state._set_room(mine)
		Rocket.current = null
		state.mission.from_dict({"launcher": "ride", "orbit": "sso", "rocket": {}})
		host.create("Host")
		host.poll(true)
		guest.join(host.code, "Guest")
		for i in 3:
			guest.poll(true)
			host.poll(true)
		mine.take("engineer")
		for i in 3:
			guest.poll(true)
			host.poll(true)
		host.start_design(state.mission.to_dict())
		for i in 3:
			host.poll(true)
			guest.poll(true)
		main.go("builder", {"back_step": 7})
		await process_frame
		main.screen._preset("heavy")
		main.screen._use()
		await process_frame
		for i in 4:
			guest.poll(true)
			host.poll(true)
		var want: Dictionary = Rocket.data().presets.heavy
		var who := "host" if builder_is_host else "guest"
		var got: Dictionary = theirs.state.mission
		Rocket.current = null   # the other machine has built nothing of its own
		var m = Mission.new()
		m.from_dict(got)
		if got.get("launcher") != "custom" or Rocket.current == null or Rocket.current.stack != want.stack or Rocket.current.boosters != want.boosters:
			bad += 1
			print("FAIL room rocket: built by the %s, the other player has launcher %s and rocket %s" % [who, got.get("launcher"), "none" if Rocket.current == null else str(Rocket.current.stack)])
		if state.mission.launcher != "custom":
			bad += 1
			print("FAIL room rocket: built by the %s, their own choice was lost (%s)" % [who, state.mission.launcher])
		main.go("menu")
		await process_frame
	print("ok room rocket" if bad == 0 else "FAILED room rocket %d" % bad)
	quit(1 if bad > 0 else 0)
