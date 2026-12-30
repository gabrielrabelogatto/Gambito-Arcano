class_name SpellSystem
extends Node
## Gerencia a barra de Éter (Mana), grimório equipado e execução dos feitiços da Fase 2.

signal spell_feedback(message: String, is_warning: bool)
signal targeting_mode_changed(active: bool, spell: SpellData)
signal clock_whisper_triggered(freeze_white_seconds: float, drain_black_seconds: float)
signal oracle_hint_ready(from_sq: int, to_sq: int)

const MAX_ETHER: int = 10
const STARTING_ETHER: int = 4

var ether: int = STARTING_ETHER
var equipped_spells: Array[SpellData] = []
var pending_target_spell: SpellData = null


func _ready() -> void:
	_load_default_spells()


func reset() -> void:
	ether = STARTING_ETHER
	pending_target_spell = null
	targeting_mode_changed.emit(false, null)
	EventBus.ether_changed.emit(ether, MAX_ETHER)


func gain_ether(amount: int) -> void:
	ether = mini(MAX_ETHER, ether + amount)
	EventBus.ether_changed.emit(ether, MAX_ETHER)


func drain_all_ether() -> void:
	ether = 0
	EventBus.ether_changed.emit(ether, MAX_ETHER)


func cancel_targeting() -> void:
	if pending_target_spell != null:
		pending_target_spell = null
		targeting_mode_changed.emit(false, null)


func request_cast(
	spell_index: int,
	board: ChessBoard3D,
	suspicion_sys: SuspicionSystem,
	opponent_watching: bool,
	judge_watching: bool
) -> bool:
	if spell_index < 0 or spell_index >= equipped_spells.size():
		return false
	if board.is_game_over or board.is_locked:
		return false
	if board.state.side_to_move != board.player_color:
		spell_feedback.emit("Aguarde o seu turno para conjurar.", true)
		return false

	var spell: SpellData = equipped_spells[spell_index]
	if ether < spell.ether_cost:
		spell_feedback.emit("Éter insuficiente para %s (precisa de %d)." % [spell.display_name, spell.ether_cost], true)
		return false

	if spell.requires_target_square:
		pending_target_spell = spell
		targeting_mode_changed.emit(true, spell)
		spell_feedback.emit("%s: clique em uma peça inimiga no tabuleiro (exceto o Rei)." % spell.display_name, false)
		return true

	return _execute_spell(spell, -1, board, suspicion_sys, opponent_watching, judge_watching)


func try_apply_targeted_spell(
	target_square: int,
	board: ChessBoard3D,
	suspicion_sys: SuspicionSystem,
	opponent_watching: bool,
	judge_watching: bool
) -> bool:
	if pending_target_spell == null:
		return false

	var spell: SpellData = pending_target_spell
	var piece: int = board.state.get_piece(target_square)
	if spell.target_filter == "enemy_piece":
		if piece == ChessState.EMPTY or ChessState.piece_color(piece) == board.player_color:
			spell_feedback.emit("Alvo inválido! Selecione uma peça inimiga.", true)
			return false
		if ChessState.piece_type(piece) == ChessState.KING:
			spell_feedback.emit("O Rei inimigo é imune à Âncora Gélida!", true)
			return false

	pending_target_spell = null
	targeting_mode_changed.emit(false, null)
	return _execute_spell(spell, target_square, board, suspicion_sys, opponent_watching, judge_watching)


func _execute_spell(
	spell: SpellData,
	target_square: int,
	board: ChessBoard3D,
	suspicion_sys: SuspicionSystem,
	opponent_watching: bool,
	judge_watching: bool
) -> bool:
	ether = maxi(0, ether - spell.ether_cost)
	EventBus.ether_changed.emit(ether, MAX_ETHER)

	var payload: Dictionary = {"target_square": target_square}
	var effect_msg: String = ""

	match spell.id:
		"olho_do_oraculo":
			var best_move: Dictionary = ChessAI.choose_best_move(board.state, 2, 0.0)
			if best_move.is_empty():
				effect_msg = "Nenhum lance disponível."
			else:
				var from_sq: int = int(best_move["from"])
				var to_sq: int = int(best_move["to"])
				payload["from"] = from_sq
				payload["to"] = to_sq
				oracle_hint_ready.emit(from_sq, to_sq)
				effect_msg = "Oráculo sugere: %s → %s" % [
					ChessState.square_to_algebraic(from_sq),
					ChessState.square_to_algebraic(to_sq),
				]

		"sussurro_no_relogio":
			clock_whisper_triggered.emit(15.0, 10.0)
			effect_msg = "Seu relógio congelou por 15s e o rival perdeu 10s!"

		"ancora_gelida":
			# 2 meios-lances garante que a peça fique congelada durante o próximo turno completo do rival
			board.state.frozen_squares[target_square] = 2
			board.refresh_visuals()
			effect_msg = "Peça em %s congelada por 1 turno!" % ChessState.square_to_algebraic(target_square)

	var susp_res: Dictionary = suspicion_sys.register_spell_cast(
		spell.base_suspicion,
		opponent_watching,
		judge_watching
	)
	EventBus.spell_cast.emit(spell.id, board.player_color, payload)

	if not bool(susp_res["caught"]):
		spell_feedback.emit(
			"%s — %s (+%.0f%% suspeita)" % [effect_msg, str(susp_res["stealth_tag"]), float(susp_res["delta"])],
			false
		)
	return true


func _load_default_spells() -> void:
	equipped_spells.clear()
	var paths: Array[String] = [
		"res://resources/spells/olho_do_oraculo.tres",
		"res://resources/spells/sussurro_no_relogio.tres",
		"res://resources/spells/ancora_gelida.tres",
	]
	for p in paths:
		var res: Resource = load(p)
		if res is SpellData:
			equipped_spells.append(res)
			GameManager.unlock_spell(res.id)
			GameManager.equip_spell(res.id)
