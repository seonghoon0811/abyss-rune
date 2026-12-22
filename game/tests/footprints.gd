extends SceneTree
## 소품 발자국 표 굽기(g1.3.100): 지도에 r(막힘)을 준 소품 모델마다 땅에 닿는 바닥 모양(모델 좌표 x·z 범위, 높이 0~1.3m
## 정점만)을 재서 data/footprints.json에 쓴다. MapDef가 이 표로 긴 소품(수레·천막·긴 의자·우리…)을 둥근 막힘 대신
## 모델 모양대로 돌린 네모로 막는다 → 수레와 건물 사이처럼 눈에 보이는 틈이 실제로 지나가진다.
##   godot --headless --path game -s res://tests/footprints.gd
## 모델을 바꾸거나 새 소품에 r을 주면 다시 돌린다(시험 test_footprints_cover_props가 빠진 모델을 잡는다).

const OUT := "res://data/footprints.json"
const FOOT_H := 1.3   ## 이 높이(모델을 땅에 놓았을 때) 밑 정점만 발자국으로 — 위로 튀어나온 장대·가지는 막지 않는다


func _initialize() -> void:
	World.spawn_default = false
	var d := GameData.load_default()
	var models := {}
	for id: String in ["field_01", "under_01", "dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2", "rift_01", "rift_01_f2", "rift_02", "rift_02_f2", "monastery_01", "monastery_02", "monastery_03"]:
		var w := World.new(d, 7, id)
		for pr in w.map.props:
			if float(pr.get("r", 0.0)) > 0.0:
				models[str(pr["m"])] = true
	for row: Array in DungeonGen.ROOM_KITS:   # 방 꾸밈 묶음(g1.3.190)은 씨앗마다 달라 표에서 직접
		for item: Array in row[1]:
			if float(item[3]) > 0.0:
				models[str(item[0])] = true
	var kit := EnvKit.new()
	var out := {"_note": "tests/footprints.gd가 굽는다. 모델 좌표(크기 1배) 바닥 모양: x·z 범위(m), y = 모델 높이, base = max(x폭, z폭)(지도 w로 크기를 줄 때 기준)."}
	var names := models.keys()
	names.sort()
	for model: String in names:
		if not ResourceLoader.exists("res://assets/env/%s.glb" % model):
			continue
		var bb := kit.aabb(model)
		var node := kit.scene(model).instantiate()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for n: Node in node.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var t := _xf(mi, node)
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for v in verts:
					var p := t * v
					if p.y - bb.position.y <= FOOT_H:
						lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
						hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
		node.free()
		if lo.x == INF:
			continue
		out[model] = {"x": [snappedf(lo.x, 0.01), snappedf(hi.x, 0.01)], "z": [snappedf(lo.y, 0.01), snappedf(hi.y, 0.01)],
			"y": snappedf(bb.size.y, 0.01), "base": snappedf(maxf(bb.size.x, bb.size.z), 0.01)}
		print("%-22s x %.2f~%.2f  z %.2f~%.2f  높이 %.2f" % [model, lo.x, hi.x, lo.y, hi.y, bb.size.y])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  ", true))
	f.close()
	quit(0)


func _xf(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != top:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t
