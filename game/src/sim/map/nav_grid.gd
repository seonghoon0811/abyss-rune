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
const KEEP := 6   ## 들고 있을 격자 수(g1.3.340). 지도마다 60~140MB라 다니는 대로 다 쥐면 스무 곳쯤에 2GB가 넘는다 → 가장 오래 안 쓴 것부터 놓는다

var cell: float = 0.5
var clearance: float = 0.45
var origin: Vector2       ## 칸 (0, 0)의 왼쪽 위 모서리(월드 좌표)
var w: int = 0
var h: int = 0
var raw := PackedByteArray()
var walk := PackedByteArray()
var islands: int = 0       ## 시작점과 이어지지 않아 지운 걷는 칸 수(진단용)
var astar := AStarGrid2D.new()   ## 작은 지도는 온 격자, 큰 들판(big)은 걷는 자리 둘레 창(WIN_CELLS칸 네모) 하나
var big := false
var build_ms: int = 0
var _print: int = 0         ## 굽기 전 지도 모양의 지문(굽는 동안 길을 끊은 꾸밈이 빠질 수 있어 먼저 적는다)


static func for_map(m: MapDef, cell_size: float, clearance_m: float) -> NavGrid:
	var key := "%s|%s|%s" % [m.id, cell_size, clearance_m]
	if _cache.has(key) and int((_cache[key] as Array)[0]) == m.get_instance_id():
		var hit: Array = _cache[key]
		_keep(key, hit)
		return hit[1]
	var g := NavGrid.new()
	g.build(m, cell_size, clearance_m)
	_keep(key, [m.get_instance_id(), g])   # 지도 id마다 가장 최근 것 하나만 둔다
	return g


## 가장 최근 것으로 맨 뒤에 두고, 넘치면 맨 앞(가장 오래된 것)을 놓는다.
static func _keep(key: String, v: Array) -> void:
	_cache.erase(key)
	_cache[key] = v
	while _cache.size() > KEEP:
		_cache.erase(_cache.keys()[0])


## 뒤에서 구워 둔 격자를 넣는다(다음 for_map이 그대로 쓴다).
static func adopt(m: MapDef, g: NavGrid) -> void:
	_keep("%s|%s|%s" % [m.id, g.cell, g.clearance], [m.get_instance_id(), g])


func build(m: MapDef, cell_size: float, clearance_m: float) -> void:
	var t0 := Time.get_ticks_msec()
	cell = cell_size
	clearance = clearance_m
	var box := m.bounds.grow(cell * 4.0)
	origin = (box.position / cell).floor() * cell
	w = ceili((box.end.x - origin.x) / cell)
	h = ceili((box.end.y - origin.y) / cell)
	_print = _print_of(m)
	if not _load_baked(m):
		_bake(m)
	_build_astar()
	build_ms = Time.get_ticks_msec() - t0


func _bake(m: MapDef) -> void:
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


# ------------------------------------------------------------------ 미리 구운 격자
# 큰 들판 한 장은 굽는 데만 5~15초라, 지도 도구를 돌린 뒤 tests/bake_nav.gd로 구워 둔 파일을 읽는다.
# 파일에는 지도 모양의 지문이 들어 있어 지도가 바뀌었는데 안 구웠으면 쓰지 않고 그 자리에서 굽는다(느릴 뿐 틀리지 않는다).
# 두 격자(raw 위, walk 아래)를 회색 그림 한 장으로 붙여 무손실 WebP로 둔다: 그냥 압축한 것의 1/4 크기이고 값은 한 칸도 안 바뀐다.

const BAKED_DIR := "res://data/nav/"
const BAKED_AREA := 90000.0   ## 이보다 넓은(㎡, 상자) 지도만 미리 굽는다


static func baked_path(m: MapDef) -> String:
	return BAKED_DIR + m.id + ".bin"


## 걷는 곳을 정하는 것 전부(모양·시작점·칸·몸 크기)의 지문.
func _print_of(m: MapDef) -> int:
	var v: Array = [2, w, h, origin, cell, clearance, m.spawn]
	for list: Array in [m.areas, m.blocks]:
		for s: MapShape in list:
			v.append([s.kind, s.center, s.r, s.r0, s.rmin, s.rmax, s.half_w, s.pts])
	return hash(v)


## 이 격자를 구운 지도 모양의 지문(작은 지도 그림이 같은 지도인지 볼 때).
func shape_print() -> int:
	return _print


func _load_baked(m: MapDef) -> bool:
	if m.bounds.get_area() < BAKED_AREA or not FileAccess.file_exists(baked_path(m)):
		return false
	var f := FileAccess.open(baked_path(m), FileAccess.READ)
	if f == null or f.get_64() != _print:
		return false
	var found := f.get_32()
	var im := Image.new()
	if im.load_webp_from_buffer(f.get_buffer(f.get_length() - f.get_position())) != OK or im.get_size() != Vector2i(w, h * 2):
		return false
	im.convert(Image.FORMAT_L8)
	var px := im.get_data()
	raw = px.slice(0, w * h)
	walk = px.slice(w * h)
	islands = found
	return true


func save_baked(m: MapDef) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BAKED_DIR))
	var f := FileAccess.open(baked_path(m), FileAccess.WRITE)
	f.store_64(_print)
	f.store_32(islands)
	f.store_buffer(Image.create_from_data(w, h * 2, false, Image.FORMAT_L8, raw + walk).save_webp_to_buffer(false))
	f.close()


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
				_solid(i, false)
		_gates.erase(id)
		_recoarse(shape)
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
	for i in cells:
		walk[i] = 0
		_solid(i, true)
	# 닫힌 것과 담 사이에 혼자 남은 칸은 같이 막는다(설 수는 있는데 나올 수 없는 칸)
	for y in range(maxi(a.y - 1, 1), mini(b.y + 1, h - 2) + 1):
		for x in range(maxi(a.x - 1, 1), mini(b.x + 1, w - 2) + 1):
			var i := y * w + x
			if walk[i] == 1 and walk[i - 1] == 0 and walk[i + 1] == 0 and walk[i - w] == 0 and walk[i + w] == 0:
				cells.append(i)
				walk[i] = 0
				_solid(i, true)
	_gates[id] = cells
	_recoarse(shape)


## 문이 여닫힌 자리의 묶음을 다시 잰다.
func _recoarse(shape: MapShape) -> void:
	if big:
		var box := shape.bbox.grow(clearance)
		var a := cell_of(box.position) / COARSE
		_mark_coarse(Rect2i(a, cell_of(box.end) / COARSE - a + Vector2i.ONE).intersection(_coarse.region))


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


## target 쪽으로 from에서 곧게 갈 수 있는 가장 먼 자리(막힌 것 바로 앞). 한 걸음도 못 가면 INF.
func front_of(target: Vector2, from: Vector2) -> Vector2:
	var d := target - from
	var n := int(d.length() / cell)
	var best := Vector2.INF
	for i in range(1, n + 1):
		var q := from + d * (float(i) / n)
		if not line_clear(from, q):
			break
		best = q
	return best


# ------------------------------------------------------------------ 길 찾기

## a → b 길(a 제외, 마지막 = b). 못 가면 가장 가까이 가는 길(부분 길). 아예 없으면 빈 목록.
## need = 앞에서부터 이만큼(m)만 알면 될 때(먼 할 일 쪽으로 흐르는 빛길) — 큰 들판에서 나머지는 짓지 않는다.
func find_path(a: Vector2, b: Vector2, need := INF) -> PackedVector2Array:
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
		var nb := resolve_target(b, a, 6.0)   # 넓은 강·둔덕 한가운데면 내 쪽으로 되짚은 곳(큰 들판에서 22초 멈추던 것)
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
	var ids: Array[Vector2i] = []
	var span := (ca - cb).abs()
	if not big or (maxi(span.x, span.y) < FAR_CELLS and _fits_window(ca, cb)):
		ids = _window(ca, cb).get_id_path(ca, cb, true)
	if big and (ids.is_empty() or ids[ids.size() - 1] != cb):
		ids = _far_path(ca, cb, need)   # 멀거나 창 밖으로 돌아가는 길
		if need < INF:
			return _pull(a, _corners(ids)) if ids.size() > 1 else out
	if ids.size() > 0 and ids[ids.size() - 1] != cb:
		if not far:
			far = _split_sides(ca, cb)
			key.z = _side_of(ca)
		if far:
			_dead_goal[key] = ids[ids.size() - 1]
	if ids.size() < 2:
		return out
	var pts := _corners(ids)
	var reached_goal := ids[ids.size() - 1] == cb
	if reached_goal and walkable(b) and cell_of(b) == cb:
		pts[pts.size() - 1] = b
	return _pull(a, pts)


## 곧게 이어지는 칸은 건너뛰고 꺾이는 칸만(g1.3.179): 당겨 펴기가 칸 수의 제곱으로 느려지던 것 — 격자가 0.25m라 긴 길은 수백 칸
func _corners(ids: Array[Vector2i]) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var last := ids.size() - 1
	for i in range(1, ids.size()):
		if i == last or ids[i + 1] - ids[i] != ids[i] - ids[i - 1]:
			pts.append(center_of(ids[i]))
	return pts


func _side_of(c: Vector2i) -> int:
	return int(_sides.get(c.y * w + c.x, 0))


## 서로 못 가는 두 칸에서 번갈아 번져 먼저 다 찬 쪽(문 뒤 작은 방)을 한 덩이로 적어 둔다. 알고 보니 이어져 있으면 false.
## 걷는 칸은 본디 모두 이어져 있으므로(_keep_reachable) 닫힌 문이 없으면 볼 것도 없다.
func _split_sides(ca: Vector2i, cb: Vector2i) -> bool:
	if _gates.is_empty():
		return false
	var seen: Array[Dictionary] = [{ca.y * w + ca.x: true}, {cb.y * w + cb.x: true}]
	var open: Array[PackedInt32Array] = [PackedInt32Array([ca.y * w + ca.x]), PackedInt32Array([cb.y * w + cb.x])]
	while true:
		for k in 2:
			var next := PackedInt32Array()
			for i in open[k]:
				for n: int in [i - 1, i + 1, i - w, i + w]:
					if n >= 0 and n < walk.size() and walk[n] == 1 and not seen[k].has(n):
						if seen[1 - k].has(n):
							return false
						seen[k][n] = true
						next.append(n)
			open[k] = next
			if next.is_empty():
				_side_n += 1
				for i: int in seen[k]:
					_sides[i] = _side_n
				return true
	return false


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
	big = w * h > BIG_CELLS
	if big:
		_fill_coarse()
		astar.region = Rect2i()   # 첫 길 찾기 때 그 자리 둘레로 만든다
	else:
		_fill(astar, Rect2i(0, 0, w, h))


## 엔진 길 찾기 격자는 칸마다 약 70바이트라 큰 들판 한 장(3,346×1,682칸)에 387MB가 들었다 → 큰 지도는 걷는 자리 둘레
## 160m 네모 창만 만들고(약 14ms, 24MB 안쪽), 창 끝에 가까워지면 그 자리 가운데로 다시 만든다.
const BIG_CELLS := 1500000
const WIN_CELLS := 640
const WIN_EDGE := 56        ## 창 끝까지 이만큼 남으면 옮긴다(14m)
## 먼 길은 두 번에 나눠 찾는다: 2m 묶음의 성긴 격자로 큰 줄기를 고르고, 그 줄기를 토막 내어 창 안에서 촘촘히 잇는다.
## (촘촘한 칸만으로 750m를 찾으면 한 번에 8.7초가 걸려, 먼 부탁의 빛길이 흐를 때 게임이 멈췄다.)
const FAR_CELLS := WIN_CELLS - WIN_EDGE * 2   ## 창 하나에 두 끝이 넉넉히 안 들어가는 거리(132m)부터 성긴 격자로
const COARSE := 8           ## 묶음 한 변의 칸 수
const LEG := 24             ## 토막 하나의 묶음 수(48m)
var _coarse: AStarGrid2D


## 성긴 줄기가 창 안에 드나. 담 너머 12m의 적처럼 곧은 거리는 짧아도 멀리 돌아가야 하면, 창 안을 통째로 뒤진 끝에 못 찾고
## 한 번에 50~80ms가 걸렸다(g1.3.402, ash_02) → 그런 길은 처음부터 줄기를 따라 잇는다(_far_path).
func _fits_window(ca: Vector2i, cb: Vector2i) -> bool:
	var half := WIN_CELLS / 2 - COARSE
	var mid := (ca + cb) / 2
	for b: Vector2i in _coarse.get_id_path(ca / COARSE, cb / COARSE, true):
		var off := (b * COARSE - mid).abs()
		if maxi(off.x, off.y) > half:
			return false
	return true


func _window(ca: Vector2i, cb: Vector2i) -> AStarGrid2D:
	if big and not (_roomy(astar.region, ca) and _roomy(astar.region, cb)):
		var span := (ca - cb).abs()
		var c := ca if maxi(span.x, span.y) < WIN_CELLS / 2 - WIN_EDGE else (ca + cb) / 2
		_center(c)
	return astar


func _center(c: Vector2i) -> void:
	_fill(astar, Rect2i(c - Vector2i.ONE * (WIN_CELLS / 2), Vector2i.ONE * WIN_CELLS).intersection(Rect2i(0, 0, w, h)))


## 성긴 격자로 고른 줄기를 따라 이은 촘촘한 칸 길. 못 가는 목표면 줄기가 닿은 데까지.
## 줄기가 얇은 담을 뚫고 갔으면(묶음 경계에 걸친 담) 그 담 둘레를 비싸게 매기고 다시 고른다. 매긴 값은 남아서 다음부터 바로 맞다.
func _far_path(ca: Vector2i, cb: Vector2i, need: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var from := _open_block(ca)
	var to := _open_block(cb)
	for i in 8:
		out = [ca]
		if _follow(out, _coarse.get_id_path(from, to, true), cb, need):
			break
	return out


## 칸 c가 든 묶음. 좁은 틈이라 짚은 열여섯 곳이 다 막혀 '막힘'으로 적힌 묶음이면 둘레에서 촘촘한 길로 이어진 가장 가까운 열린 묶음
## (g1.3.356: 그런 틈에 서면 먼 길을 통째로 못 찾았다).
func _open_block(c: Vector2i) -> Vector2i:
	var b := c / COARSE
	if not _coarse.is_point_solid(b):
		return b
	var near: Array[Vector2i] = []
	for y in range(-2, 3):
		for x in range(-2, 3):
			var n := b + Vector2i(x, y)
			if _coarse.region.has_point(n) and not _coarse.is_point_solid(n):
				near.append(n)
	near.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return (p - b).length_squared() < (q - b).length_squared())
	for n in near:
		var goal := _open_cell(n)
		var way := _window(c, goal).get_id_path(c, goal, true)
		if way.size() < COARSE * 6 and not way.is_empty() and way[way.size() - 1] == goal:
			return n
	return b


## 줄기를 토막 내어 촘촘한 길로 이어 out에 붙인다. 이어지지 않는 토막을 만나면 그 자리를 비싸게 매기고 false.
func _follow(out: Array[Vector2i], line: Array[Vector2i], cb: Vector2i, need: float) -> bool:
	if line.is_empty():
		return true
	var tip := (line[line.size() - 1] - cb / COARSE).abs()
	var last := line.size() - 1
	var left := need / cell
	var k0 := 0
	while k0 < last or last == 0:
		var k1 := k0 + LEG if k0 + LEG * 3 / 2 < last else last
		var goal := cb if k1 == last and maxi(tip.x, tip.y) <= 2 else _open_cell(line[k1])
		var at: Vector2i = out[out.size() - 1]
		var leg := _window(at, goal).get_id_path(at, goal, true)
		if leg.is_empty() or leg[leg.size() - 1] != goal:   # 창 가장자리에 걸려 돌아갈 길이 안 보였을 수 있다 → 두 자리 가운데로 옮겨 한 번 더
			_center((at + goal) / 2)
			leg = astar.get_id_path(at, goal, true)
		if leg.is_empty() or leg[leg.size() - 1] != goal:
			if _blame(line, k0, k1):
				return false
		if leg.size() > 1:
			out.append_array(leg.slice(1))
			left -= leg.size()
		if left <= 0.0 or last == 0:
			break
		k0 = k1
	return true


## 줄기의 k0~k1 가운데 담을 뚫은 곳을 찾아 그 둘레 6m의 담 곁 묶음을 비싸게 매긴다. 못 찾으면 false.
func _blame(line: Array[Vector2i], k0: int, k1: int) -> bool:
	for k in range(k0, k1):
		var a := _open_cell(line[k])
		var b := _open_cell(line[k + 1])
		if line_clear(center_of(a), center_of(b)):
			continue
		var way := astar.get_id_path(a, b, true)
		if way.size() < COARSE * 5 and not way.is_empty() and way[way.size() - 1] == b:
			continue
		var hit := false
		for y in range(-3, 5):
			for x in range(-3, 5):
				var c := line[k] + Vector2i(x, y)
				if _coarse.region.has_point(c) and _coarse.get_point_weight_scale(c) < 1000.0 and _count(c) < 16:
					_coarse.set_point_weight_scale(c, 1000.0)
					hit = true
		return hit
	return false


## 묶음 가운데에서 가장 가까운 걷는 칸.
func _open_cell(b: Vector2i) -> Vector2i:
	var mid := b * COARSE + Vector2i.ONE * (COARSE / 2)
	var best := mid
	var bd := INF
	for y in range(b.y * COARSE, mini((b.y + 1) * COARSE, h)):
		for x in range(b.x * COARSE, mini((b.x + 1) * COARSE, w)):
			var d := (Vector2i(x, y) - mid).length_squared()
			if walk[y * w + x] == 1 and d < bd:
				bd = d
				best = Vector2i(x, y)
	return best


func _fill_coarse() -> void:
	_coarse = AStarGrid2D.new()
	_coarse.region = Rect2i(0, 0, ceili(float(w) / COARSE), ceili(float(h) / COARSE))
	_coarse.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS   # 좁은 길이 묶음 모서리로 지나갈 수 있다
	_coarse.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_coarse.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_coarse.update()
	_mark_coarse(_coarse.region)


## 묶음 하나에서 열여섯 곳을 짚어 걷는 데가 몇인가.
func _count(b: Vector2i) -> int:
	var n := 0
	for y in range(b.y * COARSE + 1, mini((b.y + 1) * COARSE, h), 2):
		var i := y * w + b.x * COARSE + 1
		var end := mini((b.x + 1) * COARSE, w) + y * w
		while i < end:
			n += walk[i]
			i += 2
	return n


## 묶음마다 열여섯 곳을 짚어 본다: 걷는 데가 없으면 막힘, 좁으면 값을 비싸게(넓은 길을 먼저 고르게).
func _mark_coarse(r: Rect2i) -> void:
	for by in range(r.position.y, r.end.y):
		for bx in range(r.position.x, r.end.x):
			var c := Vector2i(bx, by)
			var n := _count(c)
			_coarse.set_point_solid(c, n < 1)
			# 겨우 열린 묶음은 담을 사이에 둔 두 자락일 수 있다 → 멀리 돌더라도 제 길을 고르게 아주 비싸게
			_coarse.set_point_weight_scale(c, 100.0 if n < 5 else 1.0 + maxi(12 - n, 0) * 0.25)


## 칸 c가 창 r 안쪽 넉넉한 자리인가(지도 끝과 맞닿은 창 끝은 더 갈 데가 없으니 괜찮다).
func _roomy(r: Rect2i, c: Vector2i) -> bool:
	return r.has_point(c) and (c.x - r.position.x >= WIN_EDGE or r.position.x == 0) and (c.y - r.position.y >= WIN_EDGE or r.position.y == 0) \
			and (r.end.x - c.x > WIN_EDGE or r.end.x == w) and (r.end.y - c.y > WIN_EDGE or r.end.y == h)


func _solid(i: int, on: bool) -> void:
	var c := Vector2i(i % w, i / w)
	if astar.region.has_point(c):
		astar.set_point_solid(c, on)


func _fill(g: AStarGrid2D, r: Rect2i) -> void:
	g.region = r
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	# 건너뛰기(점프) 끔(g1.3.273): 켜 두면 가끔 길 찾기가 끝나지 않아 게임이 통째로 멈췄다(첫 1시간 봇이 찾음, 엔진 안쪽 문제).
	# 들판에서 재니 끈 쪽이 오히려 세 배 빠르다(길 찾기 한 번 평균 약 4.5ms → 1.3ms, 가장 느린 것 156 → 43ms).
	g.jumping_enabled = false
	g.update()
	# 막힌 칸을 줄 구간으로 한꺼번에(칸마다 부르면 큰 들판에서 1초 넘게 걸린다)
	for y in range(r.position.y, r.end.y):
		var row := y * w
		var x := walk.find(0, row + r.position.x) - row
		while x >= 0 and x < r.end.x:
			var open := walk.find(1, row + x)
			var end := r.end.x if open < 0 else mini(open - row, r.end.x)
			g.fill_solid_region(Rect2i(x, y, end - x, 1), true)
			if end >= r.end.x:
				break
			x = walk.find(0, row + end) - row
