class_name Player
extends Entity
## 플레이어 규칙. 0단계: 이동(누르고 있기·클릭 한 번), 가속, 즉시 멈춤, 몸 돌리기.
## 수치는 balance.json의 player·controls에서 시작할 때 한 번 읽는다.

var speed: float
var accel_tau: float
var turn_rate: float      ## 라디안/초. 반 바퀴(π)를 turn_time에 돈다.
var arrive_dist: float
var hp: float
var hp_max: float

var vel: Vector2 = Vector2.ZERO
var move_target: Vector2 = Vector2.ZERO
var has_target: bool = false

## 측정용(봇·시험): 이동한 총거리.
var walked: float = 0.0


func _init(data: GameData) -> void:
	var p := data.section("player")
	var c := data.section("controls")
	radius = float(p["radius"])
	speed = float(p["speed"])
	hp_max = float(p["hp"])
	hp = hp_max
	accel_tau = float(c["accel_tau"])
	arrive_dist = float(c["arrive_dist"])
	var turn_time := float(c["turn_time"])
	turn_rate = PI / turn_time if turn_time > 0.0 else INF


func tick(cmd: PlayerCmd, dt: float) -> void:
	_read_move(cmd)
	_move(dt)


func _read_move(cmd: PlayerCmd) -> void:
	if cmd.move_held or cmd.move_pressed:
		move_target = cmd.cursor
		has_target = true


func _move(dt: float) -> void:
	var want := Vector2.ZERO
	var to_target := move_target - pos
	var dist := to_target.length()
	if has_target and dist > arrive_dist:
		want = to_target / dist * speed
	else:
		has_target = false

	if want == Vector2.ZERO:
		vel = Vector2.ZERO  # 즉시 멈춤(Q2 1-7)
		return

	# 속도는 시간 상수 accel_tau로 목표에 붙는다(프레임 수와 무관한 지수 보간).
	var k := 1.0 - exp(-dt / accel_tau) if accel_tau > 0.0 else 1.0
	vel = vel.lerp(want, k)
	# 방향 전환은 즉시: 크기만 부드럽게 올리고 방향은 바로 목표 쪽(디아블로·로아식 반응).
	vel = want.normalized() * vel.length()

	var step := vel * dt
	if step.length() >= dist:
		step = to_target  # 넘어가지 않게 목표에서 멈춤
		has_target = false
	pos += step
	walked += step.length()
	_turn_toward(step.angle(), dt)


func _turn_toward(target_angle: float, dt: float) -> void:
	facing = rotate_toward(facing, target_angle, turn_rate * dt)
