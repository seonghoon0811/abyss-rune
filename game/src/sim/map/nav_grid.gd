class_name NavGrid
extends RefCounted
## 걷기·길 찾기의 단일 기준. 지도 모양을 칸(기본 0.5m) 격자로 굽는다.
##   raw  : 칸 중심이 걸을 수 있는 곳 안인가(모양 그대로)
##   walk : raw를 몸 반지름(clearance)만큼 깎은 것 → 몸이 벽에 박히지 않는 칸
## 모든 개체의 이동 판정·시야(line_clear)·길 찾기가 walk 하나를 본다 → 판정이 서로 어긋나지 않는다.
##
## 길 찾기: Godot 내장 AStarGrid2D(C++, 8방향, 점프 포인트 탐색) → 시야 검사로 당겨 펴기(string pulling).
## 시야: 격자 DDA(선이 지나는 칸을 빠짐없이 검사, 모서리를 스칠 때는 양옆 칸 모두 검사).
## 같은 지도는 한 번만 굽고 재사용한다(_cache). 던전처럼 판마다 새로 짓는 지도는 MapDef가 바뀌므로 다시 굽는다.

static var _cache: Dictionary = {}

var cell: float = 0.5
var clearance: float = 0.45
var origin: Vector2       ## 칸 (0, 0)의 왼쪽 위 모서리(월드 좌표)
var w: int = 0
var h: int = 0
var raw := PackedByteArray()
var walk := PackedByteArray()
var islands: int = 0       ## 시작점과 이어지지 않아 지운 걷는 칸 수(진단용)
var astar := AStarGrid2D.new()
var build_ms: int = 0


static func for_map(m: MapDef, cell_size: float, clearance_m: float) -> NavGrid:
	var key := "%s|%s|%s" % [m.id, cell_size, clearance_m]
	if _cache.has(key) and int((_cache[key] as Array)[0]) == m.get_instance_id():
		return (_cache[key] as Array)[1]
	var g := NavGrid.new()
	g.build(m, cell_size, clearance_m)
	_cache[key] = [m.get_instance_id(), g]   # 지도 id마다 가장 최근 것 하나만 둔다
	return g


func build(m: MapDef, cell_size: float, clearance_m: float) -> void:
	var t0 := Time.get_ticks_msec()
	cell = cell_size
	clearance = clearance_m
	var box := m.bounds.grow(cell * 4.0)
	origin = (box.position / cell).floor() * cell
	w = ceili((box.end.x - origin.x) / cell)
	h = ceili((box.end.y - origin.y) / cell)
	for pass_i in 3:
		raw.resize(w * h)
		raw.fill(0)
		for s in m.areas:
			_raster(s, 1)
		for b in m.blocks:
			_raster(b, 0)
		_erode()
		var before := walk.duplicate()
		islands = _keep_reachable(m.spawn)
		if islands < CUT_CELLS or not _drop_cutters(m, before):
			break
	_build_astar()
	build_ms = Time.get_ticks_msec() - t0


const CUT_CELLS := 120   ## 이만큼(약 30㎡) 넘게 잘려 나가면 꾸밈 소품이 길을 끊은 것으로 본다(집 한 채 속은 이보다 작다)

## 꾸밈 소품(soft)이 문간을 메워 방이 통째로 잘렸으면, 잘린 쪽과 남은 쪽에 함께 닿은 것을 걷어 낸다. 걷어 냈으면 true(다시 굽는다).
## 잘린 덩이는 하나씩 크기를 잰다(g1.3.301): 다 더해서 재면 집 속 작은 빈칸들이 모여 문턱을 넘는 순간 멀쩡한 막힘까지 지도 전체에서 사라졌다.
func _drop_cutters(m: MapDef, before: PackedByteArray) -> bool:
	var big := _big_islands(m, before)
	if big.is_empty():
		return false
	var drop: Array[MapShape] = []
	for b in m.blocks:
		if not b.soft:
			continue
		var box := b.bbox.grow(clearance + cell * 2.0)
		var a := cell_of(box.position)
		var z := cell_of(box.end)
		var lost := false
		var kept := false
		for y in range(maxi(a.y, 0), mini(z.y, h - 1) + 1):
			for x in range(maxi(a.x, 0), mini(z.x, w - 1) + 1):
				var i := y * w + x
				if walk[i] == 1:
					kept = true
				elif big.has(i):
					lost = true
		if lost and kept:
			drop.append(b)
	for b in drop:
		m.blocks.erase(b)
	return not drop.is_empty()


## 갈 수 있던 칸 가운데 잘려 나간 덩이 중 CUT_CELLS 이상인 것의 칸 번호. 문 막힌 집 한 채의 속은 뺀다.
func _big_islands(m: MapDef, before: PackedByteArray) -> Dictionary:
	var out := {}
	var seen := PackedByteArray()
	seen.resize(w * h)
	for start in w * h:
		if before[start] == 0 or walk[start] == 1 or seen[start] == 1:
			continue
		var part := PackedInt32Array([start])
		seen[start] = 1
		var at := 0
		while at < part.size():
			var i := part[at]
			at += 1
			var x := i % w
			for n: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if n >= 0 and n < w * h and seen[n] == 0 and before[n] == 1 and walk[n] == 0:
					seen[n] = 1
					part.append(n)
		if part.size() < CUT_CELLS:
			continue
		var lo := Vector2i(w, h)
		var hi := Vector2i.ZERO
		for i in part:
			var c := Vector2i(i % w, i / w)
			lo = lo.min(c)
			hi = hi.max(c)
		var box := Rect2(center_of(lo), Vector2(hi - lo) * cell)
		if m.blocks.any(func(b: MapShape) -> bool: return b.soft and b.body.encloses(box)):
			continue
		for i in part:
			out[i] = true
	return out


# ------------------------------------------------------------------ 문(g1.3.178)

var _sides: Dictionary = {}   ## 칸 번호 → 문으로 갈린 덩이(없으면 0 = 큰 덩이). 못 가는 목표를 처음 만났을 때 채움
var _side_n := 0
var _dead_goal: Dictionary = {}   ## 못 가는 목표 묶음(+떠난 덩이) → 갈 수 있는 가장 가까운 칸(문이 열리고 닫히면 비움)
var _gates: Dictionary = {}   ## 문 id → 닫혀 있을 때 막은 칸 번호들(열면 그대로 되돌린다)


## 문을 닫거나 연다. 격자는 문이 모두 열린 모습으로 굽고(그래야 문 너머가 '갈 수 없는 섬'으로 지워지지 않는다),
## 닫힌 문은 그 네모를 몸 반지름만큼 넓힌 칸을 막는다. 길 찾기(astar)·시야(line_clear)가 같은 칸을 본다.
func set_gate(id: String, shape: MapShape, closed: bool) -> void:
	if closed == _gates.has(id):
		return
	_dead_goal.clear()
	_sides.clear()
	if not closed:
		for i: int in _gates[id]:
			var shut := false
			for other: String in _gates:
				if other != id and (_gates[other] as PackedInt32Array).has(i):
					shut = true
			if not shut:
				walk[i] = 1
				astar.set_point_solid(Vector2i(i % w, i / w), false)
		_gates.erase(id)
		return
	var cells := PackedInt32Array()
	var box := shape.bbox.grow(clearance)
	var a := cell_of(box.position)
	var b := cell_of(box.end)
	for y in range(maxi(a.y, 0), mini(b.y, h - 1) + 1):
		for x in range(maxi(a.x, 0), mini(b.x, w - 1) + 1):
			var i := y * w + x
			if shape.sdf(center_of(Vector2i(x, y))) > -clearance and (walk[i] == 1 or _gated(i)):
				cells.append(i)
	_gates[id] = cells
	for i in cells:
		walk[i] = 0
		astar.set_point_solid(Vector2i(i % w, i / w), true)


func _gated(i: int) -> bool:
	for id: String in _gates:
		if (_gates[id] as PackedInt32Array).has(i):
			return true
	return false


# ------------------------------------------------------------------ 좌표

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / cell), floori((p.y - origin.y) / cell))


func center_of(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


func walkable_cell(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and walk[c.y * w + c.x] == 1


func walkable(p: Vector2) -> bool:
	return walkable_cell(cell_of(p))


## 몸 반지름을 빼지 않은 '모양 안'(화면·미니맵용).
func inside_raw(p: Vector2) -> bool:
	var c := cell_of(p)
	return in_grid(c) and raw[c.y * w + c.x] == 1


# ------------------------------------------------------------------ 시야

## a → b 직선이 걸을 수 있는 칸만 지나는가.
func line_clear(a: Vector2, b: Vector2) -> bool:
	var p := (a - origin) / cell
	var q := (b - origin) / cell
	var x := floori(p.x)
	var y := floori(p.y)
	var ex := floori(q.x)
	var ey := floori(q.y)
	if not _ok(x, y) or not _ok(ex, ey):
		return false
	if x == ex and y == ey:
		return true
	var d := q - p
	var sx := 1 if d.x > 0.0 else -1
	var sy := 1 if d.y > 0.0 else -1
	var tdx := absf(1.0 / d.x) if d.x != 0.0 else INF
	var tdy := absf(1.0 / d.y) if d.y != 0.0 else INF
	var tmx := (float(x + (1 if sx > 0 else 0)) - p.x) / d.x if d.x != 0.0 else INF
	var tmy := (float(y + (1 if sy > 0 else 0)) - p.y) / d.y if d.y != 0.0 else INF
	var guard := absi(ex - x) + absi(ey - y) + 2
	while (x != ex or y != ey) and guard > 0:
		guard -= 1
		if absf(tmx - tmy) < 1e-9:
			# 모서리를 정확히 지남: 양옆 칸이 하나라도 막혀 있으면 막힘(벽 틈 새기 방지).
			if not _ok(x + sx, y) or not _ok(x, y + sy):
				return false
			x += sx
			y += sy
			tmx += tdx
			tmy += tdy
			if x < 0 or y < 0 or x >= w or y >= h or walk[y * w + x] != 1:
				return false
			continue
		if tmx < tmy:
			x += sx
			tmx += tdx
		else:
			y += sy
			tmy += tdy
		# 칸 검사를 함수로 부르지 않고 그 자리에서(g1.3.179 — 적마다 매 칸 수십 번 도는 가장 뜨거운 줄)
		if x < 0 or y < 0 or x >= w or y >= h or walk[y * w + x] != 1:
			return false
	return true


# ------------------------------------------------------------------ 가까운 걸을 곳

## p가 걸을 수 없으면 max_r 안에서 가장 가까운 걸을 칸 중심. 없으면 Vector2.INF.
func nearest_walkable(p: Vector2, max_r: float) -> Vector2:
	if walkable(p):
		return p
	var c := cell_of(p)
	var rings := ceili(max_r / cell)
	var best := Vector2.INF
	var best_d := INF
	for ring in range(1, rings + 1):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if absi(dx) != ring and absi(dy) != ring:
					continue
				var cc := Vector2i(c.x + dx, c.y + dy)
				if not walkable_cell(cc):
					continue
				var cp := center_of(cc)
				var dd := cp.distance_squared_to(p)
				if dd < best_d:
					best_d = dd
					best = cp
		if best_d < INF:
			# 다음 고리에 더 가까운 칸이 있을 수 있는 경우(대각선)만 한 고리 더 본다.
			if sqrt(best_d) <= float(ring) * cell:
				break
	if best_d > max_r * max_r:
		return Vector2.INF
	return best


## 목표점 정하기(디아블로·로아식): 걸을 곳이면 그대로, 가까우면(snap) 붙이고,
## 깊은 곳(벽 너머·허공)을 누르면 커서 → 출발점 방향으로 되짚어 처음 만나는 걸을 곳.
func resolve_target(target: Vector2, from: Vector2, snap: float) -> Vector2:
	var near := nearest_walkable(target, snap)
	if near != Vector2.INF:
		return near
	var d := from - target
	var dist := d.length()
	if dist < 0.001:
		return Vector2.INF
	var dir := d / dist
	var t := 0.0
	while t < dist:
		var q := target + dir * t
		if walkable(q):
			return q
		t += cell
	# 출발점까지 다 막힘(벽·허공 가장자리에 붙어 서서 바깥을 누름) → 제자리. 예전엔 INF라 누르고 있어도
	# 아무 일도 안 일어났다(g1.3.113 이동 점검에서 찾음) — 제자리를 돌려주면 플레이어가 벽을 따라 미끄러질 곳을 고른다.
	return from if walkable(from) else Vector2.INF


# ------------------------------------------------------------------ 길 찾기

## a → b 길(a 제외, 마지막 = b). 못 가면 가장 가까이 가는 길(부분 길). 아예 없으면 빈 목록.
func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if line_clear(a, b):
		out.append(b)
		return out
	var ca := cell_of(a)
	if not walkable_cell(ca):
		var na := nearest_walkable(a, 2.0)
		if na == Vector2.INF:
			return out
		ca = cell_of(na)
	var cb := cell_of(b)
	if not walkable_cell(cb):
		# 막힌 칸(물건 위·벽 속)이 목표면 가장 가까운 걷는 칸으로(g1.3.273): 그대로 두면 엔진이 갈 수 있는 온 땅을 다 뒤져
		# 한 번에 30ms가 넘었고, 막힌 데 선 적을 누르면 매 칸 되풀이돼 화면이 초당 20장으로 떨어졌다.
		var nb := nearest_walkable(b, 6.0)
		if nb == Vector2.INF:
			return out
		cb = cell_of(nb)
		if cb == ca:
			return out
	# 닫힌 문 너머처럼 지금은 못 가는 목표(1m 묶음)는 한 번만 끝까지 뒤지고, 그때 닿은 끝자리를 기억해 다음부터 그리로 간다.
	# 문 이쪽과 저쪽은 닿는 끝자리가 다르므로 떠난 쪽(_side)도 함께 기억한다.
	var far := _side_of(ca) != _side_of(cb)
	var key := Vector3i(cb.x >> 2, cb.y >> 2, _side_of(ca))
	if far and _dead_goal.has(key):
		cb = _dead_goal[key]
		if cb == ca:
			return out
	var ids := astar.get_id_path(ca, cb, true)
	if ids.size() > 0 and ids[ids.size() - 1] != cb:
		if not far:
			_split_sides(ca, cb)
			key.z = _side_of(ca)
		_dead_goal[key] = ids[ids.size() - 1]
	if ids.size() < 2:
		return out
	var pts := PackedVector2Array()
	# 곧게 이어지는 칸은 건너뛰고 꺾이는 칸만(g1.3.179): 당겨 펴기가 칸 수의 제곱으로 느려지던 것 — 격자가 0.25m라 긴 길은 수백 칸
	var last := ids.size() - 1
	for i in range(1, ids.size()):
		if i == last or ids[i + 1] - ids[i] != ids[i] - ids[i - 1]:
			pts.append(center_of(ids[i]))
	var reached_goal := ids[ids.size() - 1] == cb
	if reached_goal and walkable(b) and cell_of(b) == cb:
		pts[pts.size() - 1] = b
	return _pull(a, pts)


func _side_of(c: Vector2i) -> int:
	return int(_sides.get(c.y * w + c.x, 0))


## 서로 못 가는 두 칸에서 번갈아 번져 먼저 다 찬 쪽(문 뒤 작은 방)을 한 덩이로 적어 둔다.
func _split_sides(ca: Vector2i, cb: Vector2i) -> void:
	var seen: Array[Dictionary] = [{ca.y * w + ca.x: true}, {cb.y * w + cb.x: true}]
	var open: Array[PackedInt32Array] = [PackedInt32Array([ca.y * w + ca.x]), PackedInt32Array([cb.y * w + cb.x])]
	while true:
		for k in 2:
			var next := PackedInt32Array()
			for i in open[k]:
				for n: int in [i - 1, i + 1, i - w, i + w]:
					if n >= 0 and n < walk.size() and walk[n] == 1 and not seen[k].has(n):
						seen[k][n] = true
						next.append(n)
			open[k] = next
			if next.is_empty():
				_side_n += 1
				for i: int in seen[k]:
					_sides[i] = _side_n
				return


## a에서 b까지 실제로 걷는 길이(m). 닿는 길이 없으면 -1.
func path_length(a: Vector2, b: Vector2) -> float:
	var pts := find_path(a, b)
	if pts.is_empty() or pts[pts.size() - 1].distance_to(b) > 1.0:
		return -1.0
	var sum := 0.0
	var at := a
	for p in pts:
		sum += at.distance_to(p)
		at = p
	return sum


## 당겨 펴기: 앞에서부터 보이는 가장 먼 점으로 건너뛴다.
func _pull(start: Vector2, pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var anchor := start
	var i := 0
	var n := pts.size()
	while i < n:
		var j := i
		while j + 1 < n and line_clear(anchor, pts[j + 1]):
			j += 1
		out.append(pts[j])
		anchor = pts[j]
		i = j + 1
	return out


# ------------------------------------------------------------------ 굽기

func _ok(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h and walk[y * w + x] == 1


func _raster(s: MapShape, value: int) -> void:
	var sp := s.spans(origin, cell, 0.5, w, h)   # 칸 가운데가 모양 안인 칸(줄 구간)
	for k in range(0, sp.size(), 3):
		var row := sp[k] * w
		for x in range(sp[k + 1], sp[k + 2] + 1):
			raw[row + x] = value


func _erode() -> void:
	var offsets: Array[Vector2i] = []
	var k := ceili(clearance / cell)
	# g1.3.195(성훈 님 「솥 근처 가지도 못해」): 예전 clearance + 칸 대각 반(0.71칸)이라 몸 반지름 0.4에 0.18m가 더 붙어
	# 막힌 칸 가운데에서 0.58m까지 못 갔다(보이는 가장자리에서 평균 1.13m 떨어져 멈춤) → 0.3칸만 더함(평균 0.87m).
	var limit := clearance + cell * 0.3
	for dy in range(-k, k + 1):
		for dx in range(-k, k + 1):
			if (dx != 0 or dy != 0) and Vector2(dx, dy).length() * cell <= limit:
				offsets.append(Vector2i(dx, dy))
	walk.resize(w * h)
	walk.fill(0)
	for y in range(k, h - k):
		for x in range(k, w - k):
			if raw[y * w + x] == 0:
				continue
			var ok := 1
			for o in offsets:
				if raw[(y + o.y) * w + x + o.x] == 0:
					ok = 0
					break
			walk[y * w + x] = ok


## 시작점에서 이어진 칸만 걷는 곳으로 남긴다(8방향, 모서리 뚫기 금지 = 길 찾기와 같은 규칙).
## 소품·벽 사이에 갇힌 작은 빈 땅(섬)은 갈 수 없는데 걷는 곳으로 남으면, 그리로 누르거나 적이 거기 서면
## 길 찾기가 실패한다 → 막힌 칸으로 바꿔 '걷는 곳 = 갈 수 있는 곳'을 지킨다. 칸 수에 비례(한 번 훑기). 지운 칸 수를 돌려준다.
func _keep_reachable(from: Vector2) -> int:
	var sp := nearest_walkable(from, 6.0)
	if sp == Vector2.INF:
		return 0
	var start := cell_of(sp)
	# 깎기(_erode)가 격자 테두리 k칸을 늘 막아 두므로 걷는 칸의 이웃은 언제나 격자 안 → 경계 검사 없이 번호로 바로 읽는다.
	var orth := PackedInt32Array([1, -1, w, -w])
	var seen := PackedByteArray()
	seen.resize(w * h)
	var queue := PackedInt32Array()
	queue.resize(w * h)
	var tail := 1
	queue[0] = start.y * w + start.x
	seen[queue[0]] = 1
	var head := 0
	while head < tail:
		var i := queue[head]
		head += 1
		for o in orth:
			var ni := i + o
			if walk[ni] == 1 and seen[ni] == 0:
				seen[ni] = 1
				queue[tail] = ni
				tail += 1
		# 대각선: 양 옆 두 칸이 모두 걸을 수 있을 때만
		for dx: int in [1, -1]:
			if walk[i + dx] == 0:
				continue
			for dy: int in [w, -w]:
				var ni := i + dx + dy
				if walk[i + dy] == 1 and walk[ni] == 1 and seen[ni] == 0:
					seen[ni] = 1
					queue[tail] = ni
					tail += 1
	var removed := 0
	for i in w * h:
		if walk[i] == 1 and seen[i] == 0:
			walk[i] = 0
			removed += 1
	return removed


func _build_astar() -> void:
	astar.region = Rect2i(0, 0, w, h)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	# 건너뛰기(점프) 끔(g1.3.273): 켜 두면 가끔 길 찾기가 끝나지 않아 게임이 통째로 멈췄다(첫 1시간 봇이 찾음, 엔진 안쪽 문제).
	# 들판에서 재니 끈 쪽이 오히려 세 배 빠르다(길 찾기 한 번 평균 약 4.5ms → 1.3ms, 가장 느린 것 156 → 43ms).
	astar.jumping_enabled = false
	astar.update()
	for y in h:
		for x in w:
			if walk[y * w + x] == 0:
				astar.set_point_solid(Vector2i(x, y), true)
