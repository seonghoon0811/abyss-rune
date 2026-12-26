extends SceneTree
## 퀘스트 표시·말풍선·할 일·빛길·지도 찍기(g1.3.275). 1막 첫 이야기를 차례로 지나가며 찍는다.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     --rendering-driver vulkan -s res://tests/quest_shots.gd -- --out=/tmp/quest [--only=start,meet]

const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "/tmp/quest"
var _only: PackedStringArray = []
var _abbey := false   ## --abbey = q_m03b 「마지막 등불지기」만
var _vault := false   ## --vault = q_m04b 「허가할 자가 남지 않았다」만
var _crypt := false   ## --crypt = q_m04 「안에서 잠근 문」만
var _beacon := false  ## --beacon = q_m02b 「대답하는 불」만
var _favors := false  ## --favors = 1막 부탁 아홉만
var _chain := false   ## --chain = q_m03 「사슬 끊는 소리」만
var _main: Node
var w: World
var view: WorldView
var hud: Hud


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg == "--abbey":
			_abbey = true
		elif arg == "--vault":
			_vault = true
		elif arg == "--crypt":
			_crypt = true
		elif arg == "--beacon":
			_beacon = true
		elif arg == "--favors":
			_favors = true
		elif arg == "--chain":
			_chain = true
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


## 규칙만 빨리 돌리고(그리지 않음) 소식은 화면에 그대로 넘긴다 — 소프트웨어 그리기에서도 몇 분 안에 끝나게.
func _wait(sec: float) -> void:
	var cmd := PlayerCmd.new()
	var full := w.player.hp_max
	for i in int(sec / w.dt):
		w.player.hp_max = 1.0e6
		w.player.hp = 1.0e6   # 보스 앞에서 쓰러져 처음 자리로 돌아가지 않게
		w.step(cmd)
		if i % 4 == 0:
			_give()
	w.player.hp_max = full
	w.player.hp = full
	_give()
	view.map_view.call("_tick_walks", view.player_view.position, sec)


func _give() -> void:
	var evs := w.events.drain()
	view.on_events(evs)
	hud.on_events(evs)


func _settle() -> void:
	for i in 3:
		await process_frame
	(_main.get("rig") as CameraRig).follow(view.focus_point(), 5.0)
	hud.speech.tick(1.0)
	hud.call("_dodge_marks", 1.0)
	if _favors:
		(hud.get("_about") as Control).modulate.a = 0.0
	if _beacon or _favors:
		(hud.get("_banner") as Control).modulate.a = 0.0   # 자리를 옮겨 다니며 찍느라 남은 구역 이름


func _shot(name: String) -> void:
	if not _only.is_empty() and not name.get_slice("_", 1) in _only:
		return
	await _settle()
	hud._banner_queue.clear()   # 지역 이름 띠와 설명 줄이 말하는 사람을 덮지 않게
	hud._banner_t = 0.0
	hud._about_t = 0.0
	RenderingServer.render_loop_enabled = true   # 기다리는 동안은 그리지 않는다(소프트웨어 그리기가 느림)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false
	if view.map_view == null or view.map_view.map.id != w.map.id or not view.map_view.visible:   # 빈 화면을 찍은 것을 글로도 알린다
		print("검사 실패: ", name, " 규칙의 지도 ", w.map.id, " 그림의 지도 ", view.map_view.map.id if view.map_view != null else "없음", " 보임 ", view.map_view.visible if view.map_view != null else false)
	print(Time.get_ticks_msec() / 1000, "초 캡처 ", name, " 할 일=", w.quests.todo(), " 장면=", w.quests.scene, " 우두머리=",
		w.enemies.filter(func(e: Enemy) -> bool: return e.alive and e.rank == "boss").map(func(e: Enemy) -> String: return "%s %s" % [e.kind, e.pos]), " 나=", w.player.pos, " 곁=", _beside())


## 곁의 사람과 화면에 보이는지(말풍선만 뜨고 몸이 없는 장면을 글로도 찾게)
func _beside() -> Array:
	var out := []
	var mv := view.map_view
	for i in mv.npcs.size():
		var p := mv.npcs[i].position
		if Vector2(p.x, p.z).distance_to(w.player.pos) < 14.0:
			out.append("%s %.0f,%.0f%s" % [mv._npc_name[i], p.x, p.z, "" if mv.npcs[i].is_visible_in_tree() else " 안 보임(규칙 %s, 그림 %s)" % [w.shown(mv._npc_src[i]), mv._npc_on[i]]])
	return out


func _put(at: Vector2, face := Vector2.INF) -> void:
	w.player.place(w.nav.nearest_walkable(at, 5.0))
	if face != Vector2.INF:
		w.player.face_to(face)


## 말하는 사람이 지역 이름 띠와 말풍선에 가리지 않게 화면에서 나란히 선다. 그 자리가 막혔으면 표에 적은 자리.
func _aside(at: Vector2, dx: float, dy: float) -> Vector2:
	if dx <= 0.0 or dy <= 0.0 or dx > 10.0:   # 표에서 일부러 정한 쪽, 멀리서 보는 자리
		return Vector2(dx, dy)
	var d := clampf((dx + dy) * 0.36, 1.5, 3.4)
	for v: Vector2 in [Vector2(d, -d), Vector2(-d, d)]:
		if w.nav.nearest_walkable(at + v, 5.0).distance_to(at + v) < 0.7:
			return v
	return Vector2(dx, dy)


func _until(ok: Callable) -> void:
	for i in 400:
		if bool(ok.call()):
			break
		await _wait(0.5)


func _line(id: String, n: int) -> void:
	await _until(func() -> bool: return w.quests.scene == id and w.quests.line_i >= n)
	await _wait(0.4)


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	w = _main.get("world")
	view = _main.get("view")
	hud = _main.get("hud")
	w.spawn_enabled = false
	w.enemies.clear()
	view.call("_clear_enemy_views")
	(_main.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var q := w.quests
	RenderingServer.render_loop_enabled = false
	q.set("_map_id", w.map.id)
	if _abbey:
		await _run_abbey()
		return
	if _vault:
		await _run_vault()
		return
	if _crypt:
		await _run_crypt()
		return
	if _favors:
		await _run_favors()
		return
	if _beacon:
		await _run_beacon()
		return
	if _chain:
		await _run_chain()
		return
	q.set("_map_t", -30.0)   # 첫 말을 미뤄 느낌표를 먼저 찍는다
	_put(q.spot("sera") + Vector2(3.6, 2.6), q.spot("sera"))
	await _settle()
	await _shot("01_new")
	q.set("_map_t", 2.0)
	await _line("m01_start", 0)
	await _shot("02_talk")
	await _until(func() -> bool: return q.scene == "")
	await _wait(1.6)
	await _shot("03_trail")
	_put(q.spot("lamp_post") + Vector2(-3.4, 0.6), q.spot("lamp_post"))
	await _line("m01_meet", 0)
	await _shot("04_meet")
	_put(q.spot("lamp_post") + Vector2(-0.6, 1.0), q.spot("lamp_post"))
	await _until(func() -> bool: return w.flags.has("q_m01.1"))
	await _line("m01_lit", 0)
	await _shot("05_lit")
	await _line("m01_lit", 3)
	await _shot("06_kinan")
	await _until(func() -> bool: return w.flags.has("m01_go"))
	await _wait(1.8)
	await _shot("07_walk")
	await _wait(20.0)
	q.set("_map_t", -60.0)
	_put(q.spot("sera") + Vector2(3.6, 2.6), q.spot("sera"))
	await _settle()
	await _shot("08_ready")
	q.set("_map_t", 2.0)
	_put(q.spot("gatekeeper") + Vector2(1.5, 2.6), q.spot("gatekeeper"))
	await _line("m01_gate", 0)
	await _shot("09_gate")
	await _until(func() -> bool: return q.scene == "")
	_put(q.spot("sera") + Vector2(2.4, 1.4), q.spot("sera"))
	await _line("m01_fire", 5)
	await _shot("10_fire")
	await _until(func() -> bool: return w.flags.has("q_m01"))
	q.set("_map_t", -30.0)
	_put(q.spot("gatekeeper") + Vector2(-0.6, 3.6), q.spot("gatekeeper"))
	await _settle()
	await _shot("11_next")
	_put(q.spot("arin") + Vector2(2.6, 1.6), q.spot("arin"))
	await _wait(0.3)
	await _shot("12_favor")
	_put(Vector2(-6.0, -13.0))
	await _settle()
	hud.world_map.toggle()
	await _shot("13_map")
	quit(0)


## 둘레 far m 안의 이 무리만 남긴다(다른 무리가 끼어들면 이야기가 멈춘다).
func _keep(ok: Callable) -> void:
	for e: Enemy in w.enemies.duplicate():
		if not bool(ok.call(e)):
			w.enemies.erase(e)
			w.active.erase(e)


## 읽은 글을 접는다(찍는 동안은 화면 시계가 안 흘러 저절로 닫히지 않는다).
func _close_note() -> void:
	hud.set("_rec_t", 0.0)
	(hud.get("_rec") as Control).visible = false


## q_m02b: 문 → 방앗간·비석·수레 → 등진 병사 열 → 무덤 → 일지 → 오르반 → 불 둘 → 문지기가 온다 → 넷째 줄.
func _run_beacon() -> void:
	var q := w.quests
	for id: String in ["q_m01", "q_m02"]:
		q.call("_mark_done", id, true)
	q.call("_next")
	view.map_view.apply_holds(w)
	q.set("_map_t", 2.0)
	_put(q.spot("gatekeeper") + Vector2(1.5, 2.6), q.spot("gatekeeper"))
	await _line("m02b_gate", 0)
	await _shot("01_gate")
	await _until(func() -> bool: return w.flags.has("m02b_ask"))
	for s: Array in [["w_rem_mill", "m02b_mill", 0, "02_mill"], ["w_rem_bridge", "m02b_bridge", 1, "03_bridge"], ["w_rem_grave", "m02b_graves", 1, "04_graves"]]:
		_put(q.spot(str(s[0])) + (Vector2(-2.4, 2.4) if str(s[0]) != "w_rem_grave" else Vector2(-6.0, -5.0)), q.spot(str(s[0])))
		await _line(str(s[1]), int(s[2]))
		await _shot(str(s[3]))
		await _until(func() -> bool: return q.scene == "")
	w.inter.finish_for_test(w, "w_stele_king")
	_put(q.spot("w_stele_king") + Vector2(1.6, 2.0), q.spot("w_stele_king"))
	await _wait(0.4)
	await _shot("05_stele")
	_close_note()
	w.inter.finish_for_test(w, "w_rem_beacon")
	_put(q.spot("w_rem_beacon") + Vector2(-2.0, 2.2), q.spot("w_rem_beacon"))
	await _line("m02b_log", 0)
	await _shot("06_log")
	_close_note()
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	w.spawn_enabled = true
	w.call("_spawn_enemies")
	_keep(func(e: Enemy) -> bool: return bool((w._pack_specs.get(e.pack, {}) as Dictionary).get("still", false)) or str((w._pack_specs.get(e.pack, {}) as Dictionary).get("flag", "")) == "orban")
	w.auto_on = false   # 다섯 걸음 안이면 자동 기술이 먼저 깨운다. 서 있는 줄을 찍으려고 끈다
	_put(q.spot("w_watchdead") + Vector2(-3.0, 7.0), q.spot("w_watchdead"))
	await _line("m02b_watch", 1)
	await _shot("07_watch")
	await _until(func() -> bool: return q.scene == "")
	var o: Enemy = w.enemies.filter(func(e: Enemy) -> bool: return e.named_id == "orban")[0]
	w.auto_on = true
	_put(o.pos + Vector2(-5.0, 3.0), o.pos)
	for i in 900:
		w.step(PlayerCmd.new())
		_give()
		if (o.barked & 4) != 0 and o.state_t > 1.2:
			break
	await _shot("08_three")
	o.hp = o.hp_max * 0.38
	for i in 900:
		w.step(PlayerCmd.new())
		_give()
		if w.enemies.any(func(e: Enemy) -> bool: return e.bowed()):
			break
	await _shot("09_two")
	o.hp = 0.0
	o.drop_dead()
	w.call("_on_kill", o, Vector2.RIGHT)
	w.free_hold_for_test("w_post")
	await _line("m02b_orban", 1)
	await _shot("10_orban")
	await _until(func() -> bool: return q.scene == "")
	_put(q.spot("lamp_fort") + Vector2(1.6, 2.2), q.spot("lamp_fort"))
	await _line("m02b_two", 0)
	await _shot("11_two")
	await _line("m02b_haron", 0)
	await _wait(3.0)
	await _shot("12_haron")
	await _line("m02b_haron", 8)
	await _shot("13_told")
	await _line("m02b_haron", 10)
	await _shot("14_stranded")
	await _until(func() -> bool: return w.flags.has("q_m02b"))
	_put(q.spot("w_fourth") + Vector2(-4.2, -2.6), Vector2(522.0, -139.4))
	await _line("m02b_fourth", 1)
	await _shot("15_fourth")
	quit(0)


## 1막 부탁 아홉: [지도, 장면 이름, 켜 둘 조건, 기다릴 줄, 서는 자리(그 사람·물건에서), 그림 이름]. 줄이 -1이면 물건을 살핀 글.
const FAVOR_SHOTS := [
	["ash_01", "w_rem_seed", [], -1, [-2.2, 1.8], "01_seed"],
	["ash_01", "w_stele_plenty", [], -1, [-2.0, 2.2], "02_plenty"],
	["ash_01", "s01_share", ["item_seed"], 7, [2.4, 1.6], "03_share"],
	["ash_01", "", ["q_s01", "later:q_s01"], 0, [], "04_sprout"],
	["ash_01", "s08_ask", ["q_m02b"], 2, [-2.6, 1.8], "05_wall"],
	["ash_01", "s08_hinge", ["q_m02b", "s08_ask", "item_bolt"], 4, [-2.6, 1.8], "06_hinge"],
	["ash_01", "s07_ask", ["q_s08"], 1, [2.4, 2.0], "07_iron"],
	["ash_01", "s07_pipe", ["item_chain", "cage_dig", "s07_ask"], 4, [2.4, 2.0], "08_pipe"],
	["ash_01", "s06_ask", ["q_m04", "q_s07"], 4, [2.4, 2.0], "09_desk"],
	["ash_01", "s06_glass", ["elda_down", "s06_ask"], 2, [2.4, 2.0], "10_glass"],
	["ash_01", "s10_ask", ["q_s06a"], 0, [2.0, 2.2], "11_debt"],
	["ash_01", "s10_paid", ["s10_ask", "s10_sound"], 2, [2.0, 2.2], "12_paid"],
	["ash_08", "f_rem3", [], -1, [-2.2, 2.0], "13_shoe"],
	["under_01", "s02_shoe", ["item_shoe"], 5, [2.6, 1.4], "14_nian"],
	["under_01", "s21_ask", [], 3, [2.4, 2.2], "15_edina"],
	["under_01", "s21_point", ["s21_ask", "q_s21_ready"], 2, [2.4, 2.2], "16_point"],
	["ash_02", "s03_ask", [], 3, [2.2, 2.2], "17_arin"],
	["ash_05", "b_rem_braz", ["s03_ask"], -1, [-2.2, 2.0], "18_plate"],
	["ash_02", "s03_tamu", ["s03_ask", "item_plate", "q_s03"], 3, [2.4, 1.6], "19_tamu"],
	["ash_02", "s03_kinan", ["s03_told", "later:s03_told"], 1, [1.0, 2.6], "20_kinan"],
	["ash_03", "s22_case", ["item_dispatch"], 3, [2.4, 2.4], "21_kael"],
	["ash_04", "c_rem_room", [], -1, [-2.0, 2.4], "22_room"],
	["ash_07", "s_rem_ore", [], -1, [-2.2, 2.0], "23_miner"],
	["ash_06", "s07_cage", [], 2, [-2.6, 2.4], "24_cage"],
	["dungeon_01", "s10_hear", ["q_m04", "s10_ask", "s10_sound"], 0, [-2.4, 1.6], "25_altar"],
	["ash_01", "l01_ask", ["pro_done", "pro_woke", "q_m04"], 4, [-1.3, 0.9], "26_levyask"],
	["ash_06", "l01_board", ["item_levy_board"], 0, [5.0, -0.4], "27_levyboard"],
	["ash_01", "l01_tell", [], 3, [-1.3, 0.9], "28_levytell"],
	["ash_07", "l02_ask", ["q_l01", "w_lost_guard"], 3, [-1.5, 1.4], "32_convoyask"],
	["ash_07", "l02_free", ["l02_ask", "l02_won", "cage_convoy_a", "cage_convoy_b"], 2, [-1.0, -2.0], "33_convoyfree"],
	["ash_02", "l03_ask", ["q_m03b", "q_l01", "monastery_01/m_pilgrim_cage"], 2, [-1.5, 1.3], "35_yardask"],
	["monastery_01", "l03_free", ["l03_ask", "l03_won", "item_levy_draw", "cage_yard_a", "cage_yard_b"], 3, [-1.6, 0.6], "36_yardfree"],
	["ash_01", "l04_ask", ["q_l02", "pro_woke"], 5, [-1.3, 0.9], "38_priceask"],
	["bulwark_01", "l04_meet", ["l04_ask", "l04_sien"], 3, [-2.6, 1.6], "39_pricemeet"],
	["bulwark_01", "l04_gale", ["l04_ask", "l04_won", "item_levy_ledger", "item_rune_crate", "l04_pen_a", "l04_pen_b"], 3, [-1.4, 1.2], "40_pricegale"],
	["ash_01", "l04_home", ["pro_woke", "q_l04", "later:q_l04"], 2, [-1.3, 0.9], "41_pricehome"],
	# 2막 광산(q_m05b · q_s04 · q_s11a)
	["ash_01", "m05b_ask", ["pro_woke", "z8", "z9", "q_m04b"], 2, [-1.5, 1.2], "43_mineask"],
	["dungeon_02", "m05b_out", ["m05b_ask", "m05b_third"], 3, [-3.4, 0.6], "44_mineout"],
	["dungeon_02_f2", "m05b_down", ["m05b_mork", "rub_vein"], 0, [1.8, 1.4], "45_minevein"],
	["ash_01", "m05b_four", ["pro_woke", "z8", "z9", "q_m05b"], 0, [-1.5, 1.2], "46_minefour"],
	["ash_01", "m05b_dan", ["item_bottle"], 3, [-1.5, 1.2], "47_minedan"],
	["ash_01", "s04_tell", ["m05b_told", "s04_ask", "s04_tol", "s04_three"], 2, [-1.5, 1.2], "48_minetell"],
	["ash_01", "s11_show", ["item_frost"], 3, [-1.5, 1.4], "49_minefrost"],
	# 2막 북쪽 숲(q_m05a)
	["ash_01", "m05a_ask", ["pro_woke", "q_m04b"], 0, [-1.5, 1.3], "71_woodask"],
	["wood_01", "m05a_dove", ["m05a_ask"], 1, [-1.5, 1.2], "72_wooddove"],
	["wood_01", "m05a_row", [], -1, [2.5, 1.5], "73_woodrow"],
	["wood_01", "m05a_herb", ["m05a_dove"], 1, [-1.5, 1.2], "74_woodherb"],
	["wood_05", "m05a_meet", ["m05a_dove"], 1, [3.0, 3.0], "75_woodmeet"],
	["wood_05", "m05a_after", ["m05a_meet", "m05a_iben"], 1, [-1.5, 1.5], "76_woodafter"],
	["wood_05", "m05a_dove2", ["m05a_iben", "m05a_woke"], 1, [-1.5, 1.5], "77_wooddove2"],
	["spring_01", "m05a_spring", ["m05a_iben"], 0, [0.0, 3.0], "78_spring"],
	["spring_01", "m05a_carve", ["m05a_mother", "rub_root"], 0, [1.5, 1.5], "79_carve"],
	["wood_02", "m05a_glow", ["q_m05a"], 1, [-1.5, 1.4], "80_glow"],
	# 룬 공방의 제7호(q_s05)
	["ash_01", "s05_ask", ["pro_woke", "z10", "q_m05b"], 0, [-1.5, 1.3], "51_sevenask"],
	["dungeon_03_f2", "s05_seal", ["s05_ask"], -1, [1.4, 1.6], "53_sevenroom"],
	["dungeon_03_f2", "s05_tools", [], -1, [1.4, 0.6], "54_seventools"],
	["dungeon_03_f2", "s05_row", [], -1, [0.6, -1.6], "55_sevenrow"],
	["ash_01", "s05_tell", ["s05_seven", "vt_giant"], 4, [-1.5, 1.3], "57_seventell"],
	["dungeon_03_f2", "c03_plate", ["c03_ask"], -1, [2.6, -1.0], "61_ducts"],
	["dungeon_03_f2", "c03_c", ["c03_hot1", "c03_hot2", "c03_hot3"], -1, [0.6, 1.6], "62_ductshot"],
	["under_01", "c03_room", ["c03_got", "c03_lit"], 3, [2.2, -0.6], "63_room"],
	["under_01", "c03_room", ["c03_got", "c03_lit"], -1, [2.6, 1.4], "64_beds"],
	["chain_01", "m05c_rope", ["q_m05b", "m05c_ask"], 1, [2.4, 2.4], "91_rope"],
	["chain_05", "m05c_clerk", ["m05c_rope"], 1, [-2.0, 4.6], "92_clerk"],
	["chain_05", "m05c_let", ["m05c_clerk", "m05c_gate"], 1, [-3.4, 2.2], "93_let"],
	["chain_05", "m05c_breath", [], 0, [0.6, 0.4], "94_breath"],
	["chain_05", "m05c_meet", ["m05c_breath"], 1, [-3.0, 5.0], "95_gard"],
	["chain_05", "m05c_read", ["m05c_meet", "m05c_gard", "m05c_read"], 0, [1.6, 2.6], "96_ledger"],
	["chain_05", "m05c_fire", ["m05c_burn"], -1, [2.4, 3.0], "97_burn"],
	["chain_05", "m05c_wake", [], 0, [0.6, 0.4], "98_wake"],
	["chain_01", "m05c_back", ["m05c_burn"], 0, [1.6, 3.4], "99_ropeback"],
	["chain_05", "m05c_camp", ["m05c_back", "q_m05c", "later:q_m05c"], 0, [3.0, 2.4], "100_chaincamp"],
	["ash_01", "c2_ber", ["m05c_allow"], 1, [-1.5, 1.3], "211_letber"],
	["ash_01", "c2_mag", ["m05c_allow"], 2, [-1.5, 1.3], "212_letmag"],
	["ash_01", "m05d_ask", ["m05c_bori"], 1, [1.4, 2.6], "101_map"],
	["ash_11", "m05d_meet", ["m05d_ask"], 1, [-3.6, 5.0], "102_madin"],
	["ash_11", "m05d_porter", ["m05d_meet", "m05d_band"], 0, [2.0, 1.4], "103_porter"],
	["ash_11", "m05d_wood", [], 0, [-1.4, 1.0], "104_wood"],
	["ash_11", "m05d_lit", ["m05d_wood", "m05d_lit"], 0, [8.0, -9.0], "105_lit"],
	["ash_01", "m05d_back", [], 2, [-4.0, -10.5], "106_grain"],
	["ash_01", "c2_hun", ["m05d_back"], 1, [-1.5, 1.3], "213_mulehun"],
	["chain_01", "s28_ask", ["later:q_m05c", "q_m05c", "q_m05b", "m05c_burn", "m05c_rope", "m05c_gate", "m05c_gard", "settled:singer_rian"], 0, [2.2, 2.4], "107_line"],
	["chain_01", "s28_look", ["s28_ask", "s28_saw"], 0, [1.4, 1.2], "108_saw"],
	["chain_01", "s28_show", ["s28_saw"], 2, [2.2, 2.4], "109_teban"],
	["chain_01", "s28_hang", ["s28_show"], 1, [2.0, 2.4], "110_hang"],
	["chain_01", "s28_tell", ["s28_hang", "s28_rope"], 2, [-1.4, 6.2], "111_newrope"],
	["chain_05", "s29_cell", ["s29_ask"], 2, [2.6, 3.0], "112_cell"],
	["chain_05", "s29_out", ["s29_cell", "s29_band", "s29_rune"], 0, [3.0, 3.0], "113_rune"],
	["chain_05", "s29_wake", ["s29_rune"], 0, [2.6, 3.0], "114_wakeup"],
	["ash_01", "s29_tell", ["s29_wake"], 1, [1.8, 2.4], "115_sora"],
	["hama_01", "m05e_meet", ["q_m05d", "later:q_m05d", "m05e_ask"], 0, [1.6, 1.8], "116_mira"],
	["hama_01", "m05e_square", ["m05e_meet", "m05e_band"], 3, [1.2, 5.4], "117_kneel"],
	["hama_01", "m05e_wait", ["m05e_guard", "m05e_up"], 0, [2.0, 2.4], "118_hide"],
	["hama_01", "m05e_count", ["m05e_up", "m05e_wait", "m05e_rest"], 1, [2.4, 3.0], "119_thirty"],
	["hama_02", "m05f_one", ["later:q_m05e", "q_m05e", "m05f_ask", "m05f_t1", "hama_tower_1"], 0, [-1.0, 2.0], "120_tower1"],
	["hama_04", "m05f_two", ["m05f_c1", "m05f_c2", "m05f_c3", "hama_tower_3"], 0, [-1.0, 2.0], "121_tower3"],
	["hama_10", "m05f_man", ["m05f_one", "m05f_two"], 2, [2.0, 2.4], "122_keeper"],
	["hama_10", "m05f_three", ["m05f_man", "m05f_oil", "m05f_t2", "hama_tower_2"], 0, [2.0, 3.0], "123_tower2"],
	["hama_10", "c3_mag", ["m05f_three"], 1, [2.0, 2.4], "214_towermag"],
	["ash_10", "c02_p16", ["c02_ask", "c02_go", "c02_p13", "c02_p14", "c02_p15", "c02_b1", "c02_b2"], -1, [3.4, 4.0], "215_oldroad"],
	["ash_10", "c02_dead", ["c02_p16", "c02_p17", "c02_p18", "c02_b3", "c02_p19", "c02_man"], 0, [2.6, 3.2], "216_uncle"],
	["hama_01", "m05f_back", ["m05f_three"], 0, [2.4, 3.0], "124_verse"],
	["hama_06", "m06_ask", ["later:q_m05f", "q_m05f", "m05f_back"], 0, [2.4, 2.6], "125_sill"],
	["hama_06", "c3_ber", ["m06_ask"], 1, [2.0, 2.4], "217_boltber"],
	["cathedral_01", "m06_nave", ["m06_ask"], 0, [1.6, 6.0], "126_nave"],
	["cathedral_01", "m06_nave", ["m06_nave", "m06_w1"], 0, [-4.0, -6.0], "127_window"],
	["cathedral_02", "m06_meet", ["m06_w2", "m06_w3"], 2, [4.0, 5.0], "128_king"],
	["cathedral_01", "m06_run", ["m06_meet", "m06_oslan", "m06_bell"], 2, [2.0, 1.0], "129_rise"],
	["cathedral_01", "m06_door", ["m06_run", "m06_hold"], 0, [1.6, 1.6], "130_count"],
	["hama_06", "m06_shut", ["m06_out", "m06_help"], 0, [2.0, 2.6], "131_shut"],
	["cathedral_01", "m06_name", ["m06_shut", "m06_key"], 3, [2.4, 2.0], "132_name"],
	["glim_01", "m08_ask", ["q_m06", "q_m07", "q_m07b"], 0, [2.0, 3.0], "133_hang"],
	["glim_01", "m08_lamp", ["m08_ask", "m08_lamp", "m08_dark"], -1, [3.0, 4.0], "134_alley"],
	["glim_02", "m08_gate", ["m08_lamp", "m08_dark"], 0, [-3.4, 3.4], "135_gate"],
	["ash_01", "m08_well", ["m08_l2"], 1, [2.4, 3.0], "150_well"],
	["glim_02", "m09_ask", ["q_m08", "m08_gate", "m08_l1", "m08_l2", "m08_well"], 3, [2.2, 3.0], "136_heon"],
	["fort_01", "m09_halt", ["m09_ask"], 0, [6.0, 6.0], "137_halt"],
	["glim_02", "m09_tell", ["m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll"], 1, [2.2, 3.0], "138_tell"],
	["glim_02", "m10a_ask", ["q_m09", "m10a_dim"], 1, [2.2, 3.0], "139_dim"],
	["glim_02", "c4_mag", ["q_m09"], 1, [2.2, 3.0], "218_lampmag"],
	["glim_02", "m10b_ask", ["q_m10a", "m10a_ask", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell"], 0, [3.4, 4.0], "140_kids"],
	["shrine_01", "m10b_bel", ["m10b_ask", "m10b_c1", "m10b_c2", "m10b_c3"], 0, [2.0, 2.4], "141_believer"],
	["shrine_02", "m10b_priest", ["m10b_bel", "m10b_h1", "m10b_h2", "m10b_w1", "m10b_w2"], 2, [2.0, 2.4], "142_priest"],
	["glim_02", "m10b_tell", ["m10b_priest", "m10b_down", "m10b_chart"], 3, [3.0, 4.0], "143_shoes"],
	["glim_02", "m10c_ask", ["q_m10b", "m10b_tell"], 5, [3.0, 4.0], "144_night"],
	["glim_02", "c4_ber", ["m10c_ask"], 1, [2.2, 3.0], "219_postber"],
	["glim_02", "c4_hun", ["m10c_ask"], 1, [2.4, 3.0], "220_lanehun"],
	["glim_02", "m10c_pipe", ["m10c_ask", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord"], 0, [-4.0, 5.0], "145_low", ["m10c_pups"]],
	["glim_02", "m10c_cup", ["m10c_pipe"], 3, [3.0, 3.4], "146_cup"],
	["glim_02", "s14_tell", ["q_m10c", "m10c_cup", "s14_ask", "s14_wall"], 1, [2.4, 3.0], "147_tags"],
	["glim_05", "s15_tell", ["s15_ask", "s15_l1", "s15_l2", "s15_l3", "s15_hut"], 0, [2.4, 3.0], "148_scarf"],
	["glim_02", "s24_tell", ["later:q_m10c", "s24_ask", "s24_pups", "s24_bag"], 1, [2.4, 3.0], "149_spoon"],
	["cog_01", "m11_ask", ["q_m10c", "later:q_m10c"], 0, [3.4, 1.6], "151_basa"],
	["cog_02", "m11_first", ["m11_ask", "m11_g1", "m11_first"], -1, [2.0, 2.4], "152_page"],
	["cog_03", "m11_hand", ["m11_molds"], 0, [3.0, 3.4], "153_palm"],
	["cog_03", "s16_boy", ["q_m11", "m11_g2", "m11_hand", "m11_last", "s16_ask", "s16_plate"], 0, [5.0, 5.6], "154_boy"],
	["foundry_01", "m12a_hands", ["q_m11", "m11_tell", "m12a_ask", "m12a_g1", "m12a_board"], 0, [4.0, 4.0], "155_hung"],
	["foundry_01", "m12a_latch", ["m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch"], -1, [3.0, 3.4], "156_latch"],
	["cistern_01", "m12b_wall", ["q_m12a", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2"], 1, [3.0, 1.0], "157_wall"],
	["cistern_01", "s11b_eye", ["m12b_wall", "m12b_boss", "m12b_open", "q_m12b", "q_s11a", "s11b_fire"], 1, [2.6, 2.6], "158_giant"],
	["cog_04", "m12b_tell", ["cog_lift"], 0, [2.6, 3.4], "159_lift"],
	["tomb_01", "m13_helmet", ["m13_ask", "m13_helmet"], -1, [2.2, 2.6], "160_helmet"],
	["tomb_01", "m13_oath", ["m13_oath"], -1, [2.6, 3.0], "161_oath"],
	["cog_01", "m13_tell", ["m13_king", "m13_will"], 2, [3.0, 3.0], "162_five"],
	["ash_01", "m14_ask", ["q_m08", "q_m13"], 1, [3.0, 3.0], "163_name"],
	["ash_01", "m14_arin", ["m14_ask"], 0, [3.0, 3.2], "164_arin"],
	["ash_02", "m14_see", ["m14_arin"], 0, [46.0, 5.5], "165_sleepers"],
	["ash_02", "m14_kinan", ["m14_see", "m14_k1", "m14_k2", "m14_k3"], 2, [2.6, 3.4], "166_kinan"],
	["ash_01", "m14_haron", ["m14_kinan", "m14_road"], 5, [2.0, 2.6], "167_haron"],
	["ash_01", "m14_home", ["m14_haron"], 2, [2.6, 3.6], "168_return"],
	["ash_01", "s11b_tell", ["q_m14", "m14_home", "s11b_eye"], 2, [3.0, 3.6], "169_forge"],
	["rift_01", "m14b_names", ["q_m13", "q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names"], -1, [3.0, 3.0], "170_hands"],
	["rift_01", "m14b_seen", ["m14b_fire"], 0, [2.0, 2.4], "171_eight"],
	["rift_01_f2", "m15_still", ["q_m14b", "later:q_m14b", "m15_ask", "m15_still"], -1, [3.0, 3.4], "172_still"],
	["rift_01_f2", "m15_mother", ["m15_false"], 0, [5.0, 5.4], "173_mother"],
	["ash_01", "m15_tell", ["m15_mother", "m15_ear"], 4, [3.0, 3.0], "174_sera"],
	["ash_02", "s25_hair", ["q_m15", "later:q_m15", "s25_ask", "s25_roof", "s25_wick"], 1, [3.0, 3.0], "175_wick"],
	["rift_02", "m16a_b1", ["m16a_ask", "m16a_lamp", "m16a_g1", "m16a_b1"], -1, [3.0, 3.4], "176_crystal"],
	["rift_01", "m16a_tell", ["m16a_b2", "m16a_pred", "m16a_seal"], 0, [3.0, 3.4], "177_steps"],
	["rift_02_f2", "m16c_end", ["q_m16a", "m16c_ask", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain"], 0, [3.0, 3.0], "178_captain"],
	["rift_02_f2", "m16c_jail", ["m16c_end", "m16c_cut"], 1, [3.4, 3.0], "179_jail"],
	["chain_01", "m16c_rope", ["m16c_jail", "later:q_m05c", "later:q_s28"], 0, [3.0, 3.0], "180_ropeman"],
	["ash_01", "m16c_bells", ["m16c_rope"], 0, [3.0, 3.0], "181_bells"],
	["rift_01", "s06c_calm", ["q_s06b", "s06c_ask", "s06c_elda", "s06c_lit"], 1, [3.0, 3.0], "182_elda"],
	["ash_01", "s17_show", ["s17_ask", "s17_letter"], 0, [3.0, 3.0], "183_letter"],
	["rift_03", "m16b_l1", ["q_m16c", "later:q_m16c", "m16b_ask", "m16b_l1"], -1, [3.0, 3.4], "184_dusk"],
	["rift_03_f2", "s19_met", ["m16b_l2", "m16b_g2", "m16b_l3", "q_m16b", "s19_ask"], 0, [3.4, 3.4], "185_pale"],
	["rift_03_f2", "s19_three", ["s19_fire", "s19_three"], -1, [3.0, 3.4], "186_three"],
	["glim_02", "m16d_city", ["m16b_boss", "m16b_last", "later:q_m16b", "m16d_ask"], 3, [3.4, 3.4], "187_heonkin"],
	["glim_02", "m16d_gate", ["m16d_city"], 1, [3.0, 3.0], "188_kasgate"],
	["ash_01", "m16d_kas", ["m16d_gate", "m16d_well"], 0, [3.0, 3.4], "189_kaswell"],
	["hanui_hold", "m16d_queen", ["later:q_s23", "q_s23"], 1, [3.4, 3.0], "190_queen"],
	["rift_04", "m17_ten", ["q_m16d", "later:q_m16d", "m17_ask", "m17_g1"], 0, [3.0, 3.0], "191_tensteps"],
	["seal_01", "m17_cut", ["m17_ten", "m17_swarm", "m17_cut"], -1, [2.0, 2.2], "192_sawn"],
	["seal_01", "m17_sleep", ["m17_cut"], 0, [3.4, 3.4], "193_slope"],
	["seal_01", "m17_gate", ["m17_sleep", "m17_gate"], -1, [4.0, 4.4], "194_seal"],
	["ash_01", "m18_sera", ["q_m17", "later:q_m17", "m18_ask", "m18_o1", "m18_o2", "m18_o3", "m18_dark"], 0, [4.0, 4.0], "195_circle"],
	["ash_01", "m18_rope", ["m18_sera"], 1, [3.0, 3.0], "196_answer"],
	["ash_01", "m19_out", ["m18_rope", "q_m18", "later:q_m18", "m19_ask", "m19_fire"], 0, [3.0, 3.0], "197_dark"],
	["seal_01", "m19_gate", ["m19_out"], 0, [7.0, 7.0], "198_warden"],
	["seal_01", "m19_met", ["m19_warden"], 0, [3.4, 3.4], "221_kinan"],
	["seal_01", "m19_loose", ["m19_warden", "m19_kinan"], 0, [3.4, 3.4], "199_loose"],
	["seal_01", "m19_wake", ["m19_loose", "m19_rope"], 0, [3.4, 3.4], "200_wake"],
	["seal_01", "m19_open", ["m19_wake", "m19_open"], -1, [-2.6, -2.8], "201_open"],
	["ash_01", "m19_home", ["m19_open"], 2, [3.0, 3.4], "202_homecoming"],
	["hanui_hold", "s26_tell", ["q_m19", "s26_ask", "s26_sound"], 2, [3.0, 3.4], "203_sodam"],
	["wood_01", "s27_ask", ["m05a_iben", "q_m05a", "later:q_m05a", "later:m05a_iben"], 3, [-1.5, 1.3], "81_stagask"],
	["wood_01", "s27_dark", ["s27_ask", "s27_c1", "later:q_m05a", "later:m05a_iben"], 0, [2.6, 1.6], "82_stagdark"],
	["wood_01", "s27_out", ["s27_c2", "s27_c3"], 0, [2.6, 1.6], "83_stagout"],
	["wood_01", "s27_tell", ["s27_stag"], 2, [-1.5, 1.3], "84_stagtell"],
	["bulwark_01", "c01_letter", ["c01_ask"], -1, [2.0, 2.6], "204_desk"],
	["ash_07", "c01_hut", ["c01_letter", "c01_box"], 2, [2.4, 3.0], "205_hut"],
	["ash_07", "c01_end", ["c01_told", "c01_lamp"], 3, [2.4, 3.0], "206_hutlamp"],
	# 직업 장면(--class=berserker|hunter|mage와 함께)
	["ash_01", "c1_ber", ["pro_woke", "w_lost_guard"], 2, [-1.5, 1.3], "29_classber"],
	["ash_02", "c1_hun", ["pro_woke"], 2, [-1.5, 1.3], "30_classhun"],
	["under_01", "c1_mag", ["q_s21"], 2, [-1.5, 1.3], "31_classmag"]]

func _run_favors() -> void:
	var q := w.quests
	for id: String in q.cfg["quests"]:
		q.done[id] = true
	for sid: String in q.cfg["scenes"]:
		if (q.cfg["quests"] as Dictionary).has(str(q.cfg["scenes"][sid]["quest"])):
			q.said[sid] = true
	q.call("_next")
	for k: String in ["z8", "z9", "z10", "m03_free", "m03_in", "m03_sat", "q_m03", "m01_gone"]:
		w.set_flag(k)
	w.player.set_level(20, 0.0)   # 낮은 레벨은 높은 땅에서 밀려난다
	for s: Array in FAVOR_SHOTS:
		var id := str(s[1])
		for k: String in s[2]:   # 건너뛰는 장면의 조건도 켠다(골라 찍어도 앞 이야기가 지나간 모습으로)
			w.set_flag(k)
		if not _only.is_empty() and not str(s[5]).get_slice("_", 1) in _only:
			continue
		if str(s[0]).begins_with("hama") or str(s[0]).begins_with("cathedral") or str(s[0]).begins_with("glim") or str(s[0]).left(4) in ["fort", "aque", "shri", "cog_", "foun", "cist", "tomb", "rift", "seal"]:
			w.player.set_level(40, 0.0)
		if id == "c1_mag":
			w.flags.erase("c03_got")   # 줄방을 찾으러 간 동안에는 에디나가 이 자리에 없다
		if id == "c1_hun":
			for i in 3:
				w.lit_lamps["찍기%d" % i] = true
		_undo_later(id)   # 야영지에 들르면 끝난 일마다 later: 깃발이 서서, 그 장면에 서 있을 사람이 사라진다
		if w.map.id != str(s[0]):
			await _goto(str(s[0]))
		_undo_later(id)
		for k: String in s[2]:
			w.set_flag(k)
		view.map_view.apply_holds(w)
		view.map_view.sync_towers(w)
		q.call("_stop_scene")
		w.enemies.clear()   # 깃발을 켜다가 불려 나온 무리(지나간 싸움)
		w.active.clear()
		q.set("_rest", 0.0)
		for sid: String in q.cfg["scenes"]:   # 찍을 장면만 남긴다
			q.said[sid] = true
		if id == "":
			_put(Vector2(-22.4, -1.4), Vector2(-24.8, -3.3))
			await _shot(str(s[5]))
			continue
		var scene := int(s[3]) >= 0
		var at := q.spot(str(q.cfg["scenes"][id]["at"]) if scene else id)
		if scene and str(q.cfg["scenes"][id]["at"]) in ["boss", "m19_warden", "m19_kinan"]:   # 보스가 하는 말은 보스를 세워 놓고 찍는다
			w.spawn_enabled = true
			w.call("_spawn_enemies")
			_keep(func(e: Enemy) -> bool: return e.rank == "boss")
			w.spawn_enabled = false
			at = w.enemies.filter(func(e: Enemy) -> bool: return e.alive and e.rank == "boss")[0].pos
		_put(at + (_aside(at, float(s[4][0]), float(s[4][1])) if scene else Vector2(float(s[4][0]), float(s[4][1]))), at)
		if scene:
			var need := str(q.cfg["scenes"][id].get("need", ""))
			if need.begins_with("class:"):   # 직업 장면은 그 직업으로 본다
				w.set_class(need.trim_prefix("class:").get_slice("&", 0))
				view.rebuild_player()   # 몸과 무기도 그 직업으로(안 하면 몸이 앞 지도에 남아 화면이 비고 멈춘다)
			if s.size() > 6:   # 도착한 뒤에 켜는 것(그때 움직이기 시작하는 사람들)
				await _wait(0.4)
				for k: String in s[6]:
					w.set_flag(k)
			q.said.erase(id)
			await _line(id, int(s[3]))
		else:
			if id == "c_rem_room":
				w.inter.finish_for_test(w, "c_rub_wall")
			w.inter.finish_for_test(w, id)
			await _wait(5.0 if id == "m19_open" else 0.4)   # 봉인의 문은 다 열릴 때까지
		await _shot(str(s[5]))
		_close_note()
	# 부탁을 들은 뒤에 서는 군대: 수레를 지키는 조 둘, 수도원 바깥뜰의 추출조
	for g: Array in [["sevenpost", "52", "dungeon_03_f2", ["item_seal7", "s05_seven", "s05_broke"], ["s05_ask"], [["s05_post", Vector2(3.2, 2.6)], ["s05_post", Vector2(-3.0, 3.4)]]],
			["minetol", "50", "dungeon_02", ["s04_tol"], ["s04_ask"], [["m05b_tol", Vector2(-3.4, 2.4)], ["m05b_tol", Vector2(3.0, 3.0)]]],
			["convoyguard", "34", "ash_07", ["l02_won", "cage_convoy_a", "cage_convoy_b", "q_l02"], ["q_l01", "l02_ask"], [["l02_front", Vector2(1.5, -7.0)], ["l02_rear", Vector2(0.5, -2.5)]]],
			["yardguard", "37", "monastery_01", ["l03_won", "cage_yard_a", "cage_yard_b", "item_levy_draw", "q_l03"], ["l03_ask"], [["l03_yard", Vector2(-3.0, 3.0)], ["l03_log", Vector2(0.6, 1.8)]]],
			["priceguard", "42", "bulwark_01", ["l04_won", "l04_sien", "l04_pen_a", "l04_pen_b", "item_levy_ledger", "item_rune_crate", "q_l04", "later:q_l04"], ["l04_ask", "l04_meet"],
				[["l04_sien", Vector2(-3.0, 3.0)], ["l04_berhan", Vector2(-4.0, -2.0)], ["l04_pen_a", Vector2(-1.5, 2.0)], ["l04_pen_b", Vector2(-1.5, 2.0)], ["l04_crate", Vector2(1.0, 2.0)], ["l04_ledger", Vector2(1.0, 2.0)]]]]:
		if not (_only.is_empty() or str(g[0]) in _only):
			continue
		for k: String in g[3]:
			w.flags.erase(k)
		for k: String in g[4]:
			w.set_flag(k)
		if w.map.id != str(g[2]):
			await _goto(str(g[2]))
		w.player.hp = 99999.0
		w.auto_on = false
		w.spawn_enabled = true
		w.call("_spawn_enemies")
		_keep(func(e: Enemy) -> bool: return bool((w._pack_specs.get(e.pack, {}) as Dictionary).get("still", false)) or e.named_id in ["mn_tol", "vt_seven"])
		view.map_view.apply_holds(w)
		q.call("_stop_scene")
		for m: Array in g[5]:
			_put(q.spot(str(m[0])) + Vector2(m[1]), q.spot(str(m[0])))
			await _wait(0.6)
			await _shot("%s_%s_%s" % [g[1], g[0], m[0]])
	if _only.is_empty() or "list" in _only:
		for f: Dictionary in q.cfg["favors"]:   # 짐 창 「기록」의 맡은 부탁: 몇은 하는 중, 몇은 돌아갈 차례
			w.flags.erase(str(f["flag"]))
			if f.has("open"):
				w.set_flag(str(f["open"]))
		hud.window.open("bag")
		hud.window.bag_tab = "record"
		await _shot("29_list")
		hud.window.bag_tab = "gear"
		await _shot("30_list")
	quit(0)


## 메인 장면을 찍을 때 그 일과 뒤의 일이 남긴 깃발을 거둔다(done은 두어야 싸움이 시작되지 않는다).
func _undo_later(id: String) -> void:
	var order: Array = (w.quests.cfg["quests"] as Dictionary).keys()
	var cur := order.find(str((w.quests.cfg["scenes"].get(id, {}) as Dictionary).get("quest", "")))
	if cur < 0:
		return
	for i in order.size():
		if i >= cur:
			w.flags.erase(str(order[i]))
			w.flags.erase("later:" + str(order[i]))


func _bren() -> Enemy:
	for e in w.enemies:
		if e.named_id == "bren":
			return e
	return null


## q_m03: 문 → 마을 → 목책 밖 → 브렌 → 우리 → 문 앞의 이름 → 불가.
func _run_chain() -> void:
	var q := w.quests
	for id: String in ["q_m01", "q_m02", "q_m02b"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m03"):
			q.said[sid] = true
			w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
	q.call("_next")
	view.map_view.apply_holds(w)
	q.set("_map_t", 2.0)
	_put(q.spot("gatekeeper") + Vector2(-0.6, 3.6), q.spot("gatekeeper"))
	await _line("m03_gate", 1)
	await _shot("01_gate")
	await _until(func() -> bool: return w.flags.has("m03_ask"))
	_put(q.spot("durgan") + Vector2(2.4, 1.8), q.spot("durgan"))
	await _line("m03_forge", 0)
	await _shot("02_forge")
	_put(q.spot("lamp_village") + Vector2(1.6, 1.2), q.spot("lamp_village"))
	await _line("m03_village", 0)
	await _shot("03_village")
	await _until(func() -> bool: return q.scene == "")
	w.spawn_enabled = true
	w.call("_spawn_enemies")
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	for e: Enemy in w.enemies.duplicate():
		if w._pack_zone.get(e.pack, "") != "z8":
			w.enemies.erase(e)
			w.active.erase(e)
	_put(q.spot("m03_look"), q.spot("b8"))
	await _line("m03_out", 1)
	await _shot("04_out")
	await _until(func() -> bool: return w.flags.has("m03_lure"))
	var b := _bren()
	for e: Enemy in w.enemies.duplicate():
		if e.pack != b.pack:
			w.enemies.erase(e)
			w.active.erase(e)
	_put(b.pos + Vector2(-5.0, 2.0), b.pos)
	for i in 400:
		w.step(PlayerCmd.new())
		_give()
		if (b.barked & 4) != 0 and b.state_t > 1.35:
			break
	await _shot("05_whistle")
	for i in 60:
		w.step(PlayerCmd.new())
		_give()
	await _shot("06_fight")
	b.hp = 0.0
	b.drop_dead()
	w.call("_on_kill", b, Vector2.RIGHT)
	for i in 50:
		w.step(PlayerCmd.new())
		_give()
	await _shot("07_loose")
	for i in 60:
		w.step(PlayerCmd.new())
		_give()
	await _shot("08_flee")
	await _until(func() -> bool: return q.said.has("m03_bren"))
	w.free_hold_for_test("z8")
	w.inter.finish_for_test(w, "cage_stockade")
	_put(q.spot("cage_stockade") + Vector2(-0.4, 3.4), q.spot("cage_stockade"))
	await _line("m03_cage", 2)
	await _shot("09_cage")
	await _until(func() -> bool: return w.flags.has("m03_free"))
	await _wait(1.6)
	await _shot("10_out")
	_put(q.spot("stele_stockade") + Vector2(-1.4, 1.6), q.spot("stele_stockade"))
	await _settle()
	await _shot("11_stele")
	w.inter.finish_for_test(w, "stele_stockade")
	_put(q.spot("gatekeeper") + Vector2(-1.8, 3.4), q.spot("gatekeeper"))
	await _line("m03_names", 3)
	await _shot("12_names")
	await _until(func() -> bool: return w.flags.has("m03_in"))
	_put(q.spot("sera") + Vector2(2.4, 2.8), q.spot("sera"))
	await _wait(9.0)
	await _line("m03_fire", 1)
	await _shot("13_fire")
	await _until(func() -> bool: return w.flags.has("q_m03"))
	await _wait(12.0)
	_put(q.spot("freed_one") + Vector2(2.2, 1.6), q.spot("freed_one"))
	await _wait(0.5)
	await _shot("14_seat")
	quit(0)


func _goto(map_id: String) -> void:
	w.load_map(map_id)
	_give()
	await _settle()
	var until := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < until and (not bool(_main.get("playing")) or view.player_view.position.distance_to(Vector3(w.player.pos.x, view.player_view.position.y, w.player.pos.y)) > 3.0):
		await process_frame   # 불러오는 화면 뒤에서 넘어가는 중에 찍으면 앞 지도의 자리가 빈 채로 찍힌다
	if Time.get_ticks_msec() >= until:
		print("검사 실패: 지도 %s로 넘어가지 못함 playing=%s 그림=%s 몸=%s 생명=%s" % [map_id, _main.get("playing"), view.player_view.position, w.player.pos, w.player.hp])
	w.quests.set("_map_id", w.map.id)
	w.quests.set("_map_t", 2.0)


## q_m04b: 해독가와 발굴꾼 → 고원 비석 → 석축 등불 → 파수병 → 고대 문 → 해독가.
func _run_vault() -> void:
	var q := w.quests
	for id: String in ["q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m04b"):
			q.said[sid] = true
			w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
	w.freed["field_01/z10"] = true
	q.call("_next")
	view.map_view.apply_holds(w)
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	q.set("_map_t", 2.0)
	_put(q.spot("reader") + Vector2(2.4, 2.0), q.spot("reader"))
	await _line("m04b_desk", 1)
	await _shot("01_desk")
	await _until(func() -> bool: return w.flags.has("m04b_ask"))
	_put(q.spot("f_stele3") + Vector2(1.4, 2.0), q.spot("f_stele3"))
	w.inter.finish_for_test(w, "f_stele3")
	await _wait(0.6)
	await create_timer(1.0).timeout
	await _shot("02_stele")
	hud.set("_rec_t", 0.0)
	(hud.get("_rec") as Control).visible = false
	w.spawn_enabled = true
	await _goto("under_01")
	_put(q.spot("vault_door"), q.spot("vault_door"))
	await _wait(1.5)
	w.exit_want = "vault_door"
	await _wait(1.0)
	await _shot("02b_shut")
	_put(q.spot("lamp_u6") + Vector2(1.6, 1.2), q.spot("lamp_u6"))
	await _line("m04b_wall", 0)
	await _shot("03_wall")
	await _until(func() -> bool: return q.said.has("m04b_wall"))
	var foe: Enemy = null
	for e in w.enemies:
		if e.name == "석축의 파수병":
			foe = e
	if foe == null:
		push_error("파수병이 없다")
		quit(1)
		return
	_put(foe.pos + Vector2(-2.5, -4.0), foe.pos)
	for i in 60:
		await process_frame
		_give()
	await _shot("04_warden")
	for i in 40:
		if foe.state == Enemy.State.DEAD:
			break
		w.hit_enemy(foe, 1.0e7, 0.0, Vector2.RIGHT, "skill", &"q")
		await _wait(0.3)
	w.spawn_enabled = false
	w.enemies.clear()
	w.active.clear()
	view.call("_clear_enemy_views")
	_put(q.spot("ub3") + Vector2(1.0, 2.0), q.spot("ub3"))
	await _line("m04b_hand", 0)
	await _until(func() -> bool: return q.said.has("m04b_hand"))
	_put(q.spot("vault_door") + Vector2(-2.8, 1.8), q.spot("vault_door"))
	await _line("m04b_door", 0)
	await _shot("05_door")
	await _line("m04b_door", 3)
	await _shot("06_open")
	await _until(func() -> bool: return w.flags.has("q_m04b"))
	await _goto("field_01")
	view.map_view.apply_holds(w)
	_put(q.spot("reader") + Vector2(2.4, 2.0), q.spot("reader"))
	await _line("m04b_warm", 0)
	await _shot("07_warm")
	quit(0)


## q_m04: 해독가의 책상 → 묘소 첫 방 → 일지 → 문지기 → 같은 날 → 기록 창의 여덟 칸.
func _run_crypt() -> void:
	var q := w.quests
	for id: String in ["q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m04"):
			q.said[sid] = true
			w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
	q.call("_next")
	view.map_view.apply_holds(w)
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	q.set("_map_t", 2.0)
	_put(q.spot("reader") + Vector2(2.4, 2.0), q.spot("reader"))
	await _line("m04_desk", 2)
	await _shot("01_desk")
	await _until(func() -> bool: return w.flags.has("m04_ask"))
	await _goto("dungeon_01")
	_put(q.spot("back") + Vector2(2.6, 1.0), q.spot("back"))
	await _line("m04_open", 0)
	await _shot("02_open")
	await _until(func() -> bool: return q.scene == "")
	_put(q.spot("rec_0") + Vector2(1.4, 1.0), q.spot("rec_0"))
	await _wait(0.6)
	await create_timer(1.0).timeout
	await _shot("03_record")
	hud.set("_rec_t", 0.0)
	(hud.get("_rec") as Control).visible = false
	w.spawn_enabled = true
	await _goto("dungeon_01_f2")
	var boss: Enemy = null
	for e in w.enemies:
		if e.rank == "boss":
			boss = e
	if boss == null:
		push_error("문지기가 없다")
		quit(1)
		return
	_put(boss.pos + Vector2(-4.5, 3.0), boss.pos)
	for i in 200:
		await process_frame
		_give()
		if boss.state != Enemy.State.IDLE and w.rules.fight_t > 0.6:
			break
	await _shot("04_keeper")
	w.hit_enemy(boss, 1.0e7, 0.0, Vector2.RIGHT, "skill", &"q")
	for i in 30:
		await process_frame
		_give()
	await _shot("08_phase")
	for i in 40:   # 단계마다 한 번에 깎이는 끝이 있다
		if boss.state == Enemy.State.DEAD:
			break
		w.hit_enemy(boss, 1.0e7, 0.0, Vector2.RIGHT, "skill", &"q")
		await _wait(0.5)
	_put(boss.pos + Vector2(-3.4, 3.0), boss.pos)
	await _line("m04_keeper", 0)
	await _shot("05_wrist")
	await _until(func() -> bool: return q.said.has("m04_keeper"))
	w.spawn_enabled = false
	w.enemies.clear()
	w.active.clear()
	view.call("_clear_enemy_views")
	await _goto("field_01")
	view.map_view.apply_holds(w)
	_put(q.spot("reader") + Vector2(2.4, 2.0), q.spot("reader"))
	await _line("m04_same_day", 2)
	await _shot("06_same_day")
	await _until(func() -> bool: return w.flags.has("q_m04"))
	await _wait(1.0)
	hud.window.open("bag")
	hud.window.bag_tab = "record"
	await _shot("07_frags")
	quit(0)


## q_m03b: 문지기 → 세라 → 갇힌 순례자 → 명부 → 오르엔 → 큰 등불 → 불가의 종이.
func _run_abbey() -> void:
	var q := w.quests
	if "orn" in _only:   # 오르엔의 첫마디만
		w.player.hp_max = 99999.0
		w.player.hp = 99999.0
		await _shot_orn()
		quit(0)
		return
	for id: String in ["q_m01", "q_m02", "q_m02b", "q_m03"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m03b"):
			q.said[sid] = true
			w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
	q.call("_next")
	view.map_view.apply_holds(w)
	q.set("_map_t", 2.0)
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	_put(q.spot("gatekeeper") + Vector2(-0.6, 3.6), q.spot("gatekeeper"))
	await _line("m03b_gate", 0)
	await _shot("01_gate")
	await _until(func() -> bool: return w.flags.has("m03b_ask"))
	_put(q.spot("sera") + Vector2(2.4, 2.0), q.spot("sera"))
	await _line("m03b_sera", 1)
	await _shot("02_sera")
	await _goto("monastery_01")
	_put(q.spot("m_pilgrim_cage") + Vector2(1.2, 3.0), q.spot("m_pilgrim_cage"))
	await _line("m03b_caged", 1)
	await _shot("03_caged")
	await _until(func() -> bool: return q.said.has("m03b_caged"))
	w.inter.finish_for_test(w, "m_pilgrim_cage")
	await _line("m03b_marel", 0)
	await _shot("04_marel")
	await _until(func() -> bool: return w.flags.has("m03b_free"))
	await _wait(1.6)
	await _shot("05_leaves")
	if "leaves" in _only:   # 떠나는 마렐까지만
		quit(0)
		return
	await _goto("monastery_03")
	_put(q.spot("s_ledger_stele") + Vector2(1.4, 2.2), q.spot("s_ledger_stele"))
	w.inter.finish_for_test(w, "s_ledger_stele")
	await _line("m03b_ledger", 1)
	await _shot("06_ledger")
	await _shot_orn()
	w.set_flag("abbey_boss")
	await _goto("monastery_02")
	_put(q.spot("t_beacon") + Vector2(2.6, 3.4), q.spot("t_beacon"))
	w.inter.finish_for_test(w, "t_beacon")
	await _line("m03b_beacon", 1)
	await _shot("08_beacon")
	await _until(func() -> bool: return q.said.has("m03b_beacon"))
	await _goto("field_01")
	view.map_view.apply_holds(w)
	_put(q.spot("sera") + Vector2(2.0, 3.2), q.spot("sera"))
	await _line("m03b_paper", 1)
	await _shot("09_paper")
	await _line("m03b_paper", 6)
	await _shot("10_haron")
	await _until(func() -> bool: return w.flags.has("m03b_told"))
	await _wait(1.5)
	await _shot("11_back")
	quit(0)


func _shot_orn() -> void:
	# 게임에서처럼 불씨를 거둔 뒤에 저절로 나타나는 오르엔을 찍는다(손으로 세운 적은 싸움 규칙이 늦게 알아본다)
	w.spawn_enabled = true
	await _goto("monastery_01")
	w.set_flag("abbey_ember")
	var orn: Enemy = null
	for e in w.enemies:
		if e.kind == "lampkeeper":
			orn = e
	if orn == null:
		push_error("오르엔이 없다")
		return
	_put(orn.pos + Vector2(-4.5, 3.0), orn.pos)
	for i in 200:
		await process_frame
		_give()
		if orn.state != Enemy.State.IDLE and w.rules.fight_t > 0.6:
			break
	print("오르엔 상태 %d 싸움 %.2f초" % [orn.state, w.rules.fight_t])
	await _shot("07_orn")
	w.spawn_enabled = false
	w.enemies.clear()
	w.active.clear()
	view.call("_clear_enemy_views")
