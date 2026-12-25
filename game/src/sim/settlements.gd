class_name Settlements
extends RefCounted
## 잿불 야영지 밖의 거점·상단·떠돌이 규칙(g1.3.201, 거점-마을-만남 기획서 v1.1). 화면을 모른다.
##  - 거점(표식 type "settle"): 등불 빛 안은 적이 들어오지 않고, 들르면 숨등이 차고, 쓰러졌을 때 일어나는 자리가 된다.
##    그곳의 부탁이 풀리면(flag) 빛 반지름이 r → r_lit로 넓어진다.
##  - 부탁이 풀림: 조건(World.flags)이 켜지는 순간 하나. 무엇이 바뀌는지는 지도 데이터의 after·until·gates가 정한다.
##  - 불 지키기(vigil): 불을 붙이고 정한 시간을 버틴다. 멀어지거나 쓰러지면 꺼지고, 다시 붙일 수 있다.
##  - 자리를 옮기는 무리(지도 groups): 상단은 늘 한 곳, 떠돌이는 지도마다 한 사람. 야영지에 다녀오면 바뀐다.
##    떠돌이는 서로 다른 나들이에 세 번 만나고 그 사람 일도 풀리면 자리를 잡는다(settled:이름).
## 숫자·글 = data/settlements.json. 시각 제한·호감도·하루 횟수는 두지 않는다(기획서 3장).

const PACK_VIGIL := 9000      ## 불 지키기에 몰려오는 무리 번호
const PACK_WANDER := 9100     ## 떠돌이를 에워싼 무리 번호
const MEETS := 3              ## 이만큼 만나면 자리를 잡는다

var w: World
var cfg: Dictionary = {}
var outing: int = 0                ## 야영지에 다녀온 횟수(상단·떠돌이가 바뀌는 때)
var meets: Dictionary = {}         ## 떠돌이 → 만난 횟수(나들이마다 한 번만 셈)
var home: String = ""              ## 귀환지 거점 id("" = 잿불 야영지)
var marks: Dictionary = {}         ## "지도id/표식id" → true(소문으로 알게 된 자리 — 지도에 표시)
var vigil: Dictionary = {}         ## 지키는 중이면 {id, pos, t, wave, away}
var _last_meet: Dictionary = {}    ## 떠돌이 → 마지막으로 만난 나들이 번호
var _rolled: Dictionary = {}       ## 지도 id → 자리를 정한 나들이 번호
var _site: Dictionary = {}         ## 무리 id → 자리 번호(없으면 지금 없음)
var _rumor_at: int = -1            ## 소문을 들은 나들이 번호
var _rumor_text: String = ""
var was_out := false
var _lights: Array[Vector3] = []   ## 지금 지도 거점 빛(x, y, 반지름)


func _init(world: World) -> void:
	w = world
	cfg = w.data.settlements


# ------------------------------------------------------------------ 자리

func site_of(gid: String) -> int:
	return int(_site.get(gid, -1))


func shift_of(gid: String) -> Vector2:
	var s := w.map.group_shift(gid, site_of(gid))
	return s if s != Vector2.INF else Vector2.ZERO


## 지도에 들어왔을 때(World.load_map): 야영지에 다녀온 뒤 처음이면 자리를 다시 정하고, 막힘·안전한 곳을 맞춘다.
func on_map() -> void:
	vigil = {}
	refresh_perks()
	if int(_rolled.get(w.map.id, -1)) != outing:
		_roll()
	_place()


## 지금 지도의 상단·떠돌이 자리를 정한다. 같은 판·같은 나들이면 늘 같은 결과(저장했다 열어도 그대로).
func _roll() -> void:
	_rolled[w.map.id] = outing
	var pool: Array[String] = []
	for gid: String in w.map.groups:
		_site.erase(gid)
		var n: int = (w.map.groups[gid] as Array).size()
		if not is_wanderer(gid):
			_site[gid] = outing % n   # 상단: 늘 어딘가에 있고 차례로 옮긴다
			continue
		var gone := int(_wanderer(gid).get("gone_after", 0))   # 이만큼 만난 뒤에는 빈자리만 남는 사람
		if gone > 0 and int(meets.get(gid, 0)) >= gone:
			w.set_flag("fading_gone")
		if (gone > 0 or int(meets.get(gid, 0)) >= MEETS) and w.flags.has("w_" + gid):
			w.set_flag("settled:" + gid)
		if not w.flags.has("settled:" + gid):
			pool.append(gid)
	if pool.is_empty():
		return
	pool.sort()
	var who := pool[(outing + absi(w.seed_value)) % pool.size()]
	var sites: Array = w.map.groups[who]
	_site[who] = absi(hash("%s/%d/%d" % [who, outing, w.seed_value])) % sites.size()


## 정해진 자리대로 길 격자·안전한 곳·에워싼 무리를 맞춘다.
func _place() -> void:
	for gid: String in w.map.groups:
		var shift := w.map.group_shift(gid, site_of(gid))
		var list: Array = w.map.group_blocks.get(gid, [])
		for i in list.size():
			var pr: Dictionary = list[i]
			var gate := "group:%s:%d" % [gid, i]
			var at := MapDef.marker_pos(pr)
			w.nav.set_gate(gate, MapShape.make_circle(at, 0.1, "prop", 1.0), false)
			if shift != Vector2.INF:
				w.nav.set_gate(gate, MapDef.prop_block(pr, at + shift, float(pr["r"])), true)
	refresh_safe()
	_clear_camps()
	_drop_pack(PACK_WANDER)
	for gid: String in w.map.groups:
		if site_of(gid) >= 0 and str(_wanderer(gid).get("task", "")) == "pack" and not w.flags.has("w_" + gid):
			_surround(gid)


var _benched: Dictionary = {}   ## 상단·떠돌이가 자리 잡아 물러난 무리 번호 → 무리(떠나면 다시 선다)
const CAMP_CLEAR := 16.0        ## 옮겨 다니는 사람 둘레에서 물러나는 무리 거리(spawn.npc_clear와 같음)

## 옮겨 온 상단·떠돌이 둘레의 떠도는 무리를 물린다(지키는 것이 있는 보상 무리는 그대로).
func _clear_camps() -> void:
	var at_list: Array[Vector2] = []
	for gid: String in w.map.groups:
		if site_of(gid) >= 0:
			at_list.append((w.map.groups[gid] as Array)[site_of(gid)])
	var near := func(p: Vector2) -> bool:
		for a in at_list:
			if a.distance_to(p) < CAMP_CLEAR:
				return true
		return false
	for pi: int in _benched.keys():
		if (_benched[pi] as Array)[0] != w.map.id or w._pack_specs.has(pi):
			_benched.erase(pi)
		elif not near.call(((_benched[pi] as Array)[1] as Dictionary)["at"]):
			w._pack_specs[pi] = (_benched[pi] as Array)[1]
			w._spawn_pack(pi, w._pack_specs[pi])
			_benched.erase(pi)
	for pi: int in w._pack_specs.keys():
		var pk: Dictionary = w._pack_specs[pi]
		if str(pk.get("label", "")) == "" and near.call(pk["at"]):
			_benched[pi] = [w.map.id, pk]
			_drop_pack(pi)
			w._pack_specs.erase(pi)
			w._pack_down_t.erase(pi)


## 적이 들어오지 않는 곳: 지금 있는 사람 둘레 + 거점 등불 빛. 싸움이 걸린 떠돌이 곁은 뺀다.
func refresh_safe() -> void:
	w.safe_spots.clear()
	for pr in w.map.props:
		if str(pr.get("m", "")) != "npc" or pr.has("until") or pr.has("wild") or not w.shown(pr):
			continue
		if str(pr.get("after", "")).contains("!"):
			continue   # 잠깐 있다 떠나는 사람(우리에 갇힌 사람, 싸움 전의 병사)은 until과 같다. 이들 둘레까지 적이 못 드는 곳으로 치면 지키던 병사가 나를 못 본 척했다(g1.3.542)
		var gid := str(pr.get("group", ""))
		if gid != "" and str(_wanderer(gid).get("task", "")) in ["pack", "vigil"] and not w.flags.has("w_" + gid):
			continue
		w.safe_spots.append(MapDef.marker_pos(pr) + (shift_of(gid) if gid != "" else Vector2.ZERO))
	_lights.clear()
	for mk in w.map.markers_of("settle"):
		if mk.has("breach") and w.happened(str(mk["breach"])):   # 짐승이 거점 안까지 들어온 밤(잔광의 밤)
			continue
		var at := MapDef.marker_pos(mk)
		_lights.append(Vector3(at.x, at.y, light_r(mk)))


## 거점 등불이 비추는 반지름(부탁이 풀리면 넓어짐).
func light_r(mk: Dictionary) -> float:
	var r := float(mk.get("r", 8.0))
	return float(mk.get("r_lit", r)) if w.happened(str(mk.get("flag", ""))) else r


func in_light(p: Vector2) -> bool:
	for l in _lights:
		if p.distance_squared_to(Vector2(l.x, l.y)) < l.z * l.z:
			return true
	return false


# ------------------------------------------------------------------ 거점에 들름 · 귀환지

## 구역에 들어섰다: 거점이면 숨등을 채우고(처음이면 귀환지로 고를 수 있게 됨), 야영지면 나들이 하나가 끝난다.
func on_zone(zid: String) -> void:
	if w.in_camp():
		if was_out:
			was_out = false
			advance()
		return
	was_out = true
	for mk in w.map.markers_of("settle"):
		if str(mk.get("zone", "")) != zid:
			continue
		w.player.refill_flask()
		var first := not w.flags.has("been:" + str(mk["id"]))
		w.set_flag("been:" + str(mk["id"]))
		w.events.push(&"settle_entered", {"id": str(mk["id"]), "name": str(mk.get("name", "")), "first": first,
			"home": (cfg.get("homes", {}) as Dictionary).values().has(str(mk["id"]))})


## 나들이가 끝났다 → 상단이 옮기고 떠돌이가 바뀐다.
func advance() -> void:
	outing += 1
	w.quests.on_outing()
	if not w.map.groups.is_empty() and int(_rolled.get(w.map.id, -1)) != outing:
		_roll()
		_place()
		w.events.push(&"places_changed", {})


## 다녀간 거점의 귀환 자리(쓰러졌을 때 가장 가까운 곳에서 일어난다).
func return_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for mk in w.map.markers_of("settle"):
		if w.flags.has("been:" + str(mk["id"])) and mk.has("home"):
			out.append(MapShape._vec(mk["home"], "", PackedStringArray()))
	return out


## 이 사람이 있는 거점(settlements.json homes). 없으면 "".
func home_of(who: String) -> String:
	return str((cfg.get("homes", {}) as Dictionary).get(who, ""))


## 귀환지로 고른다(그 거점 사람과 말하는 동안, World.has_service가 확인).
func set_home(id: String) -> void:
	home = id
	w.events.push(&"home_set", {"id": id, "name": str(home_point()["name"])})


## 귀환 도착 자리 {id, map, pos, name}. 고른 거점이 없으면 잿불 야영지.
func home_point() -> Dictionary:
	var start := w.data.str_of("world.start_map")
	for mid: String in cfg.get("maps", []):
		if home == "":
			break
		for mk: Dictionary in GameData.field()[mid]["settle"] if GameData.field().has(mid) else w.data.map(mid).markers_of("settle"):
			if str(mk["id"]) == home:
				return {"id": home, "map": mid, "pos": MapShape._vec(mk["home"], "", PackedStringArray()), "name": str(mk["name"]),
					"zone": str(mk.get("zone", ""))}
	return {"id": "", "map": start, "pos": w.data.map(start).spawn, "name": "잿불 야영지", "zone": ""}


# ------------------------------------------------------------------ 부탁이 풀림

## 끝낸 부탁이 남긴 것(settlements.json solved의 cap·bag): 숨등이 담는 양 +비율, 짐 칸 +개. 조건에서 셈하므로 따로 저장하지 않는다.
func refresh_perks() -> void:
	var cap := 0.0
	var bag := 0
	var solved: Dictionary = cfg.get("solved", {})
	for key: String in solved:
		if w.flags.has(key):
			cap += float((solved[key] as Dictionary).get("cap", 0.0))
			bag += int((solved[key] as Dictionary).get("bag", 0))
	var g := w.player.growth
	if is_equal_approx(g.perk_cap, cap) and g.perk_bag == bag:
		return
	g.perk_cap = cap
	g.perk_bag = bag
	w.player.refresh_light_cap()


## 조건 하나가 켜졌다: 모아야 켜지는 조건(all)을 살피고, 풀린 부탁이면 보상과 소식.
func on_flag(key: String) -> void:
	refresh_safe()
	for it in w.inter.items:
		if str(it.get("flag", "")) == key:
			w.inter.done[w.inter.key_of(it)] = true
	var all: Dictionary = cfg.get("all", {})
	for goal: String in all:
		if not w.flags.has(goal) and w.happened("&".join(PackedStringArray(all[goal] as Array))):
			w.set_flag(goal)
	var s: Dictionary = (cfg.get("solved", {}) as Dictionary).get(key, {})
	if s.is_empty():
		return
	var ev := {"key": key, "title": str(s.get("title", "")), "text": str(s.get("text", ""))}
	var sh := int(s.get("shards", 0))
	if sh > 0:
		w.player.growth.add_shards(sh)
		ev["shards"] = sh
	refresh_perks()
	if s.has("gear"):
		w.loot.give_gear(w, str(s["gear"][0]), int(s["gear"][1]))
	for i in int(s.get("runes", 0)):   # 자동 룬: 다 가졌으면 빛 조각으로
		w.give_class_rune(key)
	if bool(s.get("flask", false)):
		w.player.refill_flask()
		ev["flask"] = true
	if str(s.get("record", "")) != "":
		w.records_read[str(s["record"])] = true
		w.texts_read[str(s["record"])] = true
		ev["record"] = str(s["record"])
	if str(s.get("mark", "")) != "":
		marks[str(s["mark"])] = true
	w.events.push(&"place_solved", ev)
	if float(s.get("xp", 0.0)) > 0.0:
		w.gain_xp(float(s["xp"]))


# ------------------------------------------------------------------ 떠돌이

func is_wanderer(gid: String) -> bool:
	return (cfg.get("wanderers", {}) as Dictionary).has(gid)


func _wanderer(gid: String) -> Dictionary:
	return (cfg.get("wanderers", {}) as Dictionary).get(gid, {})


func meets_of(who: String) -> int:
	return int(meets.get(who, 0))


## 말을 걸었다: 나들이마다 한 번만 센다. 밝힐 등불이 남지 않은 병사의 일은 그 자리에서 풀린다.
func on_meet(who: String) -> void:
	if not is_wanderer(who) or int(_last_meet.get(who, -1)) == outing:
		return
	_last_meet[who] = outing
	meets[who] = meets_of(who) + 1
	if str(_wanderer(who).get("task", "")) == "lamp" and _dark_lamps() == 0:
		w.set_flag("w_" + who)


## 지금 여기 있고 만난 적 있는 떠돌이 가운데 이런 일(task)을 맡긴 사람의 일을 마친다.
func _finish_task(task: String) -> void:
	for gid: String in w.map.groups:
		if site_of(gid) >= 0 and str(_wanderer(gid).get("task", "")) == task and meets_of(gid) > 0:
			w.set_flag("w_" + gid)


func on_lamp() -> void:
	_finish_task("lamp")


func _dark_lamps() -> int:
	var n := 0
	for mk in w.map.markers_of("lamp"):
		if not w.is_lamp_lit(str(mk["id"])) and str(mk.get("hold", "")) == "":
			n += 1
	return n


func on_kill(e: Enemy) -> void:
	if e.rank == "named":
		_finish_task("named")
	if e.pack != PACK_WANDER:
		return
	for m: Enemy in w._packs.get(PACK_WANDER, []):
		if m != e and m.alive and m.state != Enemy.State.DEAD:
			return
	for gid: String in w.map.groups:
		if site_of(gid) >= 0 and str(_wanderer(gid).get("task", "")) == "pack":
			w.set_flag("w_" + gid)


func _surround(gid: String) -> void:
	var at: Vector2 = (w.map.groups[gid] as Array)[site_of(gid)]
	_send(PACK_WANDER, at, _wanderer(gid).get("mobs", []) as Array, 3.6, false)


# ------------------------------------------------------------------ 불 지키기

func start_vigil(id: String, at: Vector2) -> void:
	var v: Dictionary = (cfg.get("vigils", {}) as Dictionary).get(id, {})
	if v.is_empty() or not vigil.is_empty() or w.happened(str(v["flag"])):
		return
	for f: Variant in v.get("before", []):   # 차례가 있는 불(도관 셋, q_c03): 먼저 켤 것이 남았으면 꺼지고 지키던 것이 깬다
		if not w.happened(str(f)):
			w.events.push(&"vigil_failed", {"id": id, "title": str(v.get("wrong_title", "불이 꺼졌다")), "text": str(v.get("wrong", ""))})
			_send(PACK_VIGIL + 3, at, v.get("wrong_mobs", []), float(v.get("ring", 11.0)), true)
			return
	_drop_pack(PACK_VIGIL)
	vigil = {"id": id, "pos": at, "t": 0.0, "wave": 0, "away": 0.0, "time": float(v["time"]), "r": float(v["r"])}
	w.events.push(&"vigil_started", {"id": id, "pos": at, "time": float(v["time"]), "text": str(v.get("start", "")), "flag": str(v["flag"])})


func on_down() -> void:
	_fail_vigil()


func _fail_vigil() -> void:
	if vigil.is_empty():
		return
	var v: Dictionary = cfg["vigils"][vigil["id"]]
	w.events.push(&"vigil_failed", {"id": str(vigil["id"]), "text": str(v.get("fail", "")), "flag": str(v["flag"])})
	vigil = {}


func tick() -> void:
	if vigil.is_empty():
		return
	var v: Dictionary = cfg["vigils"][vigil["id"]]
	vigil["t"] = float(vigil["t"]) + w.dt
	var waves: Array = v.get("waves", [])
	var k := int(vigil["wave"])
	if k < waves.size() and float(vigil["t"]) >= float(waves[k][0]):
		vigil["wave"] = k + 1
		_send(PACK_VIGIL + k, vigil["pos"], waves[k][1], float(v.get("ring", 11.0)), true, int(v.get("lv", 0)))
	# 4초 넘게 멀리 있으면 불이 죽는다(한 번 밀려난 것은 봐준다)
	var far := w.player.pos.distance_to(vigil["pos"]) > float(vigil["r"])
	vigil["away"] = float(vigil["away"]) + w.dt if far else 0.0
	if float(vigil["away"]) > 4.0:
		_fail_vigil()
	elif float(vigil["t"]) >= float(v["time"]):
		var id := str(vigil["id"])
		var at: Vector2 = vigil["pos"]
		vigil = {}
		w.events.push(&"vigil_done", {"id": id, "pos": at})
		for it in w.inter.items:   # 다 살아난 불은 다시 붙일 것이 없다
			if str(it.get("vigil", "")) == id:
				w.inter.done[w.inter.key_of(it)] = true
		w.set_flag(str(v["flag"]))


## 무리 하나를 자리 둘레 고리에 세운다. angry = 서자마자 쫓아온다.
func _send(pack: int, at: Vector2, mobs: Array, ring: float, angry: bool, lv := 0) -> void:
	if not w.spawn_enabled:
		return
	_drop_pack(pack)
	var list: Array = []
	var a0 := w.wander_rng.range_f(0.0, TAU)
	for i in mobs.size():
		var q := Vector2.INF
		for t in 8:   # 벼랑·물 쪽이면 옆으로 돌려 본다
			q = w.nav.nearest_walkable(at + Vector2.from_angle(a0 + TAU * (float(i) / mobs.size() + t * 0.13)) * ring, 3.0)
			if q != Vector2.INF and not w.nav.find_path(q, at).is_empty():
				break
		if q == Vector2.INF:
			continue
		list.append({"kind": str(mobs[i]), "rank": "", "at": q, "facing": (at - q).angle()})
	if list.is_empty():
		return
	w._spawn_pack(pack, {"at": at, "mobs": list, "label": "", "lv": lv, "faction": str(w.map.zone_at(at).get("faction", w.map.faction))})
	if angry:
		w.wake_pack(w._packs[pack][0])


func _drop_pack(pack: int) -> void:
	for p: int in ([PACK_VIGIL, PACK_VIGIL + 1, PACK_VIGIL + 2, PACK_VIGIL + 3] if pack == PACK_VIGIL and vigil.is_empty() else [pack]):
		for m: Enemy in w._packs.get(p, []):
			m.alive = false
			w._by_id.erase(m.id)
			w.enemies.erase(m)
		w._packs.erase(p)


# ------------------------------------------------------------------ 소문(상단)

## 아직 안 가 본 네임드·숨은 짐 하나를 지도에 표시하고 그 말을 돌려준다. 나들이마다 하나.
func rumor() -> String:
	if _rumor_at == outing and _rumor_text != "":
		return _rumor_text
	var pool: Array[Array] = []
	var near := {}
	for s: String in GameData.field():
		if w.visited.has(s):
			near[s] = true
			for wk: Dictionary in GameData.field()[s]["walks"]:
				near[str(wk["to"])] = true
	for mid: String in cfg.get("maps", []):
		if GameData.field().has(mid):   # 큰 들판의 장은 표만 읽는다(아홉 장을 모두 열면 멈칫한다). 가 본 장과 그 이웃의 소문만
			if near.has(mid):
				for ru: Dictionary in GameData.field()[mid]["rumors"]:
					var rk := mid + "/" + str(ru["id"])
					if not marks.has(rk) and not w.inter.done.has(rk):
						pool.append([rk, str(ru["kind"]), null, ru])
			continue
		var m := w.data.map(mid)
		for mk in m.markers:
			var key := mid + "/" + str(mk.get("id", ""))
			if marks.has(key) or w.inter.done.has(key):
				continue
			if str(mk.get("reward", "")) == "named":
				pool.append([key, "named", m, mk])
			elif str(mk.get("hidden_by", "")) != "":
				pool.append([key, "hidden", m, mk])
	var lines: Dictionary = cfg.get("rumor", {})
	_rumor_at = outing
	if pool.is_empty():
		_rumor_text = str(lines.get("none", ""))
		return _rumor_text
	var got: Array = pool[absi(hash("rumor/%d/%d" % [outing, w.seed_value])) % pool.size()]
	marks[str(got[0])] = true
	var gm: MapDef = got[2] if got[2] != null else w.data.map(str(got[0]).get_slice("/", 0))
	var mk_at := gm.markers.filter(func(k: Dictionary) -> bool: return str(k.get("id", "")) == str((got[3] as Dictionary)["id"]))
	var place := str(gm.zone_at(MapDef.marker_pos(mk_at[0])).get("name", gm.name))
	_rumor_text = str(lines.get(str(got[1]), "")).format({"place": place})
	w.events.push(&"mark_added", {"key": str(got[0])})
	return _rumor_text


# ------------------------------------------------------------------ 저장

func save_state() -> Dictionary:
	return {"outing": outing, "meets": meets.duplicate(), "last": _last_meet.duplicate(), "home": home, "marks": marks.keys(),
		"rumor_at": _rumor_at, "rumor": _rumor_text, "out": was_out}


## 자리는 나들이 번호와 판 시드로 다시 정해진다(같은 값이면 같은 자리).
func load_state(d: Dictionary) -> void:
	outing = int(d.get("outing", 0))
	home = str(d.get("home", ""))
	_rumor_at = int(d.get("rumor_at", -1))
	_rumor_text = str(d.get("rumor", ""))
	was_out = bool(d.get("out", false))
	_rolled.clear()
	meets.clear()
	_last_meet.clear()
	for k: Variant in d.get("meets", {}):
		meets[str(k)] = int(d["meets"][k])
	for k: Variant in d.get("last", {}):
		_last_meet[str(k)] = int(d["last"][k])
	for k: Variant in d.get("marks", []):
		marks[str(k)] = true


## 이어 하기로 자리에 선 뒤: 바깥에서 저장했는데 야영지에서 일어났으면 그 나들이는 끝난 것.
func resume(out: bool) -> void:
	was_out = out
	if out and w.in_camp():
		was_out = false
		advance()


## 데이터 검사(GameData가 부름).
static func check(cfg_: Dictionary, people: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	for who: Variant in cfg_.get("wanderers", {}):
		if not people.has(who):
			bad.append("settlements.wanderers.%s: npcs.json에 없는 사람" % who)
		if not (cfg_.get("solved", {}) as Dictionary).has("w_" + str(who)):
			bad.append("settlements.solved.w_%s: 일이 풀렸을 때 글 필요" % who)
	for who: Variant in cfg_.get("homes", {}):
		if not people.has(who):
			bad.append("settlements.homes.%s: npcs.json에 없는 사람" % who)
	for id: Variant in cfg_.get("vigils", {}):
		var v: Dictionary = cfg_["vigils"][id]
		if str(v.get("flag", "")) == "" or float(v.get("time", 0.0)) <= 0.0 or float(v.get("r", 0.0)) <= 0.0:
			bad.append("settlements.vigils.%s: flag·time·r 필요" % id)
	return bad
