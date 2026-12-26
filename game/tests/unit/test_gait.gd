extends TestCase
## 걸음(g1.3.219, 성훈 님 12-22 「몬스터가 걷는 모션도 없고 공중에도 붕~ 떠다니면서 이동해」): 걷는 적은 모두 잰 보폭이 있고,
## 화면은 쉬는 상태로 돌아다닐 때도 걷기 동작을 틀며, 동작 빠르기 × 보폭 × 몸 배율이 이동 속도에 맞는다.
## 발 미끄러짐·뜬 높이 자체는 tests/gait_audit.gd(모든 종류 표)가 잰다 — 여기선 그 표가 빠지지 않았는지와 고르는 규칙만 본다.


func test_every_walking_kind_has_measured_stride() -> void:
	var cfg := default_data().section("enemies")
	var missing: Array[String] = []
	var bad: Array[String] = []
	for k: String in cfg.keys():
		if k.begins_with("_") or k == "dummy":
			continue
		var c: Dictionary = cfg[k]
		if float(c.get("fly", 0.0)) > 0.0:
			continue   # 나는 적은 속도에 맞춘 날갯짓
		var body := str(c.get("body", ""))
		var st := EnemyView.stride_for(k, c, body)
		if not EnemyView._gait_tbl.has(k):
			missing.append(k)
		elif st.x <= 0.1 or st.y <= st.x:
			bad.append("%s %s" % [k, str(st)])
	check(missing.is_empty(), "걷는 적 모두 data/gait.json에 잰 보폭이 있다(없음 %s — tests/gait_audit.gd --write로 채움)" % str(missing))
	check(bad.is_empty(), "보폭은 걷기 > 0.1, 뛰기 > 걷기(%s)" % str(bad))


func test_idle_wander_plays_walk_and_rate_matches_speed() -> void:
	var data := default_data()
	var cfg := data.section("enemies")
	var fx := CombatFx.new()
	for k: String in ["husk", "hound", "raider", "morc"]:
		var c: Dictionary = cfg[k]
		var e := Enemy.new()
		e.setup(k, c, Vector2.ZERO)
		var v := EnemyView.new()
		v.setup(e, c, fx)
		e.state = Enemy.State.IDLE
		e.speed_now = e.walk_speed * 1.1   # 배회 속도(Enemy._wander)
		for i in 3:
			v._drive_anim(1.0 / 60.0)
		var cur := v.model.current
		check(cur != v._loco[0], "%s: 쉬는 상태로 돌아다닐 때 서기 동작이 아님(%s)" % [k, cur])
		var st := v._stride_trot if cur == "z_trot" else (v._stride.y if cur == v._loco[2] else v._stride.x)
		var rate := v.model._speed_req
		var foot := rate * st * v.scale_k
		check(absf(foot - e.speed_now) / e.speed_now < 0.12, "%s: 동작 빠르기 × 보폭 × 몸 배율(%.2f) ≈ 이동 속도(%.2f)" % [k, foot, e.speed_now])
		v.free()
	fx.free()


func test_big_bosses_walk_instead_of_moonwalking_jog() -> void:
	# 큰 몸(모르크 ×2.0·문을 진 자 ×2.2)은 쫓는 속도에서도 걷는다 — 전엔 사람 뛰기 보폭을 몸 배율 없이 써서 뒷걸음질하듯 미끄러졌다
	var data := default_data()
	var cfg := data.section("enemies")
	var fx := CombatFx.new()
	for k: String in ["morc", "gatebearer"]:
		var c: Dictionary = cfg[k]
		var e := Enemy.new()
		e.setup(k, c, Vector2.ZERO)
		var v := EnemyView.new()
		v.setup(e, c, fx)
		e.state = Enemy.State.CHASE
		e.speed_now = e.run_speed
		v._drive_anim(1.0 / 60.0)
		check(v.model.current == v._loco[1], "%s: 쫓을 때 걷기(%s)" % [k, v.model.current])
		v.free()
	fx.free()


func _view(kind: String, id: int, fx: CombatFx) -> EnemyView:
	var e := Enemy.new()
	var c: Dictionary = default_data().section("enemies")[kind]
	e.setup(kind, c, Vector2.ZERO)
	e.id = id
	e.state = Enemy.State.CHASE
	var v := EnemyView.new()
	v.setup(e, c, fx)
	return v


func test_pack_does_not_march_in_step() -> void:
	var fx := CombatFx.new()
	var at: Array[float] = []
	for id in 3:
		var v := _view("husk", id + 1, fx)
		v.enemy.speed_now = v.enemy.walk_speed
		v._drive_anim(1.0 / 60.0)
		at.append(v.model.anim.current_animation_position / v.model.anim.current_animation_length)
		v.free()
	for i in 3:
		var gap := absf(at[i] - at[(i + 1) % 3])
		check(minf(gap, 1.0 - gap) > 0.1, "같은 무리라도 걸음을 떼는 자리가 다르다(%s)" % str(at))
	fx.free()


func test_walk_to_run_keeps_the_same_foot() -> void:
	var fx := CombatFx.new()
	var v := _view("husk", 1, fx)
	var a := v.model.anim
	v.enemy.speed_now = v.enemy.walk_speed
	v._drive_anim(1.0 / 60.0)
	a.seek(a.current_animation_length * 0.4, true)
	v.enemy.speed_now = v.enemy.run_speed
	v._drive_anim(1.0 / 60.0)
	eq(v.model.current, v._loco[2], "뛰는 속도에서 뛴다")
	near(a.current_animation_position / a.current_animation_length, 0.4, 0.02, "걷다 뛰어도 내딛던 발이 이어진다")
	v.free()
	fx.free()


## 제자리에서 돌거나 밀려 가도 디딘 발은 땅에 남고, 너무 틀어지면 한 짝씩 들어 옮긴다(FootPlant, g1.3.403).
func test_turning_on_the_spot_steps() -> void:
	var fx := CombatFx.new()
	for kind: String in ["husk", "hound", "rift_mother"]:
		var v := _view(kind, 1, fx)
		var p := v.model.plant
		check(p != null, "%s: 디딘 발 보정이 달린다" % kind)
		if p == null:
			v.free()
			continue
		var n := p._legs.size()
		var feet := PackedVector3Array()
		var down: Array[bool] = []
		for i in n:
			feet.append(Vector3(1.0 if i % 2 == 0 else -1.0, 0.0, 0.2 * float(i)) * 0.2)
			down.append(false)
		p._start(feet, down, 0.0, Vector3.ZERO)
		var steps := 0
		var was := -1
		var body := 0.0
		for f in 60:
			body += 0.05
			var now := PackedVector3Array()
			for q: Vector3 in feet:
				now.append(q.rotated(Vector3.UP, body))
			p._w_yaw = 3.0
			p._walk(now, down, body, 1.0, 1.0 / 60.0)
			var planted := 0
			for i in n:
				planted += 1 if p._mode[i] == FootPlant.LOCK else 0
			check(planted > 0, "%s: 언제나 딛고 있는 발이 있다" % kind)
			if p._swing >= 0 and p._swing != was:
				steps += 1
			was = p._swing
		check(steps >= 3, "%s: 반 바퀴 도는 동안 여러 걸음(%d)" % [kind, steps])
		v.free()
	fx.free()


func test_beasts_bend_when_turning() -> void:
	var fx := CombatFx.new()
	var v := _view("hound", 1, fx)
	check(v.model.lean != null and v.model.lean.four, "네발짐승도 앞다리부터 도는 휨이 있다")
	v.free()
	fx.free()


## 짐승의 이름과 생명 막대는 제 머리를 덮지 않는다(g1.3.864): 화면 위쪽을 보고 선 짐승은 머리가 이름 자리까지 올라왔다.
func test_beast_tag_clears_its_head() -> void:
	var fx := CombatFx.new()
	var up := Vector3(0.0, 0.7071, -0.7071)   # 화면 위쪽(45도 카메라)
	for kind: String in ["hound", "beast_alpha", "chain_hound"]:
		var v := _view(kind, 1, fx)
		(Engine.get_main_loop() as SceneTree).root.add_child(v)
		for yaw: float in [0.0, PI]:   # 화면 아래쪽을 봄 · 위쪽을 봄
			v.rotation.y = yaw
			v._tag_h = 0.0
			var h := v._tag_height(up, 0.1)
			var sk := v.model.skeleton
			var head := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin - v.global_position
			check((Vector3.UP * (h + 0.35)).dot(up) > head.dot(up) + 0.1, "%s: 막대가 머리보다 위(%.2f)" % [kind, h])
		v.free()
	fx.free()
