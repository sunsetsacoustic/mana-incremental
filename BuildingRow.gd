# building_row.gd
extends HBoxContainer

signal building_action(building_id, action)
signal attune_building(building_id)

@onready var build_button = $BuildButton
@onready var toggle_button = $ToggleButton
@onready var sell_button = $SellButton
@onready var attune_button = $AttuneButton
# --- UPDATE NODE PATHS ---
@onready var name_label = $InfoContainer/NameLabel
@onready var cost_label = $InfoContainer/CostLabel

var building_id: String
var building_data: Dictionary

func _ready():
    # We no longer need the mouse enter/exit signals
    pass

func setup(id: String):
    self.building_id = id
    self.building_data = BuildingData.DATA[id]
    
    # Configure BuildButton text and tooltip
    build_button.text = "Build" # Simpler text
    build_button.tooltip_text = building_data["description"] # Tooltip goes on the button

    if building_data.get("can_sell", false): sell_button.visible = true
    if building_data.get("can_toggle", false): toggle_button.visible = true
    
    build_button.pressed.connect(Callable(emit_signal).bind("building_action", building_id, "build"))
    toggle_button.pressed.connect(Callable(emit_signal).bind("building_action", building_id, "toggle"))
    sell_button.pressed.connect(Callable(emit_signal).bind("building_action", building_id, "sell"))
    attune_button.pressed.connect(Callable(emit_signal).bind("attune_building", building_id))

func update_display():
    var count = GameState.building_counts.get(building_id, 0)
    var current_costs = GameState.get_current_cost(building_id)
    
    # Part 1: Set the name and count in the NameLabel
    name_label.text = "%s (%d)" % [building_data["name"], count]
    
    # Part 2: Build and set the cost string in the CostLabel
    var cost_items = []
    for resource in current_costs:
        var short_name = resource.replace("essence_fragments", "EF").replace("stored_knowledge", "SK").capitalize()
        cost_items.append("%d %s" % [current_costs[resource], short_name])
    cost_label.text = "Cost: " + ", ".join(cost_items)
    
    # Part 3: Affordability check for the BuildButton
    var can_afford = true
    for resource in current_costs:
        if GameState.get(resource) < current_costs[resource]:
            can_afford = false; break
    build_button.disabled = not can_afford
    
    # Part 4: Update other buttons
    if sell_button.visible: sell_button.disabled = count == 0
    if toggle_button.visible:
        var is_on = GameState.building_on_state.get(building_id, true)
        toggle_button.text = "On" if is_on else "Off"
        toggle_button.disabled = count == 0
        
    if GameState.unlocked_by_research["features"].has("building_attunement") and building_data.get("can_attune", true):
        attune_button.visible = true
        if GameState.attunement_cooldowns.has(building_id):
            attune_button.text = "Attune (%.0fs)" % GameState.attunement_cooldowns[building_id]
            attune_button.disabled = true
        else:
            attune_button.text = "Attune"
            attune_button.disabled = count == 0 
    else:
        attune_button.visible = false

func _on_mouse_entered():
    pass

func _on_mouse_exited():
    pass
