extends "res://tests/wall_audit.gd"
## 뚫고 지나가는 물건 점검(g1.3.267): wall_audit의 반대 — 화면엔 무릎 위(0.55~1.9m) 단단한 것이 있는데 몸 가운데가 걸어 들어가는 칸.
## (12-22 몸동작 이어 찍기에서 주인공이 무너진 돌무더기 끝을 밟고 지나가는 것을 보고 만듦)
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path game --rendering-driver opengl3 --resolution 640x360 \
##     -s res://tests/ghost_audit.gd -- --out=/tmp/ghost [--maps=field_01]
## 삼각형 겉면을 0.18m 간격으로 찍어 칸에 표시한다(볼록 껍질은 빈 땅까지 덮어 헛잡음). 잎·풀·안개처럼 지나가도 되는 것은 뺀다.
## 결과: 모델마다 몇 칸 뚫리나 + 큰 묶음 자리.

const G_LOW := 0.55
const G_HIGH := 1.9
const STEP := 0.18
const SOFT := ["grass", "leaf", "leaves", "fern", "cloth", "flag", "smoke", "fire", "flame", "mist", "fog", "glow", "light", "beam", "ember",
	"spark", "npc", "animal", "marker", "label", "shroom", "vine", "ivy", "veil", "dust", "shadow", "cover", "scatter", "decal", "halo", "water",
	"camp_m", "camp_f", "camp_elder", "tent", "awning", "canopy", "rope", "banner", "smith", "laundry", "hang_roots", "field_dead"]   # 뒤 셋은 일부러 지나가게 둔 것(MapDef.SOLID_SKIP)
var _who: Dictionary = {}   ## 칸 번호 → 모델 이름
var _now := ""


func _audit(id: String, mv: MapView) -> int:
	var n := _world.nav
	var seen := PackedByteArray()
	seen.resize(n.w * n.h)
	_who.clear()
	_paint_meshes(mv, mv, n, seen)
	# 상호작용 물건은 규칙(Interacts.post_tick, block_r)이 몸을 밀어내므로 뺀다
	var br: Dictionary = _world.data.section("interact").get("block_r", {})
	for it: Dictionary in Interacts.items_of(_world.map):
		var r := float(br.get(str(it["what"]), 0.0)) + 0.45
		for i: int in _who.keys():
			if n.center_of(Vector2i(i % n.w, i / n.w)).distance_to(it["pos"]) < r:
				_who.erase(i)
	var per := {}
	var cells := 0
	var deep := 0   # 사방이 걷는 칸 = 가장자리에 살짝 걸친 것이 아니라 정말 뚫고 지나감
	for i: int in _who:
		if n.walk[i] != 1:
			continue
		# 옆 칸도 뚫려 있어야 '지나감'(칸 하나는 격자 어림 탓)
		var c := Vector2i(i % n.w, i / n.w)
		var near := 0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var j := (c.y + d.y) * n.w + c.x + d.x
			if _who.has(j) and n.walk[j] == 1:
				near += 1
		if near < 2:
			continue
		cells += 1
		var nm: String = _who[i]
		if not per.has(nm):
			per[nm] = [0, n.center_of(c), 0]
		per[nm][0] += 1
		var open := true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			open = open and n.walk[(c.y + d.y) * n.w + c.x + d.x] == 1
		if open:
			deep += 1
			per[nm][2] += 1
			per[nm][1] = n.center_of(c)
	_report.append("== %s 뚫고 지나가는 칸 %d (깊이 %d)" % [id, cells, deep])
	var ks := per.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return int(per[a][2]) > int(per[b][2]))
	for k: String in ks.slice(0, 30):
		_report.append("   %4d칸 깊이 %4d %s 예 (%.1f, %.1f)" % [per[k][0], per[k][2], k, (per[k][1] as Vector2).x, (per[k][1] as Vector2).y])
	return cells


func _skip(gi: GeometryInstance3D) -> bool:
	if super._skip(gi):
		return true
	var nm := ""
	var p: Node = gi
	for k in 3:
		if p == null or p is MapView:
			break
		nm = str(p.name) + "/" + nm
		p = p.get_parent()
	var mesh: Mesh = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else (gi as MultiMeshInstance3D).multimesh.mesh
	var rx := RegEx.create_from_string("[@0-9]+")
	_now = mesh.resource_path.get_file().get_slice(".glb", 0) if mesh.resource_path != "" else rx.sub(nm + mesh.resource_name, "", true)
	var low := _now.to_lower()
	for s: String in SOFT:
		if low.contains(s):
			return true
	return false


func _pts(mesh: Mesh) -> PackedVector3Array:
	var key := mesh.get_rid().get_id()
	if _mesh_pts.has(key):
		return _mesh_pts[key]
	var out := PackedVector3Array()
	var grid := {}
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue   # 잎·풀 결
		var arr := mesh.surface_get_arrays(s)
		if arr.is_empty() or mesh is not ArrayMesh:
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: Variant = arr[Mesh.ARRAY_INDEX]
		var ids: PackedInt32Array = ix if ix != null else PackedInt32Array(range(vs.size()))
		for t in range(0, ids.size() - 2, 3):
			var a := vs[ids[t]]
			var ab := vs[ids[t + 1]] - a
			var ac := vs[ids[t + 2]] - a
			var k := clampi(ceili(maxf(ab.length(), ac.length()) / STEP), 1, 40)
			for u in k + 1:
				for v in k + 1 - u:
					var q := a + ab * (float(u) / k) + ac * (float(v) / k)
					var g := Vector3i(roundi(q.x / STEP), roundi(q.y / STEP), roundi(q.z / STEP))
					if not grid.has(g):
						grid[g] = true
						out.append(q)
	_mesh_pts[key] = out
	return out


func _paint_one(mesh: Mesh, xf: Transform3D, mv: MapView, n: NavGrid, _seen: PackedByteArray) -> void:
	var wa := xf * mesh.get_aabb()
	if wa.size.y < 0.4:
		return
	for v in _pts(mesh):
		var w := xf * v
		var p := Vector2(w.x, w.z)
		var c := n.cell_of(p)
		if not n.in_grid(c):
			continue
		var i := c.y * n.w + c.x
		if n.walk[i] != 1 or _who.has(i):
			continue
		var up := w.y - (mv.terrain.height_at(p) if mv.terrain != null else 0.0)
		if up > G_LOW and up < G_HIGH:
			_who[i] = _now
