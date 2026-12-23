extends TestCase
## 룬과 엮은 기술 이펙트(RuneFx): 어떤 룬이 어떤 모습을 켜는지, 어떤 장판을 여기서 그리는지, 한꺼번에 그리는 수의 한도.


func _fx(class_id: String) -> RuneFx:
	var w := World.new(default_data(), 1)
	w.set_class(class_id)
	var f := RuneFx.new()
	f.world = w
	f.quality = 2
	return f


func test_look_follows_runes() -> void:
	var f := _fx("hunter")
	f.world.player.skills[&"skill_w"] = {"id": "bitsal", "mech": {"pop": 0.5}, "elem": ""}
	check(float(f.look(&"skill_w")["fire"]) >= 1.0, "폭발 룬 → 불덩이")
	eq(float(f.look(&"skill_w")["bolt"]), 0.0, "폭발 룬만으로는 번개 없음")
	f.world.player.skills[&"skill_w"] = {"id": "bitsal", "mech": {"link": 2}, "elem": ""}
	check(float(f.look(&"skill_w")["bolt"]) > 0.0, "연쇄 룬 → 번개")
	f.world.player.skills[&"skill_w"] = {"id": "bitsal", "mech": {}, "elem": ""}
	eq(f.look(&"skill_w").values().max(), 0.0, "룬이 없으면 옛 모습 그대로")
	f.free()


func test_zones_drawn_here() -> void:
	check(RuneFx.burns({"kind": "fire", "elem": ""}), "불 장판은 타는 땅")
	check(RuneFx.burns({"kind": "rune", "elem": "ember"}), "잿불 속성 남김도 타는 땅")
	check(not RuneFx.burns({"kind": "rune", "elem": "frost"}), "서리 장판은 옛 그림")
	check(RuneFx.owns({"kind": "glyph", "glyph": "bolt"}), "번개 문자는 땅 화상으로")
	check(not RuneFx.owns({"kind": "glyph", "glyph": "frost"}), "서리 문자는 옛 그림")


func test_budget_caps_burst() -> void:
	var f := _fx("hunter")
	var ok := 0
	for i in 40:
		ok += int(f._budget("blast", RuneFx.BLASTS_MAX))
	eq(ok, RuneFx.BLASTS_MAX, "0.3초 안 터짐은 한도까지만")
	f._now += RuneFx.BUDGET_T + 0.01
	check(f._budget("blast", RuneFx.BLASTS_MAX), "시간이 지나면 다시 그림")
	f.free()
