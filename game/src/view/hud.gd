class_name Hud
extends CanvasLayer
## 화면 위 글자·막대. 규칙을 읽기만 한다. 프레임 표시(Q3 1-7), 구역 이름, 미니맵.
## g1.3.45: 개발 정보는 왼쪽 위 흐린 한 줄(판·fps·그래픽·장치)로 줄이고 F3로 자세히 → 숨김을 돈다(참고작엔 없음).
## 구역 이름·쓰러짐 글은 명조 + 장식 줄(UiKit).

## 화면 자리(7단계 UI·UX 기준서 4장): 화면 글은 구역 하나에 들어가고 자기 y 숫자를 따로 갖지 않는다.
## D 알림 = 위 가운데, 큰 적 대상 띠(C, y 8~92) 아래·화면 가운데 캐릭터 위. 지역 배너·레벨 오름·거점 해방이 줄을 선다.
const ZONE_NOTICE_K := 0.125   ## 알림 띠 윗변 = 화면 높이 × 이 값(900이면 112 — 대상 띠 아래, 야영지 화톳불 말풍선 위)
const NOTICE_TIME := 2.6

var _horn_told := 0                   ## 교대 나팔을 몇 번 알렸나
var edict_sign := EdictSign.new()        ## 공방의 규정판
var _law_told: Dictionary = {}
var _law_at := -99999
var _bell_told := 0                   ## 묘소의 큰 종을 몇 번 알렸나
var _version := ""
var _banner_queue: Array = []   ## [글, 순위] — 떠 있는 띠가 끝나면 차례로(겹쳐 덮지 않음)
var _fps_mode := 0       ## 0 = 한 줄(흐림), 1 = 자세히(시간 나눔·장치 전체 이름), 2 = 숨김
var _fps := Label.new()
var _banner_rule := TextureRect.new()
var _zone_rule := TextureRect.new()
var _banner := Label.new()
var _rec := PanelContainer.new()   ## 지하 기록 조각 한 장(g1.3.74): 제목 + 글, 11초 뒤 사라짐
var _rec_title := Label.new()
var _rec_body := Label.new()
var _rec_t: float = 0.0
var _rec_len := 11.0          ## 떠 있는 시간: 90자까지 11초, 넘으면 글자마다 0.09초 더(g1.3.312 묘지기의 일지)
var _about := Label.new()   ## 지도 이름 밑 한 줄(하강 단계 · 어떤 곳인지, g1.3.61 — 성훈 님 12-16 「어떤 지하인지 보여 주는 게」)
var _about_t: float = 0.0
var _about_said := false   ## g1.3.166: _say로 띄운 알림(누르기·✕·Esc로 닫힘). 지도 들어갈 때 설명 줄은 아님
var _about_x := Button.new()
var _rec_x := Button.new()
var _banner_pri := 0
var _zone := Label.new()   ## 작은 지도 아래 지금 구역 이름(늘 보임, g1.3.22 — 디아블로4·POE 지도 머리말)
var _zone_flash: float = 0.0
var _script_us := 0      ## 0.5초 동안 우리 스크립트(main._process 전체)에 쓴 시간 합(µs)
var cpu_ms := 0.0        ## 마지막 0.5초 평균: 우리 스크립트 / 그리기 준비(CPU) / GPU (ms) — 시험 도구도 읽는다
var draw_ms := 0.0
var gpu_ms := 0.0
var draws := 0           ## 마지막 프레임 그리기 호출 수(웹은 호출마다 브라우저 비용이 커서 fps를 좌우한다)
var _banner_t: float = 0.0
var _notice_dy := 0.0       ## 알림 띠가 머리 위 표시를 비켜 옮겨 간 높이(g1.3.284)
var minimap: Minimap
var bar: ActionBar
var target: TargetFrame
var world_map: WorldMap
var menu: GameMenu
var class_select: ClassSelect   ## 직업 고르기(g1.3.114)
var slots: CharacterSlots       ## 캐릭터 고르기·만들기(g1.3.13x)
var dock: MenuDock          ## 오른쪽 아래 메뉴 단추(g1.3.49)
var window: InfoWindow      ## 캐릭터·가방·스킬 창
var talk: TalkWindow        ## 야영지 사람과 말 걸기 창(NPC 상호작용 기준서 v1)
var speech: Speech          ## 말하는 사람 머리 위 말풍선(g1.3.275)
var _todo := Label.new()    ## 지금 할 일 한 줄(작은 지도 구역 이름 밑, g1.3.275)
var _todo_flash := 0.0
var craft: CraftWindow      ## 두르간 잿불 화로(g1.3.195 — 빛 붓기·룬 모으기·부수기)

signal book_requested(id: String)   ## 창 안에서 메뉴 읽는 창(맹세·등불)을 부름 → main이 멈추고 연다
signal menu_requested       ## 메뉴 단추 → main이 일시 정지 메뉴를 연다
var _world: World
var _down := ColorRect.new()
var _down_label := Label.new()
var _down_why := Label.new()
var _low := TextureRect.new()
var _hurt := TextureRect.new()   ## 맞은 순간 가장자리 붉은 번쩍(g1.3.142)
var _hurt_a := 0.0
var _taint_vig := TextureRect.new()   ## 작은 심연 잠식 가장자리 자줏빛(g1.3.76)
var _taint_pulse := 0.0
var _fps_time: float = 0.0
var _fps_frames: int = 0
var _fps_low: float = 999.0
var gpu := ""    ## 그리는 장치 짧은 이름(Graphics.short_adapter)
var _warn := Label.new()
var info := ""   ## fps 옆 설정 요약(그래픽 단계·3D 해상도). main이 그래픽을 바꿀 때 채운다
var _cast := Control.new()   ## 귀환 모으기 막대(g1.3.102): 행동 막대 위 가운데


## 탐험 상호작용 손 쓰기 이름(g1.3.126)
const USE_VERB := {"cache": "뒤지기", "remains": "주검 살피기", "stele": "탁본 뜨기", "altar": "룬 제단에 손 얹기"}


## 짐·장부·이정표처럼 주검이 아닌 유해 표식(look을 따로 둔 것)은 「살피기」. verb를 적어 두면 그 말을 쓴다.
static func use_verb(it: Dictionary) -> String:
	if str(it.get("verb", "")) != "":
		return str(it["verb"])
	if str(it["what"]) == "remains" and not str(it.get("look", "")) in ["", "remains_kneel"]:
		return "살피기"
	return str(USE_VERB.get(str(it["what"]), "살피기"))


## 귀환 모으기 막대(g1.3.117 룬 모양): 돌에 판 홈(어두운 띠 + 룬 눈금 12개) 속을 잿불 빛이 채워 가고, 앞머리에 흰 불꽃,
## 양 끝은 R02 마름모 끝. 눈금은 빛이 지나가면 켜진다. 위 "귀환 · 잿불 야영지", 아래 끊기는 조건 한 줄.
func _draw_cast() -> void:
	if _world == null:
		return
	var title := "귀환 · 잿불 야영지"
	var hint := "움직이거나 공격하거나 맞으면 끊김"
	var k := 0.0
	if _world.recall_t >= 0.0:
		k = clampf(_world.recall_t / maxf(_world.recall_time(), 0.01), 0.0, 1.0)
	elif _world.swap_to != "":   # 무기 바꿔 쥐기(12-24)
		title = "무기 교체 · %s" % str((_world.data.kits().get(_world.swap_to, {}) as Dictionary).get("name", ""))
		k = 1.0 - clampf(_world.swap_t / maxf(_world.swap_time(), 0.01), 0.0, 1.0)
	elif _world.inter.use_i >= 0:
		# 탐험 상호작용 손 쓰기(g1.3.126): 같은 룬 홈 막대, 위에 하는 일 · 이름
		var it: Dictionary = _world.inter.items[_world.inter.use_i]
		k = clampf(_world.inter.use_t / maxf(_world.inter.use_time(_world, it), 0.01), 0.0, 1.0)
		title = "%s · %s" % [use_verb(it), str(it["name"])]
		hint = "움직이면 끊김"
	else:
		return
	var w := 320.0
	var c := _cast.size * 0.5
	var r := Rect2(c.x - w * 0.5, c.y - 4.0, w, 8.0)
	var ember := Color(1.0, 0.6, 0.24)
	var hot := Color(1.0, 0.92, 0.72)
	# 홈(그을린 둘레 + 검은 속)
	_cast.draw_rect(r.grow(4.0), Color(0.02, 0.018, 0.016, 0.82))
	_cast.draw_line(Vector2(r.position.x, r.position.y - 2), Vector2(r.end.x, r.position.y - 2), Color(0.42, 0.33, 0.2, 0.9), 1.0)
	_cast.draw_line(Vector2(r.position.x, r.end.y + 2), Vector2(r.end.x, r.end.y + 2), Color(0.42, 0.33, 0.2, 0.9), 1.0)
	# 채움 + 번짐
	var fx := r.position.x + r.size.x * k
	_cast.draw_rect(Rect2(r.position.x, r.position.y - 3, fx - r.position.x, r.size.y + 6), Color(ember, 0.18))
	_cast.draw_rect(Rect2(r.position, Vector2(fx - r.position.x, r.size.y)), ember.lerp(hot, k * 0.6))
	# 룬 눈금(빛이 지나가면 켜짐) — 짧은 세로 획 + 갈래 하나씩 번갈아
	for i in range(1, 12):
		var x := r.position.x + r.size.x * float(i) / 12.0
		var lit := x <= fx
		var col := hot if lit else Color(0.5, 0.4, 0.26, 0.8)
		_cast.draw_line(Vector2(x, r.position.y - 7), Vector2(x, r.end.y + 7), col, 1.5 if lit else 1.0)
		var dy := -4.0 if i % 2 == 0 else 4.0
		_cast.draw_line(Vector2(x, r.get_center().y + dy), Vector2(x + 4, r.get_center().y + dy - 3), col, 1.0)
	# 앞머리 불꽃
	if k > 0.0 and k < 1.0:
		var t := Time.get_ticks_msec() * 0.001
		var fl := 6.0 + 2.0 * sin(t * 18.0)
		_cast.draw_circle(Vector2(fx, r.get_center().y), fl, Color(hot, 0.35))
		_cast.draw_circle(Vector2(fx, r.get_center().y), 3.0, hot)
	# 양 끝 마름모
	for ex: float in [r.position.x - 10.0, r.end.x + 10.0]:
		var e := Vector2(ex, r.get_center().y)
		var on := (ex < c.x) or k >= 1.0
		var pts := PackedVector2Array([e + Vector2(0, -8), e + Vector2(7, 0), e + Vector2(0, 8), e + Vector2(-7, 0)])
		_cast.draw_colored_polygon(pts, Color(0.04, 0.03, 0.02))
		pts.append(pts[0])
		_cast.draw_polyline(pts, ember if on else Color(0.5, 0.4, 0.26), 1.5)
	var f := UiKit.serif()
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_cast.draw_string_outline(f, Vector2(c.x - tw * 0.5, r.position.y - 14.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.85))
	UiProbe.ds(_cast, f, Vector2(c.x - tw * 0.5, r.position.y - 14.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.GOLD)
	var hw := UiKit.body().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_cast.draw_string_outline(UiKit.body(), Vector2(c.x - hw * 0.5, r.end.y + 24.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
	UiProbe.ds(_cast, UiKit.body(), Vector2(c.x - hw * 0.5, r.end.y + 24.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)


func setup(version: String, _stage: String, world: World) -> void:
	_version = version
	_fps.position = Vector2(12, 6)
	_fps.add_theme_font_override("font", UiKit.body())
	_fps.add_theme_font_size_override("font_size", 13)
	_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_fps.add_theme_constant_override("outline_size", 3)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps)

	# 구역 이름: 들어갈 때 화면 위쪽 가운데에 잠깐(디아블로·로아식). 싸우는 중엔 띄우지 않음(g1.3.22)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.anchor_top = ZONE_NOTICE_K
	_banner.anchor_bottom = ZONE_NOTICE_K
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = 0
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_override("font", UiKit.serif())
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", Color(0.93, 0.84, 0.64))
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_banner.add_theme_constant_override("outline_size", 7)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)
	_cast.anchor_left = 0.5
	_cast.anchor_right = 0.5
	_cast.anchor_top = 1.0
	_cast.anchor_bottom = 1.0
	_cast.offset_left = -220
	_cast.offset_right = 220
	_cast.offset_top = -300
	_cast.offset_bottom = -230
	_cast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cast.draw.connect(_draw_cast)
	add_child(_cast)
	_about.anchor_left = 0.5
	_about.anchor_right = 0.5
	_about.anchor_top = ZONE_NOTICE_K
	_about.anchor_bottom = ZONE_NOTICE_K
	_about.offset_left = -460
	_about.offset_right = 460
	_about.offset_top = 58
	_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.add_theme_font_override("font", UiKit.serif())
	_about.add_theme_font_size_override("font_size", 17)
	_about.add_theme_color_override("font_color", Color(0.82, 0.78, 0.7))
	_about.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_about.add_theme_constant_override("outline_size", 5)
	_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_about.modulate.a = 0.0
	add_child(_about)
	# g1.3.166(성훈 님 지적 8번): 상호작용 뒤 알림은 글을 누르거나 ✕·Esc로 닫는다
	_about.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			dismiss_notice())
	_close_btn(_about_x)
	_about_x.visible = false
	add_child(_about_x)
	_build_record_panel()
	_rule(_banner_rule, 420.0)
	_banner_rule.anchor_left = 0.5
	_banner_rule.anchor_right = 0.5
	_banner_rule.anchor_top = ZONE_NOTICE_K
	_banner_rule.anchor_bottom = ZONE_NOTICE_K
	_banner_rule.offset_left = -210
	_banner_rule.offset_right = 210
	_banner_rule.offset_top = 48
	_banner_rule.offset_bottom = 48 + 22
	_banner_rule.modulate.a = 0.0

	# 지금 구역 이름: 둥근 지도 바로 아래 가운데(명조 + 짧은 장식 줄). 새 구역에 들어서면 잠깐 밝아진다.
	var mm_cx := -6.0 - Minimap.SIZE.x * 0.5   # 둥근 지도 가운데(오른쪽 끝 기준)
	var mm_b := Minimap.TOP + Minimap.SIZE.y - 14.0
	_zone.anchor_left = 1.0
	_zone.anchor_right = 1.0
	_zone.offset_left = mm_cx - 140.0
	_zone.offset_right = mm_cx + 140.0
	_zone.offset_top = mm_b
	_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone.add_theme_font_override("font", UiKit.serif())
	_zone.add_theme_font_size_override("font_size", 19)
	_zone.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	_zone.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_zone.add_theme_constant_override("outline_size", 5)
	_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_zone)
	edict_sign.anchor_left = 1.0
	edict_sign.anchor_right = 1.0
	edict_sign.offset_left = mm_cx - Minimap.SIZE.x * 0.5 - 220.0   # 작은 지도 왼쪽: 화면 위 제목·적 체력과 겹치지 않게
	edict_sign.offset_right = edict_sign.offset_left + 220.0
	edict_sign.offset_top = 30.0
	add_child(edict_sign)
	_rule(_zone_rule, 220.0)
	_zone_rule.anchor_left = 1.0
	_zone_rule.anchor_right = 1.0
	_zone_rule.offset_left = mm_cx - 110.0
	_zone_rule.offset_right = mm_cx + 110.0
	_zone_rule.offset_top = mm_b + 30.0
	_zone_rule.offset_bottom = mm_b + 30.0 + 14.0

	# 지금 할 일 한 줄(g1.3.275, 기획서 21): 구역 이름 장식 줄 바로 밑. 바뀌면 잠깐 밝아진다
	_todo.anchor_left = 1.0
	_todo.anchor_right = 1.0
	_todo.offset_left = mm_cx - 150.0
	_todo.offset_right = mm_cx + 150.0
	_todo.offset_top = mm_b + 46.0
	_todo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_todo.add_theme_font_override("font", UiKit.serif())
	_todo.add_theme_font_size_override("font_size", 17)
	_todo.add_theme_color_override("font_color", UiKit.AMBER)
	_todo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_todo.add_theme_constant_override("outline_size", 5)
	_todo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_todo)

	# 소프트웨어 그리기 경고(그래픽 카드를 안 쓰면 fps·불러오기가 몇 배 느리다) — set_adapter가 켠다
	# g1.3.130: 화면 가운데 붉은 글 → 왼쪽 위 개발 자리(기준서 4장 I) 잿불 주황(붉은 = 적 공격 전용, 아트 2장)
	_warn.position = Vector2(12, 26)
	_warn.size = Vector2(960, 40)
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_warn.add_theme_font_override("font", UiKit.body())
	_warn.add_theme_font_size_override("font_size", 13)
	_warn.add_theme_color_override("font_color", Color(0.95, 0.66, 0.36, 0.9))
	_warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_warn.add_theme_constant_override("outline_size", 5)
	_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warn.visible = false
	add_child(_warn)

	minimap = Minimap.new()
	add_child(minimap)
	minimap.setup(world, world.data.num("world.reveal"))
	_world = world

	# 생명의 빛이 낮을 때·맞은 순간 화면 가장자리가 잿빛 어둠으로 좁혀 든다(g1.3.130 — 검붉은 그늘 X: 붉은 = 적 공격 전용,
	# 생명은 피가 아니라 빛. 7단계 UI·UX 기준서 3-1)
	var g := Gradient.new()
	var ash := Color(0.03, 0.03, 0.035)
	g.set_color(0, Color(ash, 0.0))
	g.set_color(1, Color(ash, 0.9))
	g.add_point(0.55, Color(ash, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	_low.texture = gt
	var hg := Gradient.new()
	hg.set_color(0, Color(0.85, 0.08, 0.04, 0.0))
	hg.set_color(1, Color(0.85, 0.08, 0.04, 0.9))
	hg.add_point(0.62, Color(0.85, 0.08, 0.04, 0.0))
	var hgt := GradientTexture2D.new()
	hgt.gradient = hg
	hgt.fill = GradientTexture2D.FILL_RADIAL
	hgt.fill_from = Vector2(0.5, 0.5)
	hgt.fill_to = Vector2(1.05, 1.05)
	hgt.width = 256
	hgt.height = 256
	_hurt.texture = hgt
	_hurt.stretch_mode = TextureRect.STRETCH_SCALE
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.modulate.a = 0.0
	add_child(_hurt)
	move_child(_hurt, 0)
	_low.stretch_mode = TextureRect.STRETCH_SCALE
	_low.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low.modulate.a = 0.0
	add_child(_low)
	move_child(_low, 0)
	# 작은 심연 잠식(g1.3.76): 화면 가장자리부터 뒤틀린 룬 자줏빛(#9a5a86 — 뒤틀림 색)이 스며든다. 깎일 때 한 번 짙어짐.
	var tg := Gradient.new()
	var tw := Color(0.6, 0.35, 0.53)
	tg.set_color(0, Color(tw, 0.0))
	tg.set_color(1, Color(tw * 0.55, 0.9))
	tg.add_point(0.5, Color(tw, 0.0))
	var tgt := GradientTexture2D.new()
	tgt.gradient = tg
	tgt.fill = GradientTexture2D.FILL_RADIAL
	tgt.fill_from = Vector2(0.5, 0.5)
	tgt.fill_to = Vector2(1.05, 1.05)
	tgt.width = 256
	tgt.height = 256
	_taint_vig.texture = tgt
	_taint_vig.stretch_mode = TextureRect.STRETCH_SCALE
	_taint_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_taint_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_taint_vig.modulate.a = 0.0
	add_child(_taint_vig)
	move_child(_taint_vig, 1)

	bar = ActionBar.new()
	add_child(bar)
	bar.setup(world)
	target = TargetFrame.new()
	add_child(target)
	target.setup(world)

	# 쓰러짐: 화면이 어두워지고 가운데 태그 한 줄 + 남은 초
	_down.set_anchors_preset(Control.PRESET_FULL_RECT)
	_down.color = Color(0.0, 0.0, 0.0, 0.0)
	_down.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_down)
	_down_label.set_anchors_preset(Control.PRESET_CENTER)
	_down_label.offset_left = -400
	_down_label.offset_right = 400
	_down_label.offset_top = -40
	_down_label.offset_bottom = 40
	_down_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down_label.add_theme_font_override("font", UiKit.serif())
	_down_label.add_theme_font_size_override("font_size", 38)
	_down_label.add_theme_color_override("font_color", Color(0.9, 0.82, 0.66))
	_down_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_down_label.add_theme_constant_override("outline_size", 6)
	_down_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down.add_child(_down_label)
	# 무엇에 쓰러졌나: 적 이름 · 공격 이름(다음에 무엇을 피할지)
	_down_why.set_anchors_preset(Control.PRESET_CENTER)
	_down_why.offset_left = -500
	_down_why.offset_right = 500
	_down_why.offset_top = 34
	_down_why.offset_bottom = 74
	_down_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down_why.add_theme_font_override("font", UiKit.body())
	_down_why.add_theme_font_size_override("font_size", 24)
	_down_why.add_theme_color_override("font_color", Color(0.86, 0.6, 0.48))
	_down_why.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_down_why.add_theme_constant_override("outline_size", 6)
	_down_why.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down.add_child(_down_why)

	speech = Speech.new()
	add_child(speech)
	speech.setup(world)
	speech.target = target

	world_map = WorldMap.new()
	add_child(world_map)
	world_map.setup(world, minimap)
	minimap.clicked.connect(world_map.toggle_full)
	window = InfoWindow.new()
	window.book_requested.connect(func(id: String) -> void: book_requested.emit(id))
	add_child(window)
	window.setup(world, bar)
	talk = TalkWindow.new()
	add_child(talk)
	talk.setup(world)
	craft = CraftWindow.new()
	add_child(craft)
	craft.setup(world)
	craft.back_requested.connect(func() -> void: talk.back_to_talk())
	dock = MenuDock.new()
	add_child(dock)
	dock.setup()
	dock.pressed.connect(_on_dock)
	menu = GameMenu.new()
	add_child(menu)
	menu.setup(world, bar)
	class_select = ClassSelect.new()
	add_child(class_select)
	class_select.setup(world.data)
	slots = CharacterSlots.new()
	var over := CanvasLayer.new()   # 캐릭터 고르는 동안 나머지 창·막대를 통째로 숨길 수 있게 따로 얹는다(solo)
	over.layer = layer + 1
	add_child(over)
	over.add_child(slots)
	slots.setup(world.data)


## 캐릭터 고르기만 보이기(on) / 나머지를 서서히 되돌리기.
func solo(on: bool) -> void:
	visible = not on
	if on:
		return
	for c: Node in get_children():
		if c is CanvasItem and (c as CanvasItem).self_modulate.a > 0.0 and (c as CanvasItem).modulate.a >= 1.0:
			var ci := c as CanvasItem
			ci.modulate.a = 0.0
			create_tween().tween_property(ci, "modulate:a", 1.0, 0.9)


## 메뉴 단추·키: 캐릭터·가방·스킬 = 창(같은 것을 다시 누르면 닫힘), 지도 = 큰 지도, 메뉴 = 일시 정지 메뉴.
func _on_dock(kind: String) -> void:
	match kind:
		"char", "bag", "skills":
			window.open(kind)
		"map":
			world_map.toggle_full()
		"menu":
			menu_requested.emit()


## 메뉴 룬 고리에서 고른 창. 아직 없는 창은 알림 한 줄(거짓으로 열린 척하지 않음).
func open_from_menu(id: String) -> void:
	match id:
		"char_info":
			window.open("char")
		"gear":
			window.open("bag")
		"skill":
			window.open("skills")
		"worldmap":
			world_map.toggle_full()
		_:
			for it: Array in GameMenu.RING:
				if str(it[0]) == id:
					show_banner("%s 창은 아직 만드는 중" % str(it[1]), 1)


## 장식 줄(구운 청동 줄 그림) 하나.
func _rule(r: TextureRect, _w: float) -> void:
	r.texture = UiKit.RULE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)


func on_events(list: Array[Dictionary]) -> void:
	for e in list:
		match e["kind"]:
			&"npc_talk":
				if window.mode == "char":
					window.close()   # 같은 왼쪽 자리 — 말 거는 창이 앞선다
				talk.open(e)
			&"npc_talk_end":
				talk.close()
			&"embers_offered":
				if int(e["up"]) > 0:
					show_banner("야영지 빛 %d단계" % int(e["stage"]), 2)
					_say("룬 횃불의 원이 넓어졌다 · 맹세 불씨 칸 %d" % int(e["slots"]))
			&"quest_line":
				speech.say(e)
			&"quest_line_end":
				speech.hush()
			&"quest_paid":
				show_banner(str(e["title"]), 2)
				_say("경험치 %d · 빛 조각 %d" % [int(e["xp"]), int(e["shards"])])
			&"map_loaded":
				minimap.rebuild()
				if _banner_pri == 0:   # 앞 지도 이름이 아직 떠 있으면 바로 걷는다(새 지도에 앞 지도 이름이 뜨던 것, g1.3.267)
					_banner_t = 0.0
					_banner_queue = _banner_queue.filter(func(q: Array) -> bool: return int(q[1]) != 0)
				# 큰 제목 = 지금 선 곳의 이름, 그곳을 품은 지역 이름은 밑줄로. 지역 이름을 크게 띄우니 늦불 마을 한가운데에
				# 「잿빛 들판」이라고 떴다(성훈 님 12-22 「들판이라 해놓고 어딜 봐서 이게 들판이야」).
				var here := str(e["name"])
				if _world != null:
					here = str(_world.map.zone_at(_world.player.pos).get("name", here))
				show_banner(here)
				_set_zone(here)
				# g1.3.117 성훈 님 12-21 「이렇게 길게 표기되어 있는데 너무 별로」: 들어갈 때는 참고작처럼 이름(띠) + 짧은 한 줄
				# (깊이 · 권장 레벨)만. 어떤 곳인지 긴 설명은 세계 지도(M) 정보 패널로 옮김.
				var depth := str(e.get("depth", ""))
				var lv := world_map.level_of(str(e.get("id", _world.map.id if _world != null else "")))
				var parts: PackedStringArray = []
				if here != str(e["name"]):
					parts.append(str(e["name"]))
				if depth != "":
					parts.append(depth)
				if lv != "" and _world != null:
					var zr := _world.thr.place_lv(_world.map.id, _world.player.pos)   # 지도 전체가 아니라 지금 선 곳의 레벨(g1.3.240)
					parts.append("Lv " + Terms.levels(zr.x, zr.y))
				if not parts.is_empty():
					_about.text = "  ·  ".join(parts)
					_about_said = false
					_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
					_about_x.visible = false
					_about_t = 2.6   # g1.3.132: 이름 띠(2.6초)와 함께 사라지게 — 3.5초면 이름이 사라진 뒤 이 줄만 남았다
			&"level_up":
				show_banner("레벨 %d" % int(e["level"]), 3)
				_on_level_up(e)
			&"weapon_changed":
				show_banner(str(e["name"]), 2)
			&"weapon_swap_cut":
				_say("무기 교체가 끊겼습니다")
			&"kit_gift":   # 직업의 다른 무기를 처음 받음(12-24)
				show_banner("새 무기 · %s" % str(e["name"]), 2)
				_say("소지품에 「%s」 추가 · 장착하면 무기 스킬과 전직이 함께 바뀝니다" % str(e["name"]))
			&"path_chosen":   # 스킬 창 전직 탭에서 고름(g1.3.560)
				show_banner("전직 · %s" % str(e["name"]), 2)
				var sd: Dictionary = _world.data.skill_pool(_world.player.class_id).get(str(e["skill"]), {})
				_say("대표 기술 「%s」을 배웠다 · 「무기 기술」 탭에서 Q·W 칸에 끌어 끼운다" % str(sd.get("name", e["skill"])))
			&"rune_gained":
				var src := {"sera_gift": "횃불지기 세라가 첫 룬을 건넨다", "first_hold": "되찾은 거점의 등불 곁에서 룬을 찾았다",
					"first_named": "쓰러진 자의 몸에서 룬이 흩어지지 않고 남았다", "first_boss": "문지기의 몸에 박혀 있던 룬",
					"vendor": "가면 쓴 행상인에게서 룬을 샀다"}
				show_banner("새 자동 룬 · %s" % str(e["name"]), 2)
				_say("%s · %s" % [str(src.get(str(e["source"]), "룬을 얻었다")),
					"칸에 담겨 스스로 터진다" if bool(e["in_vessel"]) else "자동 룬 칸이 차 있다 · K 스킬 창에서 바꿔 담기"])
			&"lantern_rune":   # 등불에 걸 룬(12-23, 정해진 곳에서 반드시)
				show_banner("%s의 룬을 얻었다" % str(e["name"]), 2)
				var got := {"sera": "횃불지기 세라가 첫 룬을 등불에 걸어 준다", "stele": "비석에 박혀 있던 룬이 떨어져 나왔다",
					"altar": "제단의 룬이 등불로 옮겨 왔다", "named": "쓰러진 자의 몸에 박혀 있던 룬", "boss": "문지기의 몸에 박혀 있던 룬"}
				_say("%s의 룬 · %s · 메뉴의 등불에서 빛을 부어 켠다" % [str(e["name"]), str(got.get(str(e["how"]), "등불로 옮겨 왔다"))])
			&"glyph_gained" when str(e.get("form", "")) == "":   # 이 직업이 아직 쓸 수 없는 룬 기술은 알리지 않음(배울 것이 없는데 배우라고 뜨던 것)
				pass
			&"glyph_gained":   # g1.3.180 룬 기술(정해진 곳에서 확정)
				var how := {"sera": "횃불지기 세라가 첫 글자를 새겨 준다", "stele": "비석에 새겨진 글자를 떴다",
					"altar": "제단 돌에 남은 글자가 손에 옮아 붙었다", "named": "쓰러진 자가 지니고 있던 글자", "boss": "문지기가 지키던 글자"}
				show_banner("새 룬 기술 · 「%s」" % str(e["name"]), 2)
				var form := str(e.get("form", ""))
				_say("%s · 「%s」(%s)%s · K 스킬 창 룬 기술에서 배운다" % [str(how.get(str(e["how"]), "룬 기술을 얻었다")), str(e["name"]),
					str(e["gloss"]), (" — 이 손으로 쓰면 「%s」" % form) if form != "" else ""])
			&"zone_entered":
				if _about_t < 2.0:
					_drop_about()   # 지도 들어갈 때의 깊이·레벨 줄이 나중 다른 구역 이름 밑에 남지 않게(들어간 바로 그 순간의 첫 구역은 그대로)
				# 싸우는 중이면 가운데 띠는 띄우지 않는다(화면 위쪽 적 이름·피해 숫자와 겹침) — 지도 아래 이름만 바뀜.
				# g1.3.26: 이름표가 뜨는 적(정예·네임드·보스)이 화면 안에 있어도 생략(머리 위 이름과 겹침)
				if not target.engaged() and not _named_on_screen():
					show_banner(str(e["name"]))
				else:
					_fade_zone_banner()
				_set_zone(str(e["name"]))
				if int(e.get("hold_left", -1)) > 0:
					_say("%s · 무리를 모두 쓰러뜨리면 되찾는다 · 남은 무리 %d" % [str(e["name"]), int(e["hold_left"])])
			&"record_read":
				_rec_title.text = "%s · %s" % [str(e["title"]), str(e["place"])]
				# 어절 단위로 직접 줄바꿈(엔진 줄바꿈은 한글 글자 사이에서도 끊음 — "두 배\n로")
				_rec_body.text = "\n".join(UiKit.wrap_words(str(e["text"]), UiKit.serif(), 18, REC_W))
				_rec.reset_size()
				_rec_t = _rec_time()
				_rec.visible = true
			&"hold_progress":
				_say("%s · 남은 무리 %d" % [str(e["name"]), int(e["left"])])
			&"taint_warn":
				_say("어둠이 몸에 스민다 · 빛 결정이나 밝힌 등불 곁으로")
			&"taint_full":
				_say("뒤틀린 룬의 잠식 · 빛 밖에서는 생명의 빛이 깎인다")
			&"taint_hurt":
				_taint_pulse = 1.0
			&"player_hurt":
				# 체력 대비 피해만큼(최대 체력 6% → 반, 17% 이상 → 가득) 가장자리가 붉게 번쩍
				var hk := clampf(float(e["dmg"]) / maxf(_world.player.hp_max, 1.0) * 6.0, 0.0, 1.0)
				_hurt_a = maxf(_hurt_a, 0.35 + 0.55 * hk)
			&"hold_locked":
				_say("약탈단이 지키는 등불 · 이 거점을 되찾으면 밝힐 수 있다 · 남은 무리 %d" % int(e["left"]))
			&"hold_freed":
				show_banner("거점 해방 · %s" % str(e["name"]), 2)
				_say("%s · 이곳 등불이 귀환 지점이 되었다 · 숨등이 커졌다" % str(e["text"]))
			&"boss_phase":
				show_banner(str(e["name"]), 1)
			&"relay_lit":
				_say("계단 앞 룬이 켜졌다 · 교대 시각이다")
			&"law_edict":
				edict_sign.flash()
			&"law_knock":
				_law_say("벽이 대답한다 · 곧 벽 속 광부들이 이 자리로 나온다")
			&"law_beam_warn":
				_law_say("규정을 어긴 자리에 빛이 떨어진다 · 적도 마찬가지다")
			&"delayed_strike":
				if str(e["sub"]) == "late_shadow":
					_law_say("그림자가 늦게 따라 한다")
			&"law_pour":
				_law_say("결정이 가둔 소리가 쏟아졌다 · 금이 갔다" if not bool(e["broken"]) else "결정이 깨졌다")
			&"law_red_warn":
				_law_say("결정이 내 비명을 담았다 · 비켜야 한다")
			&"bell_warn":
				if str(e["room"]) != "" and _bell_told < 2:   # 처음 두 번만 말하고, 그 뒤엔 빛과 소리로 안다
					_say("관의 새김이 켜졌다 · 곧 큰 종이 울린다")
			&"bell_big":
				if _bell_told < 2:
					_bell_told += 1
					show_banner("큰 종이 울린다", 1)
			&"watch_horn":
				if _horn_told < 2:   # 처음 두 번만 말한다
					_horn_told += 1
					show_banner("교대 나팔이 울린다", 1)
					_say("교대 문이 열렸다")
			&"watch_called":
				_say("나팔 소리에 막사에서 %d명이 나온다" % int(e["n"]))
			&"watch_tangle":
				if int(e["n"]) > 0:
					_say("두 나팔이 엇갈려 행렬이 멈춰 섰다")
			&"watch_truce":
				_say("담 위의 병사들이 봉화를 본다 · 한동안 먼저 덤비지 않는다")
			&"crypt_quiet":
				_say("%s · 이 방의 관이 모두 비었다" % str(e["name"]))
			&"horde_start":
				show_banner(str(e["name"]), 2)
				if str(e["say"]) != "":
					_say(str(e["say"]))
			&"horde_wave":
				if int(e["wave"]) > 1:
					_say("재 떼가 다시 일어난다 · %d / %d" % [int(e["wave"]), int(e["of"])])
			&"horde_done":
				show_banner("재가 가라앉았다 · %d" % int(e["n"]), 1)
			&"horde_lost":
				_say("%s · 떼가 도로 재가 되었다" % str(e["name"]))
			&"lamp_lit":
				if not bool(e.get("quiet", false)):
					show_banner("귀환 등불 · %s · 숨등이 커졌다" % str(e["name"]), 1)
					var lan := _world.player.growth.lantern
					if lan.on() and lan.lamps > 0 and lan.lamps % maxi(int(lan.cfg.get("lamps_per", 12)), 1) == 0 and lan.lamps <= int(lan.cfg.get("lamps_per", 12)) * int(lan.cfg.get("lamps_max", 10)):
						_say("밝힌 등이 %d개 · 등불에 빛 하나가 더 모였다" % lan.lamps)
			&"hit":
				target.on_hit(int(e["id"]))
			&"auto_afterimage":
				bar.auto_pulse("afterimage")
			&"auto_wave":
				bar.auto_pulse("wave")
			&"auto_chain":
				bar.auto_pulse("chain")
			&"enemy_tele":
				var o: Dictionary = e["o"]
				if float(o.get("delay", 0.0)) > 0.25 and World.order_hits(o, _world.player.pos, _world.player.radius + 0.4):
					bar.nudge_dodge()
			&"auto_dash_mark":
				bar.auto_pulse("dash_mark")
			&"delayed_strike":
				if str(e.get("sub", "")) in ["burst", "spark"]:
					bar.auto_pulse(str(e["sub"]))
			&"class_changed":
				show_banner(str(e["name"]), 2)   # 직업 이름만(설명 문장은 길어 지역 띠와 겹침)
			&"player_revived":
				show_banner("귀환 등불에서 일어남", 1)
			&"recall_denied":
				_say(str(e["why"]))
			&"bag_full":   # 12-22 점검: 소리만 나고 글이 없어 왜 못 줍는지 몰랐음
				_say("소지품이 가득 찼습니다")
			&"gear_denied":
				_say(str(e.get("why", "낄 수 없다")))
			&"stash_changed", &"vault_changed", &"bought":   # 금고 탭 줄의 칸 수·되사기 줄을 새로
				if talk.visible and talk.mode() in ["stash", "shop"]:
					talk._rebuild()
			&"sold":
				_say("「%s」 팔았다 · 빛 조각 +%d" % [str(e.get("name", "")), int(e.get("price", 0))])
				if talk.visible and talk.mode() == "shop":
					talk._rebuild()
			&"recall_cancelled":
				_say("귀환이 끊겼다")
			&"recall_done":
				show_banner(str(e["home"]), 1)
				_set_zone(str(e["home"]))
				_say("떠난 자리로 돌아가는 문이 열려 있다 · %s" % str(e["name"]))
			&"portal_used":
				show_banner(str(e["name"]), 1)
			&"interact_done":
				_on_interact_done(e)
			&"interact_broken":
				if str(e["what"]) == "cage":
					_say("사슬 우리가 부서졌다 · %s" % str(e["text"]) if str(e["text"]) != "" else "사슬 우리가 부서졌다 · 풀려난 사람이 잿불 야영지로 떠났다")
				elif str(e["what"]) == "post":
					_say(str(e["text"]))
				elif not (e["reveals"] as Array).is_empty():
					_say("무너진 잔해 밑에서 묻혀 있던 것이 드러났다")
				else:
					_say("잔해를 무너뜨렸다")
			&"interact_guarded":
				_say("%s · 곁을 지키는 무리가 아직 있다 · 남은 적 %d" % [str(e["name"]), int(e["left"])])
			&"locked":
				_say(str(e["text"]))
			&"threshold_exit":   # 레벨 문턱(g1.3.240): 왜 막혔는지 + 언제 열리는지
				if int(e["state"]) == Threshold.CLOSED:
					show_banner("닫힌 길 · %s" % str(e["name"]), 1)
					_say("%s\n안쪽 적 레벨 %s · 레벨 %d부터 들어갈 수 있다" % [str(e["why"]), Terms.levels(int(e["lo"]), int(e["hi"])), int(e["open_lv"])])
				else:
					show_banner("위험한 길 · %s" % str(e["name"]), 1)
					_say("%s\n안쪽 적 레벨 %s, 나보다 %d 높다 · 한 번 더 누르면 들어간다" % [str(e["why"]), Terms.levels(int(e["lo"]), int(e["hi"])), int(e["gap"])])
			&"threshold_zone":
				if int(e["state"]) == Threshold.CLOSED:
					show_banner("어둠이 밀어낸다 · %s" % str(e["name"]), 1)
					_say("등불이 바닥까지 눕는다. 더 들어갈 수 없다\n이곳 적 레벨 %s · 레벨 %d부터 들어갈 수 있다" % [Terms.levels(int(e["lo"]), int(e["hi"])), int(e["open_lv"])])
				else:
					show_banner("위험한 곳 · %s" % str(e["name"]), 1)
					_say("등불이 줄어든다. 이곳의 어둠이 내 빛보다 깊다\n이곳 적 레벨 %s, 나보다 %d 높다" % [Terms.levels(int(e["lo"]), int(e["hi"])), int(e["gap"])])
			&"door_opened":
				if str(e.get("say", "")) != "":
					_say(str(e["say"]))
				else:
					_say("%s · 이제 이 길로 드나들 수 있다" % str(e["name"]) if str(e["kind"]) == "back" else "%s · 룬 장막이 걷혔다" % str(e["name"]))
			&"interact_none":
				_say("곁에 살필 것이 없다")
			&"settle_entered":
				_say("등불 빛 안 · 숨등 충전 완료" + (" · 이곳 사람에게 귀환지로 부탁할 수 있다" if bool(e["first"]) and bool(e["home"]) else ""))
			&"home_set":
				_say("귀환지 · %s" % str(e["name"]))
			&"mark_added":
				_say("지도에 자리 하나를 표시했다 · Tab 지도")
			&"kindle_step":
				if int(e["step"]) == 1:
					_say("등불이 달아오른다 · 쉬던 무리가 이쪽을 본다 · 밝힌 귀환 등불 곁에서 G를 누르면 옮길 수 있다")
				elif int(e["step"]) == 2:
					_say("등불이 타오른다 · 강한 무리가 다가온다")
			&"kindle_banked":
				_say("달아오른 빛을 귀환 등불에 옮겼다 · 빛 조각 %d" % int(e["shards"]))
			&"horde_hush":
				_say("불빛이 낮아지고 소리가 끊겼다")
			&"horde_wave":
				if int(e["n"]) == 1:
					show_banner("땅이 대답한다", 2)
			&"horde_end":
				_say("몰려온 무리를 모두 쓰러뜨렸다 · 빛 조각 %d" % int(e["shards"]) if bool(e["won"]) else "빛이 멀어지자 무리가 재로 돌아갔다")
			&"vigil_started":
				_say(str(e["text"]))
			&"vigil_failed":
				show_banner(str(e.get("title", "불이 꺼졌다")), 1)
				_say(str(e["text"]))
			&"place_solved":
				_on_place_solved(e)
			&"exit_near":
				_say("G · %s" % str(e["name"]))   # 문·계단은 닿기만 해서는 안 넘어감(g1.3.193)


## 탐험 상호작용을 마침(g1.3.126): 얻은 것 한 줄 + 글이 있으면 기록 창(주검의 사연·비석 탁본).
func _on_interact_done(e: Dictionary) -> void:
	var got: PackedStringArray = []
	if float(e.get("xp", 0.0)) > 0.0:
		got.append("경험치 %d" % int(e["xp"]))
	if int(e.get("flask", 0)) > 0:
		got.append("숨등에 담긴 빛")
	var what := str(e["what"])
	match what:
		"stele":
			var n := int(e.get("rubbings", 0))
			var extra := " · 이 땅 룬 제단이 탁본 %d장만큼 더 세게 공명한다" % n if int(e.get("altars", 0)) > 0 else ""
			_say("탁본을 떴다%s%s" % [(" · " + ", ".join(got)) if not got.is_empty() else "", extra])
		"altar":
			_say("룬 제단의 축복 · 무기 피해 +%d%% · %d초%s" % [roundi(float(e["buff"]) * 100.0), roundi(float(e["buff_time"])),
				(" · 탁본 %d장 공명" % int(e["rubbings"])) if int(e.get("rubbings", 0)) > 0 else ""])
		"herb":
			_say("%s를 땄다" % str(e["name"]))
		"cover":
			_say("%s에 덮개를 씌웠다" % str(e["name"]))
		"beacon":
			_say(str(e["lit"]) if str(e.get("lit", "")) != "" else "%s · 불이 켜졌다" % str(e["name"]))
		_:
			_say("%s%s" % [str(e["name"]), (" · " + ", ".join(got)) if not got.is_empty() else " · 빈손"])
	if str(e.get("text", "")) != "":
		_rec_title.text = "%s · %s" % [str(e["title"]) if str(e["title"]) != "" else str(e["name"]), str(e["place"])]
		_rec_body.text = "\n".join(UiKit.wrap_words(str(e["text"]), UiKit.serif(), 18, REC_W))
		_rec.reset_size()
		_rec_t = _rec_time()
		_rec.visible = true


func _rec_time() -> float:
	_rec_len = 11.0 + maxf(0.0, _rec_body.text.length() - 90) * 0.09
	return _rec_len


## 거점의 부탁·떠돌이의 일이 풀렸다(g1.3.201): 이름 띠 + 달라진 것과 받은 것 한 줄. 기록 조각이면 글 한 장.
func _on_place_solved(e: Dictionary) -> void:
	if str(e["title"]) != "":
		show_banner(str(e["title"]), 2)
	var parts: PackedStringArray = [str(e["text"])]
	if int(e.get("shards", 0)) > 0:
		parts.append("빛 조각 %d" % int(e["shards"]))
	if bool(e.get("flask", false)):
		parts.append("숨등 충전 완료")
	_say(" · ".join(parts))
	var rec: Dictionary = (_world.data.settlements.get("records", {}) as Dictionary).get(str(e.get("record", "")), {})
	if not rec.is_empty():
		_rec_title.text = str(rec["title"])
		_rec_body.text = "\n".join(UiKit.wrap_words(str(rec["text"]), UiKit.serif(), 18, REC_W))
		_rec.reset_size()
		_rec_t = _rec_time()
		_rec.visible = true


## 레벨이 오른 순간: 단련 점 · 새로 열린 칸 · 그릇 칸 · 세라의 첫 룬 안내(5단계 성장 v2).
func _on_level_up(e: Dictionary) -> void:
	var g := _world.player.growth
	if g.open_all:
		return
	var names := {"skill_q": "Q", "skill_w": "W", "skill_e": "E", "skill_r": "R", "ult": "F"}
	var parts: PackedStringArray = []
	for k: Variant in e.get("opened", []):
		parts.append("%s 칸이 열렸다" % str(names.get(str(k), str(k))))
	if int(e.get("pts", 0)) > 0:
		parts.append("단련 점 %d · K 스킬 창에서 배우기" % int(e["pts"]))
	var lan := g.lantern
	if lan.on() and lan.light_from_level(g.level) > lan.light_from_level(g.level - int(e.get("ups", 1))):
		parts.append("등불에 빛이 모였다" + (" · 메뉴의 등불에서 룬을 켤 수 있다" if not lan.owned.is_empty() else ""))
	# 전직(g1.3.560): 쥔 무기의 갈래 대표 기술이 열리는 레벨을 막 넘었고 아직 전직 전이면 알림
	if g.path == "":
		var pool := _world.data.skill_pool(_world.player.class_id)
		for pd: Dictionary in _world.data.weapon_paths(_world.player.class_id, _world.data.weapon(_world.player.class_id)):
			var lv1 := int(pd.get("lv1", 15))
			if int(e["level"]) >= lv1 and int(e["level"]) - int(e.get("ups", 1)) < lv1 and pool.has(str(pd.get("adv1", ""))):
				parts.append("전직할 수 있다 · K 스킬 창 「전직」에서 두 갈래 가운데 하나")
				break
	var gift_lv := int(g.cfg.get("rune_gift_lv", 3))
	if int(e["level"]) >= gift_lv and not g.flags.has("sera_gift") and not _world.in_camp():
		parts.append("자동 룬 칸이 열렸다 · 야영지의 횃불지기 세라에게")
	if (e.get("opened", []) as Array).has("skill_e") and g.glyphs.is_empty() and not _world.in_camp():
		parts.append("첫 룬 기술은 야영지의 세라에게")
	if not parts.is_empty():
		_say(" · ".join(parts))


## 기록 조각 한 장: 쇠 틀 창(메뉴와 같은 틀) 안에 제목(금빛 명조) + 글(바랜 흰빛). 화면 왼쪽(주인공·기록을 가리지 않게),
## 클릭을 막지 않음.
const REC_W := 440.0
func _build_record_panel() -> void:
	_rec.anchor_left = 0.0
	_rec.anchor_right = 0.0
	_rec.offset_left = 40
	_rec.offset_right = 40 + REC_W + 80
	_rec.offset_top = 250
	_rec.add_theme_stylebox_override("panel", UiKit.panel_box())
	_rec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rec_title.add_theme_font_override("font", UiKit.serif())
	_rec_title.add_theme_font_size_override("font_size", 22)
	_rec_title.add_theme_color_override("font_color", Color(0.93, 0.8, 0.52))
	_rec_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rec_body.add_theme_font_override("font", UiKit.serif())
	_rec_body.add_theme_font_size_override("font_size", 18)
	_rec_body.add_theme_color_override("font_color", Color(0.84, 0.8, 0.72))
	_rec_body.add_theme_constant_override("line_spacing", 6)
	_rec_body.custom_minimum_size = Vector2(REC_W, 0)
	var head := HBoxContainer.new()   # 제목 | ✕ (닫기 단추가 글을 덮지 않게 한 줄에, g1.3.746)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rec_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_rec_title)
	head.add_child(_rec_x)
	box.add_child(head)
	box.add_child(_rec_body)
	_rec.add_child(box)
	_rec.modulate.a = 0.0
	_rec.visible = false
	_rec.mouse_filter = Control.MOUSE_FILTER_STOP   # g1.3.166: 기록 창도 누르거나 ✕·Esc로 닫는다
	_rec.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_rec_t = 0.0
			_rec.visible = false)
	add_child(_rec)
	_close_btn(_rec_x)
	_rec_x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_rec_x.pressed.connect(func() -> void:
		_rec_t = 0.0
		_rec.visible = false)


## 작은 ✕ 단추(알림·기록 창 닫기).
func _close_btn(b: Button) -> void:
	b.text = "✕"
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(0.82, 0.78, 0.7))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.6))
	b.custom_minimum_size = Vector2(28, 28)
	if b != _rec_x:
		b.pressed.connect(dismiss_notice)


## Esc·누르기·✕: 떠 있는 기록 창 → 알림 줄 순서로 하나 닫는다. 닫은 게 있으면 true(Esc가 일시 정지를 열지 않게).
func dismiss_notice() -> bool:
	if _rec.visible and _rec_t > 0.0:
		_rec_t = 0.0
		_rec.visible = false
		return true
	if _about_said and _about_t > 0.0:
		_about_t = 0.0
		_about.modulate.a = 0.0
		_about_said = false
		_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_about_x.visible = false
		return true
	return false


## 던전의 규칙을 처음 겪을 때만 한 줄(같은 글은 한 번 접속에 두 번까지).
func _law_say(text: String) -> void:
	var n := int(_law_told.get(text, 0))
	if n < 2 and (n == 0 or Time.get_ticks_msec() - _law_at > 20000):
		_law_told[text] = n + 1
		_law_at = Time.get_ticks_msec()
		_say(text)


## 화면 위 설명 줄(지도 about과 같은 자리, 5초).
func _say(text: String) -> void:
	_about.text = text
	_about_t = 5.0
	_about_said = true
	_about.mouse_filter = Control.MOUSE_FILTER_STOP
	# ✕는 글 오른쪽 끝(가운데 맞춘 글의 폭으로)
	var w := minf(UiKit.serif().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, 920.0)
	_about_x.anchor_left = 0.5
	_about_x.anchor_right = 0.5
	_about_x.anchor_top = ZONE_NOTICE_K
	_about_x.anchor_bottom = ZONE_NOTICE_K
	_about_x.offset_left = w * 0.5 + 8.0
	_about_x.offset_right = w * 0.5 + 36.0
	_about_x.offset_top = 56.0 + _notice_dy
	_about_x.offset_bottom = 84.0 + _notice_dy
	_about_x.visible = true


func _set_zone(text: String) -> void:
	_zone.text = text
	# 구역 이름 옆 적 레벨(g1.3.240). 거점처럼 적이 없는 곳(1~1)은 이름만
	if _world != null and not GameData.zone_levels().get(_world.map.id, {}).is_empty():
		var r := _world.thr.place_lv(_world.map.id, _world.player.pos)
		if r.y > 1:
			_zone.text = "%s  Lv %s" % [text, Terms.levels(r.x, r.y)]
			_zone.add_theme_color_override("font_color", TargetFrame.gap_color(r.x - _world.player.level).lerp(Color(0.9, 0.8, 0.6), 0.35))
		else:
			_zone.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	_zone_flash = 1.0


## 알림 띠. 우선순위가 높은 띠(등불 켜짐 = 1)가 떠 있는 동안 낮은 띠(구역 이름 = 0)는 덮어쓰지 않는다.
## g1.3.31: 새 구역 띠를 생략할 때 지난 구역 이름이 아직 떠 있으면 지금 밝기에서 바로 사라지게
## (쉼터 이름이 보스방 안에서 남아 틀린 곳을 가리키지 않게). 등불 소식 같은 높은 순위 띠는 그대로.
func _fade_zone_banner() -> void:
	if _banner_t > 0.0 and _banner_pri == 0:
		_banner_t = minf(_banner_t, _banner.modulate.a / 2.5)


## 이름 밑의 줄을 바로 거둔다. 시간만 0으로 두면 켜진 채 끝까지 남아 적의 이름을 덮었다(g1.3.960).
func _drop_about() -> void:
	_about_t = 0.0
	_about.modulate.a = 0.0


## g1.3.130: 띠가 떠 있으면 덮어쓰지 않고 줄을 선다(레벨 오름이 지역 이름을 지우던 것). 순위가 더 높으면 앞에 선다.
## 지역 이름(0)은 줄에 하나만 — 더 새 지역이 오면 앞 것을 버린다(지나간 곳 이름이 늦게 뜨지 않게).
func show_banner(text: String, priority: int = 0) -> void:
	if _banner_t > 0.35:
		if priority == 0:   # 경계를 넘었다 돌아오면 기다리던 옆 구역 이름은 버린다(g1.3.749: 왕의 다리에 서 있는데 「잿불 야영지」가 떴다)
			_banner_queue = _banner_queue.filter(func(q: Array) -> bool: return int(q[1]) != 0)
		if text == _banner.text:
			return
		var at := _banner_queue.size()
		for i in _banner_queue.size():
			if int(_banner_queue[i][1]) < priority:
				at = i
				break
		_banner_queue.insert(at, [text, priority])
		# 지금 뜬 것이 지역 이름이고 더 높은 소식이 왔으면 지역 이름은 바로 걷는다
		if priority > _banner_pri and _banner_pri == 0:
			_banner_t = minf(_banner_t, 0.35)
		return
	_banner.text = text
	_banner_t = NOTICE_TIME
	_banner_pri = priority


## 지역 이름·설명 줄이 머리 위 느낌표·물음표나 가까운 물건의 이름표와 겹치면 띠가 위나 아래로 비켜 준다(g1.3.284). 표시는 늘 제자리에 보인다.
func _dodge_marks(delta: float) -> void:
	var a := maxf(_banner.modulate.a, _about.modulate.a)
	if _banner_t <= 0.0 and _about_t <= 0.0 or speech.view == null or speech.view.camera == null:
		return
	var f := UiKit.serif()
	var w := 0.0
	var h := 0.0
	if _banner_t > 0.0:
		w = maxf(f.get_string_size(_banner.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x, 300.0)   # 장식 줄까지
		h = 66.0
	if _about_t > 0.0:
		w = maxf(w, minf(f.get_string_size(_about.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, 920.0))
		h = 58.0 + maxf(_about.size.y, 26.0)
	var top := speech.size.y * ZONE_NOTICE_K
	var band := Rect2(speech.size.x * 0.5 - w * 0.5, top, w, h)
	var marks := speech.view.quest_marks.screen_rects(speech.view.camera)
	if speech.visible and speech.shown.has_area():
		marks.append(speech.shown)
	var mv := speech.view.map_view
	if mv != null and mv.inter_view != null:
		marks.append_array(mv.inter_view.label_rects(speech.view.camera))   # 비석·그릇·사람 이름표(g1.3.769)
	var want := notice_shift(band, marks, 24.0, speech.size.y * 0.38)
	var dy := want if a <= 0.05 else move_toward(_notice_dy, want, delta * 260.0)
	if is_equal_approx(dy, _notice_dy):
		return
	for c: Control in [_banner, _banner_rule, _about, _about_x]:
		c.offset_top += dy - _notice_dy
		c.offset_bottom += dy - _notice_dy
	_notice_dy = dy


## 띠가 표시들을 모두 비키려면 얼마나 옮겨야 하나. 가장 조금 옮기는 자리를 고르고, lo~hi 안에 빈 자리가 없으면 0.
static func notice_shift(band: Rect2, marks: Array[Rect2], lo: float, hi: float) -> float:
	var tries: Array[float] = [0.0]
	for m in marks:
		tries.append(m.end.y + 8.0 - band.position.y)
		tries.append(m.position.y - 8.0 - band.end.y)
	tries.sort_custom(func(p: float, q: float) -> bool: return absf(p) < absf(q))
	for dy in tries:
		var r := Rect2(band.position + Vector2(0.0, dy), band.size)
		if dy != 0.0 and (r.position.y < lo or r.end.y > hi):
			continue
		if not marks.any(func(m: Rect2) -> bool: return m.intersects(r)):
			return dy
	return 0.0


## 그리는 장치 이름을 받아 fps 줄에 붙이고, 소프트웨어 그리기면 경고를 띄운다.
func set_adapter(full_name: String) -> void:
	gpu = Graphics.short_adapter(full_name)
	if Graphics.is_software(full_name):
		_warn.text = "그래픽 카드 미사용 · 소프트웨어 그리기(%s)\n크롬 설정 › 시스템 › 가능한 경우 그래픽 가속 사용 · 켬 → 크롬 다시 시작" % gpu
		_warn.visible = true


## 별도 그래픽카드가 있는데 내장 그래픽으로 켜졌을 때(25초 뒤 사라짐).
func warn_card(card: String) -> void:
	_warn.text = "그래픽카드 %s 대신 내장 그래픽으로 켜졌습니다\n윈도우 설정 › 시스템 › 디스플레이 › 그래픽 › AbyssRune › 고성능, 모니터 선은 그래픽카드 쪽에 꽂기" % card
	_warn.visible = true
	get_tree().create_timer(25.0, true).timeout.connect(func() -> void: _warn.visible = false)


## 저장이 안 됐을 때(디스크 가득 참·쓰기 막힘). 말없이 넘어가면 껐다 켠 뒤에야 안다.
func warn_save() -> void:
	_warn.text = "저장하지 못했습니다\n디스크 빈 공간과 폴더 쓰기 권한을 확인해 주세요"
	_warn.visible = true
	get_tree().create_timer(15.0, true).timeout.connect(func() -> void: _warn.visible = false)


## 쓰러짐 화면 + 낮은 체력 그늘.
func _tick_vitals(delta: float) -> void:
	var pl := _world.player
	var down := pl.act == Player.Act.DOWN
	var dark := 0.55 if down else 0.0
	if _world.tale.held:   # 야영지 서쪽 문 앞에서 쓰러짐: 불가에서 깨어날 때까지(g1.3.366)
		dark = 1.0 if _world.tale.black else 0.25
	_down.color.a = move_toward(_down.color.a, dark, delta * 1.5)
	_down_label.visible = down and not _world.tale.held
	_down_why.visible = _down_label.visible
	if down:
		var left := maxf(World.REVIVE_TIME - pl.down_t, 0.0)
		_down_label.text = "쓰러짐 · %s %d" % ["보스 앞에서 재도전" if _world.retry_spot != Vector2.INF else "귀환 등불", ceili(left)]
		var why := _world.down_who
		if _world.down_move != "":
			why = "%s · %s" % [why, _world.down_move] if why != "" else _world.down_move
		_down_why.text = why
	var k := pl.hp / maxf(pl.hp_max, 1.0)
	var want := clampf((0.4 - k) / 0.4, 0.0, 1.0) * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	if pl.hurt_flash < 0.25:
		want = maxf(want, 0.55 * (1.0 - pl.hurt_flash / 0.25))
	_low.modulate.a = move_toward(_low.modulate.a, want, delta * 4.0)
	_hurt_a = maxf(_hurt_a - delta * 2.6, 0.0)
	_hurt.modulate.a = _hurt_a


func add_script_time(us: int) -> void:
	_script_us += us


## F3: 한 줄 → 자세히 → 숨김 → 한 줄.
## 설정 「프레임 표시」(g1.3.131): 0 한 줄 · 1 자세히 · 2 끔.
func set_fps_mode(m: int) -> void:
	_fps_mode = posmod(m, 3)
	_fps.visible = _fps_mode != 2


func fps_mode() -> int:
	return _fps_mode


func toggle_fps() -> void:
	_fps_mode = (_fps_mode + 1) % 3
	_fps.visible = _fps_mode != 2
	_fps_time = 0.5   # 다음 프레임에 바로 다시 씀


## 0.5초마다 평균 프레임 수와 그 사이 최저를 표시. 60 아래면 노랑, 40 아래면 빨강.
func tick(delta: float) -> void:
	if _world != null:
		edict_sign.tick(delta, _world.laws, float(_world.data.section("laws")["edict"]["every"]))
	_cast.queue_redraw()
	minimap.tick()
	bar.tick(delta)
	target.tick(delta)
	world_map.tick(delta)
	window.tick()
	talk.tick()
	var crafting := talk.visible and talk.mode() in ["forge", "rune"]
	if crafting and not craft.visible:
		craft.open(talk.who, talk.mode())
	elif not crafting and craft.visible:
		craft.close()
	craft.tick(delta)
	# 두르간 「보관함」: 왼쪽 보관함 + 오른쪽 짐(디아블로4 보관함 자리). 짐 칸 누름 = 맡기기
	var stashing := talk.visible and talk.mode() == "stash"
	var selling := talk.visible and talk.mode() == "shop"   # 행상인: 짐 칸 누름 = 팔기(12-22)
	if (stashing or selling) and window.mode != "bag":
		window.open("bag")
		window.bag_tab = "gear"
	elif not stashing and not selling and (window.stash_open or window.sell_open) and window.mode == "bag":
		window.close()
	window.stash_open = stashing
	window.sell_open = selling
	dock.active = {"char": window.mode == "char", "bag": window.mode == "bag", "skills": window.mode == "skills",
		"map": world_map.visible, "menu": menu.visible, "class": class_select.visible}
	dock.queue_redraw()
	dock.visible = not _world.tale.black
	minimap.visible = not world_map.visible and not window.is_right()   # 큰 지도·오른쪽 창을 펴면 작은 지도는 접는다
	target.visible = not world_map.visible and not menu.visible and not class_select.visible and not slots.visible
	_zone.visible = minimap.visible
	_zone_rule.visible = minimap.visible
	var todo := _world.quests.todo() if _world != null else ""
	if todo != _todo.text:
		_todo.text = todo
		_todo_flash = 1.0
	_todo_flash = maxf(_todo_flash - delta * 0.35, 0.0)
	_todo.visible = minimap.visible and todo != ""
	_todo.modulate = Color(1, 1, 1).lerp(Color(1.5, 1.4, 1.2), _todo_flash)
	# 12-23 3차: 큰 창(짐·캐릭터·스킬·대화·대장간)이 열리면 그 뒤로 반쯤 잘려 남던 말풍선을 숨김
	speech.visible = not world_map.is_full() and not menu.visible and not class_select.visible and not slots.visible and not window.visible and not talk.visible and not craft.visible
	speech.tick(delta)
	if _zone_flash > 0.0:
		_zone_flash = maxf(_zone_flash - delta * 0.5, 0.0)
	_zone.modulate = Color(1, 1, 1).lerp(Color(1.35, 1.25, 1.05), _zone_flash)
	_tick_vitals(delta)
	_taint_pulse = maxf(_taint_pulse - delta * 1.6, 0.0)
	var tk := _world.taint if _world != null else 0.0
	var ta := clampf(tk * tk * 0.85 + _taint_pulse * 0.35 * tk, 0.0, 1.0)
	# 레벨 문턱의 어둠(g1.3.240): 같은 가장자리 그림을 검푸르게
	var wa := _world.thr.weight * 0.95 if _world != null else 0.0
	_taint_vig.modulate = Color(0.12, 0.16, 0.26, wa) if wa > ta else Color(1, 1, 1, ta)
	# 지도를 편 동안 이름 띠·목표 글자가 지도 뒤로 비치지 않게(성훈 님 12-22 캡처)
	_banner.visible = not world_map.visible
	_banner_rule.visible = _banner.visible
	# 12-23 3차: 옆 창(대화·짐·대장간)이 열리면 긴 설명 줄이 창 밑으로 잘려 지나감 → 설명 줄은 숨기고 제목 띠만
	var side_open := window.visible or talk.visible or craft.visible
	_about.visible = _banner.visible and not side_open
	if world_map.visible or side_open:
		_about_x.visible = false
	elif _about_said and _about_t > 0.0:
		_about_x.visible = true
	if _banner_t > 0.0:
		if target.engaged():
			_fade_zone_banner()   # g1.3.32: 구역 이름이 떠 있는 사이 싸움이 붙으면 이름 띠는 걷는다(대상 띠와 겹침)
		_banner_t -= delta
		_banner.modulate.a = clampf(minf(_banner_t, NOTICE_TIME - _banner_t) * 2.5, 0.0, 1.0)
		_banner_rule.modulate.a = _banner.modulate.a
	elif not _banner_queue.is_empty():
		var q: Array = _banner_queue.pop_front()
		if int(q[1]) == 0 and target.engaged():
			pass   # 싸움 중엔 지역 이름은 띄우지 않음(g1.3.22 규칙 그대로)
		else:
			show_banner(str(q[0]), int(q[1]))
	if _rec_t > 0.0:
		_rec_t -= delta
		_rec.modulate.a = clampf(minf(_rec_t / 1.2, (_rec_len - _rec_t) / 0.4), 0.0, 1.0)
		_rec.visible = _rec_t > 0.0
	if _about_t > 0.0:
		_about_t -= delta
		_about.modulate.a = clampf(minf(_about_t, 5.0 - _about_t) * 1.5, 0.0, 1.0)
		_about_x.modulate.a = _about.modulate.a
		if _about_t <= 0.0 and _about_said:
			_about_said = false
			_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_about_x.visible = false
	_dodge_marks(delta)
	_fps_time += delta
	_fps_frames += 1
	if delta > 0.0:
		_fps_low = minf(_fps_low, 1.0 / delta)
	if _fps_time < 0.5:
		return
	var avg := float(_fps_frames) / _fps_time
	var vp := get_viewport().get_viewport_rid()
	cpu_ms = float(_script_us) / 1000.0 / float(_fps_frames)
	draw_ms = RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_script_us = 0
	# 프레임 시간 나눔: 스크립트(규칙·화면 갱신) · 그리기 준비(CPU) · GPU. GPU가 0이면 브라우저가 GPU 시간 재기를 막은 것
	draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var split := "프레임 %.1fms = 스크립트 %.1f · 그리기 준비 %.1f · GPU %s · 호출 %d" % [
		1000.0 / maxf(avg, 1.0), cpu_ms, draw_ms, ("%.1f" % gpu_ms) if gpu_ms > 0.0 else "-", draws]
	var line := "%s · %d fps · 최저 %d%s · %s" % [_version, roundi(avg), roundi(_fps_low), (" · " + info) if info != "" else "", gpu if gpu != "" else "-"]
	# 느릴 때는 무엇이 느린지도 한 줄에(화면 캡처만으로 카드 탓인지 셈 탓인지 가르게, g1.3.359)
	if _fps_mode == 0 and avg < 45.0:
		line += " · 셈 %.0f · 준비 %.0f · 카드 %.0fms" % [cpu_ms, draw_ms, gpu_ms]
	_fps.text = line if _fps_mode == 0 else "%s\n%s" % [line, split]
	var col := Color(0.72, 0.8, 0.68, 0.62)
	if avg < 40.0:
		col = Color(0.95, 0.5, 0.42, 0.8)
	elif avg < 58.0:
		col = Color(0.92, 0.8, 0.45, 0.72)
	if _fps_mode == 1:
		col.a = 0.95
	_fps.add_theme_color_override("font_color", col)
	_fps_time = 0.0
	_fps_frames = 0
	_fps_low = 999.0


## 머리 위 이름표가 뜨는 적(정예·네임드·보스)이 화면 안(20m)에 살아 있나 — 구역 이름 띠와 겹치지 않게(g1.3.26).
func _named_on_screen() -> bool:
	if _world == null:
		return false
	for en: Enemy in _world.enemies:
		if en.rank != "normal" and en.state != Enemy.State.DEAD and en.pos.distance_to(_world.player.pos) < 20.0:
			return true
	return false
