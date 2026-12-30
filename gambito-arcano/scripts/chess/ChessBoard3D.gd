class_name ChessBoard3D
extends Node3D
## Tabuleiro 3D interativo de Gambito Arcano com peças procedurais (substituíveis por .glb),
## seleção por Raycast no plano do tabuleiro, destaques arcanos/gelo e animações suaves.

signal promotion_requested(from_sq: int, to_sq: int, color: int)
signal status_updated(status_info: Dictionary, active_color: int)
signal spell_target_clicked(square: int)

@export var square_size: float = 0.08
@export var board_height: float = 0.02
@export var player_color: int = ChessState.WHITE
@export var ai_enabled: bool = true
@export var ai_depth: int = 2
@export var ai_mistake_chance: float = 0.08

var state: ChessState = ChessState.new()
var selected_square: int = -1
var selected_legal_moves: Array[Dictionary] = []
var last_move_from: int = -1
var last_move_to: int = -1
var oracle_hint_from: int = -1
var oracle_hint_to: int = -1
var is_spell_targeting: bool = false
var is_locked: bool = false
var is_game_over: bool = false
var pending_promotion_moves: Array[Dictionary] = []

var _squares_root: Node3D
var _highlights_root: Node3D
var _pieces_root: Node3D
var _piece_nodes: Dictionary = {} # square: int -> Node3D

var _mat_light_sq: StandardMaterial3D
var _mat_dark_sq: StandardMaterial3D
var _mat_frame: StandardMaterial3D
var _mat_white_piece: StandardMaterial3D
var _mat_black_piece: StandardMaterial3D
var _mat_highlight_select: StandardMaterial3D
var _mat_highlight_move: StandardMaterial3D
var _mat_highlight_capture: StandardMaterial3D
var _mat_highlight_last: StandardMaterial3D
var _mat_highlight_check: StandardMaterial3D
var _mat_highlight_oracle: StandardMaterial3D
var _mat_highlight_frozen: StandardMaterial3D


func _ready() -> void:
	_squares_root = _ensure_child_node("Squares")
	_highlights_root = _ensure_child_node("Highlights")
	_pieces_root = _ensure_child_node("Pieces")
	_init_materials()
	_build_board_geometry()
	reset_board()


func _unhandled_input(event: InputEvent) -> void:
	if is_locked or is_game_over:
		return
	if ai_enabled and state.side_to_move != player_color:
		return
	if not pending_promotion_moves.is_empty():
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var sq: int = _raycast_square_from_mouse(event.position)
		if is_spell_targeting:
			if sq != -1:
				spell_target_clicked.emit(sq)
			return

		if sq != -1:
			_handle_square_click(sq)
		else:
			_clear_selection()


func reset_board(fen: String = ChessState.START_FEN) -> void:
	state = ChessState.new(fen)
	selected_square = -1
	selected_legal_moves.clear()
	pending_promotion_moves.clear()
	last_move_from = -1
	last_move_to = -1
	oracle_hint_from = -1
	oracle_hint_to = -1
	is_spell_targeting = false
	is_locked = false
	is_game_over = false
	_rebuild_all_pieces()
	_refresh_highlights()
	_emit_current_status()


func set_oracle_hint(from_sq: int, to_sq: int) -> void:
	oracle_hint_from = from_sq
	oracle_hint_to = to_sq
	_refresh_highlights()


func refresh_visuals() -> void:
	_rebuild_all_pieces()
	_refresh_highlights()


func undo_player_turn() -> bool:
	if is_locked or state.move_history.is_empty():
		return false
	if ai_enabled and state.side_to_move == player_color and state.move_history.size() >= 2:
		ChessRules.undo_last_move(state)
		ChessRules.undo_last_move(state)
	else:
		ChessRules.undo_last_move(state)

	is_game_over = false
	selected_square = -1
	selected_legal_moves.clear()
	last_move_from = -1
	last_move_to = -1
	oracle_hint_from = -1
	oracle_hint_to = -1
	_rebuild_all_pieces()
	_refresh_highlights()
	_emit_current_status()
	return true


func confirm_promotion(promo_piece_type: int) -> void:
	if pending_promotion_moves.is_empty():
		return
	var chosen: Dictionary = pending_promotion_moves[0]
	for m in pending_promotion_moves:
		if ChessState.piece_type(int(m["promotion"])) == promo_piece_type:
			chosen = m
			break
	pending_promotion_moves.clear()
	_execute_move(chosen)


func square_to_world(square: int) -> Vector3:
	var coords: Vector2i = ChessState.square_to_coords(square)
	var x: float = (float(coords.x) - 3.5) * square_size
	var z: float = (float(coords.y) - 3.5) * square_size
	return Vector3(x, 0.0, z)


func _handle_square_click(sq: int) -> void:
	if selected_square != -1:
		var matching_moves: Array[Dictionary] = []
		for m in selected_legal_moves:
			if int(m["to"]) == sq:
				matching_moves.append(m)

		if matching_moves.size() == 1:
			_execute_move(matching_moves[0])
			return
		elif matching_moves.size() > 1:
			pending_promotion_moves = matching_moves
			var color: int = ChessState.piece_color(int(matching_moves[0]["piece"]))
			promotion_requested.emit(selected_square, sq, color)
			return

	var piece: int = state.get_piece(sq)
	if piece != ChessState.EMPTY and ChessState.piece_color(piece) == state.side_to_move:
		selected_square = sq
		selected_legal_moves = MoveGenerator.generate_legal_moves(state, sq)
		_refresh_highlights()
	else:
		_clear_selection()


func _execute_move(move: Dictionary) -> void:
	is_locked = true
	var from_sq: int = int(move["from"])
	var to_sq: int = int(move["to"])
	var moving_node: Node3D = _piece_nodes.get(from_sq, null)

	ChessRules.apply_move(state, move, true)
	last_move_from = from_sq
	last_move_to = to_sq
	oracle_hint_from = -1
	oracle_hint_to = -1
	selected_square = -1
	selected_legal_moves.clear()

	if moving_node != null and is_instance_valid(moving_node):
		var start_pos: Vector3 = moving_node.position
		var end_pos: Vector3 = square_to_world(to_sq)
		var mid_pos: Vector3 = start_pos.lerp(end_pos, 0.5) + Vector3(0.0, 0.045, 0.0)
		var tween: Tween = create_tween()
		tween.tween_property(moving_node, "position", mid_pos, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(moving_node, "position", end_pos, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tween.finished

	_rebuild_all_pieces()
	_refresh_highlights()
	EventBus.move_executed.emit(move)
	EventBus.turn_changed.emit(state.side_to_move)

	var status_info: Dictionary = _emit_current_status()
	var status_str: String = str(status_info["status"])
	if status_str != ChessRules.STATUS_ONGOING and status_str != ChessRules.STATUS_CHECK:
		is_game_over = true
		is_locked = false
		return

	is_locked = false

	if ai_enabled and state.side_to_move != player_color:
		_trigger_ai_turn()


func _trigger_ai_turn() -> void:
	is_locked = true
	await get_tree().create_timer(0.35).timeout
	if is_game_over or not is_inside_tree():
		is_locked = false
		return

	var ai_move: Dictionary = ChessAI.choose_best_move(state, ai_depth, ai_mistake_chance)
	if ai_move.is_empty():
		is_locked = false
		return
	_execute_move(ai_move)


func _emit_current_status() -> Dictionary:
	var info: Dictionary = ChessRules.get_game_status(state)
	var in_check: bool = str(info["status"]) == ChessRules.STATUS_CHECK or str(info["status"]) == ChessRules.STATUS_CHECKMATE
	EventBus.check_state_changed.emit(state.side_to_move, in_check)
	status_updated.emit(info, state.side_to_move)
	return info


func _clear_selection() -> void:
	selected_square = -1
	selected_legal_moves.clear()
	_refresh_highlights()


func _raycast_square_from_mouse(screen_pos: Vector2) -> int:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return -1

	var ray_origin: Vector3 = cam.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(screen_pos)
	var board_plane := Plane(global_transform.basis.y.normalized(), global_position.y)
	var hit = board_plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return -1

	var local_hit: Vector3 = to_local(hit)
	var col: int = int(floor((local_hit.x / square_size) + 4.0))
	var row: int = int(floor((local_hit.z / square_size) + 4.0))
	return ChessState.coords_to_square(col, row)


func _ensure_child_node(node_name: String) -> Node3D:
	var existing: Node = get_node_or_null(node_name)
	if existing is Node3D:
		return existing
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n


func _init_materials() -> void:
	_mat_light_sq = StandardMaterial3D.new()
	_mat_light_sq.albedo_color = Color(0.84, 0.76, 0.62)
	_mat_light_sq.roughness = 0.55

	_mat_dark_sq = StandardMaterial3D.new()
	_mat_dark_sq.albedo_color = Color(0.29, 0.19, 0.13)
	_mat_dark_sq.roughness = 0.48

	_mat_frame = StandardMaterial3D.new()
	_mat_frame.albedo_color = Color(0.16, 0.10, 0.07)
	_mat_frame.roughness = 0.4
	_mat_frame.metallic = 0.08

	_mat_white_piece = StandardMaterial3D.new()
	_mat_white_piece.albedo_color = Color(0.93, 0.89, 0.80)
	_mat_white_piece.roughness = 0.32
	_mat_white_piece.metallic = 0.08

	_mat_black_piece = StandardMaterial3D.new()
	_mat_black_piece.albedo_color = Color(0.14, 0.13, 0.18)
	_mat_black_piece.roughness = 0.28
	_mat_black_piece.metallic = 0.22

	_mat_highlight_select = _make_glow_material(Color(0.95, 0.78, 0.25, 0.65), Color(0.95, 0.75, 0.2), 1.4)
	_mat_highlight_move = _make_glow_material(Color(0.45, 0.28, 0.95, 0.65), Color(0.55, 0.32, 1.0), 1.6)
	_mat_highlight_capture = _make_glow_material(Color(0.95, 0.20, 0.28, 0.72), Color(1.0, 0.2, 0.3), 1.8)
	_mat_highlight_last = _make_glow_material(Color(0.32, 0.68, 0.95, 0.35), Color(0.25, 0.55, 0.85), 0.7)
	_mat_highlight_check = _make_glow_material(Color(0.95, 0.12, 0.12, 0.72), Color(1.0, 0.1, 0.1), 2.2)
	_mat_highlight_oracle = _make_glow_material(Color(0.20, 0.95, 0.82, 0.75), Color(0.18, 1.0, 0.88), 2.4)
	_mat_highlight_frozen = _make_glow_material(Color(0.35, 0.78, 1.0, 0.78), Color(0.30, 0.85, 1.0), 2.2)


func _make_glow_material(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _build_board_geometry() -> void:
	for c in _squares_root.get_children():
		c.queue_free()

	var frame_mesh := BoxMesh.new()
	var total_span: float = square_size * 8.0 + 0.07
	frame_mesh.size = Vector3(total_span, board_height * 1.15, total_span)
	var frame_inst := MeshInstance3D.new()
	frame_inst.name = "BoardFrame"
	frame_inst.mesh = frame_mesh
	frame_inst.material_override = _mat_frame
	frame_inst.position = Vector3(0.0, -board_height * 0.62, 0.0)
	_squares_root.add_child(frame_inst)

	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(square_size * 0.99, board_height, square_size * 0.99)
	for sq in range(64):
		var coords: Vector2i = ChessState.square_to_coords(sq)
		var is_light: bool = (coords.x + coords.y) % 2 == 0
		var tile := MeshInstance3D.new()
		tile.name = "Sq_%s" % ChessState.square_to_algebraic(sq)
		tile.mesh = tile_mesh
		tile.material_override = _mat_light_sq if is_light else _mat_dark_sq
		tile.position = square_to_world(sq) + Vector3(0.0, -board_height * 0.5, 0.0)
		_squares_root.add_child(tile)


func _rebuild_all_pieces() -> void:
	for c in _pieces_root.get_children():
		c.queue_free()
	_piece_nodes.clear()

	for sq in range(64):
		var piece: int = state.board[sq]
		if piece == ChessState.EMPTY:
			continue
		var node: Node3D = _create_piece_node(piece)
		node.position = square_to_world(sq)
		_pieces_root.add_child(node)
		_piece_nodes[sq] = node


func _refresh_highlights() -> void:
	for c in _highlights_root.get_children():
		c.queue_free()

	if last_move_from != -1:
		_add_square_highlight(last_move_from, _mat_highlight_last, 0.94)
	if last_move_to != -1:
		_add_square_highlight(last_move_to, _mat_highlight_last, 0.94)

	# Casas congeladas pela Âncora Gélida
	for frozen_sq in state.frozen_squares.keys():
		if int(state.frozen_squares[frozen_sq]) > 0:
			_add_square_highlight(int(frozen_sq), _mat_highlight_frozen, 0.96)

	# Sugestão do feitiço Olho do Oráculo
	if oracle_hint_from != -1:
		_add_square_highlight(oracle_hint_from, _mat_highlight_oracle, 0.92)
	if oracle_hint_to != -1:
		_add_square_highlight(oracle_hint_to, _mat_highlight_oracle, 0.92)

	if ChessRules.is_in_check(state, state.side_to_move):
		var king_sq: int = state.find_king(state.side_to_move)
		if king_sq != -1:
			_add_square_highlight(king_sq, _mat_highlight_check, 0.96)

	if selected_square != -1:
		_add_square_highlight(selected_square, _mat_highlight_select, 0.95)
		var drawn_targets: Dictionary = {}
		for m in selected_legal_moves:
			var to_sq: int = int(m["to"])
			if drawn_targets.has(to_sq):
				continue
			drawn_targets[to_sq] = true
			var is_capture: bool = int(m.get("captured", ChessState.EMPTY)) != ChessState.EMPTY
			if is_capture:
				_add_square_highlight(to_sq, _mat_highlight_capture, 0.90)
			else:
				_add_move_dot(to_sq, _mat_highlight_move)


func _add_square_highlight(sq: int, mat: StandardMaterial3D, scale_ratio: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(square_size * scale_ratio, square_size * scale_ratio)
	var inst := MeshInstance3D.new()
	inst.mesh = plane
	inst.material_override = mat
	inst.position = square_to_world(sq) + Vector3(0.0, 0.002, 0.0)
	_highlights_root.add_child(inst)


func _add_move_dot(sq: int, mat: StandardMaterial3D) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = square_size * 0.17
	cyl.bottom_radius = square_size * 0.17
	cyl.height = 0.003
	var inst := MeshInstance3D.new()
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = square_to_world(sq) + Vector3(0.0, 0.0025, 0.0)
	_highlights_root.add_child(inst)


func _create_piece_node(piece: int) -> Node3D:
	var root := Node3D.new()
	var mat: StandardMaterial3D = _mat_white_piece if piece > 0 else _mat_black_piece
	var ptype: int = ChessState.piece_type(piece)

	_add_cylinder(root, 0.025, 0.027, 0.012, Vector3(0.0, 0.006, 0.0), mat)

	match ptype:
		ChessState.PAWN:
			_add_cylinder(root, 0.012, 0.020, 0.032, Vector3(0.0, 0.026, 0.0), mat)
			_add_sphere(root, 0.015, Vector3(0.0, 0.048, 0.0), mat)
		ChessState.ROOK:
			_add_cylinder(root, 0.019, 0.022, 0.045, Vector3(0.0, 0.034, 0.0), mat)
			_add_box(root, Vector3(0.038, 0.014, 0.038), Vector3(0.0, 0.062, 0.0), mat)
		ChessState.KNIGHT:
			_add_cylinder(root, 0.016, 0.022, 0.030, Vector3(0.0, 0.025, 0.0), mat)
			var head: MeshInstance3D = _add_box(root, Vector3(0.024, 0.034, 0.038), Vector3(0.0, 0.052, -0.004 if piece > 0 else 0.004), mat)
			head.rotation_degrees.x = -18.0 if piece > 0 else 18.0
		ChessState.BISHOP:
			_add_cylinder(root, 0.011, 0.021, 0.050, Vector3(0.0, 0.036, 0.0), mat)
			_add_sphere(root, 0.015, Vector3(0.0, 0.065, 0.0), mat)
			_add_sphere(root, 0.006, Vector3(0.0, 0.081, 0.0), mat)
		ChessState.QUEEN:
			_add_cylinder(root, 0.013, 0.023, 0.060, Vector3(0.0, 0.041, 0.0), mat)
			_add_cylinder(root, 0.022, 0.014, 0.014, Vector3(0.0, 0.074, 0.0), mat)
			_add_sphere(root, 0.012, Vector3(0.0, 0.086, 0.0), mat)
		ChessState.KING:
			_add_cylinder(root, 0.015, 0.024, 0.068, Vector3(0.0, 0.045, 0.0), mat)
			_add_box(root, Vector3(0.008, 0.024, 0.008), Vector3(0.0, 0.090, 0.0), mat)
			_add_box(root, Vector3(0.020, 0.008, 0.008), Vector3(0.0, 0.094, 0.0), mat)

	return root


func _add_cylinder(parent: Node3D, top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst
