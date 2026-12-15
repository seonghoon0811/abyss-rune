class_name WebProbe
extends Node
## 웹 시험판 점검용 창구(웹에서만 동작). 브라우저 자동 조작 점검이 게임 상태를 읽을 수 있게
## window.__g1.state()를 만든다(웹 시험판 window.__q1의 후계). 게임 규칙에는 아무 영향 없음.
## Godot 콜백은 값을 돌려주지 못해서, 부르면 window.__g1.last에 JSON 글자를 써 두고 state()가 그것을 읽는다.

var _main: Node
var _cb: JavaScriptObject
var _g1: JavaScriptObject


func setup(main: Node) -> void:
	_main = main
	if not OS.has_feature("web"):
		return
	_cb = JavaScriptBridge.create_callback(_state)
	var win := JavaScriptBridge.get_interface("window")
	JavaScriptBridge.eval("window.__g1 = window.__g1 || {};", true)
	var g1: JavaScriptObject = win.get("__g1")
	g1.set("_pull", _cb)
	JavaScriptBridge.eval("window.__g1.state = function(){ window.__g1._pull(); return window.__g1.last; };", true)
	_g1 = g1


func _state(_args: Array) -> void:
	var world: World = _main.get("world")
	if world == null:
		_g1.set("last", "{}")
		return
	var p := world.player
	var hud: Hud = _main.get("hud")
	_g1.set("last", JSON.stringify({
		"tick": world.tick, "map": world.map.id, "zone": world.zone_id,
		"x": p.pos.x, "y": p.pos.y, "facing": p.facing, "speed": p.vel.length(),
		"path": p.path.size(), "fps": Engine.get_frames_per_second(),
		"playing": bool(_main.get("playing")),
		"gfx": (_main.get("view") as WorldView).graphics.level if _main.get("view") != null else -1,
		"script_ms": hud.cpu_ms if hud != null else -1.0, "draw_ms": hud.draw_ms if hud != null else -1.0,
		"gpu_ms": hud.gpu_ms if hud != null else -1.0,
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
	}))
