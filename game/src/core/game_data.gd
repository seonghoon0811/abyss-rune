class_name GameData
extends RefCounted
## 게임 숫자 묶음. JSON을 읽고 DataSchema로 검사한다.
## 규칙 코드는 이 객체를 생성자로 받아 쓰고(전역 싱글턴 없음), 필요한 값은 시작할 때
## 타입 있는 칸으로 옮겨 둔다 → 매 프레임 사전 찾기를 하지 않는다.

const BALANCE_PATH := "res://data/balance.json"
const INPUT_PATH := "res://data/input.json"

var balance: Dictionary = {}
var input: Dictionary = {}
var errors: PackedStringArray = []
var warnings: PackedStringArray = []


## 기본 데이터 파일을 읽어 검사한 결과. ok()가 false면 게임을 시작하지 않는다.
static func load_default() -> GameData:
	var data := GameData.new()
	data.balance = data._read_json(BALANCE_PATH)
	data.input = data._read_json(INPUT_PATH)
	data._check()
	return data


## 시험용: 사전을 바로 넣어 만든다(수치를 바꾼 판을 돌릴 때).
static func from_dicts(balance_dict: Dictionary, input_dict: Dictionary = {}) -> GameData:
	var data := GameData.new()
	data.balance = balance_dict.duplicate(true)
	data.input = input_dict.duplicate(true)
	data._check()
	return data


func ok() -> bool:
	return errors.is_empty()


func section(name: String) -> Dictionary:
	return balance.get(name, {})


## 점으로 이은 경로의 숫자. 시작할 때 한 번 읽는 용도(매 프레임 쓰지 않는다).
func num(path: String) -> float:
	var node: Variant = balance
	for key in path.split("."):
		if not node is Dictionary or not (node as Dictionary).has(key):
			push_error("GameData.num: 없는 칸 %s" % path)
			return 0.0
		node = (node as Dictionary)[key]
	return float(node)


func describe_problems() -> String:
	var lines: PackedStringArray = []
	for e in errors:
		lines.append("오류  " + e)
	for w in warnings:
		lines.append("경고  " + w)
	return "\n".join(lines)


func _check() -> void:
	DataSchema.validate(balance, DataSchema.BALANCE, "", errors, warnings)
	if not input.is_empty():
		DataSchema.validate(input, DataSchema.INPUT, "input", errors, warnings)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("%s: 파일 없음" % path)
		return {}
	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		errors.append("%s:%d JSON 오류 — %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		errors.append("%s: 최상위가 사전이 아님" % path)
		return {}
	return json.data
