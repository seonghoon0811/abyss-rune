extends TestCase
## 전직 고르기(g1.3.560, 성훈 님 12-24 「아직 안된거 전부 수정」 — 「전직은 열리지 않습니다」):
## 받는 판(wip 끔)에서 스킬 창 「전직」 탭으로 플레이어가 고르고(한 번 더 눌러 확정), 저장·불러오기·되돌리기까지.


func _shipped() -> GameData:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	return d


func _world(cid: String) -> World:
	var d := _shipped()
	d.class_id = cid
	var w := World.new(d, 1, "test_open")
	w.auto_on = false
	w.player.growth.set_open_all(false)
	return w


func _win(w: World) -> InfoWindow:
	var win := InfoWindow.new()
	win.setup(w, null)
	return win


func test_hunter_picks_path_by_hand() -> void:
	var w := _world("hunter")
	var pl := w.player
	var g := pl.growth
	var win := _win(w)
	pl.set_level(14, 0.0)
	check(g.train_pts() > 0, "단련 점이 있음 (%d)" % g.train_pts())
	win.call("_press", "path_pick", "bow.byeoljapi")
	win.call("_press", "path_pick", "bow.byeoljapi")
	eq(g.path, "", "레벨 14엔 두 번 눌러도 전직 안 됨")
	pl.set_level(15, 0.0)
	win.call("_press", "path_pick", "bow.byeoljapi")
	eq(g.path, "", "한 번 누름 = 고르기만(확정 전)")
	win.call("_press", "path_pick", "bow.byeoljapi")
	eq(g.path, "bow.byeoljapi", "한 번 더 = 별잡이로 전직")
	eq(g.rank(&"saetbyeol"), 1, "대표 기술 샛별 저격을 배움")
	check(g.path_blocked(w.data.skill_pool("hunter").get("yeoubi", {})) != "", "다른 갈래(빗발꾼) 기술은 막힘")
	check(g.item_blocked(w.data.skill_pool("hunter").get("oejul", {})) != "", "둘째 기술은 레벨 45 전엔 막힘")
	check(pl.equip_skill(&"skill_w", "saetbyeol"), "배운 대표 기술을 W에 끼움")
	pl.set_level(45, 0.0)
	win.call("_press", "row", "oejul")
	eq(g.rank(&"oejul"), 1, "레벨 45에 둘째 기술(하늘을 매는 시위)을 목록에서 배움")
	# 저장·불러오기
	var saved := g.to_dict()
	var w2 := _world("hunter")
	w2.player.growth.load_dict(saved)
	eq(w2.player.growth.path, "bow.byeoljapi", "불러오면 전직 그대로")
	eq(w2.player.growth.rank(&"saetbyeol"), 1, "불러오면 대표 기술 그대로")
	# 되돌리기 = 다시 고름
	g.reset_training()
	eq(g.path, "", "야영지 되돌리기 = 전직 풀림")
	win.call("_press", "path_pick", "bow.bitbalkkun")
	win.call("_press", "path_pick", "bow.bitbalkkun")
	eq(g.path, "bow.bitbalkkun", "되돌린 뒤 다른 갈래(빗발꾼)로 전직")
	eq(g.rank(&"yeoubi"), 1, "빗발꾼 대표 기술 광휘의 비를 배움")
	win.free()


## 목록에서 대표 기술을 두 번 눌러도 말없이 전직되지 않고 전직 탭으로 간다.
func test_row_on_path_skill_opens_path_tab() -> void:
	var w := _world("mage")
	var pl := w.player
	var g := pl.growth
	var win := _win(w)
	pl.set_level(15, 0.0)
	win.book_tab = "art"
	win.call("_press", "row", "deungdae")
	eq(g.path, "", "목록 두 번 누름으론 전직 안 됨")
	eq(win.book_tab, "path", "전직 탭으로 감")
	win.call("_press", "learn", "deungdae")
	eq(g.path, "", "배우기 단추로도 전직 안 됨(탭으로)")
	win.call("_press", "path_pick", "staff.deungdaejigi")
	win.call("_press", "path_pick", "staff.deungdaejigi")
	eq(g.path, "staff.deungdaejigi", "전직 탭에서 등대지기로 전직")
	win.free()


## 기술이 아직 꺼진(동작·이펙트가 덜 붙은) 갈래는 고를 수 없다 — 빗발꾼 둘째 기술(멸망의 화살비)처럼 준비 중인 기술은 배울 수 없고,
## 대표 기술이 꺼진 갈래(새 무기)는 전직 단추가 없다. 파수꾼 대검 두 갈래는 g1.3.562부터 고를 수 있다.
func test_not_ready_path_cannot_be_picked() -> void:
	var w := _world("berserker")
	var pl := w.player
	var g := pl.growth
	var win := _win(w)
	pl.set_level(20, 0.0)
	check(w.data.skill_pool("berserker").has("hwatotbul"), "받는 판에 잿불 제단 있음(562)")
	eq(win.call("_weapon_paths").size(), 2, "대검 갈래 둘이 탭에 나옴")
	win.call("_press", "path_pick", "gs.hwatotjigi")
	win.call("_press", "path_pick", "gs.hwatotjigi")
	eq(g.path, "gs.hwatotjigi", "대검 화톳지기로 손으로 전직")
	check(g.rank(&"hwatotbul", w.data.skill_pool("berserker")["hwatotbul"]) > 0, "잿불 제단을 배움")
	var paths: Dictionary = w.data.balance["growth"]["paths"]
	check(not w.data.skill_pool("berserker").has(str(paths["sns.seongbyeokjigi"]["adv1"])), "새 무기 갈래 대표 기술은 아직 꺼짐")
	win.free()


## 레벨 15를 넘는 순간 「전직할 수 있다」 알림이 나올 조건(쥔 무기 갈래 가운데 대표 기술이 받는 판에 있음).
func test_paths_ready_per_weapon() -> void:
	var d := _shipped()
	var ready := {}
	for cid: String in ["berserker", "hunter", "mage"]:
		var pool := d.skill_pool(cid)
		for pd: Dictionary in d.weapon_paths(cid, d.default_weapon(cid)):
			ready[str(pd["name"])] = pool.has(str(pd["adv1"]))
	eq(ready.get("등대지기"), true, "등대지기 고를 수 있음")
	eq(ready.get("별잡이"), true, "별잡이 고를 수 있음")
	eq(ready.get("빗발꾼"), true, "빗발꾼 고를 수 있음")
	eq(ready.get("화톳지기"), true, "화톳지기 고를 수 있음(562)")
	eq(ready.get("가름꾼"), true, "가름꾼 고를 수 있음(562)")
