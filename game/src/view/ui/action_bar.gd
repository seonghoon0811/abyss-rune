class_name ActionBar
extends Control
## 화면 아래 가운데 행동 막대(디아블로4·POE2식): 왼쪽 체력 구슬 · 가운데 칸(물약·좌클릭·우클릭·Q W E R·F·대시) · 오른쪽 룬빛 구슬.
## 글자 대신 모양: 칸마다 손으로 그린 작은 그림(베기 호·발자국·물약 병·대시 화살) + 모서리 키 표시 + 재사용 대기 부채꼴.
## 색 규칙: 체력 = 검붉은 피빛(적 공격 #d8344c와 다른 어두운 색), 룬빛 = 호박빛, 틀 = 검은 쇠·잿빛 돌.

const W := 920.0
const H := 168.0
const ORB_R := 60.0
const SLOT := 52.0
const GAP := 5.0
const ORB_SHADER: Shader = preload("res://src/view/ui/orb.gdshader")
const FONT: Font = preload("res://assets/fonts/NotoSansKR-Bold.ttf")
const IRON := Color(0.16, 0.15, 0.14)
const IRON_HI := Color(0.42, 0.37, 0.3)
const BONE := Color(0.86, 0.8, 0.68)
const DIM := Color(0.42, 0.4, 0.37)

## 칸: [키 표시, 종류, 쓸 수 있나(지금 판)]. Q·W·E·R·F = 임시 스킬(g1.3.41, balance skills).
const SLOTS := [
	["1", "flask", true], ["좌", "slash", true], ["우", "move", true],
	["Q", "skill_q", true], ["W", "skill_w", true], ["E", "skill_e", true], ["R", "skill_r", true],
	["F", "ult", true], ["Space", "dash", true],
]
const EMBER := Color(1.0, 0.66, 0.28)

var world: World
var _hp_orb: ColorRect
var _rune_orb: ColorRect
var _hp_mat: ShaderMaterial
var _rune_mat: ShaderMaterial
var _hp_shown := 1.0
var _hp_lag := 1.0          ## 줄어든 체력이 천천히 따라오는 띠(맞은 양이 보이게)
var _hp_flash := 0.0
var _last_hp := -1.0
var _rune_shown := 0.0
var _press: Array[float] = []   ## 칸을 누른 뒤 지난 시간(누름 번쩍)
var _fail: Array[float] = []    ## 룬빛이 모자라 못 쓴 뒤 지난 시간(칸 어둡게 번쩍)
var _ready: Array[float] = []   ## 재사용 대기가 막 끝난 뒤 지난 시간(테두리 한 번 빛남)
var _was_cd: Array[bool] = []
var _fail_n := 0


func setup(w: World) -> void:
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -W * 0.5
	offset_right = W * 0.5
	offset_top = -H - 6.0
	offset_bottom = -6.0
	_hp_mat = ShaderMaterial.new()
	_hp_mat.shader = ORB_SHADER
	_hp_mat.set_shader_parameter(&"liquid", Color(0.34, 0.05, 0.05))
	_hp_mat.set_shader_parameter(&"liquid_hi", Color(0.78, 0.2, 0.12))
	_hp_orb = _orb(Vector2(ORB_R + 14.0, H - ORB_R - 10.0), _hp_mat)
	_rune_mat = ShaderMaterial.new()
	_rune_mat.shader = ORB_SHADER
	_rune_mat.set_shader_parameter(&"liquid", Color(0.42, 0.22, 0.04))
	_rune_mat.set_shader_parameter(&"liquid_hi", Color(1.0, 0.66, 0.25))
	_rune_mat.set_shader_parameter(&"time_k", 0.7)
	_rune_orb = _orb(Vector2(W - ORB_R - 14.0, H - ORB_R - 10.0), _rune_mat)
	for i in SLOTS.size():
		_press.append(9.0)
		_fail.append(9.0)
		_ready.append(9.0)
		_was_cd.append(false)


func _orb(center: Vector2, mat: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.material = mat
	r.position = center - Vector2(ORB_R, ORB_R)
	r.size = Vector2(ORB_R, ORB_R) * 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.show_behind_parent = false
	add_child(r)
	return r


## 누른 칸 번쩍(화면 입력 쪽에서 알려 준다).
func pressed(kind: String) -> void:
	for i in SLOTS.size():
		if SLOTS[i][1] == kind:
			_press[i] = 0.0


func tick(delta: float) -> void:
	var pl := world.player
	var k := clampf(pl.hp / maxf(pl.hp_max, 1.0), 0.0, 1.0)
	if _last_hp >= 0.0 and pl.hp < _last_hp - 0.5:
		_hp_flash = 1.0
	_last_hp = pl.hp
	_hp_shown = move_toward(_hp_shown, k, delta * 3.0)
	_hp_lag = k if k > _hp_lag else move_toward(_hp_lag, k, delta * 0.45)
	_hp_flash = maxf(_hp_flash - delta * 3.0, 0.0)
	_hp_mat.set_shader_parameter(&"fill", _hp_shown)
	_hp_mat.set_shader_parameter(&"flash", _hp_flash)
	_rune_shown = move_toward(_rune_shown, clampf(pl.rune / maxf(pl.rune_max, 1.0), 0.0, 1.0), delta * 1.5)
	_rune_mat.set_shader_parameter(&"fill", _rune_shown)
	for i in _press.size():
		_press[i] += delta
		_fail[i] += delta
		_ready[i] += delta
		var kind := StringName(str(SLOTS[i][1]))
		if pl.skills.has(kind):
			var cd_now := float(pl.skill_cd[kind]) > 0.0
			if _was_cd[i] and not cd_now:
				_ready[i] = 0.0
			_was_cd[i] = cd_now
	if pl.skill_fail_n != _fail_n:
		_fail_n = pl.skill_fail_n
		for i in SLOTS.size():
			if StringName(str(SLOTS[i][1])) == pl.skill_fail:
				_fail[i] = 0.0
	queue_redraw()


func _draw() -> void:
	var pl := world.player
	# 바탕 돌판(두 구슬 사이) + 쇠 테
	var x0 := ORB_R * 2.0 + 8.0
	var x1 := W - ORB_R * 2.0 - 8.0
	var plate := Rect2(x0, H - SLOT - 30.0, x1 - x0, SLOT + 24.0)
	draw_rect(plate, Color(0.045, 0.042, 0.04, 0.92))
	draw_rect(plate.grow(-3.0), Color(0.08, 0.075, 0.07, 0.6), false, 1.0)
	draw_line(plate.position, plate.position + Vector2(plate.size.x, 0), IRON_HI, 2.0)
	draw_line(plate.position + Vector2(0, plate.size.y), plate.end, IRON, 2.0)
	# 칸
	var n := SLOTS.size()
	var total := n * SLOT + (n - 1) * GAP + 2.0 * 10.0   # 무리 사이 틈 두 곳
	var x := (W - total) * 0.5
	var y := H - SLOT - 18.0
	for i in n:
		if i == 3 or i == 7:
			x += 10.0
		_draw_slot(Rect2(x, y, SLOT, SLOT), i, pl)
		x += SLOT + GAP
	# 구슬 테(쇠 고리 + 안쪽 홈) — 구슬 그림(ColorRect) 위에 그린다
	_orb_frame(_hp_orb.position + Vector2(ORB_R, ORB_R), pl.hp, pl.hp_max, "체력", _hp_lag)
	_orb_frame(_rune_orb.position + Vector2(ORB_R, ORB_R), pl.rune, pl.rune_max, "룬빛", -1.0)


func _orb_frame(c: Vector2, v: float, vmax: float, tag: String, lag: float) -> void:
	# 줄어든 체력 자국: 구슬 오른쪽 가장자리에 남은 띠(천천히 따라 내려옴)
	if lag >= 0.0:
		var now := clampf(v / maxf(vmax, 1.0), 0.0, 1.0)
		if lag > now + 0.005:
			var a0 := PI * 0.5 - (now * 2.0 - 1.0) * -PI * 0.5
			var a1 := PI * 0.5 - (lag * 2.0 - 1.0) * -PI * 0.5
			draw_arc(c, ORB_R - 3.0, minf(a0, a1) - PI, maxf(a0, a1) - PI, 16, Color(0.95, 0.75, 0.5, 0.55), 3.0)
	draw_arc(c, ORB_R + 3.0, 0.0, TAU, 64, Color(0.02, 0.02, 0.02), 6.0)
	draw_arc(c, ORB_R + 6.0, 0.0, TAU, 64, IRON_HI, 2.5)
	draw_arc(c, ORB_R + 1.0, 0.0, TAU, 64, Color(0.3, 0.27, 0.22), 1.5)
	# 위쪽 쇠 걸쇠 네 개
	for k in 4:
		var a := -PI * 0.5 + (float(k) - 1.5) * 0.42
		var p := c + Vector2(cos(a), sin(a)) * (ORB_R + 6.0)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), IRON_HI)
	# 수치(개조식 태그): "체력 84/100"
	var s := "%s %d/%d" % [tag, roundi(v), roundi(vmax)]
	var tw := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var tp := c + Vector2(-tw * 0.5, -ORB_R - 14.0)   # 구슬 위(아래는 화면 끝이라 잘림)
	draw_string_outline(FONT, tp, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.9))
	draw_string(FONT, tp, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, BONE)


func _draw_slot(r: Rect2, i: int, pl: Player) -> void:
	var spec: Array = SLOTS[i]
	var kind := str(spec[1])
	var usable := bool(spec[2])
	draw_rect(r, Color(0.02, 0.02, 0.02, 0.95))
	draw_rect(r.grow(-2.0), Color(0.07, 0.065, 0.06) if usable else Color(0.04, 0.038, 0.036))
	var c := r.get_center()
	var col := BONE if usable else DIM
	match kind:
		"slash":
			# 대검 베기: 굵은 호 + 칼날 선
			draw_arc(c + Vector2(4, 6), 17.0, PI * 1.05, PI * 1.85, 14, col, 3.0)
			draw_line(c + Vector2(-10, 12), c + Vector2(12, -12), col, 2.0)
			draw_line(c + Vector2(-13, 9), c + Vector2(-7, 15), col, 2.0)
		"move":
			# 이동: 발자국 두 개
			draw_circle(c + Vector2(-7, 6), 4.5, col)
			draw_circle(c + Vector2(-7, -1), 3.0, col)
			draw_circle(c + Vector2(7, -4), 4.5, col)
			draw_circle(c + Vector2(7, -11), 3.0, col)
		"dash":
			for k in 3:
				var ox := -10.0 + k * 8.0
				var a := col
				a.a = 0.45 + k * 0.27
				draw_polyline(PackedVector2Array([c + Vector2(ox, -10), c + Vector2(ox + 9, 0), c + Vector2(ox, 10)]), a, 3.0)
		"flask":
			# 물약 병: 둥근 몸 + 목 + 검붉은 액체
			draw_rect(Rect2(c + Vector2(-4, -16), Vector2(8, 8)), col, false, 1.5)
			draw_circle(c + Vector2(0, 4), 12.0, Color(0.05, 0.04, 0.04))
			draw_circle(c + Vector2(0, 6), 9.0, Color(0.6, 0.1, 0.08) if pl.flask_charges > 0 else Color(0.15, 0.1, 0.09))
			draw_arc(c + Vector2(0, 4), 12.0, 0.0, TAU, 24, col, 1.5)
		"skill_q":
			# 대지 가르기: 아래로 꽂히는 칼 + 앞으로 갈라지는 금
			draw_line(c + Vector2(-8, -15), c + Vector2(-8, 4), col, 3.0)
			draw_line(c + Vector2(-13, -9), c + Vector2(-3, -9), col, 2.0)
			draw_polyline(PackedVector2Array([c + Vector2(-8, 8), c + Vector2(-1, 5), c + Vector2(3, 10), c + Vector2(9, 6), c + Vector2(15, 11)]), col, 2.0)
		"skill_w":
			# 회전베기: 거의 한 바퀴 도는 호 + 화살 끝
			draw_arc(c, 13.0, -PI * 0.35, PI * 1.45, 24, col, 3.0)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * 13.0
			draw_polyline(PackedVector2Array([tip + Vector2(-7, -3), tip, tip + Vector2(-1, 7)]), col, 2.0)
		"skill_e":
			# 돌진 베기: 속도 줄 + 앞으로 찌르는 칼
			for k in 3:
				draw_line(c + Vector2(-16, -7 + k * 7), c + Vector2(-6 + k * 2, -7 + k * 7), Color(col, 0.5 + k * 0.2), 2.0)
			draw_line(c + Vector2(-4, 0), c + Vector2(15, 0), col, 3.0)
			draw_line(c + Vector2(-2, -5), c + Vector2(-2, 5), col, 2.0)
		"skill_r":
			# 전쟁 함성: 한 점에서 퍼지는 물결 세 겹
			draw_circle(c + Vector2(-9, 0), 3.5, col)
			for k in 3:
				draw_arc(c + Vector2(-9, 0), 7.0 + k * 6.0, -0.75, 0.75, 10, Color(col, 1.0 - k * 0.22), 2.0)
		"ult":
			# 룬 폭발: 룬 마름모 + 바깥으로 뻗는 빛
			var dm := PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0), c + Vector2(0, -8)])
			draw_polyline(dm, col, 2.5)
			for k in 8:
				var a := float(k) * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * 11.0, c + Vector2(cos(a), sin(a)) * (16.0 if k % 2 == 0 else 14.0), col, 2.0)
		"locked":
			# 잠긴 칸: 빈 룬 홈(마름모) — 아직 배우지 않은 스킬
			var d := PackedVector2Array([c + Vector2(0, -11), c + Vector2(11, 0), c + Vector2(0, 11), c + Vector2(-11, 0), c + Vector2(0, -11)])
			draw_polyline(d, Color(0.3, 0.28, 0.26), 1.5)
	# 재사용 대기(대시·물약): 어두운 부채꼴 + 남은 초
	var cd := 0.0
	var cd_max := 1.0
	if kind == "dash":
		cd = pl.dash_cd_t
		cd_max = pl.dash_cd
	var sk := StringName(kind)
	var def: Dictionary = pl.skills.get(sk, {})
	if not def.is_empty():
		cd = float(pl.skill_cd[sk])
		cd_max = float(def.get("cd", 1.0))
		var cost := float(def.get("cost", 0.0))
		if cd <= 0.0 and pl.rune < cost:   # 룬빛 모자람: 칸 전체를 어둡게 + 푸른 잿빛
			draw_rect(r.grow(-2.0), Color(0.02, 0.03, 0.06, 0.6))
		if cost > 0.0:   # 룬빛 값(오른쪽 아래, 호박색)
			var ct := "%d" % roundi(cost)
			var cw := FONT.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var cp := r.end + Vector2(-cw - 3, -3)
			draw_string_outline(FONT, cp, ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0))
			draw_string(FONT, cp, ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, EMBER if pl.rune >= cost else Color(0.5, 0.45, 0.4))
		if sk == &"skill_r" and pl.buff_t > 0.0:   # 함성 강화 남은 시간: 칸 아래 호박색 띠
			var bf := clampf(pl.buff_t / maxf(float(def.get("buff", 1.0)), 0.01), 0.0, 1.0)
			draw_rect(Rect2(r.position + Vector2(2, r.size.y - 5), Vector2((r.size.x - 4) * bf, 3)), EMBER)
	if cd > 0.0:
		var f := clampf(cd / maxf(cd_max, 0.01), 0.0, 1.0)
		var pts := PackedVector2Array([c])
		var steps := 24
		for s in steps + 1:
			var a := -PI * 0.5 + TAU * f * float(s) / steps
			var p := c + Vector2(cos(a), sin(a)) * SLOT
			p = p.clamp(r.position + Vector2(2, 2), r.end - Vector2(2, 2))
			pts.append(p)
		draw_colored_polygon(pts, Color(0, 0, 0, 0.62))
		var t := "%.1f" % cd
		var tw := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string_outline(FONT, c + Vector2(-tw * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0))
		draw_string(FONT, c + Vector2(-tw * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BONE)
	if kind == "flask":
		var t2 := "%d" % pl.flask_charges
		draw_string_outline(FONT, r.end + Vector2(-13, -4), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0))
		draw_string(FONT, r.end + Vector2(-13, -4), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, BONE)
	# 룬빛 모자람 번쩍(붉은 적 색 대신 어두운 잿빛 + 흔들림 없는 테)
	if _fail[i] < 0.35:
		draw_rect(r.grow(-1.0), Color(0.55, 0.6, 0.75, 0.7 * (1.0 - _fail[i] / 0.35)), false, 3.0)
	# 재사용 대기 끝 — 테두리 한 번 빛남
	if _ready[i] < 0.3:
		draw_rect(r.grow(1.0), Color(1.0, 0.75, 0.4, 0.8 * (1.0 - _ready[i] / 0.3)), false, 2.0)
	# 누름 번쩍
	if _press[i] < 0.18:
		draw_rect(r.grow(-1.0), Color(1.0, 0.8, 0.5, 0.5 * (1.0 - _press[i] / 0.18)), false, 3.0)
	# 테두리 + 키 표시(왼쪽 위)
	draw_rect(r, IRON_HI if usable else IRON, false, 1.5)
	var key := str(spec[0])
	draw_string_outline(FONT, r.position + Vector2(4, 14), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0))
	draw_string(FONT, r.position + Vector2(4, 14), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.85, 0.62) if usable else DIM)
