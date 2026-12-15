class_name ContourMesh
extends RefCounted
## 걷는 곳 모양으로 매끈한 바닥·벽을 짓는다(던전용).
##
## 1) 지도 모양(areas)을 격자점에 0/1로 굽고 2) 흐리게 해 0~1 값장을 만든 뒤
## 3) 0.5 등고선(마칭 스퀘어)으로 바닥 다각형과 벽 띠를 만든다.
## 상자를 쌓던 벽의 톱니가 없어지고 모서리가 둥글어진다. 걷기 판정(NavGrid)은 건드리지 않는다.
## 벽 높이는 '걷는 곳이 카메라 쪽에 있나'로 정한다: 카메라와 바닥 사이에 선 벽(앞벽)은 낮게 → 캐릭터를 가리지 않음.

const ISO := 0.5

var cell := 0.5
var origin := Vector2.ZERO          ## 격자점 (0, 0)의 월드 좌표
var w := 0                          ## 격자점 수(가로)
var h := 0
var v := PackedFloat32Array()       ## 격자점 값 0~1(흐린 뒤)
var look := PackedInt32Array()      ## 격자점마다 바닥 모양 번호(-1 = 밖)
var looks: Array[String] = []


## m의 걷는 곳을 굽는다. heights = 바닥 모양별 높이(겹칠 때 높은 쪽이 보임), blur = 흐림 반지름(격자 칸).
func bake(m: MapDef, cell_size: float, blur: int, heights: Dictionary) -> void:
	cell = cell_size
	var box := m.bounds.grow(4.0)
	origin = (box.position / cell).floor() * cell
	w = ceili((box.end.x - origin.x) / cell) + 1
	h = ceili((box.end.y - origin.y) / cell) + 1
	v.resize(w * h)
	v.fill(0.0)
	look.resize(w * h)
	look.fill(-1)
	var best := PackedFloat32Array()
	best.resize(w * h)
	best.fill(-1e9)
	for s in m.areas:
		var li := looks.find(s.look)
		if li < 0:
			looks.append(s.look)
			li = looks.size() - 1
		var lh := float(heights.get(s.look, 0.0))
		var x0 := clampi(floori((s.bbox.position.x - origin.x) / cell), 0, w - 1)
		var x1 := clampi(ceili((s.bbox.end.x - origin.x) / cell), 0, w - 1)
		var y0 := clampi(floori((s.bbox.position.y - origin.y) / cell), 0, h - 1)
		var y1 := clampi(ceili((s.bbox.end.y - origin.y) / cell), 0, h - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				if s.contains(origin + Vector2(x, y) * cell):
					var i := y * w + x
					v[i] = 1.0
					if lh > best[i]:
						best[i] = lh
						look[i] = li
	for _pass in 2:
		_box_blur(blur)


func _box_blur(r: int) -> void:
	if r <= 0:
		return
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	var k := 1.0 / float(2 * r + 1)
	for y in h:
		var row := y * w
		for x in w:
			var s := 0.0
			for d in range(-r, r + 1):
				s += v[row + clampi(x + d, 0, w - 1)]
			tmp[row + x] = s * k
	for y in h:
		for x in w:
			var s := 0.0
			for d in range(-r, r + 1):
				s += tmp[clampi(y + d, 0, h - 1) * w + x]
			v[y * w + x] = s * k


## 값장의 기울기 방향(값이 커지는 쪽 = 걷는 곳 안쪽), 길이 1.
func inward(p: Vector2) -> Vector2:
	var e := cell
	var g := Vector2(sample(p + Vector2(e, 0)) - sample(p - Vector2(e, 0)), sample(p + Vector2(0, e)) - sample(p - Vector2(0, e)))
	return g.normalized() if g.length_squared() > 1e-10 else Vector2.ZERO


func sample(p: Vector2) -> float:
	var f := (p - origin) / cell
	var x := clampi(floori(f.x), 0, w - 2)
	var y := clampi(floori(f.y), 0, h - 2)
	var fx := clampf(f.x - x, 0.0, 1.0)
	var fy := clampf(f.y - y, 0.0, 1.0)
	var a := v[y * w + x]
	var b := v[y * w + x + 1]
	var c := v[(y + 1) * w + x]
	var d := v[(y + 1) * w + x + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


# ------------------------------------------------------------------ 바닥

## 바닥 메시: [[모양 이름, ArrayMesh], ...]. 꽉 찬 칸은 가로로 이어 붙여 큰 사각형 하나로(삼각형 수 절약).
## chunk(m) 단위로 나눠 화면 밖 조각은 그리지 않게 한다. heights = 모양별 높이.
func floor_meshes(chunk: float, heights: Dictionary) -> Array:
	var tools: Dictionary = {}
	var per_chunk := maxi(1, roundi(chunk / cell))
	for y in h - 1:
		var x := 0
		while x < w - 1:
			var i := y * w + x
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + w + 1]
			var d := v[i + w]
			if a < ISO and b < ISO and c < ISO and d < ISO:
				x += 1
				continue
			var li := _cell_look(i)
			if a >= ISO and b >= ISO and c >= ISO and d >= ISO:
				# 꽉 찬 칸: 같은 모양·같은 조각 안에서 오른쪽으로 이어지는 만큼 한 사각형
				var x_end := x + 1
				while x_end < w - 1 and x_end % per_chunk != 0:
					var j := y * w + x_end
					if v[j] < ISO or v[j + 1] < ISO or v[j + w] < ISO or v[j + w + 1] < ISO or _cell_look(j) != li:
						break
					x_end += 1
				var p0 := origin + Vector2(x, y) * cell
				var p1 := origin + Vector2(x_end, y + 1) * cell
				var st := _tool(tools, li, p0, chunk)
				var yy := float(heights.get(looks[li], 0.0))
				_tri(st, p0, Vector2(p1.x, p0.y), p1, yy)
				_tri(st, p0, p1, Vector2(p0.x, p1.y), yy)
				x = x_end
				continue
			# 경계 칸: 네 모서리를 돌며 안쪽 모서리와 등고선이 지나는 점으로 다각형
			var poly := _cell_poly(x, y)
			var st2 := _tool(tools, li, poly[0], chunk)
			var y2 := float(heights.get(looks[li], 0.0))
			for k in range(1, poly.size() - 1):
				_tri(st2, poly[0], poly[k], poly[k + 1], y2)
			x += 1
	var out: Array = []
	for key: String in tools:
		out.append([looks[int(key.get_slice("|", 0))], (tools[key] as SurfaceTool).commit()])
	return out


func _cell_look(i: int) -> int:
	var best := -1
	var bv := -1.0
	for j: int in [i, i + 1, i + w, i + w + 1]:
		if look[j] >= 0 and v[j] > bv:
			bv = v[j]
			best = look[j]
	if best >= 0:
		return best
	# 흐림 때문에 안쪽이 된 바깥 점: 가까운 원래 안쪽 점의 모양
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var j := i + dy * w + dx
				if j >= 0 and j < look.size() and look[j] >= 0:
					return look[j]
	return 0


func _tool(tools: Dictionary, li: int, p: Vector2, chunk: float) -> SurfaceTool:
	var key := "%d|%d|%d" % [li, floori(p.x / chunk), floori(p.y / chunk)]
	if not tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		tools[key] = st
	return tools[key]


## 칸 (x, y)의 안쪽 다각형(모서리 순서 0 → 1 → 2 → 3).
func _cell_poly(x: int, y: int) -> PackedVector2Array:
	var pts := _corners(x, y)
	var vals := _vals(x, y)
	var poly := PackedVector2Array()
	for k in 4:
		var n := (k + 1) % 4
		if vals[k] >= ISO:
			poly.append(pts[k])
		if (vals[k] >= ISO) != (vals[n] >= ISO):
			poly.append(pts[k].lerp(pts[n], (ISO - vals[k]) / (vals[n] - vals[k])))
	return poly


func _corners(x: int, y: int) -> PackedVector2Array:
	var p := origin + Vector2(x, y) * cell
	return PackedVector2Array([p, p + Vector2(cell, 0), p + Vector2(cell, cell), p + Vector2(0, cell)])


func _vals(x: int, y: int) -> PackedFloat32Array:
	var i := y * w + x
	return PackedFloat32Array([v[i], v[i + 1], v[i + w + 1], v[i + w]])


func _tri(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, y: float) -> void:
	# 위에서 봤을 때 앞면이 되게(MapView._tri와 같은 규칙)
	if (b - a).cross(c - a) < 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(Vector3(a.x, y, a.y))
	st.add_vertex(Vector3(b.x, y, b.y))
	st.add_vertex(Vector3(c.x, y, c.y))


# ------------------------------------------------------------------ 벽

## 등고선을 따라 벽 띠(안쪽 면 + 윗면 + 바깥 면)를 짓는다.
## cam_dir = 땅에서 본 카메라 쪽 방향. tall/low = 뒷벽/앞벽 높이, thick = 두께.
func wall_mesh(cam_dir: Vector2, tall: float, low: float, thick: float, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in h - 1:
		for x in w - 1:
			var vals := _vals(x, y)
			var ins := 0
			for k in 4:
				if vals[k] >= ISO:
					ins += 1
			if ins == 0 or ins == 4:
				continue
			var pts := _corners(x, y)
			# 모서리를 돌며 '안→밖' 교차점과 다음 '밖→안' 교차점을 잇는다
			var cross_pts := PackedVector2Array()
			var cross_out: Array[bool] = []
			for k in 4:
				var n := (k + 1) % 4
				if (vals[k] >= ISO) != (vals[n] >= ISO):
					cross_pts.append(pts[k].lerp(pts[n], (ISO - vals[k]) / (vals[n] - vals[k])))
					cross_out.append(vals[k] >= ISO)
			for j in cross_pts.size():
				if not cross_out[j]:
					continue
				var a := cross_pts[j]
				var b := cross_pts[(j + 1) % cross_pts.size()]
				if a.distance_squared_to(b) < 1e-6:
					continue
				_wall_seg(st, a, b, cam_dir, tall, low, thick)
	return st.commit()   # 벽 재질은 세계 좌표 삼면 투영이라 UV·접선이 필요 없다


func wall_height(p: Vector2, n: Vector2, cam_dir: Vector2, tall: float, low: float) -> float:
	# n·cam_dir < 0 → 걷는 곳이 카메라 반대편 = 이 벽이 카메라와 바닥 사이(앞벽) → 낮게
	var t := smoothstep(-0.45, 0.1, n.dot(cam_dir))
	# 뒷벽 높이에 약간의 들쭉날쭉(같은 자리는 늘 같은 값)
	var jag := 0.35 * sin(p.x * 0.73 + p.y * 0.41) * sin(p.x * 0.29 - p.y * 0.67)
	return lerpf(low, tall + jag, t)


func _wall_seg(st: SurfaceTool, a: Vector2, b: Vector2, cam_dir: Vector2, tall: float, low: float, thick: float) -> void:
	var na := inward(a)
	var nb := inward(b)
	if na == Vector2.ZERO or nb == Vector2.ZERO:
		var seg_n := (b - a).orthogonal().normalized()
		na = seg_n
		nb = seg_n
	var ha := wall_height(a, na, cam_dir, tall, low)
	var hb := wall_height(b, nb, cam_dir, tall, low)
	var ao := a - na * thick
	var bo := b - nb * thick
	var base := -0.05
	# 안쪽 면(걷는 곳을 바라봄)
	_quad(st, Vector3(a.x, base, a.y), Vector3(b.x, base, b.y), Vector3(b.x, hb, b.y), Vector3(a.x, ha, a.y),
		Vector3(na.x, 0, na.y), Vector3(nb.x, 0, nb.y))
	# 윗면
	_quad(st, Vector3(a.x, ha, a.y), Vector3(b.x, hb, b.y), Vector3(bo.x, hb, bo.y), Vector3(ao.x, ha, ao.y),
		Vector3.UP, Vector3.UP)
	# 바깥 면(앞벽은 카메라가 이쪽을 본다)
	_quad(st, Vector3(ao.x, ha, ao.y), Vector3(bo.x, hb, bo.y), Vector3(bo.x, base, bo.y), Vector3(ao.x, base, ao.y),
		Vector3(-na.x, 0, -na.y), Vector3(-nb.x, 0, -nb.y))


## 네 점 사각형. 법선 방향에서 봤을 때 앞면이 되도록 감는 방향을 맞춘다(Godot 앞면 = 시계 방향).
func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n0: Vector3, n1: Vector3) -> void:
	var want := (n0 + n1).normalized()
	var geo := (p1 - p0).cross(p2 - p0)
	if geo.length_squared() < 1e-12:
		geo = (p2 - p0).cross(p3 - p0)
	# 시계 방향 앞면: (p1-p0)×(p2-p0)가 바깥 법선과 반대 방향이어야 한다
	var flip := geo.dot(want) > 0.0
	var verts: Array[Vector3] = [p0, p1, p2, p0, p2, p3]
	var norms: Array[Vector3] = [n0, n1, n1, n0, n1, n0]
	if flip:
		verts = [p0, p2, p1, p0, p3, p2]
		norms = [n0, n1, n1, n0, n0, n1]
	for i in 6:
		st.set_normal(norms[i])
		st.add_vertex(verts[i])
