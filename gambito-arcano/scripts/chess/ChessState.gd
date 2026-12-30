class_name ChessState
extends RefCounted
## Representação pura do estado de uma partida de xadrez (64 casas em ordem FEN: 0=a8 .. 63=h1).

const WHITE: int = 1
const BLACK: int = -1
const NONE: int = 0

const EMPTY: int = 0
const PAWN: int = 1
const KNIGHT: int = 2
const BISHOP: int = 3
const ROOK: int = 4
const QUEEN: int = 5
const KING: int = 6

const CASTLE_WK: int = 1
const CASTLE_WQ: int = 2
const CASTLE_BK: int = 4
const CASTLE_BQ: int = 8

const START_FEN: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

var board: PackedInt32Array = PackedInt32Array()
var side_to_move: int = WHITE
var castling_rights: int = CASTLE_WK | CASTLE_WQ | CASTLE_BK | CASTLE_BQ
var en_passant_square: int = -1
var halfmove_clock: int = 0
var fullmove_number: int = 1

## Preparado para a Fase 2 (ex.: feitiço Âncora Gélida): { square: turns_remaining }
var frozen_squares: Dictionary = {}
var position_history: Array[String] = []
var move_history: Array[Dictionary] = []


func _init(fen: String = START_FEN) -> void:
	board.resize(64)
	load_fen(fen)


func duplicate_state(include_history: bool = false) -> ChessState:
	var copy := ChessState.new()
	copy.board = board.duplicate()
	copy.side_to_move = side_to_move
	copy.castling_rights = castling_rights
	copy.en_passant_square = en_passant_square
	copy.halfmove_clock = halfmove_clock
	copy.fullmove_number = fullmove_number
	copy.frozen_squares = frozen_squares.duplicate()
	if include_history:
		copy.position_history = position_history.duplicate()
		copy.move_history = move_history.duplicate(true)
	else:
		copy.position_history.clear()
		copy.move_history.clear()
	return copy


func get_piece(square: int) -> int:
	if square < 0 or square >= 64:
		return EMPTY
	return board[square]


func set_piece(square: int, piece: int) -> void:
	if square >= 0 and square < 64:
		board[square] = piece


func is_square_frozen(square: int) -> bool:
	return frozen_squares.has(square) and int(frozen_squares[square]) > 0


func find_king(color: int) -> int:
	var target: int = KING * color
	for sq in range(64):
		if board[sq] == target:
			return sq
	return -1


func load_fen(fen: String) -> bool:
	var parts: PackedStringArray = fen.strip_edges().split(" ", false)
	if parts.size() < 4:
		return false

	board.fill(EMPTY)
	var rows: PackedStringArray = parts[0].split("/")
	if rows.size() != 8:
		return false

	var sq: int = 0
	for r in range(8):
		var row_str: String = rows[r]
		for i in range(row_str.length()):
			var ch: String = row_str.substr(i, 1)
			if ch.is_valid_int():
				sq += int(ch)
			else:
				var piece: int = _char_to_piece(ch)
				if piece == EMPTY or sq >= 64:
					return false
				board[sq] = piece
				sq += 1

	side_to_move = WHITE if parts[1] == "w" else BLACK

	castling_rights = 0
	var castle_str: String = parts[2]
	if castle_str.contains("K"):
		castling_rights |= CASTLE_WK
	if castle_str.contains("Q"):
		castling_rights |= CASTLE_WQ
	if castle_str.contains("k"):
		castling_rights |= CASTLE_BK
	if castle_str.contains("q"):
		castling_rights |= CASTLE_BQ

	en_passant_square = -1 if parts[3] == "-" else algebraic_to_square(parts[3])
	halfmove_clock = int(parts[4]) if parts.size() >= 5 else 0
	fullmove_number = int(parts[5]) if parts.size() >= 6 else 1

	frozen_squares.clear()
	move_history.clear()
	position_history.clear()
	position_history.append(to_position_key())
	return true


func to_fen(include_clocks: bool = true) -> String:
	var rows: Array[String] = []
	for r in range(8):
		var row_str: String = ""
		var empty_count: int = 0
		for c in range(8):
			var piece: int = board[r * 8 + c]
			if piece == EMPTY:
				empty_count += 1
			else:
				if empty_count > 0:
					row_str += str(empty_count)
					empty_count = 0
				row_str += _piece_to_char(piece)
		if empty_count > 0:
			row_str += str(empty_count)
		rows.append(row_str)

	var board_part: String = "/".join(rows)
	var side_part: String = "w" if side_to_move == WHITE else "b"

	var castle_part: String = ""
	if castling_rights & CASTLE_WK:
		castle_part += "K"
	if castling_rights & CASTLE_WQ:
		castle_part += "Q"
	if castling_rights & CASTLE_BK:
		castle_part += "k"
	if castling_rights & CASTLE_BQ:
		castle_part += "q"
	if castle_part.is_empty():
		castle_part = "-"

	var ep_part: String = "-" if en_passant_square == -1 else square_to_algebraic(en_passant_square)
	if not include_clocks:
		return "%s %s %s %s" % [board_part, side_part, castle_part, ep_part]
	return "%s %s %s %s %d %d" % [board_part, side_part, castle_part, ep_part, halfmove_clock, fullmove_number]


func to_position_key() -> String:
	return to_fen(false)


static func piece_color(piece: int) -> int:
	if piece > 0:
		return WHITE
	if piece < 0:
		return BLACK
	return NONE


static func piece_type(piece: int) -> int:
	return absi(piece)


static func square_to_coords(square: int) -> Vector2i:
	return Vector2i(square % 8, square / 8)


static func coords_to_square(col: int, row: int) -> int:
	if col < 0 or col > 7 or row < 0 or row > 7:
		return -1
	return row * 8 + col


static func square_to_algebraic(square: int) -> String:
	if square < 0 or square >= 64:
		return "-"
	var files: String = "abcdefgh"
	var col: int = square % 8
	var rank: int = 8 - (square / 8)
	return "%s%d" % [files.substr(col, 1), rank]


static func algebraic_to_square(alg: String) -> int:
	if alg.length() != 2:
		return -1
	var files: String = "abcdefgh"
	var col: int = files.find(alg.substr(0, 1).to_lower())
	var rank: int = int(alg.substr(1, 1))
	if col == -1 or rank < 1 or rank > 8:
		return -1
	return (8 - rank) * 8 + col


static func _char_to_piece(ch: String) -> int:
	var lower: String = ch.to_lower()
	var color: int = WHITE if ch == ch.to_upper() else BLACK
	match lower:
		"p":
			return PAWN * color
		"n":
			return KNIGHT * color
		"b":
			return BISHOP * color
		"r":
			return ROOK * color
		"q":
			return QUEEN * color
		"k":
			return KING * color
		_:
			return EMPTY


static func _piece_to_char(piece: int) -> String:
	var ch: String = ""
	match absi(piece):
		PAWN:
			ch = "p"
		KNIGHT:
			ch = "n"
		BISHOP:
			ch = "b"
		ROOK:
			ch = "r"
		QUEEN:
			ch = "q"
		KING:
			ch = "k"
	return ch.to_upper() if piece > 0 else ch
