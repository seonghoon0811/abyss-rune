class_name Loot
extends RefCounted
## 바닥에 떨어진 장비(장비 기준서 v1 7장): 처치·그릇이 떨구고, 좌클릭(다가가 줍기)·G(가까운 것)로 줍는다.
## 빈 것(등급 1)은 바닥에 남기지 않고 그 자리에서 빛 조각으로 바뀐다(바닥 쓰레기 막기 — POE2 단점).
## 바닥 물건 하나 = {id, item, pos, t(남은 초)}. 지도를 옮기면 비운다.

var drops: Array[Dictionary] = []
var want := -1      ## 다가가는 중인 바닥 물건 id
var _next_id := 1


func clear() -> void:
	drops.clear()
	want = -1


func index_of(id: int) -> int:
	for i in drops.size():
		if int(drops[i]["id"]) == id:
			return i
	return -1


func cfg(w: World) -> Dictionary:
	return w.data.balance.get("gear", {})


## 처치 하나: 순위별 확률·확정 수(네임드 1 + 확률, 보스 각인된 2 + 1~2).
func on_kill(w: World, e: Enemy) -> void:
	var c := cfg(w)
	if c.is_empty():
		return
	var rank := e.rank
	var ilvl := maxi(e.level, 1)
	var n := 0
	var min_g := 1
	match rank:
		"named":
			var nd: Dictionary = c.get("named_drop", {})
			n = int(nd.get("n", 1)) + (1 if w.rng.chance(float((c.get("drop", {}) as Dictionary).get("named", 0.4))) else 0)
			min_g = int(nd.get("min_grade", 2))
		"boss":
			var bd: Dictionary = c.get("boss_drop", {})
			n = int(bd.get("n", 2)) + w.rng.range_i(1, maxi(int(bd.get("extra", 1)), 1))
			min_g = int(bd.get("min_grade", 3))
		_:
			if w.rng.chance(float((c.get("drop", {}) as Dictionary).get(rank, 0.06)) * e.share):
				n = 1
	for i in n:
		# 보스: 확정 몫(n)은 바닥 등급 이상, 덤은 아무 등급
		var g := min_g if rank != "boss" or i < int((c.get("boss_drop", {}) as Dictionary).get("n", 2)) else 1
		_spawn(w, ilvl, rank, e.pos, g)
	if rank == "named" or rank == "boss":
		chase_drop(w, e)


## 노리는 전리품(g1.3.223, balance gear.uniques_drop · uniques[].from): 네임드·보스마다 자기 표가 있다.
## 키 = "boss:지도 id" · "named:이름". 보스를 처음 쓰러뜨리면 표에서 하나 확정(boss_first), 그 뒤엔 확률 + 불운 막이
## (놓칠 때마다 pity_step씩 올라 pity_max까지, 얻으면 0 — D4·POE2엔 없고 로스트아크 장인의 기운과 같은 자리).
## 표 = 내 직업 고유 + 모든 직업 고유. 돌려줌: 떨어뜨린 고유 id("" = 없음).
func chase_drop(w: World, e: Enemy) -> String:
	var c := cfg(w)
	var ud: Dictionary = c.get("uniques_drop", {})
	if ud.is_empty():
		return ""
	var key := chase_key(w, e)
	var pool := chase_pool(c, key, w.player.class_id)
	if pool.is_empty():
		return ""
	var g := w.player.growth
	var rank := e.rank
	var sure := rank == "boss" and bool(ud.get("boss_first", true)) and not g.chase_got.has(key)
	var p := float(ud.get(rank, 0.0)) + float(g.chase.get(key, 0.0))
	if not sure and not w.rng.chance(p):
		var step := float((ud.get("pity_step", {}) as Dictionary).get(rank, 0.0))
		var top := float((ud.get("pity_max", {}) as Dictionary).get(rank, 0.0))
		g.chase[key] = minf(float(g.chase.get(key, 0.0)) + step, top)
		return ""
	g.chase[key] = 0.0
	if rank == "boss":
		g.chase_got[key] = true
	var u: Dictionary = pool[w.rng.range_i(0, pool.size() - 1)]
	var it := Gear.make_unique(c, u, maxi(e.level, int(u.get("lv", 1))), w.rng, w.player.class_id, w.data.balance.get("classes", {}), g.next_uid)
	g.next_uid += 1
	drop_item(w, it, e.pos, true)
	return str(u["id"])


static func chase_key(w: World, e: Enemy) -> String:
	if e.rank == "boss":
		return "boss:" + (floor_root(w.map.id) if w.map != null else "")
	return "named:" + e.name


## 층 번호(_f2)를 뗀 던전 이름. 보스는 맨 아래층에 있고 표는 던전 이름으로 적혀 있어, 안 떼면 보스 표가 하나도 안 맞는다.
static func floor_root(id: String) -> String:
	var i := id.rfind("_f")
	return id.substr(0, i) if i > 0 and id.substr(i + 2).is_valid_int() else id


## 이 키(네임드·보스)가 내 직업에게 줄 수 있는 고유 룬 목록.
static func chase_pool(c: Dictionary, key: String, cls: String) -> Array:
	var out: Array = []
	var us: Dictionary = c.get("uniques", {})
	for group: String in [cls, "any"]:
		for u: Variant in (us.get(group, []) as Array):
			if u is Dictionary and ((u as Dictionary).get("from", []) as Array).has(key) and Gear.slot_ready(str((u as Dictionary).get("slot", ""))):
				out.append(u)
	return out


## 그릇(상호작용): balance gear.cache_drop[종류] = [수, 바닥 등급].
func drop_cache(w: World, kind: String, at: Vector2) -> void:
	var c := cfg(w)
	var cd: Array = (c.get("cache_drop", {}) as Dictionary).get(kind, [])
	if cd.size() < 2:
		return
	var ilvl := maxi(w.thr.place_lv(w.map.id, at).y, 1)
	for i in int(cd[0]):
		_spawn(w, ilvl, "elite", at, int(cd[1]))


func _spawn(w: World, ilvl: int, rank: String, at: Vector2, min_grade: int) -> void:
	var c := cfg(w)
	var g := w.player.growth
	var it := Gear.roll_item(c, ilvl, rank, w.rng, w.player.class_id, w.data.balance.get("classes", {}), g.next_uid, min_grade, "", 4,
		g.empty_slot_k(drops.map(func(d: Dictionary) -> Dictionary: return d["item"])), w.held_kind())
	g.next_uid += 1
	if int(it["grade"]) <= 1:
		var got := Gear.salvage_yield(c, it)   # 빈 것은 짐에 안 들어오고 그 자리에서 부서짐: 빛 조각과 룬 먼지
		var n := int(got.get("light", 0))
		g.add_mats(got)
		w.events.push(&"shards_gained", {"n": n, "dust": int(got.get("dust", 0)), "pos": at, "source": "plain_gear"})
		return
	drop_item(w, it, at)


## 이야기 보상: 내 직업 무기 하나를 발밑에(g1.3.292). 등급은 정해져 있고 룬 줄만 굴린다.
func give_weapon(w: World, grade: int) -> void:
	give_gear(w, "weapon", grade)


## 부탁 보상: 정해진 부위 하나(g1.3.354).
func give_gear(w: World, slot: String, grade: int) -> void:
	var c := cfg(w).duplicate()
	if c.is_empty():
		return
	c["own_weapon"] = 1.0
	c["held_weapon"] = 1.0   # 부탁 보상 = 지금 쥔 종류
	var g := w.player.growth
	var it := Gear.roll_item(c, maxi(w.player.level, 1), "named", w.rng, w.player.class_id, w.data.balance.get("classes", {}),
		g.next_uid, grade, slot, grade, {}, w.held_kind())
	g.next_uid += 1
	drop_item(w, it, w.player.pos)


## 바닥에 장비 하나 놓기(쓰러진 자리 둘레에 흩뿌림). chase = 노리던 전리품(화면이 더 크게 알림).
func drop_item(w: World, it: Dictionary, at: Vector2, chase := false) -> void:
	var c := cfg(w)
	var ang := w.rng.range_f(0.0, TAU)
	var p := at + Vector2.from_angle(ang) * w.rng.range_f(0.4, 1.4)
	var q := w.nav.nearest_walkable(p, 2.0)
	if q != Vector2.INF:
		p = q
	var d := {"id": _next_id, "item": it, "pos": p, "t": float(c.get("despawn", 300.0))}
	_next_id += 1
	drops.append(d)
	w.events.push(&"loot_drop", {"id": d["id"], "pos": p, "from": at, "grade": int(it["grade"]), "name": str(it["name"]),
		"unique": it.has("unique"), "chase": chase})


func nearest(p: Vector2, r: float) -> int:
	var best := -1
	var bd := r
	for d: Dictionary in drops:
		var dd := p.distance_to(d["pos"])
		if dd <= bd:
			bd = dd
			best = int(d["id"])
	return best


## 한 칸 전: 바닥 물건을 집으라는 명령(좌클릭 loot_id · G)을 보고 다가가기·줍기.
func pre_tick(w: World, cmd: PlayerCmd) -> PlayerCmd:
	var p := w.player
	var r := float(cfg(w).get("pickup_r", 1.3))
	var asked := -1
	if cmd.attack_pressed and cmd.loot_id >= 0 and cmd.target_id < 0:
		asked = cmd.loot_id
	elif cmd.pressed(&"interact") and cmd.use_id < 0:
		var n := nearest(p.pos, 3.5)
		# 짐이 가득 차면 못 줍는 물건이 G를 가로채지 않는다(g1.3.336, 묘소 봇: 곁의 주검을 끝내 못 뒤졌다)
		if n >= 0 and (p.growth.bag.size() < p.growth.bag_size() or w.inter.nearest(p.pos, float(w.data.section("interact").get("key_r", 3.5))) < 0):
			asked = n
	if asked >= 0 and index_of(asked) >= 0:
		var c := cmd.copy()
		c.attack_pressed = false
		c.attack_held = false
		c.presses.erase(&"interact")
		want = asked
		p.attack_target = -1
		var d: Dictionary = drops[index_of(asked)]
		if p.pos.distance_to(d["pos"]) <= r:
			_pick(w, asked)
			want = -1
			return c
		p.set_path(w.nav.find_path(p.pos, d["pos"]))
		return c
	if want < 0:
		return cmd
	var other := cmd.move_pressed or cmd.attack_pressed or cmd.pressed(&"dash") or cmd.pressed(&"recall")
	for k: StringName in Player.SKILL_KEYS:
		if cmd.pressed(k):
			other = true
	var i := index_of(want)
	if other or i < 0 or p.act == Player.Act.DOWN:
		want = -1
		return cmd
	if p.pos.distance_to(drops[i]["pos"]) <= r:
		_pick(w, want)
		want = -1
		p.stop()
		return cmd
	if p.path.is_empty() and p.act == Player.Act.FREE:
		# 물건이 돌무더기·담 틈에 떨어져 더 못 다가가도, 갈 수 있는 데까지 갔고 손이 닿을 만하면 줍는다(g1.3.305 — 예전엔 영영 못 주웠다)
		if p.pos.distance_to(drops[i]["pos"]) <= r + 1.7:
			_pick(w, want)
		want = -1
		return cmd
	var walk := cmd.copy()
	walk.attack_held = false
	return walk


func _pick(w: World, id: int) -> void:
	var i := index_of(id)
	if i < 0:
		return
	var d: Dictionary = drops[i]
	(d["item"] as Dictionary)["new"] = true   # 짐 창에서 「새로 주움」 표시(올리면 지워짐)
	if not w.player.growth.bag_add(d["item"]):
		w.events.push(&"bag_full", {"pos": d["pos"]})
		return
	drops.remove_at(i)
	w.events.push(&"loot_pick", {"id": id, "pos": d["pos"], "grade": int(d["item"]["grade"]), "name": str(d["item"]["name"])})


## 한 칸 뒤: 오래된 것 지우기.
func post_tick(w: World) -> void:
	for j in range(drops.size() - 1, -1, -1):
		drops[j]["t"] = float(drops[j]["t"]) - w.dt
		if float(drops[j]["t"]) <= 0.0:
			w.events.push(&"loot_gone", {"id": int(drops[j]["id"])})
			drops.remove_at(j)


## 시험·봇: 바닥 것을 모두 바로 줍는다(짐이 차면 남김). 돌려줌 = 주운 수.
func pick_all(w: World) -> int:
	var n := 0
	for d: Dictionary in drops.duplicate():
		var before := drops.size()
		_pick(w, int(d["id"]))
		if drops.size() < before:
			n += 1
	return n
