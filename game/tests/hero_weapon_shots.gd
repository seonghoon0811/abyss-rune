extends SceneTree
## 주인공 손에 든 무기를 윈도우판과 같은 그리기(Forward+)로 몇 장만 찍는다(그래픽카드 없는 클라우드에서도 1~2분).
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-method forward_plus \
##     --rendering-driver vulkan --fixed-fps 30 --resolution 1600x900 -s res://tests/hero_weapon_shots.gd -- --class=berserker --out=/tmp/hw [--gfx=2] [--turn=0,45,90(여덟 쪽을 다 봐야 날이 빛을 되비추는 쪽이 잡힌다)] [--map=ash_01 --at=x,y] [--fov=12 --up=0.35(무기 원점에서 볼 자리, 가까이만 찍음)] [--looks=,norim,noenv]
## 나오는 것: 바라보는 쪽 둘 × (게임 거리 g_*.png · 가까이 n_*.png). 화면을 그리는 것은 찍는 순간뿐이다(root.disable_3d).

const TURNS := [0.0, 180.0]
var _a := {"out": "/tmp/hw", "gfx": "2", "near": "0.42"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_a[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	var out := str(_a["out"])
	DirAccess.make_dir_recursive_absolute(out)
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.disable_3d = true
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	(m.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var w: World = m.get("world")
	var view: WorldView = m.get("view")
	var rig: Node = m.get("rig")
	w.auto_on = false
	if _a.has("map"):   # --map=ash_01 --at=x,y: 그 자리의 빛으로
		w.load_map(str(_a["map"]))
		while not bool(m.get("playing")):
			await process_frame
	if _a.has("at"):
		w.player.place(Vector2(float(str(_a["at"]).get_slice(",", 0)), float(str(_a["at"]).get_slice(",", 1))))
	for x in w.enemies:
		x.pos = Vector2(-9000, -9000)
		x.home = x.pos
	view.graphics.level = int(str(_a["gfx"]))
	view.apply_graphics()
	(m.get("hud") as CanvasLayer).visible = false
	print("그리기 ", RenderingServer.get_current_rendering_method(), " · ", view.graphics.LEVELS[view.graphics.level],
		" · msaa ", root.msaa_3d, " · 비율 ", root.scaling_3d_scale)
	var cam := view.camera.global_basis
	var down := Vector2(cam.z.x, cam.z.z).normalized()
	var pl := w.player
	var looks := str(_a.get("looks", "")).split(",")
	for t: float in (Array(str(_a["turn"]).split_floats(",")) if _a.has("turn") else TURNS):
		pl.facing = down.rotated(deg_to_rad(t)).angle()
		for near: bool in ([true] if _a.has("fov") else [false, true]):
			rig.set("zoom", float(str(_a["near"])) if near else 1.0)
			for i in 40:
				await process_frame
			if _a.has("fov"):   # 망원으로 당겨 무기만 또렷하게(게임 카메라는 매 프레임 제자리로 돌아가므로 따로 둔다)
				var lens := view.camera.duplicate(0) as Camera3D
				view.add_child(lens)
				lens.global_transform = view.camera.global_transform
				lens.look_at(view.player_view.model.weapon.to_global(Vector3(0.0, float(str(_a.get("up", 0.35))), 0.0)))
				lens.fov = float(str(_a["fov"]))
				lens.make_current()
			root.disable_3d = false
			root.msaa_3d = Viewport.MSAA_4X   # 소프트웨어 그리기는 2배를 조용히 끈다
			for v: String in looks:
				_look(view, v)
				for i in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("%s_%d%s.png" % ["n" if near else "g", int(t), v]))
			root.disable_3d = true
	quit()


## 무기의 겹을 하나씩 떼어 견준다: ""(그대로) · norim(테두리 빛 뺌) · noenv(쇠의 하늘 반사도 뺌).
func _look(view: WorldView, v: String) -> void:
	if v == "":
		return
	var wp := view.player_view.model.weapon
	for n: Node in wp.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_overlay = null
		if v == "noenv":
			for i in mi.mesh.get_surface_count():
				mi.mesh.surface_get_material(i).next_pass = null
