extends SceneTree
## Artemis I's climb (scripts/flight/ascent.gd, fly_timeline): a pilot who touches nothing and stages on each call gets
## boosters and core stage empty at NASA's times [S-artemis-timeline], reaches orbit after them, and never breaks up.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/sls_climb.gd
## check: ok sls_climb

const Ascent := preload("res://scripts/flight/ascent.gd")

var bad := 0


func fail(m: String) -> void:
	print("FAIL sls_climb: ", m)
	bad += 1


func _initialize() -> void:
	var L: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/artemis1.json")).launch
	for reaction in [0.5, 4.0]:   # a quick pilot, and the flight computer staging for a slow one
		var m = Ascent.new()
		m.setup("heavy", 26520.0, "leo")
		m.fly_timeline(float(L.srb_sep_s), float(L.core_sep_s))
		var empty := []
		var wait := 0.0
		var real := 0.0
		var top := 0.0
		while real < 1500.0 and not (m.orbit or m.broken or m.crashed):
			m.step(0.05, 0.0, 1.0)
			real += 0.05
			top = maxf(top, m.h)
			if m.wants_stage():
				if wait == 0.0:
					empty.append(m.t)
				wait += 0.05
				if wait > reaction:
					m.stage()
					wait = 0.0
		print("sls_climb: reaction %.1f s · empty at %s · orbit %s at %.0f s, %.0f km (top %.0f) · stress %.0f · by craft %.0f m/s" % [reaction,
				str(empty.map(func(x): return snappedf(x, 1.0))), m.orbit, m.t, m.h / 1000.0, top / 1000.0, m.max_stress, m.by_craft])
		if empty.size() != 2 or absf(empty[0] - float(L.srb_sep_s)) > 3.0 or absf(empty[1] - float(L.core_sep_s)) > 3.0:
			fail("the stages do not empty at NASA's times")
		if not m.orbit or m.broken or m.t < float(L.core_sep_s):
			fail("no orbit after the core stage")
		if m.by_craft > 1.0:
			fail("the rocket does not finish the climb itself")
		if m.max_stress > Ascent.STRESS_WARN or top > 260000.0:
			fail("a hands-off climb goes too high or strains the rocket")
	print("ok sls_climb: boosters and core empty on NASA's times, then orbit" if bad == 0 else "FAILED sls_climb %d" % bad)
	quit(1 if bad > 0 else 0)
