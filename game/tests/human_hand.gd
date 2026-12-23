extends RefCounted
## 사람 손(성훈 님 12-23 「사람은 마우스로 혼자 딸깍딸깍 누르면서 여기저기 누르면서 무빙을 하잖아. 넌 동시에 입력키를 수십 군데를 누르면서 테스트를 해」):
## 봇이 하고 싶은 것(want)을 받아, 사람이 마우스 하나와 키보드 왼손으로 낼 수 있는 입력으로 바꾼다. 봇·촬영 모두 이것을 거친다.
##   const Hand := preload("res://tests/human_hand.gd")
##   var hand := Hand.new(seed)               # 판마다 하나
##   w.step(hand.act(w, cmd))                 # 전엔 w.step(cmd)
##   router.override_cmd = hand.act(w, cmd, 1.0 / 30.0)   # 켜진 게임(한 장마다). 진짜 마우스 이벤트로 넣으려면 tests/human_mouse.gd
## 지키는 것
##  - 커서는 하나. 순간 이동하지 않고 먼 곳일수록 오래 걸려(0.1~0.3초) 옮겨 가고, 조금 빗나간다.
##  - 마우스 단추는 한 번에 하나. 이동은 한 곳씩 딸깍(누름 0.06~0.1초, 다음 누름까지 0.2~0.36초), 공격은 적 위에서 누른 채.
##  - 키는 왼손으로 한 번에 하나, 0.16초 넘게 띄워서. 겨누는 기술·대시는 커서가 닿은 뒤에 누른다.
##  - 마음은 0.12~0.2초마다 한 번만 바꾼다(매 칸 방향을 바꾸지 않음).

const OFF_ARG := "--hand=0"   ## 옛 방식과 견줄 때만

var clicks := 0        ## 마우스 누름 수
var keys := 0          ## 키 누름 수
var secs := 0.0
var on := true

var _rng := RandomNumberGenerator.new()
var _at := Vector2.INF          # 지금 커서
var _from := Vector2.ZERO       # 옮기기 시작한 곳
var _to := Vector2.ZERO         # 옮겨 갈 곳
var _move_t := 0.0              # 옮긴 시간
var _move_len := 0.0            # 옮기는 데 걸리는 시간
var _miss := Vector2.ZERO       # 빗나감
var _think := 0.0               # 다음에 마음을 고칠 때까지
var _btn := ""                  # 하려는 마우스 단추: "" · move · attack
var _goal := Vector2.ZERO
var _foe := -1
var _use := -1
var _loot := -1
var _foe_down := -1            # 누를 때 노린 적
var _down := ""                 # 지금 눌린 단추
var _down_t := 0.0
var _rest := 0.0                # 다음 누름까지
var _fresh := false             # 마지막 누름 뒤에 다시 생각했나(생각 없이 연거푸 누르지 않게)
var _since := 9.0               # 마지막 이동 누름 뒤 지난 시간
var _clicked := Vector2.INF     # 마지막에 누른 이동 자리
var _key_rest := 0.0
var _key: StringName = &""      # 누르려고 마음먹은 키(커서가 닿기를 기다림)
var _last_key: StringName = &""
var _key_age := 0.0
var _key_hold: StringName = &""


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value * 7919 + 13
	on = not OS.get_cmdline_user_args().has(OFF_ARG)


func act(w: World, want: PlayerCmd, dt := 0.0) -> PlayerCmd:
	if not on:
		return want
	var h := dt if dt > 0.0 else w.dt
	var p := w.player
	secs += h
	if _at == Vector2.INF:
		_at = p.pos + Vector2(2, 0)
		_aim(_at)
	_think -= h
	_rest -= h
	_since += h
	_key_rest -= h
	_read(want, w)
	_track(w, h)
	var out := PlayerCmd.new()
	out.cursor = _at
	out.stand_held = want.stand_held
	_mouse(w, out, h)
	_keys(want, out, h)
	return out


## 차례를 적어 놓고 누를 때(tests/human_mouse.gd play): 커서만 사람 빠르기로 옮기고 단추는 부르는 쪽이 정한다.
func point(to: Vector2) -> void:
	_miss = Vector2.ZERO
	_aim(to)


func follow(to: Vector2, fresh: bool) -> void:
	if fresh:
		point(to)
	_to = to


func there() -> bool:
	return _there()


func raw(w: World, want: PlayerCmd, dt: float) -> PlayerCmd:
	secs += dt
	if _at == Vector2.INF:
		_at = w.player.pos + Vector2(2, 0)
		_aim(want.cursor)
	_track(w, dt)
	var out := want.copy()
	out.cursor = _at
	return out


## 1초에 누른 수(마우스·키).
func rate() -> float:
	return (clicks + keys) / maxf(secs, 0.001)


## 하고 싶은 것을 읽는다. 키는 급하니 바로 마음먹고, 마우스는 _think마다만 고친다.
func _read(want: PlayerCmd, w: World) -> void:
	if _key == &"":
		for k: StringName in [&"flask", &"dash"]:   # 살려고 누르는 것부터
			if want.presses.has(k):
				_key = k
				break
		if _key == &"":
			for k: StringName in want.presses:
				_key = k
				break
		if _key != &"":
			_key_age = 0.0
			if _key == &"dash":
				_think = 0.0
	if _think > 0.0:
		return
	_think = _rng.randf_range(0.12, 0.2)
	_fresh = true
	var b := "attack" if want.attack_held or want.attack_pressed else ("move" if want.move_held or want.move_pressed else "")
	if want.move_held and want.attack_held:   # 길잡이 달리며 쏘기: 두 단추를 함께 누른 채 커서는 달릴 쪽(커서는 하나)
		b = "run"
	var aims := b != "" or not want.presses.is_empty()
	_btn = b
	_use = want.use_id
	_loot = want.loot_id
	_foe = want.target_id if b == "attack" or b == "" else -1
	if aims and want.cursor.distance_to(_goal) > (0.35 if b == "attack" else 0.6):
		_goal = want.cursor
		_miss = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 0.12 + 0.02 * minf(want.cursor.distance_to(w.player.pos), 15.0))   # 화면 안 거리까지만: 240m 앞을 겨눌 때 정한 5m 빗나감이 다 와서도 남아 제자리에 섰다(g1.3.491)
		_aim(_goal + _miss)


func _aim(to: Vector2) -> void:
	_from = _at
	_to = to
	_move_t = 0.0
	_move_len = 0.05 + 0.055 * log(1.0 + _from.distance_to(to) / 0.5) / log(2.0)   # 먼 곳일수록 오래(피츠의 법칙 꼴): 1m 0.14초, 6m 0.25초, 12m 0.31초


## 커서를 옮긴다. 적을 겨누는 중이면 적을 따라간다.
func _track(w: World, h: float) -> void:
	if _foe >= 0:
		var e := w.enemy_by_id(_foe)
		if e != null and e.targetable():
			_goal = e.pos
			_to = e.pos + _miss
	_move_t += h
	var u := clampf(_move_t / maxf(_move_len, 0.01), 0.0, 1.0)
	_at = _from.lerp(_to, u * u * u * (10.0 - 15.0 * u + 6.0 * u * u))


func _there() -> bool:
	return _move_t >= _move_len


func _mouse(w: World, out: PlayerCmd, h: float) -> void:
	if _btn == "run":
		_down = "run"
		out.move_held = true
		out.attack_held = true
		return
	if _down == "run":
		_down = ""
	if _down != "":
		_down_t -= h
		# 공격은 싸우는 동안 누른 채. 다만 노리는 적이 바뀌면(앞 적이 쓰러짐 등) 떼고 새 적을 다시 누른다
		var keep := _down == "attack" and _btn == "attack" and _foe == _foe_down
		if _down_t > 0.0 or keep:
			_hold(w, out)
			return
		_down = ""
		_rest = _rng.randf_range(0.04, 0.09)
		return
	if _btn == "" or _rest > 0.0 or not _there():
		return
	if _btn == "move":
		var again := _clicked != Vector2.INF and _clicked.distance_to(_to) < 0.5
		if again and w.player.pos.distance_to(_clicked) < 0.3:
			return   # 이미 그 자리
		if not _fresh or (again and _since < 0.6):   # 같은 곳은 드문드문 다시 누른다
			return
		_fresh = false
		_since = 0.0
		_down = "move"
		_down_t = _rng.randf_range(0.06, 0.1)
		_hold(w, out)
		out.move_pressed = true
		_clicked = _at
		clicks += 1
		_rest = 0.0
		_think = maxf(_think, _down_t + _rng.randf_range(0.14, 0.26))   # 누른 뒤 잠깐 보고 다음 자리를 고른다
	else:
		_down = "attack"
		_foe_down = _foe
		_down_t = _rng.randf_range(0.07, 0.11)
		_clicked = Vector2.INF
		_hold(w, out)
		out.attack_pressed = true
		clicks += 1


func _hold(w: World, out: PlayerCmd) -> void:
	out.use_id = _use
	out.loot_id = _loot
	if _down == "move":
		out.move_held = true
		return
	out.attack_held = true
	if _foe >= 0:
		var e := w.enemy_by_id(_foe)
		if e != null and _at.distance_to(e.pos) < e.radius + 0.7:   # 커서가 정말 적 위에 있을 때만
			out.target_id = _foe


func _keys(want: PlayerCmd, out: PlayerCmd, h: float) -> void:
	if _key_hold != &"":
		if want.holds.has(_key_hold):
			out.holds[_key_hold] = true
		else:
			_key_hold = &""
	if _key == &"":
		return
	_key_age += h
	if _key_age > 0.6:   # 때를 놓쳤으면 잊는다
		_key = &""
		return
	if _key_rest > 0.0 or (_key != &"flask" and not _there()):
		return
	out.presses[_key] = true
	if want.holds.has(_key):
		_key_hold = _key
	keys += 1
	_key_rest = _rng.randf_range(0.16, 0.26) if _key != _last_key else _rng.randf_range(0.4, 0.6)   # 같은 키를 다다닥 누르지 않는다
	_last_key = _key
	_key = &""
