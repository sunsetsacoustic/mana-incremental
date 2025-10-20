# GameState.gd - The "Brain" of the game.
extends Node

signal log_updated
signal unlocks_changed
signal glyph_scribed # This is now a general "rebuild UI" signal
signal game_loaded

const SAVE_PATH = "user://savegame.json"
const MAX_LOG_MESSAGES = 50
const DEFAULT_UNLOCK_FLAGS = {
        "gather": true, "buildings": true, "arcanum": false, "spells": false, "glyphs": false,
        "upgrades": false, "rituals": false, "expeditions": false, "system": true,
        "logged_ef_unlock": false, "logged_sk_unlock": false,
    }

func _ready():
    load_game()

# --- Core Game State ---
var mana = 0.0; var mana_cap = 1000.0
var essence_fragments = 0.0; var essence_fragments_cap = 500.0
var stored_knowledge = 0.0; var stored_knowledge_cap = 250.0
var mana_per_tap = 0.0; var is_first_session = true
var building_counts = {}; var building_costs = {}; var building_on_state = {}
var game_log = []; var ritual_states = {}; var glyph_levels = {}
var completed_research = []
var unlocked_by_research = {"buildings": [], "upgrades": [], "rituals": [], "features": []}
var building_unlocks = {
    # Available from the start
    "conduit": true,
    "extractor": true,
    "mana_silo": true,
    "improve_flow": true, # This is technically an upgrade, but let's manage it here
    "amplify_tap": true,

    # Locked until a condition is met
    "scriptorium": false
}
var unlock_flags = DEFAULT_UNLOCK_FLAGS.duplicate()

var mana_burst_cooldown_timer = 0.0

# --- Production Variables (Recalculated) ---
var total_base_mps = 0.0; var total_upkeep = 0.0; var total_efps = 0.0
var total_ef_upkeep = 0.0; var total_skps = 0.0
var attunement_cooldowns = {}
var active_attunements = {}

func _process(delta):
    if mana_burst_cooldown_timer > 0: mana_burst_cooldown_timer -= delta
    
    # --- Unlock Checks ---
    if not unlock_flags["arcanum"]:
        if building_counts.get("scriptorium", 0) >= 1 or building_counts.get("observatory", 0) >= 1:
            unlock_flags["arcanum"] = true; emit_signal("unlocks_changed"); add_log_message("The accumulation of knowledge unlocks the Arcanum.")
    if not unlock_flags["upgrades"]:
        if building_counts.get("conduit", 0) >= 1:
            unlock_flags["upgrades"] = true; emit_signal("unlocks_changed")
    if not building_unlocks.get("scriptorium", false):
        if building_counts.get("extractor", 0) > 0:
            building_unlocks["scriptorium"] = true
            add_log_message("Constructing an Extractor has given you the insight to build a Scriptorium.")
            emit_signal("glyph_scribed") # Re-use our "rebuild UI" signal
    if not unlock_flags["spells"]:
        if essence_fragments >= 10:
            unlock_flags["spells"] = true
            emit_signal("unlocks_changed")
            add_log_message("The fluctuating essence reveals new possibilities... Spells are now available.")
    # --- Process Attunement Buffs ---
    var completed_attunements = []
    var needs_recalc = false
    for building_id in active_attunements:
        active_attunements[building_id] -= delta
        if active_attunements[building_id] <= 0:
            completed_attunements.append(building_id)
            needs_recalc = true
    
    for building_id in completed_attunements:
        active_attunements.erase(building_id)
        add_log_message("%s attunement has faded." % BuildingData.DATA[building_id]["name"])
        
    if needs_recalc:
        recalculate_production()

    # --- Process Attunement Cooldowns ---
    var completed_cooldowns = []
    for building_id in attunement_cooldowns:
        attunement_cooldowns[building_id] -= delta
        if attunement_cooldowns[building_id] <= 0:
            completed_cooldowns.append(building_id)
            
    for building_id in completed_cooldowns:
        attunement_cooldowns.erase(building_id)

    # --- Process Other Systems ---
    _process_rituals(delta)
    
    # --- Final Production Calculations ---
    var final_mps = total_base_mps - total_upkeep
    mana += final_mps * delta; mana = min(mana, mana_cap)
    
    var final_efps = total_efps - total_ef_upkeep
    essence_fragments += final_efps * delta; essence_fragments = min(essence_fragments, essence_fragments_cap)
    
    var final_skps = total_skps # Assuming no SK upkeep for now
    stored_knowledge += final_skps * delta; stored_knowledge = min(stored_knowledge, stored_knowledge_cap)
# --- ARCANUM (RESEARCH) LOGIC ---
func can_purchase_research(research_id: String) -> bool:
    if completed_research.has(research_id): return false
    var data = ArcanumData.DATA[research_id]
    for dep in data["dependencies"]:
        if not completed_research.has(dep): return false
    for resource in data["cost_resources"]:
        if get(resource) < data["cost_resources"][resource]: return false
    return true

func purchase_research(research_id: String):
    if not can_purchase_research(research_id):
        add_log_message("Cannot conduct this research yet."); return
    var data = ArcanumData.DATA[research_id]
    for resource in data["cost_resources"]:
        set(resource, get(resource) - data["cost_resources"][resource])
    completed_research.append(research_id)
    add_log_message("Research complete: %s." % data["name"])
    apply_research_effects(research_id)
    emit_signal("glyph_scribed")

func apply_research_effects(research_id: String):
    var effects = ArcanumData.DATA[research_id].get("effects", {})
    if effects.has("unlocks_building"): unlocked_by_research["buildings"].append(effects["unlocks_building"])
    if effects.has("unlocks_upgrades"):
        for upgrade_id in effects["unlocks_upgrades"]: unlocked_by_research["upgrades"].append(upgrade_id)
    if effects.has("unlocks_ritual"): unlocked_by_research["rituals"].append(effects["unlocks_ritual"])
    if effects.has("unlocks_feature"): unlocked_by_research["features"].append(effects["unlocks_feature"])
    if effects.has("unlocks_system"):
            var system_name = effects["unlocks_system"]
            if unlock_flags.has(system_name) and not unlock_flags[system_name]:
                unlock_flags[system_name] = true
                add_log_message("Your research has unlocked the %s system." % system_name.capitalize())
                emit_signal("unlocks_changed")

func is_research_completed(research_id: String) -> bool:
    return completed_research.has(research_id)
    
func attune_building(building_id: String):
        if attunement_cooldowns.has(building_id):
            add_log_message("This building type is still stabilizing.")
            return

        # For now, let's use a placeholder cost. We can define this in BuildingData later.
        var cost = 50 * building_counts.get(building_id, 1) # Cost scales with building count
        if stored_knowledge < cost:
            add_log_message("Not enough Stored Knowledge to attune.")
            return
            
        stored_knowledge -= cost
        # We need a new dictionary to track active attunements
        # Let's add 'active_attunements = {}' to the top of GameState.gd
        active_attunements[building_id] = 60.0 # 60 second duration
        
        attunement_cooldowns[building_id] = 900.0 # 15 minute cooldown
        add_log_message("%s have been attuned!" % BuildingData.DATA[building_id]["name"])
        recalculate_production()  
    
func _process_rituals(delta):
    var needs_recalculation = false
    for ritual_id in ritual_states:
        var state_data = ritual_states[ritual_id]
        if state_data["state"] == "idle": continue
        state_data["timer"] -= delta
        if state_data["timer"] <= 0:
            var ritual_data = BuildingData.DATA[ritual_id]
            match state_data["state"]:
                "channeling":
                    state_data["state"] = "active"
                    state_data["timer"] = ritual_data["active_duration"]
                    add_log_message("The %s is now active!" % ritual_data["name"])
                    needs_recalculation = true
                "active":
                    state_data["state"] = "cooldown"
                    state_data["timer"] = ritual_data["cooldown_duration"]
                    add_log_message("The %s's effect has faded." % ritual_data["name"])
                    needs_recalculation = true
                "cooldown":
                    state_data["state"] = "idle"
                    state_data["timer"] = 0.0
                    add_log_message("The %s is ready to be channeled again." % ritual_data["name"])
    if needs_recalculation: recalculate_production()

func start_ritual(ritual_id):
    var data = BuildingData.DATA[ritual_id]
    var state_data = ritual_states[ritual_id]
    if state_data["state"] != "idle": return
    var can_afford = true
    for resource in data["cost_resources"]:
        if get(resource) < data["cost_resources"][resource]:
            can_afford = false; break
    if can_afford:
        for resource in data["cost_resources"]:
            set(resource, get(resource) - data["cost_resources"][resource])
        state_data["state"] = "channeling"
        state_data["timer"] = data["channel_duration"]
        add_log_message("You begin to channel the %s..." % data["name"])
        recalculate_production()
    else: add_log_message("You lack the resources to begin the ritual.")

func add_log_message(message: String):
    game_log.push_front(message)
    if game_log.size() > MAX_LOG_MESSAGES: game_log.pop_back()
    emit_signal("log_updated")

func buy_building(building_id):
    var data = BuildingData.DATA[building_id]
    if data.has("is_glyph"):
        if glyph_levels.has(building_id): add_log_message("This glyph has already been scribed."); return
        var can_afford = true
        for res in data["cost_resources"]:
            if get(res) < data["cost_resources"][res]: can_afford = false; break
        if can_afford:
            for res in data["cost_resources"]: set(res, get(res) - data["cost_resources"][res])
            glyph_levels[building_id] = 1
            add_log_message("You have scribed the %s." % data["name"])
            recalculate_production(); recalculate_caps(); emit_signal("glyph_scribed")
        return
    var current_costs = get_current_cost(building_id); var can_afford = true
    for res in current_costs:
        if get(res) < current_costs[res]: can_afford = false; break
    if can_afford:
        for res in current_costs: set(res, get(res) - current_costs[res])
        building_counts[building_id] = building_counts.get(building_id, 0) + 1
        var next_costs = {}; var scaling_costs = building_costs.get(building_id, data["cost_resources"])
        var cost_mults = data.get("cost_multipliers", {}); var default_mult = data.get("cost_multiplier", 1.0)
        for res in scaling_costs:
            next_costs[res] = scaling_costs[res] * cost_mults.get(res, default_mult)
        building_costs[building_id] = next_costs
        add_log_message("You have constructed a new %s." % data["name"])
        recalculate_production(); recalculate_caps(); recalculate_tap_power()


func sell_building(building_id):
    var data = BuildingData.DATA[building_id]
    var count = building_counts.get(building_id, 0)
    if count > 0:
        var current_costs = building_costs[building_id]
        var last_costs = {}
        var cost_multipliers = data.get("cost_multipliers", {})
        var default_multiplier = data.get("cost_multiplier", 1.0)
        for resource in current_costs:
            var multiplier = cost_multipliers.get(resource, default_multiplier)
            last_costs[resource] = current_costs[resource] / multiplier
        for resource in last_costs:
            var refund = last_costs[resource] * 0.5
            set(resource, get(resource) + refund)
        building_counts[building_id] -= 1
        building_costs[building_id] = last_costs
        add_log_message("You have dismantled a %s." % data["name"])
        recalculate_production(); recalculate_caps(); recalculate_tap_power()

func toggle_building(building_id):
    var is_on = building_on_state.get(building_id, true)
    building_on_state[building_id] = not is_on
    recalculate_production()
    var state_text = "ON" if not is_on else "OFF"
    add_log_message("%ss have been turned %s." % [BuildingData.DATA[building_id]["name"], state_text])

func _calculate_base_values():
    var values = {"base_mps": 0.0, "base_efps": 0.0, "base_skps": 0.0, "upkeep_mana": 0.0, "upkeep_ef": 0.0}

    # --- Mana Production ---
    var improve_flow_count = building_counts.get("improve_flow", 0)
    if improve_flow_count > 0:
        var production = improve_flow_count * BuildingData.DATA["improve_flow"]["effects"]["base_mps"]
        if active_attunements.has("improve_flow"): production *= 2.0
        values.base_mps += production

    var conduit_count = building_counts.get("conduit", 0)
    if conduit_count > 0:
        var production = conduit_count * BuildingData.DATA["conduit"]["effects"]["base_mps"]
        if active_attunements.has("conduit"): production *= 2.0
        values.base_mps += production

    # --- Essence Fragment Production & Upkeeps ---
    var extractor_count = building_counts.get("extractor", 0)
    if extractor_count > 0 and building_on_state.get("extractor", true):
        var effects = BuildingData.DATA["extractor"]["effects"]
        var production = extractor_count * effects["essence_fragments_per_second"]
        
        # --- MOVED LOGIC IS HERE ---
        var efficiency_upg_count = building_counts.get("extractor_efficiency_1", 0)
        if efficiency_upg_count > 0:
            var bonus_per_level = BuildingData.DATA["extractor_efficiency_1"]["effects"]["extractor_base_multiplier"]
            production *= 1.0 + (efficiency_upg_count * bonus_per_level)
        # --- END MOVED LOGIC ---
            
        if active_attunements.has("extractor"): production *= 2.0
        values.base_efps += production
        
        var upkeep = extractor_count * effects["mana_upkeep"]
        if glyph_levels.has("glyph_of_extraction"):
            var level = glyph_levels["glyph_of_extraction"]; var base = BuildingData.DATA["glyph_of_extraction"]["effects"]["extractor_upkeep_multiplier"]
            var bonus = BuildingData.DATA["glyph_of_extraction"]["imbue_effects"]["extractor_upkeep_multiplier"]
            upkeep *= max(0.05, 1.0 + base + ((level - 1) * bonus))
        values.upkeep_mana += upkeep

    var transmuter_count = building_counts.get("transmuter", 0)
    if transmuter_count > 0 and building_on_state.get("transmuter", true):
        var effects = BuildingData.DATA["transmuter"]["effects"]
        var production = transmuter_count * effects["essence_fragments_per_second"]
        if active_attunements.has("transmuter"): production *= 2.0
        values.base_efps += production
        values.upkeep_mana += transmuter_count * effects["mana_upkeep"]

    # --- Stored Knowledge Production & Upkeeps ---
    var scriptorium_count = building_counts.get("scriptorium", 0)
    if scriptorium_count > 0 and building_on_state.get("scriptorium", true):
        var effects = BuildingData.DATA["scriptorium"]["effects"]
        if effects.has("sk_per_second"):
            var production = scriptorium_count * effects["sk_per_second"]
            var acumen_upg_count = building_counts.get("scholarly_acumen_1", 0)
            if acumen_upg_count > 0:
                var bonus_per_level = BuildingData.DATA["scholarly_acumen_1"]["effects"]["sk_base_multiplier"]
                production *= 1.0 + (acumen_upg_count * bonus_per_level)
            if active_attunements.has("scriptorium"): production *= 2.0
            values.base_skps += production

    var observatory_count = building_counts.get("observatory", 0)
    if observatory_count > 0 and building_on_state.get("observatory", true):
        var effects = BuildingData.DATA["observatory"]["effects"]
        if effects.has("sk_per_second"):
            var production = observatory_count * effects["sk_per_second"]
            var acumen_upg_count = building_counts.get("scholarly_acumen_1", 0)
            if acumen_upg_count > 0:
                var bonus_per_level = BuildingData.DATA["scholarly_acumen_1"]["effects"]["sk_base_multiplier"]
                production *= 1.0 + (acumen_upg_count * bonus_per_level)
            if active_attunements.has("observatory"): production *= 2.0
            values.base_skps += production
        if effects.has("essence_fragments_upkeep"):
            values.upkeep_ef += observatory_count * effects["essence_fragments_upkeep"]
            
    # --- Synergy Buildings ---
    var resonance_chamber_count = building_counts.get("resonance_chamber", 0)
    if resonance_chamber_count > 0 and extractor_count > 0:
        var bonus_per_extractor = BuildingData.DATA["resonance_chamber"]["effects"]["mps_per_extractor"]
        var production = resonance_chamber_count * extractor_count * bonus_per_extractor
        if active_attunements.has("resonance_chamber"): production *= 2.0
        values.base_mps += production
        
    # --- THE MISPLACED CODE BLOCK HAS BEEN DELETED FROM HERE ---

    return values

func get_current_cost(building_id):
    var data = BuildingData.DATA[building_id]
    var costs = building_costs.get(building_id, data["cost_resources"])
    var final_costs = costs.duplicate()
    if glyph_levels.has("glyph_architect"):
            if building_id == "conduit" or building_id == "mana_silo":
                var level = glyph_levels["glyph_architect"]
                var base_effect = BuildingData.DATA["glyph_architect"]["effects"]["core_building_cost_multiplier"]
                var imbue_bonus = BuildingData.DATA["glyph_architect"]["imbue_effects"]["core_building_cost_multiplier"]
                var total_reduction = 1.0 + base_effect + ((level - 1) * imbue_bonus)
                final_costs["mana"] *= max(0.1, total_reduction) # Cap reduction at 90%
    var logistics_count = building_counts.get("arcane_logistics", 0)
    if logistics_count > 0 and final_costs.has("mana"):
        var bonus_per_level = BuildingData.DATA["arcane_logistics"]["effects"]["mana_cost_multiplier"]
        var total_reduction = 1.0 - (logistics_count * bonus_per_level)
        final_costs["mana"] *= max(0.1, total_reduction)
    var management_count = building_counts.get("resource_management", 0)
    if management_count > 0:
        var bonus_per_level = BuildingData.DATA["resource_management"]["effects"]["secondary_cost_multiplier"]
        var total_reduction = 1.0 - (management_count * bonus_per_level)
        if final_costs.has("essence_fragments"): final_costs["essence_fragments"] *= max(0.1, total_reduction)
        if final_costs.has("stored_knowledge"): final_costs["stored_knowledge"] *= max(0.1, total_reduction)
    for resource in final_costs: final_costs[resource] = roundi(final_costs[resource])
    return final_costs

func recalculate_production():
        var base_values = _calculate_base_values()
        var multiplied_values = _calculate_multiplied_values(base_values)
        # We'll create a new function for global effects to keep things organized
        var final_values = _apply_global_multipliers(multiplied_values) 
        _apply_final_values(final_values)



func _calculate_multiplied_values(base_vals):
    var multiplied_vals = base_vals.duplicate()
    
    # --- Altar (formerly Temple) Bonus Calculation ---
    var conduit_count = building_counts.get("conduit", 0)
    if conduit_count > 0:
        var conduit_base_mps = conduit_count * BuildingData.DATA["conduit"]["effects"]["base_mps"]
        var altar_count = building_counts.get("altar", 0) # Using "altar" to match GDD
        if altar_count > 0:
            var altar_bonus = BuildingData.DATA["altar"]["effects"]["building_multiplier"]
            var altar_multiplier = pow(1.0 + altar_bonus, altar_count)
            # This is the corrected line:
            multiplied_vals.base_mps += (conduit_base_mps * altar_multiplier) - conduit_base_mps

    # --- Glyph Effect Calculations ---
    if glyph_levels.has("glyph_stored_ages"):
        var level = glyph_levels["glyph_stored_ages"]
        var base_effect = BuildingData.DATA["glyph_stored_ages"]["effects"]["global_sk_multiplier"]
        var imbue_bonus = BuildingData.DATA["glyph_stored_ages"]["imbue_effects"]["global_sk_multiplier"]
        var total_multiplier = 1.0 + base_effect + ((level - 1) * imbue_bonus)
        multiplied_vals.base_skps *= total_multiplier
            
    if glyph_levels.has("glyph_of_sustenance"):
        var level = glyph_levels["glyph_of_sustenance"]
        var base_effect = BuildingData.DATA["glyph_of_sustenance"]["effects"]["global_mps_multiplier"]
        var imbue_bonus = BuildingData.DATA["glyph_of_sustenance"]["imbue_effects"]["global_mps_multiplier"]
        var total_multiplier = 1.0 + base_effect + ((level - 1) * imbue_bonus)
        multiplied_vals.base_mps *= total_multiplier
        
    if glyph_levels.has("glyph_of_the_infinite"):
        var improve_flow_count = building_counts.get("improve_flow", 0)
        if improve_flow_count > 0:
            # First, we must find the flat bonus that was already added and remove it.
            var flat_bonus_to_remove = improve_flow_count * BuildingData.DATA["improve_flow"]["effects"]["base_mps"]
            multiplied_vals.base_mps -= flat_bonus_to_remove
                
            # Now, calculate and add the new scaling bonus.
            # NOTE: We use the *current* multiplied_vals.base_mps as the base for the scaling.
            var level = glyph_levels["glyph_of_the_infinite"]
            var imbue_bonus = BuildingData.DATA["glyph_of_the_infinite"]["imbue_effects"]["scaling_improve_flow_bonus"]
            var scaling_percentage = (0.005 + ((level - 1) * imbue_bonus)) * improve_flow_count
            var final_mps_bonus = multiplied_vals.base_mps * scaling_percentage
            multiplied_vals.base_mps += final_mps_bonus
            
    return multiplied_vals

func _apply_final_values(final_vals):
  total_base_mps = final_vals.base_mps
  total_efps = final_vals.base_efps
  total_skps = final_vals.base_skps
  total_upkeep = final_vals.upkeep_mana
  total_ef_upkeep = final_vals.upkeep_ef
   
func _apply_global_multipliers(vals):
        var final_vals = vals.duplicate()
        var global_multiplier = 1.0

        # --- Harmonizer Logic ---
        var harmonizer_count = building_counts.get("harmonizer", 0)
        if harmonizer_count > 0:
            var unique_buildings = 0
            # Define which buildings count towards the bonus
            var valid_building_types = ["conduit", "extractor", "altar", "scriptorium", "observatory", "resonance_chamber", "transmuter", "harmonizer", "nexus"]
            for b_type in valid_building_types:
                if building_counts.get(b_type, 0) > 0:
                    unique_buildings += 1
            
            var bonus_per_type = BuildingData.DATA["harmonizer"]["effects"]["global_bonus_per_unique_building"]
            global_multiplier += harmonizer_count * unique_buildings * bonus_per_type

        # Apply all standard global multipliers
        final_vals.base_mps *= global_multiplier
        final_vals.base_efps *= global_multiplier
        final_vals.base_skps *= global_multiplier
        
        # --- Rituals should apply here, before the Nexus ---
        for ritual_id in ritual_states:
            var state_data = ritual_states[ritual_id]
            var ritual_data = BuildingData.DATA[ritual_id]
            if state_data["state"] == "channeling":
                final_vals.base_mps *= ritual_data["channel_penalty"].get("global_mps_multiplier", 1.0)
            elif state_data["state"] == "active":
                # This needs to be more specific if rituals affect more than mana
                final_vals.base_mps *= ritual_data["active_effects"].get("global_mps_multiplier", 1.0)
        
        # --- Nexus Logic (Applied last) ---
        var nexus_count = building_counts.get("nexus", 0)
        if nexus_count > 0:
            var nexus_bonus = BuildingData.DATA["nexus"]["effects"]["final_global_multiplier"]
            var nexus_multiplier = pow(1.0 + nexus_bonus, nexus_count)
            final_vals.base_mps *= nexus_multiplier
            final_vals.base_efps *= nexus_multiplier
            final_vals.base_skps *= nexus_multiplier
            
        return final_vals


func recalculate_caps():
    var base_mana_cap = 1000.0; var base_ef_cap = 500.0; var base_sk_cap = 250.0
    var silo_count = building_counts.get("mana_silo", 0)
    if silo_count > 0: base_mana_cap += silo_count * BuildingData.DATA["mana_silo"]["effects"]["mana_cap_bonus"]
    var expand_storage_count = building_counts.get("expand_storage", 0)
    var barrel_count = building_counts.get("mana_barrel", 0)
    if barrel_count > 0:
        base_mana_cap += barrel_count * BuildingData.DATA["mana_barrel"]["effects"]["mana_cap_bonus"]
    var storage_upg_count = building_counts.get("storage_capacity_1", 0)
    if storage_upg_count > 0:
            var bonus_per_level = BuildingData.DATA["storage_capacity_1"]["effects"]["all_caps_multiplier"]
            var total_multiplier = 1.0 + (storage_upg_count * bonus_per_level)
            base_mana_cap *= total_multiplier
            base_ef_cap *= total_multiplier
            base_sk_cap *= total_multiplier
    if expand_storage_count > 0:
        var total_multiplier = 1.0 + (expand_storage_count * BuildingData.DATA["expand_storage"]["effects"]["mana_cap_multiplier"])
        base_mana_cap *= total_multiplier; base_ef_cap *= total_multiplier; base_sk_cap *= total_multiplier
    mana_cap = base_mana_cap; essence_fragments_cap = base_ef_cap; stored_knowledge_cap = base_sk_cap
    
func recalculate_tap_power():
    var base_tap = BuildingData.DATA["tap_source"]["effects"]["mana_on_tap"]
    var amplify_count = building_counts.get("amplify_tap", 0)
    if amplify_count > 0:
        base_tap += amplify_count * BuildingData.DATA["amplify_tap"]["effects"]["mana_per_tap_bonus"]
    mana_per_tap = base_tap

func get_glyph_imbue_cost(glyph_id: String) -> Dictionary:
    if not glyph_levels.has(glyph_id): return {}
    var data = BuildingData.DATA[glyph_id]; var level = glyph_levels[glyph_id]
    var cost_data = data["imbue_cost"]; var base = cost_data["base"]; var mult = cost_data["multiplier"]
    var next_costs = {}
    for res in base:
        next_costs[res] = roundi(base[res] * pow(mult, level - 1))
    return next_costs

func imbue_glyph(glyph_id: String):
    if not glyph_levels.has(glyph_id): return
    var costs = get_glyph_imbue_cost(glyph_id); var can_afford = true
    for res in costs:
        if get(res) < costs[res]: can_afford = false; break
    if can_afford:
        for res in costs: set(res, get(res) - costs[res])
        glyph_levels[glyph_id] += 1
        add_log_message("%s has been imbued to Level %d." % [BuildingData.DATA[glyph_id]["name"], glyph_levels[glyph_id]])
        recalculate_production()
    else: add_log_message("Not enough resources to imbue.")

func save_game():
    is_first_session = false
    var save_data = {
        "mana": mana, "mana_cap": mana_cap, "essence_fragments": essence_fragments, "essence_fragments_cap": essence_fragments_cap,
        "stored_knowledge": stored_knowledge, "stored_knowledge_cap": stored_knowledge_cap, "building_counts": building_counts,
        "building_costs": building_costs, "building_on_state": building_on_state, "unlock_flags": unlock_flags,
        "is_first_session": is_first_session, "game_log": game_log, "mana_burst_cooldown_timer": mana_burst_cooldown_timer,
        "glyph_levels": glyph_levels, "ritual_states": ritual_states, "completed_research": completed_research,
        "unlocked_by_research": unlocked_by_research, "active_attunements": active_attunements, "building_unlocks": building_unlocks
    }
    var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE); file.store_string(JSON.stringify(save_data, "\t"))
    print("Game Saved!"); add_log_message("Game Saved.")
    add_log_message("Game Saved.")

func load_game():
    if not FileAccess.file_exists(SAVE_PATH):
        reset_game_state()
        return
        
    var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
    var data = JSON.parse_string(file.get_as_text())
    if data:
        # --- THIS IS THE FORWARDS-COMPATIBILITY FIX ---
        
        # 1. Define the complete, default set of flags from the current version of the game.
        var default_flags = DEFAULT_UNLOCK_FLAGS
        
        # 2. Load the flags from the save file. If it doesn't exist, use an empty dictionary.
        var loaded_flags = data.get("unlock_flags", {})
        
        # 3. Merge the default flags into the loaded flags.
        # This adds any new keys from an update without overwriting the player's existing progress.
        for key in default_flags:
            if not loaded_flags.has(key):
                loaded_flags[key] = default_flags[key]
        
        # 4. Assign the final, complete dictionary to the game state.
        unlock_flags = loaded_flags
    if data:
        mana = data.get("mana", 0.0); #... load all vars
        building_counts = data.get("building_counts", {}); #... load all dictionaries
        completed_research = data.get("completed_research", [])
        active_attunements = data.get("active_attunements", {})
        building_unlocks = data.get("building_unlocks", { # <-- ADD THIS with a default value
        "conduit": true, "extractor": true, "mana_silo": true,
        "improve_flow": true, "amplify_tap": true, "scriptorium": false
    })
        unlocked_by_research = data.get("unlocked_by_research", {"buildings": [], "upgrades": [], "rituals": [], "features": []})
        print("Game Loaded!"); add_log_message("Game Loaded.")
        if not is_first_session: add_log_message("Your connection to the source re-establishes.")
        _initialize_ritual_states(); recalculate_production(); recalculate_caps(); recalculate_tap_power()
        emit_signal("game_loaded")


func wipe_save():
    var save_file_path = ProjectSettings.globalize_path(SAVE_PATH)
    if FileAccess.file_exists(save_file_path):
        var dir = DirAccess.open("user://")
        dir.remove(save_file_path.get_file())
        print("Save file wiped.")
        # The log message will be part of the new log after reset
    else:
        print("No save file to wipe.")

    # --- THIS IS THE KEY ---
    # 1. Reset the in-memory state FIRST
    reset_game_state()
    # 2. THEN reload the scene to make the UI update from the new state
    get_tree().reload_current_scene()

func reset_game_state():
    # Reset all primary resources to their initial values
    mana = 0.0
    mana_cap = 1000.0
    essence_fragments = 0.0
    essence_fragments_cap = 500.0
    stored_knowledge = 0.0
    stored_knowledge_cap = 250.0
    mana_per_tap = 0.0
    is_first_session = true
    
    # Clear all dictionaries and arrays that store progress
    building_counts.clear()
    building_costs.clear()
    building_unlocks = {
        "conduit": true, "extractor": true, "mana_silo": true,
        "improve_flow": true, "amplify_tap": true, "scriptorium": false
    }
    building_on_state.clear()
    game_log.clear()
    ritual_states.clear()
    completed_research.clear(); unlocked_by_research = {"buildings": [], "upgrades": [], "rituals": [], "features": []}
    active_attunements.clear() 
    
    # Reset all one-time flags
    mana_burst_cooldown_timer = 0.0
    
    # Reset unlock flags to their default state
    unlock_flags = DEFAULT_UNLOCK_FLAGS.duplicate()
    
    # Re-initialize data for a new game
    for building_id in BuildingData.DATA:
        var data = BuildingData.DATA[building_id]
        if data.has("cost_resources"):
            building_costs[building_id] = data["cost_resources"]
    
    _initialize_ritual_states()
    
    # Add the starting log messages
    add_log_message("The void is silent. A faint pulse of mana is all that exists.")
    add_log_message("Perhaps you can... gather it.")
    
    # Finally, run all recalculations to get a clean slate
    recalculate_production()
    recalculate_caps()
    recalculate_tap_power()

func _initialize_ritual_states():
    for id in BuildingData.DATA:
        var data = BuildingData.DATA[id]
        if data.has("is_ritual"):
            if not ritual_states.has(id):
                ritual_states[id] = { "state": "idle", "timer": 0.0 }
