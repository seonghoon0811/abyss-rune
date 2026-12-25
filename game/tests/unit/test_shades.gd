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
				var want := str(sh["clip"]) if sh.has("clip") else "z_run"
				eq(str(cm.anim.assigned_animation).get_slice("/", str(cm.anim.assigned_animation).get_slice_count("/") - 1), want, "%s: 제 동작을 한다" % m)
			view.clear()
			break
	view.fx.free()
	view.free()
