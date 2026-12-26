class_name HangingLamp
extends Node3D
## 장대 끝에 매달린 등불(g1.3.405): 걸린 점이 움직이면 뒤처졌다가 흔들려 돌아온다. 늘 아래로 늘어진다.

const LENGTH := 0.42       ## 걸린 점에서 무게 가운데까지(m)
const DAMP := 2.2          ## 흔들림이 잦아드는 빠르기(1/초)
const WIDE := 1.15         ## 아래에서 가장 크게 벌어지는 각(rad). 장대가 홱 꺾여도 등불이 고리 위로 넘어가 거꾸로 서지 않는다(g1.3.860)
const STEP := 1.0 / 60.0   ## 한 번에 푸는 가장 긴 시간

var _bob := Vector3.INF    ## 무게 가운데(세계)
var _vel := Vector3.ZERO


## hot = 불 결정 재질: 이 겉만 등피 속의 식은 푸른 불로 바꾼다.
func setup(meshes: Array[Mesh], hot: Material) -> void:
	for m in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		for i in m.get_surface_count():
			if m.surface_get_material(i) == hot:
				mi.set_surface_override_material(i, CharacterModel.flame_mat(m, i))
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
		next = at + _within(next - at) * arm
		_vel = (next - _bob) / dt
		_bob = next
	var up := (at - _bob).normalized()
	var fwd := (get_parent() as Node3D).global_basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	if fwd.length_squared() > 0.5:
		global_basis = Basis(up.cross(fwd), up, fwd).scaled(Vector3.ONE * size)


## 걸린 점에서 무게까지의 방향을 아래쪽 WIDE 안으로 가둔다.
static func _within(to: Vector3) -> Vector3:
	var d := to.normalized()
	if d.angle_to(Vector3.DOWN) <= WIDE:
		return d
	var out := Vector3(d.x, 0.0, d.z).normalized()
	return (Vector3.DOWN * cos(WIDE) + out * sin(WIDE)).normalized()
