class_name OpponentPresence3D
extends Node3D
## Representação 3D do oponente sentado à mesa e máquina de estados de direção do olhar.

signal gaze_changed(state_name: String, is_watching: bool)

enum GazeState {
	OLHANDO_TABULEIRO,
	OLHANDO_RELOGIO,
	ANOTANDO_LANCE,
	OLHANDO_JOGADOR,
}

var current_gaze: GazeState = GazeState.OLHANDO_TABULEIRO
var suspicion_level: float = 0.0

var _head_pivot: Node3D
var _eye_glow_mat: StandardMaterial3D
var _state_timer: float = 2.8


func _ready() -> void:
	_build_visual()
	_pick_next_gaze()


func _process(delta: float) -> void:
	_state_timer -= delta
	if _state_timer <= 0.0:
		_pick_next_gaze()


func set_suspicion(value: float) -> void:
	suspicion_level = value


func is_watching() -> bool:
	return current_gaze == GazeState.OLHANDO_TABULEIRO or current_gaze == GazeState.OLHANDO_JOGADOR


func get_gaze_label() -> String:
	match current_gaze:
		GazeState.OLHANDO_TABULEIRO:
			return "Olhando Tabuleiro"
		GazeState.OLHANDO_RELOGIO:
			return "Olhando Relógio (Distraído)"
		GazeState.ANOTANDO_LANCE:
			return "Anotando Planilha (Distraído)"
		GazeState.OLHANDO_JOGADOR:
			return "Te Encarando!"
		_:
			return "Observando"


func _pick_next_gaze() -> void:
	var roll: float = randf()
	# Quanto maior a suspeita, maior a chance de ficar encarando você ou o tabuleiro
	var watch_bias: float = clampf(suspicion_level / 150.0, 0.0, 0.45)

	if roll < 0.25 + watch_bias:
		current_gaze = GazeState.OLHANDO_JOGADOR
		_state_timer = randf_range(2.2, 3.8)
	elif roll < 0.55 + watch_bias * 0.5:
		current_gaze = GazeState.OLHANDO_TABULEIRO
		_state_timer = randf_range(2.5, 4.2)
	elif roll < 0.78:
		current_gaze = GazeState.OLHANDO_RELOGIO
		_state_timer = randf_range(2.4, 4.0)
	else:
		current_gaze = GazeState.ANOTANDO_LANCE
		_state_timer = randf_range(2.6, 4.5)

	_animate_head_to_gaze()
	gaze_changed.emit(get_gaze_label(), is_watching())


func _animate_head_to_gaze() -> void:
	if _head_pivot == null:
		return
	var target_rot := Vector3.ZERO
	match current_gaze:
		GazeState.OLHANDO_TABULEIRO:
			target_rot = Vector3(deg_to_rad(22.0), 0.0, 0.0)
		GazeState.OLHANDO_RELOGIO:
			target_rot = Vector3(deg_to_rad(14.0), deg_to_rad(-36.0), 0.0)
		GazeState.ANOTANDO_LANCE:
			target_rot = Vector3(deg_to_rad(32.0), deg_to_rad(30.0), 0.0)
		GazeState.OLHANDO_JOGADOR:
			target_rot = Vector3(deg_to_rad(-4.0), 0.0, 0.0)

	var tween: Tween = create_tween()
	tween.tween_property(_head_pivot, "rotation", target_rot, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if _eye_glow_mat != null:
		_eye_glow_mat.emission = Color(1.0, 0.3, 0.25) if current_gaze == GazeState.OLHANDO_JOGADOR else Color(0.85, 0.80, 0.65)


func _build_visual() -> void:
	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.16, 0.17, 0.23)
	coat_mat.roughness = 0.72

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.62, 0.50)
	skin_mat.roughness = 0.6

	_eye_glow_mat = StandardMaterial3D.new()
	_eye_glow_mat.albedo_color = Color(0.95, 0.9, 0.75)
	_eye_glow_mat.emission_enabled = true
	_eye_glow_mat.emission = Color(0.85, 0.80, 0.65)
	_eye_glow_mat.emission_energy_multiplier = 1.2

	# Tronco sentado
	var torso := MeshInstance3D.new()
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.14
	torso_mesh.bottom_radius = 0.18
	torso_mesh.height = 0.44
	torso.mesh = torso_mesh
	torso.material_override = coat_mat
	torso.position = Vector3(0.0, 0.14, 0.0)
	add_child(torso)

	# Cabeça articulada
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.42, 0.0)
	add_child(_head_pivot)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.105
	head_mesh.height = 0.22
	head.mesh = head_mesh
	head.material_override = skin_mat
	_head_pivot.add_child(head)

	# Olhos apontando para +Z (em direção ao jogador)
	for x_off in [-0.036, 0.036]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.014
		eye_mesh.height = 0.028
		eye.mesh = eye_mesh
		eye.material_override = _eye_glow_mat
		eye.position = Vector3(x_off, 0.015, 0.092)
		_head_pivot.add_child(eye)
