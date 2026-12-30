extends SceneTree
## Every player of an online room can sign off their own station on the review, whoever holds it: the review is the
## pilot's step, and locking it for the others also locked their own "Approve", so a room with two people could never
## launch. Their own button works; another player's does not.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/signoff.gd
## check: ok signoff


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var state: Node = root.get_node("GameState")
	var data = load("res://scripts/core/game_data.gd")
	var Online = load("res://scripts/net/room_online.gd")
	var Mem = load("res://scripts/net/transport_memory.gd")
	var at := -1
	for i in data.STEPS.size():
		if data.STEPS[i].id == "revision":
			at = i
	var bad := 0
	for mine in data.ROLE_ORDER:
		var other: String = "pilot" if mine != "pilot" else "engineer"
		var room = Online.new()
		room.transport = Mem.new()
		state._set_room(room)
		room.create("Tester")
		room.poll(true)
		room.state.stations[mine] = {"kind": "human", "pid": room.me, "name": "Me"}
		room.state.stations[other] = {"kind": "human", "pid": "someone-else", "name": "Ana"}
		state.team_mode = true
		main.go("design", {"step": at})
		await process_frame
		await process_frame
		var buttons := {}
		for b in main.screen.find_children("*", "Button", true, false):
			if b.has_meta("signs") and not b.is_queued_for_deletion():
				buttons[b.get_meta("signs")] = b
		if not buttons.has(mine) or buttons[mine].disabled:
			bad += 1
			print("FAIL signoff: the %s cannot press their own Approve" % mine)
		else:
			buttons[mine].pressed.emit()
			for i in 3:
				room.poll(true)
				await process_frame
			if not room.state.approvals.get(mine, false):
				bad += 1
				print("FAIL signoff: the %s's approval did not reach the room" % mine)
		if buttons.has(other) and is_instance_valid(buttons[other]) and not buttons[other].disabled:
			bad += 1
			print("FAIL signoff: the %s can sign for the %s" % [mine, other])
		main.go("menu")
		await process_frame
	print("ok signoff" if bad == 0 else "FAILED signoff %d" % bad)
	quit(1 if bad > 0 else 0)
