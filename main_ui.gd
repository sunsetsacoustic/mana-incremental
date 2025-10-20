# main_ui.gd - The complete UI Manager script.
extends Control

const BUILDING_ROW_SCENE = preload("res://building_row.tscn")
const GLYPH_ROW_SCENE = preload("res://glyph_row.tscn")

# --- UI Node References ---
@onready var gather_grid = $ColumnsContainer/CenterColumn/TabContainer/Gather/GatherScroll/GatherGrid
@onready var buildings_grid = $ColumnsContainer/CenterColumn/TabContainer/Buildings/ScrollContainer/BuildingsGrid
@onready var spells_grid = $ColumnsContainer/CenterColumn/TabContainer/Spells/ScrollContainer/SpellsGrid
@onready var upgrades_grid = $ColumnsContainer/CenterColumn/TabContainer/Upgrades/ScrollContainer/UpgradesGrid
@onready var glyphs_grid = $ColumnsContainer/CenterColumn/TabContainer/Glyphs/ScrollContainer/GlyphsGrid
@onready var rituals_grid = $ColumnsContainer/CenterColumn/TabContainer/Rituals/ScrollContainer/RitualsGrid
@onready var arcanum_grid = $ColumnsContainer/CenterColumn/TabContainer/Arcanum/ScrollContainer/ArcanumGrid
@onready var tab_container = $ColumnsContainer/CenterColumn/TabContainer
@onready var mana_label = $ColumnsContainer/LeftColumn/ResourceScroll/ResourceList/ManaLabel
@onready var essence_label = $ColumnsContainer/LeftColumn/ResourceScroll/ResourceList/EssenceLabel
@onready var stored_knowledge_label = $ColumnsContainer/LeftColumn/ResourceScroll/ResourceList/StoredKnowledgeLabel
@onready var log_label = $ColumnsContainer/RightColumn/LogScroll/LogList/LogLabel
@onready var save_button = $ColumnsContainer/CenterColumn/TabContainer/System/SystemGrid/SaveButton
@onready var load_button = $ColumnsContainer/CenterColumn/TabContainer/System/SystemGrid/LoadButton
@onready var wipe_save_button = $ColumnsContainer/CenterColumn/TabContainer/System/SystemGrid/WipeSaveButton

# --- Dynamic Node References ---
var all_rows = []; var all_glyph_rows = []; var all_research_buttons = {}
var mana_burst_button: Button = null; var ritual_buttons = {}

func _ready():
    save_button.pressed.connect(GameState.save_game)
    load_button.pressed.connect(GameState.load_game)
    wipe_save_button.pressed.connect(GameState.wipe_save)
    generate_ui_from_data()
    GameState.connect("unlocks_changed", _on_unlocks_changed)
    GameState.connect("log_updated", update_log_display)
    GameState.connect("glyph_scribed", rebuild_ui)
    GameState.connect("game_loaded", rebuild_ui)
    update_tab_visibility()
    update_log_display()
    var gather_tab_content = tab_container.find_child("Gather", true, false)
    if gather_tab_content: tab_container.current_tab = gather_tab_content.get_index()
        
func rebuild_ui():
    for grid in [gather_grid, buildings_grid, spells_grid, upgrades_grid, glyphs_grid, rituals_grid, arcanum_grid]:
        for child in grid.get_children(): child.queue_free()
    all_rows.clear(); all_glyph_rows.clear(); all_research_buttons.clear()
    ritual_buttons.clear(); mana_burst_button = null
    generate_ui_from_data(); update_labels()

func _process(_delta):
    update_labels()

func _on_unlocks_changed():
    update_tab_visibility()

func update_tab_visibility():
    for tab_name in GameState.unlock_flags:
        var tab_content = tab_container.find_child(tab_name.capitalize(), true, false)
        if tab_content:
            var is_unlocked = GameState.unlock_flags[tab_name]
            tab_container.set_tab_hidden(tab_content.get_index(), not is_unlocked)

func update_log_display():
    log_label.text = "\n".join(GameState.game_log)

func generate_ui_from_data():
    for id in BuildingData.DATA:
        var data = BuildingData.DATA[id]
        var unlocked_by = data.get("unlocked_by", "")
        # If this item has a research requirement and it's not completed, skip it.
        var unlocked_by_research = data.get("unlocked_by", "")
        if unlocked_by_research != "" and not GameState.is_research_completed(unlocked_by_research):
            continue

        # 2. Check if it's locked by our new building unlock system
        # The 'get(id, true)' means "if it's not in the dictionary, assume it's unlocked"
        if not GameState.building_unlocks.get(id, true):
            continue
        if data.has("is_action"):
            var btn = Button.new(); btn.text = data["name"]
            if id == "tap_source": btn.pressed.connect(on_tap_source_pressed)
            gather_grid.add_child(btn)
        elif data.has("is_spell"):
            var btn = Button.new(); btn.name = id + "Button"
            if id == "mana_burst": mana_burst_button = btn; btn.pressed.connect(on_mana_burst_pressed)
            spells_grid.add_child(btn)
        elif data.has("is_glyph"):
            if GameState.glyph_levels.has(id):
                var new_row = GLYPH_ROW_SCENE.instantiate()
                glyphs_grid.add_child(new_row); new_row.setup(id)
                new_row.connect("imbue_pressed", _on_glyph_imbue_pressed); all_glyph_rows.append(new_row)
            else:
                var new_row = BUILDING_ROW_SCENE.instantiate()
                glyphs_grid.add_child(new_row); new_row.setup(id)
                new_row.connect("building_action", _on_building_action); all_rows.append(new_row)
        elif data.has("is_ritual"):
            var btn = Button.new(); btn.name = id + "Button" # ... Your full ritual button creation logic here ...
            rituals_grid.add_child(btn); btn.pressed.connect(Callable(GameState.start_ritual).bind(id)); ritual_buttons[id] = btn
        else:
            var new_row = BUILDING_ROW_SCENE.instantiate(); var target_grid = null
            if data["tab"] == "Gather": target_grid = gather_grid
            elif data["tab"] == "Buildings": target_grid = buildings_grid
            elif data["tab"] == "Upgrades": target_grid = upgrades_grid
            if target_grid != null:
                target_grid.add_child(new_row); new_row.setup(id)
                new_row.connect("building_action", _on_building_action); all_rows.append(new_row)
    
    for research_id in ArcanumData.DATA:
        var data = ArcanumData.DATA[research_id]
        if GameState.is_research_completed(research_id):
            var label = Label.new(); label.text = data["name"] + " (Researched)"
            arcanum_grid.add_child(label)
        else:
            var btn = Button.new(); var tooltip = data["description"] + "\n\nCost:\n"
            for res in data["cost_resources"]: tooltip += "- %d %s\n" % [data["cost_resources"][res], res.replace("_", " ").capitalize()]
            if not data["dependencies"].is_empty():
                tooltip += "\nRequires:\n"
                for dep_id in data["dependencies"]: tooltip += "- %s\n" % ArcanumData.DATA[dep_id]["name"]
            btn.tooltip_text = tooltip
            btn.pressed.connect(Callable(GameState.purchase_research).bind(research_id))
            arcanum_grid.add_child(btn); all_research_buttons[research_id] = btn

func _on_building_action(building_id, action):
    if action == "build":
        GameState.buy_building(building_id)
    elif action == "sell":
        GameState.sell_building(building_id)
    elif action == "toggle":
        GameState.toggle_building(building_id)

func _on_glyph_imbue_pressed(glyph_id: String):
    GameState.imbue_glyph(glyph_id)
func update_labels():
    var net_mps = GameState.total_base_mps - GameState.total_upkeep
    mana_label.text = "Mana: %.2f / %.0f (%.2f/s)" % [GameState.mana, GameState.mana_cap, net_mps] #...
    essence_label.text = "Essence Fragments: %.2f / %.0f" % [GameState.essence_fragments, GameState.essence_fragments_cap] #...
    stored_knowledge_label.text = "Stored Knowledge: %.2f / %.0f (%.2f/s)" % [GameState.stored_knowledge, GameState.stored_knowledge_cap, GameState.total_skps]
    
    for row in all_rows: row.update_display()
    for row in all_glyph_rows: row.update_display()
    
    for research_id in all_research_buttons:
        var btn = all_research_buttons[research_id]; var data = ArcanumData.DATA[research_id]
        var costs = []; for res in data["cost_resources"]: costs.append("%d %s" % [data["cost_resources"][res], res.replace("_", " ").capitalize()])
        btn.text = data["name"] + "\nCost: " + ", ".join(costs)
        btn.disabled = not GameState.can_purchase_research(research_id)
        
    if mana_burst_button != null:
        mana_burst_button.visible = GameState.unlock_flags["spells"]
        if GameState.unlock_flags["spells"]:
            var data = BuildingData.DATA["mana_burst"]
            var cost = data["cost_resources"]["essence_fragments"]
            if GameState.mana_burst_cooldown_timer > 0:
                mana_burst_button.text = "%s (%.0fs)" % [data["name"], GameState.mana_burst_cooldown_timer]
            else:
                mana_burst_button.text = "%s" % data["name"]
            var can_cast = GameState.essence_fragments >= cost and GameState.mana_burst_cooldown_timer <= 0
            mana_burst_button.disabled = not can_cast
            
    for ritual_id in ritual_buttons:
        var button = ritual_buttons[ritual_id]
        var data = BuildingData.DATA[ritual_id]
        var state = GameState.ritual_states[ritual_id]
        var text = data["name"]
        var can_afford = true
        
        var cost_string = "Cost: "
        var cost_items = []
        if data.has("cost_resources"):
            for resource in data["cost_resources"]:
                cost_items.append("%d %s" % [data["cost_resources"][resource], resource.replace("_", " ").capitalize()])
                if GameState.get(resource) < data["cost_resources"][resource]:
                    can_afford = false
        cost_string += ", ".join(cost_items)

        match state["state"]:
            "idle":
                text += "\n" + cost_string + "\n(Ready)"
                button.disabled = not can_afford
            "channeling":
                text += "\nChanneling: %.0fs" % state["timer"]
                button.disabled = true
            "active":
                text += "\nActive: %.0fs" % state["timer"]
                button.disabled = true
            "cooldown":
                text += "\nCooldown: %.0fs" % state["timer"]
                button.disabled = true
        button.text = text

func on_tap_source_pressed():
    GameState.mana += GameState.mana_per_tap

func on_mana_burst_pressed():
    var data = BuildingData.DATA["mana_burst"]
    var cost = data["cost_resources"]["essence_fragments"]
    if GameState.essence_fragments >= cost and GameState.mana_burst_cooldown_timer <= 0:
        GameState.essence_fragments -= cost
        GameState.mana += GameState.total_base_mps * 30
        GameState.mana_burst_cooldown_timer = data["cooldown"]
        GameState.add_log_message("You cast Mana Burst!")
        var scriptorium_count = GameState.building_counts.get("scriptorium", 0)
        if scriptorium_count > 0:
            var sk_per_cast = BuildingData.DATA["scriptorium"]["effects"]["sk_on_spell_cast"]
            GameState.stored_knowledge += scriptorium_count * sk_per_cast
            GameState.add_log_message("Your scriptoriums generate %d SK." % (scriptorium_count * sk_per_cast))
