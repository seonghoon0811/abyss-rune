extends SceneTree
## 까마귀 동작 굽기(g1.3.834): 받아 온 다섯 동작(날갯짓·앉기·뛰기·날아오르기·서기)을 모든 까마귀가 나눠 써서,
## 죽을 때 날아오르고 기술마다 같은 날갯짓이 나왔다. 받은 날갯짓 한 바퀴를 밑으로 깔고 몸·날개·목·꼬리·다리의 열쇠를 얹어
## 30fps로 굽는다 → assets/characters/animals/crow_moves.res
##   godot --headless --path game -s res://tools/anim/crow_moves.gd
## 길이 단위 = 뼈대 단위(엉덩이 높이 0.50 · 날개 한쪽 1.9), 각도 = 도. 앞 = +Z, 위 = +Y, 왼쪽 = +X.
## pitch + = 앞이 낮아짐, yaw·side·nyaw·hyaw + = 왼쪽, roll + = 왼쪽이 들림, neck·head + = 고개 숙임, jaw = 부리 벌림, tail + = 꼬리 듦, leg + = 다리를 앞으로.
## beat = 날갯짓 크기(0 = 편 채 멈춤), rate = 초당 날갯짓. rise + = 날개 듦(0 = 등 위로 조금 든 채, 땅에 누운 몸은 -48쯤이 바닥), sweep + = 뒤로 젖힘, fold 0~1 = 접음, twist + = 앞깃을 세움(바람을 받음).
## 날개 칸 끝에 _l·_r을 붙이면 한쪽만. loop = 처음과 끝이 이어짐(길이 × rate가 정수여야 한다).

const OUT := "res://assets/characters/animals/crow_moves.res"
const DIR := "res://assets/characters/animals/"
const FPS := 30.0
const WING := ["rise", "sweep", "fold", "twist"]
const NUM := ["up", "fwd", "side", "yaw", "pitch", "roll", "neck", "nyaw", "head", "hyaw", "jaw", "tail", "leg", "beat", "rate"]

const CLIPS := {
	# 보통 시체 까마귀
	"z_idle": {"loop": true, "bob": 0.05, "keys": [{"t": 0.0, "pitch": -26, "neck": 14, "head": 16, "tail": -16, "leg": 12, "beat": 0.9, "rate": 2.4}, {"t": 0.625, "hyaw": 10}, {"t": 1.25, "hyaw": 0}]},
	"z_walk": {"loop": true, "bob": 0.05, "keys": [{"t": 0.0, "pitch": -10, "neck": 6, "head": 8, "tail": -6, "leg": -8, "beat": 0.95, "rate": 2.4}, {"t": 1.25}]},
	"z_run": {"loop": true, "bob": 0.04, "keys": [{"t": 0.0, "pitch": 8, "neck": -6, "head": -4, "leg": -60, "sweep": 10, "beat": 1.0, "rate": 3.2}, {"t": 0.625}]},
	"crow_dive": {"keys": [{"t": 0.0, "pitch": -26, "neck": 14, "head": 16, "leg": 12, "beat": 0.9, "rate": 2.4},
		{"t": 0.2, "pitch": -34, "rise": 26, "twist": 12, "beat": 0.2, "jaw": 10}, {"t": 0.4, "pitch": 38, "fold": 0.6, "rise": 14, "leg": -20, "neck": -18, "head": -20, "beat": 0.0},
		{"t": 0.56, "pitch": -30, "fold": 0.0, "rise": 30, "twist": 30, "sweep": -14, "leg": 70, "jaw": 24, "tail": -30}, {"t": 0.7, "rise": -26, "pitch": -12, "head": 24, "jaw": 4},
		{"t": 1.2, "pitch": -26, "neck": 14, "head": 16, "tail": -16, "leg": 12, "rise": 0, "twist": 0, "sweep": 0, "beat": 0.9, "rate": 2.8}]},
	"hit_chest": {"keys": [{"t": 0.0, "pitch": -26, "neck": 14, "head": 16, "leg": 12, "beat": 0.7, "rate": 2.4},
		{"t": 0.07, "pitch": -48, "fwd": -0.16, "roll": 12, "neck": -14, "head": -10, "jaw": 26, "fold": 0.3, "rise": 18, "leg": 40, "beat": 0.1},
		{"t": 0.2, "roll": -14, "yaw": -10, "fold": 0.1, "rise": -10}, {"t": 0.5, "pitch": -26, "fwd": 0.0, "roll": 0, "yaw": 0, "neck": 14, "head": 16, "jaw": 0, "fold": 0.0, "rise": 0, "leg": 12, "beat": 0.9, "rate": 3.2}]},
	"hit_head": {"keys": [{"t": 0.0, "pitch": -26, "neck": 14, "head": 16, "leg": 12, "beat": 0.7, "rate": 2.4},
		{"t": 0.07, "yaw": 26, "roll": 24, "nyaw": 34, "hyaw": 26, "jaw": 20, "side": 0.1, "fold_l": 0.5, "rise_r": 24, "beat": 0.1},
		{"t": 0.22, "yaw": 8, "roll": -18, "nyaw": -8, "hyaw": -10, "fold_l": 0.0, "rise_l": 22, "rise_r": -14}, {"t": 0.5, "yaw": 0, "roll": 0, "nyaw": 0, "hyaw": 0, "jaw": 0, "side": 0.0, "rise": 0, "beat": 0.9, "rate": 3.2}]},
	"knockback": {"keys": [{"t": 0.0, "pitch": -26, "neck": 14, "head": 16, "leg": 12, "beat": 0.5, "rate": 2.4},
		{"t": 0.1, "pitch": -80, "fwd": -0.2, "neck": 30, "head": 24, "jaw": 34, "fold": 0.35, "rise": 34, "sweep": -26, "leg": 66, "beat": 0.0}, {"t": 0.34, "pitch": -104, "up": -0.3, "roll": 30, "yaw": 24},
		{"t": 0.62, "pitch": -40, "up": -0.42, "roll": -16, "yaw": -6, "fold": 0.0, "rise": -24, "sweep": 0, "jaw": 8, "leg": 20, "beat": 0.6, "rate": 3.6},
		{"t": 1.0, "pitch": -26, "fwd": 0.0, "up": 0.0, "roll": 0, "yaw": 0, "neck": 14, "head": 16, "jaw": 0, "rise": 0, "leg": 12, "beat": 0.95}]},
	# 떨어지는 까마귀 둘: 옆으로 돌며 처박힘 · 뒤집혀 등으로 떨어짐
	"death_a": {"keys": [{"t": 0.0, "pitch": -26, "neck": 10, "head": 10, "leg": 12, "beat": 0.4, "rate": 2.4},
		{"t": 0.12, "pitch": 10, "roll": 40, "nyaw": -30, "jaw": 30, "fold_l": 0.7, "rise_r": 46, "beat": 0.0}, {"t": 0.36, "pitch": 44, "roll": 96, "yaw": -70, "rise_r": 66, "fold_r": 0.3, "leg": 40, "neck": 30},
		{"t": 0.55, "pitch": 14, "roll": 118, "yaw": -96, "up": -0.34, "rise_r": 24, "fold_l": 0.9, "head": 44}, {"t": 0.64, "up": -0.27, "roll": 104, "rise_r": 42, "neck": 50},
		{"t": 0.82, "up": -0.36, "roll": 96, "rise_r": 6, "fold_r": 0.5, "leg": 60, "jaw": 18, "neck": 58, "head": 50}, {"t": 1.5, "rise_r": -8, "fold_r": 0.6}]},
	"death_b": {"keys": [{"t": 0.0, "pitch": -26, "neck": 10, "head": 10, "leg": 12, "beat": 0.4, "rate": 2.4},
		{"t": 0.14, "pitch": -70, "jaw": 36, "neck": -20, "head": -30, "rise": 40, "sweep": -20, "beat": 0.0}, {"t": 0.36, "pitch": -140, "yaw": 20, "rise": 56, "fold": 0.3, "leg": 50},
		{"t": 0.55, "pitch": -174, "up": -0.36, "rise": -46, "fold": 0.35, "yaw": 34}, {"t": 0.64, "up": -0.28, "rise": -72, "leg": 74}, {"t": 0.84, "up": -0.37, "rise": -42, "fold": 0.45, "leg": 30, "nyaw": 40, "head": 30, "jaw": 14},
		{"t": 1.0, "leg": 52}, {"t": 1.14, "leg": 34}, {"t": 1.5, "leg": 38, "nyaw": 46}]},

	# 검은 깃 어미: 몸이 크고 무거워 느리고 깊게 젓는다. 목을 낮게 빼고 다리를 늘어뜨린다
	"mc_idle": {"loop": true, "bob": 0.09, "keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "tail": -26, "leg": 22, "twist": 8, "beat": 1.15, "rate": 1.5}, {"t": 1.0, "nyaw": 12, "hyaw": 10, "roll": 4}, {"t": 2.0, "nyaw": 0, "hyaw": 0, "roll": 0}]},
	"mc_walk": {"loop": true, "bob": 0.08, "keys": [{"t": 0.0, "pitch": -14, "neck": 22, "head": 2, "tail": -10, "leg": -4, "beat": 1.1, "rate": 1.6}, {"t": 0.625, "roll": 5}, {"t": 1.25, "roll": 0}]},
	"mc_run": {"loop": true, "bob": 0.07, "keys": [{"t": 0.0, "pitch": 10, "neck": -4, "head": -2, "leg": -54, "sweep": 12, "beat": 1.2, "rate": 2.0}, {"t": 1.0}]},
	"mc_hit": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 0.8, "rate": 1.5},
		{"t": 0.08, "pitch": -46, "neck": 4, "head": 24, "nyaw": -22, "jaw": 22, "fold_r": 0.4, "rise_l": 16, "leg": 40, "beat": 0.2}, {"t": 0.24, "roll": 9, "nyaw": 8, "rise_l": -12, "fold_r": 0.0},
		{"t": 0.56, "pitch": -34, "roll": 0, "neck": 34, "head": 10, "nyaw": 0, "jaw": 0, "rise": 0, "leg": 22, "beat": 1.1, "rate": 2.4}]},
	"mc_reel": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 0.6, "rate": 1.5},
		{"t": 0.14, "pitch": -72, "fwd": -0.2, "neck": -10, "head": -24, "jaw": 40, "rise": 40, "sweep": -22, "fold": 0.2, "leg": 64, "beat": 0.0}, {"t": 0.42, "roll": 26, "yaw": 18, "up": -0.36, "rise_l": -8, "rise_r": 52, "fold_l": 0.6},
		{"t": 0.7, "roll": -22, "yaw": -10, "up": -0.55, "pitch": -46, "rise": -26, "fold": 0.0, "sweep": 0, "neck": 40, "head": 20, "jaw": 12, "beat": 0.5, "rate": 3.0},
		{"t": 1.2, "pitch": -34, "roll": 0, "yaw": 0, "fwd": 0.0, "up": 0.0, "rise": 0, "neck": 34, "head": 10, "jaw": 0, "leg": 22, "beat": 1.15, "rate": 2.4}]},
	# 그림자 위로 떨어지기(닿음 1.75): 무겁게 세 번 저어 오르고, 날개를 반쯤 접어 떨어지다 발톱을 앞으로 내밀며 내리찍는다
	"mc_drop": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "tail": -26, "leg": 22, "beat": 1.15, "rate": 1.8},
		{"t": 0.34, "up": -0.28, "pitch": -22, "neck": 44, "rise": 34, "twist": 16, "beat": 0.3}, {"t": 0.74, "up": 0.0, "pitch": -66, "rise": -14, "neck": 4, "head": 30, "leg": -30, "beat": 1.2, "rate": 3.4},
		{"t": 1.06, "pitch": -52, "up": 0.2, "rise": 10, "jaw": 20}, {"t": 1.24, "pitch": 20, "rise": 24, "fold": 0.45, "beat": 0.0, "neck": 20, "head": 10}, {"t": 1.46, "pitch": 62, "fold": 0.78, "rise": 10, "neck": -20, "head": -34, "leg": -50, "up": 0.0},
		{"t": 1.64, "pitch": -28, "fold": 0.1, "rise": 42, "twist": 34, "sweep": -22, "leg": 76, "tail": -44, "jaw": 30, "up": -0.7}, {"t": 1.75, "pitch": -8, "rise": 6, "leg": 44, "up": -1.24, "neck": 30, "head": 30, "jaw": 6},
		{"t": 1.9, "rise": -20, "up": -1.3, "pitch": 10, "twist": 0, "sweep": 0, "neck": 50, "head": 20}, {"t": 2.1, "rise": 24, "fold": 0.0, "pitch": -20, "nyaw": 16, "jaw": 24},
		{"t": 2.6, "up": 0.0, "pitch": -34, "rise": 0, "neck": 34, "head": 10, "nyaw": 0, "jaw": 0, "tail": -26, "leg": 22, "beat": 1.2, "rate": 3.0}]},
	# 떼 부르고 내리꽂기(부름 0.8, 닿음 2.5): 목을 하늘로 빼 두 번 울고, 몸을 납작하게 눕혀 땅에 붙어 훑고 지나간다
	"mc_flock": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 1.15, "rate": 1.6},
		{"t": 0.36, "pitch": -26, "neck": 56, "head": 40, "rise": -12, "beat": 0.7}, {"t": 0.6, "pitch": -56, "neck": -46, "head": -36, "jaw": 42, "rise": 30, "twist": 14, "sweep": -10}, {"t": 0.82, "neck": -34, "jaw": 12}, {"t": 0.98, "neck": -50, "jaw": 46, "rise": 36}, {"t": 1.26, "neck": -30, "jaw": 8},
		{"t": 1.6, "pitch": -40, "up": 0.24, "fwd": -0.3, "neck": 30, "head": 26, "rise": 38, "sweep": 6, "jaw": 0, "beat": 0.3}, {"t": 2.1, "up": 0.3, "fwd": -0.42, "pitch": -30, "rise": 44, "leg": -30, "beat": 0.1},
		{"t": 2.34, "up": -0.7, "fwd": 0.0, "pitch": 26, "rise": 10, "fold": 0.5, "sweep": 20, "neck": -20, "head": -8, "leg": -60, "beat": 0.0}, {"t": 2.5, "up": -1.05, "pitch": 2, "fwd": 0.3, "jaw": 40, "neck": -4, "fold": 0.25, "rise": 14},
		{"t": 2.72, "up": -0.95, "pitch": -18, "jaw": 0, "head": 18, "fold": 0.0, "sweep": 0, "rise": 26, "twist": 20, "beat": 0.2, "rate": 3.0}, {"t": 3.4, "up": 0.0, "fwd": 0.0, "pitch": -34, "neck": 34, "head": 10, "rise": 0, "twist": 0, "leg": 22, "beat": 1.2}]},
	# 깃 날리기(닿기 시작 1.2): 몸을 말아 두 날개를 등 뒤로 모으고, 앞으로 후려쳐 깃을 뿌린다
	"mc_plume": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 1.15, "rate": 1.6},
		{"t": 0.46, "pitch": -58, "up": 0.14, "fwd": -0.2, "neck": 48, "head": 26, "rise": 42, "sweep": 34, "leg": 40, "beat": 0.15}, {"t": 0.96, "rise": 54, "sweep": 46, "fold": 0.12, "fwd": -0.3, "pitch": -64},
		{"t": 1.2, "pitch": -6, "fwd": 0.24, "up": -0.12, "rise": -8, "sweep": -52, "fold": 0.0, "twist": 26, "neck": -10, "head": -16, "jaw": 36, "leg": -20}, {"t": 1.38, "rise": -34, "sweep": -58, "pitch": 6},
		{"t": 1.7, "rise": 0, "sweep": 0, "twist": 0, "pitch": -26, "fwd": 0.0, "up": -0.2, "neck": 34, "head": 10, "jaw": 8, "leg": 22, "beat": 0.9, "rate": 2.6}, {"t": 2.4, "up": 0.0, "pitch": -34, "jaw": 0, "beat": 1.15}]},
	# 두 날개로 몰아치기(1.0 · 1.75): 낮게 내려와 오른 날개로 쓸고, 몸을 세워 두 날개를 한꺼번에 앞으로 친다
	"mc_wing": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 1.1, "rate": 1.8},
		{"t": 0.5, "up": -0.75, "yaw": -34, "roll": 22, "rise_r": 16, "sweep_r": 58, "rise_l": 26, "nyaw": 26, "beat": 0.2}, {"t": 0.8, "yaw": -44, "sweep_r": 68, "up": -0.85},
		{"t": 1.0, "yaw": 26, "roll": -18, "sweep_r": -40, "rise_r": -10, "twist_r": 24, "sweep_l": 24, "nyaw": -14, "jaw": 24, "fwd": 0.16}, {"t": 1.16, "yaw": 46, "sweep_r": -62},
		{"t": 1.5, "yaw": 0, "roll": 0, "nyaw": 0, "pitch": -72, "up": -0.62, "fwd": -0.14, "rise": 34, "sweep": 52, "twist": 0, "neck": 52, "head": 34, "leg": 56, "jaw": 0},
		{"t": 1.75, "pitch": -30, "fwd": 0.3, "rise": 0, "sweep": -58, "twist": 34, "neck": 4, "head": 0, "jaw": 44, "leg": 74}, {"t": 1.92, "rise": -30, "sweep": -50, "pitch": -20},
		{"t": 2.5, "up": 0.0, "fwd": 0.0, "pitch": -34, "rise": 0, "sweep": 0, "twist": 0, "neck": 34, "head": 10, "jaw": 0, "leg": 22, "beat": 1.2, "rate": 2.8}]},
	# 깃으로 두른 자리(뿌림 0.95, 꿰뚫음 3.2): 뱅글 돌며 깃을 흩고, 높이 떠 노려보다가 그 한가운데를 꿰뚫고 지나간다
	"mc_ring": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 1.1, "rate": 1.8},
		{"t": 0.4, "yaw": -40, "roll": 20, "rise": 10, "fold": 0.35, "up": -0.12, "beat": 0.1}, {"t": 0.95, "yaw": 180, "roll": -26, "fold": 0.0, "rise": 16, "twist": 14, "up": 0.24, "jaw": 30, "neck": 10}, {"t": 1.4, "yaw": 360, "roll": 0, "rise": 6, "twist": 0, "up": 0.36, "jaw": 0, "beat": 0.6, "rate": 2.0},
		{"t": 1.7, "neck": 50, "head": 30, "pitch": -40, "beat": 1.0}, {"t": 2.5, "up": 0.4, "nyaw": 8}, {"t": 2.86, "nyaw": 0, "pitch": -58, "fwd": -0.36, "rise": 46, "neck": 40, "beat": 0.1, "leg": -20},
		{"t": 3.06, "pitch": 34, "fold": 0.72, "rise": 12, "up": -0.55, "fwd": 0.0, "neck": -22, "head": -14, "leg": -60, "beat": 0.0}, {"t": 3.2, "pitch": 6, "up": -1.0, "jaw": 34, "roll": 34},
		{"t": 3.44, "up": -0.8, "pitch": -24, "fold": 0.0, "rise": 28, "twist": 24, "roll": -10, "jaw": 0, "neck": 20, "beat": 0.2, "rate": 3.0}, {"t": 4.1, "up": 0.0, "pitch": -34, "roll": 0, "rise": 0, "twist": 0, "neck": 34, "head": 10, "leg": 22, "beat": 1.2}]},
	# 마지막: 한쪽 날개가 꺾여 맴돌며 떨어지고, 땅에서 두 번 퍼덕이다 날개를 덮고 엎어진다
	"la_beast_crow": {"keys": [{"t": 0.0, "pitch": -34, "neck": 34, "head": 10, "leg": 22, "beat": 0.6, "rate": 2.0},
		{"t": 0.16, "pitch": -60, "neck": -40, "head": -30, "jaw": 46, "rise": 40, "beat": 0.0}, {"t": 0.36, "yaw": 80, "roll": 46, "fold_l": 0.8, "rise_r": 56, "pitch": -20, "leg": 50}, {"t": 0.52, "yaw": 150, "roll": 30, "pitch": 24, "up": -0.3, "rise_r": 40, "neck": 10},
		{"t": 0.64, "yaw": 168, "roll": 12, "pitch": 14, "up": -0.36, "rise": -50, "fold_l": 0.5, "leg": -70, "jaw": 20, "head": 20}, {"t": 0.95, "pitch": -4, "up": -0.3, "rise_r": 6, "rise_l": -30, "neck": 10, "head": -10}, {"t": 1.15, "rise_r": -58, "up": -0.34}, {"t": 1.5, "rise_r": -8, "neck": -10, "jaw": 34, "nyaw": -20}, {"t": 1.75, "rise_r": -56},
		{"t": 2.4, "pitch": 6, "up": -0.37, "neck": 44, "head": 36, "nyaw": -34, "jaw": 12, "rise": -48, "sweep_r": 16, "fold": 0.35, "roll": 5, "leg": -84}, {"t": 3.2, "neck": 52, "fold": 0.42, "jaw": 8}]},
}

var _sk: Skeleton3D
var _ap: AnimationPlayer
var _lq: Array[Quaternion] = []
var _g: Array[Transform3D] = []
var _mid := 0.0   ## 날갯짓 한 바퀴에서 날개가 가장 판판한 때


func _initialize() -> void:
	var inst := (load(DIR + "crow.glb") as PackedScene).instantiate()
	root.add_child(inst)
	_sk = inst.find_child("Skeleton3D", true, false)
	_ap = AnimationPlayer.new()
	inst.add_child(_ap)
	var g := (load(DIR + "anim_crow_flap.glb") as PackedScene).instantiate()
	var p: AnimationPlayer = g.find_child("AnimationPlayer", true, false)
	var src := AnimationLibrary.new()
	src.add_animation("flap", p.get_animation(p.get_animation_list()[0]).duplicate())
	g.free()
	_ap.add_animation_library("", src)
	_lq.resize(_sk.get_bone_count())
	_g.resize(_sk.get_bone_count())
	_find_flat()
	var lib := AnimationLibrary.new()
	for n: String in CLIPS:
		lib.add_animation(n, _bake(CLIPS[n]))
	(load("res://tools/anim/trim_keys.gd") as GDScript).call("trim", lib)
	print("%d개 저장 %s" % [CLIPS.size(), error_string(ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS))])
	quit()


func _flap(phase: float) -> void:
	_ap.play("flap")
	_ap.seek(fposmod(phase, 1.0) * _ap.get_animation("flap").length, true)


func _find_flat() -> void:
	var best := INF
	for i in 40:
		_flap(float(i) / 40.0)
		var a := _sk.get_bone_global_pose(_sk.find_bone("wing_1_L")).origin
		var b := _sk.get_bone_global_pose(_sk.find_bone("wing_tip_L")).origin
		if absf(b.y - a.y) < best:
			best = absf(b.y - a.y)
			_mid = float(i) / 40.0


func _bake(c: Dictionary) -> Animation:
	var keys := _fill(c["keys"])
	var a := Animation.new()
	a.length = float(keys[-1]["t"])
	a.loop_mode = Animation.LOOP_LINEAR if bool(c.get("loop", false)) else Animation.LOOP_NONE
	var hip := _sk.find_bone("hips")
	var pt := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pt, "Armature/Skeleton3D:hips")
	var tr := PackedInt32Array()
	for b in _sk.get_bone_count():
		var ti := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(ti, "Armature/Skeleton3D:" + _sk.get_bone_name(b))
		tr.append(ti)
	var n := roundi(a.length * FPS)
	var phase := _mid
	for i in n + 1:
		var t := a.length * float(i) / float(n)
		var k := _at(keys, t)
		if i > 0:
			phase += float(k["rate"]) * a.length / float(n)
		_flap(_mid)
		for b in _sk.get_bone_count():
			_lq[b] = _sk.get_bone_pose_rotation(b)
		_flap(phase)
		var beat := float(k["beat"])
		for b in _sk.get_bone_count():
			_lq[b] = _lq[b].slerpni(_sk.get_bone_pose_rotation(b), beat).normalized()
		k["up"] = float(k["up"]) + float(c.get("bob", 0.0)) * sin(TAU * (phase - _mid) + 0.6)   # 날개를 내리칠 때 몸이 뜬다
		a.position_track_insert_key(pt, t, _pose(k, hip))
		for b in _sk.get_bone_count():
			a.rotation_track_insert_key(tr[b], t, _lq[b].normalized())
	return a


## 열쇠마다 빠진 칸은 앞 열쇠 값을 잇는다. 날개 칸은 양쪽(_l·_r)으로 나눠 적는다.
func _fill(src: Array) -> Array[Dictionary]:
	var prev := {}
	for f: String in NUM:
		prev[f] = 0.0
	for f: String in WING:
		prev[f + "_l"] = 0.0
		prev[f + "_r"] = 0.0
	var out: Array[Dictionary] = []
	for raw: Dictionary in src:
		var k := prev.duplicate()
		for f: String in raw:
			if f in WING:
				k[f + "_l"] = float(raw[f])
				k[f + "_r"] = float(raw[f])
		for f: String in raw:
			if f not in WING:
				assert(f == "t" or k.has(f), "모르는 칸 " + f)
				k[f] = float(raw[f])
		out.append(k)
		prev = k
	return out


func _at(keys: Array[Dictionary], t: float) -> Dictionary:
	var i := 0
	while i + 2 < keys.size() and float(keys[i + 1]["t"]) <= t:
		i += 1
	var a := keys[i]
	var b := keys[i + 1]
	var u := smoothstep(0.0, 1.0, (t - float(a["t"])) / maxf(float(b["t"]) - float(a["t"]), 1e-4))
	var o := {}
	for f: String in a:
		o[f] = lerpf(a[f], b[f], u)
	return o


func _local(b: int) -> Transform3D:
	return Transform3D(Basis(_lq[b]), _sk.get_bone_pose_position(b))


func _solve_from(b: int) -> void:
	var p := _sk.get_bone_parent(b)
	_g[b] = _local(b) if p < 0 else _g[p] * _local(b)
	for c in _sk.get_bone_children(b):
		_solve_from(c)


## 뼈를 뼈대 공간 축으로 돌린다.
func _spin(bone: String, axis: Vector3, deg: float) -> void:
	if absf(deg) < 1e-4:
		return
	var b := _sk.find_bone(bone)
	var p := _sk.get_bone_parent(b)
	var q := Quaternion(axis, deg_to_rad(deg)) * _g[b].basis.get_rotation_quaternion()
	_lq[b] = (_g[p].basis.get_rotation_quaternion().inverse() * q).normalized()
	_solve_from(b)


## 열쇠 자세를 얹는다. 돌려줌 = 엉덩이 뼈의 자리.
func _pose(k: Dictionary, hip: int) -> Vector3:
	for b in _sk.get_bone_count():
		if _sk.get_bone_parent(b) < 0:
			_solve_from(b)
	for s: String in ["l", "r"]:
		var m := 1.0 if s == "l" else -1.0
		var w := "wing_%d_" + s.to_upper()
		var fold := float(k["fold_" + s])
		_spin(w % 1, Vector3.RIGHT, -float(k["twist_" + s]))
		_spin(w % 1, Vector3.UP, m * (float(k["sweep_" + s]) - 42.0 * fold))
		_spin(w % 3, Vector3.UP, m * 128.0 * fold)
		_spin(w % 4, Vector3.UP, -m * 30.0 * fold)
		_spin(w % 5, Vector3.UP, m * 34.0 * fold)
		_spin(w % 1, Vector3.BACK, m * (float(k["rise_" + s]) - 34.0 * fold))   # 접으면 손목이 들리는 만큼 내린다
		_spin("UpperLeg_" + s.to_upper(), Vector3.RIGHT, -float(k["leg"]))
	for n: String in ["spine_2", "spine_3"]:
		_spin(n, Vector3.RIGHT, float(k["neck"]) * 0.5)
		_spin(n, Vector3.UP, float(k["nyaw"]) * 0.5)
	_spin("head", Vector3.RIGHT, float(k["head"]))
	_spin("head", Vector3.UP, float(k["hyaw"]))
	_spin("mouth_lower", Vector3.RIGHT, float(k["jaw"]))
	_spin("tail_1", Vector3.RIGHT, float(k["tail"]))
	var at := _g[hip].origin + Vector3(float(k["side"]), float(k["up"]), float(k["fwd"]))
	_spin("hips", Vector3.BACK, float(k["roll"]))
	_spin("hips", Vector3.RIGHT, float(k["pitch"]))
	_spin("hips", Vector3.UP, float(k["yaw"]))
	return _g[_sk.get_bone_parent(hip)].affine_inverse() * at
