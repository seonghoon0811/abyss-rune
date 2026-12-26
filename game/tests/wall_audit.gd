extends SceneTree
## 보이지 않는 벽 점검(g1.3.120): '화면엔 빈 땅인데 못 가는 곳'을 지도마다 찾는다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##     -s res://tests/wall_audit.gd -- --out=/tmp/wall [--maps=field_01,dungeon_01] [--px=4]
## 화면 쪽: 지도 그림(MapView)의 모든 메시에서 '몸 높이(땅 위 0.35~2.2m)'에 있는 꼭짓점을 소품마다 볼록 껍질로 칠한다
##          = 부딪힐 것처럼 보이는 곳. 높낮이 땅은 가파른 곳(비탈 > 0.9)도 '보이는 막힘'으로 친다. 던전은 벽 등고선 밖 전부.
## 걷기 쪽: NavGrid.walk(=실제로 걸을 수 있는 칸).
## 보이지 않는 벽 = 걸을 수 있는 칸에 붙어 있는(1.5m 안) 못 가는 칸 중, 보이는 막힘에서 여백(clearance+0.35m)보다 먼 칸.
## 그림 색: 초록 = 걸음 · 짙은 회색 = 보이는 막힘 · 검정 = 못 감(멀리) · 빨강 = 보이지 않는 벽 · 노랑 테두리 = 묶음(4칸 넘음)
## 결과: <out>/<map>.png + <out>/report.txt(묶음마다 자리·크기·막는 까닭)

const MAIN_SCENE := "res://src/app/main.tscn"
const LOW := 0.35
const HIGH := 2.2
const NEAR := 0.5

var _out := "/tmp/wall"
var _px := 4
var _maps: PackedStringArray = ["field_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03"]
var _main: Node
var _world: World
var _report := PackedStringArray()
var _mesh_pts: Dictionary = {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--px="):
			_px = int(arg.substr(5))
		elif arg.begins_with("--maps="):
			_maps = arg.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = false
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	var wv: WorldView = _main.get("view")
	var total := 0
	for id in _maps:
		if _world.map.id != id:
			_world.load_map(id)
			for i in 3:
				await process_frame
		var mv: MapView = wv._views.get(id)
		if mv == null:
			wv.build_map(id)
			mv = wv._views.get(id)
		total += _audit(id, mv)
	_report.append("합계 보이지 않는 벽 칸 %d" % total)
	var f := FileAccess.open(_out + "/report.txt", FileAccess.WRITE)
	f.store_string("\n".join(_report) + "\n")
	print("\n".join(_report))
	quit(0)


func _audit(id: String, mv: MapView) -> int:
	var n := _world.nav
	var m := _world.map
	var seen := PackedByteArray()
	seen.resize(n.w * n.h)
	seen.fill(0)
	var t0 := Time.get_ticks_msec()
	_paint_meshes(mv, mv, n, seen)
	# 높낮이 땅: 가파른 비탈·낭떠러지 = 보이는 막힘
	if mv.terrain != null:
		for y in n.h:
			for x in n.w:
				var p := n.center_of(Vector2i(x, y))
				if mv.terrain.slope_at(p) > 0.9 or mv.terrain.height_at(p) < -1.5:
					seen[y * n.w + x] = 1
	# 던전: 바닥 모양(areas) 밖은 벽 등고선 = 보이는 막힘
	if m.kind != "field":
		for y in n.h:
			for x in n.w:
				if not _in_areas(m, n.center_of(Vector2i(x, y))):
					seen[y * n.w + x] = 1
	# 보이는 막힘에서 떨어진 거리(칸) — 두 번 훑는 거리 변환(체스판 근사)
	var dist := _dist_field(seen, n.w, n.h)
	var margin := ceili((n.clearance + 0.35) / n.cell)
	var near_k := ceili(NEAR / n.cell)
	var walkd := PackedByteArray()
	walkd.resize(n.w * n.h)
	walkd.fill(0)
	for i in n.w * n.h:
		walkd[i] = 1 if n.walk[i] == 1 else 0
	var wdist := _dist_field(walkd, n.w, n.h)
	var bad := PackedByteArray()
	bad.resize(n.w * n.h)
	bad.fill(0)
	for i in n.w * n.h:
		if n.walk[i] == 0 and wdist[i] <= near_k and dist[i] > margin:
			bad[i] = 1
	# 묶음
	var lab := PackedInt32Array()
	lab.resize(n.w * n.h)
	lab.fill(-1)
	var groups: Array[Dictionary] = []
	for i in n.w * n.h:
		if bad[i] == 0 or lab[i] >= 0:
			continue
		var gi := groups.size()
		var stack := [i]
		lab[i] = gi
		var cnt := 0
		var sum := Vector2.ZERO
		var mn := Vector2i(n.w, n.h)
		var mx := Vector2i(-1, -1)
		while not stack.is_empty():
			var j: int = stack.pop_back()
			cnt += 1
			var c := Vector2i(j % n.w, j / n.w)
			sum += n.center_of(c)
			mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
			mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := c + d
				if q.x < 0 or q.y < 0 or q.x >= n.w or q.y >= n.h:
					continue
				var k := q.y * n.w + q.x
				if bad[k] == 1 and lab[k] < 0:
					lab[k] = gi
					stack.append(k)
		var at := sum / float(cnt)
		groups.append({"n": cnt, "at": at, "mn": n.center_of(mn), "mx": n.center_of(mx), "why": _why(m, n, at)})
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["n"]) > int(b["n"]))
	var cells := 0
	_report.append("== %s  칸 %.2fm  여백 %.2fm  (%d ms)" % [id, n.cell, n.clearance, Time.get_ticks_msec() - t0])
	for g in groups:
		cells += int(g["n"])
	_report.append("   메운 가장자리 조각 %d (%d ms)" % [int(mv.get("seal_count")) if "seal_count" in mv else 0, int(mv.get("seal_ms")) if "seal_ms" in mv else 0])
	_report.append("   origin %.2f %.2f" % [n.origin.x, n.origin.y])
	for z in m.zones:
		var zc := Vector2.ZERO
		var zn := 0
		for aid: String in z["areas"]:
			var sh: MapShape = m._area_by_id.get(aid)
			if sh != null:
				zc += sh.bbox.get_center()
				zn += 1
		if zn > 0:
			_report.append("   zone %s %s %.1f %.1f" % [z["id"], z["name"], zc.x / zn, zc.y / zn])
	_report.append("   보이지 않는 벽 칸 %d (가장자리 약 %.0fm) · 묶음 %d" % [cells, cells * n.cell / 2.0, groups.size()])
	var shown := 0
	for g in groups:
		if int(g["n"]) < 5:
			continue
		shown += 1
		if shown > 60:
			break
		var at: Vector2 = g["at"]
		var a: Vector2 = g["mn"]
		var b: Vector2 = g["mx"]
		_report.append("   %4d칸 (%.1f, %.1f) 범위 %.1f×%.1f  %s" % [g["n"], at.x, at.y, b.x - a.x + n.cell, b.y - a.y + n.cell, g["why"]])
	# 그림
	var img := Image.create(n.w * _px, n.h * _px, false, Image.FORMAT_RGB8)
	for y in n.h:
		for x in n.w:
			var i := y * n.w + x
			var c := Color(0.02, 0.02, 0.03)
			if n.walk[i] == 1:
				c = Color(0.16, 0.42, 0.2)
			elif bad[i] == 1:
				c = Color(0.95, 0.12, 0.1)
			elif seen[i] == 1:
				c = Color(0.36, 0.36, 0.38)
			elif n.raw[i] == 1:
				c = Color(0.1, 0.22, 0.12)
			img.fill_rect(Rect2i(x * _px, y * _px, _px, _px), c)
	for g in groups:
		if int(g["n"]) < 5:
			continue
		var a := n.cell_of(g["mn"])
		var b := n.cell_of(g["mx"])
		var r := Rect2i(a * _px - Vector2i(3, 3), (b - a + Vector2i(1, 1)) * _px + Vector2i(6, 6))
		_rect(img, r, Color(1, 0.85, 0.1))
	img.save_png("%s/%s.png" % [_out, id])
	return cells


func _rect(img: Image, r: Rect2i, c: Color) -> void:
	var W := img.get_width()
	var H := img.get_height()
	for x in range(r.position.x, r.end.x):
		for y: int in [r.position.y, r.end.y - 1]:
			if x >= 0 and x < W and y >= 0 and y < H:
				img.set_pixel(x, y, c)
	for y in range(r.position.y, r.end.y):
		for x: int in [r.position.x, r.end.x - 1]:
			if x >= 0 and x < W and y >= 0 and y < H:
				img.set_pixel(x, y, c)


## 그 자리를 무엇이 막나: 모양 밖 / 막힘 모양(look·종류) / 여백
func _why(m: MapDef, n: NavGrid, p: Vector2) -> String:
	if not _in_areas(m, p):
		return "모양 밖(areas 경계)"
	var hits := PackedStringArray()
	for b in m.blocks:
		if not b.bbox.grow(n.clearance + 0.4).has_point(p):
			continue
		var near := b.contains(p)
		for k in 8:
			near = near or b.contains(p + Vector2.from_angle(k * PI / 4.0) * (n.clearance + 0.4))
		if near:
			hits.append("%s(%s)" % [b.look, b.id])
	if hits.is_empty():
		return "걷는 곳과 안 이어짐(섬)"
	return "막힘 " + ", ".join(hits.slice(0, 4))


func _in_areas(m: MapDef, p: Vector2) -> bool:
	for s in m.areas:
		if s.bbox.has_point(p) and s.contains(p):
			return true
	return false


func _dist_field(src: PackedByteArray, w: int, h: int) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(w * h)
	var big := 1 << 20
	for i in w * h:
		d[i] = 0 if src[i] == 1 else big
	for y in h:
		for x in w:
			var i := y * w + x
			var v := d[i]
			if x > 0: v = mini(v, d[i - 1] + 1)
			if y > 0:
				v = mini(v, d[i - w] + 1)
				if x > 0: v = mini(v, d[i - w - 1] + 1)
				if x < w - 1: v = mini(v, d[i - w + 1] + 1)
			d[i] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := d[i]
			if x < w - 1: v = mini(v, d[i + 1] + 1)
			if y < h - 1:
				v = mini(v, d[i + w] + 1)
				if x < w - 1: v = mini(v, d[i + w + 1] + 1)
				if x > 0: v = mini(v, d[i + w - 1] + 1)
			d[i] = v
	return d


## 지도 그림의 메시를 훑어 몸 높이 꼭짓점의 볼록 껍질을 칠한다
func _paint_meshes(node: Node, mv: MapView, n: NavGrid, seen: PackedByteArray) -> void:
	for ch in node.get_children():
		if ch is Node3D and not (ch as Node3D).visible:
			continue
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.mesh != null and not _skip(mi):
				_paint_one(mi.mesh, mi.global_transform, mv, n, seen)
		elif ch is MultiMeshInstance3D:
			var mmi := ch as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm != null and mm.mesh != null and not _skip(mmi):
				var base := mmi.global_transform
				for k in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
					_paint_one(mm.mesh, base * mm.get_instance_transform(k), mv, n, seen)
		_paint_meshes(ch, mv, n, seen)


func _skip(gi: GeometryInstance3D) -> bool:
	if gi.get_parent() is MapView and gi.name.begins_with("Terrain"):
		return true
	var nm := String(gi.name).to_lower()
	return nm.contains("terrain") or nm.contains("ground") or nm.contains("floor") or nm.contains("grass")


func _pts(mesh: Mesh) -> PackedVector3Array:
	var key := mesh.get_rid().get_id()
	if _mesh_pts.has(key):
		return _mesh_pts[key]
	var out := PackedVector3Array()
	var grid := {}
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		if arr.is_empty():
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in vs:
			# 0.15m 격자로 솎는다(같은 자리 꼭짓점 하나)
			var g := Vector3i(roundi(v.x / 0.15), roundi(v.y / 0.15), roundi(v.z / 0.15))
			if not grid.has(g):
				grid[g] = true
				out.append(v)
	_mesh_pts[key] = out
	return out


func _paint_one(mesh: Mesh, xf: Transform3D, mv: MapView, n: NavGrid, seen: PackedByteArray) -> void:
	var pts := _pts(mesh)
	if pts.is_empty():
		return
	var wa := xf * mesh.get_aabb()
	if wa.size.y < 0.3:
		return
	var c2 := Vector2(wa.get_center().x, wa.get_center().z)
	if not n.in_grid(n.cell_of(c2)) and wa.size.x < 50.0:
		return
	var ground := mv.terrain.height_at(c2) if mv.terrain != null else 0.0
	var flat := PackedVector2Array()
	for v in pts:
		var w := xf * v
		var gy := ground
		if mv.terrain != null and wa.size.x > 6.0:
			gy = mv.terrain.height_at(Vector2(w.x, w.z))
		var up := w.y - gy
		if up > LOW and up < HIGH:
			flat.append(Vector2(w.x, w.z))
	if flat.size() < 3:
		for p in flat:
			_mark(n, seen, p)
		return
	# 큰 메시(담 묶음·벽 등고선)는 껍질이 빈 땅까지 덮는다 → 큰 것은 점을 칸에 찍고 한 칸 넓힌다
	if wa.size.x > 6.0 or wa.size.z > 6.0:
		for p in flat:
			var c := n.cell_of(p)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var q := c + Vector2i(dx, dy)
					if n.in_grid(q):
						seen[q.y * n.w + q.x] = 1
		return
	var hull := Geometry2D.convex_hull(flat)
	var bb := Rect2(hull[0], Vector2.ZERO)
	for p in hull:
		bb = bb.expand(p)
	var a := n.cell_of(bb.position)
	var b := n.cell_of(bb.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var q := Vector2i(x, y)
			if not n.in_grid(q):
				continue
			if Geometry2D.is_point_in_polygon(n.center_of(q), hull):
				seen[y * n.w + x] = 1
	for p in hull:
		_mark(n, seen, p)


func _mark(n: NavGrid, seen: PackedByteArray, p: Vector2) -> void:
	var c := n.cell_of(p)
	if n.in_grid(c):
		seen[c.y * n.w + c.x] = 1
