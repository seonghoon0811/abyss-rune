extends SceneTree
## 보스 기술 견본 무대(g1.3.225): 지도를 짓지 않고 빈 땅에서 기술 하나의 예고·날아오는 것·판정 모습을 시간 순서로 찍는다(다듬기용).
##   … godot --path game … -s res://tests/reach_look.gd -- --set=bone_rain,rune_tide --t=0.4,0.8,1.3 [--every=2 (두 프레임마다 모두)] [--gap=7] --out=/tmp/reach
## 기둥 둘 = 적(위)과 주인공(아래, 옆으로 천천히 걸음). 진짜 화면 확인은 tests/tele_shots.gd로.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var opt := {"out": "/tmp/reach", "t": "0.4,0.8,1.2,1.6", "set": "bone_rain", "gap": "7", "every": "0"}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(str(opt["out"]))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	Graphics.setup_env(env.environment)
	env.environment.volumetric_fog_enabled = false
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.02, 0.03)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.55, 0.7)
	env.environment.ambient_light_energy = 0.35
	env.environment.glow_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.75, 0.82, 1.0)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	root.add_child(sun)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/ground_trail_diff.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/textures/ground_trail_nor.jpg")
	mat.uv1_scale = Vector3(40, 40, 1)
	mat.albedo_color = Color(0.7, 0.66, 0.6)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	fl.mesh = pm
	fl.material_override = mat
	root.add_child(fl)
	var fx := CombatFx.new()
	root.add_child(fx)
	var boss := BossFx.new()
	boss.combat = fx
	boss.impact = fx.impact
	root.add_child(boss)
	var reach := ReachFx.new()
	reach.boss = boss
	root.add_child(reach)
	var data := GameData.load_default()
	var moves: Dictionary = data.section("boss")["moves"]
	var tempo := float(data.section("boss")["boss_cfg"]["tempo"])
	var pl := Player.new(data)
	var gap := float(opt["gap"])
	var bodies: Array[MeshInstance3D] = []
	for h: float in [3.4, 1.8]:
		var b := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.height = h
		cm.radius = h * 0.2
		b.mesh = cm
		root.add_child(b)
		bodies.append(b)
	bodies[0].position = Vector3(0, 1.7, -gap)
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.position = Vector3(0, 15, 14)
	cam.look_at(Vector3(0, 0, -1.5))
	await process_frame
	var every := int(opt["every"])
	for id: String in str(opt["set"]).split(","):
		var e := Enemy.new()
		e.setup("brute", data.section("enemies")["brute"], Vector2(0, -gap))
		e.set("tempo", tempo)
		e.set("min_lead", 0.75)
		e.attack_dir = Vector2.DOWN
		var strikes: Array = moves[id]["strikes"]
		var sent := 0
		var pend: Array[Dictionary] = []
		var times: Array = str(opt["t"]).split(",")
		var k := 0
		var end := float(moves[id]["time"]) * tempo + 1.6 if every > 0 else float(times[-1])
		var rng := Rng.new(5)
		var n := 0
		var t := 0.0
		while t <= end + 0.02:
			pl.pos = Vector2(sin(t * 0.9) * 3.0, 0.0)
			bodies[1].position = Vector3(pl.pos.x, 0.9, pl.pos.y)
			while sent < strikes.size() and t / tempo >= float(strikes[sent]["t"]) - float(e.call("_lead", strikes[sent])):
				var o: Dictionary = e.call("_order", strikes[sent], pl, rng)
				fx.telegraph_order(1, o, float(o["delay"]))
				boss.pre(o, float(o["delay"]))
				reach.pre(1, o, float(o["delay"]))
				pend.append({"left": float(o["delay"]), "o": o})
				sent += 1
			for j in range(pend.size() - 1, -1, -1):
				pend[j]["left"] = float(pend[j]["left"]) - 1.0 / 60.0
				if float(pend[j]["left"]) <= 0.0:
					var o: Dictionary = pend[j]["o"]
					if not reach.strike(1, o):
						boss.strike(o)
					pend.remove_at(j)
			var want := n % every == 0 if every > 0 else k < times.size() and t >= float(times[k])
			root.disable_3d = not want
			await process_frame
			if want:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [opt["out"], id, "%04d" % (n / every) if every > 0 else str(k)], 0.92)
				k += 1
			t += 1.0 / 60.0
			n += 1
		root.disable_3d = true
		reach.clear_all()
		fx.tele.clear_all()
		for i in 90:
			await process_frame
	quit()
