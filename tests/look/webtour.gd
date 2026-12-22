extends Node
## Every screen of the game, one after another, in a browser, with how long its frames take: the web build is another
## engine (tools/engine/) on another renderer, so what runs in the editor proves nothing about it. Prints one line a
## screen, "TOUR <screen> first=<ms to its third frame> avg=<ms> p95=<ms> max=<ms> draws=<n> tris=<n>", and "TOUR end".
## Build and run it with tools/dev/tour-web.sh (development only: the released game does not carry it).
const PARTS := {
	"a": ["menu", "chapters", "missions", "design", "builder", "launch", "flight", "landing", "operation", "report"],
	"b": ["apollo13", "sts61", "pathfinder", "lcross", "dart", "artemis1", "story", "crew_gallery", "credits_film"],
}
const SECONDS := 4.0
var g
var times: PackedFloat32Array = []
var last := 0


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if last > 0:
		times.append((now - last) / 1000.0)
	last = now


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	await _wait(2.0)
	var part := "a"
	if OS.has_feature("web"):
		part = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('part') || 'a'", true))
	GameState.start_solo()
	GameState.start_mission("moon_south_pole")
	for id in PARTS[part]:
		if id in ["launch", "flight", "landing", "operation", "report"]:
			GameState.begin_flight(GameState.mission.compute(), 7)
			GameState.last_sim.launch_failed = false
		var args := {}
		if id == "design":
			args = {"step": 3}
		elif id == "story":
			args = {"chapter": "apollo13", "scenes": ["intro"], "back": "menu"}
		elif id in PARTS.b:
			args = {"back": "menu"}
		if not g.SCREENS.has(id):
			print("TOUR %s NO SUCH SCREEN" % id)
			continue
		var t0 := Time.get_ticks_msec()
		g.go(id, args)
		for i in 3:
			await get_tree().process_frame
		var first := Time.get_ticks_msec() - t0
		if g.screen.has_method("_start_descent"):
			g.screen._start_descent()
		elif g.screen.has_method("_show_brief"):
			g.screen._start()
		await _wait(0.5)
		times.clear()
		await _wait(SECONDS)
		var s := times.duplicate()
		s.sort()
		var sum := 0.0
		for x in s:
			sum += x
		print("TOUR %s first=%d avg=%.1f p95=%.1f max=%.0f draws=%d tris=%d" % [id, first, sum / s.size(), s[int(s.size() * 0.95)], s[-1],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("TOUR end")


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout
