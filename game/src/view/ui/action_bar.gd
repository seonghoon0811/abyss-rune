class_name ActionBar
extends Control
## 화면 아래 가운데 행동 막대(g1.3.45 다시 그림 — 디아블로4·POE2·라스트 에포크 화면 구성 비교).
##   - 두 구슬은 쇠 고리·청동 입술·갈퀴 받침 속 유리병(유리 반사·가장자리 그늘은 틀 그림에 구워 둠), 액체는 orb.gdshader.
##   - 가운데 두꺼운 쇠판 홈에 칸 9개: 물약 | 좌·우클릭 | Q W E R | F | Space. 칸 = 깎은 쇠 틀 + 그린 스킬 그림.
##   - 키 표시는 칸 아래 작은 쇠 단추(쥐 단추는 쥐 모양), 수치는 구슬 안에 작게(참고작의 '자원 수치 표시' 켠 모습).
##   - 강화(전쟁 함성)는 판 위 왼쪽에 작은 그림 + 남은 초(참고작 버프 줄 자리).
## 틀·칸·그림은 tools/ui/build_ui_art.py가 구운 것. 배치 숫자는 그 파일의 FRAME_*·ORB_*·SLOT_PX와 같아야 한다.
## 색 규칙: 체력 = 검붉은 피빛(적 공격 #d8344c와 다른 어두운 색), 룬빛 = 호박빛.

const W := 1000.0
const H := 172.0
const ORB_R := 62.0
const ORB_HP := Vector2(86, 98)
const ORB_RUNE := Vector2(W - 86.0, 98)
const SLOT := 56.0
const GAP := 4.0
const GROUP_GAP := 12.0
const SLOT_Y := 100.0
const ICON_INSET := 5.5
const ORB_SHADER: Shader = preload("res://src/view/ui/orb.gdshader")

## 칸: [키 표시, 종류]. Q·W·E·R·F = 임시 스킬(g1.3.41, balance skills). LMB·RMB = 쥐 단추 그림.
const SLOTS := [
	["1", "flask"], ["LMB", "slash"], ["RMB", "move"],
	["Q", "skill_q"], ["W", "skill_w"], ["E", "skill_e"], ["R", "skill_r"],
	["F", "ult"], ["Space", "dash"],
]
const GROUP_START := [1, 3, 7, 8]   ## 이 칸 앞에서 무리 사이 틈
const EMBER := Color(1.0, 0.66, 0.28)

var world: World
var _hp_orb: ColorRect
var _rune_orb: ColorRect
var _frame: TextureRect
var _over: Control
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
var _slot_rects: Array[Rect2] = []


func setup(w: World) -> void:
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -W * 0.5
	offset_right = W * 0.5
	offset_top = -H
	offset_bottom = 0.0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hp_mat = ShaderMaterial.new()
	_hp_mat.shader = ORB_SHADER
	_hp_mat.set_shader_parameter(&"liquid", Color(0.3, 0.04, 0.04))
	_hp_mat.set_shader_parameter(&"liquid_hi", Color(0.74, 0.16, 0.1))
	_hp_orb = _orb(ORB_HP, _hp_mat)
	_rune_mat = ShaderMaterial.new()
	_rune_mat.shader = ORB_SHADER
	_rune_mat.set_shader_parameter(&"liquid", Color(0.4, 0.2, 0.04))
	_rune_mat.set_shader_parameter(&"liquid_hi", Color(1.0, 0.64, 0.24))
	_rune_mat.set_shader_parameter(&"time_k", 0.7)
	_rune_orb = _orb(ORB_RUNE, _rune_mat)
	_frame = TextureRect.new()
	_frame.texture = UiKit.FRAME
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_frame.position = Vector2.ZERO
	_frame.size = Vector2(W, H)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_over = Control.new()
	_over.position = Vector2.ZERO
	_over.size = Vector2(W, H)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	var n := SLOTS.size()
	var total := n * SLOT + (n - 1 - GROUP_START.size()) * GAP + GROUP_START.size() * GROUP_GAP
	var x := (W - total) * 0.5
	for i in n:
		if i > 0:
			x += GROUP_GAP if i in GROUP_START else GAP
		_slot_rects.append(Rect2(x, SLOT_Y, SLOT, SLOT))
		x += SLOT
		_press.append(9.0)
		_fail.append(9.0)
		_ready.append(9.0)
		_was_cd.append(false)


func _orb(center: Vector2, mat: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.material = mat
	var rr := ORB_R + 1.0   # 틀 구멍 가장자리 아래까지(틈 없이)
	r.position = center - Vector2(rr, rr)
	r.size = Vector2(rr, rr) * 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


## 누른 칸 번쩍(화면 입력 쪽에서 알려 준다).
func pressed(kind: String) -> void:
	for i in SLOTS.size():
		if SLOTS[i][1] == kind:
			_press[i] = 0.0


## 칸 화면 자리(시험·안내용).
func slot_rect(kind: String) -> Rect2:
	for i in SLOTS.size():
		if SLOTS[i][1] == kind:
			return _slot_rects[i]
	return Rect2()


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
	_over.queue_redraw()


## 그리기 순서를 그림 종류별로 묶는다(칸마다 그림·도형·글자를 번갈아 그리면 그리기 호출이 칸 수 × 4로 늘어남 — 웹은 호출 수가 fps를 좌우).
func _draw_over() -> void:
	var pl := world.player
	var st: Array[Dictionary] = []
	for i in SLOTS.size():
		st.append(_slot_state(i, pl))
	for i in SLOTS.size():   # 1) 스킬 그림(한 장 묶음)
		_over.draw_texture_rect_region(UiKit.ICONS, _slot_rects[i].grow(-ICON_INSET), UiKit.icon_region(str(SLOTS[i][1])), st[i]["tint"] as Color)
	for i in SLOTS.size():   # 2) 재사용 대기 부채꼴·번쩍(도형)
		_slot_shapes(_slot_rects[i], i, st[i], pl)
	for i in SLOTS.size():   # 3) 쇠 틀
		_over.draw_texture_rect(UiKit.SLOT, _slot_rects[i], false)
	for i in SLOTS.size():   # 4) 틀 위 번쩍·키 단추 바탕
		_slot_glow(_slot_rects[i], i, st[i], pl)
		UiKit.draw_keycap(_over, _key_at(i), str(SLOTS[i][0]), 11, not bool(st[i]["dim"]), 1)
	_orb_lag(ORB_HP, pl.hp, pl.hp_max, _hp_lag)
	for i in SLOTS.size():   # 5) 글자(키·남은 초·물약 수)
		UiKit.draw_keycap(_over, _key_at(i), str(SLOTS[i][0]), 11, not bool(st[i]["dim"]), 2)
		_slot_text(_slot_rects[i], i, st[i], pl)
	_orb_text(ORB_HP, pl.hp, pl.hp_max)
	_orb_text(ORB_RUNE, pl.rune, pl.rune_max)
	_draw_buffs(pl)


func _key_at(i: int) -> Vector2:
	var r := _slot_rects[i]
	return Vector2(r.get_center().x, r.end.y + 1.0)


## 줄어든 체력 자국: 액체 높이 지금~조금 전 사이 구간을 구슬 오른쪽 안 가장자리에 밝은 띠로.
func _orb_lag(c: Vector2, v: float, vmax: float, lag: float) -> void:
	var now := clampf(v / maxf(vmax, 1.0), 0.0, 1.0)
	if lag > now + 0.005:
		var a0 := asin(clampf(1.0 - now * 2.0, -1.0, 1.0))
		var a1 := asin(clampf(1.0 - lag * 2.0, -1.0, 1.0))
		_over.draw_arc(c, ORB_R - 3.0, minf(a0, a1), maxf(a0, a1), 16, Color(0.98, 0.78, 0.52, 0.6), 3.0)


## 구슬 안 수치(작게, 가운데).
func _orb_text(c: Vector2, v: float, vmax: float) -> void:
	var f := UiKit.serif()
	var s := "%d / %d" % [roundi(v), roundi(vmax)]
	var fs := 15
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := c + Vector2(-tw * 0.5, 6)
	_over.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.85))
	_over.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.92, 0.82, 0.92))


## 강화 줄: 판 위 왼쪽(물약 칸 위)부터 작은 그림 + 남은 초. 지금은 전쟁 함성 하나.
func _draw_buffs(pl: Player) -> void:
	if pl.buff_t <= 0.0:
		return
	var def: Dictionary = pl.skills.get(&"skill_r", {})
	var total := maxf(float(def.get("buff", 1.0)), 0.01)
	var r := Rect2(_slot_rects[0].position + Vector2(1, -58), Vector2(32, 32))
	_over.draw_rect(r.grow(2.0), Color(0.02, 0.02, 0.02, 0.9))
	_over.draw_texture_rect_region(UiKit.ICONS, r, UiKit.icon_region("skill_r"))
	# 남은 시간: 위에서부터 어두워지는 막(참고작 버프 시계)
	var gone := 1.0 - clampf(pl.buff_t / total, 0.0, 1.0)
	_over.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * gone)), Color(0, 0, 0, 0.55))
	_over.draw_rect(r.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
	var t := "%d" % ceili(pl.buff_t)
	var f := UiKit.SANS
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var tp := Vector2(r.end.x - tw - 2, r.end.y - 3)
	_over.draw_string_outline(f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0))
	_over.draw_string(f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE)


## 칸 하나의 지금 상태: 재사용 대기(남은·전체 초), 못 씀(룬빛 모자람·물약 없음), 그림 색.
func _slot_state(i: int, pl: Player) -> Dictionary:
	var kind := str(SLOTS[i][1])
	var cd := 0.0
	var cd_max := 1.0
	var dim := false
	if kind == "dash":
		cd = pl.dash_cd_t
		cd_max = pl.dash_cd
	var sk := StringName(kind)
	var def: Dictionary = pl.skills.get(sk, {})
	if not def.is_empty():
		cd = float(pl.skill_cd[sk])
		cd_max = float(def.get("cd", 1.0))
		dim = cd <= 0.0 and pl.rune < float(def.get("cost", 0.0))
	if kind == "flask" and pl.flask_charges <= 0:
		dim = true
	# 그림 색: 룬빛 모자람 = 푸른 잿빛, 재사용 대기 중 = 어둡게(남은 부채꼴은 더 어둡게)
	var tint := Color.WHITE
	if dim:
		tint = Color(0.42, 0.45, 0.55)
	elif cd > 0.0:
		tint = Color(0.62, 0.6, 0.58)
	return {"cd": cd, "cd_max": cd_max, "dim": dim, "tint": tint}


func _slot_shapes(r: Rect2, _i: int, st: Dictionary, _pl: Player) -> void:
	var cd := float(st["cd"])
	if cd <= 0.0:
		return
	var inner := r.grow(-ICON_INSET)
	var c := inner.get_center()
	var f := clampf(cd / maxf(float(st["cd_max"]), 0.01), 0.0, 1.0)
	var pts := PackedVector2Array([c])
	var steps := 28
	for s in steps + 1:
		var a := -PI * 0.5 + TAU * f * float(s) / steps
		pts.append((c + Vector2(cos(a), sin(a)) * SLOT).clamp(inner.position, inner.end))
	_over.draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
	var a_end := -PI * 0.5 + TAU * f   # 부채꼴 끝선(호박빛 가는 줄)
	_over.draw_line(c, (c + Vector2(cos(a_end), sin(a_end)) * SLOT).clamp(inner.position, inner.end), Color(1.0, 0.75, 0.4, 0.5), 1.0)


func _slot_glow(r: Rect2, i: int, _st: Dictionary, pl: Player) -> void:
	var inner := r.grow(-ICON_INSET)
	if StringName(str(SLOTS[i][1])) == &"skill_r" and pl.buff_t > 0.0:   # 함성 강화 중: 칸 둘레 은은한 호박빛
		var pulse := 0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
		_over.draw_rect(inner.grow(1.0), Color(1.0, 0.7, 0.3, pulse), false, 2.0)
	# 룬빛 모자람 번쩍(적 공격 붉은색 대신 푸른 잿빛)
	if _fail[i] < 0.35:
		_over.draw_rect(inner.grow(1.0), Color(0.6, 0.68, 0.85, 0.85 * (1.0 - _fail[i] / 0.35)), false, 3.0)
	# 재사용 대기 끝 — 그림이 한 번 밝아짐 + 테두리
	if _ready[i] < 0.35:
		var k := 1.0 - _ready[i] / 0.35
		_over.draw_rect(inner, Color(1.0, 0.85, 0.55, 0.28 * k))
		_over.draw_rect(inner.grow(1.0), Color(1.0, 0.78, 0.42, 0.9 * k), false, 2.0)
	# 누름 번쩍
	if _press[i] < 0.18:
		_over.draw_rect(inner, Color(1.0, 0.85, 0.6, 0.22 * (1.0 - _press[i] / 0.18)))


func _slot_text(r: Rect2, i: int, st: Dictionary, pl: Player) -> void:
	var inner := r.grow(-ICON_INSET)
	var c := inner.get_center()
	var cd := float(st["cd"])
	if cd > 0.0:
		var t := ("%.1f" % cd) if cd < 10.0 else ("%d" % ceili(cd))
		var sf := UiKit.serif()
		var tw := sf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_over.draw_string_outline(sf, c + Vector2(-tw * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0))
		_over.draw_string(sf, c + Vector2(-tw * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.BONE)
	if str(SLOTS[i][1]) == "flask":
		var t2 := "%d" % pl.flask_charges
		var p2 := Vector2(inner.end.x - 11, inner.end.y - 3)
		_over.draw_string_outline(UiKit.SANS, p2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0))
		_over.draw_string(UiKit.SANS, p2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.BONE)
