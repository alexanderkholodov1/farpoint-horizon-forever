extends Node
## What a frame of the heavy screens is spent on, in a browser: each screen as it is, then with one thing switched off
## at a time. "PROBE <screen> <what is off> <ms a frame> cpu=<ms of scripts> draws= tris=". See tools/dev/tour-web.sh.
const HEAVY := {"a": ["launch", "landing"], "b": ["apollo13", "crew_gallery"], "c": ["sts61", "flight"]}
var g


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	await _wait(2.0)
	var part := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('part') || 'a'", true))
	GameState.start_solo()
	GameState.start_mission("moon_south_pole")
	GameState.begin_flight(GameState.mission.compute(), 7)
	GameState.last_sim.launch_failed = false
	for id in HEAVY[part]:
		g.go(id, {"back": "menu"})
		await _wait(5.0 if id != "flight" else 12.0)
		await _measure(id, "nothing")
		var kit = load("res://scripts/ui/kit.gd")
		var glass: Shader = kit.frost().shader
		kit.frost().shader = null
		await _measure(id, "frosted glass")
		kit.frost().shader = glass
		g.root_ui.visible = false
		await _measure(id, "interface")
		g.root_ui.visible = true
		for p in g.root_ui.find_children("*", "PanelContainer", true, false):
			if p.is_visible_in_tree() and p.size.x * p.size.y > 9000.0:
				p.modulate.a = 0.0   # laid out as before, not drawn
				await _measure(id, "drawing panel %dx%d at %d,%d" % [p.size.x, p.size.y, p.global_position.x, p.global_position.y], 0.7)
				p.modulate.a = 1.0
		for l in g.find_children("*", "Light3D", true, false).filter(func(x): return x.shadow_enabled):
			if l is DirectionalLight3D:
				l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				await _measure(id, "sun 4 splits -> 2")
				l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				await _measure(id, "sun 4 splits -> 1")
			elif l is OmniLight3D:
				l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
				await _measure(id, "lamp 6 faces -> 2")
			l.shadow_enabled = false
			await _measure(id, "shadow of %s" % l.get_class())
	print("TOUR end")


func _measure(id: String, off: String, secs := 1.0) -> void:
	await _wait(0.3)
	var n := 0
	var cpu := 0.0
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < int(secs * 1e6):
		await get_tree().process_frame
		n += 1
		cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	print("TOUR probe %s without %s: %.1f ms cpu=%.1f draws=%d tris=%d" % [id, off, (Time.get_ticks_usec() - t0) / 1000.0 / n, cpu / n,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout
