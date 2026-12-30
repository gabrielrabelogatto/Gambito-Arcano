class_name JudgePatrol3D
extends Node3D
## Juiz 3D que patrulha o salão ao redor da mesa e aumenta a vigilância conforme a suspeita sobe.

signal watch_state_changed(is_watching_table: bool, status_text: String)

@export var patrol_speed: float = 0.55
@export var table_center: Vector3 = Vector3.ZERO

var waypoints: Array[Vector3] = [
	Vector3(-1.35, -0.45, -1.25),
	Vector3(0.0, -0.45, -1.35),
	Vector3(1.35, -0.45, -1.15),
	Vector3(1.15, -0.45, -0.15),
	Vector3(-1.15, -0.45, -0.15),
]

var _current_wp: int = 0
var _pause_timer: float = 0.0
var _watching_table: bool = false
var _suspicion: float = 0.0
var _indicator_mat: StandardMaterial3D


func _ready() -> void:
	_build_visual()
	position = waypoints[0]
	_update_watch_state(false)


func _process(delta: float) -> void:
	if _pause_timer > 0.0:
		_pause_timer -= delta
		if _watching_table:
			_face_point(table_center, delta * 4.0)
		return

	var target: Vector3 = waypoints[_current_wp]
	var to_target: Vector3 = target - position
	to_target.y = 0.0

	if to_target.length() < 0.08:
		# Chegou no waypoint: decide se inspeciona a mesa
		var is_close_wp: bool = _current_wp == 1 or _current_wp == 3 or _current_wp == 4
		var inspect_chance: float = 0.45 + clampf(_suspicion / 160.0, 0.0, 0.45)
		if is_close_wp and randf() < inspect_chance:
			_update_watch_state(true)
			_pause_timer = randf_range(2.2, 4.0) + (_suspicion / 60.0)
		else:
			_update_watch_state(false)
			_pause_timer = randf_range(1.0, 2.2)

		_current_wp = (_current_wp + 1) % waypoints.size()
	else:
		_update_watch_state(false)
		var speed_mult: float = 1.0 + (_suspicion / 200.0)
		position += to_target.normalized() * patrol_speed * speed_mult * delta
		_face_point(target, delta * 5.0)


func set_suspicion(value: float) -> void:
	_suspicion = value


func is_watching_table() -> bool:
	return _watching_table


func get_status_label() -> String:
	return "Inspecionando Mesa!" if _watching_table else "Patrulhando Longe"


func _update_watch_state(watching: bool) -> void:
	if _watching_table == watching and _indicator_mat != null:
		return
	_watching_table = watching
	if _indicator_mat != null:
		_indicator_mat.albedo_color = Color(1.0, 0.25, 0.2) if watching else Color(0.25, 0.85, 0.45)
		_indicator_mat.emission = Color(1.0, 0.2, 0.15) if watching else Color(0.2, 0.75, 0.4)
	watch_state_changed.emit(_watching_table, get_status_label())


func _face_point(world_point: Vector3, weight: float) -> void:
	var flat_target := Vector3(world_point.x, position.y, world_point.z)
	if flat_target.distance_to(position) < 0.01:
		return
	var target_xform: Transform3D = transform.looking_at(flat_target, Vector3.UP)
	transform.basis = transform.basis.slerp(target_xform.basis, clampf(weight, 0.0, 1.0))


func _build_visual() -> void:
	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color(0.10, 0.11, 0.14)
	suit_mat.roughness = 0.65

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.72, 0.58, 0.48)
	head_mat.roughness = 0.6

	_indicator_mat = StandardMaterial3D.new()
	_indicator_mat.albedo_color = Color(0.25, 0.85, 0.45)
	_indicator_mat.emission_enabled = true
	_indicator_mat.emission = Color(0.2, 0.75, 0.4)
	_indicator_mat.emission_energy_multiplier = 2.0

	# Corpo do Juiz
	var body := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.14
	body_mesh.bottom_radius = 0.19
	body_mesh.height = 1.15
	body.mesh = body_mesh
	body.material_override = suit_mat
	body.position = Vector3(0.0, 0.58, 0.0)
	add_child(body)

	# Cabeça
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.11
	head_mesh.height = 0.22
	head.mesh = head_mesh
	head.material_override = head_mat
	head.position = Vector3(0.0, 1.26, 0.0)
	add_child(head)

	# Distintivo / indicador de vigilância flutuante discreto
	var badge := MeshInstance3D.new()
	var badge_mesh := SphereMesh.new()
	badge_mesh.radius = 0.032
	badge_mesh.height = 0.064
	badge.mesh = badge_mesh
	badge.material_override = _indicator_mat
	badge.position = Vector3(0.0, 1.46, 0.0)
	add_child(badge)
