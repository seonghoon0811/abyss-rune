extends SceneTree
## 초반 생존 측정(성훈 님 12-22 15:37 「시작하자마자 나가서 뒤지면 말이 되냐」).
## 레벨 1로 야영지에서 나가 가장 가까운 적을 때리기만 한다. 피하기·대시·물약 없음(--skill이면 배운 기술만 더 씀).
##   godot --headless --path game -s res://tests/early_bot.gd -- --class=hunter [--minutes=10] [--seeds=4] [--skill] [--map=ash_01] [--set=경로=값]
## 결과: 죽은 수·죽은 시각·생명이 가장 낮았던 몫·가장 센 한 대·레벨 닿은 시각. 같은 규칙을 test_early_survival이 시험으로 지킨다.

const BOT := preload("res://tests/early_run.gd")


func _initialize() -> void:
	var cls := "berserker"
	var minutes := 10.0
	var seeds := 4
	var skill := false
	var stand := false
	var map_id := "field_01"
	var bal := GameData.load_default().balance.duplicate(true)
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"class": cls = v
			"minutes": minutes = v.to_float()
			"seeds": seeds = v.to_int()
			"skill": skill = true
			"stand": stand = true
			"map": map_id = v
			"set":
				var st := v.split("=")
				var path := st[0].split(".")
				var node: Dictionary = bal
				for i in path.size() - 1:
					node = node[path[i]]
				node[path[path.size() - 1]] = st[1].to_float()
	for s in seeds:
		print("RUN ", cls, " ", JSON.stringify(BOT.run(bal, cls, 3000 + s, minutes, skill, stand, map_id)))
	quit()
