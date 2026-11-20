extends ArenaFloorDrawer

## Bridges existing Terrain scene node to ArenaFloorDrawer without altering .tscn files.

@export var tile_indices: PackedInt32Array = PackedInt32Array()
