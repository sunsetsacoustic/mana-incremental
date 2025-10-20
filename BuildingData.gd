# BuildingData.gd - The master blueprint for all buildings and upgrades.
extends Node

const DATA = {
"tap_source": {
		"name": "Gather Mana",
		"description": "Manually generate a small amount of mana.",
		"tab": "Gather",
		"is_action": true,
		"effects": {"mana_on_tap": 1.0}
	},
"improve_flow": {
		"name": "Improve Flow",
		"description": "A basic upgrade to improve passive mana generation.",
		"tab": "Gather",
		"cost_resources": {"mana": 10},
		"cost_multiplier": 1.15,
		"effects": {"base_mps": 0.1}
	},
"conduit": {
		"name": "Conduit",
		"description": "Generates a flat amount of mana per second.",
		"tab": "Buildings",
		"cost_resources": {"mana": 50},
		"cost_multiplier": 1.15,
		"effects": {"base_mps": 1.0},
		"can_sell": true
	},
"mana_barrel":{
		"name": "Mana Barrel",
		"description": "A simple container bound with minor runes to hold additional mana.",
		"tab": "Buildings",
		"cost_resources": {"mana": 50},
		"cost_multiplier": 1.5,
		"effects": {"mana_cap_bonus":50},
		"can_sell": false
		},
"extractor": {
		"name": "Extractor",
		"description": "Generates Essence Fragments, but consumes mana.",
		"tab": "Buildings",
		"cost_resources": {"mana": 250},
		"cost_multiplier": 1.20,
		"effects": {
			"essence_fragments_per_second": 0.1,
			"mana_upkeep": 2.0
		},
		"can_sell": true,
		"can_toggle": true
	},
"altar": {
	"name": "Altar",
	"description": "Provides a +5% multiplicative bonus to Conduit MPS.",
	"tab": "Buildings",
	"unlocked_by": "aetheric_attunement", # Gated by research
	"cost_resources": {"mana": 1000, "essence_fragments": 25},
	"cost_multipliers": {"mana": 1.50, "essence_fragments": 1.25},
	"effects": {"building_multiplier": 0.05, "target_building": "conduit"} },
"resonance_chamber": {
	"name": "Resonance Chamber",
	"description": "Generates +0.2 MPS for each Extractor you own, helping to offset their upkeep.",
	"tab": "Buildings",
	"unlocked_by": "resonance_theory",
	"cost_resources": {"mana": 7500, "essence_fragments": 150},
	"cost_multiplier": 1.4,
	"effects": {"mps_per_extractor": 0.2} },
"transmuter": {
	"name": "Transmuter",
	"description": "An inefficient but powerful way to generate Essence Fragments by consuming a large amount of Mana.",
	"tab": "Buildings",
	"unlocked_by": "applied_transmutation",
	"cost_resources": {"mana": 25000, "essence_fragments": 500},
	"cost_multiplier": 2.0,
	"effects": {
		"mana_upkeep": 30.0,
		"essence_fragments_per_second": 0.2
	},
	"can_toggle": true,
	"can_sell": true},
"harmonizer": {
	"name": "Harmonizer",
	"description": "Provides a +1% global multiplicative bonus to all resource generation for each unique building type you own.",
	"tab": "Buildings",
	"unlocked_by": "harmonic_amplification",
	"cost_resources": {"mana": 100000, "essence_fragments": 2500, "stored_knowledge": 1000},
	"cost_multiplier": 3.0,
	"effects": {"global_bonus_per_unique_building": 0.01}},
"nexus": {
	"name": "Nexus",
	"description": "The ultimate arcane construct. Provides a +10% global multiplicative bonus to all resource generation, calculated after all other bonuses.",
	"tab": "Buildings",
	"unlocked_by": "nexus_theory",
	"cost_resources": {"mana": 1000000, "essence_fragments": 10000, "stored_knowledge": 5000},
	"cost_multiplier": 5.0,
	"effects": {"final_global_multiplier": 0.10}},
"scriptorium": {
	"name": "Scriptorium",
	"description": "Passively generates Stored Knowledge. Also grants extra SK when spells are cast.",
	"tab": "Buildings",
	"cost_resources": {"mana": 750, "essence_fragments": 10},
	"cost_multiplier": 1.25,
	# --- THIS BLOCK IS UPDATED ---
	"effects": {
		"sk_per_second": 0.05, # NEW: Passively generates 0.05 SK/s
		"sk_on_spell_cast": 1.0
	},
	"can_sell": true
	},
"observatory": {
		"name": "Observatory",
		"description": "Passively generates a large amount of Stored Knowledge, but consumes Essence Fragments.",
		"tab": "Buildings",
		"cost_resources": {"mana": 20000, "essence_fragments": 50},
		"cost_multiplier": 1.30,
		"effects": {
			"sk_per_second": 0.5,
			"essence_fragments_upkeep": 0.1
		},
		"can_sell": true,
		"can_toggle": true
	},
"mana_silo": {
		"name": "Mana Silo",
		"description": "Increases your maximum Mana capacity by 500.",
		"tab": "Buildings",
		"unlocked_by": "basic_storage",
		"cost_resources": {"mana": 200},
		"cost_multiplier": 1.45,
		"effects": {"mana_cap_bonus": 500},
		"can_sell": true
	},
"mana_burst": {
		"name": "Mana Burst",
		"description": "Instantly grants 30 seconds worth of your total base MPS.",
		"tab": "Spells",
		"is_spell": true,
		"cost_resources": {"essence_fragments": 5},
		"cooldown": 60.0
	},
	
"expand_storage": {
	"name": "Expand Storage",
	"description": "Increases the capacity of all your resource storage by 10% (additive).",
	"tab": "Upgrades", # Tells our UI generator where to put it
	"cost_resources": {"stored_knowledge": 100},
	"cost_multiplier": 2.0,
	"effects": {
		"mana_cap_multiplier": 0.10,
		"essence_fragments_cap_multiplier": 0.10,
		"stored_knowledge_cap_multiplier": 0.10
	}},
"arcane_logistics": {
		"name": "Arcane Logistics",
		"description": "Reduces the Mana cost of all buildings by 10% (additive).",
		"tab": "Upgrades",
		"cost_resources": {"stored_knowledge": 500},
		"cost_multiplier": 1.8,
		"effects": {
			"mana_cost_multiplier": 0.10}
	},
 "resource_management": {
		"name": "Resource Management",
		"description": "Reduces the non-Mana cost of all buildings and upgrades by 5% (additive).",
		"tab": "Upgrades",
		"cost_resources": {"mana": 10000},
		"cost_multiplier": 2.2,
		"effects": {
			"secondary_cost_multiplier": 0.05
		}
	},
"amplify_tap": {
		"name": "Amplify Tap",
		"description": "Increases the amount of mana gained from each manual gather.",
		"tab": "Gather", # It belongs in the Gather tab
		"cost_resources": {"mana": 25},
		"cost_multiplier": 1.3,
		"effects": {
			"mana_per_tap_bonus": 1.0 # Each level adds +1 to our tap amount
		}
	},
"ritual_amplification": {
		"name": "Ritual of Amplification",
		"description": "Channel ambient mana to temporarily double your base MPS generation at the cost of a significant penalty during the channel.",
		"tab": "Rituals",
		"is_ritual": true, # The key flag for our UI generator
		"cost_resources": {"mana": 5000, "stored_knowledge": 50},
		
		# --- Ritual-Specific Properties ---
		"channel_duration": 10.0,   # 10 seconds to channel
		"active_duration": 60.0,    # 60 seconds of active effect
		"cooldown_duration": 300.0, # 5 minute cooldown after effect ends
		
		# --- Effects are split by state ---
		"channel_penalty": {
			"global_mps_multiplier": 0.25 # While channeling, your MPS is only 25% of normal
		},
		"active_effects": {
			"global_mps_multiplier": 2.0  # While active, your MPS is doubled
		}
	},
"glyph_of_sustenance": {
	"name": "Glyph of Sustenance",
	"description": "A foundational glyph that enhances the flow of all mana.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"essence_fragments": 10},
	"effects": {"global_mps_multiplier": 0.10}, # Base 10%
	"imbue_cost": {"base": {"mana": 1000}, "multiplier": 2.5},
	"imbue_effects": {"global_mps_multiplier": 0.01} # +1% per level
	},
"glyph_of_extraction": {
	"name": "Glyph of Extraction",
	"description": "Reduces the considerable mana strain of essence extractors.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"essence_fragments": 50},
	"effects": {"extractor_upkeep_multiplier": -0.20}, # Base -20%
	"imbue_cost": {"base": {"mana": 5000}, "multiplier": 3.0},
	"imbue_effects": {"extractor_upkeep_multiplier": -0.02} # -2% per level
	},
"glyph_architect": {
	"name": "Glyph of the Architect",
	"description": "Permanently reduces the Mana cost of Conduits and Mana Silos.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"essence_fragments": 150},
	"effects": {"core_building_cost_multiplier": -0.20}, # Base -20%
	"imbue_cost": {"base": {"stored_knowledge": 100}, "multiplier": 2.0},
	"imbue_effects": {"core_building_cost_multiplier": -0.015} # -1.5% per level
	},
"glyph_of_the_spellwright": {
	"name": "Glyph of the Spellwright",
	"description": "Infuses your spellcasting with chaotic efficiency.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"essence_fragments": 200, "stored_knowledge": 50},
	"effects": {"free_spell_chance": 0.10, "spell_cooldown_multiplier": -0.15}, # Base 10% chance, -15% CD
	"imbue_cost": {"base": {"essence_fragments": 100}, "multiplier": 2.2},
	"imbue_effects": {"free_spell_chance": 0.005, "spell_cooldown_multiplier": -0.01} # +0.5% chance, -1% CD per level
	 },
"glyph_of_the_infinite": {
	"name": "Glyph of the Infinite",
	"description": "Changes the 'Improve Flow' upgrade to scale with your current MPS instead of providing a flat bonus.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"stored_knowledge": 500},
	"effects": {"unlocks_feature": "scaling_improve_flow"}, # This is a flag
	"imbue_cost": {"base": {"mana": 100000}, "multiplier": 10.0},
	"imbue_effects": {"scaling_improve_flow_bonus": 0.001} # +0.1% of MPS per level of Improve Flow
	 },
"glyph_of_the_ritualist": {
	"name": "Glyph of the Ritualist",
	"description": "Focuses your will, lessening the strain of rituals and extending their power.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"essence_fragments": 500, "stored_knowledge": 250},
	"effects": {"ritual_penalty_multiplier": 0.33, "ritual_duration_multiplier": 0.20}, # Changes -75% penalty to -50%, +20% duration
	"imbue_cost": {"base": {"stored_knowledge": 500}, "multiplier": 3.5},
	"imbue_effects": {"ritual_penalty_multiplier": 0.02, "ritual_duration_multiplier": 0.02} # Penalty reduced by 2% more, duration +2% more
	 },
"glyph_stored_ages": {
	"name": "Glyph of Stored Ages",
	"description": "Permanently increases all Stored Knowledge generation.",
	"tab": "Glyphs", "is_glyph": true,
	"cost_resources": {"essence_fragments": 200},
	"effects": {"global_sk_multiplier": 0.25}, # Base +25%
	"imbue_cost": {"base": {"mana": 25000}, "multiplier": 2.8},
	"imbue_effects": {"global_sk_multiplier": 0.02} # +2% per level
	},
"storage_capacity_1": {
	"name": "Storage Capacity I",
	"description": "Increases all resource storage capacity by 25% (additive).",
	"tab": "Upgrades",
	"unlocked_by": "basic_storage", # Locked by research
	"cost_resources": {"stored_knowledge": 100},
	"cost_multiplier": 2.0,
	"effects": {"all_caps_multiplier": 0.25}},
"extractor_efficiency_1": {
	"name": "Extractor Efficiency I",
	"description": "Increases the base output of all Extractors by 10%.",
	"tab": "Upgrades",
	"unlocked_by": "extraction_principles", # Locked by research
	"cost_resources": {"stored_knowledge": 150},
	"cost_multiplier": 1.8,
	"effects": {"extractor_base_multiplier": 0.10}},
"scholarly_acumen_1": {
	"name": "Scholarly Acumen I",
	"description": "Increases the base output of Scriptoriums and Observatories by 10%.",
	"tab": "Upgrades",
	"unlocked_by": "scholarly_studies", # Locked by research
	"cost_resources": {"stored_knowledge": 250},
	"cost_multiplier": 2.2,
	"effects": {"sk_base_multiplier": 0.10}},	
	
	
	
	
	
	
	
}
