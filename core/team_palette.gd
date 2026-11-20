class_name TeamPalette
extends RefCounted

## High-contrast Olympic team color palettes for Cyber-Olympics units and visuals.

const TEAM_PALETTES: Dictionary = {
	0: {
		"name": "Horizon Cyan",
		"primary": "#00F0FF",
		"secondary": "#0051FF",
		"glow": "#80F8FF",
	},
	1: {
		"name": "Solar Coral",
		"primary": "#FF3366",
		"secondary": "#FF9900",
		"glow": "#FF809F",
	},
	2: {
		"name": "Emerald Pulse",
		"primary": "#00E676",
		"secondary": "#00B0FF",
		"glow": "#69F0AE",
	},
	3: {
		"name": "Royal Amethyst",
		"primary": "#AA00FF",
		"secondary": "#6200EA",
		"glow": "#E040FB",
	},
}


static func get_team_colors(team_id: int) -> Dictionary:
	var palette_key: int = posmod(team_id, 4)
	var raw: Dictionary = TEAM_PALETTES.get(palette_key, TEAM_PALETTES[0]) as Dictionary
	var primary_color: Color = Color.from_string(str(raw.get("primary", "#00F0FF")), Color(0.0, 0.94, 1.0))
	var secondary_color: Color = Color.from_string(str(raw.get("secondary", "#0051FF")), Color(0.0, 0.32, 1.0))
	var glow_color: Color = Color.from_string(str(raw.get("glow", "#80F8FF")), Color(0.5, 0.97, 1.0))
	var trail_color: Color = Color(glow_color.r, glow_color.g, glow_color.b, 0.55)

	return {
		"name": str(raw.get("name", "Horizon Cyan")),
		"primary": primary_color,
		"secondary": secondary_color,
		"glow": glow_color,
		"trail": trail_color,
	}
