extends TestCase
## 소품 발자국 막힘(g1.3.100): 막힘을 모델 바닥 모양대로.


func test_footprints_cover_props() -> void:
	var feet := MapDef.footprints()
	check(feet.size() > 10, "발자국 표가 있다(tests/footprints.gd로 굽기)")
	var d := default_data()
	var missing: PackedStringArray = []
	for id: String in ["ash_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		var m := d.map(id)
		for pr in m.props:
			var model := str(pr["m"])
			if float(pr.get("r", 0.0)) > 0.0 and ResourceLoader.exists("res://assets/env/%s.glb" % model) \
					and not feet.has(model) and not (model in missing):
				missing.append(model)
	check(missing.is_empty(), "막힘(r) 준 소품 모델이 모두 발자국 표에 있음 — 빠짐: %s (godot -s res://tests/footprints.gd)" % ", ".join(missing))


func test_cart_blocks_its_body_not_its_side() -> void:
	# 수레(cart_wreck): 모델 원점이 한쪽 끝 → 예전 원 막힘은 옆 빈 땅을 막고 수레 반쪽은 뚫렸다
	var pr := {"m": "cart_wreck", "at": [0.0, 0.0], "yaw": 0, "r": 1.5, "h": 1.2}
	var b := MapDef.prop_block(pr, Vector2.ZERO, 1.5)
	check(b.contains(Vector2(-2.5, 0.6)), "수레 긴 쪽 끝(모델 x -2.5)은 막힘")
	check(not b.contains(Vector2(0.0, -1.4)), "수레 옆(모델 z -1.4) 빈 땅은 지나감")


func test_rocks_show_what_they_block() -> void:
	# 12-23: 크기를 안 적은 스캔 바위 1,700여 개가 10~30cm 조약돌로 그려지면서 1.2m를 막았고(안 보이는 벽),
	# 지하 벽 조각(13.5m)이 들판에 서서 상자처럼 화면 절반을 가렸다. 지도 파일을 그대로 읽어 빠르게 본다.
	var feet := MapDef.footprints()
	var tiny: PackedStringArray = []
	var walls: PackedStringArray = []
	for i in range(1, 11):
		var id := "ash_%02d" % i
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id))
		for pr: Dictionary in d["props"]:
			var model := str(pr["m"])
			var fp: Dictionary = feet.get(model, {})
			if model.begins_with("rock_") and float(pr.get("r", 0.0)) > 0.0 and not fp.is_empty():
				var wide := float(pr.get("w", fp["base"]))
				if wide < float(pr["r"]) * 1.6:
					tiny.append("%s %s %s" % [id, model, pr["at"]])
			if model.begins_with("strata_wall"):
				walls.append("%s %s" % [id, pr["at"]])
	check(tiny.is_empty(), "들판 바위는 막는 만큼 크게 보임 — 작은 것 %d개: %s" % [tiny.size(), ", ".join(tiny.slice(0, 3))])
	check(walls.is_empty(), "들판에 지하 벽 조각이 없음 — %d개: %s" % [walls.size(), ", ".join(walls.slice(0, 3))])
