class_name TestCase
extends RefCounted
## 단위 시험 바탕. tests/unit/test_*.gd가 이것을 이어받고 test_로 시작하는 함수를 만든다.
## 실행: godot --headless --path game -s res://tests/run_tests.gd

var failures: PackedStringArray = []
var checks: int = 0
var _current: String = ""


func begin(test_name: String) -> void:
	_current = test_name


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append("%s: %s" % [_current, msg])


func eq(actual: Variant, expected: Variant, msg: String) -> void:
	check(actual == expected, "%s (실제 %s / 기대 %s)" % [msg, actual, expected])


func near(actual: float, expected: float, eps: float, msg: String) -> void:
	check(absf(actual - expected) <= eps, "%s (실제 %.4f / 기대 %.4f ± %.4f)" % [msg, actual, expected, eps])


func between(actual: float, lo: float, hi: float, msg: String) -> void:
	check(actual >= lo and actual <= hi, "%s (실제 %.4f / 기준 %.4f~%.4f)" % [msg, actual, lo, hi])


## 기본 데이터(시험마다 새로 읽음 → 한 시험이 바꾼 값이 다른 시험에 새지 않음).
func default_data() -> GameData:
	return GameData.load_default()


## 기본 데이터에서 일부 칸만 바꾼 데이터. changes = {"player.speed": 3.0}
func data_with(changes: Dictionary) -> GameData:
	var base := GameData.load_default()
	var bal := base.balance.duplicate(true)
	for path: String in changes:
		var keys := path.split(".")
		var node: Dictionary = bal
		for i in keys.size() - 1:
			node = node[keys[i]]
		node[keys[keys.size() - 1]] = changes[path]
	return GameData.from_dicts(bal, base.input)
