class_name Threshold
extends RefCounted
## 레벨 문턱 「어둠의 무게」(g1.3.240, 성훈 님 12-22 「내 레벨에 맞지 않고 높은데 내가 막 갈 수 없게」 · 결정 「섞기」).
## 곳마다 어둠의 깊이(= 그곳 적의 가장 낮은 레벨)가 있고, 내 생명의 빛(= 내 레벨)이 거기 못 미치면 등불이 눕는다.
##  · 차이 < warn(5)          그냥 지나간다
##  · warn(5) ~ close(10) 미만 처음 문을 쓰면 경고, confirm_s초 뒤 한 번 더 쓰면 들어간다(잇달아 눌러 경고를 못 보고 들어가지 않게)
##  · close(10) 이상          문은 안 열리고, 들판 구역은 push_r m 안쪽부터 어둠이 들어온 쪽으로 밀어낸다(피해 없음)
## 더 얕은 곳으로 나가는 길과 한 던전의 층 사이는 막지 않는다. 막는 까닭·여는 방법 글은 data/world.json 마디 gate.
## 숫자는 balance.json threshold, 구역 레벨은 world.json zones.

const PASS := 0
const WARN := 1
const CLOSED := 2

var on := true
var weight := 0.0            ## 0~1 지금 자리의 어둠(화면 가장자리·등불이 줄어드는 만큼)
var zone_state := PASS       ## 지금 서 있는 구역의 문턱
var _w: World
var _entry := Vector2.INF    ## 닫힌 구역에 발을 들인 자리(여기서 push_r 안까지만)
var _last := Vector2.INF     ## 닫힌 구역 밖에서 마지막으로 선 자리
var _zone := ""
var _told: Dictionary = {}   ## 출구 id → 경고를 처음 본 시각
var _hint_t := -99.0
var _cache: Dictionary = {}  ## 지도 id → {구역 id: {r: 레벨, near, far, boxes}}


func setup(w: World) -> void:
	_w = w


## 세계를 놓아준다(World.release_made).
func drop() -> void:
	_w = null


func _num(key: String) -> float:
	return _w.data.num("threshold." + key)


func on_map() -> void:
	_entry = Vector2.INF
	_last = Vector2.INF
	_zone = ""
	_told.clear()
	zone_state = PASS


# ------------------------------------------------------------------ 곳의 레벨

## 이 자리 적의 레벨 [낮음, 높음]. 구역 밖이면 가장 가까운 구역, 구역 표가 없는 지도는 지도 레벨.
func place_lv(map_id: String, p: Vector2) -> Vector2i:
	var z := _zone_info(map_id, p)
	return z["r"] if not z.is_empty() else _w.map_lv_range(map_id)


## 적이 서는 레벨: 그 구역 안에서 시작점에 가까운 쪽이 낮고 먼 쪽이 높다. 구역 표가 없으면 -1.
func spawn_lv(p: Vector2) -> int:
	var z := _zone_info(_w.map.id, p)
	if z.is_empty():
		return -1
	var r: Vector2i = z["r"]
	var t := clampf(inverse_lerp(float(z["near"]), float(z["far"]), p.distance_to(_w.map.spawn)), 0.0, 1.0)
	return r.x + roundi(float(r.y - r.x) * t)


func _zone_info(map_id: String, p: Vector2) -> Dictionary:
	var tbl := _table(map_id)
	if tbl.is_empty():
		return {}
	var zid := str(_w.data.map(map_id).zone_at(p).get("id", ""))
	if tbl.has(zid):
		return tbl[zid]
	var best: Dictionary = {}
	var best_d := INF
	for z: Dictionary in tbl.values():
		for b: Rect2 in z["boxes"]:
			var d := p.distance_squared_to(p.clamp(b.position, b.end))
			if d < best_d:
				best_d = d
				best = z
	return best


func _table(map_id: String) -> Dictionary:
	if _cache.has(map_id):
		return _cache[map_id]
	var out := {}
	var lv: Dictionary = GameData.zone_levels().get(map_id, {})
	var m := _w.data.map(map_id) if not lv.is_empty() else null
	if m != null:
		for z in m.zones:
			var zid := str(z.get("id", ""))
			if not lv.has(zid) or out.has(zid):
				continue
			var boxes: Array[Rect2] = []
			var near := INF
			var far := 0.0
			for s in m.areas:
				if not (z["areas"] as PackedStringArray).has(s.id):
					continue
				boxes.append(s.bbox)
				near = minf(near, m.spawn.distance_to(m.spawn.clamp(s.bbox.position, s.bbox.end)))
				far = maxf(far, m.spawn.distance_to(s.bbox.get_center()) + s.bbox.size.length() * 0.35)
			out[zid] = {"r": lv[zid], "near": near, "far": maxf(far, near + 1.0), "boxes": boxes}
	_cache[map_id] = out
	return out


# ------------------------------------------------------------------ 문턱

## 가장 낮은 적 레벨 lo인 곳에 지금 내 레벨로 들어설 때.
func state_of(lo: int) -> int:
	var gap := lo - _w.player.level
	if not on or gap < int(_num("warn")):
		return PASS
	return WARN if gap < int(_num("close")) else CLOSED


## 레벨 범위 글. 위아래가 같으면 하나만(「Lv 42~42」로 뜨던 것).
static func lv_text(r: Vector2i) -> String:
	return "Lv %d" % r.x if r.x == r.y else "Lv %d~%d" % [r.x, r.y]


## 닫힌 곳이 경고 뒤 들어갈 수 있게 되는 레벨.
func open_lv(lo: int) -> int:
	return lo - int(_num("close")) + 1


## 이 출구 너머의 레벨. 문턱을 보지 않는 출구(더 얕은 곳·같은 던전의 층 사이)는 Vector2i.ZERO.
func exit_lv(mk: Dictionary) -> Vector2i:
	var to := str(mk.get("to", ""))
	var m := _w.data.map(to) if to != "" else null
	if m == null or World.base_map_id(to) == World.base_map_id(_w.map.id) or str(mk.get("id", "")) == "back" \
			or bool(mk.get("drop", false)) or _depth(m) < _depth(_w.map):
		return Vector2i.ZERO
	var arr: Array = mk.get("arrive", [])
	return place_lv(to, Vector2(float(arr[0]), float(arr[1])) if arr.size() == 2 else m.spawn)


func exit_state(mk: Dictionary) -> int:
	var r := exit_lv(mk)
	return state_of(r.x) if r.x > 0 else PASS


## 출구에 발을 디뎠다. 지금 지나가도 되면 true, 아니면 까닭을 소식으로 알린다.
func may_leave(mk: Dictionary) -> bool:
	var r := exit_lv(mk)
	var st := state_of(r.x) if r.x > 0 else PASS
	if st == PASS:
		return true
	var id := str(mk.get("id", ""))
	if st == WARN:
		if _told.has(id):
			var past := _w.time - float(_told[id])
			if past >= _num("confirm_s") and past <= _num("confirm_keep"):
				_told.erase(id)
				return true
			if past < _num("confirm_s"):
				return false
		_told[id] = _w.time
	elif _w.time - _hint_t < 4.0:
		return false
	_hint_t = _w.time
	var gate := GameData.gate_of(str(mk.get("to", "")))
	_w.events.push(&"threshold_exit", {"state": st, "name": str(mk.get("name", "")), "lo": r.x, "hi": r.y,
		"gap": r.x - _w.player.level, "open_lv": open_lv(r.x), "why": str(gate.get("why", ""))})
	return false


## 들판·지하 필드의 구역: 경고를 띄우고, 닫힌 구역이면 들어온 자리에서 push_r 밖으로는 밀어낸다.
func tick() -> void:
	var p := _w.player
	var zid := ""
	var st := PASS
	var r := Vector2i.ZERO
	var tbl := _table(_w.map.id)
	if on and not tbl.is_empty():
		zid = str(_w.map.zone_at(p.pos).get("id", ""))
		if tbl.has(zid):
			r = (tbl[zid] as Dictionary)["r"]
			st = state_of(r.x)
	if zid != "" and zid != _zone:
		_zone = zid
		if st != PASS:
			_w.events.push(&"threshold_zone", {"state": st, "name": str(_w.map.zone_at(p.pos).get("name", "")), "lo": r.x, "hi": r.y,
				"gap": r.x - p.level, "open_lv": open_lv(r.x)})
	zone_state = st
	if st == CLOSED:
		if _entry == Vector2.INF:
			_entry = _last if _last != Vector2.INF else p.pos
		_push_back()
	else:
		_entry = Vector2.INF
		_last = p.pos
	weight = move_toward(weight, [0.0, 0.5, 1.0][st], _w.dt / maxf(_num("fade_s"), 0.05))


## 어둠이 민다: 더 깊이 갈수록 세게, 한 걸음 물러서면 멎는다. 벽 쪽으로는 밀지 않는다.
func _push_back() -> void:
	var p := _w.player
	var over := p.pos.distance_to(_entry) - _num("push_r")
	if over <= 0.0:
		return
	var step := minf(over, (_num("push_speed") + over * 8.0) * _w.dt)
	var to := p.pos.move_toward(_entry, step)
	if _w.nav.walkable(to):
		p.pos = to
	elif p.prev_pos.distance_to(_entry) <= p.pos.distance_to(_entry):
		p.pos = p.prev_pos


## 깊이 차례(지상 0 · 지하 1 · 작은 심연 2 · 그 아래 3). 얕은 쪽으로 나가는 길을 가린다.
static func _depth(m: MapDef) -> int:
	return maxi(["", "지하", "작은 심연", "대심연"].find(m.depth), 0)
