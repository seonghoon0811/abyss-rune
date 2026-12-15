class_name World
extends RefCounted
## 규칙 세계. 노드·화면·입력 장치를 모른다 → 화면 없이 봇이 빠르게 돌릴 수 있다.
## step()은 정확히 1/hz초를 진행한다. 같은 시드 + 같은 명령 = 같은 결과.

var data: GameData
var rng: Rng
var events := SimEvents.new()
var dt: float
var tick: int = 0
var time: float = 0.0

var player: Player
var _next_id: int = 1


func _init(game_data: GameData, seed_value: int) -> void:
	data = game_data
	rng = Rng.new(seed_value)
	dt = 1.0 / data.num("sim.hz")
	player = Player.new(data)
	_register(player)
	player.teleport(Vector2.ZERO)


func step(cmd: PlayerCmd) -> void:
	player.save_prev()
	player.tick(cmd, dt)
	tick += 1
	time = float(tick) * dt


func _register(e: Entity) -> void:
	e.id = _next_id
	_next_id += 1
