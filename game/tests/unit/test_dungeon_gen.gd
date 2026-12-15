extends TestCase
## 던전 생성기(DungeonGen): 같은 시드 = 같은 지도, 시드 여러 개 점검(지도 기준서 3-2·3-5).
## 시드 1000개 전체 점검은 tests/dungeon_check.gd(시간이 길어 단위 시험에서는 12개만).


func _recipe() -> Dictionary:
	var f := FileAccess.open("res://data/maps/dungeon_01.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func test_same_seed_same_map() -> void:
	var raw := _recipe()
	var a := JSON.stringify(DungeonGen.generate(raw, 77))
	var b := JSON.stringify(DungeonGen.generate(raw, 77))
	eq(a, b, "같은 시드 77 → 글자 하나까지 같은 지도")
	var c := JSON.stringify(DungeonGen.generate(raw, 78))
	check(a != c, "다른 시드 → 다른 지도")


func test_seeds_pass_audit() -> void:
	var data := default_data()
	var bad := 0
	var notes := PackedStringArray()
	for s in 12:
		var r := DungeonAudit.audit(data, "dungeon_01", 1000 + s * 7919)
		if not bool(r.get("ok", false)):
			bad += 1
			notes.append("시드 %d: %s" % [1000 + s * 7919, ", ".join(r.get("problems", PackedStringArray()))])
	eq(bad, 0, "시드 12개 모두 점검 통과 " + "; ".join(notes))
