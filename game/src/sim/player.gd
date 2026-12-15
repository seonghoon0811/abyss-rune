class_name Player
extends Entity
## 플레이어 규칙. 1단계: 우클릭 이동(누르고 있기·클릭 한 번), 벽 돌아가기(길 찾기), 가속, 즉시 멈춤, 몸 돌리기.
## 수치는 balance.json의 player·controls·world에서 시작할 때 한 번 읽는다.

var speed: float
var accel_tau: float
var turn_rate: float      ## 라디안/초. 반 바퀴(π)를 turn_time에 돈다.
var arrive_dist: float
var hold_repath: float
var snap: float
var hp: float
var hp_max: float

var nav: NavGrid
var vel: Vector2 = Vector2.ZERO
var cur_speed: float = 0.0
## 따라갈 점들(마지막 = 목적지). 비면 멈춤.
var path := PackedVector2Array()
var _repath_cd: float = 0.0
var _last_goal := Vector2.INF

## 측정용(봇·시험)
var walked: float = 0.0
var path_searches: int = 0


func _init(data: GameData) -> void:
	var p := data.section("player")
	var c := data.section("controls")
	radius = float(p["radius"])
	speed = float(p["speed"])
	hp_max = float(p["hp"])
	hp = hp_max
	accel_tau = float(c["accel_tau"])
	arrive_dist = float(c["arrive_dist"])
	hold_repath = float(c["hold_repath"])
	snap = data.num("world.snap")
	var turn_time := float(c["turn_time"])
	turn_rate = PI / turn_time if turn_time > 0.0 else INF


var has_target: bool:
	get:
		return not path.is_empty()


var move_target: Vector2:
	get:
		return path[path.size() - 1] if not path.is_empty() else pos


func place(p: Vector2) -> void:
	teleport(p)
	stop()


func stop() -> void:
	path.clear()
	vel = Vector2.ZERO
	cur_speed = 0.0
	_last_goal = Vector2.INF


func tick(cmd: PlayerCmd, dt: float) -> void:
	_repath_cd -= dt
	_read_move(cmd)
	_move(dt)


## 이동 명령: 새로 누르면 바로 길을 정하고, 누르고 있으면 커서를 따라간다.
## 곧게 갈 수 있으면 매 칸 바로 갱신(가벼움), 벽을 돌아가야 하면 hold_repath 간격으로만 길을 다시 찾는다.
func _read_move(cmd: PlayerCmd) -> void:
	if not (cmd.move_held or cmd.move_pressed):
		return
	var goal := nav.resolve_target(cmd.cursor, pos, snap)
	if goal == Vector2.INF:
		return
	if nav.line_clear(pos, goal):
		path.clear()
		path.append(goal)
		_last_goal = goal
		return
	var moved_goal := _last_goal == Vector2.INF or goal.distance_squared_to(_last_goal) > 0.25
	if cmd.move_pressed or (_repath_cd <= 0.0 and moved_goal):
		set_path(nav.find_path(pos, goal))
		_last_goal = goal
		_repath_cd = hold_repath


func set_path(p: PackedVector2Array) -> void:
	path = p
	path_searches += 1


func _move(dt: float) -> void:
	if path.is_empty():
		vel = Vector2.ZERO
		cur_speed = 0.0  # 즉시 멈춤(Q2 1-7)
		return
	# 속도 크기는 시간 상수 accel_tau로 붙고(프레임 수와 무관), 방향은 바로 다음 점 쪽(디아블로·로아식 반응).
	var k := 1.0 - exp(-dt / accel_tau) if accel_tau > 0.0 else 1.0
	cur_speed = lerpf(cur_speed, speed, k)
	var budget := cur_speed * dt
	var start := pos
	# 한 칸 안에서 여러 꺾임점을 지나도 속도를 잃지 않게 남은 거리만큼 이어서 간다.
	while budget > 0.0 and not path.is_empty():
		var seg := path[0] - pos
		var dist := seg.length()
		if dist <= maxf(budget, 1e-6):
			pos = path[0]
			budget -= dist
			path.remove_at(0)
		else:
			pos += seg / dist * budget
			budget = 0.0
	var step := pos - start
	walked += step.length()
	if step.length_squared() > 1e-10:
		vel = step / dt
		_turn_toward(step.angle(), dt)
	if path.is_empty():
		vel = Vector2.ZERO
		cur_speed = 0.0


func _turn_toward(target_angle: float, dt: float) -> void:
	facing = rotate_toward(facing, target_angle, turn_rate * dt)
