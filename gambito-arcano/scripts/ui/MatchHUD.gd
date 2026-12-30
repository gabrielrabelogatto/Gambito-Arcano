class_name MatchHUD
extends CanvasLayer
## Interface da partida: relógios, status de turno/xeque, troca de câmera, promoção e fim de jogo.

signal camera_toggle_requested
signal undo_requested
signal restart_requested
signal promotion_selected(piece_type: int)

@onready var opponent_label: Label = %OpponentLabel
@onready var opponent_clock_label: Label = %OpponentClockLabel
@onready var status_label: Label = %StatusLabel
@onready var player_label: Label = %PlayerLabel
@onready var player_clock_label: Label = %PlayerClockLabel
@onready var camera_button: Button = %CameraButton
@onready var undo_button: Button = %UndoButton
@onready var restart_button: Button = %RestartButton

@onready var promotion_panel: PanelContainer = %PromotionPanel
@onready var end_panel: PanelContainer = %EndPanel
@onready var end_title_label: Label = %EndTitleLabel
@onready var end_detail_label: Label = %EndDetailLabel
@onready var play_again_button: Button = %PlayAgainButton


func _ready() -> void:
	promotion_panel.visible = false
	end_panel.visible = false

	camera_button.pressed.connect(func() -> void: camera_toggle_requested.emit())
	undo_button.pressed.connect(func() -> void: undo_requested.emit())
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	play_again_button.pressed.connect(func() -> void: restart_requested.emit())

	%PromoQueenBtn.pressed.connect(func() -> void: _choose_promo(ChessState.QUEEN))
	%PromoRookBtn.pressed.connect(func() -> void: _choose_promo(ChessState.ROOK))
	%PromoBishopBtn.pressed.connect(func() -> void: _choose_promo(ChessState.BISHOP))
	%PromoKnightBtn.pressed.connect(func() -> void: _choose_promo(ChessState.KNIGHT))


func set_players(player_name: String, player_elo: int, opponent_name: String, opponent_elo: int) -> void:
	player_label.text = "%s (ELO %d)" % [player_name, player_elo]
	opponent_label.text = "%s (ELO %d)" % [opponent_name, opponent_elo]


func update_clocks(white_seconds: float, black_seconds: float) -> void:
	player_clock_label.text = _format_time(white_seconds)
	opponent_clock_label.text = _format_time(black_seconds)


func set_status_text(text: String, is_alert: bool = false) -> void:
	status_label.text = text
	status_label.modulate = Color(1.0, 0.35, 0.35) if is_alert else Color(0.95, 0.92, 0.84)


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
