class_name SpellData
extends Resource
## Recurso configurável no Inspector para cada feitiço/trapaça de Gambito Arcano.

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export_range(1, 3) var tier: int = 1
@export var ether_cost: int = 2
@export var base_suspicion: float = 15.0
@export var requires_target_square: bool = false
@export_enum("none", "enemy_piece") var target_filter: String = "none"
