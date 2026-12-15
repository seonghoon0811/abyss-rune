class_name ActorView
extends Node3D
## 규칙 개체 하나를 3D로 그린다. 위치·방향은 prev → 지금을 alpha로 보간.
## 0단계: 회색 캡슐 + 앞쪽 표시. 2단계에서 사람 모델·동작으로 바꾼다.

var entity: Entity


func setup(e: Entity, height: float, color: Color) -> void:
	entity = e
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = e.radius
	capsule.height = height
	body.mesh = capsule
	body.material_override = mat
	body.position.y = height * 0.5
	add_child(body)

	# 앞쪽(+X) 표시: 몸을 돌리는 게 보이도록.
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(e.radius * 0.9, 0.18, 0.22)
	nose.mesh = box
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = color.lightened(0.45)
	nose.material_override = nose_mat
	nose.position = Vector3(e.radius * 0.85, height * 0.72, 0.0)
	add_child(nose)


func render(alpha: float) -> void:
	var p := entity.interp_pos(alpha)
	position = Vector3(p.x, 0.0, p.y)
	rotation.y = -entity.interp_facing(alpha)
	visible = entity.alive
