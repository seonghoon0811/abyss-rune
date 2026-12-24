extends Node
## 게임 흐름의 시작점. 데이터 → 규칙 세계 → 화면·입력을 잇고, 고정 간격 시계로 돌린다.
##
## 프레임 순서: 입력 읽기 → 규칙 n칸(고정 1/hz초) → 규칙 소식 전달 → 화면 보간 그리기 → 카메라 → HUD.
## 실행 인자(-- 뒤): --seed=123 (같은 판 다시 보기)

const STAGE_LABEL := "G1 2단계 · 전투·크리처"   ## 단계 이름(g1.3.45부터 화면 위 줄에는 판 번호만)

var data: GameData
var world: World
var clock: FixedClock
var router: InputRouter
var view: WorldView
var rig: CameraRig
var hud: Hud
var loading: LoadingScreen
var sound: SoundDirector
var playing := false   ## 불러오기가 끝나 규칙이 돌기 시작했나(시험 도구도 이것을 기다린다)
var paused := false    ## Esc 메뉴(일시 정지)가 열려 규칙이 멈춤
var display := Display.new()   ## 창 / 전체 화면 · 창 크기(QA 7, g1.3.173)
signal ready_to_play
var skip_warm := OS.has_environment("ABYSS_SKIP_WARM")        ## 촬영 도구만 켠다(소프트웨어 그리기에서 셰이더 미리 그리기가 4분 — 찍는 자리만 그때그때 만든다)
var auto_graphics := true   ## 시험 도구는 끈다(소프트웨어 그리기라 fps가 늘 낮아 단계가 바뀌면 비교가 안 됨)
var _auto_time := -1.0   ## 자동 그래픽 낮춤용 측정(-1 = 측정 안 함)
var _auto_frames := 0
var _boot_ms := 0   ## 불러오기 단계별 시간(콘솔 [boot] 줄 — 웹은 브라우저 개발자 도구 콘솔에 찍힌다)
## 캐릭터 슬롯(g1.3.13x, 5단계 성장 v2): 사람이 켤 때는 캐릭터 고르기 → (새로면 직업 → 이름) → 저장 지점에서 시작.
## 시험·촬영 도구(auto_graphics = false)와 --class= 바로 시작은 슬롯 없이 '모두 열기' 성장으로 돈다(지금까지와 같음).
var slot := -1               ## 지금 캐릭터의 슬롯(-1 = 저장 안 함)
var _created_at := 0
var stage: HearthStage       ## 캐릭터 고르는 불가(고르는 동안만)
var _save_t := 0.0
const AUTOSAVE_SEC := 60.0
## 이 소식이 오면 바로 저장(레벨 · 지도 옮김 · 귀환 · 등불 · 거점 · 룬 · 기록 = 저장 지점)
const SAVE_EVENTS := [&"level_up", &"map_loaded", &"recall_done", &"lamp_lit", &"hold_freed", &"rune_gained", &"glyph_gained", &"lantern_rune", &"lantern_lit", &"lantern_dim", &"lantern_hang", &"record_read", &"class_changed", &"flag_set", &"quest_paid", &"quest_step", &"home_set", &"loot_pick", &"forged", &"stash_changed", &"bought", &"embers_offered", &"oath_set", &"crafted", &"vault_changed", &"sold", &"kit_gift", &"weapon_changed"]
var hitch := HitchLog.new()   ## 끊김 기록(g1.3.178)
var hand_log := HandLog.new()   ## 누름 기록(g1.3.398, 이 PC 파일로만)
var _changing_gfx := false   ## 그래픽 단계 바꾸는 중(겹쳐 누르기 막음)


func _ready() -> void:
	Settings.load_all()   # 화면을 짓기 전에(밝기·키·피해 숫자)
	display.apply(get_window())
	loading = LoadingScreen.new()
	add_child(loading)
	# 프레임 시간 나눠 보기(HUD 오른쪽 위): 그리기 준비(CPU)·GPU 시간을 엔진이 재게 한다
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	loading.set_progress(0.0)
	_boot()


## 불러오기: 화면부터 띄우고(한 프레임) → 데이터·세계 → 모든 지도 미리 짓기 → 셰이더 미리 굽기 → 시작.
func _boot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_mark("엔진 시작~첫 화면")
	if "--wip" in OS.get_cmdline_user_args():   # 연출 전 기술까지 켜고 보기(GameData._drop_wip)
		GameData.wip_force = true
	data = GameData.load_default()
	if not data.ok():
		_show_fatal("데이터 검사 실패\n" + data.describe_problems())
		return
	for w in data.warnings:
		push_warning("데이터 경고: " + w)

	var arg_class := _class_from_args()
	Growth.open_all_default = not _human_start()   # 사람: 레벨 1 평타만 · 도구: 모두 열기
	world = World.new(data, _seed_from_args(), Prologue.MAP if _human_start() else "")   # 사람: 고르는 불가가 프롤로그 첫 자리에 있다
	if arg_class != "":
		world.set_class(arg_class)   # 시험 도구·바로 시작: --class=hunter|mage|berserker
		world.events.drain()
	clock = FixedClock.new(int(data.num("sim.hz")), int(data.num("sim.max_steps_per_frame")))

	view = WorldView.new()
	add_child(view)
	view.setup(world)

	rig = CameraRig.new()
	add_child(rig)
	rig.setup(data.section("camera"))
	view.camera = rig.camera

	router = InputRouter.new()
	add_child(router)
	Settings.load_all()
	for p in router.setup(rig, Settings.merged_input(data.input)):
		push_warning("키 설정: " + p)

	hud = Hud.new()
	add_child(hud)
	hud.setup(str(data.balance["version"]), STAGE_LABEL, world)
	hud.speech.view = view
	hud.menu.chosen.connect(_on_menu)
	hud.class_select.chosen.connect(_on_class_chosen)
	hud.class_select.closed.connect(func() -> void:
		hud.class_select.close()
		_set_paused(true))   # 직업 변경(일시 정지 메뉴에서 연 것)의 뒤로·Esc = 직업 그대로 일시 정지 메뉴로(QA 15)
	hud.slots.play.connect(_continue)
	hud.slots.begin.connect(_new_character)
	hud.book_requested.connect(func(id: String) -> void:
		hud.window.close()
		if not paused:
			_set_paused(true)
		hud.menu.open_book(id))
	hud.menu_requested.connect(func() -> void:
		if not paused:
			_set_paused(true))
	hud.info = view.graphics.info(get_viewport())
	var adapter := Graphics.adapter()
	hud.set_adapter(adapter)
	print("[boot] 그리는 장치: ", adapter)
	get_viewport().size_changed.connect(func() -> void:
		Display.fit_ui(get_window())
		view.fit_render_scale()
		hud.info = view.graphics.info(get_viewport()))

	sound = SoundDirector.new()
	add_child(sound)
	sound.setup(world, view, hud)

	var probe := WebProbe.new()
	add_child(probe)
	probe.setup(self)

	_mark("데이터·세계·화면 준비")
	var ids: Array = data.section("world").get("maps", [world.map.id])
	await view.prepare_maps(ids, hud.minimap, func(f: float) -> void: loading.set_progress(f * 0.25))
	_mark("지도 짓기")
	sound.refresh_place()
	sound.rebuild_emitters()
	rig.follow(view.focus_point(), 1.0)
	if not skip_warm:
		await view.warmup(func(f: float) -> void: loading.set_progress(0.25 + f * 0.25))   # 나머지 반은 기술·적 미리 그리기(0.5~0.8)와 지도 훑기(0.8~1) — 여기서 끝까지 차면 그 뒤가 멈춘 것처럼 보인다
	_mark("셰이더 미리 그리기 %d" % view.warm_count)
	if _human_start():
		await _rehearse_all()   # 고르면 불러오는 화면 없이 바로 시작하므로 세 직업을 미리
	else:
		await _rehearse()
	# 첫 소식(시작 지도)은 여기서 바로 전한다 — _process가 '처음 가는 지도'로 보고 불러오기를 한 번 더 겹쳐 돌리지 않게
	var first := world.events.drain()
	view.on_events(first)
	hud.on_events(first)
	sound.on_events(first)
	clock.advance(0.0)
	playing = true
	ready_to_play.emit()
	if _human_start():
		hitch.start("심연의 룬 %s · %s · %s" % [str(data.balance["version"]), adapter, view.graphics.info(get_viewport())])
		hand_log.start(str(data.balance["version"]))
		if Graphics.is_integrated():
			_cards = Thread.new()
			_cards.start(Graphics.installed_adapters)
		_open_slots()   # 사람이 켤 때: 캐릭터 고르기(시험 도구는 auto_graphics를 꺼서 건너뜀)
	await loading.finish()   # 캐릭터 고르기가 뜬 다음 걷는다(사이에 야영지가 비치던 것)
	_auto_rearm()


## 사람이 켠 게임인가(시험·촬영 도구·--class= 바로 시작·--open-all이 아님).
func _human_start() -> bool:
	return auto_graphics and _class_from_args() == "" and not OS.get_cmdline_user_args().has("--open-all")


## 캐릭터 고르기 열기(멈춤): 프롤로그 첫 자리의 모닥불(HearthStage) + 이름표·단추(CharacterSlots).
func _open_slots() -> void:
	paused = true
	hud.menu.close()
	hud.window.close()
	stage = HearthStage.new()
	add_child(stage)
	stage.setup(view, rig)
	stage.cue.connect(sound.play)
	stage.open()
	hud.slots.stage = stage
	hud.solo(true)
	hud.slots.open()


func _close_stage() -> void:
	hud.slots.close()
	hud.slots.stage = null
	stage.close()
	stage.queue_free()
	stage = null


## 불가의 내 캐릭터를 눌렀다: 일어서고 어두워진 뒤 저장한 곳으로.
func _continue(i: int) -> void:
	stage.leave(hud.slots.hovered)
	await stage.darkened
	_load_slot(i)


## 찬 슬롯 이어 하기: 직업 → 성장 → 세계(지도·저장 지점·등불·거점·기록).
func _load_slot(i: int) -> void:
	var d := SaveStore.read(i)
	if d.is_empty():
		_close_stage()
		_open_slots()
		return
	var cid := world.player.class_id
	var wk := world.data.weapon()
	SaveStore.apply(world, d)
	world.vault = SaveStore.read_vault((world.data.balance.get("gear", {}) as Dictionary).get("vault", {}))
	world.migrate_vault_v8()
	if world.player.class_id != cid or world.data.weapon() != wk:
		view.rebuild_player()
	slot = i
	_created_at = int((d.get("meta", {}) as Dictionary).get("created_at", 0))
	_start_playing("%s · 레벨 %d" % [world.save_name, world.player.level])


## 새 캐릭터: 고른 직업 · 지은 이름 · 레벨 1 성장. west = 프롤로그부터(불가에서 그대로 이어짐), 아니면 야영지에서.
func _new_character(i: int, cid: String, name: String, west: bool) -> void:
	var seat := hud.slots.hovered
	if cid != world.player.class_id:
		world.set_class(cid)
		view.rebuild_player()
	var g := Growth.new(data.balance.get("growth", {}) as Dictionary, cid)
	g.set_open_all(false)
	world.player.set_growth(g)
	world.vault = SaveStore.read_vault((world.data.balance.get("gear", {}) as Dictionary).get("vault", {}))
	world.migrate_vault_v8()
	world.save_name = name
	slot = i
	_created_at = int(Time.get_unix_time_from_system())
	if west:
		_walk_in(seat)
		return
	stage.leave(seat)
	await stage.darkened
	world.load_map(data.str_of("world.start_map"))
	_save()
	_start_playing("%s · %s" % [name, str(data.class_info().get("name", ""))])


## 고른 인물이 그 자리에서 일어나 프롤로그가 시작된다: 화면을 가리지 않고 카메라가 다가갔다 물러난다.
func _walk_in(seat: int) -> void:
	Prologue.begin(world)
	world.player.place(stage.spot(seat))
	world.player.facing = stage.face(seat)
	world.player.prev_facing = world.player.facing
	var evs := world.events.drain()
	view.on_events(evs)
	hud.on_events(evs)
	sound.on_events(evs)
	view.render(1.0)
	stage.depart(seat)
	await stage.alone
	world.tale.gather()   # 고른 인물만 보이는 사이 길동무 넷이 불가에 와 앉고 선다
	await stage.landed
	rig.snap()
	rig.follow(view.focus_point(), 0.0)
	_close_stage()
	hud.solo(false)
	paused = false
	clock.advance(0.0)
	_save()
	_auto_rearm()


func _start_playing(banner: String) -> void:
	playing = false
	paused = false
	loading.show_now(world.map.name)
	if stage != null:
		_close_stage()
		rig.snap()
		hud.solo(false)
	hud.class_select.close()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.events.drain()
	world.events.push(&"map_loaded", {"id": world.map.id, "name": world.map.name, "depth": world.map.depth, "about": world.map.about})
	await _prepare_map(world.events.drain())
	clock.advance(0.0)
	playing = true
	hud.show_banner(banner, 2)
	_auto_rearm()
	await loading.finish()


## 불러오는 화면 뒤에서 지금 지도를 놀 준비까지: 짓기(처음이면) → 소식 → 셰이더 → 기술·적 → 지도 훑기.
func _prepare_map(events: Array[Dictionary]) -> void:
	view.build_map(world.map.id)
	view.on_events(events)
	hud.on_events(events)
	sound.on_events(events)
	sound.rebuild_emitters()
	_mark("지도 짓기 %s" % world.map.id)
	rig.follow(view.focus_point(), 1.0)
	if skip_warm:
		return
	await view.warmup(func(f: float) -> void: loading.set_progress(f * 0.5))
	_mark("셰이더 미리 그리기 %d" % view.warm_count)
	await _rehearse()


## 이 직업의 기술·모든 적·쓰러짐과 이 지도 곳곳을 불러오는 화면 뒤에서 한 번씩 실제로 그려 둔다(WorldView.rehearse·sweep, g1.3.178).
## 그래픽 단계·직업·지도마다 처음 한 번만. 가리는 화면은 부르는 쪽이 띄운다.
## 웹판은 안 한다: 가벼운 미리보기라 불러오기를 늘리지 않는다.
func _rehearse() -> void:
	if OS.has_feature("web") or skip_warm:
		return
	if view.needs_rehearsal():
		await view.rehearse(func(f: float) -> void: loading.set_progress(0.5 + 0.3 * f))
		_mark("기술·적 미리 그리기")
	await view.sweep(func(f: float) -> void: loading.set_progress(0.8 + 0.2 * f))
	_mark("지도 훑기")


## 세 직업 모두 예행 연습(적·쓰러짐은 첫 직업에서만). 화면 주사율을 기다리지 않게 해 몇 초로 줄인다.
func _rehearse_all() -> void:
	if OS.has_feature("web") or skip_warm:
		return
	var vs := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var ids := data.class_ids()
	var first := world.player.class_id
	for i in ids.size():
		world.set_class(str(ids[i]))
		view.rebuild_player()
		world.events.drain()
		if view.needs_rehearsal():
			var at := 0.5 + 0.3 * float(i) / float(ids.size())
			await view.rehearse(func(f: float) -> void: loading.set_progress(at + 0.1 * f), i == 0)
	world.set_class(first)
	view.rebuild_player()
	world.events.drain()
	_mark("기술·적 미리 그리기(세 직업)")
	await view.sweep(func(f: float) -> void: loading.set_progress(0.8 + 0.2 * f))
	_mark("지도 훑기")
	DisplayServer.window_set_vsync_mode(vs)


## 지금 캐릭터를 슬롯에 저장(슬롯이 없으면 아무것도 안 함).
func _save() -> void:
	if slot < 0 or world == null:
		return
	_save_t = 0.0
	var t0 := Time.get_ticks_usec()
	SaveStore.write_later(slot, SaveStore.pack(world, str(data.balance["version"]), _created_at, _place_name()), world.vault)
	HitchLog.add(&"저장", t0)


## 저장 목록에 보일 자리 이름: 지도 이름 · 구역 이름.
func _place_name() -> String:
	for z: Dictionary in world.map.zones:
		if str(z.get("id", "")) == world.zone_id:
			return "%s · %s" % [world.map.name, str(z.get("name", ""))] if str(z.get("name", "")) != world.map.name else world.map.name
	return world.map.name


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


var _cards: Thread   ## 내장 그래픽으로 켜졌을 때 별도 카드가 있는지 알아보는 실

## 알아보기가 끝났으면 기록하고, 별도 카드가 있는데 못 쓰고 있으면 알린다.
func _check_cards() -> void:
	if _cards == null or _cards.is_alive():
		return
	var names: PackedStringArray = _cards.wait_to_finish()
	_cards = null
	hitch.say("그래픽 장치: " + ", ".join(names))
	var better := Graphics.better_card(names)
	if better != "":
		hud.warn_card(better)


## 장면이 사라질 때(끄기 · 처음 화면으로): 뒤에서 쓰던 저장·끊김 기록을 다 마친다. 남겨 두면 엔진이 꺼지며 비정상 종료한다(g1.3.178 흐름 시험).
func _exit_tree() -> void:
	SaveStore.finish()
	if _cards != null:
		_cards.wait_to_finish()
		_cards = null
	hitch.flush(true)
	hand_log.flush(true)


## 직업 고르기 열기(일시 정지, 메뉴의 「직업 변경」). closable = 뒤로·Esc로 닫을 수 있나.
func _open_class_select(closable: bool) -> void:
	paused = true
	hud.menu.close()
	hud.class_select.open(world.player.class_id, closable)


func _on_class_chosen(cid: String) -> void:
	hud.class_select.close()
	if cid != world.player.class_id:
		world.set_class(cid)
		view.rebuild_player()
		playing = false
		loading.show_now()
		await get_tree().process_frame
		await _rehearse()
		playing = true
		loading.finish()
	paused = false
	clock.advance(0.0)


## 지금 직업의 조작표(Esc 메뉴 「조작」).
func _key_rows() -> Array:
	var pl := world.player
	var rows: Array = []
	var co: Dictionary = data.section("combo")
	var hits: Array = co["hits"]
	var first := str((hits[0] as Dictionary).get("name", "베기"))
	rows.append(["LMB", "%s · 적 누르면 다가가 공격 · 누르고 있으면 %d타" % [first, hits.size()]])
	rows.append(["RMB", "이동 · 누르고 있으면 따라 걷기"])
	for pair: Array in [["Q", &"skill_q"], ["W", &"skill_w"], ["E", &"skill_e"], ["R", &"skill_r"], ["F", &"ult"]]:
		var def: Dictionary = pl.skills.get(pair[1], {})
		var t := str(def.get("name", "-"))
		if float(def.get("cost", 0.0)) > 0.0:
			t += " · 룬빛 %d" % int(def["cost"])
		t += " · 대기 %s초" % str(snappedf(float(def.get("cd", 0.0)), 0.1))
		rows.append([pair[0], t])
	var da: Dictionary = data.section("dash")
	rows.append(["Space", "%s · 무적 %s초 · 대기 %s초 · 스킬 중에도 끊고 피함" % [ActionBar.dodge_name(pl.class_id), str(da["iframe"]), str(da["cd"])]])
	rows.append(["1", "숨등"])
	rows.append(["Shift", "제자리 공격"])
	rows.append(["Tab · M", "큰 지도"])
	rows.append(["F3 · F4", "프레임 표시 · 그래픽 단계"])
	return rows


func _class_from_args() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--class="):
			return arg.substr(8)
	return ""


## 불러오기 단계 시간을 콘솔에 남긴다(엔진 시작부터 잰 시각 + 이 단계 걸린 시간).
func _mark(label: String) -> void:
	var now := Time.get_ticks_msec()
	print("[boot] %6d ms (+%5d) %s" % [now, now - _boot_ms, label])
	_boot_ms = now


func _process(delta: float) -> void:
	_check_cards()
	if world == null or view == null or hud == null:
		return
	var ts := Time.get_ticks_usec()
	if sound != null:
		sound.tick(delta, paused or not playing)
	if not playing:
		hitch.skip()
		view.render(1.0)
		return
	if paused:
		hitch.skip()
		view.render(clock.alpha)
		if stage != null:
			stage.tick(delta)
			return
		hud.tick(delta)
		return
	hitch.main_begin(ts)
	hitch.frame(get_viewport().get_viewport_rid(), "%s/%s%s" % [world.map.id, world.zone_id, " 싸움" if hud.target.engaged() else ""])
	HitchLog.add(&"소리", ts)
	var t0 := Time.get_ticks_usec()
	var cmd := router.sample()
	if router.lost_focus:
		router.lost_focus = false
		world.player.attack_target = -1   # 창을 벗어났다 돌아오면 쫓던 적·걷던 길을 버린다(g1.3.193)
		world.player.stop()
		world.inter.want = -1
	if router.override_cmd == null:
		# g1.3.166: 마우스가 창·단추 위면 그 밑 적·상호작용을 집지 않는다(창 위 = 창 기능만, 지적 10번)
		var hov := get_viewport().gui_get_hovered_control()
		var over_ui := hov != null and hov.mouse_filter == Control.MOUSE_FILTER_STOP
		view.hovered_id = -1 if over_ui else view.pick_enemy(get_viewport().get_mouse_position())   # 큰 지도는 겹쳐 보기라 펴 둔 채로도 싸운다
		cmd.target_id = view.hovered_id
		hud.target.hover_id = view.hovered_id
		# 탐험 상호작용(g1.3.126): 커서 아래 적이 없을 때만 그릇·비석·잔해를 집는다(좌클릭 = 다가가 손 쓰기·부수기)
		# 바닥 장비: 적 다음으로 먼저 — 이름표를 누르면 다가가 줍는다
		view.hovered_loot = view.pick_loot(get_viewport().get_mouse_position()) if view.hovered_id < 0 and not over_ui else -1
		cmd.loot_id = view.hovered_loot
		view.hovered_use = view.pick_interact(get_viewport().get_mouse_position()) if view.hovered_id < 0 and view.hovered_loot < 0 and not over_ui else -1
		cmd.use_id = view.hovered_use
		_flash_presses(cmd)
	HitchLog.add(&"집기", t0)
	var t1 := Time.get_ticks_usec()
	var steps := clock.advance(delta)
	if steps > 0 and router.override_cmd == null:
		hand_log.take(world, cmd)
	world.hold_travel = true
	for i in steps:
		world.step(cmd)
		cmd.clear_presses()
		if world.travel_waiting():
			break
	HitchLog.add(&"규칙", t1)
	if steps > 0:
		router.consume()
	if world.travel_waiting():
		_travel()
		return
	var events := world.events.drain()
	if not events.is_empty():
		var unbuilt := _unbuilt_map(events)
		if unbuilt != "":
			_enter_new_map(unbuilt, events)   # 처음 가는 지도: 불러오는 화면 뒤에서 짓고 이어서 진행
			return
		for e in events:
			if e["kind"] == &"weapon_changed":   # 무기를 바꿔 쥐면 주인공 몸(무기 모양)을 다시 그림
				view.rebuild_player()
				break
		var t2 := Time.get_ticks_usec()
		view.on_events(events)
		HitchLog.add(&"소식 그림", t2)
		t2 = Time.get_ticks_usec()
		hud.on_events(events)
		HitchLog.add(&"소식 글자", t2)
		t2 = Time.get_ticks_usec()
		sound.on_events(events)
		HitchLog.add(&"소리", t2)
		for e in events:
			if SAVE_EVENTS.has(e["kind"]):
				_save()
				break
	if SaveStore.failed:
		SaveStore.failed = false
		hud.warn_save()
	_save_t += delta
	if _save_t >= AUTOSAVE_SEC:
		_save()
	var t3 := Time.get_ticks_usec()
	view.render(clock.alpha)
	view.look_ahead(hud.minimap)
	HitchLog.add(&"화면", t3)
	rig.shake(view.take_shake() * Settings.shake)
	rig.follow(view.focus_point(), delta)
	t3 = Time.get_ticks_usec()
	hud.tick(delta)
	HitchLog.add(&"창", t3)
	_auto_check(delta)
	hud.add_script_time(Time.get_ticks_usec() - t0)
	hitch.main_done()


## 소식 중 아직 3D 그림이 없거나 훑어 두지 않은(셰이더 준비 안 된) 지도로 바뀐 것이 있으면 그 id.
func _unbuilt_map(events: Array[Dictionary]) -> String:
	for e in events:
		if e["kind"] == &"map_loaded" and not (view.has_map(str(e["id"])) and (bool(e.get("walked", false)) or view.is_swept(str(e["id"])))):
			return str(e["id"])
	return ""


## 문·계단·귀환으로 다른 지도에 넘어가기(g1.3.399, 성훈 님 12-23 「다른 맵으로 넘어갈때 로딩을 살짝 넣어서 부드럽게」).
## 짧은 불러오는 화면을 먼저 띄우고 그 뒤에서 길 격자·적 놓기·지도·둘레 적의 몸·이웃한 들판 장까지 준비한 다음 연다.
## 처음 가는 지도는 셰이더 준비까지(_prepare_map), 가 본 지도는 보통 1초 안팎.
func _travel() -> void:
	playing = false
	await loading.cover()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.go_through()
	loading.show_now(world.map.name)
	var events := world.events.drain()
	if _unbuilt_map(events) != "":
		_mark("지도 바뀜 → %s" % world.map.id)
		await _prepare_map(events)
	else:
		view.on_events(events)
		hud.on_events(events)
		sound.on_events(events)
		rig.follow(view.focus_point(), 1.0)
	await _settle()
	_save()
	clock.advance(0.0)
	playing = true
	_auto_rearm()
	await loading.finish()


const SETTLE_MAX := 1.5   ## 준비가 길어져도 이보다 오래 붙들지 않는다(초)

## 가린 채로 둘레 적의 몸과 이웃한 장을 짓고, 장 길이가 고르게 될 때까지 잠깐 기다린다.
func _settle() -> void:
	var t0 := Time.get_ticks_msec()
	var calm := 0
	view.hurry_ahead()
	while calm < 3 and float(Time.get_ticks_msec() - t0) < SETTLE_MAX * 1000.0:
		var f0 := Time.get_ticks_usec()
		view.look_ahead(hud.minimap)
		await get_tree().process_frame
		var ms := float(Time.get_ticks_usec() - f0) / 1000.0
		calm = calm + 1 if ms < maxf(34.0, hitch.median * 1.5) and not view.ahead.busy() else 0
		loading.set_progress(clampf(float(Time.get_ticks_msec() - t0) / 600.0, 0.6, 1.0))


## 처음 들어가는 지도(던전 등): 불러오는 화면을 띄운 뒤 짓고 → 새 셰이더 조합만 미리 그리고 → 이어서 진행.
## 규칙 세계는 그동안 멈춰 있다(playing = false).
func _enter_new_map(id: String, events: Array[Dictionary]) -> void:
	playing = false
	loading.show_now(world.map.name)
	_mark("지도 바뀜 → %s" % id)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw   # 불러오는 화면이 실제로 그려진 다음 짓는다
	await _prepare_map(events)
	_save()   # 지도 옮김 = 저장 지점(이 소식은 _process의 저장을 거치지 않는다)
	clock.advance(0.0)
	playing = true
	_auto_rearm()
	await loading.finish()


## 평균 fps를 처음부터 다시 잰다(지도에 새로 들어설 때마다 — 야영지에서 괜찮아도 들판·던전에서 느릴 수 있다).
func _auto_rearm() -> void:
	_auto_time = 0.0 if auto_graphics and (not view.graphics.chosen or view.graphics.level == Graphics.LOWEST) else -1.0
	_auto_frames = 0


## 시작 뒤 몇 초 평균 fps가 낮으면 그래픽을 한 단계 내린다(사람이 F4로 고른 적이 없을 때만).
func _auto_check(delta: float) -> void:
	if _auto_time < 0.0 or paused or (slot < 0 and _human_start()):   # 캐릭터 고르는 화면·멈춘 동안은 재지 않는다(g1.3.197 — 예전엔 고르는 화면에서 재고 끝냈다)
		return
	_auto_time += delta
	_auto_frames += 1
	if _auto_time < Graphics.AUTO_SAMPLE_SEC:
		return
	var avg := _auto_frames / _auto_time
	_auto_time = 0.0
	_auto_frames = 0
	if view.graphics.squeeze_more(avg):   # 최하: 가리는 화면 없이 3D 해상도만 한 칸 줄이고 다시 잰다
		view.fit_render_scale()
		hud.info = view.graphics.info(get_viewport())
		return
	if not view.graphics.should_lower(avg):
		_auto_time = -1.0
		return
	_change_graphics(true, "fps %d → " % roundi(avg))


## 행동 칸 누름 번쩍(눌렀다는 손맛).
func _flash_presses(cmd: PlayerCmd) -> void:
	if cmd.attack_pressed:
		hud.bar.pressed("slash")
	if cmd.move_pressed:
		hud.bar.pressed("move")
	if cmd.pressed(&"dash"):
		hud.bar.pressed("dash")
	if cmd.pressed(&"flask"):
		hud.bar.pressed("flask")
	for k: StringName in Player.SKILL_KEYS:
		if cmd.pressed(k):
			hud.bar.pressed(str(k))


func _input(event: InputEvent) -> void:
	# 메뉴·큰 지도 키는 화면 위 조각(미니맵·메뉴)이 먼저 먹기 전에 받는다
	if hud == null or not playing or event.is_echo():
		return
	# 큰 지도가 펴져 있으면 마우스(끌기·휠)는 지도가 먼저 받는다(g1.3.103)
	if not paused and hud.world_map.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if hud.slots.visible:   # 캐릭터 고르기·이름 짓기: 게임 키를 받지 않음(누르기·숫자 키·글자는 CharacterSlots)
		return
	if hud.class_select.visible:   # 직업 고르기: Esc는 바꾸기로 열었을 때만 닫음(숫자 키·누르기는 ClassSelect)
		if event.is_action_pressed(&"pause"):
			if hud.class_select.can_close:
				hud.class_select.closed.emit()   # 닫기 뒤 할 일(게임으로 · 새 캐릭터면 캐릭터 고르기로)은 한곳에서
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause"):
		if paused and hud.menu.back():
			pass   # 메뉴 안 창(설정·조작·확인 창·키 기다림)부터 닫는다(7단계 기준서 7장 3)
		elif not paused and hud.dismiss_notice():
			pass   # 상호작용 알림·기록 창부터 닫는다(g1.3.166, 지적 8번)
		elif hud.talk.visible and not paused:
			world.end_talk("esc")   # 말 거는 창이 먼저 닫힌다(NPC 상호작용 기준서 v1)
		elif hud.window.visible and not paused:
			hud.window.close()
		elif hud.world_map.visible and hud.world_map.is_full() and not paused:
			hud.world_map.close()   # 전체 지도(M)만 닫는다 — 겹친 지도(Tab)는 펴 둔 채 바로 일시 정지(QA 17)
		else:
			_set_paused(not paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"map") and not paused:
		hud.world_map.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"big_map") and not paused:
		hud.world_map.toggle_full()
		get_viewport().set_input_as_handled()
	elif not paused:
		for pair: Array in [[&"char_panel", "char"], [&"bag", "bag"], [&"skill_panel", "skills"]]:
			if event.is_action_pressed(pair[0] as StringName):
				if str(pair[1]) == "char" and hud.talk.visible:
					world.end_talk("panel")   # 같은 왼쪽 자리
				hud.window.open(str(pair[1]))
				get_viewport().set_input_as_handled()


func _set_paused(on: bool) -> void:
	paused = on
	if on:
		hud.menu.class_label = str(data.class_info().get("name", ""))
		_menu_values()
		if hud.window.mode != "":   # 메뉴 뒤로 짐·캐릭터 창이 흐리게 비치지 않게(12-23)
			hud.window.close()
		hud.menu.open()
	else:
		hud.menu.close()
		clock.advance(0.0)


func _on_menu(action: String) -> void:
	if action.begins_with("open:"):   # 룬 고리에서 돌을 누름 → 메뉴 닫고 그 창(읽는 창은 메뉴 안에서, 멈춘 채)
		if GameMenu.BOOK_IDS.has(action.substr(5)):
			hud.menu.open_book(action.substr(5))
			return
		_set_paused(false)
		hud.open_from_menu(action.substr(5))
		return
	match action:
		"resume":
			_set_paused(false)
		"graphics":
			# g1.3.131: 설정 창 안에서 바꾸므로 메뉴는 열어 둔다
			_auto_time = -1.0
			await _change_graphics(false, "", view.graphics.stepped(hud.menu.last_step))
			_menu_values()
		"fps":
			hud.set_fps_mode(hud.menu.fps_mode)
		"brightness":
			view.apply_brightness()
		"window":
			display.step_mode(hud.menu.last_step)
			display.apply(get_window())
			_menu_values()
		"resolution":
			display.step_size(hud.menu.last_step)
			display.apply(get_window())
			_menu_values()
		"sound":
			sound.apply_volumes()
		"recall":
			_set_paused(false)
			router.press(&"recall")
		"class":
			if world.map.id == data.str_of("world.start_map"):
				_open_class_select(true)
			else:
				_set_paused(false)
				hud.show_banner("직업 변경 · 잿불 야영지에서만", 1)
		"restart", "slots":
			_save()
			get_tree().reload_current_scene()   # 처음 화면(캐릭터 고르기)으로 — 판 초기화 없음, 저장한 곳에서 이어 함
		"quit":
			_save()
			get_tree().quit()


## 일시 정지 메뉴 값(설정 › 화면 줄 오른쪽 글)을 지금 상태로.
func _menu_values() -> void:
	var m := hud.menu
	m.graphics_label = view.graphics.label()
	m.fps_mode = hud.fps_mode()
	m.window_label = display.mode_label() if Display.enabled() else "브라우저"
	m.size_label = display.size_label() if Display.enabled() else "브라우저"
	m.disabled = {"window": not Display.enabled(), "resolution": not Display.enabled() or display.mode == 1}
	m.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if hud == null:
		return
	if playing and not paused and event.is_action_pressed(&"zoom_in"):
		rig.zoom_by(-1)
	elif playing and not paused and event.is_action_pressed(&"zoom_out"):
		rig.zoom_by(1)
	elif event.is_action_pressed(&"fps"):
		hud.toggle_fps()
		hud.menu.fps_mode = hud.fps_mode()   # 메뉴 「프레임 표시」 값도 같이(QA 10)
		hud.menu.queue_redraw()
	elif event.is_action_pressed(&"graphics") and playing:
		_auto_time = -1.0
		await _change_graphics(false, "")
		if paused and hud.menu.visible:
			_menu_values()


## 그래픽 단계를 바꾸면 그림자 방식이 달라져 셰이더 조합이 새로 생긴다 → 잠깐 가리고 다시 미리 굽는다.
## auto = 자동 낮춤(한 단계 아래로, 저장 안 함, 다시 잰다). to_level = 설정 쪽에서 고른 단계(-1 = F4 다음 단계).
## g1.3.174(QA 11 「하→중에서 한참 멈췄다 넘어감, 렉인 줄」): 가리는 화면을 먼저 실제로 그린 뒤 바꾼다(전에는 같은 프레임에
## 단계를 바꿔 그림자 지도·셰이더 굽기가 화면을 붙잡아, 가리는 화면도 안 뜬 채 몇 초 멈춘 것처럼 보였다) + 무엇을 하는지 글로.
func _change_graphics(auto: bool, prefix: String, to_level: int = -1) -> void:
	if _changing_gfx:
		return
	_changing_gfx = true
	playing = false
	var from := str(Graphics.LEVELS[view.graphics.level])
	var to_i := view.graphics.below() if auto else (to_level if to_level >= 0 else view.graphics.stepped(1))
	var head := "그래픽 단계 %s → %s" % [from, str(Graphics.LEVELS[to_i])]
	loading.show_now(head)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw   # 가리는 화면이 실제로 그려진 다음 바꾼다
	var label := view.lower_graphics() if auto else view.set_graphics(to_i)
	await view.warmup(func(f: float) -> void: loading.set_progress(f))
	if stage != null:
		await _rehearse_all()
	else:
		await _rehearse()
	playing = true
	_changing_gfx = false
	if hud.menu.visible:
		_menu_values()   # 가리는 화면이 걷히기 전에 메뉴 값도 새 단계로
	clock.advance(0.0)
	await loading.finish()
	hud.info = view.graphics.info(get_viewport())
	hud.show_banner(prefix + label + (" · 자동 · F4 변경" if auto else ""))
	if auto:
		_auto_time = 0.0


func _seed_from_args() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return arg.substr(7).to_int()
	return randi()


func _show_fatal(message: String) -> void:
	push_error(message)
	var layer := CanvasLayer.new()
	var label := Label.new()
	label.text = message
	label.position = Vector2(24, 24)
	label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	layer.add_child(label)
	add_child(layer)
