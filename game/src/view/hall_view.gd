class_name HallView
extends Node3D
## 안팎이 한 지도인 건물(g1.3.178, 지상 던전 기준서 v1 3장 「들어가면 지붕이 걷힌다」).
## 지도 데이터는 바닥만 적는다: 같은 bld를 가진 바닥(areas)의 합 = 건물 하나. 여기서 그 둘레를 따라 벽·지붕·문을 짓는다.
##  벽: 건물 안쪽 깊이(F, 안 + / 밖 -)의 0 등고선. 바로 밖이 다른 걷는 곳이면 벽을 세우지 않는다 = 문 자리
##  지붕: F를 따라 안으로 갈수록 높아지는 계단식 고리(시대 양식 — 뾰족 지붕·첨탑 없음) + 합금 늑골. holes = 하늘로 뚫린 자리
##  가림: 주인공이 안이면 그 건물 지붕과 카메라 쪽 벽 윗부분을 걷고, 밖인데 건물 뒤면 둘레만 넓게 뚫는다
##  문: 닫힌 문(MapDef.doors)은 옆으로 미끄러지는 합금 문짝

const WALL := 1.2           ## 벽 두께(걷는 곳 밖으로)
const STUB := 0.9           ## 안에 들어갔을 때 카메라 쪽에 남는 벽 밑동
const EAVE := 1.7           ## 처마(걷는 곳 가장자리에서 밖으로)
const TIER_W := 2.3         ## 지붕 한 단 너비
const WALL_CELL := 0.5
const ROOF_CELL := 1.0
const COURSE := TIER_W / 3.0 ## 지붕 판 한 줄(겹쳐 얹은 판석 줄)
const COURSE_UP := 0.1      ## 판 한 줄이 아랫줄 위로 얹힌 높이
const RIB_GAP := 4.8        ## 늑골 간격(벽·지붕)
const BLOCK_H := 0.82       ## 벽 돌 한 켜 높이
const BLOCK_OUT := 0.07     ## 돌이 줄눈보다 나온 만큼
const LAMP_GAP := 9.5       ## 안쪽 벽 등불 간격
const FADE_IN := 2.8        ## 걷히는 빠르기(1초에)
const BEHIND_R := 9.0       ## 건물 뒤에 섰을 때 뚫는 반지름(g1.3.200: 5.5면 등불 뜰 남쪽에서 회랑 지붕이 보스 싸움을 가렸다)
const FAR := -99.0

class Hall:
	var id := ""
	var h := 4.0
	var tier := 0.8
	var arcade := false
	var cellar := false                ## 지하 방: 지붕 없음(카메라 쪽 벽은 밑동만), 바깥 치장 없음
	var parapet := false               ## 높은 곳 난간: 허리 높이 벽 + 바깥으로 떨어지는 몸통
	var holes: Array[Vector3] = []
	var shapes: Array[MapShape] = []
	var others: Array[MapShape] = []
	var org := Vector2.ZERO
	var w := 0
	var hh := 0
	var f := PackedFloat32Array()      ## WALL_CELL 격자점의 안쪽 깊이
	var tops: Array[ShaderMaterial] = []   ## 지붕·카메라 쪽 벽 윗부분(들어가면 걷힘)
	var backs: Array[ShaderMaterial] = []  ## 나머지 벽
	var deep := 0.0                    ## 가장 깊은 안쪽 깊이(건물 크기)
	var floor_style := "slab"          ## 바닥 무늬(EnvKit.HALL_FLOOR) · 무늬 가운데 · 재가 덮은 정도
	var floor_c := Vector2.ZERO
	var rank := -1                     ## 바닥이 깔리는 차례(_floor_rank)
	var ash := 0.3
	var hang: Array = []               ## 안쪽 벽에 거는 것(모델 이름, 돌아가며)
	var near: Array[Hall] = []         ## 맞닿은 건물(겹친 자리의 지붕을 나눠 가진다)
	var k := 0.0                       ## 걷힌 정도(안)
	var b := 0.0                       ## 뚫린 정도(건물 뒤)

	func depth(p: Vector2) -> float:
		var q := (p - org) / WALL_CELL
		var x := floori(q.x)
		var y := floori(q.y)
		if x < 0 or y < 0 or x >= w - 1 or y >= hh - 1:
			return FAR
		var fx := q.x - x
		var fy := q.y - y
		var i := y * w + x
		return lerpf(lerpf(f[i], f[i + 1], fx), lerpf(f[i + w], f[i + w + 1], fx), fy)

	## 깊이가 커지는 쪽(안쪽), 길이 1
	func inward(p: Vector2) -> Vector2:
		var e := WALL_CELL
		return Vector2(depth(p + Vector2(e, 0)) - depth(p - Vector2(e, 0)), depth(p + Vector2(0, e)) - depth(p - Vector2(0, e))).normalized()

	## 지붕 깊이(처마 끝 = 0): 구멍 쪽으로도 낮아진다
	func roof_d(p: Vector2) -> float:
		var d := depth(p) + EAVE
		for c in holes:
			d = minf(d, p.distance_to(Vector2(c.x, c.y)) - c.z)
		if d > 0.0:
			for o in near:   # 이음이 옆 건물 안으로 파고든 자리: 큰 건물 지붕만 남긴다(방 안에 남의 지붕이 남지 않게)
				if o.deep > deep:
					d = minf(d, 0.4 - o.depth(p) * 3.0)
		return d

	func roof_y(d: float) -> float:
		return level_y(floori(maxf(d, 0.0) / COURSE + 0.001))

	## 지붕 판 j번째 줄의 높이(세 줄마다 한 단 올라선다)
	func level_y(j: int) -> float:
		@warning_ignore("integer_division")
		return h + tier * (j / 3) + COURSE_UP * (j % 3)


var halls: Array[Hall] = []
var parts: Dictionary = {}       ## 건물 id → 벽·지붕 메시들(옥탑 난간이 무너질 때 ArenaView가 내린다, g1.3.231)
var _doors: Dictionary = {}      ## 문 id → [왼짝, 오른짝, 옆 방향, 폭]
var _mv: MapView
var _cam := Vector2(0, 1)
var _sts: Dictionary = {}
var _tint := Color.WHITE     ## 지금 붙이는 면의 꼭짓점 색(돌마다·판마다 조금씩 다르게)
var _rng := RandomNumberGenerator.new()


## 벽·지붕을 짓기 전에 건물마다 안쪽 깊이만 굽는다(가장자리 꾸밈이 건물을 피하는 데 먼저 쓴다).
func prepare(map: MapDef) -> void:
	for bd in map.buildings:
		var hl := Hall.new()
		hl.id = str(bd["id"])
		hl.h = float(bd.get("h", 4.0)) + 0.03 * halls.size()   # 맞닿은 지붕끼리 깜빡이지 않게 몇 cm씩 다르게
		hl.tier = float(bd.get("tier", 0.8))
		hl.arcade = str(bd.get("style", "")) == "arcade"
		hl.cellar = str(bd.get("style", "")) == "cellar"
		hl.parapet = str(bd.get("style", "")) == "parapet"
		if hl.parapet:
			hl.h = STUB
		hl.floor_style = str(bd.get("floor", "slab"))
		hl.ash = float(bd.get("ash", 0.3))
		hl.hang = bd.get("hang", [])
		if bd.has("center"):
			hl.floor_c = Vector2(float(bd["center"][0]), float(bd["center"][1]))
		for c: Array in bd.get("holes", []):
			hl.holes.append(Vector3(float(c[0]), float(c[1]), float(c[2])))
		var box := Rect2()
		for a in map.areas:
			if a.bld != hl.id:
				hl.others.append(a)
				continue
			box = a.bbox if hl.shapes.is_empty() else box.merge(a.bbox)
			hl.shapes.append(a)
		if hl.shapes.is_empty():
			continue
		box = box.grow(5.0)
		hl.others = hl.others.filter(func(a: MapShape) -> bool: return a.bbox.intersects(box))
		hl.org = box.position.snappedf(WALL_CELL)
		hl.w = ceili(box.size.x / WALL_CELL) + 2
		hl.hh = ceili(box.size.y / WALL_CELL) + 2
		hl.f.resize(hl.w * hl.hh)
		hl.f.fill(-9.0)
		for a in hl.shapes:
			var r := Rect2(a.bbox.grow(5.0).position - hl.org, a.bbox.size + Vector2(10, 10))
			for y in range(maxi(0, floori(r.position.y / WALL_CELL)), mini(hl.hh, ceili(r.end.y / WALL_CELL) + 1)):
				for x in range(maxi(0, floori(r.position.x / WALL_CELL)), mini(hl.w, ceili(r.end.x / WALL_CELL) + 1)):
					var i := y * hl.w + x
					hl.f[i] = maxf(hl.f[i], a.sdf(hl.org + Vector2(x, y) * WALL_CELL))
					hl.deep = maxf(hl.deep, hl.f[i])
		halls.append(hl)


## 가장 가까운 건물의 안쪽 깊이(m, 안 + / 밖 -). 멀면 FAR.
func depth(p: Vector2) -> float:
	var best := FAR
	for hl in halls:
		best = maxf(best, hl.depth(p))
	return best


## 아래 내려다보이는 지붕만(등탑 위에서 본 수도원, 충돌·가림 없음).
func build_roofs(mv: MapView, map: MapDef) -> void:
	prepare(map)
	_mv = mv
	_cam = mv.cam_dir
	_link_near()
	for hl in halls:
		_roof(hl)
	halls.clear()   # 자리마다 가림을 재지 않는다


## 건물이 없는 던전의 문만 짓는다(도면 던전의 빗장 문·잠긴 문).
func build_doors(mv: MapView, map: MapDef) -> void:
	_mv = mv
	for dr in map.doors:
		_door(dr)
	for fl in map.floors:   # 건물이 아닌 던전의 방바닥(tools/maps/pave.py)
		_floor_disc(fl)


func _link_near() -> void:
	for hl in halls:
		for o in halls:
			if o != hl and Rect2(o.org, Vector2(o.w, o.hh) * WALL_CELL).intersects(Rect2(hl.org, Vector2(hl.w, hl.hh) * WALL_CELL)):
				hl.near.append(o)


func build(mv: MapView, map: MapDef) -> void:
	_mv = mv
	_cam = mv.cam_dir
	_rng.seed = hash(map.id)
	_link_near()
	for hl in halls:
		_floor(hl, FLOOR_Y + FLOOR_STEP * _floor_rank(hl))
		_walls(hl)
		if not hl.cellar and not hl.parapet:
			_roof(hl)
	for fl in map.floors:
		_floor_disc(fl)
	for dr in map.doors:
		_door(dr)
	_room_lights(map)
	_build_fires(map)


## 안쪽 바닥: 벽 밑까지 또렷하게 깔린다(들판 바닥은 가장자리가 잡음으로 풀어져 벽 앞에 흙이 드러났다).
## g1.3.200: 건물 쓰임새마다 다른 바닥(hall_floor.gdshader). 꼭짓점 색 r = 벽까지 거리 / 4m → 벽 밑에 재가 쌓인다.
const FLOOR_Y := 0.034
const FLOOR_STEP := 0.004   ## 겹친 건물의 바닥이 같은 높이면 줄무늬로 깜빡였다(12-24 보루 담 위와 계단탑) → 한 켜씩 띄운다
var _floor_mats: Array[ShaderMaterial] = []

## 겹친 이웃 사이의 바닥 차례: 담 위 길이 맨 아래, 방은 그 위. 이웃끼리 같은 값이 없다.
func _floor_rank(hl: Hall) -> int:
	if hl.rank < 0:
		hl.rank = 0 if hl.parapet else 1
		var taken: Array[int] = []
		for o in hl.near:
			taken.append(o.rank)
		while taken.has(hl.rank):
			hl.rank += 1
	return hl.rank


func _floor(hl: Hall, lift: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(0, hl.hh - 2, 2):
		for x in range(0, hl.w - 2, 2):
			var pts: Array[Vector2] = []
			var ok := 0
			for o: Vector2i in [Vector2i(0, 0), Vector2i(2, 0), Vector2i(2, 2), Vector2i(0, 2)]:
				pts.append(hl.org + Vector2(x + o.x, y + o.y) * WALL_CELL)
				ok += 1 if hl.f[(y + o.y) * hl.w + x + o.x] > 0.0 else 0
			if ok == 4:
				_floor_fan(st, hl, PackedVector2Array(pts))
			elif ok > 0:
				var poly := PackedVector2Array()
				for i in 4:   # 네모를 깊이 -0.2에서 자른다
					var j := (i + 1) % 4
					var a := hl.depth(pts[i]) + 0.2
					var b := hl.depth(pts[j]) + 0.2
					if a >= 0.0:
						poly.append(pts[i])
					if (a >= 0.0) != (b >= 0.0):
						poly.append(pts[i].lerp(pts[j], a / (a - b)))
				_floor_fan(st, hl, poly)
	_add_floor(st.commit(), _mv.kit.hall_floor(hl.floor_style, hl.floor_c, hl.ash), lift)


func _floor_fan(st: SurfaceTool, hl: Hall, poly: PackedVector2Array) -> void:
	for i in range(1, poly.size() - 1):
		for p: Vector2 in [poly[0], poly[i], poly[i + 1]]:
			st.set_color(Color(clampf(hl.depth(p) / 4.0, 0.0, 1.0), 0, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, 0.0, p.y))


func _add_floor(mesh: Mesh, mat: ShaderMaterial, y: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = y
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_floor_mats.append(mat)


## 건물이 아닌 뜰·꼭대기에 까는 바닥(지도 floors: {style, at, r, ash}). pts가 있으면 그 다각형 모양으로 깐다(g1.3.208 성채 골목 마당).
func _floor_disc(fl: Dictionary) -> void:
	var at := MapDef.marker_pos(fl)
	var r := float(fl.get("r", 8.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := PackedVector2Array()
	if fl.has("pts"):
		var pts := PackedVector2Array()
		for p: Array in fl["pts"]:
			pts.append(Vector2(float(p[0]), float(p[1])))
		var idx := Geometry2D.triangulate_polygon(pts)
		for t in range(0, idx.size(), 3):   # 위를 보게 도는 방향을 맞춘다
			var a := pts[idx[t]]
			var b := pts[idx[t + 1]]
			var c := pts[idx[t + 2]]
			tris.append_array(PackedVector2Array([a, b, c] if (b - a).cross(c - a) > 0.0 else [a, c, b]))
		r = 0.0
	else:
		var n := 48
		for i in n:
			tris.append_array(PackedVector2Array([at, at + Vector2.from_angle(TAU * i / n) * r, at + Vector2.from_angle(TAU * (i + 1) / n) * r]))
	for p in tris:
		st.set_color(Color.WHITE)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(p.x, 0.0, p.y))
	_add_floor(st.commit(), _mv.kit.hall_floor(str(fl.get("style", "ring")), at, float(fl.get("ash", 0.35)), r), float(fl.get("y", 0.05)))


# ------------------------------------------------------------------ 면 모으기

func _st(part: String) -> SurfaceTool:
	if not _sts.has(part):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sts[part] = st
	return _sts[part]


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n0: Vector3, n1: Vector3) -> void:
	_tri(st, p0, p1, p2, n0, n1, n1)
	_tri(st, p0, p2, p3, n0, n1, n0)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:   # Godot 앞면 = 시계 방향
		var t := b
		b = c
		c = t
		t = nb
		nb = nc
		nc = t
	st.set_color(_tint)
	st.set_normal(na)
	st.add_vertex(a)
	st.set_color(_tint)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_color(_tint)
	st.set_normal(nc)
	st.add_vertex(c)


## 세운 띠: 땅 위 두 점(a, b)을 y0~y1로. n = 보이는 쪽
func _strip(st: SurfaceTool, a: Vector2, b: Vector2, y0: float, y1: float, na: Vector2, nb: Vector2) -> void:
	_quad(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), Vector3(na.x, 0, na.y), Vector3(nb.x, 0, nb.y))


func _cap(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	_quad(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), Vector3(d.x, y, d.y), Vector3.UP, Vector3.UP)


## 기둥·늑골 상자: 가운데 c, 앞 방향 n, 너비 wid, 깊이 dep
func _post(st: SurfaceTool, c: Vector2, n: Vector2, wid: float, dep: float, y0: float, y1: float) -> void:
	var t := n.orthogonal() * wid * 0.5
	var m := n * dep * 0.5
	var q := PackedVector2Array([c - t - m, c + t - m, c + t + m, c - t + m])
	var ns := [-n, t.normalized(), n, -t.normalized()]
	for i in 4:
		_strip(st, q[i], q[(i + 1) % 4], y0, y1, ns[i], ns[i])
	_cap(st, q[0], q[1], q[2], q[3], y1)


## 모은 면을 그 건물 재질로 붙인다. top = 걷히는 쪽
func _flush(hl: Hall, names: Dictionary) -> void:
	if not parts.has(hl.id):
		parts[hl.id] = []
	for part: String in _sts:
		var mesh := (_sts[part] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		var top := part.begins_with("top")
		var mat := (_mv.kit.occ_variant(_mv.kit.named(str(names[part.get_slice(":", 1)]))) as ShaderMaterial).duplicate() as ShaderMaterial
		(hl.tops if top else hl.backs).append(mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if top else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		(parts[hl.id] as Array).append(mi)
		if top and part.get_slice(":", 1) in ["roof", "stone"]:
			# 지붕을 걷어도 하늘빛은 안으로 들지 않는다: 그림자만 드리우는 사본(걷히지 않음)
			var sh := MeshInstance3D.new()
			sh.mesh = mesh
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			add_child(sh)
	_sts.clear()


# ------------------------------------------------------------------ 벽

const MATS := {"stone": "abbey_stone", "alloy": "abbey_alloy", "roof": "abbey_roof", "trim": "abbey_trim"}


func _open_at(hl: Hall, p: Vector2) -> bool:
	for a in hl.others:
		if a.bbox.has_point(p) and a.contains(p):
			return true
	return false


func _walls(hl: Hall) -> void:
	var c0 := Vector2.ZERO
	var r0 := -1.0
	if hl.arcade:
		for a in hl.shapes:
			if a.r0 > 0.0:
				c0 = a.center
				r0 = a.r0
	var ribs: Array[Vector2] = []
	var cols: Array[Vector2] = []
	var solid: Array = []
	var lamps: Array[Vector2] = []
	var hung: Array[Vector2] = []
	for seg: Array in _iso(hl, 0.0, WALL_CELL, func(p: Vector2) -> float: return hl.depth(p)):
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var na := hl.inward(a)
		var nb := hl.inward(b)
		var mid := (a + b) * 0.5
		var n := (na + nb).normalized()
		if n == Vector2.ZERO or _open_at(hl, mid - n * 0.6):
			continue
		if na.dot(n) < 0.5: na = n
		if nb.dot(n) < 0.5: nb = n
		var ao := a - na * WALL
		var bo := b - nb * WALL
		if r0 > 0.0 and mid.distance_to(c0) < r0 + 0.6:
			# 뜰을 보는 회랑: 낮은 난간 + 기둥 → 안에서 뜰이, 뜰에서 회랑이 보인다(기준서 3장 3)
			var st := _st("low:stone")
			_strip(st, a, b, -0.05, 0.75, na, nb)
			_strip(st, ao, bo, -0.05, 0.75, -na, -nb)
			_cap(st, a, b, bo, ao, 0.75)
			var pc := mid - n * WALL * 0.5
			if _spaced(cols, pc, 3.9):
				_post(_st("low:stone"), pc, n, 0.85, 0.85, 0.0, 1.05)
				_post(_st("top:stone"), pc, n, 0.56, 0.56, 1.05, hl.h)
				_post(_st("top:alloy"), pc, n, 0.74, 0.74, hl.h - 0.5, hl.h - 0.2)
			continue
		var front := (-n).dot(_cam) > 0.2   # 카메라와 방 사이에 선 벽
		solid.append(seg)
		_tint = JOINT
		var up := "top:stone" if front else "low:stone"
		_strip(_st("low:stone"), a, b, -0.05, STUB, na, nb)
		_strip(_st("low:stone"), ao - na * 0.12, bo - nb * 0.12, -0.05, 0.5, -na, -nb)   # 바깥 굽도리
		_cap(_st("low:stone"), ao - na * 0.12, bo - nb * 0.12, bo, ao, 0.5)
		_strip(_st("low:stone"), ao, bo, 0.5, STUB, -na, -nb)
		if hl.parapet:
			# 난간 밖은 낭떠러지: 몸통이 아래 안개로 내려간다. 난간 위엔 합금 테와 낮은 기둥
			_tint = Color(0.55, 0.55, 0.58)
			_strip(_st("low:stone"), ao, bo, -7.0, -0.05, -na, -nb)
			_tint = Color.WHITE
			var t0 := na * -(WALL * 0.5 - 0.22)
			var t1 := nb * -(WALL * 0.5 - 0.22)
			var u0 := na * -(WALL * 0.5 + 0.22)
			var u1 := nb * -(WALL * 0.5 + 0.22)
			_strip(_st("low:alloy"), a + t0, b + t1, STUB, STUB + 0.12, na, nb)
			_strip(_st("low:alloy"), a + u0, b + u1, STUB, STUB + 0.12, -na, -nb)
			_cap(_st("low:alloy"), a + t0, b + t1, b + u1, a + u0, STUB + 0.12)
			_tint = Color(0.9, 0.9, 0.92)
			_cap(_st("low:stone"), a, b, bo, ao, STUB)
			_tint = Color.WHITE
			if _spaced(ribs, mid, RIB_GAP * 0.8):
				_post(_st("low:stone"), mid - n * WALL * 0.5, n, 0.7, WALL + 0.24, -7.0, 1.35)
				_post(_st("low:alloy"), mid - n * WALL * 0.5, n, 0.8, WALL + 0.34, 1.1, 1.22)
			continue
		if hl.cellar and front:
			_tint = Color(0.9, 0.9, 0.92)
			_cap(_st("low:stone"), a, b, bo, ao, STUB)
			_tint = Color.WHITE
			continue
		_tint = Color(0.9, 0.9, 0.92)
		_cap(_st("low:stone"), a, b, bo, ao, STUB)
		_tint = JOINT
		_strip(_st(up), a, b, STUB, hl.h, na, nb)
		_strip(_st(up), ao, bo, STUB, hl.h, -na, -nb)
		_tint = Color(0.9, 0.9, 0.92)
		_cap(_st(up), a, b, bo, ao, hl.h - 0.02)
		_tint = Color.WHITE
		# 처마 밑 합금 띠(안팎)
		var al := "top:alloy" if front else "low:alloy"
		for s: float in [0.05, -(WALL + 0.05)]:
			var sg := 1.0 if s > 0.0 else -1.0
			_strip(_st(al), a + na * s, b + nb * s, hl.h - 0.75, hl.h - 0.45, na * sg, nb * sg)
			_cap(_st(al), a + na * s, b + nb * s, b + nb * (s - 0.05 * sg), a + na * (s - 0.05 * sg), hl.h - 0.45)
		if _spaced(ribs, mid, RIB_GAP):
			_post(_st("low:alloy"), mid - n * (WALL + 0.14), n, 0.42, 0.42, 0.0, STUB)
			_post(_st(al), mid - n * (WALL + 0.14), n, 0.36, 0.36, STUB, hl.h)
			_post(_st("low:stone"), mid + n * 0.1, n, 0.5, 0.3, 0.0, STUB)
			_post(_st(up), mid + n * 0.1, n, 0.42, 0.26, STUB, hl.h - 0.75)
		if n.dot(_cam) > 0.55 and _spaced(lamps, mid, LAMP_GAP):
			_lamp(mid, n)
			hung.append(mid)
	if not hl.hang.is_empty():
		_hang(hl, solid, hung)
	for ch: PackedVector2Array in _chains(solid):
		_blocks(hl, ch)
	# 문 자리 끝막이: 벽이 끊긴 자리의 속이 보이지 않게 양 끝에 기둥
	for e: Array in _ends(hl):
		var p: Vector2 = e[0]
		var n: Vector2 = e[1]
		var front := (-n).dot(_cam) > 0.2
		_post(_st("low:stone"), p - n * WALL * 0.5, n, 0.7, WALL + 0.3, 0.0, STUB + 0.1)
		_post(_st("top:stone" if front else "low:stone"), p - n * WALL * 0.5, n, 0.6, WALL + 0.2, STUB + 0.1, minf(hl.h, 3.6))
		_post(_st("top:alloy" if front else "low:alloy"), p - n * WALL * 0.5, n, 0.72, WALL + 0.32, 2.7, 2.95)
	_flush(hl, MATS)


## 안쪽 벽 등불 사이에 거는 것(일식 고리·재색 천). 등불·문에서 떨어진 자리만.
func _hang(hl: Hall, solid: Array, lamps: Array[Vector2]) -> void:
	var taken := lamps.duplicate()
	var k := 0
	for seg: Array in solid:
		var mid := ((seg[0] as Vector2) + (seg[1] as Vector2)) * 0.5
		var n := hl.inward(mid)
		if n.dot(_cam) < 0.6 or _open_at(hl, mid - n * 0.6):
			continue
		var clear := true
		for s: float in [-1.4, 1.4]:   # 양옆 1.4m가 곧은 벽이어야(모서리·문 옆 제외)
			var side := mid + n.orthogonal() * s
			if absf(hl.depth(side)) > 0.25 or _open_at(hl, side - n * 0.6):
				clear = false
		if not clear or not _spaced(taken, mid, 3.3):
			continue
		var model := str(hl.hang[k % hl.hang.size()])
		k += 1
		var node := _mv._model_node(model, mid + n * 0.16, -1.0, _mv.kit.aabb(model).size.y, atan2(n.x, n.y), 0.0)
		node.position.y += minf(hl.h - 0.95, 3.3) - _mv.kit.aabb(model).size.y
		add_child(node)


const JOINT := Color(0.42, 0.42, 0.44)   ## 돌 사이 줄눈(뒤판)


## 안쪽 벽(화면 위쪽) 등불: 합금 받침에 룬 금빛 불 + 바닥을 비추는 빛(가까운 것만 켜짐 — WorldView._budget_lights).
func _lamp(at: Vector2, n: Vector2) -> void:
	var w := at + n * 0.14
	_mv._wall_torch(self, Vector3(w.x, 1.95, w.y), atan2(n.x, n.y), "rune")
	var l := OmniLight3D.new()
	l.position = Vector3(at.x + n.x * 0.9, 2.2, at.y + n.y * 0.9)
	l.light_color = FireFx.LIGHT["rune"]
	l.light_energy = 1.5
	l.omni_range = 9.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.set_meta("flicker", 1.5)
	add_child(l)


## 방 가운데 빛: 촛불 놓인 식탁·초 무더기·화덕 자리마다 작은 불빛(기준서 「어둠 하한」 — 벽 등불만으로는 넓은 홀 가운데가 검었다).
const ROOM_LIGHTS := {"ab_table": [1.25, 1.5, 8.5], "crypt_candles": [0.7, 1.3, 7.5], "ab_hearth": [1.0, 2.0, 10.0], "ab_desk": [1.3, 1.0, 6.5]}

func _room_lights(map: MapDef) -> void:
	var seen: Array[Vector2] = []
	for pr in map.props:
		var spec: Array = ROOM_LIGHTS.get(str(pr.get("m", "")), [])
		if spec.is_empty():
			continue
		var p := MapDef.marker_pos(pr)
		if depth(p) < 0.0 or not _spaced(seen, p, 5.0):
			continue
		var l := OmniLight3D.new()
		l.position = Vector3(p.x, spec[0] + 0.5, p.y)
		l.light_color = FireFx.LIGHT["ember"]
		l.light_energy = spec[1]
		l.omni_range = spec[2]
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.set_meta("flicker", spec[1])
		add_child(l)


## 등고선 조각들을 이어 긴 줄로(돌 켜를 줄 길이로 나누려고). 곧은 자리의 중간 점은 뺀다.
func _chains(segs: Array) -> Array[PackedVector2Array]:
	var at: Dictionary = {}
	for i in segs.size():
		for e: Vector2 in segs[i]:
			var k := Vector2i((e * 100.0).round())
			if not at.has(k):
				at[k] = PackedInt32Array()
			var l: PackedInt32Array = at[k]
			l.append(i)
			at[k] = l
	var used := PackedByteArray()
	used.resize(segs.size())
	var out: Array[PackedVector2Array] = []
	for i in segs.size():
		if used[i]:
			continue
		used[i] = 1
		var line: Array[Vector2] = [segs[i][0], segs[i][1]]
		for side in 2:
			while true:
				var tip: Vector2 = line[-1]
				var next := -1
				for j in (at[Vector2i((tip * 100.0).round())] as PackedInt32Array):
					if not used[j]:
						next = j
				if next < 0:
					break
				used[next] = 1
				var a: Vector2 = segs[next][0]
				line.append(segs[next][1] if a.distance_squared_to(tip) < 0.001 else a)
			line.reverse()
		var thin := PackedVector2Array([line[0]])
		for k in range(1, line.size() - 1):
			var d0 := line[k] - thin[-1]
			if absf(d0.angle_to(line[k + 1] - line[k])) > 0.06 or d0.length() > 6.0:
				thin.append(line[k])
		thin.append(line[-1])
		out.append(thin)
	return out


## 돌 켜: 카메라에서 보이는 면(안쪽 벽의 안, 앞벽의 바깥)에 길이가 제각각인 큰 돌을 줄눈 사이로 조금씩 내밀어 쌓는다.
func _blocks(hl: Hall, line: PackedVector2Array) -> void:
	var cum := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		cum.append(cum[-1] + line[i].distance_to(line[i - 1]))
	var total := cum[-1]
	if total < 0.6:
		return
	var y := 0.0
	while y < maxf(hl.h - 0.8, 0.1):
		var y1 := STUB if y == 0.0 else minf(y + BLOCK_H, hl.h - 0.02)
		var s := 0.0
		while s < total - 0.02:
			var e := s + _rng.randf_range(1.1, 2.5)
			if e > total - 0.7:
				e = total
			_block(hl, line, cum, s + 0.02, e - 0.02, y + 0.02, y1 - 0.02, y == 0.0)
			s = e
		y = y1
	_tint = Color.WHITE


func _block(hl: Hall, line: PackedVector2Array, cum: PackedFloat32Array, s0: float, s1: float, y0: float, y1: float, base: bool) -> void:
	var pts := PackedVector2Array([_along(line, cum, s0)])
	for i in line.size():
		if cum[i] > s0 + 0.05 and cum[i] < s1 - 0.05:
			pts.append(line[i])
	pts.append(_along(line, cum, s1))
	var n := hl.inward(_along(line, cum, (s0 + s1) * 0.5))
	var inner := n.dot(_cam) > -0.2     # 방 안에서 보이는 면
	var front := (-n).dot(_cam) > 0.2
	if hl.cellar and not base:
		for q in pts:
			if (-hl.inward(q)).dot(_cam) > 0.2:
				return
	var o := BLOCK_OUT + _rng.randf_range(-0.03, 0.03)
	var v := _rng.randf_range(0.78, 1.12)
	_tint = Color(v, v * _rng.randf_range(0.97, 1.0), v * _rng.randf_range(0.94, 1.02))
	for face: float in ([1.0, -1.0] if inner and front else [1.0] if inner else [-1.0]):
		if face < 0.0 and base:
			o += 0.1   # 바깥 굽도리 앞으로
		var st := _st("low:stone" if base or not front else "top:stone")
		for i in range(1, pts.size()):
			var na := hl.inward(pts[i - 1])
			var nb := hl.inward(pts[i])
			if na.dot(n) < 0.6: na = n
			if nb.dot(n) < 0.6: nb = n
			var a := pts[i - 1] + (na * o if face > 0.0 else -na * (WALL + o))
			var b := pts[i] + (nb * o if face > 0.0 else -nb * (WALL + o))
			_strip(st, a, b, y0, y1, na * face, nb * face)
			_cap(st, a, b, b - nb * face * o, a - na * face * o, y1)


func _along(line: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Vector2:
	for i in range(1, line.size()):
		if s <= cum[i]:
			return line[i - 1].lerp(line[i], clampf((s - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001), 0.0, 1.0))
	return line[-1]


func _spaced(list: Array[Vector2], p: Vector2, gap: float) -> bool:
	for q in list:
		if q.distance_squared_to(p) < gap * gap:
			return false
	list.append(p)
	return true


## 벽이 문 자리와 만나는 점들 [자리, 안쪽 방향].
func _ends(hl: Hall) -> Array:
	var out: Array = []
	if hl.cellar or hl.parapet:
		return out
	var seen: Array[Vector2] = []
	for seg: Array in _iso(hl, 0.0, WALL_CELL, func(p: Vector2) -> float: return hl.depth(p)):
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var na := hl.inward(a)
		var nb := hl.inward(b)
		var oa := _open_at(hl, a - na * 0.6)
		if oa != _open_at(hl, b - nb * 0.6):
			var p := b if oa else a
			if _spaced(seen, p, 0.9):
				out.append([p, nb if oa else na])
	return out


## val(p) = lev 등고선 조각 [[a, b]…] (cell 격자).
func _iso(hl: Hall, lev: float, cell: float, val: Callable) -> Array:
	var out: Array = []
	var nx := floori((hl.w - 1) * WALL_CELL / cell)
	var ny := floori((hl.hh - 1) * WALL_CELL / cell)
	var row := PackedFloat32Array()
	var next := PackedFloat32Array()
	for x in nx + 1:
		next.append(val.call(hl.org + Vector2(x * cell, 0.0)))
	for y in ny:
		row = next
		next = PackedFloat32Array()
		for x in nx + 1:
			next.append(val.call(hl.org + Vector2(x, y + 1) * cell))
		for x in nx:
			var v := [row[x] - lev, row[x + 1] - lev, next[x + 1] - lev, next[x] - lev]
			if (v[0] > 0.0) == (v[1] > 0.0) and (v[1] > 0.0) == (v[2] > 0.0) and (v[2] > 0.0) == (v[3] > 0.0):
				continue
			var o := hl.org + Vector2(x, y) * cell
			var q := [o, o + Vector2(cell, 0), o + Vector2(cell, cell), o + Vector2(0, cell)]
			var pts: Array[Vector2] = []
			for i in 4:
				var j := (i + 1) % 4
				if (float(v[i]) > 0.0) != (float(v[j]) > 0.0):
					pts.append((q[i] as Vector2).lerp(q[j], float(v[i]) / (float(v[i]) - float(v[j]))))
			for i in range(0, pts.size() - 1, 2):
				if pts[i].distance_squared_to(pts[i + 1]) > 1e-6:
					out.append([pts[i], pts[i + 1]])
	return out


# ------------------------------------------------------------------ 지붕

func _roof(hl: Hall) -> void:
	var val := func(p: Vector2) -> float: return hl.roof_d(p)
	var cell := ROOF_CELL
	var nx := floori((hl.w - 1) * WALL_CELL / cell)
	var ny := floori((hl.hh - 1) * WALL_CELL / cell)
	var top_d := 0.0
	var st := _st("top:roof")
	for y in ny:
		for x in nx:
			var o := hl.org + Vector2(x, y) * cell
			var q := [o, o + Vector2(cell, 0), o + Vector2(cell, cell), o + Vector2(0, cell)]
			var v := [hl.roof_d(q[0]), hl.roof_d(q[1]), hl.roof_d(q[2]), hl.roof_d(q[3])]
			var hi := maxf(maxf(v[0], v[1]), maxf(v[2], v[3]))
			if hi <= 0.0:
				continue
			top_d = maxf(top_d, hi)
			var lo := maxf(0.0, minf(minf(v[0], v[1]), minf(v[2], v[3])))
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				for i in range(floori(lo / COURSE), floori(hi / COURSE) + 1):
					var v0 := 0.86 + 0.2 * fposmod(sin(i * 12.99 + floorf(o.x / 3.0) * 7.1 + floorf(o.y / 3.0) * 31.7) * 43758.5, 1.0)
					_tint = Color(v0, v0, v0 * 1.02)
					_tier_piece(st, hl, [q[t[0]], q[t[1]], q[t[2]]], [v[t[0]], v[t[1]], v[t[2]]], i)
	# 판 줄 사이 세운 면(그늘진 줄) + 세 줄마다 합금 테
	for i in range(0, floori(top_d / COURSE) + 1):
		var ring := i % 3 == 0
		var y1 := hl.level_y(i)
		var y0 := hl.level_y(i - 1) if i > 0 else y1 - 0.42
		for seg: Array in _iso(hl, maxf(i * COURSE, 0.001), cell, val):
			var n := _roof_in(hl, ((seg[0] as Vector2) + (seg[1] as Vector2)) * 0.5)
			_tint = Color.WHITE if ring else Color(0.4, 0.4, 0.42)
			_strip(_st("top:trim" if i == 0 else "top:roof"), seg[0], seg[1], y0, y1, -n, -n)
			if i > 0 and ring:
				_strip(_st("top:trim"), (seg[0] as Vector2) - n * 0.05, (seg[1] as Vector2) - n * 0.05, y1 - 0.2, y1 + 0.03, -n, -n)
				_cap(_st("top:trim"), (seg[0] as Vector2) - n * 0.05, (seg[1] as Vector2) - n * 0.05, (seg[1] as Vector2) + n * 0.12, (seg[0] as Vector2) + n * 0.12, y1 + 0.03)
	_tint = Color.WHITE
	# 처마에서 꼭대기로 오르는 합금 늑골
	var ribs: Array[Vector2] = []
	for seg: Array in _iso(hl, 0.05, cell, val):
		var p := ((seg[0] as Vector2) + (seg[1] as Vector2)) * 0.5
		if not _spaced(ribs, p, RIB_GAP):
			continue
		var d := hl.roof_d(p)
		for _k in 40:
			var n := _roof_in(hl, p)
			var q := p + n * 0.6
			var e := hl.roof_d(q)
			if e < d + 0.3:
				break
			var side := n.orthogonal() * 0.13
			var ya := hl.roof_y(d) + 0.12
			var yb := hl.roof_y(e) + 0.12
			var rt := _st("top:trim")
			_quad(rt, Vector3(p.x - side.x, ya, p.y - side.y), Vector3(p.x + side.x, ya, p.y + side.y), Vector3(q.x + side.x, yb, q.y + side.y),
				Vector3(q.x - side.x, yb, q.y - side.y), Vector3.UP, Vector3.UP)
			for s: Vector2 in [side, -side]:
				_quad(rt, Vector3(p.x + s.x, ya - 0.14, p.y + s.y), Vector3(q.x + s.x, yb - 0.14, q.y + s.y), Vector3(q.x + s.x, yb, q.y + s.y),
					Vector3(p.x + s.x, ya, p.y + s.y), Vector3(s.x, 0, s.y).normalized(), Vector3(s.x, 0, s.y).normalized())
			p = q
			d = e
	_flush(hl, MATS)


func _roof_in(hl: Hall, p: Vector2) -> Vector2:
	var e := 0.5
	return Vector2(hl.roof_d(p + Vector2(e, 0)) - hl.roof_d(p - Vector2(e, 0)), hl.roof_d(p + Vector2(0, e)) - hl.roof_d(p - Vector2(0, e))).normalized()


## 삼각형에서 i번째 판 줄(깊이 i~i+1 × COURSE)만 잘라 붙인다.
func _tier_piece(st: SurfaceTool, hl: Hall, tri: Array, val: Array, i: int) -> void:
	var pts: Array = []
	var vs: Array = []
	for k in 3:
		pts.append(tri[k])
		vs.append(val[k])
	for side: int in 2:
		var lev := (i + side) * COURSE
		var sg := 1.0 if side == 0 else -1.0
		var np: Array = []
		var nv: Array = []
		for k in pts.size():
			var j := (k + 1) % pts.size()
			var a := (float(vs[k]) - lev) * sg
			var b := (float(vs[j]) - lev) * sg
			if a >= 0.0:
				np.append(pts[k])
				nv.append(vs[k])
			if (a >= 0.0) != (b >= 0.0):
				np.append((pts[k] as Vector2).lerp(pts[j], a / (a - b)))
				nv.append(lev)
		pts = np
		vs = nv
		if pts.size() < 3:
			return
	var base := hl.level_y(i)
	var v3: Array[Vector3] = []
	for k in pts.size():
		v3.append(Vector3((pts[k] as Vector2).x, base, (pts[k] as Vector2).y))
	for k in range(1, v3.size() - 1):
		_tri(st, v3[0], v3[k], v3[k + 1], Vector3.UP, Vector3.UP, Vector3.UP)


# ------------------------------------------------------------------ 문

func _door(dr: Dictionary) -> void:
	var at := MapDef.marker_pos(dr)
	var fw := Vector2.from_angle(deg_to_rad(float(dr.get("yaw", 0.0))))
	var sd := fw.orthogonal()
	var w := float(dr.get("w", 4.0)) + 0.5
	var pair: Array = []
	for s: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position = Vector3(at.x, 0, at.y)
		add_child(leaf)
		var c := sd * s * w * 0.25
		_post(_st("low:alloy"), c, fw, w * 0.5 - 0.04, 0.3, 0.02, 2.75)
		for y: float in [0.35, 1.3, 2.25]:
			_post(_st("low:stone"), c, fw, w * 0.5 - 0.1, 0.42, y, y + 0.22)
		_post(_st("low:stone"), sd * s * 0.16, fw, 0.2, 0.46, 0.02, 2.75)   # 맞물리는 가운데 문설주
		for part: String in _sts:
			var mi := MeshInstance3D.new()
			mi.mesh = (_sts[part] as SurfaceTool).commit()
			mi.material_override = _mv.kit.occ_variant(_mv.kit.named(str(MATS[part.get_slice(":", 1)])))
			leaf.add_child(mi)
		_sts.clear()
		pair.append(leaf)
	_doors[str(dr["id"])] = [pair[0], pair[1], sd, w]


## 문을 연다: 두 짝이 옆 벽 속으로 미끄러진다.
func open_door(id: String, animate: bool) -> void:
	if not _doors.has(id):
		return
	var d: Array = _doors[id]
	_doors.erase(id)
	for i in 2:
		var leaf: Node3D = d[i]
		var by: Vector2 = (d[2] as Vector2) * (-1.0 if i == 0 else 1.0) * float(d[3]) * 0.5
		var to := leaf.position + Vector3(by.x, 0, by.y)
		if animate:
			var tw := create_tween()
			tw.tween_interval(0.15)
			tw.tween_property(leaf, "position", to, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		else:
			leaf.position = to


## 조건이 켜지면 붙는 큰 불(소품의 fire = [높이, 반지름, 불 높이, 밝기, 범위], fire_flag = 조건, 비면 늘 켜짐): 등탑의 큰 등불.
var _fires: Array = []   ## [노드, 조건, 불빛, 밝기]

func _build_fires(map: MapDef) -> void:
	for pr in map.props:
		if not pr.has("fire"):
			continue
		var f: Array = pr["fire"]
		var p := MapDef.marker_pos(pr)
		var n := Node3D.new()
		n.position = Vector3(p.x, float(f[0]), p.y)
		add_child(n)
		var pal := str(pr.get("pal", "rune"))
		n.add_child(FireFx.flame(Vector3.ZERO, float(f[1]), float(f[2]), pal, "bonfire" if float(f[1]) > 0.3 else "torch", true))
		var l := OmniLight3D.new()
		l.position = Vector3(0, 0.9, 0)
		l.light_color = FireFx.LIGHT[pal]
		l.light_energy = float(f[3])
		l.omni_range = float(f[4])
		l.omni_attenuation = 1.0
		l.shadow_enabled = false
		n.add_child(l)
		_fires.append([n, str(pr.get("fire_flag", "")), l, float(f[3]), str(pr.get("fire_off", "")), int(pr.get("snuff", -1))])


## 오르엔이 끈 뜰의 등(자리 → true). 싸움을 다시 시작하면 undim으로 모두 되살린다.
var _dark: Dictionary = {}

func dim(w: World, at: Vector2, off: bool) -> void:
	if off:
		_dark[at.snapped(Vector2.ONE * 0.1)] = true
	else:
		_dark.erase(at.snapped(Vector2.ONE * 0.1))
	sync_fires(w)


func undim(w: World) -> void:
	if not _dark.is_empty():
		_dark.clear()
		sync_fires(w)


## 불을 규칙의 조건에 맞춘다. animate = 방금 켜짐(천천히 살아난다).
func sync_fires(w: World, animate := false) -> void:
	for f: Array in _fires:
		var n: Node3D = f[0]
		var on := (str(f[1]) == "" or w.flags.has(str(f[1]))) and (str(f[4]) == "" or not w.flags.has(str(f[4])))
		if on and int(f[5]) >= 0 and _dark.has(Vector2(n.position.x, n.position.z).snapped(Vector2.ONE * 0.1)):
			on = false
		if on and not n.visible and animate:
			n.scale = Vector3.ONE * 0.1
			(f[2] as OmniLight3D).light_energy = 0.0
			var tw := create_tween().set_parallel(true)
			tw.tween_property(n, "scale", Vector3.ONE, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(f[2], "light_energy", float(f[3]), 2.8)
		n.visible = on
	# 바닥의 죽은 금 홈: 큰 등불이 켜지면 빛이 돌아온다
	var lit := 1.0 if w.flags.has("abbey_beacon") else 0.0
	for m in _floor_mats:
		if animate and lit > 0.0 and float(m.get_shader_parameter(&"lit") if m.get_shader_parameter(&"lit") != null else 0.0) < 1.0:
			create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter(&"lit", v), 0.0, 1.0, 4.0)
		else:
			m.set_shader_parameter(&"lit", lit)


func sync_doors(w: World) -> void:
	sync_fires(w)
	for dr in w.map.doors:
		if w.door_open(dr):
			open_door(str(dr["id"]), false)


# ------------------------------------------------------------------ 가림

## 주인공 자리로 건물마다 지붕을 걷거나 되돌린다. 돌려줌 = 안에 있는 정도(0~1, 빛 섞기에 씀).
func tick(focus: Vector3, delta: float) -> float:
	var p := Vector2(focus.x, focus.z)
	var inside := 0.0
	for hl in halls:
		var in_it := hl.depth(p) > -0.15
		var behind := false
		if not in_it:
			for t in range(1, 11):
				if hl.depth(p + _cam * float(t)) > -EAVE:
					behind = true
					break
		var k := move_toward(hl.k, 1.0 if in_it else 0.0, delta * FADE_IN)
		var b := move_toward(hl.b, 1.0 if behind else 0.0, delta * FADE_IN)
		inside = maxf(inside, k)
		if k == hl.k and b == hl.b:
			continue
		hl.k = k
		hl.b = b
		var ks := smoothstep(0.0, 1.0, k)
		var r := lerpf(lerpf(1.9, BEHIND_R, b), 34.0, ks)
		for m in hl.tops:
			m.set_shader_parameter(&"occ_radius", r)
			m.set_shader_parameter(&"occ_soft", lerpf(0.9, 2.2, maxf(ks, b)))
			m.set_shader_parameter(&"occ_strength", lerpf(0.82, 1.0, maxf(ks, b)))
			m.set_shader_parameter(&"occ_depth", 40.0 * ks)
		for m in hl.backs:
			m.set_shader_parameter(&"occ_radius", lerpf(1.9, BEHIND_R, b))
			m.set_shader_parameter(&"occ_strength", lerpf(0.82, 1.0, b))
	return inside
