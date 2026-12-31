extends SceneTree
## Startup check (issue #21): what the game loads before the menu stays what the menu needs. Loading every screen's
## script at startup loaded everything they preload (models, the Moon, the sharp region of the Earth) and froze the
## browser for seconds before the menu (Chrome: "the page does not respond").
## It asserts: the screens are found as paths and none is loaded by finding them; loading the flow (main.gd) does not
## load the Moon's maps nor the region's; an Earth gets its region a few frames later, and a second Earth at once.
## It does not measure time: tools/dev/tour-web.sh and a browser do (docs/guides/testing.md).
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/startup.gd
## check: ok startup

const HEAVY := ["res://assets/textures/moon_color.jpg", "res://assets/textures/moon_normal.jpg",
	"res://assets/textures/earth_region_day.jpg", "res://assets/textures/earth_region_relief.jpg",
	"res://assets/textures/earth_region_clouds.jpg"]
var fails: Array[String] = []
var mat: ShaderMaterial
var frames := 0


func _initialize() -> void:
	var screens: Dictionary = load("res://scripts/core/found.gd").screens()
	if screens.size() < 10:
		fails.append("only %d screens found" % screens.size())
	for id in screens:
		if not screens[id] is String:
			fails.append("screen %s is found as a loaded script, not a path" % id)
		elif ResourceLoader.has_cached(screens[id]):
			fails.append("finding the screens loaded %s" % screens[id])
	load("res://scripts/core/main.gd")
	for p in HEAVY:
		if ResourceLoader.has_cached(p):
			fails.append("loading the flow (main.gd) loaded %s" % p)
	var earth: Node3D = load("res://scripts/world/space_builder.gd").make_earth(1.0)
	root.add_child(earth)
	mat = earth.get_node("Surface").get_child(0).get_active_material(0)
	if _has_region(mat):
		fails.append("the first Earth has its region at once: its maps were loaded in the same frame")


func _process(_d: float) -> bool:
	frames += 1
	if frames < 6:
		return false
	if not _has_region(mat) or mat.get_shader_parameter("region_day") == null:
		fails.append("the Earth has no region after 6 frames")
	var second: Node3D = load("res://scripts/world/space_builder.gd").make_earth(1.0)
	var m2: ShaderMaterial = second.get_node("Surface").get_child(0).get_active_material(0)
	if not _has_region(m2):
		fails.append("a second Earth waits for its region although the maps are loaded")
	second.free()
	print("ok startup" if fails.is_empty() else "FAIL startup: " + "; ".join(fails))
	return true


## A material's region is on when its rect is set and not zero (a parameter never set reads null).
func _has_region(m: ShaderMaterial) -> bool:
	var r = m.get_shader_parameter("region_rect")
	return r is Vector4 and r != Vector4.ZERO
