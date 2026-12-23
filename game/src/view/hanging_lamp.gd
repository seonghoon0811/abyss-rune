class_name HangingLamp
extends Node3D
## 장대 끝에 매달린 등불(g1.3.405): 걸린 점이 움직이면 뒤처졌다가 흔들려 돌아온다. 늘 아래로 늘어진다.

const LENGTH := 0.42       ## 걸린 점에서 무게 가운데까지(m)
const DAMP := 2.2          ## 흔들림이 잦아드는 빠르기(1/초)
const STEP := 1.0 / 60.0   ## 한 번에 푸는 가장 긴 시간

var _bob := Vector3.INF    ## 무게 가운데(세계)
var _vel := Vector3.ZERO


## hot = 불 결정 재질: 이 겉만 식은 푸른 불(glow)로 바꾼다.
func setup(meshes: Array[Mesh], hot: Material, glow: Color) -> void:
	for m in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		for i in m.get_surface_count():
			if m.surface_get_material(i) == hot:
				var cold := StandardMaterial3D.new()
				cold.albedo_color = glow * 0.55
				cold.emission_enabled = true
				cold.emission = glow
				cold.emission_energy_multiplier = 1.3
				mi.set_surface_override_material(i, cold)
		add_child(mi)


func _process(delta: float) -> void:
	var size := global_basis.get_scale().y
	var at := global_position
	var arm := LENGTH * size
	if _bob == Vector3.INF or _bob.distance_to(at) > arm * 4.0:   # 처음이거나 자리를 건너뛰었다
		_bob = at + Vector3.DOWN * arm
		_vel = Vector3.ZERO
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, STEP)
		left -= dt
		_vel += (Vector3.DOWN * 9.8 * size - _vel * DAMP) * dt
		var next := _bob + _vel * dt
		next = at + (next - at).normalized() * arm
		_vel = (next - _bob) / dt
		_bob = next
	var up := (at - _bob).normalized()
	var fwd := (get_parent() as Node3D).global_basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	if fwd.length_squared() > 0.5:
		global_basis = Basis(up.cross(fwd), up, fwd).scaled(Vector3.ONE * size)
