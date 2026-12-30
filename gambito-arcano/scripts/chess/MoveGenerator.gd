class_name MoveGenerator
extends RefCounted
## Gera movimentos pseudo-legais e legais completos (incluindo roque, en passant e promoção).

const KNIGHT_OFFSETS: Array[Vector2i] = [
	Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(-1, 2),
	Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1),
]

const KING_OFFSETS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]

const BISHOP_DIRS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]

const ROOK_DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0),
]

const QUEEN_DIRS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
	Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0),
]


static func make_move(
	from_sq: int,
	to_sq: int,
	piece: int,
	captured: int = ChessState.EMPTY,
	promotion: int = ChessState.EMPTY,
	is_en_passant: bool = false,
	is_castling: bool = false
) -> Dictionary:
	return {
		"from": from_sq,
		"to": to_sq,
		"piece": piece,
		"captured": captured,
		"promotion": promotion,
		"is_en_passant": is_en_passant,
		"is_castling": is_castling,
	}


static func generate_legal_moves(state: ChessState, from_square: int = -1) -> Array[Dictionary]:
	var pseudo_moves: Array[Dictionary] = generate_pseudo_legal_moves(state, from_square)
	var legal_moves: Array[Dictionary] = []
	var mover_color: int = state.side_to_move

	for move in pseudo_moves:
		var sim: ChessState = state.duplicate_state(false)
		ChessRules.apply_move(sim, move, false)
		var king_sq: int = sim.find_king(mover_color)
		if king_sq != -1 and not is_square_attacked(sim, king_sq, -mover_color):
			legal_moves.append(move)

	return legal_moves


static func generate_pseudo_legal_moves(state: ChessState, from_square: int = -1) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var color: int = state.side_to_move

	var start_sq: int = from_square if from_square >= 0 else 0
	var end_sq: int = (from_square + 1) if from_square >= 0 else 64

	for sq in range(start_sq, end_sq):
		var piece: int = state.board[sq]
		if ChessState.piece_color(piece) != color:
			continue
		if state.is_square_frozen(sq):
			continue

		match ChessState.piece_type(piece):
			ChessState.PAWN:
				_add_pawn_moves(state, sq, piece, moves)
			ChessState.KNIGHT:
				_add_step_moves(state, sq, piece, KNIGHT_OFFSETS, moves)
			ChessState.BISHOP:
				_add_sliding_moves(state, sq, piece, BISHOP_DIRS, moves)
			ChessState.ROOK:
				_add_sliding_moves(state, sq, piece, ROOK_DIRS, moves)
			ChessState.QUEEN:
				_add_sliding_moves(state, sq, piece, QUEEN_DIRS, moves)
			ChessState.KING:
				_add_step_moves(state, sq, piece, KING_OFFSETS, moves)
				_add_castling_moves(state, sq, piece, moves)

	return moves


static func is_square_attacked(state: ChessState, square: int, by_color: int) -> bool:
	var coords: Vector2i = ChessState.square_to_coords(square)
	var col: int = coords.x
	var row: int = coords.y

	# 1. Ataques de Peão
	var pawn_row: int = row + (1 if by_color == ChessState.WHITE else -1)
	var enemy_pawn: int = ChessState.PAWN * by_color
	for dc in [-1, 1]:
		var psq: int = ChessState.coords_to_square(col + dc, pawn_row)
		if psq != -1 and state.board[psq] == enemy_pawn:
			return true

	# 2. Ataques de Cavalo
	var enemy_knight: int = ChessState.KNIGHT * by_color
	for off in KNIGHT_OFFSETS:
		var nsq: int = ChessState.coords_to_square(col + off.x, row + off.y)
		if nsq != -1 and state.board[nsq] == enemy_knight:
			return true

	# 3. Ataques de Rei
	var enemy_king: int = ChessState.KING * by_color
	for off in KING_OFFSETS:
		var ksq: int = ChessState.coords_to_square(col + off.x, row + off.y)
		if ksq != -1 and state.board[ksq] == enemy_king:
			return true

	# 4. Ataques deslizantes diagonais (Bispo / Dama)
	var enemy_bishop: int = ChessState.BISHOP * by_color
	var enemy_queen: int = ChessState.QUEEN * by_color
	for dir in BISHOP_DIRS:
		var c: int = col + dir.x
		var r: int = row + dir.y
		while c >= 0 and c <= 7 and r >= 0 and r <= 7:
			var target: int = state.board[r * 8 + c]
			if target != ChessState.EMPTY:
				if target == enemy_bishop or target == enemy_queen:
					return true
				break
			c += dir.x
			r += dir.y

	# 5. Ataques deslizantes ortogonais (Torre / Dama)
	var enemy_rook: int = ChessState.ROOK * by_color
	for dir in ROOK_DIRS:
		var c: int = col + dir.x
		var r: int = row + dir.y
		while c >= 0 and c <= 7 and r >= 0 and r <= 7:
			var target: int = state.board[r * 8 + c]
			if target != ChessState.EMPTY:
				if target == enemy_rook or target == enemy_queen:
					return true
				break
			c += dir.x
			r += dir.y

	return false


static func _add_pawn_moves(state: ChessState, sq: int, piece: int, moves: Array[Dictionary]) -> void:
	var color: int = ChessState.piece_color(piece)
	var dir_y: int = -1 if color == ChessState.WHITE else 1
	var start_row: int = 6 if color == ChessState.WHITE else 1
	var promo_row: int = 0 if color == ChessState.WHITE else 7

	var coords: Vector2i = ChessState.square_to_coords(sq)
	var one_step: int = ChessState.coords_to_square(coords.x, coords.y + dir_y)

	if one_step != -1 and state.board[one_step] == ChessState.EMPTY:
		if coords.y + dir_y == promo_row:
			_append_promotions(sq, one_step, piece, ChessState.EMPTY, moves)
		else:
			moves.append(make_move(sq, one_step, piece))
			if coords.y == start_row:
				var two_step: int = ChessState.coords_to_square(coords.x, coords.y + dir_y * 2)
				if two_step != -1 and state.board[two_step] == ChessState.EMPTY:
					moves.append(make_move(sq, two_step, piece))

	for dc in [-1, 1]:
		var cap_sq: int = ChessState.coords_to_square(coords.x + dc, coords.y + dir_y)
		if cap_sq == -1:
			continue
		var target: int = state.board[cap_sq]
		if target != ChessState.EMPTY and ChessState.piece_color(target) == -color:
			if coords.y + dir_y == promo_row:
				_append_promotions(sq, cap_sq, piece, target, moves)
			else:
				moves.append(make_move(sq, cap_sq, piece, target))
		elif cap_sq == state.en_passant_square:
			var ep_captured: int = ChessState.PAWN * (-color)
			moves.append(make_move(sq, cap_sq, piece, ep_captured, ChessState.EMPTY, true, false))


static func _append_promotions(
	from_sq: int,
	to_sq: int,
	piece: int,
	captured: int,
	moves: Array[Dictionary]
) -> void:
	var color: int = ChessState.piece_color(piece)
	for promo_type in [ChessState.QUEEN, ChessState.ROOK, ChessState.BISHOP, ChessState.KNIGHT]:
		moves.append(make_move(from_sq, to_sq, piece, captured, promo_type * color))


static func _add_step_moves(
	state: ChessState,
	sq: int,
	piece: int,
	offsets: Array[Vector2i],
	moves: Array[Dictionary]
) -> void:
	var color: int = ChessState.piece_color(piece)
	var coords: Vector2i = ChessState.square_to_coords(sq)
	for off in offsets:
		var target_sq: int = ChessState.coords_to_square(coords.x + off.x, coords.y + off.y)
		if target_sq == -1:
			continue
		var target: int = state.board[target_sq]
		if target == ChessState.EMPTY or ChessState.piece_color(target) == -color:
			moves.append(make_move(sq, target_sq, piece, target))


static func _add_sliding_moves(
	state: ChessState,
	sq: int,
	piece: int,
	dirs: Array[Vector2i],
	moves: Array[Dictionary]
) -> void:
	var color: int = ChessState.piece_color(piece)
	var coords: Vector2i = ChessState.square_to_coords(sq)
	for dir in dirs:
		var c: int = coords.x + dir.x
		var r: int = coords.y + dir.y
		while c >= 0 and c <= 7 and r >= 0 and r <= 7:
			var target_sq: int = r * 8 + c
			var target: int = state.board[target_sq]
			if target == ChessState.EMPTY:
				moves.append(make_move(sq, target_sq, piece))
			else:
				if ChessState.piece_color(target) == -color:
					moves.append(make_move(sq, target_sq, piece, target))
				break
			c += dir.x
			r += dir.y


static func _add_castling_moves(state: ChessState, sq: int, piece: int, moves: Array[Dictionary]) -> void:
	var color: int = ChessState.piece_color(piece)
	if is_square_attacked(state, sq, -color):
		return

	if color == ChessState.WHITE and sq == 60:
		# Roque curto branco (e1 -> g1, torre h1=63)
		if (state.castling_rights & ChessState.CASTLE_WK) != 0:
			if state.board[61] == ChessState.EMPTY and state.board[62] == ChessState.EMPTY:
				if not is_square_attacked(state, 61, ChessState.BLACK) and not is_square_attacked(state, 62, ChessState.BLACK):
					moves.append(make_move(60, 62, piece, ChessState.EMPTY, ChessState.EMPTY, false, true))
		# Roque longo branco (e1 -> c1, torre a1=56)
		if (state.castling_rights & ChessState.CASTLE_WQ) != 0:
			if state.board[59] == ChessState.EMPTY and state.board[58] == ChessState.EMPTY and state.board[57] == ChessState.EMPTY:
				if not is_square_attacked(state, 59, ChessState.BLACK) and not is_square_attacked(state, 58, ChessState.BLACK):
					moves.append(make_move(60, 58, piece, ChessState.EMPTY, ChessState.EMPTY, false, true))

	elif color == ChessState.BLACK and sq == 4:
		# Roque curto preto (e8 -> g8, torre h8=7)
		if (state.castling_rights & ChessState.CASTLE_BK) != 0:
			if state.board[5] == ChessState.EMPTY and state.board[6] == ChessState.EMPTY:
				if not is_square_attacked(state, 5, ChessState.WHITE) and not is_square_attacked(state, 6, ChessState.WHITE):
					moves.append(make_move(4, 6, piece, ChessState.EMPTY, ChessState.EMPTY, false, true))
		# Roque longo preto (e8 -> c8, torre a8=0)
		if (state.castling_rights & ChessState.CASTLE_BQ) != 0:
			if state.board[3] == ChessState.EMPTY and state.board[2] == ChessState.EMPTY and state.board[1] == ChessState.EMPTY:
				if not is_square_attacked(state, 3, ChessState.WHITE) and not is_square_attacked(state, 2, ChessState.WHITE):
					moves.append(make_move(4, 2, piece, ChessState.EMPTY, ChessState.EMPTY, false, true))
