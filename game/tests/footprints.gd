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
	for id: String in ["field_01", "ash_01", "ash_02", "ash_03", "ash_04", "ash_05", "ash_06", "ash_07", "ash_08", "ash_09", "ash_10", "ash_11", "hama_01", "hama_02", "hama_03", "hama_04", "hama_05", "hama_06", "hama_07", "hama_08", "hama_09", "hama_10", "wood_01", "wood_02", "wood_03", "wood_04", "wood_05", "wood_06", "spring_01", "chain_01", "chain_02", "chain_03", "chain_04", "chain_05", "chain_06", "chain_07", "under_01", "dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2", "rift_01", "rift_01_f3", "rift_01_f4", "rift_01_f2", "rift_02", "rift_02_f3", "rift_02_f4", "rift_02_f2", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03", "bulwark_top", "hanui_hold", "cathedral_01", "cathedral_02", "cathedral_03", "cathedral_04", "glim_01", "glim_02", "glim_03", "glim_04", "glim_05", "glim_06", "fort_01", "aqueduct_01", "shrine_01", "shrine_02", "cog_01", "cog_02", "cog_03", "cog_04", "cog_05", "cog_06", "foundry_01", "cistern_01", "tomb_01", "rift_03", "rift_03_f2", "rift_03_f4", "rift_03_f3", "rift_04", "rift_04_f2", "rift_04_f4", "rift_04_f3", "seal_01"]:
		var flat := id.begins_with("ash_") or id.begins_with("wood_") or id.begins_with("chain_") or id.begins_with("hama_") or id.begins_with("glim_") or id.begins_with("cog_") or id == "field_01"   # 큰 들판은 걷는 격자까지 지을 까닭이 없다(3분 → 몇 초)
		for pr: Dictionary in (d.map(id) if flat else World.new(d, 7, id).map).props:
			models[str(pr["m"])] = true   # g1.3.267: r이 없는 소품도 — 단단한 칸(s)으로 막는다
	for row: Array in DungeonGen.ROOM_KITS:   # 방 꾸밈 묶음(g1.3.190)은 씨앗마다 달라 표에서 직접
		for item: Array in row[1]:
			if float(item[3]) > 0.0:
				models[str(item[0])] = true
	for look: String in InteractLooks.LOOKS:   # 표식으로 서는 것(MapDef._solid_marks)
		for part: Array in InteractLooks.LOOKS[look]:
			models[str(part[0])] = true
	models["crypt_entrance"] = true
	models["crypt_stair"] = true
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
		out[model]["s"] = _solid(model, bb)
		print("%-22s x %.2f~%.2f  z %.2f~%.2f  높이 %.2f" % [model, lo.x, hi.x, lo.y, hi.y, bb.size.y])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  ", true))
	f.close()
	quit(0)


## 겉면에 빙 둘러싸인 속(바깥에서 걸어 들어갈 틈이 없는 칸)도 단단한 칸으로 채운다. 안 보이는 속 면은 모델에서 빠져 있다(slim_models.py).
func _fill(cells: Dictionary) -> void:
	if cells.is_empty():
		return
	var box := Rect2i(cells.keys()[0], Vector2i.ONE)
	for c: Vector2i in cells:
		box = box.expand(c).expand(c + Vector2i.ONE)
	box = box.grow(1)
	var out := {box.position: true}
	var todo: Array[Vector2i] = [box.position]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if box.has_point(n) and not out.has(n) and not cells.has(n):
				out[n] = true
				todo.append(n)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if not out.has(Vector2i(x, y)):
				cells[Vector2i(x, y)] = true


## 단단한 칸(g1.3.267): 무릎 위(0.55~1.9m)에 겉면이 있는 0.2m 칸을 네모로 묶은 목록 [x0, z0, x1, z1](모델 좌표).
## 문·아치·지붕 밑은 비어 있으므로 그대로 지나가진다. 잎·천(투명 재질)은 뺀다.
const S := 0.2
func _solid(model: String, bb: AABB) -> Array:
	var cells := {}
	var kit := EnvKit.new()
	var sc: PackedScene = kit.scene(model)
	var node := sc.instantiate()
	for n: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var t := _xf(mi, node)
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: Variant = arr[Mesh.ARRAY_INDEX]
			var ids: PackedInt32Array = ix if ix != null else PackedInt32Array(range(vs.size()))
			for q in range(0, ids.size() - 2, 3):
				var a := t * vs[ids[q]]
				var ab := t * vs[ids[q + 1]] - a
				var ac := t * vs[ids[q + 2]] - a
				var k := clampi(ceili(maxf(ab.length(), ac.length()) / 0.15), 1, 60)
				for u in k + 1:
					for v in k + 1 - u:
						var p := a + ab * (float(u) / k) + ac * (float(v) / k)
						var up := p.y - maxf(bb.position.y, 0.0 if bb.position.y < -0.3 else bb.position.y)
						if up > 0.55 and up < 1.9:
							cells[Vector2i(floori(p.x / S), floori(p.z / S))] = true
	node.free()
	_fill(cells)
	# 욕심 묶기: 왼쪽 위 칸부터 가로로 늘리고 세로로 늘린다
	var keys := cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var out := []
	for c: Vector2i in keys:
		if not cells.has(c):
			continue
		var w := 1
		while cells.has(c + Vector2i(w, 0)):
			w += 1
		var h := 1
		var ok := true
		while ok:
			for i in w:
				if not cells.has(c + Vector2i(i, h)):
					ok = false
					break
			if ok:
				h += 1
		for j in h:
			for i in w:
				cells.erase(c + Vector2i(i, j))
		out.append([snappedf(c.x * S, 0.01), snappedf(c.y * S, 0.01), snappedf((c.x + w) * S, 0.01), snappedf((c.y + h) * S, 0.01)])
	return out


func _xf(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != top:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t
