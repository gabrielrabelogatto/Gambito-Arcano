class_name MatchHUD
extends CanvasLayer
## Interface completa da partida: relógios, status, Visão Arcana, Éter, Suspeita,
## vigilância do Oponente/Juiz, Grimório de Bolso, promoção e fim de jogo.

signal camera_toggle_requested
signal arcane_vision_toggle_requested
signal spell_cast_requested(spell_index: int)
signal undo_requested
signal restart_requested
signal promotion_selected(piece_type: int)

@onready var arcane_overlay: ColorRect = %ArcaneVisionOverlay
@onready var opponent_label: Label = %OpponentLabel
@onready var opponent_clock_label: Label = %OpponentClockLabel
@onready var status_label: Label = %StatusLabel
@onready var stealth_label: Label = %StealthLabel
@onready var feedback_label: Label = %FeedbackLabel

@onready var ether_bar: ProgressBar = %EtherBar
@onready var ether_label: Label = %EtherLabel
@onready var suspicion_bar: ProgressBar = %SuspicionBar
@onready var suspicion_label: Label = %SuspicionLabel

@onready var grimoire_panel: PanelContainer = %GrimoirePanel
@onready var spell_btn_1: Button = %SpellBtn1
@onready var spell_btn_2: Button = %SpellBtn2
@onready var spell_btn_3: Button = %SpellBtn3

@onready var player_label: Label = %PlayerLabel
@onready var player_clock_label: Label = %PlayerClockLabel
@onready var camera_button: Button = %CameraButton
@onready var arcane_button: Button = %ArcaneButton
@onready var undo_button: Button = %UndoButton
@onready var restart_button: Button = %RestartButton

@onready var promotion_panel: PanelContainer = %PromotionPanel
@onready var end_panel: PanelContainer = %EndPanel
@onready var end_title_label: Label = %EndTitleLabel
@onready var end_detail_label: Label = %EndDetailLabel
@onready var play_again_button: Button = %PlayAgainButton

var _feedback_timer: float = 0.0


func _ready() -> void:
	promotion_panel.visible = false
	end_panel.visible = false
	grimoire_panel.visible = false
	feedback_label.text = ""

	camera_button.pressed.connect(func() -> void: camera_toggle_requested.emit())
	arcane_button.pressed.connect(func() -> void: arcane_vision_toggle_requested.emit())
	undo_button.pressed.connect(func() -> void: undo_requested.emit())
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	play_again_button.pressed.connect(func() -> void: restart_requested.emit())

	spell_btn_1.pressed.connect(func() -> void: spell_cast_requested.emit(0))
	spell_btn_2.pressed.connect(func() -> void: spell_cast_requested.emit(1))
	spell_btn_3.pressed.connect(func() -> void: spell_cast_requested.emit(2))

	%PromoQueenBtn.pressed.connect(func() -> void: _choose_promo(ChessState.QUEEN))
	%PromoRookBtn.pressed.connect(func() -> void: _choose_promo(ChessState.ROOK))
	%PromoBishopBtn.pressed.connect(func() -> void: _choose_promo(ChessState.BISHOP))
	%PromoKnightBtn.pressed.connect(func() -> void: _choose_promo(ChessState.KNIGHT))


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			feedback_label.text = ""


func set_players(player_name: String, player_elo: int, opponent_name: String, opponent_elo: int) -> void:
	player_label.text = "%s (ELO %d)" % [player_name, player_elo]
	opponent_label.text = "%s (ELO %d)" % [opponent_name, opponent_elo]


func update_clocks(white_seconds: float, black_seconds: float, white_frozen: bool = false) -> void:
	player_clock_label.text = ("%s [CONGELADO]" % _format_time(white_seconds)) if white_frozen else _format_time(white_seconds)
	player_clock_label.modulate = Color(0.45, 0.90, 1.0) if white_frozen else Color(1.0, 1.0, 1.0)
	opponent_clock_label.text = _format_time(black_seconds)


func set_status_text(text: String, is_alert: bool = false) -> void:
	status_label.text = text
	status_label.modulate = Color(1.0, 0.35, 0.35) if is_alert else Color(0.95, 0.92, 0.84)


func update_ether(current: int, max_val: int) -> void:
	ether_bar.max_value = max_val
	ether_bar.value = current
	ether_label.text = "Éter: %d / %d" % [current, max_val]


func update_suspicion(value: float, tier_name: String) -> void:
	suspicion_bar.value = value
	suspicion_label.text = "Suspeita: %d%% (%s)" % [int(round(value)), tier_name]
	if value < 40.0:
		suspicion_label.modulate = Color(0.45, 0.92, 0.55)
	elif value < 70.0:
		suspicion_label.modulate = Color(0.98, 0.82, 0.30)
	else:
		suspicion_label.modulate = Color(1.0, 0.30, 0.28)


func update_stealth_status(opponent_text: String, opponent_watching: bool, judge_text: String, judge_watching: bool) -> void:
	var window_tag: String = "JANELA FURTIVA!"
	var col := Color(0.40, 0.95, 0.58)
	if opponent_watching and judge_watching:
		window_tag = "EXPOSTO!"
		col = Color(1.0, 0.28, 0.28)
	elif opponent_watching or judge_watching:
		window_tag = "ARRISCADO"
		col = Color(0.98, 0.78, 0.28)

	stealth_label.text = "Rival: %s  |  Juiz: %s  —  %s" % [opponent_text, judge_text, window_tag]
	stealth_label.modulate = col


func set_arcane_vision(active: bool) -> void:
	grimoire_panel.visible = active
	arcane_button.text = "Visão Arcana: ON [Q]" if active else "Visão Arcana [Q]"
	var mat := arcane_overlay.material as ShaderMaterial
	if mat != null:
		var tween: Tween = create_tween()
		tween.tween_method(
			func(v: float) -> void: mat.set_shader_parameter("intensity", v),
			float(mat.get_shader_parameter("intensity")),
			1.0 if active else 0.0,
			0.25
		)


func show_feedback(text: String, is_warning: bool = false, duration: float = 4.0) -> void:
	feedback_label.text = text
	feedback_label.modulate = Color(1.0, 0.38, 0.35) if is_warning else Color(0.65, 0.88, 1.0)
	_feedback_timer = duration


func set_camera_mode_label(is_tactical: bool) -> void:
	camera_button.text = "Câmera: Tática [Tab]" if is_tactical else "Câmera: Mesa [Tab]"


func show_promotion_picker() -> void:
	promotion_panel.visible = true


func show_end_screen(title: String, detail: String) -> void:
	end_title_label.text = title
	end_detail_label.text = detail
	end_panel.visible = true


func hide_overlays() -> void:
	promotion_panel.visible = false
	end_panel.visible = false


func _choose_promo(piece_type: int) -> void:
	promotion_panel.visible = false
	promotion_selected.emit(piece_type)


func _format_time(seconds: float) -> String:
	var clamped: int = maxi(0, int(ceil(seconds)))
	var mins: int = clamped / 60
	var secs: int = clamped % 60
	return "%02d:%02d" % [mins, secs]
