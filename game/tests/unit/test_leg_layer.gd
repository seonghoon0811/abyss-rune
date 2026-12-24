extends TestCase
## 걸으며 쏘기 다리(g1.3.403, LegLayer · CharacterModel.walk_legs): 기술 동작을 튼 채 몸을 옮기면 다리만 가는 쪽으로 달리고,
## 디딘 발은 땅에서 거의 안 미끄러지며(가는 빠르기의 10% 안), 땅을 뚫지 않고, 가슴(spine_03)부터 위는 기술 자세 그대로다.
## 게임 안 자세 그대로의 긴 표·그림은 tests/leg_audit.gd.

const DT := 1.0 / 60.0


func _hero(kind: String) -> CharacterModel:
	var h := CharacterModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(true, "hero", kind)
	return h


## 한 장: 기술 동작 t초 자세 → 다리 층 → 뼈 자리(뼈대 좌표).
func _frame(h: CharacterModel, t: float) -> void:
	h.anim.seek(t, true)
	h.skeleton.force_update_all_bone_transforms()
	h.legs._process_modification()


func test_walk_legs_track_ground() -> void:
	for spec: Array in [["bow", "h_rapid"], ["lamp_staff", "l_chant"], ["greatsword", "b_flurry"]]:
		var h := _hero(str(spec[0]))
		check(h.legs != null, "%s: 주인공 몸에 다리 층이 있다" % spec[0])
		var sk := h.skeleton
		var balls := [sk.find_bone("ball_l"), sk.find_bone("ball_r")]
		var chest := sk.find_bone("spine_03")
		h.play(str(spec[1]), 0.0)
		for deg: float in [0.0, 90.0, -90.0, 180.0]:
			var a := deg_to_rad(deg)
			var v := (sk.global_transform.basis * Vector3(sin(a), 0.0, cos(a)))
			v.y = 0.0
			v = v.normalized() * 4.5
			var off := Vector3.ZERO
			var last: Array = []
			var slides: Array[float] = []
			var low := INF
			var chest_turn := 0.0
			h.legs.weight = 0.0
			h.legs.back_k = 0.0
			for i in 90:
				h.walk_legs(v, true, DT)
				off += v * DT
				_frame(h, 0.5)
				var g := sk.global_transform
				var now := [g * sk.get_bone_global_pose(balls[0]).origin + off, g * sk.get_bone_global_pose(balls[1]).origin + off]
				if i >= 20 and not last.is_empty():
					for s in 2:
						var p0: Vector3 = last[s]
						var p1: Vector3 = now[s]
						low = minf(low, p1.y)
						if p0.y < 0.03 and p1.y < 0.03:
							slides.append(Vector2(p1.x - p0.x, p1.z - p0.z).length() / DT)
					# 가슴: 다리 층을 끈 같은 자세와 견줌
					var with_q := sk.get_bone_global_pose(chest).basis.get_rotation_quaternion()
					h.anim.seek(0.5, true)
					sk.force_update_all_bone_transforms()
					var bare_q := sk.get_bone_global_pose(chest).basis.get_rotation_quaternion()
					chest_turn = maxf(chest_turn, rad_to_deg(with_q.angle_to(bare_q)))
				last = now
			slides.sort()
			var med := slides[slides.size() / 2] if not slides.is_empty() else 99.0
			check(not slides.is_empty() and med < 0.45, "%s %s %+.0f°: 디딘 발 미끄러짐 중앙값 %.2fm/s < 0.45(가는 빠르기 4.5)" % [spec[0], spec[1], deg, med])
			check(low > -0.01, "%s %+.0f°: 발이 땅을 안 뚫음(%.3f)" % [spec[0], deg, low])
			check(chest_turn < 1.0, "%s %+.0f°: 가슴은 기술 자세 그대로(어긋남 %.2f°)" % [spec[0], deg, chest_turn])
			check((h.legs.back_k > 0.5) == (absf(deg) > 120.0), "%s %+.0f°: 뒤로 갈 때만 뒷걸음(%.2f)" % [spec[0], deg, h.legs.back_k])
		h.free()


func test_walk_legs_off_leaves_clip() -> void:
	var h := _hero("bow")
	h.play("h_rapid", 0.0)
	for i in 30:
		h.walk_legs(Vector3(3, 0, 0), false, DT)
	eq(h.legs.weight, 0.0, "끈 동안은 다리 층 무게 0")
	h.walk_legs(Vector3(3, 0, 0), true, DT)
	check(h.legs.weight > 0.0 and h.legs.weight < 0.2, "켤 때는 0.15초에 걸쳐 올라감(%.2f)" % h.legs.weight)
	h.free()

