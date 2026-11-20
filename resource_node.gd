extends ArenaDataNode

## Bridges existing resource_node.tscn instances to ArenaDataNode (Glowing Gyro-Sphere).

@export var capacity: int = 300
@export var resource_amount: int = 300
@export var regeneration_rate: float = 4.0
@export var resource_color: Color = Color(1.0, 0.86, 0.25)
@export var node_size: Vector2 = Vector2(48.0, 48.0)


func _ready() -> void:
	core_color = resource_color
	super._ready()
