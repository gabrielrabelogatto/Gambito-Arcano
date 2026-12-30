class_name SuspicionSystem
extends Node
## Controla o Medidor de Suspeita (0% a 100%), multiplicadores de furtividade na mesa
## e penalidades de flagrante (clube informal vs. torneio oficial).

signal caught_cheating(is_disqualified: bool, penalty_message: String)
signal tier_changed(tier_name: String)

@export var is_official_tournament: bool = false
@export var clean_move_decay: float = 5.0

var suspicion: float = 0.0
var _last_tier: String = "Limpo"


func reset() -> void:
	suspicion = 0.0
	_last_tier = "Limpo"
	EventBus.suspicion_changed.emit(suspicion, 0.0)
	tier_changed.emit(_last_tier)


func register_clean_move() -> void:
	if suspicion <= 0.0:
		return
	var prev: float = suspicion
	suspicion = maxf(0.0, suspicion - clean_move_decay)
	EventBus.suspicion_changed.emit(suspicion, suspicion - prev)
	_check_tier_change()


func register_spell_cast(base_suspicion: float, opponent_watching: bool, judge_watching: bool) -> Dictionary:
	var multiplier: float = 0.35
	var stealth_tag: String = "Conjuração Furtiva!"

	if opponent_watching and judge_watching:
		multiplier = 1.50
		stealth_tag = "Exposto! Ambos estavam olhando!"
	elif opponent_watching or judge_watching:
		multiplier = 0.85
		stealth_tag = "Arriscado! Alguém desconfiou..."

	var delta: float = base_suspicion * multiplier
	suspicion = minf(100.0, suspicion + delta)
	EventBus.suspicion_changed.emit(suspicion, delta)
	_check_tier_change()

	var caught: bool = suspicion >= 100.0
	if caught:
		_trigger_caught()

	return {
		"delta": delta,
		"total": suspicion,
		"stealth_tag": stealth_tag,
		"caught": caught,
	}


func get_tier_name() -> String:
	if suspicion < 40.0:
		return "Limpo"
	if suspicion < 70.0:
		return "Desconfiança"
	if suspicion < 100.0:
		return "Sob Investigação"
	return "FLAGRANTE!"


func _check_tier_change() -> void:
	var current: String = get_tier_name()
	if current != _last_tier:
		_last_tier = current
		tier_changed.emit(current)


func _trigger_caught() -> void:
	if is_official_tournament:
		caught_cheating.emit(true, "FLAGRANTE EM TORNEIO OFICIAL! Você foi desclassificado pelo Juiz.")
	else:
		# Em clubes informais, sofre penalidade severa de tempo e perde todo o Éter
		suspicion = 72.0
		EventBus.suspicion_changed.emit(suspicion, -28.0)
		_check_tier_change()
		caught_cheating.emit(false, "FLAGRANTE! O Juiz aplicou penalidade: -2:00 no relógio e Éter zerado!")
