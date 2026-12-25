class_name TicketView
extends Node3D
## 공방의 파수병 제7호가 번호를 부를 때 바닥에서 올라오는 번호판 셋(FoeRules ticket). 내 번호판만 금 속이 타오르고 그 위로 빛이 선다.
## 내리찍기가 지나가면 셋 다 도로 가라앉고 이 노드도 사라진다. 규칙은 정하지 않는다.

const CALLED := Color(0.62, 0.86, 1.0)
const SIZE := 1.45
const SUNK := -0.24


func setup(pts: Array, mine: int, sec: float, vfx: VfxKit, fx: CombatFx) -> void:
	var kit := EnvKit.new()
	for i in pts.size():
		var p: Vector2 = pts[i]
		var plate := Node3D.new()
		plate.position = Vector3(p.x, SUNK, p.y)
		plate.rotation.y = PI * 0.25   # 금이 화면에서 바로 선다
		plate.scale = Vector3.ONE * SIZE
		for m in RelicLook.dress(kit, "nm_t_ticket%d" % (i + 1)):
			var mi := MeshInstance3D.new()
			mi.mesh = m
			plate.add_child(mi)
		add_child(plate)
		var tw := create_tween()
		tw.tween_interval(0.16 + 0.17 * i)
		tw.tween_property(plate, ^"position:y", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(vfx.sparks.bind(Vector3(p.x, 0.15, p.y), Vector3.UP, Color(0.8, 0.74, 0.62), 8, 2.0, 80.0, 0.4, 0.4, 9.0))
		tw.tween_interval(maxf(sec - 0.40 - 0.17 * i + 0.35, 0.1))
		tw.tween_property(plate, ^"position:y", SUNK, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if i != mine:
			continue
		var glow := OmniLight3D.new()
		glow.light_color = CALLED
		glow.omni_range = 3.4
		glow.light_energy = 0.0
		glow.position = Vector3(p.x, 0.9, p.y)
		add_child(glow)
		var lit := create_tween()
		lit.tween_interval(0.55)
		lit.tween_property(glow, ^"light_energy", 3.6, 0.2)
		lit.tween_callback(fx.shock.bind(Vector3(p.x, 0.16, p.y), 1.9, 0.6, CALLED))
		lit.tween_interval(maxf(sec - 0.6, 0.1))
		lit.tween_property(glow, ^"light_energy", 0.0, 0.4)
	get_tree().create_timer(sec + 1.2).timeout.connect(queue_free)
