extends SceneTree
## 뜸·묻힘 점검(g1.3.163, 성훈 님 12-21 「판잣집이 돌 기단째 떠 있다」): 들판·지하 필드의 소품(모델)을 놓는 자리
## 발자국 네 귀·가운데의 땅 높이(FieldTerrain)를 재어, 모델 밑면(땅 높이 0에 놓음)과 땅이 얼마나 어긋나는지 본다.
## 뜸 = 발자국 어딘가가 땅보다 0.25m 넘게 위 · 묻힘 = 땅이 모델 높이의 40% 넘게 덮음.
##   godot --headless --path game -s res://tests/float_audit.gd -- [--maps=field_01,under_01]

var _maps: PackedStringArray = ["field_01", "under_01", "monastery_01"]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--maps="):
			_maps = arg.substr(7).split(",")
	var d := GameData.load_default()
	for id: String in _maps:
		var mv := MapView.new()
		mv.map = d.map(id)
		mv._build_distance()
		mv.compute_terrain()
		if mv.terrain == null:
			print(id, ": 높낮이 없음")
			continue
		var n_float := 0
		var n_bury := 0
		for pr: Dictionary in mv.map.props:
			var model := str(pr.get("m", ""))
			if model in ["npc", "animal", "blocker", ""] or not pr.has("at") or bool(pr.get("sunk", false)):
				continue
			if not ResourceLoader.exists(mv.kit.path_of(model)) if mv.kit.has_method("path_of") else false:
				continue
			var bb := mv.kit.aabb(model)
			var w := float(pr.get("w", -1.0))
			var s := w / maxf(bb.size.x, bb.size.z) if w > 0.0 else 1.0
			var yaw := deg_to_rad(float(pr.get("yaw", 45.0)))
			var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
			var hx := bb.size.x * s * 0.5
			var hz := bb.size.z * s * 0.5
			var lo := INF
			var hi := -INF
			for a: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				for b: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					var loc := Vector2(a * hx, b * hz).rotated(-yaw)
					var h := mv.terrain.height_at(at + loc)
					lo = minf(lo, h)
					hi = maxf(hi, h)
			var base := mv.prop_ground(model, at, w, yaw)   # g1.3.180: 소품은 발자국 가장 낮은 땅에 놓임
			lo -= base
			hi -= base
			var tall := bb.size.y * (s if w > 0.0 else 1.0)
			var tag := ""
			if lo < -0.25:
				tag = "뜸 %.2fm" % -lo
				n_float += 1
			if hi > maxf(0.4 * tall, 0.35):
				tag += " 묻힘 %.2fm/%.1fm" % [hi, tall]
				n_bury += 1
			if tag != "":
				print("  %s %s (%.1f,%.1f) 크기 %.1f×%.1f×%.1f %s  구역 %s" % [id, model, at.x, at.y, hx * 2, hz * 2, tall, tag, str(mv.map.zone_at(at).get("name", "-"))])
		print("%s: 뜸 %d · 묻힘 %d" % [id, n_float, n_bury])
		mv.free()
	quit(0)
