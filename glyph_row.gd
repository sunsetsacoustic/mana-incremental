# glyph_row.gd
extends HBoxContainer

signal imbue_pressed(glyph_id)

@onready var name_label = $NameLabel
@onready var imbue_button = $ImbueButton

var glyph_id: String
var glyph_data: Dictionary

func _ready():
	imbue_button.pressed.connect(func(): emit_signal("imbue_pressed", glyph_id))

func setup(id: String):
	self.glyph_id = id
	self.glyph_data = BuildingData.DATA[id]

func update_display():
	if not GameState.glyph_levels.has(glyph_id):
		# This shouldn't happen if the UI is built correctly, but it's a safe guard.
		self.visible = false
		return
		
	var level = GameState.glyph_levels[glyph_id]
	name_label.text = "%s (Lvl %d)" % [glyph_data["name"], level]
	
	var costs = GameState.get_glyph_imbue_cost(glyph_id)
	
	# --- Build Button Text ---
	var cost_items = []
	for resource in costs:
		cost_items.append("%d %s" % [costs[resource], resource.replace("_", " ").capitalize()])
	imbue_button.text = "Imbue:\n" + ", ".join(cost_items)

	# --- Build Tooltip ---
	var tooltip = glyph_data["description"] + "\n\n"
	tooltip += "Current Effect (Lvl %d):\n" % level
	# This part needs to be manually updated for each glyph effect.
	# We'll do one as an example:
	if glyph_id == "glyph_of_sustenance":
		var base = glyph_data["effects"]["global_mps_multiplier"]
		var bonus = glyph_data["imbue_effects"]["global_mps_multiplier"]
		var current_effect = base + (level - 1) * bonus
		var next_effect = base + level * bonus
		tooltip += "- Global MPS: +%.2f%%\n" % (current_effect * 100)
		tooltip += "\nNext Level Effect:\n"
		tooltip += "- Global MPS: +%.2f%%" % (next_effect * 100)
	imbue_button.tooltip_text = tooltip
	
	# --- Check Affordability ---
	var can_afford = true
	for resource in costs:
		if GameState.get(resource) < costs[resource]:
			can_afford = false
			break
	imbue_button.disabled = not can_afford
