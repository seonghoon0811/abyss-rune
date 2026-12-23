class_name DungeonGen
extends RefCounted
## 던전 지도 만들기(프로젝트 문서 claude/지도-기준서.md 3-2). 조리법 + 시드 → 지도 사전(data/maps JSON과 같은 모양).
##
## 1) 큰 격자(한 칸 cell m)에서 주 경로를 북쪽으로 걸어 나가며 방 자리를 잡는다(남쪽으로는 돌아가지 않음).
## 2) 곁방을 붙인다 — 막다른 곳은 반드시 보상(정예·제단·네임드).
## 3) 격자에서 이웃한 방끼리 이어 고리를 만든다(되돌아가기 줄이기).
## 4) 방마다 모양(7종, 같은 모양 연달아 금지)·꾸밈·표식·구역 이름을 붙인다.
## 카메라가 45° 돌아 있어 격자에 맞춰 지은 방·통로가 화면에서는 마름모·사선으로 보인다.
## g1.3.42(성훈 님 12-16 「너무 마름모 형태 — 대각선으로 길이 있거나」): 격자 대각선 걸음(화면에서는 곧게 위·옆으로 뻗는
## 긴 회랑)·꺾인 통로(옆으로 비껴 가는 ㄹ자)·45° 돌린 방(화면에서 반듯한 네모·십자)을 섞는다.
## 대각선 통로 둘이 같은 2×2 칸에서 엇갈리지 않게 막고, 통로가 남의 방·통로에 닿으면 방을 줄이거나 곧은 통로로 되돌린다.
## 같은 시드 = 같은 지도. 조건(고리 수 등)을 못 채우면 시드를 바꿔 다시 짓는다(최대 TRIES번).

const TRIES := 64
const SHAPES_MAIN: Array[String] = ["rounded", "circle", "octagon", "cross", "ell", "cave"]
const SHAPES_BRANCH: Array[String] = ["circle", "cave", "rounded", "octagon"]
const STEP_N := Vector2i(0, -1)
const DIAG_N: Array[Vector2i] = [Vector2i(1, -1), Vector2i(-1, -1)]
const DIRS4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]
const DIRS8: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1),
	Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)]


class Room:
	var cell := Vector2i.ZERO
	var center := Vector2.ZERO
	var role := "room"        ## entry | room | hall | rest | boss | branch
	var shape := "circle"
	var rot := 0.0            ## 방 모양을 돌린 각(라디안) — 45°면 화면에서 반듯한 네모
	var r := 8.0
	var links: Array[int] = []
	var main_index := -1      ## 주 경로 순서(곁방은 -1)
	var parent := -1          ## 곁방이 붙은 방
	var id := ""
	## g1.3.113 뼈대 짜개(6단계 월드 설계안 v2 6-3): 짜개가 자리·모양·크기·돌림·통로 모양을 직접 정할 때
	var pos := Vector2.INF    ## 격자 칸 대신 이 자리(m)
	var fshape := ""          ## 역할 기본 모양 대신
	var fr := 0.0             ## 역할 기본 크기 대신
	var frot := INF           ## 무작위 돌림 대신
	var styles := {}          ## 이웃 방 번호 → {s: line|tunnel|arc|bridge, c: 호 가운데}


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


## 성공하면 방 목록, 조건을 못 채우면 빈 배열. 조리법 layout으로 뼈대 짜개를 고른다(g1.3.113, 6단계 월드 설계안 v2 6-3 —
## 성훈 님 12-21 「지하·작은 균열 맵 = 일직선 길 + 원·네모 방 반복, 미니맵 구성이 다 똑같다」):
## grid = 예전 격자(기본) · catacomb = 바둑판 납골 회랑(묘소) · pillar = 큰 광맥 바위 둘레를 도는 고리 + 막장 갱도(광산) ·
## spine = 공정 순서대로 꿴 작업장 줄기 + 위 감독 회랑(공방) · figure8 = 8자로 엮인 두 고리(속삭이는 균열) ·
## islands = 허공 위 섬을 좁은 다리로 이음(결정 균열).
static func _layout(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	match str(g.get("layout", "grid")):
		"catacomb":
			return _layout_catacomb(g, rng)
		"pillar":
			return _layout_pillar(g, rng)
		"spine":
			return _layout_spine(g, rng)
		"figure8":
			return _layout_figure8(g, rng)
		"islands":
			return _layout_islands(g, rng)
	return _layout_grid(g, rng)


static func _layout_grid(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var rooms: Array = []
	var at: Dictionary = {}   ## Vector2i → 방 번호
	var diag: Dictionary = {}  ## 대각선 통로가 지나는 2×2 칸(왼쪽 위 칸) → true. 한 칸에 하나만(엇갈림 금지)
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
		for d: Vector2i in [STEP_N, Vector2i(1, 0), Vector2i(-1, 0), DIAG_N[0], DIAG_N[1]]:
			if at.has(cur + d):
				continue
			if d.x != 0 and d.y != 0 and diag.has(_diag_key(cur, d)):
				continue
			options.append(d)
			# 북쪽이 기본, 옆걸음은 같은 쪽으로 두 번까지만 자연스럽게. 대각선(화면에서 곧은 긴 회랑)은 가끔
			if d.x != 0 and d.y != 0:
				weights.append(0.5 if last_dir.x != 0 and last_dir.y != 0 else 1.3)
			else:
				weights.append(3.0 if d == STEP_N else (0.8 if d == last_dir else 1.5))
		if options.is_empty():
			return []
		var d2 := options[_pick(weights, rng)]
		if d2.x != 0 and d2.y != 0:
			diag[_diag_key(cur, d2)] = true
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
		for d: Vector2i in DIRS8:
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
		var pc := (rooms[int(s[0])] as Room).cell
		var dd := c3 - pc
		if dd.x != 0 and dd.y != 0:
			if diag.has(_diag_key(pc, dd)):
				continue
			diag[_diag_key(pc, dd)] = true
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
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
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
		var ca := (rooms[int(p[0])] as Room).cell
		var dl := (rooms[int(p[1])] as Room).cell - ca
		if dl.x != 0 and dl.y != 0:
			if diag.has(_diag_key(ca, dl)):
				continue
			diag[_diag_key(ca, dl)] = true
		_link(rooms, int(p[0]), int(p[1]))
		loops += 1
	if loops < int((g.get("loops", [1, 2]) as Array)[0]):
		return []
	return rooms


# ------------------------------------------------------------------ 1~3 배치(뼈대 짜개, g1.3.113)
## 화면 가로(오른쪽)·세로(위) 방향의 지도 벡터 — 카메라가 남동에서 북서를 본다(45°).
const SCR_R := Vector2(0.70710678, -0.70710678)
const SCR_U := Vector2(-0.70710678, -0.70710678)


static func _mk(rooms: Array, role: String, pos: Vector2, main_i: int, shape: String = "", r: float = 0.0, rot: float = INF) -> int:
	var x := Room.new()
	x.role = role
	x.pos = pos
	x.main_index = main_i
	x.fshape = shape
	x.fr = r
	x.frot = rot
	x.cell = Vector2i(roundi(pos.x / 8.0), roundi(pos.y / 8.0))
	rooms.append(x)
	return rooms.size() - 1


static func _join(rooms: Array, a: int, b: int, style: String = "line", c := Vector2.ZERO) -> void:
	_link(rooms, a, b)
	(rooms[a] as Room).styles[b] = {"s": style, "c": c}


## 묘소 — 바둑판 납골 회랑: 화면에 반듯한 격자(지도에서 45° 돌린 격자) 위를 위로 굽이쳐 올라가고, 이웃 칸끼리 고리를 많이(2~4).
## 방은 좁고 긴 벽감 회랑(long)과 작은 묘실, 통로는 좁고 곧다(3~4m). 미니맵 = 바둑판.
static func _layout_catacomb(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var S := float(g.get("cell", 22.0))
	var cols := 4
	var at := {}
	var rooms: Array = []
	var pos := func(c: Vector2i) -> Vector2: return SCR_R * (float(c.x) - 1.5) * S + SCR_U * float(-c.y) * S
	var n_main := _range_i(g, "main_rooms", 7, 8, rng)
	var cur := Vector2i(rng.randi_range(1, 2), 0)
	var e := _mk(rooms, "entry", pos.call(cur), 0)
	at[cur] = e
	var last_side := 0
	for i in range(1, n_main):
		var opts: Array[Vector2i] = []
		var ws: Array[float] = []
		for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n := cur + d
			if at.has(n) or n.x < 0 or n.x >= cols:
				continue
			opts.append(d)
			ws.append(2.0 if d.y != 0 else (0.6 if d.x == last_side else 1.6))
		if opts.is_empty():
			return []
		var d2 := opts[_pick(ws, rng)]
		last_side = d2.x
		cur += d2
		var horiz := d2.x != 0
		at[cur] = _mk(rooms, "room", pos.call(cur), i, "long", rng.randf_range(6.5, 8.0), -PI * 0.25 if horiz else PI * 0.25)
		_join(rooms, rooms.size() - 2, rooms.size() - 1)
	var rest_c := cur + Vector2i(0, -1)
	var boss_c := rest_c + Vector2i(0, -1)
	for c: Vector2i in [rest_c, boss_c]:
		if at.has(c):
			return []
	at[rest_c] = _mk(rooms, "rest", pos.call(rest_c), n_main)
	_join(rooms, rooms.size() - 2, rooms.size() - 1)
	at[boss_c] = _mk(rooms, "boss", pos.call(boss_c) + SCR_U * 6.0, n_main + 1)
	_join(rooms, rooms.size() - 2, rooms.size() - 1)
	var hall_i := rng.randi_range(2, maxi(2, n_main - 2))
	var h := rooms[hall_i] as Room
	h.role = "hall"
	h.fshape = "rounded"
	h.fr = 9.5
	h.frot = PI * 0.25
	# 곁방(작은 묘실): 격자 안 빈 이웃 칸
	var blocked := {rest_c: true, boss_c: true, rest_c + Vector2i(1, 0): true, rest_c + Vector2i(-1, 0): true,
		boss_c + Vector2i(1, 0): true, boss_c + Vector2i(-1, 0): true}
	var spots: Array = []
	for i in range(1, n_main):
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c2 := (rooms[i] as Room).cell
			for k: Variant in at.keys():
				if int(at[k]) == i:
					c2 = k as Vector2i
			var n2 := c2 + d
			if not at.has(n2) and not blocked.has(n2) and n2.x >= 0 and n2.x < cols and n2.y <= 0:
				spots.append([i, n2])
	_shuffle(spots, rng)
	var n_branch := _range_i(g, "branches", 2, 3, rng)
	var placed := 0
	for s: Array in spots:
		if placed >= n_branch:
			break
		var c3: Vector2i = s[1]
		if at.has(c3):
			continue
		at[c3] = _mk(rooms, "branch", pos.call(c3), -1, "rounded", rng.randf_range(5.0, 6.0), PI * 0.25)
		(rooms[rooms.size() - 1] as Room).parent = int(s[0])
		_join(rooms, int(s[0]), rooms.size() - 1)
		placed += 1
	if placed < 2:
		return []
	# 고리: 격자 이웃끼리(쉼터·보스방·곁방 빼고) — 바둑판처럼 여러 개
	var pairs: Array = []
	for k: Variant in at.keys():
		var a := int(at[k])
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, -1)]:
			var nb := (k as Vector2i) + d
			if not at.has(nb):
				continue
			var b := int(at[nb])
			var ra := rooms[a] as Room
			var rb := rooms[b] as Room
			if ra.role in ["rest", "boss", "branch"] or rb.role in ["rest", "boss", "branch"] or ra.links.has(b):
				continue
			if _graph_dist(rooms, a, b) >= 3:
				pairs.append([a, b])
	_shuffle(pairs, rng)
	var want := _range_i(g, "loops", 2, 4, rng)
	var loops := 0
	for p: Array in pairs:
		if loops >= want:
			break
		_join(rooms, int(p[0]), int(p[1]))
		loops += 1
	if loops < 1:
		return []
	return rooms


## 광산 — 큰 광맥 바위 둘레를 도는 고리 갱도 + 바깥으로 뻗는 막장 갱도: 가운데는 못 가는 바위(미니맵에 큰 구멍),
## 둘레 방 6을 호(arc) 갱도로 잇고, 입구는 남쪽에서 굽은 갱도로 들어와 북쪽 방에서 승강장·채굴장으로 올라간다.
static func _layout_pillar(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var C := Vector2.ZERO
	var RR := float(g.get("ring_r", 34.0))
	var rooms: Array = []
	var west := rng.randf() < 0.5
	var sgn := -1.0 if west else 1.0
	# 고리 위 여섯 자리(아래 = 남 90°에서 시작, 가는 쪽으로 60°씩)
	var ang: Array[float] = []
	for k in 6:
		ang.append(deg_to_rad(90.0 + sgn * 60.0 * float(k)) + rng.randf_range(-0.12, 0.12))
	var e := _mk(rooms, "entry", C + Vector2(rng.randf_range(-6.0, 6.0), RR + 34.0), 0)
	var ring: Array[int] = []
	for k in 6:
		var main := k <= 3
		ring.append(_mk(rooms, "room", C + Vector2.from_angle(ang[k]) * RR, k + 1 if main else -1, "cave" if k % 2 == 0 else "rounded",
			rng.randf_range(8.0, 9.5)))
	_join(rooms, e, ring[0], "tunnel")
	for k in 6:
		_join(rooms, ring[k], ring[(k + 1) % 6], "arc", C)
	(rooms[ring[2]] as Room).role = "hall"
	(rooms[ring[2]] as Room).fr = 11.0
	var top := ring[3]
	var rest := _mk(rooms, "rest", (rooms[top] as Room).pos + Vector2(0, -32), 5)
	_join(rooms, top, rest, "tunnel")
	var boss := _mk(rooms, "boss", (rooms[rest] as Room).pos + Vector2(rng.randf_range(-6.0, 6.0), -34), 6)
	_join(rooms, rest, boss)
	# 막장 갱도: 고리 방에서 바깥으로 뻗은 막다른 굴(보상). 입구·북쪽 방은 빼고
	var cand: Array[int] = [1, 2, 4, 5]
	_shuffle(cand, rng)
	var n_branch := _range_i(g, "branches", 2, 3, rng)
	var placed := 0
	for k in cand:
		if placed >= n_branch:
			break
		var out := Vector2.from_angle(ang[k] + rng.randf_range(-0.2, 0.2))
		var p := C + out * (RR + rng.randf_range(30.0, 36.0))
		if p.y < (rooms[rest] as Room).pos.y + 14.0:
			continue
		var b := _mk(rooms, "branch", p, -1, "cave", rng.randf_range(6.5, 8.0))
		(rooms[b] as Room).parent = ring[k]
		_join(rooms, ring[k], b, "tunnel")
		placed += 1
	if placed < 2:
		return []
	return rooms


## 공방 — 공정 줄기: 화면 가로로 작업장을 공정 순서대로 꿴다(원석 창고 → 분쇄실 → 정제로 → 각인실 → 조립장 → 시험장=보스).
## 줄기 위(화면 위)로 감독 회랑 둘이 작업장 1·3을 이어 고리, 줄기 아래로 곁방(설계실·결정 저장고·공방장의 방).
static func _layout_spine(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var S := float(g.get("cell", 27.0))
	var n_proc := _range_i(g, "main_rooms", 4, 5, rng)
	var rooms: Array = []
	var base := Vector2.ZERO
	_mk(rooms, "entry", base, 0)
	var proc: Array[int] = []
	for i in n_proc:
		var p := base + SCR_R * S * float(i + 1) + SCR_U * rng.randf_range(-2.0, 2.0)
		proc.append(_mk(rooms, "room", p, i + 1, "rounded", rng.randf_range(10.0, 11.5), PI * 0.25))
		_join(rooms, rooms.size() - 2, rooms.size() - 1)
	(rooms[proc[mini(3, n_proc - 1)]] as Room).role = "hall"   # 각인실 = 가장 큰 방
	(rooms[proc[mini(3, n_proc - 1)]] as Room).fr = 13.0
	var last := (rooms[proc[n_proc - 1]] as Room).pos
	var rest := _mk(rooms, "rest", last + SCR_R * (S * 0.95), n_proc + 1)
	_join(rooms, proc[n_proc - 1], rest)
	var boss := _mk(rooms, "boss", last + SCR_R * (S * 0.95 + 34.0), n_proc + 2)
	_join(rooms, rest, boss)
	# 감독 회랑(위): 작업장 0·2 위에 긴 회랑 둘, 서로 이어 고리
	var up := float(g.get("gallery_up", 22.0))
	var g1 := _mk(rooms, "gallery", (rooms[proc[0]] as Room).pos + SCR_U * up, -1, "long", 8.0, -PI * 0.25)
	var g2 := _mk(rooms, "gallery", (rooms[proc[2]] as Room).pos + SCR_U * up, -1, "long", 8.0, -PI * 0.25)
	_join(rooms, proc[0], g1)
	_join(rooms, g1, g2)
	_join(rooms, g2, proc[2])
	# 곁방(아래)
	var cand: Array[int] = []
	for i in n_proc:
		if i != 0:
			cand.append(i)
	_shuffle(cand, rng)
	var n_branch := _range_i(g, "branches", 2, 3, rng)
	for k in mini(n_branch, cand.size()):
		var pi := proc[cand[k]]
		var b := _mk(rooms, "branch", (rooms[pi] as Room).pos - SCR_U * rng.randf_range(22.0, 25.0), -1, "rounded",
			rng.randf_range(6.0, 7.0), PI * 0.25)
		(rooms[b] as Room).parent = pi
		_join(rooms, pi, b)
	return rooms


## 속삭이는 균열 — 8자: 아래 고리와 위 고리가 가운데 방 하나에서 엮인다. 길은 고리를 따라 굽은 호, 쉼터·심장은 위 고리 너머.
static func _layout_figure8(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var RR := float(g.get("ring_r", 27.0))
	var CA := Vector2(0, RR)
	var CB := Vector2(0, -RR)
	var rooms: Array = []
	var e := _mk(rooms, "entry", Vector2(rng.randf_range(-5.0, 5.0), RR * 2.0 + 30.0), 0)
	var west := rng.randf() < 0.5
	var s1 := -1.0 if west else 1.0
	var aS := _mk(rooms, "room", CA + Vector2(0, RR), 1, "cave", rng.randf_range(8.0, 9.5))
	var aM := _mk(rooms, "room", CA + Vector2(s1 * RR, 0), 2, "cave", rng.randf_range(8.0, 9.5))
	var aO := _mk(rooms, "room", CA + Vector2(-s1 * RR, 0), -1, "cave", rng.randf_range(7.5, 9.0))
	var x := _mk(rooms, "hall", Vector2.ZERO, 3, "cave", 11.0)
	var bM := _mk(rooms, "room", CB + Vector2(-s1 * RR, 0), 4, "cave", rng.randf_range(8.0, 9.5))
	var bO := _mk(rooms, "room", CB + Vector2(s1 * RR, 0), -1, "cave", rng.randf_range(7.5, 9.0))
	var bN := _mk(rooms, "room", CB + Vector2(0, -RR), 5, "cave", rng.randf_range(8.0, 9.5))
	_join(rooms, e, aS, "tunnel")
	_join(rooms, aS, aM, "arc", CA)
	_join(rooms, aM, x, "arc", CA)
	_join(rooms, aS, aO, "arc", CA)
	_join(rooms, aO, x, "arc", CA)
	_join(rooms, x, bM, "arc", CB)
	_join(rooms, bM, bN, "arc", CB)
	_join(rooms, x, bO, "arc", CB)
	_join(rooms, bO, bN, "arc", CB)
	var rest := _mk(rooms, "rest", CB + Vector2(rng.randf_range(-4.0, 4.0), -RR - 30.0), 6)
	_join(rooms, bN, rest, "tunnel")
	var boss := _mk(rooms, "boss", (rooms[rest] as Room).pos + Vector2(0, -34), 7)
	_join(rooms, rest, boss)
	# 곁방: 두 고리의 바깥쪽 방(aO·bO)에서 고리 바깥으로
	var n_branch := _range_i(g, "branches", 2, 3, rng)
	var outs: Array = [[aO, CA], [bO, CB], [aM, CA]]
	for k in mini(n_branch, outs.size()):
		var ri: int = outs[k][0]
		var cc: Vector2 = outs[k][1]
		var o := ((rooms[ri] as Room).pos - cc).normalized()
		var b := _mk(rooms, "branch", (rooms[ri] as Room).pos + o.rotated(rng.randf_range(-0.3, 0.3)) * 30.0, -1, "cave",
			rng.randf_range(6.5, 7.5))
		(rooms[b] as Room).parent = ri
		_join(rooms, ri, b, "tunnel")
	return rooms


## 결정 균열 — 허공 위 섬: 섬(동굴 덩이)을 흩뿌리고 좁은 결정 다리로 잇는다(가장 짧은 나무 + 서로 엇갈리지 않는 다리 1~2개 더).
## 미니맵 = 점과 가는 선. 주 경로 = 입구에서 쉼터까지 가장 짧은 다리 길.
static func _layout_islands(g: Dictionary, rng: RandomNumberGenerator) -> Array:
	var n := _range_i(g, "islands", 10, 12, rng)
	var pts: Array[Vector2] = [Vector2(0, 62)]
	var tries := 0
	while pts.size() < n + 1 and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(-48.0, 48.0), rng.randf_range(-100.0, 34.0))
		var ok := true
		for q in pts:
			if q.distance_to(p) < 27.0:
				ok = false
				break
		if ok:
			pts.append(p)
	if pts.size() < n + 1:
		return []
	# 쉼터는 가장 북쪽 섬 위로
	var top := 1
	for i in range(1, pts.size()):
		if pts[i].y < pts[top].y:
			top = i
	pts.append(pts[top] + Vector2(rng.randf_range(-6.0, 6.0), -30.0))   # 쉼터
	var rest_i := pts.size() - 1
	# 다리 후보(42m 안) → 크루스칼 최소 나무
	var edges: Array = []
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			var d := pts[i].distance_to(pts[j])
			if d < 44.0 and not ((i == rest_i) != (j == rest_i) and i != top and j != top):
				edges.append([d, i, j])
	edges.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var comp: Array[int] = []
	for i in pts.size():
		comp.append(i)
	var find := func(x: int) -> int:
		while comp[x] != x:
			x = comp[x]
		return x
	var chosen: Array = []
	var extra: Array = []
	for ed: Array in edges:
		var ra: int = find.call(int(ed[1]))
		var rb: int = find.call(int(ed[2]))
		if ra != rb:
			comp[ra] = rb
			chosen.append(ed)
		else:
			extra.append(ed)
	var root: int = find.call(0)
	for i in pts.size():
		if find.call(i) != root:
			return []
	# 고리: 남은 다리 중 짧고, 다른 다리와 엇갈리지 않는 것 1~2
	var want := _range_i(g, "loops", 1, 2, rng)
	var loops := 0
	for ed: Array in extra:
		if loops >= want:
			break
		if int(ed[1]) == rest_i or int(ed[2]) == rest_i:
			continue
		var cross := false
		for c2: Array in chosen:
			if int(c2[1]) in [int(ed[1]), int(ed[2])] or int(c2[2]) in [int(ed[1]), int(ed[2])]:
				continue
			if Geometry2D.segment_intersects_segment(pts[int(ed[1])], pts[int(ed[2])], pts[int(c2[1])], pts[int(c2[2])]) != null:
				cross = true
				break
		if not cross:
			chosen.append(ed)
			loops += 1
	if loops < 1:
		return []
	# 방 만들기: 주 경로 = 0 → rest 가장 짧은 길
	var adj: Array = []
	for i in pts.size():
		adj.append([])
	for ed: Array in chosen:
		(adj[int(ed[1])] as Array).append(int(ed[2]))
		(adj[int(ed[2])] as Array).append(int(ed[1]))
	var prev := {0: -1}
	var q: Array[int] = [0]
	while not q.is_empty():
		var x: int = q.pop_front()
		for y: int in adj[x]:
			if not prev.has(y):
				prev[y] = x
				q.append(y)
	var path: Array[int] = []
	var cur := rest_i
	while cur != -1:
		path.push_front(cur)
		cur = int(prev[cur])
	var main_of := {}
	for k in path.size():
		main_of[path[k]] = k
	var rooms: Array = []
	for i in pts.size():
		var role := "room"
		if i == 0:
			role = "entry"
		elif i == rest_i:
			role = "rest"
		elif not main_of.has(i) and (adj[i] as Array).size() == 1:
			role = "branch"
		_mk(rooms, role, pts[i], int(main_of.get(i, -1)), "" if role in ["entry", "rest"] else "cave",
			0.0 if role in ["entry", "rest"] else (rng.randf_range(6.0, 7.0) if role == "branch" else rng.randf_range(7.5, 9.5)))
		if role == "branch":
			(rooms[i] as Room).parent = int((adj[i] as Array)[0])
	for ed: Array in chosen:
		_join(rooms, int(ed[1]), int(ed[2]), "bridge")
	var nb := 0
	for r: Room in rooms:
		if r.role == "branch":
			nb += 1
	if nb < 2 or path.size() < 5:
		return []
	var hall := path[path.size() / 2]
	(rooms[hall] as Room).role = "hall"
	(rooms[hall] as Room).fr = 11.0
	var boss := _mk(rooms, "boss", pts[rest_i] + Vector2(0, -34), path.size())
	_join(rooms, rest_i, boss)
	return rooms


## 대각선 걸음 c → c+d가 지나는 2×2 칸의 이름(왼쪽 위 칸).
static func _diag_key(c: Vector2i, d: Vector2i) -> Vector2i:
	return Vector2i(mini(c.x, c.x + d.x), mini(c.y, c.y + d.y))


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
	var gallery_names: Array = (names.get("gallery", ["감독 회랑"]) as Array).duplicate()
	if not bool(names.get("ordered", false)):   # spine: 공정 순서대로(원석 창고 → … → 조립장)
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
		r.center = Vector2(r.cell) * cell + j if r.pos == Vector2.INF else r.pos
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
		if r.fshape != "":
			r.shape = r.fshape
		if r.fr > 0.0:
			r.r = r.fr
		# 반쯤은 45° 돌려 화면에서 반듯하게(네모·십자·ㄱ자), 팔각은 22.5°(화면에서 평평한 변이 위·옆)
		if r.frot != INF:
			r.rot = r.frot
		elif r.role in ["room", "branch", "hall", "gallery"] and rng.randf() < 0.5:
			if r.shape in ["rounded", "cross", "ell"]:
				r.rot = PI * 0.25
			elif r.shape == "octagon":
				r.rot = PI * 0.125
		if r.main_index >= 0:
			prev_shape = r.shape
	# 안 이은 방끼리 벽이 뚫려 붙지 않게: 너무 가까우면 둘 다 줄인다(통로 없는 지름길 방지)
	var gap := float(g.get("gap", 3.0))
	_shrink_to_fit(rooms, gap)
	# 통로 계획: 이어진 두 방 가운데를 잇는다. 모양 = 굽은 길(가운데를 옆으로 조금) 또는 ㄹ자(옆으로 비껴 갔다 돌아옴).
	var cw: Array = g.get("corridor_w", [4.5, 6.0])
	var corr: Array = []   ## [{a, b, w, pts, style}]
	for i in rooms.size():
		var a := rooms[i] as Room
		for k: int in a.links:
			if k < i:
				continue
			var b := rooms[k] as Room
			var w := rng.randf_range(float(cw[0]), float(cw[1]))
			if a.role == "rest" or b.role == "rest":
				w = 5.0
			var style := "curve"
			var straight := absf(b.cell.x - a.cell.x) + absf(b.cell.y - a.cell.y) == 1
			if straight and not (a.role in ["rest", "boss"] or b.role in ["rest", "boss"]) and rng.randf() < 0.55:
				style = "jog"
			var bend := rng.randf_range(-1.0, 1.0)
			var arc_c := Vector2.ZERO
			var fixed: Dictionary = a.styles.get(k, b.styles.get(i, {}))
			if not fixed.is_empty():
				style = str(fixed.get("s", "line"))
				arc_c = fixed.get("c", Vector2.ZERO)
			var c := {"a": i, "b": k, "w": w, "style": style, "bend": bend, "arc_c": arc_c}
			c["pts"] = _corridor_pts(a, b, c)
			corr.append(c)
	_fit_corridors(rooms, corr, gap)
	for i in rooms.size():
		var r2 := rooms[i] as Room
		zone_areas[i] = []
		_room_areas(r2, look, areas, blocks, rng, zone_areas[i] as Array)
		_room_decor(r2, rooms, blocks, rng)
	var n_corr := 0
	for c2: Dictionary in corr:
		var cid := "c%d" % n_corr
		n_corr += 1
		var pv: Array = []
		for q: Vector2 in (c2["pts"] as PackedVector2Array):
			pv.append(_v(q))
		areas.append({"shape": "path", "pts": pv, "w": snappedf(float(c2["w"]), 0.1), "look": look, "id": cid})
		# 통로는 더 깊은 쪽 방(주 경로 뒤쪽, 곁방)의 구역에 넣는다
		var ia := int(c2["a"])
		var ib := int(c2["b"])
		var rb := rooms[ib] as Room
		var deeper := ib if (rb.main_index > (rooms[ia] as Room).main_index or rb.role == "branch") else ia
		(zone_areas[deeper] as Array).append(cid)
	# 표식·랜드마크·구역
	var rest := _find(rooms, "rest")
	var boss := _find(rooms, "boss")
	var into_boss := (boss.center - rest.center).normalized()
	landmarks.append({"id": "rest_brazier", "look": "brazier", "at": _v(rest.center), "r": 1.2, "h": 1.6, "name": "쉼터 화로"})
	var floor_next: Dictionary = g.get("floor_next", {})
	if not floor_next.is_empty():
		# 층 나눔(g1.3.181, 성훈 님 12-22 「던전들도 너무 작고 재미가 없어」): 윗층 끝 큰 방 = 층 수호자(네임드 무리) +
		# 아래층으로 내려가는 계단 문(묘소 입구와 같은 돌 문, 카메라 쪽을 봄). 보스·보스방 문·제단은 아래층에만.
		markers.append({"id": "rest", "type": "rest", "at": _v(rest.center - into_boss * 3.0), "name": str(names.get("rest", "쉼터"))})
		markers.append({"id": "guardian", "type": "reward", "reward": "named", "at": _v(boss.center - into_boss * 3.0),
			"name": str(floor_next.get("guardian", "층 수호자"))})
		var front := Vector2(1, 1).normalized()
		var door := boss.center + into_boss * (boss.r * 0.45)
		door = door - front * 1.0
		markers.append({"id": "next_floor", "type": "exit", "to": str(floor_next["to"]), "at": _v(door), "r": 1.3,
			"back_at": _v(door + front * 3.5), "name": str(floor_next.get("name", "아래층으로"))})
		blocks.append({"shape": "circle", "c": _v(door - front * 3.2), "r": 3.0, "look": "prop", "h": 2.6})
	else:
		markers.append({"id": "rest", "type": "rest", "at": _v(rest.center - into_boss * 3.0), "name": "보스방 앞 쉼터"})
		markers.append({"id": "boss_gate", "type": "gate", "at": _v(boss.center - into_boss * (boss.r + 1.0)), "w": 5, "name": "보스방 문"})
		markers.append({"id": "boss", "type": "reward", "reward": "boss", "at": _v(boss.center), "name": "보스"})
		if str(g.get("boss_flag", "")) != "":
			(markers[-1] as Dictionary)["flag"] = str(g["boss_flag"])   # 쓰러뜨리면 켜지는 조건(이야기, g1.3.312)
		landmarks.append({"id": "boss_altar", "look": "altar", "at": _v(boss.center + into_boss * (boss.r - 4.0)), "r": 2.5, "h": 2.0,
			"name": str(g.get("altar_name", "심연 제단"))})
	# 더 아래로(g1.3.61, 세계관 v0.7 「지상 → 여러 지하 → 여러 작은 심연 → 대심연」): 보스방 안쪽 깊은 곳에 아래로 이어지는 균열.
	# deeper = {to, name}이면 들어가는 출구, sealed = 이름만 있으면 봉인된 하강로(대심연 — 아직 못 감, 화면이 보여 주기만)
	var deeper: Dictionary = g.get("deeper", {})
	if not deeper.is_empty():
		var side := into_boss.orthogonal()
		var at_d := boss.center + into_boss * (boss.r * 0.35) + side * (boss.r * 0.55)
		if str(deeper.get("to", "")) != "":
			markers.append({"id": "deeper", "type": "exit", "to": str(deeper["to"]), "at": _v(at_d), "r": 2.0,
				"look": "descent", "name": str(deeper.get("name", "아래로"))})
		landmarks.append({"id": "descent", "look": str(deeper.get("look", "rift_crack")), "at": _v(at_d), "r": 2.4, "h": 0.4,
			"solid": false, "sealed": str(deeper.get("to", "")) == "", "name": str(deeper.get("name", "아래로"))})
	# 돌아가기: 내려온 계단 발치에 위로 나가는 출구(back = {to, at(도착 자리), name})
	var back: Dictionary = g.get("back", {})
	var n_branch := 0
	var n_room := 0
	var n_gallery := 0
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
			"gallery":
				zname = str(gallery_names[n_gallery % gallery_names.size()])
				n_gallery += 1
			"branch":
				var rw := str(rewards[n_branch % rewards.size()])
				zname = str(branch_names[n_branch % branch_names.size()])
				markers.append({"id": "b%d" % n_branch, "type": "reward", "reward": rw, "at": _v(r.center),
					"name": str(reward_names.get(rw, rw))})
				n_branch += 1
			_:
				zname = str(room_names[n_room % room_names.size()])
				n_room += 1
		var zd := {"id": "d%d" % i, "name": zname, "areas": zone_areas[i]}
		# g1.3.191: 방마다 무리 사이 거리(조리법 room_gap). 묘소는 좁은 회랑 방이라 기본 20m 간격·사방 2.5m 빈 자리로는
		# 일반 방 64%에 적이 0이었다(씨앗 4개, 던전 사건 스레드 측정 74%) → 방 안 촘촘한 후보(Spawner._dense_candidates)와 짧은 간격
		if g.has("room_gap") and r.role in ["room", "hall", "branch"]:
			zd["gap"] = float(g["room_gap"])
		zones.append(zd)
	var props: Array = []
	_place_lamp(rooms, areas, markers, props, str(names.get("lamp", "묘역 중턱")))
	_place_records(rooms, areas, markers, props, g.get("records", []) as Array, look)
	_place_finds(rooms, areas, markers, g.get("finds", []) as Array)
	_dress_rooms(rooms, areas, markers, props, zones, rng, look)
	if g.has("dark"):
		_place_lights(rooms, areas, markers, props, float((g["dark"] as Dictionary).get("light_r", 7.0)))
	var entry := rooms[0] as Room
	var spawn := entry.center + Vector2(0, 4)
	var stair_dir := Vector2.ZERO   # 시작 자리에서 계단 쪽(계단이 없으면 0)
	# 내려온 계단(g1.3.14): 들판 입구 계단을 내려와 도착한 자리 — 첫 방 대각선(통로가 안 지나는 쪽)에 계단을 두고
	# 그 발치에서 시작한다. 화면 위(지도 -x -y)로 올라가는 쪽을 먼저, 안 되면 오른쪽 위·왼쪽 아래. 카메라 쪽은 두지 않음(가림)
	for d0: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		var d := d0.normalized()
		var clear := true
		for k: int in entry.links:
			if ((rooms[k] as Room).center - entry.center).normalized().dot(d) > 0.72:
				clear = false   # 이 쪽으로 통로가 나 있다(약 44° 안)
		var c := entry.center + d * entry.r * 0.55
		if not clear or not _in_room(areas, entry.id, c + d * 2.4) or not _in_room(areas, entry.id, c - d * 5.0):
			continue
		landmarks.append({"id": "arrival_stair", "look": "crypt_stair", "at": _v(c), "r": STAIR_R, "h": 4.0,
			"yaw": snappedf(rad_to_deg(atan2(-d.x, -d.y)), 0.1)})
		# g1.3.163(성훈 님 12-21 「계단 위에 서도 안 올라간다」): 예전엔 출구(c - 1.2d, 반지름 1.4)가 계단 막힘(반지름 2.1)
		# 안쪽이라 몸(여백 0.4)이 닿을 수 없었다 — 던전·균열 다섯 곳 모든 시드에서 위로 나갈 수 없었다.
		# 출구 = 계단 발치(막힘 + 몸 여백 바로 앞)에 두고, 시작 자리는 그보다 한 걸음 더 떨어뜨려 도착하자마자 나가지 않게.
		var foot := c - d * (STAIR_R + STAIR_FOOT)
		spawn = c - d * 4.7
		stair_dir = d
		if not back.is_empty():
			markers.append({"id": "back", "type": "exit", "to": str(back.get("to", "field_01")), "at": _v(foot),
				"r": 1.0, "arrive": back.get("at", []), "look": "stair", "name": str(back.get("name", "위로"))})
		break
	if int(g.get("entry_coffins", 0)) > 0:
		_place_entry_coffins(rooms, areas, props, spawn, stair_dir, int(g["entry_coffins"]))
	return {
		"_note": "DungeonGen이 조리법(generate)과 시드로 만든 지도",
		"id": str(raw.get("id", "")), "name": str(raw.get("name", "")), "kind": "dungeon",
		"theme": look, "dark": g.has("dark"), "faction": str(g.get("faction", "")), "boss_name": str(g.get("boss_name", "")),
		"depth": str(raw.get("depth", "")), "about": str(raw.get("about", "")),
		"spawn": _v(spawn),
		"areas": areas, "blocks": blocks, "landmarks": landmarks, "markers": markers, "zones": zones, "props": props,
		"_gen": {"attempt": attempt, "rooms": rooms.size(), "loops": _count_loops(rooms), "branches": n_branch,
			"dead_empty": _dead_empty(rooms), "graph": _graph(rooms)},
	}


## 첫 방 벽가의 뚜껑 밀린 석관(g1.3.312, 이야기 「안에서 잠근 문」의 첫 줄이 가리키는 것): 도착한 자리에서 보이는 가까운 벽부터,
## 통로 쪽과 계단·도착한 자리 둘레는 비운다. 난수를 쓰지 않아 지도의 나머지 모양은 그대로다.
static func _place_entry_coffins(rooms: Array, areas: Array, props: Array, spawn: Vector2, stair_dir: Vector2, count: int) -> void:
	var r := rooms[0] as Room
	var cands: Array = []
	for t in 36:
		var d := Vector2.from_angle(TAU * t / 36.0)
		var near_link := false
		for j: int in r.links:
			if ((rooms[j] as Room).center - r.center).normalized().dot(d) > 0.8:
				near_link = true
		if near_link:
			continue
		for k: float in [0.8, 0.72, 0.64]:
			var p := r.center + d * r.r * k
			if _in_room(areas, r.id, p + d * 1.2) and _in_room(areas, r.id, p - d * 2.0) and p.distance_to(spawn) > 3.6:
				cands.append([p.distance_to(spawn), p, d])
				break
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var taken: Array[Vector2] = []
	for c: Array in cands:
		if taken.size() >= count:
			return
		var p: Vector2 = c[1]
		var d: Vector2 = c[2]
		var ok := true
		for q in taken:
			if p.distance_to(q) < 3.6:
				ok = false
		for pr: Dictionary in props:
			if p.distance_to(Vector2(float(pr["at"][0]), float(pr["at"][1]))) < 1.6:
				ok = false
		# 계단(시작 자리 뒤, 막힘 반지름 STAIR_R)과 그 발치는 비운다
		for step: float in [0.0, 2.0, 4.7]:
			if p.distance_to(spawn + stair_dir * step) < STAIR_R + 1.6:
				ok = false
		if ok:
			props.append({"m": "sarcophagus", "at": _v(p), "yaw": snappedf(rad_to_deg(atan2(-d.x, -d.y)), 1.0), "r": 1.0, "h": 1.4})
			taken.append(p)


## 내려온 계단 막힘 반지름(m)과 출구를 그 밖 어디에 두나(막힘 가장자리에서 몸 여백 0.4 + 반 걸음).
const STAIR_R := 2.1
const STAIR_FOOT := 0.75

## 모양별로 가운데에서 가장자리까지 거리(반지름 배수): [축 방향, 대각선 방향].
const EXTENT := {
	"circle": [1.0, 1.0], "rounded": [1.05, 1.27], "octagon": [1.0, 1.08], "cross": [1.0, 1.06],
	"ell": [1.0, 1.38], "ring": [1.0, 1.0], "cave": [1.21, 1.21], "long": [1.0, 1.0],
}


static func _extent(r: Room, dir: Vector2) -> float:
	var f: Array = EXTENT.get(r.shape, [1.0, 1.0])
	var t := absf(sin(2.0 * (dir.angle() - r.rot)))
	return r.r * lerpf(float(f[0]), float(f[1]), t)


## 통로 꺾임점들. curve = 가운데를 옆으로 bend×2.5m, jog = 한쪽으로 bend 방향 5~7m 비껴 나란히 갔다가 돌아옴(ㄹ자),
## line = 곧게(다른 방·통로에 닿을 때 되돌리는 모양).
static func _corridor_pts(a: Room, b: Room, c: Dictionary) -> PackedVector2Array:
	var ab := b.center - a.center
	var u := ab.normalized()
	var v := u.orthogonal()
	var L := ab.length()
	var bend := float(c["bend"])
	match str(c["style"]):
		"jog":
			var sd := (5.0 + 2.0 * absf(bend)) * (1.0 if bend >= 0.0 else -1.0)
			return PackedVector2Array([a.center, a.center + u * L * 0.3, a.center + u * L * 0.46 + v * sd,
				a.center + u * L * 0.7 + v * sd, b.center])
		"line":
			return PackedVector2Array([a.center, b.center])
		"tunnel":
			# 갱도: 꺾임 넷이 번갈아 옆으로 1.5~3m — 직선이 길게 이어지지 않는 굴
			var out := PackedVector2Array([a.center])
			for t in 4:
				var f := float(t + 1) / 5.0
				var side := (1.0 if (t % 2 == 0) == (bend >= 0.0) else -1.0) * (1.5 + 1.5 * absf(sin(bend * 7.0 + t)))
				out.append(a.center + u * L * f + v * side)
			out.append(b.center)
			return out
		"arc":
			# 고리 위 호: 가운데 c 둘레로 두 방 사이를 원호로(짧은 쪽)
			var ac: Vector2 = c.get("arc_c", Vector2.ZERO)
			var a0 := (a.center - ac).angle()
			var a1 := (b.center - ac).angle()
			var da := wrapf(a1 - a0, -PI, PI)
			var r0 := a.center.distance_to(ac)
			var r1 := b.center.distance_to(ac)
			var out2 := PackedVector2Array()
			for t in 7:
				var f2 := float(t) / 6.0
				out2.append(ac + Vector2.from_angle(a0 + da * f2) * lerpf(r0, r1, f2))
			return out2
		"bridge":
			# 다리: 가운데가 옆으로 살짝(1.2m 안) — 허공 위 결정 다리
			return PackedVector2Array([a.center, (a.center + b.center) * 0.5 + v * bend * 1.2, b.center])
	return PackedVector2Array([a.center, (a.center + b.center) * 0.5 + v * bend * 2.5, b.center])


## 통로 맞추기: ① 남의 통로에 닿는 ㄹ자·굽은 길은 곧게 되돌린다(뜻밖의 갈림길·지름길 방지)
## ② 남의 방 옆을 지나는 통로는 그 방을 줄이고, 그래도 닿으면 곧게 되돌린다.
static func _fit_corridors(rooms: Array, corr: Array, gap: float) -> void:
	for _pass in 3:
		var changed := false
		for i in corr.size():
			var ci: Dictionary = corr[i]
			for j in corr.size():
				if j == i or str(ci["style"]) == "line":
					continue
				var cj: Dictionary = corr[j]
				if _corr_dist(rooms, ci, cj) < (float(ci["w"]) + float(cj["w"])) * 0.5 + 2.0:
					ci["style"] = "line"
					ci["pts"] = _corridor_pts(rooms[int(ci["a"])], rooms[int(ci["b"])], ci)
					changed = true
					break
		for ci: Dictionary in corr:
			var pts: PackedVector2Array = ci["pts"]
			for k in rooms.size():
				if k == int(ci["a"]) or k == int(ci["b"]):
					continue
				var rk := rooms[k] as Room
				var near := _closest_on(pts, rk.center)
				var room := rk.center.distance_to(near) - float(ci["w"]) * 0.5 - gap
				var ext := _extent(rk, near - rk.center)
				if ext <= room:
					continue
				if room > ext * 0.6 and not rk.role in ["boss", "rest", "entry"]:
					rk.r *= room / ext
				elif str(ci["style"]) != "line":
					ci["style"] = "line"
					ci["pts"] = _corridor_pts(rooms[int(ci["a"])], rooms[int(ci["b"])], ci)
				else:
					rk.r *= maxf(room / ext, 0.5)
				changed = true
		if not changed:
			return


## 두 통로 사이 가장 가까운 거리 — 같은 방에서 나가는 두 통로는 그 방 안(반지름 + 2m) 부분을 빼고 잰다.
static func _corr_dist(rooms: Array, ci: Dictionary, cj: Dictionary) -> float:
	var pi: PackedVector2Array = ci["pts"]
	var pj: PackedVector2Array = cj["pts"]
	var ends: Array[Room] = [rooms[int(ci["a"])], rooms[int(ci["b"])], rooms[int(cj["a"])], rooms[int(cj["b"])]]
	var best := INF
	for q in pi.size() - 1:
		var seg := pi[q + 1] - pi[q]
		var n := maxi(int(seg.length() / 1.0), 1)
		for t in n + 1:
			var p := pi[q] + seg * (float(t) / float(n))
			var inside := false
			for r: Room in ends:
				if p.distance_to(r.center) < r.r + 2.0:
					inside = true
					break
			if inside:
				continue
			best = minf(best, p.distance_to(_closest_on(pj, p)))
	return best


static func _closest_on(pts: PackedVector2Array, p: Vector2) -> Vector2:
	var best := pts[0]
	var bd := INF
	for q in pts.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(p, pts[q], pts[q + 1])
		var d := c.distance_squared_to(p)
		if d < bd:
			bd = d
			best = c
	return best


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
	var rt := r.rot
	match r.shape:
		"circle":
			parts.append({"shape": "circle", "c": _v(c), "r": snappedf(R, 0.01)})
		"rounded":
			var ax := R * rng.randf_range(0.95, 1.05)
			var ay := R * rng.randf_range(0.8, 1.0)
			parts.append(_poly(_turn(_rounded_rect(c, ax, ay, minf(ax, ay) * 0.45), c, rt)))
		"octagon":
			parts.append(_poly(_turn(_octagon(c, R), c, rt)))
		"cross":
			parts.append(_poly(_turn(_rounded_rect(c, R, R * 0.5, R * 0.3), c, rt)))
			parts.append(_poly(_turn(_rounded_rect(c, R * 0.5, R, R * 0.3), c, rt)))
		"ell":
			# ㄱ자: 두 막대가 가운데에서 겹친다(통로가 가운데로 들어오므로 가운데는 늘 걷는 곳)
			var sx := -1.0 if rng.randf() < 0.5 else 1.0
			var sy := -1.0 if rng.randf() < 0.5 else 1.0
			parts.append(_poly(_turn(_rounded_rect(c + Vector2(0, sy * R * 0.35), R, R * 0.6, R * 0.35), c, rt)))
			parts.append(_poly(_turn(_rounded_rect(c + Vector2(sx * R * 0.35, 0), R * 0.6, R, R * 0.35), c, rt)))
		"ring":
			parts.append({"shape": "circle", "c": _v(c), "r": snappedf(R, 0.01)})
			blocks.append({"shape": "circle", "c": _v(c), "r": snappedf(R * 0.3, 0.01), "look": "pillar", "h": 6})
		"cave":
			parts.append(_poly(_blob(c, R, rng)))
		"long":
			# 긴 회랑 방(묘소 벽감 회랑·공방 감독 회랑): 길이 R, 폭 0.42R — 돌림으로 화면 가로·세로에 맞춤
			parts.append(_poly(_turn(_rounded_rect(c, R, R * 0.42, R * 0.15), c, rt)))
	for k in parts.size():
		var p: Dictionary = parts[k]
		p["look"] = look
		p["id"] = "%s_%d" % [r.id, k]
		areas.append(p)
		ids.append(p["id"])


## 점들을 c 둘레로 a만큼 돌린다(방 모양 돌리기).
static func _turn(pts: PackedVector2Array, c: Vector2, a: float) -> PackedVector2Array:
	if a == 0.0:
		return pts
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p - c).rotated(a))
	return out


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


## 꾸밈(막힌 것): 방 모양의 모서리 쪽(돌린 방은 돌린 만큼) 네 자리에 두되, 통로가 들어오는 쪽(약 37° 안)은 비운다.
static func _room_decor(r: Room, rooms: Array, blocks: Array, rng: RandomNumberGenerator) -> void:
	var c := r.center
	var R := r.r
	var diag: Array[Vector2] = []
	for d0: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var d1 := d0.rotated(r.rot)
		var free := true
		for k: int in r.links:
			if ((rooms[k] as Room).center - c).normalized().dot(d1.normalized()) > 0.8:
				free = false
		if free:
			diag.append(d1)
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
			if rng.randf() < 0.6 and not diag.is_empty():
				var d3 := diag[rng.randi_range(0, diag.size() - 1)]
				blocks.append({"shape": "circle", "c": _v(c + d3 * R * 0.45), "r": 1.0, "look": "bones", "h": 1.0})

## 점 p가 방 rid의 걷는 모양(다각형·원) 안인가 — 계단처럼 큰 것을 벽 밖으로 삐져나가지 않게 놓을 때.
## 2구역 끝 꺼진 등불(g1.3.30, 핵심 루프 10-2 · 대조표 D-3): 주 경로 가운데쯤 방(입구·쉼터·보스방 아님)의
## 가장자리, 통로가 나지 않은 쪽에 둔다. 밝히면 귀환 지점이 되고, 다음에 이 던전에 들어오면 여기서 시작(지름길).
## g1.3.73: 등불 이름은 조리법 names.lamp(지하마다 다름 — 전엔 광산·공방·균열도 모두 「묘역 중턱」이었다).
static func _place_lamp(rooms: Array, areas: Array, markers: Array, props: Array, lamp_name: String) -> void:
	var last := 0
	for r: Room in rooms:
		last = maxi(last, r.main_index)
	var want := int(float(last) * 0.5)
	# 가운데쯤 방부터 차례로: 통로가 가장 덜 나 있는 쪽(축·대각선 8방향) 가장자리에 놓을 자리가 있는 첫 방
	var cands: Array[Room] = []
	for r: Room in rooms:
		if r.role in ["room", "hall"] and r.main_index > 0:
			cands.append(r)
	cands.sort_custom(func(x: Room, y: Room) -> bool:
		return absi(x.main_index - want) < absi(y.main_index - want) or \
			(absi(x.main_index - want) == absi(y.main_index - want) and x.main_index < y.main_index))
	var pick := Vector2.INF
	for best in cands:
		var pick_score := 9.0
		for d0: Vector2 in [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1),
				Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var d := d0.normalized()
			var score := -1.0
			for k: int in best.links:
				score = maxf(score, ((rooms[k] as Room).center - best.center).normalized().dot(d))
			if score > 0.8:
				continue
			var p := best.center + d * best.r * 0.55
			if not _in_room(areas, best.id, p) or not _in_room(areas, best.id, p + d * 1.5):
				continue
			if score < pick_score - 0.05:
				pick_score = score
				pick = p
		if pick != Vector2.INF:
			break
	if pick == Vector2.INF:
		return
	markers.append({"id": "lamp_mid", "type": "lamp", "at": _v(pick), "r": 2.8, "name": lamp_name})
	props.append({"m": "rune_lamp", "id": "lamp_mid", "at": _v(pick), "yaw": 45, "r": 0.45, "h": 2.6, "lit": false})


## 기록 조각(g1.3.74, 세계의 비밀 축 · 세계 구조 개편안 6장 다음 제안 ③): 조리법 records의 글을 곁방(branch) 먼저,
## 모자라면 깊은 방부터 가장자리에 둔다(등불·다른 기록과 6m 넘게). 다가가면 읽힌다(World._check_records).
## 디아블로4·POE2의 '주운 쪽지·비석' → 우리: 줍지 않고 그 자리에서 읽는 한 장(지하마다 그 땅의 사연 둘).
const RECORD_LOOK := {"crypt": "rune_stone", "mine": "traveler_pack", "vault": "rune_stone", "rift": "ash_kneel"}


static func _place_records(rooms: Array, areas: Array, markers: Array, props: Array, records: Array, look: String) -> void:
	if records.is_empty():
		return
	var taken: Array[Vector2] = []
	for mk: Dictionary in markers:
		if str(mk.get("type", "")) == "lamp":
			taken.append(Vector2(float(mk["at"][0]), float(mk["at"][1])))
	var cands: Array[Room] = []
	for r: Room in rooms:
		if r.role == "branch":
			cands.append(r)
	var mains: Array[Room] = []
	for r: Room in rooms:
		if r.role in ["room", "hall"] and r.main_index > 0:
			mains.append(r)
	mains.sort_custom(func(x: Room, y: Room) -> bool: return x.main_index > y.main_index)
	cands.append_array(mains)
	var n := 0
	for r in cands:
		if n >= records.size():
			break
		var best := Vector2.INF
		var best_score := 9.0
		for d0: Vector2 in [Vector2(-1, -1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, -1),
				Vector2(-1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var d := d0.normalized()
			var score := -1.0
			for k: int in r.links:
				score = maxf(score, ((rooms[k] as Room).center - r.center).normalized().dot(d))
			if score > 0.7:
				continue
			var p := r.center + d * r.r * 0.5
			if not _in_room(areas, r.id, p) or not _in_room(areas, r.id, p + d * 1.2):
				continue
			var near := false
			for t in taken:
				if p.distance_to(t) < 6.0:
					near = true
			if near:
				continue
			if score < best_score - 0.05:
				best_score = score
				best = p
		if best == Vector2.INF:
			continue
		var rec: Dictionary = records[n]
		var rid := "rec_%d" % n
		markers.append({"id": rid, "type": "record", "at": _v(best), "r": 2.4,
			"title": str(rec.get("title", "")), "text": str(rec.get("text", ""))})
		# 빛 웅덩이: 호박빛(공방은 청록 w≥100) — 어둠 속에서 찾을 수 있게
		var pool := [2.2, 100.9] if look == "vault" else [2.2, 0.9]
		props.append({"m": str(RECORD_LOOK.get(look, "rune_stone")), "at": _v(best), "yaw": 45, "r": 0.5, "h": 1.6, "pool": pool})
		taken.append(best)
		n += 1


## 탐험 상호작용(g1.3.126, 6단계 월드 설계안 v2 7-2 「던전 한 판 = 보스 1 + 곁길 1~2 그릇, 다른 것 6~10」): 조리법 finds의
## 주검·비석·잔해(밑에 묻힌 것 hides)를 큰길 방(입구·쉼터·보스방 빼고) 앞쪽부터 하나씩, 통로가 덜 난 가장자리에 둔다.
## 등불·기록·다른 상호작용과 6m 넘게. 모자라면 곁방에도. 표식 type 'interact' — 규칙 Interacts, 그림 InteractView.
static func _place_finds(rooms: Array, areas: Array, markers: Array, finds: Array) -> void:
	if finds.is_empty():
		return
	var taken: Array[Vector2] = []
	for mk: Dictionary in markers:
		if str(mk.get("type", "")) in ["lamp", "record", "reward", "exit"]:
			taken.append(Vector2(float(mk["at"][0]), float(mk["at"][1])))
	var cands: Array[Room] = []
	for r: Room in rooms:
		if r.role in ["room", "hall"] and r.main_index > 0:   # 감독 회랑(gallery)은 높이 떠 있어 빼다
			cands.append(r)
	cands.sort_custom(func(x: Room, y: Room) -> bool: return x.main_index < y.main_index)
	for r: Room in rooms:
		if r.role == "branch":
			cands.append(r)
	var n := 0
	# 한 바퀴에 방마다 하나씩 — 모자라면 다음 바퀴(큰 방은 둘째·셋째 자리), 가장자리 거리도 바꿔 가며
	for pass_i: int in 4:
		for r in cands:
			if n >= finds.size():
				break
			var best := Vector2.INF
			if str((finds[n] as Dictionary).get("what", "")) == "rubble":
				# g1.3.188(성훈 님 지적 21 「막힌 옆 갱도가 벽도 굴 입구도 없이 바닥 한가운데」): 무너진 굴·벽감 = 벽에 붙인다
				best = _wall_spot(rooms, areas, r, taken)
				if best == Vector2.INF and pass_i < 3:
					continue   # 이 방엔 맞는 벽이 없다 — 다음 방에서
			if best == Vector2.INF:
				best = _find_spot(rooms, areas, r, taken, float([0.55, 0.42, 0.68, 0.3][pass_i]))
			if best == Vector2.INF:
				continue
			_add_find(markers, finds[n], "x%d" % n, best, r)
			taken.append(best)
			n += 1


static func _find_spot(rooms: Array, areas: Array, r: Room, taken: Array[Vector2], k: float) -> Vector2:
	var best := Vector2.INF
	var best_score := 9.0
	for d0: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0),
			Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1)]:
		var d := d0.normalized()
		var score := -1.0
		for j: int in r.links:
			score = maxf(score, ((rooms[j] as Room).center - r.center).normalized().dot(d))
		if score > 0.75:
			continue
		var p := r.center + d * r.r * k
		if not _in_room(areas, r.id, p) or not _in_room(areas, r.id, p + d * 1.6):
			continue
		var near := false
		for t in taken:
			if p.distance_to(t) < 5.0:
				near = true
		if near:
			continue
		if score < best_score - 0.05:
			best_score = score
			best = p
	return best


## 벽에 붙은 자리(g1.3.188): 통로가 덜 난 쪽으로 방 가장자리까지 나가, 1.2m 뒤가 벽(방 밖)인 첫 자리.
static func _wall_spot(rooms: Array, areas: Array, r: Room, taken: Array[Vector2]) -> Vector2:
	var best := Vector2.INF
	var best_score := 9.0
	for i: int in 16:
		var d := Vector2.from_angle(TAU * float(i) / 16.0)
		var score := -1.0
		for j: int in r.links:
			score = maxf(score, ((rooms[j] as Room).center - r.center).normalized().dot(d))
		if score > 0.6:
			continue
		# 카메라 쪽(남동) 벽은 낮게 잘려 낭떠러지처럼 보이므로 화면 위쪽 벽에만 — 굴 입구가 벽에 박힌 게 보이게
		if d.dot(Vector2(-0.7071, -0.7071)) < 0.35:   # 화면 위쪽(북서) 반원만 — 옆·앞 벽은 낮게 잘려 보인다
			continue
		var k := 1.1
		var p := Vector2.INF
		while k > 0.4:
			var q := r.center + d * r.r * k
			if _in_room(areas, r.id, q) and not _in_room(areas, r.id, q + d * 1.2) \
					and _in_room(areas, r.id, q - d * 1.6):
				p = q
				break
			k -= 0.05
		if p == Vector2.INF:
			continue
		var near := false
		for t in taken:
			if p.distance_to(t) < 5.0:
				near = true
		if near:
			continue
		if score < best_score - 0.05:
			best_score = score
			best = p
	return best


static func _add_find(markers: Array, f: Dictionary, fid: String, best: Vector2, r: Room) -> void:
	var yaw := rad_to_deg(atan2(r.center.x - best.x, r.center.y - best.y))   # 방 가운데를 봄
	var mk := {"id": fid, "type": "interact", "what": str(f.get("what", "remains")), "at": _v(best), "yaw": yaw,
		"name": str(f.get("name", "")), "title": str(f.get("title", "")), "text": str(f.get("text", ""))}
	if f.has("look"):
		mk["look"] = str(f["look"])
	markers.append(mk)
	if f.has("hides"):
		var h: Dictionary = f["hides"]
		var hk := {"id": fid + "h", "type": "interact", "what": str(h.get("what", "cache")), "at": _v(best), "yaw": yaw,
			"name": str(h.get("name", "")), "title": str(h.get("title", "")), "text": str(h.get("text", "")), "hidden_by": fid}
		if h.has("look"):
			hk["look"] = str(h["look"])
		markers.append(hk)


## 작은 심연의 빛 결정(g1.3.76, 세계 구조 개편안 6장 다음 제안 ②): 빛 밖의 잠식(World._tick_dark)을 피할 자리.
## 쉼터·보스방, 그리고 큰길 방을 하나 걸러 하나(첫 방 다음 방부터) — 통로가 덜 난 쪽 가장자리에 청록 빛 결정 + 빛 반경만 한 빛 웅덩이
## 첫 방은 결정 없이 '위로 올라가는 길'이 빛(World.in_light — 내려온 계단이 첫 방 가장자리에 놓여 결정과 겹칠 수 있음)
## (밝은 곳이 바닥에 보이게). 등불·기록과 4m 넘게. 빛 결정 = 아트 규칙 0-6 '룬이 스며든 빛나는 자연'.
static func _place_lights(rooms: Array, areas: Array, markers: Array, props: Array, light_r: float) -> void:
	var taken: Array[Vector2] = []
	for mk: Dictionary in markers:
		if str(mk.get("type", "")) in ["lamp", "record"]:
			taken.append(Vector2(float(mk["at"][0]), float(mk["at"][1])))
	var n := 0
	for r: Room in rooms:
		var want := r.role in ["rest", "boss"] or (r.role in ["room", "hall"] and r.main_index % 2 == 1)
		if not want:
			continue
		var best := Vector2.INF
		var best_score := 9.0
		var k_r := 0.3 if r.role == "boss" else 0.45
		for d0: Vector2 in [Vector2(-1, -1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, -1),
				Vector2(-1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var d := d0.normalized()
			var score := -1.0
			for k: int in r.links:
				score = maxf(score, ((rooms[k] as Room).center - r.center).normalized().dot(d))
			if score > 0.8:
				continue
			var p := r.center + d * r.r * k_r
			if not _in_room(areas, r.id, p) or not _in_room(areas, r.id, p + d * 1.2):
				continue
			var near := false
			for t in taken:
				if p.distance_to(t) < 4.0:
					near = true
			if near:
				continue
			if score < best_score - 0.05:
				best_score = score
				best = p
		if best == Vector2.INF:
			continue
		markers.append({"id": "light_%d" % n, "type": "light", "at": _v(best), "r": light_r})
		props.append({"m": "crystal_cluster_a" if n % 2 == 0 else "crystal_cluster_b", "at": _v(best),
			"yaw": (n * 67) % 360, "r": 0.8, "h": 1.8, "pool": [light_r, 100.5]})
		taken.append(best)
		n += 1
		if r.role != "boss":
			continue
		# 보스 방은 빛 셋(g1.3.303): 하나뿐이면 방의 15%만 밝아 싸움 내내 잠식에 깎였다(길잡이 한 판에 47~74번). 셋 사이를 옮겨 다니며 싸운다.
		var lit: Array[Vector2] = [best]
		for more in 2:
			var far := Vector2.INF
			var far_d := light_r * 1.5   # 이보다 가까우면 빛이 겹쳐 하나나 다름없음
			for i in 16:
				var p2 := r.center + Vector2.from_angle(TAU * i / 16.0) * r.r * 0.55
				if not _in_room(areas, r.id, p2) or not _in_room(areas, r.id, p2 + (p2 - r.center).normalized() * 1.2):
					continue
				var ok := true
				for t in taken:
					if not lit.has(t) and p2.distance_to(t) < 4.0:
						ok = false
				for lk: int in r.links:   # 들어오고 나가는 길 앞은 비움
					if absf((p2 - r.center).angle_to((rooms[lk] as Room).center - r.center)) < 0.35:
						ok = false
				if not ok:
					continue
				var dn := INF
				for t in lit:
					dn = minf(dn, p2.distance_to(t))
				if dn > far_d:
					far_d = dn
					far = p2
			if far == Vector2.INF:
				break
			markers.append({"id": "light_%d" % n, "type": "light", "at": _v(far), "r": light_r})
			props.append({"m": "crystal_cluster_a" if n % 2 == 0 else "crystal_cluster_b", "at": _v(far),
				"yaw": (n * 67) % 360, "r": 0.8, "h": 1.8, "pool": [light_r, 100.5]})
			lit.append(far)
			taken.append(far)
			n += 1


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


## 방 이름에 맞는 꾸밈(g1.3.190, 성훈 님 지적 30 「원석 창고가 평평한 판 + 검은 띠뿐 — 원석 창고로 안 보임」·12-22
## 「던전들도 재미가 없어」): 방 이름의 낱말로 묶음을 골라(아래 표, 앞에 있는 낱말이 먼저) 그 방의 벽가(edge)·안쪽(mid)에 놓는다.
## 표 = [낱말, [[모델, 개수, 자리 edge|mid, 막힘 반지름(0 = 안 막음)]...]]. 통로 쪽·표식 3m 안·방 가운데 2.5m(지나는 길)는 비운다.
const ROOM_KITS := [
	# 묘소(crypt)
	["석관", [["sarcophagus", 4, "edge", 1.0], ["crypt_candles", 3, "mid", 0.0], ["grave_slab", 2, "mid", 0.0]]],
	["기사", [["sarcophagus", 3, "edge", 1.0], ["statue_buried", 2, "edge", 1.0], ["crypt_candles", 2, "mid", 0.0]]],
	["유골", [["grave_slab", 3, "edge", 0.0], ["crypt_candles", 3, "mid", 0.0], ["grave_marker", 3, "edge", 0.3]]],
	["뒤틀린 제단", [["rune_menhir", 3, "edge", 0.5], ["twist_spike_b", 3, "edge", 0.0], ["rift_crack", 1, "mid", 0.0]]],
	["감독 회랑", [["great_conduit", 2, "edge", 0.0], ["statue_buried", 1, "edge", 1.0], ["conduit_frag", 2, "mid", 0.0]]],
	["관이", [["sarcophagus", 5, "edge", 1.0], ["crypt_candles", 2, "mid", 0.0]]],
	["납골", [["grave_slab", 3, "edge", 0.0], ["grave_marker", 4, "edge", 0.3], ["crypt_candles", 2, "mid", 0.0], ["rubble_b", 1, "edge", 0.0]]],
	["뼈", [["grave_mound", 3, "edge", 0.0], ["grave_slab", 3, "mid", 0.0], ["crypt_candles", 2, "mid", 0.0]]],
	["기둥", [["broken_column", 4, "mid", 0.5], ["column_stub", 3, "edge", 0.5]]],
	["예배", [["pilgrim_shrine", 1, "edge", 0.0], ["broken_column", 2, "edge", 0.5], ["crypt_candles", 3, "mid", 0.0], ["statue_buried", 1, "edge", 1.0]]],
	["회랑", [["broken_column", 4, "edge", 0.5], ["rubble_a", 2, "mid", 0.0]]],
	["봉인", [["vault_door", 1, "edge", 0.0], ["rune_menhir", 2, "edge", 0.5], ["crypt_candles", 2, "mid", 0.0]]],
	["고해", [["pilgrim_shrine", 1, "edge", 0.0], ["crypt_candles", 2, "mid", 0.0], ["ledger_stone", 1, "edge", 0.0]]],
	["사제", [["ledger_stone", 2, "edge", 0.0], ["crypt_candles", 3, "mid", 0.0], ["sarcophagus", 1, "edge", 1.0]]],
	["제단", [["pilgrim_shrine", 1, "edge", 0.0], ["crypt_candles", 3, "mid", 0.0], ["rune_menhir", 2, "edge", 0.5]]],
	["도굴", [["dirt_heap", 2, "edge", 0.0], ["traveler_pack", 1, "mid", 0.6], ["lantern", 1, "mid", 0.0], ["sacks", 1, "edge", 0.6]]],
	["침수", [["rubble_b", 2, "edge", 0.0], ["crypt_candles", 2, "mid", 0.0], ["grave_slab", 2, "mid", 0.0]]],
	# 광산(mine)
	["광차", [["mine_cart", 3, "edge", 1.0], ["mine_support", 2, "edge", 0.4], ["ore_pile", 2, "edge", 0.8]]],
	["버팀목", [["mine_support", 6, "mid", 0.4], ["ruin_beam", 2, "mid", 0.0]]],
	["광맥", [["ore_vein", 3, "edge", 0.0], ["crystal_cluster_b", 2, "edge", 0.0], ["ore_pile", 1, "mid", 0.8]]],
	["숙소", [["log_bench", 2, "mid", 0.6], ["fire_pit", 1, "mid", 0.7], ["sacks", 2, "edge", 0.6], ["firewood", 1, "edge", 0.6], ["barrel", 2, "edge", 0.4]]],
	["막사", [["log_bench", 2, "mid", 0.6], ["cage", 2, "edge", 1.0], ["fire_pit", 1, "mid", 0.7], ["sacks", 2, "edge", 0.6]]],
	["은신처", [["log_bench", 1, "mid", 0.6], ["fire_pit", 1, "mid", 0.7], ["traveler_pack", 2, "edge", 0.6], ["crate", 2, "edge", 0.5]]],
	["채굴장", [["ore_pile", 3, "edge", 0.8], ["rubble_a", 3, "mid", 0.0], ["mine_cart", 1, "edge", 1.0], ["mine_support", 2, "edge", 0.4]]],
	["쇠사슬", [["cage", 2, "edge", 1.0], ["weapon_rack", 1, "edge", 0.6], ["ore_pile", 2, "edge", 0.8]]],
	["화약", [["crate", 5, "edge", 0.5], ["barrel", 5, "edge", 0.4], ["sacks", 2, "mid", 0.6]]],
	["감독관", [["weapon_rack", 1, "edge", 0.6], ["ledger_stone", 1, "edge", 0.0], ["crate", 2, "edge", 0.5], ["lantern", 1, "mid", 0.0], ["banner_pole", 1, "edge", 0.3]]],
	["승강", [["scaffold", 1, "edge", 0.0], ["mine_support", 3, "edge", 0.4], ["crate", 2, "edge", 0.5], ["rubble_a", 1, "mid", 0.0]]],
	["수직갱", [["scaffold", 1, "edge", 0.0], ["mine_support", 2, "edge", 0.4], ["barrel", 2, "edge", 0.4]]],
	["갱도", [["mine_support", 3, "edge", 0.4], ["rubble_a", 2, "mid", 0.0], ["lantern", 1, "mid", 0.0]]],
	# 공방(vault)
	["원석 창고", [["ore_pile", 5, "edge", 0.8], ["crate", 4, "edge", 0.5], ["mine_cart", 2, "mid", 1.0], ["rt_shard", 1, "edge", 0.0]]],
	["분쇄", [["ore_pile", 3, "edge", 0.8], ["conduit_frag", 3, "mid", 0.0], ["rt_ring_inner", 1, "edge", 0.0]]],
	["정제", [["great_conduit", 2, "edge", 0.0], ["rt_core", 1, "edge", 0.0], ["conduit_frag", 2, "mid", 0.0]]],
	["각인", [["ledger_stone", 3, "edge", 0.0], ["rt_shard", 2, "edge", 0.0], ["conduit_frag", 1, "mid", 0.0]]],
	["조립", [["rt_ring_inner", 2, "edge", 0.0], ["great_pillar", 2, "edge", 0.0], ["conduit_frag", 3, "mid", 0.0]]],
	["설계", [["ledger_stone", 3, "edge", 0.0], ["crate", 2, "edge", 0.5]]],
	["저장고", [["crystal_cluster_a", 3, "edge", 0.0], ["crystal_cluster_b", 3, "edge", 0.0], ["crate", 2, "mid", 0.5]]],
	["파수병", [["statue_buried", 2, "edge", 1.0], ["weapon_rack", 1, "edge", 0.6], ["conduit_frag", 2, "mid", 0.0]]],
	["공방장", [["ledger_stone", 2, "edge", 0.0], ["rt_core", 1, "edge", 0.0], ["crate", 2, "edge", 0.5]]],
	["조율", [["rt_ring_inner", 2, "edge", 0.0], ["great_conduit", 1, "edge", 0.0]]],
	["도관", [["great_conduit", 3, "edge", 0.0], ["conduit_frag", 2, "mid", 0.0]]],
	["냉각", [["rt_core", 1, "edge", 0.0], ["crystal_cluster_a", 3, "edge", 0.0]]],
	["시험", [["vault_door", 1, "edge", 0.0], ["rt_ring_inner", 1, "edge", 0.0], ["rt_shard", 2, "mid", 0.0]]],
	# 작은 심연(rift)
	["야영", [["fire_pit", 1, "mid", 0.7], ["traveler_pack", 2, "edge", 0.6], ["sacks", 1, "edge", 0.6], ["log_bench", 1, "mid", 0.6], ["ash_lying_a", 1, "edge", 0.5]]],
	["마지막 자리", [["ash_huddle", 1, "edge", 0.5], ["traveler_pack", 1, "edge", 0.6], ["lantern", 1, "mid", 0.0]]],
	["가시", [["twist_spike", 4, "mid", 0.5], ["twist_spike_b", 4, "edge", 0.0]]],
	["뿌리", [["hang_roots", 3, "edge", 0.0], ["dead_tree_c", 2, "edge", 0.0], ["glow_shrooms", 2, "mid", 0.0]]],
	["숲", [["twist_spike", 3, "mid", 0.5], ["glow_shrooms", 3, "edge", 0.0], ["dead_tree_b", 2, "edge", 0.0]]],
	["웅덩이", [["rift_crack", 1, "mid", 0.0], ["glow_shrooms", 3, "edge", 0.0]]],
	["결정", [["crystal_cluster_a", 3, "edge", 0.0], ["crystal_cluster_b", 4, "mid", 0.0]]],
	["둥지", [["crystal_cluster_b", 4, "edge", 0.0], ["dirt_heap", 2, "mid", 0.0]]],
	["짐승", [["dirt_heap", 3, "edge", 0.0], ["rubble_a", 2, "mid", 0.0], ["ash_lying_b", 1, "edge", 0.5]]],
	["다리", [["broken_column", 3, "edge", 0.5], ["rubble_b", 2, "mid", 0.0]]],
	["바위", [["boulder_big", 2, "edge", 0.0], ["rubble_a", 2, "mid", 0.0]]],
	["회로", [["conduit_frag", 3, "mid", 0.0], ["rt_shard", 2, "edge", 0.0], ["great_conduit", 1, "edge", 0.0]]],
	["동굴", [["crystal_cluster_b", 3, "edge", 0.0], ["boulder_big", 1, "edge", 0.0], ["glow_shrooms", 2, "mid", 0.0]]],
	["틈", [["twist_spike_b", 3, "edge", 0.0], ["crystal_cluster_a", 2, "edge", 0.0], ["rift_crack", 1, "mid", 0.0]]],
	["골", [["twist_spike_b", 3, "edge", 0.0], ["boulder_big", 1, "edge", 0.0], ["dirt_heap", 2, "mid", 0.0]]],
]


static func _dress_rooms(rooms: Array, areas: Array, markers: Array, props: Array, zones: Array, rng: RandomNumberGenerator, look: String) -> void:
	# 흩뿌리면 어두운 방에서 읽히지 않는다 → 벽가 것은 벽 한두 곳에 무더기로 모으고(창고·막사처럼), 무더기 앞 바닥에
	# 빛 웅덩이(불빛 수는 그대로 — 1060 예산)를 깐다. 무더기 자리는 화면 위쪽(먼 벽)을 먼저 고른다(카메라 쪽 벽 앞은 가림).
	var taken: Array[Vector2] = []
	for mk: Dictionary in markers:
		if mk.has("at"):
			taken.append(Vector2(float(mk["at"][0]), float(mk["at"][1])))
	for pr: Dictionary in props:
		taken.append(Vector2(float(pr["at"][0]), float(pr["at"][1])))
	var far := Vector2(-1, -1).normalized()
	for i in rooms.size():
		var r := rooms[i] as Room
		if r.role in ["entry", "rest", "boss"] or i >= zones.size():
			continue
		var zname := str((zones[i] as Dictionary).get("name", ""))
		var kit: Array = []
		for row: Array in ROOM_KITS:
			if zname.contains(str(row[0])):
				kit = row[1]
				break
		if kit.is_empty():
			continue
		var link_dirs: Array[Vector2] = []
		for j: int in r.links:
			link_dirs.append(((rooms[j] as Room).center - r.center).normalized())
		# 무더기 자리(벽가): 통로 쪽이 아니고 먼 벽 쪽일수록 먼저
		var anchors: Array[Vector2] = []
		var cands: Array = []
		for t in 24:
			var d := Vector2.from_angle(TAU * t / 24.0 + rng.randf_range(-0.1, 0.1))
			var bad := false
			for ld in link_dirs:
				if ld.dot(d) > 0.75:
					bad = true
			if bad:
				continue
			for k: float in [0.8, 0.72, 0.64]:
				var p := r.center + d * r.r * k
				if _in_room(areas, r.id, p) and _in_room(areas, r.id, p - d * 2.0):
					cands.append([d.dot(far) + rng.randf_range(0.0, 0.5), p, d])
					break
		cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		var anchor_dirs: Array[Vector2] = []
		for c: Array in cands:
			if anchors.size() >= clampi(int(r.r / 4.0), 2, 4):
				break
			var ok := true
			for q in anchors:
				if (c[1] as Vector2).distance_to(q) < 6.0:
					ok = false
			for q in taken:
				if (c[1] as Vector2).distance_to(q) < 2.4:
					ok = false
			if ok:
				anchors.append(c[1])
				anchor_dirs.append(c[2])
		# 무더기 앞 빛 웅덩이 색: 광산·묘소 등불 주황, 공방 청록 룬빛, 균열 자줏빛(map_view _pools — 세기 100+ 청록, 음수 자주)
		var pool_w: float = {"vault": 100.75, "rift": -0.8}.get(look, 0.8)
		for a_i in anchors.size():
			var ap := anchors[a_i]
			var ad := anchor_dirs[a_i]
			var front := ap - ad * 1.6
			props.append({"m": "light_pool", "at": _v(front), "pool": [3.4, pool_w]})
		var slot := 0
		for item: Array in kit:
			var model := str(item[0])
			var edge := str(item[2]) == "edge"
			var want := int(ceil(float(item[1]) * maxf(1.0, r.r / 8.0)))   # 큰 방은 그만큼 더(빈 방처럼 안 보이게)
			var br := float(item[3])
			var got := 0
			for t in 60:
				if got >= want:
					break
				var p := Vector2.INF
				var d := Vector2.ZERO
				if edge and not anchors.is_empty():
					# 무더기: 자리 둘레 벽을 따라(옆으로 ±3m, 안쪽으로 0~1.2m)
					var ai := slot % anchors.size()
					d = anchor_dirs[ai]
					var side := Vector2(-d.y, d.x)
					p = anchors[ai] + side * rng.randf_range(-2.6, 2.6) - d * rng.randf_range(0.0, 1.4)
				else:
					d = Vector2.from_angle(rng.randf_range(0.0, TAU))
					p = r.center + d * r.r * (rng.randf_range(0.66, 0.84) if edge else rng.randf_range(0.32, 0.55))
				if p.distance_to(r.center) < 2.5 or not _in_room(areas, r.id, p):
					continue
				var near_link := false
				for ld in link_dirs:
					if ld.dot((p - r.center).normalized()) > 0.8 and (p - r.center).length() > r.r * 0.4:
						near_link = true
				if near_link:
					continue
				var clash := false
				for q in taken:
					if p.distance_to(q) < (1.35 if br > 0.0 else 1.0):
						clash = true
						break
				if clash:
					continue
				var yaw := rad_to_deg(atan2(-d.x, -d.y)) + rng.randf_range(-25.0, 25.0) if edge else rng.randf_range(0.0, 360.0)
				var pr := {"m": model, "at": _v(p), "yaw": snappedf(yaw, 1.0)}
				if br > 0.0:
					pr["r"] = br
					pr["h"] = 1.4
				props.append(pr)
				taken.append(p)
				got += 1
				slot += 1
