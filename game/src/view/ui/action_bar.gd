class_name ActionBar
extends Control
## 화면 아래 가운데 행동 막대(g1.3.45 다시 그림 — 디아블로4·POE2·라스트 에포크 화면 구성 비교).
##   - 두 구슬은 쇠 고리·청동 입술·갈퀴 받침 속 유리병(유리 반사·가장자리 그늘은 틀 그림에 구워 둠), 액체는 orb.gdshader.
##   - 가운데 두꺼운 쇠판 홈에 칸 9개: 숨등 | 좌·우클릭 | Q W E R | F | Space. 칸 = 깎은 쇠 틀 + 그린 스킬 그림.
##   - 키 표시는 칸 아래 작은 쇠 단추(쥐 단추는 쥐 모양), 수치는 구슬 안에 작게(참고작의 '자원 수치 표시' 켠 모습).
##   - 강화 줄(판 위 왼쪽 작은 그림 + 남은 초) 자리는 남겨 둠 — g1.3.53에서 전쟁 함성이 빠져 지금 강화를 주는 스킬은 없다.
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
const GLOW_LIFE: Texture2D = preload("res://assets/ui/hud_glow_life.png")
const GLOW_RUNE: Texture2D = preload("res://assets/ui/hud_glow_rune.png")
const LIFE_CORE := Color(1.0, 0.94, 0.8)     ## 생명의 빛 심(잿불 흰빛)
const LIFE_DEEP := Color(0.86, 0.56, 0.24)   ## 아래쪽 호박(붉은 기 없음)
## 공명 계열 빛 색(심, 바탕) — 아트 0-4 계열 색, 성장 v2 3-5. 심연 적색 #d8344c 금지
const FAMILY := {
	"blade": [Color(0.9, 0.95, 1.0), Color(0.46, 0.56, 0.66)],
	"ember": [Color(1.0, 0.8, 0.5), Color(0.9, 0.4, 0.1)],
	"frost": [Color(0.86, 0.96, 1.0), Color(0.32, 0.6, 0.82)],
	"storm": [Color(1.0, 0.98, 0.78), Color(0.78, 0.7, 0.28)],
	"shadow": [Color(0.86, 0.74, 0.96), Color(0.42, 0.3, 0.56)],
}

## 칸: [키 표시, 종류]. Q·W·E·R·F = 임시 스킬(g1.3.41, balance skills). LMB·RMB = 쥐 단추 그림.
const SLOTS := [
	["1", "flask"], ["LMB", "slash"], ["RMB", "move"],
	["Q", "skill_q"], ["W", "skill_w"], ["E", "skill_e"], ["R", "skill_r"],
	["F", "ult"], ["Space", "dash"],
]
const GROUP_START := [1, 3, 7, 8]   ## 이 칸 앞에서 무리 사이 틈
## 경험치 줄: 막대 윗입술(build_ui_art lip y 82.5~93.5) 안의 홈. 왼쪽 끝 = 레벨 표식(라스트 에포크·디아블로4식 막대 위 경험치)
const XP_RECT := Rect2(196, 86, 608, 5)
const LEVEL_AT := Vector2(176, 88.5)
const EMBER := Color(1.0, 0.66, 0.28)
## 자동 스킬 칸(g1.3.54): 판 위 오른쪽(F·Space 칸 위)에 작은 그림 4개 — 디아블로4·POE2의 '켜져 있는 것' 줄 자리.
## 늘 도는 것이라 누를 키가 없다. 룬 칼날 = 켜짐/꺼짐 시계, 검기 파동 = 다음까지 시계, 잔영·파열 = 터질 때 번쩍.
const AUTO_KEYS := ["afterimage", "blades", "wave", "burst"]   ## 파수꾼 자동 칸(다른 직업은 auto_keys())
## 직업 그림 이름 앞머리(g1.3.114): 스킬 칸 그림 = 앞머리 + 스킬 fx 이름, 자동 칸 = 앞머리 + auto_ + 칸 이름.
const CLASS_ICON := {"hunter": {"pre": "h_", "slash": "h_shot", "dash": "dash"},
	"mage": {"pre": "m_", "slash": "m_bolt", "dash": "m_blink"}}
const AUTO_PX := 30.0
const AUTO_GAP := 6.0
const AUTO_GOLD := Color(1.0, 0.8, 0.42)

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
var _glows: Array[TextureRect] = []
var _rune_col := Color(1.0, 0.8, 0.5)
var _rune_shown := 0.0
var _press: Array[float] = []   ## 칸을 누른 뒤 지난 시간(누름 번쩍)
var _fail: Array[float] = []    ## 룬빛이 모자라 못 쓴 뒤 지난 시간(칸 어둡게 번쩍)
var _ready: Array[float] = []   ## 재사용 대기가 막 끝난 뒤 지난 시간(테두리 한 번 빛남)
var _was_cd: Array[bool] = []
var _fail_n := 0
var _slot_rects: Array[Rect2] = []
var _hover := -1             ## 마우스가 올라간 칸(-1 = 없음) → 툴팁
var _hover_t := 0.0          ## 같은 칸에 올라가 있은 시간(툴팁이 0.1초에 걸쳐 나타남)
var _block: Control          ## 칸 줄 위를 누르면 게임으로 넘기지 않는다(막대를 눌러 엉뚱한 곳으로 걷지 않게)
var _light_shown := 1.0      ## 숨등에 찬 빛(부드럽게 따라감)
var _light_flash := 0.0
var _light_was := -1.0
var _xp_shown := 0.0         ## 경험치 줄(부드럽게 따라감)
var _xp_flash := 0.0         ## 레벨이 오른 순간 번쩍
var _last_level := 1
var _xp_hover := false
var _auto_rects: Array[Rect2] = []
var _auto_flash: Array[float] = [9.0, 9.0, 9.0, 9.0]   ## 자동 칸이 터진 뒤 지난 시간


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
	# g1.3.130 두 그릇(7단계 UI·UX 기준서 3-1): 생명의 빛 = 따뜻한 흰빛(붉은 피 액체 X), 룬빛 = 공명 계열 색 + R02
	_hp_mat.set_shader_parameter(&"mode", 0)
	_hp_mat.set_shader_parameter(&"core", LIFE_CORE)
	_hp_mat.set_shader_parameter(&"deep", LIFE_DEEP)
	_hp_orb = _orb(ORB_HP, _hp_mat)
	_rune_mat = ShaderMaterial.new()
	_rune_mat.shader = ORB_SHADER
	_rune_mat.set_shader_parameter(&"mode", 1)
	_rune_mat.set_shader_parameter(&"time_k", 0.7)
	_rune_orb = _orb(ORB_RUNE, _rune_mat)
	set_rune_family(_family_of(w))
	_frame = TextureRect.new()
	_frame.texture = UiKit.FRAME
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_frame.position = Vector2.ZERO
	_frame.size = Vector2(W, H)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	# 틀 위 룬 홈 도관 빛(g1.3.130): 왼쪽 = 생명의 빛, 오른쪽 = 룬빛. 색·밝기는 tick에서
	for tex: Texture2D in [GLOW_LIFE, GLOW_RUNE]:
		var g := TextureRect.new()
		g.texture = tex
		g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g.stretch_mode = TextureRect.STRETCH_SCALE
		g.size = Vector2(W, H)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var am := CanvasItemMaterial.new()
		am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		g.material = am
		add_child(g)
		_glows.append(g)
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
	# 자동 스킬 칸: 마지막 칸 오른쪽 끝에 맞춰 판 위로
	var ax := _slot_rects[n - 1].end.x - AUTO_KEYS.size() * AUTO_PX - (AUTO_KEYS.size() - 1) * AUTO_GAP
	for k in AUTO_KEYS.size():
		_auto_rects.append(Rect2(ax + float(k) * (AUTO_PX + AUTO_GAP), SLOT_Y - 56.0, AUTO_PX, AUTO_PX))
	# 칸 줄(키 단추까지)을 덮는 누르기 막이 — 디아블로4·로스트아크처럼 막대를 누르면 아무 일도 없다
	var strip := _slot_rects[0].merge(_slot_rects[_slot_rects.size() - 1]).grow_individual(6.0, 4.0, 6.0, 14.0)
	_block = Control.new()
	_block.position = strip.position
	_block.size = strip.size
	_block.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_block)


## 룬빛 그릇 색 = 공명 계열(성장 v2 3-5). 계열: blade·ember·frost·storm·shadow. 공명이 아직 없으면 직업 그릇 기본 계열.
func set_rune_family(fam: String) -> void:
	var pair: Array = FAMILY.get(fam, FAMILY["ember"])
	_rune_col = pair[0]
	_rune_mat.set_shader_parameter(&"core", pair[0])
	_rune_mat.set_shader_parameter(&"deep", pair[1])


## 지금 내 빛 계열: 플레이어에 resonance(공명) 값이 있으면 그것, 없으면 잿불(G1 대검 그릇 기본).
static func _family_of(w: World) -> String:
	if w != null and w.player != null and "resonance" in w.player:
		var r := str(w.player.get("resonance"))
		if FAMILY.has(r):
			return r
	return "ember"


func _orb(center: Vector2, mat: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.material = mat
	var rr := ORB_R + 1.0   # 틀 구멍 가장자리 아래까지(틈 없이)
	r.position = center - Vector2(rr, rr)
	r.size = Vector2(rr, rr) * 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


## 지금 직업의 자동 칸 이름(4칸, balance auto 순서 — 파수꾼은 AUTO_KEYS).
func auto_keys() -> Array:
	var a := world.data.section("auto")
	var out: Array = []
	for k: String in a.keys():
		if a[k] is Dictionary and (a[k] as Dictionary).has("type"):
			out.append(k)
	return out if not out.is_empty() else AUTO_KEYS


## 칸 종류 → 그림 묶음 이름(직업마다 다른 그림, 없으면 원래 이름).
func icon_key(kind: String) -> String:
	var own := def_icon(world.player.skills.get(StringName(kind), {}))
	if own != "":
		return own
	var ci: Dictionary = CLASS_ICON.get(world.player.class_id, {})
	if ci.is_empty():
		return kind
	var key := kind
	if ci.has(kind):
		key = str(ci[kind])
	elif kind.begins_with("auto_"):
		key = str(ci["pre"]) + kind
	else:
		var def: Dictionary = world.player.skills.get(StringName(kind), {})
		if def.has("fx"):
			key = str(ci["pre"]) + str(def["fx"])
	return key if UiKit.ICON_ORDER.has(key) else kind


## 기술 하나의 그림 이름(g1.3.179 기술 목록): 정의의 icon → 룬 글자는 글자 그림(r_글자, 세 직업 공용)
## → 낱말은 낱말 그림(w_낱말). 없으면 "".
## 칸 그림 색(UiKit.skill_tint): 평타·이동·회피 = 흰 쇠, 기술 칸 = 끼운 기술의 성질 색.
func _slot_tint(kind: String) -> Color:
	if kind in ["slash", "move", "dash"]:
		return UiKit.TINT_STEEL
	var def: Dictionary = world.player.skills.get(StringName(kind), {})
	return UiKit.skill_tint(def, "ult" if kind == "ult" else "")


static func def_icon(def: Dictionary) -> String:
	var ic := str(def.get("icon", ""))
	if ic != "" and UiKit.ICON_ORDER.has(ic):
		return ic
	match str(def.get("kind", "")):
		"letter":
			ic = "r_" + str(def.get("letter", def.get("id", "")))
		"word":
			ic = "w_" + str(def.get("id", ""))
	return ic if UiKit.ICON_ORDER.has(ic) else ""


## 누른 칸 번쩍(화면 입력 쪽에서 알려 준다).
## 자동 스킬 칸 자리(시험 캡처가 마우스를 올릴 때).
func auto_rect(key: String) -> Rect2:
	var i := auto_keys().find(key)
	return _auto_rects[i] if i >= 0 else Rect2()


## 자동 스킬이 터졌다(Hud가 사건을 받아 부른다) → 그 칸을 잠깐 밝힌다.
func auto_pulse(key: String) -> void:
	var i := auto_keys().find(key)
	if i >= 0:
		_auto_flash[i] = 0.0


## 피하라는 신호(QA 12-21 「가까운 장판을 그냥 맞음」): 적 예고 장판이 내 자리를 덮으면 Space 칸이 잠깐 맥박치며 「회피」를 띄운다.
var _nudge_t := 9.0


func nudge_dodge() -> void:
	_nudge_t = 0.0


## 피하라는 맥박(대기 중이 아닐 때만): 0.9초 동안 세 번 크게 깜빡 + 칸 위에 「회피!」(자동 룬 그림보다 위에 그림).
func _draw_nudge(pl: Player) -> void:
	if _nudge_t >= 0.9 or pl.dash_cd_t > 0.0:
		return
	var r := slot_rect("dash")
	var inner := r.grow(-ICON_INSET)
	var a := (0.55 + 0.45 * cos(_nudge_t * TAU * 3.3)) * (1.0 - _nudge_t / 0.9)
	_over.draw_rect(inner.grow(3.0 + 4.0 * (1.0 - a)), Color(1.0, 0.82, 0.45, a), false, 3.0)
	var t := "회피!"
	var sf := UiKit.serif()
	var tw := sf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_HEAD).x
	var tp := Vector2(inner.get_center().x - tw * 0.5, inner.get_center().y + 7.0)
	_over.draw_string_outline(sf, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, a))
	UiProbe.ds(_over, sf, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_HEAD, Color(1.0, 0.86, 0.55, a))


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
	var lk := clampf(pl.light / maxf(pl.light_cap, 1.0), 0.0, 1.0)
	if _light_was >= 0.0 and lk > _light_was + 0.01:   # 저절로 차는 것(아주 조금씩)은 번쩍이지 않음
		_light_flash = 1.0
	_light_was = lk
	_light_shown = move_toward(_light_shown, lk, delta * 0.9)
	_light_flash = maxf(_light_flash - delta * 2.5, 0.0)
	_hp_shown = move_toward(_hp_shown, k, delta * 3.0)
	_hp_lag = k if k > _hp_lag else move_toward(_hp_lag, k, delta * 0.45)
	_hp_flash = maxf(_hp_flash - delta * 3.0, 0.0)
	_hp_mat.set_shader_parameter(&"fill", _hp_shown)
	_hp_mat.set_shader_parameter(&"flash", _hp_flash)
	_rune_shown = move_toward(_rune_shown, clampf(pl.rune / maxf(pl.rune_max, 1.0), 0.0, 1.0), delta * 1.5)
	_rune_mat.set_shader_parameter(&"fill", _rune_shown)
	# 낮을 때(30% 아래) 빛이 가늘어지며 깜빡임 — 붉은 비네트 대신(아트 2장)
	_hp_mat.set_shader_parameter(&"low", clampf((0.3 - k) / 0.3, 0.0, 1.0))
	# 도관 빛: 찬 양만큼 밝게(비면 거의 꺼진 홈), 맞으면 잠깐 번쩍
	if _glows.size() == 2:
		_glows[0].modulate = Color(LIFE_CORE, 0.25 + 0.75 * _hp_shown + 0.5 * _hp_flash)
		_glows[1].modulate = Color(_rune_col, 0.2 + 0.8 * _rune_shown)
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
	_nudge_t += delta
	var xk := clampf(pl.xp / maxf(pl.xp_next(), 1.0), 0.0, 1.0)
	if pl.level != _last_level:
		_last_level = pl.level
		_xp_flash = 1.0
		_xp_shown = 0.0
	_xp_shown = move_toward(_xp_shown, xk, delta * 0.8)
	_xp_flash = maxf(_xp_flash - delta * 1.2, 0.0)
	var m := get_local_mouse_position()
	_xp_hover = XP_RECT.grow_individual(30.0, 8.0, 4.0, 6.0).has_point(m)
	var h := -1
	for i in _slot_rects.size():
		if _slot_rects[i].grow(2.0).has_point(m):
			h = i
	for ai in _auto_rects.size():
		_auto_flash[ai] += delta
		if _auto_rects[ai].grow(2.0).has_point(m) and _auto_shown(ai):
			h = SLOTS.size() + ai   # 자동 칸은 칸 번호 뒤에 이어 붙인다(툴팁 한 곳에서 처리)
	if h != _hover:
		_hover = h
		_hover_t = 0.0
	else:
		_hover_t += delta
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
	var bglow := _light_flash
	if pl.hp < pl.hp_max * 0.35 and pl.light >= pl.light_sip * 0.5 and pl.hp > 0.0:   # 부을 때가 됨: 숨등이 숨 쉬듯 밝아짐
		bglow = maxf(bglow, 0.35 + 0.3 * sin(Time.get_ticks_msec() * 0.007))
	UiKit.draw_breath(_over, _slot_rects[0].grow(-ICON_INSET), _light_shown, st[0]["tint"] as Color, bglow)
	for i in range(1, SLOTS.size()):   # 1) 스킬 그림(한 장 묶음). 0번 = 숨등(찬 만큼 차오르는 그림)
		var tc := _slot_tint(str(SLOTS[i][1])) * (st[i]["tint"] as Color)
		UiKit.draw_skill_icon(_over, _slot_rects[i].grow(-ICON_INSET), icon_key(str(SLOTS[i][1])), tc)
	for i in SLOTS.size():   # 2) 재사용 대기 부채꼴·번쩍(도형)
		_slot_shapes(_slot_rects[i], i, st[i], pl)
	for i in SLOTS.size():   # 3) 쇠 틀
		_over.draw_texture_rect(UiKit.SLOT, _slot_rects[i], false)
	for i in SLOTS.size():   # 4) 틀 위 번쩍·키 단추 바탕
		_slot_glow(_slot_rects[i], i, st[i], pl)
		UiKit.draw_keycap(_over, _key_at(i), str(SLOTS[i][0]), 11, not bool(st[i]["dim"]), 1)
	_orb_lag(ORB_HP, pl.hp, pl.hp_max, _hp_lag)
	for i in SLOTS.size():   # 5) 글자(키·남은 초)
		UiKit.draw_keycap(_over, _key_at(i), str(SLOTS[i][0]), 11, not bool(st[i]["dim"]), 2)
		_slot_text(_slot_rects[i], i, st[i], pl)
	_orb_text(ORB_HP, pl.hp, pl.hp_max)
	_orb_text(ORB_RUNE, pl.rune, pl.rune_max)
	_draw_embers(pl)
	_draw_buffs(pl)
	_draw_auto()
	_draw_xp(pl)
	_draw_nudge(pl)
	if _hover >= 0:
		_draw_tip(_hover, pl)


## 이 자동 룬을 찾았나(못 찾은 칸은 그리지도 설명하지도 않는다).
func _auto_shown(k: int) -> bool:
	var keys := auto_keys()
	var pl := world.player
	return k < keys.size() and (pl.growth.vessel_has(str(keys[k])) or pl.growth.runes.has(Growth.rune_id(pl.class_id, str(keys[k]))))


## 자동 스킬 칸 4개: 그림 + 상태(켜짐 시계·다음까지 시계·터짐 번쩍) + 얇은 금빛 테.
func _draw_auto() -> void:
	if not world.auto_on:
		return
	var a := world.data.section("auto")
	var keys := auto_keys()
	for k in mini(keys.size(), _auto_rects.size()):
		var r := _auto_rects[k]
		var key := str(keys[k])
		var dim := 1.0
		var clock := -1.0   # 0~1: 위에서부터 어두운 막이 걷히는 정도(-1 = 시계 없음)
		# 성장: 그릇에 담긴 룬만 돈다. 가졌지만 안 담은 룬 = 흐리게, 아직 못 찾은 룬 = 안 그림
		if not world.player.growth.vessel_has(key):
			if not _auto_shown(k):
				continue   # 아직 못 찾은 룬 자리는 안 그린다(g1.3.494): 레벨 1에 뜻 모를 검은 네모 넷이 떠 있었다
			_over.draw_rect(r.grow(2.0), Color(0.02, 0.02, 0.02, 0.92))
			UiKit.draw_skill_icon(_over, r, icon_key("auto_" + key), UiKit.TINT_AUTO, 0.3)
			_over.draw_rect(r.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
			continue
		match key:
			"blades":
				var bs := world.blades_state()
				if bool(bs["active"]):
					clock = float(bs["left"]) / maxf(float(bs["len"]), 0.01)
				else:
					dim = 0.45
					clock = 1.0 - float(bs["left"]) / maxf(float(bs["len"]), 0.01)
			"wave":
				var per := maxf(float(a["wave"]["period"]), 0.01)
				clock = 1.0 - clampf(world.wave_t / per, 0.0, 1.0)
		_over.draw_rect(r.grow(2.0), Color(0.02, 0.02, 0.02, 0.92))
		UiKit.draw_skill_icon(_over, r, icon_key("auto_" + key), UiKit.TINT_AUTO, dim)
		if clock >= 0.0 and clock < 0.999:
			# 시계: 아직 안 찬 만큼 어둡게(위 → 아래로 걷힘)
			_over.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * (1.0 - clock))), Color(0, 0, 0, 0.5))
		var fl := clampf(1.0 - _auto_flash[k] / 0.45, 0.0, 1.0)
		if key == "blades" and bool(world.blades_state()["active"]):
			fl = maxf(fl, 0.35)
		var edge := UiKit.KEY_EDGE.lerp(AUTO_GOLD, fl)
		_over.draw_rect(r.grow(2.0), edge, false, 1.0 + fl)
		if fl > 0.0:
			_over.draw_rect(r.grow(4.0), Color(AUTO_GOLD, 0.35 * fl), false, 2.0)


func _key_at(i: int) -> Vector2:
	var r := _slot_rects[i]
	return Vector2(r.get_center().x, r.end.y + 1.0)


## 줄어든 체력 자국: 액체 높이 지금~조금 전 사이 구간을 구슬 오른쪽 안 가장자리에 밝은 띠로.
func _orb_lag(c: Vector2, v: float, vmax: float, lag: float) -> void:
	var now := clampf(v / maxf(vmax, 1.0), 0.0, 1.0)
	if lag > now + 0.005:
		var a0 := asin(clampf(1.0 - now * 2.0, -1.0, 1.0))
		var a1 := asin(clampf(1.0 - lag * 2.0, -1.0, 1.0))
		_over.draw_arc(c, ORB_R - 3.0, minf(a0, a1), maxf(a0, a1), 16, Color(0.62, 0.6, 0.56, 0.55), 3.0)   # 잃은 양 = 잿빛 재(g1.3.130)


## 불씨(g1.3.115 파수꾼): 생명 구슬 위 테를 따라 마름모 ember_max개 — 찬 것은 잿불빛으로 깜박이고, 빈 것은 식은 쇳빛.
func _draw_embers(pl: Player) -> void:
	if pl.ember_max <= 0:
		return
	var n := pl.ember_max
	var t := Time.get_ticks_msec() / 1000.0
	for i in n:
		var a := deg_to_rad(lerpf(-140.0, -40.0, float(i) / maxf(float(n - 1), 1.0)))
		var c := ORB_HP + Vector2(cos(a), sin(a)) * (ORB_R + 11.0)
		var sz := 6.0
		var pts := PackedVector2Array([c + Vector2(0, -sz), c + Vector2(sz * 0.7, 0), c + Vector2(0, sz), c + Vector2(-sz * 0.7, 0)])
		_over.draw_colored_polygon(pts, Color(0.03, 0.02, 0.02, 0.9))
		if i < pl.embers:
			var fl := 0.8 + 0.2 * sin(t * 7.0 + float(i) * 1.7)
			_over.draw_circle(c, sz * 1.6, Color(1.0, 0.45, 0.12, 0.18 * fl))
			var inner := PackedVector2Array([c + Vector2(0, -sz + 1.5), c + Vector2(sz * 0.7 - 1.2, 0), c + Vector2(0, sz - 1.5), c + Vector2(-sz * 0.7 + 1.2, 0)])
			_over.draw_colored_polygon(inner, Color(1.0, 0.55 * fl + 0.1, 0.18, 1.0))
		_over.draw_polyline(pts + PackedVector2Array([pts[0]]), UiKit.KEY_EDGE, 1.0)


## 그릇 안 수치(작게, 가운데 아래 — 룬빛 그릇 가운데 R02를 가리지 않게). 설정 「그릇 숫자」: 숫자 · 백분율 · 끔.
func _orb_text(c: Vector2, v: float, vmax: float) -> void:
	var mode := Settings.orb_numbers
	if mode == 2:
		return
	var f := UiKit.body_b()
	var s := ("%d / %d" % [roundi(v), roundi(vmax)]) if mode == 0 else ("%d%%" % roundi(100.0 * v / maxf(vmax, 1.0)))
	var fs := 14
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := c + Vector2(-tw * 0.5, ORB_R * 0.62)
	_over.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.85))
	UiProbe.ds(_over, f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.92, 0.82, 0.92))


## 강화 줄: 판 위 왼쪽(숨등 칸 위)부터 작은 그림 + 남은 초. (g1.3.53 전쟁 함성 뺌 — 강화 스킬이 다시 생기면 그림을 그 스킬로)
func _draw_buffs(pl: Player) -> void:
	if pl.buff_t <= 0.0:
		return
	var def: Dictionary = pl.skills.get(&"skill_r", {})
	var total := maxf(float(def.get("buff", 1.0)), 0.01)
	var r := Rect2(_slot_rects[0].position + Vector2(1, -58), Vector2(32, 32))
	_over.draw_rect(r.grow(2.0), Color(0.02, 0.02, 0.02, 0.9))
	UiKit.draw_skill_icon(_over, r, icon_key("skill_r"), _slot_tint("skill_r"))
	# 남은 시간: 위에서부터 어두워지는 막(참고작 버프 시계)
	var gone := 1.0 - clampf(pl.buff_t / total, 0.0, 1.0)
	_over.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * gone)), Color(0, 0, 0, 0.55))
	_over.draw_rect(r.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
	var t := "%d" % ceili(pl.buff_t)
	var f := UiKit.body_b()
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x
	var tp := Vector2(r.end.x - tw - 2, r.end.y - 3)
	_over.draw_string_outline(f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0))
	UiProbe.ds(_over, f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, UiKit.BONE)


## 칸 하나의 지금 상태: 재사용 대기(남은·전체 초), 못 씀(룬빛 모자람·숨등 바닥), 그림 색.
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
	var locked := ""      # 성장: 닫힌 칸이면 그 까닭(「Lv 5」), 열렸지만 안 배웠으면 "learn"
	if not def.is_empty():
		cd = float(pl.skill_cd[sk])
		cd_max = float(def.get("cd", 1.0))
		dim = cd <= 0.0 and pl.rune < float(def.get("cost", 0.0))
		if not pl.skill_usable(sk):
			var why := pl.growth.blocked_reason(sk, def)
			locked = ("Lv %d" % pl.growth.unlock_level(sk)) if why.begins_with("레벨") else ("learn" if why == "" else "rune")
			cd = 0.0
			dim = true
	# 그림 색: 룬빛 모자람 = 푸른 잿빛, 재사용 대기 중 = 어둡게(남은 부채꼴은 더 어둡게)
	var tint := Color.WHITE
	if locked != "":
		tint = Color(0.16, 0.15, 0.14) if locked != "learn" else Color(0.38, 0.36, 0.33)
	elif dim:
		tint = Color(0.42, 0.45, 0.55)
	elif cd > 0.0:
		tint = Color(0.62, 0.6, 0.58)
	return {"cd": cd, "cd_max": cd_max, "dim": dim, "tint": tint, "locked": locked}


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
	# 숨등 칸(0)의 「빛이 막 담김」·「부을 때가 됨」은 숨등 그림 모양 그대로 밝힌다(UiKit.draw_breath glow — g1.3.276, 네모 테 뺌)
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
		var tw := sf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x
		_over.draw_string_outline(sf, c + Vector2(-tw * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0))
		UiProbe.ds(_over, sf, c + Vector2(-tw * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, UiKit.BONE)
	var lk := str(st.get("locked", ""))
	if lk != "":
		# 닫힌 칸 = 열리는 레벨, 글자가 없는 칸 = 룬 표, 열렸지만 안 배운 칸 = 단련 점이 있으면 금빛 「+」(K 스킬 창에서 배움)
		var sf2 := UiKit.serif()
		var t3 := lk
		var col := UiKit.BONE_DIM
		var size := 14
		if lk == "learn":
			t3 = "+" if pl.growth.train_pts() > 0 else ""
			col = UiKit.GOLD
			size = 26
		elif lk == "rune":
			t3 = "ᚱ"
		var w3 := sf2.get_string_size(t3, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var p3 := c + Vector2(-w3 * 0.5, size * 0.36)
		_over.draw_string_outline(sf2, p3, t3, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0))
		UiProbe.ds(_over, sf2, p3, t3, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## 경험치 홈 + 레벨 표식(작은 쇠 원 + 명조 숫자). 올려 두면 숫자 툴팁.
func _draw_xp(pl: Player) -> void:
	UiKit.draw_xp_bar(_over, XP_RECT, _xp_shown, _xp_flash)
	_over.draw_circle(LEVEL_AT, 13.0, Color(0.02, 0.018, 0.015))
	_over.draw_arc(LEVEL_AT, 13.0, 0.0, TAU, 28, Color(0.6, 0.46, 0.26), 2.0, true)
	if _xp_flash > 0.0:
		_over.draw_arc(LEVEL_AT, 15.0 + (1.0 - _xp_flash) * 10.0, 0.0, TAU, 28, Color(1.0, 0.8, 0.45, _xp_flash), 2.0, true)
	var t := "%d" % pl.level
	var sf := UiKit.serif()
	var tw := sf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x
	UiProbe.ds(_over, sf, LEVEL_AT + Vector2(-tw * 0.5, 5.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, UiKit.GOLD.lerp(Color.WHITE, _xp_flash))
	if _xp_hover:
		var s := "레벨 %d · 경험치 %d / %d (%d%%)" % [pl.level, roundi(pl.xp), roundi(pl.xp_next()), floori(pl.xp / maxf(pl.xp_next(), 1.0) * 100.0)]
		var f := UiKit.body_b()
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x + 24.0
		var r := Rect2(XP_RECT.get_center().x - w * 0.5, XP_RECT.position.y - 40.0, w, 28.0)
		_over.draw_rect(r, Color(0.02, 0.018, 0.015, 0.94))
		_over.draw_rect(r, Color(0.48, 0.38, 0.24), false, 1.0)
		UiProbe.ds(_over, f, r.position + Vector2(12, 19), s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, UiKit.BONE)


## 툴팁(디아블로4·POE2 스킬 칸 툴팁): 이름(명조) + 키 · 태그 줄(자원·재사용 대기·범위) · 장식 줄 · 설명 · 수치.
## 칸 바로 위, 막대 윗입술보다 위에 띄운다. 화면 밖으로 나가면 안쪽으로 민다.
func _draw_tip(i: int, pl: Player) -> void:
	var auto := i >= SLOTS.size()
	var info := tip_info(("auto_" + str(auto_keys()[i - SLOTS.size()])) if auto else str(SLOTS[i][1]), pl)
	if info.is_empty():
		return
	var r := _auto_rects[i - SLOTS.size()] if auto else _slot_rects[i]
	var gx := get_global_rect().position.x
	var bottom := (r.position.y - 14.0) if auto else 30.0
	draw_info_panel(_over, info, "" if auto else str(SLOTS[i][0]), r.get_center().x, bottom,
		-gx + 8.0, get_viewport_rect().size.x - gx - 8.0, clampf(_hover_t / 0.1, 0.0, 1.0))


## 스킬 설명 창 하나(이름·키·태그·설명·수치) — 막대 툴팁·직업 고르기·스킬 창이 함께 쓴다(QA 12-21 #14 「직업별 스킬 설명 볼 곳」).
## cx = 창 가운데 x, bottom = 창 아래 y, [x_min, x_max] = 넘지 않을 가로 범위, a = 나타남(0~1).
static func draw_info_panel(ci: CanvasItem, info: Dictionary, key: String, cx: float, bottom: float, x_min: float, x_max: float, a: float) -> Rect2:
	var pad := 24.0
	var stats: PackedStringArray = info["stats"]
	var w := 360.0
	for line in stats:   # 수치 줄은 줄바꿈하지 않는다 → 가장 긴 줄에 맞춰 창을 넓힘
		w = maxf(w, UiKit.body_b().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x + pad * 2.0 + 4.0)
	# 태그 줄도 잘리지 않게(태그가 많아 길어질 때)
	w = maxf(w, UiKit.body_b().get_string_size(str(info["tags"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x + pad * 2.0 + 4.0)
	w = minf(w, x_max - x_min)
	var tw := w - pad * 2.0
	var f_body := UiKit.body()
	var lines := UiKit.wrap_words(str(info["desc"]), f_body, UiKit.T_BODY, tw)   # 한국어는 어절 단위로 줄바꿈(글자 중간에서 끊지 않게)
	var body_h := lines.size() * 22.0
	var h := pad + 26.0 + 22.0 + 16.0 + body_h + 8.0 + stats.size() * 21.0 + pad - 6.0
	var x := clampf(cx - w * 0.5, x_min, maxf(x_max - w, x_min))
	var rect := Rect2(x, bottom - h, w, h)
	rect.position.y -= 8.0 * (1.0 - a)
	ci.draw_rect(rect.grow(-6.0), Color(0.02, 0.018, 0.016, 0.93 * a))
	UiKit.draw_panel(ci, rect)
	var y := rect.position.y + pad + 20.0
	var sf := UiKit.serif()
	var col_a := func(c: Color) -> Color:
		return Color(c, c.a * a)
	ci.draw_string_outline(sf, Vector2(rect.position.x + pad, y), str(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.8 * a))
	UiProbe.ds(ci, sf, Vector2(rect.position.x + pad, y), str(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_HEAD, col_a.call(UiKit.GOLD))
	if key != "":
		UiKit.draw_keycap(ci, Vector2(rect.end.x - pad - 14.0, y - 8.0), key, 12, true)
	y += 24.0
	UiProbe.ds(ci, UiKit.body_b(), Vector2(rect.position.x + pad, y), str(info["tags"]), HORIZONTAL_ALIGNMENT_LEFT, tw, UiKit.T_BODY, col_a.call(UiKit.BONE_DIM))
	y += 10.0
	ci.draw_texture_rect(UiKit.RULE, Rect2(rect.position.x + pad, y, tw, 11.0), false, Color(1, 1, 1, 0.8 * a))
	y += 30.0
	for ln in lines:
		UiProbe.ds(ci, f_body, Vector2(rect.position.x + pad, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, col_a.call(UiKit.BONE))
		y += 22.0
	y += 6.0
	for line in stats:
		# "이름: 값" → 값만 호박빛(참고작: 수치 강조)
		var cut := line.find(":")
		var head := line.substr(0, cut + 1) if cut >= 0 else ""
		var val := line.substr(cut + 1) if cut >= 0 else line
		var hw := UiKit.body().get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x
		UiProbe.ds(ci, UiKit.body(), Vector2(rect.position.x + pad, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, col_a.call(UiKit.BONE_DIM))
		UiProbe.ds(ci, UiKit.body_b(), Vector2(rect.position.x + pad + hw, y), val, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY, col_a.call(UiKit.AMBER))
		y += 21.0
	return rect


## 회피(Space) 이름 — 직업마다 몸놀림이 다르다(QA 12-21 「회피 추가」: 대시가 회피라는 게 안 읽혔다 → 이름에 '회피'를 붙임).
static func dodge_name(cid: String) -> String:
	match cid:
		"hunter":
			return "회피 · 바람 미끄럼"
		"mage":
			return "회피 · 점멸"
	return "회피 · 잿빛 돌진"


## 숨등을 부었을 때 직업마다 다른 덤.
func _boon_text(b: Dictionary) -> String:
	if b.has("guard"):
		return "부은 뒤 %d초 동안 받는 피해 %d%% 줄어듦" % [roundi(float(b["time"])), roundi(float(b["guard"]) * 100.0)]
	if b.has("speed"):
		return "사용 후 %d초간 이동 속도 +%d%%" % [roundi(float(b["time"])), roundi(float(b["speed"]) * 100.0)]
	return "사용 시 룬빛 +%d" % roundi(float(b.get("rune", 0.0)))


## 칸 종류 → 툴팁 내용 {name, tags, desc, stats}. 숫자는 balance.json에서 읽는다(밸런스를 바꾸면 툴팁도 따라감).
func tip_info(kind: String, pl: Player) -> Dictionary:
	var data := world.data
	match kind:
		"flask":
			var fl := data.section("flask")
			return {"name": "숨등", "tags": "담긴 빛 %d / %d" % [floori(pl.light), roundi(pl.light_cap)],
				"desc": "품고 있던 생명의 빛을 몸에 붓는다. 쓰러진 적의 빛이 담기고, 꺼진 등불을 켤 때마다 더 많이 품는다.",
				"stats": PackedStringArray(["빛 %d을 부어 생명의 빛 %d%% 회복. 모자라면 남은 만큼" % [roundi(pl.light_sip), roundi(float(fl["heal"]) * 100.0)],
					_boon_text(pl.boon)])}
		"slash":
			return combo_tip(data.section("combo"), pl.class_id)
		"move":
			return {"name": "이동", "tags": "누른 곳으로 걷기 · 누르고 있으면 커서를 따라감",
				"desc": "공격·스킬의 마무리 동작을 끊고 바로 움직인다.", "stats": PackedStringArray()}
		"dash":
			var da := data.section("dash")
			var ddesc := "커서 쪽으로 몸을 던져 피한다. 공격 중이든 스킬 중이든 언제나 끊고 나간다."
			match pl.class_id:
				"hunter":
					ddesc = "몸을 낮춰 커서 쪽으로 미끄러지며 피한다. 쏘던 화살·스킬도 언제나 끊고 나간다."
				"mage":
					ddesc = "커서 쪽으로 순간이동해 피한다. 막힌 곳이면 가장 가까운 설 수 있는 곳에 나타난다. 스킬 중에도 언제나 끊는다."
			return {"name": dodge_name(pl.class_id), "tags": "회피 · 무적 · 재사용 대기 %s초" % _num(float(da["cd"])), "desc": ddesc,
				"stats": PackedStringArray(["거리: %sm" % _num(float(da["dist"])), "무적: %s초" % _num(float(da["iframe"]))])}
	if kind.begins_with("auto_"):
		return auto_tip_info(kind.substr(5))
	var def: Dictionary = pl.skills.get(StringName(kind), {})
	var out := skill_tip(def, kind)
	if def.is_empty():
		return out
	# 성장 v2: 아직 못 쓰면 배우는 길, 배웠으면 랭크(막대 칸·스킬 창 풍선 공통)
	var stats: PackedStringArray = out["stats"]
	var sk := StringName(kind)
	var g := pl.growth
	if not pl.skill_usable(sk):
		var why := g.blocked_reason(sk, def)
		stats.insert(0, "배우기: " + (why if why != "" else ("K 스킬 창에서 단련 점 1" if g.train_pts() > 0 else "단련 점이 없음(레벨이 오르면 1점)")))
	elif not g.open_all:
		stats.insert(0, "랭크: %d / %d · 피해 +%d%%" % [g.rank(sk), g.rank_max(), roundi((g.rank_k(sk) - 1.0) * 100.0)])
	out["stats"] = stats
	return out


## 평타 묶음(balance combo) → 툴팁 내용. 직업 고르기에서도 쓴다.
static func combo_tip(co: Dictionary, cid: String) -> Dictionary:
	var hits: Array = co["hits"]
	var muls := PackedStringArray()
	for hd: Dictionary in hits:
		muls.append("%d%%" % roundi(float(hd["mul"]) * 100.0))
	var ranged := (hits[0] as Dictionary).has("proj")
	var cname := "연속 베기"
	var cdesc := "누르고 있으면 사선 → 역사선 → 내려찍기로 이어 벤다. 적을 누르면 다가가서 벤다."
	match cid:
		"hunter":
			cname = "화살 쏘기"
			cdesc = "누르고 있으면 화살 → 화살 → 꿰는 화살로 이어 쏜다. 세 번째 화살은 적 셋을 꿰고 사냥감 표식을 남긴다."
		"mage":
			cname = "룬 탄"
			cdesc = "누르고 있으면 룬 탄 둘 → 큰 룬 탄을 쏜다. 맞은 자리에서 작게 터지고, 새긴 문자에 닿으면 문자를 읽어 터뜨린다."
	var st := PackedStringArray(["피해: 무기 피해의 " + " / ".join(muls)])
	if ranged:
		var pj: Dictionary = (hits[0] as Dictionary)["proj"]
		st.append("사거리: %sm" % _num(float(pj.get("range", 0.0))))
	st.append("룬빛: 맞히면 +%d · 적 하나 더마다 +%d · 최대 %d" % [int(co["rune_gain"]), int(co["rune_extra"]), int(co["rune_max"])])
	return {"name": cname, "tags": "기본 공격 · 재사용 대기시간 없음 · 적중 시 룬빛 충전", "desc": cdesc, "stats": st}


## 스킬 정의(balance skills.*) → 툴팁 내용. 주인공 없이도 쓴다(직업 고르기에서 다른 직업 스킬 설명).
static func skill_tip(def: Dictionary, kind: String) -> Dictionary:
	if def.is_empty():
		return {}
	var spin := str(def.get("shape", "")) == "spin"
	var tags := PackedStringArray(["궁극기" if kind == "ult" else "스킬"])
	# 룬 낱말 이름(「회리」 등)은 12-23 성훈 님 스킬 창 결정으로 폐기 — 풍선에 안 냄
	if float(def.get("cost", 0.0)) > 0.0:
		tags.append("룬빛 %d" % int(def["cost"]))
	if float(def.get("gain", 0.0)) > 0.0:
		tags.append("룬빛 +%d" % int(def["gain"]))
	if spin:
		tags.append("%s초 동안 돎" % _num(float(def.get("time", 2.0))))
	tags.append("재사용 대기 %s초" % _num(float(def.get("cd", 0.0))))
	var stats := PackedStringArray()
	var strikes: Array = def.get("strikes", [])
	for st: Dictionary in strikes:
		if float(st.get("mul", 0.0)) > 0.0:   # 피해 없는 판정(문자 새기기·결계 놓기)은 피해 줄을 빼고 범위·효과만
			var dmg := "피해: 무기 피해의 %d%%" % roundi(float(st.get("mul", 0.0)) * 100.0)
			if spin:
				dmg += " · %s초마다" % _num(float(def.get("tick", 0.0)))
			stats.append(dmg)
		stats.append("범위: " + _area_text(st))
		var fx := _effect_text(st)
		if fx != "":
			stats.append("효과: " + fx)
		var th: Dictionary = st.get("then", {})
		if not th.is_empty():
			var more := "%s초 뒤: 무기 피해의 %d%% · %s" % [_num(float(th.get("delay", 0.0))), roundi(float(th.get("mul", 0.0)) * 100.0), _area_text(th)]
			var fx2 := _effect_text(th)
			stats.append("한 번 더: " + more + ((" · " + fx2) if fx2 != "" else ""))
	if spin:
		stats.append("움직임: 도는 동안 커서 쪽으로 걷는 빠르기의 %d%%" % roundi(float(def.get("move_k", 0.0)) * 100.0))
	if float(def.get("leap", 0.0)) > 0.0:
		stats.append("도약 거리 %s~%sm · 도약 중 무적" % [_num(float(def.get("leap_min", 0.0))), _num(float(def["leap"]))])
	if float(def.get("dash", 0.0)) > 0.0:
		stats.append("내디딤: %sm" % _num(float(def["dash"])))
	if bool(def.get("reset_on_kill", false)):
		stats.append("처형: 이 일격으로 쓰러뜨리면 재사용 대기 초기화")
	if float(def.get("buff", 0.0)) > 0.0:
		stats.append("강화: %s초 · 무기 피해 +%d%% · 이동 속도 +%d%%" % [_num(float(def["buff"])),
			roundi(float(def.get("buff_dmg", 0.0)) * 100.0), roundi(float(def.get("buff_speed", 0.0)) * 100.0)])
	return {"name": str(def.get("name", kind)), "tags": " · ".join(tags), "desc": str(def.get("desc", "")), "stats": stats}


## 판정 하나의 범위 글: 둘레 r m(앞 a m에) / 앞 l m · 폭 w m / 앞 l m · n° 부채꼴 / 지나온 길 · 폭 w m.
static func _area_text(st: Dictionary) -> String:
	match str(st.get("shape", "")):
		"circle":
			var at := float(st.get("at", 0.0))
			return ("둘레 %sm" % _num(float(st.get("radius", 0.0)))) + ((" (앞 %sm 자리)" % _num(at)) if at > 0.0 else "")
		"line":
			return "앞 %sm · 폭 %sm" % [_num(float(st.get("length", 0.0))), _num(float(st.get("width", 0.0)))]
		"cone":
			return "앞 %sm · %d° 부채꼴" % [_num(float(st.get("length", 0.0))), roundi(float(st.get("angle", 0.0)))]
		"path":
			return "지나온 길 · 폭 %sm" % _num(float(st.get("width", 0.0)))
		"proj":
			var pj: Dictionary = st.get("proj", st)   # 스킬의 proj 판정은 수치가 판정 칸에 바로 있다
			var n := int(pj.get("count", 1))
			var t := ("%d발 · %d° 부채꼴" % [n, roundi(float(pj.get("spread", 0.0)))]) if n > 1 else "한 발"
			t += " · 사거리 %sm" % _num(float(pj.get("range", 0.0)))
			if int(pj.get("pierce", 0)) < 0:
				t += " · 끝까지 꿰뚫음"
			elif int(pj.get("pierce", 0)) > 0:
				t += " · %d명 꿰뚫음" % int(pj["pierce"])
			return t
		"zone":
			return "놓은 자리 둘레 %sm · %s초" % [_num(float(st.get("r", 0.0))), _num(float(st.get("time", 0.0)))]
		"read":
			return "둘레 %sm의 새긴 문자 모두" % _num(float(st.get("radius", 0.0)))
	return "-"


## 판정 하나의 덧붙는 효과 글: 묶음·띄움(밀침은 모든 공격에 있어 적지 않는다).
static func _effect_text(st: Dictionary) -> String:
	var out := PackedStringArray()
	if float(st.get("stun", 0.0)) > 0.0:
		out.append("묶음 %s초" % _num(float(st["stun"])))
	if float(st.get("launch", 0.0)) > 0.0:
		out.append("공중에 띄움")
	var pj: Dictionary = st.get("proj", {})
	if bool(pj.get("mark", st.get("mark", false))):
		out.append("사냥감 표식")
	if float(st.get("slow", pj.get("slow", 0.0))) > 0.0:
		out.append("느려짐 %d%%" % roundi(float(st.get("slow", pj.get("slow", 0.0))) * 100.0))
	if bool(st.get("light", false)):
		out.append("빛 — 안에서는 잠식이 걷힘")
	if float(st.get("vuln", 0.0)) > 0.0:
		out.append("받는 피해 +%d%%" % roundi(float(st["vuln"]) * 100.0))
	if str(st.get("glyph", "")) != "":
		out.append(("서리" if str(st["glyph"]) == "frost" else "잿불") + " 문자를 새김(다른 공격에 닿으면 터짐)")
	if float(st.get("ward_k", 0.0)) > 0.0:
		out.append("안에서 등불막이 %s배 빨리 참" % _num(float(st["ward_k"])))
	return " · ".join(out)


## 자동 스킬 툴팁(balance auto.<key>) — 평타·스킬과 함께 늘 돈다(Q3 기준서 §2 자동 칸).
func auto_tip_info(key: String) -> Dictionary:
	var a := world.data.section("auto")
	if not a.has(key):
		return {}
	var d: Dictionary = a[key]
	var stats := PackedStringArray()
	match key:
		"afterimage":
			var ranged := world.player.class_id != "berserker"
			stats.append(("피해: 3타째 화살의 %d%%" if ranged else "피해: 3타째 베기의 %d%%") % roundi(float(d.get("mul_k", 0.0)) * 100.0))
			stats.append(("시점: 3타째 %s초 뒤 같은 길로 한 발 더" if ranged else "시점: 3타째 %s초 뒤 같은 궤적") % _num(float(d.get("delay", 0.0))))
		"blades":
			stats.append("피해: 무기 피해의 %d%% · 같은 적은 %s초마다" % [roundi(float(d.get("mul", 0.0)) * 100.0), _num(float(d.get("rehit", 0.0)))])
			stats.append("범위: %s %d%s · 몸 둘레 %sm" % ["등불" if str(d.get("style", "")) == "lantern" else "칼", int(d.get("count", 0)),
				"개" if str(d.get("style", "")) == "lantern" else "자루", _num(float(d.get("radius", 0.0)))])
			stats.append("지속 %s초 · 대기 %s초" % [_num(float(d.get("on", 0.0))), _num(float(d.get("off", 0.0)))])
		"wave":
			stats.append("피해: 무기 피해의 %d%%" % roundi(float(d.get("mul", 0.0)) * 100.0))
			if d.has("style"):
				stats.append("범위: %sm 안 가까운 적 %d명에게 하나씩%s" % [_num(float(d.get("seek", 0.0))), int(d.get("count", 1)),
					" · 휘어 쫓아감" if bool(d.get("homing", false)) else ""])
			else:
				stats.append("범위: 앞 %sm · 폭 %sm (%sm 안 가장 가까운 적 쪽)" % [_num(float(d.get("range", 0.0))), _num(float(d.get("width", 0.0))), _num(float(d.get("seek", 0.0)))])
			stats.append("주기: %s초마다" % _num(float(d.get("period", 0.0))))
		"burst":
			stats.append("피해: 무기 피해의 %d%%" % roundi(float(d.get("mul", 0.0)) * 100.0))
			stats.append("범위: 쓰러진 자리 둘레 %sm" % _num(float(d.get("radius", 0.0))))
			stats.append("확률: 처치할 때 %d%%" % roundi(float(d.get("chance", 0.0)) * 100.0))
		"chain":
			stats.append("피해: 무기 피해의 %d%% · %d번 튐" % [roundi(float(d.get("mul", 0.0)) * 100.0), int(d.get("jumps", 0))])
			stats.append("시점: 치명이 터질 때")
		"dash_mark":
			stats.append("피해: 무기 피해의 %d%% · 둘레 %sm" % [roundi(float(d.get("mul", 0.0)) * 100.0), _num(float(d.get("radius", 0.0)))])
			stats.append("시점: %s 자리에서 %s초 뒤" % ["구르기" if world.player.class_id == "hunter" else "점멸", _num(float(d.get("delay", 0.0)))])
		"spark":
			stats.append("피해: 무기 피해의 %d%%" % roundi(float(d.get("mul", 0.0)) * 100.0))
			stats.append("범위: 쓰러진 자리에서 %sm 안 가까운 적 하나" % _num(float(d.get("range", 7.0))))
	var g := world.player.growth
	var tag := "자동 룬 · 자동 발동 · 룬빛 소모 없음"
	if not g.vessel_has(key):
		tag = "자동 룬 · 가졌지만 칸에 안 담음(K 스킬 창)" if g.runes.has(Growth.rune_id(world.player.class_id, key)) else "자동 룬 · 미획득 · 획득처: 세라·거점·네임드·보스"
	return {"name": str(d.get("name", key)), "tags": tag, "desc": str(d.get("desc", "")), "stats": stats}


## 3.0 → "3", 2.5 → "2.5", 0.24 → "0.24"(소수 둘째 자리까지, 끝의 0은 뺌)
static func _num(v: float) -> String:
	return String.num(v, 2)
