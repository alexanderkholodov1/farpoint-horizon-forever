extends Node3D
## Farpoint HORIZON. The flow controller: it owns the 3D world and the UI root, and switches screens.
## Flow: menu -> team -> missions (CML 1) -> design (CML 2-4, with the rocket builder) -> launch -> [flight -> landing,
## for a mission that lands] -> operation -> report.
## Each screen is a script in scripts/screens/ (see screen.gd); the shared state is the autoload GameState.

const World := preload("res://scripts/world/world.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Screen := preload("res://scripts/screens/screen.gd")
const Found := preload("res://scripts/core/found.gd")

## Every screen and overlay by id, with its script's path, found in scripts/screens/ at startup (scripts/core/found.gd).
## A screen's script is loaded when it first opens, never all at startup (see Found.screens). A new screen is only a new
## file there, named after its id; nothing to register. An overlay is a screen opened with overlay(id).
var SCREENS := {}

var world: World
var ui: CanvasLayer
var root_ui: Control
var fade_rect: ColorRect
var screen: Screen          ## The current screen.
var screen_id := ""
var launching := false      ## A launch is fading in: a second click on the launch button does nothing.
## The screens of a mission where Esc opens the pause card (scripts/screens/pause.gd) and stops time (issue #65).
const PAUSABLE := ["design", "builder", "launch", "flight", "landing", "operation"] + STORY_MISSIONS
## The story's missions: their pause card restarts them or leaves to where they were opened from (their `back`).
const STORY_MISSIONS := ["apollo13", "sts61", "pathfinder", "lcross", "dart", "artemis1", "reentry"]


func _ready() -> void:
	add_to_group("main")
	randomize()
	SCREENS = Found.screens()
	GameState.trace("inicio")
	world = World.new()
	add_child(world)
	world.setup()
	GameState.trace("mundo listo")
	_setup_ui()
	_fit_screen()
	get_window().size_changed.connect(_fit_screen)
	GameState.trace("interfaz lista")
	go("menu")
	GameState.trace("menu listo")


func _setup_ui() -> void:
	# the web engine carries no built-in font (tools/engine/): a control outside a themed layer would draw hex boxes
	ThemeDB.fallback_font = Kit.FONT_R
	ui = CanvasLayer.new()
	add_child(ui)
	root_ui = Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.theme = Kit.build_theme()
	ui.add_child(root_ui)
	var top := CanvasLayer.new()
	top.layer = 10
	add_child(top)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(fade_rect)


# ===================================================================================== SCREENS OF EVERY SIZE (issue #76)
var turn_card: Control
const MIN_SCALE := 0.8
## The phone adaptation (bigger text, compact layouts, the turn card) is off by the team's decision of 2026-11-15: on a
## phone the game is drawn as on a laptop, only smaller, so nothing covers anything. The compact layouts stay in the
## code, off; true turns them on again.
const PHONE_ADAPT := true

## The interface grows on small screens so its text stays readable (a phone in landscape is about 390 CSS pixels tall:
## the 1600 x 900 layout shrunk to it makes 13 px text about 6 px), and a phone held upright is asked to turn: the
## game's panels are laid out for a wide screen. Layouts were checked at 1.25 (shots/dev_phone125_*).
func _fit_screen() -> void:
	if not PHONE_ADAPT:
		if absf(get_window().content_scale_factor - 1.0) > 0.01:
			get_window().content_scale_factor = 1.0
		if Kit.compact:
			Kit.set_compact(false)
		if turn_card:
			turn_card.visible = false
		return
	var px: Vector2 = Vector2(DisplayServer.window_get_size())
	var css_h: float = px.y / maxf(DisplayServer.screen_get_scale(), 1.0)
	if OS.has_feature("web"):
		var h = JavaScriptBridge.eval("window.innerHeight", true)
		if h != null and float(h) > 0.0:
			css_h = float(h)
	if OS.get_environment("FIT_CSS_H") != "":   # a test sets the CSS height of the screen it stands for
		css_h = float(OS.get_environment("FIT_CSS_H"))
	# text is never drawn below 80 % of its design size in CSS pixels: 1600 x 900 shrunk to a 390 px tall phone would
	# be 43 %, so short screens get a bigger interface (the screens lay themselves out for the space left, Kit.compact)
	var factor := maxf(1.0, MIN_SCALE * 900.0 / maxf(css_h, 200.0))
	# but the room stays at least 1000 units wide, or a narrow phone (667 px across) cannot hold the three columns of
	# the design side by side: there the text gives a little instead (issue #93)
	factor = maxf(1.0, minf(factor, 0.9 * (px.x / maxf(px.y, 1.0))))
	var upright: bool = px.x < px.y * 1.05
	if upright:
		factor = 3.0   # only the turn card is seen: big enough to read on a phone held upright
	if absf(get_window().content_scale_factor - factor) > 0.01:
		get_window().content_scale_factor = factor
	# the room the layout has once scaled: short (a phone in landscape) means compact
	var room: Vector2 = px / maxf(factor * minf(px.x / 1600.0, px.y / 900.0), 0.001)
	var short: bool = not upright and room.y < 640.0
	if short != Kit.compact:
		Kit.set_compact(short)
		if root_ui:
			root_ui.theme = Kit.build_theme()
		if screen_id in ["menu", "missions"]:
			go.call_deferred(screen_id)   # drawn again for the room it has now
	if upright and turn_card == null:
		turn_card = _make_turn_card()
	if turn_card:
		turn_card.visible = upright


func _make_turn_card() -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.04, 1.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.theme = Kit.build_theme()
	layer.add_child(shade)
	var v := Kit.vbox(16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(v)
	for t in [["↺", 120, Kit.C_GOLD], [tr("Turn your device sideways"), Kit.T_STAT + 10, Kit.C_ON_DARK], [tr("Farpoint HORIZON is made for a wide screen."), Kit.T_LEAD + 6, Color(Kit.C_ON_DARK, 0.75)]]:
		var l := Kit.lbl(t[0], t[1], t[2], Kit.FONT_T, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	return shade


## Esc pauses a mission (a screen that uses Esc itself handles it first and this never sees it).
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE 			and screen_id in PAUSABLE and not get_tree().paused and not launching:
		get_viewport().set_input_as_handled()
		overlay("pause")


func _process(delta: float) -> void:
	world.update(delta)
	if screen and is_instance_valid(screen):
		screen.process(delta)


# ===================================================================================== FLOW
## Leaves the current screen and enters screen `id` (a key of SCREENS) with args.
func go(id: String, args := {}) -> void:
	if screen and is_instance_valid(screen):
		screen.exit()
		screen.queue_free()
	world.cam_free = true
	screen_id = id
	screen = _make(id, root_ui)
	GameState.phase = id
	screen.enter(args)
	# a finger has no Esc key; on a phone the missions place their own button (Kit.phone_top), the re-entry has none
	if id in STORY_MISSIONS and Kit.touch() and (not Kit.compact or id == "reentry"):
		var pause := Kit.pause_btn()
		Kit.place(pause, 0, 0, 0, 0, Kit.MARGIN, Kit.MARGIN, Kit.MARGIN + 46, Kit.MARGIN + Kit.BTN_H)
		pause.name = "story_pause"
		screen.add_child(pause)
	_cover_opening()


var _openings := 0
## A heavy screen's first frame can take seconds in a browser: WebGL compiles every new shader the moment it is first
## drawn, and the page cannot answer meanwhile (Chrome then says the page does not respond). Each new material costs 0.4
## to 0.7 s on an ordinary laptop (Ryzen 5 7520U, Chrome, issue #21), and the menu alone has a dozen, so drawn all at
## once they froze the page for 6.6 s. Here the screen's 3D appears one new material per frame instead: the page
## answers between frames, and the total time is the same.
## The page shows its own sign meanwhile (web/shell.html, FPWait), which the browser keeps moving by itself. It has to
## be painted before the first heavy frame, so the game skips drawing for two; a screen that opens at once never shows it.
func _cover_opening() -> void:
	if not OS.has_feature("web"):
		return
	_openings += 1
	var mine := _openings
	var held := _hold_new_materials()
	JavaScriptBridge.eval("window.FPWait && FPWait.show(%s)" % JSON.stringify(tr("Setting the scene")), true)
	RenderingServer.render_loop_enabled = false
	for i in 2:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame   # the sky and the interface compile alone first: they cannot be split
	while not held.is_empty() and mine == _openings:
		held = _release_one_material(held)
		await get_tree().process_frame
	_release(held)   # a newer opening took over: what this one still held is drawn again at once
	for i in 3:
		await get_tree().process_frame
	if mine == _openings:
		JavaScriptBridge.eval("window.FPWait && FPWait.hide()", true)


const _HIDDEN := 1.0e30          ## A visibility_range_begin no camera is ever beyond: the node is not drawn.
var _compiled := {}              ## Material keys already drawn once in this session: their shaders are compiled.

## Stops drawing every visible 3D node of the world whose material has not been drawn yet. Returns [node, its
## visibility_range_begin] pairs. visibility_range_begin, not visible, so a screen that shows or hides its nodes meanwhile
## keeps doing so (no script uses visibility ranges).
func _hold_new_materials() -> Array:
	var held := []
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var g := n as GeometryInstance3D
		if g and g.is_visible_in_tree() and not _compiled.has(_material_key(g)):
			held.append([g, g.visibility_range_begin])
			g.visibility_range_begin = _HIDDEN
	return held


## Draws again, for the next frame, one held node with a material not drawn yet and every held node whose material is
## drawn already. Returns what is still held.
func _release_one_material(held: Array) -> Array:
	var rest := []
	var new_key := ""
	for h in held:
		if not is_instance_valid(h[0]):
			continue
		var key := _material_key(h[0])
		if _compiled.has(key):
			_release([h])
		elif new_key == "":
			new_key = key
			_compiled[key] = true
			_release([h])
		else:
			rest.append(h)
	return rest


func _release(held: Array) -> void:
	for h in held:
		if is_instance_valid(h[0]) and h[0].visibility_range_begin >= _HIDDEN * 0.5:   # stored as a 32-bit float: never exactly _HIDDEN
			h[0].visibility_range_begin = h[1]


## What decides which shader a node is drawn with, as far as a script can see it: the shader of a ShaderMaterial, or
## the features of a StandardMaterial3D that select its generated shader. Two nodes with the same key share a shader.
func _material_key(g: GeometryInstance3D) -> String:
	var mats := []
	if g.material_override:
		mats.append(g.material_override)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_active_material(i))
	var key := g.get_class() + (" skin" if g is MeshInstance3D and (g as MeshInstance3D).skin else "")
	for m in mats:
		if m is ShaderMaterial:
			key += " S%d" % (m.shader.get_instance_id() if m.shader else 0)
		elif m is BaseMaterial3D:
			var b: BaseMaterial3D = m
			key += " B%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d" % [b.transparency, b.shading_mode, b.cull_mode, b.blend_mode,
				b.depth_draw_mode, int(b.no_depth_test), int(b.vertex_color_use_as_albedo), int(b.emission_enabled),
				int(b.normal_enabled), b.billboard_mode, int(b.albedo_texture != null), int(b.disable_receive_shadows),
				int(b.metallic_texture != null or b.roughness_texture != null or b.emission_texture != null)]
		else:
			key += " -"
	return key


## Fades to black in out_time, goes to screen `id`, and fades back in in_time.
## The brand's horizon arc sweeps across the dark as the screen changes. `leg` [title, text] tells, on the dark, a part of
## the trip that is not flown on screen, so time never passes in silence (issue #7).
func go_faded(id: String, out_time: float, in_time: float, args := {}, leg := []) -> void:
	preload("res://scripts/ui/ui_sound.gd").play("whoosh", 0.1)
	var arc := preload("res://scripts/ui/horizon.gd").new()
	arc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	arc.offset_left = -420
	arc.offset_right = 420
	arc.offset_top = -40
	arc.offset_bottom = 40
	arc.thickness = 3.0
	arc.progress = 0.0
	arc.modulate.a = 0.0
	fade_rect.add_child(arc)
	var tw := arc.create_tween().set_parallel(true)
	tw.tween_property(arc, "modulate:a", 1.0, out_time)
	tw.tween_property(arc, "progress", 1.0, out_time + in_time * 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await fade(1.0, out_time).finished
	if not leg.is_empty():
		await _tell_leg(leg)
	go(id, args)
	fade(0.0, in_time)
	var tw2 := arc.create_tween()
	tw2.tween_property(arc, "modulate:a", 0.0, in_time)
	tw2.tween_callback(arc.queue_free)


const LEG_S := 4.5   ## Seconds a leg stays on the dark: enough to read its two lines.
func _tell_leg(leg: Array) -> void:
	var v := Kit.vbox(10)
	v.theme = root_ui.theme
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.offset_left = -440
	v.offset_right = 440
	v.offset_top = 60
	v.modulate.a = 0.0
	fade_rect.add_child(v)
	for t in [[leg[0], Kit.T_STAT, Kit.FONT_T, 1.0], [leg[1], Kit.T_LEAD, Kit.FONT_R, 0.8]]:
		var l := Kit.lbl(t[0], t[1], Color(Kit.C_ON_DARK, t[3]), t[2], true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var tw := v.create_tween()
	tw.tween_property(v, "modulate:a", 1.0, 0.4)
	tw.tween_interval(LEG_S)
	tw.tween_property(v, "modulate:a", 0.0, 0.4)
	await tw.finished
	v.queue_free()


## Opens overlay `id` (a key of OVERLAYS) on top of the current screen.
func overlay(id: String, args := {}) -> void:
	var o: Screen = _make(id, screen)
	o.enter(args)


var _scripts := {}     ## The screens' scripts loaded so far, by id: a screen opened again is not loaded again.
func _make(id: String, parent: Control) -> Screen:
	if not _scripts.has(id):
		_scripts[id] = load(SCREENS[id])
	var s: Screen = _scripts[id].new()
	s.main = self
	s.world = world
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return s


func fade(to: float, time: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", to, time)
	return tw


## Launches GameState's mission if it can fly: records the flight (GameState.begin_flight) and fades to the launch.
## In an online room the press only asks the room: every machine then launches with the same seed (`seed_value`), so
## everyone flies the same random events.
func launch(seed_value := -1) -> void:
	if launching:
		return
	var r: Dictionary = GameState.mission.compute()
	if seed_value < 0 and not GameState.can_launch(r):
		screen.toast(tr("Fix the red items first"), Kit.C_BAD)
		return
	if seed_value < 0 and GameState.room.is_online():
		GameState.room.request_launch(randi() % 1000000)
		return
	launching = true
	GameState.begin_flight(r, seed_value)
	preload("res://scripts/minigames/desk.gd").install(self)   # ground control during the flight (#9)
	await go_faded("launch", 0.5, 0.6)
	launching = false


var _frames_traced := 0
func _physics_process(_d: float) -> void:
	if _frames_traced < 3:
		_frames_traced += 1
		GameState.trace("frame %d dibujado" % _frames_traced)
