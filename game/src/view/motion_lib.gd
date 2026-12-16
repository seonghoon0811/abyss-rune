class_name MotionLib
extends RefCounted
## 열쇠 자세 묶음(data/motions.json) 읽기. 열쇠마다 빠진 칸은 앞 열쇠 값을 이어 쓴다(첫 열쇠는 defaults).
## 숫자 목록은 Vector3로 바꿔 둔다 → MotionRig.sample()이 프레임마다 변환 없이 쓴다.

const PATH := "res://data/motions.json"

static var _motions: Dictionary = {}
static var _loaded := false


static func get_motion(name: String) -> Dictionary:
	if not _loaded:
		load_all()
	return _motions.get(name, {})


static func has(name: String) -> bool:
	if not _loaded:
		load_all()
	return _motions.has(name)


static func names() -> Array:
	if not _loaded:
		load_all()
	return _motions.keys()


static func load_all() -> void:
	_loaded = true
	_motions.clear()
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("motions.json 없음")
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary):
		push_error("motions.json 형식 오류")
		return
	var defaults: Dictionary = (data as Dictionary).get("defaults", {})
	var all: Dictionary = (data as Dictionary).get("motions", {})
	for name: String in all:
		_motions[name] = build(all[name], defaults)


## 동작 하나를 정리: 열쇠를 시간순으로, 빠진 칸 채우기, 배열 → Vector3.
static func build(src: Dictionary, defaults: Dictionary) -> Dictionary:
	var keys: Array = []
	var prev := {}
	for f: String in MotionRig.FIELDS_VEC:
		prev[f] = _vec(defaults.get(f, [0, 0, 0]))
	for f: String in MotionRig.FIELDS_NUM:
		prev[f] = float(defaults.get(f, 0.0))
	var base: Variant = src.get("base", null)
	for raw: Dictionary in src.get("keys", []):
		var k := {"t": float(raw.get("t", 0.0)), "ease": str(raw.get("ease", "inout")), "mark": str(raw.get("mark", ""))}
		for f: String in MotionRig.FIELDS_VEC:
			k[f] = _vec(raw[f]) if raw.has(f) else prev[f]
		for f: String in MotionRig.FIELDS_NUM:
			k[f] = float(raw[f]) if raw.has(f) else prev[f]
		keys.append(k)
		prev = k
	return {"keys": keys, "loop": bool(src.get("loop", false)), "base": str(base) if base != null else "idle",
		"length": float(keys[keys.size() - 1]["t"]) if keys.size() > 0 else 0.0}


## 이름표(mark)가 붙은 열쇠의 시간(예: "hit" = 타격 순간). 없으면 -1.
static func mark_time(m: Dictionary, mark: String) -> float:
	for k: Dictionary in m.get("keys", []):
		if str(k["mark"]) == mark:
			return float(k["t"])
	return -1.0


static func _vec(v: Variant) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO
