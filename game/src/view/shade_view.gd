class_name ShadeView
extends Node3D
## 분신이 차례로 내닫는다(g1.3.355, 성훈 님 12-23 「여러 분신들을 소환해서 순차적으로 공격하거나」).
## 판정은 세운 이의 것 그대로(strikes[].shade = {clip 동작, hit 그 동작이 닿는 초}) — 여기서는 예고 줄이 시작하는 자리에
## shade.as = 다른 적의 몸(오스가 부른 개, g1.3.643): 비치지 않는 온전한 몸이 제 달리기로 지나간다. size = 그 몸의 배율.
## 같은 몸을 비쳐 보이게 세우고, 닿는 순간에 맞춰 줄을 따라 달리게 한 뒤 흩는다. 맞지도 막지도 않는다.
## shade.foe = 분신 대신 그 종류의 짐승(비치지 않는 산 몸)이 달려 나와 줄을 지나간다(피리 부는 이벤의 짐승 떼).

const THIN := 0.45          ## 비쳐 보이는 정도(0 = 온전한 몸)
const LIFT := 1.5           ## 비친 몸은 땅색에 묻히므로 겉을 이만큼 밝힌다(g1.3.829)
const EDGE := Color(0.72, 0.78, 0.86)
const RUN := Vector2(-0.22, 0.3)   ## 닿는 순간 앞뒤로 달리는 시간(초)
const HERD := Vector2(-0.5, 0.62)  ## 산 짐승이 달리는 시간: 닿는 순간 앞뒤로 더 길게(약 14m/s)
const FADE_IN := 0.3
const FADE_OUT := 0.45
const LIT: Shader = preload("res://src/view/shaders/lit_shade.gdshader")
const NOISE: Texture2D = preload("res://assets/textures/noise_rg.png")

var fx: CombatFx
var _idle := {}                    ## 몸 이름 → 쉬는 몸들
var _live: Array[Dictionary] = []


## cfg = 세운 이의 몸 자료(이름 있는 적은 제 칸을 얹은 것), o = 굳힌 판정, delay초 뒤 닿는다.
func raise(e: Enemy, cfg: Dictionary, o: Dictionary, delay: float) -> void:
	var sh: Dictionary = o["shade"]
	var other := str(sh.get("as", ""))
	var herd := sh.has("foe")
	var key := str(sh["foe"]) if herd else (other if other != "" else e.kind + "/" + e.named_id)
	var pool: Array = _idle.get_or_add(key, [])
	var m: CharacterModel = pool.pop_back() if not pool.is_empty() else _build(cfg, not herd, sh.get("lit", []))
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	var from := Vector3(c.x, 0.0, c.y)
	m.position = from
	m.rotation.y = -d.angle()
	m.visible = true
	m.anim.active = true
	if other != "":
		m.scale = Vector3.ONE * float(cfg.get("scale", 1.0)) * float(sh.get("size", 1.0))
		var own: Array = cfg.get("gaits", [])
		var run := "z_run" if own.is_empty() else str(own[0]) + "_run"
		m.play_from(run if m.has_move(run) else "z_run", 0.0, 1.5, 0.0)   # 불러낸 짐승은 모두 네 발이거나 새라 받은 달리기는 늘 있다
	else:
		var clip := str(sh["clip"])
		var hit := float(sh["hit"])
		var speed := maxf(hit / maxf(delay, 0.1), 1.0)   # 예고보다 긴 준비는 빨리 감는다
		if herd:
			m.play(clip, 0.0, 1.5)
		else:
			m.play_from(clip, maxf(hit - delay * speed, 0.0), speed, 0.0)
	_live.append({"m": m, "key": key, "owner": e.id, "t": -delay, "from": from, "way": Vector3(d.x, 0.0, d.y) * float(o["length"]), "born": HERD.x if herd else -delay, "run": HERD if herd else RUN, "herd": herd, "thin": 0.0 if herd or other != "" else THIN})
	if fx.impact != null:
		fx.impact.dust(from, 5, 0.6, 1.6, 1.3, 0.5, Vector3.UP, 0.0)


func cancel(owner: int) -> void:
	for s in _live:
		if int(s["owner"]) == owner:
			s["t"] = maxf(float(s["t"]), (s["run"] as Vector2).y)


func clear() -> void:
	for s in _live:
		(s["m"] as Node).queue_free()
	_live.clear()
	for k: String in _idle:
		for m: Node in _idle[k]:
			m.queue_free()
	_idle.clear()


func up() -> int:
	return _live.size()


## lit = 빛으로 된 몸(큰 사슴이 부른 떼): 제 살빛 대신 이 빛깔로 환하다.
func _build(cfg: Dictionary, thin := true, lit: Array = []) -> CharacterModel:
	var m := CharacterModel.new()
	add_child(m)
	m.setup(false, str(cfg.get("body", "ghoul")))
	m.scale = Vector3.ONE * float(cfg.get("scale", 1.0))
	var tint: Array = cfg.get("tint", [])
	var body := Color(float(tint[0]), float(tint[1]), float(tint[2])) if tint.size() == 3 else Color.WHITE
	if thin and lit.is_empty() and str(cfg.get("body", "")) != "":
		body = Color(body.r * LIFT, body.g * LIFT, body.b * LIFT)
	if body != Color.WHITE:
		m.tint_body(body)
	if str(cfg.get("relic", "")) != "":
		m.add_relic(str(cfg["relic"]), cfg.get("relic_fit", []))
	if str(cfg.get("held", "")) != "":
		m.add_held(str(cfg["held"]))
	if str(cfg.get("cap", "")) != "":
		m.add_headgear(str(cfg["cap"]))
	if lit.size() == 3:
		var most := maxf(float(lit[0]), maxf(float(lit[1]), float(lit[2])))
		var glow := ShaderMaterial.new()
		glow.shader = LIT
		glow.set_shader_parameter(&"tint", Color(float(lit[0]) / most, float(lit[1]) / most, float(lit[2]) / most))
		glow.set_shader_parameter(&"noise_tex", NOISE)
		for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
			g.material_override = glow
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta(&"lit", glow)
	elif thin:
		m.set_edge(1.0, EDGE)
	return m


func _process(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var s := _live[i]
		var m: CharacterModel = s["m"]
		var t := float(s["t"]) + delta
		s["t"] = t
		var run: Vector2 = s["run"]
		var thin := float(s["thin"])
		var herd: bool = s["herd"]
		var gone := FADE_OUT if not herd else 0.25
		m.position = (s["from"] as Vector3) + (s["way"] as Vector3) * (smoothstep(run.x, run.y, t) if not herd else clampf((t - run.x) / (run.y - run.x), 0.0, 1.0))
		var seen := smoothstep(0.0, FADE_IN if not herd else 0.12, t - float(s["born"])) * (1.0 - smoothstep(run.y, run.y + gone, t))
		if m.has_meta(&"lit"):
			(m.get_meta(&"lit") as ShaderMaterial).set_shader_parameter(&"seen", seen)
		else:
			m.sink(1.0 - seen * (1.0 - thin))
		if t >= run.y + gone:
			m.visible = false
			m.anim.active = false
			(_idle[s["key"]] as Array).append(m)
			_live.remove_at(i)
