class_name FieldWalk
extends RefCounted
## 장으로 나뉜 큰 들판(data/field.json)에서 길 찾기와 옛 저장 옮기기.
##  - toward: 다른 장에 있는 자리로 가려면 지금 장의 어느 길 끝으로 나가야 하나(이음매 사이를 곧은 거리로 잰 가장 짧은 길).
##  - move_save: 한 장짜리 옛 들판(field_01)의 저장을 새 들판의 같은 자리로 옮긴다.

const OLD := "field_01"


## from_map의 at에서 to_map의 goal로 갈 때 지금 장에서 향할 자리. 같은 장이면 goal 그대로, 걸어서 이어지지 않으면 INF.
static func toward(from_map: String, at: Vector2, to_map: String, goal: Vector2) -> Vector2:
	if from_map == to_map:
		return goal
	var f := GameData.field()
	if not f.has(from_map) or not f.has(to_map):
		return Vector2.INF
	# 마디 = 넘어가는 자리(어느 장으로 넘어왔나, 어디서, 여기까지 온 거리, 맨 처음 나간 자리)
	var open: Array[Array] = [[from_map, at, 0.0, Vector2.INF]]
	var done := {}
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if float(open[i][2]) < float(open[bi][2]):
				bi = i
		var n: Array = open.pop_at(bi)
		var mid := str(n[0])
		if mid == "":
			return n[3]
		var p: Vector2 = n[1]
		var key := "%s/%d/%d" % [mid, roundi(p.x), roundi(p.y)]
		if done.has(key):
			continue
		done[key] = true
		if mid == to_map:
			open.append(["", goal, float(n[2]) + p.distance_to(goal), n[3]])
			continue
		for wk: Dictionary in f[mid]["walks"]:
			var q := Vector2(float(wk["at"][0]), float(wk["at"][1]))
			open.append([str(wk["to"]), q, float(n[2]) + p.distance_to(q), q if n[3] == Vector2.INF else n[3]])
	return Vector2.INF


## 옛 들판의 열쇠("field_01/lamp_post") → 새 들판의 같은 표식("ash_01/lamp_post"). 새 들판에 없는 것은 그대로 둔다
## (켠 등불 수·읽은 기록 수가 줄지 않게).
static func new_key(key: String) -> String:
	if not key.begins_with(OLD + "/"):
		return key
	var id := key.substr(OLD.length() + 1)
	var s := GameData.sheet_of(id)
	return s + "/" + id if s != "" else key


## 옛 거점 구역 → 새 들판의 [장, 구역]
const HOLDS := {"z8": ["ash_07", "s_stock"], "z9": ["ash_07", "s_ore"], "z10": ["ash_06", "e_dig"]}


## World.save_state 모양의 저장을 새 들판에 맞춘다(옛 들판 이야기가 없으면 그대로).
static func move_save(d: Dictionary, start: String) -> Dictionary:
	if start == OLD or not (str(d.get("map", "")) == OLD or (d.get("visited", []) as Array).has(OLD)):
		return d
	var out := d.duplicate(true)
	for k: String in ["lit", "records"]:
		var a: Array = []
		for v: Variant in out.get(k, []):
			a.append(new_key(str(v)))
		out[k] = a
	var flags: Array = out.get("flags", [])
	var freed: Array = []
	for v: Variant in out.get("freed", []):
		var z := str(v).trim_prefix(OLD + "/")
		if str(v).begins_with(OLD + "/") and HOLDS.has(z):
			freed.append("%s/%s" % HOLDS[z])
			flags.append(z)   # 풀려난 사람들의 말과 나타나는 조건
		else:
			freed.append(v)
	out["freed"] = freed
	out["flags"] = flags
	var seen: Array = out.get("visited", [])
	seen.erase(OLD)
	if not seen.has(start):
		seen.append(start)
	out["visited"] = seen
	var pl: Dictionary = out.get("places", {})
	if pl.has("marks"):
		var ms: Array = []
		for v: Variant in pl["marks"]:
			var nk := new_key(str(v))
			if not nk.begins_with(OLD + "/"):   # 옛 지도에만 있던 소문 자리는 찾아갈 수 없다
				ms.append(nk)
		pl["marks"] = ms
	if str(out.get("map", "")) == OLD:
		out["map"] = start   # 땅이 달라져 옛 자리는 뜻이 없다: 야영지에서 이어 한다
		out["pos"] = []
	return out
