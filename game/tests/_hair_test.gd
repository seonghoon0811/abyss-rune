extends SceneTree
## 판 머리카락 셰이더 탐침(커밋 안 함): 머리 공 두 개에 가닥 판을 씌워 왼쪽 = 보통 재질(가위 알파), 오른쪽 = hair_cards.
## --out=폴더 --soft=1(부드러운 가장자리 덧그림)
var _out := "/tmp/hair"
var _soft := true

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): _out = a.substr(6)
		elif a.begins_with("--soft="): _soft = a.substr(7) == "1"
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _coverage() -> ImageTexture:
	var n := 512
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var cov := PackedFloat32Array(); cov.resize(n * n)
	for s in 260:
		var x0 := rng.randf_range(0.04, 0.96) * n
		var len := rng.randf_range(0.7, 1.0) * n
		var wob := rng.randf_range(-6.0, 6.0)
		var wdt := rng.randf_range(0.8, 2.2)
		for y in int(len):
			var t := float(y) / len
			var x := x0 + wob * t * t + sin(t * 9.0 + x0) * 1.5
			var a := 1.0 - smoothstep(0.75, 1.0, t)
			for dx in range(-3, 4):
				var xi := int(x) + dx
				if xi < 0 or xi >= n: continue
				var f := clampf(1.0 - absf(float(xi) - x) / wdt, 0.0, 1.0) * a
				var k := y * n + xi
				cov[k] = minf(cov[k] + f, 1.0)
	for y in n:
		for x in n:
			var side := smoothstep(0.0, 0.06, float(x) / n) * smoothstep(0.0, 0.06, 1.0 - float(x) / n)
			var c := cov[y * n + x] * side
			img.set_pixel(x, y, Color(c, c, c, 1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _cards(r: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers := [[r + 0.006, 0.0, 26], [r + 0.014, 0.5, 22], [r + 0.022, 0.25, 18]]
	for L: Array in layers:
		var rr: float = L[0]; var off: float = L[1]; var cnt: int = L[2]
		for i in cnt:
			var az := (float(i) + off) / cnt * TAU
			var half := 0.55 * TAU / cnt
			var segs := 10
			for sgi in segs:
				var v0 := float(sgi) / segs; var v1 := float(sgi + 1) / segs
				# 정수리(위도 85°)에서 귀 높이(위도 −10°) 쪽으로, 뒤는 더 길게
				var back := 0.5 + 0.5 * cos(az)
				var lat_end := lerpf(5.0, -25.0, back)
				var la0 := deg_to_rad(lerpf(85.0, lat_end, v0)); var la1 := deg_to_rad(lerpf(85.0, lat_end, v1))
				var pts := []
				for la: float in [la0, la1]:
					for side: float in [-1.0, 1.0]:
						var a := az + side * half
						pts.append(Vector3(cos(la) * sin(a), sin(la), cos(la) * cos(a)) * rr)
				var uvs := [Vector2(0, v0), Vector2(1, v0), Vector2(0, v1), Vector2(1, v1)]
				for q: int in [0, 1, 2, 1, 3, 2]:
					st.set_normal((pts[q] as Vector3).normalized()); st.set_uv(uvs[q]); st.add_vertex(pts[q])
	st.generate_tangents()
	return st.commit()


func _run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.09, 0.085, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.55, 0.57, 0.62); e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; w.add_child(env)
	var key := DirectionalLight3D.new(); key.rotation_degrees = Vector3(-35, 35, 0); key.light_energy = 1.6; key.shadow_enabled = true; w.add_child(key)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-15, 190, 0); rim.light_color = Color(1.0, 0.8, 0.6); rim.light_energy = 1.0; w.add_child(rim)
	var cov := _coverage()
	var r := 0.1
	var mesh := _cards(r)
	var skin := StandardMaterial3D.new(); skin.albedo_color = Color(0.75, 0.56, 0.45); skin.roughness = 0.6
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.16, 0.11, 0.08); plain.albedo_texture = cov
	plain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; plain.alpha_scissor_threshold = 0.5
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED; plain.roughness = 0.6
	# 보통 재질은 알파를 albedo 알파에서 읽는다 → 덮임(흑백)을 알파로 쓰려고 이미지 복사
	var img := cov.get_image(); img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y); img.set_pixel(x, y, Color(1, 1, 1, c.r))
	img.generate_mipmaps()
	plain.albedo_texture = ImageTexture.create_from_image(img)
	var hm := ShaderMaterial.new(); hm.shader = load("res://src/view/shaders/hair_cards.gdshader")
	hm.set_shader_parameter("coverage_tex", cov)
	if _soft:
		var sm := ShaderMaterial.new(); sm.shader = load("res://src/view/shaders/hair_cards_soft.gdshader")
		sm.set_shader_parameter("coverage_tex", cov)
		hm.next_pass = sm
	for k in 2:
		var head := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = r; sp.height = r * 2.0
		head.mesh = sp; head.material_override = skin; w.add_child(head); head.position = Vector3(-0.14 + 0.28 * k, 0, 0)
		var hair := MeshInstance3D.new(); hair.mesh = mesh; hair.material_override = plain if k == 0 else hm
		w.add_child(hair); hair.position = head.position
	var cam := Camera3D.new(); cam.fov = 30; w.add_child(cam); cam.make_current()
	var views := {"front": Vector3(0, 0.05, 0.75), "34": Vector3(0.45, 0.12, 0.6), "back": Vector3(0.1, 0.2, -0.75), "top": Vector3(0, 0.6, 0.45)}
	for nm: String in views:
		cam.global_transform = Transform3D(Basis(), views[nm]).looking_at(Vector3(0, 0.02, 0), Vector3.UP)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(_out.path_join(nm + ".png"))
	print("hair ok")
	quit()
