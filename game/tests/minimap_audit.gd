extends SceneTree
## 작은 지도 정직성 점검(g1.3.100): 예전 방식(모양 그대로) 지도와 새 방식(실제로 걸어 닿는 칸만) 지도를 겹쳐
## 지운 곳(= 예전엔 길로 그려졌는데 못 가던 곳)을 빨강으로 찍는다.
##   godot --headless --path game -s res://tests/minimap_audit.gd -- --out=/tmp/mmaudit

var _out := "/tmp/mmaudit"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	World.spawn_default = false
	var d := GameData.load_default()
	for id: String in ["field_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03"]:
		var w := World.new(d, 7, id)
		var old_mm := Minimap.new()
		old_mm.prebuild(w.map)
		var new_mm := Minimap.new()
		new_mm.world = w
		new_mm.prebuild(w.map)
		var a: Image = (old_mm.get("_bases") as Dictionary)[id][0]
		var b: Image = (new_mm.get("_bases") as Dictionary)[id][0]
		var img := Image.create(a.get_width(), a.get_height(), false, Image.FORMAT_RGB8)
		var removed := 0
		for y in a.get_height():
			for x in a.get_width():
				var ca := a.get_pixel(x, y)
				var cb := b.get_pixel(x, y)
				var c := Color(0.04, 0.04, 0.05)
				if cb.r > 0.5:
					c = Color(0.55, 0.5, 0.4) if cb.g > 0.3 else Color(0.3, 0.28, 0.24)
				elif ca.r > 0.5:
					c = Color(0.95, 0.2, 0.1)
					removed += 1
				elif ca.b > 0.5:
					c = Color(0.18, 0.2, 0.3)
				img.set_pixel(x, y, c)
		img.save_png("%s/%s.png" % [_out, id])
		print("%s  지운 칸 %d (%.0f m²)" % [id, removed, removed / (Minimap.RES * Minimap.RES)])
		old_mm.free()
		new_mm.free()
	quit(0)
