# Project Rules: Deus Ex Code (Godot 4.x)
- Engine: Godot 4 (strictly use Godot 4 GDScript syntax: `@export`, `@onready`, `CharacterBody2D`, `move_and_slide()` with no arguments, typed arrays `Array[Node2D]`).
- Theme: Clean Sci-Fi / Cyber-Olympics (Non-violent tactical mind-sport).
- Core Mechanics:
  1. No health/death: Use `sync_level` (0.0 to 100.0). At 0, unit enters `STANDBY` state for 5 seconds to recalibrate.
  2. Architecture: Strict separation between `KineticUnit` (CharacterBody2D physics/movement) and `AvatarBrain` (Node handling AI state machine & decisions).
  3. Data-Driven: AI Avatar archetypes and gadget parameters must be loaded from JSON or Custom Resources (`Resource`).
  4. Universal Depth & Hero Motion Standard (Mandatory for ALL stages and ALL moving entities):
     - Every moving entity (Hero, units, vehicles, drones, enemies, shuttles) in every stage/screen MUST apply continuous inward/outward perspective depth scaling (`RTSDepthPerspective` / `DepthScaler`: smaller when moving inward/upward, larger when moving outward/downward) with Y-sorted rendering.
     - The DEUS Hero Commander (`hero_sprite_frames.tres` via `RTSHeroCommander`) MUST support full movement, inward/outward depth, 360° mouse aiming, 3-weapon switching (`1/2/3` & Right-Click), Left-Click firing, Jump (`Space`), Crouch (`Shift`), and Crawl (`Ctrl`) across all stages.
  5. Universal Collapsible HUD & Unobstructed Battlefield Standard (Mandatory for ALL stages):
     - Every HUD overlay, panel, dock, bar, and **minimap/radar** (`TacticalMinimapPanel`, `ObjectivesPanel`, `CyberWarfareBar`, `RTSSquadCommandBar` details, build/production docks, scenario controls) MUST start **collapsed (`visible = false`)** behind compact dropdown/toggle icon buttons so the battlefield remains completely unobstructed by default and opens only when clicked (or via hotkey).
