extends "res://tests/unit/skill_evo_base.gd"
## 쌍도끼(da) 진화 48·룬 변화 60 — 줄이 다 들어왔나 · 줄마다 써 보기 · 저장된 원래 합(g1.3.353에 test_skill_evo에서 나눔).


func _sets() -> Array:
	return _sets_of(["da"])


func test_da_rows() -> void:
	var n: Array = _check_rows(_sets())
	check(_sets().size() == 1 and int(n[0]) == 48 and int(n[1]) == 60, "쌍도끼: 진화 48줄 · 룬 변화 60줄(%d · %d)" % [n[0], n[1]])


func test_da_every_evolution_casts() -> void:
	_cast_every_evo(_sets())


func test_da_every_rune_change_casts() -> void:
	_cast_every_fam(_sets())


func test_da_sum0_matches_current_base() -> void:
	_check_sum0(_sets())
