extends RefCounted
## 사람 버릇: 봇이 「하고 싶은 것」(want)을 사람답게 고친다. 누르는 빠르기는 human_hand.gd가 맡고, 이것은 그 앞에서 무엇을 하려는지만 바꾼다.
##   var habit := Habit.new(seed, 붙는 무기 1.3 / 먼 무기 7.0)
##   w.step(hand.act(w, habit.want(w, cmd)))
##  - 큰 적(정예·네임드·보스) 앞에 서서 때리기만 하지 않는다: stay초쯤 치고 옆으로 1~3번 딸깍 자리를 옮긴다.
##  - 기술이 찬 것을 notice초 뒤에 알아챈다. 알아채면 걸음을 끊고 커서를 적에게 돌려 쓴다.
## stay·notice는 어림이다. 성훈 님이 직접 한 판의 누름 기록이 생기면 그것으로 맞춘다.

var stay := 2.0
var notice := 0.3
var reach := 1.3
var on := true
var _rng := RandomNumberGenerator.new()
var _left := 1.5
var _n := 0
var _to := Vector2.INF
var _t := 0.0
var _side := 1.0
var _ready: Dictionary = {}


func _init(seed_value := 1, reach_m := 1.3) -> void:
	_rng.seed = seed_value * 104729 + 7
	reach = reach_m
	for a in OS.get_cmdline_user_args():
		if a == "--habit=0":
			on = false
		elif a.begins_with("--stay="):
			stay = a.substr(7).to_float()
		elif a.begins_with("--notice="):
			notice = a.substr(9).to_float()


## dt = 부르는 간격(켜진 게임은 한 장마다 부르므로 장의 길이를 준다). 안 주면 규칙 한 칸.
func want(w: World, cmd: PlayerCmd, dt := 0.0) -> PlayerCmd:
	var h := dt if dt > 0.0 else w.dt
	if not on:
		return cmd
	var out := cmd.copy()
	var seen := false
	for a: Variant in _ready.keys():
		if not cmd.presses.has(a):
			_ready.erase(a)
	for a: Variant in cmd.presses:
		if not Player.SKILL_KEYS.has(a):
			continue
		_ready[a] = float(_ready.get(a, 0.0)) + h
		if float(_ready[a]) < notice:
			out.presses.erase(a)
		else:
			seen = true
	var foe: Enemy = w.enemy_by_id(cmd.target_id) if cmd.target_id >= 0 else null
	if cmd.presses.has(&"dash") or foe == null or not foe.rank in ["elite", "named", "boss"] or not (cmd.attack_held or cmd.attack_pressed):
		return out
	var pl := w.player
	if pl.act == Player.Act.SKILL:   # 기술을 쓰는 동안은 자리를 옮기지 않는다(시간은 흐름)
		_left -= h
		return out
	if seen and _n == 1 and _t > 0.3:   # 한 번은 옮기고, 그 뒤 찬 기술이 있으면 걸음을 줄이고 쓴다
		_n = 0
		_left = stay * _rng.randf_range(0.6, 1.5)
		return out
	if _n <= 0:
		_left -= h
		if _left > 0.0 or pl.pos.distance_to(foe.pos) > foe.radius + reach + 2.0:
			return out
		_n = _rng.randi_range(1, 3)
		if _rng.randf() < 0.4:
			_side = -_side
		_to = Vector2.INF
	if _to == Vector2.INF or pl.pos.distance_to(_to) < 0.6 or _t > 0.9:
		if _to != Vector2.INF:
			_n -= 1
			if _n <= 0:
				_left = stay * _rng.randf_range(0.6, 1.5)
				return out
		var d := pl.pos - foe.pos
		_to = foe.pos + d.normalized().rotated(_side * _rng.randf_range(1.2, 2.6) / maxf(d.length(), 1.5)) * (foe.radius + reach * _rng.randf_range(0.85, 1.1))
		_t = 0.0
		if not w.nav.walkable(_to):
			_side = -_side
	_t += h
	out.attack_held = false
	out.attack_pressed = false
	out.target_id = -1
	out.cursor = _to
	out.move_held = true
	out.move_pressed = true
	return out
