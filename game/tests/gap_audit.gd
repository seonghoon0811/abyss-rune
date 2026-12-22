extends SceneTree
## 틈 점검(g1.3.195): 막힌 것 사이 빈 틈(너비 0.9~1.6m, 가로·세로·두 대각)의 가운데 칸이 걸을 수 있나. godot --headless -s res://tests/gap_audit.gd
func _initialize() -> void:
	World.spawn_default = false
	var d := GameData.load_default()
	var tot := 0
	var shut := 0
	for id: String in ["field_01", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		var w := World.new(d, 7, id)
		var g := w.nav
		var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
		var n := 0
		var bad := 0
		for y in range(2, g.h - 2, 2):
			for x in range(2, g.w - 2, 2):
				if g.raw[y * g.w + x] == 0:
					continue
				for dv: Vector2i in dirs:
					# 양쪽으로 막힌 칸까지
					var a := 0
					while a < 8 and g.raw[(y - dv.y * (a + 1)) * g.w + x - dv.x * (a + 1)] == 1:
						a += 1
					var bb := 0
					while bb < 8 and g.raw[(y + dv.y * (bb + 1)) * g.w + x + dv.x * (bb + 1)] == 1:
						bb += 1
					if a >= 8 or bb >= 8 or absi(a - bb) > 1:
						continue
					var wid := float(a + bb + 1) * g.cell * Vector2(dv).length()
					if wid < 0.9 or wid > 1.6:
						continue
					n += 1
					if g.walk[y * g.w + x] == 0:
						bad += 1
		print("%s: 틈 %d · 막힘 %d" % [id, n, bad])
		tot += n
		shut += bad
	print("GAPS 합계 틈 %d · 막힘 %d (%.0f%%)" % [tot, shut, 100.0 * shut / maxf(tot, 1)])
	quit(0)
