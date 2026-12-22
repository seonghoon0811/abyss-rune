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
			if w.rng.chance(float((c.get("drop", {}) as Dictionary).get(rank, 0.06))):
				n = 1
	# 룬석(g1.3.197): 등급별 확률로 바로 주머니에(바닥에 떨어뜨리지 않음 — 빛 조각처럼)
	var sc := Gear.stone_cfg(c)
	if not sc.is_empty() and w.rng.chance(float((sc.get("drop", {}) as Dictionary).get(rank, 0.0))):
		var sid := Gear.roll_stone(c, rank, w.rng)
		w.player.growth.add_stone(sid, 1)
		w.events.push(&"stone_gained", {"id": sid, "name": Gear.stone_name(sid), "pos": e.pos})
	for i in n:
		# 보스: 확정 몫(n)은 바닥 등급 이상, 덤은 아무 등급
		var g := min_g if rank != "boss" or i < int((c.get("boss_drop", {}) as Dictionary).get("n", 2)) else 1
		_spawn(w, ilvl, rank, e.pos, g)


## 그릇(상호작용): balance gear.cache_drop[종류] = [수, 바닥 등급].
func drop_cache(w: World, kind: String, at: Vector2) -> void:
	var c := cfg(w)
	var cd: Array = (c.get("cache_drop", {}) as Dictionary).get(kind, [])
	if cd.size() < 2:
		return
	var ilvl := maxi(w.map_lv_range(w.map.id).y, 1)
	for i in int(cd[0]):
		_spawn(w, ilvl, "elite", at, int(cd[1]))


func _spawn(w: World, ilvl: int, rank: String, at: Vector2, min_grade: int) -> void:
	var c := cfg(w)
	var g := w.player.growth
	var it := Gear.roll_item(c, ilvl, rank, w.rng, w.player.class_id, w.data.balance.get("classes", {}), g.next_uid, min_grade)
	g.next_uid += 1
	if int(it["grade"]) <= 1:
		var n := Gear.salvage_value(c, it)
		g.add_shards(n)
		w.events.push(&"shards_gained", {"n": n, "pos": at, "source": "plain_gear"})
		return
	# 쓰러진 자리 둘레에 흩뿌림(겹치지 않게), 걸을 수 있는 곳으로
	var ang := w.rng.range_f(0.0, TAU)
	var p := at + Vector2.from_angle(ang) * w.rng.range_f(0.4, 1.4)
	var q := w.nav.nearest_walkable(p, 2.0)
	if q != Vector2.INF:
		p = q
	var d := {"id": _next_id, "item": it, "pos": p, "t": float(c.get("despawn", 300.0))}
	_next_id += 1
	drops.append(d)
	w.events.push(&"loot_drop", {"id": d["id"], "pos": p, "from": at, "grade": int(it["grade"]), "name": str(it["name"]),
		"unique": it.has("unique")})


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
		if n >= 0:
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
