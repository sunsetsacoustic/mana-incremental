# ArcanumData.gd - The blueprint for all research.
extends Node

const DATA = {
	# --- TIER 1: Foundational Concepts ---
	
	"basic_storage": {
		"name": "Basic Storage",
		"description": "Develop rudimentary methods to store more resources.",
		"cost_resources": {"stored_knowledge": 50},
		"dependencies": [], # Starting node
		"effects": {"unlocks_upgrades": ["storage_capacity_mana_1", "storage_capacity_ef_1"]}
	},
	"aetheric_attunement": {
		"name": "Aetheric Attunement",
		"description": "Unlocks the Altar, allowing you to better align with the flow of mana.",
		"cost_resources": {"stored_knowledge": 75},
		"dependencies": [], # Starting node
		"effects": {"unlocks_building": "altar"}
	},
	"extraction_principles": {
		"name": "Extraction Principles",
		"description": "Improves understanding of Essence Extractors, unlocking efficiency upgrades.",
		"cost_resources": {"stored_knowledge": 100},
		"dependencies": [], # Starting node
		"effects": {"unlocks_upgrades": ["extractor_efficiency_1"]}
	},
	
	# --- TIER 2: Specialization & Synergy ---
	
	"scholarly_studies": {
		"name": "Scholarly Studies",
		"description": "Refines knowledge-gathering techniques, unlocking efficiency upgrades for Scriptoriums and Observatories.",
		"cost_resources": {"stored_knowledge": 200},
		"dependencies": ["basic_storage"],
		"effects": {"unlocks_upgrades": ["scholarly_acumen_1"]}
	},
	"resonance_theory": {
		"name": "Resonance Theory",
		"description": "Unlocks the Resonance Chamber, a building that harmonizes with Extractors to produce Mana.",
		"cost_resources": {"stored_knowledge": 350, "essence_fragments": 100},
		"dependencies": ["extraction_principles"],
		"effects": {"unlocks_building": "resonance_chamber"}
	},
	"aetheric_harmonics": {
		"name": "Aetheric Harmonics",
		"description": "Allows buildings to be attuned to the Aether, temporarily boosting their output.",
		"cost_resources": {"stored_knowledge": 500, "essence_fragments": 200},
		"dependencies": ["aetheric_attunement"],
		"effects": {"unlocks_feature": "building_attunement"}
	},
	
	# --- TIER 3: Advanced Construction & Magic ---

	"applied_transmutation": {
		"name": "Applied Transmutation",
		"description": "Unlocks the Transmuter, a powerful but costly way to create Essence Fragments from Mana.",
		"cost_resources": {"stored_knowledge": 1000, "essence_fragments": 500},
		"dependencies": ["resonance_theory"],
		"effects": {"unlocks_building": "transmuter"}
	},
	"advanced_logistics": {
		"name": "Advanced Logistics",
		"description": "Further develops storage methods, unlocking higher tiers of capacity upgrades.",
		"cost_resources": {"stored_knowledge": 800},
		"dependencies": ["scholarly_studies"],
		"effects": {"unlocks_upgrades": ["storage_capacity_mana_2", "storage_capacity_ef_2", "storage_capacity_sk_1"]}
	},
	"glyph_scribing": {
		"name": "Glyph Scribing",
		"description": "The foundational research that unlocks the ability to inscribe permanent Glyphs of Power.",
		"cost_resources": {"stored_knowledge": 1500, "essence_fragments": 750},
		"dependencies": ["aetheric_harmonics"],
		"effects": {"unlocks_system": "glyphs"}
	},

	# --- TIER 4: Grand Designs & Metaphysics ---
	
	"harmonic_amplification": {
		"name": "Harmonic Amplification",
		"description": "Unlocks the Harmonizer, a unique structure that grows more powerful with the diversity of your arcane engine.",
		"cost_resources": {"stored_knowledge": 5000, "essence_fragments": 2000},
		"dependencies": ["applied_transmutation"],
		"effects": {"unlocks_building": "harmonizer"}
	},
	"ritualistic_incantations": {
		"name": "Ritualistic Incantations",
		"description": "Unlocks the ability to perform powerful, long-form Rituals with world-altering effects.",
		"cost_resources": {"stored_knowledge": 8000, "essence_fragments": 3000},
		"dependencies": ["glyph_scribing"],
		"effects": {"unlocks_system": "rituals"}
	},
	"nexus_theory": {
		"name": "Nexus Theory",
		"description": "The pinnacle of mana generation research, unlocking the Nexus.",
		"cost_resources": {"stored_knowledge": 10000, "essence_fragments": 5000},
		"dependencies": ["harmonic_amplification"],
		"effects": {"unlocks_building": "nexus"}
	},
	
	# --- CAPSTONE: The Final Unlock ---
	
	"source_unmaking": {
		"name": "Source Unmaking",
		"description": "A forbidden line of research that explores the very nature of the Source, unlocking the final Ritual of Unmaking.",
		"cost_resources": {"stored_knowledge": 50000, "essence_fragments": 20000},
		"dependencies": ["nexus_theory", "ritualistic_incantations"], # Requires both branches
		"effects": {"unlocks_ritual": "ritual_of_unmaking"}
	}
}
