# Project Rules: Deus Ex Code (Godot 4.x)
- Engine: Godot 4 (strictly use Godot 4 GDScript syntax: `@export`, `@onready`, `CharacterBody2D`, `move_and_slide()` with no arguments, typed arrays `Array[Node2D]`).
- Theme: Clean Sci-Fi / Cyber-Olympics (Non-violent tactical mind-sport).
- Core Mechanics:
  1. No health/death: Use `sync_level` (0.0 to 100.0). At 0, unit enters `STANDBY` state for 5 seconds to recalibrate.
  2. Architecture: Strict separation between `KineticUnit` (CharacterBody2D physics/movement) and `AvatarBrain` (Node handling AI state machine & decisions).
  3. Data-Driven: AI Avatar archetypes and gadget parameters must be loaded from JSON or Custom Resources (`Resource`).
