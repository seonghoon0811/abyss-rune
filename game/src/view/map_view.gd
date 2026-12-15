class_name MapView
extends Node3D
## 지도(MapDef) → 3D 장면. 규칙은 바꾸지 않고 모양·look만 읽어 그린다.
##  바닥: look별 질감 재질(EnvKit) + 24m 조각(화면 밖 조각은 안 그림)
##  가장자리: 걷는 곳에서 떨어진 거리(거리장)에 따라 바위 띠 → 바위·그루터기 → 마른 숲. MultiMesh를 조각별로 묶는다
##  가림 방지: 카메라 쪽(남쪽) 가장자리는 낮은 것만 → 캐릭터가 바위·나무 뒤에 숨지 않음(Q2 northGap 규칙)
##  랜드마크·표식: 돌 질감 기본 도형 + 모델(화로·상자) + 불빛
## 무작위 배치는 연출 난수(지도 id로 시드)만 쓴다 → 규칙 결과와 무관, 매번 같은 모양.

## look → 바닥 높이. 겹치는 바닥끼리 깜빡이지 않게 층을 나눈다.
const LOOKS := {
	"grass": 0.00, "farm": 0.004, "stone": 0.012, "ash": 0.002, "trail": 0.02, "road": 0.03, "crypt": 0.0,
}
const DIST_CELL := 2.0          ## 가장자리 거리장 칸 크기(m)
const DIST_MAX := 18.0          ## 이 거리까지 꾸민다
const ROCKS_LO := ["rock_dark_a_lo", "rock_dark_b_lo", "rock_grey_lo"]
const TREES := ["dead_tree_a", "dead_tree_b", "dead_tree_c"]

var map: MapDef
var nav: NavGrid
var kit := EnvKit.new()
var cam_dir := Vector2(0, 1)   ## 땅 위에서 본 '카메라 쪽' 방향(지도 좌표, y = 남쪽). 카메라 yaw로 정한다
var _vr := RandomNumberGenerator.new()
var _dist := PackedFloat32Array()   ## 바깥 칸 → 가장 가까운 걷는 곳까지 거리(m)
var _dist_origin := Vector2.ZERO
var _dist_w := 0
var _dist_h := 0
var _batches: Dictionary = {}        ## "모델|cx|cy" → Array[Transform3D]


func build(m: MapDef, grid: NavGrid) -> void:
	map = m
	nav = grid
	_vr.seed = hash(m.id)
	for c in get_children():
		remove_child(c)  # 바로 떼어 내야 새 불빛 목록에 옛 불빛이 섞이지 않는다
		c.queue_free()
	_batches.clear()
	_build_void()
	if map.kind == "dungeon":
		_build_dungeon_shell()
	else:
		_build_ground()
	_build_distance()
	_build_edges()
	_build_blocks()
	_build_landmarks()
	_build_markers()
	_flush_batches()


# ------------------------------------------------------------------ 바닥

func _build_void() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = map.bounds.size + Vector2(2.0, 2.0) * (DIST_MAX + 30.0)
	mesh.subdivide_width = 8
	mesh.subdivide_depth = 8
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(map.bounds.get_center().x, -0.04, map.bounds.get_center().y)
	if map.kind == "field":
		mi.material_override = kit.ground("outer")
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.02, 0.02, 0.025)
		mat.roughness = 1.0
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 바닥은 look별 + CHUNK m 조각별로 나눠 만든다: 화면 밖 조각은 그리지 않고(시야 잘라내기),
## 불빛도 닿는 조각만 다시 그리게 된다(큰 한 덩어리면 불빛마다 지도 전체를 다시 그림).
const CHUNK := 24.0
## 필드 바닥 격자(m)와 모양 밖으로 늘리는 폭(m). 가장자리는 이 폭 안에서 잡음으로 잘린다(ground.gdshader).
const GROUND_CELL := 1.0
const GROUND_BLUR := 2


## 필드 바닥(g1.1.4): look마다 격자점에 '그 모양 안인가'(0/1)를 굽고 두 번 흐리게 해 0~1 값을 만든 뒤
## 값이 조금이라도 있는 칸만 사각형으로 깔고 값을 꼭짓점 색에 넣는다. 셰이더가 값 + 잡음으로 잘라 내서
## 다각형 모서리 직선(경계선)이 사라지고 바닥끼리 들쭉날쭉 섞인다.
func _build_ground() -> void:
	var box := map.bounds.grow(6.0)
	var org := (box.position / GROUND_CELL).floor() * GROUND_CELL
	var gw := ceili((box.end.x - org.x) / GROUND_CELL) + 1
	var gh := ceili((box.end.y - org.y) / GROUND_CELL) + 1
	var masks: Dictionary = {}   ## look → PackedFloat32Array(gw*gh)
	var spans: Dictionary = {}   ## look → Rect2i(닿은 격자 범위)
	for s in map.areas:
		if not masks.has(s.look):
			var arr := PackedFloat32Array()
			arr.resize(gw * gh)
			masks[s.look] = arr
		var mk: PackedFloat32Array = masks[s.look]
		var x0 := clampi(floori((s.bbox.position.x - org.x) / GROUND_CELL), 0, gw - 1)
		var x1 := clampi(ceili((s.bbox.end.x - org.x) / GROUND_CELL), 0, gw - 1)
		var y0 := clampi(floori((s.bbox.position.y - org.y) / GROUND_CELL), 0, gh - 1)
		var y1 := clampi(ceili((s.bbox.end.y - org.y) / GROUND_CELL), 0, gh - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				if s.contains(org + Vector2(x, y) * GROUND_CELL):
					mk[y * gw + x] = 1.0
		var r := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
		spans[s.look] = r if not spans.has(s.look) else (spans[s.look] as Rect2i).merge(r)
	var pad := GROUND_BLUR * 2 + 2
	for look_name: String in masks:
		var span := (spans[look_name] as Rect2i).grow(pad).intersection(Rect2i(0, 0, gw, gh))
		var mk: PackedFloat32Array = masks[look_name]
		for _pass in 2:
			_blur_span(mk, gw, span, GROUND_BLUR)
		_emit_ground(look_name, mk, gw, span, org)


## 범위 안만 가로·세로 상자 흐림(미끄러지는 합으로 칸마다 일정한 비용).
func _blur_span(v: PackedFloat32Array, gw: int, span: Rect2i, r: int) -> void:
	var tmp := v.duplicate()
	var k := 1.0 / float(2 * r + 1)
	var x0 := span.position.x
	var x1 := span.end.x - 1
	var y0 := span.position.y
	var y1 := span.end.y - 1
	for y in range(y0, y1 + 1):
		var row := y * gw
		var acc := 0.0
		for d in range(-r, r + 1):
			acc += v[row + clampi(x0 + d, x0, x1)]
		for x in range(x0, x1 + 1):
			tmp[row + x] = acc * k
			acc += v[row + clampi(x + r + 1, x0, x1)] - v[row + clampi(x - r, x0, x1)]
	for x in range(x0, x1 + 1):
		var acc := 0.0
		for d in range(-r, r + 1):
			acc += tmp[clampi(y0 + d, y0, y1) * gw + x]
		for y in range(y0, y1 + 1):
			v[y * gw + x] = acc * k
			acc += tmp[clampi(y + r + 1, y0, y1) * gw + x] - tmp[clampi(y - r, y0, y1) * gw + x]


## 값이 있는 칸을 조각(CHUNK)별 메시로. 안쪽(네 꼭짓점 모두 1) 칸은 가로로 이어 붙여 삼각형을 아낀다.
func _emit_ground(look_name: String, v: PackedFloat32Array, gw: int, span: Rect2i, org: Vector2) -> void:
	var y_off := float(LOOKS.get(look_name, 0.0))
	var per_chunk := maxi(1, roundi(CHUNK / GROUND_CELL))
	var tools: Dictionary = {}
	for y in range(span.position.y, span.end.y - 1):
		var x := span.position.x
		while x < span.end.x - 1:
			var i := y * gw + x
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + gw + 1]
			var d := v[i + gw]
			if maxf(maxf(a, b), maxf(c, d)) < 0.04:
				x += 1
				continue
			var x_end := x + 1
			if minf(minf(a, b), minf(c, d)) > 0.999:
				while x_end < span.end.x - 1 and x_end % per_chunk != 0:
					var j := y * gw + x_end
					if v[j + 1] <= 0.999 or v[j + gw + 1] <= 0.999:
						break
					x_end += 1
				b = 1.0
				c = 1.0
			var p0 := org + Vector2(x, y) * GROUND_CELL
			var p1 := org + Vector2(x_end, y + 1) * GROUND_CELL
			var key := "%d|%d" % [floori(p0.x / CHUNK), floori(p0.y / CHUNK)]
			if not tools.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_normal(Vector3.UP)
				tools[key] = st
			var t: SurfaceTool = tools[key]
			# 위에서 볼 때 앞면(시계 방향)이 되게: p0 → (p1.x, p0.y) → p1, p0 → p1 → (p0.x, p1.y)
			_vert(t, p0, y_off, a)
			_vert(t, Vector2(p1.x, p0.y), y_off, b)
			_vert(t, p1, y_off, c)
			_vert(t, p0, y_off, a)
			_vert(t, p1, y_off, c)
			_vert(t, Vector2(p0.x, p1.y), y_off, d)
			x = x_end
	for key: String in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[key] as SurfaceTool).commit()
		mi.material_override = kit.ground(look_name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _vert(st: SurfaceTool, p: Vector2, y: float, edge_value: float) -> void:
	st.set_color(Color(edge_value, 0.0, 0.0))
	st.add_vertex(Vector3(p.x, y, p.y))


# ------------------------------------------------------------------ 가장자리 거리장

## 지도 바깥 칸마다 "가장 가까운 걷는 곳까지 거리"를 2m 칸으로 구한다(안쪽 칸에서 출발한 너비 우선 퍼짐).
## 장애물(블록)은 안쪽으로 치므로 들판 한가운데 나무 둘레에는 꾸밈이 생기지 않는다.
func _build_distance() -> void:
	var box := map.bounds.grow(DIST_MAX + 4.0)
	_dist_origin = box.position
	_dist_w = int(ceil(box.size.x / DIST_CELL))
	_dist_h = int(ceil(box.size.y / DIST_CELL))
	_dist = PackedFloat32Array()
	_dist.resize(_dist_w * _dist_h)
	_dist.fill(INF)
	var queue: Array[int] = []
	for y in _dist_h:
		for x in _dist_w:
			var p := _dist_origin + Vector2(x + 0.5, y + 0.5) * DIST_CELL
			if map.inside_areas(p):
				_dist[y * _dist_w + x] = 0.0
				queue.append(y * _dist_w + x)
	var head := 0
	var steps := [Vector3i(1, 0, 10), Vector3i(-1, 0, 10), Vector3i(0, 1, 10), Vector3i(0, -1, 10),
		Vector3i(1, 1, 14), Vector3i(-1, 1, 14), Vector3i(1, -1, 14), Vector3i(-1, -1, 14)]
	while head < queue.size():
		var i := queue[head]
		head += 1
		var cx := i % _dist_w
		var cy := i / _dist_w
		var d := _dist[i]
		if d >= DIST_MAX:
			continue
		for s: Vector3i in steps:
			var nx := cx + s.x
			var ny := cy + s.y
			if nx < 0 or ny < 0 or nx >= _dist_w or ny >= _dist_h:
				continue
			var j := ny * _dist_w + nx
			var nd := d + DIST_CELL * float(s.z) / 10.0
			if nd < _dist[j]:
				_dist[j] = nd
				queue.append(j)


## 점 p에서 가장 가까운 걷는 곳까지 거리(칸 사이는 두 칸 값을 섞어 부드럽게).
func _dist_at(p: Vector2) -> float:
	var q := (p - _dist_origin) / DIST_CELL - Vector2(0.5, 0.5)
	var x := clampi(floori(q.x), 0, _dist_w - 2)
	var y := clampi(floori(q.y), 0, _dist_h - 2)
	var fx := clampf(q.x - x, 0.0, 1.0)
	var fy := clampf(q.y - y, 0.0, 1.0)
	var a := minf(_dist[y * _dist_w + x], 99.0)
	var b := minf(_dist[y * _dist_w + x + 1], 99.0)
	var c := minf(_dist[(y + 1) * _dist_w + x], 99.0)
	var d := minf(_dist[(y + 1) * _dist_w + x + 1], 99.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy) - DIST_CELL * 0.5


## 이 점이 걷는 곳의 카메라 쪽이라 키 큰 것을 두면 캐릭터를 가리는가.
func _occludes(p: Vector2, reach: float) -> bool:
	var d := 1.5
	while d <= reach:
		if map.inside_areas(p - cam_dir * d):
			return true
		d += 1.5
	return false


# ------------------------------------------------------------------ 가장자리 꾸미기

func _build_edges() -> void:
	if map.kind == "dungeon":
		return   # 벽은 _build_dungeon_shell에서
	var box := map.bounds.grow(DIST_MAX)
	# 1) 바위 띠: 걷는 곳 바로 바깥을 촘촘히(지금까지의 테두리 역할)
	var step := 1.4
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.4, 0.4), y + _vr.randf_range(-0.4, 0.4))
			var d := _dist_at(p)
			if d > 0.2 and d < 2.4 and not map.inside_areas(p):
				_edge_rock(p, _occludes(p, 6.0))
			x += step
		y += step
	# 2) 바깥 꾸밈: 거리에 따라 바위·그루터기 → 마른 숲
	step = 2.2
	y = box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.9, 0.9), y + _vr.randf_range(-0.9, 0.9))
			var d := _dist_at(p)
			if d >= 2.4 and d <= DIST_MAX:
				_outer_piece(p, d)
			x += step
		y += step


func _edge_rock(p: Vector2, low: bool) -> void:
	var model: String = ROCKS_LO[_vr.randi() % ROCKS_LO.size()]
	var wid := _vr.randf_range(1.5, 2.6)
	var hgt := _vr.randf_range(0.45, 0.85) if low else _vr.randf_range(1.4, 3.2)
	_place_batch(model, p, wid, hgt, _vr.randf_range(0, TAU), -0.12)


func _outer_piece(p: Vector2, d: float) -> void:
	var south := _occludes(p, 11.0)
	var r := _vr.randf()
	if south:
		# 카메라 쪽: 낮은 것만 드문드문
		if r < 0.22:
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 2.2),
				_vr.randf_range(0.4, 0.9), _vr.randf_range(0, TAU), -0.1)
		elif r < 0.3:
			_place_batch("stump", p, _vr.randf_range(0.9, 1.4), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	var tree_chance := clampf((d - 2.0) / 7.0, 0.15, 0.62)
	if r < tree_chance:
		var h := _vr.randf_range(5.0, 8.5)
		_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, h, _vr.randf_range(0, TAU), 0.0)
	elif r < tree_chance + 0.16:
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.6, 3.4),
			_vr.randf_range(1.0, 2.8), _vr.randf_range(0, TAU), -0.15)
	elif r < tree_chance + 0.22:
		_place_batch("stump", p, _vr.randf_range(0.9, 1.6), -1.0, _vr.randf_range(0, TAU), 0.0)
	elif r < tree_chance + 0.26:
		_place_batch("fallen_log", p, _vr.randf_range(3.0, 5.0), -1.0, _vr.randf_range(0, TAU), 0.0)


## 모델 하나를 MultiMesh 묶음에 넣는다. wid = 가로 크기(m, -1이면 hgt 비율로), hgt = 높이(m, -1이면 wid 비율로).
func _place_batch(model: String, p: Vector2, wid: float, hgt: float, yaw: float, sink: float) -> void:
	var bb := kit.aabb(model)
	var base_w := maxf(bb.size.x, bb.size.z)
	var sx := wid / base_w if wid > 0.0 else hgt / bb.size.y
	var sy := hgt / bb.size.y if hgt > 0.0 else sx
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
	var origin := Vector3(p.x, sink - bb.position.y * sy, p.y)
	var key := "%s|%d|%d" % [model, floori(p.x / CHUNK), floori(p.y / CHUNK)]
	if not _batches.has(key):
		_batches[key] = [] as Array[Transform3D]
	(_batches[key] as Array[Transform3D]).append(Transform3D(basis, origin))


func _flush_batches() -> void:
	for key: String in _batches:
		var model := key.get_slice("|", 0)
		var list: Array[Transform3D] = _batches[key]
		var meshes := kit.meshes(model)
		for mesh in meshes:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			add_child(mmi)
	_batches.clear()


## 던전 바닥·벽: 걷는 곳 모양의 매끈한 등고선으로 짓는다(ContourMesh). 톱니 없음, 모서리 둥글게,
## 카메라와 바닥 사이에 선 앞벽은 허리 높이로 낮춘다.
const WALL_TALL := 4.2
const WALL_LOW := 0.9
const WALL_THICK := 1.2

func _build_dungeon_shell() -> void:
	var cm := ContourMesh.new()
	cm.bake(map, 0.5, 2, LOOKS)
	for item: Array in cm.floor_meshes(CHUNK, LOOKS):
		var mi := MeshInstance3D.new()
		mi.mesh = item[1]
		mi.material_override = kit.ground(str(item[0]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var wall := MeshInstance3D.new()
	wall.mesh = cm.wall_mesh(cam_dir, WALL_TALL, WALL_LOW, WALL_THICK, hash(map.id))
	wall.material_override = kit.wall("stone", Color(0.55, 0.56, 0.6))
	add_child(wall)


# ------------------------------------------------------------------ 안쪽 장애물

func _build_blocks() -> void:
	for b in map.blocks:
		if b.look in ["tower", "house", "gate", "brazier", "altar"]:
			continue  # 랜드마크는 따로 그림
		var node := _block_node(b)
		if node != null:
			add_child(node)


func _block_node(b: MapShape) -> Node3D:
	var h := maxf(b.height, 0.3)
	match b.look:
		"tree":
			_place_batch(TREES[_vr.randi() % TREES.size()], b.center, -1.0, clampf(h * 1.15, 4.5, 9.0),
				_vr.randf_range(0, TAU), 0.0)
			return null
		"rock":
			var model: String = ["rock_dark_a", "rock_dark_b", "boulder_big"][_vr.randi() % 3]
			return _model_node(model, b.center, b.r * 2.2, h, _vr.randf_range(0, TAU), -0.1)
		"bones":
			return _model_node("rock_grey", b.center, b.r * 2.0, h * 0.8, _vr.randf_range(0, TAU), -0.05)
		"pillar":
			return _mesh(_cyl(b.r, b.r * 1.1, h), kit.wall("stone", Color(0.62, 0.62, 0.66)), _v3(b.center) + Vector3(0, h * 0.5, 0))
		"wall", "fence", "coffin":
			var size := Vector3(b.rmax.x - b.rmin.x, h, b.rmax.y - b.rmin.y)
			var mid := (b.rmin + b.rmax) * 0.5
			var mat: Material = kit.wall("stone", Color(0.7, 0.68, 0.66))
			if b.look == "fence":
				mat = _plain(Color(0.2, 0.15, 0.11), 0.9)
			elif b.look == "coffin":
				mat = kit.wall("floor", Color(0.5, 0.5, 0.55))
			return _mesh(_box(size), mat, Vector3(mid.x, h * 0.5, mid.y))
	if b.kind == MapShape.Kind.CIRCLE:
		return _mesh(_cyl(b.r, b.r, h), kit.wall(), _v3(b.center) + Vector3(0, h * 0.5, 0))
	return null


## 모델 하나를 따로 놓는다(그림자·불빛 잘라내기가 개체별로 되는 큰 것용).
func _model_node(model: String, p: Vector2, wid: float, hgt: float, yaw: float, sink: float) -> Node3D:
	var bb := kit.aabb(model)
	var base_w := maxf(bb.size.x, bb.size.z)
	var sx := wid / base_w if wid > 0.0 else hgt / bb.size.y
	var sy := hgt / bb.size.y if hgt > 0.0 else sx
	var n := kit.instance(model)
	n.scale = Vector3(sx, sy, sx)
	n.rotation.y = yaw
	n.position = Vector3(p.x, sink - bb.position.y * sy, p.y)
	return n


# ------------------------------------------------------------------ 랜드마크

func _build_landmarks() -> void:
	var stone := kit.wall("stone", Color(0.66, 0.64, 0.62))
	for lm in map.landmarks:
		var at := Vector2(float(lm["at"][0]), float(lm["at"][1]))
		var h := float(lm.get("h", 4.0))
		var root := Node3D.new()
		root.position = _v3(at)
		add_child(root)
		match str(lm.get("look", "")):
			"tower":
				var r := float(lm.get("r", 3.0))
				root.add_child(_mesh(_cyl(r * 0.85, r, h * 0.7), stone, Vector3(0, h * 0.35, 0)))
				var top := _mesh(_cyl(r * 0.8, r * 0.85, h * 0.3), stone, Vector3(r * 0.25, h * 0.82, 0))
				top.rotation.z = 0.25  # 무너져 기운 윗단
				root.add_child(top)
				for k in 5:
					var a := TAU * float(k) / 5.0 + 0.4
					root.add_child(_model_node("rock_grey", Vector2(cos(a), sin(a)) * (r + 1.0), 1.2, 0.6, a, -0.1))
				_light(root, Vector3(0, h + 0.5, 0), Color(1.0, 0.6, 0.3), 1.2, 14.0, true)
			"house":
				var sz: Array = lm["size"]
				var sx := float(sz[0])
				var sz2 := float(sz[1])
				root.add_child(_mesh(_box(Vector3(sx, h * 0.6, sz2)), stone, Vector3(0, h * 0.3, 0)))
				var roof := PrismMesh.new()
				roof.size = Vector3(sx + 1.0, h * 0.45, sz2 + 1.0)
				root.add_child(_mesh(roof, _plain(Color(0.16, 0.12, 0.1), 0.85), Vector3(0, h * 0.6 + h * 0.22, 0)))
				root.add_child(_model_node("barrel", Vector2(sx * 0.5 + 0.7, sz2 * 0.2), -1.0, 1.1, 0.3, 0.0))
				root.add_child(_model_node("crate", Vector2(sx * 0.5 + 0.8, -sz2 * 0.25), 1.0, -1.0, 0.9, 0.0))
				root.add_child(_model_node("crate", Vector2(-sx * 0.5 - 0.8, sz2 * 0.1), 0.9, -1.0, 2.0, 0.0))
				root.add_child(_model_node("lantern", Vector2(sx * 0.3, sz2 * 0.5 + 0.6), -1.0, 0.6, 0.0, 0.0))
				_light(root, Vector3(sx * 0.3, 1.2, sz2 * 0.5 + 0.8), Color(1.0, 0.55, 0.25), 1.2, 8.0, true)
			"gate":
				var sz3: Array = lm["size"]
				var gw := float(sz3[0])
				var gd := float(sz3[1])
				for side: float in [-1.0, 1.0]:
					root.add_child(_mesh(_box(Vector3(1.4, h, gd + 0.4)), stone, Vector3(side * (gw * 0.5 + 0.7), h * 0.5, 0)))
				# 문 위 들보: 카메라 쪽을 가리지 않게 북쪽으로 조금 물림
				root.add_child(_mesh(_box(Vector3(gw + 2.8, 1.2, 1.2)), stone, Vector3(0, h - 0.6, -gd * 0.3)))
				_light(root, Vector3(0, 3.0, 2.2), Color(1.0, 0.6, 0.3), 1.0, 9.0, true)
			"brazier":
				var r2 := float(lm.get("r", 2.0))
				root.add_child(_mesh(_cyl(r2 * 0.45, r2 * 0.6, h * 0.6), stone, Vector3(0, h * 0.3, 0)))
				var pit := _model_node("fire_pit", Vector2.ZERO, r2 * 2.0, -1.0, 0.0, 0.0)
				pit.position.y += h * 0.6
				root.add_child(pit)
				root.add_child(_flame(Vector3(0, h * 0.6, 0), r2 * 0.7, h * 0.8))
				_light(root, Vector3(0, h * 1.4, 0), Color(1.0, 0.55, 0.2), 2.4, maxf(r2 * 6.0, 9.0), true)
			"altar":
				var r3 := float(lm.get("r", 2.0))
				root.add_child(_mesh(_cyl(r3, r3 * 1.1, h * 0.5), kit.wall("floor", Color(0.55, 0.55, 0.62)), Vector3(0, h * 0.25, 0)))
				var rune := _mesh(_cyl(r3 * 0.6, r3 * 0.6, 0.1), _plain(Color(0.5, 0.35, 0.9), 0.5), Vector3(0, h * 0.5 + 0.06, 0))
				_glow(rune, Color(0.45, 0.3, 1.0), 2.0)
				root.add_child(rune)
				_light(root, Vector3(0, h + 1.0, 0), Color(0.55, 0.4, 1.0), 1.6, 12.0, false)


# ------------------------------------------------------------------ 표식(입구·보상·쉼터)

func _build_markers() -> void:
	var stone := kit.wall("stone", Color(0.55, 0.56, 0.62))
	for mk in map.markers:
		var at := MapDef.marker_pos(mk)
		var root := Node3D.new()
		root.position = _v3(at)
		add_child(root)
		match str(mk["type"]):
			"exit":
				var r := float(mk.get("r", 2.0))
				var ring := TorusMesh.new()
				ring.inner_radius = r * 0.8
				ring.outer_radius = r
				var rm := _mesh(ring, _plain(Color(0.4, 0.6, 1.0), 0.5), Vector3(0, 0.08, 0))
				rm.scale = Vector3(1, 0.1, 1)
				_glow(rm, Color(0.35, 0.55, 1.0), 2.5)
				root.add_child(rm)
				var hole := _mesh(_cyl(r * 0.75, r * 0.75, 0.05), _plain(Color(0.0, 0.0, 0.0), 1.0), Vector3(0, 0.05, 0))
				root.add_child(hole)
				for side: float in [-1.0, 1.0]:
					root.add_child(_mesh(_box(Vector3(0.8, 3.6, 0.8)), stone, Vector3(side * (r + 0.6), 1.8, -r * 0.6)))
				root.add_child(_mesh(_box(Vector3(r * 2.0 + 2.4, 0.8, 0.9)), stone, Vector3(0, 3.8, -r * 0.6)))
				_light(root, Vector3(0, 2.5, 0), Color(0.45, 0.6, 1.0), 1.8, 10.0, false)
			"reward":
				var kind := str(mk.get("reward", ""))
				# 주울 것 = 룬 금(#f2c66d). 심연 적색은 적 공격 전용이라 상자에 쓰지 않는다(아트 규칙 2장)
				var col := Color(0.95, 0.78, 0.43)
				if kind == "rune_altar":
					col = Color(0.55, 0.45, 1.0)
				elif kind == "named" or kind == "boss":
					col = Color(1.0, 0.84, 0.5)
				root.add_child(_model_node("chest", Vector2.ZERO, 1.3, -1.0, PI, 0.0))
				_light(root, Vector3(0, 1.6, 0.4), col, 1.3, 6.0, false)
			"rest":
				root.add_child(_model_node("fire_pit", Vector2.ZERO, 1.8, -1.0, 0.0, 0.0))
				root.add_child(_flame(Vector3(0, 0.05, 0), 0.5, 0.9))
				_light(root, Vector3(0, 1.4, 0), Color(1.0, 0.62, 0.32), 1.8, 9.0, true)


# ------------------------------------------------------------------ 도우미

func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func _plain(col: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	return mat


func _mesh(m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	return mi


func _glow(mi: MeshInstance3D, col: Color, energy: float) -> void:
	var mat := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mi.material_override = mat


## 불꽃: 빛나는 원뿔 두 개(안쪽 밝은 노랑, 바깥 주황). 그림자 없음.
func _flame(at: Vector3, r: float, h: float) -> Node3D:
	var root := Node3D.new()
	root.position = at
	for k in 2:
		var col := Color(1.0, 0.45, 0.1) if k == 0 else Color(1.0, 0.8, 0.35)
		var f := _mesh(_cone(r * (1.0 - k * 0.45), h * (1.0 - k * 0.3)), _plain(col, 1.0), Vector3(0, h * 0.5 * (1.0 - k * 0.3), 0))
		_glow(f, col, 3.0 + k * 2.0)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(f)
	return root


func _light(parent: Node3D, at: Vector3, col: Color, energy: float, rng: float, flicker: bool) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	if flicker:
		l.set_meta("flicker", energy)
	parent.add_child(l)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 14
	return c


func _cone(r: float, h: float) -> CylinderMesh:
	return _cyl(0.0, r, h)
