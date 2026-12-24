extends SceneTree
## 걷기 점검(g1.3.100): 지도마다 '보이는데 못 가는 곳'을 그림과 숫자로 뽑는다.
##   godot --headless --path game -s res://tests/nav_audit.gd -- --out=/tmp/audit [--px=4]
## 색: 검정 = 모양 밖 · 회색 = 막힌 것 · 초록 = 걸을 수 있음 · 빨강 = 비었는데 못 감(벽 여백 1칸 넘게 떨어진 곳)
##     노랑 = 작은 지도엔 길로 그려지는데 못 감(작은 소품 막힘은 지도에 안 그리므로 그건 뺌)

var _out := "/tmp/audit"
var _px := 4


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--px="):
			_px = int(arg.substr(5))
	DirAccess.make_dir_recursive_absolute(_out)
	World.spawn_default = false
	var d := GameData.load_default()
	for id: String in ["field_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02", "monastery_01", "monastery_02", "monastery_03", "hanui_hold"]:
		var w := World.new(d, 7, id)
		_audit(w)
	quit(0)


func _audit(w: World) -> void:
	var n := w.nav
	var img := Image.create(n.w, n.h, false, Image.FORMAT_RGB8)
	var free := 0
	var walk := 0
	var red := 0
	var far := n.clearance + n.cell * 1.5
	var k := ceili(far / n.cell)
	for y in n.h:
		for x in n.w:
			var i := y * n.w + x
			var c := Color(0.03, 0.03, 0.04)
			if n.raw[i] == 1:
				free += 1
				if n.walk[i] == 1:
					walk += 1
					c = Color(0.15, 0.45, 0.2)
				else:
					# 벽 여백(clearance + 1칸) 안이면 자연스러운 여백, 밖이면 '비었는데 못 감'
					var near_wall := false
					for dy in range(-k, k + 1):
						for dx in range(-k, k + 1):
							var q := Vector2i(x + dx, y + dy)
							if Vector2(dx, dy).length() * n.cell <= far and n.in_grid(q) and n.raw[q.y * n.w + q.x] == 0:
								near_wall = true
								break
						if near_wall:
							break
					if near_wall:
						c = Color(0.25, 0.3, 0.25)
					else:
						c = Color(0.95, 0.15, 0.1)
						red += 1
			else:
				var p := n.center_of(Vector2i(x, y))
				if w.map.inside_areas(p):
					c = Color(0.4, 0.4, 0.42)
			img.set_pixel(x, y, c)
	img.resize(n.w * _px / 2, n.h * _px / 2, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [_out, w.map.id])
	print("%s %s  격자 %dx%d  빈 칸 %d  걷기 %d  비었는데 못 감 %d (%.1f m²)  섬 %d  굽기 %dms" % [
		w.map.id, w.map.name, n.w, n.h, free, walk, red, red * n.cell * n.cell, n.islands, n.build_ms])
