extends Node3D
## Controlador da MatchScene (Fase 1 + Fase 2): coordena câmera, relógios,
## ChessBoard3D, SpellSystem, SuspicionSystem, Oponente 3D e Juiz em patrulha.

@export var initial_time_seconds: float = 600.0
@export var increment_seconds: float = 5.0
@export var opponent_display_name: String = "Léo — Clube Local"
@export var opponent_elo: int = 600

@onready var board_3d: ChessBoard3D = $ChessBoard3D
@onready var camera_3d: Camera3D = $Camera3D
@onready var hud: MatchHUD = $MatchHUD
@onready var spell_system: SpellSystem = $SpellSystem
@onready var suspicion_system: SuspicionSystem = $SuspicionSystem
@onready var opponent_3d: OpponentPresence3D = $Opponent3D
@onready var judge_3d: JudgePatrol3D = $Judge3D

const CAM_TABLE_POS: Vector3 = Vector3(0.0, 0.56, 0.62)
const CAM_TABLE_LOOK: Vector3 = Vector3(0.0, -0.02, -0.02)
const CAM_TACTICAL_POS: Vector3 = Vector3(0.0, 0.90, 0.14)
const CAM_TACTICAL_LOOK: Vector3 = Vector3(0.0, 0.0, 0.0)

var is_tactical_camera: bool = false
var is_arcane_vision_active: bool = false
var white_time: float = 600.0
var black_time: float = 600.0
var white_clock_freeze_timer: float = 0.0
var clock_running: bool = true
var active_turn_color: int = ChessState.WHITE


func _ready() -> void:
	hud.camera_toggle_requested.connect(_toggle_camera)
	hud.arcane_vision_toggle_requested.connect(_toggle_arcane_vision)
	hud.spell_cast_requested.connect(_on_spell_cast_requested)
	hud.undo_requested.connect(_on_undo_requested)
	hud.restart_requested.connect(_start_new_match)
	hud.promotion_selected.connect(board_3d.confirm_promotion)

	board_3d.promotion_requested.connect(_on_promotion_requested)
	board_3d.status_updated.connect(_on_status_updated)
	board_3d.spell_target_clicked.connect(_on_board_spell_target_clicked)

	spell_system.spell_feedback.connect(hud.show_feedback)
	spell_system.targeting_mode_changed.connect(_on_targeting_mode_changed)
	spell_system.clock_whisper_triggered.connect(_on_clock_whisper)
	spell_system.oracle_hint_ready.connect(board_3d.set_oracle_hint)

	suspicion_system.caught_cheating.connect(_on_caught_cheating)

	opponent_3d.gaze_changed.connect(func(_s: String, _w: bool) -> void: _refresh_stealth_hud())
	judge_3d.watch_state_changed.connect(func(_w: bool, _s: String) -> void: _refresh_stealth_hud())

	EventBus.move_executed.connect(_on_move_executed)
	EventBus.ether_changed.connect(hud.update_ether)
	EventBus.suspicion_changed.connect(_on_suspicion_changed)

	_apply_camera_instant(false)
	_start_new_match()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				_toggle_camera()
			KEY_Q:
				_toggle_arcane_vision()
			KEY_1:
				_on_spell_cast_requested(0)
			KEY_2:
				_on_spell_cast_requested(1)
			KEY_3:
				_on_spell_cast_requested(2)
			KEY_ESCAPE:
				spell_system.cancel_targeting()
				if is_arcane_vision_active:
					_toggle_arcane_vision()
			KEY_Z:
				_on_undo_requested()


func _process(delta: float) -> void:
	if not clock_running or board_3d.is_game_over:
		return

	if white_clock_freeze_timer > 0.0:
		white_clock_freeze_timer = maxf(0.0, white_clock_freeze_timer - delta)

	if active_turn_color == ChessState.WHITE:
		if white_clock_freeze_timer <= 0.0:
			white_time = maxf(0.0, white_time - delta)
			if white_time <= 0.0:
				_finish_by_timeout(ChessState.BLACK)
	else:
		black_time = maxf(0.0, black_time - delta)
		if black_time <= 0.0:
			_finish_by_timeout(ChessState.WHITE)

	hud.update_clocks(white_time, black_time, white_clock_freeze_timer > 0.0)


func _start_new_match() -> void:
	white_time = initial_time_seconds
	black_time = initial_time_seconds
	white_clock_freeze_timer = 0.0
	active_turn_color = ChessState.WHITE
	clock_running = true
	is_arcane_vision_active = false

	hud.hide_overlays()
	hud.set_arcane_vision(false)
	hud.set_players(GameManager.player_name, GameManager.player_elo, opponent_display_name, opponent_elo)
	hud.update_clocks(white_time, black_time, false)
	hud.set_camera_mode_label(is_tactical_camera)

	spell_system.reset()
	suspicion_system.reset()
	opponent_3d.set_suspicion(0.0)
	judge_3d.set_suspicion(0.0)
	_refresh_stealth_hud()

	GameManager.start_match("leo_club", opponent_elo, int(initial_time_seconds), int(increment_seconds))
	board_3d.reset_board()


func _on_move_executed(move_data: Dictionary) -> void:
	var moved_color: int = ChessState.piece_color(int(move_data["piece"]))
	if moved_color == ChessState.WHITE:
		white_time += increment_seconds
		var bonus_ether: int = 1
		if int(move_data.get("captured", ChessState.EMPTY)) != ChessState.EMPTY:
			bonus_ether += 1
		spell_system.gain_ether(bonus_ether)
		suspicion_system.register_clean_move()
	else:
		black_time += increment_seconds

	hud.update_clocks(white_time, black_time, white_clock_freeze_timer > 0.0)


func _on_spell_cast_requested(spell_index: int) -> void:
	if not is_arcane_vision_active:
		_toggle_arcane_vision()
	spell_system.request_cast(
		spell_index,
		board_3d,
		suspicion_system,
		opponent_3d.is_watching(),
		judge_3d.is_watching_table()
	)


func _on_board_spell_target_clicked(square: int) -> void:
	spell_system.try_apply_targeted_spell(
		square,
		board_3d,
		suspicion_system,
		opponent_3d.is_watching(),
		judge_3d.is_watching_table()
	)


func _on_targeting_mode_changed(active: bool, _spell: SpellData) -> void:
	board_3d.is_spell_targeting = active


func _on_clock_whisper(freeze_white: float, drain_black: float) -> void:
	white_clock_freeze_timer += freeze_white
	black_time = maxf(1.0, black_time - drain_black)
	hud.update_clocks(white_time, black_time, white_clock_freeze_timer > 0.0)


func _on_suspicion_changed(new_value: float, _delta: float) -> void:
	hud.update_suspicion(new_value, suspicion_system.get_tier_name())
	opponent_3d.set_suspicion(new_value)
	judge_3d.set_suspicion(new_value)


func _on_caught_cheating(is_disqualified: bool, penalty_message: String) -> void:
	hud.show_feedback(penalty_message, true, 6.0)
	if is_disqualified:
		clock_running = false
		board_3d.is_game_over = true
		var delta: int = GameManager.finish_match("black_win", "disqualified_cheating")
		hud.show_end_screen("DESCLASSIFICADO!", "%s | Novo ELO: %d (%d)" % [penalty_message, GameManager.player_elo, delta])
	else:
		white_time = maxf(5.0, white_time - 120.0)
		spell_system.drain_all_ether()
		hud.update_clocks(white_time, black_time, white_clock_freeze_timer > 0.0)


func _refresh_stealth_hud() -> void:
	hud.update_stealth_status(
		opponent_3d.get_gaze_label(),
		opponent_3d.is_watching(),
		judge_3d.get_status_label(),
		judge_3d.is_watching_table()
	)


func _toggle_arcane_vision() -> void:
	is_arcane_vision_active = not is_arcane_vision_active
	if not is_arcane_vision_active:
		spell_system.cancel_targeting()
	hud.set_arcane_vision(is_arcane_vision_active)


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
