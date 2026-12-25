extends SceneTree
## 재로 굳은 사람(ash_kneel·huddle·crawl·lying) 1단계: 마을 사람 몸에 동작 한 순간을 입혀 살을 굳히고, 옷감 그림의 밝기를
## 꼭짓점마다 재어 JSON으로 낸다. 2단계 = tools/assets/ash_people.py(면 줄이기, 재 더미 붙이기, glb 쓰기).
## godot --headless --path . -s res://tools/assets/ash_people.gd -- --out=/tmp/ash

const CAST := {      # 모델 이름 → [몸 뼈대, 사람, 동작, 동작 길이 중 위치]
	"ash_kneel": ["npc_hood", "m_ivo", "fl_fall", 1.0],
	"ash_kneel_b": ["npc_hood", "m_tom", "l_tired_kneel", 0.5],
	"ash_huddle": ["npc_f", "f_sera", "l_cry_sit", 0.5],
	"ash_huddle_b": ["npc_hood", "m_ned", "l_cower_b", 0.5],
	"ash_crawl": ["npc_hood", "m_abe", "g_fall", 1.0],
	"ash_lying_a": ["npc_m", "m_ott", "knockback", 1.0],
	"ash_lying_b": ["npc_hood", "m_tom", "death_b", 1.0],
}


## --sleep: 봉인 앞에 누워 자는 사람들(sl_sleep*). 옷 빛깔까지 적고, 2단계는 tools/assets/sleepers.py
var _rgb := false


func _init() -> void:
	var out := "/tmp/ash"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	_run.call_deferred(out)


func _run(out: String) -> void:
	var cast := CAST.duplicate()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sleep="):      # 이름:몸:사람:동작@위치,…
			_rgb = true
			cast = {}
			for t in a.trim_prefix("--sleep=").split(","):
				var q := t.split(":")
				cast[q[0]] = [q[1], q[2], q[3].get_slice("@", 0), float(q[3].get_slice("@", 1))]
		if a.begins_with("--try="):      # 자세 고르기: 동작 끝 순간만 여럿 뽑아 본다
			cast = {}
			for t in a.trim_prefix("--try=").split(","):
				cast[t] = ["npc_hood", "m_ivo", t.get_slice("@", 0), float(t.get_slice("@", 1)) if t.contains("@") else 1.0]
	for id: String in cast:
		var c: Array = cast[id]
		var m := CharacterModel.new()
		root.add_child(m)
		m.setup(false, str(c[0]))
		PeopleLook.wear(m, m.skeleton, str(c[1]))
		if not m.has_move(str(c[2])):
			print("동작 없음 ", c[2], " / ", " ".join(m.anim.get_animation_list()).left(9000))
			m.free()
			continue
		for ch: Node in m.skeleton.get_children():
			if ch is SkeletonModifier3D:
				(ch as SkeletonModifier3D).active = false
		m.anim.play(str(c[2]), 0.0)
		m.anim.seek(m.anim.get_animation(str(c[2])).length * float(c[3]), true)
		m.anim.pause()
		await process_frame
		m.skeleton.force_update_all_bone_transforms()
		var mi := m.skeleton.get_node(str(c[1])) as MeshInstance3D
		_bake(m, mi, out.path_join(id + ".json"))
		m.free()
	quit()


## 살을 지금 자세로 굳혀 모델 좌표(앞 +X, 위 +Y)로 적는다. bright = 옷감 그림의 밝기(0~1).
func _bake(m: CharacterModel, mi: MeshInstance3D, path: String) -> void:
	var bones: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = m.skeleton.find_bone(mi.skin.get_bind_name(i))
		bones.append(m.global_transform.affine_inverse() * m.skeleton.global_transform * m.skeleton.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
	var parts := []
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bi.size() / vs.size()
		var img := (mi.get_surface_override_material(s) as BaseMaterial3D).albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		var pos := []
		var bright := []
		var alpha := []
		var rgb := []
		for i in vs.size():
			var p := Vector3.ZERO
			for k in per:
				if bw[i * per + k] > 0.0:
					p += bones[bi[i * per + k]] * vs[i] * bw[i * per + k]
			pos.append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
			var t := uv[i].posmod(1.0)
			var px := img.get_pixel(mini(int(t.x * img.get_width()), img.get_width() - 1), mini(int(t.y * img.get_height()), img.get_height() - 1))
			bright.append(snappedf(px.get_luminance(), 0.001))
			alpha.append(snappedf(px.a, 0.01))
			if _rgb:
				var lin := px.srgb_to_linear() * (mi.get_surface_override_material(s) as BaseMaterial3D).albedo_color.srgb_to_linear()
				rgb.append_array([snappedf(lin.r, 0.0001), snappedf(lin.g, 0.0001), snappedf(lin.b, 0.0001)])
		parts.append({"mat": mi.mesh.surface_get_material(s).resource_name, "pos": pos, "bright": bright, "alpha": alpha, "rgb": rgb, "tri": Array(arr[Mesh.ARRAY_INDEX])})
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(parts))
	print(path, " ", parts.map(func(q: Dictionary) -> String: return "%s:%d" % [q["mat"], q["tri"].size() / 3]))
