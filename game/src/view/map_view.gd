class_name MapView
extends Node3D
## 지도(MapDef) → 3D 장면. 규칙은 바꾸지 않고 모양·look만 읽어 그린다.
##  바닥: look별 질감 재질(EnvKit) + 24m 조각(화면 밖 조각은 안 그림)
##  가장자리: 걷는 곳에서 떨어진 거리(거리장) + 가장 가까운 걷는 곳의 꾸밈 방식(edge)으로
##    죽은 숲 · 무너진 건물 · 절벽 · 돌무더기를 놓는다. MultiMesh를 조각별로 묶는다
##  가림 방지: 카메라 쪽 가장자리는 낮은 것만, 걷는 곳 가까이 키 큰 것은 가림 처리 재질(플레이어 둘레가 옅어짐)
##  폐허: 막힌 모양 look "ruin"(꺾은선)·"rampart"(성벽)을 따라 무너진 벽 조각(tools/assets/ruins_kit.py)을 세운다
##  소품(props)·큰길 길가 돌·룬 등불 기둥·랜드마크·표식 + 불빛
## 무작위 배치는 연출 난수(지도 id로 시드)만 쓴다 → 규칙 결과와 무관, 매번 같은 모양.

## look → 바닥 높이. 겹치는 바닥끼리 깜빡이지 않게 층을 나눈다.
const LOOKS := {
	"grass": 0.00, "farm": 0.004, "stone": 0.012, "ash": 0.002, "trail": 0.02, "road": 0.03, "crypt": 0.0,
}
const DIST_CELL := 2.0          ## 가장자리 거리장 칸 크기(m)
const DIST_MAX := 18.0          ## 이 거리까지 꾸민다
const OCC_REACH := 8.0          ## 걷는 곳에서 이 거리 안의 키 큰 것만 플레이어를 가릴 수 있다(가림 처리 재질)
const ROCKS_LO := ["rock_dark_a_lo", "rock_dark_b_lo", "rock_grey_lo"]
const TREES := ["dead_tree_a", "dead_tree_b", "dead_tree_c"]
const ROCKS_BIG := ["rock_dark_a", "rock_dark_b", "boulder_big"]
const STYLES := ["rocks", "forest", "ruin", "cliff", "camp"]   ## 가장자리 꾸밈 방식(MapShape.edge), 번호 = 거리장 칸 값
## camp = 잿불 야영지 쪽: 경계는 말뚝 담(막힌 모양 "palisade")이 맡고, 바깥(야영지 안)은 랜드마크가 꾸민다
const FIRE_SHADER := preload("res://src/view/shaders/fire.gdshader")
const LAMP_LIGHT := Color(1.0, 0.86, 0.62)              ## 룬 등불 빛(안전한 원)
## 땅에 붙은 낮은 것: 그림자를 그려도 거의 안 보여서 그림자 그리기에서 뺀다(그림자 비용 약 10%).
const NO_SHADOW := ["rubble_a", "rubble_b", "curb_stones", "ruin_beam", "ruin_wall_low"]

## 큰길 길가 돌·소품을 놓나(측정용 스위치: tests/perf.gd --mode=noprops).
static var dressing := true
## 가장자리 꾸밈을 놓나(측정용: --mode=noedges).
static var edges := true

var map: MapDef
var nav: NavGrid
var kit := EnvKit.new()
var cam_dir := Vector2(0, 1)   ## 땅 위에서 본 '카메라 쪽' 방향(지도 좌표, y = 남쪽). 카메라 yaw로 정한다
var _vr := RandomNumberGenerator.new()
var _dist := PackedFloat32Array()   ## 바깥 칸 → 가장 가까운 걷는 곳까지 거리(m)
var _dist_origin := Vector2.ZERO
var _dist_w := 0
var _dist_h := 0
var _batches: Dictionary = {}        ## "모델|cx|cy|그림자|가림" → Array[Transform3D]
var _style := PackedByteArray()      ## 거리장 칸 → 가장 가까운 걷는 곳의 꾸밈 방식(STYLES 번호)
var _taken: Dictionary = {}          ## 간격 지키기용 공간 해시: "무리|cx|cy" → PackedVector2Array
var lamps: Dictionary = {}           ## 귀환 등불 id → 등불 노드
var _inside := PackedByteArray()     ## 0.5m 칸: 걷는 모양(areas) 안이면 1 — map.inside_areas를 칸마다 부르지 않게(웹에서 느림)
var _in_origin := Vector2.ZERO
var _in_w := 0
var _in_h := 0
const IN_CELL := 0.5


func build(m: MapDef, grid: NavGrid) -> void:
	map = m
	nav = grid
	_vr.seed = hash(m.id)
	for c in get_children():
		remove_child(c)  # 바로 떼어 내야 새 불빛 목록에 옛 불빛이 섞이지 않는다
		c.queue_free()
	_batches.clear()
	_taken.clear()
	_build_inside()
	_build_void()
	if map.kind == "dungeon":
		_build_dungeon_shell()
	else:
		_build_ground()
	_build_distance()
	_build_edges()
	_build_blocks()
	if dressing:
		_build_roads()
		_build_props()
	_build_landmarks()
	_build_markers()
	_flush_batches()


# ------------------------------------------------------------------ 바닥

func _build_inside() -> void:
	var box := map.bounds.grow(DIST_MAX + 8.0)
	_in_origin = box.position
	_in_w = ceili(box.size.x / IN_CELL)
	_in_h = ceili(box.size.y / IN_CELL)
	_inside = PackedByteArray()
	_inside.resize(_in_w * _in_h)
	for a in map.areas:
		var sp := a.spans(_in_origin, IN_CELL, 0.5, _in_w, _in_h)
		for k in range(0, sp.size(), 3):
			var row := sp[k] * _in_w
			for x in range(sp[k + 1], sp[k + 2] + 1):
				_inside[row + x] = 1


## 걷는 모양(areas) 안인가(0.5m 칸 근사, 화면 꾸밈용).
func _in_areas(p: Vector2) -> bool:
	var x := floori((p.x - _in_origin.x) / IN_CELL)
	var y := floori((p.y - _in_origin.y) / IN_CELL)
	return x >= 0 and y >= 0 and x < _in_w and y < _in_h and _inside[y * _in_w + x] == 1


func _build_void() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = map.bounds.size + Vector2(2.0, 2.0) * (DIST_MAX + 30.0)
	mesh.subdivide_width = 8
	mesh.subdivide_depth = 8
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(map.bounds.get_center().x, -0.04, map.bounds.get_center().y)
	if map.kind == "field":
		mi.material_override = kit.ground("outer", "far")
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
		var sp := s.spans(org, GROUND_CELL, 0.0, gw, gh)   # 격자점이 모양 안인 칸(줄 구간)
		for k in range(0, sp.size(), 3):
			var row := sp[k] * gw
			for x in range(sp[k + 1], sp[k + 2] + 1):
				mk[row + x] = 1.0
		var r := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
		spans[s.look] = r if not spans.has(s.look) else (spans[s.look] as Rect2i).merge(r)
	var pad := GROUND_BLUR * 2 + 2
	for look_name: String in masks:
		var span := (spans[look_name] as Rect2i).grow(pad).intersection(Rect2i(0, 0, gw, gh))
		spans[look_name] = span
		for _pass in 2:
			_blur_span(masks[look_name], gw, span, GROUND_BLUR)
	# 위층(높이가 높은 look)부터 깐다. 위층이 완전히 덮은 칸은 아래층에서 빼서 같은 화소를 두 번 칠하지 않는다.
	var order: Array = masks.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return float(LOOKS.get(a, 0.0)) > float(LOOKS.get(b, 0.0)))
	var covered := PackedByteArray()
	covered.resize(gw * gh)
	for look_name: String in order:
		_emit_ground(look_name, masks[look_name], gw, spans[look_name], org, covered)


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


## 값이 있는 칸을 조각(CHUNK)별 메시로 만든다. 칸 종류:
##  - 안쪽 칸(네 꼭짓점 모두 1): 잘라 내기 없는 셰이더(solid). 가로로 이어 붙여 삼각형을 아낀다
##  - 가장자리 칸: 잡음으로 잘라 내는 셰이더(edge)
##  - 위층이 이미 완전히 덮은 칸(covered): 건너뜀. 이 look이 완전히 덮은 칸은 covered에 표시해 아래층이 건너뛰게
func _emit_ground(look_name: String, v: PackedFloat32Array, gw: int, span: Rect2i, org: Vector2,
		covered: PackedByteArray) -> void:
	var y_off := float(LOOKS.get(look_name, 0.0))
	var per_chunk := maxi(1, roundi(CHUNK / GROUND_CELL))
	var tools: Dictionary = {}   ## "cx|cy|part" → [정점 PackedVector3Array, 색 PackedColorArray] (SurfaceTool보다 몇 배 빠름)
	for y in range(span.position.y, span.end.y - 1):
		var x := span.position.x
		while x < span.end.x - 1:
			var i := y * gw + x
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + gw + 1]
			var d := v[i + gw]
			if covered[i] == 1 or maxf(maxf(a, b), maxf(c, d)) < 0.04:
				x += 1
				continue
			var solid := minf(minf(a, b), minf(c, d)) > 0.999
			var x_end := x + 1
			if solid:
				covered[i] = 1
				while x_end < span.end.x - 1 and x_end % per_chunk != 0:
					var j := y * gw + x_end
					if covered[j] == 1 or v[j + 1] <= 0.999 or v[j + gw + 1] <= 0.999:
						break
					covered[j] = 1
					x_end += 1
				b = 1.0
				c = 1.0
			var p0 := org + Vector2(x, y) * GROUND_CELL
			var p1 := org + Vector2(x_end, y + 1) * GROUND_CELL
			var key := "%d|%d|%s" % [floori(p0.x / CHUNK), floori(p0.y / CHUNK), "solid" if solid else "edge"]
			if not tools.has(key):
				tools[key] = [PackedVector3Array(), PackedColorArray()]
			var vs: PackedVector3Array = tools[key][0]
			var cs: PackedColorArray = tools[key][1]
			# 위에서 볼 때 앞면(시계 방향)이 되게: p0 → (p1.x, p0.y) → p1, p0 → p1 → (p0.x, p1.y)
			var v0 := Vector3(p0.x, y_off, p0.y)
			var v1 := Vector3(p1.x, y_off, p0.y)
			var v2 := Vector3(p1.x, y_off, p1.y)
			var v3 := Vector3(p0.x, y_off, p1.y)
			vs.append_array([v0, v1, v2, v0, v2, v3])
			cs.append_array([Color(a, 0, 0), Color(b, 0, 0), Color(c, 0, 0), Color(a, 0, 0), Color(c, 0, 0), Color(d, 0, 0)])
			tools[key][0] = vs   # 묶음 배열은 값으로 다뤄지므로 다시 넣는다
			tools[key][1] = cs
			x = x_end
	for key: String in tools:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts: PackedVector3Array = tools[key][0]
		var nrm := PackedVector3Array()
		nrm.resize(verts.size())
		nrm.fill(Vector3.UP)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_COLOR] = tools[key][1]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = kit.ground(look_name, key.get_slice("|", 2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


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
	_style = PackedByteArray()
	_style.resize(_dist_w * _dist_h)
	# 걷는 곳 칸 = 거리 0. 꾸밈 방식은 edge가 적힌 모양이 먼저(목록 앞 것), 없으면 0(rocks).
	var edge_set := PackedByteArray()
	edge_set.resize(_dist_w * _dist_h)
	for a in map.areas:
		var code := maxi(STYLES.find(a.edge), 0) if a.edge != "" else -1
		var sp := a.spans(_dist_origin, DIST_CELL, 0.5, _dist_w, _dist_h)
		for k in range(0, sp.size(), 3):
			var row := sp[k] * _dist_w
			for x in range(sp[k + 1], sp[k + 2] + 1):
				var i := row + x
				if edge_set[i] == 0:
					if code >= 0:
						_style[i] = code
						edge_set[i] = 1
					elif _dist[i] != 0.0:
						_style[i] = 0
				_dist[i] = 0.0
	var queue: Array[int] = []
	for i in _dist.size():
		if _dist[i] == 0.0:
			queue.append(i)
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
				_style[j] = _style[i]   # 가장 가까운 걷는 곳의 꾸밈 방식을 함께 퍼뜨린다(보로노이 칠하기)
				queue.append(j)


## 칸 p의 꾸밈 방식 이름.
func _style_at(p: Vector2) -> String:
	var q := ((p - _dist_origin) / DIST_CELL).floor()
	var x := clampi(int(q.x), 0, _dist_w - 1)
	var y := clampi(int(q.y), 0, _dist_h - 1)
	return STYLES[_style[y * _dist_w + x]]


## 가장자리 바깥쪽 방향(거리가 늘어나는 쪽, 단위 벡터). 벽 조각을 가장자리를 따라 눕힐 때 쓴다.
func _out_dir(p: Vector2) -> Vector2:
	var e := DIST_CELL * 0.6
	var g := Vector2(_dist_at(p + Vector2(e, 0)) - _dist_at(p - Vector2(e, 0)),
		_dist_at(p + Vector2(0, e)) - _dist_at(p - Vector2(0, e)))
	return g.normalized() if g.length() > 0.001 else Vector2.UP


## 간격 지키기: 무리(group)에서 p 둘레 r 안에 이미 놓인 것이 있으면 false, 없으면 자리를 잡고 true.
## 6m 칸 공간 해시라 이웃 9칸만 본다(전체를 훑지 않음).
func _claim(group: String, p: Vector2, r: float) -> bool:
	var c := Vector2i(floori(p.x / 6.0), floori(p.y / 6.0))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var key := "%s|%d|%d" % [group, c.x + dx, c.y + dy]
			if _taken.has(key):
				for q: Vector2 in _taken[key]:
					if q.distance_squared_to(p) < r * r:
						return false
	var own := "%s|%d|%d" % [group, c.x, c.y]
	if not _taken.has(own):
		_taken[own] = PackedVector2Array()
	var arr: PackedVector2Array = _taken[own]
	arr.append(p)
	_taken[own] = arr
	return true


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
		if _in_areas(p - cam_dir * d):
			return true
		d += 1.5
	return false


# ------------------------------------------------------------------ 가장자리 꾸미기

func _build_edges() -> void:
	if map.kind == "dungeon" or not edges:
		return   # 벽은 _build_dungeon_shell에서
	var box := map.bounds.grow(DIST_MAX)
	# 1) 경계 띠(걷는 곳 바로 바깥): 꾸밈 방식마다 '여기서 못 간다'를 보여 주는 덩어리
	var step := 1.4
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.4, 0.4), y + _vr.randf_range(-0.4, 0.4))
			var d := _dist_at(p)
			if d > 0.2 and d < 2.6 and not _in_areas(p):
				_edge_band(p, d, _style_at(p), _occludes(p, 6.0))
			x += step
		y += step
	# 2) 바깥 꾸밈: 거리가 멀수록 키 큰 것(숲·벽·절벽)
	step = 2.2
	y = box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.9, 0.9), y + _vr.randf_range(-0.9, 0.9))
			var d := _dist_at(p)
			if d >= 2.6 and d <= DIST_MAX:
				_outer_piece(p, d, _style_at(p))
			x += step
		y += step


func _edge_band(p: Vector2, d: float, style: String, low: bool) -> void:
	if style == "camp":
		return
	var r := _vr.randf()
	match style:
		"forest":
			if low:   # 카메라 쪽: 그루터기·쓰러진 통나무·낮은 바위
				if r < 0.35:
					_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.2, 2.0),
						_vr.randf_range(0.4, 0.8), _vr.randf_range(0, TAU), -0.1)
				elif r < 0.55:
					_place_batch("stump", p, _vr.randf_range(0.9, 1.4), -1.0, _vr.randf_range(0, TAU), 0.0)
				elif r < 0.65 and _claim("log", p, 3.0):
					_place_batch("fallen_log", p, _vr.randf_range(3.0, 4.5), -1.0, _vr.randf_range(0, TAU), 0.0)
				return
			if d > 0.7 and r < 0.5 and _claim("tree", p, 1.9):
				_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, _vr.randf_range(4.5, 7.5), _vr.randf_range(0, TAU), 0.0)
			elif r < 0.75:
				_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.3, 2.4),
					_vr.randf_range(0.8, 1.8), _vr.randf_range(0, TAU), -0.12)
			else:
				_place_batch("stump", p, _vr.randf_range(1.0, 1.5), -1.0, _vr.randf_range(0, TAU), 0.0)
		"ruin":
			# 가장자리를 따라 눕힌 무너진 벽 조각 + 사이를 메우는 흙더미
			var out := _out_dir(p)
			var tan := Vector2(-out.y, out.x)
			var yaw := atan2(-tan.y, tan.x)
			if d > 0.9 and d < 2.2 and _claim("wall", p, 4.6):
				var h := _vr.randf_range(0.6, 1.0) if low else _vr.randf_range(1.6, 4.2)
				_ruin_piece(p, yaw, _vr.randf_range(4.2, 5.4), h, _vr.randf_range(0.7, 1.0))
			elif _claim("rubble", p, 2.6):
				var m := "rubble_b" if _vr.randf() < 0.5 else "rubble_a"
				_place_batch(m, p, _vr.randf_range(2.6, 4.2), -1.0, yaw, -0.05)
			elif r < 0.4:
				_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 1.8),
					_vr.randf_range(0.4, 0.9), _vr.randf_range(0, TAU), -0.1)
		"cliff":
			if low:
				_edge_rock(p, true)
				return
			if _claim("cliff", p, 2.4):
				var m: String = ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()]
				_place_batch(m, p, _vr.randf_range(3.2, 5.0), _vr.randf_range(2.6, 4.8), _vr.randf_range(0, TAU), -0.3)
			else:
				_edge_rock(p, false)
		_:
			_edge_rock(p, low)


func _edge_rock(p: Vector2, low: bool) -> void:
	var model: String = ROCKS_LO[_vr.randi() % ROCKS_LO.size()]
	var wid := _vr.randf_range(1.5, 2.6)
	var hgt := _vr.randf_range(0.45, 0.85) if low else _vr.randf_range(1.4, 3.2)
	_place_batch(model, p, wid, hgt, _vr.randf_range(0, TAU), -0.12)


func _outer_piece(p: Vector2, d: float, style: String) -> void:
	if style == "camp":
		return
	var south := _occludes(p, 11.0)
	var r := _vr.randf()
	if south:
		# 카메라 쪽: 낮은 것만 드문드문(폐허면 낮은 담·흙더미)
		if style == "ruin" and r < 0.12 and _claim("wall", p, 4.6):
			_ruin_piece(p, _vr.randf_range(0, TAU), _vr.randf_range(3.5, 5.0), _vr.randf_range(0.5, 0.9), 0.8)
		elif r < 0.22:
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 2.2),
				_vr.randf_range(0.4, 0.9), _vr.randf_range(0, TAU), -0.1)
		elif r < 0.3:
			_place_batch("stump", p, _vr.randf_range(0.9, 1.4), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	var tree_chance := clampf((d - 2.0) / 7.0, 0.15, 0.62)
	var wall_chance := 0.0
	var big_chance := 0.0
	match style:
		"forest":
			tree_chance = clampf((d - 1.0) / 5.0, 0.4, 0.78)
		"ruin":
			tree_chance *= 0.45
			wall_chance = 0.16
		"cliff":
			tree_chance *= 0.3
			big_chance = clampf((d - 2.0) / 6.0, 0.25, 0.6)
	if r < big_chance:
		if _claim("cliff", p, 2.8):
			_place_batch(ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()], p, _vr.randf_range(3.6, 6.0),
				_vr.randf_range(3.0, 6.5), _vr.randf_range(0, TAU), -0.4)
		return
	r -= big_chance
	if r < wall_chance:
		if _claim("wall", p, 4.6):
			var out := _out_dir(p)
			_ruin_piece(p, atan2(out.x, out.y) + _vr.randf_range(-0.5, 0.5), _vr.randf_range(4.0, 5.6),
				_vr.randf_range(2.2, 4.6), _vr.randf_range(0.7, 1.1))
		elif _vr.randf() < 0.5:
			_place_batch("rubble_b", p, _vr.randf_range(3.0, 4.5), -1.0, _vr.randf_range(0, TAU), -0.05)
		return
	r -= wall_chance
	if r < tree_chance:
		var h := _vr.randf_range(5.0, 8.5)
		_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, h, _vr.randf_range(0, TAU), 0.0, d < 9.0)
	elif r < tree_chance + 0.16:
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.6, 3.4),
			_vr.randf_range(1.0, 2.8), _vr.randf_range(0, TAU), -0.15)
	elif r < tree_chance + 0.22:
		_place_batch("stump", p, _vr.randf_range(0.9, 1.6), -1.0, _vr.randf_range(0, TAU), 0.0)
	elif r < tree_chance + 0.26:
		_place_batch("fallen_log", p, _vr.randf_range(3.0, 5.0), -1.0, _vr.randf_range(0, TAU), 0.0)


## 무너진 벽 조각 하나: 가운데 p, yaw(벽 길이 방향 = 모델 x축), 길이·높이·두께(m)에 맞춰 늘린다.
## 높이로 조각 종류를 고른다(높은 벽·창 벽 / 반쯤 남은 벽 / 낮은 담). 세계 좌표 질감이라 늘려도 돌 크기는 같다.
func _ruin_piece(p: Vector2, yaw: float, length: float, h: float, thick: float, rampart := false) -> void:
	var model := "ruin_wall_low"
	if h >= 3.2:
		model = "ruin_wall_window" if (not rampart and length >= 4.0 and _vr.randf() < 0.35) else "ruin_wall_tall"
	elif h >= 1.8:
		model = "ruin_wall_half"
	var bb := kit.aabb(model)
	# 모델 높이는 윗단이 들쭉날쭉한 최고점 → 남은 높이 h가 최고점이 되게
	var sc := Vector3(length / bb.size.x * 1.04, h / bb.size.y, thick / bb.size.z)
	if _vr.randf() < 0.5:
		yaw += PI   # 반 바퀴 돌려 같은 조각이 반복돼 보이지 않게(거울 뒤집기는 묶음 그리기에서 면 방향이 뒤집혀 안 씀)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(sc)
	var origin := Vector3(p.x, -0.02, p.y)
	var near := _dist_at(p)
	_add_batch(model, Transform3D(basis, origin), p, h >= 1.0 and near < 12.0, h >= 1.6 and near < OCC_REACH)


## 모델 하나를 MultiMesh 묶음에 넣는다. wid = 가로 크기(m, -1이면 hgt 비율로), hgt = 높이(m, -1이면 wid 비율로).
## shadow: 해 그림자를 드리우나. 낮은 것(1m 밑)·걷는 곳에서 먼 것은 끈다 — 그림자 그리기 비용(g1.1.8 측정 25%)을 줄인다.
func _place_batch(model: String, p: Vector2, wid: float, hgt: float, yaw: float, sink: float, shadow := true) -> void:
	var bb := kit.aabb(model)
	var base_w := maxf(bb.size.x, bb.size.z)
	var sx := wid / base_w if wid > 0.0 else hgt / bb.size.y
	var sy := hgt / bb.size.y if hgt > 0.0 else sx
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
	var origin := Vector3(p.x, sink - bb.position.y * sy, p.y)
	var tall := bb.size.y * sy
	# 걷는 곳 가까이 있는 키 큰 모델만 가림 처리 재질(잘라 내기 셰이더는 조금 비싸서 먼 숲은 보통 재질)
	_add_batch(model, Transform3D(basis, origin), p, shadow and tall >= 1.0, tall >= 1.6 and _dist_at(p) < OCC_REACH)


func _add_batch(model: String, xf: Transform3D, p: Vector2, casts: bool, occ: bool) -> void:
	if model in NO_SHADOW:
		casts = false
	var key := "%s|%d|%d|%d|%d" % [model, floori(p.x / CHUNK), floori(p.y / CHUNK), 1 if casts else 0, 1 if occ else 0]
	if not _batches.has(key):
		_batches[key] = [] as Array[Transform3D]
	(_batches[key] as Array[Transform3D]).append(xf)


func _flush_batches() -> void:
	for key: String in _batches:
		var model := key.get_slice("|", 0)
		var list: Array[Transform3D] = _batches[key]
		var meshes := kit.meshes(model, key.get_slice("|", 4) == "1")
		for mesh in meshes:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if key.get_slice("|", 3) == "0":
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		mi.material_override = kit.ground(str(item[0]), "solid")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var wall := MeshInstance3D.new()
	wall.mesh = cm.wall_mesh(cam_dir, WALL_TALL, WALL_LOW, WALL_THICK, hash(map.id))
	wall.material_override = kit.wall("stone", Color(0.55, 0.56, 0.6))
	add_child(wall)


# ------------------------------------------------------------------ 안쪽 장애물

func _build_blocks() -> void:
	for b in map.blocks:
		if b.look in ["tower", "house", "gate", "brazier", "altar", "camp_gate"]:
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
		"ruin":
			_ruin_run(b, h, 0.85, false)
			return null
		"rampart":
			_ruin_run(b, h, 3.0, true)
			return null
		"palisade":
			_palisade_run(b, h)
			return null
		"prop", "marker":
			return null   # 소품 자리(_build_props가 그림) · 표식 자리(쉼터 모닥불 — _build_markers가 그림)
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


## 막힌 모양을 따라 무너진 벽 조각을 잇는다. 꺾은선(path)은 마디마다, 사각형은 긴 쪽 방향으로.
## 조각 길이는 4~5.6m가 되게 나누고, 이음매에는 흙더미를 두어 끊긴 곳을 덮는다. 성벽(rampart)은 두껍게.
func _ruin_run(b: MapShape, h: float, thick: float, rampart: bool) -> void:
	var segs: Array[PackedVector2Array] = []
	if b.kind == MapShape.Kind.PATH:
		for i in b.pts.size() - 1:
			segs.append(PackedVector2Array([b.pts[i], b.pts[i + 1]]))
		thick = maxf(thick, b.half_w * 2.0)
	elif b.kind == MapShape.Kind.RECT:
		var size := b.rmax - b.rmin
		var mid := (b.rmin + b.rmax) * 0.5
		if size.x >= size.y:
			segs.append(PackedVector2Array([Vector2(b.rmin.x, mid.y), Vector2(b.rmax.x, mid.y)]))
			thick = size.y
		else:
			segs.append(PackedVector2Array([Vector2(mid.x, b.rmin.y), Vector2(mid.x, b.rmax.y)]))
			thick = size.x
	for sg in segs:
		var a := sg[0]
		var c := sg[1]
		var length := a.distance_to(c)
		if length < 0.5:
			continue
		var dir := (c - a) / length
		var n := maxi(1, roundi(length / (5.6 if rampart else 4.6)))
		var piece := length / float(n)
		var yaw := atan2(-dir.y, dir.x)
		for k in n:
			var at := a + dir * (piece * (float(k) + 0.5))
			# 남은 높이는 조각마다 조금씩 다르게(성벽은 군데군데 크게 무너짐)
			var hk := h * _vr.randf_range(0.75, 1.05)
			if rampart and _vr.randf() < 0.22:
				hk = h * _vr.randf_range(0.35, 0.55)
			_ruin_piece(at, yaw, piece + 0.3, hk, thick, rampart)
		# 끝·이음매: 무너져 내린 돌·흙
		for q: Vector2 in [a, c]:
			if _vr.randf() < (0.8 if rampart else 0.45) and _claim("rubble", q, 2.0):
				var m := "rubble_b" if rampart else "rubble_a"
				_place_batch(m, q + dir.orthogonal() * _vr.randf_range(-0.6, 0.6), _vr.randf_range(2.2, 3.6) * (1.4 if rampart else 1.0),
					-1.0, yaw + _vr.randf_range(-0.4, 0.4), -0.05)


## 야영지 말뚝 담: 막힌 사각형의 긴 쪽을 따라 4m 칸(palisade)을 잇는다. 앞면(묶은 띠 쪽)은 걷는 곳을 본다.
func _palisade_run(b: MapShape, h: float) -> void:
	var size := b.rmax - b.rmin
	var mid := (b.rmin + b.rmax) * 0.5
	var a := Vector2(b.rmin.x, mid.y) if size.x >= size.y else Vector2(mid.x, b.rmin.y)
	var c := Vector2(b.rmax.x, mid.y) if size.x >= size.y else Vector2(mid.x, b.rmax.y)
	var length := a.distance_to(c)
	var dir := (c - a) / length
	var nrm := dir.orthogonal()
	if _in_areas(mid - nrm * 4.0) and not _in_areas(mid + nrm * 4.0):
		nrm = -nrm
	elif not _in_areas(mid + nrm * 4.0) and not _in_areas(mid - nrm * 4.0):
		nrm = -nrm if nrm.dot(map.bounds.get_center() - mid) < 0.0 else nrm   # 꺾인 끝 칸: 지도 가운데 쪽
	var yaw := atan2(nrm.x, nrm.y)   # 모델 앞(+z) → 지도 (sin yaw, cos yaw)
	var n := maxi(1, roundi(length / 4.0))
	var piece := length / float(n)
	var bb := kit.aabb("palisade")
	for k in n:
		var at := a + dir * (piece * (float(k) + 0.5))
		var sc := Vector3(piece / 4.0 * 1.03, h / bb.size.y * _vr.randf_range(0.9, 1.05), 1.0)
		var xf := Transform3D(Basis(Vector3.UP, yaw + (PI if _vr.randf() < 0.0 else 0.0)) * Basis.from_scale(sc),
			Vector3(at.x, -0.05, at.y))
		_add_batch("palisade", xf, at, true, false)


# ------------------------------------------------------------------ 큰길·소품

## 큰길(look "road" 길 모양) 양옆에 길가 돌을 잇고 흩어진 돌을 둔다 → 줄 그은 띠가 아니라 '돌로 쌓은 길'.
## 다른 길(샛길·고리)과 겹치는 곳·꺾이는 마디 둘레는 비워 길이 이어져 보이게 한다.
func _build_roads() -> void:
	for a in map.areas:
		if a.kind != MapShape.Kind.PATH:
			continue
		var is_road := a.look == "road"
		for i in a.pts.size() - 1:
			var p0 := a.pts[i]
			var p1 := a.pts[i + 1]
			var length := p0.distance_to(p1)
			var dir := (p1 - p0) / length
			var nrm := dir.orthogonal()
			var yaw := atan2(-dir.y, dir.x)
			var t := 2.6
			while t < length - 2.6:
				var c := p0 + dir * t
				for side: float in [-1.0, 1.0]:
					var q := c + nrm * side * (a.half_w + 0.05)
					if _on_other_path(a, q):
						continue
					if is_road and _vr.randf() < 0.85:
						_place_batch("curb_stones", q, 4.1, -1.0, yaw + _vr.randf_range(-0.05, 0.05), 0.0, false)
					# 흩어진 돌(길가 안팎)
					if _vr.randf() < (0.55 if is_road else 0.35):
						var r := q + nrm * side * _vr.randf_range(-1.2, 1.6) + dir * _vr.randf_range(-1.5, 1.5)
						_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], r, _vr.randf_range(0.25, 0.6),
							_vr.randf_range(0.12, 0.3), _vr.randf_range(0, TAU), -0.05, false)
				t += 4.1


func _on_other_path(own: MapShape, q: Vector2) -> bool:
	for a in map.areas:
		if a != own and a.kind == MapShape.Kind.PATH and a.contains(q):
			return true
	return false


## 소품(지도 데이터 props): 폐허 조각·석상·룬 비석·도관 파편·등불 기둥·통·상자.
## 키 큰 것은 따로 놓는 노드(그림자·가림 처리), 잔해 같은 낮은 것은 묶음.
func _build_props() -> void:
	for pr in map.props:
		var model := str(pr["m"])
		var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
		var yaw := deg_to_rad(float(pr.get("yaw", 45.0)))
		var w := float(pr.get("w", -1.0))
		if model in ["rubble_a", "rubble_b", "ruin_beam", "curb_stones"]:
			var bb := kit.aabb(model)
			_place_batch(model, at, w if w > 0.0 else maxf(bb.size.x, bb.size.z), -1.0, yaw, -0.05)
			continue
		var n := _model_node(model, at, w, -1.0 if w > 0.0 else kit.aabb(model).size.y, yaw, 0.0)
		add_child(n)
		if pr.has("id"):
			lamps[str(pr["id"])] = n   # 귀환 등불(규칙의 표식 type "lamp"와 같은 id)
		if model == "rune_lamp" and bool(pr.get("lit", false)):
			_light_lamp(n)


## 귀환 등불 밝히기(규칙의 lamp_lit 소식 또는 지도를 다시 볼 때). 새로 만든 빛을 돌려준다(이미 켜졌으면 null).
## animate: 빛이 확 일었다가(1.8배) 1.2초에 걸쳐 제 밝기로 가라앉는다(WorldView가 "ignite"를 읽어 그림).
func light_lamp(lamp_id: String, animate: bool) -> OmniLight3D:
	var n: Node3D = lamps.get(lamp_id)
	if n == null or n.has_meta("lit"):
		return null
	var l := _light_lamp(n)
	if animate:
		l.set_meta("ignite", 0.0)
	return l


## 룬 등불 켜기: 결정 면을 빛나게 하고 둘레에 작은 빛 원(안전한 원, 아트 규칙 0-6).
func _light_lamp(n: Node3D) -> OmniLight3D:
	n.set_meta("lit", true)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat != null and mat == kit.named("lamp_crystal"):
				mi.set_surface_override_material(i, kit.lamp_lit())
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.9, 0)
	l.light_color = LAMP_LIGHT
	l.light_energy = 1.5
	l.omni_range = 8.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.set_meta("flicker", 1.5)
	n.add_child(l)
	return l


## 모델 하나를 따로 놓는다(그림자·불빛 잘라내기가 개체별로 되는 큰 것용).
func _model_node(model: String, p: Vector2, wid: float, hgt: float, yaw: float, sink: float) -> Node3D:
	var bb := kit.aabb(model)
	var base_w := maxf(bb.size.x, bb.size.z)
	var sx := wid / base_w if wid > 0.0 else hgt / bb.size.y
	var sy := hgt / bb.size.y if hgt > 0.0 else sx
	var n := kit.instance(model, bb.size.y * sy >= 1.6)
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
				# 무너진 감시탑(속이 빈 원통 벽, 북동쪽이 크게 터짐 — ruins_kit.make_tower)
				var r := float(lm.get("r", 3.0))
				var tw := _model_node("ruin_tower", Vector2.ZERO, r * 2.05, -1.0, deg_to_rad(float(lm.get("yaw", 0.0))), 0.0)
				root.add_child(tw)
				for k in 3:
					var a := TAU * float(k) / 3.0 + 0.9
					_place_batch("rubble_a", at + Vector2(cos(a), sin(a)) * (r + 1.2), _vr.randf_range(2.2, 3.0), -1.0, a, -0.05)
			"ruin_house":
				# 지붕 없는 집(벽은 막힌 모양 "ruin"이 그림): 안쪽에 꺼져 가는 모닥불 — 누군가 머물다 간 자리
				var pit := _model_node("fire_pit", Vector2.ZERO, 1.5, -1.0, 0.0, 0.0)
				root.add_child(pit)
				root.add_child(_flame(Vector3(0, 0.05, 0), 0.35, 0.6))
				_light(root, Vector3(0, 1.3, 0), Color(1.0, 0.55, 0.25), 1.5, 9.0, true)
			"house":
				var sz: Array = lm["size"]
				var sx := float(sz[0])
				var sz2 := float(sz[1])
				root.add_child(_mesh(_box(Vector3(sx, h * 0.6, sz2)), stone, Vector3(0, h * 0.3, 0)))
			"gate":
				# 성문: 문 기둥 둘(두꺼운 벽 조각을 세움)만 남고 들보는 무너져 문 앞에 흩어짐
				var sz3: Array = lm["size"]
				var gw := float(sz3[0])
				var gd := float(sz3[1])
				for side: float in [-1.0, 1.0]:
					var pier := at + Vector2(side * (gw * 0.5 + 0.8), 0)
					_ruin_piece(pier, PI * 0.5, gd + 0.6, h * (1.0 if side < 0 else 0.82), 1.8, true)
				_place_batch("rubble_b", at + Vector2(-1.5, gd * 0.8), 4.0, -1.0, 0.2, -0.05)
				_place_batch("ruin_beam", at + Vector2(1.2, -gd * 0.9), 3.6, -1.0, 0.5, 0.0)
				_light(root, Vector3(0, 3.0, 2.2), Color(1.0, 0.6, 0.3), 1.0, 9.0, true)
			"camp_gate":
				_build_camp(root, deg_to_rad(float(lm.get("yaw", 90.0))))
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


## 잿불 야영지(바이블 3-2: 폐허 자재로 지은 요새 · 등불 통로): 열린 나무 망루 문 + 양옆 횃불 + 들보에 매단 룬 등불,
## 문 너머(안)에는 천막·모닥불 빛만 보인다(안으로 들어가는 것은 다음 단계). yaw = 문 앞면이 보는 방향.
## 모델 좌표(Godot): 횃불 받침 (±1.45, 2.55, 0.85), 룬 등불 (0, 3.17, 0.55) — ruins_kit.make_camp_gate와 맞춘다.
func _build_camp(root: Node3D, yaw: float) -> void:
	var g := _model_node("camp_gate", Vector2.ZERO, -1.0, kit.aabb("camp_gate").size.y, yaw, 0.0)
	root.add_child(g)
	for c: Node in g.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i) == kit.named("lamp_crystal"):
				mi.set_surface_override_material(i, kit.lamp_lit())
	var rot := Basis(Vector3.UP, yaw)
	for side: float in [-1.0, 1.0]:
		var t := rot * Vector3(side * 1.45, 2.62, 0.85)
		root.add_child(_flame(t, 0.13, 0.42))
	_light(root, rot * Vector3(0, 2.7, 1.6), Color(1.0, 0.6, 0.3), 1.6, 10.0, true)
	_light(root, rot * Vector3(0, 3.1, 0.6), LAMP_LIGHT, 0.9, 6.0, true)
	# 문 너머: 천막 셋 + 모닥불 둘(빛만 새어 나온다)
	for spec: Array in [[Vector3(-4.6, 0, -6.5), 0.4], [Vector3(3.8, 0, -8.5), -0.3], [Vector3(-1.2, 0, -12.5), 1.2],
			[Vector3(6.5, 0, -14.0), 0.9]]:
		var tp: Vector3 = rot * (spec[0] as Vector3)
		var tent := _model_node("camp_tent", Vector2(tp.x, tp.z), -1.0, kit.aabb("camp_tent").size.y, yaw + float(spec[1]), 0.0)
		root.add_child(tent)
	for fp: Vector3 in [Vector3(-0.4, 0, -7.0), Vector3(-5.5, 0, -12.0)]:
		var q := rot * fp
		var pit := _model_node("fire_pit", Vector2(q.x, q.z), 1.6, -1.0, 0.0, 0.0)
		root.add_child(pit)
		root.add_child(_flame(q + Vector3(0, 0.05, 0), 0.4, 1.0))
		_light(root, q + Vector3(0, 1.3, 0), Color(1.0, 0.58, 0.28), 1.7, 9.0, true)
		# 모닥불 둘레 통나무 의자 둘
		for k in 2:
			var a := float(k) * 2.4 + fp.x
			var lp := q + Vector3(cos(a), 0, sin(a)) * 1.5
			root.add_child(_model_node("fallen_log", Vector2(lp.x, lp.z), 1.5, -1.0, a + PI * 0.5, 0.0))
	# 천막 옆 짐(상자·통)
	for spec: Array in [["crate", Vector3(-3.0, 0, -5.2), 0.9], ["barrel", Vector3(5.2, 0, -8.0), 0.65],
			["crate", Vector3(4.9, 0, -9.3), 0.9], ["barrel", Vector3(-2.6, 0, -12.8), 0.65]]:
		var bp: Vector3 = rot * (spec[1] as Vector3)
		root.add_child(_model_node(str(spec[0]), Vector2(bp.x, bp.z), float(spec[2]), -1.0, yaw + bp.x, 0.0))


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


## 불꽃: 세로 판 하나에 불 셰이더(fire.gdshader — 위로 흐르는 잡음 불 혀 + 불똥, Y축 빌보드).
## r = 바닥 반지름, h = 불 높이. 판은 불똥 자리까지 h의 1.6배. 재질 하나를 모든 불이 같이 쓴다.
static var _fire_mat: ShaderMaterial
static var _fire_quad: QuadMesh

func _flame(at: Vector3, r: float, h: float) -> Node3D:
	if _fire_mat == null:
		_fire_mat = ShaderMaterial.new()
		_fire_mat.shader = FIRE_SHADER
		_fire_quad = QuadMesh.new()
		_fire_quad.size = Vector2(1.0, 1.0)
	var root := Node3D.new()
	root.position = at
	# 큰 불은 혀 여러 개(가운데 큰 것 + 둘레 작은 것들)로 나눈다 — 판 하나를 키우면 한 덩어리 빛으로 보인다
	var tongues: Array[Vector4] = [Vector4(0, 0, r, h)]
	if r > 0.5:
		var n := clampi(int(round(r / 0.3)), 3, 7)
		tongues = [Vector4(0, 0, r * 0.55, h)]
		for k in n:
			var a := TAU * float(k) / float(n) + 0.4
			var d := r * 0.5
			tongues.append(Vector4(cos(a) * d, sin(a) * d, r * 0.4, h * (0.55 + 0.25 * float((k * 7) % 3) / 2.0)))
	for t: Vector4 in tongues:
		var mi := MeshInstance3D.new()
		mi.mesh = _fire_quad
		mi.material_override = _fire_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hq := t.w * 1.6
		mi.scale = Vector3(t.z * 2.8, hq, 1.0)
		mi.position = Vector3(t.x, hq * 0.5 - t.w * 0.08, t.y)
		root.add_child(mi)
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
