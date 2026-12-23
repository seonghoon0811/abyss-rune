extends "res://tests/unit/skill_evo_base.gd"
## 첫 무기 셋(대검·장궁·지팡이)의 룬 변화 180을 하나씩 써 본다 — test_skill_evo.gd 하나가 9분 42초 걸려 파일당 시간 제한에 닿아 나눔(g1.3.359).


func _sets() -> Array:
	return _sets_of(["first"])


func test_every_rune_change_casts() -> void:
	_cast_every_fam(_sets())
