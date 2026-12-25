extends Node
## The picture people see when the game's link is shared (web/share.jpg, 1200 x 630): the crew in their ship, drawn by
## the game itself, with its name. Development only, needs a window. web/shell.html names the file; pack-web.py copies it.
## Run: tools/dev/godot.sh --path . --resolution 1200x630 res://tests/look/sharecard.tscn
const Kit := preload("res://scripts/ui/kit.gd")


var wide := 1200.0        ## The canvas's own width: the window's size is scaled to it.


func _ready() -> void:
	var g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.go("crew_gallery", {"back": "menu"})
	await get_tree().create_timer(1.0).timeout
	g.root_ui.visible = false
	g.world.cam_free = false
	g.world.cam.fov = 38.0
	g.world.cam.position = Vector3(0.0, 0.8, 3.1)
	g.world.cam.look_at(Vector3(0.0, 0.93, 0.0), Vector3.UP)
	var crew: Array = g.screen.root.get_children()
	for i in crew.size():     # closer together than in the gallery, turned a little toward the middle
		crew[i].position.x = (i - 1.5) * 0.82
		crew[i].rotation.y = -(i - 1.5) * 0.12
		crew[i].get_child(0).set_mood("curious" if i == 1 else "proud")
		crew[i].get_child(0)._blink_in = 60.0   # nobody blinks in the picture
	var layer := CanvasLayer.new()
	add_child(layer)
	var shade := TextureRect.new()     # darker at the top, so the name reads over the ship
	var grad := Gradient.new()
	grad.set_color(0, Color(0.008, 0.02, 0.043, 0.92))
	grad.set_color(1, Color(0.008, 0.02, 0.043, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0, 1)
	shade.texture = tex
	wide = get_viewport().get_visible_rect().size.x
	shade.size = Vector2(wide, wide * 0.3)
	layer.add_child(shade)
	_line(layer, "[center]Farpoint [color=#78b8ff]HORIZON[/color][/center]", 0.08, 0.026, Kit.FONT_T)
	_line(layer, "[center]Build it. Launch it. Land it. A free space game in your browser.[/center]", 0.027, 0.135, Kit.FONT_B)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://web/share.jpg", 0.88)
	print("wrote web/share.jpg")
	get_tree().quit()


## A centred line of text; its size and height on the card are shares of the card's width.
func _line(parent: Node, text: String, share: float, y: float, font: Font) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.text = text
	l.scroll_active = false
	l.position = Vector2(0, y * wide)
	l.size = Vector2(wide, share * wide * 1.6)
	l.add_theme_font_override("normal_font", font)
	l.add_theme_font_size_override("normal_font_size", roundi(share * wide))
	parent.add_child(l)
