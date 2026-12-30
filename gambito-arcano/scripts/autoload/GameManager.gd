extends Node
## Gerencia o estado global da campanha, progressão do protagonista e partidas ativas.

const DEFAULT_K_FACTOR: float = 32.0

var player_name: String = "Kael"
var player_elo: int = 500
var gold: int = 0
var reputation: int = 0 # Positivo = limpo/honesto, Negativo = sombrio/trapaceiro
var current_act: int = 1

var unlocked_spells: Array[String] = []
var equipped_spells: Array[String] = []
var current_opponent_id: String = "leo_club"
var current_opponent_elo: int = 600
var is_match_active: bool = false


func start_match(
	opponent_id: String,
	opponent_elo: int = 600,
	time_control_seconds: int = 600,
	increment_seconds: int = 5
) -> void:
	current_opponent_id = opponent_id
	current_opponent_elo = opponent_elo
	is_match_active = true
	EventBus.match_started.emit(opponent_id, time_control_seconds, increment_seconds)


func finish_match(result: String, reason: String) -> int:
	is_match_active = false
	var score: float = 0.5
	if result == "white_win":
		score = 1.0
	elif result == "black_win":
		score = 0.0

	var elo_delta: int = _calculate_elo_delta(player_elo, current_opponent_elo, score)
	player_elo = maxi(100, player_elo + elo_delta)
	EventBus.match_ended.emit(result, reason)
	return elo_delta


func unlock_spell(spell_id: String) -> void:
	if not unlocked_spells.has(spell_id):
		unlocked_spells.append(spell_id)


func equip_spell(spell_id: String, max_slots: int = 4) -> bool:
	if not unlocked_spells.has(spell_id):
		return false
	if equipped_spells.has(spell_id):
		return true
	if equipped_spells.size() >= max_slots:
		return false
	equipped_spells.append(spell_id)
	return true


func unequip_spell(spell_id: String) -> void:
	equipped_spells.erase(spell_id)


func to_save_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"player_elo": player_elo,
		"gold": gold,
		"reputation": reputation,
		"current_act": current_act,
		"unlocked_spells": unlocked_spells.duplicate(),
		"equipped_spells": equipped_spells.duplicate(),
	}


func from_save_dict(data: Dictionary) -> void:
	player_name = str(data.get("player_name", "Kael"))
	player_elo = int(data.get("player_elo", 500))
	gold = int(data.get("gold", 0))
	reputation = int(data.get("reputation", 0))
	current_act = int(data.get("current_act", 1))

	unlocked_spells.clear()
	for s in data.get("unlocked_spells", []):
		unlocked_spells.append(str(s))

	equipped_spells.clear()
	for s in data.get("equipped_spells", []):
		equipped_spells.append(str(s))


func _calculate_elo_delta(rating_a: int, rating_b: int, actual_score: float) -> int:
	var expected: float = 1.0 / (1.0 + pow(10.0, float(rating_b - rating_a) / 400.0))
	return int(round(DEFAULT_K_FACTOR * (actual_score - expected)))
