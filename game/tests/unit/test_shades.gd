extends TestCase
## 이름 있는 적이 부르는 비친 몸과 짐승(ShadeView)이 정말 서고 움직이는지. 오트의 사냥개와 오단의 까마귀는
## 654부터 없는 함수를 불러 제자리에 굳은 채 남아 있었다(g1.3.819에서 고침).


func test_every_called_body_stands_up_and_moves() -> void:
	var data := default_data()
	var named := data.section("named")
	var enemies := data.section("enemies")
	var user := {}   # 기술 → 쓰는 이
	for foe: String in named["foes"]:
		for m: String in (named["foes"][foe] as Dictionary).get("moves", []):
			user[m] = foe
	var view := ShadeView.new()
	view.fx = CombatFx.new()
	for m: String in named["moves"]:
		if not user.has(m):
			continue
		for s: Dictionary in (named["moves"][m] as Dictionary).get("strikes", []):
			if not s.get("shade") is Dictionary:
				continue
			var sh: Dictionary = s["shade"]
			var foe: Dictionary = named["foes"][user[m]]
			var e := Enemy.new()
			e.setup(str(foe["kind"]), enemies[foe["kind"]], Vector2.ZERO)
			e.named_id = user[m]
			var cfg: Dictionary = (enemies[foe["kind"]] as Dictionary).duplicate()
			cfg.merge(foe, true)
			var from := str(sh.get("foe", sh.get("as", "")))
			view.raise(e, enemies[from] if from != "" else cfg, {"shade": sh, "center": Vector2.ZERO, "dir": Vector2.RIGHT, "length": 8.0}, 0.8)
			eq(view.up(), 1, "%s: 비친 몸이 하나 선다" % m)
			if view.up() == 1:
				var cm: CharacterModel = view.get_child(view.get_child_count() - 1)
				var want := str(sh["clip"]) if sh.has("clip") else str((enemies[sh["as"]] as Dictionary).get("gaits", ["z"])[0]) + "_run"
				eq(str(cm.anim.assigned_animation).get_slice("/", str(cm.anim.assigned_animation).get_slice_count("/") - 1), want, "%s: 제 동작을 한다" % m)
			view.clear()
			break
	view.fx.free()
	view.free()


## 깃발 없는 기수의 그림자는 번호로 부른 판정만 밝힌다(g1.3.851). 깃대 기둥 기술의 판정은 비친 몸(사전)이라, 읽다가 그 자리에서 끊겨 그림자가 멎었다.
func test_flag_shadows_read_every_strike() -> void:
	var named := default_data().section("named")
	var lit := 0
	for m: String in named["foes"]["hama_flagless"]["moves"]:
		for s: Dictionary in named["moves"][m]["strikes"]:
			var pole := ShadePoles.pole_of(s)
			if s.get("shade") is Dictionary:
				eq(pole, -1, m + ": 비친 몸은 그림자 번호가 아니다")
			elif pole >= 0:
				lit += 1
	check(lit > 0, "그림자를 따라가는 판정이 있다")
