extends Node
## Barramento global de eventos desacoplados para Gambito Arcano.

signal match_started(opponent_id: String, time_control_seconds: int, increment_seconds: int)
signal turn_changed(active_color: int)
signal move_executed(move_data: Dictionary)
signal check_state_changed(color_in_check: int, is_in_check: bool)
signal match_ended(result: String, reason: String)

# Eventos do sistema arcano e furtividade na mesa (Fase 2)
signal spell_cast(spell_id: String, caster_color: int, payload: Dictionary)
signal suspicion_changed(new_value: float, delta: float)
signal ether_changed(new_value: int, max_value: int)
