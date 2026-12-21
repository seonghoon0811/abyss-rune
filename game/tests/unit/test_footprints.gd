extends TestCase
## 소품 발자국 막힘(g1.3.100): 막힘을 모델 바닥 모양대로.


func test_footprints_cover_props() -> void:
	var feet := MapDef.footprints()
	check(feet.size() > 10, "발자국 표가 있다(tests/footprints.gd로 굽기)")
	var d := default_data()
	var missing: PackedStringArray = []
	for id: String in ["field_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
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
