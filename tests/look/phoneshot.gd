extends Node
## Every chapter on a phone in landscape (development only, needs a window): its story, its card, each moment that
## needs the player, and its results. Saves shots/<tag>_<name>.png, prints every panel or label that leaves the screen
## and every two panels that cover each other, and always quits. One chapter per run, so runs go side by side:
## Run: FIT_CSS_H=390 TOUCH_KEYS=1 tools/dev/godot.sh --path . --resolution 1266x585 res://tests/look/phoneshot.tscn -- <tag> <chapter> [es]
const Kit := preload("res://scripts/ui/kit.gd")
const PHASES := {
	"apollo13": [["play", ""], ["won", "_win"], ["lost", "_lose"], ["photo", "_show_photo"]],
	"sts61": [["play", ""], ["lost", "_lose"], ["focus", "_start_focus"], ["photo", "_show_photo"]],
	"pathfinder": [["brief", ""], ["descent", "_start_descent"], ["bounces", "_start_bounces"], ["lost", "_lose"], ["photo", "_show_photo"]],
	"lcross": [["brief", ""], ["aim", "_start"], ["plume", "_start_plume"], ["dive", "_start_dive"], ["lost", "_lose"], ["result", "_show_result"]],
	"dart": [["brief", ""], ["find", "_start"], ["measure", "_start_measure"], ["lost", "_lose"], ["result", "_show_result"]],
	"artemis1": [["brief", ""], ["count", "_start"], ["climb", "_start_climb"], ["flyby", "_start_flyby"], ["earth", "_start_earth"], ["far", "_start_far"], ["entry", "_start_entry"], ["chutes", "_start_chutes"], ["lost", "_lose"], ["result", "_show_result"]],
}
var g
var tag := "phone"


func wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir, tag, what])
	_check(what)


## What a player would see wrong: something past an edge, or a panel over another.
func _check(what: String) -> void:
	var room := get_viewport().get_visible_rect().grow(2.0)
	var boxes: Array = []
	var modal: Node = null   # what a card's shade covers is not read by anyone
	for c in g.screen.find_children("*", "ColorRect", true, false):
		if c.is_visible_in_tree() and c.color.a > 0.4 and c.size.x > room.size.x - 10.0:
			modal = c
	for c in g.screen.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.size.x < 4.0 or not (c is PanelContainer or c is Button or c is Label):
			continue
		if modal and not c.is_greater_than(modal):
			continue
		if c is Label and c.text.strip_edges() == "":
			continue
		var r: Rect2 = c.get_global_rect()
		if not room.encloses(r):
			print("OUT %s: %s %s" % [what, _name(c), r])
		var inside := false
		for b in boxes:
			if b[0].is_ancestor_of(c):
				inside = true
		if not inside and not (c is Label and c.anchor_right - c.anchor_left > 0.9):
			boxes.append([c, r])
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var x: Rect2 = boxes[i][1].intersection(boxes[j][1])
			if x.size.x > 4.0 and x.size.y > 4.0:
				print("OVER %s: %s / %s by %s" % [what, _name(boxes[i][0]), _name(boxes[j][0]), x.size])
	print("shot ", what)


func _name(c: Node) -> String:
	if c is Label or c is Button:
		return "[%s]" % c.text.left(40)
	for l in c.find_children("*", "Label", true, false):
		if l.text != "":
			return "panel[%s]" % l.text.left(40)
	return c.get_class()


func _ready() -> void:
	get_tree().create_timer(75.0).timeout.connect(func(): get_tree().quit())
	var a := OS.get_cmdline_user_args()
	tag = a[0]
	var id: String = a[1]
	if a.size() > 2:
		TranslationServer.set_locale(a[2])
	g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	await wait(1.0)
	if a.size() > 2:
		TranslationServer.set_locale(a[2])
	for p in PHASES[id]:
		g.go(id, {"back": "menu"})
		await wait(0.8)
		var how: String = p[1]
		if how != "":
			if how != "_start" and how != "_start_descent":
				if g.screen.has_method("_show_brief"):
					g.screen.call("_start_descent" if id == "pathfinder" else "_start")
				await wait(0.3)
			if not g.screen.has_method(how):
				print("NO METHOD ", id, " ", how)
				continue
			if how == "_lose" and g.screen.has_method("_show_brief"):
				g.screen.call(how, "The airbags burst", "You touched the ground at 31 m/s. The real one landed at about 14 m/s.")
			else:
				g.screen.call(how)
			await wait(1.5)
		await shot("%s_%s" % [id, p[0]])
	get_tree().quit()
