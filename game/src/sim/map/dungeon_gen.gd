class_name DungeonGen
extends RefCounted
## 던전 지도 만들기(프로젝트 문서 claude/지도-기준서.md 3-2). 조리법 + 시드 → 지도 사전(data/maps JSON과 같은 모양).
##
## 1) 큰 격자(한 칸 cell m)에서 주 경로를 북쪽으로 걸어 나가며 방 자리를 잡는다(남쪽으로는 돌아가지 않음).
## 2) 곁방을 붙인다 — 막다른 곳은 반드시 보상(정예·제단·네임드).
## 3) 격자에서 이웃한 방끼리 이어 고리를 만든다(되돌아가기 줄이기).
## 4) 방마다 모양(7종, 같은 모양 연달아 금지)·꾸밈·표식·구역 이름을 붙인다.
## 카메라가 45° 돌아 있어 격자에 맞춰 지은 방·통로가 화면에서는 마름모·사선으로 보인다.
## 같은 시드 = 같은 지도. 조건(고리 수 등)을 못 채우면 시드를 바꿔 다시 짓는다(최대 TRIES번).

const TRIES := 64
const SHAPES_MAIN: Array[String] = ["rounded", "circle", "octagon", "cross", "ell", "cave"]
const SHAPES_BRANCH: Array[String] = ["circle", "cave", "rounded", "octagon"]
const STEP_N := Vector2i(0, -1)


class Room:
	var cell := Vector2i.ZERO
	var center := Vector2.ZERO
	var role := "room"        ## entry | room | hall | rest | boss | branch
	var shape := "circle"
	var r := 8.0
	var links: Array[int] = []
	var main_index := -1      ## 주 경로 순서(곁방은 -1)
	var parent := -1          ## 곁방이 붙은 방
	var id := ""


## raw = 지도 파일(generate 칸에 조리법). 결과는 MapDef.parse가 읽는 사전.
static func generate(raw: Dictionary, seed_value: int) -> Dictionary:
	var g: Dictionary = raw.get("generate", {})
	var last: Array = []
	var rng := RandomNumberGenerator.new()
	for attempt in TRIES:
		rng.seed = hash([str(raw.get("id", "")), seed_value, attempt])
		var rooms := _layout(g, rng)
		last = rooms
		if not rooms.is_empty():
			return _realize(raw, g, rooms, rng, attempt)
	push_error("던전 만들기 실패: %s 시드 %d (조건을 %d번 못 채움)" % [raw.get("id", "?"), seed_value, TRIES])
	return _realize(raw, g, last, rng, TRIES)


# ------------------------------------------------------------------ 1~3 배치(격자)

static func _range_i(g: Dictionary, key: String, lo: int, hi: int, rng: RandomNumberGenerator) -> int:
	var v: Array = g.get(key, [lo, hi])
	return rng.randi_range(int(v[0]), int(v[1]))


## 성공하면 방 목록, 조건을 못 채우면 빈 배열.
static func _layout(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var rooms: Array = []
	var at: Dictionary = {}   ## Vector2i → 방 번호
	var n_main := _range_i(g, "main_rooms", 6, 8, rng)
	var cur := Vector2i.ZERO
	var e := Room.new()
	e.role = "entry"
	e.main_index = 0
	_add(rooms, at, e, cur)
	var last_dir := STEP_N
	for i in range(1, n_main):
		var options: Array[Vector2i] = []
		var weights: Array[float] = []
		for d: Vector2i in [STEP_N, Vector2i(1, 0), Vector2i(-1, 0)]:
			if at.has(cur + d):
				continue
			options.append(d)
			# 북쪽이 기본, 옆걸음은 같은 쪽으로 두 번까지만 자연스럽게
			weights.append(3.0 if d == STEP_N else (0.8 if d == last_dir else 1.5))
		if options.is_empty():
			return []
		var d2 := options[_pick(weights, rng)]
		cur += d2
		last_dir = d2
		var r := Room.new()
		r.main_index = i
		_add(rooms, at, r, cur)
		_link(rooms, rooms.size() - 2, rooms.size() - 1)
	# 쉼터 → 보스방: 북쪽으로 두 칸. 보스방 둘레(쉼터 쪽 빼고)는 비어 있어야 큰 방이 들어간다
	var rest_cell := cur + STEP_N
	var boss_cell := rest_cell + STEP_N
	for c: Vector2i in [rest_cell, boss_cell, boss_cell + STEP_N, boss_cell + Vector2i(1, 0), boss_cell + Vector2i(-1, 0),
			rest_cell + Vector2i(1, 0), rest_cell + Vector2i(-1, 0)]:
		if at.has(c):
			return []
	var rest := Room.new()
	rest.role = "rest"
	rest.main_index = n_main
	_add(rooms, at, rest, rest_cell)
	_link(rooms, rooms.size() - 2, rooms.size() - 1)
	var boss := Room.new()
	boss.role = "boss"
	boss.main_index = n_main + 1
	_add(rooms, at, boss, boss_cell)
	_link(rooms, rooms.size() - 2, rooms.size() - 1)
	# 고정 조각(대회랑): 주 경로 가운데쯤 방 하나
	var hall_i := rng.randi_range(2, maxi(2, n_main - 2))
	(rooms[hall_i] as Room).role = "hall"
	# 곁방: 쉼터·보스방에 붙지 않는 빈 이웃 칸
	var n_branch := _range_i(g, "branches", 2, 3, rng)
	var blocked := {rest_cell: true, boss_cell: true}
	for c: Vector2i in [rest_cell, boss_cell]:
		for d: Vector2i in [STEP_N, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			blocked[c + d] = true
	var spots: Array = []   ## [부모 번호, 칸]
	for i in range(1, n_main):
		for d: Vector2i in [STEP_N, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			var c2 := (rooms[i] as Room).cell + d
			if not at.has(c2) and not blocked.has(c2) and c2.y <= 0:
				spots.append([i, c2])
	_shuffle(spots, rng)
	var placed := 0
	for s: Array in spots:
		if placed >= n_branch:
			break
		var c3: Vector2i = s[1]
		if at.has(c3):
			continue
		var b := Room.new()
		b.role = "branch"
		b.parent = int(s[0])
		_add(rooms, at, b, c3)
		_link(rooms, int(s[0]), rooms.size() - 1)
		placed += 1
	if placed < int((g.get("branches", [2, 3]) as Array)[0]):
		return []
	# 고리: 격자에서 이웃한데 아직 안 이어진 두 방(쉼터·보스방 제외, 주 경로에서 두 칸 이상 떨어진 사이)
	var n_loop := _range_i(g, "loops", 1, 2, rng)
	var pairs: Array = []
	for i in rooms.size():
		var a := rooms[i] as Room
		if a.role in ["rest", "boss"]:
			continue
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if not at.has(a.cell + d):
				continue
			var j := int(at[a.cell + d])
			var b2 := rooms[j] as Room
			if b2.role in ["rest", "boss"] or a.links.has(j):
				continue
			if _graph_dist(rooms, i, j) < 3:
				continue
			pairs.append([i, j])
	_shuffle(pairs, rng)
	var loops := 0
	for p: Array in pairs:
		if loops >= n_loop:
			break
		_link(rooms, int(p[0]), int(p[1]))
		loops += 1
	if loops < int((g.get("loops", [1, 2]) as Array)[0]):
		return []
	return rooms


static func _add(rooms: Array, at: Dictionary, r: Room, c: Vector2i) -> void:
	r.cell = c
	at[c] = rooms.size()
	rooms.append(r)


static func _link(rooms: Array, a: int, b: int) -> void:
	(rooms[a] as Room).links.append(b)
	(rooms[b] as Room).links.append(a)


## 방 그래프에서 a → b 최소 연결 수(너비 우선).
static func _graph_dist(rooms: Array, a: int, b: int) -> int:
	var dist := {a: 0}
	var q: Array[int] = [a]
	while not q.is_empty():
		var x: int = q.pop_front()
		if x == b:
			return int(dist[x])
		for y: int in (rooms[x] as Room).links:
			if not dist.has(y):
				dist[y] = int(dist[x]) + 1
				q.append(y)
	return 999


static func _pick(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var t := rng.randf() * total
	for i in weights.size():
		t -= weights[i]
		if t <= 0.0:
			return i
	return weights.size() - 1


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


# ------------------------------------------------------------------ 4 모양·꾸밈·표식

static func _realize(raw: Dictionary, g: Dictionary, rooms: Array, rng: RandomNumberGenerator, attempt: int) -> Dictionary:
	var cell := float(g.get("cell", 30.0))
	var look := str(g.get("look", "crypt"))
	var jitter := float(g.get("jitter", 3.0))
	var names: Dictionary = g.get("names", {})
	var room_names: Array = (names.get("room", ["묘실"]) as Array).duplicate()
	var branch_names: Array = (names.get("branch", ["곁방"]) as Array).duplicate()
	_shuffle(room_names, rng)
	_shuffle(branch_names, rng)
	var rewards: Array = g.get("rewards", ["elite_chest", "rune_altar", "named"])
	var reward_names: Dictionary = g.get("reward_names", {})
	var rr: Array = g.get("room_r", [7.5, 10.5])
	var areas: Array = []
	var blocks: Array = []
	var landmarks: Array = []
	var markers: Array = []
	var zones: Array = []
	var zone_areas: Dictionary = {}   ## 방 번호 → [area id...]
	# 방 자리·크기·모양
	var prev_shape := ""
	for i in rooms.size():
		var r := rooms[i] as Room
		var j := Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))
		if r.role in ["entry", "rest", "boss"]:
			j = Vector2.ZERO
		r.center = Vector2(r.cell) * cell + j
		r.id = "r%d_%s" % [i, r.role]
		match r.role:
			"entry":
				r.shape = "rounded"
				r.r = 8.0
			"rest":
				r.shape = "circle"
				r.r = 7.0
			"boss":
				r.shape = "circle"
				r.r = float(g.get("boss_r", 16.5))
			"hall":
				r.shape = "ring" if rng.randf() < 0.5 else "octagon"
				r.r = float(g.get("hall_r", 13.0))
			"branch":
				r.shape = SHAPES_BRANCH[rng.randi_range(0, SHAPES_BRANCH.size() - 1)]
				var br: Array = g.get("branch_r", [7.0, 9.0])
				r.r = rng.randf_range(float(br[0]), float(br[1]))
			_:
				var pool: Array[String] = []
				for s: String in SHAPES_MAIN:
					if s != prev_shape:
						pool.append(s)
				r.shape = pool[rng.randi_range(0, pool.size() - 1)]
				r.r = rng.randf_range(float(rr[0]), float(rr[1]))
		if r.main_index >= 0:
			prev_shape = r.shape
	# 안 이은 방끼리 벽이 뚫려 붙지 않게: 너무 가까우면 둘 다 줄인다(통로 없는 지름길 방지)
	_shrink_to_fit(rooms, float(g.get("gap", 3.0)))
	for i in rooms.size():
		var r2 := rooms[i] as Room
		zone_areas[i] = []
		_room_areas(r2, look, areas, blocks, rng, zone_areas[i] as Array)
		_room_decor(r2, blocks, rng)
	# 통로: 이어진 두 방 가운데를 잇는 굽은 길(가운데 점을 옆으로 조금 밀어 곧은 자 모양을 피함)
	var cw: Array = g.get("corridor_w", [4.5, 6.0])
	var n_corr := 0
	for i in rooms.size():
		var a := rooms[i] as Room
		for k: int in a.links:
			if k < i:
				continue
			var b := rooms[k] as Room
			var mid := (a.center + b.center) * 0.5
			var side := (b.center - a.center).normalized().orthogonal()
			mid += side * rng.randf_range(-2.5, 2.5)
			var w := rng.randf_range(float(cw[0]), float(cw[1]))
			if a.role == "rest" or b.role == "rest":
				w = 5.0
			var cid := "c%d" % n_corr
			n_corr += 1
			areas.append({"shape": "path", "pts": [_v(a.center), _v(mid), _v(b.center)], "w": snappedf(w, 0.1), "look": look, "id": cid})
			# 통로는 더 깊은 쪽 방(주 경로 뒤쪽, 곁방)의 구역에 넣는다
			var deeper := k if (b.main_index > a.main_index or b.role == "branch") else i
			(zone_areas[deeper] as Array).append(cid)
	# 표식·랜드마크·구역
	var rest := _find(rooms, "rest")
	var boss := _find(rooms, "boss")
	var into_boss := (boss.center - rest.center).normalized()
	landmarks.append({"id": "rest_brazier", "look": "brazier", "at": _v(rest.center), "r": 1.2, "h": 1.6, "name": "쉼터 화로"})
	markers.append({"id": "rest", "type": "rest", "at": _v(rest.center - into_boss * 3.0), "name": "보스방 앞 쉼터"})
	markers.append({"id": "boss_gate", "type": "gate", "at": _v(boss.center - into_boss * (boss.r + 1.0)), "w": 5, "name": "보스방 문"})
	markers.append({"id": "boss", "type": "reward", "reward": "boss", "at": _v(boss.center), "name": "보스"})
	landmarks.append({"id": "boss_altar", "look": "altar", "at": _v(boss.center + into_boss * (boss.r - 4.0)), "r": 2.5, "h": 2.0, "name": "심연 제단"})
	var n_branch := 0
	var n_room := 0
	for i in rooms.size():
		var r := rooms[i] as Room
		var zname := ""
		match r.role:
			"entry":
				zname = str(names.get("entry", "입구"))
			"rest":
				zname = str(names.get("rest", "쉼터"))
			"boss":
				zname = str(names.get("boss", "보스방"))
			"hall":
				zname = str(names.get("hall", "대회랑"))
			"branch":
				var rw := str(rewards[n_branch % rewards.size()])
				zname = str(branch_names[n_branch % branch_names.size()])
				markers.append({"id": "b%d" % n_branch, "type": "reward", "reward": rw, "at": _v(r.center),
					"name": str(reward_names.get(rw, rw))})
				n_branch += 1
			_:
				zname = str(room_names[n_room % room_names.size()])
				n_room += 1
		zones.append({"id": "d%d" % i, "name": zname, "areas": zone_areas[i]})
	var props: Array = []
	_place_lamp(rooms, areas, markers, props)
	var entry := rooms[0] as Room
	var spawn := entry.center + Vector2(0, 4)
	# 내려온 계단(g1.3.14): 들판 입구 계단을 내려와 도착한 자리 — 첫 방 대각선(통로가 안 지나는 쪽)에 계단을 두고
	# 그 발치에서 시작한다. 화면 위(지도 -x -y)로 올라가는 쪽을 먼저, 안 되면 오른쪽 위·왼쪽 아래. 카메라 쪽은 두지 않음(가림)
	for d0: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		var d := d0.normalized()
		var clear := true
		for k: int in entry.links:
			if ((rooms[k] as Room).center - entry.center).normalized().dot(d) > 0.72:
				clear = false   # 이 쪽으로 통로가 나 있다(약 44° 안)
		var c := entry.center + d * entry.r * 0.55
		if not clear or not _in_room(areas, entry.id, c + d * 2.4) or not _in_room(areas, entry.id, c - d * 3.4):
			continue
		landmarks.append({"id": "arrival_stair", "look": "crypt_stair", "at": _v(c), "r": 2.1, "h": 4.0,
			"yaw": snappedf(rad_to_deg(atan2(-d.x, -d.y)), 0.1)})
		spawn = c - d * 3.3
		break
	return {
		"_note": "DungeonGen이 조리법(generate)과 시드로 만든 지도",
		"id": str(raw.get("id", "")), "name": str(raw.get("name", "")), "kind": "dungeon",
		"spawn": _v(spawn),
		"areas": areas, "blocks": blocks, "landmarks": landmarks, "markers": markers, "zones": zones, "props": props,
		"_gen": {"attempt": attempt, "rooms": rooms.size(), "loops": _count_loops(rooms), "branches": n_branch,
			"dead_empty": _dead_empty(rooms), "graph": _graph(rooms)},
	}


## 모양별로 가운데에서 가장자리까지 거리(반지름 배수): [축 방향, 대각선 방향].
const EXTENT := {
	"circle": [1.0, 1.0], "rounded": [1.05, 1.27], "octagon": [1.0, 1.08], "cross": [1.0, 1.06],
	"ell": [1.0, 1.38], "ring": [1.0, 1.0], "cave": [1.21, 1.21],
}


static func _extent(r: Room, dir: Vector2) -> float:
	var f: Array = EXTENT.get(r.shape, [1.0, 1.0])
	var t := absf(sin(2.0 * dir.angle()))
	return r.r * lerpf(float(f[0]), float(f[1]), t)


static func _shrink_to_fit(rooms: Array, gap: float) -> void:
	for _pass in 4:
		var changed := false
		for i in rooms.size():
			for j in range(i + 1, rooms.size()):
				var a := rooms[i] as Room
				var b := rooms[j] as Room
				if a.links.has(j):
					continue
				var d := b.center - a.center
				var room := d.length() - gap
				var need := _extent(a, d) + _extent(b, -d)
				if need > room:
					var k := maxf(room / need, 0.5)
					# 보스방·쉼터는 크기를 지키고 다른 쪽을 더 줄인다
					if a.role in ["boss", "rest"]:
						b.r *= maxf((room - _extent(a, d)) / _extent(b, -d), 0.5)
					elif b.role in ["boss", "rest"]:
						a.r *= maxf((room - _extent(b, -d)) / _extent(a, d), 0.5)
					else:
						a.r *= k
						b.r *= k
					changed = true
		if not changed:
			return


static func _find(rooms: Array, role: String) -> Room:
	for r: Room in rooms:
		if r.role == role:
			return r
	return rooms[0]


## 고리 수 = 연결 수 - 방 수 + 1(그래프가 하나로 이어져 있을 때).
static func _count_loops(rooms: Array) -> int:
	var edges := 0
	for r: Room in rooms:
		edges += r.links.size()
	return edges / 2 - rooms.size() + 1


## 보상 없는 막다른 방 수(입구·보스방·곁방 제외하고 연결이 하나뿐인 방). 0이어야 한다.
static func _dead_empty(rooms: Array) -> int:
	var n := 0
	for r: Room in rooms:
		if r.links.size() <= 1 and not r.role in ["entry", "boss", "branch"]:
			n += 1
	return n


## 검사용 방 그래프: [{id, role, at, r, links}]
static func _graph(rooms: Array) -> Array:
	var out: Array = []
	for r: Room in rooms:
		out.append({"id": r.id, "role": r.role, "shape": r.shape, "at": _v(r.center), "r": snappedf(r.r, 0.01), "links": r.links.duplicate()})
	return out


static func _v(p: Vector2) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]


## 방 모양 → 걷는 곳(areas). 원·다각형·둥근 사각형. 막힌 덩어리(고리 방 가운데)는 blocks로.
static func _room_areas(r: Room, look: String, areas: Array, blocks: Array, rng: RandomNumberGenerator, ids: Array) -> void:
	var c := r.center
	var R := r.r
	var parts: Array = []
	match r.shape:
		"circle":
			parts.append({"shape": "circle", "c": _v(c), "r": snappedf(R, 0.01)})
		"rounded":
			var ax := R * rng.randf_range(0.95, 1.05)
			var ay := R * rng.randf_range(0.8, 1.0)
			parts.append(_poly(_rounded_rect(c, ax, ay, minf(ax, ay) * 0.45)))
		"octagon":
			parts.append(_poly(_octagon(c, R)))
		"cross":
			parts.append(_poly(_rounded_rect(c, R, R * 0.5, R * 0.3)))
			parts.append(_poly(_rounded_rect(c, R * 0.5, R, R * 0.3)))
		"ell":
			# ㄱ자: 두 막대가 가운데에서 겹친다(통로가 가운데로 들어오므로 가운데는 늘 걷는 곳)
			var sx := -1.0 if rng.randf() < 0.5 else 1.0
			var sy := -1.0 if rng.randf() < 0.5 else 1.0
			parts.append(_poly(_rounded_rect(c + Vector2(0, sy * R * 0.35), R, R * 0.6, R * 0.35)))
			parts.append(_poly(_rounded_rect(c + Vector2(sx * R * 0.35, 0), R * 0.6, R, R * 0.35)))
		"ring":
			parts.append({"shape": "circle", "c": _v(c), "r": snappedf(R, 0.01)})
			blocks.append({"shape": "circle", "c": _v(c), "r": snappedf(R * 0.3, 0.01), "look": "pillar", "h": 6})
		"cave":
			parts.append(_poly(_blob(c, R, rng)))
	for k in parts.size():
		var p: Dictionary = parts[k]
		p["look"] = look
		p["id"] = "%s_%d" % [r.id, k]
		areas.append(p)
		ids.append(p["id"])


static func _poly(pts: PackedVector2Array) -> Dictionary:
	var out: Array = []
	for p in pts:
		out.append(_v(p))
	return {"shape": "poly", "pts": out}


static func _rounded_rect(c: Vector2, hx: float, hy: float, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	rad = minf(rad, minf(hx, hy) * 0.95)
	var corners := [Vector2(hx - rad, -hy + rad), Vector2(hx - rad, hy - rad), Vector2(-hx + rad, hy - rad), Vector2(-hx + rad, -hy + rad)]
	var start_ang := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for k in 4:
		for s in 6:
			var a := float(start_ang[k]) + (PI * 0.5) * float(s) / 5.0
			pts.append(c + (corners[k] as Vector2) + Vector2(cos(a), sin(a)) * rad)
	return pts


static func _octagon(c: Vector2, R: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rr := R / cos(PI / 8.0)
	for k in 8:
		var a := PI / 8.0 + float(k) * PI / 4.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


## 울퉁불퉁한 동굴 방: 반지름에 부드러운 물결 두 개를 겹친다.
static func _blob(c: Vector2, R: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	for k in 22:
		var a := float(k) / 22.0 * TAU
		var f := 1.0 + 0.13 * sin(3.0 * a + p1) + 0.08 * sin(5.0 * a + p2)
		pts.append(c + Vector2(cos(a), sin(a)) * R * f)
	return pts


## 꾸밈(막힌 것): 통로는 방 가운데로 축을 따라 들어오므로 대각선 자리에만 둔다.
static func _room_decor(r: Room, blocks: Array, rng: RandomNumberGenerator) -> void:
	var c := r.center
	var R := r.r
	var diag: Array[Vector2] = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]
	match r.role:
		"hall":
			for d in diag:
				blocks.append({"shape": "circle", "c": _v(c + d * R * 0.5), "r": 1.1, "look": "pillar", "h": 6})
			if r.shape == "octagon":
				for d2: Vector2 in diag:
					blocks.append({"shape": "circle", "c": _v(c + d2 * R * 0.27), "r": 0.9, "look": "pillar", "h": 5})
		"boss":
			for d in diag:
				blocks.append({"shape": "circle", "c": _v(c + d * R * 0.55), "r": 1.2, "look": "pillar", "h": 6})
		"room":
			if r.shape in ["cross", "ell"]:
				return
			match rng.randi_range(0, 2):
				0:   # 기둥 네 개
					for d in diag:
						blocks.append({"shape": "circle", "c": _v(c + d * R * 0.45), "r": 0.9, "look": "pillar", "h": 5})
				1:   # 관 두 쌍
					for d in diag:
						var p := c + d * R * 0.45
						blocks.append({"shape": "rect", "min": _v(p - Vector2(1.5, 0.9)), "max": _v(p + Vector2(1.5, 0.9)), "look": "coffin", "h": 1.0})
				_:   # 뼈 무더기
					for d in diag:
						if rng.randf() < 0.7:
							blocks.append({"shape": "circle", "c": _v(c + d * R * rng.randf_range(0.4, 0.55)), "r": rng.randf_range(1.0, 1.6), "look": "bones", "h": 1.2})
		"branch":
			if rng.randf() < 0.6:
				var d3 := diag[rng.randi_range(0, 3)]
				blocks.append({"shape": "circle", "c": _v(c + d3 * R * 0.45), "r": 1.0, "look": "bones", "h": 1.0})

## 점 p가 방 rid의 걷는 모양(다각형·원) 안인가 — 계단처럼 큰 것을 벽 밖으로 삐져나가지 않게 놓을 때.
## 2구역 끝 꺼진 등불(g1.3.30, 핵심 루프 10-2 · 대조표 D-3): 주 경로 가운데쯤 방(입구·쉼터·보스방 아님)의
## 가장자리, 통로가 나지 않은 쪽에 둔다. 밝히면 귀환 지점이 되고, 다음에 이 던전에 들어오면 여기서 시작(지름길).
static func _place_lamp(rooms: Array, areas: Array, markers: Array, props: Array) -> void:
	var last := 0
	for r: Room in rooms:
		last = maxi(last, r.main_index)
	var want := int(float(last) * 0.5)
	var best: Room = null
	for r: Room in rooms:
		if r.role in ["room", "hall"] and r.main_index > 0:
			if best == null or absi(r.main_index - want) < absi(best.main_index - want):
				best = r
	if best == null:
		return
	var pick := Vector2.INF
	var pick_score := 9.0
	for d: Vector2 in [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]:
		var score := -1.0
		for k: int in best.links:
			score = maxf(score, ((rooms[k] as Room).center - best.center).normalized().dot(d))
		var p := best.center + d * best.r * 0.55
		if not _in_room(areas, best.id, p) or not _in_room(areas, best.id, p + d * 1.5):
			continue
		if score < pick_score - 0.05:
			pick_score = score
			pick = p
	if pick == Vector2.INF:
		return
	markers.append({"id": "lamp_mid", "type": "lamp", "at": _v(pick), "r": 2.8, "name": "묘역 중턱"})
	props.append({"m": "rune_lamp", "id": "lamp_mid", "at": _v(pick), "yaw": 45, "r": 0.45, "h": 2.6, "lit": false})


static func _in_room(areas: Array, rid: String, p: Vector2) -> bool:
	for a: Dictionary in areas:
		if not str(a.get("id", "")).begins_with(rid + "_"):
			continue
		match str(a.get("shape", "")):
			"poly":
				var pts := PackedVector2Array()
				for q: Array in a["pts"]:
					pts.append(Vector2(float(q[0]), float(q[1])))
				if Geometry2D.is_point_in_polygon(p, pts):
					return true
			"circle":
				var cc: Array = a["c"]
				if p.distance_to(Vector2(float(cc[0]), float(cc[1]))) <= float(a["r"]):
					return true
	return false
