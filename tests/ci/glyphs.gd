extends SceneTree
## Every character the game can write is in its own fonts. In a browser there is no other font to borrow from: a missing
## one is an empty box there, while a computer running the game outside the browser hides it by borrowing.
## Reads the code (without its comments), the translations and the data; a text made at run time is not seen here.
## Run: tools/dev/godot.sh --headless --path . -s res://tests/ci/glyphs.gd
## check: glyphs ok: 0 characters outside the fonts

const FONTS := ["res://assets/fonts/Inter-Regular.otf", "res://assets/fonts/Inter-SemiBold.otf", "res://assets/fonts/InterDisplay-Bold.otf"]
var fonts: Array = []
var bad := {}
var files := 0


func _initialize() -> void:
	for f in FONTS:
		fonts.append(load(f))
	for d in ["res://scripts", "res://i18n", "res://data"]:
		_folder(d)
	for c in bad:
		print("not in the fonts: %s (U+%X) in %s" % [c, c.unicode_at(0), bad[c]])
	print("glyphs %s: %d characters outside the fonts, %d files read" % ["ok" if bad.is_empty() and files > 50 else "FAIL", bad.size(), files])
	quit(0 if bad.is_empty() and files > 50 else 1)


func _folder(path: String) -> void:
	for d in DirAccess.get_directories_at(path):
		_folder(path + "/" + d)
	for f in DirAccess.get_files_at(path):
		if f.get_extension() in ["gd", "csv", "json"]:
			files += 1
			var n := 0
			for line in FileAccess.get_file_as_string(path + "/" + f).split("\n"):
				n += 1
				_line(_no_comment(line) if f.ends_with(".gd") else line, "%s/%s:%d" % [path, f, n])


## The line up to the first # that is not inside quotes.
func _no_comment(line: String) -> String:
	var quote := ""
	var i := 0
	while i < line.length():
		var c := line[i]
		if quote != "":
			if c == "\\":
				i += 1
			elif c == quote:
				quote = ""
		elif c == "\"" or c == "'":
			quote = c
		elif c == "#":
			return line.left(i)
		i += 1
	return line


func _line(line: String, where: String) -> void:
	for i in line.length():
		var u := line.unicode_at(i)
		if u > 126 and not bad.has(line[i]) and not fonts.all(func(f): return f.has_char(u)):
			bad[line[i]] = where
