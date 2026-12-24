extends SceneTree
## rune_mesh_pack.py가 낸 .bin 열둘을 assets/fx/rune/<이름>.res로 굽는다. (쓰는 법은 그 파일 머리말)

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".bin"):
			continue
		var h := FileAccess.open(dir.path_join(f), FileAccess.READ)
		var nv := h.get_32()
		var ni := h.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(h, nv)
		a[Mesh.ARRAY_NORMAL] = _v3(h, nv)
		var c := h.get_buffer(nv * 16).to_float32_array()
		var col := PackedColorArray()
		for i in nv:
			col.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
		a[Mesh.ARRAY_COLOR] = col
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		for p in _v3(h, nv):
			uv.append(Vector2(p.x, p.y))
			uv2.append(Vector2(p.z, 0))
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_INDEX] = h.get_buffer(ni * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var out := "res://assets/fx/rune/%s.res" % f.get_basename()
		print(out, " ", nv, " ", ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS))
	quit()


func _v3(h: FileAccess, n: int) -> PackedVector3Array:
	var f := h.get_buffer(n * 12).to_float32_array()
	var out := PackedVector3Array()
	for i in n:
		out.append(Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]))
	return out
