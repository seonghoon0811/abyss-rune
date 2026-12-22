class_name CryptBells
extends RefCounted
## 잊힌 지하 묘소의 하나뿐인 규칙: 같은 종에 일어나고 같은 종에 고개 숙인다(기획서 19 「던전_규칙」, 지도 칸 bells = tools/maps/crypt_maps.py).
##  큰 종 — 아래에서 every초마다 울린다. 내가 있는 방의 관이 한 줄 열린다. warn초 전에 열릴 관의 룬이 켜진다.
##  작은 종 — 방에 걸려 있고 내가 친다(상호작용 what = bell). 그 방에 남은 관이 한꺼번에 열린다. bell_cd초 뒤에 다시 칠 수 있다.
##  고개 숙임 — 종이 울린 순간 서 있던 그 방의 망자는 bow초 동안 고개를 숙이고 아무것도 못 한다. 그동안 bow_dmg배 아프다.
##    굳센 몸(정예·이름 있는 적·보스)은 숙이지 않는다. 그 종에 일어난 망자도 숙이지 않는다.
## 방마다 한 번에 서 있는 수는 cap까지, 넘치면 자리가 나는 대로 이어 나온다. 쓰러진 망자는 다시 일어나지 않는다.
## 지도에 새로 들어오면 관이 다시 닫힌다(층 사이를 오갈 때는 그대로 — World._stash_map).

const EVENTS := ["start", "near", "big", "any", "small"]

var every := 0.0                     ## 큰 종 사이(0 = 이 지도엔 종이 없다)
var left := 0.0                      ## 다음 큰 종까지
var rooms: Array[Dictionary] = []    ## {def, open: 관 번호 → true, fired: 줄 번호 → true, foes: 줄 번호 → Array[Enemy], queue: Array, rest: 남은 수, lit: 켜진 관 번호들, cool: 작은 종 id → 남은 초, auto: Array[float], rang: 마지막 저절로 운 때, done}
var tolls := 0                       ## 큰 종이 울린 횟수
var struck := 0                      ## 작은 종을 친 횟수
var _cfg: Dictionary = {}


func reset(w: World) -> void:
	rooms.clear()
	every = float(w.map.bells.get("every", 0.0))
	left = every
	tolls = 0
	struck = 0
	_cfg = w.data.section("spawn").get("bells", {})
	if every <= 0.0:
		return
	for r: Dictionary in w.map.bells["rooms"]:
		w._lv_far = maxf(w._lv_far, _vec(((r["coffins"] as Array)[0] as Array)).distance_to(w.map.spawn))
	for r: Dictionary in w.map.bells["rooms"]:
		if bool(r.get("sealed", false)):
			continue   # 열리지 않는 관(문지기의 방): 그림만
		var autos: Array = []
		for t: Variant in r.get("auto", []):
			autos.append(float(t))
		rooms.append({"def": r, "open": {}, "fired": {}, "foes": {}, "queue": [], "rest": int((r.get("rest", {}) as Dictionary).get("n", 0)),
			"lit": [], "cool": {}, "auto": autos, "rang": -99.0, "done": false})
		if w.spawn_enabled:
			for i in (r["waves"] as Array).size():
				if str(r["waves"][i]["on"]) == "start":
					_fire(w, rooms[-1], i)
			_drain(w, rooms[-1], true)


func save() -> Dictionary:
	return {"left": left, "rooms": rooms.duplicate(), "tolls": tolls, "struck": struck}


func restore(w: World, d: Dictionary) -> void:
	reset_empty(w)
	if d.is_empty():
		return
	left = float(d["left"])
	tolls = int(d["tolls"])
	struck = int(d["struck"])
	rooms.assign(d["rooms"])


## 접어 둔 지도를 되돌릴 때: 적은 이미 있으니 새로 세우지 않는다.
func reset_empty(w: World) -> void:
	var was := w.spawn_enabled
	w.spawn_enabled = false
	reset(w)
	w.spawn_enabled = was


func tick(w: World) -> void:
	if every <= 0.0 or w.player.act == Player.Act.DOWN:
		return
	var here := room_at(w, w.player.pos)
	var warn := float(_cfg["warn"])
	var was := left
	left -= w.dt
	if was > warn and left <= warn:
		w.events.push(&"bell_warn", {"room": _id(here), "time": warn})
		if not here.is_empty():
			here["lit"] = _next_row(here)
	if left <= 0.0:
		left += every
		tolls += 1
		w.events.push(&"bell_big", {"room": _id(here), "n": tolls})
		for r in rooms:
			r["lit"] = []
		if not here.is_empty() and w.spawn_enabled:
			_bow(w, here)
			_ring(w, here, ["big", "any"])
			_open_rest(here, int((here["def"].get("rest", {}) as Dictionary).get("row", 0)))
	for r in rooms:
		_tick_room(w, r, r == here)


func _tick_room(w: World, r: Dictionary, here: bool) -> void:
	for id: String in r["cool"].keys():
		r["cool"][id] = maxf(float(r["cool"][id]) - w.dt, 0.0)
		var i := w.inter.index_of(id)
		if i >= 0:
			w.inter.items[i]["cool"] = float(r["cool"][id]) > 0.0
	if not w.spawn_enabled:
		return
	var def: Dictionary = r["def"]
	if here:
		_tick_auto(w, r)
	var waves: Array = def["waves"]
	for i in waves.size():
		if r["fired"].has(i):
			continue
		var on := str(waves[i]["on"])
		if on == "near":
			if here and w.player.pos.distance_to(_vec(waves[i]["p"])) <= float(waves[i]["r"]):
				_fire(w, r, i)
		elif on.begins_with("done:"):
			var k := w.inter.index_of(on.substr(5))
			if k >= 0 and w.inter.is_done(w.inter.items[k]):
				_fire(w, r, i)
		elif on.begins_with("cleared:"):
			var j := on.substr(8).to_int()
			if r["fired"].has(j) and _pending(r, j) == 0 and _alive(r["foes"].get(j, [])) <= int(waves[i].get("left", 0)):
				_fire(w, r, i)
		elif on.begins_with("hit:"):
			for e: Enemy in r["foes"].get(on.substr(4).to_int(), []):
				if e.hits_taken > 0 or not e.alive:
					_fire(w, r, i)
					break
	_drain(w, r, false)
	if not r["done"] and int(r["rest"]) <= 0 and (r["queue"] as Array).is_empty() and r["fired"].size() == waves.size() and standing(r) == 0:
		r["done"] = true
		if def.has("opens"):
			_unbar(w, str(def["opens"]))
		w.events.push(&"crypt_quiet", {"room": str(def["id"]), "name": str(def["name"])})
	elif not r["done"] and def.has("opens") and r["fired"].size() == waves.size() and (r["queue"] as Array).is_empty() and standing(r) == 0:
		_unbar(w, str(def["opens"]))   # 문 앞에 매달린 이들만 눕히면 빗장이 빠진다(남은 관까지 기다리지 않는다)


## 빗장이 빠지고 문이 열린다.
func _unbar(w: World, door: String) -> void:
	w.set_flag("crypt_" + door)
	w.open_door(door)


## 저 혼자 우는 종들(종 만드는 이의 굴): 두 소리가 겹치면 방의 망자가 고개를 숙인다.
func _tick_auto(w: World, r: Dictionary) -> void:
	var gaps: Array = r["def"].get("auto", [])
	for i in gaps.size():
		r["auto"][i] = float(r["auto"][i]) - w.dt
		if float(r["auto"][i]) > 0.0:
			continue
		r["auto"][i] = float(r["auto"][i]) + float(gaps[i])
		w.events.push(&"bell_small", {"id": str(r["def"]["bells"][i]), "auto": true, "pos": _bell_pos(w, str(r["def"]["bells"][i]))})
		if w.time - float(r["rang"]) <= float(_cfg["chime"]):
			_bow(w, r)
		r["rang"] = w.time


## 내가 작은 종을 쳤다(Interacts._finish).
func strike(w: World, id: String) -> void:
	for r in rooms:
		var bells: Array = r["def"]["bells"]
		var i := bells.find(id)
		if i < 0:
			continue
		struck += 1
		r["cool"][id] = float(_cfg["bell_cd"])
		w.events.push(&"bell_small", {"id": id, "auto": false, "pos": _bell_pos(w, id)})
		_bow(w, r)
		if w.spawn_enabled:
			_ring(w, r, ["small", "any", "bell:%d" % i])
			var own := (r["def"]["waves"] as Array).any(func(x: Dictionary) -> bool: return str(x["on"]).begins_with("bell:"))
			if not own or _bell_waves_fired(r):   # 종마다 제 무리가 있는 방(이백 관의 방)은 제 무리가 다 나온 뒤에 남은 관이 열린다
				_open_rest(r, int(r["rest"]))


func _bell_waves_fired(r: Dictionary) -> bool:
	var waves: Array = r["def"]["waves"]
	for i in waves.size():
		if str(waves[i]["on"]).begins_with("bell:") and not r["fired"].has(i):
			return false
	return true


func room_at(w: World, p: Vector2) -> Dictionary:
	for r in rooms:
		for a: String in r["def"]["areas"]:
			var s := w.map.area(a)
			if s != null and s.contains(p):
				return r
	return {}


## 이 방에 서 있는 망자 수.
func standing(r: Dictionary) -> int:
	var n := 0
	for i: Variant in r["foes"]:
		n += _alive(r["foes"][i])
	return n


func _alive(list: Array) -> int:
	return list.filter(func(e: Enemy) -> bool: return e.alive and e.state != Enemy.State.DEAD).size()


func _pending(r: Dictionary, i: int) -> int:
	return (r["queue"] as Array).filter(func(q: Dictionary) -> bool: return int(q["wave"]) == i).size()


## 이 소리를 기다리던 줄들을 연다. 한 번 울릴 때 큰 종은 한 줄만(한 줄씩 열린다), 작은 종은 다.
func _ring(w: World, r: Dictionary, ons: Array) -> void:
	var waves: Array = r["def"]["waves"]
	for i in waves.size():
		if r["fired"].has(i) or not ons.has(str(waves[i]["on"])):
			continue
		if waves[i].has("after") and not r["fired"].has(int(waves[i]["after"])):
			continue
		_fire(w, r, i)
		if ons.has("big"):
			return


func _fire(w: World, r: Dictionary, i: int) -> void:
	var wv: Dictionary = r["def"]["waves"][i]
	r["fired"][i] = true
	r["foes"][i] = []
	for k in int(wv["n"]):
		(r["queue"] as Array).append({"wave": i, "kind": str(wv["kind"]), "rank": str(wv.get("rank", "")), "name": str(wv.get("named", wv.get("name", ""))),
			"at": _vec(wv["at"]), "t": w.time + float(wv.get("delay", 0.0)) + 0.06 * k, "stand": int(wv.get("stand", 0)) > 0, "r": float(wv.get("r", 14.0)),
			"face": _vec(wv["face"]) if wv.has("face") else Vector2.INF, "work": int(wv.get("work", 0)) > 0 or int(wv.get("sit", 0)) > 0})


## 남은 관을 n개 연다.
func _open_rest(r: Dictionary, n: int) -> void:
	var rest: Dictionary = r["def"].get("rest", {})
	if rest.is_empty():
		return
	var kinds: Array = rest["kinds"]
	if not r["foes"].has(-1):
		r["foes"][-1] = []
	for k in mini(n, int(r["rest"])):
		r["rest"] = int(r["rest"]) - 1
		(r["queue"] as Array).append({"wave": -1, "kind": str(kinds[int(r["rest"]) % kinds.size()]), "rank": "", "name": "", "at": Vector2.INF,
			"t": 0.0, "stand": false, "r": 99.0, "face": Vector2.INF, "work": false})


## 줄 선 망자를 자리가 나는 대로 세운다. all = 지도에 들어올 때 처음부터 서 있는 이들(한꺼번에).
func _drain(w: World, r: Dictionary, all: bool) -> void:
	var q: Array = r["queue"]
	var up := standing(r)
	var i := 0
	while i < q.size():
		var one: Dictionary = q[i]
		if not all and (float(one["t"]) > w.time or up >= int(_cfg["cap"])):
			i += 1
			continue
		q.remove_at(i)
		_stand_up(w, r, one)
		up += 1


func _stand_up(w: World, r: Dictionary, one: Dictionary) -> void:
	var near := (one["at"] as Vector2) if one["at"] != Vector2.INF else w.player.pos
	var at := near
	if one["stand"]:
		at += Vector2.from_angle(w.rng.range_f(-PI, PI)) * sqrt(w.rng.range_f(0.0, 1.0)) * minf(float(one["r"]), 5.5)
	else:
		var c := _take_coffin(w, r, near, float(one["r"]))
		if c >= 0:
			at = _vec(r["def"]["coffins"][c])
			w.events.push(&"coffin_open", {"room": str(r["def"]["id"]), "i": c, "pos": at})
	var spot := w.nav.nearest_walkable(at, 4.0)
	if spot == Vector2.INF:
		spot = w.nav.nearest_walkable(near, 8.0)
	if spot == Vector2.INF:
		return
	var e := w.add_enemy(str(one["kind"]), spot)
	e.apply_rank(str(one["rank"]), w.data.section("spawn"), str(one["name"]))
	w.level_enemy(e, w._lv_far)
	if str(one["name"]) != "":
		e.name = str(one["name"])
	e.leash = float(_cfg["leash"])
	e.faction = str(w.map.faction)
	var look: Vector2 = one["face"] if one["face"] != Vector2.INF else w.player.pos
	e.facing = (look - spot).angle()
	e.prev_facing = e.facing
	if one["stand"]:
		if one["work"]:
			e.aggro = float(_cfg["work_aggro"])
	else:
		e.rise(float(_cfg["rise"]))
	(r["foes"][int(one["wave"])] as Array).append(e)


## 이 자리에서 가까운 닫힌 관 하나를 연다(-1 = 남은 관이 없음).
func _take_coffin(w: World, r: Dictionary, near: Vector2, reach: float) -> int:
	var list: Array = r["def"]["coffins"]
	var best := -1
	var bd := INF
	for i in list.size():
		if r["open"].has(i):
			continue
		var p := _vec(list[i])
		var d := p.distance_to(near)
		if d > reach:
			d += 100.0
		if p.distance_to(w.player.pos) < 1.6:
			d += 50.0   # 발밑에서 바로 솟지 않게
		if d < bd:
			bd = d
			best = i
	if best >= 0:
		r["open"][best] = true
	return best


## 다음 큰 종에 열릴 관들(미리 켜지는 룬).
func _next_row(r: Dictionary) -> Array:
	var def: Dictionary = r["def"]
	var spots: Array = []
	for i in (def["waves"] as Array).size():
		var wv: Dictionary = def["waves"][i]
		if not r["fired"].has(i) and str(wv["on"]) in ["big", "any"] and (not wv.has("after") or r["fired"].has(int(wv["after"]))):
			spots.append([_vec(wv["at"]), int(wv["n"])])
			break
	var out: Array = []
	for s: Array in spots:
		var left_ids: Array = range((def["coffins"] as Array).size()).filter(func(c: int) -> bool: return not r["open"].has(c))
		left_ids.sort_custom(func(a: int, b: int) -> bool: return _vec(def["coffins"][a]).distance_squared_to(s[0]) < _vec(def["coffins"][b]).distance_squared_to(s[0]))
		out.append_array(left_ids.slice(0, int(s[1])))
	return out


func _bow(w: World, r: Dictionary) -> void:
	var n := 0
	for i: Variant in r["foes"]:
		for e: Enemy in r["foes"][i]:
			if e.alive and e.bow(float(_cfg["bow"])):
				n += 1
	w.events.push(&"bell_bow", {"room": str(r["def"]["id"]), "n": n, "time": float(_cfg["bow"])})


func bow_dmg() -> float:
	return float(_cfg.get("bow_dmg", 1.0))


func _bell_pos(w: World, id: String) -> Vector2:
	var i := w.inter.index_of(id)
	return w.inter.items[i]["pos"] if i >= 0 else w.player.pos


static func _id(r: Dictionary) -> String:
	return "" if r.is_empty() else str(r["def"]["id"])


static func _vec(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## 지도 칸 bells 검사(지도 읽을 때).
static func check(d: Dictionary, m: MapDef) -> PackedStringArray:
	var bad: PackedStringArray = []
	for r: Dictionary in d.get("rooms", []):
		var at := "map %s.bells.%s" % [m.id, r.get("id", "?")]
		for a: String in r.get("areas", []):
			if m.area(a) == null:
				bad.append("%s: 없는 바닥 '%s'" % [at, a])
		if (r.get("coffins", []) as Array).is_empty():
			bad.append(at + ": 관이 없음")
		for wv: Dictionary in r.get("waves", []):
			var on := str(wv.get("on", ""))
			if not EVENTS.has(on.get_slice(":", 0)) and not on.get_slice(":", 0) in ["bell", "done", "cleared", "hit"]:
				bad.append("%s: 모르는 때 '%s'" % [at, on])
	return bad
