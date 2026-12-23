extends SceneTree
## 봇 판: 화면 없이 규칙 세계만 돌려 지표를 JSON으로 낸다(웹 시험판 tools/bot.js의 후계).
##   godot --headless --path game -s res://tests/bot.gd -- --seeds=5 --seconds=120 --out=/tmp/bot.json
## 0단계: 무작위 지점으로 걸어 다니며 규칙 속도(초당 칸 수)와 이동 지표만 잰다.
## 단계가 오르면 같은 틀에 전투·맵 지표를 더한다(클리어 시간·사망·룬빛 부족·빈손 걷기 등).

const Hand := preload("res://tests/human_hand.gd")
var _seeds := 3
var _seconds := 60.0
var _out := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			_seeds = arg.substr(8).to_int()
		elif arg.begins_with("--seconds="):
			_seconds = arg.substr(10).to_float()
		elif arg.begins_with("--out="):
			_out = arg.substr(6)

	var data := GameData.load_default()
	if not data.ok():
		printerr(data.describe_problems())
		quit(1)
		return

	var runs: Array[Dictionary] = []
	var failed := false
	for s in _seeds:
		var r := _run(data, 1000 + s)
		runs.append(r)
		if r["errors"] > 0:
			failed = true
	var report := {"stage": "G1-0", "seconds": _seconds, "runs": runs}
	var text := JSON.stringify(report, "  ")
	print(text)
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(text)
	quit(1 if failed else 0)


func _run(data: GameData, seed_value: int) -> Dictionary:
	var world := World.new(data, seed_value)
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var ticks := int(_seconds * float(data.num("sim.hz")))
	var errors := 0
	var clicks := 0
	var t0 := Time.get_ticks_usec()
	for i in ticks:
		if not world.player.has_target:
			cmd.cursor = world.player.pos + Vector2(world.rng.range_f(-12.0, 12.0), world.rng.range_f(-12.0, 12.0))
			cmd.move_pressed = true
			clicks += 1
		world.step(hand.act(world, cmd))
		cmd.clear_presses()
		if not world.player.pos.is_finite():
			errors += 1
			break
	var us := Time.get_ticks_usec() - t0
	return {
		"seed": seed_value,
		"errors": errors,
		"clicks": clicks,
		"walked_m": snappedf(world.player.walked, 0.1),
		"ticks": ticks,
		"sim_ticks_per_sec": roundi(float(ticks) / (float(us) / 1e6)),
	}
