class_name ChessAI
extends RefCounted
## IA de xadrez em GDScript usando Minimax com Poda Alfa-Beta e tabelas posicionais.

const INF: int = 999999

const PIECE_VALUES: Dictionary = {
	ChessState.PAWN: 100,
	ChessState.KNIGHT: 320,
	ChessState.BISHOP: 330,
	ChessState.ROOK: 500,
	ChessState.QUEEN: 900,
	ChessState.KING: 20000,
}

# Bônus posicional simples (perspectiva das Brancas, 0=a8 .. 63=h1)
const PAWN_PST: Array[int] = [
	0,  0,  0,  0,  0,  0,  0,  0,
	50, 50, 50, 50, 50, 50, 50, 50,
	10, 10, 20, 30, 30, 20, 10, 10,
	5,  5, 10, 25, 25, 10,  5,  5,
	0,  0,  0, 22, 22,  0,  0,  0,
	5, -5,-10,  0,  0,-10, -5,  5,
	5, 10, 10,-20,-20, 10, 10,  5,
	0,  0,  0,  0,  0,  0,  0,  0,
]

const KNIGHT_PST: Array[int] = [
	-50,-40,-30,-30,-30,-30,-40,-50,
	-40,-20,  0,  0,  0,  0,-20,-40,
	-30,  0, 10, 15, 15, 10,  0,-30,
	-30,  5, 15, 20, 20, 15,  5,-30,
	-30,  0, 15, 20, 20, 15,  0,-30,
	-30,  5, 10, 15, 15, 10,  5,-30,
	-40,-20,  0,  5,  5,  0,-20,-40,
	-50,-40,-30,-30,-30,-30,-40,-50,
]

const BISHOP_PST: Array[int] = [
	-20,-10,-10,-10,-10,-10,-10,-20,
	-10,  0,  0,  0,  0,  0,  0,-10,
	-10,  0,  5, 10, 10,  5,  0,-10,
	-10,  5,  5, 10, 10,  5,  5,-10,
	-10,  0, 10, 10, 10, 10,  0,-10,
	-10, 10, 10, 10, 10, 10, 10,-10,
	-10,  5,  0,  0,  0,  0,  5,-10,
	-20,-10,-10,-10,-10,-10,-10,-20,
]

const CENTER_PST: Array[int] = [
	-10, -5, -5, -5, -5, -5, -5,-10,
	-5,   0,  0,  0,  0,  0,  0, -5,
	-5,   0,  5,  8,  8,  5,  0, -5,
	-5,   0,  8, 12, 12,  8,  0, -5,
	-5,   0,  8, 12, 12,  8,  0, -5,
	-5,   0,  5,  8,  8,  5,  0, -5,
	-5,   0,  0,  0,  0,  0,  0, -5,
	-10, -5, -5, -5, -5, -5, -5,-10,
]


static func choose_best_move(state: ChessState, depth: int = 2, mistake_chance: float = 0.08) -> Dictionary:
	var legal_moves: Array[Dictionary] = MoveGenerator.generate_legal_moves(state)
	if legal_moves.is_empty():
		return {}

	if legal_moves.size() == 1:
		return legal_moves[0]

	# Chance controlada de erro humano para rivais iniciantes
	if mistake_chance > 0.0 and randf() < mistake_chance:
		return legal_moves[randi() % legal_moves.size()]

	legal_moves = _order_moves(legal_moves)
	var maximizing: bool = state.side_to_move == ChessState.WHITE
	var best_score: int = -INF if maximizing else INF
	var best_moves: Array[Dictionary] = []

	var alpha: int = -INF
	var beta: int = INF

	for move in legal_moves:
		var next_state: ChessState = state.duplicate_state(false)
		ChessRules.apply_move(next_state, move, false)
		var score: int = _minimax(next_state, depth - 1, alpha, beta, not maximizing)

		if maximizing:
			if score > best_score:
				best_score = score
				best_moves = [move]
			elif score == best_score:
				best_moves.append(move)
			alpha = maxi(alpha, best_score)
		else:
			if score < best_score:
				best_score = score
				best_moves = [move]
			elif score == best_score:
				best_moves.append(move)
			beta = mini(beta, best_score)

	return best_moves[randi() % best_moves.size()]


static func _minimax(state: ChessState, depth: int, alpha: int, beta: int, maximizing: bool) -> int:
	var legal_moves: Array[Dictionary] = MoveGenerator.generate_legal_moves(state)
	if legal_moves.is_empty():
		if ChessRules.is_in_check(state, state.side_to_move):
			return (-INF + (10 - depth)) if maximizing else (INF - (10 - depth))
		return 0

	if depth <= 0:
		return evaluate(state)

	legal_moves = _order_moves(legal_moves)

	if maximizing:
		var max_eval: int = -INF
		for move in legal_moves:
			var next_state: ChessState = state.duplicate_state(false)
			ChessRules.apply_move(next_state, move, false)
			var eval: int = _minimax(next_state, depth - 1, alpha, beta, false)
			max_eval = maxi(max_eval, eval)
			alpha = maxi(alpha, eval)
			if beta <= alpha:
				break
		return max_eval
	else:
		var min_eval: int = INF
		for move in legal_moves:
			var next_state: ChessState = state.duplicate_state(false)
			ChessRules.apply_move(next_state, move, false)
			var eval: int = _minimax(next_state, depth - 1, alpha, beta, true)
			min_eval = mini(min_eval, eval)
			beta = mini(beta, eval)
			if beta <= alpha:
				break
		return min_eval


static func evaluate(state: ChessState) -> int:
	var total: int = 0
	for sq in range(64):
		var piece: int = state.board[sq]
		if piece == ChessState.EMPTY:
			continue
		var color: int = ChessState.piece_color(piece)
		var ptype: int = ChessState.piece_type(piece)
		var base_val: int = int(PIECE_VALUES.get(ptype, 0))
		var pst_idx: int = sq if color == ChessState.WHITE else _mirror_square(sq)
		var pst_val: int = _get_pst_bonus(ptype, pst_idx)
		total += color * (base_val + pst_val)
	return total


static func _get_pst_bonus(ptype: int, sq: int) -> int:
	match ptype:
		ChessState.PAWN:
			return PAWN_PST[sq]
		ChessState.KNIGHT:
			return KNIGHT_PST[sq]
		ChessState.BISHOP:
			return BISHOP_PST[sq]
		ChessState.ROOK, ChessState.QUEEN:
			return CENTER_PST[sq]
		_:
			return 0


static func _mirror_square(sq: int) -> int:
	var row: int = sq / 8
	var col: int = sq % 8
	return (7 - row) * 8 + col


static func _order_moves(moves: Array[Dictionary]) -> Array[Dictionary]:
	var scored: Array[Dictionary] = []
	for m in moves:
		var score: int = 0
		var captured: int = int(m.get("captured", ChessState.EMPTY))
		if captured != ChessState.EMPTY:
			var victim: int = int(PIECE_VALUES.get(ChessState.piece_type(captured), 0))
			var attacker: int = int(PIECE_VALUES.get(ChessState.piece_type(int(m["piece"])), 0))
			score += 10 * victim - attacker
		if int(m.get("promotion", ChessState.EMPTY)) != ChessState.EMPTY:
			score += 800
		if bool(m.get("is_castling", false)):
			score += 60
		scored.append({"move": m, "score": score})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	var ordered: Array[Dictionary] = []
	for item in scored:
		ordered.append(item["move"])
	return ordered
