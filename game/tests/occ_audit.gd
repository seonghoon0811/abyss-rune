extends SceneTree
## 가림 점검(g1.3.408): 걷는 자리마다 주인공 몸(무릎·가슴·머리)에서 카메라로 선을 그어, 선을 막는데 옅어지지 않는(가림 셰이더가 아닌) 물체를 센다.
##   … -s res://tests/occ_audit.gd -- --maps=ash_01,dungeon_01 --n=250 --pitch=55,45 (--all=1 = 옅어지는 것까지 셈, 도구 확인용)

var _main: Node


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def


func _initialize() -> void:
	_run.call_deferred()


func _fades(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("occlude.gdshaderinc")


func _solid(m: Material) -> bool:   # 불·안개·빛 같은 반투명은 막는 것으로 치지 않는다
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR]
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		var c := (m as ShaderMaterial).shader.code
		return not (c.contains("ALPHA =") or c.contains("ALPHA=") or c.contains("blend_add") or c.contains("skip_vertex_transform"))
	return m != null


## 메시 → 옅어지지 않는 면만 모은 삼각형 그물(없으면 null)
var _tm: Dictionary = {}


func _hard(mesh: Mesh, mats: Array) -> TriangleMesh:
	var key := "%d" % mesh.get_instance_id()
	for m: Material in mats:
		key += "|%d" % (m.get_instance_id() if m != null else 0)
	if not _tm.has(key):
		var faces := PackedVector3Array()
		for i in mesh.get_surface_count():
			if not _solid(mats[i]) or (_fades(mats[i]) and _arg("all", "0") == "0"):
				continue
			var a := mesh.surface_get_arrays(i)
			if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
				continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_INDEX] != null and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				for k: int in a[Mesh.ARRAY_INDEX]:
					faces.append(v[k])
			else:
				faces.append_array(v)
		var t: TriangleMesh = null
		if faces.size() >= 3 and faces.size() % 3 == 0:
			t = TriangleMesh.new()
			if not t.create_from_faces(faces):
				t = null
		_tm[key] = t
	return _tm[key]


func _name_of(n: Node, mesh: Mesh) -> String:
	var s := mesh.resource_path.get_file()
	if s == "" and mesh.has_meta("model"):
		s = str(mesh.get_meta("model"))
	return "%s/%s [%s]" % [n.get_parent().name, n.name, s if s != "" else mesh.resource_name]


func _run() -> void:
	WorldView.prewarm = false
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while _main.get("view") == null or not bool(_main.get("playing")):
		await process_frame
	var view: WorldView = _main.get("view")
	var w: World = _main.get("world")
	var dist := float(w.data.num("camera.distance"))
	var yaw := deg_to_rad(float(w.data.num("camera.yaw")))
	for id: String in _arg("maps", "ash_01").split(","):
		w.load_map(id)
		view.on_events(w.events.drain())
		for i in 4:
			await process_frame
		var items: Array = []   # [트랜스폼 역, 세계 상자, 그물, 이름]
		for n: Node in view.find_children("*", "GeometryInstance3D", true, false):
			var g := n as GeometryInstance3D
			if not g.is_visible_in_tree() or view.player_view.is_ancestor_of(g):
				continue
			var skin := false
			var p: Node = g
			while p != null and p != view:
				if p is Skeleton3D or p is CharacterModel:
					skin = true
				p = p.get_parent()
			if skin:
				continue
			if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
				var mi := g as MeshInstance3D
				var mats: Array = []
				for i in mi.mesh.get_surface_count():
					mats.append(mi.get_active_material(i))
				var t := _hard(mi.mesh, mats)
				if t != null:
					items.append([mi.global_transform.affine_inverse(), mi.global_transform * mi.mesh.get_aabb(), t, _name_of(g, mi.mesh)])
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
				var mm := (g as MultiMeshInstance3D).multimesh
				var mats2: Array = []
				for i in mm.mesh.get_surface_count():
					mats2.append(g.material_override if g.material_override != null else mm.mesh.surface_get_material(i))
				var t2 := _hard(mm.mesh, mats2)
				if t2 == null:
					continue
				var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				for k in cnt:
					var tr := g.global_transform * mm.get_instance_transform(k)
					var box := tr * mm.mesh.get_aabb()
					if box.size.y > 0.9:
						items.append([tr.affine_inverse(), box, t2, _name_of(g, mm.mesh)])
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var spots: Array[Vector2] = []
		var tries := 0
		while spots.size() < int(_arg("n", "250")) and tries < 60000:
			tries += 1
			var q := Vector2(rng.randf_range(w.map.bounds.position.x, w.map.bounds.end.x), rng.randf_range(w.map.bounds.position.y, w.map.bounds.end.y))
			if w.nav.walkable(q):
				spots.append(q)
		for ps: String in _arg("pitch", "55,45").split(","):
			var pitch := deg_to_rad(float(ps))
			var off := Vector3(0, sin(pitch) * dist, cos(pitch) * dist).rotated(Vector3.UP, yaw)
			var hid := 0
			var by: Dictionary = {}
			var where: Dictionary = {}
			for q in spots:
				var y := 0.0
				var blocked := 0
				var names: Dictionary = {}
				for hh: float in [0.5, 1.1, 1.7]:
					var a := Vector3(q.x, y + hh, q.y)
					var b: Vector3 = Vector3(q.x, y, q.y) + off
					var hit := false
					for it: Array in items:
						if (it[1] as AABB).intersects_segment(a, b) == null:
							continue
						var inv: Transform3D = it[0]
						if not (it[2] as TriangleMesh).intersect_segment(inv * a, inv * b).is_empty():
							hit = true
							names[it[3]] = true
					blocked += int(hit)
				if blocked >= 2:
					hid += 1
					for nm: String in names:
						by[nm] = int(by.get(nm, 0)) + 1
						where[nm] = q
			var ks := by.keys()
			ks.sort_custom(func(x: String, z: String) -> bool: return by[x] > by[z])
			print("OCC %s %s도 · %s 가려지는 자리 %d/%d (물체 %d)" % [id, ps, "무엇에든" if _arg("all", "0") == "1" else "안 옅어지는 것에", hid, spots.size(), items.size()])
			for nm: String in ks.slice(0, 8):
				print("   %d  %s  예 (%.0f, %.0f)" % [by[nm], nm, where[nm].x, where[nm].y])
	quit()
