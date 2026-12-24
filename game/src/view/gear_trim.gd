class_name GearTrim
extends RefCounted
## 몸에 붙어 구워진 무기와 투구 장식을 잘라 낸 메시(g1.3.490). 이름 있는 사람은 같은 병사 몸을 쓰되 제 무기와 제 머리를 갖는다.
## 한 뼈에만 매인 꼭짓점 가운데 중심에서 reach보다 먼 것이 낀 삼각형을 뺀다. 같은 몸·같은 자르기는 한 번만 셈한다.

static var _done: Dictionary = {}


## only = 자를 재질 이름(비면 모두). 새 몸은 칼의 쇠와 자루 가죽만 골라 장갑이 찢기지 않게 한다.
## center = 뼈대 좌표(쉬는 자세). tag = 무엇을 잘랐는지(같은 몸을 두 번 자를 때 앞의 것과 섞이지 않게 메시마다 따로 센다).
static func cut(skel: Skeleton3D, model: Node, bone_name: String, center: Vector3, reach: float, only: Array = []) -> void:
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null or not (mi.mesh is ArrayMesh):
			continue
		var bind := _bind(mi.skin, skel, bone_name)
		if bind < 0:
			continue
		var key := "%d|%s|%.3f" % [mi.mesh.get_instance_id(), bone_name, reach]
		if not _done.has(key):
			_done[key] = _without(mi.mesh as ArrayMesh, bind, center, reach, only)
		var mats: Array[Material] = []
		for i in mi.get_surface_override_material_count():
			mats.append(mi.get_surface_override_material(i))
		mi.mesh = _done[key]
		for i in mats.size():
			mi.set_surface_override_material(i, mats[i])


static func _bind(skin: Skin, skel: Skeleton3D, bone_name: String) -> int:
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone_name or (skin.get_bind_bone(i) >= 0 and skel.get_bone_name(skin.get_bind_bone(i)) == bone_name):
			return i
	return -1


static func _without(src: ArrayMesh, bind: int, center: Vector3, reach: float, only: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / maxi(pos.size(), 1)
		var far := PackedByteArray()
		far.resize(pos.size())
		var spare := not only.is_empty() and not src.surface_get_material(s).resource_name in only
		for v in (0 if spare else pos.size()):
			if pos[v].distance_to(center) <= reach:
				continue
			for k in per:
				if bones[v * per + k] == bind and weights[v * per + k] > 0.9:
					far[v] = 1
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if far[idx[t]] + far[idx[t + 1]] + far[idx[t + 2]] == 0:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if kept.is_empty():
			kept = PackedInt32Array([0, 0, 0])   # 겉면 차례가 밀리면 덮어쓴 재질이 어긋난다
		arr[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_name(s, src.surface_get_name(s))
		out.surface_set_material(s, src.surface_get_material(s))
	return out
