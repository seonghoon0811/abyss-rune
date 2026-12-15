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

func _build_ground() -> void:
	var tools: Dictionary = {}   ## "look|cx|cy" → SurfaceTool
	for s in map.areas:
		var y := float(LOOKS.get(s.look, 0.0))
		var tris := PackedVector2Array()
		_shape_tris(tris, s)
		for i in range(0, tris.size(), 3):
			var c := (tris[i] + tris[i + 1] + tris[i + 2]) / 3.0
			var key := "%s|%d|%d" % [s.look, floori(c.x / CHUNK), floori(c.y / CHUNK)]
			if not tools.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_normal(Vector3.UP)
				tools[key] = st
			_tri(tools[key] as SurfaceTool, tris[i], tris[i + 1], tris[i + 2], y)
	for key: String in tools:
		var look_name := key.get_slice("|", 0)
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[key] as SurfaceTool).commit()
		mi.material_override = kit.ground(look_name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 모양 → 2D 삼각형 목록(세 점씩). 큰 다각형은 잘게 나눠야 조각별로 나뉘므로 CHUNK보다 큰 삼각형은 쪼갠다.
func _shape_tris(out: PackedVector2Array, s: MapShape) -> void:
	var raw := PackedVector2Array()
	match s.kind:
		MapShape.Kind.CIRCLE:
			_disc_tris(raw, s.center, s.r)
		MapShape.Kind.RECT:
			raw.append_array([s.rmin, Vector2(s.rmax.x, s.rmin.y), s.rmax, s.rmin, s.rmax, Vector2(s.rmin.x, s.rmax.y)])
		MapShape.Kind.POLY:
			var idx := Geometry2D.triangulate_polygon(s.pts)
			for i in idx:
				raw.append(s.pts[i])
		MapShape.Kind.PATH:
			for i in s.pts.size() - 1:
				var a := s.pts[i]
				var b := s.pts[i + 1]
				var n := (b - a).normalized().orthogonal() * s.half_w
				raw.append_array([a + n, b + n, b - n, a + n, b - n, a - n])
			for p in s.pts:
				_disc_tris(raw, p, s.half_w)
	for i in range(0, raw.size(), 3):
		_split_tri(out, raw[i], raw[i + 1], raw[i + 2], 0)


func _split_tri(out: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, depth: int) -> void:
	var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	if longest <= CHUNK * 0.5 or depth > 8:
		out.append_array([a, b, c])
		return
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	_split_tri(out, a, ab, ca, depth + 1)
	_split_tri(out, ab, b, bc, depth + 1)
	_split_tri(out, ca, bc, c, depth + 1)
	_split_tri(out, ab, bc, ca, depth + 1)


func _disc_tris(out: PackedVector2Array, c: Vector2, r: float) -> void:
	var seg := clampi(int(r * 3.0), 12, 48)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		out.append_array([c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r])


func _tri(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, y: float) -> void:
	# 감는 방향을 위에서 봤을 때 앞면이 되게 맞춘다(뒷면이면 빛 계산에서 법선이 뒤집혀 어둡게 보인다).
	if (b - a).cross(c - a) < 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(Vector3(a.x, y, a.y))
	st.add_vertex(Vector3(b.x, y, b.y))
	st.add_vertex(Vector3(c.x, y, c.y))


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


## 이 점이 걷는 곳의 남쪽(카메라 쪽)이라 키 큰 것을 두면 캐릭터를 가리는가.
func _occludes(p: Vector2, reach: float) -> bool:
	var d := 1.5
	while d <= reach:
		if map.inside_areas(p - Vector2(0, d)):
			return true
		d += 1.5
	return false


# ------------------------------------------------------------------ 가장자리 꾸미기

func _build_edges() -> void:
	if map.kind == "dungeon":
		_build_dungeon_walls()
		return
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


func _build_dungeon_walls() -> void:
	var spots: Array[Transform3D] = []
	var box := map.bounds.grow(3.0)
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x, y)
			var d := _dist_at(p)
			if d > 0.0 and d < 1.6 and not map.inside_areas(p):
				var low := _occludes(p, 6.0)
				var hgt := 0.5 if low else _vr.randf_range(3.6, 4.6)
				spots.append(Transform3D(Basis().scaled(Vector3(1.05, hgt, 1.05)), Vector3(p.x, hgt * 0.5 - 0.05, p.y)))
			x += 1.0
		y += 1.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _box(Vector3.ONE)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = kit.wall("stone", Color(0.55, 0.56, 0.6))
	add_child(mmi)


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
				var col := Color(0.95, 0.75, 0.3)
				if kind == "rune_altar":
					col = Color(0.55, 0.45, 1.0)
				elif kind == "named" or kind == "boss":
					col = Color(1.0, 0.35, 0.3)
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
