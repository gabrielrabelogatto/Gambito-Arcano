extends Node3D
## Controlador da MatchScene: coordena câmera (Mesa <-> Tática), relógio de xadrez,
## HUD e integração do ChessBoard3D com o GameManager.

@export var initial_time_seconds: float = 600.0
@export var increment_seconds: float = 5.0
@export var opponent_display_name: String = "Léo — Clube Local"
@export var opponent_elo: int = 600

@onready var board_3d: ChessBoard3D = $ChessBoard3D
@onready var camera_3d: Camera3D = $Camera3D
@onready var hud: MatchHUD = $MatchHUD

const CAM_TABLE_POS: Vector3 = Vector3(0.0, 0.56, 0.62)
const CAM_TABLE_LOOK: Vector3 = Vector3(0.0, -0.02, -0.02)
const CAM_TACTICAL_POS: Vector3 = Vector3(0.0, 0.90, 0.14)
const CAM_TACTICAL_LOOK: Vector3 = Vector3(0.0, 0.0, 0.0)

var is_tactical_camera: bool = false
var white_time: float = 600.0
var black_time: float = 600.0
var clock_running: bool = true
var active_turn_color: int = ChessState.WHITE


func _ready() -> void:
	hud.camera_toggle_requested.connect(_toggle_camera)
	hud.undo_requested.connect(_on_undo_requested)
	hud.restart_requested.connect(_start_new_match)
	hud.promotion_selected.connect(board_3d.confirm_promotion)

	board_3d.promotion_requested.connect(_on_promotion_requested)
	board_3d.status_updated.connect(_on_status_updated)
	EventBus.move_executed.connect(_on_move_executed)

	_apply_camera_instant(false)
	_start_new_match()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			_toggle_camera()
		elif event.keycode == KEY_Z:
			_on_undo_requested()


func _process(delta: float) -> void:
	if not clock_running or board_3d.is_game_over:
		return

	if active_turn_color == ChessState.WHITE:
		white_time = maxf(0.0, white_time - delta)
		if white_time <= 0.0:
			_finish_by_timeout(ChessState.BLACK)
	else:
		black_time = maxf(0.0, black_time - delta)
		if black_time <= 0.0:
			_finish_by_timeout(ChessState.WHITE)

	hud.update_clocks(white_time, black_time)


func _start_new_match() -> void:
	white_time = initial_time_seconds
	black_time = initial_time_seconds
	active_turn_color = ChessState.WHITE
	clock_running = true

	hud.hide_overlays()
	hud.set_players(GameManager.player_name, GameManager.player_elo, opponent_display_name, opponent_elo)
	hud.update_clocks(white_time, black_time)
	hud.set_camera_mode_label(is_tactical_camera)

	GameManager.start_match("leo_club", opponent_elo, int(initial_time_seconds), int(increment_seconds))
	board_3d.reset_board()


func _on_move_executed(move_data: Dictionary) -> void:
	var moved_color: int = ChessState.piece_color(int(move_data["piece"]))
	if moved_color == ChessState.WHITE:
		white_time += increment_seconds
	else:
		black_time += increment_seconds
	hud.update_clocks(white_time, black_time)


func _on_promotion_requested(_from_sq: int, _to_sq: int, _color: int) -> void:
	hud.show_promotion_picker()


func _on_status_updated(status_info: Dictionary, next_color: int) -> void:
	active_turn_color = next_color
	var status_str: String = str(status_info["status"])
	var winner: int = int(status_info["winner"])

	match status_str:
		ChessRules.STATUS_ONGOING:
			var label: String = "Sua vez (Brancas)" if next_color == ChessState.WHITE else "Turno de %s..." % opponent_display_name
			hud.set_status_text(label, false)
		ChessRules.STATUS_CHECK:
			var check_label: String = "XEQUE! Sua vez (Brancas)" if next_color == ChessState.WHITE else "XEQUE no rival!"
			hud.set_status_text(check_label, true)
		ChessRules.STATUS_CHECKMATE:
			clock_running = false
			var res: String = "white_win" if winner == ChessState.WHITE else "black_win"
			var delta: int = GameManager.finish_match(res, "checkmate")
			var title: String = "VITÓRIA POR XEQUE-MATE!" if winner == ChessState.WHITE else "DERROTA POR XEQUE-MATE"
			var sign_str: String = "+" if delta >= 0 else ""
			hud.set_status_text(title, true)
			hud.show_end_screen(title, "Novo ELO: %d (%s%d)" % [GameManager.player_elo, sign_str, delta])
			hud.set_players(GameManager.player_name, GameManager.player_elo, opponent_display_name, opponent_elo)
		_:
			clock_running = false
			var draw_delta: int = GameManager.finish_match("draw", str(status_info["reason"]))
			var draw_sign: String = "+" if draw_delta >= 0 else ""
			hud.set_status_text("EMPATE", false)
			hud.show_end_screen("EMPATE", "Motivo: %s | ELO: %d (%s%d)" % [str(status_info["reason"]), GameManager.player_elo, draw_sign, draw_delta])
			hud.set_players(GameManager.player_name, GameManager.player_elo, opponent_display_name, opponent_elo)


func _finish_by_timeout(winner_color: int) -> void:
	clock_running = false
	board_3d.is_game_over = true
	var res: String = "white_win" if winner_color == ChessState.WHITE else "black_win"
	var delta: int = GameManager.finish_match(res, "timeout")
	var sign_str: String = "+" if delta >= 0 else ""
	var title: String = "VITÓRIA POR TEMPO!" if winner_color == ChessState.WHITE else "TEMPO ESGOTADO!"
	hud.set_status_text(title, true)
	hud.show_end_screen(title, "Novo ELO: %d (%s%d)" % [GameManager.player_elo, sign_str, delta])
	hud.set_players(GameManager.player_name, GameManager.player_elo, opponent_display_name, opponent_elo)


func _on_undo_requested() -> void:
	if board_3d.undo_player_turn():
		clock_running = true
		hud.hide_overlays()


func _toggle_camera() -> void:
	is_tactical_camera = not is_tactical_camera
	hud.set_camera_mode_label(is_tactical_camera)

	var target_pos: Vector3 = CAM_TACTICAL_POS if is_tactical_camera else CAM_TABLE_POS
	var target_look: Vector3 = CAM_TACTICAL_LOOK if is_tactical_camera else CAM_TABLE_LOOK

	var target_xform: Transform3D = Transform3D(Basis.IDENTITY, target_pos).looking_at(target_look, Vector3.UP)
	var tween: Tween = create_tween()
	tween.tween_property(camera_3d, "transform", target_xform, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _apply_camera_instant(tactical: bool) -> void:
	is_tactical_camera = tactical
	var pos: Vector3 = CAM_TACTICAL_POS if tactical else CAM_TABLE_POS
	var look: Vector3 = CAM_TACTICAL_LOOK if tactical else CAM_TABLE_LOOK
	camera_3d.transform = Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
