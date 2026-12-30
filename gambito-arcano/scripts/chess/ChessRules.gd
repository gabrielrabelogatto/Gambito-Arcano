class_name ChessRules
extends RefCounted
## Executa lances, desfaz jogadas e avalia condições oficiais de xeque, mate e empate.

const STATUS_ONGOING: String = "ongoing"
const STATUS_CHECK: String = "check"
const STATUS_CHECKMATE: String = "checkmate"
const STATUS_STALEMATE: String = "stalemate"
const STATUS_DRAW_50_MOVE: String = "draw_50_move"
const STATUS_DRAW_REPETITION: String = "draw_repetition"
const STATUS_DRAW_INSUFFICIENT: String = "draw_insufficient_material"


static func apply_move(state: ChessState, move: Dictionary, record_history: bool = true) -> bool:
	var from_sq: int = int(move["from"])
	var to_sq: int = int(move["to"])
	var piece: int = state.board[from_sq]
	if piece == ChessState.EMPTY:
		return false

	var color: int = ChessState.piece_color(piece)
	var ptype: int = ChessState.piece_type(piece)
	var captured: int = state.board[to_sq]
	var is_ep: bool = bool(move.get("is_en_passant", false))
	var is_castle: bool = bool(move.get("is_castling", false))
	var promotion: int = int(move.get("promotion", ChessState.EMPTY))

	if record_history:
		state.move_history.append({
			"move": move.duplicate(),
			"fen": state.to_fen(true),
			"frozen_squares": state.frozen_squares.duplicate(),
		})

	# Move a peça
	state.board[from_sq] = ChessState.EMPTY
	state.board[to_sq] = promotion if promotion != ChessState.EMPTY else piece

	# Captura En Passant remove o peão adversário na casa adjacente
	if is_ep:
		var ep_victim_sq: int = to_sq + (8 if color == ChessState.WHITE else -8)
		captured = state.board[ep_victim_sq]
		state.board[ep_victim_sq] = ChessState.EMPTY

	# Movimenta a torre no Roque
	if is_castle:
		if to_sq == 62: # Branco curto
			state.board[63] = ChessState.EMPTY
			state.board[61] = ChessState.ROOK * ChessState.WHITE
		elif to_sq == 58: # Branco longo
			state.board[56] = ChessState.EMPTY
			state.board[59] = ChessState.ROOK * ChessState.WHITE
		elif to_sq == 6: # Preto curto
			state.board[7] = ChessState.EMPTY
			state.board[5] = ChessState.ROOK * ChessState.BLACK
		elif to_sq == 2: # Preto longo
			state.board[0] = ChessState.EMPTY
			state.board[3] = ChessState.ROOK * ChessState.BLACK

	# Atualiza direitos de roque
	_update_castling_rights(state, from_sq, to_sq)

	# Atualiza casa de En Passant
	if ptype == ChessState.PAWN and absi(to_sq - from_sq) == 16:
		state.en_passant_square = (from_sq + to_sq) / 2
	else:
		state.en_passant_square = -1

	# Atualiza relógios de meio-lance e lance completo
	if ptype == ChessState.PAWN or captured != ChessState.EMPTY or is_ep:
		state.halfmove_clock = 0
	else:
		state.halfmove_clock += 1

	if color == ChessState.BLACK:
		state.fullmove_number += 1

	# Atualiza duração de peças congeladas (Fase 2)
	_tick_frozen_squares(state)

	# Troca o turno
	state.side_to_move = -color

	if record_history:
		state.position_history.append(state.to_position_key())

	return true


static func undo_last_move(state: ChessState) -> bool:
	if state.move_history.is_empty():
		return false

	var snapshot: Dictionary = state.move_history.pop_back()
	var prev_history: Array[Dictionary] = state.move_history.duplicate(true)
	var prev_positions: Array[String] = state.position_history.duplicate()
	if prev_positions.size() > 1:
		prev_positions.pop_back()

	state.load_fen(str(snapshot["fen"]))
	state.frozen_squares = snapshot["frozen_squares"].duplicate()
	state.move_history = prev_history
	state.position_history = prev_positions
	return true


static func is_in_check(state: ChessState, color: int) -> bool:
	var king_sq: int = state.find_king(color)
	if king_sq == -1:
		return false
	return MoveGenerator.is_square_attacked(state, king_sq, -color)


static func get_game_status(state: ChessState) -> Dictionary:
	var side: int = state.side_to_move
	var in_check: bool = is_in_check(state, side)
	var legal_moves: Array[Dictionary] = MoveGenerator.generate_legal_moves(state)

	if legal_moves.is_empty():
		if in_check:
			return {
				"status": STATUS_CHECKMATE,
				"winner": -side,
				"reason": "checkmate",
			}
		return {
			"status": STATUS_STALEMATE,
			"winner": ChessState.NONE,
			"reason": "stalemate",
		}

	if state.halfmove_clock >= 100:
		return {
			"status": STATUS_DRAW_50_MOVE,
			"winner": ChessState.NONE,
			"reason": "fifty_move_rule",
		}

	if _is_threefold_repetition(state):
		return {
			"status": STATUS_DRAW_REPETITION,
			"winner": ChessState.NONE,
			"reason": "threefold_repetition",
		}

	if is_insufficient_material(state):
		return {
			"status": STATUS_DRAW_INSUFFICIENT,
			"winner": ChessState.NONE,
			"reason": "insufficient_material",
		}

	return {
		"status": STATUS_CHECK if in_check else STATUS_ONGOING,
		"winner": ChessState.NONE,
		"reason": "",
	}


static func is_insufficient_material(state: ChessState) -> bool:
	var minor_pieces: Array[Dictionary] = []
	for sq in range(64):
		var piece: int = state.board[sq]
		if piece == ChessState.EMPTY:
			continue
		var ptype: int = ChessState.piece_type(piece)
		if ptype == ChessState.KING:
			continue
		if ptype == ChessState.PAWN or ptype == ChessState.ROOK or ptype == ChessState.QUEEN:
			return false
		minor_pieces.append({
			"type": ptype,
			"square_color": ((sq / 8) + (sq % 8)) % 2,
		})

	if minor_pieces.size() <= 1:
		return true
	if minor_pieces.size() == 2:
		if minor_pieces[0]["type"] == ChessState.BISHOP and minor_pieces[1]["type"] == ChessState.BISHOP:
			return minor_pieces[0]["square_color"] == minor_pieces[1]["square_color"]
	return false


static func _update_castling_rights(state: ChessState, from_sq: int, to_sq: int) -> void:
	if from_sq == 60 or to_sq == 60:
		state.castling_rights &= ~(ChessState.CASTLE_WK | ChessState.CASTLE_WQ)
	if from_sq == 4 or to_sq == 4:
		state.castling_rights &= ~(ChessState.CASTLE_BK | ChessState.CASTLE_BQ)
	if from_sq == 63 or to_sq == 63:
		state.castling_rights &= ~ChessState.CASTLE_WK
	if from_sq == 56 or to_sq == 56:
		state.castling_rights &= ~ChessState.CASTLE_WQ
	if from_sq == 7 or to_sq == 7:
		state.castling_rights &= ~ChessState.CASTLE_BK
	if from_sq == 0 or to_sq == 0:
		state.castling_rights &= ~ChessState.CASTLE_BQ


static func _tick_frozen_squares(state: ChessState) -> void:
	var to_remove: Array = []
	for sq in state.frozen_squares.keys():
		var left: int = int(state.frozen_squares[sq]) - 1
		if left <= 0:
			to_remove.append(sq)
		else:
			state.frozen_squares[sq] = left
	for sq in to_remove:
		state.frozen_squares.erase(sq)


static func _is_threefold_repetition(state: ChessState) -> bool:
	if state.position_history.size() < 5:
		return false
	var current_key: String = state.to_position_key()
	var count: int = 0
	for key in state.position_history:
		if key == current_key:
			count += 1
			if count >= 3:
				return true
	return false
